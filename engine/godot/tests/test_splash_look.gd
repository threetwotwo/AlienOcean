## What flies above a splash, as a picture (look/splash_drops, splash_sheet, splash_mist), 2 Jan 2027: one blow of a swimmer's dive on black, no sea drawn. core/m40_splash/PASS.md SL1 to SL4
##   SL1 no rings: hardly a drop is darker in its middle than at its rim (glass balls with a rim were rings on bright water)
##   SL2 no smoke: its fine spray is drops with air between them, not a soft grey cloud     SL3 nothing drawn when nothing was thrown
##   SL4 no row of white dashes round her foam against an evening sky (read from the sea's own text; by picture with tools/wake_girl.gd HOURS=17.9)
##   xvfb-run godot --path . --rendering-driver vulkan -s res://tests/test_splash_look.gd
extends SceneTree
var bad := 0; const W := 960; const H := 720; const AGES := [0.10, 0.16, 0.24, 0.34]
func _initialize() -> void: _run.call_deferred()
func _say(n: String, ok: bool, s: String) -> void: bad += 0 if ok else 1; print(n, " ", s, ": ", "PASS" if ok else "FAIL")
func _light() -> PackedFloat32Array:
	for k in 3: await process_frame
	var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGBF); var d := i.get_data().to_float32_array(); var o := PackedFloat32Array(); o.resize(W * H)
	for j in W * H: o[j] = d[j * 3 + 1]
	return o
## the single drops in a picture (pieces of light of 12 to 400 spots that fill their frame): how many are darker in the middle than all over, and how many there are
func _eyes(d: PackedFloat32Array) -> Vector2i:
	var seen := PackedByteArray(); seen.resize(W * H); var top := 0.0; for v in d: top = maxf(top, v)
	var n := Vector2i.ZERO
	for s in W * H:
		if seen[s] == 1 or d[s] < 0.08 * top: continue
		var todo := PackedInt32Array([s]); seen[s] = 1; var k := 0; var lo := Vector2i(W, H); var hi := Vector2i.ZERO; var sum := 0.0
		while k < todo.size():
			var j := todo[k]; k += 1; var p := Vector2i(j % W, j / W); lo = lo.min(p); hi = hi.max(p); sum += d[j]
			for q: int in [1, -1, W, -W]: var i := j + q; if i >= 0 and i < W * H and seen[i] == 0 and d[i] >= 0.08 * top: seen[i] = 1; todo.append(i)
		var box := hi - lo + Vector2i.ONE; if k < 12 or k > 400 or k < 0.6 * box.x * box.y or maxi(box.x, box.y) > 2 * mini(box.x, box.y): continue
		var c := (lo + hi) / 2; n.y += 1; if d[c.y * W + c.x] < 0.85 * sum / k: n.x += 1
	return n
func _run() -> void:
	root.size = Vector2i(W, H); WorldRoot.declare_globals(); var rs := RenderingServer
	for q: Array in [["water_sun_air", Vector3(0.35, 0.85, 0.4).normalized()], ["water_sun_lux", 60000.0], ["water_exposure", 1.0 / 30000.0], ["water_sun_in", Vector3.ONE], ["sky_mood_on", 0.0]]: rs.global_shader_parameter_set(q[0], q[1])
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var c := Camera3D.new(); c.fov = 62.0; c.position = Vector3(0.0, 1.3, 3.0); c.cull_mask = 0xFFFFF; root.add_child(c); c.look_at(Vector3(0.0, 0.8, 0.0)); c.current = true
	var s := SeaTouch.new(); root.add_child(s); s.set_process(false); var t0 := 1.0; var before := -1
	for k in 4: before = s._put({"at": Vector3.ZERO, "t": t0 + 0.02 * k, "v": Vector3(0, -3.0, 0), "r": 0.20, "u": 7.0, "rise": 1.05, "drop": 0.0045, "kind": 0, "before": before, "who": 1.0 + k / 16.0, "lean": 0.3, "bias": 0.3})
	s._tex.update(s._img); for m: MultiMeshInstance3D in [s._drops, s._sheet, s._mist]: m.multimesh.visible_instance_count = -1; m.visible = false
	var hollow := 0; var lit := 0; var rough := 0.0; var much := 0.0; var stray := 0.0
	for a: float in AGES:
		for m: ShaderMaterial in s._mats: m.set_shader_parameter("now", t0 + 0.03 + a - s.zero); m.set_shader_parameter("newest", s._slot - 1)
		s._drops.visible = true; s._mist.visible = false; var d := await _light(); if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png("%s/drops_%.2f.png" % [OS.get_environment("OUT"), a])
		var n := _eyes(d); hollow += n.x; lit += n.y
		s._drops.visible = false; s._mist.visible = true; d = await _light(); if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png("%s/mist_%.2f.png" % [OS.get_environment("OUT"), a])
		for y in range(6, H - 6, 2): for x in range(6, W - 6, 2):
			var j := y * W + x; var b := 0.0; for q: int in [-5, -3, 3, 5]: b += d[j + q] + d[j + q * W]
			b /= 8.0; if maxf(b, d[j]) > 0.02: much += d[j]; rough += absf(d[j] - b)
	for m: ShaderMaterial in s._mats: m.set_shader_parameter("now", 60.0)
	s._drops.visible = true; s._sheet.visible = true; for v in await _light(): stray = maxf(stray, v)
	_say("SL1", lit > 60 and hollow < 0.10 * lit, "%d single drops, %.0f %% of them darker in the middle than at the rim (under 10)" % [lit, 100.0 * hollow / maxf(lit, 1)])
	_say("SL2", much > 50.0 and rough > 0.40 * much, "fine spray: from one spot to those round it the light changes by %.2f of itself (.40 and more; the smoke of before had .18; light in all %.0f)" % [rough / maxf(much, 1e-3), much])
	_say("SL3", stray < 0.01, "a minute later the brightest spot is %.3f" % stray); var sea := FileAccess.get_file_as_string("res://look/sea_top.gdshader"); var own := sea.find("touch_foam(fo,"); var caps := sea.find("float caps_ = fo.foam;")
	_say("SL4", caps > 0 and caps < own and sea.contains("mix(sea_foam_bump(N, caps_, still), N, fo.body.w)"), "the slope taken from one block of dots to the next is of the sea's own whitecaps only, never of what a body leaves"); print("SPLASH LOOK ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)

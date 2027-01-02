## Her own foam, carried by her own water (adapters/godot/foam_grains.gd 0.2.0 with TouchPool; core/m40_splash/PASS.md HF1 to HF6; 2 Jan 2027, Gary: "Right direction. Improve white water."). No sea is drawn: what her pool tells the rafts, and where they lie
##   HF1 at 3 m/s a trail of foam lies behind her, along her line     HF2 none lies on her or before her     HF3 two to three metres behind her it has opened: threads and holes, not one white band
##   HF4 she stops and it dies away by itself     HF5 what falls in leaves its white where it fell     HF6 who lies still in calm water makes none     HF7 the trail is fullest close behind her and thins from there
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_her_foam.gd      [-- --fault off: nothing is born of her water, HF1, HF3 and HF5 must fail]
extends SceneTree
const Map := preload("res://tools/wake_map.gd"); const M := FoamGrains.M
var touch: SeaTouch; var n := 0; var bad := 0; var x := Vector2.ZERO; var clock := 0.0; var got := PackedByteArray()
func _initialize() -> void:
	WhiteWater.declare_globals(); for g in ["sea_bend"]: RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	RockWash.declare_globals(); var c := Camera3D.new(); root.add_child(c); c.current = true; root.size = Vector2i(64, 64); touch = SeaTouch.new(); root.add_child(touch); _run.call_deferred()
func _say(id: String, ok: bool, what: String) -> void: print(id, " ", what, ": ", "PASS" if ok else "FAIL"); bad += 0 if ok else 1
func _flat(_a: float, _b: float) -> float: return 0.0
func _still() -> void:
	touch._bodies.clear(); touch._whites.clear(); touch._patches.clear(); touch._land.clear(); touch._marks.clear(); touch.pool.fresh = true; touch.until = -INF; touch.awake = false; x = Vector2.ZERO; clock = touch.t_ + 20.0; touch.pool.grains.sleep()
## she swims at v for so long; v = 0: she lies there
func _swim(v: float, secs: float, hz := 30.0) -> void:
	var dt := 1.0 / hz
	for k in int(round(secs * hz)):
		x += Vector2(v * dt, 0); clock += dt; root.get_camera_3d().position = Vector3(x.x, 2, -x.y); touch.touched(clock, 20.0)
		touch.move("girl", Map.lie(x, Vector2(1, 0), v, clock), PackedFloat32Array(SeaTouch.HER_R), PackedFloat32Array(SeaTouch.HER_V), dt, clock, _flat); touch.tick(dt, clock); touch.flush(); if k % 10 == 9: RenderingServer.force_sync()
	RenderingServer.force_sync()
## m2 of foam (layers) where q, seen from her (x ahead), says yes; and the share of that ground that is covered
func _lies(where: Callable, lod := 2) -> Vector2:
	var g := touch.pool.grains; RenderingServer.call_on_render_thread(func() -> void: got = rd_get(g)); RenderingServer.force_sync(); var s := M >> lod; var at := 0; for k in lod: at += (M >> k) * (M >> k) * 4
	var d := g.at.z / s; var sum := 0.0; var on := 0; var all := 0
	for j in s: for i in s:
		var q := Vector2(g.at.x + ((i + 0.5) / s - 0.5) * g.at.z, g.at.y + ((j + 0.5) / s - 0.5) * g.at.z) - x; if not where.call(q): continue
		var m := 8.0 * got.decode_half(at + (j * s + i) * 4); sum += m * d * d; all += 1; on += int(m > 0.25)
	return Vector2(sum, float(on) / maxi(all, 1))
static func rd_get(g: FoamGrains) -> PackedByteArray: return RenderingServer.get_rendering_device().texture_get_data(g._im.map, 0)
func _run() -> void:
	for k in 4: await process_frame
	if "off" in OS.get_cmdline_user_args(): FoamGrains.HER[2] = 0.0
	_still(); _swim(3.0, 3.0); var line := _lies(func(q: Vector2) -> bool: return q.x < -0.6 and absf(q.y) < 1.0); var all := _lies(func(_q: Vector2) -> bool: return true)
	_say("HF1", line.x > 3.0 and line.x < 14.0 and line.x > 0.93 * all.x, "3 s at 3 m/s: %.2f m2 of foam behind her (3 to 14), %.0f %% of all there is (over 93)" % [line.x, 100.0 * line.x / maxf(all.x, 1e-6)])
	var on := _lies(func(q: Vector2) -> bool: return absf(q.x) < 0.25 and absf(q.y) < 0.14, 1); var ahead := _lies(func(q: Vector2) -> bool: return q.x > 0.6)
	_say("HF2", on.y < 0.10 and ahead.x < 0.02, "on her back %.0f %% of the top is covered (under 10), before her lie %.3f m2 (under .02)" % [100.0 * on.y, ahead.x])
	var open := _lies(func(q: Vector2) -> bool: return q.x < -2.0 and q.x > -4.0 and absf(q.y) < 0.45, 1); _say("HF3", open.y > 0.25 and open.y < 0.80, "two to four metres behind her %.0f %% is under foam (25 to 80): it has opened" % (100.0 * open.y))
	var young := _lies(func(q: Vector2) -> bool: return q.x < -1.0 and q.x > -2.5).x; var old := _lies(func(q: Vector2) -> bool: return q.x < -4.0 and q.x > -5.5).x
	_say("HF7", young > 1.3 * old, "one to two and a half metres behind her lies %.2f times the foam of four to five and a half (over 1.3): bright at her feet, then it thins" % (young / maxf(old, 1e-6)))
	_swim(0.0, 14.0, 20.0); var end := _lies(func(_q: Vector2) -> bool: return true); _say("HF4", end.x < 0.03 * maxf(all.x, 0.5), "14 s after she stopped %.1f %% is left (under 3)" % (100.0 * end.x / maxf(all.x, 1e-6)))
	_still(); _swim(0.0, 1.0); var calm := _lies(func(_q: Vector2) -> bool: return true); touch._whites.append([Vector3(1.6, 0, -0.9), 0.30, 0.55]); _swim(0.0, 0.7); var fell := _lies(func(q: Vector2) -> bool: return q.distance_to(Vector2(1.6, 0.9)) < 0.6)
	_say("HF5", fell.x > 0.05, "what fell in 1.8 m from her lies there as %.2f m2 of foam (over .05)" % fell.x)
	_say("HF6", calm.x < 0.01, "lying still in calm water she makes %.3f m2 (under .01)" % calm.x)
	print("HER FOAM ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)

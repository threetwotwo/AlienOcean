## The corals without Godot's own light 0.1.0 (speed thread, 29 Dec 2026): look/own_light.gd wears the same text "unshaded" and makes Godot's sum itself. Nobody may see it.
##   OL0 the picture is lit as in the game and not burnt out
##   OL2 the same for its stones and its sand (adapters/godot/own_light_place.gd), each in its own program without Godot's light
##   OL3 the same for a camera at exposure 1, as the sea's mirror (29 Dec: the corals' reflections went dark)
##   OL1 the calm garden's corals from its views, with Godot's light and with ours: the same picture
## Needs a renderer (lavapipe will do), about two minutes. xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_own_light.gd [-- --out <folder>]
extends SceneTree
const OwnLight := preload("res://look/own_light.gd")
const DIR := "res://sandboxes/calm_garden/"
const MEAN := 0.3; const SHIFT := 0.1; const FAR_OFF := 0.001      # of 255; how much lighter or darker as a whole; the share more than 30 apart
const EXPOSED := 0.25      # the eye's opening. Never 1: what is counted in the picture's units and what in the world's cannot be told apart there (29 Dec: the water's milk in the shade went missing, and this test said "the same")
const LIGHT := {"sun": 2.0 / EXPOSED, "water_es0": 1.5 / EXPOSED, "water_ek0": 1.0 / EXPOSED, "water_exposure": EXPOSED, "reef_shade_water": 1.0}      # lux at that exposure: the sun itself, its light in the water, the sky's
var bad := 0; var cell: ReefCell; var vp := SubViewport.new(); var cam := Camera3D.new()
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _shot(short: bool) -> Image:
	ReefCell.light_ours = short; cell._wear_far(true)
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im

func _look(eye: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(eye, to)
	for m in ReefCell._mats: m.set_shader_parameter("morph_eye", eye)
	cell.pick_now(eye, cell.view_of(cam, ReefCell.TURN_DEG))

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var u := OS.get_cmdline_user_args(); var out := u[u.find("--out") + 1] if "--out" in u else ""
	WorldRoot.declare_globals(); FftSea.declare_globals(); MoverShade.declare_globals(); SeaFloorMap.declare_globals(); SeaMirror.declare_globals(); SeaSurface.globals()
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	WorldRoot.level_water = {"coral_grain": 1.0}; RenderingServer.global_shader_parameter_set("reef_coral_grain", 1.0); RenderingServer.global_shader_parameter_set("reef_coral_lit", 0.6)
	for q in LIGHT: if q != "sun": RenderingServer.global_shader_parameter_set(q, LIGHT[q])
	vp.size = Vector2i(1150, 720); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; vp.add_child(env)
	var eye := CameraAttributesPhysical.new(); eye.exposure_aperture = 2.0; eye.exposure_sensitivity = 100.0; eye.exposure_shutter_speed = 1.0 / (1.2 * EXPOSED * 4.0); env.camera_attributes = eye
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 1.0; sun.light_intensity_lux = LIGHT.sun; vp.add_child(sun); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.7, 0.8); env.environment.ambient_light_energy = 0.3; env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; OwnLight.declare_globals(); OwnLight.tell(sun, env.environment); OwnLight.any_shade = true
	cam.fov = 74.0; cam.far = 200.0; cam.cull_mask = 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); vp.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	for q in place.get_children(): if q is Node3D and q != cell: q.visible = false; q.process_mode = Node.PROCESS_MODE_DISABLED
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	Engine.time_scale = 0.0
	var worst := [0.0, 0.0, 0.0]; var over := []; var light := 0.0; var burnt := 0.0
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		if not v[0] in ["arrival", "ledge", "way_in"]: continue
		var a := _p(v[1]); var b := _p(v[2]); _look(a - (b - a).normalized() * 2.0 + Vector3.UP * 0.4, b)
		var on := 0; var all := 0
		for i in cell._far_now.size(): if cell.draw_mm[i].visible_instance_count > 0: all += 1; on += cell._far_now[i]
		var x := await _shot(true); var y := await _shot(false); var p := x.get_data(); var q := y.get_data(); var sum := 0; var off := 0; var lit := 0; var lit_q := 0; var white := 0; var some := 0
		for i in p.size(): var d := absi(p[i] - q[i]); sum += d; off += int(d > 30); lit += p[i]; lit_q += q[i]; white += int(q[i] > 253); some += int(q[i] > 2)
		var n := float(maxi(some, 1)); worst = [maxf(worst[0], sum / n), maxf(worst[1], absf(lit - lit_q) / n), maxf(worst[2], off / n)]; light = maxf(light, lit_q / n); if sum / n > MEAN: over.append(v[0]); burnt = maxf(burnt, white / n)
		print("  %s: %d of %d batches far, mean difference %.3f, the whole %+.3f, %.3f %% more than 30 apart; mean light %.1f, %.1f %% burnt out, corals on %.0f %% of the picture" % [v[0], on, all, sum / n, (lit - lit_q) / n, 100.0 * off / n, lit_q / n, 100.0 * white / n, 100.0 * n / p.size()])
		if out != "": x.save_png(out.path_join(v[0] + "_own.png")); y.save_png(out.path_join(v[0] + "_godot.png"))
	# the sea's mirror and the floor map draw at exposure 1, with an even light of their own (SeaFloorMap.set_ambient): once more as such a camera sees it
	var his := env.environment.duplicate(); his.ambient_light_energy /= EXPOSED; his.tonemap_exposure = EXPOSED; var plain := CameraAttributesPhysical.new(); plain.exposure_aperture = 22.0; plain.exposure_shutter_speed = 1.0 / (1.2 * 22.0 * 22.0)
	var had := [cam.cull_mask, cam.environment, env.camera_attributes]; cam.cull_mask = 1 << (SeaMirror.MIRROR_LAYER - 1); sun.layers |= cam.cull_mask; cam.environment = his; env.camera_attributes = plain
	await _shot(false); var i1 := await _shot(true); var i2 := await _shot(false); var m1 := i1.get_data(); var m2 := i2.get_data(); if out != "": i1.save_png(out.path_join("mirror_own.png")); i2.save_png(out.path_join("mirror_godot.png"))
	cam.cull_mask = had[0]; cam.environment = had[1]; env.camera_attributes = had[2]
	var gap := 0; var bright := 0; var there := 1; for i in m1.size(): if m2[i] > 2: gap += absi(m1[i] - m2[i]); bright += m2[i]; there += 1
	_ok("OL3", float(gap) / there < MEAN and bright / there > 40, "as the sea's mirror sees them: mean difference %.3f of 255, mean light %.1f" % [float(gap) / there, float(bright) / there])
	_ok("OL0", light > 40.0 and burnt < 0.05, "mean light of the corals %.1f of 255, %.1f %% of their values burnt out" % [light, 100.0 * burnt])
	_ok("OL1", over.is_empty() and worst[1] < SHIFT and worst[2] < FAR_OFF, "mean difference at most %.3f of 255, too much at %s; the whole lighter or darker by %.3f, %.3f %% more than 30 apart" % [worst[0], over, worst[1], 100.0 * worst[2]])
	var own: Node3D = load("res://adapters/godot/own_light_place.gd").follow(place); own.set_process(false); cell.visible = false; for q in cell._rids: if q.is_valid(): RenderingServer.instance_set_visible(q, false)
	for q in place.get_children(): if q is Node3D and q != cell: q.visible = true
	if place.soft: place.soft.visible = false
	if place.bodies: place.bodies.visible = false
	var most := 0.0; var shift := 0.0; var wide := 0.0; var none: int = own.mats.values().filter(func(s): return own.own_of(s) == null).size(); var shine := 0.0
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		if not v[0] in ["arrival", "ledge", "way_in"]: continue
		cam.look_at_from_position(_p(v[1]), _p(v[2])); var two := []
		for want in [true, false]:
			own.wear(want); for k in 3: await process_frame
			await RenderingServer.frame_post_draw; var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); two.append(im); if out != "": im.save_png(out.path_join("%s_stones_%s.png" % [v[0], "own" if want else "godot"]))
		var p: PackedByteArray = two[0].get_data(); var q: PackedByteArray = two[1].get_data(); var sum := 0; var all := 0; var off := 0; var lit := 0; var n := 1
		for i in p.size(): if maxi(p[i], q[i]) > 2: n += 1; sum += absi(p[i] - q[i]); all += p[i] - q[i]; off += int(absi(p[i] - q[i]) > 30); lit += q[i]
		most = maxf(most, float(sum) / n); shift = maxf(shift, absf(float(all) / n)); wide = maxf(wide, float(off) / n); shine = maxf(shine, float(lit) / n); print("  %s, stones and sand: mean difference %.3f, the whole %+.3f, %.3f %% more than 30 apart, mean light %.1f" % [v[0], float(sum) / n, float(all) / n, 100.0 * off / n, float(lit) / n])
	_ok("OL2", own.mats.size() > 3 and none == 0 and shine > 40.0 and most < MEAN and shift < SHIFT and wide < FAR_OFF, "%d materials of rock and sand, %d without a program of their own; mean difference at most %.3f of 255, the whole %.3f, %.3f %% more than 30 apart" % [own.mats.size(), none, most, shift, 100.0 * wide])
	print("OWN_LIGHT %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))

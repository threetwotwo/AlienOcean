## The corals' short program 0.1.0 (speed thread, 28 Dec 2026): a batch of corals farther off than its fine detail shows wears a program without cups, grain and swellings (ReefCell.far_program). Nothing may change in the picture.
##   CF1 the calm garden's corals under the sun, from its views, with the short program where the cell wants it and with the whole one everywhere: the same picture (mean difference under .02 of 255, no pixel over 6)
##   CF2 it is worth it: at each view at least half of the coral batches drawn wear it
##   CF3 a batch she comes close to wears the whole one again: 1 m before a coral none within 2 m has the short one
##   --fault = the limit cut to a third (the short one worn where the detail still shows): CF1 must fail
## Needs a renderer (lavapipe will do), about two minutes. xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_coral_far.gd [-- --fault] [--out <folder>]
extends SceneTree
const DIR := "res://sandboxes/calm_garden/"
var bad := 0; var cell: ReefCell; var vp := SubViewport.new(); var cam := Camera3D.new()
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _shot(short: bool) -> Image:
	ReefCell.far_program = short; cell._wear_far(true)
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); return im

func _look(eye: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(eye, to)
	for m in ReefCell._mats: m.set_shader_parameter("morph_eye", eye)
	cell.pick_now(eye, cell.view_of(cam, ReefCell.TURN_DEG))

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var u := OS.get_cmdline_user_args(); var fault := "--fault" in u; var out := u[u.find("--out") + 1] if "--out" in u else ""
	WorldRoot.declare_globals(); FftSea.declare_globals(); MoverShade.declare_globals(); SeaFloorMap.declare_globals(); SeaMirror.declare_globals(); SeaSurface.globals()
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	WorldRoot.level_water = {"coral_grain": 1.0}; RenderingServer.global_shader_parameter_set("reef_coral_grain", 1.0); RenderingServer.global_shader_parameter_set("reef_coral_lit", 0.6)
	vp.size = Vector2i(1150, 720); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; env.environment.tonemap_exposure = 1.0; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 2.0; vp.add_child(sun)
	cam.fov = 74.0; cam.far = 200.0; cam.cull_mask = 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); vp.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	for q in place.get_children(): if q is Node3D and q != cell: q.visible = false; q.process_mode = Node.PROCESS_MODE_DISABLED
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	Engine.time_scale = 0.0
	if fault: for i in cell._fine_m.size(): cell._fine_m[i] *= 0.33
	var short_least := 1.0; var worst := [0.0, 0]; var light := 0.0
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		if not v[0] in ["arrival", "ledge", "way_in"]: continue
		var a := _p(v[1]); var b := _p(v[2]); _look(a - (b - a).normalized() * 2.0 + Vector3.UP * 0.4, b)
		var on := 0; var all := 0
		for i in cell._far_now.size(): if cell.draw_mm[i].visible_instance_count > 0: all += 1; on += cell._far_now[i]
		short_least = minf(short_least, float(on) / maxi(all, 1))
		var x := await _shot(true); var y := await _shot(false); var p := x.get_data(); var q := y.get_data(); var sum := 0; var most := 0; var lit := 0
		for i in p.size(): var d := absi(p[i] - q[i]); sum += d; most = maxi(most, d); lit += p[i]
		worst = [maxf(worst[0], float(sum) / p.size()), maxi(worst[1], most)]; light = maxf(light, float(lit) / p.size())
		print("  %s: %d of %d batches short, mean difference %.4f, most %d, mean light %.1f" % [v[0], on, all, float(sum) / p.size(), most, float(lit) / p.size()])
		if out != "": x.save_png(out.path_join(v[0] + "_short.png")); y.save_png(out.path_join(v[0] + "_whole.png"))
	_ok("CF1", worst[0] < 0.02 and worst[1] <= 6 and light > 5.0, "mean difference %.4f, most %d of 255 (mean light of the picture %.1f)" % [worst[0], worst[1], light])
	_ok("CF2", short_least >= 0.5, "at the least %.0f %% of the batches wear the short program" % (100.0 * short_least))
	var i0 := 0; for i in cell.seat.size(): if cell.radius[i] > 0.3 and cell.seat[i].distance_to(_p([2, 8, -8.5])) < cell.seat[i0].distance_to(_p([2, 8, -8.5])): i0 = i
	_look(cell.seat[i0] + Vector3(1.0, 0.6, 0.0), cell.seat[i0]); var wrong := 0; var near := 0
	for m in cell.draw_mm.size():
		for j in cell._eye_rows[m]:
			if cell.seat[cell.draw_ids[m][j]].distance_to(cam.position) < 2.0: near += 1; wrong += cell._far_now[m]
	_ok("CF3", near > 0 and wrong == 0, "%d corals within 2 m, %d of them with the short program" % [near, wrong])
	print("CORAL_FAR %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))

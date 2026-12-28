## The corals' short program 0.2.0 (speed thread, 28 Dec 2026): a batch of corals farther off than its fine detail shows wears a program without cups, grain and swellings, its paint and soft light worked out once per corner
## of its triangles, not for every pixel (ReefCell.far_program). Nobody may see it.
##   CF1 the calm garden's corals under the sun, from its views, with the short program where the cell wants it and with the whole one everywhere: the same picture (MEAN, SHIFT, FAR_OFF; fine twigs a pixel wide sparkle one way or the other)
##   CF0 the picture CF1 looks at is lit as in the game and not burnt out: until 28 Dec evening nine tenths of it were plain white (a sun of 200,000 lux), and white is always like white
##   CF2 it is worth it: at each view at least half of the coral batches drawn wear it
##   CF3 a batch she comes close to wears the whole one again: 1 m before a coral none within 2 m has the short one
##   --fault = the limit cut to a third (the short one worn where the detail still shows): CF1 must fail
## Needs a renderer (lavapipe will do), about two minutes. xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_coral_far.gd [-- --fault] [--out <folder>]
extends SceneTree
const DIR := "res://sandboxes/calm_garden/"
const MEAN := {"arrival": 2.6, "ledge": 1.0, "way_in": 3.6}      # of 255, the mean difference on the corals, a view its own: 28 Dec 2.1, .6, 3.2 (more where they are far and their twigs a pixel wide; with the fault the ledge has 1.6). In the bare sun of this test; with the game's water and shade over them about a third of it
const SHIFT := 0.8; const FAR_OFF := 0.01      # how much lighter or darker the corals are as a whole; the share of values more than 30 apart
const LIGHT := {"sun": 2.0, "water_es0": 1.5, "water_ek0": 1.0}      # lux at exposure 1: the sun itself, its light in the water, the sky's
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
	for q in ["water_es0", "water_ek0"]: RenderingServer.global_shader_parameter_set(q, LIGHT[q])
	vp.size = Vector2i(1150, 720); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 1.0; sun.light_intensity_lux = LIGHT.sun; vp.add_child(sun)
	cam.fov = 74.0; cam.far = 200.0; cam.cull_mask = 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); vp.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	for q in place.get_children(): if q is Node3D and q != cell: q.visible = false; q.process_mode = Node.PROCESS_MODE_DISABLED
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	Engine.time_scale = 0.0
	if fault: for i in cell._fine_m.size(): cell._fine_m[i] *= 0.33
	var short_least := 1.0; var worst := [0.0, 0.0, 0.0]; var over := []; var light := 0.0; var burnt := 0.0
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		if not v[0] in ["arrival", "ledge", "way_in"]: continue
		var a := _p(v[1]); var b := _p(v[2]); _look(a - (b - a).normalized() * 2.0 + Vector3.UP * 0.4, b)
		var on := 0; var all := 0
		for i in cell._far_now.size(): if cell.draw_mm[i].visible_instance_count > 0: all += 1; on += cell._far_now[i]
		short_least = minf(short_least, float(on) / maxi(all, 1))
		var x := await _shot(true); var y := await _shot(false); var p := x.get_data(); var q := y.get_data(); var sum := 0; var off := 0; var lit := 0; var lit_q := 0; var white := 0; var some := 0
		for i in p.size(): var d := absi(p[i] - q[i]); sum += d; off += int(d > 30); lit += p[i]; lit_q += q[i]; white += int(q[i] > 253); some += int(q[i] > 2)
		var n := float(maxi(some, 1)); worst = [maxf(worst[0], sum / n), maxf(worst[1], absf(lit - lit_q) / n), maxf(worst[2], off / n)]; light = maxf(light, lit_q / n); if sum / n > MEAN[v[0]]: over.append(v[0]); burnt = maxf(burnt, white / n)
		print("  %s: %d of %d batches short, mean difference %.3f, the whole %+.3f, %.3f %% more than 30 apart; mean light %.1f, %.1f %% burnt out, corals on %.0f %% of the picture" % [v[0], on, all, sum / n, (lit - lit_q) / n, 100.0 * off / n, lit_q / n, 100.0 * white / n, 100.0 * n / p.size()])
		if out != "": x.save_png(out.path_join(v[0] + "_short.png")); y.save_png(out.path_join(v[0] + "_whole.png"))
	_ok("CF0", light > 40.0 and burnt < 0.05, "mean light of the corals %.1f of 255, %.1f %% of their values burnt out" % [light, 100.0 * burnt])
	_ok("CF1", over.is_empty() and worst[1] < SHIFT and worst[2] < FAR_OFF, "mean difference at most %.3f of 255, too much at %s; the whole lighter or darker by %.3f, %.3f %% more than 30 apart" % [worst[0], over, worst[1], 100.0 * worst[2]])
	_ok("CF2", short_least >= 0.5, "at the least %.0f %% of the batches wear the short program" % (100.0 * short_least))
	var i0 := 0; for i in cell.seat.size(): if cell.radius[i] > 0.3 and cell.seat[i].distance_to(_p([2, 8, -8.5])) < cell.seat[i0].distance_to(_p([2, 8, -8.5])): i0 = i
	_look(cell.seat[i0] + Vector3(1.0, 0.6, 0.0), cell.seat[i0]); var wrong := 0; var near := 0
	for m in cell.draw_mm.size():
		for j in cell._eye_rows[m]:
			if cell.seat[cell.draw_ids[m][j]].distance_to(cam.position) < 2.0: near += 1; wrong += cell._far_now[m]
	_ok("CF3", near > 0 and wrong == 0, "%d corals within 2 m, %d of them with the short program" % [near, wrong])
	print("CORAL_FAR %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))

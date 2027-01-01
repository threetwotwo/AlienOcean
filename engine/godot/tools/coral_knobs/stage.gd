## The calm garden's corals alone under a plain sun (no stones, sand, sea: minutes instead of the whole garden's nine), from the garden's views or close to one coral. Once with and once without a picture on them (AO_KNOBS=0), then side by side.
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/coral_knobs/stage.gd -- <folder> <view of views_calm_garden.json | x,y,z@metres:heading:up> ...      (x,y,z = a coral's seat, census.gd with AO_NEAR says it)
extends "res://tests/test_coral_far.gd"
func _run() -> void:
	var u := OS.get_cmdline_user_args()
	WorldRoot.declare_globals(); FftSea.declare_globals(); MoverShade.declare_globals(); SeaFloorMap.declare_globals(); SeaMirror.declare_globals(); SeaSurface.globals()
	WorldRoot.level_water = {"coral_grain": 1.0}; RenderingServer.global_shader_parameter_set("reef_coral_grain", 1.0); RenderingServer.global_shader_parameter_set("reef_coral_lit", 0.6)
	for q in ["water_es0", "water_ek0"]: RenderingServer.global_shader_parameter_set(q, LIGHT[q])
	vp.size = Vector2i(1600, 1000); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.05, 0.25, 0.35); vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 40, 0); sun.light_energy = 1.0; sun.light_intensity_lux = LIGHT.sun; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 25.0; vp.add_child(sun)
	cam.fov = 74.0; cam.far = 200.0; cam.cull_mask = 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); vp.add_child(cam); cam.make_current(); Graphics.canvas(root, "quality")
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	for q in place.get_children(): if q is Node3D and q != cell: q.visible = false; q.process_mode = Node.PROCESS_MODE_DISABLED
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	Engine.time_scale = 0.0; var at := {}; for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): at[v[0]] = v
	for q in u.slice(1):
		if q.begins_with("walk:"):      # walk:<view>:<steps>:<metres a step>:<degrees she turns a step>: pictures in a row, to see what jumps when a coral changes its shape (tools/coral_knobs/jumps.py)
			var w := q.split(":"); var a := _p(at[w[1]][1]); var to := (_p(at[w[1]][2]) - a).normalized()
			for k in int(w[2]):
				var e := a + to * (k - int(w[2]) / 2) * float(w[3]); _look(e, e + to.rotated(Vector3.UP, deg_to_rad(float(w[4]) * (k - int(w[2]) / 2))) * 5.0); var p := await _shot(true); p.resize(960, 600, Image.INTERPOLATE_LANCZOS); p.save_png(u[0].path_join("walk_%03d.png" % k))
			continue
		if at.has(q): _look(_p(at[q][1]), _p(at[q][2]))
		else:
			var s := q.get_slice("@", 0).split_floats(","); var w := q.get_slice("@", 1).split_floats(":"); var to := Vector3(s[0], s[1], s[2]); var yaw := deg_to_rad(w[1]); var up := deg_to_rad(w[2]); var i0 := 0
			for i in cell.seat.size(): if cell.seat[i].distance_to(to) < cell.seat[i0].distance_to(to): i0 = i
			to += Vector3.UP * cell.radius[i0] * 0.35; _look(to + Vector3(sin(yaw) * cos(up), sin(up), cos(yaw) * cos(up)) * w[0], to)
		var tris := 0; for m in cell.draw_mm.size(): if cell.draw_mm[m].mesh != null: tris += cell.draw_mm[m].visible_instance_count * cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3
		var im := await _shot(true); im.save_png(u[0].path_join(q.replace(",", "_").replace(":", "_").replace("@", "_at_") + ".png")); print("STAGE %s: %d thousand coral triangles" % [q, tris / 1000])
	print("STAGE done"); OS.kill(OS.get_process_id())

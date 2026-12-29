## A coral in the real garden from chosen spots: today's fine shape, its coarse one, and a smooth body with its knob map (README.md, step 4). Kept beside the speed test, whose place it draws.
extends "res://tools/perf_runner/place_time.gd"
func _initialize() -> void:
	var kn := OS.get_environment("KNOBS").split("="); var b := OS.get_environment("KNOB_DIR").path_join(kn[1]); var im := Image.load_from_file(b + ".png"); im.generate_mipmaps()
	ReefCell.knobs[kn[0] + ".glb"] = [(load(b + ".res") as ArrayMesh).duplicate(), ImageTexture.create_from_image(im), 6.0]; super()
func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	while Kept._busy >= 0 or not Kept._todo.is_empty(): await process_frame
	m.ui.visible = false; if g.girl.mq: g.girl.mq.visible = false
	for n in root.find_children("AtlasPlug", "Node", true, false): n.visible = false
	var place: ScenePlace = null
	for q in root.find_children("*", "Node3D", true, false): if q is ScenePlace and not q.part: place = q
	var cell := place.cell; var seat := Vector3.ZERO; var mine := []
	for i in cell.draw_mm.size(): if OS.get_environment("KNOBS").get_slice("=", 0) in cell._file(i): seat = cell.to_global(cell.seat[cell.draw_ids[i][0]]) if cell.is_inside_tree() else cell.seat[cell.draw_ids[i][0]]; mine.append(i)
	print("PINK seat ", seat, " entries ", mine.map(func(i): return [i, cell.draw_tier[i], cell.draw_win[i], cell._win[i]]))
	process_frame.connect(_pin); hold = true; var was := cell.draw_win.duplicate(); var file: String = cell._file(mine[0]); var held: Array = ReefCell.knobs[file]
	var coarse: Mesh = place._read("res://assets/world/lagoon_keyframe/style_nemo/" + file.trim_suffix(".glb") + "_l1.glb").drawn[0][0]; coarse.resource_name = file; print("PINK coarse has ", coarse.get_faces().size() / 3)
	# what to draw: lines "metres:heading:up:shapes" (shapes: any of today,coarse,new) in next.txt beside the pictures, read again and again until it says quit
	var f_: String = a["--out"].path_join("next.txt"); var had := 0
	while true:
		var ls := FileAccess.get_file_as_string(f_).strip_edges().split("\n", false)
		if had >= ls.size(): await process_frame; OS.delay_msec(300); continue
		var q := ls[had].split(":"); had += 1
		if q[0] == "quit": break
		var d := float(q[0]); var yaw := deg_to_rad(float(q[1])); var up := deg_to_rad(float(q[2])); to_ = seat + Vector3(0, 0.9, 0); at_ = to_ + Vector3(sin(yaw) * cos(up), sin(up), cos(yaw) * cos(up)) * d; stand_ = at_ + Vector3(0, 0.3, 0) + (at_ - to_).normalized() * 2.0; pinned = true
		for k in q[3].split(","):
			_wear(cell, mine, was, k, held, coarse, file); for i in 10: await process_frame
			_wear(cell, mine, was, k, held, coarse, file); for i in 3: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a["--out"].path_join("p_%s_%s_%s_%s.png" % [q[0], q[1], q[2], k])); print("PINK ", k, " ", ls[had - 1])
	print("PINK done"); OS.kill(OS.get_process_id())
func _wear(cell, mine: Array, was, k: String, held: Array, coarse: Mesh, file: String) -> void:
	for i in mine:
		if cell.draw_tier[i] == 0: cell.draw_win[i] = Vector3(0.0, 1e3 if k == "today" else 1e-4, 0.0)
		elif cell.draw_tier[i] == 1: cell.draw_win[i] = Vector3(1e3 if k == "today" else 1e-4, 2e3, 0.0); cell.draw_mm[i].mesh = coarse if k == "coarse" else held[0]
		else: cell.draw_win[i] = Vector3(2e3, 2e3 + 1.0, was[i].z)
	if k == "coarse": ReefCell.knobs.erase(file)
	else: ReefCell.knobs[file] = held
	cell._fpx = 0.0; cell._look_eye = Vector3(1e9, 1e9, 1e9); cell._wear_far(true)

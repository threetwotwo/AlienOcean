## Sand in place 0.1.0 (28 Dec 2026, sand thread): the lab's marks (tools/sand_lab.gd) on the calm lagoon's own floor, in a copy of the lagoon (tools/stage.gd), beside today's sand.
## AT="4" seconds; the marks lie round STAGE=x,z (world); CAM=dx,height,dz,fov looks at them from there; also draws each picture without marks (n_*.png). Else as tools/stage.gd
extends "res://tools/stage.gd"
const Lab := preload("res://tools/sand_lab.gd")
var marks: SandMarks; var lab
func _run() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	var what := _env("STAGE", "21,10"); await _place(what); var f := what.split_floats(",")
	marks = SandMarks.new(); root.add_child(marks); await physics_frame
	_join_all(); var o := _open_sand(f); print("SAND floor ", o)
	if o == Vector3.INF: quit(1); return
	var c := _env("CAM", "0.15,0.7,0.95,48").split_floats(",")
	cam.look_at_from_position(o + Vector3(c[0], c[1], c[2]), o, Vector3.UP); wr.set_fov(c[3]); wr.apply(cam.global_position.y)
	var t := 0.0
	for s in _env("AT", "4").split(",", false):
		while t < float(s): _shapes(o, t); marks.tick(1.0 / 60.0); t += 1.0 / 60.0; root.disable_3d = t < float(s) - 0.02; await process_frame
		root.disable_3d = false
		for k in 2:
			marks.visible = k == 0
			for i in 8: await process_frame
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [_env("OUT"), ["m", "n"][k], s]); print("SAND picture ", Time.get_ticks_msec() / 1000)
		marks.visible = true
	quit()
func _join_all() -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_active_material(0) as ShaderMaterial if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null
		if m != null and m.shader == ground.shader and mi.find_children("*", "StaticBody3D", false, false).size() > 0: marks.join(mi, m)
	print("SAND grounds ", marks.grounds.size())
## the nearest open sand, free of stones for so many m round
func _open_sand(f: PackedFloat64Array, wide := 0.7) -> Vector3:
	for k in 1200:
		var a := k * 2.4; var x := f[0] + cos(a) * 0.25 * sqrt(k); var z := f[1] + sin(a) * 0.25 * sqrt(k); var h := marks.floor_at(x, z, 3.0, 40.0)
		if h.is_empty(): continue
		var free := true
		for q in 8: if marks.floor_at(x + cos(q * 0.785) * wide, z + sin(q * 0.785) * wide, 3.0, 40.0).is_empty(): free = false; break
		if free: return Vector3(x, h[0], z)
	return Vector3.INF
func _shapes(o: Vector3, t: float) -> void:
	var y := func(x: float, z: float) -> float: var q := marks.floor_at(x, z, o.y + 0.6); return q[0] if not q.is_empty() else o.y
	var ball := func(who, x: float, z: float, r: float, deep: float) -> void: var h: float = y.call(o.x + x, o.z + z); marks.press(who, Vector3(o.x + x, h + r, o.z + z), r, deep, h)
	if lab == null: lab = Lab.Shapes.new()
	lab.play(t, 1.0 / 60.0, ball, func(x, z, dir, r, pit, up): marks.blow(Vector3(o.x + x, y.call(o.x + x, o.z + z), o.z + z), dir, r, pit, up), marks)

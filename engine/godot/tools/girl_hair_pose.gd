## Her game hair on another body: settles the locks of girl_hair.gd on a head that stands still anywhere (a key picture's pose) and saves them as one unmoving mesh.
## Run: godot --headless --path . -s res://tools/girl_hair_pose.gd -- PLACE.json OUT.res [OUT.raw]      (HAIR_DIR=folder of girl_hair_build.gd: another shape than the game's)
## PLACE.json: {"head": [12 numbers: x, y, z axes and origin of the move from her arms-out pose to the picture, Godot metres], "solids": [[ax, ay, az, bx, by, bz, radius], ...], "seconds": 6, "glide": [m/s x, y, z] = how she moves through the water, so her hair trails}
extends SceneTree
const Hair := preload("res://adapters/godot/girl_hair.gd")
func _initialize() -> void: _run()
func _run() -> void:
	var u := OS.get_cmdline_user_args(); var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(u[0])); var q: Array = j.head
	var x := Transform3D(Basis(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), Vector3(q[6], q[7], q[8])), Vector3(q[9], q[10], q[11])); var so := []
	for s in j.get("solids", []): so.append([Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5]), s[6]])
	var h := Hair.new(); if OS.has_environment("HAIR_DIR"): h.dir = OS.get_environment("HAIR_DIR").path_join("")
	root.add_child(h); await process_frame; h.load_from(Transform3D())
	var gl: Array = j.get("glide", [0, 0, 0]); var v0 := Vector3(gl[0], gl[1], gl[2]); var N := int(60 * float(j.get("seconds", 6.0)))
	for i in N:      # gliding, she comes to her place in the picture with the last step
		var o := v0 * (i + 1 - N) / 60.0; h.step(x.translated(o), so.map(func(c): return [c[0] + o, c[1] + o, c[2]]), 1.0 / 60.0)
	var a: Array = h.mi[0].mesh.surface_get_arrays(0); var sk: Skeleton3D = h.skel; var m: Array[Transform3D] = [x]
	for i in h.n:
		for k in Hair.NJ: var b: int = 1 + i * Hair.NJ + k; m.append(x * sk.get_bone_global_pose(b) * Transform3D(Basis(), -h.rest[i * (Hair.NJ + 1) + k]))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var per := bo.size() / v.size()
	for i in v.size():
		var p := Vector3.ZERO; var nn := Vector3.ZERO; var tt := Vector3.ZERO; var t0 := Vector3(t[4 * i], t[4 * i + 1], t[4 * i + 2])
		for k in per:
			var c := w[i * per + k]
			if c > 0.0: var g: Transform3D = m[bo[i * per + k]]; p += c * (g * v[i]); nn += c * (g.basis * n[i]); tt += c * (g.basis * t0)
		v[i] = p; n[i] = nn.normalized(); tt = tt.normalized(); t[4 * i] = tt.x; t[4 * i + 1] = tt.y; t[4 * i + 2] = tt.z
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_BONES] = null; a[Mesh.ARRAY_WEIGHTS] = null
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); ResourceSaver.save(am, u[1], ResourceSaver.FLAG_COMPRESS); print("posed ", v.size(), " points ", am.get_aabb())
	if u.size() > 2: var f := FileAccess.open(u[2], FileAccess.WRITE); f.store_32(v.size()); f.store_32(a[Mesh.ARRAY_INDEX].size()); f.store_buffer(v.to_byte_array()); f.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array()); f.store_buffer((a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array()); f.close()
	quit()

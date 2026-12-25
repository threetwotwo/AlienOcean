extends SceneTree
## A coral library's meshes as plain arrays and back, so that a python tool can mend a finished library without its .glb files (hero corals, 25 Dec 2026).
## godot --headless --path . --script res://tools/reef/mesh_arrays.gd -- out <res://.../lib> <work dir> <name begins with,...>      meshes -> <work dir>/<mesh>.bin
## godot --headless --path . --script res://tools/reef/mesh_arrays.gd -- add <res://.../lib> <work dir>                            <mesh>.add.bin (the same layout) is joined to that mesh
## Layout: two u32 (corners, indices), then positions, normals (3 x f32), colours (4 x f32), indices (i32).
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var lib := a[1].path_join("meshes"); var dir := a[2]; var n := 0
	for f in DirAccess.get_files_at(lib):
		if not f.ends_with(".res"): continue
		var name_ := f.get_basename(); var src := dir.path_join(name_ + ".add.bin")
		if a[0] == "out" and not Array(a[3].split(",")).any(func(s: String) -> bool: return name_.begins_with(s)): continue
		if a[0] == "add" and not FileAccess.file_exists(src): continue
		var m: ArrayMesh = ResourceLoader.load(lib.path_join(f), "", ResourceLoader.CACHE_MODE_IGNORE); var q := m.surface_get_arrays(0)
		var V: PackedVector3Array = q[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = q[Mesh.ARRAY_NORMAL]; var C: PackedColorArray = q[Mesh.ARRAY_COLOR]; var I: PackedInt32Array = q[Mesh.ARRAY_INDEX]
		if a[0] == "out":
			var o := FileAccess.open(dir.path_join(name_ + ".bin"), FileAccess.WRITE); o.store_32(V.size()); o.store_32(I.size())
			for b in [V, N, C, I]: o.store_buffer(b.to_byte_array())
		else:
			var r := FileAccess.open(src, FileAccess.READ); var nv := r.get_32(); var ni := r.get_32(); var old := V.size()
			V.append_array(r.get_buffer(nv * 12).to_vector3_array()); N.append_array(r.get_buffer(nv * 12).to_vector3_array()); C.append_array(r.get_buffer(nv * 16).to_color_array())
			for i in r.get_buffer(ni * 4).to_int32_array(): I.append(i + old)
			q[Mesh.ARRAY_VERTEX] = V; q[Mesh.ARRAY_NORMAL] = N; q[Mesh.ARRAY_COLOR] = C; q[Mesh.ARRAY_INDEX] = I
			if q[Mesh.ARRAY_TANGENT] != null: var t: PackedFloat32Array = q[Mesh.ARRAY_TANGENT]; for i in nv: t.append_array(PackedFloat32Array([1, 0, 0, 1])); q[Mesh.ARRAY_TANGENT] = t
			for u in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:      # no cups on bare stone
				if q[u] != null: var w: PackedVector2Array = q[u]; w.resize(old + nv); q[u] = w
			var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q); out.resource_name = m.resource_name
			if ResourceSaver.save(out, lib.path_join(f)) != OK: push_error("save " + f); quit(1); return
		n += 1
	print("meshes %d" % n); quit()

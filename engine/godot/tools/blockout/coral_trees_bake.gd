## Bakes the giant coral trees for the game (23 Dec 2026): raw meshes from tools/blockout/coral_trees_level.py -> Godot meshes with levels of detail (meshoptimizer, as
## GlbLoader does at load), packed, and their solid shapes. Run: godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <out folder>
extends SceneTree

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var from := u[0]; var to := u[1]; DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		if not f.ends_with(".raw"): continue
		var b := FileAccess.open(from.path_join(f), FileAccess.READ); var nv := b.get_32(); var ni := b.get_32(); var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_COLOR] = b.get_buffer(nv * 16).to_color_array(); arr[Mesh.ARRAY_INDEX] = b.get_buffer(ni * 4).to_int32_array()
		var name_ := f.get_basename()
		if name_.ends_with("_col"):
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var fs := PackedVector3Array(); fs.resize(ni)
			for k in ni: fs[k] = v[arr[Mesh.ARRAY_INDEX][k]]
			var c := ConcavePolygonShape3D.new(); c.backface_collision = true; c.set_faces(fs); ResourceSaver.save(c, to.path_join(name_ + ".res"), ResourceSaver.FLAG_COMPRESS)
		else:
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "tree", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); im.generate_lods(25.0, 60.0, [])
			var m := im.get_mesh(); var l := []
			for q in im.get_surface_lod_count(0): l.append(im.get_surface_lod_indices(0, q).size() / 3)
			ResourceSaver.save(m, to.path_join(name_ + ".res"), ResourceSaver.FLAG_COMPRESS); print("BAKED ", name_, " ", ni / 3, " levels ", l)
	quit()

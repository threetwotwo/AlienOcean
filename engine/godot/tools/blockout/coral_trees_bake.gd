## Bakes the giant coral trees for the game (23 Dec 2026): raw meshes from tools/blockout/coral_trees_level.py -> Godot meshes with levels of detail (meshoptimizer, as
## GlbLoader does at load), packed, and their solid shapes. Run: godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <out folder> [level whose corals to pack]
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
	_life(to.path_join("life.res"), u[2] if u.size() > 2 else "coral_trees")
	quit()

## The small corals the level stands on its trees' feet, taken out of the reef library (assets/world/reef/lib_kit, grown by tools/reef/kit) into one file: name -> {D, tilt, from: [m], mesh: [near to far]}
func _life(to: String, level: String) -> void:
	var LIB := "res://assets/world/reef/%s/" % ("lib_kit" if level == "coral_trees" else "lib_garden8")
	if not FileAccess.file_exists(LIB + "library.json"): print("no reef library here: life.res stays as it is"); return
	var lib: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIB + "library.json")).meshes; var kit := {}
	for q: Array in JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/%s/profile.json" % level)).forest.life:
		if kit.has(q[0]): continue
		var e: Dictionary = lib[q[0]]; var one := {"D": float(e.D), "tilt": float(e.tilt), "from": [], "mesh": []}
		for c in e.chain.size():
			var f := "%smeshes/%s_l%d.res" % [LIB, q[0], c]
			if ResourceLoader.exists(f): one["from"].append(float(e.chain[c].from_m)); one["mesh"].append((load(f) as Mesh).duplicate())
		kit[q[0]] = one
	var r := Resource.new(); r.set_meta("kit", kit); r.set_meta("material", (load(LIB + "reef.tres") as Material).duplicate()); print("BAKED life ", kit.size(), " corals ", error_string(ResourceSaver.save(r, to, ResourceSaver.FLAG_COMPRESS)))

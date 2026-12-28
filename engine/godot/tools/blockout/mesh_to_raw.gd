## Baked level meshes back to the raw files the blockout's Python tools read (points, normals, paint, triangles; the other way round: coral_trees_bake.gd). For stones whose raw files of the day are gone.
## Run: godot --headless --path . --script res://tools/blockout/mesh_to_raw.gd -- <folder of .res> <out folder> <name or start of a name with *> [more names]
extends SceneTree

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); DirAccess.make_dir_recursive_absolute(u[1])
	for f in DirAccess.get_files_at(u[0]):
		if not f.ends_with(".res") or not Array(u.slice(2)).any(func(k: String) -> bool: return f.get_basename().match(k)): continue
		var m := load(u[0].path_join(f)) as Mesh
		if m == null: continue
		var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var c := PackedColorArray()
		if a[Mesh.ARRAY_COLOR] != null: c = a[Mesh.ARRAY_COLOR]
		if c.is_empty(): c.resize(v.size()); c.fill(Color.WHITE)
		var o := FileAccess.open(u[1].path_join(f.get_basename() + ".raw"), FileAccess.WRITE); o.store_32(v.size()); o.store_32(i.size())
		o.store_buffer(v.to_byte_array()); o.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array()); o.store_buffer(c.to_byte_array()); o.store_buffer(i.to_byte_array()); print("RAW ", f, " ", i.size() / 3, " triangles")
	quit()

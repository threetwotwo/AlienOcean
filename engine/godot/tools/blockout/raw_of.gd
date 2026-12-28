## The way back of coral_trees_bake.gd: a baked wall's drawn surface (its finest level, points, normals, colours) as the raw piece the tools read. So a step that comes after a wall's build works on the very
## surface the game draws, without the minutes of building it again. Run: godot --headless --path . --script res://tools/blockout/raw_of.gd -- <folder of .res> <out folder> <begins with>
extends SceneTree

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); DirAccess.make_dir_recursive_absolute(u[1])
	for f in DirAccess.get_files_at(u[0]):
		if not f.begins_with(u[2]) or not f.ends_with(".res") or f.ends_with("_col.res") or f.ends_with("_shade.res") or f.ends_with("_polyps.res"): continue
		var r := load(u[0].path_join(f)); var to := u[1].path_join(f.get_basename())
		if r is Mesh: _raw(r, to + ".raw"); continue
		var k := 0      # a giant comes in blocks, with the polyps and the measure of each strand
		for m: Mesh in r.get_meta("parts"): _raw(m, "%s.part%02d.raw" % [to.trim_suffix("_parts"), k]); k += 1
	print("RAW ", DirAccess.get_files_at(u[1]).size()); quit()

func _raw(m: Mesh, to: String) -> void:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var b := FileAccess.open(to, FileAccess.WRITE); b.store_32(v.size()); b.store_32(i.size()); b.store_buffer(v.to_byte_array()); b.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array()); b.store_buffer((a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array()); b.store_buffer(i.to_byte_array())
	if a[Mesh.ARRAY_TEX_UV] != null: b.store_buffer((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	if a[Mesh.ARRAY_CUSTOM0] != null: b.store_buffer((a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).to_byte_array())
	b.close()

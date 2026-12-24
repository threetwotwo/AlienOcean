## The long ridges of old wood on the giant coral trees (24 Dec 2026), as the Blender key frame's trees have them (its treeskin.py): laid into the skin itself, up to 10 cm high, so that they cost the
## chip nothing. The first run writes the trees' skins out, tools/blockout/tree_grain.py lays the ridges, the second run packs them again with their far levels. Once for each bake of the trees:
##   godot --headless --path . --script res://tools/blockout/tree_grain.gd -- out res://assets/world/coral_trees <work folder>
##   python3 tools/blockout/tree_grain.py <work folder>
##   godot --headless --path . --script res://tools/blockout/tree_grain.gd -- in res://assets/world/coral_trees <work folder>
extends SceneTree
const GIANTS := ["grandmother", "sisters", "fallen", "tiptoe"]      # one swims right beside these; the wood of the others is seen from further off, and a finer skin on 81 trees would be too much for the chip

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var dir := u[1]; var work := u[2]; DirAccess.make_dir_recursive_absolute(work)
	for f in DirAccess.get_files_at(dir):
		var name_ := f.get_basename()
		if f.get_extension() != "res" or not name_ in GIANTS: continue
		var m: ArrayMesh = load(dir.path_join(f)); var a := m.surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n := V.size()
		if u[0] == "out":
			var h := FileAccess.open(work.path_join(name_ + ".skin"), FileAccess.WRITE); h.store_32(n); h.store_32((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()); h.store_buffer(V.to_byte_array()); h.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array()); h.store_buffer((a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array()); h.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array()); continue
		if m.has_meta("grain"): print(name_, " has its ridges already"); continue
		var g := FileAccess.open(work.path_join(name_ + ".grain"), FileAccess.READ); n = g.get_32(); var ni := g.get_32(); a.fill(null)
		a[Mesh.ARRAY_VERTEX] = g.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = g.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_COLOR] = g.get_buffer(n * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = g.get_buffer(ni * 4).to_int32_array()
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "tree", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); im.generate_lods(25.0, 60.0, [])      # as tools/blockout/coral_trees_bake.gd
		var l := []; for q in im.get_surface_lod_count(0): l.append(im.get_surface_lod_indices(0, q).size() / 3)
		var o := im.get_mesh(); o.set_meta("grain", 1)
		print("GRAIN ", name_, " ", a[Mesh.ARRAY_INDEX].size() / 3, " levels ", l, " ", error_string(ResourceSaver.save(o, dir.path_join(f), ResourceSaver.FLAG_COMPRESS)))
	quit()

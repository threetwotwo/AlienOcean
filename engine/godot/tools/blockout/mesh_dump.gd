extends SceneTree
## Writes every triangle of a place's layered walls (record "ledges") as raw floats, for sand_over_floor.py.
## Run: godot --headless --path . -s res://tools/blockout/mesh_dump.gd -- res://sandboxes/canyons/profile.json /tmp/rock.bin
func _init():
	var a_ := OS.get_cmdline_user_args(); var p = JSON.parse_string(FileAccess.get_file_as_string(a_[0])); var f := FileAccess.open(a_[1], FileAccess.WRITE)
	for n in p.ledges.parts:
		var m = load("%s/%s.res" % [p.ledges.dir, n])
		if m == null or not (m is Mesh): print("no ", n, " ", m); continue
		for s in m.get_surface_count():
			var a = m.surface_get_arrays(s); var v: PackedVector3Array = a[0]; var ix = a[12]
			if ix == null or ix.is_empty(): ix = range(v.size())
			var o := PackedVector3Array(); o.resize(ix.size())
			for i in ix.size(): o[i] = v[ix[i]]
			f.store_buffer(o.to_byte_array())
	quit()

## Her hair, from the raw file of tools/girl_light/locks.py to what the game loads: godot --headless --path . -s res://tools/girl_hair_build.gd -- /tmp/girl_hair.raw [DIR]
## writes assets/girl/hair/girl_hair_0..2.res (one ArrayMesh a distance), girl_touch.bin (what a lock can touch) and girl_hair.json (the locks and their joints); DIR = another folder instead, for a key picture's own shape
extends SceneTree
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var dir: String = u[1].path_join("") if u.size() > 1 else "res://assets/girl/hair/"; var f := FileAccess.open(u[0], FileAccess.READ); var j: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8()); var out := {}
	DirAccess.make_dir_recursive_absolute(dir); var i := 0
	for m in j.meshes:
		var n: int = m.n; var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, n); a[Mesh.ARRAY_NORMAL] = _v3(f, n); a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
		var c := f.get_buffer(n * 16).to_float32_array(); var cc := PackedColorArray(); cc.resize(n)
		for k in n: cc[k] = Color(c[4 * k], c[4 * k + 1], c[4 * k + 2], c[4 * k + 3])
		a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_TEX_UV] = _v2(f, n); a[Mesh.ARRAY_TEX_UV2] = _v2(f, n); a[Mesh.ARRAY_BONES] = f.get_buffer(n * 32).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 32).to_float32_array()
		var t := f.get_buffer(int(m.t) * 12).to_int32_array()
		for k in range(0, t.size(), 3): var s := t[k + 1]; t[k + 1] = t[k + 2]; t[k + 2] = s      # Godot's front face runs the other way round
		a[Mesh.ARRAY_INDEX] = t; a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)      # how it lies as it was made (look/girl_hair.gdshader touch)
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS); print("hair ", i, " ", n, " points ", t.size() / 3, " triangles ", am.get_aabb())
		ResourceSaver.save(am, dir + "girl_hair_%d.res" % i, ResourceSaver.FLAG_COMPRESS); i += 1
	var b := FileAccess.open(dir + "girl_touch.bin", FileAccess.WRITE); b.store_buffer(f.get_buffer(f.get_length() - f.get_position())); b.close()      # the three rooms of what she can touch (tools/girl_light/touch.py), one after the other
	var w := FileAccess.open(dir + "girl_hair.json", FileAccess.WRITE); w.store_string(JSON.stringify({"locks": j.locks, "touch": j.touch})); w.close(); quit()
func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var b := f.get_buffer(n * 12).to_float32_array(); var o := PackedVector3Array(); o.resize(n)
	for k in n: o[k] = Vector3(b[3 * k], b[3 * k + 1], b[3 * k + 2])
	return o
func _v2(f: FileAccess, n: int) -> PackedVector2Array:
	var b := f.get_buffer(n * 8).to_float32_array(); var o := PackedVector2Array(); o.resize(n)
	for k in n: o[k] = Vector2(b[2 * k], b[2 * k + 1])
	return o

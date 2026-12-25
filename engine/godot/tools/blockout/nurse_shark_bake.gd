## Bakes the living nurse shark (tools/blockout/nurse_shark.py <src> <raw>) into one mesh with 14 bones down its back and three shapes: "lid" (eyes open), "breath", "yawn".
## Run: godot --headless --path . --script res://tools/blockout/nurse_shark_bake.gd -- <raw> <abs path>/assets/creatures/nurse_shark/body.res
extends SceneTree
const Shark := preload("res://blockout/blockout_shark.gd")
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var b := FileAccess.open(u[0], FileAccess.READ); var nv := b.get_32(); var ni := b.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_COLOR] = b.get_buffer(nv * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = b.get_buffer(ni * 4).to_int32_array()
	var bones := PackedInt32Array(); var ws := PackedFloat32Array()
	for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
		var s := clampf(v.z, 0.0, 0.9999) * (Shark.BONES - 1); var i := int(s); bones.append_array([i, i + 1, 0, 0]); ws.append_array([1.0 - (s - i), s - i, 0.0, 0.0])
	a[Mesh.ARRAY_BONES] = bones; a[Mesh.ARRAY_WEIGHTS] = ws
	var m := ArrayMesh.new(); m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED; var shapes := []
	for k in b.get_32(): var q := []; q.resize(Mesh.ARRAY_MAX); q[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); q[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); shapes.append(q); m.add_blend_shape(["lid", "breath", "yawn"][k])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes); DirAccess.make_dir_recursive_absolute(u[1].get_base_dir())
	print("BAKED ", ni / 3, " triangles ", error_string(ResourceSaver.save(m, u[1], ResourceSaver.FLAG_COMPRESS))); quit()

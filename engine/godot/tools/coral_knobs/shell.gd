## The thin shell the search begins at (README.md, CORAL_MARCH), with each point's own place kept: godot --headless --path . --script res://tools/coral_knobs/shell.gd -- <hull.py's out.npz.bin> <triangles> <coral>_knobs_shell.res <coral>_knobs.sdf
## It must lie outside the fine shape everywhere: where it cuts a knob the search begins inside, and the knob's tip comes out dark (29 Dec). So its corners are pushed out until none of its faces goes in.
extends SceneTree
const OUT_M := 0.004
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var KM = load("res://tools/coral_knobs/knob_map.gd"); var m: ArrayMesh = KM.hull(a[0], int(a[1])); var A := m.surface_get_arrays(0); var v: PackedVector3Array = A[0]; var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var f := FileAccess.open(a[3], FileAccess.READ); var d := Vector3i(f.get_32(), f.get_32(), f.get_32()); var lo := Vector3(f.get_float(), f.get_float(), f.get_float()); var h := f.get_float(); var vol := f.get_buffer(d.x * d.y * d.z * 4)
	var same := {}; var who := PackedInt32Array()
	same.clear(); for i in v.size(): var k := (v[i] / 1e-5).round(); same[k] = same.get(k, i); who.append(same[k])
	var cut := 0; var most := 0.0
	for turn in 60:
		var n := PackedVector3Array(); n.resize(v.size()); var push := PackedFloat32Array(); push.resize(v.size()); cut = 0
		for t in range(0, ix.size(), 3): var c := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]); for j in 3: n[who[ix[t + j]]] += c
		for t in range(0, ix.size(), 3):
			var worst := 1.0; for i in 7: for j in 7 - i: var u := i / 6.0; var w := j / 6.0; var p := ((v[ix[t]] * (1.0 - u - w) + v[ix[t + 1]] * u + v[ix[t + 2]] * w - lo) / h).floor().clamp(Vector3.ZERO, Vector3(d - Vector3i.ONE)); worst = minf(worst, (vol[(int(p.x) + d.x * (int(p.y) + d.y * int(p.z))) * 4 + 3] / 255.0 * 2.0 - 1.0) * 4.0 * h)
			if worst < OUT_M: cut += 1; for j in 3: var q := who[ix[t + j]]; push[q] = maxf(push[q], minf(OUT_M - worst, h) * 0.6)
		if cut == 0: break
		for q in same.values(): if push[q] > 0.0: v[q] += n[q].normalized() * push[q]; most = maxf(most, push[q])
		for i in v.size(): v[i] = v[who[i]]
	var c := PackedFloat32Array(); for p in v: c.append_array([p.x, p.y, p.z])
	A[Mesh.ARRAY_VERTEX] = v; A[Mesh.ARRAY_CUSTOM0] = c; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); print("SHELL ", ix.size() / 3, " triangles, ", cut, " still cut in, saved ", ResourceSaver.save(o, a[2])); quit()

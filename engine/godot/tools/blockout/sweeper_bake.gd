## Bakes the key picture's glassy sweeper (assets/world/canyons/cave_sw0..3.raw: one fish in four moments of its tail beat) into one light mesh for a cloud of them:
## The picture's fish has no fins (it is seen from metres away there): they are added here as a glassy sweeper wears them: a forked tail, one short back fin far forward, a long belly fin with a dark foot,
## two side fins. Straight (the mean of the four), 1 unit long with its tail, nose to -Z, middle at 0, its paint as it looks (blockout_animal.gdshader squares it). The tail beats in the shader.
## Run: godot --headless --path . --script res://tools/blockout/sweeper_bake.gd -- <abs path>/assets/creatures/glassy_sweeper/body.res [triangles]
extends SceneTree
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var most := int(u[1]) if u.size() > 1 else 460; var a := []; a.resize(Mesh.ARRAY_MAX); var at := PackedVector3Array(); var nn := PackedVector3Array(); var col := PackedColorArray(); var ind := PackedInt32Array()
	for k in 4:
		var b := FileAccess.open("res://assets/world/canyons/cave_sw%d.raw" % k, FileAccess.READ); var nv := b.get_32(); var ni := b.get_32()
		var v := b.get_buffer(nv * 12).to_vector3_array(); var n := b.get_buffer(nv * 12).to_vector3_array(); var c := b.get_buffer(nv * 16).to_color_array(); var f := b.get_buffer(ni * 4).to_int32_array()
		if k == 0: at.resize(nv); nn.resize(nv); col = c; ind = f
		for i in nv: at[i] += v[i] * 0.25; nn[i] += n[i] * 0.25
	var lo := INF; var hi := -INF
	for p in at: lo = minf(lo, p.x); hi = maxf(hi, p.x)
	var long := hi - lo
	for i in at.size():
		var p := at[i]; at[i] = Vector3(p.z, p.y, -(p.x - (lo + hi) * 0.5)) / long; nn[i] = Vector3(nn[i].z, nn[i].y, -nn[i].x).normalized(); col[i] = Color(sqrt(col[i].r), sqrt(col[i].g), sqrt(col[i].b))      # a turn about Y, not a mirror
	a[Mesh.ARRAY_VERTEX] = at; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = ind
	var whole := ArrayMesh.new(); whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var st := SurfaceTool.new(); st.create_from(whole, 0); var few := st.generate_lod(1.0, most * 3)
	var used := {}; var out := []; out.resize(Mesh.ARRAY_MAX); var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var c2 := PackedColorArray(); var i2 := PackedInt32Array()
	for q in few:
		if not used.has(q): used[q] = v2.size(); v2.append(at[q]); n2.append(nn[q]); c2.append(col[q])
		i2.append(used[q])
	var edge := func(z: float, up: bool) -> float:      # the outline of its back or belly at z
		var best := 0.0
		for q in at.size(): if absf(at[q].z - z) < 0.03 and absf(at[q].x) < 0.03: best = maxf(best, at[q].y) if up else minf(best, at[q].y)
		return best
	var fin := func(q: Array, foot: Color, tip: Color) -> void:      # a strip of pairs [root, end]
		var from := v2.size()
		for r in q: v2.append_array([r[0], r[1]]); n2.append_array([Vector3(1, 0, 0), Vector3(1, 0, 0)]); c2.append_array([foot, tip])
		for r in q.size() - 1: var o := from + r * 2; i2.append_array([o, o + 1, o + 2, o + 2, o + 1, o + 3])
	var pale := Color(0.74, 0.74, 0.72); var dusk := Color(0.40, 0.37, 0.36); var mid: float = (edge.call(0.47, true) + edge.call(0.47, false)) * 0.5
	fin.call([[Vector3(0, mid + 0.035, 0.47), Vector3(0, mid + 0.165, 0.78)], [Vector3(0, mid + 0.018, 0.49), Vector3(0, mid + 0.085, 0.70)], [Vector3(0, mid, 0.50), Vector3(0, mid, 0.63)], [Vector3(0, mid - 0.018, 0.49), Vector3(0, mid - 0.085, 0.70)], [Vector3(0, mid - 0.035, 0.47), Vector3(0, mid - 0.165, 0.78)]], pale, dusk)
	fin.call([-0.14, -0.08, -0.02, 0.03].map(func(z): return [Vector3(0, edge.call(z, true) - 0.015, z), Vector3(0, edge.call(z, true) + lerpf(0.15, 0.02, (z + 0.14) / 0.17), z + 0.09)]), pale, dusk)
	fin.call([0.0, 0.08, 0.16, 0.24, 0.32, 0.40].map(func(z): return [Vector3(0, edge.call(z, false) + 0.015, z), Vector3(0, edge.call(z, false) - lerpf(0.11, 0.025, z / 0.40), z + 0.06)]), dusk, pale)
	for e in [-1.0, 1.0]: fin.call([[Vector3(0.055 * e, -0.015, -0.17), Vector3(0.115 * e, 0.012, 0.05)], [Vector3(0.055 * e, -0.045, -0.165), Vector3(0.11 * e, -0.045, 0.0)]], pale, pale)
	for q in range(n2.size() - 8, n2.size()): n2[q] = Vector3(signf(v2[q].x) * 0.5, 0.86, 0)
	var back := 0.78; for q in v2.size(): v2[q] = Vector3(v2[q].x, v2[q].y, v2[q].z - (back - 0.5) * 0.5) / (0.5 + back)
	out[Mesh.ARRAY_VERTEX] = v2; out[Mesh.ARRAY_NORMAL] = n2; out[Mesh.ARRAY_COLOR] = c2; out[Mesh.ARRAY_INDEX] = i2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out); DirAccess.make_dir_recursive_absolute(u[0].get_base_dir())
	print("BAKED ", i2.size() / 3, " triangles of ", ind.size() / 3, " size ", m.get_aabb().size, " ", error_string(ResourceSaver.save(m, u[0], ResourceSaver.FLAG_COMPRESS))); quit()

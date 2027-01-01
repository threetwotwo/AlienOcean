## Knob map 0.1.0: the fine shape's small form (knobs, ribs, cups) as a picture for a coarser shape: normals in the coarse surface's own frame, and how light the fine paint is against the coarse one.
##   godot --headless --path . --script knob_map.gd -- <fine.glb> <coarse.glb> <out base> [texel mm]
## The picture lies on an unwrapping of the coarse shape made here (Godot's own xatlas), carried in CUSTOM0.xy. Frame (the shader builds the same from the picture's slopes on the screen): N the smooth normal, T along u square to N, B = N x T.
extends SceneTree
func _init() -> void: _run.call_deferred()
static func body(p: String) -> ArrayMesh:      # the drawn body: the largest mesh with paint
	var d := GLTFDocument.new(); var s := GLTFState.new(); d.append_from_file(p, s); var best: ArrayMesh = null
	for g: GLTFMesh in s.get_meshes():
		var m := g.mesh.get_mesh(); if m.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR and (best == null or m.surface_get_array_index_len(0) > best.surface_get_array_index_len(0)): best = m
	return best
var tm: TriangleMesh; var cm: TriangleMesh; var fv: PackedVector3Array; var fn: PackedVector3Array; var fc: PackedColorArray; var fi: PackedInt32Array
var cv: PackedVector3Array; var cn: PackedVector3Array; var cc: PackedColorArray; var uv: PackedVector2Array; var ci: PackedInt32Array
var wide := 0; var high := 0; var rows: Array = []; var miss := 0
const H := 0.045
const BIG := 100.0      # the fine shape is asked this many times larger: Godot's ray test (Geometry3D.segment_intersects_triangle) takes a triangle for edge-on when twice its area times the ray is under .00001, so rays went through every triangle a few mm wide (until 29 Dec 2026: 92 of 100 on the star coral, and its picture was flat there)
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var t0 := Time.get_ticks_msec(); var fine := body(a[0]); var co := body(a[1]) if a[1].ends_with(".glb") else hull(a[1].get_slice(":", 0), int(a[1].get_slice(":", 1))) if ".bin:" in a[1] else calm(fine, int(a[1]), int(a[4]) if a.size() > 4 else 40); var texel := (float(a[3]) if a.size() > 3 else 5.0) * 0.001
	var F := fine.surface_get_arrays(0); fv = F[Mesh.ARRAY_VERTEX]; fn = F[Mesh.ARRAY_NORMAL]; fc = F[Mesh.ARRAY_COLOR]; fi = F[Mesh.ARRAY_INDEX]
	var flat := PackedVector3Array(); flat.resize(fi.size()); for i in fi.size(): flat[i] = fv[fi[i]] * BIG
	tm = TriangleMesh.new(); tm.create_from_faces(flat)
	# unwrap a copy whose UV says which corner of the coarse shape each new corner is
	var C := co.surface_get_arrays(0); var V: PackedVector3Array = C[Mesh.ARRAY_VERTEX]; var who := PackedVector2Array(); who.resize(V.size()); for i in V.size(): who[i] = Vector2(i, 0)
	var U := []; U.resize(Mesh.ARRAY_MAX); U[Mesh.ARRAY_VERTEX] = V; U[Mesh.ARRAY_NORMAL] = C[Mesh.ARRAY_NORMAL]; U[Mesh.ARRAY_TEX_UV] = who; U[Mesh.ARRAY_INDEX] = C[Mesh.ARRAY_INDEX]
	var um := ArrayMesh.new(); um.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, U); var err := um.lightmap_unwrap(Transform3D(), texel); assert(err == OK)
	var size := um.lightmap_size_hint; wide = size.x; high = size.y; var W := um.surface_get_arrays(0); uv = W[Mesh.ARRAY_TEX_UV2]; ci = W[Mesh.ARRAY_INDEX]; var from: PackedVector2Array = W[Mesh.ARRAY_TEX_UV]
	var by4 := Vector2i((wide + 3) / 4 * 4, (high + 3) / 4 * 4); for i in uv.size(): uv[i] *= Vector2(wide, high) / Vector2(by4)      # (sides that divide by four: only such a picture can be packed for the card, Kept.packed)
	wide = by4.x; high = by4.y
	var CN: PackedVector3Array = C[Mesh.ARRAY_NORMAL]; var CC: PackedColorArray = C[Mesh.ARRAY_COLOR]; cv.resize(uv.size()); cn.resize(uv.size()); cc.resize(uv.size())
	for i in uv.size(): var k := int(from[i].x); cv[i] = V[k]; cn[i] = CN[k]; cc[i] = CC[k]
	print("KNOB unwrapped: %d x %d, corners %d -> %d, %d ms" % [wide, high, V.size(), uv.size(), Time.get_ticks_msec() - t0])
	flat.resize(ci.size()); for i in ci.size(): flat[i] = cv[ci[i]] * BIG
	cm = TriangleMesh.new(); cm.create_from_faces(flat); rows.resize(ci.size() / 3); var id := WorkerThreadPool.add_group_task(_tri, ci.size() / 3); WorkerThreadPool.wait_for_group_task_completion(id)
	var im := Image.create_empty(wide, high, false, Image.FORMAT_RGBA8); im.fill(Color(0.5, 0.5, 0.5, 0.0)); var n := 0
	for r: Array in rows: for q in r: im.set_pixel(q[0], q[1], q[2]); n += 1
	im = _grow(im, 3); im.save_png(a[2] + ".png")
	# the coarse shape with its place in the picture
	var D := []; D.resize(Mesh.ARRAY_MAX); D[Mesh.ARRAY_VERTEX] = cv; D[Mesh.ARRAY_NORMAL] = cn; D[Mesh.ARRAY_COLOR] = cc; D[Mesh.ARRAY_INDEX] = CornerOrder.of(ci, cv)      # (the unwrapping leaves the triangles jumbled: nearly twice the corners to work out, test_place_speed PS14)
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if C[k] == null: continue
		var src: PackedVector2Array = C[k]; var to := PackedVector2Array(); to.resize(uv.size()); for i in uv.size(): to[i] = src[int(from[i].x)]
		D[k] = to
	var cu := PackedFloat32Array(); cu.resize(uv.size() * 2); for i in uv.size(): cu[i * 2] = uv[i].x; cu[i * 2 + 1] = uv[i].y
	D[Mesh.ARRAY_CUSTOM0] = cu; var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, D, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.set_meta("from_m", float(OS.get_environment("FROM_M")) if OS.get_environment("FROM_M") != "" else 6.0); out.set_meta("to_level", int(OS.get_environment("TO_LEVEL")) if OS.get_environment("TO_LEVEL") != "" else 2); ResourceSaver.save(out, a[2] + ".res"); print("KNOB %s: %d texels, %d without a fine surface, %d ms" % [a[2], n, miss, Time.get_ticks_msec() - t0]); quit()

## The shape without its knobs: every corner drawn toward the middle of its neighbours and back a little (Taubin: small bumps go, the body keeps its size), then with fewer triangles (meshoptimizer, in Godot)
static func calm(m: ArrayMesh, tris: int, times: int) -> ArrayMesh:
	var A := m.surface_get_arrays(0); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = A[Mesh.ARRAY_COLOR]; var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
	var one := {}; var to := PackedInt32Array(); var P := PackedVector3Array(); var K := PackedColorArray()      # corners at one place are one
	for i in V.size():
		var key := Vector3i((V[i] * 20000.0).round())
		if not one.has(key): one[key] = P.size(); P.append(V[i]); K.append(C[i])
		to.append(one[key])
	var J := PackedInt32Array(); var near: Array[Dictionary] = []; near.resize(P.size()); for i in P.size(): near[i] = {}
	for t in range(0, I.size(), 3):
		var a := to[I[t]]; var b := to[I[t + 1]]; var c := to[I[t + 2]]; if a == b or b == c or a == c: continue
		J.append_array([a, b, c]); near[a][b] = 1; near[a][c] = 1; near[b][a] = 1; near[b][c] = 1; near[c][a] = 1; near[c][b] = 1
	var N: Array[PackedInt32Array] = []; for d in near: N.append(PackedInt32Array(d.keys()))
	for k in times * 2:
		var g := 0.5 if k % 2 == 0 else -0.52; var Q := P.duplicate(); var L := K.duplicate()
		for i in P.size():
			var w := N[i]; if w.is_empty(): continue
			var sum := Vector3.ZERO; for j in w: sum += P[j]
			Q[i] = P[i] + (sum / w.size() - P[i]) * g
			if k % 4 == 0:
				var cs := Color(0, 0, 0, 0); for j in w: cs += K[j]
				L[i] = K[i].lerp(cs / w.size(), 0.5)
		P = Q; K = L
	return fewer(P, K, J, tris)

static func hull(p: String, tris: int) -> ArrayMesh:
	var f := FileAccess.open(p, FileAccess.READ); var n := f.get_32(); var t := f.get_32(); var v := f.get_buffer(n * 12).to_vector3_array(); var c := f.get_buffer(n * 12).to_float32_array(); var i := f.get_buffer(t * 12).to_int32_array()
	var k := PackedColorArray(); k.resize(n); for q in n: k[q] = Color(c[q * 3], c[q * 3 + 1], c[q * 3 + 2])
	return fewer(v, k, i, tris)

static func fewer(P: PackedVector3Array, K: PackedColorArray, J: PackedInt32Array, tris: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0)
	for i in P.size(): st.set_color(K[i]); st.add_vertex(P[i])
	for i in J: st.add_index(i)
	st.generate_normals(); var L2 := PackedInt32Array(); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); im.generate_lods(60.0, 60.0, [])
	var best := -1
	for l in im.get_surface_lod_count(0):
		var n := im.get_surface_lod_indices(0, l).size() / 3; print("  shape with ", n, " triangles, off by ", im.get_surface_lod_size(0, l)); if best < 0 and n <= tris: best = l
	L2 = im.get_surface_lod_indices(0, maxi(best, 0)); var B := im.get_surface_arrays(0); var used := {}; var O := []; O.resize(Mesh.ARRAY_MAX); var ov := PackedVector3Array(); var oc := PackedColorArray(); var oi := PackedInt32Array()
	for i in L2:
		if not used.has(i): used[i] = ov.size(); ov.append(B[Mesh.ARRAY_VERTEX][i]); oc.append(B[Mesh.ARRAY_COLOR][i])
	for i in L2: oi.append(used[i])
	var on := PackedVector3Array(); on.resize(ov.size())
	for t in range(0, oi.size(), 3):
		var n := (ov[oi[t + 2]] - ov[oi[t]]).cross(ov[oi[t + 1]] - ov[oi[t]]); for q in 3: on[oi[t + q]] += n
	for i in on.size(): on[i] = on[i].normalized()
	O[Mesh.ARRAY_VERTEX] = ov; O[Mesh.ARRAY_NORMAL] = on; O[Mesh.ARRAY_COLOR] = oc; O[Mesh.ARRAY_INDEX] = oi; var r := ArrayMesh.new(); r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, O); return r

func _tri(t: int) -> void:
	var a := ci[t * 3]; var b := ci[t * 3 + 1]; var c := ci[t * 3 + 2]; var S := Vector2(wide, high); var A := uv[a] * S; var B := uv[b] * S; var C := uv[c] * S; var out := []
	var det := (B - A).cross(C - A); if absf(det) < 1e-9: rows[t] = out; return
	var e1 := cv[b] - cv[a]; var e2 := cv[c] - cv[a]; var T := (e1 * (C.y - A.y) - e2 * (B.y - A.y)) / det
	var lo := A.min(B).min(C).floor(); var hi := A.max(B).max(C).ceil()
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, high)): for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, wide)):
		var p := Vector2(x + 0.5, y + 0.5); var w1 := (p - A).cross(C - A) / det; var w2 := (B - A).cross(p - A) / det; var w0 := 1.0 - w1 - w2
		if minf(w0, minf(w1, w2)) < -0.02: continue
		var N := (cn[a] * w0 + cn[b] * w1 + cn[c] * w2).normalized(); var P := cv[a] * w0 + cv[b] * w1 + cv[c] * w2; var t1 := (T - N * N.dot(T)).normalized(); var b1 := N.cross(t1)
		var hit := tm.intersect_segment((P + N * H) * BIG, (P - N * H) * BIG); var n := N; var k := 1.0; var open := 1.0
		if not hit.is_empty() and hit.normal.dot(N) > -0.2:
			var f: int = hit.face_index; hit.position /= BIG; var i0 := fi[f * 3]; var i1 := fi[f * 3 + 1]; var i2 := fi[f * 3 + 2]; var w: Vector3 = Geometry3D.get_triangle_barycentric_coords(hit.position, fv[i0], fv[i1], fv[i2])
			n = (fn[i0] * w.x + fn[i1] * w.y + fn[i2] * w.z).normalized(); var fine: Color = fc[i0] * w.x + fc[i1] * w.y + fc[i2] * w.z; var own: Color = cc[a] * w0 + cc[b] * w1 + cc[c] * w2
			open = minf(_open(tm, hit.position + n * 0.0015, n) / maxf(_open(cm, P + N * 0.003, N), 0.1), 1.0)      # against the body: what its own form closes in the screen's shade darkens already
			k = (fine.r + fine.g + fine.b) / maxf(own.r + own.g + own.b, 1e-3)
		else: miss += 1
		var z := maxf(n.dot(N), 0.15); var v := Vector3(n.dot(t1), n.dot(b1), z).normalized()
		out.append([x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, clampf(k * 0.5, 0.0, 1.0), 0.1 + 0.9 * open)])
	rows[t] = out

## how much of the light from all round reaches a place between the knobs (what throws within REACH)
const REACH := 0.08; const RAYS := 32
func _open(of: TriangleMesh, p: Vector3, n: Vector3) -> float:
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized(); var y := n.cross(x); var free := 0.0
	for i in RAYS:
		var r := sqrt((i + 0.5) / RAYS); var a := i * 2.39996323; var d := (x * cos(a) + y * sin(a)) * r + n * sqrt(1.0 - r * r)
		if of.intersect_segment(p * BIG, (p + d * REACH) * BIG).is_empty(): free += 1.0
	return free / RAYS

func _grow(im: Image, times: int) -> Image:      # the charts' edges carried outward, so that neither filter nor smaller copies mix in what lies between them
	for q in times:
		var to := im.duplicate()
		for y in high: for x in wide:
			if im.get_pixel(x, y).a > 0.0: continue
			var s := Color(0, 0, 0, 0); var n := 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var e: Vector2i = Vector2i(x, y) + d; if e.x < 0 or e.y < 0 or e.x >= wide or e.y >= high: continue
				var c := im.get_pixelv(e); if c.a > 0.0: s += c; n += 1
			if n > 0: to.set_pixel(x, y, s / n)
		im = to
	return im

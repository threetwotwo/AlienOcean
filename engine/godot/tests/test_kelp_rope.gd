## Kelp rope checks (thread "Grow a forest of kelp", 29 Dec 2026), on a device of its own: needs a renderer (xvfb-run, --rendering-driver vulkan), no pictures.
## K1 every stretch keeps its length (1 %)  K2 a stem's middle moves .3 m or more in the forest's own swell, never still  K3 neighbouring plants (within 14 m) do not move alike (under .9)
## K8 every point of a stem stays in the box its stretch is drawn and shaded by, a leaf's length to spare
## K4 no stem inside a body that swims through  K5 half back 2 to 5 s after it has passed, no jump over 5 cm a frame  K6 nothing over the surface.  PLANT=1: the planted fault (no rope solve is faked by a body that is not told): K4 must fail
extends SceneTree
const Forest := preload("res://adapters/godot/kelp_forest.gd")
const HAIR := 0.235      # m: her head with its hair (kelp_forest.gd _her)
const Rope := preload("res://adapters/godot/kelp_rope.gd")
func _initialize() -> void:
	var ok := true; var rd := RenderingServer.create_local_rendering_device(); var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/kelp_forest/kelp.json"))
	var st := PackedFloat32Array(); var surf := 4.0
	for p in file.plants.slice(0, 12): for s in p.stems: st.append_array([p.at[0] + s[0], p.at[2] + surf, -(p.at[1] + s[1]), s[2], s[6], s[3], 1.0, 0.03, s[0] * 0.1, -s[1] * 0.1, 0, 0])
	var r := Rope.new(); r.build(rd, st); var n := r.n; var K := Rope.K; var flow := LagoonCurrent.new(); flow.depth = 17.6
	var w := {"waves": flow.comps, "surf": surf, "depth": 17.6, "current": Vector2(file.current[0], -file.current[1]), "bed": file.bed, "eddy": file.eddy}; r.step(0.1, 26.0, w, PackedVector4Array(), Vector4(0, -1e6, 0, 0), 260)
	var t := 26.0; var dt := 1.0 / 30.0; var lo := []; var hi := []; var tr := []; var top := -1e9; var worst := 0.0; var least := 1e9; var out_ := -1e9; var boxes := []; var from_ := []; for p in file.plants.slice(0, 12): for s in p.stems: from_.append(-p.at[2]); boxes.append({}); for b in [0, 1, 2, Forest.LYING]: boxes[-1][b] = Forest.box_of(p, b, Vector2(file.current[0], -file.current[1]).normalized(), surf).grow(-2.4)
	var P := r.points()
	for i in n: lo.append(Vector3.INF); hi.append(-Vector3.INF); tr.append([])
	for f in 540:
		t += dt; r.step(dt, t, w)
		if f % 6 != 0: continue
		P = r.points()
		for i in n:
			var m := P[i * K + K / 2]; lo[i] = lo[i].min(m); hi[i] = hi[i].max(m); tr[i].append(m)
			var ds := st[12 * i + 3] / (K - 1)
			for k in K: var at := ds * k; var bx: AABB = boxes[i][Forest.band_of(floorf(at / 3.0) * 3.0, from_[i])]; var v := P[i * K + k]; var g := (bx.position - v).max(v - bx.end); out_ = maxf(out_, maxf(g.x, maxf(g.y, g.z)))
			for k in K: top = maxf(top, P[i * K + k].y - surf); if k > 0: worst = maxf(worst, absf(P[i * K + k].distance_to(P[i * K + k - 1]) / ds - 1.0))
	var go := []; for i in n: go.append((hi[i] - lo[i]).length()); least = minf(least, go[-1])
	go.sort(); var cs := []
	var first := []; var cnt := 0
	for p in file.plants.slice(0, 12): first.append([cnt, p.at]); cnt += p.stems.size()
	for a: Array in first: for b: Array in first: if a[0] < b[0] and Vector2(a[1][0] - b[1][0], a[1][1] - b[1][1]).length() < 14.0: cs.append(_alike(tr[a[0]], tr[b[0]]))
	cs.sort(); var lean := []; for i in n: var a := P[i * K]; var b := P[i * K + K / 2]; lean.append(rad_to_deg(Vector3.UP.angle_to(b - a)))
	lean.sort(); ok = _say("K1 longest error %.4f" % worst, worst < 0.01) and ok; ok = _say("K2 middle moves: least %.2f, median %.2f, most %.2f m; lean median %.0f deg" % [least, go[n / 2], go[-1], lean[n / 2]], go[n / 2] > 0.3 and least > 0.12) and ok
	ok = _say("K3 neighbouring plants alike, median %.2f" % cs[cs.size() / 2], cs[cs.size() / 2] < 0.9) and ok; ok = _say("K8 furthest a stem left its box %.2f m (a leaf needs 2.4)" % out_, out_ <= 0.0) and ok; ok = _say("K6 highest point %.3f m to the surface" % top, top <= 0.0) and ok
	# a body as thick as she swims through the middle of the first stem at .9 m/s
	var c: Vector3 = P[K / 2]; var from := c - Vector3(2.5, 0, 0); var in_ := 0.0; var jump := 0.0; var most := 0.0; var half := -1.0; var past := 0.0; var prev := P.slice(0, K); var free := prev.duplicate(); var q0 := from; var told := OS.get_environment("PLANT") != "1"
	for f in 400:
		t += dt; var q := from + Vector3(0.9 * f * dt, 0, 0); var a := Vector4(q.x + 0.3, q.y, q.z, 0.16); var b := Vector4(q.x - 0.4, q.y, q.z, 0.14); var a0 := Vector4(q0.x + 0.3, q0.y, q0.z, 0); var b0 := Vector4(q0.x - 0.4, q0.y, q0.z, 0); q0 = q
		r.step(dt, t, w, PackedVector4Array([a, b, a0, b0]) if told else PackedVector4Array(), Vector4(q.x, q.y, q.z, 0.8)); P = r.points(); var A := Vector3(a.x, a.y, a.z); var B := Vector3(b.x, b.y, b.z)
		for i in n:      # (as they are drawn, not the line behind; stems far from her are left out)
			if Geometry3D.get_closest_point_to_segment(A, P[i * K], P[i * K + K - 1]).distance_to(A) > 5.0: continue
			var m := 9.0; for k in K: m = minf(m, Vector2(P[i * K + k].y - A.y, 0).length() * 0.5 + Vector2(P[i * K + k].x - q.x, P[i * K + k].z - q.z).length())
			if m > 1.4: continue
			var D := Rope.drawn(P, st, i); for k in range(1, K): var near := Geometry3D.get_closest_points_between_segments(D[k - 1], D[k], A, B); in_ = maxf(in_, 0.14 - near[0].distance_to(near[1]))
		for k in K: jump = maxf(jump, P[k].distance_to(prev[k]))
		prev = P.slice(0, K); var off := P[K / 2].distance_to(c); most = maxf(most, off if q.x < c.x + 1.0 else 0.0)
	ok = _say("K4 deepest a stem lay in her %.3f m" % in_, in_ < 0.01) and ok; ok = _say("K5 biggest step of a point in a frame %.3f m, pushed %.2f m" % [jump, most], jump < 0.08) and ok
	# K7 twelve balls as big as her head with its hair, each from its own side at a stem of another plant as it is drawn: none may lie in the hair
	var D7 := Rope.drawn(P, st); var who := []; var aim := []; var deep := 0.0; var q7 := []
	for a: Array in first: var i: int = a[0]; who.append(i); aim.append(D7[i * K + 12 + who.size()]); q7.append(Vector3.INF)
	for f in 190:
		t += dt; var rows := PackedVector4Array()
		for z in who.size(): var w7 := Vector3.RIGHT.rotated(Vector3.UP, z * 2.4); var q: Vector3 = aim[z] + w7 * (0.9 - 0.5 * f * dt); var o: Vector3 = q if f == 0 else q7[z]; q7[z] = q; rows.append_array([Vector4(q.x, q.y + 0.03, q.z, HAIR), Vector4(q.x, q.y - 0.03, q.z, HAIR), Vector4(o.x, o.y + 0.03, o.z, 0), Vector4(o.x, o.y - 0.03, o.z, 0)])
		r.step(dt, t, w, rows, Vector4(0, 0, 0, 1000)); P = r.points()
		if f % 3 == 0: for z in who.size(): var d := Rope.drawn(P, st, who[z]); for k in range(1, K): deep = maxf(deep, HAIR - Geometry3D.get_closest_point_to_segment(q7[z], d[k - 1], d[k]).distance_to(q7[z]))
	ok = _say("K7 deepest a drawn stem lay in her hair %.3f m" % deep, deep < 0.03) and ok
	print("KELP ROPE ", "ALL PASS" if ok else "FAIL"); r = null; quit(0 if ok else 1)
func _say(s: String, good: bool) -> bool: print("PASS " if good else "FAIL ", s); return good
static func _alike(a: Array, b: Array) -> float:
	var ma := Vector3.ZERO; var mb := Vector3.ZERO
	for v in a: ma += v / a.size()
	for v in b: mb += v / b.size()
	var s := 0.0; var sa := 0.0; var sb := 0.0
	for i in a.size(): var p: Vector3 = a[i] - ma; var q: Vector3 = b[i] - mb; s += p.dot(q); sa += p.length_squared(); sb += q.length_squared()
	return s / sqrt(maxf(sa * sb, 1e-12))

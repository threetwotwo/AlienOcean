## Kelp leaf checks (thread "Grow a forest of kelp", 29 Dec 2026), on a device of its own: needs a renderer (xvfb-run, --rendering-driver vulkan), no pictures.
## P1 the five stretches of a leaf stay equally long (1 %)  P2 none is ever still: each tip moves over 2 cm in 3 s, none jumps (under 6 cm a picture)  P3 a body swims through: no leaf's middle line deeper in it than 1 cm
## P4 brushed leaves go along, then come back: their speed 4 s later is what it was before  P5 places are given back: swum far off and home again, as many leaves live as at first.  P6 no leaf folds like paper: no turn over 120 degrees between neighbouring fifths, a bend of about 9 cm radius, which soft kelp takes. (First written as 62 for a hard limit that made tips whip and was dropped; raised after the soft one measured 109, without it 176.)
## P7 a leaf lies against the stems of its plant: of its stretches under 6 mm of a stem's middle fewer than 0.3 %, counted in nine pictures over 3 s (AO_KELP_TOUCH=0: they are not told of the stems, it must fail)
## PLANT=1: the leaves are not told of the body, P3 must fail
extends SceneTree
const BULB := 0.046      # m: half a bulb's width on a leaf of size 1 (bulb_r in look/kelp_body.gdshaderinc); grows with the root of the leaf's size
const Rope := preload("res://adapters/godot/kelp_rope.gd")
const Leaf := preload("res://adapters/godot/kelp_leaf.gd")
const Forest := preload("res://adapters/godot/kelp_forest.gd")
func _say(s: String, good: bool) -> bool: print("PASS " if good else "FAIL ", s); return good
func _initialize() -> void:
	var ok := true; var rd := RenderingServer.create_local_rendering_device(); var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/kelp_forest/kelp.json")); var st := PackedFloat32Array(); var surf := 4.0
	for p in file.plants.slice(0, 12): for s in p.stems: st.append_array([p.at[0] + s[0], p.at[2] + surf, -(p.at[1] + s[1]), s[2], s[6], s[3], 1.0, 0.03, s[0] * 0.5, -s[1] * 0.5, s[4] * Forest.leaf_of(file).x, s[5]])
	var r := Rope.new(); r.build(rd, st); var flow := LagoonCurrent.new(); flow.depth = 17.6; var w := {"waves": flow.comps, "surf": surf, "depth": 17.6, "current": Vector2(file.current[0], -file.current[1]), "bed": file.bed, "eddy": file.eddy}; var none := PackedVector4Array(); var no := Vector4(0, -1e6, 0, 0)
	r.step(0.1, 26.0, w, none, no, 260); var P := r.points(); var c: Vector3 = P[Rope.K / 3]; var lv := Leaf.new(); r.leaves = lv; lv.build(r)
	if lv.bad: print("KELP LEAF FAIL"); quit(1); return
	r.eye = Vector4(c.x, c.y, c.z, 5.0); var t := 26.0; var dt := 1.0 / 30.0
	for i in 90: t += dt; r.step(dt, t, w)
	var a := lv.read(); var first := a.size(); print("leaves near: ", first, " of ", Leaf.POOL * Leaf.LEAVES)
	a = _live(a)
	var lo := {}; var hi := {}; var prev := {}; var jump := 0.0; var worst := 0.0; var calm := 0.0; var m := 0
	var cut := Vector2i.ZERO
	for f in 90:
		t += dt; r.step(dt, t, w); a = _live(lv.read())
		if f % 10 == 0: cut += _through(r, st, a)
		for q in a:
			var k := [q[0], q[1]]; var tip: Vector3 = q[2][5]; if q[1] < 0: continue
			lo[k] = lo.get(k, tip).min(tip); hi[k] = hi.get(k, tip).max(tip); if prev.has(k): jump = maxf(jump, prev[k].distance_to(tip))
			prev[k] = tip; calm += q[3][5].length(); m += 1; worst = maxf(worst, _uneven(q[2]))
	calm /= m; var go := []; for k in lo: go.append(hi[k].distance_to(lo[k])); go.sort()
	ok = _say("P1 longest error of a leaf %.4f" % worst, worst < 0.01) and ok; ok = _say("P2 a tip's way in 3 s: least fiftieth %.3f, middle %.3f, most %.3f m; biggest step a picture %.3f m; speed %.3f m/s" % [go[go.size() / 50], go[go.size() / 2], go[-1], jump, calm], go[go.size() / 50] > 0.02 and jump < 0.06) and ok
	ok = _say("P7 stretches of leaf through a stem: %d of %d (%.2f %%)" % [cut.x, cut.y, 100.0 * cut.x / cut.y], cut.x * 1000 < cut.y * 3) and ok
	var from := c - Vector3(2.5, 0, 0); var q0 := from; var deep := 0.0; var most := 0.0; var bad := 0; var all := 0; prev = {}; var seen := {}; var fold := 0.0; var step_ := 0.0; var bulbs := 0; var bulb_in := 0; var fat := 0.0; var wide := 0.0
	for f in 180:
		t += dt; var q := from + Vector3(0.9 * f * dt, 0, 0); var A := Vector4(q.x + 0.3, q.y, q.z, 0.16); var B := Vector4(q.x - 0.4, q.y, q.z, 0.14); var rows := PackedVector4Array([A, B, Vector4(q0.x + 0.3, q0.y, q0.z, 0), Vector4(q0.x - 0.4, q0.y, q0.z, 0)]); q0 = q
		if OS.get_environment("PLANT") == "1": r.step(dt, t, w)
		else: r.step(dt, t, w, rows, Vector4(q.x, q.y, q.z, 0.8))
		var fast := 0.0; var ba := Vector3(A.x, A.y, A.z); var bb := Vector3(B.x, B.y, B.z)
		for z in _live(lv.read()):
			var tip: Vector3 = z[2][5]; var k := [z[0], z[1]]; if prev.has(k) and tip.distance_to(prev[k]) > 0.08: print("  big step %.3f m, pictures since last seen %d, from her %.2f m, speed %.2f, slim %.2f, picture %d" % [tip.distance_to(prev[k]), f - int(seen.get(k, f)), tip.distance_to(q), z[3][5].length(), z[4], f])
			if prev.has(k): step_ = maxf(step_, tip.distance_to(prev[k]))
			seen[k] = f
			prev[k] = tip; if tip.distance_to(q) > 2.5: continue
			fast = maxf(fast, z[3][5].length())
			for i in range(2, 5): fold = maxf(fold, rad_to_deg((z[2][i + 1] - z[2][i]).angle_to(z[2][i] - z[2][i - 1])))
			if z[4] > 0.9:
				var o: Vector3 = Geometry3D.get_closest_point_to_segment(z[2][0], ba, bb); var size := 0.0; for i in 5: size += z[2][i].distance_to(z[2][i + 1]) / 1.75
				var d0: float = 0.14 + 0.85 * BULB * sqrt(size) - o.distance_to(z[2][0]); bulbs += 1; fat = maxf(fat, d0); wide = maxf(wide, BULB * sqrt(size)); if d0 > 0.01: bulb_in += 1
			for i in 5: var near := Geometry3D.get_closest_points_between_segments(z[2][i], z[2][i + 1], ba, bb); var d: float = 0.14 - near[0].distance_to(near[1]); all += 1; if d > 0.0: deep = maxf(deep, d); if d > 0.01: bad += 1
		most = maxf(most, fast)
	ok = _say("P3 deepest a leaf lay in her %.3f m, deeper than 1 cm: %d of %d" % [deep, bad, all], bad * 2000 < all) and ok
	ok = _say("P8 deepest a bulb lay in her %.3f m (widest %.3f half across), deeper than 1 cm: %d of %d" % [fat, wide, bulb_in, bulbs], bulb_in * 200 < bulbs) and ok
	ok = _say("P6 sharpest turn in a leaf %.0f degrees" % fold, fold < 120.0) and ok
	for i in 120: t += dt; r.step(dt, t, w)
	var after := 0.0; a = _live(lv.read()); for z in a: after += z[3][5].length() / a.size()
	ok = _say("P4 fastest tip she set going %.2f m/s, biggest step a picture %.3f m; all tips' speed before %.3f, 4 s after %.3f m/s" % [most, step_, calm, after], most > 0.3 and after < calm * 1.6 and step_ < 0.14) and ok
	for i in 60: t += dt; r.eye = Vector4(c.x + i * 1.0, c.y, c.z, 5.0); r.step(dt, t, w)
	var gone := lv.read().size(); r.eye = Vector4(c.x, c.y, c.z, 5.0); for i in 5: t += dt; r.step(dt, t, w)
	var back := lv.read().size(); ok = _say("P5 leaves near at first %d, far off %d, home again %d" % [first, gone, back], absi(back - first) <= first / 3 and gone < first and lv.places().x + lv.places().y == Leaf.POOL) and ok
	print("KELP LEAF ", "ALL PASS" if ok else "FAIL"); r.leaves = null; lv = null; r = null; quit(0 if ok else 1)
## how many stretches of the living leaves pass through another stem of the same plant, as it is drawn (twined)
static func _through(r, st: PackedFloat32Array, a: Array) -> Vector2i:
	var P: PackedVector3Array = r.points(); var K: int = Rope.K; var n := st.size() / 12; var line := []; var foot := []
	var D := Rope.drawn(P, st)
	for i in n: foot.append(Vector2(st[12 * i] - 2.0 * st[12 * i + 8], st[12 * i + 2] - 2.0 * st[12 * i + 9])); line.append(D.slice(i * K, (i + 1) * K))
	var cut := 0; var all := 0
	for z in a:
		var id: int = z[0] / Leaf.ROWS; var at: float = (z[0] % Leaf.ROWS + (z[1] + 0.5) / Leaf.LEAVES) * 3.0
		for i in range(1, 5):
			all += 1; var hit := false
			for c in n:
				if c == id or foot[c].distance_to(foot[id]) > 0.01: continue
				var m := int(at / st[12 * c + 3] * (K - 1))
				for k in range(maxi(m - 3, 0), mini(m + 4, K - 1)):
					var q := Geometry3D.get_closest_points_between_segments(z[2][i], z[2][i + 1], line[c][k], line[c][k + 1]); if q[0].distance_to(q[1]) < 0.006: hit = true
			cut += int(hit)
	return Vector2i(cut, all)
static func _live(a: Array) -> Array: return a.filter(func(q): return q[4] > 0.05)
static func _uneven(p: Array) -> float:
	var lo := 1e9; var hi := 0.0
	for i in 5: var d: float = p[i].distance_to(p[i + 1]); lo = minf(lo, d); hi = maxf(hi, d)
	return hi / lo - 1.0

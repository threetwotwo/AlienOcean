## The girl's hair in the water (adapters/godot/girl_hair.gd): does it move the way hair under water does, on any frame rate, and never through her?
## Works on the numbers alone (girl_hair.json), no picture, two seconds. Run: godot --headless --path . --script res://tests/test_girl_hair.gd [-- --fault]
extends SceneTree
const Hair := preload("res://adapters/godot/girl_hair.gd")
const FULL := 3      # kind 1..3: nape, middle, outer hanks; 4 slim ones, 5 crown, 6 fringe, 7 curl
var bad := 0; var fault := false
func ok(what: String, good: bool, val) -> void:
	print("PASS " if good else "FAIL ", what, ": ", val); if not good: bad += 1
func make() -> Node3D:
	var h: Node3D = Hair.new(); root.add_child(h); h.setup(Transform3D(Basis(), Vector3(0, 1.31, 0)), JSON.parse_string(FileAccess.get_file_as_string(Hair.DIR + "girl_hair.json"))); return h
## her head on its way: at(t) -> Transform3D. Returns, for every picture, the mean way of the long locks' ends from their place at rest, in her head's frame (cm), and how deep any joint went into a solid (mm)
func run(at: Callable, secs: float, fps: float, ride := false) -> Dictionary:
	var h := make(); var t := 0.0; var out := []; var dn := 0.0; var dh := 0.0; var ends := []; var kinds := []
	for l in JSON.parse_string(FileAccess.get_file_as_string(Hair.DIR + "girl_hair.json")).locks: kinds.append(int(l.kind))
	while t < secs:
		var x: Transform3D = at.call(t); var b := x.basis; var o := x.origin; var r := Transform3D(b, o) * Transform3D(Basis(), Vector3(0, -1.31, 0))      # rest space -> world
		var neck := [r * Vector3(0, 1.225, -0.004), r * Vector3(0, 1.330, 0.0), 0.060]
		if ride: h.ride(x)
		h.step(x, [neck], 1.0 / fps); t += 1.0 / fps
		var m := Vector3.ZERO; var n := 0; var inv := r.affine_inverse(); var e := []
		for i in h.n:
			var q: int = i * 5 + 4
			if kinds[i] <= FULL: var d: Vector3 = inv * h.p[q] - h.rest[q]; m += d; n += 1; e.append(d)
			for j in range(1, 5):
				var p: Vector3 = h.p[i * 5 + j]; var c: Vector3 = Geometry3D.get_closest_point_to_segment(p, neck[0], neck[1]); dn = maxf(dn, (0.060 - p.distance_to(c)) * 1000.0)
				var l: float = ((inv * p - Hair.HEAD_C) / Hair.HEAD_R).length(); if h.low[i * 5 + j] >= 1.0: dh = maxf(dh, (1.0 - l) * 140.0)
		out.append(m / n * 100.0); ends.append(e)
	h.queue_free(); return {"way": out, "deep": maxf(dn, dh), "why": [snappedf(dn, 0.1), snappedf(dh, 0.1)], "ends": ends}
## how much more a lock is bent than it was made, once she hangs still again
func folded(ways: Array) -> Array:
	var worst := 0.0; var who := -1
	for w: Callable in ways:
		var h := make(); var t := 0.0; var x := Transform3D()
		while t < 5.0: x = Transform3D(w.call(t), Vector3(0, -6, 0)); h.step(x, [], 1.0 / 60.0); t += 1.0 / 60.0
		var inv := (x * Transform3D(Basis(), Vector3(0, -1.31, 0))).affine_inverse()
		for i in h.n:
			for q in range(i * 5 + 1, i * 5 + 4):
				var now: float = (inv.basis * (h.p[q] - h.p[q - 1])).angle_to(inv.basis * (h.p[q + 1] - h.p[q])); var made: float = (h.rest[q] - h.rest[q - 1]).angle_to(h.rest[q + 1] - h.rest[q]); var d := rad_to_deg(now - made)
				if d > worst: worst = d; who = i
		h.queue_free()
	return [worst, who]
## she swims at 1.2 m/s, her head tipped and turned a little: how much an end's step changes from tick to tick, on the whole, for the bundle that trembles most (mm)
func trembles() -> Array:
	var worst := 0.0; var who := -1
	for c in [[20.0, 0.0], [50.0, 0.0], [50.0, 25.0], [50.0, -25.0], [75.0, 15.0], [75.0, -15.0]]:
		var h := make(); var sum := PackedFloat32Array(); sum.resize(h.n); var was := PackedVector3Array(); var step_ := PackedVector3Array()
		for k in 240:
			var x := Transform3D(Basis(Vector3.UP, deg_to_rad(c[1])) * Basis(Vector3.RIGHT, deg_to_rad(-c[0])), Vector3(0, -6, -1.2 * k / 60.0)); h.step(x, [], 1.0 / 60.0); var inv := (x * Transform3D(Basis(), Vector3(0, -1.31, 0))).affine_inverse(); var e := PackedVector3Array(); var s := PackedVector3Array()
			for i in h.n: e.append(inv * h.p[i * 5 + 4] * 1000.0)
			if k > 0: for i in h.n: s.append(e[i] - was[i])
			if k > 120: for i in h.n: sum[i] += (s[i] - step_[i]).length() / 119.0
			was = e; step_ = s
		for i in h.n: if sum[i] > worst: worst = sum[i]; who = i
		h.queue_free()
	return [worst, who]
## fast ahead, looking left and right, then up to the surface and slow there, from six moments of her stroke: how much farther an end goes in one tick than in the tick before and after it (cm), which bundle
func leaps() -> Array:
	var worst := 0.0; var who := -1; var when := 0
	for s0 in [0, 7, 14, 21, 28, 35]:
		var h := make(); var at := Vector3(0, -6, 0); var was := PackedVector3Array(); var a := PackedFloat32Array(); var b := PackedFloat32Array(); a.resize(h.n); b.resize(h.n)
		for k in 300:
			var u := smoothstep(0.0, 1.0, (k - 130 - s0) / 25.0); var sp := lerpf(1.9, 1.3, u) * lerpf(1.0, 0.35, smoothstep(0.0, 1.0, (k - 200 - s0) / 20.0)); var pitch := lerpf(70.0, 5.0, u) + 9.0 * sin(k * 0.11); var yaw := 60.0 * sin(k * 0.1 + 1.0)
			at += Vector3(0, u, -(1.0 - u)).normalized() * sp / 60.0; var x := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-pitch)), at); h.step(x, [], 1.0 / 60.0); var inv := (x * Transform3D(Basis(), Vector3(0, -1.31, 0))).affine_inverse(); var e := PackedVector3Array()
			for i in h.n: e.append(inv * h.p[i * 5 + 4] * 100.0)
			for i in h.n if k > 0 else 0:
				var c := e[i].distance_to(was[i]); var l := b[i] - maxf(a[i], c)
				if k > 30 and l > worst: worst = l; who = i; when = k
				a[i] = b[i]; b[i] = c
			was = e
		h.queue_free()
	return [worst, who, when]
func feels_her() -> void:
	# every drawn point feels her (look/girl_hair.gdshader touched), and may lie as deep as it was made: so none may be made in her. The rooms it feels her by must be there and know in from out
	var deep := []; var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Hair.DIR + "girl_hair.json"))
	for i in 3:
		var ar: Array = (load(Hair.DIR + "girl_hair_%d.res" % i) as Mesh).surface_get_arrays(0); var Q: PackedByteArray = ar[Mesh.ARRAY_CUSTOM0]; var U: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]; var B: PackedInt32Array = ar[Mesh.ARRAY_BONES]; var n := 0
		for k in U.size():
			if U[k].y > 0.35 and maxi(B[4 * k], B[4 * k + 1]) > 0 and mini(Q[4 * k], Q[4 * k + 1]) < (124 if not fault else 140): n += 1      # 128 = on her skin or cloth, 4 = 1 mm
		deep.append(n)
	ok("H11 no lock is made in her head, headphones, collar or jacket: points deeper than 1 mm", deep == [0, 0, 0], deep)
	var data := FileAccess.get_file_as_bytes(Hair.DIR + "girl_touch.bin"); var o := 0; var knows := []
	for r in J.touch:
		var nn := Vector3i(int(r.n[0]), int(r.n[1]), int(r.n[2])); var read := func(q: Vector3) -> float:
			var c := Vector3i(((q - Vector3(r.at[0], r.at[1], r.at[2])) / Vector3(r.size[0], r.size[1], r.size[2]) * Vector3(nn)).floor()).clamp(Vector3i.ZERO, nn - Vector3i.ONE); return (data[o + 4 * (c.x + nn.x * (c.y + nn.y * c.z)) + 3] - 128) / 4.0
		var at: Array = {"head": [Vector3(0, 1.44, 0), Vector3(0.177, 1.40, -0.008), Vector3(0.0, 1.30, 0.16)], "chest": [Vector3(0, 1.10, 0.02), Vector3(0, 1.10, 0.02), Vector3(0.15, 1.27, 0.0)], "neck": [Vector3(0, 1.26, 0.0), Vector3(0, 1.26, 0.0), Vector3(0.11, 1.30, 0.0)], "arm": [Vector3(-0.14, 1.12, -0.01), Vector3(-0.17, 1.10, -0.01), Vector3(-0.18, 1.24, 0.08)]}[r.name]
		knows.append(read.call(at[0]) < -4.0 and read.call(at[1]) < -4.0 and read.call(at[2]) > 4.0); o += nn.x * nn.y * nn.z * 4
		if not knows[-1]: print("   ", r.name, " ", at.map(read))
	ok("H12 what the locks feel her by knows in from out: head, chest, neck, shoulder", knows == [true, true, true, true] and o == data.size(), knows)
	# she brakes from 2 m/s: what an ear cup covers stays under it (until 29 Dec 2026 two ends slid out, forward over her cheek)
	var h := make(); var way := 0.0; var most := 0.0; var under := []
	for q in h.rest.size(): if q % 5 > 0 and absf(h.rest[q].x) < 0.177 and Vector2(h.rest[q].y - 1.400, h.rest[q].z + 0.008).length() < 0.055: under.append(q)
	for k in 240:
		way += (2.0 if k < 120 else maxf(0.0, 2.0 - (k - 120) * 0.1)) / 60.0; var x := Transform3D(Basis(), Vector3(0, -6, -way)); h.step(x, [], 1.0 / 60.0); var inv := (x * Transform3D(Basis(), Vector3(0, -1.31, 0))).affine_inverse()
		if fault: h.grip.fill(0.0)
		for q in under: most = maxf(most, (inv * h.p[q] - h.rest[q]).length() * 1000.0)
	h.queue_free(); ok("H13 as she brakes hard, what lies under an ear cup stays there, under 5 mm", under.size() > 8 and most < 5.0, "%.1f mm, %d joints" % [most, under.size()])
	var tr := trembles(); ok("H14 in a swim no bundle trembles: its end changes its step by less than 1.5 mm a tick (until 2 Jan 2027 7.3)", tr[0] < 1.5, "%.2f mm, lock %d" % tr)
func _initialize() -> void:
	fault = OS.get_cmdline_user_args().has("--fault")
	if not FileAccess.file_exists(Hair.DIR + "girl_hair.json"): print("FAIL no girl_hair.json"); quit(1); return
	var still := func(_t: float) -> Transform3D: return Transform3D(Basis(), Vector3(0, -6, 0))
	var a := run(still, 8.0, 60); var lo := Vector3.INF; var hi := -Vector3.INF
	for i in range(240, a.way.size()): lo = lo.min(a.ends[i][3]); hi = hi.max(a.ends[i][3])
	var drift: float = (hi - lo).length() * 100.0
	ok("H1 hanging still an end drifts with the water, 0.4 to 5 cm", drift > 0.4 and drift < 5.0, "%.1f cm" % drift)
	var turn := func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, 0.0 if fault else clampf(t - 1.0, 0.0, 1.0) * PI / 2.0), Vector3(0, -6, 0))
	var b := run(turn, 5.0, 60)
	var one := 0.0
	for i in range(60, 130):
		var s := 0.0; for d in b.ends[i]: s += Vector2(d.x, d.z).length()
		one = maxf(one, s / b.ends[i].size() * 100.0)
	ok("H2 turning her head 90 degrees in a second the ends stay behind, 3 to 12 cm", one > 3.0 and one < 12.0, "%.1f cm" % one)
	var swim := func(t: float) -> Transform3D: return Transform3D(Basis(), Vector3(0, -6, -clampf(t - 1.0, 0.0, 3.0) * 2.0))      # she looks to -z
	var c := run(swim, 8.0, 60); var back: float = c.way[230].z
	ok("H3 at 2 m/s the ends stream back, 5 to 16 cm", back > 5.0 and back < 16.0, "%.1f cm" % back)
	var past := 0.0; for i in range(240, 330): past = maxf(past, -c.way[i].z)
	ok("H3b when she stops the water carries them past their place, 0.3 to 5 cm", past > 0.3 and past < 5.0, "%.1f cm" % past)
	var rest_ := 0.0; for i in range(420, 470): rest_ = maxf(rest_, (c.way[i] - a.way[i]).length())
	ok("H4 three seconds after she stops they hang as before, under 1.5 cm off", rest_ < 1.5, "%.1f cm" % rest_)
	ok("H5 no joint goes into her head or neck, under 4 mm", maxf(maxf(a.deep, b.deep), c.deep) < 3.0, "%.1f mm, neck and head: still %s turn %s swim %s" % [maxf(maxf(a.deep, b.deep), c.deep), a.why, b.why, c.why])
	var c20 := run(swim, 4.0, 20); var c120 := run(swim, 4.0, 120); var d1: float = ((c20.way[78] as Vector3) - c120.way[78 * 6 + 5]).length()
	ok("H6 the same at 20 and at 120 pictures a second, under 1.5 cm", d1 < 1.5, "%.2f cm" % d1)
	var ship := func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, clampf(t - 3.0, 0.0, 2.0) * 0.6), Vector3(0, -6, -clampf(t - 1.0, 0.0, 5.0) * 5.0))
	var e := run(ship, 6.0, 60, not fault); var off := 0.0
	for i in range(60, 350): off = maxf(off, (e.way[i] - a.way[i]).length())
	ok("H7 in a cabin that drives at 5 m/s and turns, her hair hangs as at rest, under 1.5 cm off", off < 1.5, "%.2f cm" % off)
	var hook := folded([func(t: float) -> Basis: return Basis(Vector3.RIGHT, -0.6 if t < 1.0 else 0.0), func(t: float) -> Basis: return Basis(Vector3.UP, sin(minf(t, 3.0) * 6.0) * 1.2 * smoothstep(3.0, 2.8, t))])
	ok("H8 two seconds after a quick turn no end stays caught behind an ear cup, bent 30 degrees more than it was made", hook[0] < 30.0, "%.0f degrees, lock %d" % hook)
	var lp := leaps(); ok("H16 looking round and coming up to the surface no end leaps out of an ear cup: one tick's step at most 1.5 cm longer than those before and after it (until 2 Jan 2027 4.7)", lp[0] < 1.5, "%.1f cm, lock %d, tick %d" % lp)
	# the drawn locks, all three sizes: her headphones' cups are discs of 62 mm, 146 to 207 mm from her middle. A lock goes under one or lies over it; one that ran into it ended there like a sawn plank (until 29 Dec 2026)
	var into := []; var one_joint := [];
	for i in 3:
		var ar: Array = (load(Hair.DIR + "girl_hair_%d.res" % i) as Mesh).surface_get_arrays(0); var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var W: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]; var B: PackedInt32Array = ar[Mesh.ARRAY_BONES]; var U: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]; var n := 0; var hard := 0; var free := 0
		for k in V.size():
			var q := V[k]; if fault: q.x *= 1.12
			if absf(q.x) > 0.150 and absf(q.x) < 0.203 and Vector2(q.y - 1.400, q.z + 0.008).length() < 0.055: n += 1
			if B[4 * k + 1] > 0 and U[k].y > 0.5: free += 1; hard += 1 if maxf(W[4 * k], maxf(W[4 * k + 1], W[4 * k + 2])) > 0.8 else 0
		into.append(n); one_joint.append(snappedf(float(hard) / maxi(free, 1), 0.01))
	ok("H9 no lock runs into an ear cup: points inside, near 0, middle 0, far (from 11 m) under 3", into[0] == 0 and into[1] == 0 and into[2] < 3, into)
	ok("H10 a lock bends as one curve: no point hangs on one joint alone", one_joint == [0.0, 0.0, 0.0], one_joint)
	# where two bundles cross one lies on top (UV2.y, metres towards the eye; until 2 Jan 2027 they cut each other flat and left torn lines). Near and middle size alike, or the order would change as she comes nearer; the far one (from 11 m) has too few points to ask
	var far := 0.0; var over := []
	for i in 3:
		var ar: Array = (load(Hair.DIR + "girl_hair_%d.res" % i) as Mesh).surface_get_arrays(0); var B: PackedInt32Array = ar[Mesh.ARRAY_BONES]; var U: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]; var O: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV2]; var top := {}
		for k in U.size():
			if U[k].y > 0.35 and U[k].y < 0.7: var l := B[4 * k] / 5; top[l] = maxf(top.get(l, -1.0), O[k].y if not fault else 0.0)
			far = maxf(far, absf(O[k].y))
		over.append(top)
	var same := 0.0; var steps := {}
	for l in over[0]: same = maxf(same, absf(over[0][l] - over[1].get(l, 9.0))); steps[roundi(over[0][l] * 500.0)] = true
	ok("H15 crossing bundles lie one on the other: at least 6 layers, none drawn more than 22 mm nearer or farther, near and middle size alike within 1.5 mm", steps.size() >= 6 and far < 0.022 and same < 0.0015, "%d layers, %.1f mm, %.2f mm" % [steps.size(), far * 1000.0, same * 1000.0])
	feels_her()
	print("girl hair: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)

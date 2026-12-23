## Coelacanth test 0.1.0 (fish/coelacanth.gd): light enough, stroked like the living animal, touched where it is seen.
## Pass checks (written first): 3 detail levels, near <= 14,000 triangles, middle <= 4,500, far <= 1,000, one material each, same size within 3 %; skin side out;
## a stroke lasts 1.9 to 5.8 s; left and right fin opposite, chest fin together with the belly fin across (Fricke and Hissmann 1992); every joint sits inside the body,
## so no gap opens; no fin tip enters the body; hulls within 0.06 m of the moving skin; no jump when the beat wraps; eyes follow a swimmer within their
## reach; head down within 10 s of being asked; it drifts slower than 0.15 m/s.
## Run: godot --headless --path . --script res://tests/test_coelacanth.gd     (-- --fault hull: hulls left still, -- --fault gait: left and right together; both must FAIL)
extends SceneTree

const LIMIT := [14000, 4500, 1000]
var bad := 0

func _initialize() -> void: _run.call_deferred()

func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])

## fish/parted.gdshader vertex(), line for line
func _skin(c: Coelacanth, v: Vector3, k: Color) -> Vector3:
	var id := int(k.g * 16.0 + 0.5); var u := v.z / c._len + 0.5
	if id > 0:
		var w := c._turn[id].lerp(c._tip[id], k.r * k.r); var r: Vector3 = c.joints[id].root
		v = r + (v - r).rotated(w.normalized(), w.length()) if w.length() > 1e-5 else v
		u = r.z / c._len + 0.5
	return v + Vector3(c.bent(u), 0, 0)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not Coelacanth.available(): _res("coelacanth", false, "asset missing: tools/fetch_assets.py"); quit(1); return
	var c := Coelacanth.new(); c.paused = true; root.add_child(c); await physics_frame
	var skins := c.find_children("skin*", "MeshInstance3D", true, false); var box := AABB()
	for i in skins.size():
		var m: ArrayMesh = skins[i].mesh; var n: int = m.surface_get_array_index_len(0) / 3; var b := m.get_aabb(); if i == 0: box = b
		_res("level %d" % i, n <= LIMIT[i] and m.get_surface_count() == 1 and (b.size - box.size).length() < 0.03 * box.size.length(), "%d triangles, %.2f x %.2f x %.2f m" % [n, b.size.x, b.size.y, b.size.z])
	var a: Array = skins[0].mesh.surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var turned := 0; var vol := {}
	for i in range(0, I.size(), 3):
		var p := V[I[i]]; var q := V[I[i + 1]]; var r := V[I[i + 2]]; var id := int(C[I[i]].g * 16.0 + 0.5); vol[id] = float(vol.get(id, 0.0)) - p.dot(q.cross(r)) / 6.0 * 1000.0      # Godot's front face runs clockwise
		if (q - p).cross(r - p).dot(N[I[i]] + N[I[i + 1]] + N[I[i + 2]]) > 0.0: turned += 1
	_res("skin side out", turned < I.size() / 3 * 0.02 and range(7).all(func(k): return vol[k] > 0.0), "%d triangles against their light; litres: body %.0f, chest fin %.2f" % [turned, vol[0], vol[1]])
	# the stroke
	var rest: float = Coelacanth.STROKE_S[0]; var busy: float = Coelacanth.STROKE_S[1]; var id_of := {}
	for k in c.joints: id_of[c.joints[k].name] = k
	var shift := PI if "gait" in args else 0.0; var way := {}      # where each fin's end is through one beat: + = down for the paired fins, + = right for the two single ones
	for n in id_of:
		if String(n).begins_with("eye"): continue
		var o: Vector3 = c.joints[id_of[n]].out; var tr := []
		for s in 32: var w := c.fin_turn(id_of[n], TAU * s / 32.0 + (shift if n == "pec_r" else 0.0)); var d := o.rotated(w.normalized(), w.length()) - o; tr.append(d.x if n in ["dorsal2", "anal"] else -d.y)
		way[n] = tr
	var pair := maxf(_same(way.pec_l, way.pec_r), _same(way.pelvic_l, way.pelvic_r)); var across := minf(_same(way.pec_l, way.pelvic_r), _same(way.pec_r, way.pelvic_l)); var late := absf(_same(way.pec_l, way.dorsal2)); var both := _same(way.dorsal2, way.anal)
	_res("stroke", rest <= 5.8 and busy >= 1.9 and pair < -0.95 and across > 0.95 and late < 0.3 and both > 0.95, "%.1f s at rest, %.1f s busy; left against right %.2f, across %.2f, back fin to chest fin %.2f, back with anal fin %.2f" % [rest, busy, pair, across, late, both])
	# joints inside the body, tips outside it, at every beat; counted by how often a ray leaves the body
	var body := []
	var a2: Array = skins[1].mesh.surface_get_arrays(0); var V2: PackedVector3Array = a2[Mesh.ARRAY_VERTEX]; var C2: PackedColorArray = a2[Mesh.ARRAY_COLOR]; var I2: PackedInt32Array = a2[Mesh.ARRAY_INDEX]
	for i in range(0, I2.size(), 3):
		if int(C2[I2[i]].g * 16.0 + 0.5) == 0 and absf(V2[I2[i]].y) < 0.26: body.append([V2[I2[i]], V2[I2[i + 1]], V2[I2[i + 2]]])
	var inside := func(p: Vector3) -> bool:
		var n := 0; var dir := Vector3(0.93, 0.31, 0.197).normalized() * (1.0 if p.x >= 0.0 else -1.0)
		for f in body: n += int(Geometry3D.ray_intersects_triangle(p, dir, f[0], f[1], f[2]) != null)
		return n % 2 == 1
	var loose := []
	for id in range(1, 7): if not inside.call(c.joints[id].root): loose.append(c.joints[id].name)
	var cut := 0
	for s in 8:
		c.beat = TAU * s / 8.0; c.pose()
		for i in range(0, V.size(), 23): if C[i].r > 0.55 and inside.call(_skin(c, V[i], C[i])): cut += 1
	_res("fins", loose.is_empty() and cut == 0, "joints outside the body: %s, tip points inside it: %d" % [str(loose), cut])
	# hulls
	var planes := []; var out := 0.0; var at := Vector3.ZERO
	for h in c._hulls: planes.append(_planes(h[0].shape))
	var still := []
	for h in c._hulls: still.append(h[0].transform)
	for s in 8:
		c._effort = 1.0; c.beat = TAU * s / 8.0; c.pose()
		for i in range(0, V.size(), 7):
			var q := _skin(c, V[i], C[i]); var best := 1e9
			for k in planes.size():
				var l: Vector3 = (still[k] if "hull" in args else c._hulls[k][0].transform).affine_inverse() * q; var d := -1e9
				for pl in planes[k]: d = maxf(d, pl.distance_to(l))
				best = minf(best, d)
			if best > out: out = best; at = V[i]
	_res("touched where seen", out < 0.06, "skin at most %.3f m outside its hulls, at %s" % [out, at])
	c.beat = 0.0; c.pose(); var p0 := []; for i in range(0, V.size(), 37): p0.append(_skin(c, V[i], C[i]))
	c.beat = TAU; c.pose(); var jump := 0.0; for i in p0.size(): jump = maxf(jump, (p0[i] as Vector3).distance_to(_skin(c, V[i * 37], C[i * 37])))
	_res("no jump at the wrap", jump < 0.001, "%.5f m" % jump)
	# behaviour
	var girl := Node3D.new(); root.add_child(girl); girl.global_position = Vector3(-1.6, 0.3, -1.2); c.watch = girl; c._effort = 0.0; var fast := 0.0
	for i in 600: var was := c._place().origin; c.step(1.0 / 60.0); fast = maxf(fast, was.distance_to(c._place().origin) * 60.0)      # the body itself moves with the physics step, a tick later
	var to: Vector3 = c.global_basis.inverse() * (girl.global_position - c.global_position)      # as it saw her
	var eye: Dictionary = c.joints[id_of["eye_l" if to.x < 0.0 else "eye_r"]]; var w: Vector3 = c._turn[id_of[eye.name]]; var look: Vector3 = (eye.out as Vector3).rotated(w.normalized(), w.length())
	var miss := look.angle_to(to); var room := (eye.out as Vector3).angle_to(to) - Coelacanth.EYE_TURN
	_res("looks at her", miss < maxf(room, 0.0) + 0.06, "eye %.2f rad off her, %.2f of it out of its reach" % [miss, maxf(room, 0.0)])
	_res("calm", fast < 0.15, "drifts at up to %.3f m/s" % fast)
	c.headstand = true
	for i in 600: c.step(1.0 / 60.0)
	_res("headstand", c._place().basis.z.y > 0.9, "tail up %.2f" % c._place().basis.z.y)
	print("COELACANTH test: ", "all pass" if bad == 0 else "%d failed" % bad); quit(1 if bad else 0)

## how alike two swings are: 1 = together, 0 = a quarter beat apart, -1 = opposite
func _same(a: Array, b: Array) -> float:
	var ma: float = a.reduce(func(x, y): return x + y) / a.size(); var mb: float = b.reduce(func(x, y): return x + y) / b.size(); var ab := 0.0; var aa := 0.0; var bb := 0.0
	for i in a.size(): ab += (a[i] - ma) * (b[i] - mb); aa += (a[i] - ma) ** 2; bb += (b[i] - mb) ** 2
	return ab / sqrt(aa * bb)

func _planes(s: ConvexPolygonShape3D) -> Array:
	var p := s.points; var mid := Vector3.ZERO; var out := []
	for v in p: mid += v / p.size()
	for i in p.size():
		for j in range(i + 1, p.size()):
			for k in range(j + 1, p.size()):
				var n := (p[j] - p[i]).cross(p[k] - p[i])
				if n.length() < 1e-7: continue
				var pl := Plane(n.normalized(), p[i]); if pl.distance_to(mid) > 0.0: pl = -pl
				var ok := true
				for v in p:
					if pl.distance_to(v) > 2e-4: ok = false; break
				if ok: out.append(pl)
	return out

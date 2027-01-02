## Shell ways test 0.1.0: does every crab and shrimp have a movement of its own, and is it sound? (fish/shell_ways.gd, shell_mind.gd, shell_ways.json; numbers written before the building: fish/SHELL_WAYS.md)
##  W1 all six kinds move in ONE body, the cleaner shrimp's; from 14 s of a clip, body and limb tips only, each is named by the kind whose other clips it is nearest to on the mean: at least 95 in 100, no kind under 90
##  W2 a hand that should be at its place (feeler, eye, grain, star) is within 0.15 units (3 to 5 mm of an animal of 8 cm) in at least 90 of 100 ticks
##  W3 outside a tail flip no joint goes faster than 30 units a second, and none turns by more than 35 degrees in a tick of 1/60 s
##  W4 a standing foot moves less than 0.05 mm; no body bone goes under the floor
##  W6 never completely still (Gary, 28 Dec): in any half second, whatever it does, its body, a hand AND a feeler have each moved at least 0.01 units (0.25 mm)
##  W7 no part of it cuts into another (Gary, 28 Dec: "Careful of clipping of body parts especially harlequin"): apart from what touches as it stands at rest, mouth limbs among themselves and the first joints of neighbours under the shell, nothing is deeper than 0.07 units (2 mm) in another part for more than 2 looks in 100, and never deeper than 0.20
##  W5 one tick of mind and body costs under 0.5 ms (own body)
##  godot --headless --path engine/godot -s res://tests/test_shell_ways.gd [-- name | cut | KIND ...] [--fault same]     (same: all six are given the cleaner's record, W1 must FAIL)
extends SceneTree
const LEARN := 14; const ASK := 12; const CLIP := 14.0
var bad := 0
func _res(what: String, ok: bool, msg: String) -> void: bad += int(not ok); print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])
func _flat(p: Vector3, _u: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
func _new(kind: String, body: String, n: int) -> Array:
	var of: String = ShellWays.file().kinds.get(body, {}).get("like", body); var a: ShellAnimal = load("res://fish/%s.gd" % of).new(); root.add_child(a); a.dress("" if of == body else body.trim_prefix(of + "_") + "/", n); a.ground = _flat; a.eye_at = a.get_global_position; a.move_as(kind, n, of); var m := ShellMind.new(a, n); m.start(Vector3.ZERO, Vector3.FORWARD); return [a, m]

func _process(_d: float) -> bool:
	var g := OS.get_cmdline_user_args(); var kinds: Array = ShellWays.file().kinds.keys()
	if g.is_empty() or "name" in g: _names(kinds.filter(func(k): return not ShellWays.file().kinds[k].has("like")), "same" in g)      # (a mother is of her kind, and does what she does with eggs the one body has not)
	if not "name" in g and not "cut" in g: for k in kinds: if g.is_empty() or k in g: _sound(k)
	if not "name" in g: for k in kinds: if g.is_empty() or k in g: _cuts(k, "loose" in g)
	print("%d failed" % bad); quit(int(bad > 0)); return true

# ---------------------------------------------------------------- W1
## What a clip looks like, in numbers: nothing of the act's name, only where body and tips are
func _look(kind: String, n: int) -> PackedFloat32Array:
	var q := _new(kind, "cleaner_shrimp", n); var a: ShellAnimal = q[0]; var m: ShellMind = q[1]; var dt := 1.0 / 30.0; var u := a.unit
	for i in 60: m.step(dt); m.pose(dt)
	var tips := {"arm_l": 0, "arm_r": 0, "hand_l": 0, "hand_r": 0, "jaw_l": 0, "jaw_r": 0}; var rows := []; var was := {}; var p0 := a.global_position; var f0 := m.face
	for i in range(int(CLIP / dt)):
		m.step(dt); m.pose(dt); var r := []; var v := (a.global_position - p0) / dt / u; p0 = a.global_position; var f := -a.global_basis.z; r.append_array([v.dot(f), absf(v.dot(a.global_basis.x)), v.y, absf(f.signed_angle_to(f0, Vector3.UP)) / dt, a.global_position.y / u]); f0 = f
		var th := a.skel.get_bone_global_pose(a.id.thorax); r.append_array([th.origin.x / u, th.origin.y / u, th.basis.get_euler().x, th.basis.get_euler().z, a.skel.get_bone_global_pose(a.id.tail).origin.y / u])
		var ta := {}
		for w in tips: var L: ShellLimb = a.ways.limb[w]; ta[w] = L.end / u; var vv: Vector3 = (ta[w] - was.get(w, ta[w])) / dt; r.append_array([ta[w].x * (-1.0 if w.ends_with("_l") else 1.0), ta[w].y, ta[w].z, vv.length()])
		was = ta; var wh := a.skel.get_bone_global_pose(a.id.whipa4_l).origin; r.append((wh - was.get("wh", wh)).length() / dt / u); was["wh"] = wh; rows.append(r)
	a.free(); var out := PackedFloat32Array(); var N := rows.size()
	for c in rows[0].size():
		var s := 0.0; var s2 := 0.0; var d := 0.0
		for i in N: s += rows[i][c]; s2 += rows[i][c] ** 2; d += absf(rows[i][c] - rows[maxi(i - 3, 0)][c])
		out.append(s / N); out.append(sqrt(maxf(s2 / N - (s / N) ** 2, 0.0))); out.append(d / N)
	return out
func _names(kinds: Array, same: bool) -> void:
	var X := []; var Y := []; var t0 := Time.get_ticks_msec()
	for k in kinds.size(): for n in range(LEARN + ASK): X.append(_look(kinds[0] if same else kinds[k], 100 * k + n + 1)); Y.append(k)
	if OS.has_environment("DUMP"): FileAccess.open(OS.get_environment("DUMP"), FileAccess.WRITE).store_string(JSON.stringify([X, Y]))
	var D: int = X[0].size(); var mean := PackedFloat32Array(); var dev := PackedFloat32Array(); var tell := PackedFloat32Array()      # each number weighed by how little it wanders within one kind
	for c in D:
		var w := 0.0; var total := 0.0
		for k in kinds.size():
			var s := 0.0; for n in LEARN: s += X[k * (LEARN + ASK) + n][c]
			s /= LEARN; mean.append(s); for n in LEARN: w += (X[k * (LEARN + ASK) + n][c] - s) ** 2
		dev.append(sqrt(w / (LEARN * kinds.size())) + 0.02); var mid := 0.0; for k in kinds.size(): mid += mean[c * kinds.size() + k] / kinds.size()
		for k in kinds.size(): total += (mean[c * kinds.size() + k] - mid) ** 2 / kinds.size()
		tell.append(sqrt(total) / dev[c])      # ... and by how well it tells the kinds apart
	var right := 0; var each := []; var mixed := {}
	for k in kinds.size():
		var ok := 0
		for n in range(LEARN, LEARN + ASK):
			var x: PackedFloat32Array = X[k * (LEARN + ASK) + n]; var best := 0; var near := INF
			for j in kinds.size():
				var d := 0.0
				for c in D: d += ((x[c] - mean[c * kinds.size() + j]) * tell[c] / dev[c]) ** 2
				if d < near: near = d; best = j
			if best == k: ok += 1
			else: mixed["%s taken for %s" % [kinds[k], kinds[best]]] = mixed.get("%s taken for %s" % [kinds[k], kinds[best]], 0) + 1
		right += ok; each.append(ok)
	var all := ASK * kinds.size(); _res("W1 named by movement alone, one body", right >= 0.95 * all and each.min() >= 0.9 * ASK, "%d of %d; each of %d: %s %s, %d s" % [right, all, ASK, each, mixed, (Time.get_ticks_msec() - t0) / 1000])

# ---------------------------------------------------------------- W2 to W5
func _sound(kind: String) -> void:
	var q := _new(kind, kind, 3); var a: ShellAnimal = q[0]; var m: ShellMind = q[1]; var dt := 1.0 / 60.0; var u := a.unit; var acts: Array = m.acts.keys(); var n := 0; var hit := 0; var asked := 0; var fast := [0.0, "", ""]; var turned := [0.0, "", ""]; var slip := 0.0; var low := 9.0; var cost := 0; var was := {}; var rot := {}; var feet := {}; var ticks := 60 * 5 * acts.size(); var flown := 0; var path := {"thorax": 0.0, "hand": 0.0, "whipa4_l": 0.0}; var least := {"thorax": 9.0, "hand": 9.0, "whipa4_l": 9.0}; var hand := "clawc_l"; var calm := {}
	for i in ticks:
		if m.t >= m.long - dt and m.flip_t < 0.0 and i > 120: m._next(acts[n % acts.size()]); n += 1
		var t0 := Time.get_ticks_usec(); m.step(dt); m.pose(dt); cost += Time.get_ticks_usec() - t0
		if i < 30: continue
		for w in a.ways.limb: var L: ShellLimb = a.ways.limb[w]; if L.there and (L.leg == null or L.leg.get("lent", false)): asked += 1; hit += int(L.end.distance_to(L.aim) < 0.15 * u)
		flown = 12 if m.flip_t >= 0.0 else flown - 1
		for b in a.id:
			var g := a.skel.get_bone_global_pose(a.id[b]); var r := a.skel.get_bone_pose_rotation(a.id[b])
			if was.has(b) and flown <= 0: var v: float = g.origin.distance_to(was[b]) / u / dt; var k: float = rad_to_deg(r.angle_to(rot[b])); if v > fast[0]: fast = [v, b, m.act]
			if was.has(b) and flown <= 0 and rad_to_deg(r.angle_to(rot[b])) > turned[0]: turned = [rad_to_deg(r.angle_to(rot[b])), b, m.act]
			var w: String = "hand" if b == hand else b
			if path.has(w) and was.has(b): path[w] += g.origin.distance_to(was[b]) / u
			was[b] = g.origin; rot[b] = r
			if b in ["thorax", "head", "a1", "a2", "a3", "a4", "a5", "a6"]: low = minf(low, (a.global_transform * g.origin).y / u)
		if i % 30 == 29:
			for w in path:
				if i > 60 and path[w] < least[w]: least[w] = path[w]; calm[w] = m.act
				path[w] = 0.0
		for l in a.legs:
			var stands: bool = l.k >= 1.0 and not l.get("lent", false) and not a.afloat
			if stands and feet.has(l.ix): slip = maxf(slip, feet[l.ix].distance_to(l.at))
			if stands: feet[l.ix] = l.at
			else: feet.erase(l.ix)
	print("-- ", kind); if not a.id.has("whipa4_l"): least.erase("whipa4_l")
	_res("W6 never still", least.values().min() > 0.01, "least in half a second, units: %s, in %s" % [least, calm]); _res("W2 hands arrive", asked > 0 and hit >= 0.9 * asked, "%d of %d" % [hit, asked]); _res("W3 no jump", fast[0] < 30.0 and turned[0] < 35.0, "fastest %.0f u/s %s in %s; most turned %.0f deg %s in %s" % (fast + turned))
	_res("W4 stands", slip < 5e-5 and low > 0.0, "slip %.4f mm, lowest body bone %.2f u over the floor" % [slip * 1000.0, low]); var ms := cost / 1000.0 / ticks; _res("W5 cost", ms < 0.5, "%.2f ms" % ms); a.free()

# ---------------------------------------------------------------- W7
## Its skin bone by bone, as edges and as triangles one can shoot at: an edge of one part that goes through a face of another is a cut one sees, and how far it goes past that face is how deep
const BIG := 200.0      # (the engine takes very small triangles for none)
func _parts(a: ShellAnimal) -> Array:
	var mi := a.skel.get_node("skin%d" % (a.FILES.size() - 1)) as MeshInstance3D; var A := mi.mesh.surface_get_arrays(0); var v: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var bo: PackedInt32Array = A[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]; var n := bo.size() / v.size(); var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]; var own := []; var f := {}
	for i in v.size():
		var b := 0
		for k in n: if w[i * n + k] > w[i * n + b]: b = k
		var j := mi.skin.get_bind_bone(bo[i * n + b]); own.append(a.skel.get_bone_name(j) if j >= 0 else String(mi.skin.get_bind_name(bo[i * n + b])))
	for t in range(0, ix.size(), 3):
		var b: String = own[ix[t]]
		if b.begins_with("whip") or b.begins_with("polyp") or b.begins_with("swim") or b.begins_with("net"): continue      # (threads and soft flaps give way)
		if own[ix[t + 1]] != b or own[ix[t + 2]] != b: continue      # (a joint's own skin stretches)
		if not f.has(b): f[b] = PackedVector3Array()
		for k in 3: f[b].append((v[ix[t + k]] - (a.rest[b] as Vector3)) * BIG)
	var out := []
	for b in f:
		var tm := TriangleMesh.new(); tm.create_from_faces(f[b]); var box := AABB(f[b][0], Vector3.ZERO)
		for p in f[b]: box = box.expand(p)
		out.append([b, a.id[b], f[b], tm, box.get_center(), box.size.length() * 0.5])
	return out
func _joined(a: ShellAnimal, i: int, j: int) -> bool:
	var ni := a.skel.get_bone_name(i); var nj := a.skel.get_bone_name(j)
	if ni.substr(0, 4) in ["palp", "jawa", "jawb", "jawc"] and nj.substr(0, 4) in ["palp", "jawa", "jawb", "jawc"]: return true      # (mouth limbs lie in a pack, also in life)
	if ni.begins_with("feeler") or nj.begins_with("feeler"): return true      # (a hand that combs a feeler holds it)
	if ni.contains("a_") and nj.contains("a_") and ni.right(2) == nj.right(2) and not (ni.begins_with("a") or nj.begins_with("a")): return true      # (and so do the first joints of neighbouring limbs, under the shell)
	var pi := a.skel.get_bone_parent(i); var pj := a.skel.get_bone_parent(j); return i == j or pi == j or pj == i or pi >= 0 and a.skel.get_bone_parent(pi) == j or pj >= 0 and a.skel.get_bone_parent(pj) == i
## how deep part is in part now: "clawc_l in thorax" -> units
func _depths(a: ShellAnimal, L: Array) -> Dictionary:
	var o := {}; var X := []
	for l in L: var g := a.skel.get_bone_global_pose(l[1]); g.origin *= BIG; X.append([g, g * (l[4] as Vector3)])
	for i in L.size():
		for j in L.size():
			if i == j or (X[i][1] as Vector3).distance_squared_to(X[j][1]) > (L[i][5] + L[j][5]) ** 2 or _joined(a, L[i][1], L[j][1]): continue
			var t: Transform3D = (X[j][0] as Transform3D).affine_inverse() * (X[i][0] as Transform3D); var deep := 0.0; var F: PackedVector3Array = t * (L[i][2] as PackedVector3Array); var tm: TriangleMesh = L[j][3]; var c: Vector3 = L[j][4]; var r: float = L[j][5]
			for k in range(0, F.size(), 3):
				if (F[k] - c).length_squared() > r * r * 1.6: continue
				for e in 3:
					var p := F[k + e]; var q := F[k + (e + 1) % 3]; var h := tm.intersect_segment(p, q)
					if h: deep = maxf(deep, minf(absf((h.normal as Vector3).dot(p - h.position)), absf((h.normal as Vector3).dot(q - h.position))))
			if deep > 0.0: o[L[i][0] + " in " + L[j][0]] = deep / BIG / a.unit
	return o
func _cuts(kind: String, loose := false) -> void:
	var q := _new(kind, kind, 3); var a: ShellAnimal = q[0]; var m: ShellMind = q[1]; var L := _parts(a); var dt := 1.0 / 60.0; a.skel.reset_bone_poses(); var rest := _depths(a, L); var n := 0; var bad_ := 0; var worst := {}; var often := {}; var in_ := {}
	if loose: a.ways.keep_apart = false
	for w in m.acts.keys() + m.acts.keys():
		m._next(w)
		for i in 240:
			m.step(dt); m.pose(dt); if m.act != w: break
			if i % 9 != 8: continue
			n += 1; var d := _depths(a, L); var most := 0.0
			for l in L:
				if (l[0] as String).begins_with("leg"): continue      # (toes stand on it)
				var g: Transform3D = a.skel.global_transform * a.skel.get_bone_global_pose(l[1]); g.basis = g.basis.scaled(Vector3.ONE / BIG)
				var low := INF
				for p: Vector3 in l[2]: low = minf(low, (g * p).y)
				if low < 0.0: d[l[0] + " in the ground"] = -low / a.unit
			for k in d: var e: float = d[k] - maxf(rest.get(k, 0.0), 0.0); if e > 0.07: often[k] = often.get(k, 0) + 1; most = maxf(most, e); if e > worst.get(k, 0.0): worst[k] = snappedf(e, 0.01); in_[k] = w
			if most > 0.07: bad_ += 1
	var top := often.keys(); top.sort_custom(func(x, y): return often[x] > often[y]); var deepest := 0.0; for k in worst: deepest = maxf(deepest, worst[k])
	_res("W7 nothing cuts " + kind, bad_ <= 0.02 * n and deepest <= 0.20, "%d of %d looks, deepest %.2f; %s" % [bad_, n, deepest, "; ".join(top.slice(0, 14).map(func(k): return "%s %dx %.2f %s" % [k, often[k], worst[k], in_[k]]))]); a.free()

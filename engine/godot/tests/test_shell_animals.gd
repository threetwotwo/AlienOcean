## Shell animals test 0.2.0 (fish/shell_animal.gd and every animal on it; WHO below).
## "kind/eggs" = the same animal in its body that carries eggs: one soft body more, so 300 triangles more at the middle level.
## Pass checks (written first): 3 detail levels, no more triangles than its row in WHO allows (the finest only within 0.9 m of her eye), one surface (the finest a second one for hairs and soft flesh), without its hairs of the same height within 4 %; what the finest skin of back, tail and claws shows is inside its solids within 3 mm;
## a round walked at half its top speed over a bumpy floor: a standing foot moves less than 0.01 mm, its drawn toe is within 1.5 mm of where it stands, never fewer than 3 of its feet on the floor, a crab walking sideways, no foot more
## than 1 mm inside it; standing still, no foot steps; one tick costs under 0.4 ms (headless, this machine); two animals of one kind don't move as one;
## walked at 60 ticks a second before an eye 3.5 m and 8 m off it costs at most 0.6 and 0.3 of that beside her, its standing feet still don't move and it is never further behind its way than 5 mm (8 m: 10 mm).
## Run: godot --headless --path . --script res://tests/test_shell_animals.gd     (-- --fault slide: the feet are dragged along, must FAIL)
extends SceneTree
const WHO := {"harlequin_shrimp": {"tris": [90000, 8600, 3900], "far": "flap_l", "solids": 7, "ms": 0.4}, "glass_shrimp": {"glass": true, "tris": [90000, 8800, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "cleaner_shrimp": {"glass": true, "tris": [90000, 8800, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "cleaner_shrimp/eggs": {"glass": true, "tris": [90000, 9100, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "banded_shrimp": {"glass": true, "tris": [90000, 8800, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "anemone_shrimp": {"glass": true, "tris": [90000, 8800, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "boxer_crab": {"tris": [90000, 10500, 4700], "far": "polyp_l", "solids": 3, "ms": 0.5, "side": true}, "porcelain_crab": {"tris": [90000, 9000, 3900], "far": "clawc_l", "solids": 3, "ms": 0.5, "side": true}, "banded_shrimp/female": {"glass": true, "tris": [90000, 9100, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "banded_shrimp/male": {"glass": true, "tris": [90000, 8800, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "harlequin_shrimp/female": {"tris": [90000, 8600, 3900], "far": "flap_l", "solids": 7, "ms": 0.4}, "harlequin_shrimp/male": {"tris": [90000, 8600, 3900], "far": "flap_l", "solids": 7, "ms": 0.4}, "anemone_shrimp/female": {"glass": true, "tris": [90000, 9100, 3900], "far": "whipa4_l", "solids": 5, "ms": 0.5}, "boxer_crab/female": {"tris": [90000, 10500, 4700], "far": "polyp_l", "solids": 4, "ms": 0.5, "side": true}}
var who := ""; var row := {}
var bad := 0
func _initialize() -> void: _run.call_deferred()
func _res(what: String, ok: bool, msg: String) -> void: bad += int(not ok); print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])
func _floor(p: Vector3, _up: Vector3) -> Vector3: return Vector3(p.x, 0.004 * sin(p.x * 60.0) * cos(p.z * 47.0), p.z)
func _eye() -> Vector3: return Vector3(0, 0.5, 0)
func _high(m: Mesh) -> float:      # without the hairs and fans, which only the finest has; soft flesh (an anemone's fingers, blue 1) counts, coarser levels have it in their one skin
	var lo := 1e9; var hi := -1e9
	for k in m.get_surface_count():
		var arr := m.surface_get_arrays(k); var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i in V.size():
			if k == 0 or C[i].b > 0.5: lo = minf(lo, V[i].y); hi = maxf(hi, V[i].y)
	return hi - lo
func _new(n: int) -> ShellAnimal: var a: ShellAnimal = load("res://fish/%s.gd" % who.get_slice("/", 0)).new(); root.add_child(a); a.dress(who.get_slice("/", 1) + "/" if "/" in who else "", n); a.ground = _floor; a.eye_at = _eye; return a

func _run() -> void:
	for w in WHO: who = w; row = WHO[w]; print("-- ", w); await _one()
	print("%d failed" % bad); quit(int(bad > 0))
func _one() -> void:
	if not ResourceLoader.exists("res://assets/creatures/%s/body.glb" % who): _res(who, false, "asset missing: tools/fetch_assets.py"); return
	var slide := "slide" in OS.get_cmdline_user_args(); var a := _new(1); var b := _new(2); var tall := 0.0
	for i in 3:
		var m: Mesh = (a.skel.get_node("skin%d" % i) as MeshInstance3D).mesh; var tris := 0; for k in (m.get_surface_count() if row.has("glass") else 1): tris += m.surface_get_arrays(k)[Mesh.ARRAY_INDEX].size() / 3
		var h := _high(m); tall = h if i == 0 else tall
		_res("level %d" % i, tris <= row.tris[i] and absf(h - tall) < 0.04 * tall and m.get_surface_count() <= (2 if i == 0 or row.has("glass") else 1), "%d triangles, %.1f cm tall" % [tris, h * 100.0])
	a.pose(Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.0); await physics_frame; await physics_frame
	var V := PackedVector3Array(); var J := PackedInt32Array(); var W := PackedFloat32Array(); var fine: Mesh = (a.skel.get_node("skin0") as MeshInstance3D).mesh; var per := 0      # everything but its hairs: an animal of glass has its shell and limbs in the second surface
	for k in fine.get_surface_count():
		var arr := fine.surface_get_arrays(k); var n: int = arr[Mesh.ARRAY_VERTEX].size(); per = arr[Mesh.ARRAY_BONES].size() / n
		if k > 0 and Array(arr[Mesh.ARRAY_COLOR]).all(func(c): return c.b < 0.65 or c.b > 0.8): continue
		for i in n:
			if k > 0 and arr[Mesh.ARRAY_COLOR][i].b < 0.5: continue
			V.append(arr[Mesh.ARRAY_VERTEX][i]); for j in per: J.append(arr[Mesh.ARRAY_BONES][i * per + j]); W.append(arr[Mesh.ARRAY_WEIGHTS][i * per + j])
	var sk: Skin = (a.skel.get_node("skin0") as MeshInstance3D).skin; var seen := 0; var out := 0.0; var way := PackedVector3Array()
	for i in 300: var z := 1.0 - 2.0 * (i + 0.5) / 300.0; way.append(Vector3(sqrt(1 - z * z) * cos(i * 2.399963), z, sqrt(1 - z * z) * sin(i * 2.399963)))
	for h in a._solids:      # how far the skin of a bone stands out of its solid, whichever way one looks (worked out here: the engine's own overlap test is not exact on things of millimetres)
		var top := PackedFloat32Array(); top.resize(300); var pts: PackedVector3Array = h[0].shape.points
		for k in 300: top[k] = -1.0; for p in pts: top[k] = maxf(top[k], p.dot(way[k]))
		for i in range(0, V.size(), 7):
			var bn := sk.get_bind_name(J[i * per]); var bone: int = a.id[bn] if a.id.has(bn) else sk.get_bind_bone(J[i * per])
			if bone != h[1] or W[i * per] < 0.9: continue
			seen += 1; var p: Vector3 = sk.get_bind_pose(J[i * per]) * V[i]; for k in 300: out = maxf(out, p.dot(way[k]) - top[k])
	var hit := PhysicsRayQueryParameters3D.create(Vector3(0, 0.2, 0), Vector3(0, 0.01, 0), 2); var touched := not root.get_world_3d().direct_space_state.intersect_ray(hit).is_empty()
	_res("touched where seen", seen > 300 and out < 0.003 and a._solids.size() == row.solids and touched, "%.1f mm at most outside its solids, %d points, a ray from above %s" % [out * 1e3, seen, "meets it" if touched else "goes through"])
	var beside := 0.0      # the toe one sees, and where the foot stands: the lowest point of the last joint's own skin, as it is drawn
	for l in a.legs:
		var low := Vector3(0, INF, 0); var last: int = a.id[l.bones[3]]
		for i in V.size():
			var bn := sk.get_bind_name(J[i * per]); if (a.id[bn] if a.id.has(bn) else sk.get_bind_bone(J[i * per])) != last or W[i * per] < 0.9: continue
			var q: Vector3 = a.skel.get_bone_global_pose(last) * sk.get_bind_pose(J[i * per]) * V[i]; if q.y < low.y: low = q
		beside = maxf(beside, (a.global_transform * low).distance_to(l.at))
	_res("toes on their footholds", beside < 0.0015, "%.1f mm at most from the toe one sees to where the foot stands" % (beside * 1e3))
	# the walk
	var v := a.top_speed() * 0.5; var r := 0.25; var slip := 0.0; var miss := 0.0; var least := 6; var into := 0.0; var steps := 0; var was := []; var up_ := []; var t0 := 0; var us := 0
	for i in 900:
		var w := i / 30.0 * v / r; var p := Vector3(cos(w) * r, 0, sin(w) * r); p = _floor(p, Vector3.UP); t0 = Time.get_ticks_usec(); a.pose(p, Vector3(cos(w), 0, sin(w)) if row.has("side") else Vector3(-sin(w), 0, cos(w)), Vector3.UP, 1.0 / 30.0); us += Time.get_ticks_usec() - t0
		if slide: for l in a.legs: l.at += Vector3(0.0004, 0, 0)
		if i == 0: was = a.legs.map(func(l): return l.at); up_ = a.legs.map(func(l): return l.k < 1.0); continue
		var down := 0
		for j in a.legs.size():
			var l: Dictionary = a.legs[j]; var fl: bool = l.k < 1.0
			if fl and not up_[j]: steps += 1
			if not fl:
				down += 1
				if not up_[j]: slip = maxf(slip, (l.at as Vector3).distance_to(was[j]))
				var d: int = a.id[l.bones[3]]; var toe: Vector3 = a.global_transform * (a.skel.get_bone_global_pose(d) * (l.p[4] - l.p[3])); if i > 30: miss = maxf(miss, toe.distance_to(l.at))
			into = maxf(into, _floor(l.at, Vector3.UP).y - l.at.y); was[j] = l.at; up_[j] = fl
		if i > 30: least = mini(least, down)
	_res("feet stand still", slip < 1e-5 and into < 0.001, "%.3f mm slip, %.2f mm inside the floor, %d steps in 30 s at %.1f cm/s" % [slip * 1e3, into * 1e3, steps, v * 100.0])
	_res("legs reach their feet", miss < 0.0015, "%.2f mm at most" % (miss * 1e3)); _res("three on the floor", least >= 3, "%d at least" % least)
	_res("cost", us / 900.0 < row.ms * 1000.0, "%.2f ms a tick" % (us / 9e5))
	for q in [[3.5, 0.6, 0.005], [8.0, 0.3, 0.010]]:
		var c := _new(3); var off: float = q[0]; var u2 := 0; var u1 := 0; var lag := 0.0; var slid := 0.0; var old := []
		var part := {true: [], false: []}      # (ticks by sixties, the middle one counts: a hiccup of the machine is not the animal's)
		for near in [true, false]:
			c.eye_at = func() -> Vector3: return Vector3(0, 0.5 if near else off, 0)
			for i in 600:
				var w := i / 60.0 * v / r; var p := _floor(Vector3(cos(w) * r, 0, sin(w) * r), Vector3.UP); t0 = Time.get_ticks_usec(); c.pose(p, Vector3(cos(w), 0, sin(w)) if row.has("side") else Vector3(-sin(w), 0, cos(w)), Vector3.UP, 1.0 / 60.0); t0 = Time.get_ticks_usec() - t0
				if i % 60 == 0: part[near].append(0)
				part[near][-1] += t0
				if i > 30 and not near: lag = maxf(lag, c.global_position.distance_to(p)); for j in c.legs.size(): if c.legs[j].k >= 1.0 and old[j][1]: slid = maxf(slid, (c.legs[j].at as Vector3).distance_to(old[j][0]))
				old = c.legs.map(func(l): return [l.at, l.k >= 1.0])
		for near in part: part[near].sort()
		u1 = part[true][5] * 10; u2 = part[false][5] * 10
		_res("cheaper %.1f m off" % off, u2 < u1 * float(q[1]) and lag < float(q[2]) and slid < 1e-5, "%.3f ms a tick for %.3f, %.1f mm behind, %.3f mm slip" % [u2 / 6e5, u1 / 6e5, lag * 1e3, slid * 1e3]); c.free()
	steps = 0; var p0 := a.global_position; var f0 := -a.global_basis.z; var same := 0.0; b.pose(p0, f0, Vector3.UP, 0.0)
	for i in 300:
		a.pose(p0, f0, Vector3.UP, 1.0 / 30.0); b.pose(p0, f0, Vector3.UP, 1.0 / 30.0); if i > 60: for l in a.legs: steps += int(l.k < 1.0)
		same = maxf(same, a.where(row.far).distance_to(b.where(row.far)))
	_res("stands when it stands", steps == 0, "%d ticks with a foot up" % steps); _res("no two alike", same > 0.0003, "%.1f mm apart" % (same * 1e3))
	a.queue_free(); b.queue_free(); await process_frame

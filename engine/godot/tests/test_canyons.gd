## Canyons play test 0.1.0 (23 Dec 2026): the grey low way's own two visitors (tests/test_grey_low_way.gd) swim the finished place, same way, same plans: does the
## real rock leave her way, her camera and the things to do as good as they were? Measured against sandboxes/canyons/PASS.md by tests/canyons_check.py.
extends "res://tests/test_grey_low_way.gd"

func _record() -> String: return "res://sandboxes/canyons/profile.json"

## The First Cave's three sharks are alive here (record key "heap"), no longer a colony at rest.
func _heap(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("heap") != null)[0]
func _subject(sp: String) -> Dictionary:
	sp = _worn(sp); if sp != "nurse_shark": return super._subject(sp)
	var eye: Vector3 = g.girl.eye_point(); var best := {}; var near := INF
	for k in _heap().skins:
		var q: Dictionary = k.observe_subject(eye, Vector3.FORWARD)
		if not q.is_empty() and eye.distance_to(q.pos) < near: near = eye.distance_to(q.pos); best = q
	return best
## The plain chromis and damselfish of the grey level are finished sergeant damselfish here (sandboxes/canyons/hover.json).
func _worn(sp: String) -> String: return "sergeant_damselfish" if sp in ["chromis", "damselfish"] else sp
## Sweepers hang in three places of the Canyons; these tests mean those of the First Cave, whichever way they are made (a colony, or the record's "hang").
func _col(sp: String):
	if _worn(sp) == "sergeant_damselfish":      # of the groups over the corals the one nearest to her
		var fs: Array = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("species") == "sergeant_damselfish"); var me: Vector3 = g.girl.eye_point()
		fs.sort_custom(func(a, b): return a.sim.middle.distance_to(me) < b.sim.middle.distance_to(me)); return fs[0]
	if sp != "glassy_sweeper": return super._col(sp)
	var all: Array = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("species") == sp); var cave := w(19, -19.5, -12)
	all.sort_custom(func(a, b): return a.sim.middle.distance_to(cave) < b.sim.middle.distance_to(cave)); return all[0]
func _row() -> Array:
	var ra = _turtle().brain; var sky = g.find_child("SkyShare", true, false); var h = _heap().heap
	return [snappedf(h.sharks.filter(func(s): return h.in_bed(s)).size() / 3.0, 0.01), snappedf(_col("glassy_sweeper").sim.out_share(), 0.01), ra.state, snappedf(ra.trust, 0.01), snappedf(sky.seen, 0.01) if sky != null else -1.0]

## The visitors swim the new cave (C1 to C7 pass with it).
func _new_way(plan: Array, v: float) -> Array:      # from the cave's door to the ledge: the new cave's own way
	var calm := v < 1.0; var out := []; var skip := false
	for q in plan:
		if q[0] == "mark" and q[1] == "in":
			out.append(q); skip = true
			if calm: out += [["go", w(31.0, -20.2, -16.6), 0.3, 0.8], ["mark", "sharks"], ["film", "nurse_shark", 45.0, 2], ["mark", "sharks done"], ["creep", 40.0], ["go", w(23.6, -19.3, -16.0), 0.6, 1.0], ["mark", "seat"], ["film", "glassy_sweeper", 30.0], ["mark", "seat done"], ["mark", "leave"]]
			for k in [w(28, -20, -15.9), w(23.6, -19.3, -16.2), w(19.6, -18.0, -16.2), w(14.2, -17.6, -16.2), w(9.9, -17, -16.4)] if not calm else [w(19.6, -18.0, -16.2), w(14.2, -17.6, -16.2), w(9.9, -17, -16.4)]: out.append(["go", k, v, 1.2])
			out.append(["mark", "out"])
			for k in [w(3.8, -17.1, -16.2), w(-0.8, -15.4, -15.2), w(-2.4, -11.8, -13.2), w(-3.8, -8.6, -11.2), w(-8.6, -6.4, -8.4), w(-12, -6, -6.6), w(-20, -6.4, -5.2), w(-28, -7.2, -5.6), w(-33, -9.0, -6.6)]: out.append(["go", k, v, 1.2])
		if q[0] == "mark" and q[1] == "ledge" or q[0] == "go" and (q[1] as Vector3).distance_to(w(-42, -6.4, -6.6)) < 0.1: skip = false
		if not skip: out.append(q)
	return out
func _calm() -> Array: return _new_way(super._calm(), 0.8)
func _rushed() -> Array: return _new_way(super._rushed(), 1.0)


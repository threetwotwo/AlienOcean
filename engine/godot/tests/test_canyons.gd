## Canyons play test 0.1.0 (23 Dec 2026): the grey low way's own two visitors (tests/test_grey_low_way.gd) swim the finished place, same way, same plans: does the
## real rock leave her way, her camera and the things to do as good as they were? Measured against sandboxes/canyons/PASS.md by tests/canyons_check.py.
extends "res://tests/test_grey_low_way.gd"

func _record() -> String: return "res://sandboxes/canyons/profile.json"

## The First Cave's three sharks are alive here (record key "heap"), no longer a colony at rest.
func _heap(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("heap") != null)[0]
func _subject(sp: String) -> Dictionary:
	if sp != "nurse_shark": return super._subject(sp)
	var eye: Vector3 = g.girl.eye_point(); var best := {}; var near := INF
	for k in _heap().skins:
		var q: Dictionary = k.observe_subject(eye, Vector3.FORWARD)
		if not q.is_empty() and eye.distance_to(q.pos) < near: near = eye.distance_to(q.pos); best = q
	return best
## Sweepers hang in three places of the Canyons; these tests mean those of the First Cave, whichever way they are made (a colony, or the record's "hang").
func _col(sp: String):
	if sp != "glassy_sweeper": return super._col(sp)
	var all: Array = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("species") == sp); var cave := w(19, -19.5, -12)
	all.sort_custom(func(a, b): return a.sim.middle.distance_to(cave) < b.sim.middle.distance_to(cave)); return all[0]
func _row() -> Array:
	var ra = _turtle().brain; var sky = g.find_child("SkyShare", true, false); var h = _heap().heap
	return [snappedf(h.sharks.filter(func(s): return h.in_bed(s)).size() / 3.0, 0.01), snappedf(_col("glassy_sweeper").sim.out_share(), 0.01), ra.state, snappedf(ra.trust, 0.01), snappedf(sky.seen, 0.01) if sky != null else -1.0]

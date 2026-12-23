## Giants' homes 0.1.0 (ecosystem thread, 23 Dec 2026): finds free water for the animals that live in the giant coral trees and writes them into sandboxes/grey_giants/profile.json ("more": {"colonies"}). Seeded; run it again when a tree's
## shape has changed. Each group: balls [x, y, z, r] it lives in (level coordinates), how many, the free water round each one (m) and the least distance between two; "away" must be free too.
## Run: godot --headless --path . --script res://tools/blockout/giants_homes.gd
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const PATH := "res://sandboxes/grey_giants/profile.json"
const GROUPS := [
	{"n": 10, "free": 0.28, "apart": 0.62, "flat": 0.42, "in": [[-47.0, 6.0, -22.6, 1.4], [-48.0, 3.2, -22.6, 1.3], [-46.0, 8.8, -22.6, 1.3]],
		"rec": {"kind": "roof", "species": "spotted_sweetlips", "label": "Many-spotted sweetlips", "doing": "resting in the shade of the Fallen One", "second": "letting you lie among them", "size": 0.6, "flow_deg": 280, "seed": 71, "away": [2.6, 0.4, 0.5],
			"fish": {"long": 0.60, "tall": 1.15, "colour": [0.52, 0.50, 0.42], "turn": 0.16, "sway": [0.07, 0.7]}, "params": {"fid_m": 2.0, "trust_s": 18, "hide_hl": 0.35, "rise_hl": 2.4, "wait_lo": 2.0, "wait_hi": 6.0}}},
	{"n": 170, "free": 0.10, "apart": 0.16, "flat": 0.8, "in": [[12.0, -9.0, -20.3, 1.25], [12.0, -9.0, -18.9, 1.6]],
		"rec": {"kind": "roof", "species": "golden_sweeper", "label": "Golden sweepers", "doing": "filling the Grandmother's hollow", "second": "closing round you", "size": 0.5, "flow_deg": 0, "seed": 72,
			"fish": {"long": 0.09, "tall": 1.3, "colour": [0.62, 0.42, 0.16], "turn": 0.45}, "params": {"fid_m": 1.3, "trust_s": 16, "wait_lo": 0.3, "wait_hi": 1.2, "rise_hl": 0.7}}},
	{"n": 4, "free": 0.18, "apart": 0.5, "flat": 0.5, "in": [[-25.0, 14.0, -20.5, 0.85], [-26.6, 16.4, -20.7, 0.8]],
		"rec": {"kind": "roof", "species": "young_batfish", "label": "Young batfish", "doing": "drifting like a dead leaf", "second": "a small fish after all", "size": 0.3, "flow_deg": 0, "seed": 73,
			"fish": {"long": 0.10, "tall": 2.1, "thin": 0.8, "colour": [0.45, 0.22, 0.08], "turn": 1.2, "roll": 1.15, "sway": [0.12, 0.6]}, "params": {"fid_m": 0.9, "trust_s": 18, "wait_lo": 2.0, "wait_hi": 5.0, "rise_hl": 1.6}}},
	{"n": 3, "free": 0.2, "apart": 0.5, "flat": 0.4, "in": [[-25.0, 16.8, -20.7, 0.9], [-26.8, 10.2, -20.7, 0.8]],
		"rec": {"kind": "roof", "species": "young_sweetlips", "label": "Young sweetlips", "doing": "dancing in the root tent", "second": "dancing round you", "size": 0.3, "flow_deg": 0, "seed": 74,
			"fish": {"long": 0.08, "tall": 1.2, "colour": [0.62, 0.58, 0.48], "turn": 1.5, "sway": [0.10, 5.0]}, "params": {"fid_m": 0.9, "trust_s": 16, "wait_lo": 1.0, "wait_hi": 3.0}}},
	{"n": 60, "free": 0.08, "apart": 0.17, "flat": 0.9, "in": [[-25.0, 14.0, -19.9, 1.1], [-25.0, 14.0, -19.2, 1.2]],
		"rec": {"kind": "roof", "species": "young_cardinalfish", "label": "Young cardinalfish", "doing": "hanging between the roots", "size": 0.3, "flow_deg": 0, "seed": 75, "fish": {"long": 0.05, "tall": 1.2, "colour": [0.60, 0.34, 0.24], "turn": 0.6}, "params": {"fid_m": 1.0, "wait_lo": 0.4, "wait_hi": 1.5}}}]
const SHARK := {"kind": "rest", "species": "tasselled_wobbegong", "label": "Tasselled wobbegong", "doing": "lying under the sweepers, still as sand", "second": "it lifts its head to look at you", "size": 1.2, "flow_deg": 60, "seed": 76, "away": [-1.6, 0.6, 0.2],
	"params": {"fid_m": 0.9, "still_k": 0.3, "hide_hl": 1.6, "rise_hl": 3.0, "wait_lo": 10, "wait_hi": 14, "notice_m": 6, "trust_s": 14}, "at": [[13.4, -8.9, 0.0]]}

func _initialize() -> void: call_deferred("go")
func go() -> void:
	var rec := Level.load_record("res://sandboxes/coral_trees/profile.json"); for k in ["colonies", "visitors", "items", "schools"]: rec[k] = []
	rec.erase("skins"); var r := Node3D.new(); root.add_child(r); var out := Level.build(r, rec, 0.0); for i in 3: await physics_frame
	var sp := r.get_world_3d().direct_space_state; var s := SphereShape3D.new(); var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.collision_mask = 1
	var free := func(p: Vector3, m: float) -> bool: s.radius = m; q.transform.origin = p; return sp.intersect_shape(q, 1).is_empty()
	var list := []; var rng := RandomNumberGenerator.new()
	for g in GROUPS:
		rng.seed = int(g.rec.seed); var at := []; var had := []; var c: Dictionary = g.rec.duplicate(true); var aw: Array = c.get("away", [0, 0, 0]); var tries := 0
		while at.size() < int(g.n) and tries < 40000:
			tries += 1; var b: Array = g["in"][tries % g["in"].size()]; var o := Vector3(rng.randfn(0, 0.45), rng.randfn(0, 0.45) * float(g.flat), rng.randfn(0, 0.45)).limit_length(1.0) * float(b[3]); var p := Vector3(b[0], b[2], -float(b[1])) + o
			if had.any(func(h): return h.distance_to(p) < float(g.apart)) or not free.call(p, float(g.free)): continue
			if aw != [0, 0, 0] and not free.call(p + Vector3(aw[0], aw[2], -float(aw[1])), 0.2): continue
			had.append(p); at.append([snappedf(p.x, 0.01), snappedf(-p.z, 0.01), snappedf(p.y, 0.01)])
		c.at = at; list.append(c); print("%-22s %d of %d after %d tries" % [c.species, at.size(), int(g.n), tries])
	var k := SHARK.duplicate(true); var a: Array = k.at[0]; a[2] = snappedf(out.height.call(float(a[0]), -float(a[1])) + 0.02, 0.01); print("wobbegong at ", a, " free over it: ", free.call(Vector3(a[0], a[2] + 0.45, -float(a[1])), 0.3)); list.append(k)
	var text := FileAccess.get_file_as_string(PATH); var at_ := text.find(' "more": '); var f := FileAccess.open(PATH, FileAccess.WRITE)          # "more" stays the record's last key
	f.store_string(text.substr(0, at_) + ' "more": {"colonies": [\n  ' + ",\n  ".join(list.map(func(c): return JSON.stringify(c, "", false))) + "]}}\n"); quit()

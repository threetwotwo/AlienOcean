## Home place 0.1.0 (ecosystem thread, 27 Dec 2026): finds, on the wood or rock of a kit level as it stands, the seats of a fish that sits and the patch of a father's eggs. For blockout/blockout_dwell.gd (minds "perch", "nest").
## The file holds {"kind": "perch" | "nest", "at": [x, y, z over the sea] near the place, "r": m, "way": [[x, y, z], ...] from where she sees it (level metres, east, north, up)}; this adds
##   perch   "seats": up to `n` (4) level knobs she sees, apart from each other, and one she does not, each {p, up, out, hide} (engine metres)
##   nest    "nest": {p, up, out}: the most even patch of 15 cm that faces up and that she sees
## Run again when the wood has grown another way:  godot --headless --path . --script res://tools/blockout/home_place.gd -- res://sandboxes/coral_trees/profile.json FILE.json
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const GRID := 0.035                        # m between places tried
const FOOT := 0.05                         # m: half of what a sitting fish covers; this far round it the wood is asked again
const LEVEL := 0.90                        # how level a seat is at least (1 = flat): a lean of 25 degrees
const APART := 0.28                        # m between two seats
const HEAD := 0.30                         # m free over it
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var rec := Level.load_record(a[0]); for k in ["colonies", "visitors", "items", "schools", "dwell"]: rec[k] = []
	rec.erase("skins"); var r := Node3D.new(); root.add_child(r); var y0 := LagoonWaterField.SURFACE_Y; Level.build(r, rec, y0); for i in 3: await physics_frame
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1])); var got := find(r.get_world_3d().direct_space_state, d, y0); d.merge(got, true); FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(d) + "\n"); quit(0 if not got.is_empty() else 1)

static func _a(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
static func find(space: PhysicsDirectSpaceState3D, d: Dictionary, y0: float) -> Dictionary:
	var w := func(q: Array) -> Vector3: return Vector3(q[0], q[2] + y0, -float(q[1]))
	var c: Vector3 = w.call(d.at); var rad := float(d.r); var eyes: Array = d.way.map(w); var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; ray.hit_back_faces = true
	var hit := func(p: Vector3, q: Vector3) -> Dictionary: ray.from = p; ray.to = q; return space.intersect_ray(ray)
	var got := []; var foot := FOOT if d.kind == "perch" else 0.14; var n := int(rad / GRID)
	for i in range(-n, n + 1): for j in range(-n, n + 1):
		var from := c + Vector3(i, 0, j) * GRID; if Vector2(i, j).length() > n: continue
		var top := c.y + rad
		for layer in 4:                         # one roof over the next: a limb over a root
			var h: Dictionary = hit.call(Vector3(from.x, top, from.z), Vector3(from.x, c.y - rad, from.z)); if h.is_empty(): break
			var p: Vector3 = h.position; top = p.y - 0.08; if (h.normal as Vector3).y < 0.75: continue
			var up := Vector3.ZERO; var rough := 0.0; var ok := true; var ring := []
			for k in 8:
				var o := Vector3(cos(TAU * k / 8), 0, sin(TAU * k / 8)) * foot; var g: Dictionary = hit.call(p + o + Vector3.UP * 0.12, p + o - Vector3.UP * 0.15); if g.is_empty(): ok = false; break
				ring.append(g.position)
			if not ok: continue
			for k in 8: up += (ring[(k + 2) % 8] - p).cross(ring[k] - p)
			up = up.normalized(); if up.y < 0.0: up = -up
			var mean := Vector3.ZERO; for q in ring: mean += q / 8.0
			for q in ring: rough = maxf(rough, absf((q - mean).dot(up)))
			rough = maxf(rough, (mean - p).dot(up))      # a dent: a fish would hang over it
			if up.y < (LEVEL if d.kind == "perch" else 0.80) or rough > (0.018 if d.kind == "perch" else 0.03) or not hit.call(p + up * 0.02, p + up * (HEAD if d.kind == "perch" else 0.6)).is_empty(): continue
			var seen := eyes.filter(func(e): return hit.call(e, p + up * 0.05).is_empty()).size(); var near: Vector3 = eyes[0]; for e in eyes: if e.distance_to(p) < near.distance_to(p): near = e
			var out := near - p; out.y = 0.0; got.append({"p": p, "up": up, "out": out.normalized(), "seen": seen, "v": up.y - 12.0 * rough - 0.15 * p.distance_to(c)})
	got.sort_custom(func(x, y): return x.v > y.v); var front := got.filter(func(q): return q.seen * 2 > eyes.size()); print(d.kind, " at ", d.at, ": ", got.size(), " places, she sees ", front.size())
	if d.kind == "nest" and front.is_empty(): return {}
	if d.kind == "nest": return {"nest": {"p": _a(front[0].p), "up": _a(front[0].up), "out": _a(front[0].out)}}
	var seats := []
	for q in front: if seats.size() < int(d.get("n", 4)) and seats.all(func(s): return s.p.distance_to(q.p) > APART): seats.append(q)
	var mid := Vector3.ZERO; for s in seats: mid += s.p / seats.size()
	var back := got.filter(func(q): return q.seen == 0 and seats.all(func(s): return s.p.distance_to(q.p) > 0.15)); back.sort_custom(func(x, y): return x.p.distance_to(mid) < y.p.distance_to(mid)); print("  seats ", seats.size(), ", hidden ", back.size())
	if seats.size() < 2: return {}
	var out := seats.map(func(s): return {"p": _a(s.p), "up": _a(s.up), "out": _a(s.out), "hide": false}); if not back.is_empty(): out.append({"p": _a(back[0].p), "up": _a(back[0].up), "out": _a(back[0].out), "hide": true})
	return {"seats": out}

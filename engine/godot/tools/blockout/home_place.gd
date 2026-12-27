## Home place 0.2.0 (ecosystem thread, 27 Dec 2026; asks the skin one sees since 0.2.0, blockout/drawn_skin.gd): finds, on the wood or rock of a kit level as it stands, the seats of a fish that sits and the patch of a father's eggs. For blockout/blockout_dwell.gd (minds "perch", "nest").
## The file holds {"kind": "perch" | "nest" | "hollow", "at": [x, y, z over the sea] near the place, "r": m, "way": [[x, y, z], ...] from where she sees it (level metres, east, north, up)}; this adds
##   perch   "seats": up to `n` (4) level knobs she sees, apart from each other, and one she does not, each {p, up, out, hide} (engine metres)
##   nest    "nest": {p, up, out}: the most even patch of 15 cm that faces up and that she sees, and its "relief"
##   hollow  "table", "door", "deep": {p, up}: three places on the floor of a hole that goes in level, for two small walkers (blockout_duo.gd). Its file: {"kind": "hollow", "at": the middle of its mouth, "out": the way it opens, "table_m", "door_m", "deep_m": how far in}
##   clutch  "p", "up", "relief": a wall for a clownfish pair's eggs (blockout_family.gd "eggs_on"). Its file: {"kind": "clutch", "at": a point before the wall, "out": the way the wall faces}
## "apart" (m between two seats) and "level" (how level a seat is at least) may stand in the file too.
## Run again when the wood has grown another way:  godot --headless --path . --script res://tools/blockout/home_place.gd -- PROFILE.json FILE.json [FILE.json ...]
extends SceneTree
const Drawn := preload("res://blockout/drawn_skin.gd")
const GRID := 0.035                        # m between places tried
const FOOT := 0.05                         # m: half of what a sitting fish covers; this far round it the wood is asked again
const LEVEL := 0.90                        # how level a seat is at least (1 = flat): a lean of 25 degrees
const APART := 0.28                        # m between two seats
const HEAD := 0.30                         # m free over it
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var kp := KitPlay.new(); kp.g = KitPlay.make_game(a[0]); root.add_child(kp); var bad := 0
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	for file in a.slice(1):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)); var c := Vector3(d.at[0], d.at[2] + LagoonWaterField.SURFACE_Y, -float(d.at[1])); var skin := Drawn.new(root, c, 6.0)
		var got := find(skin, d, LagoonWaterField.SURFACE_Y); bad += int(got.is_empty()); d.merge(got, true); FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(d) + "\n")
	quit(bad)

## Whether an eye sees all of a small fish that sits there, side on: its middle, its nose, its tail (27 Dec: a middle alone passed behind a rim that hid the rest).
static func _whole(hit: Callable, e: Vector3, p: Vector3, up: Vector3) -> bool:
	var side := (p - e).cross(up).normalized() * 0.06
	for q in [p + up * 0.05, p + up * 0.02, p + up * 0.04 + side, p + up * 0.04 - side]:
		if not hit.call(e, q).is_empty(): return false
	return true

static func _a(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
static func find(skin: Drawn, d: Dictionary, y0: float) -> Dictionary:
	var w := func(q: Array) -> Vector3: return Vector3(q[0], q[2] + y0, -float(q[1]))
	var c: Vector3 = w.call(d.at); if d.kind == "hollow": return _hollow(skin, d, c)
	if d.kind == "clutch": return _clutch(skin, c, Vector3(d.out[0], 0, -float(d.out[1])).normalized())
	var rad := float(d.r); var eyes: Array = d.way.map(w);
	var hit := skin.hit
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
			if up.y < (float(d.get("level", LEVEL)) if d.kind == "perch" else 0.80) or rough > (0.018 if d.kind == "perch" else 0.03) or not hit.call(p + up * 0.02, p + up * (HEAD if d.kind == "perch" else 0.6)).is_empty(): continue
			var seen := eyes.filter(func(e): return _whole(hit, e, p, up)).size(); var near: Vector3 = eyes[0]; for e in eyes: if e.distance_to(p) < near.distance_to(p): near = e
			var out := near - p; out.y = 0.0; got.append({"p": p, "up": up, "out": out.normalized(), "seen": seen, "v": up.y - 12.0 * rough - 0.15 * p.distance_to(c)})
	got.sort_custom(func(x, y): return x.v > y.v); var front := got.filter(func(q): return q.seen * 4 >= eyes.size() * 3); print(d.kind, " at ", d.at, ": ", got.size(), " places, she sees ", front.size())
	if d.kind == "nest" and front.is_empty(): return {}
	if d.kind == "nest": return {"nest": {"p": _a(front[0].p), "up": _a(front[0].up), "out": _a(front[0].out)}, "relief": skin.relief(front[0].p, front[0].up, front[0].out, Vector2(0.2, 0.2))}
	var seats := []
	for q in front: if seats.size() < int(d.get("n", 4)) and seats.all(func(s): return s.p.distance_to(q.p) > float(d.get("apart", APART))): seats.append(q)
	var mid := Vector3.ZERO; for s in seats: mid += s.p / seats.size()
	var back := got.filter(func(q): return q.seen == 0 and seats.all(func(s): return s.p.distance_to(q.p) > 0.15)); back.sort_custom(func(x, y): return x.p.distance_to(mid) < y.p.distance_to(mid)); print("  seats ", seats.size(), ", hidden ", back.size())
	if seats.size() < 2: return {}
	var out := seats.map(func(s): return {"p": _a(s.p), "up": _a(s.up), "out": _a(s.out), "hide": false}); if not back.is_empty(): out.append({"p": _a(back[0].p), "up": _a(back[0].up), "out": _a(back[0].out), "hide": true})
	return {"seats": out}

## Whether a walker gets from the table to the dark end: a floor under the wood itself is no floor.
static func _open(skin: Drawn, t: Array, b: Vector3, side: Vector3) -> bool:
	var a := Vector3(t[0], t[1], t[2])
	for q in [Vector3.UP * 0.05, Vector3.UP * 0.02 + side * 0.03, Vector3.UP * 0.02 - side * 0.03]:
		if not skin.hit(a + q, b + q).is_empty(): return false
	return true

## The floor along the middle of the hole, by a foot of 5 cm so that no crease tips a walker over.
static func _hollow(skin: Drawn, d: Dictionary, c: Vector3) -> Dictionary:
	var o := Vector3(d.out[0], 0, -float(d.out[1])).normalized(); var side := o.cross(Vector3.UP); var got := {}
	for k in ["door", "table", "deep"]:
		var foot := 0.03 if k == "deep" else 0.05; var m := float(d[k + "_m"]); var at := []; var up := Vector3.ZERO
		while true:                             # the dark end stands on the floor before the wall, never on it (27 Dec: two shrimps hung on a root): so far in as the floor goes
			var p := c - o * m; at = []
			for q in [Vector3.ZERO, o * foot, side * foot, -o * foot, -side * foot]:
				var h := skin.hit(p + q + Vector3.UP * 0.02, p + q - Vector3.UP * 0.4)
				if h.is_empty(): break
				at.append(h.position)
			if at.size() == 5: up = (at[2] - at[4]).cross(at[1] - at[3]).normalized(); if up.y < 0.0: up = -up
			if at.size() == 5 and up.y > 0.85 and (k != "deep" or _open(skin, got.table.p, at[0], side)): break
			if k != "deep" or m < float(d.table_m) + 0.12: print("hollow: no floor for its ", k); return {}
			m -= 0.02
		var roof := skin.hit(at[0] + Vector3.UP * 0.01, at[0] + Vector3.UP * 0.6); print("hollow, ", k, ": slant ", snappedf(rad_to_deg(up.angle_to(Vector3.UP)), 1), " degrees, ", snappedf(m, 0.01), " m in, roof ", snappedf(at[0].distance_to(roof.position), 0.01) if roof else "none"); got[k] = {"p": _a(at[0]), "up": _a(up)}
	var a := Vector3(got.deep.p[0], got.deep.p[1], got.deep.p[2]); var b := Vector3(got.door.p[0], got.door.p[1], got.door.p[2]); var n := Vector3(got.table.up[0], got.table.up[1], got.table.up[2])
	got["relief"] = skin.relief((a + b) * 0.5, n, b - a, Vector2(a.distance_to(b) * 0.5 + 0.10, 0.11), 0.01, 0.07); return got

## A patch of eggs on a wall behind an anemone: straight into the wall from `at`, against the way it faces (`out`).
static func _clutch(skin: Drawn, c: Vector3, o: Vector3) -> Dictionary:
	var side := o.cross(Vector3.UP); var at := []
	for q in [Vector3.ZERO, side * 0.05, Vector3.UP * 0.05, -side * 0.05, Vector3.DOWN * 0.05]:
		var h := skin.hit(c + q + o * 0.05, c + q - o * 0.8)
		if h.is_empty(): print("clutch: no wall"); return {}
		at.append(h.position)
	var up: Vector3 = (at[1] - at[3]).cross(at[2] - at[4]).normalized(); if up.dot(o) < 0.0: up = -up
	print("clutch: wall ", snappedf(c.distance_to(at[0]), 0.01), " m off, leans ", snappedf(rad_to_deg(asin(up.y)), 1), " degrees up"); return {"p": _a(at[0]), "up": _a(up), "relief": skin.relief(at[0], up, side, Vector2(0.1, 0.09), 0.01, 0.07)}

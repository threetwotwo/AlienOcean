## M12 World streaming, core (engine-agnostic logic: no Node, no scene, no loading).
## Decides which world cells must be live, in what order, and which to drop.
## Inputs: viewer positions (player, subs) with speeds. Output: a plan of loads/unloads.
## The Godot adapter (adapters/godot/stream_loader.gd) does the actual loading.
## Version 0.6.0 (module 0.2.0, open world streaming thread 4 Dec 2026). Units: metres. Cells are square in x/z; y (depth) is ignored.
## 0.2.0: (1) replans only when a viewer (or its look-ahead point) has moved replan_m since the last plan: the 0.1.0 plan ran
## every frame and a 4 km run showed 22-30 ms frames inside it (tests/test_stream_world.gd, 4 Dec); (2) a live cell that leaves
## the live ring but is still inside the far ring is DEMOTED (plan.demote): it becomes far in the plan at once, and the adapter
## keeps its live node until the far node is drawn, so the ground never has a gap; (3) bounds: cells outside the world's
## extent are never asked for (bounds = Rect2 in x z, empty = endless); (4) a cell is never in both sets (0.1.0 put a
## cell live for the look-ahead point into the far set as well when the current point had it far); (5) the live ring's
## look-ahead is capped at live_lookahead_max_m, so live cells never reach the far tier's morph band (seams, terrain_cells.gd).
class_name CellStreamer
extends RefCounted

var cell_size: float = 64.0        # metres per cell side
var live_radius: float = 96.0      # cells touching this radius are kept fully live
var far_radius: float = 256.0      # cells inside this radius get their low-detail stand-in
var lookahead_s: float = 4.0       # how far ahead (seconds of travel) to prefetch
var hysteresis: float = 16.0       # metres past a radius before a cell is dropped (no flicker)
var live_lookahead_max_m: float = 64.0   # the live ring's look-ahead point goes at most this far (the far ring's is not capped):
										# a live cell may then sit at most live_radius + this + hysteresis from the viewer, which the
										# terrain's far morph band must start beyond (TerrainCells.setup checks it)
var replan_m: float = 2.0          # a viewer must move this far (or its look-ahead point) before the plan is redone
var bounds := Rect2()              # the world's extent in x z; cells wholly outside are never wanted (empty = endless)
var plans := 0                     # how many times the plan was really redone (the rest returned an empty plan)
var _last_pts: Array = []          # the viewers' points (now + look-ahead) at the last plan

var live := {}   # key "x,z" -> true
var far := {}

static func key(cx: int, cz: int) -> String:
	return "%d,%d" % [cx, cz]

func _cells_in(px: float, pz: float, radius: float) -> Array:
	var out := []
	var c0x := floori((px - radius) / cell_size)
	var c1x := floori((px + radius) / cell_size)
	var c0z := floori((pz - radius) / cell_size)
	var c1z := floori((pz + radius) / cell_size)
	for cx in range(c0x, c1x + 1):
		for cz in range(c0z, c1z + 1):
			if bounds.has_area() and not bounds.intersects(Rect2(cx * cell_size, cz * cell_size, cell_size, cell_size)):
				continue
			var d := _dist_to_cell(px, pz, cx, cz)
			if d <= radius:
				out.append([cx, cz, d])
	return out

func _dist_to_cell(px: float, pz: float, cx: int, cz: int) -> float:
	var x0 := cx * cell_size
	var z0 := cz * cell_size
	var dx := maxf(maxf(x0 - px, 0.0), px - (x0 + cell_size))
	var dz := maxf(maxf(z0 - pz, 0.0), pz - (z0 + cell_size))
	return sqrt(dx * dx + dz * dz)

## viewers: Array of Dictionaries {x, z, vx, vz}. Returns {load_live, load_far, unload_live, unload_far, demote},
## each an Array of keys; load lists are sorted nearest first (by distance to any viewer's predicted point).
## demote: live cells that became far (they are in far now, not in live; the adapter swaps the drawing without a gap).
func update(viewers: Array) -> Dictionary:
	var plan := {"load_live": [], "load_far": [], "unload_live": [], "unload_far": [], "demote": []}
	var pts := []        # per viewer: now, the far ring's look-ahead point, the live ring's (capped) look-ahead point
	for v in viewers:
		var ahead := Vector2(v.vx, v.vz) * lookahead_s
		pts.append(Vector2(v.x, v.z)); pts.append(Vector2(v.x, v.z) + ahead); pts.append(Vector2(v.x, v.z) + ahead.limit_length(live_lookahead_max_m))
	if pts.size() == _last_pts.size():
		var moved := false
		for i in pts.size():
			if pts[i].distance_squared_to(_last_pts[i]) >= replan_m * replan_m: moved = true; break
		if not moved: return plan
	_last_pts = pts
	plans += 1
	var want_live := {}
	var want_far := {}
	for pi in pts.size():
		var p: Vector2 = pts[pi]
		if pi % 3 != 1:
			for c in _cells_in(p.x, p.y, live_radius):
				var k := key(c[0], c[1])
				want_live[k] = minf(want_live.get(k, INF), c[2])
		if pi % 3 == 2 or far_radius <= 0.0: continue    # far_radius <= 0: no far ring (one tier per streamer)
		for c in _cells_in(p.x, p.y, far_radius):
			var k := key(c[0], c[1])
			want_far[k] = minf(want_far.get(k, INF), c[2])
	for k in want_live: want_far.erase(k)   # 0.1.0 filtered per point, so a cell live for the look-ahead point could be far too
	for k in want_live:
		if not live.has(k):
			plan.load_live.append(k)
	for k in want_far:
		if not far.has(k) and not live.has(k):
			plan.load_far.append(k)
	# drop only past the radius + hysteresis; a live cell still inside the far ring is demoted, not dropped
	for k in live.keys():
		if not want_live.has(k) and _min_dist(k, viewers) > live_radius + hysteresis:
			if _min_dist(k, viewers) <= far_radius + hysteresis: plan.demote.append(k)
			else: plan.unload_live.append(k)
	for k in far.keys():
		if not want_far.has(k) and not want_live.has(k) and _min_dist(k, viewers) > far_radius + hysteresis:
			plan.unload_far.append(k)
	plan.load_live.sort_custom(func(a, b): return want_live[a] < want_live[b])
	plan.load_far.sort_custom(func(a, b): return want_far[a] < want_far[b])
	for k in plan.load_live: live[k] = true; far.erase(k)
	for k in plan.load_far: far[k] = true
	for k in plan.unload_live: live.erase(k)
	for k in plan.unload_far: far.erase(k)
	for k in plan.demote: live.erase(k); far[k] = true
	return plan

## Cell key -> [cx, cz]
static func coords(k: String) -> Vector2i:
	var parts := k.split(",")
	return Vector2i(int(parts[0]), int(parts[1]))

func _min_dist(k: String, viewers: Array) -> float:
	var parts := k.split(",")
	var best := INF
	for v in viewers:
		best = minf(best, _dist_to_cell(v.x, v.z, int(parts[0]), int(parts[1])))
	return best

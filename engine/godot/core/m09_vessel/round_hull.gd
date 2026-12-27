## M09 Vehicles: the short way for a swimmer round a ship's hull to the place under its door, core 0.1.0 (thread "Design and build the ships", 27 Dec 2026).
## The hull is known (small_sub.json hull_balls) and never changes, so the free water round it is laid out once in cells, in the ship's own frame, and asked again and again while she swims:
## the ship may drift or turn meanwhile. It replaces three fixed legs (out to the side, down, in), which were made for the first sub and sent her out and back twice beside a broader hull.
extends RefCounted

const CELL := 0.3             # m
const ROUND := 1.2            # m of water laid out round the hull
const ROOM := 0.44            # m from her middle to the hull in a free cell
const SIGHT := 0.36           # m the straight line to a point ahead must keep from the hull

static var _made := {}        # name of the ship -> its water; a ship of the same kind shares it
var goal := Vector3.ZERO
var _net := AStar3D.new()
var _balls := []
var _goal_id := 0

## rec: the ship's record, goal: where she wants to be (ship's frame). Nothing lower than the goal is used: there lies the sand.
static func of(rec: Dictionary, to: Vector3):
	var key := "%s %d %s" % [rec.get("name", ""), (rec.hull_balls as Array).size(), to]
	if not _made.has(key): _made[key] = new(rec.hull_balls, to)
	return _made[key]

func _init(hull_balls: Array, to: Vector3) -> void:
	goal = to; var lo := Vector3.ONE * INF; var hi := Vector3.ONE * -INF
	for q in hull_balls: var b := [Vector3(q[0], q[1], q[2]), float(q[3])]; _balls.append(b); lo = lo.min(b[0] - Vector3.ONE * b[1]); hi = hi.max(b[0] + Vector3.ONE * b[1])
	lo -= Vector3.ONE * ROUND; hi += Vector3.ONE * ROUND; lo.y = minf(goal.y, lo.y + ROUND)
	var n := Vector3i(((hi - lo) / CELL).ceil()) + Vector3i.ONE; var shut := {}; var at := func(c: Vector3i) -> int: return (c.y * n.z + c.z) * n.x + c.x
	for b in _balls:      # each ball shuts the cells near it
		var r: float = b[1] + ROOM; var a := Vector3i(((b[0] - lo - Vector3.ONE * r) / CELL).ceil()); var z := Vector3i(((b[0] - lo + Vector3.ONE * r) / CELL).floor())
		for y in range(maxi(a.y, 0), mini(z.y, n.y - 1) + 1): for k in range(maxi(a.z, 0), mini(z.z, n.z - 1) + 1): for x in range(maxi(a.x, 0), mini(z.x, n.x - 1) + 1):
			if (lo + Vector3(x, y, k) * CELL).distance_squared_to(b[0]) < r * r: shut[at.call(Vector3i(x, y, k))] = true
	_net.reserve_space(n.x * n.y * n.z + 1); var near := []
	for dy in [-1, 0]: for dz in [-1, 0, 1]: for dx in [-1, 0, 1]: if dy < 0 or dz < 0 or (dz == 0 and dx < 0): near.append(Vector3i(dx, dy, dz))
	for y in n.y: for k in n.z: for x in n.x:
		var c := Vector3i(x, y, k); var i: int = at.call(c)
		if shut.has(i): continue
		_net.add_point(i, lo + Vector3(c) * CELL)
		for d in near:
			var q: Vector3i = c + d
			if q.x >= 0 and q.y >= 0 and q.z >= 0 and q.x < n.x and q.z < n.z and _net.has_point(at.call(q)): _net.connect_points(i, at.call(q))
	_goal_id = n.x * n.y * n.z; var ends := []      # the goal itself joins the free cells it can see
	for i in _net.get_point_ids(): if _net.get_point_position(i).distance_to(goal) < 1.2 and clear(_net.get_point_position(i), goal): ends.append(i)
	_net.add_point(_goal_id, goal); for i in ends: _net.connect_points(_goal_id, i)

## the straight line from a to b keeps this far from the hull
func clear(a: Vector3, b: Vector3, room := SIGHT) -> bool:
	for q in _balls: if Geometry3D.get_closest_point_to_segment(q[0], a, b).distance_to(q[0]) < q[1] + room: return false
	return true

## the short way from here (ship's frame), its last point is the goal
func way(from: Vector3) -> PackedVector3Array:
	var w := _net.get_point_path(_net.get_closest_point(from), _goal_id); return w if not w.is_empty() else PackedVector3Array([goal])

## where to swim now on a way already chosen: its furthest point she can go straight to; Vector3.INF = none is in sight any more, a new way is needed
func ahead(from: Vector3, w: PackedVector3Array) -> Vector3:
	for i in range(w.size() - 1, -1, -1): if clear(from, w[i]): return w[i]
	return Vector3.INF

## how long the short way is, m
func length(from: Vector3) -> float:
	var w := way(from); var sum := from.distance_to(w[0])
	for i in range(1, w.size()): sum += w[i - 1].distance_to(w[i])
	return sum

## WorldQuery, Godot adapter 0.1.0: the one place gameplay asks Jolt about the world (contract in core/README.md).
## Used by the player body (M02), the camera spring arm (M03) and the body rig's no-clip limbs (M04), which each
## built their own rays and sphere tests before.
##   ray_down(x, z, top, depth) -> intersect_ray result ({} = nothing)
##   floor_height(x, z) -> float (-INF = no floor), from `top` (set by the owner, e.g. above the actor) down 80 m
##   floor_normal(x, z) -> Vector3
##   nearest_surface(p, r, filter = null) -> {dist, normal, point} or {}; filter(point, normal) -> bool may reject it
##   point_solid(p) -> bool   ray(from, to) -> {position, normal} or {}
extends RefCounted

var world: World3D
var mask := 1
var exclude: Array[RID] = []
var top := 0.0              # where floor rays start; the owner keeps it above the actor each tick
var depth := 80.0

func _init(w: World3D = null, collision_mask := 1) -> void:
	world = w
	mask = collision_mask

# The questions are kept and asked again with new numbers (24 Dec 2026): her body asks about 140 a step, and making the question, above all its sphere,
# cost more than the answer (a sphere that meets nothing: 2.4 us, now 0.6).
var _down: PhysicsRayQueryParameters3D
var _ray: PhysicsRayQueryParameters3D
var _ball: PhysicsShapeQueryParameters3D
var _point: PhysicsPointQueryParameters3D
var _balls := {}            # radius -> its sphere
var _mask := -1; var _left_out := -1      # what the kept questions were last told

func _told() -> void:
	if _down == null:
		_down = PhysicsRayQueryParameters3D.new(); _ray = PhysicsRayQueryParameters3D.new(); _ball = PhysicsShapeQueryParameters3D.new(); _point = PhysicsPointQueryParameters3D.new()
		_ray.hit_back_faces = false     # a ray starting inside trimesh or heightmap rock must not hit the far side and push the wrong way
	for q in [_down, _ray, _ball, _point]: q.collision_mask = mask; q.exclude = exclude
	_mask = mask; _left_out = exclude.size()

func ray_down(x: float, z: float, from_y: float, dist := 80.0) -> Dictionary:
	if _mask != mask or _left_out != exclude.size(): _told()
	_down.from = Vector3(x, from_y, z); _down.to = Vector3(x, from_y - dist, z)
	return world.direct_space_state.intersect_ray(_down)

func floor_height(x: float, z: float) -> float:
	var h := ray_down(x, z, top, depth)
	return h.position.y if not h.is_empty() else -INF

func floor_normal(x: float, z: float) -> Vector3:
	var h := ray_down(x, z, top, depth)
	return h.normal if not h.is_empty() else Vector3.UP

func nearest_surface(p: Vector3, r: float, filter = null) -> Dictionary:
	if _mask != mask or _left_out != exclude.size(): _told()
	var sp: SphereShape3D = _balls.get(r)
	if sp == null:
		if _balls.size() > 64: _balls.clear()
		sp = SphereShape3D.new(); sp.radius = r; _balls[r] = sp
	_ball.shape = sp; _ball.transform = Transform3D(Basis(), p)
	var info := world.direct_space_state.get_rest_info(_ball)
	if info.is_empty(): return {}
	var pt: Vector3 = info.point
	var n: Vector3 = info.normal
	if filter == null or filter.call(pt, n):
		return {"dist": p.distance_to(pt), "normal": n, "point": pt}
	# The single rest contact was rejected (e.g. the floor under a foot that is also touching a wall): look through
	# every contact and keep the nearest the filter accepts. Normals point out of the geometry.
	_ball.shape = sp; _ball.transform = Transform3D(Basis(), p)      # (the filter may have asked something itself)
	var pairs := world.direct_space_state.collide_shape(_ball, 16)
	var inside := point_solid(p)
	var best := {}
	for i in range(1, pairs.size(), 2):
		var b: Vector3 = pairs[i]
		var d := p.distance_to(b)
		if d < 1e-5: continue
		var nn: Vector3 = (b - p) / d if inside else (p - b) / d
		if filter.call(b, nn) and (best.is_empty() or d < best.dist):
			best = {"dist": d, "normal": nn, "point": b}
	return best

## point_solid(p) -> bool: p is inside world geometry (lets a caller tell "touching" from "buried").
func point_solid(p: Vector3) -> bool:
	if _mask != mask or _left_out != exclude.size(): _told()
	_point.position = p
	return world.direct_space_state.intersect_point(_point, 1).size() > 0

## ray(from, to) -> {position, normal} or {}
func ray(from: Vector3, to: Vector3) -> Dictionary:
	if _mask != mask or _left_out != exclude.size(): _told()
	_ray.from = from; _ray.to = to
	return world.direct_space_state.intersect_ray(_ray)

## The dictionary of Callables the ported cores take as env.
func as_env() -> Dictionary:
	return {"floor_height": floor_height, "floor_normal": floor_normal, "nearest_surface": nearest_surface, "point_solid": point_solid, "ray": ray}

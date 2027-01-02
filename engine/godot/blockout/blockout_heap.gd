## Blockout heap 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/heap.gd in plain shapes: three big sharks, each its own size,
## shade and fin, that bend along the way they came. A GameRoot plug, and three things she can film. In the dark they, and she, stir up light.
## Record "heap": {seed, species, label, flow, params, sharks: [{name, length, shade, torn, who, temper}], beds: [[x, y, z, facing deg], ...], rooms: [[x, y, z, radius]],
##   by day (heap.gd): shade: [[x, y, z, facing deg], ...] the beds without sun, loop: [[x, y, z], ...] a ring of free water over the bed, curl: [deg, ...] how each lies bent, body: its real form (blockout_shark.gd)
##   holes: [[x, y, z], ...], way: [[x, y, z], ...] on the floor}. The floor of a cave is rock, not ground, so it is felt from above (floor_at) and remembered.
extends Node3D

const Heap := preload("res://core/m35_lives/heap.gd")
const SharkSkin := preload("res://blockout/blockout_shark_skin.gd")
const Silt := preload("res://core/m35_lives/scent.gd")
const DARK := 60.0                       # lux on the sea: above this no eye would see the stirred light (as blockout_shift.gd)
var heap = Heap.new()
var body := ""                           # its real form; empty = plain grey
var species := "nurse_shark"; var label := "Nurse shark"
var stir = preload("res://blockout/blockout_stir.gd").new()
var silt = Silt.new()
var skins: Array = []; var _fog: MultiMesh; var _ground := Callable(); var _cells := {}; var _wave: Array = []; var _eye := Vector3.ZERO; var _sun_t := 0.0; var _was := {}
const CELL := 0.5

func setup(rec: Dictionary, surface_y: float, ground: Callable) -> void:
	var w := func(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + surface_y, -float(p[1]))
	species = rec.get("species", species); body = rec.get("body", ""); label = rec.get("label", label); _ground = ground
	var lie := func(q: Array) -> Array: var a := deg_to_rad(float(q[3])); return [w.call(q), Vector3(sin(a), 0, -cos(a))]      # where its nose lies, and the compass way it points
	heap.setup({"way": PackedVector3Array(rec.way.map(w)), "holes": rec.holes.map(w), "flow": rec.get("flow", 1), "floor": floor_at, "rooms": rec.rooms.map(func(q): return [w.call(q), float(q[3])]),
		"beds": rec.beds.map(lie)}.merged({"shade": rec.shade.map(lie), "loop": rec.loop.map(w), "curl": rec.get("curl", [0, 0, 0])} if rec.has("shade") else {}), rec.sharks, int(rec.get("seed", 1)), rec.get("params", {}))
	silt.life = 9.0; silt.k = 0.02; silt.s0 = 0.28; silt.current = Vector3(-0.05, 0.02, 0.02)
	for q in rec.sharks: _wave.append(0.0); skins.append(q)

## The rock or sand under (x, z), seen from just over the crack's own floor there: asked once for each half metre, then remembered.
func floor_at(x: float, z: float) -> float:
	var u := x / CELL; var v := z / CELL; var i := floori(u); var j := floori(v); u -= i; v -= j
	return lerpf(lerpf(_cell(i, j), _cell(i + 1, j), u), lerpf(_cell(i, j + 1), _cell(i + 1, j + 1), u), v)
func _cell(i: int, j: int) -> float:
	var k := Vector2i(i, j)
	if _cells.has(k): return _cells[k]
	var p := Vector3(i * CELL, 0, j * CELL); var g: float = _ground.call(p.x, p.z); var near: float = heap.point(heap.along(Vector3(p.x, heap.sharks[0].bed.y if heap.sharks.size() > 0 else g, p.z))).y
	if not is_inside_tree(): return near
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, near + 1.5, p.z), Vector3(p.x, near - 2.5, p.z), 1))
	_cells[k] = clampf(hit.position.y, near - 1.5, near + 1.4) if hit else maxf(near, g if not is_nan(g) else near)
	return _cells[k]

## Does the sun fall there? A line toward it through the water, against the level's own rock (0 or 1, x how much of the day's light is sun).
var _to_sun := Vector3.ZERO
func lit_at(q: Vector3) -> float:
	if _to_sun == Vector3.ZERO or not is_inside_tree(): return 0.0
	return 0.0 if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + _to_sun * 40.0, 1)) else 1.0

## Once, when the rock can be felt: the beds are laid on it, and how much room there is on each side of the way: a shark keeps to its right, but not into the wall.
func rock_at(q: Vector3, dir: Vector3) -> Vector4:      # the way its face looks, and how far
	if not is_inside_tree(): return Vector4(0, 0, 0, 1e3)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + dir * heap.FEELS, 1))
	return Vector4(hit.normal.x, hit.normal.y, hit.normal.z, q.distance_to(hit.position)) if hit else Vector4(0, 0, 0, 1e3)
var _ball: PhysicsShapeQueryParameters3D
func pressed(q: Vector3) -> Vector4:
	if not is_inside_tree(): return Vector4.ZERO
	if _ball == null: _ball = PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = heap.NEAR; _ball.shape = b; _ball.collision_mask = 1
	_ball.transform.origin = q + Vector3.UP * 0.2; var hit := get_world_3d().direct_space_state.get_rest_info(_ball)
	if hit.is_empty(): return Vector4.ZERO
	var out: Vector3 = _ball.transform.origin - hit.point; var d := out.length(); if hit.normal.y > 0.6: return Vector4.ZERO      # what it lies on is no wall (it once threw a rising shark's head up like a snake's)
	return Vector4(out.x / d, out.y / d, out.z / d, heap.NEAR - d) if d > 0.01 and d < heap.NEAR else Vector4.ZERO
func feel_walls() -> void:
	if heap.loop.size() > 2: heap.feel = rock_at; heap.press = pressed
	var sp := get_world_3d().direct_space_state; var n := int(heap.at_s[-1]) + 1
	for set_ in heap.beds: for i in set_.size(): set_[i][0].y = floor_at(set_[i][0].x, set_[i][0].z) + heap.sharks[i].body.half
	for i in heap.sharks.size():
		var s = heap.sharks[i]; var y: float = heap.beds[s.set_][i][0].y; s.bed.y = y
		if heap.in_bed(s): s.body.pos.y = y; for k in s.body.trail.size(): s.body.trail[k].y = y
	for sd in [1, -1]:
		var free: Array = []
		for i in n:
			var c: Vector3 = heap.point(i); var f: Vector3 = heap.heading(i); var out: Vector3 = Vector3(-f.z, 0, f.x).normalized() * sd; var w := 3.0
			for y in [0.25, 0.7]:
				var a: Vector3 = Vector3(c.x, maxf(c.y, floor_at(c.x, c.z)) + y, c.z); var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + out * 3.0, 1))
				if hit: w = minf(w, a.distance_to(hit.position))
			free.append(w - 0.45)
		heap.width[sd] = range(n).map(func(i): return minf(free[i], minf(free[maxi(i - 1, 0)], free[mini(i + 1, n - 1)])))

func _ready() -> void:
	name = "Heap_" + species; SeaFloorMap.mark_mover(self); add_child(stir)
	for i in skins.size(): skins[i] = (load("res://blockout/blockout_shark.gd") if body != "" else preload("res://blockout/blockout_shark_skin.gd")).new().make(heap.sharks[i], skins[i], self); add_child(skins[i])
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 10; ball.rings = 6
	var sm := ShaderMaterial.new(); sm.shader = preload("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2
	_fog = MultiMesh.new(); _fog.transform_format = MultiMesh.TRANSFORM_3D; _fog.use_custom_data = true; _fog.mesh = ball; _fog.instance_count = Silt.MOST; _fog.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _fog; mi.material_override = sm; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 90, 1200)); add_child(mi)

const FAR := 40.0        # m: farther off, behind the cave's rock, they live at every fourth step (15 a second: the same story to 0.6 s in 8 minutes, tests/test_cave_noon_alone.gd, 2 Jan 2027)
var _held := 0.0
func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); _held += dt
	if a != null and _held < 3.5 * dt and not heap.sharks.is_empty() and a.pos.distance_to(heap.sharks[0].body.pos) > FAR: return
	if _held < 1.5 * dt and heap.sharks.all(func(s): return s.state == Heap.SLEEP): return      # asleep only their gills move: every second step
	dt = _held; _held = 0.0
	var sky := float(services.world_root.state.get("total", 1e4)); stir.tick(dt); if heap.width.is_empty(): feel_walls()
	_eye = a.pos if a != null else _eye
	if heap.loop.size() > 2:
		_sun_t -= dt
		if _sun_t <= 0.0: _sun_t = 0.5; var q: Dictionary = services.world_root.state.get("sun", {}); var up: Vector3 = WorldRoot.to_godot(q.dir) if q.has("dir") else Vector3.DOWN; _to_sun = WaterOptics.refract_sun(up) if up.y > 0.1 else Vector3.ZERO; heap.lit = lit_at
	heap.step(dt, sky, a.pos if a != null else Vector3(0, 1e6, 0), a.pace if a != null else 0.0)
	for s in heap.sharks:
		if s.state == Heap.POKE and s.t > 1.6 and s.t < 2.4: silt.leak(heap.holes[s.hole].p + Vector3.UP * 0.1, 0.5, 1.0)
		if _was.get(s, Heap.SLEEP) != s.state and (s.state == Heap.ROUND or s.state == Heap.FLEE and _was.get(s) in [Heap.SLEEP, Heap.WAKE]): for k in 11: var at: Vector3 = s.body.back(s.length * (0.12 + 0.07 * k)) + Vector3(sin(k * 2.4), 0, cos(k * 3.7)) * 0.22; silt.leak(Vector3(at.x, floor_at(at.x, at.z) + 0.10, at.z), 0.5, 0.3)      # it lifts off: the sand under it goes with it
		_was[s] = s.state
	if not silt.leaks.is_empty() or not silt.puffs.is_empty(): silt.every = 0.12; silt.step(dt)
	if sky < DARK:
		for s in heap.sharks:
			if not heap.in_bed(s) and s.body.pos.distance_to(_eye) < 30.0: for k in 5: stir.stir(s.body.back(s.length * 0.2 * k), s.body.vel * (1.0 + 0.18 * k), 0.24, dt)
		if a != null: stir.stir_her(a.pos, a.vel, dt)

func _process(dt: float) -> void:
	for k in skins: k.draw(dt, _eye)
	var n: int = mini(silt.puffs.size(), Silt.MOST); _fog.visible_instance_count = n
	for i in n:
		var q: Dictionary = silt.puffs[i]; var s: float = sqrt(silt.s0 * silt.s0 + 2.0 * silt.k * q.age) * 1.6; var h := fmod(absf(sin(q.born * 91.7)) * 437.5, 1.0); var spread: float = silt.s0 / (s / 1.6)
		_fog.set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3(s, s * 0.7, s)), q.p + Vector3(cos(h * 40.0), h, sin(h * 40.0)) * s * 0.5))
		_fog.set_instance_custom_data(i, Color(float(q.s) * smoothstep(0.0, 0.4, q.age) * pow(1.0 - clampf(q.age / silt.life, 0.0, 1.0), 1.5) * spread * spread, h, float(q.get_or_add("dim", 1.0 - lit_at(q.p) if _to_sun != Vector3.ZERO else 0.0)), 0))

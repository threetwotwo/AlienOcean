## Blockout heap 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/heap.gd in plain shapes: three big sharks, each its own size,
## shade and fin, that bend along the way they came. A GameRoot plug, and three things she can film. In the dark they, and she, stir up light.
## Record "heap": {seed, species, label, flow, params, sharks: [{name, length, shade, torn, who, temper}], beds: [[x, y, z, facing deg], ...], rooms: [[x, y, z, radius]],
##   holes: [[x, y, z], ...], way: [[x, y, z], ...] on the floor}. The floor of a cave is rock, not ground, so it is felt from above (floor_at) and remembered.
extends Node3D

const Heap := preload("res://core/m35_lives/heap.gd")
const Silt := preload("res://core/m35_lives/scent.gd")
const DARK := 60.0                       # lux on the sea: above this no eye would see the stirred light (as blockout_shift.gd)
const BONES := 9
var heap = Heap.new()
var species := "nurse_shark"; var label := "Nurse shark"
var stir = preload("res://blockout/blockout_stir.gd").new()
var silt = Silt.new()
var skins: Array = []; var _fog: MultiMesh; var _ground := Callable(); var _cells := {}; var _wave: Array = []; var _eye := Vector3.ZERO
const CELL := 0.5

func setup(rec: Dictionary, surface_y: float, ground: Callable) -> void:
	var w := func(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + surface_y, -float(p[1]))
	species = rec.get("species", species); label = rec.get("label", label); _ground = ground
	heap.setup({"way": PackedVector3Array(rec.way.map(w)), "holes": rec.holes.map(w), "flow": rec.get("flow", 1), "floor": floor_at, "rooms": rec.rooms.map(func(q): return [w.call(q), float(q[3])]),
		"beds": rec.beds.map(func(q): var a := deg_to_rad(float(q[3])); return [w.call(q), Vector3(sin(a), 0, -cos(a))])}, rec.sharks, int(rec.get("seed", 1)), rec.get("params", {}))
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

## Once, when the rock can be felt: the beds are laid on it, and how much room there is on each side of the way: a shark keeps to its right, but not into the wall.
func feel_walls() -> void:
	var sp := get_world_3d().direct_space_state; var n := int(heap.at_s[-1]) + 1
	for s in heap.sharks:
		s.bed.y = floor_at(s.bed.x, s.bed.z) + s.body.half
		if heap.in_bed(s): s.body.place(s.bed, s.face)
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
	for i in skins.size(): skins[i] = SharkSkin.new().make(heap.sharks[i], skins[i], self); add_child(skins[i])
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 10; ball.rings = 6
	var sm := ShaderMaterial.new(); sm.shader = preload("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2
	_fog = MultiMesh.new(); _fog.transform_format = MultiMesh.TRANSFORM_3D; _fog.use_custom_data = true; _fog.mesh = ball; _fog.instance_count = Silt.MOST; _fog.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _fog; mi.material_override = sm; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 90, 1200)); add_child(mi)

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); var sky := float(services.world_root.state.get("total", 1e4)); stir.tick(dt); if heap.width.is_empty(): feel_walls()
	_eye = a.pos if a != null else _eye
	heap.step(dt, sky, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0)
	for s in heap.sharks:
		if s.state == Heap.POKE and s.t > 1.6 and s.t < 2.4: silt.leak(heap.holes[s.hole].p + Vector3.UP * 0.1, 0.5, 1.0)
	if not silt.leaks.is_empty() or not silt.puffs.is_empty(): silt.every = 0.12; silt.step(dt)
	if sky < DARK:
		for s in heap.sharks:
			if not heap.in_bed(s) and s.body.pos.distance_to(_eye) < 30.0: for k in 5: stir.stir(s.body.back(s.length * 0.2 * k), s.body.vel * (1.0 + 0.18 * k), 0.24, dt)
		if a != null: for k in 5: stir.stir(a.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, a.vel, 0.22, dt)

func _process(dt: float) -> void:
	for k in skins: k.draw(dt, _eye)
	var n: int = mini(silt.puffs.size(), Silt.MOST); _fog.visible_instance_count = n
	for i in n:
		var q: Dictionary = silt.puffs[i]; var s: float = sqrt(silt.s0 * silt.s0 + 2.0 * silt.k * q.age) * 1.6; var h := fmod(absf(sin(q.born * 91.7)) * 437.5, 1.0); var spread: float = silt.s0 / (s / 1.6)
		_fog.set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3(s, s * 0.7, s)), q.p + Vector3(cos(h * 40.0), h, sin(h * 40.0)) * s * 0.5))
		_fog.set_instance_custom_data(i, Color(float(q.s) * smoothstep(0.0, 0.4, q.age) * pow(1.0 - clampf(q.age / silt.life, 0.0, 1.0), 1.5) * spread * spread, h, 0, 0))

## One shark: a soft body over nine bones laid along the way its nose came, a wave down to the tail, and something she can film.
class SharkSkin:
	extends Node3D
	var a; var owner_; var label := ""; var bones := Skeleton3D.new(); var _ph := 0.0; var _still := 0.0
	func make(shark, look: Dictionary, o):
		a = shark; owner_ = o; name = "Shark_" + String(a.name).replace(" ", "_"); label = "%s, %s" % [o.label, a.name]; add_to_group("observe_subjects"); top_level = true
		var L: float = a.length
		for i in BONES: bones.add_bone("b%d" % i); bones.set_bone_rest(i, Transform3D(Basis(), Vector3(0, 0, L * i / (BONES - 1.0)))); bones.reset_bone_pose(i)
		var mi := MeshInstance3D.new(); mi.mesh = _mesh(L, look.get("torn", false)); bones.add_child(mi); mi.skin = bones.create_skin_from_rest_transforms(); mi.skeleton = NodePath(".."); add_child(bones)
		var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader"); mat.set_shader_parameter("base", (Color(0.62, 0.56, 0.48) * float(look.get("shade", 1.0))).clamp()); mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8)); return self
	## head to tail along +z, as long as it is; ring: half width, half height over u
	func _mesh(L: float, torn: bool) -> ArrayMesh:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var rows := []; var n := 26
		for i in n + 1:
			var u := float(i) / n; var wide := 0.084 * pow(clampf(u / 0.16, 0.0, 1.0), 0.45) * (1.0 - smoothstep(0.28, 0.86, u) * 0.86); var high := 0.072 * pow(clampf(u / 0.2, 0.0, 1.0), 0.5) * (1.0 - smoothstep(0.3, 0.86, u) * 0.80)
			if i == 0 or i == n: wide = 0.0; high = 0.0
			var row := []
			for j in 14: var g := TAU * j / 14.0; row.append(Vector3(cos(g) * wide * L, (sin(g) * high * (1.0 if sin(g) > 0.0 else 0.62)) * L, u * L))
			rows.append(row)
		for i in n:
			for j in 14:
				var q := [rows[i][j], rows[i][(j + 1) % 14], rows[i + 1][j], rows[i + 1][(j + 1) % 14]]
				for k in [0, 2, 1, 1, 2, 3]:      # outside out (Godot: clockwise)
					_v(st, q[k], L)
		# fins: two rounded ones on the back, low and far back as in its kind, the long tail, and broad ones at the sides
		st.set_smooth_group(-1)      # both faces of a fin share their edge: smoothed together they would cancel
		_fin(st, L, [Vector2(0.44, 0.055), Vector2(0.52, 0.125), Vector2(0.57, 0.135 if not torn else 0.085), Vector2(0.575, 0.10 if not torn else 0.045), Vector2(0.60, 0.115 if not torn else 0.105), Vector2(0.60, 0.05)], 0)
		_fin(st, L, [Vector2(0.63, 0.035), Vector2(0.68, 0.085), Vector2(0.72, 0.085), Vector2(0.725, 0.03)], 0)
		_fin(st, L, [Vector2(0.74, 0.012), Vector2(0.88, 0.05), Vector2(0.99, 0.085), Vector2(1.0, 0.055), Vector2(0.93, -0.005), Vector2(0.86, -0.045), Vector2(0.78, -0.02)], 0)
		for sd in [-1, 1]: _fin(st, L, [Vector2(0.20, 0.06), Vector2(0.27, 0.145), Vector2(0.32, 0.17), Vector2(0.345, 0.15), Vector2(0.33, 0.06)], sd)
		st.generate_normals(); return st.commit()
	func _fin(st: SurfaceTool, L: float, corners: Array, sd: int) -> void:
		var m := Vector2.ZERO; var edge := []; var c := corners.size()          # the corners rounded, the root left straight
		for i in c:
			edge.append(corners[i])
			if i < c - 1: for k in [0.25, 0.5, 0.75]: edge.append((corners[i] as Vector2).cubic_interpolate(corners[i + 1], corners[maxi(i - 1, 0)], corners[mini(i + 2, c - 1)], k))
		for e in edge: m += e / edge.size()
		var at := func(e: Vector2, k: float) -> Vector3: return Vector3(k, e.y, e.x) * L if sd == 0 else Vector3(sd * e.y, -0.022 - 0.12 * maxf(0.0, e.y - 0.06) + k, e.x) * L
		for i in edge.size():
			var b: Vector2 = edge[(i + 1) % edge.size()]
			for q in [[edge[i], b, 0.006], [b, edge[i], -0.006]]: _v(st, at.call(m, q[2]), L); _v(st, at.call(q[0], 0.0), L); _v(st, at.call(q[1], 0.0), L)
			for q in [[b, edge[i], 0.006], [edge[i], b, -0.006]]: _v(st, at.call(m, q[2]), L); _v(st, at.call(q[0], 0.0), L); _v(st, at.call(q[1], 0.0), L)
	func _v(st: SurfaceTool, p: Vector3, L: float) -> void:
		var u := clampf(p.z / L, 0.0, 0.9999) * (BONES - 1); var i := int(u); st.set_bones(PackedInt32Array([i, i + 1, 0, 0])); st.set_weights(PackedFloat32Array([1.0 - (u - i), u - i, 0.0, 0.0])); st.add_vertex(p)
	func draw(dt: float, eye: Vector3) -> void:
		var b = a.body; visible = b.pos.distance_to(eye) < 60.0
		if not visible: return
		var bed: bool = owner_.heap.in_bed(a) or a.state == Heap.SETTLE; _still = lerpf(_still, 1.0 if bed else 0.0, 1.0 - exp(-1.5 * dt)); _ph += dt * (2.2 + 3.2 * b.speed) * (1.0 - _still); global_transform = Transform3D(Basis(), b.pos)
		var L: float = a.length; var end: float = (b.trail.size() - 1) * 0.05; var at: Array = []; var lifted: float = b.pos.y - owner_.heap._lie(a).y
		for i in BONES:
			var u := i / (BONES - 1.0); var q: Vector3 = b.back(u * L); var f: Vector3 = b.back(maxf(u * L - 0.12, 0.0)) - b.back(minf(u * L + 0.12, end)); f = f.normalized() if f.length() > 0.01 else b.fwd()
			q += f.cross(Vector3.UP).normalized() * (0.012 + 0.075 * u * u) * L * sin(_ph - u * 4.4) * (1.0 - _still) * clampf(b.speed / 0.4, 0.25, 1.2)
			var low: float = owner_.floor_at(q.x, q.z) + 0.045 * L * (1.0 - 0.6 * u)
			if _still > 0.01: q.y = lerpf(q.y, low + _under(q) + maxf(lifted, 0.0) * (1.0 - u), _still)      # at rest it is soft: every part of it lies on what is under it
			at.append(Vector3(q.x, maxf(q.y, low), q.z))
		for i in BONES:
			var f: Vector3 = (at[maxi(i - 1, 0)] - at[mini(i + 1, BONES - 1)]).normalized()
			if i == 0: f = (f * _still + b.fwd() * (1.001 - _still)).normalized()
			var side := f.cross(Vector3.UP).normalized(); bones.set_bone_pose_position(i, at[i] - b.pos); bones.set_bone_pose_rotation(i, Basis(side, side.cross(f), -f).get_rotation_quaternion())
	func _under(q: Vector3) -> float:                          # the last to lie down lies on the others
		var up := 0.0; var all: Array = owner_.heap.sharks
		if a != all[-1]: return 0.0
		for o in all:
			if o == a or not owner_.heap.in_bed(o): continue
			for k in 7: var c: Vector3 = o.body.back(o.length * k / 6.0); up = maxf(up, 0.11 * o.length * (1.0 - 0.7 * k / 6.0) * smoothstep(0.55, 0.15, Vector2(c.x - q.x, c.z - q.z).length()))
		return up
	func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
		var m: Vector3 = a.body.back(a.length * 0.35)
		if m.distance_to(eye) > 22.0: return {}
		return {"id": name, "species": owner_.species, "name": label, "pos": m, "radius": a.length * 0.5, "calm": 0.1 if a.state == Heap.FLEE else 1.0, "doing": Heap.DOING[a.state]}

## Blockout round 0.2.0 (blockout kit, ecosystem thread, 27 Dec 2026): draws core/m35_lives/round.gd in plain shapes: a small group of tall, flat fish (longfin batfish) that goes one round all day as one.
## A GameRoot plug, and a thing she can film. How much free water there is along the round is felt once, with balls.
## With "body" (a school species, core/m31_school/school_species.json) the game's own fish swims the round instead (FishSchool, moved by round.gd).
## Record "round": {seed, species, label, body, long: m from nose to tail, way: [[x, y, z], ...] closed, gate: which of them, params, rubs: [{p: [x, y, z] a point of a smooth cheek of wood, n: which way it faces}]}
extends Node3D

const Round := preload("res://core/m35_lives/round.gd")
const Sim := preload("res://blockout/family_sim.gd")
const FAR := 55.0
var school: FishSchool; var _fed := false; var tick_ms := 0.0; var ticks := 0
var round_ = Round.new(); var rec := {}; var _y0 := 0.0; var _set := false; var _mm: MultiMesh; var _eye := Vector3.ZERO; var _t := 0.0

func setup(rec_: Dictionary, surface_y: float) -> void: rec = rec_; _y0 = surface_y
func _w(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + _y0, -float(p[1]))
func room_at(q: Vector3) -> float:            # the largest ball of free water round a point, up to 1.8 m
	var sp := get_world_3d().direct_space_state; var s := SphereShape3D.new(); var par := PhysicsShapeQueryParameters3D.new(); par.shape = s; par.collision_mask = 1; par.transform.origin = q; var lo := 0.0; var hi := 1.8
	for i in 6:
		s.radius = (lo + hi) * 0.5
		if sp.intersect_shape(par, 1).is_empty(): lo = s.radius
		else: hi = s.radius
	return lo
## The wood as it stands by the point the record names: the highest of a hand's breadth round it, so that no ridge is rubbed through.
func _cheek(p: Vector3, n: Vector3) -> Dictionary:
	var u := n.cross(Vector3.UP).normalized(); var v := u.cross(n); var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; var at := []
	for q in [[0, 0], [-0.2, 0], [0.2, 0], [0, -0.15], [0, 0.15], [-0.1, 0.1], [0.1, 0.1], [-0.1, -0.1], [0.1, -0.1]]:
		ray.from = p + u * q[0] + v * q[1] + n * 0.6; ray.to = ray.from - n * 1.2; var h := get_world_3d().direct_space_state.intersect_ray(ray); if h.is_empty(): at.append(null); continue
		at.append(h.position)
	if at[0] == null: push_warning("Round: no wood where they would rub"); return {}
	if at[1] != null and at[2] != null and at[3] != null and at[4] != null: var m: Vector3 = (at[2] - at[1]).cross(at[4] - at[3]).normalized(); n = m if m.dot(n) > 0.0 else -m
	var off := 0.0; for q in at: if q != null: off = maxf(off, (q - at[0]).dot(n))
	return {"p": at[0] + n * off, "n": n}
func feel() -> void:
	_set = true; round_.long = float(rec.get("long", 0.45)); round_.rubs = rec.get("rubs", []).map(func(q): return _cheek(_w(q.p), Vector3(q.n[0], q.n[2], -float(q.n[1])).normalized())).filter(func(q): return not q.is_empty()); round_.setup(PackedVector3Array(rec.way.map(_w)), int(rec.gate), room_at, int(rec.get("seed", 1)), rec.get("params", {}))

func _ready() -> void:
	name = "Round"; add_to_group("observe_subjects"); if rec.has("body"): _body(); return
	SeaFloorMap.mark_mover(self); _mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = _mesh(); _mm.instance_count = int(rec.get("params", {}).get("n", Round.DEF.n)); _mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.top_level = true; var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_animal.gdshader"); m.set_shader_parameter("base", Color(0.50, 0.47, 0.40)); mi.material_override = m; mi.custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 90, 1200)); add_child(mi)

## The game's own fish for the round.
func _body() -> void:
	var at := Vector3.ZERO; for q in rec.way: at += _w(q) / rec.way.size()
	school = FishSchool.new(); school.species_id = String(rec.body); school.count = int(rec.get("params", {}).get("n", Round.DEF.n)); school.seed_ = int(rec.get("seed", 1)); school.home = at; school.threaded = false; school.thinks = Sim; school.notices = false; school.near_px = 260.0; school.bank_gain = 0.2
	school.process_mode = Node.PROCESS_MODE_DISABLED; add_child(school)
func _feed() -> void:
	var s = school.sim; s.brain = round_; _fed = true; school.rolls.resize(round_.fish.size())
	for i in round_.fish.size(): var f = round_.fish[i]; s.L[i] = round_.long * (0.9 + 0.2 * f.bold) / (s.bl * school._p_size[i]); s.x[i] = (f.pos - s.origin) / s.bl

## A longfin batfish, 0.45 m from nose to tail: a disc of a body with two dark bars, a long swept fin over and under it. The nose is -z.
static func _mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := 0.45; var n := 18; var m := 14
	var at := func(i: int, k: int) -> Vector3:              # rings from nose to tail root, each a tall narrow oval
		var u := float(i) / n; var a := TAU * k / m; var h := 0.40 * pow(sin(PI * clampf(0.02 + 0.93 * u, 0.0, 1.0)), 0.72) + 0.01; var w := 0.085 * pow(sin(PI * clampf(0.02 + 0.95 * u, 0.0, 1.0)), 0.8)
		return Vector3(cos(a) * w, sin(a) * h, -0.42 + 0.80 * u) * L
	var tone := func(i: int) -> Color:
		var u := float(i) / n; var bar := maxf(exp(-pow((u - 0.17) / 0.045, 2.0)), exp(-pow((u - 0.40) / 0.05, 2.0))); return Color(1, 1, 1).lerp(Color(0.16, 0.14, 0.13), 0.9 * bar).lerp(Color(0.42, 0.36, 0.26), smoothstep(0.70, 1.0, u) * 0.8)
	for i in n:
		for k in m:
			for q in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var p: Vector3 = at.call(q[0], q[1]); st.set_color(tone.call(q[0])); st.set_normal(Vector3(p.x / 0.0072, p.y / 0.16, p.z / 0.18).normalized()); st.add_vertex(p)
	var blade := func(root_a: Vector2, root_b: Vector2, tip: Vector2, bend: float) -> void:      # a fin (z, y): from its root to a tip that is swept back
		for j in 8:
			var e := []; for t in [j / 8.0, (j + 1) / 8.0]: var w := pow(1.0 - t, 0.75); var c := root_a.lerp(root_b, 0.5).lerp(tip, t) + Vector2(-bend * sin(PI * t), 0); var d := (root_b - root_a) * 0.5 * w; e.append([c - d, c + d, t])
			for q in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]: var p: Vector2 = e[q[0]][q[1]]; st.set_color(Color(0.60, 0.50, 0.34).lerp(Color(0.26, 0.21, 0.16), e[q[0]][2])); st.set_normal(Vector3(1, 0, 0)); st.add_vertex(Vector3(0, p.y, p.x) * L)
	blade.call(Vector2(-0.12, 0.30), Vector2(0.30, 0.10), Vector2(0.46, 0.98), 0.10); blade.call(Vector2(-0.08, -0.30), Vector2(0.30, -0.10), Vector2(0.42, -0.92), 0.10)
	for sd in [1, -1]: blade.call(Vector2(0.34, 0.0), Vector2(0.44, 0.05 * sd), Vector2(0.60, 0.20 * sd), 0.0)
	for q in [Vector2(0.34, 0.06), Vector2(0.58, 0.17), Vector2(0.55, 0), Vector2(0.34, 0.06), Vector2(0.55, 0), Vector2(0.34, -0.06), Vector2(0.34, -0.06), Vector2(0.55, 0), Vector2(0.58, -0.17)]: st.set_color(Color(0.5, 0.44, 0.32)); st.set_normal(Vector3(1, 0, 0)); st.add_vertex(Vector3(0, q.y, q.x) * L)
	return st.commit()

func plug_tick(dt: float, services) -> void:
	if not _set: feel()
	var u := Time.get_ticks_usec(); var a = services.actors.player(); if a != null: _eye = a.pos
	if school != null and school.sim != null and round_.mid().distance_to(_eye) < FAR + 2.0:
		if not _fed: _feed()
		school.sim.her = _eye; school.sim.her_v = (a.vel as Vector3).length() if a != null else 0.0
		if a != null: school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
		school.advance(dt, false); school.sim.felt.clear()
		for i in round_.fish.size(): school.rolls[i] = round_.fish[i].roll
		tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1; return
	round_.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0); _t += dt
func _process(d: float) -> void:
	if not _set: return
	var far: bool = round_.mid().distance_to(_eye) > FAR
	if rec.has("body"):
		if school == null or not _fed: return
		school.visible = not far; if not far: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)
		return
	_mm.visible_instance_count = 0 if far else round_.fish.size()
	if far: return
	for i in round_.fish.size():
		var f = round_.fish[i]; var b := Basis.looking_at(f.face, Vector3.UP) * Basis(Vector3.BACK, f.roll) * Basis(Vector3.UP, 0.10 * sin(_t * (2.0 + 3.0 * f.vel.length()) + f.ph)); _mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.9 + 0.2 * f.bold)), f.pos))

func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	if not _set or round_.mid().distance_to(eye) > 24.0: return {}
	return {"id": "round", "species": rec.species, "name": rec.label, "pos": round_.mid(), "radius": 1.3, "calm": 0.1 if round_.state == Round.SHY else 1.0, "doing": Round.DOING[round_.state]}

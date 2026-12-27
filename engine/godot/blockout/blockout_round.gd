## Blockout round 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/round.gd in plain shapes: a small group of tall, flat fish (longfin batfish) that goes one round all day as one.
## A GameRoot plug, and a thing she can film. How much free water there is along the round is felt once, with balls.
## Record "round": {seed, species, label, way: [[x, y, z], ...] closed, gate: which of them, params, rubs: [{p: [x, y, z] a point of a smooth cheek of wood, n: which way it faces}]}
extends Node3D

const Round := preload("res://core/m35_lives/round.gd")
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
func feel() -> void:
	_set = true; round_.rubs = rec.get("rubs", []).map(func(q): return {"p": _w(q.p), "n": Vector3(q.n[0], q.n[2], -float(q.n[1])).normalized()}); round_.setup(PackedVector3Array(rec.way.map(_w)), int(rec.gate), room_at, int(rec.get("seed", 1)), rec.get("params", {}))

func _ready() -> void:
	name = "Round"; SeaFloorMap.mark_mover(self); add_to_group("observe_subjects"); _mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = _mesh(); _mm.instance_count = int(rec.get("params", {}).get("n", Round.DEF.n)); _mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.top_level = true; var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_animal.gdshader"); m.set_shader_parameter("base", Color(0.50, 0.47, 0.40)); mi.material_override = m; mi.custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 90, 1200)); add_child(mi)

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
	var a = services.actors.player(); round_.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0); _t += dt
	if a != null: _eye = a.pos
func _process(_d: float) -> void:
	if not _set: return
	var far: bool = round_.mid().distance_to(_eye) > 55.0; _mm.visible_instance_count = 0 if far else round_.fish.size()
	if far: return
	for i in round_.fish.size():
		var f = round_.fish[i]; var b := Basis.looking_at(f.face, Vector3.UP) * Basis(Vector3.BACK, f.roll) * Basis(Vector3.UP, 0.10 * sin(_t * (2.0 + 3.0 * f.vel.length()) + f.ph)); _mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (0.9 + 0.2 * f.bold)), f.pos))

func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	if not _set or round_.mid().distance_to(eye) > 24.0: return {}
	return {"id": "round", "species": rec.species, "name": rec.label, "pos": round_.mid(), "radius": 1.3, "calm": 0.1 if round_.state == Round.SHY else 1.0, "doing": Round.DOING[round_.state]}

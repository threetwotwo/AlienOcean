## Blockout dwell 0.1.0 (blockout kit, ecosystem thread, 26 Dec 2026): a few of the game's own fish (FishSchool) that keep to one place all day. A GameRoot plug, and things she can film.
## Record "dwell": [{mind: "shade" | "digger" | "perch" | "nest" | "couple", species, label, count, seed, file: its places, grain: the colour of its sand beside the mean floor (digger), baked by tools/blockout/shade_place.gd | digger_place.gd, params: {..}}, ...]: one of these for each.
##   shade    core/m35_lives/shade.gd: large eyes that hang under a roof by day
##   digger   core/m35_lives/digger.gd: one fish that works a patch of sand and has a hole in it
##   perch    core/m35_lives/perch.gd: a fish that sits on a few seats of a branch (file: {seats: [{p, up, out, hide}]})
##   nest     core/m35_lives/nest.gd: a father at his eggs (file: {nest: {p, up, out}}); the eggs are drawn here, laid on what is under them
##   couple   core/m35_lives/couple.gd: two that work their way along a rock face (file: {spots: [{p, n}] in their order, back: a place behind the shoulder})
extends Node3D

const MINDS := {"shade": preload("res://core/m35_lives/shade.gd"), "digger": preload("res://core/m35_lives/digger.gd"), "perch": preload("res://core/m35_lives/perch.gd"), "nest": preload("res://core/m35_lives/nest.gd"), "couple": preload("res://core/m35_lives/couple.gd")}
const Sim := preload("res://blockout/family_sim.gd")
const Drawn := preload("res://blockout/drawn_skin.gd")
const Ground := preload("res://core/m35_lives/graze.gd").Ground
const Silt := preload("res://core/m35_lives/scent.gd")
const NEAR_PX := 260.0                  # as blockout_graze.gd
const FAR_LEN := 100.0                  # farther off than so many of its lengths it is seven pixels of a screen 1920 wide: not drawn, and it waits
const SILT_DIM := 0.12                  # a cloud lies half in its own shade; drifting shade of the waves and clouds is not asked for (true: sun or shade at each spot)
const EGG := 0.0038                     # m from egg to egg (real ones: about 1 mm; so small they would be one flat colour from half a metre on): art direction
const JET_S := 0.25                     # s: how long a jet of water takes
var mind = null; var _relief = null; var _net = null; var _near_net = null; var rec := {}; var school: FishSchool; var tick_ms := 0.0; var worst_ms := 0.0; var ticks := 0; var took := {}
var silt = null; var _fog: MultiMesh; var _y0 := 0.0; var _dir := ""; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _ray := PhysicsRayQueryParameters3D.new(); var _mid := Vector3.ZERO; var _live := false

func setup(rec_: Dictionary, surface_y: float, dir := "res://") -> void: rec = rec_.duplicate(true); _y0 = surface_y; _dir = dir; _ray.collision_mask = 1; name = "Dwell_" + String(rec.mind); mind = MINDS[rec.mind].new()

func _ready() -> void:
	add_to_group("observe_subjects"); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(rec.file) if String(rec.file).is_absolute_path() else _dir.path_join(rec.file))); var n := 1; var seed_ := int(rec.get("seed", 1)); var params: Dictionary = rec.get("params", {})
	mind.clear = func(a: Vector3, b: Vector3) -> bool: _ray.from = a; _ray.to = b; return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()
	var ball := SphereShape3D.new(); ball.radius = 0.14 if rec.mind == "shade" else 0.06; var fit := PhysicsShapeQueryParameters3D.new(); fit.shape = ball; fit.collision_mask = 1
	mind.way = func(a: Vector3, b: Vector3) -> bool: fit.transform.origin = a; fit.motion = b - a; return get_world_3d().direct_space_state.cast_motion(fit)[0] >= 1.0      # (as wide as its bend: a fish that starts with its nose elsewhere swings a hand off the straight line, and at .09 one brushed through the coral in a rush, 27 Dec)
	if rec.mind == "shade":
		n = int(rec.get("count", 5)); params = {"most": float(d.get("dark", 0.22))}.merged(params, true); mind.setup(d.spots.map(func(q): return {"p": Vector3(q[0], q[1], q[2]), "open": float(q[3]), "out": Vector3(q[4], 0, q[5]), "front": q[6] == 1}), n, seed_, params)
	elif rec.mind == "perch":
		ball.radius = 0.035; n = int(rec.get("count", 1)); mind.setup(d.seats.map(func(q): return {"p": _v(q.p), "up": _v(q.up).normalized(), "out": _v(q.out), "hide": q.get("hide", false)}), n, seed_, params)
	elif rec.mind == "nest":
		ball.radius = 0.05; mind.solids = d.get("solids", []).map(func(q): return {"c": Vector3(q[0], q[1], q[2]), "r": float(q[3]), "h": float(q[4])}); mind.setup({"p": _v(d.nest.p), "up": _v(d.nest.up), "out": _v(d.nest.out)}, seed_, params); _relief = Drawn.Relief.new(d.relief) if d.has("relief") else null; _near_net = Ground.new(_wood); mind.floor_y = _near_net.y; _lay.call_deferred()
	elif rec.mind == "couple":
		n = 2; mind.setup(d.spots.map(func(q): return {"p": _v(q.p), "n": _v(q.n).normalized()}), _v(d.back), seed_, params)
	else:
		_net = Ground.new(_floor); mind.floor_y = _net.y; mind.solids = d.get("solids", []).map(func(q): return {"c": Vector3(q[0], q[1], q[2]), "r": float(q[3]), "h": float(q[4])})
		mind.setup(d.spots.map(func(q): return Vector3(q[0], q[1], q[2])), {"p": _v(d.hole.p), "out": _v(d.hole.out), "door": _v(d.hole.door)}, seed_, params); _make_silt()
	for f in mind.fish: _mid += f.pos / n
	school = FishSchool.new(); school.species_id = String(rec.species); school.count = n; school.seed_ = seed_; school.home = _mid; school.threaded = false; school.thinks = Sim; school.notices = false; school.near_px = NEAR_PX; school.bank_gain = 0.2; school.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(school)
static func _v(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])
func _floor(x: float, z: float) -> float: _ray.from = Vector3(x, _mid.y + 1.2, z) if _live else Vector3(x, _y0 + 0.1, z); _ray.to = Vector3(x, _y0 - 40.0, z); var h := get_world_3d().direct_space_state.intersect_ray(_ray); return h.position.y if h else _y0 - 40.0

## Who swims by his eggs: the large ones on their round (blockout_round.gd); he does not ask who they are.
var _rounds = null
func _strangers() -> Array:
	if _rounds == null: _rounds = _game.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("round_") != null) if _game.get("level") != null and _game.level.get("plugs") != null else []
	var out := []
	for r in _rounds:
		if r.round_.mid().distance_to(mind.eggs) > 6.0: continue
		for i in r.round_.fish.size(): var f = r.round_.fish[i]; if f.pos.distance_to(mind.eggs) < 2.5: out.append({"id": i, "pos": f.pos, "vel": f.vel})
	return out

## What is under him: the branch or the shoulder his eggs lie on, no farther down than he ever goes.
func _wood(x: float, z: float) -> float: _ray.from = Vector3(x, mind.eggs.y + 0.7, z); _ray.to = Vector3(x, mind.eggs.y - 1.5, z); var h := get_world_3d().direct_space_state.intersect_ray(_ray); return h.position.y if h else mind.eggs.y - 1.5

## Where an egg lies: on the skin one sees, if the record holds it, else on the one that stops bodies.
func _under(q: Vector3, up: Vector3) -> Dictionary:
	if _relief != null: return _relief.at(q)
	_ray.from = q + up * 0.15; _ray.to = q - up * 0.15; var h := get_world_3d().direct_space_state.intersect_ray(_ray); return {} if h.is_empty() else {"p": h.position, "n": h.normal}

## The eggs: a crust one egg thick, glued to the wood, with an edge like a coast and a few bare spots where he has picked bad ones out. Wine red, as this kind's are when fresh.
func _lay() -> void:
	var noise := FastNoiseLite.new(); noise.seed = int(rec.get("seed", 1)); noise.frequency = 7.0; var r: float = mind.p.patch; var rng := RandomNumberGenerator.new(); rng.seed = noise.seed; var at: Array[Transform3D] = []; var cs := PackedColorArray(); var up: Vector3 = mind.up
	for a in range(-46, 47): for b in range(-52, 53):
		var u := (a + 0.5 * (b & 1)) * EGG * 0.92; var w := b * EGG * 0.80; var edge := 1.0 - Vector2(u, w).length() / r + 0.26 * noise.get_noise_2d(u * 1.0, w * 1.0)
		if edge < 0.16 or noise.get_noise_2d(u * 4.0 + 9.0, w * 4.0) > 0.42: continue
		var from: Vector3 = mind.eggs + mind._u * (u + rng.randf_range(-0.26, 0.26) * EGG) + mind._w * (w + rng.randf_range(-0.26, 0.26) * EGG); var h := _under(from, up); if h.is_empty(): continue
		var s := EGG * rng.randf_range(0.50, 0.66) * smoothstep(0.14, 0.24, edge); var nn: Vector3 = h.n; at.append(Transform3D(Basis(Quaternion(Vector3.UP, nn)).scaled(Vector3(s, s * 1.25, s)), h.p + nn * s * 0.2)); var k := noise.get_noise_2d(u * 1.7 + 30.0, w * 1.7); cs.append(Color(0.006, 0.002, 0.009).lerp(Color(0.024, 0.004, 0.018), clampf(0.5 + k + rng.randf_range(-0.2, 0.2), 0.0, 1.0)))
	var dome := []; dome.resize(Mesh.ARRAY_MAX); var vs := PackedVector3Array([Vector3.UP]); var ix := PackedInt32Array()      # six triangles an egg: the upper half of a ball, lit as one
	for k in 6: vs.append(Vector3(cos(TAU * k / 6), 0, sin(TAU * k / 6))); ix.append_array([0, 1 + k, 1 + (k + 1) % 6])
	dome[Mesh.ARRAY_VERTEX] = vs; dome[Mesh.ARRAY_NORMAL] = vs; dome[Mesh.ARRAY_INDEX] = ix; var ball := ArrayMesh.new(); ball.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dome)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.45; m.metallic_specular = 0.35
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = ball; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i]); mm.set_instance_color(i, cs[i])
	var mi := MultiMeshInstance3D.new(); mi.name = "Eggs"; mi.multimesh = mm; mi.material_override = m; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 12.0; add_child(mi)
	cleared = _weed(at)

## Before his mate lays, he bites the place clean: no blade of the tree's lawn stands among the eggs or a finger beside them. (Plants of adapters/godot/giant_flora.gd: 16 numbers each, a plant of no size is not drawn.)
const CLEAN := 0.028
var cleared := 0
func _weed(eggs_: Array[Transform3D]) -> int:
	var near := {}; var n := 0; var top: Node = self
	for e in eggs_: near[Vector3i((e.origin / CLEAN).round())] = true
	while top.get_parent() is Node3D: top = top.get_parent()
	for flora in top.find_children("*", "GiantFlora", true, false): for mi in flora.get_children():
		if not mi is MultiMeshInstance3D: continue
		var box: AABB = (mi as MultiMeshInstance3D).global_transform * (mi as MultiMeshInstance3D).multimesh.get_aabb()
		if DisplayServer.get_name() != "headless" and not box.grow(0.2).has_point(mind.eggs): continue
		var mm: MultiMesh = mi.multimesh; var rows := mm.buffer; var some := false
		for i in rows.size() / 16:
			var c := Vector3i((mi.global_transform * Vector3(rows[i * 16 + 3], rows[i * 16 + 7], rows[i * 16 + 11]) / CLEAN).round()); var hit := false
			for dx in [-1, 0, 1]: for dy in [-1, 0, 1]: for dz in [-1, 0, 1]: hit = hit or near.has(c + Vector3i(dx, dy, dz))
			if not hit: continue
			for k in [0, 1, 2, 4, 5, 6, 8, 9, 10]: rows[i * 16 + k] = 0.0
			some = true; n += 1
		if some: mm.buffer = rows
	return n

func _make_silt() -> void:                    # a jet of water lifts a handful of sand
	silt = Silt.new(); silt.life = 5.0; silt.k = 0.0035; silt.s0 = 0.085; silt.every = 0.06
	var sm := ShaderMaterial.new(); sm.shader = load("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2; sm.set_shader_parameter("full", 0.7); var g: Array = rec.get("grain", [1.0, 1.0, 1.0]); sm.set_shader_parameter("grain", Vector3(g[0], g[1], g[2])); var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 16; ball.rings = 8
	_fog = MultiMesh.new(); _fog.transform_format = MultiMesh.TRANSFORM_3D; _fog.use_custom_data = true; _fog.mesh = ball; _fog.instance_count = Silt.MOST; _fog.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _fog; mi.material_override = sm; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func far() -> bool: return _eye.distance_to(_mid) > FAR_LEN * float(mind.p.len)

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if school == null or school.sim == null: return
	var s = school.sim
	if not _live:
		_live = true; s.brain = mind
		for i in mind.fish.size(): s.L[i] = mind.fish[i].len / (s.bl * school._p_size[i]); s.x[i] = (mind.fish[i].pos - s.origin) / s.bl
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = (a.vel as Vector3).length(); school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
	if far(): return
	if rec.mind == "nest" and _game != null: mind.others = _strangers()
	school.advance(dt, false)
	for q in s.felt:
		var at: Vector3 = q[3]; took[q[1]] = took.get(q[1], 0) + 1
		if q[1] == "blow":                    # the jet throws the sand on ahead of its snout, never over the fish
			var on: Vector3 = mind.fish[q[0]].dir; silt.current = on * 0.07 + Vector3.UP * 0.02; silt.leak(at + on * 0.22 + Vector3.UP * 0.05, JET_S, q[2])
		if school.head == null: continue
		if q[1] in ["blow", "bite"]: school.head.bite(q[0], q[2], 0.3)
		else: school.head.show(q[0], q[1], q[2], FishSchool.fish_basis(school.drawn_heading(q[0]), school._bank[q[0]]).inverse() * (at - mind.fish[q[0]].pos))
	s.felt.clear()
	if rec.mind == "perch":
		if school.sits.size() != mind.fish.size(): school.sits.resize(mind.fish.size()); school.seat_up.resize(mind.fish.size())
		for f in mind.fish: school.sits[f.i] = f.still; school.seat_up[f.i] = f.up
	if silt != null and (not silt.leaks.is_empty() or not silt.puffs.is_empty()): silt.step(dt)
	var ms := (Time.get_ticks_usec() - u) / 1000.0; tick_ms += ms; ticks += 1; if ticks > 60: worst_ms = maxf(worst_ms, ms)

func _process(d: float) -> void:
	if school == null or not _live: return
	school.visible = not far(); if school.visible: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)
	if silt == null: return
	var n: int = mini(silt.puffs.size(), Silt.MOST); _fog.visible_instance_count = n
	for i in n:
		var q: Dictionary = silt.puffs[i]; var w: float = sqrt(silt.s0 * silt.s0 + 2.0 * silt.k * q.age) * 1.6; var h := fmod(absf(sin(q.born * 91.7)) * 437.5, 1.0); var thin: float = silt.s0 / (w / 1.6)
		_fog.set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3(w, w * 0.7, w)), q.p + Vector3(cos(h * 40.0), h, sin(h * 40.0)) * w * 0.5))
		_fog.set_instance_custom_data(i, Color(float(q.s) * smoothstep(0.0, 0.2, q.age) * pow(1.0 - clampf(q.age / silt.life, 0.0, 1.0), 1.5) * thin, h, SILT_DIM, 0))

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best = null; var most := 0.0
	for f in mind.fish:
		if f.pos.distance_to(eye) > 12.0: continue
		var c: float = fwd.dot((f.pos - eye).normalized())
		if c > most: most = c; best = f
	if best == null: return {}
	return {"id": "%s_%d" % [rec.mind, best.i], "species": String(rec.species), "name": rec.get("label", String(rec.species).capitalize()), "pos": best.pos, "radius": best.len * 0.6, "calm": 0.1 if best.state == mind.State.FLEE else 1.0, "doing": mind.DOING[best.state]}

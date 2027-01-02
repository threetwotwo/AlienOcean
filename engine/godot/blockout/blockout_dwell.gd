## Blockout dwell 0.1.0 (blockout kit, ecosystem thread, 26 Dec 2026): a few of the game's own fish (FishSchool) that keep to one place all day. A GameRoot plug, and things she can film.
## Record "dwell": [{mind: "shade" | "digger" | "couple", species, label, count, seed, file: its places, grain: the colour of its sand beside the mean floor (digger), baked by tools/blockout/shade_place.gd | digger_place.gd, params: {..}}, ...]: one of these for each.
##   shade    core/m35_lives/shade.gd: large eyes that hang under a roof by day
##   digger   core/m35_lives/digger.gd: one fish that works a patch of sand and has a hole in it
##   couple   core/m35_lives/couple.gd: two that work their way along a rock face (file: {spots: [{p, n}] in their order, back: a place behind the shoulder}, baked by tools/blockout/couple_place.gd)
##   clean    core/m35_lives/clean.gd: a shade with a cleaner shrimp on its ledge (blockout_cleaner.gd; its file holds "perch" and "hold" too, baked by tools/blockout/cleaner_place.gd)
##   nester   core/m35_lives/nester.gd: a mother over her eggs in a dish in open sand, who sees a guest out (file: {nest: the middle of the dish, on its sand, solids})
extends Node3D

const MINDS := {"shade": preload("res://core/m35_lives/shade.gd"), "digger": preload("res://core/m35_lives/digger.gd"), "couple": preload("res://core/m35_lives/couple.gd"), "shy": preload("res://core/m35_lives/shy_pair.gd"), "clean": preload("res://core/m35_lives/clean.gd"), "nester": preload("res://core/m35_lives/nester.gd")}
const Eggs := preload("res://blockout/blockout_eggs.gd")
const Cleaner := preload("res://blockout/blockout_cleaner.gd")
const Sim := preload("res://blockout/family_sim.gd")
const Ground := preload("res://core/m35_lives/graze.gd").Ground
const Silt := preload("res://core/m35_lives/scent.gd")
const NEAR_PX := 260.0                  # as blockout_graze.gd
const FAR_LEN := 100.0                  # farther off than so many of its lengths it is seven pixels of a screen 1920 wide: not drawn, and it waits
const SILT_DIM := 0.12                  # a cloud lies half in its own shade; drifting shade of the waves and clouds is not asked for (true: sun or shade at each spot)
const SILT_PALE := 3.4                  # the dust that hangs is finer than the grains that lie: whiter, and the sun falls through it from all sides (chosen by the picture, of 1.25, 1.9, 2.6 and 3.4: at 1.25 the cloud had the colour of the sand behind it and nobody saw it)
const CALLS := 12.0                    # m: from so far off a cloud going up is noticed (Atlas turns to it: atlas_mind.gd, "calls")
const JET_S := 0.40                     # s: how long a jet of water takes
var cleaner = null; var mind = null; var _net = null; var rec := {}; var school: FishSchool; var tick_ms := 0.0; var worst_ms := 0.0; var ticks := 0; var took := {}; var _t := 0.0; var _blew := -99.0; var _sand: Node = null
var silt = null; var _fog: MultiMesh; var _y0 := 0.0; var _dir := ""; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _ray := PhysicsRayQueryParameters3D.new(); var _mid := Vector3.ZERO; var _live := false

func setup(rec_: Dictionary, surface_y: float, dir := "res://") -> void: rec = rec_.duplicate(true); _y0 = surface_y; _dir = dir; _ray.collision_mask = 1; name = "Dwell_" + String(rec.mind); mind = MINDS[rec.mind].new()

func _ready() -> void:
	add_to_group("observe_subjects"); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(rec.file) if String(rec.file).is_absolute_path() else _dir.path_join(rec.file))); var n := 1; var seed_ := int(rec.get("seed", 1)); var params: Dictionary = rec.get("params", {})
	mind.clear = func(a: Vector3, b: Vector3) -> bool: _ray.from = a; _ray.to = b; return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()
	var ball := SphereShape3D.new(); ball.radius = 0.14 if rec.mind in ["shade", "clean"] else 0.06; var fit := PhysicsShapeQueryParameters3D.new(); fit.shape = ball; fit.collision_mask = 1
	mind.way = func(a: Vector3, b: Vector3) -> bool: fit.transform.origin = a; fit.motion = b - a; return get_world_3d().direct_space_state.cast_motion(fit)[0] >= 1.0      # (as wide as its bend: a fish that starts with its nose elsewhere swings a hand off the straight line, and at .09 one brushed through the coral in a rush, 27 Dec)
	if rec.mind in ["shade", "clean"]:
		n = int(rec.get("count", 5)); params = {"most": float(d.get("dark", 0.22))}.merged(params, true); mind.setup(d.spots.map(func(q): return {"p": Vector3(q[0], q[1], q[2]), "open": float(q[3]), "out": Vector3(q[4], 0, q[5]), "front": q[6] == 1}), n, seed_, params)
		if rec.mind == "clean": mind.open_house(_v(d.hold.p), _v(d.hold.face), _v(d.hold.before), float(d.hold.side))
	elif rec.mind in ["couple", "shy"]:
		n = 2; mind.setup(d.spots.map(func(q): return {"p": _v(q.p), "n": _v(q.n).normalized()}), _v(d.back), seed_, params); mind.rounds = d.get("rounds", []).map(func(l): return l.map(_v))
		if d.has("blue"): mind.sky = {"p": _v(d.blue.p), "side": _v(d.blue.side), "from": d.blue.from.map(func(i): return int(i))}
	elif rec.mind == "nester":
		_net = Ground.new(_floor); mind.floor_y = _net.y; mind.solids = d.get("solids", []).map(func(q): return {"c": Vector3(q[0], q[1], q[2]), "r": float(q[3]), "h": float(q[4])})
		mind.setup(_v(d.nest), seed_, params); _make_silt(); var eggs = Eggs.new(); eggs.seed_ = seed_; eggs.position = _v(d.nest); add_child(eggs)
	else:
		_net = Ground.new(_floor); mind.floor_y = _net.y; mind.solids = d.get("solids", []).map(func(q): return {"c": Vector3(q[0], q[1], q[2]), "r": float(q[3]), "h": float(q[4])})
		mind.setup(d.spots.map(func(q): return Vector3(q[0], q[1], q[2])), {"p": _v(d.hole.p), "out": _v(d.hole.out), "door": _v(d.hole.door)}, seed_, params); _make_silt()
	for f in mind.fish: _mid += f.pos / n
	school = FishSchool.new(); school.species_id = String(rec.species); school.count = n; school.forms = rec.get("forms", {}); school.seed_ = seed_; school.home = _mid; school.threaded = false; school.thinks = Sim; school.notices = false; school.near_px = NEAR_PX if rec.mind != "nester" else 90.0; school.bank_gain = 0.2; school.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(school); if rec.mind == "clean": cleaner = Cleaner.new(); add_child(cleaner); cleaner.setup(mind, school, d, float(rec.get("shrimp", 0.8)), String(rec.get("cleaner", "glass_shrimp")))
static func _v(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])
func _floor(x: float, z: float) -> float: _ray.from = Vector3(x, _mid.y + 1.2, z) if _live else Vector3(x, _y0 + 0.1, z); _ray.to = Vector3(x, _y0 - 40.0, z); var h := get_world_3d().direct_space_state.intersect_ray(_ray); return h.position.y if h else _y0 - 40.0

func _make_silt() -> void:                    # a jet of water lifts a handful of sand
	silt = Silt.new(); silt.life = 7.0; silt.k = 0.015; silt.s0 = 0.13; silt.every = 0.06
	var sm := ShaderMaterial.new(); sm.shader = load("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2; sm.set_shader_parameter("full", 1.0); sm.set_shader_parameter("lit", Vector2(0.42, 1.02)); sm.set_shader_parameter("rough", 1.0); var g: Array = rec.get("grain", [1.0, 1.0, 1.0]); sm.set_shader_parameter("grain", Vector3(g[0], g[1], g[2]) * SILT_PALE); var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 16; ball.rings = 8
	_fog = MultiMesh.new(); _fog.transform_format = MultiMesh.TRANSFORM_3D; _fog.use_custom_data = true; _fog.mesh = ball; _fog.instance_count = Silt.MOST; _fog.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _fog; mi.material_override = sm; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## Atlas looks at one of them (adapters/godot/atlas_plug.gd): it hangs still for him, its side to his light, if its kind can.
func study(id: String) -> void: if mind.has_method("study"): mind.study(int(id.get_slice("_", 1)) if id != "" else -1)
func broadside(id: String) -> Vector3: return mind.broadside(int(id.get_slice("_", 1))) if mind.has_method("broadside") else mind.fish[int(id.get_slice("_", 1))].face

func far() -> bool: return _eye.distance_to(_mid) > FAR_LEN * float(mind.p.len)

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n; if _game != null and rec.mind in ["digger", "nester"]: _sand = _game.find_child("SandPlug", true, false)
	if school == null or school.sim == null: return
	var s = school.sim
	if not _live:
		_live = true; s.brain = mind
		for i in mind.fish.size(): s.L[i] = mind.fish[i].len / (s.bl * school._p_size[i]); s.x[i] = (mind.fish[i].pos - s.origin) / s.bl
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = a.pace; school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
	_t += dt; if (_sand != null or rec.mind == "nester") and _game != null and _game.get("cam") != null: mind.gaze = -(_game.cam as Camera3D).global_basis.z      # (what she looks at: it comes into her picture)
	if far(): return
	dt = school.due(dt); if dt == 0.0: ticks += 1; return
	school.advance(dt, false); if mind.has_method("spines"): for i in mind.fish.size(): school.gait.raise[i] = int(mind.spines(i))
	if mind.has_method("leans"):
		school.rolls.resize(mind.fish.size()); for i in mind.fish.size(): school.rolls[i] = mind.leans(i)
	for q in s.felt:
		var at: Vector3 = q[3]; took[q[1]] = took.get(q[1], 0) + 1
		if q[1] == "blow" and rec.mind == "nester":      # fresh water for the eggs: it stirs the finest dust out of the dish, and digs nothing
			if at.distance_to(mind.nest) < 0.6: _blew = _t; silt.current = mind.fish[q[0]].dir * 0.10 + Vector3.UP * 0.05; silt.leak(at + mind.fish[q[0]].dir * 0.3 + Vector3.UP * 0.03, JET_S, 0.35 * q[2])
		elif q[1] == "blow":                    # the jet throws the sand on ahead of its snout, never over the fish
			_blew = _t; var on: Vector3 = mind.fish[q[0]].dir; silt.current = on * 0.14 + Vector3.UP * 0.10; silt.leak(at + on * 0.26 + Vector3.UP * 0.05, JET_S, q[2])
			if _sand != null: _sand.marks.blow(at, on, 0.075, 0.009 * q[2], 0.006 * q[2])      # ... and a dish with its rim stays behind (adapters/godot/sand_marks.gd)
		if school.head == null: continue
		if q[1] in ["blow", "bite"]: school.head.bite(q[0], q[2], 0.3)
		else: school.head.show(q[0], q[1], q[2], FishSchool.fish_basis(school.drawn_heading(q[0]), school._bank[q[0]]).inverse() * (at - mind.fish[q[0]].pos))
	s.felt.clear(); if cleaner != null: cleaner.eye = _eye; cleaner.tick(dt)
	if silt != null and (not silt.leaks.is_empty() or not silt.puffs.is_empty()): silt.step(dt)
	var ms := (Time.get_ticks_usec() - u) / 1000.0; tick_ms += ms; ticks += 1; if ticks > 60: worst_ms = maxf(worst_ms, ms)

func _process(d: float) -> void:
	if school == null or not _live: return
	school.visible = not far(); if school.visible: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d); if cleaner != null: cleaner.ride()
	if silt == null: return
	var all := cloud(); _fog.visible_instance_count = all.size()
	for i in all.size(): var c: Dictionary = all[i]; _fog.set_instance_transform(i, Transform3D(Basis(Vector3.UP, c.h * TAU).scaled(Vector3(c.r, c.r * 0.7, c.r)), c.p)); _fog.set_instance_custom_data(i, Color(c.a, c.h, SILT_DIM, 0))

## The cloud as it is drawn: soft balls [{p, r, a: how thick, h: its own number}].
func cloud() -> Array:
	return silt.puffs.slice(0, Silt.MOST).map(func(q: Dictionary) -> Dictionary:
		var w: float = sqrt(silt.s0 * silt.s0 + 2.0 * silt.k * q.age) * 1.6; var h := fmod(absf(sin(q.born * 91.7)) * 437.5, 1.0); var thin: float = silt.s0 / (w / 1.6)
		return {"p": q.p + Vector3(cos(h * 40.0), h, sin(h * 40.0)) * w * 0.5, "r": w, "a": float(q.s) * smoothstep(0.0, 0.2, q.age) * pow(1.0 - clampf(q.age / silt.life, 0.0, 1.0), 1.5) * thin, "h": h})

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best = null; var most := 0.0
	for f in mind.fish:
		if f.pos.distance_to(eye) > 12.0: continue
		var c: float = fwd.dot((f.pos - eye).normalized())
		if c > most: most = c; best = f
	if best == null: return {}
	var q := {"id": "%s_%d" % [rec.mind, best.i], "species": String(rec.species), "name": school.called(best.i, rec.get("label", String(rec.species).capitalize())), "pos": best.pos, "head": best.face, "long": school.grown(best.i, best.len), "radius": school.grown(best.i, best.len) * 0.6, "calm": 0.1 if best.state == mind.State.get("FLEE", -1) or rec.mind == "shy" and best.state == mind.State.HIDE else 1.0, "doing": mind.DOING[best.state]}
	if _t - _blew < 1.5: q.calls = CALLS
	return q

## Blockout graze 0.1.0 (blockout kit, ecosystem thread, 25 Dec 2026): core/m35_lives/graze.gd with the game's own fish (FishSchool): a small school that lives off sunlit stones and moves on together. A GameRoot plug, and a thing she can film.
## Record "graze": {species: "surgeonfish", count: 20, seed, label, stones: [[x, y, z, radius], ...] (z over the sea's level; where they pick is found by rays on the stone itself) or "file": spots baked by tools/blockout/graze_spots.gd (world metres;
## the bake leaves out what corals cover), cross: {at: [x, y, z] where their way crosses hers, ends: [stone, stone], ahead: 2, seconds before her} (core/m35_lives/graze.gd, the moment), params: {first: the stone they start on, ...}}
extends Node3D

const Graze := preload("res://core/m35_lives/graze.gd")
const Mind := preload("res://blockout/family_sim.gd")
const NEAR_PX := 260.0                  # DEFAULT: finest body and face from this length on screen (17 cm at about 0.6 m); a school: 450
const FAR_M := 45.0                     # farther off nobody sees them pick: they are not drawn, and wait
const SPOTS := 110                      # rays a stone
var graze = Graze.new(); var rec := {}; var school: FishSchool; var tick_ms := 0.0; var ticks := 0; var bites := 0; var took := {}
var net = null; var _y0 := 0.0; var _dir := ""; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _ray := PhysicsRayQueryParameters3D.new(); var _mid := Vector3.ZERO

func setup(rec_: Dictionary, surface_y: float, dir := "res://") -> void: rec = rec_.duplicate(true); _y0 = surface_y; _dir = dir; _ray.collision_mask = 1; name = "Graze"

## The fish are made with the level, as every school is; they come alive once their stones are found.
var _made: FishSchool
func _ready() -> void:
	var at: Array = _file().stones.map(func(q): return Vector3(q.c[0], q.c[1], q.c[2])) if rec.has("file") else rec.stones.map(func(q): return Vector3(float(q[0]), float(q[2]) + _y0, -float(q[1])))
	for c: Vector3 in at: _mid += c / at.size()
	_made = FishSchool.new(); _made.species_id = String(rec.get("species", "surgeonfish")); _made.count = int(rec.get("count", 20)); _made.forms = rec.get("forms", {}); _made.seed_ = int(rec.get("seed", 1)); _made.home = _mid; _made.threaded = false; _made.thinks = Mind; _made.notices = false; _made.near_px = NEAR_PX; _made.bank_gain = 0.35; _made.process_mode = Node.PROCESS_MODE_DISABLED; _made.visible = false
	var named: Dictionary = rec.get("params", {}).get("named", {})
	for k in named: _made.by_hand[int(k)] = named[k]
	add_child(_made)
var _baked = null
func _file() -> Dictionary:
	if _baked == null: _baked = JSON.parse_string(FileAccess.get_file_as_string(String(rec.file) if String(rec.file).begins_with("res://") else _dir.path_join(rec.file)))
	return _baked

func _hit(a: Vector3, b: Vector3) -> Dictionary: _ray.from = a; _ray.to = b; return get_world_3d().direct_space_state.intersect_ray(_ray)
func _floor(x: float, z: float) -> float: var h := _hit(Vector3(x, _y0 + 0.1, z), Vector3(x, _y0 - 40.0, z)); return h.position.y if h else _y0 - 40.0
func _clear(a: Vector3, b: Vector3) -> bool: return _hit(a, b).is_empty()

## Where on each stone they can pick: [{c, r, spots}].
func _places() -> Array:
	var out := []
	if rec.has("file"):
		var d := _file()
		_asked = d.stones.size()
		for q in d.stones: out.append({"c": Vector3(q.c[0], q.c[1], q.c[2]), "r": float(q.r), "spots": q.spots.map(func(s): return [Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5])])})
		return out
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	_asked = rec.stones.size()
	for q in rec.stones:
		var c := Vector3(float(q[0]), float(q[2]) + _y0, -float(q[1])); var r := float(q[3]); var sp := []
		for k in SPOTS:
			var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * r; var x := c.x + cos(a) * d; var z := c.z + sin(a) * d; var h := _hit(Vector3(x, minf(c.y + 1.2, _y0), z), Vector3(x, c.y - 0.9, z))
			if h and h.normal.y > 0.6: sp.append([h.position, h.normal])
		if sp.size() >= 15: out.append({"c": c, "r": r, "spots": sp})
		elif _tries == TRIES: push_warning("graze: no room to pick on the stone at %s" % [q])
	return out

var start_ms := 0.0; var _wait := 0; var _asked := 0; var _tries := 0; const TRIES := 20      # the rock may stand only some ticks after the level is ready: look again twice a second, ten seconds long
## The world's rock must stand. It does once the level is built, so the place is made ready while she still waits for it (GameRoot.register_plug; at the first tick it cost her three pictures, 27 Dec); what is not
## there yet is looked for again as the game runs (plug_tick).
func plug_ready(_services) -> void: _look()
func _look() -> void:
	var u := Time.get_ticks_usec(); _wait = 30; _tries += 1; _start(); start_ms = (Time.get_ticks_usec() - u) / 1000.0
	if school == null and _tries == TRIES: push_warning("graze: no stone here with room to pick at, so no school")
func _start() -> void:
	add_to_group("observe_subjects"); net = Graze.Ground.new(_floor); graze.floor_y = net.y; graze.clear = _clear; graze.top_y = _y0; var places := _places(); var sh := SphereShape3D.new(); sh.radius = 0.085; var room := PhysicsShapeQueryParameters3D.new(); room.shape = sh; room.collision_mask = 1
	for q in places:                         # no room for a body in a corner between two stones
		q.spots = q.spots.filter(func(s): room.transform.origin = s[0] + s[1] * 0.10; return get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty() and absf(_floor(s[0].x, s[0].z) - s[0].y) < 0.05)      # nor under something
	places = places.filter(func(q): return q.spots.size() >= 10)
	if places.is_empty() or places.size() < _asked and _tries < TRIES: return      # (part of the rock may not stand yet)
	graze.setup(places, int(rec.get("count", 20)), int(rec.get("seed", 1)), rec.get("params", {})); if rec.has("cross") and places.size() == _asked: var c: Array = rec.cross.at; graze.cross = {"at": Vector3(c[0], float(c[2]) + _y0, -float(c[1])), "ends": rec.cross.ends, "ahead": float(rec.cross.get("ahead", 2.0))}
	_feel_way()
	var n: int = graze.fish.size()
	school = _made; var s = school.sim; s.brain = graze
	for i in n: s.L[i] = graze.fish[i].len / (s.bl * school._p_size[i]); s.x[i] = (graze.fish[i].pos - s.origin) / s.bl

## The sand under the way they will cross is felt for now, while the place is still being made ready, not with 11,000 rays as they swim: the same corners of the same net, asked earlier.
const LANE := 1.1      # m to each side of the straight way
func _feel_way() -> void:
	if graze.cross.is_empty(): return
	for k in graze.cross.ends:
		var a: Vector3 = graze.patches[int(k)].c; var b: Vector3 = graze.cross.at; var on := Vector3(b.x - a.x, 0, b.z - a.z); var side := on.normalized().cross(Vector3.UP); var n := ceili(on.length() / 0.1); var m := ceili(LANE / 0.1)
		for i in n + 1: for j in range(-m, m + 1): var q := a + on * (float(i) / n) + side * (j * 0.1); net.y(q.x, q.z)

func far() -> bool:
	for q in graze.patches: if _eye.distance_to(q.c) < FAR_M: return false
	return true

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if school == null:
		_wait -= 1
		if _wait > 0 or _tries >= TRIES: return
		_look()
		if school == null: return
		u = Time.get_ticks_usec()      # (making the place ready is no tick's work: start_ms)
	var s = school.sim
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos; s.her = _eye; s.her_v = a.pace; school.actors = [{"pos": _eye, "vel": a.vel, "radius": 0.2, "kind": "player"}]
	if far(): return
	dt = school.due(dt); if dt == 0.0: ticks += 1; return
	if ticks % 15 == 0: graze.night = smoothstep(3.2, -0.3, log(maxf(float(services.world_root.state.get("total", 1e4)), 1e-3)) / log(10.0))
	school.advance(dt, false)
	for q in s.felt:
		if q[1] == "bite": bites += 1; if school.head != null: school.head.bite(q[0], q[2], Graze.HEAD_IN)
		elif school.head != null and school.head.show(q[0], q[1], q[2], FishSchool.fish_basis(school.drawn_heading(q[0]), school._bank[q[0]]).inverse() * ((q[3] as Vector3) - graze.fish[q[0]].pos)): took[q[1]] = took.get(q[1], 0) + 1
	s.felt.clear(); tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1

func _process(d: float) -> void:
	if school != null: school.visible = not far(); if school.visible: school.draw_now(Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, d)

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best = null; var most := 0.0
	for f in graze.fish:
		if f.pos.distance_to(eye) > 12.0: continue
		var c: float = fwd.dot((f.pos - eye).normalized())
		if c > most: most = c; best = f
	if best == null: return {}
	return {"id": "graze_%d" % best.i, "species": String(rec.get("species", "surgeonfish")), "name": _made.called(best.i, rec.get("label", "Convict surgeonfish")), "pos": best.pos, "head": best.face, "long": _made.grown(best.i, best.len), "radius": _made.grown(best.i, best.len) * 0.6, "calm": 0.1 if best.state == Graze.State.FLEE else 1.0, "doing": Graze.DOING[best.state]}

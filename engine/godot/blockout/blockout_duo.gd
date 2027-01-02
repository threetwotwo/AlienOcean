## Blockout duo 0.1.0 (blockout kit, ecosystem thread, 27 Dec 2026): two small walkers in their hollow (core/m35_lives/duo.gd) in the bodies of fish/shell_animal.gd. A GameRoot plug, and things she can film.
## Record "duo": [{species, body: "harlequin_shrimp", forms: ["female/", "male/"] (bodies of their own for her and him, built at their own size; without it one body at two sizes), label, seed, file: {table, door, deep: {p, up}, relief: the wood they walk on (blockout/drawn_skin.gd)} in engine metres, params: {..}, meal: the size of a sea star on its back at their table (1 = 12 cm; none = they pick at the wood)}, ...]
extends Node3D

const Duo := preload("res://core/m35_lives/duo.gd")
const Drawn := preload("res://blockout/drawn_skin.gd")
const FAR := 9.0                          # m from her eye: a shrimp of 9 cm is under ten pixels there: not drawn, and they wait
const REACH := 0.06                       # m over and under where one stands that the wood is looked for
var duo = Duo.new(); var rec := {}; var bodies: Array = []; var tick_ms := 0.0; var ticks := 0; var _dir := ""; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _ray := PhysicsRayQueryParameters3D.new(); var _live := false; var _mid := Vector3.ZERO; var _relief = null; var star: SeaStar = null

func setup(rec_: Dictionary, _surface_y: float, dir := "res://") -> void: rec = rec_; _dir = dir; _ray.collision_mask = 1; name = "Duo"
func _wood(q: Vector3, up: Vector3) -> Dictionary:
	if _relief != null: return _relief.at(q, 0.02)
	_ray.from = q + up * REACH; _ray.to = q - up * REACH; var h := get_world_3d().direct_space_state.intersect_ray(_ray); return {} if h.is_empty() else {"p": h.position, "n": h.normal}
func _ready() -> void:
	add_to_group("observe_subjects"); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(rec.file) if String(rec.file).is_absolute_path() else _dir.path_join(rec.file))); var v := func(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])
	for k in ["table", "door", "deep"]: d[k] = {"p": v.call(d[k].p), "up": v.call(d[k].up).normalized()}
	_mid = d.table.p; rec["_place"] = d; _relief = Drawn.Relief.new(d.relief) if d.has("relief") else null; var stand := (func(q: Vector3, _up: Vector3) -> Vector3: return _relief.at(q).p)
	for i in 2:
		var b: ShellAnimal = {"harlequin_shrimp": HarlequinShrimp}[rec.body].new(); add_child(b); b.top_level = true
		var form := String(rec.get("forms", ["", ""])[i]); if not b.dress(form, int(rec.get("seed", 1)) * 2 + i, Duo.SIZES[i] if form == "" else 1.0): push_warning("Duo: no body for " + String(rec.body))
		if _relief != null: b.ground = stand
		if ShellWays.in_levels: b.move_as(rec.body, int(rec.get("seed", 1)) * 2 + i)
		bodies.append(b)
	if rec.has("meal") and SeaStar.available():
		star = SeaStar.new(); add_child(star); star.top_level = true; star.dress("", int(rec.get("seed", 1)), float(rec.meal))
		if _relief != null: star.ground = stand

func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if not _live: duo.ground = _wood; duo.setup(rec._place, int(rec.get("seed", 1)), rec.get("params", {})); _live = true
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos
	visible = _eye.distance_to(_mid) < FAR; if not visible: return
	duo.step(dt, _eye if a != null else Vector3(0, 1e6, 0), a.pace if a != null else 0.0)
	for q in duo.feels:
		bodies[q[0]].feel(q[1], q[2], q[3])
		if bodies[q[0]].ways != null: bodies[q[0]].ways.look_at = q[3] if q[1] != "calm" and q[3] != Vector3.ZERO else Vector3.INF
	for f in duo.fish: if bodies[f.i].ways != null: _hands(f, bodies[f.i].ways)
	if star != null: var n: Vector3 = duo.table.up; var q: Vector3 = duo.pull(); star.pose(duo.table.p + n * q.length() * 0.05 * float(rec.meal), duo._u * cos(0.3) + duo._w * sin(0.3), (n - q).normalized(), dt)      # it stands on the arm across from who pulls
	for f in duo.fish: if bodies[f.i].skel != null: bodies[f.i].pose(f.pos, f.face, (f.up - f.face * 0.14 * f.lift).normalized(), dt)      # leaning back as it holds
	tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1

## What each does with its limbs, by its own movement record (fish/shell_ways.gd)
const IDLE := [{"paddle": 0.55}, {"paddle": 0.8, "rock": 0.6}, {"comb": 1.0}, {"paddle": 0.4, "flick": 1.0}]
func _hands(f, w: ShellWays) -> void:
	var turn := int(w.t / 5.0) % 4; w.works_on = Vector3.INF
	match f.state:
		Duo.State.EAT:
			w.todo = {"tug": 1.0}
			if star != null: w.works_on = (f.pos as Vector3).lerp(duo.table.p, 0.6) + (duo.table.up as Vector3) * 0.008
		Duo.State.DOOR: w.todo = {"paddle": 1.0, "flick": 1.0}
		Duo.State.GREET: w.todo = {"curious": 0.7, "rock": 0.6, "paddle": 0.8}
		Duo.State.WARD: w.todo = {"defy": 1.0}
		Duo.State.BACK: w.todo = {"cower": 1.0}
		_: w.todo = IDLE[turn]

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if not _live or _mid.distance_to(eye) > 4.0: return {}
	var f = duo.fish[0] if fwd.dot((duo.fish[0].pos - eye).normalized()) > fwd.dot((duo.fish[1].pos - eye).normalized()) else duo.fish[1]
	return {"id": "duo_%d" % f.i, "species": String(rec.species), "name": rec.label, "pos": f.pos, "radius": 0.06, "calm": 0.1 if f.state == Duo.State.BACK else 1.0, "doing": Duo.DOING[f.state]}

## Blockout shells 0.1.0 (blockout kit, crustacean thread, 27 Dec 2026): single small animals in a jointed shell (fish/shell_animal.gd), each on its own spot of wood or sand. A GameRoot plug, and things she can film.
## Record "shells": a file with a list of {species, body: "banded_shrimp" | "boxer_crab" | "cleaner_shrimp" | "harlequin_shrimp", label, seed, p, up: its spot in engine metres, face: the way it looks at rest, roam: m it goes from there, side: true = walks sideways, form: another body of the same kind ("eggs/": a mother who carries hers),
##   relief: the skin one sees under it (blockout/drawn_skin.gd)}. Written by tools/blockout/shells_place.gd.
## What it does: stands, now and then goes a little way and stands again. She comes near: it looks at her. She rushes near it: it draws back to the far side of its spot and waits until she is calm or gone.
extends Node3D

const Drawn := preload("res://blockout/drawn_skin.gd")
const BODIES := {"anemone_shrimp": "res://fish/anemone_shrimp.gd", "banded_shrimp": "res://fish/banded_shrimp.gd", "boxer_crab": "res://fish/boxer_crab.gd", "cleaner_shrimp": "res://fish/cleaner_shrimp.gd", "harlequin_shrimp": "res://fish/harlequin_shrimp.gd"}
const HALF := 5.0                         # m: from here on it lives every other tick, each in its turn (a step of it between two poses is under a pixel there)
const FAR := 9.0                          # m from her eye: under ten pixels there: not drawn, and it waits
const SEES := 2.2                         # m: it looks at her from here on
const SHY := 1.4                          # m: and draws back when she comes faster than RUSH within this
const RUSH := 1.6                         # m/s
const DOING := {"rest": "stands still", "walk": "goes a little way", "back": "has drawn back"}

class One:
	extends RefCounted
	var d: Dictionary; var body: ShellAnimal; var relief: Drawn.Relief; var rng := RandomNumberGenerator.new()
	var owed := 0.0                 # s since it last lived
	var _idle := 0.0                # s its mind has not been asked
	var turn_ := 0                  # whose turn it is among those close to her
	var mind: ShellMind = null      # its own movement (fish/shell_mind.gd), where the level asks for it
	var home: Vector3; var up: Vector3; var u: Vector3; var w: Vector3; var at := Vector2.ZERO; var goal := Vector2.ZERO; var face := 0.0; var turn := 0.0; var state := "rest"; var wait := 2.0; var pos := Vector3.ZERO; var lean := Vector3.UP; var _stood := Vector2.INF
	func start(q: Dictionary) -> void:
		d = q; home = Vector3(d.p[0], d.p[1], d.p[2]); up = Vector3(d.up[0], d.up[1], d.up[2]).normalized(); relief = Drawn.Relief.new(d.relief); rng.seed = int(d.seed) * 77 + 5
		var f := Vector3(d.face[0], d.face[1], d.face[2]); u = (f - up * f.dot(up)).normalized(); w = up.cross(u); pos = relief.at(home).p; wait = rng.randf_range(2.0, 6.0)
	func own_way(kind: String) -> void:
		if not ShellWays.in_levels or not body.move_as(kind, int(d.seed)): return
		mind = ShellMind.new(body, int(d.seed)); mind.roam = maxf(float(d.roam), 0.05); mind.leash = 0.85 * float(d.get("patch", 0.15)); mind.floor_at = func(p: Vector3) -> Vector3: return relief.at(p).p
		mind.up_at = func(p: Vector3) -> Vector3: return relief.at(p, 0.02).n.slerp(up, 0.5)
		mind.start(home, u)
	func live(dt: float, eye: Vector3, speed: float, light := false) -> void:
		_idle += dt
		if light and body.stands: mind.pose(dt, true); return      # (it stands: nothing to decide in the two or three ticks between its turns)
		mind.her = eye; mind.her_v = speed; mind.step(_idle); _idle = 0.0; mind.pose(dt, light); pos = mind.pos; state = "back" if mind._why == "fright" else "walk" if mind.vel.length() > 0.01 else "rest"
		at = Vector2((pos - home).dot(u), (pos - home).dot(w)); face = atan2(mind.face.dot(w), mind.face.dot(u)); body.feel("fright" if mind._why == "fright" else "her" if mind._why == "her" else "calm", 1.0, eye)
	func way(a: float) -> Vector3: return u * cos(a) + w * sin(a)
	## One tick of its mind: eye = hers, speed = how fast she goes
	func think(dt: float, eye: Vector3, speed: float) -> void:
		var off := eye.distance_to(pos); var roam := float(d.roam); wait -= dt
		if off < SHY and speed > RUSH:
			if state != "back":
				var away := pos - eye; var a := Vector2(away.dot(u), away.dot(w)); goal = (a.normalized() if a.length() > 0.01 else Vector2.LEFT) * roam; state = "back"
			wait = 5.0
		elif wait > 0.0 and not (state == "walk" and at.distance_to(goal) < 0.004): pass
		elif state == "rest":
			if off > 0.5: state = "walk"; goal = Vector2.from_angle(rng.randf() * TAU) * roam * sqrt(rng.randf()); wait = 12.0; turn = rng.randf_range(-0.7, 0.7)
		else: state = "rest"; wait = rng.randf_range(2.0, 5.0) if state == "back" else rng.randf_range(5.0, 16.0)
		if off < SEES and state != "walk": var e := eye - pos; turn = clampf(atan2(e.dot(w), e.dot(u)), -1.1, 1.1)
		if state != "rest":
			var step := goal - at; var v := body.top_speed() * (0.85 if state == "back" else 0.45)
			if step.length() > 0.004: at += step.limit_length(v * dt)
			if state == "walk" and not d.get("side", false) and step.length() > 0.01: turn = step.angle()      # a shrimp goes the way it looks, a crab sideways
		face += clampf(wrapf(turn - face, -PI, PI), -1.5 * dt, 1.5 * dt)
		if at != _stood: _stood = at; pos = relief.at(home + u * at.x + w * at.y).p; lean = relief.at(pos, 0.02).n.slerp(up, 0.5)      # (it asks the ground only when it has gone somewhere)
		if state == "back": body.feel("fright", 1.0, eye)
		elif off < SEES: body.feel("her", clampf((SEES - off) / 0.8, 0.0, 1.0), eye)
		else: body.feel("calm")

var ones: Array = []; var tick_ms := 0.0; var ticks := 0; var _eye := Vector3(0, 1e6, 0); var _game: Node = null; var _file := ""

func setup(file: String) -> void: _file = file; name = "Shells"
func _ready() -> void:
	add_to_group("observe_subjects")
	for q: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string(_file)) as Dictionary).shells:
		var o := One.new(); o.start(q); o.body = load(BODIES[q.body]).new(); add_child(o.body); o.body.top_level = true
		if not o.body.dress(String(q.get("form", "")), int(q.seed), float(q.get("size", 1.0))): push_warning("Shells: no body for " + String(q.body))
		o.body.ground = func(p: Vector3, _up: Vector3) -> Vector3: return o.relief.at(p).p
		o.body.eye_at = func() -> Vector3: return _eye
		o.own_way(q.body); ones.append(o)

var _first: One = null      # the nearest of those close to her
func plug_tick(dt: float, services) -> void:
	var t0 := Time.get_ticks_usec(); var a = services.actors.player()
	if _game == null:
		var n := get_parent()
		while n != null and n.get("girl") == null: n = n.get_parent()
		_game = n
	if a != null: _eye = _game.girl.eye_point() if _game != null else a.pos
	var many := 0; var first: One = null
	for o: One in ones: if o.mind != null and _eye.distance_to(o.home) < 1.8:
		o.turn_ = many; many += 1; if first == null or _eye.distance_to(o.home) + (0.05 if first == _first else 0.0) < _eye.distance_to(first.home): first = o
	_first = first; if many == 2: for o: One in ones: o.turn_ = 0 if o == first else 1      # (of two, the nearer has every second tick, the other every fourth)
	for i in ones.size():
		var o: One = ones[i]; var off := _eye.distance_to(o.home); o.body.visible = off < FAR
		if not o.body.visible or o.body.skel == null: continue
		if o.mind != null:
			o.owed += dt; if off > HALF and (ticks + i) % (4 if o.body.seen_from > ShellAnimal.STILL_M and o.mind.vel.length_squared() < 1e-8 and o.mind.flip_t < 0.0 and o.body.on_soft == false else 2): continue      # (one that stands that far off keeps still: it is asked half as often)
			o.body.turns = maxi(many, 1) if off < 1.8 else 1; o.live(o.owed, _eye, a.pace if a != null else 0.0, off < 1.8 and many > 1 and (ticks + o.turn_) % (2 if many == 2 and o == first else 4) != 0); o.owed = 0.0; continue      # (those close to her take turns with the whole of it)
		o.think(dt, _eye, a.pace if a != null else 0.0); o.body.pose(o.pos, o.way(o.face), o.lean, dt)
	tick_ms += (Time.get_ticks_usec() - t0) / 1000.0; ticks += 1

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best: One = null; var k := -1.0
	for o: One in ones:
		if o.pos.distance_to(eye) > 4.0 or o.body.skel == null: continue
		var c := fwd.dot((o.pos - eye).normalized()); if c > k: k = c; best = o
	if best == null: return {}
	return {"id": "shell_%d" % ones.find(best), "species": String(best.d.species), "name": best.d.label, "pos": best.pos, "radius": 0.06, "calm": 0.1 if best.state == "back" else 1.0, "doing": DOING[best.state]}

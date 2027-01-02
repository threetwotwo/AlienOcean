## Atlas as a plug of the game 0.1.0 (companions thread, 26 Dec 2026): he keeps the girl company in the place whose record says "companion": "atlas" (AO_ATLAS=1: in any place, for tests).
## What he turns to = what she could film (group "observe_subjects"); what he studies from close by = things of a place that stand still (study_spot() -> {pos, r}).
extends Node3D
const Atlas := preload("res://adapters/godot/atlas.gd")
const Light := preload("res://adapters/godot/atlas_light.gd")
const LOOKS := 6                  # ticks between two looks round for what is worth seeing
const HULL := 2.45                # m: the ball round the small sub's drawn body
var atlas: Atlas = null; var ticks := 0; var finds: Array = []; var yaw := 0.0; var last := Vector3.INF; var move := Vector3.ZERO
var _game: Node = null

static func wanted(rec: Dictionary) -> bool: return String(rec.get("companion", "")) == "atlas" or OS.get_environment("AO_ATLAS") == "1"

func _init() -> void: name = "AtlasPlug"; process_priority = 11; add_to_group("companions")      # (after his body is posed: the light starts at his eye)

## His body is made while the place loads (three bodies and his painted skin, a fifth of a second in the cloud), not in his first tick, where the game stood still for it. He is seen from that tick on.
var begun := false
func plug_ready(_services) -> void:
	if atlas == null: atlas = Atlas.new(); atlas.visible = false; add_child(atlas)

## the ways that lead through this place, from its record
var _way_list = null
func _ways() -> Array:
	if _way_list == null:
		_way_list = []; var rec = _game.get("kit_level")
		if rec is Dictionary: for w: Array in rec.get("ways", {}).values(): var l := PackedVector3Array(); for p: Array in w: l.append(Vector3(float(p[0]), float(p[2]) + LagoonWaterField.SURFACE_Y, -float(p[1]))); _way_list.append(l)
	return _way_list

func _her(dt: float) -> Dictionary:
	var v: Vector3 = _game.girl.velocity(); var c = _game.cam; var l: Vector3 = -c.global_basis.z if c != null else v.normalized()
	if Vector2(v.x, v.z).length() > 0.3: yaw = lerp_angle(yaw, atan2(-v.x, -v.z), 0.05)
	var p: Vector3 = _game.girl.centre()      # when she turns round on the spot her body stands still but her middle swings at 1.5 m/s
	move = move.lerp((p - last) / dt, 1.0 - exp(-dt / 0.06)) if last.distance_to(p) < 1.0 else v; last = p
	var kit = _game.get_parent().get("kit"); var a = _game.girl.body.motor.act; var others := []
	for s in get_tree().get_nodes_in_group("vessels"):
		s.set("atlas", atlas)      # he is the ship's eyes
		if a.kind == "aboard" and a.aboard.vessel == s: var y: float = s.frame().basis.get_euler().y; yaw = y; return {"pos": s.frame().origin, "vel": s.velocity, "yaw": y, "look": -s.frame().basis.z, "busy": true, "hull": HULL}
		if s.frame().origin.distance_to(p) < 25.0: others.append({"pos": s.frame().origin, "vel": s.velocity, "r": HULL})
	var night: float = smoothstep(Plankton.DARK, Plankton.DARK * 0.25, float(_game.world_root.state.get("total", 1e4))) if _game.get("world_root") != null else 0.0
	return {"night": night, "ways": _ways() if night > 0.0 else [], "others": others, "pos": p, "vel": v, "move": move, "yaw": yaw, "look": l, "cam": c.global_position if c != null else null, "edge": tan(deg_to_rad(c.fov) * 0.5) * _game.get_viewport().get_visible_rect().size.aspect() if c != null else 0.0, "busy": kit != null and (kit.want_up or kit.holding != null)}

var slowest_us := 0; var used_us := 0                  # what he has cost so far, for the garden's test (G11)
func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); _tick(dt, services); u = Time.get_ticks_usec() - u; used_us += u; slowest_us = maxi(slowest_us, u)

func _tick(dt: float, services) -> void:
	if _game == null:
		_game = get_parent()
		while _game != null and _game.get("girl") == null: _game = _game.get_parent()
		if _game == null: return
	if not begun: begun = true; plug_ready(services); yaw = _game.girl.body.motor.swimmer.yaw; atlas.start(_her(dt)); atlas.visible = true; _in_glow()
	var her := _her(dt); ticks += 1; var pad := _pad()
	if ticks % LOOKS == 1: _look_round(her)
	var p: Vector3 = atlas.flight.pos
	atlas.tick(dt, her, services.world, services.water_y(p.x, p.z), _current(p, services), finds, pad, _new_one()); _calls()
	_hold_still()

## By night his pale coat takes the light of the glow he stirs up. The glow's own lamps (plankton_lamps.gd) leave every swimmer out, so that it stays a dark shape; he leads then, and where no sky reaches down (the Canyons) he was
## a black hole in his own trail, without ears. A small lamp of the glow's blue in the torn water behind him, for him alone: it reaches .9 m, and she is never that near to it.
static var GLOW_LM := 12.0; const GLOW_AT := Vector3(0, 0.35, 0.62); const GLOW_FULL := 2.2      # lumens; where it stands, as he faces; m/s at which all of it is there
var glow_lamp: RoundLamp = null
func _in_glow() -> void:
	if _game.get("plankton") == null: return
	glow_lamp = RoundLamp.new(); glow_lamp.light_color = PlanktonLamps.HUE; glow_lamp.light_specular = 0.35; glow_lamp.omni_range = 0.9; glow_lamp.top_level = true; glow_lamp.visible = false; glow_lamp.light_intensity_lumens = 0.0; glow_lamp.light_cull_mask = Atlas.OWN | 1 << (SeaFloorMap.MOVER_LAYER - 1); add_child(glow_lamp)
func _glow_on(dt: float) -> void:
	if glow_lamp == null: return
	var sea = _game.plankton; var want: float = smoothstep(0.35, GLOW_FULL, atlas.flight.vel.length()) * GLOW_LM if is_instance_valid(sea) and sea.awake > 0.0 and atlas.visible else 0.0
	glow_lamp.light_intensity_lumens = lerpf(want, glow_lamp.light_intensity_lumens, exp(-dt / 0.3)); glow_lamp.visible = glow_lamp.light_intensity_lumens > GLOW_LM * 0.01; glow_lamp.global_position = atlas.global_transform * GLOW_AT

## She has filmed something he may not know yet (field_kit.gd): true = he takes it from here, and no line of text is needed.
func met(s: Dictionary) -> bool:
	for n in get_tree().get_nodes_in_group("observe_subjects"):
		if String(n.name) == String(s.id) and n.has_method("atlas_one") and n.atlas_one("", s.get("pos", Vector3.ZERO)).is_empty(): return false      # a group of which he can't have one
	return atlas != null and begun and atlas.meets.met(s.species, s.id, float(s.get("radius", 0.1)) * 1.7)

## The animal he is after, as it is now. Asked from right above where it was last, looking down: of a whole school the scene then answers with that very one.
var _of: Node = null
func _new_one() -> Dictionary:
	var q: Dictionary = atlas.meets.wants()
	if q.is_empty(): _of = null; return {}
	if q.at.is_finite() and is_instance_valid(_of):
		var s: Dictionary = _of.atlas_one(q.id, q.at) if _of.has_method("atlas_one") else _of.observe_subject(q.at + Vector3.UP * 0.6, Vector3.DOWN); return _as_fish(s) if s.get("id", "") == q.id else {}
	if atlas.meets._wait > 0.0: return {}
	var best := {}; var far := INF; var p: Vector3 = atlas.flight.pos
	for n in get_tree().get_nodes_in_group("observe_subjects"):      # any calm one of its kind will do
		for way: Vector3 in [_game.girl.eye_point().direction_to(p), -_game.cam.global_basis.z if _game.cam != null else Vector3.FORWARD]:
			var s: Dictionary = n.observe_subject(_game.girl.eye_point(), way)
			if s.get("species", "") == q.species and n.has_method("atlas_one"): s = n.atlas_one("", p)      # of a group: the one nearest to him
			if s.get("species", "") == q.species and s.get("calm", 0.0) > 0.5 and s.pos.distance_to(p) < far: far = s.pos.distance_to(p); best = s; _of = n
	if not best.is_empty() and _of.has_method("broadside"): best.head = _of.broadside(best.id); best.side = true      # (how it will hang while he looks at it)
	return _as_fish(best)
## An animal that can hold still for him is asked to, until he knows it.
var _asked: Node = null
func _hold_still() -> void:
	var on: bool = atlas.meets.busy() and not atlas.meets.done and is_instance_valid(_of) and _of.has_method("study")
	if on: _of.study(atlas.meets.id)
	elif _asked != null and is_instance_valid(_asked): _asked.study("")
	_asked = _of if on else null

## the animal he is at now, for the light that is cast on it (atlas_light.gd): the scene's node and its number in there; [] = none
func fish_of() -> Array: return [_of, int(atlas.meets.id.get_slice("_", atlas.meets.id.get_slice_count("_") - 1))] if atlas.meets.busy() and is_instance_valid(_of) else []

## The light of his scan, every drawn frame: it begins when he notices the animal and dies away by itself when he breaks off.
var light: Light = null
func _process(dt: float) -> void:
	_glow_on(dt)
	if atlas == null or not begun: return
	var k = atlas.meets
	if k.find != null and k.find != _lit:
		_lit = k.find; var q := fish_of(); var school = q[0].get("school") if not q.is_empty() else null
		if light == null and (school != null or not q.is_empty() and q[0].has_method("atlas_body")): light = Light.new(); add_child(light)
		if school != null: light.begin(school, q[1])
		elif not q.is_empty() and q[0].has_method("atlas_body"): var b: Dictionary = q[0].atlas_body(); light.begin_body(b.mesh, b.turn, q[1])
	if _game.cam != null and _game.cam.get("lean_at") != null: _game.cam.lean_at = _to_see(k)
	if light == null or light.level <= 0.0: return
	if k.find == null: light.stop()
	light.step(dt, _lit, atlas.eye_drawn(), k.fish(), _game.girl.eye_point())
	if light.level <= 0.0: _lit = null
## what is worth seeing now: the animal with him beside it, then the fish of light (camera_rig.gd lean_at)
func _to_see(k) -> Vector3:
	if k.find == null or k.find.beat < k.find.TELL: return Vector3.INF
	var show: bool = k.find.beat == k.find.SHOW and k.find.t > 0.1      # (at once: he is on his way there, and the view goes with him)
	var p: Vector3 = k.find.cast_at if show else k.fish().get("pos", Vector3.INF)
	return p.lerp(atlas.flight.pos, 0.5 if k.find.beat == k.find.JOY else 0.28) if p.is_finite() else Vector3.INF
var _lit = null                  # the find the light belongs to

## head and long: from the scene where it says so, else guessed from the size it is filmed with
static func _as_fish(s: Dictionary) -> Dictionary:
	if s.is_empty(): return s
	if not s.has("long"): s.long = float(s.radius) * 1.7
	if not s.has("head"): s.head = Vector3.RIGHT
	return s

## The water moves him as it moves her
## (asked every fourth tick and followed softly: a place's current hardly changes in between, and in the Canyons the question cost a fifth of all he costs)
var _cur := Vector3.ZERO; var _cur_to := Vector3.ZERO
func _current(p: Vector3, services) -> Vector3:
	if ticks % 4 == 2 or ticks < 3: _cur_to = _current_at(p, services)
	_cur = _cur_to if ticks < 3 else _cur.lerp(_cur_to, 0.25); return _cur
func _current_at(p: Vector3, services) -> Vector3:
	var w = services.water; return w.current(p, _game.clock.t) if w != null and w.has_method("current") and w.level > -999.0 else Vector3.ZERO

## the lid he may come down on: of the ship she sits in, and of the one he is still on when she has left it
func _pad() -> Dictionary:
	var a = _game.girl.body.motor.act; var s = a.aboard.vessel if a.kind == "aboard" else null
	if s != null and s.has_method("pad") and (atlas.perch == "away" or not is_instance_valid(atlas.ship)): atlas.ship = s
	if not is_instance_valid(atlas.ship): atlas.ship = null; return {}
	if s != atlas.ship and atlas.perch == "away": return {}
	var p: Dictionary = atlas.ship.pad().duplicate(); p.wants = p.get("wants", false) and s == atlas.ship and a.phase != "leave"; return p

## He is worth a look of hers (adapters/godot/brain_senses.gd): more so when he holds something up for her; and when he does, or finds something, she hears him.
func _enter_tree() -> void: add_to_group("her_sights")
func sights_move() -> bool: return true
func sights() -> Array:
	if atlas == null or not atlas.visible: return []
	return [{"id": "kora_01", "kind": "kora", "label": "Atlas", "pos": atlas.flight.pos, "r": 0.25, "near": 16.0, "moves": true, "want": 1.0 if atlas.mind.state == Atlas.Mind.SHOW else 0.6}]
var _did := 0
func _calls() -> void:
	var s: int = atlas.mind.state; if s == _did: return
	_did = s; if s == Atlas.Mind.SHOW: get_tree().call_group("her_ears", "hear", "kora_chirp", atlas.flight.pos, 0.85)
	elif s == Atlas.Mind.WORK: get_tree().call_group("her_ears", "hear", "kora_chirp", atlas.flight.pos, 0.62)

func _look_round(her: Dictionary) -> void:
	finds = []; var eye: Vector3 = atlas.flight.pos; var f: Vector3 = her.vel.normalized() if her.vel.length() > 0.3 else her.look
	for n in get_tree().get_nodes_in_group("observe_subjects"):
		var s: Dictionary = n.observe_subject(eye, f)
		if s.has("pos"): finds.append({"id": "%s %s" % [n.name, s.get("label", "")], "pos": s.pos, "study": false, "calls": s.get("calls", 0.0), "species": s.get("species", ""), "new": s.get("species", "") != "" and not atlas.meets.known.has(s.species)})      # calls = m: it happens now, noticed from so far
		if n.has_method("study_spot"): var q: Dictionary = n.study_spot(); finds.append({"id": "%s, close" % n.name, "pos": q.pos, "r": q.r, "study": true})

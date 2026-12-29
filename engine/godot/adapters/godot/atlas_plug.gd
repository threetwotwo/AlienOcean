## Atlas as a plug of the game 0.1.0 (companions thread, 26 Dec 2026): he keeps the girl company in the place whose record says "companion": "atlas" (AO_ATLAS=1: in any place, for tests).
## What he turns to = what she could film (group "observe_subjects"); what he studies from close by = things of a place that stand still (study_spot() -> {pos, r}).
extends Node3D
const Atlas := preload("res://adapters/godot/atlas.gd")
const LOOKS := 6                  # ticks between two looks round for what is worth seeing
const HULL := 2.45                # m: the ball round the small sub's drawn body
var atlas: Atlas = null; var ticks := 0; var finds: Array = []; var yaw := 0.0; var last := Vector3.INF; var move := Vector3.ZERO
var _game: Node = null

static func wanted(rec: Dictionary) -> bool: return String(rec.get("companion", "")) == "atlas" or OS.get_environment("AO_ATLAS") == "1"

func _init() -> void: name = "AtlasPlug"

## His body is made while the place loads (three bodies and his painted skin, a fifth of a second in the cloud), not in his first tick, where the game stood still for it. He is seen from that tick on.
var begun := false
func plug_ready(_services) -> void:
	if atlas == null: atlas = Atlas.new(); atlas.visible = false; add_child(atlas)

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
	return {"others": others, "pos": p, "vel": v, "move": move, "yaw": yaw, "look": l, "cam": c.global_position if c != null else null, "busy": kit != null and (kit.want_up or kit.holding != null)}

var slowest_us := 0; var used_us := 0                  # what he has cost so far, for the garden's test (G11)
func plug_tick(dt: float, services) -> void:
	var u := Time.get_ticks_usec(); _tick(dt, services); u = Time.get_ticks_usec() - u; used_us += u; slowest_us = maxi(slowest_us, u)

func _tick(dt: float, services) -> void:
	if _game == null:
		_game = get_parent()
		while _game != null and _game.get("girl") == null: _game = _game.get_parent()
		if _game == null: return
	if not begun: begun = true; plug_ready(services); yaw = _game.girl.body.motor.swimmer.yaw; atlas.start(_her(dt)); atlas.visible = true
	var her := _her(dt); ticks += 1; var pad := _pad()
	if ticks % LOOKS == 1: _look_round(her)
	var p: Vector3 = atlas.flight.pos
	atlas.tick(dt, her, services.world, services.water_y(p.x, p.z), Vector3.ZERO, finds, pad); _calls()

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
		if s.has("pos"): finds.append({"id": "%s %s" % [n.name, s.get("label", "")], "pos": s.pos, "study": false, "calls": s.get("calls", 0.0)})      # calls = m: it happens now, noticed from so far
		if n.has_method("study_spot"): var q: Dictionary = n.study_spot(); finds.append({"id": "%s, close" % n.name, "pos": q.pos, "r": q.r, "study": true})

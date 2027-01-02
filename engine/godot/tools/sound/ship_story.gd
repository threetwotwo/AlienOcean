## The ship's sound on film 1.0.0 (29 Dec 2026, sound thread): 48 s that hold every sound of the ship and of Atlas on it. She calls it to her, climbs in, it starts up, she drives off over the garden, turns, boosts, dives, lets the sonar
## go, looks through her own eyes, throws the lamps, calls Atlas to his dock, keeps the quiet watch, stops, climbs out.
## Sound only:  AO_SOUND=1 AO_SOUND_TRACK=/tmp/s.track AO_GIRL_BODY=girl godot --headless --fixed-fps 10 --path . --script res://tools/sound/ship_story.gd        (AO_SHIP_AT=x,y,z,deg  TO=s)
## SAND=1: over plain sand with a few stones, in the game itself but without the garden (the garden with pictures needs 13 GB; this is drawn in 6). DEEP=m the sand lies lower than usual (default 9)
## The film: without --headless, with OUT=dir FROM= TO= EVERY=2 W=960 HH=540, as tools/sub_film.gd; then tools/sound/play_track.sh for its sound.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var g: GameRoot; var v: VesselRig; var t := 0.0; var sat := -1.0; var placed := false; var n := 0; var frame := 0; var did := {}; var wake := -1.0; var names: Array = []; var said_ := 0
var out := _env("OUT", ""); var to_ := float(_env("TO", "50")); var from_ := float(_env("FROM", "0")); var every := int(_env("EVERY", "2"))
## seconds after she sat down: what she does then
const PLAN := {6.0: "sonar", 13.0: "eyes", 15.0: "lamps", 16.5: "call", 24.0: "watch", 29.0: "watch", 31.5: "call", 33.5: "out_eyes", 35.0: "leave"}
## the start-up, for a ship whose own clock is not there yet: [s, name]
const WAKE := [[0.0, "relay"], [0.3, "engine_l"], [0.6, "engine_r"], [1.0, "screen_l"], [1.4, "screen_r"], [1.9, "lines"], [2.0, "bar"], [2.12, "bar"], [2.24, "bar"], [2.36, "bar"], [2.48, "bar"], [2.7, "ready"]]
class Woken extends "res://adapters/godot/ship_ear.gd":
	var names_: Array = []
	func _woke(v) -> Array: return super._woke(v) if v.get("wake_did") != null else names_

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); if out != "": DirAccess.make_dir_recursive_absolute(out)
	if _env("SAND", "") != "":
		g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = AT + Vector3(2.6, -3.0, -4.2); g.spawn_swim = true; g.start_hour = float(_env("HOUR", "11")); g.schools = []; g.tide_on = false; root.add_child(g); return
	g = preload("res://adapters/godot/kit_play.gd").make_game(_env("PLACE", "res://sandboxes/calm_garden/profile.json")); g.input_source = _inp; root.add_child(g)

const AT := Vector3(110, 0, 110)      # away from the lagoon's own ground
const STONES := [[-9, -13, 4.5, 3.4], [-4, -24, 3.0, 5.5], [8, -17, 3.6, 2.6], [15, -28, 6.0, 5.0], [-17, -30, 6.5, 6.4], [22, -12, 4.0, 3.0], [-20, -8, 3.5, 2.2], [-28, -44, 7.0, 6.0], [-40, -20, 5.0, 6.5], [4, -52, 6.0, 5.0], [-52, -40, 7.0, 5.0], [-34, 4, 5.0, 3.5]]      # x, z from the ship, half width, height
func _sand() -> void:
	var deep := float(_env("DEEP", "9")); var f = g.lagoon.find_child("StandInFloor", true, false); if f != null: f.position.y = -deep
	g.world_root.floor_y = -deep; v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), AT + Vector3(0, -2.2, 0)); g.add_child(v); g.register_plug(v); var at_ = preload("res://adapters/godot/atlas_plug.gd").new(); g.add_child(at_); g.register_plug(at_)
	for q in STONES:
		var b := StaticBody3D.new(); var sh := CollisionShape3D.new(); var sp := SphereMesh.new(); sp.radius = q[2]; sp.height = q[2] * 2.0; sh.shape = sp.create_convex_shape(); b.add_child(sh); var mi := MeshInstance3D.new(); mi.mesh = sp; var mt := ShaderMaterial.new(); mt.shader = load("res://look/painted_shell.gdshader"); mt.set_shader_parameter("plain", Color("8d8573")); mi.material_override = mt; b.add_child(mi)
		g.add_child(b); b.global_position = AT + Vector3(q[0], -deep, q[1]); sh.scale = Vector3(1, q[3] / q[2], 1); mi.scale = sh.scale

func _inp(_t: float):
	var k = Packet.new(); if v == null: return k
	var a = g.girl.body.motor.act; k.board_pressed = (sat < 0.0 and a.kind != "aboard" and int(t * 60.0) % 60 == 59) or (did.has("leave") and not did.has("left"))
	if did.has("leave"): did["left"] = true
	if a.kind == "aboard" and a.phase == "seated" and sat < 0.0: sat = t; wake = 0.0; print("STORY seated at %.1f s" % sat)
	if sat < 0.0: return k
	var s := t - sat
	if s > 3.4 and s < 12.0: k.move = Vector2(0, 1)
	if s > 4.4 and s < 7.0: k.look = Vector2(-0.45, 0.0)
	if s > 7.6 and s < 10.2: k.thrust = 1.0
	if s > 10.4 and s < 12.4: k.descend = true; k.descend_amount = 1.0; k.look = Vector2(0, -0.12)
	if s > 13.6 and s < 23.0: k.move = Vector2(0, 0.6); k.look = Vector2(0.28 * sin((s - 13.6) * 0.7), 0.07 if s < 15.5 else 0.0)
	if s > 24.6 and s < 28.0: k.move = Vector2(0, 0.5)
	if s > 29.4 and s < 31.0: k.move = Vector2(0, -1.0)      # astern: she stops it
	return k

func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done: return false
	if not placed:
		placed = true; if _env("SAND", "") != "": _sand()
		v = get_nodes_in_group("vessels")[0]; var q := _env("AO_SHIP_AT", "").split_floats(",")
		if q.size() == 4: v.sub.set_pose(Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1]), deg_to_rad(-q[3])); v._last = v.sub.pos; v._x0 = v.frame(); v._x1 = v._x0; v._place()
		var f: Transform3D = v.frame(); g.girl.spawn(f * Vector3(2.6, -1.6, -4.2), true); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw + PI; g.girl.body.motor.swimmer.yaw = v.sub.yaw + PI
		for q2 in root.find_children("*", "GameSound", true, false):
			var e = Woken.new(); e.ships = q2.ear.ship.ships; q2.ear.ship = e
			if not e.ships.has(v): e.ships.append(v)
	names.clear()
	if wake >= 0.0:
		for q: Array in WAKE: if q[0] >= wake and q[0] < wake + dt: names.append(q[1])
		wake += dt
	for q2 in root.find_children("*", "GameSound", true, false): if q2.ear.ship is Woken: q2.ear.ship.names_ = names.duplicate()
	if sat >= 0.0:
		for at: float in PLAN:
			var what: String = PLAN[at]; var id := "%s %.1f" % [what, at]
			if t - sat < at or did.has(id): continue
			match what:
				"eyes": g.cam.request("first_person"); did[id] = true
				"out_eyes": g.cam.request("behind" if false else "follow"); did[id] = true
				"leave": did["leave"] = true; did[id] = true
				_: if v.reach(what) or t - sat > at + 2.0: did[id] = true
	if _env("SAY", "") != "" and int(t) != said_: said_ = int(t); print("t %d  %s %s  ship %s  %.1f m/s  atlas %s  shot %s  her %s, %.1f m from the door" % [said_, g.girl.body.motor.act.kind, str(g.girl.body.motor.act.phase) if g.girl.body.motor.act.kind == "aboard" else "", v.sub.pos.snapped(Vector3.ONE * 0.1), v.velocity.length(), v._perch(), g.cam.shot, g.girl.body.motor.swimmer.pos.snapped(Vector3.ONE * 0.1), g.girl.body.motor.swimmer.pos.distance_to(v.board_target().pos)])
	t += dt
	if t > to_ and out == "": quit(); return true
	return false

func _process(_d: float) -> bool:
	if out == "" or v == null: return false
	frame += 1; RenderingServer.render_loop_enabled = t > from_ - 0.7 or frame % 12 == 0      # (now and then all the same: what is not drawn piles up)
	if t >= from_ and frame % every == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92); n += 1
	if t >= to_: print("STORY film ", n, " pictures"); quit(); return true
	return false

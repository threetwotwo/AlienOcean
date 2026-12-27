## The small sub in the calm garden (thread "Design and build the ships", 26 Dec 2026): it waits beside the way out; she climbs in, drives to the Canyons door, gets out and swims through.
## S1 it stands free of rock and coral, off the way, with room to climb in   S2 not seen from the garden's own views, from its last ledge clear of the first rock of the way, which is her goal there, and no more than a tenth of the picture wide   S3 she sits within 14 s   S4 the hull stays out of rock and coral on the drive
## S5 it stops 8 to 14 m before the door, softly (never harder than 6 m/s2 there), and the door stays shut   S6 she gets out and the door opens for her
## S7 Atlas, who comes with her, never flies into the hull, and she sees him ahead as she drives
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_sub_garden.gd [-- --fault door]      door: the sub does not know the doors; must fail. Needs assets/world/calm_garden, assets/vessel
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const Play := preload("res://adapters/godot/kit_play.gd")
const VIEWS := {"start": [-32.3, -52.1, -9.4], "half way in": [-10.1, -29.5, -10.2], "domes": [0.0, -4.0, -8.0]}
const LEDGE := [3.3, 20.7, -7.4]      # the last ledge, where the way out opens before her: from here the sub may be seen, off to the left, as something to swim to
const ROCK := [53.0, 21.5, -6.5]      # the first of the big rocks on the way out (sandboxes/calm_garden/way_out.json)
const LANE := [[34.5, 38.0, -5.5], [40.5, 40.2, -3.6], [57.0, 40.2, -3.2], [66.0, 48.5, -3.2], [80.2, 48.5, -3.2], [83.2, 51.5, -3.2], [97.5, 51.5, -3.4]]      # how a sub drives to the door since rock stands in the straight line (27 Dec 2026): over the cliff and over the arch, 3.4 m free all round; she swims below
var leg := 0
var g: GameRoot; var v; var t := 0.0; var phase := "wait"; var fails := 0; var sat := -1.0; var deep := 0.0; var hard := 0.0; var still := 0.0; var went := ""; var early := false; var near := INF; var v0 := Vector3.ZERO; var went_through := 0.0; var press := false
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func at(p: Array) -> Vector3: return Vector3(p[0], p[2] + LagoonWaterField.SURFACE_Y, -p[1])

func _initialize() -> void:
	g = Play.make_game("res://sandboxes/calm_garden/profile.json"); g.input_source = _inp; g.bubbles_on = false; root.add_child(g)
	if not g.ready_done: await g.ready
	v = g.get_tree().get_nodes_in_group("vessels")[0]
	if "door" in OS.get_cmdline_user_args(): v.doors = []
	for n in g.level.plugs: if n.has_signal("passed"): n.passed.connect(func(to: String) -> void: went = to; early = phase == "drive")
	var b = g.girl.body.motor.swimmer; var from: Vector3 = v.frame() * Vector3(-3.6, -0.3, 2.5); b.set_pose(from, 0.0, 0.0); g.girl.body.global_position = from - Vector3(0, 0.42, 0)
	g.ticked.connect(_after)

func _inp(_t: float):
	var k = Packet.new(); var a = g.girl.body.motor.act; var s = g.girl.body.motor.swimmer
	if v == null: return k
	var door: Vector3 = v.sub.pos if phase == "wait" else g.level.plugs.filter(func(n): return n is PlaceDoor)[0].at
	if phase == "drive" and leg < LANE.size():
		var a_: Vector3 = at(LANE[leg]); if Vector2(a_.x - v.sub.pos.x, a_.z - v.sub.pos.z).length() < 4.0: leg += 1
		if leg < LANE.size(): door = at(LANE[leg])
	var to: Vector3 = door - s.pos; var err := wrapf(atan2(-to.x, -to.z) - s.target_yaw, -PI, PI); var up: float = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.7) - s.target_pitch
	if phase == "drive" or phase == "swim": k.look = Vector2(clampf(-err * 2.0, -1.2, 1.2), clampf(up * 2.0, -0.8, 0.8)); k.move = Vector2(0, 1) if absf(err) < 0.8 else Vector2.ZERO
	if press: k.board_pressed = true; press = false
	return k

func _after(_n: int) -> void:
	var dt := 1.0 / 60.0; t += dt; var a = g.girl.body.motor.act; var f: Transform3D = v.frame(); var d = g.level.plugs.filter(func(n): return n is PlaceDoor)[0]
	for q in v.rec.hull_balls:
		var c: Vector3 = f * Vector3(q[0], q[1], q[2]); var h: Dictionary = v._wq.nearest_surface(c, q[3]); if not h.is_empty(): deep = maxf(deep, float(q[3]) - (c - h.point).dot(h.normal))
	var al = v.atlas
	if al != null and t > 1.5:
		for q in v.rec.hull_balls: gap = minf(gap, al.flight.pos.distance_to(f * Vector3(q[0], q[1], q[2])) - float(q[3]))
		if phase == "drive" and v.sub.vel.length() > 2.0: runs += 1; seen_ += int((f.basis.inverse() * (al.flight.pos - f.origin)).normalized().z < -0.707)
	if phase == "wait" and t > 3.0:
		var way := INF; for q in g.kit_level.ways.out: way = minf(way, Vector2(at(q).x - v.sub.pos.x, at(q).z - v.sub.pos.z).length() - 0.0)
		ok(deep < 0.02 and v.room_below() > 1.5, "S1 it waits free of everything (%.0f mm in rock), %.1f m of room under the ring, %.1f m from the way's marks" % [deep * 1e3, v.room_below(), way]); ok(way > 5.0, "S1 off the way")
		var sp := g.get_world_3d().direct_space_state
		for k in VIEWS:
			var seen := 0
			for p in [Vector3(0, 1.3, 0), Vector3(-1.8, -0.5, 0), Vector3(1.8, -0.5, 0), Vector3(0, -0.5, 1.7), Vector3(0, 0, -1.2)]:
				var r := PhysicsRayQueryParameters3D.create(at(VIEWS[k]), f * p, 1, v._wq.exclude); seen += int(sp.intersect_ray(r).is_empty())
			ok(seen == 0 or at(VIEWS[k]).distance_to(f.origin) > 75.0, "S2 from %s: %d of 5 points in line, %.0f m away" % [k, seen, at(VIEWS[k]).distance_to(f.origin)])
		var see: Vector3 = f.origin - at(LEDGE); var goal: Vector3 = at(ROCK) - at(LEDGE); see.y = 0.0; goal.y = 0.0; var aside := rad_to_deg(see.angle_to(goal)); var wide := 3.9 / (2.0 * see.length() * tan(deg_to_rad(37.0)) * 16.0 / 9.0)
		ok(aside > 20.0 and wide < 0.1, "S2 from the last ledge it lies %.0f degrees beside the first rock and is %.0f %% of the picture wide, %.0f m away" % [aside, wide * 100.0, see.length()]); phase = "board"; press = true; sat = t
	elif phase == "board" and a.kind == "aboard" and a.phase == "seated": ok(t - sat < 14.0, "S3 she sits after %.1f s" % (t - sat)); phase = "drive"; deep = 0.0
	elif phase == "drive":
		var far: float = v.sub.pos.distance_to(d.at) - d.r; near = minf(near, far); var acc: float = (v.sub.vel - v0).length() / dt
		if far < 25.0: hard = maxf(hard, acc)
		still = still + dt if v.sub.vel.length() < 0.35 and far < 40.0 else 0.0
		if still > 2.0 or went != "" or t > 90.0:
			ok(deep < 0.10, "S4 on the drive at most %.0f mm in rock or coral" % (deep * 1e3)); ok(near > 8.0 and near < 14.0 and hard < 6.0, "S5 it stopped %.1f m before the door after %.0f s, at most %.1f m/s2" % [near, t, hard]); ok(went == "", "S5 the door stayed shut")
			phase = "out"; press = true; went_through = t
	elif phase == "out" and a.kind == "": phase = "swim"
	elif phase == "swim" and went != "": ok(not early, "S6 out of the sub, and the door opened for her after %.0f s" % (t - went_through)); _end(); return
	v0 = v.sub.vel
	if t > 150.0: ok(false, "stuck in '%s' at %s, sub at %s (%s)" % [phase, g.girl.body.motor.swimmer.pos, v.sub.pos, a.refused]); _end()
var gap := INF; var runs := 0; var seen_ := 0
func _end() -> void:
	if v.atlas != null: ok(gap > 0.36 and seen_ > 0.8 * runs, "S7 Atlas: %.2f m of water between his middle and the hull at least, before her %.0f %% of the drive" % [gap, 100.0 * seen_ / maxi(runs, 1)])
	else: print("no Atlas here")
	g.ticked.disconnect(_after); print("SUB GARDEN ", fails, " failed"); quit(1 if fails else 0)

## Test level stress (girl body thread, 28 Nov 2026). Gary 16:55Z: "can you do stress test on the actual test level? for player
## controls/camera? really cover the cases in which things usually break. usually near walls/floors. watch the feet and other
## body parts ... no clipping no jitter no broken anatomy."
##
## The real game: TestLevel on GameRoot with the lagoon pieces, the key-frame dressing (arch, bommies, coral heads, grass) and
## the sea, ticked by GameRoot itself in its tick order (clock -> input -> player -> ... -> camera). Only the pad is scripted:
## GameRoot.input_source returns an InputPacket per tick, the same packet InputReader fills from a DualSense (stick, look
## rate, R2, L2, Cross), so steering goes through the camera exactly as in play. Every tick the drawn pose and the camera are
## graded with the body stress checks (tests/test_body_stress.gd: J1..J64 and the jitter detector J11) plus the camera:
##   J70 camera in rock   the camera (a 12 cm sphere: the near plane and a margin) is never inside rock
##   J71 camera blocked   rock never stands between her head and the camera for more than 0.25 s (the view is cut off)
##   J72 camera jitter    camera position and look direction pass the J11 jitter detector (reported as J11 'camera')
##   J73 speed            her speed through the water stays at or under the swim speed the case's input asks for
## Needs the lagoon assets (assets.lock.json; the cloud copies them from the project files).
## Run: godot --headless --path . -s tests/test_level_stress.gd -- [--tick 60] [--only TL3] [--out f.json]
extends "res://tests/test_body_stress.gd"

const CAM_R := 0.12
const CAM_BLOCK_MAX := 0.25

class LevelWater:
	## the game's water seen in case time (the checks read water_y at case t; the game runs on clock t)
	var w
	var t0 := 0.0
	var level := 0.0
	func water_y(x: float, z: float, tt: float) -> float: return w.water_y(x, z, tt + t0)

var lvl = null
var loading := false
var t_case0 := 0.0
var last_tick := -1
var lwater := LevelWater.new()

func _lk(move := Vector2.ZERO, look := Vector2.ZERO):
	var k = Packet.new()
	k.move = move; k.look = look
	return k

func _define_cases() -> void:
	# lagoon: sand at y ~0, water 2.70 (2.4 m lagoon + tide). Arch bommie: rock wall x ~17.5 at z 14..17, top 3.7 (out of the
	# water); coral heads 0.4-0.8 m high at x 19.5..22, z 15.7..20; Bommie 3 (2.2 m) at x 3..8.6, z 15.5..21.4.
	var yaw_to := func(a: Vector2, b: Vector2) -> float: return atan2(-(b.x - a.x), -(b.y - a.y))   # forward (-sin, -cos)
	_case("TL1 cruise from the start, full stick, slow turns", "level", {"feet": Vector3(24, 1.2, 22), "yaw": 0.0}, 12.0,
		func(tt): return _lk(Vector2(0, 1) if tt > 0.5 else Vector2.ZERO, Vector2(0.35 * sin(tt * 0.7), 0.0)),
		{"wave": [{"name": "level cruise", "kind": "stroke", "t": [3.0, 8.0]}]})
	_case("TL2 sprint (R2), stop dead, reverse", "level", {"feet": Vector3(26, 1.2, 24), "yaw": 0.0}, 12.0,
		func(tt):
			var k = _lk(Vector2(0, 1) if tt < 6.0 else (Vector2.ZERO if tt < 7.5 else Vector2(0, -1)))
			k.thrust = 1.0 if (tt > 1.0 and tt < 6.0) else 0.0
			return k)
	_case("TL3 dive to the sand and skim it through the coral heads", "level", {"feet": Vector3(24.5, 1.4, 22.5), "yaw": yaw_to.call(Vector2(24.5, 22.5), Vector2(20.5, 17.0))}, 12.0,
		func(tt):
			var k = _lk(Vector2(0, 1) if tt > 0.5 else Vector2.ZERO, Vector2(0, -0.25) if tt < 1.5 else Vector2.ZERO)
			k.descend_amount = 1.0 if tt < 3.0 else 0.4; k.descend = k.descend_amount > 0.5
			return k)
	_case("TL4 push into the arch wall, slide along it, back off", "level", {"feet": Vector3(21.5, 1.0, 15.5), "yaw": PI * 0.5}, 14.0,
		func(tt):
			var mv := Vector2(0, 1)
			if tt > 5.0: mv = Vector2(0.7, 0.7)
			if tt > 9.0: mv = Vector2(-0.7, 0.7)
			if tt > 12.0: mv = Vector2(0, -1)
			return _lk(mv))
	_case("TL5 swim up the arch face at the surface and climb out", "level", {"feet": Vector3(20.0, 1.9, 16.0), "yaw": PI * 0.5}, 14.0,
		func(tt):
			var k = _lk(Vector2(0, 1) if tt < 10.0 else Vector2(0, -1))
			k.ascend = tt < 4.0; k.jump_pressed = absf(tt - 2.0) < 0.02 or absf(tt - 5.0) < 0.02
			return k)
	_case("TL6 hang beside the arch wall, orbit the camera into it", "level", {"feet": Vector3(18.4, 1.0, 15.5), "yaw": PI * 0.5}, 12.0,
		func(tt):
			var look := Vector2(1.6, 0.0) if tt < 4.0 else (Vector2(-1.6, -0.6) if tt < 8.0 else Vector2(0.0, 0.9))
			return _lk(Vector2(0, 0.25) if tt < 1.0 else Vector2.ZERO, look))
	_case("TL7 skim the sand looking down, then up", "level", {"feet": Vector3(30, 0.6, 24), "yaw": 0.0}, 10.0,
		func(tt):
			var k = _lk(Vector2(0, 0.7), Vector2(0, -0.8) if tt < 2.5 else (Vector2(0, 1.2) if tt > 6.0 and tt < 8.0 else Vector2.ZERO))
			k.descend_amount = 0.6 if tt < 1.5 else 0.0; k.descend = k.descend_amount > 0.5
			return k)
	_case("TL8 tread at the surface, swim along it, dive", "level", {"feet": Vector3(28, 2.2, 26), "yaw": 0.0}, 12.0,
		func(tt):
			var k = _lk(Vector2.ZERO if tt < 2.0 else Vector2(0, 1), Vector2(0, -0.5) if tt > 7.0 and tt < 8.0 else Vector2.ZERO)
			k.descend_amount = 1.0 if tt > 8.0 and tt < 9.5 else 0.0; k.descend = k.descend_amount > 0.5
			return k)
	_case("TL9 over Bommie 3 near the surface, down its far face", "level", {"feet": Vector3(11.5, 2.0, 18.5), "yaw": PI * 0.5}, 12.0,
		func(tt):
			var k = _lk(Vector2(0, 1), Vector2(0, -0.35) if tt > 4.0 and tt < 5.5 else Vector2.ZERO)
			k.descend_amount = 0.8 if tt > 5.0 and tt < 8.0 else 0.0; k.descend = k.descend_amount > 0.5
			return k)
	_case("TL10 slow paddle along the coral heads (half stick)", "level", {"feet": Vector3(23.0, 0.9, 21.0), "yaw": yaw_to.call(Vector2(23, 21), Vector2(20, 15))}, 12.0,
		func(tt): return _lk(Vector2(0, 0.45), Vector2(0.25 * sin(tt * 0.9), 0.0)),
		{"wave": [{"name": "level paddle", "kind": "stroke", "t": [3.0, 9.0]}]})
	for sd in 3:
		_case("TL%d monkey among the rocks and corals (seed %d)" % [11 + sd, sd + 1], "level",
			{"feet": [Vector3(21.5, 1.0, 18.5), Vector3(19.0, 1.2, 13.5), Vector3(10.5, 1.5, 17.0)][sd], "yaw": [0.6, 2.0, -1.2][sd]}, 20.0, _monkey_pad(sd + 1))

## a random pad: stick, look, R2, L2 and Cross changing every 0.3..1.5 s (the camera steers, as in play)
func _monkey_pad(seed: int) -> Callable:
	var g := RandomNumberGenerator.new(); g.seed = seed * 7919
	var keys: Array = []
	var tt := 0.0
	while tt < 60.0:
		var a := g.randf() * TAU
		keys.append({"t": tt, "move": Vector2(cos(a), sin(a)) * g.randf_range(0.2, 1.0) if g.randf() < 0.85 else Vector2.ZERO,
			"look": Vector2(g.randf_range(-1.8, 1.8), g.randf_range(-0.8, 0.8)) if g.randf() < 0.6 else Vector2.ZERO,
			"thrust": 1.0 if g.randf() < 0.2 else 0.0, "dive": g.randf() if g.randf() < 0.25 else 0.0, "up": g.randf() < 0.15})
		tt += g.randf_range(0.3, 1.5)
	return func(x: float):
		var kk: Dictionary = keys[0]
		for e in keys:
			if e.t <= x: kk = e
		var k = _lk(kk.move, kk.look)
		k.thrust = kk.thrust; k.descend_amount = kk.dive; k.descend = kk.dive > 0.5; k.ascend = kk.up
		return k

func _start_next() -> bool:
	ci += 1
	if ci >= cases.size(): return false
	cur = cases[ci]
	cur.p.start = cur.p.feet
	frame_i = 0
	lvl = TestLevel.new()
	world = Node3D.new()      # the level hangs under the case's world node (freed by _end_case)
	root.add_child(world)
	world.add_child(lvl)
	loading = true
	kit = {}
	return true

func _level_begin() -> void:
	var g = lvl.game
	lvl.teleports.append({"name": cur.name, "feet": cur.p.feet, "yaw": cur.p.yaw, "swim": true})
	lvl.teleport(lvl.teleports.size() - 1)
	body = g.girl.body
	rig = g.girl.brig
	lwater.w = g.world_root.water
	lwater.level = g.world_root.water.level
	env = lwater
	warm = int(1.0 * tick)      # a second to settle where she was put (the body re-seats; the camera's springs start fresh)
	t = 0.0
	last_tick = g.clock.tick
	g.input_source = func(ct: float):
		if warm > 0 or cur.is_empty(): return Packet.new()
		return cur.input.call(ct - t_case0)
	_new_rec()
	rec.cam = {"blocked": 0.0}

func _physics_process(dt: float) -> bool:
	if ci < 0 or cur.is_empty():
		if not _start_next():
			return _finish()
	if loading:
		if not lvl.ready_done: return false
		_level_begin()
		loading = false
		return false
	var g = lvl.game
	if g.clock.tick == last_tick: return false     # the game did not tick (paused): nothing new to grade
	last_tick = g.clock.tick
	if warm > 0:
		warm -= 1
		if warm == 0:
			t_case0 = g.clock.t       # the case's t = 0 is the next tick the game reads input for
			lwater.t0 = t_case0
		return false
	# the pose drawn now is the one the game made on its last tick, from the input of case time t
	t = g.clock.t - t_case0
	rig_t = g.clock.t
	wq = g.girl.wq
	if wq == null or g.girl.pose.is_empty(): return false
	_check(g.girl.pose, dt)
	_check_camera(g, dt)
	if t >= cur.dur - 1e-6:
		_end_case()
		if not _start_next():
			return _finish()
	return false

func _check_camera(g, dt: float) -> void:
	var cam = g.cam
	if cam == null: return
	var cp: Vector3 = cam.global_position
	if OS.has_environment("LS_CAM") and int(rec.ticks) % maxi(1, tick / 4) == 0:
		var l: Dictionary = cam.last
		var hp: Vector3 = (g.girl.pose.headMat as Transform3D).origin
		print("  t=%.2f %s shot=%s tpb=%.2f lens-head %.2f lens-eye %.2f lens-pel %.2f alpha %.0f spd %.2f near %.2f kn %.2f" % [t, g.girl.mode_name(), cam.shot,
			l.get("third_person_blend", -1.0), cp.distance_to(hp), cp.distance_to(body.motor.swimmer.pos), cp.distance_to(g.girl.pose.pelvisPos),
			l.get("body_alpha", -1.0), body.motor.swimmer.vel.length(), rig.seabed_align_blend, rig.kick_near])
	if _inside(cp, CAM_R + PEN_MARGIN):
		_fail("J70", "camera inside rock at %s (mode %s, shot %s)" % [cp.snappedf(0.01), g.girl.mode_name(), cam.shot])
	var head: Vector3 = (g.girl.pose.headMat as Transform3D).origin
	var q := PhysicsRayQueryParameters3D.create(head, cp)
	q.exclude = [body.get_rid()]
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and cam.shot != "first_person":
		rec.cam.blocked += dt
		if rec.cam.blocked > CAM_BLOCK_MAX:
			_fail("J71", "rock between her head and the camera for %.2f s (hit %s)" % [rec.cam.blocked, (hit.position as Vector3).snappedf(0.01)])
	else:
		rec.cam.blocked = 0.0
	_jitter(prev.jit, "camera", cp, JIT_AMP)
	_jitter(prev.jit, "camera look", -(cam.global_transform.basis.z as Vector3), JIT_AMP_DIR)
	# J73: never faster than the swim speed the pad asks for (cruise; sprint with R2). Letting go of R2 she coasts down from the
	# sprint (coast drag), so the allowance falls from the last sprint at 1.2 /s, not at once; + 8 % and 0.3 m/s for the burst
	var sw = body.motor.swimmer
	var k = cur.input.call(t)
	# (R2 pressed: Thalassa's Heavy Vessel burst, burstImpulse 1.25 m/s over the sprint; L2 dive: diveLiftBonus 0.45)
	var ask: float = (sw.config.sprint_speed + sw.config.get("burst_impulse", 1.25) if k.thrust > 0.28 else sw.config.cruise_speed) * 1.08 + 0.3 \
		+ (sw.config.get("dive_lift_bonus", 0.45) if k.descend_amount > 0.05 or k.ascend else 0.0)
	rec.cam["allow"] = maxf(ask, float(rec.cam.get("allow", ask)) * exp(-1.2 * dt))
	# (a breach is ballistic, Thalassa's launch: out of the water and the fall back in are not her swim speed)
	if g.girl.mode_name() in ["SWIM", "TREAD"] and sw.pos.y < lwater.water_y(sw.pos.x, sw.pos.z, t) - 0.6:
		var sp: float = sw.vel.length()
		rec.worst["speed"] = maxf(rec.worst.get("speed", 0.0), sp)
		if sp > rec.cam.allow and OS.has_environment("LS_SPD"): print("  spd t=%.2f %.2f vel %s mode %s k move %s thr %.2f dive %.2f up %s eye %s water %.2f" % [t, sp, sw.vel.snappedf(0.01), g.girl.mode_name(), k.move, k.thrust, k.descend_amount, k.ascend, sw.pos.snappedf(0.01), lwater.level])
		if sp > rec.cam.allow: _fail("J73", "%.2f m/s, over the %.2f m/s the pad allows" % [sp, rec.cam.allow])
	if film != "" and int(rec.ticks) % maxi(1, tick / 15) == 0: _level_frame(g)

var _side_vp: SubViewport
var _side_cam: Camera3D
## film: the game's own camera (what Gary sees) beside a close side camera on her legs, both in the real level
func _level_frame(g) -> void:
	if _side_vp == null or not is_instance_valid(_side_vp):
		_side_vp = SubViewport.new(); _side_vp.size = Vector2i(640, 450); _side_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		world.add_child(_side_vp)
		_side_cam = Camera3D.new(); _side_cam.fov = 40.0; _side_cam.current = true; _side_vp.add_child(_side_cam)
	var pel: Vector3 = g.girl.pose.pelvisPos
	var v: Vector3 = body.motor.swimmer.vel; v.y = 0.0
	var fw: Vector3 = v.normalized() if v.length() > 0.3 else -(g.cam.global_transform.basis.z * Vector3(1, 0, 1)).normalized()
	var side := fw.cross(Vector3.UP).normalized()
	var tgt := pel - fw * 0.35
	_side_cam.global_position = tgt + side * 2.6 + Vector3.UP * 0.35
	_side_cam.look_at(tgt, Vector3.UP)
	var dir := film.path_join(cur.name.get_slice(" ", 0))
	DirAccess.make_dir_recursive_absolute(dir)
	frame_i += 1
	var a: Image = root.get_texture().get_image()
	var b: Image = _side_vp.get_texture().get_image()
	var out := Image.create(a.get_width() + b.get_width(), maxi(a.get_height(), b.get_height()), false, a.get_format())
	b.convert(a.get_format())
	out.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
	out.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width(), 0))
	out.save_jpg(dir.path_join("f%05d.jpg" % frame_i), 0.85)

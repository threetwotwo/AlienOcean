## M02 Player body, Godot adapter 0.2.0: runs the Thalassa-ported motor (core/m02_motor) on a Jolt CharacterBody3D.
## The core is kinematic on the EYE point (as Thalassa). This adapter gives it:
##   floor_height / terrain_normal: a Jolt ray down. While standing the ray starts step_height above the feet, so a
##     ledge up to 0.35 m is stepped onto and anything taller is a wall (Thalassa's height-field had no walls; a
##     1.38 m child does not walk up a 50 cm ledge: kept from 0.1.0 because the T1 step tests demand it).
##   resolve_collisions: CharacterBody3D.move_and_slide with the real shapes (standing capsule 1.38 m, swim sphere
##     r 0.42 at the eye). Thalassa's radius 0.55 sphere does not fit the 1.0 m cave a child can swim through (T5).
##   stand_blocked: grounding is refused while the standing capsule would not fit (low ceilings over shallows).
##   wall_ahead: a test move of the swim sphere along her travel (the swim brakes for rock in her way).
##   floor_under / ceiling_height: Jolt rays down from a given height and up from the eye's (lever 5: the swim's hover
##     over the floor, under a ceiling).
## Body origin = feet (eye - 1.24 standing, eye - 0.42 swimming); eye_point() is the swimmer's eye, continuous.
extends CharacterBody3D

const Motor := preload("res://core/m02_motor/player_motor.gd")
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")

var motor = Motor.new()
var step_height := 0.35
var stand_shape := CapsuleShape3D.new()
var swim_shape := SphereShape3D.new()
var col := CollisionShape3D.new()
var swimming_shape := false
var blocked_stand := 0
var last_sense := {}
var step_pops := 0
var started := false
var _env_cache = null
var _t := 0.0
var _dt := 1.0 / 60.0
var _env_dict := {}
var wq = null
var _contacts := []     # wall normals touched last tick (_resolve)
var _lift := 0.0        # m the standing body sits above eye - 1.24 while she stands up from a swim (_stand_feet_y)

func _init() -> void:
	SeaFloorMap.mark_mover(self)   # moves: never frozen into the sea floor map (the water drew stale copies, Gary 28 Nov)
	stand_shape.radius = 0.25
	stand_shape.height = 1.38 - step_height   # standing body starts step_height above the feet: ledges below
	swim_shape.radius = 0.42                   # that height are the floor ray's job (stepped onto), not walls
	col.shape = stand_shape
	col.position = Vector3(0, _stand_center(), 0)
	add_child(col)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	safe_margin = 0.01
	collision_layer = 2
	collision_mask = 1
	motor.swimmer.config.step_lag = 0.37        # stress J5: climb a ledge over ~0.15 s, not one tick (< step_height + 2 cm)
	# (Route A lever 1b) the skim from the drawn body's arm (core/m04_body/body_lengths.gd floor_skim: 0.265 -> 0.249 m on the measured girl)
	motor.swimmer.config.floor_skim = BodyLengths.floor_skim(Motor.Swimmer.FLOOR_SKIM)
	_env_dict = {"floor_height": _floor_height, "terrain_normal": _terrain_normal, "local_surface": _local_surface,
		"water_current": _water_current, "resolve_collisions": _resolve, "stand_blocked": _stand_blocked,
		"floor_under": _floor_under, "ceiling_height": _ceiling_height, "wall_ahead": _wall_ahead}

## Water that takes her along, (eye) -> m/s; only a puzzle place sets it (blockout/blockout_puzzle.gd). ROOT: the ocean_current layer (Thalassa) adds the water's velocity to hers as an ACCELERATION
## against her steering, so 5.4 m/s of water moves her at 1.4 m/s: right for the lagoon's soft water, but nothing she would ever have to read. Owner of that layer: the motor (her swim).
var carry := Callable()

func _stand_center() -> float:
	return step_height + (1.38 - step_height) * 0.5

func _eye_off() -> float:
	return 0.42 if swimming_shape else 1.24

## Standing feet height for an eye at eye_y. ROOT (motor monkey seed 1001, after the stand-up lag of TL13): grounded from a
## swim with the eye up to 0.8 m under standing height, the eye now rises over ~0.4 s; feet at eye - 1.24 put the standing
## capsule into the floor (on a slope for 3+ ticks). While the rise lag lasts the feet stand on the floor and she unfolds
## from it (grounding already checked the standing capsule fits there); with no lag this is eye - 1.24, as before.
func _stand_feet_y(eye_y: float) -> float:
	var s = motor.swimmer
	var fy: float = eye_y - 1.24
	if s.shore_grounded and not s.shore_is_airborne and s.shore_rise_lag > 0.0 and is_finite(s.shore_floor_y):
		fy = maxf(fy, s.shore_floor_y)
	return fy

func _body_eye() -> Vector3:
	return global_position + Vector3(0, _eye_off() - _lift, 0)

func _ray_floor(x: float, z: float) -> Dictionary:
	var s = motor.swimmer
	var top: float = (s.pos.y - 1.24 + step_height + 0.01) if s.shore_grounded else s.pos.y
	# FIX (test level stress TL13, the arch's shoulder): grounded from a swim onto a ledge at her chest, the eye has not risen
	# yet, so "feet + a step" started the ray inside the ledge and found the sand 60 cm below: too deep, released, swim, the
	# ray from the eye found the ledge again, grounded... every other tick, 10-20 cm pushes each time. Grounded, the ray also
	# starts no lower than a step over the floor she stands on (never above the eye).
	if s.shore_grounded and is_finite(s.shore_floor_y): top = minf(maxf(top, s.shore_floor_y + step_height + 0.01), s.pos.y)
	_wq_make()
	return wq.ray_down(x, z, top, 80.0)

## Standing on dry land, a surface too steep to walk (Thalassa: normal.y < 0.56) is a wall, not a reason to start
## swimming: the floor stays where the feet are and the standing capsule meets the slope. In water the core's own
## release-to-swim applies (wading onto steep rock).
func _steep_wall(h: Dictionary) -> bool:
	var s = motor.swimmer
	return s.shore_grounded and h.normal.y < 0.56 and s.shore_water_depth < 0.3

func _floor_height(x: float, z: float) -> float:
	var h := _ray_floor(x, z)
	if h.is_empty(): return -INF
	return (motor.swimmer.pos.y - 1.24) if _steep_wall(h) else h.position.y

## (lever 5, the descent) the swim's own view of the floor and the ceiling (m02, the floor she sees: she holds herself
## off the floor, and in a cave or a tube under its ceiling). floor_under: the first surface under from_y at (x, z)
## (-INF: none within 80 m); the swim asks from her swim sphere's top, so a tube's lip a few cm over her eye is its
## floor (the ray from the eye starts in it and passes through). ceiling_height: the first surface over her eye's height
## within 3 m (INF: none). floor_height stays the eye's (the shore's grounding and wading go by it)
func _floor_under(x: float, z: float, from_y: float) -> float:
	_wq_make()
	var h: Dictionary = wq.ray_down(x, z, from_y, 80.0)
	return (h.position as Vector3).y if not h.is_empty() else -INF

func _ceiling_height(x: float, z: float) -> float:
	_wq_make()
	var from := Vector3(x, motor.swimmer.pos.y, z)
	var h: Dictionary = wq.ray(from, from + Vector3.UP * 3.0)
	return (h.position as Vector3).y if not h.is_empty() else INF

## env.wall_ahead: what the swim sphere meets moving 'motion' from where it is ({} nothing): how far it travels first
## and the surface's normal there (the motor brakes for rock in her way: swimmer_locomotion WALL_BRAKE)
func _wall_ahead(motion: Vector3) -> Dictionary:
	if not swimming_shape or not is_inside_tree(): return {}
	var kc := KinematicCollision3D.new()
	if not test_move(global_transform, motion, kc, safe_margin): return {}
	return {"d": kc.get_travel().length(), "n": kc.get_normal(), "skin": safe_margin}

func _wq_make() -> void:
	if wq == null:
		wq = WorldQuery.new(get_world_3d(), collision_mask)
		wq.exclude.append(get_rid())

func _terrain_normal(x: float, z: float) -> Vector3:
	var h := _ray_floor(x, z)
	if h.is_empty(): return Vector3.UP
	return Vector3.UP if _steep_wall(h) else h.normal

func _local_surface(p: Vector3) -> Dictionary:
	var lvl: float = _env_cache.level
	return {"enclosed": false, "surface_y": _env_cache.water_y(p.x, p.z, _t) if lvl > -999.0 else lvl}

func _water_current(p: Vector3, _tt: float) -> Vector3:
	return _env_cache.current(p, _t) if _env_cache.level > -999.0 else Vector3.ZERO

func _stand_fits_at(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = stand_shape
	q.transform = Transform3D(Basis(), feet + Vector3(0, _stand_center() + 0.02, 0))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).size() == 0

func _stand_blocked(eye: Vector3, floor_y: float) -> bool:
	var b := not _stand_fits_at(Vector3(eye.x, floor_y, eye.z))
	if b: blocked_stand += 1
	return b

func _set_swim_shape(on: bool) -> void:
	if on == swimming_shape:
		return
	var eye: Vector3 = _body_eye()
	swimming_shape = on
	_lift = 0.0
	col.shape = swim_shape if on else stand_shape
	col.position = Vector3(0, swim_shape.radius, 0) if on else Vector3(0, _stand_center(), 0)
	global_position = eye - Vector3(0, _eye_off(), 0)
	if not on and not bool(motor.swimmer.config.get("ground_stop_fault", false)):
		# MOMENTUM THROUGH GROUNDING (motion10 r2; critique r0 fault 1: "Abzu's diver keeps momentum through every
		# change"; found by the mode-change lever, plans/girl_body/motion10/r2/mode/adapter_momentum.diff). ROOT of her
		# dead stop the tick she grounds (B17 21.8 s: swimming in at 3.4 m/s, her eye stood still that tick and started
		# again from nothing; the body drawn over it hid the stop by sliding its hips under the eye in 0.2 s): grounding
		# with her eye under standing height (m02 shore_rise_lag) the standing body is carried on the floor
		# (_stand_feet_y, _lift), but the tick the shape changed it was put at eye - 1.24, up to 0.4 m INTO the sloping
		# floor, and the slide below took the beach she was swimming up for a wall and removed all her speed. It starts
		# on the floor too. (tests: stress --fault groundstop plants the old placing)
		global_position.y = _stand_feet_y(eye.y)
		_lift = global_position.y - (eye.y - 1.24)

## env.resolve_collisions: slide the body from where it is to the eye position the core wants.
func _resolve(pos: Vector3, vel: Vector3, _r: float, grounded: bool) -> Dictionary:
	_set_swim_shape(not grounded)
	var cur_eye: Vector3 = _body_eye()
	var motion := pos - cur_eye
	if carry.is_valid() and not grounded: motion += (carry.call(pos) as Vector3) * _dt
	if grounded:
		motion.y = 0.0                  # the core owns standing height (floor + eye); slide only across
	# ROOT (stress B29 at 20 Hz: wedged in a cave mouth narrower than the swim sphere, the eye shook 5 mm every tick and
	# the whole skeleton with it): move_and_slide re-slid each contact against the last one only, so in a wedge it spent
	# its slides bouncing between the two walls and kept a different part of the motion each tick. The slide is done
	# here, Quake style: every wall touched in this move is kept, and the rest of the motion is clipped against all of
	# them at once, along their crease where two meet (a body pressed into a corner slides along it)
	# Walls touched last tick that are still there (within 2 cm) clip the motion before it is tried: pressed against
	# a wall, a move into it and the push back out of it alternated, a 1 mm shake every tick (B10 at 20 Hz)
	var ns := []
	for n0 in _contacts:
		if test_move(global_transform, -(n0 as Vector3) * 0.02, null, safe_margin): ns.append(n0)
	var impact := 0.0
	var rem := _clip(motion, ns)
	for _i in 6:
		# the first test runs even with no motion: its recovery pushes a body that starts inside rock out (as move_and_slide
		# did; test level L3: teleported still into the arch, she stayed in it)
		if rem.length() < 1e-5 and _i > 0: break
		var kc := move_and_collide(rem, false, safe_margin, true)     # (as move_and_slide: its margin, and a push out of a contact counts)
		if kc == null: break
		var n := kc.get_normal()
		if grounded:
			n.y = 0.0
			if n.length() < 1e-3:
				rem = kc.get_remainder(); rem.y = 0.0
				continue
			n = n.normalized()
		impact = maxf(impact, -vel.dot(n))
		if not ns.any(func(m): return (m as Vector3).dot(n) > 0.999): ns.append(n)
		rem = _clip(kc.get_remainder(), ns)
	velocity = motion / _dt
	_contacts = ns
	if grounded:
		global_position.y = _stand_feet_y(pos.y)
		_lift = global_position.y - (pos.y - 1.24)
	# Thalassa resolveCollisions semantics: remove the velocity going into each contact, keep the rest. (Jolt's own
	# slide velocity can redirect a push against an edge sideways at full speed: fed back, it snowballs.) Two contacts
	# facing each other leave the velocity along their crease (removing one after the other put it back into the first)
	return {"pos": _body_eye(), "vel": _clip(vel, ns), "impact": impact}

## The part of v that does not go into any of the planes (normals ns): Quake's slide clip with creases.
static func _clip(v: Vector3, ns: Array) -> Vector3:
	for i in ns.size():
		var ni: Vector3 = ns[i]
		if v.dot(ni) >= 0.0: continue
		var c := v - ni * v.dot(ni)
		for j in ns.size():
			if j == i: continue
			var nj: Vector3 = ns[j]
			if c.dot(nj) >= 0.0: continue
			c -= nj * c.dot(nj)
			if c.dot(ni) >= 0.0: continue
			var d := ni.cross(nj)
			if d.length() < 1e-4: return Vector3.ZERO
			d = d.normalized()
			c = d * d.dot(v)
			for k in ns.size():
				if k != i and k != j and c.dot(ns[k]) < 0.0: return Vector3.ZERO
		return c
	return v

func tick(dt: float, inp, env, t: float) -> void:
	_env_cache = env; _t = t; _dt = dt
	var s = motor.swimmer
	if not started:
		started = true
		var swim_start: bool = not s.shore_grounded and motor.mode == Motor.Mode.SWIM
		swimming_shape = swim_start     # spawn: the start position is the feet for either shape
		col.shape = swim_shape if swim_start else stand_shape
		col.position = Vector3(0, swim_shape.radius, 0) if swim_start else Vector3(0, _stand_center(), 0)
		s.set_pose(global_position + Vector3(0, _eye_off(), 0), inp.cam_yaw, inp.cam_pitch)
		if env.level > -999.0:
			motor.enable_current(func(p, tt): return env.current(p, tt))   # tt, not t: a lambda keeps the spawn-time t forever
	var wy: float = env.water_y(s.pos.x, s.pos.z, t) if env.level > -999.0 else -1000.0
	motor.step(dt, inp, _env_dict, wy)
	# seated, lying or riding the act places her: the shape must not snag the seat or be pushed out of it
	var held: bool = motor.act.holding()
	if col.disabled != held: col.disabled = held
	# swim branch moved the eye but its collision callback already placed the body; keep them in step
	_set_swim_shape(not s.shore_grounded)
	global_position = s.pos - Vector3(0, _eye_off(), 0)
	if not swimming_shape:
		global_position.y = _stand_feet_y(s.pos.y)
	_lift = global_position.y - (s.pos.y - _eye_off())
	velocity = s.vel
	var feet := global_position
	last_sense = {"feet": feet, "on_floor": s.shore_grounded and not s.shore_is_airborne, "floor_normal": s.shore_floor_normal,
		"water_y": wy, "current": _water_current(feet, t), "stand_blocked": false}

func penetrating(margin: float = 0.02) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	if swimming_shape:
		var sp := SphereShape3D.new(); sp.radius = swim_shape.radius - margin
		q.shape = sp
	else:
		var cp := CapsuleShape3D.new(); cp.radius = stand_shape.radius - margin; cp.height = stand_shape.height - 2.0 * margin
		q.shape = cp
	q.transform = Transform3D(Basis(), global_position + col.position)
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0

## The head point the camera follows (the swimmer's eye: continuous through every mode change).
func eye_point() -> Vector3:
	return motor.swimmer.pos

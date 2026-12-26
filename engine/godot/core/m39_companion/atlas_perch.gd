## M39 Atlas on a ship's lid 0.2.0 (companions thread, 26 Dec 2026): called, he comes down onto the dock (atlas_dock.gd), which takes him, lifts him and points him where he looks, and lets him go again. Engine-free.
## Only when called (Thalassa companion-ai.js: he never docks by himself). From OVER metres above the dish he moves in the ship's own frame, so a landing is the same whether it drives or stands.
##   pad = what the ship gives each tick: {at: Transform3D (middle of the dish, y out of the hull, -z the nose), vel, turn (rad/s round up), wants, free: how many degrees below level he sees over the ship's own body, all round in equal steps from the nose to the left}; {} = no ship
##   step(dt, flight, mind, pad, world, water_top) -> true when it has placed him itself: then the flight must not
##   lean = the dish's own axes as the ship is drawn, rocking and all: he keeps his eye on a thing while the ship leans under him
extends RefCounted
const Dock := preload("res://core/m39_companion/atlas_dock.gd"); const REST: float = Dock.REST
const OVER := 0.70              # m over the dish: here he takes over the ship's motion
const FOOT := 0.167             # m from his middle to the bottom of his belly, wings raised (measured on the body, tests/test_atlas_perch.gd)
const WINGS := 0.30; const RAISED := 40.0      # not lower than this (m) before both wings are up this far (degrees): hanging, their tips are the lowest of him
const SINK := 3.2; const RISE := 2.6; const BRAKE := 9.0; const GAIN := 16.0      # m/s against the ship; m/s2 he counts on to stop; m/s2 he has
const FUNNEL := 1.3; const HOME := 9.0; const HOME_MOST := 26.0      # so many times as high as he is beside the middle, at least; 1/s; m/s2: how fast he comes over it
const ROOM := 0.90; const ROOM_TO_COME := 1.20      # m of open water over the dish: less, and he leaves; to come down he wants more
const NEAR := 0.95; const SAME := 6.0      # m, m/s: so close to that place he goes over to the ship's frame, and at no more than this speed against it
const TOUCH := 0.002; const LANDS := 0.32      # m; m/s: he sets down with weight, the rails take it
const SHUTS := 0.05               # m over the rails: the arms start to close, so that they meet him as he touches
const STRAIGHT := 0.30            # what stands within 17 degrees of the ring's own axis (the hull on its nose or its back) gives the ring no heading: it holds, or it would whip round
const CALM := 0.45               # m over the rails: from here on he holds his heading and lets the ring come round to it

var state := "away"             # away, down, sits, up
var held := false               # he moves in the ship's frame
var rel := Vector3.ZERO; var rel_v := Vector3.ZERO; var rel_was := Vector3.ZERO      # his middle over the dish, in its frame
var height: float:                 # of his belly over the dish
	get: return rel.y - FOOT - REST if held else INF
var dock := Dock.new()
var docked := false             # from his first touch until the arms have let him go
var own := false                # his heading and lean are set here, not by the flight
var turn := 0.0; var turn_v := 0.0; var turn_was := 0.0; var nod := 0.0; var nod_was := 0.0      # his heading in the ship's frame, his nose up
var off := 0.0                  # how far he stood from the ring's own heading as he touched down: the arms draw him straight

func step(dt: float, f, m, pad: Dictionary, world = null, water_top := INF) -> bool:
	if pad.is_empty(): _off(f, m); return false
	var at: Transform3D = pad.at; var wants: bool = pad.get("wants", false) and _room(at, world, water_top, ROOM_TO_COME if state == "away" else ROOM)
	match state:
		"away", "up": if wants: state = "sits" if docked else "down"
		"down", "sits": if not wants: state = "up" if held else "away"
	if state == "away": _off(f, m); dock.step(dt, "away", 0.0, 0.0, 0.0); return false
	m.perch = state
	var ship: Vector3 = pad.vel; var spin := Vector3.UP * float(pad.get("turn", 0.0))
	if not held:
		var over := at * Vector3(0, OVER + FOOT + REST, 0); f.errand = over; f.errand_vel = ship + spin.cross(over - at.origin); f.lands = true
		dock.step(dt, "comes", 0.0, wrapf(f.yaw - (at.basis as Basis).get_euler().y, -PI, PI), 0.0)
		if f.pos.distance_to(over) > NEAR or (f.vel - f.errand_vel).length() > SAME: return false
		held = true; rel = at.affine_inverse() * (f.pos + f.errand_vel * dt);      # (the ship has already made this tick's way, he has not)
		rel_v = at.basis.inverse() * (f.vel - f.errand_vel)
	rel_was = rel; turn_was = turn; nod_was = nod; var yaw0 := (at.basis as Basis).get_euler().y; _heading(dt, f, at, spin.y, yaw0)
	if docked: _in_dock(dt, f, m, pad, at)
	else:
		dock.step(dt, "comes" if state == "down" else "goes", m.laid, turn, 0.0, false, state == "down" and rel.y - FOOT - REST < SHUTS)
		var n := maxi(1, ceili(dt * 120.0 - 1e-6)); var h := dt / n
		for i in n:
			var gap := rel.y - FOOT - REST; var want := 0.0
			if state == "up": want = RISE
			else:
				var ready: bool = m.arms <= 0.0 and minf(m.blade[0].x, m.blade[1].x) >= RAISED and Vector2(rel.x, rel.z).length() < 0.04 and dock.ready() and absf(wrapf(turn - dock.ring.x, -PI, PI)) < 0.10
				var beside := Vector2(rel.x, rel.z).length(); var left := gap - maxf(0.0 if ready else WINGS + 0.02, (beside - 0.04) * FUNNEL)
				want = 1.5 if left < -0.02 else -clampf(sqrt(LANDS * LANDS * float(ready) + 2.0 * BRAKE * maxf(left, 0.0)), 0.0, SINK)
			rel_v.y = move_toward(rel_v.y, want, GAIN * h)
			var in_ := (Vector2(rel.x, rel.z) * -HOME * HOME - Vector2(rel_v.x, rel_v.z) * 2.0 * HOME).limit_length(HOME_MOST); rel_v.x += in_.x * h; rel_v.z += in_.y * h      # settles over the middle without a swing
			rel += rel_v * h
			if state == "down" and rel.y - FOOT - REST < TOUCH: state = "sits"; docked = true; dock.touch(-rel_v.y); off = wrapf(turn - dock.ring.x, -PI, PI); break
	m.perch = state; m.gripped = dock.held; m.dish = pad if state != "up" else {}; f.pos = at * rel; f.vel = ship + spin.cross(f.pos - at.origin) + at.basis * rel_v; f.push = Vector3.ZERO
	if state == "up" and height >= OVER: _off(f, m); return true
	return true

## He lies on the rails or hangs in the arms: where the dock's parts are, there he is.
func _in_dock(dt: float, f, m, pad: Dictionary, at: Transform3D) -> void:
	var lean: Basis = pad.get("lean", at.basis); var to: Vector3 = lean.inverse() * ((f.look_at - f.pos) if f.look_at != null else at.basis * Vector3.FORWARD); var flat := Vector2(to.x, to.z).length()
	dock.step(dt, "on" if state == "sits" else "goes", m.laid, atan2(-to.x, -to.z) if flat > maxf(0.05, to.length() * STRAIGHT) else dock.ring.m, atan2(to.y, flat), true)
	off = move_toward(off * exp(-dt * 18.0 * (1.0 - clampf(absf(dock.arms[0].x) / 0.3, 0.0, 1.0))), 0.0, 0.1 * dt)
	turn = wrapf(dock.ring.x + off, -PI, PI); turn_v = dock.ring.v; nod = dock.tilt.x
	var e := (lean * Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, nod)).get_euler(); f.yaw = e.y; f.pitch = e.x; f.roll = e.z; f.yaw_to = f.yaw      # as he truly stands, the ship's leaning included: his eye makes up the rest
	var now := Basis(Vector3.UP, turn) * dock.middle(FOOT); rel_v = (now - rel) / dt
	if Vector2(rel.x - now.x, rel.z - now.z).length() > 0.0005 and dock.lift.x < 0.001: now.x = lerpf(rel.x, now.x, 1.0 - exp(-20.0 * dt)); now.z = lerpf(rel.z, now.z, 1.0 - exp(-20.0 * dt)); rel_v = (now - rel) / dt      # he slid down a finger's breadth beside the middle
	rel = now
	if state == "up" and dock.may_rise(): docked = false; rel_v = Vector3.ZERO; turn_v = 0.0

## Low over the dock he belongs to the ship: he holds his heading against it, nose level, and turns with it.
func _heading(dt: float, f, _at: Transform3D, spin: float, yaw0: float) -> void:
	var low: bool = docked or height < CALM
	if low and not own: own = true; turn = wrapf(f.yaw - yaw0, -PI, PI); turn_v = f.yaw_v - spin; nod = f.pitch; turn_was = turn; nod_was = nod
	elif not low and own: own = false; f.yaw_to = f.yaw
	if not own: turn = wrapf(f.yaw - yaw0, -PI, PI); turn_was = turn; nod = f.pitch; nod_was = nod; return
	if not docked: turn_v *= exp(-9.0 * dt); turn = wrapf(turn + turn_v * dt, -PI, PI); nod *= exp(-5.0 * dt)
	f.yaw_v = spin + turn_v
	if docked: return
	f.yaw = wrapf(yaw0 + turn, -PI, PI); f.yaw_to = f.yaw; f.pitch = nod; f.pitch_v = 0.0; f.roll *= exp(-6.0 * dt); f.roll_v = 0.0

func _off(f, m) -> void:
	if state != "away" or held or f.lands: f.errand = null
	state = "away"; held = false; own = false; docked = false; m.perch = "away"; m.gripped = false; m.dish = {}; f.lands = false; f.errand_vel = Vector3.ZERO

## open water over the dish: a ball that stands free of the hull itself, up to `high` over it
func _room(at: Transform3D, world, water_top: float, high: float) -> bool:
	if at.origin.y + high > water_top: return false
	return world == null or world.nearest_surface(at * Vector3(0, high - 0.40, 0), 0.40).is_empty()

## how far he belongs to the ship: 0 as he takes over its motion, 1 in the dish
func share() -> float: return 1.0 - smoothstep(0.08, OVER * 0.9, height) if held else 0.0

## Where he is drawn: `free` = as the flight has him; dish = the dish as the ship is drawn this frame, rocking included; part = how far this frame is between two ticks. In the dock he hangs exactly between its hubs.
func drawn(free: Transform3D, dish: Transform3D, part: float) -> Transform3D:
	var w := share(); if w <= 0.0: return free
	var on := dish.basis.orthonormalized() * Basis(Vector3.UP, lerp_angle(turn_was, turn, part)) * Basis(Vector3.RIGHT, lerpf(nod_was, nod, part))
	return Transform3D(Basis(free.basis.get_rotation_quaternion().slerp(on.get_rotation_quaternion(), w)), free.origin.lerp(dish * rel_was.lerp(rel, part), w))

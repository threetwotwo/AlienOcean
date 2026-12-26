## M39 Atlas on a ship's lid 0.1.0 (companions thread, 26 Dec 2026): called, he comes down into the dish, sits there turning like a turret, and goes up again. Engine-free.
## Only when called (Thalassa companion-ai.js: he never docks by himself). From OVER metres above the dish he moves in the ship's own frame, so a landing is the same whether it drives or stands.
##   pad = what the ship gives each tick: {at: Transform3D (middle of the dish, y out of the hull, -z the nose), vel, turn (rad/s round up), wants, free: how many degrees below level he sees over the ship's own body, all round in equal steps from the nose to the left}; {} = no ship
##   step(dt, flight, mind, pad, world, water_top) -> true when it has placed him itself: then the flight must not
extends RefCounted
const OVER := 0.70              # m over the dish: here he takes over the ship's motion
const FOOT := 0.167             # m from his middle to the bottom of his belly, wings raised (measured on the body, tests/test_atlas_perch.gd)
const WINGS := 0.30; const RAISED := 40.0      # not lower than this (m) before both wings are up this far (degrees): hanging, their tips are the lowest of him
const SINK := 0.35; const RISE := 0.50; const EASE := 2.2; const GAIN := 1.2      # m/s against the ship; 1/s: slower as he nears; m/s2
const ROOM := 0.90; const ROOM_TO_COME := 1.20      # m of open water over the dish: less, and he leaves; to come down he wants more
const NEAR := 0.35; const SAME := 0.33      # m, m/s: so close to that place, and so nearly at the ship's own speed, he goes over to its frame
const TOUCH := 0.002

var state := "away"             # away, down, sits, up
var held := false               # he moves in the ship's frame
var rel := Vector3.ZERO; var rel_v := Vector3.ZERO; var rel_was := Vector3.ZERO      # his middle over the dish, in its frame
var height: float:                 # of his belly over the dish
	get: return rel.y - FOOT if held else INF

func step(dt: float, f, m, pad: Dictionary, world = null, water_top := INF) -> bool:
	if pad.is_empty(): _off(f, m); return false
	var at: Transform3D = pad.at; var wants: bool = pad.get("wants", false) and _room(at, world, water_top, ROOM_TO_COME if state == "away" else ROOM)
	match state:
		"away", "up": if wants: state = "down"
		"down", "sits": if not wants: state = "up" if held else "away"
	if state == "away": _off(f, m); return false
	m.perch = state
	var ship: Vector3 = pad.vel; var spin := Vector3.UP * float(pad.get("turn", 0.0))
	if not held:
		var over := at * Vector3(0, OVER + FOOT, 0); f.errand = over; f.errand_vel = ship + spin.cross(over - at.origin); f.lands = true
		if f.pos.distance_to(over) > NEAR or (f.vel - f.errand_vel).length() > SAME: return false
		held = true; rel = at.affine_inverse() * (f.pos + f.errand_vel * dt);      # (the ship has already made this tick's way, he has not)
		rel_v = at.basis.inverse() * (f.vel - f.errand_vel)
	rel_was = rel; var n := maxi(1, ceili(dt * 120.0 - 1e-6)); var h := dt / n
	for i in n:
		var gap := rel.y - FOOT; var want := 0.0
		if state == "up": want = RISE if m.laid == 0.0 or gap > 0.05 else 0.0      # first his wings come up
		elif state == "down":
			var ready: bool = m.arms <= 0.0 and minf(m.blade[0].x, m.blade[1].x) >= RAISED and Vector2(rel.x, rel.z).length() < 0.04
			var left := gap if ready else gap - WINGS - 0.02; want = -clampf(left * EASE + (0.02 if ready else 0.0), 0.0, SINK)
		rel_v.y = move_toward(rel_v.y, want, GAIN * h)
		for k in [0, 2]: rel_v[k] += (-rel[k] * 9.0 - rel_v[k] * 6.0) * h      # settles over the middle without a swing
		rel += rel_v * h
		if state == "sits" or (state == "down" and rel.y - FOOT < TOUCH): state = "sits"; rel = Vector3(0, FOOT, 0); rel_v = Vector3.ZERO; break
	m.perch = state; m.dish = pad if state != "up" else {}; f.pos = at * rel; f.vel = ship + spin.cross(f.pos - at.origin) + at.basis * rel_v; f.push = Vector3.ZERO
	if state == "up" and height >= OVER: _off(f, m); return true
	return true

func _off(f, m) -> void:
	if state != "away" or held or f.lands: f.errand = null
	state = "away"; held = false; m.perch = "away"; m.dish = {}; f.lands = false; f.errand_vel = Vector3.ZERO

## open water over the dish: a ball that stands free of the hull itself, up to `high` over it
func _room(at: Transform3D, world, water_top: float, high: float) -> bool:
	if at.origin.y + high > water_top: return false
	return world == null or world.nearest_surface(at * Vector3(0, high - 0.40, 0), 0.40).is_empty()

## how far he belongs to the ship: 0 as he takes over its motion, 1 in the dish
func share() -> float: return 1.0 - smoothstep(0.08, OVER * 0.9, height) if held else 0.0

## Where he is drawn: `free` = as the flight has him; dish = the dish as the ship is drawn this frame, rocking included; part = how far this frame is between two ticks. In the dish his belly is on it exactly.
func drawn(free: Transform3D, dish: Transform3D, part: float, yaw: float) -> Transform3D:
	var w := share(); if w <= 0.0: return free
	var up := dish.basis.y.normalized(); var on := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	return Transform3D(Basis(free.basis.get_rotation_quaternion().slerp(on.get_rotation_quaternion(), w)), free.origin.lerp(dish * rel_was.lerp(rel, part), w))

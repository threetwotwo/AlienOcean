## M09 what holds the clear ball level 0.1.0 (ships thread, 27 Dec 2026; Gary: "Where is the parts/mechanism that allows for it to act as gyroscope. Also add some lag/imperfections so it feels more grounded:diegetic"). Engine-free.
## Three parts, all seen on the ship: the gyroscope behind the sofa stands upright whatever the hull does; two sprung wheels, driven by motors, turn the ball in its collar after it; the ball itself hangs with its weight low.
## So the lag has a cause. The hull dives: at first the ball goes along with it, then the motors catch it, it swings back, a little too far, and comes to rest, seldom quite level (the teeth have play). When the sub speeds up, brakes, turns or knocks against
## something, the low weight stays behind and the ball swings like a gondola.
## Use: step() once a tick, then tip = how far the ball is off level (x nose up, y left side down: turns about the ship's own x and z axis), in(hull) = its turn in the hull, wheel() and gyro() = how the parts stand.
extends RefCounted
const Drive = preload("res://core/m38_mechanism/drive.gd")
const HOLDS := {"speed": 2.4, "accel": 13.0, "stick": 0.012, "full": 2.0, "late": 0.055, "play": 0.012, "give": 10.0, "damp": 0.27}      # radians
const HANGS := 0.30      # rad/s of swing for each m/s the sub gains or loses: the weight under the floor
const KNOCK := 1.6; const MOST := 0.13      # m/s: more of a blow doesn't reach it; rad: the rubber stops in the collar
const SPINS := 15.0; const DROWSY := 2.2; const SAGS := 0.19      # rad/s awake and asleep; asleep the wheel is too slow to stand and leans, going slowly round
var dive = Drive.new(HOLDS); var lean = Drive.new(HOLDS); var tip := Vector2.ZERO; var was := Vector2.ZERO
var spin := DROWSY; var turned := 0.0; var round_ := 0.0; var fault := ""

## hull = its dive and lean (rad, as in Basis.from_euler), gain = what its velocity gained in this tick, in the ball's own axes; awake 0..1
func step(dt: float, hull: Vector2, gain: Vector3, awake := 1.0) -> void:
	was = tip; var g := gain.limit_length(KNOCK)
	if fault == "stiff": tip = Vector2.ZERO; return
	if fault != "weightless": dive.push(HANGS * g.z); lean.push(-HANGS * g.x)      # forward is -z: the floor stays behind
	tip = Vector2(hull.x + dive.step(dt, -hull.x), hull.y + lean.step(dt, -hull.y))
	for k in 2:
		if absf(tip[k]) > MOST: var d = [dive, lean][k]; tip[k] = clampf(tip[k], -MOST, MOST); d.x = tip[k] - hull[k]; d.v *= 0.2
	spin += (lerpf(DROWSY, SPINS, awake) - spin) * (1.0 - exp(-dt / 2.6)); turned = wrapf(turned + spin * dt, -PI, PI); round_ = wrapf(round_ + 0.9 * dt, -PI, PI)

## at once level and at rest: a new place, a loaded game
func settle(hull: Vector2) -> void:
	for q in [[dive, hull.x], [lean, hull.y]]: q[0].x = -q[1]; q[0].m = -q[1]; q[0].v = 0.0; q[0].mv = 0.0
	tip = Vector2.ZERO; was = Vector2.ZERO

## the ball in the world, between the last tick and this one
func ball(yaw: float, part := 1.0) -> Basis: var t := was.lerp(tip, part); return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, t.x) * Basis(Vector3.BACK, t.y)

## A wheel rolls on the glass without slipping. axle: its axis in the hull; k: radius of the ball over that of the wheel; inside: the ball's turn in the hull.
static func wheel(axle: Vector3, k: float, inside: Basis) -> Basis:
	var q := inside.get_rotation_quaternion(); if q.w < 0.0: q = -q
	var a := q.get_angle(); return Basis(axle, -k * (q.get_axis() * a).dot(axle) if a > 1e-5 else 0.0)

## The gyroscope's outer ring, inner ring and wheel, in the hull: upright in the world. The outer ring hangs fore and aft, the inner one in it left and right.
func gyro(hull: Basis) -> Array:
	var up := hull.inverse() * Vector3.UP; var sag := SAGS * (1.0 - smoothstep(0.25, 0.8, inverse_lerp(DROWSY, SPINS, spin))); up = (up + hull.inverse() * Vector3(cos(round_), 0, sin(round_)) * sag).normalized()
	var o := Basis(Vector3.BACK, atan2(-up.x, up.y)); var v := o.inverse() * up; var i := o * Basis(Vector3.RIGHT, atan2(v.z, v.y))
	return [o, i, i * Basis(Vector3.UP, turned)]

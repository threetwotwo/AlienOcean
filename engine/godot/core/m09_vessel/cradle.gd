## M09 what holds the clear ball level 0.2.0 (ships thread, 27 Dec 2026; Gary: "Where is the parts/mechanism that allows for it to act as gyroscope. Also add some lag/imperfections so it feels more grounded:diegetic"). Engine-free.
## The ball hangs in its collar with its weight low, and two sprung wheels at its back, driven by motors, turn it against the hull. (The gyroscope that stood behind them is gone: "do we need a gyroscope at the back? Risk of too much noise".)
## So the lag has a cause. The hull dives: at first the ball goes along with it, then the motors catch it, it swings back, a little too far, and comes to rest, seldom quite level (the teeth have play). When the sub speeds up, brakes, turns or knocks against
## something, the low weight stays behind and the ball swings like a gondola.
## The hull may turn any way and as far as it likes, over the top too: what counts is how far it turned in this tick, never an angle that jumps at some pose. The ball keeps the ship's heading and stays the right way up.
## Use: step() once a tick, then tip = how far the ball is off level (x nose up, y left side down: turns about its own x and z axis), ball(part) = how it stands in the world, wheel() = how far a wheel has rolled on it.
extends RefCounted
const Drive = preload("res://core/m38_mechanism/drive.gd")
const HOLDS := {"speed": 2.4, "accel": 13.0, "stick": 0.012, "full": 2.0, "late": 0.055, "play": 0.012, "give": 10.0, "damp": 0.27}      # radians
const HANGS := 0.30      # rad/s of swing for each m/s the sub gains or loses: the weight under the floor
const KNOCK := 1.6; const MOST := 0.13      # m/s: more of a blow doesn't reach it; rad: the rubber stops in the collar
var dive = Drive.new(HOLDS); var lean = Drive.new(HOLDS); var tip := Vector2.ZERO; var was := Vector2.ZERO
var hull := Vector2.ZERO      # how far the hull has turned about the ball's own x and z axis since settle(): any number of times round
var head := 0.0; var head_was := 0.0; var rolled := Vector3.ZERO; var rolled_was := Vector3.ZERO      # rolled: the ball's turning in the hull, added up, in the hull's axes
var _b := Basis(); var fault := ""

## now = how the hull stands, heading = the ship's, gain = what its velocity gained in this tick, in the ball's own axes
func step(dt: float, now: Basis, heading: float, gain: Vector3) -> void:
	var before := _b.inverse() * ball(); was = tip; head_was = head; rolled_was = rolled; var level := Basis(Vector3.UP, heading)
	var w := level.inverse() * _turn(now * _b.inverse()); hull += Vector2(w.x, w.z); _b = now; head = head_was + wrapf(heading - head_was, -PI, PI); var g := gain.limit_length(KNOCK)
	if fault == "stiff": tip = Vector2.ZERO
	else:
		if fault != "weightless": dive.push(HANGS * g.z); lean.push(-HANGS * g.x)      # forward is -z: the floor stays behind
		tip = Vector2(hull.x + dive.step(dt, -hull.x), hull.y + lean.step(dt, -hull.y))
		for k in 2:
			if absf(tip[k]) > MOST: var d = [dive, lean][k]; tip[k] = clampf(tip[k], -MOST, MOST); d.x = tip[k] - hull[k]; d.v *= 0.2
	rolled += _turn(_b.inverse() * ball() * before.inverse())

## has the ball come to rest in the hull? Then nothing changes until the hull moves again: rests() stands for a step
func still() -> bool: return absf(dive.v) + absf(lean.v) + absf(dive.mv) + absf(lean.mv) < 0.0005 and (tip - was).length_squared() < 1e-10
func rests() -> void: was = tip; head_was = head; rolled_was = rolled
## at once level and at rest: a new place, a loaded game
func settle(now: Basis, heading: float) -> void:
	_b = now; head = heading; head_was = heading; hull = Vector2.ZERO; tip = Vector2.ZERO; was = Vector2.ZERO; rolled_was = rolled
	for d in [dive, lean]: d.x = 0.0; d.m = 0.0; d.v = 0.0; d.mv = 0.0; d.goal = NAN; d.goal_v = 0.0

## the ball in the world, between the last tick and this one
func ball(part := 1.0) -> Basis: var t := was.lerp(tip, part); return Basis(Vector3.UP, lerpf(head_was, head, part)) * Basis(Vector3.RIGHT, t.x) * Basis(Vector3.BACK, t.y)

## A wheel rolls on the glass without slipping. axle: its axis in the hull; k: radius of the ball over that of the wheel.
func wheel(axle: Vector3, k: float, part := 1.0) -> Basis: return Basis(axle, wrapf(-k * rolled_was.lerp(rolled, part).dot(axle), -PI, PI))

## a turn as axis times angle; from the axis's own length, because for a small turn an arc cosine has no digits left
static func _turn(b: Basis) -> Vector3:
	var q := b.orthonormalized().get_rotation_quaternion(); if q.w < 0.0: q = -q
	var a := Vector3(q.x, q.y, q.z); var l := a.length(); return a * (2.0 * atan2(l, q.w) / l) if l > 1e-9 else Vector3.ZERO

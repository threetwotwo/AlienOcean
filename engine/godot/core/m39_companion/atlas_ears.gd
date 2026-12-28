## M39 Atlas's ears at work in the water 0.2.0 (companions thread, 28 Dec 2026). Engine-free; atlas_mind.gd asks it, adapters/godot/atlas.gd draws it.
## Gary, 28 Dec 07:53Z: "The ears can be used to stabilize in the water current, so they don’t stay motionless all the time when atlas isn’t moving. Add subtle flutters/motion. This is one pillar of good animation: never completely still."
## Prior work: atlas_mind.gd _blades (sinking lifts them, a turn swings the outer one): kept, but it felt his own way only, not the water's, and stood on two slow waves of a degree and a half.
## Built as a hovering fish holds its place with its breast fins, each layer with its cause:
##   FELT    each ear lies in water of its own: the current and small eddies that drift by. It gives way, the ear an eddy meets first gives first.
##   WORKS   he holds his place: each ear strokes a slow oval, wider the harder he is shoved, the ear on the side he is pushed to more; now and then it rests and glides
##   TIPS    the outer half trails behind each stroke, and ripples finely in passing water
##   FLICKS  now and then one ear, for itself
##   PRESSES now and then both ears lift and press down together, and he rises on it
##   BODY    what the ears do moves him: they go down, he goes up; one works harder, he leans (lift, tip: companion_flight.gd takes them in)
## 0.2.0: Gary, 28 Dec 20:50Z, tapped "Right way, but more" ("the strokes wider and the tips softer"): strokes more than three times as wide and no quicker, tips twice as soft and later, PRESSES and BODY are new.
## step(dt, f, now, share, laid): f = companion_flight.gd, now = the current there (m/s), share = 1 free in the water .. 0 held by something, laid = wings tucked in   -> lean[i] (up, back in degrees, asked of the ears' own spring), live[i] (up, back, bend: drawn on top of it)
extends RefCounted
const EDDY := 0.07; const EDDY_CUR := 0.30      # m/s the small eddies turn with in still water, and their share of the current
const STROKE := 15.0; const STROKE_MORE := 11.0; const EASY := 0.46; const HARD := 0.80      # degrees either way at rest, and more when he works; strokes a second
const OFF := 18.0                     # degrees his ears stand off his sides while he hovers: room to stroke both ways (hanging plumb they touch him from 3 degrees in)
const PRESS := 26.0; const PRESS_S := 2.2      # degrees up, then down past where they were; s for one
const SOFT := 0.36; const SOFT_MOST := 30.0; const LATE := 0.17      # the tips: degrees behind for each degree a second, at most, and how late (s)
const HEAVE := 0.0028; const TIP := 0.0046      # m he goes the other way for each degree of both ears; rad he leans for each degree they differ
const SPAN := 0.30                    # m from his middle to the middle of an ear

var lean := [Vector2.ZERO, Vector2.ZERO]; var live := [Vector3.ZERO, Vector3.ZERO]
var t := 0.0; var phase := [0.0, 2.1]; var ripple := [0.0, 1.3]; var gone := Vector3.ZERO      # (phases and the way the water has gone are summed up: time times a changing speed jumps)
var breath := 0.0      # tucked in he still breathes: his wings lift this share out of their fold (0 to .04, 3 degrees), one breath in 4 s, and settle anew now and then
var lift := 0.0; var tip := 0.0      # what his ears do to him: m up, rad of lean to his right
var works := 0.0      # 0 .. 1 how hard he has to hold his place
var _flick := -1; var _flick_t := 9.0; var _next := 3.4; var _n := 0; var _trail := [0.0, 0.0]; var _was := [Vector2.ZERO, Vector2.ZERO]; var _fresh := true; var _calm := 0.0

## A wave that never comes round again: three that don't fit each other. -1 .. 1, mostly within .7
static func wander(x: float, seed_: float) -> float: return (sin(x + seed_ * 1.7) + sin(x * 1.618 + seed_ * 4.1) * 0.8 + sin(x * 2.414 + seed_ * 2.3) * 0.5) / 2.3

## The small eddies: they drift with the current, so what one ear feels the other feels a moment later
static func eddies(p: Vector3, t_: float, now: Vector3, gone_: Vector3) -> Vector3:
	var q := (p - gone_) * 3.6; var k := EDDY + EDDY_CUR * now.length()
	return Vector3(wander(q.z + q.y * 0.6 + t_ * 0.9, 1.0), 0.8 * wander(q.x + q.z * 0.7 + t_ * 1.1, 2.0), wander(q.x - q.y * 0.8 + t_ * 0.8, 3.0)) * k

func step(dt: float, f, now: Vector3, share := 1.0, laid := 0.0) -> void:
	t += dt; gone += now * dt; var b: Basis = f.basis(); var inv := b.inverse(); var hold: Vector3 = inv * f.push; var swims := smoothstep(0.9, 2.6, (f.vel - now).length()); var free := share * (1.0 - laid)
	var hard := clampf(hold.length() / 2.2, 0.0, 1.0) * 0.7 + clampf(now.length() / 0.5, 0.0, 1.0) * 0.5; works += (minf(hard, 1.0) - works) * (1.0 - exp(-dt / 0.35))
	_next -= dt; _calm = (1.0 - swims) * free
	if _next < 0.0: _n += 1; _next = 4.2 + 5.0 * fposmod(_n * 0.618, 1.0); _flick = 2 if _n % 2 == 1 else int(fposmod(_n * 0.382, 1.0) > 0.45); _flick_t = 0.0      # (2 = both press)
	_flick_t += dt; breath = 0.011 * (1.0 + sin(t * 1.55 + 0.5 * sin(t * 0.37))) + 0.018 * sin(PI * clampf(_flick_t / 0.7, 0.0, 1.0))
	for i in 2:
		var s := -1.0 if i == 0 else 1.0; var at: Vector3 = f.pos + b.x * s * SPAN
		var u: Vector3 = inv * (now + eddies(at, t, now, gone) - f.vel); u.z += f.yaw_v * SPAN * s      # the water as this ear feels it, in his own frame; turning, the outer ear is swept
		var give := Vector2(clampf(u.y * 30.0, -8.0, 18.0), clampf(u.z * 14.0, -6.0, 14.0) * (1.0 - swims))
		var rests := 0.35 + 0.65 * smoothstep(-0.45, 0.25, wander(t * 0.55, 5.0 + 3.0 * i)); var side := clampf(1.0 - s * hold.x * 0.35, 0.5, 1.6)
		phase[i] = fposmod(phase[i] + TAU * lerpf(EASY, HARD, works) * (1.0 + 0.12 * wander(t * 0.4, 7.0 + i)) * dt, TAU)
		var a := (STROKE + STROKE_MORE * works) * rests * side * (1.0 - swims)
		var k2 := clampf(_flick_t / PRESS_S - 0.04 * i, 0.0, 1.0) if _flick == 2 else 1.0; var press := PRESS * sin(TAU * k2) * sin(PI * k2) * (1.0 - swims); a *= 1.0 - 0.7 * sin(PI * k2)
		lean[i] = (give + Vector2(OFF * (1.0 - swims), 0.0) + Vector2(sin(phase[i]), 0.65 * cos(phase[i])) * a + Vector2(press, -0.35 * press)) * free
		var k := clampf(_flick_t / 0.62, 0.0, 1.0) if i == _flick else 1.0; var jerk := sin(PI * k) * (1.0 - k) * sin(PI * k) * 1.7 * free * (1.0 - swims)
		var passing := clampf(u.length(), 0.0, 3.0); var env := 0.45 + 0.55 * absf(wander(t * 0.9, 11.0 + 4.0 * i)); ripple[i] += TAU * (1.5 + 0.35 * minf(passing, 2.0)) * dt; var fine := wander(ripple[i], 13.0 + 5.0 * i) * env * (0.9 + 1.7 * minf(passing, 1.6)) * 1.5 * lerpf(0.22, 1.0, free)
		live[i] = Vector3(7.0 * jerk + 0.35 * fine, -6.0 * jerk + 0.5 * wander(t * 5.1, 17.0 + i) * env * free, 1.8 * fine + 7.0 * jerk + _trail[i])

## The outer half comes after: told how the ears really stand now (degrees), it trails against their speed.
func trail(dt: float, i: int, ear: Vector2, share := 1.0) -> void:
	if _fresh: _was[i] = ear; _fresh = i == 0; return
	var v: float = (ear.x - _was[i].x) / maxf(dt, 1e-5); _was[i] = ear
	_trail[i] += (SOFT_MOST * tanh(-v * SOFT / SOFT_MOST) * share - _trail[i]) * (1.0 - exp(-dt / LATE))
	if i == 1: var k := 1.0 - exp(-dt / 0.12); lift += (-HEAVE * ((_was[0].x + _was[1].x) * 0.5 - OFF) * share * _calm - lift) * k; tip += (TIP * (_was[1].x - _was[0].x) * share * _calm - tip) * k

## THE SMALL LIFE OF HER EYES (29 Dec 2026, Gary: "Add micro movements to eyeballs like real ones do"). Before, her eyes jumped to a thing and stood on it: the only thing that moved was a third of a degree
## (body_rig.gd MICRO_*), a tenth of a millimetre on her eye, which nobody can see. What people's eyes do that one can see:
##  - THEY READ WHAT THEY LOOK AT. An eye never rests on one spot of a thing: it hops between a few spots of it, two or three quick hops and then a longer look, most often back to the middle. Of all jumps in
##    everyday life a third are under 2 degrees and most of the others under 15 (people filmed with their heads free, Malinov and others; the review PMC3522523). SPOTS below are the spots of one thing; a new thing has new ones.
##    Purpose is the point: eyes that jump at random were called jittery, eyes with a pattern friendly (Lee, Badler and Badler 2002, "Eyes Alive").
##  - A LONG JUMP LANDS A LITTLE SHORT (4 to 9 of 100, now and then over) and a second, tiny one a sixth of a second later puts it right.
##  - THE PUPIL IS NEVER STILL: it breathes by a few of 100, opens as something new catches her and as she works hard, and narrows slowly again.
## The two eyes always move together. Its own dice, so the blinks and the gaze keep theirs. Portable core (no nodes, no rendering). Switch: AO_EYE_LIFE=0 (the eyes before).
extends RefCounted
static var ON := OS.get_environment("AO_EYE_LIFE") != "0"
const D := PI / 180.0
const QUICK := Vector2(0.20, 0.45)      # s between two hops of one reading ...
const HOLD := Vector2(0.6, 1.7)         # ... and the long look after it (up to 2.8 s in the first film: half of the time nobody saw her eyes move; people make two or three jumps a second)
const HOPS := Vector2i(2, 4)
const SPOTS := 4                        # of one thing, the first is its middle
const HOME := 0.38                      # share of the hops that go to the middle
const LEAST := 0.9 * D                  # a hop shorter than this is not worth it
const NEAR := 0.35 * D
const STEP := 0.3                       # share of the hops that are only a small step beside where she looks (0.6 to 1.9 degrees)
const THING := 0.11                     # m: half of what she takes in of a thing ...
const ROOM := Vector2(1.5, 4.5)         # deg: ... and what that may be seen from her eyes
const OPEN := 5.0                       # deg: with nothing there she reads the water
const FLAT := 0.62                      # up and down less than to the sides
const LONG := 5.0 * D                   # a jump of her gaze from here on lands short
const SHORT := Vector2(0.04, 0.09); const OVER := 0.18; const MOST := 2.6 * D
const MENDS := Vector2(0.12, 0.20)      # s until it is put right
var at := Vector2.ZERO                  # rad: how far her eyes are off the middle of the thing (+ right, + up)
var pupil := 1.0                        # times its size at rest
var hops := 0
var _rng := RandomNumberGenerator.new(); var _spots: Array = [Vector2.ZERO]; var _from := Vector2.ZERO; var _to := Vector2.ZERO; var _t := 1.0; var _dur := 0.02; var _next := 0.7; var _left := 2; var _what: Variant = null; var _room := 0.0; var _clock := 0.0; var _wide := 0.0; var _open := 0.0; var _mends := false

func _init(seed_ := 2912) -> void: _rng.seed = seed_

static func dur(way: float) -> float: return 0.021 + 0.0022 * (way / D)      # s: a jump's length sets its time

func _go(to: Vector2) -> void: _from = at; _to = to; _t = 0.0; _dur = dur(at.distance_to(to))

## her gaze jumps: from where to where (yaw, pitch in her head), the time it takes
func jumps(from: Vector2, to: Vector2, takes: float) -> void:
	if not ON: return
	var way := to - from; var miss := Vector2.ZERO
	if way.length() > LONG: miss = -way.normalized() * minf(way.length() * _rng.randf_range(SHORT.x, SHORT.y), MOST) * (-0.6 if _rng.randf() < OVER else 1.0)
	_go(miss); _dur = maxf(takes, 0.01); _mends = miss != Vector2.ZERO; _next = _clock + takes + (_rng.randf_range(MENDS.x, MENDS.y) if _mends else _rng.randf_range(QUICK.x, HOLD.x)); _left = _rng.randi_range(HOPS.x, HOPS.y)

## what: what she looks at (its id, or null), dist: metres to it (0: nothing there), effort 0..1, alert 0..1, busy: her gaze itself is jumping
func step(dt: float, what: Variant, dist: float, effort: float, alert: float, busy: bool) -> void:
	if not ON: return
	_clock += dt
	var room := OPEN if dist <= 0.0 else clampf(rad_to_deg(atan(THING / dist)), ROOM.x, ROOM.y); room *= D * (1.0 - 0.55 * smoothstep(0.3, 0.9, effort))      # hard at work she looks where she goes
	if what != _what or _spots.size() < SPOTS:
		if what != null and what != _what: _wide = 1.0
		_what = what; _spots = [Vector2.ZERO]; var turn := _rng.randf() * TAU
		for i in SPOTS - 1: _spots.append(Vector2.from_angle(turn + TAU * (float(i) + _rng.randf_range(-0.28, 0.28)) / float(SPOTS - 1)) * Vector2(1.0, FLAT) * _rng.randf_range(0.32, 1.0))
	_room = room
	if _t < 1.0:
		_t = minf(1.0, _t + dt / _dur); var q := _t * _t * _t * (10.0 + _t * (6.0 * _t - 15.0)); at = _from.lerp(_to, q)
	elif not busy and _clock >= _next:
		var to := Vector2.ZERO
		if not _mends and not (_rng.randf() < HOME and at.length() > LEAST):
			var best := -1.0      # the spot that is a hop away, at random among them
			for i in _spots.size():
				var p: Vector2 = _spots[i] * _room; var k := _rng.randf() if p.distance_to(at) > LEAST else -1.0
				if k > best: best = k; to = p
			if _rng.randf() < STEP: to = (at + Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, FLAT) * _rng.randf_range(1.0, 1.9) * D).limit_length(_room)
			else: to += Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-FLAT, FLAT)) * NEAR      # never twice on the same dot
		if to.distance_to(at) > 1e-4: _go(to); hops += 1
		if not _mends: _left -= 1
		_mends = false
		var hold := _left <= 0; _next = _clock + _dur + (_rng.randf_range(HOLD.x, HOLD.y) * (1.0 - 0.4 * alert) if hold else _rng.randf_range(QUICK.x, QUICK.y))
		if hold: _left = _rng.randi_range(HOPS.x, HOPS.y)
	_wide *= exp(-dt / 1.6)
	var goal := 0.13 * _wide + 0.09 * smoothstep(0.25, 0.9, effort) + 0.05 * alert; _open += (goal - _open) * (1.0 - exp(-dt / (0.22 if goal > _open else 0.9)))
	pupil = 1.0 + _open + 0.022 * sin(_clock * TAU * 0.113) + 0.018 * sin(_clock * TAU * 0.271 + 1.3) + 0.011 * sin(_clock * TAU * 0.53 + 0.4)

## M04 her fingers have a mind of their own 0.1.0 (28 Dec 2026, Gary: "Feeling of graceful fingers, tactile. She wants to touch. The water. The grass. The surfaces.", "Yes almost as of they have a mind of their own").
## ROOT: every finger was a share of one number for the whole hand. A child's hand is busy: one finger tries the water, the thumb rubs along two fingertips, a wave runs from the little finger to the index finger, and
## when something is near, the fingers find it before the hand does. Two things, both small and each finger by itself, laid over what the hand is doing (hand_rig.gd):
##   play   in the water, now and then, one little gesture (PLAY); which one, when and how large comes from a low-discrepancy row per hand, so no two hands and no two moments repeat, and every tick rate draws the same
##   reach  a surface within REACH of her palm: each finger turns at its knuckle until its tip lies on it, the index finger first; one that cannot get there points at it
## Portable core (no nodes, no rendering): body_rig.gd asks the world where the nearest surface is and hands it in.
extends RefCounted

const PAUSE := Vector2(0.45, 1.9)      # s from one gesture to the next
const LAST := Vector2(0.85, 1.35)      # s a gesture takes
const SIZE := Vector2(0.65, 1.0)       # how large
## [how much each finger bends (index, middle, ring, little finger, thumb; of its whole way), when each begins (of the gesture)]
const PLAY := [
	[[0.26, 0.11, 0.03, 0.0, 0.05], [0.0, 0.05, 0.10, 0.0, 0.0]],            # the index finger tries the water, the next ones give a little
	[[0.04, 0.24, 0.13, 0.04, 0.0], [0.04, 0.0, 0.05, 0.10, 0.0]],           # the middle one does
	[[0.22, 0.24, 0.25, 0.26, 0.10], [0.36, 0.24, 0.12, 0.0, 0.40]],         # a wave from the little finger to the index finger: the water runs through them
	[[0.30, 0.26, 0.06, 0.0, 0.34], [0.0, 0.10, 0.14, 0.0, 0.02]],           # the thumb rubs along two fingertips
	[[-0.05, -0.07, -0.09, -0.12, -0.10], [0.0, 0.06, 0.12, 0.18, 0.08]]]    # they open, one after the other
const REACH := Vector2(0.05, 0.24)     # m from her palm: at x they want nothing else, at y nothing yet
const GAP := 0.004                     # m: a tip lies on a surface (clear of where the soft contact lets go, hand_rig.gd RELEASE_HYST: on it the two see-sawed)
const LIFT := 0.075                    # m: ... and on it the same gestures lift it off a little and set it down again: she feels what it is like
const TURN := Vector2(-14.0, 38.0)     # deg a knuckle turns for it at most, back and toward the palm
const LONG := 0.30                     # the finger stretches by so much of its bend
const LONG_ALONG := 0.65               # ... and by so much on a hand that runs along something
const STANDS := 0.038                  # m/rad: a finger on a hand that runs along something slants to it at least so much that its tip still comes down so fast as its knuckle bends (about 55 deg)
const SLANTS := 900.0                  # deg per m/rad
const COMB := Vector2(-0.07, 0.16)     # of its whole way: how far the leaves hold a finger back, and how much each one gives as leaf after leaf goes by
const EARLY := -20.0                   # deg a knuckle is turned while the hand comes in
const FIRST := [0.07, 0.10, 0.14, 0.19]      # s each finger takes to it, the index finger first
const SLOW := Vector2(2.2, 4.2)        # m/s: at x her fingers still reach, from y the water has them

var t := {"L": 0.0, "R": 0.0}          # s into the gesture (below 0: until it begins)
var n := {"L": 0, "R": 5}
var kind := {"L": 0, "R": 2}
var size := {"L": 0.0, "R": 0.0}
var last := {"L": 1.0, "R": 1.0}
var near := {}                         # per hand [point, normal] of the surface near her palm
var want := {"L": 0.0, "R": 0.0}       # 0..1 how much her fingers want it
var turned := {}                       # deg each knuckle is turned for it
var along := {}                        # per hand 0..1: it runs along something (feel_along.gd)
var past := {}                         # per hand: the way she goes past an edge her hand is on (feel_along.gd), or nothing
var landed := {}                       # per hand 0..1: ... and lies on it; till then her fingers come in open, not bent (a bent finger points straight at it and is snapped back as its tip meets it)
var comb := {}                         # per hand 0..1: it hangs into the tops of the grass; the leaves draw her fingers back, one lets go of a leaf, the next one takes one
var combed := {"L": 0.0, "R": 0.0}     # m of grass it has gone through
var fault := ""

static func _row(i: int, k: float) -> float: return fposmod(0.5 + float(i) * k, 1.0)

## before the fingers are drawn: the hand's own time, and what lies near its palm (hit: {point, normal, dist} or {})
func step(s: String, hit: Dictionary, speed: float, awake: float, dt: float) -> void:
	var x: float = t[s]; x += dt
	if x > float(last[s]):
		var i: int = n[s] + 1; n[s] = i; kind[s] = int(_row(i, 0.7548777) * PLAY.size()) % PLAY.size(); size[s] = lerpf(SIZE.x, SIZE.y, _row(i, 0.5698403)); last[s] = lerpf(LAST.x, LAST.y, _row(i, 0.8191725)); x = -lerpf(PAUSE.x, PAUSE.y, _row(i, 0.6180340))
	t[s] = x; combed[s] = fposmod(float(combed[s]) + speed * dt * float(comb.get(s, 0.0)), 73.1)
	var to := 0.0
	if not hit.is_empty() and hit.has("normal"):
		near[s] = [hit.point, (hit.normal as Vector3).normalized()]; to = (1.0 - smoothstep(REACH.x, REACH.y, float(hit.dist))) * (1.0 - smoothstep(SLOW.x, SLOW.y, speed)) * awake; to = maxf(to, smoothstep(0.0, 0.5, float(along.get(s, 0.0))))      # (a hand on its way to it opens before it is there)
	if fault == "": want[s] = lerpf(want[s], to, 1.0 - exp(-dt / 0.12))
	if want[s] < 0.004 and to <= 0.0: want[s] = 0.0; near.erase(s)

## how much this finger bends by itself now (0 the index finger .. 3 the little finger, 4 the thumb), of its whole way
func play(s: String, i: int) -> float:
	var c: float = comb.get(s, 0.0); var x: float = combed[s]
	return _play(s, i) * (1.0 - float(want[s])) + (COMB.x + COMB.y * sin(TAU * (x / 0.17 + float(i) * 0.31)) * sin(TAU * (x / 0.43 + float(i) * 0.13))) * c if c > 0.0 else _play(s, i) * (1.0 - float(want[s]))
func _play(s: String, i: int) -> float:
	if t[s] <= 0.0 or fault != "": return 0.0
	var g: Array = PLAY[kind[s]]; var x: float = (float(t[s]) / float(last[s]) - float(g[1][i])) / (1.0 - 0.42)
	return float(g[0][i]) * float(size[s]) * smoothstep(0.0, 0.42, x) * (1.0 - smoothstep(0.46, 1.0, x))

## a finger's joint angles (deg) as its reach for the surface has turned them so far
func bent(s: String, i: int, a: Vector3) -> Vector3:
	var l: float = lerpf(LONG, LONG_ALONG, float(along.get(s, 0.0))) * float(want[s]); return Vector3(a.x + float(turned.get(s + str(i), 0.0)), a.y * (1.0 - l), a.z * (1.0 - l))

## ... and one step on. h: its tip over the surface as it is bent now, lever: how fast the tip comes down as the knuckle bends (m/rad, + toward the palm)
func reach(s: String, i: int, h: float, lever: float, dt: float) -> void:
	var key := s + str(i); var w: float = want[s]; var had: float = turned.get(key, 0.0); var to := 0.0; var out: float = along.get(s, 0.0)
	if w > 0.0 and is_finite(h): to = clampf(had + rad_to_deg((h - GAP - LIFT * absf(_play(s, i))) / maxf(lever, 0.02)), TURN.x * (1.0 + out), lerpf(EARLY, TURN.y, float(landed.get(s, 0.0))) if out > 0.0 else lerpf(maxf(0.0, had), TURN.y, smoothstep(0.003, 0.014, lever)))
	if out > 0.0 and w > 0.0: to = maxf(minf(to, had + (lever - STANDS) * SLANTS), TURN.x * (1.0 + 2.5 * out))      # (a finger never stands on it: pushed from its tip it would have to fold over at once, back or under itself)
	to *= w      # (in it: always back out the way it came, never curled round under itself)
	had = lerpf(had, to, 1.0 - exp(-dt / float(FIRST[i]))); turned[key] = 0.0 if absf(had) < 0.02 and to == 0.0 else had

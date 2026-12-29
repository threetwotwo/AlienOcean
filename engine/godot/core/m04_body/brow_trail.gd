## HER BROWS FOLLOW HER EYES (29 Dec 2026, Gary: "Brows: should slightly trail behind where the pupils are going?"). Before, they knew only her mood and her blinks: her eyes went up and her forehead stayed.
##  - In life the brow goes up with the eye as the lid does: about 3 mm for a look far up (28.1 to 31.3 mm above the pupil, PMC3692244), without being asked; hers a little more, or nobody sees it. Down it gives way less.
##  - THE BROW ON THE SIDE SHE LOOKS TO LEADS: it goes first and higher, most of all when she looks into the top corner (Gary, 09:02: "When looking at top corners of the eye, the leading brow should be lifter slightly higher yea?");
##    the other comes LATE later. Both lean a little to that side. Nobody has measured this one: it is how faces are drawn.
##  - The eyes lead: they are there in 30 to 60 ms, the brows set off WAIT later and are there after about a quarter of a second, softly, never past the end. Down they come slower than up.
##  - They follow her gaze, not the small hops of her eyes (eye_life.gd): brows that twitch with every hop look nervous.
## A mood that lifts them already (wonder, a new thing) leaves less to add. Units: 1 = 5 mm, the size of the shapes (tools/girl_light/suit_fine/brows.py). Portable core. Switch: AO_BROWS=0.
extends RefCounted
static var ON := OS.get_environment("AO_BROWS") != "0"
const FULL := 5.0                       # mm
const UP := 3.4; const UP_AT := 0.42    # mm at this many rad (24 deg) of a look up
const DOWN := 1.6; const DOWN_AT := 0.44
const LEAN := 1.5; const LEAN_AT := 0.45 # both brows to the side she looks ...
const NEAR := 0.9; const FAR := -0.4    # mm: ... and the brow on that side up, the other a hair down
const CORNER := 1.7                     # mm: how much higher still the brow on that side goes in the top corner
const WAIT := 0.035; const LATE := 0.03  # s after the eyes; the other brow after the leading one
const HL_UP := 0.055; const HL_DOWN := 0.095      # s, half-life (critically damped)
var l := 0.0; var r := 0.0; var aside := 0.0      # shares of FULL
var _v := Vector3.ZERO; var _was: Array[Vector3] = []      # (age, right, up) of her gaze, newest last

static func _soft(x: float) -> float: return x * (1.5 - 0.5 * x * x) if absf(x) < 1.0 else signf(x)      # straight at the start, flat at the end

static func _spring(x: float, v: float, to: float, hl: float, dt: float) -> Vector2:
	var w := 1.678 / hl; var d := x - to; var j := v + w * d; var e := exp(-w * dt); return Vector2(to + (d + j * dt) * e, (v - w * j * dt) * e)

func _back(age: float) -> Vector3:      # her gaze so long ago
	for i in range(_was.size() - 1, -1, -1): if _was[i].x >= age: return _was[i]
	return _was[0]

func _lift(g: Vector3, own: float, lifted: float) -> float:      # own: +1 the right brow, -1 the left
	var side := _soft(g.y / LEAN_AT) * own; var high := _soft(maxf(g.z, 0.0) / UP_AT)
	return ((UP * high if g.z > 0.0 else DOWN * _soft(g.z / DOWN_AT)) + (CORNER * high * side if side > 0.0 else 0.0)) * (1.0 - 0.6 * clampf(lifted, 0.0, 1.0)) + (NEAR * side if side > 0.0 else -FAR * side)

## gaze: where she looks in her head (rad: + right, + up); lifted: how far her mood has them up already, 0..1
func step(dt: float, gaze: Vector2, lifted: float) -> void:
	if not ON or dt <= 0.0: return
	for i in _was.size(): _was[i].x += dt
	_was.append(Vector3(0.0, gaze.x, gaze.y))
	while _was.size() > 2 and _was[1].x >= WAIT + LATE: _was.pop_front()
	var g := _back(WAIT); var late := _back(WAIT + LATE); var side := _soft(g.y / LEAN_AT)
	var to := Vector3(lerpf(_lift(g, -1.0, lifted), _lift(late, -1.0, lifted), clampf(side, 0.0, 1.0)), lerpf(_lift(g, 1.0, lifted), _lift(late, 1.0, lifted), clampf(-side, 0.0, 1.0)), LEAN * side) / FULL
	var a := _spring(l, _v.x, to.x, HL_UP if to.x > l else HL_DOWN, dt); var b := _spring(r, _v.y, to.y, HL_UP if to.y > r else HL_DOWN, dt); var c := _spring(aside, _v.z, to.z, 0.07, dt)
	l = a.x; r = b.x; aside = c.x; _v = Vector3(a.y, b.y, c.y)

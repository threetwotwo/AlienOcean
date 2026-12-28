## M04 her arms swim her back and sideways 0.1.0 (28 Dec 2026, Gary on her working hands: "Right direction. But also for all 6dof swimming too").
## ROOT: she has one stroke, and it pushes water toward her feet. Backing away her hands lay still before her while something unseen pulled her back at 3 m/s, and going sideways she swam ahead with both arms while she slid to the side.
## Water is pushed the other way than one wants to go. Back: both hands press it away in front of her, open wide, come back edge on (a breaststroke turned round). Sideways: both hands sweep to the side she comes from,
## the leading one reaches out and pulls in before her chest, the other pushes out from there; then both go over edge on and do it again. Rules: plans/girl_body/turn_scull_dec27/SOURCES.md.
## The motor carries her by it (m02 feel_way): she gains speed while they press and loses it while they come back.
## Portable core (no nodes, no rendering). A scull like the one that turns her (turn_scull.gd: the same arm, elbow and palm), but it goes round and round.
extends "res://core/m04_body/turn_scull.gd"

const PERIOD := Vector2(1.70, 1.25)    # s: one round at 1 m/s .. at her cruise
const TAKE_UP := 0.32                  # s: her arms come over to it
const LEAVE := 0.42                    # s: ... and leave it
const TURN_OVER := 0.40                # s: going the other way at once, the two hands change their parts over this
const FIRST := 0.86                    # of the round: she begins with her hands about to take the water
const APART := 0.055                   # of the round: her right hand comes a little after her left; no two hands keep one time
const BACK_ON := Vector2(0.30, 0.75)   # how much of her way is backward
const SIDE_ON := Vector2(0.50, 0.85)   # ... and to the side
## where the wrist is, from its shoulder: [when, out, toward her head, toward her belly] in arm lengths; the round's power is from 0 to POWER
const POWER := 0.42
const LEGS_AHEAD := 0.03
const BACK := [[0.00, 0.36, -0.08, 0.26], [0.14, 0.32, -0.01, 0.48], [0.28, 0.33, 0.04, 0.76], [0.43, 0.38, 0.06, 0.96], [0.56, 0.80, 0.02, 0.60], [0.71, 0.80, -0.18, 0.16], [0.87, 0.50, -0.20, 0.12]]
const LEAD := [[0.00, 0.92, 0.10, 0.22], [0.16, 0.70, 0.08, 0.56], [0.34, 0.12, -0.02, 0.70], [0.50, 0.02, -0.18, 0.58], [0.68, 0.36, -0.20, 0.56], [0.86, 0.80, 0.02, 0.36]]
const FOLLOW := [[0.00, -0.04, -0.02, 0.62], [0.14, 0.22, 0.00, 0.72], [0.28, 0.50, 0.00, 0.68], [0.41, 0.70, -0.04, 0.52], [0.54, 0.70, -0.20, 0.36], [0.70, 0.44, -0.28, 0.38], [0.86, 0.06, -0.18, 0.52]]

var back := 0.0            # 0..1: how much of it is the way back
var lead := {"L": 0.0, "R": 0.0}       # 0..1: this hand leads (sideways)
var _against := Vector3.ZERO      # where the water has to go, seen from her chest
var facing := {"L": Vector3.ZERO, "R": Vector3.ZERO}      # where each palm looks (world)
var rate := 0.0            # rounds a second

## go: which way she wants to swim, in her own heading (x right, y up, z back), nothing: she does not; ok: her arms are hers
func swim(go: Vector3, ok: bool, spd: float, dt: float) -> void:
	var b := smoothstep(BACK_ON.x, BACK_ON.y, go.z); var sd := smoothstep(SIDE_ON.x, SIDE_ON.y, absf(go.x)) * (1.0 - b); var want := ok and b + sd > 0.35
	if w <= 0.0:
		if not want: on = false; u = 0.0; push = 0.0; rate = 0.0; fingers = {}; _was.clear(); _phi.clear(); return
		on = true; _go = 0.0; u = FIRST; size = 1.0; back = b / (b + sd); lead = {"L": 1.0 if go.x < 0.0 else 0.0, "R": 1.0 if go.x > 0.0 else 0.0}
	if want:
		back = move_toward(back, b / (b + sd), dt / TURN_OVER)
		if sd > 0.05:
			for s: String in ["L", "R"]: lead[s] = move_toward(lead[s], 1.0 if (go.x < 0.0) == (s == "L") else 0.0, dt / TURN_OVER)
	if want: _against = _against.move_toward(Vector3(-signf(go.x) * (1.0 - back), 0, -back), dt * 4.0) if w > 0.0 else Vector3(-signf(go.x) * (1.0 - back), 0, -back)
	_go = move_toward(_go, 1.0 if want else 0.0, dt / (TAKE_UP if want else LEAVE)) if on else 0.0; w = smoothstep(0.0, 1.0, _go)
	rate = 1.0 / lerpf(PERIOD.x, PERIOD.y, smoothstep(1.0, 3.4, spd)); u = fposmod(u + rate * dt, 1.0); push = _force(u) * w
	if _go <= 0.0: w = 0.0; on = false

## how hard the hands press at x of the round, mean 1
static func _force(x: float) -> float: var y := x / POWER; return 30.0 * y * y * (1.0 - y) * (1.0 - y) / POWER if y < 1.0 else 0.0

static func _round(keys: Array, x: float) -> Vector3:
	var n := keys.size(); var i := n - 1
	while i > 0 and x < float(keys[i][0]): i -= 1
	var at := func(j: int) -> Vector3: var k: Array = keys[posmod(j, n)]; return Vector3(k[1], k[2], k[3])
	var t := func(j: int) -> float: return float(keys[posmod(j, n)][0]) + floorf(float(j) / n)
	var a: Vector3 = at.call(i); var b: Vector3 = at.call(i + 1); var ta: float = t.call(i); var h: float = t.call(i + 1) - ta; var s := clampf((x - ta) / h, 0.0, 1.0)
	var ma: Vector3 = (b - at.call(i - 1)) / (t.call(i + 1) - t.call(i - 1)) * h; var mb: Vector3 = (at.call(i + 2) - a) / (t.call(i + 2) - ta) * h
	var s2 := s * s; var s3 := s2 * s; return a * (2.0 * s3 - 3.0 * s2 + 1.0) + ma * (s3 - 2.0 * s2 + s) + b * (3.0 * s2 - 2.0 * s3) + mb * (s3 - s2)

## her legs sideways, in leg lengths: [when, down her line, toward her belly (the leading side's leg; the other goes back), apart]
const LEGS := [[0.00, 0.90, 0.40, 0.14], [0.16, 0.965, 0.26, 0.12], [0.32, 0.985, -0.04, 0.08], [0.48, 0.985, -0.08, 0.08], [0.66, 0.95, 0.02, 0.09], [0.84, 0.86, 0.22, 0.12]]
func leg(s: String) -> Vector3:
	var p := _round(LEGS, fposmod(u + LEGS_AHEAD, 1.0)); return Vector3(p.x, p.y if lead[s] > 0.5 else 0.10 - p.y * 0.8, p.z).lerp(Vector3(p.x, 0.06, p.z), 1.0 - absf(float(lead[s]) * 2.0 - 1.0))

## this hand's own moment of the round
func moment(s: String) -> float: return fposmod(u - (APART if s == "R" else 0.0), 1.0)

func _path(s: String, _outer: bool, _up: float) -> Vector3:
	var x := moment(s); return _round(FOLLOW, x).lerp(_round(LEAD, x), smoothstep(0.0, 1.0, lead[s])).lerp(_round(BACK, x), smoothstep(0.0, 1.0, back))
func _begin(_own: Dictionary, _cb: Basis, _up: float, _ln: float) -> void: pass
func _share(_outer: bool) -> float: return w
## the hand that pushes out has its elbow up behind it (only so can a palm look away from her), and drops it on the way back
func _pole(s: String, _outer: bool, _up: float) -> Vector3: return Vector3(0.65, -0.60, -0.45).lerp(Vector3(0.70, 0.55, -0.45), 0.5 + 0.5 * cos(TAU * (moment(s) - 0.18))).lerp(Vector3(0.85, -0.30, -0.30), lead[s]).lerp(Vector3(0.90, -0.45, -0.10), back)
func _press(s: String) -> float: var x := moment(s); return smoothstep(-0.10, 0.02, x if x < 0.7 else x - 1.0) * (1.0 - smoothstep(POWER - 0.06, POWER + 0.08, x if x < 0.7 else x - 1.0))
## while it presses the palm looks the way it goes, the thumb down a little; coming back it lies flat, thin to its way
func _face(s: String, v: Vector3, cb: Basis, sg: float, press_now: float) -> Vector3:
	var b := Vector3(0, -0.25, -0.10).lerp(Vector3(0, -0.20, 0), lead[s]).lerp(Vector3(0, -0.50, -0.25), back); var p := press_now / maxf(w, 0.01)
	var to := (Vector3(0, -1.0, -0.15 * (1.0 - back))).lerp(((cb.inverse() * v).normalized() * 0.35 + _against * 0.65) * smoothstep(0.05, 0.35, v.length()) + b, p); facing[s] = cb * to; return facing[s]
func _hard(_press_now: float, k: float) -> float: return k
func _free() -> float: return 0.0
func _opens(s: String) -> float: var x := moment(s); return smoothstep(0.80, 0.92, x) if x > 0.5 else 1.0 - smoothstep(0.0, 0.12, x)
func alone() -> float: return 0.0
func holds(_sg: float) -> bool: return on

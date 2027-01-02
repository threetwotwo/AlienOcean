## M04 the scull that turns her 0.1.0 (27 Dec 2026, Gary on her new turn from rest: "Yes but arms elbows hands and fingers need to move too. That's where some of the thrust is from").
## At rest nothing but her hands can bring her round. Two oars: her outer arm reaches ahead, its palm takes the water and sweeps it wide out and back to her hip; her inner hand sweeps in under her chin and down (in open
## water), or, low over the sand where there is no room under her, in before her chin and out again into her first stroke. The motor turns her by what the hands do (m02 feel_turn): no sweep, no turn.
## No recorded clip of such a turn was found that a game may use; built from what is measured on swimmers' hands (plans/girl_body/turn_scull_dec27/SOURCES.md): the palm square to its way (most drag), the elbow bent about
## 70 degrees in mid pull and long at both ends, fingers a little apart, never flat and stiff, the hand trailing behind its wrist and flicking through at the end.
## Portable core (no nodes, no rendering). Works on the finished swimming pose, before her reflexes: a hand that is on the sand stays there until its reflex lets it go.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const LEAST := Vector2(0.24, 0.90)     # rad still to turn: under x she needs no scull, from y it is a full one
const TIME := Vector2(0.85, 1.15)      # s: a small turn's scull, a turn right round's
const AGAIN := 0.80                    # rad: so much left after one scull asks for another
const COAST := 0.30                    # s: she turns on for this long by herself
const TURNED := 0.30                   # rad past her way: she wants to go the other way round, her arms let go
const SWEEP := Vector2(0.05, 0.66)     # of the scull: her hands have the water from x to y (feel_turn)
const TRAIL := Vector3(0.44, -0.80, 0.02)   # and back beside her, where her first stroke takes them over
const CATCH := 1.0                     # of the way to where a hand would take the water it goes there (0.8 until 29 Dec 2026: her hands now scull at rest between her side and before her, so it may have to come in from beside her first),
const CATCH_IN := 0.5                  # ... her inner hand in open water half of it: it may sweep in from where it is
const KEY := 0.16                      # of the scull: about then her hands are there
const REACH_V := 1.1                   # m/s: no faster on average does a hand go there (2.4 until 29 Dec 2026: from beside her it shot there, 42 mm out of line in a tick); from far behind her it takes longer before the scull begins
const HAND_ON := 0.72                  # of the scull: from here on her arms may go on into her first stroke
const HAND_ON_LOW := 0.52              # ... her inner arm at the sand sooner: out from under her chin it goes straight on
const LET_GO := 0.18                   # s: the stick let go, her arms leave it over this
## where the wrist is, from its shoulder: [when (of the scull), out, toward her head, toward her belly] in arm lengths
## (lying along her way; hanging upright the same two sweeps run level round her, before her chest)
const OUTER := [[0.14, 0.44, 0.78, 0.10], [0.38, 0.78, 0.26, 0.14], [0.56, 0.62, -0.34, 0.16], [0.76, 0.52, -0.70, 0.04]]
const OUTER_UP := [[0.16, 0.18, 0.06, 0.80], [0.36, 0.72, -0.18, 0.40], [0.56, 0.90, -0.36, -0.08], [0.78, 0.54, -0.68, -0.02]]
const INNER := [[0.14, 0.22, 0.80, 0.24], [0.40, -0.26, 0.50, 0.44], [0.60, -0.12, -0.08, 0.52], [0.80, 0.34, -0.60, 0.24]]
const INNER_UP := [[0.17, 0.62, -0.24, 0.44], [0.36, 0.40, -0.14, 0.62], [0.56, -0.10, -0.06, 0.64], [0.80, 0.34, -0.62, 0.26]]      # (28 Dec 2026: her hands float lower at rest, so it sweeps in lower; it first had to climb, its palm edgeways to its way)
const INNER_LOW := [[0.18, 0.38, 0.74, 0.28], [0.44, 0.02, 0.78, 0.24], [0.60, 0.20, 0.78, 0.20], [0.76, 0.58, 0.62, 0.14]]      # low over the sand it comes in before her chin and goes out again the way it came: under her there is no room for it
const ROOM := Vector2(0.38, 0.60)      # m under her chest: at x her inner hand keeps out from under her, from y it sweeps through there
const HAND_OVER := 0.075               # m: a wrist stays this far over the sand
const PALM := 0.95                     # how far the palm turns to face its way (0.85 until 28 Dec 2026: 59 to 61 deg off it by where in a breath she set off, test_girl_weight G8 asks 60)
const TURN := Vector2(0.0, 3.05)       # rad: the forearm's roll at most, from the thumb out to the thumb in
const ROLL := 14.0                     # rad/s it turns at most
const LAG := 0.30                      # rad: the hand trails behind its wrist while it pushes, and flicks through after

var leads := OS.get_environment("AO_GIRL_HANDS_WORK") != "0"      # (28 Dec) her hands lead (hand_water.gd bends the wrists); without: they trail
var on := false
var u := 0.0
var side := 1.0            # +1: she turns to her left, her right arm is the outer one
var size := 0.0
var w := 0.0               # 0..1: the scull's share of her arms
var push := 0.0            # 0..1: how hard her hands push now
var fingers := {}          # "L", "R" -> Vector2(how much the hand presses, how far it opens for the water)
var _t := 1.0
var _go := 1.0
var _u0 := 0.0
var _from := {}
var _low := 0.0
var swept := 0.0           # m her hands swept toward her feet in this step while they pushed: what carries her ahead (m02 ARM_PULL_K)
var _was := {}
var _since := 99.0
var _phi := {}

## the water comes on to the hand, holds it, lets it go
static func _swell(x: float) -> float: return smoothstep(0.0, 0.28, x) * (1.0 - smoothstep(0.68, 1.0, x))

func clear() -> void: _since = 0.0 if on else _since; on = false; w = 0.0; push = 0.0; u = 0.0; fingers = {}; _was.clear(); _phi.clear()

## left: rad she still has to turn (+ to her left), rate: how fast she does already, asks: the stick is held, still: 0..1 how much she turns from rest, busy: her arms are wanted elsewhere, room: m under her chest
func clock(left: float, rate: float, asks: bool, still: float, busy: bool, room: float, dt: float) -> void:
	if not on:
		_since = _since + dt
		if not (asks and not busy and still > 0.5 and absf(left) > LEAST.x): return
		if left * rate > 0.0 and absf(left) - absf(rate) * COAST < (AGAIN if _since < 1.0 else LEAST.x): return     # what she has will carry her round
		on = true; u = 0.0; side = signf(left); size = smoothstep(LEAST.x, LEAST.y, absf(left)); _t = lerpf(TIME.x, TIME.y, smoothstep(0.6, 2.4, absf(left))); _go = 1.0; _from = {}; _u0 = 0.0; _low = 1.0 - smoothstep(ROOM.x, ROOM.y, room)
		if _low > 0.5: u = 0.5 * SWEEP.x      # her hands are at the sand already: no reaching for the water
	_go = move_toward(_go, 1.0 if asks and not busy and left * side > -TURNED else 0.0, dt / LET_GO)
	u += dt / _t; push = _swell((u - SWEEP.x) / (SWEEP.y - SWEEP.x)) * _go
	w = smoothstep(_u0, _u0 + 0.14, u) * (1.0 - smoothstep(0.80, 1.0, u)) * smoothstep(0.0, 1.0, _go)
	if u >= 1.0 or _go <= 0.0: clear()

func _at(keys: Array, p0: Vector3, x: float, near := CATCH) -> Vector3:
	var t := [_u0]; var p := [p0]
	for k: Array in keys: t.append(k[0]); p.append(Vector3(k[1], k[2], k[3]))
	t.append(1.0); p.append(TRAIL)
	p[1] = p0.lerp(p[1], near)
	var i := 0
	while i < t.size() - 2 and x > t[i + 1]: i += 1
	var a: Vector3 = p[i]; var b: Vector3 = p[i + 1]; var h: float = t[i + 1] - t[i]; var s := clampf((x - float(t[i])) / h, 0.0, 1.0)
	var ma: Vector3 = Vector3.ZERO if i == 0 else (b - (p[i - 1] as Vector3)) / (float(t[i + 1]) - float(t[i - 1])) * h
	var mb: Vector3 = Vector3.ZERO if i + 2 >= p.size() else ((p[i + 2] as Vector3) - a) / (float(t[i + 2]) - float(t[i])) * h
	var s2 := s * s; var s3 := s2 * s; return a * (2.0 * s3 - 3.0 * s2 + 1.0) + ma * (s3 - 2.0 * s2 + s) + b * (3.0 * s2 - 2.0 * s3) + mb * (s3 - s2)

## 0..1: how far it is her hands alone that turn her; as they let the water go her strokes steer her as ever
func alone() -> float: return (1.0 - smoothstep(SWEEP.y, SWEEP.y + 0.20, u)) * _go if on else 0.0

func _way(outer: bool, from: Vector3, x: float, up: float) -> Vector3:
	if outer: return _at(OUTER, from, x).lerp(_at(OUTER_UP, from, x), up)
	return _at(INNER, from, x).lerp(_at(INNER_UP, from, x, CATCH_IN), up).lerp(_at(INNER_LOW, from, x), _low)

## this arm is the scull's yet, her first stroke waits
func holds(sg: float) -> bool: return on and u < (HAND_ON_LOW if _low > 0.5 and sg != side else HAND_ON)

## what makes it the scull that turns her; water_ways.gd goes other ways with the same arms
func _begin(own: Dictionary, cb: Basis, up: float, ln: float) -> void:
	if not _from.is_empty(): return
	for s: String in ["L", "R"]:
		var sg := -1.0 if s == "L" else 1.0; var d0: Vector3 = ((own["arm" + s] as Dictionary).eff as Vector3) - (own["shoulder" + s] as Vector3); _from[s] = Vector3(d0.dot(cb.x) * sg, d0.dot(cb.y), -d0.dot(cb.z)) / ln
		var at := _way(sg == side, _from[s], KEY, up); _u0 = minf(_u0, KEY - (at - (_from[s] as Vector3)).length() * ln / REACH_V / _t)
	if _low < 0.5: u += _u0; w = smoothstep(_u0, _u0 + 0.14, u)
	else: _u0 = 0.0
func _path(s: String, outer: bool, up: float) -> Vector3: return _way(outer, _from[s], u, up)
func _share(outer: bool) -> float: return w * lerpf(0.55, 1.0, size) * (1.0 if outer else 1.0 - _low * smoothstep(HAND_ON_LOW + 0.02, HAND_ON_LOW + 0.26, u))
## the elbow's side. Her outer one hanging upright: out beside her, no higher than her shoulder (0.70, 0.60 until 29 Dec 2026: with her elbows hanging at rest it flew up 24 cm past her ear and the hand hung behind, then shot)
func _pole(_s: String, outer: bool, up: float) -> Vector3: return Vector3(0.75, 0.15, -0.55).lerp(Vector3(0.85, 0.10, -0.35), up) if outer else Vector3(0.90, 0.10, -0.35)
func _press(_s: String) -> float: return smoothstep(SWEEP.x - 0.06, SWEEP.x + 0.10, u) * (1.0 - smoothstep(SWEEP.y - 0.06, SWEEP.y + 0.08, u))
## which way the palm turns, and how surely
func _face(_s: String, v: Vector3, _cb: Basis, _sg: float, _press_now: float) -> Vector3: return v
func _hard(press_now: float, _k: float) -> float: return press_now
func _free() -> float: return smoothstep(0.86, 1.0, u)      # its own hand again
func _opens(_s: String) -> float: return smoothstep(0.02, 0.12, u) * (1.0 - smoothstep(SWEEP.x, SWEEP.x + 0.12, u))

## her arms at this moment of the scull laid over the pose she has
func pose(own: Dictionary, rig, get_floor, dt: float) -> Dictionary:
	swept = 0.0
	if not on or w <= 0.0: fingers = {}; return own
	var out := own.duplicate(); var cb := (own.chestMat as Transform3D).basis.orthonormalized(); var ln: float = rig.upper_arm_len + rig.forearm_len
	var up := smoothstep(0.35, 0.85, cb.y.y)
	_begin(own, cb, up, ln)
	for s: String in ["L", "R"]:
		var sg := -1.0 if s == "L" else 1.0; var sh: Vector3 = own["shoulder" + s]; var arm: Dictionary = own["arm" + s]; var f := Basis(cb.x * sg, cb.y, -cb.z)      # out, toward her head, toward her belly
		var mine := ((arm.eff as Vector3) - sh); var now := Vector3(mine.dot(f.x), mine.dot(f.y), mine.dot(f.z)) / ln
		var outer := sg == side; var p := _path(s, outer, up)
		var k := _share(outer); p = p.limit_length(0.97)
		if whole and k <= 0.0: _phi.erase(s); _was.erase(s); continue      # (an arm it has nothing to do with stays as it is)
		# from her own arm to the scull and back round the shoulder, not through it
		var a := now.length(); var b := p.length(); var d := now.normalized().slerp(p.normalized(), k) if now.normalized().dot(p.normalized()) > -0.98 else p.normalized()
		var at := sh + f * (d * lerpf(a, b, k) * ln)
		if get_floor != null:
			var fy: float = get_floor.call(at.x, at.z)
			if is_finite(fy) and fy < sh.y: var h := at.y - (fy + HAND_OVER); at.y += (0.5 * (h + sqrt(h * h + 0.0009)) - h) * smoothstep(0.0, 0.3, k)      # (1 Jan 2027: a knob of rock that hangs over her hand is no ground under it: her hand sprang 28 cm up for one tick)
		at = _off(s, at, k)
		# the elbow high: out and toward her back, leading
		var pole := f * _pole(s, outer, up); var mid: Vector3 = (arm.mid as Vector3) - (sh + arm.eff) * 0.5; if mid.length() > 1e-3: pole = _elbow(s, sh, arm.eff, at, mid, pole, f.x, k)
		var ik := BM.two_bone(sh, at, BM.anat_pole(sh, at, sh + pole, cb.x * sg, cb.y, -cb.z), rig.upper_arm_len, rig.forearm_len, 0.992, 0.01, 142.0); var na := arm.duplicate(); na.merge(ik, true); out["arm" + s] = na
		# the palm square to its way as she feels it, against her own chest: the better the hand holds the water, the less it moves through it and the more she turns about it
		var rel: Vector3 = cb.inverse() * ((ik.eff as Vector3) - (own.chestPos as Vector3)); var v: Vector3 = cb * (rel - (_was[s] as Vector3)) / maxf(dt, 1e-4) if _was.has(s) else Vector3.ZERO; _was[s] = rel
		var fd: Vector3 = ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized(); var hb: Basis = (own["hand" + s + "Mat"] as Transform3D).basis.orthonormalized(); var fd0: Vector3 = ((arm.eff as Vector3) - (arm.mid as Vector3)).normalized()
		hb = Basis(Quaternion(fd0, fd)) * hb if fd0.dot(fd) > -0.98 else hb
		var press := _press(s) * k; var c := _face(s, v, cb, sg, press); c -= fd * c.dot(fd); swept += maxf(0.0, -v.dot(cb.y)) * dt * press
		# by the forearm's own roll, inside what a person's forearm can do, never the short way round through the forbidden side
		var hinge := _hinge(sh, ik, sg)
		if hinge.length() > 0.5:
			var bent := (hinge.cross(fd) * -sg).normalized(); if bent.dot(((ik.mid as Vector3) - sh).normalized()) > 0.0: bent = -bent
			var its := NAN; var r0: Vector3 = hb.x * -sg; var f0 := _roll(r0 - fd * r0.dot(fd), hinge, bent); var rest: Basis = _hand(f0, hinge, bent, fd, sg).inverse() * hb
			var to := f0; var hard := _hard(press, k) * PALM * smoothstep(0.05, 0.40, c.length())
			if hard > 1e-3: to = lerpf(to, _roll(fd.cross(c.normalized()) * sg, hinge, bent), 1.0 if whole else hard)
			if whole:
				var tw := Quaternion(rest.orthonormalized()); var turn := wrapf(2.0 * atan2(tw.y, tw.w), -PI, PI); rest = Basis(Vector3.UP, -turn) * rest; f0 += turn; if _phi.has(s): f0 = float(_phi[s]) + wrapf(f0 - float(_phi[s]), -PI, PI)
				its = f0; if _phi.has(s): f0 = clampf(f0, minf(TURN.x, float(_phi[s])), maxf(TURN.y, float(_phi[s])))      # (29 Dec 2026: no farther than its stop. Followed past it the hand was brought back by the other end, body_rig.gd _forearm_roll, 40 deg in a step, and its fingers dipped 3 cm into the sand)
				to = lerpf(f0, to, hard) if hard > 1e-3 else f0
			if not _phi.has(s): _phi[s] = f0
			_phi[s] = float(_phi[s]) + clampf((to - float(_phi[s])) * (1.0 - exp(-dt / 0.035)), -ROLL * dt, ROLL * dt)
			var free := _free()
			if whole: f0 = its; free = 1.0 - smoothstep(0.0, 0.35, k)
			hb = _hand(lerpf(_phi[s], f0, free), hinge, bent, fd, sg) * Basis(Quaternion().slerp(rest.orthonormalized().get_rotation_quaternion(), 1.0 - 0.8 * _hard(press, k)) * Quaternion(Vector3.RIGHT, (0.0 if leads else LAG) * _flick() * press))
		out["hand" + s + "Mat"] = Transform3D(hb, ik.eff)
		fingers[s] = Vector2(press, _opens(s) * k)
	return out

## where the elbow stands on the way from her own arm to the scull (mid: her own arm's elbow, off the line from shoulder to wrist)
func _elbow(_s: String, _sh: Vector3, _eff: Vector3, _at: Vector3, mid: Vector3, pole: Vector3, _out: Vector3, k: float) -> Vector3: return mid.normalized().slerp(pole.normalized(), k) if mid.normalized().dot(pole.normalized()) > -0.98 else pole
## the elbow's hinge, pointing out from her side; zero for a straight arm
static func _hinge(sh: Vector3, ik: Dictionary, sg: float) -> Vector3:
	var h := ((ik.mid as Vector3) - sh).normalized().cross(((ik.eff as Vector3) - (ik.mid as Vector3)).normalized()); return h.normalized() * sg if h.length() > 0.05 else Vector3.ZERO

## how far the forearm is rolled for this thumb side: 0 palm up along the hinge, 90 neutral, 180 palm down (body_rig.gd _fa_phi)
static func _roll(thumb: Vector3, hinge: Vector3, bent: Vector3) -> float:
	var m := (TURN.x + TURN.y) * 0.5; return clampf(m + wrapf(atan2(thumb.dot(bent), thumb.dot(hinge)) - m, -PI, PI), TURN.x, TURN.y)

static func _hand(roll: float, hinge: Vector3, bent: Vector3, fd: Vector3, sg: float) -> Basis:
	var x := (hinge * cos(roll) + bent * sin(roll)) * -sg; return Basis(x, fd, x.cross(fd)).orthonormalized()

## true: her own hand may be rolled past what a forearm rolls (it is brought back later, body_rig.gd FA_RANGE), and its roll is followed all the way, or it jumps to the other stop there
var whole := false
## her wrist kept off what is beside her (feel_along.gd)
func _off(_s: String, at: Vector3, _k: float) -> Vector3: return at

## +1 while the water holds the hand back, -1 as it lets go of it
func _flick() -> float:
	var x := (u - SWEEP.x) / (SWEEP.y - SWEEP.x); return 1.0 - 2.0 * smoothstep(0.72, 1.05, x)

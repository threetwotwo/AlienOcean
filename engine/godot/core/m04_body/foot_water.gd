## M04 her feet at work on the water 0.1.0 (28 Dec 2026, Gary on her new hands: "Feet can use same treatment. See where feet can add little fast kicks/ scully", "One coeherent motion from top to toe").
## ROOT: her legs knew one thing, the swimmer's big frog kick, and both did it at once. Between two kicks, sideways, backing away and hanging still they were carried along: an ankle moved by 8 degrees in
## eight seconds, both feet at one time. A swimmer's feet are never done: they fill in what the hands leave.
##  - THE RULE: hands and feet take turns. While her hands press, her legs stream or gather; while her hands come back, her feet go on with small fast kicks (3 a second, one foot, then the other).
##  - ONE WAVE: a kick begins at the hips and goes down through the knee, the ankle and the toes, each a little after the one before; a turn runs down her the same way, so her feet arrive last.
##  - HER BACK PASSES IT ON: what the hands do bends her trunk from the chest down, joint after joint, into her hips and legs: it arches as she pulls and rounds as she rides, folds as she pushes herself back, swings aside as she goes aside.
##  - SCULLING: hanging still, each foot draws a small round of its own under her, the sole tilted to its way like her palms, two of their rounds to one of her hands'.
##  - HER SMALL KICKS HOLD HER UP (28 Dec, Gary: "the girl should slowly sink and then that's when the little kicks fire. Now the kicks have no job."): a handful comes when she has sunk so far under the depth she
##    wants, and goes on until she is up again (m02 _rest_step gives her weight and takes their push). A body nobody weighs (no "sag") still has them by the clock, as before.
##  - NEVER STILL: the water always moves an ankle and the toes a little.
## Joints stay inside a person's range (SOURCES.md, "HER FEET"). Last on the drawn legs, before the fingers; the ground's and the sand's legs are not touched. Portable core (no nodes, no rendering). AO_GIRL_FEET_WORK=0 = without.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const D := PI / 180.0
const RATE := Vector2(2.3, 3.2)         # small kicks a second (both ways of one foot): slowly .. at her cruise
const HIP := 12.5                       # deg a small kick swings the thigh to and fro
const KNEE := Vector2(14.0, 20.0)       # ... the knee: so much more bent, and to and fro
const ANKLE := 21.0                     # ... the ankle
const TOES := 15.0                      # ... the toes
const LATE := Vector3(0.35, 0.75, 1.35) # rad of the kick: knee, ankle and toes come after the hip
const ROLL := 4.0                       # deg her hips roll with them
const SHARE := 0.10                     # of what carries her ahead: the small kicks between two strokes (m02 _stroke_drive)
const SCULL := 0.86                     # rounds a second her feet draw, hanging still
const ROUND := Vector3(9.0, 10.0, 4.0)  # deg of that round: the knee, the thigh about itself, the hip
const TILT := 15.0                      # deg the sole tilts to its way
const BURST := Vector2(2.0, 4.6)        # s from one handful of quick kicks to the next, hanging still
const BURST_T := Vector2(0.75, 1.25)    # s it lasts
const SUNK := Vector2(0.13, 0.21)       # m she has sunk when she kicks herself up again: never twice the same
const FALLS := 0.13                     # m/s: ... or she sinks faster than this
const UP := Vector2(0.015, 0.75)        # m over her depth and s ahead: she stops kicking so early that she comes to rest up there
const UP_T := Vector2(0.65, 3.5)        # s a handful lasts at least, at most
const UP_AMP := 0.92; const UP_HZ := 2.9     # how large and how fast these are: more than the ones by the clock, they carry her
const EVEN := 0.318                     # `push` at its fullest, on average
const TURN := 13.0                      # deg each leg sweeps, one ahead and one back, as she turns from rest
const DRAG := 0.17                      # rad an ankle gives per m/s the water comes at the foot
const DRAG_MOST := 0.38
const TRAIL := Vector3(0.085, 0.10, 0.11)   # rad per rad/s of her turning: how far thigh, knee and foot stay behind
const TRAIL_MOST := 0.20
const TRAIL_T := Vector3(0.10, 0.17, 0.24)  # s: ... each later than the one above it
const BACK_LATE := 0.045                 # of her stroke: the waist, the loins and the hips each so much later than the joint above
const WAVE := Vector3(8.5, 7.5, 8.0)    # deg her trunk bends in all: ahead (to and fro), pushing herself back (fore), aside (to the side)
const HANG := Vector3(3.6, 6.5, 7.0)    # ... hanging still: fore, aside, about her length
const COUNTER := 0.42                   # of that her chest and head go the other way: a body in the water turns about its middle
const TRUNK := Vector3(0.05, 0.08, 0.06)    # rad per rad/s of her turning her hips stay behind her chest (nose up, about her length, to the side)
const TRUNK_MOST := 0.14
const KNEE_IN := Vector2(3.0, 82.0)     # deg (further shut the thick trousers press into each other)
const ANKLE_IN := Vector2(34.0, 106.0)  # deg between shin and foot: pointed .. drawn up
const TOE_IN := Vector2(-28.0, 24.0)    # deg: curled .. bent back
const LOW := Vector2(0.24, 0.62)        # m her lower foot is over the sand: at x her legs keep still
const HAND_OVER := 0.20                 # s: something else takes her legs (a creature she holds on to, the ground), or gives them back
const HEAVY := 55.0                     # 1/s: a leg in a thick suit has weight and stands in water: it never starts or stops in one picture (the stroke's own legs come 1/30 s later)
const APART := 0.105                    # m her ankles keep apart
## how much of the small kicks: ahead, by the moment of her stroke [when, how much] (0 her hands' pull ends, 0.04 to 0.20 the big kick); back and sideways by the moment of the round (her hands press till 0.42)
const AHEAD := [[0.0, 0.0], [0.17, 0.0], [0.25, 1.0], [0.52, 0.95], [0.66, 0.0], [1.0, 0.0]]
const BACK := [[0.0, 0.25], [0.12, 0.15], [0.34, 0.25], [0.48, 1.0], [0.86, 0.95], [1.0, 0.25]]
const ASIDE := [[0.0, 0.0], [0.30, 0.15], [0.42, 0.85], [0.66, 0.75], [0.84, 0.1], [1.0, 0.0]]

var ph := 0.0                # rounds of the small kicks
var amp := 0.0               # 0..1 how large they are now
var hz := 2.6
var sph := 0.0               # rounds of the scull
var work := 0.0              # how much of her feet's work is on (tests)
var push := 0.0              # 0..1 the small kicks' push now
var more := {}               # small_moments.gd: "L", "R" -> deg [thigh ahead, knee, ankle, toes, out]
var mix := [0.0, 0.0, 0.0, 0.0, 0.0]      # how much she swims ahead, back, aside, hangs still, turns from rest now (hip_lead.gd)
var _t := 0.0
var _free := 0.0
var _off := 0.0              # rounds her feet are ahead of her hands, still to be given back
var _n := 0                  # which stroke or burst
var _u := 0.0
var _next := 1.2
var _left := 0.0
var _amp_v := 0.0
var _s := {}
var _was := {}
var _turned := Vector3.ZERO

static func _at(tab: Array, u: float) -> float:
	for i in tab.size() - 1:
		if u <= float(tab[i + 1][0]): return lerpf(tab[i][1], tab[i + 1][1], smoothstep(float(tab[i][0]), float(tab[i + 1][0]), u))
	return tab[-1][1]
static func _row(i: int, k: float) -> float: return fposmod(0.5 + float(i) * k, 1.0)
## her legs as the stroke hands them over, each joint with its weight (turned against her hips; bone lengths stay)
func _weigh(skel: Dictionary, pb: Basis, f: float, dt: float) -> void:
	var ex := exp(-HEAVY * dt)
	for sd: String in ["l", "r"]:
		var old := (skel["thigh_" + sd] as Transform3D).origin; var spot := old; var D := Basis()
		for b: String in ["thigh_" + sd, "calf_" + sd, "foot_" + sd, "ball_" + sd]:
			var x: Transform3D = skel[b]; spot += D * (x.origin - old); old = x.origin
			var to := (pb.inverse() * x.basis.orthonormalized()).get_rotation_quaternion(); var had: Array = _s.get(b, [to, Vector3.ZERO])
			var gap: Quaternion = (had[0] as Quaternion) * to.inverse(); if gap.w < 0.0: gap = -gap
			var e := Vector3(gap.x, gap.y, gap.z); e *= 2.0 * atan2(e.length(), gap.w) / maxf(e.length(), 1e-9)
			var j := ((had[1] as Vector3) + e * HEAVY) * dt; var spin := ((had[1] as Vector3) - j * HEAVY) * ex; e = (e + j) * ex; var n := e.length()
			_s[b] = [(Quaternion(e / n, n) * to).normalized() if n > 1e-7 else to, spin]
			D = pb * Basis(e / n, n * f) * pb.inverse() if n > 1e-7 else Basis(); skel[b] = Transform3D(D * x.basis, spot)
func _spring(key: String, to: float, hl: float, dt: float) -> float:
	var q: Vector2 = _s.get(key, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, hl, dt); _s[key] = q; return q.x
## x inside lim, slower and slower as it comes near (a joint has no wall)
static func _within(x: float, lim: Vector2, soft: float, soft_hi := 0.0) -> float:
	var up := maxf(soft, soft_hi); var hi := lim.y - up; var lo := lim.x + soft
	if x > hi: return hi + up * (1.0 - exp(-(x - hi) / up))
	if x < lo: return lo - soft * (1.0 - exp(-(lo - x) / soft))
	return x

## skel: her finished legs; scull: turn_scull.gd; ways: water_ways.gd; hold: 0..1 how much she hangs still, its way: her hands' scull (-1 in .. 1 out); swim as hand_water.gd's; free: 0..1 how far nothing else wants her legs
func step(skel: Dictionary, scull, ways, swim: Dictionary, hold: float, hands: float, free: float, get_floor, dt: float) -> void:
	_t += dt; _free = move_toward(_free, clampf(free, 0.0, 1.0), dt / HAND_OVER); var f := _free * _free * (3.0 - 2.0 * _free)
	if f <= 0.001: amp = 0.0; _amp_v = 0.0; work = 0.0; push = 0.0; _s.clear(); _was.clear(); return
	var pel: Transform3D = skel["pelvis"]; var pb := pel.basis.orthonormalized()
	_weigh(skel, pb, f, dt)
	if get_floor != null:
		var over := INF
		for sd in ["l", "r"]:
			var a: Vector3 = (skel["foot_" + sd] as Transform3D).origin; var b: Vector3 = (skel["ball_" + sd] as Transform3D).origin; var fy: float = get_floor.call(a.x, a.z)
			if is_finite(fy): over = minf(over, minf(a.y, b.y) - fy)
		f *= smoothstep(LOW.x, LOW.y, over) if is_finite(over) else 1.0
	var v: float = float(swim.get("v", 0.0)); var u: float = float(swim.get("u", 0.0))
	var t: float = float(scull.w) if scull.on else 0.0; var y: float = (float(ways.w) if ways != null and ways.on else 0.0) * (1.0 - t); var yb: float = y * (float(ways.back) if y > 0.0 else 0.0); var ys := y - yb
	var c: float = clampf(float(swim.get("w", 0.0)), 0.0, 1.0) * (1.0 - t) * (1.0 - y); var h := clampf(hold, 0.0, 1.0) * (1.0 - t - y - c); var rest := maxf(0.0, 1.0 - t - y - c - h); mix = [c, yb, ys, h, t]
	# ---- how much of the small kicks now
	if u < _u - 0.5: _n += 1
	_u = u
	if h > 0.5:
		if swim.has("sag"):
			var low: float = swim.sag; var goes: float = swim.climbs; _next = maxf(0.0, _next - dt)
			if _left <= 0.0 and _next <= 0.0 and (low > lerpf(SUNK.x, SUNK.y, _row(_n + 1, 0.5698403)) or low > 0.03 and goes < -FALLS): _n += 1; _left = UP_T.y
			elif _left > 0.0 and _left < UP_T.y - UP_T.x and low - goes * UP.y < -UP.x: _left = 0.0; _next = 0.4
		else: _next -= dt
		if not swim.has("sag") and _next <= 0.0 and _left <= 0.0: _n += 1; _left = lerpf(BURST_T.x, BURST_T.y, _row(_n, 0.7548777)); _next = _left + lerpf(BURST.x, BURST.y, _row(_n, 0.5698403))
	_left = maxf(0.0, _left - dt)
	var some := lerpf(0.72, 1.0, _row(_n, 0.6180340)); var moment: float = ways.moment("L") if y > 0.0 else 0.0
	var want := c * _at(AHEAD, u) * some + yb * _at(BACK, moment) * 0.9 + ys * _at(ASIDE, moment) * 0.8 + h * ((UP_AMP if swim.has("sag") else 0.55) if _left > 0.0 else 0.0) + t * 0.5 * smoothstep(0.55, 0.80, float(scull.u)) + rest * 0.30 * smoothstep(0.4, 1.6, v)
	if amp < 0.03 and want > 0.05: ph = floorf(ph) + (0.0 if _n % 2 == 0 else 0.5)      # (a handful begins with one foot, the next with the other)
	var a2 := BM.Crit.step(amp, _amp_v, want * f, 0.0, 0.07, dt); amp = maxf(0.0, a2.x); _amp_v = a2.y
	hz = lerpf(hz, lerpf(lerpf(RATE.x, UP_HZ, h if swim.has("sag") else 0.0), RATE.y, smoothstep(0.6, 3.0, v)) * lerpf(0.92, 1.08, _row(_n, 0.4142136)), 1.0 - exp(-dt / 0.2)); ph += hz * dt
	# ---- her feet's scull keeps time with her hands': two rounds to one of theirs
	var had: float = _s.get("hand", Vector2.ZERO).x; _s["hand"] = Vector2(hands, 0.0); var catch_up := _off * (1.0 - exp(-dt / 0.45)); _off -= catch_up; sph += SCULL * dt - catch_up
	if h > 0.5 and had * hands <= 0.0 and absf(had - hands) > 1e-5: _off = clampf(wrapf(sph - 0.10, -0.5, 0.5), -0.16, 0.16)
	# ---- her turning, felt later and later down her legs
	var r: Vector3 = swim.get("turn", Vector3.ZERO); work = f; push = 0.0
	var lat := [0.0, 0.0, 0.0]; var fore := [0.0, 0.0, 0.0]
	for j in 3:
		lat[j] = clampf(_spring("lat%d" % j, -r.z, TRAIL_T[j], dt) * TRAIL[j], -TRAIL_MOST, TRAIL_MOST) * f; fore[j] = clampf(_spring("fore%d" % j, r.x, TRAIL_T[j], dt) * TRAIL[j], -TRAIL_MOST, TRAIL_MOST) * f * (1.0 - 0.6 * c)
	# ---- her back passes on what her hands do, from the chest down: [fore, about her length, aside], added up joint after joint
	var ch: Transform3D = skel["spine_03"]; var cb := ch.basis.orthonormalized(); var from: float = float(ways.lead.L) - float(ways.lead.R) if ys > 0.0 else 0.0
	var gone := Vector3(clampf(_spring("tx", -r.x, 0.06, dt) * TRUNK.x, -TRUNK_MOST, TRUNK_MOST), clampf(_spring("ty", -r.y, 0.06, dt) * TRUNK.y, -TRUNK_MOST, TRUNK_MOST), clampf(_spring("tz", -r.z, 0.06, dt) * TRUNK.z, -TRUNK_MOST, TRUNK_MOST)) * f
	var bent := Vector3.ZERO; var spot := ch.origin; var old := ch.origin; var turned := Basis()
	for j in 3:
		var late := BACK_LATE * float(j); var hq := TAU * (sph * 0.5 - late * 1.6)
		bent += (Vector3(c * WAVE.x * cos(TAU * (u - 0.27 - late)) + yb * WAVE.y * cos(TAU * (moment - 0.30 - late)) + h * HANG.x * sin(2.0 * hq + 0.6), h * HANG.z * sin(hq + 1.1), ys * from * WAVE.z * cos(TAU * (moment - 0.28 - late)) + h * HANG.y * sin(hq)) * D * f + gone) / 3.0
		turned = Basis(cb.z, bent.z) * Basis(cb.x, bent.x) * Basis(cb.y, bent.y); var b: String = ["spine_02", "spine_01", "pelvis"][j]; var x: Transform3D = skel[b]; spot += turned * (x.origin - old); old = x.origin; skel[b] = Transform3D(turned * x.basis, spot)
	for b: String in ["thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]: var x: Transform3D = skel[b]; skel[b] = Transform3D(turned * x.basis, spot + turned * (x.origin - old))
	# (about her middle: what swings her hips one way swings her chest the other)
	var mid: Vector3 = (skel["spine_01"] as Transform3D).origin; var b2 := (bent - gone) * -COUNTER * (h + ys + 0.5 * yb); var whole := Basis(cb.z, b2.z) * Basis(cb.x, b2.x) * Basis(cb.y, b2.y)
	if b2.length_squared() > 1e-10:
		for b: String in skel:
			if skel[b] is Transform3D: var x: Transform3D = skel[b]; skel[b] = Transform3D(whole * x.basis, mid + whole * (x.origin - mid))
	pel = skel["pelvis"]; pb = pel.basis.orthonormalized()
	if ys > 0.0: lat[0] += ys * f * from * 6.0 * D * cos(TAU * (moment - 0.42)); lat[2] += ys * f * from * 8.0 * D * cos(TAU * (moment - 0.52))
	# ---- her hips roll with the kicks
	var roll := -ROLL * D * amp * sin(TAU * ph + 0.7) + 1.6 * D * h * f * sin(TAU * sph + 0.4)
	var turn_hips := Basis(pb.y, roll); skel["pelvis"] = Transform3D(turn_hips * pel.basis, pel.origin)
	var legs := {}
	for s: String in ["L", "R"]:
		var sd := s.to_lower(); var sg := -1.0 if s == "L" else 1.0; var th: Transform3D = skel["thigh_" + sd]; var ca: Transform3D = skel["calf_" + sd]; var ft: Transform3D = skel["foot_" + sd]; var ba: Transform3D = skel["ball_" + sd]
		var k := TAU * (ph + (0.0 if s == "L" else 0.5)); var n := 0.0 if s == "L" else 2.1; var q := TAU * (sph + (0.0 if s == "L" else 0.56)); var hs := h * f
		# the small kick: thigh, knee, ankle, toes, each after the one above it
		var hip := HIP * amp * sin(k); var knee := amp * (KNEE.x + KNEE.y * cos(k - LATE.x)); var ankle := -ANKLE * amp * sin(k - LATE.y); var toe := -TOES * amp * sin(k - LATE.z)
		push += amp * maxf(0.0, cos(k - LATE.x)) * 0.5
		# the scull: a round under her, the sole tilted to its way
		knee += hs * ROUND.x * cos(q); hip += hs * ROUND.z * sin(q + 0.5); var about := hs * ROUND.y * sin(q); var tilt := hs * TILT * cos(q + 0.45); ankle += hs * 7.0 * sin(q + 0.9); toe += hs * 9.0 * sin(q - 0.5); var out := hs * 6.0 * cos(q + 0.8)
		# turning from rest: one leg sweeps ahead, the other back, against her hands' push on the other side
		if t > 0.0:
			var x: float = scull.u; var way: float = lerpf(-1.0, 1.0, smoothstep(0.05, 0.62, x)) * smoothstep(0.0, 0.16, x) * (1.0 - smoothstep(0.62, 1.0, x)); var a: float = -sg * float(scull.side) * t * f
			hip += TURN * way * a; knee += t * f * 7.0 * (1.0 - absf(way)); ankle += (-8.0 if a > 0.0 else 12.0) * absf(a) * smoothstep(0.1, 0.35, x) * (1.0 - smoothstep(0.55, 0.8, x)); out += 14.0 * float(scull.side) * -sg * t * f * smoothstep(0.1, 0.4, x) * (1.0 - smoothstep(0.6, 0.9, x))
		# sideways: both soles look to the side she comes from while her legs snap shut
		if ys > 0.0: var w := ys * f * (1.0 - smoothstep(0.26, 0.42, moment) + smoothstep(0.86, 1.0, moment)); tilt -= w * 16.0 * from * sg; out -= w * 8.0 * from * sg; ankle += w * -9.0; toe += w * -8.0
		# her small moments at rest
		if more.has(s): var m: Array = more[s]; hip += m[0] * f; knee += m[1] * f; ankle += m[2] * f; toe += m[3] * f; out += m[4] * f
		# never still
		var live := f * (0.45 + 0.55 * (1.0 - c)); ankle += live * (2.6 * sin(_t * 2.1 + n) + 1.7 * sin(_t * 3.7 + n * 2.3)); toe += live * (4.0 * sin(_t * 1.6 + n * 1.4) + 2.5 * sin(_t * 2.9 + n)); tilt += live * 2.4 * sin(_t * 1.3 + n * 1.7)
		legs[s] = [hip * D + fore[0] * -1.0, knee * D + maxf(0.0, fore[1]), ankle * D, toe * D, about * D * sg, tilt * D * sg, out * D * sg, lat[0], th, ca, ft, ba, sg]
	# ---- the legs themselves, from the hip down
	for s: String in ["L", "R"]:
		var g: Array = legs[s]; var th: Transform3D = g[8]; var ca: Transform3D = g[9]; var ft: Transform3D = g[10]; var ba: Transform3D = g[11]; var sg: float = g[12]; var sd := s.to_lower()
		var H := pel.origin + turn_hips * (th.origin - pel.origin); var d1 := (ca.origin - th.origin).normalized(); var d2 := (ft.origin - ca.origin).normalized(); var bend := d1.angle_to(d2)
		var xk := d2.cross(d1); xk = ((pb.x - d1 * pb.x.dot(d1)).normalized() * 0.12 + xk * smoothstep(-0.05, 0.10, xk.dot(pb.x))).normalized()      # (the knee's hinge: her right while the leg is straight, its own the more it bends; a bend turns the shin back about it)
		var R1 := Basis(pb.z, g[7]) * Basis(pb.x, g[0]) * Basis(d1, g[4]); var K := H + R1 * (ca.origin - th.origin)
		var kn := bend + deg_to_rad(_within(rad_to_deg(bend + float(g[1])), KNEE_IN, 7.0, 24.0) - _within(rad_to_deg(bend), KNEE_IN, 7.0, 24.0)) * f      # (what the kick adds, less and less near the end of the joint)
		var R2 := Basis((R1 * xk).normalized(), -(kn - bend)) * R1; var A := K + R2 * (ft.origin - ca.origin); var shin := (R2 * d2).normalized()
		# the water at her foot: it gives at the ankle, the toes give more
		var fb := R2 * ft.basis.orthonormalized(); var rel := pb.inverse() * (A - pel.origin); var go := (rel - (_was.get(s, rel) as Vector3)) / maxf(dt, 1e-4); _was[s] = rel
		var at := _spring(s + "d", clampf(-(pb * go).dot(fb.z) * DRAG, -DRAG_MOST, DRAG_MOST) * (1.0 - 0.8 * c) * f, 0.05, dt)
		var ang := fb.y.angle_to(shin); var wantA := deg_to_rad(_within(rad_to_deg(ang + float(g[2]) + at), ANKLE_IN, 8.0)); wantA = lerpf(ang, wantA, f)
		fb = Basis(pb.z, lat[2]) * Basis(shin, g[6]) * Basis(fb.x, wantA - ang) * fb; fb = fb * Basis(Vector3.UP, g[5])
		var F := fb * ft.basis.orthonormalized().inverse(); var B := A + F * (ba.origin - ft.origin)
		var tb := F * ba.basis.orthonormalized(); var had_t := ft.basis.orthonormalized().y.signed_angle_to(ba.basis.orthonormalized().y, ft.basis.orthonormalized().x); var to_t := deg_to_rad(_within(rad_to_deg(had_t + float(g[3]) + at * 0.7), TOE_IN, 6.0)); tb = Basis(fb.x, lerpf(0.0, to_t - had_t, f)) * tb
		skel["thigh_" + sd] = Transform3D(R1 * th.basis, H); skel["calf_" + sd] = Transform3D(R2 * ca.basis, K); skel["foot_" + sd] = Transform3D(fb, A); skel["ball_" + sd] = Transform3D(tb, B)
	_keep_apart(skel, pb, f)

## her ankles never cross: each leg gives half, about its hip
func _keep_apart(skel: Dictionary, pb: Basis, f: float) -> void:
	var l: Vector3 = (skel.foot_l as Transform3D).origin; var r: Vector3 = (skel.foot_r as Transform3D).origin; var gap := (r - l).dot(pb.x); var need := APART - gap; need = 0.5 * (need + sqrt(need * need + 0.0002)) * f
	if need < 0.0005: return
	for sd in ["l", "r"]:
		var H: Vector3 = (skel["thigh_" + sd] as Transform3D).origin; var ln: float = maxf(0.2, ((skel["foot_" + sd] as Transform3D).origin - H).length()); var R := Basis(pb.z, (1.0 if sd == "r" else -1.0) * asin(clampf(0.5 * need / ln, 0.0, 0.3)))
		for b: String in ["thigh_", "calf_", "foot_", "ball_"]: var x: Transform3D = skel[b + sd]; skel[b + sd] = Transform3D(R * x.basis, H + R * (x.origin - H))

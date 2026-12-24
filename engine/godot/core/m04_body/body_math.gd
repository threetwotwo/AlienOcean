## M04 Body, core 0.1.0: shared math for the body rig, ported from Thalassa v20.19
## core/math.js (getForward/getRight/wrapPi/expK, M4.fromBasis/fromSegment), core/procedural-locomotion.js
## (critSpringDamper1D, CritSpring1D/3D, Inertializer3D) and core/ik-solvers.js (SoftJointSpring1D/3D,
## TwoBoneIKSolver, AnatomicalLegSolver). JS [x,y,z] arrays become Vector3; JS column-major M4 becomes Transform3D
## (columns = basis x/y/z, origin = m[12..14]).
extends RefCounted

const LN2 := 0.6931471805599453

static func fwd(yaw: float, pitch: float) -> Vector3:
	var cp := cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp)

static func right(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))

static func wrap_pi(a: float) -> float:
	a = fmod(a + PI, TAU)
	if a < 0.0: a += TAU
	return a - PI

static func expk(rate: float, dt: float) -> float:
	return 1.0 - exp(-maxf(0.0, rate * dt))

static func nrm(v: Vector3) -> Vector3:
	var l := v.length()
	return v / l if l > 0.0 else v

## M4.fromBasis
static func basis_xf(o: Vector3, x: Vector3, y: Vector3, z: Vector3, sx := 1.0, sy := 1.0, sz := 1.0) -> Transform3D:
	return Transform3D(Basis(x * sx, y * sy, z * sz), o)

## M4.fromSegment: unit-Y mesh stretched from a to b, radius scales rx / rz
static func segment_xf(a: Vector3, b: Vector3, rx: float, rz: float, ref_axis = null) -> Transform3D:
	var d := b - a
	var l := d.length()
	if l < 1e-5:
		return Transform3D(Basis(Vector3(rx, 0, 0), Vector3(0, 0.001, 0), Vector3(0, 0, rz)), a)
	var y := d / l
	var rf: Vector3 = ref_axis if ref_axis != null else (Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT)
	var x := y.cross(rf)
	var xl := x.length()
	if xl < 1e-5:
		x = nrm(y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK))
	else:
		x = x / xl
	return basis_xf(a, x, y, x.cross(y), rx, l, rz)

## critSpringDamper1D -> [x, v]
static func crit(x: float, v: float, goal: float, vgoal: float, halflife: float, dt: float) -> Vector2:
	return Crit.step(x, v, goal, vgoal, halflife, dt)

class Crit:
	static func step(x: float, v: float, goal: float, vgoal: float, halflife: float, dt: float) -> Vector2:
		var y := 4.0 * 0.6931471805599453 / maxf(1e-4, halflife)
		var j0 := x - goal
		var j1 := v + j0 * y
		var e := exp(-y * dt)
		return Vector2(e * (j0 + j1 * dt) + goal, e * (v - j1 * y * dt) + vgoal * (1.0 - e))

class CritSpring1D:
	var x := 0.0
	var v := 0.0
	func _init(initial := 0.0) -> void: x = initial
	func reset(val := 0.0, vel := 0.0) -> void: x = val; v = vel
	func impulse(dv: float) -> void: v += dv
	func step(target: float, halflife: float, dt: float, vgoal := 0.0) -> float:
		var r := Crit.step(x, v, target, vgoal, halflife, dt)
		x = r.x; v = r.y
		return x
	## (motion hybrid lever 3) follow a goal moving at vgoal without lag (CritSpring3D.track, one axis)
	func track(target: float, vgoal: float, halflife: float, dt: float) -> float:
		var y := 4.0 * 0.6931471805599453 / maxf(1e-4, halflife)
		var e := exp(-y * dt)
		var j0: float = x - (target - vgoal * dt)
		var ev: float = v - vgoal
		var j1 := ev + j0 * y
		x = target + e * (j0 + j1 * dt)
		v = vgoal + e * (ev - j1 * y * dt)
		return x

class CritSpring3D:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	func _init(initial := Vector3.ZERO) -> void: x = initial
	func reset(p := Vector3.ZERO, vel := Vector3.ZERO) -> void: x = p; v = vel
	func impulse(i: Vector3) -> void: v += i
	func step(target: Vector3, halflife: float, dt: float) -> Vector3:
		for i in 3:
			var r := Crit.step(x[i], v[i], target[i], 0.0, halflife, dt)
			x[i] = r.x; v[i] = r.y
		return x
	## (motion hybrid) follow a goal that moves at vgoal over the step (exact for a goal moving in a straight line):
	## the spring acts on the error in the goal's moving frame, so a swing is followed without lag and the spring only
	## carries what knocks it off. Crit.step's vgoal only eases the velocity toward vgoal (gain ~0.86, lag ~30 deg on a
	## walk's arm swing); this tracks it (gain ~1.1, lag ~11 deg at 8.3 rad/s, the same at 20 and 120 Hz).
	func track(target: Vector3, vgoal: Vector3, halflife: float, dt: float) -> Vector3:
		var y := 4.0 * 0.6931471805599453 / maxf(1e-4, halflife)
		var e := exp(-y * dt)
		for i in 3:
			var j0: float = x[i] - (target[i] - vgoal[i] * dt)
			var ev: float = v[i] - vgoal[i]
			var j1 := ev + j0 * y
			x[i] = target[i] + e * (j0 + j1 * dt)
			v[i] = vgoal[i] + e * (ev - j1 * y * dt)
		return x

class Inertializer3D:
	var halflife := 0.09
	var off := Vector3.ZERO
	var vel := Vector3.ZERO
	func _init(hl := 0.09) -> void: halflife = hl
	func trigger(prev_pos: Vector3, prev_vel, next_pos: Vector3, next_vel = Vector3.ZERO) -> void:
		off = prev_pos - next_pos
		vel = (prev_vel if prev_vel != null else Vector3.ZERO) - (next_vel if next_vel != null else Vector3.ZERO)
	func evaluate(target: Vector3, dt: float) -> Vector3:
		var o := Vector3.ZERO
		for i in 3:
			var r := Crit.step(off[i], vel[i], 0.0, 0.0, halflife, dt)
			off[i] = r.x; vel[i] = r.y
			o[i] = target[i] + r.x
		return o

## SoftJointSpring1D: drive + neutral-posture pull, soft tendon margins, hard clamp
class SoftJoint1D:
	var val := 0.0
	var vel := 0.0
	var lo := 0.0
	var hi := 0.0
	var margin := 0.0
	var neutral := 0.0
	var soft_stress := 0.0
	func _init(initial: float, mn: float, mx: float, mg: float, nt: float) -> void:
		val = initial; lo = mn; hi = mx; margin = mg; neutral = nt
	func add_impulse(dv: float) -> void: vel += dv
	## max_h > 0 (M04 swim calib): sub-steps no longer than this. The explicit step's answer depends on the step once
	## the spring is stiff (k_anim ~270 in a sprint's fin: the toes swept 6 % less at 120 Hz than at 60).
	## pull_lim > 0 (motion10 r2b): the pull is a body's: no more than pull_lim (rad/s2), and giving out as her speed
	## nears rate_lim (rad/s). The joint's own limits (below) are not the pull's and stay as they are.
	func step(dt: float, target: float, k_anim: float, k_equil: float, damping: float, ext := 0.0, max_h := 0.0, pull_lim := 0.0, rate_lim := 0.0) -> float:
		var steps := 2 if dt > 0.022 else 1
		if max_h > 0.0: steps = maxi(steps, ceili(dt / max_h - 1e-6))
		var h := dt / steps
		for _s in steps:
			var acc := (target - val) * k_anim + (neutral - val) * k_equil - vel * damping + ext
			if pull_lim > 0.0:
				acc = clampf(acc, -pull_lim, pull_lim)
				if rate_lim > 0.0: acc = clampf(acc, (-rate_lim - vel) * 8.0, (rate_lim - vel) * 8.0)
			var hs := hi - margin
			var ls := lo + margin
			var stress := 0.0
			if val > hs:
				var u := clampf((val - hs) / maxf(1e-4, margin), 0.0, 1.5)
				stress = clampf(u, 0.0, 1.0)
				acc -= u * u * (k_anim * 1.45 + 18.0) * margin
				if vel > 0.0: acc -= vel * (10.0 + u * u * 34.0)
			elif val < ls:
				var u := clampf((ls - val) / maxf(1e-4, margin), 0.0, 1.5)
				stress = clampf(u, 0.0, 1.0)
				acc += u * u * (k_anim * 1.45 + 18.0) * margin
				if vel < 0.0: acc -= vel * (10.0 + u * u * 34.0)
			soft_stress = stress
			vel += acc * h
			val += vel * h
			if val > hi:
				val = hi
				if vel > 0.0: vel *= 0.15
			elif val < lo:
				val = lo
				if vel < 0.0: vel *= 0.15
		return val

class SoftJoint3D:
	var x: SoftJoint1D
	var y: SoftJoint1D
	var z: SoftJoint1D
	func _init(n: Vector3, mn: Vector3, mx: Vector3, mg: Vector3) -> void:
		x = SoftJoint1D.new(n.x, mn.x, mx.x, mg.x, n.x)
		y = SoftJoint1D.new(n.y, mn.y, mx.y, mg.y, n.y)
		z = SoftJoint1D.new(n.z, mn.z, mx.z, mg.z, n.z)
	func add_impulse(i: Vector3) -> void:
		x.add_impulse(i.x); y.add_impulse(i.y); z.add_impulse(i.z)
	## max_h > 0: sub-steps no longer than this (SoftJoint1D.step)
	func step(dt: float, t: Vector3, ka: float, ke: float, d: float, ext := Vector3.ZERO, max_h := 0.0) -> Vector3:
		return Vector3(x.step(dt, t.x, ka, ke, d, ext.x, max_h), y.step(dt, t.y, ka, ke, d, ext.y, max_h), z.step(dt, t.z, ka, ke, d, ext.z, max_h))
	func get_stress() -> float:
		return maxf(x.soft_stress, maxf(y.soft_stress, z.soft_stress))

## TwoBoneIKSolver.solve -> {root, mid, eff, bendAxis, dir, len1, len2, dist, rawDist, jointFlexDeg, reached, err}
static func two_bone(root: Vector3, target: Vector3, pole: Vector3, l1: float, l2: float, soft_reach := 0.996,
		soft_margin := 0.0, max_flex_deg := 142.0, min_flex_deg := 0.0) -> Dictionary:
	var to_t := target - root
	var draw := to_t.length()
	var total := l1 + l2
	var max_d := total * soft_reach
	if min_flex_deg > 0.01:
		var mfr := clampf(min_flex_deg, 0.0, 40.0) * PI / 180.0
		max_d = minf(max_d, sqrt(maxf(1e-4, l1 * l1 + l2 * l2 - 2.0 * l1 * l2 * cos(PI - mfr))))
	var min_int := (180.0 - clampf(max_flex_deg, 60.0, 175.0)) * PI / 180.0
	var flex_min := sqrt(maxf(1e-4, l1 * l1 + l2 * l2 - 2.0 * l1 * l2 * cos(min_int)))
	var min_d := maxf(absf(l1 - l2) + 0.015, flex_min)
	var d: float
	if soft_margin > 0.001:
		var hr := total * soft_margin
		var lr := total * soft_margin * 0.55
		var hk := max_d - hr
		var lk := min_d + lr
		if draw > hk:
			d = hk + hr * (1.0 - exp(-(draw - hk) / maxf(1e-4, hr)))
		elif draw < lk:
			d = lk - lr * (1.0 - exp(-(lk - draw) / maxf(1e-4, lr)))
		else:
			d = draw
		d = clampf(d, min_d, max_d)
	else:
		d = clampf(draw, min_d, max_d)
	var dir := to_t / draw if draw > 1e-5 else Vector3(0, -1, 0)
	var eff := root + dir * d
	var to_p := pole - root
	var proj := to_p - dir * to_p.dot(dir)
	var pl := proj.length()
	var bend: Vector3
	if pl > 1e-5:
		bend = proj / pl
	else:
		bend = nrm(dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT))
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var mid := root + dir * (l1 * cos_a) + bend * (l1 * sin_a)
	var cos_k := clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0)
	return {"root": root, "mid": mid, "eff": eff, "bendAxis": bend, "dir": dir, "len1": l1, "len2": l2,
		"dist": d, "rawDist": draw, "jointFlexDeg": (PI - acos(cos_k)) * 180.0 / PI,
		"reached": draw <= max_d + 1e-4, "err": eff.distance_to(target)}

## (r6 elbows) The elbow's side. Gary 12 Dec, B91c t=15.6: "arms are bent the wrong way": the two-bone solver takes any
## pole, so an arm bends to whichever side its caller's pole asks, and a pole that is right for one arm direction is a
## backward elbow for another (the reflex's carried bend and its "elbow up off the sand" nudge, on an arm reaching ahead
## of the head: the elbow pointing up at her back, the forearm folding down and back; the hover's rest pole on an arm
## trailing along her flank: the forearm folding up behind her). A shoulder only turns the upper arm so far about its
## own line, so for each line from the shoulder to the wrist the elbow points within a range about a middle:
##  - the middle (ELBOW_MID): out to her side (ELBOW_MID_OUT) and, by how far the hand is raised along her trunk
##    (toward her head + 1, along her flank -1), toward her back or her front (ELBOW_MID_BEL): an arm along her flank
##    points its elbow back, an arm out to the side back and a little down, a hand raised overhead out and forward
##    (the hand goes behind the head, never in front of the face with the upper arm straight up)
##  - the range: ELBOW_RANGE.x deg either side, widening to ELBOW_RANGE.y toward a hand held out in front (there the
##    upper arm turns most freely: the forearm may hang, curl or cross)
## Local frame: x out (side-signed), y along her trunk toward her head, z toward her belly.
const ELBOW_MID_OUT := 0.5
const ELBOW_MID_BEL := [[-1.0, -1.0], [0.0, -0.8], [0.5, 0.0], [1.0, 0.8]]   # [shoulder-to-wrist line's y, the middle's z]
const ELBOW_RANGE := Vector3(118.0, 160.0, 6.0)   # deg: the range either side of the middle (x; y toward a hand in front); z: elbow_limit starts this far inside it
const ELBOW_EDGE := Vector2(4.0, 170.0)   # deg (edge mode, for a caller that carries its own last elbow: the fold's kink at the range's edge, fed back, reverses the elbow every tick): the knee's depth, where the fold to the middle begins

static func elbow_mid(dl: Vector3) -> Vector3:
	var y := clampf(dl.y, -1.0, 1.0)
	var b := 0.0
	for i in range(1, ELBOW_MID_BEL.size()):
		var a0: Array = ELBOW_MID_BEL[i - 1]; var a1: Array = ELBOW_MID_BEL[i]
		if y <= float(a1[0]) or i == ELBOW_MID_BEL.size() - 1:
			b = lerpf(float(a0[1]), float(a1[1]), clampf((y - float(a0[0])) / (float(a1[0]) - float(a0[0])), 0.0, 1.0))
			break
	var g := Vector3(ELBOW_MID_OUT, 0.0, b)
	g -= dl * g.dot(dl)
	return g.normalized() if g.length() > 1e-6 else Vector3(1, 0, 0)

static func elbow_range(dl: Vector3) -> float:
	return lerpf(ELBOW_RANGE.x, ELBOW_RANGE.y, smoothstep(0.5, 0.9, dl.z))

## (edge: monotone up to ELBOW_EDGE.y, the elbow held at the range's edge; for a solver that reads its own last elbow)
## The arm's elbow kept on its anatomical side: returns the elbow (world), turned about the shoulder-to-wrist line
## (bone lengths and the wrist kept) when it points further than ELBOW_RANGE from the middle. Inside elbow_range -
## ELBOW_RANGE.z it is left as it is; past it the angle off the middle is folded back linearly, to the middle itself
## for an elbow pointing straight away from it. A continuous map with no state (no side to remember, no tick rate in
## it): a pole that asks for the far side sends the elbow to the middle, not across.
## out: the arm's side of the trunk (its right x side), axis: toward her head, belly: toward her front.
## Returns {"e": elbow, "a": deg off the middle asked, "turn": deg turned}
static func elbow_limit(sh: Vector3, el: Vector3, wr: Vector3, out: Vector3, axis: Vector3, belly: Vector3, edge := false) -> Dictionary:
	var dw := wr - sh
	if dw.length() < 1e-4: return {"e": el, "a": 0.0, "turn": 0.0}
	var dl := Vector3(dw.dot(out), dw.dot(axis), dw.dot(belly)).normalized()
	var o := el - sh
	var ol := Vector3(o.dot(out), o.dot(axis), o.dot(belly))
	var along := dl * ol.dot(dl)
	var perp := ol - along
	if perp.length() < 1e-5: return {"e": el, "a": 0.0, "turn": 0.0}
	var od := perp.normalized()
	var g := elbow_mid(dl)
	var a := rad_to_deg(acos(clampf(od.dot(g), -1.0, 1.0)))
	var a0 := elbow_range(dl) - ELBOW_RANGE.z
	if a <= a0: return {"e": el, "a": a, "turn": 0.0}
	var a1 := a0 * (180.0 - a) / (180.0 - a0)
	if edge:     # held at the range's edge (a soft knee ELBOW_EDGE.x deg deep), folded to the middle only past ELBOW_EDGE.y
		a1 = a0 + ELBOW_EDGE.x * (1.0 - exp(-(minf(a, ELBOW_EDGE.y) - a0) / ELBOW_EDGE.x))
		if a > ELBOW_EDGE.y: a1 *= (180.0 - a) / (180.0 - ELBOW_EDGE.y)
	var sg := signf(dl.dot(od.cross(g)))
	if sg == 0.0: sg = 1.0
	var od2 := od.rotated(dl, deg_to_rad(a - a1) * sg)
	var nl := along + od2 * perp.length()
	return {"e": sh + out * nl.x + axis * nl.y + belly * nl.z, "a": a, "turn": a - a1}

## The pole kept on the arm's anatomical side, for a caller that solves an arm with BM.two_bone: the side of the
## shoulder-to-hand line the pole asks the elbow to point to, put through elbow_limit (the same range and fold), and the
## pole returned on the side it allows (unchanged when the asked side is inside the range). The right pole at the solve,
## rather than the elbow turned afterwards: body_rig's swim arm takes it (r6, B44), and limb_reflex's two solves need it
## (plans r6_elbows.md: its carried bend and pole_nudge).
static func anat_pole(sh: Vector3, hand: Vector3, pole: Vector3, out: Vector3, axis: Vector3, belly: Vector3, edge := false) -> Vector3:
	var d := hand - sh
	if d.length() < 1e-4: return pole
	var dn := d.normalized()
	var c := sh + d * 0.5
	var b := (pole - c) - dn * (pole - c).dot(dn)
	if b.length() < 1e-5: return pole
	var lim: Dictionary = elbow_limit(sh, c + b.normalized() * 0.1, hand, out, axis, belly, edge)
	if float(lim.turn) <= 0.0: return pole
	var e2: Vector3 = lim.e
	return pole + (c + (e2 - c).normalized() * b.length()) - (c + b)

## AnatomicalLegSolver.solve -> {ik, finMat, finDir, finX, finZ, shinDir, kneeRight, anatFwd}
static func leg(hip: Vector3, raw_target: Vector3, side: float, pelv_down: Vector3, pelv_fwd: Vector3,
		thigh: float, shin: float, o := {}) -> Dictionary:
	var pd: Vector3 = pelv_down.normalized()
	var fp := pelv_fwd - pd * pelv_fwd.dot(pd)
	var pf: Vector3 = fp.normalized() if fp.length() > 1e-4 else pd.cross(Vector3.UP if absf(pd.y) < 0.9 else Vector3.RIGHT).normalized()
	var pr: Vector3 = pd.cross(pf).normalized()
	var max_ext: float = o.get("maxHipExtDeg", 20.0) * PI / 180.0
	var max_flex: float = o.get("maxHipFlexDeg", 112.0) * PI / 180.0
	var max_add: float = o.get("maxAdductionDeg", 6.5) * PI / 180.0
	var max_abd: float = o.get("maxAbductionDeg", 36.0) * PI / 180.0
	var max_int_rot: float = o.get("maxIntRotRad", 0.20)
	var max_ext_rot: float = o.get("maxExtRotRad", 0.48)
	var min_flex_deg: float = o.get("minFlexDeg", 5.0)
	var max_flex_deg: float = o.get("maxFlexDeg", 128.0)
	var soft_reach: float = o.get("softReach", 0.990)
	var soft_margin: float = o.get("softMargin", 0.04)
	var preserve_down: bool = o.get("preserveDown", false)
	var rel := raw_target - hip
	var rd := rel.dot(pd)
	var rf := rel.dot(pf)
	var rl := rel.dot(pr) * side
	var rlen := Vector3(rd, rf, rl).length()
	if rlen < 1e-4:
		rd = 0.55; rf = 0.05; rl = 0.02
		rlen = Vector3(rd, rf, rl).length()
	var ct: Vector3
	var sag: float
	if preserve_down:
		rd = maxf(rd, 0.14)
		rf = clampf(rf, -rd * tan(max_ext), rd * tan(minf(max_flex, 68.0 * PI / 180.0)))
		var sm := Vector2(rd, rf).length()
		rl = clampf(rl, -sm * tan(max_add), sm * tan(max_abd))
		ct = hip + pd * rd + pf * rf + pr * (rl * side)
		sag = atan2(rf, rd)
	else:
		var lat := clampf(asin(clampf(rl / rlen, -1.0, 1.0)), -max_add, max_abd)
		var est := clampf(rlen, absf(thigh - shin) + 0.05, thigh + shin)
		var ea := acos(clampf((thigh * thigh + est * est - shin * shin) / (2.0 * thigh * est), -1.0, 1.0))
		var ems := minf(max_flex, 124.0 * PI / 180.0 - ea * 0.85)
		# (lever 5 r2) ROOT of the trim's thighs 8-10 deg toward the belly: maxHipExtDeg is a limit of the HIP, but it was
		# laid on the hip-to-ankle line. With the knee bent the thigh lies forward of that line by the hip's angle in the
		# leg's triangle (ea), so a diver's fins-up leg (knee 82 deg, ankle 50 deg behind the line of her body, thigh 10
		# deg) was swung 18 deg forward whole. hipExtOnThigh (0..1, default 0: the land legs as they were) moves the
		# limit onto the thigh: the line may lie ea further back
		var ext_line := max_ext + ea * clampf(o.get("hipExtOnThigh", 0.0), 0.0, 1.0)
		sag = clampf(atan2(rf, rd), -ext_line, maxf(0.35, ems))
		var cl := cos(lat)
		ct = hip + (pd * (cl * cos(sag)) + pf * (cl * sin(sag)) + pr * (sin(lat) * side)) * rlen
	var rel_yaw := wrap_pi(o.get("desiredYawOffsetRad", 0.0))
	var turn := clampf(-side * rel_yaw, -max_int_rot, max_ext_rot)
	var co := cos(turn)
	var so := sin(turn)
	var anat: Vector3 = (pf * co + pr * (side * so)).normalized()
	var kob: float = o.get("kneeOutBias", 0.08)
	var tfade := 1.0 - clampf(maxf(0.0, turn) / maxf(0.1, max_ext_rot), 0.0, 1.0)
	var pole_lat := maxf(-0.02, so + kob * tfade)
	var anti_up: float = maxf(0.0, sin(sag) - 0.25) * 0.50 + o.get("kneeLiftBias", 0.0)
	var pole_dir: Vector3 = (pf * co + (pr * (side * pole_lat) + pd * -anti_up)).normalized()
	var pole_pt: Vector3 = hip + pole_dir * 0.70
	if o.has("kneeAt"):     # (lever 5 r3) the knee's own place asked (body_rig motor_leg_chain): the leg's plane through it, by kneeAtW
		pole_pt = pole_pt.lerp(o.kneeAt, clampf(o.get("kneeAtW", 1.0), 0.0, 1.0))
	var ik := two_bone(hip, ct, pole_pt, thigh, shin, soft_reach, soft_margin, max_flex_deg, min_flex_deg)
	var shin_dir: Vector3 = (ik.eff - ik.mid).normalized()
	var krr: Vector3 = shin_dir.cross(ik.bendAxis)
	var kr: Vector3 = krr.normalized() if krr.length() > 1e-4 else pr
	if kr.dot(pr) < 0.0: kr = -kr
	var shin_fwd: Vector3 = kr.cross(shin_dir).normalized()
	var min_ap: float = o.get("minAnklePitchRad", -0.96)
	var max_ap: float = o.get("maxAnklePitchRad", 0.48)
	var max_ay: float = o.get("maxAnkleYawRad", 0.14)
	var max_ar: float = o.get("maxAnkleRollRad", 0.22)
	var pitch := clampf(o.get("anklePitchRad", 0.0), min_ap, max_ap)
	var yaw := clampf(o.get("ankleYawRad", 0.0), -max_ay, max_ay)
	var roll := clampf(o.get("ankleRollRad", 0.0), -max_ar, max_ar)
	var gb := clampf(o.get("groundBlend", 0.0), 0.0, 1.0)
	if gb > 0.005:
		var gf: Vector3 = o.groundFwd.normalized() if o.get("groundFwd") != null else anat
		# (the guard is on the foot's heading: one turned > 44 deg from the leg's own forward is not followed. Taken on
		# the whole direction it also dropped a foot PITCHED > 44 deg, so a planted foot rolling up onto its ball went
		# flat again in one tick on the way to people's ~60 deg at toe-off)
		var gfh := gf - pd * gf.dot(pd)
		if gfh.length() < 1e-4 or gfh.normalized().dot(anat) < 0.72: gf = anat
		var gu: Vector3 = o.groundUp.normalized() if o.get("groundUp") != null else -pd
		var gff := gf.dot(shin_fwd)
		var gfd := gf.dot(shin_dir)
		var gfr := gf.dot(kr)
		pitch = lerpf(pitch, clampf(atan2(-gfd, maxf(0.18, gff)), min_ap, max_ap), gb)
		yaw = lerpf(yaw, clampf(atan2(gfr, maxf(0.25, gff)), -max_ay, max_ay), gb)
		roll = lerpf(roll, clampf(asin(clampf(gu.dot(kr), -1.0, 1.0)), -max_ar, max_ar), gb)
	var bf: Vector3 = (shin_fwd * cos(yaw) + kr * sin(yaw)).normalized()
	var br: Vector3 = bf.cross(-shin_dir).normalized()
	var cp := cos(pitch)
	var sp := sin(pitch)
	var fin_dir: Vector3 = (bf * cp + shin_dir * -sp).normalized()
	var fzb: Vector3 = (shin_dir * -cp + bf * -sp).normalized()
	var fin_x: Vector3 = (br * cos(roll) + fzb * sin(roll)).normalized()
	var fin_z: Vector3 = fin_x.cross(fin_dir).normalized()
	return {"ik": ik, "finMat": basis_xf(ik.eff, fin_x, fin_dir, fin_z), "finDir": fin_dir, "finX": fin_x, "finZ": fin_z,
		"shinDir": shin_dir, "kneeRight": kr, "anatFwd": anat}

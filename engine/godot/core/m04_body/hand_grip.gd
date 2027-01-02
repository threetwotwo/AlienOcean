## How a hand holds a thing (26 Dec 2026; Gary: "Girl hands need an upgrade, look good and must function well too with other
## controls/handles/grips"). Anything a hand holds is described by one record (project files plans/companions/GRIPS.md), in
## the frame of the part it sits on, so the hand moves with the part:
##   at (middle of the palm's place on the axis), axis (little finger to index finger), palm (from the palm into the thing),
##   r, length, kind: "bar" (four fingers round it, thumb the other way), "stick" (the same, thumb lies along its top),
##   "pull" (a small handle in the hook of the fingers), "button" (index finger; r = half the face), hand: "l", "r", "both".
## Two questions are answered here, both once for each new hold, in the hand's own frame, so holding costs nothing afterwards:
##   place()  where the wrist must be, so that the thing lies where a palm really carries it (along the knuckles, on the slant)
##   close()  every finger closes joint by joint until its own skin touches the thing, the thumb looks for its own place.
## How the hand opens and closes on the way there and back is recorded from people (assets/girl/walk/hands.json, tools/mocap/people_hands.py).
## The hand is always solved as a left one (x to the thumb, y along the hand, z out of its back); a right one is its mirror.
extends RefCounted

const FN := ["index", "middle", "ring", "pinky"]
const SOFT := 0.0010          # m: a pad gives that much
const SOFT_ROOT := 0.0035     # m: the thick pad at a finger's root gives more
const SOFT_WEB := 0.0010      # m: the skin between thumb and index finger under a bar
const FOOT := 0.008           # m: a bar stands on feet, and they widen this far before its straight part ends: her hand stays off them
const FLARE := 1.5            # and so steeply
const SPAN := Vector2(0.050, 0.075)      # m: so much of a bar her hand asks for, from the palm's middle down to the little finger's edge and up to the thumb's tip
const SLANT := Vector2(4.0, 20.0)      # degrees more than the knuckles: a hand carries a bar on the slant, from under the index finger to the heel of the hand; so the thumb lies up along it and the palm fills the room behind it (Gary's own hand round a bottle, 27 Dec 2026). A thin rod or a pull hangs in the fingers, nearly straight across (x)
const SLANT_STICK := 12.0      # and a control stick less, or her thumb comes over the button on its end from the side
const THIN := Vector2(0.007, 0.0125)      # m: from thin to thick, a bar's radius
const RISE := 0.027     # m: from the palm's middle to where her straight fingers go in at a window
const UP := 45.0        # degrees up along the bar: so her thumb would like to lie; round a bar as thick as her grip it comes to 20 to 30
const LOW := Vector2(-0.45, -0.014)      # how far below the knuckles a bar lies: low enough that the fingers can fold round it
const SOFT_PALM := 0.0020     # m: the palm under a bar
const LIM := [Vector2(-10.0, 88.0), Vector2(0.0, 108.0), Vector2(0.0, 72.0)]
const THUMB_UP := 0.052       # m: a button on a stick's end may stand this far above the palm's middle for her thumb; the hand slides up a longer stick
const THUMB_LIM := [Vector2(-22.0, 78.0), Vector2(-58.0, 34.0), Vector2(-15.0, 55.0), Vector2(-10.0, 58.0), Vector2(-12.0, 76.0)]      # over the palm (minus: away from it), up and down, round its own length, its two joints
const THUMB_EASY := [12.0, 0.0, 8.0, 12.0, 14.0]      # where it likes to be
const ASIDE := {"bar": 0.050, "stick": 0.050, "pull": 0.040, "button": 0.030}      # m: so far before the thing she waits with an open hand
const SIDE := 0.0008          # m: fingers side by side press each other's skin that much

var J := {}                   # finger -> {p: [knuckle, joint, joint, tip], palm: skin thickness at them, back}
var TF: Basis                 # the thumb's first bone at rest: x its hinge, y along it, z the way it bends
var tl := [0.03, 0.03, 0.03]
var ok := false
var web := []                 # places of the skin round the thumb's root and between thumb and index finger, and how much each goes with the thumb's three bones
var palm := {}                # her palm's skin, measured on the mesh (tools/girl_light/hands.py): {x0, y0, step, nx, ny, z: m from the joints' plane, row by row along the hand}

func _init(bind: Dictionary) -> void:
	if not bind.has("hand"): return
	for f in bind.hand:
		var h: Dictionary = bind.hand[f]
		J[f] = {"p": h.p.map(func(q): return Vector3(q[0], q[1], q[2])), "palm": h.palm, "back": h.back, "half": h.half}
	for q in bind.hand.thumb.web: web.append([Vector3(q[0], q[1], q[2]), float(q[3]), float(q[4]), float(q[5])])
	var hb := _basis(bind.bones["hand_l"]); var tb := _basis(bind.bones["thumb_01_l"])
	TF = (hb.inverse() * tb).orthonormalized()
	var t: Array = J.thumb.p
	tl = [t[0].distance_to(t[1]), t[1].distance_to(t[2]), t[2].distance_to(t[3])]
	palm = bind.palm_skin
	ok = true

## the palm's skin under a place of the hand
func skin_z(x: float, y: float) -> float:
	var u := clampf((x - float(palm.x0)) / float(palm.step), 0.0, float(palm.nx) - 1.001); var v := clampf((y - float(palm.y0)) / float(palm.step), 0.0, float(palm.ny) - 1.001)
	var i := int(u); var j := int(v); var n := int(palm.nx); var z: Array = palm.z; var k := j * n + i
	return lerpf(lerpf(z[k], z[k + 1], u - i), lerpf(z[k + n], z[k + n + 1], u - i), v - j)

static func _basis(d: Dictionary) -> Basis:
	return Basis(Vector3(d.x[0], d.x[1], d.x[2]), Vector3(d.y[0], d.y[1], d.y[2]), Vector3(d.z[0], d.z[1], d.z[2]))

func lens(f: String) -> Array: var p: Array = J[f].p; return [p[0].distance_to(p[1]), p[1].distance_to(p[2]), p[2].distance_to(p[3])]

## where the thing lies in the (left) hand: [middle, axis, palm direction]
func seat(kind: String, r: float, lean := 1.0) -> Array:
	var a: Vector3 = J.index.p[0]; var b: Vector3 = J.pinky.p[0]
	var u := Basis(Vector3(0, 0, 1), deg_to_rad(slant(kind, r, lean))) * (a - b).normalized(); var m := (J.middle.p[0] + J.ring.p[0]) * 0.5 as Vector3
	var fwd := Vector3(0, 0, 1).cross(u).normalized()      # along the fingers, square to the knuckles
	if kind == "button":
		var tip: Vector3 = _finger("index", Vector4(0.0, 22.0, 16.0, 8.0))[3]
		return [tip + Vector3(0, -0.0029, -0.0019), Vector3(1, 0, 0), Vector3(0, 0.80, -0.60)]
	var c := m + fwd * (LOW.x * r + LOW.y); var deep := 0.0      # and as deep as the palm's skin lets it, which gives a little
	for i in range(-4, 5):
		for k in range(-3, 4):
			var w := k / 3.0 * 0.9; var q := c + u * (i * 0.009) + fwd * (r * w)
			if absf(q.x - m.x) < 0.040: deep = maxf(deep, -skin_z(q.x, q.y) - SOFT_PALM + r * sqrt(1.0 - w * w))
	return [Vector3(c.x, c.y, -deep), u, Vector3(0, 0, -1)]

## how far her hand sits below the middle of a bar (minus), so that her thumb finds room above the index finger. All four fingers come first: on a short bar
## the little finger stays off the lower foot and the thumb lies closer to the index finger
static func slide(g: Dictionary) -> float:
	if g.kind != "bar": return 0.0
	var end := float(g.get("length", 0.1)) * 0.5 - FOOT; return minf(0.0, maxf(end - SPAN.y, minf(0.0, SPAN.x - end)))

## how a bar lies in her hand: degrees more than her knuckles' line. lean: 1 as she likes it, 0 straight across, where that keeps her wrist straighter (arm_hold.gd)
static func slant(kind: String, r: float, lean := 1.0) -> float:
	return SLANT.x if kind == "pull" else lerpf(SLANT.x, SLANT_STICK if kind == "stick" else lerpf(SLANT.x, SLANT.y, smoothstep(THIN.x, THIN.y, r)), lean)

## how far the thing is still from its place in her hand (away 1 = where she waits, 0 = she has it). y along her hand, u along the thing, n out of her palm; in any frame.
## Into a window (the record's "through", metres) she goes along her fingers, square to the bar however it lies in her hand, and a little low: on the slant her
## straight fingertips stand higher than her palm. Inside she comes up to her place on the bar
static func before(g: Dictionary, y: Vector3, u: Vector3, n: Vector3, away: float) -> Vector3:
	var deep: float = g.get("through", 0.0); u = u.normalized(); if deep <= 0.0: return n.normalized() * float(ASIDE.get(g.kind, 0.0)) * away
	return (y - u * y.dot(u)).normalized() * deep * away + u * RISE * sin(deg_to_rad(slant(g.kind, g.r, g.get("lean", 1.0)))) * smoothstep(0.0, 0.3, away)

## the wrist's frame for a record that stands in the world (at, axis, palm; side "L" or "R")
func place(g: Dictionary, side: String) -> Transform3D:
	var s := seat(g.kind, g.r, g.get("lean", 1.0)); var k := 1.0 if side == "L" else -1.0
	var c := Vector3(s[0].x * k, s[0].y, s[0].z); var u := Vector3(s[1].x * k, s[1].y, s[1].z); var n := Vector3(s[2].x * k, s[2].y, s[2].z)
	var B := _pair(g.axis, g.palm) * _pair(u, n).inverse()
	return Transform3D(B, (g.at as Vector3) + (g.axis as Vector3).normalized() * (maxf(0.0, float(g.get("top", 0.0)) - THUMB_UP) + slide(g)) - B * c)

static func _pair(u: Vector3, n: Vector3) -> Basis:
	u = u.normalized(); n = (n - u * n.dot(u)).normalized(); return Basis(u, n, u.cross(n))

## a finger's first frame (x its hinge, y along it, z towards the palm) for its sideways angle and the knuckle's bend: the knuckle bends about the hand's own
## cross line and the finger leans sideways from there, so fingers can stand apart also when they are closed
static func _root(fan: float, bend: float) -> Basis: return Basis(Vector3(-1, 0, 0), deg_to_rad(bend)) * Basis(Vector3(0, 0, -1), deg_to_rad(fan)) * Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

## a finger's joints for (sideways towards the thumb, three bends)
func _finger(f: String, a: Vector4) -> Array:
	var B := _root(a.x, a.y); var p: Vector3 = J[f].p[0]; var o := [p]; var L := lens(f)
	for i in 3:
		if i > 0: B = B * Basis(Vector3(1, 0, 0), deg_to_rad(a[i + 1]))
		p += B.y * float(L[i]); o.append(p)
	return o

static func _bar_gap(q: Vector3, th: float, g: Array) -> float:      # from the skin at q to the bar [middle, axis, r, half length]
	var t := clampf((q - g[0]).dot(g[1]), -g[3], g[3]); return q.distance_to(g[0] + g[1] * t) - float(g[2]) - th

## how deep the skin round q (so thick along the bar, so thick towards it) is in the bar's foot, which widens like a trumpet
static func _in_foot(q: Vector3, tall: float, th: float, g: Array) -> float:
	var h: float = (q - g[0]).dot(g[1]); var over: float = h + tall - g[4]
	return minf(over, float(g[2]) + FLARE * over + th - (q - g[0] - g[1] * h).length()) if over > 0.0 else 0.0

func _palm_gap(q: Vector3, th: float) -> float:
	if q.y > J.middle.p[0].y + 0.004 or q.y < 0.0 or absf(q.x) > 0.05: return 1.0
	return skin_z(q.x, q.y) - q.z - th * 0.9

func _gap(f: String, a: Vector4, i: int, g: Array) -> float:      # the nearest of bone i's skin to the thing (and to the palm); no thing: []
	var p := _finger(f, a); var th: Array = J[f].palm; var m := 1.0
	for k in [0.35, 0.65, 0.95]:
		var q: Vector3 = (p[i] as Vector3).lerp(p[i + 1], k); var t := lerpf(th[i] if i > 0 else th[1], th[i + 1], k)
		if not g.is_empty(): m = minf(m, _bar_gap(q, t, g))
		if i > 0: m = minf(m, _palm_gap(q, t))
	return m

func _hits(f: String, a: Vector4, i: int, bar: Array, give: float) -> bool:
	if i == 1 and _gap(f, Vector4(a.x, a.y, a.z, 0.3 * a.z), 2, []) < -give: return true      # the finger's end goes along and must have room above the palm
	return _gap(f, a, i, bar) < -give

## one finger closes until its own skin touches: for a bend of the knuckle the two other joints close as far as they get
func _curl(f: String, fan: float, knuckle: float, bar: Array) -> Vector4:
	var a := Vector4(fan, knuckle, 0.0, 0.0)
	for i in [1, 2]:
		var most: float = LIM[i].y if i < 2 else minf(LIM[2].y, 0.7 * a.z + 14.0)      # the last joint follows the middle one (one tendon bends both)
		if i == 2: a.w = 0.0
		var x := 0.0; var hit := false
		while x < most:
			a[i + 1] = x
			if _hits(f, a, i, bar, SOFT): hit = true; break
			x += 8.0
		if not hit: a[i + 1] = most; continue
		var lo := maxf(x - 8.0, 0.0); var hi := x
		for _k in 6:
			var mid := 0.5 * (lo + hi); a[i + 1] = mid
			if _hits(f, a, i, bar, SOFT): hi = mid
			else: lo = mid
		a[i + 1] = lo
	return a

## the knuckle's bend is the one with which the whole finger lies on the thing best: all three bones on it, none in it
func _wrap(f: String, fan: float, bar: Array, from: float) -> Vector4:
	var best := Vector4.ZERO; var bc := INF; var at := from; var step := 14.0
	while step > 1.5:
		var tries := [at - step, at, at + step] if best == Vector4.ZERO else [at - step, at + step]
		for k: float in tries:
			if k < 0.0 or k > LIM[0].y: continue
			var a := _curl(f, fan, k, bar); var c := 0.0
			for i in 3: var d: float = _gap(f, a, i, bar) * 1000.0; var give := (SOFT_ROOT if i == 0 else SOFT) * 1000.0; c += (0.4 if i == 0 else 1.0) * d * d if d > -give else 30.0 * (d + give) * (d + give) + give * give
			c += 0.004 * pow(k - 68.0, 2.0)
			if c < bc: bc = c; best = a
		if absf(best.y - at) < 0.1: step *= 0.5
		at = best.y
	return best

## how far two fingers' sides are apart (minus: in each other)
func _apart(f: String, a: Vector4, f2: String, a2: Vector4) -> float:
	var p := _finger(f, a); var q := _finger(f2, a2); var m := 1.0; var h: Array = J[f].half; var h2: Array = J[f2].half
	for i in 3:
		for j in 3:
			var k := 0.6 if i == 0 and j == 0 else 0.0      # their roots share one skin
			var c := Geometry3D.get_closest_points_between_segments((p[i] as Vector3).lerp(p[i + 1], k), p[i + 1], (q[j] as Vector3).lerp(q[j + 1], k), q[j + 1])
			m = minf(m, c[0].distance_to(c[1]) - lerpf(h[i], h[i + 1], 0.5) - lerpf(h2[j], h2[j + 1], 0.5))
	return m

## the hold: {fingers: {name: Vector4}, thumb: [five angles], ready: where the thumb waits while the thing comes into the hand, round: how it swings round it from there (thumb_way), bare: the fingers no thumb lies on,
## miss: {name: mm of air left}}. Takes some hundredths of a second, so arm_hold.gd lets it be worked out beside the game; it changes nothing here
## kinds without a thing: "fist" (closed on her own palm), "point" (index finger straight)
func close(g: Dictionary) -> Dictionary:
	var kind: String = g.kind; var free := kind in ["fist", "point", "button"]; var s := seat("bar" if kind in ["fist", "point"] else kind, g.get("r", 0.01), g.get("lean", 1.0)); var out := {"fingers": {}, "thumb": [], "miss": {}, "kind": kind}
	var bar := [] if free else [s[0], s[1], float(g.r), float(g.get("length", 0.1)) * 0.5, INF]
	if kind == "bar": bar[4] = bar[3] - FOOT - slide(g)      # a pull's feet stand on its far side, where no thumb comes
	var off := {"index": 1.5, "middle": 0.0, "ring": -1.0, "pinky": -2.5}
	# the middle finger first, then its neighbours, each beside the one before: where two sides would share a place the outer one steps aside
	for pair in [["middle", ""], ["index", "middle"], ["ring", "middle"], ["pinky", "ring"]]:
		var f: String = pair[0]
		if g.has("waves"): bar[2] = float(g.waves[FN.find(f)])      # a grip shaped for fingers: its radius under each, index first
		var fan: float = off[f]; var a := Vector4.ZERO
		for _k in 5:
			if kind == "fist": a = _curl(f, fan, FIST[f], bar)
			elif free: a = Vector4(fan, LOOSE[f].x, LOOSE[f].y, LOOSE[f].z) if f != "index" else Vector4(0, 22, 16, 8) if kind == "button" else Vector4(1, 4, 7, 5)
			else: a = _wrap(f, fan, bar, 62.0 if _k == 0 else a.y)
			if pair[1] == "" or (free and f == "index" and kind != "fist"): break
			var d := _apart(f, a, pair[1], out.fingers[pair[1]]) + SIDE
			if d >= 0.0: break
			fan += rad_to_deg(-d / 0.040) * (1.0 if f == "index" else -1.0) + (0.2 if f == "index" else -0.2)
		out.fingers[f] = a
		if not free: out.miss[f] = snappedf(1000.0 * minf(_gap(f, a, 1, bar), _gap(f, a, 2, bar)), 0.1)
	if not free: bar[2] = float(g.r)
	var come := func(k: float) -> Vector3: return Vector3.ZERO if free else before(g, Vector3(0, 1, 0), s[1], s[2], k)      # where the thing comes from (arm_hold.gd)
	if g.has("top"):      # a button on the stick's end, m along the axis: her thumb's pad goes there
		var u: Vector3 = s[1]; var goal := (s[0] as Vector3) + u * minf(float(g.top), THUMB_UP)
		bar = [(s[0] as Vector3) - u * float(g.r), u, float(g.r), THUMB_UP, INF]      # for the thumb it has a round end just under the button
		var th := _thumb([[goal, -u, 0.0]], bar, out.fingers, false, come); out.thumb = th[0]; out["round"] = th[1]; out["ready"] = th[2]
		var P := thumb_pose(out.thumb); var skin: Vector3 = _pad(P); out.miss["thumb"] = snappedf(1000.0 * ((skin - goal).dot(u)), 0.1); out.miss["aside"] = snappedf(1000.0 * (skin - goal - u * (skin - goal).dot(u)).length(), 0.1)
	else:
		var th := _thumb(_wishes(kind, out.fingers), bar, out.fingers, not free, come); out.thumb = th[0]; out["round"] = th[1]; out["ready"] = th[2]
		out.miss["thumb"] = snappedf(1000.0 * _thumb_gap(out.thumb, bar), 0.1)
	out["bare"] = FN.filter(func(f: String) -> bool: return not free and _bare(f, out))
	return out

const LIFT := Vector3(4.0, 7.0, 3.0)       # deg: so far a finger lifts off when it shifts on a thing held for long: knuckle, middle, last joint
## no thumb lies on this finger, it can lift
func _bare(f: String, h: Dictionary) -> bool:
	var p := _finger(f, h.fingers[f] - Vector4(0.0, LIFT.x, LIFT.y, LIFT.z)); var t: Array = thumb_pose(h.thumb)[0]
	for i in [1, 2]:
		for j in [1, 2]:
			var c := Geometry3D.get_closest_points_between_segments(p[i], p[i + 1], t[j], t[j + 1])
			if c[0].distance_to(c[1]) < lerpf(J[f].back[i], J[f].back[i + 1], 0.5) + lerpf(J.thumb.palm[j], J.thumb.palm[j + 1], 0.5) + 0.001: return false
	return true

const FIST := {"index": 74.0, "middle": 78.0, "ring": 80.0, "pinky": 82.0}                                                        # the knuckles of a fist
const LOOSE := {"middle": Vector3(48, 62, 34), "ring": Vector3(58, 72, 40), "pinky": Vector3(60, 70, 38)}      # the fingers that are not asked, when one points

## the middle of the thumb's pad
func _pad(P: Array) -> Vector3: return (P[0][2] as Vector3).lerp(P[0][3], 0.62) + (P[1][2] as Basis).z * lerpf(J.thumb.palm[2], J.thumb.palm[3], 0.62)

## where a thumb likes to lie when the fingers are closed: across the backs of index and middle finger: [[place on the skin, the way the pad looks, how much less it is liked]]
func _wishes(kind: String, fingers: Dictionary) -> Array:
	var o := []
	for w in [["index", 1, 0.62, 0.0], ["index", 2, 0.35, 1.0], ["middle", 1, 0.62, 2.0], ["middle", 2, 0.35, 3.0]]:
		if w[0] == "index" and kind in ["point", "button"]: continue
		var f: String = w[0]; var p := _finger(f, fingers[f]); var i: int = w[1]; var y: Vector3 = (p[i + 1] - p[i]).normalized(); var z := _root(fingers[f].x, fingers[f].y).x.cross(y)
		o.append([(p[i] as Vector3).lerp(p[i + 1], w[2]) - z * lerpf(J[f].back[i], J[f].back[i + 1], w[2]), z, w[3]])
	return o

static func _thick(v: Vector3, x: Vector3, z: Vector3, half: float, front: float, back: float) -> float:      # from a bone's line to its skin, the way v goes
	var a := v.dot(x); var c := v.dot(z); var l := a * a + c * c
	if l < 1e-12: return half
	var t := front if c > 0.0 else back; return sqrt(l / (a * a / (half * half) + c * c / (t * t)))

## the thumb's bones for its five angles: [joint points x4, frames x3]
func thumb_pose(a: Array) -> Array:
	var B := Basis(Vector3(0, 1, 0), deg_to_rad(a[0])) * Basis(Vector3(1, 0, 0), deg_to_rad(a[1])) * Basis(TF.y, deg_to_rad(a[2])) * TF
	var p: Vector3 = J.thumb.p[0]; var o := [p]; var fr := []; var bend := [0.0, float(a[3]), float(a[4])]
	for i in 3: B = B * Basis(Vector3(1, 0, 0), deg_to_rad(bend[i])); fr.append(B.orthonormalized()); p += B.y * float(tl[i]); o.append(p)
	return [o, fr]

func _thumb_gap(a: Array, bar: Array) -> float:
	var p: Array = thumb_pose(a)[0]; var th: Array = J.thumb.palm; var m := 1.0
	if bar.is_empty(): return 0.0
	for i in [1, 2]:
		for k in [0.3, 0.6, 0.9]: m = minf(m, _bar_gap((p[i] as Vector3).lerp(p[i + 1], k), lerpf(th[i], th[i + 1], k), bar))
	return m

## m: how deep a thumb (thumb_pose) stands in the bar, its soft root skin too, and how deep in the bar's foot. For the tests
func thumb_in(P: Array, bar: Array) -> Vector2:
	var T: Dictionary = J.thumb; var o := Vector2.ZERO; var r0 := thumb_pose([0.0, 0.0, 0.0, 0.0, 0.0]); var move := range(3).map(func(i: int) -> Transform3D: return Transform3D(P[1][i], P[0][i]) * Transform3D(r0[1][i], r0[0][i]).affine_inverse())
	for q in web: o.x = maxf(o.x, -_bar_gap(q[0] * (1.0 - q[1] - q[2] - q[3]) + move[0] * (q[0] as Vector3) * q[1] + move[1] * (q[0] as Vector3) * q[2] + move[2] * (q[0] as Vector3) * q[3], 0.0, bar))
	for i in [1, 2]:
		for k: float in [0.25, 0.42, 0.6, 0.78, 0.95]:
			var q: Vector3 = (P[0][i] as Vector3).lerp(P[0][i + 1], k); var B: Basis = P[1][i]; var pa := lerpf(T.palm[i], T.palm[i + 1], k); var ha := lerpf(T.half[i], T.half[i + 1], k); var ba := lerpf(T.back[i], T.back[i + 1], k)
			var to: Vector3 = bar[0] + bar[1] * (q - bar[0]).dot(bar[1]) - q; o.x = maxf(o.x, -_bar_gap(q, _thick(to, B.x, B.z, ha, pa, ba), bar)); o.y = maxf(o.y, _in_foot(q, _thick(bar[1], B.x, B.z, ha, pa, ba), pa, bar))
	return o

## [its five angles, how it swings on its way there, where it waits before]. Its place is searched for: the pad on one of the wished places or, where they are out of its reach, on the thing itself from the other side (on_bar), no bone in the bar, in a finger or in the palm, as near to where it likes to be as that allows
func _thumb(wishes: Array, bar: Array, fingers: Dictionary, on_bar: bool, come: Callable) -> Array:
	var seg := []
	for f in ["index", "middle", "ring"]:
		var p := _finger(f, fingers[f]); var x := _root(fingers[f].x, fingers[f].y).x
		for i in 3: var y: Vector3 = (p[i + 1] - p[i]).normalized(); var j: Dictionary = J[f]; seg.append([p[i], p[i + 1], x, x.cross(y), lerpf(j.half[i], j.half[i + 1], 0.5), lerpf(j.palm[maxi(i, 1)], j.palm[i + 1], 0.5), lerpf(j.back[maxi(i, 1)], j.back[i + 1], 0.5)])
	var T: Dictionary = J.thumb; var best := []; var z := Vector3.ZERO; var back := Vector3.ZERO
	var over := 80.0 * smoothstep(THIN.x + 0.003, THIN.y, bar[2]) if on_bar else 0.0      # over her fingers it closes round a thin rod only
	if on_bar: var u: Vector3 = bar[1]; z = (Vector3(0, 0, 1) - u * u.z).normalized(); back = z.cross(u).normalized(); if back.y > 0.0: back = -back
	var r0 := thumb_pose([0.0, 0.0, 0.0, 0.0, 0.0]); var rest := range(3).map(func(i: int) -> Transform3D: return Transform3D(r0[1][i], r0[0][i]).affine_inverse())
	var inside := func(P: Array) -> float:      # what its skin costs in the thing, in the fingers and in the palm
		var p: Array = P[0]; var fr: Array = P[1]; var c := 0.0
		for i in 3:
			var B: Basis = fr[i]
			for k in ([0.25, 0.6, 0.95] if i > 0 else [0.55, 0.9]):
				var q: Vector3 = (p[i] as Vector3).lerp(p[i + 1], k); var pa := lerpf(T.palm[i], T.palm[i + 1], k); var ha := lerpf(T.half[i], T.half[i + 1], k); var ba := lerpf(T.back[i], T.back[i + 1], k)
				if not bar.is_empty():
					c += HARD * pow(minf(0.0, _bar_gap(q, pa, bar) + (SOFT if i > 0 else SOFT_ROOT)), 2.0)
					if i > 0: c += HARD * pow(maxf(0.0, _in_foot(q, _thick(bar[1], B.x, B.z, ha, pa, ba), pa, bar) - SOFT), 2.0)
				for s in seg:
					var ab: Vector3 = s[1] - s[0]; var n := s[0] + ab * clampf((q - s[0]).dot(ab) / ab.length_squared(), 0.0, 1.0) - q as Vector3; var d := n.length()
					if d < 0.034: c += HARD * pow(minf(0.0, d - _thick(n, B.x, B.z, ha, pa, ba) - _thick(-n, s[2], s[3], s[4], s[5], s[6]) + (SOFT * 0.5 if i > 0 else SOFT_ROOT)), 2.0)
				if i > 0: c += HARD * pow(minf(0.0, _palm_gap(q, pa) + SOFT), 2.0)
		if not bar.is_empty():
			var g1: Transform3D = Transform3D(fr[0], p[0]) * rest[0]; var g2: Transform3D = Transform3D(fr[1], p[1]) * rest[1]; var g3: Transform3D = Transform3D(fr[2], p[2]) * rest[2]
			for q in web: c += WEB * HARD * pow(minf(0.0, _bar_gap(q[0] * (1.0 - q[1] - q[2] - q[3]) + g1 * (q[0] as Vector3) * q[1] + g2 * (q[0] as Vector3) * q[2] + g3 * (q[0] as Vector3) * q[3], 0.0, bar) + SOFT_WEB), 2.0)
		return c
	var cost := func(a: Array) -> float:
		var P := thumb_pose(a); var fr: Array = P[1]; var pad := _pad(P); var look: Vector3 = (fr[2] as Basis).z; var c := 1e9
		for w in wishes: c = minf(c, (pad - w[0]).length_squared() * 1e6 + 60.0 * (1.0 - look.dot(w[1])) + float(w[2]) + over)
		if on_bar:
			var d := pad - (bar[0] as Vector3); var al := d.dot(bar[1]); d -= bar[1] * al; var dir := d.normalized(); var ang := rad_to_deg(atan2(dir.dot(back), dir.dot(z))); if ang < -60.0: ang += 360.0
			var up := 90.0 - rad_to_deg((fr[2] as Basis).y.angle_to(bar[1]))
			c = minf(c, 3.0e6 * pow(d.length() - float(bar[2]), 2.0) + 60.0 * (1.0 + look.dot(dir)) + 5.0 + 0.004 * pow(ang - 130.0, 2.0) + 0.05 * pow(up - UP, 2.0) + 1.0e6 * pow(maxf(0.0, al - (float(bar[4]) if is_finite(bar[4]) else float(bar[3]) - 0.008)), 2.0))
			c += 1.0 * pow(maxf(0.0, a[0] - 10.0), 2.0)      # round the bar from outside, never folded into the palm behind it
		c += inside.call(P)
		for i in 5: c += 0.004 * pow(a[i] - THUMB_EASY[i], 2.0)
		c += 0.3 * pow(maxf(0.0, a[4] - 30.0), 2.0) + 0.2 * pow(maxf(0.0, a[3] - 40.0), 2.0)      # a thumb bends in both its joints, sharply in none
		return c
	best = _down(cost, THUMB_FROM, 14.0, 0.8)
	# it waits where the thing passes by it into the hand: beside the index finger, or down at the thing's near side, whence it can go round it without going
	# through it. And it swings from there by as little as is needed
	if bar.is_empty(): return [best, [0.0, 0.0, 0.0, 0.0, 0.0], THUMB_OPEN]
	# (looked at up to its last moment, .97: until 2 Jan 2027 it ended at .9, and round a 60 mm bar in a window the thumb cut 4 mm into the bar's foot just before it lay still)
	var ready := []; var swing := []; var least := INF; var on: Vector3 = bar[0]
	for from: Array in ([THUMB_DOWN, THUMB_OPEN] if best[1] < -30.0 else [THUMB_OPEN, THUMB_DOWN]):
		var wait := func(a: Array) -> float:
			var P := thumb_pose(a); var c := 0.0
			for k: float in [0.0, 0.12, 0.3, 0.5, 0.75, 1.0]: bar[0] = on + come.call(k); c += inside.call(P)
			bar[0] = on
			for i in 5: c += 0.02 * pow(a[i] - from[i], 2.0)
			return c
		var a := _down(wait, [from], 16.0, 1.5)
		var way := func(v: Array) -> float:
			var c := 0.0
			for t: float in [0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 0.97]: c += maxf(0.0, inside.call(thumb_pose(thumb_way(a, best, v, t))) - 4.0 * t)
			for i in 5: c += 0.012 * v[i] * v[i]
			return c
		var v := _down(way, [[0.0, 0.0, 0.0, 0.0, 0.0]], 16.0, 3.0, [1, 3, 4, 0], 48.0); var c: float = way.call(v) + wait.call(a)
		if c < least: least = c; ready = a; swing = v
		if least < 60.0: break
	return [best, swing, ready]

## the five angles that cost least, looked for step by step from each of these places; free: no limit but this one to both sides
static func _down(cost: Callable, from: Array, h0: float, h1: float, which := [0, 1, 2, 3, 4], free := 0.0) -> Array:
	var best := []; var bc := INF
	for st: Array in from:
		var a := st.duplicate(); var c: float = cost.call(a); var h := h0
		while h > h1:
			var moved := false
			for i: int in which:
				for sg: float in [1.0, -1.0]:
					var b := a.duplicate(); b[i] = clampf(b[i] + sg * h, -free if free > 0.0 else THUMB_LIM[i].x, free if free > 0.0 else THUMB_LIM[i].y); var cb: float = cost.call(b)
					if cb < c - 1e-6: a = b; c = cb; moved = true
			if not moved: h *= 0.5
		if c < bc: bc = c; best = a
	return best

## the thumb between where it waits (t 0) and its place on the thing (1), swinging round by v
static func thumb_way(from: Array, to: Array, v: Array, t: float) -> Array:
	var o := []
	for i in 5: o.append(clampf(lerpf(from[i], to[i], t) + v[i] * 4.0 * t * (1.0 - t), THUMB_LIM[i].x, THUMB_LIM[i].y))
	return o
const THUMB_OPEN := [-14.0, 0.0, 6.0, 10.0, 12.0]
const THUMB_DOWN := [-14.0, -52.0, 10.0, 10.0, 12.0]
const THUMB_FROM := [THUMB_EASY, [24.0, -50.0, 32.0, 40.0, 50.0], [-20.0, -58.0, 45.0, 45.0, 40.0], [-14.0, -58.0, 24.0, 50.0, 46.0], [10.0, -32.0, 50.0, 10.0, 25.0], [-20.0, -56.0, 5.0, 45.0, 30.0], [-22.0, -56.0, 2.0, 22.0, 68.0], [40.0, -20.0, 10.0, 10.0, 10.0]]      # where the search sets out from
const WEB := 3.0              # and one of the places of its soft root skin, against that
const HARD := 12.0e6          # what a millimetre in something costs the thumb: far more than reaching its place gives

## every finger bone's frame in the left hand's own space, for the drawing and the lab: {bone name without side: Transform3D}
func bones(h: Dictionary) -> Dictionary:
	var out := {}
	for f in h.fingers:
		var a: Vector4 = h.fingers[f]; var p := _finger(f, a); var B := _root(a.x, a.y)
		for i in 3:
			if i > 0: B = B * Basis(Vector3(1, 0, 0), deg_to_rad(a[i + 1]))
			out["%s_0%d" % [f, i + 1]] = Transform3D(B, p[i])
	var T := thumb_pose(h.thumb)
	for i in 3: out["thumb_0%d" % (i + 1)] = Transform3D(T[1][i], T[0][i])
	return out

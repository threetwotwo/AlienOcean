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
const LIM := [Vector2(-10.0, 88.0), Vector2(0.0, 108.0), Vector2(0.0, 72.0)]
const PALM_Z := 0.0150        # m: the palm's skin under the middle of the hand
const KNUCKLE_PALM := 0.0135  # m: skin under the knuckle joints
const THUMB_UP := 0.042       # m: a button on a stick's end may stand this far above the palm's middle for her thumb; the hand slides up a longer stick
const THUMB_LIM := [Vector2(-30.0, 30.0), Vector2(-30.0, 32.0), Vector2(-25.0, 28.0), Vector2(-15.0, 50.0), Vector2(-12.0, 58.0)]

var J := {}                   # finger -> {p: [knuckle, joint, joint, tip], palm: skin thickness at them, back}
var TF: Basis                 # the thumb's first bone at rest: x its hinge, y along it, z the way it bends
var tl := [0.03, 0.03, 0.03]
var ok := false

func _init(bind: Dictionary) -> void:
	if not bind.has("hand"): return
	for f in bind.hand:
		var h: Dictionary = bind.hand[f]
		J[f] = {"p": h.p.map(func(q): return Vector3(q[0], q[1], q[2])), "palm": h.palm, "back": h.back, "half": h.half}
	var hb := _basis(bind.bones["hand_l"]); var tb := _basis(bind.bones["thumb_01_l"])
	TF = (hb.inverse() * tb).orthonormalized()
	var t: Array = J.thumb.p
	tl = [t[0].distance_to(t[1]), t[1].distance_to(t[2]), t[2].distance_to(t[3])]
	ok = true

static func _basis(d: Dictionary) -> Basis:
	return Basis(Vector3(d.x[0], d.x[1], d.x[2]), Vector3(d.y[0], d.y[1], d.y[2]), Vector3(d.z[0], d.z[1], d.z[2]))

func lens(f: String) -> Array: var p: Array = J[f].p; return [p[0].distance_to(p[1]), p[1].distance_to(p[2]), p[2].distance_to(p[3])]

## where the thing lies in the (left) hand: [middle, axis, palm direction]
func seat(kind: String, r: float) -> Array:
	var a: Vector3 = J.index.p[0]; var b: Vector3 = J.pinky.p[0]
	var u := (a - b).normalized(); var m := (J.middle.p[0] + J.ring.p[0]) * 0.5 as Vector3
	var fwd := Vector3(0, 0, 1).cross(u).normalized()      # along the fingers, square to the knuckles
	if kind == "button":
		var tip: Vector3 = _finger("index", Vector4(0.0, 22.0, 16.0, 8.0))[3]
		return [tip + Vector3(0, -0.004, -0.001), Vector3(1, 0, 0), Vector3(0, 0.80, -0.60).normalized()]
	return [m + fwd * (-0.45 * r - 0.010) + Vector3(0, 0, -(KNUCKLE_PALM + r)), u, Vector3(0, 0, -1)]

## the wrist's frame for a record that stands in the world (at, axis, palm; side "L" or "R")
func place(g: Dictionary, side: String) -> Transform3D:
	var s := seat(g.kind, g.r); var k := 1.0 if side == "L" else -1.0
	var c := Vector3(s[0].x * k, s[0].y, s[0].z); var u := Vector3(s[1].x * k, s[1].y, s[1].z); var n := Vector3(s[2].x * k, s[2].y, s[2].z)
	var B := _pair(g.axis, g.palm) * _pair(u, n).inverse()
	return Transform3D(B, (g.at as Vector3) + (g.axis as Vector3).normalized() * maxf(0.0, float(g.get("top", 0.0)) - THUMB_UP) - B * c)

static func _pair(u: Vector3, n: Vector3) -> Basis:
	u = u.normalized(); n = (n - u * n.dot(u)).normalized(); return Basis(u, n, u.cross(n))

## a finger's joints for (abduction towards the thumb, three bends)
func _finger(f: String, a: Vector4) -> Array:
	var d0 := Vector3(sin(deg_to_rad(a.x)), cos(deg_to_rad(a.x)), 0.0); var ax := d0.cross(Vector3(0, 0, -1)).normalized()
	var p: Vector3 = J[f].p[0]; var o := [p]; var phi := 0.0; var L := lens(f)
	for i in 3: phi += a[i + 1]; p += Basis(ax, deg_to_rad(phi)) * d0 * float(L[i]); o.append(p)
	return o

static func _bar_gap(q: Vector3, th: float, g: Array) -> float:      # from the skin at q to the bar [middle, axis, r, half length]
	var t := clampf((q - g[0]).dot(g[1]), -g[3], g[3]); return q.distance_to(g[0] + g[1] * t) - float(g[2]) - th

func _palm_gap(q: Vector3, th: float) -> float:
	var y1: float = J.middle.p[0].y
	if q.y > y1 + 0.004 or q.y < 0.0 or absf(q.x) > 0.05: return 1.0
	return -q.z - lerpf(PALM_Z + 0.005, PALM_Z, smoothstep(0.03, 0.07, q.y)) - th * 0.8

func _gap(f: String, a: Vector4, i: int, g: Array) -> float:      # the nearest of bone i's skin to the thing (and to the palm)
	var p := _finger(f, a); var th: Array = J[f].palm; var m := 1.0
	for k in [0.35, 0.65, 0.95]:
		var q: Vector3 = (p[i] as Vector3).lerp(p[i + 1], k); var t := lerpf(th[i], th[i + 1], k)
		m = minf(m, _bar_gap(q, t, g)); if i > 0: m = minf(m, _palm_gap(q, t))
	return m

## the hold: {fingers: {name: Vector4}, thumb: [five angles], miss: {name: mm of air left}}
func close(g: Dictionary) -> Dictionary:
	var kind: String = g.kind; var s := seat(kind, g.r); var out := {"fingers": {}, "thumb": [], "miss": {}, "kind": kind}
	if kind == "button":
		out.fingers = {"index": Vector4(0, 22, 16, 8), "middle": Vector4(-1, 48, 62, 34), "ring": Vector4(-3, 58, 72, 40), "pinky": Vector4(-6, 60, 70, 38)}
		out.thumb = [-8.0, 6.0, 8.0, 30.0, 24.0]
		return out
	var bar := [s[0], s[1], float(g.r), float(g.get("length", 0.1)) * 0.5]
	var off := {"index": 1.5, "middle": 0.0, "ring": -1.0, "pinky": -2.5}
	var lean := rad_to_deg(atan2(-s[1].y, s[1].x)) * 0.6      # the fingers turn towards square with a slanting bar
	for f in FN:
		if g.has("waves"): bar[2] = float(g.waves[FN.find(f)])      # a grip shaped for fingers: its radius under each, index first
		var a := Vector4(lean + off[f], LIM[0].x, 8.0, 5.0)
		if kind == "stick" and g.has("trigger") and f == "index": a.y = 12.0
		for i in 3:
			var x: float = a[i + 1]; var hit := false; var give := SOFT_ROOT if i == 0 else SOFT
			while x < LIM[i].y:
				a[i + 1] = x
				if _gap(f, a, i, bar) < -give: hit = true; break
				x += 3.0
			if hit:
				var lo := x - 3.0; var hi := x
				for _k in 7:
					var mid := 0.5 * (lo + hi); a[i + 1] = mid
					if _gap(f, a, i, bar) < -give: hi = mid
					else: lo = mid
				a[i + 1] = maxf(lo, LIM[i].x)
			else: a[i + 1] = LIM[i].y if i > 0 else 72.0

		out.fingers[f] = a
		out.miss[f] = snappedf(1000.0 * minf(_gap(f, a, 1, bar), _gap(f, a, 2, bar)), 0.1)
	bar[2] = float(g.r)
	# the thumb goes round the other way: from the near side of the bar to its front, just past the index finger
	var ix := _finger("index", out.fingers.index); var u: Vector3 = s[1]
	var along: float = ((ix[2] as Vector3) - s[0]).dot(u); var ang := 112.0; var up := 0.004
	if kind == "stick": ang = 95.0; up = 0.012
	if g.has("thumb"): ang = float(g.thumb[0]); up = float(g.thumb[1])
	var z := (Vector3(0, 0, 1) - u * u.z).normalized(); var back := z.cross(u).normalized(); if back.y > 0.0: back = -back
	var dir := z * cos(deg_to_rad(ang)) + back * sin(deg_to_rad(ang))
	var goal := (s[0] as Vector3) + u * (along + up) + dir * (float(g.r) + 0.009)
	if g.has("top"): goal = (s[0] as Vector3) + u * minf(float(g.top), THUMB_UP)      # m along the axis: a button on the stick's end, under the thumb
	if g.has("top"): bar = [(s[0] as Vector3) - u * float(g.r), u, float(g.r), THUMB_UP]      # for the thumb it has a round end just under the button
	out.thumb = _thumb(goal, bar, out.fingers, -u if g.has("top") else Vector3.ZERO)
	out.miss["thumb"] = snappedf(1000.0 * _thumb_gap(out.thumb, bar), 0.1)
	if g.has("top"): var P := thumb_pose(out.thumb); var skin: Vector3 = (P[0][2] as Vector3).lerp(P[0][3], 0.72) + (P[1][2] as Basis).z * float(J.thumb.palm[3]); out.miss["thumb"] = snappedf(1000.0 * ((skin - goal).dot(u)), 0.1); out.miss["aside"] = snappedf(1000.0 * (skin - goal - u * (skin - goal).dot(u)).length(), 0.1)
	return out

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

## its place is searched for: the pad on the wished point, no bone in the bar, in a finger or in the palm, as near to rest as that allows
func _thumb(goal: Vector3, bar: Array, fingers: Dictionary, press := Vector3.ZERO) -> Array:
	var seg := []
	for f in ["index", "middle"]:
		if fingers.has(f): var p := _finger(f, fingers[f]); for i in 3: seg.append([p[i], p[i + 1], lerpf(J[f].half[i], J[f].half[i + 1], 0.5)])
	var th: Array = J.thumb.palm
	var cost := func(a: Array) -> float:
		var P := thumb_pose(a); var p: Array = P[0]; var pad: Vector3 = (p[2] as Vector3).lerp(p[3], 0.72)
		var c: float = (pad + (P[1][2] as Basis).z * float(th[3]) * 0.55 - goal).length_squared() * 1e6
		if not bar.is_empty():
			var to: Vector3 = press if press != Vector3.ZERO else bar[0] + bar[1] * (pad - bar[0]).dot(bar[1]) - pad
			c += 90.0 * (1.0 - (P[1][2] as Basis).z.dot(to.normalized()))      # its pad looks at the bar, not its nail
		for i in [1, 2]:
			for k in [0.3, 0.6, 0.95]:
				var q: Vector3 = (p[i] as Vector3).lerp(p[i + 1], k); var t := lerpf(th[i], th[i + 1], k)
				if not bar.is_empty(): c += 4.0e6 * pow(minf(0.0, _bar_gap(q, t, bar) + SOFT), 2.0)
				for s in seg:
					var ab: Vector3 = s[1] - s[0]; var u := clampf((q - s[0]).dot(ab) / ab.length_squared(), 0.0, 1.0)
					c += 3.0e6 * pow(minf(0.0, q.distance_to(s[0] + ab * u) - float(s[2]) - t * 0.92 + SOFT), 2.0)
				c += 3.0e6 * pow(minf(0.0, _palm_gap(q, t * 0.7)), 2.0)
		return c + 0.012 * (a[0] * a[0] + 2.0 * a[1] * a[1] + 1.5 * a[2] * a[2]) + 0.006 * (pow(a[3] - 15.0, 2.0) + pow(a[4] - 18.0, 2.0))
	var best := [0.0, 0.0, 0.0, 15.0, 20.0]; var bc: float = 1e18
	for st in [[0.0, 0.0, 0.0, 15.0, 20.0], [25.0, 10.0, 10.0, 20.0, 25.0], [-25.0, 10.0, -10.0, 20.0, 25.0], [0.0, -25.0, 0.0, 30.0, 30.0]]:
		var a: Array = st.duplicate(); var c: float = cost.call(a); var h := 12.0
		while h > 0.6:
			var moved := false
			for i in 5:
				for sg in [1.0, -1.0]:
					var b := a.duplicate(); b[i] = clampf(b[i] + sg * h, THUMB_LIM[i].x, THUMB_LIM[i].y); var cb: float = cost.call(b)
					if cb < c - 1e-6: a = b; c = cb; moved = true
			if not moved: h *= 0.5
		if c < bc: bc = c; best = a
	return best

## every finger bone's frame in the left hand's own space, for the drawing and the lab: {bone name without side: Transform3D}
func bones(h: Dictionary) -> Dictionary:
	var out := {}
	for f in h.fingers:
		var a: Vector4 = h.fingers[f]; var p := _finger(f, a); var d0 := Vector3(sin(deg_to_rad(a.x)), cos(deg_to_rad(a.x)), 0.0); var ax := d0.cross(Vector3(0, 0, -1)).normalized(); var phi := 0.0
		for i in 3:
			phi += a[i + 1]; var y := Basis(ax, deg_to_rad(phi)) * d0
			out["%s_0%d" % [f, i + 1]] = Transform3D(Basis(y.cross(Basis(ax, PI * 0.5) * y), y, Basis(ax, PI * 0.5) * y), p[i])
	var T := thumb_pose(h.thumb)
	for i in 3: out["thumb_0%d" % (i + 1)] = Transform3D(T[1][i], T[0][i])
	return out

## M04 her hand trails along what she passes 0.1.0 (28 Dec 2026, Gary: "Feeling of graceful fingers, tactile. She wants to touch. The water. The grass. The surfaces.").
## ROOT: a hand touched a surface only when she lay still on the sand or crept along a rock (limb_reflex.gd); swimming past, her arms knew the stroke and nothing else. A child reaches out to what goes by.
## Now the hand on that side leaves the stroke, comes over the surface fingertips first and runs along it as she swims on, lies there a moment or two, feels a little to and fro, and goes back to its stroke. One hand at a
## time; when, how long and where on it comes from a low-discrepancy row, so no two touches are alike. The other arm swims on. The fingers find the surface by themselves (finger_mind.gd).
## The arm is the scull's (turn_scull.gd: shoulder, elbow, the forearm's roll inside a person's range); only its path is another. Portable core (no nodes, no rendering).
extends "res://core/m04_body/turn_scull.gd"

const LOOK := 0.62                       # m from beside her shoulder: so far she looks for something to touch
const REACH := Vector2(0.90, 0.97)       # of her arm: she goes for what is nearer than x, and lets go past y
const NEAREST := 0.34                    # of her arm: closer than this there is no room for a hand
const OVER := Vector2(0.058, 0.128)      # m: her wrist over the surface, her fingers slanting down to it; the further away it is, the steeper, till only the tips reach it
const OVER_SOFT := Vector2(0.095, 0.150) # ... over grass: her fingers slant into it
const DEEP := 0.055                      # m: ... that deep under its tips
const THIN := 0.12                       # of a close meadow: fewer leaves than that are not worth a touch
const ABOVE := 0.09                      # m: so far off the surface her hand comes in and leaves
const LONG := 0.148                      # m from her wrist to her fingertips, softly bent
const STRETCHED := 0.170                 # ... and straight
const ASIDE := 0.38                      # rad a wrist turns to the side at most
const TIP := 0.10                        # ... and a little nearer to it than that
const LONG_ARM := 0.82                   # of her arm: her hand runs along it that far from her shoulder
const AMONG := 0.10                      # m: the tips stand so much over her shoulder and her hand still goes over them, as one walks through tall wheat (higher, she is in the meadow)
const WIDE := 0.16                        # m: what lies under her she looks for so much further out to the side
const ASIDE_ARM := 0.62                  # ... and there her arm lies so much to the side (the rest of it ahead)
const WRIST := Vector2(1.05, 0.9)        # rad it bends back and toward the palm at most
const LANDS := 0.030                     # m a finger still bent from the stroke hangs under the hand's line as it comes in: so much flatter the hand lands
const CURL := 0.055                      # m a softly bent finger reaches under her palm
const IN := 0.46                         # s: out to it
const OUT := 0.55                        # s: ... and back into the stroke
const STAY := Vector2(1.1, 2.8)          # s along it
const PAUSE := Vector2(0.6, 1.8)         # s till she wants to touch again
const RESTED := 3.3                      # s: ... after a hand has lain on something or brushed the sand (limb_reflex.gd BRUSH_COOL)
const FAST := Vector2(2.3, 2.7)          # m/s: slower than x she reaches for things, faster than y never
const SLOW := Vector2(0.30, 0.75)         # m/s: slower than this beside a wall, over the sand, a hand does not run along it but is laid down (limb_reflex.gd)
const WAIT := 0.05                       # m: ... and so much further till her palm looks at it
const NOTICE := 0.42                      # s her eyes are on it before her hand leaves the stroke (people look at what they reach for before the hand sets out, and look away again as it arrives)
const GOES_ON := 0.85                     # s: what she sets out for must still be there so much later
const LOOKED := 0.35                      # s ... and on it still once her palm lies there
const LONELY := 5.0                       # s: a touch that comes sooner after the last one she looks at only every second time: her fingers know the way
const LEANS := Vector3(2.0, 7.0, 5.0)     # deg her ribs go along with the hand that reaches: to the front, that shoulder ahead, that shoulder down to it
const FEEL := Vector2(0.075, 0.030)      # m her hand strays to and fro along it, hanging still .. swimming

var ws := {"L": 0.0, "R": 0.0}           # 0..1: how far this arm is the touch's
var hand := ""                           # the one that touches, or ""
var left := 0.0                          # s it stays; below 0: s till the next
var count := 0
var goal := {}                           # per hand: the wrist against her shoulder (world, m), eased
var norm := {}                           # per hand: the surface's way out
var high := {}                           # per hand: the wrist over the surface (m)
var face := {}                           # per hand: a point of the surface (world)
var palm := {"L": 0.0, "R": 0.0}         # per hand: 1 = the palm looks at the surface; till then she waits over it
var soft_top := Callable()               # where the grass's tips are: (place, within) -> {"y", "share"} or {} (GrassField.grass_top)
var soft := {"L": 0.0, "R": 0.0}         # per hand: 1 = what it runs along is grass
var pressing := 0.0                      # 0..1: she presses toward the sand (m02 floor_press)
var look := {}                           # what her eyes go to: {"pos" (world), "w"}, or {}
var chest := Vector3.ZERO                # rad her ribs lean with it (hip_lead.gd more_chest)
var carried := {}                        # per hand: how far her ribs carried this arm away a moment ago (hip_lead.gd): her hand stays on the surface all the same
var _aim := ""; var _aim_t := 0.0; var _on_t := 0.0; var _alone := 99.0; var _looks := false; var _look_w := 0.0; var _look_at := Vector3.ZERO
var _dip := {"L": 0.0, "R": 0.0}         # per hand: how steeply it points into the surface before lay()
var drawn := {}                          # per hand: how it was drawn a moment ago, after all that comes past this (body_rig.gd: the forearm's roll)
var way := {}                            # per hand: where its fingers lead
var _g := {"L": 0.0, "R": 0.0}
var _now := ""
var _look := {"L": 0.0, "R": 0.0}        # per hand 0..1: how far its palm is turned to it
var _high := {"L": 1.0, "R": 1.0}          # per hand 0..1: how far it is lifted off

func _init() -> void: whole = true
static func _row(i: int, k: float) -> float: return fposmod(0.5 + float(i) * k, 1.0)

## what lies within reach of this hand: a hard surface, or the top of a bed of grass if that is nearer (soft: her fingers hang into it) -> [a point of it, its way out, soft] or []
func _what(from: Vector3, go: Vector3, query: Callable) -> Array:
	var hit: Dictionary = query.call(from, LOOK, null); var hard := [] if hit.is_empty() or not hit.has("normal") else [hit.point, (hit.normal as Vector3).normalized(), 0.0]
	if not soft_top.is_valid(): return hard
	var at := from + Vector3(go.x, 0.0, go.z) * 0.12; var top: Dictionary = soft_top.call(at, 0.3); if top.is_empty() or float(top.share) < THIN: return hard
	var under := from.y - float(top.y); if under < -AMONG or under > LOOK or (not hard.is_empty() and from.distance_to(hard[0]) < under): return hard
	return [Vector3(at.x, float(top.y) - DEEP, at.z), Vector3.UP, 1.0]

## where this hand would run along it: [the wrist against her shoulder, the way out of the surface, where its fingers lead, the wrist over it, a point of it, soft], or []
func _seek(s: String, own: Dictionary, query: Callable, go: Vector3, ln: float, most: float, t: float, spd: float, later := 0.0) -> Array:
	var sg := -1.0 if s == "L" else 1.0; var sh: Vector3 = (own["shoulder" + s] as Vector3) + go * later; var cb := (own.chestMat as Transform3D).basis.orthonormalized(); var out := cb.x * sg
	var from := sh + out * 0.14 + go * 0.16 - cb.z * 0.10; var it := _what(from, go, query)
	if it.is_empty(): return []
	# what lies under her she touches with her arm out to the side, as one trails a hand through tall grass: straight down her hand was hidden under her, from behind and above nobody saw it
	var under_: float = smoothstep(0.55, 0.85, (it[1] as Vector3).dot(cb.z))
	if under_ > 0.0:
		var wide := from + out * (WIDE * under_); var it2 := _what(wide, go, query)
		if not it2.is_empty() and (it2[1] as Vector3).dot(it[1]) > 0.7: it = it2; from = wide
		else: under_ = 0.0
	var n: Vector3 = it[1]; var gives: bool = it[2] > 0.0
	if not gives and n.y > 0.7 and pressing > 0.3: return []      # (she wants down onto the sand: her hand goes to rest on it, limb_reflex.gd)
	if not gives and spd < (SLOW.y if n.y > 0.7 else SLOW.x) * (1.0 if s != hand else 0.75): return []      # (there a hand comes to rest: limb_reflex.gd)
	var along := go - n * go.dot(n)
	if along.length() < 0.2: along = -cb.z - n * (-cb.z).dot(n)
	along = along.normalized(); var stray: float = lerpf(FEEL.x, FEEL.y, smoothstep(0.2, 1.2, spd)); var swing := sin(t * 1.9 + float(count)) * stray + sin(t * 0.83) * stray * 0.6
	# a long arm, not one folded up beside her: as far ahead as leaves her elbow soft
	var low: float = OVER_SOFT.x if gives else OVER.x; var p := from + out * 0.03; p -= n * (p - (it[0] as Vector3)).dot(n); p -= sh
	var flat := (out - n * out.dot(n) - along * out.dot(along)).normalized(); var level := sqrt(maxf(0.0, pow(ln * LONG_ARM, 2.0) - pow(maxf(0.0, -p.dot(n) - low), 2.0)))      # (how far from under her shoulder her wrist gets)
	p += flat * (maxf(p.dot(flat), level * ASIDE_ARM) - p.dot(flat)) * under_
	p += along * (sqrt(maxf(0.0, pow(ln * LONG_ARM, 2.0) - (p + n * low - along * p.dot(along)).length_squared())) - p.dot(along) + swing)
	var over: float = clampf((-p.dot(n)) - sqrt(maxf(0.0, pow(ln * REACH.x * 0.98, 2.0) - (p - n * p.dot(n)).length_squared())), low, OVER_SOFT.y if gives else OVER.y); p += n * over
	var r := p.length() / ln
	return [p, n, along, over, it[0], it[2]] if r < most and r > NEAREST and p.dot(out) > -0.06 * ln else []

## where on it her fingertips come down: there she looks
func _spot(own: Dictionary, s: String, f: Array) -> Vector3: return (own["shoulder" + s] as Vector3) + f[0] - (f[1] as Vector3) * float(f[3]) + (f[2] as Vector3) * LONG

## the place her hand is on or on its way to (world), or INF
func touching() -> Vector3: return _look_at if hand != "" else Vector3.INF

## own: her pose; ok: her arms may; travel: the way she goes (unit) or her heading
func feel(own: Dictionary, query, ok: bool, travel: Vector3, spd: float, ln: float, busy: Dictionary, dt: float) -> void:
	_tt += dt; var found := {}
	if query != null and ok:
		if hand != "": found[hand] = _seek(hand, own, query, travel, ln, REACH.y, _tt, spd)
		elif spd < FAST.x and left <= 0.0:
			for s: String in ["L", "R"]:
				if float(busy.get(s, 0.0)) < 0.05: found[s] = _seek(s, own, query, travel, ln, REACH.x, _tt, spd)
	if maxf(float(busy.get("L", 0.0)), float(busy.get("R", 0.0))) > 0.05: left = minf(left, -RESTED)
	if hand == "":
		left = minf(0.0, left + dt)
		if left >= 0.0:
			var best := ""
			for s in found: if not (found[s] as Array).is_empty() and (best == "" or (found[s][0] as Vector3).length() < (found[best][0] as Vector3).length()): best = s
			if _aim != "" and (_aim == best or not (found.get(_aim, []) as Array).is_empty()): best = _aim      # (what she has set her eyes on)
			if best != _aim: _aim = best; _aim_t = 0.0; _looks = best != "" and (_alone > LONELY or count % 2 == 0)
			if best != "": _aim_t += dt; _look_at = _spot(own, best, found[best])
			if best != "" and _g[best] <= 0.0 and (_aim_t >= NOTICE or not _looks):
				if _seek(best, own, query, travel, ln, REACH.y, _tt, spd, minf(spd, FAST.x) * GOES_ON).is_empty(): left = -0.35; _aim = ""; best = ""      # (it ends just there: a hand sent out and called back at once is a twitch)
			if best != "" and _g[best] <= 0.0 and (_aim_t >= NOTICE or not _looks): hand = best; _aim = ""; count += 1; left = lerpf(STAY.x, STAY.y, _row(count, 0.7548777)); goal.erase(best); _on_t = 0.0
		else: _aim = ""
	else:
		left -= dt
		if left <= 0.0 or (found.get(hand, []) as Array).is_empty() or spd > FAST.y or float(busy.get(hand, 0.0)) > 0.05: left = -maxf(lerpf(PAUSE.x, PAUSE.y, _row(count, 0.5698403)), RESTED if norm.has(hand) and (norm[hand] as Vector3).y > 0.7 and soft[hand] <= 0.0 else 0.0); hand = ""
	_alone = 0.0 if hand != "" else _alone + dt
	if hand != "": _look_at = _spot(own, hand, found[hand]); _on_t += dt if float(palm[hand]) > 0.6 else 0.0
	_look_w = move_toward(_look_w, 1.0 if _aim != "" and _looks or hand != "" and _looks and _on_t < LOOKED else 0.0, dt / (0.12 if _aim != "" else 0.25))
	look = {"pos": _look_at, "w": smoothstep(0.0, 1.0, _look_w)} if _look_w > 0.0 else {}
	on = false; fingers = {}; chest = Vector3.ZERO
	for s: String in ["L", "R"]:
		_g[s] = move_toward(_g[s], 1.0 if s == hand else 0.0, dt / (IN if s == hand else OUT)); ws[s] = smoothstep(0.0, 1.0, _g[s])
		if s == hand:
			var f: Array = found[s]; var k := 1.0 - exp(-dt / 0.07)
			if not goal.has(s): goal[s] = f[0]; norm[s] = f[1]; way[s] = f[2]; high[s] = f[3]; face[s] = f[4]; soft[s] = f[5]
			goal[s] = (goal[s] as Vector3).lerp(f[0], k); norm[s] = (norm[s] as Vector3).lerp(f[1], k).normalized(); way[s] = (way[s] as Vector3).lerp(f[2], k).normalized(); high[s] = lerpf(high[s], f[3], k); face[s] = f[4]
		if _g[s] > 0.0: on = true
		var side_ := -1.0 if s == "L" else 1.0; chest += Vector3(LEANS.x, LEANS.y * side_, -LEANS.z * side_) * (PI / 180.0) * float(ws[s])
		# her palm turns to it on the way there; leaving she lifts her hand off first, and it turns back into the stroke over all the rest of the way (in the last half of it alone it spun round at 2000 deg/s)
		var gone: bool = s != hand; _look[s] = move_toward(float(_look[s]), smoothstep(0.0, 0.8, _g[s]) if gone else smoothstep(0.0, 0.5, float(ws[s])), dt / 0.08) if _g[s] > 0.0 else 0.0
		_high[s] = move_toward(float(_high[s]), maxf(1.0 - float(ws[s]), smoothstep(0.0, 0.45, 1.0 - _g[s])) if gone else 1.0 - float(ws[s]), dt / 0.10) if _g[s] > 0.0 else 1.0
	w = maxf(ws.L, ws.R)
	if not on: _was.clear(); _phi.clear()
var _tt := 0.0

func _begin(own: Dictionary, cb: Basis, _up: float, ln: float) -> void:
	_own = own; _cb0 = cb; _ln = ln
var _to := {}; var _own := {}; var _cb0 := Basis(); var _ln := 1.0
func _path(s: String, _outer: bool, _up: float) -> Vector3:
	_now = s; var sg := -1.0 if s == "L" else 1.0; var d: Vector3 = goal.get(s, Vector3.ZERO); if norm.has(s): d += (norm[s] as Vector3) * (ABOVE * float(_high[s]) + WAIT * (1.0 - float(palm[s])))      # (down onto it and up off it, never through it)
	if not goal.has(s): return Vector3(0.4, -0.2, 0.6)
	d -= (carried.get(s, Vector3.ZERO) as Vector3)
	_to[s] = d
	return Vector3(d.dot(_cb0.x) * sg, d.dot(_cb0.y), -d.dot(_cb0.z)) / _ln
func _share(_outer: bool) -> float: return ws[_now]
## where her elbow stands: level with her shoulder and her wrist over the surface, on the side from which a forearm can roll the palm to it (tried all round for hands before, beside and behind her: there the
## roll it takes is the middle of what a forearm has, 120 to 145 deg; elsewhere it runs into a stop, and the back of her hand comes to the wall)
func _pole(s: String, _outer: bool, _up: float) -> Vector3:
	var sg := -1.0 if s == "L" else 1.0; var usual := Vector3(0.80, -0.35, -0.45); if not _to.has(s): return usual
	var n: Vector3 = norm[s]; var a: Vector3 = (_to[s] as Vector3).normalized(); var p := a.cross(n) * sg; var k := smoothstep(0.15, 0.5, p.length()); if k <= 0.0: return usual
	p = p.normalized() - n * TIP
	# (inside what her elbow does: past that it is sent back to the middle of its range, not held at the edge, body_math.gd)
	var lim := BM.elbow_limit(Vector3.ZERO, (_to[s] as Vector3) * 0.5 + p * 0.1, _to[s], _cb0.x * sg, _cb0.y, -_cb0.z, true); if float(lim.turn) > 0.0: p = ((lim.e as Vector3) - (_to[s] as Vector3) * 0.5).normalized()
	return usual.normalized().slerp(Vector3(p.dot(_cb0.x) * sg, p.dot(_cb0.y), -p.dot(_cb0.z)).normalized(), k)
## on its way there and back the stroke she leaves is still in it, and a wide one goes through the wall: never nearer than her fingers need
func _off(s: String, at: Vector3, k: float) -> Vector3:
	if not norm.has(s): return at
	var n: Vector3 = norm[s]; var h := (at - (face[s] as Vector3)).dot(n) - lerpf(maxf(OVER.x - 0.004 + WAIT, float(_dip[s]) * (STRETCHED - CURL) + CURL + 0.036), OVER.x - 0.004, float(palm[s])); return at + n * (0.5 * (h + sqrt(h * h + 0.0004)) - h) * smoothstep(0.0, 0.25, k)
func _press(_s: String) -> float: return 0.0
func _face(s: String, _v: Vector3, _cb: Basis, _sg: float, _p: float) -> Vector3: return -(norm.get(s, Vector3.UP) as Vector3)
func _hard(_p: float, _k: float) -> float: return float(_look[_now])
func _free() -> float: return 0.0
func _opens(_s: String) -> float: return 0.35
func alone() -> float: return 0.0
func holds(sg: float) -> bool: return ws["L" if sg < 0.0 else "R"] > 0.5

func pose(own: Dictionary, rig, get_floor, dt: float) -> Dictionary:
	var out := super(own, rig, get_floor, dt)
	if on:
		for s: String in ["L", "R"]:
			var hx: Transform3D = out["hand" + s + "Mat"]
			var real: Basis = drawn.get(s, hx.basis)
			if ws[s] > 0.0:
				# (round to it, and pointing into it no more than her fingers are to slant: the steeper that is, the less of her palm she sees it with)
				var into := 0.0; var round := 0.0
				if norm.has(s): var slant: float = clampf(float(high[s]) / LONG, 0.0, 0.95); into = clampf(-real.y.dot(norm[s]), 0.0, 1.0); round = smoothstep(0.60, 0.90, real.z.dot(norm[s]) / sqrt(1.0 - slant * slant)) * (1.0 - smoothstep(0.03, 0.23, into - slant))
				palm[s] = move_toward(float(palm[s]), round * smoothstep(0.40, 0.80, float(ws[s])), dt / 0.22)
				_dip[s] = maxf(into, lerpf(float(_dip[s]), into, 1.0 - exp(-dt / 0.08)))
			else: palm[s] = 0.0
	last = out; return out
var last := {}

## the last word on the drawn hand (body_rig.gd, after the forearm's roll: a forearm turns no faster than an arm can, and a wrist bent on one that was not round yet pointed her fingers into the sand)
func finish(skel: Dictionary) -> void:
	for s: String in ["L", "R"]:
		var sd := s.to_lower(); var hx: Transform3D = skel["hand_" + sd]
		if ws[s] > 0.0: hx.basis = lay(s, hx.basis.orthonormalized(), (hx.origin - (skel["lowerarm_" + sd] as Transform3D).origin).normalized(), hx.origin).orthonormalized(); skel["hand_" + sd] = hx
		drawn[s] = hx.basis.orthonormalized()

## the hand itself, on the forearm as it is rolled (turn_scull.gd has turned the palm to the surface as far as a forearm rolls; a roll asked for here on top went past its stop and carried the
## fingers round into the wall): bent at the wrist till the fingers slant down to the surface, and a little to the side, toward where she goes
func lay(s: String, hb: Basis, fd: Vector3, wrist: Vector3) -> Basis:
	if ws[s] <= 0.0 or not norm.has(s): return hb
	var n: Vector3 = norm[s]; var k := smoothstep(0.0, 0.55, float(ws[s])); var arm := Basis(Quaternion(hb.y, fd)) * hb if hb.y.dot(fd) > -0.98 else hb
	var slant: float = asin(clampf(minf(float(high[s]), (wrist - (face[s] as Vector3)).dot(n)) / LONG, 0.0, 0.98)); var lead: Vector3 = way[s]; var fp := fd - n * fd.dot(n)
	if fp.length() > 0.15: lead = fp.normalized().slerp(lead, minf(1.0, lerpf(PI, ASIDE, smoothstep(0.15, 0.55, fp.length())) / maxf(fp.angle_to(lead), 1e-3))) if fp.normalized().dot(lead) > -0.98 else fp.normalized()
	var f := arm.inverse() * (lead * cos(slant) - n * sin(slant)); var had := arm.inverse() * hb.y
	var bend := lerpf(atan2(had.z, had.y), clampf(atan2(f.z, Vector2(f.x, f.y).length()), -WRIST.x, WRIST.y), k); var dev := lerpf(atan2(had.x, had.y), clampf(atan2(f.x, maxf(f.y, 0.2)), -ASIDE, ASIDE), k)
	var out := arm * Basis(Vector3.BACK, -dev) * Basis(Vector3.RIGHT, bend)
	# on the way down and up again no fingertip goes in: the hand slants no steeper than its wrist is high
	var most := clampf(((wrist - (face[s] as Vector3)).dot(n) - 0.012 - LANDS * (1.0 - float(palm[s]))) / STRETCHED, 0.0, 1.0); var dips := -out.y.dot(n)
	var flat := out.z.dot(n)      # (z: the back of her hand)
	if dips > most and flat > 0.15: out = out * Basis(Vector3.RIGHT, minf((dips - most) / flat, 1.0) * smoothstep(0.0, 0.12, float(ws[s])) * smoothstep(0.15, 0.45, flat))
	return out

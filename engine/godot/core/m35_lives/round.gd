## M35 Lives, the round 0.4.0 (ecosystem thread, 28 Dec 2026; 2 Jan 2027: they come to look at her): a small group that goes the same round all day as one: the batfish of the Sisters. Each keeps its own place in the group (its temperament says where: the bold and
## curious on her side and in front), squeezes in where the way is narrow and opens again behind. They know her, or not:
##   a rush           they are off down the way, whichever way leads from her, and shy of her for a while
##   calm company     they wait before the gate for her (the stage manager's rule: longer, never anything new), nearer each round
##   she hangs still  they leave their way and go slowly round before her, all in her picture, one after the other (RING); then they go on through the gate, and wait for her there
##   a young one      (`young_of`: {which: whose}) keeps close under the belly of a grown one wherever that goes, in the ring as well, and never comes to her face by itself
##   she swims along  they go at her pace, leave her a place among them, and wait when she stops
## Real and ours: sandboxes/grey_giants/PASS.md. Engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum {GO, WAIT, WITH, SHY, RING}
enum State {GO, WAIT, WITH, SHY, RING, FLEE = 3}      # (by name, for who draws them)
const DOING := ["going round together", "waiting at the gate", "swimming with you", "keeping away", "looking you over"]
const DEF := {"fid_m": 3.4, "still_k": 0.3, "rush_k": 3.4, "trust_s": 45.0, "trust_k": 0.35, "notice_m": 11.0, "trust_loss": 0.4, "n": 7, "cruise": 0.55, "most": 1.25, "flee": 5.4, "shy_s": 30.0, "wait_s": 9.0, "wait_her_s": 26.0, "join_m": 5.0, "join_trust": 0.45, "stop_s": 14.0, "apart": 0.95,
	"young_of": {}, "ring_s": 24.0, "ring_far": 2.5, "ring_half": 1.15, "ring_r": 0.8, "ring_v": 0.42, "ring_still": 2.5, "ring_near": 7.5, "ring_again": 70.0, "ring_rise": 0.95, "ring_tilt": 0.45, "look_s": 5.5}      # the ring: how long; its middle so far before her, m; half its straight part and the radius of its ends; their pace there
const STEP := 0.25

class Fish:
	extends RefCounted
	var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.FORWARD; var slot := Vector3.ZERO; var bold := 0.5; var curious := 0.5; var k := 1.0; var ph := 0.0; var state := 0; var quiet := 99.0; var by: Fish = null; var hand := 1.0      # quiet: s since it was frightened; by: the grown one a young one keeps to

var p := {}
var pts := PackedVector3Array()          # the round, closed, one point every STEP metres
var room := PackedFloat32Array()         # free water round each, m
var length := 0.0
var gate := 0.0                          # m along the round
var fish: Array = []
var state := GO; var state_t := 0.0
var c := 0.0; var v := 0.0               # where the middle of the group is on its round, m, and how fast
var trust := 0.0; var her_s := 0.0; var still := 0.0
var rounds := 0
var events: Array = []; var feels: Array = []      # feels: as in family.gd
var t := 0.0
var _waited := false; var _way := 1.0; var _wide := 1.0; var _spread := 1.0
var _shy := 0.0
var gaze := Vector3.ZERO                 # where she looks (the plug says it): the ring lies there
var free := Callable()                   # (from, to, how wide) -> bool: may a fish swim straight there?
var _ring := Vector3.ZERO; var _ahead := Vector3.FORWARD; var _ring_u := 0.0; var _order: Array = []; var _in := {};      # _in: who is still on the ring
var _ring_ease := 0.0; var _ring0 := Vector3.ZERO; var _ring_off := Vector3.ZERO; var _left := 0.0; var _mixing := 0.0;      # _mixing: s, they change places (into the ring, out of it) and keep wider apart
var _room_at := Callable()
var _new := false; var _mid := Vector3.ZERO

## route: points of the round (closed). gate_i: which of them is the gate. room_at: Callable(Vector3) -> m of free water.
func setup(route: PackedVector3Array, gate_i: int, room_at: Callable, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); var n := route.size(); var last := route[0]; pts.append(last)
	for i in n:
		if i == gate_i: gate = (pts.size() - 1) * STEP
		var a := route[(i + n - 1) % n]; var b := route[i]; var d := route[(i + 1) % n]; var e := route[(i + 2) % n]; var m := int(b.distance_to(d) / 0.02) + 1
		for j in range(1, m + 1):
			var q := b.cubic_interpolate(d, a, e, float(j) / m); var l := q.distance_to(last)
			if l >= STEP: last += (q - last) * (STEP / l); pts.append(last)
	length = pts.size() * STEP
	_room_at = room_at
	for q in pts: room.append(room_at.call(q))
	var soft := room.duplicate()
	for i in pts.size():                     # it narrows before the narrow place, not in it
		var least := 9.0
		for j in range(-5, 6): least = minf(least, room[posmod(i + j, pts.size())] + absf(j) * 0.05)
		soft[i] = least
	room = soft; var r := RandomNumberGenerator.new(); r.seed = seed_; var g := Nature.group(seed_, int(p.n)); var grown := float(int(p.n) - (p.young_of as Dictionary).size()); c = fposmod(gate - 14.0 - r.randf() * 6.0, length)
	for i in int(p.n):
		var f := Fish.new(); f.bold = g.bold[i]; f.curious = g.curious[i]; f.k = Nature.pace_k(g.lively[i]); f.ph = r.randf() * TAU; var a := TAU * i / grown + r.randf_range(-0.25, 0.25); var far := 0.0 if i == 0 else 1.0
		f.slot = Vector3(far * cos(a) * 1.05, far * sin(a) * 0.62 + r.randf_range(-0.12, 0.12), (i / (grown - 1.0) - 0.5) * 2.6 + 0.5 * (f.bold - 0.5)); fish.append(f); var whose: int = int(p.young_of.get(str(i), -1)); f.by = fish[whose] if whose >= 0 and whose < i else null; f.pos = _place(f, Vector3(0, 1e6, 0)); f.face = _dir(c)
	fish.map(func(f): f.vel = f.face * float(p.cruise)); v = p.cruise

func at(s: float) -> Vector3: var u := fposmod(s, length) / STEP; var i := int(u) % pts.size(); return pts[i].lerp(pts[(i + 1) % pts.size()], u - floorf(u))
func _dir(s: float) -> Vector3: return (at(s + 0.6) - at(s - 0.6)).normalized()
func _room(s: float) -> float: var u := fposmod(s, length) / STEP; var i := int(u) % pts.size(); return lerpf(room[i], room[(i + 1) % pts.size()], u - floorf(u))
func _gap(a: float, b: float) -> float: return fposmod(b - a + length * 0.5, length) - length * 0.5      # from a on to b, the short way
func mid() -> Vector3: return _mid
func _say(what: String) -> void: events.append([snappedf(t, 0.01), what])
func _to(s: int) -> void: state = s; state_t = 0.0

## The ring, a flat loop that lies across her view: [where its u-th metre is, which way it goes there].
func _loop() -> float: return 4.0 * float(p.ring_half) + TAU * float(p.ring_r)
func _on_ring(u: float) -> Array:
	var h := float(p.ring_half); var r := float(p.ring_r); u = fposmod(u, _loop()); var q := Vector2.ZERO; var d := Vector2.ZERO; var side := _ahead.cross(Vector3.UP)
	if u < 2.0 * h: q = Vector2(-h + u, r); d = Vector2(1, 0)                       # the far side, to her right
	elif u < 2.0 * h + PI * r: var a := (u - 2.0 * h) / r; q = Vector2(h + r * sin(a), r * cos(a)); d = Vector2(cos(a), -sin(a))
	elif u < 4.0 * h + PI * r: q = Vector2(h - (u - 2.0 * h - PI * r), -r); d = Vector2(-1, 0)          # the near side, to her left
	else: var a := (u - 4.0 * h - PI * r) / r; q = Vector2(-h - r * sin(a), -r * cos(a)); d = Vector2(-cos(a), sin(a))
	var up := float(p.ring_tilt)      # it leans toward her, the far side higher: she sees all of it, the far ones over the near ones
	return [_ring + side * q.x + (_ahead + Vector3.UP * up) * q.y, side * d.x + (_ahead + Vector3.UP * up) * d.y]
const GAPS := [0.0, 0.085, 0.235, 0.33, 0.50, 0.59, 0.74]      # as friends swim: in twos, one by itself, the last a little behind; shares of the loop
func _ring_s(i: int) -> float: return _ring_u - _loop() * (float(GAPS[i]) if i < GAPS.size() else float(i) / fish.size()) - 0.22 * sin(0.35 * t + 1.7 * i)
## One after another, the boldest first, they leave the ring, hang beside her face and look at her, and go back to their place in it.
var _guest: Fish = null; var _guest_t := 0.0; var _guest_at := Vector3.ZERO; var _seen := 0
func _guests(her: Vector3, dt: float) -> void:
	_guest_t += dt
	if state != RING: _guest = null; return
	if _guest != null:
		if _guest_t > float(p.look_s): _guest = null; _guest_t = 0.0
		return
	if _guest_t < 0.8 or state_t < 3.5 or state_t > float(p.ring_s) - float(p.look_s) or _seen >= 3: return
	var l := fish.filter(func(o): return o.by == null); l.sort_custom(func(a, b): return a.bold > b.bold); var f: Fish = l[_seen]; var side := _ahead.cross(Vector3.UP); var w := signf((f.pos - her).dot(side)); var q := Vector3.ZERO
	for k in [w, -w]:      # beside her face, on the side it is on: before her it would be hidden by her own head
		q = _ahead * 0.95 + side * k * 1.25 + Vector3.UP * 0.55
		if not free.is_valid() or free.call(f.pos, her + q, 0.35): _guest = f; break
	_seen += 1; _guest_t = 0.0; _guest_at = q
	if _guest != null: _say("looks at her")
## May they come to her? The place before her must be free water, and the way there.
func _ring_ok(her: Vector3, hs: float) -> bool:
	if _ring_ease > 0.0 or still < float(p.ring_still) or _shy > 0.0 or hs < 0.0 or absf(_gap(c, hs)) > 6.0: return false
	var look := Vector3(gaze.x, 0, gaze.z).normalized() if Vector2(gaze.x, gaze.z).length() > 0.1 else ((at(hs) - her) * Vector3(1, 0, 1)).normalized(); var found := false
	for turn in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9]:      # straight before her, or a little to one side where the water is free: still in her picture
		for up in [0.0, 0.5, -0.6]:
			if found: continue
			_ahead = look.rotated(Vector3.UP, turn); _ring = her + _ahead * float(p.ring_far) + Vector3.UP * (float(p.ring_rise) + up); var side := _ahead.cross(Vector3.UP); found = true
			if _room_at.call(_ring) < float(p.ring_r) + 0.35: found = false
			elif free.is_valid():
				for k in [-1.0, 0.0, 1.0]: if found and not free.call(_mid, _ring + side * k * float(p.ring_half), 0.35): found = false      # the way there and back
				for k in 8: if found and not free.call(_on_ring(_loop() * k / 8.0)[0], _on_ring(_loop() * (k + 1) / 8.0)[0], 0.55): found = false      # and the ring itself, wide enough for a whole fish with its fins
	if not found: _ring_ease = 2.0; return false
	_ring0 = _ring; _ring_off = _ring - her; _seen = 0; _guest = null; _guest_t = 0.0
	_order = fish.filter(func(o): return o.by == null); _order.sort_custom(func(a, b): return a.slot.z > b.slot.z)      # as they swam: the first stays the first, none crosses another's way
	var best := INF; for k in 24: var u := _loop() * k / 24.0; var d: float = (_on_ring(u)[0] as Vector3).distance_to(_mid) - 1.5 * (_on_ring(u)[1] as Vector3).dot((_ring - _mid).normalized()); if d < best: best = d; _ring_u = u
	return true

const BY := Vector3(0.20, -0.42, 0.12)      # DEFAULT, m: how far from the grown one's middle a young one keeps: aside, up, behind. Under its belly: at its flank it was lost against its bars (2 Jan)
func _place(f: Fish, her: Vector3) -> Vector3:
	if f == _guest: return her + _guest_at + Vector3.UP * 0.04 * sin(1.1 * t + f.ph)
	if f.by != null:      # by the flank of its own grown one, under its belly, a little to the side away from her
		var fw := Vector3(f.by.face.x, 0, f.by.face.z).normalized(); var out := fw.cross(Vector3.UP); if out.dot(f.by.pos - her) < 0.0: out = -out
		f.hand = move_toward(f.hand, 1.0 if out.dot(fw.cross(Vector3.UP)) > 0.0 else -1.0, 0.012); return f.by.pos + fw.cross(Vector3.UP) * BY.x * f.hand + Vector3.UP * (BY.y + 0.03 * sin(0.9 * t + f.ph) - 0.3 * (1.0 - absf(f.hand))) - fw * (BY.z + 0.05 * sin(0.6 * t + f.ph * 2.0))
	if _in.has(f): return _on_ring(_ring_s(_order.find(f)))[0] + Vector3.UP * (f.slot.y * 0.3 + 0.08 * sin(0.5 * t + f.ph))
	var s := c + f.slot.z * (1.0 + 0.5 * (_spread - 1.0)); var d := _dir(s); var side := d.cross(Vector3.UP).normalized(); var k := clampf((_room(s) - 0.3) / 1.2, 0.15, 1.0) * _spread
	var q := at(s) + (side * f.slot.x + side.cross(d) * f.slot.y) * k + Vector3(sin(t * 0.31 + f.ph), 0.6 * sin(t * 0.23 + f.ph * 2.0), cos(t * 0.27 + f.ph)) * 0.10 * k
	var h := q - her; var l := h.length()
	if l < float(p.apart) and l > 1e-3: q = her + h / l * float(p.apart)                       # her place among them
	return at(s) + (q - at(s)).limit_length(maxf(_room(s) - (0.55 if absf(v) > 1.6 else 0.45), 0.12))

func step(dt: float, her: Vector3, her_v: float) -> void:
	fish.map(func(f): f.quiet += dt); t += dt; state_t += dt; _mid = Vector3.ZERO; var near := INF
	for f in fish: _mid += f.pos / fish.size(); near = minf(near, f.pos.distance_to(her))
	var known := trust; _shy = maxf(0.0, _shy - dt); still = still + dt if her_v < 0.15 else 0.0
	var reach := Wariness.reach(her_v, trust, p) * (1.6 if _shy > 0.0 and state != SHY else 1.0); var scared := 0.0
	if state != SHY and near < reach and (her_v > (float(p.calm_v) * (1.6 if state == WITH else 1.0) if trust >= float(p.join_trust) and _shy <= 0.0 else 0.4) or _shy > 0.0):      # one they know may be among them, as long as she is slow
		scared = 1.0 if her_v > float(p.calm_v) else 0.2; _shy = p.shy_s; _way = 1.0 if _run(her, 1.0) >= _run(her, -1.0) else -1.0; _to(SHY); _say("off")
		if scared == 1.0: fish.map(func(f): f.quiet = 0.0)
	trust = Wariness.company(trust, near, her_v, scared, dt, p)
	if known < float(p.join_trust) and trust >= float(p.join_trust): _say("knows her")
	var goal: float = p.cruise; var pull := 0.6; var to_gate := _gap(c, gate - 3.6); _spread = lerpf(_spread, 1.5 if state == SHY else 1.0, 1.0 - exp(-1.5 * dt))
	var hs := _near_s(her) if near < 9.0 else -1.0; var d_way: float = at(hs).distance_to(her) if hs >= 0.0 else INF; var joins: bool = _shy <= 0.0 and trust >= float(p.join_trust) and her_v < 1.6 and d_way < 3.5 and near < float(p.join_m)
	_ring_ease = maxf(_ring_ease - dt, 0.0); _mixing = 8.0 if not _in.is_empty() else maxf(_mixing - dt, 0.0)
	if state in [GO, WAIT, WITH] and _in.is_empty() and near < float(p.ring_near) and _ring_ok(her, hs):
		_to(RING); _ring_ease = p.ring_again; _say("round before her")
		for f in _order: _in[f] = true
	match state:
		GO:
			if joins and still < float(p.stop_s): _to(WITH); _say("with her")
			elif not _waited and to_gate < 1.2 and to_gate > -0.5: _waited = true; _to(WAIT)
			elif to_gate > 0.0 and to_gate < 2.5 and not _waited: goal = lerpf(0.12, goal, to_gate / 2.5)
			if absf(_gap(c, gate + length * 0.5)) < 2.0: _waited = false
		WAIT:                                # before the gate, facing the way; for one that keeps them calm company they wait longer
			goal = 0.0; var here: bool = near < float(p.notice_m) and her_v < float(p.calm_v) and _shy <= 0.0
			if joins and her_v > 0.2: _to(WITH); _say("with her")
			elif state_t > (float(p.wait_her_s) if here and trust > 0.15 else float(p.wait_s)): _to(GO)
		WITH:                                # her pace, and most of them before her, where she sees them; one that has hung still for long is left, slowly
			_waited = true
			if near > 7.5 or _shy > 0.0 or her_v > 2.2 or d_way > 5.5: _to(GO); _say("goes on")
			elif still > float(p.stop_s): _to(GO); _say("goes on")
			else:
				var tight := 9.0; for k in 5: tight = minf(tight, _room(hs + k * 0.7))
				var lead := lerpf(2.8, 2.2, clampf((tight - 0.9) / 0.6, 0.0, 1.0))      # where the way is narrow they go through before her, not beside her
				goal = clampf((_gap(her_s, hs) / dt if her_s >= 0.0 and state_t > dt * 1.5 else 0.0) + (_gap(c, hs) + lead) * 0.6, 0.0, float(p.most) * 1.2); pull = 1.6
		RING:                                # before her, as long as she hangs still; then on, and the gate is next
			goal = 0.0
			var back := her + _ring_off - _ring; if (_ring - _ring0).length() < 0.7 or back.dot(_ring0 - _ring) > 0.0: _ring += back * (1.0 - exp(-0.3 * dt))      # she drifts a little as she hangs: the ring goes with her, as far as the water was felt out
			if state_t > float(p.ring_s) or her_v > 0.45 or near > 8.0: c = hs if hs >= 0.0 else c; _waited = false; _to(GO); _say("leads on")
		SHY:
			var w := signf(_dir(c).dot(at(c) - her)); if w * _way < 0.0 and near < 8.0 and (absf(v) < 0.6 or _run(her, w) > _run(her, _way) + 4.0): _way = w          # she cuts across the round: turn
			goal = _way * float(p.flee) * clampf((11.0 - near) / 3.5, 0.0, 1.0); pull = 2.6
			if state_t > 8.0 and near > 7.5 or state_t > 40.0: _to(GO); _waited = false; _say("together again")
	if not _in.is_empty():                   # they leave it one by one, each where the loop leads its way anyhow
		_ring_u += float(p.ring_v) * (minf(state_t / 2.0, 1.0) if state == RING else 1.0) * dt
		if state == SHY: _in.clear()
		elif state != RING:
			for f in fish: if _in.has(f) and t > _left + 0.7 and (_on_ring(_ring_s(_order.find(f)))[1] as Vector3).dot(_dir(c)) > 0.55: _in.erase(f); _left = t; break
			goal = minf(goal, 0.22)
	_guests(her, dt)
	for f in fish: f.state = state if state != RING else GO
	her_s = hs; v = lerpf(v, goal, 1.0 - exp(-pull * dt)); var was := c; c = fposmod(c + v * dt, length)
	if v > 0.0 and _gap(was, gate) > 0.0 and _gap(c, gate) <= 0.0 and absf(_gap(c, gate)) < 1.0: rounds += 1; _say("through the gate")
	for f in fish: _swim(f, her, dt)

func _run(her: Vector3, way: float) -> float: return at(c + way * 7.0).distance_to(her)          # how far from her that way leads

func _near_s(q: Vector3) -> float:            # her place along the round, near the group
	var best := -1.0; var bd := INF; var i0 := int(c / STEP)
	for j in range(-44, 45, 2): var d := pts[posmod(i0 + j, pts.size())].distance_squared_to(q); if d < bd: bd = d; best = float(i0 + j)
	var i := int(best); var a := pts[posmod(i - 1, pts.size())]; var b := pts[posmod(i + 1, pts.size())]; var u := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0); return fposmod((i - 1 + 2.0 * u) * STEP, length)

func _swim(f: Fish, her: Vector3, dt: float) -> void:
	var q := _place(f, her); var along: Vector3 = Vector3.ZERO if f == _guest else f.by.vel if f.by != null else _on_ring(_ring_s(_order.find(f)))[1] * float(p.ring_v) if _in.has(f) else _dir(c + f.slot.z) * v; var want := along + (q - f.pos) * (2.6 if state == SHY else 1.6 if f.by != null else 0.9); var most := (float(p.flee) * 1.15 if state == SHY else float(p.most) * 1.25) * f.k; want = want.limit_length(most)
	for o in fish:
		if o == f or o.by == f: continue      # (its own young one may be as near as it likes)
		var d: Vector3 = f.pos - o.pos; var l := d.length()
		if o == f.by:
			if l < 0.24 and l > 1e-4: want += d / l * (0.24 - l) * 3.0
			continue
		if l < 0.7 and l > 1e-4: want += d / l * ((0.7 - l) * 2.6 if _mixing > 0.0 else maxf(0.6 - l, 0.0) * 1.6)
	var eye := her - gaze * 2.8 + Vector3.UP * 0.6 if gaze != Vector3.ZERO else her      # whoever looks at her from behind: nobody swims through that view either
	var dh := f.pos - Geometry3D.get_closest_point_to_segment(f.pos, her, eye); var lh := dh.length()      # they make room for her too, by her side as with each other
	if state != SHY and lh < 1.2 and lh > 1e-4:
		want += dh / lh * (1.2 - lh) * 2.2 + _dir(c + f.slot.z) * (1.2 - lh) * 0.8
	if state != SHY and not _in.has(f) and not _in.has(f.by) and _mixing <= 0.0:      # nothing carries one out of the free water round their way, no push and no short cut in a bend: near its edge only ahead, back or in
		var ss := c + f.slot.z; var sf := ss + (f.pos - at(ss)).dot(_dir(ss)); var out := f.pos - at(sf); var lo := out.length(); var rm := minf(_room(sf), _room(sf + signf(v) * 0.5))
		if lo > 1e-3: want -= out / lo * (maxf(want.dot(out / lo), 0.0) * clampf((lo + 0.4 - rm) / 0.2, 0.0, 1.0) + maxf(lo + 0.25 - rm, 0.0) * 3.0)
	var a := (want - f.vel) * (4.0 if state == SHY else 2.4); f.vel += a.limit_length(18.0 if state == SHY else 3.0) * dt; f.pos += f.vel * dt
	var look := f.vel if f.vel.length() > 0.18 else f.vel + (along if _in.has(f) else f.by.face if f.by != null else _dir(c + f.slot.z)) * 0.2
	if f == _guest and f.pos.distance_to(q) < 0.45: look = (her + Vector3.UP * 0.5 - f.pos).normalized().rotated(Vector3.UP, 0.45 * sin(0.9 * _guest_t))      # one eye, then the other
	look.y *= 0.5; f.face = f.face.slerp(look.normalized(), 1.0 - exp(-3.5 * dt)).normalized() if f.face.dot(look.normalized()) > -0.98 else (f.face + f.face.cross(Vector3.UP) * 0.1).normalized()

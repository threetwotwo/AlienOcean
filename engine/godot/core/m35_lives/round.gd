## M35 Lives, the round 0.2.0 (ecosystem thread, 28 Dec 2026): a small group that goes the same round all day as one: the batfish of the Sisters. Each keeps its own place in the group (its temperament says where: the bold and
## curious on her side and in front), squeezes in where the way is narrow and opens again behind. They know her, or not:
##   a rush           they are off down the way, whichever way leads from her, and shy of her for a while
##   calm company     they wait before the gate for her (the stage manager's rule: longer, never anything new), nearer each round
##   she swims along  they go at her pace, leave her a place among them, and wait when she stops
## Real and ours: sandboxes/grey_giants/PASS.md. Engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum {GO, WAIT, WITH, SHY}
enum State {GO, WAIT, WITH, SHY, FLEE = 3}      # (by name, for who draws them)
const DOING := ["going round together", "waiting at the gate", "swimming with you", "keeping away"]
const DEF := {"fid_m": 3.2, "still_k": 0.3, "rush_k": 3.4, "trust_s": 45.0, "trust_k": 0.35, "notice_m": 11.0, "trust_loss": 0.4, "n": 7, "cruise": 0.55, "most": 1.25, "flee": 5.4, "shy_s": 30.0, "wait_s": 9.0, "wait_her_s": 26.0, "join_m": 5.0, "join_trust": 0.45, "stop_s": 14.0, "apart": 0.95}
const STEP := 0.25

class Fish:
	extends RefCounted
	var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.FORWARD; var slot := Vector3.ZERO; var bold := 0.5; var curious := 0.5; var k := 1.0; var ph := 0.0; var state := 0; var quiet := 99.0      # quiet: s since it was frightened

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
	for q in pts: room.append(room_at.call(q))
	var soft := room.duplicate()
	for i in pts.size():                     # it narrows before the narrow place, not in it
		var least := 9.0
		for j in range(-5, 6): least = minf(least, room[posmod(i + j, pts.size())] + absf(j) * 0.05)
		soft[i] = least
	room = soft; var r := RandomNumberGenerator.new(); r.seed = seed_; var g := Nature.group(seed_, int(p.n)); c = fposmod(gate - 14.0 - r.randf() * 6.0, length)
	for i in int(p.n):
		var f := Fish.new(); f.bold = g.bold[i]; f.curious = g.curious[i]; f.k = Nature.pace_k(g.lively[i]); f.ph = r.randf() * TAU; var a := TAU * i / float(p.n) + r.randf_range(-0.25, 0.25); var far := 0.0 if i == 0 else 1.0
		f.slot = Vector3(far * cos(a) * 1.05, far * sin(a) * 0.62 + r.randf_range(-0.12, 0.12), (i / (float(p.n) - 1.0) - 0.5) * 2.6 + 0.5 * (f.bold - 0.5)); fish.append(f); f.pos = _place(f, Vector3(0, 1e6, 0)); f.face = _dir(c)
	fish.map(func(f): f.vel = f.face * float(p.cruise)); v = p.cruise

func at(s: float) -> Vector3: var u := fposmod(s, length) / STEP; var i := int(u) % pts.size(); return pts[i].lerp(pts[(i + 1) % pts.size()], u - floorf(u))
func _dir(s: float) -> Vector3: return (at(s + 0.6) - at(s - 0.6)).normalized()
func _room(s: float) -> float: var u := fposmod(s, length) / STEP; var i := int(u) % pts.size(); return lerpf(room[i], room[(i + 1) % pts.size()], u - floorf(u))
func _gap(a: float, b: float) -> float: return fposmod(b - a + length * 0.5, length) - length * 0.5      # from a on to b, the short way
func mid() -> Vector3: return _mid
func _say(what: String) -> void: events.append([snappedf(t, 0.01), what])
func _to(s: int) -> void: state = s; state_t = 0.0

func _place(f: Fish, her: Vector3) -> Vector3:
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
		WITH:                                # her pace, and she in the middle; one that has hung still for long is left, slowly
			_waited = true
			if near > 7.5 or _shy > 0.0 or her_v > 2.2 or d_way > 5.5: _to(GO); _say("goes on")
			elif still > float(p.stop_s): _to(GO); _say("goes on")
			else: goal = clampf((_gap(her_s, hs) / dt if her_s >= 0.0 and state_t > dt * 1.5 else 0.0) + (_gap(c, hs) + 0.4) * 0.6, 0.0, p.most); pull = 1.6
		SHY:
			var w := signf(_dir(c).dot(at(c) - her)); if w * _way < 0.0 and near < 8.0 and (absf(v) < 0.6 or _run(her, w) > _run(her, _way) + 4.0): _way = w          # she cuts across the round: turn
			goal = _way * float(p.flee) * clampf((11.0 - near) / 3.5, 0.0, 1.0); pull = 2.6
			if state_t > 8.0 and near > 7.5 or state_t > 40.0: _to(GO); _waited = false; _say("together again")
	for f in fish: f.state = state
	her_s = hs; v = lerpf(v, goal, 1.0 - exp(-pull * dt)); var was := c; c = fposmod(c + v * dt, length)
	if v > 0.0 and _gap(was, gate) > 0.0 and _gap(c, gate) <= 0.0 and absf(_gap(c, gate)) < 1.0: rounds += 1; _say("through the gate")
	for f in fish: _swim(f, her, dt)

func _run(her: Vector3, way: float) -> float: return at(c + way * 7.0).distance_to(her)          # how far from her that way leads

func _near_s(q: Vector3) -> float:            # her place along the round, near the group
	var best := -1.0; var bd := INF; var i0 := int(c / STEP)
	for j in range(-44, 45, 2): var d := pts[posmod(i0 + j, pts.size())].distance_squared_to(q); if d < bd: bd = d; best = float(i0 + j)
	var i := int(best); var a := pts[posmod(i - 1, pts.size())]; var b := pts[posmod(i + 1, pts.size())]; var u := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0); return fposmod((i - 1 + 2.0 * u) * STEP, length)

func _swim(f: Fish, her: Vector3, dt: float) -> void:
	var q := _place(f, her); var want := _dir(c + f.slot.z) * v + (q - f.pos) * (2.6 if state == SHY else 0.9); var most := (float(p.flee) * 1.15 if state == SHY else float(p.most) * 1.25) * f.k; want = want.limit_length(most)
	for o in fish:
		if o == f: continue
		var d: Vector3 = f.pos - o.pos; var l := d.length()
		if l < 0.6 and l > 1e-4: want += d / l * (0.6 - l) * 1.6
	var a := (want - f.vel) * (4.0 if state == SHY else 2.4); f.vel += a.limit_length(18.0 if state == SHY else 3.0) * dt; f.pos += f.vel * dt
	var look := f.vel if f.vel.length() > 0.18 else f.vel + _dir(c + f.slot.z) * 0.2; look.y *= 0.5; f.face = f.face.slerp(look.normalized(), 1.0 - exp(-3.5 * dt)).normalized() if f.face.dot(look.normalized()) > -0.98 else (f.face + f.face.cross(Vector3.UP) * 0.1).normalized()

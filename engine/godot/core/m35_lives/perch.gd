## M35 Lives, the lookout 0.1.0 (ecosystem thread, 27 Dec 2026): a fish that sits (hawkfish). It has a few seats on a branch, props itself on its fins and holds still; it knows
##   the seats     each a knob: where it touches, which way is up from it, which way it looks from there; some lie behind the branch (`hide`), where nobody sees it
##   the water     now and then something small drifts by: it darts out and is back on its seat
##   her           calm and near, it turns to look at her; when she hangs still it takes the seat nearest to her; too near, it takes a farther one; a rush sends it behind the branch
## It has no swimming body: off its seat it is on a way from seat to seat, which it leaves fast and ends slowly, so that it always lands where it sits.
## Real and ours: sandboxes/grey_tree_homes/PASS.md. `feels` as in family.gd. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum State {SIT, TURN, HOP, DART, WATCH, FLEE}
const DOING := ["sitting on its lookout", "shifting round on its seat", "hopping to another seat", "darting at something in the water", "looking at you", "gone behind the branch"]
const DEF := {"fid_m": 1.5, "calm_v": 1.2, "still_k": 0.4, "rush_k": 2.8, "trust_k": 0.6, "trust_s": 25.0, "notice_m": 4.5, "trust_loss": 0.5, "sees_m": 6.0, "len": 0.18, "belly": 0.17, "stay_s": [6.0, 28.0], "pace": 0.42, "near_m": 0.7, "dart_m": [0.35, 0.8]}
const TURN_S := 0.42                      # s: how long it takes to shift round by a quarter turn
const NOSE_UP := 0.14                     # rad
const WIDE := 0.5                         # rad: more than so far off its nose, and it shifts round before it leaves

class One:
	extends RefCounted
	var i := 0; var len := 0.18; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var up := Vector3.UP; var still := 1.0; var quiet := 99.0
	var spot := 0; var yaw := 0.0; var stay := 10.0; var far := 1e6; var sees := false; var bold := 0.5; var lively := 0.5; var curious := 0.5; var moved := 0.0
	# the way it is on: from seat (or water) to seat (or water)
	var a := Vector3.ZERO; var a1 := Vector3.ZERO; var b1 := Vector3.ZERO; var b := Vector3.ZERO; var secs := 0.4; var y0 := 0.0; var y1 := 0.0; var y2 := 0.0; var u0 := Vector3.UP; var u1 := Vector3.UP; var then: Dictionary = {}

var p := {}; var fish: Array = []; var seats: Array = []       # seats: [{p: the point it touches, up, out: where it looks, hide}]
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true      # does it see from here to there
var way := func(_a: Vector3, _b: Vector3) -> bool: return true        # does its body fit through from here to there
var night := 0.0
var _rng := RandomNumberGenerator.new(); var _n := 0; var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _still := 0.0; var _reach := 0.0

func setup(places: Array, n: int, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; seats = places.map(func(q): return q.merged({"foot": q.up, "up": (q.up as Vector3).lerp(Vector3.UP, 0.7).normalized()}, true)); var g := Nature.group(seed_, n, p.get("named", {})); var front := range(seats.size()).filter(func(k): return not seats[k].get("hide", false))
	for i in n:
		var f := One.new(); f.i = i; f.bold = g.bold[i]; f.lively = g.lively[i]; f.curious = g.curious[i]; f.len = float(p.len) * _rng.randf_range(0.92, 1.06); f.spot = front[i % front.size()]; f.stay = _stay(f) * _rng.randf()
		f.yaw = _out(f.spot) + _rng.randf_range(-0.4, 0.4); f.pos = _at(f, f.spot); f.up = seats[f.spot].up; f.face = _along(f.yaw, f.up); fish.append(f)

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
func _to(f: One, s: int) -> void: f.state = s; f.t = 0.0; _say(f.i, State.find_key(s).to_lower())
func _stay(f: One) -> float: return lerpf(p.stay_s[0], p.stay_s[1], pow(_rng.randf(), 1.6)) * Nature.rest_k(f.lively)
func _at(f: One, k: int) -> Vector3: return seats[k].p + (seats[k].foot as Vector3) * float(p.belly) * f.len
func _out(k: int) -> float: var o: Vector3 = seats[k].out; return atan2(-o.z, o.x)
static func _along(yaw: float, up: Vector3) -> Vector3: var d := Vector3(cos(yaw), 0, -sin(yaw)); return ((d - up * d.dot(up)).normalized() + up * NOSE_UP).normalized()      # propped on its front fins, its nose up a little; on a slanting seat it holds itself more level than that is (27 Dec: on one that leans it hung head down)
static func _yaw_of(d: Vector3) -> float: return atan2(-d.z, d.x)
func reach_of(f: One) -> float: return _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious)
func _taken(f: One, k: int) -> bool: return fish.any(func(g): return g != f and g.spot == k)

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _her = her; _her_v = her_v; _reach = Wariness.reach(her_v, trust, p); _still = _still + dt if her_v < 0.3 else 0.0; var nearest := INF; var scared := 0
	for f: One in fish:
		f.t += dt; f.quiet += dt; f.moved += dt; f.far = f.pos.distance_to(her)
		if (_n + f.i * 3) % 8 == 0: f.sees = f.far < float(p.sees_m) and clear.call(f.pos + f.up * 0.05, her)
		if f.sees or f.far < 0.6: nearest = minf(nearest, f.far)
		var was := f.pos; scared += int(_mind(f, dt)); _move(f); f.vel = (f.pos - was) / dt
	trust = Wariness.company(trust, nearest, her_v, 0.0, dt, p) if nearest < float(p.notice_m) else maxf(trust - dt / 400.0, 0.0)
	if scared > 0: trust = maxf(trust - float(p.trust_loss) * scared, 0.0)

func _mind(f: One, dt: float) -> bool:
	var knows := f.sees or f.far < 0.6; var r := reach_of(f) if knows else 0.0; var seated := f.state in [State.SIT, State.WATCH]
	if knows and f.far < r and _her_v > float(p.calm_v) and f.state != State.FLEE and not (f.state == State.HOP and seats[f.spot].get("hide", false)):
		f.quiet = 0.0; feels.append([f.i, "fright", 1.0, _her]); f.spot = _behind(f); _fly(f, _at(f, f.spot), seats[f.spot].up, _out(f.spot), 1.6, 0.0, true); _to(f, State.FLEE); return true
	if not seated:
		if f.t < f.secs: return false
		if f.state == State.DART and not f.then.is_empty():       # it has it: home
			var h := f.then; f.then = {}; f.t -= f.secs; feels.append([f.i, "food", 0.7, f.pos + f.face * f.len * 0.5]); _fly(f, _at(f, f.spot), seats[f.spot].up, h.yaw, 0.6, f.t); f.secs = maxf(f.secs, 0.8); return false
		f.pos = f.b; f.up = f.u1; f.yaw = f.y2; f.face = _along(f.yaw, f.up); var next := f.then; f.then = {}
		if not next.is_empty(): _leave(f, next); return false
		if f.state == State.FLEE and (f.quiet < 9.0 + 9.0 * (1.0 - f.bold) or knows and _her_v > float(p.calm_v)): f.secs = f.t; return false      # it stays where nobody sees it
		if f.state == State.FLEE: f.stay = 0.5; f.moved = 0.0
		_to(f, State.SIT); return false
	f.stay -= dt
	if knows and f.far < float(p.notice_m) * (0.8 + 0.4 * f.curious):
		if f.state == State.SIT: _to(f, State.WATCH); feels.append([f.i, "her", 0.6 + 0.3 * f.curious, _her]); f.moved = maxf(f.moved, 2.0)
		if f.moved > 1.2 and f.far < r: _seat(f, true); return false                                        # too near: a farther seat
		if f.moved > 4.0 and _still > 6.0 and trust > 0.25: if _seat(f, false): return false                  # she is quiet: a nearer one
		var off := wrapf(_yaw_of(_her - f.pos) - f.yaw, -PI, PI)
		if f.moved > 1.5 and absf(off) > 1.15: _turn(f, f.yaw + off - signf(off) * 0.6, {}); return false      # half turned to her: one eye takes her whole
		if fmod(f.t, 6.0) < dt: feels.append([f.i, "her", 0.4 + 0.4 * trust, _her])
		if f.stay > 0.0: return false
	elif f.state == State.WATCH and f.t > 2.0: _to(f, State.SIT)
	if f.stay > 0.0: return false
	f.stay = _stay(f); var q := _rng.randf()
	if seats[f.spot].get("hide", false): f.stay = 3.0; _seat(f, false, true); return false      # it does not stay behind the branch
	if q < 0.38 and _dart(f): return false
	if q < 0.72 and _seat(f, false, true): return false
	_turn(f, _out(f.spot) + _rng.randf_range(-1.1, 1.1), {}); return false

## The seat it goes to when she is a fright: where she does not see it, the nearest such.
func _behind(f: One) -> int:
	var best := f.spot; var v := -INF
	for k in seats.size():
		if _taken(f, k): continue
		var s := (3.0 if seats[k].get("hide", false) else 0.0) - f.pos.distance_to(seats[k].p) + 0.3 * _her.distance_to(seats[k].p)
		if s > v: v = s; best = k
	return best

## Another seat. away: farther from her than this one; any: whichever it likes; else the nearest to her that is not too near.
func _seat(f: One, away: bool, any := false) -> bool:
	var best := -1; var v := -INF; var d0: float = _her.distance_to(seats[f.spot].p)
	for k in seats.size():
		if k == f.spot or _taken(f, k) or seats[k].get("hide", false): continue
		var d: float = _her.distance_to(seats[k].p); var s := _rng.randf() if any else d if away else -d
		if away and d < d0 + 0.15 or not away and not any and (d > d0 - 0.12 or d < float(p.near_m) + 0.1) or any and d < reach_of(f): continue
		if s > v and _free(_at(f, f.spot), seats[f.spot].up, _at(f, k), seats[k].up): v = s; best = k
	if best < 0: f.moved = 0.0 if away else f.moved - 3.0; return false
	f.spot = best; f.moved = 0.0; _start(f, {"to": _at(f, best), "up": seats[best].up, "yaw": _out(best) + _rng.randf_range(-0.4, 0.4), "state": State.HOP}); return true

func _dart(f: One) -> bool:
	for tries in 4:
		var d := Vector3(cos(f.yaw), 0, -sin(f.yaw)).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)); var to := f.pos + (d + Vector3.UP * _rng.randf_range(0.15, 0.7)).normalized() * _rng.randf_range(p.dart_m[0], p.dart_m[1])
		if to.distance_to(_her) < 0.8 or not _free(f.pos, f.up, to, Vector3.ZERO): continue
		_start(f, {"to": to, "up": Vector3.UP, "yaw": _yaw_of(to - f.pos), "state": State.DART, "home": f.yaw}); return true
	return false

func _start(f: One, q: Dictionary) -> void:
	var d := _yaw_of(q.to - f.pos); var off := wrapf(d - f.yaw, -PI, PI)
	if absf(off) > WIDE: _turn(f, d - signf(off) * 0.2, q)
	else: _leave(f, q)

func _leave(f: One, q: Dictionary) -> void:
	_fly(f, q.to, q.up if q.state != State.DART else Vector3.ZERO, q.yaw, float(p.pace) * (1.5 if q.state == State.DART else 1.0)); _to(f, q.state)
	if q.state == State.DART: f.then = {"yaw": q.home}

## It lifts itself a little, comes round, and sets itself down.
func _turn(f: One, yaw: float, next: Dictionary) -> void:
	var off := wrapf(yaw - f.yaw, -PI, PI); f.a = f.pos; f.b = f.pos; var k: Vector3 = f.up * (0.10 * f.len * smoothstep(0.1, 0.6, absf(off))) * 4.0 / 3.0; f.a1 = f.a + k; f.b1 = f.b + k
	f.y0 = f.yaw; f.y1 = f.yaw; f.y2 = f.yaw + off; f.u0 = f.up; f.u1 = f.up; f.secs = maxf(TURN_S * (0.5 + absf(off) / (PI * 0.5)), 0.3); f.then = next; f.moved = 0.0; _to(f, State.TURN)

func _bow(a: Vector3, ua: Vector3, b: Vector3, ub: Vector3) -> Array: var d := a.distance_to(b); return [a + ua * minf(0.3 * d, 0.09) + (b - a) * 0.3, b + ub * minf(0.45 * d, 0.14) - (b - a) * 0.12]      # up off its seat, and down onto the other from above
func _free(a: Vector3, ua: Vector3, b: Vector3, ub: Vector3) -> bool:
	var q := _bow(a, ua, b, ub); var was := a.bezier_interpolate(q[0], q[1], b, 0.2)
	for k in range(1, 6):
		var at := a.bezier_interpolate(q[0], q[1], b, 0.2 + 0.12 * k)
		if not way.call(was, at): return false
		was = at
	return true

## yaw: which way it would look there. A hop turns no farther than it can on the way (`WIDE` twice); the rest it shifts round for when it sits.
func _fly(f: One, to: Vector3, up: Vector3, yaw: float, pace: float, late := 0.0, whole := false) -> void:
	var q := _bow(f.pos, f.up if f.still > 0.5 else Vector3.ZERO, to, up); f.a = f.pos; f.a1 = q[0]; f.b1 = q[1]; f.b = to; f.u0 = f.up; f.u1 = up if up != Vector3.ZERO else Vector3.UP
	f.y0 = _yaw_of(f.face); f.y1 = f.y0 + wrapf(_yaw_of(to - f.pos) - f.y0, -PI, PI); var on := wrapf(yaw - f.y1, -PI, PI); f.y2 = f.y1 + (on if whole else clampf(on, -1.6 * WIDE, 1.6 * WIDE))
	f.secs = maxf(f.pos.distance_to(to) / pace, 0.22 if pace > 1.5 else 0.55); f.t = late; f.then = {}

## Fast off, slow down: the share of its way behind it at the share x of its time.
static func gone(x: float) -> float: var r := 1.0 - clampf(x, 0.0, 1.0); return 1.0 - pow(r, 6.0) * (7.0 - 6.0 * r)      # (fastest at a sixth of its time, then it glides and brakes)

func _move(f: One) -> void:
	if f.state in [State.SIT, State.WATCH]: f.still = 1.0; return
	var x := clampf(f.t / f.secs, 0.0, 1.0); var turn := f.state == State.TURN; var w := x * x * (3.0 - 2.0 * x) if turn else gone(x)
	f.pos = f.a.bezier_interpolate(f.a1, f.b1, f.b, w); f.still = maxf(1.0 - x * 8.0, smoothstep(0.86, 1.0, x)) if f.state != State.DART or f.then.is_empty() else maxf(1.0 - x * 8.0, 0.0)
	f.up = f.u0.lerp(f.u1, w).normalized()
	if turn: f.face = _along(lerpf(f.y0, f.y2, w), f.up); return
	var nose := clampf(0.14 + 0.7 * (f.b.y - f.a.y) / maxf(f.a.distance_to(f.b), 0.05), -0.2, 0.45) * pow(sin(PI * clampf(x / 0.85, 0.0, 1.0)), 2.0)      # it lifts its nose as it goes, and is level when it lands
	f.face = _along(f.y0 + (f.y1 - f.y0) * smoothstep(0.0, 0.45, x) + (f.y2 - f.y1) * smoothstep(0.45, 1.0, x), f.up); f.face = f.face.rotated(f.face.cross(f.up).normalized(), nose)

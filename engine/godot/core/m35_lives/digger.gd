## M35 Lives, the digger 0.4.0 (ecosystem thread, 1 Jan 2027): one fish that lives off a patch of sand and rubble which it holds alone (Picasso triggerfish). It wants to eat, and it wants its hole near. It knows:
##   its ground    a round of places it looks over; where it has dug it finds nothing for a while, so it goes on to the next
##   the sand      it stands on its head over a place, blows it bare with a few jets of water, looks with one eye and then the other, and picks up what lies there
##   its round     between two diggings it goes a round of its ground, a hand's breadth higher than it feeds; when she comes, that round lies across her way: side on, there and back, one eye on her (0.2.0: on its head on the sand it was a speck to her)
##   a good place  now and then, someone in sight or not, it digs for longer: five or six jets one after the other, and the sand stands over the place in a pale cloud (0.3.0: that cloud is what she sees first of it)
##   a stranger    hangs she still, it comes up to her, beside her head in her picture, and looks her over, one eye and then the other; then it digs long right beside her (0.4.0: from 3 m off it was a speck on a wide floor)
##   its hole      the one crack it fits into; the nearer it is, the bolder the fish
##   her           it works with its side to her, one eye on her; near, it stops and looks; calm, it works on and keeps its distance; hangs she still a while it comes back to where it was; a rush sends it into its hole, and after a while its face shows
## Real and ours: sandboxes/grey_dwell/PASS.md. `feels`: [i, "bite" | "blow" | "her" | "fright", strength, where]. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {ROAM, BLOW, PEER, PICK, WATCH, FLEE, HOLE, PEEP, ROUND, LOOK}
const DOING := ["looking over its ground", "blowing the sand away", "looking at what lies there", "picking something out of the sand", "keeping an eye on you", "off to its hole", "in its hole", "looking out of its hole", "going round its ground", "looking you over"]
const DEF := {"fid_m": 1.9, "calm_v": 1.5, "still_k": 0.4, "rush_k": 2.4, "trust_k": 0.5, "trust_s": 35.0, "notice_m": 3.6, "trust_loss": 0.5, "sees_m": 18.0, "len": 0.30, "round_m": 10.0, "show_m": 18.0, "show_s": 45.0, "digs": [5, 6], "keep_m": 1.6, "side_m": 2.4, "give_m": 3.0, "round_v": 0.55, "round_a": 1.0, "round_b": 0.2, "round_y": 1.9, "cruise": 0.42, "work_v": 0.18, "blows": [2, 4], "picks": [1, 4], "again_s": 150.0, "over": 0.35, "tip": -0.95, "hole_s": 9.0, "look_m": 5.0, "look_after": 2.5, "look_s": [6.0, 9.0], "look_again": 50.0, "look_ahead": 0.75, "look_side": 0.62}
const MOUTH := 0.46

class One:
	extends RefCounted
	var i := 0; var len := 0.17; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new(); var glide = Turns.new()
	var spot := 0; var left := 0; var beat := 0.0; var bit := false; var ph := 0.0; var dir := Vector3.RIGHT; var sees := false; var far := 1e6; var last := 0.0
	var bold := 0.5; var lively := 0.5; var curious := 0.5

var p := {}; var fish: Array = []; var spots: Array = []; var hole := {}      # spots: [{p, at: when it last dug there}], hole: {p: where it lies, out: which way it looks out, door: before it}
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []; var dug := 0; var eaten := 0
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
var way := func(_a: Vector3, _b: Vector3) -> bool: return true        # does its body fit through from here to there
var night := 0.0; var floor_y := func(_x: float, _z: float) -> float: return -1e6
var solids: Array = []
var _rng := RandomNumberGenerator.new(); var gaze := Vector3.ZERO; var _look_ease := 0.0; var _look_side := 1.0; var _there := false; var _look_dir := Vector3.ZERO; var _close := false; var _n := 0; var _asked := 0.0; var _stay := Vector3.ZERO; var _broad := Vector3.RIGHT; var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _her_dir := Vector3.ZERO; var _still := 0.0; var _shy := 0.0; var _ease := 0.0; var _round_c := Vector3.ZERO; var _round_x := Vector3.RIGHT; var _round_u := 0.0; var _round_up := 0.0; var _round_ease := 0.0; var _show := 0.0; var _long := false; var _round_k := 1.0; var _mid := Vector3.ZERO

func setup(places: Array, hole_: Dictionary, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; hole = hole_; var g := Nature.group(seed_, 1, p.get("named", {}))
	for q in places: spots.append({"p": q, "at": -float(p.again_s) * _rng.randf_range(0.6, 2.0)})
	for q in places: _mid += q / places.size()
	var f := One.new(); f.bold = g.bold[0]; f.lively = g.lively[0]; f.curious = g.curious[0]; f.len = float(p.len); f.ph = _rng.randf() * TAU; f.spot = _rng.randi() % spots.size(); fish = [f]
	f.body.half = 0.07; f.body.gap = 0.16; f.body.turn = 2.6; f.body.arrive = 3.0; f.body.trail_len = 0.1; f.body.place(spots[f.spot].p + Vector3.UP * 0.45, Vector3.RIGHT); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face); _next(f)

func _say(what: String) -> void: events.append([snappedf(t, 0.01), 0, what])
func _to(f: One, s: int) -> void: f.state = s; f.t = 0.0; _say(State.find_key(s).to_lower())
func _feel(why: String, k: float, at := Vector3.ZERO) -> void: feels.append([0, why, k, at])
## How near she may come: less than half as near when its hole is far off as when it is beside it.
func reach() -> float: var f: One = fish[0]; return Wariness.reach(_her_v, trust, p) * Nature.reach_k(f.bold) * clampf(0.75 + 0.12 * f.pos.distance_to(hole.door), 0.75, 1.5)

func _next(f: One) -> void:
	_look_dir = Vector3.ZERO
	_long = false; var best := f.spot; var good := []; var r := reach()
	for k in spots.size():
		if k == f.spot: continue
		var q: Vector3 = spots[k].p; var d := f.pos.distance_to(q); var v := minf((t - float(spots[k].at)) / float(p.again_s), 1.5) - 0.22 * absf(d - 1.6) + 0.7 * _rng.randf()
		if f.sees and q.distance_to(_her) < r * 1.25: v -= 3.0
		good.append([v, k])
	good.sort_custom(func(u, w): return u[0] > w[0]); best = good[0][1]
	for g in good.slice(0, 4):
		if way.call(f.pos, spots[g[1]].p + Vector3.UP * float(p.over)): best = g[1]; break
	f.spot = best; f.dir = _flat(spots[best].p - f.pos); _to(f, State.ROAM)
## How it stands over its work: as it came, but once it has seen her with its side to her, so that one eye stays on her.
func _aside(f: One) -> Vector3:
	if not f.sees: return f.dir
	var o := _flat(_her - spots[f.spot].p); var a := Vector3(-o.z, 0, o.x); var way_ := f.dir
	if f.far < 4.0 and _still > 1.0: var side: float = (spots[f.spot].p - _her).dot(_right()); way_ = _right() * (1.0 if side >= 0.0 else -1.0)      # beside her it blows outward: toward the middle of her view the cloud stood behind her own head (film of 1 Jan)
	return a if a.dot(way_) >= 0.0 else -a
## How far it lies over (rad, its back to its left when over 0), once a fish: while it digs beside her it leans its back away from her, and she sees its flank and its eye, not the edge of its back (fresh eyes on the film of 1 Jan: "a grey scrap, edge-on").
func leans(_i: int) -> float:
	var f: One = fish[0]
	if not f.sees or f.far > 5.0 or not f.state in [State.BLOW, State.PICK]: return 0.0
	var left := Vector3.UP.cross(f.face); return -LEAN * clampf(left.dot((_her - f.pos).normalized()) * 2.0, -1.0, 1.0)
const LEAN := 0.6
static func _flat(o: Vector3) -> Vector3: o.y = 0.0; return o.normalized() if o.length() > 0.02 else Vector3.RIGHT

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; _asked = maxf(_asked - dt, 0.0); feels.clear(); var gone := her - _her; gone.y = 0.0; _her_dir = (_her_dir + gone * 3.0).limit_length(1.0) if gone.length() < 0.5 else Vector3.ZERO; _her = her; _her_v = her_v; _still = _still + dt if her_v < 0.3 else 0.0; var f: One = fish[0]; _shy = maxf(_shy - dt, 0.0); f.t += dt; f.quiet += dt; f.far = f.pos.distance_to(her)
	if _n % 8 == 0: f.sees = f.far < float(p.sees_m) and clear.call(f.pos, her)
	trust = Wariness.company(trust, f.far, her_v, 0.0, dt, p) if f.sees and f.far < float(p.notice_m) else maxf(trust - dt / 400.0, 0.0)
	var n := 1 if f.far < 9.0 else 4
	if _n % n == 0: var owed := t - f.last; f.last = t; _mind(f, owed); _swim(f, owed, n * dt)
	f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face

func _mind(f: One, dt: float) -> void:
	var knows := f.sees or f.far < 0.8; var r := reach() if knows else 0.0; var hid := f.state in [State.FLEE, State.HOLE, State.PEEP]
	if knows and f.far < r and _her_v > float(p.calm_v) and not hid: f.quiet = 0.0; trust = maxf(trust - float(p.trust_loss), 0.0); _feel("fright", 1.0, _her); _look_ease = maxf(_look_ease, 45.0); _to(f, State.FLEE); return
	if f.state in [State.ROAM, State.BLOW, State.PEER, State.PICK] and knows and _shy <= 0.0 and (f.far < r or f.far < float(p.notice_m) and _ease <= 0.0): _ease = 25.0 + 30.0 * trust; _feel("her", 0.7, _her); _to(f, State.WATCH); return
	_ease = maxf(_ease - dt, 0.0); _round_ease = maxf(_round_ease - dt, 0.0); _show = maxf(_show - dt, 0.0); _look_ease = maxf(_look_ease - dt, 0.0)
	if f.sees and _still > float(p.look_after) and f.far < float(p.look_m) and _look_ease <= 0.0 and f.quiet > 15.0 and _asked <= 0.0 and f.state in [State.ROAM, State.PEER, State.PICK, State.WATCH, State.ROUND]:
		_look_dir = _ahead()      # as she looked when it set out: she follows it with her eyes, and it would chase the place round her
		_look_side = 1.0 if (f.pos - _her).dot(_right()) >= 0.0 else -1.0; f.left = 0; f.beat = _rng.randf_range(p.look_s[0], p.look_s[1]); _feel("her", 1.0, _her); _there = false; _to(f, State.LOOK); return
	if f.sees and f.far < float(p.show_m) and f.far > float(p.round_m) and _show <= 0.0 and f.state in [State.ROAM, State.PEER, State.PICK]: _long_dig(f); return
	if f.sees and f.far < float(p.round_m) and _round_ease <= 0.0 and f.state in [State.ROAM, State.BLOW, State.PEER, State.PICK] and (not _long or f.far < 3.0): _round(f); return
	match f.state:
		State.ROAM:
			var q: Vector3 = spots[f.spot].p; var o := f.pos - q; o.y = 0.0
			if o.length() < 0.26: var many: Array = p.digs if _long else p.blows; f.left = _rng.randi_range(many[0], many[1]); f.beat = 0.0; f.dir = _aside(f); _to(f, State.BLOW)
			elif f.t > 22.0: spots[f.spot].at = t; _next(f)
		State.BLOW:
			if _mouth(f).distance_to(spots[f.spot].p) > 0.16 and f.t < 5.0: return      # not on its head yet
			f.beat += dt / 0.75
			if f.beat >= 1.0: f.beat -= 1.0; f.left -= 1; dug += 1; _feel("blow", 1.0 if _long else 0.5 + 0.3 * _rng.randf(), spots[f.spot].p)
			if f.left <= 0: _long = false; spots[f.spot].at = t; _to(f, State.PEER)
		State.PEER:                                # one eye, then the other
			if f.t > 1.7: f.left = _rng.randi_range(p.picks[0], p.picks[1]) if _rng.randf() < 0.75 else 0; f.beat = 0.0; f.bit = false; _to(f, State.PICK)
		State.PICK:
			if f.left <= 0:
				if _round_ease <= 0.0 and _rng.randf() < 0.12: _round(f)
				else: _next(f)
				return
			if _mouth(f).distance_to(spots[f.spot].p) > 0.07 and f.t < 4.0: return
			f.beat += dt / 0.9
			if f.beat > 0.4 and not f.bit: f.bit = true; eaten += 1; _feel("bite", 0.8, spots[f.spot].p)
			if f.beat >= 1.0: f.beat -= 1.0; f.bit = false; f.left -= 1
		State.ROUND:
			if _round_u >= TAU: _next(f)
			elif knows and f.far < r * 0.8 and _shy <= 0.0: _feel("her", 0.7, _her); _to(f, State.WATCH)
		State.LOOK:
			if _her_v > 0.6 or not knows: _look_ease = 8.0; _next(f)
			elif not _there:                         # it swims up to her; there it takes its place and keeps it, though she sways and looks about
				if f.pos.distance_to(_before_her()) < 0.3: _there = true; _stay = _before_her(); f.t = 0.0
				elif f.t > 14.0: _look_ease = 20.0; _next(f)
			elif _flat_d(_stay, _her) > 1.7 or _flat_d(_stay, _her) < 0.5: _there = false; f.t = 7.0
			elif f.t > f.beat: _look_ease = float(p.look_again); _shy = 30.0; _round_ease = 40.0; _show = 0.0; _close = true; _long_dig(f); _close = false; _look_dir = Vector3.ZERO
		State.WATCH:
			if _asked > 0.0: f.t = 0.0
			elif not knows and f.t > 2.0 or f.far > float(p.notice_m) * 1.3: _next(f)
			elif f.t > 3.0 + 3.0 * (1.0 - f.bold) and f.far > r * 1.05: _shy = 6.0 + 14.0 * trust; _next(f)      # she does nothing: back to work
			elif fmod(f.t, 5.0) < dt: _feel("her", 0.5, _her)
		State.FLEE:
			if f.pos.distance_to(hole.p) < 0.07 or f.quiet > 7.0: _to(f, State.HOLE)
		State.HOLE:
			if f.t > float(p.hole_s) * (1.4 - 0.8 * f.bold) and (f.far > 1.2 or not knows): _to(f, State.PEEP)
		State.PEEP:
			if knows and _her_v > float(p.calm_v) and f.far < r * 1.3: _to(f, State.HOLE)
			elif f.t > 5.0 and (not knows or f.far > r * 1.1): _shy = 0.0; _next(f)

## A long dig: the nearest place it can work near its hole, now that somebody comes, that lies free to her eyes and beside her way.
func _long_dig(f: One) -> void:
	var best := -1; var least := INF; var o := _her_dir.normalized() if _her_dir.length() > 0.3 else _flat(_mid - _her); var x := _own_side(o)
	for k in spots.size():
		var q: Vector3 = spots[k].p; var to := q - _her; to.y = 0.0; var side := to.dot(x); var c := 0.6 * f.pos.distance_to(q) + 1.5 * q.distance_to(hole.p) + 2.0 * maxf(1.2 - side, 0.0)
		if _close: c = 3.0 * _flat_d(q, _her + (_before_her() - _her) * 2.2)      # two metres before her, where she looks: down there on a slant, not straight down at her feet
		if c < least and clear.call(q + Vector3.UP * 0.25, _her) and way.call(f.pos, q + Vector3.UP * float(p.over)): least = c; best = k
	_show = float(p.show_s) if best >= 0 else 1.0
	if best < 0: return
	f.spot = best; f.dir = _flat(spots[best].p - f.pos); _to(f, State.ROAM); _long = true; _say("long dig")
## A long loop over its ground, across the way she comes; without her, across the way it looks. It starts at the end that lies nearer.
func _round(f: One) -> void:
	var o := _flat(_her - _mid) if f.sees else Vector3(-f.dir.z, 0, f.dir.x)
	_round_c = _beside() if f.sees else _mid; _round_x = Vector3(-o.z, 0, o.x); if (f.pos - _round_c).dot(_round_x) < 0.0: _round_x = -_round_x
	_round_k = 1.0 if f.sees else 0.6; _round_u = 0.0; _round_up = 0.0; _round_ease = 55.0;      # by itself it goes a smaller round, lower: it is hungry
	_to(f, State.ROUND)
## Where the round lies: beside the line she swims, on the side where its hole is, never on it (there her own body hid the fish from her picture); no farther from its ground than give_m
func _beside() -> Vector3:
	var o := _her_dir.normalized() if _her_dir.length() > 0.3 else _flat(_mid - _her); var to := _mid - _her; to.y = 0.0; var x := _own_side(o)
	var c := _her + o * to.dot(o) + x * maxf(to.dot(x), float(p.side_m)); c.y = _mid.y; return _mid + (c - _mid).limit_length(float(p.give_m))
## Across her way o, toward its hole: it never lets her come between them.
func _own_side(o: Vector3) -> Vector3: var x := Vector3(-o.z, 0, o.x); return x if x.dot(hole.p - _her) >= 0.0 else -x
static func _flat_d(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func _round_at(u: float) -> Vector3: var q := _round_c + _round_x * cos(u) * float(p.round_a) * _round_k + _round_x.cross(Vector3.UP) * sin(u) * float(p.round_b); q.y = float(floor_y.call(q.x, q.z)) + float(p.round_y) * _round_k * _round_up * smoothstep(TAU + 0.3, TAU - 0.8, u) + float(p.over) * 0.5; return q

func _mouth(f: One) -> Vector3: return f.body.pos + f.body.fwd() * f.len * MOUTH

func _swim(f: One, dt: float, until: float) -> void:
	var q: Vector3 = spots[f.spot].p; var goal := f.pos; var v := float(p.cruise) * Nature.pace_k(f.lively); var face := Vector3.ZERO; var nose := 0.0; var hurry := false; var fl := floor_y; var wob := Vector3(sin(0.7 * t + f.ph), 0.7 * sin(1.1 * t), cos(0.6 * t)) * 0.02
	var h := Vector3(-sin(f.body.yaw), 0, -cos(f.body.yaw)); var tip := float(p.tip); f.body.gap = 0.16
	match f.state:
		State.ROAM:
			var o := q - f.pos; o.y = 0.0; goal = f.pos + o.limit_length(1.2); goal.y = lerpf(float(floor_y.call(goal.x, goal.z)) + float(p.over), f.pos.y, 0.15 if _long else 0.5) + 0.05 * sin(0.9 * t + f.ph); v *= 1.0 + 0.25 * sin(0.6 * t + f.ph)
			if _long: v *= 1.6
			var near := f.pos - _her; near.y = 0.0; if f.sees and near.length() < 1.0 and f.pos.y > _her.y - 0.8: goal += _flat(near) * (1.0 - near.length()) * 1.5      # past her, never into her
			if o.length() < 0.6: v = float(p.work_v) * 1.4
		State.ROUND:                               # on along the loop as it swims: what it aims at stays half a metre ahead of it
			_round_up = smoothstep(0.0, 1.5, f.t); _round_u += dt * float(p.round_v) / float(p.round_a) * 0.5      # it rises at once, and the loop does not wait for it: the place where it began may be moving off before her
			for k in 6:
				goal = _round_at(_round_u + 0.12)
				if _flat_d(goal, f.pos) > 0.45: break
				_round_u += 0.06
			v = float(p.round_v)
			if f.sees:                             # she comes on: the whole round gives way before her, as far as its ground goes, and then lets her by
				if f.far > float(p.keep_m) * 1.5: _round_c += (_beside() - _round_c).limit_length(0.8 * dt)      # her line bends: the round moves over with it
				var need := float(p.keep_m) - _flat_d(_round_c, _her); var off := _round_c - _her; off.y = 0.0
				if need > 0.0 and _flat_d(_round_c, _mid) < float(p.give_m): var m := minf(need, minf(_her_v, 1.0) * dt * 1.1); _round_c += _flat(off) * m; v += 0.8 * m / dt
		State.BLOW, State.PICK:                    # on its head, the snout over the place
			var up := (0.10 if f.state == State.BLOW else 0.015) + 0.02 * sin(TAU * f.beat) * float(f.state == State.BLOW)
			nose = tip; goal = q + Vector3.UP * up - (h * cos(tip) + Vector3.UP * sin(tip)) * MOUTH * f.len; face = f.dir; v = clampf(f.pos.distance_to(goal) * 1.5, 0.11, 0.5); fl = _none; f.body.gap = 0.0      # briskly down to it; once there it turns its side to her (over .12 m/s it looks where it swims: at a steady .18 it sank for three seconds with its belly to her, 1 Jan)
		State.PEER:                                # it leans over: this eye, that eye
			goal = q + Vector3.UP * 0.16 - f.dir * 0.05; face = f.dir.rotated(Vector3.UP, 0.9 if f.t < 0.85 else -0.9); nose = -0.35; v = float(p.work_v); fl = _none; f.body.gap = 0.0
		State.LOOK:                                # slowly up to her; there it hangs with its side to her and turns round for the other eye
			goal = (_stay if _there else _before_her()) + wob; v = clampf(f.pos.distance_to(goal) * 0.8, 0.11, 0.55)
			if _there: var eye := _flat(f.pos - _her).cross(Vector3.UP) * (1.0 if fmod(f.t, 5.2) < 2.6 else -1.0); face = eye.rotated(Vector3.UP, 0.25 * sin(0.9 * f.t)); v = 0.11; nose = 0.12 * sin(0.8 * f.t + 1.0)
		State.WATCH:                               # side on, and never nearer than it likes: a slow bend round her
			var o := f.pos - _her; o.y = 0.0; var r := maxf(reach() * 1.15, 1.2); goal = f.pos + wob; v = 0.12; var side := 1.0 if o.cross(f.face).y > 0.0 else -1.0
			if o.length() < r: goal = f.pos + o.normalized().rotated(Vector3.UP, side * 0.6) * minf(r - o.length() + 0.3, 1.0); v = clampf((r - o.length()) * 0.6, 0.25, 0.9)
			else: face = o.normalized().rotated(Vector3.UP, side * PI * 0.5)
			goal.y = maxf(goal.y, float(floor_y.call(goal.x, goal.z)) + 0.3)
			if _asked > 0.0: goal = _stay; face = _broad; v = 0.11
		State.FLEE:
			hurry = f.quiet < 3.5; v = 2.2 if hurry else 0.8; goal = hole.door if f.pos.distance_to(hole.door) > 0.22 and f.pos.distance_to(hole.p) > (hole.door as Vector3).distance_to(hole.p) else hole.p; f.body.gap = 0.05
			if goal == hole.p: fl = _none; hurry = false; v = 0.35      # in softly: at full speed it struck the wall
			elif f.pos.distance_to(goal) < 1.0: hurry = false; v = clampf(f.pos.distance_to(goal) * 2.0, 0.4, 2.2)      # it brakes on its way in: from half a metre on it shot past the back of its hole and swung there for two seconds
			if goal != hole.p: goal = _home(f.pos, goal)
		State.HOLE: goal = hole.p; face = hole.out; v = 0.2; fl = _none; f.body.gap = 0.0
		State.PEEP: goal = (hole.p as Vector3).lerp(hole.door, 0.55) + wob * 0.4; face = hole.out; v = 0.15; fl = _none; f.body.gap = 0.0
	f.body.step(dt, goal, v, fl, solids, face, nose, hurry); f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, until)
## The way home asks for free water for its whole body: straight to the door, or over what stands between and in from the front, or first up where it is.
func _home(from: Vector3, door: Vector3) -> Vector3:
	if way.call(from, door): return door
	for up: float in [0.7, 1.2, 1.8]: var q: Vector3 = hole.door + hole.out * 0.5 + Vector3.UP * up; if way.call(from, q): return q
	for up: float in [0.5, 1.0]: if way.call(from, from + Vector3.UP * up): return from + Vector3.UP * up
	return hole.door + hole.out * 0.5 + Vector3.UP * 1.8
## Where she looks, on the level, and its right hand; and the place beside her head in her picture where it looks her over.
func _ahead() -> Vector3: return _flat(gaze) if gaze.length() > 0.1 else _her_dir.normalized() if _her_dir.length() > 0.3 else _flat(fish[0].pos - _her)
func _right() -> Vector3: return _ahead().cross(Vector3.UP)
func _before_her() -> Vector3: var o := _look_dir if _look_dir != Vector3.ZERO else _ahead(); var q := _her + o * float(p.look_ahead) + o.cross(Vector3.UP) * _look_side * float(p.look_side) + Vector3.UP * 0.04; q.y = maxf(q.y, float(floor_y.call(q.x, q.z)) + 0.3); return q
## Atlas looks at it: it leaves its work and stands where it is, its side to her, as long as he goes on asking.
func study(i := -1) -> void:
	var f: One = fish[0]
	if i < 0 or f.state in [State.FLEE, State.HOLE, State.PEEP]: _asked = 0.0; return
	if _asked <= 0.0: _stay = f.body.pos + Vector3.UP * (0.12 if f.state in [State.BLOW, State.PICK, State.PEER] else 0.0); _broad = broadside(0); _to(f, State.WATCH)
	_asked = 0.3
func broadside(_i: int) -> Vector3: var s := _flat(fish[0].pos - _her).cross(Vector3.UP); return s if s.dot(fish[0].face) >= 0.0 else -s
func _none(_x: float, _z: float) -> float: return -1e6

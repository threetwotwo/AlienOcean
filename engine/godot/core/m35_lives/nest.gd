## M35 Lives, the nest 0.1.0 (ecosystem thread, 27 Dec 2026): a father at his eggs (sergeant major). The eggs lie on a bare patch of wood or rock; he alone keeps them. He knows
##   the eggs      he fans them with his fins, close over them, and picks out what is bad; no two times at the same place
##   his ground    a few hand's breadths round them, where he swims his round and looks outward
##   the others    whoever comes too near, however large: he goes for it, stops short of it, and is back before the eggs are alone for long (`others`, set from outside: [{id, pos, vel}])
##   her           the same, with more respect: he stands between her and the eggs, charges and stops short; when she stays calm he gets used to her; when she rushes he gives way, and comes back, for the eggs hold him
## Real and ours: sandboxes/grey_tree_homes/PASS.md. `feels` as in family.gd. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {FAN, PICK, ROUND, STAND, CHARGE, HOME, FLEE}
const DOING := ["fanning his eggs", "picking a bad egg out", "going round his nest", "standing before his eggs", "driving a stranger off", "hurrying back to his eggs", "keeping out of your way"]
const DEF := {"fid_m": 1.4, "calm_v": 1.2, "still_k": 0.26, "rush_k": 2.2, "trust_k": 0.75, "trust_s": 22.0, "notice_m": 2.6, "trust_loss": 0.4, "len": 0.17, "patch": 0.14, "guard_m": 1.2, "leash": 1.5, "short_m": 0.45, "cruise": 0.30, "round_m": 0.5, "alone_m": 9.0}

class One:
	extends RefCounted
	var i := 0; var len := 0.17; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new(); var glide = Turns.new()
	var spot := Vector3.ZERO; var hold := 6.0; var az := 0.0; var way := 1.0; var left := 0.0; var wide := 1.0; var tall := 0.0; var bold := 0.5; var lively := 0.5; var curious := 0.5; var far := 1e6; var last := 0.0; var ph := 0.0; var picked := false

var p := {}; var fish: Array = []; var others: Array = []
var eggs := Vector3.ZERO; var up := Vector3.UP; var out := Vector3.RIGHT      # the patch's middle, which way it faces, and where the open water is
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []; var met = null       # met: the id of the one he goes for (-1: her)
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
var way := func(_a: Vector3, _b: Vector3) -> bool: return true
var night := 0.0; var floor_y := func(_x: float, _z: float) -> float: return -1e6
var solids: Array = []
var _rng := RandomNumberGenerator.new(); var _n := 0; var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _still := 0.0; var _reach := 0.0; var _cool := 0.0; var _goal := Vector3.ZERO; var _seen := 0.0; var _u := Vector3.RIGHT; var _w := Vector3.BACK

func setup(nest: Dictionary, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; eggs = nest.p; up = (nest.up as Vector3).normalized(); out = (nest.out as Vector3).normalized(); var g := Nature.group(seed_, 1, p.get("named", {}))
	_u = (out - up * out.dot(up)).normalized(); _w = up.cross(_u).normalized(); var f := One.new(); f.bold = g.bold[0]; f.lively = g.lively[0]; f.curious = g.curious[0]; f.len = p.len; f.ph = _rng.randf() * TAU; fish.append(f); _spot(f)
	f.body.half = 0.05; f.body.gap = 0.0; f.body.turn = 3.4; f.body.arrive = 2.6; f.body.trail_len = 0.1; f.body.over = false; f.body.place(_over(f), _w); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face)

func _say(what: String, who = null) -> void: events.append([snappedf(t, 0.01), 0, what, who])
func _to(f: One, s: int) -> void: f.state = s; f.t = 0.0; _say(State.find_key(s).to_lower(), met if s == State.CHARGE else null)
func _spot(f: One) -> void: var a := _rng.randf() * TAU; f.spot = eggs + (_u * cos(a) + _w * sin(a)) * float(p.patch) * sqrt(_rng.randf()) * 0.9; f.az = _rng.randf() * TAU
func _over(f: One) -> Vector3: return f.spot + up * (0.33 * f.len + 0.03)
func home() -> Vector3: return eggs + up * 0.22 + out * 0.10
func reach_of(f: One) -> float: return _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious)

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _her = her; _her_v = her_v; _reach = Wariness.reach(her_v, trust, p); _still = _still + dt if her_v < 0.3 else 0.0; _cool -= dt; var f: One = fish[0]
	f.t += dt; f.quiet += dt; f.far = f.pos.distance_to(her); var scared := false; var busy := f.state in [State.CHARGE, State.FLEE, State.HOME]
	var n := 1 if busy or f.far < float(p.alone_m) or others.any(func(o): return o.pos.distance_to(eggs) < 2.5) else 5
	if _n % n == 0: var owed := t - f.last; f.last = t; scared = _mind(f, owed); _swim(f, owed, n * dt)
	f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face
	trust = Wariness.company(trust, f.far, her_v, 0.0, dt, p) if f.far < float(p.notice_m) else maxf(trust - dt / 400.0, 0.0)
	if scared: trust = maxf(trust - float(p.trust_loss), 0.0)

## The stranger that is nearest to the eggs, if too near; she only while he does not know her yet.
func _stranger() -> Dictionary:
	var best := {}; var d := float(p.guard_m)
	for o in others: var q: float = o.pos.distance_to(eggs); if q < d: d = q; best = o
	if best.is_empty() and _her.distance_to(eggs) < float(p.guard_m) * 1.25 and trust < 0.55 and _her_v < float(p.calm_v): best = {"id": -1, "pos": _her, "vel": Vector3.ZERO}
	return best

func _mind(f: One, dt: float) -> bool:
	if f.far < reach_of(f) and _her_v > float(p.calm_v) and f.state != State.FLEE:
		f.quiet = 0.0; feels.append([0, "fright", 0.8, _her]); var away := f.pos - _her; away -= up * minf(away.dot(up), 0.0); _goal = _reachable(f.pos, eggs + up * 0.3 + (away.normalized() + up * 0.3).normalized() * 1.2); _to(f, State.FLEE); return true
	if f.state == State.FLEE:
		if f.t > 1.5 + 2.0 * (1.0 - f.bold) and (_her_v < float(p.calm_v) or f.far > 2.5): _to(f, State.HOME)
		return false
	if f.state != State.CHARGE and _cool <= 0.0:
		var o := _stranger(); _seen = 0.0 if o.is_empty() else _seen + dt
		if _seen > 0.35 - 0.2 * f.bold and not o.is_empty() and (o.id != -1 or f.state == State.STAND and f.t > 1.2):
			met = o.id; feels.append([0, "rival", 1.0, o.pos]); _to(f, State.CHARGE); return false
	match f.state:
		State.CHARGE:
			var o := {"id": -1, "pos": _her, "vel": Vector3.ZERO}; var there: bool = met == -1
			for q in others: if q.id == met: o = q; there = true
			_goal = _short(f, o.pos + (o.vel as Vector3) * 0.15)
			if not there or f.pos.distance_to(o.pos) < float(p.short_m) + 0.05 or f.pos.distance_to(eggs) > float(p.leash) - 0.05 or f.t > 1.6:
				_cool = _rng.randf_range(3.5, 6.0) if met == -1 else _rng.randf_range(0.5, 1.2) if there and o.pos.distance_to(eggs) < float(p.guard_m) else 0.0; _to(f, State.HOME)
		State.HOME:
			if f.pos.distance_to(home()) < 0.25: _next(f)
		State.FAN:
			f.left -= dt
			if f.left <= 0.0: f.left = _rng.randf_range(2.0, 4.0); _spot(f)
			if _asks(): _to(f, State.STAND); feels.append([0, "rival", 0.5, _her])
			elif f.t > f.hold: _next(f)
		State.PICK:
			var at := f.spot + up * 0.02
			if not f.picked and (f.pos + f.face * f.len * 0.46).distance_to(at) < 0.035: f.picked = true; f.t = 0.0; feels.append([0, "pick", 0.35, at])
			if _asks(): _to(f, State.STAND); feels.append([0, "rival", 0.5, _her])
			elif f.picked and f.t > 0.7 or f.t > 3.0: _next(f)
		State.ROUND:
			f.az += f.way * dt * float(p.cruise) * Nature.pace_k(f.lively) / (float(p.round_m) * f.wide); f.left -= dt * float(p.cruise) / (float(p.round_m) * f.wide)
			if _asks(): _to(f, State.STAND); feels.append([0, "rival", 0.5, _her])
			elif f.left <= 0.0: _next(f)
		State.STAND:
			if not _asks() and f.t > 1.5: _next(f)
			elif fmod(f.t, 5.0) < dt: feels.append([0, "rival", 0.4, _her])
	return false

func _asks() -> bool: return _her.distance_to(eggs) < float(p.notice_m) * 0.75 and trust < 0.55

func _next(f: One) -> void:
	var was := f.state; var q := _rng.randf()
	if was in [State.HOME, State.ROUND, State.STAND] or q < 0.25: f.hold = _rng.randf_range(6.0, 14.0); f.left = _rng.randf_range(2.0, 4.0); _spot(f); _to(f, State.FAN)
	elif q < 0.55: _spot(f); f.picked = false; _to(f, State.PICK)
	else:
		var d := f.pos - eggs; f.az = atan2(d.dot(_w), d.dot(_u)); f.way = 1.0 if _rng.randf() < 0.5 else -1.0; f.wide = _rng.randf_range(0.65, 1.4); f.tall = _rng.randf_range(0.10, 0.45); f.ph = _rng.randf() * TAU; f.left = _rng.randf_range(0.8, 1.6) * TAU; _to(f, State.ROUND)

func _short(f: One, at: Vector3) -> Vector3: var g := at + (f.pos - at).normalized() * float(p.short_m); return eggs + (g - eggs).limit_length(p.leash)
func _reachable(a: Vector3, b: Vector3) -> Vector3:
	for k in 4:
		if way.call(a, b): return b
		b = a.lerp(b, 0.6)
	return a

func _swim(f: One, dt: float, until: float) -> void:
	var v := float(p.cruise) * Nature.pace_k(f.lively); var goal := home(); var face := Vector3.ZERO; var nose := 0.0; var hurry := false
	match f.state:
		State.FAN: goal = _over(f) + _w * 0.012 * sin(2.6 * t + f.ph); face = _u * cos(f.az) + _w * sin(f.az); face.y = 0.0
		State.PICK: var d := (f.spot - eggs); d = (d if d.length() > 0.02 else _u).normalized(); goal = f.spot + up * 0.02 - (Vector3(-d.x, 0, -d.z).normalized() * 0.77 - up * 0.64).normalized() * f.len * 0.46; face = Vector3(-d.x, 0, -d.z); nose = -0.7
		State.ROUND: var r := float(p.round_m) * f.wide; goal = eggs + (_u * cos(f.az + f.way * 0.5) + _w * sin(f.az + f.way * 0.5)) * r + up * (f.tall + 0.10 * sin(2.0 * f.az + f.ph)) ; v *= 1.3
		State.STAND: var d := _her - home(); goal = home() + d.normalized() * 0.28; face = Vector3(d.x, 0, d.z).normalized().rotated(Vector3.UP, 0.9 * sin(0.5 * t + f.ph)); v = 1.0
		State.CHARGE: goal = _goal; v = 1.6; hurry = true
		State.HOME: v = 0.8; hurry = f.t < 0.35      # (it brakes as hard as it charged)
		State.FLEE: goal = _goal; v = 1.4; hurry = f.t < 0.6
	f.body.step(dt, goal, v, floor_y, solids, face, nose, hurry); f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, until)

## M35 Lives, the family 0.1.0 (ecosystem thread, 24 Dec 2026): clownfish of one anemone, each with a rank and its own part: mother (the largest, leads, stands before a stranger), father (looks after the eggs), and the small ones that wait their
## turn. They hang over the anemone in the order of their size and pick at what the water brings; one that comes too far out is sent back and gives in. A stranger that stays calm gets to know them one after the other, the smallest last and nearest.
## `feels` says what each of them feels and toward what ([fish, reason, strength, world point]: fish/acting.gd's reasons); whoever draws them takes it from there. Real and ours: sandboxes/grey_family/PASS.md. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum State {HANG, NEST, MEET, CHASE, GIVE, EGGS, PEEK, GREET, HIDE}
const DOING := ["picking at what the water brings", "bathing in the tentacles", "standing before you", "sending the small one back", "giving way", "looking after the eggs", "coming half way", "coming to look at you", "gone in the tentacles"]
const DEF := {"fid_m": 1.0, "calm_v": 0.9, "still_k": 0.25, "rush_k": 2.4, "trust_k": 0.35, "trust_s": 45.0, "notice_m": 2.6, "trust_loss": 0.5, "leash": 1.45}
const SIZE := [0.120, 0.098, 0.074, 0.054]      # m, nose to tail
const OUT := [0.72, 0.54, 0.37, 0.22]           # m from the anemone's middle: how far out each hangs
const KNOWS := [0.0, 0.45, 0.60, 0.78]          # trust at which it comes to look at her
const BACK := [2.5, 5.5, 9.0, 14.0]             # s of quiet until it comes out again
const CHARGE := [0.45, 0.72, 2.05, 2.32]        # s: the two short charges of a warning, where the face's own warning has them (acting.gd "snap")
const WARN_S := 2.9
const HOLD := {"food": 2.2, "her": 4.6, "rival": 4.6, "yield": 3.0, "clean": 3.6, "rest": 12.0, "fright": 5.0}

class One:
	extends RefCounted
	var i := 0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.FORWARD; var len := 0.1; var state := State.NEST; var t := 0.0; var hold := 0.0
	var nest := Vector3.ZERO; var az := 0.0; var ph := 0.0; var creep := 0.0; var bite := 2.0; var speck := Vector3.INF; var rest := 0.0; var again := 0.0; var bold := 0.5; var lively := 0.5; var quiet := 0.0; var feel := 0.0; var known := 0

var p := {}
var fish: Array = []
var mid := Vector3.ZERO                         # the middle of the anemone's crown
var r_crown := 0.3; var eggs := Vector3.ZERO; var flow := Vector3.LEFT      # where the water goes
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []
var told: int:
	get: return _told
var _cool := 12.0; var _at := -1; var _by := 0; var _tend := 14.0; var _next := 0.0; var _told := 0; var _here := false; var _past := false; var _rng := RandomNumberGenerator.new(); var _her := Vector3.INF      # _at: the small one that tries it, _by: who sends it back

func setup(mid_: Vector3, r_: float, eggs_: Vector3, flow_: Vector3, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); mid = mid_; r_crown = r_; eggs = eggs_; flow = Vector3(flow_.x, 0, flow_.z).normalized(); _rng.seed = seed_; var g := Nature.group(seed_, 4, p.get("named", {}))
	for i in 4:
		var f := One.new(); f.i = i; f.len = SIZE[i]; f.bold = g.bold[i]; f.lively = g.lively[i]; f.ph = _rng.randf() * TAU; f.az = [0.0, 0.9, -0.8, 0.2][i] + _rng.randf_range(-0.15, 0.15); var a := TAU * (i * 0.25 + 0.1)
		f.nest = mid + Vector3(cos(a), 0, sin(a)) * r_crown * 0.45 + Vector3.UP * (0.02 + 0.3 * f.len); f.pos = f.nest; f.face = -flow; f.hold = 0.5 + i * 1.5; fish.append(f)

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
## A face is busy with one thing at a time (HOLD: how long, as fish/acting.gd has it); only a fright comes through. "" = it is over.
func _feel(f: One, why: String, k: float, to: Vector3) -> void:
	if why != "" and f.feel > 0.0: return
	f.feel = HOLD.get(why, 0.6); feels.append([f.i, why, k, to])
func _to(f: One, s: int, hold := 0.0) -> void: f.state = s; f.t = 0.0; f.hold = hold; f.speck = Vector3.INF
func _flat(v: Vector3) -> Vector3: v.y = 0.0; return v.normalized() if v.length() > 1e-4 else -flow
func _station(f: One) -> Vector3:
	var d := (-flow).rotated(Vector3.UP, f.az + 0.35 * sin(t * 0.11 + f.ph)); var o: float = OUT[f.i] + f.creep
	return mid + d * o * 0.8 + Vector3.UP * (0.10 + o * 0.42 + 0.03 * sin(t * 0.6 + f.ph))

## her: her eyes; her_v: how fast she moves (m/s).
func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _cool -= dt; feels.clear(); _her = her; var d := her.distance_to(mid); var close := d
	for f in fish: close = minf(close, f.pos.distance_to(her))
	var fright := close < Wariness.reach(her_v, trust, p) and her_v > float(p.calm_v); var fled := fright and fish.any(func(f): return f.state != State.HIDE)
	trust = Wariness.company(trust, d, her_v, 1.0 if fled else 0.0, dt, p); _here = d < float(p.notice_m) and not fright
	if fright:
		for f in fish:
			f.quiet = 0.0
			if f.state != State.HIDE: _to(f, State.HIDE); f.feel = 0.0; _feel(f, "fright", 1.0, her)
		if fled: _say(-1, "gone")
		_told = 0; _next = 0.0
	for f in fish: f.t += dt; f.feel -= dt; _decide(f, dt)
	if not _here or trust > 0.9: _quarrel()
	elif _at >= 0:
		for k in [_at, _by]: if fish[k].state in [State.HANG, State.CHASE, State.GIVE]: _back(fish[k])
		_at = -1
	for f in fish: _swim(f, dt)

func _back(f: One) -> void: f.creep = 0.0; _to(f, State.HANG, _rng.randf_range(15.0, 35.0) * Nature.rest_k(f.lively)); f.bite = _rng.randf_range(1.0, 3.0)

func _decide(f: One, dt: float) -> void:
	match f.state:
		State.HIDE:                                   # out again in the order of their rank, the bold a little sooner
			f.quiet += dt
			if f.quiet > float(BACK[f.i]) * (1.2 - 0.4 * f.bold) and (f.i == 0 or fish[f.i - 1].state != State.HIDE): _say(f.i, "out"); _back(f)
		State.NEST:
			if f.i == 0 and _here and trust < 0.999: _feel(f, "", 0.0, mid); _to(f, State.MEET); return
			if f.t > f.hold: _feel(f, "", 0.0, mid); _back(f)
		State.HANG:
			f.bite -= dt
			if f.i == 0 and _here and (trust < 0.999 or _guest()) and _at < 0: _to(f, State.MEET); return
			if _here and f.i > 0 and _wants(f): return
			if f.i == 1 and t > _tend and f.creep == 0.0 and (_at < 0 or _by != 1): _to(f, State.EGGS, _rng.randf_range(12.0, 18.0)); _say(1, "eggs"); return
			if f.t > f.hold and f.creep == 0.0 and (_at < 0 or not f.i in [_at, _by]) and not _here: _to(f, State.NEST, _rng.randf_range(9.0, 14.0)); f.again = 1.2; return
			if f.creep == 0.0 and f.bite < 0.0 and f.speck == Vector3.INF: f.speck = f.pos + f.face * f.len * 0.9 + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)) * 0.5 * f.len; f.again = 0.7
			if f.speck != Vector3.INF:              # it has seen something in the water: there, a bite, and back
				f.again -= dt; f.speck -= -flow * 0.02 * dt
				if f.again < 0.0: _feel(f, "food", 0.6 + 0.4 * f.lively, f.speck); f.speck = Vector3.INF; f.bite = _rng.randf_range(3.0, 8.0) * Nature.rest_k(f.lively)
		State.EGGS:
			if f.t > 3.0 and f.t < f.hold - 3.0: _feel(f, "clean", 0.5, eggs)      # fans them and mouths them clean
			if f.t > f.hold: _tend = t + _rng.randf_range(35.0, 60.0); _back(f)
		State.GIVE:
			if f.t > 1.4 and f.again == 0.0: f.again = 1.0; f.creep = 0.0
			if f.t > 7.0: _back(f)
		State.CHASE:
			if f.t > WARN_S: _back(f); _at = -1
		State.MEET:                                       # mother before the stranger: two short charges, again while it is new to her, less and less
			if not _here or trust >= 0.999 and f.t > 9.0 and not _guest(): _told = 0; _back(f); return
			if f.t > 1.2 and trust < 0.4 and t > _next and f.feel < 0.0: f.again = f.t; _feel(f, "rival", 1.0, _her); _next = t + 7.5; _told += 1; _say(0, "warn")
			elif trust > 0.45 and t > _next + 3.0: _next = t + 14.0; _feel(f, "her", 0.7, _her)
		State.PEEK, State.GREET:
			if not _here: _back(f); return
			if f.t > 1.0 and f.again == 0.0 and f.pos.distance_to(_spot(f)) < 0.12: f.again = 1.0; f.hold += f.t; _feel(f, "her", 0.6 + 0.4 * f.bold, _her); _say(f.i, "peek" if f.state == State.PEEK else "greet")
			if f.again > 0.0 and f.t > f.hold or f.t > 25.0:
				var half: bool = f.state == State.PEEK; f.known = 1 if half else 2; f.rest = t + (4.0 if half else _rng.randf_range(18.0, 34.0)); _to(f, State.NEST if half else State.HANG, 3.0 if half else 30.0); f.bite = 1.5

func _guest() -> bool: return fish[3].state == State.GREET
## One at a time comes to look at her, in their order; the smallest comes half way first.
func _wants(f: One) -> bool:
	if _at >= 0 and f.i in [_at, _by] or trust < float(KNOWS[f.i]) or t < f.rest or fish.any(func(g): return g.state in [State.PEEK, State.GREET]) or f.i > 1 and fish[f.i - 1].known == 0: return false
	_to(f, State.PEEK if f.i == 3 and f.known == 0 else State.GREET, 2.6 if f.i == 3 and f.known == 0 else [0.0, 8.0, 8.0, 12.0][f.i]); f.again = 0.0; return true

## Nobody is there, or somebody they know: one of the small ones tries it a little farther out, until the next bigger one has had enough.
func _quarrel() -> void:
	if _at < 0:
		if _cool > 0.0: return
		var k := 3 if _rng.randf() < 0.4 else 2; var f: One = fish[k]; var g: One = fish[k - 1] if _rng.randf() < 0.7 or k == 3 else fish[0]
		if f.state != State.HANG or g.state != State.HANG or f.speck != Vector3.INF: _cool = 2.0; return
		_at = k; _by = g.i; f.t = 0.0; f.hold = 60.0; f.creep = 0.001; return
	var s: One = fish[_at]; var b: One = fish[_by]
	if s.state == State.HANG and b.state == State.HANG:
		s.creep = 0.34 * smoothstep(0.0, 6.0, s.t); b.bite = maxf(b.bite, 0.6)
		if s.t > 5.0 and b.feel < 0.0 and s.feel < 0.0 and b.speck == Vector3.INF: _to(b, State.CHASE); _feel(b, "rival", 0.8, s.pos); _say(b.i, "rival"); _cool = _rng.randf_range(28.0, 60.0)
		elif s.t > 15.0: s.creep = 0.0; _at = -1; _cool = 10.0
	elif b.state == State.CHASE:
		if s.state == State.HANG and b.t > 0.55: _to(s, State.GIVE); s.again = 0.0; _feel(s, "yield", 1.0, b.pos); _say(s.i, "yield")
	else: _back(s); _at = -1

func _in(d: float, tt: float) -> bool: return tt - d >= CHARGE[0] and tt - d < CHARGE[1] or tt - d >= CHARGE[2] and tt - d < CHARGE[3]
## Where it stands when it has come to her: before her face, on their anemone's side, each a little to its own side; never farther from the anemone than it dares.
func _spot(f: One) -> Vector3:
	var to := (_her - mid); var way := to.normalized(); var side := _flat(to).cross(Vector3.UP); var far: float = [0.55, 0.42, 0.40, 0.30][f.i]; var q: Vector3 = _her - way * far + side * [-0.20, 0.20, -0.10, 0.03][f.i] + Vector3.UP * [0.02, 0.06, -0.06, 0.0][f.i]
	if f.i == 0: q = fish[3].pos + side * -0.17 - way * 0.05 + Vector3.UP * 0.05 if _guest() else mid + way * minf(0.70, maxf(to.length() - 0.50, 0.25)) + Vector3.UP * 0.12
	elif f.state == State.PEEK: q = mid.lerp(q, 0.55) + Vector3.UP * 0.06
	var out: Vector3 = q - mid; q = mid + out.limit_length(float(p.leash)); q.y = maxf(q.y, mid.y + 0.04); return q

func _swim(f: One, dt: float) -> void:
	var goal := f.pos; var top := 0.26 * Nature.pace_k(f.lively); var push := 1.1; var k := 1.8; var see := -flow
	match f.state:
		State.HANG: goal = _station(f) if f.speck == Vector3.INF else f.speck - f.face * f.len * 0.45; see = f.speck - f.pos if f.speck != Vector3.INF else -flow
		State.NEST, State.HIDE:
			var a := t * 0.5 + f.ph; goal = f.nest + Vector3(sin(a) * 0.03, 0.012 * sin(1.7 * a), cos(a) * 0.03); see = Vector3(cos(0.31 * t + f.ph), 0, sin(0.31 * t + f.ph))
			if f.state == State.HIDE and f.quiet < 2.0: top = 1.7; push = 16.0; k = 6.0
			elif f.state == State.NEST and f.pos.distance_to(goal) < 0.05 and f.again > 0.5: f.again = 0.0; _feel(f, "rest", 0.5, Vector3.ZERO)
		State.EGGS: goal = eggs + _flat(eggs - mid) * 0.05 + Vector3(0.02 * sin(1.1 * t), 0.05 + 0.02 * sin(0.7 * t), 0.02 * cos(0.9 * t)); see = eggs - f.pos
		State.GIVE: goal = f.pos if f.t < 1.4 else f.nest; see = fish[_by].pos - f.pos if f.t < 1.4 else f.nest - f.pos; push = 2.5
		State.CHASE:
			var s: One = fish[_at] if _at >= 0 else fish[2]; var way := (s.pos - f.pos); see = way; goal = f.pos
			if _in(0.0, f.t): goal = s.pos - way.normalized() * (0.5 * (s.len + f.len) + 0.05); top = 0.8; push = 9.0; k = 6.0
		State.MEET:
			goal = _spot(f); see = _her - f.pos; top = 0.5
			if f.t - f.again < WARN_S and f.again > 0.0 and _in(f.again, f.t): goal += see.limit_length(maxf(see.length() - 0.35, 0.0)).limit_length(0.22); top = 0.85; push = 9.0; k = 6.0
		State.PEEK, State.GREET: goal = _spot(f); see = _her - f.pos; top = 0.32 if f.again == 0.0 else 0.2
	# to the eggs and back it goes round the edge of the anemone, not through its foot
	var low := f.pos.y < mid.y - 0.03; var rim := mid + _flat(eggs - mid) * (r_crown + 0.10) + Vector3.UP * 0.05
	if f.i == 1 and (f.state == State.EGGS or low) and Vector2(goal.x - f.pos.x, goal.z - f.pos.z).length() > 0.09 and f.pos.distance_to(rim) > 0.07 and (low or not _past): goal = rim
	if f.i == 1: _past = f.state == State.EGGS and (_past or f.pos.distance_to(rim) < 0.09)
	var want := ((goal - f.pos) * k).limit_length(top)
	for g in fish:                                  # room between them
		if g == f: continue
		var off: Vector3 = f.pos - g.pos; var room: float = 0.65 * (f.len + g.len); var o := off.length()
		if o < room and o > 1e-4: want += off / o * maxf(0.5, 0.6 * f.vel.length()) * 1.6 * (1.0 - o / room) * (1.0 if g.len > f.len else 0.4)
	f.vel += (want - f.vel).limit_length(push * dt); f.pos += f.vel * dt
	for g in fish:                                  # and never through one another: the smaller one gives
		var off: Vector3 = f.pos - g.pos; var least: float = 0.56 * maxf(f.len, g.len)
		if f.i > g.i and off.length() < least: f.pos += off.normalized() * minf(least - off.length(), 0.6 * dt)
	# it looks where it swims when it swims, and at what it is about when it hangs
	var sp := f.vel.length(); var about: bool = f.state in [State.CHASE, State.MEET] or f.state == State.GIVE and f.t < 1.4 or f.again > 0.0 and f.state in [State.PEEK, State.GREET]; var w := 0.0 if about else smoothstep(0.06, 0.16, sp)
	var to := see.normalized().lerp(f.vel / maxf(sp, 1e-4), w); to.y = clampf(to.y, -0.7, 0.7)
	if to.length() > 0.05: f.face = f.face.slerp(to.normalized(), 1.0 - exp(-(9.0 if push > 5.0 else 4.0) * dt)) if f.face.dot(to.normalized()) > -0.98 else f.face.rotated(Vector3.UP, 0.1)

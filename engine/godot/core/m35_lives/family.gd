## M35 Lives, the family 0.4.0 (ecosystem thread, 24 Dec 2026): clownfish of one anemone, each with a rank and its own part: mother (the largest, leads, stands before a stranger), father (looks after the eggs), and the small ones that wait their
## turn. They hang over the anemone in the order of their size and pick at what the water brings; one that comes too far out is sent back and gives in. A stranger that stays calm gets to know them one after the other, the smallest last and nearest.
## By night they wedge themselves in among the tentacles, both parents care for the eggs, and on the eighth night these hatch (sandboxes/grey_hatch/PASS.md).
## One morning the mother is gone (`gone`, days since): each moves up a place, and grows into it over weeks (sandboxes/grey_heir/PASS.md).
## `feels` says what each of them feels and toward what ([fish, reason, strength, world point]: fish/acting.gd's reasons); whoever draws them takes it from there. Real and ours: sandboxes/grey_family/PASS.md. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
const ALONE_M := 8.0                            # she is farther than this from their anemone: they live on in turns (turns.gd), all four at once
enum State {HANG, NEST, MEET, CHASE, GIVE, EGGS, PEEK, GREET, HIDE, BED, FAN}
const DOING := ["picking at what the water brings", "bathing in the tentacles", "standing before you", "sending the small one back", "giving way", "looking after the eggs", "coming half way", "coming to look at you", "gone in the tentacles", "wriggling deeper among the tentacles", "fanning the eggs with all it has"]
const DEF := {"fid_m": 1.0, "calm_v": 0.9, "still_k": 0.25, "rush_k": 2.4, "trust_k": 0.35, "trust_s": 45.0, "notice_m": 2.6, "trust_loss": 0.5, "leash": 1.45, "hatch_s": 95.0, "eggs_n": 420}
const SIZE := [0.120, 0.098, 0.074, 0.054]      # m, nose to tail
const OUT := [0.72, 0.54, 0.37, 0.22]           # m from the anemone's middle: how far out each hangs
const KNOWS := [0.0, 0.45, 0.60, 0.78]          # trust at which it comes to look at her
const BACK := [2.5, 5.5, 9.0, 14.0]             # s of quiet until it comes out again
const CHARGE := [0.45, 0.72, 2.05, 2.32]        # s: the two short charges of a warning, where the face's own warning has them (acting.gd "snap")
const WARN_S := 2.9
const BED_AT := [0.80, 0.62, 0.45, 0.25]        # share of the night at which each goes to bed, and by which it is up again: the smallest first in, the largest first out
const RIPE := 8.0                               # days: then the eggs hatch, on the first night, once it has been dark for `hatch_s`
const BEAT_S := 6.0                             # s between two bouts of hard fanning; with each some of the eggs open
const GROW_D := 12.0                            # days in which one that has moved up gets most of the way into its new place
const NURSE_D := 20.0                           # the same for the third, who learns to look after the stone
const FULL := [0.118, 0.095, 0.072, 0.046]      # m, how long those who moved up get to be; the last is a newcomer
const NEW_FROM := 45.0                          # days until a young fish from the open water finds the free place
const LAID_FROM := 70.0                         # days until there are eggs on the stone again
const HOLD := {"food": 2.2, "her": 4.6, "rival": 4.6, "yield": 3.0, "clean": 3.6, "rest": 12.0, "fright": 5.0}

class One:
	extends RefCounted
	var i := 0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.FORWARD; var len := 0.1; var state := State.NEST; var t := 0.0; var hold := 0.0
	var nest := Vector3.ZERO; var az := 0.0; var ph := 0.0; var creep := 0.0; var bite := 2.0; var speck := Vector3.INF; var rest := 0.0; var again := 0.0; var bold := 0.5; var lively := 0.5; var quiet := 0.0; var feel := 0.0; var known := 0; var past := false; var inside := false; var az2 := 0.0; var glide = Turns.new(); var at := Vector3.ZERO; var look := Vector3.FORWARD      # at, look: where it is in truth, while it is seen gliding there

var p := {}
var fish: Array = []
var mid := Vector3.ZERO                         # the middle of the anemone's crown
var r_crown := 0.3; var eggs := Vector3.ZERO; var flow := Vector3.LEFT      # where the water goes
var room := Callable()                        # (p) -> how far and which way a small fish there must move to be clear of the wood round their home; not set = open ground, as in the garden
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []
var gone := -1.0; var lead := 1.0; var nurse := 1.0      # days since the mother has been gone (under 0: she is here); how far the first has grown into her place, and the second into the father's
var out_ := OUT.duplicate(); var knows_ := KNOWS.duplicate(); var back_ := BACK.duplicate(); var bed_ := BED_AT.duplicate(); var last := 3
var night := 0.0; var age := 3.0                # set from outside: 0 day .. 1 night; the eggs' age in days (under 0: there are none)
var let_go := 0; var hatch := 0                 # eggs that have opened; 0 not yet, 1 now, 2 done
var told: int:
	get: return _told
var _cool := 12.0; var _at := -1; var _by := 0; var _tend := 14.0; var _next := 0.0; var _told := 0; var _here := false; var _mum := 0.0; var _dark := 0.0; var _beat := 0; var _rng := RandomNumberGenerator.new(); var _her := Vector3.INF      # _at: the small one that tries it, _by: who sends it back

func setup(mid_: Vector3, r_: float, eggs_: Vector3, flow_: Vector3, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); mid = mid_; r_crown = r_; eggs = eggs_; flow = Vector3(flow_.x, 0, flow_.z).normalized(); _rng.seed = seed_; var g := Nature.group(seed_, 4, p.get("named", {}))
	var many := _heirs()
	for i in many:
		var f := One.new(); f.i = i; f.len = SIZE[i] if gone < 0.0 else long_(i, gone); f.bold = g.bold[i]; f.lively = g.lively[i]; f.ph = _rng.randf() * TAU; f.az = [0.0, 0.9, -0.8, 0.2][i] + _rng.randf_range(-0.15, 0.15); var a := TAU * (i * 0.25 + 0.1)
		f.nest = mid + Vector3(cos(a), 0, sin(a)) * r_crown * 0.45 + Vector3.UP * (0.02 + 0.3 * f.len); f.pos = f.nest; f.face = -flow; f.hold = 0.5 + i * 1.5; fish.append(f)

## Who is there `gone` days after she left, and how far each has come. Returns how many they are.
func _heirs() -> int:
	gone = float(p.get("gone_days", -1.0))
	if gone < 0.0 and p.get("pair", false): last = 1; return 2      # a young home: only the two parents, nobody waits for his turn (27 Dec, the cup in the leaning tree)
	if gone < 0.0: return 4
	var d := maxf(gone - 1.0, 0.0); lead = 1.0 - exp(-d / GROW_D); nurse = 1.0 - exp(-d / NURSE_D); last = 3 if gone >= NEW_FROM else 2
	for k in 3: out_[k] = lerpf(OUT[k + 1], OUT[k], lead); knows_[k] = lerpf(KNOWS[k + 1], KNOWS[k], lead); back_[k] = lerpf(BACK[k + 1], BACK[k], lead); bed_[k] = lerpf(BED_AT[k + 1], BED_AT[k], lead)
	_mum = _tend; _tend = _tend * 0.5 / maxf(nurse, 0.1); return last + 1
## How long the i-th is by then: fish grow into a free place, quickly at first; the newcomer is the size of a thumbnail.
static func long_(i: int, days: float) -> float:
	if i == 3: return lerpf(0.024, FULL[3], 1.0 - exp(-maxf(days - NEW_FROM, 0.0) / 100.0))
	return lerpf(SIZE[i + 1], FULL[i], 1.0 - exp(-maxf(days - 1.0, 0.0) / 35.0))
## How old the eggs are by then; under 0: the stone is bare.
func eggs_age() -> float: return fposmod(gone - LAID_FROM, RIPE) if gone >= LAID_FROM else -1.0
## May the first go and stand before a stranger? One that has only just moved up tries it now and then, and thinks better of it.
func _dares() -> bool: return lead >= 0.35 or t > _next and trust < knows_[0]

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
## A face is busy with one thing at a time (HOLD: how long, as fish/acting.gd has it); only a fright comes through. "" = it is over.
func _feel(f: One, why: String, k: float, to: Vector3) -> void:
	if why != "" and f.feel > 0.0: return
	f.feel = HOLD.get(why, 0.6); feels.append([f.i, why, k, to])
func _to(f: One, s: int, hold := 0.0) -> void: f.state = s; f.t = 0.0; f.hold = hold; f.speck = Vector3.INF
func _flat(v: Vector3) -> Vector3: v.y = 0.0; return v.normalized() if v.length() > 1e-4 else -flow
func _station(f: One) -> Vector3:
	var d := (-flow).rotated(Vector3.UP, f.az + 0.35 * sin(t * 0.11 + f.ph)); var o: float = out_[f.i] + f.creep
	return mid + d * o * 0.8 + Vector3.UP * (0.10 + o * 0.42 + 0.03 * sin(t * 0.6 + f.ph))

## her: her eyes; her_v: how fast she moves (m/s).
func step(dt: float, her: Vector3, her_v: float) -> void:
	var d := her.distance_to(mid)
	if d < ALONE_M: _owed = 0.0; _alone = false; _step(dt, her, her_v); return      # (it goes on from where it is seen: no jump)
	feels.clear(); _owed += dt; var turn := 0.067
	if not _alone:
		_alone = true
		for f in fish: f.glide.place(f.pos, f.face); f.at = f.pos; f.look = f.face
	if _owed > turn - 0.5 * dt:
		for f in fish: f.pos = f.at; f.face = f.look
		_step(_owed, her, her_v)
		for f in fish: f.at = f.pos; f.look = f.face; f.glide.to(f.pos, f.face, f.vel, _owed, turn)
		_owed = 0.0
	for f in fish: f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face

var _owed := 0.0; var _alone := false
func _step(dt: float, her: Vector3, her_v: float) -> void:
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
	_dark = _dark + dt if night > 0.95 else 0.0
	for f in fish: f.inside = night > 0.2 and (f.inside or f.state == State.BED)
	if hatch == 0 and age >= RIPE and _dark > float(p.hatch_s): hatch = 1; _beat = 0; _say(-1, "hatch")
	for f in fish: f.t += dt; f.feel -= dt; _decide(f, dt)
	if not _here or trust > 0.9: _quarrel()
	elif _at >= 0:
		for k in [_at, _by]: if fish[k].state in [State.HANG, State.CHASE, State.GIVE]: _back(fish[k])
		_at = -1
	for f in fish: _swim(f, dt)

func _back(f: One) -> void: f.creep = 0.0; _to(f, State.HANG, _rng.randf_range(15.0, 35.0) * Nature.rest_k(f.lively)); f.bite = _rng.randf_range(1.0, 3.0)

func _late(f: One) -> bool: return night > float(bed_[f.i]) + 0.12 * (f.lively - 0.5) - (0.15 if f.state == State.BED else 0.0) and (f.i == last or fish[f.i + 1].inside or _dark > 40.0)      # a lively one stays up longer; and each stays up until the next smaller one is in
## The eggs need more of them the older they are, and by night. Returns whether f went.
func _care(f: One) -> bool:
	if hatch == 1 and f.i < 2: _to(f, State.FAN); return true
	if gone >= 0.0: return _care_heirs(f)
	if age < 0.0 or hatch == 2 or f.i > 1 or f.creep > 0.0 or _at >= 0 and _by == f.i: return false
	if f.i == 1 and t > _tend or f.i == 0 and night > 0.9 and age > 4.0 and t > _mum and not fish[1].state in [State.EGGS, State.HIDE]:
		_to(f, State.EGGS, _rng.randf_range(12.0, 18.0) * (1.0 + 0.6 * _ripe() * night) if f.i == 1 else _rng.randf_range(7.0, 10.0)); _say(f.i, "eggs"); return true
	return false
## Since she is gone: the one who was the father still looks after the stone, less and less (it has been seen to do so for months), and the third learns it. The stone is kept clean also while there are no eggs on it.
func _care_heirs(f: One) -> bool:
	if f.i > 1 or f.creep > 0.0 or _at >= 0 and _by == f.i or f.i == 1 and nurse < 0.12 or fish[1 - f.i].state == State.EGGS: return false
	if t > (_mum if f.i == 0 else _tend): _to(f, State.EGGS, _rng.randf_range(12.0, 18.0) * (lerpf(1.0, 0.6, lead) if f.i == 0 else lerpf(0.6, 1.0, nurse))); _say(f.i, "eggs"); return true
	return false
func _ripe() -> float: return clampf(age / RIPE, 0.0, 1.0)

func _decide(f: One, dt: float) -> void:
	match f.state:
		State.BED:                                    # it does not sleep: it wedges itself in, and turns about every so often
			if not _late(f): _say(f.i, "up"); _back(f); return
			if _care(f): return
			if f.t > f.hold: f.hold = f.t + _rng.randf_range(4.0, 10.0) * Nature.rest_k(f.lively); f.az2 += PI + _rng.randf_range(-0.5, 0.5); f.again = f.t
			if _here and trust > 0.5 and f.feel < 0.0 and t > f.rest and f.pos.distance_to(_her) < 1.2: f.rest = t + 20.0; _feel(f, "her", 0.4, _her)
		State.FAN:
			if hatch == 1 and f.i == 1 and f.pos.distance_to(_side(f)) < 0.12:
				f.again += dt
				if f.again > BEAT_S:
					f.again = 0.0; _beat += 1; var n := int(p.eggs_n); var k := n / 12; let_go = n if let_go + 2 * k > n and _beat > 8 else mini(n, let_go + int(k * _rng.randf_range(0.7, 1.3)))
					_feel(f, "effort" if _beat % 2 == 0 else "clean", 0.8, eggs); _say(1, "beat")
					if let_go >= n: hatch = 2; f.t = 0.0; _say(-1, "empty")
			elif hatch == 1 and f.i == 0 and f.feel < 0.0: _feel(f, "clean", 0.7, eggs)
			if hatch == 2 and f.t > (12.0 if f.i == 1 else 4.0) and (f.i == 1 or fish[1].t > 4.0): _tend = INF; _back(f)
		State.HIDE:                                   # out again in the order of their rank, the bold a little sooner
			f.quiet += dt
			if f.quiet > float(back_[f.i]) * (1.2 - 0.4 * f.bold) and (f.i == 0 or fish[f.i - 1].state != State.HIDE): _say(f.i, "out"); _back(f)
		State.NEST:
			if f.i == 0 and _here and trust < 0.999 and not _late(f) and _dares(): _feel(f, "", 0.0, mid); _to(f, State.MEET); return
			if f.t > f.hold or _late(f): _feel(f, "", 0.0, mid); _back(f)
		State.HANG:
			f.bite -= dt
			if _late(f) and f.creep == 0.0: _to(f, State.BED); f.az2 = f.ph; f.feel = minf(f.feel, 0.0); _say(f.i, "bed"); return
			if f.i == 0 and _here and (trust < 0.999 or _guest()) and _at < 0 and _dares(): _to(f, State.MEET); return
			if _here and (f.i > 0 or lead < 0.35) and _wants(f): return
			if _care(f): return
			if f.t > f.hold and f.creep == 0.0 and (_at < 0 or not f.i in [_at, _by]) and not _here: _to(f, State.NEST, _rng.randf_range(9.0, 14.0)); f.again = 1.2; return
			if f.creep == 0.0 and f.bite < 0.0 and f.speck == Vector3.INF: f.speck = f.pos + f.face * f.len * 0.9 + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)) * 0.5 * f.len; f.again = 0.7
			if f.speck != Vector3.INF:              # it has seen something in the water: there, a bite, and back
				f.again -= dt; f.speck -= -flow * 0.02 * dt
				if f.again < 0.0: _feel(f, "food", 0.6 + 0.4 * f.lively, f.speck); f.speck = Vector3.INF; f.bite = _rng.randf_range(3.0, 8.0) * Nature.rest_k(f.lively)
		State.EGGS:
			if f.t > 3.0 and f.t < f.hold - 3.0: _feel(f, "clean", 0.5, eggs)      # fans them and mouths them clean
			if hatch == 1: _to(f, State.FAN); return
			if f.t > f.hold:
				if gone >= 0.0:
					if f.i == 0: _mum = t + _rng.randf_range(35.0, 60.0) * lerpf(1.0, 2.2, lead)
					else: _tend = t + _rng.randf_range(35.0, 60.0) / maxf(nurse, 0.2)
				elif f.i == 1: _tend = t + _rng.randf_range(35.0, 60.0) * lerpf(1.25, 0.75, _ripe()) * (1.0 - 0.7 * night); _mum = t + _rng.randf_range(6.0, 10.0)
				else: _mum = t + _rng.randf_range(20.0, 30.0)
				_back(f)
		State.GIVE:
			if f.t > 1.4 and f.again == 0.0: f.again = 1.0; f.creep = 0.0
			if f.t > 7.0: _back(f)
		State.CHASE:
			if f.t > WARN_S: _back(f); _at = -1
		State.MEET:                                       # mother before the stranger: two short charges, again while it is new to her, less and less
			if not _here or _late(f) or hatch == 1 or trust >= 0.999 and f.t > 9.0 and not _guest(): _told = 0; _back(f); return
			if lead < 0.35:                               # half way out, a look, and back in among the tentacles
				if f.t > 3.6: _feel(f, "yield", 0.8, _her); _say(0, "unsure"); _next = t + _rng.randf_range(9.0, 14.0); _to(f, State.NEST, 5.0)
				return
			if f.t > 1.2 + 4.0 * (1.0 - lead) and trust < 0.4 and t > _next and f.feel < 0.0: f.again = f.t; _feel(f, "rival", 0.4 + 0.6 * lead, _her); _next = t + 7.5; _told += 1; _say(0, "warn")
			elif trust > 0.45 and t > _next + 3.0: _next = t + 14.0; _feel(f, "her", 0.7, _her)
		State.PEEK, State.GREET:
			if not _here: _back(f); return
			if f.t > 1.0 and f.again == 0.0 and f.pos.distance_to(_spot(f)) < 0.12: f.again = 1.0; f.hold += f.t; _feel(f, "her", 0.6 + 0.4 * f.bold, _her); _say(f.i, "peek" if f.state == State.PEEK else "greet")
			if f.again > 0.0 and f.t > f.hold or f.t > 25.0:
				var half: bool = f.state == State.PEEK; f.known = 1 if half else 2; f.rest = t + (4.0 if half else _rng.randf_range(18.0, 34.0)); _to(f, State.NEST if half else State.HANG, 3.0 if half else 30.0); f.bite = 1.5

func _guest() -> bool: return fish[last].state == State.GREET
## One at a time comes to look at her, in their order; the smallest comes half way first.
func _wants(f: One) -> bool:
	if _late(f) or _at >= 0 and f.i in [_at, _by] or trust < float(knows_[f.i]) or t < f.rest or fish.any(func(g): return g.state in [State.PEEK, State.GREET]) or f.i > 1 and fish[f.i - 1].known == 0: return false
	_to(f, State.PEEK if f.i == last and f.known == 0 else State.GREET, 2.6 if f.i == last and f.known == 0 else 12.0 if f.i == last else 8.0); f.again = 0.0; return true

## Nobody is there, or somebody they know: one of the small ones tries it a little farther out, until the next bigger one has had enough.
func _quarrel() -> void:
	if fish.size() < 3: return
	if _at < 0:
		if _cool > 0.0: return
		var k := last if _rng.randf() < 0.4 else last - 1; var f: One = fish[k]; var g: One = fish[k - 1] if _rng.randf() < 0.7 or k == last else fish[0]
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
	if f.state == State.MEET: q = fish[last].pos + side * -0.17 - way * 0.05 + Vector3.UP * 0.05 if _guest() else mid + way * minf(0.70 if lead >= 0.35 else 0.42, maxf(to.length() - 0.50, 0.25)) + Vector3.UP * 0.12
	elif f.state == State.PEEK: q = mid.lerp(q, 0.55) + Vector3.UP * 0.06
	var out: Vector3 = q - mid; q = mid + out.limit_length(float(p.leash)); q.y = maxf(q.y, mid.y + 0.04); return q

## Which way the eggs' place faces: away from the anemone, as the side of its stone does; `face`, set from outside, for a wall behind it.
var face := Vector3.ZERO
func faces() -> Vector3: return _flat(eggs - mid) if face == Vector3.ZERO else _flat(face)
## Where each parent stands at the eggs: father before them, mother beside him.
## (before a wall they stand a hand farther off: their noses went into the eggs, 27 Dec)
func _side(f: One) -> Vector3: var o := faces(); return eggs + o * ((0.05 if f.i == 1 else 0.09) + (0.045 if face != Vector3.ZERO else 0.0)) + Vector3.UP * (0.05 if f.i == 1 else 0.09) + o.cross(Vector3.UP) * (0.0 if f.i == 1 else 0.13)

func _swim(f: One, dt: float) -> void:
	var goal := f.pos; var top := 0.26 * Nature.pace_k(f.lively); var push := 1.1; var k := 1.8; var see := -flow
	match f.state:
		State.HANG: goal = _station(f) if f.speck == Vector3.INF else f.speck - f.face * f.len * 0.45; see = f.speck - f.pos if f.speck != Vector3.INF else -flow
		State.NEST, State.HIDE:
			var a := t * 0.5 + f.ph; goal = f.nest + Vector3(sin(a) * 0.03, 0.012 * sin(1.7 * a), cos(a) * 0.03); see = Vector3(cos(0.31 * t + f.ph), 0, sin(0.31 * t + f.ph))
			if f.state == State.HIDE and f.quiet < 2.0: top = 1.7; push = 16.0; k = 6.0
			elif f.state == State.NEST and f.pos.distance_to(goal) < 0.05 and f.again > 0.5: f.again = 0.0; _feel(f, "rest", 0.5, Vector3.ZERO)
		State.BED:
			var a := t * 0.7 + f.ph; goal = f.nest + Vector3(sin(a) * 0.02, -0.035, cos(1.3 * a) * 0.02); see = Vector3(cos(f.az2), 0.15 * sin(a), sin(f.az2)); var w := f.t - f.again
			if f.pos.distance_to(goal) > 0.12: see = goal - f.pos
			elif w < 1.6: goal += Vector3(cos(f.az2), 0, sin(f.az2)) * 0.035 * sin(w * 9.0) * (1.0 - w / 1.6)      # it wriggles as it turns
		State.FAN:
			goal = _side(f); see = eggs - f.pos; var b := f.again if f.i == 1 else fmod(t + 2.0, BEAT_S)
			if f.pos.distance_to(goal) < 0.1 and b < 2.6: goal += see.normalized() * 0.03 * sin(b * 11.0); push = 3.0; k = 5.0
		State.EGGS: goal = _side(f) + Vector3(0.02 * sin(1.1 * t), 0.02 * sin(0.7 * t), 0.02 * cos(0.9 * t)); see = eggs - f.pos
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
	if face != Vector3.ZERO: rim = eggs + faces() * 0.09      # a wall: straight before them
	var down: bool = f.state == State.EGGS or f.state == State.FAN
	if f.i < 2 and (down or low) and Vector2(goal.x - f.pos.x, goal.z - f.pos.z).length() > (0.09 if f.i == 1 else 0.17) and f.pos.distance_to(rim) > 0.07 and (low or not f.past): goal = rim
	f.past = down and (f.past or f.pos.distance_to(rim) < 0.09)
	var want := ((goal - f.pos) * k).limit_length(top)
	for g in fish:                                  # room between them
		if g == f: continue
		var off: Vector3 = f.pos - g.pos; var room: float = 0.65 * (f.len + g.len); var o := off.length()
		if o < room and o > 1e-4: want += off / o * maxf(0.5, 0.6 * f.vel.length()) * 1.6 * (1.0 - o / room) * (1.0 if g.len > f.len else 0.4)
	f.vel += (want - f.vel).limit_length(push * dt); f.pos += f.vel * dt
	if room.is_valid():                             # it swims along the wood, not into it
		var off: Vector3 = room.call(f.pos); var o := off.length()
		if o > 1e-5: var n := off / o; f.pos += n * minf(o, 1.0 * dt); f.vel -= n * minf(f.vel.dot(n), 0.0)
	for g in fish:                                  # and never through one another: the smaller one gives
		var off: Vector3 = f.pos - g.pos; var least: float = 0.56 * maxf(f.len, g.len)
		if f.i > g.i and off.length() < least: f.pos += off.normalized() * minf(least - off.length(), 0.6 * dt)
	# it looks where it swims when it swims, and at what it is about when it hangs
	var sp := f.vel.length(); var about: bool = f.state in [State.CHASE, State.MEET, State.FAN] and (f.state != State.FAN or f.pos.distance_to(goal) < 0.12) or f.state == State.GIVE and f.t < 1.4 or f.again > 0.0 and f.state in [State.PEEK, State.GREET]; var w := 0.0 if about else smoothstep(0.06, 0.16, sp)
	var to := see.normalized().lerp(f.vel / maxf(sp, 1e-4), w); to.y = clampf(to.y, -0.7, 0.7)
	if to.length() > 0.05: f.face = f.face.slerp(to.normalized(), 1.0 - exp(-(9.0 if push > 5.0 else 4.0) * dt)) if f.face.dot(to.normalized()) > -0.98 else f.face.rotated(Vector3.UP, 0.1)

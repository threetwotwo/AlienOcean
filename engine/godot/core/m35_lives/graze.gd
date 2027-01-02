## M35 Lives, the grazers 0.4.1 (ecosystem thread, 27 Dec 2026): a small school that lives off the thin growth on sunlit stones (convict surgeonfish). Nobody leads it. Each fish knows:
##   the stone     where on it something is left to pick; it tips its head down there, takes a few bites and goes to the next place near by
##   its fill      a place it has picked is bare for a while; when little is left round it, it would rather be elsewhere
##   the others    it sees them leave: once a few have gone the rest follow, each a moment later (a quorum), and it does not pick where another picks
##   its safety    now and then it lifts its head and looks round; reach() of core/m08_wary says how near she may come. Calm, they make room and graze on round her; a rush sends them off, and a fright runs from fish to fish
##   the dark      it rests low over its stone and does not eat
##   the moment    where a level names one (cross), the first time she comes swimming calmly toward it they move on just then, to the stone across her way. It is the move they make anyway, once; after that, and for one who rushes, only the above holds
## Weight: they think in turns, more often when she is near (stride()); a fright is thought at once. Between its turns a fish glides from its last place to the next, and one that stands at its bite is not moved at all, only nods.
## Real and ours: sandboxes/grey_graze/PASS.md. `feels`: [i, "bite" | "fright" | "her", strength, where] as in family.gd. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {GO, NEAR, PECK, LOOK, FLEE, REST}
const DOING := ["moving on with the others", "looking for a bite", "grazing", "looking round", "fled", "resting close to the stone"]
const DEF := {"fid_m": 1.5, "calm_v": 1.5, "still_k": 0.3, "rush_k": 2.4, "trust_k": 0.35, "trust_s": 40.0, "notice_m": 6.0, "trust_loss": 0.45, "sees_m": 8.0, "len": 0.17, "cruise": 0.62, "hop_v": 0.42,
	"bite_s": 0.55, "bites": [3, 8], "eats": 0.11, "regrow_s": 260.0, "leave_at": 0.42, "stay_s": 20.0, "quorum": 0.15, "nose": 0.86}
const MOUTH := 0.47                              # its mouth is so far before its middle (body lengths)
const ROOM := 1.15                               # they choose their next bite so that no body hangs nearer than this to another (body lengths)
const HEAD_IN := 0.12                            # s before the teeth meet the stone that the mouth begins to close

class One:
	extends RefCounted
	var i := 0; var len := 0.17; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new()
	var patch := 0; var spot = null; var by_way := Vector3.INF; var long_way := false; var mid := Vector3.ZERO; var left := 0; var bites := 0; var beat := 0.0; var bit := false; var here := 0.0; var looks := 0.0; var wait := -1.0; var next := -1; var push := 0.0; var ph := 0.0; var sees := false; var dir := Vector3.RIGHT; var look_s := 1.5; var gave := 0.0; var fix := Vector3.ZERO; var from := -1; var nigh := PackedInt32Array(); var far := 1e6
	var glide = Turns.new(); var last := 0.0; var slow := 0.0; var nigh_s := 0.0; var owed := 0.0; var fw := Vector3.RIGHT      # between its turns: how it glides (without the nod), when its last one was
	var bold := 0.5; var lively := 0.5; var curious := 0.5

## Heights asked of the world once and kept: `ask` (x, z) -> y at the corners of a net, laid as they come by; a square's four corners are kept together, so a look is one look into the list.
class Ground:
	extends RefCounted
	const AROUND := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	var ask: Callable; var kept := {}; var asked := 0; var cell := 0.12; var _squares := {}
	func _init(ask_: Callable, cell_ := 0.12) -> void: ask = ask_; cell = cell_
	func _corner(i: int, j: int) -> float:
		var k := i * 100003 + j; var y = kept.get(k)
		if y == null:                              # the highest thing round the corner: a thin coral between two corners is not missed
			var r := cell * 0.41667; y = float(ask.call(i * cell, j * cell)); for o in AROUND: y = maxf(y, float(ask.call(i * cell + o.x * r, j * cell + o.y * r)))
			kept[k] = y; asked += 1
		return y
	func y(x: float, z: float) -> float:
		var a := x / cell; var b := z / cell; var i := floori(a); var j := floori(b); var k := i * 100003 + j; var q = _squares.get(k)
		if q == null: q = Vector4(_corner(i, j), _corner(i + 1, j), _corner(i, j + 1), _corner(i + 1, j + 1)); _squares[k] = q
		var h: Vector4 = q; a -= i; b -= j; var u := h.x + (h.y - h.x) * a; return u + (h.z + (h.w - h.z) * a - u) * b

var p := {}; var fish: Array = []; var patches: Array = []      # patches: [{c, r, spots: [{p, n, food, by}]}]
var trust := 0.0; var t := 0.0; var night := 0.0; var events: Array = []; var feels: Array = []; var hunger := 1.0
var floor_y := func(_x: float, _z: float) -> float: return -1e6
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
var cross := {}                                  # {at: Vector3 on her way, ends: [a stone on this side, one on that], ahead: s before her that the middle of them passes; less if she comes slowly}; emptied once they are over
var top_y := 1e6                                 # the water's surface
var _rng := RandomNumberGenerator.new(); var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _turn := 0; var _was := Vector3.INF; var _way := Vector3.ZERO; var _at := PackedVector3Array(); var _n := 0

## places: [{c: Vector3, r: m, spots: [[point, normal], ...]}]
func setup(places: Array, n: int, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; var g := Nature.group(seed_, n, p.get("named", {}))
	for q in places:
		var one := {"c": q.c, "r": float(q.r), "spots": []}
		for s in q.spots: one.spots.append({"p": s[0], "n": s[1], "food": _rng.randf_range(0.75, 1.0), "at": 0.0, "by": -1})
		patches.append(one)
	var first := int(p.get("first", 0)) % patches.size(); var c: Vector3 = patches[first].c
	for i in n:
		var f := One.new(); f.i = i; f.bold = g.bold[i]; f.lively = g.lively[i]; f.curious = g.curious[i]; f.len = float(p.len) * _rng.randf_range(0.88, 1.1); f.ph = _rng.randf() * TAU; f.patch = first; f.looks = _rng.randf_range(2.0, 12.0)
		var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * float(patches[first].r); f.dir = Vector3(cos(f.ph), 0, sin(f.ph)); f.here = _rng.randf_range(0.0, 6.0)
		f.body.half = 0.045; f.body.gap = 0.10; f.body.turn = 3.4; f.body.arrive = 5.0; f.body.trail_len = 0.1; f.body.place(c + Vector3(cos(a) * r, 0.25 + 0.03 * i, sin(a) * r), f.dir); f.pos = f.body.pos; f.fw = f.body.fwd(); f.face = f.fw; f.glide.place(f.pos, f.fw); fish.append(f)

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
func _to(f: One, s: int) -> void:
	if s != State.NEAR and s != State.PECK and f.spot != null: f.spot.by = -1; f.spot = null
	if f.state == State.GO and s != State.GO: f.by_way = Vector3.INF; f.long_way = false
	f.state = s; f.t = 0.0
func _feel(f: One, why: String, k: float, at := Vector3.ZERO) -> void: feels.append([f.i, why, k, at])
var _reach := 0.0                                # what is the same for all of them, once a step
func reach_of(f: One) -> float: return _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious)
func food(s: Dictionary) -> float: return minf(1.0, float(s.food) + (t - float(s.at)) / float(p.regrow_s))

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _way = (her - _was) / dt if _was.is_finite() and her.distance_to(_was) < 1.0 else Vector3.ZERO; _was = her; _her = her; _her_v = her_v; _reach = Wariness.reach(her_v, 0.0, p) * lerpf(1.0, float(p.trust_k), trust)
	# one of them in turn makes sure whether it sees her
	if _n % 2 == 0: _turn = (_turn + 1) % fish.size(); var w: One = fish[_turn]; w.sees = w.pos.distance_to(her) < float(p.sees_m) and clear.call(w.pos, her)
	var frights := 0; var n := maxi(roundi(turn_s() / dt), 1); var due: Array = []; var k := (n - _n % n) % n; _at.resize(fish.size())
	while k < fish.size(): due.append(fish[k]); k += n
	if not _hot.is_empty():                      # frightened, or about to be: at once and at every step
		for f: One in _hot: if (_n + f.i) % n != 0: due.append(f)
		_hot = _hot.filter(func(f): return f.push > 0.0 or f.state == State.FLEE and f.quiet < 1.5)
	for f: One in due:
		var owed := t - f.last; f.last = t; f.owed = owed; f.t += owed; f.here += owed; f.quiet += owed; f.looks -= owed; f.slow += owed; f.nigh_s -= owed; f.far = f.pos.distance_to(her); _at[f.i] = f.pos
		frights += int(_mind(f, owed))
	_since += dt
	if _since > 0.19:
		var near := false; _nearest = INF
		for f: One in fish: _nearest = minf(_nearest, f.far); near = near or f.sees and f.far < float(p.notice_m)
		trust = Wariness.company(trust, _nearest, her_v, 0.0, _since, p) if near else maxf(trust - _since / 400.0, 0.0); _since = 0.0
	if not cross.is_empty() and _n % 6 == 0: _cross()
	if frights > 0: trust = maxf(trust - float(p.trust_loss) * minf(1.0, 0.25 * frights), 0.0)
	for f: One in due: _swim(f, f.owed, (1 if f.state == State.FLEE and f.quiet < 1.5 else ceili(n * 0.5) if f.state == State.PECK else n) * dt)
	var nod := close_up or _nearest < NODS_M                             # on from its last place to its next; and the nod of its bites, where it can be seen
	for f: One in fish:
		if f.glide.on(dt): f.pos = f.glide.at; f.face = f.glide.face
		elif not nod or f.state != State.PECK: continue
		if nod and f.state == State.PECK: f.pos = f.glide.at + f.face * (-0.16 * f.len * pow(cos(PI * (f.beat + (t - f.last) / _bite_s(f))), 2.0) * smoothstep(0.0, 0.25, f.t + t - f.last))

## How often each has its turn (s): she is near, or a camera is (close_up); else they are small in her view.
var _since := 0.0; var _nearest := 0.0; var _hot: Array = []; var close_up := false
func turn_s() -> float: return 0.067 if close_up or _nearest < 3.0 else (0.134 if _nearest < 6.0 else 0.2)
const NODS_M := 10.0                              # farther than this nobody sees a hand-long fish nod
func _bite_s(f: One) -> float: return float(p.bite_s) * (1.15 - 0.3 * f.lively)

## What this one does now. true: she has frightened it.
func _mind(f: One, dt: float) -> bool:
	var d := f.far; var knows := f.sees or d < 0.8; var r := reach_of(f) if knows else 0.0      # (that near it feels the water move)
	if f.push > 0.0:                             # a neighbour has started: a moment later so does it
		f.push -= dt
		if f.push <= 0.0 and f.state != State.FLEE: _flee(f, 0.7); return false
	if knows and d < r and _her_v > float(p.calm_v) and f.state != State.FLEE: _flee(f, 1.0); _say(f.i, "fright"); return true
	if f.state == State.FLEE:
		if f.quiet > 1.6 and (f.pos.distance_to(patches[f.patch].c) < float(patches[f.patch].r) + 0.5 and f.quiet > 3.5 + 5.0 * (1.0 - f.bold) or f.quiet > 14.0): f.here = 0.0; _to(f, State.LOOK); f.look_s = _rng.randf_range(0.6, 2.4)
		return false
	if night > 0.55 and f.state != State.REST and f.state != State.GO: _to(f, State.REST); f.dir = f.face; return false
	var too_near := knows and d < r * 1.1
	match f.state:
		State.REST:
			if night < 0.45 - 0.2 * f.lively: _to(f, State.LOOK)
		State.GO:
			var q: Dictionary = patches[f.patch]; var o: Vector3 = f.pos - q.c; o.y = 0.0
			if o.length() < float(q.r) * (0.35 + 0.6 * fposmod(f.ph, 1.0)): f.here = 0.0; f.wait = -1.0; f.gave = 0.0; _pick(f)
			elif f.t > 45.0: _pick(f)
			elif f.t > 3.5 and f.slow > 0.19:      # nobody comes along: back to the others
				var with := -1; var home := f.patch
				for g: One in fish: if g.patch == home: with += 1
				if with < maxi(2, ceili(float(p.quorum) * fish.size())):
					var most := {}; for g: One in fish: most[g.patch] = most.get(g.patch, 0) + 1
					for k in most: if most[k] > most.get(home, 0): home = k
					if home != f.patch: f.patch = home; f.t = 0.0; _say(f.i, "back")
		State.LOOK:
			if f.t > f.look_s: _move_on(f)
		State.NEAR:
			if f.spot == null or too_near and _her.distance_to(f.spot.p) < r * 0.9 or f.t > 3.5: _move_on(f)
			elif _mouth(f).distance_to(f.spot.p) < 0.025 and -f.fw.dot(f.spot.n) > 0.70: _to(f, State.PECK); f.left = _rng.randi_range(int(p.bites[0]), int(p.bites[1])); f.beat = 0.0; f.bit = false; f.fix = Vector3.ZERO
		State.PECK:
			if _mouth(f).distance_to(f.spot.p) > 0.035 or -f.fw.dot(f.spot.n) < 0.55: _to(f, State.NEAR); return false      # it has been pushed off
			f.beat += dt / _bite_s(f)
			if not f.bit and f.beat > 0.5 - HEAD_IN / float(p.bite_s): f.bit = true; f.bites += 1; f.spot.food = maxf(food(f.spot) - float(p.eats), 0.0); f.spot.at = t; _feel(f, "bite", _rng.randf_range(0.55, 0.9), f.spot.p)
			if f.beat >= 1.0:
				f.beat -= 1.0; f.bit = false; f.left -= 1
				if f.left <= 0 or food(f.spot) < 0.2 or too_near: _move_on(f)
	if f.slow > 0.19: _leave(f, f.slow, too_near); f.slow = 0.0
	return false

## The next thing after a few bites or a look round.
func _move_on(f: One) -> void:
	if f.looks < 0.0 and f.state != State.LOOK: f.looks = _rng.randf_range(5.0, 15.0) * Nature.rest_k(f.lively); f.look_s = _rng.randf_range(1.0, 3.2); _to(f, State.LOOK); f.dir = f.face.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)); return
	_pick(f)

func _pick(f: One) -> void:
	var best = null; var most := -1e9; var q: Dictionary = patches[f.patch]; var fw := f.face; fw.y = 0.0; var r := reach_of(f) * 1.15; var knows := f.sees or f.pos.distance_to(_her) < 0.8; var sum := 0.0; var n := 0
	var full := PackedVector3Array(); var room := ROOM * float(p.len); room *= room; var back := MOUTH * float(p.len)      # where the others' bodies hang: two mouths a length apart may still have their bodies in one place
	for g: One in fish: if g != f and g.patch == f.patch: full.append(g.mid if g.spot != null and g.state == State.NEAR else g.pos)
	for s in q.spots:
		var o: Vector3 = s.p - f.pos; var d := Vector2(o.x, o.z).length()
		if d < 1.1: sum += food(s); n += 1
		if s.by >= 0 and s.by != f.i or f.spot == s: continue
		if knows and _her.distance_to(s.p) < r: continue
		var here := food(s); var k := here * 1.6 - absf(d - 0.18) * 1.1 + 0.35 * fw.dot(o) / maxf(d, 0.05) + _rng.randf() * 0.35 - (2.0 if here < 0.3 else 0.0)
		if k < most: continue
		var mid := _hang(s, o / d if d > 0.10 else fw, back)
		for g in full:
			if g.distance_squared_to(mid) < room: k -= 3.0; break
			var go := mid - f.pos; var u := clampf((g - f.pos).dot(go) / maxf(go.length_squared(), 1e-4), 0.0, 1.0)      # and not through the middle of another on the way there
			if u > 0.0 and g.distance_squared_to(f.pos + go * u) < room * 0.6: k -= 0.8
		if k > most: most = k; best = s
	f.gave = 1.0 - (sum / n if n > 0 else 0.0)
	if best == null or most < -1.5: _to(f, State.LOOK); f.look_s = _rng.randf_range(0.8, 2.0); f.gave = 1.0; return
	_to(f, State.NEAR); f.spot = best; best.by = f.i
	var o: Vector3 = best.p - f.pos; o.y = 0.0; f.dir = o.normalized() if o.length() > 0.10 else fw.rotated(Vector3.UP, _rng.randf_range(-0.8, 0.8)).normalized(); f.mid = _hang(best, f.dir, back)

## Where the middle of a body hangs that bites there and looks along `way`.
func _hang(s: Dictionary, way: Vector3, back: float) -> Vector3: return s.p - Vector3(way.x, 0.0, way.z) * back * 0.65 + Vector3.UP * back * 0.75

## Would it rather be elsewhere, and have enough of the others gone?
func _leave(f: One, dt: float, too_near: bool) -> void:
	if f.state in [State.GO, State.FLEE, State.REST] or patches.size() < 2: return
	if f.wait > 0.0:
		f.wait -= dt
		if f.wait <= 0.0: f.from = f.patch; f.patch = f.next; _to(f, State.GO); _say(f.i, "go %d" % f.patch)
		return
	var gone := {}; var others := 0; var mine := 0; var here := f.patch      # who is on the way elsewhere now, and who grazes where
	for g: One in fish:
		if g.patch == here: mine += int(g != f)
		elif g.from == here and (g.state == State.GO or g.here < 8.0) and g.pos.distance_to(f.pos) < 9.0: gone[g.patch] = gone.get(g.patch, 0) + 1; others = maxi(others, gone[g.patch])
	if f.here > 6.0 and _rng.randf() < dt * (0.3 if mine > 3 else 0.9):       # the school has come apart: back to the larger part
		var there := {}; for g: One in fish: if g.patch != here: there[g.patch] = there.get(g.patch, 0) + 1
		for k in there: if there[k] > mine: f.next = k; f.wait = 0.05; return
	if others >= maxi(2, ceili(float(p.quorum) * fish.size())):
		for k in gone: if gone[k] == others: f.next = k
		f.wait = _rng.randf_range(0.2, 2.6) * Nature.rest_k(f.lively); return
	var had := f.here > float(p.stay_s) * (0.8 + 0.5 * f.ph / TAU) and 1.0 - f.gave < float(p.leave_at) or f.here > float(p.stay_s) * 3.2 or too_near and f.gave >= 1.0 and f.here > 4.0
	if not had or _rng.randf() > dt * 0.5 * (0.5 + f.bold) * (1.0 + 4.0 * others): return
	# the first to go: where a few have already gone, else a stone not far off with something on it, away from her
	var best := -1; var most := -1e9
	if others > 0: for k in gone: if gone[k] == others: best = k
	if best < 0:
		for k in patches.size():
			if k == f.patch or not way_free(f.pos, patches[k].c): continue
			var sum := 0.0; for s in patches[k].spots: sum += food(s)
			var v := 2.2 * sum / maxi(patches[k].spots.size(), 1) - 0.12 * f.pos.distance_to(patches[k].c) + 0.3 * _rng.randf() - (1.5 if f.sees and patches[k].c.distance_to(_her) < reach_of(f) + float(patches[k].r) else 0.0)
			if v > most: most = v; best = k
	if best >= 0: f.next = best; f.wait = 0.05

## She comes toward the place where their way crosses hers: they set off so that the middle of them is there `ahead` seconds before her, and hurry or take their time as she does. One who hangs about, turns off or rushes sets nothing off.
const CROSS_K := 1.8                             # over open sand they hurry up to so much, if she comes fast; else they go at their usual pace
const START_S := 2.6                              # until they are all under way, and the slope down to the sand
const BERTH := Vector2(2.0, 2.6)                   # m they keep from her way as they cross it: from one who comes at 1.2 m/s or slower, from one at 1.6 m/s or faster (a slow body is no threat, and from close she reads their stripes)
const CROSS_V := 2.8                             # m/s: faster than this she rushes
const EASE := 0.5                                 # and so much of `ahead` they keep before the slow one
const CROSS_SLOW := 0.6                          # and as little as this of their cruising pace, when she comes slower than she first did (1.0 until 2 Jan: they were over before she could see their stripes)
static func _wide(v: float) -> float: return smoothstep(1.2, 1.6, v)      # 0 slow, 1 not
func _cross() -> void:
	var at: Vector3 = cross.at; var to_her := Vector2(at.x - _her.x, at.z - _her.z); var d := to_her.length(); var v := Vector2(_way.x, _way.z).dot(to_her / maxf(d, 0.01)); _near_v = lerpf(_near_v, v, 0.25); var ahead := float(cross.get("ahead", 2.0)) * lerpf(EASE, 1.0, _wide(_near_v)) * maxf(_near_v, 0.0)
	var mid := Vector3.ZERO; for f: One in fish: mid += f.pos / fish.size()
	if cross.get("on", false):                    # under way: she may come faster or slower than when they left
		if not fish.any(func(f): return f.by_way.is_finite()): cross = {}; return
		if _her_v > CROSS_V:                      # she rushes after all: whoever is still on this side turns back, and there may be another time
			for f: One in fish: if f.by_way.is_finite(): f.by_way = Vector3.INF; f.long_way = false; f.patch = f.from if f.from >= 0 else f.patch; f.t = 0.0
			_say(-1, "back"); cross.on = false; return
		_pace = lerpf(_pace, clampf(mid.distance_to(at) / float(p.cruise) / maxf((d - ahead) / maxf(_near_v, 0.1), 0.1), CROSS_SLOW, CROSS_K), 0.3); return
	if d < ahead or d > 40.0 or _near_v < 0.4 or _her_v > CROSS_V or night > 0.4: return
	var swim := mid.distance_to(at) / float(p.cruise); var left := (d - ahead) / _near_v - START_S
	if left > swim: return
	_pace = clampf(swim / maxf(left, 0.1), 1.0, CROSS_K)
	var goal := -1; var most := -1.0
	for k in cross.ends: var q: float = patches[int(k)].c.distance_to(mid); if q > most: most = q; goal = int(k)
	for f: One in fish:
		if f.state == State.FLEE or f.state == State.REST: continue
		f.next = goal; f.wait = _rng.randf_range(0.05, 1.2); f.long_way = true; f.by_way = at + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.15, 0.30), _rng.randf_range(-0.7, 0.7))
		if f.state == State.GO: f.from = f.patch; f.patch = goal; f.t = 0.0      # it was on its way already: this way, then
	_say(-1, "cross %d" % goal); cross = cross.duplicate(); cross.on = true
var _near_v := 0.0; var _pace := 1.0

## Is there water enough over everything on the way.
func way_free(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.4)
	for k in n + 1:
		var q := a.lerp(b, float(k) / maxf(n, 1)); if float(floor_y.call(q.x, q.z)) > top_y - 0.22: return false
	return true

func _flee(f: One, k: float) -> void:
	f.quiet = 0.0; f.push = 0.0; f.wait = -1.0; if not _hot.has(f): _hot.append(f)
	_to(f, State.FLEE); _feel(f, "fright", k, _her); var away := f.pos - _her; away.y = 0.0; away = away.normalized() if away.length() > 0.05 else f.face
	var w := Vector3(_way.x, 0, _way.z)
	if w.length() > 0.8:                         # out of her way, not along it
		w = w.normalized(); var side := away - w * away.dot(w); away = ((side.normalized() if side.length() > 0.02 else w.cross(Vector3.UP) * (1.0 if f.i % 2 else -1.0)) + w * 0.45).normalized()
	f.dir = away.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)); var best := f.patch; var most := -1e9
	for q in patches.size():                      # to the stone that lies farthest from her way, where others already go
		var o: Vector3 = patches[q].c - f.pos; o.y = 0.0; var v := away.dot(o.normalized()) * 2.0 - 0.10 * o.length() + minf(patches[q].c.distance_to(_her), 6.0) * 0.4
		for g: One in fish: if g != f and g.state == State.FLEE and g.patch == q: v += 0.15
		if way_free(f.pos, patches[q].c) and v > most: most = v; best = q
	f.patch = best
	for g: One in fish: if g != f and g.state != State.FLEE and g.push <= 0.0 and g.pos.distance_to(f.pos) < 1.3: g.push = 0.07 + _rng.randf() * 0.10; _hot.append(g)

static var _none := func(_x: float, _z: float) -> float: return -1e6      # at a bite its place is exact: no floor to feel for
func _mouth(f: One) -> Vector3: return f.body.pos + f.fw * (MOUTH * f.len)

func _crowded(f: One) -> bool:
	var room := 0.75 * float(p.len); room *= room
	for j in f.nigh: if f.glide.b.distance_squared_to(_at[j]) < room: return true
	return false

## How it holds its nose over a place whose face leans: so many radians below that face, seen along the way it looks.
func _tip(f: One, s: Dictionary) -> float:
	var h := Vector3(-sin(f.body.yaw), 0, -cos(f.body.yaw)); var n: Vector3 = s.n; return clampf(atan(-n.dot(h) / maxf(n.y, 0.2)) - float(p.nose), -1.35, -0.25)

func _swim(f: One, dt: float, until: float) -> void:
	if f.state == State.PECK and f.t > 0.5 and f.far > 1.6 and -f.fw.dot(f.spot.n) > 0.70 and not _crowded(f): return      # it stands at its bite
	var goal := f.pos; var v := 0.25; var face := Vector3.ZERO; var nose := 0.0; var hurry := false; var fl := floor_y; var q: Dictionary = patches[f.patch]; var wob := Vector3(sin(0.7 * t + f.ph), 0.5 * sin(0.9 * t + 2.0 * f.ph), cos(0.6 * t + f.ph))
	match f.state:
		State.GO:
			var under := float(fl.call(f.pos.x, f.pos.z))
			if f.by_way.is_finite() and Vector2(f.by_way.x - f.pos.x, f.by_way.z - f.pos.z).length() < 0.8: f.by_way = Vector3.INF
			var a := f.ph * 3.0; var at: Vector3 = q.c + Vector3(cos(a), 0, sin(a)) * float(q.r) * 0.5; var o := at - f.pos; var far := Vector2(o.x, o.z).length()
			goal = f.pos + Vector3(o.x, 0, o.z).normalized() * minf(far, 1.0); goal.y = maxf(maxf(float(fl.call(goal.x, goal.z)), under) + 0.22 + 0.20 * (0.5 + 0.5 * sin(f.ph * 5.0)), lerpf(at.y, f.pos.y, 0.9)) + 0.03 * wob.y
			v = float(p.cruise) * Nature.pace_k(f.lively) * (1.0 + 0.12 * sin(0.8 * t + f.ph))
			if f.by_way.is_finite(): goal = f.pos + (f.by_way - f.pos).limit_length(1.0) + 0.05 * wob; goal.y = maxf(goal.y, maxf(float(fl.call(goal.x, goal.z)), under) + 0.2)
			if f.long_way: v = float(p.cruise) * _pace * lerpf(1.0, Nature.pace_k(f.lively), 0.3)      # out there they keep together: the slow ones hurry
			if f.long_way:                         # it gives her room: ahead of her they bend on forward and hurry across, beside her they stay on their side
				var berth := lerpf(BERTH.x, BERTH.y, _wide(_way.length())); var by := Geometry3D.get_closest_point_to_segment(f.pos, _her, _her + _way * 1.5); var off := f.pos - by; off.y = 0.0; var k := clampf((berth - off.length()) / berth, 0.0, 1.0)
				if k > 0.0:
					var w := Vector3(_way.x, 0, _way.z); var side := f.pos - _her; side.y = 0.0
					var before := side.dot(w.normalized()); side -= w.normalized() * before
					goal += (w.normalized() if before > 0.8 else side.normalized() * 2.0) * k * 1.5; v *= 1.0 + 0.8 * k
		State.LOOK:
			goal = f.pos; var o := goal - (q.c as Vector3); goal.y = maxf(float(floor_y.call(goal.x, goal.z)) + 0.14, f.pos.y) if f.t > 0.4 else f.pos.y + 0.05; goal += wob * 0.02; if o.length() > float(q.r) + 0.6: goal -= o.normalized() * 0.2
			face = f.dir; v = 0.12
		State.REST: goal = Vector3(f.pos.x, float(floor_y.call(f.pos.x, f.pos.z)) + 0.07, f.pos.z); face = f.dir; v = 0.08
		State.FLEE:
			hurry = f.quiet < 0.55; goal = f.pos + f.dir * 1.6 + Vector3.UP * 0.15 if f.quiet < 0.9 else q.c + Vector3(cos(f.ph), 0.0, sin(f.ph)) * float(q.r) * 0.6 + Vector3.UP * (0.30 + 0.02 * f.i); v = 2.4 if hurry else (1.3 if f.quiet < 4.0 else 0.5)
		State.NEAR, State.PECK:
			var s: Dictionary = f.spot; var o: Vector3 = s.p - _mouth(f); var tip := _tip(f, s); var near := o.length(); var h := Vector3(-sin(f.body.yaw), 0, -cos(f.body.yaw))
			if near < 0.20 or f.state == State.PECK: nose = tip
			var fw := h * cos(tip) + Vector3.UP * sin(tip); goal = s.p + s.n * 0.004 - fw * MOUTH * f.len; face = f.dir; v = float(p.hop_v) * Nature.pace_k(f.lively)
			if near > 0.12: goal += s.n * minf(near - 0.12, 0.10) * 0.6      # it comes down on it from above
			var sp: Vector3 = s.p; var sn: Vector3 = s.n; fl = _none if f.state == State.PECK else func(x: float, z: float) -> float: return float(floor_y.call(x, z)) if absf(x - sp.x) + absf(z - sp.z) > 0.16 else minf(sp.y - (sn.x * (x - sp.x) + sn.z * (z - sp.z)) / maxf(sn.y, 0.3), sp.y + 0.3) - 0.005
	# room: her, and the others
	var o_ := f.pos - _her
	if o_.length() < 1.6 and f.state != State.FLEE:
		var most := maxf(0.5, reach_of(f) * 0.8)
		if o_.length() < most: goal += Vector3(o_.x, maxf(o_.y, 0.0), o_.z).normalized() * (most - o_.length()) * 1.5; v = maxf(v, 0.5)
		if o_.length() < 0.6: goal = f.pos + Vector3(o_.x, 0.0, o_.z).normalized() * 0.8 + Vector3.UP * 0.05; v = maxf(0.8, _her_v * 1.3)
	var room := (0.75 if f.state == State.PECK else 1.0 if f.state == State.NEAR else 1.4) * float(p.len)
	var me := f.pos
	if f.nigh_s <= 0.0:
		f.nigh_s = 0.2
		f.nigh.clear(); for j in _at.size(): if j != f.i and me.distance_squared_to(_at[j]) < 0.32: f.nigh.append(j)
	for j in f.nigh:
		var o := me - _at[j]
		if absf(o.x) > room or absf(o.z) > room: continue
		var l := o.length()
		if l < room and l > 1e-4: goal += Vector3(o.x, maxf(o.y, 0.0), o.z) / l * (room - l) * (0.25 if f.state == State.PECK else 2.5 if f.state == State.NEAR else 4.0 if f.state == State.GO else 1.0)
	goal.y = minf(goal.y, top_y - 0.1)
	f.body.gap = 0.0 if nose != 0.0 else 0.10; f.body.step(dt, goal, v, fl, [], face, nose, hurry)
	f.fw = f.body.fwd()
	if f.state == State.PECK: f.fix = f.fix.lerp((f.spot.p - _mouth(f)).limit_length(0.04), 1.0 - exp(-25.0 * dt)); f.vel = Vector3.ZERO; f.glide.to(f.body.pos + f.fix, f.fw, f.vel, dt, until)      # its lips are where it bites, to the millimetre
	else: f.vel = f.body.vel; f.glide.to(f.body.pos, f.fw, f.vel, dt, until)

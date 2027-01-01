## M35 Lives, the couple 0.1.0 (ecosystem thread, 27 Dec 2026): two fish that belong together and work their way along a rock face (Moorish idols).
##   the cracks    one picks in a crack, the other passes it to the next: turn about, never both by the clock
##   the blue      every few cracks they swim out before the face and hang there side by side, then go on; at the face's end they turn back
##   each other    who is ahead waits for who is behind
##   a newcomer    whom they have not seen for a while brings both out before the rock to look; the more curious one swims up to her, its mate follows later and half as far
##   her           a calm visitor may watch: they show her their sides and drift on along the face when she is close; a rush sends both behind the shoulder, and they come back together
## Real and ours: sandboxes/grey_idols/PASS.md. `feels` as in family.gd. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {GO, PICK, WAIT, OUT, FLEE, HIDE, HELD, SEEK}      # HELD, SEEK: she has shut one of them in; the other looks for it
const VISIT := 14.0      # s: one swims up to her, looks, and both are back before the rock
const DOING := ["swimming on to the next crack", "picking in a crack", "waiting for its mate", "hanging side by side before the rock", "off behind the shoulder", "keeping behind the shoulder", "shut in", "looking for its mate"]
const DEF := {"fid_m": 2.5, "calm_v": 1.2, "still_k": 0.26, "rush_k": 2.4, "trust_k": 0.5, "trust_s": 40.0, "notice_m": 3.5, "trust_loss": 0.4, "len": 0.23, "cruise": 0.30, "off": 0.24, "blue_m": 0.65, "far_m": 1.1, "near_her": 1.5, "alone_m": 9.0, "meet_m": 9.0, "meet_s": 45.0, "hide_s": 9.0}

class One:
	extends RefCounted
	var i := 0; var len := 0.2; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new(); var glide = Turns.new()
	var spot := 0; var fed := 0.0; var side := 1.0; var turn_in := 0.0; var again := 3.0; var hold := 6.0; var peck := 0.0; var deep := 0.0; var bold := 0.5; var lively := 0.5; var curious := 0.5; var far := 1e6; var last := 0.0; var ph := 0.0; var due := 0; var react := 0.0; var least := 1e6; var path: Array = []      # path: the bends between here and where it goes

var p := {}; var fish: Array = []; var spots: Array = []; var back := Vector3.ZERO      # spots: [{p, n}] in their order along the face; back: behind the shoulder
var rounds: Array = []      # the bends on the way round to it from each crack, last from the blue; none = straight
var sky := {}      # {p, side, from}: where they hang with open water behind them, side-on to where she passes, and the cracks with free water to it; none = before the face where they are
var dir := 1; var leg := 0; var next_blue := 3; var blue := false; var blue_t := 0.0; var blue_c := 0.0; var visit := 0.0; var call := false; var blue_s := 6.0; var blue_at := Vector3.ZERO; var turns := 0; var front := 0; var mood := 1.0      # mood: how long they stay at the cracks this time along the face
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []; var night := 0.0; var floor_y := func(_x: float, _z: float) -> float: return -1e6
var solids: Array = []; var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
var way := func(_a: Vector3, _b: Vector3) -> bool: return true
var _rng := RandomNumberGenerator.new(); var _n := 0; var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _still := 0.0; var _reach := 0.0; var _away := 1e3

func setup(spots_: Array, back_: Vector3, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); spots = spots_; back = back_; _rng.seed = seed_; var g := Nature.group(seed_, 2, p.get("named", {}))
	for i in 2:
		var f := One.new(); f.i = i; f.bold = g.bold[i]; f.lively = g.lively[i]; f.curious = g.curious[i]; f.len = float(p.len) * [1.0, 0.86][i]; f.ph = _rng.randf() * TAU; f.spot = 1 - i; f.body.half = 0.06; f.body.gap = 0.0; f.body.turn = 2.4; f.body.arrive = 1.8; f.body.trail_len = 0.1; f.body.over = false
		f.body.place(_before(f.spot), _along(f.spot)); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face); f.react = _rng.randf_range(0.03, 0.22); fish.append(f)
	_to(fish[0], State.PICK); _to(fish[1], State.GO)

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what, fish[i].spot])
func _to(f: One, s: int) -> void:
	f.state = s; f.t = 0.0; _say(f.i, State.find_key(s).to_lower())
	if s == State.OUT: f.side = 1.0; f.turn_in = _rng.randf_range(4.0, 9.0)
	if s == State.WAIT: f.again = _rng.randf_range(1.5, 6.0)
	if s == State.PICK: f.hold = lerpf(2.5, 17.0, pow(_rng.randf(), 1.8)) * mood * (1.0 if fish.size() < 2 or f.fed >= fish[1 - f.i].fed else 1.35); f.peck = _rng.randf_range(0.4, 1.0); f.deep = 0.0
func _round(i: int) -> Array: return (rounds[i] as Array).duplicate() if i >= 0 and i < rounds.size() else []
func _along(i: int) -> Vector3: var a: Vector3 = spots[mini(i + 1, spots.size() - 1)].p - spots[maxi(i - 1, 0)].p; return (a - (spots[i].n as Vector3) * a.dot(spots[i].n)).normalized() * dir
func _before(i: int, off := -1.0) -> Vector3: return spots[i].p + spots[i].n * (float(p.off) if off < 0.0 else off)
func mid() -> Vector3: return (fish[0].pos + fish[1].pos) * 0.5

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _her = her; _her_v = her_v; _reach = Wariness.reach(her_v, trust, p); _still = _still + dt if her_v < 0.3 else 0.0; var scared := false; var near := 1e6
	for f in fish: f.far = f.pos.distance_to(her); near = minf(near, f.far)
	_away = 0.0 if near < float(p.meet_m) and _away < float(p.meet_s) else _away + dt if near >= float(p.meet_m) else -1.0
	if _away < 0.0: _away = 0.0; call = true; next_blue = mini(next_blue, leg); for f in fish: if f.state == State.PICK: f.hold = minf(f.hold, f.t + _rng.randf_range(0.3, 1.8))      # someone comes whom they have not seen for a while: both leave the rock and look, from the blue
	if _study > 0.0:
		_study -= dt
		if _study <= 0.0: studied = -1
	if _study > 0.0: for f in fish: if f.state == State.PICK or f.state == State.WAIT: f.hold = maxf(f.hold, f.t + 0.3)
	if blue: _hang(dt); blue_c += dt if fish.all(func(f): return f.state == State.OUT and f.pos.distance_to(blue_at) < 0.7) or blue_c > 0.0 else 0.0
	for f in fish:
		f.t += dt; f.quiet += dt
		if f.state == State.HELD: _captive(f, dt); continue
		var n := 1 if near < float(p.alone_m) or f.state == State.FLEE or f.state != State.WAIT and f.state != State.OUT or f.t < 2.5 else 4
		f.due -= 1
		if f.due <= 0:                          # never before its last stretch is swum: a new wish in the middle of it was a jerk
			f.due = n; var owed: float = t - f.last; f.last = t; scared = _mind(f, owed) or scared; _swim(f, n * dt)
		f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face
	trust = Wariness.company(trust, near, her_v, 0.0, dt, p) if near < float(p.notice_m) else maxf(trust - dt / 400.0, 0.0)
	if scared: trust = maxf(trust - float(p.trust_loss), 0.0)

## Both before the face, side by side: until they have hung there for a while.
func _hang(dt: float) -> void:
	if fish.any(func(f): return f.state != State.OUT): return
	if fish.all(func(f): return f.pos.distance_to(_place(f)) < 0.3): blue_t += dt
	if call and blue_c > 0.0 and _study <= 0.0 and (visit > 0.0 or _her.distance_to(blue_at) < 4.8): visit += dt      # the look at her begins when she is there
	if visit > VISIT: call = false; visit = 0.0
	if _study <= 0.0 and blue_t > blue_s and (not call or _her.distance_to(blue_at) > float(p.meet_m) + 1.0) or fish[0].t > 50.0 and _study <= 0.0:
		blue = false; next_blue = _rng.randi_range(2, 6 if sky.is_empty() else 4); leg = 0; var first: One = fish[0] if fish[0].fed < fish[1].fed else fish[1]; var at := first.spot; for f in fish: at = maxi(at * dir, f.spot * dir) * dir
		var a := _off(_on(at, 1), true); var b := _off(_on(at, 2), false); if b == a: b = _on(a, -1) if _on(a, -1) != a else _on(a, 1)      # never both to one crack: neither would get there
		for f in fish: f.spot = a if f == first else b; _to(f, State.GO if f == first else State.WAIT); f.hold = _rng.randf_range(0.5, 1.8)
func _on(i: int, k: int) -> int:
	i += dir * k
	if i >= 0 and i < spots.size(): return i
	return clampi(i, 0, spots.size() - 1)
## From the blue only to a crack with free water to it: the one wished for, or the nearest such.
func _off(i: int, first: bool) -> int:
	if sky.is_empty() or i in sky.from: return i
	var l: Array = sky.from.duplicate(); l.sort_custom(func(x, y): return absi(x - i) < absi(y - i)); return l[0] if first or l.size() < 2 else l[1]
func _hung() -> Vector3: return (sky.side as Vector3) * dir if not sky.is_empty() else _along(clampi(fish[0].spot, 0, spots.size() - 1))
## Where it looks out there: side-on, each turning a little by its own clock; the more curious one now and then halfway to her, the other to its mate.
func _gaze(f: One) -> Vector3:
	var a := _hung() * f.side; var h := _her - f.pos; h.y = 0.0; var o := fish[1 - f.i].pos - f.pos as Vector3; o.y = 0.0; var first: bool = f.curious >= fish[1 - f.i].curious
	var k := smoothstep(0.45, 0.8, sin((0.31 + 0.07 * f.i) * t + 1.7 * f.ph))
	if (visit > 0.0 or first) and h.length() < 8.0:      # at three quarters to her, one eye on her: nose-on this fish is only a line
		h = h.normalized(); var side := h.cross(Vector3.UP); side *= signf(side.dot(a)) if side.dot(a) != 0.0 else 1.0; a = a.slerp((side + h * 0.62).normalized(), maxf(k, smoothstep(0.0, 1.5, visit)))
	elif a.dot(o.normalized()) > -0.6: a = a.lerp(o.normalized(), 0.35 * k).normalized()
	return a.rotated(Vector3.UP, (0.16 if visit > 0.0 else 0.26) * sin((0.43 + 0.12 * f.i) * t + f.ph))
## They drift slowly round each other; the more curious one goes to have a look at her, its mate comes after it later and only half as far.
func _place(f: One) -> Vector3:
	var a := _hung(); var r := 0.55 * sin(0.23 * blue_c + fish[0].ph) + (0.0 if f.i == front else PI); var o := a * cos(r) * (0.19 + 0.05 * sin(0.37 * blue_c + f.ph)) + a.cross(Vector3.UP) * sin(r) * 0.24
	var h := _her - blue_at; var d := h.length(); var first: bool = f.curious >= fish[1 - f.i].curious; var c := visit - (0.6 if first else 2.4)
	if visit > 0.0 and _her_v < float(p.calm_v):      # not straight at her but across before her, through the open water and a little over her head: she sees its flank all the way, and nothing stands behind it
		h /= maxf(d, 0.01); var by := h.cross(Vector3.UP); by *= -signf(by.dot(spots[fish[0].spot].p - blue_at)); var far_ := smoothstep(0.0, 3.4, c) * (1.0 - smoothstep(7.5, 11.0, c))
		o += (h * clampf(d - 1.6, 0.0, 1.8 if first else 0.8) + by * (1.3 if first else 0.65) + Vector3.UP * (0.3 if first else 0.15)) * far_
	return blue_at + o + Vector3.UP * (0.05 if f.i == front else -0.06) + Vector3(sin(0.7 * t + f.ph), 0.7 * sin(0.9 * t + 2.0 * f.ph), cos(0.6 * t + f.ph)) * 0.03

## One of them has been hurt by her: both bolt at once, stay away longer, and for the rest of her visit neither lets her near, slow or not (the puzzle thread's quick sampler, 29 Dec).
var wary := false                      # hurt once, for the rest of her visit
var off_to: Array = []                 # where they went on to when she came after them behind the shoulder, one place after the other; [] = behind the shoulder
## Hurt once, they don't wait in their hiding place until she is there: on into the open water, away from her, by a way they fit through.
func _on_from_her() -> void:
	var at := _haven(); var best := Vector3.INF; var most := at.distance_to(_her) + 0.5
	for i in 192:
		var a := TAU * (i % 16) / 16.0; var l: float = [5.0, 3.5, 2.2][i / 64]; var q := at + Vector3(cos(a) * l, [0.3, 0.32, 0.7, -0.2][i / 16 % 4] * l, sin(a) * l); var d := q.distance_to(_her)
		if d > most and Geometry3D.get_closest_point_to_segment(_her, at, q).distance_to(_her) > 1.8 and q.y > float(floor_y.call(q.x, q.z)) + 0.5 and way.call(at, q): most = d; best = q
	if not best.is_finite(): return
	off_to.append(best)
	for f in fish: f.path = []; f.quiet = 0.0; _to(f, State.FLEE)
func _haven() -> Vector3: return back if off_to.is_empty() else off_to[-1]
## Atlas scans one of them (blockout_dwell.gd study(), called every step while his light runs, -1 = over): it hangs where it is, its side to her, and its mate stays by.
var _study := 0.0; var studied := -1; var _broad := Vector3.ZERO; var _stay := Vector3.ZERO
func study(i := -1) -> void:
	if i < 0 or i > 1 or fish[i].state not in [State.PICK, State.WAIT, State.GO, State.OUT]: studied = -1; _study = 0.0; return
	if i != studied: studied = i; _broad = broadside(i); _stay = fish[i].pos + (spots[fish[i].spot].n * 0.07 if fish[i].state == State.PICK else Vector3.ZERO)
	_study = 0.3
## Its side to her, turned the shorter way.
func broadside(i: int) -> Vector3:
	var o: Vector3 = fish[i].pos - _her; var s := Vector3(o.x, 0, o.z).normalized().cross(Vector3.UP); return s if s.dot(fish[i].face) >= 0.0 else -s
func _posing(f: One) -> bool: return f.i == studied and f.state in [State.PICK, State.WAIT, State.GO, State.OUT]
## She shuts one of them in (blockout_sampler.gd): it goes where `held_at` is; its mate shies back, then comes and circles it, and follows as far as LEASH from their rock.
var held_at := Vector3.ZERO; var _lost_at := Vector3.ZERO; var _long := 0.0
const LEASH := 4.0; const BALL := 0.21      # m
func left() -> bool: return held_at.distance_to(_lost_at) >= LEASH      # she is out of its reach with its mate
func away(f: One) -> bool: return f.state == State.FLEE or f.state == State.HIDE
func hold(i: int) -> void:
	blue = false; call = false; visit = 0.0; var f: One = fish[i]; f.path = []; _to(f, State.HELD); held_at = f.pos; _lost_at = f.pos; feels.append([i, "fright", 1.0, _her]); feels.append([1 - i, "fright", 0.6, _her]); fish[1 - i].path = []; _to(fish[1 - i], State.SEEK); _long = 0.0
## She opens it again: it darts to its mate and both are off behind the shoulder; they come back, and know a little less of her.
func open() -> void:
	trust = maxf(trust - float(p.trust_loss), 0.0)
	for f in fish: f.quiet = 0.0; f.path = _round(f.spot); f.path.push_front(_before(f.spot, float(p.off) + 0.12)); _to(f, State.FLEE)
func _captive(f: One, dt: float) -> void:
	var was := f.pos; f.pos = f.pos.lerp(held_at, 1.0 - exp(-2.2 * dt)); f.vel = (f.pos - was) / dt; var to: Vector3 = fish[1 - f.i].pos - f.pos; to.y = 0.0
	to = to.normalized().rotated(Vector3.UP, 0.7 * sin(1.9 * t)) if to.length() > 0.05 else f.face; f.face = f.face.slerp(to, 1.0 - exp(-3.0 * dt)).normalized() if f.face.dot(to) > -0.98 else f.face.rotated(Vector3.UP, 2.0 * dt)
	f.body.place(f.pos, f.face); f.glide.place(f.pos, f.face); f.last = t
const LOOKS_AFTER := 12.0      # s
var _end_at := Vector3.ZERO
## Where the one left behind goes: round the ball while it can follow; where it can't go on it hangs in the open water and looks after them; then the place where it lost its mate, and at last its crack, looking out.
func _search(f: One, dt: float) -> Array:
	var n: Vector3 = spots[f.spot].n; n.y = 0.0; n = n.normalized(); var on := held_at.distance_to(_lost_at) < LEASH; _long = 0.0 if on else _long + dt; var c := held_at if on else _lost_at + n * 0.4
	if on: _end_at = f.pos
	elif _long < LOOKS_AFTER: return [_end_at + Vector3(0.10 * sin(0.9 * f.t), 0.07 * sin(1.3 * f.t), 0.10 * cos(0.7 * f.t)), 0.3, held_at - f.pos]
	if _long > 14.0 + LOOKS_AFTER: return [_before(f.spot, float(p.off) + 0.10), 0.25, n]
	var r := lerpf(1.0, 0.58, smoothstep(0.4, 1.5, f.t)) if on else 0.6; var a := f.t * (1.5 if on else 0.8) + f.ph; var o := Vector3(cos(a), 0.25 * sin(1.7 * a), sin(a)) * r; o -= n * minf(o.dot(n) + 0.15, 0.0)
	var from_her := c + o - _her; if from_her.length() < 0.6: o += from_her.normalized() * (0.6 - from_her.length())
	return [c + o, 1.0 if on else 0.4, c - f.pos]
func hurt(i: int) -> void:
	wary = true; trust = 0.0; p.trust_s = 1e9; p.fid_m = 5.5; p.calm_v = 0.12; p.still_k = 0.7; p.hide_s = 22.0; blue = false; call = false; visit = 0.0
	for f in [fish[i], fish[1 - i]]:
		if f.state == State.FLEE or f.state == State.HIDE: continue
		var was: int = f.state; f.quiet = 0.0; feels.append([f.i, "fright", 1.0, _her]); _to(f, State.FLEE); f.path = _round(rounds.size() - 1 if was == State.OUT and not sky.is_empty() else f.spot)
		if was != State.OUT: f.path.push_front(_before(f.spot, float(p.off) + 0.12))

func _mind(f: One, _dt: float) -> bool:
	var o: One = fish[1 - f.i]; var rush: bool = f.far < _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious) and _her_v > float(p.calm_v)
	if f.state == State.SEEK: return false
	if f.state != State.FLEE and f.state != State.HIDE and (rush or o.state == State.FLEE and o.t > f.react):      # what one has seen the other knows
		var was := f.state; blue = false; call = false; visit = 0.0; f.quiet = 0.0; feels.append([f.i, "fright", 0.8, _her]); _to(f, State.FLEE); f.path = _round(rounds.size() - 1 if was == State.OUT and not sky.is_empty() else f.spot)
		if was != State.OUT: f.path.push_front(_before(f.spot, float(p.off) + 0.12))      # first off the rock, then along it
		return rush
	if _posing(f): f.t -= _dt; return false      # what it was about to do waits as long
	match f.state:
		State.FLEE:
			if f.pos.distance_to(_shelter(f)) < 0.2 or f.t > 8.0: _to(f, State.HIDE); f.hold = float(p.hide_s) * _rng.randf_range(0.8, 1.5)
		State.HIDE:
			if wary and f.far < 4.2 and f.pos.distance_to(_shelter(f)) < 0.4: _on_from_her(); return false
			if _her_v > float(p.calm_v) and f.far < 5.0: f.t = 0.0
			if f.i == 0 and f.t > f.hold or f.i == 1 and o.state == State.GO and o.t > 0.8:      # they come back together, one ahead
				dir = 1 if f.i == 0 and back.distance_to(spots[0].p) < back.distance_to(spots[-1].p) else dir if f.i == 1 else -1; f.spot = (0 if dir > 0 else spots.size() - 1) if f.i == 0 else _on(o.spot, 1); leg = 0; _to(f, State.GO); f.path = _round(f.spot); f.path.append_array([back] + off_to if not off_to.is_empty() else []); f.path.reverse(); if f.i == 1: off_to = []
		State.GO:
			if f.path.is_empty() and f.pos.distance_to(_before(f.spot)) < 0.10:
				_to(f, State.PICK)
				if o.state == State.PICK: o.hold = minf(o.hold, o.t + _rng.randf_range(0.5, 4.0))      # its turn is over soon
		State.PICK:
			f.peck -= _dt; f.fed += _dt      # who has picked less goes first after the blue
			if f.peck <= 0.0: f.deep = 1.0; f.peck = _rng.randf_range(0.7, 2.2)
			if f.deep > 0.0 and snout(f).distance_to(spots[f.spot].p) < 0.022: f.deep = 0.0; _say(f.i, "peck"); feels.append([f.i, "pick", 0.35, spots[f.spot].p])
			if f.t > f.hold * (0.5 if f.far < float(p.near_her) else 1.0) and f.deep == 0.0: _to(f, State.WAIT); f.hold = _rng.randf_range(0.2, 1.4)
		State.WAIT:
			if f.t > f.hold and o.state != State.GO and (f.spot * dir < o.spot * dir or f.pos.distance_to(o.pos) < float(p.far_m)): _next(f, o)      # who is ahead waits, who is behind comes
			elif f.t > f.again and f.fed <= o.fed and o.state == State.PICK and f.spot * dir > o.spot * dir: _to(f, State.PICK); f.hold = _rng.randf_range(1.5, 5.0)      # its mate takes long: one more look into the same crack
	return false

## Past the other to the next crack; every few cracks both out into the blue; at the end of the face they turn round out there.
func _next(f: One, o: One) -> void:
	leg += 1; var ahead: int = maxi(f.spot * dir, o.spot * dir) * dir; var over := ahead + dir < 0 or ahead + dir >= spots.size()
	if (leg >= next_blue or over) and o.state == State.WAIT and (sky.is_empty() or f.spot in sky.from and o.spot in sky.from):
		blue = true; blue_t = 0.0; blue_c = 0.0; visit = 0.0; call = call or _her.distance_to(blue_at) < 5.0 and _rng.randf() < 0.35; blue_s = lerpf(3.0 if sky.is_empty() else 6.0, 14.0 if sky.is_empty() else 18.0, pow(_rng.randf(), 1.5)); var i := clampi(ahead, 0, spots.size() - 1); blue_at = (_before(i, float(p.blue_m)) if sky.is_empty() else sky.p as Vector3) + Vector3.UP * _rng.randf_range(0.05, 0.25)
		if over: dir = -dir; turns += 1; mood = _rng.randf_range(0.6, 1.7); _say(f.i, "turn")
		front = f.i if (f.pos - o.pos).dot(_along(fish[0].spot)) > 0.0 else o.i; _to(f, State.OUT); _to(o, State.OUT); return
	if over and o.state == State.WAIT: dir = -dir; turns += 1; mood = _rng.randf_range(0.6, 1.7); _say(f.i, "turn"); ahead = maxi(f.spot * dir, o.spot * dir) * dir; over = false      # no free water to the blue from here: they turn along the face
	elif over or leg >= next_blue and (sky.is_empty() or f.spot in sky.from and o.spot in sky.from): f.hold = f.t + 0.5; return      # it waits until the other has done
	f.spot = ahead + dir if ahead + dir >= 0 and ahead + dir < spots.size() else o.spot - dir if o.spot - dir >= 0 and o.spot - dir < spots.size() else o.spot + dir; _to(f, State.GO)      # (they turned with one at each end of a short face: beside its mate)
func snout(f: One) -> Vector3: return f.body.pos + f.body.fwd() * f.len * 0.5
func _shelter(f: One) -> Vector3: return _haven() + Vector3(0.0, 0.22, 0.0) * (1.0 if f.i == 0 else -1.0)

## Swims the stretch it will be seen on until its next thought (as long as the thought lasts, or a change of pace would squeeze four ticks into one).
func _swim(f: One, dt: float) -> void:
	if _posing(f): f.body.step(dt, _stay + Vector3(0, 0.012 * sin(0.9 * t + f.ph), 0), 0.11, floor_y, solids, _broad); f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, dt); return      # (over .12 m/s it would look where it swims)
	var v := float(p.cruise) * Nature.pace_k(f.lively); var goal := f.pos; var face := Vector3.ZERO; var nose := 0.0; var hurry := false; var s: Dictionary = spots[f.spot]; var n: Vector3 = s.n; var al := _along(f.spot)
	match f.state:
		State.GO: goal = _before(f.spot) + n * 0.22 * smoothstep(0.15, 0.5, f.pos.distance_to(_before(f.spot))); face = al
		State.PICK:
			var look := (-n + al * 1.1); look.y = 0.0; look = look.normalized(); face = look; nose = -0.42; var nose_way := Vector3(look.x * cos(nose), sin(nose), look.z * cos(nose))
			goal = s.p - nose_way * (f.len * 0.5 + (0.004 if f.deep > 0.0 else 0.055)); v = 0.22
		State.WAIT: goal = _before(f.spot, float(p.off) + 0.06) + Vector3(0, 0.02 * sin(1.3 * t + f.ph), 0); face = al
		State.OUT:
			f.turn_in -= dt; if f.turn_in < 0.0: f.side = -f.side; f.turn_in = _rng.randf_range(4.0, 11.0); var m: One = fish[1 - f.i]; if m.side != f.side: m.turn_in = minf(m.turn_in, _rng.randf_range(0.9, 2.4))      # it turns; its mate a while later
			goal = _place(f); face = _gaze(f) if blue_t > 0.0 or f.pos.distance_to(goal) < 0.3 else Vector3.ZERO; v *= 1.25 if sky.is_empty() else 1.6
		State.FLEE:
			goal = _shelter(f); var on := f.pos.distance_to(f.path[0]) if not f.path.is_empty() else f.pos.distance_to(goal); for i in f.path.size(): on += f.path[i].distance_to(f.path[i + 1] if i + 1 < f.path.size() else goal)
			v = clampf(1.6 * on, 0.3, 2.1); hurry = f.t < 0.5 or not f.path.is_empty()
		State.SEEK: var q := _search(f, dt); goal = q[0]; v = q[1]; face = q[2]
		State.HIDE: goal = _shelter(f); face = _her - f.pos if _her.distance_to(f.pos) < 20.0 else al; face.y = 0.0
	while not f.path.is_empty():      # past a bend when it is there, or when it has begun to leave it behind
		var far := f.pos.distance_to(f.path[0]); f.least = minf(f.least, far)
		if far > 0.3 and (f.least > 0.45 or far < f.least + 0.04): break
		f.path.pop_front(); f.least = 1e6
	if not f.path.is_empty(): var on: Vector3 = f.path[0] - f.pos; goal = f.pos + on.normalized() * maxf(on.length(), 1.6); face = Vector3.ZERO      # through a bend without braking for it
	if f.state != State.FLEE and f.state != State.HIDE and f.state != State.SEEK and f.path.is_empty():      # room for her, and for each other
		var h := f.pos - _her; var hl := h.length(); var room := Vector3.ZERO
		if hl < float(p.near_her): room += h / maxf(hl, 0.01) * (float(p.near_her) - hl) * (0.4 if f.state == State.PICK else 1.0)
		var o: One = fish[1 - f.i]; var q := f.pos - o.pos; var ql := q.length()
		if ql < 0.36 and (f.state != State.PICK or o.state == State.PICK and f.i == 1): room += (q / maxf(ql, 0.01) + n * 0.8) * (0.36 - ql) * 5.0
		goal += room - n * minf(room.dot(n), 0.0)      # never into the rock: along it or off it
	f.body.step(dt, goal, v, floor_y, solids, face, nose, hurry)
	if f.state == State.SEEK:      # the ball is solid: it noses along it, never through it
		var off: Vector3 = f.body.pos - held_at; var hard: float = BALL + f.len * 0.9; if off.length() < hard: f.body.pos = held_at + (off.normalized() if off.length() > 0.01 else n) * hard
	f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, dt)

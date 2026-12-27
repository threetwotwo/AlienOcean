## M35 Lives, the duo 0.1.0 (ecosystem thread, 27 Dec 2026): two small walkers that share a hollow (harlequin shrimps): she, the larger, and he. They have
##   a table       a sea star on its back, or a spot of the wood; they eat from its edge, never from the same side
##   a door        where the hollow opens; he goes there now and then, stands and looks out, and comes back to her: then they stand face to face for a moment
##   a deep end    where they back into when she rushes at them, claws shut before their faces
##   her           he puts himself between a calm visitor and the table and holds up his claws; after some calm he goes back to his day
## They walk on wood that slants, so every place is asked of `ground`: Callable(p, up) -> {p, n} (empty = no wood there). `feels` as in family.gd. Slow, as their legs are: the body (fish/shell_animal.gd) follows.
## Real and ours: sandboxes/grey_tree_homes/PASS.md. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum State {REST, EAT, DOOR, GREET, WARD, BACK}
const DOING := ["standing beside its mate", "eating", "keeping the door", "greeting its mate", "holding up its claws at you", "hiding behind its claws"]
const DEF := {"fid_m": 1.1, "calm_v": 1.2, "still_k": 0.4, "rush_k": 3.0, "trust_k": 0.5, "trust_s": 40.0, "notice_m": 1.1, "trust_loss": 0.5, "pace": 0.028, "turn": 1.5, "table_r": 0.075, "span": 0.075, "ward_m": 0.9}
const SIZES := [1.0, 0.74]                 # she and he: the male is plainly the smaller one

class One:
	extends RefCounted
	var i := 0; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var up := Vector3.UP; var face := Vector3.RIGHT; var v := 0.0; var quiet := 99.0; var k := 1.0          # k: its size
	var goal := Vector3.ZERO; var look := Vector3.ZERO; var hold := 5.0; var arm := 0; var vel := Vector3.ZERO; var lively := 0.5; var bold := 0.5; var there := false; var stuck := 0.0; var spin := 0.0; var stays := false; var lift := 0.0          # lift: how far it holds up its arm of the sea star, 0 .. 1

var p := {}; var fish: Array = []; var t := 0.0; var trust := 0.0; var events: Array = []; var feels: Array = []
var table := {}; var door := {}; var deep := {}; var arms := 5; var ground := func(q: Vector3, up: Vector3) -> Dictionary: return {"p": q, "n": up}
var _rng := RandomNumberGenerator.new(); var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _u := Vector3.RIGHT; var _w := Vector3.BACK; var _ward := 0.0; var _calm := 0.0

## place: {table, door, deep: {p, up}}. fish[0] is she, fish[1] he.
func setup(place: Dictionary, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; table = place.table; door = place.door; deep = place.deep; var g := Nature.group(seed_, 2)
	var n: Vector3 = table.up; _u = (door.p - table.p as Vector3); _u = (_u - n * _u.dot(n)).normalized(); _w = n.cross(_u)
	for i in 2: var f := One.new(); f.i = i; f.k = SIZES[i]; f.lively = g.lively[i]; f.bold = g.bold[i]; f.arm = [3, 1][i]; fish.append(f); _seat(f); f.pos = f.goal; f.face = (f.look - f.pos).normalized(); f.up = n; f.hold = _rng.randf_range(8.0, 20.0); _on(f, 1.0); f.state = State.EAT if i == 0 else State.REST

func _say(f: One, what: String) -> void: events.append([snappedf(t, 0.01), f.i, what])
func _to(f: One, s: int) -> void: f.stays = false; f.state = s; f.t = 0.0; f.there = false; f.stuck = 0.0; _say(f, State.find_key(s).to_lower())
func mate(f: One) -> One: return fish[1 - f.i]
func _at(q: Vector3, up: Vector3) -> Vector3: var h: Dictionary = ground.call(q, up); return h.p if not h.is_empty() else q
## Its place at the table: at the end of an arm, its face to the middle.
func _seat(f: One) -> void: var a := TAU * f.arm / arms + 0.3; f.goal = _at(table.p + (_u * cos(a) + _w * sin(a)) * (float(p.table_r) + 0.02 * f.k), table.up); f.look = table.p
func _other_arm(f: One) -> void:              # the next one, never beside its mate
	var free := range(arms).filter(func(a): var d := absi(a - mate(f).arm); return a != f.arm and mini(d, arms - d) >= 2); f.arm = free[_rng.randi() % free.size()] if not free.is_empty() else f.arm; _seat(f)

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; feels.clear(); _her = her; _her_v = her_v; var near := minf(fish[0].pos.distance_to(her), fish[1].pos.distance_to(her)); var scared := 0.0
	if near < Wariness.reach(her_v, trust, p) and her_v > float(p.calm_v):
		for f: One in fish:
			if f.state == State.BACK: f.t = minf(f.t, f.hold - 4.0); f.quiet = 0.0
			else: _to(f, State.BACK); f.quiet = 0.0; f.hold = [18.0, 12.0][f.i] + 4.0 * (1.0 - f.bold); scared = 1.0; f.goal = _at(deep.p + _w * (0.05 if (f.pos - mate(f).pos).dot(_w) >= 0.0 else -0.05), deep.up)      # each on the side it is on: they never cross
	trust = Wariness.company(trust, near, her_v, scared, dt, p) if near < float(p.notice_m) or scared > 0.0 else maxf(trust - dt / 300.0, 0.0)
	_ward = _ward + dt if near < float(p.ward_m) and her_v < float(p.calm_v) else 0.0
	for f: One in fish: f.t += dt; f.quiet += dt; _mind(f, dt); _walk(f, dt); _show(f); f.lift = move_toward(f.lift, 1.0 if f.state == State.EAT and f.there else 0.0, dt * (0.4 if f.state != State.BACK else 4.0))

func _mind(f: One, _dt: float) -> void:
	var he := f.i == 1; var m := mate(f)
	if f.state == State.BACK:
		if f.t > f.hold and (_her_v < float(p.calm_v) or _her.distance_to(f.pos) > 2.0) and (he or m.state != State.BACK and m.t > 2.5): _begin(f, State.WARD if he and _wary() else State.EAT)
		return
	if he and _ward > 0.8 and _wary() and f.state != State.WARD: _begin(f, State.WARD); return
	match f.state:
		State.WARD:
			_guard(f); if not _wary() and f.t > 4.0: _begin(f, State.EAT)
		State.DOOR:
			if f.there and f.t > f.hold: _begin(f, State.GREET)
			elif f.there: var w := 0.7 * sin(t * 0.21 + f.lively * 9.0); f.look = f.pos + (_u * cos(w) + _w * sin(w))
		State.GREET:                         # up to her, face to face; she turns to him if she is not in the middle of a bite
			var d := f.pos - m.pos; f.goal = _at(m.pos + d.normalized() * float(p.span) * 1.35, m.up); f.look = m.pos
			if d.length() < float(p.span) * 1.6 and not f.there: f.there = true; f.t = 0.0; _say(f, "together")
			if f.there and f.t > f.hold or f.t > 40.0: _begin(f, State.EAT)
		State.REST, State.EAT:
			var met: bool = m.state == State.GREET and m.there      # she turns to him, her bite can wait
			f.stays = met
			if met: f.look = m.pos; f.t = minf(f.t, f.hold - 2.0); return
			elif f.state == State.EAT: f.look = table.p
			if f.t > f.hold and f.there: _next(f)
			elif f.t > f.hold + 25.0: _next(f)

## How the sea star lies: they hold it up by the arm they eat from, so that it cannot get a grip and walk off; she pulls the harder. The way it is lifted, as long as the sine of its slant.
func pull() -> Vector3:
	var q := Vector3.ZERO
	for f: One in fish:
		var d: Vector3 = f.pos - table.p; d -= (table.up as Vector3) * d.dot(table.up); var tug := pow(maxf(sin(t * [1.3, 1.9][f.i] + f.lively * 6.0), 0.0), 6.0)
		q += d.normalized() * f.lift * ([0.34, 0.15][f.i] + 0.07 * tug)
	return q

func _wary() -> bool: return _her.distance_to(table.p) < float(p.ward_m) * 1.15 and trust < 0.6
func _guard(f: One) -> void: var d: Vector3 = _her - table.p; var n: Vector3 = table.up; d -= n * d.dot(n); d = d.normalized() if d.length() > 0.05 else _u; f.goal = _at(table.p + d * (float(p.table_r) + 0.07), n); f.look = _her
func _begin(f: One, s: int) -> void:
	_to(f, s)
	match s:
		State.WARD: _guard(f)
		State.DOOR: f.goal = door.p; f.look = door.p + _u; f.hold = _rng.randf_range(10.0, 26.0)
		State.GREET: f.hold = _rng.randf_range(3.0, 6.0)
		State.EAT: _other_arm(f); f.hold = _rng.randf_range(16.0, 45.0)
		State.REST: f.hold = _rng.randf_range(6.0, 16.0); f.look = f.pos + (f.pos - table.p).rotated(f.up, _rng.randf_range(-0.8, 0.8)); f.goal = f.pos
func _next(f: One) -> void:
	var r := _rng.randf()
	if f.i == 1 and r < 0.55: _begin(f, State.DOOR)
	elif f.state == State.EAT and r < 0.80: _begin(f, State.REST)
	else: _begin(f, State.EAT)

## It turns, then walks where it looks; a short way it walks sideways or backward, and away from her always backward.
func _walk(f: One, dt: float) -> void:
	var back := f.state == State.BACK; var d := f.goal - f.pos if not f.stays else Vector3.ZERO; d -= f.up * d.dot(f.up); var far := d.length(); var m := mate(f); var go := d / far if far > 1e-4 else Vector3.ZERO; var look := f.look if not back else _her
	var off: Vector3 = f.pos - m.pos; off -= f.up * off.dot(f.up); var l := maxf(off.length(), 1e-4); var room := float(p.span) * 1.5
	if l < room and far > 0.004:              # round its mate, on the side it is on
		var push := (room - l) / (room - float(p.span) * 0.8); var side := f.up.cross(off / l); if side.dot(go) < 0.0: side = -side
		go = (go * (1.0 - 0.7 * push) + off / l * push + side * 0.8 * push).normalized()
	var tab: Vector3 = f.pos - table.p; tab -= f.up * tab.dot(f.up); var tl := maxf(tab.length(), 1e-4); var edge := float(p.table_r) + 0.012
	if tl < edge + 0.02 and far > 0.02 and go.dot(tab) < 0.0:      # round the table, not over it
		var side := f.up.cross(tab / tl); if side.dot(go) < 0.0: side = -side
		go = (side + tab / tl * clampf((edge - tl) / 0.02, -0.3, 1.0)).normalized()
	var walks := far > 0.05 and not back; var want := go if walks else look - f.pos; want -= f.up * want.dot(f.up); want = want.normalized() if want.length() > 1e-3 else f.face
	var err := f.face.signed_angle_to(want, f.up); f.spin = move_toward(f.spin, clampf(err * 2.2, -float(p.turn), float(p.turn)), 5.0 * dt); f.face = f.face.rotated(f.up, f.spin * dt)
	var most := float(p.pace) * (0.85 + 0.3 * f.lively) * (1.25 if back else 1.0); var v := minf(most, far * 1.2) if far > 0.003 else 0.0
	if walks: v *= clampf((cos(err) - 0.3) / 0.6, 0.0, 1.0)
	f.v = move_toward(f.v, v, 0.10 * dt); var was := f.pos; f.pos += go * f.v * dt; _on(f, dt); f.vel = (f.pos - was) / dt
	f.stuck = f.stuck + dt if far > 0.02 and f.vel.length() < 0.004 and absf(err) < 0.3 else 0.0
	if far < 0.012 or f.stuck > 3.0: if not f.there and f.state != State.GREET: f.there = true; f.t = 0.0 if f.state in [State.DOOR, State.EAT] else f.t

func _on(f: One, dt: float) -> void:          # its feet are on the wood, whichever way that faces
	var h: Dictionary = ground.call(f.pos, f.up); if h.is_empty(): return
	f.pos = h.p; f.up = f.up.slerp(h.n, 1.0 - exp(-10.0 * dt)).normalized() if f.up.dot(h.n) < 0.99999 else h.n; f.face = (f.face - f.up * f.face.dot(f.up)).normalized()

func _show(f: One) -> void:                   # what its body shows (fish/shell_animal.gd feel)
	match f.state:
		State.BACK: feels.append([f.i, "fright", 1.0, _her] if f.t > 0.15 * (1.0 - f.bold) else [f.i, "her", 1.0, _her])      # the timid one a blink before the other
		State.WARD: feels.append([f.i, "her", 1.0, _her] if f.t < 12.0 else [f.i, "her", 0.6, _her])
		State.REST, State.EAT when mate(f).state == State.GREET and mate(f).there: feels.append([f.i, "her", 0.5, mate(f).pos])
		State.EAT: feels.append([f.i, "food" if f.there else "calm", 1.0, table.p])
		State.GREET: feels.append([f.i, "her", 0.5, mate(f).pos] if f.there else [f.i, "calm", 1.0, Vector3.ZERO])
		_: feels.append([f.i, "calm", 1.0, Vector3.ZERO])

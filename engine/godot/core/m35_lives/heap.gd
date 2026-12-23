## M35 Lives, the heap 0.1.0 (ecosystem thread, 23 Dec 2026): big sharks that sleep piled up in one bed, and go out at night to search a crack in the
## reef hole by hole. Nobody plans the round. Each one knows:
##   its want     hunger, which grows while it sleeps; in the dark, and hungry enough for one of its boldness, it wakes
##   its skin     the others in the heap: one that gets up bumps them, and they wake sooner
##   its nose     what hides in the holes leaks into the current; it swims up the current while it smells something, and casts when it has lost it
##   its feelers  a hole within CLOSE m has something in it or not; from WARM m its nose alone finds the hole the smell comes from
##   its ears     the thump of another one sucking at a hole
##   her          reach() and trust of core/m08_wary, by its own temperament (nature.gd): a rush drives it off, asleep or not; a curious one that has got used to her comes to look
## The way is a line of points along the crack, on its floor: the place's, not the sharks'. Going out and coming back each keeps to its own right, so they pass in the narrows.
## Real and ours: sandboxes/grey_heap/PASS.md. Engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
enum {SLEEP, WAKE, SEARCH, POKE, LOOK, HOME, SETTLE, FLEE}
const DOING := ["asleep in the heap", "waking up", "searching the floor with its nose", "sucking at a hole", "coming to look at her", "on its way home", "lying down in the heap", "gone"]
const DEF := {"hungry_s": 260.0, "wakes_at": 0.62, "dark_lux": 40.0, "bump": 0.14, "wake_s": 4.0, "cruise": 0.62, "burst": 2.4, "low": 0.42, "side": 0.55, "len_smell": 34.0, "faint": 0.03, "meal": 0.34, "poke_s": 4.5,
	"round_s": 210.0, "hears_m": 16.0, "again_s": [140.0, 260.0], "fid_m": 2.0, "still_k": 0.35, "rush_k": 3.6, "trust_s": 16.0, "notice_m": 14.0, "asleep_k": 0.6, "look_trust": 0.5, "look_curious": 0.6, "look_m": 8.0, "look_every": 70.0,
	"look_s": 12.0, "sooner": 3.0, "calm_s": 40.0}
const CLOSE := 2.7; const WARM := 4.6

class Shark:
	extends RefCounted
	var name := ""; var length := 2.5; var temper := {}; var p := {}
	var body = Body.new(); var bed := Vector3.ZERO; var face := Vector3.FORWARD
	var state := 0; var t := 0.0; var hunger := 0.5; var stirred := 0.0; var trust := 0.0; var fled := 0.0
	var s := 0.0; var dir := 1; var out_t := 0.0; var fed := 0; var smell := 0.0; var hole := -1; var lost := 0.0; var goal_s := INF; var looked := -1e9; var ring := 0.0; var near := 0.0; var barren := {}

var p := {}
var sharks: Array = []
var way := PackedVector3Array(); var at_s := PackedFloat32Array()       # the crack's floor, and how far along each point is
var holes: Array = []                    # {p: Vector3, s, food: how many hide in it, until: when more have moved in}
var width := {}                          # {1: how far a body may keep to the side of the way that is right going out along +s, -1: left}, one a metre; empty = wide enough everywhere
var flow := 1.0                          # the current runs towards larger s (1) or smaller (-1)
var bed_s := 0.0
var rooms: Array = []                    # [centre, radius]: where there is room to swim round her
var thumps: Array = []                   # {p, s, t, by}
var events: Array = []                   # [t, who, what]
var t := 0.0
var her := Vector3(0, 1e6, 0); var her_v := 0.0
var nose := true; var touch := true      # for tests: what if they could not
var floor_y := Callable()
var _rng := RandomNumberGenerator.new(); var _look := 0.0

## place: {way: [Vector3], holes: [Vector3], beds: [[Vector3, facing], ...], floor: Callable(x, z) -> y, flow, rooms}; who: [{name, length, who, temper}], one a bed
func setup(place: Dictionary, who: Array, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; floor_y = place.floor; flow = float(place.get("flow", 1.0)); rooms = place.get("rooms", [])
	way = PackedVector3Array(place.way); var acc := 0.0
	for i in way.size():
		if i > 0: acc += way[i].distance_to(way[i - 1])
		at_s.append(acc)
	for h in place.holes: holes.append({"p": h, "s": along(h), "food": _home(), "until": _rng.randf_range(60.0, 200.0), "k": _rng.randf_range(0.6, 1.0)})
	for i in who.size():
		var a := Shark.new(); var q: Dictionary = who[i]; a.name = q.get("name", "shark %d" % i); a.length = float(q.get("length", 2.5)); a.temper = Nature.Individual.temper(int(q.get("who", Nature.Individual.of(seed_, i))), q)
		a.p = p.duplicate(); Nature.shape(a.p, a.temper); a.bed = place.beds[i][0]; a.face = place.beds[i][1]; a.body.half = 0.22; a.body.turn = 1.3; a.body.trail_len = a.length + 0.3; a.body.place(a.bed, a.face)
		a.hunger = _rng.randf_range(0.36, 0.46); a.s = along(a.bed); bed_s = a.s if i == 0 else bed_s; sharks.append(a)

## ---- the way ----
func along(q: Vector3) -> float:
	var best := INF; var r := 0.0
	for i in way.size() - 1:
		var d := way[i + 1] - way[i]; var u := clampf((q - way[i]).dot(d) / d.length_squared(), 0.0, 1.0); var e := (way[i] + d * u).distance_squared_to(q)
		if e < best: best = e; r = at_s[i] + u * d.length()
	return r
func point(s: float) -> Vector3:
	s = clampf(s, 0.0, at_s[-1]); var i := clampi(at_s.bsearch(s) - 1, 0, way.size() - 2); return way[i].lerp(way[i + 1], (s - at_s[i]) / maxf(at_s[i + 1] - at_s[i], 1e-4))
func side_room(s: float, side: int) -> float: return width[side][clampi(int(s + 0.5), 0, width[side].size() - 1)] if width.has(side) else 9.0
func heading(s: float) -> Vector3: return (point(s + 0.8) - point(s - 0.8)).normalized()

## ---- the senses ----
## The strongest smell that the current brings to s: [how strong, which hole].
func scent(s: float) -> Array:
	var c := 0.0; var who := -1
	if not nose: return [0.0, -1]
	for i in holes.size():
		var h: Dictionary = holes[i]; var d: float = (s - h.s) * flow
		if h.food <= 0.0 or d <= 0.0 or d > 3.0 * float(p.len_smell): continue
		var e: float = h.k * exp(-d / float(p.len_smell)) / (1.0 + 0.12 * d) * (0.75 + 0.25 * sin(t * 0.35 + i * 2.1))
		if e > c: c = e; who = i
	return [c, who]
func asleep_n() -> int: return sharks.filter(func(a): return a.state == SLEEP).size()
func _home() -> int: return _rng.randi_range(1, 2) if _rng.randf() < 0.85 else 0
func in_bed(a) -> bool: return a.state == SLEEP or a.state == WAKE
func _say(a, what: String) -> void: events.append([snappedf(t, 0.01), a.name, what])
func _go(a, s: int) -> void: a.state = s; a.t = 0.0

func step(dt: float, lux: float, her_: Vector3, her_v_: float) -> void:
	t += dt; her = her_; her_v = her_v_; _look += dt
	if _look >= 0.0999:
		for h in holes:
			if t > h.until and h.food <= 0.0: h.food = maxi(1, _home())
		thumps = thumps.filter(func(q): return t - q.t < 3.0)
		for a in sharks: _company(a, _look); _think(a, _look, lux)
		_look = 0.0
	for a in sharks: _move(a, dt)

func _company(a, dt: float) -> void:
	var d: float = a.body.pos.distance_to(her); var r := Wariness.reach(her_v, a.trust, a.p) * (float(p.asleep_k) if in_bed(a) else 1.0); var scared := 0.0
	if d < r and her_v > float(p.calm_v) and a.state != FLEE:
		scared = 1.0; _flee(a, true)
	a.trust = Wariness.company(a.trust, d, her_v, scared, dt, a.p)

func _flee(a, first: bool) -> void:
	var from := in_bed(a); _go(a, FLEE); a.fled = 0.0; a.stirred = 0.0; _say(a, "flees")
	a.dir = 1 if a.s - along(her) > 0.0 else -1
	if from and touch:                                   # a heap that is torn open is torn open for all of them
		for b in sharks: if b != a and in_bed(b): _flee(b, false)

func _think(a, dt: float, lux: float) -> void:
	a.t += dt; var here: float = along(a.body.pos); a.s = here
	var rest: float = Nature.rest_k(a.temper.lively)
	match a.state:
		SLEEP:
			var close: bool = a.body.pos.distance_to(her) < float(p.look_m) and her_v < float(p.calm_v)      # the stage manager's rule: with her resting there its want grows faster, nothing else
			a.hunger = minf(1.0, a.hunger + dt / (float(p.hungry_s) * rest) * (float(p.sooner) if close else 1.0)); a.stirred *= exp(-dt / 30.0)
			if lux < float(p.dark_lux) and a.hunger + a.stirred > float(p.wakes_at) + 0.22 * (0.5 - a.temper.bold): _go(a, WAKE); _say(a, "wakes")
		WAKE:
			if a.t > float(p.wake_s):
				_go(a, SEARCH); a.out_t = 0.0; a.fed = 0; a.dir = -int(flow); a.goal_s = INF; a.hole = -1; a.lost = 0.0; _say(a, "goes out")
				if touch: for b in sharks: if b != a and b.state == SLEEP: b.stirred += float(p.bump)
		SEARCH: _search(a, dt, here)
		POKE:
			var far: Vector3 = holes[a.hole].p - a.body.pos; far.y = 0.0; a.near += dt
			if far.length() > 0.9: a.t = minf(a.t, 0.3)      # not there yet
			if a.near > 14.0: a.barren[a.hole] = t; a.hole = -1; _go(a, SEARCH)      # it can't get there
			elif a.t > float(p.poke_s) * rest:
				var h: Dictionary = holes[a.hole]; a.barren[a.hole] = t
				if h.food > 0.0 and _rng.randf() < 0.75: a.hunger = maxf(0.0, a.hunger - float(p.meal)); a.fed += 1; h.food -= 1; _say(a, "gets it")
				h.until = t + _rng.randf_range(p.again_s[0], p.again_s[1]); a.hole = -1; _go(a, SEARCH)
		LOOK:
			if a.t > float(p.look_s) or her_v > float(p.calm_v): _go(a, SEARCH if a.out_t < float(p.round_s) else HOME); a.looked = t
		HOME:
			if absf(here - along(a.bed)) < 1.6 or a.body.pos.distance_to(a.bed) < 2.5: _go(a, SETTLE)
		SETTLE:
			if a.body.pos.distance_to(_lie(a)) < 0.12 and a.body.speed < 0.12 or a.t > 30.0: _go(a, SLEEP); a.hunger = minf(a.hunger, 0.35); _say(a, "is asleep again")
		FLEE:
			a.fled = 0.0 if her.distance_to(a.body.pos) < 9.0 and her_v > float(p.calm_v) else a.fled + dt
			if here < 2.0: a.dir = 1
			elif here > at_s[-1] - 2.0: a.dir = -1
			if a.fled > float(p.calm_s): _go(a, SEARCH if a.hunger > 0.4 else HOME); a.dir = 1 if along(a.bed) > here else -1
	if a.state in [SEARCH, POKE, LOOK]: a.out_t += dt
	if a.state in [SEARCH, HOME] and a.temper.curious >= float(p.look_curious) and a.trust > float(p.look_trust) and her_v < 0.6 and t - a.looked > float(p.look_every) and a.body.pos.distance_to(her) < float(p.look_m) and _roomy(her):
		_go(a, LOOK); a.looked = t; a.ring = atan2(a.body.pos.z - her.z, a.body.pos.x - her.x); _say(a, "looks at her")

func _roomy(q: Vector3) -> bool:
	for r in rooms: if q.distance_to(r[0]) < float(r[1]): return true
	return false

func _search(a, dt: float, here: float) -> void:
	if a.hunger < 0.12 or a.out_t > float(p.round_s): _go(a, HOME); _say(a, "turns home"); return
	var c := scent(here); var nosed: int = c[1]          # close to where the smell comes from its nose takes it there
	for i in holes.size():                               # its feelers and the skin of its snout: something is in there, or it is a hole it has not looked into tonight
		var h: Dictionary = holes[i]; var d: float = h.p.distance_to(a.body.pos)
		if (d < CLOSE or i == nosed and d < WARM) and t - float(a.barren.get(i, -1e9)) > 90.0 and not _taken(a, i):
			if h.food > 0.0 or (h.s - here) * a.dir > 0.0 and _rng.randf() < 0.02: a.hole = i; a.near = 0.0; _go(a, POKE); _say(a, "puts its head in a hole" if h.food > 0.0 else "looks into an empty hole"); thumps.append({"s": h.s, "t": t + 2.0, "by": a}); return
			if (h.s - here) * a.dir < 0.0: a.barren[i] = t
	for q in thumps:                                     # another one has found something: that way
		if q.by != a and a.goal_s == INF and absf(q.s - here) < float(p.hears_m) and absf(q.s - here) > 4.0 and a.temper.curious > 0.3: a.goal_s = q.s
	if a.goal_s != INF:
		a.dir = 1 if a.goal_s > here else -1
		if absf(a.goal_s - here) < 2.5: a.goal_s = INF
		return
	a.smell = c[0]
	if a.smell > float(p.faint):
		a.dir = -int(flow); a.lost = 0.0
	else:
		a.lost += dt
		if a.lost > 14.0 * (0.7 + 0.6 * a.temper.lively): a.dir = -a.dir; a.lost = 0.0                # it has lost it: back a little, then on
	if here < 1.5: a.dir = 1; a.lost = 0.0
	elif here > at_s[-1] - 1.5: a.dir = -1; a.lost = 0.0

func _taken(a, i: int) -> bool:
	for b in sharks: if b != a and b.state == POKE and b.hole == i: return true
	return false

## Where it lies: the one on top is higher only while there is one under it.
func _lie(a) -> Vector3:
	var k := sharks.find(a); var up := 0.0
	if k == 2: for b in sharks: if b != a and in_bed(b): up = 0.30
	return a.bed + Vector3.UP * up

func _move(a, dt: float) -> void:
	var pace: float = Nature.pace_k(a.temper.lively); var f: Vector3 = heading(a.s) * a.dir; var right := Vector3(-f.z, 0, f.x)
	var goal: Vector3 = a.body.pos; var v := 0.0; var face := Vector3.ZERO; var tip := 0.0; var fast := false
	match a.state:
		SLEEP: goal = _lie(a); v = 0.15; face = a.face
		WAKE: goal = _lie(a) + Vector3.UP * 0.22 * smoothstep(0.0, 2.5, a.t); v = 0.3; face = a.face; tip = 0.22 * smoothstep(0.0, 2.0, a.t)
		SEARCH, HOME, FLEE:
			if a.state == HOME: a.dir = 1 if along(a.bed) > a.s else -1; f = heading(a.s) * a.dir; right = Vector3(-f.z, 0, f.x)
			v = float(p.cruise) * pace * (0.85 if a.state == SEARCH and a.smell > float(p.faint) else 1.0); fast = a.state == FLEE and a.t < 4.0
			if a.state == FLEE: v = float(p.burst) if a.t < 5.0 else 1.1 if a.fled < 8.0 else 0.6
			var weave: float = 0.35 * sin(t * 0.5 + a.length * 3.0) if a.state == SEARCH else 0.0
			goal = point(a.s + 1.9 * a.dir) + right * minf(float(p.side) + weave, side_room(a.s + 1.0 * a.dir, a.dir))
			for b in sharks:                             # past the one in front of it, not through it
				if b == a: continue
				var d: Vector3 = b.body.pos - a.body.pos; var ahead := d.dot(f)
				if ahead > -0.3 and d.length() < 2.6 and not in_bed(b): goal += Vector3.UP * (0.9 if a.length > b.length else 0.55) * (1.0 - d.length() / 2.6)
			var h: Vector3 = her - a.body.pos
			if h.dot(f) > -0.3 and h.length() < 2.4: goal += (right * signf(-h.dot(right) + 0.01) * 0.6 + Vector3.UP * signf(-h.y + 0.2) * 0.5) * (1.0 - h.length() / 2.4) * 2.0
			var o: float = (goal - point(a.s + 1.9 * a.dir)).dot(right); goal += right * (clampf(o, minf(0.0, -side_room(a.s, -a.dir)), maxf(0.0, side_room(a.s, a.dir))) - o)      # round the others and her, but not into the wall
		POKE:
			var h: Vector3 = holes[a.hole].p; var d: Vector3 = h - a.body.pos; d.y = 0.0; goal = h - d.normalized() * 0.45 + Vector3.UP * 0.05; v = 0.55; face = d.normalized(); tip = -0.38 * smoothstep(0.3, 1.2, a.t) if d.length() < 0.9 else 0.0
		LOOK:
			a.ring += dt * 0.42 / 1.35 * pace; goal = her + Vector3(cos(a.ring), -0.15, sin(a.ring)) * 1.45; v = 0.6 * pace
		SETTLE: goal = _lie(a); v = 0.4; face = a.face
	if a.state in [SEARCH, HOME, FLEE]: goal.y = maxf(goal.y, float(floor_y.call(goal.x, goal.z))) + float(p.low)
	a.body.step(dt, goal, v, floor_y, [], face, tip, fast)

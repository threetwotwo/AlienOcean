## M35 Lives, the heap 0.3.0 (ecosystem thread, 23 Dec 2026; the day: stories thread, 25 Dec; the hour that stands still: 28 Dec): big sharks that sleep piled up in one bed, and go out at night to search a crack in the
## reef hole by hole. Nobody plans the round. Each one knows:
##   its want     hunger, which grows while it sleeps; in the dark, and hungry enough for one of its boldness, it wakes
##   its skin     the others in the heap: one that gets up bumps them, and they wake sooner
##   its nose     what hides in the holes leaks into the current; it swims up the current while it smells something, and casts when it has lost it
##   its feelers  a hole within CLOSE m has something in it or not; from WARM m its nose alone finds the hole the smell comes from
##   its ears     the thump of another one sucking at a hole
##   her          reach() and trust of core/m08_wary, by its own temperament (nature.gd): a rush drives it off, asleep or not; a curious one that has got used to her comes to look
## By day (place.shade, place.loop and `lit`, all three the place's; without them it sleeps until dark):
##   its eyes     the midday sun that comes down a chimney crawls over the sand; when it lies on a sleeper's face long enough, that one wakes, yawns, swims a slow round and lies down where no sun falls
##   its skin     one that is left alone in the bed has nobody against its side: it wakes for that, and goes to where the others lie. One that rises makes the others twitch
##   its joints   a sleeper that has lain still for minutes turns over: a round, short or long, back to the same bed; now and then it moves house, to the other beds, if no sun lies there, and the
##                others, each when it turns over or finds itself alone, go after it (so that it lives at any hour, and for as long as she stays: the hour stands still until the story moves on
##                or she sleeps, Gary, 28 Dec 2026). In between a sleeper twitches, or yawns
##   turns        (of one shark) which way it swims its round: 1 as the loop is written, -1 the other way: the way it lies decides which start is a wide turn
##   leave_s      (a place's wish) s it takes to swim off low, the way it lay, before it climbs to its round; 0 = straight there
##   waits_m      (a place's wish) by day nobody rises before she has once come this near: a story nobody sees is a story lost
## The way is a line of points along the crack, on its floor: the place's, not the sharks'. Going out and coming back each keeps to its own right, so they pass in the narrows.
## Real and ours: sandboxes/grey_heap/PASS.md. Engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
enum {SLEEP, WAKE, SEARCH, POKE, LOOK, HOME, SETTLE, FLEE, ROUND}
const DOING := ["asleep in the heap", "waking up", "searching the floor with its nose", "sucking at a hole", "coming to look at her", "on its way home", "lying down in the heap", "gone", "swimming a slow round"]
const DEF := {"hungry_s": 260.0, "wakes_at": 0.62, "dark_lux": 40.0, "bump": 0.14, "wake_s": 4.0, "cruise": 0.62, "burst": 2.4, "low": 0.42, "side": 0.55, "len_smell": 34.0, "faint": 0.03, "meal": 0.34, "poke_s": 4.5,
	"round_s": 210.0, "hears_m": 16.0, "again_s": [140.0, 260.0], "fid_m": 2.0, "still_k": 0.35, "rush_k": 3.6, "trust_s": 16.0, "notice_m": 14.0, "asleep_k": 0.6, "look_trust": 0.5, "look_curious": 0.6, "look_m": 8.0, "look_every": 70.0,
	"look_s": 12.0, "sooner": 3.0, "calm_s": 40.0,
	"sun_s": 11.0, "alone_s": 26.0, "stiff_s": 300.0, "stiff_0": 0.8, "fidget_s": [14.0, 48.0], "moves": 0.3, "waits_m": 0.0, "more_laps": 0.35, "laps": 1.0, "glide": 0.0, "ring_m": 1.45, "round_v": 0.62, "yawns": 0.75, "leave_s": 0.0}
const CLOSE := 2.7; const WARM := 4.6

class Shark:
	extends RefCounted
	var name := ""; var length := 2.5; var temper := {}; var p := {}
	var body = Body.new(); var bed := Vector3.ZERO; var face := Vector3.FORWARD
	var state := 0; var t := 0.0; var hunger := 0.5; var stirred := 0.0; var trust := 0.0; var fled := 0.0
	var s := 0.0; var dir := 1; var out_t := 0.0; var fed := 0; var smell := 0.0; var hole := -1; var lost := 0.0; var goal_s := INF; var looked := -1e9; var ring := 0.0; var near := 0.0; var barren := {}
	var order := 0; var set_ := 0; var glare := 0.0; var stiff := 0.0; var alone := 0.0; var twitch := 0.0; var yawn_at := 1e9; var u := 0.0; var turns := 1.0; var laps := 0.0; var leg := 0; var past := 0.0; var why := ""; var had := false; var rose := -1e9; var fidget := INF; var moving := false; var from := 0; var more := 0.0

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
var lit := Callable()                    # (where: Vector3) -> 0..1: how much sun falls there now; not given = it never does
var beds: Array = []                     # the places to lie: [[Vector3, facing] a shark] each; the first is home, the next ones lie in the shade
var loop := PackedVector3Array()         # a ring of free water over the bed
var _laid := 0                           # who lay down last lies on top
var _rng := RandomNumberGenerator.new(); var _look := 0.0
var _small := RandomNumberGenerator.new()      # the small things of the day have their own dice, so that the night stays as it was
var _met := false
var _newest := -1                        # the beds one has moved to last: whoever turns over next goes after it

## place: {way: [Vector3], holes: [Vector3], beds: [[Vector3, facing], ...], floor: Callable(x, z) -> y, flow, rooms}; who: [{name, length, who, temper}], one a bed
func setup(place: Dictionary, who: Array, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; _small.seed = seed_ * 7 + 1; floor_y = place.floor; flow = float(place.get("flow", 1.0)); rooms = place.get("rooms", []); beds = [place.beds] + ([place.shade] if place.has("shade") else []); loop = PackedVector3Array(place.get("loop", []))
	way = PackedVector3Array(place.way); var acc := 0.0
	for i in way.size():
		if i > 0: acc += way[i].distance_to(way[i - 1])
		at_s.append(acc)
	for h in place.holes: holes.append({"p": h, "s": along(h), "food": _home(), "until": _rng.randf_range(60.0, 200.0), "k": _rng.randf_range(0.6, 1.0)})
	for i in who.size():
		var a := Shark.new(); var q: Dictionary = who[i]; a.name = q.get("name", "shark %d" % i); a.length = float(q.get("length", 2.5)); a.turns = float(q.get("turns", 1.0)); a.temper = Nature.Individual.temper(int(q.get("who", Nature.Individual.of(seed_, i))), q)
		a.p = p.duplicate(); Nature.shape(a.p, a.temper); a.bed = place.beds[i][0]; a.face = place.beds[i][1]; a.body.half = 0.22; a.body.turn = 1.3; a.body.trail_len = a.length + 0.3; a.body.place(a.bed, a.face)
		a.hunger = _rng.randf_range(0.36, 0.46); a.s = along(a.bed); bed_s = a.s if i == 0 else bed_s; a.order = i; _laid = i; a.stiff = _rng.randf_range(0.0, float(p.stiff_0)); a.fidget = _small.randf_range(4.0, float(p.fidget_s[1])); sharks.append(a)
		if place.has("curl"): _curl(a, deg_to_rad(float(place.curl[i])))

## It lies bent: the way it came is a bow, turned by `by` from nose to tail.
func _curl(a, by: float) -> void:
	var q: Vector3 = a.body.pos; var n: int = a.body.trail.size()
	for i in n: a.body.trail[i] = q; q -= a.face.rotated(Vector3.UP, by * smoothstep(0.15, 1.0, float(i) / n)) * Body.STEP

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
## Where to lie down: with the others, unless the sun is on it; else the first bed without sun.
func _choose(a) -> void:
	var k := sharks.find(a); var best := 0; var bv := -INF
	for i in beds.size():
		var v := -0.1 * i - (10.0 * float(lit.call(beds[i][k][0] + Vector3.UP * 0.15)) if lit.is_valid() else 0.0)
		for b in sharks: if b != a and b.set_ == i and (in_bed(b) or b.state == SETTLE): v += 2.0
		if a.moving and i != a.from: v += 5.0
		elif i == _newest: v += 1.0
		if v > bv: bv = v; best = i
	a.set_ = best; a.bed = beds[best][k][0]; a.face = beds[best][k][1]
func _runs_in(a) -> bool:      # ... and low enough: its nose points down no steeper than .6 rad, so one that came in high (over her head) was past its place before it was down, turned back on the spot and slept folded in two
	var to: Vector3 = (a.bed - a.body.pos) * Vector3(1, 0, 1); var far: float = to.dot(a.face); var aside: float = (to - a.face * far).length()
	return far > a.length * 0.7 and far < a.length * 0.7 + 3.0 and aside < 0.3 + 0.35 * far and a.body.pos.y - _lie(a).y < 0.62 * far and to.normalized().dot((a.body.fwd() * Vector3(1, 0, 1)).normalized()) > 0.5
func _settle(a) -> void:
	_choose(a)
	if a.moving and a.set_ != a.from: _newest = a.set_; _say(a, "moves house")
	a.moving = false; _go(a, SETTLE); a.leg = 0; _say(a, "goes to lie down")
## How far its mouth is open, 0..1: once, as it wakes, or lying there when another one has stirred it
func yawning(a) -> float: var q: float = t - a.yawn_at; return smoothstep(0.0, 0.9, q) * (1.0 - smoothstep(1.7, 2.5, q)) if q > 0.0 and q < 2.6 and a.state != FLEE else 0.0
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
			a.twitch *= exp(-dt / 0.8)
			if lux < float(p.dark_lux):
				if a.hunger + a.stirred > float(p.wakes_at) + 0.22 * (0.5 - a.temper.bold): a.why = "hunger"; _go(a, WAKE); _say(a, "wakes")
			elif loop.size() > 2: _doze(a, dt, close, rest)
		WAKE:
			if a.why != "hunger":
				if a.t > float(p.wake_s): _rise(a)
			elif a.t > float(p.wake_s):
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
			if loop.size() > 2 and a.body.pos.distance_to(her) > float(p.ring_m) + 0.9 and t - a.looked < 14.0: a.t = 0.0; a.ring = atan2(a.body.pos.z - her.z, a.body.pos.x - her.x)      # by day it comes from the bed, some metres off: the look begins when it is there
			if a.t > float(p.look_s) or her_v > float(p.calm_v): _go(a, ROUND if loop.size() > 2 and not a.why in ["hunger", "fright"] else HOME if a.why == "fright" else SEARCH if a.out_t < float(p.round_s) else HOME); a.looked = t; a.u = _loop_at(a.body.pos) if loop.size() > 2 else 0.0; a.laps = maxf(a.laps, _laps(a) - 0.35)      # that was its round, nearly
		ROUND:
			a.stiff = 0.0
			if a.laps >= _laps(a):                          # it goes on round until it comes past its place the way it will lie: a long body lies as it swam in, and one that turned round on its bed slept folded in two
				_choose(a)
				if _runs_in(a) or a.laps > _laps(a) + 1.3: _settle(a); a.leg = int(_runs_in(a))
		HOME:
			if absf(here - along(a.bed)) < 1.6 or a.body.pos.distance_to(a.bed) < 2.5: _settle(a)
		SETTLE:
			if a.body.pos.distance_to(_lie(a)) < 0.12 and a.body.speed < 0.12 or a.t > (30.0 if a.body.pos.distance_to(_lie(a)) < 0.6 else 70.0):
				_go(a, SLEEP); a.hunger = minf(a.hunger, 0.35); a.glare = 0.0; a.stiff = 0.0; a.alone = 0.0; a.had = false; _laid += 1; a.order = _laid; _nudge(a, 0.7); _say(a, "is asleep again")
		FLEE:
			a.fled = 0.0 if her.distance_to(a.body.pos) < 9.0 and her_v > float(p.calm_v) else a.fled + dt
			if here < 2.0: a.dir = 1
			elif here > at_s[-1] - 2.0: a.dir = -1
			if a.fled > float(p.calm_s): _go(a, SEARCH if a.hunger > 0.4 and lux < float(p.dark_lux) else HOME); a.why = "hunger" if a.state == SEARCH else "fright"; a.dir = 1 if along(a.bed) > here else -1
	if a.state in [SEARCH, POKE, LOOK]: a.out_t += dt
	if a.state in [SEARCH, HOME, ROUND] and a.temper.curious >= float(p.look_curious) and a.trust > float(p.look_trust) and her_v < 0.6 and t - a.looked > float(p.look_every) and (a.state != ROUND or a.looked < a.rose) and a.body.pos.distance_to(her) < float(p.look_m) and _roomy(her):
		_go(a, LOOK); a.looked = t; a.ring = atan2(a.body.pos.z - her.z, a.body.pos.x - her.x); _say(a, "looks at her")

## By day it wakes for the sun on its face, for being left alone, or to turn over.
func _doze(a, dt: float, close: bool, rest: float) -> void:
	a.fidget -= dt
	if a.fidget <= 0.0:
		a.fidget = _small.randf_range(p.fidget_s[0], p.fidget_s[1]); a.twitch = maxf(a.twitch, _small.randf_range(0.5, 1.0))
		if _small.randf() < 0.3 and (t - a.yawn_at > 60.0 or a.yawn_at > 1e8): a.yawn_at = t + _small.randf_range(0.2, 0.8); _say(a, "yawns in its sleep")
	_met = _met or float(p.waits_m) <= 0.0 or a.body.pos.distance_to(her) < float(p.waits_m)
	if not _met: return
	var k: float = float(p.sooner) * 0.5 if close else 1.0; var sun: float = float(lit.call(a.body.pos + Vector3.UP * 0.12)) if lit.is_valid() else 0.0
	a.glare = clampf(a.glare + dt / (float(p.sun_s) * rest) * (sun if sun > 0.0 else -0.3), 0.0, 1.0)
	var mates := sharks.filter(func(b): return b != a and in_bed(b) and b.set_ == a.set_).size(); var gone := sharks.filter(func(b): return b.state in [SLEEP, SETTLE] and b.set_ != a.set_).size()
	a.alone = a.alone + dt / (float(p.alone_s) * (0.6 + 0.8 * a.temper.bold)) if touch and mates == 0 and gone > 0 and a.had else maxf(0.0, a.alone - dt / 10.0)
	a.had = a.had or mates > 0                           # only one that has lain against another misses it
	a.stiff += dt / (float(p.stiff_s) * rest) * k
	if a.glare >= 1.0: a.why = "the sun is on its face"
	elif a.alone >= 1.0: a.why = "it lies alone"
	elif a.stiff >= 1.0 and sharks.all(func(b): return b == a or b.state == SLEEP): a.why = "it turns over"
	else: return
	_go(a, WAKE); _say(a, "stirs: " + a.why); a.yawn_at = t + 1.3 if a.why == "it turns over" or _rng.randf() < float(p.yawns) else 1e9

func _rise(a) -> void:
	a.more = float(_small.randi_range(1, 2)) if _small.randf() < float(p.more_laps) else 0.0; a.moving = a.why == "it turns over" and beds.size() > 1 and _small.randf() < float(p.moves) and range(beds.size()).any(func(i): return i != a.set_ and _dark(i))
	a.from = a.set_; _go(a, ROUND); a.rose = t; a.u = _loop_at(a.body.pos); a.laps = 0.0; a.glare = 0.0; a.alone = 0.0; a.twitch = 0.0; _say(a, "rises"); _nudge(a, 1.0)
## One that rises or squeezes in is felt by those beside it: a twitch, sometimes a yawn, and they lie a little lighter
func _nudge(a, k: float) -> void:
	if not touch: return
	for b in sharks: if b != a and b.state == SLEEP and b.set_ == a.set_: b.twitch = k; b.glare = minf(b.glare + 0.1 * k, 0.95); if _rng.randf() < 0.4: b.yawn_at = t + _rng.randf_range(1.0, 2.5)
func _laps(a) -> float: return float(p.laps) * (0.35 + 0.8 * a.temper.lively) + a.more
## No sun on any of these beds.
func _dark(i: int) -> bool: return not lit.is_valid() or beds[i].all(func(b): return float(lit.call(b[0] + Vector3.UP * 0.15)) <= 0.0)
func _loop_at(q: Vector3) -> float:
	var best := INF; var r := 0.0
	for i in loop.size(): var d := loop[i].distance_squared_to(q); if d < best: best = d; r = float(i)
	return r
func _on_loop(u: float) -> Vector3: var i := int(floorf(u)); return loop[posmod(i, loop.size())].lerp(loop[posmod(i + 1, loop.size())], u - floorf(u))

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

## Round her, not at her: a goal that lies past her is reached along the edge of the room it leaves her, on the side it has begun with (the shy leave more).
func _aside(a, goal: Vector3, room: float) -> Vector3:
	var to: Vector3 = her - a.body.pos; to.y = 0.0; var far := to.length(); var way_: Vector3 = goal - a.body.pos; way_.y = 0.0
	if far > room + 2.5 or absf(her.y - a.body.pos.y) > 2.0: a.past = 0.0; return goal
	var u := clampf(to.dot(way_) / maxf(way_.length_squared(), 0.01), 0.0, 1.0)
	if (way_ * u - to).length() >= room: a.past = 0.0; return goal      # its way is free
	var n := to / maxf(far, 0.05); var side := Vector3(-n.z, 0, n.x); var f: Vector3 = a.body.fwd()
	if a.past == 0.0: a.past = 1.0 if (f * 0.7 + way_.normalized() * 0.3 + ((_mid() - her) * Vector3(1, 0, 1)).limit_length(0.4)).dot(side) >= 0.0 else -1.0      # the way it is going already; in doubt past the bed's side of her: there is water
	var sn := clampf(room / maxf(far, 0.05), 0.0, 1.0); var dir: Vector3 = (n * sqrt(1.0 - sn * sn) + side * a.past * sn).normalized() if far > room else (side * a.past - n * clampf((room - far) / room * 2.0, 0.0, 1.0)).normalized()
	var q: Vector3 = a.body.pos + dir * 2.0; q.y = lerpf(goal.y, minf(goal.y, her.y - 2.0 + 0.7 * a.temper.bold), clampf((room + 2.0 - far) / 1.5, 0.0, 1.0)) if a.state != LOOK else lerpf(a.body.pos.y, goal.y, 0.5); return q      # and low, under her
func _mid() -> Vector3:
	if _middle == Vector3.INF: _middle = Vector3.ZERO; for l in loop: _middle += l / loop.size()
	return _middle
var _middle := Vector3.INF
const FEELS := 1.5                       # m
const NEAR := 0.42                       # m: no nearer to it than this
var press := Callable()                  # (where) -> Vector4(the way out of the rock: x, y, z; how far it is nearer than NEAR, 0 = free)
var feel := Callable()                   # (from, direction) -> Vector4(the rock's face: x, y, z; metres to it that way, FEELS or more when free)
func _room(a) -> float: return 2.7 - 0.9 * a.temper.bold

## The round itself makes room for her: where she hangs on it or close by, it runs past her on the bed's side, where there is water. (Turning aside only when she was near sent a long body, which swims its turns, the wrong way: 0.4 m.)
func _past_her(a, q: Vector3) -> Vector3:
	var room: float = 2.6 - 1.0 * a.temper.bold; var off := q - her; if off.length() >= room: return q
	var to_mid := _mid() - her; var w := smoothstep(0.3, 1.2, to_mid.length()); var n := (off.normalized() * (1.0 - 0.7 * w) + to_mid.normalized() * w); n.y *= 0.4
	return her + n.normalized() * room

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
		ROUND:                                           # over the bed, round and round, at its ease; out of her way and the others'
			v = float(p.round_v) * pace; var step_: float = loop[posmod(int(a.u), loop.size())].distance_to(loop[posmod(int(a.u) + 1, loop.size())])
			var off_: Vector3 = a.body.pos - _past_her(a, _on_loop(a.u))
			if Vector2(off_.x, off_.z).length() < 1.7: a.u += a.turns * dt * v * 1.15 / maxf(step_, 0.05); a.laps += dt * v * 1.15 / maxf(step_, 0.05) / loop.size()
			goal = _past_her(a, _on_loop(a.u)); f = (goal - a.body.pos).normalized(); right = Vector3(-f.z, 0, f.x).normalized()
			for b in sharks:
				if b == a or in_bed(b): continue
				var d: Vector3 = b.body.pos - a.body.pos
				if d.length() < 2.6 and d.dot(f) > -0.3: goal += Vector3.UP * (0.8 if a.length > b.length else -0.3) * (1.0 - d.length() / 2.6)
			if a.t < float(p.leave_s):      # it goes off the way it lay, a body's length low over the sand, and only then up and round: straight up to its round it stood on its tail, folded (a judge, 28 Dec: "a broken shape")
				var off: Vector3 = goal - a.body.pos; goal = a.body.pos + (a.face * 2.2 + Vector3.UP * 0.5).lerp(off, smoothstep(0.4, 1.0, a.t / float(p.leave_s)))
				goal.y = minf(goal.y, a.body.pos.y + 0.45 * Vector2(goal.x - a.body.pos.x, goal.z - a.body.pos.z).length())
			goal = _aside(a, goal, _room(a))
		POKE:
			var h: Vector3 = holes[a.hole].p; var d: Vector3 = h - a.body.pos; d.y = 0.0; goal = h - d.normalized() * 0.45 + Vector3.UP * 0.05; v = 0.55; face = d.normalized(); tip = -0.38 * smoothstep(0.3, 1.2, a.t) if d.length() < 0.9 else 0.0
		LOOK:
			a.ring += dt * 0.42 / 1.35 * pace * 1.45 / float(p.ring_m); goal = her + Vector3(cos(a.ring), -0.15, sin(a.ring)) * float(p.ring_m); v = 0.6 * pace
			if loop.size() > 2: goal = _aside(a, goal, float(p.ring_m) * 0.72)
		SETTLE:
			goal = _lie(a); v = 0.4; face = a.face
			if float(p.glide) > 0.0 and a.leg == 0:      # it comes in from behind its place, along it, so that it lies as it swam
				var in_: Vector3 = goal - a.face * a.length * float(p.glide) + Vector3.UP * 0.55; var d: Vector3 = a.body.pos - in_
				if Vector2(d.x, d.z).length() < 0.6 or a.t > 14.0: a.leg = 1
				else: goal = _aside(a, in_, _room(a)); v = 0.6; face = Vector3.ZERO
	if a.state in [SEARCH, HOME, FLEE]: goal.y = maxf(goal.y, float(floor_y.call(goal.x, goal.z))) + float(p.low)
	if loop.size() > 2 and (a.state == ROUND or a.state == SETTLE and (a.leg == 0 or a.body.pos.distance_to(goal) > 1.6)):      # and her, felt the same way: where the rock leaves it no room beside her it slips by under her
		var from_her: Vector3 = a.body.pos - her; var d := from_her.length(); var room := _room(a) * 1.15
		var g: Vector3 = goal - a.body.pos; var f_: Vector3 = a.body.fwd(); var r_ := Vector3(-f_.z, 0, f_.x); var beside := signf(r_.dot(from_her))
		if d < room + a.length * 0.32 and f_.dot(from_her) < 0.3 * d and g.dot(f_) < 0.2 * g.length() and signf(r_.dot(g)) != beside: goal = a.body.pos + (f_ * 0.3 + r_ * beside) * 2.0      # it turns round on the side away from her: its turn is as wide as she is near
		if d < room: goal = a.body.pos + (goal - a.body.pos).limit_length(2.0) + ((from_her * Vector3(1, 0, 1)).normalized() * 1.5 + Vector3.DOWN * 1.8) * (room - d) / room * 4.0
	if a.body.bend > 0.0 and feel.is_valid():      # the rock beside its nose, felt through the water it pushes ahead: it leans away from it
		var nose: Vector3 = a.body.fwd(); nose.y = 0.0; nose = nose.normalized(); var side := Vector3(-nose.z, 0, nose.x)
		for k in [-1.0, 1.0]:
			var d: float = feel.call(a.body.pos, nose * 0.8 + side * k * 0.6).w
			if d < FEELS: goal = a.body.pos + (goal - a.body.pos).limit_length(2.0) - side * k * (FEELS - d) * 2.5
	a.body.bend = a.length * 0.32 if loop.size() > 2 and (a.state in [ROUND, LOOK] or a.state == SETTLE and (a.leg == 0 or a.body.pos.distance_to(a.bed) > 0.8)) else 0.0      # it swims its turns; before, it folded up on the spot
	a.body.gap = 0.0 if a.state == SETTLE and (a.leg == 1 or float(p.glide) <= 0.0) or a.state == SLEEP else 0.25
	var solid: bool = a.body.bend > 0.0 and feel.is_valid(); var was: Vector3 = a.body.pos
	if solid and feel.call(was, a.body.fwd()).w < 0.8: a.body.bend = 0.0      # its nose is at the rock: it folds round, on the spot
	a.body.step(dt, goal, v, floor_y, [], face, tip, fast)
	if a.state == SLEEP: a.body.shift(a.body.pos - was)      # moved in its sleep, by one that squeezes in: the whole of it, not nose first (its way then stood upright, and it rose with its head thrown back)
	if loop.size() > 2 and (a.state == SLEEP and a.t < 12.0 or a.state == SETTLE and a.body.pos.distance_to(a.bed) < 1.2):      # it sinks onto the sand along its whole length, not only where its nose is (it slept as an arch)
		var over_: float = maxf(0.0, _lie(a).y - float(floor_y.call(a.bed.x, a.bed.z))); var k := 1.0 - exp(-0.7 * dt); var tr: PackedVector3Array = a.body.trail
		for i in range(1, tr.size()): tr[i].y = lerpf(tr[i].y, float(floor_y.call(tr[i].x, tr[i].z)) + over_, k * minf(1.0, i * 0.12))
		a.body.trail = tr
	if solid:
		var h: Vector4 = press.call(a.body.pos)      # and rock is rock: what of its way goes into it is taken off, and it is eased away
		if h.w > 0.0: var n_ := Vector3(h.x, h.y, h.z); var in_: float = (a.body.pos - was).dot(n_); a.body.pos += n_ * (maxf(-in_, 0.0) + h.w * minf(dt * 3.0, 1.0)); a.body.vel -= n_ * minf(a.body.vel.dot(n_), 0.0)

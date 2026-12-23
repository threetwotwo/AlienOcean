## M35 Lives, the lamps 0.1.0 (23 Dec 2026): flashlight fish in a black cave. Each carries a light under its eye that it opens and shuts, and
## in the dark that light is all the others see of it. Nobody leads and nobody is told anything. Each fish knows:
##   the lights   the open lights within sees_m; one that stays open long is a fish that feeds, and worth going to
##   the food     crumbs in the light of its own lamp, a hand's breadth off
##   the water    fast movement: hers (reach() of core/m08_wary), and that of a neighbour that bolts beside it; in the dark it listens, and hears
##                her rushing about from hear_m off
## Disturbed they blink fast and close up; too near, they shut the light and slip to the wall. After a while the boldest opens again, and a light
## that is seen brings the next. Food drifts through with the water. Nothing draws them to her: they stop minding her.
## Real and ours: sandboxes/grey_grotto/PASS.md. Engine-free, seeded, fixed step. The room is a set of spheres of free water.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum {SEARCH, FEED, DARK}
const DOING := ["looking for food by their own light", "feeding, their lights held open", "gone dark"]
const DEF := {"n": 44, "sees_m": 4.0, "crumb_m": 0.55, "open_s": 0.35, "shut_s": 0.25, "fast_open": 0.234, "fast_shut": 0.069, "feed_open": 1.6, "feed_shut": 0.12, "long_s": 0.7, "calls": 5.0,
	"near_m": 1.1, "cruise": 0.27, "keen": 0.5, "burst": 1.7, "gap": 0.24, "fid_m": 1.5, "still_k": 0.22, "warn_k": 1.9, "rush_k": 3.6, "trust_s": 22.0, "hold_s": [4.0, 7.0], "alone_s": 9.0, "hear_m": 16.0, "answer": 5.0,
	"clouds": 9, "cloud_r": 0.4, "meal": 60.0, "flow": 0.07}

var p := {}
var n := 0
var rooms: Array = []                  # [centre, radius]
var way := PackedVector3Array()        # how the water goes through: in .. out
var pos := PackedVector3Array(); var vel := PackedVector3Array(); var state := PackedInt32Array()
var lit := PackedByteArray()           # the light is open now
var held := PackedFloat32Array()       # s this light has been open or shut
var lag := PackedFloat32Array()        # s since each one last moved: a drawing adds vel * lag
var clouds: Array = []                 # {pos, food, i, off}
var t := 0.0
var trust := 0.0
var warned := 0.0                      # share of them blinking fast
var her := Vector3(0, 1e6, 0)
var her_v := 0.0
var see := true; var calls := true      # for tests: what if they could not
var blinks := 0
var last_scared := 0
var _until := PackedFloat32Array(); var _hold := PackedFloat32Array(); var _fuse := PackedFloat32Array(); var _hurry := PackedFloat32Array(); var _warn := PackedFloat32Array()
var _goal := PackedVector3Array(); var _push := PackedVector3Array(); var _want := PackedVector3Array(); var _nook := PackedVector3Array(); var _room := PackedInt32Array(); var _at := PackedInt32Array(); var _next := PackedFloat32Array(); var nature := {}      # {bold, lively, curious}: one of each per fish (nature.gd)
var _rng := RandomNumberGenerator.new(); var _look := 0.0; var _half := 0; var _bolting := 0.0; var _blink := 0.0
const BEAT := 1.0 / 30.0

## place: {rooms: [[centre, radius], ...] each touching the next ones, way: [Vector3, ...]}
func setup(place: Dictionary, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; n = int(p.n); rooms = place.rooms; way = PackedVector3Array(place.way)
	for a in [pos, vel, _goal, _push, _want, _nook]: a.resize(n)
	for a in [held, lag, _until, _hold, _fuse, _hurry, _warn, _next]: a.resize(n)
	nature = Nature.group(seed_, n, p.get("named", {})); state.resize(n); lit.resize(n); _room.resize(n); _at.resize(n)
	var first := _rng.randi() % rooms.size()
	for i in n:
		_room[i] = first; pos[i] = rooms[first][0] + _ball(rooms[first][1] * 0.6); lit[i] = i % 2; _until[i] = _rng.randf() * 0.4; lag[i] = BEAT * (i % 4) / 4.0; _at[i] = -1
		var best := Vector3.ZERO; var off := -INF
		for k in 12:                                   # a place at the wall: as far from the middles of the room as it finds
			var r: Array = rooms[_rng.randi() % rooms.size()]; var q: Vector3 = r[0] + _ball(1.0).normalized() * (r[1] - 0.1); var d := INF
			for s in rooms: d = minf(d, q.distance_to(s[0]) - s[1])
			if d > off and q.distance_to(pos[i]) < 14.0: off = d; best = q
		_nook[i] = best if off > -INF else pos[i]; _wander(i)
	for k in int(p.clouds): clouds.append({"i": 0, "pos": way[0], "off": Vector3.ZERO, "food": 0.0}); _new_cloud(clouds[k], _rng.randf())

func _ball(r: float) -> Vector3: return Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * r * pow(_rng.randf(), 1.0 / 3.0)
func _wander(i: int) -> void: var r: Array = rooms[_rng.randi() % rooms.size()]; _goal[i] = r[0] + _ball(r[1] * 0.75); _next[i] = t + _rng.randf_range(8.0, 16.0)

func _new_cloud(c: Dictionary, along := 0.0) -> void:
	c.i = mini(int(along * (way.size() - 1)), way.size() - 2); c.pos = way[c.i].lerp(way[c.i + 1], fmod(along * (way.size() - 1), 1.0)); c.off = _ball(1.9) * Vector3(1, 0.7, 1); c.pos = inside(c.pos + c.off, 0.4); c.food = float(p.meal); c.i += 1

## The nearest place to q that is free water, `off` from its edge.
func inside(q: Vector3, off := 0.0) -> Vector3:
	var best := INF; var at := q
	for r in rooms:
		var d: Vector3 = q - r[0]; var l := d.length(); var o: float = l - (float(r[1]) - off)
		if o <= 0.0: return q
		if o < best: best = o; at = r[0] + d / l * (r[1] - off)
	return at
func outside(q: Vector3) -> float:
	var o := INF
	for r in rooms: o = minf(o, q.distance_to(r[0]) - r[1])
	return maxf(0.0, o)

func open_count() -> int: return lit.count(1)
func dark_share() -> float: return float(state.count(DARK)) / n

func step(dt: float, her_: Vector3, her_v_: float) -> void:
	t += dt; her = her_; her_v = her_v_; _look += dt
	_blink += dt
	if _blink >= BEAT - 1e-5: _lights(_blink); _blink = 0.0
	for c in clouds: _drift(c, dt)
	if _look >= 0.0999: _think(_look); _look = 0.0
	for i in n:
		var l := lag[i] + dt
		if l >= BEAT - 1e-5: _swim(i, l); l = 0.0
		lag[i] = l

func _lights(dt: float) -> void:                      # open, shut, open
	for i in n:
		held[i] += dt
		if _fuse[i] > 0.0:
			_fuse[i] -= dt
			if _fuse[i] <= 0.0: _bolt(i)
		if state[i] == DARK: continue
		if held[i] >= _until[i]:
			lit[i] = 1 - lit[i]; held[i] = 0.0; blinks += lit[i]; var fast := _warn[i] > 0.5; var o: float = p.fast_open if fast else p.feed_open if state[i] == FEED else p.open_s; var s: float = p.fast_shut if fast else p.feed_shut if state[i] == FEED else p.shut_s
			_until[i] = (o if lit[i] == 1 else s) * _rng.randf_range(0.75, 1.25) / Nature.pace_k(nature.lively[i])

func _drift(c: Dictionary, dt: float) -> void:
	var to: Vector3 = inside(way[c.i] + c.off, 0.4) - c.pos; var l := to.length(); var v: float = p.flow
	c.pos += to / maxf(l, 1e-3) * v * dt
	if l < 0.3:
		if c.i + 1 < way.size(): c.i += 1
		else: _new_cloud(c)
	if c.food <= 0.0: _new_cloud(c)

## Ten times a second, half of them each time.
func _think(dt: float) -> void:
	_half = 1 - _half; var dt2 := dt * 2.0
	var reach := Wariness.reach(her_v, trust, p); var warn := reach * float(p.warn_k); var hear := maxf(warn, float(p.hear_m)); var fast := her_v > float(p.calm_v); var near := INF; var scared: Array = []; var nwarn := 0; var shine := PackedInt32Array(); var shut := PackedInt32Array(); var sees: float = p.sees_m; var gap: float = p.gap; var long: float = p.long_s; var near2 := pow(float(p.near_m), 2.0)
	for j in n:
		if see and lit[j] == 1: shine.append(j)
		else: shut.append(j)
	var gap2 := gap * gap; var sees2 := sees * sees
	for i in range(_half, n, 2):
		var me := pos[i]; var h := me.distance_to(her); near = minf(near, h); var push := Vector3.ZERO
		if fast and h < reach * Nature.MOST and state[i] != DARK and h < reach * Nature.mine(trust, p.trust_k, nature.bold[i], nature.curious[i]): scared.append(i)
		if fast and h < hear and state[i] == DARK and _hold[i] < float(p.hold_s[0]): _hold[i] = _hold_time()      # still at it: the wait begins again
		var room := maxf(0.55, reach * 0.8)
		if h < room: push += (me - her) / maxf(h, 0.05) * 1.6 * (1.0 - h / room)      # it bends round her
		_warn[i] = 1.0 if fast and h < warn else maxf(0.0, _warn[i] - dt2 * 0.5)
		if state[i] == DARK:
			_hold[i] -= dt2
			if _hold[i] <= 0.0:                          # it dares again; a light it sees makes it dare much sooner
				var other := false
				if see:
					for j in shine: if pos[j].distance_squared_to(me) < sees2: other = true; break
				if _rng.randf() < dt2 * (float(p.answer) if other else 1.0) / float(p.alone_s) * (0.4 + 1.2 * nature.bold[i]) and not (fast and h < hear): state[i] = SEARCH; lit[i] = 1; held[i] = 0.0; _until[i] = 0.8; blinks += 1; _wander(i)
			_push[i] = push; _want[i] = _nook[i]; continue
		# the others: only what shines, and the one that brushes past
		var sum := Vector3.ZERO; var w := 0.0; var go := Vector3.ZERO
		for j in shut:                                   # felt, not seen
			var d := me - pos[j]; var l2 := d.length_squared()
			if l2 < gap2 and j != i: var l := sqrt(l2); push += d / maxf(l, 0.02) * 0.6 * (1.0 - l / gap)
		for j in shine:
			var d := pos[j] - me; var l2 := d.length_squared()
			if l2 > sees2 or j == i: continue
			if l2 < gap2: var l := sqrt(l2); push -= d / maxf(l, 0.02) * 0.6 * (1.0 - l / gap)
			var k := 1.0 / (0.4 + l2); var steady := calls and held[j] > long      # that one feeds
			if steady: k *= float(p.calls)
			w += k; go += vel[j] * k
			if steady or l2 > near2 or _warn[i] > 0.5: sum += d * k      # the ones close by are company enough: it goes after those farther off
		if w > 0.0: sum /= w; go /= w
		# the food in its own light
		_at[i] = -1
		if lit[i] == 1 or state[i] == FEED:
			for k in clouds.size(): if clouds[k].pos.distance_to(me) < float(p.crumb_m) + float(p.cloud_r) and clouds[k].food > 0.0: _at[i] = k; break
		var was := state[i]; state[i] = FEED if _at[i] >= 0 and _warn[i] <= 0.5 else SEARCH
		if state[i] == FEED: clouds[_at[i]].food -= dt2; if was != FEED: if lit[i] == 1: _until[i] = float(p.feed_open)
		if t > _next[i] or me.distance_to(_goal[i]) < 0.8: _wander(i)
		var own := (_goal[i] - me).limit_length(1.0)
		_want[i] = me + own * (0.7 if w > 0.0 else 1.0) + sum.limit_length(2.0) * (0.9 if _warn[i] <= 0.5 else 1.8) + go * 0.8
		if state[i] == FEED: _want[i] = clouds[_at[i]].pos + Vector3(sin(t * 0.9 + i), sin(t * 1.1 + i * 2.0), cos(t * 0.8 + i * 1.7)) * float(p.cloud_r)
		_push[i] = push; nwarn += int(_warn[i] > 0.5)
	_bolting = maxf(0.0, _bolting - dt)
	for i in scared: _startle(i, 0.05, 0.35)
	if last_scared > 0 or _bolting > 0.0: for i in n:    # a bolting fish is felt a body or two away, and the next one goes
		if _hurry[i] > 0.8:
			for j in n: if state[j] != DARK and _fuse[j] <= 0.0 and pos[j].distance_squared_to(pos[i]) < 1.0: _startle(j, 0.1, 0.35)
	warned = lerpf(warned, float(nwarn) * 2.0 / n, 0.4)
	trust = Wariness.company(trust, near, her_v, float(last_scared) / n, dt * (1.0 - dark_share()), p); last_scared = 0      # one that hides in the dark does not get to know her

func _startle(i: int, a: float, b: float) -> void: if state[i] != DARK and _fuse[i] <= 0.0: _fuse[i] = _rng.randf_range(a, b)      # it takes a moment
func _find_room(i: int, me: Vector3) -> void:
	var best := INF
	for k in rooms.size():
		var o: float = me.distance_to(rooms[k][0]) - rooms[k][1]
		if o < best: best = o; _room[i] = k
func _hold_time() -> float: return _rng.randf_range(p.hold_s[0], p.hold_s[1])
func _bolt(i: int) -> void:
	if state[i] == DARK: return
	state[i] = DARK; lit[i] = 0; held[i] = 0.0; _hold[i] = _hold_time() * lerpf(1.0, 0.7, trust); _hurry[i] = 1.0; _at[i] = -1; last_scared += 1; _bolting = 0.4

func _swim(i: int, dt: float) -> void:
	_hurry[i] = maxf(0.0, _hurry[i] - dt)
	var me := pos[i]; var v: float = p.burst if _hurry[i] > 0.0 else 0.35 if state[i] == DARK else float(p.keen if _want[i].distance_to(me) > 1.3 or _warn[i] > 0.5 else p.cruise) * Nature.pace_k(nature.lively[i])
	var to := _want[i] - me; var d := to.length()
	if state[i] == DARK and _hurry[i] > 0.0: to += (me - her).normalized() * 2.0; d = to.length()
	var want := to / maxf(d, 1e-3) * minf(v, d * 1.4) + _push[i]
	var q := me + want * 0.5; var ro: Array = rooms[_room[i]]      # the part of the room it is in, remembered
	if q.distance_squared_to(ro[0]) > pow(ro[1] - 0.25, 2.0): want = (inside(q, 0.25) - me) / 0.5; _find_room(i, me)      # it feels the wall and turns along it
	vel[i] = vel[i].lerp(want.limit_length(2.2), 1.0 - exp(-(6.0 if _hurry[i] > 0.0 else 1.6 if lit[i] == 1 else 3.2) * dt)); me += vel[i] * dt      # they turn while the light is shut
	pos[i] = me if me.distance_squared_to(ro[0]) < ro[1] * ro[1] else inside(me)

## What a camera would film: the lit ones nearest the middle of its view. Dark ones cannot be filmed.
func focus(eye: Vector3, fwd: Vector3, k := 10) -> Dictionary:
	var best: Array = []
	for i in n:
		if state[i] == DARK: continue
		var d := pos[i] - eye; var l := d.length()
		if l < 0.3 or fwd.dot(d) / l < 0.5: continue
		var q := l * (1.0 + 3.0 * acos(clampf(fwd.dot(d) / l, -1.0, 1.0)))
		if best.size() < k or q < best[-1][0]:            # kept in order, the k best only
			var a := best.size()
			while a > 0 and best[a - 1][0] > q: a -= 1
			best.insert(a, [q, i])
			if best.size() > k: best.pop_back()
	if best.size() < 3: return {}
	var c := Vector3.ZERO; var m := mini(k, best.size()); var feed := 0; var wary := 0
	for q in m: c += pos[best[q][1]]; feed += int(state[best[q][1]] == FEED); wary += int(_warn[best[q][1]] > 0.5)
	return {"pos": c / m, "radius": 0.7, "calm": 1.0 - float(wary) / m, "doing": "blinking fast: she is too quick for them" if wary * 2 > m else DOING[FEED] if feed * 2 > m else DOING[SEARCH], "count": m}

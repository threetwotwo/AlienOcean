## The ship comes when she calls 0.1.0 (thread "Design and build the ships", 27 Dec 2026). Prior work: Thalassa v20.19 core/submersible-physics.js startRecall: a point beside the diver, straight at it, pushed aside by balls round the rocks, and
## up and sideways when it was stuck. Here it looks for its way first: a map of how high things stand, felt out cell by cell from the water's top, and the cheapest way over and round them; so it never has to get stuck.
## Engine-free. It never touches the hull: it only says what a driver's hands would do, and core/m09_vessel/submersible.gd moves the boat by that.
##   calls(pos, her)      she calls; again while it comes: it listens anew
##   step(dt, w) -> {} (nobody steers) or the driver's input.  w = {pos, vel, yaw, aim_yaw, aim_pitch: of the hull, her: her middle, water: height of the surface, top_at: Callable(x, z) -> height of the highest solid thing there (-INF: none),
##   feel_at: the same as top_at, but nothing slips past it (may be left out), sees: Callable(from, to) -> bool: nothing solid between, keep: [[Vector3, m], ...] places it stays away from (doors)}
extends RefCounted

const CELL := 1.25            # m
const FEELER := CELL * 0.7072      # m: radius of the ball it feels with where it matters: half the way between two spots across the corner, so that nothing stands between them
const WIDE := 2.2             # m from its middle: how far round it the ground must be low enough (half the hull and a hand's breadth)
const UNDER := 2.15           # m its middle stays over the highest thing below it (the tubes hang 1.6 m down)
const DOORWAY := 2.85         # m over the ground where it waits: she must get in under it
const OVER := 1.9             # m its middle stays under the surface (the lid and Atlas on it)
const NEAR := 3.4; const FAR := 4.3      # m from her, level: where it comes to rest, so that she can climb in from where she is
const CLEAR := 3.2            # m: never nearer to her on its way
const LEVEL := 1.9            # m over or under her at most, where it rests
const FAST := 4.4; const SLOW := 0.8; const SOFT := 0.55      # m/s on open water, m/s beside her, m/s2 it brakes with
const TURN := 0.75; const TIP := 0.30      # rad/s it turns its aim with, rad it dives or climbs with
const ASKS := 36; const LOOKS := 16      # how many spots it feels out, and how many cells it weighs, in one tick
const MOST := 2600            # cells, then it takes the best place it knows
const MOVED := 3.0; const AGAIN := 1.5      # m she has gone since: it looks for a new way; s between two looks

var state := ""               # "" nobody called, "looks" for a way, "comes", "here", "cannot" (as near as it gets)
var path: PackedVector3Array = []; var goal := Vector3.INF; var asked := 0; var felt := 0; var cells := 0; var whole := true
var _top := {}; var _low := {}; var _best := {}; var _from := {}; var _heap := []; var _shut := {}; var _open := false; var _near_cell := Vector2i.ZERO; var _near_d := INF; var _start := Vector2i.ZERO
const NONE := Vector2i(1 << 30, 0); var _ask := NONE; var _ring: Array[Vector2i] = []; var _bad := INF; var _sorted := false      # the place it is feeling out; all it could reach beside her; how bad the best of them is
var _anchor := Vector3.ZERO; var _since := 99.0; var _i := 0; var _stuck := 0.0; var _left := INF; var _tries := 0; var _t := 0.0

func on() -> bool: return state == "looks" or state == "comes"
func stop() -> void: state = ""; path = PackedVector3Array(); goal = Vector3.INF; _open = false

func calls(pos: Vector3, her: Vector3) -> void:
	if not on(): state = "looks"; path = PackedVector3Array(); _t = 0.0
	_tries = 0; _look(pos, her)

func _cell(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
func _look(pos: Vector3, her: Vector3) -> void:
	if _top.size() > 30000: _top.clear(); _low.clear(); _fine.clear(); _fine_low.clear()      # rock and coral stay where they are: what it has felt once it knows
	_best.clear(); _from.clear(); _heap.clear(); _shut.clear(); _anchor = her; _since = 0.0; _start = _cell(pos); _best[_start] = 0.0; _near_d = INF; _near_cell = _start; _open = true; cells = 0; _ask = NONE; _ring.clear(); _bad = INF; _sorted = false
	_push(maxf(0.0, Vector2(her.x - pos.x, her.z - pos.z).length() - FAR), _start)

# the smallest first
func _push(f: float, c: Vector2i) -> void:
	_heap.append([f, c]); var i := _heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1; if _heap[p][0] <= _heap[i][0]: break
		var q = _heap[p]; _heap[p] = _heap[i]; _heap[i] = q; i = p
func _pop() -> Array:
	var out: Array = _heap[0]; var last = _heap.pop_back(); if _heap.is_empty(): return out
	_heap[0] = last; var i := 0
	while true:
		var k := i * 2 + 1; if k >= _heap.size(): break
		if k + 1 < _heap.size() and _heap[k + 1][0] < _heap[k][0]: k += 1
		if _heap[i][0] <= _heap[k][0]: break
		var q = _heap[k]; _heap[k] = _heap[i]; _heap[i] = q; i = k
	return out

## how low its middle may go over a cell: UNDER over the highest thing within its width
func _floor(c: Vector2i, w: Dictionary) -> float:
	if _low.has(c): return _low[c]
	var h := -INF; var n := ceili((WIDE + 0.5 * CELL) / CELL)
	for a in range(-n, n + 1): for b in range(-n, n + 1):
		if Vector2(a, b).length() * CELL > WIDE + 0.5 * CELL: continue      # what stands between two spots counts too
		var q := c + Vector2i(a, b)
		if not _top.has(q): _top[q] = float(w.top_at.call(q.x * CELL, q.y * CELL)); asked += 1; _budget -= 1
		h = maxf(h, _top[q])
	_low[c] = h; return h
var _budget := 0
## the same for the stretch it is about to go over, and for the place where it will rest, felt out with something as wide as the spots are apart (w.feel_at, dear: a few in a tick): a thin branch stands between two rays
var _fine := {}; var _fine_low := {}; var _dear := 0; const DEAR := 2      # each costs up to 2.4 ms close over a reef
func _surely(c: Vector2i, w: Dictionary) -> float:
	if _fine_low.has(c): return _fine_low[c]
	var h := _floor(c, w); if not w.has("feel_at"): return h
	var n := ceili(WIDE / CELL); var all := true
	for a in range(-n, n + 1): for b in range(-n, n + 1):
		if Vector2(a, b).length() * CELL > WIDE: continue
		var q := c + Vector2i(a, b)
		if not _fine.has(q):
			if _dear <= 0: all = false; continue
			_fine[q] = float(w.feel_at.call(q.x * CELL, q.y * CELL)); _dear -= 1; felt += 1
		h = maxf(h, _fine[q])
	if all: _fine_low[c] = h
	return h

func _rest(c: Vector2i, low: float, her: Vector3, w: Dictionary) -> Vector3:      # may it wait here for her? the place, or INF
	var p := Vector3(c.x * CELL, 0.0, c.y * CELL); var d := Vector2(p.x - her.x, p.z - her.z).length()
	if d < NEAR or d > FAR or low + DOORWAY > w.water - OVER: return Vector3.INF
	p.y = clampf(her.y + 0.4, low + DOORWAY, w.water - OVER)
	return p if absf(p.y - her.y) < LEVEL and w.sees.call(her, p) else Vector3.INF

func _search(w: Dictionary) -> void:
	_budget = ASKS; var last := cells + LOOKS; var her := _anchor; var highest: float = w.water - OVER
	if _ask != NONE:      # it feels a place out with care before it settles on it: a thin branch stands between two rays, and over the domes the ship ended 4.6 m above her
		_dear = 1; var sure := _surely(_ask, w); if _dear <= 0: return      # (nothing else in a tick in which it felt)
		var r := _rest(_ask, sure, her, w); if r != Vector3.INF: _done(_ask, r, w); return
		_ask = NONE
	while _budget > 0 and cells < last and _ask == NONE:
		if _heap.is_empty() or cells > MOST: _least_bad(w); return
		var top: Array = _pop(); var c: Vector2i = top[1]; if _shut.has(c): continue      # a better way to it was found already
		_shut[c] = true; var low := _floor(c, w); cells += 1; var g: float = _best[c]; var p := Vector3(c.x * CELL, clampf(her.y, minf(low + DOORWAY, highest), highest), c.y * CELL)
		var r := _rest(c, low, her, w)
		if r != Vector3.INF:
			if not w.has("feel_at"): _done(c, r, w); return
			_ask = c
		var far := Vector2(p.x - her.x, p.z - her.z).length()
		if low + DOORWAY <= highest and far >= NEAR and far < FAR + 0.8: _ring.append(c)
		if low + DOORWAY <= highest and p.distance_to(her) < _near_d and far >= NEAR + 0.35: _near_d = p.distance_to(her); _near_cell = c
		for s: Vector2i in STEPS:
			var q: Vector2i = c + s; var at := Vector3(q.x * CELL, 0.0, q.y * CELL)
			if Vector2(at.x - her.x, at.z - her.z).length() < CLEAR: continue
			var shut := false
			for k in w.get("keep", []): shut = shut or Vector2(at.x - k[0].x, at.z - k[0].z).length() < float(k[1])
			if shut and c != _start: continue
			var l2 := _floor(q, w); if l2 + UNDER > highest and q.distance_squared_to(_start) > 5: continue
			var g2 := g + Vector2(s).length() * CELL * (1.0 + 0.5 * smoothstep(3.0, 0.0, highest - l2 - UNDER)) + 1.2 * maxf(0.0, l2 - low) + 1.5 * maxf(0.0, FAR - Vector2(at.x - her.x, at.z - her.z).length())      # up costs a little, and close under the surface too: it is a sea boat, not a duck; and it goes round her with room to spare, for she floats about
			if g2 < float(_best.get(q, INF)) - 1e-4: _best[q] = g2; _from[q] = c; _push(g2 + maxf(0.0, Vector2(at.x - her.x, at.z - her.z).length() - FAR), q)
## no place is quite as it wants it: of all it can reach beside her, felt out with care (one in a tick), the one nearest to her height from where they see each other
func _badness(c: Vector2i, floor_: float, w: Dictionary) -> float: return absf(minf(maxf(_anchor.y + 0.4, floor_ + DOORWAY), w.water - OVER) - _anchor.y) + 0.04 * float(_best[c])
func _least_bad(w: Dictionary) -> void:
	if not _sorted:
		_sorted = true; var by := {}
		for q in _ring: by[q] = _badness(q, _low[q], w)
		_ring.sort_custom(func(a, b): return by[a] > by[b])
	if _ring.is_empty() or _badness(_ring[-1], _low[_ring[-1]], w) >= _bad: _done(_near_cell, Vector3.INF, w); return      # felt out, a place is never lower than the rays say: the others cannot be better
	var c: Vector2i = _ring[-1]; _dear = 1; var sure := _surely(c, w); if w.has("feel_at") and not _fine_low.has(c): return
	var bad := _badness(c, sure, w); var p := Vector3(c.x * CELL, minf(maxf(_anchor.y + 0.4, sure + DOORWAY), w.water - OVER), c.y * CELL)
	if sure + UNDER <= w.water - OVER and bad < _bad and w.sees.call(_anchor, p): _bad = bad; _near_cell = c
	_ring.pop_back()
## it is with her although the place is not quite as it wants it: she can climb in
func _with_her(w: Dictionary) -> bool: return Vector2(w.her.x - w.pos.x, w.her.z - w.pos.z).length() < FAR + 0.8 and absf(w.pos.y - w.her.y) < LEVEL + 1.0 and w.sees.call(w.her, w.pos)
const HEAVES := 0.08      # rad of nose up for each m/s it rises
const STEPS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

func _done(c: Vector2i, rest: Vector3, w: Dictionary) -> void:
	_open = false; whole = rest != Vector3.INF
	var pos: Vector3 = w.pos
	if not whole: rest = Vector3(c.x * CELL, clampf(_anchor.y, minf(_fine_low.get(c, _floor(c, w)) + DOORWAY, w.water - OVER), w.water - OVER), c.y * CELL)
	if not whole and rest.distance_to(_anchor) > pos.distance_to(_anchor) - 1.0: state = "here" if _with_her(w) else "cannot"; path = PackedVector3Array(); goal = Vector3.INF; return
	var k: Array[Vector2i] = [c]
	while _from.has(k[-1]) and k[-1] != _start: k.append(_from[k[-1]])
	k.reverse(); var p := PackedVector3Array([pos]); var i := 0
	while i < k.size() - 1:      # leave out every corner that a straight line can do without
		var j := k.size() - 1
		while j > i + 1 and not _straight(k[i], k[j], w): j -= 1
		p.append(Vector3(k[j].x * CELL, 0.0, k[j].y * CELL)); i = j
	p[-1] = rest if p.size() > 1 else p[-1]; if p.size() == 1: p.append(rest)
	path = p; goal = rest; _i = 1; state = "comes"; _stuck = 0.0; _left = INF

func _straight(a: Vector2i, b: Vector2i, w: Dictionary) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)); var most := maxf(_floor(a, w), _floor(b, w)) + 0.6
	var her := Vector2(_anchor.x, _anchor.z); var room := maxf(CLEAR, minf(FAR, minf((Vector2(a) * CELL).distance_to(her), (Vector2(b) * CELL).distance_to(her))) - 0.3)
	for i in range(1, n):
		var c := Vector2i((Vector2(a).lerp(Vector2(b), float(i) / n)).round())
		if not _low.has(c) or _low[c] > most or (Vector2(c) * CELL).distance_to(her) < room: return false
	return true

func step(dt: float, w: Dictionary) -> Dictionary:
	if state == "": return {}
	_since += dt; _t += dt; var her: Vector3 = w.her
	if on() and not _open and _since > AGAIN and her.distance_to(_anchor) > MOVED: _look(w.pos, her)      # she has swum on
	if _open: _search(w)
	if state != "comes": return {"up": clampf(-(w.vel as Vector3).y, -0.4, 0.4)} if state == "looks" else {}
	return _hands(dt, w)

var bend_v := FAST
func _past(flat: Vector2) -> bool:      # this corner is behind it
	var a := Vector2(path[_i - 1].x, path[_i - 1].z); var b := Vector2(path[_i].x, path[_i].z); return flat.distance_to(b) < 0.7 or (flat - b).dot(b - a) > 0.0
## what a careful driver does with the sticks
func _hands(dt: float, w: Dictionary) -> Dictionary:
	var pos: Vector3 = w.pos; var vel: Vector3 = w.vel; var flat := Vector2(pos.x, pos.z)
	while _i < path.size() - 1 and _past(flat): _i += 1
	var a := Vector2(path[_i - 1].x, path[_i - 1].z); var b := Vector2(path[_i].x, path[_i].z); var leg := (b - a).normalized(); var gone := (flat - a).dot(leg); var left := flat.distance_to(b); var corner := INF
	if _i < path.size() - 1: corner = left; var bend := absf(leg.angle_to(Vector2(path[_i + 1].x, path[_i + 1].z) - b)); bend_v = lerpf(FAST, 0.7, smoothstep(0.15, 1.2, bend))
	var to := a + leg * minf(gone + 2.6, a.distance_to(b)) - flat      # it keeps to the line between two corners, for that is what it looked at
	for i in range(_i, path.size() - 1): left += Vector2(path[i].x, path[i].z).distance_to(Vector2(path[i + 1].x, path[i + 1].z))
	# how high: over everything under the next stretch of the way, and on toward the height it will wait at
	_dear = DEAR; if left < 14.0 and _i == path.size() - 1: goal.y = minf(maxf(goal.y, _surely(_cell(goal), w) + DOORWAY), w.water - OVER)
	var dir := to.normalized() if to.length() > 0.3 else leg; var speed := Vector2(vel.x, vel.z).length(); var high := -INF; var n := maxi(1, ceili((2.0 + speed * 2.2) / CELL)); var d := 0.0
	for i in n + 1:
		d = minf(i * CELL, left); var c := _cell(Vector3(flat.x + dir.x * d, 0, flat.y + dir.y * d)); high = maxf(high, _surely(c, w) + UNDER)
	var y := minf(maxf(high, lerpf(goal.y, maxf(goal.y, pos.y), smoothstep(4.0, maxf(14.0, 4.0 + 2.4 * (pos.y - goal.y)), left))), w.water - OVER)      # from high up it begins to sink sooner, so that it is slow when it reaches her
	var climb := y - pos.y; var her_d: float = Vector2(w.her.x, w.her.z).distance_to(flat)
	var want := minf(FAST, sqrt(2.0 * SOFT * maxf(left - 0.2, 0.0)) + 0.05); want = minf(want, SLOW + 0.30 * maxf(her_d - FAR, 0.0))
	var yaw := atan2(-dir.x, -dir.y) if to.length() > 0.5 else float(w.yaw); var err := wrapf(yaw - float(w.yaw), -PI, PI)
	if corner < INF: want = minf(want, sqrt(bend_v * bend_v + 2.0 * SOFT * maxf(corner - 0.5, 0.0)))      # slowly round a corner
	want *= clampf(1.25 - absf(err) / 0.9, 0.0, 1.0)      # it turns first, then it goes
	want *= clampf(1.0 - (climb - 0.5) / 1.6, 0.0, 1.0)      # and before a rise it goes up first
	want *= lerpf(clampf(1.0 + (climb + 0.8) / 2.5, 0.35, 1.0), 1.0, smoothstep(9.0, 14.0, her_d))      # near her it does not come down on her from a height: it waits until it has sunk
	if her_d < CLEAR and dir.dot(Vector2(w.her.x, w.her.z) - flat) > 0.0: want = 0.0      # she has swum before it
	var f := Vector2(-sin(w.yaw), -cos(w.yaw)); var ahead := Vector2(vel.x, vel.z).dot(f)
	var gently := lerpf(0.35, 1.0, smoothstep(6.0, 12.0, her_d))      # beside her it sinks slowly too
	var pitch := clampf(lerpf(HEAVES * vel.y, atan2(climb, 5.0), smoothstep(0.6, 2.0, ahead)), -TIP, TIP)      # it lifts its nose as it rises on the spot: a body that heaves itself up, not a lift
	var got := left < 0.35 and absf(climb) < 0.4
	if got:
		if whole and Vector2(w.her.x, w.her.z).distance_to(flat) > FAR + 0.8: _look(pos, w.her); state = "looks"      # she has drifted on meanwhile
		else: state = "here" if whole or _with_her(w) else "cannot"      # over a high reef no place is quite as it wants it, but this is with her, and she can climb in
		path = PackedVector3Array()
	# not a step nearer for a while: something it did not know about. It looks again
	if left < _left - 0.25: _left = left; _stuck = 0.0
	else: _stuck += dt
	if _stuck > 6.0:
		_stuck = 0.0; _left = INF; _tries += 1
		if _tries > 3: state = "cannot"; path = PackedVector3Array()
		else: _look(pos, w.her)
	return {"forward": clampf(want / 5.7 + 0.45 * (want - ahead), -1.0, 1.0), "up": clampf(0.9 * climb - 0.35 * vel.y, -gently, gently), "yaw_delta": clampf(wrapf(yaw - float(w.aim_yaw), -PI, PI), -TURN * dt, TURN * dt), "pitch_delta": clampf(pitch - float(w.aim_pitch), -0.5 * dt, 0.5 * dt)}

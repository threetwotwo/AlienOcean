## M35 Lives, the night shift 0.1.0 (22 Dec 2026): fish that hang in a cave by day, gather at its door as the light falls, stream out together
## to feed over the reef, and come home at first light. Nothing here knows the time. Each fish knows the light where it is, its neighbours
## and her:
##   the light   every fish has its own light at which it dares to go to the door, to leave, and at which it must be home
##   the others  one that sees others leave dares it in more light (follow): so the first few pull the rest out with them, and it is a burst
##   her         reach() of core/m08_wary: rushing at the door sends the near ones back in, and the fright passes from fish to fish
## Real: Hobson 1972 (soldierfish burst from their caves 30 to 35 min after sunset), Koeda et al. 2021 (sweepers gather at the mouth first and
## seem to wait for one to lead). The share of light at the door, how far a follower dares, and the fright are our guesses.
## Engine-free, seeded, fixed step. The way out is a line of points with a width; it belongs to the place, not to the fish.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum {HANG, DOOR, GO, FEED, BACK}
const DOING := ["hanging in the dark", "waiting at the door for the dark", "streaming out into the night", "picking food from the night water", "coming home at first light"]
const DEF := {"n": 120, "gather_lux": 1.2, "go_lux": 0.09, "home_lux": 0.35, "spread": 0.35, "follow": 3.0, "sees_m": 2.6, "slow": 0.25, "cruise": 0.95, "burst": 1.7,
	"fid_m": 2.4, "still_k": 0.32, "trust_s": 20.0, "hold_s": [6.0, 12.0], "again": 0.45, "gap": 0.28, "her_m": 0.55}

var p := {}
var n := 0
var way := PackedVector3Array()        # door .. open water
var wide := PackedFloat32Array()
var kd := 0.08                         # 1/m: how fast the water takes the light
var level := 0.0                       # y of the surface
var hang_share := 0.03                 # of the open sky's light: deep under the roof
var door_share := 0.3                  # at the door
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var state := PackedInt32Array()
var t := 0.0
var trust := 0.0
var last_scared := 0
var her := Vector3(0, 1e6, 0)
var her_v := 0.0
var _hang := PackedVector3Array(); var _door := PackedVector3Array(); var _feed := PackedVector3Array(); var _lane := PackedVector3Array()
var nature := {}                       # {bold, lively, curious}: one of each per fish (nature.gd)
var _dare := PackedFloat32Array()      # x its lights: the bold go in more light
var _i := PackedInt32Array()           # next point of the way
var _hold := PackedFloat32Array()      # s until it dares again
var _wary := PackedFloat32Array()      # how often it was frightened lately (fades in 40 s): each time it waits longer
var _fast := PackedFloat32Array()      # s of hurry left
var _push := PackedVector3Array()      # from its neighbours and from her
var _look := 0.0; var _half := 0; var _stir := PackedFloat32Array(); var _ph := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var lag := PackedFloat32Array()        # s since each one last moved: a drawing adds vel * lag
const FLAT := Vector3(1.0, 0.6, 1.0)      # the stream is wider than it is high
const BEAT := 1.0 / 30.0               # s: they move 30 times a second, not all on the same step; the ones asleep in the dark 10 times

## place: {hang: [centre, radius], way: [[Vector3, width], ...], feed: [Vector3...], level, kd, hang_share, door_share}
func setup(place: Dictionary, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_
	n = int(p.n); level = place.level; kd = place.kd; hang_share = place.get("hang_share", hang_share); door_share = place.get("door_share", door_share)
	for w in place.way: way.append(w[0]); wide.append(float(w[1]))
	for a in [pos, vel, _hang, _door, _feed, _lane, _push]: a.resize(n)
	for a in [_dare, _hold, _fast, _ph, lag, _stir, _wary]: a.resize(n)
	state.resize(n); _i.resize(n); nature = Nature.group(seed_, n, p.get("named", {}))
	for i in n:
		_dare[i] = exp(Nature.far_out(nature.bold[i]) * float(p.spread)); _ph[i] = _rng.randf() * TAU
		_lane[i] = _ball(1.0); _hang[i] = place.hang[0] + _ball(1.0) * (place.hang[1] as Vector3); _door[i] = way[0] + _ball(1.0) * wide[0] * Vector3(1.0, 0.75, 1.0)
		_feed[i] = place.feed[_rng.randi() % place.feed.size()] + _ball(1.0) * Vector3(1.6, 0.5, 1.6)
		pos[i] = _hang[i]; state[i] = HANG; lag[i] = BEAT * (i % 4) / 4.0

func _ball(r: float) -> Vector3:
	var v := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
	return v * r * pow(_rng.randf(), 1.0 / 3.0)

## The light on a fish's eye at a place, from the light on the sea (lux).
func eye_lux(sky: float, at: Vector3, share: float) -> float: return sky * exp(-kd * maxf(0.0, level - at.y)) * share

func count(s: int) -> int: return state.count(s)
func out_share() -> float: return float(count(FEED) + state_past(2)) / n
## how many are on their way beyond point k (k 2 = out of the shade)
func state_past(k: int) -> int:
	var c := 0
	for i in n: if state[i] == GO and _i[i] >= k: c += 1
	return c

func step(dt: float, sky_lux: float, her_: Vector3, her_v_: float) -> void:
	t += dt; her = her_; her_v = her_v_; _look += dt
	if _look >= 0.0999: _think(_look, sky_lux); _look = 0.0
	for i in n:
		var l := lag[i] + dt
		if l >= (BEAT if state[i] != HANG else 0.1) - 1e-5: _swim(i, l); l = 0.0
		lag[i] = l

## Ten times a second, half of them each time: what each one sees, and what it makes of it. Whom it sees leaving is counted by cells of sees_m
## (its own and those around it), whom it is too close to by small cells: asking every pair cost ten times as much.
func _think(dt: float, sky: float) -> void:
	_half = 1 - _half
	var going := {}; var close := {}; var c: float = p.sees_m; var gap: float = p.gap; var fine := gap * 2.0
	for i in n:
		var s := state[i]
		if s == GO: var k := Vector3i((pos[i] / c).floor()); going[k] = going.get(k, 0) + 1
		if s == GO or s == DOOR or s == BACK:
			var k2 := Vector3i((pos[i] / fine).floor())
			if close.has(k2): close[k2].append(i)
			else: close[k2] = [i]
	var at_door := eye_lux(sky, way[0], door_share); var deep := eye_lux(sky, _hang[0], hang_share); var reach := Wariness.reach(her_v, trust, p); var room := maxf(reach, 0.9)
	var gather: float = p.gather_lux; var leave: float = p.go_lux; var follow: float = p.follow; var home: float = p.home_lux
	var near := INF; var scared: Array = []; last_scared = 0; var fast := her_v > float(p.calm_v)
	for i in range(_half, n, 2):
		var me := pos[i]; var s := state[i]; var push := Vector3.ZERO; var dare := _dare[i]
		_hold[i] = maxf(0.0, _hold[i] - dt * 2.0); _wary[i] *= exp(-dt * 2.0 / 40.0)
		if s == GO or s == DOOR or s == BACK:
			for j in close[Vector3i((me / fine).floor())]:
				if j == i: continue
				var d := me - pos[j]; var l := d.length()
				if l < gap: push += d / maxf(l, 0.02) * (1.0 - l / gap)
		var h := me.distance_to(her); near = minf(near, h)
		if h < room:
			push += (me - her) / maxf(h, 0.05) * 3.0 * (1.0 - h / room) + Vector3.UP * 0.2      # it bends round her
			if fast and s != HANG and h < reach * Nature.mine(trust, p.trust_k, nature.bold[i], nature.curious[i]):
				if _hold[i] <= 0.0: scared.append(i)
				else: _hold[i] = maxf(_hold[i], float(p.hold_s[0]) * (1.0 + float(p.again) * _wary[i]))      # she is still at it: the wait begins again
		_push[i] = push
		match s:
			HANG:
				if _hold[i] <= 0.0 and deep < gather * dare: state[i] = DOOR
			DOOR:
				var leaving := 0
				if not going.is_empty():
					var k := Vector3i((me / c).floor())
					for a in range(-1, 2): for b in range(-1, 2): for e in range(-1, 2): leaving += going.get(k + Vector3i(a, b, e), 0)
				_stir[i] = maxf(_stir[i] * exp(-dt * 2.0 / 4.0), smoothstep(0.0, 3.0, float(leaving)))      # seeing them go stirs it for a few seconds
				if deep > gather * dare * 1.5: state[i] = HANG
				elif _hold[i] <= 0.0 and at_door < leave * dare * (1.0 + (follow - 1.0) * _stir[i]): state[i] = GO; _i[i] = 1; _fast[i] = 1.6
			FEED, GO:
				if at_door > home * dare and at_door > leave * follow * dare: state[i] = BACK; _i[i] = (way.size() - 1) if s == FEED else maxi(_i[i] - 1, 0)
	for i in scared: _frighten(i, 1.0)
	for i in scared:                                    # and those beside it take fright from it
		for j in n: if (state[j] == DOOR or state[j] == GO) and _hold[j] <= 0.0 and pos[j].distance_to(pos[i]) < 1.2: _frighten(j, 0.6)
	trust = Wariness.company(trust, near, her_v, float(last_scared) / n, dt, p)

func _frighten(i: int, k: float) -> void:
	_hold[i] = _rng.randf_range(p.hold_s[0], p.hold_s[1]) * Nature.rest_k(nature.lively[i]) * k * lerpf(1.0, 0.5, trust) * (1.0 + float(p.again) * _wary[i]); _wary[i] = minf(2.0, _wary[i] + k); _fast[i] = 1.2; last_scared += 1
	if state[i] == GO and _i[i] < way.size() - 1 or state[i] == DOOR: state[i] = DOOR      # back into the shade

func _swim(i: int, dt: float) -> void:
	var s := state[i]; var me := pos[i]; var goal: Vector3; var v := float(p.slow); _fast[i] = maxf(0.0, _fast[i] - dt)
	var sway := Vector3(sin(t * 0.7 + _ph[i]), 0.6 * sin(t * 0.9 + _ph[i] * 2.0), cos(t * 0.6 + _ph[i] * 1.7)) * 0.16
	match s:
		HANG:
			goal = _hang[i] + sway
			if me.distance_to(goal) > 1.0: v = 0.7
		DOOR:
			goal = _door[i] + sway * 1.6; v = 0.45      # restless
		GO, BACK:
			var k := _i[i]; goal = way[k] + _lane[i] * wide[k] * FLAT; v = float(p.cruise) * Nature.pace_k(nature.lively[i])
			if me.distance_to(goal) < 0.7:
				if s == GO:
					if k + 1 < way.size(): _i[i] = k + 1
					else: state[i] = FEED
				elif k > 0: _i[i] = k - 1
				else: state[i] = HANG
		FEED:
			goal = _feed[i] + Vector3(sin(t * 0.31 + _ph[i]), 0.35 * sin(t * 0.43 + _ph[i] * 3.0), cos(t * 0.27 + _ph[i] * 2.0)) * 1.3; v = 0.6
			if me.distance_to(goal) > 3.0: v = float(p.cruise)
	if _fast[i] > 0.0: v = float(p.burst) if s != HANG else 1.0
	var to := goal - me; var d := to.length()
	var want := to / maxf(d, 1e-3) * minf(v, d * 1.6) + _push[i] * (1.0 if _fast[i] <= 0.0 else 1.5)
	vel[i] = vel[i].lerp(want.limit_length(2.4), 1.0 - exp(-(5.0 if _fast[i] > 0.0 else 3.0) * dt)); pos[i] = me + vel[i] * dt

## What a camera would film: the ones nearest the middle of its view that do the same thing.
func focus(eye: Vector3, fwd: Vector3, k := 14) -> Dictionary:
	var best: Array = []
	for i in n:
		var d := pos[i] - eye; var l := d.length()
		if l < 0.3 or fwd.dot(d) / l < 0.5: continue
		best.append([l * (1.0 + 3.0 * acos(clampf(fwd.dot(d) / l, -1.0, 1.0))), i])
	if best.is_empty(): return {}
	best.sort_custom(func(a, b): return a[0] < b[0])
	var s := state[best[0][1]]; var c := Vector3.ZERO; var m := 0; var hid := 0
	for b in best:
		if state[b[1]] == s: c += pos[b[1]]; m += 1; hid += int(_hold[b[1]] > 0.0)
		if m >= k: break
	c /= m
	return {"pos": c, "radius": 0.8, "calm": 1.0 - float(hid) / m, "doing": "hiding from her" if hid * 2 > m else DOING[s], "count": m}

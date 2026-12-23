## M08 Wary, colony 0.2.0 (22 Dec 2026): a group of small animals that each own a hole or a coral branch: garden eels in the
## sand, damselfish over a staghorn. Each one takes cover when she comes inside its reach (wariness.gd) and comes out again
## a few seconds after she has backed off or gone still, so a careful swimmer sees a ripple run through them and a fast one
## sees an empty floor. Engine-free, fixed step, seeded: the same run at any frame rate.
## Read: out[i] 0 (in cover) .. 1 (all the way out), trust 0..1, focus(eye) for the camera.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const COLONY := {"hide_hl": 0.07, "rise_hl": 0.9, "wait_lo": 1.2, "wait_hi": 4.5, "back_k": 1.15}   # s half-lives, s, x reach

var p := {}
var n := 0
var home := PackedVector3Array()
var nature := {}                       # {bold, lively, curious}: one of each per animal (nature.gd)
var shy := PackedFloat32Array()        # x reach, from bold
var _rk := PackedFloat32Array()        # x reach() before it knows her: shy, and how far each one trusts her by now
var _rk_most := 1.25
var _rk_at := -1.0                     # the trust they were taken at
var out := PackedFloat32Array()
var _v := PackedFloat32Array()
var _wait := PackedFloat32Array()
var middle := Vector3.ZERO
var spread := 0.0                      # m, the farthest of them from the middle
var _rest := false
var _in := PackedByteArray()           # 1 = taking cover
var trust := 0.0
var last_scared := 0                   # animals that took cover on the last step
var threats: Array = []                # what else they fear now: [{pos, reach (m)}] (core/m35_lives: a hunter), empty = only her
var away := PackedByteArray()          # 1 = not here: eaten, or driven out into the open (drawn by whoever drove it)
var _back := PackedFloat32Array()      # s until a new one has taken the empty place
var _flinch := 0.0                     # a fright passed on by a neighbouring group, 0..1
var _rng := RandomNumberGenerator.new()
var lux := INF                         # the light on their eyes now (lux); INF = nobody tells them: always day
var bed := PackedFloat32Array()        # the light at which each goes in for the night; empty = never (params "bed_lux": the middle one's)
var _lux_rest := INF

func setup(homes: PackedVector3Array, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(COLONY, true); p.merge(params, true)
	_rng.seed = seed_
	home = homes; n = homes.size()
	nature = Nature.group(seed_, n, p.get("named", {}))
	for a in [shy, _rk, out, _v, _wait]: a.resize(n)
	_in.resize(n); away.resize(n); _back.resize(n)
	if p.has("bed_lux"):
		var r := RandomNumberGenerator.new(); r.seed = seed_ + 31
		for i in n: bed.append(float(p.bed_lux) * exp(r.randfn(0.0, 0.3)))
	middle = Vector3.ZERO; spread = 0.0
	for h in homes: middle += h / n
	for h in homes: spread = maxf(spread, middle.distance_to(h))
	for i in n:
		shy[i] = Nature.reach_k(nature.bold[i]); out[i] = 1.0; _v[i] = 0.0; _wait[i] = 0.0; _in[i] = 0

var _calm_dt := 0.0
var _near := 0.0                         # m: to the nearest of them, when she was at _near_at
var _near_at := Vector3.ZERO
var _calm_n := 0
## One step. her: position of her body, her_v: speed through the water (m/s).
func step(dt: float, her: Vector3, her_v: float) -> void:
	if absf(trust - _rk_at) > 0.01 or trust == 0.0 and _rk_at != 0.0: _know()
	var r: float = Wariness.reach(her_v, 0.0, p)
	var same := bed.is_empty() or absf(lux - _lux_rest) < 0.02 * _lux_rest      # the light has not changed for them
	if _rest and same and threats.is_empty() and _flinch <= 0.0 and middle.distance_to(her) > maxf(float(p.notice_m), r * _rk_most) + spread:      # all out and she is far off: nothing can change
		last_scared = 0
		return
	if _rest and same and threats.is_empty() and _flinch <= 0.0 and (middle.distance_to(her) > r * _rk_most + spread or _near - her.distance_to(_near_at) > r * (_rk_most + 0.05)):      # she is in sight but none can fear her yet: only their trust grows,
		last_scared = 0; _calm_dt += dt; _calm_n += 1                                                        # by the same amount in four steps of one as in four of a quarter
		if _calm_n < 4: return
		var close := INF
		for h in home: close = minf(close, h.distance_to(her))
		_near = close; _near_at = her      # until she has moved that far none of them can be nearer than the rest of it
		trust = Wariness.company(trust, close, her_v, 0.0, _calm_dt, p); _calm_dt = 0.0; _calm_n = 0
		return
	var scared := 0
	var near := INF
	for i in n:
		var d := home[i].distance_to(her)
		near = minf(near, d)
		if away[i] == 1:
			out[i] = 0.0; _v[i] = 0.0; _in[i] = 1; _back[i] -= dt
			if _back[i] <= 0.0: away[i] = 0; _wait[i] = 0.5
			continue
		var fear := d < r * _rk[i] or (_flinch > 0.0 and 1.25 - shy[i] < 0.5 * _flinch)
		for q in threats: fear = fear or home[i].distance_to(q.pos) < float(q.reach) * shy[i]
		if fear:
			if _in[i] == 0:
				_in[i] = 1
				if out[i] > 0.5: scared += 1
			_wait[i] = _rng.randf_range(p.wait_lo, p.wait_hi) * lerpf(1.0, 0.5, trust) * Nature.rest_k(nature.lively[i])
		elif _in[i] == 1 and d > r * _rk[i] * float(p.back_k):
			_wait[i] -= dt
			if _wait[i] <= 0.0: _in[i] = 0
		var day := 1.0 if bed.is_empty() else _day(i)
		_ease(i, 0.0 if _in[i] == 1 else day, float(p.hide_hl) if _in[i] == 1 else float(p.rise_hl) * (1.3 - 0.6 * nature.lively[i]) * (1.0 if bed.is_empty() else 1.8), dt)
	last_scared = scared; _flinch = 0.0
	_near = near; _near_at = her
	_rest = true; _lux_rest = lux
	for i in n:
		if _in[i] == 1 or away[i] == 1 or (out[i] < 0.9995 if bed.is_empty() else absf(out[i] - _day(i)) > 0.0005): _rest = false; break
	trust = Wariness.company(trust, near, her_v, float(scared) / maxf(n, 1.0) if threats.is_empty() else 0.0, dt, p)      # what a hunter did is not held against her

## How near each one lets her by now: the curious trust her before the rest do.
func _know() -> void:
	_rk_at = trust; _rk_most = 0.0
	for i in n: _rk[i] = shy[i] * lerpf(1.0, p.trust_k, Nature.knows(trust, nature.curious[i])); _rk_most = maxf(_rk_most, _rk[i])

## How far out the light lets it be: it hangs lower and lower as the light falls to four times its own (Hobson 1972: they come down to the coral
## bit by bit), and at its own light it goes in.
func _day(i: int) -> float:
	if lux >= bed[i] * 4.0: return 1.0
	return 0.0 if lux < bed[i] else 0.35 + 0.65 * log(lux / bed[i]) / log(4.0)

func _day_max() -> float:                # the most that any of them would come out in this light
	var m := 0.0
	for i in n: m = maxf(m, _day(i))
	return m

## critically damped, exact for any dt (nocut_camera Spring1): smooth start and end, never past the goal's side for long
func _ease(i: int, goal: float, hl: float, dt: float) -> void:
	var y := 2.7725887 / hl
	var j0 := out[i] - goal
	var j1 := _v[i] + j0 * y
	var e := exp(-y * dt)
	out[i] = clampf(e * (j0 + j1 * dt) + goal, 0.0, 1.0)
	_v[i] = e * (_v[i] - j1 * y * dt)

## Share of all of them that is out.
func out_share() -> float:
	var s := 0.0
	for o in out: s += o
	return s / maxf(n, 1.0)

## What a camera at eye looking along fwd would film: the k animals nearest the middle of its view, as one subject.
## {pos, radius, calm (their mean out)}; {} when none is in front of it.
func focus(eye: Vector3, fwd: Vector3, k := 12) -> Dictionary:
	var best: Array = []                 # [score, i], the lowest scores
	for i in range(0, n, maxi(1, n / 150)):      # of hundreds of points every third tells as much
		var d := home[i] - eye
		var l := d.length()
		if l < 0.3 or fwd.dot(d) / l < 0.5: continue
		var s := l * (1.0 + 3.0 * acos(clampf(fwd.dot(d) / l, -1.0, 1.0)))
		if best.size() < k or s < best[-1][0]:
			var a := best.size()
			while a > 0 and best[a - 1][0] > s: a -= 1
			best.insert(a, [s, i])
			if best.size() > k: best.pop_back()
	if best.is_empty(): return {}
	var c := Vector3.ZERO; var o := 0.0
	for b in best: c += home[b[1]]; o += out[b[1]]
	c /= best.size()
	var rad := 0.0
	for b in best: rad = maxf(rad, home[b[1]].distance_to(c))
	return {"pos": c, "radius": maxf(rad * 0.7, 0.4), "calm": o / best.size()}

## ---- for the animals that live with them (core/m35_lives) ----
## A neighbouring group took fright: the shyest of them hide for a moment (k 0..1: how near it was).
func flinch(k: float) -> void: _flinch = maxf(_flinch, k)
func nearest_out(q: Vector3) -> Vector3:
	var b := middle; var bs := INF
	for i in n:
		if out[i] > 0.5 and home[i].distance_to(q) < bs: bs = home[i].distance_to(q); b = home[i]
	return b
## The one at q is caught. Its place stays empty until another moves in.
func take(q: Vector3) -> bool:
	for i in n:
		if away[i] == 0 and home[i].distance_to(q) < 0.05: away[i] = 1; _back[i] = 75.0; return true
	return false
func lose_one() -> void:
	var i := _rng.randi() % maxi(n, 1)
	if not _bolted.is_empty(): i = _bolted.pop_back()
	away[i] = 1; _back[i] = 75.0
var _bolted: Array = []
func send_out() -> void:               # one leaves the coral: it is somewhere in the open until come_back() or lose_one()
	var i := _rng.randi() % maxi(n, 1); away[i] = 1; _back[i] = 40.0; _bolted.append(i)
func come_back() -> void:
	if not _bolted.is_empty(): _back[_bolted.pop_back()] = 6.0

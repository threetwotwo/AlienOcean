## M08 Wary, colony 0.1.0 (22 Dec 2026): a group of small animals that each own a hole or a coral branch: garden eels in the
## sand, damselfish over a staghorn. Each one takes cover when she comes inside its reach (wariness.gd) and comes out again
## a few seconds after she has backed off or gone still, so a careful swimmer sees a ripple run through them and a fast one
## sees an empty floor. Engine-free, fixed step, seeded: the same run at any frame rate.
## Read: out[i] 0 (in cover) .. 1 (all the way out), trust 0..1, focus(eye) for the camera.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const COLONY := {"hide_hl": 0.07, "rise_hl": 0.9, "wait_lo": 1.2, "wait_hi": 4.5, "back_k": 1.15}   # s half-lives, s, x reach

var p := {}
var n := 0
var home := PackedVector3Array()
var shy := PackedFloat32Array()        # x reach, one per animal (some are braver)
var out := PackedFloat32Array()
var _v := PackedFloat32Array()
var _wait := PackedFloat32Array()
var middle := Vector3.ZERO
var spread := 0.0                      # m, the farthest of them from the middle
var _rest := false
var _in := PackedByteArray()           # 1 = taking cover
var trust := 0.0
var last_scared := 0                   # animals that took cover on the last step
var _rng := RandomNumberGenerator.new()

func setup(homes: PackedVector3Array, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(COLONY, true); p.merge(params, true)
	_rng.seed = seed_
	home = homes; n = homes.size()
	for a in [shy, out, _v, _wait]: a.resize(n)
	_in.resize(n)
	middle = Vector3.ZERO; spread = 0.0
	for h in homes: middle += h / n
	for h in homes: spread = maxf(spread, middle.distance_to(h))
	for i in n:
		shy[i] = _rng.randf_range(0.75, 1.25); out[i] = 1.0; _v[i] = 0.0; _wait[i] = 0.0; _in[i] = 0

## One step. her: position of her body, her_v: speed through the water (m/s).
func step(dt: float, her: Vector3, her_v: float) -> void:
	var r: float = Wariness.reach(her_v, trust, p)
	if _rest and middle.distance_to(her) > maxf(float(p.notice_m), r * 1.25) + spread:      # all out and she is far off: nothing can change
		last_scared = 0
		return
	var scared := 0
	var near := INF
	for i in n:
		var d := home[i].distance_to(her)
		near = minf(near, d)
		if d < r * shy[i]:
			if _in[i] == 0:
				_in[i] = 1
				if out[i] > 0.5: scared += 1
			_wait[i] = _rng.randf_range(p.wait_lo, p.wait_hi) * lerpf(1.0, 0.5, trust)
		elif _in[i] == 1 and d > r * shy[i] * float(p.back_k):
			_wait[i] -= dt
			if _wait[i] <= 0.0: _in[i] = 0
		_ease(i, 0.0 if _in[i] == 1 else 1.0, float(p.hide_hl) if _in[i] == 1 else float(p.rise_hl) * (0.7 + 0.6 * fmod(shy[i] * 7.3, 1.0)), dt)
	last_scared = scared
	_rest = true
	for i in n:
		if _in[i] == 1 or out[i] < 0.9995: _rest = false; break
	trust = Wariness.company(trust, near, her_v, float(scared) / maxf(n, 1.0), dt, p)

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
	for i in n:
		var d := home[i] - eye
		var l := d.length()
		if l < 0.3 or fwd.dot(d) / l < 0.5: continue
		var s := l * (1.0 + 3.0 * acos(clampf(fwd.dot(d) / l, -1.0, 1.0)))
		if best.size() < k or s < best[-1][0]:
			best.insert(best.bsearch_custom([s, i], func(a, b): return a[0] < b[0]), [s, i])
			if best.size() > k: best.pop_back()
	if best.is_empty(): return {}
	var c := Vector3.ZERO; var o := 0.0
	for b in best: c += home[b[1]]; o += out[b[1]]
	c /= best.size()
	var rad := 0.0
	for b in best: rad = maxf(rad, home[b[1]].distance_to(c))
	return {"pos": c, "radius": maxf(rad * 0.7, 0.4), "calm": o / best.size()}

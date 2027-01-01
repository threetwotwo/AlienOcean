## M35 Lives, the shy pair 0.1.0 (ecosystem thread, 29 Dec 2026): two that belong together, as couple.gd, with other manners (foxfaces).
##   her           they never come to look at her. When she turns up, one stops, tips its head down and puts up every spine, its side to her; its mate a moment later. If she stays slow they feed on
##   from afar      they begin where she can see them through the arch, and stay there while she comes: a bit of yellow, the only sign of them
##   Atlas         study(i): that one hangs where it is, its side to him, for as long as he looks (blockout_dwell.gd, atlas_plug.gd)
## Real and ours: sandboxes/grey_foxfaces/PASS.md.
extends "res://core/m35_lives/couple.gd"

const MANNERS := {"len": 0.24, "cruise": 0.27, "off": 0.24, "calm_v": 0.9, "near_her": 0.9, "brace_m": 3.4, "brace_s": [1.8, 3.4], "brace_again": 40.0, "tip": -0.48, "graze": 2.2, "sign_m": 22.0}
const STUDY_KEEP := 0.4      # s: study() is asked for in every step, and dies away by itself
var braced: Array = [0.0, 0.0]; var _wait: Array = [-1.0, -1.0]; var _gone := 1e3; var _begun := false; var _at: Array = [Vector3.ZERO, Vector3.ZERO]; var studied := -1; var _asked := 0.0; var _broad := Vector3.ZERO; var _stay := Vector3.ZERO

func setup(spots_: Array, back_: Vector3, seed_: int, params := {}) -> void: super.setup(spots_, back_, seed_, MANNERS.merged(params, true))

func step(dt: float, her: Vector3, her_v: float) -> void:
	call = false; _asked -= dt; if _asked <= 0.0: studied = -1
	var near := fish.map(func(f): return f.pos.distance_to(her)).min() as float; var calm := fish.all(func(f): return f.state != State.FLEE and f.state != State.HIDE)
	var seen: bool = near < float(p.brace_m) and fish.any(func(f): return clear.call(her, f.pos)); _gone = 0.0 if seen and _gone < float(p.brace_again) else _gone + dt
	if seen and calm and _gone >= float(p.brace_again):      # someone they have not seen for a while
		_gone = 0.0; var first := 0 if fish[0].pos.distance_to(her) <= fish[1].pos.distance_to(her) else 1; _wait[first] = _rng.randf_range(0.05, 0.3); _wait[1 - first] = _wait[first] + _rng.randf_range(0.35, 1.2)
	if not _begun:      # out there from the first: she sees a bit of yellow from afar and has something to come for
		_begun = true
		if not sky.is_empty():
			blue = true; blue_at = sky.p; blue_s = 14.0; for f in fish: f.body.place(_place(f), _hung()); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face); _to(f, State.OUT)
	if near < float(p.sign_m) and _gone >= float(p.brace_again): blue_t = minf(blue_t, blue_s - 3.0)      # and they stay while she comes
	for i in 2:
		if not calm: _wait[i] = -1.0; braced[i] = 0.0; continue
		if braced[i] > 0.0: braced[i] -= dt
		if _wait[i] < 0.0: continue
		_wait[i] -= dt
		if _wait[i] < 0.0: braced[i] = _rng.randf_range(p.brace_s[0], p.brace_s[1]); _at[i] = fish[i].body.pos + (spots[fish[i].spot].n * 0.10 if fish[i].state == State.PICK else Vector3.ZERO); _say(i, "brace")
	super.step(dt, her, her_v); call = false

## A grazer is at its algae longer than the idol at its crack.
func _to(f: One, s: int) -> void: super._to(f, s); if s == State.PICK: f.hold *= float(p.graze)

## Does its back fin stand up?
func spines(i: int) -> bool: return braced[i] > 0.0 or fish[i].state == State.FLEE or fish[i].state == State.HIDE and fish[i].t < 2.5

func study(i := -1) -> void:
	if i < 0 or i > 1 or fish[i].state == State.FLEE or fish[i].state == State.HIDE: studied = -1; return
	if i != studied: studied = i; _broad = broadside(i); _stay = fish[i].body.pos + (spots[fish[i].spot].n * 0.05 if fish[i].state == State.PICK else Vector3.ZERO)
	_asked = STUDY_KEEP
## Its side to her, turned the shorter way.
func broadside(i: int) -> Vector3:
	var o: Vector3 = fish[i].pos - _her; var s := Vector3(o.x, 0, o.z).normalized().cross(Vector3.UP); return s if s.dot(fish[i].face) >= 0.0 else -s

func _mind(f: One, dt: float) -> bool:
	if (braced[f.i] > 0.0 or studied >= 0) and f.state in [State.PICK, State.WAIT, State.OUT, State.GO]:      # what it was about to do waits as long
		var rush: bool = f.far < _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious) and _her_v > float(p.calm_v)
		if not rush and fish[1 - f.i].state != State.FLEE:
			if braced[f.i] > 0.0 or studied == f.i: f.t -= dt; return false
			if f.state == State.WAIT: f.hold = maxf(f.hold, f.t + 0.5)      # its mate does not leave it alone with him
			elif f.state == State.PICK: f.hold = maxf(f.hold, f.t + 0.5)
	return super._mind(f, dt)

func _swim(f: One, dt: float) -> void:
	var held: bool = f.state != State.FLEE and f.state != State.HIDE
	if held and studied == f.i: f.body.step(dt, _stay, 0.11, floor_y, solids, _broad)      # (over .12 m/s it would look where it swims)
	elif held and braced[f.i] > 0.0: f.body.step(dt, _at[f.i], 0.11, floor_y, solids, broadside(f.i), float(p.tip) * smoothstep(0.0, 0.4, braced[f.i]))
	else: super._swim(f, dt); return
	f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, dt)

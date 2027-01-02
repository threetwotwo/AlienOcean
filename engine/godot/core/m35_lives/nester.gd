## M35 Lives, the nester 0.2.0 (ecosystem thread, 2 Jan 2027): a mother who guards a dish of eggs in open sand (titan triggerfish). She is no villain: she asks you to go, sees you out, and goes back to her eggs. She knows:
##   her eggs      in the middle of her dish; she hangs over them nose down, blows fresh water on them, turns a piece of rubble, and looks up in between
##   her ground    a funnel over the dish that widens upward: `foot` m wide at the sand, `flare` m more for each metre up. Up is no way out of it; to the side is
##   a guest       coming near: she looks up, and rises between her and the eggs. At the edge: her first spine goes up and she leans over, her whole side to the guest. That is the word to read
##   calm          who stops outside the edge and hangs still is soon no danger: the spine goes down, and she tends her eggs before the guest's eyes
##   in her ground she comes at the guest from the side of the eggs, in short runs that end a metre before her, and blows water at her; between them she keeps herself between guest and eggs, and so sees her out
##   letting go    a few metres beyond the edge it is over: she stands a moment, looks after her, and swims home
##   trust         who hangs still outside and then comes slowly is let nearer, up to `near_by` m, and sees her at her eggs from there; haste takes it back at once
## Real and ours: sandboxes/grey_nest/PASS.md. `feels`: [i, "blow" | "her" | "rival", strength, where]. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {TEND, LOOK, ROUND, RISE, WARN, ESCORT, RUN, SWING, AFTER, HOME}
const DOING := ["tending her eggs", "looking up from her eggs", "going round her nest", "looking you over", "asking you to keep away", "seeing you out", "coming at you", "turning back to her eggs' side", "looking after you", "going home to her eggs"]
const DEF := {"len": 0.72, "foot": 3.5, "flare": 0.55, "sees_m": 16.0, "near_m": 4.0, "warn_m": 1.2, "free_m": 6.0, "still_s": 6.0, "ask_s": 2.2, "run_s": [3.5, 6.0], "stop_m": 1.25, "keep_m": 2.0, "run_v": 3.4, "escort_v": 2.6, "tend_v": 0.3, "round_v": 0.45, "round_m": 1.9, "over": 0.30, "blow_s": [2.0, 4.5], "tend_s": [18.0, 30.0], "rush_v": 2.8, "trust_s": 14.0, "near_by": 1.7, "calm_v": 0.9, "side": 1.6}
const MOUTH := 0.46
const LEAN := 0.55

class One:
	extends RefCounted
	var i := 0; var len := 0.72; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new(); var glide = Turns.new(); var dir := Vector3.RIGHT; var sees := false; var far := 1e6; var last := 0.0; var due := 0.0

var p := {}; var fish: Array = []; var nest := Vector3.ZERO; var t := 0.0; var events: Array = []; var feels: Array = []
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true
var way := func(_a: Vector3, _b: Vector3) -> bool: return true
var floor_y := func(_x: float, _z: float) -> float: return -1e6
var solids: Array = []; var gaze := Vector3.ZERO; var night := 0.0; var runs := 0; var trust := 0.0
var _rng := RandomNumberGenerator.new(); var _n := 0; var _her := Vector3(0, 1e6, 0); var _was := Vector3(0, 1e6, 0); var _go := Vector3.ZERO; var _her_v := 0.0; var _still := 0.0; var _in := 0.0; var _next := 0.0; var _blow := 1.0; var _hold := 0.0; var _u := 0.0; var _spine := 0.0; var _side := 1.0; var _by := 1.0; var _known := 0.0; var _asked := 0.0; var _to := Vector3.ZERO

func setup(nest_: Vector3, seed_: int, params := {}) -> void:
	p = DEF.duplicate(); p.merge(params, true); nest = nest_; _rng.seed = seed_; var f := One.new(); f.len = float(p.len); fish = [f]; _hold = _some(p.tend_s)
	f.body.half = 0.5 * f.len * 0.55; f.body.gap = 0.12; f.body.turn = 2.0; f.body.arrive = 2.0; f.body.dash = 0.35; f.body.trail_len = 0.1; f.body.place(nest + Vector3.UP * 0.6, Vector3.RIGHT); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face); f.dir = Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
func _some(r: Array) -> float: return _rng.randf_range(r[0], r[1])
func _put(f: One, s: int) -> void: f.state = s; f.t = 0.0; events.append([snappedf(t, 0.01), 0, State.find_key(s).to_lower()])
static func _flat(o: Vector3) -> Vector3: o.y = 0.0; return o.normalized() if o.length() > 0.02 else Vector3.RIGHT
## How far inside her ground a place is, m to the side: under 0 = outside it.
func inside(q: Vector3) -> float: return float(p.foot) - float(p.near_by) * trust + float(p.flare) * maxf(q.y - nest.y, 0.0) - Vector2(q.x - nest.x, q.z - nest.z).length()
func spines(_i: int) -> bool: return _spine > 0.5
func leans(_i: int) -> float:
	var f: One = fish[0]; if not f.state in [State.WARN, State.ESCORT]: return 0.0
	return -LEAN * clampf(Vector3.UP.cross(f.face).dot((_her - f.pos).normalized()) * 2.0, -1.0, 1.0) * smoothstep(0.0, 0.7, f.t) * (1.0 if f.state == State.WARN else 0.5)      # its back leans away from her: her whole side faces up to the guest

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _asked = maxf(_asked - dt, 0.0); var f: One = fish[0]; var d := her - _was; _was = her; _go = _go.lerp(d / dt if d.length() < 1.0 else Vector3.ZERO, 1.0 - exp(-4.0 * dt)); _her = her; _her_v = her_v; _still = _still + dt if her_v < 0.35 else 0.0; f.t += dt; f.quiet += dt; f.far = f.pos.distance_to(her)
	if _n % 8 == 0: f.sees = f.far < float(p.sees_m) and clear.call(f.pos, her)
	var n := 1 if f.far < 14.0 else 4
	if t >= f.due - 0.001: _mind(f, t - f.last); f.last = t; f.due = t + n * dt; _swim(f, n * dt, n * dt)      # it swims as far ahead as it will be seen, and thinks again only when that is over: else a change of pace jerks
	f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face

func _mind(f: One, dt: float) -> void:
	var c := inside(_her) if f.sees or f.far < 3.0 else -99.0; _in = _in + dt if c > 0.0 else maxf(_in - dt * 2.0, 0.0); _blow -= dt; _next -= dt; _known = maxf(_known - dt, 0.0)
	# trust: won by hanging still outside her ground while she is at her eggs, kept by who moves slowly, gone with haste or a step too far
	if _her_v > 1.5 * float(p.calm_v) or f.state in [State.ESCORT, State.RUN]: trust = maxf(trust - dt * 0.8, 0.0)
	elif f.state in [State.TEND, State.LOOK, State.ROUND] and f.sees and f.far < 12.0 and _still > 1.5: trust = minf(trust + dt / float(p.trust_s), 1.0)
	elif f.far > 14.0: trust = maxf(trust - dt / 20.0, 0.0)
	if trust > 0.3 and _her_v < 1.5 * float(p.calm_v): _known = maxf(_known, 1.5)
	var busy: bool = f.state in [State.ESCORT, State.RUN, State.SWING]; _spine = move_toward(_spine, 1.0 if f.state == State.WARN or busy else 0.0, dt * 2.5)
	if not busy and c > 0.0 and (_in > float(p.ask_s) or _her_v > float(p.rush_v) or c > 1.8): _next = 0.4; _put(f, State.ESCORT); feels.append([0, "rival", 1.0, _her]); return
	var eased := _still > float(p.still_s) and c < 0.0                # she has stopped outside and hangs still: no danger
	match f.state:
		State.TEND, State.LOOK, State.ROUND:
			if c > -float(p.near_m) and not (eased or _known > 0.0 and c < -0.4): _put(f, State.RISE); feels.append([0, "her", 0.8, _her]); return
			if f.state == State.TEND:
				if _blow <= 0.0 and f.t > 1.0 and _mouth(f).distance_to(nest) < 0.40: _blow = _some(p.blow_s); feels.append([0, "blow", 0.6, nest]); events.append([snappedf(t, 0.01), 0, "blow"])
				if f.t > _hold: _put(f, State.ROUND if _rng.randf() < 0.45 else State.LOOK); _u = atan2(f.pos.z - nest.z, f.pos.x - nest.x); _hold = _rng.randf_range(1.6, 3.2) if f.state == State.LOOK else 2.0 * PI * float(p.round_m) / float(p.round_v) * _rng.randf_range(0.6, 1.1); _side = 1.0 if _rng.randf() < 0.5 else -1.0
			elif f.t > _hold: _put(f, State.TEND); _hold = _some(p.tend_s); f.dir = _flat(nest - f.pos)
		State.RISE:
			if c > -float(p.warn_m): _put(f, State.WARN); feels.append([0, "rival", 0.7, _her])
			elif eased or c < -float(p.near_m) - 1.0: _known = 40.0 if eased else 0.0; _put(f, State.HOME)
		State.WARN:
			if eased: _known = 40.0; _put(f, State.HOME)
			elif c < -float(p.warn_m) - 1.0 and f.t > 1.5: _put(f, State.RISE)
		State.ESCORT:
			if c < -float(p.free_m) or c < 0.0 and (f.t > 4.0 and _still > 2.0): _put(f, State.AFTER)
			elif c > 0.0 and _next <= 0.0 and f.far > float(p.stop_m) + (1.2 if _next > -2.5 else 0.5):      # it takes a run-up: from two metres off it was over before one saw it
				runs += 1; _put(f, State.RUN); _to = _her; feels.append([0, "rival", 1.0, _her])
		State.RUN:                                                    # it ends before her, with a jet of water
			if f.far < float(p.stop_m) + 0.45 + 0.35 * maxf(_go.dot(_flat(f.pos - _her)), 0.0) or f.t > 1.6:      # sooner when she comes on fast
				if f.far < 3.0: feels.append([0, "blow", 1.0, _her]); events.append([snappedf(t, 0.01), 0, "jet"])
				_side = 1.0 if _flat(_her - f.pos).cross(f.body.fwd()).y > 0.0 else -1.0; _next = _some(p.run_s); _put(f, State.SWING)
		State.SWING: if f.t > 1.0: _put(f, State.ESCORT); f.t = 2.0
		State.AFTER:
			if c > 0.0: _put(f, State.ESCORT)
			elif f.t > 2.6: _known = 0.0; _put(f, State.HOME)
		State.HOME:
			if c > -float(p.warn_m) and not (eased or _known > 0.0 and c < -0.4): _put(f, State.WARN)
			elif f.pos.distance_to(nest + Vector3.UP * 0.5) < 0.6: _put(f, State.TEND); _hold = _some(p.tend_s); f.dir = _flat(f.face)
func _mouth(f: One) -> Vector3: return f.body.pos + f.body.fwd() * f.len * MOUTH
## Between her eggs and the guest, `off` m from the guest.
## ... and to one side of the line, a little over her head: straight ahead she hid the mother behind her own head (first film, 2 Jan). Measured from the eggs and never from where she looks: looking at the mother then sent her round and round.
func _between(off: float) -> Vector3:
	var o := nest + Vector3.UP * 0.6 - _her; o = _flat(o) * minf(off, o.length()); o += _flat(o).cross(Vector3.UP) * _by * float(p.side)
	o.y = clampf(o.y, 0.2, 0.45); return _her + o      # (at her own height also high over the nest: from below her feet nobody saw that she was still being seen out)

func _swim(f: One, dt: float, until: float) -> void:
	var wob := Vector3(sin(0.7 * t), 0.7 * sin(1.1 * t), cos(0.6 * t)) * 0.03; var goal := f.pos; var v := float(p.tend_v); var face := Vector3.ZERO; var nose := 0.0; var hurry := false; var fl := floor_y; f.body.gap = 0.12; var at_her := _flat(_her - f.pos)
	match f.state:
		State.TEND:                                                   # nose down over them, turning slowly about them
			f.dir = f.dir.rotated(Vector3.UP, 0.12 * dt * _side); nose = -0.85; face = f.dir; goal = nest + Vector3.UP * (float(p.over) + 0.03 * sin(1.3 * t)) - (f.dir * cos(nose) + Vector3.UP * sin(nose)) * MOUTH * f.len; v = clampf(f.pos.distance_to(goal) * 1.2, 0.1, 0.45); f.body.gap = 0.0; fl = _none
		State.LOOK: goal = nest + Vector3.UP * 0.75 - f.dir * 0.25 + wob; face = f.dir.rotated(Vector3.UP, 1.1 * sin(1.3 * f.t)); v = 0.25
		State.ROUND: _u += _side * float(p.round_v) / float(p.round_m) * dt; var a := _u + _side * 0.35; goal = nest + Vector3(cos(a), 0, sin(a)) * float(p.round_m); goal.y = float(floor_y.call(goal.x, goal.z)) + 0.55 + 0.08 * sin(0.8 * t); v = float(p.round_v)
		State.RISE: goal = nest + (_her - nest).limit_length(1.3) + wob; goal.y = clampf(_her.y - 0.3, nest.y + 0.8, nest.y + 2.2); face = at_her.cross(Vector3.UP) * _by; v = 0.8      # side on from the start: end on she seemed to be leaving (blind eye, 2 Jan)
		State.WARN:                                                   # across her way, side on, slowly to and fro: five seconds on one side, for while she turns nothing is to be read
			var x := at_her.cross(Vector3.UP); var k := sin(f.t * 0.65); goal = _between(maxf(float(p.keep_m), _her.distance_to(nest) - float(p.foot) - 0.6)) + x * k * 0.8 - at_her * 0.45 * pow(maxf(sin(f.t * 1.9), 0.0), 4.0) + Vector3.UP * 0.12 * sin(f.t * 1.3); face = x * (1.0 if cos(f.t * 0.65) >= 0.0 else -1.0); v = 1.5      # ... with little starts toward the guest: hanging there evenly she looked tied to her head
		State.ESCORT: var x := at_her.cross(Vector3.UP); goal = _between(float(p.keep_m) + 1.3 * smoothstep(1.6, 0.4, _next)) + x * sin(f.t * 1.1) * 0.7 + _go * 0.3; face = at_her.rotated(Vector3.UP, 0.8 * sin(f.t * 1.1)); v = clampf(_her_v + f.pos.distance_to(goal) * 1.2, 0.8, float(p.escort_v))
		State.RUN: var o := _her - f.pos; goal = f.pos + o.normalized() * maxf(o.length() - float(p.stop_m), 0.05) + _go * 0.15 + o.cross(Vector3.UP).normalized() * _by * -0.75 + Vector3.UP * 0.3; v = clampf((o.length() - float(p.stop_m)) * 2.4, 0.5, float(p.run_v)); hurry = o.length() > 2.0
		State.SWING: goal = _between(float(p.keep_m) + 0.3) + at_her.cross(Vector3.UP) * _side * 0.9; v = 1.6
		State.AFTER: goal = f.pos + wob; face = at_her; v = 0.12
		State.HOME: goal = nest + Vector3.UP * 0.55 + wob; v = clampf(f.pos.distance_to(goal) * 0.6, 0.3, 1.2)
	if f.state in [State.WARN, State.ESCORT, State.SWING, State.RISE, State.AFTER, State.HOME]:   # never into her: what comes too near gives way
		var o := f.pos - _her; var need := float(p.stop_m) + 0.25 + 0.9 * maxf(_go.dot(o.normalized()), 0.0) - o.length(); if need > 0.0: goal = f.pos + o.normalized() * (need + 0.4); v = maxf(v, _her_v + 0.8); hurry = need > 0.35      # (a dart: at a stroll it needs over half a second to get going)
	goal.y = maxf(goal.y, float(floor_y.call(goal.x, goal.z)) + (0.0 if f.state == State.TEND else 0.35))
	f.body.step(dt, goal, v, fl, solids, face, nose, hurry); f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, until)
func _none(_x: float, _z: float) -> float: return -1e6
func study(_i := -1) -> void: pass
func broadside(_i: int) -> Vector3: var s := _flat(fish[0].pos - _her).cross(Vector3.UP); return s if s.dot(fish[0].face) >= 0.0 else -s

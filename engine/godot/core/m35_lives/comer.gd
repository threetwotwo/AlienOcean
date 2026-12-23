## M35 Lives, the comer 0.1.0 (ecosystem thread, 23 Dec 2026): a big animal that belongs to more than one place: the old turtle, the shark with the torn fin. Its
## life (core/m37_days) says where it is wanted next; when that is here it swims in from the edge, does it, and swims out again, by itself and not on a rail. How near
## she may come, and whether it lets her hold on, are core/m08_wary/visitor.gd's rules; what it is like is one number each for boldness, liveliness and curiosity.
## Read like a visitor: pos, fwd, vel, state, trust, holdable(). Engine-free, fixed step.
## Use: born(params, who); go(act, at, face, edge) whenever its day changes; step(dt, her, her_v).
extends "res://core/m08_wary/visitor.gd"

const Body := preload("res://core/m35_lives/swimmer_body.gd")
const COMER := {"len_m": 1.4, "high": 1.6, "turn": 0.8, "half": 0.4, "near_m": 0.7, "gone_m": 42.0, "calm_s": 12.0, "poke_s": 5.0, "look_trust": 0.5, "look_curious": 0.6, "look_m": 7.0, "look_s": 12.0, "look_every": 70.0}

var name := ""
var body = Body.new()
var act := ""
var spot := Vector3.INF                 # where its day wants it; INF = not in this place
var face := Vector3.ZERO
var edge := Vector3.ZERO              # where it comes in and goes out
var floor_y: Callable
var solids: Array = []
var surface := 0.0
var at_station := false               # it is on its way to the cleaners, or there
var there := false                    # it does now what it came for
var poked := 0.0                      # s with its head in this hole; < 0: done with it
var events: Array = []                # [t, what]
var temper := {}
var looking := -1.0                   # s it has been circling her; < 0: it is not
var _looked := -1e9
var _ring := 0.0
var _flee := Vector3.ZERO

func born(params: Dictionary, floor_: Callable, solids_: Array, surface_y: float, who: int) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(VISITOR, true); p.merge(COMER, true); p.merge(params, true); temper = Nature.Individual.temper(who, params); Nature.shape(p, temper)
	length = float(p.len_m); floor_y = floor_; solids = solids_; surface = surface_y; body.turn = p.turn; body.half = p.half; body.trail_len = float(p.len_m) + 0.3; state = AWAY; pos = Vector3(0, -900, 0)

## A new thing its day wants. spot INF: somewhere else, so it leaves by `edge_`.
func go(act_: String, at_: Vector3, face_: Vector3, edge_: Vector3, her: Vector3, station_ := false) -> void:
	act = act_; spot = at_; face = face_; edge = edge_; there = false; poked = 0.0; at_station = station_; looking = -1.0
	if state == AWAY:
		if spot == Vector3.INF or her.distance_to(edge) < float(p.gone_m): return      # not under her eyes: it comes a little later (step)
		_enter()
	else: _go(LEAVE if spot == Vector3.INF else ARRIVE)

## At the start of a visit: here already.
func start(q: Vector3) -> void:
	q.y = maxf(q.y, float(floor_y.call(q.x, q.z)) + float(p.half) + 0.4); if act == "searches" and q.distance_to(spot) < 3.0: q = spot + face * 2.4
	body.place(q, _flat(spot - q)); pos = body.pos; _go(ARRIVE)

func _enter() -> void: body.place(edge, _flat(spot - edge)); _go(ARRIVE); events.append([t, "comes"])
func _flat(q: Vector3) -> Vector3: q.y = 0.0; return q.normalized() if q.length() > 1e-3 else Vector3.FORWARD
func _say(w: String) -> void: events.append([t, w])

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; state_t += dt; dropped = false
	if state == AWAY:
		if spot != Vector3.INF and her.distance_to(edge) >= float(p.gone_m): _enter()
		vel = Vector3.ZERO; return
	var d := pos.distance_to(her); var scared := 0.0
	if not ridden:
		var near: bool = d < Wariness.reach(her_v, trust, p) and her_v > float(p.calm_v)
		_fright_t = 0.0 if near else _fright_t + dt
		if spooked and _fright_t > float(p.calm_s): spooked = false; _say("has calmed down")
		if near and not spooked: spooked = true; scared = 1.0; looking = -1.0; there = false; _flee = _flat(pos - her); _say("flees")
		trust = Wariness.company(trust, d, her_v, scared, dt, p)
	var goal := spot; var v_: float = p.cruise; var look := Vector3.ZERO; var tip := 0.0; var low := float(p.high)
	if looking >= 0.0:
		looking += dt; _ring += dt * 0.32; goal = her + Vector3(cos(_ring), -0.12, sin(_ring)) * 1.7; v_ = 0.62
		if looking > float(p.look_s) or her_v > float(p.calm_v): looking = -1.0; _looked = t
	elif spooked: goal = _way(pos + _flee * 12.0, low); v_ = p.hurry
	elif spot == Vector3.INF:
		goal = _way(edge if pos.distance_to(edge) > 6.0 and state_t < 400.0 else pos + _flat(edge - her) * 8.0, low)
		if (pos.distance_to(edge) < 6.0 or state_t > 400.0) and d > float(p.gone_m): _go(AWAY); there = false; _say("is gone"); pos = Vector3(0, -900, 0); vel = Vector3.ZERO; return
	else:
		match act:
			"searches": var q := _poke(dt); goal = q[0]; v_ = q[1]; look = q[2]; tip = q[3]
			"feeds", "goes its round":      # slowly round the place, nose down
				if _flat2(spot - pos) < 5.0:
					_arrived(); var u := t * 0.11; goal = spot + Vector3(cos(u), 0, sin(u)) * 2.2; goal.y = float(floor_y.call(goal.x, goal.z)) + body.half + 0.12; v_ = 0.32; tip = -0.18
				else: goal = _way(spot, low)
			"breathes":
				goal = Vector3(spot.x, surface - 0.16, spot.z); v_ = 0.8
				if surface - pos.y < 0.4: _arrived(); v_ = 0.12; look = body.fwd()
			_:
				if pos.distance_to(spot) < float(p.near_m): _arrived(); v_ = 0.25; look = face; goal.y += 0.06 * sin(t * 0.7)
				else: goal = _way(spot, low)
		if state == ARRIVE and not ridden and holdable() and d < float(p.linger_m) and not there: v_ = maxf(float(p.slow), v_ * 0.6)      # it knows her: it takes its time
		if looking < 0.0 and act == "searches" and poked <= 0.0 and temper.curious >= float(p.look_curious) and trust > float(p.look_trust) and her_v < 0.6 and d < float(p.look_m) and t - _looked > float(p.look_every): looking = 0.0; _ring = atan2(pos.z - her.z, pos.x - her.x); _say("looks at her")
	if ridden and not there: v_ = p.ride_v
	elif d < 1.7 and not there and poked <= 0.0: goal += (_flat(pos - her) + Vector3.UP * 0.3) * (1.7 - d) * 5.0      # past her, not through her
	body.step(dt, goal, v_, floor_y, solids, look, tip, spooked and _fright_t < 1.0)
	pos = body.pos; vel = body.vel; fwd = body.fwd()

func _flat2(q: Vector3) -> float: return Vector2(q.x, q.z).length()
func _arrived() -> void:
	if there: return
	there = true; _go(STAY); _say(act)

## The way over the ground: a point some metres on, at its own height over the bottom; the place itself once it is close.
func _way(to: Vector3, low: float) -> Vector3:
	var f := to - pos; f.y = 0.0; var l := f.length()
	if l < 5.0: return to
	for k in [0.6, 1.2, 2.0, 3.0]:                 # a wall: up along it, not into it
		var e := pos + f / l * float(k); var h: float = float(floor_y.call(e.x, e.z)) + float(body.half) + 0.2
		if h - pos.y > float(k) * 0.9: return pos + f / l * 0.1 * float(k) + Vector3.UP * minf(h - pos.y, 3.0)
	var q := pos + f / l * 5.0; var hi := -INF
	for k in [0.8, 1.8, 3.2, 5.0]: var e := pos + f / l * float(k); var h := float(floor_y.call(e.x, e.z)); hi = maxf(hi, h + (h - pos.y) * (5.0 / float(k) - 1.0) if h > pos.y - low * 0.7 else h)      # a wall just ahead: up it in time
	q.y = hi + low; if surface - q.y < 0.5: q.y = surface - 0.5
	return q

## The snout into a hole: round to its open side, in as far as the shoulders let it, a pull of the throat, and out. Then it noses about before the door.
func _poke(dt: float) -> Array:
	var low := 0.42; var door := spot + face * 2.4; door.y = maxf(door.y - 0.2, float(floor_y.call(door.x, door.z)) + low); var mouth := spot + face * 0.75; mouth.y = maxf(spot.y - 0.05, float(floor_y.call(mouth.x, mouth.z)) + body.half)
	if poked >= 0.0:
		var off := pos - spot; off.y = 0.0
		if poked == 0.0 and not (off.normalized().dot(face) > 0.8 and off.length() < 3.4):
			var side := door
			if off.normalized().dot(face) < 0.0 and off.length() < 6.0: side = spot + (face + _flat(off - face * off.dot(face))).normalized() * 3.6; side.y = float(floor_y.call(side.x, side.z)) + low      # round the coral, not over it
			return [_way(side, low), p.cruise, Vector3.ZERO, 0.0]
		var to := pos.distance_to(mouth)
		if to < 0.35 or poked > 0.0:
			if poked == 0.0: _arrived(); _say("puts its head in")
			poked += dt
			if poked > float(p.poke_s): poked = -1.0
		return [mouth, 0.55, -face, -0.16 * smoothstep(0.2, 1.2, poked)]
	var u := t * 0.25; var r := spot + face * 3.4 + Vector3(cos(u), 0, sin(u)) * 1.5; r.y = float(floor_y.call(r.x, r.z)) + low
	return [r, 0.45, Vector3.ZERO, 0.0]

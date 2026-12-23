## M08 Wary, visitor 0.1.0 (22 Dec 2026): one large animal that comes to a place, stays a while and goes on its way: a turtle
## at a cleaning station. It swims a fixed route (a smooth curve through the points it is given), slows down onto the station,
## hangs there while small fish clean it, and leaves. Come at it fast and it passes without stopping; wait near it calmly and
## it stays, lets her nearer every visit, and leaves slowly enough to be held (riding stays a separate act: M02 body_act).
## Engine-free, fixed step. Read: pos, fwd, vel, state, trust, holdable().
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
enum { AWAY, ARRIVE, STAY, LEAVE }
const NAMES := ["away", "arriving", "cleaned", "leaving"]
const VISITOR := {"fid_m": 5.0, "trust_k": 0.25, "trust_s": 22.0, "notice_m": 16.0,
	"cruise": 1.25, "hurry": 2.6, "slow": 0.45, "ride_v": 2.1,   # m/s: on its way, spooked, leaving someone it knows, carrying her
	"stay_s": 30.0, "away_s": 14.0, "brake": 0.16, "hold_trust": 0.45, "linger_m": 9.0, "linger_s": 25.0,
	"wait_m": 0.0,                       # m: on its way too, it slows for someone it knows who is this near (0 = it does not)
	"call_m": 0.0,                       # m: it sets out only once she is this near its station (0 = it comes by its own time): nothing big passes unseen
	"calm_s": 0.0}                       # s without a new fright after which it forgives (0 = not on this visit)

var p := {}
var pts := PackedVector3Array()        # the route, one point every STEP metres
const STEP := 0.25
var length := 0.0
var station := 0.0                     # m along the route
var s := 0.0
var v := 0.0
var _a := 0.0
var state := ARRIVE
var state_t := 0.0
var trust := 0.0
var spooked := false                   # this visit
var _fright_t := 0.0
var ridden := false                    # set by the caller while she holds on
var visits := 0                        # finished stays
var dropped := false                   # true on the step a cleaned visitor leaves (it sheds a flake)
var pos := Vector3.ZERO
var fwd := Vector3.FORWARD
var vel := Vector3.ZERO
var t := 0.0

func setup(route: PackedVector3Array, station_i: int, params := {}, start_s := 0.0) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(VISITOR, true); p.merge(params, true)
	if p.has("who"): Nature.shape(p, Nature.Individual.temper(int(p.who), p))      # which turtle it is; without a number, the ordinary one
	pts = PackedVector3Array()
	var acc := 0.0
	var last := route[0]; pts.append(last)
	for i in route.size() - 1:             # centripetal enough for hand-set points 8-25 m apart: Catmull-Rom, then even spacing
		if i == station_i: station = acc
		var a := route[maxi(i - 1, 0)]; var b := route[i]; var c := route[i + 1]; var d := route[mini(i + 2, route.size() - 1)]
		var m := int(b.distance_to(c) / 0.02) + 1
		for j in range(1, m + 1):
			var q := b.cubic_interpolate(c, a, d, float(j) / m)
			var l := q.distance_to(last)
			if l >= STEP:
				last = last + (q - last) * (STEP / l); pts.append(last); acc += STEP
	if station_i >= route.size() - 1: station = acc
	length = acc
	s = clampf(start_s, 0.0, length); v = p.cruise; state = ARRIVE if s < station else LEAVE
	if float(p.call_m) > 0.0: state = AWAY; state_t = p.away_s
	_place(0.0)

func at(x: float) -> Vector3:
	var u := clampf(x / STEP, 0.0, pts.size() - 1.001)
	var i := int(u)
	return pts[i].lerp(pts[i + 1], u - i)

func _go(st: int) -> void: state = st; state_t = 0.0

func holdable() -> bool:
	return state != AWAY and trust >= float(p.hold_trust) and not spooked

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; state_t += dt; dropped = false
	var d := pos.distance_to(her)
	var scared := 0.0
	if state != AWAY and not ridden:
		var near: bool = d < Wariness.reach(her_v, trust, p)
		_fright_t = 0.0 if near else _fright_t + dt
		if spooked and float(p.calm_s) > 0.0 and _fright_t > float(p.calm_s): spooked = false
		if near and not spooked:
			spooked = true; scared = 1.0
			if state == STAY: _go(LEAVE)
		trust = Wariness.company(trust, d, her_v, scared, dt, p)
	var goal := 0.0
	match state:
		AWAY:
			v = 0.0; _a = 0.0
			if state_t >= float(p.away_s) and (float(p.call_m) <= 0.0 or her.distance_to(at(station)) < float(p.call_m)): s = 0.0; v = p.cruise; spooked = false; _go(ARRIVE)
		ARRIVE:
			goal = p.hurry if spooked else minf(p.cruise, sqrt(2.0 * float(p.brake) * maxf(station - s, 0.0)) + 0.02)
			if holdable() and not ridden and d < float(p.wait_m): goal = minf(goal, p.slow)
			if ridden: goal = p.ride_v
			if s >= station - 0.06:
				if spooked: _go(LEAVE)
				else: _go(STAY)
		STAY:
			goal = 0.0
			if state_t >= float(p.stay_s): visits += 1; dropped = true; _go(LEAVE)
		LEAVE:
			goal = p.hurry if spooked else p.cruise
			if ridden: goal = p.ride_v
			elif holdable() and d < float(p.linger_m) and state_t < float(p.linger_s): goal = p.slow      # it knows her: it takes its time
			goal = minf(goal, sqrt(2.0 * 0.35 * maxf(length - s, 0.0)) + 0.15)
			if s >= length - 0.3 and not ridden: _go(AWAY)
	if state != AWAY:
		var y := 2.7725887 / (0.35 if spooked else 0.8)       # speed eases to its goal (critically damped): no jerk in its swim
		var j0 := v - goal; var j1 := _a + j0 * y; var e := exp(-y * dt)
		v = maxf(0.0, e * (j0 + j1 * dt) + goal); _a = e * (_a - j1 * y * dt)
		s = minf(s + v * dt, length)
	_place(dt)

func _place(dt: float) -> void:
	var q := at(s)
	var ahead := at(s + 1.6) - at(maxf(s - 0.8, 0.0))
	q.y += 0.10 * sin(t * 0.9) * clampf(1.0 - v / 1.0, 0.0, 1.0)     # hangs and breathes with the swell when it stands still
	var f := ahead.normalized() if ahead.length() > 0.05 else fwd
	fwd = f if dt <= 0.0 else fwd.slerp(f, 1.0 - exp(-2.2 * dt)).normalized()
	vel = (q - pos) / dt if dt > 0.0 and pos != Vector3.ZERO and state != AWAY else fwd * v
	if vel.length() > 6.0: vel = fwd * v            # the jump back to the start of the route is no swim
	pos = q

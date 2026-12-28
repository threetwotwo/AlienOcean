## M09 Vehicles: getting into a small sub from below, sitting in it, driving it, getting out again, core 0.2.0 (thread "Design and build the ships", 25 Dec 2026, 28 Dec).
## The door is an open ring in the belly: the cabin holds air like a diving bell, so there is no hatch to wait for and the picture never cuts.
## Prior work: Thalassa v20.19 boarded by a fade of the camera (runtime.js enterVessel); the shape here is that of resting and riding
## (core/m02_motor/body_act.gd): the motor's act places her eye, body_rig.gd draws the pose between two others with blend_chain.
##   to_door   she really swims (hull and rock stop her), steered round the hull to the place under the ring; the ship comes to meet her: what she still has to go round it, it goes the other way (it picks her up)
##   enter     her eye runs along a curve in the SUB'S frame: up through the ring, round the driver's seat and down into it; the sub may drift or turn meanwhile
##   seated    she drives (seat 0) or is carried (seats 1 and 2, the sofa behind)
##   wait_out  she asked to leave: the sub brakes and lifts itself until there is room under the door
##   leave     the same curve backwards, and she swims on with the sub's own speed
## A vessel answers: rec (small_sub.json), frame() -> Transform3D, velocity: Vector3, sub (submersible.gd), drive(dt, input), room_below() -> float (m under the door).
extends RefCounted
const RoundHull := preload("res://core/m09_vessel/round_hull.gd")

const REACH := 5.5            # m from her eye to the door: wherever she is within 4.8 m of the hull, since it turns its nose to her and the door lies behind its middle
const EYE_UP := 0.62          # seated eye over the seat (body_act SEAT_EYE_UP)
const EYE_FWD := 0.06
const FEET_IN := 0.25         # her feet stand this much closer together than on a stool, or her knees lean on what holds lever and stick (tools/ship_fit.gd)
const UNDER := 0.85           # m: her eye this far under the ring before she goes up (she lies flat there: shallow water leaves 1.5 m under the door)
const PATH_SPEED := 1.45      # m/s along the curve, in and out: nobody likes to wait
const MEET := 2.2             # m/s the ship comes to meet her with at most
const MEET_NEAR := 0.9        # m before the place under the ring from which both slow down
const CATCH := 0.7            # m from the place under the ring: there the curve takes her (0.55 before: a swell carried her past it, and she came back for it)
const STEEP := 0.4            # so much of her way sideways she leaves to the ship where it cannot come up or down to her
const FLEE := 0.3             # m/s: at most so fast the ship draws away from her along her way, to keep her clear of the hull
const SWIM_TURN := 2.6        # rad/s
const LOOK := Vector2(1.2, 0.7)

var vessel = null
var seat := 0
var phase := ""
var phase_t := 0.0
var dur := 1.0
var want_out := false
var meets := true             # the ship comes to meet her (tests plant false: it only waits)
var follows := true           # it goes along with what shoves her, and waits for her where it cannot rise (tests plant false: it comes straight at her, as before)
var refused := ""
var look_yaw := 0.0
var look_pitch := 0.0
var _pts := PackedVector3Array()
var _len := 1.0
var _stuck := 0.0
var _water = null             # the free water round the hull (round_hull.gd) and where in it she swims to now
var _path := PackedVector3Array()
var _to := Vector3.ZERO
var _ask := 0.0
var _best := INF
var _dives := 0.0             # 0..1: she has the way down to herself, and dives head first (an arms' pull starts her: from an upright hover twice as deep in 2 s as on her kick alone)
var _yaw0 := 0.0
var _att0 := 0.0
var _off := Vector3.ZERO      # where her eye really was when the curve took over, against its start; gone by half way

static func _v(a) -> Vector3: return Vector3(a[0], a[1], a[2])
static func ease5(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

## the same with a running start: she comes swimming and does not stop under the ring first
static func _swing(x: float) -> float: var t := clampf(x, 0.0, 1.0); return ease5(t) + 0.75 * t * (1.0 - t) * (1.0 - t) * (1.0 - t)

func u() -> float: return clampf(phase_t / dur, 0.0, 1.0)
func holding() -> bool: return phase != "to_door"
func door() -> Vector3: return _v(vessel.rec.door)
func seat_local() -> Transform3D: return Transform3D(Basis(), _v(vessel.rec.seats[seat].at))
func seat_xf() -> Transform3D: return cabin() * seat_local()
func cabin() -> Transform3D: return vessel.cabin() if vessel.has_method("cabin") else vessel.frame()      # the ball she sits in: it stays level while the hull dives and leans round it
func _tip() -> float: return cabin().basis.get_euler().x      # she leans with the ball she sits in
func eye_local() -> Vector3: return seat_local() * Vector3(0, EYE_UP, -EYE_FWD)
func door_way() -> Vector3: return _v(vessel.rec.get("door_way", [0, -1, 0]))      # which way the door looks out of the hull: straight down, or down and back
func under_door() -> Vector3: return door() + door_way() * UNDER
static func water(rec: Dictionary): return RoundHull.of(rec, _v(rec.door) + _v(rec.get("door_way", [0, -1, 0])) * UNDER)      # the free water round the hull, laid out once
func hands() -> Array:
	var f: Transform3D = cabin(); var h: Array = vessel.rec.seats[seat].hands
	return [f * _v(h[0]), f * _v(h[1])]
func feet(side_of: Callable) -> Array:      # side_of(seat, side) -> where her foot hangs; here it stands on the cabin floor
	var f: Transform3D = cabin(); var out := []
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = f.affine_inverse() * (side_of.call(seat_xf(), s) as Vector3)
		p.x = lerpf(p.x, _v(vessel.rec.seats[seat].at).x, FEET_IN); p.y = maxf(p.y, float(vessel.rec.seats[seat].feet_y) + 0.065); out.append(f * p)
	return out

## how much of the seated pose she has (0 swimming .. 1 seated)
func sit_w() -> float:
	match phase:
		"enter": return ease5((u() - 0.45) / 0.55)
		"leave": return 1.0 - ease5(u() / 0.55)
		"seated", "wait_out": return 1.0
	return 0.0

func _go(p: String) -> void: phase = p; phase_t = 0.0

## "" = she can; else why not
static func why_not(v, s) -> String:
	if v == null: return "no sub"
	if s.shore_grounded: return "not swimming"
	if s.pos.distance_to(v.frame() * _v(v.rec.door)) > REACH: return "out of reach"
	if v.velocity.length() > 1.6: return "the sub is moving"
	return ""

func begin(v, s, seat_i := 0) -> bool:
	refused = why_not(v, s)
	if refused != "": return false
	vessel = v; seat = seat_i; want_out = false; _stuck = 0.0; _best = INF; _water = null; _path = PackedVector3Array(); _ask = 0.0; _dives = 0.0; _go("to_door")
	return true

## A curve through the points, even speed along it (Catmull-Rom, measured in 24 steps a piece).
func _curve(p: Array) -> void:
	var q := [p[0] * 2.0 - p[1]] + p + [p[-1] * 2.0 - p[-2]]
	_pts = PackedVector3Array(); _len = 0.0
	for i in range(1, q.size() - 2):
		for k in 24:
			_pts.append((q[i] as Vector3).cubic_interpolate(q[i + 1], q[i - 1], q[i + 2], k / 24.0))
	_pts.append(p[-1])
	for i in range(1, _pts.size()): _len += _pts[i].distance_to(_pts[i - 1])
	dur = maxf(2.0, _len / PATH_SPEED)
func _at(x: float) -> Vector3:
	var want := clampf(x, 0.0, 1.0) * _len
	for i in range(1, _pts.size()):
		var d := _pts[i].distance_to(_pts[i - 1])
		if want <= d: return _pts[i - 1].lerp(_pts[i], want / maxf(d, 1e-6))
		want -= d
	return _pts[-1]
## under the ring, up through it, then the seat's own way round what stands in the cabin (record: seats[].via), and down into the seat
func _way() -> Array: return [under_door(), door() - door_way() * 0.05] + (vessel.rec.seats[seat].via as Array).map(_v) + [eye_local()]

## One tick. inp: the motor's input (rewritten while she swims to the door). True = her eye was placed here.
func step(dt: float, s, inp: Dictionary) -> bool:
	phase_t += dt
	match phase:
		"to_door":
			_steer(dt, s, inp)
			if phase == "to_door" or phase == "": return false
		"wait_out":
			vessel.drive(dt, {})
			if vessel.room_below() >= float(vessel.rec.door_room) and vessel.velocity.length() < 0.8: _curve(_way()); _yaw0 = 0.0; _go("leave")
		"seated":
			if want_out: _go("wait_out"); vessel.drive(dt, {})
			elif seat == 0: vessel.drive(dt, inp)
	var f: Transform3D = cabin(); var before: Vector3 = s.pos; var yaw: float = vessel.sub.yaw
	match phase:
		"enter":
			var w := _swing(u())
			s.pos = f * (_at(w) + _off * (1.0 - ease5(u() * 2.0)))
			s.yaw = wrapf(yaw + _yaw0 * (1.0 - ease5(u() * 1.6)), -PI, PI)
			_upright(s, lerpf(_att0, PI * 0.5, ease5(u() * 2.5)), dt)
			s.pitch = lerpf(s.pitch, _tip(), 1.0 - exp(-4.0 * dt)); look_yaw = 0.0; look_pitch = 0.0
			s.target_yaw = s.yaw; s.target_pitch = s.pitch
			if u() >= 1.0: _go("seated")
		"seated", "wait_out":
			s.pos = f * eye_local(); s.yaw = yaw; s.pitch = _tip()
			if seat == 0 and phase == "seated":
				s.target_yaw = vessel.sub.aim_yaw; s.target_pitch = vessel.sub.aim_pitch
				look_yaw = wrapf(vessel.sub.aim_yaw - yaw, -PI, PI); look_pitch = vessel.sub.aim_pitch - _tip()
			else:      # a passenger looks round freely
				look_yaw = clampf(wrapf(s.target_yaw + inp.get("yaw_delta", 0.0) - yaw, -PI, PI), -LOOK.x, LOOK.x); look_pitch = clampf(s.target_pitch + inp.get("pitch_delta", 0.0) - _tip(), -LOOK.y, LOOK.y)
				s.target_yaw = wrapf(yaw + look_yaw, -PI, PI); s.target_pitch = _tip() + look_pitch
			_upright(s, PI * 0.5, dt)
		"leave":
			s.pos = f * _at(1.0 - ease5(u())); s.yaw = yaw; s.pitch = lerpf(s.pitch, 0.0, 1.0 - exp(-3.0 * dt)); look_yaw *= exp(-5.0 * dt); look_pitch *= exp(-5.0 * dt)
			s.target_yaw = s.yaw; s.target_pitch = s.pitch; _upright(s, PI * 0.5, dt)
	s.vel = (s.pos - before) / maxf(dt, 1e-5) if phase in ["enter", "leave"] else vessel.velocity
	if phase == "leave" and u() >= 1.0: s.vel = vessel.velocity; phase = ""
	return true

func _upright(s, pitch: float, _dt: float) -> void:
	if s.has_method("feel_attitude"): s.feel_attitude(pitch, 0.0, false, s.yaw)

## she swims to the place under the ring, round the hull when it is in the way
func _steer(dt: float, s, inp: Dictionary) -> void:
	var f: Transform3D = vessel.frame(); var e: Vector3 = f.affine_inverse() * s.pos; var goal := under_door(); var d := e.distance_to(goal)
	if vessel.velocity.length() < 1.6 and vessel.room_below() < float(vessel.rec.door_room) and phase_t > 6.0: refused = "no room under the sub"; phase = ""; return
	if d < CATCH and e.y < door().y - 0.42:
		_curve(_way()); _off = cabin().affine_inverse() * s.pos - _pts[0]; _yaw0 = wrapf(s.yaw - vessel.sub.yaw, -PI, PI); _att0 = float(s.get("att_pitch")) if s.get("att_pitch") != null else 0.0; _go("enter"); return
	if _water == null: _water = water(vessel.rec)
	_ask -= dt
	if _ask <= 0.0:      # one way, kept to while any of it is in sight (else she would change sides on the way); looked at again and again, for the ship turns to her while she comes
		_ask = 0.1; _to = _water.ahead(e, _path) if not _path.is_empty() else Vector3.INF
		if _to == Vector3.INF: _path = _water.way(e); _to = _water.ahead(e, _path); if _to == Vector3.INF: _to = _path[0]
	var to := _to; var w: Vector3 = f * to - s.pos; if meets: w = f.basis * _meet(dt, f, e, to, d, s.vel) * w.length()
	var yaw_want := atan2(-w.x, -w.z) if Vector2(w.x, w.z).length() > maxf(0.25, 0.35 * absf(w.y)) else float(s.target_yaw); var pitch_want := clampf(atan2(w.y, Vector2(w.x, w.z).length()), -1.2, 1.2)
	var err := wrapf(yaw_want - s.target_yaw, -PI, PI); var looks := Vector3(-sin(s.target_yaw) * cos(s.target_pitch), sin(s.target_pitch), -cos(s.target_yaw) * cos(s.target_pitch))      # (straight down below her every heading is right)
	inp.yaw_delta = clampf(err, -SWIM_TURN * dt, SWIM_TURN * dt); inp.pitch_delta = clampf(pitch_want - s.target_pitch, -2.0 * dt, 2.0 * dt)
	inp.forward = clampf(d * 0.7, 0.35, 1.0) * clampf(looks.dot(w.normalized()) * 1.5 - 0.4, 0.0, 1.0); inp.right = 0.0; inp.up = -_dives; inp.forward *= 1.0 - 0.8 * _dives; inp.boost = false; inp.jump_held = false
	if d < _best - 0.03: _best = d; _stuck = 0.0
	else: _stuck += dt
	if _stuck > 7.0: refused = "could not reach the door"; phase = ""

## The ship comes to meet her: it moves so that the next free place on her way round it comes to her along the straight line between the two, which is the way she swims, turned about. So the two never meet hull on head, and she has less than half the way left.
## What the water shoves her aside, it goes along with, so she stays on that line. Under the water's top it cannot rise and over the sand it cannot sink: then she has the whole way down to herself, so she dives steeply and it comes only as fast sideways as she gets down
## (before 28 Dec 2026 it came sideways all the same, slid in under her in 5 m of water, and she had to go round it once more). It keeps the room it needs under its door, and holds still where it touches rock (submersible.gd slides it along).
## Returns which way she had better swim (ship's frame).
func _meet(dt: float, f: Transform3D, e: Vector3, to: Vector3, d: float, her_vel: Vector3) -> Vector3:
	var need: float = float(vessel.rec.door_room) + 0.1 - vessel.room_below(); var c: Dictionary = vessel.sub.config; var rise: float = c.surface_y - c.surface_draft - vessel.sub.pos.y
	var her: Vector3 = f.basis.inverse() * her_vel; var line := (to - e).normalized(); var own := MEET * clampf(d / MEET_NEAR, 0.15, 1.0)
	var go := go_meet(her, line, own, clampf(-need * 1.5, 0.0, MEET), clampf(rise * 1.5, 0.0, MEET)); var lacks := clampf(1.0 - absf(go.y) / maxf(absf(line.y) * own, 0.01), 0.0, 1.0) if follows else 0.0
	if not follows: go = -line * MEET * clampf(minf(d / MEET_NEAR, e.distance_to(to) * 1.5 / MEET), 0.15, 1.0)
	var v: Vector3 = f.basis.inverse() * vessel.velocity; var push := (go - v) * 0.9 + go * 0.45
	vessel.drive(dt, {"right": clampf(push.x, -1.0, 1.0), "up": maxf(clampf(push.y, -1.0, 1.0), clampf(need * 1.5, -1.0, 0.6)), "forward": clampf(-push.z, -1.0, 1.0), "pitch_delta": clampf(-float(vessel.sub.aim_pitch), -0.8 * dt, 0.8 * dt)})
	_dives = lacks * smoothstep(0.2, 0.6, -line.y)
	return Vector3(line.x, 0, line.z) * (1.0 - STEEP * lacks * smoothstep(0.1, 0.5, absf(line.y))) + Vector3(0, line.y, 0)

## how the ship should move (its own frame, m/s): her = her speed, line = which way she has to go, own = how fast it comes along it, sink and rise = how fast it can go down and up here
static func go_meet(her: Vector3, line: Vector3, own: float, sink: float, rise: float) -> Vector3:
	var fast := maxf(her.dot(line), 0.0) + own; var go := her - line * fast; var y := clampf(go.y, -sink, rise)
	if absf(go.y - y) > 0.01 and absf(line.y) > 0.1:
		fast = clampf((her.y - y) / line.y, 0.0, fast); go = her - line * fast; go.y = y; var flat := Vector3(line.x, 0, line.z).normalized(); go += flat * minf(FLEE - go.dot(flat), 0.0)
	return go.limit_length(MEET)

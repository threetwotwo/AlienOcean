## M09 Vehicles: getting into a small sub from below, sitting in it, driving it, getting out again, core 0.1.0 (thread "Design and build the ships", 25 Dec 2026).
## The door is an open ring in the belly: the cabin holds air like a diving bell, so there is no hatch to wait for and the picture never cuts.
## Prior work: Thalassa v20.19 boarded by a fade of the camera (runtime.js enterVessel); the shape here is that of resting and riding
## (core/m02_motor/body_act.gd): the motor's act places her eye, body_rig.gd draws the pose between two others with blend_chain.
##   to_door   she really swims (hull and rock stop her), steered round the hull to the place under the ring
##   enter     her eye runs along a curve in the SUB'S frame: up through the ring, round the driver's seat and down into it; the sub may drift or turn meanwhile
##   seated    she drives (seat 0) or is carried (seats 1 and 2, the sofa behind)
##   wait_out  she asked to leave: the sub brakes and lifts itself until there is room under the door
##   leave     the same curve backwards, and she swims on with the sub's own speed
## A vessel answers: rec (small_sub.json), frame() -> Transform3D, velocity: Vector3, sub (submersible.gd), drive(dt, input), room_below() -> float (m under the door).
extends RefCounted

const REACH := 5.5            # m from her eye to the door: wherever she is within 4.8 m of the hull, since it turns its nose to her and the door lies behind its middle
const EYE_UP := 0.62          # seated eye over the seat (body_act SEAT_EYE_UP)
const EYE_FWD := 0.06
const UNDER := 0.85           # m: her eye this far under the ring before she goes up (she lies flat there: shallow water leaves 1.5 m under the door)
const PATH_SPEED := 1.0       # m/s along the curve
const SWIM_TURN := 2.6        # rad/s
const LOOK := Vector2(1.2, 0.7)

var vessel = null
var seat := 0
var phase := ""
var phase_t := 0.0
var dur := 1.0
var want_out := false
var refused := ""
var look_yaw := 0.0
var look_pitch := 0.0
var _pts := PackedVector3Array()
var _len := 1.0
var _stuck := 0.0
var _leg := ""               # the way to the door: "out" past the hull's side, "down" beside it, "in" under it
var _side := 1.0
var _best := INF
var _yaw0 := 0.0
var _att0 := 0.0
var _off := Vector3.ZERO      # where her eye really was when the curve took over, against its start; gone by half way

static func _v(a) -> Vector3: return Vector3(a[0], a[1], a[2])
static func ease5(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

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
func hands() -> Array:
	var f: Transform3D = cabin(); var h: Array = vessel.rec.seats[seat].hands
	return [f * _v(h[0]), f * _v(h[1])]
func feet(side_of: Callable) -> Array:      # side_of(seat, side) -> where her foot hangs; here it stands on the cabin floor
	var f: Transform3D = cabin(); var out := []
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = f.affine_inverse() * (side_of.call(seat_xf(), s) as Vector3)
		p.y = maxf(p.y, float(vessel.rec.seats[seat].feet_y) + 0.065); out.append(f * p)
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
	vessel = v; seat = seat_i; want_out = false; _stuck = 0.0; _best = INF; _leg = ""; _go("to_door")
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
	dur = maxf(2.4, _len / PATH_SPEED)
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
			var w := ease5(u())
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
	if d < 0.45 and e.y < door().y - 0.42:
		_curve(_way()); _off = e - _pts[0]; _yaw0 = wrapf(s.yaw - vessel.sub.yaw, -PI, PI); _att0 = float(s.get("att_pitch")) if s.get("att_pitch") != null else 0.0; _go("enter"); return
	var half := 0.0; var fore := 0.0; var aft := 0.0      # before or behind the hull: down where she is, then in under it between the tubes; beside or above it: out past the hull's side, down beside it, then in under it: one way, kept to, and each leg wants a little more room than it needs, or she swims to and fro at the edge between two
	for q in vessel.rec.hull_balls: half = maxf(half, absf(q[0]) + float(q[3])); fore = minf(fore, float(q[2]) - float(q[3])); aft = maxf(aft, float(q[2]) + float(q[3]))
	if _leg == "": _side = 1.0 if e.x >= 0.0 else -1.0; _leg = "in" if not _hull_between(e, goal, 0.36) else ("under" if (e.z < fore - 0.3 or e.z > aft + 0.3) and absf(e.x) < 0.9 else "out")
	if _leg == "in" and _hull_between(e, goal, 0.15): _side = 1.0 if e.x >= 0.0 else -1.0; _leg = "out"
	if _leg == "out" and absf(e.x) >= half + 0.32: _leg = "down"
	if (_leg == "down" or _leg == "under") and not _hull_between(e, goal, 0.33): _leg = "in"      # (under the battery tubes there is 0.40 m)
	var to := goal
	if _leg == "out": to = Vector3(_side * (half + 0.65), e.y, clampf(e.z, -0.6, 1.9))
	elif _leg == "under": to = Vector3(clampf(e.x, -0.5, 0.5), goal.y, minf(e.z, fore - 0.5) if e.z < 0.0 else maxf(e.z, aft + 0.5))
	elif _leg == "down": to = Vector3(_side * (half + 0.42), goal.y, goal.z)
	var w: Vector3 = f * to - s.pos; var yaw_want := atan2(-w.x, -w.z) if Vector2(w.x, w.z).length() > 0.25 else float(s.target_yaw); var pitch_want := clampf(atan2(w.y, Vector2(w.x, w.z).length()), -1.2, 1.2)
	var err := wrapf(yaw_want - s.target_yaw, -PI, PI)
	inp.yaw_delta = clampf(err, -SWIM_TURN * dt, SWIM_TURN * dt); inp.pitch_delta = clampf(pitch_want - s.target_pitch, -2.0 * dt, 2.0 * dt)
	inp.forward = clampf(w.length() * 0.7, 0.22, 0.8) * clampf(cos(err) * 1.5 - 0.5, 0.0, 1.0); inp.right = 0.0; inp.up = 0.0; inp.boost = false; inp.jump_held = false
	if d < _best - 0.03: _best = d; _stuck = 0.0
	else: _stuck += dt
	if _stuck > 7.0: refused = "could not reach the door"; phase = ""

func _hull_between(a: Vector3, b: Vector3, room := 0.42) -> bool:
	for q in vessel.rec.hull_balls:
		var c := _v(q)
		if Geometry3D.get_closest_point_to_segment(c, a, b).distance_to(c) < float(q[3]) + room: return true
	return false

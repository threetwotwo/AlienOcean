## M39 companion flight 0.2.0 (companions thread, 25 Dec 2026): a small machine that keeps a swimmer company. Engine-free; whatever body is drawn, this moves it.
## Ported from Gary's Thalassa v20.19 core/companion-ai.js (SphericalCompanionAI): thrust that ramps up, water drag, a soft arrival, damped turning, a lean into turns.
## CHANGED: Thalassa's scout roams 7.5 to 16.5 m away; this one stays by her shoulder, on the open side, and never comes between her and the camera or what she looks at.
## step(dt, her, env): her = {pos (her middle), vel, move (how her middle really moves, also when she only turns round; without it: vel), yaw, look (unit), cam (camera place or null), busy (she films or looks closely)}
##   env = WorldQuery (nearest_surface, floor_height, ray) or null; water_top = height of the surface there; now = the current's velocity
extends RefCounted

const RADIUS := 0.36          # the ball it keeps free of rock (m): the Lop with his blades hanging is 0.76 wide
const SIDE := 1.15; const UP := 0.24; const AHEAD := 0.25            # its place by her shoulder (m)
const BUSY_SIDE := 0.85; const BUSY_BACK := 0.75; const BUSY_UP := 0.35      # and when she films: behind her
const KEEP := 0.88; const LONG := 0.45; const YIELD := 2.2; const YIELD_ROCK := 1.6      # m from her body's line to his middle he never asks to go under (she is about 0.3 wide, his blades 0.4); half her line while she swims; 1/s how early he gives way
const LEAD := 1.40; const LEAD_UP := 0.10; const LEAD_COST := 0.5      # where a way is too narrow for two it swims before her and lights it
const MAX_SPEED := 5.2        # m/s; she sprints slower than this
const THRUST := 7.0; const RAMP := 0.12                            # m/s2; s to follow a change of thrust
const PULL := 1.9             # 1/s: speed asked for per metre still to go
const DRAG_LIN := 0.35; const DRAG_QUAD := 0.055                    # of its speed through the water
const TURN_MAX := 2.4; const TURN_HALF := 0.22; const LEAN_HALF := 0.30                    # rad/s; s
const SWAP_AFTER := 1.2       # s the other side must be better before it changes sides
const LOST := 18.0            # m: farther than this it is out of touch (the caller prints it anew)

var pos := Vector3.ZERO; var vel := Vector3.ZERO; var push := Vector3.ZERO
var yaw := 0.0; var yaw_v := 0.0; var yaw_to := 0.0; var pitch := 0.0; var pitch_v := 0.0; var roll := 0.0; var roll_v := 0.0
var side := 1.0               # +1 at her right, -1 at her left, 0 before her
var swap_t := 0.0; var bob := 0.0; var lost := false
var look_at = null            # Vector3 it looks at, null = where she goes
var errand = null             # Vector3 it goes to and waits at instead of its place beside her, null = none

func place(p: Vector3, y := 0.0) -> void: pos = p; vel = Vector3.ZERO; push = Vector3.ZERO; yaw = y; yaw_to = y; yaw_v = 0.0; lost = false

## critically damped spring, exact for any dt -> [x, v]
static func _spring(x: float, v: float, goal: float, half: float, dt: float) -> Array:
	var w := 1.6784 / half; var d := x - goal; var k := v + w * d; var e := exp(-w * dt)
	return [goal + (d + k * dt) * e, (v - w * k * dt) * e]

func seat(her: Dictionary, s: float) -> Vector3:
	var f := Vector3(-sin(her.yaw), 0, -cos(her.yaw)); var r := Vector3(-f.z, 0, f.x)
	if her.get("busy", false): return her.pos + r * s * BUSY_SIDE - f * BUSY_BACK + Vector3.UP * BUSY_UP
	if s == 0.0: return her.pos + f * LEAD + Vector3.UP * LEAD_UP
	return her.pos + r * s * SIDE + f * AHEAD + Vector3.UP * UP

func _cost(s: float, her: Dictionary, env) -> float:
	if s == 0.0: return 9.0 if her.get("busy", false) else LEAD_COST + _bad(seat(her, s), her, env)
	return _bad(seat(her, s), her, env) + _soon(s, her, env)

## and where she will be in a moment: it makes room before the walls come
func _soon(s: float, her: Dictionary, env) -> float:
	if env == null: return 0.0
	var c := 0.0; var h := her.duplicate(); h.cam = null
	for t in [0.7, 1.4, 2.1]: c = maxf(c, _bad(seat(her, s) + her.vel * t, h, env))
	return c

## how bad a place is: in rock, or on the line from the camera to her
func _bad(p: Vector3, her: Dictionary, env) -> float:
	var b := 0.0
	if env != null:
		var n: Dictionary = env.nearest_surface(p, 0.8)
		if not n.is_empty(): b += clampf((RADIUS + 0.12 - n.dist) * 3.0, 0.0, 2.0)
	var c = her.get("cam")
	if c != null:
		var ab: Vector3 = her.pos - c; var u := clampf((p - c).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		b += clampf((0.55 - p.distance_to(c + ab * u)) * 3.0, 0.0, 2.0)
	return b

func step(dt: float, her: Dictionary, env = null, water_top := INF, now := Vector3.ZERO) -> void:
	bob += dt
	var here := _cost(side, her, env); var best := side; var least := here
	for s in [1.0, -1.0, 0.0]:
		var c := _cost(s, her, env)
		if c < least - 0.001: least = c; best = s
	swap_t = swap_t + dt if least + 0.35 < here else 0.0
	if swap_t > (SWAP_AFTER if here < 0.8 else 0.10) - 1e-6: side = best; swap_t = 0.0
	var goal: Vector3 = (seat(her, side) if errand == null else errand) + Vector3(0, 0.035 * sin(bob * 1.15), 0)
	# going to the other side it passes before her, never through her or the picture
	var rel: Vector3 = pos - her.pos; var to: Vector3 = goal - her.pos
	if errand == null and side != 0.0 and Vector2(rel.x, rel.z).dot(Vector2(to.x, to.z)) < 0.0 and rel.length() < 2.2 and not her.get("busy", false):
		goal = her.pos + Vector3(-sin(her.yaw), 0, -cos(her.yaw)) * LEAD + Vector3.UP * 0.35
	if env != null: goal = _free(goal, env, 3)
	goal.y = minf(goal.y, water_top - RADIUS - 0.1)
	lost = goal.distance_to(pos) > LOST
	var hv: Vector3 = her.vel if errand == null else Vector3.ZERO; var soft := Vector3.ZERO; var wall: Dictionary = env.nearest_surface(pos, 1.3) if env != null else {}
	if not wall.is_empty() and wall.dist < RADIUS + 0.12: soft = wall.normal * (RADIUS + 0.12 - wall.dist) * 14.0
	var p0 := pos
	# the flight itself in steps of 1/120 s at most, so it is the same at every tick rate; her place and the goal glide on with her
	var n := maxi(1, ceili(dt * 120.0 - 1e-6)); var h := dt / n; goal -= hv * dt
	for i in n:
		goal += hv * h; var want := (hv + (goal - pos) * PULL).limit_length(MAX_SPEED)
		want = _clear_of_her(want, her, dt - h * i)
		if not wall.is_empty():      # and never faster toward rock than he can stop
			var into: float = -want.dot(wall.normal); var may: float = maxf(0.0, wall.dist + (pos - p0).dot(wall.normal) - RADIUS - 0.08) * YIELD_ROCK
			if into > may: want += wall.normal * (into - may)
		var thrust := ((want - vel) * 4.0 + soft).limit_length(THRUST); var w := vel - now; var v0 := vel
		push = push.lerp(thrust, 1.0 - exp(-h / RAMP)); vel = (vel + (push - w * (DRAG_LIN + DRAG_QUAD * w.length())) * h).limit_length(MAX_SPEED); pos += (v0 + vel) * 0.5 * h
	if env != null: _stay_out(env)
	if pos.y > water_top - RADIUS: pos.y = water_top - RADIUS; vel.y = minf(vel.y, 0.0)
	# where it faces: what it looks at, else where she goes (Thalassa: yaw spring, thrust lean, bank into the turn)
	var l: Vector3 = (look_at - pos) if look_at != null else (hv if hv.length() > 0.3 else her.look)
	if Vector2(l.x, l.z).length() > 0.05:
		yaw_to += clampf(wrapf(atan2(-l.x, -l.z) - yaw_to, -PI, PI), -TURN_MAX * dt, TURN_MAX * dt)      # a big turn is taken calmly
		var ty := yaw + wrapf(yaw_to - yaw, -PI, PI); var s := _spring(yaw, yaw_v, ty, TURN_HALF, dt); yaw = wrapf(s[0], -PI, PI); yaw_v = s[1]
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw)); var right := Vector3(-fwd.z, 0, fwd.x)
	var s2 := _spring(pitch, pitch_v, clampf(asin(clampf(l.normalized().y, -0.82, 0.82)) - push.dot(fwd) * 0.022, -0.62, 0.52), LEAN_HALF, dt); pitch = s2[0]; pitch_v = s2[1]
	var s3 := _spring(roll, roll_v, clampf(yaw_v * 0.22 - push.dot(right) * 0.028, -0.34, 0.34), LEAN_HALF, dt); roll = s3[0]; roll_v = s3[1]

## The speed he asks for never closes on her faster than he can still give way: when she turns into him he slides out with her, before they meet.
func _clear_of_her(want: Vector3, her: Dictionary, ago: float) -> Vector3:
	var v: Vector3 = her.get("move", her.vel); var c: Vector3 = her.pos - v * ago; var half := v.normalized() * LONG * smoothstep(0.4, 1.2, v.length())
	var r := pos - (Geometry3D.get_closest_point_to_segment(pos, c - half, c + half) if half.length() > 0.01 else c); var d := r.length(); r = r / d if d > 1e-4 else Vector3.UP
	var closing := -(want - v).dot(r); var may := (d - KEEP) * YIELD
	return want + r * (closing - may) if closing > may else want

func _free(p: Vector3, env, times: int) -> Vector3:
	for i in times:
		var n: Dictionary = env.nearest_surface(p, 0.8)
		if n.is_empty() or n.dist >= RADIUS + 0.12: break
		p += n.normal * (RADIUS + 0.12 - n.dist)
	return p

func _stay_out(env) -> void:
	for i in 3:
		var n: Dictionary = env.nearest_surface(pos, RADIUS + 0.1)
		if n.is_empty() or n.dist >= RADIUS: return
		pos += n.normal * (RADIUS - n.dist); vel -= n.normal * minf(vel.dot(n.normal), 0.0)

func basis() -> Basis: return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)

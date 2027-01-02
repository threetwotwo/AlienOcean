## M39 companion flight 0.3.0 (companions thread, 26 Dec 2026): a small machine that keeps a swimmer company. Engine-free; whatever body is drawn, this moves it.
## Ported from Gary's Thalassa v20.19 core/companion-ai.js (SphericalCompanionAI): thrust that ramps up, water drag, a soft arrival, damped turning, a lean into turns.
## CHANGED: Thalassa's scout roams 7.5 to 16.5 m away; this one stays by her shoulder, on the open side, and never comes between her and the camera or what she looks at.
## step(dt, her, env): her = {pos (her middle), vel, move (how her middle really moves, also when she only turns round; without it: vel), yaw, look (unit), cam (camera place or null), busy (she films or looks closely)}
##   her.hull = m, when she sits in a ship: then `her` is the ship (pos its middle, hull the ball round it) and he flies ahead of it, in her sight; her.others = [{pos, vel, r}]: ships that wait near, he goes round them
##   env = WorldQuery (nearest_surface, floor_height, ray) or null; water_top = height of the surface there; now = the current's velocity
extends RefCounted
const Ears := preload("res://core/m39_companion/atlas_ears.gd")

const RADIUS := 0.36          # the ball it keeps free of rock (m): the Lop with his blades hanging is 0.76 wide
const SIDE := 1.0; const UP := 0.55; const AHEAD := 1.1            # his place before her shoulder (m), all of him in the player's picture: lower and further back he hung half out of it
const WIDE := Vector3(1.75, 0.40, 0.80); const WIDE_FROM := Vector2(0.5, 1.1); const WIDE_IN := 0.7; const WIDE_OUT := 0.7      # while she swims on he keeps out at the edge of her picture (side, up, ahead; m), so that she looks at the sea and not at him; between these speeds of hers (m/s); s half of the way out, and back to her shoulder
const BUSY_SIDE := 0.85; const BUSY_BACK := 0.75; const BUSY_UP := 0.35      # and when she films: behind her
const KEEP := 0.95; const LONG := 0.45; const YIELD := 1.5; const YIELD_ROCK := 1.6      # m from her body's line to his middle he never asks to go under (she is about 0.3 wide, his blades 0.4); half her line while she swims; 1/s how early he gives way
const LEAD := 1.40; const LEAD_UP := 0.10; const LEAD_COST := 0.5      # where a way is too narrow for two it swims before her and lights it
const SHIP_AHEAD := 1.3; const SHIP_SIDE := 1.3; const SHIP_UP := 0.45; const SHIP_CLEAR := 0.42      # m before a ship's ball, beside and over its line; m of water between that ball and his middle
const SHIP_SPEED := 9.5; const SHIP_THRUST := 15.0      # before a ship he opens his jets: it cruises at 5.6 m/s
const CALL_THRUST := 28.0; const CALL_BRAKE := 11.0; const CALL_SHARP := 9.0      # called to a lid he comes straight in and brakes late (Gary 26 Dec 23:27Z: "Docking should feel more responsive and snappier too for gameplay")
const MAX_SPEED := 5.2        # m/s; she sprints slower than this
const THRUST := 7.0; const RAMP := 0.08                            # m/s2; s to follow a change of thrust
const ROUND_HER := 0.95         # m: how wide he goes round her on his way to the other side
const DODGE := 12.0; const HASTE := 1.4      # 1/s more on his thrust as he makes room for her; how much harder he may push then
const LATE_SPEED := 6.6; const LATE := Vector2(2.2, 4.0)      # m/s when he has fallen behind, and from how far off (m): in a stream she goes at 5 m/s, and he lost half a metre each second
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

func place(p: Vector3, y := 0.0) -> void: pos = p; vel = Vector3.ZERO; push = Vector3.ZERO; yaw = y; yaw_to = y; yaw_v = 0.0; lost = false; wall_at = null; free_of = Vector3.INF; trail.clear(); by = Vector3.INF; wide = 0.0

## critically damped spring, exact for any dt -> [x, v]
static func _spring(x: float, v: float, goal: float, half: float, dt: float) -> Array:
	var w := 1.6784 / half; var d := x - goal; var k := v + w * d; var e := exp(-w * dt)
	return [goal + (d + k * dt) * e, (v - w * k * dt) * e]

var wide := 0.0; var room_at := {}      # 0 = by her shoulder, 1 = out at the edge; whether a side has water for that
func seat(her: Dictionary, s: float, w := wide) -> Vector3:
	var f := Vector3(-sin(her.yaw), 0, -cos(her.yaw)); var r := Vector3(-f.z, 0, f.x)
	if her.has("hull"): return her.pos + r * s * SHIP_SIDE + f * (her.hull + SHIP_AHEAD) + Vector3.UP * SHIP_UP
	if her.get("busy", false): return her.pos + r * s * BUSY_SIDE - f * BUSY_BACK + Vector3.UP * BUSY_UP
	if s == 0.0: return her.pos + f * LEAD + Vector3.UP * LEAD_UP
	return her.pos + r * s * lerpf(SIDE, WIDE.x, w) + f * lerpf(AHEAD, WIDE.z, w) + Vector3.UP * lerpf(UP, WIDE.y, w)

## how far out he may keep so that all of him stays in the picture (her.edge = how far its side edge lies from the middle, 1 m before the camera; without it: all the way)
const IN_PICTURE := 0.94; const HALF_WIDE := 0.58
func _whole(her: Dictionary) -> float:
	var e: float = her.get("edge", 0.0); var c = her.get("cam")
	if e <= 0.0 or c == null: return 1.0
	var l: Vector3 = her.look; var r := l.cross(Vector3.UP).normalized() * side; var lo := 0.0; var hi := 1.0; var o: Vector3 = pos - c
	var out := clampf(3.0 * ((o.dot(r) + HALF_WIDE) / (e * maxf(o.dot(l), 0.1)) - IN_PICTURE), 0.0, 1.0)      # her view swings off and he hangs out of it already: nearer
	for i in 5:
		var k := 1.0 if i == 0 else (lo + hi) * 0.5; var q: Vector3 = seat(her, side, k) - c
		if q.dot(r) + HALF_WIDE <= IN_PICTURE * e * maxf(q.dot(l), 0.1):
			if i == 0: return 1.0 - out
			lo = k
		else: hi = k
	return lo * (1.0 - out)

func _widen(dt: float, her: Dictionary) -> void:
	var to := 0.0
	if errand == null and side != 0.0 and not her.get("busy", false) and not her.has("hull"): to = smoothstep(WIDE_FROM.x, WIDE_FROM.y, her.vel.length()) * float(room_at.get(side, 1.0)) * _whole(her)
	wide = lerpf(to, wide, pow(0.5, dt / (WIDE_IN if to > wide else WIDE_OUT)))

## how bad a side is: rock there now and in a moment (asked for in turns, see _ask_rock), and the line from the camera to her (every tick)
func _cost(s: float, her: Dictionary) -> float:
	if s == 0.0 and her.get("busy", false): return 9.0
	return (LEAD_COST if s == 0.0 else 0.0) + float(rock_at.get(s, 0.0)) + _in_view(seat(her, s), her)

## Asking the world for the nearest rock is nearly all he costs, so the three sides take turns: each is asked again after ASK seconds.
func _ask_rock(dt: float, her: Dictionary, env) -> void:
	if env == null: rock_at = {}; room_at = {}; return
	ask_t += dt
	while ask_t > ASK / SIDES.size() - 1e-6 or rock_at.size() < SIDES.size():
		var s: float = SIDES[ask_i]; ask_i = (ask_i + 1) % SIDES.size(); ask_t = maxf(0.0, ask_t - ASK / SIDES.size()); var p := seat(her, s, 0.0); var c := 0.0
		if s != 0.0 and her.vel.length() > WIDE_FROM.x: var q := seat(her, s, 1.0); room_at[s] = 0.0 if _in_rock(q, her, env) + _in_rock(q + her.vel * 1.2, her, env) > 0.0 else 1.0
		if s != 0.0 and her.vel.length() > 0.03: for t in [0.7, 1.4, 2.1]: c = maxf(c, _in_rock(p + her.vel * t, her, env))      # where she will be in a moment: it makes room before the walls come
		rock_at[s] = c + _in_rock(p, her, env)

func _in_rock(p: Vector3, her: Dictionary, env) -> float:
	var n: Dictionary = env.nearest_surface(p, FREE); var b := 0.0 if n.is_empty() else clampf((RADIUS + 0.12 - n.dist) * 3.0, 0.0, 2.0)
	for o: Dictionary in her.get("others", []): b += clampf((o.r + SHIP_CLEAR - p.distance_to(o.pos)) * 3.0, 0.0, 2.0)
	return b

func _in_view(p: Vector3, her: Dictionary) -> float:
	var c = her.get("cam")
	if c == null: return 0.0
	var ab: Vector3 = her.pos - c; var u := clampf((p - c).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0); return clampf((0.55 - p.distance_to(c + ab * u)) * 3.0, 0.0, 2.0)

const SEE := 1.3      # m: how far round himself he asks for rock at most: the ball costs by the coral it touches, 1 ms at 1.3 m in a thick one, so it is never wider than the answer matters
const FREE := RADIUS + 0.12      # m: rock beyond this does not make a place worse
const ASK := 0.1; const SIDES := [1.0, -1.0, 0.0]      # s between two looks for rock on the same side
var rock_at := {}; var ask_t := 0.0; var ask_i := 0
var errand_vel := Vector3.ZERO; var lands := false      # the errand moves with a ship; it is that ship's lid (atlas_perch.gd): over it the ship's ball no longer keeps him off
const OVER_LID := 0.94      # he is over the lid within 20 degrees of straight up
var lift := 0.0; var tip := 0.0      # what his ears do to him as they stroke (atlas_ears.gd): m up, rad of lean
var ship_yaw := NAN      # which way the ship faced a tick ago
func step(dt: float, her: Dictionary, env = null, water_top := INF, now := Vector3.ZERO) -> void:
	bob += dt
	_ask_rock(dt, her, env); _widen(dt, her); var here := _cost(side, her); var best := side; var least := here
	for s in [1.0, -1.0, 0.0]:
		var c := _cost(s, her)
		if c < least - 0.001: least = c; best = s
	swap_t = swap_t + dt if least + 0.35 < here else 0.0
	if swap_t > (SWAP_AFTER if here < 0.8 else 0.10) - 1e-6: side = best; swap_t = 0.0
	if her.get("busy", false) and not her.has("hull") and errand == null:      # her camera comes up while he is before her: out of the picture on the side he is on, never across it
		var f := Vector3(-sin(her.yaw), 0, -cos(her.yaw)); var o: Vector3 = pos - her.pos; var near := 1.0 if o.dot(Vector3(-f.z, 0, f.x)) >= 0.0 else -1.0
		if o.dot(f) > -0.2 and near != side and float(rock_at.get(near, 0.0)) < 0.8: side = near; swap_t = 0.0
	var goal: Vector3 = (seat(her, side) if errand == null else errand) + Vector3(0.018 * Ears.wander(bob * 0.71, 21.0), 0.042 * Ears.wander(bob * 0.95, 22.0) + lift, 0.018 * Ears.wander(bob * 0.63, 23.0))      # (never twice the same: a plain wave was seen as a machine's)
	# going to the other side it passes before her, never through her or the picture
	var rel: Vector3 = pos - her.pos; var to: Vector3 = goal - her.pos
	if errand == null and side != 0.0 and Vector2(rel.x, rel.z).dot(Vector2(to.x, to.z)) < 0.0 and rel.length() < 2.2 and not her.get("busy", false) and not her.has("hull"):
		goal = her.pos + Vector3(-sin(her.yaw), 0, -cos(her.yaw)) * LEAD + Vector3.UP * 0.35
	var ships: Array = her.get("others", []).duplicate()
	if her.has("hull") and not (lands and (pos - her.pos).normalized().y > OVER_LID): ships.append({"pos": her.pos, "vel": her.vel, "r": her.hull})
	if not her.has("hull"): goal = _round(goal, her.pos, ROUND_HER)      # his way never leads through her
	for o: Dictionary in ships: goal = _round(goal, o.pos, o.r + SHIP_CLEAR)
	# rock cannot be nearer to a point than to him less the way between them: often that alone says it is free, without asking again
	var see := clampf(snappedf(FREE + (her.vel.length() + pos.distance_to(goal) * PULL + 0.5) / YIELD_ROCK + 0.05, 0.1), 0.6, SEE)      # as far as he needs to stop
	var wall: Dictionary = _wall(see, env) if env != null else {}; var room: float = see if wall.is_empty() else wall.dist
	if env != null and room - pos.distance_to(goal) < RADIUS + 0.12: goal = _free(goal, env, 3)
	goal.y = minf(goal.y, water_top - RADIUS - 0.1)
	lost = goal.distance_to(pos) > LOST
	if env != null and errand == null and not her.has("hull"): goal = _her_way(dt, goal, her, env)
	else: trail.clear(); by = Vector3.INF
	var hv: Vector3 = her.vel if errand == null else errand_vel; var soft := Vector3.ZERO
	if not wall.is_empty() and wall.dist < RADIUS + 0.12: soft = wall.normal * (RADIUS + 0.12 - wall.dist) * 14.0
	# his seat before a ship swings round with its nose: without that part of the speed he drifts out sideways in every bend
	if her.has("hull"):
		var turn: float = wrapf(her.yaw - ship_yaw, -PI, PI) / dt if is_finite(ship_yaw) and dt > 0.0 else 0.0; ship_yaw = her.yaw
		if errand == null: hv += Vector3.UP.cross(goal - her.pos) * clampf(turn, -1.5, 1.5)
	else: ship_yaw = NAN
	_watch_cam(dt, her); var p0 := pos
	# the flight itself in steps of 1/120 s at most, so it is the same at every tick rate; her place and the goal glide on with her
	var fast: float = SHIP_SPEED if her.has("hull") else MAX_SPEED; var most: float = SHIP_THRUST if her.has("hull") else THRUST
	# over a lid, and when he has fallen behind, he stands against the water at her own speed, or he would hang half a metre behind it
	var hold := hv * (DRAG_LIN + DRAG_QUAD * hv.length()) if lands else Vector3.ZERO
	if not her.has("hull") and not lands: var late := smoothstep(LATE.x, LATE.y, pos.distance_to(her.pos)) if errand == null else 0.0; fast = lerpf(MAX_SPEED, LATE_SPEED, late); hold = hv * (DRAG_LIN + DRAG_QUAD * hv.length()) * late; most = THRUST * (1.0 + 0.6 * late)
	if lands: most = CALL_THRUST
	var n := maxi(1, ceili(dt * 120.0 - 1e-6)); var h := dt / n; goal -= hv * dt
	for i in n:
		goal += hv * h; var want := (hv + (goal - pos) * PULL).limit_length(maxf(fast, vel.length() * 0.98))
		var sharp := 4.0
		if lands: var way := goal - pos; var d := way.length(); want = (hv + way / maxf(d, 1e-4) * minf(sqrt(2.0 * CALL_BRAKE * d), d * 7.0)).limit_length(maxf(fast, vel.length() * 0.98)); sharp = CALL_SHARP
		if not her.has("hull"): var free := want; want = _clear_of_her(want, her, dt - h * i); sharp += DODGE * minf(1.0, want.distance_to(free))      # giving way to her he does not wait
		if _cam_was.is_finite(): var was := want; want = _clear_of_sight(want, her, dt - h * i, water_top); sharp += DODGE * minf(1.0, want.distance_to(was))
		for o: Dictionary in ships: want = _clear_of(want, o.pos - o.vel * (dt - h * i), o.vel, o.r + SHIP_CLEAR)
		if not wall.is_empty():      # and never faster toward rock than he can stop
			var into: float = -want.dot(wall.normal); var may: float = maxf(0.0, wall.dist + (pos - p0).dot(wall.normal) - RADIUS - 0.08) * YIELD_ROCK
			if into > may: want += wall.normal * (into - may)
		var thrust := ((want - vel) * sharp + soft + hold).limit_length(most * (1.0 + (HASTE - 1.0) * (sharp - 4.0) / maxf(DODGE, 0.01))); var w := vel - now; var v0 := vel
		push = push.lerp(thrust, 1.0 - exp(-h / RAMP)); vel = (vel + (push - w * (DRAG_LIN + DRAG_QUAD * w.length())) * h).limit_length(SHIP_SPEED); pos += (v0 + vel) * 0.5 * h
	if env != null and room - pos.distance_to(p0) < RADIUS: _stay_out(env)
	if pos.y > water_top - RADIUS: pos.y = water_top - RADIUS; vel.y = minf(vel.y, 0.0)
	face(dt, her, hv)

## Where he faces. level = 1: he stands on something, no leaning
func face(dt: float, her: Dictionary, hv: Vector3, level := 0.0) -> void:
	# where it faces: what it looks at, else where she goes (Thalassa: yaw spring, thrust lean, bank into the turn)
	var l: Vector3 = (look_at - pos) if look_at != null else (hv if hv.length() > 0.3 else her.look)
	if Vector2(l.x, l.z).length() > 0.05:
		yaw_to += clampf(wrapf(atan2(-l.x, -l.z) - yaw_to, -PI, PI), -TURN_MAX * dt, TURN_MAX * dt)      # a big turn is taken calmly
		var ty := yaw + wrapf(yaw_to - yaw, -PI, PI); var s := _spring(yaw, yaw_v, ty, TURN_HALF, dt); yaw = wrapf(s[0], -PI, PI); yaw_v = s[1]
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw)); var right := Vector3(-fwd.z, 0, fwd.x)
	var s2 := _spring(pitch, pitch_v, clampf(asin(clampf(l.normalized().y, -0.82, 0.82)) - push.dot(fwd) * 0.022 + 0.020 * Ears.wander(bob * 1.05, 24.0), -0.62, 0.52) * (1.0 - level), LEAN_HALF, dt); pitch = s2[0]; pitch_v = s2[1]
	var s3 := _spring(roll, roll_v, clampf(yaw_v * 0.22 - push.dot(right) * 0.028 + 0.032 * Ears.wander(bob * 0.85, 25.0) + tip, -0.34, 0.34) * (1.0 - level), LEAN_HALF, dt); roll = s3[0]; roll_v = s3[1]

## The speed he asks for never closes on her faster than he can still give way: when she turns into him he slides out with her, before they meet.
func _clear_of_her(want: Vector3, her: Dictionary, ago: float) -> Vector3:
	var v: Vector3 = her.get("move", her.vel); var c: Vector3 = her.pos - v * ago; var half := v.normalized() * LONG * smoothstep(0.4, 1.2, v.length())
	var r := pos - (Geometry3D.get_closest_point_to_segment(pos, c - half, c + half) if half.length() > 0.01 else c); var d := r.length(); r = r / d if d > 1e-4 else Vector3.UP
	var closing := -(want - v).dot(r); var may := (d - KEEP) * YIELD
	return want + r * (closing - may) if closing > may else want

## The camera swings round her: he looks ahead to where the line from it to her will pass in the next SOON seconds, and is over or under it by then. Only his wanted speed bends, his place never leaps.
const SIGHT := 0.66      # m from that line to his middle
const SIGHT_LENS := 1.0      # and close to the lens, where he would fill the picture
const SOON := 0.6        # s
const SWINGS := 0.9      # rad/s: slower than this he has time to change sides
var sight_w := 0.0; var _cam_was := Vector3.INF      # rad/s the camera goes round her, 0 = it does not swing
func _watch_cam(dt: float, her: Dictionary) -> void:
	var c = her.get("cam")
	if c == null or her.get("busy", false) or her.has("hull") or dt <= 0.0: sight_w = 0.0; _cam_was = Vector3.INF; return
	var o: Vector3 = c - her.pos; var flat := Vector3(o.x, 0, o.z)
	var w := _cam_was.signed_angle_to(flat, Vector3.UP) / dt if _cam_was.is_finite() and flat.length() > 0.3 and _cam_was.length() > 0.3 else 0.0
	_cam_was = flat; sight_w = w if absf(w) > SWINGS and absf(w) < 20.0 else 0.0
func _clear_of_sight(want: Vector3, her: Dictionary, ago: float, water_top := INF) -> Vector3:
	var o: Vector3 = her.cam - her.pos; var c: Vector3 = her.pos - her.vel * ago; var ask := 0.0
	for i in 7:
		var t := SOON * i / 6.0; var l := o.rotated(Vector3.UP, sight_w * (t - ago)); var q := Geometry3D.get_closest_point_to_segment(pos, c, c + l); var d := pos - q
		var r := lerpf(SIGHT, SIGHT_LENS, clampf(q.distance_to(c) / maxf(l.length(), 0.1), 0.0, 1.0))
		if q.distance_to(c) < 0.25 or d.length() > r: continue
		var flat := Vector2(d.x, d.z).length(); var to := sqrt(maxf(r * r - flat * flat, 0.0)); var up := 1.0 if d.y > -0.12 and q.y + to < water_top - RADIUS - 0.05 else -1.0      # (under the surface there is only the way down)
		var v := (to - d.y * up) / maxf(t, 0.12) * up
		if absf(v) > absf(ask): ask = v
	if ask != 0.0: want.y = her.vel.y + clampf(ask, -3.5, 3.5) if (want.y - her.vel.y) * signf(ask) < absf(ask) else want.y
	return want

## The same for a ship's ball.
func _clear_of(want: Vector3, c: Vector3, v: Vector3, keep: float) -> Vector3:
	var r := pos - c; var d := r.length(); r = r / d if d > 1e-4 else Vector3.UP
	var closing := -(want - v).dot(r); var may := (d - keep) * YIELD; return want + r * (closing - may) if closing > may else want

## Where to steer when a ship lies between him and the goal: past its side, over it if it stands dead ahead.
func _round(goal: Vector3, c: Vector3, keep: float) -> Vector3:
	var g := goal - c; if g.length() < keep: goal = c + (g.normalized() if g.length() > 1e-3 else Vector3.UP) * keep
	var q := Geometry3D.get_closest_point_to_segment(c, pos, goal); var o := q - c
	if o.length() >= keep - 0.02 or q.distance_to(goal) < 0.05 or q.distance_to(pos) < 0.05: return goal
	o += Vector3.UP * 0.25 * keep; return c + o.normalized() * keep * 1.25

## The nearest rock within `see`. The rock that was nearest a moment ago is still there: a ball that just holds it finds the nearest one now, and touches far less coral than the whole of `see`
## (beside the grazers' stone in the calm garden .03 ms instead of .26, in every tick that he stands close to it).
var wall_at = null      # the point of rock that was nearest, null = none known
func _wall(see: float, env) -> Dictionary:
	if wall_at != null:
		var r := ceilf((pos.distance_to(wall_at) + 0.02) * 20.0) / 20.0
		if r < see:
			var n: Dictionary = env.nearest_surface(pos, r)
			if not n.is_empty(): wall_at = n.point; return n
	var w: Dictionary = env.nearest_surface(pos, see); wall_at = null if w.is_empty() else w.get("point"); return w

var free_of := Vector3.INF; var free_to := Vector3.INF      # the last place asked for and what it became: within a centimetre of it the answer is the same
func _free(p: Vector3, env, times: int) -> Vector3:
	if p.distance_to(free_of) < 0.01: return p + free_to - free_of
	free_of = p; free_to = _freed(p, env, times); return free_to

func _freed(p: Vector3, env, times: int) -> Vector3:
	for i in times:
		var n: Dictionary = env.nearest_surface(p, FREE)
		if n.is_empty() or n.dist >= RADIUS + 0.12: break
		p += n.normal * (RADIUS + 0.12 - n.dist)
	return p

func _stay_out(env) -> void:
	for i in 3:
		var n: Dictionary = env.nearest_surface(pos, RADIUS + 0.1)
		if n.is_empty() or n.dist >= RADIUS - 0.0005: return      # (pushed out to just there, it would else ask twice more for a hair's breadth)
		pos += n.normal * (RADIUS - n.dist); vel -= n.normal * minf(vel.dot(n.normal), 0.0)

## Rock between him and his place (a bend, a door, a way up a shaft): straight at it he would press against the wall until she is out of reach. Then he takes the way she came, which is wide enough for him:
## the newest spot of it that he sees. (2 Jan 2027: in the Canyons' chimney he stayed behind a wall until she was 18 m off.)
const STEP := 0.5; const STEPS := 48      # m between two spots of her way, and how many he remembers
const ASK_WAY := 0.12; const LOOKS := 8      # s between two looks whether the straight way is open; spots asked about in one of them
var trail: Array[Vector3] = []; var by := Vector3.INF; var way_t := 0.0      # by = the spot he goes to now, INF = straight
func _her_way(dt: float, goal: Vector3, her: Dictionary, env) -> Vector3:
	if trail.is_empty() or trail[-1].distance_to(her.pos) > STEP:
		trail.append(her.pos)
		if trail.size() > STEPS: trail.pop_front()
	way_t += dt; var far := pos.distance_to(goal)
	if far < 0.8: by = Vector3.INF; return goal
	if way_t > ASK_WAY - 1e-6:
		way_t = 0.0; var was := by; by = Vector3.INF
		if not env.ray(pos, goal).is_empty():
			var at := trail.size() - 1; var n := 0; var seen := Vector3.INF
			while n < LOOKS and at >= 0:
				if env.ray(pos, trail[at]).is_empty():
					if not seen.is_finite(): seen = trail[at]
					if _fits(pos, trail[at], env): by = trail[at]; break
				n += 1; at -= 1 if n < 4 else 3
			if not by.is_finite(): by = seen if seen.is_finite() else was
	if not by.is_finite(): return goal
	var to := by - pos; return by if to.length() < 0.3 else pos + to.normalized() * maxf(to.length(), minf(far, 2.2))

## Seen is not enough: under the edge of a roof he sees the spot over it and can't come out. There is room for most of him all along?
const FITS := 0.26
func _fits(a: Vector3, b: Vector3, env) -> bool:
	var n := clampi(ceili(a.distance_to(b) / 0.45), 1, 4)
	for i in range(1, n + 1): if not env.nearest_surface(a.lerp(b, float(i) / n), FITS).is_empty(): return false
	return true

func basis() -> Basis: return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)

## M03 No-cut camera, core 0.2.0: GDScript port of Gary's Thalassa v20.19 core/cinematic-camera.js
## (NoCutCinematicCamera.updateForActor + Living Observer + binary-refined spring arm) and the critically damped
## springs from procedural-locomotion.js. One continuous camera: third person over the shoulder <-> first person by
## blending toward the eye (thirdPerson flag, morphRate 9/s), anchor-relative springs (no lag at speed), rigid lock
## once in first person. Logic and tuning line for line; checked against the JS by tests/test_golden_camera.gd.
## env (all optional): floor_height(x, z) -> float, colliders: Array of {x, y, z, r}, nearest_surface(p, r) -> {dist}
## (and normal, point: the lens slides along a surface it touches, _lens_clear; not thalassa_exact).
## Not ported here: the multi-vessel orchestrator update() (helm, Pelagos exterior, rides): arrives with M09.
extends RefCounted

const LN2 := 0.6931471805599453

class Spring1:
	var x := 0.0
	var v := 0.0
	func _init(i: float = 0.0) -> void: x = i
	func reset(val: float = 0.0, vel: float = 0.0) -> void: x = val; v = vel
	func impulse(dv: float) -> void: v += dv
	func step(goal: float, halflife: float, dt: float, v_goal: float = 0.0) -> float:
		var h := maxf(1e-4, halflife)
		var y := (4.0 * 0.6931471805599453) / h
		var j0 := x - goal
		var j1 := v + j0 * y
		var e := exp(-y * dt)
		x = e * (j0 + j1 * dt) + goal
		v = e * (v - j1 * y * dt) + v_goal * (1.0 - e)
		return x

class Spring3:
	var sx := Spring1.new(); var sy := Spring1.new(); var sz := Spring1.new()
	func _init(i: Vector3 = Vector3.ZERO) -> void: reset(i)
	var x: Vector3:
		get: return Vector3(sx.x, sy.x, sz.x)
		set(p): sx.x = p.x; sy.x = p.y; sz.x = p.z
	var v: Vector3:
		get: return Vector3(sx.v, sy.v, sz.v)
		set(p): sx.v = p.x; sy.v = p.y; sz.v = p.z
	func reset(p: Vector3 = Vector3.ZERO, vel: Vector3 = Vector3.ZERO) -> void:
		sx.reset(p.x, vel.x); sy.reset(p.y, vel.y); sz.reset(p.z, vel.z)
	func step(goal: Vector3, halflife: float, dt: float) -> Vector3:
		return Vector3(sx.step(goal.x, halflife, dt), sy.step(goal.y, halflife, dt), sz.step(goal.z, halflife, dt))

var thalassa_exact := false    # true: the JS as it was (golden trace); false: the stress-test fixes (each marked FIX)
var config := {
	"offset_halflife": 0.068, "look_offset_halflife": 0.042, "up_halflife": 0.11, "fov_halflife": 0.14,
	"roll_halflife": 0.11, "transition_offset_halflife": 0.072, "morph_rate": 9.0,
	"response_scale": 1.0, "observer_subtlety": 1.0, "ots_dist_scale": 1.0,
}

var initialized := false
var offset_spring := Spring3.new()
var look_offset_spring := Spring3.new(Vector3(0, 0, -5.2))
var up_spring := Spring3.new(Vector3.UP)
var fov_spring := Spring1.new(74.0)
var roll_spring := Spring1.new()
var arm_spring := Spring1.new(1.0)
var carve_lead_spring := Spring1.new()
var _last_anchor_pos = null
var _last_anchor_key = null
var _was_rigid_1p := false
# Living Observer
var observer_breath_phase := 0.27
var observer_still_time := 0.0
var stillness_spring := Spring1.new()
var lead_room_spring := Spring1.new()
var shared_focus_spring := Spring1.new()
var shared_focus_dir_spr := Spring3.new()
var head_gaze_yaw_spr := Spring1.new()
var head_gaze_pitch_spr := Spring1.new()
var head_pos_y_spr := Spring1.new()
var head_pos_lat_spr := Spring1.new()
var landing_settle_spring := Spring1.new()
var _prev_landing_impact := 0.0
var _prev_base_yaw = null
var _prev_base_pitch = null
var _smooth_yaw_rate := 0.0
var _smooth_pitch_rate := 0.0

var pos := Vector3(0, -6.5, 16.5)
var look := Vector3(0, -6.5, 11.0)
var up := Vector3.UP
var fov := 74.0
var roll := 0.0
var third_person_blend := 1.0
var arm_pull := 1.0
var enclosure_factor := 0.0
var head_dist := 1.4
var show_head := true
var hide_self_body := false
var active_shot := "swim_ots"
var last_mode := "swim"
var cut_count := 0
var _surf_ceil := INF       # eased surface ceiling while keep_under_surface holds (not thalassa_exact)

static func exp_k(rate: float, dt: float) -> float:
	return 1.0 - exp(-maxf(0.0, rate * dt))

static func forward(y: float, p: float) -> Vector3:
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))

static func right_of(y: float) -> Vector3:
	return Vector3(cos(y), 0.0, -sin(y))

static func _norm(v: Vector3) -> Vector3:
	var l := v.length()
	return v / (l if l > 0.0 else 1.0)

var _duck := Spring1.new()       # 0..1: how far a low roof has brought the lens down (profile roof_duck)

const STEEP_MAX := 1.40              # rad

## TIGHT PLACES (27 Dec 2026, girl; Gary: "Camera is supposed to zoom in in tight spaces especially tight hallways for cinematic effect"). Thalassa's camera
## (cinematic-camera.js, "context-aware intimate ease-in for hallways, doors & tight caves") comes closer behind her where it is narrow, by a spring, and
## narrows its view 4 deg; that part had not been ported, and what looked like it was only the arm being cut by a wall: 2 m in a tenth of a second between
## sea fans (10 to 19 m/s, tests/test_camera_reef.gd). Thalassa knew its narrow places by name; here she FEELS them: lines to all sides and up from where
## she is and where she will be in a moment. The short arm then fits where the long one was cut, and for what still comes it is drawn in early and slowly.
const FEEL := 1.7                    # m from her within which a thing makes the place narrow
const FEEL_AT := [0.0, 0.45, 0.9]    # s ahead
const CLOSE_HL := 0.60               # s in (Thalassa 0.24, its places were entered at a walk); out:
const OPEN_HL := 0.75
const LINGER := 2.0                  # s a narrow place is remembered for: between two rocks a second apart the lens stays close and does not pump
const CLOSE_FOV := 4.2               # deg
const SOON := [0.0, 0.3, 0.65, 1.0]  # s ahead the arm is asked about
const DRAW_IN := 1.8                 # m/s the lens comes nearer at, zoom and arm together, while she is in sight
const PASSING := 0.20                # s a thing may stand between her and the lens while that draws in; then the arm is cut
const BESIDE := 0.10                 # m the arm keeps free at her end: what she brushes past hides nothing (0.34 all along, a fan at her elbow cut the arm to a seventh)
const HEAD_ROOM := 0.85              # m: shorter, her hair fills the picture; the lens then rises over her back and looks down along her
const RISEN := 1.2                   # rad over level
## ROOM (28 Dec 2026): in open water the lens stands farther back (profile open, open_up: m), so that her whole body is in the picture. It hung 0.9 m over her feet: knees and feet were
## always under the lower edge, and nobody ever saw the kick that drives her. Wherever that long arm would touch something or the place is narrow, now or within ROOM_AT on her way, it is
## drawn in, long before the lens comes close (TIGHT PLACES): there everything is as it was.
const ROOM_AT := [0.0, 0.6, 1.2, 1.8, 2.4]      # s ahead
const ROOM_IN_HL := 0.55
const ROOM_OUT_HL := 1.1
const ROOM_OVER := 0.76              # what is left of over_pack at the long arm (36 deg over the line of her body becomes 29): held to 36 it rode on every stroke, 14 m/s2
var room := Spring1.new()            # 0 the short arm .. 1 the long one
var _room_now := false
var _snug := 0.0                     # 1: no room now or soon; remembered for LINGER
var close_in := Spring1.new()        # 0 open water .. 1 a narrow place: the lens has come close
var narrow := 0.0                    # what the lines feel, now and soon
var _tight := 0.0                    # that, remembered for a while
var _rise := Spring1.new()
var _seen_n := 0
var _len := INF                      # m the arm was long a tick ago
var _early := INF                    # m of arm that what is foreseen leaves
var _held := 0.0
var _face := 0.0                     # 1 as a thing's face holds the lens, gone 0.4 s later: it leaves the edge softly (it sprang 0.25 m after its arm in a twentieth of a second)
var _shut := false                   # something is in the arm's way now or in a moment
var safe := 1.0                      # share of the arm that is free now

## share of the arm from her that nothing crosses: three lines, to the lens and to 0.32 m on either side of it, a little lower (it looks down over things). Ground she looks up from is no obstacle (the lens is lifted over it).
static func _arm_free(from: Vector3, arm: Vector3, ray: Callable) -> float:
	var side := Vector3(-arm.z, 0, arm.x).normalized() * 0.32; var out := 1.0; var l := arm.length()
	for k in [0.0, 1.0, -1.0]:
		var o: Vector3 = side * k - Vector3(0, 0.18 * absf(k), 0)
		var hit: Dictionary = ray.call(from + o * 0.3, from + arm + o)
		if not hit.is_empty() and hit.normal.y < 0.75: out = minf(out, from.distance_to(hit.position) / l)
	return out

## the arm turned up toward RISEN over level, as long as it was
static func _risen(arm: Vector3, u: Vector3, k: float) -> Vector3:
	var h := arm.dot(u); var flat := arm - u * h; var l := arm.length()
	if flat.length() < 1e-3: return arm
	var e := atan2(h, flat.length()); e = lerpf(e, maxf(e, RISEN), k)
	return flat.normalized() * (l * cos(e)) + u * (l * sin(e))

## 0 open .. 1 walls all round her at arm's length. A wall on one side is a reef she passes, not a narrow place: each line counts with the one across from it.
static func _narrow_at(p: Vector3, right: Vector3, fwd: Vector3, ray: Callable) -> float:
	var near := func(d: Vector3) -> float:
		var hit: Dictionary = ray.call(p, p + d * FEEL)
		return 0.0 if hit.is_empty() else 1.0 - p.distance_to(hit.position) / FEEL
	var out := 0.0
	for a: Vector3 in [right, (right + fwd).normalized(), (right - fwd).normalized()]:
		var l: float = near.call(a); var r: float = near.call(-a)
		out = maxf(out, minf(l, r) * 1.4 + absf(l - r) * 0.25)
	return clampf(maxf(out, near.call(Vector3.UP) * 1.3), 0.0, 1.0)

func _look_for_room(pivot: Vector3, f: Dictionary, ray: Callable, long: Vector3) -> bool:
	var last_p := pivot; var fl := Vector3(f.fwd.x, 0.0, f.fwd.z).normalized()
	for i in ROOM_AT.size():
		var s: float = ROOM_AT[i]; var p: Vector3 = pivot + f.vel * s
		if i > 0 and not ray.call(last_p, p + f.vel * 0.12).is_empty(): return i > 1      # (a wall ahead: she turns or stops before it)
		if _narrow_at(p, f.right, fl, ray) > 0.18 or _arm_free(p, long.rotated(Vector3.UP, clampf(_smooth_yaw_rate, -2.5, 2.5) * 0.45 * (1.0 - exp(-s / 0.45))), ray) < 0.97: return false
		last_p = p
	return true

func _foresee(pivot: Vector3, raw: Vector3, f: Dictionary, ray: Callable) -> void:
	_seen_n = (_seen_n + 1) % 3
	if _seen_n != 0: return
	var arm := raw - pivot; var last_p := pivot; narrow = 0.0; _early = INF; _shut = false
	var fl := Vector3(f.fwd.x, 0.0, f.fwd.z).normalized()
	for s: float in FEEL_AT:
		var p: Vector3 = pivot + f.vel * s
		if s > 0.0 and not ray.call(last_p, p).is_empty(): break
		narrow = maxf(narrow, _narrow_at(p, f.right, fl, ray)); last_p = p
	last_p = pivot
	for i in SOON.size():
		var s: float = SOON[i]; var p: Vector3 = pivot + f.vel * s
		if i > 0 and not ray.call(last_p, p + f.vel * 0.12).is_empty(): break       # she will not get there
		var free := _arm_free(p, arm.rotated(Vector3.UP, clampf(_smooth_yaw_rate, -2.5, 2.5) * 0.45 * (1.0 - exp(-s / 0.45))), ray); last_p = p
		if free < 0.97: _shut = _shut or i < 2; _early = minf(_early, maxf((free - 0.12) * arm.length(), HEAD_ROOM) + DRAW_IN * s)

static func soft_min_bound(val: float, min_val: float, knee: float = 0.16) -> float:
	var d := val - min_val
	if d >= knee: return val
	if d <= -knee: return min_val
	var u := (d + knee) / (2.0 * knee)
	return min_val + knee * u * u

static func soft_max_bound(val: float, max_val: float, knee: float = 0.16) -> float:
	return -soft_min_bound(-val, -max_val, knee)

const DEFAULT_PROFILE := {"dist": 1.38, "dist_speed_add": 0.24, "dist_boost_add": 0.14, "shoulder_x": 0.24,
	"shoulder_y": 0.11, "look_ahead": 6.2, "ots_fov": 74.0, "ots_fov_speed_add": 3.5, "fp_fov_cap": 84.0,
	"ots_roll_scale": 0.32, "ots_level_up": 0.85, "carve_lead_scale": 0.14, "head_hide_dist": 0.25,
	"steep_shoulder": 0.42, "climb_follow": 0.94, "roof_duck": 0.0, "roof_near": 0.0, "over_pack": 0.0, "close": 1.0, "open": 0.0, "open_up": 0.0}     # close: what is left of the arm in a narrow place (TIGHT PLACES), 1 = no such zoom; of shoulder_y, what is left looking steeply up or down; 1 = under a low roof the lens comes down before it comes nearer; climb_follow = how much of an upward look the lens goes down behind her for (a ship: half, or its seats hide her while it climbs)

const DUCK_CLEAR := 0.20       # m a lens brought down under a roof keeps from it (0.34 elsewhere): room to stay over her pack where she herself just fits

## The lens at p, lifted square to the actor's body line (frame line_at, line_dir) until it stands `least` times as high
## over that line as it lies behind line_at (0.72 = 36 deg); eased in over 15 cm. Under a roof (low) there is no room to
## lift it: it goes forward along the line instead. No line in the frame or least = 0: p.
static func _over_line(p: Vector3, f: Dictionary, least: float, low := false) -> Vector3:
	if least <= 0.0 or not f.has("line_dir"): return p
	var d: Vector3 = f.line_dir; var r: Vector3 = p - f.line_at
	var u: Vector3 = f.up - d * f.up.dot(d)
	if u.length() < 0.2: return p
	u = u.normalized(); var n := maxf(-r.dot(d), 0.0) * least - r.dot(u)
	if low:
		n = maxf(-r.dot(d), 0.0) - maxf(r.dot(u), 0.0) / least
		return p + d * (0.5 * (n + sqrt(n * n + 0.0009)))
	return p + u * (0.5 * (n + sqrt(n * n + 0.0225 * minf(least, 1.0))))

## contracts.js createActorFrame: fills fwd / right / up and defaults.
static func actor_frame(spec: Dictionary) -> Dictionary:
	var f := spec.duplicate()
	var y: float = spec.get("yaw", 0.0); var p: float = spec.get("pitch", 0.0); var r: float = spec.get("roll", 0.0)
	f.pos = spec.get("pos", Vector3.ZERO); f.vel = spec.get("vel", Vector3.ZERO)
	f.yaw = y; f.pitch = p; f.roll = r
	var fwd: Vector3 = _norm(spec.fwd) if spec.has("fwd") else forward(y, p)
	var raw_r: Vector3 = _norm(spec.right) if spec.has("right") else right_of(y)
	var base_up := _norm(raw_r.cross(fwd))
	var u: Vector3 = _norm(spec.up) if spec.has("up") else _norm(base_up * cos(r) + raw_r * sin(r))
	f.fwd = fwd; f.up = u; f.right = _norm(fwd.cross(u))
	f.speed = spec.get("speed", f.vel.length())
	f.fp_pos = spec.get("fp_pos", f.pos); f.head_pos = spec.get("head_pos", f.fp_pos)
	var ms: float = spec.get("max_speed", 6.2)
	f.max_speed = ms if ms > 0.1 else 6.2
	f.fov = spec.get("fov", 74.0); f.radius = spec.get("radius", 1.0); f.is_boosting = spec.get("is_boosting", false)
	f.keep_under_surface = spec.get("keep_under_surface", false); f.surface_ceiling_y = spec.get("surface_ceiling_y", -0.30)
	f.floor_margin = spec.get("floor_margin", 0.44)
	var prof := DEFAULT_PROFILE.duplicate()
	prof.merge(spec.get("camera_profile", {}), true)
	f.camera_profile = prof
	f.kind = spec.get("kind", "generic"); f.id = spec.get("id", "actor")
	return f

func _step_living_observer(dt: float, o: Dictionary) -> Dictionary:
	var sdt := clampf(dt, 0.0001, 0.05)
	observer_breath_phase = fmod(observer_breath_phase + 0.21 * sdt, 1.0)
	var bp := observer_breath_phase
	var raw_breath := (0.5 - 0.5 * cos(PI * (bp / 0.40))) if bp < 0.40 else (0.5 + 0.5 * cos(PI * pow((bp - 0.40) / 0.60, 0.88)))
	var bc := (raw_breath - 0.5) * 2.0
	var b_amp := 1.0
	var speed: float = o.get("speed", 0.0)
	var abs_yaw_r := absf(o.get("yaw_rate", 0.0))
	var abs_pitch_r := absf(o.get("pitch_rate", 0.0))
	var lat_vel: float = o.get("lat_vel", 0.0)
	var a3p := clampf(third_person_blend, 0.0, 1.0)
	if speed < 0.12 and abs_yaw_r < 0.14 and abs_pitch_r < 0.14 and a3p > 0.5:
		observer_still_time = minf(12.0, observer_still_time + sdt)
	else:
		observer_still_time = maxf(0.0, observer_still_time - sdt * 5.0)
	var still_goal := clampf((observer_still_time - 2.2) / 3.4, 0.0, 1.0)
	var stillness := stillness_spring.step(still_goal, 0.22 if still_goal < stillness_spring.x else 0.72, sdt)
	var lead_room := lead_room_spring.step(clampf(lat_vel * 0.028, -0.065, 0.065) * a3p, 0.34, sdt)
	var land_imp: float = o.get("landing_impact", 0.0)
	if land_imp > _prev_landing_impact + 0.18:
		landing_settle_spring.impulse(-0.075 * clampf(land_imp, 0.3, 1.0))
	_prev_landing_impact = land_imp
	var brake_dip: float = -o.get("braking_impulse", 0.0) * 0.004
	var landing_settle := clampf(landing_settle_spring.step(brake_dip, 0.14, sdt), -0.012, 0.006)
	# head-motion sync (needs M04 head solver; zero until then, exactly as the JS without headMotion)
	var head_sync_yaw := head_gaze_yaw_spr.step(0.0, 0.24 if 0.0 < absf(head_gaze_yaw_spr.x) else 0.38, sdt)
	var head_sync_pitch := head_gaze_pitch_spr.step(0.0, 0.24 if 0.0 < absf(head_gaze_pitch_spr.x) else 0.38, sdt)
	var head_sync_y := head_pos_y_spr.step(0.0, 0.22, sdt)
	var head_sync_lat := head_pos_lat_spr.step(0.0, 0.28, sdt)
	var shared_mag := clampf(Vector2(head_sync_yaw, head_sync_pitch).length() / 0.050, 0.0, 1.0)
	var shared := shared_focus_spring.step(shared_mag, 0.28, sdt)
	var base_right: Vector3 = o.get("base_right", Vector3.ZERO); var base_up: Vector3 = o.get("base_up", Vector3.ZERO)
	var raw_nudge := base_right * head_sync_yaw + base_up * head_sync_pitch
	var focus_nudge := shared_focus_dir_spr.step(raw_nudge, 0.18, sdt)
	var s: float = clampf(config.observer_subtlety, 0.0, 1.5)
	var breath_y := (bc * 0.0074 * b_amp * 1.0 * a3p + head_sync_y) * s
	var head_look_x := clampf(head_sync_yaw * 0.58, -0.030, 0.030)
	var breath_x := (sin(bp * PI * 2.0) * 0.0024 * b_amp * a3p + head_sync_lat + head_look_x) * s
	var breath_roll := bc * 0.0018 * b_amp * a3p * s
	return {"breath_x": breath_x, "breath_y": breath_y, "breath_roll": breath_roll, "stillness": stillness * s,
		"lead_room": lead_room * s, "shared": shared * s, "focus_nudge": focus_nudge * s, "landing_settle": landing_settle * s}

## Binary-refined spring-arm probe: 10 coarse steps + 5 bisections; blocked = floor margin, surface ceiling,
## collider spheres, or the nearest surface within 0.34 m (the Godot adapter answers that one with Jolt).
func _probe_arm(anchor: Vector3, desired: Vector3, env: Dictionary, keep_under: bool, ceiling_y: float, clear := 0.34, near := -1.0) -> Dictionary:      # near >= 0: what the arm keeps free at her end, growing to clear at the lens
	var d := desired - anchor
	if d.length() < 0.05: return {"safe_t": 1.0, "enclosure": 0.0}
	var has_floor := env.has("floor_height")
	var cols: Array = env.get("colliders", [])
	var has_surf := env.has("nearest_surface")
	if not has_floor and cols.is_empty() and not has_surf and not keep_under: return {"safe_t": 1.0, "enclosure": 0.0}
	# FIX (test level stress TL1, Gary's playtest 28 Nov): swimming low over the sand (her eye under 0.46 m up) the pivot itself
	# was "blocked", so the arm collapsed to its 14 % minimum in a few ticks: the lens 0.22 m from her eye, her body hidden,
	# the sand filling the screen. The floor margin is never more than the pivot's own clearance: the arm is cut only by sand
	# between, and the soft floor bound after the probe lifts the lens over her instead.
	var margin := 0.46
	if has_floor:
		var fa: float = env.floor_height.call(anchor.x, anchor.z)
		if is_finite(fa) and not thalassa_exact: margin = clampf(anchor.y - fa - 0.04, 0.08, 0.46)
	var blocked := func(t: float) -> bool:
		var p := anchor + d * t
		if has_floor:
			var fy: float = env.floor_height.call(p.x, p.z)
			if is_finite(fy) and p.y < fy + margin: return true
		if keep_under and p.y > ceiling_y: return true
		for c in cols:
			if p.distance_to(Vector3(c.x, c.y, c.z)) < c.r + 0.50: return true
		if has_surf:
			var c: float = clear if near < 0.0 else snappedf(lerpf(near, clear, t), 0.02)
			var hit: Dictionary = env.nearest_surface.call(p, c)
			if not hit.is_empty() and hit.dist < c: return true
		return false
	var safe_t := 1.0
	var close_hits := 0.0
	for s in range(1, 11):
		var t := s / 10.0
		var p := anchor + d * t
		for c in cols:
			if p.distance_to(Vector3(c.x, c.y, c.z)) < c.r + 2.1: close_hits += 0.22
		if blocked.call(t):
			var lo := (s - 1) / 10.0
			var hi := t
			for i in 5:
				var mid := (lo + hi) * 0.5
				if blocked.call(mid): hi = mid
				else: lo = mid
			safe_t = maxf(0.14, lo - 0.015)
			close_hits += 1.2
			break
	return {"safe_t": safe_t, "enclosure": clampf(close_hits / 3.2, 0.0, 1.0)}

## FIX (swim r11; camera monkey seed 2000 at 49.97 s, on the path swim round 11's motor gave the monkey: she breached
## at the back of the shore's beach, under the 0.5 m of air between the water and its overhang, and the lens went 8 cm
## into the overhang's underside for three ticks) ROOT: the probe cuts the arm's goal, but the lens reaches its goal on
## the offset spring (offset_halflife), and no wall cut the spring's path. Cut short by the overhang (safe_t 1.0 -> 0.2
## in three ticks), the goal was drawn in at 16 m/s; the lens trailed it by 0.6 m, under the overhang, and rose with her
## into it. The lens is a sphere the world stops too: off any surface by LENS_CLEAR, it slides along it (pushed out on
## the surface's normal, the spring's motion into the surface dropped), so it never enters what its goal went round.
## Clear of every surface by LENS_CLEAR, nothing changes. Returns whether it moved the lens.
const LENS_CLEAR := 0.12     # m: the lens's own room (the 0.1 m sphere the near plane needs, and 2 cm)

func _lens_clear(anchor: Vector3, env: Dictionary) -> bool:
	var moved := false
	for i in 3:     # a corner: one push per face it touches
		var hit: Dictionary = env.nearest_surface.call(pos, LENS_CLEAR)
		if hit.is_empty() or not hit.has("normal") or not hit.has("point"): break
		var n: Vector3 = hit.normal
		if n.length_squared() < 0.25: break
		n = n.normalized()
		var sd: float = (pos - (hit.point as Vector3)).dot(n)     # signed: under 0 with the lens's centre inside
		if sd >= LENS_CLEAR - 1e-4: break
		pos += n * (LENS_CLEAR - sd)
		var vn: float = offset_spring.v.dot(n)
		if vn < 0.0: offset_spring.v -= n * vn
		moved = true
	if moved: offset_spring.x = pos - anchor
	return moved

func _step_arm_pull(desired: float, sdt: float, retract_hl: float = 0.026, recover_hl: float = 0.088) -> float:
	var hl := retract_hl if desired < arm_pull else recover_hl
	arm_pull = clampf(arm_spring.step(desired, hl, sdt), 0.12, 1.0)
	return arm_pull

func _integrate(sdt: float, anchor: Vector3, t_pos: Vector3, t_look: Vector3, t_up: Vector3, t_fov: float, t_roll: float,
		rigid_1p: bool, transitioning: bool, key: String) -> Dictionary:
	var c := config
	var t_off := t_pos - anchor
	var t_look_off := t_look - anchor
	if not initialized or pos.distance_to(t_pos) > 36.0:
		offset_spring.reset(t_off); look_offset_spring.reset(t_look_off); up_spring.reset(t_up)
		fov_spring.reset(t_fov); roll_spring.reset(t_roll)
		pos = t_pos; look = t_look; up = _norm(t_up); fov = t_fov; roll = t_roll
		_last_anchor_pos = anchor; _last_anchor_key = key; initialized = true
	elif _last_anchor_key != key or (_last_anchor_pos != null and anchor.distance_to(_last_anchor_pos) > 3.0):
		offset_spring.x = pos - anchor; offset_spring.v = offset_spring.v * 0.25
		look_offset_spring.x = look - anchor; look_offset_spring.v = look_offset_spring.v * 0.25
		_last_anchor_pos = anchor; _last_anchor_key = key
	else:
		_last_anchor_pos = anchor
	var off_err := offset_spring.x.distance_to(t_off)
	var look_err := look_offset_spring.x.distance_to(t_look_off)
	var can_lock := rigid_1p and not transitioning and off_err < 0.045 and (_was_rigid_1p or look_err < 0.28)
	_was_rigid_1p = can_lock
	if can_lock:
		offset_spring.reset(t_off); look_offset_spring.reset(t_look_off)
		var nu := _norm(t_up)
		up_spring.reset(nu); roll_spring.reset(t_roll)
		pos = t_pos; look = t_look; up = nu
		fov = fov_spring.step(t_fov, c.fov_halflife, sdt)
		roll = t_roll
	else:
		var resp_inv: float = 1.0 / clampf(c.response_scale, 0.5, 2.0)
		var off_hl: float = (c.transition_offset_halflife if transitioning else c.offset_halflife) * resp_inv * (1.0 + 2.5 * _face)
		var look_hl: float = (0.030 if transitioning else c.look_offset_halflife) * resp_inv
		pos = anchor + offset_spring.step(t_off, off_hl, sdt)
		look = anchor + look_offset_spring.step(t_look_off, look_hl, sdt)
		up = _norm(up_spring.step(t_up, c.up_halflife, sdt))
		fov = fov_spring.step(t_fov, c.fov_halflife, sdt)
		roll = roll_spring.step(t_roll, c.roll_halflife, sdt)
	var view := _norm(look - pos)
	return {"yaw": atan2(-view.x, -view.z), "pitch": clampf(asin(clampf(view.y, -0.99, 0.99)), -1.48, 1.48)}

## updateForActor. opts: third_person (bool), snap_first_person_on_mode_switch, yaw_rate, landing_impact,
## braking_impulse. Returns {pos, look_target, up, fov, roll, yaw, pitch, show_head, hide_self_body, third_person_blend,
## arm_pull, active_shot}.
func update_for_actor(dt: float, raw_frame: Dictionary, opts: Dictionary = {}, env: Dictionary = {}) -> Dictionary:
	var sdt := clampf(dt, 0.0001, 0.05)
	var f := actor_frame(raw_frame)
	var c := config
	var prof: Dictionary = f.camera_profile
	var want_tp := 1.0 if opts.get("third_person", false) else 0.0
	var mode_key := "%s:%s" % [f.kind, f.id]
	var mode_changed := last_mode != mode_key
	if opts.get("snap_first_person_on_mode_switch", false) and want_tp == 0.0 and mode_changed:
		third_person_blend = 0.0
	else:
		third_person_blend = lerpf(third_person_blend, want_tp, exp_k(c.morph_rate, sdt))
		if absf(third_person_blend - want_tp) < 0.002: third_person_blend = want_tp
	var fp_pos: Vector3 = f.fp_pos
	var fp_look: Vector3 = fp_pos + f.fwd * 5.2
	var anchor: Vector3 = f.pos
	var spd_n := clampf(f.speed / maxf(0.1, f.max_speed), 0.0, 1.0)
	var raw_yaw_rate: float = clampf(wrapf(f.yaw - _prev_base_yaw, -PI, PI) / sdt, -8.0, 8.0) if (_prev_base_yaw != null and not mode_changed) else opts.get("yaw_rate", 0.0)
	var raw_pitch_rate: float = clampf((f.pitch - _prev_base_pitch) / sdt, -8.0, 8.0) if (_prev_base_pitch != null and not mode_changed) else 0.0
	_prev_base_yaw = f.yaw; _prev_base_pitch = f.pitch
	_smooth_yaw_rate = lerpf(_smooth_yaw_rate, raw_yaw_rate, exp_k(18.0, sdt))
	_smooth_pitch_rate = lerpf(_smooth_pitch_rate, raw_pitch_rate, exp_k(18.0, sdt))
	var lat_vel: float = f.vel.dot(f.right)
	var obs := _step_living_observer(sdt, {"speed": f.speed, "yaw_rate": opts.get("yaw_rate", _smooth_yaw_rate),
		"pitch_rate": _smooth_pitch_rate, "lat_vel": lat_vel, "base_right": f.right, "base_up": f.up,
		"landing_impact": opts.get("landing_impact", 0.0), "braking_impulse": opts.get("braking_impulse", 0.0)})
	var breath_x: float = obs.breath_x
	var breath_y: float = obs.breath_y + obs.landing_settle
	var strafe_shift: float = clampf(lat_vel * 0.020, -0.08, 0.08) + obs.lead_room * 0.15
	var carve_lead := carve_lead_spring.step(clampf(lat_vel * prof.carve_lead_scale, -0.38, 0.38), 0.11, sdt)
	var fwd_cam := forward(f.yaw, clampf(f.pitch * (0.94 if f.pitch < 0.0 else float(prof.climb_follow)), -1.25, 1.18))
	var steep := clampf((absf(f.pitch) - 0.45) / 0.75, 0.0, 1.0)
	var shoulder_y: float = prof.shoulder_y * lerpf(1.0, prof.steep_shoulder, steep)
	var dist_mul: float = clampf(c.ots_dist_scale, 0.75, 1.45)
	var dyn_dist: float = (prof.dist + prof.open * room.x + spd_n * prof.dist_speed_add + (prof.dist_boost_add if f.is_boosting else 0.0)) * dist_mul - obs.stillness * 0.036
	var pivot: Vector3 = f.pos - Vector3(0, 0.02, 0)
	shoulder_y += prof.open_up * room.x
	var raw_ots: Vector3 = pivot - fwd_cam * dyn_dist + f.right * (prof.shoulder_x + strafe_shift + breath_x) + f.up * (shoulder_y + breath_y)
	# ROOT (camera monkey seed 2001: diving steeply, her eye crossed 0.35 m under the surface with the lens 1.4 m above the
	# ceiling): the ceiling came on in one tick, the arm retracted at wall speed and the lens fell 0.55 m a tick through
	# the surface. The surface is no wall that hides her, so the ceiling starts where the lens is and eases down to the
	# surface over ~0.1 s (a wall still retracts the arm at once).
	var ceil_y: float = f.surface_ceiling_y
	if f.keep_under_surface and not thalassa_exact:
		if not is_finite(_surf_ceil): _surf_ceil = maxf(ceil_y, pos.y + 0.05)
		_surf_ceil = lerpf(_surf_ceil, ceil_y, exp_k(7.0, sdt))
		ceil_y = maxf(ceil_y, _surf_ceil)
	else:
		_surf_ceil = INF
	_face = maxf(0.0, _face - sdt / 0.4)
	var over_pack: float = prof.over_pack * lerpf(1.0, ROOM_OVER, clampf(room.x, 0.0, 1.0))
	var roof_near: float = prof.roof_near; var near_k := 1.0
	var sees: bool = prof.close < 1.0 and env.has("ray") and not thalassa_exact
	if sees:
		_foresee(pivot, raw_ots, f, env.ray)
		if prof.open > 0.0:
			if _seen_n == 1: _room_now = _look_for_room(pivot, f, env.ray, raw_ots - pivot + (f.up * prof.open_up - fwd_cam * prof.open) * (1.0 - room.x))
			_snug = maxf(0.0, _snug - sdt / LINGER) if _room_now else 1.0
			room.step(1.0 if _snug <= 0.0 else 0.0, ROOM_OUT_HL if _snug <= 0.0 else ROOM_IN_HL, sdt)
		_tight = maxf(narrow, _tight - sdt / LINGER)
		var to := smoothstep(0.18, 0.72, _tight) * (1.0 - clampf(room.x, 0.0, 1.0))      # (the long arm first, then closer: both at once came in at 3.5 m/s)
		near_k = lerpf(1.0, prof.close, close_in.step(to, CLOSE_HL if to > close_in.x else OPEN_HL, sdt))
		raw_ots = pivot + (raw_ots - pivot) * near_k; dyn_dist *= near_k; shoulder_y *= near_k; roof_near = maxf(0.0, 1.0 - (1.0 - roof_near) / near_k)      # (already near: a low roof brings it down, no nearer than it would from far)
	else: room.reset(0.0); _snug = 0.0; close_in.reset(0.0); _rise.reset(0.0); narrow = 0.0; _tight = 0.0; _early = INF; _held = 0.0; _shut = false; _len = INF
	raw_ots = _over_line(raw_ots, f, over_pack)
	var beside := BESIDE if sees else -1.0
	var pr := _probe_arm(pivot, raw_ots, env, f.keep_under_surface, ceil_y, 0.34, beside)
	if prof.roof_duck > 0.0:
		# (girl's camera over her back) a roof over her blocks the high lens: it is lowered to the highest place that is free along the
		# whole arm, and only what is still blocked there shortens the arm (cut at once, the lens stood 0.25 m behind her under
		# a roof 0.55 m over her eye)
		var free := 1.0; var rise := 0.0
		if pr.safe_t < 0.98 and (not sees or _shut or _held > PASSING):
			var full := pivot.distance_to(raw_ots); var best: float = (pr.safe_t + 0.15) * full      # m from her: lower is also nearer, so the longest arm wins, not the freest
			for k in ([0.7, 0.45, 0.22, 0.0] if prof.roof_near <= 0.0 else [0.8, 0.6, 0.4, 0.27, 0.15]):
				var low := _over_line(raw_ots + (fwd_cam * dyn_dist * roof_near - f.up * shoulder_y) * (1.0 - k), f, over_pack, true)
				var q := _probe_arm(pivot, low, env, f.keep_under_surface, ceil_y, DUCK_CLEAR if prof.over_pack > 0.0 else 0.34, beside)
				var l: float = q.safe_t * (pivot.distance_to(low) if sees else full)
				if l > best: best = l; free = k
				if q.safe_t >= 0.98: break
			if sees and best < HEAD_ROOM + 0.15 * full:
				for k in [0.5, 1.0]:
					var q := _probe_arm(pivot, pivot + _risen(raw_ots - pivot, f.up, k), env, f.keep_under_surface, ceil_y, DUCK_CLEAR, beside)
					if q.safe_t * full > best: best = q.safe_t * full; rise = k; free = 1.0
		var duck: float = clampf(_duck.step((1.0 - free) * prof.roof_duck, 0.10 if 1.0 - free > _duck.x else 0.45, sdt), 0.0, 1.0)
		if duck > 1e-3:
			if duck > 0.5: _early = INF      # (what is foreseen was asked for the high lens)
			raw_ots = _over_line(raw_ots + (fwd_cam * dyn_dist * roof_near - f.up * shoulder_y) * duck, f, over_pack, true); pr = _probe_arm(pivot, raw_ots, env, f.keep_under_surface, ceil_y, DUCK_CLEAR if prof.over_pack > 0.0 else 0.34, beside)
		rise = _rise.step(rise, 0.38 if rise > _rise.x else 0.45, sdt)
		if rise > 0.5: _early = INF
		if rise > 1e-3: raw_ots = pivot + _risen(raw_ots - pivot, f.up, rise); pr = _probe_arm(pivot, raw_ots, env, f.keep_under_surface, ceil_y, DUCK_CLEAR, beside)
	else: _duck.reset(0.0)
	safe = pr.safe_t
	if sees:
		_held = _held + sdt if not env.ray.call(pivot, pos).is_empty() else 0.0
		var hidden := _held > PASSING; var touched: bool = pr.safe_t < arm_pull and not env.nearest_surface.call(pos, LENS_CLEAR + 0.06).is_empty()
		var full := pivot.distance_to(raw_ots); var pace := 3.0 if touched else DRAW_IN      # (a face at the lens itself: in front of it before it drags the lens along)
		var least := (_len - pace * sdt) / full      # share: nearer than that within this tick is a dart
		var cut: float = pr.safe_t if hidden or touched else minf(pr.safe_t, _early / full)
		_step_arm_pull(cut, sdt, 0.07 if hidden or touched else 0.14, 0.30)
		if not hidden and arm_pull < least: arm_pull = minf(least, 1.0); arm_spring.x = arm_pull; arm_spring.v = maxf(arm_spring.v, -pace / full)
		_len = full * arm_pull
	else: _step_arm_pull(pr.safe_t, sdt, 0.055, 0.18)
	enclosure_factor = lerpf(enclosure_factor, pr.enclosure, exp_k(7.5, sdt))
	var ots_pos := pivot + (raw_ots - pivot) * arm_pull
	if env.has("floor_height"):
		var fy: float = env.floor_height.call(ots_pos.x, ots_pos.z)
		if is_finite(fy): ots_pos.y = soft_min_bound(ots_pos.y, fy + f.floor_margin, 0.16)
	if f.keep_under_surface:
		ots_pos.y = soft_max_bound(ots_pos.y, ceil_y, 0.14)
	var la: float = lerpf(prof.look_ahead * near_k, 0.55, _rise.x)      # (it looks at a point as much nearer as it stands: she keeps her place in the picture and only grows)
	var side: Vector3 = f.right * (0.05 + carve_lead)
	side.y = 0.0                                  # the JS leads sideways in x/z only
	var ots_look: Vector3 = pivot + f.fwd * la + side + obs.focus_nudge * la
	ots_look.y -= 0.02
	if prof.roof_duck > 0.0:
		# the high lens looks down along her on top of her own look; looking steeply down that crossed the vertical and the view
		# turned right round (108 deg in one tick). The line it looks along stays STEEP_MAX from level at most
		var v := ots_look - ots_pos; var flat := Vector2(v.x, v.z).length()
		var fl := Vector3(f.fwd.x, 0.0, f.fwd.z)
		var ahead: float = v.dot(fl.normalized()) if fl.length() > 1e-3 else flat
		var steep_by: float = smoothstep(0.75, 1.25, -f.pitch) * prof.roof_duck
		if steep_by > 0.0 and fl.length() > 1e-3:
			var lift: float = maxf(0.0, -v.y / tan(STEEP_MAX) - ahead)      # m the look point goes ahead of her for that
			ots_look += fl.normalized() * lift * steep_by
	var b := third_person_blend
	var rigid := b < 0.005
	var t_pos := fp_pos.lerp(ots_pos, b)
	var t_look := fp_look.lerp(ots_look, b)
	var lvl: float = prof.ots_level_up
	var t_up := Vector3(lerpf(f.up.x, 0.0, b * lvl), lerpf(f.up.y, 1.0, b * lvl), lerpf(f.up.z, 0.0, b * lvl))
	var safe_fov: float = minf(prof.fp_fov_cap, f.fov)
	var ots_fov: float = prof.ots_fov + spd_n * prof.ots_fov_speed_add + (2.5 if f.is_boosting else 0.0) - enclosure_factor * 1.8 - close_in.x * CLOSE_FOV - obs.stillness * 0.55
	var t_fov := lerpf(safe_fov, ots_fov, b)
	var t_roll := lerpf(f.roll, f.roll * prof.ots_roll_scale + obs.breath_roll, b)
	active_shot = "%s_%s" % [f.kind, "ots" if b > 0.15 else "1p"]
	last_mode = mode_key
	var ang := _integrate(sdt, anchor, t_pos, t_look, t_up, t_fov, t_roll, rigid, mode_changed, mode_key)
	if not thalassa_exact and not _was_rigid_1p and env.has("nearest_surface") and _lens_clear(anchor, env):
		_face = 1.0 if sees else 0.0
		var view := _norm(look - pos)
		ang = {"yaw": atan2(-view.x, -view.z), "pitch": clampf(asin(clampf(view.y, -0.99, 0.99)), -1.48, 1.48)}
	head_dist = pos.distance_to(f.head_pos)
	show_head = third_person_blend > 0.18 and head_dist > minf(0.25, prof.head_hide_dist)
	hide_self_body = third_person_blend > 0.18 and head_dist <= 0.23
	return {"pos": pos, "look_target": look, "up": up, "fov": fov, "roll": roll, "yaw": ang.yaw, "pitch": ang.pitch,
		"show_head": show_head, "hide_self_body": hide_self_body, "third_person_blend": third_person_blend,
		"arm_pull": arm_pull, "active_shot": active_shot}

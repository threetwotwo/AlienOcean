## M02 Swimmer locomotion, core 0.2.0: GDScript port of Gary's Thalassa v20.19 core/swimmer-physics.js
## (SwimmerLocomotion / Swimmer6DOF). Logic, tuning and behaviour are kept line for line; only the language and the
## seams changed. pos is the EYE point (as in Thalassa). Engine-agnostic: the adapter hands in an env dictionary of
## Callables (all optional, Thalassa's NULL_ENV defaults apply when missing):
##   floor_height(x, z) -> float (or -INF)      terrain_normal(x, z) -> Vector3
##   local_surface(pos) -> {enclosed: bool, surface_y: float} or {}   water_current(pos, t) -> Vector3
##   resolve_collisions(pos, vel, radius, grounded) -> {pos, vel, impact}   on_splash(pos, impact, into_water)
## Input dictionary (Thalassa's ensureInput): forward, right, up (-1..1), yaw_delta, pitch_delta (rad this tick),
## smoothing (0..1), boost, boost_just_pressed, jump_held.
## Differences from the JS, each on purpose:
##   - Math.random in the sprint trail is not ported (events only; core stays deterministic for replay tests).
##   - Shore jump jitter uses the same deterministic sin(count * 2.39996) as the JS.
##   - two robustness guards for geometry Thalassa never had (world edges, ledges over the surface): release from
##     shore walking when no floor is found; air-branch horizontal speed soft-capped like the swim branch.
##   - optional env.stand_blocked(eye, floor_y): grounding waits while a standing body would not fit (low ceiling).
##   - local_surface may also give the live wave height in open water (the JS uses a flat surfaceY there).
##     With no local_surface the behaviour is the JS's exactly (checked by tests/golden_swimmer).
extends RefCounted

const LN2 := 0.6931471805599453

const SHORE_RISE_RATE := 6.0    # 1/s: standing up from a swim onto a ledge (the eye follows its standing height at this rate)
var config := {
	"radius": 0.55, "cruise_speed": 3.4, "sprint_speed": 5.0, "steer_rate": 4.8, "sprint_steer_rate": 6.0,
	"reversal_boost": 3.6, "brake_drag": 4.8, "burst_impulse": 1.25, "burst_cooldown": 0.72,
	"carve_redirect": 0.62, "glide_pulse_amp": 0.0, "coast_drag": 2.35, "dive_lift_bonus": 0.45,
	"has_surface": true, "surface_y": 0.0, "sway_scale": 0.85, "classic_drag": false, "pitch_limit": 1.42,
	"base_fov": 74.0, "sprint_fov": 80.5,
	"walk_speed": 1.38, "jog_speed": 2.45, "crouch_speed": 0.82, "wade_min_speed_scale": 0.64,
	"step_lag": 0.04, "walk_off_drop": 0.36, "eye_height": 1.24, "crouch_eye_drop": 0.30, "jump_gravity": 9.81, "jump_speed": 3.15,
	"wade_enter_depth": 1.04, "wade_exit_depth": 1.14,
	"thalassa_exact": false,   # true: the JS exactly (golden test); false: the FIX lines below run
	# kick and glide (M02 kick clock, off when exact; see "kick clock" below)
	"kick_drive": true,
	"glide_c": 34.0,           # m: the glide factor (dv/dt = -v^2 / C): a diver's is ~4 m; hers is the game's, a long glide
	"kick_wave_s": Vector2(1.02, 0.84), "kick_hold_s": 0.50,     # cruise: one wave (slow paddle .. full stick), then the chest rests while the wave runs out down the legs
	"boost_wave_s": 0.56, "boost_hold_s": 1.30, "boost_kicks": 2,   # boost: a burst of dolphin kicks, then a long glide
	"kick_over": Vector2(1.09, 1.17),   # the kick's top speed over the mean it holds (cruise, boost)
}

var pos := Vector3(0, -6.5, 16.5)
var vel := Vector3.ZERO
var yaw := 0.12
var pitch := -0.14
var roll := 0.0
var target_yaw := 0.12
var target_pitch := -0.14
var fov := 74.0
var was_underwater := true
var swim_phase := 0.0
var splash_cooldown := 0.0
var sprint_burst_cd := 0.0
var plunge_dip := 0.0
var plunge_dip_vel := 0.0
var sprinting := false
var last_lateral_slip := 0.0
var diver_bump_cd := 0.0
var dive_momentum := 0.0
var slipstream_timer := 0.0
var glide_ratio := 0.0
var input_mag := 0.0
var turn_rate_smooth := 0.0
var surface_tread_blend := 0.0
var water_current := Vector3.ZERO
var surface_clock := 0.0
# shoreline swim <-> wade <-> walk (no button press)
var shore_grounded := false
var ground_walk_blend := 0.0
var wade_blend := 0.0
var shore_water_depth := 12.0
var shore_floor_y := -INF
var shore_floor_normal := Vector3.UP
var shore_vel_xz := Vector2.ZERO
var shore_accel_xz := Vector2.ZERO
var shore_desired_vel_xz := Vector2.ZERO
var climb_scale := 1.0     # speed scale while climbing or descending (stairs, steep ramps)
var shore_jump_offset := 0.0
var shore_rise_lag := 0.0     # m: grounding from a swim with the eye below standing height, how far it may still trail (stands up)
var shore_air_lag := 0.0
var shore_jump_vel_y := 0.0
var shore_is_airborne := false
var shore_jump_queued := false
var shore_jump_pending_dive := false
var shore_jump_anticip_timer := 0.0
var shore_jump_anticip := 0.0
var shore_jump_count := 0
var shore_just_landed := false
var shore_landing_impact := 0.0
var shore_crouch_blend := 0.0
var shore_braking_impulse := 0.0
var shore_dive_arc_timer := 0.0
var shore_prev_jump_held := false
var shore_yaw_rate := 0.0
var shore_prev_speed := 0.0
var shore_bob_phase := 0.0
var last_bump := 0.0
var breach_armed := true    # a breach launch needs a dive below BREACH_ARM_DEPTH since the last one (see _update_swim)
const BREACH_ARM_DEPTH := 0.9
# ---- kick clock (M02 kick and glide, BEGIN). Off when thalassa_exact. Every line elsewhere is marked "(kick clock)".
## Thalassa's speed is a smooth servo and its legs' beat (the body rig's) knew nothing of it; the view bobbed on a third
## clock (swim_phase). Art direction (Abzu's diver): she moves by kicks and glides. The motor now owns the kick:
##  - a cycle = a packet of kick_n waves (kick_tau s each), then a hold with the legs on the line. Planned when it
##    starts (cruise: one wave; boost: a burst of dolphin kicks and a long glide; each a little different: no metronome).
##  - thrust comes with the legs' sweep (kick_thrust: the down-kick full, the up-kick a third), drag is water's
##    (speed squared, config.glide_c), so the speed rises on the kick and coasts through the glide. Far under her top
##    speed (leaving a hover, after a bump) the old servo still pulls: the controls answer as they did.
##  - the body rig draws the wave from kick_t / kick_tau / kick_n / kick_amp (body_rig "swim abzu"); the view's bob
##    rides the same wave (get_kick_bob).
## (kick flow, lever 4c) A new packet used to wait until the last one had left her feet. A wave travels: a packet may
## now start at the chest while the last is still running down the legs (a boost pressed or let go, a start). The
## clock keeps the packet before (kick_p*), and whoever draws from it takes the two packets' sum (kick_sum), each on
## its own time. The cycle's times are unchanged (the cruise's chest still rests kick_hold_s; the body rig fills that
## rest with the water's swell). Lines marked "(kick flow)".
const KICK_LAG_MAX := 0.42      # waves: the last of the body's wave trails the first by this (the rig's shin); the packet before is kept until it has passed
const KICK_THRUST_LAG := 0.20   # waves: the legs' sweep trails the pelvis' (the rig's thigh and shin)
var kick_t := 1000.0            # s since this cycle began (past kick_T: resting, legs on the line)
var kick_T := 1.4               # s: this cycle, packet and hold
var kick_tau := 0.86            # s: one wave of this packet
var kick_n := 1                 # waves in this packet
var kick_amp := 1.0             # this packet's size (the rig's wave)
var kick_boost := false         # this packet is a boost's
var kick_count := 0             # packets begun
var kick_live := false          # she is kicking her way forward this tick
var kick_bonus := 0.0           # m/s over the top speed this packet may reach (the press' burst)
var kick_pt := 1000.0           # (kick flow) the packet before this one: s since it began, its wave, waves, size, boost
var kick_ptau := 0.86
var kick_pn := 1
var kick_pamp := 0.0
var kick_pboost := false
var _kick_press := false

## 0..1 at the packet's ends (a quintic ease over 0.3 of a wave: no step in the legs' speed or its rate)
static func kick_env(w: float, n: float) -> float:
	if w <= 0.0 or w >= n: return 0.0
	var a := clampf(w / 0.3, 0.0, 1.0); var b := clampf((n - w) / 0.3, 0.0, 1.0)
	return a * a * a * (a * (a * 6.0 - 15.0) + 10.0) * b * b * b * (b * (b * 6.0 - 15.0) + 10.0)

## the packet's wave, -1..1, at w waves into it: up (toward her back) first, then the down-kick, back to the line
static func kick_wave_at(w: float, n: float) -> float:
	return kick_env(w, n) * sin(TAU * w)

## the wave a part of the body 'lag' waves down the body is on now ('back_s' seconds ago: the rig's sub-steps)
func kick_wave(lag: float = 0.0, back_s: float = 0.0) -> float:
	return kick_wave_at((kick_t - back_s) / kick_tau - lag, float(kick_n))

## (kick flow) the wave a part of the body 'lag' waves down the body is on now: this packet's and the one before's,
## each by its size ('boost_gain' x for a boost's), the leg 'split' rad behind. 'back_s' seconds ago (the rig's sub-steps).
func kick_sum(lag: float, back_s: float = 0.0, split: float = 0.0, boost_gain: float = 1.0) -> float:
	var w := (kick_t - back_s) / kick_tau - lag
	var out := kick_amp * (boost_gain if kick_boost else 1.0) * kick_env(w, float(kick_n)) * sin(TAU * w - split)
	if kick_pamp > 0.0:
		var wp := (kick_pt - back_s) / kick_ptau - lag
		out += kick_pamp * (boost_gain if kick_pboost else 1.0) * kick_env(wp, float(kick_pn)) * sin(TAU * wp - split)
	return out

## (kick flow) 0..1: how much of a packet is passing a part of the body 'lag' waves down it
func kick_passing(lag: float, back_s: float = 0.0) -> float:
	var e := kick_env((kick_t - back_s) / kick_tau - lag, float(kick_n))
	if kick_pamp > 0.0: e = maxf(e, kick_env((kick_pt - back_s) / kick_ptau - lag, float(kick_pn)))
	return e

static func _thrust_at(w: float, n: float) -> float:
	var c := cos(TAU * w)
	return kick_env(w, n) * c * c * (0.675 - 0.325 * c)

## 0..1: how hard the legs push now (the down-kick's sweep 1, the up-kick's 0.35, nothing as they turn)
func kick_thrust() -> float:
	var th := _thrust_at(kick_t / kick_tau - KICK_THRUST_LAG, float(kick_n))
	if kick_pamp > 0.0: th += _thrust_at(kick_pt / kick_ptau - KICK_THRUST_LAG, float(kick_pn))     # (kick flow) the packet before, still at her legs
	return minf(th, 1.0)

## true while every part of the body is back on the line: both packets have left her feet
func kick_resting() -> bool:
	return kick_t >= (float(kick_n) + KICK_LAG_MAX) * kick_tau

## (kick flow) a new packet may start at the chest: this one has left the chest, the one before has left the feet
func kick_clear() -> bool:
	return kick_t >= float(kick_n) * kick_tau and kick_pt >= (float(kick_pn) + KICK_LAG_MAX) * kick_ptau

func _kick_begin(boost: bool, press: bool, throttle: float, carry: float) -> void:
	var c := config
	kick_pt = kick_t; kick_ptau = kick_tau; kick_pn = kick_n; kick_pamp = kick_amp; kick_pboost = kick_boost     # (kick flow) the packet under way runs on down her legs
	kick_count += 1
	var j1 := sin(kick_count * 2.39996); var j2 := sin(kick_count * 1.32471 + 0.7)     # deterministic variety (as the shore jump's)
	kick_boost = boost
	if boost:
		kick_n = 1 if press else int(c.boost_kicks)
		kick_tau = float(c.boost_wave_s) * (1.0 + 0.04 * j1)
		kick_T = kick_n * kick_tau + float(c.boost_hold_s) * (1.0 + 0.10 * j2) * (0.85 if press else 1.0)
		kick_amp = 1.0
		kick_bonus = float(c.burst_impulse) * 0.5 if press else 0.0
	else:
		kick_n = 1
		kick_tau = lerpf(c.kick_wave_s.x, c.kick_wave_s.y, smoothstep01(0.35, 0.95, throttle)) * (1.0 + 0.04 * j1)
		kick_T = kick_tau + float(c.kick_hold_s) * (1.0 + 0.16 * j2)
		kick_amp = lerpf(0.55, 1.0, smoothstep01(0.2, 0.9, throttle)) * (1.0 + 0.07 * j2)
		kick_bonus = 0.0
	kick_t = clampf(carry, 0.0, 0.05)

## steps the clock; returns the thrust share for this tick (0 unless she kicks her way forward)
func _kick_step(sdt: float, want: bool, boost: bool, press: bool, throttle: float) -> float:
	kick_t = minf(kick_t + sdt, 1000.0)
	kick_pt = minf(kick_pt + sdt, 1000.0)
	if press and want: _kick_press = true
	if not want:
		kick_live = false; _kick_press = false
		return 0.0
	# a new packet: at the cycle's end; at once from a rest when she starts off or the boost comes or goes
	# (kick flow: it need not wait for the legs, only for the chest)
	if kick_clear() and (kick_t >= kick_T or not kick_live or _kick_press or boost != kick_boost):
		_kick_begin(boost, _kick_press and boost, throttle, kick_t - kick_T if (kick_live and kick_t >= kick_T) else 0.0)
		_kick_press = false
	kick_live = true
	return kick_thrust()
# ---- kick clock (END)

var act = null     # the motor's body activity (core/m02_motor/body_act.gd): read by the body rig, never used here

func _init(cfg: Dictionary = {}) -> void:
	for k in cfg:
		config[k] = cfg[k]
	fov = config.base_fov

static func exp_k(k: float, dt: float) -> float:
	return 1.0 - exp(-k * dt)

static func smoothstep01(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Thalassa math.js conventions: yaw 0 looks down -z, positive pitch looks up.
static func forward(y: float, p: float) -> Vector3:
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))

static func right_of(y: float) -> Vector3:
	return Vector3(cos(y), 0.0, -sin(y))

func set_pose(p: Vector3, y: float, pt: float) -> void:
	pos = p; yaw = y; pitch = pt; target_yaw = y; target_pitch = pt; roll = 0.0
	shore_grounded = false; ground_walk_blend = 0.0; wade_blend = 0.0; shore_is_airborne = false
	shore_jump_queued = false; shore_jump_pending_dive = false; shore_jump_anticip_timer = 0.0
	shore_rise_lag = 0.0
	shore_jump_anticip = 0.0; shore_jump_offset = 0.0; shore_jump_vel_y = 0.0; shore_dive_arc_timer = 0.0

func apply_look(yaw_delta: float, pitch_delta: float) -> void:
	target_yaw += yaw_delta
	target_pitch = clampf(target_pitch + pitch_delta, -config.pitch_limit, config.pitch_limit)

func get_speed() -> float:
	return vel.length()

func apply_slipstream_boost(dir: Vector3 = Vector3.ZERO, amount: float = 1.65) -> void:
	var d := dir if dir.length() > 0.01 else forward(yaw, pitch)
	vel += d.normalized() * amount
	slipstream_timer = maxf(slipstream_timer, 0.78)
	dive_momentum = clampf(dive_momentum + 0.35, 0.0, 1.0)

static func _in(inp: Dictionary, k: String, dflt = 0.0):
	return inp.get(k, dflt)

func _floor_y(env: Dictionary, x: float, z: float) -> float:
	return env.floor_height.call(x, z) if env.has("floor_height") else -INF

func _splash(env: Dictionary, p: Vector3, impact: float, into: bool) -> void:
	if env.has("on_splash"):
		env.on_splash.call(p, impact, into)

func _resolve(env: Dictionary, r: float, grounded: bool) -> float:
	if not env.has("resolve_collisions"):
		return 0.0
	var res: Dictionary = env.resolve_collisions.call(pos, vel, r, grounded)
	pos = res.pos; vel = res.vel
	return res.get("impact", 0.0)

func update(dt: float, inp: Dictionary = {}, env: Dictionary = {}) -> void:
	var sdt := clampf(dt, 0.0001, 0.05)
	var c := config
	var in_fwd: float = _in(inp, "forward"); var in_right: float = _in(inp, "right"); var in_up: float = _in(inp, "up")
	var in_boost: bool = _in(inp, "boost", false); var jump_held: bool = _in(inp, "jump_held", false)
	# ROOT (stress B37 turn on the top tread): the yaw rate is measured over the whole step, the look turn included.
	# It was taken after the look update, so a turn read as ~0 rad/s and the foot placer planned turns as straight walks.
	var prev_yaw_step := yaw
	apply_look(_in(inp, "yaw_delta"), _in(inp, "pitch_delta"))
	var smoothing: float = _in(inp, "smoothing", 0.35)
	if smoothing <= 0.01:
		yaw = target_yaw; pitch = target_pitch
	else:
		var lk := exp_k(lerpf(52.0, 14.0, smoothing), sdt)
		yaw += (target_yaw - yaw) * lk
		pitch += (target_pitch - pitch) * lk

	surface_clock += sdt
	sprint_burst_cd = maxf(0.0, sprint_burst_cd - sdt)
	slipstream_timer = maxf(0.0, slipstream_timer - sdt)
	shore_dive_arc_timer = maxf(0.0, shore_dive_arc_timer - sdt)
	var local: Dictionary = env.local_surface.call(pos) if env.has("local_surface") else {}
	var enclosed: bool = local.get("enclosed", false) and is_finite(local.get("surface_y", NAN))
	var surf_y: float = local.surface_y if enclosed else (local.get("surface_y", c.surface_y) if not local.is_empty() else c.surface_y)

	var raw_floor_y := _floor_y(env, pos.x, pos.z)
	var has_floor := is_finite(raw_floor_y)
	var raw_floor_n: Vector3 = env.terrain_normal.call(pos.x, pos.z) if (has_floor and env.has("terrain_normal")) else Vector3.UP
	shore_floor_y = raw_floor_y
	shore_floor_normal = raw_floor_n
	var water_depth: float = (surf_y - raw_floor_y) if (c.has_surface and has_floor) else INF
	shore_water_depth = water_depth
	var slope_walkable := shore_floor_normal.y >= 0.56
	var raw_shore_yaw_rate := clampf(wrapf(yaw - prev_yaw_step, -PI, PI) / sdt, -10.0, 10.0) if sdt > 1e-4 else 0.0
	shore_yaw_rate = lerpf(shore_yaw_rate, raw_shore_yaw_rate, exp_k(14.0, sdt))

	var wants_swim_dive := (in_up < -0.1 and water_depth > 0.52) or (in_fwd > 0.1 and pitch < -0.34 and water_depth > 0.68)
	var jump_just_pressed := jump_held and not shore_prev_jump_held
	shore_prev_jump_held = jump_held

	# 1. automatic swim -> wade / walk grounding
	if not enclosed and not shore_grounded and c.has_surface and has_floor and slope_walkable and shore_dive_arc_timer <= 0.0:
		var feet_near_floor: bool = pos.y <= raw_floor_y + c.eye_height + 0.44
		var room: bool = not (env.has("stand_blocked") and env.stand_blocked.call(pos, raw_floor_y))   # adapter addition
		if water_depth <= c.wade_enter_depth and feet_near_floor and not wants_swim_dive and room:
			shore_grounded = true
			shore_vel_xz = Vector2(vel.x, vel.z); shore_accel_xz = Vector2.ZERO; shore_desired_vel_xz = Vector2(vel.x, vel.z)
			var above_eye: float = pos.y - (raw_floor_y + c.eye_height)
			if above_eye > 0.08 and vel.y > -4.0:
				shore_jump_offset = above_eye; shore_jump_vel_y = vel.y; shore_is_airborne = true
			else:
				shore_jump_offset = 0.0; shore_jump_vel_y = 0.0; shore_is_airborne = false
				# FIX (test level stress TL13/TL5): swimming flat onto a ledge in knee-deep water her eye was ~0.4 m under
				# standing height and the step-lag clamp put it there in one tick (the whole body popped up 35-40 cm, the chest
				# 26 m/s against the pelvis). She now stands up over ~0.4 s.
				shore_rise_lag = 0.0 if c.thalassa_exact else maxf(0.0, -above_eye)
			shore_just_landed = false; shore_landing_impact = 0.0; shore_crouch_blend = 0.0; shore_braking_impulse = 0.0

	# 2. automatic walk / wade -> swim release
	if shore_grounded:
		var dive_into_water := shore_dive_arc_timer > 0.0 and water_depth > 0.68 and (pos.y < surf_y - 0.10 or not shore_is_airborne)
		var push_off := water_depth > 0.80 and jump_just_pressed and not shore_is_airborne
		var walk_too_deep: bool = water_depth > c.wade_exit_depth and not shore_is_airborne
		var submerge := water_depth > 0.70 and wants_swim_dive and not shore_is_airborne
		# not has_floor: walked off the end of the world geometry (Thalassa's terrain is an endless height field)
		if dive_into_water or push_off or walk_too_deep or submerge or not slope_walkable or not has_floor:
			shore_grounded = false; shore_is_airborne = false; shore_jump_offset = 0.0; shore_rise_lag = 0.0
			var fwd_release := forward(yaw, pitch)
			vel.x = shore_vel_xz.x
			vel.y = minf(-1.6, shore_jump_vel_y) if dive_into_water else (1.45 if push_off else (-1.1 if submerge else vel.y))
			vel.z = shore_vel_xz.y
			if dive_into_water:
				apply_slipstream_boost(fwd_release, 1.35)
				_splash(env, pos, 3.4, true)

	ground_walk_blend = lerpf(ground_walk_blend, 1.0 if shore_grounded else 0.0, exp_k(7.0 if shore_grounded else 5.8, sdt))
	if ground_walk_blend < 0.004: ground_walk_blend = 0.0
	var target_wade := clampf(water_depth / 0.96, 0.0, 1.0) if (shore_grounded and water_depth > 0.04) else 0.0
	wade_blend = lerpf(wade_blend, target_wade, exp_k(6.5, sdt))
	if wade_blend < 0.004: wade_blend = 0.0

	# 3. grounded beach / shoreline walk and wade
	if shore_grounded:
		_update_shore(sdt, c, env, inp, in_fwd, in_right, in_up, in_boost, jump_just_pressed, water_depth, raw_floor_y, surf_y)
		return
	_update_swim(sdt, c, env, inp, in_fwd, in_right, in_up, in_boost, jump_held, enclosed, surf_y)

func _update_shore(sdt: float, c: Dictionary, env: Dictionary, inp: Dictionary, in_fwd: float, in_right: float, in_up: float,
		in_boost: bool, jump_just_pressed: bool, water_depth: float, raw_floor_y: float, surf_y: float) -> void:
	surface_tread_blend = lerpf(surface_tread_blend, 0.0, exp_k(8.0, sdt))
	glide_ratio = lerpf(glide_ratio, 0.0, exp_k(8.0, sdt))
	dive_momentum = maxf(0.0, dive_momentum - sdt * 2.0)
	var fwd_h := forward(yaw, 0.0)
	var right_h := right_of(yaw)
	var m := Vector2(fwd_h.x * in_fwd + right_h.x * in_right, fwd_h.z * in_fwd + right_h.z * in_right)
	var ml := m.length()
	if ml > 1e-4: m /= ml
	input_mag = lerpf(input_mag, 1.0 if ml > 0.05 else 0.0, exp_k(6.0, sdt))
	var want_crouch := not shore_is_airborne and in_up < -0.5 and water_depth <= 0.68
	shore_crouch_blend = lerpf(shore_crouch_blend, 1.0 if want_crouch else 0.0, exp_k(10.5, sdt))
	if shore_crouch_blend < 0.004: shore_crouch_blend = 0.0
	var depth_speed_scale: float = lerpf(1.0, c.wade_min_speed_scale, smoothstep01(0.06, 0.98, water_depth))
	var base_spd: float = (c.crouch_speed if want_crouch else (c.jog_speed if in_boost else c.walk_speed)) * depth_speed_scale
	var target_spd := base_spd * clampf(ml, 0.0, 1.0) if ml > 0.05 else 0.0
	if not c.thalassa_exact and not shore_is_airborne and target_spd > 0.05:
		# FIX (body stress B37 stairs): legs climb at a limited rate. Thalassa walked a flight at flat-ground speed
		# (1.38 m/s up 0.17/0.28 stairs = 0.84 m/s of climb), more than two treads per step; a 1.38 m child climbs
		# about 0.40 m/s walking and 0.70 m/s running (stair-gait studies: ~0.5 m/s cadence-limited for adults).
		# The grade is the floor rise over the 0.6 m ahead along her heading, up or down.
		var fy0 := _floor_y(env, pos.x - m.x * 0.1, pos.z - m.y * 0.1)
		var fy1 := _floor_y(env, pos.x + m.x * 0.5, pos.z + m.y * 0.5)
		var grade := absf(fy1 - fy0) / 0.6 if (is_finite(fy0) and is_finite(fy1) and absf(fy1 - fy0) < 0.6) else 0.0
		var vmax: float = lerpf(c.get("climb_rate_walk", 0.40), c.get("climb_rate_run", 0.70), clampf((base_spd - c.walk_speed) / maxf(0.01, c.jog_speed - c.walk_speed), 0.0, 1.0))
		var want_k := minf(1.0, vmax / maxf(1e-3, target_spd * grade))
		climb_scale = lerpf(climb_scale, want_k, exp_k(4.0 if want_k < climb_scale else 2.5, sdt))
		target_spd *= climb_scale
	else:
		climb_scale = lerpf(climb_scale, 1.0, exp_k(2.5, sdt))
	var des := m * target_spd
	shore_desired_vel_xz = des
	var prev_v := shore_vel_xz
	var hl := lerpf(0.135, 0.21, wade_blend) if target_spd > 0.05 else lerpf(0.125, 0.16, wade_blend)
	var kv := 1.0 - exp((-LN2 * sdt) / maxf(1e-4, hl))
	shore_vel_xz = prev_v.lerp(des, kv)
	if target_spd < 0.01 and shore_vel_xz.length() < 0.03:
		shore_vel_xz = Vector2.ZERO

	# anticipation-coiled jump / running dive-in
	shore_just_landed = false
	shore_landing_impact = maxf(0.0, shore_landing_impact - sdt * 4.5)
	var was_air := shore_is_airborne
	if jump_just_pressed and not shore_is_airborne and not shore_jump_queued:
		var ahead_floor := _floor_y(env, pos.x + fwd_h.x * 3.0, pos.z + fwd_h.z * 3.0) if env.has("floor_height") else raw_floor_y
		var diving_into_sea := in_boost and in_fwd > 0.1 and (water_depth > 0.22 or (is_finite(ahead_floor) and ahead_floor < surf_y - 0.55))
		shore_jump_queued = true
		shore_jump_pending_dive = diving_into_sea
		shore_jump_anticip_timer = 0.042 if diving_into_sea else 0.072
	if shore_jump_queued:
		shore_jump_anticip_timer -= sdt
		var dur_ant := 0.042 if shore_jump_pending_dive else 0.072
		shore_jump_anticip = sin(clampf(1.0 - shore_jump_anticip_timer / dur_ant, 0.0, 1.0) * PI)
		if shore_jump_anticip_timer <= 0.0:
			shore_jump_queued = false; shore_jump_anticip = 0.0; shore_jump_count += 1; shore_is_airborne = true
			var v_jit := 1.0 + sin(shore_jump_count * 2.39996) * 0.03
			if shore_jump_pending_dive:
				shore_dive_arc_timer = 0.85; shore_jump_vel_y = 2.65
				shore_vel_xz += Vector2(fwd_h.x, fwd_h.z) * 1.45
				_splash(env, pos, 2.2, false)
			else:
				shore_jump_vel_y = c.jump_speed * v_jit * lerpf(1.0, 0.78, wade_blend) * (1.0 - shore_crouch_blend * 0.15)
				# FIX: Thalassa cut the crouch to 40% at take-off, an 18 cm eye pop in one tick from a crouch; it now
				# unwinds at its own 10.5/s while airborne (stress monkey runs: pelvis 0.21 m against the eye)
				if c.thalassa_exact: shore_crouch_blend *= 0.4
			shore_jump_pending_dive = false
	else:
		shore_jump_anticip = lerpf(shore_jump_anticip, 0.0, exp_k(18.0, sdt))

	if shore_is_airborne:
		shore_jump_vel_y -= c.jump_gravity * sdt
		shore_jump_offset += shore_jump_vel_y * sdt
		if shore_jump_offset <= 0.0:
			var imp_vel := absf(shore_jump_vel_y)
			shore_jump_offset = 0.0; shore_jump_vel_y = 0.0; shore_is_airborne = false; shore_just_landed = true
			shore_landing_impact = clampf(imp_vel / 3.4, 0.28, 1.0)
			if water_depth > 0.08: _splash(env, pos, clampf(imp_vel * 0.7, 1.4, 3.8), true)

	pos.x += shore_vel_xz.x * sdt
	pos.z += shore_vel_xz.y * sdt
	var new_floor := _floor_y(env, pos.x, pos.z) if env.has("floor_height") else raw_floor_y
	var eff_floor := new_floor if is_finite(new_floor) else raw_floor_y
	# FIX: in the air the jump offset is height above the floor under her; when that floor changes (off a ledge, over
	# a step) re-base it so the eye stays on its arc (Thalassa's height-field had no ledges: the eye dropped/rose by
	# the floor step in one tick, 0.32 m off a 30 cm step)
	if shore_is_airborne and not c.thalassa_exact and is_finite(eff_floor) and is_finite(shore_floor_y):
		shore_jump_offset += shore_floor_y - eff_floor
		if shore_jump_offset <= 0.0:
			var imp2 := absf(shore_jump_vel_y)
			shore_jump_offset = 0.0; shore_jump_vel_y = 0.0; shore_is_airborne = false; shore_just_landed = true
			shore_landing_impact = clampf(imp2 / 3.4, 0.28, 1.0)
	shore_floor_y = eff_floor
	if env.has("terrain_normal"):
		shore_floor_normal = env.terrain_normal.call(pos.x, pos.z)
	var ant_dip := shore_jump_anticip * 0.052
	if not shore_is_airborne and not c.thalassa_exact and is_finite(eff_floor):
		# walking off a drop deeper than a step falls under gravity (Thalassa eased the eye down at 18/s, 13 cm in the
		# first tick off a 50 cm ledge, faster than a fall, and the body never left the ground)
		var drop: float = pos.y - (eff_floor + c.eye_height - shore_crouch_blend * c.crouch_eye_drop)
		if drop > c.walk_off_drop:
			shore_is_airborne = true; shore_jump_vel_y = 0.0; shore_jump_offset = drop
	var target_eye_y: float = eff_floor + c.eye_height - shore_crouch_blend * c.crouch_eye_drop + shore_jump_offset - ant_dip
	if shore_is_airborne:
		# FIX: on the ground the eye trails its target at 18/s, in the air Thalassa set it outright: at take-off the
		# trail (up to 16 cm rising out of a crouch) vanished in one tick. The trail now keeps closing at the same rate.
		if c.thalassa_exact: shore_air_lag = 0.0
		elif not was_air: shore_air_lag = maxf(0.0, target_eye_y - pos.y)
		else: shore_air_lag *= 1.0 - exp_k(18.0, sdt)
		var air_min: float = eff_floor + c.eye_height - 0.1
		if not c.thalassa_exact: air_min -= shore_crouch_blend * c.crouch_eye_drop + shore_air_lag   # the floor clamp popped a crouched take-off up 14 cm
		pos.y = maxf(air_min, target_eye_y - shore_air_lag)
	else:
		shore_air_lag = 0.0
		if shore_rise_lag > 0.0:
			shore_rise_lag *= 1.0 - exp_k(SHORE_RISE_RATE, sdt)
			if shore_rise_lag < 0.005: shore_rise_lag = 0.0
		pos.y = lerpf(pos.y, target_eye_y, exp_k(SHORE_RISE_RATE if shore_rise_lag > 0.0 else 18.0, sdt))
	vel = Vector3(shore_vel_xz.x, shore_jump_vel_y if shore_is_airborne else 0.0, shore_vel_xz.y)
	# slide against rocks and hulls without overriding the standing eye height
	var saved_y := pos.y
	_resolve(env, c.radius * 0.72, true)
	# step_lag: how far the eye may trail the standing height (Thalassa 0.04 m; the Godot adapter raises it so a
	# 30 cm ledge is climbed over ~0.15 s by the 18/s follow above instead of snapping up in one tick)
	pos.y = maxf(saved_y, eff_floor + c.eye_height - shore_crouch_blend * c.crouch_eye_drop + shore_jump_offset - maxf(c.step_lag, shore_rise_lag))
	shore_vel_xz = Vector2(vel.x, vel.z)
	if sdt > 1e-4:
		var raw_a := ((shore_vel_xz - prev_v) / sdt).clamp(Vector2(-18, -18), Vector2(18, 18))
		shore_accel_xz = shore_accel_xz.lerp(raw_a, exp_k(12.0, sdt))
	var shore_spd := shore_vel_xz.length()
	var decel_r := (shore_prev_speed - shore_spd) / sdt if sdt > 1e-4 else 0.0
	if not shore_is_airborne and target_spd < 0.05 and shore_prev_speed > 1.35 and decel_r > 2.2:
		shore_braking_impulse = maxf(shore_braking_impulse, clampf((shore_prev_speed - 1.0) / 1.6, 0.25, 1.0))
	else:
		shore_braking_impulse = maxf(0.0, shore_braking_impulse - sdt * 3.8)
	shore_prev_speed = shore_spd
	if shore_spd > 0.16 and not shore_is_airborne:
		shore_bob_phase += sdt * (4.1 + shore_spd * 1.45)
	sprinting = in_boost and shore_spd > 1.6
	was_underwater = pos.y < surf_y - 0.1
	last_lateral_slip = absf(vel.x * right_h.x + vel.z * right_h.z)
	roll = lerpf(roll, 0.0, exp_k(8.0, sdt))
	fov = lerpf(fov, lerpf(c.base_fov - 1.5, c.base_fov + 2.5, clampf(shore_spd / 2.6, 0.0, 1.0)), exp_k(6.5, sdt))

func _update_swim(sdt: float, c: Dictionary, env: Dictionary, inp: Dictionary, in_fwd: float, in_right: float, in_up: float,
		in_boost: bool, jump_held: bool, enclosed: bool, surf_y: float) -> void:
	var swell := 0.0
	if c.has_surface:
		swell = sin(surface_clock * 1.45 + pos.x * 0.18) * (0.014 if enclosed else 0.032) + cos(surface_clock * 0.92 + pos.z * 0.14) * (0.010 if enclosed else 0.022)
	# Thalassa treads with the eye 14 cm under the waterline: the head never breaks the surface (Gary's Mac run, 28 Nov:
	# "girl can't breach the water surface"). The game sets tread_eye so she floats with her head out; the goldens keep -0.14.
	var tread_y := surf_y - (0.10 if enclosed else -float(c.get("tread_eye", -0.14))) + swell
	var wants_dive := in_up < -0.1 or (in_fwd > 0.1 and pitch < -0.26)
	var in_band: bool = c.has_surface and pos.y >= surf_y - 0.56 and pos.y <= surf_y + (0.45 if enclosed else 0.28)
	# FIX (Gary 28 Nov: after a breach, holding ascend dithered in and out of the band for seconds): once a breach is
	# spent, holding ascend treads with the head out until she dives again
	var treading: bool = in_band and not wants_dive and (enclosed or not jump_held or (not c.thalassa_exact and not breach_armed))
	var underwater: bool = (not c.has_surface) or pos.y < surf_y - 0.15 or treading
	surface_tread_blend = lerpf(surface_tread_blend, 1.0 if treading else 0.0, exp_k(6.5 if treading else 8.0, sdt))
	if surface_tread_blend < 0.004: surface_tread_blend = 0.0

	var fwd := forward(yaw, pitch)
	var right := right_of(yaw)
	var fwd_h := forward(yaw, 0.0)
	var eff_up := 0.0 if (enclosed and pos.y >= surf_y - 0.22 and in_up > 0.0) else in_up
	var a := Vector3(
		lerpf(fwd.x, fwd_h.x, surface_tread_blend) * in_fwd + right.x * in_right,
		fwd.y * (1.0 - surface_tread_blend) * in_fwd + eff_up,
		lerpf(fwd.z, fwd_h.z, surface_tread_blend) * in_fwd + right.z * in_right)
	var al := a.length()
	var has_input := al > 0.05
	input_mag = lerpf(input_mag, clampf(al, 0.0, 1.0) if has_input else 0.0, exp_k(5.5, sdt))
	if al > 1.0: a /= al
	var spr := in_boost and has_input and underwater
	sprinting = spr

	# dive-to-pullout flow energy (dolphin arc)
	var dive_rate := 0.0
	if underwater and has_input and not c.classic_drag and in_fwd > 0.1 and pitch < -0.22:
		dive_rate = clampf((-pitch - 0.22) / 0.85, 0.0, 1.0) * (0.95 if spr else 0.65)
	if dive_rate > 0.0:
		dive_momentum = clampf(dive_momentum + dive_rate * sdt * 0.95, 0.0, 1.0)
	else:
		dive_momentum = maxf(0.0, dive_momentum - (0.58 if (has_input and in_fwd > 0.1) else 1.45) * sdt)
	var base_max: float = c.sprint_speed if spr else c.cruise_speed
	var dive_bonus: float = dive_momentum * c.dive_lift_bonus if (not c.classic_drag and in_fwd > 0.1) else 0.0
	var slip_bonus := clampf(slipstream_timer / 0.78, 0.0, 1.0) * 1.35 if slipstream_timer > 0.0 else 0.0
	var glide_pulse := 1.0
	if has_input and not c.classic_drag and in_fwd > 0.1:
		glide_pulse = 1.0 + sin(swim_phase * 0.5) * c.glide_pulse_amp * (1.15 if spr else 0.85)
	var max_spd := (base_max + dive_bonus + slip_bonus) * glide_pulse

	var vy_in := vel.y
	if underwater:
		if c.classic_drag:
			vel += a * (38.0 if spr else 27.0) * sdt
			vel *= exp(-3.45 * sdt)
			var spd := get_speed()
			if spd > base_max:
				vel *= lerpf(spd, base_max, clampf(sdt * 8.0, 0.0, 1.0)) / spd
		elif has_input:
			var throttle := minf(al, 1.0)
			var dir := a / throttle
			var tv := dir * max_spd * throttle
			# flipper-kick burst on the sprint press
			# (kick clock: kicking forward, the press' own packet carries the burst, on its down-kick)
			if _in(inp, "boost_just_pressed", false) and c.burst_impulse > 0.05 and sprint_burst_cd <= 0.0 \
					and (c.thalassa_exact or not c.kick_drive or in_fwd <= 0.1):
				vel += dir * c.burst_impulse
				sprint_burst_cd = c.burst_cooldown
			# hydrodynamic carve-turn: cross-axis speed redirected into the new heading
			var cur_spd := get_speed()
			var v_dot := vel.dot(dir)
			var opposing := clampf(-v_dot / cur_spd, 0.0, 1.0) if cur_spd > 0.2 else 0.0
			if cur_spd > 0.6 and opposing < 0.15 and c.carve_redirect > 0.01:
				var carve_k := exp_k(c.carve_redirect * 8.5, sdt)
				var aligned := lerpf(maxf(0.0, v_dot), cur_spd, carve_k)
				var perp := vel - dir * v_dot
				vel = dir * aligned + perp * (1.0 - carve_k * 0.65)
			var rate: float = (c.sprint_steer_rate if spr else c.steer_rate) + opposing * c.reversal_boost
			# (kick clock) forward travel is kicks and glides: along her heading the speed rises with the legs' sweep
			# toward this packet's top and coasts against the water's drag; across it the servo steers as before
			var kicking: bool = not c.thalassa_exact and c.kick_drive and in_fwd > 0.1 and opposing < 0.15 and surface_tread_blend < 0.5
			var drive: float = _kick_step(sdt, kicking, spr, _in(inp, "boost_just_pressed", false), throttle) if not c.thalassa_exact else 0.0
			if kicking:
				var v_top: float = (base_max + dive_bonus + slip_bonus) * throttle
				var v_par: float = vel.dot(dir)
				var perp2: Vector3 = vel - dir * v_par
				perp2 -= perp2 * exp_k(rate, sdt)
				var v_peak: float = v_top * (c.kick_over.y if kick_boost else c.kick_over.x) + kick_bonus
				# far under her top speed the old servo pulls (leaving a hover, after a bump): the stick answers as it did
				var catch_up: float = smoothstep01(0.10, 0.32, 1.0 - v_par / maxf(0.1, v_top))
				var v_goal: float = lerpf(v_peak, v_top, catch_up)
				if v_par < v_goal: v_par += (v_goal - v_par) * exp_k(rate * maxf((1.3 if kick_boost else 2.0) * drive, catch_up), sdt)
				elif v_par > v_peak: v_par -= (v_par - v_peak) * exp_k(0.55, sdt)     # over the top (the boost let go): eased down, a long glide to the cruise
				if v_par > 0.0: v_par /= 1.0 + v_par * sdt / float(c.glide_c)     # water's drag, speed squared (exact for this step)
				vel = dir * v_par + perp2
			else:
				vel += (tv - vel) * exp_k(rate, sdt)
			var new_spd := get_speed()
			var soft_cap := (base_max + dive_bonus + slip_bonus) * 1.24
			if new_spd > soft_cap:
				vel *= lerpf(new_spd, soft_cap, exp_k(10.0, sdt)) / new_spd
			glide_ratio = lerpf(glide_ratio, 0.0, exp_k(8.0, sdt))
		else:
			# speed-adaptive glide-out: fast coasts glide, slow hover brakes crisply (hatch and dock precision)
			var cur := get_speed()
			var glide_blend := clampf((cur - c.cruise_speed * 0.45) / maxf(0.5, c.sprint_speed * 0.55), 0.0, 1.0)
			var eff_drag: float = lerpf(c.brake_drag, c.coast_drag, glide_blend * 0.85)
			glide_ratio = lerpf(glide_ratio, glide_blend, exp_k(6.5, sdt))
			if not c.thalassa_exact: _kick_step(sdt, false, false, false, 0.0)     # (kick clock) the wave under way runs out
			vel *= exp(-eff_drag * sdt)
			if get_speed() < 0.04: vel = Vector3.ZERO
		# buoyant treading: holds the head at the waterline with a wave bob
		if treading and c.thalassa_exact:
			vel.y += ((tread_y - pos.y) * 16.5 - vel.y * 5.8) * sdt
		elif treading:
			# FIX (Gary 28 Nov 09:02Z: "water surface feels like a ceiling that player cant get pass from underwater"):
			# Thalassa's tread is a stiff spring with the swim steering still on the vertical, so a swimmer rising at
			# 2.3 m/s was stopped dead 0.6 m under and crawled the last half metre in a second. In the band the vertical
			# now belongs to buoyancy alone (the steering's change to it is undone): under the tread line a body near
			# neutral rises gently (at most 2.5 m/s2), over it the lost buoyancy pulls down by up to g, heave damping
			# ratio about 0.4. So she keeps her momentum, breaks out to the shoulders, sinks back once and settles into
			# the bob, as a real swimmer surfacing does (and as the M29 buoyancy core floats a body).
			vel.y = vy_in
			var ab := clampf((tread_y - pos.y) * 16.5, -9.81, 2.5) - vel.y * 3.5
			vel.y += ab * sdt
		if has_input:
			swim_phase += sdt * (10.6 if spr else 6.2)
	else:
		if not c.thalassa_exact: _kick_step(sdt, false, false, false, 0.0)     # (kick clock)
		# above water: buoyant arc, gravity plunge, dolphin breach
		vel.x += a.x * (4.5 if enclosed else 10.0) * sdt
		vel.z += a.z * (4.5 if enclosed else 10.0) * sdt
		vel.y -= 15.5 * sdt
		if not enclosed and pos.y < surf_y + 0.35 and jump_held and (c.thalassa_exact or breach_armed):
			vel.y = maxf(vel.y, 5.8)
			if not c.thalassa_exact and vel.y >= 5.8 - 1e-4: breach_armed = false
		var air_drag := exp(-0.8 * sdt)
		vel.x *= air_drag; vel.z *= air_drag
		# airtime is brief in Thalassa's open sea; held under a ledge at the surface it is not, and 10 m/s2 with 0.8
		# drag would run to 12.5 m/s. Same soft cap as the swim branch.
		var hz := Vector2(vel.x, vel.z)
		var air_cap: float = c.sprint_speed * 1.24
		if hz.length() > air_cap:
			hz *= lerpf(hz.length(), air_cap, exp_k(10.0, sdt)) / hz.length()
			vel.x = hz.x; vel.z = hz.y

	pos += vel * sdt
	if not c.thalassa_exact and (not c.has_surface or pos.y < surf_y - BREACH_ARM_DEPTH):
		# FIX (Mac breach test at the 2.4 m lagoon): every fall back to 35 cm over the water relaunched her at 5.8 m/s
		# while ascend was held, so she skimmed 20 m through the air without ever going under. A breach now needs her
		# to have come up from 0.9 m down since the last one: one arc, a plunge, then the next breach or a tread.
		breach_armed = true
	if enclosed and pos.y > surf_y + 0.08:
		pos.y = lerpf(pos.y, surf_y + 0.04, exp_k(18.0, sdt))
		if vel.y > 0.0: vel.y = 0.0

	# surface crossing splash + plunge camera dip spring
	splash_cooldown = maxf(0.0, splash_cooldown - sdt)
	var now_under: bool = (not c.has_surface) or pos.y < surf_y - 0.1
	if c.has_surface and now_under != was_underwater and splash_cooldown <= 0.0:
		var impact := absf(vel.y)
		if impact > 1.2:
			splash_cooldown = 0.4
			if now_under:
				plunge_dip_vel -= clampf(impact * 0.14, 0.25, 1.2)
				if impact > 3.2 and not c.classic_drag:
					apply_slipstream_boost(fwd, clampf((impact - 2.6) * 0.32, 0.45, 1.45))
			_splash(env, pos, impact, now_under)
	was_underwater = now_under
	plunge_dip_vel += (-48.0 * plunge_dip - 11.5 * plunge_dip_vel) * sdt
	plunge_dip = clampf(plunge_dip + plunge_dip_vel * sdt, -0.35, 0.2)

	diver_bump_cd = maxf(0.0, diver_bump_cd - sdt)
	var norm_imp := _resolve(env, c.radius, false)
	last_bump = 0.0
	if norm_imp > 1.35 and diver_bump_cd <= 0.0:
		diver_bump_cd = 0.78
		last_bump = clampf((norm_imp - 1.1) / 5.0, 0.16, 0.75)
	last_lateral_slip = absf(vel.x * right.x + vel.z * right.z)

	# ocean current cross-flow feel
	var wc: Vector3 = env.water_current.call(pos, surface_clock) if env.has("water_current") else water_current
	water_current = water_current.lerp(wc, exp_k(6.0, sdt))
	var cur_lat := water_current.x * right.x + water_current.z * right.z
	var current_roll: float = clampf(cur_lat * 0.026, -0.042, 0.042) * c.sway_scale
	var spd_n := clampf(get_speed() / 12.0, 0.0, 1.0)
	var raw_turn := clampf(-float(_in(inp, "yaw_delta")) / sdt, -3.0, 3.0) if sdt > 1e-4 else 0.0
	turn_rate_smooth = lerpf(turn_rate_smooth, raw_turn, exp_k(6.0, sdt))
	var turn_roll: float = turn_rate_smooth * lerpf(0.012, 0.032, spd_n) * c.sway_scale
	var kick_roll: float = cos(swim_phase * 0.5) * spd_n * (0.016 if spr else 0.008) * c.sway_scale
	if not c.thalassa_exact and c.kick_drive: kick_roll = 0.0     # (kick clock) the body rolls with its own kick (the rig's), not on swim_phase
	var target_roll: float = clampf(in_right * 0.045 * c.sway_scale + turn_roll + kick_roll + current_roll, -0.15, 0.15)
	roll = lerpf(roll, target_roll, exp_k(4.8, sdt))
	var flow_fov := clampf(dive_momentum * 1.4 + (1.8 if slipstream_timer > 0.0 else 0.0), 0.0, 2.8)
	var target_fov: float = (c.sprint_fov if spr else lerpf(c.base_fov, c.base_fov + 2.5, spd_n)) + flow_fov
	fov = lerpf(fov, target_fov, exp_k(7.5, sdt))

## Thalassa getCameraTransform: first-person eye with heave, surge, stroke bob, plunge dip and walk bob.
## The camera's kick bob (m, up): Thalassa's view bob on the motor's own clock (swim_phase: 0.99 Hz, 1.69 Hz in a
## sprint), as get_camera_transform adds it. The body rig takes it off its anchor (M04 swim calib): her head heaves
## with her own kick, not with a second clock (the two beat against each other: 1.69 Hz against a 1.8 Hz kick).
func get_kick_bob() -> float:
	return _bob_wave() * clampf(get_speed() / 12.0, 0.0, 1.0) * (0.095 if sprinting else 0.065) * config.sway_scale * (1.0 - clampf(ground_walk_blend, 0.0, 1.0))

## (kick clock) the view's bob rides the body's kick: the packet's wave, a little after the pelvis (exact: swim_phase)
func _bob_wave(quarter: bool = false) -> float:
	if config.thalassa_exact or not config.kick_drive: return cos(swim_phase) if quarter else sin(swim_phase)
	return kick_sum(0.35 if quarter else 0.10) * 0.6

func get_camera_transform(total_time: float = 0.0, idle_menu: bool = false) -> Dictionary:
	var p := pos
	var y := yaw
	var pt := pitch
	var r := roll
	if idle_menu:
		y = 0.22 + sin(total_time * 0.28) * 0.14
		pt = -0.14 + cos(total_time * 0.36) * 0.04
		r = sin(total_time * 0.45) * 0.014
	else:
		var sw: float = config.sway_scale
		var spd_n := clampf(get_speed() / 12.0, 0.0, 1.0)
		var idle_n := 1.0 - clampf(spd_n * 1.15, 0.0, 1.0)
		var depth: float = maxf(0.0, config.surface_y - pos.y) if config.has_surface else 12.0
		var chop := clampf(1.0 - depth / 3.5, 0.0, 1.0) if config.has_surface else 0.0
		var amp := (0.85 + chop * 0.75) * sw
		var heave := (sin(total_time * 1.12) * 0.048 + sin(total_time * 0.59 + 1.4) * 0.028) * (0.35 + 0.65 * idle_n) * amp
		var surge_r := (sin(total_time * 0.73 + 0.6) * 0.036 + cos(total_time * 0.41) * 0.020) * idle_n * amp
		var surge_f := cos(total_time * 0.52 + 2.1) * 0.026 * idle_n * amp
		var rt := right_of(y)
		var fw := forward(y, 0.0)
		var bob := _bob_wave() * spd_n * (0.095 if sprinting else 0.065) * sw     # (get_kick_bob returns this term x uw: keep the two in step)
		var gwb := clampf(ground_walk_blend, 0.0, 1.0)
		var uw := 1.0 - gwb
		var walk_bob_y := (sin(shore_bob_phase * 2.0) * 0.015 * clampf(shore_prev_speed / 2.6, 0.0, 1.0) if shore_prev_speed > 0.2 else 0.0) - shore_landing_impact * 0.055
		var walk_bob_r := cos(shore_bob_phase) * 0.008 * clampf(shore_prev_speed / 2.6, 0.0, 1.0) if shore_prev_speed > 0.2 else 0.0
		p += (rt * surge_r + fw * surge_f) * uw
		p.y += (bob + heave + plunge_dip * sw) * uw + walk_bob_y * gwb
		var idle_pitch := (sin(total_time * 0.68 + 0.9) * 0.011 + cos(total_time * 0.37) * 0.006) * (0.25 + 0.75 * idle_n) * amp * uw
		var idle_roll := (sin(total_time * 0.54 + 2.2) * 0.016 + cos(total_time * 0.89) * 0.007) * (0.25 + 0.75 * idle_n) * amp * uw
		pt = clampf(pt + _bob_wave(true) * spd_n * 0.008 * sw * uw + idle_pitch, -1.45, 1.45)
		r += idle_roll + walk_bob_r * gwb
	return {"pos": p, "yaw": y, "pitch": pt, "roll": r, "fov": fov}

## Thalassa getActorFrame: the generic frame any camera tracks (camera profile numbers kept as tuned).
func get_actor_frame(total_time: float = 0.0, idle_menu: bool = false) -> Dictionary:
	var cam := get_camera_transform(total_time, idle_menu)
	return {"id": "swimmer", "kind": "swimmer", "pos": pos, "fp_pos": cam.pos, "head_pos": pos, "vel": vel,
		"speed": get_speed(), "max_speed": config.sprint_speed, "yaw": cam.yaw, "pitch": cam.pitch, "roll": cam.roll,
		"fov": cam.fov, "radius": config.radius, "is_boosting": sprinting,
		"keep_under_surface": config.has_surface and pos.y < config.surface_y - 0.35 and ground_walk_blend < 0.20,
		"surface_ceiling_y": config.surface_y - 0.30, "floor_margin": 0.44,
		"camera_profile": {"dist": 1.38, "dist_speed_add": 0.24, "dist_boost_add": 0.14, "shoulder_x": 0.24,
			"shoulder_y": 0.11, "look_ahead": 6.2, "ots_fov": config.base_fov, "ots_fov_speed_add": 3.5,
			"fp_fov_cap": 82.0, "ots_roll_scale": 0.32, "ots_level_up": 0.85, "carve_lead_scale": 0.16,
			"head_hide_dist": 0.34}}

## M02 Swimmer locomotion, core 0.2.0: GDScript port of Gary's Thalassa v20.19 core/swimmer-physics.js
## (SwimmerLocomotion / Swimmer6DOF). Logic, tuning and behaviour are kept line for line; only the language and the
## seams changed. pos is the EYE point (as in Thalassa). Engine-agnostic: the adapter hands in an env dictionary of
## Callables (all optional, Thalassa's NULL_ENV defaults apply when missing):
##   floor_height(x, z) -> float (or -INF)      terrain_normal(x, z) -> Vector3
##   local_surface(pos) -> {enclosed: bool, surface_y: float} or {}   water_current(pos, t) -> Vector3
##   resolve_collisions(pos, vel, radius, grounded) -> {pos, vel, impact}   on_splash(pos, impact, into_water)
##   floor_under(x, z, from_y) -> float (or -INF), ceiling_height(x, z) -> float (or INF): the first surface under a height
##     and over her eye's (lever 5: the floor she sees; without them the floor plan goes by floor_height alone)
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
	# the kick (M02 kick oscillator, off when exact; see "kick oscillator" below)
	"kick_drive": true,
	"glide_c": 9.0,            # m: the glide factor while she kicks (dv/dt = -v^2 / C): a diver's is ~4 m. It sets how far her speed falls between down-kicks (the surge)
	"kick_hz": Vector2(0.62, 0.80), "kick_hz_idle": 0.45,     # Hz: the cruise's beat (slow paddle .. full stick); what the beat runs down to when she stops kicking
	"boost_hz": 1.12, "boost_amp": 0.96,     # a boost: a faster beat, the trunk's wave no bigger (swim r5: a touch smaller; swim r7: the legs kick bigger, body_rig SW_Y_LEG_BOOST / SW_BOOST_KNEE, critique r6 fault 6)
	"kick_over": Vector2(1.03, 1.0),   # the speed the wave carries her to over the mean she is asked for (cruise, boost)
	# (swim r5 / r6 / r7) letting go: she drifts on the water's drag (see "the drift" in _update_swim): speed squared over
	# drift_len(): drift_c while she lies streamlined along her travel, less as her body opens (her legs fold, her body
	# turns across her travel: the attitude block, DRIFT_LEGS / DRIFT_BROAD); nearly at rest her sculling hands still
	# her, drift_still /s below drift_still_v.y m/s. (swim r7; critique r6 fault 3: "7.5 s and 8.7 m to the float from a
	# cruise": drift_c 9 -> 2.7 m, about a child's glide with her arms at her sides, and the opened body's own drag
	# replaces round 6's drift_open, a linear drag by speed.) (swim r8; critique r7 fault 3: "letting go out of a boost
	# is a hard stop": 2.7 m is a real person's glide, but at twice a person's speed it read as brakes, -9.3 m/s2. She
	# coasts on 12.5 m streamlined now (from a boost 3.0 m/s2 at first: critique r7 check 5 holds the film camera to
	# 3 m/s2, and behind a body braking at 3.8 for half a second her head slid 35 px in 0.2 s; 10 m in this round's
	# first cut), and the brake is her opening: her legs sink across her travel as the flow lets them go (from 3.4 m/s
	# her drag is 2 x the streamlined one at once) and she rises across it, 23 x upright. Her opened body's drag is
	# 1.6 x round 7's now, so the drift's last 0.3 m/s, where her sculling hands' stilling (drift_still) takes over from
	# it, died in 1.2 s: drift_still 0.9 -> 0.6 /s gives it 2 s again, the critique r6 "no brake at the end")
	# (swim r10: drift_still 0.6 -> 0.72 /s with the settle's quicker fold, ATT_BUOY: her sculling hands still her last
	# 0.3 m/s a sixth sooner, and she is afloat 4.36 m from letting go, J71 st_float_m 4.5)
	"drift_c": 12.5, "drift_still": 0.72, "drift_still_v": Vector2(0.10, 0.40),
	"launch_below": 0.5,       # m/s: (swim r6) only under this speed does kicking begin with a push-off (a gather and one sweep); above it the kick resumes from the glide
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
const BREACH_BAND := 0.35   # m: a breach launches while her eye is under this height over the water (see _update_swim)
## (swim r11) ROOT of the entry from a jump (monkey seed 2001, 13.9 s: into the water at 8.4 m/s from the beach): the
## water did not brake a plunge, only her steering's servo and the swim's speed cap did (let go, nothing: a body upright
## and plunging feet first is streamlined to her drift, drift_c 12.5 m, 5 m/s2 at 8 m/s), and the swim did not know the
## floor under her feet. Plunging in faster than she swims (her top speed, max_spd) the water brakes the excess by its
## square (ENTRY_K: her drag over her mass, a body entering with its arms and legs out), and with a floor under her
## harder still: the excess is gone before her feet would reach it (ENTRY_FLOOR lengths in her feet's clearance)
const ENTRY_K := 1.0        # 1/m
const ENTRY_FLOOR := 3.0
# ---- kick oscillator (M02, swim round 4; BEGIN). Off when thalassa_exact. Lines elsewhere are marked "(kick oscillator)".
## ROOT (swim rounds 2 and 3 both failed on stop-go holds and a see-saw trunk): the motor emitted discrete kick
## PACKETS (n waves, then a hold) and the body rig replayed a pose curve on each packet. Between packets nothing had
## any state to move on, so the body froze (round 3 hid it under a drawn "swell"), and a packet's short per-joint lags
## rocked the trunk about the pelvis instead of carrying a wave. A swimmer's kick is not a train of events: it is an
## oscillator (a central pattern generator) that never stops while she swims, whose rate and size follow what she
## asks of it. So the motor owns one continuous phase:
##  - kick_ph (cycles) advances at kick_hz; kick_amp is the wave's size. Both follow the thrust demand through
##    critically damped springs (never a step: a boost is a faster beat, hardly a bigger one; letting go, the size
##    eases out over about a second while the phase keeps running, so the legs run down, they do not stop).
##  - the body rig draws ONE travelling wave from it, each part of the body 'lag' cycles behind the head (body_rig
##    "swim wave4"); the feet are KICK_FOOT_LAG behind.
##  - thrust comes FROM the wave: the feet's sweep (the down-kick full, the up-kick a third), by the square of the
##    wave's size and rate; drag is the water's (speed squared, config.glide_c). Her speed surges on each down-kick
##    and eases between: nothing else drives it once she is under way. Far under her top speed (leaving a hover, after
##    a bump) the old servo still pulls, so the controls answer as they did (STAND-IN, see _update_swim).
##  - the view's bob rides the same wave (get_kick_bob).
const KICK_FOOT_LAG := 0.57     # cycles: the feet's sweep trails the head's (the rig's wavelength is set from this: the ankle lies this far down the wave)
const KICK_UP_SLOW := 0.55      # (swim r5) the wave's time warp at the feet: they rise toward her back (the up-kick) over 67 % of the cycle and sweep down over 33 % (the rig warps the trunk less: body_rig SW_WARP)
const KICK_SHAPE_MEAN := 0.4521 # the mean over a cycle of v^2 (0.675 - 0.325 v / (1 + KICK_UP_SLOW)), v the feet's warped sweep rate: the thrust's shape, so its mean is 1
const KICK_PHRASE := 3.0        # cycles: the kick's phrase. Once a phrase one kick is lighter (KICK_LIGHT deep, more or less from phrase to phrase). (swim r6; critique r5 fault 6: one light kick in 5, eased over two, "is easy to miss": one in 3, a single kick, so any 4 s of a cruise shows one.) STAND-IN (critique r5: "a schedule keyed to the phase ... nothing causes it"). Root: the kick's size follows the stick, not the speed she has in hand. Owner: m02 motor. Removal: size each kick by the speed she lacks, so she eases on the kick after a strong surge.
const KICK_LIGHT := Vector2(0.45, 0.08)        # how much lighter at its lightest: 37-53 % (about a third lighter at the feet), a little different each phrase
const KICK_LIGHT_AT := Vector2(0.62, 0.20)     # of a phrase: where the light kick lies, and its half width (0.6 of a cycle each way: one kick, its neighbours hardly touched) (swim r7: 0.25 -> 0.20, the light kick measured 15.0-15.5 % under the full ones at its shallowest, one in six at 20 Hz and three at 60: it lies in one kick now, 17-22 %)
const KICK_LIGHT_SLOW := 0.10   # (swim r6) and its beat this much slower at its lightest
const KICK_PHRASE_MEAN2 := 0.8422   # the mean over time of the phrase's size squared (the thrust goes by it): the wave's mean thrust is 1 with the phrase on (in phase 1 - 2 a h + (a^2 + b^2 / 2) 0.75 h = 0.8509, a, b = KICK_LIGHT, h = KICK_LIGHT_AT.y; over time 0.8422, the light kick being slower; swim r6 0.8038 for h 0.25)
const LAUNCH_SWEEP_AT := 0.45  # s: (swim r9) leaving a hover, her first downbeat from the hip comes this long after the stick, as her arms' stroke has her moving and tipping (round 5-8 gathered the legs first, LAUNCH_GATHER 0.24-0.90 s: hips opened, knees drawn up, a kneel-lean that waited 1.1 s for the body to move, critique r8 fault 1) ...
const LAUNCH_PUSH := 0.38       # ... s: then the legs sweep into her line once (the downbeat), and with the stroke that starts her
const LAUNCH_SHARE := 0.50      # the share of the asked speed the push-off's sweep gives her (x att_along: swim r8 0.55 -> 0.75; swim r9 0.50: the sweep's push reaches her now, see the push-off's cross term)
# (swim r9: LAUNCH_ARM_SHARE, the hands' sweep's share over the gather, is the arms' stroke's now: LAUNCH_STROKE)
const AFTER_KICK := Vector2(0.51, 1.00)   # (swim r6) letting go: one fading after-kick, its size over a full kick's (the legs swing 22-27 % of a kick 0.45-1.45 s on, J71 after_kick; swim r7 0.43 -> 0.48: the trunk no longer carries the wave as her legs fold, and the legs' share measured 19-24 %; swim r9 finish 0.48 -> 0.51: the stream's hold on the let-go shin, body_rig SW_SHIN_LINE, trims the swing's top, 0.203-0.224 by tick rate (0.52 raised the trunk's rise at 20 Hz a frame sooner, J71 rise_v 2.418 over 2.4): the push-off starts on the first tick at or after the stick, so the beat's phase at a release differs by up to 0.05 cycle between 20 and 120 Hz and the fixed window catches a different part of the fading swing), for this many cycles after the release, on the beat she was kicking at (then the legs run down)
var kick_ph := 0.0              # cycles: the oscillator's phase at her head (never wrapped: only its sine is used)
var kick_hz := 0.45             # Hz now
var kick_amp := 0.0             # the wave's size now (1 = a full cruise kick)
var kick_live := false          # she is kicking her way forward this tick
var kick_lack := 0.0            # (swim r11) 0..1: kicking her way forward, the share of the asked speed she lacks (0 when not kicking): she drives (the rig keeps her legs together while she does)
var kick_bonus := 0.0           # m/s over the top speed the wave may carry her to (a boost press' burst; eases out)
var _kick_amp_x := 0.0          # the size the demand asks for (eased); kick_amp is this by the phrase
var _kick_amp_v := 0.0
var _kick_hz_v := 0.0
var _kick_amp_ref := 1.0        # the full size at the throttle she last kicked at
var _kick_hz_ref := 0.8         # (swim r6) and the beat she last kicked at
var _after_ph := -1.0           # (swim r6) the phase at which she let go (the after-kick is counted from it; -1: none)
var launch_t := -1.0            # (swim r5) s into a push-off out of a hover (-1: none)
var _phrase_off := 0.0          # (lever 5 r2) cycles: where her kick's phrase (KICK_PHRASE) is counted from (a dive's push-off starts a phrase: its first kicks are full)
var launch_tuck := 0.0          # 0..1: the legs' gather for that push-off (rounds 5-8; swim r9: none, 0: her hips drive her legs into her line, _leg_goal); the rig draws it

## (swim r5) the wave's shape in time: the angle 'th' (rad, 0 = on the body's line, rising toward her back) warped so
## that the rise is slow and the sweep down quick (critique r4: "the up-kick is visibly slower than the down-kick";
## the two halves were 18 frames each)
static func kick_warp(th: float, e: float = KICK_UP_SLOW) -> float:
	return th - e * sin(th)

## (swim r5) the kick's phrase, the size's share at phase 'ph' (cycles). ROOT of the metronome (critique r4: "one sine
## at one size for 30 seconds"; round 4's 5-6 % wander did not show): a swimmer does not kick every kick alike, she
## phrases: a few full kicks, then a lighter one in which she eases and rides. Structured (one light kick in each
## phrase of KICK_PHRASE, 26-46 % under at its lightest, the next phrase's a little different), a function of the phase alone, so it
## is the same at every tick rate.
static func kick_phrase(ph: float) -> float:
	var u := ph / KICK_PHRASE
	var k := floorf(u)
	var x := clampf((u - k - KICK_LIGHT_AT.x) / KICK_LIGHT_AT.y, -1.0, 1.0)
	return 1.0 - (KICK_LIGHT.x + KICK_LIGHT.y * sin(TAU * 0.31 * k + 1.0)) * (0.5 + 0.5 * cos(PI * x))

## a critically damped step of (x, v) toward g, half-life hl (exact for a goal that stands): returns [x, v]
static func _crit(x: float, v: float, g: float, hl: float, dt: float) -> Vector2:
	var y := 2.0 * LN2 / maxf(1e-4, hl)
	var j0 := x - g
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return Vector2(e * (j0 + j1 * dt) + g, e * (v - j1 * y * dt))

## the wave a part of the body 'lag' cycles down it is on now, -1..1 times its size (+ toward her back), 'back_s'
## seconds ago (the rig's sub-steps), a leg 'split' rad behind, its rise slowed by 'warp' (kick_warp)
func kick_wave(lag: float = 0.0, back_s: float = 0.0, split: float = 0.0, warp: float = KICK_UP_SLOW) -> float:
	return kick_amp * sin(kick_warp(TAU * (kick_ph - kick_hz * back_s - lag) - split, warp))

## how hard the feet push now, mean 1 over a cycle at full size (the down-kick's sweep ~3, the up-kick's ~1, nothing
## as they turn), by the square of the wave's size and rate over what is asked ('amp_ref', 'hz_ref')
func kick_thrust(amp_ref: float, hz_ref: float) -> float:
	var th := TAU * (kick_ph - KICK_FOOT_LAG)
	var v := cos(kick_warp(th)) * (1.0 - KICK_UP_SLOW * cos(th))     # the feet's sweep rate on the warped wave (+ rising toward her back)
	var q := clampf(kick_amp * kick_hz / maxf(1e-3, amp_ref * hz_ref), 0.0, 1.3)
	return v * v * (0.675 - 0.325 * clampf(v / (1.0 + KICK_UP_SLOW), -1.0, 1.0)) / (KICK_SHAPE_MEAN * KICK_PHRASE_MEAN2) * q * q

## (swim r5) 0..1: how far she has taken up the kick she is asked for (0 when she is not kicking her way forward). The
## rig tips her over into her travel by this, not by her speed alone: the body goes with the push-off, not after it.
func kick_intent() -> float:
	return clampf(_kick_amp_x, 0.0, 1.0) if kick_live else 0.0

## steps the oscillator; returns the thrust share for this tick (0 unless she kicks her way forward)
func _kick_step(sdt: float, want: bool, boost: bool, press: bool, throttle: float) -> float:
	var c := config
	var amp_goal := 0.0
	var hz_goal: float = c.kick_hz_idle
	var amp_ref := 1.0
	if want:
		amp_ref = lerpf(0.55, 1.0, smoothstep01(0.2, 0.9, throttle)) * (float(c.boost_amp) if boost else 1.0)
		hz_goal = float(c.boost_hz) if boost else lerpf(c.kick_hz.x, c.kick_hz.y, smoothstep01(0.35, 0.95, throttle))
		# no metronome: the beat and the size wander a few per cent, by the phase itself (deterministic, the same at any tick rate)
		amp_goal = amp_ref * (1.0 + 0.06 * sin(TAU * kick_ph * 0.2291 + 2.1))
		hz_goal *= 1.0 + 0.05 * sin(TAU * kick_ph * 0.1459 + 0.9)
		hz_goal *= 1.0 - KICK_LIGHT_SLOW * (1.0 - kick_phrase(kick_ph - _phrase_off)) / KICK_LIGHT.x     # (swim r6) the light kick is a slower one too: she eases and rides
		if press and boost:
			kick_bonus = float(c.burst_impulse) * 0.5
			# (swim r6) and the burst's signal: sprint_burst_cd is what the bubbles at her feet and the pad's rumble listen
			# for, and it was set only by the old impulse, which a forward kick no longer takes (lever 4d's oscillator):
			# a boost while kicking forward let no kick burst go (M34 bubbles B4 failed at HEAD 6142ba5)
			if sprint_burst_cd <= 0.0: sprint_burst_cd = float(c.burst_cooldown)
		_kick_amp_ref = amp_ref; _kick_hz_ref = hz_goal
		_after_ph = -1.0
	var amp_hl := 0.22 if amp_goal > _kick_amp_x else 0.40
	if not want:
		# (swim r6; critique r5 fault 2: "the kick dies within 0.7 s and the drift is a held pose") letting go the legs
		# do not just run down: the kick in hand finishes small and ONE fading after-kick follows (AFTER_KICK.x of a
		# full kick, on the beat she was kicking at), then they trail. It gives no thrust (7 % of a kick's): she is
		# riding the glide, not swimming. STAND-IN (a device, like the light kick). Root: the oscillator's size answers
		# the stick at once; nothing carries the legs' own swing on after the stick lets go (their mass, the water
		# on the trailing feet). Owner: m02 motor. Removal: give the kick's size the legs' inertia (a damped swing
		# that runs down when it is no longer driven) and drop AFTER_KICK.
		if kick_live and _kick_amp_x > 0.4 * _kick_amp_ref: _after_ph = kick_ph
		if _after_ph >= 0.0:
			var ap := kick_ph - _after_ph
			if ap < AFTER_KICK.y:
				amp_goal = AFTER_KICK.x * _kick_amp_ref * (1.0 - clampf(floor_trim, 0.0, 1.0))     # (lever 5) keeping her trim over the sand she stops her legs (no swing down to it)
				hz_goal = _kick_hz_ref
				amp_hl = 0.16
			else:
				_after_ph = -1.0
		if _after_ph < 0.0: amp_hl = 0.24
	var a := _crit(_kick_amp_x, _kick_amp_v, amp_goal, amp_hl, sdt)
	_kick_amp_x = maxf(0.0, a.x); _kick_amp_v = a.y
	kick_amp = _kick_amp_x * kick_phrase(kick_ph - _phrase_off)
	var h := _crit(kick_hz, _kick_hz_v, hz_goal, 0.25, sdt)
	kick_hz = h.x; _kick_hz_v = h.y
	kick_ph += kick_hz * sdt
	kick_bonus *= exp(-LN2 * sdt / 0.6)
	kick_live = want
	if not want:     # (swim r5) a push-off let go of: the gather eases out
		launch_t = -1.0
		_tip_t = -1.0; _tip_fin = -1.0     # (swim r8) and so does its planned tip
		launch_tuck = maxf(0.0, launch_tuck - sdt / 0.30)
	return kick_thrust(amp_ref, hz_goal) if want else 0.0
# ---- kick oscillator (END)

# ---- attitude (M02, swim round 7; her legs swim round 8; BEGIN). Off when thalassa_exact. Lines elsewhere are marked "(attitude)".
## ROOT (critique of swim round 6, section 4: "nothing drives her attitude"): the motor carried her place and speed but
## no attitude, so every large turn of her body was a rate-limited tween in the rig: SF_SETTLE_RATE pivoted her into the
## float at a constant 27 deg/s like a hinged plank and stopped her dead; SF_LAUNCH_RATE dived her off the hover at
## 143 deg/s; SF_POSE_LEAD scheduled the float's pose on that pivot. Her body's pitch is a state of the motor now, with
## the water acting on it (the rig draws her from it: body_rig att_*):
##  - inertia: att_rate, damped by the water (ATT_DAMP): more the faster she moves (the flow along a streamlined body
##    resists its turning), and in the float, where her sculling hands catch her balance (swim r9: ATT_DAMP_FLOAT)
##  - her legs (swim r8: leg_h / leg_k, her hips' and knees' bend; att_fold is the hips' over the float's). ROOT of the
##    knees folding first and lifting her feet into a 2 m/s stream as she let go (critique r7 fault 2): round 7 scheduled
##    one fold by her speed (FOLD_V, a Hill curve) and blended the legs to the float's pose on it. They are a damped
##    two-joint chain now, in her upright plane, with the forces on them: their weight in the water (net of buoyancy;
##    the shins and feet sink, the thighs' fat floats: LEG_WEIGHT), the flow across each segment (LEG_FLOW: the shins
##    thinner), her relaxed hips and knees pulling toward the neutral body posture (LEG_REST / LEG_K), and her muscle
##    when she means them somewhere (kicking she holds them in her line, pushing off she gathers and sweeps them:
##    LEG_TONE). Moving, the flow holds them in its line; slowing, their weight sinks them from the hips with the shins
##    hanging (the knees soften late, as the trunk turns up over them), and from 3.4 m/s they sag 11 deg, 21 at 2 m/s
##  - buoyancy's righting couple (ATT_BUOY): the lungs' lift at the chest against her legs' weight, always on (swim r8:
##    round 7 gated it by the scheduled fold); with her legs folded it is smaller (ATT_BUOY_FOLD: their weight nearer her
##    hips) and the float leans forward of plumb (ATT_FLOAT_LEAN and the hips' hold on the legs' weight, ATT_REACT).
##    Kicking she holds her line against it herself
##  - the stream's hold (ATT_HOLD): moving head first the flow on her trailing body lays it along her travel, by her
##    speed squared (a weathervane), less as her legs fold out of it (ATT_HOLD_FOLD: they are its tail): streamlined at
##    speed she stays on her line; slowing, her legs sink, the hold lets go and the couple turns her up (the legs lead)
##  - the kick (ATT_KICK): kicking her way forward she steers her body into the line she asks for, by how far she has
##    taken the kick up. Leaving a hover (swim r9; critique r8 fault 1: round 8 planned that tip, a smoothstep, over a
##    drawn kneeling gather) her arms' stroke starts her tip (LAUNCH_STROKE: its couple), her hips drive her legs into
##    her line, and her kick's steering comes up with her first downbeat, as firmly as she lies in her line
##    (LAUNCH_STEER)
##  - her push (att_along): her legs push along her body, and a body moving across its own line meets its breadth's
##    drag, so leaving a hover her speed comes as she tips into her line
##  - she turns about her centre of mass (swim r8, ATT_PIVOT: the motor's place is her eye; round 7 turned her about it,
##    so tipping into the push-off her hips swung back under a still head, a dip in her speed)
##  - and her drift's drag grows as she opens (DRIFT_BROAD: her body across her travel; DRIFT_LEGS: her legs across
##    it): streamlined she coasts (config drift_c), then her legs sink and she rises, and opening is what stops her.
## Units: per her rotational inertia in the water (rad/s2; the legs' per their own about the hip). Stepped in fine
## sub-steps (ATT_SUB_DT), the same at every tick rate. Every term is a force of the water or her own; there is no rate
## limit and no clamp on the pitch (the joints have soft stops: a hip opened 20 deg behind her line, a straight knee).
const ATT_FLOAT_LEAN := 0.04             # rad: folded into the float, the couple turns her this far forward of plumb (with the hips' hold, ATT_REACT, she floats ~6 deg forward)
# (swim r10; critique r9 fault 6: within 10 deg of the float at +4.4 s, afloat at +5.25 s after 4.8 m; asked +3.8 s,
# +4.5 s and 4.5 m) buoyancy's couple is front-loaded: ATT_BUOY 3.30 -> 4.0 with her legs straight (let go: pushing
# off it stays 3.30, ATT_BUOY_TIP) and ATT_BUOY_FOLD
# 0.90 -> 0.7425, so folded it is what it was (2.97 rad/s2) and only the rise's start comes sooner; the stream's hold
# goes with her legs as they fold (ATT_HOLD_FOLD 0.85 -> 0.95), and her hips' relaxed pull folds them sooner (LEG_K.x
# 18 -> 34): their drag stops her sooner. B101 20-120 Hz: within 10 deg at +3.70-3.72 s, afloat at +4.49-4.50 s,
# 4.36 m by her centre of mass, the ease 20 -> 5 deg/s over 1.24-1.27 s. Her coasts are shorter for it: let go of a
# boost her speed halves in 0.95-0.97 s (round 9: 1.13), of a cruise in 1.06-1.10 s (round 9: 1.22; the critique r9
# trades its 1.2 for the shorter drift, J71 rel_cruise_half_s 1.0)
const ATT_BUOY := 4.0                  # rad/s2: buoyancy's righting couple with her legs straight (x cos of her pitch off the float) ... (swim r9: 3.04; with the stream's hold eased, below, her rise from a glide starts within 0.2 s of letting go, critique r8 fault 6: 1.65 s)
# (swim r10) pushing off, her couple with her legs straight is round 9's: the front-loading is the let-go settle's. In
# the push-off's tip as well it changed the attitude B29's push-off reaches the cave's mouth in, and the touch reflex
# (limb_reflex.gd swim_touch, which takes its palm's normal at the palm's centre) laid her right palm across the
# mouth's rim with its edge 12 mm in the rock (J50, 30 Hz). Its fit on a curved rim is the reflex's (out of this
# round's reach): straight-leg couples of 3.6, 3.7, 3.8, 3.9 and 4.0 there flip it either way at 20 and 30 Hz.
# Folded, the couple is ATT_BUOY x ATT_BUOY_FOLD either way
const ATT_BUOY_TIP := 3.30
const ATT_BUOY_FOLD := 0.7425              # ... and its share with them folded into the float (swim r9 finish 0.85 -> 0.90, with ATT_DAMP_FLOAT: the rise's last half quicker, its peak 26 deg/s, J71 rate_peak 30, the arrival still eased; afloat 0.1 s sooner. 0.92 with LEG_K 18 laid her right hand's fingertips into the rock for 2 ticks at 30 Hz as she touched the cave's mouth, stress B29 J50)
const ATT_HOLD := 4.5                    # rad/s2 per (m/s)2: the stream's hold on her line (x the flow along her body squared x sin of her pitch off her travel) ... (swim r9: 8.0 held her streamlined until she had all but stopped; the flow's damping, ATT_DAMP.y, still keeps the rise slow while she moves fast)
const ATT_HOLD_FOLD := 0.95              # ... less this share of it with her legs folded (swim r9: 0.655; her legs are its tail)
const ATT_DAMP := Vector2(2.05, 3.01)    # 1/s: the water's damping of her turning: in still water, and per m/s of flow along her body
const ATT_DAMP_FOLD := 1.0              # (swim r10) the flow's damping of her turning (ATT_DAMP.y) loses this share as her legs fold: like the stream's hold, it is mostly her legs', its tail (ATT_HOLD_FOLD)
const ATT_DAMP_FLOAT := 1.22            # 1/s: (swim r9; r9 finish 1.1 -> 1.22 with ATT_BUOY_FOLD: the arrival eases from 20 to 5 deg/s over 1.6-1.8 s, J71 st_ease_s 1.5) ... and more as she folds into the float (x her fold squared): her hands come up into their scull and catch her balance, her limbs spread (round 8 arrived at 0.64 of critical, 20 to 5 deg/s in 1.08 s and 3.2 deg past the float, critique r8 fault 6: 1.5 s and 1.5 deg asked). Not pushing off (her hands stroke) nor kicking
const ATT_LET_S := 0.25                  # s: (swim r10) letting go, her hold on her line (her kick's steering, which buoyancy's couple waits on) eases out over this, as her last kick finishes
const SETTLE_KNEE := Vector3(0.15, 0.12, 0.0)   # (swim r10) let go, as her hips fold she keeps her knees long, a pike: how far under her hips' bend she means them (rad) and how firmly (x LEG_TONE) ...
const SETTLE_KNEE_UP := Vector2(0.70, 1.05)     # ... given up as her pitch rises over this (rad: the float's legs are relaxed)
const ATT_KICK := 2.12                   # rad/s: kicking, she steers into her line, critically damped at this rate (the water's own damping counted)
const ATT_KICK_ERR := PI * 0.5            # rad: (lever 5) ... her steering's torque grows with her pitch off her line up to a right angle off it, no further (her kick's strength: a dive from an upright hover turns her 130 deg, and steered by the whole angle she tipped at 70 deg/s)
const ATT_REACT := 0.05                  # her legs' inertia over her body's: her hips' torque on them turns her trunk the other way
const ATT_PIVOT := 0.45                  # m: her eye ahead of her centre of mass along her body (she turns about the centre)
const ATT_ALONG_BROAD := 2.8             # her push's share across her line (att_along: a body pushed off its line meets its breadth)
const DRIFT_BROAD := 27.75               # drifting, her drag x (1 + this sin2 of her body off her travel + ...: upright she is 4 x her breadth and twice as bluff; swim r8: x 1.25 with drift_c 10 -> 12.5, so that the opened body's drag (drift_c / (1 + this)) stays what it was and only the streamlined coast is longer)
const DRIFT_LEGS := 11.2                 # ... + this x her legs' breadth across her travel, 0 in line .. 1 broadside; swim r8: 8.75 with drift_c 10, as DRIFT_BROAD)
const ATT_SUB_DT := 1.0 / 240.0          # s: the attitude's sub-step
const SWIM_SUB_DT := 1.0 / 240.0         # s: (swim r10) the open-water swim's sub-step (speed, kick, attitude, place: _update_swim)
const LEG_LEN := Vector3(0.345, 0.335, 0.10)     # m: her thigh, shin and foot (the flow's levers)
const LEG_HIP := 0.08                    # m: her hip joints behind her centre of mass along her body
const LEG_REST := Vector2(1.0, 1.1)      # rad: where her relaxed hips and knees pull (with her legs' weight the float holds them at 44 and 41 deg)
const LEG_K := Vector2(34.0, 1.5)        # 1/s2 per rad: those relaxed pulls (swim r9 finish: hips 15.94 -> 18.0: let go, her legs fold a little sooner as the stream lets them go, their drag stops her sooner and she is afloat 4.94-4.97 m from the release by her centre of mass, J71 st_float_m 5; 5.00-5.05 at 15.94)
const LEG_C := Vector2(3.0, 3.0)         # 1/s: the joints' own damping
const LEG_WEIGHT := Vector3(31.88, 0.3, 1.5)     # 1/s2 per m: her legs' weight in the water, x this along the thigh, x this along the shin and foot
const LEG_FLOW := Vector3(100.56, 100.56, 0.5)   # per m2: the flow's push across a leg (crossflow x |flow across|, slender x |flow along|), x this on the shin
const LEG_SHIN_I := 0.25                 # the shin's inertia about the knee over the leg's about the hip
const LEG_TONE := Vector2(400.0, 40.0)   # 1/s2, 1/s: meaning them somewhere (kicking, pushing off) she holds her legs there (muscle, per rad and rad/s; their relaxed pull gives way to it)
const LEG_FOLD_H := 0.75                 # rad: the float's hips: att_fold is her hips' bend over this
const LEG_KICK := Vector2(0.0, 0.05)     # rad: kicking she holds them in her line (the rig draws the wave on it)
# (swim r9) ROOT of the push-off's drawn gather and planned tip (critique r8 fault 1 and its next lever: "voluntary
# motion as forces on the same bodies"): round 8 tipped her along a planned smoothstep (LAUNCH_TIP_S, tracked at
# LAUNCH_TIP_K) and drew a gather (LAUNCH_HIP opened her hips while LAUNCH_KNEE drew her knees up: a kneel on a ramp).
# Now her arms' stroke reacts against the water (LAUNCH_STROKE: a forward couple about her centre while her hands pull
# back, and a push) and starts the tip; her hips drive her legs into her line (LEG_TONE toward it, in over LAUNCH_HIP_S)
# with her knees given to the chain (LAUNCH_KNEE_SHARE of the hold: they follow the thigh, straightened by its swing
# and the flow); her kick's steering comes up with her first downbeat and carries her on into her line (ATT_KICK), as
# firmly as her body lies in it (LAUNCH_STEER); her speed comes as she lies in it (att_along, LAUNCH_SERVO_LINE), so
# the stream's hold (ATT_HOLD) does not slap her prone. Measured (B101, 60 Hz): 10 -> 80 deg in 1.48 s, peak 55 deg/s,
# no dip under 75 % of it, her centre at 0.3 m/s 0.47 s after the stick, knees 18 deg at most while she tips
const LAUNCH_STROKE := Vector3(0.80, 0.90, 0.12)   # her arms' stroke leaving a hover: s it lasts (the rig's pull back, body_rig PO_PULL_S, on the same clock), rad/s of forward turn its couple gives her over it (a hump), and the share of the asked speed its push gives her
const LAUNCH_HIP_S := 0.30               # s: her hips' drive into her line comes in over this
const LAUNCH_KNEE_SHARE := 0.45          # her knees' share of her hold while her hips drive (the rest is the chain's: the thigh's swing and the flow straighten them)
# (swim r10: LAUNCH_STEER.y 0.55 -> 0.65. With round 10's settle and arms, at 0.55 the push-off's rotation kept 69-73 %
# of its time above 70 % of its peak rate (po_rate_share, gate 0.70: a dip as the first downbeat ended, 20-120 Hz), at
# 0.65 79-81 %, one hump)
const LAUNCH_STEER := Vector2(0.10, 0.65)   # her kick's steering pushing off: s after the stick it starts to come in (in full as the first downbeat ends), and its share while her body lies across her line (growing to full as she lies in it, att_along: her kick pushes along her body)
const LAUNCH_SERVO_LINE := 4.0           # pushing off, the catch-up servo (a STAND-IN, below) pulls by her line's share (att_along) to this power: her speed waits on her lying in her line (swim r10: kept, see the servo)
var att_pitch := PI * 0.5 - ATT_FLOAT_LEAN    # rad: her body's pitch (as body_rig's body_pitch: 0 level along her heading, + head up, PI/2 plumb)
var att_rate := 0.0                      # rad/s
var att_fold := 1.0                      # 0 legs in the stream's line .. 1 folded into the float (leg_h / LEG_FOLD_H)
var leg_h := LEG_FOLD_H                  # rad: her hips' bend (+ thighs toward her belly)
var leg_k := 0.72                        # rad: her knees' bend (+ shins toward her back)
var _leg_hv := 0.0
var _leg_kv := 0.0
var att_live := 0.0                      # 0..1: her attitude is the motor's (open water, swimming: 1; standing on the shore, in the air: 0)
var att_pivot_w := 0.0                   # 0..1: she turns about her centre of mass (open water; off the sand and the surface the rig levels her)
var _tip_t := -1.0                       # s into the push-off's tip (-1: none; swim r9: its clock only, there is no plan)
var _tip_from := 0.0                     # rad: her pitch when it began
var _tip_goal := 0.0                     # rad: the line she asked for then
var _tip_fin := -1.0                     # (r3c) s since the tip ended on its own (-1: none): its published progress eases on to 1 over TIP_FIN_T
var _tip_fin_rem := 0.0                  # rad: (r3c) the turn it had left then, toward its line (signed as its turn)
var _tip_fin_d := 0.0                    # rad: (r3c) and its whole turn
const TIP_FIN_T := 0.25                  # s (r3c, B91d: a small tip, kneel 0.12 rad to level, ended on its clock at progress 0.91; the rig's
                                         # tip_progress readers stepped with it, the left hand 14.8 m/s against the pelvis at 120 Hz.
                                         # The motor's tip still ends where it did: only what it publishes eases on)
var _leg_knee_w := 1.0                   # (swim r9) her knees' share of her hold on her legs (LAUNCH_KNEE_SHARE while her hips drive)
var _k_line := 0.0                       # (swim r10) 0..1: her hold on her line (her kick's steering; let go, it eases out over ATT_LET_S)
var _pike_k := 0.0                       # (swim r10) 0..1: let go, how firmly she keeps her knees long as her hips fold (SETTLE_KNEE)
var _leg_hold := 0.0                     # 0..1: how firmly she holds her legs in her kicking line (the kick's tone; 0 pushing off)

## rad/s: how fast her pitch changes now: what the rig's pitch spring is fed as its target's speed (body_rig, swim r7)
func att_pitch_rate() -> float:
	return att_rate

## the float's pitch (rad) for a fold f: plumb, leaning forward as the legs fold
static func att_float_pitch(f: float) -> float:
	return PI * 0.5 - ATT_FLOAT_LEAN * f

static func _wx(w: float, r: Vector2) -> Vector2:
	return Vector2(-w * r.y, w * r.x)

static func _cross2(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x

## where she means her legs (x hip, y knee, rad) and how firmly (z, 0 relaxed .. 1): 'k_att' how far she has taken the
## kick up. Pushing off (launch_t) her hips drive them into her line, her knees given to the chain (swim r9:
## LAUNCH_HIP_S, LAUNCH_KNEE_SHARE); kicking she holds them in it (LEG_KICK); let go they are relaxed
func _leg_goal(k_att: float) -> Vector3:
	_leg_knee_w = 1.0
	if _dive_po and _tip_t >= 0.0:
		# (lever 5 r2) a dive's push-off: she keeps her hips folded and folds them further (DIVE_PIKE: her trunk tips down
		# over her thighs, the jackknife, and her toes sweep toward her belly: her first downbeat), then as her body comes
		# round (DIVE_EXT, how far she has turned) she drives her legs up behind her into her line
		var ex := smoothstep01(DIVE_EXT.x, DIVE_EXT.y, _tip_from - att_pitch)
		return Vector3(lerpf(DIVE_PIKE.x, LEG_KICK.x, ex), lerpf(DIVE_PIKE.y, LEG_KICK.y, ex), 1.0)
	if launch_t >= 0.0:
		# (swim r9) her hips drive her legs into her line, in over LAUNCH_HIP_S; her knees follow through the chain
		var kw := smoothstep01(LAUNCH_SWEEP_AT, LAUNCH_SWEEP_AT + LAUNCH_PUSH, launch_t)
		_leg_knee_w = lerpf(LAUNCH_KNEE_SHARE, 1.0, kw)
		return Vector3(LEG_KICK.x, LEG_KICK.y, maxf(k_att, smoothstep01(0.0, LAUNCH_HIP_S, launch_t)))
	return Vector3(LEG_KICK.x, LEG_KICK.y, k_att)

## steps her attitude and her legs over sdt (see the block's notes). 'kick' 0..1: how far she has taken up the kick she
## asks for; 'goal' rad: the pitch of the line she asks for; 'water' false in the air (no buoyancy, no flow: she keeps
## her turn); 'lg' her legs' goal (_leg_goal)
func _att_step(sdt: float, kick: float, goal: float, water: bool, lg: Vector3 = Vector3.ZERO, lg_v: Vector2 = Vector2.ZERO) -> void:
	var spd := vel.length()
	var trav := _att_trav()
	# m/s: the flow along her body, head first. Taken in the upright plane of her travel: the rig draws her heading after
	# the view's (body_yaw), and a turn of the view is not her body laid across the water; moving backward against her
	# heading (backing up) the flow is not head first
	var hf := _att_head_first()
	var v_ax := spd * maxf(0.0, cos(att_pitch - trav)) * hf
	var vv := Vector2(cos(trav), sin(trav)) * (spd * hf)     # her travel in that plane (x along her heading, y up)
	var n := maxi(1, ceili(sdt / ATT_SUB_DT - 1e-6))
	var h := sdt / float(n)
	var c_w := ATT_DAMP.x + ATT_DAMP.y * v_ax
	# (swim r9) her arms' stroke leaving a hover: its couple about her centre turns her forward (a hump over the stroke,
	# LAUNCH_STROKE.y rad/s in all), and while she strokes she holds her line against buoyancy's couple herself
	var stroke := 0.0
	var stroke_w := 0.0
	if _tip_t >= 0.0 and water and _tip_t < LAUNCH_STROKE.x:
		var su := _tip_t / LAUNCH_STROKE.x
		stroke = LAUNCH_STROKE.y * 6.0 * su * (1.0 - su) / LAUNCH_STROKE.x
		stroke_w = sin(PI * su)
	var ls := LEG_LEN.y + LEG_LEN.z
	for i in n:
		var acc := 0.0
		if not water:
			acc -= ATT_DAMP.x * att_rate     # (in the air no water turns her; the still water's damping keeps a turn from running on)
			att_rate += acc * h
			att_pitch += att_rate * h
			_leg_hv *= exp(-LEG_C.x * h); _leg_kv *= exp(-LEG_C.y * h)
			leg_h += _leg_hv * h; leg_k += _leg_kv * h
			continue
		var th := att_pitch
		var om := att_rate
		var ax := Vector2(cos(th), sin(th))
		var pt := th + PI + leg_h
		var ps := pt - leg_k
		var et := Vector2(cos(pt), sin(pt))
		var es := Vector2(cos(ps), sin(ps))
		var nt := Vector2(-et.y, et.x)
		var ns := Vector2(-es.y, es.x)
		var rh := -LEG_HIP * ax
		var knee := rh + et * LEG_LEN.x
		var tau_h := 0.0
		var tau_k := 0.0
		var wt_h := 0.0     # (the weight's share: holding her legs she carries it)
		var wt_k := 0.0
		for b in [0.25, 0.75]:     # the thigh, two samples
			var p: Vector2 = rh + et * (LEG_LEN.x * b)
			var w: Vector2 = -(vv + _wx(om, p) + _wx(_leg_hv, p - rh))     # the water past it
			var wn := w.dot(nt)
			var f := (LEG_FLOW.x * absf(wn) + LEG_FLOW.y * absf(w.dot(et))) * wn * (LEG_LEN.x * 0.5)
			var gv := Vector2(0.0, -LEG_WEIGHT.x * LEG_WEIGHT.y * LEG_LEN.x * 0.5)
			tau_h += _cross2(p - rh, nt * f + gv)
			wt_h += _cross2(p - rh, gv)
		for b in [0.25, 0.75]:     # the shin and foot
			var p: Vector2 = knee + es * (ls * b)
			var w: Vector2 = -(vv + _wx(om, p) + _wx(_leg_hv, p - rh) - _wx(_leg_kv, p - knee))
			var wn := w.dot(ns)
			var f := (LEG_FLOW.x * absf(wn) + LEG_FLOW.y * absf(w.dot(es))) * LEG_FLOW.z * wn * (ls * 0.5)
			var gv := Vector2(0.0, -LEG_WEIGHT.x * LEG_WEIGHT.z * ls * 0.5)
			var fv: Vector2 = ns * f + gv
			tau_h += _cross2(p - rh, fv)
			tau_k += _cross2(p - knee, fv)
			wt_h += _cross2(p - rh, gv)
			wt_k += _cross2(p - knee, gv)
		# the joints: relaxed pulls, damping, soft stops, her muscle
		var relax := 1.0 - clampf(lg.z, 0.0, 1.0)
		var jh := LEG_K.x * (LEG_REST.x - leg_h) * relax - LEG_C.x * _leg_hv
		var jk := LEG_K.y * (LEG_REST.y - leg_k) * relax - LEG_C.y * _leg_kv
		if leg_k < 0.0: jk += -400.0 * leg_k - 30.0 * minf(0.0, _leg_kv)
		if leg_h < -0.35: jh += -400.0 * (leg_h + 0.35) - 30.0 * minf(0.0, _leg_hv)
		if lg.z > 0.0:
			jh += lg.z * (LEG_TONE.x * (lg.x - leg_h) - LEG_TONE.y * (_leg_hv - lg_v.x) - wt_h)     # (r3b: lg_v, the goal's own planned motion: the settle's)
			jk += lg.z * _leg_knee_w * (LEG_TONE.x * (lg.y - leg_k) - LEG_TONE.y * (_leg_kv - lg_v.y) + wt_k)
		if _pike_k > 0.0:     # (swim r10) let go, her knees kept long under her folding hips (SETTLE_KNEE): the hips lead
			jk += _pike_k * (LEG_TONE.x * (maxf(LEG_KICK.y, leg_h - SETTLE_KNEE.x) - leg_k) - LEG_TONE.y * _leg_kv + wt_k)
		# the trunk
		var fold := clampf(leg_h / LEG_FOLD_H, 0.0, 1.0)
		var cw := c_w - ATT_DAMP.y * v_ax * ATT_DAMP_FOLD * fold + (0.0 if _tip_t >= 0.0 else ATT_DAMP_FLOAT * fold * fold * (1.0 - kick))     # (swim r9) her balance in the float (swim r10: the flow's damping eases as her legs fold out of its line, ATT_DAMP_FOLD)
		var bu: float = ATT_BUOY_TIP if (launch_t >= 0.0 or _tip_t >= 0.0) else ATT_BUOY     # (swim r10) pushing off, round 9's couple (ATT_BUOY_TIP)
		acc += bu * (1.0 - (1.0 - ATT_BUOY_FOLD * ATT_BUOY / bu) * fold) * cos(th + ATT_FLOAT_LEAN * fold) * (1.0 - maxf(kick, stroke_w))
		acc -= ATT_HOLD * (1.0 - ATT_HOLD_FOLD * fold) * v_ax * v_ax * sin(th - trav)
		acc -= cw * om
		if kick > 0.0:     # (the water's own damping counts toward the steering's: she adds only what it lacks)
			acc += kick * (ATT_KICK * ATT_KICK * clampf(wrapf(goal - th, -PI, PI), -ATT_KICK_ERR, ATT_KICK_ERR) - maxf(0.0, 2.0 * ATT_KICK - cw) * om)
		if rest_ready > 0.0:     # (lever 5 r3) kneeling, her knees on the sand give her a base: she sets her trunk over it by her hips (KNEEL_ATT_W, critically damped; r3b: readying too, so she is at the kneel's pitch before her knees meet the sand)
			acc += rest_ready * (KNEEL_ATT_W * KNEEL_ATT_W * wrapf(goal - th, -PI, PI) - 2.0 * KNEEL_ATT_W * om)
		acc -= ATT_REACT * (jh + lg.z * wt_h)     # (carrying her legs' weight is part of holding her line against the couple, above)
		acc -= stroke     # (swim r9) her arms' stroke turns her forward
		# the legs' turning (per the leg's inertia; the trunk's own turning drags only through the joints, and the knee,
		# moving with the thigh, carries the shin)
		var phit := tau_h + jh
		var phis := (tau_k - jk) / LEG_SHIN_I + phit * cos(leg_k)
		att_rate += acc * h
		att_pitch += att_rate * h
		_leg_hv += (phit - acc) * h
		leg_h += _leg_hv * h
		_leg_kv += (phit - phis) * h
		leg_k += _leg_kv * h
	att_fold = clampf(leg_h / LEG_FOLD_H, 0.0, 1.2)

## (lever 5 r2) she is pushing off: the push-off's sweep (launch_t), or a dive's push-off until she lies in her line (its
## pike and its legs' drive into her line run on past the sweep: her legs are the chain's, not her kick's hold)
func pushing_off() -> bool:
	return launch_t >= 0.0 or (_dive_po and _tip_t >= 0.0)

## (lever 5 r2) rad, + toward the dive: in a dive's push-off, how far her body has still to turn to lie in the dive she
## asks for (0 otherwise): her head leads the turn by it (body_rig)
func dive_turn_left() -> float:
	if not (_dive_po and _tip_t >= 0.0): return 0.0
	return maxf(0.0, att_pitch - _tip_goal)

## 0..1: how far through the push-off's tip she is (its share of the turn from where she floated to the line she asked
## for; 1 when there is none). Swim r9: measured, not planned
func tip_progress(min_span := 0.0) -> float:
	# (r3c) min_span: the share counted over at least this many rad (the turn left over it), so a reader that eases over its
	# last share does not race through it on a small tip (B91c/d: kneel 0.12 rad to level, the last 16 % in 0.05 s)
	if _tip_t < 0.0:
		# (r3c) ended on its own short of 1: eased on to 1 over TIP_FIN_T, so nothing that reads it steps as it ends
		if _tip_fin < 0.0 or absf(_tip_fin_d) < 1e-3: return 1.0
		var pe := clampf(1.0 - _tip_fin_rem / maxf(absf(_tip_fin_d), min_span), 0.0, 1.0)
		return lerpf(pe, 1.0, smoothstep01(0.0, TIP_FIN_T, _tip_fin))
	var d := wrapf(_tip_goal - _tip_from, -PI, PI)
	if absf(d) < 1e-3: return 1.0
	var span := maxf(absf(d), min_span)
	return clampf(1.0 - wrapf(_tip_goal - att_pitch, -PI, PI) * signf(d) / span, 0.0, 1.0)

## s into the push-off's tip (-1: none): the rig's arms pull back on it and ride the tip (body_rig, swim r8)
func tip_time() -> float:
	return _tip_t

## (lever 5 r2) steps her legs' trim fold (trim_fold, TRIM_FOLD_*) and her fins' flicks (FIN_*) over h; 'w_t' her trim
func _trim_fold_step(h: float, w_t: float) -> void:
	var spd := vel.length()
	if w_t <= 1e-4 or spd > TRIM_FOLD_V.y: _fold_t = -1.0
	elif _fold_t < 0.0 and spd < TRIM_FOLD_V.x:
		_fold_t = 0.0
		_fold_lead = -1.0 if sin(TAU * kick_ph) >= 0.0 else 1.0     # (by her kick's phase as she slows: the leg then on its upbeat)
	elif _fold_t >= 0.0: _fold_t += h
	if _refold_t > 0.0: _fold_t = -1.0     # (r3b) settling and a while after (REST_REFOLD) her legs are not the trim's fold: risen out of it, they stay long behind her
	var g := Vector2(
		1.0 if (_fold_t >= 0.0 and _fold_t >= (0.0 if _fold_lead < 0.0 else TRIM_FOLD_LAG)) else 0.0,
		1.0 if (_fold_t >= 0.0 and _fold_t >= (0.0 if _fold_lead > 0.0 else TRIM_FOLD_LAG)) else 0.0) * clampf(w_t, 0.0, 1.0)
	_trim_fold_v += (TRIM_FOLD_W * TRIM_FOLD_W * (g - trim_fold) - 2.0 * TRIM_FOLD_W * _trim_fold_v) * h
	trim_fold += _trim_fold_v * h
	_trim_leg_w = clampf(0.5 * (trim_fold.x + trim_fold.y), 0.0, 1.0)
	# the fins: once she lies in her trim, slow
	if _fin_t >= 0.0:
		_fin_t += h
		if _fin_t >= FIN_FLICK.y: _fin_t = -1.0; _fin_side = -_fin_side
	elif _trim_leg_w > 0.85:
		_fin_next -= h
		if _fin_next <= 0.0:
			_fin_t = 0.0
			_fin_seed = (_fin_seed * 1103515245 + 12345) % 2147483648
			_fin_next = lerpf(FIN_GAP.x, FIN_GAP.y, float(_fin_seed % 10007) / 10006.0)

## rad: her leg 'side' (-1 left, +1 right)'s knee off the chain's (+ bent): her legs' own folds into trim about their
## mean (the chain's, _trim_leg_w), laid on by the rig with leg_sag
func leg_knee_side(side: float) -> float:
	var f := trim_fold.x if side < 0.0 else trim_fold.y
	var k := (f - _trim_leg_w) * (TRIM_LEGS.y - LEG_KICK.y) * clampf(floor_trim, 0.0, 1.0)
	return k * (1.0 - _leg_hold) * (1.0 - rest_legs)     # (lever 5 r3: kneeling, her legs are the kneel's; r3b: readying too)

## rad: her foot 'side''s fin flick at the ankle (+ toward flexed: lying in trim her foot rests pointed, at its stop), one at a time (FIN_*): her knees bent 80 deg in
## trim, her shins stand up behind her and her fins lie back level; a flick of the ankle sweeps the fin up and down
## across her line (one of the knee swept the toe along it, 1 cm across)
func fin_flick(side: float) -> float:
	if _fin_t < 0.0 or side != _fin_side: return 0.0
	return FIN_FLICK.x * 0.5 * (1.0 - cos(TAU * _fin_t / FIN_FLICK.y)) * clampf(floor_trim, 0.0, 1.0) * (1.0 - rest_legs)     # (lever 5 r3: kneeling, her feet lie still behind her; r3b: readying too)

## rad: her legs' sag off her kicking line (x hips, y knees), as far as she has let them go: kicking, the rig's wave is
## her legs (she holds them in her line, LEG_KICK; what the flow still bends them by is not drawn); let go, or pushing
## off, they are the chain's (the rig lays this on the wave)
func leg_sag() -> Vector2:
	return Vector2(leg_h - LEG_KICK.x, leg_k - LEG_KICK.y) * (1.0 - _leg_hold)

## 0..1: the share of her push that carries her along the line 'dir' she asks for. Her legs push along her body (from
## an upright float a sweep pushes her up more than forward: the share is the cosine of her body off the line), and a
## body moving off its own line meets the drag of its breadth (ATT_ALONG_BROAD), so leaving a hover her speed comes as
## she tips into her line. (Critique r6, check 5; round 7's first motor attitude pitched the push-off at 163 deg/s: the
## push carried her to 2-4 m/s while her body still stood upright, and the stream then slapped her prone)
func att_along(dir: Vector3) -> float:
	var off := att_pitch - asin(clampf(dir.y, -1.0, 1.0))
	var s2 := sin(off)
	return maxf(0.0, cos(off)) / (1.0 + ATT_ALONG_BROAD * s2 * s2)

## rad: her travel's pitch (her attitude when she hardly moves)
func _att_trav() -> float:
	var spd := vel.length()
	return asin(clampf(vel.y / spd, -1.0, 1.0)) if spd > 1e-3 else att_pitch

## 0..1: she moves head first (1), not backing up against her heading (0)
func _att_head_first() -> float:
	var vh := Vector2(vel.x, vel.z)
	if vh.length() < 0.05: return 1.0
	var fh := forward(att_yaw, 0.0)     # (swim r9: her body's heading, not the view's)
	return smoothstep01(-0.3, 0.3, vh.normalized().dot(Vector2(fh.x, fh.z)))

## 1/s: what slows her drift besides speed squared over drift_c: nearly at rest her sculling hands still her
func drift_rate(v: float) -> float:
	var c := config
	return float(c.drift_still) * (1.0 - smoothstep01(c.drift_still_v.x, c.drift_still_v.y, v))

## 0 .. 1: her legs' breadth across her travel (her thighs' and shins' sines off it, by their lengths)
func legs_broadside() -> float:
	var trav := _att_trav()
	var pt := att_pitch + PI + leg_h
	var ps := pt - leg_k
	var ls := LEG_LEN.y + LEG_LEN.z
	return (LEG_LEN.x * absf(sin(pt - trav)) + ls * absf(sin(ps - trav))) / (LEG_LEN.x + ls)

## drifting, her speed-squared drag's length (m): drift_c streamlined, less as her body turns across her travel and
## her legs sink across it (DRIFT_BROAD, DRIFT_LEGS)
func drift_len() -> float:
	var s2 := sin(att_pitch - _att_trav())     # her body across her travel, in its upright plane (see _att_step)
	return float(config.drift_c) / (1.0 + DRIFT_BROAD * s2 * s2 + DRIFT_LEGS * legs_broadside())

# ---- (swim r9) her heading and her bank (BEGIN). Off when thalassa_exact.
## ROOT of the turn running on after letting go (critique r8 fault 3: let go mid-turn she held 36 deg of bank and kept
## carving at 35-38 deg/s for 1.5 s, 66 deg more heading, then rolled level at up to 39 deg/s): her body's heading was
## the VIEW's (body_rig followed swimmer.yaw, which is the camera's) and her bank the view's turn rate, so a view still
## turning carried her round with the stick let go. Her heading and her bank are the motor's state now, the water acting
## on them; steering is her own torque, the input the stick gives, and it is gone when the stick is:
##  - her heading (att_yaw): steering, she turns her body toward the heading she asks (the view's), critically damped
##    at ATT_YAW_K with the view's turn fed forward; let go, her turning eases out under the water's damping
##    (ATT_YAW_DAMP: half her turn's rate gone in 0.2 s. Her pitch's damping, 12 /s at a cruise, stopped a 36 deg/s
##    turn in 0.1 s, and the body's curve into the turn, which follows the turn's rate, snapped straight with it: a
##    60 deg/s swing of her line in the first 0.15 s)
##  - her bank (att_roll): steering, she leans into her own turn (its sideways pull, growing with her speed: ATT_BANK,
##    round 6's bank in the rig), critically damped at ATT_BANK_K; let go, buoyancy's couple rights her (her lungs over
##    her spine) against the water's damping of a roll (ATT_ROLL, critically damped at 2.1 rad/s: from 36 deg level in
##    about 1.5 s, at most 26 deg/s)
const ATT_YAW_K := 6.0                       # rad/s: steering, her heading follows the view's critically damped (its turn fed forward)
const ATT_YAW_DAMP := 4.5                    # 1/s: let go, the water's damping of her turning (art-directed: an easing, not a stop; the critique's exit asks the rate halved within 0.5 s and 25 deg at most after letting go; 3.5 halved it in 0.27-0.53 s by the kick's phase as she let go, its wave through the bank)
const ATT_BANK := Vector3(0.06, 2.10, 0.80)  # rad of bank per rad/s of her turn: at rest .. streaming (by her speed: (v - 0.3) / 4.4); the most
const ATT_BANK_K := 4.0                      # rad/s: steering, her bank comes out of a lean critically damped at this rate (her turn easing)
const ATT_BANK_IN := 2.0                     # rad/s: (swim r10) ... and leans into her turn at this one (the critique's entry: 40 deg/s at most, 0 -> 25 deg over 0.7 s or more)
## (swim r11; critique r10 fault 2: "the heading leads the bank (a flat skid, then the lean)": she turned 19 deg of
## heading before 15 deg of bank, the bank's half-way point 0.65 s after the heading rate's) ROOT: the bank's goal was
## her achieved turn (-att_yaw_rate x ATT_BANK), so it could only follow her heading, and her heading followed the view
## on its own servo, whatever her bank. A swimmer at speed turns by banking: she rolls toward the turn she means and
## the bank's lift turns her. Steering, she asks for a turn (her intent: the view's turn fed forward, and her closing on
## the view's heading); her bank goes for the bank that turn needs (ATT_BANK), and her heading turns at that rate only
## as far as her bank holds it: at speed its authority builds with her bank (ATT_TURN_BANK); near rest she pivots on
## her hands and hips unbanked, at full authority, as before (ATT_TURN_FREE). Let go, nothing here changes (the water's
## damping, buoyancy's righting)
const ATT_TURN_BANK := Vector2(0.20, 0.50)   # her heading's authority at speed: unbanked .. full once her bank is this share of the bank her intended turn needs (x: 0.15-0.20 meet the entry's checks alike; at 0.15 B29's approach to the cave mouth set her right palm's edge 12 mm into the rim at 20 and 30 Hz, J50: the touch reflex's one-plane fit at a rim, limb_reflex.gd, round 10's open fault)
const ATT_TURN_FREE := 0.45                  # her speed's share (as ATT_BANK's, (v - 0.3) / 4.4) by which her turn is the bank's alone; under it she also pivots unbanked
const ATT_TURN_CATCH := 0.5                  # rad/s per rad: at speed, how fast she means to close on the view's heading (at rest ATT_YAW_K / 2, the servo's own)
const ATT_ROLL := Vector2(4.4, 4.2)          # let go: buoyancy's righting of a bank (1/s2 per rad of sin) and the water's damping of it (1/s)
var att_yaw := 0.12                          # rad: her body's heading (as yaw: 0 looks down -z)
var att_yaw_rate := 0.0                      # rad/s
var att_roll := 0.0                          # rad: her bank (as body_rig's body_roll)
var att_roll_rate := 0.0                     # rad/s
var att_roll_acc := 0.0                      # rad/s2: its last change of rate (the rig's roll spring is fed it)
var att_steer := 0.0                         # 0..1: she steers (the stick held, in the water)
var att_turn_auth := 1.0                     # (swim r11) 0..1: how far her bank holds the turn she means (her heading's and her travel's authority to turn; 1 at rest and when not steering)
var _view_rate := 0.0                        # rad/s: the view's turn, eased (what her steering feeds forward)
var _view_yaw0 := NAN

## steps her heading and bank over sdt: 'steer' 0..1 she steers toward the view's heading 'view_yaw' (turning at
## 'view_rate'); 'water' false in the air (no buoyancy: her bank keeps only the still water's damping)
func _att_turn_step(sdt: float, steer: float, view_yaw: float, view_rate: float, water: bool) -> void:
	var c_w := ATT_YAW_DAMP if water else ATT_DAMP.x
	var fh := forward(att_yaw, 0.0)
	var share := clampf((Vector2(vel.x, vel.z).dot(Vector2(fh.x, fh.z)) - 0.30) / 4.4, 0.0, 1.0)
	var gain := lerpf(ATT_BANK.x, ATT_BANK.y, share)
	var n := maxi(1, ceili(sdt / ATT_SUB_DT - 1e-6))
	var h := sdt / float(n)
	var rr0 := att_roll_rate
	# (swim r11) at speed her turn is her bank's (see ATT_TURN_BANK): her unbanked share, and how fast she closes on the view
	var free := 1.0 - smoothstep01(0.0, ATT_TURN_FREE, share)
	var kc := lerpf(ATT_TURN_CATCH, 0.5 * ATT_YAW_K, free)
	att_turn_auth = 1.0
	for i in n:
		# the view's heading at this sub-step's end (swim r10: view_yaw is its value at the step's start, and it turns at
		# view_rate through the step; round 9 took it as the step's end, a tick late, so her heading's goal lagged by a tick)
		var vy := view_yaw + view_rate * h * float(i + 1)
		# (swim r11) the turn she means: the view's turn, and her closing on its heading (at rest, the servo's own: this
		# chased at 2 ATT_YAW_K is round 10's critically damped heading)
		var intent := view_rate + kc * wrapf(vy - att_yaw, -PI, PI)
		var goal := clampf(-intent * gain, -ATT_BANK.z, ATT_BANK.z)
		var ay := -c_w * att_yaw_rate * (1.0 - steer)
		if steer > 0.0:
			# her heading turns as far as her bank holds the turn: its authority builds with the bank she has toward it
			# (the share of the bank it needs, ATT_TURN_BANK; a bank the wrong way holds none)
			var need := maxf(absf(goal), 0.05)
			var held := clampf((-att_roll * signf(intent) + 0.05) / (need + 0.05), 0.0, 1.0) if absf(goal) > 1e-4 else 1.0
			var auth := lerpf(ATT_TURN_BANK.x + (1.0 - ATT_TURN_BANK.x) * smoothstep01(0.0, ATT_TURN_BANK.y, held), 1.0, free)
			ay += steer * 2.0 * ATT_YAW_K * (auth * intent - att_yaw_rate)
			att_turn_auth = lerpf(1.0, auth, steer)
		att_yaw_rate += ay * h
		att_yaw += att_yaw_rate * h
		var ar := (1.0 - steer) * (-(ATT_ROLL.x * sin(att_roll) if water else 0.0) - (ATT_ROLL.y if water else ATT_DAMP.x) * att_roll_rate)
		if steer > 0.0:
			# (swim r10; critique r9 fault 4: "the bank rolls in at up to 64 deg/s", 0 -> 25 deg in 0.4 s) ROOT: one servo
			# rate both ways, and round 9 made it quick for the way out (ATT_BANK_K: her bank falling as her turn eases).
			# Leaning in she rolls at her own pace, ATT_BANK_IN (critically damped); coming out of the lean, ATT_BANK_K
			var kb := ATT_BANK_IN if (goal - att_roll) * goal > 0.0 else ATT_BANK_K
			ar += steer * (kb * kb * (goal - att_roll) - 2.0 * kb * att_roll_rate)
		att_roll_rate += ar * h
		att_roll += att_roll_rate * h
	att_yaw = wrapf(att_yaw, -PI, PI)
	att_roll_acc = (att_roll_rate - rr0) / sdt     # (swim r10: _update_swim sets it over the whole tick after its sub-steps)
# ---- (swim r9) her heading and her bank (END)
# ---- (lever 5, the descent) the floor she sees (BEGIN). Off when thalassa_exact.
## ROOT of the dive onto the sand landing like a fall (critique r8, separate case B91: she tipped 14 -> 73 deg in 0.9 s,
## dropped 1.4 m at up to 2.6 m/s and 0.5 m/s or less forward, and hands, knees and toes met the sand together at about
## 0.8 m/s; she rested propped on bent arms with her knees tapping it; let go, back onto her hands). Three structures:
##  - the descend button (L2) was a vertical servo: up = -dive pulled her eye straight down at the swim's speed, with no
##    kick and no line. A swimmer's body does not go down without going head first, so the rig drew a lean on top
##    (body_rig pure_dive) while her attitude stayed the motor's float
##  - nothing planned the floor: the swim did not see it. The rig levelled her by its clearance 0.9 s on (body_rig
##    near_bottom, a blend that also took her pitch and her legs from the motor), so the "flare" was a pose blend while
##    she fell at full speed
##  - the floor was only a collision: the eye's sphere stopped dead on it 0.33 s after her body had met the sand, and
##    resting meant lying on that sphere with her hands and knees under her; let go, nothing held her off it
## Now she sees the floor and trims against it, with her own attitude (pitch as state), her kick and her legs:
##  - a dive (L2) is swum head first: with the stick not carrying her, her line leans along her heading to DIVE_PITCH and
##    she kicks along it (from a hover through the stick's push-off: the arms' stroke and the kick's steering tip her;
##    her steering's torque stops growing past a right angle off her line, ATT_KICK_ERR, so the 130 deg from an upright
##    hover into the dive is one bell at 55 deg/s, not 70)
##  - her line toward the floor bends to the plane she means to level at, aimed at a point FLOOR_LOOK ahead on it (pure
##    pursuit: her height over the plane falls off along her way, and her speed toward it with it): the flare. It aims
##    from where her centre will be once she lies level (kicking she turns about her eye, so pitching up out of the dive
##    brings her centre down) and as far on as her travel lags her line. Near the plane the dive's share of her request
##    is done (FLOOR_FADE): she glides onto it and only the stick's share goes on
##  - the plane: pressing toward the sand with the descend button she skims it (FLOOR_SKIM: her near hand reaches it);
##    otherwise, gliding or hovering, she holds herself a forearm off it, out of her hands' reach (FLOOR_HOVER)
##  - whatever moves her toward it (a drift, a descent let go), she does not run into it: her centre's speed toward the
##    plane is held to what her height over it allows (FLOOR_T and the glide slope at her speed), under it she rises to it
##  - let go within reach of the sand (FLOOR_ZONE: where the float's righting would bring her feet to it) and lying
##    along it, she keeps her trim: level along the floor (her line's hold), knees bent, feet up (TRIM_LEGS; her hold on
##    her legs passes from the kick to the trim with no gap, and no after-kick swings them at the sand), instead of
##    righting into the float, and she holds her depth (pressing, she settles onto the skim). Upright there she floats
##    as before (TRIM_UP)
const FLOOR_BODY := Vector2(0.20, 0.40)   # m: her body's centre under her eye: 0.20 down, and 0.40 down her line (the rig hangs her neck 0.22 m under the eye, body_rig raw_neck: B91 upright 0.61 under it, level 0.17)
const FLOOR_SKIM := 0.265                 # m: her centre over the sand while she presses toward it with the descend button (lever 5 r3: 0.32 -> 0.265, her shoulders 0.25 m off the sand on the drawn body, B91b 0.248-0.264 at 20-120 Hz; her knees' flesh 0.043 and her toes 0.065 clear at the least as her legs sink a little while she runs, the rig's sand fold keeping her feet up, body_rig swim_fold; the swim sphere's 0.42 at her eye 0.065 clear. Lower, the sphere: it meets the sand at her centre 0.21, her shoulders 0.19; and her knees, 4 cm lower, would meet it first)
const FLOOR_HOVER := 0.50                 # m: ... and otherwise (gliding, hovering: her shoulders 0.48-0.52, out of the touch's reach, 0.41, by more than the view's idle heave the rig draws her with, 0.065; level, her eye 0.70 m up, the swim sphere's 0.42 well clear)
const FLOOR_PRESS_HL := 0.35              # s: the plane follows her press at this half-life (no step)
const FLOOR_LOOK := Vector2(2.0, 1.0)     # m, s: her flare aims at the plane this far ahead: at least x, or y seconds of her speed (B91, 1.4 m/s, on the drawn body: 0.44 m/s down at most over the last 0.5 m, forward at least 1.2 x down over the last metre; 1.6 m let it come down at 0.52 and 1.0 x)
const FLOOR_FADE := 0.25                  # m: over the plane, under this the dive's share of her request is done (she glides onto it)
const FLOOR_FADE_HYST := 0.20             # m: ... and comes back only once she is this much higher again
const FLOOR_T := 1.0                      # s: toward the plane she goes no faster than her height over it per this, plus the glide slope at her speed
const FLOOR_K := 6.0                      # 1/s: ... and a faster approach is eased away at this rate (her flare, her hands)
const FLOOR_HOLD_K := 4.0                 # 1/s: let go in her trim, her vertical speed goes to her rise to the plane (or to none over it) at this rate (with FLOOR_T, critically damped)
const FLOOR_ZONE := Vector2(0.95, 1.35)   # m: her centre over the sand: let go under x she keeps her trim, over y she floats (upright, the float's feet hang 0.75 m under her centre)
const FLOOR_TREAD := 0.75                 # m: the plane keeps her eye this far under the water (shallows: she is not lifted into the tread's band, 0.56)
const FLOOR_RAY_UP := 0.42               # m: she looks for the floor ahead from this far over her eye (the swim sphere's top, player_body)
const FLOOR_CEIL := 0.48                  # m: ... and this far under a ceiling, here or ahead (a cave, a tube: the swim sphere's 0.42 at her eye, player_body, and a little; motor T5 / stress B29)
const DIVE_PITCH := 0.96                  # rad: head first, a dive with the stick let go leans along her heading to 55 deg
## (lever 5 round 2; critique_descent fault 1: "the press and tip is a rigid plank see-sawing about her thighs, in place":
## 0.36 m of travel and 0.24 m/s while her trunk turned 12 -> 80 deg, the main swim's push-off 1.46 m and 1.8 m/s) ROOT:
## nothing in her body turned her or moved her. The dive's line lay 55 deg down from an upright hover, 140 deg behind
## her body, so her push along her body carried her none of the way along it (att_along 0) and her first downbeat, the
## catch-up servo and her kick waited for her body to lie along it: 1.9 s of steering torque with no limb at work. A
## diver leaving a hover head first moves off at once and curves into the dive: her arms pull, her kick carries her
## along the line her body can push on, and that line comes round with her. So a dive's push-off from the hover:
##  - her push carries her along a line that leads her body by DIVE_LEAD toward the dive, never shallower than DIVE_START
##    (forward and a little down, not up) nor past the dive: the push-off's pushes, the kick's thrust and the steering of
##    her travel are along it (_dive_bend), so her travel curves down as she turns; her body's steering still aims at the
##    dive itself
##  - her arms pull her off, a full pull (DIVE_STROKE of the asked speed, over the push-off's stroke, LAUNCH_STROKE.x)
##  - a dive starts her kick's phrase: its first kicks are full ones (the light kick, KICK_PHRASE, comes a phrase on)
const DIVE_LEAD := 0.90                   # rad: her push's line leads her body's by this toward the dive
const DIVE_START := -0.35                 # rad: ... never shallower than this (forward and 20 deg down)
const DIVE_PIKE := Vector2(1.25, 0.45)    # rad: her hips' and knees' goal in a dive's push-off as her trunk tips over them (the float's: 0.75, 0.72)
const DIVE_EXT := Vector2(0.95, 1.55)     # rad she has turned from the hover over which she drives her legs into her line
const DIVE_STROKE := 0.28                 # her arms' pull leaving the hover for a dive: its push's share of the asked speed (the stick's push-off: LAUNCH_STROKE.z)
var _dive_po := false                     # her push-off is a dive's (the line her push carries her along bends with her: _dive_bend)
const TRIM_UP := Vector2(0.70, 1.15)      # rad: her pitch over which she is upright there (no trim: the float rights her)
const TRIM_LEGS := Vector3(-0.16, 1.45, 0.55)   # her legs in trim: hips (rad: her thighs on her trunk's line; lever 5 r2: the 12-13 deg sag critique_descent fault 2 saw was the leg solver's hip limit laid on the ankle's line, BM.leg hipExtOnThigh), knees (rad, 83 deg: the feet up), and the share of her muscle's hold (LEG_TONE)
const FLOOR_OWN_K := 3.0                  # 1/s: floor_own follows her kicking or keeping her trim at this rate
var floor_seen := -INF                    # m: the floor she sees: under her eye, and ahead along her heading
var floor_h := INF                        # m: her centre over the plane she means (signed)
var floor_press := 0.0                    # 0..1: she presses toward the sand (eased)
var floor_trim := 0.0                     # 0..1: let go, how far she keeps her trim over the sand
var floor_own := 0.0                      # 0..1: near the sand her attitude is hers (kicking, or keeping her trim): the rig does not level her itself (body_rig near_bottom)
var _floor_zone := 0.0                    # 0..1: within FLOOR_ZONE
var _floor_slope := 0.0                   # rad: the floor's pitch along her heading (her trim's level)
var _floor_plane_y := -INF                # m: the plane's height this tick
var _floor_ceil := INF                    # m: the ceiling she sees (over her eye, here and ahead; INF none)
var _floor_rate_trav := 0.0               # m/s: (r3b) its share from her travel over the floor's slope (not the settle's own move of the plane)
var _floor_rate := 0.0                    # m/s, + up: the plane's own vertical speed as she travels over the floor's slope (the floor servos' velocity feed-forward)
var _trim_leg_w := 0.0                    # 0..1: her legs' take-up of their trim (the mean of trim_fold)
## (lever 5 r2, critique_descent fault 5: let go at speed the trim's knees bent at once, heels up mid-glide at 1.3 m/s,
## both legs in lockstep) ROOT: the trim's fold was one take-up for both legs, started the tick she let go, at any
## speed. A diver keeps her legs long in her streamline while she still runs (the flow lays them along her line) and
## folds them as she slows: each leg its own, the one on its upbeat at the let-go first (TRIM_FOLD_LAG behind it the
## other). trim_fold is each leg's take-up (x left, y right), a critically damped follow of its gate (no step in its rate)
const TRIM_FOLD_V := Vector2(0.78, 0.92)  # m/s: below x her legs may fold into trim; back over y (a push, a current) they lengthen again
const TRIM_FOLD_LAG := 0.40               # s: the second leg's fold follows the first's by this
const TRIM_RUN_HOLD := 0.25               # her hold on her legs while she still runs, of her trim's (TRIM_LEGS.z): they sink a little under her line, her drag's brake (drift_len: DRIFT_LEGS), her knees long (SETTLE_KNEE)
const TRIM_FOLD_W := 3.6                  # rad/s: each leg's take-up (critically damped: half way in 0.47 s; round 1's ease had a 0.45 s half-life)
var trim_fold := Vector2.ZERO             # 0..1 each: her legs' take-up of their trim (x left, y right)
var _trim_fold_v := Vector2.ZERO          # /s: their rates
var _fold_t := -1.0                       # s since she slowed under TRIM_FOLD_V.x in trim (-1: not)
var _fold_lead := -1.0                    # -1 her left leg folds first, +1 her right
## (lever 5 r2, critique_descent fault 2: "a bed with the heels up", her trim never moved) her fins' flutter: holding a
## trim a diver corrects it with a small flick of one fin, now one, now the other, every few seconds. STAND-IN: the
## flicks keep a clock (FIN_GAP, a seeded draw); their root is the trim's slow imbalance (her breath's buoyancy, the
## water's small pushes) that she corrects, which the motor does not model: a correction would fire as that error builds
const FIN_GAP := Vector2(1.5, 2.6)        # s: the gap between flicks (after one ends), drawn in this range: one every 2.05-3.15 s
const FIN_FLICK := Vector2(0.80, 0.55)    # rad of ankle asked (resting pointed past its stop, the foot turns about 0.3 rad: her toe 3-4 cm across her line) over s: one flick, out and back (1 - cos)
var _fin_next := 1.0                      # s to the next flick (the first: a second after her legs are in trim)
var _fin_t := -1.0                        # s into the flick (-1: none)
var _fin_side := -1.0                     # the leg that flicks (alternating)
var _fin_seed := 7919                     # the gap's draw (an LCG: the same at any frame rate, the motor's sub-steps fixed)
var _dive_low := false                    # the dive has brought her within FLOOR_FADE of the plane
## (lever 5 r3; Gary 6 Dec 05:49Z: "previous animation of using her hands and knees can be useful too. When she's near
## the sea bed and want to be tactile with the surface") the seabed rest: a deliberate settle onto her knees, never a
## fall (round 8's drop onto all fours is gone, lever 5). Holding the descend button over the sand, slow over it and
## near it, she lowers her knees onto the sand and kneels: her thighs down, her shins along the sand, her trunk
## inclined forward over where her hands will rest (limb_reflex plants them there past half of it, another thread).
## seabed_rest (0..1) is that settle, a published state:
##  - it comes in over REST_IN while the descend button is held (and the stick is not), her speed over the sand is under
##    REST_V.x and the sand is within REST_REACH.x of her centre, and she lies along it (her trim); it eases out over
##    REST_OUT once the button is let go, the stick asks her to swim, or her speed rises over REST_V.y (hysteresis: no
##    chatter at the edges). A linear clock eased by a quintic: no step in its rate nor in its change of rate
##  - on it, her plane over the sand goes to the kneel's: her knees KNEE_R over the sand with her thighs KNEEL_THIGH off
##    plumb (her hips' height, LEG_LEN, LEG_HIP), her line's hold goes to KNEEL_PITCH over the floor's slope, her legs'
##    goal to the kneel's (KNEEL_LEGS: the chain the rig draws, which plants the knees and lays the shins on the sand,
##    body_rig KNEEL_*), and her knees' grip on the sand holds her travel over it (REST_GRIP); her fins keep still
## STAND-IN (the kneel's depth): the kneel's height is a plane her depth hold (FLOOR_HOLD_K, itself a STAND-IN) follows,
## set from the motor's own model of her legs, not a contact: root, the motor has no limb supports (no knee or hand on
## the sand bearing her slight weight in the water); with them the plane would be where her knees meet the sand
const REST_V := Vector2(0.25, 0.35)       # m/s: her speed over the sand: under x she may settle onto her knees, over y she leaves the settle
const REST_REACH := Vector2(0.60, 0.75)   # m: the sand within x of her centre (and leaving past y)
const REST_IN := 1.00                     # s: the settle comes in over this (quintic: half way at 0.5 s, its rate smooth at both ends; r3b: 0.7 -> 1.0, she lowers the last REST_MARGIN onto her knees, contact at 0.09 m/s down, then sinks REST_SINK more over 0.35 s)
const REST_OUT := 1.10                    # s: ... and eases out over this (r3b: 0.5 -> 1.1: her legs extend behind her as she rises out of it, the toes under 0.8 m/s against her pelvis; at 0.5 s they flicked at 2.5-2.8)
const KNEEL_PITCH := 0.15                 # rad over the floor's slope: kneeling, her trunk is 82-83 deg off plumb, inclined forward over her hands (r3c: 0.21 -> 0.15: at 0.21 her shoulders were 0.41 m over the sand, out of her arms' reach (limb_reflex REACH_IN x arm, 0.40 m): the settle's palms never went down; now 0.37-0.39 m and both palms plant. Lower still lengthens her legs' arc out of the kneel: at 0.12 the settle-out toe reached J73's 0.8 m/s at 120 Hz)
const KNEEL_THIGH := 0.12                 # rad: ... her thighs 7 deg off plumb, her knees under her hips (r3b, critique_settle fault 3's 15 deg: 0.70 -> 0.12, her hips 0.38 m over the sand; at 0.70, 40 deg, a crouch, and its plane over the skim's lifted her into it, fault 1)
## (r3b; critique_settle fault 1: "the settle goes up, not down": from the skim, 0.265, she rose 5.7 cm at the pelvis and
## 8-11 at the shoulders into a kneel whose plane sat over the skim's) ROOT: a kneel's hips stand a thigh over her knees
## (0.38 m with plumb thighs): no kneel is under the skim, so a settle that starts there can only lift her. A diver who
## means to land slows over the sand already set for it: her legs come down under her and she holds herself a little
## over where her knees will meet the sand, then lowers onto them. So, before the settle, she readies (rest_ready, 0..1):
##  - it comes in over READY_IN while the descend button is held (the stick not), she is in her trim over the sand
##    within REST_REACH.y and slow over it (under READY_V.x; leaving over READY_V.y); it goes as the settle does
##  - on it, the press's plane is held no lower than the kneel's plus REST_MARGIN (she comes down onto that from above,
##    or, skimming as she slows, eases up to it as her legs come under her), her legs' goal goes to the kneel's as far as
##    she has room over the sand for them (REST_ROOM: rest_legs), and her line's hold to the kneel's pitch
##  - the settle waits for it (ready, and at its plane) and lowers her by REST_MARGIN + REST_SINK: her knees meet the sand
##    while she still comes down, and she sinks the last REST_SINK onto them (the rig lays the thighs a little further)
const READY_V := Vector2(0.75, 0.95)      # m/s: her speed over the sand: under x she readies to settle (over y she leaves it)
const READY_IN := 1.60                    # s: she readies over this (quintic: her legs swing down under her, the toes under 0.8 m/s against her pelvis)
const READY_OUT := 1.10                   # s: ... and leaves it over this (with the settle's REST_OUT)
const REST_MARGIN := 0.05                 # m: ready, her plane is the kneel's plus this (her knees this much over the sand)
const REST_SINK := 0.005                  # m: the settle's plane is the kneel's less this (she sinks onto her knees: the thighs lay a little further)
const REST_ROOM := Vector2(-0.11, -0.01)  # m: her centre over the kneel's height: from x (the skim's) to y her legs have room to come down under her
const REST_RATE_MAX := 0.25               # m/s: the readying's and the settle's plane speed fed forward, at most (the ready plane taken from above comes in at once: no lift from it)
const REST_LEG_V := 4.0                   # rad/s: that rate fed forward, at most (a goal's jump, a gate's step, is not a motion)
const REST_REFOLD := 2.0                  # s: risen out of the settle her legs stay long behind her this long before her trim may fold them again
const KNEEL_SHIN := 0.14                  # rad: ... her shins rise this much from the knee along the sand (her feet pointed, off it)
const FLOOR_HIP := Vector2(0.22, 0.47)   # m: her hips under her eye as the rig hangs them: her neck 0.22 under it, her pelvis 0.47 down her line (body_rig raw_neck, raw_pelv_y; on B91c's drawn body within 3 mm, level and kneeling)
const KNEE_R := 0.040                     # m: her knee's joint over the sand when it rests on it (the knee's flesh, the stress test's mannequin 0.038)
const KNEEL_ATT_W := 3.5                  # rad/s: kneeling, she sets her trunk's pitch over her knees at this rate (critically damped, on her line's hold: 10 deg in about a second)
const REST_HOLD_T := 0.25                # s: settling onto her knees, her depth hold's time (FLOOR_T otherwise): she is at the kneel's height as the settle completes
const REST_GRIP := 6.0                    # 1/s: kneeling, her knees on the sand still her travel over it
var seabed_rest := 0.0                    # 0..1: she settles onto her knees on the sand (published: limb_reflex plants her hands past 0.5)
var _rest_u := 0.0                        # 0..1: the settle's linear clock
var _rest_on := false                     # the settle's gate (with its hysteresis)
var _floor_here := -INF                   # m: the sand under her this tick (under her eye)
var _rest_rate := 0.0                     # m/s: the settle's and the readying's own move of her plane this tick (fed forward to her depth hold; r3b: was seabed_rest's rate)
var rest_ready := 0.0                     # 0..1: (r3b) she readies to settle (published)
var rest_legs := 0.0                      # 0..1: (r3b) her legs' share of the kneel's (the readying as far as she has room, or the settle; published: the rig's kneel)
var _ready_u := 0.0                       # 0..1: the readying's linear clock
var _ready_on := false                    # its gate (with its hysteresis)
var _rest_off := 0.0                      # m: her plane over the floor she sees while she readies or settles (last tick; 0 otherwise)
var _ready_hold := 0.0                    # 0 or 1: (r3b) she has come onto the ready plane from above since the readying began (until it ends)
var _rest_lg_prev := Vector2.ZERO         # rad: (r3b) her legs' goal last sub-step (its rate, fed forward while she readies or settles)
var _rest_lg_live := false
var _refold_t := 0.0                      # s: (r3b) her trim may fold her legs again once this has run out (REST_REFOLD)

## rad: the kneel's legs (x hips, y knees: + thighs toward her belly, + shins toward her back) for her trunk KNEEL_PITCH
## over the sand, her thighs KNEEL_THIGH off plumb and her shins KNEEL_SHIN up from the knee
static func kneel_legs() -> Vector2:
	var hh := PI * 0.5 - KNEEL_THIGH - KNEEL_PITCH
	return Vector2(hh, hh + KNEEL_PITCH + KNEEL_SHIN)

## m: her body's centre over the sand, kneeling: her hips KNEEL_THIGH's thighs over her knees on the sand (the motor's
## model of her legs, LEG_LEN), her hips placed under her eye as the rig hangs them (FLOOR_HIP), her centre as the
## motor reckons it (FLOOR_BODY)
func kneel_centre_h() -> float:
	var sp := sin(att_pitch)
	return KNEE_R + LEG_LEN.x * cos(KNEEL_THIGH) + (FLOOR_HIP.x + FLOOR_HIP.y * sp) - (FLOOR_BODY.x + FLOOR_BODY.y * sp)

## (lever 5 r3) she has settled onto her knees: the settle complete, at the kneel's height (the rig holds her knees and
## shins where they lie on the sand from here: body_rig kneel_plant)
func kneel_settled() -> bool:
	return seabed_rest >= 0.999 and absf(floor_h) < 0.015

## once a tick: the seabed rest's gate and clock (see REST_*). 'up' the vertical buttons (+ up), 'stick' the stick's
## size, 'water' she swims under the water
func _seabed_rest_step(sdt: float, up: float, stick: float, water: bool) -> void:
	var vh := Vector2(vel.x, vel.z).length()
	var hc := body_centre_y() - _floor_here if is_finite(_floor_here) else INF
	var held := water and up < -0.1 and stick < 0.1 and floor_plan
	# (r3b) she readies first (REST_MARGIN over the kneel's height, her legs under her), then settles from there
	if _ready_on: _ready_on = held and vh < READY_V.y and hc < REST_REACH.y + REST_MARGIN and (floor_trim > 0.5 or _rest_on)
	else: _ready_on = held and vh < READY_V.x and hc < REST_REACH.y + REST_MARGIN and floor_trim > 0.5
	if _rest_on: _rest_on = _ready_on and vh < REST_V.y and hc < REST_REACH.y
	else: _rest_on = _ready_on and rest_ready >= 0.999 and vh < REST_V.x and hc < REST_REACH.x and floor_trim > 0.5 and absf(floor_h) < 0.03
	_ready_u = clampf(_ready_u + (sdt / READY_IN if _ready_on else -sdt / READY_OUT), 0.0, 1.0)
	_rest_u = clampf(_rest_u + (sdt / REST_IN if _rest_on else -sdt / REST_OUT), 0.0, 1.0)
	# (the ready plane taken from above holds once taken, while she readies: she may dip under it by its depth hold)
	if not _ready_on: _ready_hold = 0.0
	elif is_finite(_floor_here) and body_centre_y() - (_floor_here + kneel_centre_h() + REST_MARGIN) > -0.02: _ready_hold = 1.0
	# (r3b) in, a quintic (no step in its rate nor its change of rate); out, a cubic: her legs' arc back into her line
	# (the knees' 0.48 m) is the longest of the release, and the cubic's peak rate (1.5 / REST_OUT, the quintic's 1.875)
	# keeps her toes under 0.8 m/s against her pelvis while her knees still straighten within 0.8 s (her legs' own
	# dynamics, LEG_TONE, smooth its ends). A re-press half way out steps the ease by at most 0.07
	var u := _rest_u
	seabed_rest = u * u * u * (10.0 - 15.0 * u + 6.0 * u * u) if _rest_on else u * u * (3.0 - 2.0 * u)
	u = _ready_u
	rest_ready = maxf(u * u * u * (10.0 - 15.0 * u + 6.0 * u * u) if _ready_on else u * u * (3.0 - 2.0 * u), seabed_rest)
	# her legs: the kneel's as far as she has room for them under her (her centre over the kneel's height), or settled
	var room := smoothstep01(REST_ROOM.x, REST_ROOM.y, hc - kneel_centre_h()) if is_finite(hc) else 0.0
	rest_legs = maxf(rest_ready * room, seabed_rest)
	# risen out of it her legs stay long behind her a while (REST_REFOLD): the trim does not fold them up again at once
	if seabed_rest > 0.0: _refold_t = REST_REFOLD
	else: _refold_t = maxf(0.0, _refold_t - sdt)
	# the plane's own move while she readies or settles (its height over the floor she sees, the press's share in it too:
	# on the let-go the press's plane rises behind the settle's), fed forward to her depth hold (the next tick's
	# _floor_sense) as far as either holds her plane; not while she is still over it (coming down onto it from above,
	# a plane rising under her is no lift)
	var q := lerpf(FLOOR_HOVER, FLOOR_SKIM, floor_press) + _rest_plane_off()
	var w := rest_ready * (1.0 - smoothstep01(0.02, 0.06, floor_h)) if is_finite(floor_h) else 0.0
	_rest_rate = clampf(w * (q - _rest_off) / sdt, -REST_RATE_MAX, REST_RATE_MAX) if (sdt > 1e-6 and (rest_ready > 0.0 or _rest_off != 0.0)) else 0.0
	_rest_off = q if rest_ready > 0.0 else 0.0

## m: (r3b) the readying's and the settle's move of her plane off the press's (see READY_*, REST_MARGIN, REST_SINK)
func _rest_plane_off() -> float:
	if not is_finite(_floor_here) or not is_finite(floor_seen) or (rest_ready <= 0.0 and seabed_rest <= 0.0): return 0.0
	var pl := floor_seen + lerpf(FLOOR_HOVER, FLOOR_SKIM, floor_press)
	var kn := _floor_here + kneel_centre_h()
	# coming down onto it from above, her plane is the ready one at once (eased in by the readying, it rose under her as
	# she came down: she passed under it and was lifted 9 cm); under it (skimming as she slows) it rises by the readying
	var over := smoothstep01(-0.02, 0.02, body_centre_y() - (kn + REST_MARGIN)) if _ready_on else 0.0
	var q := lerpf(pl, maxf(pl, kn + REST_MARGIN), maxf(rest_ready, over * _ready_hold))
	q = lerpf(q, kn - REST_SINK, seabed_rest)
	return q - pl

var floor_plan := true                    # she sees the floor (false only as the stress test's planted fault floorblind: J71 GATED_DESCENT must catch round 8's drop)

## (lever 5 r2) the line a dive's push-off carries her along: the dive 'd' (unit), its pitch leading her body's by at
## most DIVE_LEAD and never shallower than DIVE_START, on the dive's heading
func _dive_bend(d: Vector3) -> Vector3:
	var g := asin(clampf(d.y, -1.0, 1.0))
	if g >= DIVE_START: return d
	var hz := Vector2(d.x, d.z)
	if hz.length() < 1e-4:
		var fh := forward(att_yaw, 0.0)
		hz = Vector2(fh.x, fh.z)
	hz = hz.normalized()
	var p := clampf(att_pitch - DIVE_LEAD, g, DIVE_START)
	return Vector3(hz.x * cos(p), sin(p), hz.y * cos(p))

## m: her body's centre's height (see FLOOR_BODY)
func body_centre_y() -> float:
	return pos.y - FLOOR_BODY.x - FLOOR_BODY.y * sin(att_pitch)

## m: the plane over the floor she sees, before the surface's or a ceiling's cap: her press's skim .. her hover, and
## (lever 5 r3) kneeling, the kneel's (seabed_rest: her knees on the sand under her)
func _floor_plane_free() -> float:
	return floor_seen + lerpf(FLOOR_HOVER, FLOOR_SKIM, floor_press) + _rest_plane_off()     # (r3b: readying, settling, see READY_*)

## m: the plane she means to level at: the floor she sees, her press's skim .. her hover over it, and never so high that
## her eye would be in the tread's band (shallows) or against a ceiling (a cave, a tube)
func _floor_plane(surf_y: float) -> float:
	var pl := _floor_plane_free()
	if config.has_surface:
		pl = minf(pl, surf_y - FLOOR_TREAD - FLOOR_BODY.x - FLOOR_BODY.y * sin(att_pitch))
	if is_finite(_floor_ceil):
		pl = minf(pl, _floor_ceil - FLOOR_CEIL - FLOOR_BODY.x - FLOOR_BODY.y * sin(att_pitch))
	return pl

## her line: the stick's (a_st, along the view) and the vertical buttons' (up, + up). Diving with the stick not carrying
## her it leans along her heading (fwd_h) head first; then, toward the floor, it bends to the plane (pure pursuit at her
## speed 'spd'), the dive's share fading over it ('lean_w': treading she does not lean). Returns [line, she dives on her
## own line (a kick)]
func _floor_line(a_st: Vector3, up: float, fwd_h: Vector3, spd: float, lean_w: float = 1.0) -> Array:
	var a := a_st + Vector3(0.0, up, 0.0)
	var m0 := a.length()
	var down := maxf(0.0, -up)
	var lean := 0.0
	if down > 0.0:
		lean = down / tan(DIVE_PITCH) * (1.0 - smoothstep01(0.0, 0.5, Vector2(a_st.x, a_st.z).length())) * lean_w
		if lean > 0.0:
			a += fwd_h * lean
			a *= m0 / a.length()
	# the dive is done once she is within FLOOR_FADE of the plane (until she lets the dive go or is lifted well off it:
	# no restart of the kick, and no push-off, as she bobs a few cm over it)
	if down <= 0.0 or not is_finite(floor_h) or floor_h > FLOOR_FADE + FLOOR_FADE_HYST: _dive_low = false
	elif floor_h <= FLOOR_FADE: _dive_low = true
	if is_finite(floor_h) and a.length() > 1e-4:
		var hz := Vector2(a.x, a.z)
		# aimed from where her centre will be: once she lies level (kicking she turns about her eye, so as she pitches up
		# out of the dive her centre comes down onto the plane: _floor_turn), and as far on as her travel lags her line
		# (it follows it at the steering's rate); and at where the plane will be there: over a sloping floor it rises or
		# falls along her way (_floor_rate over her speed: unfed, the aim ran parallel to a falling floor, never closing)
		var h_aim := floor_h - sin(att_pitch) * _floor_turn() + minf(0.0, floor_centre_vy() - _floor_rate) / float(config.steer_rate)
		var look := maxf(FLOOR_LOOK.x, FLOOR_LOOK.y * spd)
		# (r3b: the floor's slope's share of the plane's speed only, _floor_rate_trav: the settle's own rise of it, over her
		# travel at a standstill, pitched her line 60 deg up as she swam off out of the kneel)
		var g_min := atan2(look * _floor_rate_trav / maxf(Vector2(vel.x, vel.z).length(), 1e-3) - maxf(h_aim, 0.0), look)
		if atan2(a.y, hz.length()) < g_min or _dive_low:
			var hd := hz.normalized() if hz.length() > 1e-4 else Vector2(fwd_h.x, fwd_h.z)
			var m := minf(a.length(), maxf(a_st.length(), 0.0 if _dive_low else a.length()))
			var g := maxf(g_min, atan2(a.y, hz.length()))
			a = Vector3(hd.x * cos(g), sin(g), hd.y * cos(g)) * m
	return [a, lean > 0.05 and not _dive_low]

## once a tick: the floor she sees (under her eye and ahead along her heading), her press toward it, her height over the
## plane and its own vertical speed, the zone where she keeps her trim, and the floor's pitch along her heading. fy_here,
## n_here: the floor under her eye and its normal (update's, this tick)
func _floor_sense(sdt: float, env: Dictionary, up: float, fy_here: float, n_here: Vector3, surf_y: float) -> void:
	var fh := forward(att_yaw, 0.0)
	var look := clampf(maxf(FLOOR_LOOK.x, FLOOR_LOOK.y * vel.length()), 0.0, 2.0)
	var fy_ahead := _floor_y(env, pos.x + fh.x * look, pos.z + fh.z * look)
	if env.has("floor_under"):
		# (from her swim sphere's top: nothing between it and her eye can be over her, and a lip a few cm over her eye, a
		# tube's mouth, is the floor she swims onto)
		fy_ahead = env.floor_under.call(pos.x + fh.x * look, pos.z + fh.z * look, pos.y + FLOOR_RAY_UP)
	floor_seen = maxf(fy_here, fy_ahead) if is_finite(fy_ahead) else fy_here
	_floor_here = fy_here
	_floor_ceil = INF
	if env.has("ceiling_height"):
		_floor_ceil = minf(env.ceiling_height.call(pos.x, pos.z), env.ceiling_height.call(pos.x + fh.x * look, pos.z + fh.z * look))
	var press_goal := 1.0 if up < -0.1 else 0.0
	floor_press = lerpf(press_goal, floor_press, exp(-LN2 * sdt / FLOOR_PRESS_HL))
	if not is_finite(floor_seen):
		floor_h = INF; _floor_zone = 0.0; _floor_slope = 0.0; _floor_rate = 0.0
		return
	_floor_plane_y = _floor_plane(surf_y)
	floor_h = body_centre_y() - _floor_plane_y
	# the plane moves as she travels over a sloping floor: at the floor's own slope at the point that sets it (under her,
	# or ahead), along her travel (velocity feed-forward for the servos that hold her to it: unfed, they trailed a rising
	# or falling plane by its speed x FLOOR_T). A step (a rock coming into view) is a jump of the plane, not a speed: the
	# normal there is the rock's top. Capped by the surface or a ceiling, the plane is level
	var n := n_here
	if is_finite(fy_ahead) and fy_ahead > fy_here:
		n = env.terrain_normal.call(pos.x + fh.x * look, pos.z + fh.z * look) if env.has("terrain_normal") else Vector3.UP
	var vh := Vector2(vel.x, vel.z)
	var r_max := vh.length() * tan(0.5)
	_floor_rate = clampf(-(n.x * vel.x + n.z * vel.z) / maxf(n.y, 0.05), -r_max, r_max)
	_floor_rate_trav = _floor_rate
	# (lever 5 r3) the plane moves as she settles onto her knees or rises out of it: its speed is fed forward too (unfed,
	# her depth trailed the settle by 7 cm and her knees slid on the sand); r3b: and as she readies (_rest_plane_off)
	_floor_rate += _rest_rate
	if _floor_plane_y < _floor_plane_free() - 1e-4: _floor_rate = 0.0; _floor_rate_trav = 0.0
	_floor_zone = 1.0 - smoothstep01(FLOOR_ZONE.x, FLOOR_ZONE.y, body_centre_y() - floor_seen)
	_floor_slope = clampf(atan2(fy_ahead - fy_here, look), -0.5, 0.5) if (is_finite(fy_ahead) and is_finite(fy_here)) else 0.0

## m per unit of sin(pitch): how her centre moves against her eye's place as she turns (about her centre, att_pivot_w:
## the pivot moves her eye and her centre stays; about her eye, her centre swings FLOOR_BODY.y down her line)
func _floor_turn() -> float:
	return ATT_PIVOT * att_pivot_w - FLOOR_BODY.y

## m/s, + up: her centre's vertical speed (her travel, and her turning: _floor_turn)
func floor_centre_vy() -> float:
	return vel.y + cos(att_pitch) * att_rate * _floor_turn()

## m/s, + up: the least vertical speed the floor allows her (toward the plane no faster than her height over it allows;
## under it, a rise to it)
func floor_v_min(h: float) -> float:
	var vh := Vector2(vel.x, vel.z).length()
	return -h * (1.0 / FLOOR_T + vh / maxf(FLOOR_LOOK.x, FLOOR_LOOK.y * vel.length()))
# ---- (lever 5, the descent) the floor she sees (END)
# ---- attitude (END)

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
	att_pitch = att_float_pitch(1.0); att_rate = 0.0; att_fold = 1.0; att_live = 1.0     # (attitude) placed, she floats
	leg_h = LEG_FOLD_H; leg_k = 0.72; _leg_hv = 0.0; _leg_kv = 0.0; _tip_t = -1.0; _tip_fin = -1.0; att_pivot_w = 0.0
	att_yaw = y; att_yaw_rate = 0.0; att_roll = 0.0; att_roll_rate = 0.0; att_roll_acc = 0.0; att_steer = 0.0; _view_yaw0 = y; _view_rate = 0.0     # (swim r9)
	floor_trim = 0.0; floor_own = 0.0; _trim_leg_w = 0.0; trim_fold = Vector2.ZERO; _trim_fold_v = Vector2.ZERO; _fold_t = -1.0; _fin_t = -1.0; _fin_next = 1.0; _dive_low = false; floor_h = INF; floor_press = 0.0; seabed_rest = 0.0; _rest_u = 0.0; _rest_on = false; rest_ready = 0.0; rest_legs = 0.0; _ready_u = 0.0; _ready_on = false; _rest_off = 0.0; _rest_rate = 0.0; _refold_t = 0.0; _ready_hold = 0.0; _rest_lg_live = false     # (lever 5; r3: the seabed rest; r3b: the readying)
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

## (swim r11) her line's horizontal across-axis (unit; zero when her line is vertical): her bank's authority over her
## travel's turn (att_turn_auth) is over the part of her cross-flow along it, her yaw; climbing and diving are not the bank's
static func _yaw_axis(d: Vector3) -> Vector3:
	var r := Vector3(-d.z, 0.0, d.x)
	return r / r.length() if r.length() > 1e-3 else Vector3.ZERO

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
	kick_lack = 0.0     # (swim r11) set again below while she kicks her way forward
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
	# (swim r11) ROOT of the bounce off the water after a jump from the beach (monkey seed 2001, 13.9 s: falling in at
	# 8.4 m/s with ascend held, she was launched back up at 5.8 m/s 0.3 m over the water, an arc of 1.1 m, and fell in
	# again): a breach needs her to have come up from BREACH_ARM_DEPTH since the last one (breach_armed), and only a breach
	# spent that. Out of the water, on her feet or her eye clear of the launch band, she has not come up from below: the
	# arm is spent there too, so falling into the water is an entry, never a launch
	if not c.thalassa_exact and (shore_grounded or (c.has_surface and not enclosed and pos.y > surf_y + BREACH_BAND)):
		breach_armed = false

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
		if not c.thalassa_exact:
			_kick_step(sdt, false, false, false, 0.0)     # (kick oscillator)
			# (attitude) standing or wading she is upright on her legs: the rig poses her from the ground, not from here
			att_pitch = PI * 0.5; att_rate = 0.0; att_fold = 1.0; leg_h = LEG_FOLD_H; leg_k = 0.72; _leg_hv = 0.0; _leg_kv = 0.0; _tip_t = -1.0; _tip_fin = -1.0
			att_yaw = yaw; att_yaw_rate = 0.0; att_roll = 0.0; att_roll_rate = 0.0; att_roll_acc = 0.0; att_steer = 0.0; _view_yaw0 = yaw     # (swim r9) on her feet she faces as the walk does
			floor_trim = 0.0; floor_own = 0.0; _trim_leg_w = 0.0; trim_fold = Vector2.ZERO; _trim_fold_v = Vector2.ZERO; _fold_t = -1.0; _fin_t = -1.0; _dive_low = false; floor_h = INF; seabed_rest = 0.0; _rest_u = 0.0; _rest_on = false; rest_ready = 0.0; rest_legs = 0.0; _ready_u = 0.0; _ready_on = false; _rest_off = 0.0; _rest_rate = 0.0; _refold_t = 0.0; _ready_hold = 0.0; _rest_lg_live = false     # (lever 5; r3: the seabed rest; r3b: the readying)
			att_live = lerpf(att_live, 0.0, exp_k(4.0, sdt))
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
	var dive_kick := false     # (lever 5) she dives on her own line (head first, the stick let go): she kicks along it
	if not c.thalassa_exact and underwater and floor_plan:
		# (lever 5, the descent) the floor she sees, and her line: a dive leaned head first, bent to the plane over the floor
		# (the floor under her eye: update's, at this tick's place)
		_seabed_rest_step(sdt, eff_up, Vector2(in_fwd, in_right).length(), underwater)     # (lever 5 r3) the seabed rest (its plane is this tick's)
		_floor_sense(sdt, env, eff_up, shore_floor_y, shore_floor_normal, surf_y)
		var fl: Array = _floor_line(a - Vector3(0.0, eff_up, 0.0), eff_up, fwd_h, get_speed(), 1.0 - surface_tread_blend)
		a = fl[0]; dive_kick = fl[1]
	elif not c.thalassa_exact:
		floor_h = INF; _floor_zone = 0.0; floor_press = 0.0; _floor_rate = 0.0; _floor_here = -INF
		_seabed_rest_step(sdt, eff_up, Vector2(in_fwd, in_right).length(), false)     # (lever 5 r3: out of the water, or blind to the floor, no seabed rest)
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

	# (swim r10) ROOT of the swim's tick-rate dependence (B101 at 20 Hz against 120 Hz: her speed 1-2 % slower in a
	# cruise and a boost, 3.8 % through the push-off, and the kick's phase 0.054 of a cycle behind, which drifted the
	# breath that locks to the kick): her speed (the kick's thrust, the water's drag, the catch-up servo, the carve), the
	# kick's clock and her place were stepped once a tick, only her attitude in fine sub-steps, and those on inputs held
	# for the whole tick. One step of thrust and then exact drag settles at v* - T dt / 2 (1 % low at 20 Hz), the
	# thrust's pulse was sampled once a tick, and the push-off set the kick's phase at the end of its first tick. In
	# open water the whole swim (speed, kick, attitude, heading and bank, place) is stepped in SWIM_SUB_DT sub-steps
	# now (1/240 s: 20, 30, 60 and 120 Hz ticks all divide it), the view's turn carried through the tick at its rate
	# (her heading's goal and her stick's direction), so every tick rate integrates the same motion. The exact path
	# (thalassa_exact) is one step a tick, as the JS; above the water it is one step a tick as before.
	var n_sub := 1
	if not c.thalassa_exact and underwater: n_sub = maxi(1, ceili(sdt / SWIM_SUB_DT - 1e-6))
	var h := sdt / float(n_sub)
	var fy_pv := INF     # (attitude) the floor under her this tick: her pivot's clearance
	var rr0 := att_roll_rate
	if not c.thalassa_exact:
		# (swim r9) her heading and bank: the view's turn (what her steering feeds forward), eased, once a tick
		var vr_raw := wrapf(yaw - _view_yaw0, -PI, PI) / sdt if is_finite(_view_yaw0) else 0.0
		_view_yaw0 = yaw
		_view_rate = lerpf(_view_rate, clampf(vr_raw, -6.0, 6.0), exp_k(10.0, sdt))
		att_steer = 1.0 if (has_input and underwater) else 0.0
		fy_pv = _floor_y(env, pos.x, pos.z)
	var a0 := a
	for i_sub in n_sub:
		var first := i_sub == 0
		var yaw_i := yaw     # the view's heading at this sub-step's start (it turns at _view_rate through the tick)
		if n_sub > 1 and i_sub > 0:
			yaw_i = yaw + _view_rate * h * float(i_sub)
			a = a0.rotated(Vector3.UP, _view_rate * h * float(i_sub))
		if not c.thalassa_exact and -vel.y > max_spd and c.has_surface:
			# (swim r11) the entry's brake (see ENTRY_K), from her feet's entry: on the share of her body in the water (her
			# feet hang eye_height under her eye along her body, att_pitch; upright, all of it), and harder with a floor in
			# her feet's clearance
			var drop_l := float(c.eye_height) * maxf(0.0, sin(att_pitch))
			var wet := 1.0 if underwater else clampf((surf_y - pos.y + drop_l) / maxf(0.3, drop_l), 0.0, 1.0)
			if wet > 0.0:
				var k_e := ENTRY_K
				if is_finite(fy_pv):
					k_e = maxf(k_e, ENTRY_FLOOR / maxf(0.15, pos.y - fy_pv - drop_l))
				var e_x := -vel.y - max_spd
				vel.y = -(max_spd + e_x / (1.0 + k_e * wet * e_x * h))
		var vy_in := vel.y
		if underwater:
			if c.classic_drag:
				vel += a * (38.0 if spr else 27.0) * h
				vel *= exp(-3.45 * h)
				var spd := get_speed()
				if spd > base_max:
					vel *= lerpf(spd, base_max, clampf(h * 8.0, 0.0, 1.0)) / spd
			elif has_input:
				var throttle := minf(al, 1.0)
				var dir := a / throttle
				var dir_line := dir     # (lever 5 r2) the line she asks for (her steering's goal); dir: the line her push carries her along
				if _dive_po and _tip_t >= 0.0 and not c.thalassa_exact: dir = _dive_bend(dir_line)
				var tv := dir * max_spd * throttle
				# flipper-kick burst on the sprint press
				# (kick oscillator: kicking forward, the press raises the speed the wave carries her to, kick_bonus)
				if first and _in(inp, "boost_just_pressed", false) and c.burst_impulse > 0.05 and sprint_burst_cd <= 0.0 \
						and (c.thalassa_exact or not c.kick_drive or (in_fwd <= 0.1 and not dive_kick)):
					vel += dir * c.burst_impulse
					sprint_burst_cd = c.burst_cooldown
				# hydrodynamic carve-turn: cross-axis speed redirected into the new heading
				var cur_spd := get_speed()
				var v_dot := vel.dot(dir)
				var opposing := clampf(-v_dot / cur_spd, 0.0, 1.0) if cur_spd > 0.2 else 0.0
				if cur_spd > 0.6 and opposing < 0.15 and c.carve_redirect > 0.01:
					var perp := vel - dir * v_dot
					# (swim r11) at speed her travel turns as her bank does (att_turn_auth: the bank's lift carves her round), on
					# the yaw's share of her cross-flow
					var auth_c := 1.0
					if not c.thalassa_exact and att_turn_auth < 1.0 and perp.length_squared() > 1e-8:
						auth_c = lerpf(1.0, att_turn_auth, pow(perp.dot(_yaw_axis(dir)), 2.0) / perp.length_squared())
					var carve_k := exp_k(c.carve_redirect * 8.5 * auth_c, h)
					var aligned := lerpf(maxf(0.0, v_dot), cur_spd, carve_k)
					vel = dir * aligned + perp * (1.0 - carve_k * 0.65)
				var rate: float = (c.sprint_steer_rate if spr else c.steer_rate) + opposing * c.reversal_boost
				# (kick oscillator) forward travel is the wave's: along her heading the feet's sweep pushes (by the wave's size
				# and rate), the water drags by her speed squared; across it the servo steers as before
				# (swim r7, stress B31) moving against the stick (opposing) keeps a kick from STARTING (a turn round out of a
				# glide is the servo's), but does not stop a kick under way: carried back by a current or a knock while she
				# kicks, she is not turning round. Stopped, the servo snapped her forward in one tick, the next tick began a
				# new push-off, and the current carried her back through its gather: into a 3 m/s current the push-off
				# restarted every 0.12 s (at 120 Hz for all 10 s, the sternum shaking at 8 Hz; at 60 Hz for 2.5 s). Round
				# 7's push-off gives no speed before her body lies in her line (att_along), so the current carries her back
				# ~2 m through the gather; then she makes way.
				# (lever 5) diving head first on her own line (the stick let go) she kicks along it too: the dive is swum, not a
				# vertical servo (round 8's descent was the servo below, straight down at the swim's speed)
				var kicking: bool = not c.thalassa_exact and c.kick_drive and (in_fwd > 0.1 or dive_kick) and (opposing < 0.15 or kick_live) and surface_tread_blend < 0.5
				var was_live := kick_live
				var amp0 := _kick_amp_x     # (swim r6) the wave's size before this tick's step (the push-off's phase is set from rest)
				var drive: float = _kick_step(h, kicking, spr, first and _in(inp, "boost_just_pressed", false), throttle) if not c.thalassa_exact else 0.0
				if kicking:
					var v_top: float = (base_max + dive_bonus + slip_bonus) * throttle
					var v_par: float = vel.dot(dir)
					kick_lack = clampf(1.0 - v_par / maxf(0.1, v_top), 0.0, 1.0)     # (swim r11) before this sub-step's pushes
					# (swim r5) the push-off. ROOT of the plank tipping out of a hover (critique r4: "no gather, no first kick
					# causing the move"): from rest the catch-up servo below pulled her to 63 % of her speed in 0.2 s whatever
					# her legs did, and the body tipped over after it. Leaving a hover (kicking begins, under a third of the
					# cruise) the legs gather first (LAUNCH_GATHER: no thrust), then sweep back once (LAUNCH_PUSH): that
					# sweep's impulse (LAUNCH_SHARE of the asked speed) is what starts her, and the servo only takes over as
					# the sweep ends. The oscillator, at rest, is set so the feet top their rise as the sweep ends: the wave's
					# first down-kick follows on. (swim r9: no gather; her arms' stroke starts her, LAUNCH_STROKE, and the
					# sweep, her first downbeat from the hip, follows at LAUNCH_SWEEP_AT)
					# (swim r6) ROOT of the second push-off on top of the drift's end (critique r5 fault 1): the push-off was
					# taken under a third of the cruise (1.2 m/s), so a stick coming back in a glide gathered the legs of a
					# body still lying in the stream. A push-off belongs to a body at rest (launch_below); gliding faster
					# the kick simply resumes: the wave's size comes up from where it is, and the catch-up servo below
					# pulls only as far as the legs have taken the kick up (kick_taken).
					# (swim r6) ROOT of a push-off that started her before its sweep at 20 Hz: the phase was set only if the wave
					# was still under 3 % AFTER this tick's step of its size, which one 20 Hz step (0.05 s) already passes, so
					# at 20 Hz the wave kept a random phase and its down-kick could fall in the gather. The test is on the size
					# before the step; the phase puts the feet at the top of their rise as the sweep ends (gather + sweep at
					# the beat's mean while it rises, ~0.68 Hz)
					if launch_t < 0.0 and not was_live and v_par < float(c.launch_below):
						launch_t = 0.0
						_tip_t = 0.0; _tip_fin = -1.0; _tip_from = att_pitch; _tip_goal = asin(clampf(dir_line.y, -1.0, 1.0))     # (swim r9) her tip's clock, from where she floats
						if amp0 < 0.03: kick_ph = floorf(kick_ph) + 1.0 + KICK_FOOT_LAG + 0.296 - 0.68 * (LAUNCH_SWEEP_AT + LAUNCH_PUSH)
						# (lever 5 r2) a dive's push-off: her push's line bends with her (_dive_bend), and her phrase starts here
						_dive_po = dive_kick
						if _dive_po:
							dir = _dive_bend(dir_line)
							v_par = vel.dot(dir)
							_phrase_off = kick_ph - KICK_PHRASE * 0.85
					var servo := 1.0
					var along: float = att_along(dir) if not c.thalassa_exact else 1.0     # (attitude) her legs push along her body
					# (swim r9) ROOT of a push-off whose own pushes hardly moved her (and by the tick rate): her travel across the
					# line was taken AFTER the push-off's pushes were added along it, so each tick's push went into the cross
					# term too, negated, and the steering below took all but exp_k(rate, sdt) of it back out (8 % at 60 Hz,
					# 21 % at 20 Hz, 4 % at 120 Hz: rounds 5-8's sweep impulse, LAUNCH_SHARE, gave 0.1-0.2 m/s, the catch-up
					# servo the rest). The cross term is her travel off the line as it stood
					var perp2: Vector3 = vel - dir * v_par
					if launch_t >= 0.0:
						launch_t += h
						var lu := clampf((launch_t - LAUNCH_SWEEP_AT) / LAUNCH_PUSH, 0.0, 1.0)
						launch_tuck = 0.0     # (swim r9: no gather)
						if launch_t > LAUNCH_SWEEP_AT: v_par += LAUNCH_SHARE * v_top * 6.0 * lu * (1.0 - lu) / LAUNCH_PUSH * along * h
						if launch_t < LAUNCH_STROKE.x:     # (swim r9) her arms' stroke's push (its couple turns her: the attitude)
							var gu := launch_t / LAUNCH_STROKE.x
							v_par += (DIVE_STROKE if _dive_po else LAUNCH_STROKE.z) * v_top * 6.0 * gu * (1.0 - gu) / LAUNCH_STROKE.x * h     # (lever 5 r2: a dive's, a full pull)
						servo = smoothstep01(0.5, 1.0, lu)
						if lu >= 1.0: launch_t = -1.0; launch_tuck = 0.0
					# (swim r11) her travel off her line comes round as her bank holds the turn (its yaw part; climbing and diving
					# at the steering's own rate)
					var p_lat := _yaw_axis(dir) * perp2.dot(_yaw_axis(dir))
					perp2 -= p_lat * exp_k(rate * att_turn_auth, h) + (perp2 - p_lat) * exp_k(rate, h)
					var glide_c: float = c.glide_c
					# the speed the wave holds her at (its mean thrust against the drag there), a boost press' burst on top
					var v_goal: float = v_top * (c.kick_over.y if spr else c.kick_over.x) + kick_bonus
					v_par += v_goal * v_goal / glide_c * drive * along * h
					# STAND-IN (the catch-up servo). Root: with the water's drag alone her speed answers the stick in C / 2v
					# (over a second), and the game's launch out of a hover and its recovery after a bump were tuned on
					# Thalassa's servo (m02 steer_rate; tests T3, the hover-to-cruise feel). Far under the asked speed (10 %
					# and more) that servo still pulls. Owner: m02 motor. Removal: give the launch its own push-off (a
					# gather and a first hard kick drawn by the rig) and retune the starts on the wave's thrust alone.
					var catch_up: float = smoothstep01(0.10, 0.32, 1.0 - v_par / maxf(0.1, v_top)) * smoothstep01(0.15, 0.75, _kick_amp_x / maxf(0.2, _kick_amp_ref))     # (swim r6) ... and only as the legs take the kick up: the speed does not come before the kick
					# (swim r9) pushing off, the servo waits on her line twice over (along squared): round 9's push-off starts her
					# with the arms' stroke and the hips' first sweep, and the servo's pull while her trunk still stood 30-45 deg
					# off her line brought 3 m/s before she lay in it: the stream's hold (ATT_HOLD) then slapped her prone (a second
					# hump in the tip, 80 deg/s at 70 deg forward)
					# (swim r10; critique r9 fault 2: "speeds up with no visible cause", 0.34 -> 2.54 m/s in the tip while the
					# toes moved 10 cm) the cause is drawn now, not yet the force: the rig takes the motor's kick up through the
					# tip (body_rig SW_PO_DOL_S, its legs' wave by kick_intent), her toes sweep 24 cm through it (round 9: 12.6)
					# and her first downbeat lands 26 deg into her turn. Through the tip this servo is still the STAND-IN (by her
					# line's share to the fourth power, LAUNCH_SERVO_LINE). Retired there, with her speed from the downbeats'
					# drive alone, she lurched 5.8 m/s2 where it took over at the tip's end and her beats' surges (the downbeat's
					# thrust peaks at 6.3x its mean) shook the film camera 8-12 m/s2 (cam_push_acc, gate 4); a pull pulsed with
					# the beats did the same and broke the boost's and the turn's starts. Its pull still leads her second
					# downbeat by 0.2 s (swim.py po_steps_unled 1 of 2, INFO): open. Removal as above, and the push-off's
					# camera re-based on the beats' surges
					var al_s: float = pow(along, LAUNCH_SERVO_LINE) if _tip_t >= 0.0 else along
					if v_par < v_top: v_par += (v_top - v_par) * exp_k(rate * catch_up * servo * al_s, h)     # (attitude: as far as her body lies in her line)
					if v_par > 0.0: v_par /= 1.0 + v_par * h / glide_c     # water's drag, speed squared (exact for this step)
					vel = dir * v_par + perp2
				else:
					vel += (tv - vel) * exp_k(rate, h)
				var new_spd := get_speed()
				var soft_cap := (base_max + dive_bonus + slip_bonus) * 1.24
				if new_spd > soft_cap:
					vel *= lerpf(new_spd, soft_cap, exp_k(10.0, h)) / new_spd
				glide_ratio = lerpf(glide_ratio, 0.0, exp_k(8.0, h))
			else:
				# speed-adaptive glide-out: fast coasts glide, slow hover brakes crisply (hatch and dock precision)
				var cur := get_speed()
				var glide_blend := clampf((cur - c.cruise_speed * 0.45) / maxf(0.5, c.sprint_speed * 0.55), 0.0, 1.0)
				var eff_drag: float = lerpf(c.brake_drag, c.coast_drag, glide_blend * 0.85)
				glide_ratio = lerpf(glide_ratio, glide_blend, exp_k(6.5, h))
				if not c.thalassa_exact: _kick_step(h, false, false, false, 0.0)     # (kick oscillator) the wave runs down
				if c.thalassa_exact or not c.kick_drive:
					vel *= exp(-eff_drag * h)
				elif cur > 1e-6:
					# (swim r5) ROOT of "no glide" (critique r4: letting go braked her 5 -> 0.3 m/s in 0.6 s): Thalassa's
					# glide-out is a motor rule, an exponential brake of 2.7-4.8 /s (half her speed gone in 0.15-0.25 s),
					# not the water. Let go, she DRIFTS: the water's drag alone, speed squared over drift_c (her speed
					# halves in drift_c / v: 1.8 s from a boost, 2.6 s from a cruise), the kick easing out under it.
					# (swim r6) ROOT of the rear-up at the drift's end (critique r5 fault 1: "prone to upright in a second,
					# before the stick came back"): round 5 kept Thalassa's brake below 2 m/s (brake_drag 4.8 /s), which took
					# the glide's last 2 m/s away in under a second; the rig's hover pose follows her speed, so it arrived
					# in that second too. There is no brake now; nearly at rest her sculling hands still her (drift_still /s
					# below drift_still_v.y: station keeping is her own doing). Pulling back still brakes hard (the reversal
					# servo above, unchanged). Speed-squared part exact for the step, the rest taken at the step's mid speed.
					# (swim r7) the speed-squared drag's length is drift_len(): drift_c streamlined, shorter as her legs fold
					# and her body turns across her travel (the attitude block; round 6's drift_open, a linear drag by speed,
					# is gone): she slows, her legs sink, she rises, and rising into the float is what stops her
					var dl := drift_len()
					var v1: float = cur / (1.0 + cur * h / dl)
					var vm: float = 0.5 * (cur + v1 * exp(-drift_rate(v1) * h))
					v1 *= exp(-drift_rate(vm) * h)
					# (swim r8) ROOT of the broadside slide after letting go in a turn (her travel held its line while her body
					# turned on with the view, 60 deg across it at 1 m/s; her loose arms, the water's now, were blown off her
					# flank by it): the water's drag across her heading is a broadside body's (drift_c / (1 + DRIFT_BROAD)),
					# not the streamlined one's, so the cross-flow dies first and her travel comes round to her line, as a
					# slender body's does
					var rh := right_of(att_yaw)     # (swim r9: her body's broadside, not the view's)
					var v_lat := vel.dot(rh)
					var v_lat1 := v_lat / (1.0 + cur * h * maxf(0.0, (1.0 + DRIFT_BROAD) / float(c.drift_c) - 1.0 / dl))
					vel += rh * (v_lat1 - v_lat)
					vel *= v1 / cur
				if seabed_rest > 0.0 and not c.thalassa_exact:
					# (lever 5 r3) kneeling, her knees on the sand still her travel over it (they bear on it as the settle
					# comes in: its second half)
					var gk := exp(-REST_GRIP * smoothstep01(0.5, 1.0, seabed_rest) * h)
					vel.x *= gk; vel.z *= gk
				if get_speed() < 0.04:
					# (lever 5 r3: kneeling, her depth hold's slow last centimetres are not snapped away with her travel)
					if seabed_rest > 0.0 and not c.thalassa_exact: vel.x = 0.0; vel.z = 0.0
					else: vel = Vector3.ZERO
			# buoyant treading: holds the head at the waterline with a wave bob
			if treading and c.thalassa_exact:
				vel.y += ((tread_y - pos.y) * 16.5 - vel.y * 5.8) * h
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
				vel.y += ab * h
			if not c.thalassa_exact and is_finite(floor_h):
				# (lever 5) whatever moves her toward the sand (a drift, a let-go descent, a current), she does not run into it:
				# toward the plane she means no faster than her height over it allows, under it she rises to it (floor_v_min);
				# the plane moving with the floor's slope under her travel (_floor_rate, fed forward; carried through the tick)
				var fh_now := body_centre_y() - (_floor_plane_y + _floor_rate * float(i_sub) * h)
				var vmin := _floor_rate + floor_v_min(fh_now)
				var vc := floor_centre_vy()     # (her centre's: turning about her eye, it swings)
				if vc < vmin: vel.y += (vmin - vc) * exp_k(FLOOR_K, h)
				# keeping her trim, let go, she holds her depth (her sculling hands), and under the plane she rises to it over
				# FLOOR_T, critically damped (FLOOR_HOLD_K): no float up past it. Pressing toward the sand (the descend button
				# held once the dive is done) she settles onto it from above as well: she skims the sand. Held to the plane she
				# moves with it (_floor_rate); over it, not pressing, she holds her depth as the floor falls away.
				# STAND-IN (lever 5 r2: the trim's depth hold). A servo on her vertical speed stands for the work that holds a
				# diver's depth: her sculling hands' lift and her neutral buoyancy, trimmed by breath. Root: the motor has no
				# vertical force from her hands (the rig draws the trim's sculls, body_rig SW_TRIM_SCULL, as a pose) and no
				# breath-varied buoyancy (m29); with them this servo would be the sculls' lift answering her depth error
				if floor_trim > 0.0 and not has_input:
					var ft := lerpf(FLOOR_T, REST_HOLD_T, seabed_rest)     # (lever 5 r3: settling onto her knees she is at the kneel's height as the settle completes)
					var vg := (_floor_rate - fh_now / ft) * (1.0 if fh_now < 0.0 else floor_press)
					vel.y += (vg - vel.y) * exp_k(FLOOR_HOLD_K * FLOOR_T / ft * floor_trim, h)
			if has_input:
				swim_phase += h * (10.6 if spr else 6.2)
		else:
			if not c.thalassa_exact: _kick_step(h, false, false, false, 0.0)     # (kick oscillator)
			# above water: buoyant arc, gravity plunge, dolphin breach
			vel.x += a.x * (4.5 if enclosed else 10.0) * h
			vel.z += a.z * (4.5 if enclosed else 10.0) * h
			vel.y -= 15.5 * h
			if not enclosed and pos.y < surf_y + BREACH_BAND and jump_held and (c.thalassa_exact or breach_armed):
				vel.y = maxf(vel.y, 5.8)
				if not c.thalassa_exact and vel.y >= 5.8 - 1e-4: breach_armed = false
			var air_drag := exp(-0.8 * h)
			vel.x *= air_drag; vel.z *= air_drag
			# airtime is brief in Thalassa's open sea; held under a ledge at the surface it is not, and 10 m/s2 with 0.8
			# drag would run to 12.5 m/s. Same soft cap as the swim branch.
			var hz := Vector2(vel.x, vel.z)
			var air_cap: float = c.sprint_speed * 1.24
			if hz.length() > air_cap:
				hz *= lerpf(hz.length(), air_cap, exp_k(10.0, h)) / hz.length()
				vel.x = hz.x; vel.z = hz.y

		if not c.thalassa_exact:
			# (attitude) her body's pitch, from the water's forces and her kick (see the attitude block). Kicking her way
			# forward she steers into the line she asks for (the input's direction), firmly once the kick is taken up at all.
			var k_att := smoothstep01(0.0, 0.35, _kick_amp_x) if kick_live else 0.0
			# (swim r9) pushing off, her kick's steering comes with her first downbeat: the arms' stroke starts her tip alone
			# (round 9's first try steered from the stick, the kick's critically damped pull toward her line with the stroke
			# on top: 75 deg/s 0.6 s in, 10 -> 80 deg in 1.07 s)
			if launch_t >= 0.0: k_att *= smoothstep01(LAUNCH_STEER.x, LAUNCH_SWEEP_AT + LAUNCH_PUSH, launch_t)
			if _tip_t >= 0.0 and a.length() > 1e-3: k_att *= lerpf(LAUNCH_STEER.y, 1.0, att_along(a.normalized()))
			var goal := asin(clampf(a.y / a.length(), -1.0, 1.0)) if a.length() > 1e-3 else att_pitch
			if _tip_t >= 0.0:
				_tip_t += h
				if _tip_t >= 3.5 or (_tip_t > LAUNCH_STROKE.x and absf(wrapf(goal - att_pitch, -PI, PI)) < 0.05):     # (swim r9) the tip's clock runs until she lies in her line
					_tip_fin_d = wrapf(_tip_goal - _tip_from, -PI, PI)     # (r3c) where it ended, for its published progress to ease on from
					_tip_fin_rem = clampf(wrapf(_tip_goal - att_pitch, -PI, PI) * signf(_tip_fin_d), 0.0, absf(_tip_fin_d))
					_tip_t = -1.0; _tip_fin = 0.0
			elif _tip_fin >= 0.0:
				_tip_fin += h
				if _tip_fin >= TIP_FIN_T: _tip_fin = -1.0
			var att0 := att_pitch
			# (lever 5) let go over the sand (FLOOR_ZONE) and lying along it, she keeps her trim: her line's hold goes on, its
			# goal the floor's level along her heading (as her kick gives way, the hold passes to the trim: no gap for
			# buoyancy's couple to nod her up). Upright there (TRIM_UP) the float rights her as before
			var w_t := 0.0
			if underwater and is_finite(floor_h):
				w_t = _floor_zone * (1.0 - smoothstep01(TRIM_UP.x, TRIM_UP.y, att_pitch)) * (1.0 - k_att) * (1.0 - clampf(surface_tread_blend, 0.0, 1.0))
			floor_trim = w_t
			var k_hold := k_att + w_t
			if w_t > 1e-4: goal = (k_att * goal + w_t * (_floor_slope + KNEEL_PITCH * rest_ready)) / k_hold     # (lever 5 r3: kneeling, her trunk inclined forward over her hands; r3b: from the readying on)
			# (swim r10; critique r9 fault 6: an early nod, the righting rate up to 13 deg/s 0.35 s after letting go and back
			# to 6 by 0.9 s before the main rise) ROOT: letting go dropped her kick's steering in one tick, and buoyancy's
			# couple, which her steering holds off, came in whole: her trunk sprang up toward the stream's balance and then
			# waited on her slowing. Her hold on her line eases out over ATT_LET_S as her last kick finishes
			_k_line = k_hold if k_hold >= _k_line else lerpf(_k_line, k_hold, 1.0 - exp(-h / ATT_LET_S))
			# (swim r10; critique r9 fault 6: "hip and knee in lockstep ... the fold reads as a sit rather than a pike") ROOT:
			# let go, her knees were left wholly to the shins' weight and the flow, which bent them as fast as her hips
			# folded. Coasting she keeps her knees long under her folding hips (SETTLE_KNEE), and gives it up as she rises
			# into the float, whose legs are relaxed (lever 5: and not in trim, whose knees are bent)
			_pike_k = SETTLE_KNEE.y * (1.0 - smoothstep01(SETTLE_KNEE_UP.x, SETTLE_KNEE_UP.y, att_pitch)) * (1.0 - w_t * _trim_leg_w) if (underwater and not kick_live and launch_t < 0.0) else 0.0
			var lg := _leg_goal(k_att)
			_leg_hold = lg.z if not pushing_off() else 0.0     # (lever 5 r2: a dive's push-off's legs are the chain's to its end, pushing_off)
			# (lever 5) in trim she holds her legs (TRIM_LEGS): her hold passes from the kick to the trim with no gap (a gap
			# let her relaxed hips fold her thighs under her, her toes swinging down to the sand as she let go), and her knees
			# bend into it gently as she slows, each leg its own, the feet coming up (_trim_fold_step). The rig draws the chain's bend (_leg_hold is the kick's)
			_trim_fold_step(h, w_t)
			if w_t > 1e-4:
				var zt := TRIM_LEGS.z * w_t * lerpf(TRIM_RUN_HOLD, 1.0, _trim_leg_w)     # (lever 5 r2: still running she holds her legs only lightly, long, and they sink a little under her line; she takes them into her trim as she folds them, _trim_fold_step)
				var kn := lerpf(lg.y, TRIM_LEGS.y, _trim_leg_w)
				var tl := Vector2(TRIM_LEGS.x, kn).lerp(kneel_legs(), rest_legs)     # (lever 5 r3) kneeling, her legs go to the kneel's (r3b: readying, as she has room for them, rest_legs)
				zt = lerpf(zt, w_t, maxf(rest_legs, _refold_t / REST_REFOLD))     # (r3b: risen out of it she holds her legs long behind her, REST_REFOLD)
				lg = Vector3((lg.z * lg.x + zt * tl.x) / (lg.z + zt), (lg.z * lg.y + zt * tl.y) / (lg.z + zt), minf(1.0, lg.z + zt))
			# (r3b) readying, settling and rising out of it her legs follow the kneel's goal as it moves (its rate fed to her
			# muscle's damping: a motion she means, not a place she is pulled to; unfed they trailed it 0.1-0.15 s, and rising
			# out of it the knees were still bent 34 deg 0.8 s on)
			var lg_v := Vector2.ZERO
			if rest_ready > 0.0 or _rest_lg_live:
				lg_v = (Vector2(lg.x, lg.y) - _rest_lg_prev) / h if _rest_lg_live else Vector2.ZERO
				lg_v = lg_v.limit_length(REST_LEG_V)
			_rest_lg_live = rest_ready > 0.0
			_rest_lg_prev = Vector2(lg.x, lg.y)
			_att_step(h, _k_line, goal, underwater, lg, lg_v)
			att_live = lerpf(att_live, 1.0 if underwater else 0.0, exp_k(4.0, h))
			# (swim r9) her heading and bank: she steers while the stick is held in the water (see the block; swim r10: the
			# view's turn and her steering are taken once a tick, before the sub-steps)
			_att_turn_step(h, att_steer, yaw_i, _view_rate, underwater)
			# (swim r8) she turns about her centre of mass, ATT_PIVOT behind her eye (the motor's place) along her body: in
			# open water, where the rig draws her pitch from this attitude (off the sand and the surface's tread it levels
			# her itself, as body_rig near_bottom: the clearance she will have 0.9 s on, sinking)
			var clear := (pos.y - fy_pv + minf(0.0, vel.y) * 0.9) if is_finite(fy_pv) else 99.0     # (swim r10: the floor under her taken once a tick)
			# (lever 5) near the sand her attitude is hers while she kicks or keeps her trim (floor_own): the rig draws it
			# there too, so she turns about her centre there as well
			floor_own = lerpf(maxf(1.0 if kick_live else 0.0, w_t), floor_own, exp(-h * FLOOR_OWN_K))
			att_pivot_w = att_live * maxf(smoothstep01(0.68, 1.95, clear), floor_own) * (1.0 - clampf(surface_tread_blend, 0.0, 1.0))
			# (kicking her way, the rig's travelling wave carries her trunk's and head's small swings: the motor's line is the
			# head's then, as in round 7; her big turns, the push-off's tip and the settle, are about the centre)
			if _tip_t < 0.0: att_pivot_w *= 1.0 - k_att
			var fh0 := forward(yaw_i, 0.0)
			pos += (fh0 * (cos(att_pitch) - cos(att0)) + Vector3.UP * (sin(att_pitch) - sin(att0))) * (ATT_PIVOT * att_pivot_w)
		pos += vel * h
	if not c.thalassa_exact: att_roll_acc = (att_roll_rate - rr0) / sdt     # (swim r9: the rig's roll spring is fed it; swim r10: over the whole tick)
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
	if not c.thalassa_exact and c.kick_drive: kick_roll = 0.0     # (kick oscillator) the body rolls with its own kick (the rig's), not on swim_phase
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

## (kick oscillator) the view's bob rides the body's wave, a little down from the head (exact: swim_phase)
func _bob_wave(quarter: bool = false) -> float:
	if config.thalassa_exact or not config.kick_drive: return cos(swim_phase) if quarter else sin(swim_phase)
	return kick_wave(0.35 if quarter else 0.10) * 0.6

## (lever 5 r2) m, world: the view's idle heave and surge (get_camera_transform's, without the kick's bob): the view
## floats on it, her body does not when she holds her depth herself (body_rig: keeping her trim over the sand)
func get_idle_heave(total_time: float) -> Vector3:
	var sw: float = config.sway_scale
	var spd_n := clampf(get_speed() / 12.0, 0.0, 1.0)
	var idle_n := 1.0 - clampf(spd_n * 1.15, 0.0, 1.0)
	var depth: float = maxf(0.0, config.surface_y - pos.y) if config.has_surface else 12.0
	var chop := clampf(1.0 - depth / 3.5, 0.0, 1.0) if config.has_surface else 0.0
	var amp := (0.85 + chop * 0.75) * sw
	var heave := (sin(total_time * 1.12) * 0.048 + sin(total_time * 0.59 + 1.4) * 0.028) * (0.35 + 0.65 * idle_n) * amp
	var surge_r := (sin(total_time * 0.73 + 0.6) * 0.036 + cos(total_time * 0.41) * 0.020) * idle_n * amp
	var surge_f := cos(total_time * 0.52 + 2.1) * 0.026 * idle_n * amp
	var uw := 1.0 - clampf(ground_walk_blend, 0.0, 1.0)
	return (right_of(yaw) * surge_r + forward(yaw, 0.0) * surge_f + Vector3.UP * heave) * uw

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

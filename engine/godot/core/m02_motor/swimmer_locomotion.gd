## M02 Swimmer locomotion, core 0.2.0: GDScript port of Gary's Thalassa v20.19 core/swimmer-physics.js
## (SwimmerLocomotion / Swimmer6DOF). Logic, tuning and behaviour are kept line for line; only the language and the
## seams changed. pos is the EYE point (as in Thalassa). Engine-agnostic: the adapter hands in an env dictionary of
## Callables (all optional, Thalassa's NULL_ENV defaults apply when missing):
##   floor_height(x, z) -> float (or -INF)      terrain_normal(x, z) -> Vector3
##   local_surface(pos) -> {enclosed: bool, surface_y: float} or {}   water_current(pos, t) -> Vector3
##   resolve_collisions(pos, vel, radius, grounded) -> {pos, vel, impact}   on_splash(pos, impact, into_water)
##   wall_ahead(motion) -> {d: m her swim shape travels along motion before it meets something, n: its normal,
##     skin: m off the surface at which the adapter's collision holds her} or {}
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

const SHORE_EYE_W := 16.0       # rad/s: on her feet the eye follows its standing height critically damped at this (a 30 cm step: 90 % in 0.24 s, 77 m/s2 at most; see _update_shore; body_rig ground_follow goes by it too)
var _shore_eye_v := 0.0         # m/s: its speed in that follow
var _shore_slope := 0.0         # m/s: the floor's rise under her as she walks a slope (eased; a step of the floor is not a slope)

## (drawn frames) the floor's rate of rise under a walker, eased over 0.04 s: 'd_floor' its change this tick, 'v' her
## speed over the ground. A change steeper than she could walk (60 deg) is a step, a ledge: no slope
static func slope_rate(rate: float, d_floor: float, v: float, dt: float) -> float:
	var raw := d_floor / dt if absf(d_floor) <= v * dt * 1.75 + 1e-4 else 0.0
	return rate + (raw - rate) * (1.0 - exp(-dt / 0.04))

## (drawn frames) x and its speed v follow 'goal' critically damped at w rad/s over dt (exact): Vector2(x, v).
## A slope's follow trails it by 2 / w s; lead the goal by rate x (2 / w - 1 / 18) and it trails a slope as the first
## order 18 /s follow it replaces did (the legs and the feet's checks are tuned to that), while a step is eased
static func follow_crit(x: float, v: float, goal: float, w: float, dt: float) -> Vector2:
	var e := x - goal
	var tmp := (v + w * e) * dt
	var ex := exp(-w * dt)
	return Vector2(goal + (e + tmp) * ex, (v - w * tmp) * ex)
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
	"floor_skim": 0.265,       # (lever 1b) m: FLOOR_SKIM on this body: the body sets it from its arm's reach (adapters/godot/player_body.gd)
	"land_accel": 6.5,         # (motion10 r2) m/s^2: the most her legs change her velocity on land, speeding up or turning (0.66 g)
	"land_brake": 4.5,         # (motion10 r2) m/s^2: and coming to a stop with the stick let go (0.46 g: two to three steps from a run)
	"thalassa_exact": false,   # true: the JS exactly (golden test); false: the FIX lines below run
	"mode_entry_fault": false, # (motion10 r2) planted fault: a ride's latch its one time whatever she has to turn (tests --fault modeentry)
	"ground_stop_fault": false, # (motion10 r2) planted fault: the standing capsule put into the sloping floor the tick she grounds (adapters/godot/player_body.gd; tests --fault groundstop)
	"mode_pitch_fault": false, # (motion10 r1) planted fault: main's structure, her attitude set plumb the tick she grounds and frozen through a ride (tests --fault modesnap)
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
# (26 Dec 2026, Gary: "The sideways walk in the aquarium is bad") on her feet the girl turns the way she walks, as people do at a walking pace, instead of
# stepping sideways and backwards at it with her front to the view. Set by body_rig.gd where recorded people walk; the view keeps its own yaw: view_yaw().
var land_turn := false
var face_view := false             # an act (coming to a seat) places her by the view
var land_off := 0.0                # rad: her body's yaw past the view's
var land_v := 0.0                  # rad/s
var land_rate := 0.0; var land_was := 0.0      # rad/s: the part of shore_yaw_rate that is her own turning, not the view's
var land_stood := false; var land_anchor := 0.0; var land_round := false      # standing: the view she stopped at, and whether she is coming round to a new one
const LAND_TURN_HL := 0.16         # s: half-life of the turn
const LAND_TURN_MAX := 6.5         # rad/s: about what people reach turning round in their stride
const LAND_FREE := 0.5             # rad: standing, the view may go this far round her before her feet follow (her head goes first)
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
var asked := 0.0            # 0..1: how far the stick is held in this step, up and down not counted (input_mag: how far she has taken it all up)
var turn_rate_smooth := 0.0
var surface_tread_blend := 0.0
var fall_v := 0.0            # (motion10 r2) m/s, summed and never reset: the speed her weight alone has given her, falling out of the water (all of her takes it alike: the body feels none of it, body_rig's felt acceleration)
var tread_now := false      # (motion10 r2) the surface holds her this step (the tread's band, _update_swim's 'treading')
var tread_bound := false    # (motion10 r2) and she is making for it: ascend held with her breach spent (under the band after a fall she comes back up into it)
var tread_would := false    # (motion10 r2) and would, were her eye in the band: over the water, what she is falling back to (the body lies toward it, body_rig "air take")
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
var shore_leg_accel := 0.0     # (motion10 r2) m/s^2: the rate her legs are changing her velocity at while that is all they give (land_accel / land_brake binding this step), else 0: for the body's look ahead
var shore_leg_cap := 0.0       # m/s^2: the bound itself, as it stands for what she is asked now (0: none), and
var shore_leg_k := 0.0         # 1/s: the rate her velocity closes on the one asked for under that bound (the lag): the law the body foresees her by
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
var jump_ready := Vector2(0.072, 0.072)      # s from the button to leaving the ground, from a stand and in a run (the body's recorded jumps ask for their own: people_jump.gd)
var shore_jump_ready := 0.072
var land_sprint := 0.0             # m/s: how fast she runs with the button all the way down (0: the jog is her fastest); set by a body that has recorded sprints
var land_sprint_w := 0.0
const SPRINT_LOOK := 0.7           # s ahead she looks for the water's edge
const SPRINT_S := 0.6              # s from the jog to the sprint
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
const WALL_BRAKE := 15.0     # m/s2: she brakes this hard at most for rock in her way (3.2 m/s: 0.34 m, 0.21 s; see _update_swim)
const WALL_SEE_V := 0.3      # m/s: under this she does not look (a touch at this speed is no stop)
const BREACH_PUSH_S := 0.20 # s: the breach's push (her last kick through the surface) gives its speed over this (see _update_swim)
const BREACH_KICK := 2.4    # m/s: what her last kick through the surface adds to the speed she brings (3.4 from her swim up + 2.4 = Thalassa's 5.8)
var _breach_t := -1.0       # s into a breach's push and rise (-1: none)
var _breach_acc := 0.0      # m/s2: the push's lift while it lasts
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
	var by_jet := jets and boost
	if jets: boost = false; press = false     # (her jets) the button is the jets', her legs do not hurry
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
		if jets and jet_carry > 0.0:     # (her jets) one good kick as they light, then a ripple runs down her resting legs
			var good := by_jet and _jet_kick < JET_KICK.w
			amp_goal *= lerpf(1.0, JET_KICK.x if good else JET_KICK.y, jet_carry)
			if good: hz_goal = lerpf(hz_goal, JET_KICK.z, jet_carry)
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
		# (swim r8) and so does its planned tip.
		# ROOT (drawn frames, check_drawn D1: B27 at 1.04 s, head and neck 24 mm against the pelvis in one tick as she left
		# the water 1.03 s into a push-off's tip): a tip cut short (the stick let go, the surface) was dropped with its
		# published progress, which stepped from where it was (0.5) to 1, and the rig brought the kick's wave into her
		# trunk by it in that tick (_sw_wave_w 0.09 -> 0.60). r3c eased the progress on when a tip ended on its own; a tip
		# cut short ends the same way (and this ran every tick she was not kicking, so it also cut that ease short)
		if _tip_t >= 0.0:
			_tip_fin_d = wrapf(_tip_goal - _tip_from, -PI, PI)
			_tip_fin_rem = clampf(wrapf(_tip_goal - att_pitch, -PI, PI) * signf(_tip_fin_d), 0.0, absf(_tip_fin_d))
			_tip_t = -1.0; _tip_fin = 0.0
		launch_tuck = maxf(0.0, launch_tuck - sdt / 0.30)
	return kick_thrust(amp_ref, hz_goal) if want else 0.0
# ---- kick oscillator (END)

# ---- her stroke's push (27 Dec 2026; BEGIN). Only while a body with drawn strokes feeds it (feel_stroke); 0 leaves every line as it was.
## Gary on a film of her: "like a drone flying. Almost as if she's moving in zero gravity"; "Gravitas and weight and sway".
## ROOT: the arms' pull and the frog kick were drawn over a motor that knew nothing of them. What drove her was the dolphin
## kick's oscillator (0.62-0.80 Hz, unseen under the stroke) and the catch-up servo, so over the drawn stroke her speed was
## flat (1.82-1.95 m/s from its pull to its glide): the limbs moved, she was carried. Now what is drawn is what drives her:
## the pull and the kick push, between them only the water acts on her (it slows her, she sinks a little on the ride and the next pull lifts
## her), a climb is work and a dive gives speed, and her travel comes round after her body in a turn.
const STROKE_PULL := Vector3(0.75, 0.23, 0.45)   # of the stroke (u, 0 the pull's end): where the hands sweep back (measured on the drawn pose: their backward speed squared), how long, their share of the push
const STROKE_KICK := Vector3(0.00, 0.18, 0.55)   # ... and the feet's whip
const STROKE_C := Vector2(4.6, 8.0)              # m: the water's drag length at 1.5 m/s .. at her cruise: what a person's glide loses (a diver's is ~4 m), longer at speeds no child swims
const STROKE_WEIGHT := 0.22                      # of her stroke's push: what the water does not carry of her, straight up or down (a climb costs her a tenth of her speed, a dive gives her as much)
const STROKE_HEAVE := Vector2(0.040, 0.05)       # m, u: she rides so far over and under her line, highest there (the pull lifts her, the ride lets her sink)
const STROKE_TURN := Vector2(0.45, 0.50)         # of the carve and of the steering across her line that are left: she drifts out of a turn, a body with mass
var stroke_w := 0.0        # 0..1: the drawn stroke's share of her pose
var stroke_u := 0.0        # where in it
var stroke_rate := 0.0     # 1/s
var pace := 0.0            # m/s: her speed over the last stroke or so
var stroke_lack := 0.0     # 0..1: how far her pace is under what she asks for

## (27 Dec 2026) From rest she turned like a compass needle: round her own head, from nothing to 120 deg a second in a fifth of a second, her boots swinging
## 0.8 m round it. A body in a thick suit has to be set turning, and it turns about its middle: her head goes into the turn as her legs go out of it.
const HEFT_TURN := Vector2(4.5, 2.6)         # rad/s2 she can be set turning with at rest (stopping is the servo's, as before), rad/s at most
const HEFT_STOP := 9.0     # rad/s2: her turn from rest is stopped, or turned back, with at most this (the water on her whole length)
const HEFT_STILL := Vector2(0.3, 1.5)        # m/s: at rest under x; over y her turn is her swimming's, as before
var turn_by_hand := 0.0    # 0..1: it is her hands that turn her (body_rig.gd scull): then she is set turning only as hard as they push
var turn_push := 0.0       # 0..1: their push now
const TURN_HANDS := 1.12   # how hard a scull at its strongest sets her turning, of HEFT_TURN.x
const TURN_LEGS := 0.12    # of that: what her legs and trunk do alone
var _comes_round := 0.0    # ... and a little after: till she lies in her way
const ROUND_FADES := 0.8   # s
func feel_turn(by_hand: float, push: float) -> void: turn_by_hand = by_hand; turn_push = push
var heft := false          # a body with weight (body_rig.gd); false leaves every line as it was

## 0..1: how far she turns from rest
func heft_still() -> float: return 1.0 - smoothstep01(HEFT_STILL.x, HEFT_STILL.y, vel.length()) if heft else 0.0

func feel_stroke(w: float, u: float, rate: float) -> void:
	stroke_w = 0.0 if config.thalassa_exact else clampf(w, 0.0, 1.0); stroke_u = u; stroke_rate = rate

## (28 Dec 2026) her arms push her back and sideways too (body_rig.gd ways): their share of her way, how hard they press now (mean 1 over a round), and how much of her speed goes and comes with it
var wish := Vector3.ZERO   # which way the stick asks her to swim (world, unit); nothing: it does not
var ways := false          # a body whose arms do (body_rig.gd); false leaves every line as it was
var way_w := 0.0
var way_push := 1.0
const WAY_SWELL := 0.17    # of her speed: what the hands' press gives and their coming back costs, before her body's mass smooths it
func feel_way(w: float, push: float) -> void: way_w = 0.0 if config.thalassa_exact else clampf(w, 0.0, 1.0); way_push = push

## (28 Dec 2026, Gary: "When idling, the girl should slowly sink and then that's when the little kicks fire. Now the kicks have no job.")
## ROOT: at rest nothing pulled her down, so nothing had to hold her up: her small kicks went off by a clock, over a body that hung there as if nailed to the water. Now she is a little heavier than
## the water she takes the place of: she sinks, slower while her lungs are full, faster once she has breathed out, and her feet kick her up again to where she wants to be (body_rig.gd foot_water:
## it sees how far she is under it, rest_sag, and its kicks push here as hard as they are drawn).
const REST_WEIGHT := 0.050   # m/s2: what the water does not carry of her: 0.5 % of her weight, 180 g (the water at her hands and suit, drift_still, lets her sink at some 6 cm a second with it)
const REST_BREATH := 0.045   # m/s2 per unit of breath (centred): a calm deep breath, a quarter of a litre each way
const REST_KICK := 0.34      # m/s2 while her small kicks are at their fullest, on average
const REST_TAKES := 0.6      # s: her weight comes so softly as she comes to rest, and goes so when she sets off
var rest_kicks := false      # a body whose feet hold her up (body_rig.gd); false leaves every line as it was
var rest_w := 0.0            # 0..1 how much she hangs in open water with nothing to do
var rest_push := 0.0         # her small kicks' push now (mean 1 at their fullest)
var rest_sag := 0.0          # m she is under the depth she wants to keep
var _rest_g := 0.0
func feel_rest(w: float, push: float) -> void: rest_w = 0.0 if config.thalassa_exact else clampf(w, 0.0, 1.0); rest_push = push
func _rest_step(h: float, still: bool) -> void:
	_rest_g = move_toward(_rest_g, rest_w * (1.0 - clampf(floor_trim, 0.0, 1.0)) if still and rest_kicks else 0.0, h / REST_TAKES)
	vel.y += _rest_g * (REST_BREATH * feel_breath - REST_WEIGHT + REST_KICK * rest_push) * h
	rest_sag = 0.0 if _rest_g <= 0.0 else clampf(rest_sag - vel.y * _rest_g * h, -0.6, 0.6)      # (what she has sunk, not where her eye is: as she comes upright her head rises by half a metre)

static func _bell(x: float) -> float: return 30.0 * x * x * (1.0 - x) * (1.0 - x) if x > 0.0 and x < 1.0 else 0.0

## how hard the drawn stroke pushes at u, mean 1 over a stroke
static func stroke_push(u: float) -> float:
	return STROKE_PULL.z / STROKE_PULL.y * _bell((fposmod(u, 1.0) - STROKE_PULL.x) / STROKE_PULL.y) + STROKE_KICK.z / STROKE_KICK.y * _bell((fposmod(u, 1.0) - STROKE_KICK.x) / STROKE_KICK.y)
## (28 Dec 2026) ... and with small fast kicks between (body_rig.gd foot_water): they carry her on while her hands come back, for this much of the whole
var feet_share := 0.0      # 0: a body whose feet rest between two strokes leaves every line as it was
func _stroke_drive(u: float) -> float:
	if feet_share <= 0.0: return stroke_push(u)
	var x := fposmod(u, 1.0); return lerpf(stroke_push(u), smoothstep01(0.17, 0.25, x) * (1.0 - smoothstep01(0.52, 0.66, x)) / 0.38, feet_share)
# ---- her stroke's push (END)

# ---- the jets on her backpack (27 Dec 2026; BEGIN). Only while a body that carries them says so (jets); off leaves every line as it was.
## Gary: "move on to how thrusters fit into swimming. Good seamless transitions".
## ROOT: her speed-up was a bigger dolphin kick with a catch-up servo behind it: 4.4 -> 5.8 m/s in a tenth of a second at every
## downbeat, sagging to 4.5 between them, a brake of 6 m/s2 as the button came up, and nothing at all for 1.5 s out of a
## hover. The pack drawn on her back pushed nothing; it only followed her speed. Now its two jets are what pushes: a fan
## with a speed of its own (it spins up, it runs down), its push by the square of that, along her body.
## Two gears, by how far the button is pressed: lightly, they help her strokes along (jet_n JET_HELP); further, they carry
## her (jet_lead) and her arms and legs rest in the stream, but for one good kick as they light.
const JET_PUSH := Vector2(4.9, 2.78)         # m/s2 at full spin: standing still, and at sprint_speed, where it is just what the water takes from her (a fan pushes less the faster the water already comes to it)
const JET_HELP := Vector2(0.42, 0.60)        # of full speed: the fan helping her strokes, button at 0.28 .. JET_GEAR.y
const JET_LEAD := Vector2(0.93, 1.0)         # and carrying her, .. button all the way
const JET_GEAR := Vector2(0.56, 0.66)        # of the button: from help to lead above the second, back under the first
const JET_SPIN := Vector2(0.10, 0.24)        # s: the fan up, and down
const JET_SURGE := Vector3(2.2, 0.30, 1.1)   # m/s2 more as they light (still water in the ducts), s it fades over, s till they have it again
const JET_KICK := Vector4(0.95, 0.24, 1.25, 0.70)     # of her kick: the one good one as her last stroke is done, and the ripple left while they carry her; Hz and s of the good one
const JET_LEAN := 0.42                       # of their push while her body still stands across her way (they turn her into it)
const JET_CARRY := 1.12                      # x the cruise: slower than this her own swimming takes over again
var jets := false          # she carries them and they work
var jet_want := 0.0        # 0..1: the fan speed asked for
var jet_n := 0.0           # 0..1: and what it has
var jet_lead := false      # they carry her: no strokes
var jet_carry := 0.0       # 0..1: how much of her way is theirs (and the glide's after them), not her kick's
var jet_lit := 99.0        # s since they last took over
var _jet_kick := 99.0      # s into the kick that goes with it (it waits for her stroke's end)
var _jet_full := 1.0       # the surge they have ready
var _jet_surge := 0.0

## what the button asks of them, once a tick
func _jet_ask(on: bool, amount: float) -> void:
	var was := jet_lead
	jet_lead = on and amount > (JET_GEAR.x if jet_lead else JET_GEAR.y)
	jet_want = 0.0 if not on else (lerpf(JET_LEAD.x, JET_LEAD.y, smoothstep01(JET_GEAR.y, 0.95, amount)) if jet_lead else lerpf(JET_HELP.x, JET_HELP.y, smoothstep01(0.28, JET_GEAR.y, amount)))
	if jet_lead and not was:
		_jet_surge = _jet_full; _jet_full = 0.0; jet_lit = 0.0; _jet_kick = -1.0
		if sprint_burst_cd <= 0.0: sprint_burst_cd = float(config.burst_cooldown)     # (the bubbles and the pad's rumble listen for it)

## a step of the fan; m/s2: their push now
func _jet_step(h: float) -> float:
	jet_lit += h
	if _jet_kick >= 0.0 or stroke_w < 0.8: _jet_kick = maxf(_jet_kick, 0.0) + h
	jet_n += (jet_want - jet_n) * exp_k(1.0 / (JET_SPIN.x if jet_want > jet_n else JET_SPIN.y), h)
	if jet_n < 0.002 and jet_want <= 0.0: jet_n = 0.0
	_jet_surge *= exp(-h / JET_SURGE.y)
	if not jet_lead: _jet_full = minf(1.0, _jet_full + h / JET_SURGE.z)
	return jet_n * jet_n * (lerpf(JET_PUSH.x, JET_PUSH.y, get_speed() / float(config.sprint_speed)) + JET_SURGE.x * _jet_surge)
# ---- the jets on her backpack (END)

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

## (motion10 r1; critique r0 fault 1: "mode changes snap the whole body upright in 3 to 8 frames") ROOT: her attitude was
## a state of the motor in open water only. The tick she grounded it was SET plumb and at rest (att_pitch = PI/2,
## att_rate = 0) and through a ride it stood frozen at whatever she floated at before the latch. Each of those modes'
## poses drew its own trunk and a blend weight carried her from one to the next (body_rig). Her attitude is one state
## through the ground and a ride now: where the motor does not move it itself
## (her legs stand her up on the ground, a creature she holds carries her) the body tells it what it is (as feel_body:
## the rig draws the one trunk pitch, body_rig "mode pitch"), so the water takes her on from the attitude and the turn
## she has, whatever she did before.
## 'pitch' rad, 'rate' rad/s. 'held' (a ride): the creature carries her streamlined, her legs along her line, facing as
## it does ('heading' rad).
var _att_felt := false
func feel_attitude(pitch: float, rate: float, held := false, heading := NAN) -> void:
	if bool(config.thalassa_exact) or bool(config.mode_pitch_fault): return
	att_pitch = pitch; att_rate = rate
	_att_felt = true
	if held:
		leg_h = LEG_KICK.x; leg_k = LEG_KICK.y; _leg_hv = 0.0; _leg_kv = 0.0; att_fold = 0.0
		att_live = 1.0; _tip_t = -1.0; _tip_fin = -1.0
		if is_finite(heading):
			att_yaw = heading; att_yaw_rate = 0.0; att_roll = 0.0; att_roll_rate = 0.0; att_roll_acc = 0.0; _view_yaw0 = heading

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
	if launch_t >= 0.0 and _launch_palms:
		# (r4 launch) off her palms: she gathers (LAUNCH_GATHER, in over LAUNCH_GATHER_S from the stick), then her first
		# downbeat sweeps the gather out into her line over PALM_PUSH (a minimum-jerk drive), firmly
		var gw := smoothstep01(0.0, LAUNCH_GATHER_S, maxf(0.0, _gather_t))
		var lu := clampf((launch_t - LAUNCH_SWEEP_AT) / PALM_PUSH, 0.0, 1.0)
		var mj := lu * lu * lu * (10.0 + lu * (-15.0 + 6.0 * lu))
		return Vector3(lerpf(LAUNCH_GATHER.x, LEG_KICK.x, mj), lerpf(LAUNCH_GATHER.y, LEG_KICK.y, mj), lerpf(LAUNCH_GATHER.z * gw, 1.0, smoothstep01(0.0, 0.3, lu)))
	if launch_t >= 0.0:
		# (swim r9) her hips drive her legs into her line, in over LAUNCH_HIP_S; her knees follow through the chain
		var kw := smoothstep01(LAUNCH_SWEEP_AT, LAUNCH_SWEEP_AT + LAUNCH_PUSH, launch_t)
		_leg_knee_w = lerpf(LAUNCH_KNEE_SHARE, 1.0, kw)
		return Vector3(LEG_KICK.x, LEG_KICK.y, maxf(k_att, smoothstep01(0.0, LAUNCH_HIP_S, launch_t)))
	return Vector3(LEG_KICK.x, LEG_KICK.y, k_att)

## steps her attitude and her legs over sdt (see the block's notes). 'kick' 0..1: how far she has taken up the kick she
## asks for; 'goal' rad: the pitch of the line she asks for; 'water' false in the air (no buoyancy, no flow: she keeps
## her turn); 'lg' her legs' goal (_leg_goal)
func _att_step(sdt: float, kick: float, goal: float, water: bool, lg: Vector3 = Vector3.ZERO) -> void:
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
		if _launch_palms: stroke = 0.0     # (push lift) pushed off her palms her arms do not stroke her off (they peel and sweep back as she goes): her legs start her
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
			jh += lg.z * (LEG_TONE.x * (lg.x - leg_h) - LEG_TONE.y * _leg_hv - wt_h)
			jk += lg.z * _leg_knee_w * (LEG_TONE.x * (lg.y - leg_k) - LEG_TONE.y * _leg_kv + wt_k)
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

## (r4 launch) s: the push-off's sweep, her first downbeat (off her palms PALM_PUSH, else LAUNCH_PUSH)
func _launch_push() -> float:
	return PALM_PUSH if _launch_palms else LAUNCH_PUSH

## (r4 launch) s since her first downbeat of a push-off began (-1: none, or the push-off is over): tests read it (J90)
func launch_downbeat() -> float:
	return launch_t - LAUNCH_SWEEP_AT if launch_t >= LAUNCH_SWEEP_AT else -1.0

## (r5 approach) read only, for tests (J92): a leg downbeat is under way (she kicks her way forward and her feet sweep
## down: the half of the wave whose sweep rate kick_thrust squares is toward her belly), or her push-off's sweep
func kick_down() -> bool:
	if launch_downbeat() >= 0.0: return true
	if not kick_live or kick_amp < 0.05: return false
	return cos(kick_warp(TAU * (kick_ph - KICK_FOOT_LAG))) < 0.0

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
	elif _trim_leg_w > 0.85 and _release_t < 0.0:     # (living hover: none starts as she swims out of her trim)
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
	# (living hover; critique fault 8: knees L - R 1.4-1.7 deg, both trailing alike) each leg settles at its own bend:
	# the leg that folded first (it was on its upbeat as she slowed, _fold_lead) lies TRIM_KNEE_SPLIT more bent than the
	# other; and a fin's flick is a small kick from the knee too (FIN_KNEE), one leg at a time
	var lead := 1.0 if side == _fold_lead else -1.0
	k += (TRIM_KNEE_SPLIT * (0.25 if lead > 0.0 else -0.75)) * clampf(floor_trim, 0.0, 1.0) * clampf(f, 0.0, 1.0)     # (the straighter leg gives most of it: J77's shins stay within 35 deg)
	if _fin_t >= 0.0 and side == _fin_side: k += FIN_KNEE * 0.5 * (1.0 - cos(TAU * _fin_t / FIN_FLICK.y)) * clampf(floor_trim, 0.0, 1.0)
	# leaving her trim, her legs start one after the other: the leg that folded second trails the chain's knee by
	# TRIM_LEG_LEAD (its own take-up of the kick, critique fault 2: "both knees pass 3 deg of change on the same tick")
	if side != _fold_lead and _release_t >= 0.0: k += (_knee_trail - leg_k) * (1.0 - smoothstep01(0.6, 1.2, _release_t))
	return k * (1.0 - _leg_hold)

## rad: her foot 'side''s fin flick at the ankle (+ toward flexed: lying in trim her foot rests pointed, at its stop), one at a time (FIN_*): in
## trim her legs trail behind her, knees soft (TRIM_LEGS, 30 deg), her pointed feet lying back along her shins a little
## over her line; a flick of the ankle sweeps the foot down and up across her line, a gentle fin flutter (J71 flutter_*)
func fin_flick(side: float) -> float:
	if _fin_t < 0.0 or side != _fin_side: return 0.0
	return FIN_FLICK.x * 0.5 * (1.0 - cos(TAU * _fin_t / FIN_FLICK.y)) * clampf(floor_trim, 0.0, 1.0)

## rad: her legs' sag off her kicking line (x hips, y knees), as far as she has let them go: kicking, the rig's wave is
## her legs (she holds them in her line, LEG_KICK; what the flow still bends them by is not drawn); let go, or pushing
## off, they are the chain's (the rig lays this on the wave)
func leg_sag() -> Vector2:
	return Vector2(leg_h - LEG_KICK.x, leg_k - LEG_KICK.y) * (1.0 - _leg_hold)

## rad: her legs off her kicking line as the flow has them (the chain's, whatever her hold: the body draws as much of it
## as her tone has let go, body_rig _sw_sag)
func leg_off() -> Vector2:
	return Vector2(leg_h - LEG_KICK.x, leg_k - LEG_KICK.y)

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
	return float(c.drift_still) * (1.0 - smoothstep01(c.drift_still_v.x, c.drift_still_v.y, v)) * (1.0 + (TRIM_STILL - 1.0) * clampf(floor_trim, 0.0, 1.0) * (0.0 if c.thalassa_exact else feel_scull))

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
const ATT_STEER_S := Vector2(0.05, 0.03)       # s: her steering's effort follows att_steer with these time constants, coming on and letting go (see _update_swim)
var _steer_w := 0.0                          # 0..1: her steering's effort now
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
	var still := heft_still()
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
			var by := steer * 2.0 * ATT_YAW_K * (auth * intent - att_yaw_rate)
			if still > 0.0:
				by = steer * 2.0 * ATT_YAW_K * (auth * lerpf(intent, clampf(intent, -HEFT_TURN.y, HEFT_TURN.y), still) - att_yaw_rate)
				var most := HEFT_TURN.x * steer * lerpf(1.0, TURN_LEGS + turn_push * TURN_HANDS, turn_by_hand) / still
				# (27 Dec) and stopped no harder than HEFT_STOP: the view thrown the other way round mid turn, she stopped dead in the water within a tick
				if by * att_yaw_rate < 0.0: most = lerpf(most, maxf(most, HEFT_STOP / still), smoothstep01(0.0, 0.6, absf(att_yaw_rate)))
				by = clampf(by, -most, most)
			ay += by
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
##    along it, she keeps her trim: level along the floor (her line's hold), legs trailing, knees soft, feet a little up (TRIM_LEGS; her hold on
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
const FLOOR_GOES := Vector2(0.20, 0.60)   # m/s along her heading: so fast she swims at what lies ahead, no longer hangs before it
const FLOOR_STEEP := Vector2(0.45, 0.75)  # rad: a floor that rises ahead so gently .. a wall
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
## (hover legs, Gary 11 Dec "hands only": hovering low over the sand her palms rest on it lightly, her knees never touch)
## ROOT of the knees bent 84 deg and the shins straight up in the hover (B91 / B91c, J77): this goal asked for the
## technical diver's frog-kick trim (knees and ankles at 90 deg, fins over the body and parallel to the bottom, as DAN's
## "mastering proper trim" teaches for a diver in fins and a rig). She is a skin diver, barefoot, gear-free: in a slow,
## low hover her legs trail out behind her nearly in her line, the knees soft, 20-45 deg, the feet a little raised, and a
## fin's flick now and then (hover_legs.md). So her trim's knee goal is 0.52 rad (30 deg: inside 20-45, the J77 shin
## band's 35 off the trunk with room for the flick and her legs' own folds, leg_knee_side). Her thighs stay on her line
const TRIM_LEGS := Vector3(-0.16, 0.52, 0.55)   # her legs in trim: hips (rad: her thighs on her trunk's line; lever 5 r2: the 12-13 deg sag critique_descent fault 2 saw was the leg solver's hip limit laid on the ankle's line, BM.leg hipExtOnThigh), knees (rad, 30 deg: the legs trail, the feet a little raised; hover legs: was 1.45, 83 deg, the shins straight up), and the share of her muscle's hold (LEG_TONE)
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
var _floor_rate_trav := 0.0               # m/s: (r3b) its share from her travel over the floor's slope (the flare line's g_min reads only this: never a move of the plane of its own over her travel)
var _floor_rate := 0.0                    # m/s, + up: the plane's own vertical speed as she travels over the floor's slope (the floor servos' velocity feed-forward)
var _trim_leg_w := 0.0                    # 0..1: her legs' take-up of their trim (the mean of trim_fold)
## (lever 5 r2, critique_descent fault 5: let go at speed the trim's knees bent at once, heels up mid-glide at 1.3 m/s,
## both legs in lockstep) ROOT: the trim's fold was one take-up for both legs, started the tick she let go, at any
## speed. A diver keeps her legs long in her streamline while she still runs (the flow lays them along her line) and
## folds them as she slows: each leg its own, the one on its upbeat at the let-go first (TRIM_FOLD_LAG behind it the
## other). trim_fold is each leg's take-up (x left, y right), a critically damped follow of its gate (no step in its rate)
## (hover legs) keeping her trim, her sculling hands still her drift by this many times the float's (drift_rate).
## (living hover: DERIVED, was 2.0 calibrated to the frog trim's stop time) In trim her sculls lie level in front of her
## and sweep along her travel (body_rig sc_lv), the float's sweep across it, SW_TRIM_SCULL (1.3) times as wide. A hand
## sweeping at u through water that drifts by at v << u meets a drag ~ (u + v)|u + v| along its sweep, whose share in v
## averages 2 |u| v; swept across the drift its drag in v is |w| v with |w| ~ |u|: the same hand stills twice as hard
## sweeping along the drift, and 1.3 x as hard again for the wider sweep. Her resting palms damp the rest (SUP_*), so the
## old need (the frog trim's raised shins had braked her; trailing legs hardly do, and her drift walked her resting palms
## off the sand, hover_legs.md) is met by the hands that touch, not by a stronger stilling
const TRIM_STILL := 2.0 * 1.3
# ---- (living hover, BEGIN; Gary 11 Dec "Not robotic"; natural_critique.md faults 4 and 5) her held hover lives and feels
## its hands. ROOT of the frozen hover (fault 4): the drift's dead-band snap (speed under 0.04 m/s -> 0) pinned her and
## nothing moved her after it. ROOT of the body that does not answer its hands (fault 5): nothing fed the palms' contact
## to the motor. Now (off when thalassa_exact):
##  - no snap: the drift dies on the water's drag and her sculls' stilling alone, never to an exact rest
##  - her breath is buoyancy: the body (body_rig, from the brain's breath clock) feeds its breath (feel_body), and her
##    lungs' change of volume lifts her on the inhale and lets her sink on the exhale (BR_BUOY), against her trim's depth
##    hold: a few mm of bob on the breath, in time with it
##  - her palms are felt (feel_body: each hand's reflex contact, the point on the sand, its shoulder): a resting palm is a
##    light strut from the sand to its shoulder, its rest length the arm's as it touched; its tone comes in over SUP_CATCH
##    (the arm takes the load), it damps her drift (SUP_DAMP: the palm does not slide) and it swings her over her hand as
##    her breath lifts and lowers her (the strut holds the arm's length, not its angle). As a palm lands that hand stops
##    sculling: its lift is gone at once (SUP_SINK), and she settles onto the palm until her depth hold re-trims
##    (SUP_RETRIM) and the arm's tone catches her: a settle of a few mm, then back
##  - swimming off from resting palms her first act is the fingertips' push (SUP_PUSH): the palms press the sand and lift
##    her shoulders (a nose-up couple about her centre, the palms ahead of it), and only then her stroke and kick start her
const BR_BUOY := 0.025                    # m/s2 per unit of breath (centred, -1 exhaled .. 1 full, x its depth): a child's resting tidal swing of ~0.15 L each way over ~38 kg in the water (1000 x 9.81 x 0.00015 / 38)
const SUP_TONE := Vector2(40.0, 8.0)      # (RE-TUNED after the one-felt-hand merge, 15/5 -> 40/8: the second palm now lands 0.6 s after the first and its dip cut the first's recovery, J83 back 0.7 of 3.3 mm; the arm's tone brings her back within the first's settle) a resting palm's push at full tone: 1/s2 per m her shoulders are under where they were as it touched, and 1/s of damping (the sand pushes, it does not pull: on the exhale she rests on her palms, on the inhale she floats off their load)
const SUP_HOLD := 12.0                    # 1/s2 per m: across the sand, the arm's tone on its length (palm to shoulder) as it touched: she swings over her palm on its arc as she bobs, and is not walked off it
const SUP_CATCH := 0.35                   # s: the arm's tone comes in over this as the palm takes the sand
const SUP_DAMP := 1.2                     # 1/s per resting palm at full tone: its hold on her drift across the sand
const SUP_SINK := 0.38                    # m/s2: the lift a sculling hand gave (and her hold carried), lost as it comes to rest on the sand: at most twice this with both palms down (~14 N over her ~38 kg in the water; 0.25 -> 0.38 with the stiffer tone, which takes some of the settle)
const SUP_RETRIM := 0.50                  # s: the dip as that hand takes the load and her hold re-trims for it (sin2: it comes and goes smoothly)
const SUP_PUSH := Vector2(0.24, 0.025)    # leaving resting palms: s the fingertips' push lasts before her stroke and kick, and the nose-up it turns her (rad, min-jerk over the push; push lift 2: was a 3.4 x sin(2 pi u) rad/s2 couple, which the water's damping turned back 0.008 rad by the push's end, the shoulders sinking ~2.5 mm as the palms were to peel)
# ---- (push lift; natural_critique_r2 T1 and T2, Gary 11 Dec "as natural as possible, not robotic") she pushes off her
## palms, and a hand on its fingertips carries little of her. ROOT of the push that did not lift her (B91c: her chest rose
## 1-2 mm in the 0.24 s push with the palms held, 17 mm once they let go): the push was only a nose-up couple, and while
## a palm rested the things that keep her on it held her through it: the depth hold at the rest plane (let go, her
## vertical speed servoed to none over it), the strut's damping of her drift (SUP_DAMP) and its hold on the arm's length
## (SUP_HOLD), which pulled her shoulder back to the palm as the arm opened. Her rise came only when the palms left,
## from the plane jumping to her hover height: the effect after its cause was gone. Now, from the push's start (or the
## reflex holding a palm for it, limb_reflex out[k].push_hold) until no palm rests (_push_free):
##  - the strut lets go (no tone, damping or length hold) and her depth hold waits (her hands press the sand, they do
##    not scull): the arm is pushing, not holding
##  - the palms push her away from them along each arm (palm to shoulder, by each hand's load: up and back, and out from
##    the flat palm), latched as the push starts (_push_line): SUP_PUSH_LIFT of travel on a smooth plateau of speed over
##    SUP_PUSH.x, and the push turns her nose up SUP_PUSH.y; both are followed (SUP_PUSH_K), so she comes to rest on her
##    opened arms as the push ends whatever the tick
##  - pushed up, the palms still on the sand hold her there until the reflex peels them: her turn and her height
##    (SUP_PUSH_K) and her travel (SUP_ANCHOR, by their load); once the first has peeled she leans on forward over the
##    other (SUP_CREEP, taken up at SUP_CREEP_K)
##  - pushed off her palms her arms do not stroke her off (they peel and the rig sweeps them back as she goes) and her
##    legs wait for her hands: their first downbeat comes SUP_KICK_AT after the last palm leaves the sand
## and each resting hand's weight (SUP_TONE, SUP_DAMP, SUP_HOLD, the push and the settle as it lands, SUP_SINK) is its
## load: a flat palm 1, a hand on its fingertips only SUP_TIP_LOAD, a palm part rolled between (limb_reflex out roll, tip)
## (push lift 2; J78 push: the elbows opened 4.6-7.3 deg of the 8 asked) ROOT: the palm is planted, so an elbow opens only
## as her shoulder moves away from it along the arm, and the old push went mostly up (between the sand's normal and the
## arm), a 64 deg arm taking ~0.44 of a rise; and it was open loop: sin(2 pi u) on her speed, with the water's drag eating
## the up half, ended sinking (-0.012 m/s) and her chest fell back from 10.6 to 7 mm before the first palm peeled. Now the
## push is along the arms, followed, and held: B91c the arms lengthen 11-12 mm (the reflex's peel waits for 10), elbows
## open 9-15 deg, chest up 11-12 mm when she moves off (J83 5-15)
## (r8 push; fingers_spine s2_trunk, critique_trunk 3: "the arms push from a fixed torso") ROOT: the push path fixed her
## chest's rise at ~11 mm, nearly all of it the nose-up (the arm lies 64 deg off plumb, so 8 mm along it rose 3.5 mm), and
## the arms' whole lengthening (12.6 mm) was the elbows': a shoulder blade sharing the push (serratus) could only take its
## travel out of the elbows (tried in body_rig: +5 mm of girdle, J78 elbow 8 -> 7.1 deg). In a real push the chest rises
## ~20-25 mm on elbows and shoulder blades together. Now the push also lifts her straight up (SUP_PUSH_RISE: a rise
## lengthens a 64 deg arm only ~0.44 of itself, so it raises her chest more per mm of arm than the arm's own line does), on
## the same followed speed plateau, all before the first palm peels (the reflex peels only once the motor's push is done):
## B91c chest +22.3-23.1 mm at the first peel, B91d +21.1-22.0 (20-120 Hz), the arms lengthen ~18 mm, the elbows open 15-18 deg,
## so a girdle's few mm of protraction can come on top with the elbows still past 8 deg (J78 push)
const SUP_PUSH_LIFT := 0.010               # m: her travel along the arms over the push (one palm's whole load; a fingertip hand SUP_TIP_LOAD of it): its speed ramps over SUP_PUSH_RAMP of the push at each end (r8 push: 0.008 -> 0.010)
const SUP_PUSH_RISE := 0.011               # m: (r8 push) her travel straight up over the push, with SUP_PUSH_LIFT on one speed plateau (by the hands' load as it): peak ~0.095 m/s, under the 0.10 at which J78 and the reflex count her moving (J83 now counts the move off along her heading: the push goes up and back)
const SUP_PUSH_RAMP := 0.25               # share of the push its speed takes to come up (sin2), and to go
const SUP_PUSH_K := Vector2(40.0, 10.0)   # 1/s: the push's speed and turn are followed at x; her pitch is pulled to its line at y (the push's nose-up, held while a palm stays on the sand)
const SUP_KICK_AT := 0.12                 # s: her legs' first downbeat comes this long after her last palm leaves the sand (pushed off her palms: their stroke waits for her hands; push lift 2: 0.08 -> 0.12 once the wait really held, below: at 0.08 her kick ran the second wrist off the sand at 0.46-0.49 m/s at 20 Hz, J78 0.5)
const SUP_ANCHOR := 25.0                  # 1/s: after the push, while both palms are still on the sand, her travel goes to rest at this, by the hands' load (J57: no palm on the sand past 0.35 m/s; J78: the second palm peels at 0.5 m/s or slower against its shoulder)
const SUP_CREEP := 0.11                   # m/s: pushed up, once the first palm has peeled she leans on forward over the other (her arm swings over it) until it peels: she is moving (J78: the first peeled wrist under 80 mm until she is). (push lift 2: 0.145, taken up by the fingertip hand's load, 0.25 x SUP_ANCHOR: she was still gaining, 0.13-0.17 m/s, as the second hand peeled, and its first ticks off the sand went with her, J57 R slide 10 mm at 30 Hz; now 6-8 mm)
const SUP_CREEP_K := 25.0                 # 1/s: her lean takes up SUP_CREEP at this (wrist up 36-42 mm before she moves, J78 80)
const SUP_TIP_LOAD := 0.25                # a hand resting on its fingertips only carries this share of a flat palm's (the second hand of a touch, limb_reflex TOUCH_TIP_ROLL: J78 rest, at most one palm takes her)
var feel_scull := 1.0                     # 0..1: (living hover) the share of her hands that scull (a hand the reflex has taken to the sand, reaching or resting, does not): her trim's stilling is theirs
var feel_breath := 0.0                    # the body's breath (centred x depth; body_rig feeds it each frame)
var feel_palms := []                      # per hand (L, R): {"on": a palm rests on the sand, "pt": the point (world), "sh": its shoulder (world); push lift: "tact", "roll", "tip", "push_hold" from limb_reflex out}
var _feel_pos := Vector3.ZERO             # her eye's place when the body last fed them (the shoulders move with her since)
var _sup := [{"on": false, "t": 0.0, "y0": 0.0, "l0": 0.0, "load": 1.0, "hold": false, "tip": false}, {"on": false, "t": 0.0, "y0": 0.0, "l0": 0.0, "load": 1.0, "hold": false, "tip": false}]
var _push_d := Vector3.ZERO               # (push lift) the line her palms push her along, by their load (as the push began: _push_line)
var _push_p0 := 0.0                       # (push lift 2) rad: her pitch as the push began (the push turns her nose up from it)
var _launch_palms := false               # (push lift) this push-off started from her palms (her legs start her; no arms' stroke)
## (r4 launch; natural_critique_r3 R2: "the launch surge on stiff legs", 0.13 -> 1.46 m/s in 0.4 s, 5.1 m/s2, on one downbeat
## with the knees at 10-14 deg; Gary 11 Dec "as natural as possible, not robotic") ROOT: off her palms her speed was the
## stick's, not her legs': the sweep pushed LAUNCH_SHARE of the asked speed whatever the legs drew, and the catch-up servo
## (the STAND-IN) pulled her on toward it from the sweep's middle, while her legs, driven into her line (LAUNCH_KNEE_SHARE
## of their hold, LEG_KICK) through the legs' wait, had straightened to 14 deg before the downbeat: no bend to kick from.
## Off her palms now she gathers as she pushes and peels (LAUNCH_GATHER: her knees drawn up, the shins rising behind
## her, through m02's leg chain, which the rig draws), and her first downbeat is that gather swept out into her line
## over PALM_PUSH (a minimum-jerk drive of the chain's goal): its push is LAUNCH_KICK_K per rad of the chain's knee
## actually swept (x her line's share), so the speed is sized by the kick she shows. The kick's wave then takes her on;
## the catch-up servo is held off through the sweep and comes back capped (PALM_CATCH: a slow build she can kick for,
## lifted over its time), so she reaches her cruise over a few beats. The arms' stroke launch (out of an open-water hover)
## is unchanged
const LAUNCH_GATHER := Vector3(0.05, 1.00, 0.85)   # her gather off her palms: hips (rad, + thighs toward her belly: a touch), knees (rad, 57 deg: the shins up behind her), the share of her hold (LEG_TONE)
const LAUNCH_GATHER_S := 0.30             # s: from the stick her gather comes in over this (with the push, the peel)
const PALM_PUSH := 0.45                   # s: her first downbeat off her palms: the gather swept out into her line (LAUNCH_PUSH 0.38 is the arms' launch's)
const PALM_HAND := Vector2(0.35, 1.0)      # (r7 ceiling, J95) her legs pass from the chain's (the gather drawn) to her kick's hold over this share of that downbeat (smooth)
const LAUNCH_KICK_K := 0.62               # m/s per rad of her knee swept out in that downbeat (x att_along): ~0.5 m/s from her gather
const PALM_CATCH := Vector2(1.4, 1.0)     # (r4 launch; r5 approach: retired for PALM_SERVO) the catch-up servo after that downbeat: her speed rises at most this many m/s2 with it at first (its pull and her beats' together), the cap growing e-fold every this many s
## (r5 approach; natural_critique_r4 R3: "the last two-thirds of the launch speed is not made by a stroke": 0.56 -> 1.70
## m/s on PALM_CATCH's servo with her legs straight, its acceleration climbing to 2.3 m/s2, then gone within 0.1 s, as
## if it had hit a set speed) ROOT: the arms' pull the rig draws after the sweep (body_rig _fl_step) gave no thrust (it
## only coincided), and the servo filled in between her beats up to a cap that grew e-fold a second, which is a tow.
## Now each drawn pull pushes her: ARM_PULL_K per m its hand sweeps along its arc (the rig's own sweep, felt: feel_body
## "pull", reaching her over ARM_PULL_T), so the pulse follows the hand's speed, as LAUNCH_KICK_K does the
## knee's. The servo is held off while the swim-off's pulls are still to come or under way (the rig says), then comes
## in over PALM_EASE_T and never pulls her faster than PALM_SERVO: what the speed still lacks her leg beats make, one
## surge each, until PALM_HOLD s after the sweep, when the servo is the cruise's again (by then her beats have all but
## brought her to it, so there is little left to pull)
const ARM_PULL_K := 0.22                  # m/s per m a pulling hand sweeps along its arc (x her line's share): a hand sweeps ~1.3 m from in front to its trail, ~0.29 m/s a pull. (r7 ceiling, fault 4; J97: 0.10 -> 0.22. ROOT of the speed arriving after the stroke: at 0.13 m/s a pull, behind ARM_PULL_T 0.15 s, the pulls hardly moved her, 0.53 -> 0.59 m/s while the left hand swept at 1.8 m/s, and the beat after the sweep made the swim-off's surge, 1.9 m/s2 with both hands nearly still)
const BEAT_PULL_CUT := 0.4                # (r7 ceiling, J97) of her beats' push off her palms, this share is held back while her arms' pulls are to come or under way
const BEAT_PULL_T := 0.15                 # s: that share comes and goes over this (first order)
var _pull_w := 0.0                        # 0..1: (r7 ceiling) her arms' pulls to come or under way, eased (BEAT_PULL_T)
const BEAT_GIVE_T := 0.15                 # s: (r7 ceiling: split from ARM_PULL_T) her first beats off her palms reach her speed over this (the r5 approach give, unchanged)
const ARM_PULL_T := 0.08                  # s: each frame's pull reaches her speed over this (first order: the water's give on her hand and arm), so a pull's push swells and fades with it (r7 ceiling: 0.15 -> 0.08, the push with the hand's sweep, not after it; her beats keep BEAT_GIVE_T)
const PALM_SERVO := 0.25                  # m/s2: the catch-up servo after the pulls at most (0.05 m/s in 0.2 s: test J92 0.10)
const PALM_EASE_T := 1.0                  # s: it comes in over this once the pulls are through
const PALM_HOLD := 5.0                    # s after the sweep: the servo is the cruise's again
var _arm_dv := 0.0                        # (r5 approach) m/s of the pulls' push still to give
var _beat_dv := 0.0                       # (r5 approach) m/s of her beats' push still to reach her, off her palms (ARM_PULL_T)
var _pull_pending := false                # (r5 approach) the swim-off's arm pulls are still to come or under way (the rig's _fl, felt)
var _palm_ease := 0.0                     # s since the pulls were through (PALM_EASE_T)
var _gather_t := -1.0                     # (r4 launch) s into her gather off her palms (-1: none)
var _lk_prev := 0.0                       # (r4 launch) her chain's knee last sub-step (the downbeat's push is what it sweeps out)
var _palm_after := -1.0                   # (r4 launch) s since her downbeat off her palms ended (-1: none): PALM_CATCH
var _push_free := false                   # (push lift) from the push's start (or the reflex holding a palm for it) until no palm rests: the strut and the rest plane let her go
var _dips := []                          # (r6 elbows, J82) the settles onto palms that just landed, one per palm: [s into it, its depth m/s2 (the lift lost)]
var _push_t := -1.0                       # s into the fingertips' push (-1: none)
## (r3 flow; natural_critique_r2 T1) read only, for the hand reflex (limb_reflex) and the rig: the s left of the
## fingertips' push (SUP_PUSH.x .. 0; 0 when no push runs), and whether her palms support her (a palm the motor feels on
## the sand). The reflex holds the resting palms planted through the push it reads here
var push_t: float:
	get: return maxf(0.0, SUP_PUSH.x - _push_t) if _push_t >= 0.0 else 0.0
var sup_on: bool:
	get: return _sup[0].on or _sup[1].on
var _had_input := false
var _rest_plane_y := INF                  # m: (resting on her palms she means to stay at the height she came to rest at: the plane as the first palm took the sand; INF when no palm rests and no push is under way. The let-go of the descend button does not lift her off her hands; leaving them does)
const RECOIL_T := 0.10                    # s: the trunk takes her limbs' recoil over this (the girdle's and the spine's give: a reflex's quick reach is not a one-tick kick to her trunk)
var _recoil := Vector3.ZERO               # m/s: her limbs' momentum against her trunk gained since the last tick (body_rig), as a share of her whole body's: the trunk takes it back (her centre does not move by her own limbs)

## (living hover) the body tells the motor what it feels: its breath (centred -1..1 x depth) and its palms (per hand
## {"on", "pt", "sh"}). Read on the next tick
func feel_body(breath: float, palms: Array, recoil := Vector3.ZERO, scull := 1.0, pull := {}) -> void:
	# (r5 approach) the swim-off's arm pulls: what their hands swept along their arcs over the frame (ARM_PULL_K)
	var swept: float = float(pull.get("swept", 0.0))
	if swept > 0.0 and not bool(config.thalassa_exact):
		_arm_dv += ARM_PULL_K * swept
	_pull_pending = bool(pull.get("pending", false))
	feel_scull = scull
	feel_breath = breath
	feel_palms = palms
	_feel_pos = pos
	_recoil += recoil

## (living hover) 0..2: the palms resting on the sand, weighed by their tone
func support_w() -> float:
	var w := 0.0
	for sp in _sup:
		if sp.on: w += smoothstep01(0.0, SUP_CATCH, sp.t)
	return w

## (living hover) once a tick: which palms rest (from the body's last feel), their onsets
func _sup_sense() -> void:
	for i in 2:
		var on := false
		var fp: Dictionary = feel_palms[i] if i < feel_palms.size() else {}
		if not fp.is_empty() and fp.get("on", false): on = true
		var sp: Dictionary = _sup[i]
		# (push lift) the hand's load (a flat palm 1, on its fingertips SUP_TIP_LOAD; a hand the reflex does not lay on
		# its fingertips, a brush, is a palm) and whether the reflex holds it for the push
		var ld: float = _sup_load(fp) if on else 0.0
		if on and not sp.on:
			sp.t = 0.0
			sp.y0 = pos.y
			sp.l0 = ((fp.sh as Vector3) + (pos - _feel_pos) - (fp.pt as Vector3)).length()
			# (its sculling lift goes as it takes the load: a smooth dip, no step in her speed. push lift: she settles onto it
			# by the weight it takes; a hand on its fingertips takes little of her, B91c J83: the second hand's full dip, on
			# its tips, cut short her rise back from the first's)
			# (r6 elbows; J82 at 20 Hz, B91c: her speed stepped 0.0116 m/s on the tick the fingertip hand landed) ROOT: a
			# palm landing while the last one's dip still ran restarted that one dip: in its first half its depth jumped by
			# the new palm's share, in its second half its clock went back to 0 with what was left added to the depth, so
			# the sink fell from 0.32 to 0.03 m/s2 between two 20 Hz ticks (speed step 0.0090 m/s at 4f978b0, 0.0116 on the reflex r4 branch; J82 0.01).
			# Each palm's dip is its own now, from its own landing, and the dips add: each comes in from nothing over
			# SUP_RETRIM's sin2, stepped on the sub-step's time (no step at any tick rate; the sum held to 2 SUP_SINK)
			_dips.append([0.0, SUP_SINK * ld])
		sp.on = on
		sp.load = ld
		sp.tip = on and bool(fp.get("tip", false))
		sp.hold = on and bool(fp.get("push_hold", false))
	var rest: bool = _sup[0].on or _sup[1].on
	if rest and (_push_t >= 0.0 or _sup[0].hold or _sup[1].hold): _push_free = true
	elif not rest and _push_t < 0.0: _push_free = false
	if rest and not is_finite(_rest_plane_y) and is_finite(_floor_plane_y): _rest_plane_y = _floor_plane_y
	elif not rest and _push_t < 0.0: _rest_plane_y = INF

## (push lift) 0..1: the share of her weight a resting hand can take (the body's feel of it: limb_reflex out roll, tip)
func _sup_load(fp: Dictionary) -> float:
	if not bool(fp.get("tact", false)): return 1.0
	if bool(fp.get("tip", false)): return SUP_TIP_LOAD
	return lerpf(SUP_TIP_LOAD, 1.0, clampf(float(fp.get("roll", 1.0)), 0.0, 1.0))

## (push lift) 0..1: the weight her resting hands carry now (by their load)
func _rest_load() -> float:
	var w := 0.0
	for sp in _sup:
		if sp.on: w += float(sp.load)
	return minf(1.0, w)

## (push lift) the line her resting palms push her along, at one palm's whole load (less on lighter hands): each palm
## pushes her away along its arm (palm to shoulder: the palm does not slide), by the weight the hand can take (a flat
## palm 1, a hand on its fingertips SUP_TIP_LOAD; push lift 2: not its load this tick, which the reflex's heel unload
## dips as her breath lifts her, B91d 0.62 at the stick); her shoulders as the body last felt them, moved with her since
func _push_line() -> Vector3:
	var d := Vector3.ZERO
	var w := 0.0
	for i in 2:
		var sp: Dictionary = _sup[i]
		if not sp.on or i >= feel_palms.size(): continue
		var fp: Dictionary = feel_palms[i]
		var a: Vector3 = (fp.sh as Vector3) + (pos - _feel_pos) - (fp.pt as Vector3)
		if a.length() < 1e-3: continue
		var lw: float = SUP_TIP_LOAD if bool(sp.tip) else 1.0
		d += a.normalized() * lw
		w += lw
	return d / maxf(1.0, w)

## (living hover) one sub-step of her breath's buoyancy and her palms' support (her trim, drifting, under water)
func _hover_step(h: float, w_t: float) -> void:
	var sink := 0.0
	for dp in _dips:
		sink += float(dp[1]) * pow(sin(PI * float(dp[0]) / SUP_RETRIM), 2.0)
		dp[0] = float(dp[0]) + h
	sink = minf(sink, 2.0 * SUP_SINK)
	_dips = _dips.filter(func(dp): return float(dp[0]) < SUP_RETRIM)
	vel.y += (BR_BUOY * feel_breath * w_t - sink) * h
	for i in 2:
		var sp: Dictionary = _sup[i]
		if not sp.on: continue
		sp.t += h
		if _push_free: continue     # (push lift) pushing off it, the arm does not hold her: no tone, no damping, no hold on its length
		var k := smoothstep01(0.0, SUP_CATCH, sp.t) * float(sp.load)
		var dy: float = float(sp.y0) - pos.y
		vel.y += maxf(0.0, SUP_TONE.x * k * dy - SUP_TONE.y * k * vel.y) * h     # (the sand pushes, it does not pull)
		# across the sand the palm holds (it does not slide) and the arm keeps its length (its tone): she swings over her
		# hand, her shoulder on the arc about the palm, as her breath lifts and lowers her and as she settles
		var fp: Dictionary = feel_palms[i]
		var d: Vector3 = (fp.sh as Vector3) + (pos - _feel_pos) - (fp.pt as Vector3)
		var dh := Vector3(d.x, 0.0, d.z)
		var damp := exp(-SUP_DAMP * k * h)
		vel.x *= damp; vel.z *= damp
		if dh.length() > 1e-3:
			var acc := dh.normalized() * (SUP_HOLD * k * (float(sp.l0) - d.length()))
			vel.x += acc.x * h; vel.z += acc.z * h
# ---- (living hover, END)
const TRIM_FOLD_V := Vector2(0.78, 0.92)  # m/s: below x her legs may fold into trim; back over y (a push, a current) they lengthen again
const TRIM_FOLD_LAG := 0.15               # s: the second leg's fold follows the first's by this (hover legs: 0.40 -> 0.55; living hover: 0.55 -> 0.15. RE-TUNED: hover legs' 0.55 was read with the rig's drawn leg float (body_rig float_wave, a 5.5 s sine, right leg off the left) still riding the fold; in B91 its phase there held the lead leg straighter, which the long lag made up. The float now dies out as she takes her trim (body_rig FW_DECAY), and the folds alone read 0.33-0.43 s apart at 0.55. J71 fold_lr_offset 0.1-0.25: 0.10 -> 0.13 s, 0.20 -> 0.23, 0.30 -> 0.27 at 30 Hz (the trailing leg's rise is held by the stream's hold on its shin until its own fold, body_rig sl_w); 0.15 reads 0.16-0.20 at 20-120 Hz)
const TRIM_ROOM := Vector2(0.32, 0.50)    # m: (r7 ceiling, J96) her centre over the sand: under x she holds her legs in her line in full even running (no room under her for them to sink), over y her running hold is TRIM_RUN_HOLD's
const TRIM_ROOM_KNEE := 0.5               # (r7 ceiling, J96) of her trim's knee (TRIM_LEGS.y) she bends them so far, running low over the sand: soft knees (~16 deg)
const TRIM_RUN_HOLD := 0.25               # her hold on her legs while she still runs, of her trim's (TRIM_LEGS.z): they sink a little under her line, her drag's brake (drift_len: DRIFT_LEGS), her knees long (SETTLE_KNEE)
const TRIM_FOLD_W := 3.6                  # rad/s: each leg's take-up (critically damped: half way in 0.47 s; round 1's ease had a 0.45 s half-life)
var trim_room := 0.0                      # (r7 ceiling, J96) 0..1: low over the sand she holds her legs in her line however fast she runs (TRIM_ROOM; the rig frees her held shins from the stream's hold by it)
var trim_fold := Vector2.ZERO             # 0..1 each: her legs' take-up of their trim (x left, y right)
var _trim_fold_v := Vector2.ZERO          # /s: their rates
var _fold_t := -1.0                       # s since she slowed under TRIM_FOLD_V.x in trim (-1: not)
var _fold_lead := -1.0                    # -1 her left leg folds first, +1 her right
const TRIM_KNEE_SPLIT := 0.09             # rad: (living hover) the leg that folded first lies this much more bent than the other in trim (5.2 deg: knees ~31 and ~25, inside J77's 45)
const FIN_KNEE := 0.04                    # rad: (living hover) a fin's flick bends its knee this much at its height (a small kick from the knee)
const TRIM_LEG_LEAD := 0.20               # s: (living hover) leaving her trim, the second leg's knee trails the chain's by this (first order)
var _knee_trail := 0.0                    # rad: the chain's knee, trailed by TRIM_LEG_LEAD (two stages)
var _knee_trail0 := 0.0                   # rad: its first stage
var _release_t := -1.0                    # s since she started to swim out of her trim (-1: none, or long since)
var _going_was := false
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

## m: the plane over the floor she sees, before the surface's or a ceiling's cap: her press's skim .. her hover
func _floor_plane_free() -> float:
	return floor_seen + lerpf(FLOOR_HOVER, float(config.floor_skim), floor_press)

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
		# (r3b: the floor's slope's share of the plane's speed only, _floor_rate_trav: a move of the plane of its own (r3's
		# settle rose it at a standstill), divided by her near-zero travel, pitched her line 60 deg up as she swam off)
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
	# (2 Jan 2027, found by the animal homes' thread: hanging still beside a leaning tree she was lifted 7 m in 15 s) ROOT: what lay `look` ahead was a floor to her whether she went there or not. The tree's bark at the height
	# of her head was "the floor", she rose over it, and there saw the next piece. What rises gently from under her is her floor also at rest; what rises steeply is one only to her who swims at it, or means to (her face against a cave's mouth, B29)
	if not config.thalassa_exact and is_finite(fy_ahead) and fy_ahead > fy_here:
		var goes := maxf(smoothstep01(FLOOR_GOES.x, FLOOR_GOES.y, vel.x * fh.x + vel.z * fh.z), smoothstep01(0.05, 0.3, float(asked))); var steep := smoothstep01(FLOOR_STEEP.x, FLOOR_STEEP.y, atan2(fy_ahead - fy_here, look)) if is_finite(fy_here) else 1.0
		if goes < 1.0 and steep < 1.0 and env.has("floor_under"):      # (gently all the way, or a knob that stands there by itself?)
			var half: float = env.floor_under.call(pos.x + fh.x * look * 0.5, pos.z + fh.z * look * 0.5, pos.y + FLOOR_RAY_UP); steep = maxf(steep, 1.0 - smoothstep01(0.10, 0.35, (half - fy_here) / (fy_ahead - fy_here)))
		var counts := maxf(goes, 1.0 - steep); fy_ahead = lerpf(fy_here, fy_ahead, counts) if is_finite(fy_here) else (fy_ahead if counts > 0.5 else -INF)
	floor_seen = maxf(fy_here, fy_ahead) if is_finite(fy_ahead) else fy_here
	_floor_ceil = INF
	if env.has("ceiling_height"):
		_floor_ceil = minf(env.ceiling_height.call(pos.x, pos.z), env.ceiling_height.call(pos.x + fh.x * look, pos.z + fh.z * look))
	var press_goal := 1.0 if up < -0.1 else 0.0
	floor_press = lerpf(press_goal, floor_press, exp(-LN2 * sdt / FLOOR_PRESS_HL))
	if not is_finite(floor_seen):
		floor_h = INF; _floor_zone = 0.0; _floor_slope = 0.0; _floor_rate = 0.0
		return
	_floor_plane_y = _floor_plane(surf_y)
	if not config.thalassa_exact and is_finite(_rest_plane_y): _floor_plane_y = minf(_floor_plane_y, _rest_plane_y)     # (living hover) resting on her palms she keeps the height she came to rest at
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
	land_off = 0.0; land_v = 0.0; land_sprint_w = 0.0; land_stood = false; land_rate = 0.0; land_was = 0.0
	pos = p; yaw = y; pitch = pt; target_yaw = y; target_pitch = pt; roll = 0.0
	att_pitch = att_float_pitch(1.0); att_rate = 0.0; att_fold = 1.0; att_live = 1.0     # (attitude) placed, she floats
	leg_h = LEG_FOLD_H; leg_k = 0.72; _leg_hv = 0.0; _leg_kv = 0.0; _tip_t = -1.0; _tip_fin = -1.0; _launch_palms = false; att_pivot_w = 0.0
	att_yaw = y; att_yaw_rate = 0.0; att_roll = 0.0; att_roll_rate = 0.0; att_roll_acc = 0.0; att_steer = 0.0; _steer_w = 0.0; _view_yaw0 = y; _view_rate = 0.0     # (swim r9)
	floor_trim = 0.0; floor_own = 0.0; _trim_leg_w = 0.0; trim_room = 0.0; trim_fold = Vector2.ZERO; _trim_fold_v = Vector2.ZERO; _fold_t = -1.0; _fin_t = -1.0; _fin_next = 1.0; _dive_low = false; floor_h = INF; floor_press = 0.0     # (lever 5)
	shore_grounded = false; ground_walk_blend = 0.0; wade_blend = 0.0; shore_is_airborne = false
	shore_jump_queued = false; shore_jump_pending_dive = false; shore_jump_anticip_timer = 0.0
	shore_rise_lag = 0.0; _breach_t = -1.0; _shore_eye_v = 0.0
	shore_jump_anticip = 0.0; shore_jump_offset = 0.0; shore_jump_vel_y = 0.0; shore_dive_arc_timer = 0.0

## the way the view (and the stick) goes; her body's is yaw
func view_yaw() -> float: return yaw - land_off

func _land_face(sdt: float, body_was: float, view: float, in_fwd: float, in_right: float) -> void:
	var goal := view; var go := Vector2(in_right, in_fwd).length() > 0.05
	var stand := land_turn and shore_grounded and not face_view and not go
	if land_turn and shore_grounded and not face_view and go:
		body_was = view + land_off      # (walking she turns with the view as ever; only a new way of the stick is eased)
		goal = view + atan2(-in_right, in_fwd)
		if shore_is_airborne: goal = body_was      # (nothing to turn against in the air)
	elif stand:
		# standing she stays as she is while you look round; once the view has gone LAND_FREE from where it was, she comes round to it
		if not land_stood: land_anchor = view; land_round = false
		if absf(wrapf(view - land_anchor, -PI, PI)) > LAND_FREE and not shore_is_airborne: land_round = true
		goal = view if land_round else body_was
		if land_round and absf(wrapf(body_was - view, -PI, PI)) < 0.03 and absf(land_v) < 0.05: land_round = false; land_anchor = view
	else: body_was = view + land_off      # (swimming she turns with the view: only what the walk had turned her by dies away)
	land_stood = stand
	var x := wrapf(body_was - goal, -PI, PI)
	if absf(x) > 2.4 and x * land_v > 0.4: x -= signf(x) * TAU      # (nearly all the way round: she goes on the way she has begun)
	var y := 4.0 * LN2 / LAND_TURN_HL; var j := land_v + x * y; var e := exp(-y * sdt); var x1 := (x + j * sdt) * e
	var d := clampf(x1 - x, -LAND_TURN_MAX * sdt, LAND_TURN_MAX * sdt); land_v = clampf((land_v - j * y * sdt) * e, -LAND_TURN_MAX, LAND_TURN_MAX)
	if absf(x + d) < 1e-4 and absf(land_v) < 1e-3: d = -x; land_v = 0.0
	yaw = body_was + d; land_off = yaw - view
	if absf(land_off) > PI:      # (whole turns are the view's: swimming off, her body comes round the short way)
		var turns := roundf(land_off / TAU) * TAU
		target_yaw += turns; land_off -= turns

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
	wish = Vector3.ZERO
	var in_fwd: float = _in(inp, "forward"); var in_right: float = _in(inp, "right"); var in_up: float = _in(inp, "up")
	var in_boost: bool = _in(inp, "boost", false); var jump_held: bool = _in(inp, "jump_held", false)
	# ROOT (stress B37 turn on the top tread): the yaw rate is measured over the whole step, the look turn included.
	# It was taken after the look update, so a turn read as ~0 rad/s and the foot placer planned turns as straight walks.
	var prev_yaw_step := yaw
	apply_look(_in(inp, "yaw_delta"), _in(inp, "pitch_delta"))
	var smoothing: float = _in(inp, "smoothing", 0.35)
	var view_was := view_yaw(); var view_now := view_was; var body_was := yaw
	if smoothing <= 0.01:
		yaw = target_yaw; pitch = target_pitch
		view_now = target_yaw
	else:
		var lk := exp_k(lerpf(52.0, 14.0, smoothing), sdt)
		view_now += (target_yaw - view_now) * lk; yaw = view_now
		pitch += (target_pitch - pitch) * lk
	if land_off != 0.0 or (land_turn and shore_grounded): _land_face(sdt, body_was, view_now, in_fwd, in_right)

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
	# ROOT (29 Dec 2026, platforming thread: pressed by a current against an overhanging rock at the waterline she stood 9.6 m higher from one step to the next, over the wall). In the air her height is
	# counted from the ground under her. That is re-based below when she moves on over other ground, but the rock pushes her aside after that: the next step found a ledge where the last had counted from
	# the sea floor 12.7 m under it, and added those to the ledge. Whatever ground this step finds, her height stays; where it is higher than her feet she stands up onto it, as out of a swim
	if shore_grounded and shore_is_airborne and has_floor and is_finite(shore_floor_y) and not c.thalassa_exact:
		shore_jump_offset += shore_floor_y - raw_floor_y
		if shore_jump_offset < 0.0: shore_rise_lag = maxf(shore_rise_lag, -shore_jump_offset); shore_air_lag = maxf(shore_air_lag, -shore_jump_offset); shore_jump_offset = 0.0
	shore_floor_y = raw_floor_y
	shore_floor_normal = raw_floor_n
	var water_depth: float = (surf_y - raw_floor_y) if (c.has_surface and has_floor) else INF
	shore_water_depth = water_depth
	var slope_walkable := shore_floor_normal.y >= 0.56
	var raw_shore_yaw_rate := clampf(wrapf(yaw - prev_yaw_step, -PI, PI) / sdt, -10.0, 10.0) if sdt > 1e-4 else 0.0
	shore_yaw_rate = lerpf(shore_yaw_rate, raw_shore_yaw_rate, exp_k(14.0, sdt))
	if land_turn: land_rate = lerpf(land_rate, clampf(wrapf(land_off - land_was, -PI, PI) / sdt, -10.0, 10.0) if sdt > 1e-4 else 0.0, exp_k(14.0, sdt)); land_was = land_off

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
			shore_grounded = true; _shore_eye_v = 0.0; _shore_slope = 0.0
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
			# (motion10 r1) her pitch is the one her legs are standing her up at (feel_attitude, from the body): plumb only
			# where no body tells it (the motor alone)
			if not _att_felt: att_pitch = PI * 0.5; att_rate = 0.0
			_att_felt = false
			att_fold = 1.0; leg_h = LEG_FOLD_H; leg_k = 0.72; _leg_hv = 0.0; _leg_kv = 0.0; _tip_t = -1.0; _tip_fin = -1.0
			att_yaw = yaw; att_yaw_rate = 0.0; att_roll = 0.0; att_roll_rate = 0.0; att_roll_acc = 0.0; att_steer = 0.0; _steer_w = 0.0; _view_yaw0 = yaw     # (swim r9) on her feet she faces as the walk does
			floor_trim = 0.0; floor_own = 0.0; _trim_leg_w = 0.0; trim_room = 0.0; trim_fold = Vector2.ZERO; _trim_fold_v = Vector2.ZERO; _fold_t = -1.0; _fin_t = -1.0; _dive_low = false; floor_h = INF     # (lever 5)
			att_live = lerpf(att_live, 0.0, exp_k(4.0, sdt))
		_breach_t = -1.0
		tread_now = false; tread_would = false; tread_bound = false
		_update_shore(sdt, c, env, inp, in_fwd, in_right, in_up, in_boost, jump_just_pressed, water_depth, raw_floor_y, surf_y)
		return
	_update_swim(sdt, c, env, inp, in_fwd, in_right, in_up, in_boost, jump_held, enclosed, surf_y)

func _update_shore(sdt: float, c: Dictionary, env: Dictionary, inp: Dictionary, in_fwd: float, in_right: float, in_up: float,
		in_boost: bool, jump_just_pressed: bool, water_depth: float, raw_floor_y: float, surf_y: float) -> void:
	surface_tread_blend = lerpf(surface_tread_blend, 0.0, exp_k(8.0, sdt))
	glide_ratio = lerpf(glide_ratio, 0.0, exp_k(8.0, sdt))
	dive_momentum = maxf(0.0, dive_momentum - sdt * 2.0)
	var fwd_h := forward(view_yaw(), 0.0)
	var right_h := right_of(view_yaw())
	var m := Vector2(fwd_h.x * in_fwd + right_h.x * in_right, fwd_h.z * in_fwd + right_h.z * in_right)
	var ml := m.length()
	if ml > 1e-4: m /= ml
	asked = 1.0 if ml > 0.05 else 0.0; input_mag = lerpf(input_mag, asked, exp_k(6.0, sdt))
	var want_crouch := not shore_is_airborne and in_up < -0.5 and water_depth <= 0.68
	shore_crouch_blend = lerpf(shore_crouch_blend, 1.0 if want_crouch else 0.0, exp_k(10.5, sdt))
	if shore_crouch_blend < 0.004: shore_crouch_blend = 0.0
	var depth_speed_scale: float = lerpf(1.0, c.wade_min_speed_scale, smoothstep01(0.06, 0.98, water_depth))
	# (girl's sprint, 26 Dec) the button half down she jogs, all the way down she works up from the jog to a sprint; wading and in the air she does not
	if land_sprint > 0.0:
		# (out to the sea she eases back to the jog before her boots are in it)
		var to := pos + Vector3(shore_vel_xz.x, 0.0, shore_vel_xz.y) * SPRINT_LOOK; var there := _floor_y(env, to.x, to.z) if env.has("floor_height") else raw_floor_y
		var dry: bool = water_depth < 0.02 and not (c.has_surface and is_finite(there) and there < surf_y - 0.02)
		var push := smoothstep01(0.55, 0.95, _in(inp, "boost_amount", 1.0 if in_boost else 0.0)) if in_boost and dry and not want_crouch and ml > 0.7 and shore_vel_xz.length() > 0.8 * c.jog_speed else 0.0
		land_sprint_w = clampf(land_sprint_w + (sdt / SPRINT_S if push > land_sprint_w else -sdt / 0.3), 0.0, maxf(push, land_sprint_w - sdt / 0.3)) if not shore_is_airborne else land_sprint_w
	else: land_sprint_w = 0.0
	var base_spd: float = (c.crouch_speed if want_crouch else (lerpf(c.jog_speed, maxf(land_sprint, c.jog_speed), land_sprint_w * (1.0 - wade_blend)) if in_boost else c.walk_speed)) * depth_speed_scale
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
	shore_leg_k = LN2 / maxf(1e-4, hl); shore_leg_cap = 0.0
	shore_vel_xz = prev_v.lerp(des, kv)
	if not c.thalassa_exact and not shore_is_airborne and float(c.get("land_accel", 0.0)) > 0.0:
		# MOMENTUM (motion 10 r2, critique F5: "she stops like a cursor", sprint to feet together in 4 frames). ROOT: on
		# land her velocity was a first-order lag on the stick and nothing else (half-life 0.125 s): let go at a run it
		# fell 13.6 m/s^2 in the first tick (1.4 g, more than feet on the ground can give) and she was at a walk within
		# 0.1 s and 15 cm, before a foot could be put down to do it; starting, the same the other way. A body on legs
		# has momentum: its velocity changes only as fast as the foot on the ground can push (a bounded acceleration,
		# land_accel / land_brake). The lag still shapes the end of the change (the settle); the feet and the trunk
		# take the acceleration from here (foot_placer: the landing's lead, the trunk's lean)
		var a_cap: float = float(c.land_brake if target_spd <= 0.05 else c.land_accel) * sdt
		var dvv := shore_vel_xz - prev_v
		shore_leg_accel = 0.0; shore_leg_cap = a_cap / sdt
		if dvv.length() > a_cap:
			shore_vel_xz = prev_v + dvv * (a_cap / dvv.length())
			shore_leg_accel = a_cap / sdt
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
		shore_jump_ready = jump_ready.y if shore_vel_xz.length() > 0.7 else jump_ready.x
		shore_jump_anticip_timer = 0.042 if diving_into_sea else shore_jump_ready
	if shore_jump_queued:
		shore_jump_anticip_timer -= sdt
		var dur_ant := 0.042 if shore_jump_pending_dive else shore_jump_ready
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
	var floor_was := shore_floor_y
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
		if c.thalassa_exact:
			pos.y = lerpf(pos.y, target_eye_y, exp_k(SHORE_RISE_RATE if shore_rise_lag > 0.0 else 18.0, sdt))
		else:
			# ROOT (drawn frames, check_drawn D1: B12, a 30 cm step up at 3.87 s and down at 7.10 s, her pelvis and all of her
			# 45-48 mm in one tick at 60 Hz, 211 mm at 20 Hz; B37's stairs 25-28 mm on every tread): on her feet the eye, and
			# the ground the rig stands her on (body_rig ground_follow, the same follow), went to the floor's height first
			# order (18 /s), so a step of the floor under her was a step of her SPEED: 0.3 m x 18 /s, 4.5-5.4 m/s upward from
			# rest in one tick. A body rises onto a step with its legs: its height follows critically damped (SHORE_EYE_W),
			# with a speed of its own, so its acceleration is finite
			if was_air: _shore_eye_v = 0.0     # (landed: the fall's speed is the landing's to take up, shore_landing_impact)
			var ew := 2.0 * SHORE_RISE_RATE if shore_rise_lag > 0.0 else SHORE_EYE_W
			_shore_slope = slope_rate(_shore_slope, eff_floor - floor_was, shore_vel_xz.length(), sdt) if is_finite(floor_was) else 0.0
			var ef := follow_crit(pos.y, _shore_eye_v, target_eye_y + _shore_slope * (2.0 / ew - 1.0 / 18.0), ew, sdt)
			pos.y = ef.x; _shore_eye_v = ef.y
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
	# (drawn frames) rising through the band on a breach's push she is launching, not treading (the push below)
	if not c.thalassa_exact and _breach_t >= 0.0 and not enclosed: treading = false
	var underwater: bool = (not c.has_surface) or pos.y < surf_y - 0.15 or treading
	surface_tread_blend = lerpf(surface_tread_blend, 1.0 if treading else 0.0, exp_k(6.5 if treading else 8.0, sdt))
	if surface_tread_blend < 0.004: surface_tread_blend = 0.0
	tread_now = treading
	tread_would = c.has_surface and not wants_dive and (enclosed or not jump_held or (not c.thalassa_exact and not breach_armed))
	tread_bound = tread_would and jump_held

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
		_floor_sense(sdt, env, eff_up, shore_floor_y, shore_floor_normal, surf_y)
		var fl: Array = _floor_line(a - Vector3(0.0, eff_up, 0.0), eff_up, fwd_h, get_speed(), 1.0 - surface_tread_blend)
		a = fl[0]; dive_kick = fl[1]
	elif not c.thalassa_exact:
		floor_h = INF; _floor_zone = 0.0; floor_press = 0.0; _floor_rate = 0.0
	var al := a.length()
	var has_input := al > 0.05
	asked = minf(Vector2(in_fwd, in_right).length(), 1.0); input_mag = lerpf(input_mag, clampf(al, 0.0, 1.0) if has_input else 0.0, exp_k(5.5, sdt))
	if not c.thalassa_exact:
		# (living hover) leaving resting palms, the fingertips' push comes first: her stroke and kick wait for it (the
		# reflex lifts the palms on the stick, input_mag above, as they push)
		_sup_sense()
		# (her limbs' recoil: in her hover, drifting in her trim, the trunk answers her limbs' own moves, the reach to the
		# sand, the hands' scull, a fin flick, a look; swimming, the rig draws its own recoil on the kick's wave)
		# (the trunk takes it through the shoulder girdle and the spine, which give: over RECOIL_T, its sum kept)
		var rk := exp_k(1.0 / RECOIL_T, sdt)
		if underwater and not has_input: vel -= _recoil * rk * clampf(floor_trim, 0.0, 1.0)
		_recoil *= 1.0 - rk
		if has_input and not _had_input and underwater and _push_t < 0.0 and support_w() > 0.5: _push_t = 0.0; _push_d = _push_line(); _push_p0 = att_pitch
		_had_input = has_input
		if _push_t >= 0.0:
			if _push_t < SUP_PUSH.x and has_input:
				has_input = false; a = Vector3.ZERO; al = 0.0
			else: _push_t = -1.0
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
	if jets:
		_jet_ask(spr, float(_in(inp, "boost_amount", 1.0)))
		base_max = lerpf(c.cruise_speed, c.sprint_speed, clampf(jet_want / JET_LEAD.x, 0.0, 1.0)) if spr else float(c.cruise_speed)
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
	# ROOT (drawn frames, check_drawn D1: B29 at 3.50 s, her pelvis and all of her 47 mm in one tick at 60 Hz; B28 at
	# 3.65 s 34 mm; B29 at 5.07 s): rock was only a collision. She swam into it at full speed and the resolve took the
	# speed into it away in the tick they met (3.2 m/s -> 0 head on at the 0.8 m cave's mouth; 1.5 m/s turned upward on
	# the tube's lip). A swimmer sees the rock she swims at and does not run into it: as with the floor (FLOOR_T), her
	# speed toward what lies in her way is held to what her distance from it lets her brake from, WALL_BRAKE (her hands
	# and legs against the water): she arrives slowly, or turns along it. The adapter says what her swim sphere would
	# meet along her travel within her braking distance (env.wall_ahead); the plane is kept through the tick's sub-steps
	var wall_n := Vector3.ZERO
	var wall_d := 0.0
	var wall_p0 := pos
	if not c.thalassa_exact and underwater and env.has("wall_ahead"):
		var w_spd := vel.length()
		if w_spd > WALL_SEE_V:
			var w_hit: Dictionary = env.wall_ahead.call(vel / w_spd * (w_spd * w_spd / (2.0 * WALL_BRAKE) + w_spd * sdt + 0.05))
			if not w_hit.is_empty():
				wall_n = w_hit.n
				# m along the normal, to where her shape rests against it (the adapter's skin: a body that comes to its skin
				# with speed left is put back out by it in one tick, 10 mm on the tube's lip and its roof, B28 at 3.72 and 3.95 s)
				wall_d = maxf(0.0, float(w_hit.d) * maxf(0.0, -(vel / w_spd).dot(wall_n)) - float(w_hit.get("skin", 0.0)))
	for i_sub in n_sub:
		var first := i_sub == 0
		var jet_push := _jet_step(h) if jets else 0.0
		if jets:     # (her jets) her way is theirs while they lead, and the glide's after them until she is back at her own speed
			var carried := jet_lead or (jet_carry > 0.0 and has_input and stroke_w < 0.5 and vel.length() > float(c.cruise_speed) * JET_CARRY)
			jet_carry = move_toward(jet_carry, 1.0 if carried else 0.0, h / (0.18 if carried else 0.45))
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
			_breach_t = -1.0     # (back in the water a breach's arc is over)
			if c.classic_drag:
				vel += a * (38.0 if spr else 27.0) * h
				vel *= exp(-3.45 * h)
				var spd := get_speed()
				if spd > base_max:
					vel *= lerpf(spd, base_max, clampf(h * 8.0, 0.0, 1.0)) / spd
			elif has_input:
				var throttle := minf(al, 1.0)
				var dir := a / throttle
				if first: wish = dir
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
					var carve_k := exp_k(c.carve_redirect * 8.5 * auth_c * lerpf(1.0, STROKE_TURN.x, stroke_w), h)
					# ROOT (drawn frames, check_drawn D1: B25 at 4.00 s, pelvis 16 mm in one tick as her line turned 97 deg, from a
					# dive to a rise): asked a line a little over a right angle from her travel (opposing under 0.15), the carve
					# took her speed along it as max(0, v_dot): the part against her new line, up to 0.15 of her speed
					# (0.52 of 4.6 m/s here), was dropped in one tick. The carve turns the speed she has at its own rate
					var aligned := lerpf(maxf(0.0, v_dot) if c.thalassa_exact else v_dot, cur_spd, carve_k)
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
				var legs_wait: bool = _launch_palms and _push_free and launch_t >= 0.0     # (push lift) pushed off her palms her legs wait for her hands to leave the sand (their wave does not build under the held launch)
				var lt_hold := launch_t
				var drive: float = _kick_step(h, kicking and not legs_wait, spr, first and _in(inp, "boost_just_pressed", false), throttle) if not c.thalassa_exact else 0.0
				# (push lift 2) ROOT of a swim-off that went by the tick: the wait's kick step let go of the push-off (a kick
				# not wanted resets launch_t and the tip), so the next sub-step began it again, every other sub-step. Which
				# of the two the last palm's leaving fell on decided her launch: held from her palms (first downbeat
				# SUP_KICK_AT on, no arms' stroke) or begun afresh (the arms' stroke push, the downbeat 0.45 s on). It fell
				# on the fresh one at 20-120 Hz in B91c/B91d, so the downbeat came 0.45 s late, and by the sub-step's
				# parity it raced the reflex's seabed brush, J52 B91d 120 Hz. The wait holds the launch's clock and its tip
				if legs_wait:
					launch_t = lt_hold; _tip_t = 0.0; _tip_fin = -1.0; _tip_from = att_pitch
				if _gather_t >= 0.0: _gather_t += h     # (r4 launch) her gather's clock (it runs through the legs' wait)
				if not kicking: _palm_after = -1.0; _arm_dv = 0.0; _beat_dv = 0.0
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
						# (push lift) pushing off resting palms her hands are on the sand, not stroking: her legs start her (the
						# launch's clock starts SUP_KICK_AT short of its sweep and waits there until her last palm leaves the sand)
						_launch_palms = _push_free and not c.thalassa_exact
						launch_t = maxf(0.0, LAUNCH_SWEEP_AT - SUP_KICK_AT) if _launch_palms else 0.0
						_gather_t = 0.0 if _launch_palms else -1.0; _lk_prev = leg_k; _palm_after = -1.0     # (r4 launch)
						_tip_t = 0.0; _tip_fin = -1.0; _tip_from = att_pitch; _tip_goal = asin(clampf(dir_line.y, -1.0, 1.0))     # (swim r9) her tip's clock, from where she floats
						if amp0 < 0.03: kick_ph = floorf(kick_ph) + 1.0 + KICK_FOOT_LAG + 0.296 - 0.68 * (LAUNCH_SWEEP_AT + _launch_push() - launch_t)
						# (lever 5 r2) a dive's push-off: her push's line bends with her (_dive_bend), and her phrase starts here
						_dive_po = dive_kick
						if _dive_po:
							dir = _dive_bend(dir_line)
							v_par = vel.dot(dir)
							_phrase_off = kick_ph - KICK_PHRASE * 0.85
					var servo := 1.0
					var along: float = att_along(dir) if not c.thalassa_exact else 1.0     # (attitude) her legs push along her body
					_comes_round = maxf(turn_by_hand, _comes_round * exp(-h / ROUND_FADES)) if _comes_round > 0.01 or turn_by_hand > 0.0 else 0.0
					if _comes_round > 0.0: along *= lerpf(1.0, pow(clampf(Vector3(-sin(att_yaw), 0.0, -cos(att_yaw)).dot(Vector3(dir.x, 0.0, dir.z).normalized()) if Vector2(dir.x, dir.z).length() > 0.2 else 1.0, 0.0, 1.0), 3.0), _comes_round)     # (29 Dec 2026) ... and it is her body's heading too: while her hands still bring her round, what she pushes off with does not carry her where she does not lie yet (120 deg aside, just as her palms left the sand, she was off at 1.5 m/s before she had come halfway round, and her hips swung 41 cm out)
					# (swim r9) ROOT of a push-off whose own pushes hardly moved her (and by the tick rate): her travel across the
					# line was taken AFTER the push-off's pushes were added along it, so each tick's push went into the cross
					# term too, negated, and the steering below took all but exp_k(rate, sdt) of it back out (8 % at 60 Hz,
					# 21 % at 20 Hz, 4 % at 120 Hz: rounds 5-8's sweep impulse, LAUNCH_SHARE, gave 0.1-0.2 m/s, the catch-up
					# servo the rest). The cross term is her travel off the line as it stood
					var perp2: Vector3 = vel - dir * v_par
					if launch_t >= 0.0:
						launch_t += h
						if _launch_palms and _push_free and launch_t > LAUNCH_SWEEP_AT - SUP_KICK_AT:
							# (push lift) her first downbeat waits for her hands to leave the sand (it ran her over the second palm,
							# J78 peel 0.55 m/s, J57), and the kick's wave waits with it (its feet top their rise as the sweep ends)
							kick_ph -= kick_hz * (launch_t - (LAUNCH_SWEEP_AT - SUP_KICK_AT))
							launch_t = LAUNCH_SWEEP_AT - SUP_KICK_AT
						var lu := clampf((launch_t - LAUNCH_SWEEP_AT) / _launch_push(), 0.0, 1.0)
						launch_tuck = 0.0     # (swim r9: no gather)
						if _launch_palms:
							# (r4 launch) her first downbeat's push: what her knee sweeps out of the gather into her line
							if launch_t > LAUNCH_SWEEP_AT: v_par += LAUNCH_KICK_K * maxf(0.0, _lk_prev - leg_k) * along
						elif launch_t > LAUNCH_SWEEP_AT: v_par += LAUNCH_SHARE * v_top * 6.0 * lu * (1.0 - lu) / LAUNCH_PUSH * along * h
						if launch_t < LAUNCH_STROKE.x:     # (swim r9) her arms' stroke's push (its couple turns her: the attitude)
							var gu := launch_t / LAUNCH_STROKE.x
							if not _launch_palms: v_par += (DIVE_STROKE if _dive_po else LAUNCH_STROKE.z) * v_top * 6.0 * gu * (1.0 - gu) / LAUNCH_STROKE.x * h * lerpf(1.0, along, _comes_round)     # (lever 5 r2: a dive's, a full pull; push lift: not off her palms, which peel one by one: their stroke's push came on at its peak as the second let go, 4 m/s2, J78 peel 0.55 m/s)
						servo = smoothstep01(0.5, 1.0, lu) if not _launch_palms else 0.0     # (r4 launch: off her palms her legs start her, no catch-up through the sweep)
						if lu >= 1.0:
							if _launch_palms: _palm_after = 0.0
							launch_t = -1.0; launch_tuck = 0.0; _gather_t = -1.0
					# (swim r11) her travel off her line comes round as her bank holds the turn (its yaw part; climbing and diving
					# at the steering's own rate)
					var p_lat := _yaw_axis(dir) * perp2.dot(_yaw_axis(dir))
					var turn_k: float = rate * lerpf(1.0, STROKE_TURN.y, stroke_w)
					perp2 -= p_lat * exp_k(turn_k * att_turn_auth, h) + (perp2 - p_lat) * exp_k(turn_k, h)
					var glide_c: float = c.glide_c
					if stroke_w > 0.0:     # (her stroke's push) the drawn stroke drives her, not the unseen kick nor the servo
						glide_c = lerpf(glide_c, lerpf(STROKE_C.x, STROKE_C.y, smoothstep01(1.5, float(c.cruise_speed), v_top)), stroke_w)
						drive = lerpf(drive, _stroke_drive(stroke_u + stroke_rate * h * float(i_sub)) * (clampf(stroke_rate * 5.0, 0.0, 1.0) * (1.0 - 0.5 * jet_n) if jets else 1.0), stroke_w)     # (her jets: in water that already runs back her hands find less to push on; turning back they push nothing)
						servo *= 1.0 - stroke_w
					# the speed the wave holds her at (its mean thrust against the drag there), a boost press' burst on top
					var v_goal: float = v_top * (c.kick_over.y if spr else c.kick_over.x) + kick_bonus
					if jets:     # (her jets) her own swimming gives her cruise, whatever the button says; they do the rest, along her body
						v_goal = (float(c.cruise_speed) + dive_bonus + slip_bonus) * throttle * float(c.kick_over.x)
						drive *= 1.0 - jet_carry * (1.0 - stroke_w); servo *= 1.0 - maxf(jet_carry, clampf(jet_n / JET_HELP.x, 0.0, 1.0))
						if jet_push > 0.0: v_par += jet_push * lerpf(JET_LEAN, 1.0, along) * h
					if stroke_w > 0.0: v_par -= STROKE_WEIGHT * v_goal * v_goal / glide_c * dir.y * stroke_w * h
					var dv_beat: float = v_goal * v_goal / glide_c * drive * along * h
					if _palm_after >= 0.0 or _beat_dv > 0.0:
						# (r5 approach) off her palms, her first beats reach her through the water's give too (ARM_PULL_T), as her
						# pulls do: the beat after her sweep, which carries her on, swells and fades over ~0.4 s (its push at once,
						# 0.6 -> 1.27 m/s at 2.8 m/s2, fell to nothing in 0.2 s, test J92). Once the swim-off's servo is the
						# cruise's again (PALM_HOLD) her beats push at once, as in her cruise
						# (r7 ceiling, fault 4; J97) while her arms' pulls are to come or under way her legs' beats steady her more
						# than they drive (BEAT_PULL_CUT, eased: _pull_w): the pulls she shows are what take her on (the beat after
						# the sweep landed on the pulls' end, 1.9 m/s2 with both hands nearly still)
						_pull_w += ((1.0 if _pull_pending else 0.0) - _pull_w) * (1.0 - exp(-h / BEAT_PULL_T))
						if _palm_after >= 0.0: _beat_dv += dv_beat * (1.0 - BEAT_PULL_CUT * _pull_w); dv_beat = 0.0
						var dv_b := _beat_dv * (1.0 - exp(-h / BEAT_GIVE_T)) if _palm_after >= 0.0 else _beat_dv
						dv_beat += dv_b; _beat_dv -= dv_b
					v_par += dv_beat
					if _arm_dv > 0.0:     # (r5 approach) her arms' pulls (ARM_PULL_K)
						var dv_a := _arm_dv * (1.0 - exp(-h / ARM_PULL_T)) if _arm_dv > 1e-4 else _arm_dv
						v_par += dv_a * along; _arm_dv -= dv_a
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
					if v_par < v_top:
						var dv_c: float = (v_top - v_par) * exp_k(rate * catch_up * servo * al_s, h)     # (attitude: as far as her body lies in her line)
						if _palm_after >= 0.0:
							# (r5 approach) after her downbeat off her palms: none while her arms' pulls are to come or under
							# way, then in over PALM_EASE_T to PALM_SERVO at most (the speed is her strokes')
							if _pull_pending: _palm_ease = 0.0
							else: _palm_ease += h
							dv_c = minf(dv_c, PALM_SERVO * smoothstep01(0.0, PALM_EASE_T, _palm_ease) * h)
							_palm_after += h
							if _palm_after > PALM_HOLD: _palm_after = -1.0
						v_par += dv_c
					if v_par > 0.0: v_par /= 1.0 + v_par * h / glide_c     # water's drag, speed squared (exact for this step)
					vel = dir * v_par + perp2
					_lk_prev = leg_k
				else:
					var give := maxf(way_w, stroke_w) if ways else 0.0     # (her strokes push her here too: up, back, sideways; she was drawn along at one even speed)
					if give > 0.0: tv *= 1.0 + WAY_SWELL * give * ((way_push if way_w >= stroke_w else _stroke_drive(stroke_u + stroke_rate * h * float(i_sub))) - 1.0) * (1.0 - opposing)
					vel += (tv - vel) * exp_k(rate, h)
				var new_spd := get_speed()
				var soft_cap := ((base_max if not jets else maxf(base_max, float(c.sprint_speed) * minf(1.0, 0.7 + jet_carry))) + dive_bonus + slip_bonus) * 1.24     # (her jets: no brake as the button comes up, she glides)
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
					if jet_push > 0.0: v1 += jet_push * h     # (her jets run down)
					vel *= v1 / cur
				if c.thalassa_exact and get_speed() < 0.04: vel = Vector3.ZERO     # (living hover: the exact path's dead-band only; off it the drift dies on the water and her hands, never snapped to rest)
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
				if floor_trim > 0.0 and not has_input and not _push_free:     # (push lift: pushing off her palms her hands press the sand, they do not scull; the rest plane does not hold her down on them)
					var vg := (_floor_rate - fh_now / FLOOR_T) * (1.0 if fh_now < 0.0 else floor_press)
					vel.y += (vg - vel.y) * exp_k(FLOOR_HOLD_K * floor_trim, h)
			if rest_kicks: _rest_step(h, underwater and not has_input and not treading)
			if not c.thalassa_exact and underwater and not has_input and not treading: _hover_step(h, clampf(floor_trim, 0.0, 1.0))     # (living hover)
			if not c.thalassa_exact and _push_t >= 0.0:
				# (living hover) the fingertips' push: her shoulders lifted, her nose up SUP_PUSH.y on a minimum-jerk curve,
				# followed (push lift 2)
				var pu := clampf(_push_t / SUP_PUSH.x, 0.0, 1.0)
				var mj := pu * pu * pu * (10.0 + pu * (-15.0 + 6.0 * pu))
				var p_rate := SUP_PUSH.y * 30.0 * pu * pu * (1.0 - pu) * (1.0 - pu) / SUP_PUSH.x + SUP_PUSH_K.y * (_push_p0 + SUP_PUSH.y * mj - att_pitch)
				att_rate += (p_rate - att_rate) * exp_k(SUP_PUSH_K.x, h)
				# (push lift) and her palms push her away from them along her opening arms, which then come to their stop and
				# hold her there (push lift 2: her speed along the line followed on its plateau; across it she is free; r8
				# push: the line is the arms' and straight up, SUP_PUSH_LIFT and SUP_PUSH_RISE, her chest up ~22 mm)
				var pdl := _push_d.length()
				if pdl > 1e-4:
					var pdn := _push_d / pdl
					var g := 1.0
					if pu < SUP_PUSH_RAMP: g = pow(sin(0.5 * PI * pu / SUP_PUSH_RAMP), 2.0)
					elif pu > 1.0 - SUP_PUSH_RAMP: g = pow(sin(0.5 * PI * (1.0 - pu) / SUP_PUSH_RAMP), 2.0)
					var pv := (pdn * SUP_PUSH_LIFT + Vector3.UP * SUP_PUSH_RISE) * pdl
					var pvl := pv.length()
					pv /= pvl
					var vd := pvl * g / ((1.0 - SUP_PUSH_RAMP) * SUP_PUSH.x)
					vel += pv * ((vd - vel.dot(pv)) * exp_k(SUP_PUSH_K.x, h))
				_push_t += h
			elif not c.thalassa_exact and _push_free and sup_on:
				# (push lift) pushed up, the palm still on the sand holds her trunk where the push left it, until it peels
				# (push lift 2: her pitch held on the push's line; damping her turn alone let buoyancy's couple turn her back)
				att_rate += (SUP_PUSH_K.y * (_push_p0 + SUP_PUSH.y - att_pitch) - att_rate) * exp_k(SUP_PUSH_K.x, h)
				# (and her travel: the hands still down hold it by their weight, a hand on its fingertips little; once the first
				# has peeled she leans on over the hand still down, forward at SUP_CREEP, its arm swinging over it; and her
				# height: she rests on her straight arms, push lift 2, she sank back 3-4 mm as they were to peel)
				var both: bool = _sup[0].on and _sup[1].on
				var ka := 1.0 - exp(-(SUP_ANCHOR * _rest_load() if both else SUP_CREEP_K) * h)
				var cr := forward(yaw, 0.0) * (0.0 if both else SUP_CREEP)
				vel.x += (cr.x - vel.x) * ka; vel.z += (cr.z - vel.z) * ka
				vel.y -= vel.y * ka
			if has_input:
				swim_phase += h * (10.6 if spr else 6.2)
		else:
			if not c.thalassa_exact: _kick_step(h, false, false, false, 0.0)     # (kick oscillator)
			# above water: buoyant arc, gravity plunge, dolphin breach
			vel.x += a.x * (4.5 if enclosed else 10.0) * h
			vel.z += a.z * (4.5 if enclosed else 10.0) * h
			if c.thalassa_exact:
				vel.y -= 15.5 * h
				if not enclosed and pos.y < surf_y + BREACH_BAND and jump_held:
					vel.y = maxf(vel.y, 5.8)
			else:
				# ROOT (drawn frames, check_drawn D1: B25 at 7.72 s and B27 at 1.03 s, the pelvis and the whole body with it 47 mm
				# in one tick at 60 Hz): the breach SET her speed, vel.y = max(vel.y, 5.8): 2.8 -> 5.8 m/s in one tick, 180 m/s2
				# at 60 Hz, and then the tread's spring took her in the band she was still rising through (its damping, 5.8 /s
				# on 5.8 m/s: her top 1.05 m over the water at 20 Hz, 0.88 at 60, 0.83 at 120). The breach is her last kick
				# through the surface: a push that lifts her over BREACH_PUSH_S (a body's push has a duration), sized so that her
				# arc tops out where the one-tick launch's did from here with no tread in its way (energy: over the push she
				# rises v0 T + N T / 2 and leaves it at v0 + N, N its gain net of her weight; v0 + N = w solves
				# w2 + g T w + g T v0 = 5.8 2). The same arc at every tick rate, and she is not treading while it carries her up
				if _breach_t < 0.0 and not enclosed and pos.y < surf_y + BREACH_BAND and jump_held and breach_armed:
					breach_armed = false
					tread_would = c.has_surface and not wants_dive     # (motion10 r2) the arm spent, the surface takes her when she is back
					tread_bound = tread_would
					# GARY, 28 Dec 2026: "Splash size should act accordingly to how much force one uses when breaching the surface".
					# ROOT (her leap was one size, however hard she came up; with her jets on it was a third LOWER): the launch aimed
					# at 5.8 m/s whatever she brought, and who came faster than 3.5 m/s got no push at all, so the tread's spring
					# caught her on the way out. Now her last kick ADDS to what she brings, and a slow rise has no kick: from her
					# plain swim up (2.4 to 3.4 m/s) the leap is what it was, with her jets full (5 m/s) it is nearly twice as high
					var gt := 15.5 * BREACH_PUSH_S
					var goal := minf(lerpf(vel.y, maxf(5.8, vel.y + BREACH_KICK), smoothstep01(0.8, 2.4, vel.y)), 8.5)
					var w := 0.5 * (-gt + sqrt(maxf(0.0, gt * gt - 4.0 * (gt * vel.y - goal * goal))))
					var push := (w - vel.y) / BREACH_PUSH_S + 15.5
					if push > 0.0:
						_breach_t = 0.0
						_breach_acc = push
				if _breach_t >= 0.0:
					vel.y += _breach_acc * clampf(BREACH_PUSH_S - _breach_t, 0.0, h)
					_breach_t += h
					if _breach_t >= BREACH_PUSH_S and vel.y <= 0.0: _breach_t = -1.0
				vel.y -= 15.5 * h
				fall_v -= 15.5 * h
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
			if jets and kick_live: k_att = maxf(k_att, clampf(jet_n * 1.4, 0.0, 1.0))     # (her jets turn her into her line)
			# (swim r9) pushing off, her kick's steering comes with her first downbeat: the arms' stroke starts her tip alone
			# (round 9's first try steered from the stick, the kick's critically damped pull toward her line with the stroke
			# on top: 75 deg/s 0.6 s in, 10 -> 80 deg in 1.07 s)
			if launch_t >= 0.0: k_att *= smoothstep01(LAUNCH_STEER.x, LAUNCH_SWEEP_AT + _launch_push(), launch_t)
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
				# (r4 rate) the zone from her centre now, against the floor sensed this tick (_floor_sense runs once a tick): the
				# tick's _floor_zone held her trim's onset to the tick, and the trim fold's lead leg, chosen on the substep the
				# trim comes in as she slows past TRIM_FOLD_V.x, went by the tick rate (B91b: 20 Hz a tick late, past it)
				w_t = (1.0 - smoothstep01(FLOOR_ZONE.x, FLOOR_ZONE.y, body_centre_y() - floor_seen)) * (1.0 - smoothstep01(TRIM_UP.x, TRIM_UP.y, att_pitch)) * (1.0 - k_att) * (1.0 - clampf(surface_tread_blend, 0.0, 1.0))
			floor_trim = w_t
			var k_hold := k_att + w_t
			if w_t > 1e-4: goal = (k_att * goal + w_t * _floor_slope) / k_hold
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
			# (lever 5 r2: a dive's push-off's legs are the chain's to its end, pushing_off)
			# (r7 ceiling, fault 1; J95) ROOT of the legs snapping straight in one tick at the end of the kick-off (B91c 19.57 s,
			# right knee 27 -> 11 deg in one 8 ms tick at 120 Hz): off her palms the legs were the chain's (hold 0) to the
			# sweep's last sub-step and the kick's (hold = lg.z, ~1) from the next, so the chain's knee still lagging her
			# kicking line (0.15 rad, the sweep's minimum-jerk drive ends before the chain does) vanished from the drawing at
			# once. The hand-over now runs through the sweep's second half (PALM_HAND: smooth, 0 -> 1 on the sweep's own
			# clock), so the drawn knee straightens with the sweep; at its end the hold is lg.z as before
			var po_w := 0.0
			if launch_t >= 0.0 and _launch_palms and not (_dive_po and _tip_t >= 0.0):
				po_w = smoothstep01(PALM_HAND.x, PALM_HAND.y, (launch_t - LAUNCH_SWEEP_AT) / PALM_PUSH)
			_leg_hold = lg.z if not pushing_off() else lg.z * po_w
			# (lever 5) in trim she holds her legs (TRIM_LEGS): her hold passes from the kick to the trim with no gap (a gap
			# let her relaxed hips fold her thighs under her, her toes swinging down to the sand as she let go), and her knees
			# bend into it gently as she slows, each leg its own, the feet coming up (_trim_fold_step). The rig draws the chain's bend (_leg_hold is the kick's)
			_trim_fold_step(h, w_t)
			# (living hover) two first-order stages of half the lead each: the trailing knee keeps its bend a beat, then follows
			# (one stage set off on the same tick as the chain, only slower, and a fin's flick ending then read as its start)
			_knee_trail0 += (leg_k - _knee_trail0) * exp_k(2.0 / TRIM_LEG_LEAD, h)
			_knee_trail += (_knee_trail0 - _knee_trail) * exp_k(2.0 / TRIM_LEG_LEAD, h)
			var going := launch_t >= 0.0 or kick_live
			if going and not _going_was and _trim_leg_w > 0.5:     # (she starts to swim out of her trim)
				_release_t = 0.0
				# a flick of the trailing leg's fin under way is kept in that knee's bend, to be let go with it (cut off, the
				# knee fell from its flick as the other took up the kick: the two started as one)
				if _fin_t >= 0.0 and _fin_side != _fold_lead:
					var fk := FIN_KNEE * 0.5 * (1.0 - cos(TAU * _fin_t / FIN_FLICK.y)) * clampf(floor_trim, 0.0, 1.0)
					_knee_trail0 += fk; _knee_trail += fk
					_fin_t = -1.0; _fin_side = -_fin_side
			elif _release_t >= 0.0:
				_release_t += h
				if _release_t > 1.2: _release_t = -1.0
			_going_was = going
			if w_t <= 1e-4: trim_room = 0.0
			if w_t > 1e-4:
				# (r7 ceiling, fault 2; J96) ROOT of B44's legs dropping onto the sand as she lets go at a run low over it (toes
				# 325 -> 66 mm, knees to 70-87 mm over the sand): still running her hold on her legs is light (TRIM_RUN_HOLD,
				# they sink a little under her line, her drag's brake), and with her centre 0.27 m over the sand there is no
				# room under her for them to sink into: the weight dropped them until the sand held them. Low over the sand
				# she holds them in her line as her trim does (TRIM_ROOM: her centre's height, smooth), however fast she runs
				var room_w := 1.0 - smoothstep01(TRIM_ROOM.x, TRIM_ROOM.y, body_centre_y() - floor_seen) if is_finite(floor_seen) else 0.0
				trim_room = room_w
				var zt := TRIM_LEGS.z * w_t * lerpf(TRIM_RUN_HOLD, 1.0, maxf(_trim_leg_w, room_w))     # (lever 5 r2: still running she holds her legs only lightly, long, and they sink a little under her line; she takes them into her trim as she folds them, _trim_fold_step)
				var kn := lerpf(lg.y, TRIM_LEGS.y, maxf(_trim_leg_w, TRIM_ROOM_KNEE * room_w))     # (r7 ceiling: and low over the sand her knees soft, not a plank)
				lg = Vector3((lg.z * lg.x + zt * TRIM_LEGS.x) / (lg.z + zt), (lg.z * lg.y + zt * kn) / (lg.z + zt), minf(1.0, lg.z + zt))
			_att_step(h, _k_line, goal, underwater, lg)
			att_live = lerpf(att_live, 1.0 if underwater else 0.0, exp_k(4.0, h))
			# (swim r9) her heading and bank: she steers while the stick is held in the water (see the block; swim r10: the
			# view's turn and her steering are taken once a tick, before the sub-steps)
			# ROOT (drawn frames, check_drawn D1: B44 at 8.00 s, head 33 mm and spine_03 16 mm against the pelvis in one tick
			# as the stick came on with the view 30 deg off her heading): att_steer is a switch, so her heading's servo came on
			# whole in one tick (0 -> 22 rad/s2) and went off whole as she let go. The rig bows her spine and twists her hips
			# by her turn's RATE (body_rig carve_lat, pelv_twist), so a step of her turn's acceleration is a step of their
			# speed: her waist left her line at 1 m/s from rest in one tick, her pelvis' frame turning 5.7 deg a tick. Her
			# steering is an effort that builds and lets go over ATT_STEER_S: her turn's acceleration is continuous
			# (letting go is quicker than taking hold, ATT_STEER_S.y: eased out over 0.08 s her turn ran on, J71 turn exit
			# head_rate_rise 1.19 at 120 Hz against 1.15. B44's arm solver is touchy to these: at 0.04 / 0.04, 0.06 / 0.04 and
			# 0.10 / 0.05 its left elbow's bend flips for one tick at 6.80 s at 20 Hz, J3; a latent fault of the arm's)
			_steer_w += (att_steer - _steer_w) * (1.0 - exp(-h / (ATT_STEER_S.x if att_steer > _steer_w else ATT_STEER_S.y)))
			var yaw_a := att_yaw
			_att_turn_step(h, _steer_w, yaw_i, _view_rate, underwater)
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
			if heft: pos += (forward(att_yaw, 0.0) - forward(yaw_a, 0.0)) * (cos(att_pitch) * ATT_PIVOT * att_live * (1.0 - clampf(surface_tread_blend, 0.0, 1.0)) * heft_still())
		if wall_n != Vector3.ZERO and underwater:
			var w_vn := -vel.dot(wall_n)
			if w_vn > 0.0:
				var w_left := maxf(0.0, wall_d + (pos - wall_p0).dot(wall_n))
				var w_max := sqrt(2.0 * WALL_BRAKE * w_left)
				if w_vn > w_max: vel += wall_n * (w_vn - w_max)
		pos += vel * h
		if stroke_w > 0.0 and underwater and has_input:     # (her stroke's push) her ride over and under her line
			pos.y -= STROKE_HEAVE.x * TAU * stroke_rate * sin(TAU * (stroke_u + stroke_rate * h * float(i_sub) - STROKE_HEAVE.y)) * stroke_w * (1.0 - surface_tread_blend) * h
	pace = lerpf(pace, get_speed(), exp_k(1.6, sdt)) if stroke_w > 0.0 else get_speed()
	stroke_lack = clampf(1.0 - pace / maxf(0.1, base_max * minf(al, 1.0)), 0.0, 1.0) if has_input and underwater else 0.0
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
	var y := view_yaw()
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

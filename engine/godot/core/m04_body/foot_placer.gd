## M04 Body, core 0.1.0: GDScript port of Thalassa v20.19 core/procedural-locomotion.js BalanceFootPlacer
## (predictSpringTrajectory included). Planted feet stay locked, alternating capture steps, gravity CoM bounce,
## 5-phase procedural jumps. Shore walking uses it in world space (vessel id "world_shore").
## The jump fields the JS returned with toFixed(3) are rounded the same way here.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")

var config := {
	"gravity": 9.81, "stanceHalfWidth": 0.086, "ankleHeight": 0.052, "hipHeightStand": 0.726, "legTotal": 0.680,
	"baseTriggerDist": 0.185, "maxTriggerDist": 0.295, "maxReachWalk": 0.285, "maxReachRun": 0.375,
	"emergencyTrailDist": 0.44, "turnTriggerRad": 0.48, "walkStepDur": 0.38, "runStepDur": 0.285,
	"doubleSupportGap": 0.015, "walkStepHeight": 0.040, "runStepHeight": 0.098,
}

class Foot:
	var planted := Vector3(0, -0.85, 0)
	var lean_prev := NAN
	var vault_pk := 0.0             # (the walk's vault) m: what this foot's swing asks of the hip at its furthest reach
	var vault_at := Vector2.ZERO    # where her hip is then (world xz)
	var vault_t := 2.0              # the swing's clock when that was last read
	var from := Vector3(0, -0.85, 0)
	var to := Vector3(0, -0.85, 0)
	var cur := Vector3(0, -0.85, 0)
	var yaw := 0.0
	var from_yaw := 0.0
	var to_yaw := 0.0
	var to_raw := Vector3(0, -0.85, 0)     # the planner's own landing spot before the foothold check
	var stepping := false
	var t := 1.0
	var dur := 0.32
	var height := 0.036
	var toe_pitch := 0.0
	var lean_pk := 0.0     # the roll its lean alone gave it, last planted tick
	var pre_prev := NAN    # its pre-swing roll's planned pitch, last tick (NAN: not in it)
	var pre_t := 0.0       # s it has been in its pre-swing roll (0: not in it)
	var pre_tc := 0.0      # s it has been the trailing foot of a double support (0: the other foot is not down in front)
	var toe0 := 0.0     # toe pitch at take-off (the swing's own pitch blends in from it)
	var heel_kick := 0.0
	var down_t := 0.0     # s since it touched down (the run's stance clock)
	var run_swing := 0.0     # how much of the run's swing (heel recovery) this swing has, set at lift-off
	var pacc := 0.0
	var pace := 0.0          # (motion10 r2) 1/s: how fast the swing's phase runs now (0: not begun), see swing_pace
	var run_clock := false   # (motion10 r2) the swing was begun on the run's clock (a stance, then a flight), set at lift-off: see swing_clock
	var unroll_w := 0.0      # how much of the level walk's unroll schedule this swing has, set at lift-off
	var was := Vector3.ZERO  # where it was last tick, and how fast it moved (world, m/s)
	var vel := Vector3.ZERO
	var air_v := Vector3.ZERO     # the speed a swing had as she left the ground, run out in the air (see air_carry)
	var lvl := 1.0           # the level-walk weight of this foot's step (its swing and the stand after it), taken at its lift-off
	var pre_lead0 := 0.0     # the pre-swing roll's clock as it left the ground (pre_lead, pre_roll_s)
	var pre_roll0 := 0.12
	var lvl0 := 1.0          # the weight it left the ground with (its roll onto the ball was the step before's)
	# (a swing is a point that moves: a change of landing spot never moves it. Fable review 4 Dec: the landing target
	# jumped 19-47 cm mid-swing on stairs and the stateless lerp(from, to, uh) teleported the foot, 33 m/s)
	var uh_last := 0.0       # share of the way covered, last tick
	var off := Vector3.ZERO  # what the change of landing spot would have moved the foot by: carried, gone by touch-down
	var off_uh := 0.0        # the share of the way at which it was taken
	# (motion hybrid lever 2b, the swing owns the step: see SWING PLAN below)
	var g0 := 0.0            # ground the foot left (world y)
	var g1 := 0.0            # the height its sole lands at (_land_height: the ground under the footprint)
	var hull := -INF         # what the rest of its way asks the sole to clear, last tick (world y)
	var hull_way := PackedFloat32Array()     # and what is left of that from each 3 cm of the way on (from hull_from, over hull_left m to the landing)
	var hull_from := Vector2.ZERO
	var hull_left := 0.0
	var y_off := 0.0         # how far the drawn sole is from the plan (a change of plan, carried and eased out)
	var y_vel := 0.0
	var wait := 0.0          # s its clock has been over while the foot is not yet down on its landing
	var h_lead := 0.0        # share of the swing left for lowering it onto a lower landing
	var h_up := 0.0          # share of the swing it rises before it goes on, onto a higher landing
	var raw := Vector3.ZERO  # where the swing's own path has the ankle this tick (xz), before the leg's reach
	var lift := 0.0          # the swing arc's lift this tick
	var sole := 0.0          # the plan's sole height (world y), last solve
	var legn := -INF         # what the leg (hip to ankle) asks the sole to be above, last solve
	var landed := false      # last solve: the sole is on its landing and the leg has reached it
	var short := INF         # how far (xz) the leg held the ankle from its landing, last solve
	var held_off := Vector2.ZERO     # how far (xz) the leg held the ankle from the swing's own path, last solve
	var replan := false      # a new swing was begun from where the foot was held in the air (this tick)
	var replanned := false   # this swing is such a one
	# tests (stress J75): its last touch-down, as the placer ended the swing
	var td_n := 0            # touch-downs so far
	var td_gap := 0.0        # m the planned sole was above its landing ground
	var td_short := 0.0      # m (xz) the leg held the ankle from its landing
	var td_wait := 0.0       # s it had waited after its clock

var initialized := false
var last_vessel_id = null
var feet := {"L": Foot.new(), "R": Foot.new()}
## Set by the body rig when a planted foot is held back by its reach limits (it would be dragged): step it now.
const DUR_MIN := 0.18
const REPLAN_PACE := 1.0      # m/s: the pace a foot held in the air is taken on to the nearest foothold, along and down (swing_solve)
const FOLLOW_PACE := 3.0      # m/s: a committed foothold that moves slower than this is the same foothold, and followed (update)
const REPLAN_MIN := 0.04      # s: the least such a move lasts
var walk_sup := false         # walking on the ground: support is a state, a foot lifts only when the other has landed (update)
const SIDE_SEP := 0.10       # m: a walking landing at least this far to its own side of the stance foot (two half soles, 2 cm), when level with it
const FORCED_MIN := 0.0
const FORCED_HARD := 0.03     # any request counts; the rig discounts a just-landed foot so the other goes first
var ttl := {"L": INF, "R": INF}     # set by the rig: s until her hip, as it moves now, takes a planted foot out of the leg's reach
var forced := {"L": 0.0, "R": 0.0}     # set by the rig: how far (m) a planted foot is from where the leg can hold it
var out_at := {"L": 0.0, "R": 0.0}     # set by the rig with ttl: how far (m) out of reach a planted foot would be, her hip carried on as it moves now through the other foot's shortest swing (DUR_MIN)
## SWING PLAN (motion hybrid lever 2b, root of the step-edge faults: Fable review 4 Dec). A step over an edge had no
## single owner: the placer's clock planted the foot when its time was up, wherever it was (6-32 cm in the air on 12 of
## 21 failing phase-sweep runs), while six stages in the rig (swing floor hull, held lift, go-ahead search, land drop,
## clearance rate limit, mid-swing cut) each moved the drawn ankle to absorb it. Now the swing is one plan, made here:
## the sole's height is a state (g0 -> g1) that clears the ground along the whole rest of its way (the footprint
## swept to the landing, so what it must clear is known before it gets there and only shrinks as it passes), a change of
## plan is carried as an offset that eases out (never a jump), and the foot touches down when it has arrived: on its
## landing within LAND_TOL, the leg having reached it. The pelvis is lowered for a landing below (body_rig need).
## Set by the rig (non-Thalassa): ground_at(x, z, ref) -> world y of the ground a foot can stand on, coming from ground
## at height ref (NAN for a wall: more than a step above it, or too steep), normal_at(x, z) -> Vector3. A swing's
## ref is the higher of the ground it left and the ground it lands on (its foothold was chosen from the ground it
## left): judged from the floor under her body, the tread a foot was stepping up to from the tread below was a wall
## for as long as her body was still two treads down, and the plan did not know it was there (toe 10 cm into the
## riser, B37).
var ground_at = null
var normal_at = null
var swing_gap := {"L": 0.0, "R": 0.0}     # set by the rig: how far (m) the leg left the drawn ankle short of its target
const SWING_CLEAR := 0.03       # m the sole clears ground above its landing
const LEG_CLEAR := 0.03         # m the line from ankle to hip clears the ground between them (the shin's radius)
const LAND_XZ := 0.01           # m: the ankle is over its landing when this near it
const SWING_PLAN_HL := 0.045    # s: half-life over which a change of plan eases out
                                # (not a filter on a noisy plan: the plan's inputs step by nature, the ground a sole must clear
                                # ends at an edge and a foothold is one tread or the next, and the sole is a mass. What it eases
                                # is y_off alone, the difference between the plan before and after such a step)
const SWING_LOWER_SHARE := 0.35  # share of the swing a 30 cm step down keeps for the lowering
const SWING_RISE_SHARE := 0.22   # share of the swing a foot rises before it goes on, onto a 30 cm higher landing
const LAND_TOL := 0.006         # m: the sole is down when this near its landing ground
const LAND_WAIT_MAX := 0.30     # s: after its clock, the most a swing waits to arrive (then it is put down)
                                # (a fault catcher, not a rule of the walk: every firing is counted (land_late) and fails stress
                                # J75. Round 5: 0 firings in the full suite and the phase sweep at 20 / 30 / 60 / 120 Hz, the
                                # longest wait 0.10 s. Its roots were swings that could not arrive: a landing the pelvis could
                                # not come down to (body_rig _stance_fold, _hip_serves) or the leg could not reach in a turn)
var land_late := 0       # tests: swings put down by LAND_WAIT_MAX (not arrived)
## Optional world check set by the body rig: filter(take_off: Vector3, to: Vector3, yaw: float) -> Vector3 returns
## a landing spot the foot can really stand on (Thalassa's placer only knew a flat deck).
var target_filter = null
var wait_brought := true     # tests: false, a swing whose time is up waits over a landing its leg is taking it away from (stress --fault waitaway)
## Off (null) reproduces Thalassa. Vector3(hip half width, inward reach, outward reach), set by the rig: landing spots
## are kept inside the band the leg can reach sideways, so a strafe doesn't plant a foot the rig then has to drag.
## Vector2(internal, external) rad: how far the pelvis' heading goes from a planted foot's before that leg's hip
## rotation runs out (set by the rig: its pelvis hold, pelv_yaw_off); null: no pelvis plan (Thalassa)
var yaw_reach = null
var pelvis_lag := 0.0          # set by the rig: how far (rad) the pelvis' heading is held from hers now (body_rig pelv_yaw_off)
const PELV_CATCH := 9.0        # /s: the rate the rig takes that hold up at
var lat_reach = null
# (posture BEGIN) standing still she brings her feet home: once idle a moment, a foot more than SETTLE_DIST from its
# standing spot steps there (before, a foot within 22 cm stayed: she stood on in the stride she stopped in, 24 cm
# fore and aft, one knee 30 deg bent, the pelvis 6 cm off her ankles). Set by the rig (off for thalassa_exact).
var settle_idle := false
var idle_t := 0.0
const SETTLE_DIST := 0.035
# (posture END)
## ROOT (critique: "the run is a crouched fast walk": both feet down, support knee 80-90 deg, foot landing 36 cm ahead,
## 2 cm of bounce). Running is a different gait from walking, not a faster one: each foot is down for a stance time
## that shrinks with speed, then leaves the ground whether or not the other has landed, so every step has a flight
## phase; the foot lands a little ahead of the hip, the leg takes the landing like a spring and throws her up again.
## Only with target_filter set (the non-Thalassa rig), and weighted by run_w (0 below run blend 0.30: walking is as it was).
const RUN_CONTACT := 0.47       # m her hip travels over a planted foot: stance time = RUN_CONTACT / speed
const RUN_ST_MIN := 0.18        # s
const RUN_ST_MAX := 0.27
const RUN_FLIGHT := 0.40        # share of each step with both feet off the ground
const RUN_LAND_AHEAD := 0.13    # m: the ankle lands this far ahead of the hip
const RUN_SWING_H := 0.29       # m: heel recovery, the swing ankle comes up towards the seat
const RUN_KNEE_BEND := 0.017    # m the pelvis rides below standing at touch-down and take-off (knee about 20 deg)
const RUN_TRACK := 40.0         # rad/s: how fast the pelvis is brought back onto the stance bounce when something threw it off
## THE WALK'S VAULT (motion 10 r2b). Walking at 1.38 m/s her pelvis fell 5-6 cm at 1.1 m/s into every step and came back
## over the next third of a second: a sawtooth, and with it the knee of the leg she landed on shook (tests/check_drawn.py
## D3, calf reversals at the limit in every walking case). ROOT: a walk had no height of its own. The pelvis stood at
## standing height until the swinging leg, thrown 0.33 m ahead of the hip, ran out of length; then the rig's reach
## safety (body_rig pelvis_yield: "the pelvis is where its planted legs reach", taken at once) brought it down as
## fast as the foot went out, and gave it back at its own slow rate (8 /s) with no regard for where the legs were.
## The dip the placer did plan (geom_drop, for planted feet only) went through two lags (the leg spring and the
## pelvis spring, a fifth of a second each) and arrived as a centimetre.
## A walker vaults over the leg she stands on: the hip is highest over the stance foot, falls as she passes it, is
## lowest where the next foot takes the weight and rises over that one. Its height is a function of WHERE the hip is
## between the two footholds it is passing (the one behind and the one ahead: a planted foot, or where a swinging
## foot left and where it will land), so it has no clock and no lag, and is level over each foothold whatever the
## step's length (one foothold's fall joins the next one's rise with no step in height or pace). How far it falls is
## what the leg coming forward asks at its furthest reach, read from that swing's own plan (the rest of its way,
## its lift, the heel-first foot it lands on) with the hip carried on as she moves; where between the footholds that
## is, is where the curve is lowest. So the pelvis is down before the foot is out, in one fall from mid stance, and
## the reach safety has nothing left to take (yield 0.0-0.3 cm through a walk, was 7.4).
## And the fall is no deeper than people's: the landing is laid out no further ahead than a leg reaches under a hip
## that dips WALK_BOB_MAX (vault_reach; it was a hand-set 0.285 m, 0.40 leg: with the 4-5 cm an eased swing's end
## runs on ahead of a walking hip, a dip of 0.105 leg)
var brake_walk := false   # tests: true lays the braking plant out of a run as the walk's it will be by then (stress --fault stoplurch: 0.44 m ahead of her hip, the pelvis down to it, J146)
var vault_early := true    # (tests: --fault vaultsteep) a late step's fall begins before the foothold
var vault_on := true     # tests: false plants the pelvis the reach safety drops (stress --fault novault)
var vault_y := 0.0         # m: the vault's height below standing this tick (<= 0)
const VAULT_SCAN := 8      # points of the swing's remaining plan the furthest reach is read at
const VAULT_REACH := 0.985     # share of the leg's length a walking leg stretches to (body_rig: reach, moving)
const VAULT_MARGIN := 0.002    # m the plan keeps under the leg's reach
const WALK_BOB_MAX := 0.075    # leg: the most the hip joint falls from mid stance into a step (people's walks, tools/mocap gait bands: bob 0.026-0.046 leg of the smoothed pelvis at a stroll, about 0.065 at the hip joint; a fifth more for the full walk's longer stride)
const VAULT_LATE := 0.082      # share of her travel over a swing its eased end runs on ahead of the hip (a smootherstep's last eighth goes slower than she does: 2/3 x sqrt(1 / (30 x 2.2)), the way being 2.2 times her travel in the swing)
const VAULT_SLOPE := 0.40     # m per m of her travel: the steepest the plan falls, a steady walk's own (5 cm over 0.20-0.25 m of travel: 0.31-0.39)
const VAULT_CARRY_HL := 0.05   # s: half-life over which a change of footholds eases out
var vault_prm: Array = []      # last tick's plan: the footholds ahead and behind (world xz), the fall, where it is lowest
var vault_carry := Vector2.ZERO     # what a change of footholds left to ease out (m, m/s)
const VAULT_CARRY_ACC := 30.0  # m/s2: the most her hips gain on their way up as a change eases out (a hard push of the legs, 3 g)
var vault_carry_hl := VAULT_CARRY_HL     # the half-life the change in hand eases out over
var vault_wcarry := Vector2.ZERO    # what a fall of the walk's weight left to ease out (m, m/s), and its half-life
var vault_wcarry_hl := VAULT_CARRY_HL
var vault_w_last := 0.0             # the vault's weight (walking on, not running), last tick
var carry_soft := true              # (tests: false, stress --fault carrykick) a large change of footholds eases out at VAULT_CARRY_ACC, not in VAULT_CARRY_HL whatever its size
var vault_order := true             # tests: false leaves the plan's hole (stress --fault vaulthole): no drop where the lowest point lies behind a foothold still ahead
var vault_bp := Vector2(NAN, NAN)   # the foothold behind her (world xz)
var fd_heel := 0.0
func heel_pivot(tp: float) -> Vector2:
	## where the ankle is (forward, up) from its flat stand on a foot pitched tp toe up about its heel (body_rig _pivot_off)
	var slz := 0.048 + fd_ank; var hlb := 0.026 + fd_heel
	return Vector2(hlb * (cos(tp) - 1.0) - slz * sin(tp), hlb * sin(tp) - slz * (1.0 - cos(tp)))
func vault_reach(k := 0.0) -> float:
	## how far ahead of its hip (m) a walking foot's ankle spot may be for a hip WALK_BOB_MAX below standing, on ground
	## that rises k m per m ahead of her (the foot ahead stands that much higher: (hh - k a)^2 + a^2 = reach^2)
	var leg_t: float = config.legTotal
	var hh: float = config.hipHeightStand - config.ankleHeight - WALK_BOB_MAX * leg_t
	var rr: float = leg_t * leg_t * VAULT_REACH * VAULT_REACH
	return (hh * k + sqrt(maxf(0.0, hh * hh * k * k - (1.0 + k * k) * (hh * hh - rr)))) / (1.0 + k * k) - heel_pivot(WALK_HEEL_STRIKE).x
var swing_clock := true       # (motion10 r2) a swing keeps the clock (walk or run) it was begun on; tests: false hands it to the other mid-flight (stress --fault clockswap)
var gait_fore := true         # (motion10 r2) a landing is laid out, and a swing timed, for the gait she will be in when it lands (rc_at); tests: false
var swing_pace := true        # (motion10 r2) a swing's phase pace is a state; tests: false steps it the tick the swing is re-timed (stress --fault pacestep)
var wade_run := true          # (motion10 r2) no run gait with the water over her knees; tests: false (stress --fault waderun)
var leg_let_go := true        # (motion10 r2 b12) over its landing the sole's plan lets go of what the leg behind it asked, and the change is carried like any change of plan; tests: false, the sole is stepped down by it in one tick (stress --fault legsnap)
var arrive := true            # (motion10 r2) until her legs carry her out of a swim her feet come with her; tests: false (stress --fault groundstep)
const ARRIVE_CARRY := 0.97
var arrive_layout_fault := false     # tests: the arriving feet laid out as a braking foot whatever her speed (stress --fault arrivelayout, J138 on B17)
var arriving := false
const PACE_COMMIT := 0.07     # s: with less than this left a swing's pace runs out as it was last set
var start_hold := true        # (motion10 r2) a landing is held back by the acceleration she will have while she stands on it; tests: false plants the lunge (stress --fault startlunge)
var brake_lead := 0.6         # (motion10 r2) share of the inverted pendulum's lead (g x / h) a landing takes for her acceleration; tests: 0 plants the old landing (stress --fault nobrake)
const BRAKE_LEAD_MAX := 0.22    # m: the most a braking foot is planted further ahead
const ACC_LEAN := 0.030         # rad per m/s^2: the trunk leans into her acceleration (back as she brakes, forward as she starts): about a third of the pendulum's angle
const ACC_LEAN_AMAX := 6.5      # m/s^2: the most her legs give (the motor's land_accel)
const ACC_LEAN_RUN := Vector2(1.5, 2.2)     # m/s: the speed she wants between which the lean into a start comes in (the run blend's own band)
var acc_lean := ACC_LEAN        # tests: the old 0.006 (stress --fault nobrake)
var key_amp := true            # (motion10 r2) the walk's arm swing and trunk turn grow with her speed; tests: false plants the stroll's at every speed (stress --fault armstroll)
const KEY_AMP_MAX := 1.9
var key_amp_s := 1.0
var run_people := true         # (motion10 r2) the run's clock from people's cadence and flight; tests: false plants the hand-set clock (stress --fault runmain)
const RUN_CADENCE_FR := 0.77    # steps per sqrt(leg / g), running (CMU runs: 0.72-0.86, mean 0.79; tests/data/gait_bands.json)
const RUN_FLIGHT_SLOW := 0.30   # share of a step with no foot on the ground, at a slow jog ...
const RUN_FLIGHT_FAST := 0.53   # ... and at a run (CMU runs at speed_fr 0.92-1.24: 0.43-0.60 of the cycle)
const RUN_FLIGHT_FR := Vector2(0.62, 0.95)     # her speed / sqrt(g leg) between which the share grows
var run_w := 0.0
var run_ref := Vector2(NAN, 0.0)
var com_drop_last := 0.0     # (motion hybrid lever 2) last tick's pelvis drop below standing (geom_drop), for rocker_pk     # the stance bounce's height and speed last tick (NAN: not on it)
var last_stepped := "R"
var step_count := 0
var support_cooldown := 0.0
var com_y := 0.0
var _jo_prev := NAN     # (reflex B94) last tick's jump offset, for the arc's own step below
var _jo_max := 0.0      # (reflex B94) the most she has been above the ground this flight
var com_vel_y := 0.0
var land_dip := 0.0     # (soft landing) how far below standing a hard landing is taken up, set as she lands
var land_acap := INF     # (soft landing) the most upward acceleration the legs give while a hard landing is taken up
var run_blend := 0.0
var pelvis_offset_spring = BM.CritSpring3D.new()
var pelvis_yaw_spring = BM.CritSpring1D.new()
var pelvis_roll_spring = BM.CritSpring1D.new()
var spine_lean_fwd_spring = BM.CritSpring1D.new()
var spine_lean_lat_spring = BM.CritSpring1D.new()
var spine_twist_spring = BM.CritSpring1D.new()
var head_yaw_spring = BM.CritSpring1D.new()
var com_shift_lat_spring = BM.CritSpring1D.new()
var arm_swing_spring_l = BM.CritSpring3D.new()
## (motion hybrid lever 3) key poses of real people. ROOT of the pelvis list half a cycle off (her swing-side hip rose:
## a hip hike; people's drops, held by the stance hip) and the chest twist a third of a cycle late and twice too big
## (tools/mocap/harmonics.py vs CMU): list, pelvis yaw and chest yaw were each a hand-tuned gain on a FOOT signal
## (stance sign x swing bell, stride_diff) that a spring then chased. They are now people's own curves over the gait
## cycle (gait_key_poses.gd, first harmonics, blended walk to run by the run blend), read at an observer phase that
## the feet's contacts keep in step (Overgrowth's way: poses keyed to the gait cycle), followed by the same springs
## with the curve's velocity fed forward so they arrive on time.
const GKP := preload("res://core/m04_body/gait_key_poses.gd")
var gait_p := 0.0         # observer phase: share of the LEFT cycle since left foot contact
var gait_T := 1.1         # s, one cycle (left contact to left contact), measured
var gait_corr_v := 0.0
var gait_ease := true     # (tests: --fault gaitsnap)
const GAIT_CORR_HL := 0.088
var gait_corr := 0.0      # phase error still to take up (spread over ~0.15 s, so the poses never jump)
var gait_clock := 0.0
var gait_last := {"L": -1.0, "R": -1.0}
var gait_w := 0.0         # how much the key poses own the pose: walking or running in step, eased
var arm_swing_spring_r = BM.CritSpring3D.new()
## (motion hybrid lever 1) ROOT of "arms nearly still and a third of a cycle late" (mocap compare, tools/mocap): the arm
## swing target follows the legs (stride_diff), but the critically damped spring (half-life 0.20 s) was asked
## to follow a ~8 rad/s gait signal as if it stood still: gain ~0.7, lag ~60 deg of the spring alone (CMU walks: in phase with the
## opposite leg, 5-10 deg first harmonic). The spring now gets the target's own velocity (feed-forward): it tracks the
## gait swing with no lag and only carries what disturbs it (landings, hits, stops). Non-Thalassa rig only (target_filter).
const ARM_FF_VMAX := 2.5     # m/s: the most the arm swing target moves (a sprint's swing is ~2 m/s); past it is a jump, not a swing
## (motion hybrid lever 2) ROOT of "short quick steps, flat pelvis, no push-off" (mocap compare): walking, a planted foot
## was a point under a flat sole. Behind her, only a crouch (geom_drop) let a straight leg reach it, and the stance ended
## as soon as the leg ran out of reach: steps 0.93 leg lengths at 2.6 steps/s (people 1.05-1.55 at ~1.8), foot pitch range
## 17 deg (people 67-97), bob a third of people's. A real foot is a rocker: the ankle can bend up only so far (about
## 10 deg past square); once the shank leans further over a planted foot, the heel comes up and the foot rolls over the
## ball, which lifts the ankle and carries it forward. The heel rises by that rule (rocker_pk), the pelvis height and the
## leg's reach follow from the rolled foot (the run already did this with its own formula; one rule now for both).
const ROCKER_DORSI := 0.17      # rad: how far the hip-to-ankle line leans over a planted foot before the heel must rise (the ankle's bend-up limit as rocker_pk sees it)
const ROCKER_MAX := 1.10        # rad: the most the foot rolls up onto the ball (people walking: ~62 deg at toe-off, CMU)
const ROCKER_BALL := Vector2(0.11, 0.052)     # m: ball ahead of / sole below the ankle (foot frame)
const ROCKER_HEEL := Vector2(0.055, 0.052)    # m: heel behind / sole below the ankle
## (Route A lever 3a) the foot this placer plans for: the stand-in's (the constants) or the MPFB mesh's (body_rig set_foot,
## under AO_GIRL_BODY=mpfb). Each is the stand-in's number plus the rig's difference (fd_*, 0 for the stand-in)
var rocker_ball := ROCKER_BALL
var rocker_heel := ROCKER_HEEL
var fd_ball := 0.0
var fd_ank := 0.0
var fd_sole := 0.0
## the footprint _sole_need lays on the ground, (along, across) from the ankle spot: heel, heel corners, the middle's
## edges, the toe corners, the toe's tip
var sole_print: Array = [Vector2(-0.035, 0.0), Vector2(-0.03, 0.03), Vector2(-0.03, -0.03), Vector2(0.07, 0.035), Vector2(0.07, -0.035), Vector2(0.15, 0.03), Vector2(0.15, -0.03), Vector2(0.203, 0.0)]
func set_foot(d_heel: float, d_toe: float, d_ball: float, d_ank: float, d_r: float, d_sole := 0.0) -> void:
	fd_ball = d_ball; fd_ank = d_ank; fd_heel = d_heel
	config.ankleHeight = 0.052 + d_ank
	fd_sole = d_sole
	rocker_ball = ROCKER_BALL + Vector2(d_ball, d_ank - d_sole)     # (it rolls over the toe joint: body_rig fd_sole)
	rocker_heel = ROCKER_HEEL + Vector2(d_heel, d_ank)
	sole_print = [Vector2(-0.035 - d_heel, 0.0), Vector2(-0.03 - d_heel, 0.03), Vector2(-0.03 - d_heel, -0.03), Vector2(0.07, 0.035 + d_r), Vector2(0.07, -0.035 - d_r),
		Vector2(0.15 + d_toe, 0.03), Vector2(0.15 + d_toe, -0.03), Vector2(0.203 + d_toe, 0.0)]
## (a thick boot) its own ends, ahead of the ankle and behind it, in place of the slim foot's (body_rig foot_fw)
var leg_half := 0.0            # m: what a leg in thick trousers and boots needs to her middle line (0: a slim leg)
func set_ends(fw: float, bk: float, half: float) -> void:
	leg_half = half
	sole_print[0].x = -bk
	sole_print[7].x = fw
var rocker_gain := 1.0         # tests: 0 plants the flat foot (stress --fault flatfoot)
var push_pk := {"L": 0.0, "R": 0.0}     # rad: the roll onto its ball a planted foot below her next one needs for its leg to hold (the rig sets it)
var rocker_level := 1.0        # level walking ground under and around her (the rig eases it in): the roll was measured
                               # on level walks; stairs, steps and kerbs keep the flat foot they were tuned with
func rocker_w() -> float:
	return rocker_gain * rocker_level
var level_in := NAN            # the ground's level as the rig reads it this tick (body_rig lvl_walk; NAN: no rig has said)
var _lvl_new := true           # she has just been put here: the level is the ground's as first read
var roll_walks := true         # tests: false, the pre-swing roll's clock runs while she stands (stress --fault standroll)
var roll_keep := true          # tests: false stops a lifting foot's roll the tick the level changes under it (stress --fault rollstop)
var level_step := true         # tests: false plants the level eased in by the clock (stress --fault lvlfade)
var _lvl_due := ""
func _level_take(walking: bool, sdt: float, fresh: bool) -> void:
	if is_nan(level_in): return
	# (grounding out of a swim, until her legs carry her (arriving), she has no gait to keep either: held at what it was
	# when she last walked, the first lift-off stepped it under feet that were coming down with her, B17/B18 at 20 Hz J138)
	if _lvl_new or (fresh and level_step):
		_lvl_new = false
		rocker_level = level_in
		for key in ["L", "R"]: feet[key].lvl = rocker_level; feet[key].lvl0 = rocker_level
	if not level_step or not walking:
		rocker_level = lerpf(rocker_level, level_in, BM.expk(8.0, sdt))
		for key in ["L", "R"]:
			feet[key].lvl = rocker_level
			if not feet[key].stepping or not level_step: feet[key].lvl0 = rocker_level
	elif _lvl_due != "":
		rocker_level = level_in
		feet[_lvl_due].lvl = rocker_level
	# ROOT (drawn frames, the odd body's B14 turning onto the 30 deg ramp, 7.83 and 7.92 s: the foot flips 33 and 43 deg in
	# one tick, its ball 108 mm): a foot keeps its own step's level while it stands (stand_w), and a step planned as a
	# level one can come down on a slope (the level was read at its lift-off, the ramp's foot a step ahead). It then
	# stood a whole stance on the ramp as a level step and rolled 52 deg onto its ball on ground already tilted 30: more
	# than the ankle draws, and the leg's solve turned the foot over for the ticks it was asked. With the one level
	# this lasted a tick (the other foot's lift-off took the ramp's level). People roll the foot they stand on by the
	# ground it stands on: a foot that lands on a steep slope stands with the level read there (never more than its
	# step's). A beach's grade is level walking (from 15 deg the odd body's B17 lost a level step on the sand, J149)
	if own_level and level_step and walking:
		for key in ["L", "R"]:
			if _lvl_up[key] and not feet[key].stepping and normal_at != null:
				var ny: float = (normal_at.call(feet[key].planted.x, feet[key].planted.z) as Vector3).y
				feet[key].lvl = minf(feet[key].lvl, maxf(level_in, smoothstep(0.90, 0.95, ny)))
	for key in ["L", "R"]: _lvl_up[key] = feet[key].stepping
	_lvl_due = ""
var _lvl_up := {"L": false, "R": false}
var own_level := true          # tests: false, a planted foot rolls by the level taken at the OTHER foot's lift-off (stress --fault lvlglobal)
func stand_w(key: String) -> float:
	## the level-walk weight the PLANTED foot `key` stands and rolls with: its own step's, taken at its own lift-off
	## ROOT (drawn frames, the measured body's B15 walking up to a 60 deg ramp, 2.83 s: the knee reverses 8 times in half
	## a second; the odd body's B37 at the foot of the stairs, 1.83 s: 7). The level is taken a step at a time, at each
	## foot's lift-off (level_step), but the planted foot read the ONE level, the last lift-off's: the tick the other
	## foot left the ground for the first step that is not a level one (a crease 1.35 m ahead), the foot she stood on,
	## landed heel first 0.03 s before as a level step, lost the roll onto its ball that step counts on: its lean's
	## roll, the pre-swing roll and, in the rig's look ahead, the reach of a rolled foot (its box 9 cm further back).
	## Her leg "ran out" 0.1 s sooner, and the swing in the air was cut 0.38 -> 0.15 s and landed short; the steps after
	## it went the same way. People finish the step they are in: the foot on the ground rolls off as it landed to
	## (stress --fault lvlglobal plants the one level)
	return rocker_gain * (feet[key].lvl if (own_level and level_step) else rocker_level)
func stand_wl(key: String) -> float:
	## the level WALK's weight (level, gait and speed) of the planted foot `key`'s own step
	return walk_k_last * feet[key].lvl if (own_level and level_step) else walk_lvl_last
func stand_lead(key: String, rise: bool) -> float:
	## how long before the other foot's contact the planted foot `key`'s roll begins, by its own step's level: the
	## other swing's eased end (pre_lead) and, with `rise`, the heel's rise in terminal stance (pre_rise)
	if not (own_level and level_step): return pre_rise if rise else pre_lead
	var w := stand_wl(key)
	return WALK_CREEP_OUT * planned_last * w + (WALK_HEEL_RISE_S * w if (rise and heel_rise) else 0.0)
func foot_w(key: String) -> float:
	## the level-walk weight foot `key` is drawn with: a planted foot's is the step's; a swinging foot left the ground
	## rolled as the step before had it, and lands as this one will (its pitch passes flat between the two)
	var f: Foot = feet[key]
	return rocker_gain * lerpf(f.lvl0, rocker_level, smoothstep(0.35, 0.55, f.t)) if f.stepping else stand_w(key)
const WALK_LAND_AHEAD := 0.37  # share of the stance's travel the foot lands ahead of the hip (CMU walks: 0.17-0.28 leg ahead at contact, 0.29-0.42 behind at toe-off, share 0.34-0.40)
const WALK_UNROLL := Vector2(0.15, 0.62)     # shares of the swing between which the rolled foot comes back to flat (CMU walks: most rolled just after toe-off, flat half a swing later)
## (lever 3) ROOT of the walk's double support a third too long and its toe-off a tenth of a cycle late (0.32-0.39 of
## the cycle against people's 0.21-0.29, toe-off at 70 % against 60 %) with the cadence, the thigh's turn, the knee's
## swing peak and the arms (keyed to people's curves) late with it: people's times below were measured between CONTACTS
## (tools/mocap gait.py: heel or toe low and slow) and applied here between the swing's own start and end. A swing is
## eased at both ends: for its first WALK_CREEP_IN and last WALK_CREEP_OUT the foot is still, or again, on the ground as
## far as that measure or an eye can tell. So each double support came out 0.08 s longer than WALK_PRESWING_S and each
## swing in the air as much shorter. The schedule is now in contact terms: a swing lasts people's time in the air plus its
## two eased ends (planned), the trailing foot starts it pre_wait after the other lands (its toes leave the ground
## WALK_PRESWING_S after the other's contact), and its roll over the ball runs on through the eased start (pre_roll_s)
const WALK_CREEP_IN := 0.11     # share of a swing its eased start spends under the contact measure's lift-off speed (0.9 leg/s; a walking swing peaks at ~6)
const WALK_CREEP_OUT := 0.07    # and its eased end under the touch-down speed (0.45 leg/s)
var pre_roll_s := 0.12         # s from the other foot's landing (its swing's end) to the trailing foot's toe-off
var pre_lead := 0.0            # s before that landing the other foot is in contact (its swing's eased end)
var pre_rise := 0.0            # s before that landing the trailing foot's roll onto its ball starts: pre_lead and, walking, WALK_HEEL_RISE_S
var heel_rise := true          # (tests: false, stress --fault latroll) the roll starts in terminal stance, not at the other foot's contact
var pre_wait := 0.12           # s from the other foot's landing to the trailing foot's swing
const WALK_PRESWING_S := 0.12   # s: people's double support while walking (CMU: 0.21-0.29 of a ~1.1 s cycle, two of them)
const WALK_HEEL_RISE_S := 0.10  # s before the other foot's contact the heel's roll starts (people: heel-off at ~40 % of a ~1.1 s cycle, the other foot's contact at 50 %)
const WALK_HEEL_STRIKE := 0.42  # rad: toe up at heel contact, level walking (CMU walks: 24-26 deg above flat)
const WALK_SWING_FR := 1.62    # walking swing time in units of sqrt(leg / g) (CMU walks, tools/mocap gait bands)
const WALK_TRIG_FAR := 3.0      # level walking: the distance rule only as a far safety
const WALK_TRIG_REACH := 1.8    # walking on: the distance rule's reach is this much longer (the leg's reach decides first)
static func rocker_pk(behind: float, hip_h: float, tilt := 0.0) -> float:
	## heel lift (rad) of a planted foot `behind` m behind the hip (along her travel) under a hip `hip_h` above the ankle:
	## the shank's lean over the foot (straight-leg estimate) past the ankle's bend-up limit
	## (lever 3) This is the one rule of the heel's rise (with preswing_roll): the foot's pitch, the pelvis drop, the
	## stance budget and the rig's look ahead all read it, and the leg solver draws the foot it gives (see body_rig, ank_dorsi)
	## (motion 10 r1, SLOPE GAIT) `tilt` (rad) is the ground's own tilt under the foot, toe up: the ankle's limit is
	## against the FOOT, and a foot on a slope has used that much of it before the shank leans at all. Going up a hill
	## the heel comes up sooner by the hill's angle (on a steep one she climbs on the balls of her feet); going down, later
	if behind <= 0.0 and tilt <= 0.0: return 0.0
	return clampf(atan2(behind, maxf(0.2, hip_h)) + tilt - ROCKER_DORSI, 0.0, ROCKER_MAX)
## the ground's tilt (rad, toe up) under a foot at (x, z) heading fyaw, as far as the foot points where she heads
## (hyaw); 0 off the rig, on a wall, or with the slope gait off. The heel's rise is ruled in her plane of travel
## (`behind`): a foot still turned away from her heading (she turned round on a ramp, B35) is on its way to a step,
## not rolling over its ball
var slope_rocker := true
func foot_tilt(x: float, z: float, fyaw: float, hyaw: float) -> float:
	if normal_at == null or not slope_rocker: return 0.0
	var n: Vector3 = normal_at.call(x, z)
	if n.y < 0.56: return 0.0
	return atan(-(n.x * -sin(fyaw) + n.z * -cos(fyaw)) / n.y) * smoothstep(0.70, 0.95, cos(BM.wrap_pi(fyaw - hyaw)))
var lean_ff := true
var air_carry := true    # (tests: false, stress --fault airstop) a swinging foot keeps its speed as she leaves the ground
const AIR_CARRY_S := 0.06    # s: over which that speed runs out (the air pose's pull comes on over the same 60 ms)
var pre_join := true     # (tests: false, stress --fault prestall) the roll's first tick carries on from the lean's last
const LEAN_FF := 4.0
var walk_k_last := 0.0       # ... and that weight but for the ground's level (a foot in the air keeps the level it left the ground with, lvl0)
var walk_lvl_last := 0.0     # level walking weight and planned swing time, last tick (for preswing_roll)
var planned_last := 0.4
func _since_weight(key: String, tau: float) -> float:
	## how long the other foot will have had the weight, tau s from now (negative: it is yet to land), by the walk's plan
	var op: Foot = feet["R" if key == "L" else "L"]
	if op.stepping: return tau - (1.0 - op.t) * op.dur
	if last_stepped != key: return op.down_t + tau
	return tau - maxf(0.0, pre_wait - feet[key].down_t) - planned_last     # (the other is yet to swing)
func preswing_roll(key: String, pk: float, tau := 0.0, plan := false) -> float:
	## the roll (rad, heel up) of the planted trailing foot `key`, tau s from now, where its lean alone gives `pk`: once
	## the other foot lands in front it rolls on over its ball to ROCKER_MAX, over the double support (people: knee 5 ->
	## 40 deg, foot rolled to ~60 deg while the other foot takes the weight). One rule for the foot's own pitch and for
	## the rig's look ahead (ttl): the stance budget counted the reach of a foot rolled by its lean only
	## (knee notch) ROOT of the trailing knee straightening to 13 deg and then folding 10 deg a tick (people: 19 deg, then
	## a steady rise from the other foot's contact): the roll's clock started at the other swing's END, and the planted
	## foot took the roll only once the other foot had stopped stepping. People's double support (WALK_PRESWING_S) is
	## between CONTACTS, and the other foot is in contact pre_lead before its swing ends (the eased end, see
	## WALK_CREEP_OUT): the roll had the 0.084 s left after that instead of the 0.12 s, and through the first 0.036 s of
	## the double support the leg stretched to hold a foot rolled by its lean only. The roll runs contact to toe-off
	## ROOT (drawn frames, B2 walking on from a stand: the first foot's roll 0 -> 37 deg in two ticks, ankle 4-5 cm a tick):
	## the roll's clock is the double support's, counted from the other foot's contact, and the planted foot takes the
	## roll only while it is the trailing one (stance: preswing_on and behind her hip). From a stand that contact was
	## seconds ago: the clock had run out, and the tick the foot came to trail her hip the whole roll was due at once
	## (it came in at the pace of her speed crossing the walk's threshold, walk_lvl 0 -> 1 in a few ticks). A roll
	## takes its time from when it begins: the other foot's contact or this foot's own start of it (pre_t), whichever
	## came last. Walking on, the two are the same moment (the foot trails before the other lands) and nothing changes
	## ROOT (drawn frames, B46 12.57 s: the trailing shin 25 mm in one tick, its knee 12 -> 17 -> 24 -> 29 deg, the foot's
	## pitch 1, 2, 6, 10 deg a tick): the roll began from rest at the other foot's contact, so all of its acceleration
	## fell in the first three ticks of the double support (~300 rad/s2) while the lean before it had been rolling the
	## foot at 1 deg a tick. People's heel leaves the ground in terminal stance, at ~40 % of the cycle, a tenth of a
	## second BEFORE the other foot's contact at 50 %, and the foot is already turning when the weight starts to move
	## over: toe-off at 60 %. The roll starts WALK_HEEL_RISE_S before that contact (pre_rise) and is one curve to toe-off
	## (3, 5, 5, 5 deg a tick; the knee 21 -> 23 -> 28 -> 30 -> 33 deg). The rig's look ahead (plan) still counts the roll
	## from the contact on, by the contact's own clock (pre_tc): it budgets the reach of the double support, and with
	## the earlier roll in it every swing came out 0.05 s longer (0.45 -> 0.50 s): the step timing is the stance budget's, not the roll's
	# (a foot that has left the ground goes on with the roll of the step it left from: with the level taken at its
	# lift-off (level_step) the roll it was in the middle of, 10 deg a tick, stopped dead that tick, B49c 3.43 s)
	var wl_k: float = walk_k_last * feet[key].lvl0 if (feet[key].stepping and level_step and roll_keep) else (walk_k_last * feet[key].lvl if (own_level and level_step and not feet[key].stepping) else walk_lvl_last)
	var keep: bool = feet[key].stepping and level_step and roll_keep
	var pl: float = feet[key].pre_lead0 if keep else stand_lead(key, true)     # (and on the clock that roll began on)
	var pr: float = feet[key].pre_roll0 if keep else pre_roll_s
	# (the look ahead counts on the roll from the other foot's contact on, by that contact's own clock: see WALK_HEEL_RISE_S)
	if plan and not keep:
		var pld := stand_lead(key, false)
		return lerpf(pk, maxf(pk, ROCKER_MAX), wl_k * smoothstep(-pld, pr, minf(_since_weight(key, tau), feet[key].pre_tc + tau - pld)))
	return lerpf(pk, maxf(pk, ROCKER_MAX), wl_k * smoothstep(-pl, pr, minf(_since_weight(key, tau), feet[key].pre_t + tau - pl)))
func preswing_on(key: String, lead := -1.0) -> bool:
	## the planted foot `key` is in its roll onto the ball by the walk's plan: the other foot is in contact in front
	## (landed last), or within `lead` of its swing's end (pre_rise: the heel's rise in terminal stance and the other
	## swing's eased end; pre_lead alone: the double support)
	var op: Foot = feet["R" if key == "L" else "L"]
	if op.stepping: return stand_wl(key) > 0.0 and (1.0 - op.t) * op.dur < (stand_lead(key, true) if lead < 0.0 else lead)
	return last_stepped != key
func planted_for(key: String) -> float:
	## s the planted foot `key` stays down by the walk's plan (INF: no plan, it stays until something asks for a step)
	if walk_lvl_last < 0.5 or feet[key].stepping or last_stepped == key: return INF
	var op: Foot = feet["R" if key == "L" else "L"]
	return INF if op.stepping else maxf(0.0, pre_wait - op.down_t)
func rocker_ankle(pk: float) -> Vector2:
	## how far the ankle moves (forward, up) when the foot rolls `pk` up about its ball
	return Vector2(rocker_ball.x * (1.0 - cos(pk)) + rocker_ball.y * sin(pk), rocker_ball.x * sin(pk) - rocker_ball.y * (1.0 - cos(pk)))
var arm_ff_gain := 1.0       # tests: 0 plants the old lag (stress --fault armlag)
var _arm_tgt_prev := [null, null]
var _arm_air_prev := false
var last_gait_mode := "idle"
var stumble_energy := 0.0
var jump := {
	"wasAirborne": false, "airTime": 0.0, "peakVelY": 2.95, "count": 0, "lastLeadSide": 1, "leadSide": -1,
	"style": "standing_spring", "landStyle": "standing_spring", "landLeadSide": -1, "landRecovery": 0.0, "landImpact": 0.0,
	"varTuck": 1.0, "varSplit": 1.0, "varArm": 1.0, "varTwist": 0.0, "varReach": 1.0, "varPhase": 0.0,
	"airBlend": 0.0, "groundFootBlend": 1.0, "elbowFlare": 0.0, "wristLagL": 0.0, "wristLagR": 0.0, "headLookDip": 0.0,
	"launchVelFwd": 0.0, "launchVelRight": 0.0, "launchRun": 0.0, "launchFall": 0.0,
}

func _init(cfg := {}) -> void:
	config.merge(cfg, true)

static func trajectory(pos: Vector2, v: Vector2, dv: Vector2, halflife := 0.14, horizons := [0.20, 0.40, 0.60]) -> Array:
	var out := []
	var y := 4.0 * BM.LN2 / maxf(1e-4, halflife)
	for t in horizons:
		var e := exp(-y * t)
		var p := Vector2.ZERO
		var vt := Vector2.ZERO
		for k in 2:
			var dv0: float = v[k] - dv[k]
			p[k] = pos[k] + dv[k] * t + (dv0 / y) * (2.0 - e * (2.0 + y * t))
			vt[k] = dv[k] + dv0 * (1.0 + y * t) * e
		out.append({"t": t, "pos": p, "vel": vt})
	return out

## (motion hybrid lever 3) a foot met the ground: left contact is phase 0, right contact phase 1/2. The cycle time is
## measured contact to contact of the same foot; the phase error is taken up over the next ~0.15 s, not at once
func _gait_contact(key: String) -> void:
	var last: float = gait_last[key]
	if last >= 0.0:
		var T := gait_clock - last
		if T > 0.35 and T < 2.5: gait_T = lerpf(gait_T, T, 0.5)
	gait_last[key] = gait_clock
	var mark := 0.0 if key == "L" else 0.5
	# (lever 3) people's curves are keyed to the contact as measured (heel low and slow); walking, that is the swing's
	# eased end before this landing, so the phase is already that far on
	mark += walk_lvl_last * WALK_CREEP_OUT * feet[key].dur / maxf(0.35, gait_T)
	gait_corr = wrapf(mark - gait_p, -0.5, 0.5)

func _gait_tick(sdt: float) -> void:
	gait_clock += sdt
	# (motion 10 r2b) ROOT of the hand's snap at a contact (B11 at 1.20 s: fingertip 23 mm in a tick, elbow and wrist
	# with it): the error was taken up by an exponential, whose fastest tick is its first (0.28 of the error at 60 Hz),
	# so every pose keyed to the phase had its speed set in one tick at each contact. It is eased in and out over the
	# same 0.15 s (critically damped; its rate carried through the next contact's new error)
	var dc := gait_corr * (1.0 - exp(-sdt / 0.05))
	if gait_ease:
		var cr := BM.Crit.step(gait_corr, gait_corr_v, 0.0, 0.0, GAIT_CORR_HL, sdt)
		dc = gait_corr - cr.x
		gait_corr_v = cr.y
	gait_corr -= dc
	gait_p = fposmod(gait_p + sdt / gait_T + dc, 1.0)

## (motion hybrid lever 3) people's key-pose curve for a channel at phase p, blended walk -> run by the run blend:
## Vector2(value, d value / d p), degrees
## (motion 10 r2) amp: the walk's swing about its mean, as a multiple of the measured walk's (see key_amp)
static func gait_key(ch: String, p: float, rb: float, amp := 1.0) -> Vector2:
	var a: Array = GKP.KEYS.walk[ch]
	var b: Array = GKP.KEYS.run[ch]
	var c: Array = []
	for i in 5: c.append(lerpf(a[i] * (amp if i > 0 else 1.0), b[i], rb))
	var w := TAU * p
	var v: float = c[0] + c[1] * cos(w) + c[2] * sin(w) + c[3] * cos(2.0 * w) + c[4] * sin(2.0 * w)
	var dv: float = TAU * (-c[1] * sin(w) + c[2] * cos(w)) + 2.0 * TAU * (-c[3] * sin(2.0 * w) + c[4] * cos(2.0 * w))
	return Vector2(v, dv)

func reset(lp: Vector3, yaw: float, vessel_id = null) -> void:
	forced = {"L": 0.0, "R": 0.0}
	var rx := cos(yaw); var rz := -sin(yaw)
	var fx := -sin(yaw); var fz := -cos(yaw)
	var hw: float = maxf(config.stanceHalfWidth, leg_half)
	var pts := {"L": Vector3(lp.x - rx * hw + fx * 0.012, lp.y, lp.z - rz * hw + fz * 0.012),
		"R": Vector3(lp.x + rx * hw - fx * 0.012, lp.y, lp.z + rz * hw - fz * 0.012)}
	for k in ["L", "R"]:
		var f: Foot = feet[k]
		f.planted = pts[k]; f.from = pts[k]; f.to = pts[k]; f.cur = pts[k]
		f.yaw = yaw; f.from_yaw = yaw; f.to_yaw = yaw
		f.stepping = false; f.t = 1.0; f.toe_pitch = 0.0; f.heel_kick = 0.0
		f.to_raw = pts[k]; f.down_t = 0.0
	com_y = 0.0; com_vel_y = 0.0; run_blend = 0.0; land_acap = INF; land_dip = 0.0
	pelvis_offset_spring.reset(); pelvis_yaw_spring.reset(); pelvis_roll_spring.reset()
	spine_lean_fwd_spring.reset(); spine_lean_lat_spring.reset(); spine_twist_spring.reset()
	head_yaw_spring.reset(yaw); com_shift_lat_spring.reset()
	arm_swing_spring_l.reset(); arm_swing_spring_r.reset()
	gait_p = 0.0; gait_corr = 0.0; gait_corr_v = 0.0; gait_w = 0.0; gait_last = {"L": -1.0, "R": -1.0}
	_arm_tgt_prev = [null, null]
	support_cooldown = 0.0; stumble_energy = 0.0
	jump.wasAirborne = false; jump.airTime = 0.0; jump.landRecovery = 0.0; jump.landImpact = 0.0
	jump.airBlend = 0.0; jump.groundFootBlend = 1.0; jump.elbowFlare = 0.0
	jump.wristLagL = 0.0; jump.wristLagR = 0.0; jump.headLookDip = 0.0
	initialized = true
	_lvl_new = true
	last_vessel_id = vessel_id

func apply_deck_impulse(ax: float, az: float, intensity := 0.4) -> void:
	stumble_energy = clampf(stumble_energy + intensity, 0.0, 1.2)
	spine_lean_lat_spring.impulse(clampf(-ax * 0.14, -1.2, 1.2))
	spine_lean_fwd_spring.impulse(clampf(-az * 0.14, -1.2, 1.2))
	com_vel_y -= 0.24 * intensity

static func _r3(x: float) -> float:
	return roundf(x * 1000.0) / 1000.0

static func _frac(v: float) -> float:
	return v - floorf(v)

## state keys (JS names): localPos (Vector3), velLocal, accelLocal, desiredVelLocal (Vector2 xz), localYaw, yawRate,
## vesselId, shipRoll, shipPitch, impactShake, isAirborne, jumpOffset, jumpVelY, jumpAnticipDip, jumpAnticip,
## isDiveJump, justLanded, landingImpact, crouchBlend, brakingImpulse, onFootstep (Callable or null), jumpRebase
## the height the sole must be at, at ankle spot p (world), for the flat footprint along the landing plane (normal n1)
## to clear the ground: heel to toe and both edges
func _sole_need(p: Vector3, fyaw: float, n1: Vector3, ref: float) -> float:
	var ff := Vector3(-sin(fyaw), 0, -cos(fyaw))
	var fr := Vector3(cos(fyaw), 0, -sin(fyaw))
	var need := -INF
	# (the sole plate's corners, heel and toe ends, and the toe's tip with the margin the rig's foothold check gives it:
	# body_rig SOLE_PTS, _foot_fits. Heel, toe and the two edges only, a foot turned across a tread edge had a corner in the riser)
	for o in sole_print:
		var q: Vector3 = p + ff * o.x + fr * o.y
		var g: float = ground_at.call(q.x, q.z, ref)
		if not is_finite(g): continue
		need = maxf(need, g + (n1.x * (q.x - p.x) + n1.z * (q.z - p.z)) / maxf(0.3, n1.y))
	return need

## what the rest of a swing's way asks of the sole: the most _sole_need over the ankle's path from where it is (and
## where it is drawn) to its landing, the landing itself excluded (that is g1)
func _swing_hull(f: Foot, at: Vector3) -> float:
	var n1: Vector3 = normal_at.call(f.to.x, f.to.z) if normal_at != null else Vector3.UP
	if n1.y < 0.56: n1 = Vector3.UP
	var a := Vector3(at.x, 0, at.z)
	var trk := Vector3(f.to.x - a.x, 0, f.to.z - a.z)
	var left := trk.length()
	var n := int(ceil(left / 0.03))
	var h := -INF
	# (and what each stretch of the way still asks once the foot is past the stretches before it: swing_ahead)
	f.hull_way.resize(n)
	f.hull_from = Vector2(a.x, a.z); f.hull_left = left
	for k in n:
		var p := a + trk * (float(k) / maxf(1.0, float(n)))
		var fy: float = BM.wrap_pi(f.yaw + BM.wrap_pi(f.to_yaw - f.yaw) * (float(k) / maxf(1.0, float(n))))
		var hk: float = _sole_need(p, fy, n1, maxf(f.g0, f.g1))
		f.hull_way[k] = hk
		h = maxf(h, hk)
	for k in range(n - 2, -1, -1): f.hull_way[k] = maxf(f.hull_way[k], f.hull_way[k + 1])
	return h     # (at its landing nothing is left of the way: what the landing asks is the landing's height, _land_height)

## the height a foot's sole stands at on landing spot (x, z), heading fyaw: the ground under the ankle, or higher where
## the footprint (laid along that ground's plane) meets ground that rises out of the plane (the foot of a ramp, a
## crease, a kerb's edge): a sole is a plate, it rests on the highest ground under it.
## ROOT (stress J75 / J76, B14 B35 walking off the foot of a 30 deg ramp, B15, B36): the landing's height was the ground
## under the ankle alone, and the same footprint, asked as "the rest of the way" (_swing_hull), had to be CLEARED by
## SWING_CLEAR: with the toe over the flat ground past the ramp's foot the plan held the sole 5.7 cm over its landing for
## as long as it was asked (0.37 s, then the wait cap put it down from there: late landing, and the other foot,
## dragged 30 cm by then, lifted with it)
func _land_height(x: float, z: float, fyaw: float, g_from: float) -> float:
	var g: float = ground_at.call(x, z, INF)
	if not is_finite(g): return NAN
	var n1: Vector3 = normal_at.call(x, z) if normal_at != null else Vector3.UP
	if n1.y < 0.56: n1 = Vector3.UP
	var sup := _sole_need(Vector3(x, 0, z), fyaw, n1, maxf(g_from, g))
	return maxf(g, sup) if is_finite(sup) else g

## what the leg asks of the sole at ankle spot p under hip `hip`: the height at which the line from ankle to hip
## clears the ground between them by LEG_CLEAR (stepping down, the ground behind the foot is the step it left)
func _leg_need(p: Vector3, hip: Vector3, ref: float) -> float:
	var d := Vector3(hip.x - p.x, 0, hip.z - p.z)
	var n := int(ceil(d.length() / 0.03))
	var need := -INF
	for k in range(1, n):
		var sh := float(k) / float(n)
		if sh > 0.85: break
		var g: float = ground_at.call(p.x + d.x * sh, p.z + d.z * sh, ref)
		if not is_finite(g): continue
		need = maxf(need, (g + LEG_CLEAR - sh * hip.y) / (1.0 - sh))
	return need - config.ankleHeight

## the foot she stands on when foot `side` lands `rem` s from now (its spot), null when the other foot is up then: in
## the air, or running (one rule for the foothold's hip check, at take-off, through the swing and at a late landing:
## the swing's own check asked `run_w > 0.5` where the placer asked `run_cyc`)
var no_stance := false
func _stance_of(side: String, rem: float):
	var o: Foot = feet["R" if side == "L" else "L"]
	if no_stance: return null
	if not o.stepping: return o.planted
	# the other foot is in the air too: she stands on it then if it lands first
	return Vector3(o.to.x, o.to.y, o.to.z) if (1.0 - o.t) * o.dur < rem else null

## where the other foot is when foot `side` lands `rem` s from now: on the ground where it stands (or just off it: a
## running stance foot leaves a flight before this one lands, and has not gone far), on its landing if it is down
## first, on its way there if not. For the room the two legs need beside each other (update, SIDE_SEP), whatever she
## stands on then (_stance_of, which is nothing while she runs or is in the air)
func _other_at(side: String, rem: float) -> Vector3:
	var o: Foot = feet["R" if side == "L" else "L"]
	if not o.stepping: return o.planted
	var left: float = (1.0 - o.t) * o.dur
	if left <= rem: return o.to
	var u := clampf(o.t + rem / maxf(o.dur, 1e-3), 0.0, 1.0)
	return o.from.lerp(o.to, u * u * u * (u * (u * 6.0 - 15.0) + 10.0))

## ONE FOOT PER TREAD (motion 10 r1, critique r0 F3: "stairs are step-together-pause"). ROOT: a landing is planned from
## her hip and her speed alone (her hip at touch-down plus a lead), and only then moved to ground a foot can stand on.
## On open ground her travel in a step puts that spot a step past the foot she stands on, so the feet alternate without
## anything saying so. On a flight the footholds are a tread apart: the spot came down on the tread nearest it, which at
## her climbing pace is the stance foot's own tread as often as not (the feet stood together, 2 cm apart, on 5 of the 8
## treads of B37, the lead foot having gone up two treads at once to get there). Walking on, a swing passes the foot
## she stands on: where its foothold is on the stance foot's tread and the flight goes on along her travel (a riser
## within a stride, up or down), the foothold is the next tread's, when the foot fits there and her hip serves it.
## And the other way: a spot two risers past the stance foot is brought back to the tread between (the step onto a
## flight at flat-ground pace went up two treads at once, which is what left the trailing foot three treads below
## its next foothold, out of a step's rise, so it could only join).
## `dir` is her travel at touch-down (unit, xz). `spot` is the foothold the rig's check gave for the planner's spot.
var stair_alt := true          # tests: false plants the old pairing (stress --fault stairpair)
const TREAD_SEEK := 0.48       # m past the planner's spot the next tread is looked for (a tread and a foot)
func _tread_pass(from: Vector3, spot: Vector3, fyaw: float, hip_td, stance, dir: Vector2) -> Vector3:
	if not stair_alt or stance == null or ground_at == null or target_filter == null or dir.length() < 0.5: return spot
	var gs: float = ground_at.call(stance.x, stance.z, INF)
	var g1: float = ground_at.call(spot.x, spot.z, INF)
	if not is_finite(gs) or not is_finite(g1): return spot
	if normal_at != null and ((normal_at.call(stance.x, stance.z) as Vector3).y < 0.995 or (normal_at.call(spot.x, spot.z) as Vector3).y < 0.995): return spot     # (a slope is no flight)
	var a_spot: float = (spot.x - stance.x) * dir.x + (spot.z - stance.z) * dir.y
	var same: bool = absf(g1 - gs) <= 0.02
	# (a foothold on the stance foot's own ground that passes it by a stride is a step along a deep tread or a landing)
	if same and a_spot > 0.20: return spot
	if not same and a_spot < 0.0: return spot     # (behind the stance foot: she is not walking on past it)
	# the risers along her travel from the stance foot on: where the first one is, and the second (the far edge of the
	# next tread), looked for to a tread and a foot past the spot
	var lat := Vector2(spot.x - stance.x - dir.x * a_spot, spot.z - stance.z - dir.y * a_spot)     # (along the swing's own line)
	var g_prev := gs
	var r1 := -1.0
	var r2 := -1.0
	var sgn := 0.0
	var n := int((maxf(a_spot, 0.0) + TREAD_SEEK) / 0.03)
	for k in range(1, n + 1):
		var a := k * 0.03
		var g: float = ground_at.call(stance.x + lat.x + dir.x * a, stance.z + lat.y + dir.y * a, INF)
		if not is_finite(g): break
		if absf(g - g_prev) > 0.03:
			if r1 < 0.0:
				if absf(g - gs) > 0.36: return spot     # (a wall or a drop, not a tread)
				r1 = a; sgn = signf(g - g_prev)
			elif signf(g - g_prev) != sgn: return spot     # (up and down again: a kerb or a block, not a flight)
			else:
				r2 = a
				break
		g_prev = g
	if r1 < 0.0: return spot     # (no flight along her way)
	if not same and (r2 < 0.0 or a_spot < r2): return spot     # (the next tread already)
	# the next tread's foothold: from its near edge on, the first spot the foot fits and her hip serves
	var g_next: float = ground_at.call(stance.x + lat.x + dir.x * (r1 + 0.015), stance.z + lat.y + dir.y * (r1 + 0.015), INF)
	var far: float = r2 if r2 > 0.0 else r1 + 0.27
	var k2 := 0
	while r1 + k2 * 0.03 < far:
		var a2 := r1 + k2 * 0.03
		k2 += 1
		var c: Vector3 = target_filter.call(from, Vector3(stance.x + lat.x + dir.x * a2, spot.y, stance.z + lat.y + dir.y * a2), fyaw, hip_td, stance)
		var gc: float = ground_at.call(c.x, c.z, INF)
		if is_finite(gc) and absf(gc - g_next) <= 0.02 and (c.x - stance.x) * dir.x + (c.z - stance.z) * dir.y > 0.05: return c
	return spot

## SWING PLAN, the part that needs this tick's hip (called by the rig for a swinging foot on the ground, once the pelvis
## is placed). `hold` (ankle: Vector3) -> Vector3 is the leg: the nearest spot to `ankle` it can hold the ankle at (at
## that height where it can, higher where the leg is too short). The swing's own path (advance: f.raw) is taken to
## where the leg can hold it, the sole's height is planned THERE (so the plan and the drawn foot are one), and the
## foot is down when it is over its landing, on it, and the leg has reached it. Returns the sole's spot (world).
func swing_solve(key: String, sdt: float, hip: Vector3, hold: Callable) -> Vector3:
	var f: Foot = feet[key]
	var ank: float = config.ankleHeight
	var u := f.t
	var at: Vector3 = hold.call(Vector3(f.raw.x, f.sole + ank, f.raw.z))
	# the sole's height: the swing's own arc from the ground it left to the ground it lands on, raised over whatever
	# the rest of its way and the leg behind it ask it to clear; a change of plan since last tick (a riser passed, a
	# new landing) moves the plan, never the foot: the difference is carried and eased out
	var g1n: float = _land_height(f.to.x, f.to.z, f.to_yaw, f.g0)
	if not is_finite(g1n): g1n = f.g1
	var hn: float = _swing_hull(f, at)
	var ln: float = _leg_need(at, hip, maxf(f.g0, f.g1))
	if leg_let_go and not is_finite(hn): ln = -INF
	var p_new: float = _sole_plan(f, g1n, hn, ln)
	var p_old: float = _sole_plan(f, f.g1, f.hull, f.legn) if (is_finite(f.hull) or leg_let_go) else _sole_plan(f, f.g1, -INF, -INF)
	if f.replan:
		# a new swing begun in the air (below): its plan starts from where the sole is
		f.replan = false
		f.y_off = f.sole - p_new
	else: f.y_off += p_old - p_new
	f.g1 = g1n; f.hull = hn; f.legn = ln
	var ry := BM.Crit.step(f.y_off, f.y_vel, 0.0, 0.0, SWING_PLAN_HL, sdt)
	f.y_off = ry.x; f.y_vel = ry.y
	f.sole = p_new + f.y_off
	# the leg holds the ankle there (the height changed what it can hold: a foot lifted behind her comes forward)
	var held: Vector3 = hold.call(Vector3(at.x, f.sole + ank, at.z))
	var gap := maxf(0.0, held.y - (f.sole + ank))
	f.cur = Vector3(held.x, held.y - ank, held.z)
	var short := Vector2(held.x - f.to.x, held.z - f.to.z).length()
	var g_land := g1n     # the ground of its landing
	if u >= 1.0 and short > LAND_XZ and target_filter != null:
		# its time is up and the leg cannot bring it to its landing (she turned, or went another way than the plan
		# foresaw): it comes down where the leg holds it, when the foot can stand there
		var cand: Vector3 = target_filter.call(f.from, Vector3(held.x, f.to.y, held.z), f.yaw, hip, _stance_of(key, 0.0))
		var off_c := Vector2(cand.x - held.x, cand.z - held.z).length()
		if off_c <= LAND_XZ:
			f.to.x = held.x; f.to.z = held.z; f.to_yaw = f.yaw
			short = 0.0
			# (its ground there is the plan's from the next solve on: where that is another ground than the landing it had,
			# the sole is not on it yet. It was called landed on the old one's height, 17 cm over the tread below the one
			# it was going to, and stood on it in one tick: knee 18 m/s, B37 at 120 Hz)
			var gh: float = _land_height(held.x, held.z, f.yaw, f.g0)
			if is_finite(gh): g_land = gh
		# ROOT (drawn nightly 2, B14 the 15 deg ramp at 120 Hz, 7.13 s: turning round on the crest the swinging foot hung
		# 2-3 cm beside its landing for 0.30 s, the foot she stood on dragged behind her, J76): a foot whose time is up
		# waits for its leg to bring it to its landing, and a new swing was begun only for a foothold NEARER than that
		# landing. Her pelvis was turning away: the leg (a swinging leg adducts 6 deg) held the ankle 17 mm beside the
		# landing, then 20, 24, 36; the landing was the first whole footprint past the ramp's crease, so where the leg
		# held it the foot could not stand, and the next foothold was 10 cm on, further than the landing. So it waited
		# for a leg that was carrying it away. People put the foot down where they can: a foot is waited for while its
		# leg brings it nearer; carried away from its landing, it goes to the nearest foothold from where it is
		elif (off_c < short - LAND_XZ or (wait_brought and is_finite(f.short) and short > f.short + 1e-4)) and Vector2(cand.x - f.from.x, cand.z - f.from.z).length() > LAND_XZ:
			# it cannot stand where it is held either (across a tread's edge): a new swing from where it is, to the
			# nearest foothold there. (the sole's height carries on from where it is: replan)
			f.from = Vector3(held.x, f.from.y, held.z)
			f.from_yaw = f.yaw; f.to_yaw = f.yaw
			f.to.x = cand.x; f.to.z = cand.z; f.to_raw = f.to
			# (it lasts what the way that is left takes at REPLAN_PACE, along and down: begun as a whole swing of
			# DUR_MIN, a foot 1 cm from its foothold and 10 cm over it took 0.18 s more to come down, the foot she stood
			# on waiting for it out of its leg's reach)
			f.t = 0.0; f.wait = 0.0
			f.pace = 0.0
			f.dur = clampf(maxf(Vector2(cand.x - held.x, cand.z - held.z).length(), f.sole - g1n) / REPLAN_PACE, REPLAN_MIN, DUR_MIN)
			f.uh_last = 0.0; f.off = Vector3.ZERO; f.off_uh = 0.0
			f.height = minf(f.height, 0.02)     # (the arc of a move of a few cm: the swing's own lift is for a stride)
			# (round 5: this whole branch, a new swing begun in the air, ran 0 times in the full suite and the phase sweep
			# at every rate: with the foothold servable by the hip it was chosen for (_stance_fold) the leg reaches it.
			# Kept for a foothold that goes from under a held foot (moving ground); a firing is visible as f.replanned)
			# ROOT (SUPPORT, B37 stepping down two treads at 20 / 30 Hz: the stance foot dragged 4-5 cm): and from the
			# height it is at. The new swing kept the ground the old one had left as its start: 10 cm over a landing
			# 34 cm below that, its plan began up there again, and the sole was eased back UP 22 cm and brought down a
			# second time while the foot she stood on waited for it
			f.g0 = f.sole
			f.h_lead = 0.0; f.h_up = 0.0
			f.toe0 = f.toe_pitch
			f.replan = true; f.replanned = true
		# (round 5: the rule that stood here, "put down on its landing when the leg is no longer bringing it nearer
		# (short >= f.short)", is gone. It called a foot landed 3-11 cm from its spot; its root was a stance foot her hip
		# turned away from, which now pivots on its ball and whose hip adducts (body_rig), so the swing arrives. It
		# fired 0 times in the full suite and the phase sweep at 20 / 30 / 60 / 120 Hz before it went)
	f.short = short
	f.held_off = Vector2(held.x - f.raw.x, held.z - f.raw.z)
	f.landed = f.sole - g_land <= LAND_TOL and gap <= 0.02 and short <= LAND_XZ
	return f.cur

## PELVIS PLAN: where a swinging foot's sole is planned THIS tick (world; called by the rig before the pelvis is placed,
## after update() has advanced the swing). The same plan swing_solve makes once the hip is known, from what does not
## need the hip: the arc, what the rest of the way asks it to clear, the change of plan still being eased out; the
## leg's own terms (what the leg behind it asks, how far the leg held it back) as they were last solve.
## ROOT (critique round 4, root 2): the pelvis is placed for the sole, and the sole is limited by the leg from the
## pelvis. The rig read the sole the plan had LAST tick: the hip came down a tick behind the sole it was limiting, the
## sole was held up by that hip in turn, and the foot came down its last centimetres at the pace of that chase
func swing_preview(key: String, sdt: float) -> Vector3:
	var f: Foot = feet[key]
	var at := Vector3(f.raw.x + f.held_off.x, 0.0, f.raw.z + f.held_off.y)
	if ground_at == null or f.replan or not is_finite(f.hull): return Vector3(at.x, f.sole, at.z)
	var g1n: float = _land_height(f.to.x, f.to.z, f.to_yaw, f.g0)
	if not is_finite(g1n): g1n = f.g1
	var hn: float = _swing_hull(f, at)
	var p_new: float = _sole_plan(f, g1n, hn, f.legn)
	var y_off: float = f.y_off + _sole_plan(f, f.g1, f.hull, f.legn) - p_new
	return Vector3(at.x, p_new + BM.Crit.step(y_off, f.y_vel, 0.0, 0.0, SWING_PLAN_HL, sdt).x, at.z)

## PELVIS PLAN, AHEAD: where the swing's plan has foot `key` tau s from now (the flat foot's ankle spot xz, its sole's
## height), as far as the plan knows today: its way along and its arc at the clock it will have then, the landing and
## the ground still to clear as they are now, a change of plan still easing out. (body_rig: a swinging leg's reach is
## foreseen, so her hips are down for it in time; see swing_fall there)
func swing_ahead(key: String, tau: float) -> Vector3:
	var f: Foot = feet[key]
	if ground_at == null or f.replan or not f.stepping: return Vector3(f.raw.x, f.sole, f.raw.z)
	var rem: float = maxf(0.0, (1.0 - f.t) * f.dur)
	var u: float = 1.0 if rem <= 1e-4 else minf(1.0, f.t + (1.0 - f.t) * tau / rem)
	var u_way := clampf((u - f.h_up) / maxf(0.05, 1.0 - f.h_lead - f.h_up), 0.0, 1.0)
	var uh := u_way * u_way * u_way * (u_way * (u_way * 6.0 - 15.0) + 10.0)
	var co: Vector3 = f.off * ((1.0 - uh) / maxf(1e-3, 1.0 - f.off_uh))
	var sl := sin(PI * pow(u, lerpf(0.86, 0.74, rb_last)))
	var t_now := f.t; var lift_now := f.lift
	f.t = u; f.lift = sl * sl * f.height
	var x: float = lerpf(f.from.x, f.to.x, uh) + co.x
	var z: float = lerpf(f.from.z, f.to.z, uh) + co.z
	# (what the rest of its way asks it to clear from THERE: the ground it has passed by then asks nothing more. Read as
	# it is asked now, down a slope the sole was foreseen held over the ground under the foot today)
	var hv := -INF
	if not f.hull_way.is_empty() and f.hull_left > 1e-4:
		var k_h := int(floor(Vector2(x - f.hull_from.x, z - f.hull_from.y).length() / f.hull_left * float(f.hull_way.size())))
		if k_h < f.hull_way.size(): hv = f.hull_way[maxi(0, k_h)]
	var y: float = _sole_plan(f, f.g1, hv, -INF)
	f.t = t_now; f.lift = lift_now
	return Vector3(x, y + f.y_off * pow(0.5, tau / SWING_PLAN_HL), z)
var rb_last := 0.0     # the run blend, last update

## the sole's planned height at the swing's clock, for landing height g1v, with hv to clear on the rest of its way and
## lv asked by the leg behind it
func _sole_plan(f: Foot, g1v: float, hv: float, lv: float) -> float:
	var rise := smoothstep(0.05, 0.45, f.t) if g1v > f.g0 else smoothstep(0.30, 0.90, f.t)
	var b := lerpf(f.g0, g1v, rise) + f.lift
	var ob := hv - g1v
	if ob > 0.0: b = maxf(b, hv + SWING_CLEAR * clampf(ob / 0.02, 0.0, 1.0))
	return maxf(b, lv)

func update(dt: float, s: Dictionary) -> Dictionary:
	var sdt := clampf(dt, 0.0001, 0.05)
	var lp: Vector3 = s.localPos
	var yaw: float = s.get("localYaw", 0.0)
	var vl: Vector2 = s.get("velLocal", Vector2.ZERO)
	var al: Vector2 = s.get("accelLocal", Vector2.ZERO)
	var dvl: Vector2 = s.get("desiredVelLocal", vl)
	var vx := vl.x; var vz := vl.y
	var ax := al.x; var az := al.y
	var dvx := dvl.x; var dvz := dvl.y
	var speed := Vector2(vx, vz).length()
	var des_speed := Vector2(dvx, dvz).length()
	var speed_norm := clampf(speed / 2.35, 0.0, 1.0)
	var is_air: bool = s.get("isAirborne", false)
	var jump_offset: float = s.get("jumpOffset", 0.0)
	var jump_vel_y: float = s.get("jumpVelY", 0.0)
	var anticip_dip: float = s.get("jumpAnticipDip", 0.0)
	var jump_anticip := clampf(s.get("jumpAnticip", anticip_dip / 0.055), 0.0, 1.0)
	var is_dive: bool = s.get("isDiveJump", false)
	var just_landed: bool = s.get("justLanded", false)
	var landing_impact: float = s.get("landingImpact", 0.0)
	var crouch := clampf(s.get("crouchBlend", 0.0), 0.0, 1.0)
	var braking := clampf(s.get("brakingImpulse", 0.0), 0.0, 1.0)
	var on_footstep = s.get("onFootstep", null)
	var yaw_rate: float = s.get("yawRate", 0.0)

	var target_run := smoothstep(1.52, 2.15, speed) * (1.0 - crouch)
	# NO RUN IN THE WATER (motion 10 r2). A run is a stance and a flight: with water over her knees there is no flight to
	# be had, and no leg swings through it at a run's pace. Grounding out of a swim with her speed (adapters/godot
	# player_body: she keeps it now) she was at 3 m/s in a metre of water, and the gait answered with a run's step: the
	# foot 6-9 m/s against her pelvis. In the water she wades at whatever speed she has, shedding it on braking plants
	var wade_d: float = s.get("waterDepth", 0.0)
	var leg_w: float = config.hipHeightStand - config.ankleHeight
	if wade_run: target_run *= 1.0 - smoothstep(0.45 * leg_w, 0.80 * leg_w, wade_d)
	run_blend = lerpf(run_blend, target_run, BM.expk(6.5, sdt))
	var rb := run_blend
	rb_last = rb
	# the run gait (see RUN_CONTACT): its weight, stance time and flight time at this speed
	var rc := 0.0
	var st_run := 0.0
	var fl_run := 0.0
	if target_filter != null:
		rc = smoothstep(0.30, 0.70, rb)
		st_run = clampf(RUN_CONTACT / maxf(speed, 0.5), RUN_ST_MIN, RUN_ST_MAX)
		fl_run = st_run * RUN_FLIGHT / (1.0 - RUN_FLIGHT)
		if run_people:
			# A RUN WITH FLIGHT (motion 10 r2, critique F6: "a fast jog-walk", both feet at the ground every step). ROOT:
			# the run's clock was hand-set (stance = 0.47 m of travel, flight 40 % of the step) and, measured the way
			# people's runs are (tools/mocap gait.py on B81), came out with too many, too short, too flat steps: cadence
			# 0.87 (people 0.72-0.86), stride 2.14 leg (2.36-3.04), no foot down for 0.34 of the cycle (0.43-0.60), bob
			# 0.081 leg (0.097-0.156). The clock is people's now, in her own units: a step lasts sqrt(leg / g) /
			# RUN_CADENCE_FR whatever her speed (runners lengthen the stride, not the beat), and the share of it in the
			# air grows with her speed (a slow jog barely leaves the ground; at a run half the step is flight). The
			# bounce (stance spring, take-off speed) follows from those two times, as before
			var leg_r: float = config.hipHeightStand - config.ankleHeight
			var step_t: float = sqrt(leg_r / config.gravity) / RUN_CADENCE_FR
			var fshare: float = lerpf(RUN_FLIGHT_SLOW, RUN_FLIGHT_FAST, smoothstep(RUN_FLIGHT_FR.x, RUN_FLIGHT_FR.y, speed / sqrt(config.gravity * leg_r)))
			st_run = step_t * (1.0 - fshare)
			fl_run = step_t * fshare
	run_w = rc
	# THE GAIT CHANGES AT A FOOTFALL (motion 10 r2). Which clock runs, the walk's (a foot lifts when the other is down) or
	# the run's (a stance, then a flight), was a threshold on a blend, crossed on whatever tick her speed crossed it:
	# the swing in flight that tick was handed to the other clock. Slowing out of a run, a swing with a tenth of a
	# second of its flight left and the foot behind her at the end of its stance (as a run's is) came under the walk's
	# rules: land a double support before the stance leg runs out (no time at all: cut from 0.50 s to DUR_MIN, the
	# foot thrown 9 cm forward in a tick and the pelvis 4 cm down with it, B81 18.25 s), or the foot behind held on
	# the ground past its leg's reach until the other was down. The run's clock runs on through every swing begun on
	# it (run_clock, set at lift-off): the foot behind her leaves the ground as a run's does, the swing lands as it
	# was thrown, and the next swing, begun under a half, is the walk's
	var run_now := rc > 0.5 and not is_air
	var run_cyc: bool = run_now or (swing_clock and not is_air and ((feet.L.stepping and feet.L.run_clock) or (feet.R.stepping and feet.R.run_clock)))
	no_stance = is_air or run_cyc
	# (and not while a landing is being taken up: coming down from a jump at speed is not yet a walk. Both feet land
	# at the end of their reach and she travels on, so the first steps out are a hop-out, as a run's are. Held to the
	# walking rule there, the second foot stood through the first one's whole swing and was dragged 6 cm, monkey seed
	# 2000. Walking is judged from the same point, J74: landRecovery <= 0.3)
	walk_sup = target_filter != null and not run_cyc and not is_air and float(jump.landRecovery) <= 0.3

	var mfx: float = (feet.L.cur.x + feet.R.cur.x) * 0.5
	var mfz: float = (feet.L.cur.z + feet.R.cur.z) * 0.5
	if not initialized or last_vessel_id != s.get("vesselId") or Vector2(lp.x - mfx, lp.z - mfz).length() > 0.72:
		reset(lp, yaw, s.get("vesselId"))

	if support_cooldown > 0.0: support_cooldown = maxf(0.0, support_cooldown - sdt)
	stumble_energy *= exp(-3.0 * sdt)
	var shake: float = s.get("impactShake", 0.0)
	if shake > 0.22:
		apply_deck_impulse(0.0, -1.2 * shake, shake * 0.28)

	var fwd_x := -sin(yaw); var fwd_z := -cos(yaw)
	var rgt_x := cos(yaw); var rgt_z := -sin(yaw)
	var v_fwd := vx * fwd_x + vz * fwd_z
	var v_right := vx * rgt_x + vz * rgt_z
	var a_fwd := ax * fwd_x + az * fwd_z
	var a_right := ax * rgt_x + az * rgt_z

	var gait := ""
	if is_air: gait = "jump"
	elif crouch > 0.45: gait = "crouch_walk" if speed > 0.12 else "crouch_idle"
	elif rb > 0.45: gait = "sprint"
	elif speed > 0.12: gait = "backpedal" if v_fwd < -0.18 else ("strafe" if absf(v_right) > absf(v_fwd) * 1.15 else "walk")
	else: gait = "turn_in_place" if absf(yaw_rate) > 0.30 else "idle"
	last_gait_mode = gait

	_level_take(not is_air and speed >= 0.30, sdt, arrive and target_filter != null and float(s.get("legsCarry", 1.0)) < ARRIVE_CARRY and float(s.get("waterDepth", 0.0)) > 0.0)
	var walk_dur := lerpf(config.walkStepDur + 0.04, config.walkStepDur - 0.015, clampf(speed / 1.35, 0.0, 1.0))
	if target_filter != null:
		# (motion hybrid lever 2) on level walking ground a swing lasts what people's does: WALK_SWING_FR leg-pendulum
		# units (CMU walks: swing share 0.39 of a 4.1-unit cycle), 0.43 s for her leg
		var leg_l: float = config.hipHeightStand - config.ankleHeight
		walk_dur = lerpf(walk_dur, WALK_SWING_FR * sqrt(leg_l / config.gravity), rocker_level)
	var planned := lerpf(walk_dur, config.runStepDur, rb)
	# level walking on (the people-measured walk: heel roll, double support, swing time): 0 on stairs, running, standing
	var walk_lvl: float = (rocker_w() * (1.0 - clampf(rb * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.60, speed)) if target_filter != null else 0.0
	if rc > 0.0:
		# a running swing lasts the other foot's stance and the flight on either side of it
		planned = lerpf(planned, st_run + 2.0 * fl_run, rc)
	var air := planned     # people's swing: toes off the ground to heel on it
	planned = lerpf(planned, planned / (1.0 - WALK_CREEP_IN - WALK_CREEP_OUT), walk_lvl)
	pre_roll_s = maxf(0.02, WALK_PRESWING_S - WALK_CREEP_OUT * planned)
	pre_wait = maxf(0.0, pre_roll_s - WALK_CREEP_IN * planned)
	pre_lead = WALK_CREEP_OUT * planned * walk_lvl
	pre_rise = pre_lead + (WALK_HEEL_RISE_S * walk_lvl if heel_rise else 0.0)
	walk_lvl_last = walk_lvl; planned_last = planned
	walk_k_last = (rocker_gain * (1.0 - clampf(rb * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.60, speed)) if target_filter != null else 0.0
	var traj := trajectory(Vector2(lp.x, lp.z), Vector2(vx, vz), Vector2(dvx, dvz), 0.14, [planned * 0.50, planned, planned * 1.5])

	var ship_roll: float = s.get("shipRoll", 0.0)
	var ship_pitch: float = s.get("shipPitch", 0.0)
	var max_reach := lerpf(config.maxReachWalk, config.maxReachRun, rb)
	var base_hw := lerpf(config.stanceHalfWidth, 0.064, clampf(absf(v_fwd) / 1.35, 0.0, 1.0)) + crouch * 0.032
	base_hw = maxf(base_hw, leg_half)
	var hw := base_hw + clampf(absf(v_right) * 0.022 + absf(ship_roll) * 0.035, 0.0, 0.034)

	# ROOT (stress B37, turning round at the top of the stairs; the yaw rate is a real one since swimmer_locomotion
	# prev_yaw_step): a landing is planned in the frame she has at touch-down. It was planned in this tick's frame: her
	# travel carried straight on along this tick's velocity and the stride and the foot's side laid out along this
	# tick's heading. Turning 3.5 rad/s she turns 1.4 rad in a swing, so the spot swept round her at 1.7 m/s all swing
	# long (followed 3 cm a tick at 120 Hz, dropped as a new foothold at 20 Hz), the foot's heading trailed hers, and
	# the foot on the inside of the turn came down toed in at the hip's limit and 9-17 cm across her midline: out of
	# the leg's reach the tick it landed (forced 0.10-0.24 m), so it lifted again at once with the other foot still
	# in the air (18 such landings in the 32 runs of the B37 phase sweep, none after).
	# arc_at: [the turn she makes in `rem` s, her travel in it (x, z), her velocity then (x, z)], turning at this rate
	var arc_at := func(rem: float) -> Array:
		var evx0 := lerpf(vx, dvx, 0.35)
		var evz0 := lerpf(vz, dvz, 0.35)
		if target_filter == null: return [0.0, evx0 * rem, evz0 * rem, evx0, evz0]
		var a := yaw_rate * rem
		var sn := rem if absf(a) < 1e-3 else sin(a) / yaw_rate
		var cs := 0.5 * a * rem if absf(a) < 1e-3 else (1.0 - cos(a)) / yaw_rate
		return [a, evx0 * sn + evz0 * cs, -evx0 * cs + evz0 * sn, evx0 * cos(a) + evz0 * sin(a), -evx0 * sin(a) + evz0 * cos(a)]
	# and the leg hangs from the pelvis, which turns with her only as far as the foot she stands on lets its hip rotate
	# (body_rig pelv_yaw_off; yaw_reach is that range): the pelvis' heading at touch-down, for her heading `byaw` then
	# (and it is as far behind her heading as the rig still has it then: the hold it carries now, taken up at the
	# rig's own rate, PELV_CATCH. Counted as caught up the moment the stance foot allows, a landing planned just after a
	# turn lay where the leg, hanging from a pelvis still turned 0.3-0.5 rad, could not be brought to it: 7 cm short
	# sideways at the swing's end, stepping down the stairs after turning round at the top, B37 at 20 Hz)
	var pelvis_at := func(side: String, rem: float, byaw: float) -> float:
		if yaw_reach == null: return byaw
		byaw += pelvis_lag * exp(-PELV_CATCH * maxf(rem, 0.0))
		if rem <= 0.0: return byaw
		var st = _stance_of(side, rem)
		if st == null: return byaw     # (no foot on the ground then: the pelvis is free)
		var o: Foot = feet["R" if side == "L" else "L"]
		var syaw: float = o.to_yaw if o.stepping else o.yaw
		var yr: Vector2 = yaw_reach
		var d := BM.wrap_pi(byaw - syaw)
		return syaw + (clampf(d, -yr.x, yr.y) if side == "L" else clampf(d, -yr.y, yr.x))
	# the foot's heading at touch-down: hers, as far as its own hip turns it from that pelvis
	var foot_yaw_at := func(side: String, rem: float) -> float:
		var byaw: float = yaw + float(arc_at.call(rem)[0])
		if yaw_reach == null: return BM.wrap_pi(byaw)
		var pyw: float = pelvis_at.call(side, rem, byaw)
		var yr: Vector2 = yaw_reach
		var d := BM.wrap_pi(byaw - pyw)
		return BM.wrap_pi(pyw + (clampf(d, -yr.x, yr.y) if side == "L" else clampf(d, -yr.y, yr.x)))
	# HER MOTION AT A LANDING (motion 10 r2). Her velocity changes as the motor changes it (m02 _update_shore): it closes
	# on the one asked for along a lag (legK), no faster than her legs give (legCap, land_accel / land_brake). Over a
	# swing she is on her way from the speed she has to the one asked for by that law. gain_at: the speed she gains
	# between two times from now (m/s, along dq_dir)
	var dq := Vector2(dvx - vx, dvz - vz)
	var dql := dq.length()
	var dq_dir := dq / dql if dql > 0.05 else Vector2.ZERO
	var lag_k: float = s.get("legK", 0.0) if start_hold else 0.0
	var leg_cap: float = s.get("legCap", 0.0)
	var acc_q: float = lag_k * dql if dql > 0.05 else 0.0     # (her acceleration now; the name the tests' switch reads)
	if leg_cap > 0.0: acc_q = minf(acc_q, leg_cap)
	var gained := func(tau: float) -> float:
		if acc_q <= 0.0 or tau <= 0.0: return 0.0
		var lag_d: float = leg_cap / lag_k if leg_cap > 0.0 else INF     # (the difference under which the lag is the slower)
		if dql <= lag_d: return dql * (1.0 - exp(-lag_k * tau))
		var t_lin: float = (dql - lag_d) / leg_cap
		return leg_cap * tau if tau <= t_lin else (dql - lag_d) + lag_d * (1.0 - exp(-lag_k * (tau - t_lin)))
	var gain_at := func(t0: float, t1: float) -> float:
		return float(gained.call(t1)) - float(gained.call(t0))
	# and the gait she lands in: the run's weight (rc) as it will be then, from the speed she will have (the run blend's
	# own lag from here). A swing begun at a walk as she speeds up into a run lands in the run, a tenth of a second and
	# half the blend later: laid out by the weight of the tick it was committed on, it came down a walk's reach ahead of
	# her (0.32 m) at a run's speed, the same lunge one step on (B81 at 20 Hz, 12.45 s: pelvis 6 cm down in the tick)
	var rc_at := func(rem: float, slowing := false) -> float:
		# (the landing's layout asks only while she speeds up. Slowing out of a run the foot in the air lands as it was
		# thrown: the braking plant is the run's landing moved ahead by the braking lead below. Laid out as the walk's it
		# will be by then as well, it came down 0.44 m ahead of her hip and the pelvis 10 cm down to it in four ticks)
		if not gait_fore or rem <= 0.0 or (not slowing and (acc_q <= 0.0 or dq_dir.x * vx + dq_dir.y * vz <= 0.0)): return rc
		var v_q := Vector2(vx, vz) + dq_dir * float(gain_at.call(0.0, rem))
		return smoothstep(0.30, 0.70, lerpf(rb, smoothstep(1.52, 2.15, v_q.length()) * (1.0 - crouch), 1.0 - exp(-6.5 * rem)))
	var target_at := func(side: String, rem := 0.0) -> Vector3:
		var sg := -1.0 if side == "L" else 1.0
		var idle_stag := (1.0 - clampf(speed / 0.30, 0.0, 1.0)) * (-sg * 0.010)
		var arc: Array = arc_at.call(rem)
		var evx: float = arc[3]
		var evz: float = arc[4]
		var ppx: float = lp.x + arc[1]
		var ppz: float = lp.z + arc[2]
		var tfx := -sin(yaw + arc[0]); var tfz := -cos(yaw + arc[0])
		var trx := cos(yaw + arc[0]); var trz := -sin(yaw + arc[0])
		# (motion hybrid lever 2) level walking: the foot lands a share WALK_LAND_AHEAD of a stance's travel ahead, the
		# stance being the swing plus two double supports. (lever 3) ROOT of her thigh never passing behind vertical (min
		# 0 deg, people -12) and the knee and heel rising a fifth of a cycle early: the foot landed at the neutral point
		# (half ahead, 0.38 leg), and people land closer and leave it farther behind
		var ahead_t: float = lerpf(planned * 0.51, (air + 2.0 * WALK_PRESWING_S) * WALK_LAND_AHEAD, walk_lvl)
		# SUPPORT (walking has no flight: the foot that lands is the one she stands on for the whole of the other's
		# swing; it stood in as the `hard` gate, which lifted it again at once). The lead is her travel over that time
		# ALONG HER TURN, and the foot's side of her is laid out for the heading she has at the end of it. It was her
		# velocity at touch-down carried straight on, and her side as she is at touch-down: turning round at 3.5 rad/s
		# (0.7 rad in the other's swing) a foot that landed 35 cm ahead of her was 10-17 cm across the midline of the
		# pelvis by the time the other was down, and the leg dragged it 3-5 cm along the ground (B12, B37 turning round)
		var arc2: Array = arc_at.call(rem + ahead_t)
		if walk_sup:
			trx = cos(yaw + arc2[0]); trz = -sin(yaw + arc2[0])
		var lx: float = (arc2[1] - arc[1]) + trx * (-ship_roll * 0.06) + tfx * (ship_pitch * 0.04)
		var lz: float = (arc2[2] - arc[2]) + trz * (-ship_roll * 0.06) + tfz * (ship_pitch * 0.04)
		var ll := Vector2(lx, lz).length()
		var reach_l := max_reach
		var rc_l: float = rc_at.call(rem, brake_walk)
		if vault_on and walk_lvl > 0.0:
			# (THE WALK'S VAULT, below: no further ahead than the leg reaches under a hip that dips no more than people's)
			var sw_t: float = minf(planned, feet[side].dur) if feet[side].stepping else planned
			var k_g := 0.0     # (m the ground rises per m along her travel)
			if normal_at != null and speed > 0.2:
				var n_g: Vector3 = normal_at.call(lp.x, lp.z)
				if n_g.y >= 0.56: k_g = -(n_g.x * vx + n_g.z * vz) / (n_g.y * speed)
			reach_l = lerpf(max_reach, minf(max_reach, vault_reach(k_g) - VAULT_LATE * speed * sw_t), walk_lvl * (1.0 - maxf(rc_l, smoothstep(1.52, 2.15, des_speed) * (1.0 - crouch) * (1.0 if speed < des_speed else 0.0))))     # (a walk's: see the vault)
		if ll > reach_l and ll > 1e-4:
			lx = lx / ll * reach_l; lz = lz / ll * reach_l
		if rc_l > 0.0 and ll > 1e-4:
			# running, the foot comes down just ahead of the hip (it was half a swing of travel ahead: 36 cm, a braking reach)
			var l0 := minf(ll, reach_l)
			var l1 := lerpf(l0, minf(l0, RUN_LAND_AHEAD), rc_l)
			lx *= l1 / l0; lz *= l1 / l0
		if target_filter != null and brake_lead > 0.0:
			# BRAKING STEPS (motion 10 r2, critique F5: "no braking plant", feet together 4 frames after a sprint). ROOT:
			# the landing was laid out from her travel alone, so as she slowed (the travel foreseen shrinking) each foot
			# came down CLOSER under her, the opposite of what stops a body. A body over a foot is an inverted
			# pendulum: it is slowed by a foot ahead of it and sped up by one behind (a = g x / h). The landing is
			# moved against her acceleration by the share of that the leg takes (the trunk's lean takes the rest):
			# stopping from a run the foot is planted well ahead of the hips
			var hip_hh: float = config.hipHeightStand
			# (only the braking side, along her travel: speeding up and cutting sideways the stick already leads the
			# landing through the travel it foresees (desiredVel), and holding the foot back as well made the first steps
			# of a start and every cut of a zigzag land short and be taken again: knee pops of 25-65 mm a tick, B11 / B6 /
			# B48, tests/check_drawn.py D1)
			var vn := Vector2(evx, evz)
			var vl2 := vn.length()
			if vl2 > 0.25:
				vn /= vl2
				var bx: float = clampf(-(ax * vn.x + az * vn.y) * hip_hh / config.gravity * brake_lead, 0.0, BRAKE_LEAD_MAX) * smoothstep(0.25, 0.60, vl2)
				lx += vn.x * bx; lz += vn.y * bx
				# THE FIRST STEP OF A RUN (motion 10 r2: setting off at a run from a stand the pelvis sank 7-8 cm in three
				# ticks, B81 12.2 s). ROOT: the other half of the same law. Speeding up, the landing was laid out for
				# her travel alone, as if she would cross it at a steady pace: 0.33-0.38 m ahead of the hip, the reach of a
				# full walk at speed, with the foot she set off from already 0.30 m behind her (it stood under her and she
				# has been driven on from it). A straight leg does not span that: the pelvis came down to it as the
				# swinging foot arrived. A body that is being sped up has its foot under or behind it (a = g x / h again):
				# the landing is held back by the acceleration she will STILL have while she stands on it (the speed
				# she gains over that stance, as she is gaining it now and until she has the speed asked for). A walk
				# is at its pace before its first foot is down (nothing held back: the walk's first step is as it was);
				# a run from a stand comes down on a foot under her hip, driving
				# (into a run, as the trunk's lean into a start is, ACC_LEAN_RUN: a walk's change of pace is over within
				# its first step, and what is left of it over a stance is a centimetre of this)
				var gain_q: float = float(gain_at.call(rem, rem + ahead_t)) * maxf(0.0, dq_dir.x * vn.x + dq_dir.y * vn.y) * smoothstep(ACC_LEAN_RUN.x, ACC_LEAN_RUN.y, des_speed)
				if gain_q > 0.0:
					var hold_q: float = minf(gain_q / maxf(ahead_t, 0.05) * hip_hh / config.gravity * brake_lead, maxf(0.0, lx * vn.x + lz * vn.y))
					lx -= vn.x * hold_q; lz -= vn.y * hold_q
		var ox := lx + trx * (sg * hw) + tfx * idle_stag
		var oz := lz + trz * (sg * hw) + tfz * idle_stag
		if lat_reach != null:
			# FIX (stress J7, strafe skate): the lateral offset from her own hip, outward positive, is kept in the reach band
			# (in the pelvis' frame at touch-down: held back by the foot she stands on, a spot ahead along her heading is
			# out to the side of the hip it hangs from)
			var lr: Vector3 = lat_reach
			var pyw: float = pelvis_at.call(side, rem, yaw + arc[0])
			var prx := cos(pyw); var prz := -sin(pyw)
			var lat := (ox * prx + oz * prz) * sg - lr.x
			var cl := clampf(lat, -lr.y, lr.z)
			ox += prx * sg * (cl - lat); oz += prz * sg * (cl - lat)
			# and on its own side of the foot she stands on (walking): a side step closes the trailing foot up to the
			# leading one, it does not land on it. Strafing at 1.8 m/s the lead carried the trailing foot onto the planted
			# one's spot (1 cm apart, legs through each other, J8, monkey seed 2001). Two feet's half widths apart,
			# SIDE_SEP, in the pelvis' frame at touch-down; a spot ahead of or behind the stance foot is free
			# ROOT (J8, monkey seed 2001 again, shins 22-23 mm into each other): the room is for the other LEG, wherever it
			# is as this foot lands, and was kept from the foot she stands on then, by the walk's support state: nothing
			# once she ran or was taking up a landing. Strafing up to a run (1.9 m/s, the run's cycle begun in the
			# trailing foot's swing) the rule let go mid-swing and the landing slid 9 cm on, onto the leading foot, which
			# was only just leaving the ground; landing from a jump in a turn, both feet stepping out, one came down in
			# the other's way
			var stn: Vector3 = _other_at(side, rem)
			var hx := -sin(pyw); var hz := -cos(pyw)     # her heading then
			var dx: float = ppx + ox - stn.x; var dz: float = ppz + oz - stn.z
			var along: float = dx * hx + dz * hz
			var side_d: float = (dx * prx + dz * prz) * sg
			var want: float = SIDE_SEP * (1.0 - smoothstep(0.10, 0.22, absf(along))) if leg_half == 0.0 else 2.0 * leg_half * (1.0 - smoothstep(0.24, 0.34, absf(along)))
			if side_d < want:
				ox += prx * sg * (want - side_d); oz += prz * sg * (want - side_d)
		return Vector3(ppx + ox, lp.y, ppz + oz)

	# (for the foothold check: where this leg's hip is when its foot lands `rem` s from now, and the foot she stands on)
	var hip_at := func(side: String, rem: float) -> Vector3:
		var sg := -1.0 if side == "L" else 1.0
		var arc: Array = arc_at.call(rem)
		var pyw: float = pelvis_at.call(side, rem, yaw + arc[0])
		return Vector3(lp.x + arc[1] + cos(pyw) * sg * config.stanceHalfWidth, lp.y, lp.z + arc[2] - sin(pyw) * sg * config.stanceHalfWidth)
	# her travel's direction (unit, xz) `rem` s from now, null vector when she is not walking on (_tread_pass)
	var travel_at := func(rem: float) -> Vector2:
		var arc: Array = arc_at.call(rem)
		var v := Vector2(arc[3], arc[4])
		return v.normalized() if (v.length() > 0.30 and des_speed > 0.30) else Vector2.ZERO
	var ideal_l: Vector3 = target_at.call("L", 0.0)
	var ideal_r: Vector3 = target_at.call("R", 0.0)

	var advance := func(key: String) -> void:
		var f: Foot = feet[key]
		if not f.stepping:
			f.planted.y = lp.y
			f.cur = f.planted
			f.heel_kick = lerpf(f.heel_kick, 0.0, BM.expk(14.0, sdt))
			f.down_t += sdt
			var trail_fwd := (f.planted.x - lp.x) * fwd_x + (f.planted.z - lp.z) * fwd_z
			var late_peel := clampf((trail_fwd + 0.09) * 0.90, -0.26, 0.0) if (speed > 0.18 and trail_fwd < -0.09) else 0.0
			var peel_k := 11.0
			var pre_tgt := NAN
			if target_filter != null:     # (motion hybrid lever 2) the heel rises by the ankle's limit (rocker_pk)
				var hip_h: float = config.hipHeightStand - config.ankleHeight - com_drop_last
				late_peel = -rocker_pk(-trail_fwd, hip_h, foot_tilt(f.planted.x, f.planted.z, f.yaw, yaw)) * stand_w(key) * smoothstep(0.05, 0.25, speed)
				# pre-swing (people: knee 5 -> 40 deg, foot rolled to ~60 deg while the other foot takes the weight): once
				# the other foot is down in front, the trailing foot rolls on over its ball (the ball stays put, the knee
				# bends) over people's double-support time, and leaves the ground at its most rolled
				# ROOT (drawn frames, the odd body's B81 setting off at a run from a stand, 12.07 s: the first foot's roll
				# 0 -> 26 -> 57 deg in two ticks, its ankle 51 and 63 mm, the knee 96): a roll takes its time from when it
				# begins (preswing_roll), and its clock ran while she STOOD. Standing, her feet are staggered (2.5 cm): the
				# rear one trails her hip, the other landed last, so by the walk's plan it was "in its roll" for the whole
				# stand, the clock long run out, and the roll came whole at the pace of her speed crossing the walk's
				# threshold (walk_lvl 0 -> 0.4 -> 0.9, three ticks into a run). A foot is in the walk's roll while she
				# walks: the clock starts with the walk
				f.pre_t = f.pre_t + sdt if (preswing_on(key) and trail_fwd < 0.0 and ((walk_k_last * f.lvl if (own_level and level_step) else walk_lvl) > 0.0 or not roll_walks)) else 0.0
				f.pre_tc = f.pre_tc + sdt if (preswing_on(key, stand_lead(key, false)) and trail_fwd < 0.0) else 0.0
				if f.pre_t > 0.0:
					f.lean_pk = -late_peel
					late_peel = minf(late_peel, -preswing_roll(key, -late_peel) * rocker_gain)
					pre_tgt = late_peel
				peel_k = 16.0
			# PUSH OFF UP A STEP (motion 10 r1): the foot she leaves on the lower tread comes up on its ball by what its
			# leg lacks to her hip (the rig's measure, push_pk: body_rig PELVIS PLAN). It stayed flat (the heel's rise was
			# level walking's alone), so each step up the pelvis came to the top of that leg's arc and sank along it
			# through the double support
			var ppk: float = float(push_pk[key]) * (1.0 - rc)
			if ppk > -late_peel:
				late_peel = -ppk
				pre_tgt = late_peel
				peel_k = 16.0
			if rc > 0.0 and speed > 0.18 and trail_fwd < -0.03:
				# running, she pushes off the ball of the foot: the heel comes right up behind her (that is what lets a
				# straight leg reach a foot 35 cm back without the pelvis sinking to it)
				late_peel = lerpf(late_peel, clampf((trail_fwd + 0.03) * 2.2, -0.62, 0.0), rc)
				peel_k = lerpf(11.0, 30.0, rc)
			# (the pre-swing roll is a planned curve in time: chased by the follower below as if it stood still it reached
			# half of ROCKER_MAX by lift-off, and the look ahead counts on all of it. The follower gets the curve's own
			# motion, as the arm swing's does (lever 1), and carries only what is left over: where the roll starts)
			if is_finite(pre_tgt) and is_finite(f.pre_prev): f.toe_pitch += pre_tgt - f.pre_prev
			elif pre_join and lean_ff and target_filter != null and is_finite(pre_tgt) and is_finite(f.lean_prev) and ppk <= 0.0: f.toe_pitch += clampf(pre_tgt - f.lean_prev, -LEAN_FF * sdt, LEAN_FF * sdt) * (1.0 - rc)
			elif lean_ff and target_filter != null and not is_finite(pre_tgt) and is_finite(f.lean_prev): f.toe_pitch += clampf(late_peel - f.lean_prev, -LEAN_FF * sdt, LEAN_FF * sdt) * (1.0 - rc)
			f.lean_prev = NAN if is_finite(pre_tgt) else late_peel
			f.pre_prev = pre_tgt
			f.toe_pitch = lerpf(f.toe_pitch, late_peel, BM.expk(peel_k, sdt))
			return
		var ok_ := "R" if key == "L" else "L"
		if not feet[ok_].stepping and ttl[ok_] < 9.0:
			# stance budget: this swing lands before the stance leg runs out of reach
			var budget: float = maxf(0.0, ttl[ok_] - (2.0 * sdt + 0.015) - pre_wait * walk_lvl)     # (walking: lands a double support before the stance leg runs out)
			# running, the stance leg leaves the ground when its time is up or it runs out of reach: this foot lands a
			# flight later
			# (a swing is timed by the clock it was begun on: see run_cyc)
			if (f.run_clock if swing_clock else run_cyc): budget = minf(ttl[ok_], maxf(0.0, st_run - feet[ok_].down_t)) + fl_run
			if (1.0 - f.t) * f.dur > budget:
				f.dur = minf(f.dur, maxf(DUR_MIN, budget / maxf(1.0 - f.t, 0.05)))     # (only ever sooner: a move begun in the air is shorter than DUR_MIN already)
		var rem_t := maxf(0.0, (1.0 - f.t) * f.dur)
		# (the landing is followed for the first four fifths of the swing and committed for the last: what limits a late
		# change is the foot, not the plan. With 0.05-0.08 s left a spot that moves 5 cm asks 1 m/s more of an ankle
		# that is braking for touch-down, and the pelvis and the stance budget are already timed for the spot it has;
		# what the committed spot misses by is the next step's to take (the rig asks: forced))
		if f.t < 0.80 and not f.replanned:     # (a swing begun in the air goes to the foothold it was begun for)
			var tg: Vector3 = target_at.call(key, rem_t)
			var rk := BM.expk(16.0, sdt)
			if target_filter == null:
				f.to.x = lerpf(f.to.x, tg.x, rk)
				f.to.z = lerpf(f.to.z, tg.z, rk)
			else:
				# ROOT (stress B37): a foothold is committed at take-off. The planner's drifting spot is followed raw;
				# the committed spot follows its foothold only by small moves (blending between two treads stood a
				# foot across the edge), and jumps to a new one only while the old became unusable early in the swing
				var to_prev := f.to_raw
				f.to_raw = Vector3(lerpf(f.to_raw.x, tg.x, rk), lp.y, lerpf(f.to_raw.z, tg.z, rk))
				var cand: Vector3 = target_filter.call(f.from, f.to_raw, f.to_yaw, hip_at.call(key, rem_t), _stance_of(key, rem_t))
				if walk_sup: cand = _tread_pass(f.from, cand, f.to_yaw, hip_at.call(key, rem_t), _stance_of(key, rem_t), travel_at.call(rem_t))
				var dxz := Vector2(cand.x - f.to.x, cand.z - f.to.z).length()
				# (in units of pace, not of ticks: 5 cm a tick was 3 m/s at 60 Hz and 6 at 120. And on open ground at any
				# gait: it was the run's rule alone, and walking, a spot that moved 5.3 cm in a tick as she began to turn
				# round on the step was dropped for the rest of the swing, the landing kept for the heading she had left,
				# 19 cm from where the planner had it by then and out of the leg's reach, B12)
				if dxz < FOLLOW_PACE * sdt or (Vector2(cand.x - f.to_raw.x, cand.z - f.to_raw.z).length() < 0.001 and Vector2(f.to.x - to_prev.x, f.to.z - to_prev.z).length() < 0.001):
					# (running, on open ground: the foothold is the planner's spot and was last tick too, so it is followed
					# however fast it moves. A swing lasts 0.4 s; when she cut the other way the spot moved 9 cm in a tick,
					# was taken for a different foothold and dropped, and the foot came down half a metre out to the side)
					# (SWING PLAN, B15 pushing into a 60 deg ramp: the foothold slid back and forth 2-3 cm under a foot that
					# could not step forward, and the foot followed it in one tick each time, ankle jitter at 120 Hz. Every
					# change of landing is carried and eased out by touch-down, as the jump to a new foothold below is)
					var carried_s: Vector3 = f.off * ((1.0 - f.uh_last) / maxf(1e-3, 1.0 - f.off_uh))
					f.off = carried_s - Vector3(cand.x - f.to.x, 0, cand.z - f.to.z) * f.uh_last
					f.off_uh = minf(f.uh_last, 0.98)
					f.to.x = cand.x; f.to.z = cand.z     # (the raw spot is already smoothed; on open ground cand is it)
				else:
					# early in the swing (the foot has covered < 10 % of its way, so the jump moves it < 3 cm) or when the
					# committed spot is no longer a foothold
					# (whether her hip can serve it was judged when it was chosen, for the hip foreseen then: the committed
					# spot is dropped only for what the ground under it says)
					var chk: Vector3 = target_filter.call(f.from, f.to, f.to_yaw)
					if f.t < 0.35 or Vector2(chk.x - f.to.x, chk.z - f.to.z).length() > 0.005:
						# ROOT (stress B37, turning round on the stairs): past the early part, a committed spot the ground no
						# longer allows (her turn swung the footprint across the tread's edge) goes to the foothold nearest IT
						# (chk: 2 cm back on the same tread), not to wherever the planner's spot has drifted to since (cand:
						# the next tread, 27 cm on, with 0.05 s of the swing left: ankle 17 m/s)
						var nt: Vector3 = cand if f.t < 0.35 else chk
						var carried: Vector3 = f.off * ((1.0 - f.uh_last) / maxf(1e-3, 1.0 - f.off_uh))
						f.off = carried - Vector3(nt.x - f.to.x, 0, nt.z - f.to.z) * f.uh_last
						f.off_uh = minf(f.uh_last, 0.98)
						f.to.x = nt.x; f.to.z = nt.z
			f.to.y = lp.y
			f.to_yaw = BM.wrap_pi(f.to_yaw + BM.wrap_pi(float(foot_yaw_at.call(key, rem_t)) - f.to_yaw) * rk)
		else:
			f.to.y = lp.y
		var dur_lo: float = REPLAN_MIN if f.replanned else DUR_MIN
		var dur_e: float = maxf(dur_lo, f.dur)
		var t_raw: float = f.t + sdt / dur_e
		if swing_pace:
			# A SWING'S CLOCK HAS INERTIA (motion 10 r2: "what structure re-times a swing mid-flight?"). ROOT: a swing is a
			# curve over its phase, and the phase ran at 1 / dur. Everything that re-times a swing in flight (the stance
			# budget when the foot she stands on turns out to hold for less; a flight cut short at take-off; the other
			# foot landing with less reach than the swing was begun for) does it by writing dur: the phase's pace stepped
			# that tick, and with it the pace of everything drawn from the phase at once, the foot's way along and its
			# height (zigzagging at a run, B6 3.42 s: a swing 0.04 through learned it had 0.22 s, not 0.45; its ankle
			# rose 5.6 cm that tick and 9.5 the next, the knee 59 mm in a tick). The pace is a state: what a re-timing
			# changes is when the swing lands, and the pace gets there by the one steady change that lands it then
			# (phase left = pace x time left + half the change x time left squared). A swing nobody re-times runs at
			# 1 / dur as before
			# (dur's floor is for the time a swing is given, where it is given. Laid on the pace as well it cut in at the
			# end of every hurried swing, whose last tenths run faster than their mean: the time left read longer than
			# it was, the pace was eased, the next tick it was short again: the calf shook 1.5 mm 7-8 times in half a
			# second, B14 / B49b, tests/check_drawn.py D3)
			if f.pace <= 0.0:
				f.dur = dur_e
				f.pace = 1.0 / dur_e
				f.pacc = 0.0
			var left_t: float = (1.0 - f.t) * f.dur     # s to its landing, as timed now
			if left_t > 1.5 * sdt:
				# (the change is set while there is time for one: with a few ticks left it is the last one set that runs
				# out. Solved anew on every tick's stance budget to the end, which moves a few ms a tick, a hundredth
				# of a second over the two or three ticks left was a doubling of the pace and back, tick about: the foot
				# came down in a stutter, B48a 14.4 s)
				# (what runs out is a pace nobody has re-timed: a landing moved by more than a tick is a new landing, however
				# little is left. B12 at 30 Hz: stepping off the 10 cm step the foot she stood on had 0.25 s, then 0.07; the
				# swing, with 0.05 s to go, ran on as set for a tick and was then thrown down in one (a tenth of its way),
				# short of its spot, and went again at once while the other foot was dragged 39 mm)
				var ph_left: float = 1.0 - f.t
				var disc: float = f.pace * f.pace + 2.0 * f.pacc * ph_left
				var left_was: float = (ph_left / maxf(f.pace, 1e-4)) if absf(f.pacc) < 1e-4 else ((sqrt(maxf(disc, 0.0)) - f.pace) / f.pacc)
				if left_t > PACE_COMMIT: f.pacc = 2.0 * (ph_left - f.pace * left_t) / (left_t * left_t)
				elif absf(left_t - left_was) > sdt:
					var left_s: float = maxf(left_t, minf(left_was, 2.0 * sdt))
					f.pacc = 2.0 * (ph_left - f.pace * left_s) / (left_s * left_s)
				var pacc: float = f.pacc
				t_raw = f.t + maxf(f.pace * sdt + 0.5 * pacc * sdt * sdt, 0.0)
				f.pace = maxf(f.pace + pacc * sdt, 0.0)
				# (dur goes on meaning what every reader takes it for: (1 - t) x dur is the time to the landing)
				if t_raw < 1.0: f.dur = (left_t - sdt) / (1.0 - t_raw)
		f.t = minf(1.0, t_raw)
		var u := f.t
		# (SWING PLAN) stepping down, the foot is over the lower ground before it is let down onto it: the way along is
		# done by 1 - h_lead of the swing and the rest is the lowering (people stepping down: foot placement, then the
		# lowering, as the stance knee bends). Without it the sole had to clear the step until its heel passed the edge,
		# a few cm before the landing, and dropped 30 cm in the last tick or two
		# Stepping up, the other way round: the foot comes up before it goes on (h_up), so a foot planted against a riser
		# is above the tread before it gets there (it went on into the riser and the rig's sole lift and wall push threw
		# the ankle up and back 10 cm in a tick: knee pop, B37 at 120 Hz)
		var u_way := clampf((u - f.h_up) / maxf(0.05, 1.0 - f.h_lead - f.h_up), 0.0, 1.0)
		var uh := u_way * u_way * u_way * (u_way * (u_way * 6.0 - 15.0) + 10.0)
		var usk := pow(u, lerpf(0.86, 0.74, rb))
		var sl := sin(PI * usk)
		var lift := sl * sl * f.height
		var rs := minf(rc, f.run_swing)
		if rs > 0.0:
			# running, heel recovery: the foot comes up behind her towards the seat (knee folded past 100 deg) while the
			# thigh swings through, and comes down as it reaches forward: still clear of the ground when the other foot
			# leaves it, so both are in the air through the flight. Up over the first 32 %, starting at the speed the
			# heel was already rising at as she pushed off (no acceleration step); down quickly at first (by the time the
			# foot passes under her the knee is opening again and the thigh is no higher than 50 deg), then a long shallow
			# glide to the ground
			var xd := clampf((u - 0.32) / 0.68, 0.0, 1.0)
			xd = xd * xd * 1.1 / (xd + 0.1)     # (rounds the top: no speed step at the peak)
			var xu := clampf(u / 0.32, 0.0, 1.0)
			var x3 := xu * xu * xu
			var bell := x3 * (xu * (xu * 6.0 - 15.0) + 10.0) + 0.25 * (xu - x3 * (6.0 - xu * (8.0 - 3.0 * xu))) if u < 0.32 else pow(1.0 - xd, 1.0 if run_people else 1.4)     # (motion 10 r2: the foot comes down to the ground at the speed she does, about 0.9 m/s, not along a glide a few cm over it: the glide was the half of each flight with a sole at the ground)
			lift = lerpf(lift, RUN_SWING_H * bell, rs)
			# and it leaves with her: eased out and in as gently as a walking step, it stayed where it had stood while
			# she ran on (out of the leg's reach: the knee locked straight for 3 ticks, then snapped shut), then ran 28 cm
			# ahead of the hip and waited there to be caught up (thigh at 65 deg). A leg at full stretch can only follow
			# the hip: the foot comes off the ground at about her speed (picked up over the first 3 % of the swing),
			# and arrives at the pace of a smoothstep
			var uw := (u - 0.03 * (1.0 - exp(-u / 0.03))) / 0.97
			uh = lerpf(uh, 0.69 * uw * (uw - 1.0) * (uw - 1.0) + uw * uw * (3.0 - 2.0 * uw), rs)
		var hk := rb * sin(PI * clampf(u / 0.72, 0.0, 1.0)) * (1.0 - smoothstep(0.55, 0.92, u))
		f.heel_kick = hk
		var kick_back := -hk * 0.068 * (1.0 - rs)     # (running, the fold comes from the lift above; pushed back as well, the foot was out of the hip's range)
		var ss := -1.0 if key == "L" else 1.0
		var clear_lat := sl * 0.010 * ss
		var co: Vector3 = f.off * ((1.0 - uh) / maxf(1e-3, 1.0 - f.off_uh))
		f.uh_last = uh
		f.cur = Vector3(lerpf(f.from.x, f.to.x, uh) + rgt_x * clear_lat + fwd_x * kick_back + co.x,
			lerpf(f.from.y, f.to.y, uh) + lift,
			lerpf(f.from.z, f.to.z, uh) + rgt_z * clear_lat + fwd_z * kick_back + co.z)
		f.yaw = BM.wrap_pi(f.from_yaw + BM.wrap_pi(f.to_yaw - f.from_yaw) * uh)
		var land_dorsi := lerpf(0.18, 0.08, rb)
		var swing_ankle: float
		if u < 0.44:
			swing_ankle = lerpf(-0.22 - rb * 0.12, 0.0, smoothstep(0.0, 0.44, u))
		else:
			swing_ankle = lerpf(0.0, land_dorsi, smoothstep(0.44, 0.88, u)) * (1.0 - smoothstep(0.88, 1.0, u) * 0.50)
		f.toe_pitch = swing_ankle * (0.28 + 0.72 * clampf(speed / 1.3, 0.0, 1.0))
		if target_filter != null:
			# ROOT (smoothness: a 1.5 cm hop at every take-off from standing): the swing's push-off pitch (-0.22 rad) was
			# set in one tick from the planted pitch; it blends in over the first quarter of the swing
			# (motion hybrid lever 2) level walking, as people's (CMU walks): the foot leaves the ground at its most rolled
			# and comes back to flat by mid-swing (blended over 45 % of the swing, not 25 %), and reaches the ground heel
			# first, toe WALK_HEEL_STRIKE up, then the planted foot lowers about the heel
			var wl: float = rocker_level * (1.0 - clampf(rb * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.60, speed)
			if maxf(wl, f.lvl0) > 0.0:
				# (the pre-swing roll goes on through the eased start, the toes still on the ground: by the same rule;
				# the roll is the step's it left the ground from, lvl0)
				if f.lvl0 > 0.0 and is_finite(f.pre_prev) and not feet[ok_].stepping and last_stepped == ok_:
					f.pre_t += sdt
					f.pre_tc += sdt
					var pre_now: float = minf(f.pre_prev, -preswing_roll(key, f.lean_pk) * rocker_gain)
					f.toe0 += pre_now - f.pre_prev
					f.pre_prev = pre_now
				var strike: float = WALK_HEEL_STRIKE * smoothstep(0.50, 0.95, u)
				f.toe_pitch = lerpf(f.toe_pitch, maxf(f.toe_pitch, strike), wl)
			# (lever 3: from WALK_UNROLL.x to .y of the swing, as people's: held rolled while the toes leave, flat by mid-swing)
			# ROOT (B10 at 120 Hz, knee 14.6 m/s the tick she walked into the wall): the schedule is the swing's own, set
			# as it left the ground (unroll_w). Read from this tick's speed, a swing a third through, its foot still rolled
			# 60 deg, was on the standing schedule the tick her speed went to 0 (flat by a quarter of the swing): the foot
			# unrolled in one tick and the ankle, which sits where the pitch about the ball puts it, went 8 cm with it
			f.toe_pitch = lerpf(f.toe0, f.toe_pitch, smoothstep(WALK_UNROLL.x * f.unroll_w, lerpf(0.25, WALK_UNROLL.y, f.unroll_w), u))
		var arrived := true
		if ground_at != null:
			# SWING PLAN: this is the swing's own path; the rig's leg takes it from here (swing_solve, once the hip is
			# known). It touches down when it has arrived: over its landing, the sole on it and the leg there with it
			f.raw = Vector3(f.cur.x, 0, f.cur.z)
			f.lift = lift
			f.cur.y = f.sole
			if f.t >= 1.0 and not is_air:
				arrived = (f.landed and float(swing_gap[key]) <= 0.02) or f.wait >= LAND_WAIT_MAX
				if not arrived: f.wait += sdt
				elif f.wait >= LAND_WAIT_MAX: land_late += 1
		if f.t >= 1.0 and arrived:
			if ground_at != null and not is_air:
				var g_td: float = _land_height(f.to.x, f.to.z, f.to_yaw, f.g0)
				f.td_n += 1
				f.td_gap = f.sole - (g_td if is_finite(g_td) else f.g1)
				f.td_short = f.short if is_finite(f.short) else 0.0
				f.td_wait = f.wait
			f.stepping = false
			f.planted = Vector3(f.to.x, lp.y, f.to.z)
			f.cur = f.planted
			f.yaw = f.to_yaw
			f.heel_kick = 0.0
			# (knee notch) the swing ended within this tick, not at its end: the stance clock starts where it did. Started
			# at 0 it stood still for a tick against the swing's own clock ((1 - t) * dur), and the trailing foot's
			# pre-swing roll, planned on that clock (_since_weight), stopped for a tick mid-roll
			f.down_t = (t_raw - 1.0) * maxf(dur_lo, f.dur)
			last_stepped = key
			step_count += 1
			_gait_contact(key)
			support_cooldown = lerpf(config.doubleSupportGap, 0.0, clampf(rb * 1.4, 0.0, 1.0))
			var land_vel := -lerpf(0.10, 0.36, rb) * clampf(speed / 1.2, 0.25, 1.05) * (1.0 - crouch * 0.45)
			com_vel_y = minf(com_vel_y, land_vel)
			if on_footstep != null and not is_air:
				on_footstep.call({"foot": key, "pos": f.planted, "speed": speed, "runBlend": rb, "crouchBlend": crouch, "isLanding": false})

	if is_air and target_filter != null:
		# the rig moved the ground her jump offset is measured from (see jumpRebase there): her height state moves with it
		var rebase: float = s.get("jumpRebase", 0.0)
		com_y += rebase
		pelvis_offset_spring.x.y += rebase
	var land_swing := ""
	var j := jump
	if is_air and not j.wasAirborne:
		j.count += 1
		j.airTime = 0.0
		j.peakVelY = maxf(1.8, absf(jump_vel_y) if absf(jump_vel_y) > 0.0 else 2.95)
		j.launchVelFwd = v_fwd
		j.launchVelRight = v_right
		j.launchRun = rc
		# (she walked or ran off an edge: no jump sent her up)
		j.launchFall = (1.0 - smoothstep(0.2, 1.0, jump_vel_y)) if (air_carry and target_filter != null) else 0.0
		var seed: float = j.count * 1.61803398875 + absf(lp.x * 0.37 + lp.z * 0.53)
		var u1 := _frac(seed * 1.0 + 0.13)
		var u2 := _frac(seed * 1.73205 + 0.41)
		var u3 := _frac(seed * 2.23606 + 0.79)
		var u4 := _frac(seed * 2.64575 + 0.27)
		var u5 := _frac(seed * 3.16227 + 0.63)
		j.varTuck = lerpf(0.84, 1.18, u1)
		j.varSplit = lerpf(0.82, 1.20, u2)
		j.varArm = lerpf(0.85, 1.22, u3)
		j.varTwist = lerpf(-1.0, 1.0, u4)
		j.varReach = lerpf(0.88, 1.15, u5)
		j.varPhase = u2 * TAU
		if speed > 0.30:
			var fl: float = (feet.L.cur.x - lp.x) * fwd_x + (feet.L.cur.z - lp.z) * fwd_z
			var fr: float = (feet.R.cur.x - lp.x) * fwd_x + (feet.R.cur.z - lp.z) * fwd_z
			if feet.L.stepping and not feet.R.stepping: j.leadSide = -1
			elif feet.R.stepping and not feet.L.stepping: j.leadSide = 1
			elif rc > 0.0 and feet.L.stepping and feet.R.stepping:
				# (leaving the ground in a run's flight, both feet are swinging: the one further through its swing is the
				# one coming forward. Judged by position, the foot that had just pushed off, still ahead of the folded
				# swing leg behind her, was sent to the front and the two legs crossed over in the air)
				j.leadSide = -1 if feet.L.t > feet.R.t else 1
			elif absf(v_right) > absf(v_fwd) * 1.15: j.leadSide = 1 if v_right >= 0.0 else -1
			else: j.leadSide = -1 if fl >= fr else 1
		else:
			j.leadSide = j.lastLeadSide if (j.count % 5 == 0) else -j.lastLeadSide
		j.lastLeadSide = j.leadSide
		if is_dive: j.style = "shore_dive"
		elif speed < 0.35: j.style = ["standing_spring", "standing_tuck", "standing_skip"][(j.count - 1) % 3]
		elif v_fwd < -0.32: j.style = "back_hop"
		elif absf(v_right) > absf(v_fwd) * 1.12: j.style = "side_hop"
		elif rb >= 0.45: j.style = "hurdle_vault" if j.count % 2 == 0 else "broad_bound"
		else: j.style = "skip_bound" if j.count % 2 == 0 else "stride_leap"
		j.landRecovery = 0.0
	j.wasAirborne = is_air
	j.airBlend = lerpf(j.airBlend, 1.0 if is_air else 0.0, BM.expk(14.0 if is_air else 10.0, sdt))
	if j.landRecovery > 0.0:
		j.landRecovery = maxf(0.0, j.landRecovery - sdt * 2.65)

	var air_launch := 0.0; var air_apex := 0.0; var air_desc := 0.0; var air_drift := 0.0
	if is_air:
		j.airTime += sdt
		var vn := clampf(jump_vel_y / maxf(1.8, j.peakVelY), -1.35, 1.15)
		air_launch = exp(-j.airTime * 11.5) * smoothstep(-0.1, 0.45, vn)
		air_apex = exp(-pow(jump_vel_y / 1.48, 2))
		air_desc = smoothstep(0.32, -2.05, jump_vel_y)
		air_drift = sin(j.airTime * 5.0 + j.varPhase)
		var st: String = j.style
		var dive := st == "shore_dive"
		var bound := st in ["broad_bound", "hurdle_vault", "stride_leap", "skip_bound"]
		var side_h := st == "side_hop"
		var back := st == "back_hop"
		var tuck := st == "standing_tuck"
		var skip := st == "standing_skip"
		var side_dir := 1.0 if j.launchVelRight >= 0.0 else -1.0
		var want_gf := 0.14 if dive else lerpf(0.24, 0.94, air_desc)
		j.groundFootBlend = lerpf(j.groundFootBlend, want_gf, BM.expk(11.0, sdt))
		for pair in [["L", -1.0], ["R", 1.0]]:
			var f: Foot = feet[pair[0]]
			var sg: float = pair[1]
			if j.airTime <= sdt * 1.5: f.air_v = f.vel if (f.stepping and air_carry and target_filter != null) else Vector3.ZERO
			f.stepping = false
			f.t = 1.0
			var lead: bool = sg == j.leadSide
			var flift := 0.08; var ffwd := 0.0; var flat := sg * (hw + 0.016)
			var toe := -0.28; var heel := 0.35; var fyaw := yaw
			if dive:
				var flut := sin(j.airTime * 10.5 + (0.0 if lead else PI)) * 0.04
				flift = (0.24 if lead else 0.20) + flut
				ffwd = (-0.22 if lead else -0.30) * j.varSplit
				flat = sg * (hw * 0.88)
				toe = -0.62; heel = 0.18
			elif bound:
				var hurdle := st == "hurdle_vault"
				var skb := st == "skip_bound"
				var stride: float = (1.0 if (st == "broad_bound" or hurdle) else 0.78) * j.varSplit
				if lead:
					var pl: float = (0.26 if hurdle else (0.21 if skb else 0.22)) * j.varTuck
					var pf: float = (0.24 if hurdle else 0.21) * stride
					flift = lerpf(pl * (0.72 + 0.28 * air_apex), 0.022, air_desc) + air_launch * 0.03
					ffwd = lerpf(pf, 0.115 * j.varReach, air_desc)
					flat = sg * (hw + 0.012 + (0.014 if skb else 0.0))
					toe = lerpf(-0.34, 0.14, air_desc)
					heel = lerpf(0.55, 0.10, air_desc)
				else:
					var tpl: float = (0.18 if skb else 0.15) * j.varTuck
					var tb: float = (-0.27 if st == "broad_bound" else -0.22) * stride
					flift = lerpf(lerpf(tpl, 0.012, air_launch), 0.052, air_desc)
					ffwd = lerpf(lerpf(tb, -0.17, air_launch), -0.075 * j.varReach, air_desc)
					flat = sg * (hw + 0.018)
					toe = lerpf(lerpf(-0.38, -0.58, air_launch), 0.02, air_desc)
					heel = lerpf(lerpf(0.82, 0.24, air_launch), 0.22, air_desc)
			elif side_h:
				if lead:
					flift = lerpf(0.18 * j.varTuck, 0.024, air_desc)
					ffwd = lerpf(0.05, 0.02, air_desc)
					flat = sg * (hw + 0.055 * j.varSplit) + side_dir * 0.045 * (1.0 - air_desc * 0.45)
					toe = lerpf(-0.30, 0.08, air_desc)
					heel = lerpf(0.45, 0.12, air_desc)
					fyaw = BM.wrap_pi(yaw - side_dir * 0.16)
				else:
					flift = lerpf(lerpf(0.21 * j.varTuck, 0.02, air_launch), 0.055, air_desc)
					ffwd = lerpf(-0.06, -0.02, air_desc)
					flat = sg * (hw - 0.012) - side_dir * 0.02
					toe = lerpf(-0.46, 0.02, air_desc)
					heel = lerpf(0.68, 0.18, air_desc)
			elif back:
				flift = lerpf((0.19 if lead else 0.13) * j.varTuck, 0.032 if lead else 0.020, air_desc)
				ffwd = lerpf(0.12 if lead else 0.04, 0.05 if lead else -0.08, air_desc) * j.varSplit
				flat = sg * (hw + 0.024)
				toe = lerpf(-0.26, 0.12, air_desc)
				heel = lerpf(0.36, 0.10, air_desc)
			else:
				var tuck_amp: float = (0.24 if tuck else (0.20 if skip else 0.15)) * j.varTuck
				var split_amp: float = (0.13 if skip else (0.06 if tuck else 0.08)) * j.varSplit
				if lead:
					flift = lerpf(tuck_amp * (0.78 + 0.22 * air_apex), 0.022, air_desc) + air_drift * 0.012
					ffwd = lerpf(split_amp, 0.055 * j.varReach, air_desc)
					flat = sg * (hw + (0.026 if tuck else 0.015))
					toe = lerpf(-0.44 if tuck else -0.34, 0.10, air_desc)
					heel = lerpf(0.78 if tuck else 0.52, 0.10, air_desc)
					fyaw = BM.wrap_pi(yaw + sg * (-0.10 if skip else -0.05))
				else:
					var trl: float = (0.21 if tuck else (0.12 if skip else 0.11)) * j.varTuck
					flift = lerpf(lerpf(trl, 0.008, air_launch), 0.048, air_desc) - air_drift * 0.010
					ffwd = lerpf(lerpf(-split_amp * 1.08, -0.04, air_launch), -0.048 * j.varReach, air_desc)
					flat = sg * (hw + (0.024 if tuck else 0.012))
					toe = lerpf(lerpf(-0.40, -0.54, air_launch), 0.04, air_desc)
					heel = lerpf(lerpf(0.72 if tuck else 0.58, 0.20, air_launch), 0.18, air_desc)
			var tgt := Vector3(lp.x + rgt_x * flat + fwd_x * ffwd, lp.y + jump_offset + flift, lp.z + rgt_z * flat + fwd_z * ffwd)
			var ak := BM.expk(lerpf(11.5, 16.0, maxf(air_launch, air_desc)), sdt)
			# (leaving the ground at a run the feet are far from their air pose, one trailing at full stretch: sent
			# there at once it set off at 6 m/s in the first tick and the locked knee shot out, 14.6 m/s against the
			# pelvis at 120 Hz off the ledge. The pull comes on over the first 60 ms)
			# (motion 10 r2 drawn, B94 walking off a ledge: the foot she stood on 4.5 m/s in the first tick, knee 61-111 mm)
			# the same at a walk: stepping off an edge the foot she stands on is as far from its air pose as a runner's.
			# It was eased by the run blend alone. Whatever her gait, a foot no jump has pushed off is drawn in from rest
			ak *= lerpf(1.0, smoothstep(0.0, 0.06, j.airTime), maxf(j.launchRun, j.launchFall))
			f.cur = Vector3(lerpf(f.cur.x, tgt.x, ak), lerpf(f.cur.y, tgt.y, ak), lerpf(f.cur.z, tgt.z, ak))
			# (motion 10 r2 drawn, B39 running off a ledge: the knee of the leg in flight stopped and turned in a tick)
			# ROOT: a swing is a point that moves, and the air's follower is first order: it has no speed of its own.
			# The foot coming up behind her at 2.5 m/s (heel recovery) stood still the tick she left the ground, and
			# was then drawn to its air pose from rest. It leaves the ground with the speed it had, run out over
			# AIR_CARRY_S while the air pose's pull comes on
			f.cur += f.air_v * sdt
			f.air_v *= exp(-sdt / AIR_CARRY_S)
			f.planted = Vector3(f.cur.x, lp.y, f.cur.z)
			f.yaw = BM.wrap_pi(f.yaw + BM.wrap_pi(fyaw - f.yaw) * BM.expk(10.0, sdt))
			f.toe_pitch = lerpf(f.toe_pitch, toe, BM.expk(11.0, sdt))
			f.heel_kick = lerpf(f.heel_kick, heel, BM.expk(10.0, sdt))
	else:
		j.groundFootBlend = lerpf(j.groundFootBlend, 1.0, BM.expk(14.0, sdt))
		if just_landed:
			j.landRecovery = 1.0
			j.landImpact = clampf(landing_impact, 0.35, 1.0)
			j.landStyle = j.style
			j.landLeadSide = j.leadSide
			for pair in [["L", -1.0], ["R", 1.0]]:
				var f: Foot = feet[pair[0]]
				var sg: float = pair[1]
				f.stepping = false
				f.t = 1.0
				if run_cyc and sg != j.leadSide and absf(v_fwd) > absf(v_right):
					# (landing a jump at a run she comes down on the leading foot and runs on: the trailing foot is not
					# put down beside it, it swings through from where it is. Both planted, both were out of reach within
					# 3 ticks and stepped at once, a second hop with the knees drawn up)
					land_swing = pair[0]
					continue
				var rx := f.cur.x - lp.x
				var rz := f.cur.z - lp.z
				var cur_lat := (rx * rgt_x + rz * rgt_z) * sg
				var cur_fwd := rx * fwd_x + rz * fwd_z
				var lead: bool = sg == j.leadSide
				var safe_lat := clampf(cur_lat, hw * 0.80, hw + 0.095) * sg
				var cs := clampf(speed / 2.1, 0.0, 1.0)
				var stag := lerpf(0.035, 0.115, cs) if lead else -lerpf(0.030, 0.085, cs)
				var safe_fwd := clampf(lerpf(cur_fwd, stag, 0.35), -0.18, 0.20)
				var pp := Vector3(lp.x + rgt_x * safe_lat + fwd_x * safe_fwd, lp.y, lp.z + rgt_z * safe_lat + fwd_z * safe_fwd)
				f.planted = pp; f.cur = pp; f.down_t = 0.0
				f.yaw = BM.wrap_pi(yaw + BM.wrap_pi(f.yaw - yaw) * 0.35)
				f.heel_kick = 0.0
				f.toe_pitch = 0.06 if lead else -0.04
			last_stepped = "L" if j.leadSide < 0 else "R"
			support_cooldown = 0.02 if speed > 0.45 else 0.09
			var abs_scale := lerpf(0.95, 1.42, clampf(j.landImpact * 0.65 + rb * 0.35, 0.0, 1.0))
			if target_filter != null:
				# ROOT (reflex B94, a 1.3 m drop taken up in 7 cm): the legs are a critically damped spring (c 24/s), so a
				# 5 m/s landing was stopped at 120 m/s^2 (12 g) in two ticks, a stiff-legged thud. Landing legs are set
				# for the fall they meet: the harder the landing, the further they give (CoM descent grows with drop
				# height: ~4 cm off a step, ~22 cm off 1.3 m, knees to ~100 deg), so the deceleration is capped at what
				# stops that fall in that depth (5 m/s in about 25 cm: ~50 m/s^2, ~6 bodyweights with gravity, a soft landing).
				# Below 2.5 m/s (a jump or a step off) the spring already stops her at about that rate: unchanged
				# (the steady deceleration itself is set on the first tick on the ground, below. The rig sub-steps the
				# placer and every sub-step of the landing tick says just landed: only the first, at the fall's own speed,
				# sets the landing; later ones find her already taking it up)
				var v0 := maxf(0.0, -com_vel_y)
				if land_acap == INF:
					land_dip = lerpf(0.045, 0.22, smoothstep(2.5, 5.2, v0)) if v0 > 2.5 else 0.0
			com_vel_y = minf(com_vel_y, -abs_scale * j.landImpact)
			spine_lean_fwd_spring.impulse(0.65 * j.landImpact)
			if on_footstep != null:
				on_footstep.call({"foot": "BOTH", "pos": lp, "speed": speed, "runBlend": rb, "crouchBlend": crouch, "landingImpact": landing_impact, "isLanding": true})
		# ARRIVING OUT OF A SWIM (motion 10 r2). Until her legs carry her (the rig's ground weight, legsCarry: she grounds
		# lying in the water with her swim's speed and is stood up over half a second) there is no stance to keep and
		# no step to take: the feet come down with her, the leading one ahead of her hip as a braking foot is, and are
		# planted where they are when the legs take her. Stepped from the tick she grounded, the gait was a walk at
		# 3 m/s in a metre of water: steps of 0.18 s one after the other, the foot 6-9 m/s against her pelvis
		arriving = arrive and target_filter != null and float(s.get("legsCarry", 1.0)) < ARRIVE_CARRY and float(s.get("waterDepth", 0.0)) > 0.0
		if arriving:
			var vdir := Vector2(vx, vz) / speed if speed > 0.2 else Vector2(fwd_x, fwd_z)
			var stag_a: float = clampf(speed * 0.08, 0.03, BRAKE_LEAD_MAX)
			# (merged round 2: B17 J138, a thigh 513 deg/s at 22.53 s, 0.7 s after she grounded at 3.4 m/s) ROOT: the legs
			# took her with the feet laid out as a braking foot over a near-stop (lead 0.10 m, trail 0.04 m), while the
			# land's momentum still carried her at 1.3 m/s. That is no stance a walker has at that speed: the lead foot
			# had 0.2 s of reach left, so the first step was cut to DUR_MIN (0.65 m in 0.18 s, the swing at twice a walk's
			# pace). As the legs take her weight they reach out to the double support of the gait she is going on in:
			# each foot half a step from her hip, a step being what she travels in half a walk cycle (people's swing
			# share 0.39), the lead foot inside the walk's reach. The trailing foot then steps first with a walk's swing.
			var half_g: float = clampf(speed * air / (2.0 * 0.39) * 0.5, stag_a, maxf(stag_a, max_reach)) if not arrive_layout_fault else stag_a
			var carry_w: float = smoothstep(0.0, ARRIVE_CARRY, float(s.get("legsCarry", 1.0)))
			var lead_a: float = lerpf(stag_a, half_g, carry_w)
			var trail_a: float = lerpf(0.35 * stag_a, half_g, carry_w)
			for pair in [["L", -1.0, lead_a], ["R", 1.0, -trail_a]]:
				var f: Foot = feet[pair[0]]
				var pp := Vector3(lp.x + rgt_x * pair[1] * hw + vdir.x * pair[2], lp.y, lp.z + rgt_z * pair[1] * hw + vdir.y * pair[2])
				f.stepping = false; f.t = 1.0; f.planted = pp; f.cur = pp; f.from = pp; f.to = pp; f.to_raw = pp; f.down_t = 0.0
				f.yaw = yaw; f.from_yaw = yaw; f.to_yaw = yaw; f.heel_kick = 0.0; f.toe_pitch = 0.0
			forced = {"L": 0.0, "R": 0.0}
			last_stepped = "L"
		advance.call("L")
		advance.call("R")

	var hip_l := Vector2(lp.x - rgt_x * hw, lp.z - rgt_z * hw)
	var hip_r := Vector2(lp.x + rgt_x * hw, lp.z + rgt_z * hw)
	var trail_l: float = Vector2(feet.L.cur.x - hip_l.x, feet.L.cur.z - hip_l.y).length()
	var trail_r: float = Vector2(feet.R.cur.x - hip_r.x, feet.R.cur.z - hip_r.y).length()
	var step_l: bool = feet.L.stepping
	var step_r: bool = feet.R.stepping

	var trigger := func(key: String, urgent := false) -> void:
		var f: Foot = feet[key]
		forced[key] = 0.0
		f.from = f.cur
		f.dur = clampf(planned * 0.88 if urgent else planned, 0.25, lerpf(0.46, 0.56, maxf(rc, walk_lvl)))
		var ok2 := "R" if key == "L" else "L"
		if not feet[ok2].stepping and ttl[ok2] < 9.0:
			f.dur = clampf(minf(ttl[ok2], maxf(0.0, st_run - feet[ok2].down_t)) + fl_run if run_cyc else ttl[ok2] - (2.0 * sdt + 0.015) - pre_wait * walk_lvl, DUR_MIN, f.dur)
		f.to = target_at.call(key, f.dur)
		f.to_raw = f.to
		f.from_yaw = f.yaw
		f.to_yaw = foot_yaw_at.call(key, f.dur)
		if target_filter != null:
			f.to = target_filter.call(f.from, f.to, f.to_yaw, hip_at.call(key, f.dur), _stance_of(key, f.dur))
			if walk_sup: f.to = _tread_pass(f.from, f.to, f.to_yaw, hip_at.call(key, f.dur), _stance_of(key, f.dur), travel_at.call(f.dur))
		f.stepping = true
		f.uh_last = 0.0; f.off = Vector3.ZERO; f.off_uh = 0.0
		if ground_at != null:
			var g0: float = ground_at.call(f.from.x, f.from.z, lp.y)
			f.g0 = g0 if (is_finite(g0) and absf(g0 - lp.y) <= 0.36) else lp.y     # (as the rig stands a planted foot: body_rig shore_leg)
			var g1: float = _land_height(f.to.x, f.to.z, f.to_yaw, f.g0)
			f.g1 = g1 if is_finite(g1) else f.g0
			f.hull = -INF; f.hull_way.resize(0); f.legn = -INF; f.y_off = 0.0; f.y_vel = 0.0; f.wait = 0.0
			f.sole = f.g0; f.landed = false; f.replan = false; f.replanned = false; f.raw = f.cur; f.lift = 0.0; f.short = INF; f.held_off = Vector2.ZERO
			f.h_lead = SWING_LOWER_SHARE * clampf((f.g0 - f.g1 - 0.03) / 0.27, 0.0, 1.0)
			f.h_up = SWING_RISE_SHARE * clampf((f.g1 - f.g0 - 0.03) / 0.27, 0.0, 1.0)
			f.cur.y = f.g0
		f.toe0 = f.toe_pitch
		f.t = 0.0
		f.pace = 0.0
		var sd := Vector2(f.to.x - f.from.x, f.to.z - f.from.z).length()
		var bh := lerpf(config.walkStepHeight, config.runStepHeight, rb)
		f.height = clampf(bh + sd * lerpf(0.022, 0.056, rb), 0.032, lerpf(0.055, 0.118, rb))
		# (the steps that sort her feet out as she lands a jump stay low, as they were: the full swing comes back as she
		# recovers, over the next two steps)
		f.run_swing = rc * (1.0 - clampf(j.landRecovery * 1.6, 0.0, 1.0))
		# (the clock of the gait it lands in: a swing begun just over a half as she brakes, landing at a walk, is the
		# walk's. On the run's it kept the run's clock going to a standstill: the foot she stood on left the ground on
		# its stance time at 0.26 m/s, both feet in the air at a walk, J74)
		f.run_clock = run_now and float(rc_at.call(f.dur, true)) > 0.5
		# (the level it leaves the ground with is the one it stood with, and its roll's clock that level's (stand_lead):
		# its own step's. Read from the one level, a foot rolled onto its ball by its own level step was drawn flat
		# the tick it left the ground where the other foot's step had already taken a level of none, and its roll's
		# lead was 0 where it had begun on the level walk's: the odd body's B95 at the lip, 2.15 s, the knee 70 mm)
		var lv_own: float = f.lvl if (own_level and level_step) else rocker_level
		f.unroll_w = (lv_own * (1.0 - clampf(rb * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.60, speed)) if target_filter != null else 0.0
		f.pre_lead0 = stand_lead(key, true); f.pre_roll0 = pre_roll_s     # (its own roll's clock, read while it still stands)
		f.lvl0 = lv_own; f.lvl = rocker_level
		_lvl_due = key
		if rb > 0.25:
			com_vel_y = maxf(com_vel_y, rb * 0.29)
		if run_cyc and feet[ok2].stepping and j.landRecovery <= 0.3:
			# take-off: this was the foot on the ground. She leaves it with the upward speed that carries her through
			# the flight and back to this height as the other foot lands (v = g t / 2, corrected for where she is now); a flight that would last too
			# long (a foot forced up early) is cut by bringing the other foot down sooner
			var o: Foot = feet[ok2]
			var cap := fl_run * 1.5 + sdt
			if (1.0 - o.t) * o.dur > cap: o.dur = maxf(DUR_MIN, cap / maxf(1.0 - o.t, 0.05))
			var fl := maxf(ceilf((1.0 - o.t) * o.dur / sdt - 0.01), 1.0) * sdt     # (the other foot lands on a tick)
			var eq := -lerpf(rb * 0.024, RUN_KNEE_BEND, rc)
			# (+ sdt: the fall is stepped a tick at a time, speed first)
			com_vel_y = lerpf(com_vel_y, clampf((eq - com_y) / fl + 0.5 * config.gravity * (fl + sdt), 0.0, 1.1 if run_people else 0.9), rc)

	if is_air:
		forced = {"L": 0.0, "R": 0.0}     # a request from before take-off must not fire on the landing tick
	if land_swing != "":
		trigger.call(land_swing, false)
	if not (step_l and step_r) and not is_air and not arriving:
		var err_l := Vector2(feet.L.planted.x - ideal_l.x, feet.L.planted.z - ideal_l.z).length()
		var err_r := Vector2(feet.R.planted.x - ideal_r.x, feet.R.planted.z - ideal_r.z).length()
		var yerr_l := absf(BM.wrap_pi(yaw - feet.L.yaw))
		var yerr_r := absf(BM.wrap_pi(yaw - feet.R.yaw))
		var idle := speed < 0.06 and des_speed < 0.06 and absf(yaw_rate) < 0.22
		var trig := 0.22 if idle else lerpf(config.baseTriggerDist, config.maxTriggerDist, speed_norm)
		idle_t = idle_t + sdt if idle else 0.0     # (posture)
		if settle_idle and idle: trig = lerpf(trig, SETTLE_DIST, smoothstep(0.30, 0.80, idle_t))     # (posture) feet come home
		var emerg := lerpf(config.emergencyTrailDist, 0.48, rb)
		# the foot further from where it should be goes first (L always won before: the right foot could wait)
		var f_first := "L" if forced.L >= forced.R else "R"
		if minf(ttl.L, ttl.R) < 0.30 and ttl.L != ttl.R and forced.L > FORCED_MIN and forced.R > FORCED_MIN:
			f_first = "L" if ttl.L < ttl.R else "R"     # both ask: the leg that runs out of reach sooner goes first
		elif ttl.L == ttl.R and ttl.L < 0.30 and forced.L == forced.R and forced.L > FORCED_MIN and out_at.L != out_at.R:
			# ROOT (B12, turning on top of the 10 cm step, stance foot dragged 4-10 cm; at 30 Hz, and at 90 Hz before the
			# eye's follow moved the phase): both ask, neither leg has any time left (ttl 0 and 0: a time says nothing
			# past "now"), and the amounts are the one label of a request made ahead of time (0.026 each), so neither
			# rule had an answer and the order fell to L, always. In a turn begun as the left foot landed, that foot
			# (ahead of her, 3 cm past its box's inner edge and staying there) went again on the spot, and the right foot,
			# behind her and leaving its box at 0.8 m/s, stood through that swing: 16 cm out by its end. With nothing
			# else to tell them apart, the foot that would be further out by the end of the other's shortest swing goes
			# first (two feet measured out now keep the order of their amounts: the landing from a drop, B94)
			f_first = "L" if out_at.L > out_at.R else "R"
		var f_other := "R" if f_first == "L" else "L"
		# SUPPORT (walking has no flight; critique round 4: both feet swinging 0.4-0.7 s a case on steps, ramps and stairs).
		# Support is a state: double (both feet landed) -> single (one swings) -> double. Contact is the event that
		# moves it on: a walking foot lifts only when the other has landed (arrived on its landing: swing_solve), never
		# by how far the other's CLOCK has run. The lift gates read that clock (forced: other t >= 0.70, emergency:
		# t >= 0.72, far out of reach: at once) while a swing lands by arrival, so a swing that was late to arrive had the
		# other foot lifted under it and nothing held the pelvis. A planted foot whose leg is running out waits for the
		# landing; what it asks for goes into that landing (the swing's stance budget in advance: it lands before the
		# stance leg is out of reach) and into the pelvis (body_rig: the pelvis stays where its planted legs reach).
		# Running (run_cyc) keeps its flight; Thalassa's deck placer (no target_filter) keeps its own gates
		var ft_ok := 0.25     # (Thalassa, and the run's hop: a foot the leg cannot hold goes with the other a quarter into its swing)
		var may_lift := func(k: String, far: bool) -> bool:
			var o: Foot = feet["R" if k == "L" else "L"]
			if not o.stepping: return true
			return not walk_sup and (far or o.t >= ft_ok)
		# ROOT (SUPPORT, B49d turning onto the bench path, stance foot dragged 3-7 cm): the foot that lifts leaves the other
		# to stand through its whole swing, so the other's leg must have that long left (ttl). A foot that had just landed
		# 7 mm past its box's inner edge asked, alone, and went again the tick after: the trailing foot, 0.05 s from the
		# end of its own reach and not yet asking (its turn was a pre-swing away), stood through a second swing it could
		# not hold. With both feet down the one whose leg cannot carry the other's shortest swing goes first, asked or not
		var carry_s: float = DUR_MIN + 2.0 * sdt + 0.015
		var by_reach := func(k: String) -> String:
			var o := "R" if k == "L" else "L"
			if walk_sup and not feet[o].stepping and ttl[o] < carry_s and ttl[o] < ttl[k]: return o
			return k
		if forced[f_first] > FORCED_MIN and not feet[f_first].stepping and may_lift.call(f_first, forced[f_first] > FORCED_HARD):
			trigger.call(by_reach.call(f_first), true)
		elif forced[f_other] > FORCED_MIN and not feet[f_other].stepping and may_lift.call(f_other, forced[f_other] > FORCED_HARD):
			trigger.call(by_reach.call(f_other), true)
		# (the emergency distance is for a foot her hip is leaving behind. A foot that has just landed further ahead
		# than that (its swing cut short for the stance leg: down before her hip is where the landing was planned for)
		# is where she is going: lifted again at once, it took the turn of the trailing foot, which was dragged 5 cm,
		# B14 at 20 Hz)
		elif not step_l and trail_l > emerg and (not step_r or (not walk_sup and feet.R.t >= 0.72)) and not (walk_sup and (feet.L.cur.x - hip_l.x) * vx + (feet.L.cur.z - hip_l.y) * vz > 0.0):
			trigger.call("L", true)
		elif not step_r and trail_r > emerg and (not step_l or (not walk_sup and feet.L.t >= 0.72)) and not (walk_sup and (feet.R.cur.x - hip_r.x) * vx + (feet.R.cur.z - hip_r.y) * vz > 0.0):
			trigger.call("R", true)
		elif not step_l and not step_r and support_cooldown <= 0.0:
			var nk := "L" if last_stepped == "R" else "R"
			var ok := "R" if nk == "L" else "L"
			var ne := err_l if nk == "L" else err_r
			var ny := yerr_l if nk == "L" else yerr_r
			var oe := err_l if ok == "L" else err_r
			var oy := yerr_l if ok == "L" else yerr_r
			# (motion hybrid lever 2) ROOT of the walk's short quick steps: the trailing foot lifted as soon as it was
			# trig (19-30 cm) from where a fresh step would put it, 15 ms after the other landed, so a step lasted one swing
			# (2.6 steps/s). People push off when the trailing leg has rolled the foot onto its ball and can hold it no
			# longer: walking on, the trailing foot now lifts when its leg (rolled foot included, body_rig ttl) is about to
			# run out of reach; the distance rule stays for starting, turning and side steps, with WALK_TRIG_REACH more room
			var tw: float = trig
			if target_filter != null and rb < 0.28 and speed > 0.30 and ttl[nk] < 9.0 and rocker_level > 0.05:
				tw = trig * lerpf(1.0, WALK_TRIG_REACH, rocker_level)     # level walking only (stairs/steps keep their tuned steps)
				# walking on level ground the times below decide (the foot lands at the neutral point, 29 cm ahead, so it is
				# that far from a fresh step's spot at once: the distance rule lifted it two ticks after it took the weight)
				tw = lerpf(tw, trig * WALK_TRIG_FAR, walk_lvl)
				if ttl[nk] <= 2.0 * sdt + 0.015: tw = 0.0
				# and once its pre-swing roll is done (the other foot has had the weight a double support's time)
				if walk_lvl > 0.5 and last_stepped == ok and feet[ok].down_t >= pre_wait: tw = 0.0
			# (and by the legs' reach, as a foot that asks: by_reach. Monkey seed 2000, turning at 2.8 rad/s: the foot
			# that had just landed was a turn's worth from its spot and went again, by the distance rule below, 0.02 s
			# after it came down; the other, 0.05 s from the end of its reach, stood through that swing: dragged 6 cm)
			if ne / maxf(tw, 1e-4) + ny / config.turnTriggerRad >= 1.0:
				trigger.call(by_reach.call(nk), false)
			elif oe / (trig * 1.25) + oy / config.turnTriggerRad >= 1.0:
				trigger.call(by_reach.call(ok), false)
		elif run_cyc:
			# running: the foot on the ground lifts when its stance time is up (or its leg is about to run out of
			# reach: sideways or backwards it holds a foot for less), with the other still in the air a flight's length from landing. Not when it has fallen far enough
			# behind an ideal spot: that waited for the other foot to be nearly down, so there was never a flight
			for key in ["L", "R"]:
				var o: Foot = feet["R" if key == "L" else "L"]
				var f: Foot = feet[key]
				if f.stepping or not o.stepping: continue
				if (f.down_t >= st_run - 0.5 * sdt or ttl[key] < sdt + 0.016) and (1.0 - o.t) * o.dur <= fl_run * 1.5 + sdt:
					trigger.call(key, false)
		elif rb > 0.28 and not walk_sup:
			if not step_l and step_r and feet.R.t >= 0.80 and last_stepped != "L" and err_l >= trig:
				trigger.call("L", false)
			elif not step_r and step_l and feet.L.t >= 0.80 and last_stepped != "R" and err_r >= trig:
				trigger.call("R", false)

	var move_w := clampf(speed / 0.45, 0.0, 1.0)
	# (motion hybrid lever 3) the observer phase, and how far the key poses own the pose: on the ground, moving, with a
	# contact within the last cycle and a half (standing, jumping or shuffling the old pose returns)
	_gait_tick(sdt)
	var recent: float = gait_clock - maxf(gait_last.L, gait_last.R)
	var gw_goal := 0.0
	if target_filter != null and not is_air and gait_last.L >= 0.0 and gait_last.R >= 0.0 and recent < 0.75 * gait_T + 0.25:
		gw_goal = smoothstep(0.25, 0.60, speed)
	gait_w = move_toward(gait_w, gw_goal, 3.0 * sdt)
	var either: bool = feet.L.stepping or feet.R.stepping
	var grounded_feet := (0 if feet.L.stepping else 1) + (0 if feet.R.stepping else 1)
	var leg_total: float = config.legTotal
	var base_hip: float = config.hipHeightStand - config.ankleHeight
	var dmax := minf(0.45, maxf(trail_l, trail_r))
	var max_geom := sqrt(maxf(0.20, (leg_total * 0.994) * (leg_total * 0.994) - dmax * dmax))
	var geom_drop := maxf(0.0, base_hip - max_geom)
	var swing_u: float = feet.L.t if feet.L.stepping else (feet.R.t if feet.R.stepping else 0.0)
	var swing_bell := sin(PI * swing_u) if either else 0.0
	var stance := 1.0 if feet.L.stepping else (-1.0 if feet.R.stepping else 0.0)
	if rc > 0.0:
		# running, a swing overlaps the next one (the flight): the leading swing foot is the one nearer its landing,
		# and its bell runs from the other foot's touch-down to its own, so sway and roll have no step at a landing
		if feet.L.stepping and feet.R.stepping and feet.R.t > feet.L.t:
			stance = lerpf(stance, -1.0, rc)
			swing_u = lerpf(swing_u, feet.R.t, rc)
		var u0 := fl_run / (st_run + 2.0 * fl_run)
		swing_bell = lerpf(swing_bell, sin(PI * clampf((swing_u - u0) / (1.0 - u0), 0.0, 1.0)) if either else 0.0, rc)
		# the crouch: geom_drop lowered the pelvis until a straight leg reached the further foot, flat on the ground,
		# the swinging one too (40 cm behind her in the air: 13 cm of crouch). Running, only a foot on the ground
		# holds the pelvis down, and its heel is up as it trails (the ankle rises and comes forward about the ball)
		var need := 0.0
		for key in ["L", "R"]:
			var f: Foot = feet[key]
			if f.stepping: continue
			var pk := clampf(-f.toe_pitch, 0.0, 0.62)
			var bly := 0.11 + fd_ball; var akh := 0.052 + fd_ank - fd_sole     # (lever 3a: this foot)
			var d := maxf(0.0, (trail_l if key == "L" else trail_r) - (bly * (1.0 - cos(pk)) + akh * sin(pk)))
			var rise := bly * sin(pk) - akh * (1.0 - cos(pk))
			need = maxf(need, base_hip - rise - sqrt(maxf(0.20, (leg_total * 0.994) * (leg_total * 0.994) - minf(d, 0.45) * minf(d, 0.45))))
		# (the run's own knee bend, RUN_KNEE_BEND, already covers that much of it, and replaces the 2.4 cm below)
		geom_drop = lerpf(geom_drop, maxf(RUN_KNEE_BEND, need) - rb * 0.024, rc)
	if target_filter != null and rc < 1.0:
		# (motion hybrid lever 2) walking too, only feet on the ground hold the pelvis down, and a trailing foot holds
		# it from its rolled ankle (rocker_pk): the pelvis rides high over a planted leg and dips where both legs reach
		# apart (double support). That dip is the walk's bob; the placed bell (walk_vault) it replaces is gone.
		var need_w := 0.0
		for key in ["L", "R"]:
			var f: Foot = feet[key]
			if f.stepping: continue
			var pk_w := clampf(-f.toe_pitch, 0.0, ROCKER_MAX)
			var ra := rocker_ankle(pk_w)
			if f.toe_pitch > 0.0:
				# the leading foot, toe up after heel strike, stands on its heel: the ankle is up and back about it
				var ph := minf(f.toe_pitch, WALK_HEEL_STRIKE)
				ra = Vector2(rocker_heel.x * (1.0 - cos(ph)) + rocker_heel.y * sin(ph), rocker_heel.x * sin(ph) - rocker_heel.y * (1.0 - cos(ph)))
			var d_w := maxf(0.0, (trail_l if key == "L" else trail_r) - ra.x)
			need_w = maxf(need_w, base_hip - ra.y - sqrt(maxf(0.20, (leg_total * 0.994) * (leg_total * 0.994) - minf(d_w, 0.45) * minf(d_w, 0.45))))
		# (level walking only, like the roll: on stairs, steps and kerbs the swinging foot still holds the crouch)
		geom_drop = lerpf(geom_drop, maxf(0.0, need_w), (1.0 - rc) * rocker_level)
	# THE WALK'S VAULT (motion 10 r2b, see walk_vault): the footholds her hip is between along her travel, the one ahead's
	# swing read for its furthest reach, and the fall and rise between them
	var vault_d := 0.0
	var walk_k: float = (rocker_gain * (1.0 - clampf(rb * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.60, speed)) if target_filter != null else 0.0
	if vault_on and target_filter != null and walk_k * maxf(feet.L.lvl, feet.R.lvl) > 0.0 and speed > 0.05:
		var vdx := vx / speed; var vdz := vz / speed
		var s_a := INF; var s_b := -INF; var k_a := ""; var k_b := ""
		var p_a := Vector2.ZERO; var p_b := Vector2.ZERO
		for key in ["L", "R"]:
			var f: Foot = feet[key]
			# (a swinging foot's footholds: where it will land and, once she has passed it, where it left. The spot a foot
			# left ahead of her is no foothold: she will not stand over it)
			var spots: Array = [f.to, f.from] if f.stepping else [f.planted]
			for i_s in spots.size():
				var sp: Vector3 = spots[i_s]
				var sv: float = (sp.x - lp.x) * vdx + (sp.z - lp.z) * vdz
				if sv > 0.0:
					if i_s == 1: continue
					if sv < s_a: s_a = sv; k_a = key; p_a = Vector2(sp.x, sp.z)
				elif sv > s_b: s_b = sv; k_b = key; p_b = Vector2(sp.x, sp.z)
		# (the foothold behind her is the last one she passed: when the foot that stood there has landed ahead of her
		# again before she passed the other, it is still where she is coming from)
		if k_b != "": vault_bp = p_b
		elif is_finite(vault_bp.x): p_b = vault_bp; k_b = "-"
		var reach_v: float = leg_total * VAULT_REACH
		var nd0: float = maxf(0.0, base_hip - reach_v)
		for key in ["L", "R"]:
			var fa: Foot = feet[key]
			if not fa.stepping: fa.vault_t = 2.0; continue
			# the leg coming forward: what its plan asks of the hip from here to its landing, and where her hip is then
			var hipv: Vector2 = hip_l if key == "L" else hip_r
			var best := 0.0; var best_tau := 0.0; var best_at := Vector2(lp.x, lp.z)
			for i in VAULT_SCAN + 1:
				var uu: float = lerpf(fa.t, 1.0, float(i) / float(VAULT_SCAN))
				var tau: float = (uu - fa.t) * fa.dur
				var uw_s := clampf((uu - fa.h_up) / maxf(0.05, 1.0 - fa.h_lead - fa.h_up), 0.0, 1.0)
				var uh_s := uw_s * uw_s * uw_s * (uw_s * (uw_s * 6.0 - 15.0) + 10.0)
				# (her hip then, as the landing's own layout foresees it: arc_at)
				var arc_s: Array = arc_at.call(tau)
				var dxs: float = lerpf(fa.from.x, fa.to.x, uh_s) - (hipv.x + float(arc_s[1]))
				var dzs: float = lerpf(fa.from.z, fa.to.z, uh_s) - (hipv.y + float(arc_s[2]))
				# (the leg coming forward: behind her hip the foot is the trailing leg's, held by its roll and its knee)
				if dxs * vdx + dzs * vdz <= 0.0: continue
				var piv: Vector2 = heel_pivot(WALK_HEEL_STRIKE * smoothstep(0.50, 0.95, uu) * walk_lvl)
				var sl_s := sin(PI * pow(uu, 0.86))
				var d_s: float = minf(maxf(0.0, Vector2(dxs, dzs).length() + piv.x), 0.45)
				# (the sole's height over the ground her hip is over then: on a slope the foot ahead of her is on higher ground)
				var up_s: float = sl_s * sl_s * fa.height
				if ground_at != null:
					var g_h: float = ground_at.call(hipv.x + float(arc_s[1]), hipv.y + float(arc_s[2]), fa.g0)
					if is_finite(g_h) and is_finite(fa.g1): up_s += clampf(lerpf(fa.g0, fa.g1, smoothstep(0.05, 0.45, uu) if fa.g1 > fa.g0 else smoothstep(0.30, 0.90, uu)) - g_h, -0.36, 0.36)
				var nd: float = base_hip - (up_s + piv.y) - sqrt(maxf(0.04, reach_v * reach_v - d_s * d_s))
				if nd > best: best = nd; best_tau = tau; best_at = Vector2(lp.x + float(arc_s[1]), lp.z + float(arc_s[2]))
			# (past its furthest reach the swing has no more to say: what it asked there stands until it has landed and she is over it)
			if best_tau > 0.0 or fa.t < fa.vault_t:
				# (and what a swing has asked it goes on asking: a swing hurried for the foot she stands on has its landing
				# drawn back and its time cut tick by tick, each tick's reading a little less than the reach it comes to)
				fa.vault_pk = best if fa.t < fa.vault_t else maxf(fa.vault_pk, best)
				fa.vault_at = best_at
			fa.vault_t = fa.t
		# the fall and rise between two footholds (ahead pa, behind pb), lowest by `am` where her hip is at `at`
		var bell := func(pa: Vector2, pb: Vector2, am: float, at: Vector2) -> float:
			var sa: float = (pa.x - lp.x) * vdx + (pa.y - lp.z) * vdz
			var sb: float = (pb.x - lp.x) * vdx + (pb.y - lp.z) * vdz
			if sa <= 0.0 or am <= 0.0 or sa - sb < 1e-3: return 0.0
			var span: float = sa - sb
			var s_at: float = (at.x - lp.x) * vdx + (at.y - lp.z) * vdz
			# (motion 10 r2 drawn, B12 turning on the step: the pelvis 6 cm up in one tick, calf 116 mm at 5.38 s) ROOT: the
			# plan had a hole. The swing's furthest reach was read with her hip 12 mm past the foot she stood on; then
			# she turned, and along her new travel that point lay BEHIND a foothold she had still 3 mm to go to: neither
			# "falling to the lowest point ahead" nor "past the foothold, rising", so no drop at all, from the bottom
			# of the fall. The lowest point is never before the foothold the fall starts from: it is at it
			if vault_order and vault_early: s_at = maxf(s_at, sb)
			var xp: float = clampf((s_at - sb) / span, 0.0, 0.8)
			# (the fall, to the lowest point: from the foothold behind, or from sooner where the swing's furthest reach
			# comes with her hip hardly past that foothold, a late or hurried step: no steeper than VAULT_SLOPE)
			if not vault_early: xp = maxf(xp, 0.2)
			if (s_at > 0.0 or not vault_early or (vault_order and sb >= 0.0)) and -sb < xp * span + 1e-6 and (vault_early or sb < 0.0):
				var fall: float = maxf(xp * span, am * 0.5 * PI / VAULT_SLOPE) if vault_early else maxf(xp, 0.2) * span
				var sf: float = sin(0.5 * PI * clampf(1.0 - (sb + xp * span) / fall, 0.0, 1.0))
				return am * sf * sf
			if sb >= 0.0: return 0.0
			var xi: float = -sb / span
			var sh: float = cos(0.5 * PI * clampf((xi - xp) / (1.0 - xp), 0.0, 1.0))
			return am * sh * sh
		var plan := func(pr: Array) -> float:
			var v_p := 0.0
			for q in pr: v_p = maxf(v_p, bell.call(q[0], q[1], q[2], q[3]))
			return v_p
		var prm: Array = []
		var lv_g := 0.0
		for k_n in (["L", "R"] if k_a != "" else []):
			# the footholds she is between, and the step after: the swinging foot's, from the planted foot ahead of her
			var fb: Foot = feet[k_n]
			var q_a := p_a; var q_b := p_b
			if k_n != k_a:
				if not fb.stepping or feet[k_a].stepping: continue
				var sv_n: float = (fb.to.x - lp.x) * vdx + (fb.to.z - lp.z) * vdz
				if sv_n <= s_a: continue
				q_a = Vector2(fb.to.x, fb.to.z); q_b = p_a
			elif k_b == "": continue
			# (between two footholds a leg is never asked to reach further than they are apart: a short step put down
			# behind the foot she stands on leaves her 10 cm to go to it, and what that foot's own swing asked, a stride
			# ago, is not asked again. Monkey seed 2001: the pelvis 13 cm down for a tick)
			var d_cap: float = minf(q_a.distance_to(q_b), 0.45)
			var am_cap: float = base_hip - sqrt(maxf(0.04, reach_v * reach_v - d_cap * d_cap))
			# (a fall and rise is the step's that asked it: by that foot's own level, see _level_take)
			prm.append([q_a, q_b, maxf(0.0, minf(fb.vault_pk, am_cap) + VAULT_MARGIN - nd0) * fb.lvl, fb.vault_at])
			lv_g = maxf(lv_g, fb.lvl)
		if prm.is_empty(): lv_g = rocker_level
		vault_d = plan.call(prm)
		# the pelvis moves along the plan; a change of plan (a landing followed to a new spot, a swing re-timed, a
		# short step put down between the two footholds, a new reading of the furthest reach) moves the plan, never the
		# pelvis: what the change made of this tick's height is carried and eased out (as a swing's change of
		# landing is, SWING_PLAN_HL). Passing a foothold is no change: the plan is level there on both sides
		# (and no plan is a plan of no drop: turning as she strafes her hip is between no two footholds for a swing)
		vault_carry.x += plan.call(vault_prm) - vault_d
		vault_prm = prm
		# ROOT (drawn frames, B40 and B62 stopping from a walk, 6.72 / 7.02 s: the pelvis up 32 mm in one tick, both
		# knees 40-56 mm): a change eased out over the same 0.05 s whatever its size. The braking step's landing the
		# tick the other foot leaves takes the whole plan away, a 7-9 cm fall, and a critically damped ease starts at
		# (4 ln 2 / half-life)^2 times what it carries: 200 m/s2, 2-3 cm a tick. Her legs bring her hips up from a dip
		# no harder than they can push (VAULT_CARRY_ACC): the half-life is as long as that takes for the change in
		# hand (1 cm: the same 0.05 s; 7 cm: 0.13 s), kept until it has eased out. A change that lowers her (the legs'
		# reach) is taken as it was
		if carry_soft and vault_carry.x > 0.0005: vault_carry_hl = maxf(vault_carry_hl, 4.0 * log(2.0) * sqrt(vault_carry.x / VAULT_CARRY_ACC))
		else: vault_carry_hl = VAULT_CARRY_HL
		vault_carry = BM.Crit.step(vault_carry.x, vault_carry.y, 0.0, 0.0, vault_carry_hl, sdt)
		vault_d = maxf(0.0, vault_d + vault_carry.x)
		# (a walk's: a run has its flight and its own knee bend, above. Laid over a run too, B4 at 20 Hz lost a hundredth
		# of its flight, J141 24.6 % against 25)
		# (nor the steps she sets off at a run with, which are on their way to it: the pace she asks for is a run's)
		var rc_v: float = maxf(rc, smoothstep(1.52, 2.15, des_speed) * (1.0 - crouch) * (1.0 if speed < des_speed else 0.0))
		# ROOT (the same stop, B40 6.72 s, once the plan's change was eased: the pelvis up 10, 21 mm a tick and then
		# stopped by the legs' reach, a knee 33 mm): the vault's weight is the walk's, which falls as her speed crosses
		# 0.60-0.30 m/s: braking at 4 m/s2 that is 0.1 s, and the whole fall she was in (9 cm at a braking step's
		# furthest reach) was let go with it, at over 1 m/s. What a fall of the weight takes from this tick's height
		# is a change like a change of footholds: carried, and eased out as her legs lift her (VAULT_CARRY_ACC)
		var w_v: float = walk_k * (1.0 - rc_v)
		if carry_soft: vault_wcarry.x += (vault_d + nd0 * lv_g) * maxf(0.0, vault_w_last - w_v)
		vault_w_last = w_v
		vault_d = (vault_d + nd0 * lv_g) * w_v
		geom_drop = lerpf(geom_drop, 0.0, lv_g * walk_k * (1.0 - rc_v))
	else:
		vault_prm = []; vault_carry = Vector2.ZERO; vault_bp = Vector2(NAN, NAN); vault_carry_hl = VAULT_CARRY_HL
		vault_w_last = 0.0
	if vault_wcarry.x > 0.0005 and not is_air and target_filter != null:
		vault_wcarry_hl = maxf(vault_wcarry_hl, 4.0 * log(2.0) * sqrt(vault_wcarry.x / VAULT_CARRY_ACC))
		vault_wcarry = BM.Crit.step(vault_wcarry.x, vault_wcarry.y, 0.0, 0.0, vault_wcarry_hl, sdt)
		vault_d += maxf(0.0, vault_wcarry.x)
	else:
		vault_wcarry = Vector2.ZERO; vault_wcarry_hl = VAULT_CARRY_HL
	vault_y = -vault_d
	com_drop_last = geom_drop + vault_d
	var walk_vault := (1.0 - rb) * swing_bell * 0.011 * move_w * ((1.0 - rocker_level) if target_filter != null else 1.0)
	var target_com := jump_offset if is_air else (walk_vault - rb * 0.024 - crouch * 0.225 - braking * 0.014 - anticip_dip - geom_drop)
	var g: float = config.gravity
	if not is_air: _jo_prev = NAN; _jo_max = 0.0
	if is_air:
		run_ref.x = NAN
		land_acap = INF     # (a landing not yet taken up when she leaves the ground again is over)
		if target_filter != null:
			# FIX (reflex B94, a 1.3 m drop): the height state chased the jump offset at 24/s, so falling at 5 m/s it hung
			# 20 cm above her arc and the landing tick pulled it down at 8 m/s against her eye; it now carries the
			# arc's own step down and the chase only takes up what is left. Only on a long drop (once she has been
			# 85 cm above the ground this flight, in full from 1.05 m): jumps and short step-offs keep the lag they were
			# tuned with (carried there too, the landing kicked the knees 16 m/s at 120 Hz, B7 and B38)
			var jstep: float = 0.0 if is_nan(_jo_prev) else jump_offset - _jo_prev
			_jo_max = maxf(_jo_max, jump_offset)
			var drop_w: float = smoothstep(0.85, 1.05, _jo_max)
			if jstep < 0.0: com_y += jstep * drop_w * 0.55     # (not quite half: the rest of the lag is the cushion the landing was tuned on; at 0.75 and up the knees kicked at 120 Hz)
			com_y = lerpf(com_y, jump_offset, BM.expk(24.0, sdt))
			_jo_prev = jump_offset
		else:
			com_y = lerpf(com_y, jump_offset, BM.expk(24.0, sdt))
		com_vel_y = jump_vel_y
	elif grounded_feet > 0 or ((rc > 0.0 or target_filter != null) and j.landRecovery > 0.3):
		# (running, with both feet up while a jump's landing is still being taken up, that is a shuffle of the feet
		# under a body the legs are carrying, not a flight: left to fall, she sank to the bottom of the crouch)
		# ROOT (soft landing, B94 at 20/30 Hz): walking too. Landing off a 1.3 m ledge the feet re-step at once; with
		# both in the air she fell on through the landing at g and hit the bottom of the crouch (-0.275) at 5 m/s, a
		# thud held there 0.2 s, while at 60 Hz the same landing was taken up in 7 cm
		var k_leg := lerpf(102.0, 128.0, rb)
		var c_leg := lerpf(24.0, 22.0, rb)
		var grf := (target_com - com_y) * k_leg - com_vel_y * c_leg + g
		var capped := false
		if land_dip > 0.0:
			# (measured from where the height state is: it may still be up to 20 cm above the ground, lagging the fall.
			# That lag is taken up in the same steady descent, not cut off by the clamp below in one tick)
			land_acap = com_vel_y * com_vel_y / (2.0 * maxf(0.03, com_y + land_dip)) if com_vel_y < 0.0 else INF
			land_dip = 0.0
		if com_vel_y < 0.0 and land_acap < INF:
			grf = g + land_acap     # (soft landing, see land_acap: the legs give at a steady force until she has stopped)
			capped = true
		elif com_vel_y >= 0.0: land_acap = INF     # (once stopped she rises on the spring)
		var vy := com_vel_y + (grf - g) * sdt
		# (a steady deceleration is stepped exactly, so the depth she sinks to is the same at 20 and 120 Hz)
		var cy := com_y + (0.5 * (com_vel_y + minf(vy, 0.0)) * minf(1.0, -com_vel_y / maxf(1e-4, vy - com_vel_y)) * sdt if capped else vy * sdt)
		var dn := INF
		for key in ["L", "R"]:
			if not feet[key].stepping: dn = minf(dn, feet[key].down_t)
		dn += sdt     # (a foot that came down this tick has been down for the tick)
		if rc > 0.0 and dn < st_run + 0.5 * sdt:
			# running, the stance leg is a spring whose half period is the stance time: she comes down on it at the
			# flight's landing speed, is lowest at mid-stance and leaves it at the same speed upwards, so the bounce is
			# the one that flight time and stance time imply (dip = g x flight x stance / 2 pi; the walking leg,
			# critically damped, swallowed it). She is brought onto that path by an exact critically damped step, so a
			# landing from a longer or shorter flight eases onto it, at any tick rate
			var w_run := PI / st_run
			var dip := g * fl_run * st_run / TAU
			var ph := PI * minf(dn / st_run, 1.0)
			var ref := Vector2(target_com - dip * sin(ph), -dip * w_run * cos(ph))
			if is_nan(run_ref.x):
				var ph0 := PI * clampf((dn - sdt) / st_run, 0.0, 1.0)
				run_ref = Vector2(target_com - dip * sin(ph0), -dip * w_run * cos(ph0))
			var e0 := com_y - run_ref.x
			var j1 := (com_vel_y - run_ref.y) + RUN_TRACK * e0
			var dec := exp(-RUN_TRACK * sdt)
			vy = lerpf(vy, ref.y + (com_vel_y - run_ref.y - j1 * RUN_TRACK * sdt) * dec, rc)
			cy = lerpf(cy, ref.x + (e0 + j1 * sdt) * dec, rc)
			run_ref = ref
		else:
			run_ref.x = NAN
		com_vel_y = vy
		com_y = clampf(cy, -0.275, INF if capped else 0.024)
	else:
		run_ref.x = NAN
		com_vel_y -= g * sdt
		com_y = clampf(com_y + com_vel_y * sdt, -0.275, 0.038)

	var sway_amp := lerpf(0.018, 0.014, rb)
	var air_side := 0.0
	if is_air:
		air_side = (signf(j.launchVelRight if j.launchVelRight != 0.0 else 1.0) * 0.022) if j.style == "side_hop" else (-j.leadSide * 0.010 * air_apex)
	var com_lat_goal := air_side if is_air else (stance * sway_amp * (0.25 + 0.75 * swing_bell) * move_w)
	var com_lat: float = com_shift_lat_spring.step(com_lat_goal, 0.18, sdt)
	# (running, the pelvis follows the bounce closely: at the walk's half-life it lagged a third of a stance behind it;
	# not while a jump's landing is being taken up, which the slower spring spreads over several ticks)
	var pelvis_off: Vector3 = pelvis_offset_spring.step(Vector3(com_lat, com_y, 0.0), 0.055 if is_air else lerpf(0.095, 0.028, rc * (1.0 - clampf(j.landRecovery, 0.0, 1.0))), sdt)
	# (the vault is what her legs ask below standing height: a pelvis already down by as much, crouched or taking up a
	# landing, has given it. Crouched 22 cm and stepping, the fall was laid on top, and went as she jumped: monkey seed 2001 J5)
	vault_y = minf(0.0, vault_y + maxf(0.0, -pelvis_off.y))
	pelvis_off.y += vault_y
	var air_proll := clampf(j.leadSide * (0.048 * air_apex + 0.025 * air_launch) + j.varTwist * 0.018 * air_apex, -0.09, 0.09) if is_air else 0.0
	var list_goal := air_proll if is_air else (-stance * lerpf(0.040, 0.052, rb) * move_w * swing_bell)
	var kp_rate := gait_w / gait_T
	# ARM SWING WITH HER SPEED (motion 10 r2, critique F7: "arms pinned at the hips", worse on the real body). ROOT: the
	# walk's key poses are people's at ONE speed (CMU walks, speed_fr 0.23-0.40, mean 0.33: a stroll) and were played
	# at every walking speed. Her full walk is speed_fr 0.53 (1.38 m/s on a 0.7 m leg), a brisk walk, with a stroll's
	# arms: the upper arm swinging 13 deg in all, the wrist never behind the hip. People's arm swing and the turn of
	# the pelvis and chest grow with the stride (about in proportion to speed over this range): the swing about the
	# mean is scaled by her speed over the measured walk's. At and under the measured speed it is the measured walk
	# (J70's bands are taken there)
	var kp_amp := 1.0
	if key_amp:
		var leg_k: float = config.hipHeightStand - config.ankleHeight
		kp_amp = clampf(speed / sqrt(config.gravity * leg_k) / float(GKP.KEYS.walk.speed_fr), 1.0, KEY_AMP_MAX)
	key_amp_s = lerpf(key_amp_s, kp_amp, BM.expk(4.0, sdt))
	kp_amp = key_amp_s
	var kp_list := gait_key("list", gait_p, rb)
	list_goal = lerpf(list_goal, deg_to_rad(kp_list.x), gait_w)     # (lever 3) right hip up +, as pelvisRoll
	var pelvis_roll: float = pelvis_roll_spring.track(list_goal, deg_to_rad(kp_list.y) * kp_rate, 0.14 if is_air else 0.19, sdt)

	var land_rec: float = j.landRecovery
	var land_env := sin(clampf(land_rec, 0.0, 1.0) * PI * 0.75)
	var anticip_lean := 0.0 if is_air else jump_anticip * 0.135
	var land_lean: float = 0.0 if is_air else land_env * j.landImpact * 0.115
	var air_lean := 0.0
	if is_air:
		if j.style == "shore_dive":
			air_lean = lerpf(0.32, 0.48, smoothstep(0.0, 0.45, j.airTime))
		elif j.style == "back_hop":
			air_lean = lerpf(0.05, 0.14, air_apex) + air_desc * 0.06
		elif j.style in ["broad_bound", "hurdle_vault", "stride_leap", "skip_bound"]:
			air_lean = lerpf(0.08, 0.18, air_apex) * j.varSplit - air_launch * 0.03 + air_desc * 0.05
		else:
			air_lean = -air_launch * 0.065 + (0.11 if j.style == "standing_tuck" else 0.045) * air_apex + air_desc * 0.085
	var max_lean := 0.56 if (is_air and j.style == "shore_dive") else 0.36
	# (motion 10 r2) the trunk leans into the acceleration her LEGS give her (ACC_LEAN): what the motor's velocity does
	# in the air, as she lands or against a wall is not that (the measured acceleration spikes to its 18 m/s^2 clamp
	# there: half a radian of lean in a tick, the arms thrown round with it, B94's landing), so there, and for
	# anything past what legs give, it is the old small term
	var a_legs := clampf(a_fwd, -ACC_LEAN_AMAX, ACC_LEAN_AMAX)
	# (speeding up, the lean forward is the start of a RUN: setting off at a walk she is at her pace within a step and
	# a half and the trunk stays as it walks. Leaning 8 deg into every walk's first step also moved each case's step
	# phase, and B94's landing off the ledge came out on its arm-frame flip: tests/check_drawn.py D2, 117 deg against
	# a recorded 56; that flip is the landing's own debt and depends on the phase she arrives with)
	if a_legs > 0.0: a_legs *= smoothstep(ACC_LEAN_RUN.x, ACC_LEAN_RUN.y, des_speed)
	var acc_w: float = (0.0 if (is_air or target_filter == null) else 1.0 - clampf(land_rec * 2.0, 0.0, 1.0))
	var acc_lean_t: float = lerpf(a_fwd * 0.006, a_legs * acc_lean, acc_w)
	var tgt_lean_fwd := clampf(v_fwd * lerpf(0.032, 0.088, rb) + rb * 0.058 + crouch * 0.17 - braking * 0.10 + anticip_lean + land_lean + air_lean + acc_lean_t - ship_pitch * 0.34, -0.16, max_lean)
	var air_bank := 0.0
	if is_air:
		air_bank = clampf(-j.launchVelRight * 0.055, -0.14, 0.14) if j.style == "side_hop" else clampf(-j.leadSide * 0.034 * air_apex + j.varTwist * 0.024 * air_apex, -0.11, 0.11)
	var gait_sway := -stance * lerpf(0.016, 0.024, rb) * move_w * swing_bell
	var tgt_lean_lat := clampf((air_bank if is_air else gait_sway) - v_right * 0.024 - a_right * 0.006 - yaw_rate * speed * 0.020 - ship_roll * 0.40, -0.16, 0.16)
	var ffl: float = (feet.L.cur.x - lp.x) * fwd_x + (feet.L.cur.z - lp.z) * fwd_z
	var ffr: float = (feet.R.cur.x - lp.x) * fwd_x + (feet.R.cur.z - lp.z) * fwd_z
	var stride_diff := clampf(ffl - ffr, -0.64, 0.64)
	var air_twist := 0.0
	if is_air:
		air_twist = -j.leadSide * (0.11 if j.style in ["standing_skip", "hurdle_vault"] else 0.06) * air_apex + j.varTwist * 0.055 * air_apex
	var tgt_pyaw := clampf(stride_diff * lerpf(0.20, 0.25, rb) + (-air_twist * 0.65 if is_air else 0.0), -0.22, 0.22)
	var tgt_twist := clampf(-stride_diff * lerpf(0.24, 0.33, rb) + air_twist + yaw_rate * 0.038, -0.28, 0.28)
	# (critique: the run's shoulder counter-rotation didn't read) the chest turns further against the hips when running
	if target_filter != null:     # (the non-Thalassa rig sets it)
		tgt_twist = clampf(-stride_diff * lerpf(0.26, 0.46, rb) + air_twist + yaw_rate * 0.038, -0.30, 0.30)
	# (lever 3) people's pelvis and chest yaw: right hip / shoulder back + is a turn to her right (yaw -)
	var kp_pyaw := gait_key("pyaw", gait_p, rb, kp_amp)
	var kp_cyaw := gait_key("cyaw", gait_p, rb, kp_amp)
	tgt_pyaw = lerpf(tgt_pyaw, -deg_to_rad(kp_pyaw.x), gait_w)
	tgt_twist = lerpf(tgt_twist, -deg_to_rad(kp_cyaw.x) + yaw_rate * 0.038, gait_w)
	var pelvis_yaw: float = pelvis_yaw_spring.track(tgt_pyaw, -deg_to_rad(kp_pyaw.y) * kp_rate, 0.14 if is_air else 0.19, sdt)
	var spine_lean_fwd: float = spine_lean_fwd_spring.step(tgt_lean_fwd, 0.13 if is_air else 0.20, sdt)
	var spine_lean_lat: float = spine_lean_lat_spring.step(tgt_lean_lat, 0.15 if is_air else 0.20, sdt)
	var spine_twist: float = spine_twist_spring.track(tgt_twist, -deg_to_rad(kp_cyaw.y) * kp_rate, 0.14 if is_air else 0.19, sdt)

	var swing_mag := lerpf(0.29 * (0.16 + 0.84 * move_w), 0.48, rb)
	var arm_fwd_l := clampf(-stride_diff * swing_mag - a_fwd * 0.003, -0.23, 0.27)
	var arm_fwd_r := clampf(stride_diff * swing_mag - a_fwd * 0.003, -0.23, 0.27)
	var cross_l := maxf(0.0, arm_fwd_l) * lerpf(0.08, 0.18, rb)
	var cross_r := -maxf(0.0, arm_fwd_r) * lerpf(0.08, 0.18, rb)
	var lw_l := maxf(0.0, arm_fwd_l) * 0.15 + absf(arm_fwd_l) * 0.04
	var lw_r := maxf(0.0, arm_fwd_r) * 0.15 + absf(arm_fwd_r) * 0.04
	var lr_l := 0.12 + maxf(0.0, arm_fwd_l) * 0.32
	var lr_r := 0.12 + maxf(0.0, arm_fwd_r) * 0.32

	var air_arm := func(side: float) -> Vector3:
		if not is_air:
			var asym := 1.15 if side == -j.landLeadSide else 0.88
			var land_lat: float = side * land_env * j.landImpact * 0.072 * asym
			var land_lift: float = -land_env * j.landImpact * 0.048 + (0.025 * land_rec if land_rec > 0.55 else 0.0)
			var land_fwd: float = land_env * j.landImpact * (0.055 if side == -j.landLeadSide else -0.025)
			return Vector3(side * jump_anticip * 0.038 + land_lat + side * crouch * 0.032,
				-jump_anticip * 0.045 + land_lift + crouch * 0.045,
				-jump_anticip * 0.185 + land_fwd + crouch * 0.08)
		var opp: bool = side == -j.leadSide
		var asym_arm := 1.0 if opp else -1.0
		var va: float = j.varArm
		if j.style == "shore_dive":
			return Vector3(side * 0.045, 0.36 + air_launch * 0.08, 0.34 + air_desc * 0.06)
		var dfl := air_desc * 0.135 * va
		var dflat := air_desc * 0.072 * va
		var drift := air_drift * 0.018 * asym_arm
		if j.style in ["broad_bound", "hurdle_vault", "stride_leap", "skip_bound"]:
			var drive := 1.0 if j.style in ["broad_bound", "hurdle_vault"] else 0.80
			var lift: float = (0.25 if opp else 0.14) * drive * va + air_launch * 0.06 + dfl + drift
			var fw: float = (0.22 if opp else -0.10) * drive * j.varSplit * (1.0 - air_desc * 0.45) + air_desc * 0.07
			return Vector3(side * ((0.065 if opp else 0.135) * va + dflat), lift, fw)
		if j.style == "side_hop":
			var sdir := 1.0 if j.launchVelRight >= 0.0 else -1.0
			var counter := side == -sdir
			return Vector3(side * ((0.18 if counter else 0.09) * va + dflat), (0.24 if counter else 0.13) * va + dfl, (0.08 if counter else 0.03) + drift)
		if j.style == "back_hop":
			return Vector3(side * (0.12 * va + dflat), (0.18 if opp else 0.14) * va + dfl, 0.16 + (0.05 if opp else -0.02))
		var tk: bool = j.style == "standing_tuck"
		var sk: bool = j.style == "standing_skip"
		var base_lift: float = (0.24 if tk else (0.22 if sk else 0.17)) * va
		var asym_lift := (0.075 if sk else 0.042) if opp else -0.025
		var lift2: float = base_lift + asym_lift + air_launch * 0.06 + dfl + drift
		var lat2: float = side * ((0.145 if tk else 0.105) * va + (-0.015 if opp else 0.028) + dflat)
		var fw2: float = ((0.16 if opp else -0.07) if sk else (0.10 if opp else 0.02)) * j.varSplit + air_launch * 0.04
		return Vector3(lat2, lift2, fw2)

	var off_l: Vector3 = air_arm.call(-1.0)
	var off_r: Vector3 = air_arm.call(1.0)
	var gas := 0.22 if is_air else 1.0
	var tgt_l := Vector3(-0.010 + cross_l * gas - absf(spine_lean_lat) * 0.04 + off_l.x, lerpf(lw_l, lr_l, rb) * gas + off_l.y, arm_fwd_l * gas + off_l.z)
	var tgt_r := Vector3(0.010 + cross_r * gas + absf(spine_lean_lat) * 0.04 + off_r.x, lerpf(lw_r, lr_r, rb) * gas + off_r.y, arm_fwd_r * gas + off_r.z)
	var arm_hl := 0.115 if is_air else (0.065 if jump_anticip > 0.05 else (0.11 if land_rec > 0.1 else lerpf(0.20, 0.13, rb)))
	var ff_l := Vector3.ZERO
	var ff_r := Vector3.ZERO
	if target_filter != null:     # (motion hybrid lever 1) feed-forward the swing's own velocity
		if _arm_tgt_prev[0] != null and is_air == _arm_air_prev:
			# only a travelling gait's swing is fed forward: shuffling in place (pushing on a wall, settling) makes the
			# feet twitch, and the arms are not meant to copy that (stress B15: hand jitter)
			var gw := smoothstep(0.15, 0.45, speed) * arm_ff_gain
			ff_l = (tgt_l - _arm_tgt_prev[0]) / sdt * gw
			ff_r = (tgt_r - _arm_tgt_prev[1]) / sdt * gw
			if ff_l.length() > ARM_FF_VMAX: ff_l = Vector3.ZERO
			if ff_r.length() > ARM_FF_VMAX: ff_r = Vector3.ZERO
		_arm_tgt_prev = [tgt_l, tgt_r]
		_arm_air_prev = is_air
	var arm_swing_l: Vector3 = arm_swing_spring_l.track(tgt_l, ff_l, arm_hl, sdt) if target_filter != null else arm_swing_spring_l.step(tgt_l, arm_hl, sdt)
	var arm_swing_r: Vector3 = arm_swing_spring_r.track(tgt_r, ff_r, arm_hl, sdt) if target_filter != null else arm_swing_spring_r.step(tgt_r, arm_hl, sdt)
	var tgt_flare: float = clampf(0.18 + air_apex * 0.14 + air_desc * 0.16, 0.0, 0.45) if is_air else land_env * j.landImpact * 0.16
	var tgt_wl: float
	var tgt_wr: float
	if is_air:
		tgt_wl = clampf(-jump_vel_y * 0.095 + (0.06 if j.leadSide > 0 else -0.04) * air_apex, -0.28, 0.28)
		tgt_wr = clampf(-jump_vel_y * 0.095 + (0.06 if j.leadSide < 0 else -0.04) * air_apex, -0.28, 0.28)
	else:
		tgt_wl = -jump_anticip * 0.12 - land_env * j.landImpact * 0.16
		tgt_wr = tgt_wl
	var tgt_dip: float
	if is_air:
		tgt_dip = -0.18 if j.style == "shore_dive" else clampf(air_launch * 0.075 - air_desc * 0.115, -0.14, 0.09)
	else:
		tgt_dip = -land_env * j.landImpact * 0.065
	j.elbowFlare = lerpf(j.elbowFlare, tgt_flare, BM.expk(10.0, sdt))
	j.wristLagL = lerpf(j.wristLagL, tgt_wl, BM.expk(10.5, sdt))
	j.wristLagR = lerpf(j.wristLagR, tgt_wr, BM.expk(10.5, sdt))
	j.headLookDip = lerpf(j.headLookDip, tgt_dip, BM.expk(8.5, sdt))

	for key in ["L", "R"]:
		var fv: Foot = feet[key]
		fv.vel = (fv.cur - fv.was) / maxf(sdt, 1e-4)
		fv.was = fv.cur
	var fl_: Foot = feet.L
	var fr_: Foot = feet.R
	return {
		"gaitMode": gait, "runBlend": rb, "runGait": rc, "speed": speed, "speedNorm": speed_norm, "vFwd": v_fwd, "vRight": v_right,
		"trajectory": traj,
		"footL": {"pos": fl_.cur, "yaw": fl_.yaw, "stepping": fl_.stepping, "t": fl_.t, "toePitch": fl_.toe_pitch, "heelKick": fl_.heel_kick, "from": fl_.from, "to": fl_.to, "dur": fl_.dur},
		"footR": {"pos": fr_.cur, "yaw": fr_.yaw, "stepping": fr_.stepping, "t": fr_.t, "toePitch": fr_.toe_pitch, "heelKick": fr_.heel_kick, "from": fr_.from, "to": fr_.to, "dur": fr_.dur},
		"pelvisOffset": pelvis_off, "pelvisYaw": pelvis_yaw, "pelvisRoll": pelvis_roll,
		"spineLeanFwd": spine_lean_fwd, "spineLeanLat": spine_lean_lat, "spineTwist": spine_twist,
		"armSwingL": arm_swing_l, "armSwingR": arm_swing_r,
		"gaitKey": {"w": gait_w, "p": gait_p,
			"elbow": Vector2(deg_to_rad(gait_key("elbowL", gait_p, rb, kp_amp).x), deg_to_rad(gait_key("elbowL", fposmod(gait_p + 0.5, 1.0), rb, kp_amp).x)),
			"shoulder": Vector2(deg_to_rad(gait_key("shoulderL", gait_p, rb, kp_amp).x), deg_to_rad(gait_key("shoulderL", fposmod(gait_p + 0.5, 1.0), rb, kp_amp).x))},     # (motion hybrid lever 3)
		"armDrive": {"diff": stride_diff, "mag": swing_mag, "gas": gas, "fwd": Vector3(fwd_x, 0.0, fwd_z), "gw": smoothstep(0.15, 0.45, speed)},     # (motion hybrid lever 1)
		"comY": com_y, "comVelY": com_vel_y,
		"stepCount": step_count, "stumbleEnergy": stumble_energy,
		"jump": {"isAirborne": is_air, "style": j.style, "leadSide": j.leadSide, "airTime": _r3(j.airTime),
			"airBlend": _r3(j.airBlend), "groundFootBlend": _r3(j.groundFootBlend), "landRecovery": _r3(j.landRecovery),
			"elbowFlare": _r3(j.elbowFlare), "wristLagL": _r3(j.wristLagL), "wristLagR": _r3(j.wristLagR),
			"headLookDip": _r3(j.headLookDip), "count": j.count},
	}

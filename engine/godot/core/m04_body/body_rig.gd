## M04 Body, core 0.1.0: GDScript port of Thalassa v20.19 core/ik-rig.js DiverBodyRig (free swim, shore walk/wade
## and the swim <-> walk blend from core/ik-poses-world.js). 1.38 m girl, NASA neutral-body-posture springs, soft
## joint limits, breaststroke + flutter kick, foot placement on land, anatomical head, no-clip limbs.
## Differences from the JS (each written down):
## - the brain is the ported character-brain.js (character_brain.gd); thalassa_exact runs swap in quiet_brain.gd, the
##   stand-in the golden body trace was recorded with, so the rig port stays checked on its own;
## - HairBobPhysics is not ported: the minimal mannequin has no hair (its bob meshes are 1 mm placeholders);
## - buildUE5SkeletonPose is not ported (only the .glb skinning used it);
## - cockpit / deck / helm / mantle / ride poses come with their modules.
## env Callables: floor_height(x, z) -> float (-INF none), floor_normal(x, z) -> Vector3,
##   nearest_surface(p, r, filter = null) -> {dist, normal, point} or {} (filter(p: Vector3, n: Vector3) -> bool)
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const PhysicsControl := preload("res://core/m04_body/physics_control.gd")
const FootPlacer := preload("res://core/m04_body/foot_placer.gd")
const QuietBrain := preload("res://core/m04_body/quiet_brain.gd")
const CharacterBrain := preload("res://core/m04_body/character_brain.gd")

## true = reproduce Thalassa v20.19 exactly, bugs included (the golden test sets it). false = with the fixes the body
## stress test (tests/test_body_stress.gd) forced; each one is marked FIX and listed in CHANGELOG.md.
var thalassa_exact := false:
	set(v):
		thalassa_exact = v
		brain = QuietBrain.new() if v else CharacterBrain.new()
		BodyLengths.apply(self, v)     # (Route A lever 1) the golden traces run on Thalassa's body
var ground_follow := NAN
var _ground_follow_v := 0.0     # m/s: its speed (the follow is critically damped: solve_walk_wade)
var _ground_slope := 0.0        # m/s: the floor's rise under her on a slope (m02 slope_rate)
var _ground_floor_was := NAN    # m: the floor under her last step
var noclip_off := {}
var _step_dt := 1.0 / 60.0
const NOCLIP_RATE := 3.0
const MAX_STEP := 1.0 / 55.0     # longest rig step; a longer frame is caught up in sub-steps (30 Hz runs as two 60 Hz steps)
const SWIM_ANKLE_RATE := 6.0
var swim_ankle_rel := {}
var leg_out_prev := {}      # per side: last tick's swimming ankle against the hip (the no-jerk cap)
var swim_fold_hang := {}    # per side: the fold goes to the hang (legs down under her) instead of the trim (beside rock)
var fold_hang_stale_fault := false   # planted fault (tests --fault foldstale): a leg's fold keeps the hang chosen in an earlier swim all through the walk (J138 on B17 at 120 Hz)
var swim_fold := {}         # per side: how far each leg is folded toward trim to keep the foot out of the sand
var pelv_yaw_off := 0.0     # pelvis held back by a planted foot's hip rotation range (fast turns)
var support_dg := 0.0     # pelvis ground from the feet's support minus the floor under her centre (stairs)
var pelvis_yield := 0.0     # how far the pelvis is lowered so a planted foot stays reachable
var yield_carry := 0.0      # the part of the yield's need that appeared in one tick (a landing), still to be taken
var yield_air := false      # she was in the air, last tick
var yield_ground := NAN     # (SWING PLAN) the body's ground when the yield was last set
var pivot_off := {"L": Vector3.ZERO, "R": Vector3.ZERO}     # the pivot offset the foot has now (planted, or what is left of it in a swing or in the air)
var pivot_carry := {"L": Vector3.ZERO, "R": Vector3.ZERO}     # the planted foot's last pivot offset, faded through lift-off
var last_ank := {"L": NAN, "R": NAN}
var knee_lead0 := {"L": 0.0, "R": 0.0}     # (SWING PLAN) the knee's share of the leg's line (_knee_lead) when the foot last stood
var hip_ext_prev := {"L": NAN, "R": NAN}     # the leg's hip-extension limit last tick (rate limited)
const HIP_EXT_RATE := 150.0     # deg/s
var last_stepping := {"L": false, "R": false}
## ROOT (SUPPORT, stance foot dragged 3-8 cm in fast turns: B12, B37 turning round at 2-3.5 rad/s): the range in which a
## planted foot ASKS for its next step was the range at which the solver DRAGS it. Thalassa's 6 deg of hip adduction is a
## swinging leg's (it keeps the legs from crossing in the air) and stood for the stance leg too: turning over a foot
## planted 30 cm ahead, the pelvis swings that foot 10-20 cm across its midline within one swing of the other leg (a
## spin turn: people's stance hip adducts 25-30 deg and the foot stays where it is), and walking has no flight, so the
## foot cannot lift until the other is down. Asked at 6 deg (the box, the look ahead), it was dragged from 6 deg on.
## A planted leg's hip adducts to ADD_STANCE; the asking range is what it was. Eased per foot, never switched.
const ADD_SWING := 6.0       # deg
const ADD_STANCE := 24.0     # deg
const ADD_RATE := 150.0      # deg/s (as HIP_EXT_RATE)
const SWING_PASS := 0.09     # m between the two ankles as the swing passes (two shins and 2 cm)
var add_lim := {"L": ADD_SWING, "R": ADD_SWING}
var rest_inertia := true     # tests: false reads the arm's rest from this tick's speed (stress --fault armstop)
var _rest_w := NAN
var lift_far_fault := false        # tests: the wading blend lifts a sole off the ground by its ankle's target, reached or not (stress --fault liftfar)
var blend_plane_fault := false     # tests: the wading blend's feet stand on one level plane under her centre (stress --fault blendplane)
var ext_hold := {"L": 0.0, "R": 0.0}     # (motion hybrid lever 2) level-ground weight of the walking hip-extension hold
var swing_soft := {"L": 0.0, "R": 0.0}     # running: extra soft-reach margin of a swinging leg (see shore_leg)
var plant_off := {"L": Vector2.ZERO, "R": Vector2.ZERO}     # where the contact touched down, against where the plant puts it
var plant_pt := {}     # (thick boots) which contact a planted foot stood on last tick, and where both were (xz)
var pivot_tp := {"L": 0.0, "R": 0.0}     # the pitch the planted foot had when pivot_carry was taken
var pitch_short := {"L": 0.0, "R": 0.0}     # rad: how far short of the pitch asked (toe up) the ankle's own range left the drawn foot, last solve (see _swing_pivot)
var pitch_drawn := true      # tests: false, a swinging foot's ankle sits where the PLANNED pitch about its heel would put it, drawn or not (stress --fault heelghost)
func _drawn_pitch(tp: float, rb: float) -> float:
	## the pitch a planted foot is drawn with for the placer's toe pitch tp (shore_leg boot_fwd: the placer's angle on
	## level walking ground, the old tan-capped pitch elsewhere)
	var w: float = world_foot_placer.rocker_w() * (1.0 - clampf(rb * 2.0, 0.0, 1.0))
	return lerpf(atan(clampf(tp, -0.62, 0.32)), clampf(tp, -FootPlacer.ROCKER_MAX, FootPlacer.WALK_HEEL_STRIKE), w)
func _pivot_off(tp: float) -> Vector2:
	## where the ankle is (forward, up) from its flat stand when the foot is pitched tp about its contact: about the ball
	## heel up (tp < 0), about the heel toe up (the sole points the planted pivot holds, heel_l / ball_l)
	var bly := 0.11 + fd_ball; var slz := 0.048 + fd_ank; var hlb := 0.026 + fd_heel     # (lever 3a: this foot's plate)
	if tp < 0.0: slz -= fd_sole      # (heel up it turns about the toe joint)
	if tp < 0.0: return Vector2(bly * (1.0 - cos(tp)) - slz * sin(tp), -bly * sin(tp) - slz * (1.0 - cos(tp)))
	return Vector2(hlb * (cos(tp) - 1.0) - slz * sin(tp), hlb * sin(tp) - slz * (1.0 - cos(tp)))
func _swing_pivot(foot_k: String, t: float, tp: float, sfw: Vector3, roll_w: float) -> Vector3:
	## where a swinging foot's ankle is drawn from the swing plan's spot (the plan is the ball's path, the flat foot's
	## ankle spot): what is left of the planted pivot offset (faded over the swing's first third) and, walking on level
	## ground, where the foot's pitch about its ball puts the ankle. One rule for the drawn ankle (shore_leg) and for
	## the leg the plan is made with (the swing's hold)
	var fade_c: float = 1.0 - smoothstep(0.0, 0.35, t)
	var adj: Vector3 = pivot_carry[foot_k] * fade_c
	if roll_w > 0.0:
		# ROOT (drawn frames, the measured body's B4: walking backwards out of a stop, the landing foot's ball 36 mm and
		# its ankle 44 mm in the touch-down tick, the knee 82): the offset was for the pitch the placer PLANS, and the
		# plan lands every level step on its heel, toes 24 deg up. People walking backwards reach the foot back and
		# come down on the ball, the heel after it; and so does she, by her ankle's own range: with the shank leaning
		# back 40 deg from a foot behind her hip the plan asks the ankle to bend up 64 deg, it stops at its limit
		# (0.48 rad), and the foot is drawn 12 deg heel UP. The swing's ankle was still set back for a foot standing
		# on its heel; the tick it landed, the planted pivot (which reads the drawn foot) found the ball down and put
		# it on the flat stand's spot. The ankle sits where the pitch the foot is DRAWN with puts it: the pitch asked,
		# less what the ankle left it short of (pitch_short, measured on the solved leg in shore_leg)
		var o_now: Vector2 = _pivot_off(clampf(tp, -FootPlacer.ROCKER_MAX, FootPlacer.WALK_HEEL_STRIKE) - (float(pitch_short[foot_k]) if pitch_drawn else 0.0))
		var o_was: Vector2 = _pivot_off(pivot_tp[foot_k]) * fade_c
		adj += (Vector3(sfw.x, 0, sfw.z) * (o_now.x - o_was.x) + Vector3.UP * (o_now.y - o_was.y)) * roll_w
	return adj
const FOOT_SETTLE_S := 0.04     # s: a foot that touched down on its edge settles onto the ground under it over this
var air_fold := true        # tests: false, a leg folded behind her loses the room its fold needs the tick she leaves the ground (stress --fault airfold)
var land_settle := true     # tests: false, it lies flat the tick it lands (stress --fault landflat)
var touch_y := {"L": NAN, "R": NAN}          # the sole's height in the swing's last tick
var foot_settle := {"L": 0.0, "R": 0.0}      # m: how far over its ground the landed foot still is
const AIR_PIVOT_S := 0.05     # s: the planted pivot offset a foot left the ground with dies away over this in the air
var air_pivot := true     # tests: false, a foot in the air is held for its flat spot, not for the ankle drawn (stress --fault airpivot)
var plant_fresh := {"L": true, "R": true}
var pitch_walk := true     # tests: false, the walk pose's pitch moves the ankle while the change of mode draws her legs (stress --fault pitchmode)
var pitch_short_w := 1.0
const PITCH_SHORT_IN := 0.15     # s
const PITCH_SHORT_MIN := 0.01     # rad: under this the foot is drawn as asked (the ankle's small yaw and roll stops turn a pitch by less)
const SWIM_SOLE_CLEAR := 0.015
const SWIM_WALL_CLEAR := 0.22    # swimming: the legs start tucking away from a rock face this far off it (foot half-width 3.5 cm,
                                 # the rest is anticipation: the fold eases in over ~0.2 s while she turns, never snaps)
const SWIM_PELV_OWN := 0.18    # m: (lever 5 r3) the hips' guard over the sand where the motor plans her height over it (m02 floor_own; otherwise 0.28)
const LEG_MAX_REL := 8.0        # m/s: the swimming ankle against the hip, at most (the sprint kick peaks ~6.5)
const SWIM_FOLD_W_WALL := 13.0   # rad/s: the fold away from a rock face (the sand's 40 follows a sinking body; a wall is foreseen)   # swimming: sole plate kept this far above the floor
const SWIM_KNEE_CLEAR := 0.07    # and the knee joint centre (the knee cap's radius plus a little)
const SWIM_FOLD_W_IN := 40.0    # swimming leg fold spring, rad/s: folding away from the sand
const SWIM_FOLD_W_OUT := 7.0    # and unfolding again
## rad: how far the pelvis turns from a planted foot's heading, towards it (the hip's internal rotation, 0.20) and away
## (external, 0.48), each with the 0.08 rad the ankle takes: the pelvis hold (pelv_yaw_off) and the placer's landing plan
const PELV_YAW_INT := 0.20 + 0.08
const PELV_YAW_EXT := 0.48 + 0.08
const FOOT_R := 0.035       # foot half-width used for wall clearance
## The sole plate's heel, ball-centre and toe ends plus its four corners in the foot frame (the mannequin's sole box:
## centre (0, 0.058, -0.046), 0.056 x 0.168), 4 mm above its underside: what the toe lift keeps out of the ground.
const SOLE_PTS := [Vector3(0, -0.026, -0.048), Vector3(0, 0.058, -0.048), Vector3(0, 0.142, -0.048),
	Vector3(0.028, -0.026, -0.048), Vector3(-0.028, -0.026, -0.048), Vector3(0.028, 0.142, -0.048), Vector3(-0.028, 0.142, -0.048)]
## the toe end of the plate with the toes bent up 1 rad at the ball: what even a full toe bend can't clear still lifts the ankle
const SOLE_PTS_TOE_BENT := [Vector3(0, 0.11 + 0.032 * 0.5403, -0.048 + 0.032 * 0.8415), Vector3(0.028, 0.11 + 0.032 * 0.5403, -0.048 + 0.032 * 0.8415),
	Vector3(-0.028, 0.11 + 0.032 * 0.5403, -0.048 + 0.032 * 0.8415)]
## planted: the heel, mid and ball rows (the toes bend at the ball and lie on the ground, see _skeleton)
const SOLE_PTS_PLANTED := [Vector3(0, -0.026, -0.048), Vector3(0, 0.058, -0.048), Vector3(0, 0.11, -0.048),
	Vector3(0.028, -0.026, -0.048), Vector3(-0.028, -0.026, -0.048), Vector3(0.028, 0.11, -0.048), Vector3(-0.028, 0.11, -0.048)]
## (Route A lever 3a) the foot the rig stands on. The constants above are the stand-in's plate (the mannequin's sole box,
## ankle 52 mm over the ground). Under AO_GIRL_BODY=mpfb the rig takes the MPFB mesh's own foot instead (set_foot, from
## girl_body_bind.json foot_plate, measured on the mesh by tools/girl_route_a/export_body.py): ankle 58.3 mm over its sole,
## the contact patch 34.7 mm behind to 148.7 mm ahead of the ankle, the toe joint 94.3 mm ahead, so that the mesh's sole
## and the rig's contact points are one (stress J121). Every foot length the rig uses is the stand-in's number plus one of
## these differences (0 for the stand-in, so with the switch unset the rig computes exactly what it did):
var fd_heel := 0.0      # m the plate's heel end lies further back than the stand-in's -0.026
var fd_toe := 0.0       # m its toe end further forward than 0.142
var fd_ball := 0.0      # m the toe joint further forward than BALL_Y 0.11
var fd_ank := 0.0       # m the ankle stands higher over the ground than 0.052 (the sole plane that much lower in the foot)
var fd_line := 0.0      # m the toe joint higher in the foot than SOLE_Z -0.046
## (girl boots) m of sole under the toe joint. ROOT of the thick boots' toes 14-26 mm in the ground through every walking step: a foot
## rolls over its toe joint, the toes flat on the ground in front of it, and the roll was taken about the sole's underside. Under a bare
## foot the two are the same place (2 mm); her boot's joint stands 52 mm over the ground, and rolled 50 deg about the underside
## it came down by h (1 - cos): 19 mm, the toes with it. 0 for a thin sole
const LEG_HALF := 0.092       # m: her trouser leg inwards of the bone (tools/girl_light/clip.py), with a finger of air
var fd_sole := 0.0
const SOLE_THICK := 0.01
var fd_hwh := 0.0       # m the heel corners further out than 0.028
var fd_hwt := 0.0       # m the toe corners further out than 0.028
var fd_hci := 0.0       # m the heel corners in from the heel end (the stand-in's are on it)
var fd_tci := 0.0       # m the toe corners in from the toe end
var fd_r := 0.0         # m the foot's half width over FOOT_R 0.035
var foot_r := FOOT_R
var foot_fw := 0.168 + FOOT_R
var foot_bk := FOOT_R + 0.01
var foot_measured := false  # a measured foot plate is in (AO_GIRL_BODY=mpfb); the stand-in keeps its old paths bit-exact
var sole_pts: Array = SOLE_PTS
var sole_pts_toe_bent: Array = SOLE_PTS_TOE_BENT
var sole_pts_planted: Array = SOLE_PTS_PLANTED
var toe_len := TOE_LEN
## the foot plate: {} = the stand-in's; else girl_body_bind.json's foot_plate (BodyLengths.foot_plate)
func set_foot(fp: Dictionary) -> void:
	fd_heel = 0.0; fd_toe = 0.0; fd_ball = 0.0; fd_ank = 0.0; fd_line = 0.0; fd_hwh = 0.0; fd_hwt = 0.0; fd_hci = 0.0; fd_tci = 0.0; fd_r = 0.0
	if not fp.is_empty():
		fd_heel = -0.026 - float(fp.heel_y); fd_toe = float(fp.toe_y) - 0.142; fd_ball = float(fp.ball_y) - 0.11
		fd_ank = float(fp.ankle_h) - 0.052; fd_line = float(fp.ball_z) + 0.046
		fd_hwh = float(fp.hw_heel) - 0.028; fd_hwt = float(fp.hw_toe) - 0.028
		fd_hci = float(fp.heel_corner_in); fd_tci = float(fp.toe_corner_in); fd_r = float(fp.half_width) - FOOT_R
	fd_sole = fd_ank + fd_line if fd_ank + fd_line > SOLE_THICK else 0.0
	foot_r = FOOT_R + fd_r
	# how far the foot goes ahead of the ankle and behind it, for walls and treads. ROOT (the girl on stairs: no foothold on
	# any tread, she stood on the first one while her body went on up): it was the plate's ends and a half width round them,
	# a slim foot's round toe. For her wide boot that made 37 cm of a 26 cm boot. A boot's own ends are measured
	foot_fw = 0.168 + fd_toe + foot_r; foot_bk = foot_r + fd_heel + 0.01
	if fd_sole > 0.0:
		foot_fw = float(fp.toe_tip) + 0.004; foot_bk = float(fp.heel_back) + 0.004
	foot_measured = not fp.is_empty()
	toe_len = TOE_LEN + fd_toe - fd_ball
	if fp.is_empty():
		sole_pts = SOLE_PTS; sole_pts_toe_bent = SOLE_PTS_TOE_BENT; sole_pts_planted = SOLE_PTS_PLANTED
	else:
		var z := -0.048 - fd_ank; var hy := -0.026 - fd_heel; var ty := 0.142 + fd_toe; var by := 0.11 + fd_ball
		var mid := 0.5 * (hy + ty)
		var hw := 0.028 + fd_hwh; var tw := 0.028 + fd_hwt; var hcy := hy + fd_hci; var tcy := ty - fd_tci
		sole_pts = [Vector3(0, hy, z), Vector3(0, mid, z), Vector3(0, ty, z), Vector3(hw, hcy, z), Vector3(-hw, hcy, z), Vector3(tw, tcy, z), Vector3(-tw, tcy, z)]
		var tc := toe_len * 0.5403; var ts := toe_len * 0.8415
		if fd_sole > 0.0:      # (the toes' underside, bent as far about a joint fd_sole over it)
			tc += fd_sole * 0.8415; ts += fd_sole * (1.0 - 0.5403)
		sole_pts_toe_bent = [Vector3(0, by + tc, z + ts), Vector3(tw, by + tc, z + ts), Vector3(-tw, by + tc, z + ts)]
		sole_pts_planted = [Vector3(0, hy, z), Vector3(0, mid, z), Vector3(0, by, z), Vector3(hw, hcy, z), Vector3(-hw, hcy, z), Vector3(tw, by, z), Vector3(-tw, by, z)]
	world_foot_placer.set_foot(fd_heel, fd_toe, fd_ball, fd_ank, fd_r, fd_sole)
	if fd_sole > 0.0: world_foot_placer.set_ends(foot_fw, foot_bk, LEG_HALF)
## (Route A lever 1) the body's lengths: Thalassa's 1.38 m stylised child here, the measured MPFB body (11 years, 1.45 m)
## written over them at the start by body_lengths.gd (_init; thalassa_exact takes Thalassa's back). Every metre the rig
## builds the body from is one of these, so a new body is a new table (assets/girl/route_a/girl_route_a_lengths.json).
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")
var stature_m := 1.38
var upper_arm_len := 0.245
var forearm_len := 0.228
var thigh_len := 0.345
var shin_len := 0.335
var shoulder_half_w := 0.132
var hip_half_w := 0.088
var pelvis_waist_len := 0.160    # pelvis (the hip joints' line) to the waist
var waist_chest_len := 0.195     # waist to the chest point (spine_03, SH_UP under the shoulder joints)
var neck_len := 0.118            # chest point to the skull base (the head joint)
var neck_base := 0.045           # m from the chest bone (spine_03) up to the base of the neck (neck_lower's root)
var neck_seg := 0.040            # m: neck_lower and neck_upper, each
# (girl neck) a body with its own neck joints (girl_bind.json "neck", body_lengths.gd); 0: the neck stands on the chest's line, both bones neck_seg long
var neck_back := 0.0             # m: its base this far behind the chest's line
var neck_rise := 0.0             # m from its base to the skull base
var neck_lean := 0.0             # rad: that line's lean forward, her head straight
var neck_seg_up := 0.0           # m: neck_upper
var neck_side := 1.0             # the middle joint before (1) or behind (-1) that line
var head_lift := Vector2.ZERO    # rad: added to SF_HEAD while she swims (body_lengths.gd: the girl's is in girl_bind.json, so she looks where she is going, not at the sand)
const NECK_LEN_T := 0.118        # (lever 1b) Thalassa's neck_len and neck_base: the head's line off the neck's base the looks were tuned on (head_land)
const NECK_BASE_T := 0.045
var head_scale := 1.0            # the stand-in head (Thalassa's) on the body's: head local y' = y * scale - drop
var head_drop := 0.0
var eye_l := EYE_L               # head local, on this body's head (BodyLengths.head_pt of the stand-in's EYE_L ...)
var eye_r := EYE_R
var eye_radius := EYE_RADIUS
var lid_radius := LID_RADIUS
var jaw_hinge := JAW_HINGE
var sw_s := [0.0, 0.118, 0.313, 0.473]    # m down the body from the neck: neck, chest, waist, pelvis (the standing lengths; the knee and ankle follow by the thigh and shin)

func _init() -> void:
	BodyLengths.apply(self, false)

## a point of the stand-in head (Thalassa's, head local) on this body's head
func head_pt(p: Vector3) -> Vector3:
	return BodyLengths.head_pt(p, thalassa_exact)

## (Route A lever 1) everything that follows from the lengths (BodyLengths.apply)
const ARM_T := Vector2(0.245, 0.228)    # m: Thalassa's upper arm and forearm, the lengths the swim's arm poses were authored on
const WAIST_CHEST_T := 0.195            # m: Thalassa's waist to chest and pelvis to waist (TRUNK_T's two links; NECK_LEN_T / NECK_BASE_T are below)
const PELVIS_WAIST_T := 0.160
const TRUNK_T := 0.355                   # m: Thalassa's waist-to-chest + pelvis-to-waist (the swim wave's sizes were authored on it)
const LEG_T := 0.680                     # m: Thalassa's thigh + shin
const THIGH_T := 0.345                   # m: Thalassa's thigh and shin (LEG_T's two links)
const SHIN_T := 0.335
var trunk_k := 1.0
var leg_k := 1.0
var arm_k := 1.0                         # this body's arms against ARM_T (_lengths_changed): authored hand places scale by it about the shoulder

## (model-agnostic) an authored hand place (world, from the body-frame metres the poses were tuned in) on this body's arm
## The place keeps its direction from the shoulder and the elbow's bend: Thalassa's arm reaching it bends its elbow by
## the law of cosines on ARM_T, and this arm takes the reach of that same bend (a straight arm stays straight, a folded
## one as folded), so the arm's shape is the authored one on any lengths
## With the elbow's pole known the shape is kept whole: Thalassa's arm (ARM_T) solved to the authored place about that
## pole gives the upper arm's line and the forearm's, and this arm laid along the same two lines ends at the returned
## place (the upper arm's lift and the elbow's bend both the authored ones; J71 hover forearm 26.7 deg on the shorter
## forearm by the reach alone)
func arm_place(sh: Vector3, authored: Vector3, pole = null) -> Vector3:
	if arm_k == 1.0: return authored
	if pole is Vector3:
		var t_ik := BM.two_bone(sh, authored, pole, ARM_T.x, ARM_T.y, 1.0, 0.0, 175.0)
		var el: Vector3 = t_ik.mid
		var wr: Vector3 = t_ik.eff
		var u := (el - sh).normalized(); var f := (wr - el).normalized()
		var over := maxf((authored - sh).length() - (ARM_T.x + ARM_T.y), 0.0) * arm_k     # past the reach: kept, scaled
		return sh + u * upper_arm_len + f * (forearm_len + over)
	var d := authored - sh
	var l := d.length()
	if l < 1e-5: return authored
	var a := ARM_T.x; var b := ARM_T.y
	var c := clampf((l * l - a * a - b * b) / (2.0 * a * b), -1.0, 1.0)     # cos of the elbow's bend (0 deg = straight)
	var r := sqrt(maxf(upper_arm_len * upper_arm_len + forearm_len * forearm_len + 2.0 * upper_arm_len * forearm_len * c, 0.0))
	if l > a + b: r += (l - (a + b)) * arm_k     # past the reach (an IK target beyond it): keep the overshoot, scaled
	return sh + d * (r / l)

func _lengths_changed(_v: Dictionary, thalassa: bool) -> void:
	eye_l = BodyLengths.head_pt(EYE_L, thalassa); eye_r = BodyLengths.head_pt(EYE_R, thalassa)
	eye_radius = EYE_RADIUS * head_scale; lid_radius = LID_RADIUS * head_scale
	jaw_hinge = BodyLengths.head_pt(JAW_HINGE, thalassa)
	sw_s = [0.0, neck_len, neck_len + waist_chest_len, neck_len + waist_chest_len + pelvis_waist_len]
	# (model-agnostic, Gary 13 Dec 21:55Z) the swim's arm poses are authored in metres on the body the rig was tuned on
	# (Thalassa's 1.38 m child: upper arm 0.245, forearm 0.228); on any other body an authored hand place is that place's
	# offset from the shoulder times this ratio of the arms' lengths, so the arm takes the same shape (angles), not the
	# same metres (on the MPFB girl's shorter forearm the metres raised the upper arm 50.7 deg and the forearm 26.7 deg
	# over the hover's bands: J71). 1 on Thalassa's body (thalassa_exact, the goldens)
	arm_k = (upper_arm_len + forearm_len) / (ARM_T.x + ARM_T.y)
	# (motion10 r2b; J71 turn-release arms arm_elbow_min 24-27 deg on the measured body, 30 or more) ROOT: in her take-up
	# the float's bend comes in over PD_TAKE_BEND.y rad of the upper arm's lift, a span set on THALASSA's proportions:
	# her soft arm (0.468 m, elbow at PD_ELBOW_LOW) on a trunk 0.399 m from shoulder to hips brings its hand level with
	# the hips 31 deg off the trunk's line, and by then the bend was 31 deg (the art direction: "the elbow bends once the
	# hand has passed the hip line", 30 or more floating past it, 35 at most before). The measured body's arm is 0.419 m
	# on 0.384 m: its hand trails 3.5 cm under the line, not 7, and is level with the hips at 24 deg, a quarter of a
	# second sooner, with the bend hardly begun (24 deg: a smoothstep on the lift starts slowly). The span goes with the
	# lift at which THIS body's soft arm passes its own hip line (their ratio; 1 on Thalassa's lengths), and the bend
	# comes in evenly over it (see the take-up). With it the forearm is forward as her trunk rights (J71 settle
	# st_front_45 34.0-34.5 -> 35.3-36.1, 35 or more: the same lateness). (motion10 r2 elbow: arm_elbow_min, 25.7-27.2
	# with this, is the path's shape, see _tk_path)
	_pd_take_k = 1.0
	if not thalassa:
		_pd_take_k = _pd_pass_lift(upper_arm_len, forearm_len, PD_SH_UP + waist_chest_len + pelvis_waist_len) / _pd_pass_lift(ARM_T.x, ARM_T.y, PD_SH_UP + TRUNK_T)
	# the swim wave's sizes (SW_Y: m each way at the neck, chest, waist, pelvis; SW_Y_LEG: knee, ankle) were authored on
	# Thalassa's trunk (waist to chest 0.195, pelvis to waist 0.160) and leg (0.680): a size in metres on a shorter
	# segment is a larger bend, so they scale by the segments they ride on (the wave's angles kept; J71 trunk_bend_pp)
	trunk_k = (waist_chest_len + pelvis_waist_len) / TRUNK_T
	leg_k = (thigh_len + shin_len) / LEG_T
	world_foot_placer.config.stanceHalfWidth = hip_half_w
	set_foot({} if thalassa else BodyLengths.foot_plate())     # (lever 3a) the mesh's own foot under AO_GIRL_BODY=mpfb
	neutral_spine_w = 1.0 if (thalassa or BodyLengths.foot_plate().is_empty()) else NEUTRAL_ON_MESH     # (motion 10 r2) see NEUTRAL_ON_MESH
	# the standing hip over the ankle: Thalassa's 0.726 - 0.052 for her 0.680 leg, in proportion
	world_foot_placer.config.hipHeightStand = float(world_foot_placer.config.ankleHeight) + (0.726 - 0.052) * (thigh_len + shin_len) / 0.680
	world_foot_placer.config.legTotal = thigh_len + shin_len
	if fingers != null: fingers.set_lengths(BodyLengths.values(thalassa))

var body_yaw := 0.12
var _spawned := false
var body_pitch := 1.32
var body_roll := 0.0
var swim_blend := 0.0
var sprint_blend := 0.0
var reverse_blend := 0.0
var strafe_blend := 0.0
var vert_blend := 0.0
var arm_phase := 0.0
var kick_phase := 0.0
var breath_phase := 0.0
var prev_ubr := 0.0
var brace_l := 0.0
var brace_r := 0.0
var prev_vel := Vector3.ZERO
var smooth_accel := Vector3.ZERO
var prev_yaw := 0.12
var smooth_yaw_vel := 0.0
var impact_energy := 0.0
var seabed_align_blend := 0.0

var pitch_spring = BM.SoftJoint1D.new(1.32, -1.40, 2.28, 0.30, 1.32)
var roll_spring = BM.SoftJoint1D.new(0.0, -0.56, 0.56, 0.14, 0.0)
var glide_blend := 0.0
var seabed_align_spring = BM.CritSpring1D.new(0.0)
## (test level stress, Gary's playtest 28 Nov "the legs aren't moving"): how much the KICK must shrink for the sand, judged by
## the room the kick actually needs (her eye 0.55..1.05 m above the floor: the hips 0.25..0.75 m), not by near_bottom, the levelling
## blend, which already starts 1.95 m up. In the 2.4 m lagoon near_bottom sat at 0.5..0.9 everywhere, so the kick ran at ~60 %, held
## high, in its small flutter: legs that hardly moved.
var kick_near := 0.0
var kick_near_spring = BM.CritSpring1D.new(0.0)
const KICK_ROOM := Vector2(0.15, 0.50)   # m: her hips over the floor: under x her kick is shrunk in full (kick_near), over y it is whole
var _kick_eye_dy := 0.30                 # m: (lever 5 r2) her eye over her pelvis, last frame (kick_near judges the room by her hips)
var support_y_spring = BM.CritSpring1D.new(-20.0)
var _support_y_init := false
var swim_lift_spring = BM.CritSpring1D.new(0.0)
var ankle_lift_spring_l = BM.CritSpring1D.new(0.0)
var ankle_lift_spring_r = BM.CritSpring1D.new(0.0)
var swim_spine_push = BM.CritSpring3D.new()
var swim_arm_push_l = BM.CritSpring3D.new()
var swim_arm_push_r = BM.CritSpring3D.new()
var swim_foot_push_l = BM.CritSpring3D.new()
var swim_foot_push_r = BM.CritSpring3D.new()
var arm_spring_l = BM.SoftJoint3D.new(Vector3(-0.36, -0.02, 0.50), Vector3(-0.66, -0.36, -0.10), Vector3(0.16, 0.72, 0.72), Vector3(0.14, 0.16, 0.14))
var arm_spring_r = BM.SoftJoint3D.new(Vector3(0.36, -0.02, 0.50), Vector3(-0.16, -0.36, -0.10), Vector3(0.66, 0.72, 0.72), Vector3(0.14, 0.16, 0.14))
var leg_spring_l = BM.SoftJoint3D.new(Vector3(0.58, 0.14, -0.09), Vector3(0.30, -0.22, -0.34), Vector3(0.68, 0.50, 0.08), Vector3(0.08, 0.08, 0.08))
var leg_spring_r = BM.SoftJoint3D.new(Vector3(0.58, 0.14, 0.09), Vector3(0.30, -0.22, -0.08), Vector3(0.68, 0.50, 0.34), Vector3(0.08, 0.08, 0.08))
var fin_spring_l = BM.SoftJoint1D.new(0.32, -0.58, 0.96, 0.24, 0.32)
var fin_spring_r = BM.SoftJoint1D.new(0.32, -0.58, 0.96, 0.24, 0.32)

var light_button_timer := 0.0
var light_button_duration := 0.54
var light_button_depression := 0.0

var world_foot_placer = FootPlacer.new({"stanceHalfWidth": 0.088, "walkStepHeight": 0.044, "runStepHeight": 0.102})
var physics_control = PhysicsControl.new("underwater_active_ragdoll")
var brain = CharacterBrain.new()
var brain_out := {}          # the brain's last output (breath phase / signal / rate / amp, gaze, focus): the body's pacemaker
var _brain_fresh := false    # stepped during this rig step already
var head_yaw_spring = BM.CritSpring1D.new(0.0)
var head_pitch_spring = BM.CritSpring1D.new(0.0)
var head_yaw_spring_w = BM.CritSpring1D.new(0.0)     # (head upgrade FIX) the walk solve's own neck springs, see solve_head
var head_pitch_spring_w = BM.CritSpring1D.new(0.0)

var swim_pose = null
# (reflex) limb reflexes under the brain (core/m04_body/limb_reflex.gd); off when thalassa_exact
const LimbReflex := preload("res://core/m04_body/limb_reflex.gd")
var reflexes := true              # tests may switch them off
var reflex = null                 # the LimbReflex, built on first use
## (fingers 0.1, core/m04_body/hand_rig.gd) the fingers and thumbs on the final hands: 30 bones added to skel
const HandRig := preload("res://core/m04_body/hand_rig.gd")
const LimbWeight := preload("res://core/m04_body/limb_weight.gd")
var fingers = HandRig.new()
var fingers_on := OS.get_environment("AO_FINGERS") != "0"     # AO_FINGERS=0: the mitt hands as before (A/B films)
var toe_clear := {"L": 0.0, "R": 0.0}     # m the swing floor is raised over a lip ahead (shore_leg, reflex toe clearance)
var toe_caught := {"L": false, "R": false}     # a swinging toe in rock this step (the stumble)
var reflex_out := {}              # what each hand and foot reflex is doing (also brain_out.reflex): kind, phase, weight, contact
var left_wrist_light_pos := Vector3(0, -6.5, 16.5)
var left_wrist_light_dir := Vector3(0, 0, -1)

func apply_impact_impulse(world_dir, intensity := 0.6, kind := "bump") -> void:
	var mag := clampf(intensity, 0.05, 0.65) * (0.24 if kind == "bump" else 0.55)
	impact_energy = minf(1.1, impact_energy + mag)
	physics_control.trigger_hit_reaction("Spine" if kind == "burst" else "All", clampf(mag * 0.65, 0.14, 0.75))
	var lr := 0.0; var ly := 0.0; var lb := -1.0
	if swim_pose != null and world_dir != null:
		var d := BM.nrm(world_dir)
		lr = d.dot(swim_pose.bodyRight); ly = d.dot(swim_pose.bodyAxisY); lb = -d.dot(swim_pose.bodyBack)
	if _act.get("kind", "") == "rest":
		_rest.impulse(lr, lb, mag)     # seated / lying: the trunk sways on its support
	if kind == "splash":
		arm_spring_l.add_impulse(Vector3(-0.55, 0.80, 0.30) * mag)
		arm_spring_r.add_impulse(Vector3(0.55, 0.80, 0.30) * mag)
		leg_spring_l.add_impulse(Vector3(-0.25, -0.55, -0.20) * mag)
		leg_spring_r.add_impulse(Vector3(-0.25, -0.55, 0.20) * mag)
		pitch_spring.add_impulse(-0.55 * mag)
	elif kind == "burst":
		arm_spring_l.add_impulse(Vector3(-0.22, -0.48, -0.15) * mag)
		arm_spring_r.add_impulse(Vector3(0.22, -0.48, -0.15) * mag)
		leg_spring_l.add_impulse(Vector3(0.22, 0.55, -0.10) * mag)
		leg_spring_r.add_impulse(Vector3(0.22, -0.55, 0.10) * mag)
	else:
		arm_spring_l.add_impulse(Vector3(-0.28 - lr * 0.40, 0.18 + ly * 0.38, -0.42 + lb * 0.35) * mag)
		arm_spring_r.add_impulse(Vector3(0.28 - lr * 0.40, 0.18 + ly * 0.38, -0.42 + lb * 0.35) * mag)
		leg_spring_l.add_impulse(Vector3(-0.14, 0.48 - lb * 0.35, -0.16 + lr * 0.30) * mag)
		leg_spring_r.add_impulse(Vector3(-0.14, 0.42 - lb * 0.35, 0.16 + lr * 0.30) * mag)
		pitch_spring.add_impulse((lb * 0.45 - 0.15) * mag)
		roll_spring.add_impulse((-lr * 0.55) * mag)

func trigger_light_button_reach() -> void:
	light_button_timer = light_button_duration

## updateTimers (runtime calls it every step before the mover)
func update_timers(dt: float) -> float:
	physics_control.update(dt)
	if light_button_timer > 0.0: light_button_timer = maxf(0.0, light_button_timer - dt)
	var bp := sin((1.0 - light_button_timer / light_button_duration) * PI) if light_button_timer > 0.0 else 0.0
	light_button_depression = smoothstep(0.15, 0.95, bp)
	return bp

## _pushPointClearOfSurfaces (surf: {floor_height, nearest_surface})
func push_clear(pt: Vector3, radius: float, surf, max_push := 0.55) -> Vector3:
	if surf == null: return pt
	var q_world = surf.get("nearest_surface")
	var q_floor = surf.get("floor_height")
	if q_world == null and q_floor == null: return pt
	var o := pt
	for _pass in 2:
		var moved := false
		if q_world != null:
			var hit: Dictionary = q_world.call(o, radius + 0.03, null)
			var q_solid = surf.get("point_solid")
			if not hit.is_empty() and hit.has("normal") and q_solid != null and q_solid.call(o):
				# FIX (stress B42 at 30 Hz): a point buried deeper than its radius (one long tick sweeping a trailing
				# foot into a wall) was left inside: out along the contact normal past the surface instead.
				# (Gary 13 Dec "head teleporting/bobbing while riding dolphin") the world's query gives the buried
				# point's distance unsigned, the ridden creature's signed (negative inside, pose_ride creature_surface,
				# hit.signed): read signed as unsigned, a neck 5 cm inside the dolphin went out radius - 5 cm, then
				# radius + 5 cm a tick later once it crossed: the skull jumped 10 cm twice a second with the creature's
				# own swim (B51h, head 6 m/s against the pelvis, check_drawn D2). Signed, radius - dist is the one push
				# either side of the surface, continuous through it
				o += hit.normal * ((radius - hit.dist) if hit.get("signed", false) else (radius + hit.dist))
				moved = true
			elif not hit.is_empty() and hit.dist < radius and hit.has("normal"):
				o += hit.normal * (radius - hit.dist)
				moved = true
		if q_floor != null:
			var fy: float = q_floor.call(o.x, o.z)
			# FIX (stress B42): with ledges and overhangs a point well below the floor straight above it is under a
			# slab or beside a wall, not sunk into a height-field: lifting it onto the top (0.5 m+) threw the leg round.
			# The ray and the surface push above handle it.
			# (1 Jan 2027: nor is what lies over her shoulder. Her hand on rough rock, a knob above it was taken for the ground and lifted it 24 cm in a tick)
			var under: bool = surf.has("ray") and o.y < fy - 0.12 or fy > float(surf.get("high", INF))
			if is_finite(fy) and o.y < fy + radius and not under:
				o.y = fy + radius
				moved = true
		if not moved: break
	var d := o - pt
	var dl := d.length()
	if dl > max_push and dl > 1e-5:
		return pt + d * (max_push / dl)
	return o

func solve_noclip_arm(sh: Vector3, target: Vector3, pole: Vector3, surf, o := {}) -> Dictionary:
	var sr: float = o.get("softReach", 0.985)
	var sm: float = o.get("softMargin", 0.04)
	var mf: float = o.get("maxFlexDeg", 138.0)
	var wr: float = o.get("wristRadius", 0.030)
	var er: float = o.get("elbowRadius", 0.048)
	var pin: float = o.get("pinW", 0.0)       # 1 = the wrist is holding something: it stays, only the elbow moves
	var eff_t := push_clear(target, wr, surf, 0.35)
	if pin > 0.0: eff_t = eff_t.lerp(target, pin)
	var cp := pole
	var ik := BM.two_bone(sh, eff_t, cp, upper_arm_len, forearm_len, sr, sm, mf)
	if surf != null:
		for _pass in 2:
			var adj := false
			var mc := push_clear(ik.mid, er, surf, 0.35)
			var md: Vector3 = mc - ik.mid
			var mw := smoothstep(0.002, 0.018, md.length())
			if mw > 0.001:
				cp += md * (1.85 * mw); adj = true
			var fm: Vector3 = ik.mid.lerp(ik.eff, 0.55)
			var fc := push_clear(fm, wr + 0.008, surf, 0.30)
			var fd := fc - fm
			var fw := smoothstep(0.002, 0.018, fd.length())
			if fw > 0.001:
				eff_t += fd * (0.52 * fw * (1.0 - pin)); cp += fd * (1.15 * fw); adj = true
			if not adj: break
			ik = BM.two_bone(sh, eff_t, cp, upper_arm_len, forearm_len, sr, sm, mf)
	return ik

## how far the solved leg's sole plate (or knee) is under the floor beneath it, plus the clearance wanted
## (a "floor" above her hips is a ledge or slab she is passing under or beside, not ground the leg can fold away from)
## `enough`: past this the caller asks no further (it only wants to know whether the leg clears): the answer is then above it, not the whole of it
func _leg_floor_short(solved: Dictionary, get_floor, clear: float, enough := INF) -> float:
	var short := 0.0
	var top: float = solved.ik.root.y - 0.10
	# the floor is sampled once, under the lowest point of the plate (two rays a leg: this runs every swimming tick)
	var low := Vector3(0, INF, 0)
	for e in sole_pts:
		var q: Vector3 = solved.finMat * e
		if q.y < low.y: low = q
	var fy: float = get_floor.call(low.x, low.z)
	if is_finite(fy) and fy < top: short = fy + clear - low.y
	if short > enough: return short
	var kq: Vector3 = solved.ik.mid
	var fk: float = get_floor.call(kq.x, kq.z)
	if is_finite(fk) and fk < top: short = maxf(short, fk + SWIM_KNEE_CLEAR - kq.y)
	return short

## the folded ankle: swung from the hip on an arc from base toward tgt (angle and reach each eased by f; f > 1 carries on
## past tgt), not along the straight line, which passed by the hip: the leg crumpled and its knee flipped side (TL6)
static func _fold_point(hip: Vector3, base: Vector3, tgt: Vector3, f: float) -> Vector3:
	var a := base - hip
	var b := tgt - hip
	var la := a.length()
	var lb := b.length()
	if la < 1e-4 or lb < 1e-4: return base.lerp(tgt, f)
	var ax := a.cross(b)
	var ang := a.angle_to(b)
	var dir := a / la
	if ax.length() > 1e-6: dir = dir.rotated(ax.normalized(), ang * f)
	return hip + dir * maxf(0.05, lerpf(la, lb, f))

## (test level stress TL6/TL12/TL13, Gary's playtest 28 Nov "jerky motions due to limbs colliding"): how far the leg (thigh,
## shin, foot to the toe tip) reaches past a rock face, plus the clearance wanted: rays along the limb from the hip. Turning in
## place beside a wall, her trailing legs swept into it and the clearance push (which only moves the ankle target) grew to a metre
## and flipped the knee in one tick. The fold below takes this as well as the sand: the legs tuck away from the rock, smoothly.
func _leg_wall_short(solved: Dictionary, ray, clear: float, enough := INF) -> float:
	var ik: Dictionary = solved.ik
	var pts: Array = [ik.root, ik.mid, ik.eff, ik.eff + solved.finDir * 0.16]
	var short := 0.0
	for i in 3:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := b - a
		if d.length() < 1e-4: continue
		var h: Dictionary = ray.call(a, b + d.normalized() * clear)
		if h.is_empty(): continue
		var n: Vector3 = h.normal
		if n.y > 0.7: continue     # floor-like (sand, a shore's slope): the sand fold's own measure, with its own quick spring
		# every later point past the face counts (the rest of the chain is behind it too)
		for j in range(i + 1, 4):
			short = maxf(short, ((pts[j] as Vector3) - h.position).dot(-n) + clear)
		if short > enough: return short
		break
	return short

func solve_noclip_leg(hip: Vector3, raw_ankle: Vector3, side: float, pd: Vector3, pf: Vector3, surf, lo := {}) -> Dictionary:
	var at := raw_ankle
	if surf != null and not thalassa_exact and surf.has("ray"):
		# FIX (stress B42): a leg trailing past a rock edge was pushed out of the nearest face, which can be the far
		# side (under a slab she is rising beside): the foot stays on the hip's side of any surface between them
		var dir := (raw_ankle - hip).normalized()
		var h: Dictionary = surf.ray.call(hip, raw_ankle + dir * 0.06)
		if not h.is_empty():
			at = h.position + h.normal * 0.06
	at = push_clear(at, 0.056, surf, 0.65)
	var solved := BM.leg(hip, at, side, pd, pf, thigh_len, shin_len, lo)
	if surf != null:
		for _pass in 3:
			var tp := Vector3.ZERO
			var max_shift := 0.0
			var ik: Dictionary = solved.ik
			var probes := [[hip.lerp(ik.mid, 0.55), 0.062, 0.65], [ik.mid, 0.058, 0.85], [ik.mid.lerp(ik.eff, 0.55), 0.050, 0.90],
				[ik.eff, 0.054, 1.00], [ik.eff + solved.finDir * 0.135, 0.044, 0.95]]
			if not thalassa_exact:
				# (Route A lever 1b) the sole's middle too: between the ankle's sphere (to 0.054) and the toe's (from 0.091)
				# the plate went uncovered, and the measured girl's longer legs (thigh 0.373, +8 %) trail their feet that
				# much further along a ridden creature's flank (stress J15 foot, B51h/B53a/B54a)
				probes.append([(solved.finMat as Transform3D) * Vector3(0, 0.08, -0.02), 0.034, 0.95])
			for pr in probes:
				var d: Vector3 = push_clear(pr[0], pr[1], surf, 0.65) - pr[0]
				var dm := d.length()
				if dm > 0.003:
					max_shift = maxf(max_shift, dm)
					tp += d * pr[2]
			if max_shift <= 0.004: break
			var pm := tp.length()
			var lim := minf(0.45, max_shift * 1.18)
			if pm > lim and pm > 1e-5: tp *= lim / pm
			at += tp
			solved = BM.leg(hip, at, side, pd, pf, thigh_len, shin_len, lo)
		if not thalassa_exact:
			# FIX (stress J5): the clearance push is recomputed from scratch every tick, so a leg meeting rock could
			# jump 25 cm in one tick. Let the push change by at most NOCLIP_RATE m/s.
			var want := at - raw_ankle
			var prev: Vector3 = noclip_off.get(side, Vector3.ZERO)
			# out of rock at up to 3x the rate (a buried foot is the worse fault; rising past a slab edge the push grows
			# ~9 m/s), back towards the raw pose at the slow rate
			var rate := NOCLIP_RATE * (3.0 if want.length() > prev.length() + 1e-4 else 1.0)
			var off := prev + (want - prev).limit_length(rate * _step_dt)
			noclip_off[side] = off
			if off.distance_to(want) > 0.002:
				solved = BM.leg(hip, raw_ankle + off, side, pd, pf, thigh_len, shin_len, lo)
			if not thalassa_exact and surf.has("ray"):
				# FIX (stress B42 at 30 Hz, found by the swimming sole check): rising past a slab edge the toes went 15 cm
				# into the slab, deeper than the probes' radius, so the nearest-surface probes saw nothing (and the rate limit above
				# held the foot in). Rays from the
				# ankle to the toe tip and the heel find a face it crosses at any depth; the foot comes back out by what is past it.
				for _r in 2:
					var out := Vector3.ZERO
					var fm: Transform3D = solved.finMat
					# (swim mix BEGIN/END: the toe corners too; the fin whip points the foot further and a corner of the plate
					# crossed the slab's edge between the centre ray and the heel's, stress B42 at 30 Hz)
					for tip in [solved.ik.eff + solved.finDir * (0.16 + fd_toe), fm * Vector3(0, -0.03 - fd_heel, -0.05 - fd_ank), fm * Vector3(0.028 + fd_hwt, 0.142 + fd_toe - fd_tci, -0.046 - fd_ank), fm * Vector3(-0.028 - fd_hwt, 0.142 + fd_toe - fd_tci, -0.046 - fd_ank)]:     # toe tip, heel, toe corners
						var th: Dictionary = surf.ray.call(solved.ik.eff, tip)
						if not th.is_empty():
							var o: Vector3 = th.normal * ((tip - th.position).dot(-th.normal) + 0.02)
							if o.length() > out.length(): out = o
					if out == Vector3.ZERO: break
					noclip_off[side] = noclip_off.get(side, Vector3.ZERO) + out
					solved = BM.leg(hip, solved.ik.eff + out, side, pd, pf, thigh_len, shin_len, lo)
				var q_solid2 = surf.get("point_solid")
				if q_solid2 != null:
					# FIX (stress B42 at 30 Hz, once the kick followed the breath): with the ankle itself inside the slab the
					# rays above start in rock and see nothing; rays from the hip to the ankle and the sole plate find the face
					# between, and the foot comes back to the hip's side of it
					for _r in 2:
						var out2 := Vector3.ZERO
						var fm2: Transform3D = solved.finMat
						var tips2: Array = [solved.ik.eff]
						for sp2 in sole_pts: tips2.append(fm2 * sp2)
						for tip in tips2:
							if not q_solid2.call(tip): continue
							var th: Dictionary = surf.ray.call(hip, tip)
							if not th.is_empty():
								var o: Vector3 = th.normal * ((tip - th.position).dot(-th.normal) + 0.02)
								if o.length() > out2.length(): out2 = o
						if out2 == Vector3.ZERO: break
						noclip_off[side] = noclip_off.get(side, Vector3.ZERO) + out2
						solved = BM.leg(hip, solved.ik.eff + out2, side, pd, pf, thigh_len, shin_len, lo)
	return solved

func solve_head(dt: float, chest_pos: Vector3, neck_anchor: Vector3, c_right: Vector3, c_up: Vector3, c_fwd: Vector3, look_dir: Vector3, lim: Dictionary) -> Dictionary:
	var sdt := clampf(dt, 0.0001, 0.05)
	var max_yaw: float = lim.get("maxYaw", 1.04)
	var min_pitch: float = lim.get("minPitch", -0.60)
	var max_pitch: float = lim.get("maxPitch", 0.68)
	var nps: float = lim.get("neckPitchShare", 0.42)
	# (head upgrade) FIX: on land the swim pose is solved every tick before the walk pose, and both stepped the same neck
	# springs (as in the JS), so the swim solve's prone look-ahead (+0.4 rad) pulled the walk's: standing she looked 23 deg
	# up. Off exact the walk solve keeps its own springs.
	var ysp = head_yaw_spring_w if (lim.get("walk", false) and not thalassa_exact) else head_yaw_spring
	var psp = head_pitch_spring_w if (lim.get("walk", false) and not thalassa_exact) else head_pitch_spring
	var ln := BM.nrm(look_dir)
	var lf := ln.dot(c_fwd)
	var lr := ln.dot(c_right)
	var lu := ln.dot(c_up)
	var raw_yaw: float
	if lf >= 0.08:
		raw_yaw = atan2(lr, lf)
	elif lu > 0.70:
		raw_yaw = atan2(lr, maxf(0.28, lu * 0.65))
	else:
		var bu := clampf((0.08 - lf) / 0.65, 0.0, 1.0)
		var ls: float
		if absf(lr) > 0.22: ls = 1.0 if lr >= 0.0 else -1.0
		elif absf(ysp.x) > 0.06: ls = signf(ysp.x)
		else: ls = 1.0 if lr >= 0.0 else -1.0
		raw_yaw = ls * max_yaw * (1.0 - bu * 0.65)
	var raw_pitch := atan2(lu, maxf(0.05, Vector2(lf, lr).length()))
	var cy_ := clampf(raw_yaw, -max_yaw, max_yaw)
	var cpt := clampf(raw_pitch, min_pitch, max_pitch)
	var plim := (max_pitch if cpt >= 0.0 else absf(min_pitch)) + 1e-4
	var e2 := pow(cy_ / (max_yaw + 1e-4), 2) + pow(cpt / plim, 2)
	if not thalassa_exact:
		# (head upgrade: soft neck limits) the goal saturates smoothly past NECK_SOFT_KNEE of the range, no clamp
		var e := Vector2(raw_yaw / (max_yaw + 1e-4), raw_pitch / ((max_pitch if raw_pitch >= 0.0 else absf(min_pitch)) + 1e-4)).length()
		var f := _soft_sat(e, NECK_SOFT_KNEE) / e if e > NECK_SOFT_KNEE else 1.0
		cy_ = raw_yaw * f; cpt = raw_pitch * f; e2 = 0.0
	if e2 > 1.0:
		var inv := 1.0 / sqrt(e2)
		cy_ *= inv; cpt *= inv
	var hl: float = lim.get("neckHalflife", 0.165)
	if lim.get("walk", false) and not thalassa_exact:     # (posture) the walk pose's springs start from their targets when it comes in
		if not _head_land_live: ysp.reset(cy_); psp.reset(cpt)
		_head_land_live = true
	var sy: float = ysp.step(cy_, hl, sdt)
	var sp: float = psp.step(cpt, hl, sdt)
	var hf := BM.nrm(c_fwd * cos(sy) + c_right * sin(sy))
	var rhx := BM.nrm(c_right * cos(sy) - c_fwd * sin(sy))
	var head_fwd := BM.nrm(hf * cos(sp) + c_up * sin(sp))
	var rhy := BM.nrm(c_up * cos(sp) - hf * sin(sp))
	var roll := clampf(-sy * 0.022 + lim.get("extraRoll", 0.0), -0.075, 0.075)
	var hx := BM.nrm(rhx * cos(roll) + rhy * sin(roll))
	var hy := BM.nrm(hx.cross(head_fwd))
	var hz := -head_fwd
	var np_ := sp * nps
	var ny := sy * 0.38
	var nk_len := maxf(0.085, neck_anchor.distance_to(chest_pos))
	if not thalassa_exact:
		nk_len = neck_len    # FIX (stress J2): the swim anchor sat 2.4 cm further out, stretching the neck 20 %
	var neck_axis := BM.nrm(c_up * cos(np_) + (c_fwd * (-sin(np_) * 0.65) + c_right * (sin(ny) * 0.28)))
	if lim.has("neckFwd"): neck_axis = BM.nrm(neck_axis + c_fwd * float(lim.neckFwd))     # (posture) the neck's own forward set on the chest
	var bend: float = lim.get("bend", 0.0)
	if absf(bend) > 1e-5:
		# (swim flow) the head bends to a side about the chest's forward (prone: toward where she turns), the neck with it
		var bb := Basis(c_fwd, bend); var bn := Basis(c_fwd, bend * 0.5)
		hx = bb * hx; hy = bb * hy; hz = bb * hz; head_fwd = bb * head_fwd
		neck_axis = bn * neck_axis
	if lim.has("stab"):     # (swim flow) the head's attitude turned back by the trunk wave's tilt of the rib cage (its place is not moved)
		var qs: Quaternion = lim.stab
		hx = qs * hx; hy = qs * hy; hz = qs * hz; head_fwd = qs * head_fwd
	var curved := chest_pos + neck_axis * nk_len
	if not thalassa_exact:
		# (lever 1b) the neck bends from its base (C7, neck_base up the chest), not from the chest point. Thalassa's rod
		# from the chest point put her skull base on neck_axis * 0.118 with the base 0.045 up: the head's line off the
		# base (what is seen and gated: the descent's head lead, the looks) is the rod's bend x 0.118/0.073. The measured
		# neck (base 0.117 of 0.208) made the same rod bend read 2.3x and overreach the two neck bones (0.094) once bent
		# 15 deg, sliding the base off the chest. Here the head joint keeps Thalassa's line off the base, on the base ->
		# skull-base length of this body (neck_len - neck_base: what neck_lower + neck_upper span).
		var n_base := chest_pos + c_up * neck_base
		var n_dir := BM.nrm(neck_axis - c_up * (NECK_BASE_T / NECK_LEN_T))
		if neck_rise > 0.0:
			n_base -= c_fwd * neck_back
			n_dir = BM.nrm(n_dir + c_fwd * tan(neck_lean))
		curved = n_base + n_dir * (neck_rise if neck_rise > 0.0 else neck_len - neck_base)
	var head_pos := curved + (hy * -0.008 + head_fwd * (-maxf(0.0, -sp) * 0.012))
	return {"neckPos": curved, "headPos": head_pos, "headMat": BM.basis_xf(head_pos, hx, hy, hz), "headFwd": head_fwd, "neckYaw": sy, "neckPitch": sp}

static func _ff(fh, x: float, z: float) -> float:
	return fh.call(x, z) if fh != null else -INF

## updateSwim. s = the ported SwimmerLocomotion (core/m02_motor/swimmer_locomotion.gd). Returns the pose dictionary.
func update_swim(dt: float, s, _input, total_time: float, env: Dictionary, sense = null, on_stroke_pull = null, on_shore_footstep = null) -> Dictionary:
	_hd_dt = dt     # (head upgrade: the head's clocks run on the whole frame)
	s.land_sprint = PW_SPRINT if people_walk != "" and people_sprint and not thalassa_exact and (pw_w > 0.5 or pj_w > 0.0) else 0.0      # (where the recordings do not carry her, on stairs or up to a ledge, her own run stays a jog)
	s.jump_ready = PeopleJump.READY_S if people_walk != "" and people_jump and not thalassa_exact else Vector2(0.072, 0.072)
	s.land_turn = people_walk != "" and turn_to_way and not thalassa_exact
	if _act_live(s):
		return _update_act(dt, s, total_time, env, sense)
	_act = {}
	var frame_dt := dt     # (skeleton dt FIX) the skeleton's springs run on the whole frame
	_pd_frame = dt     # (swim r8) and so does the arm in the water
	if not thalassa_exact and dt > MAX_STEP:
		# FIX (stress B40): a long frame (the rig drawn per frame and the game hitched) was cut to 0.05 s by the step
		# clamps, so the feet's step clocks lost time the body did not: planted feet dragged 9 cm. Catch up in
		# sub-steps instead; the earlier ones see the end state, which is what was drawn anyway.
		var n := ceili(dt / MAX_STEP)
		for i in n - 1:
			_sa_back = dt * float(n - 1 - i) / n     # (swim abzu) the motor's kick clock stands at the frame's end
			_update_swim_step(dt / n, s, _input, total_time - dt * float(n - 1 - i) / n, env, sense, on_stroke_pull, on_shore_footstep)
		dt /= n
	_sa_back = 0.0
	var pose := _update_swim_step(dt, s, _input, total_time, env, sense, on_stroke_pull, on_shore_footstep)
	if not thalassa_exact:
		# FIX (Gary, Mac 28 Nov: "elbows are noodles"): a long frame is caught up in n rig steps, but the skeleton pass
		# ran once with the last step's dt, so its springs (follow-through, soft arms) saw 1/n of the time and read the
		# shoulder's acceleration n^2 too hard: at 20 fps the forearms whipped (elbow up to 79 deg off the 120 Hz run).
		# They sub-step inside, so the whole frame goes in.
		pose = _reflex_step(pose, clampf(frame_dt, 0.0, 0.25), s, env, false)     # (reflex)
		_fl_note(pose, env.get("floor_height"))     # (r3 flow) where the hands are drawn, for the swim-off's stroke
		pose = _skeleton(pose, dt if skel_dt_fault else clampf(frame_dt, 0.0, 0.25), s, env)
		_breath_hooks(pose, s)     # (breath master clock)
		_feel_motor(pose, s)     # (living hover)
	return pose

## (living hover) each hand the reflex takes to the sand (by its weight) takes this share of her two hands' sculling with it: a quarter, not a half. JUDGEMENT (not measured): coming down and resting it still feathers the water with half its sweep; counted whole (0.5) her trim's stilling fell to the float's and her coast's tail carried her 33-37 mm through B91c's held hover (J82 at most 30), counted not at all 6-8 mm (at least 8)
const RF_SCULL_LOST := 0.25
## (living hover) what the body feels, for the motor (m02 feel_body, read on its next tick): her breath (the brain's
## clock, centred x depth: her lungs' buoyancy) and each palm resting on the sand (the hand reflex's contact, the point it
## rests on, its shoulder): the motor's support and settle. Read only: the reflex decides the touch
func _feel_motor(pose: Dictionary, s) -> void:
	if not s.has_method("feel_body"): return
	var palms := []
	for k in ["L", "R"]:
		var ro: Dictionary = reflex_out.get(k, {}) if _reflex_on() else {}
		var on: bool = ro.get("contact", false) and ro.get("point") != null and pose.has("shoulder" + k)
		# (push lift) and how it rests (a tactile hand's roll, on its fingertips only) and whether the reflex holds it for her push
		palms.append({"on": on, "pt": ro.get("point") if on else Vector3.ZERO, "sh": pose.get("shoulder" + k, Vector3.ZERO) if on else Vector3.ZERO,
			"tact": bool(ro.get("tact", false)), "roll": float(ro.get("roll", 1.0)), "tip": bool(ro.get("tip", false)), "push_hold": bool(ro.get("push_hold", false))})
	var sc := 1.0
	if _reflex_on():
		for k in ["L", "R"]: sc -= RF_SCULL_LOST * clampf(float((reflex_out.get(k, {}) as Dictionary).get("w", 0.0)), 0.0, 1.0)
	# (r5 approach) the swim-off's pulls: what their hands swept this frame, and whether any is still to come or under way
	var pend := false
	if not _fl.is_empty():
		for sd in [-1.0, 1.0]:
			if float(_fl.on[sd]) < 0.0 or float(_fl.u[sd]) < 0.98: pend = true
	s.feel_body(_breath_wave(), palms, _limb_recoil(pose, palms, s), sc, {"swept": _fl_swept, "dt": _hd_dt, "pending": pend})
	_fl_swept = 0.0
	if people_swim and stroke_drives: s.feel_stroke(ps_w, _as_u, _as_rate); s.feet_share = FootWater.SHARE if feet_work else 0.0; s.jets = jets_push; s.heft = turn_heft; s.feel_turn(scull.alone(), scull.push); s.ways = ways_on; s.feel_way(ways.w, ways.push / maxf(ways.w, 0.01))
	if people_swim and feet_work and rest_sinks: s.rest_kicks = true; s.feel_rest(float(foot_water.mix[3]) * float(foot_water.work) if foot_water.work > 0.0 else 0.0, foot_water.push / FootWater.EVEN)

## (living hover) her limbs' momentum against her trunk changed since the last frame (m/s, as a share of her whole
## body's: segment mass shares, Dempster), for the motor's recoil (m02 feel_body): a limb swung one way moves the trunk
## the other (her centre of mass does not move by her own limbs). Upper arm, forearm and hand, thigh, shin, foot and
## head, each at its middle, against the pelvis; an arm whose palm rests on the sand is the sand's, not counted (nor the
## frame it lands or lifts)
const RECOIL_SEGS := [["upperarm_", "lowerarm_", 0.028], ["lowerarm_", "hand_", 0.022], ["thigh_", "calf_", 0.100], ["calf_", "foot_", 0.0465], ["foot_", "ball_", 0.0145]]
const FW_DECAY := 0.4             # s: (living hover) the drawn leg float dies out over this as she takes her trim near the sand (m02 floor_trim; JUDGEMENT: a slow leg swing damped by the water within about a second, done before her legs fold)
var _fw_still := 0.0             # 0..1: how far the drawn leg float has died out in her trim
var _rc_prev := {}               # segment -> [offset from the pelvis, velocity] last frame
func _limb_recoil(pose: Dictionary, palms: Array, s) -> Vector3:
	if not pose.has("skel") or _hd_dt <= 1e-5: return Vector3.ZERO
	var sk: Dictionary = pose.skel
	var pel: Vector3 = (sk["pelvis"] as Transform3D).origin
	var now := {}
	for sd in ["l", "r"]:
		var planted: bool = palms[0 if sd == "l" else 1].on
		for sg in RECOIL_SEGS:
			if planted and (sg[0] as String).contains("arm"): continue
			var a: Vector3 = (sk[sg[0] + sd] as Transform3D).origin; var b: Vector3 = (sk[sg[1] + sd] as Transform3D).origin
			now[sg[0] + sd] = [0.5 * (a + b) - pel, float(sg[2])]
	now["head"] = [(sk["head"] as Transform3D).origin - pel, 0.08]
	var dp := Vector3.ZERO
	var nxt := {}
	for k in now:
		var off: Vector3 = now[k][0]
		var v := Vector3.ZERO
		var have_v := false
		if _rc_prev.has(k):
			v = (off - (_rc_prev[k][0] as Vector3)) / _hd_dt; have_v = true
			if _rc_prev[k][1] != null: dp += (v - (_rc_prev[k][1] as Vector3)) * float(now[k][1])
		nxt[k] = [off, v if have_v else null]
	_rc_prev = nxt
	return dp

# ---------------------------------------------------------------- rest and ride (rest-ride thread)
## Seated, lying and riding: the motor's body activity (core/m02_motor/body_act.gd, swimmer.act) says what she is
## doing; the poses are core/m04_body/pose_rest.gd and pose_ride.gd (Thalassa ikSolvePelagosRestPose /
## ikSolveCreatureRidePose). Every change between two poses goes through blend_chain (bone lengths held, no pops).
const PoseRest := preload("res://core/m04_body/pose_rest.gd")
const PoseRide := preload("res://core/m04_body/pose_ride.gd")
const BodyAct := preload("res://core/m02_motor/body_act.gd")
var _rest = PoseRest.new(null)
var _ride = PoseRide.new(null)
var _act := {}                # per activity: kind, phase seen last step, snapshots, foot targets
var _last_raw = null          # the last walk / swim pose before the skeleton pass (a transition starts from it)
var _hold_w := 0.0

func _act_live(s) -> bool:
	if thalassa_exact: return false
	var a = s.get("act")
	return a != null and a.kind != ""

func _update_act(dt: float, s, total_time: float, env: Dictionary, sense) -> Dictionary:
	var n := ceili(dt / MAX_STEP) if dt > MAX_STEP else 1
	var pose := {}
	_rest.rig = self
	_ride.rig = self
	for i in n:
		pose = _act_step(dt / n, s, total_time - dt * float(n - 1 - i) / n, env, sense)
	_rest.rig = null
	_ride.rig = null
	_hold_w = clampf(pose.get("holdW", 0.0), 0.0, 1.0)
	pose = _reflex_step(pose, clampf(dt, 0.0, 0.25), s, env, true)     # (reflex) suppressed: any reflex lets go
	pose = _skeleton(pose, clampf(dt, 0.0, 0.25), s, env)     # (skeleton dt FIX) the whole frame
	_hold_w = 0.0
	return pose

func _act_step(dt: float, s, t: float, env: Dictionary, sense) -> Dictionary:
	var a = s.act
	if _act.get("kind", "") != a.kind:
		_act = {"kind": a.kind, "phase": ""}
	var first: bool = _act.phase != a.phase
	_act.phase = a.phase
	if a.kind == "rest": return _rest_step(dt, a, s, t, env, sense, first)
	if a.kind == "aboard": return _aboard_step(dt, a.aboard, s, t, env, sense)
	return _ride_step(dt, a, s, t, env, sense, first)

## In a small sub (core/m09_vessel/aboard.gd): swimming to its door, up through it into the seat, seated with her hands on the sticks, and out again.
func _aboard_step(dt: float, ab, s, t: float, env: Dictionary, sense) -> Dictionary:
	var sw := _live_base(dt, s, t, env, sense)      # kept alive while she sits, so that she swims on from a pose that is hers
	var w: float = ab.sit_w()
	if w <= 0.0: return sw
	var o := {"feet": ab.feet(func(st: Transform3D, side: float) -> Vector3: return _rest.seat_foot(st, "stool", side, -INF)), "foot_ground": [1.0, 1.0],
		"look_yaw": ab.look_yaw, "look_pitch": ab.look_pitch, "hands": ab.hands()}
	var sit: Dictionary = _rest.solve_seat(dt, ab.seat_xf(), "stool", t, o)
	if w < 1.0: sit = blend_chain(sw, sit, w, {"mode": "aboard", "legs_local": true, "hands_local": true})
	sit.holdW = w
	return sit

func _live_base(dt: float, s, t: float, env: Dictionary, sense) -> Dictionary:
	_pd_frame = dt
	var p := _update_swim_step(dt, s, null, t, env, sense)
	_last_raw = p
	return p

static func _snap(p: Dictionary) -> Dictionary:
	var c := p.duplicate(true)
	c.erase("skel")
	return c

func _floor_at(env: Dictionary, p: Vector3) -> float:
	var f = env.get("floor_height")
	return f.call(p.x, p.z) if f != null else -INF

func _rest_step(dt: float, a, s, t: float, env: Dictionary, sense, first: bool) -> Dictionary:
	var sp: Dictionary = a.spec
	var seat: Transform3D = sp.seat
	var kind: String = sp.kind
	match a.phase:
		"approach", "turn":
			var lp := _live_base(dt, s, t, env, sense)
			_act.pre = _snap(lp)     # before the skeleton pass (it re-applies the girdle itself)
			return lp
		"handoff":
			# her standing snapshot -> the live walk pose: same eye, same planted feet (the walk was frozen under the act)
			var w := _live_base(dt, s, t, env, sense)
			return blend_chain(_act.snap, w, BodyAct.quintic(a.u()), {"mode": "rest_stand_up"})
	if not _act.has("snap"):
		# the walk pose she was in when the act took over (before the skeleton pass: it re-applies the girdle itself)
		_act.snap = _act.pre if _act.has("pre") else _snap(_live_base(dt, s, t, env, sense))
		var feet := []
		for side: float in [-1.0, 1.0]:
			var f0: Vector3 = _rest.seat_foot(seat, kind, side, -INF)
			feet.append(_rest.seat_foot(seat, kind, side, _floor_at(env, f0)))
		_act.seat_feet = feet
		_act.snap_feet = [_act.snap.legL.ik.eff, _act.snap.legR.ik.eff]
		_rest.duck_init = false
	var duck: float = _rest.duck_for(dt, seat, env)
	var look := {"look_yaw": a.look_yaw, "look_pitch": a.look_pitch, "duck": duck}
	match a.phase:
		"sit", "stand":
			var x: float = a.u() if a.phase == "sit" else 1.0 - a.u()
			return _sit_blend(dt, x, seat, kind, t, look, "rest_sit_down" if a.phase == "sit" else "rest_stand_up")
		"seated":
			var o := look.duplicate()
			o.feet = _act.seat_feet
			o.foot_ground = _seat_ground()
			return _rest.solve_seat(dt, seat, kind, t, o)
		"lie", "rise", "lying":
			if a.phase == "lie" and first: _rest.reset_lie()
			var lie: Transform3D = sp.get("lie", seat)
			var pil: Transform3D = sp.get("pillow", lie)
			var L: Dictionary = _rest.solve_lie(dt, lie, pil, t, {"look_yaw": a.look_yaw * 0.8, "look_pitch": a.look_pitch * 0.5})
			if a.phase == "lying": return L
			var x2: float = a.u() if a.phase == "lie" else 1.0 - a.u()
			var o2 := look.duplicate()
			o2.feet = _act.seat_feet
			o2.foot_ground = _seat_ground()
			var S: Dictionary = _rest.solve_seat(dt, seat, kind, t, o2)
			return _lie_blend(x2, S, L, seat, lie, env)
	return _rest.solve_seat(dt, seat, kind, t, look)

func _seat_ground() -> Array:
	var out := []
	for i in 2:
		var f: Vector3 = _act.seat_feet[i]
		out.append(1.0 if f.y < _act.snap_feet[i].y + 0.03 else 0.0)
	return out

## Walk pose -> seated at sit progress x (the stand-up runs it backwards): the pelvis goes back and down with the
## motor's eye (body_act.sit_lower), the trunk hinges forward over the hips and back up, the feet stay planted and
## then move to where they rest when seated (a short step, or lifting off the floor under a high seat).
func _sit_blend(dt: float, x: float, seat: Transform3D, kind: String, t: float, look: Dictionary, mode: String) -> Dictionary:
	var w := BodyAct.sit_lower(x)
	var feet := []
	var fws := []
	var up := seat.basis.y.normalized()
	for i in 2:
		var fw := BodyAct.quintic((x - 0.40 - 0.08 * i) / 0.5)
		fws.append(fw)
		var a0: Vector3 = _act.snap_feet[i]
		var b0: Vector3 = _act.seat_feet[i]
		feet.append(a0.lerp(b0, fw) + up * (0.03 * sin(PI * fw)))
	var o := look.duplicate()
	o.feet = feet
	var g := _seat_ground()
	o.foot_ground = [lerpf(1.0, g[0], fws[0]), lerpf(1.0, g[1], fws[1])]
	var S: Dictionary = _rest.solve_seat(dt, seat, kind, t, o)
	var p := blend_chain(_act.snap, S, w, {"feet": feet, "feet_w": fws, "lean": 0.32 * sin(PI * w), "mode": mode})
	p.holdW = w
	return p

## Seated on the bunk's edge -> lying (rise: backwards). The trunk tips sideways onto the pillow side, then rolls
## onto its back (two rotations: a single slerp swings the chest out over the aisle first, and from sitting up
## the head would pass higher than seated, into a low upper bunk), pivoting on the head-side hip where it sits on
## the mattress. The legs are blended in the turning pelvis's frame (curled, then knees up as she rolls onto her
## back), so they keep their shape and never cross.
## ADAPT: Thalassa has no bunk transition (it cuts to the lying pose under the camera glide).
func _lie_blend(x: float, S: Dictionary, L: Dictionary, seat: Transform3D, lie: Transform3D, env := {}) -> Dictionary:
	var U := seat.basis.y.normalized()
	# toward the lying trunk as it is (inclined on the pillow), not the bare mattress axis
	var H: Vector3 = ((L.neckPos as Vector3) - (L.pelvisPos as Vector3)).normalized()
	var a1 := U.cross(H)
	var r1_full := Basis()
	if a1.length() > 1e-4: r1_full = Basis(a1.normalized(), U.angle_to(H))
	var back1 := r1_full * seat.basis.z.normalized()
	var want_back: Vector3 = L.bodyBack
	want_back = (want_back - H * want_back.dot(H)).normalized()
	var beta := atan2(H.dot(back1.cross(want_back)), back1.dot(want_back))
	var s1 := BodyAct.quintic(x / 0.65)
	var s2 := BodyAct.quintic((x - 0.25) / 0.75)
	var r1 := Basis(a1.normalized(), U.angle_to(H) * s1) if a1.length() > 1e-4 else Basis()
	var rot := Basis(H, beta * s2) * r1
	var w := BodyAct.quintic(x)
	var pa: Vector3 = S.pelvisPos
	var hip_head: Vector3 = S.hipL if (S.hipL - S.hipR).dot(H) > 0.0 else S.hipR
	var pivot: Vector3 = hip_head - U * 0.07
	var Sp: Dictionary = S.duplicate(true)
	_shift(Sp, pivot + rot * (pa - pivot) - pa)
	# the elbows tuck in front of her chest while she is over on her side (left to point out, the lower one would
	# go through the mattress)
	var front: Vector3 = -(rot * seat.basis.z.normalized())
	# (r6 elbows: on an arm still along her flank that pole is a backward elbow, B50/B97: blend_chain keeps it anatomical)
	var out := blend_chain(Sp, L, w, {"rot_a": rot, "legs_local": true, "mode": "rest_lie_down",
		"elbow_dir": (front + U * 0.3).normalized(), "elbow_w": 0.85 * sin(PI * clampf(x / 0.9, 0.0, 1.0))})
	_curl_under(out, env)
	_lift_feet(out, env, x)
	return out

## Feet that the blend would swing through the furniture (a sole grazing the mattress as the legs come up) are lifted
## onto what is under them, the leg re-solved in its own bend plane (the lift follows the overlap: no steps).
const LIFT_GO := Vector2(0.0, 0.5)      # of the way down, or up again
func _lift_feet(p: Dictionary, env: Dictionary, x: float) -> void:
	if env.get("floor_height") == null: return
	for k in ["legL", "legR"]:
		var lg: Dictionary = p[k]
		var ik: Dictionary = lg.ik
		var fin: Transform3D = lg.finMat
		var need := 0.0; var near := 0.0
		for e in sole_pts:
			var q: Vector3 = fin * e
			for o in [Vector2.ZERO, Vector2(0.03, 0), Vector2(-0.03, 0), Vector2(0, 0.03), Vector2(0, -0.03)]:     # an edge seen 3 cm early
				var fy := _floor_at(env, q + Vector3(o.x, 0, o.y))
				if is_finite(fy) and fy < (ik.root as Vector3).y + 0.05: need = maxf(need, fy + 0.004 - q.y)
			for r_: float in [0.1, 0.2, 0.3]:
				for o: Vector2 in [Vector2(r_, 0), Vector2(-r_, 0), Vector2(0, r_), Vector2(0, -r_)]:
					var fy := _floor_at(env, q + Vector3(o.x, 0, o.y))
					if is_finite(fy) and fy < (ik.root as Vector3).y + 0.05: near = maxf(near, fy + 0.004 - q.y)
		# (2 Jan: seen 3 cm before the edge the boot went up by 11 cm in one tick: lying down she lifts it from the start, as high as what she lies down on)
		need = maxf(need, near * smoothstep(LIFT_GO.x, LIFT_GO.y, x))
		if need <= 0.0: continue
		var hip: Vector3 = ik.root
		var line: Vector3 = (ik.eff as Vector3) - hip
		var kn: Vector3 = (ik.mid as Vector3) - hip
		var bend: Vector3 = kn - line.normalized() * kn.dot(line.normalized())
		var tgt: Vector3 = (ik.eff as Vector3) + Vector3(0, need, 0)
		var nik := BM.two_bone(hip, tgt, (ik.mid as Vector3) + bend.normalized() * 0.2, thigh_len, shin_len, 0.992, 0.04, 132.0)
		var lg2 := lg.duplicate()
		lg2.ik = nik
		lg2.finMat = Transform3D(fin.basis, nik.eff)
		p[k] = lg2

## ADAPT (low bunk): lying back from sitting passes the trunk upright; under a low upper bunk the spine curls
## forward about the waist (as the seated duck) by the least angle that keeps the skull 0.13 m clear. The angle is
## found by bisection on the clearance (continuous as the pose moves, no steps).
const CURL_CLEAR := 0.13
func _curl_under(p: Dictionary, env: Dictionary) -> void:
	var q = env.get("nearest_surface")
	if q == null: return
	var W: Vector3 = p.waistPos
	var X: Vector3 = (p.chestMat.basis.x as Vector3).normalized()
	var skull0: Vector3 = (p.headMat as Transform3D) * head_pt(Vector3(0, 0.10, 0))     # (lever 1) the skull's centre on this body's head
	# only a ceiling counts (not the mattress under a lying head, nor the head board beside it)
	var ceiling := func(_pt: Vector3, n: Vector3) -> bool: return n.y < -0.5
	var clear := func(a: float) -> float:
		var sk: Vector3 = W + Basis(X, -a) * (skull0 - W)
		var hit: Dictionary = q.call(sk, CURL_CLEAR + 0.02, ceiling)
		if hit.is_empty(): return 1.0
		return float(hit.dist) - CURL_CLEAR
	if clear.call(0.0) >= 0.0: return
	var hi := 0.0
	while hi < 1.2 and clear.call(hi) < 0.0: hi += 0.15
	hi = minf(hi, 1.2)
	var lo := maxf(0.0, hi - 0.15)
	for _i in 10:
		var mid := (lo + hi) * 0.5
		if clear.call(mid) < 0.0: lo = mid
		else: hi = mid
	var R := Basis(X, -hi)
	var rot := func(v: Vector3) -> Vector3: return W + R * (v - W)
	for k in ["chestPos", "neckPos", "shoulderL", "shoulderR", "clavicleL", "clavicleR"]: p[k] = rot.call(p[k])
	for k in ["chestMat", "headMat", "handLMat", "handRMat", "torchMat"]:
		p[k] = Transform3D(R * (p[k] as Transform3D).basis, rot.call((p[k] as Transform3D).origin))
	for k in ["armL", "armR"]:
		var A: Dictionary = (p[k] as Dictionary).duplicate()
		for j in ["root", "mid", "eff"]: A[j] = rot.call(A[j])
		if A.has("bendAxis"): A.bendAxis = R * (A.bendAxis as Vector3)
		p[k] = A
	var hm: Dictionary = (p.headMotion as Dictionary).duplicate()
	hm.pos = rot.call(hm.pos)
	hm.fwd = R * (hm.fwd as Vector3)
	p.headMotion = hm
	p.bodyAxisY = ((p.neckPos as Vector3) - (p.pelvisPos as Vector3)).normalized()

func _ride_step(dt: float, a, s, t: float, env: Dictionary, sense, first: bool) -> Dictionary:
	var prev_swim = _last_raw
	# (motion10 r2, mode pitch both ways; critique r1 N4, B51d f10-f22: "ride mount tips upright to prone in about 10
	# frames", 194 deg/s over 0.1 s) ROOT: the latch drew blend_chain(the float, the ride pose, its weight): the weight
	# was the turn, whatever she had to turn, in the latch's one time. Taking hold, the one trunk pitch goes on from the
	# float's, pitch and rate, and is pulled to the ride pose's own by the same hips as everywhere (_mp_pull, at
	# MP_RD_RATE at most; the latch lasts as long as that takes, m02 body_act LATCH_TURN). The swim pose under the
	# latch's blend is drawn at it (_mp_hold), and the blend's trunk is hinged over her hips to it (below; her hands the
	# blend's own in the world, lean_hold), so the weight carries her to the creature, her hands to its grips and her
	# legs into its wake, and no pitch. What is left of the turn when the latch ends (and the pose's own motion on the
	# creature, which the pull trails) is brought to nothing holding on (_mp_rf). Then the ride pose as it is (round
	# 1's carry, below)
	var mp_live: bool = not thalassa_exact and not mode_pitch_fault and not mode_entry_fault and s.has_method("feel_attitude")
	if mp_live and first and a.phase == "latch":
		_mp_rd = true; _mp_off = false; _mp_on = false; _mp_slave = false
		# (from the trunk as it was drawn: the swim pose's pitch and the layers that ride on it)
		_mp_x = _mp_pitch_of(prev_swim, BM.fwd(body_yaw, 0.0)) if prev_swim != null else body_pitch
		_mp_v = pitch_spring.vel; _mp_acc = 0.0
		_mp_ride = NAN; _mp_ride_v = 0.0; _mp_ride_r = 0.0; _mp_cw = 0.0
	var rf_new: bool = mp_live and _mp_rd and a.phase == "ride"     # (held: what is left of the turn, on the creature)
	if rf_new: _mp_rf = MP_RF_T
	if not mp_live or a.phase != "latch": _mp_rd = false
	if not mp_live or a.phase != "ride": _mp_rf = 0.0
	if _mp_rd and is_finite(_mp_ride): _mp_pull(dt, _mp_ride, _mp_ride_v * (1.0 - _mp_cw), MP_RD_RATE)
	if _mp_rd: _mp_hold = true
	var sw := _live_base(dt, s, t, env, sense)
	_mp_hold = false
	if not _act.has("begun"):
		_act.begun = true
		var gl := PoseRide.grip(a.rider, a.slot, a.slot_class, -1, a.ride_side)
		var gr := PoseRide.grip(a.rider, a.slot, a.slot_class, 1, a.ride_side)
		_ride.begin(prev_swim if prev_swim != null else sw, s.vel, gl.pos, gr.pos)
	var R: Dictionary = _ride.solve(dt, a, s, t, env)
	if not mode_pitch_fault and s.has_method("feel_attitude"):
		# (motion10 r1, mode pitch; critique r0 fault 1, B51d f853-f861: "dolphin ride release snaps upright in 8 frames")
		# ROOT: through a ride the motor's attitude stood frozen where she floated before the latch (an upright hover) and
		# the swim pose under the ride was drawn at it, so letting go blended the prone ride pose to an upright float in
		# the release's 0.82 s (250 deg/s). Held, her attitude is what the creature gives her: the motor is told it and
		# the one trunk pitch is set to it, so she lets go lying as she rode, and the water takes her on from there
		# (streamlined at the creature's speed: the stream holds her line, and she rises as she slows, m02 attitude)
		var th := _mp_pitch_of(R, BM.fwd(body_yaw, 0.0))
		if _mp_rd or _mp_rf > 0.0:
			# (r2) coming round to the ride pose's pitch (its rate over ML_VTAU: the creature moves once a frame and the
			# rig may step twice in it): the motor is told the pitch she has
			var th0 := _mp_ride
			var raw := clampf(BM.wrap_pi(th - _mp_ride) / dt, -MP_RATE, MP_RATE) if (is_finite(_mp_ride) and dt > 1e-5) else 0.0
			_mp_ride_v = lerpf(_mp_ride_v, raw, 1.0 - exp(-dt / ML_VTAU))
			var r2 := (raw + _mp_ride_r) * 0.5     # (over two steps: a frame's two)
			_mp_ride_r = raw
			_mp_ride = th
			if _mp_rf > 0.0:
				# (the latch is over and she holds on: the ride pose is the creature's from here, and what her trunk still
				# is apart from it, in place and in speed, is brought to nothing over MP_RF_T, as the legs' is: _ml_go)
				# Set against the pose as it was a step ago, which her pitch was carried with to here (below): no rate of
				# the creature's is read
				var rr := r2 if ride_lean_fault else _mp_ride_v
				if rf_new:
					if ride_lean_fault or not is_finite(th0):
						_mp_e = BM.wrap_pi(_mp_x + _mp_v * dt - th); _mp_ev = _mp_v - r2
					else:
						_mp_e = BM.wrap_pi(_mp_x - th0) + _mp_v * dt; _mp_ev = _mp_v
				else:
					var rem := _mp_rf + dt
					var q2 := rem * rem
					var a5 := -(_mp_acc * q2 + _mp_ev * (6.0 * rem) + _mp_e * 12.0) / (2.0 * q2 * q2 * rem)
					var a4 := (_mp_acc * (3.0 * q2) + _mp_ev * (16.0 * rem) + _mp_e * 30.0) / (2.0 * q2 * q2)
					var a3 := -(_mp_acc * (3.0 * q2) + _mp_ev * (12.0 * rem) + _mp_e * 20.0) / (2.0 * q2 * rem)
					var e1 := ((((a5 * dt + a4) * dt + a3) * dt + _mp_acc * 0.5) * dt + _mp_ev) * dt + _mp_e
					var v1 := (((a5 * (5.0 * dt) + a4 * 4.0) * dt + a3 * 3.0) * dt + _mp_acc) * dt + _mp_ev
					_mp_acc = ((a5 * (20.0 * dt) + a4 * 12.0) * dt + a3 * 6.0) * dt + _mp_acc
					_mp_e = e1; _mp_ev = v1
				_mp_rf -= dt
				if _mp_rf <= 1e-6: _mp_rf = 0.0; _mp_e = 0.0; _mp_ev = 0.0; _mp_acc = 0.0
				_mp_x = th + _mp_e; _mp_v = rr + _mp_ev
			elif _mp_rd and not ride_lean_fault:
				# (B51h at 120 Hz: J15 her head in the creature 0.4 s after the latch; B51f at 20 Hz: J137 -657 deg/s2 the
				# tick the latch ends) ROOT: through the latch her pitch was pulled round to the ride pose's in the WORLD,
				# by her hips alone (MP_ACC), while the creature she is taking hold of pitches under her as it swims (60
				# deg/s within 0.15 s, B51h): the pull trailed it, the latch ended with her trunk 6-13 deg under or over
				# the pose (under: into the creature's back), and what was left was set out from a rate of the creature's
				# pitch read over two rig steps, which is a stair's where the rig steps three times a frame (20 Hz). As
				# her hands take hold (the blend's weight, the one that brings them to the grips) the creature carries
				# her: its pitch's change is hers by that share, and her hips pull round what is left against it. So at
				# the latch's end her pitch moves with the creature's, and what is left is hers against it, no rate read
				_mp_cw = BodyAct.quintic(a.u())
				if is_finite(th0): _mp_x += _mp_cw * BM.wrap_pi(th - th0)
			var v_all := _mp_v + (_mp_cw * _mp_ride_v if _mp_rd else 0.0)
			s.feel_attitude(_mp_x, v_all, _mp_rf > 0.0, s.yaw)
			pitch_spring.val = _mp_x; pitch_spring.vel = v_all; body_pitch = _mp_x
			_sf_pitch_tgt = NAN; _sf_pitch_att = NAN; _sf_pitch_tv = 0.0
			if _mp_rf > 0.0: R = _mp_hinge_held(R, _mp_e)
		elif a.phase == "ride":
			var rate := clampf(BM.wrap_pi(th - _mp_ride) / dt, -MP_RATE, MP_RATE) if (is_finite(_mp_ride) and dt > 1e-5) else 0.0
			_mp_ride = th
			s.feel_attitude(th, rate, true, s.yaw)
			pitch_spring.val = th; pitch_spring.vel = rate; body_pitch = th
			_sf_pitch_tgt = NAN; _sf_pitch_att = NAN; _sf_pitch_tv = 0.0
		else:
			if a.phase == "release" and first and is_finite(_mp_ride): s.feel_attitude(s.att_pitch, 0.0, true, s.yaw)
			_mp_ride = NAN
	match a.phase:
		"latch":
			# FIX (Thalassa pops at both ends of a ride): its ride pose takes the creature's frame from the first latch
			# frame and the swim pose comes back at the last release frame; both are blended here
			var lo := {"mode": "ride_latch", "legs_local": true, "hands_local": true, "lean_hold": _mp_rd}
			var p := blend_chain(sw, R, BodyAct.quintic(a.u()), lo)
			if _mp_rd:
				# (r2) the blend's trunk at the one trunk pitch, which is the ride pose's own as the latch ends
				lo["lean"] = BM.wrap_pi(_mp_pitch_of(p, BM.fwd(body_yaw, 0.0)) - _mp_x)
				p = blend_chain(sw, R, BodyAct.quintic(a.u()), lo)
			p.holdW = R.holdW
			p.grips = R.grips
			_ride_legs_clear(p, PoseRide.ride_env(a.rider, env))
			return p
		"release":
			# FIX: the ride pose stays on the creature while the motor glides her off it (Thalassa left the body behind
			# the camera): it is carried with her eye
			if first: _act.rel_off = s.pos - a.anchor
			_shift(R, s.pos - a.anchor - _act.get("rel_off", Vector3.ZERO))
			var p2 := blend_chain(sw, R, 1.0 - BodyAct.quintic(a.u()), {"mode": "ride_release", "legs_local": true, "hands_local": true})
			p2.holdW = R.holdW
			_ride_legs_clear(p2, PoseRide.ride_env(a.rider, env))
			return p2
	return R

## (Route A lever 1b) latching and letting go, the drawn legs are a blend of the swim pose's (which knows nothing of the
## creature) and the ride pose's (cleared of it where it holds on; letting go, carried off it with her eye while the
## creature swims on past her trailing feet). The measured girl's longer legs (0.706 m, Thalassa 0.680) met the whale
## shark's tail fin letting go (stress J15 foot, B54a 120 Hz, 10 mm) and the turtle's flipper latching (B53a 120 Hz,
## 32 mm). Each blended foot (ankle, the sole's middle, toe) is pushed out of the creature and the leg re-solved.
func _ride_legs_clear(p: Dictionary, renv: Dictionary) -> void:
	if thalassa_exact: return
	for k in ["legL", "legR"]:
		var lg: Dictionary = p[k]
		var ik: Dictionary = lg.ik
		var fm: Transform3D = lg.finMat
		var d := Vector3.ZERO
		for pr in [[ik.eff, 0.054], [fm * Vector3(0, 0.08, -0.02), 0.034], [ik.eff + (lg.finDir as Vector3) * 0.135, 0.044]]:
			var dd: Vector3 = push_clear(pr[0], pr[1], renv, 0.30) - (pr[0] as Vector3)
			if dd.length() > d.length(): d = dd
		if d.length() < 0.002: continue
		var hip: Vector3 = ik.root
		var nik := BM.two_bone(hip, (ik.eff as Vector3) + d, (ik.mid as Vector3) + d, thigh_len, shin_len, 0.992, 0.04, 132.0)
		p[k] = {"ik": nik, "finMat": Transform3D(fm.basis, nik.eff), "finDir": lg.finDir}

static func _shift(p: Dictionary, off: Vector3) -> void:
	if off.length() < 1e-7: return
	for k in ["chestPos", "pelvisPos", "neckPos", "waistPos", "shoulderL", "shoulderR", "hipL", "hipR", "clavicleL", "clavicleR"]:
		p[k] += off
	for k in ["headMat", "chestMat", "pelvisMat", "handLMat", "handRMat", "torchMat"]:
		p[k] = Transform3D(p[k].basis, p[k].origin + off)
	for k in ["armL", "armR"]:
		for q in ["root", "mid", "eff"]: p[k][q] += off
	for k in ["legL", "legR"]:
		for q in ["root", "mid", "eff"]: p[k].ik[q] += off
		p[k].finMat = Transform3D(p[k].finMat.basis, p[k].finMat.origin + off)
	p.headMotion.pos += off

static func _dir_slerp(a: Vector3, b: Vector3, t: float) -> Vector3:
	var la := a.length(); var lb := b.length()
	if la < 1e-6 or lb < 1e-6: return a.lerp(b, t)
	var an := a / la; var bn := b / lb
	var d := clampf(an.dot(bn), -1.0, 1.0)
	var r: Vector3
	if d > 0.9995: r = an.lerp(bn, t).normalized()
	elif d < -0.9995:
		var ax := an.cross(Vector3.UP if absf(an.y) < 0.9 else Vector3.RIGHT).normalized()
		r = Basis(ax, PI * t) * an
	else: r = an.slerp(bn, t)
	return r * lerpf(la, lb, t)

## a leg's shin frame from its solved chain (y along the shin, x the knee's hinge), for a foot frame held against it
static func _shin_basis(ik: Dictionary) -> Basis:
	var y: Vector3 = ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized()
	var th: Vector3 = (ik.mid as Vector3) - (ik.root as Vector3)
	var x: Vector3 = ik.bendAxis if ik.has("bendAxis") else th.cross(y)
	x -= y * x.dot(y)
	if x.length() < 1e-4: x = y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))

static func _bslerp(a: Basis, b: Basis, t: float) -> Basis:
	return Basis(a.orthonormalized().get_rotation_quaternion().slerp(b.orthonormalized().get_rotation_quaternion(), t))

## Blend two full poses at weight t (0 = a, 1 = b) keeping every bone rigid: the pelvis moves, each spine segment
## turns (slerp) at its own length, the chest / pelvis / head / hand / foot frames slerp, shoulders and hips ride their
## frames, and the arms and legs are re-solved to blended targets (hands in the chest's frame, feet in the world) with
## blended bend directions. o: rot_a (Basis: a's trunk turned about its pelvis first), feet [L, R] (world ankle
## targets), feet_w [l, r] (foot frame weights), lean (rad: trunk hinged forward over the hips), knee_dir / knee_w
## (world direction the knees are turned toward, and how far), elbow_dir / elbow_w (the same for the elbows), legs_local (free legs: ankles blended in the pelvis's
## frame), hands_local (free hands, a ride: each hand's frame blended against its forearm; a hand that lies on a
## surface, the bunk, keeps the world's), mode, reach (Vector4: arm and leg, soft_reach and soft_margin of two_bone; a blend
## that comes and goes over poses with straight limbs needs them as straight, or its first tick bends them all at once).
func blend_chain(a: Dictionary, b: Dictionary, t_raw: float, o := {}) -> Dictionary:
	var t := clampf(t_raw, 0.0, 1.0)
	var ra: Basis = o.get("rot_a", Basis())
	var rch: Vector4 = o.get("reach", Vector4(0.985, 0.04, 0.992, 0.04))     # how straight arms and legs may get, and how softly (two_bone)
	var pa: Vector3 = a.pelvisPos
	var pelvis: Vector3 = a.pelvisPos.lerp(b.pelvisPos, t)
	var waist: Vector3 = pelvis + _dir_slerp(ra * (a.waistPos - a.pelvisPos), b.waistPos - b.pelvisPos, t)
	var chest: Vector3 = waist + _dir_slerp(ra * (a.chestPos - a.waistPos), b.chestPos - b.waistPos, t)
	var ca := _bslerp(ra * a.chestMat.basis.orthonormalized(), Basis(), 0.0)
	var cbb: Basis = b.chestMat.basis.orthonormalized()
	var cb := _bslerp(ca, cbb, t)
	var pb := _bslerp(ra * a.pelvisMat.basis.orthonormalized(), b.pelvisMat.basis.orthonormalized(), t)
	var neck: Vector3 = chest + cb * _dir_slerp(ca.transposed() * (ra * (a.neckPos - a.chestPos)), cbb.transposed() * (b.neckPos - b.chestPos), t)
	var hoff: Vector3 = cb * (ca.transposed() * (ra * (a.headMat.origin - a.neckPos))).lerp(cbb.transposed() * (b.headMat.origin - b.neckPos), t)
	var hb := _bslerp(ra * a.headMat.basis.orthonormalized(), b.headMat.basis.orthonormalized(), t)
	var head_o := neck + hoff
	var sh := {}
	for k in ["shoulderL", "shoulderR"]:
		sh[k] = chest + cb * (ca.transposed() * (ra * (a[k] - a.chestPos))).lerp(cbb.transposed() * (b[k] - b.chestPos), t)
	var pab: Basis = ra * a.pelvisMat.basis.orthonormalized()
	var pbb: Basis = b.pelvisMat.basis.orthonormalized()
	var hips := {}
	for k in ["hipL", "hipR"]:
		hips[k] = pelvis + pb * (pab.transposed() * (ra * (a[k] - pa))).lerp(pbb.transposed() * (b[k] - b.pelvisPos), t)
	# arm targets and bend directions in the chest frame
	var arm_t := {}
	for k in ["armL", "armR"]:
		var A: Dictionary = a[k]; var B: Dictionary = b[k]
		var ta: Vector3 = ca.transposed() * (ra * (A.eff - a.chestPos))
		var tb: Vector3 = cbb.transposed() * (B.eff - b.chestPos)
		var qa: Vector3 = ca.transposed() * (ra * (A.mid - A.root))
		var qb: Vector3 = cbb.transposed() * (B.mid - B.root)
		arm_t[k] = [ta.lerp(tb, t), _dir_slerp(qa, qb, t)]
	# lean: the trunk hinged forward over the hips (about her right)
	var lean: float = o.get("lean", 0.0)
	# (motion10 r2) lean_hold: the hands are b's in the world by the blend's weight, whatever the lean (taking hold of a
	# creature her hands reach its grips while her trunk is still coming round behind them)
	var lean_hold: float = t if o.get("lean_hold", false) else 0.0
	var chest0 := chest; var cb0 := cb
	var sh0: Dictionary = sh.duplicate()
	if absf(lean) > 1e-5:
		var lr := Basis(pb.x.normalized(), -lean)
		waist = pelvis + lr * (waist - pelvis)
		chest = pelvis + lr * (chest - pelvis)
		neck = pelvis + lr * (neck - pelvis)
		head_o = pelvis + lr * (head_o - pelvis)
		cb = lr * cb
		hb = lr * hb
		for k in sh: sh[k] = pelvis + lr * (sh[k] - pelvis)
	var arms := {}
	var hands := {}
	for k in ["armL", "armR"]:
		var s_: Vector3 = sh["shoulderL" if k == "armL" else "shoulderR"]
		var tgt: Vector3 = chest + cb * arm_t[k][0]
		if lean_hold > 0.0: tgt = tgt.lerp(chest0 + cb0 * arm_t[k][0], lean_hold)
		if o.has("reach"):      # (girl's swim) from a reach ahead to the trail and back a hand goes round her shoulder, by the front, never through it
			var va: Vector3 = ca.transposed() * (ra * ((a[k].eff as Vector3) - a[k].root)); var vb: Vector3 = cbb.transposed() * ((b[k].eff as Vector3) - b[k].root)
			var na := va.normalized(); var nb := vb.normalized(); var fl_ = o.get("floor"); var low := 0.0; var sx := -1.0 if k == "armL" else 1.0
			if fl_ != null: low = 1.0 - smoothstep(0.55, 0.85, s_.y - float(fl_.call(s_.x, s_.z)))      # (close over the sand: by the side)
			var mid_ := ((na + nb) * 0.5 + Vector3(0.5 * sx, 0.0, -1.0).lerp(Vector3(sx, 0.0, -0.2), low) * smoothstep(-0.3, 0.7, -na.dot(nb))).normalized()
			tgt = s_ + cb * (_dir_slerp(na, mid_, t * 2.0) if t < 0.5 else _dir_slerp(mid_, nb, t * 2.0 - 1.0)).normalized() * lerpf(va.length(), vb.length(), t)
			tgt = tgt.lerp(PeopleSwim.over(tgt, PeopleSwim.HAND_ROOM, o.get("floor")), smoothstep(0.0, 0.3, minf(t, 1.0 - t) * 2.0))      # (and not into the sand on the way)
		var edir: Vector3 = cb * arm_t[k][1]
		if o.has("reach"):      # (on that way round the elbow points out and back all along, or it changes sides where the arm is straight)
			edir = edir.normalized().lerp((cb * Vector3(-0.6 if k == "armL" else 0.6, -0.2, 0.7)).normalized(), smoothstep(0.0, 0.25, minf(t, 1.0 - t)) * 0.85)
		var ew: float = o.get("elbow_w", 0.0)
		if ew > 0.0: edir = _dir_slerp(edir.normalized(), o.elbow_dir, ew)     # elbows tucked toward a direction
		# (r6 elbows; B50a/b/c, B97 lying back on the bunk: the far arm's elbow 162-168 deg off its anatomical side, pointing
		# up off her belly with the forearm folded back down to her hip) ROOT: the lie-down's tuck (_lie_blend elbow_dir,
		# "in front of her chest" so the lower elbow keeps out of the mattress) is a front pole, right for a hand held in
		# front of her, and the lie-down lays it on arms still along her flank (the hands go from her thighs to beside her
		# hips): there a front pole is the elbow turned out of its socket. The pole is kept on the arm's anatomical side
		# where the chain solves the arm (BM.anat_pole: a tuck the arm allows is left as it is)
		var sgn_a := -1.0 if k == "armL" else 1.0
		var e_pole := BM.anat_pole(s_, tgt, s_ + edir, cb.x * sgn_a, cb.y, -cb.x.cross(cb.y))
		var ik := BM.two_bone(s_, tgt, e_pole, upper_arm_len, forearm_len, rch.x, rch.y, 142.0)
		arms[k] = ik
		var hk := "handLMat" if k == "armL" else "handRMat"
		var hbas := _bslerp(ra * a[hk].basis.orthonormalized(), b[hk].basis.orthonormalized(), t)
		if o.get("hands_local", false) and not thalassa_exact and not PoseRide.hand_cross_fault:
			# (motion10 r1) ROOT, the same as the free foot's below (drawn frames, a ride's release, B54b/c 7.97 s: the hand
			# turned 63 deg in one tick on main, 82-91 with her let go lying as she rode): the hand's frame was blended in
			# the WORLD, between two poses whose bodies point different ways. The blend took it the short way round between
			# two frames up to half a turn apart, through its own forearm (the wrist's range then turned it back to the
			# nearer stop), and where they passed half a turn apart the short way changed sides between two ticks. A free
			# hand belongs to its forearm: what is blended is the wrist's own bend (each pose's hand frame against its
			# forearm), laid on the forearm drawn
			# (motion10 r2, B51f: a latch that ends in the middle of the creature's turn, the hand 42-47 deg in the tick it
			# ends) with lean_hold the hand is b's in the world by the blend's weight, its frame as its place: the forearm
			# the wrist's bend is laid on is the one the trunk would give it without the lean, by that weight (riding, the
			# hand's frame is the grip's whatever is left of her turn: _mp_hinge_held)
			var fa := _shin_basis(ik)
			if lean_hold > 0.0 and absf(lean) > 1e-5 and not ride_lean_fault:
				var s0: Vector3 = sh0["shoulderL" if k == "armL" else "shoulderR"]
				var t0: Vector3 = chest0 + cb0 * arm_t[k][0]
				var ed0: Vector3 = cb0 * arm_t[k][1]
				if ew > 0.0: ed0 = _dir_slerp(ed0.normalized(), o.elbow_dir, ew)
				var ik0 := BM.two_bone(s0, t0, BM.anat_pole(s0, t0, s0 + ed0, cb0.x * sgn_a, cb0.y, -cb0.x.cross(cb0.y)), upper_arm_len, forearm_len, 0.985, 0.04, 142.0)
				fa = _bslerp(fa, _shin_basis(ik0), lean_hold)
			hbas = fa * _bslerp(_shin_basis(a[k]).transposed() * a[hk].basis.orthonormalized(), _shin_basis(b[k]).transposed() * b[hk].basis.orthonormalized(), t)
		if absf(lean) > 1e-5: hbas = Basis(pb.x.normalized(), -lean * (1.0 - lean_hold)) * hbas
		hands[hk] = Transform3D(hbas, ik.eff)
	var feet: Array = o.get("feet", [])
	var fws: Array = o.get("feet_w", [t, t])
	var legs := {}
	for i in 2:
		var k := "legL" if i == 0 else "legR"
		var A: Dictionary = a[k].ik; var B: Dictionary = b[k].ik
		var tgt: Vector3 = feet[i] if feet.size() == 2 else A.eff.lerp(B.eff, t)
		if o.get("legs_local", false):      # free legs (swimming / riding): the ankle blended in the pelvis's frame
			var la: Vector3 = pab.transposed() * (ra * (A.eff - pa))
			var lb: Vector3 = pbb.transposed() * (B.eff - b.pelvisPos)
			tgt = hips["hipL" if i == 0 else "hipR"] + pb * (la.lerp(lb, t) - (pab.transposed() * (ra * (a["hipL" if i == 0 else "hipR"] - pa))).lerp(pbb.transposed() * (b["hipL" if i == 0 else "hipR"] - b.pelvisPos), t))
		var qa: Vector3 = pab.transposed() * (ra * (A.mid - A.root))
		var qb: Vector3 = pbb.transposed() * (B.mid - B.root)
		var hip: Vector3 = hips["hipL" if i == 0 else "hipR"]
		var kdir: Vector3 = pb * _dir_slerp(qa, qb, t)
		var kw: float = o.get("knee_w", 0.0)
		if kw > 0.0: kdir = _dir_slerp(kdir.normalized(), o.knee_dir, kw)     # a knee raised over a lifted foot
		if o.has("reach"): kdir = kdir.normalized() - pb.z.normalized() * 0.25     # (legs this straight have no side of their own to bend to: a knee bends to the front)
		var ik := BM.two_bone(hip, tgt, hip + kdir, thigh_len, shin_len, rch.z, rch.w, 132.0)
		var fb := _bslerp(a[k].finMat.basis.orthonormalized(), b[k].finMat.basis.orthonormalized(), fws[i])
		if o.get("legs_local", false) and not thalassa_exact:
			# ROOT (drawn frames, every ride's latch and release, B51a-h B52 B53 B54 B96: the foot turned 80-115 deg and its
			# ball went 14-21 cm in one tick): free legs are blended in the pelvis's frame (the ankle above), but the
			# foot's frame was blended in the WORLD, between two poses whose bodies point different ways (the swim pose
			# and the pose on the creature). The two world frames are then up to half a turn apart: the blend took the
			# foot the short way round between them, through its own shin, and where they passed half a turn apart the
			# short way changed sides between two ticks. A free foot belongs to its shin: what is blended is the ankle's
			# own bend (each pose's foot frame against its shin, both inside the ankle's range), laid on the shin drawn
			fb = _shin_basis(ik) * _bslerp(_shin_basis(A).transposed() * a[k].finMat.basis.orthonormalized(), _shin_basis(B).transposed() * b[k].finMat.basis.orthonormalized(), fws[i])
		legs[k] = {"ik": ik, "finMat": Transform3D(fb, ik.eff), "finDir": fb.y}
	var hm_a: Dictionary = a.headMotion
	var hm_b: Dictionary = b.headMotion
	var out := b.duplicate()
	out.erase("skel")
	out.merge({"mode": o.get("mode", "blend"), "neckPos": neck, "chestPos": chest, "waistPos": waist, "pelvisPos": pelvis,
		"clavicleL": chest.lerp(sh.shoulderL, 0.45), "clavicleR": chest.lerp(sh.shoulderR, 0.45),
		"shoulderL": sh.shoulderL, "shoulderR": sh.shoulderR, "hipL": hips.hipL, "hipR": hips.hipR,
		"bodyRight": pb.x.normalized(), "bodyBack": pb.z.normalized(), "bodyAxisY": (neck - pelvis).normalized(),
		"armL": arms.armL, "armR": arms.armR, "legL": legs.legL, "legR": legs.legR,
		"chestMat": Transform3D(cb, chest), "pelvisMat": Transform3D(pb, pelvis), "headMat": Transform3D(hb, head_o),
		"handLMat": hands.handLMat, "handRMat": hands.handRMat,
		"torchMat": Transform3D(_bslerp(a.torchMat.basis, b.torchMat.basis, t), a.torchMat.origin.lerp(b.torchMat.origin, t)),
		"headMotion": {"pos": head_o, "fwd": -hb.z.normalized(), "neckYaw": lerpf(hm_a.get("neckYaw", 0.0), hm_b.get("neckYaw", 0.0), t),
			"neckPitch": lerpf(hm_a.get("neckPitch", 0.0), hm_b.get("neckPitch", 0.0), t)},
		"holdW": lerpf(a.get("holdW", 0.0), b.get("holdW", 0.0), t)}, true)
	return out

## M04 skeleton 0.7: the full bone chain the rig's anchors imply (spine_01..03, clavicles, toes), on top of the solved
## pose. Spine: a Hermite curve from the pelvis to the chest along their up axes, twist and bend shared along it.
## Shoulder girdle: the clavicle lifts and comes forward with the upper arm (scapulohumeral rhythm, ~1 deg of girdle
## per 2 deg of arm past 30 deg), the arm re-solved from the moved shoulder to the same hand. Toes: bend at the ball
## so a planted foot rolling onto its ball keeps its toes on the ground.
var girdle := {"L": Vector3.ZERO, "R": Vector3.ZERO}
const GD_HANG := 0.0               # rad back on the ribs with a palm bearing her full weight: OFF (0.07-0.12 moved the shoulders 3-7 mm and took the seabed-touch rest wrist life, J78 4.4 -> 3.6-3.9; waits for a joint pass with that thread)
const GD_PUSH := 0.12              # rad forward of neutral with the push (serratus)
var girdle_v := {"L": Vector3.ZERO, "R": Vector3.ZERO}
var ft_r := Vector3.ZERO          # follow-through: the upper body's lag rotation (rotation vector) and its rate
var ft_w := Vector3.ZERO
var ft_v := Vector3.ZERO          # smoothed pelvis velocity, its previous value and the pelvis position last tick
var ft_a := Vector3.ZERO
var ft_p := Vector3.INF
var soft := {}                    # soft arms: per side, the elbow and hand offsets from the shoulder and their rates
var toe_bend := {"L": 0.0, "R": 0.0}
const TOE_LEN := 0.032       # ball to the toe end of the sole plate
const BALL_Y := 0.11          # foot local: the ball of the foot (toe joint), along the foot
const SOLE_Z := -0.046        # foot local: the sole plane

static func _ortho(b: Basis) -> Basis:
	return b.orthonormalized()

## a bone from a to b: +y along it, +z toward ref (the joint's bend side), as the skin binds it
## the ground under a toe tip rises out of the foot's ground plane (a tread or riser ahead, not just the slope it stands on)
static func _rises(gq: float, g_ball: float, q: Vector3, plane_g: float, fn: Vector3, fx: float, fz: float) -> bool:
	if not is_finite(gq) or not is_finite(g_ball): return false
	if not is_finite(plane_g): return gq > g_ball + 0.01
	var plane_y := plane_g - (fn.x * (q.x - fx) + fn.z * (q.z - fz)) / maxf(0.3, fn.y)
	return gq > plane_y + 0.01

# ============================================================== posture (BEGIN)
## Gary 28 Nov: "elbow resting angles still awkward/unnatural", "can you improve the posture of the girl?". One
## neutral standing pose (an ~11 year old standing relaxed), which every land pose rests in and relaxes toward: the
## standing spine, shoulders and head are built from it (solve_walk_wade), the arm swing adds to it (shore_arm), the
## hands take their roll from it, and the soft arms' pull (_soft_arms) goes to it on land (in the water the pull stays
## the floating neutral body posture, arms drifting forward). All of it is off when thalassa_exact, or when posture
## is false (the stress test's planted fault: the old carriage).
## ROOTS of what read wrong (measured on the drawn skeleton, tests/test_body_stress.gd J30..J35):
##  - head tipped back 22 deg on land: the swim pose is solved every step, on land too, and shared the neck's yaw and
##    pitch springs with the land pose, so the two targets (prone: look up 0.7 rad; standing: level) met half way.
##    The land pose has its own springs now.
##  - elbow 40 deg at rest, forearm 36 deg forward, hands 13 cm in front of the thighs: the arm's angles (17-29 deg)
##    went through a two-bone solve whose reach stopped softly at 96 %, which no elbow under ~38 deg can pass (and the
##    girdle's re-solve stopped at 98.5 %, the soft arms' straight stop began at 26 deg). The land arm is forward
##    kinematics all the way now; its limits are on the angles.
##  - the palms faced forward of the thigh (16 deg), the stand-in's thumbs back; the spine was a straight rod.
##  - knees 20 deg standing: the pelvis yields until the planted legs are at 98.5 % of their length, and the standing hip
##    height asks for more than that. Standing still the legs may reach 99.2 % (14 deg), eased out with her speed.
##  - she stood on in the stride she stopped in (foot_placer.gd settle_idle: the feet come home once she is idle).
const NEUTRAL := {
	"sh_flex": -0.02,       # rad: upper arm forward of plumb (it hangs a touch behind: the elbow sits under the shoulder's back)
	"sh_abd": 0.12,         # rad: out from her side (the hand clears the hip)
	"elbow": 0.30,          # rad: 17 deg
	"fore_in": 0.15,        # the forearm's bend turned across the body (share of forward)
	"palm_back": 0.30,      # rad: the palm faces the thigh and this much behind (the forearm's resting pronation)
	"lumbar": 0.08,         # rad: pelvis to waist forward of plumb: the pelvis tips forward, the low back hollows
	"thoracic": -0.05,      # rad: waist to chest back again, the chest returns over the pelvis
	"chest": -0.07,         # rad: chest to the neck's root: the chest is carried open (its frame runs waist to neck root)
	"neck_fwd": 0.12,       # the neck's set forward on the chest (tan): the head balances over the shoulders
	"sh_back": 0.006,       # m: shoulders behind the upper spine's line
	"sh_drop": 0.005,       # m: and lower (relaxed, not held up)
	"knee_reach": 0.992,    # standing still the legs may stretch to this share of their length (14 deg of knee; moving: 0.985, 20 deg)
	"knee_margin": 0.008,   # and the leg solve's soft zone before its reach stop (moving: 0.012)
	"stand_rise": 0.004,    # m: the hips carried this much higher standing still
}
## SWAY-BACK ON THE REAL BODY (motion 10 r2, critique r1 N6: "shoulders behind the hips, pelvis pushed forward, belly
## leading ... the mannequin hid how strong this is"). By the joints she stands plumb (shoulder joints 0.5 cm behind the
## hip joints). ROOT: the neutral spine above (pelvis tipped 4.6 deg forward, the rib cage 6.9 deg back) was drawn for
## the stand-in, whose trunk is straight rods; the MPFB mesh is modelled STANDING, its flesh already carries a spine's
## curve with its bones upright (girl_body_bind.json: the pelvis' and spine_03's rest frames are plumb). Posed by the
## rig, that mesh has the curve twice. A body with its own mesh takes only this share of the neutral spine's angles:
## the least that keeps the posture bands the rig is held to (J33: pelvis tilt 2-9 deg, chest 2-9 deg back), until the
## mesh's own curve is measured at export and the remainder taken from that.
const NEUTRAL_ON_MESH := 0.5
var neutral_spine_w := 1.0     # tests: 1 under the mesh plants the doubled curve (stress --fault swayback, J144)
var posture := true
var stand_lean_fault := 0.0     # tests: the trunk carried this far (rad) off its lean (stress --fault leanback, J143)
var ttl_accel := true      # tests: false carries her on at this tick's speed in the stance look ahead (stress --fault ttlflat)
var skel_dt_fault := false     # tests: the skeleton pass on the last sub-step's dt again (stress --fault noodle)
var _head_land_live := false     # the walk pose was solved last step (its springs start from their targets when it comes in)

func _posture_on() -> bool:
	return posture and not thalassa_exact

## the neutral arm from the shoulder, in the trunk's frame (right, forward, the trunk's own up): the upper arm's and the
## forearm's directions, and the side the elbow bends to
## what the neutral spine tips the trunk's axis (waist to neck root) back by: the arm's swing about that axis is
## measured from where the axis would be without it
static func neutral_trunk_open() -> float:
	return -(0.195 * NEUTRAL.thoracic + 0.118 * NEUTRAL.chest) / 0.313

static func neutral_arm(c_right: Vector3, c_fwd: Vector3, t_up: Vector3, side: float) -> Dictionary:
	var ua := (Basis(c_right.normalized(), NEUTRAL.sh_flex) * -t_up).normalized()
	ua = (Basis(c_fwd.normalized(), -side * NEUTRAL.sh_abd) * ua).normalized()
	var bend := (c_fwd - ua * c_fwd.dot(ua)).normalized() - c_right * (side * NEUTRAL.fore_in)
	bend = (bend - ua * bend.dot(ua)).normalized()
	return {"ua": ua, "fa": (ua * cos(NEUTRAL.elbow) + bend * sin(NEUTRAL.elbow)).normalized(), "bend": bend}
# ============================================================== posture (END)

## Follow-through (skeleton only, the motor's pose and the tests' joints are untouched): the upper body is a damped
## spring on the pelvis. When the hips speed up, the chest trails them a little; when they stop, it carries on, then
## settles back with one small overshoot. The head counters most of that tilt so the gaze stays level.
const FT_GAIN := 0.016        # rad of lean per m/s2 of pelvis acceleration
const FT_MAX := 0.07          # rad
const FT_W := 9.0             # spring rate (rad/s): ~0.7 s to settle
const FT_Z := 0.55            # damping ratio: one soft overshoot
func _follow_through(skel: Dictionary, dt: float, s) -> void:
	var pp: Vector3 = skel["pelvis"].origin
	if not ft_p.is_finite() or pp.distance_to(ft_p) > 0.5 or dt <= 0.0:
		ft_p = pp; ft_v = Vector3.ZERO; ft_a = Vector3.ZERO; ft_r = Vector3.ZERO; ft_w = Vector3.ZERO
		return
	var v := (pp - ft_p) / dt
	ft_p = pp
	var kv := 1.0 - exp(-dt / 0.06)
	var nv := ft_v.lerp(v, kv)
	var a := (nv - ft_v) / dt
	ft_v = nv
	ft_a = ft_a.lerp(a, 1.0 - exp(-dt / 0.06))
	var up := Vector3.UP
	var a_h := Vector3(ft_a.x, 0.0, ft_a.z)
	if s.ground_walk_blend < 0.5: a_h = ft_a - up * ft_a.dot(up) * 0.5     # swimming: vertical surges count half
	var lever := up
	if not thalassa_exact and s.ground_walk_blend < 1.0:
		# (swim flow) ROOT of the head's heave in a boost: the lean is the upper body's inertia about the waist, so its
		# lever is the trunk's own line, not world up: prone, a push along her travel has no lever (it pitched the
		# chest and head up and down with every kick's thrust). And in the water the push is the motor's (the body's
		# travel), not the pelvis' own drawn wave, which would pump the trunk a second time. On land this is unchanged.
		var wl := 1.0 - smoothstep(0.0, 1.0, clampf(s.ground_walk_blend, 0.0, 1.0))
		var tl: Vector3 = skel["spine_03"].origin - skel["spine_01"].origin
		if tl.length() > 1e-4 and up.dot(tl.normalized()) > -0.99: lever = up.slerp(tl.normalized(), wl)
		a_h = a_h.lerp(smooth_accel, wl)
	var drive := -lever.cross(a_h) * FT_GAIN                                   # the top trails the acceleration
	if drive.length() > FT_MAX: drive = drive.normalized() * FT_MAX
	# semi-implicit spring, sub-stepped so 30 Hz behaves like 120 Hz
	var n := maxi(1, ceili(dt / (1.0 / 120.0)))
	var h := dt / n
	for _i in n:
		ft_w += (-(FT_W * FT_W) * (ft_r - drive) - 2.0 * FT_Z * FT_W * ft_w) * h
		ft_r += ft_w * h
	if ft_r.length() > FT_MAX * 1.3: ft_r = ft_r.normalized() * FT_MAX * 1.3
	var ang := ft_r.length()
	if ang < 1e-5: return
	var axis := ft_r / ang
	ang *= 1.0 - _hold_w     # held (seated, lying, gripping a creature): the trunk does not swing off its supports
	var piv: Vector3 = skel["spine_01"].origin
	var parts := {"spine_02": 0.5, "spine_03": 1.0, "neck": 1.0, "head": 1.0,
		"clavicle_l": 1.0, "clavicle_r": 1.0, "upperarm_l": 1.0, "upperarm_r": 1.0,
		"lowerarm_l": 1.0, "lowerarm_r": 1.0, "hand_l": 1.0, "hand_r": 1.0}
	for b in parts:
		if not skel.has(b): continue
		var rb := Basis(axis, ang * parts[b])
		var x: Transform3D = skel[b]
		skel[b] = Transform3D(rb * x.basis, piv + rb * (x.origin - piv))
	# the head keeps most of its own orientation (gaze stays level)
	var hx: Transform3D = skel["head"]
	skel["head"] = Transform3D(Basis(axis, -ang * 0.7) * hx.basis, hx.origin)

## Soft arms (Gary: "too stiff, needs to be softer"; after "Improving ragdolls forever": soft joint limits and a
## pull towards the relaxed neutral body posture). Skeleton only, like the follow-through. Each arm is a light
## active ragdoll: the elbow and the hand are masses on damped springs that chase the animated pose, carried by the
## shoulder (so they lag when the body speeds up, turns or lands, and settle after), with bone lengths kept rigid.
## The elbow's bend has soft limits: it slows into its stops (straight, and fully bent) instead of hitting them.
## A small share of every target is the relaxed pose (in the water: upper arm drifting a little forward, elbow bent
## ~40 deg; on land the standing neutral of the posture block, NEUTRAL), so nothing is ever held rigidly.
const SOFT_W_ELBOW := 12.0        # spring rate, rad/s
const SOFT_W_HAND := 9.0         # (Gary: elbows looser, then "noodles") the forearm trails the elbow, no wobble
const SOFT_Z := 0.80              # damping ratio: a soft trail that settles without swinging back (0.45 wobbled)
const SOFT_NEUTRAL := 0.15        # share of the relaxed pose in every target
const SOFT_FF_VMAX := 4.0         # m/s: (motion hybrid) the animated arm's own speed fed forward; faster is a jump, not a swing
var soft_ff := 1.0                # tests: 0 plants the old lag (stress --fault armlag)
var arm_corr_prev := {"L": NAN, "R": NAN}
const ARM_CORR_RATE := 4.0
var arm_thigh_drive := 1.0        # (motion hybrid lever 1) 1: the arm swings against the thigh; 0: against the foot (old)
const HOLD_SLOPE_MAX := 1.48       # rise over run of the steepest ground she walks (its normal's y 0.56, Thalassa's): a planted contact held in place slides along no steeper ground
var swing_fall := true             # (drawn nightly 2) her hips are let down ahead of a swinging leg's reach, at a fall's pace; tests: false, the reach safety takes them down the tick the leg runs out (stress --fault reachdrop)
const SWING_FALL_G := 9.81         # m/s2: the hardest her hips come down for a reach that is foreseen (a free fall: legs let her down, they do not pull)
const SWING_FALL_AHEAD := 0.35     # s: how far ahead the swing's plan is read (the head start of a 25 cm way down)
const SWING_FALL_W_RATE := 8.0     # /s: the rate a step's share of it changes at
const SWING_FALL_RISER := 0.01    # m: a riser this much over what her steepest walkable ground changes in 3 cm is a step, not ground (a 6 cm lip is one)
var swing_fall_w := {"L": 0.0, "R": 0.0}
var _fall_y := 0.0                # m, m/s: how far her hips are let down for a reach that is foreseen, and how fast they are going
var _fall_v := 0.0
const SWING_FALL_N := 8            # points of it
var fall_give_eased := true       # tests: false gives a foreseen fall back in the tick it is no longer asked (stress --fault fallgive)
func _fall_give(goal: float, sdt: float) -> float:
	## (drawn nightly 2, B17 120 Hz J138 406 deg/s as she floated off: the hips' let-down for a foreseen reach was given
	## back in ONE tick when it was no longer asked, and dropped to 0 the tick she left the ground for the water) her hips
	## come back up as they went down: speed gained and lost at no more than SWING_FALL_G, arriving at rest
	var d: float = goal - _fall_y      # (< 0: up)
	var v_stop: float = -sqrt(2.0 * SWING_FALL_G * absf(d))
	return maxf(maxf(_fall_v - SWING_FALL_G * sdt, v_stop), d / sdt) if d < 0.0 else minf(0.0, d / sdt)
func _fall_go(goal: float, sdt: float) -> float:
	## and down the same way: it gains speed no faster than a fall, and loses it no faster either, arriving at rest (it
	## ran into its goal at 1.06 m/s and stopped in the tick, B17 at 120 Hz 2.6 s)
	var d: float = goal - _fall_y
	return minf(minf(maxf(_fall_v, 0.0) + SWING_FALL_G * sdt, sqrt(2.0 * SWING_FALL_G * d)), d / sdt)
var run_rise_own := true           # (drawn nightly 2) running, the look ahead brings her hip up to her own standing height at take-off; tests: false, to 0.726 m whatever her legs (stress --fault hipstd)
var step_lower := true             # (motion10 r2 b12) stepping down she lowers herself on the leg she stands on through the whole swing; tests: false, her hips come down with the foot's sole plan alone (stress --fault steplunge)
const STEP_LOWER_MIN := Vector2(0.03, 0.10)     # m: a riser under this is ground she walks over; from this on a step she lowers herself down in full (measured over what her steepest walkable ground drops in 3 cm)
const STEP_LOWER_T := Vector2(0.1, 0.9)         # of the swing: the lowering's span (from the foot being off the ground: in the swing's first tenth its toes are still leaving it)
var hold_ground := true            # (motion10 r2 reds) a planted foot's contact, held where it touched down, takes its ground's height with it; tests: false, the ankle is moved level (stress --fault holdlevel: the sole left in the air down a slope, J159)
const PIVOT_REACH := 0.12         # m: the most a planted ankle is moved to hold its ball or heel in place (rolled to ROCKER_MAX the ankle is 10.6 cm ahead of where it stood; 0.08 let the ball slide back past 45 deg)
const WALK_DS_DROP := 0.022       # m the hip sinks into a walk's double support (CMU walks: ~0.03 leg)
var gait_key_w := 0.0             # (motion hybrid lever 3) how far people's key poses own the pose (placer's gait_w)
const SOFT_LIMIT_LO := 0.10       # elbow flexion stops (rad) and the soft zone before them
const SOFT_LIMIT_HI := 2.45
const SOFT_ZONE := 0.35
func _soft_arms(skel: Dictionary, dt: float, s) -> void:
	if dt <= 0.0: return
	var chest: Transform3D = skel["spine_03"]
	var c_up := chest.basis.y.normalized()
	var c_fwd := -chest.basis.x.normalized().cross(c_up)
	# (posture) on land the straight stop sits at 2 deg and eases in over 11 deg (was 6 and 20: nothing under 26 deg
	# passed untouched, and the neutral elbow is 15)
	var g_land := smoothstep(0.0, 1.0, clampf(s.ground_walk_blend, 0.0, 1.0)) if _posture_on() else 0.0
	var lim_lo := lerpf(SOFT_LIMIT_LO, 0.035, maxf(g_land, _sf_line))     # (swim flow: the trailing arm's elbow rests at 17 deg)
	var zone_lo := lerpf(SOFT_ZONE, 0.20, g_land)
	zone_lo = lerpf(zone_lo, 0.14, _sf_line * (1.0 - g_land))
	for sd in ["l", "r"]:
		var ua: Transform3D = skel["upperarm_" + sd]
		var la: Transform3D = skel["lowerarm_" + sd]
		var hx: Transform3D = skel["hand_" + sd]
		var sh := ua.origin
		var l1 := sh.distance_to(la.origin)
		var l2 := la.origin.distance_to(hx.origin)
		# the relaxed pose, in the chest's frame
		var side := -1.0 if sd == "l" else 1.0
		var n_up := (-c_up * 0.94 + c_fwd * 0.30 + chest.basis.x.normalized() * side * 0.10).normalized()
		var n_el := sh + n_up * l1
		var n_fa := (n_up * cos(0.70) + c_fwd * sin(0.70)).normalized()
		var n_h := n_el + n_fa * l2
		if g_land > 0.0:     # (posture) on land the pull goes to the standing neutral, not the floating one
			# (hanging is gravity's: with the chest upright the neutral is measured from plumb, not from the chest's lean)
			var na := neutral_arm(chest.basis.x, c_fwd, c_up.lerp(Vector3.UP, smoothstep(0.5, 0.9, c_up.y)).normalized(), side)
			n_el = n_el.lerp(sh + na.ua * l1, g_land)
			n_h = n_h.lerp(sh + na.ua * l1 + na.fa * l2, g_land)
		# (motion hybrid lever 3) people's key poses are already a relaxed arm: no extra pull toward the neutral while they
		# own the pose (the 15 % share had opened the run's elbow 109 -> 98 deg, the walk's 32 -> 29)
		var neu := SOFT_NEUTRAL * (1.0 - gait_key_w * g_land) * (1.0 - _sf_line)     # (swim flow) in the stream the water trails the arm: the trailing pose IS the relaxed one (the floating neutral bent it 50 deg at the elbow, forward of the body)
		var pd_pas: float = _pd_pas.get(side, 0.0) * (1.0 - g_land)     # (swim r8) let go in open water the arm is the water's (_arm_pendulum: its weight, the flow, its relaxed elbow): neither this pull nor the swing in air below
		neu *= 1.0 - pd_pas
		neu *= 1.0 - _pd_on_w * (1.0 - g_land)     # (swim r9) in open water the relaxed pull is the arm's own (_arm_pendulum, PD_REST: the neutral body posture), not this hanging one's
		var te := (la.origin - sh).lerp(n_el - sh, neu)
		var th := (hx.origin - sh).lerp(n_h - sh, neu)
		var st: Dictionary = soft.get(sd, {})
		if st.is_empty() or sh.distance_to(st.sh) > 0.5:
			st = {"sh": sh, "shv": Vector3.ZERO, "e": te, "ev": Vector3.ZERO, "h": th, "hv": Vector3.ZERO,
				"te": te, "tev": Vector3.ZERO, "th": th, "thv": Vector3.ZERO}
			soft[sd] = st
			continue
		var shv: Vector3 = (sh - (st.sh as Vector3)) / dt
		var sha: Vector3 = (shv - (st.shv as Vector3)) / dt
		st.sh = sh; st.shv = shv
		sha = sha.limit_length(60.0)     # (a teleport-sized jolt is not a force)
		# (swim wave4) ROOT of the arm off the flank in a turn (critique r3: "the upper arm lifts off the body"), second
		# half: this pass swings the arm as a pendulum in air, so a turn's steady pull (speed x turn rate, ~2 m/s2 at the
		# shoulder) held the outer arm 4 cm off the flank and pressed the inner one under her. Trailing in the stream
		# the water holds the arm in line (its drag there dwarfs the arm's inertia): only a fifth of the pull acts.
		sha *= 1.0 - 0.8 * _sf_line * (1.0 - g_land)
		sha *= 1.0 - pd_pas
		# (motion hybrid lever 1) ROOT of the late arm (mocap compare: the walk's arm a fifth of a cycle behind the
		# opposite leg after the swing spring's fix): this spring pulled the arm to the animated target as if the target
		# stood still (rate 12 rad/s, damping 0.8: ~65 deg late on an 8 rad/s walk swing). The animated swing is the
		# shoulder muscles' work, so it is followed exactly (the target's own velocity and acceleration feed forward);
		# the spring now only carries what the body does to the arm: the shoulder's jolts (sha), landings, hits.
		var tev: Vector3 = ((te - (st.te as Vector3)) / dt).limit_length(SOFT_FF_VMAX) * soft_ff
		var thv: Vector3 = ((th - (st.th as Vector3)) / dt).limit_length(SOFT_FF_VMAX) * soft_ff
		# (motion hybrid lever 3: 60 m/s2 clipped a running hand's real swing at 120 Hz, the bent arm swinging faster:
		# 0.03 of a cycle late there; a teleport still gives thousands)
		var tea: Vector3 = ((tev - (st.tev as Vector3)) / dt).limit_length(150.0)
		var tha: Vector3 = ((thv - (st.thv as Vector3)) / dt).limit_length(150.0)
		st.te = te; st.tev = tev; st.th = th; st.thv = thv
		var n := maxi(1, ceili(dt / (1.0 / 120.0)))
		var h := dt / n
		var e: Vector3 = st.e; var ev: Vector3 = st.ev
		var hp: Vector3 = st.h; var hv: Vector3 = st.hv
		for _i in n:
			ev += (-(SOFT_W_ELBOW * SOFT_W_ELBOW) * (e - te) - 2.0 * SOFT_Z * SOFT_W_ELBOW * (ev - tev) + tea - sha) * h
			hv += (-(SOFT_W_HAND * SOFT_W_HAND) * (hp - th) - 2.0 * SOFT_Z * SOFT_W_HAND * (hv - thv) + tha - sha) * h
			e += ev * h
			hp += hv * h
			# rigid bones: the elbow on its sphere round the shoulder, the hand on its sphere round the elbow
			var ed := e.normalized() * l1
			ev -= e.normalized() * ev.dot(e.normalized()); e = ed
			var fd := hp - e
			if fd.length() < 1e-5: fd = th - te
			hp = e + fd.normalized() * l2
		# soft limits on the elbow's bend: past the start of the zone the bend is eased towards the stop
		var u_dir := e.normalized()
		var f_dir := (hp - e).normalized()
		var flex := acos(clampf(u_dir.dot(f_dir), -1.0, 1.0))
		var lim := flex
		if flex > SOFT_LIMIT_HI - SOFT_ZONE:
			var x := flex - (SOFT_LIMIT_HI - SOFT_ZONE)
			lim = SOFT_LIMIT_HI - SOFT_ZONE + SOFT_ZONE * (1.0 - exp(-x / SOFT_ZONE))
		elif flex < lim_lo + zone_lo:
			var x2 := (lim_lo + zone_lo) - flex
			lim = lim_lo + zone_lo - zone_lo * (1.0 - exp(-x2 / zone_lo))
		if absf(lim - flex) > 1e-4:
			var ax := u_dir.cross(f_dir)
			if ax.length() < 1e-5: ax = (te.normalized()).cross((th - te).normalized())
			if ax.length() > 1e-5:
				f_dir = (Basis(ax.normalized(), lim - flex) * f_dir).normalized()
				var hp2 := e + f_dir * l2
				hv += (hp2 - hp) / dt * 0.0     # (position eased, the speed is left to the spring)
				hp = hp2
		st.e = e; st.ev = ev; st.h = hp; st.hv = hv
		# rebuild the bones: each turned by the rotation that takes its animated direction to the soft one
		var E := sh + e
		var H := sh + hp
		if _hold_w > 0.0:
			# held: hands resting on the thighs / gripping a fin stay where the pose puts them (bones kept rigid)
			E = E.lerp(la.origin, _hold_w)
			E = sh + (E - sh).normalized() * l1
			H = H.lerp(hx.origin, _hold_w)
			H = E + (H - E).normalized() * l2
		var q1 := Quaternion((la.origin - sh).normalized(), e.normalized()) if (la.origin - sh).normalized().dot(e.normalized()) > -0.999 else Quaternion()
		var nu := Transform3D(Basis(q1) * ua.basis, sh)
		var fa0 := (hx.origin - la.origin).normalized()
		var fa_rot := Basis(q1) * fa0
		var q2 := Quaternion(fa_rot.normalized(), (H - E).normalized()) if fa_rot.normalized().dot((H - E).normalized()) > -0.999 else Quaternion()
		var nl := Transform3D(Basis(q2) * Basis(q1) * la.basis, E)
		var nh := Transform3D(Basis(q2) * Basis(q1) * hx.basis, H)
		skel["upperarm_" + sd] = nu
		skel["lowerarm_" + sd] = nl
		skel["hand_" + sd] = nh

static func seg_xf(a: Vector3, b: Vector3, ref: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := ref - y * ref.dot(y)
	if z.length() < 1e-4: z = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD)
	z = z.normalized()
	return Transform3D(Basis(y.cross(z), y, z), a)

# ============================================================== breath master clock (M04 breath 0.1, BEGIN)
## Gary 28 Nov: "Breath is also important. make sure everything syncs to the breath." The brain's breath phase
## (character_brain.gd) is the one clock the body's secondary motion locks to. All of it is off when thalassa_exact.
##  - body: _breath_body (skeleton only, like the follow-through): the chest lifts and opens on the inhale, the
##    clavicles carry the shoulders up a few mm, the head counters the chest's tilt with a slight nod, the belly fills;
##    depth follows the brain's breath amplitude (deeper with exertion). Prone (swimming) she opens less upward and
##    more into the water; the body's buoyant pitch bob (update_swim) rides the same breath.
##  - stroke and kick: _breath_lock pulls the stroke's phase softly onto a whole number of strokes per breath (or one
##    over two breaths), the kick's onto a whole number of kicks per stroke (rate eased by at most BR_LOCK_MAX, never a
##    phase step); the brain in turn draws the breath's frequency to the stroke or step cadence.
##  - hooks: brain_out.exhaleStart / exhaleCount; underwater_exhales counts exhales with the head under water (bubbles).
const BR_LOCK_K := 0.35           # turns/s of cadence per turn of phase error: the error closes over ~3 s
const BR_LOCK_MAX := Vector2(0.60, 0.20)     # rate eased at most +-60 % idle (sculling, treading) .. +-20 % full stroke
const BR_LOCK_RATE := 2.0         # 1/s: the correction itself eases in (no rate step when the ratio changes)
const BR_LOCK_SWITCH := 0.04      # turns: a new count of strokes a breath (kicks a stroke) takes over within this of its beat (swim r7)
const BR_EXT := 0.050             # rad: rib cage extension at a full resting inhale, any orientation (spine r1: critique r5 asks 3-5 deg of spine flex; it was 0.010 standing, 0.006 prone, a plank between living hands and head; now 2.7-3.0 deg, sternum 6 mm)
const BR_EXT_WAVE := 0.006        # rad: the same while the kick's wave runs through her trunk (the prone extension the wave's sizes were authored on, see _breath_body)
const BR_LIFT := 0.0020           # m: chest lift along its up, standing (prone 0.0010)
const BR_LIFT_K := 2.5            # (28 Dec 2026) ... x that on her own body: 5 mm, and her head rides on it
const BR_SHRUG := 0.0030          # m: shoulder rise through the clavicles, standing (prone 0.0018)
const BR_SHRUG_K := Vector2(5.2, 4.2)      # (28 Dec 2026) ... as she is seen: x that at rest, after hard work. A person's shoulders rise 5 to 10 mm with a quiet breath and 2 to 3 cm when out of breath; 3 mm nobody saw
const BR_OPEN := Vector3(0.012, 0.0, 0.028)   # chest scale (x across, z front to back) at a full resting inhale
const BR_BELLY := 0.020           # spine_01 front-to-back fill at rest (eases to 0.6 x at full exertion)
const BR_PIVOT := Vector3(0.0, 0.0, 0.0)   # spine_03 local: the rib cage's breathing turn is about here (its base)
const BR_NOD := 0.004             # rad: chin-down nod on the inhale beyond countering the chest's tilt
var breath_lock := {"arm": {"n": 0.0, "corr": 0.0, "err": 0.0, "pend": NAN, "pend_n": 0.0}, "kick": {"n": 0.0, "corr": 0.0, "err": 0.0, "pend": NAN, "pend_n": 0.0}}
var breath_dbg := {}              # last _breath_body: sternum offset (m), depth, signal (tests, films)
var underwater_exhales := 0       # exhales begun with the head under water (bubble hook)
var exhale_underwater := false    # this rig update saw one
var _br_seen_exhales := -1
var _br_steps := -1               # land cadence from the foot placer's steps
var _br_step_age := 0.0
var _br_prev_age := 0.0     # (motion hybrid lever 3) the step before's interval
var _br_cad := 0.0
var _br_four: Array[float] = []     # s, the last steps' intervals
var _br_arm_hz := 0.0

## her breath leads and is led on her own body only: Thalassa's stand-in, which the letting go is measured on (J71), keeps its old clocks
func _beats() -> bool: return CharacterBrain.BEATS and people_swim
## (28 Dec 2026) the beat of whatever motion she makes now, for her breath (character_brain.gd BEATS): she breathes out as her muscles press. null: nothing presses (she hangs still, or her jets carry her)
const BEAT_AHEAD := 0.64          # of her stroke: her hands take the water at 0.70 (AS_ELBOW); her breath turns a little before them
const BEAT_WAYS := 0.96           # ... of the strokes back and to the side (water_ways.gd: they press from 0)
const BEAT_TURN := 0.05           # ... of the scull that brings her round (turn_scull.gd SWEEP)
var _bb_hz := 0.0
func _breath_beat(s):
	if s.ground_walk_blend >= 0.5: return null
	if scull.on: return {"turns": scull.u, "hz": 1.0 / scull._t, "at": BEAT_TURN, "w": scull._go}
	if ways.w > 0.0: return {"turns": ways.u, "hz": ways.rate, "at": BEAT_WAYS, "w": ways.w}
	if _as_w > 0.0 and arm_stroke > 0.0 and _as_rate > 0.02:
		_bb_hz = _as_rate if _bb_hz <= 0.0 else lerpf(_bb_hz, _as_rate, 0.008); return {"turns": float(_as_n) + _as_u, "hz": _bb_hz, "at": BEAT_AHEAD, "w": _as_w * arm_stroke * (1.0 - _ps_busy)}
	_bb_hz = 0.0; return null

## breath clock in turns (cycles + phase): continuous, only grows. NAN without the live brain.
func _breath_turns() -> float:
	if thalassa_exact or not brain_out.has("breathCycle"): return NAN
	return float(brain_out.breathCycle) + float(brain_out.breathPhase)

## breath signal centred (-1 exhaled .. 1 full) scaled by depth (amp 1 at rest .. ~1.45 at full exertion); 0 without
func _breath_wave() -> float:
	if thalassa_exact or not brain_out.has("breathCentered"): return 0.0
	return float(brain_out.breathCentered) * float(brain_out.get("breathAmp", 1.0))

## rate (rad/s) of a cyclic phase ph (rad) locked so that ph / TAU - at = n * (breath turns - b_at) (mod 1): the
## cycle's beat 'at' (turns) falls on the breath's turn 'b_at', n cycles per breath. The rate goes to n x the breath's
## frequency, less a share of the phase error; the change is held within BR_LOCK_MAX (idle .. full stroke, by 'act')
## and eased in, so the phase never steps. n is 1/2 (one cycle over two breaths: slow sculling while she still pants)
## or a whole number, the nearest to the actual ratio, changed only when another is 0.3 nearer in log (hysteresis).
## The kick locks the same way to the stroke (ref = the arm's turns and frequency), so it follows the breath through it.
func _breath_lock(rate: float, ph: float, at: float, b_at: float, key: String, w: float, act: float, dt: float, ref_t := NAN, ref_hz := 0.0, close := BR_LOCK_K) -> float:
	var st: Dictionary = breath_lock[key]
	var bt := _breath_turns() if key == "arm" else ref_t
	var bhz: float = float(brain_out.get("breathRate", 0.0)) / TAU if key == "arm" else ref_hz
	var want := 0.0
	if is_finite(bt) and bhz > 0.02 and rate > 0.05 and w > 0.0:
		var ratio := rate / TAU / bhz
		if key == "kick" and not thalassa_exact and _br_arm_hz > 0.02:
			# (swim flow, stress B61 at 60 Hz) the kick's whole number was chosen against the stroke's rate of the moment,
			# which runs up to 60 % off its own pace while the stroke closes on the breath: resting after a sprint the
			# stroke slowed 40 % chasing the slowing breath, the kick hopped from 2 to 3 a stroke for 0.4 s and was
			# 0.4 of a turn off. The number is chosen against the stroke's own pace; the phase is still held against
			# the stroke's real turns.
			ratio = rate / TAU / _br_arm_hz
		var best := 0.5 if ratio < 0.7071 else float(clampi(roundi(ratio), 1, 8))
		# (swim calib) the hold on n was 0.3 in log whatever n: wider than the step between 3 and 4 kicks a stroke
		# (0.29), so n >= 3 never changed and the lock dragged a 1.3 Hz kick down to 3 x the stroke. From n = 3 up the
		# hold is 0.35 of the step to the next n.
		var hold := 0.3 if minf(float(st.n), best) < 3.0 else 0.35 * log(1.0 + 1.0 / minf(float(st.n), best))
		var pend := NAN
		if st.n <= 0.0: st.n = best
		elif best != float(st.n) and absf(log(ratio / float(st.n))) > absf(log(ratio / best)) + hold:
			# (swim r7, stress B61) the new number takes over on a beat that agrees with it: where the stroke's beat
			# falls on the breath's under the new count (its error passes zero; BR_LOCK_SWITCH, or a crossing between
			# two ticks), not wherever the breath happens to be. Switched at once, the stroke was up to half a turn off
			# its new beat (resting after the sprint, the slowing breath took 1 stroke a breath over 1 in 2 with the
			# stroke 0.19 turns off) and closed it over ~3 s. Under the old count the stroke stays locked meanwhile; the
			# new count's error runs through zero once in 1 / (|n new - n old| x the breath's frequency): 2 breaths at most.
			pend = wrapf(ph / TAU - at - best * (bt - b_at), -0.5, 0.5)
			var was: float = st.pend if float(st.get("pend_n", 0.0)) == best else NAN
			if absf(pend) < BR_LOCK_SWITCH or (is_finite(was) and signf(pend) != signf(was) and absf(pend) < 0.25):
				st.n = best
				pend = NAN
		st.pend = pend
		st.pend_n = best
		var err := wrapf(ph / TAU - at - float(st.n) * (bt - b_at), -0.5, 0.5)
		st.err = err
		var target := TAU * (float(st.n) * bhz - close * err)
		var mx := lerpf(BR_LOCK_MAX.x, BR_LOCK_MAX.y, clampf(act, 0.0, 1.0))
		want = clampf(target / rate - 1.0, -mx, mx) * clampf(w, 0.0, 1.0)
	st.corr = lerpf(st.corr, want, BM.expk(BR_LOCK_RATE, dt))
	return rate * (1.0 + st.corr)

## land cadence (steps per second) from the foot placer's step count while she walks; fades out when the steps stop
## (a standing foot adjustment is no gait: under 0.35 m/s the count is followed but no cadence comes of it)
func _breath_cadence(steps: int, speed: float, dt: float) -> float:
	_br_step_age += dt
	if speed < 0.35:
		_br_cad = 0.0
		_br_prev_age = 0.0
		_br_four.clear()
		_br_steps = steps
		return 0.0
	if steps != _br_steps:
		if _br_steps >= 0 and _br_step_age > 0.15:
			# (motion hybrid lever 3) the rate over the last left AND right step (a whole cycle: a run's left and right steps
			# differ by ~25 %), then eased by half: at a quarter per single step the estimate took ~8 steps to forget the
			# quick first steps, and the breath's N slid 11 -> 8 through the walk (stress B62)
			var hz := clampf(1.0 / _br_step_age, 0.5, 4.5)
			if _br_prev_age > 0.15: hz = clampf(2.0 / (_br_step_age + _br_prev_age), 0.5, 4.5)
			_br_prev_age = _br_step_age
			_br_cad = hz if _br_cad <= 0.0 else lerpf(_br_cad, hz, 0.5)
			# (recorded people's steps are not all alike: her pace is that of the last two pairs)
			_br_four.append(_br_step_age)
			if _br_four.size() > 4: _br_four.pop_front()
			if pw_w >= 1.0 and _br_four.size() >= 2: _br_cad = clampf(_br_four.size() / _br_four.reduce(func(a, b): return a + b), 0.5, 4.5)
		_br_steps = steps
		_br_step_age = 0.0
	if _br_step_age > 1.2: _br_cad = 0.0; _br_prev_age = 0.0
	return _br_cad

## after every rig update: count exhales begun (sub-steps included) and flag those with the head under water
func _breath_hooks(pose: Dictionary, s) -> void:
	exhale_underwater = false
	if thalassa_exact or not brain_out.has("exhaleCount"): return
	var n: int = brain_out.exhaleCount
	if _br_seen_exhales >= 0 and n > _br_seen_exhales and pose.has("headMat"):
		if (pose.headMat as Transform3D).origin.y < float(s.config.surface_y) - 0.05:
			underwater_exhales += n - _br_seen_exhales
			exhale_underwater = true
	_br_seen_exhales = n
	brain_out["exhaleUnderwater"] = exhale_underwater

## the breath in the skeleton (see the header above). Rotations about the chest's own axes, positions carried
## rigidly, the chest and belly given a small bone scale (skel["breath_scale"], applied by body_skin).
## spine_03 local: the point the rib cage's breathing turn is about (see _breath_body): BR_PIVOT on Thalassa's lengths.
## The one point of the rib cage her breath does not move: the stress test reads the chest's height there (J83)
func breath_pivot() -> Vector3:
	return BR_PIVOT + Vector3(0.0, neck_base - NECK_BASE_T * (pelvis_waist_len + waist_chest_len + neck_base) / (TRUNK_T + NECK_BASE_T), 0.0)

var lungs := Vector2.ZERO              # (28 Dec 2026) how full her chest and her belly are, for the jacket that lies on them (suit_cloth.gd): 1 = a full breath at rest
const LUNGS_WAVE := Vector2(0.03, 0.05) # of a breath: her belly fills a little before her chest
func _breath_body(skel: Dictionary, dt: float) -> void:
	if thalassa_exact or not brain_out.has("breathSignal") or dt <= 0.0: return
	var e: float = clampf(float(brain_out.breathSignal), 0.0, 1.0)
	var amp: float = float(brain_out.get("breathAmp", 1.0))
	var ex: float = clampf(float(brain_out.get("exertion", 0.0)), 0.0, 1.0)
	var depth := clampf(1.0 + (amp - 1.0) * 2.4, 0.6, 2.3)     # 1 at rest, ~2.1 at full exertion
	var es := e * depth
	var c: Transform3D = skel["spine_03"]
	var cx := c.basis.x.normalized()
	var cy := c.basis.y.normalized()
	var cz := c.basis.z.normalized()                                  # back
	var up_w := clampf(cy.dot(Vector3.UP), 0.0, 1.0)                  # 1 standing, 0 prone
	var ext := BR_EXT * es           # (the ribs lift the sternum whichever way she lies: breathing is not gravity's; a deeper breath after effort bends it further, J13, except under the kick's wave below)
	# (J71, model-agnostic) ROOT of the cruise's trunk bend reading 7.5 deg a kick at 20 Hz and 9.0 at 120 (band 6-8): the
	# breath's extension rode on the kick's wave as a slow 2 deg swing of the rib cage against the pelvis (0.36 Hz under
	# the 0.8 Hz kick), so a kick's peak-to-peak bend went by where the breath stood in it (per kick 6.6-10.1 deg; 5.4-7.9
	# before spine r1). The wave's sizes (SW_Y) were authored on a prone trunk that breathed 0.006 rad: the spine's
	# extensors are the wave's drivers, so while the wave runs through her trunk (_sw_wave_w, the share of a full cruise
	# wave in it) the breath bends it that little and fills the ribs instead (lift, breath_scale). The float, the rest
	# and the land keep spine r1's extension. Slow swing 2.0 -> 0.3 deg
	ext = lerpf(ext, BR_EXT_WAVE * es, _sw_wave_w)
	var lift := cy * (lerpf(0.0010, BR_LIFT * (BR_LIFT_K if _beats() else 1.0), up_w) * es)
	var sternum_l := Vector3(0.0, 0.032, -0.080)                      # spine_03 local: the front of the chest
	var st0: Vector3 = c * sternum_l
	# upper body: extend about spine_02 (the top tilts back, the sternum rises), lift along the chest's up
	# (spine r1) the rib cage extends about its own base (the thoracolumbar junction, spine_03's origin; BR_PIVOT): about
	# spine_02, 2.6 deg rocked her shoulders 9 mm and moved the reflex's resting palms; about the shoulder line (0.14 up)
	# it swung the base and undid the hips' breath (J98 0.93 deg) and the settle onto the palms (J83)
	# (J71, model-agnostic) ROOT of the settle going 1.8 deg past the float (st_over, 1.5 at most) and the hover's head
	# 20.1 deg forward of the trunk's line (head_hi, 20 at most): the pivot was spine_03's origin on any skeleton. On
	# Thalassa's that is 0.045 m under the base of the neck (of 0.400 from the hip line), on the MPFB one 0.117 (of 0.457),
	# so the same 2.9 deg swung the base of the neck 5.9 mm, not 2.3, and the trunk's line (base of the neck to the hip
	# line: what the settle, the float's arms and the head are measured against) rocked 0.75 deg with each breath, not
	# 0.33. The pivot keeps its place in the trunk: Thalassa's share of the hip line -> neck base length under the neck's
	# base (the same point on her lengths; on the MPFB skeleton 0.066 m up spine_03, so the upper and the lower ribs
	# share the turn, 2.6 and 3.3 mm). st_over 1.8 -> 1.5 (20 and 120 Hz), head_hi 20.1 -> 19.8, st_front_45 32.8 ->
	# 34.1, hover raise_lo 34.98 -> 35.03 at 20 Hz. (Tried: spine_03 about its own origin and only the neck and head
	# about this point: no change to J71, the measured base of the neck is the rib cage's own.) Known cost, measured at
	# spine_03's origin, which is now 0.066 m under the pivot and swings 3.3 mm against each breath: B91c J83, the
	# chest's settle onto a palm 3.8 mm and 3.4 back -> 5.4 and 1.4 (asked 0.4 of it back); B61 J13, the sternum's
	# path after effort 6.8 -> 8.0 mm (asked 8.0)
	var piv: Vector3 = c * breath_pivot()
	var rb := Basis(cx, ext)
	for b in ["spine_03", "neck", "head"]:
		var x: Transform3D = skel[b]
		skel[b] = Transform3D(rb * x.basis, piv + rb * (x.origin - piv) + lift)
	# (spine r1) the shoulder girdle floats on the rib cage: the ribs turn under the shoulder blades, the arms are not
	# carried (only the clavicle's inner end rides the sternum; the shrug below lifts the shoulders). Carried, 2.6 deg of
	# ribs rocked the shoulders ~6 mm, which re-timed the resting hands' re-grips (J78 arms apart 3 -> 10 of 79 at 20 Hz)
	# and swung a hanging hand 9 cm ahead of the thigh standing.
	for sd in ["l", "r"]:
		var cl0: Transform3D = skel["clavicle_" + sd]
		var sh0: Vector3 = skel["upperarm_" + sd].origin
		var in1: Vector3 = piv + rb * (cl0.origin - piv) + lift
		var d0 := sh0 - cl0.origin
		var d1 := sh0 - in1
		var q := Basis(Quaternion(d0.normalized(), d1.normalized())) if d0.length() > 1e-4 and d1.length() > 1e-4 else Basis()
		skel["clavicle_" + sd] = Transform3D(q * cl0.basis, in1)
	var s2: Transform3D = skel["spine_02"]
	skel["spine_02"] = Transform3D(Basis(cx, ext * 0.5) * s2.basis, s2.origin + lift * 0.35)
	# head: counter the chest's tilt and nod a little (the gaze stays where it was)
	var hx: Transform3D = skel["head"]
	skel["head"] = Transform3D(Basis(cx, -ext - BR_NOD * es) * hx.basis, hx.origin)
	# shoulders: each clavicle turns up about its inner end; the arm is carried with the shoulder
	var shrug := lerpf(0.0018, BR_SHRUG, up_w) * es * (lerpf(lerpf(BR_SHRUG_K.x, BR_SHRUG_K.y, ex), 1.0, float(scull.w) if scull.on else 0.0) if _beats() else 1.0)      # (bringing herself round her hands need her shoulders)
	for sd in ["l", "r"]:
		var cl: Transform3D = skel["clavicle_" + sd]
		var sh: Vector3 = skel["upperarm_" + sd].origin
		var arm := sh - cl.origin
		var al := arm.length()
		if al < 0.02: continue
		var ax := arm.cross(cy)
		if ax.length() < 1e-5: continue
		var rq := Basis(ax.normalized(), shrug / al)                    # arm x up: the outer end rises toward the chest's up
		skel["clavicle_" + sd] = Transform3D(rq * cl.basis, cl.origin)
		var d: Vector3 = cl.origin + rq * arm - sh
		for b in ["upperarm_", "lowerarm_", "hand_"]:
			var bx: Transform3D = skel[b + sd]
			skel[b + sd] = Transform3D(bx.basis, bx.origin + d)
	# chest opens, ribs and belly fill (bone scale in each bone's own axes)
	var sc := {"spine_03": Vector3.ONE + BR_OPEN * es,
		"spine_02": Vector3.ONE + BR_OPEN * (es * 0.6),
		"spine_01": Vector3(1.0 + BR_BELLY * 0.3 * es, 1.0, 1.0 + BR_BELLY * lerpf(1.0, 0.6, ex) * es)}
	skel["breath_scale"] = sc
	var c1: Transform3D = skel["spine_03"]
	var st1: Vector3 = c1 * (sternum_l * sc.spine_03)
	lungs = Vector2(brain.eval_asymmetric_breath(float(brain_out.breathPhase) - LUNGS_WAVE.x), brain.eval_asymmetric_breath(float(brain_out.breathPhase) + LUNGS_WAVE.y)) * lerpf(depth, 1.0, 0.40) if _beats() else Vector2.ZERO
	breath_dbg = {"sternum": st1 - st0, "depth": depth, "signal": e, "up_w": up_w, "ext": ext, "shrug": shrug}
# ============================================================== breath master clock (END)

# ============================================================== head upgrade (M04 head 0.1, BEGIN)
## Gary 28 Nov: "Head also needs an upgrade". Skeleton 22 -> 28 bones: the neck is two (neck_lower carries the tilt,
## neck_upper the nod and turn), two eyes, two upper lids and a jaw. Skeleton only, like the follow-through and the
## breath (built after them, from the final chest, skull base and head); all of it off when thalassa_exact (no skeleton).
##  - gaze chain: the eyes take the brain's goal at once (gazeGoalWorld, before its gaze spring and glance blend) with a
##    saccade; the head follows the brain's gaze spring (solve_head, neck half-life 0.1-0.24 s); the chest last (the
##    brain's curiosity torso yaw, half-life 0.68 s). The eyes cover what the head has not turned yet, up to their
##    soft limits (+-35 deg yaw, +-25 deg pitch); of the head's turn relative to the chest, neck_upper carries 85 % of
##    the nod / tilt and 75 % of the turn, neck_lower 50 % and 20 % (the rest rides the head bone itself).
##  - saccades: a goal more than SACC_TRIGGER from the fixation starts one (min-jerk, 20-55 ms by amplitude, then at
##    least SACC_REFRACT before the next); a goal that moves smoothly is pursued (its motion carried up to
##    PURSUIT_MAX, the rest closed with a short spring). Fixation is held in the world: the eyes counter every head bob.
##    Micro-saccades every 0.8-2.0 s while fixating, 0.25-0.45 deg, each one back toward the centre of the last.
##    Near goals (gazeGoalPos) converge the eyes (distance eased in dioptres).
##  - blinks (28 Dec 2026, Gary: "More natural, more weight, less robotic"; core/m04_body/blink.gd): a lid falls in about 80 ms, rests,
##    and is lifted slowly with a long soft end; no two are alike, the two lids never quite together, brows and eyes go along. They come
##    every 1.4-9 s at rest (x0.5 at full exertion), early on the start of an exhale when one is nearly due, and with 70 % of the
##    saccades over BLINK_SHIFT. The upper lid rides the eye's pitch (85 %): it follows the eye down, lifts a little with it.
##  - jaw: closed under water; on land or at the surface it opens with exertion (mouth breathing past ~30 %), wider on
##    the inhale, up to JAW_MAX, through a critically damped spring (never pops).
##  - soft neck limits (solve_head): the head's yaw / pitch goal saturates smoothly past 75 % of its range instead of
##    being clamped, so the head slows into its limits.
const NECK_SOFT_KNEE := 0.75      # share of the neck's range past which its goal saturates
const EYE_L := Vector3(-0.036, 0.098, -0.083)     # head local: the eyes' centres (the stand-in's big ceramic eyes)
const EYE_R := Vector3(0.036, 0.098, -0.083)
const EYE_RADIUS := 0.017
const LID_RADIUS := 0.0188
const EYE_YAW_MAX := 0.61         # rad (35 deg)
const EYE_PITCH_MAX := 0.44       # rad (25 deg), up and down
const EYE_SOFT_KNEE := 0.80
const SACC_TRIGGER := 0.035       # rad (2 deg) off the goal starts a saccade
const SACC_REFRACT := 0.16        # s between saccades
const PURSUIT_MAX := 2.2          # rad/s of goal motion the eyes carry smoothly
const PURSUIT_JUMP := 4.5         # rad/s: goal motion faster than this in a tick is a jump (a new target): a saccade takes it
const PURSUIT_VEL_HL := 0.05     # s: the goal's turn rate as pursuit sees it
const PURSUIT_HL := 0.06          # s: the residual pursuit error
const MICRO_EVERY := Vector2(0.8, 2.0)
const MICRO_AMP := Vector2(0.0045, 0.0080)
const MICRO_DUR := 0.022
const VERGE_HL := 0.10
const FAR_DIOPTRE := 0.05         # 20 m
const Blink := preload("res://core/m04_body/blink.gd")
const EyeLife := preload("res://core/m04_body/eye_life.gd")
const BrowTrail := preload("res://core/m04_body/brow_trail.gd")
const BLINK_REFRACT := 0.6        # s from one blink's start to the next
const BLINK_SHIFT := 0.30         # rad: a gaze shift this big may bring a blink
const BLINK_SHIFT_P := 0.70
const BLINK_BREATH_WIN := 0.9     # s: a blink this close to due waits for nothing and goes on the exhale's start
const LID_OPEN := 0.32            # rad: the upper lid's edge above the eye's centre line, looking straight ahead
const LID_TRACK := 0.85           # share of the eye's pitch the lid follows
var lid_down := LID_TRACK         # ... downwards; a body whose iris is drawn wide asks for less (girl_model.gd LID_DOWN, told by actor_rig.gd)
const LID_CLOSED := -0.52         # the edge where it meets the lower lid
const LID_UP_MAX := 0.80
const LID_HL := 0.022
const JAW_MAX := 0.13             # rad, mouth breathing at full exertion
const JAW_HL := 0.16
var head_fault := ""              # tests: "eyelimit" plants eyes without limits; "eyelag" slow saccades (J41)
var head_dbg := {}                # last _head_upgrade: eye angles, lids, blink closure, jaw, saccade / blink counters (tests, films)
var _hd_dt := 0.0                 # the whole frame (update_swim's sub-steps run the skeleton once, with the last step's dt)
var _hd := {}

## soft saturation of a normalised amount x >= 0: linear to knee, then easing to 1 (C1, never past 1)
static func _soft_sat(x: float, knee: float) -> float:
	if x <= knee: return x
	return knee + (1.0 - knee) * tanh((x - knee) / (1.0 - knee))

static func _mj(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * u * (10.0 - 15.0 * u + 6.0 * u * u)

## the unit vector a turned toward b by angle at most step
static func _rot_toward(a: Vector3, b: Vector3, step: float) -> Vector3:
	var ang := a.angle_to(b)
	if ang < 1e-7: return b
	if ang <= step: return b
	return a.slerp(b, step / ang).normalized()

## a rotation q split into swing (of the y axis) and twist (about y): returns [swing, twist]
static func _swing_twist(q: Quaternion) -> Array:
	var tw := Quaternion(0.0, q.y, 0.0, q.w)
	if tw.length_squared() < 1e-9: tw = Quaternion()
	else: tw = tw.normalized()
	return [q * tw.inverse(), tw]

## a basis turned (shortest arc) so its y runs along dir
static func _y_along(b: Basis, dir: Vector3) -> Basis:
	var y := b.y.normalized()
	var d := dir.normalized()
	if y.dot(d) < -0.999: return b
	return Basis(Quaternion(y, d)) * b

## the eye's soft-limited yaw / pitch (head frame) toward world direction d
func _eye_angles(hb: Basis, d: Vector3) -> Vector2:
	var hx := hb.x.normalized(); var hy := hb.y.normalized(); var hf := -hb.z.normalized()
	var yaw := atan2(d.dot(hx), d.dot(hf))
	var pitch := asin(clampf(d.dot(hy), -1.0, 1.0))
	if head_fault == "eyelimit": return Vector2(yaw, pitch)
	var e := Vector2(yaw / EYE_YAW_MAX, pitch / EYE_PITCH_MAX).length()
	if e > EYE_SOFT_KNEE:
		var f := _soft_sat(e, EYE_SOFT_KNEE) / e
		yaw *= f; pitch *= f
	return Vector2(yaw, pitch)

static func _eye_basis(hb: Basis, a: Vector2) -> Basis:
	var hx := hb.x.normalized(); var hy := hb.y.normalized(); var hf := -hb.z.normalized()
	var f := (hf * (cos(a.y) * cos(a.x)) + hx * (cos(a.y) * sin(a.x)) + hy * sin(a.y)).normalized()
	var z := -f
	var x := hy.cross(z).normalized()
	return Basis(x, z.cross(x), z)

func _head_upgrade(skel: Dictionary, s) -> void:
	if thalassa_exact or not skel.has("neck") or not skel.has("head"): return
	var dt := clampf(_hd_dt, 0.0, 0.25)
	var c: Transform3D = skel["spine_03"]
	var hd: Transform3D = skel["head"]
	var n2: Vector3 = (skel["neck"] as Transform3D).origin
	var cb := c.basis.orthonormalized()
	var hb := hd.basis.orthonormalized()
	var c_up := cb.y
	var c_fwd := -cb.z
	if _hd.is_empty():
		var rng := RandomNumberGenerator.new(); rng.seed = 1717
		_hd = {"rng": rng, "clock": 0.0, "fix": -hb.z, "goal_prev": Vector3.ZERO, "gv": Vector3.ZERO, "inv_d": FAR_DIOPTRE, "inv_v": 0.0,
			"sacc": false, "s_t": 0.0, "s_dur": 0.0, "s_from": Vector3.ZERO, "since_sacc": 1.0, "sacc_n": 0, "sacc_amp": 0.0,
			"m": Vector2.ZERO, "m_from": Vector2.ZERO, "m_to": Vector2.ZERO, "m_t": 1.0, "m_next": 1.0, "micro_n": 0,
			"blink_t": -1.0, "blink_due": 2.5, "blink_scale": 1.0, "since_blink": 9.0, "blink_n": 0, "blink_kind": "", "blink": null,
			"lid": [LID_OPEN, LID_OPEN], "lid_v": [0.0, 0.0], "jaw": 0.0, "jaw_v": 0.0, "life": EyeLife.new(), "brows": BrowTrail.new()}
	var H: Dictionary = _hd
	var rng: RandomNumberGenerator = H.rng
	H.clock += dt
	# ---- neck: two segments of fixed length from the base of the neck to the skull base (the gentle forward curve)
	var n0 := c.origin + c_up * neck_base - c_fwd * neck_back
	var seg_u := neck_seg_up if neck_seg_up > 0.0 else neck_seg
	var reach := (neck_seg + seg_u) * (0.995 if neck_rise <= 0.0 else maxf(0.995, minf(0.9995, neck_rise / (neck_seg + seg_u) + 1e-4)))
	if n0.distance_to(n2) > reach: n0 = n2 + (n0 - n2).normalized() * reach
	var chord := n2 - n0
	var dl := chord.length()
	var ch := chord / maxf(1e-6, dl)
	var pole := (c_fwd - hb.z) - ch * (c_fwd - hb.z).dot(ch)
	if pole.length() < 1e-4: pole = c_fwd - ch * c_fwd.dot(ch)
	var n1 := n0 + chord * 0.5 + pole.normalized() * sqrt(maxf(0.0, neck_seg * neck_seg - dl * dl * 0.25))
	if neck_seg_up > 0.0:
		var n_at := (neck_seg * neck_seg - seg_u * seg_u + dl * dl) / maxf(1e-6, 2.0 * dl)      # along the line to the middle joint, two bones of two lengths
		n1 = n0 + ch * n_at + pole.normalized() * (neck_side * sqrt(maxf(0.0, neck_seg * neck_seg - n_at * n_at)))
	var qc := cb.get_rotation_quaternion()
	var rel := qc.inverse() * hb.get_rotation_quaternion()
	var st := _swing_twist(rel)
	var lower := Basis(qc * (Quaternion().slerp(st[0], 0.50) * Quaternion().slerp(st[1], 0.20)))
	var upper := Basis(qc * (Quaternion().slerp(st[0], 0.85) * Quaternion().slerp(st[1], 0.75)))
	skel["neck_lower"] = Transform3D(_y_along(lower, n1 - n0), n0)
	skel["neck_upper"] = Transform3D(_y_along(upper, n2 - n1), n1)
	skel.erase("neck")
	# ---- gaze goal
	var o: Dictionary = brain_out
	var goal: Vector3 = -hb.z
	if o.get("gazeGoalWorld") is Vector3: goal = (o.gazeGoalWorld as Vector3).normalized()
	elif o.get("gazeDirWorld") is Vector3: goal = (o.gazeDirWorld as Vector3).normalized()
	var cyc: Vector3 = hd * ((eye_l + eye_r) * 0.5)
	var inv_goal := FAR_DIOPTRE
	if o.get("gazeGoalPos") is Vector3:
		inv_goal = 1.0 / clampf(cyc.distance_to(o.gazeGoalPos), 0.15, 1.0 / FAR_DIOPTRE)
		goal = ((o.gazeGoalPos as Vector3) - cyc).normalized()     # from her real eyes (the brain's head point is nominal)
	var r_inv := BM.crit(H.inv_d, H.inv_v, inv_goal, 0.0, VERGE_HL, dt)
	H.inv_d = r_inv.x; H.inv_v = r_inv.y
	var fix: Vector3 = H.fix
	var gp: Vector3 = H.goal_prev if H.goal_prev != Vector3.ZERO else goal
	H.goal_prev = goal
	H.since_sacc += dt
	H.since_blink += dt
	var blink_now := ""
	var err := fix.angle_to(goal)
	if not H.sacc and err > SACC_TRIGGER and H.since_sacc >= SACC_REFRACT:
		H.sacc = true; H.s_t = 0.0; H.s_from = fix
		H.s_dur = clampf(0.018 + 0.0011 * rad_to_deg(err), 0.020, 0.055)
		if head_fault == "eyelag": H.s_dur = 0.40     # planted (J41): slow eyes that arrive after the head
		H.sacc_n += 1; H.sacc_amp = err
		H.m_from = H.m; H.m_to = Vector2.ZERO; H.m_t = 0.0      # the micro offset goes with it
		(H.life as EyeLife).jumps(_eye_angles(hb, fix), _eye_angles(hb, goal), H.s_dur)
		if err > BLINK_SHIFT and rng.randf() < BLINK_SHIFT_P: blink_now = "shift"
	if H.sacc:
		H.s_t += dt
		fix = (H.s_from as Vector3).slerp(goal, _mj(H.s_t / H.s_dur)).normalized()
		if H.s_t >= H.s_dur:
			H.sacc = false; H.since_sacc = 0.0; fix = goal
	else:
		# pursuit: carry the goal's own smooth motion, close the rest with a short spring
		# (the goal's turn rate, low-passed: pursuit has a bandwidth, a shake of the goal is not followed)
		var gm := gp.angle_to(goal)
		var w := Vector3.ZERO
		if gm > 1e-7 and gm <= PURSUIT_JUMP * maxf(dt, 1e-4):
			var q := Quaternion(gp, goal)
			w = q.get_axis().normalized() * (gm / maxf(dt, 1e-4))
		H.gv = (H.gv as Vector3).lerp(w, BM.expk(0.6931 / PURSUIT_VEL_HL, dt))
		var gvl: float = (H.gv as Vector3).length()
		if gvl > 1e-6:
			fix = (Quaternion((H.gv as Vector3) / gvl, minf(gvl, PURSUIT_MAX) * dt) * fix).normalized()
		fix = _rot_toward(fix, goal, fix.angle_to(goal) * BM.expk(0.6931 / PURSUIT_HL, dt))
	H.fix = fix
	# micro-saccades while fixating
	if H.m_t < 1.0:
		H.m_t = minf(1.0, H.m_t + dt / MICRO_DUR)
		H.m = (H.m_from as Vector2).lerp(H.m_to, _mj(H.m_t))
	elif not H.sacc and H.since_sacc > 0.3 and H.clock >= H.m_next:
		var amp := rng.randf_range(MICRO_AMP.x, MICRO_AMP.y)
		var back: Vector2 = -(H.m as Vector2)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		if back.length() > 1e-5: dir = (dir * 0.6 + back.normalized()).normalized()     # each one back toward the centre
		H.m_from = H.m; H.m_to = (H.m as Vector2) + dir * amp; H.m_t = 0.0; H.micro_n += 1
		if (H.m_to as Vector2).length() > MICRO_AMP.y: H.m_to = (H.m_to as Vector2).normalized() * MICRO_AMP.y
		H.m_next = H.clock + rng.randf_range(MICRO_EVERY.x, MICRO_EVERY.y)
	var life: EyeLife = H.life      # (29 Dec 2026) her eyes read what she looks at, spot by spot; her pupils breathe
	life.step(dt, o.get("focusId"), 1.0 / H.inv_d if o.get("gazeGoalPos") is Vector3 else 0.0, float(o.get("exertion", 0.0)), 1.0 if String(o.get("mood", "")) == "alert" else 0.0, H.sacc)
	var mo: Vector2 = H.m + life.at
	var eye_dir := (Basis(hb.y.normalized(), -mo.x) * (Basis(hb.x.normalized(), mo.y) * fix)).normalized()
	var dist := 1.0 / maxf(FAR_DIOPTRE, H.inv_d)
	var p_fix := cyc + eye_dir * dist
	var ang := []
	for side in [0, 1]:
		var ec: Vector3 = hd * (eye_l if side == 0 else eye_r)
		var a := _eye_angles(hb, (p_fix - ec).normalized())
		ang.append(a)
		skel["eye_l" if side == 0 else "eye_r"] = Transform3D(_eye_basis(hb, a), ec)
	# ---- blinks
	var ex: float = clampf(float(o.get("exertion", 0.0)), 0.0, 1.0)
	if H.blink_t < 0.0:
		H.blink_due -= dt
		if blink_now == "" and H.blink_due <= 0.0: blink_now = "spont"
		if blink_now == "" and H.blink_due < BLINK_BREATH_WIN and o.get("exhaleStart", false): blink_now = "breath"
		if blink_now != "" and H.since_blink >= BLINK_REFRACT:
			H.blink_t = 0.0; H.since_blink = 0.0; H.blink_n += 1; H.blink_kind = blink_now
			H.blink_scale = lerpf(1.0, 0.5, ex)     # (exertion shortens the next interval; tests read it, J42)
			H.blink_due = Blink.gap(rng) * H.blink_scale
			H.blink = Blink.new(rng, blink_now, ex, {"alert": 1.0, "wonder": 0.4, "curious": 0.4}.get(String(o.get("mood", "serene")), 0.0), H.blink.kind if H.blink != null else "")
	var shut := Vector2.ZERO      # how far each lid is down, 0..1
	if H.blink_t >= 0.0:
		H.blink_t += dt; shut = (H.blink as Blink).at(H.blink_t)
		if H.blink_t >= (H.blink as Blink).ends: H.blink_t = -1.0
	var closure := maxf(shut.x, shut.y)
	H.blink_drag = Blink.drag(H.get("blink_drag", Vector2.ZERO), (H.blink as Blink).pull * closure if H.blink_t >= 0.0 else 0.0, dt)
	var lids := []
	for side in [0, 1]:
		var a: Vector2 = ang[side]
		var want := clampf(LID_OPEN + (LID_TRACK if a.y > 0.0 else lid_down) * a.y, LID_CLOSED + 0.12, LID_UP_MAX)
		var rl := BM.crit(H.lid[side], H.lid_v[side], want, 0.0, LID_HL, dt)
		H.lid[side] = rl.x; H.lid_v[side] = rl.y
		var la := lerpf(clampf(rl.x, LID_CLOSED, LID_UP_MAX), LID_CLOSED, shut[side])
		lids.append(la)
		var ec2: Vector3 = (skel["eye_l" if side == 0 else "eye_r"] as Transform3D).origin
		skel["lid_l" if side == 0 else "lid_r"] = Transform3D(Basis(hb.x.normalized(), la) * hb, ec2)
	# ---- jaw
	var under: bool = hd.origin.y < float(s.config.surface_y) - 0.02
	var jaw_goal := 0.0
	if not under:
		var bs: float = clampf(float(o.get("breathSignal", 0.0)), 0.0, 1.0)
		jaw_goal = JAW_MAX * smoothstep(0.30, 0.85, ex) * (0.55 + 0.45 * bs)
	var rj := BM.crit(H.jaw, H.jaw_v, jaw_goal, 0.0, JAW_HL, dt)
	H.jaw = clampf(rj.x, 0.0, JAW_MAX); H.jaw_v = rj.y
	skel["jaw"] = Transform3D(Basis(hb.x.normalized(), -H.jaw) * hb, hd * jaw_hinge)
	# ---- face (Route A lever 3a): what the brain's state asks of a face that can show it (the MPFB body's shape keys,
	# adapters/godot/body_model.gd; the stand-in has no face and ignores it). The mood and the effort set the goals
	# (FACE_MOOD; effort knits and narrows, and takes the smile away); a new thing looked at brings a brow flash
	# (FACE_FLASH s, a micro-expression: papers/systems/character_motion, under 500 ms, onset under 260 ms). Each channel
	# comes on fast (FACE_ON_HL) and lets go slower (FACE_OFF_HL), critically damped: no pops. Symmetric (felt expressions
	# are; it is posed ones that are asymmetric). Nothing reads this back: it only draws.
	var fmood: Vector4 = FACE_MOOD.get(String(o.get("mood", "serene")), FACE_MOOD.serene)     # raise, knit, smile, squint
	var e_k := smoothstep(0.35, 0.90, ex); var e_s := smoothstep(0.45, 1.0, ex)
	var fid = o.get("focusId")
	if fid != null and fid != H.get("face_focus") and String(o.get("focusKind", "")) in ["fauna", "kora", "console"]: H.face_flash = 0.0
	H.face_focus = fid
	var flash := 0.0
	if H.get("face_flash", -1.0) >= 0.0:
		H.face_flash = float(H.face_flash) + dt
		flash = sin(PI * clampf(float(H.face_flash) / FACE_FLASH, 0.0, 1.0))
		if float(H.face_flash) >= FACE_FLASH: H.face_flash = -1.0
	var fgoal := {"brow_raise": clampf(fmood.x * (1.0 - 0.6 * e_k) + 0.45 * flash, 0.0, 1.0), "brow_knit": clampf(fmood.y + 0.6 * e_k, 0.0, 1.0),
		"smile": fmood.z * (1.0 - 0.85 * e_k), "squint": clampf(fmood.w + 0.45 * e_s, 0.0, 1.0)}
	if not H.has("face"): H.face = {}; H.face_v = {}
	for k in fgoal:
		var x0: float = H.face.get(k, 0.0)
		var rf := BM.crit(x0, H.face_v.get(k, 0.0), fgoal[k], 0.0, FACE_ON_HL if fgoal[k] > x0 else FACE_OFF_HL, dt)
		H.face[k] = clampf(rf.x, 0.0, 1.0); H.face_v[k] = rf.y
	skel["face"] = (H.face as Dictionary).duplicate()
	skel["face"]["brow_raise"] -= Blink.BROW * (H.blink_drag as Vector2).x; skel["face"]["blink"] = closure; skel["face"]["pupil"] = life.pupil; skel["face"]["life"] = life.at      # her brows sink a little after the lid and come up after it
	var brows: BrowTrail = H.brows; brows.step(dt, _eye_angles(hb, fix), float((H.face as Dictionary).get("brow_raise", 0.0)))      # (29 Dec 2026) and they follow her gaze, a beat behind it
	skel["face"]["brow_l"] = brows.l; skel["face"]["brow_r"] = brows.r; skel["face"]["brow_aside"] = brows.aside
	head_dbg = {"eye_l": ang[0], "eye_r": ang[1], "lid_l": lids[0], "lid_r": lids[1], "closure": closure, "shut": shut, "jaw": H.jaw,
		"under": under, "sacc_n": H.sacc_n, "sacc_amp": H.sacc_amp, "sacc": H.sacc, "micro_n": H.micro_n, "life": life.at, "hops": life.hops, "pupil": life.pupil,
		"blink_n": H.blink_n, "blink_kind": H.blink_kind, "blink_scale": H.blink_scale, "goal": goal, "fix": fix, "dist": dist,
		"face": skel["face"]}
## (Route A lever 3a) the face's goals by the brain's mood: brow raise, brow knit, smile, squint (0..1 of each shape)
const FACE_MOOD := {"serene": Vector4(0.0, 0.0, 0.15, 0.0), "curious": Vector4(0.35, 0.0, 0.10, 0.08), "wonder": Vector4(0.70, 0.0, 0.35, 0.0),
	"playful": Vector4(0.20, 0.0, 0.60, 0.0), "alert": Vector4(0.60, 0.35, 0.0, 0.0)}
const FACE_ON_HL := 0.05       # s: an expression comes on (about 0.2 s to 90 %)
const FACE_OFF_HL := 0.25      # s: and lets go
const FACE_FLASH := 0.40       # s: the brow flash on a new thing looked at
const JAW_HINGE := Vector3(0.0, 0.072, 0.0)       # head local: where the jaw turns (by the ear; the stand-in's chin and lower lip hang from it)
# ============================================================== head upgrade (END)


const TOE_SOFT := 0.006; const TOE_RATE := 9.0      # m, rad/s
func _skeleton(pose: Dictionary, dt: float, s, env: Dictionary) -> Dictionary:
	var skel := {}
	var pm: Transform3D = pose.pelvisMat
	var cm: Transform3D = pose.chestMat
	var pb := _ortho(pm.basis)
	var cb := _ortho(cm.basis)
	var p0: Vector3 = pose.pelvisPos
	var p3: Vector3 = pose.chestPos
	var L := p0.distance_to(p3)
	var t0 := pb.y * L
	var t1 := cb.y * L
	var qp := pb.get_rotation_quaternion()
	var qc := cb.get_rotation_quaternion()
	skel["pelvis"] = Transform3D(pb, p0)
	var names := ["spine_01", "spine_02"]
	var us := [0.36, 0.68]
	for i in 2:
		var u: float = us[i]
		var h00 := 2.0 * u * u * u - 3.0 * u * u + 1.0
		var h10 := u * u * u - 2.0 * u * u + u
		var h01 := -2.0 * u * u * u + 3.0 * u * u
		var h11 := u * u * u - u * u
		var pos := p0 * h00 + t0 * h10 + p3 * h01 + t1 * h11
		var tan := (p0 * (6.0 * u * u - 6.0 * u) + t0 * (3.0 * u * u - 4.0 * u + 1.0) + p3 * (-6.0 * u * u + 6.0 * u) + t1 * (3.0 * u * u - 2.0 * u)).normalized()
		var b := Basis(qp.slerp(qc, u))
		var tw := Quaternion(b.y, tan) if b.y.dot(tan) > -0.99 else Quaternion()
		skel[names[i]] = Transform3D(Basis(tw) * b, pos)
	skel["spine_03"] = Transform3D(cb, p3)
	skel["neck"] = Transform3D(_ortho(pose.headMat.basis), pose.neckPos)
	skel["head"] = Transform3D(_ortho(pose.headMat.basis), pose.headMat.origin)
	# shoulder girdle
	var c_up := cb.y
	var c_right := cb.x
	var c_fwd := -cb.x.cross(cb.y)
	var surf = null
	if env.get("nearest_surface") != null and s.ground_walk_blend < 0.15:
		surf = {"floor_height": env.get("floor_height"), "nearest_surface": env.get("nearest_surface")}
	for side in ["L", "R"]:
		var sd := -1.0 if side == "L" else 1.0
		var arm: Dictionary = pose["arm" + side]
		var sh0: Vector3 = pose["shoulder" + side]
		var sc := p3 + c_up * 0.035 + c_right * (sd * 0.018)          # sternoclavicular joint
		var ua: Vector3 = (arm.mid - arm.root).normalized()
		var elev := asin(clampf(ua.dot(c_up), -1.0, 1.0)) + PI * 0.5   # 0 hanging, PI overhead
		var lift := clampf((elev - 0.52) * 0.5, 0.0, 0.62) * 0.55          # the clavicle's share of the girdle's rise
		var reach := clampf(ua.dot(c_fwd), 0.0, 1.0) * 0.30 - clampf(-ua.dot(c_fwd), 0.0, 1.0) * 0.12
		# (spine r3) the girdle under load (Fable critique_trunk.md rank 3; J100): a palm bearing her weight lets the chest
		# hang between the shoulder blades (they slide back on the ribs, GD_HANG), and the push drives them forward along
		# the arms (serratus, GD_PUSH) before the hands peel. The motor's push path (m02 SUP_PUSH_LIFT + SUP_PUSH_RISE,
		# motion r8) carries the headroom: protraction past the rest stays under ~8 mm so the first palm still peels.
		var ro: Dictionary = reflex_out.get(side, {}) if _reflex_on() else {}
		var load := 0.0
		if bool(ro.get("tact", false)) and bool(ro.get("contact", false)):
			load = clampf(float(ro.get("w", 0.0)), 0.0, 1.0) * lerpf(0.4, 1.0, clampf(float(ro.get("roll", 0.0)), 0.0, 1.0))
		var pushing := 1.0 if bool(ro.get("push_hold", false)) else 0.0
		reach += -GD_HANG * load * (1.0 - pushing) + GD_PUSH * pushing
		var want := Vector3(lift, reach, 0.0)
		# critically damped (half-life ~60 ms): the girdle follows the arm, a beat behind, never snapping
		var w := 11.5
		var g: Vector3 = girdle[side]
		var gv: Vector3 = girdle_v[side]
		var acc := (want - g) * (w * w) - gv * (2.0 * w)
		gv += acc * dt
		g += gv * dt
		girdle[side] = g; girdle_v[side] = gv
		var cv := sh0 - sc
		var rot := Basis(c_fwd, -sd * g.x) * Basis(c_up, sd * g.y)
		var sh := sc + rot * cv
		var dsh := sh - sh0
		skel["clavicle_" + side.to_lower()] = seg_xf(sc, sh, c_fwd)
		if dsh.length() > 1e-4:
			var pole: Vector3 = arm.mid + (arm.mid - (arm.root + arm.eff) * 0.5).normalized() * 0.3
			var g_land := clampf(s.ground_walk_blend, 0.0, 1.0) if _posture_on() else 0.0     # (posture) the land arm keeps its elbow angle
			var g_line := _sf_line * (1.0 - g_land)     # (swim flow) the trailing arm keeps its elbow angle too (this re-solve's soft reach bent it 9 deg more)
			if surf != null: surf["high"] = sh.y
			var na: Dictionary = solve_noclip_arm(sh, arm.eff, pole, surf, {"softReach": lerpf(lerpf(0.985, 0.999, g_land), 0.996, g_line), "softMargin": lerpf(lerpf(0.04, 0.004, g_land), 0.006, g_line), "wristRadius": lerpf(0.030, 0.075, pw_w)})
			var hm: Transform3D = pose["hand" + side + "Mat"]
			hm.origin += na.eff - arm.eff
			pose["hand" + side + "Mat"] = hm
			pose["arm" + side] = na
			pose["shoulder" + side] = sh
			pose["clavicle" + side] = sc.lerp(sh, 0.45)
		var a2: Dictionary = pose["arm" + side]
		skel["upperarm_" + side.to_lower()] = seg_xf(a2.root, a2.mid, a2.bendAxis)
		skel["lowerarm_" + side.to_lower()] = seg_xf(a2.mid, a2.eff, a2.bendAxis)
		skel["hand_" + side.to_lower()] = Transform3D(_ortho(pose["hand" + side + "Mat"].basis), pose["hand" + side + "Mat"].origin)
	# toes
	var get_floor = env.get("floor_height")
	lw_fin1 = lw_fin; lw_fin = [(pose.legL.finMat as Transform3D).origin, (pose.legR.finMat as Transform3D).origin]
	if limbs_weigh and not thalassa_exact: _weigh_legs(pose, dt, s, get_floor)
	for side in ["L", "R"]:
		var lg: Dictionary = pose["leg" + side]
		var fm: Transform3D = lg.finMat
		var ball: Vector3 = fm * Vector3(0, BALL_Y + fd_ball, SOLE_Z + fd_line)
		var want_b := 0.0
		var soft_b := -1.0
		if get_floor != null and s.ground_walk_blend > 0.5:
			# the least bend that keeps the toe end (centre and both corners) out of the ground; the planted sole lift
			# rolls the foot over the ball and leaves the toes to this (it only lifts for toes that a full bend can't clear)
			var g_b: float = get_floor.call(ball.x, ball.z)
			if is_finite(g_b) and (ball.y - g_b < 0.03 + (toe_len - TOE_LEN) or foot_measured):     # (lever 3a: within the toe's reach of the ground; the measured foot: anywhere, a tread up can be in reach)
				var tips := []
				for x in [0.0, 0.028 + fd_hwt, -0.028 - fd_hwt]: tips.append(Vector3(x, toe_len, 0.0 - (fd_ank + fd_line)))     # (the plate's plane)
				var deep_at := func(th: float) -> float:      # m: how deep the toe end lies in the ground, bent by th
					var tbs := fm.basis * Basis(Vector3.RIGHT, th)
					var deep := 0.0
					for tl in tips:
						var q: Vector3 = ball + tbs * tl
						var gq: float = get_floor.call(q.x, q.z)
						# (lever 3a, measured foot: and a tread the toe end reaches into from the ball's lower one, at most
						# 6 cm deep: its toes are 22 mm longer than the stand-in's and caught the nose of the next tread up,
						# stress J7 B37 at 20 Hz, which the walk's sole passes leave to these bent toes)
						if is_finite(gq) and (absf(gq - g_b) < 0.06 or (foot_measured and gq - q.y < 0.06)) and q.y < gq - 0.001: deep = maxf(deep, gq - q.y)
					return deep
				soft_b = -1.0
				var best := INF      # the shallowest bend, where none clears
				for i in 21:
					var th := float(i) * 0.05
					var deep: float = deep_at.call(th)
					# (25 Dec 2026, B17, B18: standing up out of a swim, a boot hanging point down over the beach had its toe end 3 mm
					# in; bending it only turns a thick sole's edge down, 27 mm at the last bend tried, and that one was kept)
					if deep < best - 0.0005: best = deep; want_b = th
					if soft_b < 0.0 and deep <= TOE_SOFT: soft_b = th
					if deep <= 0.0: break
				# (26 Dec, the girl's B2 at 30 Hz, a boot standing on its tip as it leaves the ground: straight and fully bent her toes
				# were 10 and 14 mm in, half bent 22: letting go they went through the deepest. They keep their bend until the way back is free)
				var was: float = toe_bend[side]
				if best > 0.0 and want_b < was and deep_at.call(lerpf(was, want_b, 1.0 - exp(-dt / 0.06))) > float(deep_at.call(was)): want_b = was
		# bends at once as far as the ground needs (the toes never go into it), relaxes smoothly
		var k := 1.0 - exp(-dt / 0.06)
		# (girl shore) a boot that hangs point down meets the ground with its very tip, and to free 2 mm of it the toes had to fold 57 deg in that tick: she lets the tip press in TOE_SOFT and folds at TOE_RATE
		var now_b := want_b
		if arm_stroke > 0.0 and want_b > toe_bend[side]: now_b = minf(want_b, maxf(soft_b, toe_bend[side] + TOE_RATE * dt * (1.0 if soft_b >= 0.0 else 2.0)))
		toe_bend[side] = maxf(now_b, lerpf(toe_bend[side], want_b, k))
		# ---- swim mix BEGIN (toes): in the water the toes flex with the ankle's whip (pointing fast, the water bends
		# them back up; easing back, they curl), lie a little curled in the stream and curl slowly while she hovers;
		# a critically damped spring carries them, and they keep still near the sand
		var sd_k := -1.0 if side == "L" else 1.0
		var tw := (1.0 - smoothstep(0.2, 0.6, clampf(s.ground_walk_blend, 0.0, 1.0))) * swim_foot_gain
		var t_want := 0.0
		if tw > 0.0:
			var curl := -0.10 * (1.0 - _smix_idle) - _smix_idle * (0.04 + 0.32 * (0.5 + 0.5 * _smix_n(_smix_time, 1.6, 8.0 + sd_k * 2.1)))
			t_want = clampf(SMIX_TOE_K * float(_smix_toe_drive[sd_k]) + curl, SMIX_TOE_LIM.x, SMIX_TOE_LIM.y) * tw
			if get_floor != null:
				var g_t: float = get_floor.call(ball.x, ball.z)
				if is_finite(g_t): t_want *= smoothstep(0.012, 0.06, ball.y - g_t - absf(fm.basis.y.y) * toe_len)
		var tr := BM.Crit.step(swim_toe[side], swim_toe_v[side], t_want, 0.0, 0.06, dt)
		swim_toe[side] = tr.x; swim_toe_v[side] = tr.y
		var tb := fm.basis * Basis(Vector3.RIGHT, toe_bend[side] + swim_toe[side])
		# ---- swim mix END (toes)
		var toe := Transform3D(tb, ball)
		lg["toeMat"] = toe
		skel["thigh_" + side.to_lower()] = seg_xf(lg.ik.root, lg.ik.mid, lg.ik.bendAxis)
		skel["calf_" + side.to_lower()] = seg_xf(lg.ik.mid, lg.ik.eff, lg.ik.bendAxis)
		skel["foot_" + side.to_lower()] = Transform3D(_ortho(fm.basis), fm.origin)
		skel["ball_" + side.to_lower()] = Transform3D(_ortho(toe.basis), toe.origin)
	_breath_body(skel, dt)     # (breath master clock)
	_follow_through(skel, dt, s)
	_soft_arms(skel, dt, s)
	if reflex != null: reflex.pin_skeleton(self, skel)     # (reflex) a palm on a surface stays on it
	_elbow_side(skel)     # (r6 elbows) last of the arm's passes: the elbow on its anatomical side
	if hands_work and people_swim and not thalassa_exact: _hands_work(skel, pose, s, get_floor, dt)     # (28 Dec) her hands work on the water: before the forearm's limit
	_forearm_roll(skel, dt)     # (drawn checks D4) and the hand's roll about the forearm inside a person's range
	if along.on:
		along.finish(skel)     # (28 Dec) ... and a hand that runs along something is laid on it on the forearm as it really is
		if reflex != null and _reflex_on():
			for k: String in ["L", "R"]: if along.ws[k] > 0.0 and along.hand != k and not reflex.hands[k].by.is_empty(): skel["hand_" + k.to_lower()] = _tips_out(skel["hand_" + k.to_lower()], reflex.hands[k].by, -1.0 if k == "L" else 1.0, clampf((float(along._g[k]) - 0.7) / 0.3, 0.0, 1.0))      # (leaving it she knows only what it was like where her hand last lay: in a round cave the rock comes up under her fingers)
	elif not along.drawn.is_empty(): along.drawn.clear()
	if limbs_weigh and not thalassa_exact: _weigh_arms(skel, dt)     # (2 Jan) last of the arm's passes: whatever set the hand, it comes there as a hand can
	_head_upgrade(skel, s)     # (head upgrade: neck_lower / neck_upper, eyes, lids, jaw)
	if fingers_on and not thalassa_exact: fingers.step(self, skel, pose, dt, s, env)     # (fingers 0.1) on the final hands
	pose["skel"] = skel
	return pose

## (2 Jan 2027) A limb has weight: limb_weight.gd, last after everything that may set a hand or a foot. Tests: false = every source drawn as it asks (stress --fault noweight)
var limbs_weigh := true
var lw_fin := []; var lw_fin1 := []      # her boots as they were drawn in the last step and the one before, whoever had them
var _lw := {}; var _lw_at := Vector3.INF; var _lw_went := Vector3.ZERO
func _lw_of(k: String) -> LimbWeight:
	if not _lw.has(k): _lw[k] = LimbWeight.new()
	return _lw[k]
func _weigh_legs(pose: Dictionary, dt: float, s, get_floor) -> void:
	var pel: Vector3 = pose.pelvisPos; _lw_went = pel - _lw_at if _lw_at.is_finite() else Vector3.ZERO; _lw_at = pel
	var body := _ortho((pose.pelvisMat as Transform3D).basis); var free: bool = s.ground_walk_blend < 0.02
	for side: String in ["L", "R"]:
		var lg: Dictionary = pose["leg" + side]; var ik: Dictionary = lg.ik; var fm: Transform3D = lg.finMat; var root: Vector3 = ik.root; var mid: Vector3 = ik.mid; var eff: Vector3 = ik.eff
		var foot := _lw_of("f" + side); var knee := _lw_of("k" + side); var fb := _ortho(fm.basis); var off := fm.origin - eff
		var to := foot.step(Transform3D(fb, eff), body, _lw_went, dt, free); var km := knee.step(Transform3D(Basis.IDENTITY, mid), body, _lw_went, dt, free).origin
		if not foot.busy() and not knee.busy(): continue
		var l1 := root.distance_to(mid); var l2 := mid.distance_to(eff)
		if get_floor != null and foot.busy():     # (behind what it was asked, but never deeper in the ground than that)
			var deep := 0.0
			for n_ in 6:
				var c := Vector3((0.028 + fd_hwt) * (1.0 if n_ < 3 else -1.0), [-0.026 - fd_heel, BALL_Y + fd_ball, BALL_Y + fd_ball + toe_len][n_ % 3], -0.048 - fd_ank)
				var a := fm * c; var z := to.origin + off + to.basis * c; var ga: float = get_floor.call(a.x, a.z); var g: float = get_floor.call(z.x, z.z)
				if is_finite(g) and is_finite(ga): deep = maxf(deep, minf(0.25, minf(0.0, a.y - ga) - (z.y - g)))
			to.origin.y += deep
		var j := LimbWeight.joint(root, to.origin, km, l1, l2, ik.bendAxis); var n := ik.duplicate(); n.mid = j[0]; n.eff = j[1]; n.bendAxis = j[2]; n.dir = ((j[1] as Vector3) - root).normalized()
		var out := lg.duplicate(); out.ik = n; out.finMat = Transform3D(to.basis * fb.transposed() * fm.basis, (j[1] as Vector3) + off); pose["leg" + side] = out
func _weigh_arms(skel: Dictionary, dt: float) -> void:
	var body: Basis = (skel["spine_03"] as Transform3D).basis.orthonormalized(); var late := false; var was := {"l": NAN, "r": NAN}
	for sd: String in ["l", "r"]:
		var ua: Transform3D = skel["upperarm_" + sd]; var la: Transform3D = skel["lowerarm_" + sd]; var hx: Transform3D = skel["hand_" + sd]; var root := ua.origin; var mid := la.origin
		var hand := _lw_of("h" + sd); var elb := _lw_of("e" + sd); var to := hand.step(hx, body, _lw_went, dt); var em := elb.step(Transform3D(Basis.IDENTITY, mid), body, _lw_went, dt).origin
		if not hand.busy() and not elb.busy(): continue
		var y := (hx.origin - root).normalized(); var e0 := em - root - y * (em - root).dot(y); var e1 := mid - root - y * (mid - root).dot(y)
		if e0.dot(e1) < 0.0 and minf(e0.length(), e1.length()) > 0.06: hand.rest(); elb.rest(); continue     # (a bent elbow asked over to its other side: between the two lies no arm)
		was[sd] = _roll_of(skel, sd); var j := LimbWeight.joint(root, to.origin, em, root.distance_to(mid), mid.distance_to(hx.origin), mid - root)
		skel["upperarm_" + sd] = Transform3D(Basis(_arc(mid - root, (j[0] as Vector3) - root)) * ua.basis, root)
		skel["lowerarm_" + sd] = Transform3D(Basis(_arc(hx.origin - mid, (j[1] as Vector3) - (j[0] as Vector3))) * la.basis, j[0]); skel["hand_" + sd] = Transform3D(to.basis, j[1]); late = true
	if not late: return
	if not elbow_fault: _elbow_side(skel)     # (on its way between two places an elbow keeps to its side too ...
	if forearm_limit_on: for sd: String in ["l", "r"]: _roll_kept(skel, sd, was[sd])     # ... and a hand to what a forearm can turn, unless it was asked further)
func _roll_of(skel: Dictionary, sd: String) -> float:
	return _fa_phi((skel["upperarm_" + sd] as Transform3D).origin, (skel["lowerarm_" + sd] as Transform3D).origin, (skel["hand_" + sd] as Transform3D).origin, (skel["hand_" + sd] as Transform3D).basis.x.normalized() * (1.0 if sd == "l" else -1.0), -1.0 if sd == "l" else 1.0)
func _roll_kept(skel: Dictionary, sd: String, was: float) -> void:
	var side := -1.0 if sd == "l" else 1.0; var hx: Transform3D = skel["hand_" + sd]; var S := (skel["upperarm_" + sd] as Transform3D).origin; var E := (skel["lowerarm_" + sd] as Transform3D).origin; var W := hx.origin
	var f := (W - E).normalized(); var u := (E - S).normalized(); var r: Vector3 = hx.basis.x.normalized() * -side; var w := smoothstep(0.05, 0.14, u.angle_to(f))
	if w <= 0.0 or not is_finite(was): return
	var ph := _fa_phi(S, E, W, r, side); var d := clampf(ph, FA_RANGE.x - 0.17, FA_RANGE.y + 0.17) - ph if is_finite(ph) else 0.0
	d *= 1.0 - smoothstep(0.17, 0.52, maxf(FA_RANGE.x - was, was - FA_RANGE.y))     # (asked past the stops itself: its own caller's)
	# (the short way to where it is asked may lead through what no forearm can turn: a tenth of a second of that is a hand turning over, the stop of the one side and then of the other would be a jump)
	d *= w * smoothstep(0.3, 0.6, r.cross(f).length()) * (1.0 - smoothstep(0.35, 0.7, absf(d)))
	if absf(d) > 1e-5: skel["hand_" + sd] = Transform3D(Basis(f, d * signf((u.cross(f) * side).cross(-u - f * (-u).dot(f)).dot(f))) * hx.basis, W)
static func _arc(a: Vector3, c: Vector3) -> Quaternion:
	var x := a.normalized(); var y := c.normalized(); return Quaternion(x, y) if x.dot(y) > -0.9999 else Quaternion.IDENTITY

## (r6 elbows; Gary 12 Dec "arms are bent the wrong way", B91c t=15.6 front) The anatomical guarantee: once the skeleton
## is final, each elbow is kept inside BM.elbow_limit's range about its shoulder-to-wrist line (the hand, a palm on the
## sand, the bone lengths stay). Every arm is solved with a pole from its caller and the solver (BM.two_bone) takes any
## pole, so the right pole belongs at each solve; our own solves keep theirs (BM.anat_pole: the swim arm, B44; the
## lie-down's chain, B50/B97), and with the limit off (test fault elbowfree) no case of ours draws a backward elbow.
## STANDS IN FOR limb_reflex's root (owned by the step-edge thread, not edited here; the exact change is written in
## plans/girl_body/motion_hybrid/r6_elbows/r6_elbows.md): its two solves (apply, pin_skeleton) carry the bend the arm had
## at her side across the new shoulder-to-hand line and add pole_nudge (the seabed's "elbow up off the sand"), so palms
## planted ahead of her head point both elbows up at her back (B91c/d 159-162 deg off the elbow's middle), and the wall
## touch folds a hanging forearm back (B90, 178-180). With that change in the reflex this pass turns nothing.
## Test J94 measures the drawn elbow every tick in every case (its own frame, not this one)
var elbow_turn := {"L": 0.0, "R": 0.0}   # deg the elbow was turned this frame (0: the arm's own side was valid)
var elbow_fault := false                 # tests (J94): planted, every elbow mirrored across its shoulder-to-wrist line (the pole flipped)
var elbow_limit_on := true               # tests (J94): false = the arms as their poles drew them (the state before r6)
## (drawn checks D4, Gary 13 Dec "elbows bending backwards") ROOT: every hand builder (swim_hand: the back of the hand
## to the body's back; the reflex palms; the grips) turns the hand in the world or body frame, and nothing tied that
## turn to the forearm it hangs from. Sculling and treading (B20-B29) the hand ended up to 90 deg past full pronation,
## the thumb pointing back from the side the elbow bends to; skinned, the forearm twist bones carry that roll and the
## elbow crease turns to the back. A person's forearm rolls from full supination (thumb out along the elbow's hinge,
## phi 0) through neutral (thumb to the side the forearm bends towards, 90) to full pronation (thumb in, ~180). Here
## the hand is turned about the forearm into FA_RANGE, measured on joint positions only (shoulder, elbow, wrist and
## the hand's own thumb-side axis), so it holds for any body. A hand that must come round through the forbidden arc
## moves at most FA_RATE (no flip from one stop to the other). tests/check_drawn.py D4 judges the drawn result.
const FA_RANGE := Vector2(-0.087, 3.229)     # rad: -5 .. 185 deg (people: supination 85, pronation 80-90 from neutral)
const FA_RATE := 8.0                         # rad/s the roll may be carried round to a stop
var fa_prev := {"l": NAN, "r": NAN}
var fa_held := {"l": false, "r": false}      # a stop holds the hand (or is letting it back into its range at FA_RATE)
var forearm_limit_on := true                 # tests: false plants the old unlimited roll (check_drawn --fault)
func _forearm_roll(skel: Dictionary, dt: float) -> void:
	if thalassa_exact or not forearm_limit_on: return
	var cb: Basis = (skel["spine_03"] as Transform3D).basis.orthonormalized()
	for sd in ["l", "r"]:
		var side := -1.0 if sd == "l" else 1.0
		var hx: Transform3D = skel["hand_" + sd]
		var ua: Transform3D = skel["upperarm_" + sd]
		var la: Transform3D = skel["lowerarm_" + sd]
		var S := ua.origin; var E := la.origin; var W := hx.origin
		var bend := acos(clampf((E - S).normalized().dot((W - E).normalized()), -1.0, 1.0))
		# (a straight arm has no hinge to measure against: the stop eases in as the elbow bends, 3 -> 8 deg)
		var w := smoothstep(0.05, 0.14, bend)
		var r: Vector3 = hx.basis.x.normalized() * -side     # the thumb side of the hand (rig hand frame)
		# ROOT (B90 at 60 Hz, 5.95 s: the stop turned a hand 90 deg in one tick as a wall touch handed it back): the roll is
		# read from the thumb side's part ACROSS the forearm. A hand between a reflex's frame and the stroke's can stand
		# with its thumb side along the forearm (the wrist bent 80-100 deg sideways; r.f 0.99): its part across is a sliver
		# whose direction swings 130 deg with a few degrees of hand, and the stop followed it. The roll about the forearm
		# is only a measure while the thumb side stands off the forearm's line: the stop fades out as it lies down along it
		# (17 -> 37 deg off it). (That wrist itself is a fault of the blend, not a roll: see the arms worker's report.)
		var r_f := r.dot((W - E).normalized()) if (W - E).length() > 1e-5 else 0.0
		w *= smoothstep(0.3, 0.6, sqrt(maxf(0.0, 1.0 - r_f * r_f)))
		var pu := _fa_phi(S, E, W, r, side) if w > 0.0 else NAN
		var tgt := pu
		if is_finite(pu):
			var pc := clampf(pu, FA_RANGE.x, FA_RANGE.y)
			var prev: float = fa_prev[sd]
			var past := pu < FA_RANGE.x or pu > FA_RANGE.y
			if is_finite(prev):
				if past:     # (past a stop: the stop it came to, not the nearer one across the back)
					pc = FA_RANGE.x if absf(prev - FA_RANGE.x) < absf(prev - FA_RANGE.y) else FA_RANGE.y
				# ROOT (drawn checks D2: B44 at 60 Hz, hand_r turned 118 deg in one tick at 8.23 s with the reflex idle): FA_RATE
				# was put on every change of the roll, and the roll is measured against the elbow's hinge. A nearly straight
				# arm's elbow swings round the arm in a tick or two (a few cm of elbow), the hinge with it, and a hand that
				# kept still in the world was then DRAGGED round after the hinge at FA_RATE: the stop itself made the flip.
				# The rate is for the one thing it was written for, a hand the stop holds coming off it (above all round
				# to the other stop): a hand inside its range that no stop held last tick is left as its builder turned it.
				if fa_held[sd]: pc = prev + clampf(pc - prev, -FA_RATE * dt, FA_RATE * dt)
			fa_held[sd] = past or absf(pc - pu) > 1e-4
			tgt = pu + (pc - pu) * w
		else: fa_held[sd] = false
		# a hand the reflex holds on a surface (or reaches for one) keeps its palm: for the held share the upper arm turns
		# about the shoulder-to-wrist line (the elbow swings round, as a person's humerus rotates), the forearm rolls for the
		# rest. The swing is carried (FA_SWING_RATE) both ways: it set in and let go in one tick, the arm jumped 22 cm (B90)
		var hold := 0.0
		if reflex != null and _reflex_on():
			var rh = reflex.hands[sd.to_upper()]
			if rh.kind != "": hold = clampf(rh.w * 4.0, 0.0, 1.0)     # (reaching too: a palm on its way to a wall rolled into it, B90 J50)
			# (a palm that has let go is held by nothing: handed back, its roll is the forearm's again by the share the
			# reflex has given up. Held at 4 w it stayed the reflex's until a quarter weight, and the turn back to the
			# stroke's hand ran 28-75 deg past the stop for 0.1-0.3 s with only the elbow's swing to answer it, B90 D4)
			if rh.phase == "withdrawing": hold = minf(hold, rh.w * rh.w)
		var n := (W - S).normalized()
		var th_want := 0.0
		if is_finite(pu) and hold > 1e-4 and absf(tgt - pu) > 1e-5:
			var want := pu + (tgt - pu) * hold
			var cur := pu
			for _i in 3:
				# (the swing turns the hinge about nearly the forearm's own line: a secant step on phi)
				var probe := 0.05 * signf(want - cur) if absf(want - cur) > 1e-4 else 0.0
				if probe == 0.0: break
				var p1 := _fa_phi(S, S + Basis(n, th_want + probe) * (E - S), W, r, side)
				var slope := (p1 - cur) / probe
				if not is_finite(slope) or absf(slope) < 0.2: break
				th_want = clampf(th_want + (want - cur) / slope, -FA_SWING_MAX, FA_SWING_MAX)
				cur = _fa_phi(S, S + Basis(n, th_want) * (E - S), W, r, side)
		# ROOT (drawn nightly 2, the odd body's B90 hovering by the rock wall, 5.77-5.98 s: her elbow 5-10 mm one way and
		# back every tick or two while the hand reaches for the wall, check_drawn D3 6 reversals before and 9 with the
		# hand's new ease-in): the swing went to what was asked at FA_SWING_RATE from the first tick, either way. A hand
		# turning to the wall passes the back of the forearm's range, where the stop it is nearest to changes: what is
		# asked of the swing goes 0.37, 0, -0.26, 1.0, -0.25 rad from tick to tick, and the upper arm went after each at
		# full speed, 4 rad/s one way and 4 rad/s back, 8 mm of elbow a tick. An upper arm is a mass: its swing gains
		# and loses speed over FA_SWING_HL (a spring, as every other part of her that follows a goal), no faster than
		# FA_SWING_RATE as before
		var th: float = move_toward(float(fa_th[sd]), th_want, FA_SWING_RATE * dt)
		if swing_mass:
			var r_th := BM.Crit.step(float(fa_th[sd]), float(fa_thv[sd]), th_want, 0.0, FA_SWING_HL, dt)
			th = float(fa_th[sd]) + clampf(r_th.x - float(fa_th[sd]), -FA_SWING_RATE * dt, FA_SWING_RATE * dt)
			fa_thv[sd] = r_th.y if absf(th - r_th.x) < 1e-9 else (th - float(fa_th[sd])) / dt
		# (no further than the elbow's anatomical side allows: _elbow_side's range, J94; B90 swung it 120 deg off)
		var th_pre := th
		for _j in 6:
			if absf(th) < 1e-4: break
			var lim: Dictionary = BM.elbow_limit(S, S + Basis(n, th) * (E - S), W, cb.x * side, cb.y, -cb.x.cross(cb.y))
			if float(lim.turn) <= 0.0: break
			th *= 0.5
		if absf(th) < 1e-4: th = 0.0
		if swing_mass and absf(th - th_pre) > 1e-9: fa_thv[sd] = (th - float(fa_th[sd])) / dt     # (cut at the elbow's range: it goes on from there)
		fa_th[sd] = th
		if th != 0.0:
			var R := Basis(n, th)
			skel["upperarm_" + sd] = Transform3D(R * ua.basis, S)
			skel["lowerarm_" + sd] = Transform3D(R * la.basis, S + R * (E - S))
			E = S + R * (E - S)
			if is_finite(pu): pu = _fa_phi(S, E, W, r, side)
		if not is_finite(pu):
			fa_prev[sd] = NAN
			continue
		var d := (tgt - pu) * (1.0 - hold)
		fa_prev[sd] = pu + d
		if absf(d) < 1e-6: continue
		var f := (W - E).normalized()
		var u := (E - S).normalized()
		var h := u.cross(f).normalized() * side
		var a := (-u - f * (-u).dot(f)).normalized()
		skel["hand_" + sd] = Transform3D(Basis(f, d * signf(h.cross(a).dot(f))) * hx.basis, W)
const FA_SWING_RATE := 4.0    # rad/s the held hand's upper-arm swing sets in and lets go
var fa_th := {"l": 0.0, "r": 0.0}
const FA_SWING_HL := 0.05     # s: the half-life the swing follows what is asked with
var fa_thv := {"l": 0.0, "r": 0.0}
var swing_mass := true     # tests: false, the swing goes after what is asked at FA_SWING_RATE from the first tick (stress --fault swingsnap)
const FA_SWING_MAX := 1.0     # rad: the most the held hand's upper arm is turned about the shoulder-to-wrist line
## the hand's roll about the forearm (rad, unwrapped about the middle of FA_RANGE): 0 thumb out along the elbow's hinge
## (supinated), PI/2 thumb to the side the forearm bends towards (neutral), PI thumb in (pronated). NAN: no hinge.
func _fa_phi(S: Vector3, E: Vector3, W: Vector3, r_thumb: Vector3, side: float) -> float:
	var u := (E - S).normalized(); var f := (W - E).normalized()
	var hc := u.cross(f)
	if hc.length() < 1e-5: return NAN
	var h := hc.normalized() * side     # the hinge, pointing out (lateral)
	var a := (-u - f * (-u).dot(f)).normalized()     # the side the forearm bends towards
	var r := r_thumb - f * r_thumb.dot(f)
	if r.length() < 1e-4: return NAN
	r = r.normalized()
	var mid := (FA_RANGE.x + FA_RANGE.y) * 0.5
	return mid + wrapf(atan2(r.dot(a), r.dot(h)) - mid, -PI, PI)

var _dbg_t := 0.0
func _elbow_side(skel: Dictionary) -> void:
	if thalassa_exact: return     # (the Thalassa port's own arms, as its golden traces have them)
	var cb: Basis = (skel["spine_03"] as Transform3D).basis.orthonormalized()
	var axis := cb.y
	var belly := -cb.x.cross(cb.y)
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var sgn := -1.0 if k == "L" else 1.0
		var ua: Transform3D = skel["upperarm_" + sd]
		var la: Transform3D = skel["lowerarm_" + sd]
		var hx: Transform3D = skel["hand_" + sd]
		var S := ua.origin; var E := la.origin; var W := hx.origin
		var lim: Dictionary = BM.elbow_limit(S, E, W, cb.x * sgn, axis, belly)
		var E2: Vector3 = lim.e if elbow_limit_on else E
		elbow_turn[k] = float(lim.turn)
		if elbow_fault:
			var dn := (W - S).normalized()
			var c := S + dn * (E2 - S).dot(dn)
			E2 = c - (E2 - c)
		if E2.distance_to(E) < 1e-7: continue
		var u0 := (E - S).normalized(); var u1 := (E2 - S).normalized()
		var q1 := Quaternion(u0, u1) if u0.dot(u1) > -0.9999 else Quaternion()
		var f0 := (Basis(q1) * (W - E)).normalized(); var f1 := (W - E2).normalized()
		var q2 := Quaternion(f0, f1) if f0.dot(f1) > -0.9999 else Quaternion()
		skel["upperarm_" + sd] = Transform3D(Basis(q1) * ua.basis, S)
		skel["lowerarm_" + sd] = Transform3D(Basis(q2) * Basis(q1) * la.basis, E2)

# ============================================================== swim wave (M04 swim wave 0.1, BEGIN)
## Gary 28 Nov: "whole body should undulate, legs, hips should work more." Target: Abzu's diver, free-diver footage.
## Measured before (stress B20): the torso already swung +-10 cm at the pelvis, but as one piece about the neck
## (chest, waist and pelvis within 0.5 rad of each other: a plank on a hinge), the legs scissored in antiphase with
## 26..71 deg of knee, and the cruise sat 26 deg nose-up. Now, off when thalassa_exact:
##  - one travelling wave: each segment's angle off the body axis is a sine of the kick phase, later and larger down
##    the chain (chest -> waist -> pelvis -> thigh -> shin -> foot). Angles of fixed-length segments: a bend, never a stretch.
##  - the kick comes from the hip: the thigh swings, the knee only gives (peaking as the thigh starts down,
##    straightening through the down-kick), the foot whips last. (The sizes are people's now: swim calib, SC_*.)
##  - legs together (swim_dol 1: a dolphin kick, the right leg SWIM_WAVE_SPLIT behind the left) once she streams
##    forward; hovering, treading, backing up keep Thalassa's alternating scull (swim_dol 0).
##  - the body levels as soon as she travels forward (it was blended by speed up to 4.7 m/s, so a 3.4 m/s cruise hung
##    half upright).
## Every line of it elsewhere in this file is marked "(swim wave)".
# (swim wave4: the lags down the body are the travelling wave's, _sw_lag)
const SWIM_WAVE_SPLIT := 0.30                      # rad: the right leg trails the left (two legs, not one tail)
var swim_dol := 0.0              # 0 alternating scull .. 1 legs together
var swim_wave_gain := 1.0        # tests: 0 plants a plank (stress --fault plank)
# ============================================================== swim wave (END)

# ============================================================== limb reflexes (M04 reflex 0.1, BEGIN)
## Gary 28 Nov: "add additional brains to hands and feet so everything moves more coherently and is context aware of
## the environment". Reflexes under the one brain: core/m04_body/limb_reflex.gd senses near each hand and foot and
## moves them; character_brain.gd reflex_gate says which may act. Once a frame, on the finished pose, before the
## skeleton pass (which pins a palm that is on a surface). Every line elsewhere in this file is marked "(reflex)".
func _reflex_on() -> bool:
	return reflexes and not thalassa_exact

## (r3 flow; natural_critique_r2 T1) 0..1: how far the motor's fingertip push from resting palms has run (m02 push_t,
## SUP_PUSH.x long; 0 when none runs). Published as pose.sup_push for the hand reflex and the tests: the palms push the
## sand while it runs
func _sup_push(s) -> float:
	if s == null or not ("push_t" in s): return 0.0
	var pt: float = s.push_t
	if pt <= 0.0: return 0.0
	return clampf(1.0 - pt / maxf(1e-4, float(s.SUP_PUSH.x)), 0.0, 1.0)

func _reflex_step(pose: Dictionary, dt: float, s, env: Dictionary, act_live: bool) -> Dictionary:
	pose["sup_push"] = _sup_push(s)     # (r3 flow) published before the reflex reads the pose
	if not _reflex_on(): return pose
	if reflex == null: reflex = LimbReflex.new()
	reflex.fault = reflex_fault; reflex.sweep = 1.0 if scull.on else 0.0; reflex.taken = along.ws; reflex.trails = along.rides
	pose = reflex.step(self, pose, dt, s, env, act_live)
	reflex_out = reflex.out
	brain_out["reflex"] = reflex_out
	return pose
var reflex_fault := ""            # tests: planted reflex faults (see limb_reflex.gd fault)
# ============================================================== limb reflexes (END)
# ============================================================== swim mix (M04 swim mix 0.1, BEGIN)
## Gary 28 Nov, on the swim wave: "there needs to be a mixture of scissoring knees / and undulating. need variance to
## sell the look. ankles, feet, toes, need movement too." Real swimmers drift between a flutter and a dolphin kick and
## their feet are floppy fins. Off when thalassa_exact. Every line of it elsewhere in this file is marked "(swim mix)".
##  - mixer: swim_flut (0 dolphin: legs together, the whole body one wave .. 1 flutter: alternating, scissoring knees,
##    a smaller wave and the pelvis' roll back) wanders on slow incommensurate sines and leans with the context:
##    sprint -> dolphin, slow or turning -> flutter, near the sand -> flutter, gliding -> legs together, a breath's
##    nudge. A critically damped spring carries it: no step, no step in its rate.
##  - the right leg's phase runs from SMIX_SPLIT behind the left (dolphin) to opposite (flutter), both wandering a
##    little; amplitude, left / right balance and the knee's give wander on their own sines; the down-kick is quicker
##    than the recovery by a share that wanders too; the whole kick's beat drifts within the breath lock's slack.
##  - feet: the ankle is driven by the shin's swing (water on the foot: pointed hardest late in the down-kick, eased
##    on the way up) through the fin spring, so the foot trails the shin like a fin; it points harder in the glide;
##    hovering, the ankles circle slowly. Toes (skeleton ball bones) flex with the ankle's whip and curl at rest.
const SMIX_BASE := 0.42                 # flutter share at a plain cruise, before the wander
const SMIX_WANDER := 0.44               # +- of the slow wander
const SMIX_HL := 0.8                    # s: the mixer spring's half-life
const SMIX_FLUT_TORSO := 0.75           # the body wave's share left in a full flutter
const SMIX_WHIP := 0.82                 # fin spring units (x 0.58 rad of ankle) per rad/s of the shin's swing (eased past 0.85)
const SMIX_POINT := Vector2(0.20, 0.26) # fin spring units: extra point streaming, and gliding
const SMIX_CIRCLE := 0.20               # rad: hovering ankle circles
const SMIX_TOE_K := 0.16                # s: toe bend per rad/s of the ankle's whip
const SMIX_TOE_LIM := Vector2(-0.50, 0.55)   # rad: toe curl .. toe extension
var swim_flut := 0.0                    # 0 dolphin .. 1 flutter (tests read it)
## (swim r11; critique r10 fault 1: "the push-off kick is a scissor", the right toe 0.29 s behind the left and the feet
## 31 cm apart at f212) ROOT: the mixer leans a slow swimmer into the flutter (sm_slow: hovering and paddling her legs
## alternate), and leaving a hover she is slow because she is starting: through the tip the flutter share stood at
## 0.83, so the wave her kick draws at full size from the start (wave_g by kick_intent) staggered the right leg
## SF_SPLIT (1.3 rad, a fifth of a cycle) behind the left. (Thalassa's antiphase offset, asym_kick, blends by swim_dol
## but in open water it reaches only the hover's paddle, a few per cent of a kick: not the scissor.) A start is a
## drive: her hips drive both legs into her line and her first beats come from the hips (m02 LAUNCH_HIP_S), the legs
## together, as a dolphin start is. While she drives (kicking for a speed she lacks, m02 kick_lack) the legs' share of
## the flutter gives way; as she reaches her speed it comes back at the mixer's own pace
const SMIX_DRIVE := Vector2(0.35, 0.75)   # m02 kick_lack: from this share of the asked speed lacking she drives, in full by this (a boost from a cruise lacks 0.3: a sprint, sprint_blend's)
const SMIX_DRIVE_HL := Vector2(0.15, 0.80)   # s: the drive's spring, taking hold .. letting go (SMIX_HL: the flutter comes back at the mixer's pace)
var swim_leg_flut := 0.0                # (swim r11) the flutter share her legs and wave draw: swim_flut, less while she drives
const LEG_GAP := Vector2(0.09, 0.02)    # m: (swim r11) the leg wave's two ankles at least this far apart across her body (the shins' 6.8 cm and room), and the floor's softness
var _smix_drive = BM.CritSpring1D.new(0.0)
var swim_leg_ph := {-1.0: 0.0, 1.0: 0.0}     # each leg's kick phase, before the timing warp (tests fit against it)
var swim_foot_gain := 1.0               # tests: 0 freezes the ankles and toes (stress --fault stiffoot)
var swim_toe := {"L": 0.0, "R": 0.0}    # toe bend added in the water (skeleton), and its rate
var swim_toe_v := {"L": 0.0, "R": 0.0}
var _smix_toe_drive := {-1.0: 0.0, 1.0: 0.0}   # the ankle's whip rate (rad/s) per leg, for the toes
var _smix_idle := 0.0                   # how much she hovers (idle ankles and toes)
var _smix_spring = BM.CritSpring1D.new(SMIX_BASE)
var _smix_drift := 0.0
var _smix_time := 0.0                   # the rig's clock, for the skeleton's toes

## smooth wander in -1..1: three incommensurate sines (rate independent, never steps); f in rad/s, sd a seed
static func _smix_n(t: float, f: float, sd: float) -> float:
	return sin(t * f + sd) * 0.5 + sin(t * f * 1.618 + sd * 2.3 + 1.1) * 0.3 + sin(t * f * 2.718 + sd * 3.7 + 2.3) * 0.2
# ============================================================== swim mix (END)

# ============================================================== swim calib (motion hybrid lever 4, BEGIN)
## The swim measured like people's underwater kick (tools/mocap/swim.py; gate J71 = tests/check_swim_calib.py; every
## number's source in plans/girl_body/motion_hybrid/lever4/swim.md). Off when thalassa_exact. Every line of it
## elsewhere in this file is marked "(swim calib)". What it changes on the swim wave and the swim mix:
## (LEVER 4b, swim abzu below: the beat, the knee's pulse, the trunk's sizes, the recoil's see-saw and the surge
##  stand-in described here were replaced; the arms' hold, the feed-forward springs and the fin by the beat remain.)
##  - beat: people kick 1.4-2.5 Hz (the wave ran 0.66 / 0.88 Hz, under any swimmer's); SC_HZ by effort.
##  - knee: people's knee is a brief pulse (flexes in ~18 % of the kick as the thigh starts down, extends through the
##    down-kick, straight through the up-kick) peaking ~60 deg; it was a sine of 14..46 deg. _sc_pulse.
##  - trunk: people's lower trunk swings 27 deg, upper 12 (the pelvis segment swung 46): SC_TORSO.
##  - recoil: the wave used to hang from a fixed neck, so her centre of mass heaved 0.077 body heights a kick
##    (people 0.023: water cannot hold the head still while the hips and legs swing). The neck now gives way against
##    the rest of the body's swing (SC_RECOIL of the momentum balance), so the head and shoulders heave as people's do.
##  - surge: a swimmer's speed peaks at the end of the down-kick. The motor's speed is smooth (it does not know the
##    kick), so the body rides SC_SURGE ahead and behind the motor's point, legs' beats summed (a flutter's cancel).
##    STAND-IN, root: the thrust belongs in the motor (m02 has glide_pulse_amp on its own clock, swim_phase, that also
##    bobs the camera at 0.99 / 1.69 Hz whatever the legs do). Removal: the motor takes its thrust pulse and its bob
##    from the rig's kick phase; then this offset and the motor's own bob both go.
##  - arms: travelling forward she holds them back along the body (Abzu; a streamlined body, the water trails them);
##    hovering, treading, backing up keep Thalassa's sculls. Leaving a hover the hands sweep out and back once: the
##    pull. SC_ARM_HOLD.
##  - springs: the ankle's spring now rides the wave's own motion (feed-forward: the state is carried with the
##    target), which replaces SWIM_WAVE_DIRECT (85 % of the path bypassed the spring because it lagged); the fin
##    spring's stiffness goes with the kick rate squared (water load on a foot goes with its speed squared), so the
##    foot trails the shin by the same share of a kick at any beat.
const SC_HZ_REF := 0.66                            # Hz: the beat the fin spring and the toes were tuned at (swim mix)
const SC_KNEE_MIN := 0.08                          # rad: least knee bend (the IK keeps 4 deg: a straight leg has no knee side)
const SC_ARM_HOLD := Vector3(0.215, -0.365, 0.035) # m from the chest: hand out to the side, along the axis (behind), toward the belly
const SC_ARM_ARC := 0.13                           # m: the hands sweep this far out on the way back (the pull)
var sc_hold := BM.CritSpring1D.new(0.0)            # 0 sculling in front .. 1 arms held back
var _sc_hold_hist := []                            # (living hover) [time, sc_hold] over the last SC_HOLD_TRAIL s
var _sc_hold_trail := 0.0                          # (living hover) the trailing arm's hold: sc_hold SC_HOLD_TRAIL s ago as it lets go (at once as it takes the trail up)
var _sc_hold_lead := -1.0                          # (living hover) the side whose arm leaves the trail first
const HV_TRIM_ELBOW := 0.45                       # rad: (living hover) keeping her trim, her arms lie at the reach of this elbow bend (38 deg: long and soft; critique fault 9 asks 20-50)
var _ft_arm := 0.0                                 # (living hover) her trim (m02 floor_trim) as her body and arms take it
const FT_ARM_T := 0.30                             # s: (living hover) ... over this (first order)
const HV_GLIDE_V := Vector2(0.06, 0.20)            # m/s: (living hover) her long arms of the glide-in give way to the float's bent scull as she slows through this
const SC_HOLD_TRAIL := 0.15                        # s: (living hover) the trailing arm lets go of the trail this long after the leading arm (critique fault 9: onsets at least 0.08 s apart)
# ---- (r3 flow, BEGIN; natural_critique_r2 T3 and T5, Gary 11 Dec "as natural as possible, not robotic") her arms
## leaving a seabed hover, and coming in over sand she has not yet felt.
## ROOT of the frog pull (T3: forearms plumb under her, elbows 116 deg, wrists 10 cm over the sand): leaving the hover
## nothing drew the first stroke. The float's scull (nbp_w) let go as she meant to swim, and the trail's hold (hw) comes
## only with her speed, so between the two the arm's drawn place fell back to Thalassa's base idle, the upright float's
## hands 0.5 m in front of the chest: lying prone that is straight under her. The push-off's pull (po_*) that should have
## carried the hands back runs on her tip, and from a level hover the tip is all but done as it starts (po_own 0.65 ->
## 0 in 0.4 s). And the glide-in's long arm (tr_w) came back on as her speed rose through HV_GLIDE_V, stretching that
## under-her line to the long reach: the hand dropped at the sand as the elbow folded.
## Now her first stroke out of a seabed hover is drawn as a stroke (FL_*): each hand, once the sand has let it go (its
## reflex weight under FL_FREE_W, the motor's fingertip push done), sweeps round its shoulder from where it is, out and
## back along her body to the trail (the held trail's place, where the stream's hold takes it over), its line near
## level (at most FL_BELLY under it), its elbow soft and its wrist kept FL_CLEAR over the sand it pulls over; the second hand goes FL_LAG after the first (the
## one the sand lets go of first leads), and the stream's hold (hw) takes each arm over at the trail. Until its pull
## starts a hand stays where it is drawn (the reflex's hand) instead of falling to the base idle.
## ROOT of the approach's dip (T5: the left wrist 13 cm over the sand before any hand had noticed it): the flare's
## sweep forward from the trail passes under the shoulder, and the long glide arm (tr_w) stretches the hand out along
## that line, down at the sand. Until a hand of hers has noticed the sand (the reflex leaves idle) she has not felt it:
## coming in over it in her trim she carries her free hands clear of it (HV_CLEAR over the sand under them, never above
## her shoulder's level and HV_CLEAR_UP), the hand lifted and the elbow bending to carry it; once felt, over HV_FELT_T,
## her arms are the float's again
const FL_FREE_W := 0.95                            # the reflex weight under which the sand has let a hand go (its pull may start). (r4 launch, natural_critique_r3 R1: 0.5 -> 0.95. The pull began only once the reflex had half handed the arm back, and until then the rig's arm under the reflex's hand stayed where the hand peeled (_fl_path, not yet): as the weight eased out over ~0.3 s the hand blended toward a place left behind on the sand while she sped off, the right forearm 32 deg off plumb at 0.72 m/s. The pull starts as the reflex begins to hand the peeled hand back, so what the weight blends toward is the stroke, moving with her)
## (r4 launch, R1: the pull blends in earlier) the reflex now carries a peeled palm with her shoulder TOUCH_CARRY_T 0.40 s
## off the sand before it hands it back (limb_reflex, r3 R1): the second hand's pull began ~0.45 s after the first's and,
## on the first's tempo that far behind, had barely begun as its weight eased out (B91c 30 Hz: its sweep began after
## 20.0 s, J87). A late second hand closes up on the first's tempo instead. (Starting its pull under the carry, at the
## peel, was tried: the stroke ran on under the carried hand and the hand-back blended it down to 112-134 mm over the
## sand at 1.5 m/s in B91d, J78 swim-off)
const FL_CATCH := Vector2(0.15, 0.25)          # s: the second hand's lag behind the first that a late hand-back closes up to, and over how long
const FL_GO_V := 0.10                             # m/s: (push lift) under way at this a peeled hand's pull starts though the other palm is still on the sand
const FL_LAG := 0.12                               # s: the second hand's pull starts at least this long after the first's (critique T3: at least 0.08)
const FL_PULL_T := 0.90                            # s: a hand's sweep from where it is to the trail (PO_PULL_S, the motor's first stroke). (r5 approach: 0.80 -> 0.90, an unhurried pull: its hand ~1.3 m round at ~2.2 m/s at most)
## (r5 approach) FL_VMAX's speeds were 0.60 .. 1.00 m/s. With her pulls now pushing her (m02 ARM_PULL_K) that was a loop:
## off her kick at 0.56 m/s the first pull crept at 0.5 m/s and hardly pushed, she hung at 0.57-0.60 m/s for 0.4 s, and
## once a little push took her past 0.6 the cap opened and both hands swept at 3 m/s at once (2.5 m/s2). Her kick takes
## her past 0.25-0.55 m/s before the pulls begin, so the slow cap still holds a hand peeled off the sand at rest
const FL_QUICK := 0.40                               # of that, once the scull that turns her (turn_scull.gd) has swept her arms back
const FL_VMAX := Vector4(0.50, 1.6, 0.25, 0.55)    # (r7 ceiling, fault 4: y 2.4 -> 1.6, the right pull's wrist read 2.65 m/s against its shoulder; with the stream's take-over of the trailing arm it still reads ~2.3) m/s: the sweeping hand against its shoulder at most x while she is slower than z m/s, y from w (natural_critique J78: a hand near the sand at most 0.9 while she is slow)
const FL_BELLY := 0.26                             # rad: the pull's line at most this far under her level (toward her belly; 15 deg)
const FL_CLEAR := 0.20                             # m: the pulling hand's wrist over the sand under it (critique T3: at least 0.15)
const FL_ELBOW := Vector2(0.60, 0.35)              # rad: the pull's elbow at its start (eased in from the drawn arm's) and the bend it adds mid-sweep (a soft arm: at most ~55 deg; critique T3 at most 90)
const FL_POLE := Vector3(0.20, -0.05, -0.30)       # m: the pull's elbow pole from the shoulder: out, along her axis, toward her belly (the elbow up toward her back: a high elbow, the forearm not hanging)
const FL_HOLD_IN := 0.10                           # s: from the swim-off's start each arm's hold on where it is comes in over this
const FL_MAX := 3.0                                # s: the swim-off's stroke is over by this at the latest
## (r4 launch; natural_critique_r3 R4: "aeroplane arms", the wrists 1.14 m apart at f290, hands over the elbows) ROOT: the
## carriage was a height band, HV_CLEAR 0.31 m over the sand (driven by r2's 250 mm check). With her shoulders 0.25-0.30 m
## over the sand only a level arm reaches 0.31 m, and the flare's arm, coming forward from the trail as she slows, was
## lifted there wherever it was: out to the side at shoulder height, and the water's pendulum swung it wide on round
## (its low tone, the arm at its length). Over sand she has not felt the clearance is along her line now
## (_hand_line_clear): she keeps her arms relaxed along her body (Abzu's diver keeps them along her body in the glide
## and floats them forward as she stops: here as she has felt the sand), the elbow soft (HV_CARRY), held lightly
## (PD_TAKE_K), and a hand is lifted only as far as HV_CLEAR over the sand: the wrist height at which no part of a
## relaxed hand can meet it (test FL_DIP 150 mm: fingertips 0.106 m off the wrist plus the fend's 0.035 m), with
## HV_CLEAR - FL_DIP of room for the arm's spring to trail its aim
const HV_CLEAR := 0.21                             # m: (T5; r4 launch 0.31 -> 0.19) coming in over sand she has not felt, her free wrists this far over it (test J89 FL_DIP 0.150)
const HV_CARRY := Vector3(0.20, 0.20, 0.20)        # (r4 launch) the carried arm, relaxed forward along her line: m out from the shoulder, rad under her line toward the sand (lifted further if the sand is near), rad of elbow (HV_TRIM_ELBOW's long soft arm)
const HV_OUT := 0.21                               # m: (r4 launch) a carried hand at most this far out from its shoulder across her body (wrists 0.254 + 2 x 0.20 apart and the elbows' bow: J89 FL_SPAN 0.80)
const HV_CARRY_T := Vector2(0.08, 0.45)            # s: (r4 launch) each arm takes the carriage up, and lets it go, at its own pace: the lead arm (_sc_hold_lead) .. the other (J86: not on one tick)
const HV_VMAX := 0.85                              # m/s: (r4 launch) a carried hand about its shoulder at most. (r5 approach: 1.6 -> 0.85, under the reflex's seabed reach, J78 NT_VREACH 0.9, and the critique r4's 1.2 for the carriage)
var _cl_aim_l := {}                                # (r4 launch) side -> the carried aim last step, from the shoulder in her chest's frame
var _cl_e := {-1.0: 0.0, 1.0: 0.0}                 # (r4 launch) side -> 0..1: the carriage's hold on that arm (eased, HV_CARRY_T)
## (r4 launch) the arm carried forward comes from the trail under her shoulder, and that needs room: passing under, the
## hand is drawn in to the depth the sand leaves (the elbow folds), and hovering low (her shoulder ~0.25 m over the sand,
## B44) the hand came in onto her shoulder, the elbow folded to its stop and swung over (14.7 m/s, J5 at 120 Hz). With
## less than HV_ROOM of reach left under the shoulder (the reach at a ~130 deg elbow) as the carriage takes a trailing
## arm up, she keeps it along her body instead (HV_CARRY's angle, behind): decided as the carriage takes the arm, held
## for that carriage (from then on it only goes toward forward), and eased over HV_ROOM_T if it changes (she rose, or
## the hand is already in front). (r4 rate) the choice is a smooth 0..1 of the room and of how far behind the hand is,
## not a yes/no on a tick: see _update_swim_step
## (r4 launch) and only an arm that needs it: a diver resting in her trim 0.45 m over the sand sculls there, her hands
## 0.32 m or more over it (lever 5 r2, B91: elbows 60-110 deg, an 8-15 cm scull), untouched. The carriage takes an arm as
## she comes down toward the sand (the room under her shoulder, HV_ROOM's, from HV_NEED.w to HV_NEED.z), or as its free
## hand (the float's, the scull's) comes down toward it (HV_NEED.y to x m over it), whichever is the nearer
const HV_NEED := Vector4(0.22, 0.32, 0.17, 0.24)  # m: the free wrist over the sand: carried in full at x, none from y; the room under her shoulder: in full at z, none from w
const HV_ROOM := 0.15                              # m: the reach under the shoulder that a trailing arm needs to come forward. (r4 rate: 0.20 -> 0.15, with HV_ROOM_W.x 0.03 the choice is all back at 0.12 and all forward at 0.18: the rooms met as the carriage takes an arm up are 0.035-0.118 hovering low (B44, B91d's swim-off: back), 0.19-0.20 coming down (B91b), 0.18-0.24 in B91c: none of them on the band, so no case's pose hangs on how a rate reads its room)
const HV_BK_HOLD := 0.10                           # (r7 ceiling, J96) the carried arm's forward/back choice follows the arm while its carriage is under this, held more as it comes in (smooth)
const HV_ROOM_T := 0.30                            # s: the carried arm's forward/back choice eases over this if it changes
var _cl_bk := {-1.0: 0.0, 1.0: 0.0}                # (r4 launch) side -> 0..1: the carried arm lies back along her body (1) or forward (0)
var _cl_bk_go := {-1.0: 0.0, 1.0: 0.0}             # side -> its target: as the carriage takes the arm up, then only ever toward forward for that carriage
const HV_ROOM_W := Vector2(0.03, 0.05)              # m: (r4 rate) the choice goes over this either side of HV_ROOM, and of the hand level with the shoulder along her axis
const HV_CLEAR_UP := 0.05                          # m: ... but never more than this over her shoulder's level (no arm raised over her head)
const HV_CLEAR_LIFT := 0.04                        # m: (T5) a hand the carriage lifts this much is carried in full (_pd_carry: the stream along the lifted arm all but straightens it, and it keeps its elbow's side)
const HV_FELT_T := 0.4                             # s: once a hand has noticed the sand, the carriage clear of it lets go over this (first order); 0.4 so the felt arm hangs back into the stream before the brush rather than after (B91c 120 Hz J78 natural lowering)
var _fl := {}                                      # the swim-off from a seabed hover: {"t", "on": {side: s its pull started, -1 not yet}, "from": {side: _fl_drawn's as its pull started}, "u": {side: its sweep's progress 0..1}, "hist": [(t, the first hand's u)]}
var _fl_swept := 0.0                               # (r5 approach) m the swim-off's pulling hands have swept along their arcs since the motor last felt it
var _fl_drawn := {}                                # side -> {"d": the drawn wrist last frame from its shoulder, in her chest's frame (out, along the axis, toward the belly), "h": its height over the sand}
var _sand_felt := false                            # (T5) a hand of hers has noticed the sand since she took her trim
var _sand_unfelt := 1.0                            # (T5) the carriage clear of the unfelt sand (eased)
## (r5 approach; natural_critique_r4 R1: "a fast double arm swing on the approach", both arms from the trail to straight
## ahead in 0.5 s, down under her at 2.4 m/s against the shoulders, then held still) ROOT: the carriage took both arms on
## the same ticks (HV_NEED: both wrists near the sand at once), up in HV_CARRY_T.x 0.08 s, by the shortest path (under
## the shoulder, _hand_line_clear), and the HV_VMAX limit on its aim did not hold the drawn wrist (the pendulum's PD
## overshot it). A relaxed diver glides in with her arms trailing and brings a hand forward when she feels for the
## bottom. So now: a trailing arm the carriage takes stays along her body behind (bk 1) over sand that hand has not
## noticed; as its own reflex notices the sand it swings forward round her side over HV_SWING_T (a minimum-jerk swing,
## the reflex's reach coming in over it from the arm where it is), and only then does that arm's carriage let go (its
## own felt sand, _cl_felt, over HV_FELT_T). The other arm trails on until its own hand notices
const HV_SWING_T := 1.6                            # s: an arm's own swing forward from the trail round her side, eased (smoothstep: its hand ~1.2 m round at 0.9 m/s at most, test J78 NT_VREACH 0.9 while its reflex reaches; critique r4: at least 0.8 s per arm)
const HV_SWING_L := 0.95                           # m: about the length of that swing's path round her side (~0.42 m x (pi - 2 x the carriage's 0.42 rad out))
const HV_RX_V := 0.24                              # m/s: the swing's own speed against the shoulder while its reflex's reach has not yet taken the hand (x 1 / (1 - w))
const HV_RX_W := Vector3(0.4, 0.55, 0.15)          # ... less by up to x about w y (a bell z wide): there the reflex's blend turns through its midpoint (limb_reflex _blend_hand, w 0.5) and its own pace jumps a tick, and the swing's share on top of it ran the hand 0.94 m/s. Once the reflex holds the hand (w near 1) the swing, unseen under it, goes at HV_VMAX
const HV_SWUNG_T := 0.15                          # s: a swung arm's carriage lets go over this (first order; the carriage draws the arm in full down to 0.2 of its hold, so HV_FELT_T's 0.4 s kept it lifted 0.9 s on, into its hand's own reach)
const HV_FOLLOW := 0.3                             # the other arm follows once the first arm's swing is this far through (its swing time): its carriage gone before its own hand reaches for the sand (still carried as it touched, its drawn arm could not hold the touch and the hand lifted off again, J78)
const HV_VLIM_T := 0.06                            # s: the swing's speed limit eases to a new value over this
const HV_TCH_T := Vector2(0.3, 1.5)                # s: (r5 approach, critique r4 R5) her long arms kept while a hand is busy with the sand: in, and out after
# (J71 branch; B44 at 120 Hz) ROOT of a second brush 0.56 s after the first (J57 asks 3 s between them): held at 0.040
# the drawn wrist put the flat palm's centre ON the 20 mm line J57 counts as a touch (its least in the 3 s after the
# brush 20.0006 mm: a pass by 0.6 um), so 0.1 mm of any change to her trunk read as a touch (19.90 mm with the spine's
# lines as authored, update_swim's chain). 0.045: one brush at 20 and 120 Hz, the rise after it 21 / 18 mm as before
# (60 at most), B91 / B91b / B91c / B91d rows unchanged
const HV_BRUSH_H := 0.045                         # m: (r5 approach, critique r4 R4) a hand that has been on the sand: its drawn wrist at most this far over it while she hovers (the hand-back after a brush rises at most 60 mm, J57)
const HV_BRUSH_R := 0.050                         # m: ... and its wrist's clearance from the surfaces (the drawn arm's hmin is 0.065; at 0.03 the hand went into the sand, J6 B44/B91b 60-120 Hz)
const HV_BRUSH_T := Vector2(0.25, 0.4)             # s: that hold comes in (from the contact: the reflex holds the hand there meanwhile) and lets go once the reflex has handed the hand back (weight under 0.02), her trim left or her swim-off begun
const HV_SWING_POLE := Vector2(0.30, 0.20)   # m from the shoulder: the swing's elbow pole, out and toward her back
const HV_SWING_ELBOW := 1.20                       # rad: (69 deg) the elbow at the middle of that swing, out by her side (critique r4: at most 90)
var _cl_sw := {-1.0: -1.0, 1.0: -1.0}              # side -> s into that arm's swing forward (-1: not begun)
var _cl_vlim := {-1.0: HV_VMAX, 1.0: HV_VMAX}      # side -> m/s: the carried aim's speed about the shoulder at most (HV_VMAX; slower through its swing, HV_RX_V)
var _cl_bk0 := {-1.0: 0.0, 1.0: 0.0}               # side -> its trailing share as the swing began
var _cl_noticed := {-1.0: false, 1.0: false}       # side -> that hand's reflex is engaged with the sand this step (left idle)
var _tch := 0.0                                     # (r5 approach) 0..1: a hand is busy with the sand (eased, HV_TCH_T): her arms stay long
var _br_on := {-1.0: false, 1.0: false}           # side -> (r5 approach) its hand has been on the sand in this trim
var _br_low := {-1.0: 0.0, 1.0: 0.0}               # ... and its drawn wrist's hold low over it (eased, HV_BRUSH_T)
var _cl_unfelt := {-1.0: 1.0, 1.0: 1.0}            # side -> its carriage over the unfelt sand (eased out over HV_FELT_T once its swing is done)
## (r3 flow) once a step, before the arms: the swim-off from a seabed hover (_fl) and the felt sand (_sand_felt)
func _fl_step(dt: float, s) -> void:
	if thalassa_exact:
		_fl = {}; return
	var rw := {-1.0: 0.0, 1.0: 0.0}
	var noticed := false
	if _reflex_on():
		for sd in [-1.0, 1.0]:
			var ro: Dictionary = reflex_out.get("L" if sd < 0.0 else "R", {})
			rw[sd] = clampf(float(ro.get("w", 0.0)), 0.0, 1.0)
			if str(ro.get("phase", "idle")) != "idle": noticed = true
	if people_swim and along.felt_sand: noticed = true      # (29 Dec 2026: the hand that trails over it feels it as well as one that is laid down)
	# (T5) the sand is felt once a hand notices it in her trim, and forgotten as she leaves the trim
	if _ft_arm < 0.02: _sand_felt = false
	elif noticed: _sand_felt = true
	_sand_unfelt += ((0.0 if _sand_felt else 1.0) - _sand_unfelt) * (1.0 - exp(-dt / HV_FELT_T))
	# (r5 approach) each hand's own notice; a trailing arm's carriage lets go once its own swing forward is done, an arm
	# carried forward (taken up in front) as soon as either hand has felt the sand (r3 flow's)
	for sd in [-1.0, 1.0]:
		# (not latched: a hand's probe that sees the sand for one 120 Hz tick and lets it go again, B91c's right hand at
		# 9.91 s, started its whole swing 3.5 s early at 120 Hz only, LESSONS r4 rate. The swing runs while its hand's
		# reflex is engaged, and once past its middle to its end, so a one-tick notice moves it by that tick alone)
		_cl_noticed[sd] = _ft_arm >= 0.02 and _reflex_on() and str((reflex_out.get("L" if sd < 0.0 else "R", {}) as Dictionary).get("phase", "idle")) != "idle"
		if _ft_arm < 0.02: _cl_sw[sd] = -1.0
		var felt: bool = _sand_felt if float(_cl_bk0[sd]) < 1e-3 and float(_cl_sw[sd]) < 0.0 and float(_cl_bk[sd]) < 1e-3 else float(_cl_sw[sd]) >= HV_SWING_T
		_cl_unfelt[sd] = float(_cl_unfelt[sd]) + ((0.0 if felt else 1.0) - float(_cl_unfelt[sd])) * (1.0 - exp(-dt / (HV_SWUNG_T if float(_cl_sw[sd]) >= HV_SWING_T else HV_FELT_T)))
	# (r5 approach, critique r4 R4) a hand that has been on the sand stays low over it as the reflex hands it back: from
	# its contact until the reflex lets it go, its drawn wrist is held within HV_BRUSH_H of the sand
	# (the drawn arm was the hover's float, 0.16 m over it, or the carriage's 0.21 m, and the reflex's hand-back after the
	# brush took the wrist 170-190 mm up)
	for sd in [-1.0, 1.0]:
		var ro2: Dictionary = reflex_out.get("L" if sd < 0.0 else "R", {}) if _reflex_on() else {}
		if not _fl.is_empty(): _br_on[sd] = false
		elif str(ro2.get("phase", "idle")) == "contact" and str(ro2.get("kind", "")) == "swim_touch" and (ro2.get("normal", Vector3.ZERO) as Vector3).y > 0.7 and not bool(ro2.get("tact", false)): _br_on[sd] = true     # (a brush on the seabed: on a wall the floor under the hand is not what it touched, B90; a resting palm is handed back by the swim-off's stroke)
		elif float(ro2.get("w", 0.0)) < 0.02: _br_on[sd] = false     # handed back: the arm floats up to its own place again (HV_BRUSH_T.y), the next reach starting from there as before
		var br_to := 1.0 if _br_on[sd] else 0.0
		_br_low[sd] = float(_br_low[sd]) + (br_to - float(_br_low[sd])) * (1.0 - exp(-dt / (HV_BRUSH_T.x if br_to > float(_br_low[sd]) else HV_BRUSH_T.y)))
	# (r5 approach, critique r4 R5) while either hand is busy with the sand she keeps her long arms: slowing into the touch
	# (HV_GLIDE_V) the other arm folded to the float's bent scull, elbow 52 -> 89 deg, its wrist up 46-49 mm in the half
	# second before its own reach (a wind-up)
	var busy := false
	if _reflex_on() and _ft_arm >= 0.02:
		for k2 in ["L", "R"]:
			var ro3: Dictionary = reflex_out.get(k2, {})
			if str(ro3.get("phase", "idle")) in ["noticing", "reaching", "contact", "withdrawing"]: busy = true
	_tch += ((1.0 if busy else 0.0) - _tch) * (1.0 - exp(-dt / (HV_TCH_T.x if busy else HV_TCH_T.y)))
	# (T3) the swim-off: the motor's fingertip push or her tip, leaving her trim near the sand
	var push: float = float(s.push_t) if "push_t" in s else 0.0
	var going: bool = push > 0.0 or s.tip_time() >= 0.0
	if _fl.is_empty():
		if going and _ft_arm > 0.5:
			_fl = {"t": 0.0, "on": {-1.0: -1.0, 1.0: -1.0}, "from": {}, "u": {-1.0: 0.0, 1.0: 0.0}, "hist": []}
		return
	_fl.t = float(_fl.t) + dt
	var on: Dictionary = _fl.on
	if scull.on: _fl["quick"] = FL_QUICK     # (27 Dec) the scull that turned her swept her arms back already: only the last of the way is left
	var free := {}
	# (push lift) and her other palm off the sand too, or she under way: a hand peeled first waits by the sand while the
	# other still holds her (swept up and back at once, it stood 0.2 m over the sand before she had moved, J78 80 mm)
	var held: bool = bool(s.sup_on) if "sup_on" in s else false
	var gone: bool = not held or s.vel.length() >= FL_GO_V
	for sd in [-1.0, 1.0]: free[sd] = not scull.holds(sd) and float(on[sd]) < 0.0 and rw[sd] < FL_FREE_W and push <= 0.0 and gone and _fl_drawn.has(sd)
	if free[-1.0] and free[1.0] and float(on[-1.0]) < 0.0 and float(on[1.0]) < 0.0:
		# both let go on one step: the freer hand leads; ties: the hand already further round toward its sweep (out and
		# back from her line), then the arm opposite the leg that folded first (_sc_hold_lead)
		var az := {}
		for sd in [-1.0, 1.0]:
			var dd: Vector3 = (_fl_drawn[sd] as Dictionary).d
			az[sd] = atan2(dd.x, dd.y)
		var lead: float = -1.0 if rw[-1.0] < rw[1.0] - 1e-3 else (1.0 if rw[1.0] < rw[-1.0] - 1e-3 else \
			(-1.0 if float(az[-1.0]) > float(az[1.0]) + 0.05 else (1.0 if float(az[1.0]) > float(az[-1.0]) + 0.05 else _sc_hold_lead)))
		free[-lead] = false
	for sd in [-1.0, 1.0]:
		if not free[sd]: continue
		var other := float(on[-sd])
		if other >= 0.0 and float(_fl.t) < other + FL_LAG * float(_fl.get("quick", 1.0)): continue     # the second hand: FL_LAG after the first at least
		on[sd] = float(_fl.t)
		_fl.from[sd] = _fl_drawn[sd]
		_fl.u[sd] = 0.0
	# each started hand's sweep: FL_PULL_T long, its hand no faster against the shoulder than FL_VMAX while she is still
	# slow (the first stroke from rest is unhurried: her hands set and sweep as she gathers way)
	# the two hands keep one tempo, the second hand on the first's FL_LAG or more behind (its own start's offset)
	var spd: float = s.vel.length()
	var u_was := {-1.0: float(_fl.u[-1.0]), 1.0: float(_fl.u[1.0])}     # (r5 approach) for the pulls' push (_fl_swept)
	var vcap := lerpf(FL_VMAX.x, FL_VMAX.y, smoothstep(FL_VMAX.z, FL_VMAX.w, spd))
	var lead := -1.0 if float(on[-1.0]) >= 0.0 and (float(on[1.0]) < 0.0 or float(on[-1.0]) <= float(on[1.0])) else 1.0
	if float(on[lead]) >= 0.0:
		var u: float = _fl.u[lead]
		var d0: Vector3 = (_fl.from[lead] as Dictionary).d
		var arc := absf(PI - SF_ARM.x - maxf(atan2(d0.x, d0.y), -0.5)) * clampf(d0.length(), 0.2, upper_arm_len + forearm_len)
		var du := dt / (FL_PULL_T * float(_fl.get("quick", 1.0)))
		var vu := arc * 6.0 * u * (1.0 - u)     # m per unit of u (the sweep eased: smoothstep)
		if vu * du > vcap * dt: du = vcap * dt / vu
		_fl.u[lead] = minf(1.0, u + du)
		var hist: Array = _fl.hist
		hist.append(Vector2(float(_fl.t), float(_fl.u[lead])))
		if float(on[-lead]) >= 0.0:
			# (r4 launch, R1) a second hand handed back late (the reflex's carry, TOUCH_CARRY_T) closes up on the first's
			# tempo: its lag eases from its own start's offset to FL_CATCH.x over FL_CATCH.y s (smooth: its sweep starts at
			# 0 and runs a little quicker than the first's while it closes up)
			var lag0: float = float(on[-lead]) - float(on[lead])
			var lag_t: float = minf(lag0, FL_CATCH.x)
			var lag: float = lag_t + (lag0 - lag_t) * exp(-maxf(0.0, float(_fl.t) - float(on[-lead])) / FL_CATCH.y)
			var tb: float = float(_fl.t) - lag
			var ub := 0.0
			for i in range(hist.size() - 1, -1, -1):
				if (hist[i] as Vector2).x <= tb:
					var h0: Vector2 = hist[i]
					var h1: Vector2 = hist[mini(i + 1, hist.size() - 1)]
					ub = lerpf(h0.y, h1.y, clampf((tb - h0.x) / maxf(1e-6, h1.x - h0.x), 0.0, 1.0))
					break
			# (r5 approach) and its hand no faster against the shoulder than the first's cap (FL_VMAX): closing up on a first
			# pull already through, it raced its sweep at 2.4-2.6 m/s, its elbow folded to 86 deg under the stream, the forearm
			# 37 deg off plumb at 1.1 m/s (J78 swim-off), and its push (m02 ARM_PULL_K) came as one 2.5 m/s2 surge
			var ub0: float = u_was[-lead]
			var d0b: Vector3 = (_fl.from[-lead] as Dictionary).d
			var arc_b := absf(PI - SF_ARM.x - maxf(atan2(d0b.x, d0b.y), -0.5)) * clampf(d0b.length(), 0.2, upper_arm_len + forearm_len)
			var vub := arc_b * 6.0 * maxf(ub0, 0.02) * (1.0 - minf(ub0, 0.98))
			_fl.u[-lead] = minf(ub, ub0 + vcap * dt / maxf(1e-4, vub))
	# (r5 approach; natural_critique_r4 R3) what each started hand swept along its arc this step (_fl_path's progress is
	# smoothstep(u) along that arc): the motor's push from her pull (m02 ARM_PULL_K, felt in _feel_motor)
	for sd in [-1.0, 1.0]:
		if float(on[sd]) < 0.0 or not (_fl.from as Dictionary).has(sd): continue
		var d0s: Vector3 = (_fl.from[sd] as Dictionary).d
		var arc_s := absf(PI - SF_ARM.x - maxf(atan2(d0s.x, d0s.y), -0.5)) * clampf(d0s.length(), 0.2, upper_arm_len + forearm_len)
		_fl_swept += arc_s * maxf(0.0, smoothstep(0.0, 1.0, float(_fl.u[sd])) - smoothstep(0.0, 1.0, float(u_was[sd])))
	if float(_fl.t) > FL_MAX or (float(_fl.t) > 0.3 and float(s.input_mag) < 0.05 and not going): _fl = {}

## (r3 flow) the drawn wrist this frame (after the reflex), in her chest's frame, for the swim-off's start
func _fl_note(pose: Dictionary, get_floor) -> void:
	if thalassa_exact or not pose.has("chestPos") or not pose.has("bodyRight"): return
	var br: Vector3 = pose.bodyRight; var ba: Vector3 = pose.bodyAxisY; var bb: Vector3 = -(pose.bodyBack as Vector3)
	for sd in [-1.0, 1.0]:
		var k := "L" if sd < 0.0 else "R"
		if not pose.has("arm" + k) or not pose.has("shoulder" + k): continue
		var w: Vector3 = pose["arm" + k].eff
		var sh: Vector3 = pose["shoulder" + k]
		var d := w - sh
		var fy: float = get_floor.call(w.x, w.z) if get_floor != null else -INF
		_fl_drawn[sd] = {"d": Vector3(d.dot(br) * sd, d.dot(ba), d.dot(bb)), "h": w.y - fy if is_finite(fy) else INF}

## (r3 flow) 0..1: the swim-off stroke's hold on this arm (0 before it starts and once the stream's hold has it)
func _fl_w(side: float, hw: float, sf_passive: float) -> float:
	if _fl.is_empty(): return 0.0
	return smoothstep(0.0, FL_HOLD_IN, float(_fl.t)) * (1.0 - smoothstep(0.85, 1.0, hw)) * (1.0 - smoothstep(0.5, 0.95, sf_passive))

## (r3 flow) the arm's place in the swim-off stroke: {"w": wrist target, "p": elbow pole} (world). d1: the held trail's
## direction from the shoulder (SF_ARM), in her chest's frame with x out
func _fl_path(side: float, sh: Vector3, br: Vector3, ba: Vector3, bb: Vector3, d1: Vector3, el_end: float, get_floor) -> Dictionary:
	var to_w := func(l: Vector3) -> Vector3: return br * (l.x * side) + ba * l.y + bb * l.z
	var on: float = _fl.on[side]
	var pole: Vector3 = sh + to_w.call(FL_POLE)
	if on < 0.0:
		# not yet: the arm stays where it is drawn (the reflex's hand as it lets go)
		var dr: Dictionary = _fl_drawn.get(side, {})
		if dr.is_empty(): return {}
		return {"w": sh + to_w.call(dr.d), "p": pole}
	var fr: Dictionary = _fl.from[side]
	var u: float = _fl.u[side]
	var e := smoothstep(0.0, 1.0, u)
	var k_in := smoothstep(0.0, 0.3, u)
	var d0: Vector3 = fr.d
	var r0 := clampf(d0.length(), 0.05, upper_arm_len + forearm_len)
	var u0 := d0 / maxf(1e-4, d0.length())
	var phi0 := maxf(atan2(u0.x, u0.y), -0.5)
	var beta0 := asin(clampf(u0.z, -1.0, 1.0))
	var phi1 := atan2(d1.x, d1.y)
	var beta1 := asin(clampf(d1.z, -1.0, 1.0))
	var phi := lerpf(phi0, phi1, e)
	var beta_l := lerpf(beta0, beta1, e)
	var beta := lerpf(beta_l, minf(beta_l, FL_BELLY), k_in)
	var a := upper_arm_len; var b := forearm_len
	var el0 := acos(clampf((r0 * r0 - a * a - b * b) / (2.0 * a * b), -1.0, 1.0))
	var el := lerpf(el0, lerpf(FL_ELBOW.x, el_end, e) + FL_ELBOW.y * sin(PI * e), k_in)
	var r := sqrt(a * a + b * b + 2.0 * a * b * cos(el))
	var dl := Vector3(sin(phi) * cos(beta), cos(phi) * cos(beta), sin(beta))
	var t: Vector3 = sh + to_w.call(dl) * r
	var h0: float = minf(float(fr.h), FL_CLEAR) if is_finite(float(fr.h)) else FL_CLEAR
	t = _hand_clear(sh, t, lerpf(h0, FL_CLEAR, smoothstep(0.0, 0.2, u)), HV_CLEAR_UP, get_floor, ba)
	return {"w": t, "p": pole}

## (r3 flow) the hand kept 'clear' over the sand under it (never above the shoulder's level and 'up_cap'): the arm turned
## up about the shoulder at its length, at most 'max_len' (a soft elbow: a straight arm has no side for its elbow), or
## ('lift') the hand lifted straight up
func _hand_clear(sh: Vector3, t: Vector3, clear: float, up_cap: float, get_floor, fwd: Vector3, max_len := INF, lift := false) -> Vector3:
	if get_floor == null: return t
	var fy: float = get_floor.call(t.x, t.z)
	if not is_finite(fy): return t
	var yc := minf(fy + clear, sh.y + up_cap)
	if t.y >= yc: return t
	if lift: return Vector3(t.x, yc, t.z)     # straight up: the elbow bends to carry it (its side kept)
	var d := t - sh
	var l := minf(d.length(), max_len)
	if l < 1e-4: return t
	var ny := clampf(yc - sh.y, -l, l)
	var hz := Vector2(d.x, d.z)
	var hd := hz.normalized() if hz.length() > 1e-5 else Vector2(fwd.x, fwd.z).normalized()
	var nh := sqrt(maxf(0.0, l * l - ny * ny))
	return sh + Vector3(hd.x * nh, ny, hd.y * nh)

## (r4 launch, R4) a hand carried over sand she has not felt, 'e' 0..1 of the way from its free aim 'free' to the
## carriage along her flank (HV_CARRY). Between the two it goes the way a diver brings a hand forward from her side close
## to the bottom: along her body, under her chest (a breaststroke's recovery, the elbow bending as it passes under the
## shoulder), never out wide: in the plane of her body's line the hand's angle and reach go from the one to the other,
## its reach shortened where the sand is near (HV_CLEAR under it), its place across her body at most HV_OUT out
## from the shoulder. br, ax, bl: her right, her axis, toward her belly
func _hand_line_clear(side: float, sh: Vector3, free: Vector3, e: float, br: Vector3, ax: Vector3, bl: Vector3, get_floor) -> Vector3:
	var a := upper_arm_len; var b := forearm_len
	var rc := sqrt(maxf(0.0, a * a + b * b + 2.0 * a * b * cos(HV_CARRY.z) - HV_CARRY.x * HV_CARRY.x))
	var c := Vector3(HV_CARRY.x, rc * cos(HV_CARRY.y), rc * sin(HV_CARRY.y))
	var d := free - sh
	var f := Vector3(d.dot(br) * side, d.dot(ax), d.dot(bl))
	# (r5 approach) the carriage's place: forward along her line (bk 0), along her body behind (bk 1: she glides in with
	# her arms trailing), and between the two round by her side, the arm's own swing forward as its hand notices the sand
	# (HV_SWING_*): the azimuth from her axis toward her side goes from behind to in front through out to the side, the
	# reach drawn in to HV_SWING_ELBOW's at the middle. Never under the shoulder: with her shoulders 0.25-0.40 m over the
	# sand there is no room there, and r4's recovery under it hung the forearms 15-20 deg off plumb (natural_critique_r4 R1)
	var bk: float = float(_cl_bk.get(side, 0.0))
	var cp := c
	if bk >= 1.0 - 1e-4: cp = Vector3(c.x, -c.y, c.z)
	elif bk > 1e-4:
		var th_f := atan2(c.x, c.y)
		var th := lerpf(PI - th_f, th_f, 1.0 - bk)
		var be := asin(clampf(c.z / maxf(1e-4, c.length()), -1.0, 1.0))
		var rm := sqrt(a * a + b * b + 2.0 * a * b * cos(HV_SWING_ELBOW))
		var rr := lerpf(c.length(), rm, sin(PI * bk))
		cp = Vector3(rr * cos(be) * sin(th), rr * cos(be) * cos(th), rr * sin(be))
	var pf := atan2(f.z, f.y); var pc := atan2(cp.z, cp.y)
	if pf < -0.5 * PI: pf += TAU     # (from the carriage, behind and a little to her belly, round under her to the free hand)
	var phi := lerpf(pf, pc, e)
	var rho := lerpf(Vector2(f.y, f.z).length(), Vector2(cp.y, cp.z).length(), e)
	var x := minf(lerpf(f.x, cp.x, e), maxf(HV_OUT, cp.x))
	# held out along her line, forward or back, the arm lies long and soft (HV_TRIM_ELBOW's reach), as the glide-in's
	var rs := sqrt(maxf(0.0, a * a + b * b + 2.0 * a * b * cos(HV_TRIM_ELBOW) - x * x))
	rho = lerpf(rho, maxf(rho, rs), smoothstep(0.3, 0.8, absf(cos(phi))))
	if get_floor != null:
		var fy: float = get_floor.call(sh.x, sh.z)
		if is_finite(fy):
			# the hand's depth under the shoulder toward her belly at most what leaves HV_CLEAR over the sand
			var dn := maxf(0.2, -bl.y)
			var zmax := maxf(0.02, (sh.y - fy - HV_CLEAR) / dn)
			if rho * sin(phi) > zmax:
				# a hand out in front or behind is raised toward her line at its reach (a long soft arm, forward or back);
				# passing under the shoulder it is drawn in (the elbow bends), the two met smoothly
				var pfw := asin(clampf(zmax / maxf(rho, 1e-4), 0.0, 1.0))
				var pa := pfw if phi < 0.5 * PI else PI - pfw
				var m := clampf(absf(phi - 0.5 * PI) / maxf(1e-3, 0.5 * PI - pfw), 0.0, 1.0)
				var ya := rho * cos(pa); var za := rho * sin(pa)
				var rb := zmax / maxf(1e-3, sin(phi))
				var yb := rb * cos(phi); var zb := rb * sin(phi)
				var ym := lerpf(yb, ya, m); var zm := lerpf(zb, za, m)
				rho = sqrt(ym * ym + zm * zm); phi = atan2(zm, ym)
	# (passing under her shoulder, drawn in, it comes in close to her side too: the other arm is already out in front)
	x = minf(x, maxf(HV_OUT - (HV_OUT - 0.12) * pow(maxf(0.0, sin(phi)), 2.0), cp.x * e))     # (r5 approach: not round her side)
	var l := Vector3(x, rho * cos(phi), rho * sin(phi))
	var t := sh + br * (l.x * side) + ax * l.y + bl * l.z
	return _hand_clear(sh, t, HV_CLEAR, HV_CLEAR_UP, get_floor, ax, INF, true)

# ---- (r3 flow, END)
var sc_gain := 1.0               # tests: 0 switches the arm hold and the hands' ride on the hips off (stress --fault swimcalib; the recoil and the trunk's tip it also switched are gone, swim flow)
var swim_axis0 := Vector3.ZERO   # the body's axis and back before the recoil's tip (ZERO until the wave runs)
var swim_back0 := Vector3.ZERO
var _sc_leg_tgt := {}            # per side: last step's ankle target (the spring's feed-forward)

# ============================================================== swim calib (END)

# ============================================================== swim abzu (motion hybrid lever 4b, BEGIN)
## Art direction over realism (Abzu's diver; critique of the lever 4 film, plans/girl_body/motion_hybrid/lever4b/
## swim_abzu.md). Lever 4 calibrated the kick to national sprinters; a diver is not one. Off when thalassa_exact.
## Every line of it elsewhere in this file is marked "(swim abzu)". What it changes on the swim wave / mix / calib:
##  - (replaced by swim wave4, below: the kick was the motor's PACKET of waves followed by a hold, each part of the
##    body drawn a set lag behind the chest on it, a flutter the same packet opposite. The kick is the motor's
##    continuous oscillator now and the body one travelling wave on it.)
##  - the knee is a one-way hinge: never past straight. The down-kick bends it (peak ~25 deg), the up-kick is a
##    straight leg. (Lever 4: a 60 deg pulse.)
##  - hover: she hangs at SA_HOVER_PITCH, swaying with the water (SA_TIDE: slow sway of the trunk, the limbs
##    trailing it). (swim wave4: a relaxed tread on top of the sway; levers 4b / 4c hung her still.)
##  - leaving the hover she levels over ~1.3 s and the arms sweep back slowly; held back, the hands ride the hips'
##    swing a little behind (SW_HAND_LAG); in a turn the head leads (SA_HEAD_LEAD) and looks a little down the line of travel.
const SA_KNEE_GAIN := 0.57                         # the wave's bend at the knee that the knee takes (toward her back only: a one-way hinge)
const SA_KNEE_EPS := 0.16                          # rad: how softly the knee meets straight
const SA_HOVER_PITCH := PI * 0.5 - 0.105          # rad: the hover's lean (swim r7; critique r6 fault 2: the float leans forward, microgravity's neutral body posture: the motor's att_float_pitch(1), m02 ATT_FLOAT_LEAN; round 6 1.775, reclined 12 deg, read as standing; lever 4c 1.25, lever 4b 1.13, a ski-jumper)
const SA_TIDE := Vector3(0.018, 0.016, 0.016)      # the hover's sway: trunk pitch (rad), hands (m), feet (m) (swim flow: drifts of a few cm)
const SA_HEAD_LEAD := 0.80                         # s: the head looks where the heading will be this far on (a turn's lead)
const SA_HEAD_DOWN := 0.16                         # rad: travelling, the eyes rest a little under the line of travel (no locked neck)
const SA_NBP_HEAD := 0.34                          # rad: (swim r9; critique r8 fault 2: "head 10-20 deg forward of the trunk line") hanging in the water the relaxed head tips forward, the neutral body posture's: her look rests this far under the level (round 8 held it level, the head 5-6 deg back off the leaning trunk)
var _sa_back := 0.0              # s: this rig sub-step ends this long before the motor's now
var swim_wave_phi := NAN         # rad: the kick oscillator's phase at her head (TAU a cycle; tests fit against it)
var swim_tide := 0.0             # the hover's sway signal, -1..1 (tests)

# ---- (girl strokes; Gary 25 Dec: "Both: strokes slow, glide fast") arm strokes at an easy pace ----
## A body with arm_stroke > 0 (body_lengths.gd: the girl's) pulls with her arms while she swims gently, and lays them back
## in the held trail (hw) when she boosts, lets go of the stick or her hands are busy. The path is a real swimmer's
## breaststroke (Quaternius Universal Animation Library, Swim_Fwd_Loop, CC0), both arms' mean, read from the shoulder in the
## chest's frame (out to the side, toward the head, toward the belly) in arm lengths, in her own timing: from the pull's end
## at her hips the hands come in under her chest and reach forward (0 .. 0.42), she rides it (.. 0.60), and pulls (.. 1).
## It begins and ends where the held trail is, at the pull's end: a stroke once begun is finished before the trail takes over.
const AS_ELBOW := [Vector3(0.225, -0.443, 0.076), Vector3(0.210, -0.450, 0.073), Vector3(0.194, -0.457, 0.075), Vector3(0.178, -0.458, 0.100), Vector3(0.160, -0.453, 0.143), Vector3(0.156, -0.418, 0.227), Vector3(0.189, -0.318, 0.339), Vector3(0.133, -0.025, 0.482), Vector3(0.119, 0.357, 0.326), Vector3(0.064, 0.469, 0.160), Vector3(0.043, 0.494, 0.075), Vector3(0.032, 0.499, 0.037), Vector3(0.027, 0.500, 0.024), Vector3(0.031, 0.500, 0.027), Vector3(0.052, 0.497, 0.044), Vector3(0.105, 0.483, 0.083), Vector3(0.207, 0.436, 0.136), Vector3(0.344, 0.330, 0.154), Vector3(0.462, 0.166, 0.103), Vector3(0.496, -0.053, 0.054), Vector3(0.417, -0.266, 0.075), Vector3(0.314, -0.382, 0.086), Vector3(0.255, -0.425, 0.082), Vector3(0.234, -0.438, 0.078)]
const AS_WRIST := [Vector3(0.504, -0.822, 0.242), Vector3(0.480, -0.827, 0.256), Vector3(0.452, -0.812, 0.307), Vector3(0.407, -0.719, 0.458), Vector3(0.302, -0.521, 0.615), Vector3(0.191, -0.236, 0.688), Vector3(0.087, 0.031, 0.679), Vector3(-0.110, 0.404, 0.559), Vector3(-0.135, 0.777, 0.398), Vector3(-0.120, 0.915, 0.285), Vector3(-0.087, 0.966, 0.167), Vector3(-0.081, 0.981, 0.102), Vector3(-0.077, 0.985, 0.078), Vector3(-0.061, 0.986, 0.082), Vector3(-0.014, 0.986, 0.116), Vector3(0.100, 0.970, 0.193), Vector3(0.313, 0.894, 0.302), Vector3(0.608, 0.705, 0.349), Vector3(0.876, 0.398, 0.257), Vector3(0.984, -0.026, 0.154), Vector3(0.861, -0.456, 0.196), Vector3(0.670, -0.701, 0.226), Vector3(0.559, -0.790, 0.232), Vector3(0.520, -0.814, 0.238)]
const AS_PERIOD := Vector2(2.35, 1.75)             # s: a stroke at 1 m/s .. at her cruise (3.4 m/s)
var gentle_strokes := OS.get_environment("AO_GIRL_GENTLE") != "0"      # (0: before)
const AS_ASKS := 0.12                               # of the stick: she wants to swim, however gently (29 Dec 2026: her arms waited for a stick of 0.35 and more: under it she went on at 1.2 m/s with only her feet moving, as if carried)
const AS_SOFT_CLEAR := Vector2(1.15, 1.35)       # m: ... so gently only this far over the sand: lower her hands feel for it
const AS_SLOW := Vector3(0.10, 0.9, 2.0)          # asked so gently (of the stick; from 0.30 on no longer) a stroke takes so many seconds longer; she strokes from 0.6 m/s on, at a light stick from this times the stick
const AS_FAST := Vector2(3.9, 4.5)                 # m/s: over this she glides on her pack
const AS_IN := 0.45                                # s: the trail hands the arms to the stroke
const AS_OUT := 0.40                               # s: and takes them back, once the pull is done
const AS_FINISH := 1.7                             # how much quicker she finishes a stroke she is leaving
const AS_JET := Vector4(1.30, 1.2, 0.20, 0.90)           # her jets take over: how much quicker she finishes, quicker still over the ride, short of this part of the stroke her hands turn back, and from this one on the trail has them, still moving
const JET_BREATH := 0.55                    # holding on behind the jets she breathes deeper than cruising, less than after a sprint kick (27 Dec 2026)
const JET_RUDDER := Vector3(0.05, 0.11, 1.0)       # rad: her hands out as she is carried, the inner one further and the outer one back in a turn; rad/s of a full turn's worth
var _jet_rud := {-1.0: 0.0, 1.0: 0.0}
var _jet_work := 0.0
const JET_PANT := 0.23                       # Hz: her resting breath
const AS_EASE := 10.0                              # 1/s: how fast the stroke's pace changes
const AS_CLEAR := Vector2(0.62, 0.80)            # m: her eye nearer the sand than this she glides on her trail (skimming, her hands feel for it), and further than this she pulls
const AS_HAND := 0.21                              # m: a pulling wrist stays this far over the sand (the hand hangs below it)
const AS_REACH := 0.965                            # of the arm's length: the reach forward keeps a soft elbow
const AS_SWAY := Vector2(4.5, 4.0)                 # deg: her chest up and down through a stroke; her roll from one stroke to the next
const AS_HURRY := Vector2(2.2, 0.30)               # slower than she wants to be, she cuts the ride short by this and strokes quicker by this
const AS_RIDE := Vector2(0.28, 0.70)               # where the ride is
## a limit she gives into, not a wall: as it is up to six tenths of m, then ever less, never past m. At a hard limit her waist stopped bending (and later began again) within one tick, in the middle of a turn
static func _give(x: float, m: float) -> float:
	var a := absf(x) / m; return x if a < 0.6 else signf(x) * m * (0.6 + 0.4 * tanh((a - 0.6) / 0.4))
var turn_heft := OS.get_environment("AO_GIRL_HEFT") != "0"           # from rest she turns about her middle and has to be set turning (m02 heft; 0: before)
var stroke_drives := OS.get_environment("AO_GIRL_WEIGHT") != "0"     # her drawn stroke is what pushes her (m02 feel_stroke; 0: main of 26 Dec)
var jets_push := OS.get_environment("AO_GIRL_JETS") != "0"           # the jets on her backpack push her (m02 jets; 0: main of 26 Dec, a bigger kick)
var _as_rate := 0.0                                # 1/s: the stroke's clock, now
var turn_look := 0.0                               # (girl turns) share of what a bank takes from the look into a turn that the neck gives back (the body's own, body_lengths.gd)
var arm_stroke := 0.0                              # 0 none .. 1 (the body's own, body_lengths.gd)
var _as_w := 0.0                                   # 0..1: the strokes' share of the arms
var _as_u := 0.0                                   # 0..1: where in the stroke
var _as_n := 0                                     # strokes since she began (their small differences)
const PeopleSwim := preload("res://core/m04_body/people_swim.gd")
const TurnScull := preload("res://core/m04_body/turn_scull.gd")
var scull = TurnScull.new()                        # her hands bring her round from rest (AO_GIRL_SCULL=0: without)
var scull_on := OS.get_environment("AO_GIRL_SCULL") != "0"
const HandWater := preload("res://core/m04_body/hand_water.gd")
var hand_water = HandWater.new()                    # her wrists and fingers at work as she sculls and holds herself in place (AO_GIRL_HANDS_WORK=0: without)
const FeelAlong := preload("res://core/m04_body/feel_along.gd")
var along = FeelAlong.new()                         # a hand that trails along what she swims past (AO_GIRL_TOUCH=0: without)
var touch_on := OS.get_environment("AO_GIRL_TOUCH") != "0" and OS.get_environment("AO_GIRL_HANDS_WORK") != "0"
const WaterWays := preload("res://core/m04_body/water_ways.gd")
var ways = WaterWays.new()                          # her arms' strokes back and sideways (AO_GIRL_WAYS=0: without)
var ways_on := OS.get_environment("AO_GIRL_WAYS") != "0"
var _hw_chest := Basis()                            # her chest last tick, and how fast it turns in its own frame
var _hw_turn := Vector3.ZERO
var hands_work := OS.get_environment("AO_GIRL_HANDS_WORK") != "0"
const FootWater := preload("res://core/m04_body/foot_water.gd")
var foot_water = FootWater.new()                    # (28 Dec) ... and her feet: small fast kicks where her hands come back, a scull of their own as she hangs still (AO_GIRL_FEET_WORK=0: without)
const HipLead := preload("res://core/m04_body/hip_lead.gd")
var hip_lead = HipLead.new()                        # (28 Dec) ... her hips go with her legs, her shoulders with her arms, and answer each other (AO_GIRL_HIPS=0: without)
var hips_work := OS.get_environment("AO_GIRL_HIPS") != "0"
var rest_sinks := OS.get_environment("AO_GIRL_SINKS") != "0"      # (28 Dec) at rest she slowly sinks and her small kicks bring her up again (m02 feel_rest); 0: without
var feet_work := OS.get_environment("AO_GIRL_FEET_WORK") != "0"
const SmallMoments := preload("res://core/m04_body/small_moments.gd")
var moments = SmallMoments.new()                    # (28 Dec, "Add life to her") at rest she looks at her hand, swings a leg, looks for the light, over her shoulder, stretches, sighs (AO_GIRL_MOMENTS=0: without)
## before her brain is asked: is she at rest, and is there a small moment now? what it looks at goes to the brain
func _moment(s, ctx: Dictionary, right: Vector3, ahead: Vector3, dt: float) -> void:
	var water: bool = ctx.mode == "swim"; var busy := 0.0
	if reflex != null and _reflex_on(): busy = maxf(float(reflex.hands.L.w), float(reflex.hands.R.w))
	var rest := 1.0 if float(ctx.speed) < 0.35 and absf(float(ctx.yawRate)) < 0.35 and float(s.input_mag) < 0.05 and busy < 0.05 else 0.0
	if water and not (foot_water.mix[3] > 0.6 or moments.kind != "" and foot_water.mix[3] > 0.2): rest = 0.0
	if water and along.on: rest = 0.0      # (a hand that lies on something is not called off it for another small thing)
	if not water and (bool(ctx.get("isAirborne", false)) or float(ctx.desSpeed) > 0.05 or float(ctx.get("crouchBlend", 0.0)) > 0.1 or float(ctx.get("jumpAnticip", 0.0)) > 0.02): rest = 0.0
	if ctx.get("objectiveFocus") != null or bool(ctx.get("inCriticalTransition", false)) or not CharacterBrain.BEATS or not people_swim: rest = 0.0
	moments.step(rest, water, brain.own_eyes(), water and is_finite(s.floor_seen) and s.pos.y - s.floor_seen < 1.15, bool(brain_out.get("inhaleStart", false)), dt); brain.own = {}
	if moments.sighs: brain.sigh()
	hip_lead.more_hips = moments.hips; hip_lead.more_chest = moments.chest; hip_lead.reaches = along.chest if water else Vector3.ZERO; foot_water.more = moments.legs
	if moments.look.is_empty():
		if water and not along.look.is_empty(): brain.own = {"w": along.look.w, "tilt": 0.0, "pos": along.look.pos, "dir": ahead}      # her eyes go to what her hand reaches for
		return
	var lk: Dictionary = moments.look; brain.own = {"w": lk.get("w", 0.0), "tilt": lk.get("tilt", 0.0), "pos": null, "dir": ahead}
	if lk.has("hand") and _moment_hand.has(lk.hand): brain.own.pos = _moment_hand[lk.hand]
	elif lk.has("yaw"): var y: float = lk.yaw; var p: float = lk.pitch; brain.own.dir = ((ahead * cos(y) + right * sin(y)) * cos(p) + Vector3.UP * sin(p)).normalized()
var _moment_hand := {}
const BreathBody := preload("res://core/m04_body/breath_body.gd")
var breath_body = BreathBody.new()                  # (28 Dec, "I am not seeing the torso/chest/belly/shoulder? Move with breath") her breath in her outline: hips, ribs, shoulders, elbows, head, one after another
const TIP_LETS := 0.15                              # s
var _tip_share := 1.0
const BREATH_IN := Vector4(1.0, 0.60, 0.45, 0.42)   # how much of it is seen: hanging still, stroking, on the ground, in a seat, a bunk or on a creature's back
const BREATH_HAND := Vector2(0.65, 0.10)            # how much of a hand stays on the water while her shoulders rise: hanging still, stroking
const BREATH_PALM := 0.85                           # so much less of it while a palm lies on something: her weight is on her arms
func _breath_shows(skel: Dictionary, pose: Dictionary, s, swims: float, gw: float, dt: float) -> void:
	if not _beats() or not brain_out.has("breathPhase"): return
	var still := clampf(float(foot_water.mix[3]) * float(foot_water.work), 0.0, 1.0) * swims; var land := smoothstep(0.3, 1.0, gw); var mode := String(pose.get("mode", "swim")); var on := lerpf(lerpf(BREATH_IN.y, BREATH_IN.x, still), BREATH_IN.z, land)
	if scull.on: on *= 1.0 - 0.6 * clampf(float(scull.w), 0.0, 1.0)      # (bringing herself round her hands need her shoulders)
	var other := mode.begins_with("rest_") or mode.begins_with("ride") or mode == "aboard"; var arms := {}; var most := 0.0
	if other: on = BREATH_IN.w
	for k: String in ["L", "R"]:
		var held: float = float(reflex.hands[k].w) if reflex != null and _reflex_on() else 0.0; most = maxf(most, held)
		arms[k] = [1.0 if other else maxf(smoothstep(0.0, 0.5, held), lerpf(BREATH_HAND.y, BREATH_HAND.x, still) * (1.0 - land)), other or held > 0.02, 0.0 if other else lerpf(0.3, 1.0, maxf(still, land)) * (1.0 - smoothstep(0.0, 0.5, held))]
	breath_body.step(skel, float(brain_out.breathPhase), clampf(1.0 + (float(brain_out.get("breathAmp", 1.0)) - 1.0) * 2.4, 0.6, 2.3), on * (1.0 - BREATH_PALM * smoothstep(0.0, 0.6, most)), arms, float(s.vel.y) * still, land, dt)
var _led := 0.0                                      # 0..1 how far the seen stroke leads the old arm clock
const HAND_SWEEP := 0.5                             # (Gary 28 Dec: "More movement first", later that day on her at rest: "need to scully less, a bit calmer": now only with AO_GIRL_CALM=0) in place her hands sweep so much wider than the mitts' float
var _hw_deep := 1.0
var _hw_seen := false
var calm_hands := OS.get_environment("AO_GIRL_CALM") != "0"      # (AO_GIRL_CALM=0: as busy as before, for the test)
# (29 Dec 2026, Gary: "the hands must not remain at the same level always. Alternating between the side and slightly in front of her, a proper scully") a person hanging upright holds herself with flat sweeps, as if to
# wipe a table with forearm and hand (sources: turn_scull_dec27/SOURCES.md): round the elbow, from beside her to a little in front of her and back, one hand out while the other is in. On the way out the hand presses low, on the
# way in it comes back higher, and it lies deepest in the middle of each sweep
const SCULL_SIDE := Vector3(0.43, -0.18, 0.12)         # m from her chest: out, along her, in front: the hand beside her
const SCULL_FRONT := Vector3(0.20, -0.06, 0.38)        # ... and slightly in front of her
const SCULL_HUB := Vector2(0.19, 0.03)              # m: out, in front: the elbow it goes round
const SCULL_LEVEL := Vector2(0.085, 0.050)                   # m: how much lower on the way out than on the way in (to and fro of the middle); how much deeper amid a sweep
const SCULL_PER := 1.0                                      # sweeps out and in to a breath
const SCULL_ELBOW := Vector3(0.14, 0.24, -0.10)           # from her shoulder: the side her elbow hangs to: out, down, in front. (The float's, PD_REST_POLE, lies where the hand now sweeps through: its elbow swung round and the palm turned up)
const SCULL_HZ := Vector2(0.16, 0.60)               # a second, no slower, no faster
## where the hand is on that way: th 0..TAU, a quarter = out beside her
static func scull_at(th: float) -> Vector3:
	var k := 0.5 + 0.5 * sin(th); var a := Vector2(SCULL_FRONT.x, SCULL_FRONT.z) - SCULL_HUB; var b := Vector2(SCULL_SIDE.x, SCULL_SIDE.z) - SCULL_HUB
	var h := SCULL_HUB + Vector2.from_angle(lerp_angle(a.angle(), b.angle(), k)) * lerpf(a.length(), b.length(), k)
	return Vector3(h.x, lerpf(SCULL_FRONT.y, SCULL_SIDE.y, k) - SCULL_LEVEL.x * cos(th) - SCULL_LEVEL.y * cos(th) * cos(th), h.y)
const CALM_BACK := 1.5                              # 1/s: ... and how soon they are back on the old clock near the sand
const CALM_PULL := 0.5                              # 1/s: how firmly they keep to her breath
var _calm_th := 0.0
var _hold := {"L": 0.0, "R": 0.0}                   # 0..1: how much each hand's slow scull holds her in place now (solve_arm)

## (1 Jan 2027) ROOT of her arms still pulling as she came through the mouth of a cave, her fingers hooked behind its sill: she knew only the ground straight under her, and a sill is there from one moment to the next. She looks at it
## AHEAD_S before she is there (one ray a step at most) and remembers it till her hips are past it: m her eye is over the highest of it
const AHEAD_S := 0.90
const GIVES_UP := 0.60                            # s: so softly she lays her arms in for what she sees coming
const SILL := 0.20                                # m: ... and over an edge she keeps her arms in so much higher up than over the level sand: a hand does not ride up an edge as it does over sand
var _ahead: Array[Vector3] = []
func _ground_ahead(s, get_floor) -> float:
	var v := Vector3(s.vel.x, 0.0, s.vel.z); var spd := v.length(); var at: Vector3 = s.pos + v * AHEAD_S; var go := v / maxf(spd, 1e-3); var least := 99.0
	if spd > 0.25 and (_ahead.is_empty() or Vector2(at.x - _ahead[-1].x, at.z - _ahead[-1].z).length() > 0.06): var y: float = get_floor.call(at.x, at.z); _ahead.append(Vector3(at.x, y if is_finite(y) else -1e4, at.z))
	var keep: Array[Vector3] = []; var low := INF
	for q in _ahead:
		var d := Vector3(q.x - s.pos.x, 0.0, q.z - s.pos.z); var on := d.dot(go)
		if on > -0.45 and on < spd * AHEAD_S + 0.5 and (d - go * on).length() < 0.35: keep.append(q); low = minf(low, q.y)
	for q in keep: least = minf(least, s.pos.y - q.y - SILL * smoothstep(0.15, 0.35, q.y - low))
	_ahead = keep; return least

## room for wide arms: no rock at her elbows, and not low over the sand
func _ways_room(s, get_floor, query, _dt: float) -> bool:
	var fy: float = get_floor.call(s.pos.x, s.pos.z) if get_floor != null else NAN; var on: bool = ways.w > 0.0
	if bool(s.config.get("has_surface", true)) and s.pos.y > float(s.config.surface_y) - 0.35: return false     # (falling in or leaping out there is nothing to press on)
	if is_finite(fy) and s.pos.y - fy < (AS_CLEAR.x if on else AS_CLEAR.y): return false
	if query == null or not (on or (s.wish as Vector3).length() > 0.05): return true
	var hit: Dictionary = query.call(s.pos + (s.vel as Vector3) * 0.25, PS_ROOM.y, null); return hit.is_empty() or absf((hit.get("normal", Vector3.UP) as Vector3).y) >= 0.75 or float(hit.dist) > (PS_ROOM.x if on else PS_ROOM.y)

## the stick asks her to the side, not ahead: her arms sweep her there (water_ways.gd), her stroke ahead waits
func _aside(s) -> bool:
	var go: Vector3 = Basis(Vector3.UP, s.att_yaw).inverse() * (s.wish as Vector3); return absf(go.x) > (0.62 if ways.w > 0.0 else 0.72)

## (29 Dec 2026) ROOT of her fingers going 3 cm into a wall she hangs beside: her reflex holds the hand off it, but after that her wrist works on the water (hand_water.gd), and that knew the sand under her and no wall.
## So the hand bends back at the wrist by the least that keeps its fingertips out. A hand that a touch holds is laid by that.
const TIPS := [Vector3(0.060, 0.148, 0.0), Vector3(0.0, 0.176, 0.0), Vector3(-0.042, 0.167, 0.0)]      # m from her right wrist: her outstretched little, middle and index finger (the made hand's)
const TIPS_OFF := 0.012
func _tips_out(hx: Transform3D, by: Array, sg: float, held: float) -> Transform3D:
	var n: Vector3 = by[1]; var up := (hx.origin - (by[0] as Vector3)).dot(n); var own := 1.0 - smoothstep(0.1, 0.6, held); if own <= 0.0 or up > 0.20: return hx
	for i in 2:
		var low: Vector3 = Vector3.ZERO; for q: Vector3 in TIPS: var w := hx.basis * Vector3(q.x * sg, q.y, q.z); low = w if low == Vector3.ZERO or w.dot(n) < low.dot(n) else low
		var need := maxf(TIPS_OFF - up, -low.length() * 0.95) - low.dot(n); var ax := low.cross(n)
		if need <= 0.0 or ax.length() < 0.02: break
		hx.basis = Basis(ax.normalized(), minf(asin(clampf((low.dot(n) + need) / low.length(), -1.0, 1.0)) - asin(clampf(low.dot(n) / low.length(), -1.0, 1.0)), 1.0) * own) * hx.basis
	return hx

func _hands_work(skel: Dictionary, pose: Dictionary, s, get_floor, dt: float) -> void:
	var gw := clampf(float(s.ground_walk_blend), 0.0, 1.0); var free := {}; var clear := {}; var swims := (1.0 if str(pose.get("mode", "")) == "swim" else 0.0) * (1.0 - smoothstep(0.0, 0.3, gw))
	for k: String in ["L", "R"]: var rw: float = float(reflex.hands[k].w) if reflex != null and _reflex_on() else 0.0; free[k] = swims * (1.0 - smoothstep(0.0, 0.4, rw)); clear[k] = swims * (1.0 - smoothstep(0.35, 1.0, rw))
	for k: String in ["L", "R"]:
		if along.ws[k] > 0.0: free[k] *= 1.0 - smoothstep(0.0, 0.35, along.ws[k]); clear[k] *= 1.0 - along.ws[k]
	var cb := (skel["spine_03"] as Transform3D).basis.orthonormalized(); var turned := Vector3.ZERO
	if _hw_chest != Basis(): var q := (_hw_chest.transposed() * cb).get_rotation_quaternion(); turned = Vector3(q.x, q.y, q.z) * 2.0 * signf(q.w) / maxf(dt, 1e-4)
	_hw_chest = cb; _hw_turn = _hw_turn.lerp(turned.limit_length(6.0), 1.0 - exp(-dt / 0.08))
	var fy: float = get_floor.call(s.pos.x, s.pos.z) if get_floor != null else NAN; _hw_deep = move_toward(_hw_deep, smoothstep(1.1, 1.8, s.pos.y - fy) if is_finite(fy) else 1.0, dt * 0.5 if _hw_seen else 1.0); _hw_seen = true
	hand_water.step(skel, scull, ways, {"w": ps_w, "u": _as_u, "v": s.get_speed(), "turn": _hw_turn}, _hold, free, clear, get_floor, dt); pose["work"] = hand_water.fingers
	if people_swim and reflex != null and _reflex_on() and swims > 0.0:
		for k: String in ["L", "R"]: if not reflex.hands[k].by.is_empty() and along.ws[k] <= 0.0: skel["hand_" + k.to_lower()] = _tips_out(skel["hand_" + k.to_lower()], reflex.hands[k].by, -1.0 if k == "L" else 1.0, float(reflex.hands[k].w))
	if feet_work:
		var rests: float = maxf(float(reflex.hands.L.w), float(reflex.hands.R.w)) if reflex != null and _reflex_on() else 0.0
		var sw := {"w": ps_w, "u": _as_u, "v": s.get_speed(), "turn": _hw_turn}
		if s.rest_kicks: sw["sag"] = s.rest_sag; sw["climbs"] = float(s.vel.y)
		foot_water.step(skel, scull, ways, sw, maxf(float(_hold.get("L", 0.0)), float(_hold.get("R", 0.0))), float(hand_water.tilt.get("L", 0.0)), swims * (1.0 - smoothstep(0.1, 0.7, rests)), get_floor, dt)
		if hips_work: hip_lead.step(skel, foot_water.mix, float(_as_n % 2) + _as_u, foot_water.amp, foot_water.work, dt)
	if gw > 0.5 and moments.kind != "": moments.stand(skel)
	moments.lay(skel, hand_water.fingers)
	_breath_shows(skel, pose, s, swims, gw, dt)
	for k: String in moments.arms: _moment_hand[k] = (skel["hand_" + k.to_lower()] as Transform3D) * Vector3(0, 0.06, 0)
var people_swim := false                           # (girl's swim) her strokes are one swimmer's, legs and back too (body_lengths.gd; AO_GIRL_SWIM=own: her arms' path beside the rules' kick)
var _ps = null
var ps_still := false                              # tests (J164): the stroke held in one pose
var ps_w := 0.0                                    # 0..1: the swimmer's share of her pose

## the swimmer's stroke laid over her own swim: her place, the way her body lies and her look stay her own
func _people_swim(own: Dictionary, right: Vector3, axis: Vector3, get_floor, dt: float) -> Dictionary:
	_ps_ahead = axis; _ps_mid = ((own.pelvisPos as Vector3) + own.chestPos) * 0.5
	ps_w = smoothstep(0.0, 1.0, _as_w) * arm_stroke * (1.0 - _ps_busy) * smoothstep(0.0, 1.0, _ps_room) if people_swim else 0.0
	if ps_w <= 0.001:
		if _ps != null: _ps.lift.clear()
		return own
	if _ps == null: _ps = PeopleSwim.new()
	var y := axis.normalized(); var x := (right - y * right.dot(y)).normalized()
	# (her weight, 27 Dec) the pull lifts her chest, the ride lets it down again, and no two strokes lie quite the same: she rolls a little from one to the next
	var sway := Basis(Vector3.UP, deg_to_rad(AS_SWAY.y) * sin(PI * (float(_as_n % 2) + _as_u))) * Basis(Vector3.RIGHT, deg_to_rad(AS_SWAY.x) * cos(TAU * (_as_u - 0.92))) if stroke_drives and not ps_still else Basis.IDENTITY
	var rec: Dictionary = _ps.pose(own, _ps.turns("stroke", 0.5 if ps_still else _as_u), Basis(x, y, x.cross(y)) * sway, self, get_floor, dt)
	var mix := blend_chain(own, rec, ps_w, {"legs_local": true, "hands_local": true, "reach": Vector4(0.9995, 0.0, 0.9995, 0.0), "floor": get_floor}); var out := own.duplicate()
	for k in mix: if k != "mode": out[k] = mix[k]
	return out
const PS_ROOM := Vector2(0.50, 0.62)               # m from her middle to a wall: nearer than this she leaves off stroking, further than this she begins
const PS_AHEAD: Array[float] = [0.0, 0.28, 0.55]     # s: this far along her way; 0: where her hands reach
var _ps_room := 1.0                                # 0..1: how much of the stroke the rocks leave room for
var _ps_ahead := Vector3.ZERO
var _ps_mid := Vector3.INF                         # her middle, last tick
var _ps_busy := 0.0                                # her hands or the surface want her: the stroke gives way

## one step of the stroke's clock: 'want' she is swimming gently now, 'ready' her arms lie in the trail
func _as_step(want: bool, ready: bool, spd: float, dt: float, lack := 0.0, to_jets := false, gentle := 0.0) -> void:
	var was := _as_rate; _as_rate = 0.0
	if _as_w <= 0.0:
		if not (want and ready): return
		_as_u = 0.0; _as_n = 0
	var per := (lerpf(AS_PERIOD.x, AS_PERIOD.y, smoothstep(1.0, 3.4, spd)) + AS_SLOW.y * gentle) * (1.0 + 0.07 * sin(float(_as_n) * 2.4))
	var done := not want and (_as_u >= (AS_JET.w if to_jets else 0.96) or _as_u < 0.07)     # the hands are at her hips: the trail can have them
	if done:
		_as_w = maxf(0.0, _as_w - dt / AS_OUT)
		if jets_push: _as_rate = was * (1.0 - BM.expk(AS_EASE, dt)); _as_u = clampf(_as_u + dt * _as_rate, 0.0, 0.995)
	else:
		_as_w = minf(1.0, _as_w + dt / AS_IN)
		var hurry := smoothstep(0.12, 0.55, lack)
		_as_rate = (1.0 if want else AS_FINISH) / per * (1.0 + AS_HURRY.y * hurry) * (1.0 + AS_HURRY.x * hurry * smoothstep(AS_RIDE.x - 0.04, AS_RIDE.x + 0.04, _as_u) * (1.0 - smoothstep(AS_RIDE.y - 0.04, AS_RIDE.y + 0.04, _as_u)))
		if jets_push:     # (her jets) into them her last pull runs straight on, no riding; hands still on their way forward turn back; and the stroke's own pace swells and eases, no hand starts at full speed
			if to_jets: _as_rate = AS_JET.x / per * (1.0 + AS_JET.y * smoothstep(AS_RIDE.x - 0.04, AS_RIDE.x + 0.04, _as_u) * (1.0 - smoothstep(AS_RIDE.y - 0.16, AS_RIDE.y - 0.04, _as_u))) if _as_u > AS_JET.z else -AS_JET.x / per
			_as_rate = lerpf(was, _as_rate, BM.expk(AS_EASE, dt))
		_as_u = maxf(_as_u + dt * _as_rate, 0.0)
		if _as_u >= 1.0: _as_u -= 1.0; _as_n += 1

static func _as_at(tab: Array, u: float) -> Vector3:
	var x := fposmod(u, 1.0) * tab.size(); var i := int(x); var n := tab.size()
	return (tab[i % n] as Vector3).cubic_interpolate(tab[(i + 1) % n], tab[(i + n - 1) % n], tab[(i + 2) % n], x - i)

## the hover's sway, -1..1: the water's slow push (two tides that never line up), 'lag' rad later for what trails
static func _sa_tide(t: float, lag: float) -> float:
	return 0.62 * sin(t * 1.02 - lag) + 0.38 * sin(t * 0.61 + 1.3 - lag * 0.6)

# (swim r10; critique r9 fault 3: "the head fixed to the chest ... she never looks at anything"; "the scull: one clean
# sine", 93-94 % of its power in one spectral peak) hanging in the water she looks about, and her hands' scull keeps no
# clock. SA_LOOK: the first look (s), the looks' spacing (s, each start shifted up to 0.8 s by its own number), their
# size (deg of yaw, +-2.5 by look, side by look), the head's own slow nod (deg, two tides off the trunk's). The looks are
# the rig's own (character_brain's gaze untouched): the idle body's attention, eased in over 0.35 s, held, eased out
const SA_LOOK := Vector4(2.0, 4.6, 15.0, 4.6)
const HV_LOOK_AHEAD := 0.40                       # m: (living hover) lying along the sand she looks at it this far ahead of her face (a reach and a little past her hands: from 0.5 m up, 50 deg down; critique fault 7 asks 40-65)
const HV_DROP := Vector2(0.75, 1.05)              # rad: that look's drop, kept within this (43-60 deg; no floor seen: the deepest)
const HV_GLANCE := 0.80                          # (living hover) the head's share of the turn to a touch she glances at (the eyes go all the way, the brain's eye goal; the head most of it: an orienting turn, critique fault 7 asks 8 deg or more before the hand goes)
const HV_LOOKS := 0.86                            # ... and of the turn to what she watches, hanging still
const TL_YAW := 1.22                             # what she reaches for as she swims: rad her neck turns to it at most (a child's turns 80 deg), how much less it bends for it, s it takes
const TL_FAR := 1.0                  # rad off her head's own line: no farther does her neck go to see what her hand is at, her eyes do the rest
const TL_BEND := 0.80
const TL_NECK := 0.15
const HV_CHIN := -0.30                            # rad: ... her chin comes no nearer to her chest for it (the band of her headphones pressed 9 mm into her collar); her eyes and her chest do the rest
const HV_GLANCE_NECK := 0.095                    # s: (living hover) the neck's half-life as she glances at a touch (the brisk look's, objectiveFast: an orienting turn, not a drift)
const HV_GO_LIFT := 0.05                          # rad: meaning to swim, her look lifts to just over the level ahead of her before she moves
## (r3 flow; natural_critique_r2 T4: "the head nods", it lifts to level, then drops 50 deg in 0.4 s, lower than the
## hover look) ROOT: the look up was handed back to the stream's head by her speed alone (go_w falls as she goes 0.25 ->
## 0.70 m/s, 0.13 s of a push-off), so the look fell to the cruise carriage as fast as the neck could turn. Her look is
## her own: once she goes it eases back to the stream's head on a critically damped look (HV_GO_BACK, 1/s: no step in its
## rate as it starts, 10-90 % in ~1.7 s, its fastest ~0.75 of the move a second)
const HV_GO_BACK := 2.0
var _go_w := 0.0                                  # (r3 flow) the look up's share, as her look eases it back
var _go_v := 0.0                                  # /s: its rate
const SA_NBP_HEAD_T := 0.26                       # rad: (swim r10) hanging still, her look this far under the trunk's level (the head 10-20 deg forward of its line)
# rad: the hands' scull wanders off the beat by two slow tides (its period changing 15 % or more from one cycle to the
# next), and each sweep's size by SW_SCULL_WOB.z of itself
const SW_SCULL_WOB := Vector3(0.55, 0.30, 0.30)

## (swim r10) the idle look: yaw (rad, + to her left) and the head's own nod (rad, + down) at time t
static func _sa_look(t: float) -> Vector2:
	var k := floorf((t - SA_LOOK.x) / SA_LOOK.y)
	var yaw := 0.0
	for j in [k - 1.0, k]:
		var u: float = t - (SA_LOOK.x + j * SA_LOOK.y + 0.4 * (1.0 + sin(j * 2.3 + 0.7)))
		if u >= 0.0 and u <= 1.6:
			var sgn := 1.0 if sin(j * 1.9 + 0.4) >= 0.0 else -1.0
			yaw += sgn * deg_to_rad(SA_LOOK.z + 2.5 * sin(j * 3.1)) * smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(1.05, 1.5, u))
	var nod := deg_to_rad(SA_LOOK.w) * (0.6 * sin(t * 0.53 + 1.1) + 0.4 * sin(t * 1.37 + 0.2))
	return Vector2(yaw, nod)

# ============================================================== swim abzu (END)

# ============================================================== swim flow (motion hybrid lever 4c, BEGIN)
## Second critique of the swim (plans/girl_body/motion_hybrid/lever4c/swim_r3.md): stop-go, no body wave, a push-up
## posture, a ski-jumper's hover. Off when thalassa_exact; every line elsewhere is marked "(swim flow)".
##  - (replaced by swim wave4, below: the trunk's joints heaved on the motor's packets at hand-set lags and sizes
##    (SF_Y, SF_LAG); packets could overlap; a drawn "swell" (two fixed sines) kept the joints moving through the
##    holds. The holds are gone with the packets, and the swell stand-in with them.)
##  - the line: the trunk's pitch spring pulled toward Thalassa's upright neutral (5 deg nose-up at a cruise); the
##    head followed the look straight ahead (55 deg of neck extension, prone); the arms' soft pass bent the elbows
##    50 deg toward a floating neutral. Streaming, the head lies in the body's line (the look tips and bends it from
##    there), the arms trail from the shoulder with a soft elbow, the pitch spring rests on its own target.
##  - a change of pitch runs down the body (the pelvis and legs follow the chest SF_PITCH_LAG s late): she levels
##    out of a hover head first, not as a board.
##  - (replaced by swim wave4: the hover was a neutral float, arms out and up, knees nearly straight, small drifts.)
const SF_PITCH_LAG := Vector3(0.05, 0.11, 0.20)    # s: the waist, the pelvis and the legs follow a change of the trunk's pitch this late
const SF_SPLIT := 1.30                             # rad: the widest the right leg trails the left (lever 4b: PI, a 0.5 m scissor; swim r6 0.90 -> 1.30: at 0.90 round 6's mix scissored 63-145 mm and J61's range from together to a scissor (150 mm) failed)
const SF_ELBOW := 0.235                             # rad: the trailing arm's elbow
const SF_ARM := Vector2(0.105, 0.035)              # rad: the trailing arm out to the side, toward the belly, from the shoulder
# (swim r7: SF_DRIFT_LINE, SF_SETTLE_RATE, SF_RIGHT_RATE, SF_POSE_LEAD, SF_TIP_HL, SF_LAUNCH_RATE and SF_LV_TRACK_HL, round 6's
# levelling and its rates, are gone: her pitch and her legs' fold are the motor's attitude, m02 att_*)
const SF_DRIFT_PITCH := 0.022                      # rad each way: (swim r6) riding a glide, her line noses up on full lungs and down on empty ones (swim r7: while her legs lie in the stream's line, 1 - m02 att_fold: fading with her speed it rode on the settle's rise, +1.5 deg/s on its peak)
# (swim r8: SF_DRIFT_ARM, SF_DRIFT_FLEX and SF_DRIFT_ELBOW, round 6-7's drawn float of the loose arms by her slowing and
# its softened elbow, are gone: the arm in the water is a pendulum now, PD_* below)
const SF_DRIFT_CURVE := Vector2(0.045, 0.55)        # (swim r6) drifting off her body's line: the spine's curve toward the drift (m of carve per rad of slip) and the head's turn toward it (rad per rad) (swim r9: thalassa-exact only; see SF_DRIFT_BEND)
const SF_DRIFT_BEND := Vector3(0.005, 0.20, 2.0)    # (swim r9; critique r8 fault 3: "then add the 3-5 deg spine curve plus a head turn toward the velocity, held for 1 s or more once the heading has settled") drifting with her travel off her heading, her spine curves (m of carve) and her head turns (rad) toward where she drifts, held while she drifts; it goes at this rate (1/s) as the drift dies or she steers again (Giant Squid, "Fluid Motion in ABZU": "turn her head and curve her body towards the direction of her drift"; layered art direction, not a force)
const SF_PITCH_FF := 3.0                           # rad/s: (swim r6) the trunk's pitch spring is fed its target's speed, up to this (clamped, never switched: a target's step is not fed as a motion)
var _sf_pitch_tgt := NAN                           # the trunk's pitch target last step
var _sf_pitch_tv := 0.0                            # (swim r7) and its speed (rad/s, as fed)
var _sf_active := 1.0                              # (swim r7) 0..1: she strokes (the stick held), eased
const SF_ACTIVE_RATE := 3.0                        # 1/s: (swim r7) its easing
var _sf_pitch_att := NAN                           # (swim r7) the motor's attitude last step (rad)
const SF_PITCH_FA := 6.0                           # rad/s2: (swim r7) the trunk's pitch spring is fed its target's change of speed too, up to this
const SF_DIVE_HEAD := Vector3(0.40, 0.6, 6.0)       # (lever 5 r2) leaving the hover for a dive her look leads her turn down: at most x rad under her chest's forward, y x the turn she has still to make, eased at z /s
const SW_TRIM_SCULL := 1.3                          # (lever 5 r2) keeping her trim her scull's sweep is this many times the float's: laid level and in front of her (sc_lv) the float's sweep, at its smaller asym share, read 5-6 cm about the shoulder, frozen (critique_descent fault 2: 8-15 cm). Her sweep's slow swell (SW_SCULL_WOB.z) is halved there: holding a trim her hands keep an even stroke, their timing still each its own
const SW_TRIM_ARM_UP := 0.10                        # m: (lever 5 r2) keeping her trim her scull's mid place, laid level (sc_lv), this much higher than the float's (level with her shoulders, close under her: the float's hands sit 5 cm under the shoulders' level, out in front of her chest)
const SF_DIVE_NECK := 0.30                          # (lever 5 r2) ... and her neck reaches forward with it (m of the neck's forward set per rad of that drop: the head and shoulders lead, critique_descent fault 1 asks the neck 10-20 deg toward the dive)
var _sf_dive_head := 0.0                            # rad: (lever 5 r2) that look's drop now
const SF_HEAD := 0.37                              # rad: streaming, the head is lifted this far off the body's line: she looks ahead a little, not at the sea bed (swim wave4; lever 4c 0.14)
const SF_BANK_MAX := 0.80                            # rad: the most she rolls into a turn (swim r6: the critique asks 35 deg at B101's 0.55 rad/s; 0.72 gave 27, and the roll spring's own soft limit, Thalassa's 0.42-0.56 rad, held any more back: it now stands outside this)
const SF_BANK := 2.10                              # rad of roll per rad/s of turn, streaming (Thalassa: 0.24)
var _sf_prate := BM.CritSpring1D.new(0.0)    # rad/s: the trunk's pitch rate, eased
var _sf_bend := BM.CritSpring1D.new(0.0)     # rad: the head's side bend toward the look, streaming
var _sf_line := 0.0                          # 0..1: the arms trail in the stream (the soft pass reads it)
const SF_DRIFT_ANG := 0.07                    # rad (4 deg, JUDGEMENT: the middle of the art direction's "3-5 deg spine curve"): (motion10 r2b) the drift's curve on her spine at its full, the head end's line against the pelvis' line
var drift_carve_fault := false               # planted fault (tests --fault driftcarve): the drift's curve on her spine is m of carve through the turn's shape and the chain (round 9's)
var _sf_curve := 0.0                         # -1..1: (swim r9) the drift's curve toward where she drifts, held (SF_DRIFT_BEND; + her travel on her right)
var _sf_side := 0.0                          # -1, 0, 1: (swim r9) the side she drifts to as she lets go (+ her right), kept until she steers again


# ---- (swim r8) the arm in the water (BEGIN)
# ROOT of the plumb arms in the push-off and the limp ones in the rise (critique r7 faults 1 and 2c; round 7's stand-in:
# the trail held until she righted, the drawn float of SF_DRIFT_ARM / SF_DRIFT_FLEX and the softened SF_DRIFT_ELBOW): the
# arms had no dynamics. Each arm is two point masses on its shoulder now, the elbow and the wrist, in the water: the
# flow's drag across the upper arm, the forearm and the hand (the shoulder's travel carries the motor's speed and her
# own turning; the current's), a little weight, the joints' damping, a relaxed elbow's give, and the muscles' tone
# toward the pose the rig draws, its speed fed forward: stiff while she acts (the scull, the strokes, the held trail,
# the push-off's pull back: the drawn pose as before), nearly slack let go (the drift; the settle until she sculls).
const PD_SUB := 1.0 / 240.0                    # s: its substep (the same physics at every tick rate)
const PD_K := Vector2(900.0, 1.5)              # 1/s2: the muscles' tone toward the drawn pose: acting (a held pose: the boost's stream, 5.6 m/s, bends the held trail's elbow 1 deg) .. let go
# (swim r10; critique r9 faults 6 and 1: the take-up swung 66-70 deg/s on screen, the elbows straight until the arm was
# past plumb, the two arms mirrored) her take-up into the float is paced: the arm's swing seen in the world is her trunk's
# righting and her own lift together (both turn it toward her face), and she keeps the two under PD_TAKE_PACE.x, her own
# lift between .y and .z (a voluntary move paced by the vestibular sense, not by a clock: round 9's 7.5 s front-loaded
# clock swung fastest just as the trunk turned fastest); its elbow bends as the upper arm leaves the trunk's line
# (PD_TAKE_BEND, from the trail's own lift: the float's bend is in once the upper arm has lifted ~23 deg); her left arm
# starts PD_TAKE_LAG after her right (handed, no mirror)
const PD_TAKE_PACE := Vector3(51.5, 14.0, 24.0)
# (swim r11; critique r10 fault 5: "still mirrored", the two arms crossing plumb on the side film 0.05 s apart and within
# 9 deg of each other) ROOT: her two take-ups were one move, the left's PD_TAKE_LAG later, and the left's lift, paced on
# her trunk's turn (PD_TAKE_PACE.x), caught up 0.1 s of it as her trunk sped up: 0.13 s apart at plumb by J71's measure,
# within 6.5 deg. Her right, which starts first, takes its arm up more briskly while her trunk is still slow to turn
# (her own lift up to 28 deg/s against 24) and floats through plumb a little more gently with her trunk's turn (50.5
# deg/s against 51.5): it leads at plumb by 0.15-0.17 s, inside the screen swing (60 deg/s, st_swing_max) and the drift's
# 30 deg off the flank (arm_out_max), which both bound it, and the left keeps 35 deg in front by her trunk at 45 (st_front_45)
const PD_TAKE_PACE_R := Vector3(50.5, 14.0, 28.0)
const PD_TAKE_IN := 0.40                       # s: (swim r10) her take-up's pace comes in over this (no jerk)
const PD_TAKE_K_EASE := 21.4                  # 1/s: (swim r11) her take-up's read of its own turn per unit of the move (tk.k) eases at this rate (0.3 a step at 60 Hz, as round 10's)
const PD_TAKE_BEND := Vector2(-0.02, 0.20)      # rad of the upper arm's lift off the trunk's line past the trail's own: where the bend starts, and over how much it comes in
const PD_TAKE_LAG := 0.10                      # s
const PD_TAKE_TWIST := Vector2(45.0, 30.0)     # (swim r11) deg: on the way up the forearm turns out round the upper arm's line (the hand trails out to the side, critique r10 fault 5) by at most x, as far as keeps it y off straight down
const PD_TAKE_POLE_OUT := 0.025               # m: (swim r10) on the way up the elbow's side a little further out than the hover's (PD_REST_POLE.x): the arm rising off her flank lifts its hand off the hip before its elbow swings out (at the hover's, the elbow went out while the hand still lay by the hip, 0.1 s of hand-on-hip on the front film)
const PD_TAKE_POLE_DN := 0.0                  # m: (swim r10) on the way up the elbow's side is a little lower than the float's (PD_REST_POLE: its elbow out, read from the front with the hand still at the hip, a hand on the hip)
const PD_TAKE_K := 150.0                       # 1/s2: (swim r9) the tone that holds the arm on her take-up's path
const PD_TAKE := Vector3(0.05, 7.50, 0.60)     # her take-up of a let-go arm: the act that starts it, and s her aim takes from where the arm is to the drawn pose (swim r9: let go, into the float, 7.5 s, front-loaded and round the shoulder: 0.6 in round 8 threw the arms up, critique r8 fault 4; taking the stick, a stroke's, 0.6)
const PD_HANDOFF_S := 0.30                     # s: (swim r9) an act taking a let-go arm (a ride's latch) eases it from where the water holds it to the drawn pose the act blends from over this
const PD_DRAG := Vector3(2.5, 4.0, 0.05)       # 1/m: the flow's drag across the upper arm (on the elbow), across the forearm (on the wrist; 0.3 of it on the elbow), and along either (skin friction: half the streamlined body's, m02 drift_c: she slows, the arms carry on a little)
const PD_HAND := 1.5                           # 1/m: the hand's own drag (on the wrist, any way)
const PD_WEIGHT := 0.40                        # m/s2: an arm's weight in the water (a little denser than the water)
const PD_DAMP := 1.2                           # 1/s: the joints' damping (against the shoulder's travel)
const PD_ELBOW := Vector2(1.25, 160.0)         # a relaxed elbow: its bend (rad: 80 deg, the neutral body posture's (swim r9: 1.45 floated the hover's at 92-101 against the posture's 70-100); swim r9: round 8's 0.87, 50 deg, opened the hover's low-tone scull to 50-66 deg against the posture's 70-100, critique r8 fault 2) and its give (1/s2, on the wrist: a 2 m/s stream along the arm opens it to ~35 deg, a 3 m/s one to ~20; 100 opened it to 20 at 2 m/s and the arm floated out of a turn release on a straight elbow, GATED_R7_ARMS)
var _pd_carry := 0.0                             # 0..1: (r3 flow, T5) the arm is carried clear of the unfelt sand this frame (it keeps its elbow's side, _arm_pendulum)
const PD_SH_UP := 0.044                         # m: the shoulder joint over the chest joint along the trunk (the swim pose's)
var _pd_take_k := 1.0                           # (motion10 r2b) PD_TAKE_BEND.y on this body: the lift at which its soft arm's hand passes its hip line, over Thalassa's (_lengths_changed)
const PD_TAKE_STEP := 1.0 / 120.0             # s: (motion10 r2 elbow) her take-up's pace is stepped at this whatever the tick
const PD_TAKE_DP := 0.002                      # of the move: the step on which the path's own turn is read
const PD_TAKE_TRAIL := 4.0                     # (motion10 r2 elbow) the trail's own fold is let go by the float's share of bend to this power (kept while the hand comes up to the hip line, gone when the float's bend is in)
const PD_TAKE_REACT := 0.35                    # (motion10 r2 elbow) the share of the forearm's fold that a soft shoulder gives back: the upper arm turns against the fold by this, most at 0.45 of the bend, none once it is in
var take_fold_fault := false                    # planted fault (tests --fault takefold): the take-up's forearm blends straight from the trail's fold to the float's on a shoulder that does not give, its pace read a step late (round 11's)
var take_stale_fault := false                   # planted fault (tests --fault takestale): the take-up starts from the arm's last place in the world read against this tick's chest, and the aim stands still in the world that tick
var elbow_ramp_fault := false                   # planted fault (tests --fault elbowramp): the take-up's bend comes in over Thalassa's span of lift, eased in (round 10's)
## the lift (rad, the shoulder -> wrist line off the trunk's line down) at which a soft arm's hand (elbow bent
## PD_ELBOW_LOW) is level with the hips, l_sh m down the trunk from the shoulder
static func _pd_pass_lift(a_len: float, b_len: float, l_sh: float) -> float:
	return acos(clampf(l_sh / sqrt(a_len * a_len + b_len * b_len + 2.0 * a_len * b_len * cos(PD_ELBOW_LOW)), -1.0, 1.0))
var _pd_elbow_rest := PD_ELBOW.x                 # rad: (living hover) the relaxed elbow's bend lifted off the flank this frame (PD_ELBOW.x; keeping her trim HV_TRIM_ELBOW)
const PD_ELBOW_LOW := 0.30                     # rad: (swim r10) a relaxed elbow's bend while the upper arm hangs along the flank (17 deg: the arm trails soft, critique r9 fault 1 (d): 10-30)
const PD_ELBOW_UP := Vector2(0.26, 0.61)       # rad: (swim r10) the upper arm's lift off the trunk's line over which a relaxed elbow's bend goes from PD_ELBOW_LOW to PD_ELBOW.x (15-35 deg: a soft arm's hand passes the hip line at ~25 deg; the float's upper arm is 35-55 deg up)
const PD_POLE_TURN := 8.0                      # rad/s: the most a straightened arm's elbow side turns about the arm toward the drawn pose's (limb_reflex BEND_TURN: the same turn, handing an elbow back)
const PD_ELBOW_TURN := 20.0                    # rad/s: the most the drawn elbow's side follows the pendulum's own elbow about the arm (the upper arm's turn about its own line: measured over B20/B21/B31/B44/B101 the pendulum's elbow goes round under 1000 deg/s but where it passes through the arm's line)
const PD_SWIVEL := 20.0                        # 1/s2: the upper arm turns its elbow toward the drawn pose's side (its bend kept)
const PD_TORSO := Vector4(0.115, 0.145, 0.090, 0.040)   # m: the trunk's half width at the chest and at the hips, its half depth; an arm's radius
# (swim r9: PD_SCULL, round 8's take-up of the float's scull over a window of her pitch, is gone: it switched the
# muscles on as she rose and threw the arms forward, 165 deg/s on screen, critique r8 fault 4. The relaxed arm drifts
# into the neutral body posture as the stream lets it go, PD_REST, and the scull's low tone grows as she stops, PD_SCULL_K)
# (swim r10; critique r9 fault 3: "reads as presenting": forearms 36-55 deg up, the hands at shoulder height, palms up,
# one clean sine) the hanging arm: the wrist lower and further forward (PD_REST (0.2425, 0.080, 0.230) -> (0.300,
# -0.050, 0.365)), its elbow out, down and forward of the shoulder (PD_REST_POLE), the bend softer (PD_ELBOW.x 1.40 ->
# 1.25), the scull swung from the upper arm (SW_SCULL_POLE.x 0.03 -> 0.045, the right's offset 0.05 -> 0.03), straight
# out round the shoulder (SW_HOVER_SWEEP (0.92, -0.39) -> (1, 0)), a little larger (SW_HOVER_SCULL.x 0.057 -> 0.065),
# the hands half a cycle apart (SW_SCULL_SPLIT 0.95 -> 1.57) and off the beat (SW_SCULL_WOB); the head less dropped off
# the world's level (SA_NBP_HEAD 0.38 -> 0.34) as it now rests on the trunk's (SA_NBP_HEAD_T). B101 hover at 60 Hz:
# elbows 72-76 deg, upper arms 35-46 deg up, forearms 24 deg at most above the trunk's level, wrists 9-14 cm below the
# shoulders, the head 13-20 deg forward of the trunk's line, the scull's half-periods varying 56 % (the scull's top
# spectral peak still holds 72-79 % of its power: open)
const PD_REST := Vector3(0.300, -0.050, 0.365) # m from the chest: (swim r9; critique r8 fault 2, the neutral body posture) the relaxed arm's wrist: out, along the axis, in front (the upper arm 35-55 deg up off the trunk's line and 30-60 deg off forward, the elbow 70-100, the hand 25-35 cm in front of the chest and in the shoulder's line, the wrist 25-40 cm over the hip joint). (swim r9 finish: x 0.210 -> 0.2425, see SW_HOVER_ASYM: the hand lies ~0.32 m from the shoulder, the elbow's give sets it, so its place in front is its bearing from the shoulder: the hands' bearings 23-51 deg off forward keep them 25-35 cm in front of the chest AND within 25 cm of the shoulder line)
const PD_REST_POLE := Vector3(0.19, 0.215, 0.265)   # m from the shoulder: (swim r10) the relaxed arm's elbow side, out, down and in front (the hover's and the take-up's pole)
const PD_REST_K := 2.0                         # 1/s2: (swim r9) the relaxed shoulder's and elbow's pull toward it (a body's passive tone: in still water it floats the arm into the posture, slowly against the water's drag; a stream lays it back)
# (swim r10: PD_SCULL_K.z 0.40 -> 0.52: her rest, and with it the float's scull and her paced take-up (PD_TAKE_PACE),
# comes a little sooner as she slows, so her arms are up as her trunk arrives in the float instead of after it)
const PD_SCULL_K := Vector3(30.0, 0.5, 0.52)   # (swim r9) the float's scull: its tone (1/s2, low: the arm floats about the hand's path and the water lags it; her intent, the stick, raises it to PD_K.x), s it grows over as she slows let go, and the speed (m/s) under which she is at rest (it starts 2 m/s over that)
const PO_PULL_S := 0.80                        # s: leaving the hover her hands pull back past her hips as her tip begins (m02 tip_time; swim r9 0.55 -> 0.80: the motor's stroke, LAUNCH_STROKE.x, one clock; the hands reached 1.8 m/s against the trunk) ...
const PO_OWN_SPAN := 1.0                       # rad: (r3c) the pull hands her arms back over her tip's last 16 %, counted over at least this much turn (m02 tip_progress min_span): from a kneel (0.12 rad to level, B91c/d) the hands were handed back in 0.05 s, 11-12 m/s against the pelvis at 120 Hz; a float's tip (1.2-1.6 rad) is unchanged
# (swim r10: PO_ARM, the pull's end 26 cm out at the hip's height, is retired: the pull ends where the arm trails, and she
# holds it there through the tip; critique r9 fault 1)
const SF_GLIDE_V := Vector2(0.5, 1.2)          # m/s: (swim r10) let go, the stream holds her arms on the trail from the first speed to the second (critique r9 fault 1 (c): over 1.5 m/s they stay in the stream)
const PO_POLE := Vector3(0.30, 0.05, 0.30)     # (swim r10) her push-off's pull: its elbow's pole (m toward her back, m out) and the share of the pull over which the elbow turns there from its own side
# FIX (28 Dec 2026, her hands stopped dead the moment she set off): the pull begins where the arm IS, and knew nothing of how it MOVES. A hand on its way through its scull
# (0.3 m/s, floating 2 cm behind its aim) got an aim that sprang those 2 cm in one tick, and the stroke's tone fed that spring forward as a speed of 1 m/s: the hand was thrown back for two
# ticks, stood still, then the stroke began. Now the arm goes on the way it goes and that way dies out over PO_GOES
static var PO_GOES := 0.0 if OS.get_environment("AO_GIRL_TAKE") == "0" else 0.16     # s (0 = as before)
const PO_MOST := 1.2                           # m/s: no more of it than this
const PO_REACH := 0.45                         # (swim r10) of the pull: by here her arm has reached out to the pull's finish (a press: the elbow opens as the hand sweeps back; lerped over the whole pull the bent hover arm swept its hand down past her hip with the elbow still bent and out, hand-on-hip from the front at 0.23-0.30 s, J71 front_hoh_n)
const PO_BACK := 0.25                          # rad: (swim r10) her push-off's pull ends with the arms along her flank this far behind her line (the pull's finish: on screen they lie behind the trunk as she tips, critique r7 fault 1a)
var _pd := {}                                  # side -> the arm's state (world: elbow, wrist and their speeds; the shoulder and the drawn pose last step)
var _pd_pas := {}                              # side -> 0..1: how far the arm is the water's (the soft pass leaves it to the water)
var _pd_frame := 0.0                           # s: the frame the pendulum steps (update_swim's whole frame: its catch-up sub-steps see the frame's end state)
var _pd_tk := {}                               # side -> her take-up of the arm: s into it, the arm's elbow and wrist in the chest's frame when it began (null: none)
var _pd_act := {}                              # side -> her act on the arm last step (0 let go .. 1)
var _po_tip := {}                              # side -> her tip as the pull last saw it live (s into it, the time, the pull's share of the arm): a tip cut short hands the arm back from there
var _po_from := {}                             # side -> (swim r10) the arm (wrist, elbow, in the chest's frame) as her push-off's pull began
var _pd_kt := {}                               # side -> (swim r10) her tone on the arm last step (a rise from relaxed starts her take-up)
var _pd_sc := {}                               # side -> (swim r10) the scull's share last step (her take-up starts as it rises)
var _sc_grow := {}                             # side -> 0..1: how far her float's scull has grown since she took the arm up (SW_SCULL_GROW_S)
var _pd_on_w := 0.0                            # 0..1: (swim r9) the arm is the water's pendulum (open water; the soft pass then leaves the relaxed pull to it)
var _pd_act_t := 0.0                           # s: (swim r9) how long an act has had the arm (PD_HANDOFF_S)
var _sc_rest := 1.0                            # 0..1: (swim r9) let go, how far she has come to rest (the float's scull's share; PD_SCULL_K.y)
var _tk_tdn := Vector3.ZERO                    # (swim r10) her trunk's line down last frame (her take-up's pace reads its turn)
var _tk_w := 0.0                               # deg/s: (swim r10) her trunk's turn toward her belly (righting from prone turns it so)

## her take-up's aim (swim r9-r11, motion10 r2: one path, so that its pace can read it): the elbow and the wrist pp (0..1)
## of the way from where the arm was (te0, tw0) to the neutral posture (a[4], a[5]), the drawn place (a[6], a[7]) taken
## over from 0.8; tt s into the move (the twist comes in with it). a: side, shoulder, te0, tw0, the posture's elbow and
## wrist, the drawn elbow and wrist, the trunk's line down, her right
func _tk_path(pp: float, tt: float, a: Array) -> Array:
	var side: float = a[0]; var sh: Vector3 = a[1]; var te0: Vector3 = a[2]; var tw0: Vector3 = a[3]
	var tdn: Vector3 = a[8]; var body_right: Vector3 = a[9]
	var rw := smoothstep(0.8, 1.0, pp)     # (the drawn place, its handedness with it, once the arm is up: from 0.6 the right elbow went out as the hand still passed the hip on the front film)
	var d_w: Vector3 = (a[5] as Vector3).lerp(a[7], rw); var d_e: Vector3 = (a[4] as Vector3).lerp(a[6], rw)
	# (swim r9) ROOT of the let-go take-up's late swing (76 deg/s on screen; critique r8 fault 4 asks 60 at
	# most): its aim ran a straight line in her chest's frame, from the hand at her side to the hand in
	# front of her chest. Seen from the shoulder most of that line's turn comes at its end, where it
	# passes nearest the shoulder: the last third of the move swung 60 % of the arm's turn, as her trunk
	# turned fastest. The aim swings round the shoulder now (the reach eased between), its turn paced
	# (swim r10; critique r9 fault 1: "the shoulder floats the upper arm forward first, and the elbow bends
	# only after the hand has passed the hip line") the upper arm swings round the shoulder from where it was
	# to the posture's; the forearm's turn off it (axis x angle, carried round with it) goes from the arm's own
	# as the take-up began (the trail's: a soft bend, the elbow bowed out) to the posture's (the float's: 80
	# deg, the elbow out and down) as the upper arm lifts off the trunk's line, as the relaxed elbow's bend
	# does (_arm_pendulum, PD_ELBOW_UP). (Round 9's aim swung the hand round the shoulder with its reach
	# eased between: near the straight arm a cm of reach is many degrees of bend, so the take-up's start
	# straightened the trailing elbow 17 -> 6 deg and the reach's easing later folded it 25 -> 70 deg in
	# 0.4 s; bent in the trail's plane the elbow went out with the hand at the hip)
	var e0 := (te0 - sh).normalized()
	var e1 := (d_e - sh).normalized()
	var e_dir := e0.slerp(e1, pp)
	var f0 := tw0 - te0
	var f1 := d_w - d_e
	var r0 := Quaternion(e0, e_dir) * (e0.cross(f0).normalized() * e0.angle_to(f0)) if e0.cross(f0).length() > 1e-6 else Vector3.ZERO
	var r1 := Quaternion(e1, e_dir) * (e1.cross(f1).normalized() * e1.angle_to(f1)) if e1.cross(f1).length() > 1e-6 else Vector3.ZERO
	# (the bend comes in from PD_ELBOW_UP.x of lift to the posture's own: all the way up, not all at once)
	# (swim r10: over PD_TAKE_BEND past the trail's own lift, at most to the posture's: round 9's PD_ELBOW_UP
	# with the posture's 40 deg lift left the elbow at 29-41 deg as the arm crossed plumb on screen,
	# critique r9 fault 6 asks 45 or more)
	var lift0 := e0.angle_to(tdn) + PD_TAKE_BEND.x
	var lift1 := maxf(lift0 + 0.05, minf(lift0 + PD_TAKE_BEND.y, e1.angle_to(tdn)))
	var rb_k := smoothstep(lift0, lift1, e_dir.angle_to(tdn))
	if not thalassa_exact and not elbow_ramp_fault:
		# (motion10 r2b: the span on this body's own hip line, _lengths_changed; and the forearm's turn goes
		# with the upper arm's lift evenly, a share of bend for a share of lift: the lift itself starts from
		# rest. Tried and dropped: the bend fastest at the lift's start, 1 - (1 - x)^2, which swung the arm's
		# line 30.7 deg off her flank at 120 Hz, J71 arm_out_max; the bend by the hand's own place against the
		# hip line, which feeds on itself, the bend lifting the hand: flung, 95-123 deg/s)
		lift1 = maxf(lift0 + 0.05, minf(lift0 + PD_TAKE_BEND.y * _pd_take_k, e1.angle_to(tdn)))
		rb_k = clampf((e_dir.angle_to(tdn) - lift0) / (lift1 - lift0), 0.0, 1.0)
	var rb := r0.lerp(r1, rb_k)
	if not thalassa_exact and not take_fold_fault:
		# (motion10 r2 elbow; J71 turn-release arms arm_elbow_min 25-27 deg on the measured body, 30 or more) ROOT: where the
		# hand comes level with the hips is geometry, not timing: this body's forearm (0.186 m under an elbow 0.221 m down
		# the trunk, the hip line at 0.383) has to stand 30 deg off the trunk's line, whatever the pace. The elbow's bend
		# there is the angle between that forearm and the upper arm, and two things in the path spent it:
		# (1) the forearm's turn was a straight blend r0 -> r1 of two different folds: the trail's (18 deg in her frontal
		# plane: the forearm laid in along her flank under an elbow that stands 8 cm out) and the float's (forward). The
		# trail's was let go by the share the float's came in, so the hand swung OUT as it rose (2.4-4.3 cm by the hip
		# line) toward the upper arm's own line: turn that brings the hand up and bends nothing. The trail's fold is kept
		# while the float's comes in on top of it (the hand comes up along her flank), and is let go late (PD_TAKE_TRAIL).
		# (2) the upper arm was carried on toward the float's from the first step (the elbow 0.7 cm forward by the hip
		# line: 1.5 deg of bend lost) as if the shoulder were stiff. A forearm folding on a soft shoulder turns the upper
		# arm back against it (the two swing about the elbow, the shoulder only floats): the upper arm gives back
		# PD_TAKE_REACT of the fold her take-up has made, most with the hand at the hips, and none once the float's bend is
		# in (the shoulder has the arm then): this is "the take-up holds the upper arm back while the elbow bends".
		# With both the elbow passes the hip line at 32.2-32.8 deg at 20/30/60/120 Hz, both arms within 0.6 (30 or more
		# past it, 35 at most before it). The bend's share (rb_k) is read on the path's own upper arm, before it gives:
		# read after, the give feeds the bend that makes it.
		# Tried and dropped: the fold first to a set bend over the first degrees of the move (the pace is by the line's
		# turn, so the fold only came sooner, not further: 26.5); the give let go evenly, (1 - k^2) (its return ends in a
		# corner as the bend is in: the right arm 63-72 deg/s on screen, st_swing_max)
		rb = r0 * (1.0 - pow(rb_k, PD_TAKE_TRAIL)) + r1 * rb_k
		var rr := (rb - r0) * (-PD_TAKE_REACT * (1.0 - rb_k * rb_k) * (1.0 - rb_k * rb_k))
		if rr.length() > 1e-6:
			var qr := Quaternion(rr.normalized(), rr.length())
			e_dir = (qr * e_dir).normalized(); rb = qr * rb
	rb -= e_dir * rb.dot(e_dir)
	var aim_e := sh + e_dir * upper_arm_len
	var aim_w := aim_e + (e_dir.rotated(rb.normalized(), rb.length()) if rb.length() > 1e-6 else e_dir) * forearm_len
	# (swim r11; critique r10 fault 5: a forearm within 25 deg of straight down for 0.60 s (left) and 0.30 s
	# (right) as her trunk passed 46-64 deg, "reads as hanging under gravity") ROOT: the forearm's turn from
	# the trail's (back along her flank) to the float's (forward) lay in the bend's plane carried round with
	# the upper arm, her sagittal plane, and her trunk's rise turns that plane through plumb while the bend
	# comes in: in it the forearm has to pass straight down, at her trunk's and her own pace together (the
	# 25 deg either side of plumb took 0.6 s, and her screen swing is capped at 60 deg/s, so no pace in that
	# plane clears it). Her arm floats up as an arm in water does: the elbow leads and the hand trails out to
	# the side, the forearm's turn going round the outside: the upper arm turns out about its own line
	# (external rotation, the elbow's bend kept) as far as keeps the drawn forearm PD_TAKE_TWIST.y off
	# plumb (no further: an arm already clear of it is left as drawn), PD_TAKE_TWIST.x at most; in with her
	# take-up's pace, out as the scull's drawn place takes over (no step in the aim at either end)
	var fa_d := aim_w - aim_e
	var tw_ax := e_dir.cross(fa_d)
	if tw_ax.length() > 1e-5 and fa_d.length() > 1e-5:
		var tw_s := signf(tw_ax.dot(body_right * side))     # the turn that takes the hand out
		var f_u := fa_d.normalized()
		var f_par := e_dir * e_dir.dot(f_u)
		var f_perp := f_u - f_par
		# its share down after a turn psi about the upper arm: -f(psi).y = a + b cos psi + c sin psi
		var t_a := -f_par.y
		var t_b := -f_perp.y
		var t_c := -(e_dir.cross(f_perp) * tw_s).y
		var t_ct := cos(deg_to_rad(PD_TAKE_TWIST.y))
		var tw_a := 0.0
		if t_a + t_b > t_ct:
			var t_r := maxf(1e-6, sqrt(t_b * t_b + t_c * t_c))
			var t_q := (t_ct - t_a) / t_r
			tw_a = deg_to_rad(PD_TAKE_TWIST.x) if t_q <= -1.0 else atan2(t_c, t_b) + acos(minf(1.0, t_q))     # the least turn that clears it
		tw_a = clampf(tw_a, 0.0, deg_to_rad(PD_TAKE_TWIST.x)) * smoothstep(0.0, PD_TAKE_IN, tt) * (1.0 - smoothstep(0.8, 1.0, pp))
		aim_w = aim_e + fa_d.rotated(e_dir, tw_a * tw_s)
	return [aim_e, aim_w]

## the take-up's line (the shoulder -> wrist line in her chest's frame, seen from her side, as the trunk's turn: an arm
## reaching out and forward swings faster there than its line does)
static func _tk_line(w: Vector3, sh: Vector3, c: Vector3, r: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var lw := _pd_local(w, c, r, a, b) - _pd_local(sh, c, r, a, b)
	lw.x = 0.0
	return lw

static func _pd_local(p: Vector3, c: Vector3, r: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var q := p - c
	return Vector3(q.dot(r), q.dot(a), q.dot(b))

static func _pd_world(l: Vector3, c: Vector3, r: Vector3, a: Vector3, b: Vector3) -> Vector3:
	return c + r * l.x + a * l.y + b * l.z

## the arm in the water (swim r8): steps the pendulum by dt toward the drawn wrist tw and elbow te (water forces x on);
## returns the wrist, the elbow and the solver's pole
func _arm_pendulum(side: float, sh: Vector3, tw: Vector3, te: Vector3, pole: Vector3, k_tone: float, on: float, dt: float,
		t_now: float, chest: Vector3, pelvis: Vector3, b_right: Vector3, b_belly: Vector3, water: Vector3, v0: Vector3, aim_cut := false,
		rest_w := Vector3.ZERO, rest_e := Vector3.ZERO, k_rest := 0.0) -> Dictionary:
	var a_len := upper_arm_len
	var b_len := forearm_len
	var st = _pd.get(side)
	# (J71, model-agnostic) the tones are stiffnesses on the elbow's and the wrist's place (1/s2 per m), authored on
	# Thalassa's arm; her weight and the flow push a point by m/s2 whatever the arm's length, so on a shorter arm the same
	# tone lets the same push turn the arm further (the hover's upper arm sagged 0.1 deg more, the take-up's arm lay 0.3
	# deg further back in the stream). A tone holds an ANGLE: per metre it goes by Thalassa's arm over this one
	# (J71 hover raise_lo 34.93 -> 34.98 at 20 Hz, st_front_45 33.9 -> 34.1 / 34.4 -> 34.8; 1 on Thalassa's arm)
	k_tone /= arm_k; k_rest /= arm_k
	if st == null or absf(t_now - (st.t as float) - dt) > dt * 0.5 + 1e-4 or sh.distance_to(st.sh) > maxf(0.5, 9.0 * dt):
		st = {"e": te, "w": tw, "ev": v0, "wv": v0, "sh": sh, "tw": tw, "te": te, "t": t_now - dt, "born": t_now}
	var sh0: Vector3 = st.sh
	var tw0: Vector3 = tw if aim_cut else st.tw
	var te0: Vector3 = te if aim_cut else st.te
	# (motion10 r2 elbow) ROOT (2) of the elbows going straight as her take-up begins: a cut aim has no speed to feed
	# forward, and none was taken as NONE IN THE WORLD: the tone's damping (2 sqrt(k): 24 /s at the take-up's tone) braked
	# the arm against the water for that tick while she carried on (0.8 m/s: the wrist 3.5 cm behind its aim after one 20
	# Hz tick, 0.3 cm at 120 Hz). A cut aim keeps her shoulder's speed: it is hers
	if aim_cut and not thalassa_exact and not take_stale_fault:
		tw0 = tw - (sh - sh0) - (st.get("gw", Vector3.ZERO) as Vector3) * dt; te0 = te - (sh - sh0) - (st.get("ge", Vector3.ZERO) as Vector3) * dt     # (and the arm's own way: PO_GOES)
	var vsh := (sh - sh0) / dt
	var vtw := (tw - tw0) / dt
	var vte := (te - te0) / dt
	var e: Vector3 = st.e
	var w: Vector3 = st.w
	var ev: Vector3 = st.ev
	var wv: Vector3 = st.wv
	if on <= 0.0:
		# not in open water (or busy): the drawn arm; the state follows it, to start from it
		e = te; w = tw; ev = vte; wv = vtw
	else:
		var n := maxi(1, ceili(dt / PD_SUB - 1e-6))
		var h := dt / n
		var c_rel := chest - sh
		var p_rel := pelvis - sh
		var pl_rel := pole - sh
		var c_t := 2.0 * sqrt(k_tone)
		var t_dn := (p_rel - c_rel).normalized()     # (swim r10) the trunk's line, down (the upper arm's lift is off it)
		# ROOT (drawn checks D3: B21 tight turns, the right hand reversed 10 times in 0.5 s at 20 and at 60 Hz, the elbow's
		# bend 13 -> 18 -> 15 -> 19 deg tick to tick): the sub-steps carried the shoulder along the frame (s_j) but took the
		# TRUNK the arm is kept out of (_pd_torso) as it stands at the frame's end. Turning 1.5 rad/s the hip's flank
		# swings 1-3 cm a frame under a trailing wrist: the whole of it came in the frame's first sub-step, and a
		# penetration taken out in one sub-step is a speed (3 cm in 1/240 s: 7 m/s). The wrist was thrown off the hip, came
		# back on her tone 0.1 s later and was thrown again: a limit cycle at any tick rate. The trunk turns through the
		# frame with the shoulder (its frame from the last step's to this one's, sub-step by sub-step).
		var c_rel0: Vector3 = st.get("cr", c_rel)
		var p_rel0: Vector3 = st.get("pr", p_rel)
		var br0: Vector3 = st.get("br", b_right)
		var bb0: Vector3 = st.get("bb", b_belly)
		var d_min := sqrt(a_len * a_len + b_len * b_len - 2.0 * a_len * b_len * cos(PI - deg_to_rad(138.0)))
		for j in n:
			var f := float(j + 1) / n
			var s_j := sh0.lerp(sh, f)
			var cr_j := c_rel0.lerp(c_rel, f)
			var pr_j := p_rel0.lerp(p_rel, f)
			var br_j := br0.lerp(b_right, f).normalized()
			var bb_j := bb0.lerp(b_belly, f).normalized()
			var ua := (e - s_j).normalized()
			var fa := (w - e).normalized()
			# the flow across each segment (its middle's speed through the water)
			var vu := (vsh + ev) * 0.5 - water
			var vu_ax := ua * vu.dot(ua)
			var vu_c := vu - vu_ax
			var vf := (ev + wv) * 0.5 - water
			var vf_ax := fa * vf.dot(fa)
			var vf_c := vf - vf_ax
			var df := -PD_DRAG.y * vf_c.length() * vf_c - PD_DRAG.z * vf_ax.length() * vf_ax
			var vw := wv - water
			var ae := -PD_DRAG.x * vu_c.length() * vu_c - PD_DRAG.z * vu_ax.length() * vu_ax + df * 0.3
			var aw := df * 0.7 - PD_HAND * vw.length() * vw
			ae.y -= PD_WEIGHT
			aw.y -= PD_WEIGHT
			ae -= (ev - vsh) * PD_DAMP
			aw -= (wv - vsh) * PD_DAMP
			# a relaxed elbow's give toward its bend
			# (swim r10; critique r9 fault 1: "the elbow bends before the upper arm has floated forward: the bend is right
			# for the float and wrong for the trail") ROOT: the relaxed elbow's bend was the float's at any lift of the
			# upper arm, so let go along her flank (in the stream, as she slowed, as her take-up began) it bent the elbow
			# 50-66 deg with the hand at the hip. Its bend goes with the upper arm's lift off the trunk's line now: hanging
			# along the flank it is soft (PD_ELBOW_LOW: the arm trails), lifted PD_ELBOW_UP.y (the hand past the hip line)
			# it is the float's (PD_ELBOW.x)
			var lift := acos(clampf(ua.dot(t_dn), -1.0, 1.0))
			var d_rest := sqrt(a_len * a_len + b_len * b_len + 2.0 * a_len * b_len * cos(lerpf(PD_ELBOW_LOW, _pd_elbow_rest, smoothstep(PD_ELBOW_UP.x, PD_ELBOW_UP.y, lift))))
			var dsw := w - s_j
			var dl := maxf(1e-4, dsw.length())
			var u := dsw / dl
			aw += u * (PD_ELBOW.y / arm_k * (d_rest - dl))     # (a give per metre of reach: on this arm's lengths, as the tones above)
			# the upper arm turns its elbow toward the drawn pose's side
			var eo := (e - s_j) - u * (e - s_j).dot(u)
			var po := pl_rel - u * pl_rel.dot(u)
			if po.length() > 1e-4 and eo.length() > 1e-4:
				ae += (po.normalized() * eo.length() - eo) * PD_SWIVEL
			# (swim r9) the relaxed arm's pull toward the neutral body posture (in the chest's frame, which carries it)
			if k_rest > 0.0:
				ae += (rest_e - e) * k_rest
				aw += (rest_w - w) * k_rest
			ae *= on
			aw *= on
			# the muscles' tone toward the drawn pose (its speed fed forward)
			ae += (te0.lerp(te, f) - e) * k_tone + (vte - ev) * c_t
			aw += (tw0.lerp(tw, f) - w) * k_tone + (vtw - wv) * c_t
			ev += ae * h
			wv += aw * h
			var ep := e + ev * h
			var wp := w + wv * h
			for _it in 3:
				ep = s_j + (ep - s_j).normalized() * a_len
				var fw := wp - ep
				var corr := fw * (1.0 - b_len / maxf(1e-5, fw.length()))
				ep += corr * 0.35
				wp -= corr * 0.65
				var q := wp - s_j
				if q.length() < d_min: wp = s_j + q.normalized() * d_min
				ep = ep.lerp(_pd_torso(ep, s_j + cr_j, s_j + pr_j, br_j, bb_j, side), on)
				wp = wp.lerp(_pd_torso(wp, s_j + cr_j, s_j + pr_j, br_j, bb_j, side), on)
			ep = s_j + (ep - s_j).normalized() * a_len
			ev = (ep - e) / h
			wv = (wp - w) / h
			e = ep
			w = wp
	st.e = e; st.w = w; st.ev = ev; st.wv = wv; st.sh = sh; st.tw = tw; st.te = te; st.t = t_now
	st.cr = chest - sh; st.pr = pelvis - sh; st.br = b_right; st.bb = b_belly
	_pd[side] = st
	# the solver's pole from the elbow (the drawn pose's while the arm is all but straight)
	var u2 := (w - sh).normalized()
	var off := (e - sh) - u2 * (e - sh).dot(u2)
	var pole_out := pole
	# (r3 flow, T5) an arm she carries clear of the sand that the stream all but straightens keeps the elbow's side it had
	# (the drawn pole there is the hover's or the trail's, swinging across as the arm sweeps: the bend flipped)
	if _pd_carry > 0.0 and st.has("pk"): pole_out = pole.lerp(sh + (st.pk as Vector3), _pd_carry)
	# ROOT (drawn checks D2: B44 at 60 Hz, the right upper arm's and forearm's frames turned 115-120 deg in one tick at
	# 8.23 s, the hand's roll with them): as the stream straightened the arm (the elbow under 4 cm off the shoulder-wrist
	# line) the pole went from the pendulum's own elbow side to the drawn pose's along a straight line between the two
	# POINTS. With the drawn pole on the other side of the arm that line runs through the arm itself: the pole's side
	# shrank to nothing and came out opposite, and the bend plane (every arm bone's frame about its own line) flipped in
	# a tick. The elbow's side is a DIRECTION about the shoulder-wrist line, carried from the last frame: the pendulum's
	# own elbow sets it by how far that elbow stands off the line, and for the rest it TURNS about the line toward the
	# drawn pole's side at most PD_POLE_TURN (round the arm, never through it; the way round once begun is kept).
	var pd_d := pole_out - sh
	pd_d -= u2 * pd_d.dot(u2)
	var pw := smoothstep(0.01, 0.04, off.length())
	var dir0: Vector3 = st.get("pdir", Vector3.ZERO)
	dir0 -= u2 * dir0.dot(u2)
	if on <= 0.0 or dir0.length() < 1e-4 or thalassa_exact:     # (no side carried yet: as it was)
		if off.length() > 1e-5: pole_out = pole_out.lerp(e + off.normalized() * 0.30, pw)
		var d_new := pole_out - sh
		d_new -= u2 * d_new.dot(u2)
		st.pdir = d_new.normalized() if d_new.length() > 1e-4 else Vector3.ZERO
		st.pa = 0.0
	else:
		dir0 = dir0.normalized()
		var a_p := 0.0     # rad about the arm's line from the carried side to the pendulum's elbow, and to the drawn pole's side
		if off.length() > 1e-5: a_p = atan2(dir0.cross(off).dot(u2), dir0.dot(off))
		var a_d := 0.0
		if pd_d.length() > 1e-4:
			a_d = atan2(dir0.cross(pd_d).dot(u2), dir0.dot(pd_d))
			a_d += TAU * roundf((float(st.get("pa", 0.0)) - a_d) / TAU)     # (the way round it was already turning)
		var a_step := clampf(a_d, -PD_POLE_TURN * dt, PD_POLE_TURN * dt)
		st.pa = a_d - a_step
		# (and the pendulum's elbow is a free point on two rods: stretched straight it passes THROUGH the shoulder-wrist line
		# and bends out the far side, 6600-7800 deg/s about the arm at 2-4 cm off it, B44 8.2 s. A person's elbow is a hinge
		# and comes round by the upper arm turning about its own line: followed at PD_ELBOW_TURN at most)
		a_p = clampf(a_p, -PD_ELBOW_TURN * dt, PD_ELBOW_TURN * dt)
		var dir1 := dir0.rotated(u2, a_p * pw + a_step * (1.0 - pw))
		st.pdir = dir1
		pole_out = e + dir1 * 0.30
	st.pk = pole_out - sh
	return {"w": w, "e": e, "pole": pole_out}

## (swim r8) a point of the arm pushed out of the trunk (an elliptic section from the chest to the hips, on to the thighs' top)
func _pd_torso(p: Vector3, chest: Vector3, pelvis: Vector3, b_right: Vector3, b_belly: Vector3, side: float) -> Vector3:
	var ax := pelvis - chest
	var l := ax.length()
	if l < 1e-4: return p
	var u := ax / l
	var t := (p - chest).dot(u) / l
	if t < -0.1: return p
	var q := p - (chest + u * (l * clampf(t, 0.0, 1.4)))
	var x := q.dot(b_right)
	var z := q.dot(b_belly)
	var a := lerpf(PD_TORSO.x, PD_TORSO.y, clampf(t, 0.0, 1.0)) + PD_TORSO.w
	var b := PD_TORSO.z + PD_TORSO.w
	var r := sqrt((x / a) * (x / a) + (z / b) * (z / b))
	if r >= 1.0: return p
	if r < 1e-3: return p + b_right * (side * a - x)
	return p + b_right * (x / r - x) + b_belly * (z / r - z)
# ---- (swim r8) the arm in the water (END)

# ============================================================== swim flow (END)

# ============================================================== swim wave4 (motion hybrid lever 4d, swim round 4, BEGIN)
## ROOT of the stop-go and the see-saw (critique of round 3, plans/girl_body/motion_hybrid/lever4c/critique_r3.md):
## rounds 2 and 3 drew the kick as a POSE CURVE replayed on the motor's packets, each joint a few frames late. Between
## packets nothing moved (the swell stand-in hid it below what the eye sees), and lags of 0.02-0.16 of a wave with the
## pelvis five times the chest made the trunk rock about the pelvis. This block replaces the packets' drawing (lever
## 4b "swim abzu" lags, lever 4c "swim flow" SF_Y / SF_LAG / the swell). Off when thalassa_exact; lines elsewhere are
## marked "(swim wave4)".
##  (swim r5: the wave no longer runs at one speed, s / lambda: each point has its own lag, SW_LAG / SW_LAG_KNEE /
##  the motor's KICK_FOOT_LAG, short through the stiff trunk and long down the legs; and its rise is slower than
##  its fall, SW_WARP. The lines below describe round 4.)
##  - ONE travelling wave, y(s, t) = Y(s) x amp x sin(TAU (ph - s / lambda)): the displacement toward her back of the
##    point s metres down the body from the neck, on the motor's kick oscillator (m02: ph, amp; continuous, it never
##    holds). Y grows from the neck to the ankles (SW_Y); every point is s / lambda of a cycle later than the neck, so
##    the crest runs head to toe (ankle KICK_FOOT_LAG = 0.57 of a cycle behind the neck; lambda about 2 m, 1.3 body
##    lengths with the feet pointed).
##  - trunk: the neck, chest, waist and pelvis are placed on the wave (the chain keeps its lengths).
##  - legs: the knee and the ankle are points on the same wave; the thigh's and the shin's angles follow from them.
##    The knee is a one-way hinge: where the wave would bend it backward the leg stays straight (the up-kick is a
##    straight leg from the hip, the down-kick leads with the knee).
##  - a flutter is the same wave with the right leg a little behind (SF_SPLIT), each leg about the pelvis' own wave.
##  - thrust is the motor's, from the same wave (the feet's sweep): the pose does not follow a thrust event.
##  - the hover is a relaxed tread on the scull's clock (kick_phase, ~0.35 Hz): the hands scull a slow figure of
##    eight, elbows bent, the legs kick slowly in turn from the knee, the trunk upright (SW_HOVER_*).
# (swim r5) ROOT of the trunk rocking about the waist (critique r4; in the world the shoulder-hip line pitched 12.6 deg
# a kick): the wave ran at ONE speed down the whole body (lambda 2.02 m) and grew fourfold from the chest to the
# pelvis (13 -> 50 mm), so the pelvis rode 0.17 of a cycle behind the chest at four times its size: 7.5 cm of rise
# between shoulders and hips, a see-saw of the trunk about the neck it hangs from. A trunk is stiff: a bending wave
# runs fast through it (small lags) and it bends little; the wave slows and grows in the legs, which are what the
# hips drive. So the trunk's sizes are small and its lags short (SW_LAG), and the legs take up the rest of the
# feet's lag (KICK_FOOT_LAG): shoulder-hip pitch under 5 deg, the thigh swinging from the hip.
# (swim r6; critique r5 section 6: the bend given back, "sitting low in the back (lumbar and pelvis), not at the
# chest") round 6 began with half the bend at the chest (3.9 of 7.0 deg between the rib cage and the mid-back): the
# neck's anchor led the oscillator by 0.17 of a cycle, so the rib cage swung against a mid-back that hardly turned.
# It leads by 0.12 now (the rib cage nearer in line with the mid-back) and the pelvis swings wider (22 -> 25 mm; a
# boost's waist 19.8 -> 21.5 and pelvis 25 -> 27): 62 % of the cruise's bend and 68 % of a boost's below the mid-back
# (J71 trunk_bend_low_share), the head still within 2 cm and the chest 0.08 of a cycle behind it.
const SW_Y := [0.0099, 0.0112, 0.0096, 0.0250]          # m each way at a full cruise kick: neck, chest, waist, pelvis
const SW_Y_BOOST := [0.0068, 0.0077, 0.0215, 0.0270]    # the same in a boost
var _sw_y := [0.006, 0.011, 0.015, 0.020]           # the sizes now (between the two, by the sprint)
const SW_LAG := [-0.120, 0.102, 0.134, 0.276]            # cycles behind the oscillator: neck, chest, waist, pelvis (the legs run on to the motor's KICK_FOOT_LAG at the ankle; the neck's anchor leads by what the head joint trails it through the neck's springs)
const SW_Y_LEG := Vector2(0.100, 0.135)             # m each way: knee, ankle
const SW_Y_LEG_BOOST := Vector2(0.114, 0.156)       # (swim r7; critique r6 fault 6: "the boost is quicker, not bigger", its ankle sweep 26 cm against the cruise's 29) the same in a boost: the legs kick bigger, the trunk no more (SW_Y_BOOST)
var _sw_y_leg := SW_Y_LEG                           # the sizes now (between the two, by the sprint)
const SW_SAG_KNEE := SC_KNEE_MIN + 0.5 * SA_KNEE_EPS - 0.05     # rad: (swim r8) the wave's rest knee past the motor's kicking line (m02 LEG_KICK.y): let go, the motor's knee shows past it
const SW_PO_DOL_S := 0.83                          # (swim r10) s: pushing off, the legs' share of the wave comes in over this (m02: her hips drive them into her line, LAUNCH_HIP_S, and her first downbeat starts at LAUNCH_SWEEP_AT + LAUNCH_PUSH)
const SW_PO_WHIP := 0.70                            # (swim r9) pushing off, this share of the knee's whip leaves her first beats (they come from the hip)
const SW_RUN_OUT := 0.03                            # s: the size of a kick she no longer wants goes over this
var _sw_size := 0.0                                # the wave's size of the last tick
const SW_LETGO_WHIP := 0.70                         # (swim r8) let go, this share of the knee's whip leaves the kick that runs down (the stream holds the shin)
const SW_SHIN_LINE := 0.03                          # rad: (swim r9 finish) let go, the after-kick lifts her relaxed shin at most to this far under her travel's line (the stream holds it)
const BR_REST_CHEST := 0.0060                      # m: (r7 ceiling, J98) resting in her trim, her chest rises this far over her hips at a full resting inhale (the full lungs' lift against her hips: ~1 deg of the trunk)
const BR_REST_LEG := Vector3(0.030, 0.025, 0.060)   # rad: and each thigh sinks this far (x free in the hover, z resting on her palms, where her hips sink off her chest and the legs come with them), each knee gives this far (y) at a full inhale, through its own give (BR_LEG_T)
const BR_REST_FREE := 0.3                          # of that lift free in the hover (her sculling hands hold her chest there: J71's rest wrists stay within 0.15 m under her trunk's line)
const BR_LEG_T := Vector2(0.45, 0.20)              # s: the left leg's give to the breath, and the lag the right leg's answer to its change is taken against (first order)
const BR_LEG_HP := 3.0                             # the right leg's answer to the breath's change, over its lag
var _br_lp := Vector2.ZERO
const BR_REST_V := Vector2(0.15, 0.45)             # m/s: resting is slower than x, none from y
var _br_rest := 0.0
var _sw_wave_w := 0.0                              # 0..1: the share of a full cruise kick's wave in her trunk now (the breath's bend gives way to it, _breath_body)
var _br_pw := 0.0
var _br_leg := {-1.0: 0.0, 1.0: 0.0}
const SW_SAG_W := 48.0                              # rad/s: (motion10 r2) how fast the chain's sag shows as her tone lets go (critically damped: there in 0.1 s. The flow has her let-go legs at once, the stream's hold on the shin at SW_LAY_RATE; at her tone's own 16 the cruise's upbeat stood on over her knees, J71 st_shin_max +0.1 / +0.2)
const SW_LETGO_W := 16.0                            # rad/s: (swim r9 finish) how fast her legs' tone lets go of the kicking line as she stops kicking (critically damped, exact at any step: m02's hold falls in one tick)
const SW_LAY_RATE := 3.5                            # rad/s: how fast the stream lays a let-go shin, thick trousers and boot into its line (1.4 m/s at her boot; a sprint kick swings it faster)
var _sw_lay := 0.0                                  # 0..1: the hold on her let-go shin, her tone's or the stream's, as far as there is a stream
var _sw_press := {-1.0: 0.0, 1.0: 0.0}               # rad: how far the stream has pressed each let-go shin down
var _sw_letgo := Vector2(-1.0, 0.0)                 # (swim r9 finish) her legs let go of the kicking line (1) or held in it (0), and its rate (x < 0: not yet taken)
var _sw_sag := Vector2(-1.0, 0.0)                   # (motion10 r2) how far her tone has let go of her legs for the chain's sag to show (0 held .. 1), and its rate (x < 0: not yet taken)
const SW_LEG_LINE := 0.060                          # rad: the legs' mean line off the body axis, toward her back (the glide's line: no pike)
const SW_WARP := Vector2(0.30, 0.55)                 # (swim r5) the up-kick's slowing (m02 kick_warp): the trunk, the legs (the motor's KICK_UP_SLOW: its thrust is the feet's)
const SW_BOOST_KNEE := 0.6                          # (swim r7; critique r6 fault 6: the knee stayed near 25 deg at a boost's down-beat, "fluttering faster, not kicking harder") a boost kicks harder: its knee gives (1 + this) x the wave's bend (35 deg and more at the down-beat)
const SW_LAG_KNEE := 0.42                           # cycles behind the oscillator: the knee (nearer the ankle's lag than its place down the leg: the thigh leads from the hip, the knee gives late and little)
const SW_HAND_LAG := 0.0                           # cycles: the trailing hands ride the wave this much later than the hips (swim r5: none drawn; the arm's own spring trails them 0.13-0.17 of a cycle)
const SW_HAND_Y := 0.070                            # m each way: the trailing hand's own swing on the wave (swim r5: it rode the hips' x 1.15, and showed only against them)
const SW_ARM_STREAM := 1.0                          # 1/s2 per (m/s)2: (swim r9 finish) held back in the stream, the water past the trailing arm holds its hand on the stream's line by her speed squared (a flag: the drag of a hand swung off that line; ~6 for a forearm and hand broadside, so a light hold): 28 1/s2 more at a boost's 5.3 m/s, 10 at a cruise's 3.1. The boost's wrists trail the pelvis 0.15 of a cycle and the cruise's 0.12-0.13 (J71 w_wrist_lag_cycle 0.1-0.2), and travel 5.8-7.7 cm a kick (w_wrist_pp 5 cm or more)
const SW_ARM_SUB := 1.0 / 240.0                     # s: (swim r9 finish) held back in the stream, the arm's spring is stepped no longer than this, the same at every tick rate (as the fin's spring is)
# (swim r5; critique r4: "hover reads as standing at attention, marking time") the hover is a floating, sat-back scull:
# the trunk reclined (SA_HOVER_PITCH), the thighs forward of it and the knees soft (a seat in the water), the hands
# out to the sides sculling, the knees giving a little in turn, the whole body rising and sinking with the breath.
# (swim r7; critique r6 fault 2: "the hover and the end float read as standing": trunk reclined 11 deg, hips 19, knees
# 38, hands at the front of the hips) the float is microgravity's neutral body posture: the trunk plumb to a little
# forward (the motor's float, m02 ATT_FLOAT_LEAN), hips and knees clearly bent, the arms raised forward and out.
const SW_SCULL_POLE := Vector2(0.045, 0.03)          # m: (swim r9) the scull is the upper arm's swing in and out: the elbow's pole swings this far each way with the hand's sweep, and the right one sits this much further out than the left (the two upper arms' mean difference: swim r9 finish 0.04 -> 0.05, it carries the asymmetry now, SW_HOVER_ASYM)
const SW_HOVER_ASYM := 0.005                         # m: (swim r9; critique r8 fault 2: "mean difference 8 deg or more") the right hand's scull sits this much further out than the left's, the left this much further in (no mirror). (swim r9 finish: 0.035 -> 0.005, ROOT of w_front_hi 0.364 and the end float's w_out_hi 0.252 at 20 Hz: the asymmetry was in the HANDS' places, so the left hand's scull swept in until it lay 4 cm outside its shoulder, straight ahead of it, where the hand is as far in front of the chest as the arm reaches (36.4 cm; the shoulder sits 5.4 cm before the chest), and the right one's swept out to 25 cm past its shoulder. The two arms differ by their ELBOWS now (SW_SCULL_POLE.y: the upper arms 13 deg apart in azimuth, 10.5 before) and by the scull's clock (SW_SCULL_SPLIT), and both hands' sweeps stay inside the posture's bearings: 27-35 cm in front, 24.8 cm out at most)
const SW_SCULL_SPLIT := 1.57                         # rad: (swim r9; critique r8 fault 2: "left/right scull correlation 0.5 or less, or a phase offset of 60 deg or more") each hand this far off the scull's clock, the two 109 deg apart (round 8: 0.22, 25 deg, a mirror; swim r9 0.80, 92 deg, measured 0.44 and 72 deg in the hover: with the hands' places mirrored now (SW_HOVER_ASYM) the slow sway they share measured 0.56 and 44 deg at 0.80)
const SW_HOVER_ARM := PD_REST                         # (swim r9) the scull's mid place is the relaxed arm's (the neutral body posture, PD_REST); round 8 (0.468, -0.013, 0.177) held the hands out at the sides, 28-36 cm outside the shoulders and 11-26 cm in front of the chest, a posed spread
# (swim r8's SW_HOVER_ARM, (0.468, -0.013, 0.177): the hands out at the sides with the relaxed share of _soft_arms, elbows 75 deg, wrists 27 cm over the hip joints; round 7 (0.470, -0.200, 0.200) held them at the waist, round 6 (0.455, -0.240, 0.000) at the front of the hips)
const SW_HOVER_SCULL := Vector3(0.065, 0.015, 0.015)   # (swim r9: 0.070 in round 8; the low tone and the water round the sweep off, and the hands' mean difference asked is 8 deg; its reach 0.025 -> 0.015. Swim r9 finish 0.066 -> 0.057: the sweep's bearings, see SW_HOVER_ASYM; each wrist still sculls a 12 cm path at 0.43 Hz, J71 GATED_TREAD)
const SW_HOVER_SWEEP := Vector2(1.0, 0.0)          # the sweep's way in the chest's level plane (out, forward): round the shoulder, level, through the hand's mid place. The scull and the hands' drifts move the hand ROUND the shoulder (their part toward or away from it is taken out), so the scull is the shoulder's swing and the elbow holds its bend (swim r8). (swim r9: in front of the chest the sweep is in and out, a little back on the way out; round 8's (0.39, -0.92) was for the hand out at the side)
const SW_SCULL_GROW_S := 1.2                         # s: taking up the float's scull (let go, as her trunk rises: PD_SCULL) she reaches into its mid place and the sweep grows over this; let go, it fades over a quarter of it (swim r8; critique r7 check 1: the hands 30 deg in front of the trunk line by trunk 45 deg; a full sweep from the take-up's first moment carried one hand back behind it, 23 deg)
const SW_HOVER_KNEE := Vector2(0.80, 0.98)          # rad: the floating knee, from .. to (the two legs in turn, 5 deg each way about 51: swim r7, the neutral body posture; round 6 0.60-0.80, about 40, read as standing under a trunk reclined 11 deg; round 5 0.95-1.13 under a reclined trunk read as seated)
const SW_HOVER_LEG := 0.050                         # m: the floating ankle's swing forward and back under her
const SW_HOVER_SEAT := 0.205                        # m: the floating ankle lies this far to her belly's side of the hip: with that knee the thigh ~45 deg forward of the trunk's line (swim r7; critique r6 check 2: hips 35 deg or more; round 6 -0.010, the thigh 18 deg forward, read as standing)
const SW_BREATH_RISE := 0.020                       # m/s per unit of breath: hovering, full lungs lift her and empty ones let her sink (the rate; about +-1.5 cm)
const SW_TUCK := Vector2(0.020, 0.020)                # m: the push-off's gather (m02 launch_tuck) draws the ankle in toward the hip by this, and to her belly's side by this (swim r7: the float is already gathered, the neutral body posture; round 6 (0.055, 0.045) on top of it bent the knees past 60)
var _sf_arm_tgt := {}                               # per side: last step's hand target (the scull's feed-forward)
var _sw_rise := 0.0                                 # m: the breath's rise (hover)

## cycles the point 'sm' metres down the body from the neck trails the neck
func _sw_lag(sm: float) -> float:
	for i in range(1, 4):
		if sm <= sw_s[i]: return lerpf(SW_LAG[i - 1], SW_LAG[i], (sm - sw_s[i - 1]) / (sw_s[i] - sw_s[i - 1]))
	return SW_LAG[3]

## a leg's thigh and shin angle off the body axis (+ toward her back), 'back_s' seconds before the motor's now: the
## knee and the ankle on the travelling wave, about the leg's own share of the pelvis' wave ('g' the wave's gain here,
## 'split' rad the leg trails, 'knee_g' the knee's give)
func _sw_leg(s, back_s: float, split: float, g: float, th_bias: float, knee_g: float) -> Vector2:
	var yp: float = _sw_y[3] * g * s.kick_wave(SW_LAG[3], back_s, split, SW_WARP.x)
	var yk: float = _sw_y_leg.x * g * s.kick_wave(SW_LAG_KNEE, back_s, split, SW_WARP.y)
	var ya: float = _sw_y_leg.y * g * s.kick_wave(float(s.KICK_FOOT_LAG), back_s, split, SW_WARP.y)
	# (touch fix, model-agnostic) ROOT of B20 J20 "sprint: knee bends 51 deg" at 30 / 60 / 120 Hz (50 at most; main 49):
	# the wave's sizes go by this body's trunk and leg (trunk_k, leg_k: the places' metres), but the two angles were then
	# read off them over this body's thigh and shin, whose shares of the leg are not Thalassa's (thigh 0.373 of 0.706,
	# hers 0.345 of 0.680; the pelvis' size by 0.958, the knee's by 1.038): the shin's swing against the thigh came out
	# 4 % large. The angles are the authored ones: the sizes as authored over Thalassa's thigh and shin (as the spine's
	# links in update_swim). The identity on her lengths. Sprint knee 50-51 -> 48-49 deg at 20-120 Hz
	var th := asin(clampf((yk / leg_k - yp / trunk_k) / THIGH_T, -0.7, 0.7))
	var d: float = (asin(clampf((ya - yk) / leg_k / SHIN_T, -0.8, 0.8)) - th) * SA_KNEE_GAIN * knee_g
	# the knee meets straight softly (over SA_KNEE_EPS); its rest is SC_KNEE_MIN + half of that
	return Vector2(th_bias + th, th_bias + th + SC_KNEE_MIN + 0.5 * (d + sqrt(d * d + SA_KNEE_EPS * SA_KNEE_EPS)))
# ============================================================== swim wave4 (END)

# ============================================================== (rethink L3) the legs meet the sand by contact BEGIN
## Gary 11 Dec: contact with the seabed is SENSED, not scripted. The swimming leg stays whatever the swim, the trim or
## the sand fold drew; this is only the sand under it, the last thing before the leg is drawn. If the knee, the shin,
## the ankle or the foot's plate would go into the sand, the sand stops it: the thigh turns about the hip until the knee's
## flesh rests on the sand, the shin about the knee until the lowest of the ankle, the shin and the plate does, and BM.leg
## lays the knee there (opts.kneeAt). The sand gives SAND_GIVE (soft, never a hard edge). A point resting on the sand
## holds its place on it (no slide) until the leg's own pose lifts it off, or the body has drawn the leg SAND_STICK from
## where it rests; its push changes at most SAND_PUSH_V, and its rate at most SAND_PUSH_A (no snap, no pop). No timers, no states of the motor, no pose.
const SAND_KNEE_R := 0.038     # m: the knee's flesh (the mannequin's)
const SAND_SHIN_R := 0.034     # m: the shin's, at its middle
const SAND_ANKLE_R := 0.030    # m: the ankle's
const SAND_GIVE := 0.004       # m: the sand's give: a point pressed in comes to rest at most this far in
const SAND_TOUCH := 0.003      # m: over the sand by less than this, a point rests on it (and is held there)
const SAND_STICK := 0.04       # m: the body's pull on a resting knee (where the sand alone would put it, from where it rests) before it lets go
const SAND_PUSH_V := 0.4      # m/s: the sand's push on a joint changes at most this fast (taken, let go) ...
const SAND_PUSH_A := 3.0      # m/s2: ... and its rate at most this fast (no one-tick step in the leg's speed)
const SAND_PUSH_T := 0.08     # s: the push follows what the sand asks within about this
const SAND_FOOT_TURN := 0.1   # m/s: a held foot's place moves under it as it turns, to keep the point that rests in place
var sand_contact := true       # (probe) off: the legs as before lever 3
var sand_fold := true          # (probe, BS_NOFOLD) off: no sand fold (the swimming leg's trim fold away from the sand), the contact alone
var _sand := {}                # per side: {"pk": the knee's pin on the sand (Vector2 xz) or null, "pa": the ankle's, "ok": knee push, "oa": ankle push}

## the soft stop: 'y' wanting to be at or over 'lim' comes to rest at most SAND_GIVE under it
static func _sand_soft(y: float, lim: float) -> float:
	if y >= lim: return y
	return lim - SAND_GIVE * (1.0 - exp(-(lim - y) / SAND_GIVE))

## how far over the ankle the shin's middle, the ankle's flesh and the foot's plate must be kept: the most, over the leg's
## points, of (its flesh) + (ankle's height over it), in the pose 'solved' is drawn in (the sand rests the lowest of them)
func _sand_foot_need(solved: Dictionary) -> float:
	var a: Vector3 = solved.ik.eff
	var k: Vector3 = solved.ik.mid
	var need := maxf(SAND_ANKLE_R, SAND_SHIN_R + a.y - k.lerp(a, 0.5).y)
	for e in sole_pts: need = maxf(need, a.y - ((solved.finMat as Transform3D) * e).y)
	return need

## the joint wanted at 'q' (at 'r_len' from its parent joint 'from') kept at or over 'lim' (softly, _sand_soft): it swings
## about 'from' on its own side ('fb' when it lies straight under it) until it rests there
static func _sand_place(from: Vector3, q: Vector3, lim: float, r_len: float, fb: Vector3) -> Vector3:
	var y := _sand_soft(q.y, lim)
	if y <= q.y + 1e-6: return q
	var dy := clampf(from.y - y, -r_len, r_len)
	var h := sqrt(maxf(0.0, r_len * r_len - dy * dy))
	var hz := Vector2(q.x - from.x, q.z - from.z)
	var dir := hz / hz.length() if hz.length() > 0.02 * r_len else Vector2(fb.x, fb.z).normalized()
	return Vector3(from.x + dir.x * h, from.y - dy, from.z + dir.y * h)

## the joint at 'from' + r_len, its ground place held at 'pin' (xz): the lower of the two places, or null out of reach
static func _sand_pinned(from: Vector3, pin: Vector2, r_len: float):
	var d := Vector2(pin.x - from.x, pin.y - from.z).length()
	if d >= r_len * 0.995: return null
	return Vector3(pin.x, from.y - sqrt(r_len * r_len - d * d), pin.y)

static func _sand_horiz(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _sand_contact(side: float, hip: Vector3, solved: Dictionary, get_floor, spine_dir: Vector3, body_belly: Vector3, opts: Dictionary, dt: float) -> Dictionary:
	var st: Dictionary = _sand.get(side, {"pk": null, "pa": null, "ok": Vector3.ZERO, "oa": Vector3.ZERO})
	_sand[side] = st
	var k0: Vector3 = solved.ik.mid
	var a0: Vector3 = solved.ik.eff
	var lt := thigh_len
	var ls := (a0 - k0).length()
	var fk: float = get_floor.call(k0.x, k0.z)
	var fa: float = get_floor.call(a0.x, a0.z)
	var need_a := _sand_foot_need(solved)
	var gap_k: float = k0.y - SAND_KNEE_R - fk if is_finite(fk) else INF
	var gap_a: float = a0.y - need_a - fa if is_finite(fa) else INF
	var idle: bool = st.pk == null and st.pa == null and (st.ok as Vector3).length() < 1e-4 and (st.oa as Vector3).length() < 1e-4
	if idle and gap_k > 0.02 and gap_a > 0.02: return solved
	# which way a joint swings when it lies straight under its parent: the knee toward her belly, the shin toward her feet
	var hb := _sand_horiz(body_belly); var hs := _sand_horiz(spine_dir)
	var fb_k: Vector3 = hb if hb.length() > 0.3 else hs
	var fb_a: Vector3 = -hb if hb.length() > 0.3 else hs
	# where the sand alone stops the knee and the foot (the knee swung about the hip, the shin about the knee)
	var kf := _sand_place(hip, k0, fk + SAND_KNEE_R, lt, fb_k) if is_finite(fk) else k0
	var af: Vector3 = kf + (a0 - k0)
	var faf: float = get_floor.call(af.x, af.z)
	if is_finite(faf): af = _sand_place(kf, af, faf + need_a, ls, fb_a)
	var k := kf
	var a := af
	# a foot resting on the sand stays where it rests: it is the leg's target there and the knee finds its own place (the
	# leg's IK), until her own pose lifts it or the knee would go into the sand
	if st.pa != null:
		var pa: Vector3 = st.pa
		if gap_a > SAND_TOUCH * 2.0: st.pa = null
		else:
			# out of the leg's reach (she rises or drifts off it) the straight leg draws the foot up off its place, not along the sand
			var reach := (lt + ls) * 0.985
			if (pa - hip).length() > reach: pa = hip + (pa - hip).normalized() * reach
			var kk: Vector3 = (BM.leg(hip, pa, side, spine_dir, body_belly, thigh_len, shin_len, opts).ik.mid as Vector3)
			var fkk: float = get_floor.call(kk.x, kk.z)
			if is_finite(fkk) and kk.y - SAND_KNEE_R < fkk - SAND_GIVE: st.pa = null
			else: k = kk; a = pa
	if st.pa == null:
		# a knee resting on the sand stays where it rests, on the thigh's sphere about the hip, until her own pose lifts
		# it, or the body has drawn it SAND_STICK from where it rests
		if st.pk != null and (gap_k > SAND_TOUCH * 2.0 or Vector2(kf.x - st.pk.x, kf.z - st.pk.y).length() > SAND_STICK): st.pk = null
		if st.pk != null:
			var kp = _sand_pinned(hip, st.pk, lt)
			if kp == null: st.pk = null
			else:
				k = kp
				if is_finite(fk): k = _sand_place(hip, k, get_floor.call(k.x, k.z) + SAND_KNEE_R, lt, fb_k)
				a = k + (af - kf)
				var fa2: float = get_floor.call(a.x, a.z)
				if is_finite(fa2): a = _sand_place(k, a, fa2 + need_a, ls, fb_a)
		if st.pk == null and gap_k < SAND_TOUCH: st.pk = Vector2(k.x, k.z)
		if gap_a < SAND_TOUCH:
			st.pa = a
			# the point of the foot that rests (the lowest of the ankle's flesh and the plate), in the foot's frame, and where
			st.pe = Vector3.ZERO; st.pw = a + Vector3.DOWN * SAND_ANKLE_R
			var fm: Transform3D = solved.finMat
			for e in sole_pts:
				var q: Vector3 = fm * e + (a - a0)
				if q.y < (st.pw as Vector3).y: st.pe = e; st.pw = q
	# the pushes against the leg as drawn: they change at most SAND_PUSH_V (no snap as a rest is let go or taken), and the
	# sand's own stop is laid on again after (it never lags)
	for j in ["ok", "oa"]:
		var tgt: Vector3 = (k - k0) if j == "ok" else (a - a0)
		var o: Vector3 = st[j]
		var v: Vector3 = st.get("v" + j, Vector3.ZERO)
		var want: Vector3 = ((tgt - o) / SAND_PUSH_T).limit_length(SAND_PUSH_V)
		v += (want - v).limit_length(SAND_PUSH_A * dt)
		var o_new: Vector3 = o + v * dt
		if (tgt - o).dot(tgt - o_new) <= 0.0: o_new = tgt; v = Vector3.ZERO     # (no overshoot)
		st[j] = o_new; st["v" + j] = v
	if (st.ok as Vector3).length() < 1e-4 and (st.oa as Vector3).length() < 1e-4 and (k - k0).length() < 1e-4 and (a - a0).length() < 1e-4:
		st.ok = Vector3.ZERO; st.oa = Vector3.ZERO; st.vok = Vector3.ZERO; st.voa = Vector3.ZERO
		return solved
	k = hip + (k0 + (st.ok as Vector3) - hip).normalized() * lt
	if is_finite(fk): k = _sand_place(hip, k, get_floor.call(k.x, k.z) + SAND_KNEE_R, lt, fb_k)
	a = k + (a0 + (st.oa as Vector3) - k).normalized() * ls
	if is_finite(fa): a = _sand_place(k, a, get_floor.call(a.x, a.z) + need_a, ls, fb_a)
	var o2 := opts.duplicate()
	o2.kneeAt = k; o2.kneeAtW = 1.0
	var out: Dictionary = BM.leg(hip, a, side, spine_dir, body_belly, thigh_len, shin_len, o2)
	var a2 := a
	# the foot's pitch on the new shin can lower its plate a little: once more for the foot's own need
	var need2 := _sand_foot_need(out)
	if need2 > need_a + 1e-4 and is_finite(fa): a2 = _sand_place(k, a2, get_floor.call(a2.x, a2.z) + need2, ls, fb_a)
	if (a2 - a).length() > 1e-5:
		var out2: Dictionary = BM.leg(hip, a2, side, spine_dir, body_belly, thigh_len, shin_len, opts)
		var kq: Vector3 = out2.ik.mid
		var fq: float = get_floor.call(kq.x, kq.z)
		if not is_finite(fq) or kq.y - SAND_KNEE_R >= fq - SAND_GIVE * 0.5: out = out2     # (not at the cost of the knee in the sand)
	if st.pa != null:
		# the foot turns on the new shin: the point that rests is kept where it rests (it does not slide). Its held place
		# is moved under it a little each tick, once the leg is at its rest (not while its push still eases there): no jump
		var pe: Vector3 = st.get("pe", Vector3.ZERO)
		var cw: Vector3 = (out.finMat as Transform3D) * pe if pe != Vector3.ZERO else (out.ik.eff as Vector3) + Vector3.DOWN * SAND_ANKLE_R
		var dw: Vector3 = st.get("pw", cw) - cw
		if ((out.ik.eff as Vector3) - (st.pa as Vector3)).length() < 0.025: st.pa = (st.pa as Vector3) + Vector3(dw.x, 0.0, dw.z).limit_length(SAND_FOOT_TURN * dt)
	return out
# ============================================================== (rethink L3) the legs meet the sand by contact END

## [knee, ankle]: (r3b, kept from the retired seabed settle for lever 3, the legs meeting the sand by contact) the motor's
## own leg chain on her drawn trunk: its hips' and knees' bend (m02 leg_h, leg_k: + thighs toward her belly, + shins
## toward her back) laid on her trunk's line (spine_dir, toward her feet) and her belly (body_belly) from 'hip'. The
## settle drew a chord lerped by its clock from one leg pose to another, and the legs whipped in at 2.2 m/s against a
## still pelvis (critique_settle fault 2); a leg drawn from the chain moves only as the motor's legs do, through their
## own dynamics (LEG_TONE). Hand the knee to BM.leg as opts.kneeAt (its plane through it) and the ankle as its target
func motor_leg_chain(s, hip: Vector3, spine_dir: Vector3, body_belly: Vector3) -> Array:
	var d_t: Vector3 = spine_dir * cos(s.leg_h) + body_belly * sin(s.leg_h)
	var d_s: Vector3 = spine_dir * cos(s.leg_h - s.leg_k) + body_belly * sin(s.leg_h - s.leg_k)
	var knee: Vector3 = hip + d_t * thigh_len
	return [knee, knee + d_s * shin_len]

func _update_swim_step(dt: float, s, _input, total_time: float, env: Dictionary, sense = null, on_stroke_pull = null, on_shore_footstep = null) -> Dictionary:
	_step_dt = clampf(dt, 0.0001, 0.05)
	_brain_fresh = false
	if not _spawned and not thalassa_exact:
		# FIX (stress B38): the body yaw started at Thalassa's spawn yaw 0.12 whatever way she faced, so spawning
		# facing elsewhere swung the first second's pose round through her (crossed legs, an arm in the torso)
		body_yaw = s.yaw
	_spawned = true
	var get_floor = env.get("floor_height")
	var get_normal = env.get("floor_normal")
	var query = env.get("nearest_surface")
	var bp := sin((1.0 - light_button_timer / light_button_duration) * PI) if light_button_timer > 0.0 else 0.0
	light_button_depression = smoothstep(0.15, 0.95, bp)
	impact_energy *= exp(-2.8 * dt)
	var spd: float = s.get_speed()
	var fwd_look := BM.fwd(s.yaw, s.pitch)
	var right_look := BM.right(s.yaw)
	var fwd_horiz := BM.fwd(s.yaw, 0.0)
	var inv_dt := 1.0 / dt if dt > 1e-4 else 0.0
	# (motion10 r2; B25 8.55-8.65 s: the drawn trunk 22 deg in 0.25 s as she met the water, 130 deg/s, her pitch's state
	# turning 1) ROOT: her spine's lean, her hips' sag and her arms' trail answer this acceleration as a push on her, and
	# out of the water it read her FALL as one: 15.5 m/s2 down through the whole arc (her hips 9 cm toward her belly, the
	# trunk's line 12 deg off her pitch), where a body in free fall feels none: all of her falls together. The tick the
	# water stopped her the push was gone and every lean swung back at once. What she feels is her change of speed less
	# what her weight alone gave her (m02 fall_v)
	var fall_dv := 0.0
	if not thalassa_exact and s.get("fall_v") != null:
		if is_finite(_fall_v_was) and not air_line_fault and not mode_pitch_fault: fall_dv = float(s.fall_v) - _fall_v_was
		_fall_v_was = float(s.fall_v)
	var raw_acc := Vector3(clampf((s.vel.x - prev_vel.x) * inv_dt, -12, 12), clampf((s.vel.y - prev_vel.y - fall_dv) * inv_dt, -12, 12), clampf((s.vel.z - prev_vel.z) * inv_dt, -12, 12))
	# (motion10 r2b; monkey seed 2001, 13.9 s: stepped off a ledge 2.4 m over the water, her trunk's line 700 deg/s2 as
	# she met it) ROOT: round 2 took her weight's share out of what she feels over the water, and left the motor's own
	# steering there in (it speeds her 5-7 m/s2 along her stick in the air): her hips hung 10 deg off her line against a
	# push that nothing gave her, and swung back the tick the water had her. Over the water nothing pushes on her: what
	# moves her there moves all of her alike. The push she feels is the water's, by the share of her trunk that is in it
	# (_stroke_wet, as the strokes' leans)
	raw_acc *= _stroke_wet(s)
	var acc_k := BM.expk(4.2, dt)
	if thalassa_exact or air_line_fault or mode_pitch_fault:
		smooth_accel = Vector3(lerpf(smooth_accel.x, raw_acc.x, acc_k), lerpf(smooth_accel.y, raw_acc.y, acc_k), lerpf(smooth_accel.z, raw_acc.z, acc_k))
		_acc_v = Vector3.ZERO
	else:
		# (motion10 r2; B25 8.55 s, B27, B47: the tick she met the water the drawn trunk's pitch rate stepped 90 deg/s) ROOT:
		# the push she feels was eased toward the motor's change of speed at a rate (4.2 /s), a state with no inertia: a
		# step in the force (the water's, the tick it has her: 20-30 m/s2) was a step in the SPEED of every lean that
		# answers it (her spine's, her hips', her arms'). A body's lean has mass: the same lag (2 / FELT_W = 1 / 4.2 s) as a
		# critically damped state, whose speed is continuous through a step of the force (solved exactly over the step)
		var fe := smooth_accel - raw_acc
		var fk := _acc_v + fe * FELT_W
		var fx := exp(-FELT_W * dt)
		smooth_accel = raw_acc + (fe + fk * dt) * fx
		_acc_v = (_acc_v - fk * (FELT_W * dt)) * fx
	var world_accel := smooth_accel
	prev_vel = s.vel
	var raw_yaw_vel := clampf(BM.wrap_pi(s.yaw - prev_yaw) * inv_dt, -3.5, 3.5)
	smooth_yaw_vel = lerpf(smooth_yaw_vel, raw_yaw_vel, BM.expk(5.0, dt))
	var yaw_vel := smooth_yaw_vel
	prev_yaw = s.yaw
	# (swim r9) in the water her heading is the motor's (m02 att_yaw: she steers toward the view's while the stick is
	# held; let go, the water stops her turning): her body turns, banks and reads her motion by it, not by the view's
	# (critique r8 fault 3: a view still turning carried her round after letting go)
	var yw := 0.0
	if not thalassa_exact: yw = clampf(s.att_live, 0.0, 1.0) * (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0)))
	var mv_yaw: float = s.yaw + BM.wrap_pi(s.att_yaw - s.yaw) * yw if not thalassa_exact else s.yaw
	if not thalassa_exact: yaw_vel = lerpf(yaw_vel, s.att_yaw_rate, yw)
	var v_fwd: float = s.vel.dot(fwd_look if thalassa_exact else BM.fwd(mv_yaw, s.pitch))
	var v_right: float = s.vel.dot(right_look if thalassa_exact else BM.right(mv_yaw))
	var v_up: float = s.vel.y
	var fwd_norm := clampf((v_fwd - 0.30) / 4.4, 0.0, 1.0)
	var rev_norm := clampf((-v_fwd - 0.18) / 3.0, 0.0, 1.0)
	var str_norm := clampf(v_right / 3.8, -1.0, 1.0)
	var vert_norm := clampf(v_up / 3.6, -1.0, 1.0)
	var sprint_n := 1.0 if (s.sprinting and v_fwd > 1.8 and not s.jets) else 0.0     # (her jets: her legs do not work harder, they rest)
	var input_mag := clampf(s.input_mag, 0.0, 1.0)
	var raw_glide := clampf((spd - 0.55) / 2.2, 0.0, 1.0) * (1.0 - smoothstep(0.15, 0.55, input_mag)) * (1.0 - rev_norm)
	swim_blend = lerpf(swim_blend, fwd_norm, BM.expk(3.2, dt))
	sprint_blend = lerpf(sprint_blend, sprint_n, BM.expk(3.8, dt))
	_jet_work = lerpf(_jet_work, JET_BREATH * s.jet_carry if s.jets else 0.0, BM.expk(3.8, dt))     # (her jets) holding on behind them is work too: it comes and goes as a sprint's does
	reverse_blend = lerpf(reverse_blend, rev_norm, BM.expk(3.6, dt))
	strafe_blend = lerpf(strafe_blend, str_norm, BM.expk(3.6, dt))
	vert_blend = lerpf(vert_blend, vert_norm, BM.expk(3.4, dt))
	glide_blend = lerpf(glide_blend, raw_glide, BM.expk(2.8, dt))
	var yaw_err := BM.wrap_pi(mv_yaw - body_yaw)
	body_yaw = BM.wrap_pi(body_yaw + yaw_err * BM.expk(lerpf(3.6, 6.2, maxf(swim_blend, glide_blend)), dt) + (s.att_yaw_rate * dt * yw if not thalassa_exact else 0.0))     # (swim r9: the motor's turn fed forward)
	var tread := clampf(s.surface_tread_blend, 0.0, 1.0)
	# (r2b, B18 12.2-12.4 s: a thigh 427 deg/s, J138) the floor's guards below (raw_near, kick_near: the levelling and the
	# kick's room near the sand, each given up as the tread stands her up) read the motor's share as it is. They are no
	# layer of the tread's pose but a judgement of the room she has, and each has its own spring after it (0.28 s); on
	# the share with inertia they held 0.15 s longer, thrown into shallow water by a wave the swim pose's legs folded
	# forward for the floor (a foot's goal 0.5 m ahead of her hips, not 0.4 m behind) while her legs' move onto the swim
	# pose was under way, and the move had to turn
	# (and at 120 Hz 407 deg/s at 12.6 s with the guards alone on it) the swim pose's idle legs read it too (their reach,
	# their bend, their place across: idle_s / idle_b / idle_r): through a change of mode the legs have their own state
	# (_ml_go), which plans their move against the goal as it stands; a goal that kept changing 0.15 s longer under the
	# share with inertia was a move planned twice. B18's thigh: 311-393 deg/s at 20 / 30 / 60 / 120 Hz
	var tread_m := tread
	# (motion10 r2b; monkey seed 2001, 13.93 s: the tick the surface took her, falling in, the drawn trunk's pitch rate
	# stepped 60 deg/s) ROOT: the tread's share is eased toward 1 at a rate (m02: 6.5 /s), a state with no inertia, so
	# it starts with its full speed the tick the surface has her, and every layer of her pose that gives way to the
	# tread (the wave at her hips, the strokes' leans, the float's lean) took a step in its SPEED of that layer x 6.5 /s
	# (the same fault as the felt push's, above). The rig's share follows the motor's as a critically damped state
	# (TREAD_W: its speed is continuous through the tick)
	if not thalassa_exact and not tread_step_fault and not mode_pitch_fault:
		tread = clampf(_tread_x.step(tread, 4.0 * 0.6931471805599453 / TREAD_W, dt), 0.0, 1.0)
	var tread_p := maxf(tread, _air_take_step(dt, s))     # (motion10 r2) the surface's share of her pitch's goal: over the water too (see _air_take)
	var water_cur: Vector3 = sense.waterCurrent if (sense != null and sense.get("waterCurrent") != null) else s.water_current
	var str_abs := absf(strafe_blend)
	var active_stroke := clampf(swim_blend * (1.0 - glide_blend * 0.65) + reverse_blend * 0.72 + str_abs * 0.55 + absf(vert_blend) * 0.50 + tread * 0.22, 0.0, 1.15)
	var effort := clampf(maxf(active_stroke, glide_blend * 0.35), 0.0, 1.15)

	var cam_pre: Vector3 = s.get_camera_transform(total_time, false).pos
	var raw_support_y := -INF
	var support_n := Vector3.UP
	if get_floor != null:
		var f_here: float = get_floor.call(cam_pre.x, cam_pre.z)
		var f_aft: float = get_floor.call(cam_pre.x - fwd_horiz.x * 0.85, cam_pre.z - fwd_horiz.z * 0.85)
		if is_finite(f_here):
			raw_support_y = maxf(f_here, f_aft) if is_finite(f_aft) else f_here
			var eps := 0.60
			var hL: float = get_floor.call(cam_pre.x - eps, cam_pre.z)
			var hR: float = get_floor.call(cam_pre.x + eps, cam_pre.z)
			var hD: float = get_floor.call(cam_pre.x, cam_pre.z - eps)
			var hU: float = get_floor.call(cam_pre.x, cam_pre.z + eps)
			if is_finite(hL) and is_finite(hR) and is_finite(hD) and is_finite(hU):
				support_n = BM.nrm(Vector3(hL - hR, 2.0 * eps, hD - hU))
	if query != null:
		var top := cam_pre.y + 0.02
		var under: Dictionary = query.call(Vector3(cam_pre.x - fwd_horiz.x * 0.22, cam_pre.y - 0.62, cam_pre.z - fwd_horiz.z * 0.22), 0.90,
			func(q: Vector3, n: Vector3) -> bool: return n.y > 0.45 and q.y < top)
		if not under.is_empty() and under.has("point") and under.point.y > raw_support_y:
			raw_support_y = under.point.y
			if under.has("normal"): support_n = BM.nrm(under.normal)
	if is_finite(raw_support_y):
		if not _support_y_init or absf(support_y_spring.x - raw_support_y) > 6.0:
			support_y_spring.reset(raw_support_y)
			_support_y_init = true
	var smooth_support_y: float = support_y_spring.step(raw_support_y, 0.20, dt) if is_finite(raw_support_y) else -INF
	var clear_above := (cam_pre.y - smooth_support_y) if is_finite(smooth_support_y) else 99.0
	if not thalassa_exact and s.vel.y < 0.0:
		# FIX (Mac playtest, stress B44): sinking onto the bottom she levelled out only once there (the blend and the
		# spine spring lag ~0.5 s), so she arrived still half upright with her hips at the sand and her legs in it.
		# Judge the clearance she will have 0.9 s on, at the speed she is sinking.
		clear_above += s.vel.y * 0.9
	var raw_near := (1.0 - smoothstep(0.68, 1.95, clear_above)) * (1.0 - tread_m)
	# (lever 5, the descent) near the sand the swimmer sees the floor and trims against it herself (m02 floor_own: while
	# she kicks, or keeps her trim let go): her pitch and her legs stay the motor's there, and this levelling (a pose
	# blend on the clearance 0.9 s on, which drew round 8's dive onto the sand as a fall) gives way to it
	if not thalassa_exact: raw_near *= 1.0 - clampf(s.floor_own, 0.0, 1.0)
	var near_bottom := clampf(seabed_align_spring.step(raw_near, 0.28, dt), 0.0, 1.0)
	seabed_align_blend = near_bottom
	# (lever 5 r2, critique_descent fault 4: her glide's toes waved 7-10 cm, a kick shrunk by a third) ROOT: the kick's room
	# was judged by her EYE's height over the floor, 0.55..1.05 m standing for her hips' 0.25..0.75 m, an eye 0.30 m over
	# the hips: a body pitched up. Lying level along the sand her eye is level with her hips, so at 0.5 m (her hips 0.5 m
	# up, her fins 0.4 m clear) the kick was shrunk in full. The room is her hips' (the legs' root): the eye's height less
	# the eye's height over her pelvis (last frame's, _kick_eye_dy). And the room a kick needs is its downbeat's: her toes
	# trail 5-8 cm under her hips and sweep 6-8 cm under that, so with 0.10 m of sole clearance a full kick needs her hips
	# about 0.30 m up (KICK_ROOM; 0.75 m had it shrink with her fins 0.6 m clear)
	var hip_clear := clear_above - (_kick_eye_dy if not thalassa_exact else 0.30)
	kick_near = clampf(kick_near_spring.step((1.0 - smoothstep(KICK_ROOM.x, KICK_ROOM.y, hip_clear)) * (1.0 - tread_m), 0.28, dt), 0.0, 1.0) if not thalassa_exact else near_bottom

	var brh := BM.right(body_yaw)
	var sfr := brh.cross(support_n)
	var slope_fwd := BM.nrm(sfr) if sfr.length() > 1e-4 else fwd_horiz
	var terrain_pitch := clampf(asin(clampf(slope_fwd.y, -0.58, 0.58)), -0.52, 0.52)
	var vel_pitch := asin(clampf(s.vel.y / spd, -0.975, 0.975)) if (spd > 0.45 and v_fwd > 0.2) else 0.0
	if not thalassa_exact and spd > 0.0:     # (swim r6) her travel's pitch comes in with her speed, not as a step at 0.45 m/s (a drift slowing through it in a dive jerked the trunk's target)
		vel_pitch = asin(clampf(s.vel.y / spd, -0.975, 0.975)) * smoothstep(0.35, 0.55, spd) * smoothstep(0.15, 0.25, v_fwd)
	var pure_dive := clampf(-vert_blend, 0.0, 1.0) * (1.0 - swim_blend)
	var pure_rise := clampf(vert_blend, 0.0, 1.0) * (1.0 - swim_blend)
	var look_torso := clampf(s.pitch * 0.22, -0.26, 0.28) * (1.0 - swim_blend * 0.78) * (1.0 - near_bottom * 0.80)
	var base_up := lerpf(1.32, 1.48, tread)
	var sa_idle := 0.0     # (swim abzu) how much she hangs in the water, swaying (0 travelling, treading, on the sand)
	var sf_passive := (1.0 - smoothstep(0.15, 0.55, input_mag)) * (1.0 - tread)     # (swim r6) 0..1: the stick is let go (her body is passive: the drift, the float's settling)
	var sf_drift := 0.0    # (swim r6) 0..1: she rides a glide with the stick let go (the drift's life: SF_DRIFT_*)
	var sf_slip := 0.0     # (swim r6) rad: drifting, her travel's heading to the right of her body's
	var level_w := 1.0     # (swim wave) 0..1: she may lie level (not where she is about to stand)
	var sf_att := 0.0      # (swim r7) 0..1: her attitude and her legs' fold are the motor's (open water; m02 att_*)
	var sf_stream := 0.0   # (swim r7) 0..1: her pose's share of the stream (1 legs in its line .. 0 folded into the float)
	var stream_speed := clampf(maxf(swim_blend, glide_blend * 0.92), 0.0, 1.0)     # the stream's share by her speed alone (Thalassa's)
	if not thalassa_exact:
		# (swim wave) level out as soon as she travels forward, not in proportion to her speed
		# (not where she is about to stand: the 0.3 s blend to the walk lerps the two spines, and a level swimmer against
		# a standing walker shortens the waist past J2; in water she can nearly stand in, she comes up as Thalassa did)
		level_w = 1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0))
		if s.config.has_surface: level_w *= smoothstep(s.config.wade_enter_depth + 0.15, s.config.wade_enter_depth + 1.0, s.shore_water_depth)
		# (swim r7) ROOT of the plank pivot into the float and of the dive off the hover (critique r6, section 4: "nothing
		# drives her attitude"): round 6 eased one levelling here (_sa_level) toward goals taken at set rates
		# (SF_SETTLE_RATE, SF_LAUNCH_RATE, SF_RIGHT_RATE) and scheduled the float's pose on it (SF_POSE_LEAD). Her pitch and
		# her legs' fold are the motor's state now (m02 attitude: inertia, the water's damping, buoyancy's righting by the
		# fold, the stream's hold, the kick's steering), and the rig draws them. Her pose's share of the stream is the fold
		# (her legs lead: they sink as the flow lets go, and the rise follows); the hover's pose comes in as they fold.
		sf_att = clampf(s.att_live, 0.0, 1.0) * level_w
		sf_stream = lerpf(stream_speed, clampf(1.0 - s.att_fold, 0.0, 1.0), sf_att)
		var sf_lv := sf_stream * (1.0 - smoothstep(0.0, 0.3, clampf(s.ground_walk_blend, 0.0, 1.0)))
		sa_idle = (1.0 - clampf(maxf(stream_speed * 1.6 * (1.0 - sf_att), sf_lv * lerpf(1.6, 1.0, maxf(sf_passive, sf_att))), 0.0, 1.0)) * (1.0 - tread) * (1.0 - near_bottom) \
			* (1.0 - smoothstep(0.0, 0.3, clampf(s.ground_walk_blend, 0.0, 1.0))) * (1.0 - smoothstep(0.1, 0.6, reverse_blend + str_abs + absf(vert_blend)))
		base_up = lerpf(SA_HOVER_PITCH, 1.48, tread_p)     # (swim abzu) the hover leans; Thalassa hung her bolt upright
		swim_tide = _sa_tide(total_time, 0.0)
		base_up += SA_TIDE.x * swim_tide * sa_idle
	# (swim r7) the backing and strafing strokes' leans are her strokes': let go, a drift across or against the view is no
	# stroke (round 7's settle let go in a turn: her drift across the turning view leaned the float's target back 4 deg
	# as she folded, and its easing with her speed rode on the rise, +2-3 deg/s on its peak)
	_sf_active = lerpf(_sf_active, 1.0 - sf_passive, BM.expk(SF_ACTIVE_RATE, dt))
	var st_lean := (reverse_blend * 0.88 - str_abs * 0.24) * (1.0 if thalassa_exact else _sf_active)
	# (motion10 r2b; monkey seed 2001, 54.5 s: backing up out of the water she tipped over backwards in the air, her
	# trunk 117 deg; and the new case B27c: fallen into the water backing, her trunk 85 -> 122 deg at 153 deg/s)
	# ROOT: the strokes' leans (backing, strafing, the pure dive's and rise's) are pose blends on her speed against her
	# view (each eased at 3.4-3.6 /s: no inertia), laid on the motor's attitude in open water and on the tread's
	# upright at the surface and over it, water or none. So (1) breaching backwards the rig's upright took her pitch's
	# goal from the motor's attitude (m02 att_live falls over the water) with the whole backing lean on it, 85 -> 128
	# deg in 0.2 s, over the water, where nothing leans her, and a fall's speed read as a diving stroke; (2) a backing
	# stroke taken up at speed turned her trunk 50 deg at the blend's rate, fed to her pitch as a motion.
	# A stroke's lean is the water's answer to the stroke, and her body's to make. So the leans are ONE state, pulled
	# to the blends' sum by what her body can give afloat (SP_ACC, SP_RATE; the sum's own speed fed forward: a lean
	# that moves within that is met, not trailed), and both the sum and what is drawn of the state go by the share of
	# her trunk that is in the water to push on (_stroke_wet: by her place, so it has no rate of its own): over the
	# water her goal carries no lean, and back in it the lean is made again from none
	var wet := _stroke_wet(s)
	var lay := st_lean - pure_dive * 0.72 + pure_rise * 0.14
	if not thalassa_exact and not surf_pull_fault and not mode_pitch_fault:
		lay *= wet
		if not is_finite(_lay_g): _lay_x = lay; _lay_v = 0.0; _lay_a = 0.0; _lay_g = lay
		var lgv := (lay - _lay_g) / dt if dt > 1e-5 else 0.0
		_lay_g = lay
		var ln := maxi(1, ceili(dt / MP_SUB - 1e-6))
		var lh := dt / float(ln)
		for i in ln:
			var gi := lay - lgv * (dt - lh * float(i + 1))
			var want := clampf(-MP_W * MP_W * (_lay_x - gi) - 2.0 * MP_W * (_lay_v - lgv), -SP_ACC, SP_ACC)
			want = clampf(want, (-SP_RATE - _lay_v) * 8.0, (SP_RATE - _lay_v) * 8.0)
			_lay_a += (want - _lay_a) * (1.0 - exp(-lh / MP_TAU))
			_lay_v += _lay_a * lh
			_lay_x += _lay_v * lh
		lay = _lay_x
	lay *= wet
	var open_up := base_up - look_torso * (1.0 - tread * 0.45) + lay + (sin(total_time * 0.55) if thalassa_exact else _breath_wave()) * lerpf(0.025, 0.015, sa_idle)     # (breath: buoyant chest rises on the inhale; swim flow: the hover's sways are small)
	var seabed_horiz := terrain_pitch + 0.06 + (sin(total_time * 0.55) if thalassa_exact else _breath_wave()) * 0.018
	var upright := lerpf(open_up, seabed_horiz, near_bottom)
	var swim_pitch_goal := lerpf(clampf(vel_pitch, -1.36, 1.32), 0.34, tread_p)
	var safe_swim_pitch := lerpf(swim_pitch_goal, maxf(swim_pitch_goal, terrain_pitch + 0.05), near_bottom * 0.88)
	var stream_mix := stream_speed
	var sf_speed_mix := stream_mix     # (swim r6) the stream's share by her speed alone (the bank goes by it)
	var sf_eased := 0.0     # (swim r6) how much of her pitch is the motor's attitude here (open water 1; the sand and the shore's shallows 0)
	var target_body_pitch := lerpf(upright, safe_swim_pitch, stream_mix)
	if not thalassa_exact:
		# where the motor's attitude is not hers (near the sand, treading, the shore's shallows, in the air) the rig levels
		# her by her speed and her kick as before (no easing: the ground sets it)
		var lv_goal := lerpf(stream_mix, maxf(stream_mix, smoothstep(0.03, 0.30, stream_mix)), level_w)
		# (swim r5) she tips INTO the push: the levelling follows the kick she has taken up (m02 kick_intent)
		lv_goal = maxf(lv_goal, smoothstep(0.10, 0.70, s.kick_intent()) * level_w * (1.0 - tread))
		if s.launch_t >= 0.0: lv_goal = maxf(lv_goal, level_w * (1.0 - tread))
		# (swim r6; critique r5 fault 2: "the drift is a held pose: a paused animation sliding through the water") what
		# moves a body that rides a glide: her breath (full lungs lift the chest: the line noses up and down
		# SF_DRIFT_PITCH with each breath), her slowing (the loose arms carry on and float out, the stream lays them
		# back as it eases: SF_DRIFT_ARM, at the arms), the kick's after-kick (m02 AFTER_KICK) and, when her travel
		# is not along her body (she let go in a turn), the body's curve and the head's turn toward where she drifts
		# (Giant Squid, "Fluid Motion in ABZU": "turn her head and curve her body towards the direction of her drift").
		# The breath's pitch is a STAND-IN, like the hover's breath rise: root, buoyancy by lung volume (a torque about
		# her centre of mass) is the motor's (m02 attitude's righting), which does not know the breath (the rig's clock).
		# Owner: m02 motor. Removal: hand the breath's volume to the motor's righting couple.
		sf_drift = sf_passive * smoothstep(0.35, 1.0, spd) * level_w * (1.0 - near_bottom)
		sf_slip = atan2(v_right, maxf(0.5, v_fwd)) * sf_drift * (1.0 - smoothstep(0.02, 0.3, reverse_blend))
		# (swim r9) the drift's curve, held: its side from her slip (v_right, v_fwd read off her own heading now, m02
		# att_yaw: 0.6-2.3 deg of it and more is the whole curve), taken up at once as she lets go (the motor's steering,
		# not the stick's eased share: her slip is largest then) and held while she drifts; as the drift dies (under
		# 1 m/s) or she steers again it goes, at SF_DRIFT_BEND.z /s
		# The side is the one she drifts to as she lets go, kept until she steers again: her slip passes through
		# zero as the water lines her travel up with her body, and a curve read from it each step changed side
		var sl_raw := atan2(v_right, maxf(0.5, v_fwd)) * (1.0 - smoothstep(0.02, 0.3, reverse_blend))
		var cu_dw: float = smoothstep(0.35, 1.0, spd) * level_w * (1.0 - near_bottom) * (1.0 - tread)
		if s.att_steer >= 0.5:
			_sf_side = 0.0
			_sf_curve = lerpf(_sf_curve, 0.0, BM.expk(6.0, dt))
		else:
			if cu_dw < 0.02 and absf(_sf_curve) < 0.02: _sf_side = 0.0     # the drift over
			elif _sf_side == 0.0 and absf(sl_raw) >= 0.01: _sf_side = signf(sl_raw)
			var cu_goal := _sf_side * smoothstep(0.01, 0.04, sl_raw * _sf_side) * cu_dw
			if absf(cu_goal) > absf(_sf_curve):
				_sf_curve = lerpf(_sf_curve, cu_goal, BM.expk(6.0, dt))
			else:
				_sf_curve = lerpf(_sf_curve, signf(_sf_curve) * minf(absf(_sf_curve), cu_dw), BM.expk(SF_DRIFT_BEND.z, dt))
		var lv := lv_goal
		sf_eased = sf_att * (1.0 - near_bottom) * (1.0 - tread_p)
		var tb_rig := lerpf(upright, safe_swim_pitch, lv)
		# (swim r7) open water: her pitch is the motor's attitude; the hover's drawn layers (the look, the strokes' leans,
		# the breath, the tide's sway: the upright pose's offsets from the float) ride on it as far as she has folded
		# into the float; her breath pitches her drifting line (SF_DRIFT_PITCH, the stand-in above)
		var tb_att: float = s.att_pitch + (open_up - SA_HOVER_PITCH) * clampf(s.att_fold, 0.0, 1.0) + SF_DRIFT_PITCH * _breath_wave() * sf_drift * (1.0 - clampf(s.att_fold, 0.0, 1.0))
		target_body_pitch = lerpf(tb_rig, tb_att, sf_eased)
		stream_mix = lerpf(maxf(stream_mix, lv * level_w), sf_stream, sf_att * (1.0 - tread))     # (swim r7) the pose's share of the stream: her legs' fold (see sa_idle above)
	var spine_ctrl: Dictionary = physics_control.get_control("Spine")
	var spine_k := clampf(spine_ctrl.angularStrength / 21.0, 0.35, 2.0)
	var spine_eq := clampf(spine_ctrl.equilibriumWeight / 5.2, 0.35, 2.0)
	var mx := clampf(maxf(effort, maxf(near_bottom, stream_mix)), 0.0, 1.0)
	var pitch_ka := lerpf(13.0, 20.0, mx) * spine_k
	var pitch_ke := lerpf(3.8, 0.3, mx) * spine_eq
	var spine_damp := clampf(spine_ctrl.damping * 0.95, 6.2, 14.0)
	# (swim flow) ROOT of the nose-up cruise: this spring's rest is Thalassa's upright hover (1.32 rad) and pulls with
	# pitch_ke whatever she does: 5 deg nose-up against her travel at a cruise. Its rest is the pose she is taking.
	if not thalassa_exact: pitch_spring.neutral = target_body_pitch
	var sf_pitch_ff := 0.0
	if not thalassa_exact:
		# (swim r6) ROOT of the trunk arriving late in every change of attitude (critique r5 fault 4: "trunk 11 deg off
		# plumb when the sweep starts"; the push-off's lean came 0.4 s after it was asked): this spring is overdamped
		# (rate ~4 /s against a damping of 6-14 /s), and its damping pulled on the trunk's own speed, so it trailed any
		# MOVING target by damping / stiffness, 0.4-0.5 s. The damping now acts on the trunk's speed against its
		# target's (velocity feed-forward): it follows an eased target closely and still soaks up knocks. The
		# target's speed is clamped (SF_PITCH_FF): a step of the target is eased by the spring, not fed as a motion.
		var tv := (target_body_pitch - _sf_pitch_tgt) / dt if (is_finite(_sf_pitch_tgt) and dt > 1e-5) else 0.0
		_sf_pitch_tgt = target_body_pitch
		# (swim r7) the motor's attitude's share of that speed is its own (m02 att_pitch_rate), not the step's difference
		# (half a step late: at 20 Hz the trunk trailed the settle 2.5 deg where it trailed 0.7 at 60)
		# (only the attitude's own change: the target's move between the motor's attitude and the rig's levelling as
		# sf_eased changes is the step's difference still; replacing that too, sinking onto the sand (stress B91) fed
		# the trunk 0.8 rad/s UP while its target fell 3.6 rad/s, and she landed pitched 37 deg with a sole in the sand)
		if is_finite(_sf_pitch_att) and dt > 1e-5: tv += (s.att_pitch_rate() - (s.att_pitch - _sf_pitch_att) / dt) * sf_eased
		_sf_pitch_att = s.att_pitch
		# Fed only where the levelling is eased (open water): near the sand and in the shore's shallows the target is
		# set at once by the ground (the speed's collapse as she grounds, the slope), and the spring's own lag is what
		# keeps her feet off it there (B17: fed in full, the trunk rose 7 deg faster as she grounded and a sole went
		# 11 mm into the slope).
		# (swim r7) and its change of speed: fed only its speed, the spring trailed the motor's attitude (m02) by its
		# acceleration over the stiffness, 1.5-3 deg into the settle, and caught up at the top of the bell (+2-4 deg/s
		# on its peak, more at 20 Hz than at 120)
		var tvc := clampf(tv, -SF_PITCH_FF, SF_PITCH_FF)
		var ta := clampf((tvc - _sf_pitch_tv) / dt, -SF_PITCH_FA, SF_PITCH_FA) if dt > 1e-5 else 0.0
		_sf_pitch_tv = tvc
		sf_pitch_ff = (spine_damp * tvc + ta) * sf_eased
	# (motion10 r2b; monkey seed 2001, 55.6 s: fallen back in at 4.5 m/s, the motor turns the fall into 2.8 m/s along the
	# surface and her trunk went from the tread's upright to the surface swim's line at 146 deg/s) ROOT: at the surface
	# and over it her pitch's goal is the rig's own (tb_rig: a pose blend between the tread's upright, the strokes'
	# leans on it, and the surface swim's line, on her speed and on the tread's and the motor's shares, each eased at
	# 3-8 /s), and this spring pulled her to it with all its stiffness: a goal that moved 65 deg in 0.25 s was a torque
	# of 700-900 deg/s2 the same tick. In open water the goal is the motor's attitude, which has her inertia; on the
	# ground her hips' pull is bounded (MP_ACC, MP_RATE). The same body here (SP_ACC, SP_RATE: afloat, less): where the goal is the rig's and the water
	# is free about her (not by the sand or in the shallows: there the ground sets her line at once, and this spring's
	# quickness is what keeps her feet off it), the spring's pull is what her body can give and no more.
	var sp_lim := 0.0; var sp_rate := 0.0
	if not thalassa_exact and not surf_pull_fault and not mode_pitch_fault:
		var sp_free: float = (1.0 - sf_eased) * (1.0 - near_bottom) * level_w
		if sp_free > 1e-3: sp_lim = SP_ACC / sp_free; sp_rate = SP_RATE / sp_free
	if _mp_stand(dt, s) or _mp_hold:
		# (motion10 r1, mode pitch) on the ground her legs stand her up: the one trunk pitch goes on from where the water
		# had it, to the walk's own (see the block above _mp_stand), and the swim pose is drawn at it while it shows
		pitch_spring.val = _mp_x; pitch_spring.vel = _mp_v
		body_pitch = _mp_x
		_sf_pitch_tv = 0.0
	else:
		body_pitch = pitch_spring.step(dt, target_body_pitch, pitch_ka, pitch_ke, spine_damp, sf_pitch_ff, MP_SUB if sp_lim > 0.0 else 0.0, sp_lim, sp_rate)
		# (motion10 r2, mode pitch both ways) off the ground, or taking hold of a creature, the one trunk pitch goes on
		# from what she had to the water's own (pitch_spring: the goal the swim sets), see _mp_follow
		if _mp_follow(dt, s): body_pitch = _mp_x
	var idle_roll := (sin(total_time * 0.50 + 0.8) * 0.032 + cos(total_time * 0.28) * 0.018) * (1.0 - stream_mix * 0.6)
	if not thalassa_exact and is_finite(_breath_turns()):
		# (breath master clock) the idle sway rolls one way per breath and back the next, the slow drift over four
		var bt := _breath_turns()
		idle_roll = (sin(PI * bt + 0.8) * 0.032 + cos(PI * 0.5 * bt) * 0.018) * (1.0 - stream_mix * 0.6)
	var carve_roll := clampf(-yaw_vel * lerpf(0.06, 0.24, stream_mix), -0.34, 0.34)
	# (swim flow) she banks into a turn (it read as a cruise side-on). (swim r6) The bank answers the turn's sideways pull,
	# which grows with her speed through the water: its share is sf_speed_mix, not the levelling's stream_mix (full at a
	# slow paddle: turning 0.3 rad/s over the sand at 0.8 m/s she banked 29 deg, and the hand's reach to the sand from
	# under her rolled flank flipped the elbow, B44 at 60 Hz). At B101's cruise turn the two are the same.
	if not thalassa_exact: carve_roll = clampf(-yaw_vel * lerpf(0.06, SF_BANK, sf_speed_mix), -SF_BANK_MAX, SF_BANK_MAX)
	# (swim r9) in the water her bank is the motor's (m02 att_roll: she leans into her own turn while she steers; let go,
	# buoyancy rights her against the water's damping), and the roll spring is fed its speed and change of speed
	# (velocity feed-forward: unfed, this overdamped spring trailed a moving target by its damping over its stiffness,
	# 0.4-0.9 s, and held the bank after she let go)
	var roll_ff := 0.0
	if not thalassa_exact:
		carve_roll = lerpf(carve_roll, s.att_roll, yw)
		roll_ff = (spine_damp * s.att_roll_rate + s.att_roll_acc) * yw
	if people_swim and touch_on and not thalassa_exact: carve_roll += along.rolls; roll_ff += spine_damp * along.rolls_v + along.rolls_a      # (29 Dec 2026: a shoulder up to the roof her hand goes to, feel_along.gd)
	var target_roll := clampf(s.roll * 1.25 + strafe_blend * 0.34 + carve_roll + idle_roll, -0.52 if thalassa_exact else -SF_BANK_MAX, 0.52 if thalassa_exact else SF_BANK_MAX)
	if not thalassa_exact: roll_spring.lo = -(SF_BANK_MAX + 0.30); roll_spring.hi = SF_BANK_MAX + 0.30     # (swim r6: see SF_BANK_MAX)
	body_roll = roll_spring.step(dt, target_roll, 16.0 * spine_k, 3.0 * spine_eq, spine_damp, roll_ff)
	var tempo := 1.0 + sin(total_time * 0.48) * 0.055
	var arm_rate := (lerpf(1.25, 2.65, clampf(active_stroke, 0.0, 1.0)) * (1.0 - glide_blend * 0.45) + maxf(sprint_blend, _jet_work) * 0.75) * tempo
	var kick_rate := (lerpf(2.15, 4.45, clampf(active_stroke, 0.0, 1.0)) * (1.0 - glide_blend * 0.42) + maxf(sprint_blend, _jet_work) * 2.15) * (1.0 + sin(total_time * 0.41 + 2.1) * 0.045)
	if not thalassa_exact:
		# (breath master clock) the stroke's pull falls as the exhale begins, the kick's beat on the inhale's start, a
		# whole number of strokes / kicks per breath: the tempo wobbles above give way to the breath's own pace
		if s.jets or _beats():
			# (her jets, 27 Dec 2026, stress B61) while she gets her breath back her hands and feet scull faster too, and slow down with it. Held at their resting pace the lock to her breath
			# pulled with all it had, fell behind, and let the kick run half a turn off its stroke for 6 s
			var pant := lerpf(clampf(float(brain_out.get("breathRate", 0.0)) / TAU / JET_PANT, 1.0, 2.2), 1.0, clampf(active_stroke, 0.0, 1.0)); arm_rate *= pant; kick_rate *= pant
		var led := 0.0
		if _beats():      # (28 Dec 2026) this clock moved her arms once; now her real stroke gives it its pace, so that all that still listens to it (her idle hands, the pull's sound) comes with the stroke that is seen
			# (taken over softly: at once, a fall into the water backing jolted her trunk, stress B27c; and ahead only: back and aside her hips still roll a little on it, and led by the stroke that roll went against her legs, test_girl_hips H3)
			var bt = _breath_beat(s); var bw: float = float(bt.w) * (1.0 - smoothstep(0.0, 0.05, float(ways.w))) if bt != null and not scull.on else 0.0; _led = move_toward(_led, bw, dt / 0.8); led = minf(_led, bw)
			if bt != null: arm_rate = lerpf(arm_rate, TAU * float(bt.hz) * tempo, led); kick_rate = lerpf(kick_rate, 2.0 * TAU * float(bt.hz) * (1.0 + sin(total_time * 0.41 + 2.1) * 0.045), led)
		_br_arm_hz = arm_rate / tempo / TAU
		# (swim abzu) travelling, the kick is the motor's packet (m02 kick clock), not this phase: kick_phase is only
		# the scull's clock now (hover, tread, reverse) and keeps Thalassa's beat and its lock to the stroke. Lever 4
		# drew the travelling kick from it at people's beat, and the lock held the sprint at 3 kicks a stroke (1.71 Hz)
		# for 3.5 s before it let go to 4 (2.1 Hz): the film's "1.67 Hz" was that, not the motor's 1.69 Hz bob.
		var lw := clampf(1.0 - s.ground_walk_blend * 2.0, 0.0, 1.0)
		var act := clampf(active_stroke + sprint_blend, 0.0, 1.0)
		arm_rate = _breath_lock(arm_rate / tempo, arm_phase, 0.48, 0.42, "arm", lw, act * (1.0 - led), dt, NAN, 0.0, lerpf(BR_LOCK_K, 2.2, led))
		kick_rate = _breath_lock(kick_rate / (1.0 + sin(total_time * 0.41 + 2.1) * 0.045), kick_phase, 0.0, 0.0, "kick", lw, act * (1.0 - led), dt,
			arm_phase / TAU, arm_rate / TAU, lerpf(BR_LOCK_K, 2.2, led))
	arm_phase += dt * arm_rate
	kick_phase += dt * kick_rate
	# (28 Dec 2026, Gary: "the hand and fingers need to scully less, a bit calmer", then "a proper scully") hanging still her hands keep her breath's own time, not her legs': one wide sweep out and in with each breath, by turns, half as often as before.
	# Out of breath they work faster, and grow calm with her
	# (near the sand they are ready to feel for it: there it is the old float's clock again)
	var calm_w := _hw_deep if calm_hands else 0.0; var br_at := TAU * float(brain_out.get("breathPhase", 0.0)) - PI * 0.5
	_calm_th += dt * (lerpf(kick_rate, clampf(float(brain_out.get("breathRate", 1.26)) * SCULL_PER, TAU * SCULL_HZ.x, TAU * SCULL_HZ.y), calm_w) + lerpf(CALM_BACK * sin(kick_phase - _calm_th), CALM_PULL * sin(br_at * SCULL_PER - _calm_th), calm_w))
	breath_phase += dt * (1.32 + sin(total_time * 0.24) * 0.10)

	var body_axis_y := BM.fwd(body_yaw, body_pitch)
	var raw_right := BM.right(body_yaw)
	var base_back := BM.nrm(raw_right.cross(body_axis_y))
	var body_right := BM.nrm(raw_right * cos(body_roll) + base_back * -sin(body_roll))
	var body_back := BM.nrm(body_right.cross(body_axis_y))
	var body_belly := -body_back
	var spine_dir := -body_axis_y
	var acc_r := world_accel.dot(body_right)
	var acc_y := world_accel.dot(body_axis_y)
	var acc_b := world_accel.dot(body_belly)
	var cur_r := clampf(water_cur.dot(body_right), -2.0, 2.0)
	var cur_y := clampf(water_cur.dot(body_axis_y), -2.0, 2.0)
	var cur_b := clampf(water_cur.dot(body_belly), -2.0, 2.0)
	var cam_anchor: Vector3 = s.get_camera_transform(total_time, false).pos
	if not thalassa_exact: cam_anchor.y -= s.get_kick_bob()     # (swim calib) the view's bob runs on the motor's clock, not the kick's: the body does not ride it
	# (lever 5 round 2; critique_descent fault 7: "her centre drifts 6 cm in 2 s after let-go (the drawn heave)") ROOT: her
	# body hung from the view, and the view floats on Thalassa's idle heave (+-7.6 cm); keeping her trim over the sand
	# she holds her depth herself (m02's trim hold: the plane to a mm), so there her body is where the motor is, and the
	# heave is the view's alone
	# (living hover; critique fault 9: "both arms on the same tick") her body and her arms take her trim (m02 floor_trim,
	# which comes in on one tick) over FT_ARM_T: taken at once, the heave's share left her trunk 11 mm back and sideways
	# in one tick, and the jolt flicked both elbows 4 deg on it
	_ft_arm = clampf(s.floor_trim, 0.0, 1.0) if thalassa_exact else _ft_arm + (clampf(s.floor_trim, 0.0, 1.0) - _ft_arm) * (1.0 - exp(-dt / FT_ARM_T))
	if not thalassa_exact and _ft_arm > 0.0: cam_anchor -= s.get_idle_heave(total_time) * _ft_arm
	var head_up := BM.nrm(right_look.cross(fwd_look))

	var raw_neck := cam_anchor + (Vector3(0, -0.22 + tread * 0.045 - reverse_blend * 0.05, 0) + fwd_horiz * (-0.09 + tread * 0.02 - reverse_blend * 0.06))
	var want_lift := 0.0
	var raw_pelv_y := raw_neck.y + spine_dir.y * 0.470 * (float(sw_s[3]) / 0.473)     # (Route A lever 1: neck to pelvis, the body's)
	if is_finite(smooth_support_y):
		var min_pelv := smooth_support_y + 0.28
		# (lever 5 r3) where the motor sees the sand and plans her height over it (m02 floor_own: her skim, her trim) this
		# lift is only a guard: at 0.28 it held her hips over the skim's plane (the descend button's skim, her
		# shoulders 0.25 m off the sand, came out 0.28)
		if not thalassa_exact: min_pelv = smooth_support_y + lerpf(0.28, SWIM_PELV_OWN, clampf(s.floor_own, 0.0, 1.0))
		var pelv_judge := raw_pelv_y
		if not thalassa_exact:
			# FIX (Mac playtest, stress B44): this lift keeps her hips off the sand, but through a 0.14 s spring it came
			# late when she sank onto the bottom, and her hips (and legs) went into it. Lift for where the hips will be
			# that spring's lag on, at the speed she is sinking.
			pelv_judge += minf(0.0, s.vel.y) * 0.18
		if pelv_judge < min_pelv: want_lift = clampf(min_pelv - pelv_judge, 0.0, 0.42)
	var whole_lift: float = swim_lift_spring.step(want_lift, 0.14, dt)
	var want_spine := Vector3.ZERO
	if query != null:
		var lifted := Vector3(raw_neck.x, raw_neck.y + whole_lift, raw_neck.z)
		for sp_pt in [lifted + spine_dir * 0.315, lifted + spine_dir * 0.470]:
			var sh_: Dictionary = query.call(sp_pt, 0.20, null)
			if not sh_.is_empty() and sh_.dist < 0.20 and sh_.has("normal"):
				want_spine += sh_.normal * (0.20 - sh_.dist)
		var spl := want_spine.length()
		if spl > 0.24: want_spine *= 0.24 / spl
	var sm_spine: Vector3 = swim_spine_push.step(want_spine, 0.085, dt)
	var neck_pos := Vector3(raw_neck.x + sm_spine.x, raw_neck.y + whole_lift + sm_spine.y, raw_neck.z + sm_spine.z)
	if not thalassa_exact:
		# (swim r5) hovering she rises on full lungs and sinks on empty ones: the breath sets the RATE of rise (buoyancy
		# is a force), so the height trails the breath a quarter cycle; a slow leak holds it about its mean.
		# STAND-IN. Root: buoyancy by lung volume belongs to the motor's vertical (m02 tread / m29 buoyancy), which
		# does not know the breath (the brain's, in the rig); the motor's own idle heave runs on its own clock.
		# Owner: m02 motor. Removal: hand the breath's volume to the motor and let its heave follow it.
		_sw_rise += (SW_BREATH_RISE * _breath_wave() * sa_idle * (1.0 - float(s._rest_g)) - _sw_rise / 3.0) * dt     # (28 Dec 2026: hanging in open water the motor does it itself now, m02 _rest_step)
		neck_pos.y += _sw_rise
		if people_swim and touch_on: neck_pos += along.rises      # (29 Dec 2026: up to a roof her hand goes to, feel_along.gd)

	var swim_fluid := clampf(maxf(effort, stream_mix * 0.85), 0.0, 1.15)
	var wave_amp := lerpf(0.022, 0.048, stream_mix) * (1.0 - glide_blend * 0.14) * (1.0 + sprint_blend * 0.22)
	var drift_b := clampf(cur_b * 0.032 - acc_b * 0.012, -0.045, 0.045)
	if not thalassa_exact:
		var db_raw: float = (cur_b * 0.032 - acc_b * 0.005 * lerpf(1.0, s.tip_progress(), clampf(s.att_live, 0.0, 1.0)))     # (swim abzu) the push off a hover threw the whole spine back 13 deg in 0.1 s (swim r8: not through the push-off's planned tip, m02 tip_progress: her legs drive it and she turns as one; the bend's 5 cm at the hips came as the sweep surged her and dipped the tip's rate, critique r7 fault 1)
		# (motion10 r2; B27 2.15 and 2.22 s: the drawn trunk's pitch rate stepped 25 deg/s in one tick, twice) ROOT: this
		# lean was cut off at its limit (a clamp): pushed past it (the water stopping her fall, 9 m/s2 felt) its speed went
		# to nothing in one tick, and came back in one as the push eased. A spine nears the end of its give: the same
		# lean up to DRIFT_KNEE of the limit, eased onto the limit beyond (its speed continuous)
		drift_b = db_raw if (air_line_fault or mode_pitch_fault) else _soft_lim(db_raw, 0.045, DRIFT_KNEE)
		drift_b = clampf(drift_b, -0.045, 0.045)
	var w_chest := sin(kick_phase - 0.55) * wave_amp * 0.38 + drift_b * 0.25
	var w_waist := sin(kick_phase - 1.30) * wave_amp * 0.90 + drift_b * 0.65
	var w_pelvis := sin(kick_phase - 2.05) * wave_amp * 1.38 + drift_b * 1.15
	var hip_sway := cos(kick_phase) * lerpf(0.016, 0.034, swim_fluid) * (1.0 - glide_blend * 0.18)
	# ---- swim wave BEGIN (torso)
	var wave_g := 0.0
	var sc_lw := {}          # (swim calib) per side: the leg's wave
	var sc_recoil := 0.0     # m toward her back: the neck's give against the body's swing
	var sf_tilt := 0.0       # (swim flow) m toward her back: the waist's wave offset against the neck (the rib cage's tilt on the wave; the head does not nod with it)
	var sc_hip_ride := 0.0   # m toward her back: the hips' swing against the chest (the held hands ride with them)
	var sa_scis := 0.0       # (swim abzu) rad: half the left thigh's lead over the right toward her back (the flutter's scissor: the pelvis rolls with it)
	var sa_hand_env := 0.0   # (swim wave4) 0..1: how hard she kicks (the trailing arms draw in with it)
	var sf_fwd := 0.0        # (swim flow) 0..1: she travels forward (the arms trail; no breaststroke on the way back)
	if not thalassa_exact:
		# (swim r6: let go, the legs leave the stream's line and the arms its hold evenly with the pose's share of the stream
		# (swim r7: her legs' fold, m02 att_fold); with the stick held a slow paddle is already the stream's: smoothstep(0.05, 0.18))
		var dol_goal := lerpf(smoothstep(0.05, 0.18, stream_mix), clampf(stream_mix, 0.0, 1.0), 0.0 if thalassa_exact else sf_passive) * (1.0 - smoothstep(0.04, 0.50, reverse_blend)) * (1.0 - tread) \
			* (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0)))     # (wading out, the blend to the walk takes Thalassa's swim pose)
		swim_dol = lerpf(swim_dol, dol_goal, BM.expk(1.8, dt))
		# (swim r10; critique r9 fault 2: "the push-off tip is a rigid board", the toes 10 cm in the tip against the
		# cruise's 26) ROOT: the legs' share of the wave eased in at 1.8 /s (the blend out of Thalassa's alternating
		# scull into a slow paddle), and pushing off her hips drive her legs together into her line in LAUNCH_HIP_S (m02):
		# her first downbeat came while the drawn wave was a third in. Pushing off it comes in with her hips' drive
		if sf_att > 0.0 and s.tip_time() >= 0.0 and s.kick_live:
			swim_dol = maxf(swim_dol, dol_goal * sf_att * smoothstep(0.0, SW_PO_DOL_S, s.tip_time()))
		# (swim calib) people keep the kick's size from a cruise to a sprint (0.60 -> 0.54 m as the beat rises); it grew 18 %
		# (swim r6: let go, the wave's size is the motor's alone (its run-down and after-kick); Thalassa's glide blend cut it by a further 70 % within half a second, so the after-kick never showed)
		# (swim r7; critique r6 fault 6: "the boost is quicker, not bigger": the ankle's sweep shrank 29 -> 26 cm) a boost
		# keeps the cruise's size (round 6 took 8 % off it here, on top of the motor's boost_amp)
		# (swim r10; critique r9 fault 2) and kicking her way forward the wave's size is her kick's (m02 kick_amp, in the
		# wave itself): the stroke's share went by her speed (swim_blend), so pushing off the wave her speed comes from
		# waited on that speed (0.5-0.6 of it through the tip)
		wave_g = lerpf(0.22, lerpf(0.60, 1.0, smoothstep(0.10, 0.60, maxf(maxf(active_stroke, s.kick_intent()), stream_mix * (1.0 - smoothstep(0.15, 0.55, input_mag))))), swim_dol)
		# (28 Dec, B27b 2.62 s: the stick turned over in the middle of a kick, her feet 36 mm in one tick) her wish to kick is a switch (m02 kick_intent), and the size of the wave fell
		# with it by a third in that tick: a kick already in the water runs out, over SW_RUN_OUT
		if not thalassa_exact: wave_g = maxf(wave_g, _sw_size + (wave_g - _sw_size) * (1.0 - exp(-dt / SW_RUN_OUT)))
		_sw_size = wave_g
		# ---- swim mix BEGIN (mixer): flutter share, wandering and leaning with the context
		var sm_slow := 1.0 - smoothstep(1.2, 3.0, spd)
		var sm_turn := smoothstep(0.25, 1.1, absf(yaw_vel))
		var sm_raw := SMIX_BASE + SMIX_WANDER * _smix_n(total_time, 0.39, 0.0) - 0.46 * maxf(sprint_blend, s.jet_carry if s.jets else 0.0) + 0.30 * sm_slow \
			- 0.45 * sm_turn + 0.30 * kick_near - 0.30 * glide_blend + 0.06 * _breath_wave()     # (swim wave4: in a turn the legs close up, a tail; lever 4c opened the flutter there, a wide split in the banked kick)
		var sm_goal := 0.5 + 0.5 * tanh(2.6 * (sm_raw - 0.5))     # soft ends: it never sits pinned at 0 or 1
		swim_flut = clampf(_smix_spring.step(sm_goal, SMIX_HL, dt), 0.0, 1.0)
		# (swim r11) driving (a start, see SMIX_DRIVE) her legs keep together: their flutter share gives way
		var sm_dg: float = smoothstep(SMIX_DRIVE.x, SMIX_DRIVE.y, s.kick_lack) if s.kick_live else 0.0
		var sm_dw: float = clampf(_smix_drive.step(sm_dg, SMIX_DRIVE_HL.x if sm_dg > _smix_drive.x else SMIX_DRIVE_HL.y, dt), 0.0, 1.0)
		swim_leg_flut = swim_flut * (1.0 - sm_dw)
		_smix_drift = 0.30 * _smix_n(total_time, 0.21, 4.0)     # rad: the kick's beat drifts within the breath lock's slack
		_smix_idle = clampf(1.0 - stream_mix, 0.0, 1.0) * (1.0 - tread * 0.3) * (1.0 - near_bottom * 0.3)
		_smix_time = total_time
		# ---- swim mix END (mixer)
		var wt := wave_g * swim_wave_gain * (1.0 - kick_near * 0.25) * lerpf(1.0, SMIX_FLUT_TORSO, swim_leg_flut * swim_dol)     # (swim mix: the flutter's smaller wave)
		# (swim r7) let go, the wave leaves her trunk as her legs fold out of the stream's line (m02 att_fold): the
		# after-kick swings the legs (AFTER_KICK), but a folding body carries no travelling wave; round 7's settle rocked
		# the trunk's line 4-5 deg with it while she rose (+3 deg/s on the bell's peak, a kink 0.3 s before it)
		wt *= 1.0 - clampf(s.att_fold, 0.0, 1.0) * sf_passive * sf_att
		# (swim r8) leaving a hover the wave comes into her trunk as she tips into her line (m02 tip_progress): the first
		# beats' pitch (3-4 deg each way) laid on the tip made its rate dip and surge (critique r7 fault 1: one hump)
		if sf_att > 0.0: wt *= lerpf(1.0, smoothstep(0.6, 1.0, s.tip_progress()), sf_att)
		_sw_wave_w = clampf(wt * s.kick_amp, 0.0, 1.0) * (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0)))     # (the breath's bend gives way to the wave, _breath_body; not wading out)
		# ---- swim wave4 BEGIN (the travelling wave down the body, arm hold)
		# (swim wave4) one wave on the motor's kick oscillator: every point of the body s metres down from the neck is
		# s / lambda of a cycle behind it, and heaves toward her back by its own size (growing to the feet). Thalassa's
		# drift lean rides on top. (Levers 4b / 4c drew the motor's kick packets here, each joint at a hand-set lag.)
		swim_wave_phi = TAU * (s.kick_ph - s.kick_hz * _sa_back)
		for i in 4: _sw_y[i] = lerpf(SW_Y[i], SW_Y_BOOST[i], sprint_blend) * trunk_k     # (model-agnostic: on this body's trunk)
		_sw_y_leg = SW_Y_LEG.lerp(SW_Y_LEG_BOOST, sprint_blend) * leg_k
		var y_n: float = wt * _sw_y[0] * s.kick_wave(_sw_lag(sw_s[0]), _sa_back, 0.0, SW_WARP.x)
		var y_c: float = wt * _sw_y[1] * s.kick_wave(_sw_lag(sw_s[1]), _sa_back, 0.0, SW_WARP.x)
		var y_w: float = wt * _sw_y[2] * s.kick_wave(_sw_lag(sw_s[2]), _sa_back, 0.0, SW_WARP.x)
		var y_p: float = wt * _sw_y[3] * s.kick_wave(_sw_lag(sw_s[3]), _sa_back, 0.0, SW_WARP.x)
		# (swim flow) a change of the trunk's pitch runs down the body: the waist, pelvis and legs follow the chest a
		# little late (levelling out of a hover she bends over head first; not over the sand, where the legs must clear it)
		var sf_pr: float = _sf_prate.step(pitch_spring.vel, 0.10, dt) * (1.0 - near_bottom) * (1.0 - kick_near) * (1.0 - tread) \
			* (1.0 - smoothstep(0.0, 0.3, clampf(s.ground_walk_blend, 0.0, 1.0)))
		# (swim r8) not through the push-off's planned tip (m02 tip_progress): her hips open and her legs sweep there, the
		# legs lead it and she turns as one; the lag laid on her tip's rate made it dip by the sweep and surge after
		# (critique r7 fault 1: one hump)
		# (28 Dec 2026: and that share of it went in the one tick she pushes off, her hips by 0.4 degrees, her boots by 4 mm to and fro: her own body lets it go over TIP_LETS)
		_tip_share = s.tip_progress() if not people_swim else move_toward(_tip_share, s.tip_progress(), dt / TIP_LETS) if s.tip_progress() < _tip_share else s.tip_progress()
		if sf_att > 0.0: sf_pr *= lerpf(1.0, _tip_share, sf_att)
		var sf_pl := Vector3(clampf(sf_pr * SF_PITCH_LAG.x, -0.20, 0.20), clampf(sf_pr * SF_PITCH_LAG.y, -0.28, 0.28), clampf(sf_pr * SF_PITCH_LAG.z, -0.40, 0.40))
		# (J71, model-agnostic) the link offsets as authored, on Thalassa's lengths (the sizes' trunk_k out again: each
		# link's ANGLE is the authored one); the chain below lays Thalassa's spine from them and this body takes its lines
		w_chest = (y_c - y_n) / trunk_k * (0.140 / NECK_LEN_T) + drift_b * 0.25     # (the chain below takes each offset's direction at the standing lengths)
		w_waist = (y_w - y_c) / trunk_k * (0.175 / WAIST_CHEST_T) + 0.175 * tan(sf_pl.x) + drift_b * 0.65
		w_pelvis = (y_p - y_w) / trunk_k * (0.155 / PELVIS_WAIST_T) + 0.155 * tan(sf_pl.y) + drift_b * 1.15
		# (r7 ceiling, fault 3; J98) ROOT of the rest's statue from the shoulders back (B91c 14.9-18.5 s: trunk 0.19 deg, chest
		# against pelvis 1 mm, knees held 31 / 26 deg for 9 s): the breath reached her prone trunk only through the skeleton's
		# 0.006 rad extension (BR_EXT prone) and her legs not at all. Resting in her trim (_br_rest) each inhale lifts her chest
		# over her hips (BR_REST_CHEST: the full lungs' lift, her hips sinking off her chest), and her legs answer
		# the breath's buoyancy each through its own give (_br_leg below)
		_br_rest = sf_att * clampf(s.floor_trim, 0.0, 1.0) * clampf(s._trim_leg_w, 0.0, 1.0) * (1.0 - smoothstep(BR_REST_V.x, BR_REST_V.y, s.vel.length()))
		var br_c := BR_REST_CHEST * _breath_wave() * _br_rest
		# about where she is held: resting on her palms her chest hangs off her hands and her hips sink off it; free in the
		# hover her chest rises a little off her hips (BR_REST_FREE; the reflex's weight on her hands, smooth)
		var br_pw := 0.0
		if _reflex_on():
			for k2 in ["L", "R"]: br_pw = maxf(br_pw, clampf(float((reflex_out.get(k2, {}) as Dictionary).get("w", 0.0)), 0.0, 1.0))
		var br_ch := (1.0 - br_pw) * BR_REST_FREE * br_c; var br_pe := -br_pw * br_c
		_br_pw = br_pw
		w_chest += br_ch; w_waist += 0.5 * (br_ch + br_pe) - br_ch; w_pelvis += br_pe - 0.5 * (br_ch + br_pe)
		# the left leg answers the breath itself (through BR_LEG_T.x), the right its change (the breath less its own lag
		# BR_LEG_T.y, x BR_LEG_HP): a quarter of a breath apart, so the two knees do not move as one (J85)
		_br_lp.x += (_breath_wave() - _br_lp.x) * (1.0 - exp(-dt / BR_LEG_T.x))
		_br_lp.y += (_breath_wave() - _br_lp.y) * (1.0 - exp(-dt / BR_LEG_T.y))
		_br_leg[-1.0] = _br_lp.x; _br_leg[1.0] = clampf(BR_LEG_HP * (_breath_wave() - _br_lp.y), -1.0, 1.0)
		hip_sway *= (1.0 - swim_dol) * (1.0 - 0.65 * sa_idle)     # (the sideways sway belongs to the scull; the flutter's roll comes from the packet, below. swim flow: hovering she does not scull, the hips sway a third)
		# (swim r9 finish) her legs' tone letting go of the kicking line: m02's hold (_leg_hold) falls in one tick as she
		# stops kicking; the let-go legs' line and the stream's hold on the shin (below) come in critically damped
		var lg_goal: float = (1.0 - s._leg_hold) * (0.0 if s.pushing_off() else 1.0)     # (lever 5 r2: pushing_off, a dive's push-off's to its end)
		if _sw_letgo.x < 0.0: _sw_letgo = Vector2(lg_goal, 0.0)
		var lg_e: float = _sw_letgo.x - lg_goal
		var lg_k: float = _sw_letgo.y + SW_LETGO_W * lg_e
		var lg_ex := exp(-SW_LETGO_W * dt)
		_sw_letgo = Vector2(lg_goal + (lg_e + lg_k * dt) * lg_ex, (_sw_letgo.y - SW_LETGO_W * lg_k * dt) * lg_ex)
		# (motion10 r2; check_drawn D1, B25 8.67 s and B27 1.88 s: her feet 72-86 mm in one tick as she met the water after a
		# breach, 100-112 once she fell back onto it across her travel) ROOT: the chain's sag off her kicking line was
		# drawn by the motor's hold itself (m02 leg_sag: x (1 - _leg_hold)), and that hold is a switch (it falls in one
		# tick as she stops kicking, above): let go while the flow had her legs 25 deg off her line, they were there the
		# next tick. As her tone's other shares: the sag shows as far as her tone has let go, critically damped
		var sg_goal: float = 1.0 - s._leg_hold
		if _sw_sag.x < 0.0: _sw_sag = Vector2(sg_goal, 0.0)
		var sg_e: float = _sw_sag.x - sg_goal
		var sg_k: float = _sw_sag.y + SW_SAG_W * sg_e
		var sg_ex := exp(-SW_SAG_W * dt)
		_sw_sag = Vector2(sg_goal + (sg_e + sg_k * dt) * sg_ex, (_sw_sag.y - SW_SAG_W * sg_k * dt) * sg_ex)
		# (J71) ROOT of the feet over the knees for 0.07 s as she lets go at a cruise (st_shin_max +1.1 deg at 20 Hz, +2.2 at
		# 120; 0 at most): the stream's hold on the let-go shin (sl_w, at the legs) came in with her tone's ease (r7
		# ceiling, J96: taken at once it dropped B44's toes 216 mm in 33 ms, low over the sand at a walk's pace), 19 % of it
		# in the first 20 Hz tick, so the cruise's upbeat stood on. Two clocks: her tone lets go at SW_LETGO_W whatever her
		# speed, and the flow lays the limp shin faster than that where there is one. The hold is the further on of the two
		# (the girl, 26 Dec: laid within a frame at a sprint her boots dropped 62 mm in it, seen as a jerk)
		_sw_lay = maxf(_sw_letgo.x, lg_goal) * smoothstep(0.2, 0.6, s.vel.length())
		# each leg's wave, solved once here: the thigh's and shin's angles off the body axis (+ toward her back), from
		# the knee's and the ankle's places on the travelling wave (_sw_leg)
		for side: float in [-1.0, 1.0]:
			var split := 0.0
			if side > 0:
				# (swim wave / swim mix) the right leg from SWIM_WAVE_SPLIT behind the left (legs together) to SF_SPLIT behind
				# (swim flow: a soft stagger; lever 4b ran it to opposite, a wide scissor), both wandering a little
				split = lerpf(SWIM_WAVE_SPLIT + 0.12 * _smix_n(total_time, 0.53, 7.0), SF_SPLIT + 0.18 * _smix_n(total_time, 0.47, 9.0), smoothstep(0.30, 0.85, swim_leg_flut))
				split *= 1.0 - 0.8 * smoothstep(0.15, 0.50, absf(yaw_vel))     # (swim wave4) in a turn the legs close up (a tail): the banked kick showed the split wide (swim r5: 0.8 of it; 0.4 left the ankles 0.22 m apart)
			var side_amp := 0.95 if side < 0 else 1.05
			var sm_amp := 1.0 + 0.10 * _smix_n(total_time, 0.83, 1.0) + side * 0.06 * _smix_n(total_time, 0.71, 2.0)
			var sm_knee := (1.0 + 0.08 * _smix_n(total_time, 1.07, 5.0 + side * 1.3)) * (1.0 + SW_BOOST_KNEE * sprint_blend)
			var lg_amp: float = wave_g * swim_wave_gain * side_amp * (1.0 - kick_near * 0.35)     # (over the sand: a smaller kick, held higher, fins clear of it; the wave's size is the motor's)
			var th_bias := -(shin_len * (SC_KNEE_MIN + 0.5 * SA_KNEE_EPS)) / (thigh_len + shin_len) + SW_LEG_LINE + kick_near * 0.16 + sf_pl.z     # the leg trails along the axis on average
			# (swim r9 finish) ROOT of st_shin_max +5.5 deg (J71 GATED_R8_SETTLE; critique r7 fault 2b): let go, her legs
			# are the chain's (m02 leg_h / leg_k, sagging off her kicking line LEG_KICK as the stream lets them go, below),
			# but the wave laid on them kept the glide's line she holds kicking (SW_LEG_LINE, 3.4 deg toward her back): the
			# rig drew the let-go legs 3.4 deg over the chain the water acts on, and 0.4 s on the after-kick's upswing lifted
			# the feet 5.5 deg over the knees (round 8's trunk, 8 deg head-up through the turn, hid it)
			if sf_att > 0.0 and not thalassa_exact: th_bias -= SW_LEG_LINE * sf_att * _sw_letgo.x
			# (hover legs, Gary 11 Dec "hands only"; J77) ROOT of the hover's thighs 6-8 deg over her line at the skim (B91c,
			# B91 at the hover's 0.48 m: 1-2): the kick's near-sand lift (kick_near x 0.16, a smaller kick held higher so its
			# downbeat's fins clear the sand) stayed laid on the legs once she lay in her trim and no longer kicked. In trim her
			# legs are the chain's (m02 TRIM_LEGS, trailing in her line); the lift is the kick's, so it goes as the trim takes them
			if sf_att > 0.0 and not thalassa_exact: th_bias -= kick_near * 0.16 * sf_att * clampf(s.floor_trim, 0.0, 1.0) * s._trim_leg_w
			var lg_g := lerpf(1.0, 0.86, swim_leg_flut) * lg_amp * sm_amp     # (swim mix: the stagger's smaller swing)
			# (swim r8; critique r7 fault 2b: the feet rose over the knees in the after-kick at 2 m/s) let go, the kick that
			# runs down is her hips' swing: the knee is no longer driven to whip, the stream holds the shin (m02 legs)
			if sf_att > 0.0 and not thalassa_exact: sm_knee *= 1.0 - SW_LETGO_WHIP * sf_att * _sw_letgo.x
			# (swim r9) pushing off, her first beats come from the hip: the knee follows through the chain (the motor's,
			# drawn by leg_sag), not the wave's whip, until she lies in her line (m02 tip_progress, measured). Round 8's
			# first up-kick bent the knees 35 deg while her trunk was 15-60 deg forward (critique r8 fault 1a: 30 at most)
			if sf_att > 0.0 and not thalassa_exact: sm_knee *= 1.0 - SW_PO_WHIP * sf_att * (1.0 - smoothstep(0.5, 1.0, s.tip_progress()))
			var la := _sw_leg(s, _sa_back, split, lg_g, th_bias, sm_knee)
			var la0 := _sw_leg(s, _sa_back + 0.004, split, lg_g, th_bias, sm_knee)
			# the shin's swing rate (rad/s, + toward her back), for the fin
			sc_lw[side] = {"th": la.x, "sh": la.y, "whip": (la.y - la0.y) / 0.004, "ph": swim_wave_phi - split}
			sa_scis += la.x * -side * 0.5
		# (as authored, on this body's rib cage: the chain below keeps Thalassa's neck -> waist line, so its metres go by the two links' length)
		sf_tilt = ((y_c - y_n) * (0.140 / NECK_LEN_T) + (y_w - y_c) * (0.175 / WAIST_CHEST_T)) / trunk_k * float(sw_s[2]) / (NECK_LEN_T + WAIST_CHEST_T)
		sc_recoil = y_n     # the neck's own small share of the wave
		swim_axis0 = body_axis_y; swim_back0 = body_back     # the body's mean frame (tests measure the wave in it)
		# m toward her back, against the chest: the trailing hands ride the hips' swing, SW_HAND_LAG of a cycle later
		sc_hip_ride = (SW_HAND_Y * s.kick_wave(_sw_lag(sw_s[3]) + SW_HAND_LAG, _sa_back, 0.0, SW_WARP.x) * wt - y_c) * sc_gain
		sa_hand_env = clampf(s.kick_amp, 0.0, 1.0) * wt     # (swim wave4) 0..1: how hard she kicks (the arms draw in a little; they float out as the kick eases)
		# arms: held back while she travels forward (the legs' condition); swept back slowly, let go slower still
		# (not while she sits, lies or rides: her hands are busy, and this pose is only the base those blend from)
		# (swim r10; critique r9 fault 1 (c): let go at 2.0-2.5 m/s both elbows bent from 20 to 66 deg and opened out to
		# 42 deg within 0.5 s, hands on hips) ROOT: let go, the arms' hold was the pose's share of the stream (her legs'
		# fold, dol_goal), which falls within a second of letting go at any speed, so the arms left the trail at 2.5 m/s.
		# The water past a trailing arm holds it on the stream's line while she is fast (Abzu's diver keeps her arms along
		# her body in the glide and floats them forward as she stops): let go, the hold is her speed's (SF_GLIDE_V), and
		# she floats them forward as she comes to rest (her take-up, PD_TAKE)
		var glide_hold := sf_passive * smoothstep(SF_GLIDE_V.x, SF_GLIDE_V.y, spd) * (1.0 - smoothstep(0.04, 0.50, reverse_blend)) * (1.0 - tread) \
			* (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0)))
		# (lever 5 round 2; critique_descent fault 2: "a hung doll", the hands at the hips) ROOT of the trim's arms held in
		# the trail at rest: the arms' hold went by the pose's share of the stream, her legs' fold (their line is the
		# stream's tail), and the trim's legs lie long (m02 TRIM_LEGS), so at rest over the sand it held at 0.84: her arms
		# stayed along her flank and her take-up into the float's arms never came. Keeping her trim (m02 floor_trim) her
		# legs are long by her own choice, not laid by a stream: there the arms' hold is her speed's alone (glide_hold)
		var hold_goal := 0.0 if _act_live(s) else maxf(dol_goal * (1.0 - clampf(s.floor_trim, 0.0, 1.0) * sf_att), glide_hold) * sc_gain
		# (swim r8: round 7 held the trail here until she righted, a stand-in for arms with no dynamics; let go, the arms
		# are the water's now, _arm_pendulum, and the float's scull comes in as her trunk rises, PD_SCULL)
		sf_fwd = hold_goal
		sc_hold.step(hold_goal, 0.62 if hold_goal > sc_hold.x else 0.70, dt)
		# (living hover; natural_critique fault 9: "both arms swing forward together, flare onset on the same tick") the
		# two arms leave the trail one after the other: one follows the hold (sc_hold), the other trails it by
		# SC_HOLD_TRAIL as it lets go (its own take-up; taking the trail up, both at once). The arm that leads is the one
		# opposite the leg that folded first (m02 _fold_lead: a swimmer's limbs cross)
		if not _sc_hold_hist.is_empty() and (_sc_hold_hist[-1] as Vector2).x > total_time: _sc_hold_hist.clear()
		_sc_hold_hist.append(Vector2(total_time, sc_hold.x))
		while _sc_hold_hist.size() > 2 and (_sc_hold_hist[1] as Vector2).x <= total_time - SC_HOLD_TRAIL: _sc_hold_hist.pop_front()
		var h_then: float = sc_hold.x
		var h0: Vector2 = _sc_hold_hist[0]
		if h0.x <= total_time - SC_HOLD_TRAIL and _sc_hold_hist.size() > 1:
			var h1: Vector2 = _sc_hold_hist[1]
			h_then = lerpf(h0.y, h1.y, clampf((total_time - SC_HOLD_TRAIL - h0.x) / maxf(1e-6, h1.x - h0.x), 0.0, 1.0))
		_sc_hold_trail = sc_hold.x if thalassa_exact else maxf(sc_hold.x, h_then)
		_sc_hold_lead = -float(s._fold_lead) if "_fold_lead" in s else -1.0
		if arm_stroke > 0.0 and not thalassa_exact:
			var as_fy: float = get_floor.call(s.pos.x, s.pos.z) if get_floor != null else NAN
			var as_clear: float = s.pos.y - as_fy if is_finite(as_fy) else 99.0
			if people_swim and get_floor != null and _as_w > 0.0: as_clear = minf(as_clear, _ground_ahead(s, get_floor))
			var as_v: float = s.pace if stroke_drives and _as_w > 0.0 else spd     # (her speed swells and falls with each stroke: her pace decides)
			var as_soft: float = s.asked if people_swim and gentle_strokes else 1.0      # how far the stick is held now, not how far she has taken it up: a full stick starts her as ever
			var as_asks: bool = sf_passive < 0.5 or (as_clear > lerpf(AS_SOFT_CLEAR.y, AS_SOFT_CLEAR.x, _as_w) and as_soft > AS_ASKS and as_soft < 0.5 and input_mag > AS_ASKS and absf(BM.wrap_pi(s.yaw - s.att_yaw)) < 0.4)      # (turning round her hands bring her there first)
			var as_can: bool = as_asks and not (s.jet_lead if s.jets else s.sprinting) and as_v < lerpf(AS_FAST.x, AS_FAST.y, _as_w) + (0.5 * s.jet_n if s.jets else 0.0) and as_v > (minf(0.6, as_soft * AS_SLOW.z) if as_soft > AS_ASKS and as_clear > AS_SOFT_CLEAR.x else 0.6) and as_clear > lerpf(AS_CLEAR.y, AS_CLEAR.x, _as_w) and dol_goal > 0.5 and reverse_blend < 0.2 and not _act_live(s) and not (ways_on and turn_heft and _aside(s))
			if people_swim and query != null and (as_can or _as_w > 0.0):      # (girl's swim) knees and elbows go wide: between rocks she glides
				var ps_c: Vector3 = _ps_mid if _ps_mid.distance_to(s.pos) < 1.2 else (s.pos as Vector3)
				var ps_d := PS_ROOM.y
				for ahead: float in PS_AHEAD:
					var ps_h: Dictionary = query.call(ps_c + ((s.vel as Vector3) * ahead if ahead > 0.0 else _ps_ahead * 0.35), PS_ROOM.y, null)
					if not ps_h.is_empty() and absf((ps_h.get("normal", Vector3.UP) as Vector3).y) < 0.75: ps_d = minf(ps_d, float(ps_h.dist))
				if ps_d < lerpf(PS_ROOM.y, PS_ROOM.x, _as_w) or (_ps_room < 0.9 and _as_w <= 0.0): as_can = false
				var ps_to := smoothstep(PS_ROOM.x - 0.12, PS_ROOM.x, ps_d) * smoothstep(AS_CLEAR.x - 0.04, AS_CLEAR.x + 0.08, as_clear)
				if stroke_drives and bool(s.config.has_surface): ps_to *= 1.0 - smoothstep(0.05, 0.35, s.pos.y - float(s.config.surface_y))     # (leaping out of the water there is nothing to stroke)
				_ps_room = move_toward(_ps_room, ps_to, dt / ((GIVES_UP if ps_d > PS_ROOM.x else 0.42) if ps_to < _ps_room else 1.2))      # (given up at once, taken back slowly: between rocks the nearest one changes all the time)
			_as_step(as_can, sc_hold.x > 0.85 and _fl.is_empty() and s.tip_time() < 0.0, as_v, dt, s.stroke_lack if stroke_drives else 0.0, s.jet_lead and s.jets, 1.0 - smoothstep(AS_SLOW.x, 0.30, as_soft) if as_soft > AS_ASKS else 0.0)
		_sf_line = clampf(sc_hold.x, 0.0, 1.0) * (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0)))
		# ---- swim wave4 END
	# ---- swim wave END (torso)
	neck_pos += body_back * sc_recoil     # (swim calib; zero when exact. swim abzu: the surge stand-in is gone, the motor's speed carries the kick)
	var soft := people_swim and turn_heft
	var carve_lat := (_give(-yaw_vel * lerpf(0.036, 0.082, stream_mix), 0.115) if soft else clampf(-yaw_vel * lerpf(0.036, 0.082, stream_mix), -0.115, 0.115)) + cur_r * 0.042
	# (motion10 r2b: the drift's curve on her spine is an ANGLE now, SF_DRIFT_ANG below; the m of carve stay her hips' side, sc_hip_side)
	var carve_sp := carve_lat
	if not thalassa_exact: carve_lat = _give(carve_lat + SF_DRIFT_BEND.x * _sf_curve, 0.115) if soft else clampf(carve_lat + SF_DRIFT_BEND.x * _sf_curve, -0.115, 0.115)     # (swim r6) drifting off her line, the body curves toward the drift (swim r9: held, SF_DRIFT_BEND)
	if thalassa_exact or drift_carve_fault: carve_sp = carve_lat
	# (swim abzu) in a turn the body curves toward where she is going (Abzu: "curve her body towards the direction of
	# her drift"): Thalassa's offsets grew evenly down the spine (a straight trunk, swung); the waist now stays out
	var cv := Vector3(0.32, 0.75, 1.15) if thalassa_exact else Vector3(0.32, 0.75, 1.15).lerp(Vector3(0.10, 0.40, 1.65), stream_mix)
	var sc_hip_side := carve_lat * 0.83 + hip_sway * 1.25     # (swim calib) m to her right: the hips' carve and sway against the chest (the held hands ride with them)
	# (swim r9) ROOT of the heading's run-on as she lets go of a turn (critique r8 fault 3; the motor's turn stopped, the
	# body's heading still ran 12 deg on at up to 48 deg/s, faster than at the release): the curve was laid off the
	# neck, so it swung her whole line, neck to pelvis, 12 deg out of the turn's heading while she turned, and swung it
	# back as the curve relaxed. A bend is about her middle: her line (neck to pelvis) keeps her heading (m02 att_yaw)
	# and the curve bows the chest and waist off it, so relaxing it moves neither her line nor her heading
	var carve_c := carve_sp * (cv.x + cv.y + cv.z) / 0.470 if not thalassa_exact else 0.0
	var chest_pos := (neck_pos + spine_dir * 0.140) + (body_back * w_chest + body_right * (carve_sp * cv.x - carve_c * 0.140 - hip_sway * 0.25))
	var waist_pos := (chest_pos + spine_dir * 0.175) + (body_back * w_waist + body_right * (carve_sp * cv.y - carve_c * 0.175 + hip_sway * 0.45))
	var pelvis_pos := (waist_pos + spine_dir * 0.155) + (body_back * w_pelvis + body_right * (carve_sp * cv.z - carve_c * 0.155 + hip_sway))
	if not thalassa_exact: _kick_eye_dy = cam_pre.y - pelvis_pos.y
	if not thalassa_exact:
		# FIX (stress J2): Thalassa's swim spine used other segment lengths than her standing body (0.140 / 0.175 /
		# 0.155 against 0.118 / 0.195 / 0.160) and added the sway offsets on top, so the torso stretched up to 21 %.
		# Keep the swim bends, but as a chain of the standing lengths.
		# (Route A lever 1) re-lengthening each joint in turn on the BODY's lengths moved the chest off its raw place by
		# its offset x (neck_len / 0.140 - 1) and the waist inherited minus that: -16 % of the chest's heave at
		# Thalassa's 0.118 neck, +49 % against it at the measured 0.208, which cancelled the waist's wave (B20 J20:
		# waist 2 mm, its phase backwards). Lever 1 took each link's raw direction instead; see next
		# (J71, model-agnostic) ROOT of the trunk's bend out of its bands on the measured body AND on Thalassa's own
		# lengths after lever 1 (cruise 9.0 deg a kick at 120 Hz, band 6-8; with Thalassa's lengths still 8.4): the
		# wave was tuned through the chain as it stood (the offsets laid over 0.140 / 0.175 / 0.155, each joint then
		# re-lengthened in turn from the one above: the waist's line took 0.157 of the chest's offset with it and
		# turned over 0.197 m, not 0.175), so that chain on Thalassa's lengths IS the authored spine. Lever 1 took each
		# link's raw direction instead, which changed the authored lines on every body (the rib cage's swing 6.1 ->
		# 5.0 deg a kick, the mid-back's x 1.13), and the body's own lengths changed them again (the rib cage's line is
		# the chord neck -> waist: with a 0.208 m neck link in it, 0.66 of its tilt). So: lay Thalassa's spine as
		# authored (c_t, w_t, p_t) and give this body its three drawn lines: the rib cage's (waist -> skull base, the
		# chest's up axis), the mid-back's (chest -> waist) and the pelvis' (waist -> pelvis); the chest joint sits
		# where its own two lengths meet on them. The identity on Thalassa's lengths (67dbfa7's spine exactly).
		# With the breath's share out (BR_EXT_WAVE), trunk_bend_pp at 20 / 120 Hz: cruise 7.5 / 9.0 -> 6.51 / 7.76 (band
		# 6-8; 67dbfa7 6.53 / 7.64), boost 10.5 / 10.4 -> 11.88 / 11.60 (band 10-12; 67dbfa7 11.84 / 11.70); the rig's
		# neck -> waist line swings 5.0 -> 6.1 deg a cruise kick as tuned
		var c_t := neck_pos + BM.nrm(chest_pos - neck_pos) * NECK_LEN_T
		var w_t := c_t + BM.nrm(waist_pos - c_t) * WAIST_CHEST_T
		var p_t := w_t + BM.nrm(pelvis_pos - w_t) * PELVIS_WAIST_T
		var d_rib := BM.nrm(w_t - neck_pos); var d_mid := BM.nrm(w_t - c_t)
		var rm := d_rib.dot(d_mid)
		waist_pos = neck_pos + d_rib * (waist_chest_len * rm + sqrt(maxf(neck_len * neck_len - waist_chest_len * waist_chest_len * (1.0 - rm * rm), 0.0)))
		chest_pos = waist_pos - d_mid * waist_chest_len
		pelvis_pos = waist_pos + BM.nrm(p_t - w_t) * pelvis_waist_len
		if not drift_carve_fault and absf(_sf_curve) > 1e-5:
			# (motion10 r2b; J71 turn exit curve_held_s 0.44-0.45 s on the measured body, at least 1) ROOT: the drift's
			# curve was m of carve (SF_DRIFT_BEND.x, 5 mm) laid through the turn's carve shape (cv, which goes with
			# stream_mix: as she slows and folds the same 5 mm bent her spine 2.8 -> 1.5 deg, while the curve itself was
			# still held) and then through the chain above (on a body whose neck link is 0.208 m the head end's line,
			# chest -> skull base, takes 0.72 of the authored tilt). So the angle her spine showed was the stream's and
			# the body's, not the drift's: 3.9 deg a second after the release, under 2.5 half a second later, with her
			# drift still 1.2 m/s. The art direction is an angle ("the 3-5 deg spine curve ... held for 1 s or more",
			# critique r8 fault 3): it is drawn as one, on the body's own three links, whatever their lengths and
			# whatever the stream: the head end's line (chest -> skull base) and the pelvis' line (waist -> pelvis) each
			# turn half of it toward the drift, the mid-back's the little that keeps her pelvis on her line (r9: a bend
			# about her middle moves neither her line nor her heading)
			var th_d := SF_DRIFT_ANG * _sf_curve
			var t_h := tan(th_d * 0.5)
			var t_m := tan(th_d * 0.5 * (neck_len - pelvis_waist_len) / maxf(1e-4, waist_chest_len))
			var u_top := BM.nrm(BM.nrm(chest_pos - neck_pos) - body_right * t_h)
			var u_mid := BM.nrm(BM.nrm(waist_pos - chest_pos) + body_right * t_m)
			var u_low := BM.nrm(BM.nrm(pelvis_pos - waist_pos) + body_right * t_h)
			# (the pelvis stays where it was across her: the mid-back's turn takes up what the three sines leave, 1e-4 m)
			var side_was := (pelvis_pos - neck_pos).dot(body_right)
			var side_now := (u_top * neck_len + u_mid * waist_chest_len + u_low * pelvis_waist_len).dot(body_right)
			u_mid = BM.nrm(u_mid + body_right * ((side_was - side_now) / maxf(1e-4, waist_chest_len)))
			chest_pos = neck_pos + u_top * neck_len
			waist_pos = chest_pos + u_mid * waist_chest_len
			pelvis_pos = waist_pos + u_low * pelvis_waist_len
	var sh_l_off := sin(arm_phase * 0.85 + 0.3) * 0.010 + swim_blend * 0.014
	var sh_r_off := sin(arm_phase * 0.85 + 1.1) * 0.010 + swim_blend * 0.014
	var nbp_roll := lerpf(0.036, 0.020, clampf(effort, 0.0, 1.0))
	if not thalassa_exact: nbp_roll = lerpf(nbp_roll, 0.008, _sf_line)     # (swim flow) streaming, the shoulders lie back in the body's line (they sat 2 cm toward the belly: rounded)
	var shoulder_l := chest_pos + (body_right * -shoulder_half_w + (body_axis_y * (0.044 + sh_l_off) + body_belly * nbp_roll))
	var shoulder_r := chest_pos + (body_right * shoulder_half_w + (body_axis_y * (0.044 + sh_r_off) + body_belly * nbp_roll))
	var clavicle_l := chest_pos.lerp(shoulder_l, 0.45)
	var clavicle_r := chest_pos.lerp(shoulder_r, 0.45)
	var hip_roll := sin(kick_phase) * lerpf(0.024, 0.048, swim_fluid) * (1.0 - glide_blend * 0.15) + clampf(cur_b * 0.018, -0.025, 0.025)
	var hip_yaw := cos(kick_phase) * lerpf(0.012, 0.026, swim_fluid) * (1.0 - glide_blend * 0.15)
	if not thalassa_exact:     # (swim wave) legs together: the pelvis tilts with the wave, it hardly rolls
		# (swim abzu) Thalassa's roll runs on the scull's clock; travelling, the pelvis rolls with the packet's own scissor (a flutter rolls, legs together it does not)
		# (swim flow: hovering she does not scull; the hips' roll and yaw on the scull's clock were a walk on the spot)
		hip_roll = hip_roll * (1.0 - swim_dol) * (1.0 - 0.7 * sa_idle) + 0.10 * sa_scis * swim_dol; hip_yaw *= (1.0 - swim_dol) * (1.0 - 0.7 * sa_idle)
	var hip_l := pelvis_pos + (body_right * -hip_half_w + (body_back * hip_roll + body_axis_y * hip_yaw))
	var hip_r := pelvis_pos + (body_right * hip_half_w + (body_back * -hip_roll + body_axis_y * -hip_yaw))
	if not thalassa_exact:
		# FIX (stress J2): Thalassa slid the hip joints sideways for the kick roll, widening the pelvis up to 30 %;
		# turn the offset into a tilt of a rigid pelvis instead (same direction, fixed width)
		hip_l = pelvis_pos + BM.nrm(hip_l - pelvis_pos) * hip_half_w
		hip_r = pelvis_pos + BM.nrm(hip_r - pelvis_pos) * hip_half_w

	var breath_scale := 1.0 + sin(breath_phase) * 0.025
	if not thalassa_exact and brain_out.has("breathCentered"): breath_scale = 1.0 + _breath_wave() * 0.024     # (the brain's breath, as on land)
	var chest_axis_y := BM.nrm(neck_pos - waist_pos)
	var chest_x := BM.nrm(chest_axis_y.cross(body_back))
	var chest_z := chest_x.cross(chest_axis_y)
	var chest_mat := BM.basis_xf(chest_pos, chest_x, chest_axis_y, chest_z, breath_scale, 1.0, breath_scale)
	var pelv_axis_y := BM.nrm(waist_pos - pelvis_pos)
	var turn_twist := _give(-yaw_vel * 0.10 + cur_r * 0.06, 0.22) if soft else clampf(-yaw_vel * 0.10 + cur_r * 0.06, -0.22, 0.22)
	var pelv_twist := sin(kick_phase) * lerpf(0.14, 0.29, swim_fluid) * (1.0 - glide_blend * 0.16) + turn_twist
	if not thalassa_exact:     # (swim wave; swim abzu: the flutter's twist is the packet's scissor)
		pelv_twist = (pelv_twist - turn_twist) * (1.0 - swim_dol) * (1.0 - 0.7 * sa_idle) + turn_twist + 0.35 * sa_scis * swim_dol
	var pelv_back_r := BM.nrm(body_back * cos(pelv_twist) + body_right * sin(pelv_twist))
	var pelv_x := BM.nrm(pelv_axis_y.cross(pelv_back_r))
	var pelv_z := pelv_x.cross(pelv_axis_y)
	var pelvis_mat := BM.basis_xf(pelvis_pos, pelv_x, pelv_axis_y, pelv_z)

	var chest_fwd_swim := -chest_z
	var crossing := absf(s.pos.y - s.config.surface_y) < 0.72 and absf(s.vel.y) > 1.15
	var brain_ctx := {
		"mode": "swim", "headPos": cam_anchor, "bodyFwd": chest_fwd_swim, "bodyRight": chest_x, "bodyUp": chest_axis_y,
		"visionFwd": fwd_look, "visionRight": right_look, "visionUp": head_up,
		"cameraFwd": sense.cameraFwd if (sense != null and sense.get("cameraFwd") != null) else fwd_look,
		"bodyBelly": body_belly, "swimAxisY": body_axis_y, "shoulderL": shoulder_l, "shoulderR": shoulder_r,
		"restHandWorldL": chest_pos + (body_right * -0.34 + body_belly * 0.40), "restHandWorldR": chest_pos + (body_right * 0.34 + body_belly * 0.40),
		"desiredLookDir": fwd_look, "speed": spd, "desSpeed": spd, "sprinting": s.sprinting, "btnPhase": bp, "yawRate": yaw_vel,
		"impactShake": impact_energy, "inCriticalTransition": crossing or s.shore_dive_arc_timer > 0.0,
		"objectiveFocus": {"label": "WATER ENTRY", "dir": fwd_look, "holdSec": 0.45} if crossing else null,
		"getFloorHeight": get_floor, "queryNearestSurface": query,
		"colliders": sense.get("colliders") if sense != null else null, "pois": sense.get("pois") if sense != null else null}
	var brain_swim: Dictionary
	if thalassa_exact:
		brain_swim = brain.update(dt, brain_ctx)
	else:
		# ROOT (brain port): ik-rig.js stepped the brain in this swim pose AND again in the walk pose whenever she stood
		# or waded, alternating 'swim' and 'deck_walk' contexts: the breath ran at twice its rate on land, every land idle
		# glance was cancelled by the swim step the next call, the contrapposto spring was pulled back to 0 each tick.
		# One step per rig step now, in the context she is mostly in (ground walk blend 0.5); the other pose reuses it.
		brain_ctx["checkLineOfSight"] = sense.get("checkLineOfSight") if sense != null else null
		brain_ctx["effort"] = clampf(0.45 * active_stroke + 0.55 * maxf(sprint_blend, _jet_work), 0.0, 1.0)     # breath drive (see the brain)
		if "beats" in brain: brain.beats = _beats()
		if _beats(): brain_ctx.effort = clampf(brain_ctx.effort + 0.30 * (scull._go if scull.on else 0.0) + 0.25 * ways.w * (1.0 - active_stroke) + 0.12 * clampf(s.vel.y / 1.5, 0.0, 1.0) * active_stroke, 0.0, 1.0)      # turning herself round, swimming back or to the side and climbing are work too
		if _beats(): var bt = _breath_beat(s); if bt != null: brain_ctx["beat"] = bt
		brain_ctx["cadenceHz"] = _br_arm_hz; brain_ctx["cadenceLock"] = clampf(1.0 - s.ground_walk_blend * 2.0, 0.0, 1.0)     # (breath clock)
		if s.ground_walk_blend >= 0.5 and not brain_out.is_empty():
			brain_swim = brain_out
		else:
			_moment(s, brain_ctx, BM.right(body_yaw), BM.fwd(body_yaw, 0.0), dt)
			brain_swim = brain.update(dt, brain_ctx)
			_brain_fresh = true
	brain_out = brain_swim

	var ubr_base := fposmod(arm_phase, TAU) / TAU
	if on_stroke_pull != null and swim_blend > 0.28 and prev_ubr < 0.48 and ubr_base >= 0.48 and sc_hold.x < 0.5:     # (swim calib: held arms do not pull)
		on_stroke_pull.call(clampf(swim_blend * (0.7 + sprint_blend * 0.35), 0.25, 1.0))
	prev_ubr = ubr_base
	var surf_env = {"floor_height": get_floor, "nearest_surface": query} if s.ground_walk_blend < 0.15 else null
	if surf_env != null and not thalassa_exact and env.has("point_solid"): surf_env["point_solid"] = env.point_solid; surf_env["ray"] = env.get("ray")
	if surf_env != null and get_floor == null and query == null: surf_env = null

	# rad: the trailing arm's soft elbow (swim r8: let go, its give is the arm's own in the water, _arm_pendulum)
	var sf_elbow := SF_ELBOW + 0.04 * sa_hand_env
	if not thalassa_exact and _sa_back <= 0.0:
		# (swim r9) let go, how far she has come to rest: the float's scull grows with it over PD_SCULL_K.y (and lets go
		# within a few tenths of a second once she moves); one step a frame, as the pendulum's
		var rs_goal := 1.0 - smoothstep(PD_SCULL_K.z, PD_SCULL_K.z + 2.0, spd)
		var rs_dt := _pd_frame if _pd_frame > 0.0 else dt
		_sc_rest = lerpf(_sc_rest, rs_goal, BM.expk(1.0 / PD_SCULL_K.y if rs_goal > _sc_rest else 4.0, rs_dt))
		_pd_act_t = (_pd_act_t + rs_dt) if _act_live(s) else 0.0     # (swim r9) how long an act has had the arm (PD_HANDOFF_S)
		# (swim r10) her trunk's turn toward her belly, deg/s (her take-up's pace, PD_TAKE_PACE)
		var tdn_now := (pelvis_pos - chest_pos).normalized()
		var a_ax := tdn_now.cross(body_belly)
		if _tk_tdn.length() > 0.5 and a_ax.length() > 1e-4 and rs_dt > 0.0:
			_tk_w = lerpf(_tk_w, rad_to_deg(_tk_tdn.cross(tdn_now).dot(a_ax.normalized()) / rs_dt), BM.expk(1.0 / 0.06, rs_dt))
		_tk_tdn = tdn_now
	# (lever 5 round 2; critique_descent fault 2: the trim's hands at her hips, "reuse the float arms, turned into the
	# prone frame") her sculling hands hold her against the water's lift and her weight: the scull's plane is the
	# water's level, not her chest's. Upright (the float) the two are one; keeping her trim prone (m02 floor_trim) the
	# float's arms are laid out level from her shoulders: in front of them, under her head, sculling level. sc_lv_th
	# turns the hover's arm (its place, its sweep, the relaxed posture PD_REST and its elbow's pole) from her chest's
	# frame (along her axis, toward her belly) into the level one (up, ahead along her heading) by her pitch off upright
	# (living hover; critique fault 9) her arms take her trim as her body does (_ft_arm, above)
	var sc_lv_th := (PI * 0.5 - body_pitch) * _ft_arm * sf_att if not thalassa_exact else 0.0
	_fl_step(dt, s)     # (r3 flow)
	var sc_lv := func(v: Vector3) -> Vector3:     # (right, along her axis, toward her belly): the level frame's place in her chest's
		return Vector3(v.x, v.y * cos(sc_lv_th) + v.z * sin(sc_lv_th), -v.y * sin(sc_lv_th) + v.z * cos(sc_lv_th))
	var solve_arm := func(side: float, override_target = null) -> Dictionary:
		var asym_amp := 0.94 if side < 0 else 1.06
		var asym_lead := 0.0 if side < 0 else 0.032
		var wander_r := sin(total_time * (1.13 if side < 0 else 0.89) + side * 1.4) * 0.022
		var wander_y := cos(total_time * (0.77 if side < 0 else 1.03) + side * 0.7) * 0.020
		var wander_b := sin(total_time * (0.61 if side < 0 else 0.79) + 2.0) * 0.016
		var p_idle := arm_phase * (0.97 if side < 0 else 1.03) + (0.96 if side > 0 else 0.0)
		var p_tread := total_time * 2.35 + (0.55 if side > 0 else 0.0)
		var tread_r := side * (0.33 + sin(p_tread) * 0.115 * asym_amp) + wander_r * 0.5
		var tread_y := -0.15 + sin(p_tread * 2.0) * 0.036 + wander_y * 0.5
		var tread_b := 0.28 + cos(p_tread) * 0.085 + wander_b * 0.5
		var idle_r := lerpf(side * (0.37 + sin(p_idle) * 0.075 * asym_amp) + wander_r, tread_r, tread)
		var idle_y := lerpf(-0.02 + sin(p_idle * 2.0 + 0.35) * 0.042 + wander_y, tread_y, tread)
		var idle_b := lerpf(0.50 + cos(p_idle) * 0.055 + wander_b, tread_b, tread)
		# (swim r9) let go, the float's arms come in as she slows (_sc_rest), not only as her legs fold (sa_idle: they
		# folded late, as she rose, and the arms' take-up waited for them)
		var nbp_w := sa_idle if thalassa_exact else maxf(sa_idle, _sc_rest * sf_passive * (1.0 - tread) * (1.0 - near_bottom))
		_hold["L" if side < 0.0 else "R"] = nbp_w * float(_sc_grow.get(side, 1.0))
		var calm := calm_hands and hands_work and people_swim and not thalassa_exact
		var sc_do := 0.0; var sc_pole := 0.0     # (swim r9) m: the scull swings the upper arm in and out (the elbow's pole with it)
		if not thalassa_exact and nbp_w > 0.0:
			# (swim wave4) the hover is a relaxed tread: the hands scull in front of her at waist height, elbows bent, a slow
			# figure of eight on the scull's clock (out and in once a beat, rising and reaching twice), the two hands a
			# little apart in time; the trunk's sway carries them. (Lever 4c held the arms straight out and still: a
			# scarecrow; lever 4b hung them low; Thalassa's were a sleepwalker's.)
			var sc_th := (_calm_th if calm else kick_phase) + side * SW_SCULL_SPLIT
			# (swim r10) the scull keeps no clock (SW_SCULL_WOB): each hand wanders off the beat on two tides of its own
			if not thalassa_exact:
				sc_th += SW_SCULL_WOB.x * sin(total_time * (0.83 if side < 0 else 0.97) + side * 0.9) + SW_SCULL_WOB.y * sin(total_time * (1.71 if side < 0 else 1.49) + 2.1 + side)
			var td := _sa_tide(total_time, 0.75 + side * (1.40 if not thalassa_exact else 0.18))     # (swim r10: the two hands' drift on the tide half a beat apart, 0.18 rad had them drift together and their sweeps correlate 0.6 in the end float)
			# (swim r8) round the shoulder: the hand's moves off its mid place lose their part along the shoulder-hand line
			# (the shoulder from the chest as shoulder_l / shoulder_r below, its x unsigned: the hover is mirrored by side)
			var sc_g: float = _sc_grow.get(side, 1.0)
			if _sa_back <= 0.0:     # (one step a frame, as the pendulum's)
				var sc_to: float = 1.0 - _pd_pas.get(side, 0.0)
				sc_g = lerpf(sc_g, sc_to, BM.expk(1.0 / (SW_SCULL_GROW_S * (1.0 if sc_to > sc_g else 0.25)), _pd_frame if _pd_frame > 0.0 else dt))
				_sc_grow[side] = sc_g
			var sc_sw := SW_HOVER_SCULL.x * (1.0 + (0.0 if calm else HAND_SWEEP) * _hw_deep if hands_work and people_swim else 1.0) * asym_amp * sin(sc_th) * sc_g * (1.0 + SW_SCULL_WOB.z * (1.0 - 0.5 * _ft_arm * sf_att) * sin(total_time * (0.41 if side < 0 else 0.53) + side * 1.7))
			sc_sw *= lerpf(1.0, SW_TRIM_SCULL, _ft_arm * sf_att)     # (lever 5 r2) keeping her trim her sculls hold her (fault 2: 8-15 cm)
			sc_pole = (SW_SCULL_POLE.x * asym_amp * sin(sc_th) * sc_g + side * SW_SCULL_POLE.y) * nbp_w
			if calm: sc_do = sc_g * _hw_deep      # (near the sand the old float, ready to feel for it)
			sc_pole *= 1.0 - sc_do
			var hv_u := (SW_HOVER_ARM - Vector3(shoulder_half_w, 0.044 + (sh_l_off if side < 0 else sh_r_off), nbp_roll)).normalized()
			var hv_d := Vector3(SW_HOVER_SWEEP.x * sc_sw + side * wander_r * 0.5, SW_HOVER_SCULL.y * sin(2.0 * sc_th + 0.6) + wander_y * 0.5 + SA_TIDE.y * 0.6 * td,
				SW_HOVER_SWEEP.y * sc_sw + SW_HOVER_SCULL.z * cos(2.0 * sc_th + 0.6) + wander_b * 0.5 - SA_TIDE.y * td)
			hv_d -= hv_u * hv_u.dot(hv_d)
			var hv_at := SW_HOVER_ARM + Vector3(side * SW_HOVER_ASYM, 0.0, 0.0) + hv_d
			if sc_do > 0.0: hv_at = hv_at.lerp(scull_at(sc_th) + Vector3(side * wander_r, wander_y, wander_b) * 0.5, sc_do)
			idle_r = lerpf(idle_r, side * hv_at.x, nbp_w); idle_y = lerpf(idle_y, hv_at.y, nbp_w); idle_b = lerpf(idle_b, hv_at.z, nbp_w)
			if sc_lv_th != 0.0:     # (lever 5 r2) the scull laid level (see sc_lv), level with her shoulders (SW_TRIM_ARM_UP: close under her, a diver's)
				var lvp: Vector3 = sc_lv.call(Vector3(idle_r, idle_y + SW_TRIM_ARM_UP * _ft_arm, idle_b))
				idle_y = lvp.y; idle_b = lvp.z
		var ubr := fmod(ubr_base + asym_lead, 1.0)
		var sp := sprint_blend
		var br_r: float; var br_y: float; var br_b: float; var pull := 0.0
		var glide_end := lerpf(0.38, 0.48, sp)
		var pull_end := lerpf(0.74, 0.78, sp)
		if ubr < glide_end:
			var k := pow(smoothstep(0.0, glide_end, ubr), 0.82)
			br_r = side * lerpf(0.18, lerpf(0.145, 0.11, sp), k) + wander_r * 0.45
			br_y = lerpf(0.46, lerpf(0.62, 0.68, sp), k) + wander_y * 0.45
			br_b = lerpf(0.08, lerpf(0.05, 0.03, sp), k)
		elif ubr < pull_end:
			var k := pow(clampf((ubr - glide_end) / maxf(0.01, pull_end - glide_end), 0.0, 1.0), 0.78)
			var arc := sin(k * PI)
			br_r = side * (lerpf(0.145, 0.11, sp) + arc * lerpf(0.37, 0.45, sp) * asym_amp + k * 0.16)
			br_y = lerpf(lerpf(0.62, 0.68, sp), lerpf(0.01, -0.07, sp), k) + wander_y * 0.35
			br_b = 0.05 + arc * lerpf(0.14, 0.19, sp)
			pull = arc
		else:
			var k := smoothstep(pull_end, 1.0, ubr)
			br_r = side * lerpf(0.31, 0.18, k) + wander_r * 0.5
			br_y = lerpf(lerpf(0.01, -0.07, sp), 0.46, k)
			br_b = lerpf(0.15, 0.08, k)
		# (swim flow) travelling forward the arms go from the hover straight back to the trail: the breaststroke's
		# glide (hands 0.5 m ahead) came in first with her speed, a flick forward before the sweep back
		var sf_br := swim_blend * (1.0 - sf_fwd)
		var lr := lerpf(idle_r, br_r, sf_br)
		var ly := lerpf(idle_y, br_y, sf_br)
		var lb := lerpf(idle_b, br_b, sf_br)
		var hw := clampf(sc_hold.x if side == _sc_hold_lead else _sc_hold_trail, 0.0, 1.0)     # (swim calib) arms held back along the body while she travels forward (living hover: the trailing arm's own)
		# (swim r10: round 9 eased the trail out here as she slowed, hw *= 1 - _sc_rest, from 2.4 m/s, so the drawn arm left
		# the trail at speed; let go, the hold is her speed's now, sc_hold's glide_hold, and her take-up floats the arm forward)
		var sf_hold_at := Vector3(side * SC_ARM_HOLD.x, SC_ARM_HOLD.y, SC_ARM_HOLD.z)
		# (swim r10) the push-off pull's end: the trailing arm (along the flank from the shoulder, the elbow soft, as the
		# held trail below) swung PO_BACK behind her line, the pull's finish (PO_ARM retired)
		var po_reach := sqrt(upper_arm_len * upper_arm_len + forearm_len * forearm_len + 2.0 * upper_arm_len * forearm_len * cos(sf_elbow))
		var po_out := SF_ARM.x + 0.11 * (1.0 - sa_hand_env) - 0.04 * sprint_blend
		var po_fl := SF_ARM.y - PO_BACK
		var po_end := Vector3(side * shoulder_half_w, 0.044 + (sh_l_off if side < 0 else sh_r_off), nbp_roll) \
			+ Vector3(side * sin(po_out) * cos(po_fl), -cos(po_out) * cos(po_fl), sin(po_fl)) * po_reach
		if hw > 0.0:
			# on the way back the hands sweep out (the pull); held, they ride with the hips' swing and wander a little
			# (swim abzu) held, the hands are not welded to the hips: they ride the hips' swing a little late (SW_HAND_LAG),
			# draw in as she kicks and float out a little as the kick eases; a boost tucks them in
			# (swim flow) the arm trails from the SHOULDER, along the body with a soft elbow (lever 4b placed the hand
			# from the chest 4 cm short of the arm's reach: elbows at 50 deg); the elbow gives a little as the packet
			# passes and with the swell
			var sf_el := sf_elbow
			var sf_reach := sqrt(upper_arm_len * upper_arm_len + forearm_len * forearm_len + 2.0 * upper_arm_len * forearm_len * cos(sf_el))
			var sf_out := SF_ARM.x + 0.11 * (1.0 - sa_hand_env) - 0.04 * sprint_blend     # (swim r5: they float out 5 cm as the kick eases, in a light kick and in a drift; 0.045)
			# (swim r8: round 6-7 floated the loose arms out here by her slowing, SF_DRIFT_ARM / SF_DRIFT_FLEX; they are the
			# water's now, _arm_pendulum: they carry on as she slows and the stream lays them back)
			var sf_fl := SF_ARM.y
			# (her jets) carried, her hands are her rudders: a little out from her thighs, and in a turn the inner one opens to the water, the outer one tucks in
			if s.jets and s.jet_carry > 0.0:
				var steer := clampf(-s.att_yaw_rate * side / JET_RUDDER.z, -1.0, 1.0)
				_jet_rud[side] = lerpf(float(_jet_rud[side]), (JET_RUDDER.x + JET_RUDDER.y * steer) * s.jet_carry, BM.expk(4.0, dt)); sf_out += float(_jet_rud[side])
			elif float(_jet_rud[side]) != 0.0: _jet_rud[side] = lerpf(float(_jet_rud[side]), 0.0, BM.expk(4.0, dt)); sf_out += float(_jet_rud[side])
			var sf_sh := Vector3(side * shoulder_half_w, 0.044 + (sh_l_off if side < 0 else sh_r_off), nbp_roll)     # the shoulder from the chest: right, along the axis, toward the belly
			var sf_h := sf_sh + Vector3(side * sin(sf_out) * cos(sf_fl), -cos(sf_out) * cos(sf_fl), sin(sf_fl)) * sf_reach
			# (swim wave4) ROOT of the arm off the flank in a turn (critique r3: "the upper arm lifts off the body"): the
			# hand rode an estimate of the hips' swing to the side (sc_hip_side: Thalassa's even curve, 0.83 of the
			# carve), but streaming the curve is weighted to the tail and the hips swing out twice as far: one arm
			# stood 10 cm off the flank, the other lay under the belly. The hand rides where the pelvis IS.
			# (swim r10) the sweep out on the way back is the pull's (the stick taken); let go, the arms float forward, not out
			lr = lerpf(lr, sf_h.x + wander_r * 0.4 + (pelvis_pos - chest_pos).dot(body_right), hw) + side * sin(PI * hw) * SC_ARM_ARC * (1.0 if thalassa_exact else 1.0 - sf_passive)
			ly = lerpf(ly, sf_h.y, hw)
			lb = lerpf(lb, sf_h.z + wander_b * 0.4 - sc_hip_ride, hw)
			sf_hold_at = Vector3(sf_h.x, sf_h.y, sf_h.z)
		if reverse_blend > 0.02:
			var pr := arm_phase * (1.12 if side < 0 else 1.18) + (0.78 if side > 0 else 0.0)
			lr = lerpf(lr, side * (0.42 + sin(pr) * 0.13 * asym_amp) + wander_r, reverse_blend)
			ly = lerpf(ly, -0.24 + cos(pr) * 0.09 + wander_y, reverse_blend)
			lb = lerpf(lb, 0.22 + sin(pr + 0.45) * 0.09, reverse_blend)
		if str_abs > 0.02:
			var leading := side * strafe_blend > 0.0
			var ps := arm_phase * 1.1 + (0.15 if leading else 1.35)
			var st_r := side * ((0.34 + sin(ps) * 0.09) if leading else (0.26 + cos(ps) * 0.13))
			var st_y := 0.18 + (0.06 if leading else -0.04) + sin(ps) * 0.065
			var st_b := 0.34 + cos(ps) * 0.085
			var sm := str_abs * (1.0 - swim_blend * 0.65)
			lr = lerpf(lr, st_r, sm) - strafe_blend * 0.08
			ly = lerpf(ly, st_y, sm)
			lb = lerpf(lb, st_b, sm)
		if glide_blend > 0.02:
			var gm := glide_blend * (1.0 - reverse_blend) * (1.0 if thalassa_exact else 1.0 - hw)     # (swim r5) drifting forward the arms keep trailing (Thalassa's glide spread them out at the chest: a skydiver)
			lr = lerpf(lr, side * (0.44 + sin(total_time * 0.9 + side) * 0.018), gm)
			ly = lerpf(ly, -0.10 + cos(total_time * 0.7) * 0.02, gm)
			lb = lerpf(lb, 0.14, gm)
		var pure_vert := absf(vert_blend) * (1.0 - swim_blend * 0.75) * (1.0 - hw)     # (swim calib: a dive at a cruise is the body's pitch, not a paddle)
		if pure_vert > 0.04:
			var pv := arm_phase * 1.05 + (0.35 if side > 0 else 0.0)
			if vert_blend > 0.0:
				lr = lerpf(lr, side * (0.32 + sin(pv) * 0.14), pure_vert)
				ly = lerpf(ly, 0.04 - cos(pv) * 0.18, pure_vert)
				lb = lerpf(lb, 0.32 + sin(pv) * 0.08, pure_vert)
			else:
				lr = lerpf(lr, side * (0.28 + sin(pv) * 0.12), pure_vert)
				ly = lerpf(ly, 0.24 + cos(pv) * 0.16, pure_vert)
				lb = lerpf(lb, 0.26 + sin(pv) * 0.06, pure_vert)
		if side < 0 and bp > 0.01:
			lr = lerpf(lr, -0.15, bp * 0.85)
			ly = lerpf(ly, 0.29, bp * 0.85)
			lb = lerpf(lb, 0.42, bp * 0.85)
		var arm_spring = arm_spring_l if side < 0 else arm_spring_r
		var ac: Dictionary = physics_control.get_control("LeftArm" if side < 0 else "RightArm")
		var ak := clampf(ac.angularStrength / 42.0, 0.28, 2.2)
		var aeq := clampf(ac.equilibriumWeight / 9.0, 0.30, 2.2)
		var ain: float = ac.inertiaScale
		var eb := clampf(effort + bp, 0.0, 1.0)
		if not thalassa_exact:
			# (swim calib) held back, the hand lies at the spring's old limits (0.36 m behind the chest, 0.10 m to her
			# back) and Thalassa's neutral posture (hands in front of the chest) pulled it forward: in the stream the
			# water trails the arms, the neutral is the hold
			arm_spring.y.lo = lerpf(-0.36, -0.60, hw); arm_spring.z.lo = lerpf(-0.10, -0.26, hw)
			# (swim abzu) hovering, the neutral is the hover's own pose (Thalassa's NASA posture is the sleepwalker's)
			# (swim r6; critique r5 fault 5: "alive in numbers, nearly still to the eye") ROOT of the scull that hardly
			# showed: the hover's neutral was the scull's MID place, so the spring pulled the hand back toward it with
			# a quarter of its strength, and its damping held the hand against its own speed: of 12 cm drawn, under 7
			# arrived. The scull is her own action: hovering, the neutral is the scull's hand, and the damping acts on
			# the hand's speed against the scull's (velocity feed-forward, below).
			arm_spring.x.neutral = lerpf(lerpf(side * 0.36, lr, sa_idle), sf_hold_at.x, hw)
			arm_spring.y.neutral = lerpf(lerpf(-0.02, ly, sa_idle), sf_hold_at.y, hw); arm_spring.z.neutral = lerpf(lerpf(0.50, lb, sa_idle), sf_hold_at.z, hw)
		# (swim wave4: trailing along the flank the arm is held in the stream; a turn's sideways pull swung both arms 4 cm more to the outside)
		var inertia := Vector3((-acc_r * 0.065 + cur_r * 0.14 - yaw_vel * 0.11) * ain * (1.0 if thalassa_exact else 1.0 - 0.75 * hw), (-acc_y * 0.060 + cur_y * 0.12) * ain, (-acc_b * 0.065 + cur_b * 0.14 + side * yaw_vel * 0.08) * ain)
		var arm_d := lerpf(9.2, 11.4, clampf(effort, 0.0, 1.0)) * sqrt(maxf(0.35, ak))
		if not thalassa_exact:
			var a_tg := Vector3(lr, ly, lb)
			var a_tv: Vector3 = (a_tg - (_sf_arm_tgt.get(side, a_tg) as Vector3)) / maxf(dt, 1e-5)
			_sf_arm_tgt[side] = a_tg
			inertia += a_tv.limit_length(1.5) * (arm_d * sa_idle)     # (clamped: a faster change is a step of the pose, not the scull)
		# (swim r9 finish) held back in the stream (hw), the trailing arm. ROOT of the boost's wrists trailing the pelvis
		# 0.201 of a cycle at 120 Hz (J71 w_wrist_lag_cycle 0.1-0.2; 0.185 at 20-60 Hz): this spring's one explicit step
		# a tick (two at 20-30 Hz) read the arm's lag short at the coarser steps, and stepped at SW_ARM_SUB at every rate
		# the arm trailed 0.200-0.206, near resonance with the boost's 1.1 Hz beat (58 1/s2: 7.6 rad/s against 6.9). The
		# water past a trailing arm holds it on the stream's line by her speed squared (SW_ARM_STREAM)
		var a_ks: float = 0.0 if thalassa_exact else hw * SW_ARM_STREAM * spd * spd
		var sim: Vector3 = arm_spring.step(dt, Vector3(lr, ly, lb), lerpf(30.0, 58.0, eb) * ak, lerpf(9.5, 1.8, eb) * aeq + a_ks, arm_d, inertia,
			0.0 if (thalassa_exact or hw <= 0.0) else SW_ARM_SUB)
		var sh := shoulder_l if side < 0 else shoulder_r
		var pole := sh + (body_right * (side * (0.50 + sin(total_time * 0.8 + side) * 0.04)) + (body_belly * 0.16 + spine_dir * 0.34))
		# (swim calib) held back, the arm points along Thalassa's pole (out and toward the feet), where the elbow's
		# side is undefined (it flipped as the hand swept past); an arm at the side bends with the elbow to her back
		# (swim abzu) the hover's low, wide arm points along that pole too (stress B54c at 20 Hz: the elbow flipped)
		var pw := maxf(hw, sa_idle) if not thalassa_exact else 0.0
		# (swim wave4) trailing, the elbow bows out to the side, hardly toward her back (it stood 5 cm over the shoulder's level)
		if pw > 0.0:
			var held_pole := sh + body_right * (side * 0.36) + body_back * lerpf(0.30, 0.08, hw)
			# (swim r9) hanging in the water the arm is the neutral body posture's (PD_REST): its elbow out and down, under
			# the hand in front of the chest (round 8's hover pole, out and to her back, raised the upper arm 62-75 deg
			# off the trunk's line and laid it 65-90 deg off forward; the posture's is 35-55 and 30-60)
			if not thalassa_exact:
				var hp_s := PD_REST_POLE.lerp(SCULL_ELBOW, sc_do); var hp_l: Vector3 = sc_lv.call(Vector3(0.0, -hp_s.y, hp_s.z))     # (lever 5 r2: laid level in trim, sc_lv)
				held_pole = held_pole.lerp(sh + body_right * (side * (hp_s.x + sc_pole)) + body_axis_y * hp_l.y + body_belly * hp_l.z, sa_idle * (1.0 - hw))
			pole = pole.lerp(held_pole, pw)
		# (J71, model-agnostic) the authored hand place on this body's arm (arm_place), about the pole the arm is then SOLVED
		# with (computed above, before the place: it does not depend on it). ROOT of the hover's forearms 25.1-25.3 deg above
		# the trunk's level plane (fa_up_hi, 25 at most) and the float's wrists 23.0 cm outside the shoulder line (w_out_hi,
		# 22.4): the place was laid about the swim's pole (the elbow out to the side) while the hover's arm is solved about
		# the neutral posture's (the elbow out and down), so the retargeted arm was not the authored shape: its forearm
		# pointed 0.37 across (0.27 authored) and 0.37 up (0.35). And ROOT of the trailing wrists 15.4 cm off the thigh's
		# axis (trail_off_p98, 15 at most) and the one-tick straightening of both elbows as the take-up began (19.4 -> 11.2
		# deg in two 20 Hz ticks, st_el_rate_max 60.4 deg/s): the held trail's place (sf_h) is already laid from the shoulder
		# at this arm's own reach, and retargeting it again bent Thalassa's arm 55 deg to reach it and laid this arm along
		# that, 1.5 cm further out. The trail's share (hw) keeps its place. fa_up_hi 25.1 -> 23.7 / 23.4, w_out_hi 0.230
		# -> 0.216, trail_off_p98 15.4 -> 13.7, st_el_rate_max 60.4 -> 51.7 (20 Hz)
		var target_a := chest_pos + (body_right * sim.x + (body_axis_y * sim.y + body_belly * sim.z))
		var target := arm_place(sh, target_a, pole).lerp(target_a, hw)
		if not thalassa_exact and hw > 0.0:
			# (swim wave4) ROOT of the elbow's wing in a turn (critique r3: the near arm folded to a triangle, elbow over
			# the back): the trailing hand's target is swung sideways by the hips' carve and the spring's inertia, and
			# every cm it came nearer the shoulder folded the elbow (41 deg). The water trails the arm: it keeps its
			# length (the soft elbow, SF_ELBOW) and only its direction swings.
			var sw_d := target - sh
			var sw_l := sw_d.length()
			var sw_el := sf_elbow
			var sw_reach := sqrt(upper_arm_len * upper_arm_len + forearm_len * forearm_len + 2.0 * upper_arm_len * forearm_len * cos(sw_el))
			if sw_l > 1e-4: target = sh + sw_d * (lerpf(sw_l, sw_reach, hw * hw) / sw_l)
		var tr_w := 0.0     # (living hover) keeping her trim, the long soft arm's share (below)
		var cl_hold := 0.0     # (r3 flow, T5) 0..1: she carries this hand clear of the unfelt sand
		var cl_aim := 0.0      # (r4 launch, R4) 0..1: and the arm's aim, after her take-up's posture (_hand_line_clear)
		if not thalassa_exact:
			# (living hover; natural_critique fault 9: "a crooked, chicken-wing push-up shape, elbows 80-90 deg bent through
			# the glide-in") ROOT: laid level in her trim (sc_lv) the float's sculling hand sits where the upright float
			# keeps it, at its waist, close under her shoulder: the arm folds to reach it. A diver's arms lie long and soft
			# in front of her as she comes in over the sand: keeping her trim (m02 floor_trim) and still gliding in
			# (HV_GLIDE_V) the hand lies out along its line from the shoulder, at the reach of a soft elbow (HV_TRIM_ELBOW);
			# its sweep only swings it. Come to rest she sculls with the float's bent arms (B91's rest, J71 rest_elbow 60-110)
			tr_w = _ft_arm * sf_att * (1.0 - hw) * (0.0 if not _fl.is_empty() else 1.0) * maxf(smoothstep(HV_GLIDE_V.x, HV_GLIDE_V.y, spd), _tch) * (1.0 - (clampf(float((reflex_out.get("L" if side < 0 else "R", {}) as Dictionary).get("w", 0.0)), 0.0, 1.0) if _reflex_on() else 0.0))     # (a hand the reflex takes is the reflex's: its reach starts from the float's arm, as before; (r5 approach) the long arm kept while a touch is under way, _tch)
			if tr_w > 0.0:
				var tr_d := target - sh
				var tr_l := tr_d.length()
				var tr_reach := sqrt(upper_arm_len * upper_arm_len + forearm_len * forearm_len + 2.0 * upper_arm_len * forearm_len * cos(HV_TRIM_ELBOW))
				if tr_l > 1e-4 and tr_l < tr_reach:
					# (touch fix, model-agnostic) ROOT of B91c / B91d J78 natural "a park" (the right fingertips held within 2.5 mm
					# at 55 mm for 0.25 s on the way down, 5 at least; main 6.3): the long arm was laid along the RETARGETED place's
					# line. arm_place keeps the upper arm's line and the forearm's, right for the bent arm; its hand's line from the
					# shoulder then leans to the upper arm's by the forearm's shortness (this body's 0.186 of 0.424, Thalassa's 0.228
					# of 0.473), and stretched along it the glide-in's hand lay 19 mm further out, 26 mm further back and 8 mm further toward her belly
					# than Thalassa's arm x arm_k: the reflex's reach to its spot came from 0.345 m, not 0.318, a tick longer at 20 Hz
					# over a path that dipped 9 mm under its hover. A long arm has one line: the authored hand's from the shoulder
					# (the same on any lengths), taken as the arm is laid long (tr_w). The glide-in's wrist from the shoulder
					# (out, along her axis, toward her belly) 0.317 0.232 0.089 -> 0.298 0.258 0.081 = Thalassa's 0.331 0.290 0.090 x 0.8965
					tr_d = (tr_d / tr_l).slerp((target_a - sh).normalized(), tr_w) * tr_l
					target = sh + tr_d * (lerpf(tr_l, tr_reach, tr_w) / tr_l)
			# (r3 flow, T5) over sand she has not felt yet her free hands are carried clear of it (HV_CLEAR; r4 launch: along
			# her body, _hand_line_clear). (r4 launch: not let go as the reflex takes a hand: the reflex reaches from where
			# the arm is, and the drawn arm swinging forward under it as it reached ran the seabed hand 0.98 m/s, J78)
			# (r4 launch) while the reflex holds the hand the carriage under it lets go slowly (HV_CARRY_T.y): let go there
			# with r3 flow's (1 - w), the drawn arm swung from the carriage to the float's arm under the reflex's reach, and
			# the blended hand came down on the sand at 0.60 m/s (J57 B44 at 20 Hz); held there outright, it stayed carried
			# under the reflex's hand as long as the reflex kept it (seconds after she had felt the sand)
			var cl_g := _ft_arm * sf_att * float(_cl_unfelt[side])
			if get_floor != null:
				var cl_tf: float = get_floor.call(target.x, target.z)
				var cl_sf: float = get_floor.call(sh.x, sh.z)
				if is_finite(cl_tf) and is_finite(cl_sf):     # (HV_NEED)
					var cl_rm: float = (sh.y - cl_sf - HV_CLEAR) / maxf(0.2, -body_belly.y)
					cl_g *= maxf(1.0 - smoothstep(HV_NEED.x, HV_NEED.y, target.y - cl_tf), 1.0 - smoothstep(HV_NEED.z, HV_NEED.w, cl_rm))
			var cl_rw: float = clampf(float((reflex_out.get("L" if side < 0 else "R", {}) as Dictionary).get("w", 0.0)), 0.0, 1.0) if _reflex_on() else 0.0
			var cl_e: float = _cl_e[side]
			# (HV_ROOM) forward, or along her body behind: a trailing hand with little reach left under the shoulder lies back
			# along her body, forward if the hand is in front or there is room (eased, HV_ROOM_T). (r4 rate) a smooth 0..1 of
			# how much room there is (HV_ROOM_W.x either side of HV_ROOM) and how far behind the hand is (HV_ROOM_W.y), taken
			# as the carriage takes the arm up and then only lowered (toward forward) for that carriage. r4 latched a yes/no on
			# the tick the carriage took the arm up and let it go forward on the first tick the room read HV_ROOM 0.20. In B91b
			# the room there is 0.191-0.204 m (her shoulder 7 mm higher at 120 Hz, the room 3-5x that lying level), so the arm
			# went back at 20 Hz and forward at 120 Hz: the wrists 0.84 m apart and the seabed touch 0.73 s apart (J56)
			var cl_d: Vector3 = target - sh
			var cl_beh: float = 1.0 - smoothstep(-HV_ROOM_W.y, HV_ROOM_W.y, cl_d.dot(body_axis_y))
			var cl_bk_now: float = cl_beh     # (r5 approach: a trailing arm stays trailing, whatever the room, until its own hand notices the sand)
			# (r5 approach) the follower: once the other arm's swing is half through, this arm comes forward too (one arm leads,
			# the other follows it to the sand she has felt). Trailing on until its own hand noticed, the second hand's own
			# notice came only as the first hand rested (the reflex's follower rule): it swung round from behind at 13.6 s
			# and rested 1.1 s later than it did, after 5 s held trailing, and its rest's draws fell on B91d's push (J78)
			var cl_go: bool = bool(_cl_noticed[side]) or float(_cl_sw[-side]) >= HV_FOLLOW * HV_SWING_T
			# (r7 ceiling, fault 2c; J96) ROOT of B44's right arm swinging up over her head as she let go (elbow 143-189 mm over
			# the shoulder, 124 deg bent): the choice was taken only on ticks the carriage was wholly off (cl_e <= 1e-3). An
			# earlier carriage, never quite let go (cl_e 0.003-0.004 for seconds on HV_CARRY_T.y), kept the forward choice it
			# took with the hand in front, and the next take-up swung the trailing arm forward past the shoulder. A yes/no on a
			# threshold: the choice now follows the arm while the carriage is weak, held by its take-up (HV_BK_HOLD, smooth)
			if float(_cl_sw[side]) < 0.0 and cl_e < HV_BK_HOLD:
				var bk_f: float = 1.0 - smoothstep(0.0, HV_BK_HOLD, cl_e)
				_cl_bk_go[side] = lerpf(float(_cl_bk_go[side]), cl_bk_now, bk_f); _cl_bk[side] = lerpf(float(_cl_bk[side]), cl_bk_now, bk_f); _cl_bk0[side] = lerpf(float(_cl_bk0[side]), cl_bk_now, bk_f)
			if cl_e <= 1e-3:
				pass
			elif (float(_cl_sw[side]) >= 0.0 and (cl_go or float(_cl_sw[side]) >= 0.5 * HV_SWING_T)) or (cl_go and float(_cl_bk[side]) > 1e-3):
				# (r5 approach) its own hand has noticed the sand, or the other arm has come forward to it: the trailing arm
				# swings forward round her side
				if float(_cl_sw[side]) < 0.0: _cl_sw[side] = 0.0; _cl_bk0[side] = _cl_bk[side]
				# its pace: smoothstep over HV_SWING_T, slowed where that would carry the hand faster than HV_RX_V / (1 - w)
				# round its path (the reflex's reach comes in over the swing, SEABED_VMAX along its own blend: the two add, and
				# the hand they draw stays under J78's NT_VREACH 0.9 m/s), HV_VMAX at most
				var sw_u := clampf(float(_cl_sw[side]) / HV_SWING_T, 0.0, 1.0)
				var sw_v: float = HV_SWING_L * float(_cl_bk0[side]) * 6.0 * sw_u * (1.0 - sw_u) / HV_SWING_T
				# (its hand's reflex idle, a follower's swing: HV_VMAX; eased to the reflex's share as it notices, HV_VLIM_T,
				# done within its noticing before its reach's weight comes in)
				var sw_to: float = HV_VMAX if not bool(_cl_noticed[side]) else minf(HV_VMAX, HV_RX_V * (1.0 - HV_RX_W.x * exp(-pow((cl_rw - HV_RX_W.y) / HV_RX_W.z, 2.0))) / maxf(0.05, 1.0 - cl_rw))
				var sw_lim: float = float(_cl_vlim[side]) + (sw_to - float(_cl_vlim[side])) * (1.0 - exp(-dt / HV_VLIM_T))
				_cl_vlim[side] = sw_lim     # (and its drawn aim, below)
				_cl_sw[side] = float(_cl_sw[side]) + dt * (minf(1.0, sw_lim / sw_v) if sw_v > 1e-4 else 1.0)
				_cl_bk[side] = float(_cl_bk0[side]) * (1.0 - smoothstep(0.0, HV_SWING_T, float(_cl_sw[side])))
			if float(_cl_sw[side]) < 0.0 or float(_cl_bk[side]) <= 1e-3: _cl_vlim[side] = HV_VMAX
			# (r5 approach) a trailing arm is taken up at once (it is where the carriage holds it); its carriage, its swing
			# done, lets go as its own felt sand does (_cl_unfelt, HV_FELT_T), not HV_CARRY_T.y's slow let-go under the
			# reflex on top of it: still 10 % carried as its next reach began 1.4 s on, its hand started 80 mm high and came
			# down on the sand at 0.37 m/s (J57 touch)
			var cl_tau: float = HV_CARRY_T.y if cl_rw >= 0.02 else (HV_CARRY_T.x if side == _sc_hold_lead or float(_cl_bk[side]) > 0.5 else HV_CARRY_T.y)
			if float(_cl_sw[side]) >= HV_SWING_T or (float(_cl_bk[side]) > 0.5 and cl_g > cl_e): cl_tau = HV_CARRY_T.x
			cl_e += (cl_g - cl_e) * (1.0 - exp(-dt / cl_tau))
			_cl_e[side] = cl_e
			if cl_e > 1e-3:
				var cl_t := _hand_line_clear(side, sh, target, cl_e, body_right, body_axis_y, body_belly, get_floor)
				cl_hold = cl_e * smoothstep(0.0, HV_CLEAR_LIFT, cl_t.distance_to(target))
				cl_aim = cl_e
				target = target.lerp(cl_t, smoothstep(0.0, 0.2, cl_e))
		var touch = brain_swim.touchL if side < 0 else brain_swim.touchR
		var cur_brace := 0.0
		var brace_normal = null
		var brace_mode := "swim_glide"
		if touch != null and touch.weight > 0.01 and touch.get("targetWorld") != null and bp < 0.05 and not _reflex_on():     # (reflex) the swim touch is limb_reflex's now
			var max_soft := (upper_arm_len + forearm_len) * 0.90
			var soft_t: Vector3 = touch.targetWorld
			var dtc := sh.distance_to(soft_t)
			if dtc > max_soft and dtc > 1e-4:
				soft_t = sh + (soft_t - sh) * (max_soft / dtc)
			cur_brace = touch.weight
			brace_normal = touch.get("normalWorld")
			brace_mode = touch.get("mode", "swim_glide")
			target = target.lerp(soft_t, cur_brace)
		if side < 0: brace_l = cur_brace
		else: brace_r = cur_brace
		if override_target != null and bp > 0.01:
			target = target.lerp(override_target, smoothstep(0.0, 0.85, bp))
		if cur_brace > 0.05 and brace_normal != null:
			pole += brace_normal * (cur_brace * 0.16)
		# (girl strokes) the stroke's hand and elbow, from this shoulder; a hand that is braced, feeling or holding the torch is not hers to pull with
		var as_w := 0.0
		if _as_w > 0.0:
			as_w = smoothstep(0.0, 1.0, _as_w) * arm_stroke * (1.0 - cur_brace) * (1.0 - bp) * (1.0 - tread) \
				* (1.0 - (clampf(float((reflex_out.get("L" if side < 0 else "R", {}) as Dictionary).get("w", 0.0)), 0.0, 1.0) if _reflex_on() else 0.0))
			_ps_busy = maxf(_ps_busy if side > 0 else 0.0, 1.0 - as_w / maxf(1e-4, smoothstep(0.0, 1.0, _as_w) * arm_stroke))
			if people_swim: as_w = 0.0     # (girl's swim) her own arms stay in the trail under the swimmer's: that is where a stroke comes from and goes back to
			var as_u := _as_u - 0.006 * (1.0 + side)     # (the right hand a hair behind the left)
			var as_l := upper_arm_len + forearm_len
			var as_p := (_as_at(AS_WRIST, as_u) as Vector3).limit_length(AS_REACH) * as_l
			var as_e := _as_at(AS_ELBOW, as_u)
			var as_t := sh + body_right * (side * as_p.x) + body_axis_y * as_p.y + body_belly * as_p.z
			if get_floor != null:
				var as_f: float = get_floor.call(as_t.x, as_t.z)
				if is_finite(as_f):
					var as_h := as_t.y - (as_f + AS_HAND)
					as_t.y = as_f + AS_HAND + 0.5 * (as_h + sqrt(as_h * as_h + 0.0036))     # (never under it, softly)
					as_w *= smoothstep(0.30, 0.45, sh.y - as_f)
			target = target.lerp(as_t, as_w)
			pole = pole.lerp(sh + (body_right * (side * (as_e.x + 0.12)) + body_axis_y * as_e.y + body_belly * as_e.z) * as_l * 1.4, as_w)
		var want_push := Vector3.ZERO
		var hmin := lerpf(0.065, 0.026, cur_brace)
		if query != null:
			var hh: Dictionary = query.call(target, hmin + 0.03, null)
			if not hh.is_empty() and hh.dist < hmin and hh.has("normal"):
				want_push += hh.normal * minf(0.12, hmin - hh.dist)
		if get_floor != null:
			var hfy: float = get_floor.call(target.x, target.z)
			if is_finite(hfy) and target.y < hfy + 0.085:
				want_push.y = maxf(want_push.y, minf(0.14, (hfy + 0.085) - target.y))
		var hpl := want_push.length()
		if hpl > 0.14: want_push *= 0.14 / hpl
		var push_spr = swim_arm_push_l if side < 0 else swim_arm_push_r
		target += push_spr.step(want_push, 0.10, dt)
		var asr := lerpf(0.95, 0.92, cur_brace)
		var asm := lerpf(0.10, 0.05, cur_brace)
		if not thalassa_exact:     # (swim flow) the solver's soft reach stopped the arm at 95 % of its length (36 deg of elbow); trailing, it may all but straighten
			asr = lerpf(asr, 0.994, hw * (1.0 - cur_brace)); asm = lerpf(asm, 0.012, hw * (1.0 - cur_brace))
			# (r4 launch) her carried arm is held long too (in the frame's other passes, the pendulum's own is 0.999: the soft
			# stop drew the carried arm 3 cm short there, its elbow 50 deg)
			asr = lerpf(asr, 0.994, cl_aim); asm = lerpf(asm, 0.012, cl_aim)
		asr = lerpf(asr, 0.994, as_w); asm = lerpf(asm, 0.012, as_w)
		if not thalassa_exact:
			# (swim r8) the arm in the water (_arm_pendulum): the drawn pose is the muscles' aim, held stiffly while she
			# acts and nearly let go when she does not (open water only: on the sand, treading, wading or busy it is drawn)
			# (swim r9) ROOT of the hand's pop as an act takes the arm (a ride's latch in a turn: the hand jumped 14 cm in one
			# step at any tick rate, J5 at 120 Hz; round 8's 8 cm): the swim pose the act blends from switched its arm in one
			# step from where the water held it (the pendulum) to the drawn pose, and the further the relaxed arm floats from
			# the drawn one the bigger the step. It hands over now: over PD_HANDOFF_S the water lets go of the arm and her
			# tone takes it to the drawn pose (the pendulum's own, its speed fed forward), so the act's blend starts from
			# where the arm is
			var pd_hand := (1.0 - smoothstep(0.0, PD_HANDOFF_S, _pd_act_t)) if _act_live(s) else 1.0
			var pd_on := sf_att * (1.0 - near_bottom) * (1.0 - tread) * (1.0 if pd_hand > 0.0 else 0.0)
			_pd_on_w = pd_on * pd_hand
			# leaving the hover her hands pull back past her hips as her tip begins (its first PO_PULL_S), then ride it let
			# go: the flow and her own turning lay them back (critique r7 fault 1: they hung plumb as she tipped)
			var po_w := 0.0
			var po_act := 0.0
			var pt: float = s.tip_time()
			# ROOT (drawn checks D1: B44 at 2.62 s, B91/B91b/B91x at 2.7 s, both forearms and hands 24-37 mm in one tick, 48 mm
			# a tick from rest): the pull hands the arm back over the tip's last 16 % (po_own), and a tip the motor ENDS short
			# of that (tip_time -1 with po_own still 1: she slowed or dived before she was level) dropped the pull's whole
			# share in that tick: the aim jumped 15-20 cm from the pull's finish to the held trail and her tone (PD_K.x) took
			# the arm there in three ticks. A tip that ends with the pull still holding the arm hands it back over
			# PD_HANDOFF_S (the pull's clock runs on from where the tip left it)
			var po_rel := 1.0
			var po_cut := false
			var arm_goes := false
			if pt < 0.0 and _po_tip.has(side):
				var po_el: float = total_time - float(_po_tip[side].t)
				if pd_on > 0.0 and po_el >= 0.0 and po_el < PD_HANDOFF_S and float(_po_tip[side].own) > 1e-3:
					pt = float(_po_tip[side].pt) + po_el
					po_rel = 1.0 - smoothstep(0.0, PD_HANDOFF_S, po_el)
					po_cut = true
				else: _po_tip.erase(side)
			if pd_on > 0.0 and pt >= 0.0:
				var po_p := smoothstep(0.0, PO_PULL_S, pt)
				var po_own := 1.0 - smoothstep(0.84, 1.0, s.tip_progress(PO_OWN_SPAN))     # (r3c: over PO_OWN_SPAN at least)
				if po_cut: po_own = float(_po_tip[side].own) * po_rel
				else: _po_tip[side] = {"pt": pt, "t": total_time, "own": po_own}
				po_w = po_p * po_own
				po_act = 1.0 - smoothstep(PO_PULL_S, PO_PULL_S + 0.35, pt)
				# (swim r10; critique r9 fault 1: after the pull both arms stopped with the upper arm out 39-53 deg, the
				# elbows bent 52-68 and the wrists at the iliac crest for 1.7 s, hands on hips, while she tipped and sped up
				# to 2.3 m/s) ROOT: the pull ended at PO_ARM, a hand 26 cm out at the hip's height, 38 cm from the shoulder
				# (the elbow had to fold to reach it and the pole put it out to the side), and the scull's tone, still up
				# while she hung, held it there. The pull ends with the arm along her flank, its elbow soft, swung PO_BACK
				# behind her line (po_end: the trail's place, the pull's finish), and she holds it there while she tips
				# (pd_strong below: po_w) until her kick's hold takes it over
				# (swim r10; critique r9 fault 1 (b): taking the stick both elbows folded 92 -> 120 deg and the upper arms
				# swung out to 62 deg in 0.2 s, and the pull's hands then read on her hips from the front, the elbows bent
				# 50-70 deg and out) ROOT: the pull ran from the scull's drawn hand (its elbow 122 deg; the floated arm,
				# relaxed, lay at 90), so the push-off's held tone snapped the arm to it first; and its elbow went where the
				# hover's pole put it, out to the side. The pull runs from where the arm is as she takes the stick (_po_from),
				# its elbow turning from its own side to her back (a press: the elbows back, the hands down past the hips)
				var po_end_w := chest_pos + (body_right * po_end.x + (body_axis_y * po_end.y + body_belly * po_end.z))
				# (swim r10: ROOT of a one-tick elbow flip taking the stick at speed, monkey seed 2001 J3: the tip began at 4 m/s.
				# The pendulum's state is last frame's, in the world, and its shoulder has moved on since: read about this
				# frame's shoulder, the pull began 7 cm behind the arm and the elbow's side was that lag's. The arm's shape is
				# read about the shoulder it had)
				if not _po_from.has(side) and _pd.has(side):
					var st_f: Dictionary = _pd[side]
					var f_sh: Vector3 = st_f.sh
					_po_from[side] = {"w": _pd_local(st_f.w - f_sh + sh, chest_pos, body_right, body_axis_y, body_belly), "e": _pd_local(st_f.e - f_sh + sh, chest_pos, body_right, body_axis_y, body_belly)}
					if PO_GOES > 0.0 and people_swim and not thalassa_exact and total_time - float(st_f.get("born", 0.0)) > 0.3:     # (an arm that was only just put there has no way of its own)
						var f_v := (sh - f_sh) / clampf(_pd_frame if _pd_frame > 0.0 else dt, 1e-4, 0.25); st_f["gw"] = ((st_f.wv as Vector3) - f_v).limit_length(PO_MOST); st_f["ge"] = ((st_f.ev as Vector3) - f_v).limit_length(PO_MOST)
						_po_from[side].merge({"vw": _pd_local(st_f.gw, Vector3.ZERO, body_right, body_axis_y, body_belly), "ve": _pd_local(st_f.ge, Vector3.ZERO, body_right, body_axis_y, body_belly), "t": clampf(_pd_frame if _pd_frame > 0.0 else dt, 1e-4, 0.25)}); arm_goes = true
				if _po_from.has(side):
					var pf_w := _pd_world(_po_from[side].w, chest_pos, body_right, body_axis_y, body_belly)
					var pf_e := _pd_world(_po_from[side].e, chest_pos, body_right, body_axis_y, body_belly)
					if _po_from[side].has("vw"):
						var pf_g := PO_GOES * (1.0 - exp(-float(_po_from[side].t) / PO_GOES)); pf_w += _pd_world(_po_from[side].vw, Vector3.ZERO, body_right, body_axis_y, body_belly) * pf_g; pf_e += _pd_world(_po_from[side].ve, Vector3.ZERO, body_right, body_axis_y, body_belly) * pf_g
						if _sa_back <= 0.0: _po_from[side].t += clampf(_pd_frame if _pd_frame > 0.0 else dt, 1e-4, 0.25)
					var pf_u := (pf_w - sh).normalized()
					var pf_off := (pf_e - sh) - pf_u * (pf_e - sh).dot(pf_u)
					var po_pole := sh + body_back * PO_POLE.x + body_right * (side * PO_POLE.y)
					# (the elbow's own side as the pendulum reads it (_arm_pendulum): an arm all but straight has none, and
					# keeps the pole it had)
					var own_pole := pole
					if pf_off.length() > 1e-4: own_pole = pole.lerp(pf_e + pf_off.normalized() * 0.30, smoothstep(0.01, 0.04, pf_off.length()))
					po_pole = own_pole.lerp(po_pole, smoothstep(0.0, PO_POLE.z, po_p))
					var pf_d0 := pf_w - sh
					var pf_d1 := po_end_w - sh
					target = target.lerp(sh + pf_d0.normalized().slerp(pf_d1.normalized(), po_p) * lerpf(pf_d0.length(), pf_d1.length(), smoothstep(0.0, PO_REACH, po_p)), po_own)
					pole = pole.lerp(po_pole, po_own)
				else:
					target = target.lerp(po_end_w, po_w)
			elif pt < 0.0:
				_po_from.erase(side)
			# (r3 flow, T3) leaving a seabed hover her first stroke: see FL_*
			var fl_w := _fl_w(side, hw, sf_passive) if pd_on > 0.0 else 0.0
			if fl_w > 0.0:
				var fp := _fl_path(side, sh, body_right, body_axis_y, body_belly, Vector3(sin(po_out) * cos(SF_ARM.y), -cos(po_out) * cos(SF_ARM.y), sin(SF_ARM.y)), sf_elbow, get_floor)
				if not fp.is_empty():
					target = target.lerp(fp.w, fl_w); pole = pole.lerp(fp.p, fl_w)
					po_w = maxf(po_w, fl_w); po_act = maxf(po_act, fl_w)
			as_w *= pd_on
			if as_w > 0.0: po_w = maxf(po_w, as_w); po_act = maxf(po_act, as_w)
			# what she does with the arm: the scull (let go, as she comes to rest: _sc_rest, swim r9), the strokes and the
			# held trail (the stick held: let go, a drift across or against her line is no stroke), a brace, the torch
			var pd_scull := nbp_w * lerpf(1.0, _sc_rest, sf_passive)
			var pd_stroke := maxf(maxf(sf_br, reverse_blend), maxf(str_abs, pure_vert)) * (1.0 - sf_passive)
			var pd_strong := clampf(maxf(maxf(pd_stroke, maxf(bp, cur_brace)), maxf(hw * (1.0 - sf_passive) * (1.0 - po_w), maxf(po_act, po_w * (1.0 - sf_passive)))), 0.0, 1.0)
			# (swim r10; critique r9 fault 1: let go at 2.0-2.5 m/s both elbows bent from 20 to 66 deg and opened out to
			# 42 deg within 0.4 s, the wrists at the crest, hands on hips for 1.5 s) ROOT: letting go dropped the held
			# trail's tone at once (x (1 - sf_passive) above): the arm was the water's at 2.5 m/s, and the relaxed elbow's
			# give (PD_ELBOW, the float's 80 deg) folded it while the stream still held the upper arm back and the trail's
			# pole swung the elbow out. Let go, she keeps the trail while she glides (Abzu's diver keeps her arms along
			# her body in the glide and floats them forward as she stops): hw fades it as she slows (_sc_rest), and her
			# take-up floats the arm forward from it, shoulder first (the take-up below)
			var pd_glide := hw * sf_passive * (1.0 - po_w)
			var act := clampf(maxf(pd_scull, maxf(pd_strong, pd_glide)), 0.0, 1.0)
			var pas := pd_on * (1.0 - act)
			# (swim r9; critique r8 faults 2 and 4) the scull's tone is low (the arm floats about the hand's path, the
			# water lags it, the trunk's sway swings it), raised by her intent (the stick); the strokes, the held trail,
			# the push-off's pull and a brace are held stiffly (PD_K.x) as before
			var k_tone := lerpf(lerpf(PD_K.y, lerpf(PD_SCULL_K.x, PD_K.x, 1.0 - sf_passive), pd_scull), PD_K.x, pd_strong)
			k_tone = maxf(k_tone, PD_TAKE_K * pd_glide)     # (swim r10) let go, the trail is held lightly (the stream holds it too), with her take-up's tone: the one hands over to the other
			if not (pd_on > 0.0): k_tone = lerpf(PD_K.x, PD_K.y, pas)
			k_tone = lerpf(PD_K.x, k_tone, pd_hand)
			_pd_pas[side] = pas
			if _sa_back <= 0.0:     # (update_swim's catch-up sub-steps see the frame's end state: the pendulum steps the whole frame once)
				var pd_dt := clampf(_pd_frame if _pd_frame > 0.0 else dt, 1e-4, 0.25)
				var t_ik := BM.two_bone(sh, target, pole, upper_arm_len, forearm_len, asr, asm, 138.0)
				var aim_w: Vector3 = t_ik.eff
				var aim_e: Vector3 = t_ik.mid
				# her take-up: when she starts to act with a let-go arm, her aim starts where the arm is and moves to the
				# drawn pose over PD_TAKE.y (a paced voluntary move; the tone that comes in with her act then holds the arm
				# on that path, with no snap toward the pose)
				# (swim r9) the relaxed arm's place, the neutral body posture (PD_REST)
				# (swim r10) its elbow's side is the float's own, out and down under the hand (as the hover's pole above): the
				# pole here was the hold's, the trail's while she still glides, and her take-up aimed the elbow out to the side
				# (swim r10: the take-up's posture is the same for both arms, the scull's handedness (SW_SCULL_POLE.y) taken
				# over with its drawn place at the take-up's end: on the way up the right arm's elbow, further out, read 9 deg
				# ahead of the left's on screen, 5 deg past PD_TAKE_LAG)
				var rp_l: Vector3 = sc_lv.call(Vector3(0.0, -(PD_REST_POLE.y + PD_TAKE_POLE_DN), PD_REST_POLE.z))     # (lever 5 r2: the posture laid level in trim, sc_lv)
				var rw_l: Vector3 = sc_lv.call(PD_REST)
				var r_pole := sh + body_right * (side * (PD_REST_POLE.x + PD_TAKE_POLE_OUT + sc_pole - side * SW_SCULL_POLE.y * nbp_w)) + body_axis_y * rp_l.y + body_belly * rp_l.z
				var r_ik := BM.two_bone(sh, arm_place(sh, chest_pos + (body_right * (side * PD_REST.x) + (body_axis_y * rw_l.y + body_belly * rw_l.z)), r_pole), r_pole, upper_arm_len, forearm_len, 0.999, 0.0, 138.0)
				var tk = _pd_tk.get(side)
				var act0: float = _pd_act.get(side, 1.0)
				_pd_act[side] = act
				var sc0: float = _pd_sc.get(side, 1.0)     # (swim r10) the scull's share last step: the take-up starts as it rises, from the glide's hold too
				_pd_sc[side] = pd_scull
				var k0: float = _pd_kt.get(side, PD_K.x)     # (swim r10) her tone on the arm last step
				var aim_cut := arm_goes     # the aim jumps (its speed is not fed forward this step)
				# (swim r9) let go, her take-up into the float is slow (PD_TAKE.y: the arms drift up into the neutral body
				# posture, then the scull comes in); taking the stick, a stroke's is quick (PD_TAKE.z), from where the arm is
				var tk_slow := not thalassa_exact and pd_strong < PD_TAKE.x and sf_passive > 0.5
				if tk == null and act0 < PD_TAKE.x and act >= PD_TAKE.x and pd_on > 0.3 and _pd.has(side) \
						or (tk == null and tk_slow and sc0 < PD_TAKE.x and pd_scull >= PD_TAKE.x and pd_on > 0.3 and _pd.has(side)) \
						or (tk == null and not tk_slow and pt < 0.0 and k0 <= PD_TAKE_K and k_tone > 2.0 * PD_TAKE_K and pd_on > 0.3 and _pd.has(side)) \
						or (tk != null and tk.slow and not tk_slow):
					var st0: Dictionary = _pd[side]
					# (motion10 r2 elbow) ROOT of both elbows going straight the tick her take-up begins (B101 47.90 s at 20 Hz: 18.5
					# -> 12.7 deg in two ticks, -43 deg/s; 16.2 at 120 Hz: the two rates then took the arm up from different
					# places, the upper arm 4 deg apart) (1) "where the arm is" was the pendulum's place in the WORLD a step ago
					# read against THIS step's chest: at 0.8 m/s she has moved 4 cm in a 20 Hz tick, and the aim began that far
					# behind the arm (the upper arm's lift 19.4 -> 12.8 deg). It is read in the frame the pendulum left it in.
					# (2) see _arm_pendulum: on the tick the aim is cut it stood still in the world
					var tk_c := chest_pos; var tk_r := body_right; var tk_a := body_axis_y; var tk_b := body_belly
					if st0.has("cr") and not thalassa_exact and not take_stale_fault:
						tk_c = (st0.sh as Vector3) + (st0.cr as Vector3); tk_r = st0.br; tk_b = st0.bb
						tk_a = tk_r.cross(tk_b).normalized() * signf(body_axis_y.dot(body_right.cross(body_belly)))
					tk = {"t": -PD_TAKE_LAG if (tk_slow and side < 0.0) else 0.0, "e": _pd_local(st0.e, tk_c, tk_r, tk_a, tk_b), "w": _pd_local(st0.w, tk_c, tk_r, tk_a, tk_b),
						"slow": tk_slow, "d": PD_TAKE.y if tk_slow else (PD_TAKE.z if not thalassa_exact else PD_TAKE.y), "p": 0.0, "k": 0.0, "lw": Vector3.ZERO}
					aim_cut = true
				if tk != null and act < PD_TAKE.x * 0.5:
					tk = null; aim_cut = true     # let go again
				if tk != null:
					var tu := smoothstep(0.0, tk.d, tk.t)
					var tw0 := _pd_world(tk.w, chest_pos, body_right, body_axis_y, body_belly)
					var te0 := _pd_world(tk.e, chest_pos, body_right, body_axis_y, body_belly)
					if tk.slow:
						# (swim r10) paced (PD_TAKE_PACE): her own lift is what the world's swing leaves, the shoulder -> wrist
						# line's turn per unit of the move (tk.k, deg; the bend makes it uneven); into the posture first, the
						# scull's drawn place taken over at its end
						var tk_tdn := (pelvis_pos - chest_pos).normalized()
						var tk_in := [side, sh, te0, tw0, r_ik.mid, r_ik.eff, aim_e, aim_w, tk_tdn, body_right]
						var pc: Vector3 = PD_TAKE_PACE_R if side > 0.0 else PD_TAKE_PACE     # (swim r11) handed (PD_TAKE_PACE_R)
						if thalassa_exact or take_fold_fault:
							# (round 10's and 11's: the turn per unit of the move read off the last step and eased, PD_TAKE_K_EASE)
							if tk.k <= 0.0:
								var w0s := _pd_local(_pd_world(tk.w, chest_pos, body_right, body_axis_y, body_belly), chest_pos, body_right, body_axis_y, body_belly) - _pd_local(sh, chest_pos, body_right, body_axis_y, body_belly)
								var w1s := _pd_local(r_ik.eff, chest_pos, body_right, body_axis_y, body_belly) - _pd_local(sh, chest_pos, body_right, body_axis_y, body_belly)
								w0s.x = 0.0; w1s.x = 0.0
								tk.k = maxf(10.0, rad_to_deg(w0s.angle_to(w1s)) if w0s.length() > 1e-4 and w1s.length() > 1e-4 else 10.0)
							var pace := clampf(pc.x - maxf(0.0, _tk_w), pc.y, pc.z) * smoothstep(0.0, PD_TAKE_IN, tk.t)
							if tk.p > 0.8: pace *= maxf(0.15, (1.0 - tk.p) / 0.2)
							tk.p = minf(1.0, tk.p + pace * pd_dt / tk.k)
						else:
							# (motion10 r2 elbow) ROOT of an arm swinging past her pace (J71 st_swing_max 60-71 deg/s once the fold
							# leads, see _tk_path): the turn per unit of the move was read off the LAST step's aim and eased
							# (PD_TAKE_K_EASE, 0.05 s late), and it changes fast where the fold's share of the line's turn does (53
							# -> 134 deg in 0.3 s, 400 -> 57 as the bend is in): the move ran a step ahead of its own pace each time
							# it steepened (and hung, 57 -> 31 deg/s for 0.1 s, as it eased). It is read off the path itself now,
							# where the move stands (the line a small step on against the line here), stepped at PD_TAKE_STEP
							# whatever the tick
							# (what else turns the line in her chest's frame, the posture laid level as her trunk rights, the twist coming
							# in with time: the line where the move stood, now against a step ago, deg/s toward the move's own turn)
							var l_0 := _tk_line(_tk_path(tk.p, tk.t, tk_in)[1], sh, chest_pos, body_right, body_axis_y, body_belly)
							var l_1 := _tk_line(_tk_path(tk.p + PD_TAKE_DP, tk.t, tk_in)[1], sh, chest_pos, body_right, body_axis_y, body_belly)
							var tk_sp := signf(l_0.y * l_1.z - l_0.z * l_1.y)
							var tk_wt := 0.0
							if tk.lw.length() > 1e-4 and l_0.length() > 1e-4:
								tk_wt = tk_sp * rad_to_deg(atan2(tk.lw.y * l_0.z - tk.lw.z * l_0.y, tk.lw.dot(l_0))) / pd_dt
							var tk_n := maxi(1, ceili(pd_dt / PD_TAKE_STEP - 1e-6))
							var tk_h := pd_dt / tk_n
							for tk_i in tk_n:
								var tt: float = tk.t + tk_h * tk_i
								var l_a := _tk_line(_tk_path(tk.p, tt, tk_in)[1], sh, chest_pos, body_right, body_axis_y, body_belly)
								var l_b := _tk_line(_tk_path(tk.p + PD_TAKE_DP, tt, tk_in)[1], sh, chest_pos, body_right, body_axis_y, body_belly)
								tk.k = clampf(rad_to_deg(l_a.angle_to(l_b)) / PD_TAKE_DP if l_a.length() > 1e-4 and l_b.length() > 1e-4 else 400.0, 5.0, 4000.0)
								var pace_i := clampf(pc.x - maxf(0.0, _tk_w), pc.y, pc.z) * smoothstep(0.0, PD_TAKE_IN, tt)
								if tk.p > 0.8: pace_i *= maxf(0.15, (1.0 - tk.p) / 0.2)
								tk.p = minf(1.0, tk.p + maxf(0.0, pace_i - tk_wt * smoothstep(0.0, PD_TAKE_IN, tt)) * tk_h / tk.k)
							tk.wt = tk_wt
						tu = tk.p
						var tk_o := _tk_path(tk.p, tk.t, tk_in)
						aim_e = tk_o[0]; aim_w = tk_o[1]
						# the elbow's side is the aim's (the pendulum turns its elbow toward it: the hold's pole was the trail's)
						var ua_w := (aim_w - sh).normalized()
						var e_off := (aim_e - sh) - ua_w * (aim_e - sh).dot(ua_w)
						if e_off.length() > 1e-4: pole = aim_e + e_off.normalized() * 0.30
						if not (thalassa_exact or take_fold_fault):
							tk.lw = _tk_line(aim_w, sh, chest_pos, body_right, body_axis_y, body_belly)
						else:
							# (swim r10) the aim line's turn this step, in her chest's frame seen from her side, over the move's step: deg per unit
							# (swim r11: the estimate eased 0.3 a step, three times slower in time at 20 Hz than at 60, so on its
							# first guess (low) the take-up began fast at 20 Hz: the left arm 55 deg/s on screen at 48.4 s in B101
							# against 48 at 60 Hz (51 now). It eases at PD_TAKE_K_EASE per second: 0.3 a step at 60 Hz, as before)
							var lw := _tk_line(aim_w, sh, chest_pos, body_right, body_axis_y, body_belly)
							var dp: float = tk.p - tk.get("p0", 0.0)
							if tk.lw.length() > 1e-4 and dp > 1e-5:
								tk.k = clampf(lerpf(tk.k, rad_to_deg(tk.lw.angle_to(lw)) / dp, BM.expk(PD_TAKE_K_EASE, pd_dt)), 5.0, 400.0)
							tk.lw = lw; tk.p0 = tk.p
					else:
						aim_w = tw0.lerp(aim_w, tu); aim_e = te0.lerp(aim_e, tu)
					tk.t += pd_dt
					if tk.t >= tk.d or (tk.slow and tk.p >= 0.999): tk = null
				_pd_tk[side] = tk
				# (swim r9) her take-up is a paced move of her own: held to its path against the stream's drag (the float's
				# low tone let the stream hold the arms back until she all but stopped, then threw them up)
				# (swim r9) and in its second half that tone eases to the float's own, so that she arrives in the posture the
				# relaxed arm floats in (held stiffly to the posture's drawn place to its end, the elbows sat at 110-113 deg, then
				# opened to 90-100 as the scull's low tone took over, inside the float's first seconds)
				if tk != null and tk.slow: k_tone = maxf(k_tone, PD_TAKE_K * smoothstep(0.0, 0.15, pd_scull) * (1.0 - smoothstep(0.5, 0.9, tk.p)))
				# (swim r10) her tone rising on a relaxed arm (the scull's low tone; a stroke taken from the float) starts her
				# take-up too (k0, above), from where the arm is: the held tone snapped the floated arm to the drawn pose
				_pd_kt[side] = k_tone
				if cl_aim > 1e-3:
					# (r4 launch, R4) the aim kept along her body over the unfelt sand: her take-up floats the arm toward the
					# neutral body posture (PD_REST, its hands out wide and low), which the carriage on the drawn target does
					# not reach (the take-up aims at that posture until 0.8 of its way): the aeroplane's other half
					var ca_w := _hand_line_clear(side, sh, aim_w, cl_aim, body_right, body_axis_y, body_belly, get_floor)
					# a voluntary carriage: the hand moves about her shoulder no faster than HV_VMAX (in her chest's frame; the
					# float's aim crosses under the shoulder from behind to in front in a tick or two, and a held arm followed it)
					var ca_l := _pd_local(ca_w, sh, body_right, body_axis_y, body_belly)
					var ca_p: Vector3 = _cl_aim_l.get(side, ca_l)
					ca_l = ca_p + (ca_l - ca_p).limit_length(float(_cl_vlim.get(side, HV_VMAX)) * pd_dt)
					_cl_aim_l[side] = ca_l
					ca_w = _pd_world(ca_l, sh, body_right, body_axis_y, body_belly)
					# (r5 approach) swinging round her side the elbow keeps one side, out and toward her back (the drawn pole is
					# the trail's or the hover's, and as the hand passed out by the shoulder it crossed the arm's line: B91b 20 Hz,
					# the right arm's bend flipped in one tick halfway round)
					var ca_pole := pole
					var ca_bk: float = float(_cl_bk.get(side, 0.0))
					if ca_bk > 1e-4 and ca_bk < 1.0 - 1e-4:
						ca_pole = pole.lerp(sh + body_right * (side * HV_SWING_POLE.x) - body_belly * HV_SWING_POLE.y, smoothstep(0.0, 0.25, minf(ca_bk, 1.0 - ca_bk)))
					var ca_ik := BM.two_bone(sh, ca_w, ca_pole, upper_arm_len, forearm_len, 0.999, 0.0, 138.0)
					var ca_k := smoothstep(0.0, 0.2, cl_aim)
					aim_w = aim_w.lerp(ca_ik.eff, ca_k); aim_e = aim_e.lerp(ca_ik.mid, ca_k)
					k_tone = lerpf(k_tone, maxf(k_tone, PD_K.x), smoothstep(0.0, 0.4, cl_aim) * smoothstep(0.5, 1.0, float(_cl_unfelt[side])))     # (she holds the arm there: at the float's low tone the relaxed elbow's give, PD_ELBOW, folded it to 80 deg about its outward pole and the water swung it wide)
				if cl_aim <= 1e-3: _cl_aim_l.erase(side)
				_pd_carry = cl_hold
				_pd_elbow_rest = lerpf(PD_ELBOW.x, HV_TRIM_ELBOW, tr_w)     # (living hover) keeping her trim her relaxed elbow lies long (HV_TRIM_ELBOW), the float's 80 deg is the upright hover's
				var pd := _arm_pendulum(side, sh, aim_w, aim_e, pole, k_tone, pd_on * pd_hand, pd_dt,
					total_time, chest_pos, pelvis_pos, body_right, body_belly, water_cur, s.vel, aim_cut, r_ik.eff, r_ik.mid, PD_REST_K)
				if pd_on > 0.0:
					target = pd.w; pole = pd.pole
					asr = lerpf(asr, 0.999, pd_on); asm = lerpf(asm, 0.0, pd_on)
		# (r5 approach) a hand that has felt the sand stays within HV_BRUSH_H of it (_br_low), its wrist's clearance from
		# the surfaces the reflex's own (HV_BRUSH_R: the drawn arm's 65 mm held it 80 mm over the sand it had just left)
		var br_k: float = float(_br_low.get(side, 0.0))
		if br_k > 1e-3 and get_floor != null:
			var br_fy: float = get_floor.call(target.x, target.z)
			if is_finite(br_fy) and target.y > br_fy + HV_BRUSH_H:
				target.y = lerpf(target.y, br_fy + HV_BRUSH_H, br_k)
		# (r6 elbows, B44 hover low over the sand: the right arm's forearm folded up behind her, its elbow 154-164 deg off
		# its anatomical side for 0.4-1.3 s) ROOT: the swim arm's pole is composed from many hands (the stroke's, the held
		# trail's, the hover's rest posture, the take-up's aim, the carriage's swing, the pendulum's) and each is right for
		# some arm directions only: taking up from the trail, the rest posture's pole (out, down and in front) laid on an arm
		# still trailing along her flank asked its elbow forward and in. The pole is kept on the arm's anatomical side where
		# the arm is solved (BM.anat_pole: unchanged inside the range, as nearly every tick is)
		pole = BM.anat_pole(sh, target, pole, body_right * side, body_axis_y, body_belly)
		var ik: Dictionary
		if surf_env != null:
			ik = solve_noclip_arm(sh, target, pole, surf_env, {"softReach": asr, "softMargin": asm, "maxFlexDeg": 138.0, "wristRadius": lerpf(hmin, HV_BRUSH_R, br_k), "elbowRadius": 0.050})
		else:
			ik = BM.two_bone(sh, target, pole, upper_arm_len, forearm_len, asr, asm, 138.0)
		ik.pullFactor = pull
		ik.brace = cur_brace
		ik.braceNormal = brace_normal
		ik.braceMode = brace_mode
		ik.softStress = arm_spring.get_stress()
		return ik

	var arm_l: Dictionary = solve_arm.call(-1.0)
	var fore_l_dir := BM.nrm(arm_l.eff - arm_l.mid)
	var torch_origin: Vector3 = arm_l.mid.lerp(arm_l.eff, 0.74) + body_back * 0.036
	var torch_switch := torch_origin + (fore_l_dir * -0.025 + body_right * 0.04)
	var arm_r: Dictionary = solve_arm.call(1.0, torch_switch if bp > 0.01 else null)

	# (swim r11) each leg's phase offset, and the leg wave's ankle across her body from its hip (+ to her right) before
	# the two legs' limit: solve_leg's, taken for either leg (the limit is between them, see LEG_GAP)
	var leg_asym := func(side: float) -> float:
		var asym_k := 0.0 if side < 0 else (PI + 0.24 + sin(total_time * 0.47) * 0.14)
		if not thalassa_exact and side > 0:     # (swim wave) the right leg's phase runs on from opposite to SWIM_WAVE_SPLIT behind (see the leg wave above)
			var sm_split := lerpf(SWIM_WAVE_SPLIT + 0.12 * _smix_n(total_time, 0.53, 7.0), SF_SPLIT + 0.18 * _smix_n(total_time, 0.47, 9.0), smoothstep(0.30, 0.85, swim_leg_flut))     # (swim flow: as the leg wave above)
			asym_k = PI + (0.24 + sin(total_time * 0.47) * 0.14) * (1.0 - swim_dol) + swim_dol * (PI - sm_split)
		return asym_k
	var leg_org_lat := func(side: float, ph_l: float) -> float:
		return sin(ph_l * 0.5 + side * 0.4) * lerpf(0.016, 0.026, clampf(effort, 0.0, 1.0)) + sin(total_time * (0.55 if side < 0 else 0.49) + side) * 0.012
	var leg_tail := clampf(-yaw_vel * lerpf(0.095, 0.185, stream_mix) + cur_r * 0.085, -0.32, 0.32)
	var wave_lat := func(side: float) -> float:
		var ol: float = leg_org_lat.call(side, kick_phase + (leg_asym.call(side) as float))
		return side * (lerpf(-0.030, -0.012, swim_leg_flut) - 0.035 * smoothstep(0.15, 0.50, absf(yaw_vel))) - strafe_blend * 0.22 - s.roll * 0.16 + leg_tail + ol * 0.5     # (swim mix: the flutter's legs a little apart)
	var solve_leg := func(side: float) -> Dictionary:
		var hip := hip_l if side < 0 else hip_r
		var asym_kick: float = leg_asym.call(side)
		var ph := kick_phase + asym_kick
		if not thalassa_exact: swim_leg_ph[side] = (sc_lw[side].ph as float) if swim_dol > 0.5 else ph + _smix_drift     # (swim mix; swim abzu: travelling, the leg's place on the packet)
		var sm_whip := 0.0     # (swim mix) the shin's swing rate, for the ankle (rad/s, + toward her back)
		var side_amp := 0.95 if side < 0 else 1.05
		var idle_sway := 1.0 - clampf(stream_mix * 0.80, 0.0, 0.80)
		var base_kick := lerpf(0.22, 0.32, clampf(active_stroke + str_abs * 0.35, 0.0, 1.0)) * (1.0 - glide_blend * 0.34) * (1.0 + sprint_blend * 0.24) * side_amp
		var raw_wave := sin(ph) + sin(ph * 2.0 - 0.55) * 0.12 + cos(total_time * (0.65 if side < 0 else 0.77)) * 0.06 * idle_sway
		var kick_swing := raw_wave * base_kick
		if not thalassa_exact: kick_swing *= 1.0 - 0.93 * sa_idle     # (swim abzu) hanging in the water she does not walk on the spot
		var rec_flex := maxf(0.0, cos(ph - 0.32)) * lerpf(0.115, 0.095, stream_mix) * (1.0 - glide_blend * 0.32) + lerpf(0.052, 0.022, stream_mix)
		var leg_reach := (thigh_len + shin_len) - rec_flex
		var org_lat: float = leg_org_lat.call(side, ph)
		var carve_tail := leg_tail
		var lat_trail: float = side * 0.072 - strafe_blend * 0.22 - s.roll * 0.16 + carve_tail + org_lat
		var tread_kick := sin(total_time * 2.8 + (PI if side > 0 else 0.0)) * 0.21 * side_amp
		var idle_hover_b := lerpf(0.18 + kick_swing * 1.15, 0.02 + kick_swing * 0.82, near_bottom)
		var idle_s := lerpf(leg_reach * 0.94, leg_reach * 0.97, maxf(tread_m, near_bottom))
		if not thalassa_exact:
			# (swim wave4) the hover is a relaxed tread: the legs kick slowly in turn on the scull's clock, from the knee
			# (each knee bends and straightens once a beat, the ankle swinging a little forward and back under her),
			# trailing the trunk's sway. (Lever 4c hung them straight and still; lever 4b's flutter walked on the spot.)
			var sw_th := kick_phase + (PI if side > 0 else 0.0) + 0.25 * _smix_n(total_time, 0.23, 3.0 + side)
			var sw_kn := lerpf(SW_HOVER_KNEE.x, SW_HOVER_KNEE.y, 0.5 - 0.5 * cos(sw_th))
			var sw_b := SW_HOVER_SEAT + kick_swing + SW_HOVER_LEG * sin(sw_th) + SA_TIDE.z * _sa_tide(total_time, 1.15 + side * 0.22) \
				+ 0.007 * _smix_n(total_time, 0.31, 11.0 + side * 2.0)
			idle_hover_b = lerpf(idle_hover_b, sw_b, sa_idle)
			# (swim r7) the ankle's reach along the spine, so that with the ankle sw_b to her belly's side the knee is sw_kn
			var sw_d2 := thigh_len * thigh_len + shin_len * shin_len + 2.0 * thigh_len * shin_len * cos(sw_kn)
			idle_s = lerpf(idle_s, sqrt(maxf(0.04, sw_d2 - sw_b * sw_b)), sa_idle * (1.0 - near_bottom))
			if sf_att > 0.0:
				# (swim r8) ROOT of the knees folding first into a 2 m/s stream (critique r7 fault 2): round 7 lerped the
				# ankle from the stream's line to the float's pose by one scheduled fold, so the knee bent with the reach
				# before the hip did. In open water her legs are the motor's now (m02 leg_h / leg_k, a damped chain the
				# water, their weight and her muscle act on: they sink from the hips as the flow lets go, the shins
				# hanging, and hold the neutral body posture in the float), and the hover's paddle swings on them: the
				# knee's give and the ankle's swing fore and aft (SW_HOVER_KNEE, SW_HOVER_LEG, the tide) as offsets
				var mh: float = s.leg_h + (sw_b - SW_HOVER_SEAT) / (thigh_len + shin_len) * sa_idle
				var mk: float = maxf(0.0, s.leg_k + (sw_kn - 0.5 * (SW_HOVER_KNEE.x + SW_HOVER_KNEE.y)) * sa_idle)
				var mw := sf_att * (1.0 - near_bottom)
				idle_hover_b = lerpf(idle_hover_b, thigh_len * sin(mh) + shin_len * sin(mh - mk), mw)
				idle_s = lerpf(idle_s, thigh_len * cos(mh) + shin_len * cos(mh - mk), mw)
		var idle_b := lerpf(idle_hover_b, 0.14 + tread_kick, tread_m)
		var idle_r := lat_trail + tread_m * (side * 0.045 + cos(total_time * 2.8 + (PI if side > 0 else 0.0)) * 0.042)
		if not thalassa_exact: idle_r -= side * 0.040 * sa_idle     # (swim wave4) treading, the legs hang under the hips (Thalassa's and lever 4c's stood 0.4 m apart at the ankles)
		var swim_mix := clampf(maxf(stream_mix * 1.15, near_bottom * 0.88), 0.0, 1.0)
		var st_s := leg_reach
		var st_b := 0.01 + kick_swing
		if not thalassa_exact and sf_att > 0.0:
			# (swim r8) in open water the stream's leg is the motor's (m02 legs: her kicking line and its sag), not
			# Thalassa's bent stream leg (rec_flex: as the wave's share eased out after letting go, its 60 deg knee came
			# into the mix and the feet rose over the knees at 2 m/s, critique r7 fault 2b)
			var mwm := sf_att * (1.0 - near_bottom)
			st_s = lerpf(st_s, thigh_len * cos(s.leg_h) + shin_len * cos(s.leg_h - s.leg_k), mwm)
			st_b = lerpf(st_b, thigh_len * sin(s.leg_h) + shin_len * sin(s.leg_h - s.leg_k), mwm)
		var ls := lerpf(idle_s, st_s, swim_mix)
		var lb := lerpf(idle_b, st_b, swim_mix)
		var lr := lerpf(idle_r, lat_trail, swim_mix)
		# ---- swim wave BEGIN (legs)
		if not thalassa_exact and swim_dol > 1e-4:
			# the ankle is placed by the thigh's and shin's angles off the body axis (+ toward her back), solved with
			# the torso (swim calib: the leg wave)
			var fl := swim_leg_flut
			var th_a: float = sc_lw[side].th
			var sh_a: float = sc_lw[side].sh
			if sf_att > 0.0:
				# (swim r8) and the stream's pose carries them too: the motor's legs' sag off her kicking line (m02 leg_sag:
				# 0 while she kicks; the knee's past the wave's own rest), turning the wave's thigh by the hips' sag and its
				# shin by the knees' (laid on as a shift of the ankle, the wave's raised shin and the IK's shortened reach
				# bent the knee 10-25 deg past the sum: the feet rose over the knees at 2 m/s, critique r7 fault 2b)
				var sag_w: Vector2 = (s.leg_sag() if (air_line_fault or mode_pitch_fault or _sw_sag.x < 0.0) else s.leg_off() * clampf(_sw_sag.x, 0.0, 1.0)) * (sf_att * (1.0 - near_bottom))
				# the wave's knee already rests bent (SC_KNEE_MIN + SA_KNEE_EPS / 2, 9 deg): the knee shows the motor's bend
				# past that (a smooth max), not that bend twice
				var kx := sag_w.y - SW_SAG_KNEE
				sag_w.y = 0.5 * (kx + sqrt(kx * kx + 0.0016))
				th_a -= sag_w.x
				sh_a -= sag_w.x - sag_w.y
				var br_th := lerpf(BR_REST_LEG.x, BR_REST_LEG.z, _br_pw)
				th_a -= br_th * float(_br_leg[side]) * _br_rest; sh_a += (BR_REST_LEG.y - br_th) * float(_br_leg[side]) * _br_rest     # (r7 ceiling, J98) resting, each leg answers the breath through its own give: the thigh sinks, the knee gives a little less (the shin comes down with her hips, J77) on the inhale
				sh_a += s.leg_knee_side(side) * (sf_att * (1.0 - near_bottom))     # (lever 5 r2) each leg's own fold into trim and its fin's flick (m02 trim_fold, FIN_*)
				# (swim r9 finish) and the stream holds her relaxed shin (SW_LETGO_WHIP): the after-kick, her hips' swing,
				# lifts it at most to her travel's line (SW_SHIN_LINE under it). Above the line the flow presses it back
				# and its weight pulls it down (m02 LEG_WEIGHT: the shins and feet sink); under it the chain's shin and the
				# wave's downswing stand (the after-kick's swing, J71 after_kick). Laid on the wave's upswing it was 2.3 deg
				# over the knee 0.4 s after letting go at a cruise, with the line above. It comes in faster than her
				# tone lets go (SW_LETGO_W), but not within a frame: SW_LAY_RATE
				var sl_w: float = sf_att * (1.0 - near_bottom) * _sw_lay
				# (lever 5) keeping her trim over the sand she holds her shins (m02 TRIM_LEGS): they are not limp. (hover legs) Each
				# shin is freed by its own leg's take-up (m02 trim_fold), not the mean's: trailing, the trim's shins lie only
				# ~30 deg over her line, so the stream's hold, still 70 % on at the lead leg's half-fold, pressed its rise back to
				# the line and both legs folded in lockstep (J71 fold_lr_offset 0.00-0.03 s; with the frog trim's 83 deg knees the
				# lead leg rose far over the line and showed its lead anyway)
				sl_w *= 1.0 - clampf(s.floor_trim, 0.0, 1.0) * clampf(maxf(s.trim_fold.x if side < 0 else s.trim_fold.y, s.trim_room), 0.0, 1.0)     # (r7 ceiling, J96: low over the sand she holds them running too, m02 trim_room)
				var sl_over: float = sh_a - (s.att_pitch - s._att_trav() - SW_SHIN_LINE)     # (her travel's line off her body's, toward her back)
				# (28 Dec, B120 and B27b, every body) ROOT of the shins laid in one tick, 40 to 90 mm at the toes: the stream's press came in whole with the tick she let go, and followed
				# the speed and the way of that very tick (tumbling back up she is at 0.03 m/s, two ticks later at 0.55 the other way). Water moves a boot no faster than a leg does:
				# the press goes to what the stream asks at SW_LAY_RATE, and back as fast
				var sl_goal: float = sl_w * 0.5 * (sl_over + sqrt(sl_over * sl_over + 0.0004)) if sl_w > 0.0 else 0.0
				_sw_press[side] = move_toward(_sw_press[side], sl_goal, SW_LAY_RATE * dt)
				sh_a -= _sw_press[side]
			sm_whip = sc_lw[side].whip
			var wave_s := thigh_len * cos(th_a) + shin_len * cos(sh_a)
			var wave_b := -(thigh_len * sin(th_a) + shin_len * sin(sh_a))
			# (swim r5) ROOT of the legs apart in the banked kick (critique r4; 0.22 m between the ankles): the ankle's
			# soft limit toward the other leg began AT its own hip's line (Thalassa's legs never met), so the feet could
			# not come nearer than the hips' width (0.176 m) whatever the wave asked; the limit below now lets them close
			# to 9 cm, and a turn draws them together (a tail)
			var wave_r: float = wave_lat.call(side)
			# (swim r5) the leg cannot be asked across the other one: past its soft limit toward the midline (below) the
			# spring stopped the ankle while the reach was still shortened for the full swing, a knee bent 10 deg more
			# on the inside leg of a turn
			# (swim r11; monkey seed 2001 at 27.85 s, round 10's at 31.77 s: J8, the shins 2 cm apart) ROOT: that limit was
			# each leg's own, 0.10 m in from ITS hip (1.2 cm over her midline). In a hard turn the tail swung the outside
			# leg 0.4 m out while the inside one held at the midline, and as the turn reversed the outside leg swept back
			# 0.47 m in 0.2 s, across it. The limit is between the two legs now: both follow the tail, their ankles kept
			# LEG_GAP apart across her body (a soft floor, each leg taking half)
			var hw := 0.5 * (hip_r - hip_l).dot(body_right)
			var dg: float = LEG_GAP.x - (2.0 * hw + side * (wave_r - (wave_lat.call(-side) as float)))
			wave_r += side * 0.25 * (dg + sqrt(dg * dg + LEG_GAP.y * LEG_GAP.y))
			wave_s = sqrt(maxf(0.04, wave_s * wave_s - wave_r * wave_r))     # (swung sideways in a turn the leg keeps its reach, so the knee still gives)
			ls = lerpf(ls, wave_s, swim_dol)
			lb = lerpf(lb, wave_b, swim_dol)
			lr = lerpf(lr, wave_r, swim_dol)
		# ---- swim wave END (legs)
		var rev_ph := kick_phase * 1.12 + (PI + 0.24 if side > 0 else 0.0)
		var rev_s := (thigh_len + shin_len) - (0.065 + maxf(0.0, cos(rev_ph - 0.25)) * 0.095)
		var rev_b := 0.20 + sin(rev_ph) * 0.26 * side_amp
		var rev_r := side * 0.11 + sin(rev_ph * 0.5 + side) * 0.055
		var rev_mix := smoothstep(0.04, 0.80, reverse_blend) * (1.0 - near_bottom * 0.78)
		ls = lerpf(ls, rev_s, rev_mix)
		lb = lerpf(lb, rev_b, rev_mix)
		lr = lerpf(lr, rev_r, rev_mix)
		if ways.w > 0.0 and not thalassa_exact:      # (28 Dec) sideways her legs open and snap shut with her hands' press, a sidestroke's scissors; they hung still while she slid along
			var wl: Vector3 = ways.leg("L" if side < 0 else "R") * (thigh_len + shin_len); var wk: float = ways.w * (1.0 - ways.back) * (1.0 - near_bottom)
			ls = lerpf(ls, wl.x, wk); lb = lerpf(lb, wl.y, wk); lr = lerpf(lr, wl.z * side + (float(ways.lead.L) - float(ways.lead.R)) * 0.10, wk)
		var leg_spring = leg_spring_l if side < 0 else leg_spring_r
		if not thalassa_exact:
			# (swim wave) Thalassa's soft limits on the ankle (reach softening from 0.60 m, 0.14 m toward her back) bent
			# the knee 30 deg at rest and stopped the up-kick at the body line; the wave needs a straight leg and a real up-kick
			# (swim flow: the hover's leg hangs nearly straight too)
			# (swim r9) ROOT of the knees bent 35 deg in the push-off (critique r8 fault 1a): this softening and the rest
			# below went by the wave's share or the hover's, and leaving a hover the one falls (as her hips straighten) a
			# second before the other rises (swim_dol, 1.8 /s): between them Thalassa's kneeling leg came back, the reach
			# softened from 0.64 m. In open water her legs are the motor's (a chain; sf_att), straight where it is
			var lg_own := maxf(maxf(swim_dol, sa_idle), sf_att * (1.0 - near_bottom))
			# (Route A lever 1) ROOT of the knee bent 9 deg more in the cruise (B20 J62, the ankle no longer lagging the knee):
			# the reach's soft limit 0.68..0.70 m and the kneeling rest 0.58 m were Thalassa's 0.680 m leg's; on the measured
			# 0.706 m leg they held the straight leg 3 cm short. They are the leg's, in proportion
			var lr_k := (thigh_len + shin_len) / 0.680
			leg_spring.x.hi = lerpf(0.68, 0.70, lg_own) * lr_k; leg_spring.x.margin = lerpf(0.08, 0.012, lg_own)
			leg_spring.x.neutral = lerpf(0.58 * lr_k, (thigh_len + shin_len) * 0.990, sa_idle)     # (its rest is Thalassa's kneeling hover: 20 deg of knee by itself)
			leg_spring.y.lo = lerpf(-0.22, -0.46, swim_dol)
			if side < 0: leg_spring.z.hi = lerpf(0.08, 0.15, swim_dol)     # (swim r5) legs together: the soft limit toward the other leg, 7 cm past the hip's line
			else: leg_spring.z.lo = lerpf(-0.08, -0.15, swim_dol)
		var lc: Dictionary = physics_control.get_control("LeftLeg" if side < 0 else "RightLeg")
		var lk := clampf(lc.angularStrength / 38.0, 0.30, 2.0)
		var leq := clampf(lc.equilibriumWeight / 8.5, 0.30, 2.0)
		var lin: float = lc.inertiaScale
		var flow := lerpf(1.0, 0.68, glide_blend)
		var float_wave := sin(total_time * 1.15 + side * (1.35 if thalassa_exact else lerpf(1.35, 0.25, sa_idle))) * 0.14 * (1.0 - effort * 0.55) * (1.0 if thalassa_exact else 1.0 - 0.4 * sa_idle)     # (swim abzu: hovering, the two legs float together; swim flow: a smaller drift)
		# (living hover; critique fault 8: "L/R knee correlation -0.95: one shared slow oscillator, mirrored") ROOT: this drawn
		# float of the legs (Thalassa's, one sine, the right leg 2.7 rad off the left where she is not hanging upright, sa_idle
		# low) rocked the trim's knees against each other. Lying in her trim her legs are the motor's chain (m02 TRIM_LEGS,
		# each leg's own fold, its knee's own bend and its fin's flick, leg_knee_side): the drawn float gives way to it as she
		# takes her trim, dying out over FW_DECAY (laid off with her fold's take-up, it ebbed through the fold and bent the
		# two legs' folds out of their own order, J71 fold_lr_offset)
		if not thalassa_exact:
			if side < 0: _fw_still += (clampf(s.floor_trim, 0.0, 1.0) - _fw_still) * (1.0 - exp(-dt / FW_DECAY))
			float_wave *= 1.0 - _fw_still
		var inertia := Vector3((acc_y * 0.11 - cur_y * 0.26) * lin * (1.0 if thalassa_exact else 1.0 - swim_dol), (-acc_b * 0.24 + cur_b * 0.42 + float_wave) * lin, (-acc_r * 0.22 + cur_r * 0.46 + yaw_vel * 0.34) * lin)
		# (swim flow: the wave's leg takes no push along its own length: near straight, 2 mm of reach from a boost's
		# surge was 8 deg of knee, into the solver's stop)
		if not thalassa_exact:
			# (swim calib) feed-forward: the spring's state is carried along with the wave's own motion, so it follows the
			# wave without lag and only answers what knocks the leg off it (the water's push, the limits). This replaces
			# SWIM_WAVE_DIRECT: 85 % of the wave's path used to bypass the spring because the spring lagged it.
			var tg := Vector3(ls, lb, lr)
			# (swim flow) and its rest is the wave's leg, not Thalassa's bent hover leg (0.58 m of reach: it drew the
			# ankle in half a mm, which near a straight leg is 2 deg of knee, changing with her effort)
			leg_spring.x.neutral = lerpf(leg_spring.x.neutral, ls, maxf(swim_dol, sf_att * (1.0 - near_bottom)))     # (swim r9: and the motor's legs)
			leg_spring.y.neutral = lerpf(0.14, lb, swim_dol); leg_spring.z.neutral = lerpf(side * 0.09, lr, swim_dol)
			var dl: Vector3 = (tg - (_sc_leg_tgt.get(side, tg) as Vector3)) * maxf(swim_dol, sf_att * (1.0 - near_bottom))     # (swim r8: and the motor's legs, open water)
			leg_spring.x.val += dl.x; leg_spring.y.val += dl.y; leg_spring.z.val += dl.z
			_sc_leg_tgt[side] = tg
		var sim: Vector3 = leg_spring.step(dt, Vector3(ls, lb, lr), lerpf(22.0, 48.0, clampf(effort, 0.0, 1.0)) * lk * flow,
			lerpf(0.9, 0.25, clampf(maxf(effort, maxf(near_bottom, stream_mix)), 0.0, 1.0)) * leq,
			lerpf(5.0, 7.6, clampf(effort, 0.0, 1.0)) * sqrt(maxf(0.35, lk)), inertia)
		if not thalassa_exact and s.launch_tuck > 0.0:
			# (swim r5) the push-off's gather: the knees draw up before the first sweep (m02 launch_tuck: up over the
			# gather, out over the sweep that starts her). Laid over the spring's answer, not through it: the motor's
			# gather is already eased, and the leg's soft spring trailed it 0.3 s (the sweep came after her speed).
			# (swim r8: in open water the motor's legs gather themselves, m02 _leg_goal)
			sim.x -= SW_TUCK.x * s.launch_tuck * (1.0 - sf_att); sim.y += SW_TUCK.y * s.launch_tuck * (1.0 - sf_att)
		var ankle := hip + (spine_dir * sim.x + (body_belly * sim.y + body_right * sim.z))
		var sole := 0.12
		var ground_contact := 0.0
		var floor_n := Vector3.UP
		var floor_y := -INF
		var want_lift2 := 0.0
		if get_floor != null:
			floor_y = get_floor.call(ankle.x, ankle.z)
			if is_finite(floor_y):
				var eps := 0.40
				var hL: float = get_floor.call(ankle.x - eps, ankle.z)
				var hR: float = get_floor.call(ankle.x + eps, ankle.z)
				var hD: float = get_floor.call(ankle.x, ankle.z - eps)
				var hU: float = get_floor.call(ankle.x, ankle.z + eps)
				if is_finite(hL) and is_finite(hR) and is_finite(hD) and is_finite(hU):
					floor_n = BM.nrm(Vector3(hL - hR, 2.0 * eps, hD - hU))
				var dist := ankle.y - (floor_y + sole)
				if dist < 0.24:
					ground_contact = clampf(1.0 - maxf(0.0, dist) / 0.24, 0.0, 1.0)
					if dist < 0.0: want_lift2 = maxf(want_lift2, -dist)
		if is_finite(smooth_support_y):
			var min_sup := smooth_support_y + sole
			if ankle.y < min_sup: want_lift2 = maxf(want_lift2, min_sup - ankle.y)
		var lift_spr = ankle_lift_spring_l if side < 0 else ankle_lift_spring_r
		var sm_lift: float = lift_spr.step(clampf(want_lift2, 0.0, 0.55), 0.12, dt)
		if sm_lift > 0.002:
			var lifted_y := ankle.y + sm_lift
			var max_leg := (thigh_len + shin_len) * 0.94
			var dy := clampf(lifted_y - hip.y, -max_leg * 0.85, max_leg * 0.22)
			var need_h := sqrt(maxf(0.10, max_leg * max_leg - dy * dy))
			var dx := ankle.x - hip.x
			var dz := ankle.z - hip.z
			var hd := Vector2(dx, dz).length()
			var aft_mix := smoothstep(0.02, 0.22, sm_lift)
			if not thalassa_exact:
				# FIX (stress J5): Thalassa switched this pull-aft on and off at hd = 0.34 m, a 20 cm knee jump
				aft_mix *= 1.0 - smoothstep(0.26, 0.42, hd)
			if hd < (0.42 if not thalassa_exact else 0.34):
				dx = lerpf(dx, -fwd_horiz.x * need_h + body_right.x * (side * 0.08), aft_mix)
				dz = lerpf(dz, -fwd_horiz.z * need_h + body_right.z * (side * 0.08), aft_mix)
			var nh := Vector2(dx, dz).length()
			if nh == 0.0: nh = 1.0
			var ch := minf(nh, need_h)
			if not thalassa_exact:
				# (swim wave) this shortening of the reach came on in one tick as the lift passed 2 mm: 2-3 cm of ankle
				# with the wave's straighter leg (stress B30, a 1.2 m/s step in the ankle's speed twice a kick); eased in
				ch = lerpf(nh, ch, smoothstep(0.002, 0.04, sm_lift))
			ankle = Vector3(hip.x + dx / nh * ch, lifted_y, hip.z + dz / nh * ch)
		var want_fp := Vector3.ZERO
		if query != null:
			var fh: Dictionary = query.call(ankle, 0.14, null)
			if not fh.is_empty() and fh.dist < 0.14 and fh.has("normal"):
				want_fp = fh.normal * minf(0.14, 0.14 - fh.dist)
		var fp_spr = swim_foot_push_l if side < 0 else swim_foot_push_r
		var sm_fp: Vector3 = fp_spr.step(want_fp, 0.10, dt)
		if sm_fp.length() > 0.002:
			ankle += sm_fp
			if is_finite(floor_y) and ankle.y < floor_y + sole:
				ankle.y = floor_y + sole
		if not thalassa_exact:
			# FIX (stress J5): support and seabed pushes switch on abruptly (a ledge found under her) and swept the
			# foot 30 cm in a tick; the ankle may move at most SWIM_ANKLE_RATE m/s relative to the hip
			# measured in the body frame, so a fast turn or pitch of the whole body is not read as ankle motion;
			# the seabed clamp is re-applied after, so the limiter can never hold the foot inside rock (Fable review)
			var w := ankle - hip
			var rel := Vector3(w.dot(body_right), w.dot(body_belly), w.dot(spine_dir))
			var prev_rel: Vector3 = swim_ankle_rel.get(side, rel)
			rel = prev_rel + (rel - prev_rel).limit_length(SWIM_ANKLE_RATE * dt)
			swim_ankle_rel[side] = rel
			ankle = hip + body_right * rel.x + body_belly * rel.y + spine_dir * rel.z
			if is_finite(floor_y) and ankle.y < floor_y + sole:
				ankle.y = floor_y + sole
		var active_ph := lerpf(ph, rev_ph, rev_mix)
		var kick_ankle := -cos(active_ph - 0.42) * lerpf(0.24, 0.40, clampf(effort + stream_mix * 0.30, 0.0, 1.0)) * (1.0 + sprint_blend * 0.20)
		# (swim wave) the foot whips last: pointed hardest late in the down-kick, relaxed on the way up (swim mix: now
		# driven by the shin's swing, see the foot block below; SWIM_WAVE_FOOT_LAG was its fixed lag)
		var foot_roll := sin(active_ph * 0.5 + side * 0.7) * 0.14
		var plantar := lerpf(0.32, 0.58, clampf(stream_mix * 1.15, 0.0, 1.0)) + rev_mix * 0.10
		if not thalassa_exact: plantar += 0.40 * sa_idle     # (swim wave4) treading, the feet hang pointed (square to the shin she stood on the water)
		var fin_spring = fin_spring_l if side < 0 else fin_spring_r
		# ---- swim mix BEGIN (foot): the fin whip, the glide's point, hovering ankle circles
		var sm_ank_k := 42.0
		var sm_ank_d := 9.2
		var sm_pitch_lo := -0.96
		var sc_beat := 1.0     # (swim calib) the kick's beat over the beat the fin was tuned at
		if not thalassa_exact:
			var wv := swim_dol * (1.0 - rev_mix)
			# water on the foot: the shin swinging toward her belly (down-kick) bends the foot past pointed, swinging
			# back it eases it; through the fin spring (softer here) the foot trails the shin like a fin
			# (swim calib) the foot is a passive fin: the water's load on it goes with its speed squared, so its give
			# depends on the kick's shape, not its beat. The drive is taken per beat and the spring's stiffness goes
			# with the beat squared (both about the beat they were tuned at, SC_HZ_REF).
			var sa_beat: float = maxf(1.0, s.kick_hz / SC_HZ_REF)     # (swim wave4) the kick oscillator's rate
			sc_beat = sa_beat if swim_dol > 0.5 else lerpf(1.0, sa_beat, swim_dol * 2.0)
			var whip := 0.85 * tanh(-sm_whip / sc_beat * SMIX_WHIP / 0.85) * swim_foot_gain
			kick_ankle = lerpf(kick_ankle * swim_foot_gain, whip, wv)
			plantar += wv * (SMIX_POINT.x + SMIX_POINT.y * glide_blend) * swim_foot_gain
			# hovering: slow ankle circles, each foot its own pace (a frequency that wanders, never a step)
			var th_c := TAU * 0.26 * total_time + 1.1 * sin(total_time * 0.23 + side) + side * 1.7     # (slower than the scull's beat, not to cancel it)
			var c_amp := SMIX_CIRCLE * _smix_idle * (0.7 + 0.3 * _smix_n(total_time, 0.37, 6.0 + side)) * swim_foot_gain
			kick_ankle += c_amp * cos(th_c) / 0.58
			kick_ankle -= s.fin_flick(side) * sf_att / 0.58     # (lever 5 r2) keeping her trim, a fin's flick now and then (m02 FIN_*), toward flexed: lying in trim her foot rests pointed, at its stop
			foot_roll += c_amp * 0.8 * sin(th_c) * side
			if swim_foot_gain <= 0.0: kick_ankle = 0.0; foot_roll = 0.0
			fin_spring.hi = lerpf(0.96, 1.55, wv)     # the pointed foot may go further (the hi soft limit was at 0.72..0.96)
			sm_ank_k = lerpf(42.0, 30.0 * sc_beat * sc_beat, wv); sm_ank_d = lerpf(9.2, 7.0 * sc_beat, wv)     # a floppier fin in the stream (swim calib: by the beat)
			sm_pitch_lo = lerpf(-0.96, -1.20, wv)
		var sim_foot: float = fin_spring.step(dt, plantar + kick_ankle, sm_ank_k, 7.5, sm_ank_d, -acc_b * 0.12 * (1.0 if swim_foot_gain > 0.0 else 0.0),
			0.0 if thalassa_exact else 0.06 / sqrt(sm_ank_k))     # (swim calib: the stiffer fin is stepped finely, the same at every frame rate)
		if not thalassa_exact: _smix_toe_drive[side] = fin_spring.vel * 0.58 * swim_foot_gain / sc_beat     # rad/s toward pointed (swim calib: per beat)
		# ---- swim mix END (foot)
		var sfr2 := body_right.cross(floor_n)
		var sfw := BM.nrm(sfr2) if sfr2.length() > 1e-4 else fwd_horiz
		var gb := ground_contact * (1.0 - clampf((swim_blend - 0.35) * 1.5, 0.0, 1.0))
		if not thalassa_exact: gb *= 1.0 - sf_att
		var opts := {"softReach": 0.985, "softMargin": 0.08, "minFlexDeg": 8.0, "maxFlexDeg": 124.0, "maxHipExtDeg": 18.0,
			"maxHipFlexDeg": 112.0, "maxAdductionDeg": 6.5, "maxAbductionDeg": 34.0, "kneeOutBias": 0.08,
			"anklePitchRad": -(0.28 + sim_foot * 0.58), "ankleRollRad": foot_roll * side, "minAnklePitchRad": sm_pitch_lo,
			"maxAnklePitchRad": 0.44, "groundBlend": gb, "groundFwd": sfw, "groundUp": floor_n}
		if not thalassa_exact:
			# (swim wave) the leg may straighten, and the up-kick passes the body line (the limit is against the body axis; the pelvis tilts under it)
			# (swim calib) people's knee straightens fully at the end of the down-kick (and 11 deg past it); the reach limit
			# 0.997 and the least bend 8 deg both held hers at 9-14 deg, which cost the toes a fifth of their sweep
			# (swim flow) ROOT of the knee's snap at each kick's ends: the wave eases the knee to straight in ANGLE (_sw_leg),
			# but the solver's soft reach (the last 4 mm of the leg's length) held it at 9 deg and let it go at once: near
			# straight 1 mm of reach is 2 deg of knee. Travelling, the solver takes the wave's leg as it is drawn.
			opts.softReach = lerpf(0.985, 0.99995, swim_dol); opts.softMargin = lerpf(0.08, 0.0, smoothstep(0.0, 0.9, swim_dol)); opts.maxHipExtDeg = lerpf(18.0, 32.0, swim_dol)
			opts.minFlexDeg = lerpf(8.0, 4.0, swim_dol)
			opts.hipExtOnThigh = maxf(swim_dol, sf_att * (1.0 - near_bottom))     # (lever 5 r2) the swimming leg's hip limit is on its thigh (BM.leg)
			if sa_idle > 0.0:     # (swim flow) the hover's leg hangs nearly straight: the soft reach held its knee at 32 deg whatever the pose asked
				opts.softReach = lerpf(opts.softReach, 0.997, sa_idle); opts.softMargin = lerpf(opts.softMargin, 0.02, sa_idle)
			# in a turn the two legs trail to the outside together, like a tail: the inner one may cross the midline (it was held at 6.5 deg while the outer one swung out: a V)
			opts.maxAdductionDeg = lerpf(6.5, 20.0, swim_dol)
		var solved: Dictionary
		var nc_saved: Vector3 = noclip_off.get(side, Vector3.ZERO)     # the clearance rate limit steps once a tick
		if surf_env != null:
			solved = solve_noclip_leg(hip, ankle, side, spine_dir, body_belly, surf_env, opts)
		else:
			solved = BM.leg(hip, ankle, side, spine_dir, body_belly, thigh_len, shin_len, opts)
		var fold_live: bool = swim_fold.get(side, Vector2.ZERO).x > 1e-4
		var near_sand := not is_finite(floor_y) or ankle.y - floor_y < 0.55 or minf(solved.ik.mid.y, hip.y) - floor_y < 0.30
		var wall_ray = surf_env.get("ray") if (surf_env != null and not thalassa_exact) else null
		var raw_leg: Dictionary = BM.leg(hip, ankle, side, spine_dir, body_belly, thigh_len, shin_len, opts) if wall_ray != null else {}
		var near_wall: bool = wall_ray != null and _leg_wall_short(raw_leg, wall_ray, SWIM_WALL_CLEAR, 0.0) > 0.0
		if not thalassa_exact and get_floor != null and ((sand_fold and (near_sand or fold_live)) or near_wall):
			# FIX (Mac playtest, stress B44): settling onto the floor, the pointed feet went 30 cm into the sand. The
			# seabed lift above only keeps the ANKLE 12 cm up, through a lagging spring, and raising the ankle alone
			# can't help once the hips are low: the hip can't extend far enough. A diver near the bottom folds instead
			# (knees bent toward the sand, fins up behind: trim). Measure the solved sole plate and knee against the
			# floor and fold the leg toward that trim pose by the least amount that clears; the fold comes in as fast
			# as the sand does and lets go slowly.
			var fold_need := 0.0
			var trim := hip + (spine_dir * 0.40 - body_belly * 0.24) * ((thigh_len + shin_len) / 0.680) + body_right * (side * 0.06)     # (Route A lever 1: the trim's fold point is the leg's, Thalassa's 0.680 m in proportion)
			var base := ankle
			# standing on the bottom the plate rests on the sand; sinking, the fold starts early by what 0.12 s of sinking covers
			var clear := lerpf(SWIM_SOLE_CLEAR, 0.004, gb) + maxf(0.0, -s.vel.y) * 0.12 * (1.0 - gb)
			# the search uses the plain leg solve (the rock-clearance passes are costly); the chosen fold gets the full one
			# (test level stress TL6) beside a rock face the trim pose itself can be in the rock (hovering level, her back to the
			# wall): there the legs hang down instead, under her. The target is chosen only while the leg is unfolded (no jump).
			var hang := hip + body_belly * ((thigh_len + shin_len) * 0.86) + body_right * (side * 0.07) - spine_dir * 0.08
			var fs0: Vector2 = swim_fold.get(side, Vector2.ZERO)
			var use_hang: bool = swim_fold_hang.get(side, false)
			if use_hang and wall_ray == null and s.ground_walk_blend >= 0.992 and not fold_hang_stale_fault:
				# THE HANG IS THE SWIM'S IT WAS CHOSEN IN (drawn nightly 3: B17 at 120 Hz, J138, floating off the sand wading
				# in: her right thigh 400-406 deg/s in the hip at 11.9 s, her left 60). ROOT: which way a leg folds away from
				# the sand (the diver's trim, or hanging under her beside a rock face) is chosen where the rock is probed, while
				# she swims, and kept while the leg is folded. Under the walk nothing probes and the swim pose's legs, not drawn,
				# stay folded over the ground she stands on: the choice of the case's first tick on the beach (one leg's) was
				# still there 11 s on. Hung under her, a leg clears the sand in full or not at all (no fold between helps):
				# the fold asked went 0.78 -> 0 in one tick 0.08 s after she floated off, as the unfolded leg cleared the sand
				# by a hair, and the leg her legs' move was going to swept 0.84 m from under her to trailing in 0.45 s
				# (1.7 m/s); her leg, 0.3 s behind it, made the way at 2.7 m/s before the blend ended. A swimmer coming off
				# her feet trails her legs from the first; walking, she has no rock face beside a swim: the trim again.
				# (stress --fault foldstale plants the kept choice)
				use_hang = false; swim_fold_hang[side] = false
			var tgt := hang if use_hang else trim
			var solve_at := func(f: float) -> Dictionary:
				return BM.leg(hip, _fold_point(hip, base, tgt, f), side, spine_dir, body_belly, thigh_len, shin_len, opts)
			# (the sand as before; beside rock the raw leg, unpushed, measured along its length too)
			# (24 Dec 2026: every question here is whether a fold clears, so the first thing in its way ends it: up to 24 folds a leg, 5 rays each)
			var short_at := func(sv: Dictionary) -> float:
				var sh := _leg_floor_short(sv, get_floor, clear, 0.0005)
				if wall_ray != null and sh <= 0.0005: sh = maxf(sh, _leg_wall_short(sv, wall_ray, SWIM_WALL_CLEAR, 0.0005))
				return sh
			if short_at.call(solved if wall_ray == null else raw_leg) > 0.0005:
				# coarse steps, then halve between the last fold that fails and the first that clears, so the fold
				# moves continuously (1/8 steps alone made the ankle jump)
				var lo_f := 0.0
				var hi_f := -1.0
				for k in range(1, 13):     # past 1 the fold carries on beyond trim (shins near vertical)
					var f := float(k) / 8.0
					if short_at.call(solve_at.call(f)) <= 0.0005:
						hi_f = f; break
					lo_f = f
				if hi_f < 0.0:
					fold_need = lo_f
				else:
					for _b in 5:
						var mf := (lo_f + hi_f) * 0.5
						if short_at.call(solve_at.call(mf)) <= 0.0005: hi_f = mf
						else: lo_f = mf
					fold_need = hi_f
				if fs0.x < 0.05 and wall_ray != null:
					# while unfolded: try the other target, keep the one that needs less fold (the trim on a tie)
					var other := trim if use_hang else hang
					var alt_need := 2.0
					for k in range(1, 13):
						var f := float(k) / 8.0
						if short_at.call(BM.leg(hip, _fold_point(hip, base, other, f), side, spine_dir, body_belly, thigh_len, shin_len, opts)) <= 0.0005:
							alt_need = f; break
					if alt_need + (0.0 if use_hang else 0.125) < fold_need:
						use_hang = not use_hang; tgt = other; fold_need = minf(alt_need, 1.5)
						swim_fold_hang[side] = use_hang
			# a critically damped spring carries the fold: quick in (the sinking look-ahead in `clear` covers its lag),
			# slow out, and never a jump in the ankle's speed
			var fs: Vector2 = swim_fold.get(side, Vector2.ZERO)
			var w_in := SWIM_FOLD_W_IN if (wall_ray == null or _leg_floor_short(solved, get_floor, clear, 0.0005) > 0.0005) else SWIM_FOLD_W_WALL
			var w_f := w_in if fold_need > fs.x else SWIM_FOLD_W_OUT
			var n_sub := maxi(1, ceili(dt / 0.004))
			for _i in n_sub:
				var h := dt / n_sub
				fs.y += (w_f * w_f * (fold_need - fs.x) - 2.0 * w_f * fs.y) * h
				fs.x += fs.y * h
			fs.x = clampf(fs.x, 0.0, 1.5)
			swim_fold[side] = fs
			var fold := fs.x
			if fold > 1e-4:
				ankle = _fold_point(hip, base, tgt, fold)
				if surf_env != null:
					noclip_off[side] = nc_saved
					solved = solve_noclip_leg(hip, ankle, side, spine_dir, body_belly, surf_env, opts)
				else:
					solved = BM.leg(hip, ankle, side, spine_dir, body_belly, thigh_len, shin_len, opts)
		if not thalassa_exact and s.ground_walk_blend < 0.15:
			# NO JERK (Gary 28 Nov, the playtest: "jerky motions due to limbs colliding ... no jerk/jitter"): whatever the sand
			# fold, the rock fold and the clearance pushes decide, the swimming foot never moves faster than LEG_MAX_REL
			# against her hip. A push that wants more is spread over the next ticks (a brief graze beats a snap).
			var rel: Vector3 = (solved.ik.eff as Vector3) - hip
			var pr = leg_out_prev.get(side)
			if pr != null and dt > 0.0:
				var dv: Vector3 = rel - (pr as Vector3)
				var cap := LEG_MAX_REL * dt
				if dv.length() > cap:
					rel = (pr as Vector3) + dv * (cap / dv.length())
					solved = BM.leg(hip, hip + rel, side, spine_dir, body_belly, thigh_len, shin_len, opts)
			leg_out_prev[side] = rel
		else:
			leg_out_prev.erase(side)
		if not thalassa_exact and get_floor != null and sand_contact and s.ground_walk_blend < 0.15:
			solved = _sand_contact(side, hip, solved, get_floor, spine_dir, body_belly, opts, dt)     # (rethink L3) the sand stops the leg (swimming: standing or wading, the feet are the ground's)
		else:
			_sand.erase(side)
		solved.ik.softStress = leg_spring.get_stress()
		solved.ik.groundContact = ground_contact
		return {"ik": solved.ik, "finMat": solved.finMat, "finDir": solved.finDir, "groundContact": ground_contact, "floorNormal": floor_n}

	var leg_l: Dictionary = solve_leg.call(-1.0)
	var leg_r: Dictionary = solve_leg.call(1.0)

	var swim_hand := func(ik: Dictionary, side: float) -> Transform3D:
		var fd := BM.nrm(ik.eff - ik.mid)
		var org := sin(total_time * (1.07 if side < 0 else 0.83) + side) * 0.12
		var feather := lerpf(0.25, 0.68, ik.get("pullFactor", 0.0)) + org
		var hy := fd
		var zb := BM.nrm(body_back + body_right * (side * feather))
		if ik.brace > 0.05 and ik.braceNormal != null:
			var rw := smoothstep(0.12, 0.85, ik.brace)
			var n: Vector3 = ik.braceNormal
			if ik.braceMode == "ceiling_touch":
				var cf := BM.nrm(fwd_horiz - n * fwd_horiz.dot(n))
				if cf.length() > 0.1: hy = BM.nrm(hy.lerp(cf, rw * 0.88))
				zb = BM.nrm(zb.lerp(n, rw * 0.94))
			else:
				zb = BM.nrm(zb.lerp(n, rw * 0.90))
		# (r6 elbows, J57 rise after the brush) a hand held low over the sand it has brushed (_br_low) lies flat over
		# it, fingers along the sand and the palm to it, as the reflex left it. ROOT of the 61-66 mm rise once the reflex
		# had handed the hand back (its own lift aside): the swim hand's fingers ran on along the forearm, tipped 22 deg
		# down at the sand, and the reflex's fend (FEND_SWIM_CLEAR under the lowest fingertip) lifted the wrist 31 mm to
		# clear them, while the arm itself was held 32 mm over the sand (HV_BRUSH_H)
		var bk: float = float(_br_low.get(side, 0.0)) if not thalassa_exact else 0.0
		if bk > 1e-3:
			var hf := Vector3(hy.x, 0.0, hy.z)
			if hf.length() > 1e-3:
				hy = BM.nrm(hy.lerp(hf.normalized(), bk))
				zb = BM.nrm(zb.lerp(Vector3.UP, bk))
		var xa := BM.nrm(hy.cross(zb))
		return BM.basis_xf(ik.eff, xa, hy, xa.cross(hy))
	var hand_l_mat: Transform3D = swim_hand.call(arm_l, -1.0)
	var hand_r_mat: Transform3D = swim_hand.call(arm_r, 1.0)
	var torch_x := BM.nrm(fore_l_dir.cross(body_back))
	var torch_mat := BM.basis_xf(torch_origin, torch_x, fore_l_dir, torch_x.cross(fore_l_dir))
	left_wrist_light_pos = torch_mat * Vector3(0, 0.072, 0)
	left_wrist_light_dir = fore_l_dir

	var sa_gaze: Vector3 = brain_swim.gazeDirWorld
	var lw_ := 0.0
	var rg_w := 0.0     # (living hover) the reflex glance's hold on the look (below)
	var sf_bend := 0.0; var tl_w := 0.0
	var sf_stab := Quaternion()
	if not thalassa_exact:
		# (swim r10) the relaxed head is the float's too, once she has come to rest let go (_sc_rest): round 9 dropped it
		# with the hover's weight alone, which the float after a settle reaches only in part (its head 8-12 deg forward
		# of the trunk's line against the posture's 10-20)
		var hd_w := maxf(sa_idle, _sc_rest) if not thalassa_exact else sa_idle
		var lk_w := hd_w * (1.0 - smoothstep(0.3, 0.8, spd))     # (swim r10) at rest: still, hanging in the water
		if hd_w > 0.0:
			var g_lv := Vector3(sa_gaze.x, 0.0, sa_gaze.z)
			if g_lv.length() > 1e-3: sa_gaze = BM.nrm(sa_gaze).rotated(g_lv.normalized().cross(Vector3.UP), -SA_NBP_HEAD * hd_w)
			# (swim r10) hanging still her head's place is the trunk's (the neutral body posture's, SA_NBP_HEAD_T forward of
			# its line: the world-level drop above left the float's head 8-11 deg forward against the hover's 10-18), and on
			# it she looks about (SA_LOOK) and nods on her own clock; travelling, none
			if lk_w > 0.0:
				var lk := _sa_look(total_time)
				var hd_d := SA_NBP_HEAD_T + lk.y
				var tg := (chest_fwd_swim * cos(hd_d) - chest_axis_y * sin(hd_d)).rotated(chest_axis_y, lk.x)
				# (living hover; natural_critique fault 7: "the face already points straight at the sand: nose pitch -75 deg
				# through the hover", looking at her navel) ROOT: the hanging head's place is the upright float's (the trunk's
				# level, SA_NBP_HEAD_T forward of its line), and lying prone the trunk's level is the sand under her chest,
				# tipped toward her feet. Lying along the sand she looks at it ahead of her face instead (HV_LOOK_AHEAD: her
				# eye's height over the floor she sees over that, m02 floor_seen), her looks and nod on it as before; meaning
				# to swim (the stick: m02 input_mag) she looks up where she will go (HV_GO_LIFT) before she moves
				var pr_w := 1.0 - smoothstep(0.70, 1.15, s.att_pitch)     # (m02 TRIM_UP: prone, not upright)
				if pr_w > 0.0:
					var eh: float = s.pos.y - s.floor_seen if is_finite(s.floor_seen) else INF
					var drop: float = clampf(atan2(eh, HV_LOOK_AHEAD), HV_DROP.x, HV_DROP.y) if is_finite(eh) else HV_DROP.y
					drop += lk.y
					var fh := BM.fwd(body_yaw, 0.0)
					var tg_p := (fh * cos(drop) - Vector3.UP * sin(drop)).rotated(Vector3.UP, lk.x)
					tg = BM.nrm(tg).slerp(BM.nrm(tg_p), pr_w)
				sa_gaze = BM.nrm(sa_gaze).slerp(BM.nrm(tg), lk_w)
		# (living hover; natural_critique fault 7: "the eyes do go first, but the head turns only 1.3-2.9 deg") ROOT: at
		# rest the look-about above (lk_w, up to 1) took the head's look over the brain's gaze, and the reflex glance in it
		# (the brain's REFLEX_GLANCE share) with it. A hand that notices the sand turns her head to it first: the brain's
		# glance spring (reflexGlance, 0..1, 0.20 s up) takes the look to the touch point (reflexGlancePos) by its own
		# weight, over the look-about and the hover's carriage, and the neck answers it at the brisk pace (HV_GLANCE_NECK)
		rg_w = clampf(float(brain_swim.get("reflexGlance", 0.0)), 0.0, 1.0)
		# (28 Dec 2026, "we added sense organs and brain in her. Check and refine") the same ROOT for all she watches: hanging still her eyes were on the fish and her head on the look-about. What her
		# brain looks at has her head too, most of the way (the eyes go the rest)
		lw_ = lk_w * clampf(float(brain_swim.get("lookW", 0.0)), 0.0, 1.0)
		if lw_ > 1e-3: sa_gaze = BM.nrm(sa_gaze).slerp(brain_swim.lookDir, lw_ * HV_LOOKS)
		var rg_p = brain_swim.get("reflexGlancePos")
		if rg_w > 1e-3 and rg_p != null:
			var rg_d := (rg_p as Vector3) - neck_pos
			if rg_d.length() > 1e-3: sa_gaze = BM.nrm(sa_gaze).slerp(rg_d.normalized(), rg_w * HV_GLANCE)
		else: rg_w = 0.0
		# (swim abzu) in a turn the head leads: it looks where her heading will be SA_HEAD_LEAD s on (Abzu: "head turn
		# and body curve toward the drift"); travelling straight the eyes rest a little under the line (no locked neck)
		var lead := clampf(yaw_vel * SA_HEAD_LEAD * stream_mix, -0.60, 0.60)
		# (swim r9) let go and drifting, she looks along her own heading, not where the view looks, and turns her head
		# off it toward where she drifts (SF_DRIFT_BEND.y, a bend below), held with the drift's curve. Her heading is
		# her own now (m02 att_yaw), and a view still turning (B101 turns it 1.5 s on) swung her head 30 deg into the
		# turn, away from her drift (critique r8 fault 3: the head toward the velocity). Round 6-8 read the turn from
		# her slip, which dies within a second of letting go
		var cu_w := smoothstep(0.0, 0.6, absf(_sf_curve))
		if cu_w > 0.0:
			var g0 := BM.nrm(sa_gaze).rotated(Vector3.UP, lead)
			lead += BM.wrap_pi(body_yaw - atan2(-g0.x, -g0.z)) * cu_w
		sa_gaze = BM.nrm(sa_gaze).rotated(Vector3.UP, lead)
		# (swim flow) ROOT of the craned head: prone, the look straight ahead is 90 deg of neck extension, and the head
		# followed it to its limit (55 deg). Streaming, the head lies in the body's line, the face SF_HEAD above it (a
		# diver's; lever 4b: SA_HEAD_DOWN under the line of travel, from that limit). The look still moves it from
		# there: up or down tips it, to a side BENDS it that way (about the belly's line: prone, a yaw of the neck
		# about the body's axis would roll the face to the side, a breath, not a look).
		# (swim r10: at rest the streaming head lets go too: after a settle her legs' share of the stream (swim_dol) lingers
		# and held the float's head in the body's line, its drop, looks and nod a third smaller than the hover's)
		var sf_w := smoothstep(0.10, 0.90, swim_dol) * (1.0 - lk_w)
		var g_ax := sa_gaze.dot(chest_axis_y)
		var g_up := atan2(sa_gaze.dot(-chest_fwd_swim), maxf(0.05, g_ax))     # rad the look rises off the body's line, toward her back
		# (28 Dec) ROOT of her head tipping aside by up to 29 deg as she swims straight up: her look stands square to her body's line there, so next to nothing (0.05) stood
		# under the line of this angle and a look 1 deg aside read as 22. The look's own length stands there now, wherever it points
		var g_side := atan2(sa_gaze.dot(chest_x), maxf(0.6 * sqrt(maxf(0.0, 1.0 - pow(sa_gaze.dot(chest_x), 2.0))), g_ax))
		# (girl light) head_lift: how much further this body lifts her face as she swims, x at an easy pace, y at full speed (streamlined)
		var hd_l := lerpf(head_lift.x, head_lift.y, smoothstep(2.5, 6.0, spd))
		# (28 Dec) while she reaches for something as she swims her head goes with her eyes (they turn 13 deg in their lids at most), and starts with them. Not by a bend: looking down and aside her face points along the
		# line the bend turns about, and the bend turned her crown and not her look. A swimmer who looks at a wall beside her turns her neck about its own length
		tl_w = float(along.look.get("w", 0.0)) * clampf(float(brain_swim.get("lookW", 0.0)) * 2.0, 0.0, 1.0) if brain_swim.get("focusId") == null else 0.0      # (a fish she watches she goes on watching: her hand finds its way alone)
		var sf_ext := clampf(SF_HEAD + hd_l + 0.45 * g_up, -0.20, 0.75 + hd_l * 0.6)
		# (swim r9) the drift's look is a bend whatever her speed: slowing, the side look passed to the neck's yaw about
		# the trunk's axis (sf_w), which prone rolls the face and tips the crown the other way under the raised head
		# (girl turns) ROOT of her head trailing a turn by 11 deg, for all its lead: streaming, the face hangs SF_HEAD's angle
		# under the body's line, toward the belly, and in a bank the belly points out of the turn: 37 deg of bank carried the
		# look 25 deg outward. What the bank takes the neck gives back, to the side
		var g_bank := 0.0
		if turn_look > 0.0:
			var g_h := Vector3(sa_gaze.x, 0.0, sa_gaze.z).normalized()
			var g_out := (chest_fwd_swim * cos(sf_ext)).dot(g_h.cross(Vector3.UP))
			var g_x := chest_x.dot(g_h.cross(Vector3.UP))
			if absf(g_x) > 0.3: g_bank = -clampf(atan2(g_out, sin(sf_ext) * g_x) if g_x > 0.0 else atan2(-g_out, -sin(sf_ext) * g_x), -0.7, 0.7) * turn_look * stream_mix * smoothstep(0.35, 0.75, Vector2(chest_axis_y.x, chest_axis_y.z).length()) * smoothstep(0.08, 0.40, sf_ext)     # (28 Dec) ... (face lifted: as she looks down along her own belly sin(sf_ext) runs through nothing, and up to 40 deg of bend stood there, now on this side, now on that) and only while she lies: climbing upright there is no bank
		sf_bend = _sf_bend.step(clampf(clampf(0.85 * g_side + g_bank, -0.62, 0.62) * sf_w * (1.0 - TL_BEND * tl_w) + SF_DRIFT_BEND.y * _sf_curve, -0.62, 0.62), 0.21, dt)
		var sf_look := chest_fwd_swim * cos(sf_ext) + chest_axis_y * sin(sf_ext)
		sa_gaze = sa_gaze.slerp(sf_look, sf_w) if sa_gaze.dot(sf_look) > -0.95 else sf_look
		if tl_w > 0.0: var tl_d := ((along.look.pos as Vector3) - neck_pos).normalized(); var tl_a := sf_look.angle_to(tl_d); tl_d = sf_look.slerp(tl_d, minf(1.0, TL_FAR / maxf(tl_a, 0.01))) if tl_a < 3.0 else sf_look; sa_gaze = sa_gaze.slerp(tl_d, tl_w) if sa_gaze.dot(tl_d) > -0.95 else sa_gaze
		# (lever 5 round 2; critique_descent fault 1: "the head stays in line (+4-5 deg), so it does not lead") leaving the
		# hover for a dive her head leads her turn: she looks down into the dive, her chin toward her chest, by the turn she
		# has still to make (m02 dive_turn_left) up to SF_DIVE_HEAD, eased in as her push-off starts and out as she comes
		# into her line (its own spring: the head's, solve_head)
		var dv_left: float = s.dive_turn_left() if sf_att > 0.0 else 0.0
		_sf_dive_head = lerpf(_sf_dive_head, minf(SF_DIVE_HEAD.x, SF_DIVE_HEAD.y * dv_left) * smoothstep(0.0, 0.25, s.tip_time()) * sf_att, BM.expk(SF_DIVE_HEAD.z, dt))
		if _sf_dive_head > 1e-4:
			var dv_look := chest_fwd_swim * cos(_sf_dive_head) - chest_axis_y * sin(_sf_dive_head)
			sa_gaze = sa_gaze.slerp(dv_look, smoothstep(0.0, 0.05, _sf_dive_head))
		# (swim flow) ROOT of the head's nod (stress J11: 4 reversals in 0.5 s where two packets overlap): the head was
		# posed in the rib cage's frame, so it pitched 2.5 deg with every wave under it (3 Hz in a boost). The wave runs
		# through the trunk; the head keeps its own line over it (the neck takes the rib cage's tilt up): the head's
		# attitude is turned back by exactly the wave's tilt of the neck-waist line. Its place still rides the wave.
		var sf_ax0 := BM.nrm(neck_pos - (waist_pos - body_back * sf_tilt))
		# (the shortest arc, written out: Quaternion(from, to) returns no turn at all under ~0.05 deg, a step each time the wave crosses the line)
		var sf_c := chest_axis_y.cross(sf_ax0) * sf_w
		sf_stab = Quaternion(sf_c.x, sf_c.y, sf_c.z, 1.0 + chest_axis_y.dot(sf_ax0)).normalized()
	if not thalassa_exact:
		# (living hover; critique fault 7: "in the swim-off the head dips and only lifts once the speed has passed 0.5
		# m/s") lying prone and still, meaning to swim (the stick, m02 input_mag) she looks up where she will go first:
		# her look lifts to the level ahead of her (HV_GO_LIFT over it) before she moves, and hands back to the stream's
		# head as she gathers speed. (Lying prone, still or streaming, her neck has the stream's reach, 1.08 rad of
		# extension, sw_hlim: the upright hover's 0.72 held the hover's head at its stop, 0.65 of it, and the look up could
		# lift the face 2 deg)
		var go_w := smoothstep(0.05, 0.45, s.input_mag) * (1.0 - smoothstep(0.25, 0.70, spd)) * (1.0 - smoothstep(0.70, 1.15, s.att_pitch))
		# (r3 flow, T4) taken up at once (the lift leads her), given back on her look's own ease
		if go_w >= _go_w:
			_go_w = go_w; _go_v = 0.0
		else:
			var gy := _go_w - go_w
			var ge := exp(-HV_GO_BACK * dt)
			var gc := _go_v + HV_GO_BACK * gy
			_go_w = go_w + (gy + gc * dt) * ge
			_go_v = (_go_v - gc * HV_GO_BACK * dt) * ge
		go_w = clampf(_go_w, 0.0, 1.0)
		if go_w > 0.0:
			var fh_go := BM.fwd(body_yaw, 0.0)
			var go_look := BM.nrm(fh_go * cos(HV_GO_LIFT) + Vector3.UP * sin(HV_GO_LIFT))
			sa_gaze = BM.nrm(sa_gaze).slerp(go_look, go_w)
	var sw_hlim := {"maxYaw": lerpf(1.04, TL_YAW, tl_w), "minPitch": lerpf(-0.58, HV_CHIN, lw_), "maxPitch": lerpf(0.72, 1.08, clampf(maxf(swim_blend, 0.0 if thalassa_exact else 1.0 - smoothstep(0.70, 1.15, s.att_pitch)), 0.0, 1.0)), "neckPitchShare": 0.44,
		"extraRoll": brain_swim.headTiltRad, "neckHalflife": 0.095 if brain_swim.get("objectiveFast", false) else lerpf(lerpf(0.21, HV_GLANCE_NECK, rg_w), TL_NECK, tl_w), "bend": sf_bend, "stab": sf_stab}
	if _sf_dive_head > 1e-5: sw_hlim["neckFwd"] = SF_DIVE_NECK * _sf_dive_head     # (lever 5 r2: leading a dive, her neck reaches forward with the look, SF_DIVE_NECK)
	var head := solve_head(dt, chest_pos, neck_pos, chest_x, chest_axis_y, chest_fwd_swim, sa_gaze, sw_hlim)
	swim_pose = {
		"mode": "swim", "neckPos": head.neckPos, "chestPos": chest_pos, "waistPos": waist_pos, "pelvisPos": pelvis_pos,
		"clavicleL": clavicle_l, "clavicleR": clavicle_r, "shoulderL": shoulder_l, "shoulderR": shoulder_r, "hipL": hip_l, "hipR": hip_r,
		"bodyRight": body_right, "bodyBack": body_back, "bodyAxisY": body_axis_y,
		"armL": arm_l, "armR": arm_r, "legL": leg_l, "legR": leg_r,
		"chestMat": chest_mat, "pelvisMat": pelvis_mat, "headMat": head.headMat, "handLMat": hand_l_mat, "handRMat": hand_r_mat, "torchMat": torch_mat,
		"headMotion": {"pos": head.headPos, "fwd": head.headFwd, "neckYaw": head.neckYaw, "neckPitch": head.neckPitch},
		"bodyPitch": body_pitch, "swimBlend": swim_blend, "reverseBlend": reverse_blend, "braceL": brace_l, "braceR": brace_r,
		"impactEnergy": impact_energy, "lightButtonReach": bp,
	}
	if arm_stroke > 0.0 and not thalassa_exact: swim_pose = _people_swim(swim_pose, body_right, body_axis_y, get_floor, dt)
	if people_swim and turn_heft and scull_on:
		var under: float = get_floor.call(chest_pos.x, chest_pos.z) if get_floor != null else -INF
		scull.clock(BM.wrap_pi(s.yaw - s.att_yaw), s.att_yaw_rate, s.att_steer > 0.5, s.heft_still(), s.surface_tread_blend > 0.3 or bp > 0.01 or s.jet_want > 0.1, chest_pos.y - under, dt)
		swim_pose = scull.pose(swim_pose, self, get_floor, dt); swim_pose["scull"] = scull.fingers; _fl_swept += scull.swept
	if people_swim and turn_heft and ways_on:
		ways.swim(Basis(Vector3.UP, s.att_yaw).inverse() * (s.wish as Vector3), not scull.on and s.surface_tread_blend < 0.3 and bp <= 0.01 and not (s.jets and s.jet_lead) and _ways_room(s, get_floor, query, dt) and not _act_live(s), s.get_speed(), dt)
		swim_pose = ways.pose(swim_pose, self, get_floor, dt)
	if people_swim and touch_on:
		var going: Vector3 = s.vel if s.get_speed() > 0.35 else BM.fwd(s.att_yaw, 0.0); var taken := {}
		for k: String in ["L", "R"]: taken[k] = maxf(float(reflex.hands[k].w) if reflex != null and _reflex_on() else 0.0, float((moments.arms.get(k, {}) as Dictionary).get("w", 0.0)))
		for k: String in ["L", "R"]: along.under[k] = fingers.felt_at(k) if fingers != null else Vector3.INF; along.deep[k] = float(fingers.too_deep[k]) if fingers != null else 0.0; along.off[k] = fingers.off.get(k, Vector3.ZERO) if fingers != null else Vector3.ZERO
		for k: String in ["L", "R"]: along.carried[k] = hip_lead.carried.get(k.to_lower(), Vector3.ZERO)
		along.rolled = body_roll; along.soft_top = env.get("soft_top", Callable()); along.pressing = float(s.floor_press); along.means = float(s.asked); along.feel(swim_pose, query, not scull.on and ways.w <= 0.05 and s.surface_tread_blend < 0.3 and bp <= 0.01 and not s.sprinting and not (s.jets and s.jet_lead) and absf(s.att_yaw_rate) < 1.4 and not _act_live(s), going.normalized(), s.get_speed(), upper_arm_len + forearm_len, taken, dt)
		swim_pose = along.pose(swim_pose, self, get_floor, dt)
		if fingers.mind != null:
			for k: String in ["L", "R"]: fingers.mind.comb[k] = float(along.ws[k]) * float(along.soft[k]); fingers.mind.along[k] = float(along.ws[k]) * (1.0 - float(along.soft[k])); fingers.mind.landed[k] = along.palm[k]; fingers.mind.past[k] = going.normalized() if along.kind[k] == "edge" and along.ws[k] > 0.0 else Vector3.ZERO
	var gwb := clampf(s.ground_walk_blend, 0.0, 1.0)
	_ml_swim(swim_pose, dt, s.pos)
	_ml_surf = float(s.config.surface_y) if bool(s.config.get("has_surface", true)) else INF     # (motion10 r2 merge) the water a leg leaving the ground moves in
	if gwb <= 0.005: _head_land_live = false     # (posture)
	if gwb > 0.005:
		if not _ml_walk_live and not thalassa_exact and not mode_pitch_fault and not mode_entry_fault:
			# (motion10 r2, mode legs) the walk pose's first solve after the water plants her feet anew on the ground it is
			# given, which is let down under the real one while she stands up (m02 shore_rise_lag), 0.3-0.4 m under the
			# floor (B17 21.8 s); from its second solve they stand on the floor. A weight of 4 % hid that step; the legs'
			# goal is the placer's foot from this tick now, so the pose is solved through that first plant before it is used
			solve_walk_wade(1e-4, s, total_time, get_floor, get_normal, query, sense, null, env.get("ray"), env.get("point_solid"))
		var walk := solve_walk_wade(dt, s, total_time, get_floor, get_normal, query, sense, on_shore_footstep, env.get("ray"), env.get("point_solid"))
		walk = _people_walk(walk, dt, s, get_floor, get_normal, env.get("ray"))
		walk = _people_jump(walk, dt, s, get_floor)
		var mp_g := _mp_pitch_of(walk, -(walk.bodyBack as Vector3)) if not thalassa_exact else NAN
		_mp_goal_v = clampf((mp_g - _mp_goal) / dt, -MP_RATE, MP_RATE) if (is_finite(mp_g) and is_finite(_mp_goal) and dt > 1e-5) else 0.0
		_mp_goal = mp_g
		if _mp_on:
			# (motion10 r1, mode pitch) the walk pose drawn at the one trunk pitch: hinged over her hips by what she has
			# still to rise (none once she stands: the walk pose as it is)
			walk = _mp_hinge(walk, _mp_x - _mp_goal)
			if bool(s.shore_grounded) and s.has_method("feel_attitude"): s.feel_attitude(_mp_x, _mp_v)
		elif not bool(s.shore_grounded) and not thalassa_exact and not mode_pitch_fault and not mode_entry_fault:
			# (motion10 r2) off the ground the one trunk pitch is the water's (body_pitch): the walk pose, while any of it
			# still shows, is drawn at it too, so the blend to the swim carries no pitch either way
			walk = _mp_hinge(walk, body_pitch - _mp_goal)
		if gwb >= 0.992 and not (bool(s.shore_grounded) and _ml_busy()):
			swim_pose = walk
		else:
			# (swim r11) the walk pose stands on a stand-in floor 1.24 m under her eye when there is no ground under her at all
			# (solve_walk_wade: walked off the world's edge); the blend's legs are not lifted onto it
			var ground_real: bool = is_finite(s.shore_floor_y) or (get_floor != null and is_finite(get_floor.call(s.pos.x, s.pos.z)))
			swim_pose = blend_swim_walk(swim_pose, walk, gwb, ground_real, get_floor, bool(s.shore_grounded), dt)
	_ml_walk_live = gwb > 0.005
	_ml_note(swim_pose, dt, gwb)
	return swim_pose

# ---- (motion10 r1) mode pitch: one trunk pitch through every mode (BEGIN). Off when thalassa_exact.
## Critique r0 fault 1 (plans/girl_body/motion10/r0/critique_r0.md): "mode changes snap the whole body upright in 3 to 8
## frames. A doll being stood up." B17 f653-f656: prone swim to standing in 0.1 s (345 deg/s, 2700 deg/s2 over 0.1 s).
## ROOT: the drawn trunk's pitch had an owner per mode and a blend weight between them. The swim pose draws it from
## pitch_spring (body_pitch, a state with inertia whose goal the water's forces set: m02 attitude); the walk pose builds
## its own upright trunk from the ground; the tick the motor grounded her the swim pose's goal jumped upright and
## blend_swim_walk lerped the two spines on ground_walk_blend (7 /s): the walk's trunk took over in 0.2 s, at whatever
## pitch she had swum in at.
## Now body_pitch is the ONE trunk pitch through the change, and each mode only sets where it is going:
##  - in the water the motor's attitude (as before)
##  - on the ground her legs stand her up to the walk pose's own trunk (_mp_stand): a critically damped pull (MP_W) with
##    what her hips can give (MP_ACC, their torque over her trunk's inertia; MP_RATE, how fast they extend under her
##    weight; MP_TAU, the muscle's rise time), from the pitch AND the rate she grounded with
##  - held by a creature, what it gives her (_ride_step)
## and each mode's pose is DRAWN at it: the swim pose as ever (body_axis_y), the walk pose hinged over her hips by what
## she has still to rise (_mp_hinge: the feet and legs it planted stay, her trunk, arms and head bow forward, as a
## person getting her feet under her does). The blend between the two poses then moves her hips under her and takes her
## legs from the water's to the ground's; it carries no pitch. The motor is told the pitch she is rising at
## (feel_attitude), so leaving the ground mid-rise the water takes her on from it.
## NOT changed: leaving the ground (wade to swim). The swim pose there lies along the shallows' floor and the blend
## lunges her into it, 280 deg/s on main (B17 11.4 s); the critique keeps it ("a believable forward lunge").
## JUDGEMENT (not measured on people): MP_ACC 300 deg/s2, MP_RATE 105 deg/s, MP_W 5.5 rad/s: from 35 deg (B17) she
## stands in 1.0 s, peak 100 deg/s (critique: "the trunk pitches over about 0.6-1.0 s").
const MP_W := 5.5
const MP_ACC := 5.236
const MP_RATE := 1.833
const MP_TAU := 0.05
const MP_SUB := 1.0 / 120.0
const MP_FREE := 0.9      # ground_walk_blend from which the swim pose's own pitch is its own again
const MP_DONE := Vector2(0.002, 0.01)     # rad, rad/s: within these of the walk's own trunk she stands (the walk pose as it is from then)
var mode_entry_fault := false      # planted fault (tests --fault modeentry): round 1's structure. The one trunk pitch leaving the water only; wading in
                                   # and taking hold of a creature a blend weight is the turn, and the legs change generator on one (J136-J138)
var mode_pitch_fault := false      # planted fault (tests --fault modesnap): main's structure, each pose its own trunk
var _mp_on := false                # her legs are standing her up: the walk pose is hinged to _mp_x
var _mp_seen := false              # she was on the ground last step
var _mp_slave := false             # the swim pose shows under the blend: it is drawn at _mp_x too
var _mp_x := PI * 0.5              # rad: the one trunk pitch while she stands up
var _mp_v := 0.0                   # rad/s
var _mp_acc := 0.0                 # rad/s2: her hips' pull now
var _mp_goal := NAN                # rad: the walk pose's own trunk pitch, last step
var _mp_goal_v := 0.0              # rad/s: and its rate
const MP_LEAN_D := 0.10            # m under wade_enter_depth: from there she leans into the water (JUDGEMENT: shoulder deep on this body)
var _mp_lean_p := 0.5              # rad: the pitch the water will have her at (the swim pose's own, hidden under the walk)
const MP_RD_RATE := 1.5            # rad/s: taking hold her trunk comes round behind her hands no faster (m02 body_act LATCH_TURN; the drawn
                                   # trunk line turns up to a sixth faster than the state: the spine's own layers and the creature's motion ride on it)
const MP_RF_T := 0.6               # s (JUDGEMENT)
var _mp_e := 0.0                   # rad, rad/s: her trunk's pitch apart from the ride pose's, and its rate
var _mp_ev := 0.0
var _mp_ride_r := 0.0              # rad/s: the ride pose's pitch rate, the last step alone
var _mp_rf := 0.0                  # s left: (r2) riding, what was left of that turn when the latch ended is still being made (the pose hinged over her hips to _mp_x, hands on the grips)
var _mp_cw := 0.0                  # 0..1: (r2) taking hold, the share of the creature's pitching that carries her (the latch's blend weight)
var _mp_rd := false                # (r2) she is taking hold of a creature: _mp_x meets the ride pose's own pitch as the latch ends
var _mp_hold := false              # (r2) this step the swim pose is drawn at _mp_x (under a latch's blend)
var _mp_ride_v := 0.0              # rad/s: the ride pose's trunk pitch rate, last step
var _mp_off := false               # (r2) she has left the ground: _mp_x follows the swim's own pitch until it meets it
var _mp_ride := NAN                # rad: the ride pose's trunk pitch, last step

## (motion10 r2; critique r1 F1, B25 f250-f262: "surfacing: about 35 degrees up to 15 degrees down in 12 frames, peak
## about 150 deg/s; reads as a porpoise over the surface") ROOT: the goal of her pitch where the motor's attitude is not
## hers is the rig's levelling, which lays her along her VELOCITY: the stream's hold. Over the water there is no stream.
## Her arc out of it (a breach: up at 45 deg, down at 40, 0.7 s) turned that goal 85 deg in the fall's half second and
## her trunk after it (172 deg/s as she met the water), though the motor has already said where she is going: fallen
## back, the surface takes her (its tread, unless she asks to dive: m02 tread_would), and the tread's line is the goal
## her pitch has the moment its band has her. So over the water her goal is the one the water she is falling to will
## give her: the surface's own line when it will take her (the tread's share of the goal, 1 from the time her eye is
## over it until the motor's own share has come in under it), her arc's as before when she asks to dive (in head
## first, an explicit dive). She turns toward it from the tick she leaves the water, through the whole of her arc, and
## meets the surface as it will hold her.
var surf_pull_fault := false    # planted fault (tests --fault surfpull): at the surface the pitch spring pulls with all its stiffness (main's)
const SP_ACC := 3.5             # rad/s2: afloat, what her body can turn her trunk with (JUDGEMENT: 200 deg/s2; MP_ACC, her hips with her feet on the ground, is 300)
const SP_RATE := 1.4            # rad/s: and how fast (JUDGEMENT: 80 deg/s; MP_RATE, standing up, is 105)
var _lay_x := 0.0               # rad, rad/s, rad/s2: the strokes' and the look's lean on her float, as a state (see 'lay')
var _lay_v := 0.0
var _lay_a := 0.0
var _lay_g := NAN               # rad: the blends' sum a step ago
const TREAD_W := 13.0           # rad/s: the rig's tread share follows the motor's (twice the motor's own rate: 0.15 s behind it)
var _tread_x = BM.CritSpring1D.new(0.0)
var tread_step_fault := false   # planted fault (tests --fault treadstep): the rig's tread share is the motor's eased one as it is (round 2's)
var air_lean_fault := false     # planted fault (tests --fault airlean): the strokes' leans drawn over the water as in it (main's: monkey seed 2001 tips over backwards in a breach)
## the share of her trunk in the water (1 her eye under it .. 0 her hips out of it), by her eye's height over it
func _stroke_wet(s) -> float:
	if thalassa_exact or air_lean_fault or not bool(s.config.has_surface) or bool(s.shore_grounded) or bool(s.shore_is_airborne): return 1.0
	return 1.0 - smoothstep(0.0, pelvis_waist_len + waist_chest_len + neck_len, s.pos.y - float(s.config.surface_y))     # (her hips to her skull's base: the body's own lengths)
var air_line_fault := false     # planted fault (tests --fault airline): over the water her pitch's goal is her velocity's line and her fall is felt as a push (round 1's)
const DRIFT_KNEE := 0.6          # of the drift lean's limit: from here it eases onto the limit
## x held within +-lim: itself up to knee x lim, eased onto the limit beyond (value and slope continuous)
static func _soft_lim(x: float, lim: float, knee: float) -> float:
	var k := lim * knee
	var ax := absf(x)
	if ax <= k: return x
	return signf(x) * (k + (lim - k) * tanh((ax - k) / (lim - k)))
const FELT_W := 8.4             # rad/s: the felt push's take-up (its lag 2 / FELT_W: Thalassa's 4.2 /s ease)
var _acc_v := Vector3.ZERO      # m/s3: the felt push's rate of change (smooth_accel's)
var _fall_v_was := NAN          # m/s: the motor's fall_v a step ago (see the felt acceleration, _update_swim_step)
var _air_take := 0.0            # 0..1: the surface's share of her pitch's goal while her eye is over it, and until the tread's own has come in
var _air_t := 0.0               # s: how long her eye has been over the water
const AIR_TAKE_RATE := Vector2(6.5, 8.0)     # /s (in), out: the motor's own for its tread share (m02 surface_tread_blend)
const AIR_FALL := 15.5          # m/s2: her fall out of the water (m02 _update_swim's)
func _air_take_step(dt: float, s) -> float:
	if thalassa_exact or air_line_fault or mode_pitch_fault or s.get("tread_would") == null or not bool(s.config.has_surface) or bool(s.shore_grounded) or bool(s.shore_is_airborne):
		_air_take = 0.0; _air_t = 0.0
		return 0.0
	var h: float = s.pos.y - float(s.config.surface_y)
	if h <= 0.0: _air_t = 0.0
	if not bool(s.tread_would):
		_air_take = lerpf(_air_take, 0.0, BM.expk(AIR_TAKE_RATE.y, dt))
	elif h > 0.0:
		# the turn takes the whole of her arc: its share by the time she has been over the water of the time until her
		# eye is back at it (her fall's, from her height and her speed now; a breach's push still lifting her makes it
		# longer, and the share never goes back)
		_air_t += dt
		var rem: float = (s.vel.y + sqrt(maxf(0.0, s.vel.y * s.vel.y + 2.0 * AIR_FALL * h))) / AIR_FALL
		_air_take = maxf(_air_take, smoothstep(0.0, 1.0, _air_t / maxf(_air_t + rem, 1e-4)))
	elif not (bool(s.tread_now) or bool(s.tread_bound)):
		# back under the water and the surface does not have her, nor is she making for it: the goal is the stream's again
		# (held otherwise: the fall's plunge takes her eye through the tread's band and under it for a moment, B25 8.83 s,
		# B27 2.05 s, and she comes back up into it)
		_air_take = lerpf(_air_take, 0.0, BM.expk(AIR_TAKE_RATE.y, dt))
	if _air_take < 0.004: _air_take = 0.0
	# (the surface takes her where the water is deep enough to float her: lifted off her feet in the shallows, her eye
	# over the water as it is standing there, she is the ground's still: level_w's own measure, B18 22.8 s)
	var deep: float = smoothstep(float(s.config.wade_enter_depth) + 0.15, float(s.config.wade_enter_depth) + 1.0, float(s.shore_water_depth)) if is_finite(s.shore_water_depth) else 1.0
	return _air_take * deep

## a pose's trunk pitch (rad, as body_pitch: 0 level along 'fwd', PI/2 plumb, past it leaning back)
static func _mp_pitch_of(p: Dictionary, fwd: Vector3) -> float:
	var u: Vector3 = (p.neckPos as Vector3) - (p.pelvisPos as Vector3)
	var f := Vector3(fwd.x, 0.0, fwd.z)
	if f.length() < 1e-4: return PI * 0.5
	return atan2(u.y, u.dot(f.normalized()))

## her legs stand her up: the one trunk pitch (_mp_x, from pitch_spring's state the tick she grounds) to the walk's own
## trunk pitch over dt. true while the swim pose is drawn at it (on the ground, until the walk pose is all but all that
## is drawn, MP_FREE). From then the swim pose's pitch is its own again (unseen under the walk: lying along the shallows' floor as
## before, from where she lunges back into a swim when the water takes her off her feet; the critique keeps that lunge,
## B17 f342-f366), and the walk pose keeps its hinge until she stands, on the ground or lifted off it
func _mp_stand(dt: float, s) -> bool:
	if thalassa_exact or mode_pitch_fault: return false
	var grounded := bool(s.shore_grounded)
	var gwb := clampf(s.ground_walk_blend, 0.0, 1.0)
	if not grounded:
		if _mp_seen:
			# (motion10 r2) the tick she leaves the ground: the one trunk pitch goes on from the trunk she stood (or was
			# still rising) with, to the water's own (_mp_follow). Still slaved (grounded a moment ago), the swim pose's
			# spring already is that trunk
			# (not when the walk pose is gone the same tick, ground_walk_blend 0: the game moved her and the motor started
			# again, B41. No change of hers: the swim pose as it is)
			if not _mp_slave and gwb > 0.005 and not mode_entry_fault:
				if not _mp_on:
					_mp_x = _mp_goal if is_finite(_mp_goal) else PI * 0.5
					_mp_v = _mp_goal_v
					_mp_acc = 0.0
				_mp_off = true
			_mp_on = false; _mp_slave = false
		_mp_seen = false
	elif not _mp_seen:
		# the tick she grounds: from the pitch and the rate the water had her at (the drawn one: still following, _mp_x)
		_mp_seen = true; _mp_on = true; _mp_slave = true
		if not _mp_off:
			_mp_acc = 0.0
			_mp_x = pitch_spring.val; _mp_v = pitch_spring.vel
		_mp_off = false
	# (motion10 r2; critique r1 N3: "a wader leans in and pushes off over 0.5-0.8 s", and r0 fault 12: "wading shows no
	# drag: same cadence and trunk as dry walk") the ground's goal for her trunk is the walk pose's own, and in water
	# deep enough to float her (from MP_LEAN_D under the depth she grounds at, to the depth she floats off at: neck to
	# chin deep on this body) she leans into it, as far by the depth as the pitch the water will have her at (the swim
	# pose's own in the shallows, _mp_lean_p). So she is lying into the water when it takes her off her feet, and the
	# change to the swim starts from there. Without it a wave that lifts her off in the shallows (B18 22.0 s) found her
	# plumb, her eye 0.9 m over the floor, with no trunk rate that could lay her along it before her legs met it.
	var lean_k := 0.0
	if grounded and bool(s.config.has_surface) and not bool(s.shore_is_airborne) and is_finite(s.shore_water_depth) and not mode_entry_fault:
		lean_k = smoothstep(float(s.config.wade_enter_depth) - MP_LEAN_D, float(s.config.wade_exit_depth), float(s.shore_water_depth))
	if not _mp_slave: _mp_lean_p = pitch_spring.val
	if grounded and not _mp_on and lean_k > 0.0 and is_finite(_mp_goal):
		_mp_on = true; _mp_x = _mp_goal; _mp_v = _mp_goal_v; _mp_acc = 0.0
	if not _mp_on: return false
	var g := _mp_goal if is_finite(_mp_goal) else PI * 0.5
	g -= lean_k * maxf(0.0, g - _mp_lean_p)
	var n := maxi(1, ceili(dt / MP_SUB - 1e-6))
	var h := dt / float(n)
	for i in n:
		var want := clampf(-MP_W * MP_W * (_mp_x - g) - 2.0 * MP_W * _mp_v, -MP_ACC, MP_ACC)
		want = clampf(want, (-MP_RATE - _mp_v) * 8.0, (MP_RATE - _mp_v) * 8.0)     # (her hips extend no faster: the pull gives out as she nears it)
		_mp_acc += (want - _mp_acc) * (1.0 - exp(-h / MP_TAU))
		_mp_v += _mp_acc * h
		_mp_x += _mp_v * h
	# (the swim pose's share of the drawn trunk is under 3 % from MP_FREE on: free then, it has the time on the ground to lie
	# along the shallows' floor before a wave lifts her off again, B18)
	if not grounded or gwb >= MP_FREE: _mp_slave = false
	if absf(_mp_x - g) < MP_DONE.x and absf(_mp_v) < MP_DONE.y and gwb >= 0.992 and lean_k <= 0.0:
		_mp_on = false     # she stands: the walk pose as it is
		return false
	return _mp_slave

## (motion10 r2; critique r1 N3 "walk into swim pitches 45 degrees in 4 frames", B17 f340-f344, and N4 "ride mount tips
## upright to prone in about 10 frames", B51d f10-f22) ROOT: round 1 gave the one trunk pitch to LEAVING the water (the
## stand-up, the ride's release) only. Entering it the old structure stood: wading, the swim pose lay hidden along the
## shallows' floor (26 deg) under the standing walk pose (87 deg) and ground_walk_blend (5.8 /s) swapped one for the
## other; latching, blend_chain's weight swapped the upright float for the prone ride pose in the latch's 1.0 s.
## The same state both ways now: the tick the mode changes _mp_x / _mp_v go on from the trunk that was drawn, and are
## pulled to the new mode's own pitch (the goal it sets: 'g', its rate 'gv') by the same hips (MP_W, MP_ACC, MP_RATE,
## MP_TAU; the goal's own speed fed forward, so a moving goal is met, not trailed). Every pose that shows is drawn at
## it. Met (MP_DONE), the mode's pose is its own again.
func _mp_pull(dt: float, g: float, gv: float, rate := MP_RATE) -> void:
	var n := maxi(1, ceili(dt / MP_SUB - 1e-6))
	var h := dt / float(n)
	for i in n:
		var want := clampf(-MP_W * MP_W * (_mp_x - g) - 2.0 * MP_W * (_mp_v - gv), -MP_ACC, MP_ACC)
		want = clampf(want, (-rate - _mp_v) * 8.0, (rate - _mp_v) * 8.0)
		_mp_acc += (want - _mp_acc) * (1.0 - exp(-h / MP_TAU))
		_mp_v += _mp_acc * h
		_mp_x += _mp_v * h

## off the ground (_mp_off, set by _mp_stand the tick she leaves it): the one trunk pitch to the swim's own
## (pitch_spring, stepped freely just before). true while the swim pose is drawn at _mp_x
func _mp_follow(dt: float, s) -> bool:
	if not _mp_off: return false
	if thalassa_exact or mode_pitch_fault or bool(s.shore_grounded):
		_mp_off = false
		return false
	_mp_pull(dt, pitch_spring.val, pitch_spring.vel)
	if absf(_mp_x - pitch_spring.val) < MP_DONE.x and absf(_mp_v - pitch_spring.vel) < MP_DONE.y * 4.0:
		_mp_off = false     # met: the water's own from here
		return false
	return true

## the one trunk pitch to goal 'g' (its rate 'gv'), met when 'rem' s (as of a step ago) are up: the smoothest turn that
## gets there (place, speed and change of speed met: a quintic, planned again each step from the pitch she has)
func _mp_meet(dt: float, g: float, gv: float, rem: float) -> void:
	if rem <= dt + 1e-6:
		_mp_x = g; _mp_v = gv; _mp_acc = 0.0
		return
	var e := BM.wrap_pi(_mp_x - (g - gv * dt)); var ev := _mp_v - gv; var ea := _mp_acc
	var r2 := rem * rem
	var a5 := -(ea * r2 + ev * (6.0 * rem) + e * 12.0) / (2.0 * r2 * r2 * rem)
	var a4 := (ea * (3.0 * r2) + ev * (16.0 * rem) + e * 30.0) / (2.0 * r2 * r2)
	var a3 := -(ea * (3.0 * r2) + ev * (12.0 * rem) + e * 20.0) / (2.0 * r2 * rem)
	var h := dt
	_mp_x = g + ((((a5 * h + a4) * h + a3) * h + ea * 0.5) * h + ev) * h + e
	_mp_v = gv + (((a5 * (5.0 * h) + a4 * 4.0) * h + a3 * 3.0) * h + ea) * h + ev
	_mp_acc = ((a5 * (20.0 * h) + a4 * 12.0) * h + a3 * 6.0) * h + ea

## pose p with her trunk, arms and head turned by 'ang' rad (+ back toward plumb and past it) about her hips' line
func _mp_hinge(p: Dictionary, ang: float) -> Dictionary:
	if absf(ang) < 1e-6: return p
	var hl: Vector3 = p.hipL; var hr: Vector3 = p.hipR
	var ax := hr - hl
	if ax.length() < 1e-5: return p
	var rot := Basis(ax.normalized(), ang)
	var c := (hl + hr) * 0.5
	var o := p.duplicate()
	for k in ["chestPos", "pelvisPos", "neckPos", "waistPos", "shoulderL", "shoulderR", "clavicleL", "clavicleR"]:
		o[k] = c + rot * ((p[k] as Vector3) - c)
	for k in ["headMat", "chestMat", "pelvisMat", "handLMat", "handRMat", "torchMat"]:
		var x: Transform3D = p[k]
		o[k] = Transform3D(rot * x.basis, c + rot * (x.origin - c))
	for k in ["armL", "armR"]:
		var a: Dictionary = (p[k] as Dictionary).duplicate()
		for q in ["root", "mid", "eff"]: a[q] = c + rot * ((a[q] as Vector3) - c)
		for q in ["bendAxis", "dir"]:
			if a.has(q): a[q] = rot * (a[q] as Vector3)
		o[k] = a
	for k in ["bodyBack", "bodyAxisY"]:
		o[k] = rot * (p[k] as Vector3)
	var hm: Dictionary = (p.headMotion as Dictionary).duplicate()
	hm.pos = c + rot * ((hm.pos as Vector3) - c)
	hm.fwd = rot * (hm.fwd as Vector3)
	o.headMotion = hm
	return o

## her trunk leaned over her pelvis by 'ang', her hands kept where they hold (a ride's grips): the arms reach them from
## the turned shoulders. (motion10 r2, drawn frames, every dolphin ride B51a-h B96 at the tick the latch ends: the spine
## 24-40 mm and a foot's ball 88 mm in one tick, B51f 173 mm) ROOT: the latch's last tick drew the turn that is left as
## blend_chain's lean (the trunk above the pelvis turned about the pelvis, the pelvis and her body's frame the ride
## pose's own, on the creature) and the ride's first tick drew the same angle as _mp_hinge (pelvis, the body's frame
## and all turned about the hip line): one angle, two different bodies, exchanged in one tick. This is the lean
## blend_chain makes, on the ride pose, so the turn that is left is one body from the latch through the ride
func _mp_hinge_held(p: Dictionary, ang: float) -> Dictionary:
	if absf(ang) < 1e-6: return p
	if ride_lean_fault: return _mp_hinge_held_r1(p, ang)
	var pm: Transform3D = p.pelvisMat
	var c: Vector3 = p.pelvisPos
	var rot := Basis(pm.basis.x.normalized(), ang)
	var o := p.duplicate()
	for k in ["chestPos", "neckPos", "waistPos", "shoulderL", "shoulderR", "clavicleL", "clavicleR"]:
		o[k] = c + rot * ((p[k] as Vector3) - c)
	for k in ["headMat", "chestMat"]:
		var x: Transform3D = p[k]
		o[k] = Transform3D(rot * x.basis, c + rot * (x.origin - c))
	for k in ["armL", "armR"]:
		var a0: Dictionary = p[k]
		var sk_: Vector3 = c + rot * ((a0.root as Vector3) - c)
		o[k] = BM.two_bone(sk_, a0.eff, c + rot * ((a0.mid as Vector3) - c), upper_arm_len, forearm_len, 0.985, 0.04, 142.0)
	o.handLMat = Transform3D((p.handLMat as Transform3D).basis, o.armL.eff)
	o.handRMat = Transform3D((p.handRMat as Transform3D).basis, o.armR.eff)
	o.bodyAxisY = ((o.neckPos as Vector3) - c).normalized()
	var hm: Dictionary = (p.headMotion as Dictionary).duplicate()
	hm.pos = c + rot * ((hm.pos as Vector3) - c)
	hm.fwd = rot * (hm.fwd as Vector3)
	o.headMotion = hm
	return o

var ride_lean_fault := false       # planted fault (tests --fault ridelean): the turn left at the latch's end drawn as round 2 first drew it (the hinge over the hip line)
func _mp_hinge_held_r1(p: Dictionary, ang: float) -> Dictionary:
	var o := _mp_hinge(p, ang)
	for k in ["armL", "armR"]:
		var a0: Dictionary = p[k]
		var a1: Dictionary = o[k]
		var ik := BM.two_bone(a1.root, a0.eff, (a1.mid as Vector3), upper_arm_len, forearm_len, 0.985, 0.04, 142.0)
		o[k] = ik
	for k in ["handLMat", "handRMat", "torchMat"]:
		o[k] = p[k]
	o.handLMat = Transform3D((p.handLMat as Transform3D).basis, o.armL.eff)
	o.handRMat = Transform3D((p.handRMat as Transform3D).basis, o.armR.eff)
	return o
# ---- (motion10 r1) mode pitch (END)

# ---- (motion10 r2) mode legs: the legs through a change between the water and the ground (BEGIN). Off when thalassa_exact.
## Critique r1 N2 (plans/girl_body/motion10/r1/critique_r1.md): "swim to stand: legs snap under the body in 2 frames",
## B17 f653-f655 (hip 527 deg/s, knee 452 deg/s, the foot 3.7 m/s against the pelvis over 0.1 s). "Root: r1 gave the trunk
## one pitch state; the legs still switch from the swim oscillator to the foot placer on a blend weight."
## ROOT: blend_swim_walk drew each ankle at lerp(the swim leg's, the walk leg's, ground_walk_blend): two generators that
## know nothing of each other (the kick trails her legs along her line; the placer plants her feet under her hips) and
## a weight that runs 0 -> 0.8 in 0.23 s. The weight was the motion: whatever the two were apart, it was crossed in that
## time, from rest, at any speed.
## Now each leg is ONE state through the change: the tick the mode changes the leg belongs to the new mode's generator
## (the goal it sets: grounded the placer's foot in the world, in the water the kick's ankle from her hip), and what the
## drawn leg was apart from that goal, in place AND in speed, is carried on and brought to nothing as a limb with
## inertia does it: one smooth move (its speed kept at the start, speed and its change nil at the end; the quintic of
## inertialization, Bollo GDC 2018) over ML_T. So her trailing legs swing down and under her over ML_T, at the speed
## they had, the foot reaching its plant late ("legs swing down and forward over 0.3-0.5 s, a foot reaches for the
## bottom"), and leaving the ground her feet peel off into the kick the same way. A change back in the middle starts
## from the drawn leg again (place and speed), so flapping on a wave's edge (B18) carries no step either.
## The foot's frame (flat on the ground against pointed in the water) is the same state's: tf below.
## The trunk above (pelvis, spine, arms) still moves from one pose to the other on ground_walk_blend; its pitch is the
## mode pitch state's (above), the same in both poses.
## JUDGEMENT (not measured on people): ML_T 0.55 s (the critique's 0.3-0.5 s for the swing, and the foot down at its end).
const ML_T := 0.55
const ML_VTAU := 0.06
const ML_KNEE_R := 0.045           # m: her knee's half thickness
const ML_KNEE_UP := 0.20           # m: a knee holds her hips up by no more
const ML_WAIT := 0.02              # s: the step the end waits by
const ML_TMAX := 1.1               # s: a leg's move on the ground at the longest (JUDGEMENT: two of ML_T)
const ML_V := 2.0                  # m/s: a swinging leg's speed against her hips (the wading step's own, measured: B17, B18 1.9-2.2)
const LEVEL_READ_STEP := 0.06   # m: the level walk's ground read along her path at least this often (a kerb's depth is 0.14 m and more)
var level_read_sparse := false   # tests: true reads the old four points (stress --fault lvlsparse)
const ML_DRAG := 3.2                # 1/m: a leg swinging in water slows at ML_DRAG |u| u, u its ankle's speed through the water. A rod turning about the hip: drag torque 1/8 rho Cd w w^2 L^4 against inertia m L^2 / 3 gives du/dt = 3/8 rho Cd A u^2 / m; her leg A = 0.085 m2 broadside (thigh 0.11 x 0.36, shin 0.08 x 0.34, foot), Cd 1.1, m 11 kg (5.6 kg of leg and as much water carried with it): 3.2 (JUDGEMENT: estimated, not measured)
var _ml_surf := INF                # the water's surface this step (INF: no surface, all water)
var mode_leg_drag_fault := false   # planted fault (tests --fault legdrag): a leg leaving the ground keeps its swing's speed in the water as in air (J138 on B17 at 120 Hz)
var mode_hip_clock_fault := false  # planted fault (tests --fault hipclock): her hips' move on the ground keeps its own ML_T whatever her legs need (J138 on B17)
var mode_leg_time_fault := false   # planted fault (tests --fault legtime): a leg's move its one time whatever its way
const ML_VIN := 0.6                # share of ML_T from which the goal's own speed is matched in full
const ML_TP := 1.0                 # s: after the game moved her the blend's legs are the weight's (ground_walk_blend is home in 0.7 s)
const ML_TELEPORT := 1.0           # m in one step: the game moved her (as solve_walk_wade's ground_follow)
const ML_VG_MAX := 6.0             # m/s: no goal of a leg moves faster of its own (a sprint's swinging foot against the ground: twice her speed)
var _ml_g := -1                    # 1 grounded / 0 not, the last blend step (-1: none yet)
var _ml_st := {}                   # part (-1 / 1 a leg, 0 the pelvis) -> {p, v, a: its state, g, vg: its goal last step, T, t, w0: foot weight apart, tf}
var _ml_prev := {}                 # side -> {w: drawn ankle (world), h: from its hip, vw, vh: their speeds, tf: foot weight}
var _ml_sw := {}                   # side -> {h: the swim leg's ankle from its hip, v: its speed}
var _ml_tgt := Vector3.ZERO
var _ml_w := 0.0
var _ml_tp := 0.0                  # s left in which nothing is carried (the game moved her)
var _ml_eye := Vector3.ZERO        # her eye (m02 pos) this step: the hips are told from it
var _ml_walk_live := false         # the walk pose was solved last step
var _ml_rem := 0.0                 # s: how long this blend still runs (ground_walk_blend to its hand-over)
var _ml_new := false               # this blend step is the change's first

## the swim pose's own legs and hips, every step (the goal in the water, and its speed)
func _ml_swim(sp: Dictionary, dt: float, eye: Vector3) -> void:
	if thalassa_exact: return
	var tp := eye - _ml_eye
	_ml_eye = eye
	_ml_tp = maxf(0.0, _ml_tp - dt)
	if tp.length() > ML_TELEPORT:
		# the game moved her (a teleport, B41: the motor starts again, off the ground for a tick, and the walk pose
		# comes back under the blend's weight): no motion of hers, so nothing is carried through it. Until that blend
		# is over (ML_TP) the legs are the weight's, as they were
		_ml_tp = ML_TP
		_ml_prev.clear(); _ml_st.clear(); _ml_sw.clear(); _ml_g = -1
	var now := {-1.0: (sp.legL.ik.eff as Vector3) - (sp.legL.ik.root as Vector3), 1.0: (sp.legR.ik.eff as Vector3) - (sp.legR.ik.root as Vector3), 0.0: sp.pelvisPos as Vector3}
	var kv := 1.0 - exp(-dt / ML_VTAU)
	for sd in now:
		var h: Vector3 = now[sd]
		var v := Vector3.ZERO
		if _ml_sw.has(sd) and dt > 1e-5: v = (_ml_sw[sd].v as Vector3).lerp((h - (_ml_sw[sd].h as Vector3)) / dt, kv)
		_ml_sw[sd] = {"h": h, "v": v}

## the legs and hips as drawn, every step (what a change of mode goes on from): 0.0 the pelvis, -1.0 / 1.0 each ankle,
## in the world ('w') and (an ankle) from its hip ('h')
func _ml_note(p: Dictionary, dt: float, gwb: float) -> void:
	if thalassa_exact: return
	var blend: bool = p.get("mode", "") == "swim_wade_blend"
	if not blend:
		_ml_g = -1; _ml_st.clear()
	var kv := 1.0 - exp(-dt / ML_VTAU)
	for sd in [-1.0, 1.0, 0.0]:
		var w: Vector3; var h: Vector3
		if sd == 0.0:
			w = p.pelvisPos; h = w - _ml_eye
		else:
			var lg: Dictionary = p.legL if sd < 0.0 else p.legR
			w = lg.ik.eff; h = w - (lg.ik.root as Vector3)
		var vw := Vector3.ZERO; var vh := Vector3.ZERO
		if _ml_prev.has(sd) and dt > 1e-5:
			# (their speeds over ML_VTAU: the motor moves her once a frame and the rig may step twice in it, B40)
			vw = (_ml_prev[sd].vw as Vector3).lerp((w - (_ml_prev[sd].w as Vector3)) / dt, kv)
			vh = (_ml_prev[sd].vh as Vector3).lerp((h - (_ml_prev[sd].h as Vector3)) / dt, kv)
		var tf: float = float(_ml_st[sd].tf) if (blend and _ml_st.has(sd)) else (1.0 if gwb > 0.5 else 0.0)
		_ml_prev[sd] = {"w": w, "h": h, "vw": vw, "vh": vh, "tf": tf}

func _ml_begin(grounded: bool, gwb: float, _dt: float) -> void:
	var g := 1 if grounded else 0
	_ml_new = g != _ml_g
	_ml_g = g
	# the blend hands over to the walk pose at 0.992 (7 /s) and to the swim pose at 0.004 (5.8 /s): m02 ground_walk_blend
	_ml_rem = (log(maxf(1.0 - gwb, 0.008) / 0.008) / 7.0) if grounded else (log(maxf(gwb, 0.004) / 0.004) / 5.8)

## one part's state this step. 'g' the mode's goal for it now; 'p0' / 'v0' where the part was drawn last step and how
## fast (read only the step the mode changes: from then the state is its own), in the goal's frame of reference; 'vg0'
## the goal's own speed if known that step; 'wd' the goal of its weight (a foot's share of the ground), 'w_was' the
## weight it had. Returns the drawn place; _ml_w its weight.
## The state is the part's place, speed and change of speed (p, v, a). Each step it goes on by the smoothest move that
## brings it onto the goal, at the goal's speed, when ML_T is up (place, speed and change of speed all met: a quintic,
## planned again each step from where the part IS, against where the goal is NOW). So the part never steps, whatever
## the goal does (the walk pose's first steps after the water are a pose finding its feet: its hips rise 0.23 m in
## 0.08 s, B17 21.8 s), and a goal that moves (a swinging foot, the kick) is met moving.
func _ml_go(key: float, g: Vector3, p0: Vector3, v0: Vector3, vg0: Vector3, have: bool, wd: float, w_was: float, dt: float) -> Vector3:
	if _ml_new or not _ml_st.has(key):
		var T := 0.0
		if have:
			# (r2 finish; B18 12.2 s at 30 and 20 Hz: a thigh 469 deg/s, the foot 2.9 m/s against her hips) the move had
			# ML_T whatever it had to cover: a foot swinging forward at 2 m/s in a wading step, 0.5 m from where the kick
			# trails it, was stopped, turned and brought back in that time. A leg's move takes the time its way needs at
			# a swinging leg's speed (ML_V: the wading step's own, 2 m/s against her hips): the shortest from ML_T up
			# whose planned move stays under it, and done before the blend is (_ml_rem)
			# Leaving the ground the swim pose takes over when the blend of the two is done (_ml_rem); on the ground the
			# move may outlast the blend (ML_TMAX, _ml_busy: the walk pose is all of her but her legs and hips until they
			# are home)
			var on_g: bool = _ml_g == 1 and not mode_leg_time_fault
			var cap := ML_TMAX if on_g else maxf(ML_T, 0.9 * _ml_rem)
			T = ML_T
			var e0 := p0 - g; var ev0 := v0 - vg0
			if not mode_leg_time_fault:
				# (against the goal as it moves, and as if it stood: the goal's speed on the change's tick is one step's
				# difference of a pose that has just changed its own mode, B18 11.9 s)
				# (a leg's: her hips' move keeps ML_T. Longer, stepping off a ledge 2.4 m over the water they trailed her fall
				# by more and came back 0.12 m in a tick against her eye, monkey seed 2001 14.08 s, J5)
				while key != 0.0 and T < cap and maxf(_ml_peak(e0, ev0, T), _ml_peak(e0, v0, T)) > ML_V: T += 0.05
			T = clampf(minf(T, cap if on_g else 0.9 * _ml_rem), 1e-3, cap)
		_ml_st[key] = {"p": p0, "v": v0, "a": Vector3.ZERO, "g": g - vg0 * dt, "vg": vg0, "T": T, "t": -dt, "w0": (w_was - wd) if have else 0.0, "tf": wd,
			"Tmax": (T if mode_leg_time_fault else (ML_TMAX if _ml_g == 1 else maxf(T, 0.9 * _ml_rem)))}
	var q: Dictionary = _ml_st[key]
	if key == 0.0 and _ml_g >= 0 and not mode_hip_clock_fault:
		# HIPS RISE AS FAST AS THE LEGS UNDER THEM LET THEM (merged round 2: B17 J138, a knee opening 615-668 deg/s at
		# 22.05 s, 0.25 s after she grounded at 3.4 m/s). ROOT: her hips came to the new mode's in ML_T while a leg whose
		# way needs more (ML_V: a trailing foot to bring 0.9 m forward to a goal carried on at her speed) took its own
		# longer time; the two states knew nothing of each other. Her hips rose 2.3 m/s and went on over a foot still
		# 0.4 m behind them, the hip-to-ankle line grew at 1.8 m/s until the leg was at its full length and the knee met
		# its stop (44 -> 26 deg in one tick). A leg is no longer than it is: the hips' move is planned with the legs'
		# planned moves and lasts as long as it must for her hips to stay within her legs' reach of her ankles all the way
		# (no longer: hips that waited for every leg, B18, crouched over a planted foot a whole second). Off the ground too,
		# done before the blend is. (stress --fault hipclock plants the hips' own ML_T)
		var cap_h: float = ML_TMAX if _ml_g == 1 else maxf(float(q.T), 0.9 * _ml_rem + float(q.t))
		while float(q.T) + 0.05 <= cap_h and _ml_overreach(q, dt): q.T = float(q.T) + 0.05
	var rem: float = float(q.T) - float(q.t)      # s left, a step ago
	q.t = float(q.t) + dt
	# the goal's own speed, eased (ML_VTAU): a goal that jumps is no speed
	var vg: Vector3 = (q.vg as Vector3).lerp((g - (q.g as Vector3)) / dt, 1.0 - exp(-dt / ML_VTAU)) if dt > 1e-5 else (q.vg as Vector3)
	if vg.length() > ML_VG_MAX: vg = vg * (ML_VG_MAX / vg.length())
	q.g = g; q.vg = vg
	if key != 0.0 and _ml_g == 0 and not mode_leg_drag_fault and _ml_prev.has(key) and _ml_prev.has(0.0) and float((_ml_prev[key].w as Vector3).y) < _ml_surf:
		# WATER HOLDS A LEG (merged round 2: B17 at 120 Hz, wading in: a thigh 436 deg/s in her hip 0.5 s after she floated
		# off, the knee 616). ROOT: off the ground her leg's move carried the speed it was drawn with into the water as a
		# leg in air keeps it: her right foot, mid-swing forward at 2.1 m/s when she lifted off, went on forward 0.2 s
		# while the kick's ankle it was going to was swinging back under her pitching hips, and had to turn and chase it
		# at 3.2 m/s (her hips against it) to arrive before the blend ended. A leg in water is braked by it (the water
		# stands still; her hips move through it): its speed through the water falls at ML_DRAG |u| u, a continuous force,
		# and the move goes on from the leg as the water left it. (Which tick she lifts off at decides where in its swing
		# the leg is: the 120 Hz run caught it at its fastest.)
		var flow: Vector3 = -(_ml_prev[0.0].vw as Vector3)     # the still water, seen from her hips
		var u: Vector3 = (q.v as Vector3) - flow
		q.v = (q.v as Vector3) - u * minf(1.0, ML_DRAG * u.length() * dt)
	var k := 0.0
	if rem > dt + 1e-6:
		# (far from the goal the part aims at where the goal is; its motion is matched as the part closes on it, all of it
		# from ML_VIN of the way: the walk pose's feet in its first tenths of a second after the water are a placer finding
		# its stance, 4 m/s back and forth under her, B18 22.8 s, and a leg sent after that swings past its plant)
		# (a leg: her hips' goal is carried at her own speed, which they have)
		if key != 0.0: vg *= smoothstep(0.0, ML_VIN, (float(q.t) - dt) / maxf(1e-3, float(q.T)))
		# a step ago, told from the goal as it moves now: e the part's place from it, ev its speed against it
		var e: Vector3 = (q.p as Vector3) - (g - vg * dt)
		var ev: Vector3 = (q.v as Vector3) - vg
		var ea: Vector3 = q.a
		# (r2 finish; B18 23.1-23.2 s at 120 Hz: the foot 4.2 m/s against her hips, a thigh 448 deg/s, 0.4 s after she
		# grounded) the time left was the plan's from the change's tick, whatever the goal did after: the placer's foot
		# took a step with 0.2 s left and the leg had to make it in that. The time left is what the way left needs at a
		# swinging leg's speed (ML_V): while it needs more, the end waits (to ML_TMAX on the ground, the blend's end off it)
		if key != 0.0:
			while float(q.T) + ML_WAIT <= float(q.Tmax) and _ml_peak(e, ev, rem) > ML_V:
				q.T = float(q.T) + ML_WAIT; rem += ML_WAIT
		var r2 := rem * rem
		var a5 := -(ea * r2 + ev * (6.0 * rem) + e * 12.0) / (2.0 * r2 * r2 * rem)
		var a4 := (ea * (3.0 * r2) + ev * (16.0 * rem) + e * 30.0) / (2.0 * r2 * r2)
		var a3 := -(ea * (3.0 * r2) + ev * (12.0 * rem) + e * 20.0) / (2.0 * r2 * rem)
		var h := dt
		var e1: Vector3 = ((((a5 * h + a4) * h + a3) * h + ea * 0.5) * h + ev) * h + e
		var ev1: Vector3 = (((a5 * (5.0 * h) + a4 * 4.0) * h + a3 * 3.0) * h + ea) * h + ev
		var ea1: Vector3 = ((a5 * (20.0 * h) + a4 * 12.0) * h + a3 * 6.0) * h + ea
		q.p = g + e1; q.v = vg + ev1; q.a = ea1
		var u := clampf(float(q.t) / float(q.T), 0.0, 1.0)
		k = 1.0 - u * u * u * (10.0 + u * (-15.0 + 6.0 * u))
	else:
		q.p = g; q.v = vg; q.a = Vector3.ZERO     # met: the mode's own
	q.tf = clampf(wd + float(q.w0) * k, 0.0, 1.0)
	_ml_w = q.tf
	return q.p

## the fastest a part moves (m/s, against its goal) on the smooth move that brings e0 (m apart, at ev0 m/s) to nothing in T
static func _ml_peak(e0: Vector3, ev0: Vector3, T: float) -> float:
	var r2 := T * T
	var a5 := -(ev0 * (6.0 * T) + e0 * 12.0) / (2.0 * r2 * r2 * T)
	var a4 := (ev0 * (16.0 * T) + e0 * 30.0) / (2.0 * r2 * r2)
	var a3 := -(ev0 * (12.0 * T) + e0 * 20.0) / (2.0 * r2 * T)
	var pk := 0.0
	for j in range(2, 10):
		var h := T * float(j) / 10.0
		pk = maxf(pk, ((((a5 * (5.0 * h) + a4 * 4.0) * h + a3 * 3.0) * h) * h + ev0).length())
	return pk

## where a part's planned move puts it tau from now (its state q as it stood a step ago, on the goal carried on at its speed)
static func _ml_at(q: Dictionary, tau: float) -> Vector3:
	var rem: float = maxf(1e-3, float(q.T) - float(q.t))
	var g: Vector3 = q.g; var vg: Vector3 = q.vg
	var e: Vector3 = (q.p as Vector3) - g; var ev: Vector3 = (q.v as Vector3) - vg; var ea: Vector3 = q.a
	var h := minf(tau, rem)
	var r2 := rem * rem
	var a5 := -(ea * r2 + ev * (6.0 * rem) + e * 12.0) / (2.0 * r2 * r2 * rem)
	var a4 := (ea * (3.0 * r2) + ev * (16.0 * rem) + e * 30.0) / (2.0 * r2 * r2)
	var a3 := -(ea * (3.0 * r2) + ev * (12.0 * rem) + e * 20.0) / (2.0 * r2 * rem)
	var eh: Vector3 = ((((a5 * h + a4) * h + a3) * h + ea * 0.5) * h + ev) * h + e
	return g + vg * tau + eh

## the hips' move as planned (q) takes them further from a grounded leg's planned ankle than the leg reaches
func _ml_overreach(q: Dictionary, _dt: float) -> bool:
	if _ml_g != 1: return _ml_overreach_air(q)
	var reach: float = (thigh_len + shin_len) * 0.97 + hip_half_w
	var rem: float = float(q.T) - float(q.t)
	for lk in [-1.0, 1.0]:
		if not _ml_st.has(lk): continue
		var ql: Dictionary = _ml_st[lk]
		for j in range(1, 9):
			var tau := rem * float(j) / 8.0
			if _ml_at(q, tau).distance_to(_ml_at(ql, tau)) > reach: return true
	return false

## off the ground a leg is told from her hip (its state is the ankle from it): the hips' own pace sets nothing there,
## but a leg still on its way when her hips are home is drawn from hips that have stopped: the hips go on as long as
## the legs do (the blend's end is the cap)
func _ml_overreach_air(q: Dictionary) -> bool:
	for lk in [-1.0, 1.0]:
		if _ml_st.has(lk) and float(_ml_st[lk].T) > float(q.T) + 1e-4: return true
	return false

## a leg or her hips are still on their way to the ground's own (the blend of the two poses goes on for them)
func _ml_busy() -> bool:
	if thalassa_exact or mode_pitch_fault or mode_entry_fault or mode_leg_time_fault or _ml_g != 1 or _ml_tp > 0.0: return false
	for k in _ml_st:
		if float(_ml_st[k].t) < float(_ml_st[k].T) - 1e-6: return true
	return false

## her pelvis this step (the trunk above it is carried with it), in the world: the walk pose's on the ground, the swim
## pose's in the water. In the world, so her hips keep the speed they have: the tick she grounds the motor's eye may
## stop dead (B17 21.8 s: swimming in at 3.4 m/s, the standing body is put 0.3 m into the sloping floor that tick and
## the slide takes the beach for a wall, adapters/godot/player_body.gd _set_swim_shape; the walk then starts from rest),
## and her hips, 0.5 m behind her eye as she swims, come in under it over ML_T, slowing as they come
func _ml_pelvis(sp: Dictionary, wp: Dictionary, grounded: bool, dt: float) -> Vector3:
	var g: Vector3 = (wp.pelvisPos if grounded else sp.pelvisPos) as Vector3
	var have := _ml_prev.has(0.0)
	var p0 := g; var v0 := Vector3.ZERO; var vg0 := Vector3.ZERO
	if have and (_ml_new or not _ml_st.has(0.0)):
		p0 = _ml_prev[0.0].w; v0 = _ml_prev[0.0].vw
		if not grounded and _ml_sw.has(0.0): vg0 = _ml_sw[0.0].v
	return _ml_go(0.0, g, p0, v0, vg0, have, 0.0, 0.0, dt)

## one leg's ankle goal (_ml_tgt) and its foot's share of the ground (x) this step: the placer's foot stands in the
## world; the kick's ankle is told from her hip.
## (Tried and dropped: the leg's state as a swing angle and a reach from the hip, so the ankle comes round under her
## and not straight through under her hip. The goal's reach, told from hips that are still rising, runs 0.3 -> 0.6 m in
## 0.15 s, and the leg followed it late: feet 0.4 m off the floor, the knee 810 deg/s, B17 22.17 s at 60 Hz.)
func _ml_leg(sd: float, hip: Vector3, l_s: Dictionary, l_w: Dictionary, grounded: bool, dt: float) -> Vector2:
	var g: Vector3 = (l_w.ik.eff as Vector3) if grounded else ((l_s.ik.eff as Vector3) - (l_s.ik.root as Vector3))
	var wd := 1.0 if grounded else 0.0
	var have := _ml_prev.has(sd)
	var p0 := g; var v0 := Vector3.ZERO; var vg0 := Vector3.ZERO
	if have and (_ml_new or not _ml_st.has(sd)):
		var pv: Dictionary = _ml_prev[sd]
		if grounded:
			p0 = pv.w; v0 = pv.vw
		else:
			p0 = pv.h; v0 = pv.vh
			if _ml_sw.has(sd): vg0 = _ml_sw[sd].v
	var r := _ml_go(sd, g, p0, v0, vg0, have, wd, float(_ml_prev[sd].tf) if have else wd, dt)
	_ml_tgt = r if grounded else hip + r
	return Vector2(_ml_w, 0.0)
# ---- (motion10 r2) mode legs (END)

## ikSolveWorldWalkWadePose
## Foothold search (see solve_walk_wade). Returns the landing spot (xz; y untouched).
func _foothold(from: Vector3, to: Vector3, fyaw: float, floor_here: float, get_floor, get_normal, _ray, hip_td = null, stance = null) -> Vector3:
	var ff := Vector3(-sin(fyaw), 0, -cos(fyaw))
	var fr := Vector3(cos(fyaw), 0, -sin(fyaw))
	var g_from: float = get_floor.call(from.x, from.z)
	if not is_finite(g_from) or absf(g_from - floor_here) > 0.36: g_from = floor_here
	var track := Vector3(to.x - from.x, 0, to.z - from.z)
	var dist := track.length()
	var dir := track / dist if dist > 1e-4 else Vector3.ZERO
	# nearest first: 0, back 3 cm, ahead 3 cm, ... (ahead at most 12 cm past the planner's spot, back to take-off)
	var offs := [0.0]
	for k in range(1, int(ceil(dist / 0.03)) + 1):
		offs.append(-minf(dist, k * 0.03))
		if k * 0.03 <= 0.12: offs.append(k * 0.03)
	var fits := func(o: float):
		var c2 = _tread_snap(to + dir * o, ff, get_floor, get_normal)
		if c2 != null and _foot_fits(c2, ff, fr, from, g_from, get_floor, get_normal, _ray) and _hip_serves(c2, hip_td, stance, floor_here, get_floor, ff):
			return c2
		return null
	for o in offs:
		var c2 = fits.call(o)
		if c2 == null: continue
		if o == 0.0: return c2
		# ROOT (the swing plan's "fade over a re-sampled 3 cm grid"; B15 pushing into a ramp she cannot climb, knee
		# jitter): the foothold is where the ground lets the foot stand, not a mark on a 3 cm ruler laid back from the
		# planner's spot. Taken from the ruler, it moved with the planner's spot and jumped back 3 cm each time that
		# spot had drifted a mark further (a sawtooth, 1 cm every few ticks under a foot stepping on the spot, which
		# the swing's path then had to carry and ease out, and the pelvis plan read). The edge of what fits lies
		# between this mark and the one before it, which did not fit: it is found there (to ~1 mm), so the foothold
		# stays at that edge however the planner's spot moves
		var o_bad: float = o - signf(o) * minf(0.03, absf(o))
		var o_ok: float = o
		for _i in 5:
			var om := (o_bad + o_ok) * 0.5
			var cm = fits.call(om)
			if cm != null:
				o_ok = om; c2 = cm
			else: o_bad = om
		return c2
	return Vector3(from.x, to.y, from.z)

## how short a leg folds, hip to ankle (the knee at its limit): the pelvis is no lower than this over a foot
func _leg_fold() -> float:
	return sqrt(thigh_len * thigh_len + shin_len * shin_len - 2.0 * thigh_len * shin_len * cos(deg_to_rad(180.0 - 132.0))) + 0.03

## ROOT (SUPPORT, stepping down: stance sole 21-24 mm under the tread or step x9 in the phase sweep, stance foot pulled
## 36 mm, B12 / B37 / B38): how low the hip comes over a PLANTED foot is not the knee's limit alone. The ankle bends up
## only so far (0.48 rad, the leg solver's own limit): over a flat foot the shank cannot lean further than that, so the
## knee cannot fold past ~55 deg with the hip over the ankle, and the hip is 0.60 m above it, not 0.31. To come lower
## the heel must rise: the foot rolls onto its ball, which lets the shank lean on, and lifts the ankle. The pelvis plan
## and the foothold check counted the bare knee limit (_leg_fold): the pelvis was brought down 5-12 cm past what the
## stance leg can fold to, the solver's ankle limit tipped the foot toe down into the tread and the sole lift threw the
## ankle up to its 14 cm cap (leg 0.18 m long: out of the solver's range, the foot let go).
## The lowest the hip can be above a planted foot's flat ankle spot, with the hip `x` m ahead of that spot along the
## foot's heading and the foot already rolled `phi0` (rad, heel up): the least over the roll the foot may take (to
## ROCKER_MAX) of the hip height at which the knee is within its limit and the shank within the ankle's
func _stance_fold(x: float, phi0: float) -> float:
	var lf: float = _leg_fold() - 0.03
	var best := INF
	var p0 := clampf(phi0, 0.0, FootPlacer.ROCKER_MAX)
	for i in 6:
		var phi := lerpf(p0, FootPlacer.ROCKER_MAX, float(i) / 5.0)
		var a := _pivot_off(-phi)
		var dx := x - a.x
		var lean := func(hv: float) -> float:
			var ln := clampf(Vector2(dx, hv).length(), lf, thigh_len + shin_len)
			return atan2(dx, hv) + acos(clampf((shin_len * shin_len + ln * ln - thigh_len * thigh_len) / (2.0 * shin_len * ln), -1.0, 1.0))
		var lo := sqrt(maxf(0.0025, lf * lf - dx * dx))
		var hi := thigh_len + shin_len
		if lean.call(lo) > STANCE_DORSI + phi:
			for _j in 10:
				var md := (lo + hi) * 0.5
				if lean.call(md) > STANCE_DORSI + phi: lo = md
				else: hi = md
			lo = hi
		best = minf(best, lo + a.y)
		if p0 >= FootPlacer.ROCKER_MAX: break
	return maxf(best, lf + 0.03)
const STANCE_DORSI := 0.48     # rad: the ankle's bend-up limit (shore_leg ank_dorsi)

## ROOT (stress B37, the first step down a flight of stairs): a foothold is one her hip can serve together with the
## foot she stands on. `hip_td` is where the placer has this leg's hip (xz) at touch-down, `stance` the other foot's
## spot (null: it is in the air). The pelvis is no lower over the higher of the two feet than that leg folds (the
## pelvis plan's hip_floor), and from there the other leg has to reach the lower foot. Without it the foothold nearest
## the stride's spot won, whatever its height: walking off the top of the stairs at 1.1 m/s that was the second tread
## down (34 cm below the foot she stood on, 28 cm ahead of her hip), the pelvis could not come down to it over the
## stance leg, and the foot hung in the air 10 cm over its landing until the stance foot was pulled off the ground too
func _hip_serves(spot: Vector3, hip_td, stance, floor_here: float, get_floor, ff := Vector3.ZERO) -> bool:
	if hip_td == null or stance == null: return true
	var g1: float = get_floor.call(spot.x, spot.z)
	var gs: float = get_floor.call(stance.x, stance.z)
	if not is_finite(g1) or not is_finite(gs) or absf(gs - floor_here) > 0.36: return true
	if g1 == gs: return true     # (one level: the stride's own reach rules, foot_placer)
	# the lower foot: how far its leg's hip can be above it, at that hip's distance (a stance foot behind her is up on
	# its ball: 7 cm, as the pelvis plan counts it)
	var low: Vector3 = spot if g1 < gs else stance
	var reach := (thigh_len + shin_len) * 0.985
	var d := Vector2(hip_td.x - low.x, hip_td.z - low.z).length()
	var rise := 0.0 if g1 < gs else 0.07
	# (and the higher foot: how low the hip comes over it, _stance_fold; the hips are a pelvis apart, so along the
	# landing foot's heading only)
	var high: Vector3 = stance if g1 < gs else spot
	return minf(g1, gs) + rise + sqrt(maxf(0.0, reach * reach - d * d)) >= maxf(g1, gs) + _stance_fold((Vector3(hip_td.x, 0, hip_td.z) - Vector3(high.x, 0, high.z)).dot(ff), 0.0)

## a footprint across a step edge moves onto the nearer tread; null when there is no ground
## ROOT (stress B37, turning round at the top of the stairs): the footprint is as wide as the sole. The edge was looked
## for along the foot's centre line only, and the foot moved along its own axis until that line was clear: a foot at
## an angle to the edge (she is turning) still had a heel or toe corner across it, the foothold check (_foot_fits,
## which tests the corners) refused it, and so it refused every spot along the track, each moved to the same line by
## this rule. With no foothold the foot stepped on the spot while her hip went on (B37 at 60 Hz, start + 0.63 m: 24
## candidates, none fit, the right foot 22 cm behind its hip at touch-down). The edge is looked for along the sole's
## two sides as well, and the foot moves until all three lines are clear
func _tread_snap(spot: Vector3, ff: Vector3, get_floor, get_normal):
	var fr := Vector3(-ff.z, 0, ff.x)
	var fwd_shift := 0.0
	var back_shift := 0.0
	# (a thick boot is nearly as long as a tread: its own length, and 1 cm off the edge)
	var ln := 0.18 if fd_sole == 0.0 else 0.18 + fd_heel + fd_toe
	var mg := 0.02 if fd_sole == 0.0 else 0.01
	for w in [0.0, foot_r, -foot_r]:
		var heel_p: Vector3 = spot - ff * (0.03 + fd_heel) + fr * w
		var toe_p: Vector3 = spot + ff * (0.15 + fd_toe) + fr * w
		var gh: float = get_floor.call(heel_p.x, heel_p.z)
		var gt: float = get_floor.call(toe_p.x, toe_p.z)
		if not (is_finite(gh) and is_finite(gt)):
			if w == 0.0: return null
			continue
		# what the heel's slope predicts at the toe; a step is a jump beyond that (a 15-30 deg ramp is not)
		var nh: Vector3 = get_normal.call(heel_p.x, heel_p.z) if get_normal != null else Vector3.UP
		var slope_k := -(nh.x * ff.x + nh.z * ff.z) / maxf(0.3, nh.y)
		if absf(gt - (gh + slope_k * ln)) <= 0.03: continue
		var a := 0.0
		var b := ln
		for _k in 6:     # find the edge along the foot
			var m := (a + b) * 0.5
			var pm := heel_p + ff * m
			if absf(get_floor.call(pm.x, pm.z) - (gh + slope_k * m)) < 0.02: a = m
			else: b = m
		fwd_shift = maxf(fwd_shift, b + mg)           # heel just past the edge
		back_shift = maxf(back_shift, ln - a + mg)   # toe just short of it
	if fwd_shift == 0.0: return spot
	return spot + ff * fwd_shift if fwd_shift <= back_shift else spot - ff * back_shift

## the whole footprint (heel, toe, both edges) stands on one walkable plane within a step of the take-off ground, and
## the swing from the take-off spot to it crosses no wall (anything taller than that step)
func _foot_fits(spot: Vector3, ff: Vector3, fr: Vector3, from: Vector3, g_from: float, get_floor, get_normal, _ray) -> bool:
	var gy: float = get_floor.call(spot.x, spot.z)
	if not is_finite(gy): return false
	var n: Vector3 = get_normal.call(spot.x, spot.z) if get_normal != null else Vector3.UP
	if n.y < 0.56: return false
	# a step is a jump in the ground beyond what the slope under the take-off foot carries on to (a long stride up a
	# 30 deg ramp rises 36 cm and is no step)
	var n0: Vector3 = get_normal.call(from.x, from.z) if get_normal != null else Vector3.UP
	if n0.y < 0.56: n0 = Vector3.UP
	var pred0 := g_from - (n0.x * (spot.x - from.x) + n0.z * (spot.z - from.z)) / n0.y
	if absf(gy - pred0) > 0.36 and absf(gy - g_from) > 0.36: return false
	# (the sole plate's four corners too: by its toe, heel and two edges alone, a foot turned across the stairs was
	# given a foothold with a heel corner 5 mm from the riser behind it, and the drawn sole was in it)
	# (and the heel 1 cm further back: the sole is 5 cm under the ankle, and with the toe down as the foot leaves the
	# ground it swings that far back)
	var bk := foot_bk; var fw := foot_fw     # (lever 3a: this foot's plate)
	var tips := [spot + ff * fw, spot - ff * bk, spot + ff * 0.07 + fr * foot_r, spot + ff * 0.07 - fr * foot_r,
		spot - ff * bk + fr * 0.03, spot - ff * bk - fr * 0.03, spot + ff * (0.16 + fd_toe) + fr * 0.03, spot + ff * (0.16 + fd_toe) - fr * 0.03]
	for q in tips:
		var gq: float = get_floor.call(q.x, q.z)
		var pred: float = gy - (n.x * (q.x - spot.x) + n.z * (q.z - spot.z)) / n.y
		if not is_finite(gq) or absf(gq - pred) > 0.03: return false
	if _ray != null:
		var y0 := maxf(g_from, gy) + 0.07
		var o := Vector3(from.x, y0, from.z)
		for q in tips:
			var hit: Dictionary = _ray.call(o, Vector3(q.x, y0, q.z))
			if not hit.is_empty() and absf(hit.normal.y) < 0.7: return false
	return true

static var hold_lead_held := true     # tests: false, a leg's hold reads the knee's share from the spot asked for (stress --fault holdlead)
const LEG_HOLD_EXT_MAX := 1.3     # rad: the furthest back the line from hip to ankle goes (heel at the seat)
## the knee's share of a leg's line: the angle (rad) between the thigh and the line from hip to ankle, for that line's length
static func _knee_lead(r: float, thigh: float, shin: float) -> float:
	var rr := clampf(r, absf(thigh - shin) + 0.02, thigh + shin)
	return acos(clampf((thigh * thigh + rr * rr - shin * shin) / (2.0 * thigh * rr), -1.0, 1.0))

## (SWING PLAN) the leg, for the swing plan: the spot nearest `p` where a leg from `hip` can hold its ankle. The same
## limits BM.leg solves with (preserveDown: the height is kept, the reach forward, back and sideways is cut to the hip's
## range), and where the leg is too short the ankle is held higher, over the same spot.
## `ext` (rad) is the hip-extension limit on the line from hip to ankle with the leg as it left the ground; `a0` the
## knee's share then (_knee_lead). The joint's limit is the THIGH's: a foot lifted behind her folds the knee, the line
## from hip to ankle swings back by the knee's share while the thigh stays where it was.
static func _leg_hold(hip: Vector3, p: Vector3, side: float, pf: Vector3, ext: float, a0: float, abd: float, thigh: float, shin: float, reach: float, add := deg_to_rad(ADD_SWING)) -> Vector3:
	var pr := Vector3.DOWN.cross(pf)
	var rel := p - hip
	var rd := maxf(-rel.y, 0.14)
	var rf := rel.dot(pf)
	var rl := rel.dot(pr) * side
	for _i in 2:
		var e := minf(LEG_HOLD_EXT_MAX, ext + maxf(0.0, _knee_lead(Vector3(rd, rf, rl).length(), thigh, shin) - a0))
		if hold_lead_held and rf < -rd * tan(e):
			# ROOT (drawn nightly 2, B6 zigzagging at a run, 0.83 s: the swinging ankle stood still for a tick, 15 mm
			# between ticks of 35 and 87, check_drawn 56-58 mm): the knee's share was read from the spot ASKED for, not
			# from where the leg holds the ankle. Asked for a spot behind her past the leg's length the knee's share is
			# none, so the line was held at the thigh's bare limit, 4-6 cm ahead of where a leg that short, its knee
			# folded, reaches back to; the tick the plan came inside the leg's length the share was all there at once
			# (0.17 rad, 10 cm of range) and the foot fell back onto its plan. The limit is the one the leg has where it
			# is held: the furthest back at which the line is within the thigh's limit and that spot's own knee share
			var f_no := rf; var f_ok := minf(0.0, -rd * tan(minf(LEG_HOLD_EXT_MAX, ext)))
			if f_ok > f_no:
				for _b in 12:
					var f_m := (f_no + f_ok) * 0.5
					if f_m < -rd * tan(minf(LEG_HOLD_EXT_MAX, ext + maxf(0.0, _knee_lead(Vector3(rd, f_m, rl).length(), thigh, shin) - a0))): f_no = f_m
					else: f_ok = f_m
			rf = f_ok
		else: rf = maxf(rf, -rd * tan(e))
		rf = minf(rf, rd * tan(68.0 * PI / 180.0))
		var sm := Vector2(rd, rf).length()
		rl = clampf(rl, -sm * tan(add), sm * tan(abd))
		var h2 := rf * rf + rl * rl
		if rd * rd + h2 > reach * reach:
			var hmax := reach * 0.86
			if h2 > hmax * hmax:
				var k := hmax / sqrt(h2)
				rf *= k; rl *= k; h2 = hmax * hmax
			rd = sqrt(reach * reach - h2)
	return hip + Vector3.DOWN * rd + pf * rf + pr * (rl * side)

## the ground a foot stands on at xz, or the body's ground when that is a wall, a drop or too steep to stand on
static func _foot_ground(get_floor, get_normal, p: Vector3, floor_here: float) -> float:
	var g: float = get_floor.call(p.x, p.z)
	if not is_finite(g) or absf(g - floor_here) > 0.36: return floor_here
	if get_normal != null and (get_normal.call(p.x, p.z) as Vector3).y < 0.56: return floor_here
	return g

## SUPPORT LINE (see solve_walk_wade): the line between the grounds her feet stand on. {a: anchor (xz, y its ground),
## d: unit xz along the line, k: slope (m of ground per m along), lo, hi: the lowest and highest ground on it}; empty
## when there is no line (both feet in the air, or standing together: the floor under her centre rules, as it did)
const GRADE_LEAN := 0.42       # rad of trunk lean per rad of the ground's angle, going up (people: 10-15 deg on a 30 deg climb)
const GRADE_LEAN_HL := 0.22    # s: its half-life
var grade_lean = BM.CritSpring1D.new(0.0)     # rad: the trunk's lean into the climb, from the hips
var grade_lean_gain := 1.0     # tests: 0 plants the upright trunk (stress --fault nolean)
const PUSH_MAX := 0.38      # rad: the most the foot left below rolls onto its ball to push her up a step
var push_off := true
var slope_gait := true         # tests: false plants the flat-ground-only walk (stress --fault flatslope)
var slope_tilt := true         # tests: false, the heel's rise as on level ground (stress --fault notilt)
var plane_k := 0.0             # the slope of the ground's plane under her along her pelvis' heading (0 without slope_gait)
var support_line := true       # tests: false plants the floor under her centre (stress --fault stairstep)
var _sup := {}
var _sup_w := 0.0     # how far the pelvis is on the support line (1 going up it, 0 level or going down)
const SUP_MIN_SPAN := 0.10     # m: feet (or a swing's two ends) nearer than this along the ground span no line
func _support_line(fl: Dictionary, fr: Dictionary, get_floor, get_normal, floor_here: float) -> Dictionary:
	if fl.stepping and fr.stepping: return {}
	var a: Vector3; var b: Vector3; var anchor: Vector3
	var ga: float; var gb: float
	if fl.stepping or fr.stepping:
		var sw: Dictionary = fl if fl.stepping else fr
		var st: Dictionary = fr if fl.stepping else fl
		a = sw.from; b = sw.to
		# (each ground is a step from the one before it on her way, not from the floor under her centre: the foot she
		# stands on from that floor, the ground the other left from the stance foot's, its landing from the ground it
		# left. Judged from the floor under her centre, a landing two treads over the foot's last tread, 34 cm, was
		# "more than a step" for the first third of every swing up a flight, 40 cm over the floor her centre was still
		# on: the line lay level through the stance foot's tread and the pelvis was sent 10 cm up it and back, a 25 mm
		# drop each step)
		var g_st := _foot_ground(get_floor, get_normal, st.pos, floor_here)
		ga = _foot_ground(get_floor, get_normal, a, g_st); gb = _foot_ground(get_floor, get_normal, b, ga)
		anchor = Vector3(st.pos.x, g_st, st.pos.z)
	else:
		a = fl.pos; b = fr.pos
		ga = _foot_ground(get_floor, get_normal, a, floor_here); gb = _foot_ground(get_floor, get_normal, b, floor_here)
		anchor = Vector3(a.x, ga, a.z)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var span := d.length()
	if span < SUP_MIN_SPAN: return {}
	# (off the line, to its side, the ground is the anchor's own plane: on a ramp walked across, or turned round on, the
	# line between her feet is not the way the ground falls, and her centre beside it is on other ground than the line's)
	var n: Vector3 = get_normal.call(anchor.x, anchor.z) if get_normal != null else Vector3.UP
	var grad := Vector2(-n.x / n.y, -n.z / n.y) if n.y >= 0.56 else Vector2.ZERO
	return {"a": anchor, "d": d / span, "k": (gb - ga) / span, "lo": minf(anchor.y, minf(ga, gb)), "hi": maxf(anchor.y, maxf(ga, gb)), "grad": grad}

## the support line's ground at (x, z); `g_there` (finite) widens its ends to the floor there (the look ahead: past
## her feet the line goes on as far as the ground does)
func _sup_at(sup: Dictionary, x: float, z: float, g_there: float) -> float:
	var a: Vector3 = sup.a
	var d: Vector2 = sup.d
	var lo: float = sup.lo; var hi: float = sup.hi
	if is_finite(g_there):
		lo = minf(lo, g_there); hi = maxf(hi, g_there)
	var along: float = (x - a.x) * d.x + (z - a.z) * d.y
	var grad: Vector2 = sup.grad
	var side: float = grad.x * (x - a.x) + grad.y * (z - a.z) - grad.dot(d) * along
	return clampf(a.y + float(sup.k) * along, lo, hi) + side

# ---- (people's walk, 25 Dec; Gary: "Just use high quality mocap or ready made animations first?") on land the girl is moved by recordings of a real
# person (people_walk.gd). ROOT of the stiff walk: her own is made of rules, and measured beside people (tools/mocap) her thigh never went behind her hip
# (-3 .. 35 deg, people -19 .. 25), her knee never straightened (17 deg at least, people 7), her hips did not turn: she walked sitting. The rules stay
# for what no recording shows: jumps, crouching, wading deep, stairs and broken ground; each side is drawn by its weight (PW_*).
const PeopleWalk := preload("res://core/m04_body/people_walk.gd")
var turn_to_way := true      # with the recorded walk: on her feet she turns to where she goes (off: she goes sideways and backwards by the old rule-made steps)
const PeopleJump := preload("res://core/m04_body/people_jump.gd")
var people_jump := true         # with the recorded walk: she jumps as recorded people do (AO_GIRL_JUMP=own: the old rule-made jump)
var people_sprint := true       # and sprints with recorded runs (AO_GIRL_SPRINT=0: the jog is her fastest)
const PW_SPRINT := 3.8             # m/s: the recorded sprints are 3.7 to 3.9 on her legs
var _pj = null
var pj_w := 0.0                    # the recorded jump's weight in the pose that is drawn
var pj_out := false
const PJ_IN := Vector2(0.12, 0.17); const PJ_OUT := 0.20; const PJ_RUN_ON := Vector2(0.12, 0.03)     # s: into it (from a stand, from a run), out of it, and from the landing until she runs on (out of a leap, out of a jump from a stand)
var people_walk := ""              # which recordings (assets/girl/walk/<name>), "" = none; set by body_lengths.gd for the girl
var _pw = null
var pw_mood := "both"             # calm | springy | both: calm, and springy for a while now and then
var pw_glad := 0.0                 # s she has walked freely since her mood last changed
var pw_happy := false
var pw_free := 0.0                 # s there has been room for it
const PW_CALM_S := 14.0; const PW_FIRST_S := 5.0; const PW_GLAD_S := 9.0      # s
var pw_w := 0.0                    # their weight in the walk that is drawn
const PW_IN_ON := 0.45         # s
const PW_IN := 0.25; const PW_OUT := 0.30     # s
const PW_STILL := 0.30             # s of standing still, both boots home, after which her own living stand takes over (over PW_REST s)
const PW_REST := 0.6
var pw_still := 0.0
var pw_ok := 0.0                   # s the ground has been without a step, and nothing has held her back
var pw_push := 0.0
var pw_back := false
var pw_t0 := 1.0
var pw_off := [Vector3.ZERO, Vector3.ZERO]; var pw_offv := [Vector3.ZERO, Vector3.ZERO]
var pw_own := []; var pw_goes := [Vector3.ZERO, Vector3.ZERO]      # where the rules' own boots are, and how they go (m/s)
const PW_BOOT_HL := 0.09      # s: a boot handed back in the air comes to the rules' own way
var pw_con := [true, true]      # which boots stood in the last tick
var pw_in_s := 0.25
var pw_top := 1.0
var pw_new := false; var pw_in := [Vector3.ZERO, Vector3.ZERO]      # what a boot was off the recording's in the tick she came to it
var pw_drawn := [Vector3.ZERO, Vector3.ZERO]
var pw_fin := []; var pw_fin1 := []      # her boots as drawn in the last tick and the one before
var pw_side := false
var pw_vel := Vector3.ZERO
var pw_steps := 0
var pw_td := [0, 0]                # how often a boot has come down
const PW_STEP := 0.055             # m: ground that rises or falls more than this in PW_APART is a step or too steep, and her own rules take her over it
const PW_APART := 0.13             # m

func _pw_ground(s, floor_y: float, get_floor) -> bool:
	## ground without a step in it (she comes to the recordings only where they last, also should she turn: on a landing between stairs, half a stride of them made her sit),
	## from a stride behind her to a stride ahead and a boot's width to each side (level, sloping or bending from one to the other)
	if get_floor == null: return false
	var v := Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y); var f := v.normalized() if v.length() > 0.2 else Vector2(-sin(s.yaw), -cos(s.yaw)); var r := Vector2(-f.y, f.x)
	var here: float = get_floor.call(s.pos.x, s.pos.z)
	if not is_finite(here) or absf(here - floor_y) > 0.25: return false
	for way in [f, -f, r, -r]:
		var was := here
		for i in ((7 if pw_w > 0.0 else 12) if way == f else ((3 if pw_w > 0.0 else 7) if way == -f else 2)):
			var y: float = get_floor.call(s.pos.x + way.x * PW_APART * (i + 1), s.pos.z + way.y * PW_APART * (i + 1))
			if not is_finite(y) or absf(y - was) > PW_STEP: return false
			was = y
	return true

## Is she in the mood for the springy walk, and is there room for it? On level open ground, walking steadily where she wants to go. Everything else (setting off,
## stopping, sharp turns, slopes, walls, steps, running) is the calm walk's: it holds more recordings of it
func _pw_mood(dt: float, s, at: Vector3, vel: Vector3, want: Vector3, get_floor, ray_) -> bool:
	var v := vel.length(); var free: bool = pw_mood != "calm" and pw_w >= 1.0 and pw_ok > 0.0 and v > 0.7 and v < PeopleWalk.WALK_RUN.x and want.length() < PeopleWalk.WALK_RUN.x and vel.distance_to(want) < 0.25 and absf(s.shore_yaw_rate) < 0.9 and s.wade_blend <= 0.0
	if free:
		var f := vel / v; var was := 0.0
		for i in range(-3, 9):      # level ground from a stride behind her to a stride and a half ahead, or the calm walk takes her over what is there
			var g: float = get_floor.call(at.x + f.x * 0.2 * i, at.z + f.z * 0.2 * i); free = free and is_finite(g) and (i == -3 or absf(g - was) < 0.025); was = g
		if free and ray_ != null: free = (ray_.call(at + Vector3(0, 0.35, 0), at + Vector3(0, 0.35, 0) + f * 1.6) as Dictionary).is_empty()
	pw_free = pw_free + dt if free else 0.0
	if free: pw_glad += dt
	if v < 0.1 and not pw_happy: pw_glad = minf(pw_glad, PW_CALM_S - PW_FIRST_S)
	if pw_glad > (PW_GLAD_S if pw_happy else PW_CALM_S): pw_happy = not pw_happy; pw_glad = 0.0
	return pw_free > 0.4 and (pw_happy or pw_mood == "springy")

func _people_walk(own: Dictionary, dt: float, s, get_floor, get_normal, ray_ = null) -> Dictionary:
	if people_walk == "" or thalassa_exact: return own
	if _pw == null: _pw = PeopleWalk.new(people_walk)
	var legs := [own.legL.ik.eff, own.legR.ik.eff]; pw_goes = [Vector3.ZERO, Vector3.ZERO] if pw_own.is_empty() or dt <= 0.0 else [((legs[0] as Vector3) - pw_own[0]) / dt, ((legs[1] as Vector3) - pw_own[1]) / dt]; pw_own = legs
	var at: Vector3 = own.footCenter
	var wade_to := 0.45 if pw_w >= 1.0 and not (bool(_pw.con[0]) and bool(_pw.con[1])) else 0.25      # (walking out into the water she hands over with both boots down, not in the middle of a step)
	var on: bool = bool(s.shore_grounded) and not s.shore_is_airborne and s.shore_jump_anticip < 0.01 and s.shore_crouch_blend < 0.05 and s.wade_blend < wade_to and not _mp_on 
	if pj_w > 0.0 and not pj_out: on = false      # (the recorded jump has her, and hands her back itself)
	var c: Dictionary = s.config; var vel := Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y); var want := Vector3(s.shore_desired_vel_xz.x, 0, s.shore_desired_vel_xz.y)
	# pushing against something that does not give way is her own too (hands on the wall, short steps on the spot)
	var held: bool = want.length() > 0.3 and vel.length() < 0.4 * want.length()
	pw_push = pw_push + dt if held else 0.0
	if want.length() > 0.3 and (pw_vel - vel).dot(want.normalized()) > 3.0 * dt and vel.normalized().dot(want.normalized()) > -0.2: pw_push = 1.0      # (stopped short while she wants on: something is in the way)
	pw_vel = vel
	# a wall close ahead: her own short steps take her up to it
	if on and ray_ != null and want.length() > 0.3:
		var go := (vel if vel.length() > 0.3 else want).normalized(); var from := at + Vector3(0, 0.35, 0)
		if not (ray_.call(from, from + go * (0.38 + 0.35 * vel.length())) as Dictionary).is_empty(): on = false
	# the recordings are for going forwards; side steps and backing up are her own (the recorded ones cross her thick boots)
	# (a quick turn is no side step: there the stick already asks for forwards and only her way lags behind)
	var ahead := -Vector3(sin(s.yaw), 0, cos(s.yaw)); var part := 0.95 if pw_side else 0.85
	pw_side = vel.length() > 0.2 and vel.dot(ahead) < part * vel.length() and (want.length() < 0.2 or want.dot(ahead) < part * want.length())
	if s.land_turn and not s.face_view: pw_side = false      # (she turns the way she goes: what is sideways is only the turn)
	if pw_side: on = false; pw_ok = -0.4      # (and not back to and fro while she circles)
	pw_ok = pw_ok + dt if on and pw_push < 0.35 and _pw_ground(s, at.y, get_floor) else minf(pw_ok, 0.0)
	if s.act != null and s.act.active(): on = false; pw_ok = -0.4      # (coming to a seat, sitting down and getting up are her own: she places her boots round the thing she sits on)
	on = pw_ok > (0.0 if pw_w > 0.0 else 0.2)
	# standing is her own: she breathes, looks about and turns on the spot by herself; the recordings carry what moves
	var still: bool = vel.length() < 0.05 and want.length() < 0.05
	pw_still = pw_still + dt if still and (pw_w <= 0.0 or _pw.at_home()) else 0.0
	var rest: bool = pw_still > PW_STILL or (still and pw_w <= 0.0)
	if pw_w <= 0.0 and (rest or not on): return own
	if pw_w <= 0.0: pw_in_s = lerpf(PW_IN, PW_IN_ON, smoothstep(0.3, 0.9, vel.length()))      # (from a stand the first step is theirs; already on her way she goes over to them more slowly)
	if pw_w <= 0.0: pw_new = true; pw_fin = [own.legL.finMat, own.legR.finMat]; _pw.reset(-1.0, pw_fin, pw_goes)
	elif on and not rest and pw_back and pw_w < 0.5 and pw_fin.size() == 2 and pw_fin1.size() == 2:
		# taken back while she was still going over to her own rules (at a wall, the stick let go): from her boots as they are drawn, going on as they went, not from where the recording left them
		pw_new = true
		var goes := [Vector3.ZERO, Vector3.ZERO]
		for i in 2: var f1: Transform3D = pw_fin[i]; goes[i] = (f1.origin - (pw_fin1[i] as Transform3D).origin) / maxf(dt, 1e-4); f1.origin += f1.origin - (pw_fin1[i] as Transform3D).origin; pw_fin[i] = f1
		_pw.reset(-1.0, pw_fin, goes)
	if on and not rest or pw_w >= 1.0: pw_top = pw_w      # (going back takes its time also when she had come only part of the way)
	pw_w = clampf(pw_w + (-dt * maxf(pw_top, 0.05) / (PW_OUT if pw_push < 0.35 else 0.12) if not on else (-dt * maxf(pw_top, 0.05) / PW_REST if rest else dt / pw_in_s)), 0.0, 1.0)
	var acc := float(c.get("land_accel", 6.5))
	var way: Array = PeopleWalk.way_turning(at, s.yaw, s.land_v, vel, want, s.shore_yaw_rate - s.land_rate, 0.135, acc, s.LAND_TURN_HL, s.LAND_TURN_MAX) if s.land_turn and not s.face_view else PeopleWalk.way_ahead(at, s.yaw, vel, want, s.shore_yaw_rate, 0.135, acc)
	_pw.springy = _pw_mood(dt, s, at, vel, want, get_floor, ray_)
	var o: Dictionary = _pw.step(dt, at, s.yaw, vel, way, want, {"thigh": thigh_len, "shin": shin_len}, get_floor, get_normal, ray_)
	if pw_w < 1.0: pw_steps = world_foot_placer.step_count
	if pw_w < 1.0: for i in 2: var f0 = world_foot_placer.feet["L" if i == 0 else "R"]; pw_td[i] = f0.td_n; pw_con[i] = not f0.stepping
	var rec := _pw_pose(own, o, dt)
	if pw_w >= 1.0: _pw_tell(at.y); pw_back = false; pw_drawn = [rec.legL.ik.eff, rec.legR.ik.eff]; pw_fin1 = pw_fin; pw_fin = [rec.legL.finMat, rec.legR.finMat]; return rec
	# coming to the recordings they already have her boots where they stand: the boots are theirs from the first tick, the body follows
	var t := smoothstep(0.0, 1.0, pw_w); var boots := _pw_take_up(own, rec, t, get_floor) if on and not rest else _pw_hand_back(own, get_floor, dt); var mix := blend_chain(own, rec, t, boots)
	if on and not rest: pw_back = false
	_pw_knees(mix, own, rec, t, boots.feet)
	pw_drawn = [mix.legL.ik.eff, mix.legR.ik.eff]; pw_fin1 = pw_fin; pw_fin = [mix.legL.finMat, mix.legR.finMat]
	for k in own: if not mix.has(k): mix[k] = own[k]
	return mix

## a boot in the air was held where her body's own height and lean let it be; the recorded body stands elsewhere: the difference dies away while the body comes over
func _pw_take_up(own: Dictionary, rec: Dictionary, t: float, get_floor) -> Dictionary:
	var o := {"feet": [], "feet_w": [1.0, 1.0]}
	for i in 2:
		var k := "legL" if i == 0 else "legR"; var a: Vector3 = rec[k].ik.eff
		if pw_new: pw_in[i] = ((pw_fin[i] as Transform3D).origin - a) / maxf(1.0 - t, 0.1)
		var off: Vector3 = pw_in[i]
		if _pw.con[i] and _pw.lock[i] != null and not pw_new:      # it has come down: it stands where it is drawn
			var here := Vector3(off.x, 0, off.z) * (1.0 - t); _pw.lock[i] = (_pw.lock[i] as Vector3) + here; a += here; off = Vector3(0, off.y, 0); pw_in[i] = off
		if _pw.con[i]: off.y = maxf(off.y, 0.0)
		o.feet.append(a + off * (1.0 - t) if _pw.con[i] else _pw_over(a + off * (1.0 - t), rec[k].finDir, get_floor))
	pw_new = false
	return o

## between two poses a knee swings round the line from hip to ankle by the shorter way in front of her, never through the back
## (2 Jan: to the boot where it was to be, and as straight as the recording has the leg: the blend stretches a leg less far, so each time she had come to a stand her boots rose 12 mm and her knees came forward 4 cm, in one tick)
func _pw_knees(mix: Dictionary, own: Dictionary, rec: Dictionary, t: float, boots: Array) -> void:
	for k in ["legL", "legR"]:
		var a := _knee_side(own[k].ik, (own.pelvisMat as Transform3D).basis); var b := _knee_side(rec[k].ik, (rec.pelvisMat as Transform3D).basis)
		var q := clampf(lerpf(a, b, t), -1.2, 1.2); var ik: Dictionary = mix[k].ik; var to: Vector3 = boots[0 if k == "legL" else 1]; var u: Vector3 = (to - ik.root).normalized(); var pz: Vector3 = (mix.pelvisMat as Transform3D).basis.z; var f := -pz; f = (f - u * f.dot(u)).normalized()
		var m := BM.two_bone(ik.root, to, (ik.root as Vector3) + f * cos(q) + u.cross(f) * sin(q) + u * 0.3, thigh_len, shin_len, 0.9995, PW_PUSH * smoothstep(0.35, 0.55, (to - ik.root).dot(pz) / maxf((to - ik.root).length(), 0.1)) * t, 150.0)
		mix[k].ik = m; mix[k].finMat = Transform3D((mix[k].finMat as Transform3D).basis, m.eff)

static func _knee_side(ik: Dictionary, pb: Basis) -> float:
	var u: Vector3 = ((ik.eff as Vector3) - ik.root).normalized(); var f := -pb.z; f = (f - u * f.dot(u)).normalized(); var b: Vector3 = (ik.mid as Vector3) - ik.root
	return atan2(b.dot(u.cross(f)), b.dot(f))

## a swinging boot over the ground under its ankle and its toes
func _pw_over(at: Vector3, toes: Vector3, get_floor) -> Vector3:
	if get_floor != null:
		for q in [at, at + toes * 0.12]:
			var g: float = get_floor.call(q.x, q.z)
			if is_finite(g) and g - at.y < 0.2: at.y = maxf(at.y, g + 0.058 + fd_ank)
	return at

## her own rules go on from where the boots were told to be; what the drawn boot was off from theirs in that tick dies away with the recordings' weight
## (2 Jan: and a boot in the air goes on as it went. Only its place was carried over, so one on its way stood still for a tick and then ran after the rules' own)
func _pw_hand_back(own: Dictionary, get_floor, dt: float) -> Dictionary:
	var o := {"feet": [], "feet_w": []}; var t := smoothstep(0.0, 1.0, pw_w)
	for i in 2:
		var a: Vector3 = own["leg" + ("L" if i == 0 else "R")].ik.eff
		if not pw_back:
			var went: Vector3 = ((lw_fin[i] as Vector3) - lw_fin1[i]).limit_length(8.0 * dt) if lw_fin.size() == 2 and lw_fin1.size() == 2 and world_foot_placer.feet["L" if i == 0 else "R"].stepping else Vector3.ZERO
			pw_off[i] = (pw_drawn[i] as Vector3) + went - a; pw_offv[i] = went / maxf(dt, 1e-4) - (pw_goes[i] as Vector3) if went != Vector3.ZERO else Vector3.ZERO; pw_t0 = maxf(t, 0.05)
		else: var x := PeopleWalk._decay(pw_off[i], pw_offv[i], PW_BOOT_HL, dt); pw_off[i] = x[0]; pw_offv[i] = x[1]
		var here: Vector3 = a + (pw_off[i] as Vector3) * smoothstep(0.0, 0.3, t / pw_t0)
		if world_foot_placer.feet["L" if i == 0 else "R"].stepping: here = _pw_over(here, own["leg" + ("L" if i == 0 else "R")].finDir, get_floor)      # (on its way between the two it goes over the edge of a tread, not through it)
		var f = world_foot_placer.feet["L" if i == 0 else "R"]
		if not f.stepping:      # it stands: where it is drawn, not a hand's width off and creeping back
			here.y = maxf(here.y, a.y); var by := Vector3(here.x - a.x, 0, here.z - a.z); f.planted += by; f.cur += by; pw_off[i] = Vector3(0, (pw_off[i] as Vector3).y, 0); pw_offv[i] = Vector3.ZERO
		o.feet.append(here); o.feet_w.append(minf(1.0, t / pw_t0))
	pw_back = true
	return o

## Her recorded jump over whatever else has her: from the button through the crouch, the flight and the landing until she stands or runs on
func _people_jump(base: Dictionary, dt: float, s, get_floor) -> Dictionary:
	if people_walk == "" or not people_jump or thalassa_exact: return base
	if _pj == null: _pj = PeopleJump.new("jumps")
	var vel := Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y); var want := Vector2(s.shore_desired_vel_xz.x, s.shore_desired_vel_xz.y).length()
	if s.shore_jump_queued and not s.shore_jump_pending_dive and s.wade_blend < 0.25 and _pj.phase != PeopleJump.READY and not (s.act != null and s.act.active()):
		var l = world_foot_placer.feet["L"]; var r = world_foot_placer.feet["R"]
		var stands := 0 if (not l.stepping and (r.stepping or float(l.down_t) < float(r.down_t))) or (l.stepping and r.stepping and float(l.t) > float(r.t)) else 1
		_pj.start(vel.length(), stands, [base.legL.finMat, base.legR.finMat]); pj_out = false; pj_w = minf(pj_w, 0.5)
	if _pj.phase == PeopleJump.NONE: return base
	var air: bool = s.shore_is_airborne
	if _pj.phase == PeopleJump.READY and air: _pj.phase = PeopleJump.AIR; _pj.v0 = maxf(s.shore_jump_vel_y, 0.5); _pj.falls = _pj.v0 / float(s.config.jump_gravity)
	elif _pj.phase == PeopleJump.AIR and not air: _pj.phase = PeopleJump.DOWN
	if not bool(s.shore_grounded) or s.shore_dive_arc_timer > 0.0 or s.wade_blend > 0.45: pj_out = true
	var at: Vector3 = base.footCenter; var off: float = maxf(s.shore_jump_offset + (float(s.shore_floor_y) - at.y if is_finite(s.shore_floor_y) else 0.0), 0.0) if air else 0.0
	var o: Dictionary = _pj.play(dt, at, off, s.shore_jump_vel_y, float(s.config.jump_gravity), s.shore_jump_anticip_timer if s.shore_jump_queued else 0.0, s.yaw, vel, {"thigh": thigh_len, "shin": shin_len}, get_floor)
	pj_w = clampf(pj_w + (-dt / PJ_OUT if pj_out else dt / (PJ_IN.y if _pj.run else PJ_IN.x)), 0.0, 1.0)
	var rec := _pw_pose(base, o, dt)
	if _pj.phase == PeopleJump.DOWN and not pj_out:
		_pw_tell(at.y, _pj)
		if (want > 0.3 or vel.length() > 0.8) and _pj.t_down >= (PJ_RUN_ON.x if _pj.run else PJ_RUN_ON.y) or _pj.over():
			pj_out = true
			if _pw_ground(s, at.y, get_floor) and s.shore_crouch_blend < 0.05:      # (the recorded walk takes her on, from the boots as they stand)
				_pw.take_over([rec.legL.finMat, rec.legR.finMat], _pj.last_, _pj.before, dt); pj_w = 0.0; _pj.phase = PeopleJump.NONE; pw_drawn = [rec.legL.ik.eff, rec.legR.ik.eff]; pw_w = 1.0; pw_top = 1.0; pw_ok = 1.0; pw_still = 0.0; pw_new = false; pw_back = false
				return rec
	if pj_w <= 0.0: _pj.phase = PeopleJump.NONE; return base
	if pj_w >= 1.0: return rec
	var t := smoothstep(0.0, 1.0, pj_w); var mix := blend_chain(base, rec, t); _pw_knees(mix, base, rec, t, [(base.legL.ik.eff as Vector3).lerp(rec.legL.ik.eff, t), (base.legR.ik.eff as Vector3).lerp(rec.legR.ik.eff, t)])
	for k in base: if not mix.has(k): mix[k] = base[k]
	return mix

func _pw_tell(ground_y: float, _pw = _pw) -> void:
	## while the recordings carry her, the rules' own feet are kept where her boots really are: taking over (a jump, a stair) they start from there,
	## and whoever asks the placer which foot stands (reflexes, sounds, tests) gets the drawn answer
	for i in 2:
		var f = world_foot_placer.feet["L" if i == 0 else "R"]; var a: Vector3 = _pw.ank[i]; var on: bool = _pw.con[i]; var here := Vector3(a.x, ground_y, a.z)
		var came: bool = on and not pw_con[i]; pw_con[i] = on; f.td_n = pw_td[i]      # (asked of the last tick's boot: the rules in between start steps of their own)
		if came: pw_steps += 1
		if came:      # a boot comes down: where, against where it was going
			pw_td[i] += 1; f.td_n = pw_td[i]; f.td_gap = float(_pw.up[i]); f.td_short = float(_pw.short[i])
		var fw: Vector3 = (_pw.boot[i] as Basis) * Vector3(0, 0, -1); var fy := atan2(-fw.x, -fw.z)
		if came: world_foot_placer.last_stepped = "L" if i == 0 else "R"
		if not on and not f.stepping: f.from = f.planted; f.from_yaw = f.yaw
		f.stepping = not on; f.cur = here; f.yaw = fy; f.off = Vector3.ZERO; f.down_t = _pw.down_t[i]; f.wait = 0.0; f.g0 = ground_y; f.g1 = float(_pw.gy[i]) if is_finite(_pw.gy[i]) else ground_y
		if on: f.planted = here; f.from = here; f.to = here; f.t = 1.0; f.to_yaw = fy; f.toe_pitch = 0.0; f.lean_prev = NAN     # (the rules' own heel clock does not run while the recordings do)
		else:
			var l: Vector3 = _pw.land[i]; f.to = Vector3(l.x, ground_y, l.z); f.to_raw = f.to; f.to_yaw = fy; f.dur = 0.36; f.t = clampf(1.0 - float(_pw.land_t[i]) / f.dur, 0.0, 0.85)
			# (no further on than the boot has come: taken up near its end with half the way to go, the swing would throw it there)
			var go := Vector2(f.to.x - f.from.x, f.to.z - f.from.z); var part := clampf(Vector2(here.x - f.from.x, here.z - f.from.z).dot(go) / maxf(go.length_squared(), 1e-4), 0.0, 1.0); f.t = minf(f.t, 0.5 - sin(asin(1.0 - 2.0 * part) / 3.0))
			f.sole = a.y - 0.052 - fd_ank; f.uh_last = f.t
	world_foot_placer.step_count = pw_steps
	world_foot_placer.gait_w = 0.0      # (the rules' own gait clock does not run meanwhile; it comes in again as from a stand)

var _pw_knee := [NAN, NAN]      # how far each knee points out of straight ahead, rad round the leg's line
const PW_KNEE_HL := 0.045      # s, half life
const PW_PUSH := 0.04          # share of a leg's length within which it comes to its end softly, pushing off

func _pw_pose(own: Dictionary, o: Dictionary, dt: float) -> Dictionary:
	## her bones as the recording has them, in the pose's own words. Where she looks stays her own (her gaze): the head keeps its turn, the neck goes with the chest
	var W: Dictionary = o.W; var X: Dictionary = o.X; var rb: Dictionary = _pw.d.rb; var p := own.duplicate(); var up := Vector3.UP
	var pb: Basis = W.pelvis; var cb: Basis = W.spine_03; var hips: Vector3 = X.pelvis
	p.pelvisPos = hips; p.pelvisMat = Transform3D(pb, hips)
	p.waistPos = hips + (W.spine_01 as Basis) * up * pelvis_waist_len
	p.chestPos = p.waistPos + (W.spine_02 as Basis) * up * waist_chest_len
	var own_c: Basis = (own.chestMat as Transform3D).basis; var br := own_c.get_scale(); p.chestMat = Transform3D(cb.scaled_local(br), p.chestPos)
	var ob := own_c.orthonormalized(); var turn := cb * ob.transposed()
	# (her neck stands half as far forward as the recorded grown-up's, who looks at the floor: she looks ahead)
	var nk: Vector3 = (own.neckPos as Vector3) - own.chestPos; p.neckPos = p.chestPos + (turn * nk).normalized().slerp(nk.normalized(), 0.85) * nk.length()
	p.headMat = Transform3D((own.headMat as Transform3D).basis, p.neckPos + ((own.headMat as Transform3D).origin - own.neckPos))
	if p.has("headMotion"): p.headMotion = (own.headMotion as Dictionary).duplicate(); p.headMotion.pos = p.headMat.origin
	for side in ["L", "R"]:
		var sd: String = "_l" if side == "L" else "_r"; var sg := -1.0 if side == "L" else 1.0
		var sh: Vector3 = p.chestPos + turn * ((own["shoulder" + side] as Vector3) - own.chestPos); p["shoulder" + side] = sh; p["clavicle" + side] = (p.chestPos as Vector3).lerp(sh, 0.45)
		var ub: Basis = (W["upperarm" + sd] as Basis) * (rb["upperarm" + sd] as Basis); var fb: Basis = (W["lowerarm" + sd] as Basis) * (rb["lowerarm" + sd] as Basis)
		var el := sh + ub.y.normalized() * upper_arm_len; var wr := el + fb.y.normalized() * forearm_len
		p["arm" + side] = BM.two_bone(sh, wr, el + ub.z.normalized() * 0.04, upper_arm_len, forearm_len, 0.995, 0.0, 150.0)
		p["hand" + side + "Mat"] = Transform3D(((W["hand" + sd] as Basis) * (rb["hand" + sd] as Basis)).orthonormalized(), p["arm" + side].eff)
		var hip: Vector3 = hips + pb.x * sg * hip_half_w; p["hip" + side] = hip
		var tb: Basis = W["thigh" + sd]; var an: Vector3 = o.ank[0 if side == "L" else 1]
		var kn: Vector3 = hip + tb * (rb["thigh" + sd] as Basis).y.normalized() * thigh_len
		# the knee bends to the side it bends to in the recording, carried over to the line from her hip to where her boot really stands
		var an0: Vector3 = kn + (W["calf" + sd] as Basis) * (rb["calf" + sd] as Basis).y.normalized() * shin_len
		var u0 := (an0 - hip).normalized(); var u1 := (an - hip).normalized(); var bend := kn - hip - tb.z * 0.05; bend -= u0 * bend.dot(u0)
		bend = (Quaternion(u0, u1) * bend).normalized(); var ahead := -pb.z; ahead = (ahead - u1 * ahead.dot(u1)).normalized()      # (a knee never bends back, whatever a short step asks)
		if bend.dot(ahead) < 0.4: bend = (bend + ahead * (0.4 - bend.dot(ahead)) * 1.5).normalized()
		# a nearly straight leg says little about where its knee points, and at a change of recording that swung 30 deg in a tick, thigh and shin rolling with it: it turns there softly
		var kn_i := 0 if side == "L" else 1; var kn_a := ahead.signed_angle_to(bend, u1)
		_pw_knee[kn_i] = kn_a if is_nan(_pw_knee[kn_i]) else lerp_angle(_pw_knee[kn_i], kn_a, 1.0 - exp(-0.69314718 * dt / PW_KNEE_HL)); bend = ahead.rotated(u1, _pw_knee[kn_i])
		# (pushing off behind her the leg never comes quite straight: from dead straight the knee flew open 30 deg in the tick the boot left)
		var behind := smoothstep(0.35, 0.55, (an - hip).dot(pb.z) / maxf((an - hip).length(), 0.1))
		var ik := BM.two_bone(hip, an, hip + bend + u1 * 0.3, thigh_len, shin_len, 0.9995, PW_PUSH * behind, 100.0)      # (her trouser legs are thick: further bent the calf stands in the thigh)
		var fb2: Basis = ((o.F[0 if side == "L" else 1] as Basis) * (rb["foot" + sd] as Basis)).orthonormalized()
		p["leg" + side] = {"ik": ik, "finMat": Transform3D(fb2, ik.eff), "finDir": fb2.y}
	p["peopleWalk"] = pw_w
	return p

func solve_walk_wade(dt: float, s, total_time: float, get_floor, get_normal, _query, sense = null, on_footstep = null, _ray = null, _solid = null) -> Dictionary:
	var sdt := clampf(dt, 0.0001, 0.05)
	var yaw: float = s.yaw
	var look_pitch := clampf(s.pitch, -1.12, 1.12)
	var wade_b := clampf(s.wade_blend, 0.0, 1.0)
	var floor_here: float
	var air_offset: float = s.shore_jump_offset
	if is_finite(s.shore_floor_y): floor_here = s.shore_floor_y
	elif get_floor != null: floor_here = get_floor.call(s.pos.x, s.pos.z)
	else: floor_here = s.pos.y - 1.24
	if not thalassa_exact and not is_finite(floor_here):
		floor_here = s.pos.y - 1.24     # FIX (stress BM): no ground under her at all (walked off the world's edge) made the whole pose NaN
	var air_rebase := 0.0
	if not thalassa_exact:
		# FIX (stress J5): follow the floor the way the motor's eye does (18/s, trailing by at most its step_lag), so
		# the pelvis climbs a ledge with the eye instead of snapping 30 cm in one tick
		var lag: float = s.config.get("step_lag", 0.04)
		var gf_prev := ground_follow
		# FIX (reflex B94, walking off a 1.6 m ledge): a floor more than 1 m from the smoothed ground snapped it there (meant
		# for a teleport); in the air that is a drop, and the snap skipped the re-base below: the pelvis fell 1.5 m in a tick
		var far_air: bool = not thalassa_exact and s.shore_is_airborne and not is_nan(ground_follow)
		if is_nan(ground_follow) or (absf(floor_here - ground_follow) > 1.0 and not far_air):
			ground_follow = floor_here; _ground_follow_v = 0.0
		else:
			# (drawn frames) ROOT of the pelvis' pop on a step (see m02 SHORE_EYE_W: B12, 45-48 mm in one tick): followed
			# first order, a step of the floor was a step of the ground's speed under her, 0.3 m x 18 /s. Critically damped,
			# as the motor's eye
			var gw: float = s.SHORE_EYE_W
			_ground_slope = s.slope_rate(_ground_slope, floor_here - _ground_floor_was, Vector2(s.vel.x, s.vel.z).length(), sdt) if (is_finite(_ground_floor_was) and not s.shore_is_airborne) else 0.0
			var gf: Vector2 = s.follow_crit(ground_follow, _ground_follow_v, floor_here + _ground_slope * (2.0 / gw - 1.0 / 18.0), gw, sdt)
			ground_follow = gf.x; _ground_follow_v = gf.y
			if not s.shore_is_airborne:
				ground_follow = clampf(ground_follow, floor_here - lag, floor_here + lag)
			elif not is_nan(gf_prev):
				# ROOT (stress B39, running off a ledge: the pelvis fell 12 cm in a tick against the eye): in the air the
				# smoothed ground under her still moves (towards the floor below the ledge) and her offset from it is
				# re-based to match, so ground + offset stays her height. The body's own height state is measured from
				# that ground too and has to move with it; left to catch up through its springs, it dropped with the ground
				air_rebase = gf_prev - ground_follow
		# airborne, the motor's jump offset is measured from the floor under her right now, which jumps at a ledge
		# edge; re-base it on the smoothed ground so ground + offset stays her continuous height
		if s.shore_is_airborne:
			air_offset = s.shore_jump_offset + (floor_here - ground_follow)
		_ground_floor_was = floor_here
		floor_here = ground_follow
	var ground := Vector3(s.pos.x, floor_here, s.pos.z)
	var fs_cb = null
	if on_footstep != null:
		var surf_y: float = s.config.surface_y
		fs_cb = func(ev: Dictionary) -> void:
			var wd: float = surf_y - ev.pos.y
			var e2 := ev.duplicate()
			e2.waterDepth = wd
			e2.material = "wade" if wd > 0.05 else "sand"
			on_footstep.call(e2)
	# FIX (stress J7): landing spots stay inside the leg's sideways reach (the clamp below is -0.048..0.22 from the hip)
	world_foot_placer.lat_reach = null if thalassa_exact else Vector3(hip_half_w, 0.03, 0.19)
	# (the pelvis hold's range below, pelv_yaw_off: the hip's rotation over a planted foot and the 0.08 rad it leaves the ankle)
	world_foot_placer.yaw_reach = null if thalassa_exact else Vector2(PELV_YAW_INT, PELV_YAW_EXT)
	world_foot_placer.pelvis_lag = 0.0 if thalassa_exact else pelv_yaw_off
	world_foot_placer.settle_idle = _posture_on()     # (posture) standing still the feet come home
	world_foot_placer.target_filter = null
	if thalassa_exact:
		world_foot_placer.forced = {"L": 0.0, "R": 0.0}
		world_foot_placer.ttl = {"L": INF, "R": INF}
	if not thalassa_exact and _ray != null and get_floor != null:
		# ROOT (stress B37/J6/J7): footholds are chosen on the real ground. Candidates run back from the planner's spot
		# along the foot's own track (take-off -> landing, never towards her centre: that pulled both feet onto the
		# centreline); the first one whose whole footprint lies on one walkable plane, within a step of the ground it
		# leaves from, with no wall between, wins. A footprint across a tread edge moves onto the nearer tread.
		var fh_floor := floor_here
		world_foot_placer.target_filter = func(from: Vector3, to: Vector3, fyaw: float, hip_td = null, stance = null) -> Vector3:
			return _foothold(from, to, fyaw, fh_floor, get_floor, get_normal, _ray, hip_td, stance)
	world_foot_placer.ground_at = null
	world_foot_placer.normal_at = null
	if not thalassa_exact and get_floor != null:
		# (SWING PLAN) the ground a foot can stand on, for the placer's swing (none where it is a wall: more than a step above the ground it is asked from, or too steep)
		world_foot_placer.ground_at = func(x: float, z: float, ref: float) -> float:
			var g: float = get_floor.call(x, z)
			if not is_finite(g) or g - ref > 0.36: return NAN
			if get_normal != null and (get_normal.call(x, z) as Vector3).y < 0.56: return NAN
			return g
		if get_normal != null:
			world_foot_placer.normal_at = func(x: float, z: float) -> Vector3:
				return get_normal.call(x, z)
	var loco: Dictionary = world_foot_placer.update(sdt, {
		"localPos": ground, "waterDepth": (s.shore_water_depth if not thalassa_exact else 0.0), "legsCarry": (s.ground_walk_blend if s.shore_grounded else 1.0), "legCap": (0.0 if thalassa_exact else float(s.shore_leg_cap)), "legK": (0.0 if thalassa_exact else float(s.shore_leg_k)), "velLocal": s.shore_vel_xz, "accelLocal": s.shore_accel_xz, "desiredVelLocal": s.shore_desired_vel_xz,
		"localYaw": yaw, "yawRate": s.shore_yaw_rate, "vesselId": "world_shore", "shipRoll": 0.0, "shipPitch": 0.0, "impactShake": 0.0,
		"isAirborne": s.shore_is_airborne, "jumpOffset": air_offset, "jumpVelY": s.shore_jump_vel_y,
		"jumpAnticipDip": s.shore_jump_anticip * 0.052, "jumpAnticip": s.shore_jump_anticip, "isDiveJump": s.shore_dive_arc_timer > 0.0,
		"justLanded": s.shore_just_landed, "landingImpact": s.shore_landing_impact, "crouchBlend": s.shore_crouch_blend,
		"brakingImpulse": s.shore_braking_impulse, "onFootstep": fs_cb, "jumpRebase": air_rebase})
	var gk0 = loco.get("gaitKey")
	gait_key_w = float(gk0.w) if gk0 != null else 0.0     # (motion hybrid lever 3)
	var up := Vector3.UP
	var w_fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var w_right := Vector3(cos(yaw), 0, -sin(yaw))
	var body_back := -w_fwd
	var rb: float = loco.runBlend
	var look_off := BM.wrap_pi(s.view_yaw() - yaw) if s.land_off != 0.0 else 0.0
	# her head goes with the view: standing as far as a neck turns, walking a little (people look where they walk), and not over her shoulder
	if look_off != 0.0: look_off = clampf(look_off, -1.0, 1.0) * lerpf(1.0, 0.4, smoothstep(0.1, 0.7, Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y).length())) * (1.0 - smoothstep(1.9, 2.7, absf(look_off)))
	var look_fwd := BM.fwd(yaw + look_off, look_pitch)
	var look_up := BM.nrm(w_right.cross(look_fwd))
	var des_spd: float = s.shore_desired_vel_xz.length()
	var walk_ctx := {
		"mode": "deck_walk", "headPos": Vector3(ground.x, ground.y + 1.32, ground.z), "bodyFwd": w_fwd, "bodyRight": w_right, "bodyUp": up,
		"visionFwd": look_fwd, "visionRight": w_right, "visionUp": look_up,
		"cameraFwd": sense.cameraFwd if (sense != null and sense.get("cameraFwd") != null) else look_fwd,
		"desiredLookDir": look_fwd, "speed": loco.speed, "desSpeed": des_spd, "yawRate": s.shore_yaw_rate,
		"isAirborne": s.shore_is_airborne, "jumpAnticip": s.shore_jump_anticip, "inCriticalTransition": s.shore_dive_arc_timer > 0.0,
		"objectiveFocus": {"label": "SHORE DIVE", "dir": look_fwd, "holdSec": 0.65} if s.shore_dive_arc_timer > 0.0 else null,
		"getFloorHeight": get_floor, "crouchBlend": s.shore_crouch_blend,
		"colliders": sense.get("colliders") if sense != null else null, "pois": sense.get("pois") if sense != null else null}
	var bo: Dictionary
	if thalassa_exact:
		bo = brain.update(sdt, walk_ctx)
	elif _brain_fresh:
		bo = brain_out     # stepped in the swim pose this rig step (see ROOT there)
	else:
		walk_ctx["checkLineOfSight"] = sense.get("checkLineOfSight") if sense != null else null
		walk_ctx["effort"] = clampf((float(loco.speed) - 0.2) / 3.0 + (0.25 if s.shore_is_airborne else 0.0), 0.0, 1.0)
		walk_ctx["cadenceHz"] = _breath_cadence(pw_steps if pw_w >= 1.0 else int(loco.stepCount), float(loco.speed), sdt); walk_ctx["cadenceLock"] = 1.0; walk_ctx["cadenceAhead"] = 0.5 if people_walk != "" else 0.0     # (breath clock)
		if _beats() and _br_cad > 0.0: walk_ctx["beat"] = {"turns": float(_br_steps) + minf(_br_step_age * _br_cad, 1.0), "hz": _br_cad, "at": 0.0, "w": 1.0}      # on land: as a foot comes down
		_moment(s, walk_ctx, w_right, w_fwd, sdt)
		bo = brain.update(sdt, walk_ctx)
		_brain_fresh = true
	brain_out = bo
	var pelv_yaw: float = yaw + loco.pelvisYaw
	if not thalassa_exact:
		# ROOT (stress monkey slips): a planted foot can't turn, and the hip rotates only int 0.20 / ext 0.48 rad over
		# it (plus a little ankle). Turning faster than the steps come, the leg solver twisted the planted foot on the
		# ground (ball moving 5-12 cm, ankle still). A body keeps the pelvis with the stance foot and lets the spine take
		# the turn: the pelvis yaw is held inside every planted foot's range and catches up once that foot lifts
		var off := lerpf(pelv_yaw_off, 0.0, BM.expk(FootPlacer.PELV_CATCH, sdt))
		if not s.shore_is_airborne:
			var lo := -INF; var hi := INF
			for sd in [-1.0, 1.0]:
				var fq: Dictionary = loco.footL if sd < 0.0 else loco.footR
				var fo: Dictionary = loco.footR if sd < 0.0 else loco.footL
				if fq.stepping or not fo.stepping: continue     # with both feet down the foot steps (rotation request)
				var d := BM.wrap_pi(pelv_yaw - fq.yaw)     # pelvis yaw from the foot; trn = side * d
				var r_lo := -PELV_YAW_EXT if sd < 0.0 else -PELV_YAW_INT
				var r_hi := PELV_YAW_INT if sd < 0.0 else PELV_YAW_EXT
				lo = maxf(lo, r_lo - d); hi = minf(hi, r_hi - d)
			var want := off
			if lo <= hi: want = clampf(off, lo, hi)
			elif is_finite(lo): want = (lo + hi) * 0.5
			# taken up at most 6 rad/s: the range keeps 0.08 rad of ankle twist in hand for it, and a hold that came on
			# in one tick (the other foot lifting) popped the knee (stress B35 at 120 Hz)
			off = move_toward(off, want, 6.0 * sdt)
		pelv_yaw_off = clampf(off, -0.7, 0.7)     # (the spine's own range: what the hold cannot take, the foot takes, below)
		pelv_yaw += pelv_yaw_off
		# ROOT (SUPPORT, B12 / B37 turning round at 3.5 rad/s: stance foot slid 3-8 cm): a planted foot is not a wall the
		# hip's rotation range is dragged against. Walking has no flight, so a stance foot stays down for the whole of the
		# other's swing (0.2-0.45 s: 0.7-1.6 rad of her turn); the hold above takes what the spine can, and past that
		# the pelvis went on round over a foot that could not turn: 1.17 rad from it against a hip range of 0.56, the
		# leg solver twisted the foot about its ankle and the planted pivot hold let go (heel and ball 45 mm in a tick).
		# A person spinning on a foot pivots it on its ball: the foot turns with
		# the pelvis from the end of the hip's range on, about the point that carries the weight, which stays where it is
		if not s.shore_is_airborne:
			for sd in [-1.0, 1.0]:
				var fq: Dictionary = loco.footL if sd < 0.0 else loco.footR
				if fq.stepping: continue
				var d := BM.wrap_pi(pelv_yaw - fq.yaw)
				var ex := d - clampf(d, -PELV_YAW_EXT if sd < 0.0 else -PELV_YAW_INT, PELV_YAW_INT if sd < 0.0 else PELV_YAW_EXT)
				if absf(ex) < 1e-5: continue
				var pfq: Variant = world_foot_placer.feet["L" if sd < 0.0 else "R"]
				# (about the ball whatever the foot's pitch: a stance that turned about its heel while the toe was still up
				# and about its ball after had moved both, 3 cm each, B35 / B37. A foot she spins on is on its ball)
				var c := 0.11 + fd_ball     # (ball ahead of the ankle: shore_leg ball_l)
				var y1 := BM.wrap_pi(float(fq.yaw) + ex)
				var np: Vector3 = pfq.planted + Vector3(-sin(fq.yaw), 0, -cos(fq.yaw)) * c - Vector3(-sin(y1), 0, -cos(y1)) * c
				# (and only where the ground lets the foot turn: its heel and toe swing round the ball, and at the foot of a
				# riser the heel swung 15 cm into the tread behind it, B37 going down. A foot that cannot turn there stays
				# and asks for its step, as it did)
				if get_floor != null:
					var g_b: float = get_floor.call(np.x, np.z)
					var f1 := Vector3(-sin(y1), 0, -cos(y1)); var r1 := Vector3(cos(y1), 0, -sin(y1))
					var n_b: Vector3 = get_normal.call(np.x, np.z) if get_normal != null else Vector3.UP
					if n_b.y < 0.56: n_b = Vector3.UP
					var free := is_finite(g_b)
					for e in [Vector2(-0.03, 0.03), Vector2(-0.03, -0.03), Vector2(-0.035, 0.0), Vector2(0.15, 0.03), Vector2(0.15, -0.03), Vector2(0.203, 0.0)]:     # (foot_placer _sole_need's heel and toe points)
						var dx_e: float = f1.x * e.x + r1.x * e.y
						var dz_e: float = f1.z * e.x + r1.z * e.y
						var g_e: float = get_floor.call(np.x + dx_e, np.z + dz_e)
						if not is_finite(g_e) or g_e - (g_b - (n_b.x * dx_e + n_b.z * dz_e) / maxf(0.3, n_b.y)) > 0.03: free = false     # (above the plane the foot stands on)
					if not free: continue
				pfq.planted = np; pfq.cur = np; pfq.yaw = y1
				fq.pos = np; fq.yaw = y1
	else:
		pelv_yaw_off = 0.0
	var pelv_fwd := Vector3(-sin(pelv_yaw), 0, -cos(pelv_yaw))
	var pelv_right_base := Vector3(cos(pelv_yaw), 0, -sin(pelv_yaw))
	var pelv_back := -pelv_fwd
	var total_proll := clampf(loco.pelvisRoll + bo.idleHipShift * 1.45, -0.095, 0.095)
	var pelv_right := BM.nrm(pelv_right_base * cos(total_proll) + up * sin(total_proll))
	var twist_yaw: float = yaw + loco.spineTwist + bo.get("torsoCuriosityYaw", 0.0)
	var chest_fwd := Vector3(-sin(twist_yaw), 0, -cos(twist_yaw))
	var chest_right_raw := Vector3(cos(twist_yaw), 0, -sin(twist_yaw))
	var chest_roll := clampf(-total_proll * 0.56 + loco.spineLeanLat * 0.24, -0.070, 0.070)
	var chest_right := BM.nrm(chest_right_raw * cos(chest_roll) + up * sin(chest_roll))
	var chest_back := -chest_fwd
	var look_spine := clampf(-look_pitch * 0.22, -0.20, 0.22)
	var wade_lean := wade_b * clampf(loco.speed / 1.4, 0.0, 1.0) * 0.075
	var lean: float = clampf(loco.spineLeanFwd + bo.anticipationLean + look_spine + wade_lean, -0.20, 0.36) + stand_lean_fault
	var b_cen: float = bo.get("breathCentered", 0.0)
	var b_amp: float = bo.get("breathAmp", 1.0)
	if b_amp == 0.0: b_amp = 1.0
	var hip_h: float = float(world_foot_placer.config.hipHeightStand) + loco.pelvisOffset.y + b_cen * 0.0045 * b_amp
	# (posture) standing still she stands taller on softer, straighter knees; eased out with her speed, a crouch or a jump
	var stand_w := 0.0
	if _posture_on():
		stand_w = (1.0 - smoothstep(0.05, 0.45, float(loco.speed))) * (1.0 - clampf(s.shore_crouch_blend, 0.0, 1.0)) * (1.0 - clampf(float(loco.jump.airBlend), 0.0, 1.0))
		hip_h += NEUTRAL.stand_rise * stand_w
	var hip_lat: float = loco.pelvisOffset.x + bo.idleHipShift
	if not thalassa_exact and get_floor != null:
		# ROOT (stress B37 stairs): the legs carry the pelvis. Its ground is the floor under her centre only while that
		# lies between the grounds her feet stand on (a swinging foot counts from its take-off ground towards its
		# landing ground as it travels). On smooth ground that is the floor itself; on stairs the body rises and sinks
		# with the steps, not as her centre crosses each riser.
		var tgt_dg := 0.0
		_sup = {}
		if not s.shore_is_airborne:
			var lo := INF
			var hi := -INF
			for fst3 in [loco.footL, loco.footR]:
				var gf := _foot_ground(get_floor, get_normal, fst3.pos, floor_here)
				if fst3.stepping:
					var g0 := _foot_ground(get_floor, get_normal, fst3.from, floor_here)
					var g1 := _foot_ground(get_floor, get_normal, fst3.to, floor_here)
					gf = lerpf(g0, g1, smoothstep(0.0, 1.0, fst3.t))
				lo = minf(lo, gf); hi = maxf(hi, gf)
			tgt_dg = clampf(floor_here, lo, hi) - floor_here
			if support_line:
				# SUPPORT LINE (motion 10 r1, critique r0 F3: "continuous pelvis rise"). ROOT of the pelvis going up a flight
				# in bursts (1.2-1.8 m/s for 0.15 s as her centre crossed each riser, then still: the pause on every tread):
				# between her feet's grounds the pelvis took the floor under her CENTRE, and on a flight that floor is a
				# stair function. Her legs carry the pelvis on the line between the grounds they stand on: the ground of the
				# foot she stands on, and from there along the line to the other foot's (a swinging foot: the line from the
				# ground it left to the ground it lands on, which on a flight is the same line). On level ground and on a
				# ramp that line is the floor itself; on a flight it is the flight's slope, so the pelvis rises with her
				# travel, not with the risers
				_sup = _support_line(loco.footL, loco.footR, get_floor, get_normal, floor_here)
				# (the line is how her legs carry her UP: the stance leg extends and the pelvis rises along it. Going down
				# the pelvis stays over the leg she stands on until the other foot has the lower ground (the rule above):
				# brought down the line with a foot still on its way off a 30 cm step, the stance leg was folded under
				# her and its sole pushed 2 cm into the step, B12/B38 at 30 Hz)
				_sup_w = 0.0
				if not _sup.is_empty():
					var vh := Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y)
					if vh.length() > 0.05: _sup_w = smoothstep(0.02, 0.10, float(_sup.k) * (_sup.d as Vector2).dot(vh.normalized()))
					tgt_dg = lerpf(tgt_dg, _sup_at(_sup, s.pos.x, s.pos.z, NAN) - floor_here, _sup_w)
		support_dg = lerpf(support_dg, tgt_dg, BM.expk(14.0, sdt))
		hip_h += support_dg
	if not thalassa_exact and get_floor != null:
		# FIX (stress B37 stairs): the pelvis yields to a planted foot it would otherwise lift off the ground. The eye
		# climbs a stair as soon as her centre crosses the riser, and the trailing leg, still on the step below, was
		# stretched past its length: the foot floated up and dragged. A foot behind her gets up to 7 cm for its heel
		# rising (the toe pivot), so ordinary walking is unchanged.
		var need := 0.0
		var need_fall := 0.0    # (a swinging leg's reach foreseen: see swing_fall)
		var need_low := 0.0     # (STEP DOWN) how far she has lowered herself on the leg she stands on, by the swing's clock
		var swing_now := {}     # each swinging foot's sole as its plan has it this tick
		# (only while her legs stand on ground: off a ledge into the water, not airborne and not grounded either, the walk
		# pose fades to the swim and its feet were set on the floor 1.7 m under her eye; the pelvis was brought down to
		# reach them at once, 0.17 m against the eye in three ticks, monkey seed 2001. There her legs carry nothing)
		if not s.shore_is_airborne and s.shore_grounded:
			for k2 in ["L", "R"]:
				if (loco.footL if k2 == "L" else loco.footR).stepping: swing_now[k2] = world_foot_placer.swing_preview(k2, sdt)
			var reach := (thigh_len + shin_len) * lerpf(0.985, NEUTRAL.knee_reach, stand_w)     # (posture)
			for side in [-1.0, 1.0]:
				var fst2: Dictionary = loco.footL if side < 0 else loco.footR
				# PELVIS PLAN (critique round 4, root 2: "the pelvis follows last tick's swing sole while the sole is limited
				# by this tick's hip", a one-tick chase). A planted foot holds the pelvis where its leg reaches its ankle,
				# this tick. A swinging foot holds it where its leg reaches the sole its plan has THIS tick (foot_placer
				# swing_preview: the plan as far as it does not need the hip), so the pelvis comes down with the foot, not a
				# tick behind it, all the way to its landing, and the same rule holds it the tick after as a planted foot.
				# (Not ahead of the foot by the swing's clock, for the landing and the hip foreseen there: stepping off a
				# 30 cm step the pelvis was 29 cm down while the foot was still over the step's top, held there by the
				# edge it had to clear, and the stance leg folded under it went through the step, B38)
				var hip2: Vector3 = ground + up * hip_h + w_right * (side * hip_half_w + hip_lat)
				var fp2: Vector3 = fst2.pos
				var g2: float
				var a_up := 0.0
				if fst2.stepping:
					fp2 = swing_now["L" if side < 0 else "R"]
					g2 = fp2.y
					# ROOT (B93 at 120 Hz: the pelvis fell 6.3 cm in the tick the trailing foot lifted): the ankle of a foot
					# that has just left the ground is where it was the tick before, up and forward on its rolled foot, and
					# comes down to its sole plan as the foot unrolls: where the foot's pitch puts it, by the rule the planted
					# foot below is held by (the pitch is one curve through lift-off, foot_placer toe0). Planted, the pelvis
					# was held for the rolled ankle; the tick it lifted, for a flat foot's, 6 cm lower and 8 cm further back
					var po_s: Vector2 = _pivot_off(_drawn_pitch(float(fst2.toePitch), rb))
					a_up = po_s.y
					fp2 += Vector3(-sin(fst2.yaw), 0, -cos(fst2.yaw)) * po_s.x
				else:
					g2 = get_floor.call(fp2.x, fp2.z)
					if not is_finite(g2) or absf(g2 - floor_here) > 0.36: continue
					# ROOT (stress J74, a planted foot floating 1-2 cm with the other in the air): the ankle the leg has to
					# reach is where the planted foot's pitch puts it (_pivot_off: up and forward about the ball heel up,
					# about the heel toe up), this tick's. It was given a flat 7 cm of heel rise for any foot 20 cm behind
					# her, rolled or not: a flat foot behind her was out of the leg's length by up to that and was lifted
					var po2: Vector2 = _pivot_off(_drawn_pitch(float(fst2.toePitch), rb))
					a_up = po2.y
					fp2 += Vector3(-sin(fst2.yaw), 0, -cos(fst2.yaw)) * po2.x
				var horiz := Vector2(hip2.x - fp2.x, hip2.z - fp2.z).length()
				# PUSH OFF UP A STEP (motion 10 r1; known open: "the stair pelvis yield is taken at once"). Going up, the
				# foot left on the lower ground is under a hip that climbs away from it: a person comes up on the ball of
				# that foot (the ankle pushes her up the riser), and the leg holds. Hers stayed flat, so the pelvis rode
				# the top of that leg's arc and was yielded down along it every double support (18 mm down while the
				# ground under her rose 55). The roll its leg lacks is asked of the placer (push_pk), which draws it and
				# with it this ankle's own rise (a_up above) the next tick
				# (a push up the step she is walking up: not while she turns on that foot. Turning round at the top of a
				# 15 deg ramp at 120 Hz the foot she pivoted on was rolled 34 deg for the hip leaving it sideways, and slid
				# 33 mm; and no further than people's ankles push on stairs, PUSH_MAX)
				var pk_k := "L" if side < 0 else "R"
				var push := 0.0
				if push_off and not fst2.stepping and horiz < reach:
					var oth_f: Dictionary = loco.footR if side < 0 else loco.footL
					var g_o: float = float(world_foot_placer.feet["R" if side < 0 else "L"].g1) if oth_f.stepping else get_floor.call(oth_f.pos.x, oth_f.pos.z)
					var behind: float = Vector2(hip2.x - fp2.x, hip2.z - fp2.z).dot(Vector2(pelv_fwd.x, pelv_fwd.z))
					if is_finite(g_o) and behind > 0.0:
						var lack: float = a_up + hip2.y - (g2 + 0.052 + fd_ank + a_up + sqrt(reach * reach - horiz * horiz))
						push = asin(clampf(lack / (0.11 + fd_ball), 0.0, sin(PUSH_MAX))) * smoothstep(0.03, 0.08, g_o - g2) * smoothstep(0.15, 0.40, Vector2(pelv_fwd.x, pelv_fwd.z).dot(s.shore_vel_xz)) * (1.0 - smoothstep(0.6, 1.6, absf(float(s.shore_yaw_rate))))
				world_foot_placer.push_pk[pk_k] = push
				if step_lower and fst2.stepping:
					var fpl: FootPlacer.Foot = world_foot_placer.feet[pk_k]
					var drop_w := 0.0
					if float(fpl.g0) - float(fpl.g1) > STEP_LOWER_MIN.x and is_finite(fpl.g1):
						# (a step down is a RISER on the swing's way: ground that drops faster than any ground she walks. Down
						# a slope, and over its crest, the sole's plan has no edge to wait behind and comes down with the ground)
						var way_l := Vector2(fpl.to.x - fpl.from.x, fpl.to.z - fpl.from.z)
						var n_w := int(ceil(way_l.length() / 0.03))
						var g_w: float = fpl.g0
						var ris := 0.0
						for k_w in range(1, n_w + 1):
							var g_k: float = get_floor.call(fpl.from.x + way_l.x * float(k_w) / float(n_w), fpl.from.z + way_l.y * float(k_w) / float(n_w))
							if not is_finite(g_k): continue
							ris = maxf(ris, g_w - g_k - HOLD_SLOPE_MAX * way_l.length() / float(n_w))
							g_w = g_k
						drop_w = smoothstep(0.0, STEP_LOWER_MIN.y - STEP_LOWER_MIN.x, ris)
					if drop_w > 0.0:
						var rem_l: float = maxf(0.0, (1.0 - fpl.t) * fpl.dur)
						var hz_l := Vector2(hip2.x + s.shore_vel_xz.x * rem_l - fpl.to.x, hip2.z + s.shore_vel_xz.y * rem_l - fpl.to.z).length()
						if hz_l < reach:
							var land_y: float = float(fpl.g1) + 0.052 + fd_ank + sqrt(reach * reach - hz_l * hz_l)
							# (down a slope the ground under her takes her hips down by itself on the way to the landing: only
							# what is left over is hers to lower)
							var n_l: Vector3 = get_normal.call(s.pos.x, s.pos.z) if get_normal != null else Vector3.UP
							var fall_l: float = (n_l.x * s.shore_vel_xz.x + n_l.z * s.shore_vel_xz.y) * rem_l / maxf(0.3, n_l.y)
							need_low = maxf(need_low, (hip2.y - maxf(0.0, fall_l) - land_y) * drop_w * smoothstep(STEP_LOWER_T.x, STEP_LOWER_T.y, fpl.t))
				if swing_fall and fst2.stepping:
					# A SWINGING LEG'S REACH IS FORESEEN (drawn nightly 2: the measured body's B34 walking down the shore,
					# 3.50 s, her pelvis down 46, 38, 20 mm a tick and both knees 53-73; the odd body's B19 / B34 on the level
					# ground before it, 2.77 s, 30 and 16 mm). ROOT: where the walk has no vault (foot_placer: the vault is the
					# level walk's; a crease a stride and a half ahead, or ground going down, and the step is the flat-footed
					# one) the pelvis stood at its height until the swinging foot, thrown out ahead of her at 7 m/s, ran out
					# of leg: then this reach safety took it down AT ONCE, as fast as the foot went out: 2.4 m/s from
					# nothing in one tick, 170 m/s2. A body comes down no faster than it falls: her legs can let her down,
					# they cannot pull her down. The swing's plan says where the foot will be over the rest of its way
					# (swing_ahead) and her travel where her hip will be: what the leg will lack then, her hips must already
					# be on their way down for now. So the pelvis is let down from when the reach is foreseen, no harder
					# than a fall, and is there, at rest, when the foot is out.
					# (the share of the step the vault does not plan: on level walking ground the vault is that plan)
					var fpa: FootPlacer.Foot = world_foot_placer.feet[pk_k]
					# (a step's level is taken at its lift-off and can be handed over with the foot in the air: the share is
					# eased per foot, never switched, as the hip's hold is, ext_hold)
					var v_a := Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y)
					# (the vault's own weight, foot_placer: a level walk's, from 0.30-0.60 m/s on. A step on the spot has none)
					var vw_a: float = clampf(float(fpa.lvl), 0.0, 1.0) * smoothstep(0.30, 0.60, v_a.length()) * (1.0 - clampf(rb * 2.0, 0.0, 1.0))
					swing_fall_w[pk_k] = move_toward(float(swing_fall_w[pk_k]), (1.0 - vw_a) * (1.0 - clampf(float(loco.get("runGait", 0.0)), 0.0, 1.0)), SWING_FALL_W_RATE * sdt)
					var w_a: float = swing_fall_w[pk_k]
					# (ground she walks: a riser on the swing's way, up or down, is a step, and a step has its own plan, the
					# lowering above and the support line: ground that changes faster than any ground she walks)
					if w_a > 0.0:
						var way_a := Vector2(fpa.to.x - fpa.from.x, fpa.to.z - fpa.from.z)
						var n_wa := int(ceil(way_a.length() / 0.03))
						var g_wa: float = fpa.g0
						var ris_a := 0.0
						for k_wa in range(1, n_wa + 1):
							var g_ka: float = get_floor.call(fpa.from.x + way_a.x * float(k_wa) / float(n_wa), fpa.from.z + way_a.y * float(k_wa) / float(n_wa))
							if not is_finite(g_ka): ris_a = 1.0; break
							ris_a = maxf(ris_a, absf(g_wa - g_ka) - HOLD_SLOPE_MAX * way_a.length() / float(n_wa))
							g_wa = g_ka
						w_a *= 1.0 - smoothstep(0.0, SWING_FALL_RISER, ris_a)
					var rem_a: float = minf(maxf(0.0, (1.0 - fpa.t) * fpa.dur), SWING_FALL_AHEAD)
					if w_a > 0.0 and rem_a > sdt:
						# (on a slope she walks, the ground under her takes her hips with it on the way, up or down)
						var n_a: Vector3 = get_normal.call(s.pos.x, s.pos.z) if get_normal != null else Vector3.UP
						if n_a.y < 0.56: n_a = Vector3.UP
						var k_a: float = -(n_a.x * v_a.x + n_a.z * v_a.y) / n_a.y
						for i_a in range(1, SWING_FALL_N + 1):
							var tau_a: float = rem_a * float(i_a) / float(SWING_FALL_N)
							var p_a: Vector3 = world_foot_placer.swing_ahead(pk_k, tau_a)
							var d_a := Vector2(p_a.x - hip2.x - v_a.x * tau_a, p_a.z - hip2.z - v_a.y * tau_a)
							# (the leg thrown out ahead of her: a foot her hip has left behind by then is the trailing leg's,
							# held by its roll and its knee. Pushing into a 60 deg ramp her feet step on the spot under a hip
							# foreseen 25 cm on, B15)
							if v_a.length() > 0.2 and d_a.dot(v_a) <= 0.0: continue
							var hz_a := d_a.length()
							if hz_a >= reach: continue
							var lack_a: float = hip2.y + k_a * tau_a - (p_a.y + 0.052 + fd_ank + a_up + sqrt(reach * reach - hz_a * hz_a))
							if lack_a <= 0.0: continue
							# (down from rest and caught again: a fall and its catch, cos^2, whose hardest part is a free fall;
							# so a longer way down is begun sooner, pi sqrt(lack / 2 g) before the leg needs it)
							var c_a: float = cos(0.5 * PI * clampf(tau_a / (PI * sqrt(lack_a / (2.0 * SWING_FALL_G))), 0.0, 1.0))
							need_fall = maxf(need_fall, lack_a * c_a * c_a * w_a)
				if horiz >= reach: continue
				var max_y := g2 + 0.052 + fd_ank + a_up + sqrt(reach * reach - horiz * horiz)
				need = maxf(need, hip2.y - max_y)
		# (and what is foreseen is itself a plan that changes: a swing re-timed for the foot she stands on lands a
		# sixth of a second sooner than it was begun for, and the whole way down it will ask was due at once, 30 mm in
		# the tick, B14 down the 15 deg ramp at 8.00 s. The way down that is begun for a foreseen reach gains speed no
		# faster than a fall, whatever the plan does; what that leaves short is the reach safety's, as it was)
		if not s.shore_is_airborne and s.shore_grounded and swing_fall:
			if need_fall > _fall_y + _fall_v * sdt and not fall_give_eased: _fall_v = minf(_fall_v + SWING_FALL_G * sdt, (need_fall - _fall_y) / sdt)
			elif need_fall > _fall_y and fall_give_eased: _fall_v = _fall_go(need_fall, sdt)
			elif not fall_give_eased: _fall_v = maxf(0.0, (need_fall - _fall_y) / sdt)
			else: _fall_v = _fall_give(need_fall, sdt)
			_fall_y = minf(need_fall, _fall_y + _fall_v * sdt) if _fall_v >= 0.0 else maxf(need_fall, _fall_y + _fall_v * sdt)
		elif fall_give_eased and swing_fall and _fall_y > 0.0:
			_fall_v = _fall_give(0.0, sdt); _fall_y = maxf(0.0, _fall_y + _fall_v * sdt)
		else:
			_fall_y = 0.0; _fall_v = 0.0
		need = maxf(need, _fall_y)
		need = maxf(need, need_low)
		need = maxf(need, 0.0)
		# (SWING PLAN) and the pelvis is held up by her legs: it is no lower than either leg folds (knee at its limit).
		# Asked down 25 cm for a foot on its way two treads down, the hip was 32 cm over the tread the other foot stood on
		# and that leg pushed its foot into the tread; the swinging foot waits for the body to come down instead (it
		# lands when its leg reaches). The same where the stride's own drop (the placer's, made for level ground) has
		# the hip too low over a foot on a higher tread: turning round at the top of the stairs the hip was 24 cm over
		# that ankle and the sole 3 cm in the tread
		var hip_floor := -INF
		if not s.shore_is_airborne and s.shore_grounded:     # (as the need above: legs on ground only)
			var fold: float = _leg_fold()
			for fst4 in [loco.footL, loco.footR]:
				var g4: float = fst4.pos.y
				if fst4.stepping: g4 = swing_now["L" if fst4 == loco.footL else "R"].y     # (a swinging foot: where its plan has it)
				else:
					g4 = get_floor.call(fst4.pos.x, fst4.pos.z)
					if not is_finite(g4) or absf(g4 - floor_here) > 0.36: continue
					# (the ankle of a planted foot is where its pitch puts it, as for the need above: rolled onto its ball
					# behind her it is 2-3 cm higher than a flat foot's, and the pelvis, brought down to a flat foot's fold
					# for the other's landing off a 30 cm step, pushed that sole 24 mm into the step, B38)
					g4 += _pivot_off(_drawn_pitch(float(fst4.toePitch), rb)).y
					# (how low the hip comes over a planted foot: the ankle's limit and the heel's rise with the knee's, _stance_fold)
					var sd4 := -1.0 if fst4 == loco.footL else 1.0
					var hx4: Vector3 = ground + w_right * (sd4 * hip_half_w + hip_lat) - Vector3(fst4.pos.x, ground.y, fst4.pos.z)
					var sf4: float = _stance_fold(hx4.dot(Vector3(-sin(fst4.yaw), 0, -cos(fst4.yaw))), maxf(0.0, -_drawn_pitch(float(fst4.toePitch), rb)))
					hip_floor = maxf(hip_floor, get_floor.call(fst4.pos.x, fst4.pos.z) + 0.052 + fd_ank + sf4 - ground.y)
					continue
				hip_floor = maxf(hip_floor, g4 + 0.052 + fd_ank + fold - ground.y)
			need = minf(need, maxf(0.0, hip_h - hip_floor))
		# (SWING PLAN) the yield is a height the pelvis is held down to: when the ground under her drops (her centre crossed
		# the edge of the step it was lowered for) the hip has come down with it, and the yield goes by as much. Kept as an
		# offset it was taken twice: 30 cm for the lead foot's landing, then 30 cm more as the ground dropped, and the
		# trailing leg could no longer lift its foot off the step
		# (on the ground: in the air her height is her arc's over the ground she left (air_offset above), the hip does not
		# come down with the floor under her. Taken off there too, the yield she left a ledge with went in the tick she
		# left it and the pelvis jumped up by it, 12 cm sprinting off a 50 cm ledge)
		if is_finite(yield_ground) and not s.shore_is_airborne: pelvis_yield = maxf(0.0, pelvis_yield - maxf(0.0, yield_ground - floor_here))
		yield_ground = floor_here
		# ROOT (J74): the pelvis is where its planted legs reach, this tick: the yield is taken at once (it was chased at
		# 25 /s: with the need growing 0.3 m/s the hip was 12 mm above what the leg holds, and the foot hung that far
		# over the ground) and given back as the legs come under her again (8 /s, as it was)
		# What is not continuous is an event, not a reach: the tick she comes down from the air, and the tick a foot is
		# planted, the need appears whole (25 cm landing a jump off a step). That step is carried and eased out (25 /s,
		# the rate the whole yield was chased at), so the pelvis never jumps for it
		var y_event: bool = yield_air and not s.shore_is_airborne
		for fst5 in [loco.footL, loco.footR]:
			if last_stepping["L" if fst5 == loco.footL else "R"] and not fst5.stepping: y_event = true
		yield_air = s.shore_is_airborne
		yield_carry = maxf(0.0, yield_carry) * exp(-25.0 * sdt)
		if y_event: yield_carry = maxf(yield_carry, need - pelvis_yield)
		# (while a step is being taken up the gap closes at that rate; it is never more than what is left of the step)
		# (and the tick of the event itself the pelvis goes on as it was going: the whole step is carried)
		pelvis_yield = maxf(need - minf(yield_carry, maxf(0.0, need - pelvis_yield) * (1.0 if y_event else exp(-25.0 * sdt))), lerpf(pelvis_yield, need, BM.expk(8.0, sdt)))
		hip_h -= pelvis_yield
	var slf: float = loco.spineLeanFwd
	var sll: float = loco.spineLeanLat
	var pelvis_pos := ground + (up * hip_h + (w_right * hip_lat + w_fwd * (slf * 0.05)))
	var contra := -hip_lat * 0.46
	# (posture) the neutral spine: each segment's lean starts from its neutral angle (a gentle S), not from plumb
	var pw := 1.0 if _posture_on() else 0.0
	var la1: float = lean * 0.45 + NEUTRAL.lumbar * pw * neutral_spine_w
	var la2: float = lean + NEUTRAL.thoracic * pw * neutral_spine_w
	var la3: float = lean * 1.15 + NEUTRAL.chest * pw * neutral_spine_w
	if not thalassa_exact and get_floor != null:
		# TRUNK INTO THE CLIMB (motion 10 r1, critique r0 F2 / F3: "trunk vertical on a 30 degree slope", "stands fully
		# upright" on the stairs). ROOT: nothing in the pose read the ground's grade: the trunk's lean came from her
		# acceleration, her look and the wade alone, so she went up a hill carried like a tray. Going up, a body leans
		# from the hips into the climb (it keeps her weight over the foot ahead, which is the higher one; people: about
		# 0.4 of the ground's angle, 10-15 deg on 30). The grade is the ground's own, a stride either side of her along
		# her heading (a flight of stairs is its slope line: least squares over the treads), and the lean is a state with
		# inertia (it comes on over the first two steps of a climb and goes as she tops out). From the hips: the whole
		# trunk tilts by it (the spine's own curve, `lean` above, is what it was)
		var gsum := 0.0; var gn := 0.0; var asum := 0.0; var a2sum := 0.0; var agsum := 0.0
		for i in 7:
			var av := -0.42 + 0.14 * i
			var gq2: float = get_floor.call(s.pos.x + w_fwd.x * av, s.pos.z + w_fwd.z * av)
			if not is_finite(gq2) or absf(gq2 - _ground_floor_was) > 0.36 + absf(av) * 1.2: continue     # (a wall or a drop is no grade)
			gn += 1.0; gsum += gq2; asum += av; a2sum += av * av; agsum += av * gq2
		var grade := 0.0
		if gn >= 3.0 and gn * a2sum - asum * asum > 1e-6: grade = (gn * agsum - asum * gsum) / (gn * a2sum - asum * asum)
		var v_up: float = Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y).dot(Vector2(w_fwd.x, w_fwd.z))
		var gl_goal: float = GRADE_LEAN * atan(maxf(0.0, grade)) * smoothstep(0.15, 0.50, v_up) * (0.0 if s.shore_is_airborne else 1.0) * grade_lean_gain
		grade_lean.step(gl_goal, GRADE_LEAN_HL, sdt)
		la1 += grade_lean.x; la2 += grade_lean.x; la3 += grade_lean.x
	var waist_pos := pelvis_pos + (up * (pelvis_waist_len * cos(la1)) + (w_fwd * (pelvis_waist_len * sin(la1) + slf * 0.05) + w_right * (sll * 0.13 + contra * 0.45)))
	var chest_pos := waist_pos + (up * (waist_chest_len * cos(la2)) + (w_fwd * (waist_chest_len * sin(la2)) + w_right * (sll * 0.18 + contra)))
	var raw_neck := chest_pos + (up * (neck_len * cos(la3)) + (w_fwd * (neck_len * sin(la3)) + w_right * (sll * 0.05 + contra * 0.18)))
	var clav_lift := 0.042 + b_cen * 0.0068 * b_amp - NEUTRAL.sh_drop * pw     # (posture) shoulders relaxed down...
	var shoulder_l := chest_pos + (chest_right * -shoulder_half_w + up * clav_lift)
	var shoulder_r := chest_pos + (chest_right * shoulder_half_w + up * clav_lift)
	if pw > 0.0:     # (posture) ...and back
		shoulder_l -= chest_fwd * NEUTRAL.sh_back
		shoulder_r -= chest_fwd * NEUTRAL.sh_back
	var hip_l := pelvis_pos + pelv_right * -hip_half_w
	var hip_r := pelvis_pos + pelv_right * hip_half_w
	var jmp: Dictionary = loco.jump
	var air_b: float = jmp.airBlend

	# (motion hybrid lever 2) level walking ground: the ground a step ahead of and behind her is at the hip's floor
	# height. The walking heel roll and the longer hip hold were measured on level walks (CMU); on stairs, kerbs and
	# steps they are faded out (both feet can stand on the hip's own tread there while the next tread is a stair away)
	var lvl_walk := 0.0
	if not thalassa_exact and get_floor != null:
		var dev := 0.0
		# SLOPE GAIT (motion 10 r1, critique r0 F2: "ramp up is an upright squat shuffle"). ROOT: "level" was read as
		# horizontal, so on a ramp the whole people-measured walk was off and the old flat-foot stride took over: a foot
		# that stays flat behind her on a slope is below her as well as behind, its leg runs out of length after 10 cm
		# of travel (30 deg), and the pelvis yielded to hold it (the squat) while every step went as a forced one
		# (18 cm every 0.26 s: the shuffle). What the walk needs is ground that carries on as it is under her: the
		# plane of the ground she stands on, at whatever tilt she can walk. A flight, a kerb or a crease still is not
		var n_here: Vector3 = get_normal.call(s.pos.x, s.pos.z) if (slope_gait and get_normal != null) else Vector3.UP
		if n_here.y < 0.56: n_here = Vector3.UP
		plane_k = -(n_here.x * pelv_fwd.x + n_here.z * pelv_fwd.z) / n_here.y     # m of ground per m along her pelvis' heading
		var g_c: float = _ground_floor_was if (slope_gait and is_finite(_ground_floor_was)) else floor_here
		# (a stride and a half ahead: the walk is back to the stair rules before she gets there.) The span is read along
		# its whole length, LEVEL_READ_STEP apart, not at four points 0.45 m apart: a 14 cm kerb fell between the points
		# for most of her approach, the level flickered 1/0/1 with her position (windows ~0.14 m), and the step that left
		# the ground in a window walked on as level ground while one leaving a tick later (at 120 Hz) took the flat-footed
		# step: her feet swapped lead at the kerb between 20 and 120 Hz (B95/B98 J56 650 ms, from 8d8ddc3 where each step
		# keeps the level it lifted off with). Read whole, the level is a function of where she is, not of the samples
		var dd_n: int = 4 if level_read_sparse else int(ceil(1.8 / LEVEL_READ_STEP)) + 1
		for i in dd_n:
			var dd: float = ([-0.45, 0.45, 0.9, 1.35][i] if level_read_sparse else -0.45 + 1.8 * float(i) / float(dd_n - 1))
			var gq: float = get_floor.call(s.pos.x + pelv_fwd.x * dd, s.pos.z + pelv_fwd.z * dd)
			dev = maxf(dev, absf(gq - (g_c + plane_k * dd)) if is_finite(gq) else 1.0)
		lvl_walk = 1.0 - smoothstep(0.01, 0.04, dev)
		if slope_gait:
			# (on a slope the walk is hers going UP it, where the leg's reach shortens its stride to what the legs can take.
			# Across or down a slope nothing shortens it: half a metre of stride down 30 deg is a 29 cm drop a step, the
			# pelvis let down 20 cm in each, and turning round on the ramp the first such stride pulled the stance foot
			# 33 mm (B35). There she keeps the short flat-footed steps she had, which read well (critique r0: ramp descent
			# is a keeper). Open: a descent gait of its own)
			var v_h := Vector2(s.shore_vel_xz.x, s.shore_vel_xz.y)
			var grad_h := Vector2(-n_here.x / n_here.y, -n_here.z / n_here.y)
			# (standing she goes neither up nor down: the walk is level ground's, as it is standing anywhere. Read as "not
			# going up", the level ran out over the 0.3 s after she stopped on a slope, and a step begun in it, turning on
			# the spot, had the slope walk's time and the flat-footed step's path: on its landing 0.12 s before its swing
			# ended, monkey seed 2000 J76)
			var g_trav: float = grad_h.dot(v_h.normalized()) if v_h.length() > 0.2 else 1.0
			# (and where her turn takes her within the step she is planning, by the placer's own arc (foot_placer arc_at):
			# turning round on the ramp at 3.5 rad/s she was still moving up it when the first stride DOWN was planned)
			var a_td: float = float(s.shore_yaw_rate) * 0.45
			var v_td := Vector2(v_h.x * cos(a_td) + v_h.y * sin(a_td), -v_h.x * sin(a_td) + v_h.y * cos(a_td))
			if v_h.length() > 0.2: g_trav = minf(g_trav, grad_h.dot(v_td.normalized()))
			lvl_walk *= lerpf(1.0, smoothstep(0.03, 0.10, g_trav), smoothstep(0.03, 0.10, grad_h.length()))
		world_foot_placer.slope_rocker = slope_gait and slope_tilt
		world_foot_placer.level_in = lvl_walk
	var shore_leg := func(side: float) -> Dictionary:
		var hip := hip_l if side < 0 else hip_r
		var fst: Dictionary = loco.footL if side < 0 else loco.footR
		var sw_key := "L" if side < 0 else "R"
		var sw_plan: bool = not thalassa_exact and get_floor != null and fst.stepping and not s.shore_is_airborne
		var pf_h := BM.nrm(Vector3(pelv_fwd.x, 0, pelv_fwd.z))
		var hold = null
		if not thalassa_exact and (fst.stepping or s.shore_is_airborne):
			# the leg of a foot off the ground: the spot nearest p where it can hold its ankle (_leg_hold)
			var ext0: float = deg_to_rad(float(hip_ext_prev[sw_key]) if is_finite(hip_ext_prev[sw_key]) else 24.0)
			var a0: float = knee_lead0[sw_key]
			var abd0: float = deg_to_rad(lerpf(32.0, 38.0, clampf(float(loco.jump.airBlend), 0.0, 1.0)))
			var reach0: float = (thigh_len + shin_len) * (0.996 - 0.012 - 0.038 * float(swing_soft[sw_key]))
			var add0: float = deg_to_rad(float(add_lim[sw_key]))
			# (a swinging leg goes round the leg she stands on: with the stance hip adducted in a spin turn (ADD_STANCE) the
			# planted ankle is under her midline or past it, where the swing passes; it passed through it, shins 36 mm
			# into each other, B12 turning round. Passing the planted ankle (within a foot's length fore and aft) the swing
			# ankle keeps SWING_PASS to its own side of it)
			var st_o: Dictionary = loco.footR if side < 0 else loco.footL
			var st_on: bool = not st_o.stepping and not s.shore_is_airborne
			var st_p: Vector3 = st_o.pos
			var pr_h := Vector3.DOWN.cross(pf_h) * side
			# ROOT (drawn frames, the ball 3 cm and the ankle 4.5 cm up in the take-off tick of every walking step, then
			# still: Gary's "limbs snapping"): the plan was made with a leg the foot is not drawn with. The swing's plan is
			# the ball's path (its spot is where the ankle of a FLAT foot would be), and the ankle is drawn where the
			# foot's pitch about its ball puts it from there (_swing_pivot: rolled at toe-off, up to 10 cm ahead of and 9 cm
			# above the flat spot, so nearer the hip). The hold asked whether the leg reaches the FLAT spot: at toe-off, the
			# trailing leg near full stretch, it does not (0.726 m of a 0.695 m reach, B2), so the hold raised the plan's
			# sole 3.1 cm in the first swing tick, and the pivot offset then went on top of that. Planted, the same leg was
			# solved to the pivoted ankle (ft + adj) and reached it. The hold is asked for the ankle that is drawn
			var sw_piv := Vector3.ZERO
			if fst.stepping and not s.shore_is_airborne and get_floor != null:
				var fwf0 := Vector3(-sin(fst.yaw), 0, -cos(fst.yaw))
				var fn0: Vector3 = get_normal.call(fst.pos.x, fst.pos.z) if get_normal != null else s.shore_floor_normal
				if fn0.y < 0.56: fn0 = s.shore_floor_normal
				var spj0 := fwf0 - fn0 * fwf0.dot(fn0)
				var rw0: float = world_foot_placer.foot_w(sw_key) * (1.0 - clampf(rb * 2.0, 0.0, 1.0))
				if pivot_carry[sw_key].length() > 1e-4 or rw0 > 0.0:
					sw_piv = _swing_pivot(sw_key, fst.t, fst.toePitch, BM.nrm(spj0) if spj0.length() > 1e-4 else fwf0, rw0)
			# ROOT (drawn nightly 3, the odd body's B39 running off a 50 cm ledge: the pushing-off foot 59 mm in the take-off
			# tick, then 11): the same in the air. What is left of the planted pivot (pivot_off, 23 mm up at a run's
			# toe-off) goes on top of the held spot there too, and the hold was asked for the flat spot: the trailing leg at
			# full stretch, its flat spot is out of reach, so the foot was raised to where the leg reaches THAT and then by the
			# pivot again. The hold is asked for the ankle that is drawn
			elif s.shore_is_airborne and air_pivot and pivot_off[sw_key].length() > 1e-4: sw_piv = pivot_off[sw_key] * exp(-dt / AIR_PIVOT_S)
			hold = func(p: Vector3) -> Vector3:
				var q := _leg_hold(hip, p + sw_piv, side, pf_h, ext0, a0, abd0, thigh_len, shin_len, reach0, add0) - sw_piv
				if st_on:
					var need_x: float = SWING_PASS * (1.0 - smoothstep(0.10, 0.24, absf((q - st_p).dot(pf_h)))) - (q - st_p).dot(pr_h)
					if need_x > 0.0: q += pr_h * need_x
				return q
		if sw_plan:
			# SWING PLAN (motion hybrid lever 2b): the swinging foot is where the placer's plan has it, and the plan is made
			# with the leg (foot_placer.gd swing_solve): the swing's path is taken to where this leg, from this tick's hip,
			# can hold the ankle, and the sole's height is planned there. Before, the plan was made for the path and the
			# foot was drawn somewhere else: a reach box here pulled it up to 9 cm along (into a riser, or back from a
			# landing), let it go again over the last fifth of the swing, and the leg solver's own limits moved it again
			fst.pos = world_foot_placer.swing_solve(sw_key, sdt, hip, hold)
		var fx: float = fst.pos.x
		var fz: float = fst.pos.z
		var fgy: float = get_floor.call(fx, fz) if get_floor != null else floor_here
		var fn: Vector3 = get_normal.call(fx, fz) if get_normal != null else s.shore_floor_normal
		if not thalassa_exact and (not is_finite(fgy) or absf(fgy - floor_here) > 0.36 or fn.y < 0.56):
			fn = s.shore_floor_normal
			fgy = floor_here     # FIX (stress J7): ground more than a step above or below her, or too steep to walk (Thalassa's 0.56), is a wall or a drop, not a foothold
		if sw_plan and slope_gait and get_normal != null:
			# SWING FOOT'S PLANE (motion 10 r1, critique r0 F2: "an arm poking out" up the ramp: the stumble reflex, fired by
			# a toe in the slope). ROOT: a swinging foot was drawn along the ground under it at that instant, while its
			# plan clears a footprint laid along its LANDING's plane (foot_placer _sole_need): over the flat ground in
			# front of a ramp the foot was level, toe forward into the rising ground the plan had it tilted along. A
			# swinging foot turns from the plane it left to the plane it lands on, early in the swing (it is carried, not
			# standing on what is under it)
			var n_a: Vector3 = get_normal.call(fst.from.x, fst.from.z)
			var n_b: Vector3 = get_normal.call(fst.to.x, fst.to.z)
			if n_a.y < 0.56: n_a = s.shore_floor_normal
			if n_b.y < 0.56: n_b = s.shore_floor_normal
			fn = BM.nrm(n_a.lerp(n_b, smoothstep(0.0, 0.35, fst.t)))
		var plane_g := fgy     # the real ground under the foot (the swing floor below may sit higher), for the sole plane test
		var swing_lift := maxf(0.0, fst.pos.y - floor_here)
		if not thalassa_exact and get_floor != null:
			# SWING PLAN (motion hybrid lever 2b): a swinging foot's sole height is the placer's plan (foot_placer.gd SWING
			# PLAN: from the ground it left to the ground it lands on, over all the ground along the rest of its way). This
			# replaced the swing floor here (a hull of the next 20 cm, re-solved every tick, with rise/fall rates), which
			# could not know a riser until it was 20 cm off and had to absorb a clock that landed the foot in the air
			var key := "L" if side < 0 else "R"
			plane_g = fgy
			toe_clear[key] = 0.0     # (reflex)
			if s.shore_is_airborne:
				# in the air the placer's foot height is her own (it eases from where the foot was towards its air pose over
				# the floor under her body); the floor under the foot made a foot crossing a ledge edge in the air jump by the
				# ledge height. And it is taken as it is: held at or above the floor under her body, feet already on their way
				# down off a step (27 cm under that floor) were thrown up to it the tick she jumped (B38 at 120 Hz, 38 m/s)
				fgy = fst.pos.y
				swing_lift = 0.0
			elif fst.stepping:
				fgy = fst.pos.y
				swing_lift = 0.0
				var pf: Variant = world_foot_placer.feet[key]
				var top: float = maxf(pf.g0, pf.g1)
				if _reflex_on() and is_finite(pf.hull) and pf.hull - top > 0.02:
					toe_clear[key] = pf.hull + FootPlacer.SWING_CLEAR - top     # (reflex: toe clearance over a lip)
			# ROOT (26 Dec 2026, B14 down the 15 deg ramp at 120 Hz, 11.93 s: ankle and knee 25 mm down in the touch-down tick):
			# the swing lands a foot as a stiff plate on the highest ground under it (foot_placer.gd _land_height: across the
			# ramp's crease its toe end holds the sole 27 mm over the ground under the ankle), the standing foot's toes bend
			# and its sole lies on the ground under the ankle. Both are right: people set the foot down on its edge and let
			# it settle. It settles from where it touched down instead of being there a tick later (on a slope: on a tread or level
			# ground the two agree to the landing's own few mm)
			if fst.stepping and not s.shore_is_airborne: touch_y[key] = fgy
			elif s.shore_is_airborne: touch_y[key] = NAN; foot_settle[key] = 0.0
			elif is_finite(touch_y[key]):
				if land_settle and is_finite(fgy) and fn.y < 0.995: foot_settle[key] = clampf(float(touch_y[key]) - fgy, 0.0, 0.06)
				touch_y[key] = NAN
			if not fst.stepping and foot_settle[key] > 0.0:
				foot_settle[key] = maxf(0.0, float(foot_settle[key]) * exp(-sdt / FOOT_SETTLE_S) - 0.0001)
				swing_lift = foot_settle[key]
		var wade_extra: float = sin(PI * fst.t) * wade_b * 0.036 if fst.stepping else 0.0
		var ankle_y := (fgy if is_finite(fgy) else floor_here) + 0.052 + fd_ank + swing_lift + wade_extra
		var ft := Vector3(fx, ankle_y, fz)
		var rel := ft - hip
		var lat_d := rel.dot(pelv_right_base) * side
		var fwd_d := rel.dot(pelv_fwd)
		var up_d := rel.dot(up)
		var cl_lat := clampf(lat_d, -0.048, 0.22) * side
		var mra := maxf(rb, air_b)
		# (motion hybrid lever 2) the box's back edge is where a flat foot's leg runs out (Thalassa's 0.34 m) plus how far a foot
		# rolled onto its ball carries the ankle forward (rocker_ankle at ROCKER_MAX): walking, that is how far behind a leg holds it
		var bk_key := "L" if side < 0 else "R"
		var bk_w: float = world_foot_placer.rocker_w() if world_foot_placer.feet[bk_key].stepping else world_foot_placer.stand_w(bk_key)     # (a planted foot rolls by its own step's level: FootPlacer.stand_w)
		var box_back := lerpf(-0.34 - (0.0 if thalassa_exact else world_foot_placer.rocker_ankle(FootPlacer.ROCKER_MAX).x * bk_w), -0.45, mra)
		var cl_fwd := clampf(fwd_d, box_back, lerpf(0.36, 0.45, mra))
		var ft_raw := ft
		var clamped := hip + (pelv_right_base * cl_lat + (pelv_fwd * cl_fwd + up * up_d))
		# ROOT (stress J7 slide): a planted foot is a world constant until it lifts; out of the hip's reach box it asks
		# for a step (below, ahead of time) instead of being dragged into the box
		if thalassa_exact: ft = clamped
		# (in the air the same leg holds the foot as in a swing on the ground: the box here cut a foot folded up behind
		# her 5-19 cm short the tick she left the ground)
		elif s.shore_is_airborne: ft = hold.call(ft_raw)
		# (SWING PLAN: a swinging foot is where its plan has it, above. The box was a second owner of the swing's path: it
		# took the foot in over the swing's first quarter and let it go again over its last fifth)
		if not thalassa_exact:
			# FIX (stress J7): a planted foot outside these reach limits was dragged along the ground (skating up to
			# 1.6 m/s in turns) until the foot placer's own, wider emergency distance fired. Ask it to step now.
			var excess := Vector2(clamped.x - ft_raw.x, clamped.z - ft_raw.z).length()
			var fkey := "L" if side < 0 else "R"
			# ROOT (SUPPORT; it stood in as "a foot that has just landed yields to the other, its request counts a third for
			# 0.12 s"): a planted foot asks for a step when her hip is leaving it, not when it is coming to it. A foot
			# that lands ahead of the box's front edge (the swing was cut short for the stance leg, so it is down before
			# her hip is where its landing was planned for) is where she is going: by the time it could lift, it is
			# inside again. Asked at once, it stepped again on the spot the tick after it landed and took the turn of the
			# trailing foot, which was then carried off the ground behind her (B37 going up, 6-8 cm). What it asks is what
			# it will still be short of a double support's time on, her hip carried on as it moves
			var hip_s: Vector3 = hip + Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y) * FootPlacer.WALK_PRESWING_S
			var rel_s := ft_raw - hip_s
			var cl_s := hip_s + pelv_right_base * (clampf(rel_s.dot(pelv_right_base) * side, -0.048, 0.22) * side) + pelv_fwd * clampf(rel_s.dot(pelv_fwd), box_back, lerpf(0.36, 0.45, mra))
			var ask: float = minf(excess, Vector2(cl_s.x - ft_raw.x, cl_s.z - ft_raw.z).length())
			world_foot_placer.forced[fkey] = ask if (ask > 0.025 and not fst.stepping) else 0.0
			# ROOT (stress J7 drag): ask before the limit, not after it. Where the hip will be in 0.15 s (her velocity),
			# a foot that will be out of reach asks now, while the other is still down and the step can go at once;
			# asked only once out of reach, it waited for the other foot and was dragged meanwhile
			var oth: Dictionary = loco.footR if side < 0 else loco.footL
			if not fst.stepping and not oth.stepping and not s.shore_is_airborne:
				# (lever 3) no further ahead than the foot stays down by the walk's plan: looking 0.15 s on through a 0.12 s
				# pre-swing it always found the trailing foot out of reach, so every walking step went as an urgent one
				# (a swing 12 % short) a tick before its time
				var vh := Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y) * minf(0.15, world_foot_placer.planted_for(fkey))
				var relp := ft_raw - (hip + vh)
				var lp_ := clampf(relp.dot(pelv_right_base) * side, -0.048, 0.22) * side
				var fp_ := clampf(relp.dot(pelv_fwd), box_back, lerpf(0.36, 0.45, mra))
				var cp := hip + vh + pelv_right_base * lp_ + pelv_fwd * fp_
				var ex_p := Vector2(cp.x - ft_raw.x, cp.z - ft_raw.z).length()
				# (0.026, here and below: a request made ahead of time, "this leg will run out", against the measured ones
				# above, "it is this far out now". The amount only orders two feet that both ask (the further out goes
				# first); whether a foot may lift at all is the support state's and the legs' reach (foot_placer may_lift,
				# by_reach), so it is a label, just over the 0.025 that counts as asking, not a tuned weight)
				if ex_p > 0.025: world_foot_placer.forced[fkey] = maxf(world_foot_placer.forced[fkey], minf(ex_p, 0.026))
		var rel_yaw := BM.wrap_pi(fst.yaw - pelv_yaw)
		if not thalassa_exact and not fst.stepping:
			# FIX (stress monkey runs): a planted foot turned past the hip's rotation range (int 0.20 / ext 0.48 rad) is
			# twisted about the ankle by the leg solver, sliding heel and ball; ask for a step before it gets there
			var trn := -side * rel_yaw
			if trn > 0.48 * 0.8 or trn < -0.20 * 0.8:
				var fk3 := "L" if side < 0 else "R"
				# ROOT (stress B37/B35 and the seats, once the yaw rate was measured, swimmer_locomotion prev_yaw_step): the
				# request waits for the other foot, as a reach request does. In a fast turn (> 1.5 rad/s) a foot past the
				# full range used to ask above the placer's walking wait threshold, to go at once. That rule never ran (the
				# rate read ~0), and it is not this foot's to ask: with the other foot in the air the pelvis is held inside
				# this foot's range (pelv_yaw_off above, which leaves 0.08 rad to the ankle, so "past the range" is where a
				# fast turn always holds it), and walking has no flight. Run, it lifted each foot the tick after it landed,
				# the other a fifth into its swing: both feet in the air for the whole turn at the top of the stairs and
				# the pelvis fell 27 cm (B37 at 60 Hz: hip 0.45 m over the tread from t = 5.5 to 5.9)
				world_foot_placer.forced[fk3] = maxf(world_foot_placer.forced[fk3], 0.026)
		var fwf := Vector3(-sin(fst.yaw), 0, -cos(fst.yaw))
		var spj := fwf - fn * fwf.dot(fn)
		var sfw := BM.nrm(spj) if spj.length() > 1e-4 else fwf
		var boot_fwd := BM.nrm(sfw + fn * clampf(fst.toePitch, -0.62, 0.32))
		if not thalassa_exact:
			# (motion hybrid lever 2) the pitch is an angle (the placer's rocker rolls the foot by it, rocker_ankle): drawn as
			# tan it was capped at 32 deg rolled and 18 deg toe up; people walking roll ~62 deg and strike heel ~25 deg toe up
			var tp_a: float = clampf(fst.toePitch, -FootPlacer.ROCKER_MAX, FootPlacer.WALK_HEEL_STRIKE)
			# (level walking only, eased with it: stairs, steps and kerbs keep the drawing they were tuned with)
			boot_fwd = BM.nrm(boot_fwd.lerp(BM.nrm(sfw * cos(tp_a) + fn * sin(tp_a)), world_foot_placer.foot_w("L" if side < 0 else "R") * (1.0 - clampf(rb * 2.0, 0.0, 1.0))))     # (walking only: the run keeps its own)
		var hip_ext := lerpf(lerpf(24.0, 30.0, rb), 46.0, air_b)
		# (motion hybrid lever 2) the limit is on the hip-to-ankle line; walking, people hold a planted foot until that line is
		# 27-30 deg behind them (CMU walks, tools/mocap), the knee bending and the heel rolling up at push-off. 24 deg cut the
		# stance short (the leg look-ahead asked for the step at ~20 deg)
		# (the swing's own limit stays 24 deg and is eased into over the first 30 % of the swing: switched at lift-off, the
		# leg's line jumped 6 deg in a tick, a knee pop stepping down stairs at 120 Hz)
		# Measured on level walks, so it holds on level ground: a foot on another tread or slope than the hip keeps 24
		# (stairs, steps: the longer hold dragged the trailing foot). The weight is eased per foot (8 /s), never switched.
		if not thalassa_exact:
			var fk_e := "L" if side < 0 else "R"
			var g_ft: float = get_floor.call(fx, fz) if get_floor != null else floor_here
			var lvl: float = world_foot_placer.rocker_level * (1.0 - smoothstep(0.01, 0.04, absf(g_ft - (floor_here + plane_k * Vector2(fx - s.pos.x, fz - s.pos.z).dot(Vector2(pelv_fwd.x, pelv_fwd.z)))))) if is_finite(g_ft) else 0.0
			# the hold belongs to a planted foot: a swinging foot's weight eases to 0 and a landed foot's eases up from
			# there, so the limit never switches at lift-off or touch-down (switched at touch-down, a foot landing on a
			# lower tread took 0.6 of the hold back in one tick: knee pop stepping down at 120 Hz)
			var want_e: float = 0.0 if fst.stepping or s.shore_is_airborne else lvl * clampf(fn.y * 4.0 - 3.0, 0.0, 1.0)
			ext_hold[fk_e] = lerpf(float(ext_hold[fk_e]), want_e, BM.expk(8.0, sdt))
			hip_ext = lerpf(hip_ext, lerpf(30.0, 46.0, air_b), float(ext_hold[fk_e]))
		if not thalassa_exact and (fst.stepping or (s.shore_is_airborne and air_fold)):
			# (run, heel recovery: the limit is on the line from hip to ankle. With the knee folded 110 deg that line
			# points 40 deg back while the thigh hangs about straight down, so the folded swing leg is given more of it)
			# (motion 10 r2 drawn, B39 running off a ledge with a foot folded behind her: D3, the knee 4-5 cm forward
			# and back four times in 0.1 s) ROOT: the allowance was the SWING's, and a swing ends the tick she leaves the
			# ground: the foot is still folded behind her (heelKick 0.8, let down over the next third of a second) and
			# the air's own range (46 deg) comes in with the air blend. Between the two the limit sank (rate-limited
			# below: 40 -> 36 deg over three ticks, and back) and pulled the folded foot 6-11 cm forward for four
			# ticks. The allowance is the folded leg's, on the ground or off it
			hip_ext = lerpf(hip_ext, maxf(hip_ext, 42.0), loco.get("runGait", 0.0) * clampf(fst.heelKick, 0.0, 1.0))
		if not thalassa_exact:
			# ROOT (B39 sprint off a ledge at 120 Hz): the limit is made of switched parts (the heel-recovery boost ends
			# with the swing, the walking hold with the stance); leaving the ground mid-swing it fell from 42 to 32 deg in
			# one tick and pulled the folded foot 13 cm forward. A joint's range changes at most HIP_EXT_RATE
			var hk_e := "L" if side < 0 else "R"
			var he_prev: float = hip_ext_prev[hk_e]
			if is_finite(he_prev): hip_ext = he_prev + clampf(hip_ext - he_prev, -HIP_EXT_RATE * dt, HIP_EXT_RATE * dt)
			hip_ext_prev[hk_e] = hip_ext
			# (SWING PLAN) the limit is the thigh's: a swinging leg's line from hip to ankle goes back by as much as its
			# knee has folded since it left the ground (_leg_hold)
			# ROOT (SUPPORT, B37 stepping down off the top of the stairs: the trailing foot dragged 12 cm forward along the
			# landing while the other came down onto the tread below): the same holds for a PLANTED leg. With the pelvis
			# brought down over a foot that stands behind her the knee is folded and the thigh hangs well inside its
			# range, while the line from hip to ankle is past the limit that was applied to it: the solver pulled the
			# ankle in under the hip (rd * tan(ext): the lower the hip, the further in). A planted leg's line goes back
			# by as much as its knee is folded past a standing knee's (knee_lead0: no further than that while it
			# stands, so the limits of level walking, tuned on a nearly straight trailing leg, are what they were)
			hip_ext = minf(rad_to_deg(LEG_HOLD_EXT_MAX), hip_ext + rad_to_deg(maxf(0.0, _knee_lead((ft - hip).length(), thigh_len, shin_len) - float(knee_lead0[hk_e]))))
		var add_deg := 6.0
		if not thalassa_exact:
			var ak_ := "L" if side < 0 else "R"
			add_lim[ak_] = move_toward(float(add_lim[ak_]), ADD_SWING if (fst.stepping or s.shore_is_airborne) else ADD_STANCE, ADD_RATE * dt)
			add_deg = add_lim[ak_]
		var soft_m := lerpf(0.012, NEUTRAL.knee_margin, stand_w)     # (posture: stand_w is 0 without it)
		if not thalassa_exact:
			# ROOT (run: knee pop, 14.7 m/s against the pelvis at 120 Hz): a running swing starts with the leg at full
			# stretch and its foot beyond reach behind her, the knee locked; the tick the foot came back within reach the
			# knee shot out 12 cm (near full stretch a millimetre of slack is a centimetre of knee). The swinging leg
			# gives sooner: its reach limit is soft over 5 % of its length, not 1.2 % (eased in after lift-off and out
			# again before touch-down and when she leaves the ground, so the planted leg's reach is what it was)
			var sk := "L" if side < 0 else "R"
			var want_soft: float = loco.get("runGait", 0.0) * smoothstep(0.0, 0.12, fst.t) * (1.0 - smoothstep(0.50, 0.85, fst.t)) if (fst.stepping and not s.shore_is_airborne) else 0.0
			swing_soft[sk] = lerpf(swing_soft[sk], want_soft, BM.expk(30.0, sdt))
			soft_m += 0.038 * swing_soft[sk]
		# (lever 3) ROOT of the walk's knee folding and thigh stalling under her from 30 % of the cycle, toe still down (people
		# hold the knee and let the thigh fall back until the other foot lands): the heel's rise was ruled twice. The placer
		# rolls the foot by its rule (rocker_pk: the hip-to-ankle line's lean past ROCKER_DORSI), and the pelvis height,
		# the stance budget and the look ahead below all follow that roll. Lever 2 also gave the same number to this
		# solver as the ankle joint's limit, shank against foot. Two frames: with the stance knee bent 25-30 deg the shank
		# is ~13 deg ahead of that line, so the joint limit lifted the heel as the hip passed over the foot, a fifth of
		# a cycle before the rule. And it fed itself: the lifted ankle (the ball is held) folded the knee, which leant the
		# shank further, which lifted the heel more (knee 25 -> 53 deg by 48 % of the cycle). Moving the limit to the
		# shank's frame (0.39) only moved the loop later. The ankle keeps its own range; the foot's roll comes from the
		# placer alone and is drawn here (boot_fwd)
		var ank_dorsi := 0.48
		var leg_opts := {
			"preserveDown": true, "desiredYawOffsetRad": rel_yaw, "maxHipExtDeg": hip_ext,
			"maxHipFlexDeg": lerpf(110.0, 124.0, air_b), "maxAdductionDeg": add_deg, "maxAbductionDeg": lerpf(32.0, 38.0, air_b),
			"maxIntRotRad": 0.20, "maxExtRotRad": 0.48, "minFlexDeg": 5.0, "maxFlexDeg": 132.0, "softReach": 0.996, "softMargin": soft_m,
			"kneeOutBias": lerpf(0.07, 0.11, air_b), "kneeLiftBias": fst.heelKick * 0.24 + wade_b * 0.06,
			"minAnklePitchRad": -0.82, "maxAnklePitchRad": ank_dorsi, "maxAnkleYawRad": 0.16, "maxAnkleRollRad": 0.20,
			"groundBlend": jmp.groundFootBlend, "groundFwd": boot_fwd, "groundUp": fn}
		var foot_k := "L" if side < 0 else "R"
		var swing_adj := Vector3.ZERO     # (SWING PLAN) the sole lift below, for the reach report
		var solved := BM.leg(hip, ft, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
		if not thalassa_exact:
			var fk5 := "L" if side < 0 else "R"
			var tl := INF
			var out_d := 0.0     # (how far out of reach this foot is after the other's shortest swing: orders two feet with no time left)
			if not fst.stepping and not s.shore_is_airborne and s.shore_vel_xz.length() > 0.15:
				var v3 := Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y)
				var run_g: float = loco.get("runGait", 0.0)
				# ROOT (stress J7 with the support state machine: turning round on a step, the planted foot 12 cm out of its
				# box and dragged 4 cm before the other landed): the look ahead carries her on as the placer's landing plan
				# does (foot_placer arc_at): along her turn, not straight on, with the pelvis turning as far as this foot
				# lets its hip rotate (pelv_yaw_off). Carried straight on in this tick's frame, it did not see a planted
				# foot go out of reach in a turn until it was (ttl 0 with the other foot mid-swing: nothing left to plan)
				var yr_t: float = s.shore_yaw_rate
				var d0_t: float = BM.wrap_pi(pelv_yaw - fst.yaw)
				var rlo_t: float = minf(d0_t, -PELV_YAW_EXT if side < 0.0 else -PELV_YAW_INT)
				var rhi_t: float = maxf(d0_t, PELV_YAW_INT if side < 0.0 else PELV_YAW_EXT)
				# ROOT (motion 10 r2, B81 starting a run from standing: the pelvis fell 9 cm in three ticks and the knee of
				# the leg she stood on snapped 5-10 cm, tests/check_drawn.py D1): the look ahead carried her on at this
				# tick's SPEED. Speeding up, every tick's answer was shorter than the last by more than the tick (0.70, 0.58,
				# 0.48, 0.40, 0.35, 0.20 s left on six ticks running, the clock taking 0.017 off each): the first swing,
				# timed for a foot that would hold 0.7 s, found out half way that it had 0.13 s, was thrown forward at twice
				# its pace and took the pelvis down with it to a landing two thirds of a metre from the foot behind her.
				# She is carried on as she is moving: at the speed she has, gaining what her legs are giving her now
				# (the motor's acceleration, as measured) until she is at the speed she is asked for
				var dv_t: Vector2 = s.shore_desired_vel_xz - s.shore_vel_xz
				var dvl_t: float = dv_t.length()
				# (while her legs are giving all they give: the motor's bounded change, m02 shore_leg_accel. Under it her speed
				# closes on the one asked for along a lag, fastest at first: carried on at that first rate "until she has
				# the speed" she was foreseen 0.76 of the change on over a walk's swing where she gains 0.58 of it, every
				# walk's start and every change of pace on stairs and slopes had its swings hurried for a stance foot that
				# held (knee pops in a dozen cases: B10, B11, B14, B39, B48, B49, B65, tests/check_drawn.py D1). There the
				# look ahead is as it was)
				var acc_t: float = float(s.shore_leg_accel) if (ttl_accel and dvl_t > 0.05) else 0.0
				var dir_t := Vector3(dv_t.x, 0, dv_t.y) / dvl_t if acc_t > 0.0 else Vector3.ZERO
				var miss_at := func(tau: float) -> float:
					var a_t := yr_t * tau
					var sn_t := tau if absf(a_t) < 1e-3 else sin(a_t) / yr_t
					var cs_t := 0.5 * a_t * tau if absf(a_t) < 1e-3 else (1.0 - cos(a_t)) / yr_t
					var vm := v3
					if acc_t > 0.0 and tau > 1e-4:
						# (her mean velocity over tau: speeding up or slowing at acc_t until she has the speed asked for)
						var tm := minf(tau, dvl_t / acc_t)
						vm = v3 + dir_t * (acc_t * tm * (tau - 0.5 * tm) / tau)
					var trav := Vector3(vm.x * sn_t + vm.z * cs_t, 0, -vm.x * cs_t + vm.z * sn_t)
					var da_t := clampf(d0_t + a_t, rlo_t, rhi_t) - d0_t
					var pf_t: Vector3 = pelv_fwd.rotated(Vector3.UP, da_t)
					var pr_t: Vector3 = pelv_right_base.rotated(Vector3.UP, da_t)
					var hp: Vector3 = pelvis_pos + trav + (hip - pelvis_pos).rotated(Vector3.UP, da_t)
					if get_floor != null:
						var gp: float = get_floor.call(s.pos.x + trav.x, s.pos.z + trav.z)
						if is_finite(gp):
							# (SUPPORT LINE: her hip goes on along the line her legs carry it on, as far as the ground goes on.
							# Carried up a whole riser the tick her centre would cross it, the foot she stood on up a flight was
							# always "out of reach in 0.2 s": every swing on the stairs was cut to the shortest there is, 0.18 s,
							# and she waited the rest of each step out with both feet down)
							var rise_t: float = gp - floor_here
							if _sup_w > 0.0: rise_t = lerpf(rise_t, _sup_at(_sup, s.pos.x + trav.x, s.pos.z + trav.z, gp) - _sup_at(_sup, s.pos.x, s.pos.z, _ground_floor_was), _sup_w)
							hp.y += clampf(rise_t, -0.36, 0.36)
					var ft_t := ft
					if run_g < 1.0:
						# (motion hybrid lever 2) walking, the trailing foot rolls onto its ball as the shank leans past the
						# ankle's limit (FootPlacer.rocker_pk): its ankle is higher and further forward, and the leg holds it longer
						# (lever 3) ROOT of the walk's swings cut to 0.27 s (people 0.43) once the foot landed where people's do:
						# the look ahead held the hip at its mid-stance height, but walking it sinks into the double support
						# (people: lowest there, ~0.02-0.03 leg below mid stance; geom_drop lets it), so the trailing leg
						# holds its foot ~10 cm further back than this estimate allowed
						hp.y -= WALK_DS_DROP * world_foot_placer.stand_w(fk5) * (1.0 - run_g) * minf(1.0, tau / 0.15)
						var pkw: float = FootPlacer.rocker_pk(-(ft - hp).dot(pf_t), maxf(0.2, hp.y - ft.y), world_foot_placer.foot_tilt(ft.x, ft.z, fst.yaw, yaw)) * world_foot_placer.stand_w(fk5)
						# (lever 3) and rolls on to its full pre-swing roll once the other foot is down, by the placer's own plan
						if (ft - hp).dot(pf_t) < 0.0: pkw = world_foot_placer.preswing_roll(fk5, pkw, tau, true) * world_foot_placer.rocker_gain
						var raw := world_foot_placer.rocker_ankle(pkw) * (1.0 - run_g)
						ft_t = ft + up * raw.y + pf_t * raw.x
					if run_g > 0.0:
						# (running, the estimate was of a flat foot under a hip that stays where it is: it gave a stance out 18 cm
						# behind her, where the leg really holds to 30. By then she has come up out of the stance dip to her
						# take-off height, and the trailing foot is up on its ball, heel high: the ankle is higher and further
						# forward than it stood (the placer's push-off pitch for a foot that far behind))
						# ROOT (drawn frames, the odd body's B65 and B81 running, 18.13 s as she begins to slow: the knee of the
						# leg she stands on 34-53 mm in a tick, the pelvis taken down 15 mm the tick the foot leaves): "her
						# take-off height" was a number, 0.726 m, the standing hip of ONE body (Thalassa's 0.680 m leg). On
						# longer legs the hip is already above it in the stance dip: no rise was foreseen, the foot was timed
						# to hold for a hip that stays down, and as she came up to take off (2 cm in four ticks) the leg ran
						# out of length a tick before its foot was due to leave. The height she comes up to is her own
						# standing hip's (the placer's hipHeightStand, in proportion to her leg)
						hp.y += run_g * maxf(0.0, (float(world_foot_placer.config.hipHeightStand) if run_rise_own else 0.726) - FootPlacer.RUN_KNEE_BEND - hip_h) * minf(1.0, tau / 0.08)
						var pk := clampf(((ft - hp).dot(pf_t) + 0.03) * -2.2, 0.0, 0.62) * run_g
						var bly := 0.11 + fd_ball; var akh := 0.052 + fd_ank - fd_sole
						ft_t = ft + up * (bly * sin(pk) - akh * (1.0 - cos(pk))) + pf_t * (bly * (1.0 - cos(pk)) + akh * sin(pk))
					var pr2 := BM.leg(hp, ft_t, side, Vector3.DOWN, pf_t, thigh_len, shin_len, leg_opts)
					# ROOT (stress monkey landing slip): the reach box too, not only the leg. Landing in a side step the
					# leading foot leaves the box sideways long before the leg runs out of length; timed by the leg
					# alone the trailing foot went first and the leading one was dragged until it could step
					var rq := ft - hp
					var bl := clampf(rq.dot(pr_t) * side, -0.048, 0.22) * side
					var bf := clampf(rq.dot(pf_t), box_back, lerpf(0.36, 0.45, mra))
					var bc := hp + pr_t * bl + pf_t * bf
					var box_ex := Vector2(bc.x - ft.x, bc.z - ft.z).length()
					return maxf(pr2.ik.eff.distance_to(ft_t), box_ex - 0.013)
				var TOL := 0.012
				# (motion hybrid lever 2: walking, a stance lasts ~0.7 s; the look ahead covers it)
				var hz: float = lerpf(0.48, 0.80, world_foot_placer.stand_w(fk5) * (1.0 - run_g))
				# ROOT (SUPPORT, B37 going up at 1.4 m/s): "out of reach now" is 0 only for a foot her hip is leaving. A foot
				# that has just landed ahead of the leg's length or its box (the swing was cut short for the stance leg) is
				# one she is coming to: within a double support's time it is in reach, and its time runs from there. Read as
				# 0 it was "the leg that runs out sooner" against the trailing foot (0.08 s left), went again at once, and
				# the trailing foot was dragged 8 cm through that second swing
				var t_in := 0.0
				if miss_at.call(0.0) > TOL:
					if miss_at.call(FootPlacer.WALK_PRESWING_S) > TOL: tl = 0.0
					else: t_in = FootPlacer.WALK_PRESWING_S
				if tl > 0.0 and miss_at.call(hz) > TOL:
					var lo := t_in; var hi := hz
					for _i in 5:
						var md := (lo + hi) * 0.5
						if miss_at.call(md) > TOL: hi = md
						else: lo = md
					tl = lo
				if tl < FootPlacer.DUR_MIN: out_d = maxf(0.0, miss_at.call(FootPlacer.DUR_MIN))
			world_foot_placer.ttl[fk5] = tl
			world_foot_placer.out_at[fk5] = out_d
		if not thalassa_exact and not fst.stepping and not s.shore_is_airborne:
			# (the same look ahead through the leg itself: its length, hip extension and rotation limits)
			var oth2: Dictionary = loco.footR if side < 0 else loco.footL
			if not oth2.stepping:
				var look2: float = minf(0.15, world_foot_placer.planted_for("L" if side < 0 else "R"))     # (no further than the foot stays down)
				var vh2 := Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y) * look2
				var ft2 := ft
				var rg2: float = loco.get("runGait", 0.0)
				if rg2 < 1.0:     # (motion hybrid lever 2) judged with the foot rolled onto its ball, as it will be (rocker_pk)
					var hp2 := hip + vh2
					var pk2: float = FootPlacer.rocker_pk(-(ft - hp2).dot(pelv_fwd), maxf(0.2, hp2.y - ft.y), world_foot_placer.foot_tilt(ft.x, ft.z, fst.yaw, yaw)) * world_foot_placer.stand_w("L" if side < 0 else "R")
					if (ft - hp2).dot(pelv_fwd) < 0.0: pk2 = world_foot_placer.preswing_roll("L" if side < 0 else "R", pk2, look2, true) * world_foot_placer.rocker_gain
					var ra2 := world_foot_placer.rocker_ankle(pk2) * (1.0 - rg2)
					ft2 = ft + up * ra2.y + pelv_fwd * ra2.x
				var pr := BM.leg(hip + vh2, ft2, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
				if pr.ik.eff.distance_to(ft2) > 0.02:
					var fk4 := "L" if side < 0 else "R"
					world_foot_placer.forced[fk4] = maxf(world_foot_placer.forced[fk4], 0.026)
		if not thalassa_exact and _ray != null:
			# FIX (stress J6): Thalassa's height field had no walls, so a foot could be planted through a wall or a
			# step face. Cast from under the hip to the foot's toe, heel and both edges (plus FOOT_R); a steep surface in
			# the way pushes the foot back out by the overshoot.
			var shift := Vector3.ZERO
			for _pass in 3:
				var push := Vector3.ZERO
				var fo: Vector3 = solved.finMat * Vector3(0, 0.07, -0.016)
				# three origins: under the hip, 22 cm behind it, and the foot's own centre; a ray that starts inside
				# rock sees nothing (standing at the foot of a slope the first is under the slope), so whichever is clear finds it
				var hb := hip - pelv_fwd * 0.22
				var origins := [Vector3(hip.x, fo.y, hip.z), Vector3(hb.x, fo.y, hb.z), fo]
				for e in [Vector3(0, foot_fw, -0.016), Vector3(0, -foot_bk + 0.01, -0.016), Vector3(foot_r + 0.02, 0.07, -0.016), Vector3(-foot_r - 0.02, 0.07, -0.016)]:
					for o in origins:
						var tip: Vector3 = solved.finMat * e
						var hit: Dictionary = _ray.call(o, tip)
						if hit.is_empty() or absf(hit.normal.y) >= 0.7 or hit.position.y < fgy - 0.02: continue
						# a lip or riser she can stand on top of (within a step, walkable) is ground, not a wall
						var gt: float = get_floor.call(tip.x, tip.z) if get_floor != null else -INF
						var nt: Vector3 = get_normal.call(tip.x, tip.z) if get_normal != null else Vector3.UP
						# (up to 6 cm under that top counts, as the sole lift raises those; a pitched toe tip on a stair tread sits
						# there, and pushing it out of the riser below shoved the planted foot 20 cm back off the step)
						if is_finite(gt) and absf(gt - fgy) < 0.36 and nt.y >= 0.56 and (fst.stepping or tip.y > gt - 0.06) and not (_solid != null and _solid.call(Vector3(tip.x, gt + 0.01, tip.z))): continue
						var nh: Vector3 = hit.normal; nh.y = 0.0
						if nh.length() < 1e-3: continue
						nh = nh.normalized()
						var pv: Vector3 = nh * maxf(0.0, (hit.position - tip).dot(nh))
						if pv.length() > push.length(): push = pv
				# the knee too: walking into a steep rock face the shin leans into it (knee radius 0.04)
				var kd: Vector3 = (solved.ik.mid - hip).normalized()
				for ktip in [solved.ik.mid + kd * 0.05, solved.ik.mid + pelv_fwd * 0.05]:
					var kh: Dictionary = _ray.call(hip, ktip)
					if not kh.is_empty() and absf(kh.normal.y) < 0.7:     # same wall test as the foot: a walkable slope is not a wall
						var knh: Vector3 = kh.normal; knh.y = 0.0
						if knh.length() > 1e-3:
							knh = knh.normalized()
							var kpv: Vector3 = knh * maxf(0.0, (kh.position - ktip).dot(knh)) / maxf(0.3, knh.dot(kh.normal))
							if kpv.length() > push.length(): push = kpv
				if push.length() < 0.002: break
				shift = (shift + push).limit_length(0.40)
				solved = BM.leg(hip, ft + shift, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
			if not fst.stepping and Vector2(shift.x, shift.z).length() > 0.03:
				# a planted foot is not moved more than a slide's worth: it steps out instead
				var fk6 := "L" if side < 0 else "R"
				world_foot_placer.forced[fk6] = maxf(world_foot_placer.forced[fk6], 0.09)
				shift = Vector3.ZERO
				solved = BM.leg(hip, ft, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
			ft += shift
			var same_ground := true
			if get_floor != null:
				var g_a: float = get_floor.call(fst.pos.x, fst.pos.z)
				var g_b: float = get_floor.call(fst.pos.x + shift.x, fst.pos.z + shift.z)
				same_ground = is_finite(g_a) and is_finite(g_b) and absf(g_a - g_b) < 0.03
			if not fst.stepping and same_ground and Vector2(shift.x, shift.z).length() > 0.002:
				# the pushed spot becomes where the foot is planted (the review's root fix): the placer then knows where
				# it stands, so the push is not redone every tick and the foot is not judged out of reach and re-stepped
				var pf_: Variant = world_foot_placer.feet["L" if side < 0 else "R"]
				pf_.planted += Vector3(shift.x, 0, shift.z)
				pf_.cur += Vector3(shift.x, 0, shift.z)
			if shift.length() > 0.002 and get_floor != null:
				# the pushed foot stands on the ground where it now is, not where it was (on a slope the two differ)
				var nfx := fx + shift.x
				var nfz := fz + shift.z
				var g_old: float = get_floor.call(fx, fz)
				var g_new: float = get_floor.call(nfx, nfz)
				var n_new: Vector3 = get_normal.call(nfx, nfz) if get_normal != null else fn
				if is_finite(g_old) and is_finite(g_new) and absf(g_new - floor_here) <= 0.36 and n_new.y >= 0.56:
					var dy := g_new - g_old
					fx = nfx; fz = nfz; fn = n_new; fgy += dy; plane_g += dy
					if absf(dy) > 0.002:
						ft.y += dy
						solved = BM.leg(hip, ft, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
		if not thalassa_exact and get_floor != null:
			# FIX (stress J7): Thalassa pitches the foot about the ankle, so at push-off the toe sinks ~2 cm into the
			# ground. Lift the ankle until the lowest sole point is on the floor (the foot pivots on its toe, heel up).
			# Sole points over ground more than 6 cm off the ankle's ground plane are over a step edge: the wall push handles those.
			# Raising the ankle tilts the shin and with it the foot, so settle in up to four passes.
			# FIX (stress J7 slide): a planted foot also pivots on its contact, not its ankle. Pitching about the ankle
			# swung the ball 5 cm backwards at every push-off; the ball (heel up) or the heel (toe up) is held where it
			# would be with the foot flat, and the ankle moves instead.
			var adj := Vector3.ZERO
			# ROOT (smoothness, jerk 77 000 m/s3 at every lift-off): planted, the ankle is offset so the foot pivots on its
			# ball (heel up); the offset ended the tick the swing began and the ankle jumped 2 cm and back. It is carried
			# into the swing and faded out over its first third
			# (lever 3) ROOT of the walk's thigh going on back after toe-off (furthest back at 67 % of the cycle, people's
			# at ~55 %) and the knee opening again as the swing began: rolled at toe-off the ankle is up to 10 cm ahead of
			# and 9 cm above its flat stand, and fading that out by the clock pulled it back as fast as the swing took it
			# forward (the foot stood still behind her for the swing's first 0.1 s). The swing is the ball's path: the
			# ankle sits where the foot's pitch about its ball puts it, and comes down as the foot unrolls (the rest of
			# the carried offset still fades)
			var roll_w: float = world_foot_placer.foot_w(foot_k) * (1.0 - clampf(rb * 2.0, 0.0, 1.0))
			# (the pitch the ankle could not make, toe up: asked of the solver against what it drew, on the foot's ground.
			# 0 wherever the ankle makes the pitch it is asked, which is every step that lands ahead of her)
			var ps_ask: float = atan2(boot_fwd.dot(fn), boot_fwd.dot(sfw))
			var ps_got: float = atan2(solved.finDir.dot(fn), solved.finDir.dot(sfw))
			pitch_short[foot_k] = maxf(0.0, ps_ask - ps_got - PITCH_SHORT_MIN) if not s.shore_is_airborne else 0.0
			# (the pitch read here is the walk pose's. Coming out of a swim her legs are drawn by the change of mode's own
			# move until they are home (_ml_go), not by this solve: the pitch "drawn" is then not the drawn foot's, and
			# an ankle moved for it sent that move's goal about; at 20 Hz B17 grounding at 22.60 s, a knee 616 deg/s,
			# J138. The share comes in over PITCH_SHORT_IN once her legs are the walk's)
			if pitch_walk:
				if side < 0.0: pitch_short_w = move_toward(pitch_short_w, 0.0 if _ml_busy() else 1.0, sdt / PITCH_SHORT_IN)
				pitch_short[foot_k] *= pitch_short_w
			if fst.stepping and not s.shore_is_airborne and (pivot_carry[foot_k].length() > 1e-4 or roll_w > 0.0):
				adj = _swing_pivot(foot_k, fst.t, fst.toePitch, sfw, roll_w)
				pivot_off[foot_k] = adj
				if adj.length() > 1e-4:
					solved = BM.leg(hip, ft + adj, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
			# (same at take-off into the air: the offset decays over ~0.1 s instead of ending the tick she leaves the ground)
			# (what decays is the offset the foot had as she left the ground: leaving it mid-swing, the planted offset the
			# swing had already faded out came back whole, 12 cm in a tick, B38 at 120 Hz)
			elif s.shore_is_airborne and pivot_off[foot_k].length() > 1e-4:
				pivot_off[foot_k] *= exp(-dt / AIR_PIVOT_S)
				adj = pivot_off[foot_k]
				solved = BM.leg(hip, ft + adj, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
			if fst.stepping or s.shore_is_airborne: plant_fresh[foot_k] = true
			var heel_l := Vector3(0, -0.026 - fd_heel, -0.048 - fd_ank)
			var ball_l := Vector3(0, 0.11 + fd_ball, -0.048 - fd_ank + fd_sole)      # what it rolls over: the toe joint
			var ball_u := Vector3(0, 0.11 + fd_ball, -0.048 - fd_ank)                # and the sole under it
			var flat_ball := Vector2(fx + sfw.x * ball_l.y, fz + sfw.z * ball_l.y)
			var flat_heel := Vector2(fx + sfw.x * heel_l.y, fz + sfw.z * heel_l.y)
			# ROOT (skeleton: toes roll): a planted foot has a toe joint at the ball. Its toes bend back and lie on the
			# ground (_skeleton toe bend), so the rigid toe tip no longer props the ankle up: the ball is the lowest
			# point it rolls over and the heel lifts higher. A swinging foot keeps the whole sole (the toes clear steps).
			# ROOT (smoothness): the whole swing too. Rigid again from 30 % of the swing, the toe end propped the ankle up
			# over any rising ground until touch-down, where it bent again: the ankle dropped 2-4 cm in the landing tick
			var rolls: bool = not thalassa_exact     # (early swing too: the toes leave the ground last, bent; made rigid at lift-off they pushed the ankle up in one tick)
			# (airborne too: at take-off the toes stay bent as she leaves the ground; rigid again they would push the ankle up 5 cm in a tick)
			var pts: Array = sole_pts_planted + sole_pts_toe_bent if rolls else sole_pts
			# (in early swing the rigid toe end still counts where the ground under it rises above the ball's: a
			# tread or riser ahead, which bent toes can't lie on; stress B37)
			# (lever 3a, measured foot: not in the last quarter of the swing, where its toes, 22 mm longer than the stand-in's,
			# met a 60 deg ramp's face and held the landing foot 16 mm up, heel raised, until it dropped flat in the touch-down
			# tick: knee jitter, stress J11 B15 at 120 Hz. The bent toes of the planted foot take that face)
			var rise_pts: Array = [sole_pts[2], sole_pts[5], sole_pts[6]] if (rolls and fst.stepping and not (foot_measured and fst.t > 0.75)) else []
			# (round 5 note: these passes are the last place the drawn ankle is moved after the plan, for what the plan
			# does not model: the rigid toe end of a pitched swinging foot over rising ground, and a planted foot's roll
			# where the ankle's bend-up limit tips it (the pelvis plan now counts that roll, _stance_fold, so the lift no
			# longer runs to its 14 cm cap). Their root is that the placer plans a flat sole's height: a foot that is
			# pitched needs its pitch in the plan (_sole_need takes the footprint level along the landing's plane))
			var low_now := false
			for _pass in 8:
				var lift := 0.0
				var g_ball := INF
				if not rise_pts.is_empty():
					var bq: Vector3 = solved.finMat * ball_l
					g_ball = get_floor.call(bq.x, bq.z)
				for sp_ in pts + rise_pts:
					var q: Vector3 = solved.finMat * sp_
					var gq: float = get_floor.call(q.x, q.z)
					# ROOT (drawn frames, the measured body only: ball 2 cm and ankle 2.4 cm up in the take-off tick of every
					# walking step, MPFB B2 at 120 Hz): the rise points were told from the others by a length of the stand-in's
					# foot (further forward than 0.13 m, between its ball at 0.11 and its toe end at 0.142). The measured
					# foot's toe corners are at 0.127: they were taken for sole points that always count, so the rigid toe end,
					# pitched under the ground at toe-off, lifted the ankle on level ground the tick the foot left it (the
					# toes are bent until then). The rise points are the rigid toe end's by what they are
					if sp_ in rise_pts and not _rises(gq, g_ball, q, plane_g, fn, fx, fz): continue
					# lifted if its ground continues the ankle's ground plane (the toe pitched into the same floor), or if it
					# is at most 6 cm under the ground there (in the air, or with the foothold rejected, the plane is the
					# body's ground, not the foot's). Anything else is a toe in a riser or wall face: the wall push moves it
					# out sideways (lifting would stand her on the step).
					var plane_y := plane_g - (fn.x * (q.x - fx) + fn.z * (q.z - fz)) / maxf(0.3, fn.y)
					if is_finite(gq) and (not is_finite(plane_g) or absf(gq - plane_y) < 0.06 or gq - q.y < 0.06): lift = maxf(lift, gq - q.y)
					# (SWING PLAN: a swinging foot's clearance over other ground, a riser, a tread's edge, is its plan's
					# (foot_placer.gd _sole_need, over the whole sole and the rest of its way). Here a sole point found over a tread
					# was lifted onto it, up to 14 cm in the tick it got there, and looked 2.5 cm ahead for more)
				if fd_sole > 0.0 and rolls:
					# (the toes lie flat on the ground in front of the joint, their sole fd_sole under it)
					# (across the whole width: on a foot rolled a little to its side the outer corner is the low one. The toes turn
					# about the joint only, the foot's own x: their sole faces the ground's normal as far as that lets it)
					var jx: Vector3 = solved.finMat.basis.x.normalized()
					var jn: Vector3 = (fn - jx * fn.dot(jx)).normalized()
					for wj in [0.0, 0.028 + fd_hwt, -0.028 - fd_hwt]:
						var qj: Vector3 = solved.finMat * (ball_l + Vector3(wj, 0, 0)) - jn * fd_sole
						var gj: float = get_floor.call(qj.x, qj.z)
						var pj := plane_g - (fn.x * (qj.x - fx) + fn.z * (qj.z - fz)) / maxf(0.3, fn.y)
						if is_finite(gj) and (not is_finite(plane_g) or absf(gj - pj) < 0.06): lift = maxf(lift, gj - qj.y)
				lift = minf(lift, 0.14 - adj.y)
				var hv := Vector2.ZERO
				var hold_dy := 0.0
				if not fst.stepping and not s.shore_is_airborne:
					var hb_: Vector3 = solved.finMat * heel_l
					var bb_: Vector3 = solved.finMat * ball_l
					# ROOT (smoothness, ramps): which of the two is down is judged against the foot's ground, not in world height.
					# Heel up on a 30 deg ramp the foot is about level in the world: the pivot flipped between ball and heel
					# three times a stance, and the ankle jumped 16 mm each time
					var ball_low: bool = ((solved.finMat * ball_u) - hb_).dot(fn) <= 0.0
					if fd_sole > 0.0:
						# (one contact a tick: chosen again each pass, a boot lying along a slope went to and fro between the two)
						if _pass == 0: low_now = ball_low
						else: ball_low = low_now
					var anchor := flat_ball if ball_low else flat_heel
					if ball_low and fd_sole > 0.0:
						# (the toe joint stands fd_sole over the toes' sole along that sole's normal: on a slope that is to one side)
						var ax: Vector3 = solved.finMat.basis.x.normalized()
						var an: Vector3 = (fn - ax * fn.dot(ax)).normalized()
						anchor += Vector2(an.x, an.z) * fd_sole
					var cur_c := Vector2(bb_.x, bb_.z) if ball_low else Vector2(hb_.x, hb_.z)
					# ROOT (smoothness): the contact stays where it touched down. The pivot was held where it would be with the
					# foot flat on its plant; landing pitched, the ankle was pulled there in the landing tick (3-20 mm)
					if _pass == 0 and plant_fresh[foot_k]:
						plant_off[foot_k] = (cur_c - anchor).limit_length(0.04) if fn.y < 0.985 else Vector2.ZERO     # (on a slope only: on level ground the flat-foot anchor is already where she touched down, and the held offset made an out-of-reach drag in the random run 5 mm worse)
						plant_fresh[foot_k] = false
					# ROOT (girl boots, B35 diagonally down a 30 deg ramp: the planted foot 40 mm in a tick as its heel came up): the
					# two contacts' anchors agree only for a foot whose sole lies in the ground's plane. Across a slope her thick sole
					# does not, and going over from the heel to the ball the foot was put to the other anchor. The contact that takes
					# over is held where it stands
					if _pass == 0 and fd_sole > 0.0:
						if fn.y < 0.985 and plant_pt.has(foot_k) and bool(plant_pt[foot_k].low) != ball_low:
							plant_off[foot_k] = ((plant_pt[foot_k].ball if ball_low else plant_pt[foot_k].heel) - anchor).limit_length(0.06)
					hv = (anchor + plant_off[foot_k] - cur_c).limit_length(PIVOT_REACH - Vector2(adj.x, adj.z).length())
					# ROOT (motion10 r2 reds; the measured body's B14, turning round on a 30 deg ramp: the planted foot's sole
					# 10 mm over the ground at 7.82 s, J121, and 15 mm by the time it stepped; the stand-in's the same, unjudged):
					# the hold moves the ankle over the ground to keep the contact where it touched down (as the foot comes
					# down from its heel strike, and as she spins on its ball: 38 mm in that stance), and it moved it LEVEL.
					# Up the slope the lift above then raised the sole out of the ground; down the slope nothing brought it
					# down (25 mm down a 30 deg ramp: 14 mm of air under the sole). The contact slides on the ground it is on:
					# moved along, it takes that ground's change of height with it, both ways (a walkable slope's only: a
					# tread's edge is no ground to slide down)
					if hold_ground and get_floor != null and hv.length() > 1e-5:
						var g_c0: float = get_floor.call(cur_c.x, cur_c.y)
						var g_c1: float = get_floor.call(cur_c.x + hv.x, cur_c.y + hv.y)
						if is_finite(g_c0) and is_finite(g_c1) and absf(g_c1 - g_c0) <= hv.length() * HOLD_SLOPE_MAX: hold_dy = g_c1 - g_c0
				if lift <= 0.001 and hv.length() < 0.001: break
				adj += Vector3(hv.x, maxf(0.0, lift) + hold_dy, hv.y)
				solved = BM.leg(hip, ft + adj, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
			if fd_sole > 0.0:
				if fst.stepping or s.shore_is_airborne: plant_pt.erase(foot_k)
				else:
					var pb: Vector3 = solved.finMat * ball_l; var ph: Vector3 = solved.finMat * heel_l
					plant_pt[foot_k] = {"low": low_now, "ball": Vector2(pb.x, pb.z), "heel": Vector2(ph.x, ph.z)}
			if _reflex_on():
				# (reflex: stumble) a swinging toe that is in rock anyway (found too late to clear) catches: the limb
				# reflexes answer it (arms flick out, limb_reflex.gd stumble)
				var caught := false
				if fst.stepping and not s.shore_is_airborne and get_floor != null:
					# (only rock that rises above her stance floor counts, and only 1 cm deep: a toe brushing the
					# ground she walks on at toe-off is no stumble)
					var tref: float = fgy if is_finite(fgy) else floor_here
					for tp in [Vector3(0, 0.15 + fd_toe, -0.035 - fd_ank), Vector3(0, 0.11 + fd_ball, -0.046 + fd_line)]:
						var tq: Vector3 = solved.finMat * tp
						var tg: float = get_floor.call(tq.x, tq.z)
						# (above her floor as it carries on under the foot: on a slope the ground a toe's length ahead is 9 cm
						# higher than the ground under the ankle, and every toe-off up a ramp, the toes last to leave the
						# ground, read as a toe caught in rock)
						if slope_gait and is_finite(plane_g): tref = maxf(tref, plane_g - (fn.x * (tq.x - fx) + fn.z * (tq.z - fz)) / maxf(0.3, fn.y))
						if is_finite(tg) and is_finite(tref) and tg - tref > 0.03 and tg - tref < 0.36 and tg - tq.y > 0.01:
							caught = true
				toe_caught[foot_k] = caught
			# FIX (stress J6/J7): a planted foot the leg can no longer reach (the body climbed away from it) was
			# dragged; step it like a clamped one
			var miss: float = solved.ik.eff.distance_to(ft + adj)
			swing_adj = adj
			if not fst.stepping and not s.shore_is_airborne:
				pivot_carry[foot_k] = adj
				pivot_off[foot_k] = adj
				pivot_tp[foot_k] = clampf(fst.toePitch, -FootPlacer.ROCKER_MAX, FootPlacer.WALK_HEEL_STRIKE) - (float(pitch_short[foot_k]) if pitch_drawn else 0.0)
			var fk2 := "L" if side < 0 else "R"
			if not fst.stepping and miss > 0.03:
				# (by the same rule as the box above: what it will still be short of once her hip has come on a double
				# support's time. A foot that landed ahead of the leg's length is where she is going)
				var soon: Dictionary = BM.leg(hip + Vector3(s.shore_vel_xz.x, 0, s.shore_vel_xz.y) * FootPlacer.WALK_PRESWING_S, ft + adj, side, Vector3.DOWN, pelv_fwd, thigh_len, shin_len, leg_opts)
				var ask_m: float = minf(miss, soon.ik.eff.distance_to(ft + adj))
				if ask_m > 0.03: world_foot_placer.forced[fk2] = maxf(world_foot_placer.forced[fk2], ask_m)
		if not thalassa_exact:
			# (SWING PLAN) the placer is told where the swing ankle is drawn (its plan clears the ground there too) and how
			# far the leg left it short (a swing touches down only once the leg has reached its landing)
			var drawn_ok: bool = fst.stepping and not s.shore_is_airborne
			world_foot_placer.swing_gap[foot_k] = maxf(0.0, solved.ik.eff.y - (ft.y + swing_adj.y)) if drawn_ok else 0.0
			if not fst.stepping and not s.shore_is_airborne: knee_lead0[foot_k] = minf(_knee_lead((solved.ik.eff - hip).length(), thigh_len, shin_len), _knee_lead((thigh_len + shin_len) * 0.985, thigh_len, shin_len))
		last_ank[foot_k] = solved.ik.eff.y
		last_stepping[foot_k] = fst.stepping
		return {"ik": solved.ik, "finMat": solved.finMat, "finDir": solved.finDir}
	var leg_l: Dictionary = shore_leg.call(-1.0)
	var leg_r: Dictionary = shore_leg.call(1.0)

	# (motion 10 r2 drawn, B10 / B15 walking into a wall or a 60 deg ramp: fingertips 49 mm, elbow 80-105 mm in a tick)
	# ROOT: how far the arm rests in its neutral was read from this tick's SPEED, and a wall takes the capsule's speed
	# in one tick (1.38 -> 0 m/s): the walking arm (elbow 33-40 deg, swung) was the standing arm (17 deg, plumb) a tick
	# later. An arm has its own inertia: the rest weight is a state, and comes and goes no faster than her legs could
	# change her speed through that band (the motor's land_brake / land_accel over 0.05-0.60 m/s, at the smoothstep's
	# steepest): stops and starts her legs make are drawn as they were
	var rest_goal: float = 1.0 - smoothstep(0.05, 0.60, float(loco.speed))
	if rest_inertia and is_finite(_rest_w) and s.get("config") != null:
		var a_cfg: float = float(s.config.get("land_brake" if rest_goal > _rest_w else "land_accel", 0.0))
		if a_cfg > 0.0: rest_goal = move_toward(_rest_w, rest_goal, 1.5 * a_cfg / 0.55 * dt)
	_rest_w = rest_goal
	var shore_arm := func(side: float) -> Dictionary:
		var sh := shoulder_l if side < 0 else shoulder_r
		var sw: Vector3 = loco.armSwingL if side < 0 else loco.armSwingR
		var walk_u := lerpf(-0.435 + sw.y * 0.65, -0.22 + sw.y * 0.45 + sin(total_time * 1.9 + side) * 0.012, wade_b)
		var run_u := -0.265 + sw.y * 0.55
		var walk_f := lerpf(0.048 + sw.z * 0.92, 0.14 + sw.z * 0.72, wade_b)
		var run_f := 0.165 + sw.z * 1.12
		var walk_l := side * (shoulder_half_w + lerpf(0.058, 0.125, wade_b)) + sw.x
		var run_l := side * (shoulder_half_w + 0.042) + sw.x * 1.15
		var target := chest_pos + (chest_right * lerpf(walk_l, run_l, rb) + (up * lerpf(walk_u, run_u, rb) + chest_fwd * lerpf(walk_f, run_f, rb)))
		var jf: float = jmp.elbowFlare
		var pole := sh + (chest_back * lerpf(lerpf(0.45, 0.72, rb), 0.56, jf) + (chest_right * (side * (lerpf(0.16, 0.26, wade_b) + jf * 0.34)) + up * lerpf(lerpf(-0.46, -0.34, wade_b), -0.30, jf)))
		if not thalassa_exact:
			# ROOT (Gary: arms "look like a dance" running): the hand was placed by an offset from the chest that grew
			# with the swing, so at the front of each swing the arm reached out nearly straight at shoulder height and
			# at the back the elbow stuck out sideways. Arms swing from the shoulder with the elbow held bent: the upper
			# arm pendulums fore and aft, the elbow bends more at the front of the swing than at the back, and the
			# forearm points forward and a little across the body. The hand target comes from those angles (forward
			# kinematics), so the two-bone solve returns exactly that arm. Wading keeps its pose.
			# (motion hybrid lever 1) ROOT of the run's arm a tenth of a cycle late (after the springs' fix): the swing
			# was driven by where the FEET are (stride_diff), and a swinging foot trails its thigh (the knee folds and
			# throws the shin forward last: 0.07 of a cycle in the run, the same in CMU runs). People swing the arm
			# against the opposite THIGH. The placer's foot-driven part of the swing is swapped for the same quantity
			# measured on the thighs just solved (ankle reach along each thigh), so the springs' own perturbations stay.
			var swz: float = sw.z
			var drv = loco.get("armDrive")
			if drv != null and drv.mag > 0.0:
				var fw: Vector3 = drv.fwd
				var reach := thigh_len + shin_len
				var th_d: float = ((leg_l.ik.mid - leg_l.ik.root).dot(fw) - (leg_r.ik.mid - leg_r.ik.root).dot(fw)) * reach / thigh_len
				th_d = clampf(th_d, -0.64, 0.64)
				var corr: float = (th_d - float(drv.diff)) * float(drv.mag) * float(drv.gas) * float(drv.gw) * arm_thigh_drive
				# (the correction is a difference of two leg measures that each jump when she leaves or meets the ground,
				# the feet going to or from their air pose: it changes at most ARM_CORR_RATE, B39 take-off at 120 Hz.
				# A running stride moves it ~1-2 /s, so the swing itself is untouched)
				var ck := "L" if side < 0 else "R"
				if is_finite(arm_corr_prev[ck]): corr = arm_corr_prev[ck] + clampf(corr - arm_corr_prev[ck], -ARM_CORR_RATE * dt, ARM_CORR_RATE * dt)
				arm_corr_prev[ck] = corr
				swz += side * corr
			var ph := clampf(swz / 0.25, -1.0, 1.0)                                          # swing: +1 front, -1 back
			# (critique round 2: the arm must swing through neutral and clearly behind the trunk, in the sagittal
			# plane, mirrored; it swings about the trunk's own axis, not world vertical, or the run's lean puts every
			# position in front)
			# (motion hybrid lever 1) run amplitudes from CMU runs (arm first harmonic 9-29 deg, mean ~21) now that the swing
			# arrives whole and on time: 0.65 / 0.85 had been sized to make up for the lagging springs
			var fl := ph * (lerpf(0.32, 0.36, rb) if ph > 0.0 else lerpf(0.40, 0.46, rb))       # shoulder flexion (rad)
			# (motion hybrid lever 3) while walking or running the swing is people's own shoulder curve at the gait phase
			# (key poses, Overgrowth's way). ROOT of the run's arm still ~0.035 of a cycle behind the thigh it was tied to:
			# the swing was the placer's FOOT signal corrected toward the thigh by a gain, and what the gain missed kept the
			# feet's lateness
			# feet's lateness. People's curve is the upper arm against VERTICAL (in the line of travel); the swing here is
			# about the trunk, so her trunk's lean is added back
			var gk_s = loco.get("gaitKey")
			var gk_w := 0.0
			var fl_key := 0.0
			if gk_s != null and gk_s.w > 0.0:
				gk_w = float(gk_s.w)
				var tu := (raw_neck - waist_pos).normalized()
				var hf := Vector3(-sin(yaw), 0.0, -cos(yaw))
				fl_key = float(gk_s.shoulder.x if side < 0 else gk_s.shoulder.y) + atan2(tu.dot(hf), maxf(0.1, tu.y))
				var m_sh: float = deg_to_rad(lerpf(FootPlacer.GKP.KEYS.walk.shoulderL[0], FootPlacer.GKP.KEYS.run.shoulderL[0], rb))
				ph = lerpf(ph, clampf((float(gk_s.shoulder.x if side < 0 else gk_s.shoulder.y) - m_sh) / 0.34, -1.0, 1.0), gk_w)
			var abd := lerpf(0.06, 0.10, rb)                                                      # out from the side
			var elb := lerpf(lerpf(0.30, 0.50, ph * 0.5 + 0.5), lerpf(0.75, 1.50, ph * 0.5 + 0.5), rb)  # elbow flexion (rad): closes in front, opens well behind (Gary: looser)
			# (motion hybrid lever 3) people's elbow over the gait cycle (CMU: walk ~32 deg, run ~109 deg, held nearly
			# still), the hand-made swing-driven bend (run 0.75-1.50) kept only where the key poses don't own the pose
			var gk = loco.get("gaitKey")
			if gk != null and gk.w > 0.0:
				elb = lerpf(elb, float(gk.elbow.x if side < 0 else gk.elbow.y), float(gk.w))
			# (posture) the swing rests in the neutral arm: standing still the angles are the neutral's, and the swing
			# comes in on top of it with her speed
			var rest_w := 0.0
			if _posture_on():
				rest_w = rest_goal
				fl += NEUTRAL.sh_flex - neutral_trunk_open() * neutral_spine_w
				abd = lerpf(maxf(abd, 0.10), NEUTRAL.sh_abd, rest_w)
				elb = lerpf(elb, NEUTRAL.elbow, rest_w)
			if gk_w > 0.0: fl = lerpf(fl, fl_key, gk_w)     # (lever 3) people's arm, the posture's own offsets included
			# in the air the jump's lift becomes the arms driving up and forward (still bent), reach and flare open them
			var lift_a := clampf(sw.y, -0.1, 0.45)
			fl = lerpf(fl, clampf(ph * 0.4 + lift_a * 1.6, -0.7, 1.0), air_b)
			elb = lerpf(elb, clampf(1.45 - lift_a * 0.4, 1.2, 1.5), air_b)
			abd = lerpf(abd, 0.12 + jf * 0.6 + absf(sw.x) * 0.8, air_b)
			var trunk_up := (raw_neck - waist_pos).normalized()
			var dn := -trunk_up
			if rest_w > 0.0:     # (posture) at rest the arm hangs plumb (gravity), whatever the trunk's lean; the swing is about the trunk
				var plumb := (Basis(chest_right.normalized(), neutral_trunk_open() * neutral_spine_w) * -up).normalized()
				dn = dn.lerp(plumb, rest_w * (1.0 - air_b)).normalized()
			var ua := (Basis(chest_right.normalized(), fl) * dn).normalized()                 # flexion swings it forward (right x down = fwd)
			ua = (Basis(chest_fwd.normalized(), -side * abd) * ua).normalized()                # abduction: out to her side (fwd x down = -right)
			var fwd_perp := (chest_fwd - ua * chest_fwd.dot(ua)).normalized()
			var across := -chest_right * side
			var bend_dir := (fwd_perp + across * lerpf(0.06, 0.14, rb) * maxf(0.0, ph)).normalized()
			if rest_w > 0.0: bend_dir = (bend_dir + across * (NEUTRAL.fore_in * rest_w * (1.0 - air_b))).normalized()     # (posture)
			bend_dir = (bend_dir - ua * bend_dir.dot(ua)).normalized()
			var fa := (ua * cos(elb) + bend_dir * sin(elb)).normalized()
			var elbow := sh + ua * upper_arm_len
			var fk_target := elbow + fa * forearm_len
			var fk_pole := elbow - bend_dir * 0.3 + chest_right * side * 0.05
			var w_fk := clampf(1.0 - wade_b, 0.0, 1.0)
			target = target.lerp(fk_target, w_fk)
			pole = pole.lerp(fk_pole, w_fk)
			# (posture) the angles above are the arm: the reach stop at 96 % bent every elbow to 38 deg or more
			if _posture_on(): return BM.two_bone(sh, target, pole, upper_arm_len, forearm_len, lerpf(0.96, 0.9995, w_fk), lerpf(0.08, 0.0, w_fk), 138.0)
		return BM.two_bone(sh, target, pole, upper_arm_len, forearm_len, 0.96, 0.08, 138.0)
	var arm_l: Dictionary = shore_arm.call(-1.0)
	var arm_r: Dictionary = shore_arm.call(1.0)
	var hand := func(ik: Dictionary, side: float, lag: float) -> Transform3D:
		var fd := BM.nrm(ik.eff - ik.mid)
		var hy := BM.nrm(fd + chest_fwd * lag) if absf(lag) > 0.005 else fd
		var zb := BM.nrm(chest_right * (side * 0.85) + chest_back * 0.35)
		if _posture_on(): zb = BM.nrm(chest_right * (side * cos(NEUTRAL.palm_back)) + chest_fwd * sin(NEUTRAL.palm_back))     # (posture) palm to the thigh, turned a little behind
		var xa := BM.nrm(hy.cross(zb))
		return BM.basis_xf(ik.eff, xa, hy, xa.cross(hy))
	var hand_l_mat: Transform3D = hand.call(arm_l, -1.0, jmp.wristLagL)
	var hand_r_mat: Transform3D = hand.call(arm_r, 1.0, jmp.wristLagR)
	var fore_l := BM.nrm(arm_l.eff - arm_l.mid)
	var torch_o: Vector3 = arm_l.mid.lerp(arm_l.eff, 0.72) + chest_back * 0.035
	var torch_x := BM.nrm(fore_l.cross(chest_back))
	var torch_mat := BM.basis_xf(torch_o, torch_x, fore_l, torch_x.cross(fore_l), 0.85, 0.85, 0.85)
	left_wrist_light_pos = torch_mat * Vector3(0, 0.072, 0)
	left_wrist_light_dir = fore_l
	var breath_scale := 1.0 + b_cen * 0.024 * b_amp
	var cay_b := BM.nrm(raw_neck - waist_pos)
	var cx_b := BM.nrm(cay_b.cross(chest_back))
	var cz := cx_b.cross(cay_b)
	var cx := BM.nrm(cx_b * cos(chest_roll) + cay_b * sin(chest_roll))
	var cay := BM.nrm(cz.cross(cx))
	var chest_mat := BM.basis_xf(chest_pos, cx, cay, cz, breath_scale, 1.0, breath_scale)
	var pay_b := BM.nrm(waist_pos - pelvis_pos)
	var px_b := BM.nrm(pay_b.cross(pelv_back))
	var pz := px_b.cross(pay_b)
	var px := BM.nrm(px_b * cos(total_proll) + pay_b * sin(total_proll))
	var pay := BM.nrm(pz.cross(px))
	var pelvis_mat := BM.basis_xf(pelvis_pos, px, pay, pz)
	var dip: float = jmp.headLookDip
	var gaze: Vector3 = BM.nrm(bo.gazeDirWorld + up * dip) if absf(dip) > 0.004 else bo.gazeDirWorld
	var head_lim := {"maxYaw": 0.96, "minPitch": -0.54, "maxPitch": 0.60, "neckPitchShare": 0.42, "extraRoll": bo.headTiltRad,
		"neckHalflife": 0.095 if bo.get("objectiveFast", false) else 0.24, "walk": true}
	if pw > 0.0: head_lim["neckFwd"] = NEUTRAL.neck_fwd     # (posture) head over the shoulders
	var head := solve_head(sdt, chest_pos, raw_neck, cx_b, cay_b, -cz, gaze, head_lim)
	return {
		"mode": "shore_wade" if wade_b > 0.12 else "shore_walk", "footCenter": ground,
		"neckPos": head.neckPos, "chestPos": chest_pos, "waistPos": waist_pos, "pelvisPos": pelvis_pos,
		"clavicleL": chest_pos.lerp(shoulder_l, 0.45), "clavicleR": chest_pos.lerp(shoulder_r, 0.45),
		"shoulderL": shoulder_l, "shoulderR": shoulder_r, "hipL": hip_l, "hipR": hip_r,
		"bodyRight": w_right, "bodyBack": body_back, "bodyAxisY": up,
		"armL": arm_l, "armR": arm_r, "legL": leg_l, "legR": leg_r,
		"chestMat": chest_mat, "pelvisMat": pelvis_mat, "headMat": head.headMat, "handLMat": hand_l_mat, "handRMat": hand_r_mat, "torchMat": torch_mat,
		"headMotion": {"pos": head.headPos, "fwd": head.headFwd, "neckYaw": head.neckYaw, "neckPitch": head.neckPitch},
		"locomotion": {"gaitMode": "wade" if wade_b > 0.12 else loco.gaitMode, "speed": loco.speed, "stepCount": loco.stepCount,
			"jumpStyle": jmp.style, "jumpCount": jmp.count},
	}

## ikBlendSwimAndWalkPose (rigid bone lengths: re-solves limbs on the blended anchors)
## the waist between pelvis p and chest c, l1 from p and l2 from c, on the side the lerped waist w bends to
static func _blend_waist(p: Vector3, c: Vector3, w: Vector3, l1: float, l2: float) -> Vector3:
	var pc := c - p
	var d := pc.length()
	if d < 1e-4: return w
	var dir := pc / d
	var a := clampf((l1 * l1 - l2 * l2 + d * d) / (2.0 * d), 0.0, d) if d < l1 + l2 else d * l1 / (l1 + l2)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a)) if d < l1 + l2 else 0.0
	var off := (w - p) - dir * (w - p).dot(dir)
	# (no side flip as w crosses the line: under 2 cm off it the bend eases onto the line, where the lengths are within
	# a millimetre anyway, the spine being nearly straight there)
	return p + dir * a + off * (h / maxf(off.length(), 0.02))

func blend_swim_walk(sp: Dictionary, wp: Dictionary, t_raw: float, ground_real := true, get_floor = null, grounded := true, dt := 0.0) -> Dictionary:
	var t := smoothstep(0.0, 1.0, clampf(t_raw, 0.0, 1.0))
	var ml_on := not thalassa_exact and not mode_pitch_fault and not mode_entry_fault and dt > 0.0 and _ml_tp <= 0.0
	if ml_on: _ml_begin(grounded, t_raw, dt)
	var pelvis_pos: Vector3 = sp.pelvisPos.lerp(wp.pelvisPos, t)
	var waist_pos: Vector3 = sp.waistPos.lerp(wp.waistPos, t)
	var chest_pos: Vector3 = sp.chestPos.lerp(wp.chestPos, t)
	var neck_pos: Vector3 = sp.neckPos.lerp(wp.neckPos, t)
	var shoulder_l: Vector3 = sp.shoulderL.lerp(wp.shoulderL, t)
	var shoulder_r: Vector3 = sp.shoulderR.lerp(wp.shoulderR, t)
	var hip_l: Vector3 = sp.hipL.lerp(wp.hipL, t)
	var hip_r: Vector3 = sp.hipR.lerp(wp.hipR, t)
	var ml_shift := Vector3.ZERO
	if ml_on:
		# (motion10 r2, mode legs) her hips are the same state as her legs (they stand up on them): carried on from where
		# they were drawn to the new mode's over ML_T, and her trunk with them
		ml_shift = _ml_pelvis(sp, wp, grounded, dt) - pelvis_pos
		pelvis_pos += ml_shift; waist_pos += ml_shift; chest_pos += ml_shift; neck_pos += ml_shift
		shoulder_l += ml_shift; shoulder_r += ml_shift; hip_l += ml_shift; hip_r += ml_shift
	if not thalassa_exact:
		# FIX (stress J2, B18 at 60 Hz once the stroke followed the breath): lerping two rigid spines that bend apart
		# shortened the pelvis-waist segment up to 22 %; the waist is re-placed so both segments keep their lengths,
		# bent the way the lerp bends it
		waist_pos = _blend_waist(pelvis_pos, chest_pos, waist_pos,
			lerpf(sp.pelvisPos.distance_to(sp.waistPos), wp.pelvisPos.distance_to(wp.waistPos), t),
			lerpf(sp.waistPos.distance_to(sp.chestPos), wp.waistPos.distance_to(wp.chestPos), t))
	var axis_y := BM.nrm(neck_pos - pelvis_pos)
	var back := BM.nrm(sp.bodyBack.lerp(wp.bodyBack, t))
	var right := BM.nrm(axis_y.cross(back))
	var fwd := BM.nrm(right.cross(axis_y))
	if not thalassa_exact:
		fwd = -fwd    # FIX (stress J4/J3): Thalassa's right x axisY is the back, so its blend chest, pelvis and knees faced backwards
	var ortho_back := -fwd
	var cay := BM.nrm(neck_pos - waist_pos)
	var cx := BM.nrm(cay.cross(ortho_back))
	var cz := cx.cross(cay)
	var pay := BM.nrm(waist_pos - pelvis_pos)
	var px := BM.nrm(pay.cross(ortho_back))
	var pz := px.cross(pay)
	var arm := func(sh: Vector3, a_s: Dictionary, a_w: Dictionary) -> Dictionary:
		var tgt: Vector3 = a_s.eff.lerp(a_w.eff, t) + ml_shift
		var pole: Vector3 = sh + (a_s.mid - a_s.root).lerp(a_w.mid - a_w.root, t)
		# (girl shore) at its two ends the blend is one pose and must be as straight as it is: held at 0.96 her trailing arms' elbows bent 30 deg in the tick she touched the ground
		var soft := 4.0 * t * (1.0 - t) if arm_stroke > 0.0 else 1.0
		return BM.two_bone(sh, tgt, pole, upper_arm_len, forearm_len, lerpf(0.9995, 0.96, soft), 0.06 * soft, 138.0)
	var arm_l: Dictionary = arm.call(shoulder_l, sp.armL, wp.armL)
	var arm_r: Dictionary = arm.call(shoulder_r, sp.armR, wp.armR)
	var pd := -pay
	var pf := -pz
	# (motion10 r2, mode legs) each leg's state is stepped once here (the solve below may run again: her knees' support)
	var ml_tg := {}
	if ml_on:
		for sd_: float in [-1.0, 1.0]:
			var hp_: Vector3 = hip_l if sd_ < 0.0 else hip_r
			var mlv: Vector2 = _ml_leg(sd_, hp_, sp.legL if sd_ < 0.0 else sp.legR, wp.legL if sd_ < 0.0 else wp.legR, grounded, dt)
			ml_tg[sd_] = [_ml_tgt, mlv.x]
	var leg := func(hip: Vector3, l_s: Dictionary, l_w: Dictionary, side: float) -> Dictionary:
		var tgt: Vector3 = l_s.ik.eff.lerp(l_w.ik.eff, t)
		var tf := t      # how far the foot is the ground's (its frame, its lift onto the ground)
		if ml_on:
			# (motion10 r2, mode legs) the leg is the new mode's from the tick the mode changes, carried on from where and
			# how fast it was drawn (_ml_leg): no weight between the two generators
			tgt = ml_tg[side][0]; tf = ml_tg[side][1]
		# (swim r11; monkey seed 2001, 13.93 s: falling into the water off the beach's far edge, no ground under her) ROOT of
		# the knee's flip (kneeL 17-27 m/s against the pelvis, twice): the walk pose's ground there is its stand-in, 1.24 m
		# under her eye and trailing it at 18/s, so this lifted her swim legs by up to 0.45 m onto nothing and the folded leg's
		# knee flipped sides. Only a real ground holds the blend's feet up
		var on_ground: bool = not thalassa_exact and wp.has("footCenter") and ground_real
		if on_ground:
			# FIX (stress J6): the swim legs hang ~1.1 m below the eye, below the ground when she crouches or wades
			# out; the blend never puts an ankle under the ground the walk pose stands on
			# (motion 10 r2 drawn, B18 wading out down the beach: the ankle 59 mm up, the knee 87-103 mm, in the tick the
			# blend takes her legs, 11.88 s) ROOT: "the ground the walk pose stands on" was one level plane at the height
			# under her CENTRE (footCenter). On a slope the foot ahead of her going down stands 4-6 cm under that plane, on
			# the beach, where the walk pose had it; the blend stood it up on the plane at once (the ankle held over it
			# here, then the sole lifted onto it below). A foot's ground is the ground under that foot; the plane only
			# where the ground has no answer there
			var g_ft: float = get_floor.call(tgt.x, tgt.z) if (get_floor != null and not blend_plane_fault) else NAN
			tgt.y = maxf(tgt.y, (g_ft if (is_finite(g_ft) and absf(g_ft - float(wp.footCenter.y)) < 0.36) else float(wp.footCenter.y)) + 0.052 + fd_ank)
		var dfs: Vector3 = l_s.get("finDir", pf)
		var dfw: Vector3 = l_w.get("finDir", pf)
		var bopts := {"softReach": 0.992, "softMargin": 0.04, "minFlexDeg": 6.0,
			"maxFlexDeg": 128.0, "kneeOutBias": 0.08, "groundBlend": tf, "groundFwd": BM.nrm(dfs.lerp(dfw, tf)), "groundUp": Vector3.UP}
		# (girl shore) and her foot is the swimming foot until it is the ground's: the solver's own foot pointed it 23 deg further in that same tick
		var foot := func(q: Dictionary) -> Dictionary:
			if arm_stroke > 0.0 and tf > 0.5:      # (knee and boot come over to where the walk has them: solved from the trunk alone they never got there, and the knee leapt 5 cm in the tick the walk took over)
				var e := smoothstep(0.5, 1.0, tf); var ws := _knee_side(l_w.ik, (wp.pelvisMat as Transform3D).basis); var pb_ := Basis(px, pay, pz).orthonormalized().slerp((wp.pelvisMat as Transform3D).basis.orthonormalized(), e)
				var u: Vector3 = ((q.ik.eff as Vector3) - q.ik.root).normalized(); var f := -pb_.z; f = (f - u * f.dot(u)).normalized(); var k := lerpf(_knee_side(q.ik, pb_), ws, e)
				var got: bool = q.ik.get("reached", true)
				q.ik = BM.two_bone(q.ik.root, q.ik.eff, (q.ik.root as Vector3) + f * cos(k) + u.cross(f) * sin(k) + u * 0.3, thigh_len, shin_len, lerpf(0.992, 0.9995, e), 0.04 * (1.0 - e), 128.0)
				q.ik.reached = got
				var fw := _bslerp((q.finMat as Transform3D).basis.orthonormalized(), (l_w.finMat as Transform3D).basis.orthonormalized(), e); q.finMat = Transform3D(fw, q.ik.eff); q.finDir = fw.y
			if arm_stroke <= 0.0 or tf >= 0.6: return q
			var was := _shin_basis(q.ik) * _shin_basis(l_s.ik).transposed() * (l_s.finMat as Transform3D).basis.orthonormalized()
			var fb := _bslerp(was, (q.finMat as Transform3D).basis, smoothstep(0.0, 0.6, tf)); q.finMat = Transform3D(fb, (q.finMat as Transform3D).origin); q.finDir = fb.y
			return q
		var solved: Dictionary = foot.call(BM.leg(hip, tgt, side, pd, pf, thigh_len, shin_len, bopts))
		if on_ground:
			# FIX (stress J6): the swim foot is pointed, so while blending to standing its toe dug into the ground
			# (Route A lever 3a, measured foot) the walk pose's own foot, heel up in its toe-off, digs the rigid plate's toe
			# as deep: that much is the walk's and, late in the blend, is not lifted, or the blend's ankle stood 6 cm over
			# the walk's in the tick it handed over (stress J5 B92/B93 at 120 Hz, the knee 16.5 m/s)
			var w_dig := 0.0
			if foot_measured and l_w.has("finMat") and tf > 0.5:
				for sp_ in sole_pts:
					if (sp_ as Vector3).y <= 0.11 + fd_ball: continue    # (the plate past the ball: the walk's bent toe)
					var q: Vector3 = l_w.finMat * sp_
					# (by the foot's own ground, as the lift below: against the plane a foot standing down the slope from her
					# "dug" by the slope's own fall, and that much of the swim foot's sole was left in the beach)
					var fy_w: float = get_floor.call(q.x, q.z) if get_floor != null else NAN
					if blend_plane_fault or not (is_finite(fy_w) and absf(fy_w - float(wp.footCenter.y)) < 0.36): w_dig = maxf(w_dig, wp.footCenter.y - q.y)
					if is_finite(fy_w): w_dig = maxf(w_dig, fy_w - q.y)
				w_dig *= smoothstep(0.5, 1.0, tf)
			for _pass in (3 if blend_plane_fault else 8):
				var lowest := INF
				for sp_ in sole_pts:
					lowest = minf(lowest, (solved.finMat * sp_).y)
				var lift: float = wp.footCenter.y - lowest
				if get_floor != null:
					# (Route A lever 1b) and the floor under each sole point itself: on a sloping shore the swim leg's foot,
					# trailing the measured girl's longer leg (0.706 m, Thalassa 0.680) further from her, is over ground the
					# walk pose's footCenter plane does not see (stress J7 B18: the sole 10-12 mm into the beach, 60/120 Hz)
					# (and where every sole point has its own ground, that is the foot's ground: not the plane, see above)
					var own := -INF; var all_own: bool = not blend_plane_fault
					for sp_ in sole_pts:
						var q: Vector3 = solved.finMat * sp_
						var fy: float = get_floor.call(q.x, q.z)
						if is_finite(fy) and absf(fy - float(wp.footCenter.y)) < 0.36: own = maxf(own, fy - q.y)
						else: all_own = false
						if is_finite(fy): lift = maxf(lift, fy - q.y)
					if all_own: lift = own
				lift -= w_dig
				if lift <= 0.001: break
				# (motion 10 r2 drawn, B18 at 120 Hz: grounding at 3 m/s with a leg trailing at full stretch, its sole 12-39 mm
				# in the beach for 0.8 s, J7) ROOT: the lift raised the ankle's TARGET, and a target the leg cannot reach is
				# not where the ankle is: raised 4 cm it only turned the stretched leg a degree. The lift is the ankle's own,
				# from where the leg has it
				if not lift_far_fault and solved.ik.has("eff") and not bool(solved.ik.get("reached", true)): tgt = solved.ik.eff
				tgt.y += lift
				solved = foot.call(BM.leg(hip, tgt, side, pd, pf, thigh_len, shin_len, bopts))
		return {"ik": solved.ik, "finMat": solved.finMat, "finDir": solved.finDir}
	var leg_l: Dictionary = leg.call(hip_l, sp.legL, wp.legL, -1.0)
	var leg_r: Dictionary = leg.call(hip_r, sp.legR, wp.legR, 1.0)
	if ml_on and grounded and get_floor != null and ground_real and not mode_leg_time_fault:
		# (motion10 r2 finish; B18 21.05 s: kneeR in the beach for 3 ticks) ROOT: grounding from a swim in the shallows
		# her thighs hang under her, her knees a hand over the slope, and her hips came down onto them: the walk pose's
		# hips are a crouch over feet planted under her, and her own legs are still on their way there (the one state,
		# _ml_leg: 0.6-1.1 s). A knee on the sand holds her hips up (she kneels on it until her leg has come under
		# her): her hips and all above them are lifted by what a knee lacks over the floor, the ankles where they were
		var ksh := 0.0
		for _kp in 3:
			var need := 0.0
			for lg_ in [leg_l, leg_r]:
				var kn: Vector3 = lg_.ik.mid
				var fyk: float = get_floor.call(kn.x, kn.z)
				if is_finite(fyk): need = maxf(need, fyk + ML_KNEE_R - kn.y)
			if need <= 0.001 or ksh >= ML_KNEE_UP: break
			ksh = minf(ML_KNEE_UP, ksh + need * 1.5)
			var up_ := Vector3(0.0, ksh, 0.0)
			leg_l = leg.call(hip_l + up_, sp.legL, wp.legL, -1.0)
			leg_r = leg.call(hip_r + up_, sp.legR, wp.legR, 1.0)
		if ksh > 0.0:
			var up_ := Vector3(0.0, ksh, 0.0)
			pelvis_pos += up_; waist_pos += up_; chest_pos += up_; neck_pos += up_
			shoulder_l += up_; shoulder_r += up_; hip_l += up_; hip_r += up_; ml_shift += up_
			for a_ in [arm_l, arm_r]:
				for q_ in ["root", "mid", "eff"]: a_[q_] = (a_[q_] as Vector3) + up_
	var hb := func(ik: Dictionary, side: float) -> Transform3D:
		if not thalassa_exact:
			# ROOT (drawn checks D2: B17 at 12.27 and 21.8 s, B41 at 4.75 s, both hands turned 41-61 deg in one tick with the
			# reflex idle; it showed once the forearm's stop no longer dragged every hand at FA_RATE): the blend built its
			# own hand frame (the forearm's line and a fixed back), which is neither the swim pose's hand nor the walk
			# pose's, so the hand turned in the one tick the blend took over from the swim pose and again as it handed over
			# to the walk pose. As the chest and pelvis frames below: the hand turns from the swim pose's to the walk
			# pose's (equal to each at the ends), on the blended wrist.
			var hk := "handLMat" if side < 0.0 else "handRMat"
			return Transform3D(Basis(Quaternion(_ortho(sp[hk].basis)).slerp(Quaternion(_ortho(wp[hk].basis)), t)), ik.eff)
		var fd := BM.nrm(ik.eff - ik.mid)
		var zb := BM.nrm(right * (side * 0.65) + ortho_back * 0.55)
		var xa := BM.nrm(fd.cross(zb))
		return BM.basis_xf(ik.eff, xa, fd, xa.cross(fd))
	var chest_b := Basis(cx, cay, cz)
	var pelvis_b := Basis(px, pay, pz)
	if not thalassa_exact:
		# FIX (stress J9 head, brain port): the blend rebuilt the chest and pelvis frames from the lerped joints, without
		# the walk pose's spine twist, chest roll and hip roll. With the brain those carry the curiosity twist and the
		# contrapposto, so the chest swung up to 0.1 rad in the one tick the blend handed over to the walk pose (gwb
		# 0.992). The frames now turn from the swim pose's to the walk pose's (equal to each at the ends).
		chest_b = Quaternion(_ortho(sp.chestMat.basis)).slerp(Quaternion(_ortho(wp.chestMat.basis)), t)
		pelvis_b = Quaternion(_ortho(sp.pelvisMat.basis)).slerp(Quaternion(_ortho(wp.pelvisMat.basis)), t)
	var head_pos: Vector3 = sp.headMat.origin.lerp(wp.headMat.origin, t) + ml_shift
	var hf := BM.nrm(sp.headMotion.fwd.lerp(wp.headMotion.fwd, t))
	var hx := BM.nrm(hf.cross(Vector3.UP))
	var hy := BM.nrm(hx.cross(hf))
	var out := wp.duplicate()
	out.merge({"mode": "swim_wade_blend", "neckPos": neck_pos, "chestPos": chest_pos, "waistPos": waist_pos, "pelvisPos": pelvis_pos,
		"clavicleL": chest_pos.lerp(shoulder_l, 0.45), "clavicleR": chest_pos.lerp(shoulder_r, 0.45),
		"shoulderL": shoulder_l, "shoulderR": shoulder_r, "hipL": hip_l, "hipR": hip_r,
		"bodyRight": right, "bodyBack": ortho_back, "bodyAxisY": axis_y, "armL": arm_l, "armR": arm_r, "legL": leg_l, "legR": leg_r,
		"chestMat": Transform3D(chest_b, chest_pos), "pelvisMat": Transform3D(pelvis_b, pelvis_pos),
		"headMat": BM.basis_xf(head_pos, hx, hy, -hf), "handLMat": hb.call(arm_l, -1.0), "handRMat": hb.call(arm_r, 1.0),
		"torchMat": sp.torchMat, "headMotion": {"pos": head_pos, "fwd": hf, "neckYaw": 0.0, "neckPitch": 0.0}}, true)
	return out

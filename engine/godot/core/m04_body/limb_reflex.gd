## M04 Body, limb reflexes 0.1 (Gary 28 Nov: "add additional brains to hands and feet so everything moves more
## coherently and is context aware of the environment"). Not more brains: reflexes under the one brain. Each hand and
## foot senses the world near it and has quick, local responses; the character brain (character_brain.gd reflex_gate)
## owns attention and decides which may act, which hand leads, and suppresses them. Off when thalassa_exact (the rig
## never builds one), so the golden traces are untouched.
##
## Hands (one leads at a time; both only to break a fall):
##  swim_touch     swimming slowly beside rock, a wall or over the seabed, the near hand reaches out and rests its palm
##                 on the surface (port of Thalassa character-brain.js 5. "tactile hand", the swim glide-brush: the probe
##                 from the shoulder out, ahead and down, notice -> reach -> rest -> withdraw -> cooldown, one hand with
##                 5 cm dominance hysteresis, no touch while spinning; JS left the hand 8 % short of the surface and moving
##                 with a spring, here the palm is placed on it, 5 mm off, and stays where it touched)
##  wall_touch     on land, stopping or turning beside a wall: a light palm on it at chest height (invented)
##  ceiling_brace  on land under a ceiling within a forearm of her head: the hand goes up, a guard under it while she
##                 walks, the palm on it once she stops (invented; the JS 'ceiling_touch' brace mode gave the palm frame)
##  balance        dropping from higher than a jump: both arms out to the sides as the fall speeds up (invented)
##  catch          a hard landing (faster than a 1 m drop): both arms forward and down, then back (invented)
## Feet:
##  fin_clear      swimming over the sand the legs fold away from it: body_rig swim_fold (Mac playtest fix), published here
##  toe_clear      walking, a swing foot that would catch a lip ahead is lifted over it (see body_rig shore_leg, reflex)
##  stumble        the toe catches anyway (found late), or she walks off an edge: both arms flick out a moment
## Always (not a reflex of its own): the fend. Whatever placed a hand, no point of the palm or fingers goes into the
## surface beside it (a soft floor 4 mm off it, smooth in the clearance).
## One hand leads (the one already holding; else the nearer, 5 cm hysteresis); a hand at the far end of its reach hands
## over to the other when that one has the surface 10 cm nearer. A hand far from where the animation has it moves at most
## HAND_VMAX, about the shoulder (direction turned, reach eased), its elbow solved from where this reflex last had it.
## Every weight is a critically damped spring with a rate cap (no step, ever); every target goes through a spring as
## well; contact points are fixed in the world while the palm is on them. All of it sub-steps at 120 Hz, so 20 Hz and
## 120 Hz frames give the same motion.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
## (Route A lever 1) the hand's points are Thalassa's hand's, carried onto the measured hand (body_lengths.gd hand_pt;
## the reflexes are off in thalassa_exact runs)
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")

static var PALM_Z: float = -BodyLengths.hand_pt(Vector3(0, 0, -0.016)).z     # hand frame: the palm's skin along -z (adapters/godot/body_skin.gd palm)
static var PALM_Y: float = BodyLengths.hand_pt(Vector3(0, 0.045, 0)).y       # and the palm's centre along the fingers
const GAP := 0.005           # m: the palm's skin is held this far off the surface
const REACH_IN := 0.84       # share of the arm's length a contact may start at...
const REACH_OUT := 0.92      # ...and is let go past (the solve is exact well inside its straight stop)
const REACH_MIN := 0.17      # m: closer than this the arm would fold up against the chest
const APPROACH := 0.06       # m: the palm comes onto the surface along its normal over the end of the reach
const W_HL_IN := 0.085       # s: weight half-life, reaching
const W_HL_OUT := 0.12       # letting go
const BEND_TURN := 8.0       # rad/s: the most the elbow's bend turns about the arm while a reflex hands it back
const W_RATE := 5.0          # 1/s: the most a hand weight changes (a 0.2 s ease in from rest at the least)
const HAND_VMAX := 1.6       # m/s: and no faster than takes the hand this fast between the animation's hand and the reflex's
const HAND_AMAX := 30.0      # m/s2: nor does it gain speed faster than a quick reach's hand does (to HAND_VMAX in 0.05 s)
const FOOT_W_RATE := 12.0    # 1/s: foot reflexes are quicker
const CONTACT_W := 0.985     # weight at which the palm is on the surface
const NOTICE := 0.22         # s the eyes are on a surface before the hand goes (JS 0.30 at a glide; she is slower here)
const COOLDOWN := 0.55       # s after a touch lets go before the same hand may touch again (JS 0.70)
const TACT_TIPS := 1.05          # rad/s: a hand she sends out to feel tips its fingers toward the ground no faster than this (29 Dec 2026: 65 deg/s when both hands had to come from beside her, with the turn as a whole well inside HAND_TURN_MAX)
const HAND_TURN_MAX := 12.0   # rad/s: and no faster than turns the hand this fast between the animation's frame and the reflex's (690 deg/s: a quick reach's forearm; the fingertips then pass at 2 m/s)
const TGT_HL := 0.07         # s: target smoothing (re-aim, guard -> contact, balance -> catch)
const SUB := 1.0 / 120.0
const BEHIND := 0.14         # m: a touched point this far behind the shoulder (along her travel) is let go
const GUARD_GAP := 0.035     # m: walking under a ceiling, the palm is held this far under it
const SURF := ["swim_touch", "wall_touch", "ceiling_brace"]
## the seabed brush (lever 5 critique fault 6, stress J57): swimming, a hand on the sand is a brush, not a strut. Abzu's
## diver trails or strokes the sand at a shallow angle at glide speed; a palm planted in the world under a gliding body
## swung the forearm in under her chest and stood it there, 13 deg off plumb, and touched again and again. The JS this
## ports never touched the floor at all (its swim probe took walls only, |ny| < 0.38); the floor came in here with a probe
## under the chest. Now the hand reaches ahead to the sand at BRUSH_PLUMB off plumb or not at all (the shoulder too high
## for the arm at that angle: no touch), slides with her (its target kept against her shoulder, not in the world), lifts
## after BRUSH_T, and neither hand brushes the sand again for BRUSH_COOL
const BRUSH_PLUMB := 0.91      # rad (52 deg): the shoulder-to-wrist line at least this far off the sand's normal (J57 45)
const BRUSH_REACH := 0.95     # share of the arm the brush's wrist is put at (elbow ~45 deg)...
const BRUSH_REACH_OUT := 0.97 # ...and let go past (REACH_IN/OUT 0.84/0.92 kept it bent 99 deg)
const BRUSH_T := 0.15          # s down on the sand (with the palm coming down and lifting through 2 cm, ~0.4 s touching; J57 0.5)
const BRUSH_HOVER := 0.07      # m: a seabed hand (the brush) first comes over its spot this far off the sand... (r6: 0.10 lifted the wrist 59-73 mm before the hand-back, J57 60; 0.06 re-touched in B44 at 20 Hz)
const BRUSH_CLEAR_MIN := 0.025  # m: a brushed hand lifts at least this far off the sand before it is handed back
const BRUSH_VDOWN := 0.15      # m/s: ...then comes down onto it this fast (J57 0.30: it had swung down 0.9-2.4 m/s)
const BRUSH_VUP := 0.40        # m/s: and letting go it lifts off the sand before the arm hands back
const TRAILED_COOL := 0.4       # s: ... after a hand has trailed over it behind her: as she slows down she reaches ahead for it
const BRUSH_COOL := 3.3        # s after a brush lets go before either hand brushes the sand again (J57 3.0)
## the tactile touch (rethink lever 2, Gary 11 Dec: contact is sensed, not scripted): slow and near the sand, with the
## stick let go, a hand comes down and rests lightly on it, ahead of her shoulder on a long soft arm, while her body keeps
## its own hover (the shoulder too high for that arm: no touch). A resting palm stays where it touched (she drifts slowly:
## it does not slide); when she drifts so far that the arm stands TOUCH_HOLD_GIVE steeper than it was put down, or runs out
## of reach, it lifts and is put down again ahead, like a hand walking. Off at once past TOUCH_V_OFF or with the stick
## pushed. No motor state: only what she senses.
## How it moves (natural touch round, critique natural_critique.md, Gary 11 Dec 14:48Z "as natural as possible, not
## robotic"; divers steady on the bottom with a fingertip on a long soft arm, never two flat palms in a press-up):
##  - one hand, felt: the brain names the first hand (the nearer, L on a tie); the other follows TOUCH_FOLLOW later, or in
##    TOUCH_ONE of the touches not at all. The two hands are not on one clock (they had every phase change on one tick)
##  - each touch is its own: notice time, place (reach share, angle out of straight ahead), lowering and roll times come
##    from a low-discrepancy sequence on the touch's count and the hand, so no two touches repeat and no two palms mirror,
##    and every tick rate draws the same ones (stress J56)
##  - long soft arm: the palm is put where the arm reaches TOUCH_REACH of its length (elbow 33-43 deg, J78 45), so its angle
##    off plumb follows from how high her shoulder is (TOUCH_ANG), and the elbow hangs up and back, not out
##  - fingertips first: the hand comes over its spot tilted TOUCH_TILT fingertips down, lowers along a minimum-jerk curve
##    over TOUCH_DOWN_T (it went down a constant 0.10 m/s, flat from 15 cm up), and once the fingertips touch the heel rolls
##    down about them over TOUCH_ROLL_T (the wrist gives as it takes the weight); letting go, the heel lifts first
##  - no phantom lift: the hold is judged against the angle the palm was put down at, and never before it is down, nor
##    while she is still (under TOUCH_STILL_V)
const TOUCH_V_ON := 0.18       # m/s: slower than this a hand may come down to rest on the sand...
const TOUCH_V_OFF := 0.26      # ...and past this both come off (J57 0.35)
const TOUCH_STICK := 0.10      # the stick pushed past this: she means to swim, the hands come off
const TOUCH_REACH := Vector2(0.915, 0.935)     # share of the drawn arm the wrist is put at (r5: 0.93-0.95 with the palms under her shoulders laid both arms on one angle off plumb, the fingertip hand riding higher; elbow ~32 deg at rest, soft:
                                             # at 0.955-0.975 it rested at 27 deg and had no room to open 8 deg as she
                                             # pushed off before the arm ran straight, J78; the skeleton pass settles the
                                             # shoulder ~1 cm nearer as she rests)
const TOUCH_REACH_OUT := 0.99  # a resting palm lets go past this share (the arm straight)...
const TOUCH_PUSH_REACH_OUT := 0.998   # ...pushing off it, only once the arm is all the way straight (the push opens it)
const TOUCH_ANG := Vector2(1.085, 1.40)      # rad (62-80 deg): the angle off plumb that reach gives (J57 45, J78 62-78)
const TOUCH_LAT := Vector2(0.03, 0.08)      # m: the palm this far out of its shoulder's line (in .. out), per hand and touch (r5 fault 4: rest near shoulder width)
const TOUCH_HOVER := 0.05      # m: the palm comes over its spot this far up, fingertips down...
const TOUCH_OVER := Vector2(0.85, 0.04)   # weight and m from its spot a tactile hand begins to lower at (and on, once begun)
const TOUCH_TIP_DOWN := 0.80  # (a fingertip hand's share of it)
const TOUCH_DOWN_T := Vector2(0.34, 0.48)    # s: ...lowers onto it along a minimum-jerk curve over this...
const TOUCH_TILT := 0.26       # rad (15 deg): ...tilted this far fingertips down (J78 10 at 3 cm)...
const TOUCH_ROLL_T := Vector2(0.26, 0.34)    # s: ...and the heel rolls down about the fingertips over this (J78 0.15)
const TOUCH_UNROLL_T := 0.15   # s: letting go, the heel lifts first
static var TOUCH_TIP: float = BodyLengths.hand_pt(Vector3(0, 0.106, 0)).y       # m: the fingertips along the fingers from the wrist (body_skin hand blob; FEND_PTS)
const TOUCH_NOTICE := Vector2(1.0, 1.6)      # the eyes' NOTICE scaled by this, per touch (J78 15 % spread; r5: at 0.75-1.35 a spot nearly ahead of her got under 8 deg of head lead in 0.18 s)
const TOUCH_FOLLOW := Vector2(0.15, 0.40)    # s: the second hand notices this long after the first
const TOUCH_ONE := 0.50        # share of touches the second hand stays off (r2 T2: one palm holds her; 0.30 drew "both" 70 %)
const TOUCH_HOLD_GIVE := 0.21  # rad (12 deg): a resting arm this much steeper than it was put down lifts and steps ahead
const TOUCH_STILL_V := 0.02    # m/s: slower than this no resting palm lifts (she is not going anywhere)
const TOUCH_POSE_REACH := 0.97   # the pose's own arm reaches at most this share toward a resting palm (apply)
const TOUCH_SETTLES := 0.016     # m: she still settles this far over the first hand she lays down, however slowly she hangs
const TOUCH_COOL := 0.30       # s between a hand lifting and coming down again
const TOUCH_VUP := 0.80        # m/s: a resting palm lifts this fast when she moves off (still planted as she swam off, the
                               # arm stood at 40 deg for the lift, J57)
## the light rest (natural critique r2 T2: two flat palms propped her like a crab on struts, still for 3.5 s): one palm
## takes her; a second hand that follows rests on its fingertips only, nearer, its elbow soft; a resting hand re-grips
## now and then (the heel lifts a little, or the fingertips), and its heel unloads as her breath and sway lift her off it
const TOUCH_TIP_ROLL := 0.20   # the second hand's roll at most, from TOUCH_TIP_TILT: it rests on its fingertips, tipped
const TOUCH_TIP_TILT := 0.56   # up ~32 deg at rest (its wrist ~4 cm up: its arm 5 deg further off plumb than the palm's, r3 R3)
const TOUCH_TURN_W := 1.0      # weight a tactile hand has turned to its own palm by (a reflex's 0.6): the whole way (29 Dec 2026: by 0.90 it tipped fastest in the middle of the reach, 59 to 65 deg/s)
const TOUCH_TIP_GIVE := 0.09   # rad (5.2 deg): a fingertip hand's wrist yields this much as its fingertips take the load (J78 give 4)
const TOUCH_TIP_TURN := 0.45   # rad/s (26 deg/s): the most a fingertip hand's tilt turns in the air (J78 60 with the arm's)
const TOUCH_TIP_TILT0 := 0.80  # and ~41 deg as its fingertips meet the sand (x0.9 by then): taking her weight it tips down
                               # to TOUCH_TIP_TILT over its roll, so its wrist gives ~10 deg too (J78 give: on TOUCH_TIP_ROLL's
                               # share of a flat palm's curve it tipped 0.4 deg, r3)
const TOUCH_TIP_SWAY := 0.36   # rad of tip tilt per unit of its dip (breath +-0.15 -> +-2.6 deg; a tilt re-grip ~4 deg)
const TOUCH_TIP_REACH := Vector2(0.88, 0.90)  # and its share of the drawn arm (r5: 0.90-0.92 reached 0.998 in the push and let go with the lead hand once the palms rested under her shoulders; a little nearer, the elbow softer; at
                                              # 0.86-0.90 the arm stood under the 62 deg floor and the hand never came)
const TOUCH_REGRIP := Vector2(1.6, 3.0)       # s between a resting hand's re-grips (its own draw each time)
const TOUCH_REGRIP_APART := 0.5   # s at the least between the two hands' re-grip lifts
const TOUCH_REGRIP_T := 0.7    # s a re-grip takes (eased out and back)
const TOUCH_REGRIP_ROLL := 0.42   # a flat palm's heel lifts this share of its roll (5 deg, J78 4)
const TOUCH_REGRIP_LIFT := Vector2(0.003, 0.005)  # m: a re-grip's lift (its own draw; a fingertip hand's palm stays within 2 cm, J50)
const TOUCH_TIP_REGRIP := 0.25    # a fingertip hand tilts this share of its dip in each re-grip (~4 deg)
const TOUCH_PRESS_V := 0.10      # m/s a re-grip's lift comes down at then
const TOUCH_PRESS_RATE := 2.5    # roll/s the heel presses down at as she starts to push off it (~3.5 mm of wrist a 30 Hz frame; 5/s: 6.2 mm)
const TOUCH_TIP_BREATH := 0.54    # and with her breath, either way (+-9 deg; r5: nearer, 0.45 bent 3.3-4.0, 0.55 laid the arms on one angle; r6: with the anatomical elbow pole the forearm follows the hand more, 0.36 bent 2.9-3.9 deg in 2 s; at 0.30 its wrist bent 3.2-3.8 deg in some 2 s windows once the r4 reach landed it further out: at 0.15 on half her rise it moved 0.4 deg a second; at 0.20 its wrist bent 3.5 deg in 2 s)
const TOUCH_CREEP := Vector2(0.003, 0.008)   # m a creeping re-grip puts the hand down on (r3 R3: 0 mm creep in 3.6 s)
const TOUCH_DIP_EASE := 0.05      # s: the heel's lift and press eased (r3 R5: a 12 mm drop in one frame)
const TOUCH_UNLOAD := 0.004    # m: her shoulder this far over its slow mean (1.5 s) takes the weight off the heel (her
                               # breath and sway: the wrist bend follows them, J78 4 deg in 2 s)
const TOUCH_UNLOAD_ROLL := 0.70   # (the heel lifts this share of its roll then: ~9 deg; at 0.50, ~5 deg, the wrist bent 3.9 deg)
## the push off (r2 T1: both palms sprang off the sand on the stick's tick, before the motor's push, 1.1 m/s, together):
## leaving resting palms she pushes off them. They stay on the sand while m02's fingertip push (SUP_PUSH) lifts her, then
## the first hand peels off, heel first, then the other TOUCH_PEEL_LAG later, each lifting at TOUCH_PEEL_V and handed
## back to the stroke once clear of the sand
const TOUCH_PUSH_MAX := 0.40   # s after the stick a palm holds the sand at most (the push is 0.24 s)
const TOUCH_PUSH_AFTER := 0.08 # s after the push the first palm peels at the latest (held on, she was already swimming
                               # over it: a 15 mm slide, J57)
const TOUCH_PUSH_EXT := 0.010  # m: the first palm holds until its arm has lengthened this much (the arm does the pushing:
                               # its elbow opens ~8-10 deg; peeled as the push ended, 4.8 deg, J78)
const TOUCH_PUSH_WAIT := 0.08  # s after the stick the push must have started by (else they peel at once)
const TOUCH_PEEL_LAG := Vector2(0.10, 0.25)
const TOUCH_PEEL_V := 0.30     # m/s
const TOUCH_VUP_GAIN := 1.0    # m/s of lift per m/s of her speed over 0.10 m/s, a peeled hand rising as she moves off
                               # (at most 0.5 m/s against the shoulder off the sand while she is under 0.3 m/s, J78 r2: at
                               # 4.0 it left at 0.73-0.78 m/s at 60/120 Hz; the wrist's 150 mm at 0.3 m/s needs a launch
                               # that gives it the time, critique r3 R2)
const TOUCH_CARRY_T := 0.40    # s off the sand a peeled hand is carried with her at the least before it is handed back
const TOUCH_CARRY_LIFT := 0.13  # m a carried hand rises to over the sand once clear
const TOUCH_CARRY_V := 0.35    # m/s she is swimming off at, past which it goes on along her travel...
const TOUCH_CARRY_REACH := 0.88 # ...to this share of the drawn arm (the pull's start, elbow ~58 deg)...
const TOUCH_CARRY_EXT_V := 0.4  # m/s ...this fast...
const TOUCH_CARRY_MAXR := 0.96 # a lifted tactile hand's wrist at most this share of the drawn arm from its shoulder
const TOUCH_CARRY_EXT_T := 0.25 # s ...reached over this from the peel...
const TOUCH_CARRY_STOP := 0.2   # s ...and stops this long before it is handed back
const TOUCH_CARRY_RELAX := 0.6  # share of its tilt a carried hand lets go of over TOUCH_CARRY_T, its wrist relaxing in
                                # line with the forearm, toward the stroke's hand (r4 R6: it rose as a block, one angle)
const TOUCH_PEEL_CLEAR := 0.05 # m off the sand, the arm hands back to the stroke (its first 0.15 s off the sand a lift only, J78 0.5 m/s)
const SEABED_VMAX := 0.50      # m/s: a seabed hand's own reach about the shoulder, along its path (the brush snatched at
                               # 1.97 m/s in a 0.45 m/s glide; J78 0.9 on the drawn wrist, which adds the swim pose's own
                               # arm, up to 0.3 m/s as she slows, and the skeleton pass's follow-through)
const POSE := ["balance", "catch", "stumble"]

## land gates (m/s, rad/s)
const WALL_SPEED_IN := 0.35
const WALL_SPEED_OUT := 0.65
const WALL_TURN := 0.8
const CEIL_CLEAR := 0.24     # m of headroom under which the hand braces up
const CEIL_STOP := 0.28      # m/s: slower than this the guard becomes a touch
## falls
const BAL_DROP := Vector2(0.80, 1.30)   # m above the landing ground at the top of the arc (a jump peaks at 0.51)
const BAL_VY := Vector2(0.6, 2.2)       # m/s falling
const CATCH_V := Vector2(4.2, 5.0)      # m/s at touch-down (a jump lands at 3.15, a 1 m drop at 4.4, 1.3 m at 5.05)
const CATCH_T := 0.32                   # s the catch is held before the arms come back
## swimming
const SWIM_SPEED_MAX := 1.6

var taken := {}              # per hand 0..1: it trails along something already (feel_along.gd), not this one's to lay down
var sweep := 0.0             # 0..1: her hands are wanted for the scull that turns her (turn_scull.gd): a hand resting on the sand peels at once and is handed over quickly
const SWEEP_CARRY := 0.08    # s it is carried off the sand then (TOUCH_CARRY_T), its hand over no faster than SWEEP_V (m/s, SEABED_VMAX)
const SWEEP_V := 1.8
var fault := ""              # tests: "robotouch" the tactile touch's hands on one clock, palms flat from the start (J78), "strut" the seabed touch planted under her chest (no brush, J57), "reflexpop" weights skip their spring, "palm" the drawn palm placed 3 cm into the surface (after the fend), "leak" the brain is not told she is seated, lying or riding (no suppression: either hand goes to what it senses, as when she is free)

class Hand:
	var kind := ""
	var phase := "idle"      # idle, noticing, reaching, contact, withdrawing, cooldown
	var w := 0.0
	var wv := 0.0
	var wr := 0.0            # 1/s: the rate the weight changed at, last sub-step (see HAND_AMAX)
	var goal := 0.0
	var t := 0.0             # s in this phase
	var cool := 0.0
	var pt := Vector3.ZERO   # surface kinds: the point touched (world); pose kinds: the hand target from the shoulder
	var n := Vector3.UP
	var fing := Vector3.FORWARD
	var guard := false
	var tail := false        # its hand-back is still running out (w not yet 0) under the kind it had: see _begin
	var tail_tact := false   # ... a tactile palm's (the pose's arm holds short, the palm turns by TOUCH_TURN_W), tilted so
	var tail_off := Vector3.ZERO
	var tail_rel := false    # ... whose target is held against the shoulder (a pose kind's)
	var ts := Vector3.ZERO   # smoothed target (world for surface kinds, from the shoulder for pose kinds)
	var tv := Vector3.ZERO
	var ts_init := false
	var pole := Vector3.ZERO
	var pole_nudge := Vector3.ZERO
	var fend_p := Vector3.ZERO     # the fend's push on the pose's hand, and on the drawn one
	var fend_s := Vector3.ZERO
	var fend_pv := 0.0; var fend_sv := 0.0      # m/s: how fast that push grows
	var leaves := 0.0                         # 0..1: it is on its way off a rock
	var ok := [Vector3.INF, Vector3.INF]      # where its palm was a moment ago, clear of the rock (one per pass)
	var by := []                 # [a point of the ground or rock by this hand, its way out], or none (_fend)
	var basis := Basis()     # the target hand frame (palm -z into the surface)
	var tgt := Vector3.ZERO  # the hand origin aimed at this frame (world)
	var contact := false
	var bend_p := Vector3.ZERO    # the last well-defined bend of the arm under the reflex (pose / drawn): an arm the
	var bend_s := Vector3.ZERO    # animation holds nearly straight has no bend of its own to re-solve around
	var mid_p = null         # the elbow this reflex last solved, from the shoulder (pose / drawn): the next solve's
	var mid_s = null         # elbow starts from it, so the animation turning its own elbow fast cannot flip ours
	var base := Basis()      # the target frame its kind and surface give, and that frame carried (_frame_carry), its rate
	var qs = null
	var qw := Vector3.ZERO   # (rad/s), and the elbow's nudge carried the same way
	var nudge_s := Vector3.ZERO
	var nudge_v := Vector3.ZERO
	var turn_p = null        # the turn from the animation's hand frame to the reflex's as last blended (pose / drawn):
	var turn_s = null        # its way round is carried, _turn_carried
	var goal_hold := 0.0     # s into this frame before goal applies (a phase that began between two frames)
	var miss := 0.0          # m the drawn hand fell short of its target last frame (the skeleton's shoulder moved away)
	var reach := INF
	var episode_t := 0.0     # s since this touch began (the eyes lead it)
	var sh_last := Vector3.INF
	var tact := false        # a tactile palm resting on the sand (planted, both hands may)
	var lift := 0.0          # m a seabed hand is held over its spot (BRUSH_HOVER coming down to 0)
	var off_t := 0.0         # s a peeled tactile hand has been off the sand (its lift begun)
	var on_t := 0.0          # s a seabed brush has been on the sand
	var rel := false         # a seabed brush: the target is kept against her shoulder (it slides with her), not in the world
	var notice_t := NOTICE   # s the eyes are on it before this hand goes (a tactile touch: its own)
	var down_t := 0.4        # tactile: s its lowering takes, s its roll takes, s into each
	var roll_t := 0.25
	var low_s := 0.0
	var roll := 0.0          # 0 fingertips down (TOUCH_TILT) .. 1 the palm flat on the sand
	var ang0 := 0.0          # rad off plumb the resting palm was put down at
	var roll_max := 1.0      # tactile: 1 a flat palm, TOUCH_TIP_ROLL a hand on its fingertips
	var rg_wait := 0.0       # s to its next re-grip, its phase (-1 none), how many, and the roll dip / lift it gives now
	var rg_s := -1.0
	var rg_n := 0
	var rg_kind := 0         # this re-grip: 0 a tilt (the heel, or a fingertip hand's tip), 1 a lift, 2 a lift that creeps
	var rg_amp := 1.0
	var rg_from := Vector3.ZERO
	var rg_to := Vector3.ZERO
	var rg_dip := 0.0
	var rg_lift := 0.0
	var rest_y := INF        # its shoulder's height over the sand as it came to rest
	var tilt_off := Vector3.ZERO  # tactile: the wrist's move by the fingertip tilt (laid on after the target's smoothing)
	var anim_eff := Vector3(INF, INF, INF)   # the animation's hand (world), last apply(): where a hand handed back goes
	var tilt_s := -1.0            # tactile fingertip hand: the wrist's tilt as it turns, rate-capped (r4 R5); <0 = unset
	var hold_push := false   # (set each frame) the push off still holds this palm on the sand
	var pressed := false     # (the push off) its heel is down: it presses for the push (out push_hold from then)
	var sh_off := Vector3.ZERO    # the drawn shoulder against the pose's (last frame's skeleton pass), and the drawn arm's length:
	var L_s := 0.0                # a resting palm is placed and held for the arm that is drawn (2.8 cm nearer: elbow 62 not 40)
var hands := {"L": Hand.new(), "R": Hand.new()}
var feet := {"L": {"kind": "", "w": 0.0, "wv": 0.0, "st": 99.0}, "R": {"kind": "", "w": 0.0, "wv": 0.0, "st": 99.0}}
var air := {"on": false, "max_off": 0.0, "vy": 0.0, "catch_t": 99.0, "catch_s": 0.0}
var stumble_t := 99.0
var stumble_s := 0.0
var out := {}
var _prev_yaw := NAN
var trails := 0.0          # 0..1: she cruises and her hands trail behind her (feel_along.gd back; 29 Dec 2026, Gary: "hand should only reach forward when stopping or almost stopping"): none is sent ahead onto the sand
var _brush_cool := 0.0
var _tactile := false
var _tact_ep := 0            # tactile touches so far (each draws its own timing and places)
var _tact_live := false
var _tact_first := ""        # the hand the brain sent first in this touch
var _push_clock := -1.0      # s since the stick was pushed with palms resting (-1: none)
var _push_seen := false      # the motor's push has run
var _peel_at := INF          # _push_clock at which the first hand peels off
var _peel_lead := ""
var _push_end := 0.0         # _push_clock as the motor's push was last seen running
var _push_r0 := 0.0          # m: the first palm's arm (drawn shoulder to wrist) as the push began
var _spd_raw := 0.0
var _sh_pose := {}
var _decel := 0.0            # m/s2 her slowing, smoothed
var _lead := Vector3.ZERO    # m: where her drift will still carry her shoulders (a resting palm is put for where she stops)
var _yaw_rate := 0.0
var _speed := 0.0
## (touch fix, model-agnostic) this body's arm over Thalassa's (body_rig arm_k, 1 on her lengths): the seabed touch was
## tuned in metres on her 0.473 m arm, and the swim arm it takes the hand from and hands it back to lies by arm_k now
## (body_rig arm_place). The touch's ARM-level places go by it too, each x ak where it is used: how far over its spot
## the hand comes in and is carried and lifted clear (TOUCH_HOVER, TOUCH_OVER.y, TOUCH_PEEL_CLEAR, TOUCH_CARRY_LIFT,
## BRUSH_HOVER, BRUSH_CLEAR_MIN), the arm's lengthening that ends the push (TOUCH_PUSH_EXT) and the shoulder's rise that
## unloads the heel (TOUCH_UNLOAD: a rise of the shoulder is a turn of the arm by rise / length). NOT by it: the palm's
## own millimetres on the sand (GAP, TOUCH_REGRIP_LIFT, TOUCH_CREEP: the hand's, lever 1b's hand_pt), TOUCH_LAT (out of
## the shoulder's line: the shoulders' width, 0.131 / 0.132), the reach shares and angles (already the arm's), the wall
## and ceiling kinds (APPROACH, REACH_MIN, BEHIND: not the seabed touch; APPROACH x ak flipped B90's elbow at 20 Hz, J3),
## and the speeds (SEABED_VMAX, HAND_VMAX, BRUSH_V*, TOUCH_*_V: the hand's speed through the water, J78's bands are m/s
## on any body; x ak the reach ran 10 % longer and the fingertips parked 2.6-3.1 mm, J78 5).
## On the measured arm (ak 0.8965), B91c at 20 / 30 / 60 / 120 Hz: park 5.8 / 9.3 / 4.8 / 4.6 -> 6.7 / 10.5 / 6.0 / 5.8 mm
## (5 at least; TOUCH_HOVER), the flat palm's wrist bend in 2 s 5.5 / 5.2 / 4.4 / 3.8 -> 7.2 / 6.0 / 5.1 / 4.6 deg (4 at
## least; TOUCH_UNLOAD: the heel never unloaded through the breath's low half, its shoulder's rise over its mean 3.7 mm
## of the 4 asked)
var ak := 1.0

static func _ss(a: float, b: float, x: float) -> float:
	if absf(b - a) < 1e-9: return 1.0 if x >= b else 0.0
	var u := clampf((x - a) / (b - a), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

static func _proj(v: Vector3, n: Vector3) -> Vector3:
	return v - n * v.dot(n)

## a hand frame: palm (-z) facing away from zp... z = zp, fingers as near yp as the palm allows
static func _frame(yp: Vector3, zp: Vector3) -> Basis:
	var z := zp.normalized()
	var y := yp - z * yp.dot(z)
	if y.length() < 1e-4: y = z.cross(Vector3.RIGHT if absf(z.x) < 0.9 else Vector3.FORWARD)
	y = y.normalized()
	return Basis(y.cross(z), y, z)

## The palm placed on (pt, n), fingers along fing: the hand frame's origin
static func hand_origin(pt: Vector3, n: Vector3, fing: Vector3, gap := GAP) -> Vector3:
	return pt + n * (PALM_Z + gap) - fing * PALM_Y

# ------------------------------------------------------------------ sensing
## swim: the nearest surface a hand could rest on (wall, rock, seabed, a ceiling over her back)
func _sense_swim(side: float, sh: Vector3, fr: Dictionary, env: Dictionary, L: float, holding: bool, walls_only := false) -> Dictionary:
	var ns = env.get("nearest_surface")
	if ns == null: return {}
	var rt: Vector3 = fr.right; var ax: Vector3 = fr.axis; var bel: Vector3 = fr.belly
	var probes := [[sh + rt * (side * 0.24) + fr.look * 0.18 + Vector3(0, -0.14, 0), 0.34],     # the JS probe: out, ahead, down
		[sh + bel * 0.22 + ax * 0.10 + rt * (side * 0.08), 0.32]]                                  # under her chest (seabed)
	var best := {}
	for pr in probes:
		var hit: Dictionary = ns.call(pr[0], pr[1], null)
		if hit.is_empty() or not hit.has("normal"): continue
		var c := {}
		if walls_only and (hit.normal as Vector3).y > 0.7: continue
		if (hit.normal as Vector3).y > 0.7 and fault != "strut": c = _brush_point(side, sh, hit, fr, ns, L, holding)
		else: c = _candidate(side, sh, hit.point, hit.normal, fr.travel, fr, L, holding, "swim_touch")
		if not c.is_empty() and (best.is_empty() or c.reach < best.reach): best = c
	return best

## the seabed brush's point: ahead of her shoulder and a little out, where the arm meets the sand BRUSH_PLUMB off plumb
## (the sand checked there); none while the brush rests (BRUSH_COOL) or where the arm cannot reach it at that angle
func _brush_point(side: float, sh: Vector3, hit: Dictionary, fr: Dictionary, ns, L: float, holding: bool) -> Dictionary:
	if (_brush_cool > 0.0 or trails > 0.5) and not holding: return {}
	return _seabed_point(side, sh, hit, fr, ns, L, holding, BRUSH_PLUMB, fr.travel)

## the tactile touch's palm (TOUCH_*): on the sand ahead of her shoulder and a little out (this touch's own angle out),
## where the arm reaches TOUCH_REACH of its length (this touch's own share), so long and soft; none where that arm would
## stand outside TOUCH_ANG off plumb (her shoulder too high for it, or so low it would lie flat)
func _sense_tactile(side: float, sh: Vector3, fr: Dictionary, env: Dictionary, L: float, holding: bool, k: String) -> Dictionary:
	var ns = env.get("nearest_surface")
	if ns == null: return {}
	var hit: Dictionary = ns.call(sh + Vector3.DOWN * 0.25, 0.40, func(_q, nn): return nn.y > 0.7)
	if hit.is_empty() or not hit.has("normal"): return {}
	# (put for where her glide stops: her shoulder _lead on, or as far toward it as the arm reaches from here)
	# (29 Dec 2026: and hanging all but still she settles forward over it as far as this. A hand laid down that late lay 1 to 2
	# cm too near her: its elbow rested at 49 deg)
	var on := _proj(fr.look, hit.normal); on = on.normalized() if on.length() > 1e-3 else Vector3.ZERO; var glides := _lead + on * (maxf(0.0, TOUCH_SETTLES - _lead.dot(on)) if not _follower(k) else 0.0)
	for f in [1.0, 0.5, 0.0]:
		var c := _touch_at(side, sh, sh + glides * f, hit, fr, ns, L, holding, k)
		if not c.is_empty(): return c
	return {}

func _touch_at(side: float, sh: Vector3, shp: Vector3, hit: Dictionary, fr: Dictionary, ns, L: float, holding: bool, k: String) -> Dictionary:
	var n: Vector3 = hit.normal
	var v: float = (shp - (hit.point as Vector3)).dot(n) - (PALM_Z + GAP)     # the shoulder over the wrist's plane
	var tipped: bool = _follower(k)
	var rr: Vector2 = TOUCH_TIP_REACH if tipped else TOUCH_REACH
	var r: float = L * lerpf(rr.x, rr.y, _tdraw(0, k))
	# (a hand on its fingertips rests tipped up TOUCH_TIP_TILT about them: its wrist rides TOUCH_TIP sin(tilt) higher and a
	# little back, so its reach is laid out from there; laid out as a flat palm's, its shorter reach and higher wrist
	# cancelled and both arms lay on one angle off plumb, 64/64 deg, r3 R3; tipping about the fingertips moves the wrist on
	# toward them, away from her)
	var rise: float = TOUCH_TIP * sin(TOUCH_TIP_TILT) if tipped else 0.0
	var back: float = TOUCH_TIP * (1.0 - cos(TOUCH_TIP_TILT)) if tipped else 0.0
	if v - rise <= 0.05 or v - rise >= r: return {}
	var hd := sqrt(r * r - (v - rise) * (v - rise)) - back
	var a := atan2(hd + back, v - rise)
	if a < TOUCH_ANG.x or a > TOUCH_ANG.y: return {}
	var ahead := _proj(fr.look, n)
	if ahead.length() < 1e-3: ahead = _proj(fr.axis, n)
	var out := _proj(fr.right * side, n)
	if ahead.length() < 1e-3 or out.length() < 1e-3: return {}
	# (out of the shoulder's own line by a drawn few cm, not by an angle: 7-32 deg out over a ~0.5 m reach set the palms
	# 0.54 m apart against 0.24 m shoulders, the left 0.31 m off her midline, a wide push-up, ceiling critique r5 fault 4)
	var lat: float = lerpf(TOUCH_LAT.x, TOUCH_LAT.y, _tdraw(1, k))
	var dist: float = hd + PALM_Y
	var foot: Vector3 = shp - n * ((shp - (hit.point as Vector3)).dot(n))
	var h2: Dictionary = ns.call(foot + ahead.normalized() * sqrt(maxf(0.0, dist * dist - lat * lat)) + out.normalized() * lat + n * 0.04, 0.07, null)
	if h2.is_empty() or not h2.has("normal") or (h2.normal as Vector3).y < 0.7: return {}
	var c := _candidate(side, sh, h2.point, h2.normal, fr.travel, fr, L, holding, "swim_touch", GAP, L * TOUCH_REACH_OUT)
	if c.is_empty(): return {}
	var o := hand_origin(c.pt, c.n, c.fing)
	# (a fingertip hand's wrist, tipped up as far as it comes in, TOUCH_TIP_TILT0, must be in reach from where she is now
	# too: let go at once otherwise)
	if tipped and (o + c.n * TOUCH_TIP * sin(TOUCH_TIP_TILT0) + (c.fing as Vector3) * TOUCH_TIP * (1.0 - cos(TOUCH_TIP_TILT0)) - sh).length() > L * TOUCH_REACH_OUT: return {}
	c.ang = acos(clampf((shp - o).normalized().dot(c.n), -1.0, 1.0))
	if c.ang < TOUCH_ANG.x - 0.06: return {}     # (steeper than that: a strut)
	c.tact = true
	return c

## a tactile touch's own draw j (0..1) for hand k: a low-discrepancy sequence on the count of touches (each touch its own
## timing and place, the hands never mirrored), the same at every tick rate
const _SEQ := [0.6180339887, 0.4142135624, 0.7320508076, 0.2360679775, 0.6457513111, 0.1622776602, 0.3166247904, 0.5825756950]
func _tdraw(j: int, k: String) -> float:
	return fposmod(0.37 + float(_tact_ep + 1) * _SEQ[j] + (0.5 if k == "R" else 0.0), 1.0)

## the push off (TOUCH_PUSH_*, TOUCH_PEEL_*): with palms resting and the stick pushed (slowly: she is not yet swimming), the
## palms hold the sand through m02's fingertip push; then the first hand peels, the other TOUCH_PEEL_LAG later
func _push_off(s, swim: bool, stick: float, spd: float, dt: float) -> void:
	var landed := {}
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		landed[k] = h.tact and h.low_s >= 1.0 and h.phase in ["reaching", "contact"]
	var go: bool = swim and stick >= TOUCH_STICK and spd < TOUCH_V_OFF and not s.sprinting and fault != "robotouch"
	if go and (landed.L or landed.R or _push_clock >= 0.0):
		if _push_clock < 0.0:
			_push_clock = 0.0; _push_seen = false; _peel_at = INF
			_peel_lead = _tact_first if (_tact_first != "" and landed.get(_tact_first, false)) else ("L" if landed.L else "R")
		else: _push_clock += dt
		var pr := _motor_push(s)
		if pr: _push_seen = true; _push_end = _push_clock
		var lh: Hand = hands[_peel_lead]
		var lr: float = (hand_origin(lh.pt, lh.n, lh.fing) + lh.tilt_off - ((_sh_pose.get(_peel_lead, Vector3.ZERO) as Vector3) + lh.sh_off)).length()
		if _push_clock == 0.0: _push_r0 = lr
		var pushed: bool = (_push_seen and not pr and (lr - _push_r0 >= TOUCH_PUSH_EXT * ak or _push_clock - _push_end >= TOUCH_PUSH_AFTER)) or (not _push_seen and _push_clock >= TOUCH_PUSH_WAIT)
		if _peel_at == INF and (pushed or _push_clock >= TOUCH_PUSH_MAX or not lh.tact):
			_peel_at = _push_clock
	else:
		_push_clock = -1.0; _peel_at = INF
	var lag: float = lerpf(TOUCH_PEEL_LAG.x, TOUCH_PEEL_LAG.y, _tdraw(7, "L")) * (1.0 - 0.7 * sweep)
	for k in ["L", "R"]:
		(hands[k] as Hand).hold_push = _push_clock >= 0.0 and _push_clock < _peel_at + (0.0 if k == _peel_lead else lag)
		if not (hands[k] as Hand).hold_push: (hands[k] as Hand).pressed = false

## m02's fingertip push under way (push_t: s left of it; before that was published, _push_t: s into it, -1 none)
static func _motor_push(s) -> bool:
	var pt = s.get("push_t")
	if pt != null: return float(pt) > 0.0
	var p2 = s.get("_push_t")
	return p2 != null and float(p2) >= 0.0

## a tactile hand that comes second, to a palm already resting (it rests on its fingertips)
func _follower(k: String) -> bool:
	return _tact_first != "" and _tact_first != k and (hands[_tact_first] as Hand).tact

## a re-grip's own draw (0..1) for hand k: on the touch count, the hand, and its re-grips so far
func _rdraw(k: String, n: int) -> float:
	return fposmod(0.21 + float(n + 1) * 0.6180339887 + float(_tact_ep) * 0.4142135624 + (0.5 if k == "R" else 0.0), 1.0)

## minimum-jerk ease 0..1
static func _mj(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (10.0 + x * (-15.0 + 6.0 * x))

## a palm's place on the sand: from the shoulder's foot on it, along 'ahead' and a little out, where the shoulder-to-wrist
## line is 'ang' off the sand's normal (the sand checked there); none where the arm cannot reach it at that angle
func _seabed_point(side: float, sh: Vector3, hit: Dictionary, fr: Dictionary, ns, L: float, holding: bool, ang: float, ahead_v: Vector3) -> Dictionary:
	var n: Vector3 = hit.normal
	var v: float = (sh - (hit.point as Vector3)).dot(n) - (PALM_Z + GAP)     # the shoulder over the wrist's plane
	if v <= 0.05: return {}
	var ahead := _proj(ahead_v, n)
	if ahead.length() < 1e-3: ahead = _proj(fr.look, n)
	var out := _proj(fr.right * side, n)
	var dir := (ahead.normalized() * 0.85 + out.normalized() * 0.5).normalized()
	var foot: Vector3 = sh - n * ((sh - (hit.point as Vector3)).dot(n))
	# (a long arm: the angle where the wrist is BRUSH_REACH of the arm from the shoulder, BRUSH_PLUMB the least; at a set
	# 52 deg from a shoulder ~0.2 m up the elbow bent 99 deg, r4 R4)
	ang = maxf(ang, acos(clampf(v / (L * BRUSH_REACH), 0.0, 1.0)))
	var want: Vector3 = foot + dir * (v * tan(ang) + PALM_Y)
	var h2: Dictionary = ns.call(want + n * 0.04, 0.07, null)
	if h2.is_empty() or not h2.has("normal") or (h2.normal as Vector3).y < 0.7: return {}
	var c := _candidate(side, sh, h2.point, h2.normal, fr.travel, fr, L, holding, "swim_touch", GAP, L * BRUSH_REACH_OUT)
	if c.is_empty(): return {}
	var o := hand_origin(c.pt, c.n, c.fing)
	if (sh - o).normalized().dot(c.n) > cos(BRUSH_PLUMB - 0.06): return {}     # (steeper than that: a strut)
	return c

## land: a wall beside or ahead of her shoulder (rays at chest height), the palm at chest height, a little ahead
func _sense_wall(side: float, sh: Vector3, fr: Dictionary, env: Dictionary, L: float, holding: bool) -> Dictionary:
	var ray = env.get("ray")
	if ray == null: return {}
	var rt: Vector3 = fr.right; var fw: Vector3 = fr.fwd
	var o := sh - Vector3.UP * 0.10
	var best := {}
	for d in [rt * side, (rt * side + fw).normalized(), (rt * side * 0.35 + fw).normalized()]:
		var hit: Dictionary = ray.call(o, o + d * 0.62)
		if hit.is_empty() or absf(hit.normal.y) > 0.35: continue
		var n: Vector3 = hit.normal
		var want := sh + fw * 0.12 - Vector3.UP * 0.13
		var q: Vector3 = want - n * (want - hit.position).dot(n)
		var h2: Dictionary = ray.call(q + n * 0.12, q - n * 0.06)     # the wall is really there under the palm
		if h2.is_empty() or (h2.normal as Vector3).dot(n) < 0.95: continue
		var c := _candidate(side, sh, h2.position, h2.normal, fw, fr, L, holding, "wall_touch")
		if not c.is_empty() and (best.is_empty() or c.reach < best.reach): best = c
	return best

## land: a ceiling over her head; the palm on it above the shoulder, a little ahead
func _sense_ceiling(side: float, sh: Vector3, head: Vector3, fr: Dictionary, env: Dictionary, L: float, holding: bool) -> Dictionary:
	var ray = env.get("ray")
	if ray == null: return {}
	var up_hit: Dictionary = ray.call(head, head + Vector3.UP * 0.60)
	if up_hit.is_empty() or up_hit.normal.y > -0.7: return {}
	var clear: float = up_hit.position.y - (head.y + 0.23)     # the skull's top (body_skin head loft)
	if clear > CEIL_CLEAR + (0.04 if holding else 0.0): return {}
	var x: Vector3 = sh + fr.fwd * 0.16 + fr.right * (side * 0.05)
	var hit: Dictionary = ray.call(x, x + Vector3.UP * 0.75)
	if hit.is_empty() or hit.normal.y > -0.7: return {}
	# (walking, the palm is a guard GUARD_GAP under the ceiling, not on it: its reach is judged where it will be. Judged
	# on the surface, the shoulder's dip in her first step off took the held reach 2 mm past REACH_OUT at 120 Hz and the
	# brace let go, while 20 Hz frames stepped over the dip and kept it, stress J56 B93)
	var c := _candidate(side, sh, hit.position, hit.normal, fr.fwd, fr, L, holding, "ceiling_brace", GUARD_GAP if _speed > CEIL_STOP else GAP)
	if not c.is_empty(): c.clear = clear
	return c

## the palm's frame on a surface, and whether the arm can hold it there
func _candidate(side: float, sh: Vector3, pt: Vector3, n: Vector3, along: Vector3, fr: Dictionary, L: float, holding: bool, kind: String, gap := GAP, reach_max := -1.0) -> Dictionary:
	if (sh - pt).dot(n) < 0.04: return {}                       # the surface faces her
	var to := pt - sh
	if to.dot(fr.right) * side < -0.03: return {}               # on her own side
	if to.dot(along) < -0.08: return {}                         # not behind her
	var fing := _fingers(kind, side, sh, pt, n, fr)
	var o := hand_origin(pt, n, fing, gap)
	var reach := (o - sh).length()
	if reach < REACH_MIN or reach > (reach_max if reach_max > 0.0 else L * (REACH_OUT if holding else REACH_IN)): return {}
	return {"kind": kind, "pt": pt, "n": n, "fing": fing, "reach": reach}

## which way the fingers point on the surface: the way she faces, turned towards the line from the shoulder (the
## wrist does not twist past what a hand on a wall does)
func _fingers(kind: String, side: float, sh: Vector3, pt: Vector3, n: Vector3, fr: Dictionary) -> Vector3:
	var pref: Vector3
	match kind:
		"wall_touch": pref = Vector3.UP * 0.55 + fr.fwd * 0.45
		"ceiling_brace": pref = fr.fwd + fr.right * (side * 0.35)
		_: pref = fr.axis + fr.right * (side * 0.25)
	var a := _proj(pref, n)
	var b := _proj(pt - sh, n)
	var f := a.normalized() * 0.6 + (b.normalized() * 0.4 if b.length() > 1e-3 else Vector3.ZERO)
	if f.length() < 1e-3: f = _proj(fr.fwd, n)
	if f.length() < 1e-3: f = n.cross(fr.right)
	return f.normalized()

## where the elbow hangs for a kind: a nudge on the pole (the elbow keeps the bend the arm already has)
static func _kind_nudge(kind: String, side: float, fr: Dictionary, tact: bool, n: Vector3) -> Vector3:
	var side_v: Vector3 = fr.right * side
	match kind:
		"wall_touch": return -Vector3.UP * 0.20 + side_v * 0.08
		"ceiling_brace": return side_v * 0.25 + fr.fwd * 0.06
	return (n * 0.22 - fr.axis * 0.08 - side_v * 0.06) if tact else (-fr.axis * 0.15 + side_v * 0.10)     # (a resting arm's elbow up and back, not out: natural_critique F1)

# ------------------------------------------------------------------ step
## Once a frame, after the rig's steps and before its skeleton pass. Returns the pose with the reflexing arms re-solved.
func step(rig, pose: Dictionary, dt: float, s, env: Dictionary, act_live: bool) -> Dictionary:
	if dt <= 0.0: return pose
	_env = env; _dt = dt; _act = act_live
	var gwb: float = clampf(s.ground_walk_blend, 0.0, 1.0)
	var land := gwb > 0.9 and float(s.wade_blend) < 0.35
	var swim := gwb < 0.15
	_swim = swim
	var airborne: bool = land and s.shore_is_airborne
	var L: float = rig.upper_arm_len + rig.forearm_len
	ak = float(rig.arm_k) if "arm_k" in rig else 1.0
	_breath = clampf(float(rig.call("_breath_wave")), -1.0, 1.0) if rig.has_method("_breath_wave") else 0.0
	if is_finite(_prev_yaw):
		var yr := wrapf(float(s.yaw) - _prev_yaw, -PI, PI) / dt
		_yaw_rate += (yr - _yaw_rate) * (1.0 - exp(-dt / 0.08))
	_prev_yaw = s.yaw
	_brush_cool = maxf(0.0, _brush_cool - dt)
	var spd: float = s.get_speed()
	if dt > 0.0: _decel += (maxf(0.0, (_spd_raw - spd) / dt) - _decel) * (1.0 - exp(-dt / 0.15))
	_spd_raw = spd
	# (her glide still to come: a palm put where her shoulder was at the touch was overrun by 10 cm of glide, the arm folded
	# to 73 deg and stood at 58, J78; with the glide slowing as v/tau, what is left of it is v*tau, tau = v/decel)
	var vh: Vector3 = s.vel if s.get("vel") != null else Vector3.ZERO
	vh.y = 0.0
	var tau: float = clampf(spd / maxf(_decel, 1e-3), 0.0, 1.0) if spd > 0.005 else 0.0
	_lead = vh * tau
	if _lead.length() > 0.10: _lead = _lead.normalized() * 0.10
	var im = s.get("input_mag")
	var stick: float = float(im) if im != null else 0.0
	_tactile = swim and not s.sprinting and stick < TOUCH_STICK and spd < (TOUCH_V_OFF if _tactile else TOUCH_V_ON)
	_speed += (spd - _speed) * (1.0 - exp(-dt / 0.10))
	# frames
	var fr := {}
	if swim and pose.has("bodyBack"):
		fr = {"right": (pose.bodyRight as Vector3).normalized(), "axis": (pose.bodyAxisY as Vector3).normalized(), "belly": -(pose.bodyBack as Vector3).normalized(),
			"look": BM.fwd(s.yaw, s.pitch), "fwd": (pose.bodyAxisY as Vector3).normalized(), "up": -(pose.bodyBack as Vector3).normalized()}
		# which way is "behind her": swimming, along her body; hovering upright, the body's axis is up and a wall
		# beside her at chest height counted as behind (no touch at all while she hovered by it), so the level
		# heading takes over as she slows
		var lh: Vector3 = BM.fwd(s.yaw, 0.0)
		fr.travel = ((fr.axis as Vector3) * _ss(0.25, 0.7, _speed) + lh * (1.0 - _ss(0.25, 0.7, _speed))).normalized()
	else:
		var fw := BM.fwd(s.yaw, 0.0)
		fr = {"right": BM.right(s.yaw), "fwd": fw, "axis": fw, "belly": -Vector3.UP, "look": fw, "up": Vector3.UP, "travel": fw}
	# ---- the fall: arms out as a drop speeds up, a catch when it lands hard
	_step_air(s, land, dt)
	var bal: float = _ss(BAL_DROP.x, BAL_DROP.y, air.max_off) * _ss(BAL_VY.x, BAL_VY.y, -float(air.vy)) if air.on else 0.0
	var cat: float = float(air.catch_s) * (1.0 if air.catch_t < CATCH_T else 0.0)
	stumble_t += dt
	var stu: float = stumble_s * (1.0 if stumble_t < 0.22 else 0.0)
	var urgent := maxf(bal, maxf(cat, stu)) > 0.02
	# ---- what each hand senses
	var cands := {"L": {}, "R": {}}
	var head: Vector3 = (pose.headMat as Transform3D).origin
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		var side := -1.0 if k == "L" else 1.0
		var sh: Vector3 = pose["shoulder" + k]
		var holding := h.phase in ["reaching", "contact"] and h.kind in SURF
		_sh_pose[k] = sh
		var c := {}
		if swim and _tactile and fault != "strut":
			c = _sense_tactile(side, sh + h.sh_off, fr, env, h.L_s if h.L_s > 0.0 else L, holding, k)
			if c.is_empty(): c = _sense_swim(side, sh, fr, env, L, holding, true)     # (walls and rock beside her still)
		elif swim and _speed < SWIM_SPEED_MAX + (0.3 if holding else 0.0) and not s.sprinting:
			c = _sense_swim(side, sh, fr, env, L, holding)
		elif land and not airborne:
			var cc := _sense_ceiling(side, sh, head, fr, env, L, holding)
			if not cc.is_empty(): c = cc
			else:
				var slow := _speed < (WALL_SPEED_OUT if holding else WALL_SPEED_IN) or (absf(_yaw_rate) > WALL_TURN and _speed < 1.0)
				if slow: c = _sense_wall(side, sh, fr, env, L, holding)
		cands[k] = c if float(taken.get(k, 0.0)) <= 0.0 else {}
		if float(taken.get(k, 0.0)) > 0.3: _brush_cool = maxf(_brush_cool, BRUSH_COOL if trails < 0.2 else TRAILED_COOL)      # (it has just felt the sand)
	# ---- the push off (before the brain: while it holds her palms, the touch is still the brain's tactile one)
	_push_off(s, swim, stick, spd, dt)
	# ---- the brain: who may act
	var gate := {"allow": {"L": 1.0, "R": 1.0}, "lead": "", "why": ""}
	var bctx := {"act": "act" if act_live else "", "button": rig.light_button_depression, "stroke": rig.swim_blend if swim else 0.0,
		"mode": "swim" if swim else ("land" if land else "blend"), "yawRate": _yaw_rate, "urgent": urgent,
		"reachL": cands.L.get("reach", INF), "reachR": cands.R.get("reach", INF),
		"holdL": hands.L.phase in ["noticing", "reaching", "contact"], "holdR": hands.R.phase in ["noticing", "reaching", "contact"],
		"heldL": _held_reach(hands.L, pose.shoulderL), "heldR": _held_reach(hands.R, pose.shoulderR), "arm": L,
		"noticeL": hands.L.phase == "noticing", "noticeR": hands.R.phase == "noticing",
		"tactile": (_tactile and (cands.L.get("tact", false) or cands.R.get("tact", false) or hands.L.tact or hands.R.tact)) or _push_clock >= 0.0}
	if fault == "leak": bctx.act = ""     # (planted: seated, lying or riding, the brain is not told)
	if rig.brain.has_method("reflex_gate"): gate = rig.brain.reflex_gate(bctx, dt)
	elif act_live and fault != "leak": gate = {"allow": {"L": 0.0, "R": 0.0}, "lead": "", "why": "act"}
	var sup: String = gate.why
	var gf: String = gate.get("first", "")
	if gf != "": _tact_first = gf
	elif not (hands.L.tact or hands.R.tact): _tact_first = ""
	# ---- each hand's state
	var glance = null
	var glance_w := 0.0
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		var side := -1.0 if k == "L" else 1.0
		var sh: Vector3 = pose["shoulder" + k]
		var allow: float = float(gate.allow[k])
		var c: Dictionary = cands[k] if (allow > 0.5 and (gate.lead == k or gate.lead == "both")) else {}
		# (one hand felt first: the other notices TOUCH_FOLLOW after the brain's first hand went, or this touch not at all)
		if c.get("tact", false) and not h.tact and h.phase in ["idle", "cooldown", "noticing"]:
			var first: String = gate.get("first", "")
			if first != "" and first != k and fault != "robotouch":
				var fh: Hand = hands[first]
				var follow: float = lerpf(TOUCH_FOLLOW.x, TOUCH_FOLLOW.y, _tdraw(5, "L"))
				if not fh.tact or fh.episode_t < follow or _tdraw(6, "L") < TOUCH_ONE: c = {}
		h.cool = maxf(0.0, h.cool - dt)
		h.t += dt
		h.episode_t += dt
		if h.kind in SURF:
			if urgent and allow > 0.5 and h.phase != "withdrawing":
				h.phase = "withdrawing"; h.t = 0.0; h.goal = 0.0
			var tq: bool = h.tact or c.get("tact", false)
			_surface_state(h, {} if urgent else c, allow, (sh + h.sh_off) if tq else sh, (h.L_s if h.L_s > 0.0 else L) if tq else L, fr.travel)
		elif urgent and allow > 0.5:
			var want := "catch" if cat > 0.02 else ("stumble" if stu > 0.02 else "balance")
			if h.kind != want:
				var was_pose := h.kind in POSE
				_begin(h, want, "reaching")
				if not was_pose: h.ts_init = false
			h.goal = cat if want == "catch" else (stu if want == "stumble" else bal)
			_pose_target(h, side, sh, fr, want)
		elif h.kind in POSE:
			h.goal = 0.0
			if h.phase != "withdrawing": h.phase = "withdrawing"; h.t = 0.0
			_pose_target(h, side, sh, fr, h.kind)
			if h.w < 0.02: _begin(h, "", "idle")
		else:
			var tq2: bool = h.tact or c.get("tact", false)
			_surface_state(h, c, allow, (sh + h.sh_off) if tq2 else sh, (h.L_s if h.L_s > 0.0 else L) if tq2 else L, fr.travel)
		if h.phase == "withdrawing" and h.kind in SURF and h.sh_last != Vector3.INF:
			var dsh: Vector3 = sh - h.sh_last
			# letting go, the hand is carried with her (it never stays behind, stretched); a seabed hand only along the sand:
			# carried down with her as she dived again it rode its lift back onto the sand, 0.35 m/s (stress J57, B44)
			if h.rel or h.tact: dsh -= h.n * minf(0.0, dsh.dot(h.n))     # (along the sand, or up off it with her)
			if h.tact and h.lift <= 0.0: dsh = Vector3.ZERO     # (a peeling palm: its fingertips are still on the sand)
			h.pt += dsh
			# (natural critique r3 R1: carried with her without the target's smoothing lag: at 0.3-0.9 m/s the peeled hand
			# trailed 3-6 cm behind its carried point and the forearm hung at 28-32 deg under her)
			if h.tact and h.ts_init: h.ts += dsh
			# (off the sand and she swimming off, the carried hand goes on along her travel toward the swim arm's own reach,
			# TOUCH_CARRY_REACH, and only until TOUCH_CARRY_STOP before its hand-back: lengthened to 0.95 to the last, the
			# swim arm's pull folded it straight back, an elbow flick 55-38-58 deg in 0.2 s, r4 R2)
			if h.tact and h.lift > 0.0 and _spd_raw >= TOUCH_CARRY_V and h.off_t < TOUCH_CARRY_T - TOUCH_CARRY_STOP:
				var Ls: float = h.L_s if h.L_s > 0.0 else L
				var rel: Vector3 = hand_origin(h.pt, h.n, h.fing) + h.n * h.lift - (sh + h.sh_off)
				var want: float = Ls * TOUCH_CARRY_REACH
				var tv: Vector3 = fr.travel - h.n * (fr.travel as Vector3).dot(h.n)
				if rel.length() < want and tv.length() > 1e-3:
					# (its speed eased in over TOUCH_CARRY_EXT_T: at full speed from the peel the elbow opened 166-265 deg/s 0.1 s
					# after the fingertips left once the palms rested under her shoulders, r5)
					var step: float = minf(want - rel.length(), TOUCH_CARRY_EXT_V * _mj(clampf(h.off_t / TOUCH_CARRY_EXT_T, 0.0, 1.0)) * dt)
					h.pt += tv.normalized() * step
					if h.ts_init: h.ts += tv.normalized() * step
			# (and a lifted hand is kept within the drawn arm's reach, drawn in toward her shoulder along the sand: rising off
			# a palm set under her shoulder, its target ran past the straight arm, the elbow held at its 5 deg limit, then
			# bent 5 -> 10 deg in one tick as it came back into reach, 265 deg/s, r5 J78 hand-back)
			if h.tact and h.lift > 0.0:
				var Ls2: float = h.L_s if h.L_s > 0.0 else L
				var rel2: Vector3 = hand_origin(h.pt, h.n, h.fing) + h.n * h.lift + h.tilt_off - (sh + h.sh_off)
				# (touch fix) ROOT of B91d J78 hand-back "R elbow turned 162-197 deg/s 0.34-0.40 s after its fingertips left"
				# (150 at most; main 142 / 146 at 60 / 120 Hz, Thalassa's lengths 102): the hand-back is the weight's ease (W_RATE,
				# 0.2 s) from the carried arm to the swim-off's pull, whose elbow starts at ~60 deg (TOUCH_CARRY_REACH's own note).
				# The carried hand was only ever LENGTHENED to that reach, and only at speed (TOUCH_CARRY_V); one that peeled
				# further out stayed there (B91d's fingertip hand: drawn reach 0.92, elbow 46 deg; main 50, Thalassa's 56), so the
				# hand-back folded the elbow 46 -> 62 deg in 0.13 s. The cap on a carried hand's reach comes in from
				# TOUCH_CARRY_MAXR to the pull's start, TOUCH_CARRY_REACH, over its carry (TOUCH_CARRY_T, eased): it is handed
				# back at the pull's own elbow. B91d 20 / 30 / 60 / 120 Hz: 173 / 159 / 197 / 194 -> 117 / 107 / 137 / 135 deg/s
				var maxr: float = TOUCH_CARRY_MAXR
				if h.phase == "withdrawing": maxr = lerpf(TOUCH_CARRY_MAXR, TOUCH_CARRY_REACH, _mj(clampf(h.off_t / TOUCH_CARRY_T, 0.0, 1.0)))
				var over: float = rel2.length() - Ls2 * maxr
				var inp: Vector3 = rel2 - h.n * rel2.dot(h.n)
				if over > 0.0 and inp.length() > 1e-3:
					var pull: Vector3 = -inp.normalized() * minf(over * rel2.length() / inp.length(), inp.length() * 0.5)
					h.pt += pull
					if h.ts_init: h.ts += pull
		h.sh_last = sh
		# the target frame for surface kinds (locked point, smoothed)
		if h.kind in SURF:
			var gap := GUARD_GAP if h.guard else GAP
			# (a tactile palm comes over its spot at TOUCH_HOVER and lowers from there on its own curve: the approach's 6 cm
			# down the normal at the end of the reach ran into the lowering and flattened its ease, J78)
			h.tgt = hand_origin(h.pt, h.n, h.fing, gap) + h.n * ((0.0 if h.tact else APPROACH * (1.0 - clampf(h.w / CONTACT_W, 0.0, 1.0))) + h.lift + (h.rg_lift if h.tact else 0.0))
			if not h.ts_init: h.ts = (h.tgt - sh) if h.rel else h.tgt; h.tv = Vector3.ZERO; h.ts_init = true; h.qs = null; h.nudge_s = Vector3.INF
			h.base = _frame(h.fing, h.n)
			h.basis = Basis(_frame_carry(h, dt))
			h.tilt_off = Vector3.ZERO
			if h.tact:
				# (fingertips first: the hand tilted fingertips down about its fingertips until it has rolled flat)
				var r_eff: float = clampf(h.roll * h.roll_max - h.rg_dip, 0.0, 1.0)
				# (its tilt eases a little as it comes down, r3 R6: one constant 14.9 deg read pre-shaped; a fingertip hand rests
				# on its fingertips well tipped up, TOUCH_TIP_TILT, so its wrist rides higher and its arm lies apart from the
				# palm's, r3 R3: both arms on one angle)
				var tilt: float
				if h.roll_max < 1.0:
					# (it tips up as the reach takes it and through its lowering, not at once: on TOUCH_TIP_TILT0 from the
					# start it cocked 33 deg in 0.3 s in the air as the weight came in, r4 R5)
					var t_in: float = lerpf(TOUCH_TILT, TOUCH_TIP_TILT0 * (1.0 - 0.10 * _mj(h.low_s)), _mj(0.5 * clampf(h.w, 0.0, 1.0) + 0.5 * h.low_s))
					tilt = lerpf(t_in, TOUCH_TIP_TILT, _mj(h.roll))
					# (taking her weight on its fingertips the wrist gives, TOUCH_TIP_GIVE as its roll comes in: the give J78
					# measured was the backward forearm's, gone with the anatomical pole, r6: 2.8-3.5 deg)
					# (then it firms most of the way back, so the hand rests where it was put: held, the lower wrist laid the two
					# arms on one angle off plumb, J78 rest)
					tilt -= TOUCH_TIP_GIVE * _mj(clampf(h.roll / maxf(h.roll_max, 1e-3), 0.0, 1.0)) * (1.0 - 0.8 * _mj(clampf((h.on_t - 0.3) / 0.8, 0.0, 1.0)))
					# (the wrist turns at a leisurely rate, not as fast as the reach and lowering run: tied to them it cocked
					# 64-101 deg/s in the air at the lowering's start, r4 R5 at most 60 with the arm's own turn on top)
					if h.tilt_s < 0.0: h.tilt_s = TOUCH_TILT
					h.tilt_s = move_toward(h.tilt_s, tilt, (TOUCH_TIP_TURN * clampf(h.w, 0.0, 1.0) if h.roll <= 0.0 else TOUCH_TIP_TURN * 3.0) * _dt)     # (slower while the arm's own turn comes in with w)
					tilt = h.tilt_s + h.rg_dip * TOUCH_TIP_SWAY
				else: tilt = TOUCH_TILT * (1.0 - 0.25 * _mj(h.low_s)) * (1.0 - _mj(r_eff))
				# (carried, the wrist relaxes: the hand turns about the wrist toward the forearm's line, the wrist where it
				# is; turned about the fingertips it drew the wrist 2 cm back, r4 R6)
				var relax: float = 1.0 - TOUCH_CARRY_RELAX * _mj(h.off_t / TOUCH_CARRY_T) if (h.phase == "withdrawing" and h.lift > 0.0) else 1.0
				if fault == "robotouch": tilt = 0.0
				if tilt > 1e-5:
					var ax: Vector3 = h.n.cross(h.fing).normalized()
					var rb := Basis(ax, tilt)
					var tip: Vector3 = h.tgt + h.fing * TOUCH_TIP - h.n * PALM_Z
					# (the tilt's move of the wrist is laid on after the target's smoothing, with the turn of the hand itself:
					# smoothed, the wrist lagged the turn and the fingertips swept 12 mm over the sand as the heel lifted, J57)
					h.tilt_off = tip + rb * (h.tgt - tip) - h.tgt
					# (Route A lever 1b) a resting fingertip hand's tilt never carries its wrist past the arm's reach: its breath
					# and re-grip tilts swing the wrist TOUCH_TIP x the angle, and on the measured hand (0.150 of a 0.424 arm,
					# Thalassa's mitt 0.106 of 0.473) the breath's top rocked it out to 0.991 of the arm, lifting it while she
					# was still (B91c 20 Hz). The arm holds the wrist: the tilt yields there
					if h.roll_max < 1.0 and h.low_s >= 1.0 and h.phase == "contact":
						var shc: Vector3 = sh + h.sh_off
						# (touch fix) ROOT of B91c at 20 Hz J57 "R palm came down at 0.69 m/s" and J78 push "R wrist dropped 38.1 mm in
						# one 30 Hz frame" (t 18.75): this yield's limit was the RESTING let-go reach (TOUCH_REACH_OUT - 0.004 = 0.986)
						# while the push holds the palm to TOUCH_PUSH_REACH_OUT (0.998: the push opens the arm). At the push's top the
						# drawn arm reached 0.4201 of its 0.4241 (0.9906), over the limit, and with the shoulder risen a flatter hand
						# is FURTHER from it (flat 0.4245), so the search below found no tilt within the limit and laid the fingertip
						# hand flat for that one tick (wrist 57 mm down, back up the next; main: 0.4193, a partial yield of 6 mm). The
						# limit is the reach the hand is let go at, the push's while it holds. Drop 38.1 -> 2.7 mm a frame
						var lim: float = (h.L_s if h.L_s > 0.0 else L) * ((TOUCH_PUSH_REACH_OUT if h.hold_push else TOUCH_REACH_OUT) - 0.004)
						# (27 Dec 2026) and when she turns away as she swims off, no tilt is within reach, not even the flat hand: the search
						# then ended at its own floor, flat, for the one tick before the hand let go (wrist 5 cm down, 9 cm up again). Only a
						# flat hand that is within reach is worth yielding to; else the tilt stays and the hand lets go from there
						if (h.tgt + h.tilt_off - shc).length() > lim and (h.tgt - shc).length() <= lim:
							var lo := 0.0
							var hi := tilt
							for _i in 10:
								var mid := 0.5 * (lo + hi)
								if (tip + Basis(ax, mid) * (h.tgt - tip) - shc).length() > lim: hi = mid
								else: lo = mid
							tilt = lo
							h.tilt_off = tip + Basis(ax, tilt) * (h.tgt - tip) - h.tgt
					h.basis = Basis(ax, tilt * relax) * h.basis
			# the elbow keeps the bend the arm already has (no flip); a nudge to where it hangs for this kind
			h.pole_nudge = _kind_nudge(h.kind, side, fr, h.tact, h.n)
			if h.phase in ["noticing", "reaching"] or (h.phase == "contact" and h.episode_t < 0.9):
				glance = h.pt; glance_w = 1.0     # the eyes go to what the hand is going for, before it goes
		h.reach = (h.tgt - sh).length() if h.kind != "" else INF
		# weight: critically damped, rate capped, sub-stepped (a hand far from where the animation has it moves
		# no faster than HAND_VMAX: let go of a wall as the stroke starts, it swung 2.8 m/s and the elbow's plane
		# turned 110 deg in one 20 Hz frame)
		var n_sub := maxi(1, ceili(dt / SUB - 1e-6))
		var hs := dt / n_sub
		var gap_d: float = (_target_world(h, sh) - (pose["arm" + k].eff as Vector3)).length() if h.kind != "" else 0.0
		var vmax := HAND_VMAX
		var path := gap_d
		if h.kind in SURF and (h.rel or h.tact):
			# (a seabed hand: no faster than SEABED_VMAX along the path the hand really takes, _blend_hand's arc, whose two
			# halves each turn at twice the weight's rate: capped on the chord, the brush still snatched at 1.75 m/s, J78)
			vmax = lerpf(SEABED_VMAX, SWEEP_V, sweep)
			var a0: Vector3 = pose["arm" + k].eff
			var b0 := _target_world(h, sh)
			var w0 := clampf(h.w, 0.0, 0.98)
			path = maxf(gap_d, (_blend_hand(sh, a0, b0, w0 + 0.02, h.nudge_s) - _blend_hand(sh, a0, b0, w0, h.nudge_s)).length() / 0.02)
		var w_rate: float = minf(W_RATE, vmax / maxf(path, 1e-3))
		# ROOT (drawn checks D2 at 20 Hz: B92 hand_l 90 deg and hand_r 86, B10 hand_l 90 in one tick; the same 1400 deg/s at
		# any rate): the weight's rate was capped by how fast it MOVES the hand (HAND_VMAX) and by nothing for how fast
		# it TURNS it. Standing by a wall the hand at her thigh is a few cm from its place on the wall and 166 deg from
		# the palm's frame: the weight ran at W_RATE and the frame, turned over the weight's first 0.6, came round in
		# 0.12 s. The weight goes no faster than turns the hand HAND_TURN_MAX (the turn's steepest share of the weight,
		# pose and drawn pass together: 1.9 / the turn's span)
		# (a touch she chooses: a stumble's flick and a fall's catch are startles, as quick as their own weight makes them;
		# slowed, B14's stumble at 20 Hz handed back half-way out and its elbow crossed the arm's line, J3)
		if h.kind in SURF:
			var t_span: float = TOUCH_TURN_W if (h.tact or (h.tail and h.tail_tact)) else 0.6
			if h.w < t_span and h.goal > h.w:     # (a reach; let go, the stroke takes the hand at its own pace)
				var q_rel: Quaternion = (h.turn_p as Quaternion) if h.turn_p != null else _turn_carried(Quaternion((pose["hand" + k + "Mat"] as Transform3D).basis.orthonormalized()), Quaternion(h.basis.orthonormalized()), 0.0, null)
				var t_ang := 2.0 * atan2(Vector3(q_rel.x, q_rel.y, q_rel.z).length(), q_rel.w)
				if t_ang > 1e-3: w_rate = minf(w_rate, HAND_TURN_MAX * t_span / (1.9 * t_ang))
				if h.tact:
					var tips: float = absf(asin(clampf(h.basis.orthonormalized().y.dot(h.n), -1.0, 1.0)) - asin(clampf((pose["hand" + k + "Mat"] as Transform3D).basis.orthonormalized().y.dot(h.n), -1.0, 1.0)))
					if tips > 1e-3: w_rate = minf(w_rate, TACT_TIPS * t_span / (1.9 * tips))

		var tgt_rel := h.kind in POSE or h.rel
		if h.nudge_s == Vector3.INF: h.nudge_s = h.pole_nudge; h.nudge_v = Vector3.ZERO
		for _i in n_sub:
			var g := h.goal if (_i + 0.5) * hs >= h.goal_hold else 0.0
			if fault == "reflexpop":
				h.w = h.goal; h.wv = 0.0
			else:
				var r := BM.Crit.step(h.w, h.wv, g, 0.0, W_HL_IN if g > h.w else W_HL_OUT, hs)
				var nw := clampf(r.x, h.w - w_rate * hs, h.w + w_rate * hs)
				# ROOT (drawn frames, the odd body's B29 in the cave mouth, 8.53 s: the hand from rest to 2.8 m/s against
				# her hips in one tick, fingers 27-36 mm, the elbow 20): the weight's spring eases in from rest, but with a
				# hand half a metre from where it is going the spring's first sub-step (0.030 of the way) is already over
				# the rate cap (0.024): the cap, made to bound the hand's SPEED, ran from the first tick and the ease-in
				# was gone, the hand at full speed at once (100 m/s2). A hand is a mass on an arm: a quick reach gets it
				# to speed over 0.05-0.08 s. The weight's rate grows no faster than moves the hand HAND_AMAX (slowing down
				# is the spring's and the cap's, as it was: a hand stops on what it touches)
				if fault != "handkick":
					var a_w: float = HAND_AMAX / maxf(path, 1e-3)
					nw = h.w + clampf((nw - h.w) / hs, minf(h.wr, 0.0) - a_w * hs, maxf(h.wr, 0.0) + a_w * hs) * hs
				h.wv = (nw - h.w) / hs if absf(nw - r.x) > 1e-9 else r.y
				nw = clampf(nw, 0.0, 1.0)
				if g <= 0.0 and nw < 1e-6: nw = 0.0; h.wv = 0.0      # (run out: not a reflex for seconds more at a millionth of a millimetre)
				h.wr = (nw - h.w) / hs
				h.w = nw
			# the target, smoothed (pose kinds: from the shoulder, so a falling body does not leave it behind)
			# (a hand-back running out, tail, keeps the target it had, in the frame it had it: its kind is gone, and read as
			# a world point a target kept from the shoulder flew off 3 m in two ticks, B44 at 120 Hz J99)
			var goal_t: Vector3 = h.ts if h.tail else ((h.tgt - sh) if tgt_rel else h.tgt)
			for ax in 3:
				var rr := BM.Crit.step(h.ts[ax], h.tv[ax], goal_t[ax], 0.0, TGT_HL, hs)
				h.ts[ax] = rr.x; h.tv[ax] = rr.y
				var rn := BM.Crit.step(h.nudge_s[ax], h.nudge_v[ax], h.pole_nudge[ax], 0.0, TGT_HL, hs)
				h.nudge_s[ax] = rn.x; h.nudge_v[ax] = rn.y
		h.goal_hold = 0.0
		if h.phase == "reaching" and h.kind in SURF and h.w >= CONTACT_W and not h.guard:
			h.phase = "contact"; h.t = 0.0
		h.contact = h.phase == "contact" and h.w >= CONTACT_W and not h.guard and h.lift <= 0.002 and (h.roll >= 1.0 or not h.tact) and _target_world(h, sh).distance_to(h.tgt + h.tilt_off) < 0.003
	var tl: bool = hands.L.tact or hands.R.tact
	if _tact_live and not tl: _tact_ep += 1     # (that touch is over: the next one draws its own)
	_tact_live = tl
	# feet: the swim fold (body_rig swim_fold), toe clearance and the stumble (body_rig shore_leg)
	for k in ["L", "R"]:
		var f: Dictionary = feet[k]
		f.st = float(f.get("st", 99.0)) + dt
		if swim:
			var fold: float = clampf((rig.swim_fold.get(k, Vector2.ZERO) as Vector2).x, 0.0, 1.0)
			f.kind = "fin_clear" if fold > 0.01 else ""
			f.w = fold; f.wv = 0.0
			continue
		if f.kind == "fin_clear": f.kind = ""; f.w = 0.0
		if land and bool(rig.toe_caught.get(k, false)) and not act_live:
			stumble(0.7)
			if f.st > 0.6: f.st = 0.0
		var goal := 0.0
		var kind := ""
		if f.st < 0.22: goal = 1.0; kind = "stumble"
		elif land and not act_live:
			goal = clampf(float(rig.toe_clear.get(k, 0.0)) / 0.05, 0.0, 1.0)
			if goal > 0.0: kind = "toe_clear"
		if kind != "" and (f.kind == "" or f.w < 0.05 or kind == "stumble"): f.kind = kind
		var n_s := maxi(1, ceili(dt / SUB - 1e-6))
		var hs := dt / n_s
		for _i in n_s:
			var r := BM.Crit.step(f.w, f.wv, goal, 0.0, 0.05, hs)
			var nw := clampf(r.x, f.w - FOOT_W_RATE * hs, f.w + FOOT_W_RATE * hs)
			f.wv = (nw - f.w) / hs if absf(nw - r.x) > 1e-9 else r.y
			f.w = clampf(nw, 0.0, 1.0)
		if f.w < 0.01 and goal == 0.0: f.kind = ""
	rig.brain.set("reflex_glance_pos", glance)
	rig.brain.set("reflex_glance_w", glance_w)
	# ("sensed": what each hand has within its reach this tick, whether or not the brain lets it go: the tests' proof that
	# a held-back case had something to hold back, J52)
	var o := {"lead": gate.lead, "suppressed": sup, "glance": glance, "urgent": urgent, "tactile": _tactile,
		"sensed": {"L": String(cands.L.get("kind", "")), "R": String(cands.R.get("kind", ""))}}
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		o[k] = {"kind": h.kind, "phase": h.phase, "w": h.w, "contact": h.contact, "point": h.pt if h.kind in SURF else null,
			"normal": h.n, "guard": h.guard, "target": h.tgt, "tact": h.tact,
			# (r2 T2, for m02 SUP_TONE) how flat a tactile hand lies now (0 on its fingertips at TOUCH_TILT .. 1 flat) and
			# whether it rests on its fingertips only
			"roll": clampf(h.roll * h.roll_max - h.rg_dip * (1.0 if h.roll_max >= 1.0 else 0.5 * h.roll_max), 0.0, 1.0) if h.tact else 0.0, "tip": h.tact and h.roll_max < 1.0,
			"push_hold": h.tact and h.hold_push and (h.pressed or h.roll_max < 1.0), "low": h.low_s if h.tact else 0.0}
		o["foot" + k] = {"kind": feet[k].kind, "w": feet[k].w}
	out = o
	return apply(rig, pose, fr)

## ROOT (drawn checks D1/D2: B94 at 60 Hz, both hands turned 66 deg and the upper arms 50-62 deg in the one tick a fall's
## balance became the landing's catch; the same step wherever a touch re-aims at a new face): a reflex's target is a place,
## a hand frame and an elbow nudge, and only the place was carried through a change of target (TGT_HL: "re-aim, guard ->
## contact, balance -> catch"); the frame and the nudge were set whole in the tick the kind or the sensed face changed,
## with the weight already at 1. Both are carried by the same critically damped spring as the place (the frame in
## rotation-vector form about its goal), set whole only where the place is (ts_init: a reach from rest, at weight 0).
## What is carried is the frame the kind and the surface give (base); a resting palm's own tilt and roll (its eased
## programme, J78) go on top of it as they are.
func _frame_carry(h: Hand, dt: float) -> Quaternion:
	var qg := Quaternion(h.base.orthonormalized())
	if h.qs == null or dt <= 0.0:
		h.qs = qg; h.qw = Vector3.ZERO
		return qg
	var n_sub := maxi(1, ceili(dt / SUB - 1e-6))
	var hs := dt / n_sub
	var y := 4.0 * 0.6931471805599453 / TGT_HL
	var e := exp(-y * hs)
	for _i in n_sub:
		var d := ((h.qs as Quaternion) * qg.inverse()).normalized()
		if d.w < 0.0: d = -d
		var v := Vector3(d.x, d.y, d.z)
		var vl := v.length()
		var j0 := (v / vl) * (2.0 * atan2(vl, d.w)) if vl > 1e-9 else Vector3.ZERO     # the frame's turn off its goal (rad, about its axis)
		var j1 := h.qw + j0 * y
		var off := (j0 + j1 * hs) * e
		h.qw = (h.qw - j1 * y * hs) * e
		var ol := off.length()
		h.qs = ((Quaternion(off / ol, ol) if ol > 1e-9 else Quaternion()) * qg).normalized()
	return h.qs

## A reflex's arm is solved anew each frame (its own bend carried and turned at BEND_TURN, the pole on its anatomical
## side, the reach capped): at no weight that solve is still not the animation's arm, whose elbow a swim stroke swings
## faster than ours follows. So its last END_W of weight is also the share of the solve's elbow that is drawn: it comes
## from and goes back to the animation's own without a step (B93's hand-back 36 mm, B90's 47 mm and 71 deg in a tick,
## whenever the weight was cut). A fend is drawn whole.
const END_W := 0.10
func _end_u(h: Hand, fend: float) -> float:
	if fault == "tailcut": return 1.0
	return maxf(_ss(0.0, END_W, h.w), clampf(fend / 0.004, 0.0, 1.0))

func _end_ease(root: Vector3, mid0: Vector3, ik: Dictionary, u: float) -> void:
	# (the hand is where the reflex's weight put it; only the elbow's turn about the shoulder-hand line is shared out)
	if u >= 1.0: return
	var ax: Vector3 = (ik.eff as Vector3) - root
	if ax.length() < 1e-5: return
	ax = ax.normalized()
	var d1: Vector3 = (ik.mid as Vector3) - root; d1 -= ax * d1.dot(ax)
	var d0: Vector3 = mid0 - root; d0 -= ax * d0.dot(ax)
	if d1.length() < 1e-4 or d0.length() < 1e-4: return
	var ang: float = d1.signed_angle_to(d0, ax)
	ik.mid = root + ((ik.mid as Vector3) - root).rotated(ax, ang * (1.0 - u))

func _tail(h: Hand) -> void:
	if h.kind != "" and h.w >= 1e-4 and fault != "tailcut":
		h.tail = true; h.tail_rel = h.kind in POSE or h.rel; h.tail_tact = h.tact; h.tail_off = h.tilt_off
func _begin(h: Hand, kind: String, phase: String) -> void:
	# (motion 10 r2 drawn, B93 walking on from under the ceiling: the elbow 36 mm in one tick at 9.25 s) ROOT: a hand
	# was "done" at 2 % of its weight (the state machine's threshold, below), and done meant not drawn: what was left
	# of the blend (2 % of the metre between a hanging hand and the ceiling: a centimetre of hand, three of the elbow
	# of a nearly straight arm) and the reflex's own elbow solve were dropped in that tick. The state is free at 2 %;
	# the drawing runs the weight out to nothing on the target it had (tail)
	if kind == "": _tail(h)
	else: h.tail = false
	h.kind = kind; h.phase = phase; h.t = 0.0; h.episode_t = 0.0; h.notice_t = NOTICE; h.off_t = 0.0
	if kind == "": h.goal = 0.0; h.guard = false; h.ts_init = false; h.rel = false; h.tact = false; h.tilt_off = Vector3.ZERO; h.tilt_s = -1.0

## how far the arm reaches to the point a surface hand holds (m; INF when it holds none)
func _held_reach(h: Hand, sh: Vector3) -> float:
	if not (h.phase in ["reaching", "contact"] and h.kind in SURF): return INF
	return (hand_origin(h.pt, h.n, h.fing) + (h.tilt_off if h.tact else Vector3.ZERO) - sh).length()

## surface kinds: idle -> noticing (the eyes) -> reaching -> contact -> withdrawing -> cooldown
func _surface_state(h: Hand, c: Dictionary, allow: float, sh: Vector3, L: float, along: Vector3) -> void:
	match h.phase:
		"idle", "cooldown":
			h.goal = 0.0
			if h.phase == "cooldown" and h.cool <= 0.0 and h.w < 0.02: h.phase = "idle"
			if h.phase == "idle":
				if h.w < 0.02 and h.kind != "": _begin(h, "", "idle")
				if not c.is_empty():
					_begin(h, c.kind, "noticing"); _lock(h, c); h.ts_init = false
					h.tact = c.get("tact", false)
					h.rel = c.kind == "swim_touch" and (c.n as Vector3).y > 0.7 and fault != "strut" and not h.tact
					h.lift = BRUSH_HOVER * ak if h.rel else (TOUCH_HOVER * ak if h.tact else 0.0); h.on_t = 0.0
					h.low_s = 0.0; h.roll = 0.0
					if h.tact:
						var k: String = "L" if h == hands.L else "R"
						h.notice_t = NOTICE * lerpf(TOUCH_NOTICE.x, TOUCH_NOTICE.y, _tdraw(4, k))
						# (a hand coming to its fingertips, tipped up ~41 deg, is lower at their tips through its lowering: on a
						# palm's time its fingertips took 0.52-0.54 s over the last 5 cm, J78 0.50)
						h.down_t = lerpf(TOUCH_DOWN_T.x, TOUCH_DOWN_T.y, _tdraw(2, k)) * (TOUCH_TIP_DOWN if _follower(k) else 1.0)
						h.roll_t = lerpf(TOUCH_ROLL_T.x, TOUCH_ROLL_T.y, _tdraw(3, k))
						h.ang0 = c.get("ang", TOUCH_ANG.x)
						h.roll_max = TOUCH_TIP_ROLL if _follower(k) else 1.0
						h.rg_s = -1.0; h.rg_n = 0; h.rg_dip = 0.0; h.rg_lift = 0.0; h.rest_y = INF
		"noticing":
			h.goal = 0.0
			if c.is_empty() or c.kind != h.kind: _begin(h, "", "idle")
			else:
				_lock(h, c)
				if h.t >= h.notice_t:
					# (the reach starts NOTICE after the first sight, not at the next frame: what is left of this frame
					# is the reach's, so 20 Hz does not start it up to a frame late)
					h.phase = "reaching"; h.t -= h.notice_t
					h.goal = 1.0; h.goal_hold = maxf(0.0, _dt - h.t)
		"reaching", "contact":
			h.goal = 1.0
			# a palm on a surface stays where it touched (the point is in the world) until the arm can no longer hold
			# it there, the point falls behind her, or the brain takes the hand back
			var lost: bool = allow < 0.5
			if h.kind == "ceiling_brace":
				if c.is_empty() or c.kind != h.kind: lost = true     # she walked out from under it
				elif not lost:
					h.guard = _speed > CEIL_STOP
					if h.guard or h.phase == "reaching": _lock(h, c)
			# (a resting palm comes down only once it is over its spot: coming down while the arm still eased across, at 20 Hz
			# it finished that last centimetre on the sand, a 10 mm slide, J57)
			# (a tactile palm follows its spot as she glides on until its fingertips are nearly down, then it stays: over it
			# once the arm is there within 1.5 cm, the lowering's slow start takes the rest)
			if h.tact and h.low_s < 0.75 and not c.is_empty() and c.get("tact", false):
				_lock(h, c); h.ang0 = c.ang
			# (a tactile hand begins to lower as it comes over its spot, within TOUCH_OVER, the lowering's slow start taking the
			# rest: waiting until within 1.5 cm at 0.97 weight it parked 54-58 mm up for 0.37 s, r4 R5)
			var over: bool = h.w >= 0.95 if h.rel else ((h.low_s > 0.0 or (h.w >= TOUCH_OVER.x and _target_world(h, sh).distance_to(h.tgt + h.tilt_off) < TOUCH_OVER.y * ak)) if h.tact else (h.w >= 0.99 and _target_world(h, sh).distance_to(h.tgt + h.tilt_off) < 0.004))
			if h.tact and over:
				# (over its spot: down onto the sand on a minimum-jerk curve, fingertips first, then the heel rolls down)
				h.low_s = minf(1.0, h.low_s + _dt / h.down_t)
				h.lift = TOUCH_HOVER * ak * (1.0 - _mj(h.low_s))
				if h.low_s >= 1.0:
					h.roll = minf(1.0, h.roll + _dt / (h.roll_t * maxf(h.roll_max, 0.5)))
					h.on_t += _dt
					# (touch fix) ROOT of B91d J78 push "R wrist dropped 7.1 mm in one 30 Hz frame" at 120 Hz (most 7.07; 5.1 /
					# 6.3 / 6.7 at 20 / 30 / 60: a step, so its rate grows with the tick rate; Thalassa's lengths 4.9 of 5.0): on the
					# tick the push lets a fingertip hand go (not tactile, not held) its rest life ran once more, now with no hold,
					# and eased its held tilt toward the breath's (0.096 -> 0.054 in one 120 Hz tick), and the next tick it was
					# withdrawing, which keeps the tilt it has. A hand being let go has no rest life. 4.4-4.5 at all four rates
					if h.roll >= 1.0 and (_tactile or h.hold_push): _rest_life(h, sh, c)
			elif h.rel and over:
				h.lift = maxf(0.0, h.lift - BRUSH_VDOWN * _dt)     # (over its spot: now down onto the sand, slowly)
				if h.lift <= 0.0: h.on_t += _dt
			if h.kind == "ceiling_brace": pass
			elif h.tact:
				# (the tactile palm rests where it touched; off when she means to move, and stepped ahead once it is down and
				# her drift stands the arm TOUCH_HOLD_GIVE steeper than it was put down at: never before it is down, nor while
				# she is still. Judged against a fixed 49 deg the moment it came down, her drift during the lowering lifted it
				# 7 mm short of the sand while she was still, natural_critique F6)
				if not _tactile and not (h.hold_push and h.low_s >= 1.0): lost = true
				elif not _tactile: pass     # (pushing off it)
				elif h.roll >= 1.0 and _spd_raw >= TOUCH_STILL_V:
					var o2 := hand_origin(h.pt, h.n, h.fing) + h.tilt_off     # (where the wrist is: a fingertip hand's rides up)
					if acos(clampf((sh - o2).normalized().dot(h.n), -1.0, 1.0)) < h.ang0 - TOUCH_HOLD_GIVE: lost = true
			elif h.rel:
				# (the seabed brush: it slides with her on the point the arm meets the sand at its angle, and lifts after
				# BRUSH_T on it or once there is no such point)
				if c.is_empty() or c.kind != h.kind or (c.n as Vector3).y <= 0.7: lost = true
				elif not lost: _lock(h, c)
				if h.on_t >= BRUSH_T: lost = true
			elif not lost and h.phase == "reaching" and h.t < 0.12 and not c.is_empty() and c.kind == h.kind:
				_lock(h, c)     # the first moment of the reach still aims at the freshest point
			var o := hand_origin(h.pt, h.n, h.fing, GUARD_GAP if h.guard else GAP)     # (where the palm is held)
			if h.tact and h.low_s >= 1.0: o += h.tilt_off     # (and, down, its wrist tipped up about the fingertips: last frame's)
			var d := (o - sh).length()
			if d > L * ((TOUCH_PUSH_REACH_OUT if h.hold_push else TOUCH_REACH_OUT) if h.tact else (BRUSH_REACH_OUT if h.rel else REACH_OUT)) or d < REACH_MIN * 0.8 or (h.pt - sh).dot(along) < -BEHIND: lost = true
			if h.miss > 0.008 and h.w > 0.9: lost = true     # the drawn arm cannot hold it there (follow-through moved the shoulder)
			if lost:
				h.phase = "withdrawing"; h.t = 0.0; h.goal = 0.0
				if h.rel: _brush_cool = BRUSH_COOL
				# (a seabed hand holds its weight until it is off the sand, from this very frame: dropping it at once let the arm
				# ease 10 mm across the sand in one 20 Hz frame before the lift began, J57)
				if h.rel or h.tact: h.goal = 1.0
		"withdrawing":
			h.goal = 0.0
			if h.tact:
				# (peeling off: the heel lifts first, the fingertips last, then the hand lifts at TOUCH_PEEL_V and is handed
				# back to the stroke once clear; swimming off fast it lifts at TOUCH_VUP)
				if h.rg_dip > 0.0 and h.roll_max >= 1.0:     # (a fingertip hand's dip is a tilt of its own: kept as it lifts)     # (r3 R5: the heel's lift folded into the roll, no drop as it is let go)
					h.roll = clampf((h.roll * h.roll_max - h.rg_dip) / h.roll_max, 0.0, 1.0); h.rg_dip = 0.0
				h.lift += h.rg_lift; h.rg_lift = 0.0
				h.roll = maxf(0.0, h.roll - _dt / (TOUCH_UNROLL_T * (1.0 - 0.5 * sweep)))
				if h.roll <= 0.25 or _spd_raw >= TOUCH_V_OFF or h.lift > 0.0:
					# (clear of the sand it rises no more: the arm hands it back to the stroke; rising on as well, the two
					# added to 0.6 m/s off the sand, J78 0.5)
					var top: float = TOUCH_CARRY_LIFT * ak if (_spd_raw >= TOUCH_V_OFF or h.t >= TOUCH_UNROLL_T + 0.15) else TOUCH_PEEL_CLEAR * ak     # (then on up, carried with her: r3 R1 wrist 150 mm; at BRUSH_HOVER 0.10 it topped out 146 mm)
					# (rising as fast as she moves off: she leaves at 5 m/s2 as the second palm peels, and at a set 0.3 m/s it was
					# 120 mm up as she passed 0.3 m/s, the forearm hanging under her, r3 R1)
					var vup: float = (1.0 + sweep) * maxf(TOUCH_PEEL_V + TOUCH_VUP_GAIN * maxf(0.0, _spd_raw - 0.10), TOUCH_VUP if _spd_raw >= TOUCH_V_OFF else 0.0)
					h.lift = minf(h.lift + vup * _dt, maxf(top, h.lift))
				if h.lift > 0.0: h.off_t += _dt
				else: h.off_t = 0.0
				# (held, carried with her, until it is clear and has been off TOUCH_CARRY_T: handed back at 5 cm alone, 0.13 s
				# off the sand, the swim arm's hover pose, still behind, drew the peeled wrist back 8 mm while her chest went
				# on 22 mm, r3 R1)
				if h.lift < TOUCH_PEEL_CLEAR * ak - 1e-4 or h.off_t < lerpf(TOUCH_CARRY_T, SWEEP_CARRY, sweep): h.goal = 1.0
			elif h.rel:
				# (off the sand first, then the arm hands back, still rising as it goes: up to where the swim arm holds its hand
				# over the sand, no higher. Lifted to 0.7 x BRUSH_HOVER over a swim hand held lower (body_rig HV_BRUSH_H) the
				# wrist went up 67 mm, back down 22 to the swim hand, then up again with it: a bounce, ceiling critique r5 fault 5)
				var top: float = BRUSH_HOVER * ak
				if is_finite(h.anim_eff.x): top = clampf((h.anim_eff - h.pt).dot(h.n) - (PALM_Z + GAP), BRUSH_CLEAR_MIN * ak, BRUSH_HOVER * ak)
				h.lift = minf(h.lift + BRUSH_VUP * _dt, maxf(top, h.lift))
				if h.lift < top * 0.7: h.goal = 1.0
			if h.w < 0.02:
				h.phase = "cooldown"; h.cool = TOUCH_COOL if h.tact else COOLDOWN; h.t = 0.0
				_tail(h)
				h.kind = ""; h.guard = false; h.ts_init = false; h.rel = false; h.tact = false; h.tilt_off = Vector3.ZERO; h.tilt_s = -1.0
				h.goal = 0.0

## a resting tactile hand's life (r2 T2): its heel unloads as her shoulder rises off it, and now and then it re-grips (a
## flat palm's heel lifts a little, a fingertip hand's fingertips), each on its own draw
var _breath := 0.0   # the brain's breath, centred (-1..1), this frame

func _rest_life(h: Hand, sh: Vector3, c: Dictionary = {}) -> void:
	var k: String = "L" if h == hands.L else "R"
	var y: float = (sh - h.pt).dot(h.n)
	if not is_finite(h.rest_y):
		h.rest_y = y; h.rg_wait = lerpf(TOUCH_REGRIP.x, TOUCH_REGRIP.y, _rdraw(k, 0)) * 0.6
	h.rest_y += (y - h.rest_y) * (1.0 - exp(-_dt / 1.5))
	# her breath and sway on the hand: a flat palm's heel unloads as she rises over her slow mean; a fingertip hand tips
	# up and down with her either way (its tilt is never one value, r3 R3). Pushing off, the heel presses (r3 R5: it read
	# the push's rise as weight off the heel and lifted 14 mm)
	var dy: float = (y - h.rest_y) / (TOUCH_UNLOAD * ak)
	var unload: float
	if h.hold_push: unload = 0.0
	# (eased in and out, never held at the top: clamped at 3 mm it sat at its most for 1.3 s each breath, a statue, r3 R3)
	elif h.roll_max >= 1.0: unload = smoothstep(0.0, 1.0, dy) * TOUCH_UNLOAD_ROLL
	# (a fingertip hand on the brain's breath itself, the master clock: on her shoulder's rise over its slow mean it moved
	# 3.2-3.6 deg in some 2 s windows, the rise's slow mean following her)
	else: unload = _breath * TOUCH_TIP_BREATH
	var bump := 0.0
	if h.rg_s < 0.0:
		h.rg_wait -= _dt
		if h.rg_wait <= 0.0 and _tactile:     # (none starts while she pushes off)
			# 0 heel / tip tilt, 1 lift, 2 lift and creep: a creep first (the hand settles into its spot, r3 R3: no rest
			# without one; on the draw alone a 3.5 s rest's one or two re-grips missed it), then a tilt and a lift in a
			# drawn order, and round again
			var a: int = int(floor(_rdraw(k, 7) * 2.0))
			h.rg_kind = [2, a, 1 - a][h.rg_n % 3]
			h.rg_s = 0.0
			# (never two hands lifting together: a lift waits until the other's began TOUCH_REGRIP_APART ago; both lifted
			# 5 mm on one beat, the rest's one timed-looking event, r4 R6)
			var o: Hand = hands.R if k == "L" else hands.L
			if h.rg_kind != 0 and o.tact and o.rg_s >= 0.0 and o.rg_kind != 0 and o.rg_s * TOUCH_REGRIP_T < TOUCH_REGRIP_APART:
				h.rg_s = -1.0; h.rg_wait = TOUCH_REGRIP_APART - o.rg_s * TOUCH_REGRIP_T
			h.rg_amp = lerpf(0.6, 1.0, _rdraw(k, h.rg_n + 13))
			h.rg_from = h.pt
			h.rg_to = h.pt
			if h.rg_kind == 2:
				# (a creep: put down a few mm on, toward where her arm now wants it, else the fingers inch forward)
				var to: Vector3 = (c.pt as Vector3) - h.pt if (not c.is_empty() and c.get("tact", false)) else Vector3.ZERO
				to -= h.n * to.dot(h.n)
				h.rg_amp = 1.0
				if to.length() < TOUCH_CREEP.x: to = h.fing * lerpf(TOUCH_CREEP.x, TOUCH_CREEP.y, _rdraw(k, h.rg_n + 19)) * (1.0 if h.rg_n % 2 == 0 else -0.6)
				h.rg_to = h.pt + to.limit_length(TOUCH_CREEP.y)
	if h.rg_s >= 0.0:
		h.rg_s += _dt / TOUCH_REGRIP_T
		if h.rg_s >= 1.0:
			h.rg_s = -1.0; h.rg_n += 1; h.pt = h.rg_to
			h.rg_wait = lerpf(TOUCH_REGRIP.x, TOUCH_REGRIP.y, _rdraw(k, h.rg_n))
		else:
			bump = pow(sin(PI * h.rg_s), 2.0) * h.rg_amp
			# (moved only while well up, 3/4 of its lift or more: moved from a quarter, 2.5 mm up, the palm still brushed the
			# sand and J57 read 9.5 mm of slide)
			if h.rg_kind == 2: h.pt = h.rg_from.lerp(h.rg_to, _mj(clampf((h.rg_s - 1.0 / 3.0) * 3.0, 0.0, 1.0)))
	var tilt_bump: float = bump if h.rg_kind == 0 else 0.0
	var lift_bump: float = bump if h.rg_kind != 0 else 0.0
	# (a lift or creep goes heel first, half a tilt's roll with it: a flat palm lifted level read as a stamp, and its wrist
	# moved under 4 deg in 2 s, r3 R3)
	# (Route A lever 1c) a flat palm lifted to re-grip comes up off its unloaded heel, not on top of it: the heel's unload
	# yields half way as the lift rises. The measured fingers (middle 74 mm, Thalassa's 50) put the knuckle pads 1.48x as
	# far behind the fingertips the heel tilts about, and the full unload with a creep's 5 mm lift held them 20 mm off the
	# sand (J50, B91d; Thalassa's knuckles, 0.043 behind her fingertips, about 17 by the same tilt)
	var dip_goal: float = (maxf(unload * (1.0 - 0.5 * lift_bump), TOUCH_REGRIP_ROLL * (tilt_bump + 0.5 * lift_bump)) if h.roll_max >= 1.0 else unload + TOUCH_TIP_REGRIP * bump)
	# (eased: a step in the goal, the push's start, moves the heel over TOUCH_DIP_EASE, not in one frame)
	# (pushing off, the heel presses down first at TOUCH_PRESS_RATE, as fast as its wrist may come down (J78 5 mm a 30 Hz
	# frame), and only then does the palm hold for the push (out push_hold): eased on TOUCH_DIP_EASE it was still 0.24 up
	# as the push began, roll 0.76; pressed within one tick, at 120 Hz the wrist dropped 20 mm a 30 Hz frame, r3 R5)
	if h.hold_push and h.roll_max >= 1.0: dip_goal = 0.0     # (a re-grip under way gives way to the press)
	elif h.hold_push: dip_goal = h.rg_dip     # (a fingertip hand does not push: it holds its tilt while she pushes off)
	if h.hold_push: h.rg_dip = maxf(dip_goal, h.rg_dip - TOUCH_PRESS_RATE * _dt)
	else: h.rg_dip += (dip_goal - h.rg_dip) * (1.0 - exp(-_dt / TOUCH_DIP_EASE))
	if h.hold_push and h.rg_dip <= 0.1 + 1e-6: h.pressed = true
	var lift_goal: float = (TOUCH_REGRIP_LIFT.y if h.rg_kind == 2 else lerpf(TOUCH_REGRIP_LIFT.x, TOUCH_REGRIP_LIFT.y, _rdraw(k, h.rg_n + 23))) * lift_bump
	# (pushing off, a lift under way comes down too, no faster than the press)
	h.rg_lift = maxf(0.0, h.rg_lift - TOUCH_PRESS_V * _dt) if h.hold_push else lift_goal
	if h.hold_push and h.rg_lift > 0.001: h.pressed = false

func _lock(h: Hand, c: Dictionary) -> void:
	h.pt = c.pt; h.n = c.n; h.fing = c.fing

## balance / catch / stumble: arm directions from the shoulder in her frame
func _pose_target(h: Hand, side: float, sh: Vector3, fr: Dictionary, kind: String) -> void:
	var rt: Vector3 = fr.right * side; var fw: Vector3 = fr.fwd; var up := Vector3.UP
	var d: Vector3
	var reach := 0.40
	match kind:
		"catch":     # forward and down, palms toward the ground she is about to meet, the elbows soft and behind
			# (at 40 cm with the elbows out it read as a hand on the hip)
			d = (fw * 0.70 - up * 0.64 + rt * 0.24).normalized()
			h.base = _frame((fw * 0.7 - up * 0.5 + rt * 0.1), (up * 0.65 - fw * 0.55))
			h.pole_nudge = rt * 0.08 - fw * 0.22
			reach = 0.48
		"stumble":   # a flick out and forward, low
			d = (rt * 0.55 + fw * 0.60 - up * 0.45).normalized()
			h.base = _frame(d, up)
			h.pole_nudge = -fw * 0.15 - up * 0.20
			reach = 0.44
		_:           # balance: out to the sides, a touch forward, nearly level, the elbows soft and pointing back
			# (at 40 cm and 30 % forward the bent forearms read from the side as arms held out in front: a zombie)
			d = (rt * 0.94 + fw * 0.18 - up * 0.14).normalized()
			h.base = _frame(d, up)
			h.pole_nudge = -fw * 0.20 - up * 0.10
			reach = 0.49
	h.tgt = sh + d * reach
	if not h.ts_init: h.ts = h.tgt - sh; h.tv = Vector3.ZERO; h.ts_init = true; h.qs = null; h.nudge_s = Vector3.INF
	h.basis = Basis(_frame_carry(h, _dt))

func _step_air(s, land: bool, dt: float) -> void:
	air.catch_t += dt
	var on: bool = land and s.shore_is_airborne
	if on:
		if not air.on:
			air.max_off = 0.0
			# the ground dropped away under her (walked off an edge, not a jump): the arms flick out
			if absf(float(s.shore_jump_vel_y)) < 0.05 and float(s.shore_jump_offset) > 0.30: stumble(_ss(0.30, 0.80, float(s.shore_jump_offset)))
		air.max_off = maxf(air.max_off, float(s.shore_jump_offset))
		air.vy = float(s.shore_jump_vel_y)
	elif air.on:
		var imp := -float(air.vy)
		var k := _ss(CATCH_V.x, CATCH_V.y, imp)
		if k > 0.02: air.catch_t = 0.0; air.catch_s = k
		air.max_off = 0.0
	air.on = on

## the toe caught a lip (body_rig): the foot snaps up, the arms flick out a moment
func stumble(strength: float) -> void:
	if stumble_t < 0.6: return
	stumble_t = 0.0
	stumble_s = clampf(strength, 0.3, 1.0)

# ------------------------------------------------------------------ apply
func _target_world(h: Hand, sh: Vector3) -> Vector3:
	return sh + h.ts if (h.kind in POSE or h.rel or (h.tail and h.tail_rel)) else h.ts + (h.tail_off if h.tail else h.tilt_off)

## fend: whatever placed the hand (the animation, a reflex easing in or out), no point of the palm or fingers goes
## into the surface beside it. The hand is pushed out along the surface's normal by a soft floor: with c the clearance
## of its lowest point, the push is FEND_SOFT * ln(1 + exp(-(c - FEND_CLEAR) / FEND_SOFT)), so a hand well clear is left
## alone, a hand driven into the surface stops FEND_CLEAR off it, and the push in between is smooth in c (no step in
## the hand's speed when the animation first brushes the surface: an at-once push kicked the elbow 14 m/s at 120 Hz,
## B44). Under a surface reflex the floor hardens with its weight (the reflex already holds the palm GAP off).
## Off while seated, lying or riding (the hands rest on things there).
const FEND_CLEAR := 0.004
const FEND_SOFT := 0.012
## swimming, a hand no touch holds is kept this far off the seabed (as the legs fold away from it, fin_clear): only a touch
## she chooses (the brush) reaches the sand. Hovering low the swim pose hung a hand onto it, and as a brush
## handed back that hand came down on the sand at 0.5 m/s (stress J57, B44). Eased to FEND_CLEAR as a touch takes the hand
const FEND_SWIM_CLEAR := 0.035
static var FEND_PTS: Array = [Vector3(0, 0.045, -0.014), Vector3(0, 0.106, -0.008), Vector3(0.024, 0.04, -0.011), Vector3(-0.024, 0.04, -0.011),
	Vector3(0, 0.0, -0.010), Vector3(0, 0.04, 0.008), Vector3(0, 0.106, 0.004), Vector3(0.026, 0.09, -0.004), Vector3(-0.026, 0.09, -0.004)].map(func(q): return BodyLengths.hand_pt(q))
var _env := {}
var _dt := 0.0
var _act := false
var dbg := false
var _swim := false
## (29 Dec 2026) ROOT of both hands jumping 40 mm as she set off from the sand: it asked for the ground within 10 cm of her palm, but a made girl's fingertips are 10 cm from there, and a hand that hung down was still
## held up by 34 mm when its palm rose out of that ring: the ground was gone from one tick to the next. The ring goes as far as her fingers do, and on to where the push has died away
const FEND_AT := Vector3(0, 0.05, -0.004)
static var FEND_R: float = FEND_PTS.map(func(q: Vector3) -> float: return q.distance_to(FEND_AT)).max() + FEND_SWIM_CLEAR + 5.0 * FEND_SOFT
## ... and what held it off is taken away as softly as a hand sinks: it starts slowly and goes no faster than it would of itself (an edge that was under it is behind it from one tick to the next)
const FEND_BACK := Vector2(50.0, 1.5)      # m/s2, m/s
func _fend(xf: Transform3D, off: Vector3, h: Hand = null, v := 0.0, pass_ := 0) -> Vector3:
	var to := _fend_to(xf, off, h, h.ok[pass_] if h != null else Vector3.INF); if h != null: h.ok[pass_] = xf * FEND_AT + to
	var was := off.length(); var least := was + maxf(v - FEND_BACK.x * _dt, -FEND_BACK.y) * _dt
	return to if was <= 0.004 or to.length() >= least or least <= 0.0 else (to if to.length() > 0.001 else off).normalized() * least
func _fend_to(xf: Transform3D, off: Vector3, h: Hand = null, ok := Vector3.INF) -> Vector3:
	var ns = _env.get("nearest_surface")
	if h != null: h.by = []
	if ns == null or _act: return Vector3.ZERO
	var palm_: Vector3 = xf * FEND_AT; var hit: Dictionary = ns.call(palm_, FEND_R, null); var ray = _env.get("ray")
	# (a palm that is itself in the rock finds nothing, or the far side of a knob, for rock is asked from outside only: then it is what lies between here and where it was a moment ago)
	if ray != null and ok.is_finite() and (hit.is_empty() or hit.has("normal") and (palm_ - (hit.point as Vector3)).dot(hit.normal) < 0.5 * palm_.distance_to(hit.point)) and palm_.distance_squared_to(ok) < 0.09:
		var between: Dictionary = ray.call(ok, palm_); if not between.is_empty(): hit = {"point": between.position, "normal": (between.normal as Vector3).normalized()}
	if hit.is_empty() or not hit.has("normal"): return Vector3.ZERO
	var n: Vector3 = hit.normal
	var pt: Vector3 = hit.point
	if h != null: h.by = [pt, n]
	var held: float = clampf(h.w, 0.0, 1.0) if (h != null and h.kind in SURF) else 0.0
	# (a hand let go and lifted clear no longer means to touch: the free hand's clearance comes back as it rises 2-5 cm.
	# Held by its weight alone, the brush's hand-back arc (_blend_hand bows away from the shoulder) set the palm on the
	# sand again 0.8 s after the brush at a 7 cm hover, B44 J57)
	if h != null and h.phase == "withdrawing": held *= 1.0 - smoothstep(0.02, 0.05, h.lift)
	var soft := FEND_SOFT * (1.0 - 0.85 * held)
	var c := INF; var low := Vector3.ZERO
	for q in FEND_PTS:
		var w: Vector3 = xf * q; var d: float = (w - pt).dot(n)
		if d < c: c = d; low = w
	var clear := _fend_clear(n, held)
	if (c - clear) / soft > 12.0: return Vector3.ZERO
	# (1 Jan 2027) ROOT of both hands jumping 7 cm in a tick as she swam through an opening: the rock under a hand was taken for one plane, and over an edge that plane runs on into open water beyond it: fingers reaching past the edge
	# counted as 10 cm deep in rock that is not there. So the deepest of them asks for itself; if it has more room than the plane gave it, the rock has an edge here, and a finger is clear of it that is clear of either side
	# ... and on rough rock the other way round: the palm is nearest to one knob and a finger reaches into the next. From her palm to that finger there is rock in the way then: it has to come out of both
	var n2 := n; var pt2 := pt; var block: Dictionary = {} if ray == null else ray.call(palm_, low + (low - palm_).normalized() * clear)
	if not block.is_empty() and (block.normal as Vector3).dot(n) < 0.97: return _fend_both(xf, off, pt, n, block.position, (block.normal as Vector3).normalized(), held, soft)
	var own: Dictionary = {"normal": n, "point": pt} if not block.is_empty() else ns.call(low, clear + 4.0 * FEND_SOFT, null)
	if own.is_empty(): n2 = (low - pt).normalized()
	elif own.has("normal") and (low - (own.point as Vector3)).dot(own.normal) > c + 0.002: n2 = own.normal; pt2 = own.point
	var c1 := INF; var c2 := INF; var k1 := _fend_clear(n, held); var k2 := _fend_clear(n2, held)
	for q in FEND_PTS: var w: Vector3 = xf * q; c1 = minf(c1, (w - pt).dot(n) - k1); c2 = minf(c2, (w - pt2).dot(n2) - k2)
	# and the way it is pushed turns from the one side to the other, it does not jump (from on top of the sill to in front of it in one tick, 15 cm): on the way round it is as far out as keeps every finger clear
	var to := n if c1 >= c2 else n2; var way := to
	if off.length() > 0.004:
		way = off.normalized(); var an := way.angle_to(to); var most := minf(an, acos(0.35)) if an > FEND_TURN * _dt else an
		way = to if an <= FEND_TURN * _dt or an > PI - 0.05 else way.slerp(to, maxf(FEND_TURN * _dt / an, 1.0 - most / an)).normalized()
	var d1 := way.dot(n); var d2 := way.dot(n2); c = INF
	for q in FEND_PTS:
		var w: Vector3 = xf * q; var e1: float = (w - pt).dot(n) - k1; var e2: float = (w - pt2).dot(n2) - k2
		c = minf(c, maxf(e1 / maxf(d1, 0.05) if e1 > 0.0 or d1 > 0.05 else -INF, e2 / maxf(d2, 0.05) if e2 > 0.0 or d2 > 0.05 else -INF))
	n = way; var x := maxf(c, -0.20) / soft
	if x > 12.0: return Vector3.ZERO
	if dbg and h == hands.R: print('  F palm ', xf * FEND_AT, ' hit ', pt, ' n ', hit.normal, ' own ', own.get('point'), own.get('normal'), ' way ', n, ' c %.3f push %.3f' % [c, soft * (-x if x < -30.0 else log(1.0 + exp(-x)))])
	return n * (soft * (-x if x < -30.0 else log(1.0 + exp(-x))))
const LEAVES := 0.25          # m: how far off a rock a hand aims as it leaves it (it gets a quarter of that, halfway)
const FEND_TURN := 14.0      # rad/s
## between two knobs: as far out as clears every finger of both, the way out turning from tick to tick like the other
func _fend_both(xf: Transform3D, off: Vector3, p1: Vector3, n1: Vector3, p2: Vector3, n2: Vector3, held: float, soft: float) -> Vector3:
	var c1 := INF; var c2 := INF
	for q in FEND_PTS: var w: Vector3 = xf * q; c1 = minf(c1, (w - p1).dot(n1)); c2 = minf(c2, (w - p2).dot(n2))
	var x1 := maxf(c1 - _fend_clear(n1, held), -0.20) / soft; var x2 := maxf(c2 - _fend_clear(n2, held), -0.20) / soft; var a := soft * log(1.0 + exp(-maxf(x1, -30.0))); var b := soft * log(1.0 + exp(-maxf(x2, -30.0)))
	# (the least push that is a along n1 and b along n2)
	if dbg: print('  B n1 %.2v n2 %.2v c1 %.3f c2 %.3f off %.3v p1 %.3v p2 %.3v palm %.3v' % [n1, n2, c1, c2, off, p1, p2, xf * FEND_AT])
	var d := n1.dot(n2); var k := maxf(1.0 - d * d, 0.05); var to := n1 * a if b <= a * d else n2 * b if a <= b * d else n1 * ((a - b * d) / k) + n2 * ((b - a * d) / k)
	if off.length() < 0.004 or to.length() < 0.001: return to
	var an := off.angle_to(to); return to if an <= FEND_TURN * _dt or an > PI - 0.05 else off.normalized().slerp(to.normalized(), FEND_TURN * _dt / an) * to.length()
func _fend_clear(n: Vector3, held: float) -> float: return lerpf(FEND_CLEAR, lerpf(FEND_SWIM_CLEAR, FEND_CLEAR, held), smoothstep(0.55, 0.80, n.y)) if _swim else FEND_CLEAR

## the arm's bend direction, held from the last frame while the arm is nearly straight (under 3 cm of bend its
## direction is noise, and following it flipped the elbow in one tick as a stroke straightened the arm, B90 at 20 Hz)
static func _bend_dir(bend: Vector3, last: Vector3) -> Vector3:
	var l := bend.length()
	if last == Vector3.ZERO: return bend / l if l > 1e-5 else Vector3.ZERO
	var w := clampf(l / 0.03, 0.0, 1.0)
	var d := last * (1.0 - w) + (bend / l if l > 1e-5 else last) * w
	return d.normalized() if d.length() > 1e-5 else last

## ROOT (stress B90 at 60 Hz: as a wall touch let go, the elbow swung 20 cm to the other side of the arm in one tick):
## the elbow went from where the reflex last had it to the animation's along a straight line, and when the two sat on
## opposite sides of the shoulder-hand line, that line was crossed and the bend flipped. The bend direction turns about
## the shoulder-hand line instead, from the last elbow towards the animation's as the weight goes, at most BEND_TURN
## rad/s: it goes round the arm, never through it. (fallback: the direction already chosen, when an elbow is on the line)
static func _turn_bend(sh: Vector3, hand: Vector3, m_rfx: Vector3, m_anim: Vector3, w: float, fallback: Vector3, max_step: float) -> Vector3:
	var ax := hand - sh
	if ax.length() < 1e-4: return fallback
	ax = ax.normalized()
	var c := (sh + hand) * 0.5
	var a := (m_rfx - c) - ax * (m_rfx - c).dot(ax)
	var b := (m_anim - c) - ax * (m_anim - c).dot(ax)
	if a.length() < 0.01 or b.length() < 0.01: return fallback
	a = a.normalized(); b = b.normalized()
	var ang := atan2(a.cross(b).dot(ax), a.dot(b))
	return a.rotated(ax, clampf(ang * (1.0 - w), -max_step, max_step))

## the hand between the animation's place and the reflex's, about the shoulder: the direction turns and the reach
## eases (a straight line from a wall beside her to a stroke ahead of her ran past the shoulder; folded to its limit
## there the elbow swung 24 cm in one 20 Hz frame)
static func _blend_hand(sh: Vector3, a: Vector3, b: Vector3, w: float, via := Vector3.ZERO) -> Vector3:
	var da := a - sh; var db := b - sh
	var la := da.length(); var lb := db.length()
	if la < 1e-4 or lb < 1e-4: return a.lerp(b, w)
	var ua := da / la; var ub := db / lb
	# ROOT (stress B93 at 120 Hz, hand 24.8 m/s): the direction turns through its midpoint m, two slerps ua -> m -> ub.
	# Where ua and ub are far apart m is the great circle's own midpoint, so this is the plain slerp; as they come opposite
	# (no one way round) m leans on `via`, the side the arm swings round (the kind's elbow nudge), continuously. It was a
	# switch to a straight line through the shoulder at dot -0.98, which pulled the hand 0.2 m in one tick.
	var mid := ua + ub
	var ml := mid.length()
	var vp := via - ua * via.dot(ua)
	if vp.length() > 1e-4: mid += vp.normalized() * 0.5 * maxf(0.0, 1.0 - ml / 0.5)
	if mid.length() < 1e-4: return a.lerp(b, w)     # opposite with no side to swing round (a pose kind: no nudge)
	var m := mid.normalized()
	var u := ua.slerp(m, w * 2.0) if w < 0.5 else m.slerp(ub, w * 2.0 - 1.0)
	return sh + u * lerpf(la, lb, w)

## ROOT (drawn checks D2: B90 at 60 Hz, hand_r turned 140 deg in one tick as a wall touch let go; B92 the same): the hand's
## frame between the animation's and the reflex's was a shortest-way slerp taken afresh every frame. A palm on a wall
## stands up to 180 deg from the stroke's hand, and as the stroke turned its hand past the point opposite the palm the
## shortest way round changed sides: at part-weight the hand jumped to the other way round in one tick. The turn from
## the animation's hand to the reflex's (a quaternion, which also says which way round) is carried instead: each frame
## takes the sign nearest last frame's, so the way round chosen when the blend began is kept even where it becomes the
## longer one. Where the blend stands at either end (the animation's hand whole, or the reflex's) the way round does
## not show, and the shortest is taken anew.
static func _turn_carried(qa: Quaternion, qb: Quaternion, t: float, last) -> Quaternion:
	var rel := (qa.inverse() * qb).normalized()
	if last == null or t < 1e-4 or t > 1.0 - 1e-4:
		return -rel if rel.w < 0.0 else rel
	return -rel if rel.dot(last as Quaternion) < 0.0 else rel
## the share t of a carried turn (its own way round: up to a whole turn, never re-shortened)
static func _turn_part(rel: Quaternion, t: float) -> Quaternion:
	var v := Vector3(rel.x, rel.y, rel.z)
	var vl := v.length()
	if vl < 1e-7: return Quaternion()
	return Quaternion(v / vl, 2.0 * atan2(vl, rel.w) * t)

func apply(rig, pose: Dictionary, _fr: Dictionary) -> Dictionary:
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		if h.w < 1e-4: h.tail = false
		var live := h.w >= 1e-4 and (h.kind != "" or h.tail)
		var arm: Dictionary = pose["arm" + k]
		var sh: Vector3 = pose["shoulder" + k]
		var hm: Transform3D = pose["hand" + k + "Mat"]
		var hpos: Vector3 = arm.eff
		h.anim_eff = hpos     # (the animation's own hand, before this reflex: where a hand-back goes)
		var hb := hm.basis.orthonormalized()
		if live:
			var tw := _target_world(h, sh)
			if (h.tact or (h.tail and h.tail_tact)) and (tw - sh).length() > (rig.upper_arm_len + rig.forearm_len) * TOUCH_POSE_REACH:
				# (a resting palm is put for the drawn arm, whose shoulder the skeleton pass carries 2-3 cm nearer the sand
				# than the pose's (sh_off): the pose's arm, from its own shoulder, would stand dead straight with its bend
				# plane free, and that flipped in one tick as the palm lifted, J3. It holds short at TOUCH_POSE_REACH; the
				# drawn arm (pin_skeleton) reaches the palm. Goes when the pose and the skeleton share one shoulder)
				tw = sh + (tw - sh).normalized() * (rig.upper_arm_len + rig.forearm_len) * TOUCH_POSE_REACH
			h.leaves = move_toward(h.leaves, 1.0 if h.kind == "swim_touch" and h.phase == "withdrawing" else 0.0, _dt / 0.20)
			if h.leaves > 0.0 and h.n != Vector3.ZERO: tw += h.n.normalized() * (LEAVES * (1.0 - h.w) * h.leaves)      # (off the rock first, then back to her side: straight from the one to the other it went through the next knob)
			hpos = _blend_hand(sh, hpos, tw, h.w, h.nudge_s)
			# (flat before it arrives; a tactile hand turns over its whole reach, which ends where its lowering begins
			# (TOUCH_OVER): turned by 0.6 its follower's palm swung 64 deg/s in the air as the weight came in, r4 R5)
			h.turn_p = _turn_carried(Quaternion(hb), Quaternion(h.basis.orthonormalized()), _ss(0.0, TOUCH_TURN_W if (h.tact or (h.tail and h.tail_tact)) else 0.6, h.w), h.turn_p)
			hb = Basis(Quaternion(hb) * _turn_part(h.turn_p, _ss(0.0, TOUCH_TURN_W if (h.tact or (h.tail and h.tail_tact)) else 0.6, h.w)))
		else: h.turn_p = null
		# (the pose is fended only under a reflex; a free hand is fended where it is drawn (pin_skeleton): the base swim
		# stroke can dip the pose hand 20 cm into the seabed in a tick, which the skeleton pass smooths, and fending
		# the raw pose there kicked the elbow 22 m/s)
		var fp := h.fend_p.length(); h.fend_p = _fend(Transform3D(hb, hpos), h.fend_p, h, h.fend_pv, 0) if live else Vector3.ZERO; h.fend_pv = (h.fend_p.length() - fp) / maxf(_dt, 1e-4)
		if not live:
			h.mid_p = null
			continue
		hpos += h.fend_p * _ss(0.0, 0.35, h.w)     # (fades with the reflex: the pose goes back to the animation's own hand without a step)
		h.bend_p = _bend_dir(((arm.mid as Vector3) - ((arm.root as Vector3) + (arm.eff as Vector3)) * 0.5), h.bend_p)
		# (the elbow from where this reflex last had it, giving way to the animation's as the weight goes: the stroke
		# swings its own elbow a quarter metre in a 20 Hz frame, and following it at once flipped ours, B90)
		var mref: Vector3 = arm.mid if h.mid_p == null else sh + (h.mid_p as Vector3).lerp((arm.mid as Vector3) - sh, 1.0 - h.w)
		var own: Vector3 = mref - (sh + hpos) * 0.5     # (that elbow's bend about this frame's shoulder-hand line)
		var bdir: Vector3 = h.bend_p if (h.mid_p == null or own.length() < 0.02) else own.normalized()
		if h.mid_p != null: bdir = _turn_bend(sh, hpos, sh + (h.mid_p as Vector3), arm.mid, h.w, bdir, BEND_TURN * _dt)
		var pole: Vector3 = mref + bdir * 0.3 + h.nudge_s * h.w
		# (r6 elbows) the pole on the arm's anatomical side (BM.anat_pole, edge mode: this solve carries its own last elbow,
		# h.mid_p, and the fold's kink fed back through it jittered, J11): the carried bend and pole_nudge pointed the elbows
		# up at her back with the palms ahead of her head (B91c/d), and folded a hanging forearm back at the wall (B90), J94
		pole = BM.anat_pole(sh, hpos, pole, (pose.bodyRight as Vector3).normalized() * (-1.0 if k == "L" else 1.0),
			(pose.bodyAxisY as Vector3).normalized(), -(pose.bodyBack as Vector3).normalized(), true)
		var ik: Dictionary = BM.two_bone(sh, hpos, pole, rig.upper_arm_len, rig.forearm_len, 0.999, 0.0, 138.0)
		h.mid_p = (ik.mid as Vector3) - sh
		_end_ease(sh, arm.mid, ik, _end_u(h, 0.0))
		for key in arm:
			if not ik.has(key): ik[key] = arm[key]
		pose["arm" + k] = ik
		pose["hand" + k + "Mat"] = Transform3D(hb, ik.eff)
	return pose

## The skeleton pass (follow-through, breath, soft arms) moves the drawn arms after the pose; a palm on a surface stays
## on it: the drawn arm is re-solved from its own shoulder to the reflex's target, by the reflex's weight (and fended).
func pin_skeleton(rig, skel: Dictionary) -> void:
	for k in ["L", "R"]:
		var h: Hand = hands[k]
		var live := h.w >= 1e-4 and (h.kind != "" or h.tail)
		var sd: String = k.to_lower()
		var ua: Transform3D = skel["upperarm_" + sd]
		var la: Transform3D = skel["lowerarm_" + sd]
		var hx: Transform3D = skel["hand_" + sd]
		var S := ua.origin
		var H := hx.origin
		var hb0 := hx.basis.orthonormalized()
		var hb := hb0
		if live:
			# (the skeleton was built from the pose this reflex already blended by w: blending it again by w drew the hand at
			# weight 1-(1-w)^2, twice the pose's speed as a reach began (the brush snatched at 1.6-1.75 m/s, natural_critique
			# F9, J78). Again by w^3 instead: still the reflex's weight to 0.1 %, and the target held at full weight, so the
			# follow-through's push is taken back as the palm arrives)
			var ws := h.w * h.w * h.w
			H = _blend_hand(S, H, _target_world(h, S), ws, h.nudge_s)
			var tu_s := pow(_ss(0.0, TOUCH_TURN_W if (h.tact or (h.tail and h.tail_tact)) else 0.6, h.w), 3.0)
			h.turn_s = _turn_carried(Quaternion(hb0), Quaternion(h.basis.orthonormalized()), tu_s, h.turn_s)
			hb = Basis(Quaternion(hb0) * _turn_part(h.turn_s, tu_s))
		else: h.turn_s = null
		var fs := h.fend_s.length(); h.fend_s = _fend(Transform3D(hb, H), h.fend_s, h, h.fend_sv, 1) * (1.0 - smoothstep(0.0, 0.5, float(taken.get(k, 0.0))))      # (28 Dec: a hand that trails along it knows how far off it is, feel_along.gd; kept off here too it was let go with a snap)
		h.fend_sv = (h.fend_s.length() - fs) / maxf(_dt, 1e-4)
		if not live: h.mid_s = null
		h.sh_off = S - (_sh_pose.get(k, S) as Vector3); h.L_s = S.distance_to(la.origin) + la.origin.distance_to(hx.origin)
		if not live and h.fend_s == Vector3.ZERO: continue
		H += h.fend_s
		if fault == "palm" and live and h.kind in SURF: H -= h.n * 0.03 * h.w
		var l1 := S.distance_to(la.origin)
		var l2 := la.origin.distance_to(hx.origin)
		h.bend_s = _bend_dir(la.origin - (S + hx.origin) * 0.5, h.bend_s)
		var mref_s: Vector3 = la.origin if (h.mid_s == null or not live) else S + (h.mid_s as Vector3).lerp(la.origin - S, 1.0 - h.w)
		var own_s: Vector3 = mref_s - (S + H) * 0.5
		var bdir_s: Vector3 = h.bend_s if (h.mid_s == null or not live or own_s.length() < 0.02) else own_s.normalized()
		if live and h.mid_s != null: bdir_s = _turn_bend(S, H, S + (h.mid_s as Vector3), la.origin, h.w, bdir_s, BEND_TURN * _dt)
		var pole := mref_s + bdir_s * 0.3 + (h.nudge_s * h.w if live else Vector3.ZERO)
		var cb_s: Basis = (skel["spine_03"] as Transform3D).basis.orthonormalized()     # (r6 elbows: the same, in the drawn trunk's frame)
		pole = BM.anat_pole(S, H, pole, cb_s.x * (-1.0 if k == "L" else 1.0), cb_s.y, -cb_s.x.cross(cb_s.y), true)
		var ik: Dictionary = BM.two_bone(S, H, pole, l1, l2, 0.999, 0.0, 140.0)
		if live: h.mid_s = (ik.mid as Vector3) - S
		if live: _end_ease(S, la.origin, ik, _end_u(h, h.fend_s.length()))
		var u0 := (la.origin - S).normalized(); var u1 := (ik.mid - S as Vector3).normalized()
		var q1 := Quaternion(u0, u1) if u0.dot(u1) > -0.999 else Quaternion()
		var f0 := Basis(q1) * (hx.origin - la.origin).normalized()
		var f1 := ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized()
		var q2 := Quaternion(f0.normalized(), f1) if f0.normalized().dot(f1) > -0.999 else Quaternion()
		skel["upperarm_" + sd] = Transform3D(Basis(q1) * ua.basis, S)
		skel["lowerarm_" + sd] = Transform3D(Basis(q2) * Basis(q1) * la.basis, ik.mid)
		skel["hand_" + sd] = Transform3D(hb, ik.eff)
		h.miss = (ik.eff as Vector3).distance_to(H) if live else 0.0
		if h.contact and (h.miss > 0.006 or h.fend_s.length() > 0.004):
			h.contact = false
			var ro: Dictionary = rig.reflex_out.get(k, {})
			if not ro.is_empty(): ro.contact = false

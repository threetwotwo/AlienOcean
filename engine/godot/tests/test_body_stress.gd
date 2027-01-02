## M04 body stress test: the ported Thalassa body rig (core/m04_body) driven by the real motor on real Jolt worlds, every
## case the motor tests cover plus body-specific ones (standing, turning on the spot, jumps, hits, walls, ceilings),
## with body invariants checked every tick on every limb.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_body_stress.gd -- [--tick 60] [--monkey 2]
##        [--monkey-secs 60] [--only B7] [--fault len|flip|clip|jitter|breathjump|slouch] [--out /tmp/b.json]
##        [--monkey-secs 60] [--only B7] [--fault len|flip|clip|jitter|breathjump|plank|stiffoot|swimcalib|floorblind] [--out /tmp/b.json]
##        films: --film <dir> [--close | --front | --head | --legs | --side | --top | --above] [--turn T]
##        --above (motion10 r2 film): the whole body from straight above, the picture's top fixed to world -z (turns read
##        against the world: B21). Every film draws the level with a world-space grid (FILM_GRID_*); the plain --close and
##        --front cameras keep her whole body in frame and step clear of level geometry (_film_guard)
##        --turn T (Route A lever 2; RUBRIC_GIRL T1-T8): no film, only a turnaround at t = T s: the sim holds while eight stills
##        are shot round her in a void (front, back, side_l, side_r, top, bottom, q_above, q_below; 2.4 m, fov 38, her pelvis'
##        heading), <dir>/<case>/turn_<view>.png (the case then ends early: its checks are not a test result in this mode)
## exit 0 = every case passed except the KNOWN open ones below. --fault plants a known body bug and the run must FAIL (run_all.sh checks that).
##
## Invariants (per tick, per limb; thresholds at the top):
##  J1 finite        every joint and matrix finite
##  J2 bones rigid   upper arm, forearm, thigh, shin keep their length (1 mm); spine, neck, shoulder and hip
##                   widths stay within 20 % of the standing pose (both against the measured body's table: J120)
##  J162 her way      with the recorded walk on: on her feet, going WAY_V or more under a held stick, her body faces the way she goes
##                   within WAY_ANGLE, or gets there within WAY_S (26 Dec 2026: she went sideways by the old rule-made steps).
##                   --fault sideways (she keeps the view's way) FAILS B5s
##  J164 her stroke  in a "stroke" or "mix" window that a whole swimmer's stroke fills (the girl's, body_rig people_swim; 26 Dec 2026) J164 judges in place of J20 and J60..J63, which ask for a
##                   finned dolphin kick (they still judge every sprint, the grey body, and her with AO_GIRL_SWIM=own): both knees draw up to PSW_KNEE and stretch out, together; each ankle works
##                   ANK_RANGE; and she stretches out in turn, legs and arms: while her legs kick straight her hands come forward, never pull. --fault stiffswim (one held pose) FAILS B20
##  J163 her jump     with the recorded walk on: before a jump from a stand her pelvis comes down JP_CROUCH or more, in a leap out of a run (JP_RUN)
##                   her ankles come JP_WIDE or more apart, and with the button all the way down on open ground she gets to JP_SPRINT within
##                   JP_SPRINT_S (26 Dec 2026: every jump was one stiff rule-made pose, her fastest was a jog).
##                   --fault stiffjump (the old jump) FAILS B7, B8; --fault jogonly FAILS B4
##  J159 planted sole  (motion10 r2 reds) walking, a foot the placer has planted (from PLANT_AIR_S after its touch-down, she on the
##                   ground) has its sole on the ground: the rig's plate's lowest point no more than PLANT_AIR_MAX over its rest
##                   gap for PLANT_AIR_S. On every body (J121 judges the measured mesh's sole only while the plate is within 4 mm of
##                   rest, so a plate that left the ground was not judged at all). --fault holdlevel (the planted hold moves the
##                   ankle level down a slope: turning round on B14's 30 deg ramp the sole 16 mm over it) FAILS
##  J121 foot mesh  (Route A lever 3a; only under AO_GIRL_BODY=mpfb, when the rig stands on the MPFB mesh's foot) the mesh's
##                   sole and the rig's contact points are one: (a) once, in the rest pose: each of the rig's plate points
##                   (body_rig sole_pts) lies within FM_TOL (5 mm) of the mesh's sole (its nearest point on the foot's
##                   triangles), and no part of the sole within 4 mm of the ground reaches more than FM_TOL past the
##                   plate's heel or toe end; (b) every tick: those nearest mesh points, skinned on the drawn skeleton as
##                   body_model.gd skins them (four weights, the bind json's rest frames), within FM_TOL of the rig's points
##                   (the toe row on the toe bone); (c) walking, a planted foot: the mesh sole's lowest point within FM_GROUND
##                   (1 cm) of the ground under it, and the mesh's heel and ball points both drift at most FM_SLIDE (1.5 cm)
##                   over the stance. Planted fault --fault foot (the rig keeps the stand-in's plate): J121 FAIL
##  J120 lengths    (Route A lever 1) the drawn skeleton's segments are the measured body's
##                   (assets/girl/route_a/girl_route_a_lengths.json, MPFB 11 years 1.45 m) within LEN_TOL (3 %): every
##                   tick the rigid ones (upper arm, forearm, thigh, shin, hand to the middle knuckle, each finger's first
##                   two phalanges, the two neck bones), and while she stands still (B1) the standing spans (pelvis-waist,
##                   waist-chest, chest-neck, the shoulders' and hips' half widths). Planted fault --fault lengths (the rig
##                   keeps Thalassa's 1.38 m lengths: the table not applied)
##  J130-J135 climbing (motion 10 r1, stairs and slopes as a gait) while she walks UP ground that rises under her
##                   (stairs and ramp cases: the floor CL_SPAN before and behind her pelvis along her travel rises steeper
##                   than CL_GRADE and rises on both sides of her (not coming onto it or over its top), she moves faster than 0.3 m/s and turns slower than CL_TURN, not airborne, after CL_GRACE), from the drawn pose and
##                   the world's own floor (rays), nothing from the rig's plan but which foot is swinging:
##                   J130 one foot, one tread: her two planted feet never share a level (their grounds within 2 cm, which
##                   on stairs is one tread and on a ramp is feet side by side) for more than CL_PAIR_S in all, and no
##                   landing is beside or below the other foot (where the ground goes on up) or more than CL_RISE_MAX x leg above it (two risers at once)
##                   J131 no pause on a tread: both feet planted at most CL_DS_S at a time
##                   J132 the pelvis keeps rising: its climb rate (over CL_WIN) stays above CL_STALL x the ground's own
##                   (speed x grade) but for CL_STALL_S at a time
##                   J133 pelvis drop rate: going up, the pelvis never comes down more than CL_DROP within CL_WIN
##                   J134 trunk into the climb: the pelvis-to-neck line leans into her travel by CL_LEAN_LO..CL_LEAN_HI x
##                   the ground's angle (mean, once CL_LEAN_GRACE into the climb)
##                   J135 stride: her steps along the ground (landing to landing) average at least CL_STEP x leg
##                   Planted faults: --fault stairpair (J130, J131: at BS_ZOFF=0.45, 20 and 60 Hz), stairstep (J131), nopush
##                   (J133), nolean (J134), flatslope and notilt
##                   (J135), climbmain (all of them off: main's B37 and B14 30 deg before the lever)
##  J3 hinge range   elbow 0..142 deg, knee 0..132 deg flex (Thalassa limits + 1 deg); a hinge never flips its bend
##                   direction in one tick while bent more than 20 deg; knees never point backwards (> 3 cm)
##  J4 neck range    neck yaw / pitch inside the solve_head limits; head never faces more than 100 deg from the chest
##  J5 no pops       no joint moves faster than 14 m/s relative to the pelvis; the pelvis never jumps 25 cm in a tick
##  J6 no rock       sampled spheres along every limb, hands, feet, head, chest and pelvis (mannequin radii less 2 cm)
##                   never sit inside world geometry for 3 ticks running
##  J7 feet          soles never 2 cm under the floor; standing still both soles within 3 cm of it; a foot on the
##                   ground does not skate (> 0.35 m/s for 6 ticks running) while walking
##  J8 self contact  thighs and shins of the two legs never overlap; forearms and hands never sink 3 cm into the
##                   torso
##  J11 jitter       no small fast back-and-forth: for every joint (the J10 set), the head's facing and, in brain cases,
##                   the brain's gaze and breath signal, a reversal is a tick whose motion turns more than 90 deg from
##                   the last tick's, counted only when the stretch before it and the stretch after it each move more
##                   than JIT_AMP (1 mm; 0.2 deg for directions; 0.002 for the breath signal, 0..1) and less than 15x
##                   that (a step, a stroke or a breath swings centimetres; a shake does not). More than JIT_MAX
##                   (6) reversals inside any JIT_WIN (0.5 s) is jitter: a body does not reverse at 6 Hz on purpose
##                   (strokes, steps and breaths reverse at 0.2-3 Hz). Same thresholds at 30, 60 and 120 Hz.
##  J9 brain         (cases with "brain": the ported character brain fed points of interest and sounds through
##                   core/m04_body/sense_context.gd, line of sight by real rays)
##                   gaze   on land the brain's gaze stays inside the neck's reach from the chest (solve_head's yaw / pitch
##                          limits + 0.10 rad, or no further out than the look itself already is + 0.10); swimming (prone,
##                          chest to the sand) it turns at most 1.0 rad off the look direction
##                   head   the head's yaw / pitch against the chest never turn faster than 4 rad/s (a calm head turn is
##                          1-3 rad/s; a snap is a one-tick jump); the head's angular jerk p95 is reported
##                   focus  no ping-pong (back to a target within 4 s of leaving it for another), new things looked at
##                          at least 0.5 s apart (an urgent sound may interrupt at once, by design), sound turns at least
##                          the 4.6 s refractory apart, no target replaced by another within 0.3 s (flicker); at least
##                          one look and one sound turn happen
##                   breath phase only advances, at most 0.6 Hz; signal changes <= 2.5 /s, amplitude <= 1 /s, rate
##                          <= 1 rad/s^2 (continuous: no jumps); "effort" cases: the breath rate in the sprint is >= 1.3x
##                          the rate at rest and falls again after it
##  J13 breath       (every case, the live brain; breath master clock, body_rig _breath_body / _breath_lock) the breath
##                   clock (cycles + phase) never runs backwards and never faster than BRAIN_MAX_HZ; the stroke and kick
##                   phases never run backwards nor faster than BR_PHASE_MAX; the skeleton's sternum, shoulders and
##                   head facing pass J11 too. Cases with "breath": the sternum's breathing offset (mm) in the "rest" and
##                   "exert" windows lies inside BR_REST_MM / BR_EXERT_MM and exertion breathes >= BR_EXERT_GAIN deeper ("exert_jets":
##                   the same depth, on a body whose jets push it, while they do);
##                   in "lock" windows the stroke stays within BR_LOCK_ERR turns of its beat on the breath and the kick of
##                   its beat on the stroke;
##                   in "land_lock" windows the breath runs within BR_LAND_RATIO of a whole fraction of the step cadence;
##                   "glance": at least BR_GLANCE_SHARE of the free new looks (not the camera's intent, not a sound)
##                   start as the breath turns (the brain lets one wait at most half a breath for it), at least one.
##                   Planted fault --fault breathjump: the breath phase jumps 0.35 of a cycle once.
##  J30..J35 posture (cases with "posture" windows: "rest" standing still and settled, "walk", "run"; measured on the
##                   skeleton that is drawn, pose.skel, in her own frames; body_rig.gd posture block, NEUTRAL)
##             J30 elbow   at rest both elbows flexed inside POS_ELBOW (10..22 deg) on every tick
##             J31 hands   at rest the palm's centre POS_HAND_FWD (0..9 cm) in front of the thigh's axis and POS_HAND_OUT
##                         (6..13 cm) outside it (by the thigh, not flared, not held forward); the palm faces the thigh
##                         within POS_PALM (-5..35 deg, + = turned behind), thumb forward
##             J32 head    at rest and walking the ear within POS_HEAD_FWD (-1.5..3.5 cm) of the shoulder line and the
##                         head's mean pitch within POS_HEAD_PITCH (6 deg) of the look's
##             J33 hunch   at rest the shoulders not ahead of the upper spine (<= POS_SH_PROT), not held up (>= POS_SH_DROP
##                         below the neck's root), the chest carried open (mean thoracic tilt inside POS_THORACIC, never
##                         forward of plumb) over a pelvis tipped forward inside POS_PELVIS (a gentle S, not a rod)
##             J34 stance  at rest the knees soft, not crouched (mean inside POS_KNEE), the feet POS_STANCE apart (about hip
##                         width), the pelvis over the ankles within POS_PELVIS_ANK
##             J35 swing   the arm swing keeps its character: walking the elbow stays bent inside POS_WALK_ELBOW and
##                         closes to at least POS_WALK_ELBOW_FRONT in front; running it closes past POS_RUN_ELBOW and the
##                         hand rises above the hip joint at the front of the swing but stays under the chest
##                   Planted fault --fault slouch: the rig's posture switched off (the carriage before it: elbows 40 deg,
##                   hands 13 cm in front of the thighs, head tipped back 22 deg, rod spine, knees 20 deg).
##  J20 swim wave    (cases with "wave" windows; body_rig "swim wave" / "swim wave4") in each window every joint's offset
##                   toward her back, measured from the camera the rig hangs her from, is fitted with a sine (least
##                   squares: amplitude and lag) of the wave's phase: travelling, the motor's kick oscillator (rig.
##                   swim_wave_phi, TAU a cycle), else the scull's kick phase. "stroke" windows (steady cruise, boost,
##                   a turn), gated on the art direction (Abzu's diver; lever 4d): one wave travels tail-ward, chest ->
##                   waist -> pelvis -> knee -> ankle -> toe (the left leg >= WAVE_LAG_MIN a step from the pelvis on,
##                   pelvis to toe inside WAVE_LAG_TOTAL; the right leg, behind in a flutter, only may not run ahead);
##                   the wave is small at the rib cage (chest inside WAVE_CHEST_MM, head within WAVE_HEAD_MM) while the
##                   trunk bends >= WAVE_BEND_MIN (pelvis segment against chest segment: no plank); the pelvis moves
##                   >= WAVE_PELVIS_RATIO x the chest, the toes >= WAVE_TOE_RATIO x the pelvis; the thigh swings >=
##                   WAVE_HIP_RANGE about the hip while the knee never bends past WAVE_KNEE_MAX (hip-led, near-straight
##                   legs; a boost's, "sprint" windows, WAVE_KNEE_BOOST_MAX: it kicks harder, swim r7); no shin points more than WAVE_SHIN_MAX off straight behind her travel for 0.1 s; the body
##                   lies within WAVE_PITCH_MAX of her travel on average.
##                   (swim mix) The legs' joints are fitted against each leg's own place on the wave (rig.swim_leg_ph).
##                   "calm" windows (hover, glide): the pelvis waves at most WAVE_CALM_RATIO x the cruise. Reported per
##                   window: kicks a second, amplitudes, lags, hip / knee ranges. Planted fault --fault plank: the
##                   torso wave switched off (rig.swim_wave_gain 0).
##  J60-J64 swim mix (wave windows; body_rig "swim mix") per leg the ankle's plantar angle (0 foot square to the shin,
##                   90 in line with it), the knee's bend and the toe bone's bend against the foot (+ up toward the instep).
##             J60 style  "mix" windows: the flutter share rig.swim_flut varies (std dev >= MIX_STD, range >= MIX_RANGE)
##                        and never steps (rate <= MIX_RATE /s, change of rate <= MIX_ACC /s^2)
##             J61 scissor "mix" windows: measured on the body, the left - right ankle offset toward her back, peak to
##                        peak per kick: the widest kick >= MIX_SCISSOR and the narrowest <= MIX_SCISSOR_RATIO of it (the
##                        legs really drift between together and scissoring)
##             J62 ankle  "stroke" windows: each ankle works >= ANK_RANGE deg and its pointing lags the knee's bend by
##                        ANK_LAG rad of the leg's phase (fitted): a fin whip, not a foot glued to the shin
##             J63 toes   "stroke" windows: each toe bone bends through >= TOE_RANGE deg
##             J64 idle   "calm" windows: each ankle >= ANK_IDLE and each toe >= TOE_IDLE deg (ankle circles, toe curls)
##                   Swimming, both toe tips and foot tips pass J11 too. The hanging-shin rule stays in J20.
##                   Planted fault --fault stiffoot: ankles and toes frozen (rig.swim_foot_gain 0), caught by J62 J63 J64.
##  J71 swim         (motion hybrid lever 4b, re-based lever 4d; outside this file: tests/check_swim_calib.py on the
##                   BS_STICK_DUMP of B101, and B70 for the stop's glide line) the swim measured on the drawn skeleton
##                   against the art direction, Abzu's diver (tools/mocap/swim.py abzu / wave4 / still / tread /
##                   transition / turn_lead): no kick-freeze (the share of frames with every leg joint still, the
##                   longest such run), the wave's lag head to toe, the trunk's bend, the heave growing to the toes,
##                   no pike, the speed's surge with each kick; a boost as a faster beat, not a harder kick; wrists
##                   trailing the pelvis, no elbow wing; the head lifted a little; the head's lead, the body's curve
##                   and closed legs in a turn; hover to cruise time and hand speed; the hover as a tread (the hands'
##                   scull, bent elbows, knees in turn, upright). People's bands (lever 4's gates) are INFO lines.
##                   Planted fault --fault swimcalib (rig.sc_gain 0: arms not held back).
##  J72 let go      (lever 5 round 2, cases B91x26/x29/x33: let go of L2 at 2.6, 2.9, 3.3 s) within 2.5 s of letting go her
##                   trunk is 20 deg or less off plumb (a float) or 80 deg or more (a trim), and never held at 30-70 deg for
##                   more than 1 s (critique_descent fault 3: the half-trim)
##  J77 hover legs (hover_legs, Gary 11 Dec "hands only": B91 and B91c) while she hovers low and slow over the sand her legs
##                   trail out behind her, nearly in her line, as a skin diver's do (real reference: knees bent 20-45 deg,
##                   fins a little raised; plans/girl_body/motion_hybrid/hover_legs/hover_legs.md): in the case's hover window
##                   each knee is bent HL_KNEE_MAX deg or less and each shin (knee -> ankle) lies within HL_SHIN_MAX deg of
##                   the trunk's line (pelvis -> chest, backward: no shin standing straight up), both toe tips stay HL_TOE_MIN
##                   or more over the sand and the trunk lies level (HL_TRUNK deg off plumb); over the whole case no leg
##                   point (J74's flesh spheres, sole points and toe tip) comes within HL_GAP of the sand: only her hands touch
##  J78 natural touch (natural_critique.md, Gary 11 Dec 14:48Z "as natural as possible, not robotic"; divers steady on
##                   the bottom with a fingertip on a long soft arm, not two flat palms in a press-up). Every swim case:
##                   a seabed hand (tactile touch or brush) reaches at most NT_VREACH against its shoulder while she is
##                   slower than 0.6 m/s. Each tactile touch, measured on the drawn hand: the fingertips land first (the
##                   palm still NT_TILT_30 or more off flat when its centre is 3 cm over the sand, and flat (under
##                   NT_FLAT) only NT_ROLL_MIN or more after the fingertips touch); the fingertips come down along an eased
##                   curve (peak/mean speed NT_EASE or more, over NT_LOWER s); the wrist gives NT_GIVE deg or more in the
##                   0.3 s after they touch; the resting arm is long and soft (mean elbow bend NT_ELBOW or less, the elbow
##                   no more than NT_OUT outboard of its wrist, the arm NT_ANG off plumb as it comes to rest); the two hands
##                   are not on one clock (a second hand notices NT_LAG or more after the first); a tactile palm never
##                   goes before it is down nor lifts while she is still (under NT_STILL, the stick let go); the head turns
##                   NT_HEAD deg or more toward the touch between the eyes noticing it and the hand going
##  J140-J143 land (motion 10 r2, critique r1 levers 2 and 3: momentum, a run with flight, arm swing, carriage) every case
##                   that is not an act or a teleport, on level ground (the floor 0.45 m before and behind her within 3 cm,
##                   by rays), on her feet, not wading, crouching or taking up a landing. All from the drawn pose: the
##                   pelvis' speed over LD_WIN (0.10 s at any tick rate), the drawn soles' lowest points over the floor
##                   (J7's own gaps), the ankles, wrists, hips and shoulders. From the motor only: whether the stick is held
##                   J140 the stop: from the tick the stick is let go at more than LD_STOP_MIN until her pelvis moves
##                        slower than LD_STOP_END, she travels at least v0^2 / (2 x LD_BRAKE_G g) (no harder than 0.6 g);
##                        from a run (speed / sqrt(g leg) >= LD_RUN_FR) at least LD_PLANTS feet come down on the way, one
##                        of them at least LD_PLANT_AHEAD x leg ahead of her hips (a braking plant), and her trunk
##                        (pelvis to neck) comes at least LD_BRAKE_LEAN deg behind plumb
##                   J141 the run's flight: while she runs straight (>= LD_RUN_FR, 0.5 s in), both soles show daylight
##                        (lowest point over LD_OFF, 3 cm) for at least LD_FLIGHT of the time, and are never both down
##                   J142 the arms at a full walk (speed / sqrt(g leg) in LD_WALK_FR, forwards, 0.5 s in), over windows of
##                        LD_ARM_WIN: each wrist travels at least LD_ARM x leg fore-aft against the hips, passes at least
##                        LD_ARM_BACK x leg behind the hip joints, and moves against its own side's ankle (correlation
##                        at most LD_ARM_CORR). Medians over the windows
##                   J143 standing still (LD_STAND_S in): the shoulder joints within LD_STAND (2 cm) fore-aft of the hip
##                        joints. (Main passes this one: by the joints she stood plumb before the lever. Kept as a guard.)
##                   J145 setting off from a stand (the first LD_START_S s after the stick, on level ground, straight
##                        on), the foot in the air is not thrown forward: its pace against her hips, taken over
##                        LD_START_WIN, rises by no more than LD_START_ACC m/s2 from one span to the next. Main: the
##                        rig's stance look ahead carried her on at this tick's speed, so speeding up the first swing
##                        learned half way that it had half the time it was planned for (--fault ttlflat)
##                   J146 changing pace her pelvis does not drop out from under her: its fastest fall, taken over
##                        LD_START_WIN, is at most LD_SINK_START setting off at a run from a stand (the same LD_START_S;
##                        a walk's start is not judged: the full walk comes down 5 cm into every step at 1.1 m/s, its
##                        own bob) and LD_SINK_STOP stopping from a run (a run's own landing: 0.7-1.0 m/s). Before: the
##                        first landing of a run was laid out as a walk's at speed, a third of a metre ahead of a hip
##                        the foot behind had already been left by (the pelvis 7-8 cm down in three ticks), and a run's
##                        swing was handed to the walk's clock mid-flight the tick her speed crossed the blend's half
##                        (--fault landlurch: both, as before; startlunge and clockswap are the two apart, and pacestep
##                        the swing's phase pace stepped by a re-timing: tests/check_drawn.py D1 on B6 has that one)
##                   J149 the walk's vault (motion 10 r2b): walking on at a steady pace on level ground her pelvis
##                        comes down into a step at most LD_WALK_SINK, taken over LD_START_WIN (B2 at 20/30/60/120 Hz:
##                        0.64/0.57/0.57/0.46 m/s; --fault novault, the pelvis dropped by the reach safety as the
##                        swinging leg runs out: 1.18/1.18/1.12/1.12). J146's stop has --fault stoplurch (the braking
##                        plant laid out as a walk's step: 1.79-2.08 m/s at the four rates, limit 1.30)
##                        Where the walk is the measured gait whole (level ground as far as the rig looks, dry);
##                        --fault vaultsteep: a late or hurried step's fall begun only at the foothold (B40 after a
##                        frame hitch 1.60 m/s, B5 strafing round 1.39)
##                   J150 the heel's rise (motion 10 r2b): walking, a planted foot's drawn heel rise is at most
##                        LD_HEEL_LAG behind the roll its lean asks (B2 at the four rates: 0.006-0.018 rad; --fault
##                        leanlag, the roll chased as if it stood still: 0.069-0.098, the trailing knee straightened
##                        34 -> 21 deg in a tick at the walk's start, tests/check_drawn.py D1 calf 36-38 mm)
##                   J151 the gait's phase (motion 10 r2b): the error a contact finds is eased in, the share of it
##                        taken up in the contact's own tick at most LD_PHASE_TAKE per s (B2: 9.3/8.5/5.9/3.5 at
##                        20/30/60/120 Hz; --fault gaitsnap, an exponential's first tick: 12.6/14.6/17.0/18.4, every
##                        pose keyed to the phase set off at once, a fingertip 23 mm in a tick)
##                   J152-J158 the drawn joints do not snap where round 2 left them snapping (motion 10 r2 drawn;
##                        _snap_row). A snap is tests/check_drawn.py's D1, taken in the game: how far a drawn joint
##                        is, at one tick, from the middle of its places a tick before and after (knees, ankles and
##                        heels against the pelvis, an elbow against its shoulder, the pelvis and the feet in the
##                        world), at most SN_LIM (base + m/s2 x dt2), each only in the spell its root acted in, from
##                        SN_MIN_TICK Hz up. Suite's worst at 60/120 Hz, and with the root planted at 60 Hz:
##                        J152 in the two ticks after the walk's weight for level ground changes while she walks
##                             (28/19 mm; --fault lvlfade, eased by the clock with a foot in the air: B14 44 and 38; since the
##                             roll begins in terminal stance, 20 Dec, B37 40, B18 41 and B14 32)
##                        J154 0.15 s from leaving the ground without a jump (19/14; --fault airstop, the swing's
##                             speed dropped by the air follower: B94 63, B39 46)
##                        J155 an elbow as its reflex's weight runs out under SN_TAIL_W (10/6; --fault tailcut, cut
##                             off at 2 % with the reflex's own elbow solve: B93 19; since 20 Dec B94 16, B93's hand stays
##                             on the ceiling as she walks on)
##                        J156 the pelvis' height walking on level ground, any turn (30/16; --fault vaulthole, a
##                             hole in the vault's order of bells: B12 30 cm 40)
##                        J157 an elbow with no reflex on it, on the ground (26/17; --fault armstop, the arm's rest
##                             weight read from this tick's speed at a wall: B15 50)
##                        J158 the feet in the two ticks after the wading blend's legs take or leave the ground
##                             (6/5; --fault blendplane, every foot on one level plane under her centre: B18 30)
##                        J160 (motion10 r2 b12) stepping down: the knee of the leg she stands on, and the pelvis'
##                             height, while the other foot swings to a landing SN_STEP_DOWN or more under the ground
##                             it left (at most 40/23 mm at 60/120 Hz; B12 30 cm 17/6, suite's worst 30/19 on B35 and
##                             B37; --fault steplunge, her hips brought down by the swinging foot's sole plan alone,
##                             in the ticks it drops the riser: B12 30 cm at 60 Hz 65, the MPFB body's calf 89 in D1)
##                        J161 (motion10 r2 b12) the knee and ankle of a foot stepping down, its swing's clock run out,
##                             as it comes down on its landing (at most 25/15 mm; B37 11/6; --fault legsnap, the sole
##                             stepped down in one tick by the leg's clearance of the tread behind it: B37 at 120 Hz
##                             46, proved at 120 Hz, the rate whose phase leaves the foot waiting over its tread)
##                        (J153, the pre-swing roll's first tick, --fault prestall, and a lifting foot's roll at the
##                        level's take, --fault rollstop, are 23 against 14 mm and 24 against 10 on their cases but
##                        not apart from other cases' clean worst: both are proven in tests/run_all.sh by
##                        tests/check_drawn.py on their case's drawn frames, as is every fault above)
##                   J147 grounding out of a swim (at more than LD_GROUND_MIN) she keeps her speed: her eye, which
##                        is the camera, slows by no more than LD_GROUND_DEC over the next LD_WIN. Before: the
##                        standing capsule was put into the sloping floor that tick and the slide took the beach for
##                        a wall (--fault groundstop). With her speed kept, her feet come down with her until her legs
##                        carry her (foot_placer `arriving`): J148, in the LD_ARRIVE_S after such a grounding no ankle moves
##                        faster than LD_ARRIVE_V against her pelvis (--fault groundstep: the gait steps from the first tick)
##                   J144 (only under AO_GIRL_BODY=mpfb, as J121) standing still, the drawn pelvis and rib cage (each its mean over the time she stands, so over her breath)
##                        (spine_03) are within LD_REST_TILT deg of the attitude the mesh was modelled standing in (its
##                        bind frames): the rig's neutral spine was the stand-in's, added whole to a mesh that carries
##                        its own (critique r1 N6). Planted fault --fault swayback (the whole neutral spine: main)
##                   Planted faults: --fault nobrake (the stick's lag alone, no braking plant, no lean: J140), runmain
##                   (the hand-set run clock: J141; and J70's run flight in tests/check_gait_calib.py), armstroll (the
##                   measured stroll's arm swing at every speed: J142), leanback (the trunk carried 6 deg back: J143),
##                   landmain (the first three together: main's B2 / B4 / B62 before the lever)
##  J74-J76 support (every case, walking on land: shore pose, not airborne, not the run gait (placer run_w <= 0.5), not while
##                   a jump's landing is taken up, SUP_GRACE after any of those; body_rig / foot_placer SUPPORT)
##             J74 support  walking has no flight: a tick with no foot in contact (both placer feet swinging, or both
##                          soles' lowest point more than SUP_OFF above the ground) may only be the one tick of a
##                          hand-over; two running fail. The longest spell and the total are reported.
##             J75 landing  a swing ends by arriving: at touch-down (the placer's own sub-step) the planned sole is
##                          within LATE_GAP of its landing ground and the ankle within LATE_XZ of its spot, and no
##                          swing is put down by a wait cap (placer land_late)
##             J76 hover    a swinging foot is not held near its landing: once past the furthest point of its swing,
##                          the ankle within HOVER_NEAR of where it lands makes HOVER_STILL of headway towards it in
##                          every HOVER_S until it touches down (waiting there, it does not)
##  J40-J44 head     (every case with the skeleton; head upgrade block at the end of this file) eyes, gaze lead,
##                   blinks and lids, jaw, neck segments. Planted fault --fault eyelimit: the eyes lose their limits.
##  Rest and ride (cases B48-B55, lettered, opts "act"; core/m02_motor/body_act.gd, core/m04_body/pose_rest.gd, pose_ride.gd):
##  J14 grip       riding (latched), each palm centre (hand frame (0, 0.04, 0)) within 2 cm of its grip marker
##  J15 creature   the J6 spheres (radius less 2 cm) never inside the creature stand-in's body ellipsoids, wings or
##                 fins (hands and forearms may touch the fin they hold) for 3 ticks running
##  J16 resting    seated or lying, each ankle stays within 1 cm of where it came to rest (no foot drift)
##  J17 outcome    the case reaches the phases it expects (sat / lay / rode / stood up and walked off) or is refused
##                 when it should be (too small, grips too wide, out of reach)
##  J4 uses Thalassa's seated / lying neck limits (yaw 1.12 / 1.15, pitch -0.62..0.72 / -0.34..0.56) while resting.
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Body := preload("res://adapters/godot/player_body.gd")
const Motor := preload("res://core/m02_motor/player_motor.gd")
const Worlds := preload("res://tests/harness/test_worlds.gd")
const Rig := preload("res://core/m04_body/body_rig.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")

# canonical body: the measured lengths (Route A lever 1, core/m04_body/body_lengths.gd; was Thalassa's 1.38 m) and limits
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")
const HandRig := preload("res://core/m04_body/hand_rig.gd")
static var LEN: Dictionary = BodyLengths.values()
static var UPPER_ARM: float = LEN.upper_arm_len
static var FOREARM: float = LEN.forearm_len
static var THIGH: float = LEN.thigh_len
static var SHIN: float = LEN.shin_len
const LEN_TOL := 0.03        # J120
const CL_SPAN := 0.45        # J130-J135: the floor this far before and behind her gives the grade she is on
const CL_GRADE := 0.20
const CL_GRACE := 0.40
const CL_TURN := 0.6          # rad/s: turning faster she is turning round on the slope, not climbing it
const CL_WIN := 0.10         # the pelvis's rates are taken over this long (two ticks at 20 Hz)
const CL_PAIR_S := 0.10      # J130
const CL_RISE_MAX := 0.36    # J130 (x leg: two stair risers are 0.48)
const CL_DS_S := 0.20        # J131
const CL_STALL := 0.25       # J132
const CL_STALL_S := 0.20
const CL_DROP := 0.015       # J133
const CL_LEAN_LO := 0.25     # J134
const CL_LEAN_HI := 0.75
const CL_LEAN_GRACE := 0.80
const CL_STEP := 0.36        # J135
const LD_WIN := 0.10         # J140-J143: the drawn pelvis' speed is taken over this long (two ticks at 20 Hz)
const LD_LEVEL := 0.03       # m: level ground: the floor LD_SPAN before and behind her within this of the floor under her
const LD_SPAN := 0.45
const LD_TURN := 0.6         # rad/s
const LD_OFF := 0.03         # m: a sole this far over the ground shows daylight under it (J140 landings, J141 flight)
const LD_DOWN := 0.012       # m: and this near it is on the ground
const LD_RUN_FR := 0.80      # J140, J141: speed / sqrt(g leg) from which she is running (2.1 m/s on her 0.706 m leg)
const LD_BRAKE_G := 0.60     # J140: the hardest a stop may be, as a mean deceleration in g (feet on the ground: about 0.5-0.6 g without a skid)
const LD_STOP_MIN := 1.0     # J140: m/s: stops from slower than this are not judged
const LD_STOP_END := 0.15    # J140: m/s: stopped
const LD_PLANTS := 2         # J140: from a run, landings between letting go and standing
const LD_PLANT_AHEAD := 0.30 # J140: x leg: from a run, the furthest of those landings ahead of the hips (a braking plant: 0.2 m, critique r0 F5)
const LD_BRAKE_LEAN := 2.0   # J140: deg: from a run, the trunk comes at least this far behind plumb as she brakes
const LD_FLIGHT := 0.25      # J141: share of a run with daylight under both soles (critique r0 F6; people 0.43-0.60 by markers)
const LD_RUN_MIN := 1.0      # J141: s of running before it is judged
const LD_WALK_FR := Vector2(0.44, 0.68)     # J142: a full walk: speed / sqrt(g leg) (1.16-1.79 m/s)
const LD_ARM := 0.33         # J142: x leg: the wrist's fore-aft travel against the hips, each cycle (0.23 m; people at her speed about 0.3)
const LD_ARM_BACK := 0.04    # J142: x leg: and it passes this far behind the hip joints
const LD_ARM_CORR := -0.5    # J142: wrist against the same side's ankle, fore-aft: opposite
const LD_ARM_WIN := 1.1      # J142: s
const LD_STAND_S := 1.0      # J143: s standing still before it is judged
const LD_STAND := 0.02       # J143: m: shoulders fore-aft of the hips
const LD_REST_TILT := 4.0    # J144: deg: standing, the pelvis and the rib cage this near the attitude the mesh was modelled standing in
const LD_START_S := 0.8      # J145: s: setting off from a stand, this long from the stick is the start
const LD_START_WIN := 1.0 / 30.0     # J145: s: the pace of the foot in the air against her hips is taken over this long (a tick at 20 and 30 Hz)
const LD_GROUND_MIN := 1.0   # J147: m/s: groundings out of a swim slower than this are not judged
const LD_GROUND_DEC := 12.0  # J147: m/s2: the most her eye slows over the LD_WIN after she grounds (B17 60 Hz: 5; with the standing body put into the sloping floor, all of 3.4 m/s in a tick: 32)
const LD_ARRIVE_S := 0.6     # J148: s after grounding out of a swim (at more than LD_GROUND_MIN)
const LD_ARRIVE_V := 6.5     # J148: m/s: the fastest an ankle moves against her pelvis in that time
const LD_SINK_START := 0.90  # J146: m/s: setting off at a run from a stand (the same LD_START_S), the fastest her pelvis comes down, over LD_START_WIN (B81 at 20/30/60/120 Hz: 0.49-0.66; with the first landing laid out as a walk's at speed 1.23-1.62)
const LD_TRAVEL_TURN := 1.0   # J149: rad/s: her travel's direction turning less than this over 0.3 s is a steady walk (wandering as she walks: 0.4-0.9; strafing round a circle: 1.2-2.0)
const LD_HEEL_LAG := 0.03    # J150: rad: walking, how far a planted foot's drawn heel rise is behind the roll its lean asks
const LD_PHASE_TAKE := 11.0  # J151: /s: walking, the share of a contact's phase error taken up in its first tick, per s (eased in: 3.5-9.3 at 120-20 Hz; taken at once by an exponential: 12.6-18.4)
const LD_WALK_SINK := 0.85   # J149: m/s: walking on at a steady pace on level ground, the fastest her pelvis comes down, over LD_START_WIN
const LD_SINK_STOP := 1.30   # J146: m/s: and stopping from a run (a run's own landing brings it down at 0.7-1.0; a swing handed to the walk's clock mid-flight, with that lunge's timing, 1.9)
const SN_AIR_S := 0.15      # J154: s after she leaves the ground
const SN_TAIL_W := 0.05     # J155: a reflex weight under this and falling is its hand-back's tail
const SN_LIM := {"J152": [0.0187, 62.4], "J154": [0.015, 72.0], "J155": [0.0072, 26.4], "J156": [0.015, 72.0], "J157": [0.0173, 67.2], "J158": [0.0133, 9.6], "J160": [0.01733, 81.6], "J161": [0.01167, 48.0]}     # m, m/s2: each snap's limit is [0] + [1] x dt2 (J152 36/23 mm at 60/120 Hz, J154 35/20, J155 14.5/9, J156 35/20, J157 36/22, J158 16/14)
const SN_STEP_DOWN := 0.10  # J160: m: a landing this far under the ground the foot left is a step down
const SN_MIN_TICK := 60     # J152-J158 are judged from this rate up: at 20 and 30 Hz one tick of an ordinary swing is itself 80-180 mm of second difference (tests/check_drawn.py allows 112 mm at 20 Hz), and a 3 cm snap cannot be told from it
const LD_START_ACC := 70.0   # J145: m/s2: and it does not rise by more than this from one such span to the next (B81 at 60 Hz: 44 with the look ahead on her acceleration, 105 at this tick's speed; at 30 Hz 36 / 56, at 20 and 120 Hz the planted fault does not show here: the lurch is a matter of which tick the swing learns of it)
const BONE_TOL := 0.001
const SPAN_TOL := 0.20
const SPAN_ABS := 0.015
const ELBOW_MAX := 143.0
const KNEE_MAX := 133.0
const FLIP_MIN_FLEX := 20.0
const KNEE_BACK_TOL := 0.03
const NECK_TOL := 0.02
const HEAD_CHEST_MAX := 100.0
const POP_REL := 14.0
const PELVIS_JUMP := 0.12      # m per 1/60 s against the eye (a longer tick may move further, a shorter one is not held tighter)
const PEN_RUN := 3
const PEN_MARGIN := 0.02
const SOLE_UNDER := 0.02
const STAND_GAP := 0.03
const SLIDE_MAX := 0.03       # a planted foot: heel or ball may drift at most 3 cm over the whole stance (the other rolls)
const HOVER_GAP := 0.03       # a planted foot: lowest sole point at most 3 cm above the ground...
const HOVER_RUN := 6          # ...for more than this many ticks
const SUP_OFF := 0.01         # J74: a sole this far above the ground is not in contact
const JP_CROUCH := 0.06; const JP_RUN := 2.0; const JP_WIDE := 0.62; const JP_SPRINT := 3.5; const JP_SPRINT_S := 3.4     # J163: m, m/s, m, m/s, s
const WAY_V := 0.6; const WAY_ANGLE := 0.6; const WAY_S := 0.6     # J162: m/s, rad, s
const PLANT_AIR_MAX := 0.007      # J159: m over its rest gap: the most a planted foot's sole stays off the ground (13 mm of daylight under the plate; the measured mesh's own bar, J121, is 10 mm while the plate is down)
const PLANT_AIR_S := 0.05         # J159: s: for this long (and from this long after its touch-down)
const SOLE_REST := 0.006      # the sole points here are 46 mm under the ankle, the rig's ankle stands 52 mm over the ground
const HOVER_STILL := 0.005    # J76: m: headway towards its landing that counts (a foot waiting over its landing shakes +-3 mm)
const SUP_GRACE := 0.30       # J74-J76: s after a flight, the run gait or a landing before walking is judged
const LATE_GAP := 0.02        # J75: m the planned sole may be above its landing ground when the swing is ended
const LATE_XZ := 0.03         # J75: m the ankle may be from its landing spot then
const HOVER_NEAR := 0.04      # J76: m
const HOVER_S := 0.10         # J76: s
const TORSO_R := 0.085
const TORSO_SINK := 0.03
const JIT_AMP := 0.001          # m
const JIT_AMP_DIR := 0.0035      # rad (0.2 deg)
const JIT_AMP_BREATH := 0.002
const JIT_WIN := 0.5             # s
const JIT_MAX := 6               # reversals per JIT_WIN
const JIT_BIG := 15.0            # x JIT_AMP: a stretch longer than this is deliberate motion, not a shake
const SenseContext := preload("res://core/m04_body/sense_context.gd")
const BM := preload("res://core/m04_body/body_math.gd")
const BRAIN_GAZE_YAW_PAD := 0.10
const BRAIN_SWIM_OFF_LOOK := 1.0  # rad: the brain's turn from the look while swimming (its reach window 0.92 x blend <= 0.66)
const BRAIN_HEAD_RATE := 4.0      # rad/s, neck yaw and pitch
const BRAIN_PINGPONG := 4.0       # s
const BRAIN_FOCUS_GAP := 0.5      # s between new things looked at (the brain's shortest scan beat after a loss is 0.55)
const BRAIN_SOUND_GAP := 4.6      # s, the brain's sound refractory
const BRAIN_FLICKER := 0.3        # s: a target replaced by another sooner than this is a flicker
const BRAIN_MAX_HZ := 0.6
const BRAIN_SIG_RATE := 2.5
const BRAIN_AMP_RATE := 1.0
const BRAIN_RATE_RATE := 1.0
const BRAIN_EFFORT_GAIN := 1.3
const BR_PHASE_MAX := 16.5        # rad/s: stroke / kick phase rate (swim calib: people kick up to 2.5 Hz flat out; the sprint here is 1.95 Hz + the lock)
const BR_REST_MM := Vector2(4.0, 10.0)     # (spine r1: critique r5 section 4 asks 5-10 mm of chest rise at rest; was 1.5-6, a plank's 2.9)
const BR_EXERT_MM := Vector2(8.0, 22.0)    # (spine r1: was 3-12)
const BR_FLEX_DEG := Vector2(2.0, 6.0)     # (spine r1) resting breath: the rib cage (spine_03) bends this far against the lumbar (spine_01), any orientation
const BR_EXERT_GAIN := 1.4
const BR_LOCK_ERR := 0.12         # turns
const BR_LAND_RATIO := 0.20       # |cadence / breath - N|
const BR_GLANCE_SHARE := 0.5
# posture (J30..J35): deg and cm
const POS_ELBOW := Vector2(10.0, 22.0)
const POS_HAND_FWD := Vector2(0.0, 9.0)
const POS_HAND_OUT := Vector2(6.0, 13.0)
const POS_PALM := Vector2(-5.0, 35.0)
const POS_HEAD_FWD := Vector2(-1.5, 3.5)
const POS_HEAD_PITCH := 6.0
const POS_SH_PROT := 0.3
const POS_SH_DROP := 6.0
const POS_THORACIC := Vector2(-9.0, -2.0)
const POS_PELVIS := Vector2(2.0, 9.0)
const POS_KNEE := Vector2(6.0, 18.0)
const POS_STANCE := Vector2(12.0, 25.0)
const POS_PELVIS_ANK := 3.0
const POS_WALK_ELBOW := Vector2(10.0, 50.0)
const POS_WALK_ELBOW_FRONT := 22.0
const POS_RUN_ELBOW := 70.0
const POS_WALK_ELBOW_TOP := 60.0   # J36: the most a walking elbow may close (a whipped forearm, "noodles", goes past)
const POS_RUN_ELBOW_TOP := 130.0   # J36: running (motion hybrid lever 3: people hold ~109 deg, cycle peaks 113-129 in CMU runs; was 100 for the old 0.75-1.50 rad bend)
const POS_RUN_ELBOW_MEAN := 95.0   # J36: running, the elbow's mean flex (deg). People: CMU runs 102.5-115.2, mean 109.4 (tests/data/gait_bands.json run elbow_mean); 7 deg under their lowest. Springs starved of time (--fault noodle, Mac 28 Nov) no longer whip the run's key-pose arm past the top: they leave it open, mean 79 at 20 Hz
const POS_RUN_FA_SWING := 30.0     # J36: running, the forearm's fore-aft swing (deg, max - min): springs starved of time lag it to ~16
const POS_RUN_HAND_HIP := 2.0
const POS_RUN_HAND_CHEST := 0.0     # J35: (motion hybrid lever 3) people's running hands reach the chest's height at their highest (CMU runs: wrist max -0.016..+0.008 leg from Spine1), not above; was -5 cm for the old arm
# J20 swim wave (see the header)
# (swim abzu, lever 4b: the gates are the art direction's now, Abzu's diver, not a sprinter's; each change's reason in
#  plans/girl_body/motion_hybrid/lever4b/swim_abzu.md)
const WAVE_LAG_MIN := 0.05        # rad of a wave: each joint down the chain from the PELVIS lags the one before by at least this (the rib cage is still: its lag is noise)
const WAVE_LAG_TOTAL := Vector2(0.6, 4.5)   # rad of a wave, pelvis to toe (was chest to toe 1.5..6.0)
const WAVE_CHEST_MM := Vector2(2.0, 20.0)   # the wave runs through the rib cage, small (swim wave4; lever 4b/4c: 0..12, a still rib cage over a rocking pelvis)
const WAVE_PELVIS_RATIO := 1.5      # (swim r5: the trunk is stiff, the pelvis rides 1.8-1.9 x the chest; the growth is in the legs. 2.0)
const WAVE_TOE_RATIO := 2.5
const WAVE_HEAD_MM := 14.0       # the head heaves at most 0.02 body heights peak to peak (was 40, people's sprint heave)
const WAVE_HIP_RANGE := 22.0      # deg, thigh against the body axis, over a kick (was 30: a diver's straight-leg kick is smaller, still from the hip)
const WAVE_KNEE_MAX := 35.0       # deg (was 72, a sprinter's knee: freedivers keep the legs near straight)
const WAVE_KNEE_BOOST_MAX := 50.0     # deg, a boost's ("sprint" windows) (swim r7; critique r6 fault 6: "the boost is quicker, not bigger", the knee near 25 deg at its down-beat: a boost kicks harder, 35 deg and more at the down-beat, J71)
const WAVE_SHIN_MAX := 60.0       # deg off straight behind her travel
const WAVE_PITCH_MAX := 14.0      # deg: mean body pitch over her travel direction
const WAVE_CALM_RATIO := 0.5
const WAVE_BEND_MIN := 1.5        # deg: the pelvis segment against the chest segment, over a stroke window (swim r5: the fourth critique's worst fault was the trunk pivoting, shoulder-hip pitch 12.6 deg in the world against 5 asked; a stiff trunk on a fast wave bends 2-3 deg and the legs swing from the hip. Round 4: 10, lever 4c: 15)
# swim mix (J60..J64, see the header)
const MIX_STD := 0.08             # J60: the flutter share's std dev over a "mix" window
const MIX_RANGE := 0.25           # J60: and its range
const MIX_RATE := 0.6             # J60: its rate, 1/s, at most
const MIX_ACC := 3.0              # J60: its rate's change, 1/s^2, at most (no step in the rate)
const MIX_SCISSOR := 0.15         # J61: m, the widest kick's scissor (left - right ankle toward her back, peak to peak; swim wave4: was 0.20, the critique asks the feet closer)
const MIX_SCISSOR_RATIO := 0.60   # J61: the narrowest kick's scissor at most this share of the widest
const ANK_RANGE := 24.0           # J62: deg of ankle (plantar / dorsiflexion) over a stroke window, each leg (swim abzu: was 28 at twice the beat; the fin's whip goes with the shin's speed)
const ANK_LAG := Vector2(0.3, 2.8)   # J62: rad of kick phase the ankle's pointing lags the knee's bend
const TOE_RANGE := 15.0           # J63: deg of toe bend over a stroke window
const ANK_IDLE := 6.0             # J64: deg of ankle over a calm window (hovering: the ankles circle)
const TOE_IDLE := 5.0             # J64: deg of toe bend over a calm window (slow curls)

## Open cases, listed so the suite still gates everything else: a KNOWN case may fail (reported, not counted against
## the exit code); every other case must pass, and a KNOWN case that starts passing is reported so it can come off.
## Each entry says what fails and why, as found; fix one, then delete its line.
const KNOWN := {
	# empty since 27 Nov round 3: B35/B36 (30 deg slope across) and B37 (stairs) pass at 30/60/120 Hz
	# 4 Dec (swim calib): B110 (lagoon cruise, the right shin's wave a little early in the turn near the sand) passes at
	# 20 / 30 / 60 / 120 Hz since the legs' wave runs 2.75 rad behind the chest's: off the list.
}

var tick := 60
var monkey_runs := 0
var monkey_secs := 60.0
var only := ""
var fault := ""
var fault_beside := false
var fault_bare := false
var out_path := ""
var cases: Array = []
var ci := -1
var cur := {}
var rec := {}
var world: Node3D
var body
var env
var rig
var wq
var renv := {}
var t := 0.0
var t_n := 0     # (swim r10) ticks into the case: t is t_n / tick (see _physics_process)
var warm := 0
var prev := {}
var ref_spans := {}
var results: Array = []
var kit := {}
# --film <dir>: render every case that is not KNOWN (needs a renderer: xvfb-run ... --rendering-driver vulkan
# --fixed-fps 15), one PNG per frame into <dir>/<case>/, with the case name and live checks written on screen.
# --shard i/n runs every n-th case starting at i (to film in parallel).
const Mannequin := preload("res://adapters/godot/mannequin.gd")
var film := ""
var film_head := false      # --head: a near three-quarter front camera on her head and chest, gaze ray and things she senses drawn (brain films)
var film_marks: MeshInstance3D
var film_fill: DirectionalLight3D     # (head upgrade) face fill light in --head films
var film_snd := []          # [pos, t] of each sound as it rings, drawn 1 s
var film_close := false     # --close: a near side-on camera that frames the body (Gary: clearer, bigger shots of the body), 30 fps
var cam_side := Vector3.ZERO
var film_hands := false     # --hands: (fingers 0.1) the close camera near her hands, both in frame
var film_hands_c := Vector3.INF
var film_turn := -1.0     # --turn T: the turnaround stills at t = T (lever 2)
var turn_k := -1           # the view being shot (-1: not yet; 8: done)
var turn_busy := false
const TURN_VIEWS := [["front", Vector3(0, 0, 1)], ["back", Vector3(0, 0, -1)], ["side_l", Vector3(-1, 0, 0)], ["side_r", Vector3(1, 0, 0)],
	["top", Vector3(0, 1, 0.02)], ["bottom", Vector3(0, -1, 0.02)], ["q_above", Vector3(0.6, 0.55, 0.6)], ["q_below", Vector3(0.6, -0.55, 0.6)]]     # (right, up, forward) shares
var film_trunk := ""     # --side / --top: (spine r2) the trunk from the side or from above, framed on the chest-pelvis midpoint
var film_front := false     # --front: the close camera, three-quarter front (posture: shoulders, chest, hands, stance width)
var film_legs_tgt := Vector3.ZERO
const FILM_TRACK_S := 0.5       # s: the close camera's target is the pelvis' path low-passed over this long
var film_track := Vector3.ZERO  # the close camera's low-passed target and its velocity
var film_track_v := Vector3.ZERO
const FILM_BOX_MIN_S := 0.2     # s: (swim r6) the kick-free box when she does not kick
const FILM_BOX_GROW := 0.6      # s/s: (swim r6) the box lengthens at most this fast (it shortens at 2 s/s)
const FILM_BOX_ERR := 0.08      # m: (swim r6) the box no longer than her change of speed lets it be: a box T long trails a steady acceleration a by a T^2 / 12
var film_ph := []               # (swim r6) the motor's kick phase at each film frame (the box spans exactly one kick)
var film_box_t := 0.2           # (swim r6) the box's length now, s
var film_dev := []              # (swim r6) per film frame: Vector2(s, px) the body's centre from its place in the close frame
var film_hist := []             # (swim r5) the close camera's history, the last 5 s: [the body's centre (r6; r5: the motor's eye point), its velocity] each frame
var film_n := 0                 # (swim r6) frames the close camera has followed in this case (a film, or a pool case's stick dump)
# (swim r8; critique r7 fault 3: "the film camera makes [letting go] a lurch": its box target fell from 6.15 to
# 2.71 m/s in 4 frames as the box shrank at the release) the camera is a critically damped dolly now: it runs on its
# own velocity, fed forward from the motor's (kick-free while she kicks: the speed's mean over exactly one kick,
# carried to now by the kick-free change of speed), and is held to the box target (the framing) by a critically damped
# spring, stiffer while she kicks (the box nulls the kick) than not. No box length is switched at the release.
# (swim r9 finish) ROOT of the boost onset's framing, 74 px (65 with the box target's trapezoid and the gap below; J71
# GATED_FILM 60): the fed-forward kick-free speed (the kick's mean carried to now by the change of speed against a
# kick ago) runs 0.3-0.5 m/s over hers for 0.4 s after a boost's first strokes, as the surge grows kick on kick (a kick
# ago was a cruise kick: a smaller surge at the same phase), and the 6 rad/s spring let the dolly run that error 9 cm
# past its box target (a steady velocity error dv leaves a critically damped spring 2 dv / w off), on top of her centre
# 10-14 cm behind its kick's mean at the slow end of a boost kick: 65 px at 18.3 s. 10 rad/s: 56-59 px at 20-120 Hz.
# Kicking, the spring is 10 rad/s: the box target holds the dolly (the box nulls the kick, so the stiffer spring passes
# no beat: the cruise bob 1.46 -> 1.26 cm); FILM_DOLLY_ACC (0.35: stiffer only while the kick-free speed changed at
# 1-2.5 m/s2, which it reads a kick late) is gone. Letting go, the spring falls to 3 rad/s at once (its weight is the
# least of the eased kick weight and the kick weight now): as she lets go the box shrinks and its target loses the
# kick's nulling, so the target is no longer the framing the stiff spring was for, and eased out over 0.3 s (FILM_KICK_W
# 10-14) the 10 rad/s spring hauled the dolly onto it: a 5.5 m/s2 frame, cam_rel1_acc 3.6-3.7 at 30 Hz (3.43-3.48 at
# 20-120 Hz with the drop). Only the spring's stiffness steps, so the dolly's place and speed stay smooth (its
# acceleration takes up her braking over 0.1 s: 1.3-1.5 m/s2 a frame at the boost's release); taking a kick up it
# stiffens eased
const FILM_DOLLY_W := Vector2(3.0, 10.0)      # rad/s: the dolly's spring to the box target, not kicking .. kicking (critically damped)
const FILM_KICK_W := 10.0                      # rad/s: how fast the dolly takes her kicking up (critically damped, stepped exactly); letting go is at once
const FILM_OFF_W := Vector2(8.0, 3.0)         # rad/s: her body's centre off the motor's point, followed critically damped (not kicking .. kicking: the kick's heave nulled)
const FILM_LAUNCH_W := 6.0                    # rad/s: through a push-off the dolly rides the body's centre itself (the motor's point stands while she turns about her centre) (swim r10: 3 -> 6: the rig's kick drawn through the tip moves her body's centre on its beats, and at 3 the frame let it 27 px in 0.2 s, J71 cam_push_body_px 25; at 6 23-24, the camera's acceleration 3.1 m/s2)
const FILM_FLOOR_GAP := Vector2(0.3, 1.2)     # m: her lower foot over the floor under it: the dolly rides the body's centre from 1.2 m (not kicking) to wholly at 0.3
const FILM_FLOOR_W := 20.0                    # rad/s: how fast it takes that ride up or lets it go (critically damped)
# (swim r9) her body's segments for the camera's centre of mass: [from, to, mass share, the segment's centre along it]
# (tools/mocap/swim.py SEGMENTS: Dempster's, the trunk with the head's from the neck)
const FILM_SEGMENTS := [["neck", "head", 0.067, 1.0], ["neck", "pelvis", 0.426, 0.45],
	["shoulderL", "elbowL", 0.026, 0.58], ["shoulderR", "elbowR", 0.026, 0.58], ["elbowL", "wristL", 0.019, 0.60], ["elbowR", "wristR", 0.019, 0.60],
	["hipL", "kneeL", 0.148, 0.36], ["hipR", "kneeR", 0.148, 0.36], ["kneeL", "ankleL", 0.048, 0.44], ["kneeR", "ankleR", 0.048, 0.44],
	["ankleL", "toeL", 0.013, 0.50], ["ankleR", "toeR", 0.013, 0.50]]
var film_cam := Vector3.ZERO     # (swim r8) the dolly: its place and velocity (the close camera's target)
var film_cam_v := Vector3.ZERO
var film_dk := Vector2.ZERO      # (swim r8) how far she kicks, and its rate (critically damped)
var film_dl := Vector2.ZERO      # (swim r8) how far the dolly rides the body's centre (a push-off), and its rate
var film_df := Vector2.ZERO      # (swim r8) how far the dolly rides the body's centre (her feet at the floor), and its rate
var film_off := Vector3.ZERO     # (swim r8) her body's centre off the motor's point, followed, and its rate
var film_off_v := Vector3.ZERO
var film_vff := Vector3.ZERO     # (swim r8) the dolly's fed-forward velocity last frame
var film_vbc := Vector3.ZERO     # (swim r8) the body centre's velocity, smoothed 0.05 s
var film_mv := []                # (swim r8) per film frame, with film_ph: [the motor's level speed, its vertical speed]
# (swim r9 finish) with the box target's trapezoid (below), ROOT of the rest of cam_rel1_acc, 4.1 m/s2 (J71
# GATED_R8_CAMERA 3.6), and of cam_rel2_over: kicking, the dolly rides her kick-free velocity, which differs from the
# motor's by the surge's phase (0.2-0.5 m/s); round 8 lerped the fed-forward velocity from the one to the other by the
# kick weight, so letting go it stepped by that gap in the weight's 0.3 s, on top of her own braking (2.7 m/s2). The
# gap is held as she lets go and eases out critically damped at FILM_GAP_W: the dolly brakes with her body, its speed
# easing onto the motor's (3.5 m/s2 at most)
const FILM_GAP_W := 4.0                        # rad/s: letting go, her kick-free velocity's gap over the motor's eases out at this rate (critically damped, exact)
var film_gap := Vector3.ZERO     # (swim r9 finish) her kick-free velocity over the motor's, and its rate: held and eased out as she stops kicking
var film_gap_v := Vector3.ZERO
# (swim r10; critique r9 fault 7: "the idle bob hidden: the camera target bobs 11.4 cm, so the head moves 7 px on screen
# against 10.2 cm in the world", and the toes leave the bottom of the frame in the hover and the float) hanging still
# (not kicking, under FILM_IDLE_V.y m/s, not pushing off) the dolly's height follows her body's centre slowly
# (FILM_IDLE_W, critically damped, nothing fed forward: a camera operator holding the frame while she bobs, so the bob
# shows), FILM_IDLE_DROP under it (she sits higher in the frame: her hanging toes inside it); its share comes in and
# goes critically damped at FILM_IDLE_K
const FILM_IDLE_V := Vector2(0.25, 0.60)      # m/s: her speed over which the idle's hold gives way to the dolly
const FILM_IDLE_W := 0.20                     # rad/s: hanging still, the dolly's height follows her this slowly ...
const FILM_IDLE_W_FAR := 3.0                  # rad/s: ... and this fast once she is FILM_IDLE_BAND.y off its height (a drift, not a bob)
const FILM_IDLE_BAND := Vector2(0.05, 0.12)   # m
const FILM_IDLE_DROP := 0.04                 # m: ... this far under her body's centre
const FILM_IDLE_K := 2.5                      # rad/s: how fast the idle's hold comes in and goes (critically damped)
var film_idle := Vector2.ZERO                 # the idle hold's share, and its rate
var film_iy := Vector2.ZERO                   # the idle hold's height and its rate
# (swim r10; critique r9 fault 7: "the toes stay inside the frame in the hover and float, or the frame widens") upright
# in the water her body is 1.6 m from the head's top to the toes (0.7 m over her centre of mass, 0.9 under it, legs
# bent), and at the films' 2.6 m the frame under the y = 58 crop line holds 1.54 m with 40 px of headroom and the toes
# 4 px inside: it cannot hold her, nor her hover's 30 px bob on top. The frame widens as her body comes upright: the
# camera stands up to FILM_BACK further off as her pitch off level rises over FILM_BACK_PITCH (rad), critically
# damped at FILM_BACK_K (rad/s); level, swimming, it is the films' 2.6 m. The film's camera rows carry the factor
# (column 17) for the checks' projections
const FILM_BACK := 0.12
const FILM_BACK_PITCH := Vector2(0.25, 0.75)
const FILM_BACK_K := 3.0
var film_bk := Vector2.ZERO                   # the widening's share, and its rate
var film_back := 1.0                          # the camera's distance now, over its 2.6 m
## (model-agnostic) the films' 2.6 m framed Thalassa's 1.38 m body: on any body the camera stands off in proportion to
## its stature, so the frame holds the same body (J71 film headroom: the 1.45 m MPFB girl's head 24 px under the crop line)
func _film_scale() -> float:
	return (float(rig.stature_m) / 1.38) if rig != null else 1.0
var film_motes: MultiMeshInstance3D = null     # (swim r5) world-fixed motes round the camera: what her speed and heave read against
var film_above := false     # --above: (motion10 r2 film) the whole body from straight above, world-fixed (picture top = world -z)
var film_above_c := Vector3.INF     # its smoothed target and height
var film_above_h := 0.0
var film_gofs := Vector3.ZERO     # (motion10 r2 film) _film_guard: the framing shift now (world m), smoothed
var film_gk := 1.0                # its pull-back factor on the camera's distance
var film_gsel := Vector2.ZERO     # the clear view chosen: (degrees raised, degrees swung about the vertical) off the plain camera
var film_gdir := Vector2.ZERO     # and the one drawn (eased toward the chosen one)
var film_legs := false      # --legs: (swim mix) the close camera tight on the legs and feet, side-on, 720p (knees, ankles, toes)
var shard := Vector2i(0, 1)
var mq
var cam: Camera3D
var label: Label
var frame_i := 0
var film_case_dir := ""
var rig_t := 0.0      # the time the rig was last stepped with (J20 measures against the camera of that moment)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--tick": tick = int(a[i + 1])
			"--monkey": monkey_runs = int(a[i + 1])
			"--monkey-secs": monkey_secs = float(a[i + 1])
			"--only": only = a[i + 1]
			"--fault":
				# (26 Dec 2026) "x+lvlglobal": the fault x beside the one level every planted foot rolled by until then. Steps
				# went another way with it, and that way brings her to the moment that shows x; alone, lvlglobal passes there
				fault_beside = a[i + 1].ends_with("+lvlglobal")
				fault = a[i + 1].trim_suffix("+lvlglobal")
				# (2 Jan 2027) "x+noweight": the fault x drawn as it asks; with limb_weight.gd on, a hand that starts at full speed is taken up softly and x no longer shows. Alone, noweight passes there
				fault_bare = fault.ends_with("+noweight"); fault = fault.trim_suffix("+noweight")
			"--out": out_path = a[i + 1]
			"--film": film = a[i + 1]
			"--close": film_close = true
			"--head": film_head = true; film_close = true
			"--hands": film_hands = true; film_close = true     # (fingers 0.1) the close camera on her hands
			"--side": film_trunk = "side"; film_close = true
			"--top": film_trunk = "top"; film_close = true
			"--front": film_front = true; film_close = true     # (posture) the close camera from three-quarter front
			"--legs": film_legs = true; film_close = true     # (swim mix) tight on the legs and feet
			"--above": film_above = true; film_close = true     # (motion10 r2 film) the whole body from straight above, world-fixed
			"--turn": film_turn = float(a[i + 1]); film_close = true
			"--shard":
				var sp: PackedStringArray = a[i + 1].split("/")
				shard = Vector2i(int(sp[0]), int(sp[1]))
	Engine.physics_ticks_per_second = tick
	Engine.max_physics_steps_per_frame = 8
	_define_cases()
	if film != "" or shard.y > 1:
		var keep: Array = []
		for idx in cases.size():
			var c: Dictionary = cases[idx]
			var is_known := false
			for k in KNOWN:
				if c.name.begins_with(k): is_known = true
			if idx % shard.y == shard.x and not (film != "" and is_known and only == ""): keep.append(c)     # --only films a KNOWN case too
		cases = keep
	if film != "":
		root.size = Vector2i(1280, 720) if film_close else Vector2i(800, 450)     # (close films at 720p: Gary wants big body shots, 1280x720 or larger)
		var rock := StandardMaterial3D.new(); rock.albedo_color = Color(0.78, 0.72, 0.6); rock.roughness = 0.95
		# (motion10 r2 film; critique r1 "flat ground has no texture: foot slide cannot be measured") a world-space grid on
		# every level surface, films only: 10 cm checks, a line each 50 cm and a darker one each metre, laid by world
		# position (triplanar), so a planted foot reads against the ground and steps, treads, ramps and walls carry it too
		rock.albedo_texture = _film_grid_tex()
		rock.uv1_triplanar = true; rock.uv1_world_triplanar = true; rock.uv1_triplanar_sharpness = 8.0
		rock.uv1_scale = Vector3.ONE / FILM_GRID_TILE
		rock.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		Worlds.visual_material = rock
		var cl := CanvasLayer.new(); root.add_child(cl)
		label = Label.new(); label.position = Vector2(12, 8); label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Color.WHITE); label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 5); cl.add_child(label)
	print("M04 body stress: tick %d, %d cases%s" % [tick, cases.size(), "  (planted fault: %s)" % fault if fault != "" else ""])

# ---------------------------------------------------------------- cases
func _pk(move := Vector2.ZERO, yaw := 0.0, pitch := 0.0):
	var k = Packet.new()
	k.move = move; k.cam_yaw = yaw; k.cam_pitch = pitch
	return k

## The camera can't turn faster than the M01 look limit (2.4 rad/s x outer-zone boost 1.45 = 3.5 rad/s), so a
## scripted "turn round" ramps the yaw instead of jumping it.
const LOOK_MAX := 3.5
func _turn(tt: float, t0: float) -> float:
	return PI * clampf((tt - t0) * LOOK_MAX / PI, 0.0, 1.0)

func _case(name: String, kind: String, p: Dictionary, dur: float, input: Callable, opts := {}) -> void:
	if only != "" and not Array(only.split("|")).any(func(o): return name.begins_with(o)):     # --only "B12|B37": several prefixes
		return
	if OS.has_environment("BS_ZOFF") and p.has("start"):
		# phase sweep: the start shifted along z, so the gait meets each edge at another phase (one phase per rate
		# had hidden step-edge faults; Fable review 4 Dec, tests/sweep_phase.sh)
		p = p.duplicate(); p.start = p.start + Vector3(0, 0, float(OS.get_environment("BS_ZOFF")))
	cases.append({"name": name, "kind": kind, "p": p, "dur": dur, "input": input, "opts": opts})

func _define_cases() -> void:
	var flat := {"start": Vector3(-3, 0.05, 0)}      # wall world: open floor, wall along x = 1
	_case("B1 stand still", "wall", flat, 6.0, func(_t): return _pk(), {"stand": true, "moments": false, "posture": {"rest": [[3.0, 6.0]]}})
	_case("B2 walk, stop, walk", "wall", flat, 10.0, func(tt): return _pk(Vector2(0, 1) if fmod(tt, 4.0) < 2.5 else Vector2.ZERO))
	_case("B3 turn on the spot", "wall", flat, 8.0, func(tt): return _pk(Vector2(sin(tt * 2.5), cos(tt * 2.5)) * 0.25, tt * 1.2))
	_case("B4 sprint, stop dead, reverse", "wall", {"start": Vector3(-3, 0.05, 6)}, 10.0, func(tt):
		var k = _pk(Vector2(0, 1) if tt < 4.0 else (Vector2.ZERO if tt < 5.0 else Vector2(0, -1)))
		k.thrust = 1.0 if tt < 4.0 else 0.0
		return k)
	_case("B5 strafe circles", "wall", flat, 10.0, func(tt): return _pk(Vector2(cos(tt * 1.6), sin(tt * 1.6))))
	_case("B5s to one side, to the other, back, on, stop, look round", "wall", {"start": Vector3(-4, 0.05, 0)}, 14.0, func(tt):
		var go := Vector2(-1, 0) if tt < 2.5 else (Vector2(1, 0) if tt < 5.0 else (Vector2(0, -1) if tt < 7.0 else Vector2(-0.7, 0.7)))
		return _pk(go if tt > 0.5 and tt < 9.0 else Vector2.ZERO, 0.0 if tt < 10.0 else minf((tt - 10.0) * 1.5, 2.5)))
	_case("B6 zigzag at full speed", "wall", {"start": Vector3(-3, 0.05, 0), "long": 90.0}, 10.0, func(tt):
		var k = _pk(Vector2(1 if fmod(tt, 1.0) < 0.5 else -1, 1).normalized()); k.thrust = 1.0; return k)
	_case("B7 standing jumps", "wall", flat, 8.0, func(tt):
		var k = _pk(); k.jump_pressed = fmod(tt, 1.6) < 0.02; return k)
	_case("B8 running jumps", "wall", {"start": Vector3(-3, 0.05, 6), "long": 90.0}, 8.0, func(tt):
		var k = _pk(Vector2(0, 1)); k.thrust = 1.0; k.jump_pressed = fmod(tt, 1.5) < 0.02; return k)
	_case("B9 crouch walk", "wall", flat, 6.0, func(_t):
		var k = _pk(Vector2(0, 0.6)); k.descend = true; k.descend_amount = 1.0; return k)
	_case("B10 walk into a wall and push", "wall", {"start": Vector3(-1.5, 0.05, 0)}, 6.0, func(_t): return _pk(Vector2(0, 1), -PI * 0.5))
	_case("B11 walk along a wall, touching", "wall", {"start": Vector3(0.6, 0.05, 6)}, 8.0, func(_t): return _pk(Vector2(0.25, 1).normalized()))
	for h in [0.10, 0.30]:
		_case("B12 step %d cm up and back down" % int(h * 100), "step", {"h": h, "start": Vector3(0, 0.05, 2)}, 10.0,
			func(tt): return _pk(Vector2(0, 1), _turn(tt, 5.0)))
	_case("B13 step 50 cm: blocked, pushing", "step", {"h": 0.5, "start": Vector3(0, 0.05, 2)}, 6.0, func(_t): return _pk(Vector2(0, 1)))
	for ang in [15.0, 30.0]:
		_case("B14 ramp %d deg up and down" % int(ang), "ramp", {"angle": ang, "start": Vector3(0, 0.05, 4)}, 14.0,
			func(tt): return _pk(Vector2(0, 1), _turn(tt, 7.0)))
	_case("B15 ramp 60 deg: too steep, pushing", "ramp", {"angle": 60.0, "start": Vector3(0, 0.05, 4)}, 8.0, func(_t): return _pk(Vector2(0, 1)))
	_case("B16 under a low ceiling", "overhang", {"start": Vector3(0, 0.05, 6)}, 8.0, func(_t): return _pk(Vector2(0, 1)))
	var shore_io := func(tt): return _pk(Vector2(0, 1), _turn(tt, 16.0))
	_case("B17 shore: walk, wade, swim, back out", "shore", {"start": Vector3(0, 1.05, 4)}, 34.0, shore_io)
	_case("B18 shore in waves", "shore", {"start": Vector3(0, 1.05, 4), "waves": 0.5}, 34.0, shore_io)
	_case("B19 wade standing in waves", "shore", {"start": Vector3(0, 1.05, 4), "waves": 0.5}, 16.0,
		func(tt): return _pk(Vector2(0, 1) if tt < 3.4 else Vector2.ZERO))
	var swim := {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}
	_case("B20 swim cruise then sprint", "pool", swim, 12.0, func(tt):
		var k = _pk(Vector2(0, 1)); k.thrust = 1.0 if tt > 6.0 else 0.0; return k,
		{"jets": false, "wave": [{"name": "cruise", "kind": "stroke", "t": [2.5, 6.0]}, {"name": "sprint", "kind": "stroke", "t": [8.5, 12.0]}]})
	_case("B21 swim tight turns", "pool", swim, 12.0, func(tt):
		var k = _pk(Vector2(0, 1), tt * 2.2); k.thrust = 1.0 if fmod(tt, 4.0) < 2.0 else 0.0; return k,
		{"wave": [{"name": "turns", "kind": "report", "t": [2.0, 12.0]}]})
	_case("B22 swim straight up and down", "pool", swim, 12.0, func(tt):
		var k = _pk(Vector2(0, 1), 0.0, 1.3 if fmod(tt, 6.0) < 3.0 else -1.3); return k)
	_case("B23 swim backwards and sideways", "pool", swim, 10.0, func(tt):
		return _pk(Vector2(0, -1) if tt < 5.0 else Vector2(1 if fmod(tt, 2.0) < 1.0 else -1, 0)))
	_case("B24 hover still underwater", "pool", swim, 8.0, func(_t): return _pk())
	_case("B25 dive and rise to tread", "pool", {"start": Vector3(0, -3, 0), "mode": Motor.Mode.SWIM}, 16.0, func(tt):
		var k = _pk(Vector2(0, 1), 0.0, -0.9 if tt < 4.0 else 0.0)
		k.ascend = tt >= 4.0 and tt <= 11.0
		if tt > 11.0: k.move = Vector2.ZERO
		return k)
	_case("B26 tread in waves", "pool", {"start": Vector3(0, -1.2, 0), "mode": Motor.Mode.SWIM, "waves": 0.5}, 14.0, func(_t): return _pk())
	_case("B27 breach chain at the surface", "pool", {"start": Vector3(0, -1.2, 0), "mode": Motor.Mode.SWIM}, 14.0, func(_t):
		var k = _pk(Vector2(0, 1)); k.thrust = 1.0; k.ascend = true; return k)
	# (motion10 r2b; monkey seed 2001, 53.3-57 s and 13.4-14.5 s, as cases of their own) from a dive, backing up out
	# of the water with the view down (she rises backwards and breaches before her attitude has come upright), the view turned about as she falls back in (her
	# travel is forward then, along the surface) and back again; and a fall into the water from 2.5 m, backing, the view swept down through it
	# (B27b's inputs: the stick turned over at 2.6 s and the ascent 0.3 s after it. Both in one tick her left toe moved
	# 24 mm in a tick against the drawn check's 23, D1; the stick let go in the air her left arm's bend flipped in one
	# tick as she re-entered at 20 Hz, J3: an arm fault of main's, 4 ticks of it on the old lean, not this lever's)
	_case("B27b dive, back up out of the water, fall back in", "pool", {"start": Vector3(0, -2.6, 0), "mode": Motor.Mode.SWIM}, 9.0, func(tt):
		var k = _pk(Vector2(0, 1 if tt < 2.6 else -1), PI * (smoothstep(4.3, 5.2, tt) - smoothstep(5.7, 6.6, tt)), -0.75 if tt < 2.6 else lerpf(-0.55, 0.65, clampf((tt - 4.2) / 0.5, 0.0, 1.0)))
		k.ascend = tt >= 2.9 and tt < 4.2
		return k)
	_case("B27c fall into the water from 2.5 m, backing", "pool", {"start": Vector3(0, 2.5, 0), "mode": Motor.Mode.SWIM}, 7.0, func(tt):
		return _pk(Vector2(0, -1), 0.0, lerpf(0.6, -0.75, clampf((tt - 0.25) / 0.45, 0.0, 1.0))))
	_case("B28 cave 1.0 m: through the tube", "cave", {"s": 1.0, "start": Vector3(0, -10.42, 2), "mode": Motor.Mode.SWIM}, 14.0,
		func(_t): return _pk(Vector2(0, 1)), {"tight": true, "wave": [{"name": "tube", "kind": "report", "t": [3.0, 9.0]}]})
	_case("B29 cave 0.8 m: face against the mouth", "cave", {"s": 0.8, "start": Vector3(0, -10.42, 2), "mode": Motor.Mode.SWIM}, 10.0,
		func(tt): return _pk(Vector2(0, 1), 0.3 * sin(tt), 0.2 * sin(tt * 1.3)), {"tight": true})
	_case("B30 sea floor: swim along the bottom", "pool", {"start": Vector3(0, -9.3, 0), "mode": Motor.Mode.SWIM}, 10.0,
		func(_t): var k = _pk(Vector2(0, 1), 0.0, -0.5); k.descend = true; k.descend_amount = 1.0; return k, {"wave": [{"name": "floor", "kind": "report", "t": [4.0, 10.0]}]})
	_case("B31 against a 3 m/s current", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM, "current": Vector3(0, 0, 3.0)}, 10.0,
		func(_t): var k = _pk(Vector2(0, 1)); k.thrust = 1.0; return k)
	# hits: random bumps / bursts / splashes every 0.6 s, walking and swimming
	_case("B32 hits while walking", "wall", flat, 10.0, func(tt): return _pk(Vector2(0, 1) if fmod(tt, 3.0) < 2.0 else Vector2.ZERO), {"hits": 0.6})
	_case("B33 hits while swimming", "pool", swim, 10.0, func(tt): return _pk(Vector2(0, 1), tt * 0.6), {"hits": 0.6})
	_case("B34 hits while wading", "shore", {"start": Vector3(0, 1.05, 4)}, 14.0, func(tt): return _pk(Vector2(0, 1) if tt < 4.0 else Vector2.ZERO), {"hits": 0.5})
	# cases the rig review asked for
	_case("B35 ramp 30 deg diagonally, up and down", "ramp", {"angle": 30.0, "start": Vector3(-2, 0.05, 4)}, 12.0,
		func(tt): return _pk(Vector2(0.6, 0.8), _turn(tt, 6.0)))
	_case("B36 standing on a 30 deg ramp, turning", "ramp", {"angle": 30.0, "start": Vector3(0, 1.6, -2.6)}, 10.0,
		func(tt): return _pk(Vector2.ZERO if tt < 4.0 else Vector2(0.2, 0) , tt * 0.5 if tt < 4.0 else 2.0))
	_case("B37 stairs up and back down", "stairs", {"start": Vector3(0, 0.05, 3)}, 12.0,
		func(tt): return _pk(Vector2(0, 1), _turn(tt, 5.0)))
	_case("B38 jump off a 30 cm step", "step", {"h": 0.3, "start": Vector3(0, 0.35, -5)}, 6.0, func(tt):
		var k = _pk(Vector2(0, 1), PI); k.jump_pressed = tt > 1.1 and tt < 1.13; return k)
	_case("B39 sprint off a 50 cm ledge", "step", {"h": 0.5, "start": Vector3(0, 0.55, -6), "long": 60.0}, 6.0, func(_t):
		var k = _pk(Vector2(0, 1), PI); k.thrust = 1.0; return k)
	_case("B40 frame hitches while walking", "wall", flat, 10.0,
		func(tt): return _pk(Vector2(0, 1) if fmod(tt, 4.0) < 2.5 else Vector2.ZERO, tt * 0.4), {"hitch": true})
	_case("B41 teleport mid-walk", "wall", flat, 8.0, func(_t): return _pk(Vector2(0, 1)), {"teleport": 4.0})
	_case("B42 swim up into a ceiling", "ceiling", {"start": Vector3(0, -9, 0), "mode": Motor.Mode.SWIM}, 10.0,
		func(tt): var k = _pk(Vector2(0, 0.3), 0.0, 1.2); k.ascend = true; k.thrust = 1.0 if tt > 5.0 else 0.0; return k)
	_case("B43 sprint-swim into a wall", "cave", {"s": 1.0, "start": Vector3(6, -10, 2), "mode": Motor.Mode.SWIM}, 8.0,
		func(_t): var k = _pk(Vector2(0, 1)); k.thrust = 1.0; return k, {"tight": true})
	# Mac playtest: a foot poked into the sand while she hovered and drifted slowly just above the floor (pool floor y=-20)
	_case("B44 hover low over the sand", "pool", {"start": Vector3(0, -17.5, 0), "mode": Motor.Mode.SWIM}, 12.0,
		func(tt):
			# (lever 5) L2 as the game reads it (adapters/godot/input_reader.gd: descend only past half the trigger). The case
			# set descend = true under its 0.4 as well, which the game never sends: the motor's dive was a full one throughout
			var k = _pk(Vector2(0, 0.35) if fmod(tt, 4.0) < 2.0 else Vector2.ZERO, tt * 0.3); k.descend_amount = 0.4 if fmod(tt, 3.0) < 1.5 else 1.0; k.descend = k.descend_amount > 0.5; return k)
	# the brain (J9): points of interest around her (one moving, one behind, one hidden behind a rock) and loud sounds
	_case("B45 brain: swim among things, a loud sound behind, sprint and recover", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}, 22.0,
		func(tt):
			var k = _pk(Vector2(0, 0.3) if tt < 6.0 else (Vector2(0, 1) if tt < 11.0 else Vector2.ZERO), 0.35 * sin(tt * 0.4))
			k.thrust = 1.0 if (tt >= 6.0 and tt < 11.0) else 0.0
			return k, {"brain": "swim", "effort": [[2.0, 5.5], [9.0, 11.0], [20.0, 22.0]]})
	_case("B46 brain: stand idle on land, then walk, things to look at and sounds", "senses", {"start": Vector3(0, 0.05, 0)}, 20.0,
		func(tt): return _pk(Vector2(0, 0.7) if (tt >= 12.0 and tt < 16.0) else Vector2.ZERO, 0.2 * sin(tt * 0.25)), {"brain": "walk"})
	# Mac breach test: holding ascend and forward from the 2.4 m lagoon floor skimmed 20 m through the air
	_case("B47 lagoon: breach from the floor, ascend held", "lagoon_pool", {"start": Vector3(0, -1.4, 0), "mode": Motor.Mode.SWIM}, 12.0,
		func(_t): var k = _pk(Vector2(0, 1)); k.thrust = 1.0; k.ascend = true; return k)
	# (Gary's playtest 28 Nov: the test level is the 2.4 m lagoon, where she swims within a metre of the sand all the time)
	_case("B110 lagoon: cruise and turn a metre over the sand", "lagoon_pool", {"start": Vector3(0, -1.2, 0), "mode": Motor.Mode.SWIM}, 12.0,
		func(tt): var k = _pk(Vector2(0, 1) if tt > 0.5 else Vector2.ZERO, 0.5 * sin(tt * 0.6), -0.05); k.thrust = 1.0 if (tt > 7.0 and tt < 9.5) else 0.0; return k,
		{"wave": [{"name": "lagoon", "kind": "stroke", "t": [3.0, 7.0]}]})
	_define_act_cases()
	# breath master clock (J13 windows; see the header)
	_case("B60 breath: long idle stand, glances on the breath", "wall", {"start": Vector3(-8, 0.05, 0)}, 40.0,
		func(_t): return _pk(), {"brain": "free", "breath": {"rest": [10.0, 40.0], "glance": true}, "posture": {"rest": [[4.0, 40.0]]}})
	_case("B61 breath: swim hover, cruise, sprint, rest", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}, 38.0,
		func(tt):
			var k = _pk(Vector2(0, 1) if (tt >= 6.0 and tt < 24.0) else Vector2.ZERO, 0.0)
			k.thrust = 1.0 if (tt >= 15.0 and tt < 24.0) else 0.0
			return k, {"breath": {"rest": [2.0, 6.0], "exert": [24.0, 28.0], "lock": [[11.0, 15.0], [20.0, 24.0], [32.0, 38.0]]}})
	_case("B62 breath: walk, run, stop", "wall", {"start": Vector3(-8, 0.05, 18)}, 30.0,
		func(tt):
			var k = _pk(Vector2(0, 0.6) if tt < 7.0 else (Vector2(0, 1) if tt < 13.0 else Vector2.ZERO))
			k.thrust = 1.0 if (tt >= 7.0 and tt < 13.0) else 0.0
			return k, {"breath": {"exert": [14.0, 19.0], "land_lock": [[4.0, 7.0], [10.0, 13.0]]}})
	# posture (J30..J35; see the header)
	_case("B80 posture: idle stand", "wall", {"start": Vector3(-8, 0.05, 0)}, 16.0,
		func(_t): return _pk(), {"posture": {"rest": [[4.0, 16.0]]}})
	_case("B81 posture: walk, stop, run, stop", "wall", {"start": Vector3(-8, 0.05, 20)}, 26.0,
		func(tt):
			var k = _pk(Vector2(0, 0.6) if tt < 6.0 else (Vector2(0, 1) if (tt >= 12.0 and tt < 18.0) else Vector2.ZERO))
			k.thrust = 1.0 if (tt >= 12.0 and tt < 18.0) else 0.0
			return k, {"moments": false, "posture": {"walk": [[2.0, 6.0]], "rest": [[9.0, 12.0], [22.0, 26.0]], "run": [[14.0, 18.0]]}})
	# swim wave (J20 windows; see the header)
	# (swim r5: let go at 17 s out of the sprint she now DRIFTS for 3.5 s and comes upright by about 22 s (m02 drift),
	# so the rest is judged 22.5-25.5 s and the cruise into the turn starts at 26 s: 3 s later than before, 35 s in all)
	# (swim r6) let go of a sprint she drifts on speed-squared drag and eases into the float (no brake): from 4.6 m/s
	# the float is reached ~8.5 s on (was ~4 s), so the rest is judged 26.5-29.5 s (was 22.5-25.5: the settle itself)
	# and the cruise in a turn comes 4 s later
	_case("B70 swim wave: hover, cruise, sprint, rest, cruise in a turn", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}, 39.0,
		func(tt):
			var k = _pk(Vector2(0, 1) if ((tt >= 4.0 and tt < 17.0) or tt >= 30.0) else Vector2.ZERO, maxf(0.0, tt - 31.0) * 0.45)
			k.thrust = 1.0 if (tt >= 11.0 and tt < 17.0) else 0.0
			return k, {"jets": false, "wave": [{"name": "hover", "kind": "calm", "t": [1.0, 4.0]}, {"name": "cruise", "kind": "stroke", "t": [7.0, 11.0]},
				{"name": "sprint", "kind": "stroke", "t": [13.5, 17.0]}, {"name": "rest", "kind": "calm", "t": [26.5, 29.5]},
				{"name": "turn", "kind": "stroke", "t": [34.0, 39.0]}]})
	_case("B71 swim wave: slow paddle, then dive and climb at cruise", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}, 22.0,
		func(tt):
			var k = _pk(Vector2(0, 0.4) if tt < 8.0 else Vector2(0, 1), 0.0, 0.0 if tt < 9.0 else (-0.5 if tt < 15.0 else 0.5))
			return k, {"wave": [{"name": "paddle", "kind": "report", "t": [4.0, 8.0]}, {"name": "dive", "kind": "stroke", "t": [11.5, 15.0]},
				{"name": "climb", "kind": "stroke", "t": [18.0, 22.0]}]})
	# swim mix (J60..J64 windows; see the header)
	_case("B100 swim mix: long cruise", "pool", {"start": Vector3(0, -8, 70), "mode": Motor.Mode.SWIM}, 48.0,
		func(_tt): return _pk(Vector2(0, 1)), {"wave": [{"name": "mix", "kind": "mix", "t": [6.0, 48.0]},
			{"name": "cruise1", "kind": "stroke", "t": [6.0, 20.0]}, {"name": "cruise2", "kind": "stroke", "t": [20.0, 34.0]},
			{"name": "cruise3", "kind": "stroke", "t": [34.0, 48.0]}]})
	# (swim r5; critique r4: "no glide exists anywhere in the film") the stick is let go at 27 s, out of the boost: 4.5 s
	# of released drift, then she pushes off again and turns (the turn's windows moved 6 s on; 46 s in all)
	# (swim r6; critique r5 fault 1: "nothing gates the end of the drift or the re-start") the first drift runs 4 s,
	# to under 1 m/s, and the stick comes back IN the glide (31 s: the kick resumes, no push-off); the turn runs from
	# 35 s; at 47 s the stick is let go in the turn (she drifts on while the view still turns for 1.5 s: the drift's
	# curve) and she is left to settle into the float (57 s in all)
	# (swim r7; critique r6 fault 3: drift_c 9 -> 2.7 m, the drift is short now) the first drift runs 1.5 s, the stick
	# coming back at 28.5 s while she still glides at about 1.1 m/s (by 31 s she would be rising into the float)
	_case("B101 swim mix: hover, cruise, sprint, turn", "pool", {"start": Vector3(0, -8, 70), "mode": Motor.Mode.SWIM}, 57.0,
		func(tt):
			var k = _pk(Vector2(0, 1) if (tt >= 6.0 and (tt < 27.0 or (tt >= 28.5 and tt < 47.0))) else Vector2.ZERO, clampf(tt - 35.0, 0.0, 13.5) * 0.55)
			k.thrust = 1.0 if (tt >= 17.0 and tt < 27.0) else 0.0
			return k, {"jets": false, "wave": [{"name": "hover", "kind": "calm", "t": [1.5, 6.0]}, {"name": "cruise", "kind": "stroke", "t": [9.0, 17.0]},
				{"name": "sprint", "kind": "stroke", "t": [20.0, 27.0]}, {"name": "drift", "kind": "report", "t": [27.3, 28.5]},
				{"name": "turn", "kind": "stroke", "t": [37.0, 47.0]},
				{"name": "mix", "kind": "mix", "t": [9.0, 27.0]}]})
	# (her jets, 27 Dec 2026: the jets on her backpack push her and her legs rest) B20, B70 and B101 judge the sprint KICK, which a body without jets still swims by: they run with the
	# jets off (opts "jets"). B120 is the same water with them on: strokes, jets in a turn, strokes, the button half down, let go, jets from a hover, strokes; every tick rule
	# (J1..J14, J94, J164) judges it, tests/test_girl_jets.gd judges how she goes
	# (28 Dec 2026) her breath after effort is judged once she has let go, as in B61: a body without jets still kicks at 10..13 s, and under the kick's wave the breath bends the trunk little on purpose (J71,
	# body_rig BR_EXT_WAVE). A body behind its jets rests its legs, so there it must show too (exert_jets)
	_case("B120 her jets: strokes, jets in a turn, strokes, half, let go, from a hover", "pool", {"start": Vector3(0, -8, 60), "mode": Motor.Mode.SWIM}, 40.0,
		func(tt):
			var k = _pk(Vector2(0, 1) if (tt >= 1.0 and tt < 24.0) or tt >= 30.0 else Vector2.ZERO, clampf(tt - 8.0, 0.0, 2.5) * 0.9, 0.35 * sin(maxf(0.0, tt - 11.0) * 0.8) if tt < 24.0 else 0.0)
			k.thrust = 1.0 if (tt >= 6.0 and tt < 13.0) or (tt >= 30.0 and tt < 34.0) else (0.5 if tt >= 18.0 and tt < 23.0 else 0.0)
			return k, {"breath": {"exert": [24.0, 28.0], "exert_jets": [10.0, 13.0]}, "wave": [{"name": "jets", "kind": "report", "t": [8.0, 13.0]}, {"name": "strokes", "kind": "stroke", "t": [35.5, 40.0]}]})
	_hd_cases()     # (head upgrade)
	_rf_cases()     # (reflex)
	for m in monkey_runs:
		var seed := 2000 + m
		_case("BM monkey seed %d (%ds)" % [seed, int(monkey_secs)], "shore", {"start": Vector3(0, 1.05, 4), "waves": 0.5 if m % 2 == 1 else 0.0},
			monkey_secs, _monkey_input(seed), {"hits": 2.5})

func _monkey_input(seed: int) -> Callable:
	var st := {"rng": RandomNumberGenerator.new(), "next": 0.0, "k": null, "yaw": 0.0, "pitch": 0.0, "tyaw": 0.0, "tpitch": 0.0, "last": 0.0}
	st.rng.seed = seed
	return func(tt):
		var step: float = LOOK_MAX * (tt - st.last)
		st.last = tt
		st.yaw += clampf(wrapf(st.tyaw - st.yaw, -PI, PI), -step, step)
		st.pitch += clampf(st.tpitch - st.pitch, -step, step)
		if tt >= st.next or st.k == null:
			var g: RandomNumberGenerator = st.rng
			var k = _pk(Vector2(g.randf_range(-1, 1), g.randf_range(-1, 1)).limit_length(1.0), st.yaw, st.pitch)
			st.tyaw = g.randf_range(-PI, PI); st.tpitch = g.randf_range(-1.3, 1.3)
			k.thrust = g.randf() if g.randf() < 0.3 else 0.0
			k.ascend = g.randf() < 0.25
			k.descend = (not k.ascend) and g.randf() < 0.2
			k.descend_amount = 1.0 if k.descend else 0.0
			k.jump_pressed = g.randf() < 0.15
			st.k = k
			st.next = tt + g.randf_range(0.15, 1.6)
		else:
			st.k.jump_pressed = false
		st.k.cam_yaw = st.yaw; st.k.cam_pitch = st.pitch
		var p: Vector3 = body.global_position
		# (motion 10 r2b) and inside the arena's own ground: the beach slab ends at z = 10 and the arena at x = +-20, with
		# nothing beyond (blockout_kit "shore"; the game's terrain is endless). The fence above let her 5 m past the
		# beach's back edge: walked off the end of the world she is dropped into the swim in mid air beside the slab and
		# her legs pass through it (seed 2001 at 11.9 s, J7 / J6 / J99; the same walk off that edge fails the same way
		# on 45e29e3: J7 28 mm, J6, J5 20 m/s)
		if Vector2(p.x, p.z + 20).length() > 35 or p.z > 8.5 or absf(p.x) > 18.5:
			st.tyaw = atan2(p.x, p.z + 20)
			st.k.move = Vector2(0, 1)
		return st.k

# ---------------------------------------------------------------- run loop
func _start_next() -> bool:
	ci += 1
	if ci >= cases.size():
		return false
	cur = cases[ci]
	world = Node3D.new()
	root.add_child(world)
	env = Worlds.build(world, cur.kind, cur.p)
	kit = Worlds.last
	if cur.opts.has("ride"): _ride_place()
	body = Body.new()
	world.add_child(body)
	body.global_position = cur.p.start
	if cur.p.has("mode"): body.motor.mode = cur.p.mode
	rig = Rig.new()
	if cur.opts.get("moments", true) == false: rig.moments.on = false     # (her small moments at rest, 28 Dec 2026) the case's rest is only a few seconds long and judges how she stands, not what she does there (tests/test_girl_life.gd does)
	if cur.opts.get("jets", true) == false: rig.jets_push = false     # (her jets, 27 Dec 2026) the case judges the sprint kick itself
	if film != "":
		_film_setup()
	if fault == "elbowfree": rig.elbow_limit_on = false     # (r6 elbows) planted: the arms as their callers' poles drew them, no anatomical limit (the state before r6: J94)
	if fault in ["paddle", "fingerclip"]: rig.fingers.fault = fault     # (fingers 0.1) planted: the mitt (J99 free curl), no surface stop (J99 pads in the sand)
	if fault == "elbowflip": rig.elbow_fault = true     # (r6 elbows) planted: every drawn elbow mirrored across its shoulder-to-wrist line (J94)
	if fault == "forearm": rig.forearm_limit_on = false     # (drawn checks D4) planted: the hand rolls about the forearm with no stop (tests/check_drawn.py must FAIL)
	if fault == "modesnap":     # (motion10 r1) planted: each mode's pose owns the trunk's pitch and a blend weight switches it (main's structure: J130 / J131)
		rig.mode_pitch_fault = true; body.motor.swimmer.config.mode_pitch_fault = true
	if fault == "ridelean": rig.ride_lean_fault = true     # (motion10 r2) planted: the turn left when a latch ends drawn as the hinge over the hip line (check_drawn D1 on B51a-h, B96: a snap the tick the latch ends)
	if fault == "legtime": rig.mode_leg_time_fault = true     # (motion10 r2) planted: a leg's move through a change of mode takes ML_T whatever its way (J138 on B18 at 20 and 30 Hz)
	if fault == "arrivelayout": rig.world_foot_placer.arrive_layout_fault = true     # (motion10 r2 merge) planted: the legs take her out of a swim on a braking foot's layout whatever her speed (J138 on B17: the first step cut to 0.18 s, a thigh 513 deg/s)
	if fault == "legdrag": rig.mode_leg_drag_fault = true     # (motion10 r2 merge) planted: a leg leaving the ground keeps its swing's speed in the water as in air (J138 on B17 at 120 Hz: a thigh 436 deg/s wading in)
	if fault == "lvlsparse": rig.level_read_sparse = true     # (motion10 r2) planted: the level walk read at four points 0.45 m apart (a kerb flickers the level with her position: J56 B95 feet swap lead between 20 and 120 Hz)
	if fault == "hipclock": rig.mode_hip_clock_fault = true     # (motion10 r2 merge) planted: her hips stand her up in their own ML_T, her legs later (J138 on B17: the knee at its stop, 615 deg/s)
	if fault == "lvlglobal" or fault_beside: rig.world_foot_placer.own_level = false     # (drawn nightly 3) planted: a planted foot rolls by the level taken at the OTHER foot's lift-off (the measured body's B15, 2.83 s: coming to the ramp the knee reverses 8 times in half a second, D3; the odd body's B37 at the stairs 7)
	if fault == "airfold": rig.air_fold = false     # planted: the folded leg's room behind her ends with the swing as she runs off an edge (B39 at 120 Hz: knee 23 mm, J154)
	if fault == "stiffjump": rig.people_jump = false     # planted: every jump the old rule-made pose (J163 on B7, B8)
	if fault == "jogonly": rig.people_sprint = false     # planted: the jog is her fastest (J163 on B4)
	if fault == "stiffswim": rig.ps_still = true     # planted: the swimmer's pose stands still while she swims (J164 on B20)
	if fault == "sideways": rig.turn_to_way = false     # planted: the recorded walk plays only forwards, she goes to the side and back by the old rule-made steps (J162 on B5s)
	if fault == "landflat": rig.land_settle = false     # planted: a foot landing across a crease lies on the ground under its ankle in one tick (B14 ramp 15 at 120 Hz: knee 25 mm, J160)
	if fault == "airpivot": rig.air_pivot = false     # (drawn nightly 3) planted: a foot in the air held for its flat spot, the pivot left from the ground on top (the odd body's B39 off the ledge: ankle 59 mm in the take-off tick, calf 53 mm, D1)
	if fault == "foldstale": rig.fold_hang_stale_fault = true     # (drawn nightly 3) planted: a swimming leg's fold keeps the hang (legs under her, beside a rock face) chosen in an earlier swim all through the walk (J138 on B17 at 120 Hz: floating off the sand a thigh 400-406 deg/s)
	if fault == "fallgive": rig.fall_give_eased = false     # planted: a foreseen fall given back in one tick (B17 120 Hz J138 as she floats off)
	if fault == "airlean": rig.air_lean_fault = true     # (motion10 r2b) planted: the strokes' leans drawn over the water as in it (main's: J136 on the new case, a breach backing up)
	if fault == "surfpull": rig.surf_pull_fault = true     # (motion10 r2b) planted: at the surface the pitch spring pulls with all its stiffness (main's)
	if fault == "driftcarve": rig.drift_carve_fault = true     # (motion10 r2b) planted: the drift's curve on her spine is m of carve (J71 turn exit curve_held_s)
	if fault == "elbowramp": rig.elbow_ramp_fault = true     # (motion10 r2b) planted: the take-up's bend comes in over Thalassa's span of lift, eased in (J71 turn-release arms arm_elbow_min)
	if fault == "takefold": rig.take_fold_fault = true     # (motion10 r2 elbow) planted: the take-up's forearm blends straight from the trail's fold to the float's, the shoulder does not give, the pace is read a step late (J71 turn-release arms arm_elbow_min 25.2 / 25.0)
	if fault == "takestale": rig.take_stale_fault = true     # (motion10 r2 elbow) planted: the take-up starts from the arm's last place in the world read against this tick's chest (J71 settle st_el_rate_max 69.7 at 20 Hz)
	if fault == "treadstep": rig.tread_step_fault = true     # (motion10 r2b) planted: the rig's tread share is the motor's eased one as it is (round 2's)
	if fault == "airline": rig.air_line_fault = true     # (motion10 r2) planted: over the water her pitch's goal is her velocity's line, her arc's (round 1's: J136 / J137 on B25, B27, B47)
	if fault == "modeentry":     # (motion10 r2) planted: round 1's structure, the one trunk pitch leaving the water only and the legs on a blend weight (J136 / J137 wading in and latching, J138)
		rig.mode_entry_fault = true; body.motor.swimmer.config.mode_entry_fault = true
	Rig.PoseRide.hand_cross_fault = fault == "ridehand"     # (motion10 r1) planted: a ride's free hand as it was, its side from a cross product that turns over as she peels off, its frame blended in the world (tests/check_drawn.py D2 must FAIL on B54b, B54c)
	if fault == "standroll": rig.world_foot_placer.roll_walks = false     # (drawn nightly 2) planted: the pre-swing roll's clock runs while she stands on staggered feet (check_drawn D1 on the odd body's B81: setting off at a run the first foot rolls 57 deg in two ticks, a knee 96 mm)
	if fault == "hipstd": rig.run_rise_own = false     # (drawn nightly 2) planted: running, the stance look ahead brings her hip up to 0.726 m at take-off, the standing hip of one body (check_drawn D1 on the odd body's B65: the stance knee 53 mm in a tick at 18.13 s)
	if fault == "reachdrop": rig.swing_fall = false     # (drawn nightly 2) planted: where the walk has no vault her pelvis is taken down the tick the swinging leg runs out of reach, as fast as the foot goes out (check_drawn D1 on the measured body's B34: the pelvis 46 mm in a tick at 3.50 s)
	# (drawn nightly 2) the foreseen fall lets her hips down, no harder than a fall, for whatever the vault does not plan: so the vault's hole and the level handed over by the clock, planted alone, no longer reach the drawn frames (B12 51 mm, B14 40, both inside their debt). Their checks are proven with the reach safety as it was, planted beside them; reachdrop alone passes both cases
	if fault == "vaulthole+reachdrop": rig.world_foot_placer.vault_order = false; rig.swing_fall = false
	if fault == "lvlfade+reachdrop": rig.world_foot_placer.level_step = false; rig.swing_fall = false
	if fault == "carrykick+reachdrop": rig.world_foot_placer.carry_soft = false; rig.swing_fall = false
	if fault == "heelghost+holdlead": rig.pitch_drawn = false; Rig.hold_lead_held = false     # (the hold solved where the ankle is held takes 13 mm of heelghost's 82 on the measured body's B4, to inside its debt: planted beside the hold as it was; holdlead alone is inside the debt)
	if fault == "waitaway": rig.world_foot_placer.wait_brought = false     # (drawn nightly 2) planted: a swing whose time is up waits over a landing its leg is carrying it away from (J76 on B14 15 deg at 120 Hz: turning round on the crest the foot hangs 2-3 cm beside its landing for 0.30 s)
	if fault == "pitchmode": rig.pitch_walk = false     # (drawn nightly 2) planted: the walk pose's pitch moves the swinging ankle while the change of mode still draws her legs (J138 on B17 at 20 Hz: coming out of the swim a knee bends 616 deg/s)
	if fault == "holdlead": Rig.hold_lead_held = false     # (drawn nightly 2) planted: the leg's hold reads the knee's share of the hip-extension limit from the spot asked for, not from where it holds the ankle (check_drawn D1 on B6: the swinging ankle stands still for a tick at 0.83 s, 56 mm)
	if fault == "noweight" or fault_bare: rig.limbs_weigh = false     # (2 Jan 2027) planted: what sets a hand or a boot anew does so in one tick (check_drawn on the girl's B94: a hand turned over, 137 deg)
	if fault == "swingsnap": rig.swing_mass = false     # (drawn nightly 2) planted: a held hand's upper-arm swing goes after what is asked at full speed from the first tick, either way (check_drawn D3 on the odd body's B90: the elbow 9 reversals within 0.5 s from 5.50 s)
	if fault == "heelghost": rig.pitch_drawn = false     # (drawn nightly 2) planted: a swinging foot's ankle set for the pitch the placer plans, whatever the ankle's range let the foot be drawn with (check_drawn D1 on the measured body's B4: the knee 82 mm as a backward step lands)
	if fault == "noodle": rig.skel_dt_fault = true     # planted: the skeleton springs on one sub-step's time (Mac noodles)
	if fault == "slouch": rig.posture = false     # planted: the carriage before the posture work
	# (motion 10 r1, stairs and slopes: J130-J134)
	if fault == "stairpair": rig.world_foot_placer.stair_alt = false     # planted: a landing is the tread nearest her hip's spot (feet together on a tread, two treads at once)
	if fault == "stairstep": rig.support_line = false     # planted: the pelvis takes the floor under her centre between her feet's grounds (a burst at every riser)
	if fault == "nolean": rig.grade_lean_gain = 0.0     # planted: the trunk does not read the grade (upright up a hill)
	if fault == "flatslope": rig.slope_gait = false     # planted: the people-measured walk on horizontal ground only (the flat-foot shuffle up a ramp)
	if fault == "nopush": rig.push_off = false     # planted: the foot left on the lower tread stays flat (the pelvis rides its leg's arc down)
	if fault == "climbmain":     # planted: all of the lever off (main's stairs and ramp)
		rig.world_foot_placer.stair_alt = false; rig.support_line = false; rig.grade_lean_gain = 0.0; rig.slope_gait = false; rig.slope_tilt = false; rig.push_off = false
	if fault == "nobrake" or fault == "landmain":     # (motion 10 r2) planted: main's stop: the stick's lag alone, no braking plant, no lean back (J140)
		body.motor.swimmer.config.land_accel = 0.0; rig.world_foot_placer.brake_lead = 0.0; rig.world_foot_placer.acc_lean = 0.006
	if fault == "nolead": rig.world_foot_placer.brake_lead = 0.0     # (the three parts of nobrake, one at a time)
	if fault == "nocap": body.motor.swimmer.config.land_accel = 0.0
	if fault == "noacclean": rig.world_foot_placer.acc_lean = 0.006
	if fault == "runmain" or fault == "landmain": rig.world_foot_placer.run_people = false     # planted: the hand-set run clock (J141)
	if fault == "armstroll" or fault == "landmain": rig.world_foot_placer.key_amp = false     # planted: the stroll's arm swing at every walking speed (J142)
	if fault == "swayback": rig.neutral_spine_w = 1.0     # (motion 10 r2) planted: the stand-in's whole neutral spine on the real body's mesh (main: J144, under AO_GIRL_BODY=mpfb)
	if fault == "leanback": rig.stand_lean_fault = -0.10     # planted: the trunk carried 6 deg back of plumb (J143)
	if fault == "ttlflat":     # planted: the run start lurch as it was (J145): the stance look ahead at this tick's speed, and none of what has since been put under the first step of a run
		# (motion 10 r2, second half: the look ahead alone now throws the foot 69 m/s2 at 60 Hz against 22 clean and 70
		# allowed, because the start hold lands that step under her and the swing's pace is a state; with those and the
		# swing's own clock off as well it is the behaviour the gate was built on, 105 m/s2)
		# (and the walk's vault, motion 10 r2b: with the pelvis already on its way down from mid stance the thrown foot's pace rises 35 m/s2)
		rig.ttl_accel = false; rig.world_foot_placer.start_hold = false; rig.world_foot_placer.swing_clock = false; rig.world_foot_placer.swing_pace = false; rig.world_foot_placer.vault_on = false
	if fault == "startlunge": rig.world_foot_placer.start_hold = false     # planted: the first landing of a run laid out as a walk's at speed (the pelvis sinks to it, J146)
	if fault == "landlurch":     # planted: the next three together (the branch before them: each one's timing depends on the others)
		rig.world_foot_placer.start_hold = false; rig.world_foot_placer.swing_clock = false; rig.world_foot_placer.swing_pace = false
	if fault == "groundstop": body.motor.swimmer.config.ground_stop_fault = true     # planted: the dead stop the tick she grounds out of a swim (J147)
	if fault == "groundstep": rig.world_foot_placer.arrive = false     # planted: the land gait steps from the tick she grounds, at her swim's speed
	if fault == "groundmain":     # (motion10 r2 reds) planted: main's grounding out of a swim, both of round 2's structures off: the land gait steps from the tick she grounds (groundstep) and her legs are drawn to it on the blend's weight (modeentry). J148. (Since the merge either one alone keeps her feet under her: with groundstep alone the legs' one state, _ml_go, brings them down at a swinging leg's speed, 1.4-2.3 m/s against 6.5)
		rig.world_foot_placer.arrive = false; rig.mode_entry_fault = true; body.motor.swimmer.config.mode_entry_fault = true
	if fault == "waderun": rig.world_foot_placer.wade_run = false     # planted: the run gait with the water over her knees
	if fault == "stoplurch": rig.world_foot_placer.brake_walk = true     # planted: slowing out of a run the foot in the air is laid out as the walk's step it will be by then, far ahead of her hip (the pelvis drops to it, J146 stop)
	if fault == "rollstop": rig.world_foot_placer.heel_rise = false     # (planted on the roll it was found in, as prestall below: begun in terminal stance the roll is past its fastest by lift-off, and stopped there it shows in no row of the suite)
	if fault == "rollstop": rig.world_foot_placer.roll_keep = false     # planted: a lifting foot's pre-swing roll stopped dead the tick the level is taken at its lift-off (B49c 3.43 s; J153)
	if fault == "steplunge" or fault == "stepmain": rig.step_lower = false     # (motion10 r2 b12) planted: stepping down, her hips come down with the swinging foot's sole plan alone: in the ticks it drops the riser (B12: the pelvis 106 mm in one tick, the calf she stands on 86-89 mm; J160)
	if fault == "legsnap" or fault == "stepmain": rig.world_foot_placer.leg_let_go = false     # (motion10 r2 b12) planted: over its landing the sole is stepped down in one tick by what the leg behind it had asked it to clear (B37 at 120 Hz: 11 cm; J161)
	if fault == "holdlevel": rig.hold_ground = false     # (motion10 r2 reds) planted: a planted foot's contact held where it touched down by an ankle moved level, whatever the ground does under it (down a slope the sole is left in the air: J159; the measured body's B14 J121)
	if fault == "liftfar": rig.lift_far_fault = true     # planted: a stretched leg's sole left in the beach, the lift given to a target the leg cannot reach (B18 at 120 Hz, J7)
	if fault == "novault": rig.world_foot_placer.vault_on = false     # planted: no height of the walk's own, the pelvis dropped by the reach safety as the swinging leg runs out (J149)
	if fault == "vaultsteep": rig.world_foot_placer.vault_early = false     # planted: the vault's fall begins at the foothold however late the step (after a hitch, or strafing round, the whole 5-8 cm in two or three ticks: J149 on B40 and B5)
	if fault == "leanlag": rig.world_foot_placer.lean_ff = false     # planted: the planted foot's lean roll chased as if it stood still (the trailing knee straightens and kicks at the walk's start)
	if fault == "lvlfade": rig.world_foot_placer.level_step = false     # planted: the level walk handed to the flat-footed steps by the clock, with a swing in flight (the landing moved and its time cut, the pelvis let down to it)
	if fault == "carrykick": rig.world_foot_placer.carry_soft = false     # planted: a change of the vault's footholds eases out in 0.05 s whatever its size (a stop's landing: 7 cm, the pelvis up 3 cm in a tick)
	if fault == "latroll": rig.world_foot_placer.heel_rise = false     # planted: the trailing foot's roll onto its ball starts from rest at the other foot's contact (all of it in the double support's 0.12 s)
	# (planted on the roll it was found in, begun from rest at the other foot's contact: with the roll begun in terminal
	# stance (heel_rise) its first tick is a hundredth of the roll, and a stall there is one tick of the lean's own pace,
	# 1 deg: B92 19 mm, no row anywhere in the suite)
	if fault == "prestall": rig.world_foot_placer.pre_join = false; rig.world_foot_placer.heel_rise = false     # planted: the tick the pre-swing roll takes over from the lean the heel stands still (neither motion fed forward)
	if fault == "airstop": rig.world_foot_placer.air_carry = false     # planted: a foot in flight stands still the tick she leaves the ground, then is drawn to its air pose from rest
	if fault == "blendplane": rig.blend_plane_fault = true     # planted: wading out down a slope the blend stands the foot ahead of her on the level plane under her centre in one tick
	if fault == "armstop": rig.rest_inertia = false     # planted: the arm is the standing arm the tick a wall stops her
	if fault == "vaulthole": rig.world_foot_placer.vault_order = false     # planted: the vault plans no drop where a swing's furthest reach lies behind a foothold she has yet to pass (turning on the spot: the pelvis let go from the bottom of the fall)
	if fault == "gaitsnap": rig.world_foot_placer.gait_ease = false     # planted: the gait phase's error at a contact taken up fastest in its first tick (the hands snap at each contact)
	if fault == "pacestep": rig.world_foot_placer.swing_pace = false     # planted: a re-timed swing's phase steps to its new pace that tick (the knee pop zigzagging at a run, check_drawn D1 on B6)
	if fault == "clockswap": rig.world_foot_placer.swing_clock = false     # planted: a swing in flight handed to the other clock (walk / run) the tick the gait changes (the braking plant's lurch, J146)
	if fault == "notilt": rig.slope_tilt = false     # planted: the heel's rise does not read the ground's tilt
	if fault in ["eyelimit", "eyelag"]: rig.head_fault = fault     # (head upgrade) planted: eyes without their limits
	if fault in ["reflexpop", "palm", "leak", "strut", "robotouch", "tailcut", "handkick"]: rig.reflex_fault = fault     # (reflex) planted: see the reflex block
	if OS.has_environment("BS_NOFOLD"): rig.sand_fold = false     # (rethink L3) probe: no sand fold, the sand's contact alone keeps the legs out
	if OS.has_environment("BS_NOSAND"): rig.sand_contact = false     # (rethink L3) probe: the legs as before lever 3
	if OS.has_environment("BS_NOREFLEX"): rig.reflexes = false     # (reflex) the body without its reflexes, to compare
	if fault == "len": rig.shin_len = 0.30          # planted: rig solves with a short shin, the checker knows the real one
	if fault == "lengths": BodyLengths.apply(rig, true)     # (J120) planted: the rig keeps Thalassa's 1.38 m body, the table not applied
	if fault == "foot": rig.set_foot({})     # (J121, AO_GIRL_BODY=mpfb) planted: the rig stands on the stand-in's plate under the MPFB mesh's foot
	wq = WorldQuery.new(world.get_world_3d(), 1)
	wq.exclude.append(body.get_rid())
	renv = wq.as_env()
	if fault == "plank": rig.swim_wave_gain = 0.0     # planted: the torso does not wave (a plank with kicking legs)
	if fault == "armlag":     # (motion hybrid lever 1) planted: the arm springs chase the swing as if it stood still (the old lag)
		rig.world_foot_placer.arm_ff_gain = 0.0; rig.soft_ff = 0.0
	if fault == "swimcalib": rig.sc_gain = 0.0     # (swim calib) planted: no recoil, no surge, arms not held back (J71, tests/check_swim_calib.py)
	if fault == "floorblind": body.motor.swimmer.floor_plan = false     # (lever 5) planted: she does not see the floor (round 8's dive onto the sand: J71 GATED_DESCENT, check_swim_calib.py --descent)
	if fault == "stiffoot": rig.swim_foot_gain = 0.0     # (swim mix) planted: ankles and toes frozen in the water
	if fault == "clip": renv.erase("nearest_surface")   # planted: limbs no longer pushed clear of rock
	t = 0.0
	t_n = 0
	film_back = _film_scale()
	warm = 2
	_new_rec()
	return true

## a fresh record for the case in cur (also used by tests/test_level_stress.gd)
func _new_rec() -> void:
	prev = {}
	rec = {"name": cur.name, "jerk": [], "jk_by": {}, "fail": [], "ticks": 0, "modes": [], "pen": {}, "stance": {}, "count": {},
		"worst": {"bone_mm": 0.0, "len_err": 0.0, "span": 0.0, "elbow": 0.0, "knee": 0.0, "knee_back": 0.0, "neck": 0.0, "head_chest": 0.0,
			"pop": 0.0, "pelvis_jump": 0.0, "pen_run": 0, "sole_under": 0.0, "stand_gap": 0.0, "skate": 0.0, "leg_overlap": 0.0,
			"torso_sink": 0.0, "flips": 0}, "cam": []}
	film_n = 0; film_hist = []; film_dev = []; cam_side = Vector3.ZERO     # (swim r6) the close camera starts afresh with each case (film or stick dump)
	if cur.opts.has("brain"): _brain_setup()
	# BS_QUIET=1: run every case on the quiet brain (to tell a brain-caused failure from a body one)
	if OS.has_environment("BS_QUIET"): rig.brain = preload("res://core/m04_body/quiet_brain.gd").new()
	rec.hit_rng = RandomNumberGenerator.new()
	rec.hit_rng.seed = 77 + ci
	rec.next_hit = 1.0

func _physics_process(dt: float) -> bool:
	if ci < 0 or cur.is_empty():
		if not _start_next():
			return _finish()
	if warm > 0:
		warm -= 1
		return false
	if turn_k >= 0 and turn_k < TURN_VIEWS.size():
		_turn_step()     # (lever 2) the sim holds while the turnaround is shot
		return false
	var k = cur.input.call(t)
	rig.update_timers(dt)
	body.tick(dt, k, env, t)
	var s = body.motor.swimmer
	s.config.surface_y = env.water_y(s.pos.x, s.pos.z, t) if env.level > -999.0 else -1000.0
	wq.top = s.pos.y + 0.05      # floor rays start at the eye: from higher up, a cave roof reads as "floor"
	if cur.opts.has("hits") and t >= rec.next_hit:
		var g: RandomNumberGenerator = rec.hit_rng
		var kinds := ["bump", "bump", "burst", "splash"]
		rig.apply_impact_impulse(Vector3(g.randf_range(-1, 1), g.randf_range(-1, 1), g.randf_range(-1, 1)), g.randf_range(0.2, 1.0), kinds[g.randi() % 4])
		rec.next_hit = t + cur.opts.hits * g.randf_range(0.5, 1.5)
	if cur.opts.has("teleport") and t >= cur.opts.teleport and not rec.has("teleported"):
		rec.teleported = true                         # moved 9 m sideways by the game (respawn, fast travel)
		var np: Vector3 = s.pos + Vector3(-9, 0, 0)
		s.set_pose(np, s.yaw, s.pitch)
		body.global_position += Vector3(-9, 0, 0)
		prev = {}
		rec.stance = {}
	var rdt := dt
	if cur.opts.get("hitch", false):
		# the rig drawn per frame: every 23 ticks it misses 1-5 frames, then catches up in one long step
		rec.hitch_acc = float(rec.get("hitch_acc", 0.0)) + dt
		var ph: int = int(rec.ticks) % 23
		if ph > 0 and ph <= 1 + (int(rec.ticks) / 23) % 5:
			t_n += 1; t = float(t_n) / float(tick)
			rec.ticks += 1
			return false
		rdt = rec.hitch_acc
		rec.hitch_acc = 0.0
	if fault == "breathjump" and rec.ticks == tick * 5 and rig.brain.get("breath_phase") != null:
		rig.brain.breath_phase = fposmod(rig.brain.breath_phase + 0.35, 1.0)     # planted: the breath skips a third of a cycle
	rig_t = t
	if cur.opts.has("look"): rig.brain.engage_objective_focus("look", cur.opts.look.call(t))     # (head upgrade)
	var pose: Dictionary = rig.update_swim(rdt, s, null, t, renv, _brain_sense(s) if cur.opts.has("brain") else null)
	if fault == "jitter":
		_shift_pose(pose, Vector3(0.002 if int(rec.ticks) % 2 == 0 else -0.002, 0, 0))   # planted: the whole body shaking +-2 mm
	if fault == "flip" and rec.ticks == 120:
		var a: Dictionary = pose.armL
		a.mid = a.root + (a.root - a.mid)             # planted: elbow mirrored through the shoulder for one tick
	# (swim r10) the case's clock counts whole ticks: t += dt summed 0.05 120 times to 1e-15 under 6.0, so at 20 Hz an
	# input switched at 6.0 s was read a tick late (B101's push-off began 0.05 s after the 120 Hz run's, and her kick's
	# phase and speed trailed it by that tick ever after)
	t_n += 1; t = float(t_n) / float(tick)
	_check(pose, rdt)
	if film == "" and cur.kind == "pool" and OS.has_environment("BS_STICK_DUMP") and int(rec.ticks) % maxi(1, tick / 30) == 0:
		_film_follow(pose, float(maxi(1, tick / 30)) / float(tick))     # (swim r6) the close camera, unrendered, for J71
	if OS.has_environment("BS_STICK_DUMP"): _stick_row(pose)     # (motion hybrid) landmarks for tools/mocap/gait.py
	if OS.has_environment("BS_SKEL_DUMP"): _skel_row(pose)       # (drawn frames) every drawn bone's whole frame, for tests/check_drawn.py
	if OS.has_environment("BS_VAR_DUMP"): _var_row(pose, s)      # (drawn frames) every number of the motor, the rig and the pose, to find what stepped
	if film != "" and film_turn >= 0.0:
		if t >= film_turn and turn_k < 0: _turn_start(pose)
	elif film != "" and int(rec.ticks) % maxi(1, tick / (30 if film_close else 15)) == 0:
		_film_frame(pose)
	if t >= cur.dur - 1e-6:
		_end_case()
		if not _start_next():
			return _finish()
	return false

# ---------------------------------------------------------------- invariants
func _fail(code: String, msg: String) -> void:
	var line := "%s %s at t=%.2f" % [code, msg, t]
	rec.count[code] = rec.count.get(code, 0) + 1     # how often, not just whether: reported beside the first failure
	for f in rec.fail:
		if f.begins_with(code): return
	rec.fail.append(line)

func _w(key: String, v: float) -> void:
	rec.worst[key] = maxf(rec.worst.get(key, 0.0), v)

func _flex(a: Vector3, m: Vector3, b: Vector3) -> float:
	var u := (a - m).normalized(); var v := (b - m).normalized()
	return 180.0 - rad_to_deg(acos(clampf(u.dot(v), -1.0, 1.0)))

func _spans(p: Dictionary) -> Dictionary:
	return {"pelvis_waist": p.pelvisPos.distance_to(p.waistPos), "waist_chest": p.waistPos.distance_to(p.chestPos),
		"chest_neck": p.chestPos.distance_to(p.neckPos), "neck_head": p.neckPos.distance_to(p.headMat.origin),
		"shoulders": p.shoulderL.distance_to(p.shoulderR), "hips": p.hipL.distance_to(p.hipR)}

func _joints(p: Dictionary) -> Dictionary:
	return {"chest": p.chestPos, "pelvis": p.pelvisPos, "neck": p.neckPos, "head": p.headMat.origin,
		"elbowL": p.armL.mid, "handL": p.armL.eff, "elbowR": p.armR.mid, "handR": p.armR.eff,
		"kneeL": p.legL.ik.mid, "ankleL": p.legL.ik.eff, "kneeR": p.legR.ik.mid, "ankleR": p.legR.ik.eff}

func _inside(c: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new(); sp.radius = maxf(0.005, r - PEN_MARGIN)
	q.shape = sp
	q.transform = Transform3D(Basis(), c)
	q.collision_mask = 1
	q.exclude = [body.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0

func _seg_dist(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> float:
	var cp: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a0, a1, b0, b1)
	return cp[0].distance_to(cp[1])

func _sole_points(fin: Transform3D) -> Array:
	return [fin * Vector3(0, 0.0, -0.046), fin * Vector3(0, 0.08, -0.046), fin * Vector3(0, 0.16, -0.046)]

## What J7 tests: the four corners and the toe and heel ends of the mannequin's sole plate (adapters/godot/mannequin.gd:
## box centre (0, 0.058, -0.046), size 0.056 x 0.168), not just the centreline points the rig's toe lift uses (the review's
## point: a fix must not be graded only on its own samples). z -0.046 is 6 mm above the plate's underside.
const BREACH_AIR_MAX := 1.4    # s: a 5.8 m/s launch is ~0.9 s out of the water
const SWIM_SOLE_SINK := 0.010   # quality ceiling: sole sink <= 1 cm
const SOLE_X := 0.028
const SOLE_HEEL := -0.026
const SOLE_TOE := 0.142
## (Route A lever 3a) the plate is the rig's: the stand-in's numbers above plus the rig's foot differences (body_rig fd_*,
## 0 for the stand-in; under AO_GIRL_BODY=mpfb the MPFB mesh's foot), so J7 / J55 / the slide test the sole she stands on
func _sole_points_full(fin: Transform3D) -> Array:
	var pts := []
	var z: float = -0.046 - rig.fd_ank
	var hy: float = SOLE_HEEL - rig.fd_heel; var ty: float = SOLE_TOE + rig.fd_toe
	var hx: float = SOLE_X + rig.fd_hwh; var tx: float = SOLE_X + rig.fd_hwt
	for e in [Vector3(0, hy, z), Vector3(0, 0.058 + 0.5 * (rig.fd_toe - rig.fd_heel), z), Vector3(0, ty, z),
			Vector3(hx, hy + rig.fd_hci, z), Vector3(-hx, hy + rig.fd_hci, z), Vector3(tx, ty - rig.fd_tci, z), Vector3(-tx, ty - rig.fd_tci, z)]:
		pts.append(fin * e)
	return pts
## the toe end of the plate on the toe bone (bent at the ball; the toe frame's origin is the ball on the sole line)
func _toe_points(pts: Array, tm: Transform3D) -> void:
	var ty: float = SOLE_TOE + rig.fd_toe - (0.11 + rig.fd_ball); var tx: float = SOLE_X + rig.fd_hwt
	var z: float = -(rig.fd_ank + rig.fd_line)
	pts[2] = tm * Vector3(0, ty, z); pts[5] = tm * Vector3(tx, ty - rig.fd_tci, z); pts[6] = tm * Vector3(-tx, ty - rig.fd_tci, z)

func _check(p: Dictionary, dt: float) -> void:
	rec.ticks += 1
	var mode: String = p.mode
	if cur.opts.has("letgo"): _letgo_row(p, dt)     # (lever 5 round 2) B91x: the trunk's line after letting go
	if cur.opts.has("seabed"): _seabed_row(p, dt)     # (rethink L1) B91c/d: slow near the sand, descend held, swim off
	if _sl_on(): _sandleg_row(p, dt)     # (rethink L3) J74: the legs on the sand
	if cur.opts.has("hover_legs"): _hoverleg_row(p)     # (hover legs) J77: the hover's legs trail
	if cur.opts.has("living"): _living_row(p)     # (living hover) J82-J86 (r3 flow: J87-J89): the held hover lives, feels its hands, the head leads, the legs are two
	if cur.name.begins_with("B44 ") and p.has("skel"): _lowtrail_row(p.skel)     # (r7 ceiling) J96: B44's legs and arms low over the sand
	if p.has("skel"): _elbow_row(p.skel)     # (r6 elbows) J94: every case, every tick, both elbows on their anatomical side
	if p.has("skel"): _finger_row(p, dt)     # (fingers 0.1) J99: every case, every tick, the drawn fingers
	if p.has("skel"): _girdle_row(p)     # (spine r2) J100: the shoulder girdle against the rib cage
	if p.has("skel"): _mc_row(p)     # (motion10 r1) J136: the trunk's pitch through every change of mode
	if not rec.modes.has(mode): rec.modes.append(mode)
	# J12 (Mac breach test at the 2.4 m lagoon): holding ascend kept relaunching her off the water, a 20 m skim. A breach
	# is one arc: her eye may be out of the water (swimming, not standing or walking) for at most BREACH_AIR_MAX at a time
	# (test level stress: treading is not a breach; the game floats her eye 8 cm over the waterline, ActorRig tread_eye)
	if env.level > -999.0 and mode == "swim" and not body.motor.swimmer.shore_grounded and body.motor.swimmer.surface_tread_blend < 0.5:
		var sw_ = body.motor.swimmer
		if sw_.pos.y > env.water_y(sw_.pos.x, sw_.pos.z, t) + 0.10: rec.air_t = rec.get("air_t", 0.0) + dt
		else: rec.air_t = 0.0
		if rec.air_t > BREACH_AIR_MAX: _fail("J12", "out of the water %.1f s in one breach" % rec.air_t)
	var J := _joints(p)
	if OS.has_environment("BS_DEBUG"):
		var w0 := float(OS.get_environment("BS_T0")); var w1 := float(OS.get_environment("BS_T1"))
		if t >= w0 and t <= w1:
			var sw = body.motor.swimmer
			if OS.has_environment("BS_LEG"):
				var lr: Dictionary = p.legR.ik
				print("    R hip %s knee %s ank %s flex %.1f fin %s" % [(lr.root - p.pelvisPos).snappedf(0.001), (lr.mid - p.pelvisPos).snappedf(0.001), (lr.eff - p.pelvisPos).snappedf(0.001), _flex(lr.root, lr.mid, lr.eff), p.legR.finDir.snappedf(0.01)])
			if OS.has_environment("BS_KNEE"):
				for sd in ["L", "R"]:
					var kk: Vector3 = p["leg" + sd].ik.mid
					var hh: Vector3 = p["leg" + sd].ik.root
					print("    knee%s %s hip %s solid=%s ray=%s ank=%s" % [sd, kk.snappedf(0.001), hh.snappedf(0.001), wq.point_solid(kk), wq.ray(hh, kk + (kk - hh).normalized() * 0.05), p["leg" + sd].ik.eff.snappedf(0.001)])
			if OS.has_environment("BS_FOOT"):
				var fm: Transform3D = p.legL.finMat
				var c := fm * Vector3(0, 0.08, -0.02)
				print("    footL c=%s ank=%s hit=%s solid=%s fwd=%s" % [c.snappedf(0.001), p.legL.ik.eff.snappedf(0.001), wq.nearest_surface(c, 0.065, func(_a, n): return absf(n.y) < 0.7), wq.point_solid(c), fm.basis.y.snappedf(0.01)])
			var line := "  t=%.2f %s eye=%s pel=%s yaw=%.2f air=%s off=%.2f floor=%.2f gwb=%.2f" % [t, p.mode, sw.pos.snappedf(0.01), p.pelvisPos.snappedf(0.01), sw.yaw, sw.shore_is_airborne, sw.shore_jump_offset, sw.shore_floor_y, sw.ground_walk_blend]
			for side in ["L", "R"]:
				var fin: Transform3D = p["leg" + side].finMat
				var gaps := _sole_points(fin).map(func(q): var h: Dictionary = wq.ray_down(q.x, q.z, q.y + 0.6, 2.0); return snappedf(q.y - h.position.y, 0.001) if not h.is_empty() else 9.0)
				var fp = rig.world_foot_placer.feet[side]
				line += " %s ank=%s fp=%s step=%s soles=%s" % [side, p["leg" + side].ik.eff.snappedf(0.001), fp.cur.snappedf(0.001), fp.stepping, gaps]
			print(line)
	# J1
	for k in J:
		if not J[k].is_finite():
			_fail("J1", "%s not finite" % k); return
	for k in ["chestMat", "pelvisMat", "headMat", "handLMat", "handRMat"]:
		var m: Transform3D = p[k]
		if not (m.origin.is_finite() and m.basis.x.is_finite() and m.basis.y.is_finite() and m.basis.z.is_finite()):
			_fail("J1", "%s not finite" % k); return
	# J2 rigid bones
	var limbs := {"armL": [p.armL, UPPER_ARM, FOREARM], "armR": [p.armR, UPPER_ARM, FOREARM],
		"legL": [p.legL.ik, THIGH, SHIN], "legR": [p.legR.ik, THIGH, SHIN]}
	for name in limbs:
		var ik: Dictionary = limbs[name][0]
		var e1: float = absf(ik.root.distance_to(ik.mid) - limbs[name][1])
		var e2: float = absf(ik.mid.distance_to(ik.eff) - limbs[name][2])
		_w("bone_mm", maxf(e1, e2) * 1000.0)
		if maxf(e1, e2) > BONE_TOL:
			_fail("J2", "%s bone off by %.1f mm" % [name, maxf(e1, e2) * 1000.0])
	var sp := _spans(p)
	if ref_spans.is_empty():     # Thalassa's standing body (solve_walk_wade constants)
		ref_spans = {"pelvis_waist": float(LEN.pelvis_waist_len), "waist_chest": float(LEN.waist_chest_len), "chest_neck": float(LEN.neck_len),
			"neck_head": 0.008, "shoulders": 2.0 * float(LEN.shoulder_half_w), "hips": 2.0 * float(LEN.hip_half_w)}
	if not ref_spans.is_empty():
		for k in sp:
			var d: float = absf(sp[k] - ref_spans[k])
			var r: float = d / ref_spans[k]
			if d < SPAN_ABS: continue          # a few mm on a short span (neck to skull base is 8 mm) is not a stretch
			_w("span", r)
			if r > SPAN_TOL:
				_fail("J2", "%s span %.0f%% off standing (%.0f mm)" % [k, r * 100.0, d * 1000.0])
	# J3 hinges
	for side in ["L", "R"]:
		var arm: Dictionary = p["arm" + side]
		var lg: Dictionary = p["leg" + side].ik
		var ef: float = _flex(arm.root, arm.mid, arm.eff)
		var kf: float = _flex(lg.root, lg.mid, lg.eff)
		_w("elbow", ef); _w("knee", kf)
		if ef > ELBOW_MAX: _fail("J3", "elbow%s flexed %.0f deg" % [side, ef])
		if kf > KNEE_MAX: _fail("J3", "knee%s flexed %.0f deg" % [side, kf])
		# knee points forward: knee offset from the hip-ankle line along the body front
		var front: Vector3 = -p.bodyBack
		var line: Vector3 = (lg.eff - lg.root).normalized()
		var off: Vector3 = (lg.mid - lg.root) - line * (lg.mid - lg.root).dot(line)
		var back: float = -off.dot(front)
		if kf > FLIP_MIN_FLEX:
			_w("knee_back", back)
			if back > KNEE_BACK_TOL: _fail("J3", "knee%s points backwards %.0f mm" % [side, back * 1000.0])
		for limb in [["arm" + side, arm, ef], ["leg" + side, lg, kf]]:
			var key: String = limb[0]
			var ik2: Dictionary = limb[1]
			var plane: Vector3 = (ik2.mid - ik2.root).cross(ik2.eff - ik2.mid)
			if prev.has("plane_" + key) and limb[2] > FLIP_MIN_FLEX and prev["flex_" + key] > FLIP_MIN_FLEX:
				if plane.normalized().dot(prev["plane_" + key]) < 0.0:
					rec.worst.flips += 1
					_fail("J3", "%s bend flipped in one tick" % key)
			prev["plane_" + key] = plane.normalized()
			prev["flex_" + key] = limb[2]
	# J4 neck
	var hm: Dictionary = p.headMotion
	var max_yaw := 1.04
	var nlim := Vector2(-0.58, 1.08)
	if mode.begins_with("rest_lie"): max_yaw = 1.15; nlim = Vector2(-0.34, 0.56)
	elif mode.begins_with("rest"): max_yaw = 1.12; nlim = Vector2(-0.62, 1.08)
	var nerr: float = maxf(absf(hm.neckYaw) - max_yaw, maxf(nlim.x - hm.neckPitch, hm.neckPitch - nlim.y))
	_w("neck", maxf(0.0, nerr))
	if nerr > NECK_TOL: _fail("J4", "neck yaw %.2f pitch %.2f past limits" % [hm.neckYaw, hm.neckPitch])
	var chest_fwd: Vector3 = -p.chestMat.basis.z.normalized()
	var head_fwd: Vector3 = hm.fwd
	var hc: float = rad_to_deg(acos(clampf(chest_fwd.dot(head_fwd.normalized()), -1.0, 1.0)))
	_w("head_chest", hc)
	if hc > HEAD_CHEST_MAX: _fail("J4", "head %.0f deg from chest" % hc)
	# J5 pops
	if prev.has("J"):
		var pj: Dictionary = prev.J
		# against the eye the motor moves (a sprint-swim breach moves the whole body 0.25 m in a 30 Hz tick legitimately)
		var eye: Vector3 = body.motor.swimmer.pos
		var dpel: Vector3 = (J.pelvis - eye) - (pj.pelvis - prev.get("eye", eye))
		_w("pelvis_jump", dpel.length())
		var pj_lim: float = PELVIS_JUMP * maxf(1.0, dt * 60.0)
		if dpel.length() > pj_lim: _fail("J5", "pelvis jumped %.2f m against the eye" % dpel.length())
		for k in J:
			var v: float = ((J[k] - pj[k]) - dpel).length() / dt
			_w("pop", v)
			if v > POP_REL: _fail("J5", "%s moved %.1f m/s against the pelvis" % [k, v])
	# J10 smoothness (report): world jerk of every joint, the third difference of its path. Buttery motion keeps it low;
	# a pop, a snap or a step change in a speed shows as a spike. p95 over the case's ticks (the worst joint each tick)
	if prev.has("J") and prev.has("Jv"):
		var jmax := 0.0
		var jv := {}
		var ja := {}
		for k in J:
			var v3: Vector3 = (J[k] - prev.J[k]) / dt
			jv[k] = v3
			var a3: Vector3 = (v3 - prev.Jv[k]) / dt
			ja[k] = a3
			if prev.has("Ja"):
				var jj: float = ((a3 - prev.Ja[k]) / dt).length()
				jmax = maxf(jmax, jj)
				if OS.has_environment("BS_JERK"): rec.jk_by[k] = rec.jk_by.get(k, 0.0) + jj * jj
				if OS.has_environment("BS_JERKT") and k == "ankleL" and jj > float(OS.get_environment("BS_JERKT")):
					var fpl = rig.world_foot_placer.feet["L"]
					print("    jk t=%.3f ankleL %.0f step=%s ft=%.2f dur=%.3f v=%s a=%s" % [t, jj, fpl.stepping, fpl.t, fpl.dur, v3.snappedf(0.01), a3.snappedf(0.1)])
		prev.Jv = jv
		if prev.has("Ja"): rec.jerk.append(jmax)
		prev.Ja = ja
	elif prev.has("J"):
		var jv0 := {}
		for k in J: jv0[k] = (J[k] - prev.J[k]) / dt
		prev.Jv = jv0
	prev.J = J
	# J11 jitter
	if not prev.has("jit"): prev.jit = {}
	for k in J: _jitter(prev.jit, k, J[k], JIT_AMP)
	_jitter(prev.jit, "head facing", (p.headMotion.fwd as Vector3).normalized(), JIT_AMP_DIR)
	if cur.opts.has("brain") and rig.brain_out.has("breathSignal"):
		_jitter(prev.jit, "brain gaze", rig.brain_out.gazeDirWorld, JIT_AMP_DIR)
		_jitter(prev.jit, "breath signal", Vector3(rig.brain_out.breathSignal, 0, 0), JIT_AMP_BREATH)
	if mode == "swim":     # (swim mix) the toes and the foot's tip pass J11 too (they whip with the kick)
		for sd in ["L", "R"]:
			var lgj: Dictionary = p["leg" + sd]
			_jitter(prev.jit, "foot tip" + sd, (lgj.finMat as Transform3D) * Vector3(0, SOLE_TOE, -0.046), JIT_AMP)
			if lgj.has("toeMat"): _jitter(prev.jit, "toe tip" + sd, (lgj.toeMat as Transform3D) * Vector3(0, 0.032, 0), JIT_AMP)
	prev.eye = body.motor.swimmer.pos
	# J6 world: spheres along limbs (mannequin radii)
	var samples := [["head", p.headMat * rig.head_pt(Vector3(0, 0.10, 0)), 0.095 * rig.head_scale], ["chest", p.chestPos, 0.08], ["pelvis", p.pelvisPos, 0.08]]
	for side in ["L", "R"]:
		var arm2: Dictionary = p["arm" + side]
		var lg2: Dictionary = p["leg" + side].ik
		samples.append(["uparm" + side, arm2.root.lerp(arm2.mid, 0.6), 0.032])
		samples.append(["elbow" + side, arm2.mid, 0.027])
		samples.append(["forearm" + side, arm2.mid.lerp(arm2.eff, 0.5), 0.025])
		samples.append(["hand" + side, (p["hand" + side + "Mat"] as Transform3D) * Vector3(0, 0.05, 0), 0.03])
		samples.append(["thigh" + side, lg2.root.lerp(lg2.mid, 0.5), 0.048])
		samples.append(["knee" + side, lg2.mid, 0.038])
		samples.append(["shin" + side, lg2.mid.lerp(lg2.eff, 0.5), 0.034])
		samples.append(["foot" + side, (p["leg" + side].finMat as Transform3D) * Vector3(0, 0.08, -0.02), 0.03])
	for smp in samples:
		var key2: String = smp[0]
		if _inside(smp[1], smp[2]):
			rec.pen[key2] = rec.pen.get(key2, 0) + 1
			rec.worst.pen_run = maxi(rec.worst.pen_run, rec.pen[key2])
			if rec.pen[key2] == PEN_RUN: _fail("J6", "%s inside rock" % key2)
		else:
			rec.pen[key2] = 0
	# J7 feet
	var walking := mode.begins_with("shore")
	var sup_gap := {}
	# J162: she faces the way she goes (see the header)
	var sw_: Variant = body.motor.swimmer; var gv: Vector2 = sw_.shore_vel_xz; var dv_: Vector2 = sw_.shore_desired_vel_xz
	var act_: bool = sw_.act != null and sw_.act.active()
	if walking and rig.people_walk != "" and not act_ and not sw_.shore_is_airborne and gv.length() > WAY_V and dv_.length() > WAY_V and absf(gv.angle_to(dv_)) < 0.3:
		rec.way_t = float(rec.get("way_t", 0.0)) + dt if absf(wrapf(sw_.yaw - atan2(-gv.x, -gv.y), -PI, PI)) > WAY_ANGLE else 0.0
		if float(rec.way_t) > WAY_S: _fail("J162", "her body %.0f deg off the way she goes for %.2f s" % [rad_to_deg(absf(wrapf(sw_.yaw - atan2(-gv.x, -gv.y), -PI, PI))), rec.way_t])
	else: rec.way_t = 0.0
	# J163: her jump and her sprint (see the header)
	if bool(sw_.shore_grounded) and float(sw_.wade_blend) < 0.05 and rig.people_walk != "" and not act_ and not cur.opts.has("hits"):     # (not by the pose's own name: it is called a blend while she goes over to the jump)
		var jp: Dictionary = rec.get("jp", {"stood": 0.0, "low": INF, "v": 0.0, "wide": 0.0, "air": false, "n": sw_.shore_jump_count, "full": 0.0, "top": 0.0}); rec.jp = jp
		var pel_y: float = J.pelvis.y - float(sw_.shore_floor_y)
		if not sw_.shore_is_airborne:
			if jp.air and int(sw_.shore_jump_count) > int(jp.n):
				if float(jp.v) > JP_RUN and float(jp.wide) < JP_WIDE and float(jp.t) > 0.45: _fail("J163", "a leap at %.1f m/s with her ankles only %.2f m apart" % [jp.v, jp.wide])
			if jp.air: jp.n = sw_.shore_jump_count; jp.low = INF
			jp.air = false; jp.v = gv.length()
			if not sw_.shore_jump_queued: jp.stood = pel_y if gv.length() < 0.2 else NAN; jp.low = INF
			else: jp.low = minf(jp.low, pel_y)
		else:
			if not jp.air:
				jp.wide = 0.0; jp.t = 0.0
				if t > 0.5 and int(sw_.shore_jump_count) > int(jp.n) and is_finite(float(jp.stood)) and float(jp.v) < 0.2 and float(jp.stood) - float(jp.low) < JP_CROUCH: _fail("J163", "she jumps without a crouch (her hips %.0f mm down)" % ((float(jp.stood) - float(jp.low)) * 1000.0))
			jp.air = true; jp.t = float(jp.t) + dt; jp.wide = maxf(jp.wide, (J.ankleL as Vector3).distance_to(J.ankleR))
		if cur.name.begins_with("B4 "):
			jp.full = float(jp.full) + dt if dv_.length() > 0.5 and t < 4.0 else 0.0
			jp.top = maxf(jp.top, gv.length())
			if absf(float(jp.full) - JP_SPRINT_S) < dt * 0.51 and float(jp.top) < JP_SPRINT: _fail("J163", "all the way down the button she runs only %.2f m/s" % jp.top)
	for side in ["L", "R"]:
		var fin: Transform3D = p["leg" + side].finMat
		var soles := _sole_points_full(fin)
		if p["leg" + side].has("toeMat"):
			# with a toe joint the toe end of the plate follows the toe bone (bent at the ball, toe frame origin = ball on the sole line)
			_toe_points(soles, p["leg" + side].toeMat)
		var lowest_gap := INF
		for sp_ in soles:
			var h: Dictionary = wq.ray_down(sp_.x, sp_.z, sp_.y + 0.6, 2.0)
			if h.is_empty(): continue
			var gap: float = sp_.y - h.position.y
			lowest_gap = minf(lowest_gap, gap)
			if not walking and gap < -SWIM_SOLE_SINK and h.normal.y > 0.5 and not wq.point_solid(sp_ + Vector3(0, 0.6, 0)):   # a floor, not a ceiling the ray started in
				# swimming (Mac playtest): settling onto the bottom put the feet into the sand. The point itself must be in
				# rock (a sole just under a thin slab's underside measures the slab's top as its floor)
				if wq.point_solid(sp_):
					_w("sole_under", -gap)
					_fail("J7", "swimming sole%s %.0f mm into the floor" % [side, -gap * 1000.0])
			if walking and gap < 0.0:
				# a sole point counts as sunk only if the point SOLE_UNDER above it is still inside rock
				var pq := PhysicsPointQueryParameters3D.new()
				pq.position = sp_ + Vector3(0, SOLE_UNDER, 0); pq.collision_mask = 1; pq.exclude = [body.get_rid()]
				if world.get_world_3d().direct_space_state.intersect_point(pq, 1).size() > 0:
					_w("sole_under", -gap)
					_fail("J7", "sole%s %.0f mm under the floor" % [side, -gap * 1000.0])
					if OS.has_environment("BS_SOLE"): print("    sole t=%.2f %s pt %d %s gap %.3f" % [t, side, soles.find(sp_), sp_.snappedf(0.001), gap])
		if not rec.has("rig_gap"): rec.rig_gap = {}; rec.rig_slide = {}
		rec.rig_gap[side] = lowest_gap     # (J121: the rig's own contact, which the mesh's is held to)
		if cur.opts.get("stand", false) and t > 1.0 and is_finite(lowest_gap):
			_w("stand_gap", absf(lowest_gap))
			if absf(lowest_gap) > STAND_GAP: _fail("J7", "standing sole%s %.0f mm off the floor" % [side, lowest_gap * 1000.0])
		var ankle: Vector3 = p["leg" + side].ik.eff
		var planted: bool = not rig.world_foot_placer.feet[side].stepping and not body.motor.swimmer.shore_is_airborne
		if not (walking and planted and is_finite(lowest_gap)) and rec.has("hov_w"): rec.hov_w[side].clear()
		if walking and planted and is_finite(lowest_gap):
			# slide: from touchdown, how far the heel and the ball have each moved; she slides if both have
			var heel: Vector3 = fin * Vector3(0, SOLE_HEEL - rig.fd_heel, -0.046 - rig.fd_ank)
			var ball: Vector3 = fin * Vector3(0, 0.11 + rig.fd_ball, -0.046 - rig.fd_ank)
			# (a thick boot, fd_sole > 0, bends at a joint 52 mm over the ground: heel up, what stands on the ground is the
			# toes' sole under the joint, which goes with the toe bone; the back part's sole swings away over it)
			if rig.fd_sole > 0.0 and p["leg" + side].has("toeMat"):
				ball = (p["leg" + side].toeMat as Transform3D) * Vector3(0, 0, -rig.fd_sole)
			# (a new plant is not a slide: with frames missed (B40 hitches) a whole step can lift and land between two
			# drawn frames, so the stance restarts whenever the placer's time on the ground went back)
			var fdt: float = rig.world_foot_placer.feet[side].down_t
			# J159: a planted foot is on the ground (see the header)
			if not rec.has("hov_w"): rec.hov_w = {"L": [], "R": []}; rec.hov = [0.0, 0.0, "L"]
			var hw_: Array = rec.hov_w[side]
			if fdt < PLANT_AIR_S: hw_.clear()     # (a touch-down is the swing's: J74 and the landing checks)
			else:
				hw_.append([t, lowest_gap - SOLE_REST])
				while hw_.size() > 1 and t - float(hw_[1][0]) >= PLANT_AIR_S - 1e-6: hw_.pop_front()
				if t - float(hw_[0][0]) >= PLANT_AIR_S - 1e-6:
					var hov := INF
					for hq in hw_: hov = minf(hov, float(hq[1]))
					if hov > float(rec.hov[0]): rec.hov = [hov, t, side]
					if hov > PLANT_AIR_MAX: _fail("J159", "planted foot%s: its sole %.0f mm over the ground for %.2f s (at most %.0f over its rest)" % [side, (hov + SOLE_REST) * 1000.0, PLANT_AIR_S, PLANT_AIR_MAX * 1000.0])
			if rec.stance.has(side) and fdt < float(rec.stance[side].get("down_t", -1.0)):
				rec.stance.erase(side)
			if not rec.stance.has(side):
				rec.stance[side] = {"heel": heel, "ball": ball, "hover": 0}
			var st: Dictionary = rec.stance[side]
			# (a heel-first landing, 25 Dec: the ball is still in the air, coming down over the heel. It stands, and can slide, from when it is on the ground)
			if rig.fd_sole > 0.0 and not st.get("ball_down", false):
				st.ball = ball; st.ball_down = ball.y - (wq.ray_down(ball.x, ball.z, ball.y + 0.3, 1.0).get("position", Vector3(0, INF, 0)) as Vector3).y < SOLE_REST + 0.006
				# (only where the heel did come first, the toes clearly higher: with the heel up, or on the sole's edge across a slope, the fore part is held to its place from the touchdown)
				var gaps_ := [heel, ball].map(func(q: Vector3) -> float: return q.y - (wq.ray_down(q.x, q.z, q.y + 0.3, 1.0).get("position", Vector3(0, INF, 0)) as Vector3).y)
				st.ball_down = st.ball_down or gaps_[1] < gaps_[0] + 0.02
				if not st.ball_down: st.ball = Vector3(INF, 0, INF)     # (the heel alone is judged)
			st.down_t = fdt
			var dh := Vector2(heel.x - st.heel.x, heel.z - st.heel.z).length()
			var db := Vector2(ball.x - st.ball.x, ball.z - st.ball.z).length()
			var slide := minf(dh, db)
			rec.rig_slide[side] = slide
			if OS.has_environment("BS_SLIDE") and slide > 0.008:
				var fpf = rig.world_foot_placer.feet[side]
				print("    slide t=%.2f %s heel %.0f ball %.0f mm  ank=%s fp=%s forced=%s otherStep=%s gap=%.3f" % [t, side, dh * 1000, db * 1000, ankle.snappedf(0.001), fpf.cur.snappedf(0.001), rig.world_foot_placer.forced[side], rig.world_foot_placer.feet["R" if side == "L" else "L"].stepping, lowest_gap])
			_w("skate", slide)
			if slide > SLIDE_MAX: _fail("J7", "foot%s slid %.0f mm while planted" % [side, slide * 1000.0])
			# hover: a planted foot must be on the ground
			st.hover = st.hover + 1 if lowest_gap > HOVER_GAP else 0
			if st.hover > 0: _w("stand_gap", lowest_gap)
			if st.hover >= HOVER_RUN: _fail("J7", "planted foot%s floating %.0f mm above the ground" % [side, lowest_gap * 1000.0])
		else:
			rec.stance.erase(side)
		prev["ankle" + side] = ankle
		sup_gap[side] = lowest_gap
	_check_support(p, dt, walking, sup_gap)
	_climb_row(p, dt, walking)     # (motion 10 r1) J130-J135
	_land_row(p, dt, walking, sup_gap)     # (motion 10 r2) J140-J143
	_snap_row(p, dt, walking)     # (motion 10 r2 drawn) J152-J158
	# J8 self contact
	var L: Dictionary = p.legL.ik
	var R: Dictionary = p.legR.ik
	var pairs := [[L.root, L.mid, R.root, R.mid, 0.048 + 0.048], [L.mid, L.eff, R.mid, R.eff, 0.034 + 0.034],
		[L.root, L.mid, R.mid, R.eff, 0.048 + 0.034], [L.mid, L.eff, R.root, R.mid, 0.034 + 0.048]]
	for pr in pairs:
		var ov: float = pr[4] - _seg_dist(pr[0], pr[1], pr[2], pr[3])
		_w("leg_overlap", ov)
		if ov > 0.02: _fail("J8", "legs overlap %.0f mm" % (ov * 1000.0))
	if cur.opts.has("brain"): _check_brain(p, dt)
	_check_breath(p, dt)
	_check_posture(p, dt)     # (posture)
	if OS.has_environment("BS_TRACE") and p.has("skel"): _trace_arm(p)
	_check_wave(p, dt)
	_check_head(p, dt)     # (head upgrade)
	_check_lengths(p)     # (Route A lever 1) J120
	_check_foot_mesh(p)     # (Route A lever 3a) J121, under AO_GIRL_BODY=mpfb
	if cur.opts.has("act"): _check_act(p, dt)
	_rf_check(p, dt)     # (reflex)
	for side in ["L", "R"]:
		var arm3: Dictionary = p["arm" + side]
		for pt in [arm3.mid.lerp(arm3.eff, 0.5), arm3.eff]:
			var cp: Vector3 = Geometry3D.get_closest_point_to_segment(pt, p.pelvisPos, p.neckPos)
			var sink: float = TORSO_R + 0.025 - pt.distance_to(cp)
			_w("torso_sink", sink)
			if sink > TORSO_SINK: _fail("J8", "arm%s %.0f mm into the torso" % [side, sink * 1000.0])

## J74-J76 support (see the header)
func _check_support(p: Dictionary, dt: float, walking: bool, gaps: Dictionary) -> void:
	var pl = rig.world_foot_placer
	var sw = body.motor.swimmer
	if not rec.has("sup"): rec.sup = {"calm": 0.0, "spell": 0.0, "n": 0, "plan": 0.0, "drawn": 0.0, "longest": 0.0, "total": 0.0, "spells": 0,
		"near": {"L": 0.0, "R": 0.0}, "step": {"L": false, "R": false}, "late": int(pl.land_late), "td": {"L": int(pl.feet.L.td_n), "R": int(pl.feet.R.td_n)}, "hover": 0.0, "late_n": 0, "late_mm": 0.0}
	var st: Dictionary = rec.sup
	var walk_now: bool = walking and not sw.shore_is_airborne and float(pl.run_w) <= 0.5 and float(pl.jump.landRecovery) <= 0.3 and not cur.opts.has("act") and rec.get("teleported", false) == (cur.opts.has("teleport") and t >= cur.opts.get("teleport", INF))
	st.calm = st.calm + dt if walk_now else 0.0
	var judged: bool = st.calm > SUP_GRACE
	var both_step: bool = pl.feet.L.stepping and pl.feet.R.stepping
	var both_off: bool = float(gaps.get("L", INF)) > SUP_OFF + SOLE_REST and float(gaps.get("R", INF)) > SUP_OFF + SOLE_REST
	if judged and (both_step or both_off):
		st.n += 1; st.spell += dt; st.total += dt
		if both_step: st.plan += dt
		if both_off: st.drawn += dt
		if st.n == 2: st.spells += 1
		if st.n >= 2:
			st.longest = maxf(st.longest, st.spell)
			_fail("J74", "walking with no foot in contact (%s)" % ("both feet swinging" if both_step else "both soles off the ground"))
			if OS.has_environment("BS_SUP"): print("    sup t=%.3f plan=%s drawn=%s gaps %.3f %.3f tL=%.2f tR=%.2f forced=%s ttl=%s" % [t, both_step, both_off, gaps.get("L", 9.0), gaps.get("R", 9.0), pl.feet.L.t, pl.feet.R.t, pl.forced, pl.ttl])
	else:
		st.n = 0; st.spell = 0.0
	for side in ["L", "R"]:
		var f = pl.feet[side]
		# J75: touch-downs since the last drawn frame (the placer's own record, made in its sub-step)
		if int(f.td_n) != int(st.td[side]):
			st.td[side] = int(f.td_n)
			if judged and (float(f.td_gap) > LATE_GAP or float(f.td_short) > LATE_XZ):
				st.late_n += 1; st.late_mm = maxf(st.late_mm, maxf(float(f.td_gap), 0.0) * 1000.0)
				_fail("J75", "foot%s put down %.0f mm above its landing, %.0f mm from its spot" % [side, float(f.td_gap) * 1000.0, float(f.td_short) * 1000.0])
				if OS.has_environment("BS_SUP"): print("    late t=%.3f %s gap %.3f short %.3f wait %.2f" % [t, side, f.td_gap, f.td_short, f.td_wait])
		# J76: held near its landing without touching down
		var ank: Vector3 = p["leg" + side].ik.eff
		# (its distance to where the ankle lands: the swing's own way there only shrinks it once it is past its
		# furthest; the clock runs while it is near and makes no more headway)
		var d_land: float = ank.distance_to(Vector3(f.to.x, float(f.g1) + 0.052 + rig.fd_ank, f.to.z))
		if not (judged and f.stepping):
			st.erase("hv" + side); st.near[side] = 0.0
		else:
			var hv: Vector2 = st.get("hv" + side, Vector2(-1.0, INF))     # (furthest so far, nearest since)
			if d_land > hv.x:
				hv = Vector2(d_land, d_land); st.near[side] = 0.0
			elif d_land < hv.y - HOVER_STILL:
				hv.y = d_land; st.near[side] = 0.0
			elif d_land < HOVER_NEAR: st.near[side] = float(st.near[side]) + dt
			st["hv" + side] = hv
		st.hover = maxf(st.hover, float(st.near[side]))
		if float(st.near[side]) > HOVER_S + 1e-6:
			_fail("J76", "swinging foot%s held within %.0f mm of its landing %.2f s" % [side, HOVER_NEAR * 1000.0, st.near[side]])
			if OS.has_environment("BS_SUP"): print("    hover t=%.3f %s near %.2f gap %.3f ft=%.2f wait=%.2f short=%.3f landed=%s" % [t, side, st.near[side], gaps.get(side, 9.0), f.t, f.wait, f.short, f.landed])
	if int(pl.land_late) != int(st.late):
		if judged:
			st.late_n += int(pl.land_late) - int(st.late)
			_fail("J75", "a swing put down by the wait cap, not arrived")
		st.late = int(pl.land_late)

# ---------------------------------------------------------------- (r6 elbows) J94, every case
## Gary 12 Dec, B91c front at t=15.6 (screenshot r6_elbows/gary_elbows_screenshot.png): "arms are bent the wrong way".
## J94 elbow side   every tick of every case, each drawn arm bent more than J94_FLEX: the elbow (its offset from the
##                  shoulder-to-wrist line, the bend plane's elbow side) points at most J94_RANGE.x deg from the arm's
##                  anatomical middle, J94_RANGE.y toward a hand held in front (where the upper arm turns most freely).
##                  Negative flexion is that: the forearm folding to the far side, the elbow pointing the wrong way.
##                  The middle, in the trunk's frame (x out, y toward the head, z toward the belly): J94_MID_OUT out and,
##                  by the shoulder-to-wrist line's rise along the trunk, J94_MID_BEL toward the back (-) or front (+): an
##                  arm along her flank points its elbow back, out to her side back, overhead out and forward.
##                  Independent of the rig's limit (body_math elbow_limit): this frame is the drawn skeleton's own (the
##                  neck over the waist, the shoulders' line), not the chest bone's. Planted: --fault elbowflip (every
##                  elbow mirrored across its shoulder-to-wrist line after the rig's limit: the pole flipped)
##                  JUDGEMENT, measured over all 119 cases at 30 Hz before the limit: the backward elbows (B91c/d at rest
##                  149-164, B44 trail 146-158, B90 wall 178, B50/B97 lying back 126-168) against the most of any other arm
##                  109 (B27 breach), the range set between
const J94_FLEX := 15.0
const J94_RANGE := Vector2(118.0, 160.0)
const J94_MID_OUT := 0.5
const J94_MID_BEL := [Vector2(-1.0, -1.0), Vector2(0.0, -0.8), Vector2(0.5, 0.0), Vector2(1.0, 0.8)]
func _elbow_row(sk: Dictionary) -> void:
	if not (sk.has("neck_lower") and sk.has("spine_01")): return
	var axis: Vector3 = ((sk["neck_lower"] as Transform3D).origin - (sk["spine_01"] as Transform3D).origin).normalized()
	var rt: Vector3 = (sk["upperarm_r"] as Transform3D).origin - (sk["upperarm_l"] as Transform3D).origin
	rt = (rt - axis * rt.dot(axis)).normalized()
	var bel := axis.cross(rt)
	if not rec.has("elb"): rec.elb = {"worst": 0.0, "t": 0.0, "k": "", "flex": 0.0, "turn": 0.0, "n": 0}
	var eb: Dictionary = rec.elb
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var out := rt * (-1.0 if k == "L" else 1.0)
		var S: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
		var E: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
		var W: Vector3 = (sk["hand_" + sd] as Transform3D).origin
		eb.turn = maxf(float(eb.turn), float(rig.elbow_turn.get(k, 0.0)) if rig != null and "elbow_turn" in rig else 0.0)
		var flex := _flex(S, E, W)
		if flex <= J94_FLEX: continue
		var d := W - S; var o := E - S
		var dl := Vector3(d.dot(out), d.dot(axis), d.dot(bel)).normalized()
		var ol := Vector3(o.dot(out), o.dot(axis), o.dot(bel))
		var op := ol - dl * ol.dot(dl)
		if op.length() < 1e-5: continue
		var bz := 0.0
		for i in range(1, J94_MID_BEL.size()):
			var p0: Vector2 = J94_MID_BEL[i - 1]; var p1: Vector2 = J94_MID_BEL[i]
			if dl.y <= p1.x or i == J94_MID_BEL.size() - 1:
				bz = lerpf(p0.y, p1.y, clampf((dl.y - p0.x) / (p1.x - p0.x), 0.0, 1.0)); break
		var mid := Vector3(J94_MID_OUT, 0.0, bz)
		mid = (mid - dl * mid.dot(dl)).normalized()
		var a := rad_to_deg(acos(clampf(op.normalized().dot(mid), -1.0, 1.0)))
		var lim := lerpf(J94_RANGE.x, J94_RANGE.y, smoothstep(0.5, 0.9, dl.z))
		if a - lim > float(eb.worst) - float(eb.get("lim", 0.0)) or eb.k == "":
			eb.worst = a; eb.lim = lim; eb.t = t; eb.k = k; eb.flex = flex
		if a > lim:
			eb.n += 1
			_fail("J94", "%s elbow points %.0f deg off its anatomical side (at most %.0f; elbow %.0f deg, the forearm folded the wrong way)" % [k, a, lim, flex])

# ---------------------------------------------------------------- (fingers 0.1) J99, every case
## J121 foot mesh (Route A lever 3a): the MPFB mesh's sole against the rig's contact points, see the header
const FM_TOL := 0.005
const FM_GROUND := 0.010
const FM_SLIDE := 0.015
const FM_FIRM := 0.004       # J121 (c): the rig's plate counts as planted within this of its rest gap over the ground
const FM_GLB := "res://assets/girl/route_a/girl_body.glb"
const FM_BIND := "res://assets/girl/route_a/girl_body_bind.json"
static var fm_mesh := {}      # loaded once: {"rest": {bone: Transform3D}, "v": PackedVector3Array, "bones": [names per vertex x4], "w": PackedFloat32Array, "tris": {side: [[i0,i1,i2], ...]}}
var fm_pts := {}              # per side: [[plate point (foot frame), i0, i1, i2, bary, on_toe]] for this rig's plate
func _fm_load() -> bool:
	if not fm_mesh.is_empty(): return fm_mesh.get("ok", false)
	fm_mesh.ok = false
	if not (ResourceLoader.exists(FM_GLB) and FileAccess.file_exists(FM_BIND)): return false
	var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FM_BIND))
	var rest := {}
	for n in bind.bones:
		var f: Dictionary = bind.bones[n]
		var v3 := func(a: Array) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))
		rest[n] = Transform3D(Basis(v3.call(f.x), v3.call(f.y), v3.call(f.z)), v3.call(f.o))
	var inst: Node = (load(FM_GLB) as PackedScene).instantiate()
	var src_skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var lod0: MeshInstance3D = null
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).ends_with("LOD0"): lod0 = mi
	if lod0 == null: inst.free(); return false
	var names := []
	for i in lod0.skin.get_bind_count():
		var nm := String(lod0.skin.get_bind_name(i))
		if nm == "" or not rest.has(nm): nm = src_skel.get_bone_name(lod0.skin.get_bind_bone(i))
		names.append(nm)
	var arr: Array = (lod0.mesh as ArrayMesh).surface_get_arrays(0)
	inst.free()
	var vb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var vw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nb: int = vb.size() / vv.size()
	var bn := []
	for i in vb.size(): bn.append(names[vb[i]])
	var tris := {"l": [], "r": []}
	var foot_w := func(i: int, sd: String) -> float:
		var w := 0.0
		for k in nb:
			if bn[i * nb + k] in ["foot_" + sd, "ball_" + sd]: w += vw[i * nb + k]
		return w
	for sd in ["l", "r"]:
		var on := {}
		for i in vv.size():
			if vv[i].y < 0.12 and foot_w.call(i, sd) > 0.3: on[i] = true
		for t3 in range(0, idx.size(), 3):
			if on.has(idx[t3]) and on.has(idx[t3 + 1]) and on.has(idx[t3 + 2]): tris[sd].append([idx[t3], idx[t3 + 1], idx[t3 + 2]])
	fm_mesh = {"ok": true, "rest": rest, "v": vv, "bones": bn, "w": vw, "nb": nb, "tris": tris}
	return true
## the closest point of triangle abc to p, as barycentric weights (Ericson, Real-Time Collision Detection 5.1.5)
static func _tri_bary(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a; var ac := c - a; var ap := p - a
	var d1 := ab.dot(ap); var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0: return Vector3(1, 0, 0)
	var bp := p - b; var d3 := ab.dot(bp); var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3: return Vector3(0, 1, 0)
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0: var v := d1 / (d1 - d3); return Vector3(1 - v, v, 0)
	var cp := p - c; var d5 := ab.dot(cp); var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6: return Vector3(0, 0, 1)
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0: var w := d2 / (d2 - d6); return Vector3(1 - w, 0, w)
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0: var w2 := (d4 - d3) / ((d4 - d3) + (d5 - d6)); return Vector3(0, 1 - w2, w2)
	var dn := 1.0 / (va + vb + vc); var v2 := vb * dn; var w3 := vc * dn
	return Vector3(1 - v2 - w3, v2, w3)
## a mesh vertex skinned on the drawn skeleton (world), as body_model.gd: each bone's pose times its rest frame's inverse
func _fm_skin(i: int, sk: Dictionary) -> Vector3:
	var out := Vector3.ZERO
	var nb: int = fm_mesh.nb
	var v: Vector3 = fm_mesh.v[i]
	for k in nb:
		var w: float = fm_mesh.w[i * nb + k]
		if w <= 0.0: continue
		var b: String = fm_mesh.bones[i * nb + k]
		if not sk.has(b): return Vector3(NAN, NAN, NAN)
		var x: Transform3D = sk[b]
		out += w * (Transform3D(x.basis.orthonormalized(), x.origin) * ((fm_mesh.rest[b] as Transform3D).affine_inverse() * v))
	return out
func _fm_rig_pt(sk: Dictionary, sd: String, e: Vector3, on_toe: bool) -> Vector3:
	if on_toe:
		var bm: Transform3D = sk["ball_" + sd]
		return Transform3D(bm.basis.orthonormalized(), bm.origin) * (e - Vector3(0, 0.11 + rig.fd_ball, -0.046 + rig.fd_line))
	var fm: Transform3D = sk["foot_" + sd]
	return Transform3D(fm.basis.orthonormalized(), fm.origin) * e
func _check_foot_mesh(p: Dictionary) -> void:
	if OS.get_environment("AO_GIRL_BODY") != "mpfb" or BodyLengths.foot_plate().is_empty() or not p.has("skel"): return
	if not _fm_load(): return
	var sk: Dictionary = p.skel
	if not sk.has("foot_l") or not sk.has("ball_l"): return
	if not rec.has("fm"):
		# (a) the plate on the mesh, once per case (the rig's plate: --fault foot changes it), in the rest pose
		rec.fm = {"stance": {}}
		fm_pts = {}
		var worst := 0.0; var worst_who := ""
		for sd in ["l", "r"]:
			var rf: Transform3D = fm_mesh.rest["foot_" + sd]
			var lst := []
			# (the plate's points, and the ball of the foot on the plate's plane: the slide's forefoot point, as J7's)
			for e in rig.sole_pts + [Vector3(0, 0.11 + rig.fd_ball, -0.048 - rig.fd_ank)]:
				var pr: Vector3 = rf * e
				var best := INF; var bt: Array = []; var bb := Vector3.ZERO
				for tr in fm_mesh.tris[sd]:
					var a: Vector3 = fm_mesh.v[tr[0]]; var b: Vector3 = fm_mesh.v[tr[1]]; var c: Vector3 = fm_mesh.v[tr[2]]
					var bc := _tri_bary(pr, a, b, c)
					var d := pr.distance_to(a * bc.x + b * bc.y + c * bc.z)
					if d < best: best = d; bt = tr; bb = bc
				lst.append([e, bt[0], bt[1], bt[2], bb, (e as Vector3).y > 0.11 + rig.fd_ball + 0.001])
				if best > worst: worst = best; worst_who = "%s plate point %s" % [sd, (e as Vector3).snappedf(0.001)]
			fm_pts[sd] = lst
			# the sole's contact (within 4 mm of the underside) past the plate's ends
			var under: float = -0.052 - rig.fd_ank
			var hy: float = -0.026 - rig.fd_heel; var ty: float = 0.142 + rig.fd_toe
			var inv := rf.affine_inverse()
			var seen := {}
			for tr in fm_mesh.tris[sd]:
				for i in tr:
					if seen.has(i): continue
					seen[i] = true
					var lv: Vector3 = inv * (fm_mesh.v[i] as Vector3)
					if lv.z > under + 0.004: continue
					var past := maxf(hy - lv.y, lv.y - ty)
					if past > worst: worst = past; worst_who = "%s sole %.0f mm past the plate's %s" % [sd, past * 1000.0, "heel" if lv.y < hy else "toe"]
		rec.fm.rest = worst
		_w("fm_rest", worst * 1000.0)
		if worst > FM_TOL: _fail("J121", "rest pose: %s, %.1f mm off the mesh's sole (at most %.0f)" % [worst_who, worst * 1000.0, FM_TOL * 1000.0])
	# (b) the skinned mesh against the rig, every tick
	var worst_d := 0.0; var who := ""
	var mesh_pts := {}
	var rig_pts := {}
	for sd in ["l", "r"]:
		var mp := []; var rp := []
		for it in fm_pts[sd]:
			var bc: Vector3 = it[4]
			var m: Vector3 = _fm_skin(it[1], sk) * bc.x + _fm_skin(it[2], sk) * bc.y + _fm_skin(it[3], sk) * bc.z
			var r: Vector3 = _fm_rig_pt(sk, sd, it[0], it[5])
			mp.append(m); rp.append(r)
			var d := m.distance_to(r)
			if d > worst_d: worst_d = d; who = "%s %s" % [sd, (it[0] as Vector3).snappedf(0.001)]
		mesh_pts[sd] = mp; rig_pts[sd] = rp
	_w("fm_skin", worst_d * 1000.0)
	if worst_d > FM_TOL + rec.fm.rest: _fail("J121", "the skinned mesh sole %.1f mm off the rig's contact point (%s)" % [worst_d * 1000.0, who])
	# (c) walking, a planted foot whose plate is firmly on the ground (the rig's lowest sole point within FM_FIRM of its rest gap over
	# the ground): the mesh sole on the ground too, and not sliding more than the bar, or than the rig's own plate does
	# (that slide is the motion's, J7's)
	if not p.mode.begins_with("shore") or body.motor.swimmer.shore_is_airborne: rec.fm.stance = {}; return
	for side in ["L", "R"]:
		var sd: String = side.to_lower()
		var f = rig.world_foot_placer.feet[side]
		var rg: float = float(rec.get("rig_gap", {}).get(side, INF))
		if f.stepping or not (rg <= SOLE_REST + FM_FIRM): rec.fm.stance.erase(side); continue
		var mp: Array = mesh_pts[sd]
		var low := INF
		for q in mp:
			var h: Dictionary = wq.ray_down(q.x, q.z, q.y + 0.6, 2.0)
			if not h.is_empty(): low = minf(low, q.y - h.position.y)
		if is_finite(low):
			_w("fm_ground", absf(low) * 1000.0)
			if absf(low) > FM_GROUND: _fail("J121", "planted foot%s: the mesh sole's lowest point %.0f mm %s the ground" % [side, absf(low) * 1000.0, "over" if low > 0.0 else "under"])
		var heel: Vector3 = mp[0]; var ball: Vector3 = mp[7]     # the heel end; the ball (J7's two points)
		var rh: Vector3 = rig_pts[sd][0]; var rb: Vector3 = rig_pts[sd][7]     # the rig's own, from the same moment
		var fdt: float = f.down_t
		if rec.fm.stance.has(side) and fdt < float(rec.fm.stance[side].down_t): rec.fm.stance.erase(side)
		if not rec.fm.stance.has(side): rec.fm.stance[side] = {"heel": heel, "ball": ball, "rh": rh, "rb": rb, "down_t": fdt}
		var st: Dictionary = rec.fm.stance[side]
		st.down_t = fdt
		var sl := minf(Vector2(heel.x - st.heel.x, heel.z - st.heel.z).length(), Vector2(ball.x - st.ball.x, ball.z - st.ball.z).length())
		_w("fm_slide", sl * 1000.0)
		# (the rig's plate over the same stretch: a planted foot the rig itself moves, as its pivot going from the ball to
		# the heel on a 30 deg ramp (3.3 cm in a tick, B35 at 120 Hz, the stand-in's plate as much), is the rig's, J7's)
		var rsl: float = minf(Vector2(rh.x - st.rh.x, rh.z - st.rh.z).length(), Vector2(rb.x - st.rb.x, rb.z - st.rb.z).length())
		rsl = maxf(rsl, float(rec.get("rig_slide", {}).get(side, 0.0)))
		if sl > FM_SLIDE and sl > rsl + FM_TOL: _fail("J121", "planted foot%s: the mesh sole slid %.0f mm (the rig's plate %.0f)" % [side, sl * 1000.0, rsl * 1000.0])

## J120 lengths (Route A lever 1): the drawn skeleton against the measured table, see the header
func _check_lengths(p: Dictionary) -> void:
	if not p.has("skel"): return
	var sk: Dictionary = p.skel
	var o := func(b: String) -> Vector3: return (sk[b] as Transform3D).origin
	var want := {}     # name: [drawn, measured]
	for sd in ["l", "r"]:
		if not sk.has("lowerarm_" + sd): continue
		want["upper arm " + sd] = [o.call("upperarm_" + sd).distance_to(o.call("lowerarm_" + sd)), LEN.upper_arm_len]
		want["forearm " + sd] = [o.call("lowerarm_" + sd).distance_to(o.call("hand_" + sd)), LEN.forearm_len]
		want["thigh " + sd] = [o.call("thigh_" + sd).distance_to(o.call("calf_" + sd)), LEN.thigh_len]
		want["shin " + sd] = [o.call("calf_" + sd).distance_to(o.call("foot_" + sd)), LEN.shin_len]
		if sk.has("middle_01_" + sd):
			want["hand " + sd] = [o.call("hand_" + sd).distance_to(o.call("middle_01_" + sd)), LEN.hand_len]
			for f in ["index", "middle", "ring", "pinky", "thumb"]:
				var ml: Array = LEN.thumb_len if f == "thumb" else (LEN.fingers[f] as Array)[1]
				for i in 2:
					want["%s %d %s" % [f, i + 1, sd]] = [o.call("%s_0%d_%s" % [f, i + 1, sd]).distance_to(o.call("%s_0%d_%s" % [f, i + 2, sd])), float(ml[i])]
	if sk.has("neck_upper"):
		want["neck_lower"] = [o.call("neck_lower").distance_to(o.call("neck_upper")), LEN.neck_seg]
	if cur.name.begins_with("B1 ") and t > 1.0 and rig.world_foot_placer.feet.L.stepping == false and rig.world_foot_placer.feet.R.stepping == false:
		var sp := _spans(p)
		want["pelvis-waist"] = [sp.pelvis_waist, LEN.pelvis_waist_len]
		want["waist-chest"] = [sp.waist_chest, LEN.waist_chest_len]
		want["chest-neck"] = [sp.chest_neck, LEN.neck_len]
		want["shoulder half width"] = [sp.shoulders * 0.5, LEN.shoulder_half_w]
		want["hip half width"] = [sp.hips * 0.5, LEN.hip_half_w]
	for k in want:
		var r: float = float(want[k][0]) / float(want[k][1]) - 1.0
		_w("len_err", absf(r) * 100.0)
		if absf(r) > LEN_TOL:
			_fail("J120", "%s %.1f mm against the measured %.1f (%+.1f %%, at most %.0f %%)" % [k, float(want[k][0]) * 1000.0, float(want[k][1]) * 1000.0, r * 100.0, LEN_TOL * 100.0])

## J99 fingers  (thread "Give the girl real fingers and spine"; ceiling critique r5 section 4: "fingertip contact; a relaxed
##              curl in the carried and trailing hand, opening into the reach, removes the paddle look in every swim frame;
##              grip on the dolphin's fin"). Measured on the DRAWN finger bones (skel, core/m04_body/hand_rig.gd), every
##              tick of every case; the hand's state (free / stroke / reach / surface / grip / rest) from the rig's finger dbg.
##  anatomy    every joint inside MCP FG_MCP, PIP FG_PIP, DIP FG_DIP deg (flexion +), the 30 finger bones present
##  free curl  a free hand in the water (not reaching, not on a surface, not riding): the four fingers' mean flexion
##             (MCP+PIP+DIP) inside FG_FREE deg (not the mitt, not a fist) on every tick, and the pinky at least
##             FG_CASCADE deg more flexed than the index on FG_CASCADE_SHARE of them (the resting cascade)
##  no mirror  both hands free for FG_MIRROR_MIN s or more: their mean flexion differs by FG_MIRROR deg or more on at least
##             FG_MIRROR_SHARE of those ticks
##  reach      a hand that reaches for a surface opens: its curl at the least during the reach at most FG_OPEN of its free mean
##  surface    on a surface no finger joint or pad inside the sand by more than FG_SINK (skin radius counted), and with the
##             palm down (the reflex's contact) at least 3 of 4 fingertips within FG_PAD of the sand on FG_PAD_SHARE of
##             those ticks; the fingers spread FG_SPREAD deg more than when free (index to pinky)
##  grip       riding (ride_ride, after FG_GRIP_T s): mean flexion at least FG_GRIP deg (the fingers wrap the grip)
##  smooth     no finger joint turns faster than FG_RATE deg/s over one 30 Hz frame; no joint reverses (1 deg or more) more than FG_REV times in 0.5 s
const FG_MCP := Vector2(-30.5, 90.5)
const FG_PIP := Vector2(-0.5, 110.5)
const FG_DIP := Vector2(-15.5, 80.5)
const FG_FREE := Vector2(40.0, 160.0)
const FG_CASCADE := 8.0
const FG_CASCADE_SHARE := 0.90
const FG_MIRROR := 2.0
const FG_MIRROR_SHARE := 0.50
const FG_MIRROR_MIN := 3.0
const FG_OPEN := 0.60
const FG_SINK := 0.003
const FG_PAD := 0.008
const FG_PAD_SHARE := 0.80
const FG_SPREAD := 5.0
const FG_GRIP := 120.0
const FG_GRIP_T := 0.5
const FG_RATE := 720.0
const FG_RATE_DT := 1.0 / 30.0
const FG_REV := 4
const FG_NAMES := ["index", "middle", "ring", "pinky"]
static func _fg_flex(prev: Transform3D, d: Vector3) -> float:
	return rad_to_deg(atan2(d.dot(prev.basis.z.normalized()), d.dot(prev.basis.y.normalized())))
## (spine r2) J100 girdle: each shoulder joint (upperarm origin) in the rib cage's frame (spine_03: y up the spine, z to
## the back): its range up/down and forward/back over the case (scapula elevation and protraction riding the arm)
func _girdle_row(p: Dictionary) -> void:
	var sk: Dictionary = p.skel
	if not rec.has("gd"): rec.gd = {"L": [Vector3.INF, -Vector3.INF], "R": [Vector3.INF, -Vector3.INF], "tw": [], "ro": [], "t": 0.0}
	# (spine r2) twist: the rib cage's x against the pelvis's x about the spine's line; roll: the pelvis's x against level
	var pel: Transform3D = sk.pelvis
	var c3: Transform3D = sk.spine_03
	var ax := (c3.origin - pel.origin).normalized()
	var px := pel.basis.x.normalized(); px = (px - ax * px.dot(ax)).normalized()
	var cx := c3.basis.x.normalized(); cx = (cx - ax * cx.dot(ax)).normalized()
	rec.gd.tw.append(rad_to_deg(px.signed_angle_to(cx, ax)))
	rec.gd.ro.append(rad_to_deg(asin(clampf(pel.basis.x.normalized().dot(Vector3.UP), -1.0, 1.0))))
	var c: Transform3D = sk.spine_03
	var cb := c.basis.orthonormalized()
	for k in ["L", "R"]:
		var q: Vector3 = cb.inverse() * ((sk["upperarm_" + k.to_lower()] as Transform3D).origin - c.origin)
		var r: Array = rec.gd[k]
		r[0] = Vector3(minf(r[0].x, q.x), minf(r[0].y, q.y), minf(r[0].z, q.z)); r[1] = Vector3(maxf(r[1].x, q.x), maxf(r[1].y, q.y), maxf(r[1].z, q.z))

# ---------------------------------------------------------------- (motion10 r1, r2) J136-J138, every case
## Critique r0 fault 1 (plans/girl_body/motion10/r0/critique_r0.md): "mode changes snap the whole body upright in 3 to 8
## frames": B17 f653-f656 (prone swim to standing, 0.1 s), B51d f853-f861 (the dolphin's release), B25 f254-f258 (40 deg at
## the surface). The reference keeps momentum through every change: the trunk pitches over 0.6-1.0 s.
## J136 / J137 mode pitch (J136 its rate, J137 its change of rate)   what a viewer sees: the drawn trunk's line (pelvis to the base of the neck) in the WORLD, its pitch
##                   in her own upright plane (the vertical plane square to her shoulders' line; summed by its steps,
##                   so it runs on through plumb: a body tipping over backwards does not fold the angle. motion10 r2b:
##                   round 1 read the line's height over the horizon and turned its sign when the level part of the
##                   line reversed between two ticks, which a pass BESIDE plumb never does at 60 Hz: see _mc_row).
##                   Through every change of mode (MC_BEFORE before it to MC_AFTER after it) its rate stays under
##                   MC_RATE and its change of rate under MC_ACC. The changes: she grounds or leaves the ground (swim to
##                   stand, wade to swim), her eye leaves or meets the water (a breach, a fall into the water), her body's
##                   activity changes phase (a ride's latch, ride, release; sitting down, lying down, rising).
##                   RATE-FAIR as check_drawn's D1/D2: both are taken over one fixed time (MC_W, 0.1 s: two ticks at
##                   20 Hz, twelve at 120), the pitch read at t - W/2, t + W/2 (rate) and t - W, t, t + W (its change)
##                   by the samples' times (a frame the game skipped, B40, is a longer step, not a faster turn), so the
##                   same motion reads the same at every tick rate and a one-tick step of s deg reads s / W deg/s,
##                   s / W2 deg/s2 at any of them.
##                   MC_RATE is the critique's (120 deg/s "outside an explicit flip"; there is none in the suite).
##                   MC_ACC: the critique asks 300 deg/s2 between 30 Hz frames. Over this window the sit-down the
##                   critique praises (B90, B91: "the sit and lie transitions are smooth") reads 484-513 on main and
##                   the least of main's faults 697 (B22's breach); main's three named faults read 2900 (B17),
##                   970 (B51d), 930 (B25). The line is between the two.
##                   GATED (motion10 r2: entries as well as exits, critique r1 N3, N4): grounding (swim to stand),
##                   leaving the ground (wade to swim: 281 deg/s on main, B17), a ride's latch (123-194 deg/s on main),
##                   its ride, its release and after, sitting down, sitting, standing up. A tick inside a gated
##                   change's window is judged whatever open change begins in it (leaving the ground her eye is over
##                   the water for a moment).
##                   OPEN, measured and printed in every case's line ("open mode changes"), not yet judged, each a
##                   fault that stands (motion10 r2 mode/progress.md): her eye through the surface alone (B25 150 deg/s;
##                   B22, B27, B47), lying down and rising (126 deg/s). An open phase stays open MC_OPEN_END after it
##                   ends.
## J138 mode legs    (motion10 r2; critique r1 N2 "swim to stand: legs snap under the body in 2 frames", B17 f653-f655)
##                   through a gated change (to MC_LEG_AFTER after it: later the gait's own steps fill the window) each
##                   drawn thigh's line, told in the pelvis' own frame, turns under MC_HIP (the critique's 400 deg/s;
##                   main 527 at B17's stand-up, the walk's own steps up to 325), and each knee's bend changes under
##                   MC_KNEE. The same fixed window (MC_W), so rate-fair as J136.
##                   MC_KNEE bounds the knee and does not tell main from this: a leg that comes under her from trailing
##                   behind, hips a hand above the floor, folds and opens again (527 deg/s, B17 22.05 s; main's weight
##                   switch 452), and the walk's own step in the same case reaches 525. The critique's 400 is under the
##                   gait's own.
## J139 phase step   (motion10 r2; drawn frames, B51a-h, B96 at the tick a ride's latch ends: a foot's ball 88-173 mm in
##                   one tick) the tick her activity changes phase (a ride's latch, ride, release; sitting down, up)
##                   her drawn pelvis' frame turns no more than MC_STEP beyond what it turns in the tick before or
##                   after: one pose handed to another must be the same body. Not a rate: a step is a step at any
##                   tick. Planted: --fault ridelean (rig.ride_lean_fault: what is left of the turn when a latch ends
##                   drawn as a hinge over the hip line where the latch drew a lean over the pelvis, set out from a
##                   rate read over two rig steps, the pull not carried with the creature; also J137 on B51f at 20 Hz,
##                   J15 on B51h at 120 Hz, check_drawn D1 on B51a-h and B96).
##                   Planted for r2's (the entries, J138): --fault modeentry (rig.mode_entry_fault / the motor's config
##                   mode_entry_fault: round 1's structure. Wading in and taking hold a blend weight is the turn, and
##                   the legs change generator on one).
##                   Planted: --fault modesnap (rig.mode_pitch_fault / the motor's config mode_pitch_fault: each mode's
##                   pose owns the trunk's pitch again and a blend weight switches it, main's structure).
const MC_W := 0.1
const MC_RATE := 120.0
const MC_ACC := 600.0
const MC_BEFORE := 0.25
const MC_AFTER := 1.5
const MC_SETTLE := 0.75
const MC_HIP := 400.0
const MC_KNEE := 600.0
const MC_STEP := 3.0          # deg (J139): a pelvis that turns smoothly at MC_ACC differs 1.5 deg between two 20 Hz ticks; the latch's end as round 2 first drew it stepped 6.7 (B51d) at any rate
const MC_LEG_AFTER := 0.75    # s: a change's legs are judged until this long after it (ML_T 0.55 s and a margin; later the gait's own steps are in the window)
const MC_OPEN_END := 0.5      # s: an open phase (a latch, lying down, rising) is open until this long after it ends
func _mc_row(p: Dictionary) -> void:
	var sk: Dictionary = p.skel
	if not (sk.has("neck_lower") and sk.has("pelvis")): return
	var u: Vector3 = ((sk["neck_lower"] as Transform3D).origin - (sk["pelvis"] as Transform3D).origin).normalized()
	var h := Vector2(u.x, u.z)
	if not rec.has("mc"): rec.mc = {"t": PackedFloat64Array(), "th": PackedFloat64Array(), "ev": [], "h": h, "sg": 1.0, "key": {},
		"hl": PackedVector3Array(), "hr": PackedVector3Array(), "kl": PackedFloat64Array(), "kr": PackedFloat64Array(), "pq": []}
	var mc: Dictionary = rec.mc
	# (motion10 r2, J138) each thigh's line in the pelvis' own frame, each knee's bend
	var pb: Basis = (sk["pelvis"] as Transform3D).basis.orthonormalized()
	mc.pq.append(pb.get_rotation_quaternion())     # (J139)
	for sd in ["l", "r"]:
		if not (sk.has("thigh_" + sd) and sk.has("calf_" + sd) and sk.has("foot_" + sd)): continue
		var th_: Vector3 = ((sk["calf_" + sd] as Transform3D).origin - (sk["thigh_" + sd] as Transform3D).origin).normalized()
		var sh_: Vector3 = ((sk["foot_" + sd] as Transform3D).origin - (sk["calf_" + sd] as Transform3D).origin).normalized()
		mc["h" + sd].append(pb.inverse() * th_)
		mc["k" + sd].append(rad_to_deg(acos(clampf(th_.dot(sh_), -1.0, 1.0))))
	# (motion10 r2b) the pitch is told in her own upright plane: the vertical plane square to her shoulders' line (its
	# heading 'f': level, a quarter turn from the line through her two shoulder joints), th = atan2(u.y, u . f), summed
	# by its steps so it runs on through plumb and past it.
	# REASON (monkey seed 2001, 54.5 and 55.6 s; her trunk going over backwards in a breach and coming back): round 1
	# read the line's height over the horizon (atan2(u.y, |h|)) and turned its sign over the tick the level part of the
	# line reversed between two samples. A body passes plumb BESIDE it, never through it (here 5 deg to the side, her
	# spine's side bend and her bank): the level part then swings round over several ticks (az -63, -13, +30, +56 deg
	# at 60 Hz) and never reverses between two of them, so no sign was turned and the angle folded at its top: a trunk
	# going steadily 87 -> 96 -> 106 -> 112 deg read 85 -> 83 -> 73 -> 64, a reversal of its rate that was not in the
	# picture (J137 -1547 deg/s2 there; the true figure was 714 a quarter second later). And whether the reversal was
	# seen depended on the tick: at 20 Hz the same pass does reverse between two samples. In her own plane a pass
	# beside plumb is what it is, a steady turn; the angle depends on no tick. Her shoulders' line and not her hips':
	# her pelvis yaws under her trunk (0.5 rad here, treading and turning), which would turn the plane with it.
	# With her shoulders' line near plumb (lying on her side, a barrel roll) the plane is kept as it was, and comes back
	# the way round that goes on from it.
	var xs := Vector3.ZERO
	if sk.has("upperarm_r") and sk.has("upperarm_l"): xs = (sk["upperarm_r"] as Transform3D).origin - (sk["upperarm_l"] as Transform3D).origin
	var f := Vector2(xs.z, -xs.x)
	if not mc.has("f"): mc.f = Vector2.ZERO; mc.fs = 1.0; mc.held = true; mc.acc = 0.0; mc.pth = NAN
	if xs.length() > 1e-6 and f.length() > 0.3 * xs.length():
		f = f.normalized() * float(mc.fs)
		if bool(mc.held) and (mc.f as Vector2).length() > 0.5 and f.dot(mc.f) < 0.0: mc.fs = -float(mc.fs); f = -f
		mc.f = f; mc.held = false
	else:
		mc.held = true
	var th_now := atan2(u.y, h.dot(mc.f)) if (mc.f as Vector2).length() > 0.5 else atan2(u.y, h.length())
	if is_finite(mc.pth): mc.acc = float(mc.acc) + wrapf(th_now - float(mc.pth), -PI, PI)
	else: mc.acc = th_now
	mc.pth = th_now
	mc.h = h
	mc.t.append(t); mc.th.append(rad_to_deg(float(mc.acc)))
	var sw = body.motor.swimmer
	var a = sw.get("act")
	var key := {"ground": bool(sw.shore_grounded),
		"air": _mc_air(sw),
		"act": (str(a.kind) + ":" + str(a.phase)) if (a != null and a.kind != "") else ""}
	for k in key:
		if mc.key.has(k) and mc.key[k] != key[k]: mc.ev.append([t, "%s %s -> %s" % [k, str(mc.key[k]), str(key[k])]])
	mc.key = key
	if cur.opts.has("teleport") and rec.has("teleported") and not mc.has("tp"): mc.tp = t

## her eye over the water, off the ground: "" no; "jump" off her feet (the shore's own airborne state: the land's);
## "fall" swimming, and the surface will take her when she is back (m02 tread_would); "dive" swimming, and she asks to
## dive (the player's stick or view: in head first, an explicit dive)
static func _mc_air(sw) -> String:
	if not bool(sw.config.has_surface) or bool(sw.shore_grounded) or sw.pos.y <= float(sw.config.surface_y): return ""
	if bool(sw.shore_is_airborne): return "jump"
	return "fall" if (sw.get("tread_would") == null or bool(sw.tread_would)) else "dive"

static func _mc_at3(ts: PackedFloat64Array, v: PackedVector3Array, x: float, k0: int) -> Vector3:
	var k := clampi(k0, 0, ts.size() - 2)
	while k > 0 and ts[k] > x: k -= 1
	while k < ts.size() - 2 and ts[k + 1] < x: k += 1
	var d := ts[k + 1] - ts[k]
	return v[k].lerp(v[k + 1], clampf((x - ts[k]) / d, 0.0, 1.0)).normalized() if d > 1e-9 else v[k]

static func _mc_at(ts: PackedFloat64Array, th: PackedFloat64Array, x: float, k0: int) -> float:
	var k := clampi(k0, 0, ts.size() - 2)
	while k > 0 and ts[k] > x: k -= 1
	while k < ts.size() - 2 and ts[k + 1] < x: k += 1
	var d := ts[k + 1] - ts[k]
	return lerpf(th[k], th[k + 1], clampf((x - ts[k]) / d, 0.0, 1.0)) if d > 1e-9 else th[k]

## the change's class: 0 gated; 1 open (reported: see the header), and how long after it it is judged
static func _mc_class(ev: String) -> Array:
	if ev.begins_with("air "): return [0 if (ev == "air  -> fall" or ev == "air fall -> ") else 1, MC_AFTER]
	for ph in ["rest:lie", "rest:rise"]:
		if ev.ends_with("-> " + ph): return [1, MC_AFTER]
		if ev.begins_with("act " + ph + " ->"): return [1, MC_OPEN_END]
	return [0, MC_AFTER]

func _mc_end() -> String:
	if not rec.has("mc"): return ""
	var mc: Dictionary = rec.mc
	var ts: PackedFloat64Array = mc.t; var th: PackedFloat64Array = mc.th
	if ts.size() < 8: return ""
	var t_end: float = ts[ts.size() - 1]
	var wr := [[0.0, 0.0, ""], [0.0, 0.0, ""]]; var wa := [[0.0, 0.0, ""], [0.0, 0.0, ""]]
	var n_ev := [0, 0]
	var evs: Array = mc.ev
	for e in evs: n_ev[int(_mc_class(e[1])[0])] += 1
	var legs: bool = mc.hl.size() == ts.size() and mc.hr.size() == ts.size()
	var wh := [0.0, 0.0, ""]; var wk := [0.0, 0.0, ""]
	var ei := -1     # each tick belongs to the latest change whose window has begun (a stand-up that follows a lunge is the stand-up's)
	for k in ts.size():
		var x := ts[k]
		while ei + 1 < evs.size() and float(evs[ei + 1][0]) - MC_BEFORE <= x: ei += 1
		if ei < 0 or x < MC_SETTLE + MC_W or x > t_end - MC_W: continue
		var e: Array = evs[ei]
		var cl: Array = _mc_class(e[1])
		# (r2) a tick inside a GATED change's window is judged, whatever open change began after it (leaving the
		# ground her eye is over the water for a moment: "air" at the same tick, B17 11.4 s)
		var ej := ei
		while cl[0] != 0 and str(e[1]).begins_with("air ") and ej > 0 and x <= float(evs[ej - 1][0]) + MC_AFTER:
			ej -= 1
			var cj: Array = _mc_class(evs[ej][1])
			if cj[0] == 0 and x <= float(evs[ej][0]) + float(cj[1]):
				e = evs[ej]; cl = cj
		if x > float(e[0]) + float(cl[1]): continue
		if mc.has("tp") and absf(x - float(mc.tp)) < 1.0: continue     # (B41: the game moved her 9 m, no motion of hers)
		var c: int = cl[0]
		if legs and c == 0 and x <= float(e[0]) + MC_LEG_AFTER:
			for sd in ["l", "r"]:
				var hv: PackedVector3Array = mc["h" + sd]
				var hrate := rad_to_deg(_mc_at3(ts, hv, x - MC_W * 0.5, k).angle_to(_mc_at3(ts, hv, x + MC_W * 0.5, k))) / MC_W
				var kv: PackedFloat64Array = mc["k" + sd]
				var krate := (_mc_at(ts, kv, x + MC_W * 0.5, k) - _mc_at(ts, kv, x - MC_W * 0.5, k)) / MC_W
				if hrate > float(wh[0]): wh = [hrate, x, e[1]]
				if absf(krate) > absf(float(wk[0])): wk = [krate, x, e[1]]
		var r := (_mc_at(ts, th, x + MC_W * 0.5, k) - _mc_at(ts, th, x - MC_W * 0.5, k)) / MC_W
		var ac := (_mc_at(ts, th, x + MC_W, k) - 2.0 * th[k] + _mc_at(ts, th, x - MC_W, k)) / (MC_W * MC_W)
		if absf(r) > absf(float(wr[c][0])): wr[c] = [r, x, e[1]]
		if absf(ac) > absf(float(wa[c][0])): wa[c] = [ac, x, e[1]]
	if absf(float(wr[0][0])) > MC_RATE:
		t = float(wr[0][1]); _fail("J136", "trunk pitches %.0f deg/s in the world through a change of mode (%s; at most %.0f)" % [wr[0][0], wr[0][2], MC_RATE])
	if absf(float(wa[0][0])) > MC_ACC:
		t = float(wa[0][1]); _fail("J137", "trunk's pitch rate changes %.0f deg/s2 through a change of mode (%s; at most %.0f)" % [wa[0][0], wa[0][2], MC_ACC])
	if float(wh[0]) > MC_HIP:
		t = float(wh[1]); _fail("J138", "a thigh turns %.0f deg/s in the hip through a change of mode (%s; at most %.0f)" % [wh[0], wh[2], MC_HIP])
	if absf(float(wk[0])) > MC_KNEE:
		t = float(wk[1]); _fail("J138", "a knee bends %.0f deg/s through a change of mode (%s; at most %.0f)" % [wk[0], wk[2], MC_KNEE])
	# (J139) the tick her activity changes phase: what her pelvis turns in it beyond the ticks either side of it
	var pq: Array = mc.pq
	var wp := [0.0, 0.0, ""]
	if pq.size() == ts.size():
		for e in evs:
			if not str(e[1]).begins_with("act ") or int(_mc_class(e[1])[0]) != 0: continue
			if mc.has("tp") and absf(float(e[0]) - float(mc.tp)) < 1.0: continue
			if float(e[0]) < MC_SETTLE + MC_W: continue     # (as J136: the case's start, her body still settling where it was put down; B48-B50's approach begins at 0.33 s)
			var k := ts.bsearch(float(e[0]) - 1e-6)
			if k < 2 or k > ts.size() - 2: continue
			var a1 := rad_to_deg((pq[k - 1] as Quaternion).angle_to(pq[k]))
			var a0 := rad_to_deg((pq[k - 2] as Quaternion).angle_to(pq[k - 1]))
			var a2 := rad_to_deg((pq[k] as Quaternion).angle_to(pq[k + 1]))
			var st := a1 - maxf(a0, a2)
			if st > float(wp[0]): wp = [st, e[0], e[1]]
	if float(wp[0]) > MC_STEP:
		t = float(wp[1]); _fail("J139", "her pelvis turns %.1f deg more in the tick her activity changes than in the ticks beside it (%s; at most %.1f)" % [wp[0], wp[2], MC_STEP])
	t = t_end
	if OS.has_environment("BS_MC"):
		print("      MC %s gated worst: rate %.0f deg/s at %.2f (%s), change %.0f deg/s2 at %.2f (%s), hip %.0f, knee %.0f" % [cur.name.split(" ")[0], wr[0][0], wr[0][1], wr[0][2], wa[0][0], wa[0][1], wa[0][2], wh[0], wk[0]])
		for e in evs: print("      MC %s %.3f %s" % [cur.name.split(" ")[0], e[0], e[1]])
	var txt := "; mode changes: %d, trunk pitch rate max %.0f deg/s at %.2f s (%s), its change %.0f deg/s2 at %.2f s (%s)" % [n_ev[0], wr[0][0], wr[0][1], wr[0][2], wa[0][0], wa[0][1], wa[0][2]]
	if pq.size() == ts.size() and float(wp[0]) > 0.0: txt += ", pelvis step %.1f deg at %.2f s" % [wp[0], wp[1]]
	if legs and n_ev[0] > 0: txt += ", hip rate max %.0f deg/s at %.2f s, knee rate max %.0f deg/s at %.2f s" % [wh[0], wh[1], wk[0], wk[1]]
	if n_ev[1] > 0: txt += "; open mode changes: %d, rate max %.0f deg/s at %.2f s (%s), its change %.0f deg/s2 at %.2f s (%s)" % [n_ev[1], wr[1][0], wr[1][1], wr[1][2], wa[1][0], wa[1][1], wa[1][2]]
	return txt

func _girdle_end() -> String:
	if not rec.has("gd"): return ""
	var t := "; girdle"
	for k in ["L", "R"]:
		var r: Array = rec.gd[k]
		var d: Vector3 = (r[1] - r[0]) * 1000.0
		t += " %s up %.0f fwd %.0f mm" % [k, d.y, d.z]
	t += "; trunk twist p2p median %.1f deg, pelvis roll %.1f deg (1 s windows)" % [_win_p2p(rec.gd.tw), _win_p2p(rec.gd.ro)]
	return t

## (spine r2) mean z (to her back) of the two shoulder joints in the rib cage's frame, mm
func _girdle_z(sk: Dictionary) -> float:
	var c: Transform3D = sk.spine_03
	var cb := c.basis.orthonormalized().inverse()
	var zl: float = (cb * ((sk.upperarm_l as Transform3D).origin - c.origin)).z
	var zr: float = (cb * ((sk.upperarm_r as Transform3D).origin - c.origin)).z
	return (zl + zr) * 500.0

## median over 1 s windows (after the first 2 s) of each window's peak to peak
func _win_p2p(a: Array) -> float:
	var n := maxi(1, tick)
	var vals := []
	var i := 2 * tick
	while i + n <= a.size():
		var lo := INF; var hi := -INF
		for j in range(i, i + n): lo = minf(lo, float(a[j])); hi = maxf(hi, float(a[j]))
		vals.append(hi - lo); i += n
	if vals.is_empty(): return 0.0
	vals.sort()
	return float(vals[vals.size() / 2])

func _finger_row(p: Dictionary, dt: float) -> void:
	var sk: Dictionary = p.skel
	if not rec.has("fg"):
		rec.fg = {"n": 0, "free_n": 0, "free_bad": 0, "free_min": INF, "free_max": -INF, "casc_ok": 0, "both_n": 0, "mirror_ok": 0,
			"reach_min": {"L": INF, "R": INF}, "free_sum": {"L": 0.0, "R": 0.0}, "free_c": {"L": 0, "R": 0},
			"sink": 0.0, "sink_t": 0.0, "pad_n": 0, "pad_ok": 0, "spread_free": 0.0, "spread_free_n": 0, "spread_surf": 0.0, "spread_surf_n": 0,
			"grip_n": 0, "grip_min": INF, "ride_t": 0.0, "rate": 0.0, "rate_t": 0.0, "rev": 0, "rev_t": 0.0, "prev": {}, "hist": {}, "anat": "", "missing": false}
	var fg: Dictionary = rec.fg
	if not sk.has("index_01_l"):
		if not rig.thalassa_exact and rig.fingers_on: fg.missing = true
		return
	fg.n += 1
	var dbg: Dictionary = rig.fingers.dbg
	var mode: String = p.mode
	if mode == "ride_ride": fg.ride_t += dt
	var meanf := {}
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var hx: Transform3D = sk["hand_" + sd]
		var hand := Transform3D(Basis(hx.basis.x, hx.basis.y, -hx.basis.z).orthonormalized(), hx.origin)     # z = the palm's side
		var st: String = str((dbg.get(k, {}) as Dictionary).get("state", "free"))
		var flexes := []; var abds := []
		for nm in FG_NAMES:
			var b1: Transform3D = sk[nm + "_01_" + sd]; var b2: Transform3D = sk[nm + "_02_" + sd]; var b3: Transform3D = sk[nm + "_03_" + sd]
			var d1 := b1.basis.y.normalized(); var d2 := b2.basis.y.normalized(); var d3 := b3.basis.y.normalized()
			var a := Vector3(_fg_flex(hand, d1), _fg_flex(b1, d2), _fg_flex(b2, d3))
			if a.x < FG_MCP.x or a.x > FG_MCP.y or a.y < FG_PIP.x or a.y > FG_PIP.y or a.z < FG_DIP.x or a.z > FG_DIP.y:
				if fg.anat == "": fg.anat = "%s %s MCP %.0f PIP %.0f DIP %.0f at %.2f s" % [k, nm, a.x, a.y, a.z, t]
			flexes.append(a.x + a.y + a.z)
			abds.append(rad_to_deg(atan2(d1.dot(hand.basis.x), d1.dot(hand.basis.y))) * (1.0 if k == "L" else -1.0))
			# smooth: rate and reversals per joint
			for j in 3:
				var key := "%s%s%d" % [k, nm, j]
				var v: float = a[j]
				# (rate over one 30 Hz frame, FG_RATE_DT, as the other pop checks: the same measure at every tick rate)
				var hw: Array = fg.hist.get(key, [])
				var back := Vector2(NAN, NAN)
				for qi in range(hw.size() - 1, -1, -1):
					if t - (hw[qi] as Vector2).x >= FG_RATE_DT - 1e-6: back = hw[qi]; break
				if fg.prev.has(key) and is_finite(back.x):
					var r: float = absf(v - back.y) / (t - back.x)
					if r > fg.rate:
						fg.rate = r; fg.rate_t = t; fg.rate_k = key
				fg.prev[key] = v
				var h: Array = fg.hist.get(key, [])
				h.append(Vector2(t, v))
				while h.size() > 0 and t - h[0].x > 0.5: h.pop_front()
				fg.hist[key] = h
			# pads and joints vs the sand
			if st in ["surface", "reach"] or (rig.fingers.dbg.get(k, {}) as Dictionary).get("plane", []).size() > 0:
				var rad: float = 0.0062
				for f in rig.fingers.fingers_def: if f[0] == nm: rad = f[3]
				for q: Array in [[b2.origin, rad], [b3.origin, rad], [b3 * Vector3(0, _fg_len(nm, 2), 0), rad * 0.8]]:
					var sy := _fg_sand_y(q[0])
					if is_finite(sy):
						var sink: float = (sy + float(q[1])) - (q[0] as Vector3).y
						if sink > fg.sink:
							fg.sink = sink; fg.sink_t = t
		var mf := 0.0
		for f in flexes: mf += f
		mf /= 4.0
		meanf[k] = mf
		var spr: float = float(abds[0]) - float(abds[3])
		if st == "free" and body.motor.swimmer.ground_walk_blend < 0.2 and mode == "swim":
			fg.free_n += 1
			fg.free_min = minf(fg.free_min, mf); fg.free_max = maxf(fg.free_max, mf)
			if mf < FG_FREE.x or mf > FG_FREE.y: fg.free_bad += 1
			if float(flexes[3]) - float(flexes[0]) >= FG_CASCADE: fg.casc_ok += 1
			fg.free_sum[k] += float((dbg[k] as Dictionary).curl); fg.free_c[k] += 1
			fg.spread_free += spr; fg.spread_free_n += 1
		if st == "reach": fg.reach_min[k] = minf(fg.reach_min[k], float((dbg[k] as Dictionary).curl))
		if st == "surface":
			fg.spread_surf += spr; fg.spread_surf_n += 1
			var ro: Dictionary = rig.reflex_out.get(k, {}) if rig._reflex_on() else {}
			var pl: Array = (dbg[k] as Dictionary).get("plane", [])
			if bool(ro.get("contact", false)) and pl.size() >= 2 and (pl[1] as Vector3).y > 0.7:     # pads on the sand (a wall's pads: not measured here)
				fg.pad_n += 1
				var near := 0
				for nm in FG_NAMES:
					var b3: Transform3D = sk[nm + "_03_" + sd]
					var tip := b3 * Vector3(0, _fg_len(nm, 2), 0)
					var sy2 := _fg_sand_y(tip)
					var rad2 := 0.0062
					for f in rig.fingers.fingers_def: if f[0] == nm: rad2 = f[3]
					if is_finite(sy2) and tip.y - rad2 * 0.8 - sy2 <= FG_PAD: near += 1
				if near >= 3: fg.pad_ok += 1
		if st == "grip" and mode == "ride_ride" and fg.ride_t > FG_GRIP_T:
			fg.grip_n += 1; fg.grip_min = minf(fg.grip_min, mf)
	if meanf.size() == 2 and str((dbg.get("L", {}) as Dictionary).get("state", "")) == "free" and str((dbg.get("R", {}) as Dictionary).get("state", "")) == "free" and mode == "swim":
		fg.both_n += 1
		if absf(float(meanf.L) - float(meanf.R)) >= FG_MIRROR: fg.mirror_ok += 1
	# reversals: count direction changes of 1 deg or more in each joint's last 0.5 s
	for key in fg.hist:
		var h: Array = fg.hist[key]
		if h.size() < 3: continue
		var n := 0; var dirn := 0; var ext: float = h[0].y
		for q: Vector2 in h:
			if dirn >= 0 and q.y < ext - 1.0:
				if dirn > 0: n += 1
				dirn = -1; ext = q.y
			elif dirn <= 0 and q.y > ext + 1.0:
				if dirn < 0: n += 1
				dirn = 1; ext = q.y
			elif (dirn > 0 and q.y > ext) or (dirn < 0 and q.y < ext): ext = q.y
		if n > fg.rev: fg.rev = n; fg.rev_t = t; fg.rev_k = key
## the ground just under a finger point (from 3 cm over it: a low ceiling or an upper bunk over her hand is not the ground)
## this hand is the one that trails along something (feel_along.gd)
func _trails_on(k: String) -> bool: return "along" in rig and rig.along.on and float(rig.along.ws[k]) > 0.0
func _fg_sand_y(q: Vector3) -> float:
	var h: Dictionary = wq.ray_down(q.x, q.z, q.y + 0.03, 0.3)
	return NAN if h.is_empty() else float((h.position as Vector3).y)
func _fg_len(nm: String, i: int) -> float:
	for f in rig.fingers.fingers_def:
		if f[0] == nm: return float(f[2][i])
	return 0.01
func _finger_end() -> String:
	if not rec.has("fg"): return ""
	var fg: Dictionary = rec.fg
	if fg.missing: _fail("J99", "fingers: the 30 finger bones are missing from the skeleton")
	if fg.n == 0: return ""
	if fg.anat != "": _fail("J99", "fingers: a joint outside its anatomical range: " + fg.anat)
	var txt := "; fingers: %d ticks" % fg.n
	if fg.free_n > 0:
		var cs: float = float(fg.casc_ok) / fg.free_n
		txt += ", free %d ticks mean flex %.0f-%.0f deg (%d outside), cascade %.0f %%" % [fg.free_n, fg.free_min, fg.free_max, fg.free_bad, cs * 100.0]
		if fg.free_bad > 0: _fail("J99", "fingers: a free hand's mean flexion %.0f-%.0f deg on %d ticks (inside %.0f-%.0f: not the mitt, not a fist)" % [fg.free_min, fg.free_max, fg.free_bad, FG_FREE.x, FG_FREE.y])
		if cs < FG_CASCADE_SHARE: _fail("J99", "fingers: the pinky %.0f deg more flexed than the index on %.0f %% of free ticks (at least %.0f %%)" % [FG_CASCADE, cs * 100.0, FG_CASCADE_SHARE * 100.0])
	var tk := 1.0 / float(tick)
	if fg.both_n * tk >= FG_MIRROR_MIN:
		var ms: float = float(fg.mirror_ok) / fg.both_n
		txt += ", hands apart %.0f %% of %.1f s" % [ms * 100.0, fg.both_n * tk]
		if ms < FG_MIRROR_SHARE: _fail("J99", "fingers: the two free hands within %.0f deg of each other on %.0f %% of %.1f s (mirror images; at most %.0f %%)" % [FG_MIRROR, (1.0 - ms) * 100.0, fg.both_n * tk, (1.0 - FG_MIRROR_SHARE) * 100.0])
	for k in ["L", "R"]:
		if fg.reach_min[k] < INF and fg.free_c[k] > 0:
			var fm: float = fg.free_sum[k] / fg.free_c[k]
			txt += ", %s reach curl %.2f (free %.2f)" % [k, fg.reach_min[k], fm]
			if fg.reach_min[k] > FG_OPEN * fm: _fail("J99", "fingers: %s hand reached at curl %.2f, its free mean %.2f (opens to at most %.0f %%)" % [k, fg.reach_min[k], fm, FG_OPEN * 100.0])
	txt += ", deepest pad %.1f mm" % (fg.sink * 1000.0)
	if fg.sink > FG_SINK: _fail("J99", "fingers: a finger %.1f mm inside the sand at %.2f s (at most %.0f)" % [fg.sink * 1000.0, fg.sink_t, FG_SINK * 1000.0])
	if fg.pad_n > 0:
		var ps: float = float(fg.pad_ok) / fg.pad_n
		txt += ", pads down %.0f %% of %d ticks" % [ps * 100.0, fg.pad_n]
		if ps < FG_PAD_SHARE: _fail("J99", "fingers: 3 of 4 fingertips on the sand on %.0f %% of the palm's contact ticks (at least %.0f %%)" % [ps * 100.0, FG_PAD_SHARE * 100.0])
	if fg.spread_surf_n > 0 and fg.spread_free_n > 0:
		var dsp: float = fg.spread_surf / fg.spread_surf_n - fg.spread_free / fg.spread_free_n
		txt += ", spread on a surface +%.0f deg" % dsp
		if dsp < FG_SPREAD: _fail("J99", "fingers: spread on a surface only %.1f deg more than free (at least %.0f)" % [dsp, FG_SPREAD])
	if fg.grip_n > 0:
		txt += ", grip min %.0f deg" % fg.grip_min
		if fg.grip_min < FG_GRIP: _fail("J99", "fingers: riding, the fingers' mean flexion %.0f deg (at least %.0f: they wrap the grip)" % [fg.grip_min, FG_GRIP])
	txt += ", rate max %.0f deg/s, reversals %d/0.5 s" % [fg.rate, fg.rev]
	if fg.rate > FG_RATE: _fail("J99", "fingers: a finger joint (%s) turned %.0f deg/s at %.2f s (at most %.0f)" % [fg.get("rate_k", "?"), fg.rate, fg.rate_t, FG_RATE])
	if fg.rev > FG_REV: _fail("J99", "fingers: a finger joint reversed %d times in 0.5 s at %.2f s (%s; at most %d)" % [fg.rev, fg.rev_t, fg.get("rev_k", ""), FG_REV])
	return txt

# ---------------------------------------------------------------- (r7 ceiling) J96, B44
## J96 low trail  (r7 ceiling, fault 2; critique ceiling_r5 section 3: B44 "the worst thing filmed": letting go at 10 s both legs
##                dropped from trailing to level in one frame (toes 306 -> 148 mm), the feet then pointed straight down with the
##                toes 48-56 mm over the sand for 1.2 s (a plank on tiptoe), the knees sagged to 70-87 mm (nearly a kneel), and
##                the right arm swung up over her head, elbow 143 mm over the shoulder at 643 deg/s). B44 from LT_FROM s: her legs
##                trail relaxed: the lowest toe tip at least LT_TOE over the sand and never falls more than LT_DROP in LT_DT s
##                (at least one tick), the lowest knee at least LT_KNEE over it, each foot at most LT_FOOT deg off its shin's
##                line (pointed along her legs, not stood on the sand); no elbow more than LT_ELBOW over its shoulder.
##                Before (20/30/120 Hz): toes min 66 mm, drop 151-216 mm, knees 88-89 mm, feet 85 deg, elbow 188-196 mm
const LT_FROM := 6.0
const LT_TOE := 0.15
const LT_DROP := 0.08
const LT_DT := 1.0 / 30.0
const LT_KNEE := 0.15
const LT_FOOT := 50.0
const LT_ELBOW := 0.15
func _lowtrail_row(sk: Dictionary) -> void:
	if t < LT_FROM - 1e-6: return
	if not rec.has("lt"): rec.lt = []
	var r := {"t": t, "toe": INF, "knee": INF, "foot": 0.0, "elb": -INF}
	for sd in ["l", "r"]:
		var kn: Vector3 = (sk["calf_" + sd] as Transform3D).origin; var an: Vector3 = (sk["foot_" + sd] as Transform3D).origin
		var toe: Vector3 = (sk["ball_" + sd] as Transform3D).origin
		var fy := _sand_y(toe); var ky := _sand_y(kn)
		if is_finite(fy): r.toe = minf(r.toe, toe.y - fy)
		if is_finite(ky): r.knee = minf(r.knee, kn.y - ky)
		if (toe - an).length() > 1e-4 and (an - kn).length() > 1e-4: r.foot = maxf(r.foot, rad_to_deg((toe - an).angle_to(an - kn)))
		r.elb = maxf(r.elb, (sk["lowerarm_" + sd] as Transform3D).origin.y - (sk["upperarm_" + sd] as Transform3D).origin.y)
	(rec.lt as Array).append(r)
func _lowtrail_end() -> String:
	if not rec.has("lt") or (rec.lt as Array).size() < 2: return ""
	var rows: Array = rec.lt
	var dt := float(rows[1].t) - float(rows[0].t)
	var n := maxi(1, roundi(LT_DT / dt))
	var toe := INF; var knee := INF; var foot := 0.0; var elb := -INF; var drop := 0.0
	var toe_t := NAN; var knee_t := NAN; var foot_t := NAN; var elb_t := NAN; var drop_t := NAN
	for i in rows.size():
		var r: Dictionary = rows[i]
		if float(r.toe) < toe: toe = r.toe; toe_t = r.t
		if float(r.knee) < knee: knee = r.knee; knee_t = r.t
		if float(r.foot) > foot: foot = r.foot; foot_t = r.t
		if float(r.elb) > elb: elb = r.elb; elb_t = r.t
		if i + n < rows.size() and float(r.toe) - float(rows[i + n].toe) > drop: drop = float(r.toe) - float(rows[i + n].toe); drop_t = r.t
	if toe < LT_TOE: _fail("J96", "low trail: a toe tip %.0f mm over the sand at %.2f s (at least %.0f: her legs trail, not stood on it)" % [toe * 1000.0, toe_t, LT_TOE * 1000.0])
	if drop > LT_DROP: _fail("J96", "low trail: the toes fall %.0f mm in %.3f s at %.2f s (at most %.0f: no drop step)" % [drop * 1000.0, float(n) * dt, drop_t, LT_DROP * 1000.0])
	if knee < LT_KNEE: _fail("J96", "low trail: a knee %.0f mm over the sand at %.2f s (at least %.0f: no kneel)" % [knee * 1000.0, knee_t, LT_KNEE * 1000.0])
	if foot > LT_FOOT: _fail("J96", "low trail: a foot %.0f deg off its shin at %.2f s (at most %.0f: pointed along her legs)" % [foot, foot_t, LT_FOOT])
	if elb > LT_ELBOW: _fail("J96", "low trail: an elbow %.0f mm over its shoulder at %.2f s (at most %.0f: no arm over her head)" % [elb * 1000.0, elb_t, LT_ELBOW * 1000.0])
	return "; low trail from %.1f s: toes min %.0f mm (%.2f s), drop max %.0f mm per %.3f s (%.2f s), knees min %.0f mm (%.2f s), foot max %.0f deg (%.2f s), elbow over shoulder max %.0f mm (%.2f s)" % [
		LT_FROM, toe * 1000.0, toe_t, drop * 1000.0, float(n) * dt, drop_t, knee * 1000.0, knee_t, foot, foot_t, elb * 1000.0, elb_t]

func _elbow_end() -> String:
	if not rec.has("elb"): return ""
	var eb: Dictionary = rec.elb
	return "; elbow side worst %.0f deg (range %.0f) %s at %.2f s, %d ticks past it, the rig's limit turned %.0f deg at most" % [eb.worst, float(eb.get("lim", 0.0)), eb.k, eb.t, eb.n, eb.turn]

## J130-J135 climbing (motion 10 r1): stairs and slopes as a gait, see the header
func _climb_floor(x: float, z: float, y: float) -> float:
	var h: Dictionary = wq.ray_down(x, z, y + 0.4, 3.0)
	return float(h.position.y) if not h.is_empty() else NAN

func _climb_row(p: Dictionary, dt: float, walking: bool) -> void:
	if not (cur.kind in ["stairs", "ramp"]) or cur.opts.has("act"): return
	var pl = rig.world_foot_placer
	var sw = body.motor.swimmer
	if not rec.has("cl"): rec.cl = {"calm": 0.0, "t": 0.0, "pair": 0.0, "ds": 0.0, "ds_max": 0.0, "stall": 0.0, "stall_max": 0.0, "drop": 0.0,
		"lean_s": 0.0, "slope_s": 0.0, "lean_t": 0.0, "step_s": 0.0, "step_n": 0, "land_bad": 0, "hist": [], "step": {"L": false, "R": false}, "last": {}}
	var c: Dictionary = rec.cl
	var pv: Vector3 = p.pelvisPos
	var hist: Array = c.hist
	hist.append([t, pv])
	while hist.size() > 2 and t - float(hist[1][0]) >= CL_WIN - 1e-6: hist.pop_front()
	var span: float = t - float(hist[0][0])
	var vel: Vector3 = (pv - hist[0][1]) / span if span > 1e-6 else Vector3.ZERO
	var hs: float = Vector2(vel.x, vel.z).length()
	var grade := 0.0
	var u := Vector2.ZERO
	if hs > 0.3 and span >= CL_WIN - 1e-6:
		u = Vector2(vel.x, vel.z) / hs
		var g1: float = _climb_floor(pv.x + u.x * CL_SPAN, pv.z + u.y * CL_SPAN, pv.y)
		var g0: float = _climb_floor(pv.x - u.x * CL_SPAN, pv.z - u.y * CL_SPAN, pv.y)
		var gm: float = _climb_floor(pv.x, pv.z, pv.y)
		# (the ground rises both behind her and ahead: coming onto a flight or over its top is not the climb these judge)
		if is_finite(g0) and is_finite(g1) and is_finite(gm) and minf(g1 - gm, gm - g0) > CL_GRADE * CL_SPAN * 0.5: grade = (g1 - g0) / (2.0 * CL_SPAN)
	var climbing: bool = walking and not sw.shore_is_airborne and grade > CL_GRADE and absf(float(sw.shore_yaw_rate)) < CL_TURN
	c.calm = c.calm + dt if climbing else 0.0
	var leg: float = p.legL.ik.root.distance_to(p.legL.ik.mid) + p.legL.ik.mid.distance_to(p.legL.ik.eff)
	var gnd := {}
	for side in ["L", "R"]:
		var a: Vector3 = p["leg" + side].ik.eff
		gnd[side] = _climb_floor(a.x, a.z, a.y)
	if c.calm <= CL_GRACE:
		c.ds = 0.0; c.stall = 0.0; c.last = {}
		for side in ["L", "R"]: c.step[side] = bool(pl.feet[side].stepping)
		return
	c.t += dt
	# J130, J131: the feet
	var both: bool = not pl.feet.L.stepping and not pl.feet.R.stepping
	c.ds = c.ds + dt if both else 0.0
	c.ds_max = maxf(c.ds_max, c.ds)
	if both and absf(float(gnd.L) - float(gnd.R)) < 0.02:
		c.pair += dt
		if c.pair > CL_PAIR_S + 1e-6: _fail("J130", "climbing with both feet planted on one level %.2f s (at most %.2f)" % [c.pair, CL_PAIR_S])
	if c.ds > CL_DS_S + 1e-6: _fail("J131", "climbing, both feet planted %.2f s (at most %.2f)" % [c.ds, CL_DS_S])
	for side in ["L", "R"]:
		var f = pl.feet[side]
		if c.step[side] and not f.stepping:     # a landing
			var o: String = "R" if side == "L" else "L"
			var rise: float = float(gnd[side]) - float(gnd[o])
			# (beside the other foot is a fault only where there was a step up to take: the ground goes on rising ahead
			# of the foot she stands on. At the top of the flight her feet do come together)
			var oa: Vector3 = p["leg" + o].ik.eff
			var on_up: bool = _climb_floor(oa.x + u.x * 0.5 * leg, oa.z + u.y * 0.5 * leg, oa.y) > float(gnd[o]) + 0.02
			if not pl.feet[o].stepping and ((rise < 0.02 and on_up) or rise > CL_RISE_MAX * leg):
				c.land_bad += 1
				_fail("J130", "climbing, foot%s landed %.0f mm %s the other foot (one step up at a time, at most %.0f)" % [side, absf(rise) * 1000.0, "above" if rise > 0.0 else "below", CL_RISE_MAX * leg * 1000.0])
			var spot := Vector3(f.planted.x, float(gnd[side]), f.planted.z)
			if not c.last.is_empty() and c.last.side != side:
				var dv: Vector3 = spot - c.last.spot
				c.step_s += Vector2(dv.x * u.x + dv.z * u.y, dv.y).length(); c.step_n += 1     # (along her travel and up: not the feet's width apart)
			c.last = {"side": side, "spot": spot}
		c.step[side] = bool(f.stepping)
	# J132, J133: the pelvis against the ground's own rise
	var own: float = hs * grade
	c.stall = c.stall + dt if vel.y < CL_STALL * own else 0.0
	c.stall_max = maxf(c.stall_max, c.stall)
	if c.stall > CL_STALL_S + 1e-6: _fail("J132", "climbing, the pelvis rose slower than %.0f %% of the ground's own rate for %.2f s (at most %.2f)" % [CL_STALL * 100.0, c.stall, CL_STALL_S])
	var drop: float = -vel.y * span
	c.drop = maxf(c.drop, drop)
	if drop > CL_DROP: _fail("J133", "climbing, the pelvis dropped %.0f mm in %.2f s (at most %.0f)" % [drop * 1000.0, span, CL_DROP * 1000.0])
	# J134: the trunk's lean into her travel, against the ground's angle
	if c.calm > CL_LEAN_GRACE:
		var tr: Vector3 = p.neckPos - p.pelvisPos
		c.lean_s += atan2(tr.x * u.x + tr.z * u.y, tr.y) * dt
		c.slope_s += atan(grade) * dt
		c.lean_t += dt

func _climb_end() -> String:
	if not rec.has("cl") or float(rec.cl.t) <= 0.0: return ""
	var c: Dictionary = rec.cl
	var leg: float = rig.thigh_len + rig.shin_len
	var txt := ", climb %.1f s: paired %.2f s, both down %.2f s, pelvis stall %.2f s drop %.0f mm" % [c.t, c.pair, c.ds_max, c.stall_max, c.drop * 1000.0]
	if float(c.lean_t) > 0.5:
		var r: float = float(c.lean_s) / maxf(1e-6, float(c.slope_s))
		txt += ", lean %.1f deg = %.2f x the ground's %.1f" % [rad_to_deg(c.lean_s / c.lean_t), r, rad_to_deg(c.slope_s / c.lean_t)]
		if r < CL_LEAN_LO or r > CL_LEAN_HI: _fail("J134", "climbing, the trunk leans %.1f deg into ground of %.1f deg (%.2f x, %.2f..%.2f asked)" % [rad_to_deg(c.lean_s / c.lean_t), rad_to_deg(c.slope_s / c.lean_t), r, CL_LEAN_LO, CL_LEAN_HI])
	if int(c.step_n) >= 3:
		var m: float = float(c.step_s) / float(c.step_n)
		txt += ", steps %d mean %.2f m (%.2f x leg)" % [c.step_n, m, m / leg]
		if m < CL_STEP * leg: _fail("J135", "climbing, her steps average %.2f m along the ground (%.2f x leg, at least %.2f)" % [m, m / leg, CL_STEP])
	return txt

## J140-J143 land locomotion (see the header): what a viewer sees of her momentum, her run, her arms and her stance,
## from the drawn pose and the world's floor (rays). Only two things are taken from the motor: whether the stick is
## held (its wanted speed) and whether she is in the air by a jump.
func _land_row(p: Dictionary, dt: float, walking: bool, gaps: Dictionary) -> void:
	if cur.opts.has("act") or cur.opts.has("teleport"): return
	var sw = body.motor.swimmer
	if not rec.has("ld"): rec.ld = {"hist": [], "des": 0.0, "stop": {}, "stops": [], "run_calm": 0.0, "run_t": 0.0, "fl_t": 0.0, "ds_t": 0.0,
		"walk_calm": 0.0, "arm": {"L": [], "R": []}, "arm_t0": -1.0, "arm_wins": [], "still": 0.0, "st_t": 0.0, "st_s": 0.0, "st_worst": 0.0, "up": {"L": false, "R": false}, "start_t": -9.0, "sw": {"L": [], "R": []}, "start_acc": 0.0, "start_at": 0.0, "py": [], "sink": {"start": [0.0, 0.0], "stop": [0.0, 0.0]}, "eye": [], "was_gr": true, "gr": {}, "gr_dec": [0.0, 0.0, 0.0], "ar_t": -9.0, "ar_prev": {}, "ar_v": [0.0, 0.0]}
	var c: Dictionary = rec.ld
	var pv: Vector3 = p.pelvisPos
	var hist: Array = c.hist
	hist.append([t, pv])
	while hist.size() > 2 and t - float(hist[1][0]) >= LD_WIN - 1e-6: hist.pop_front()
	var span: float = t - float(hist[0][0])
	var vel: Vector3 = (pv - hist[0][1]) / span if span > 1e-6 else Vector3.ZERO
	var hs: float = Vector2(vel.x, vel.z).length()
	var leg: float = p.legL.ik.root.distance_to(p.legL.ik.mid) + p.legL.ik.mid.distance_to(p.legL.ik.eff)
	var fr: float = hs / sqrt(9.81 * leg)
	var hip: Vector3 = (p.legL.ik.root + p.legR.ik.root) * 0.5
	var R: Vector3 = p.legR.ik.root - p.legL.ik.root; R.y = 0.0; R = R.normalized()
	var F := Vector3.UP.cross(R)     # her pelvis' own forward
	var gm: float = _climb_floor(pv.x, pv.z, pv.y)
	var level: bool = is_finite(gm)
	if level:
		for k in [-1.0, 1.0]:
			var gq: float = _climb_floor(pv.x + F.x * LD_SPAN * k, pv.z + F.z * LD_SPAN * k, pv.y)
			if not is_finite(gq) or absf(gq - gm) > LD_LEVEL: level = false
	var des: float = Vector2(sw.shore_desired_vel_xz).length()
	var on_land: bool = walking and level and not sw.shore_is_airborne and float(sw.wade_blend) < 0.02 and float(sw.shore_crouch_blend) < 0.02 and float(rig.world_foot_placer.jump.landRecovery) <= 0.0
	var straight: bool = absf(float(sw.shore_yaw_rate)) < LD_TURN
	var off := {}; var down := {}
	for side in ["L", "R"]:
		off[side] = float(gaps.get(side, 0.0)) > LD_OFF + SOLE_REST
		down[side] = float(gaps.get(side, 0.0)) < LD_DOWN + SOLE_REST
	# J147: grounding out of a swim she keeps her speed
	var eh: Array = c.eye
	eh.append([t, sw.pos])
	while eh.size() > 2 and t - float(eh[1][0]) >= LD_WIN - 1e-6: eh.pop_front()
	var e_span: float = t - float(eh[0][0])
	var e_v: float = Vector2(sw.pos.x - eh[0][1].x, sw.pos.z - eh[0][1].z).length() / e_span if e_span >= LD_WIN - 1e-6 else 0.0
	if sw.shore_grounded and not c.was_gr and e_v > LD_GROUND_MIN and not cur.opts.has("hits"): c.gr = {"t0": t, "v0": e_v}
	if sw.shore_grounded and not c.was_gr and e_v > LD_GROUND_MIN and not cur.opts.has("hits"): c.ar_t = t
	# J148: and her feet come down with her (no steps at her swim's speed)
	for side in ["L", "R"]:
		var rel_a: Vector3 = p["leg" + side].ik.eff - pv
		if sw.shore_grounded and t - float(c.ar_t) <= LD_ARRIVE_S and c.ar_prev.has(side) and t - float(c.ar_t) > 1e-6:
			var av: float = (rel_a - c.ar_prev[side]).length() / dt
			if av > float(c.ar_v[0]): c.ar_v = [av, t]
		c.ar_prev[side] = rel_a
	c.was_gr = sw.shore_grounded
	if not c.gr.is_empty() and t - float(c.gr.t0) >= LD_WIN - 1e-6:
		var g_dec: float = (float(c.gr.v0) - e_v) / (t - float(c.gr.t0))
		if g_dec > float(c.gr_dec[0]): c.gr_dec = [g_dec, c.gr.t0, c.gr.v0]
		c.gr = {}
	# J140: the stop
	var stp: Dictionary = c.stop
	if stp.is_empty():
		if on_land and straight and des < 0.05 and float(c.des) > 0.5 and hs > LD_STOP_MIN and span >= LD_WIN - 1e-6:
			c.stop = {"v0": hs, "fr0": fr, "p0": pv, "u": Vector2(vel.x, vel.z) / hs, "plants": 0, "ahead": -INF, "lean": INF, "t0": t}
	else:
		var u: Vector2 = stp.u
		if not on_land or des > 0.05 or cur.opts.has("hits"):
			c.stop = {}     # (she set off again, or left the ground, before she had stopped: not a stop)
		else:
			for side in ["L", "R"]:
				if c.up[side] and down[side]:
					stp.plants += 1
					var a: Vector3 = p["leg" + side].ik.eff
					stp.ahead = maxf(float(stp.ahead), (a.x - hip.x) * u.x + (a.z - hip.z) * u.y)
			var tr: Vector3 = p.neckPos - p.pelvisPos
			stp.lean = minf(float(stp.lean), rad_to_deg(atan2(tr.x * u.x + tr.z * u.y, tr.y)))
			if hs < LD_STOP_END:
				stp.d = Vector2(pv.x - stp.p0.x, pv.z - stp.p0.z).length()
				stp.s = t - float(stp.t0)
				c.stops.append(stp)
				var need: float = float(stp.v0) * float(stp.v0) / (2.0 * LD_BRAKE_G * 9.81)
				if float(stp.d) < need: _fail("J140", "stopped from %.2f m/s in %.2f m (%.2f s): harder than %.1f g (at least %.2f m)" % [stp.v0, stp.d, stp.s, LD_BRAKE_G, need])
				if float(stp.fr0) >= LD_RUN_FR:
					if int(stp.plants) < LD_PLANTS: _fail("J140", "stopped from a run (%.2f m/s) with %d landing(s) (at least %d)" % [stp.v0, stp.plants, LD_PLANTS])
					if float(stp.ahead) < LD_PLANT_AHEAD * leg: _fail("J140", "stopping from a run, no braking plant: the furthest landing %.2f m ahead of the hips (at least %.2f)" % [stp.ahead, LD_PLANT_AHEAD * leg])
					if float(stp.lean) > -LD_BRAKE_LEAN: _fail("J140", "stopping from a run, the trunk never leaned back to brake (least %.1f deg, %.1f behind plumb asked)" % [stp.lean, LD_BRAKE_LEAN])
				c.stop = {}
	# J145: setting off from a stand, the foot in the air against her hips
	if on_land and des > 0.5 and float(c.des) < 0.05 and hs < 0.3: c.start_t = t
	var starting: bool = on_land and straight and des > 0.5 and t - float(c.start_t) <= LD_START_S and not cur.opts.has("hits")
	for side in ["L", "R"]:
		var q: Array = c.sw[side]
		if not starting or not off[side]:
			q.clear()
			continue
		var an: Vector3 = p["leg" + side].ik.eff
		q.append([t, (an.x - hip.x) * F.x + (an.z - hip.z) * F.z])
		# the newest two spans of at least LD_START_WIN each (whole ticks)
		var i1 := q.size() - 1
		var i0 := i1
		while i0 > 0 and float(q[i1][0]) - float(q[i0][0]) < LD_START_WIN - 1e-6: i0 -= 1
		var im := i0
		while im > 0 and float(q[i0][0]) - float(q[im][0]) < LD_START_WIN - 1e-6: im -= 1
		var s1: float = float(q[i1][0]) - float(q[i0][0]); var s0: float = float(q[i0][0]) - float(q[im][0])
		if s1 >= LD_START_WIN - 1e-6 and s0 >= LD_START_WIN - 1e-6:
			var acc: float = ((float(q[i1][1]) - float(q[i0][1])) / s1 - (float(q[i0][1]) - float(q[im][1])) / s0) / (0.5 * (s0 + s1))
			if acc > float(c.start_acc): c.start_acc = acc; c.start_at = t
			while im > 0: q.pop_front(); im -= 1
	# J146: changing pace, the pelvis does not drop out from under her
	var py: Array = c.py
	# (a start is judged when it is the start of a run: the walk at full pace comes down 5 cm into every step of its own,
	# at 1.1 m/s, its bob, which is not this gate's to judge)
	var sink_k := "start" if (starting and des / sqrt(9.81 * leg) >= LD_RUN_FR) else ("stop" if (not c.stop.is_empty() and float(c.stop.fr0) >= LD_RUN_FR) else "")
	if sink_k == "": py.clear()
	else:
		py.append([t, pv.y, sink_k])
		while py.size() > 2 and t - float(py[1][0]) >= LD_START_WIN - 1e-6: py.pop_front()
		var sp_y: float = t - float(py[0][0])
		if sp_y >= LD_START_WIN - 1e-6 and py[0][2] == sink_k:
			var vdn: float = (float(py[0][1]) - pv.y) / sp_y
			if vdn > float(c.sink[sink_k][0]): c.sink[sink_k] = [vdn, t]
	for side in ["L", "R"]:
		if off[side]: c.up[side] = true
		elif down[side]: c.up[side] = false
	c.des = des
	# J141: the run's flight
	var running: bool = on_land and straight and fr >= LD_RUN_FR and des > 0.5 and not cur.opts.has("hits")
	c.run_calm = c.run_calm + dt if running else 0.0
	if c.run_calm > 0.5:
		c.run_t += dt
		if off.L and off.R: c.fl_t += dt
		if down.L and down.R: c.ds_t += dt
	# J142: the arms at a walk
	var walk_now: bool = on_land and straight and fr >= LD_WALK_FR.x and fr <= LD_WALK_FR.y and des > 0.5 and not cur.opts.has("hits") and vel.x * F.x + vel.z * F.z > 0.8 * hs     # (walking forwards: backing up and side steps carry the arms otherwise)
	c.walk_calm = c.walk_calm + dt if walk_now else 0.0
	# J149: the walk's vault. Walking on, the pelvis comes down into each step no faster than a fall from mid stance
	if not c.has("wy"): c.wy = []; c.wsink = [0.0, 0.0]
	# (where the walk is the measured gait whole: level ground as far as the rig looks, 0.45 m behind her to 1.35 m ahead,
	# and dry. Coming up to a step, a ramp or a stool, and wading, she walks the older flat-footed steps, which have no
	# vault yet and still drop 1.0-1.6 m/s into each step, as on main: motion10/r2/land/progress.md, round 2b, open)
	# (and steady: her travel's own direction not swinging round either. Strafing round a circle her facing is still and
	# her travel turns 1.2-2.0 rad/s: each swing's landing is moved through its flight, and the plan with it. There the
	# pelvis still comes down up to 0.88 m/s on the odd body, 1.29 without the vault: open)
	# (her travel's turn over 0.3 s: one tick's is noise at a frame hitch)
	if not c.has("v_hist"): c.v_hist = []
	var vh: Array = c.v_hist
	vh.append([t, atan2(vel.x, vel.z)])
	while vh.size() > 2 and t - float(vh[1][0]) >= 0.3 - 1e-6: vh.pop_front()
	var v_turn: float = absf(wrapf(float(vh[-1][1]) - float(vh[0][1]), -PI, PI)) / maxf(t - float(vh[0][0]), dt)
	if c.walk_calm > 0.5 and v_turn < LD_TRAVEL_TURN and float(rig.world_foot_placer.walk_lvl_last) >= 0.999:
		var wy: Array = c.wy
		wy.append([t, pv.y - gm])
		while wy.size() > 2 and t - float(wy[1][0]) >= LD_START_WIN - 1e-6: wy.pop_front()
		var sp_w: float = t - float(wy[0][0])
		if sp_w >= LD_START_WIN - 1e-6:
			var wdn: float = (float(wy[0][1]) - (pv.y - gm)) / sp_w
			if wdn > float(c.wsink[0]): c.wsink = [wdn, t]
	else: c.wy.clear()
	# J150: the planted foot's heel keeps up with its lean. J151: the gait's phase is not stepped at a contact
	if not c.has("hlag"): c.hlag = [0.0, 0.0]; c.gp = NAN; c.gpace = NAN; c.gstep = [0.0, 0.0, 0.0]
	var fpl = rig.world_foot_placer
	if walk_now:
		for side in ["L", "R"]:
			var ff = fpl.feet[side]
			if not ff.stepping and float(fpl.run_blend) < 0.30 and is_finite(ff.lean_prev) and float(ff.lean_prev) < -0.02 and float(ff.toe_pitch) <= 0.0:     # (a walk's roll: with the run coming in the heel is the push-off's)
				var hl: float = float(ff.toe_pitch) - float(ff.lean_prev)
				if hl > float(c.hlag[0]): c.hlag = [hl, t]
	# (the tick a foot meets the ground the phase has a new error to take up: the share of it taken in that tick, per s)
	var g_last: float = maxf(float(fpl.gait_last.L), float(fpl.gait_last.R))
	if walk_now and float(fpl.gait_w) > 0.5 and is_finite(c.gp) and g_last != float(c.gpace):
		var g_dc: float = wrapf(float(fpl.gait_p) - float(c.gp), -0.5, 0.5) - dt / float(fpl.gait_T)
		var g_e0: float = float(fpl.gait_corr) + g_dc
		if absf(g_e0) > 0.02 and g_dc / g_e0 / dt > float(c.gstep[0]): c.gstep = [g_dc / g_e0 / dt, t, g_e0]
	c.gpace = g_last
	c.gp = float(fpl.gait_p)
	if c.walk_calm > 0.5:
		if float(c.arm_t0) < 0.0: c.arm_t0 = t; c.arm = {"L": [], "R": []}
		var u2 := Vector2(vel.x, vel.z) / maxf(hs, 1e-6)
		for side in ["L", "R"]:
			var w: Vector3 = p["arm" + side].eff
			var a2: Vector3 = p["leg" + side].ik.eff
			c.arm[side].append(Vector2((w.x - hip.x) * u2.x + (w.z - hip.z) * u2.y, (a2.x - hip.x) * u2.x + (a2.z - hip.z) * u2.y))
		if t - float(c.arm_t0) >= LD_ARM_WIN - 1e-6:
			var row := {}
			for side in ["L", "R"]:
				var lo := INF; var hi := -INF; var sx := 0.0; var sy := 0.0; var sxx := 0.0; var syy := 0.0; var sxy := 0.0
				var n := float(c.arm[side].size())
				for q in c.arm[side]:
					lo = minf(lo, q.x); hi = maxf(hi, q.x); sx += q.x; sy += q.y; sxx += q.x * q.x; syy += q.y * q.y; sxy += q.x * q.y
				var vx: float = sxx / n - (sx / n) * (sx / n); var vy: float = syy / n - (sy / n) * (sy / n)
				row[side] = Vector3(hi - lo, lo, (sxy / n - sx * sy / (n * n)) / sqrt(maxf(1e-12, vx * vy)))
			row.leg = leg
			c.arm_wins.append(row)
			c.arm_t0 = -1.0
	else:
		c.arm_t0 = -1.0
	# J143: standing
	var still: bool = on_land and des < 0.05 and hs < 0.02 and absf(float(sw.shore_yaw_rate)) < 0.05 and not cur.opts.has("hits")
	c.still = c.still + dt if still else 0.0
	if c.still > LD_STAND_S:
		var sh: Vector3 = (p.armL.root + p.armR.root) * 0.5
		var off_f: float = (sh - hip).dot(F)
		c.st_t += dt; c.st_s += off_f * dt
		if absf(off_f) > absf(float(c.st_worst)): c.st_worst = off_f
		# J144 (only with the body's own mesh, as J121): the pelvis and the rib cage against the mesh's own standing attitude
		if OS.get_environment("AO_GIRL_BODY") == "mpfb" and not BodyLengths.foot_plate().is_empty() and p.has("skel") and _fm_load():
			for bn in ["pelvis", "spine_03"]:
				var bx: Transform3D = p.skel[bn]
				var br := bx.basis.x.normalized(); br.y = 0.0; br = br.normalized()
				var ry: Vector3 = (fm_mesh.rest[bn] as Transform3D).basis.y.normalized()     # (the bind's front is -z)
				var d: float = _tilt(bx.basis.y.normalized(), Vector3.UP.cross(br)) - rad_to_deg(atan2(-ry.z, ry.y))
				# (her carriage: the mean over the time she stands, so over her breath, which rocks the rib cage a degree each way)
				var key: String = "rt_" + bn
				c[key] = float(c.get(key, 0.0)) + d * dt
		if absf(off_f) > LD_STAND: _fail("J143", "standing, shoulders %.1f cm %s the hips (at most %.1f)" % [absf(off_f) * 100.0, "ahead of" if off_f > 0.0 else "behind", LD_STAND * 100.0])

## (motion 10 r2 drawn) J152-J158: the drawn joints do not snap where round 2's roots were. A snap is what
## tests/check_drawn.py calls D1: how far a joint (against the pelvis, an elbow against its shoulder, the pelvis and
## the feet in the world) is, at one tick, from the middle of its places a tick before and a tick after. Each is taken
## only in the spell its root acted in, and judged against SN_LIM from SN_MIN_TICK Hz up.
func _snap_row(p: Dictionary, dt: float, walking: bool) -> void:
	if cur.opts.has("teleport") or not p.has("skel"): return
	var sk: Dictionary = p.skel
	for b in ["pelvis", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "lowerarm_l", "lowerarm_r", "upperarm_l", "upperarm_r"]:
		if not sk.has(b): return
	if not rec.has("sn"): rec.sn = {"h": [], "w": {}, "worst": {}, "lv": NAN, "air": false, "mg": -1, "calm": 0, "arm": 0, "rw": {"L": 0.0, "R": 0.0}}
	var c: Dictionary = rec.sn
	var sw = body.motor.swimmer
	var fpl = rig.world_foot_placer
	var pel: Vector3 = (sk.pelvis as Transform3D).origin
	var row := {"t": t, "f": {}, "v": {}}
	row.v.pelvis = pel
	for sd in ["l", "r"]:
		row.v["knee_" + sd] = (sk["calf_" + sd] as Transform3D).origin - pel
		row.v["ankle_" + sd] = (sk["foot_" + sd] as Transform3D).origin - pel
		row.v["elbow_" + sd] = (sk["lowerarm_" + sd] as Transform3D).origin - (sk["upperarm_" + sd] as Transform3D).origin
		row.v["foot_" + sd] = (sk["foot_" + sd] as Transform3D).origin
		row.v["heel_" + sd] = (sk["foot_" + sd] as Transform3D).origin - (sk["ball_" + sd] as Transform3D).origin
	var grounded: bool = walking and not sw.shore_is_airborne
	var w: Dictionary = c.w
	# J152: the level walk handed to or from the flat-footed steps (the walk's own weight for the ground, as it changes)
	var lv: float = float(fpl.rocker_level)
	var sp_now: float = (sw.shore_vel_xz as Vector2).length()
	if is_finite(c.lv) and absf(lv - float(c.lv)) > 1e-6 and grounded and sp_now >= 0.30: w.J152 = t + 1.5 * dt
	c.lv = lv
	row.f.J152 = grounded and float(fpl.jump.landRecovery) <= 0.0 and t <= float(w.get("J152", -1.0)) and not cur.opts.has("hits")     # (as J145-J151: not where she is bumped about, the monkey)
	# J154: she leaves the ground
	if sw.shore_is_airborne and not c.air and walking and float(sw.shore_jump_vel_y) <= 0.2: w.J154 = t + SN_AIR_S     # (walked or ran off an edge: a jump throws her legs)
	c.air = sw.shore_is_airborne
	row.f.J154 = walking and t <= float(w.get("J154", -1.0))
	# J155: a hand's reflex hands back; J157: no reflex on either arm
	var free := true
	for side in ["L", "R"]:
		var h = rig.reflex.hands[side] if rig.reflex != null else null
		var hw: float = float(h.w) if h != null else 0.0
		if hw > 1e-4 or float(c.rw[side]) > 1e-4: free = false
		row.f["J155" + side] = (hw < SN_TAIL_W and float(c.rw[side]) > hw) or (hw <= 0.0 and float(c.rw[side]) > 0.0)
		c.rw[side] = hw
	c.arm = int(c.arm) + 1 if (free and grounded and float(sw.wade_blend) < 0.02 and not cur.opts.has("act")) else 0
	row.f.J157 = int(c.arm) >= 3
	# J156: the walk's vault
	c.calm = int(c.calm) + 1 if (grounded and float(fpl.walk_lvl_last) >= 0.999 and float(sw.wade_blend) < 0.02 and float(fpl.jump.landRecovery) <= 0.0) else 0
	row.f.J156 = int(c.calm) >= 3 and not cur.opts.has("hits")
	# J158: the wading blend's legs take or leave the ground
	var mg: int = int(rig._ml_g)
	if mg != int(c.mg) and mg >= 0 and c.has("mg_seen"): w.J158 = t + 1.5 * dt
	c.mg_seen = true
	c.mg = mg
	row.f.J158 = t <= float(w.get("J158", -1.0))
	# J160: a foot swings down a step (a landing SN_STEP_DOWN or more under the ground it left); J161: a swinging foot
	# is over its landing, its clock run out, and comes down on it
	for side in ["L", "R"]:
		var ff = fpl.feet[side]
		var sw_on: bool = grounded and ff.stepping and not cur.opts.has("hits")
		# (J160 is the leg she stands on: the other one's)
		row.f["J160" + ("R" if side == "L" else "L")] = sw_on and float(ff.g0) - float(ff.g1) >= SN_STEP_DOWN and not fpl.feet["R" if side == "L" else "L"].stepping
		row.f["J161" + side] = sw_on and float(ff.t) >= 1.0 and float(ff.g0) - float(ff.g1) >= SN_STEP_DOWN
	var h3: Array = c.h
	h3.append(row)
	if h3.size() > 3: h3.pop_front()
	if h3.size() < 3: return
	var a: Dictionary = h3[0]; var m: Dictionary = h3[1]; var z: Dictionary = h3[2]
	var k2 := {}
	for k in m.v: k2[k] = ((m.v[k] as Vector3) - ((a.v[k] as Vector3) + (z.v[k] as Vector3)) * 0.5).length()
	var on := func(g: String) -> bool: return bool(m.f.get(g, false)) or bool(z.f.get(g, false))
	var take := func(g: String, val: float, what: String) -> void:
		if val > float(c.worst.get(g, [0.0])[0]): c.worst[g] = [val, float(m.t), what]
	if on.call("J152"):
		for k in ["knee_l", "knee_r", "ankle_l", "ankle_r", "heel_l", "heel_r", "pelvis"]: take.call("J152", k2[k], k)
	for side in ["L", "R"]:
		var sd: String = side.to_lower()
		if on.call("J155" + side): take.call("J155", k2["elbow_" + sd], "elbow_" + sd)
	if on.call("J154"):
		for k in ["knee_l", "knee_r", "ankle_l", "ankle_r"]: take.call("J154", k2[k], k)
	if bool(a.f.J156) and bool(m.f.J156) and bool(z.f.J156): take.call("J156", absf((m.v.pelvis as Vector3).y - ((a.v.pelvis as Vector3).y + (z.v.pelvis as Vector3).y) * 0.5), "pelvis")
	if bool(a.f.J157) and bool(m.f.J157) and bool(z.f.J157):
		for k in ["elbow_l", "elbow_r"]: take.call("J157", k2[k], k)
	if on.call("J158"):
		for k in ["foot_l", "foot_r"]: take.call("J158", k2[k], k)
	for side in ["L", "R"]:
		var sd: String = side.to_lower()
		if on.call("J160" + side):
			take.call("J160", k2["knee_" + sd], "knee_" + sd)
			take.call("J160", absf((m.v.pelvis as Vector3).y - ((a.v.pelvis as Vector3).y + (z.v.pelvis as Vector3).y) * 0.5), "pelvis")
		if on.call("J161" + side):
			for k in ["knee_" + sd, "ankle_" + sd]: take.call("J161", k2[k], k)

func _snap_end() -> String:
	if not rec.has("sn"): return ""
	var c: Dictionary = rec.sn
	var dt := 1.0 / float(tick)
	var txt := ""
	var says := {"J152": "the level walk handed over with a foot in the air", "J154": "leaving the ground",
		"J155": "a hand's reflex handing back", "J156": "walking on level ground, her pelvis' height", "J157": "walking, an arm with no reflex on it", "J158": "the wading legs taking or leaving the ground",
		"J160": "stepping down", "J161": "a swinging foot coming down on its landing"}
	var gs: Array = c.worst.keys(); gs.sort()
	for g in gs:
		var wv: Array = c.worst[g]
		var lim: float = float(SN_LIM[g][0]) + float(SN_LIM[g][1]) * dt * dt
		txt += " %s %s %.0f mm (%.2f s);" % [g, wv[2], float(wv[0]) * 1000.0, wv[1]]
		if tick >= SN_MIN_TICK and float(wv[0]) > lim: _fail(g, "%s: %s snaps %.0f mm in a tick at %.2f s (at most %.0f)" % [says[g], wv[2], float(wv[0]) * 1000.0, wv[1], lim * 1000.0])
	return ", snaps:" + txt if txt != "" else ""

func _land_end() -> String:
	if not rec.has("ld"): return ""
	var c: Dictionary = rec.ld
	var txt := ""
	if not c.stops.is_empty():
		txt += ", stops:"
		for stp in c.stops: txt += " %.2f m/s in %.2f m %.2f s %d landings (furthest %.2f m ahead) trunk %.1f deg;" % [stp.v0, stp.d, stp.s, stp.plants, stp.ahead, stp.lean]
	if float(c.run_t) >= LD_RUN_MIN:
		var share: float = float(c.fl_t) / float(c.run_t)
		txt += " run %.1f s: flight %.0f %%, both soles down %.2f s" % [c.run_t, share * 100.0, c.ds_t]
		if share < LD_FLIGHT: _fail("J141", "running, daylight under both soles %.0f %% of the time (at least %.0f)" % [share * 100.0, LD_FLIGHT * 100.0])
		if float(c.ds_t) > 0.5 / float(tick) + 1e-6 and float(c.ds_t) / float(c.run_t) > 0.02: _fail("J141", "running with both soles on the ground %.2f s of %.1f" % [c.ds_t, c.run_t])
	if c.arm_wins.size() >= 2:
		var tr := []; var bk := []; var cr := []
		for row in c.arm_wins:
			for side in ["L", "R"]:
				tr.append(row[side].x / row.leg); bk.append(-row[side].y / row.leg); cr.append(row[side].z)
		tr.sort(); bk.sort(); cr.sort()
		var m_tr: float = tr[tr.size() / 2]; var m_bk: float = bk[bk.size() / 2]; var m_cr: float = cr[cr.size() / 2]
		var leg: float = c.arm_wins[0].leg
		txt += " walk arms (%d windows): wrist travel %.2f m, %.2f m behind the hips, against its foot %.2f" % [c.arm_wins.size(), m_tr * leg, m_bk * leg, m_cr]
		if m_tr < LD_ARM: _fail("J142", "walking, the wrists travel %.2f m fore-aft (%.2f x leg, at least %.2f)" % [m_tr * leg, m_tr, LD_ARM])
		if m_bk < LD_ARM_BACK: _fail("J142", "walking, the wrists never pass behind the hips (%.2f m behind, at least %.2f)" % [m_bk * leg, LD_ARM_BACK * leg])
		if m_cr > LD_ARM_CORR: _fail("J142", "walking, the wrist does not swing against its own foot (correlation %.2f, at most %.2f)" % [m_cr, LD_ARM_CORR])
	if float(c.start_acc) > 0.0:
		txt += " start: swing foot gains %.0f m/s2 against the hips (%.2f s)" % [c.start_acc, c.start_at]
		if float(c.start_acc) > LD_START_ACC: _fail("J145", "setting off from a stand, the foot in the air is thrown forward: its pace against her hips rises %.0f m/s2 at %.2f s (at most %.0f)" % [c.start_acc, c.start_at, LD_START_ACC])
	if float(c.gr_dec[2]) > 0.0:
		txt += " grounds from a swim at %.2f m/s (%.2f s): her eye slows %.1f m/s2;" % [c.gr_dec[2], c.gr_dec[1], c.gr_dec[0]]
		if float(c.gr_dec[0]) > LD_GROUND_DEC: _fail("J147", "grounding out of a swim at %.2f m/s (%.2f s) she is stopped dead: her eye slows %.0f m/s2 over the next %.2f s (at most %.0f)" % [c.gr_dec[2], c.gr_dec[1], c.gr_dec[0], LD_WIN, LD_GROUND_DEC])
	if float(c.ar_v[0]) > 0.0:
		txt += " arriving, ankle against the pelvis at most %.1f m/s (%.2f s);" % [c.ar_v[0], c.ar_v[1]]
		if float(c.ar_v[0]) > LD_ARRIVE_V: _fail("J148", "grounding out of a swim she takes steps at her swim's speed: an ankle moves %.1f m/s against her pelvis at %.2f s (at most %.1f)" % [c.ar_v[0], c.ar_v[1], LD_ARRIVE_V])
	if c.has("wsink") and float(c.wsink[0]) > 0.0:
		txt += " walk: pelvis falls at most %.2f m/s (%.2f s);" % [c.wsink[0], c.wsink[1]]
		if float(c.wsink[0]) > LD_WALK_SINK: _fail("J149", "walking on, her pelvis drops into the step: %.2f m/s down at %.2f s (at most %.2f)" % [c.wsink[0], c.wsink[1], LD_WALK_SINK])
	if c.has("hlag") and float(c.hlag[0]) > 0.0:
		txt += " heel behind its lean at most %.3f rad (%.2f s);" % [c.hlag[0], c.hlag[1]]
		if float(c.hlag[0]) > LD_HEEL_LAG: _fail("J150", "walking, a planted foot's heel rises late: %.3f rad behind the roll its lean asks at %.2f s (at most %.3f)" % [c.hlag[0], c.hlag[1], LD_HEEL_LAG])
	if c.has("gstep") and float(c.gstep[0]) > 0.0:
		txt += " gait phase: a contact's error taken up at most %.1f /s in its first tick (%.2f s, %.3f of a cycle);" % [c.gstep[0], c.gstep[1], c.gstep[2]]
		if float(c.gstep[0]) > LD_PHASE_TAKE: _fail("J151", "walking, the gait's phase is stepped at a contact: its error (%.3f of a cycle at %.2f s) is taken up at %.1f /s in the first tick (at most %.1f)" % [c.gstep[2], c.gstep[1], c.gstep[0], LD_PHASE_TAKE])
	for sk in ["start", "stop"]:
		var lim: float = LD_SINK_START if sk == "start" else LD_SINK_STOP
		if float(c.sink[sk][0]) > 0.0:
			txt += " %s: pelvis sinks at most %.2f m/s (%.2f s);" % [sk, c.sink[sk][0], c.sink[sk][1]]
			if float(c.sink[sk][0]) > lim: _fail("J146", "%s, her pelvis drops out from under her: %.2f m/s down at %.2f s (at most %.2f)" % ["setting off at a run from a stand" if sk == "start" else "stopping from a run", c.sink[sk][0], c.sink[sk][1], lim])
	if float(c.st_t) > 0.0:
		txt += " stand %.1f s: shoulders %.1f cm fore of the hips (worst %.1f)" % [c.st_t, float(c.st_s) / float(c.st_t) * 100.0, float(c.st_worst) * 100.0]
		if c.has("rt_pelvis") and float(c.st_t) >= LD_STAND_S:
			txt += ", off the mesh's own stance: pelvis %+.1f deg, rib cage %+.1f deg" % [float(c.rt_pelvis) / float(c.st_t), float(c.rt_spine_03) / float(c.st_t)]
			for bn in ["pelvis", "spine_03"]:
				var d: float = float(c["rt_" + bn]) / float(c.st_t)
				if absf(d) > LD_REST_TILT: _fail("J144", "standing, the %s is tipped %.1f deg %s of the attitude its mesh was modelled standing in (at most %.1f)" % ["pelvis" if bn == "pelvis" else "rib cage", absf(d), "forward" if d > 0.0 else "back", LD_REST_TILT])
	return (", land:" + txt) if txt != "" else ""

func _support_end() -> String:
	if not rec.has("sup"): return ""
	var st: Dictionary = rec.sup
	return ", support: no contact %.2f s in %d spells (longest %.2f; plan %.2f drawn %.2f), late landings %d (%.0f mm), hover %.2f s" % [st.total, st.spells, st.longest, st.plan, st.drawn, st.late_n, st.late_mm, st.hover]

## J11: one signal's reversal counter (see the header). st holds per-signal state across ticks.
func _jitter(st: Dictionary, key: String, x: Vector3, amp: float) -> void:
	var j: Dictionary = st.get(key, {})
	if j.is_empty():
		st[key] = {"x": x, "d": Vector3.ZERO, "len": 0.0, "last": 0.0, "rev": []}
		return
	var dx: Vector3 = x - j.x
	j.x = x
	var L := dx.length()
	if L < 1e-9: return
	var turned: bool = j.d != Vector3.ZERO and dx.dot(j.d) < 0.0
	j.d = dx / L
	if not turned:
		j.len += L
		return
	# a turn back: the reversal between the last two stretches counts when both were small but real (amp..JIT_BIG x amp):
	# a step, a stroke or a breath swings far more than that, a shake does not
	var big := amp * JIT_BIG
	var counts: bool = j.last >= amp and j.last <= big and j.len >= amp and j.len <= big
	j.last = j.len
	j.len = L
	if counts:
		var rv: Array = j.rev
		rv.append(t)
		while rv.size() > 0 and rv[0] < t - JIT_WIN: rv.pop_front()
		rec.worst.jitter = maxi(rec.worst.get("jitter", 0), rv.size())
		if OS.has_environment("BS_JITBY"): rec.jit_by = rec.get("jit_by", {}); rec.jit_by[key] = maxi(rec.jit_by.get(key, 0), rv.size())
		if rv.size() > JIT_MAX: _fail("J11", "%s jitters: %d reversals in %.1f s" % [key, rv.size(), JIT_WIN])

## planted fault: move every point of the pose by off (bones keep their lengths)
func _shift_pose(p: Dictionary, off: Vector3) -> void:
	for k in ["chestPos", "pelvisPos", "neckPos", "waistPos", "shoulderL", "shoulderR", "hipL", "hipR", "clavicleL", "clavicleR"]:
		if p.has(k): p[k] += off
	for k in ["headMat", "chestMat", "pelvisMat", "handLMat", "handRMat", "torchMat"]:
		if p.has(k): p[k] = Transform3D(p[k].basis, p[k].origin + off)
	for k in ["armL", "armR"]:
		for q in ["root", "mid", "eff"]: p[k][q] += off
	for k in ["legL", "legR"]:
		for q in ["root", "mid", "eff"]: p[k].ik[q] += off
		for m in ["finMat", "toeMat"]:
			if p[k].has(m): p[k][m] = Transform3D(p[k][m].basis, p[k][m].origin + off)
	p.headMotion.pos += off

# ---------------------------------------------------------------- brain cases (J9)
func _brain_setup() -> void:
	var st: Vector3 = cur.p.start
	var sc = SenseContext.new()
	sc.world = wq
	var reg := ActorRegistry.new()
	sc.registry = reg; sc.self_id = "girl"
	var swim: bool = cur.opts.brain == "swim"
	if swim:
		Worlds.box(world, st + Vector3(2.2, 0, -6), Vector3(2, 3, 2), 0)      # a rock between her and the vent
		sc.landmarks = [
			{"id": "arch", "kind": "arch", "label": "Arch", "pos": st + Vector3(-4, 1, -10), "priority": 0.8, "selfRadius": 2.0, "maxRange": 54.0},
			{"id": "vent", "kind": "vent", "label": "Vent (behind the rock)", "pos": st + Vector3(5, -1, -15), "priority": 0.8, "selfRadius": 1.0, "maxRange": 54.0}]
		reg.add("fish", "fish", 0.3, {"label": "Fish", "priority": 0.87})
		reg.add("buoy", "vessel", 0.6, {"label": "Buoy behind", "priority": 0.8, "moving": false, "pos": st + Vector3(0, 0.5, 6)})
		rec.brain_sounds = [[4.0, "impact", Vector3(3, 0, 4), 0.95], [13.0, "ping", Vector3(6, 0, -2), 0.6], [16.0, "crack", Vector3(-4, 1, 3), 0.9]]
	elif cur.opts.brain == "free":
		# (B60 breath) still things off the camera's centre, so her looks are her own (no camera intent), one sound
		sc.landmarks = []
		var i := 0
		for o in [Vector3(-1.4, 1.2, -3), Vector3(1.6, 1.0, -3.4), Vector3(-1.2, 0.5, -4), Vector3(1.5, 1.8, -4.2), Vector3(0.3, 2.4, -3)]:
			sc.landmarks.append({"id": "thing%d" % i, "kind": "console", "label": "thing %d" % i, "pos": st + o, "priority": 0.78,
				"moving": false, "selfRadius": 0.3, "maxRange": 32.0})
			i += 1
		rec.brain_sounds = [[22.0, "impact", Vector3(3, 0.5, -2), 0.9]]
	else:
		# the blockout kit's "senses" world (blockout/blockout_kit.gd): an object ahead, a creature circling, an object
		# behind her, a knock that sounds 0.5 s every 3 s; read each tick through BlockoutKit.pois
		rec.brain_sounds = []
	rec.brain = {"sc": sc, "reg": reg, "swim": swim, "free": cur.opts.brain == "free", "focus": "", "focus_t": -99.0, "left": {}, "last_new": -99.0, "last_snd": -99.0,
		"looks": 0, "sounds": 0, "prev": {}, "rates": [], "head_rate": 0.0, "gaze_yaw": 0.0, "hjerk": []}

func _brain_sense(s) -> Dictionary:
	var b: Dictionary = rec.brain
	var st: Vector3 = cur.p.start
	var reg: ActorRegistry = b.reg
	var eye: Vector3 = s.pos
	reg.begin()
	if b.swim:     # a fish circling her at 3 m, bobbing: in and out of view
		var fp := eye + Vector3(3.0 * cos(t * 0.6), 0.6 * sin(t * 0.9), 3.0 * sin(t * 0.6))
		reg.move("fish", fp, Vector3.ZERO)
		# the player UI's interact target, engaged every tick as the game does (it circles behind her in this window)
		if t >= 7.0 and t < 9.5: rig.brain.engage_objective_focus("interact", fp)
	elif b.free: pass
	else:
		var lm := []
		for q in BlockoutKit.pois(world):
			if q.kind == "sound":
				if q.alive and not b.get("snd_" + q.name, false):     # each knock as it starts
					rig.brain.register_sound_event(q.name, q.pos, 0.9, 1.8); film_snd.append([q.pos, t])
				b["snd_" + q.name] = q.alive
			else:
				var cr: bool = q.kind == "creature"
				# interact target engaged every tick: the object behind her (out of the neck's reach), then the one ahead
				if (q.name == "behind" and t >= 5.0 and t < 7.0) or (q.name == "ahead" and t >= 9.0 and t < 10.5):
					rig.brain.engage_objective_focus("interact", q.pos)
				lm.append({"id": q.name, "kind": "fauna" if cr else "console", "label": q.name, "pos": q.pos,
					"priority": 0.9 if cr else 0.78, "moving": cr, "selfRadius": 0.3, "maxRange": 32.0})
		b.sc.landmarks = lm
	reg.commit(int(rec.ticks))
	for snd in rec.brain_sounds:     # sounds placed around where she is when they ring
		if t >= snd[0] and t - 1.0 / tick < snd[0]:
			rig.brain.register_sound_event(snd[1], eye + snd[2], snd[3], 1.8); film_snd.append([eye + snd[2], t])
	return b.sc.build(s.pos, BM.fwd(s.yaw, s.pitch), [])

func _check_brain(p: Dictionary, dt: float) -> void:
	var b: Dictionary = rec.brain
	var o: Dictionary = rig.brain_out
	if o.is_empty() or not o.has("gazeDirWorld"): return
	# gaze inside the neck's reach from the chest, beyond what the look itself already asks (swimming prone the chest
	# faces the sand and the look ahead is already past the neck's pitch; the brain must not add to it)
	var cm: Basis = p.chestMat.basis
	var cf: Vector3 = -cm.z.normalized(); var cx: Vector3 = cm.x.normalized(); var cy: Vector3 = cm.y.normalized()
	var g: Vector3 = o.gazeDirWorld
	var sw = body.motor.swimmer
	var lk := BM.fwd(sw.yaw, sw.pitch)
	var gyaw := atan2(g.dot(cx), g.dot(cf)); var lyaw := atan2(lk.dot(cx), lk.dot(cf))
	var gpitch := asin(clampf(g.dot(cy), -1.0, 1.0)); var lpitch := asin(clampf(lk.dot(cy), -1.0, 1.0))
	var off_look := acos(clampf(g.dot(lk), -1.0, 1.0))
	b.gaze_yaw = maxf(b.gaze_yaw, off_look)
	if p.mode == "swim":
		# prone, the chest faces the sand: yaw / pitch in its frame are ill-conditioned round the look ahead, so the
		# brain's own turn is checked: at most BRAIN_SWIM_OFF_LOOK from where she looks (solve_head takes it from there)
		if off_look > BRAIN_SWIM_OFF_LOOK: _fail("J9 gaze", "brain gaze %.2f rad off the look" % off_look)
	else:
		var ylim := maxf(0.96 + BRAIN_GAZE_YAW_PAD, absf(lyaw) + BRAIN_GAZE_YAW_PAD)
		var plo := minf(-0.54 - BRAIN_GAZE_YAW_PAD, lpitch - BRAIN_GAZE_YAW_PAD)
		var phi := maxf(0.60 + BRAIN_GAZE_YAW_PAD, lpitch + BRAIN_GAZE_YAW_PAD)
		if absf(gyaw) > ylim: _fail("J9 gaze", "brain gaze yaw %.2f rad from the chest (neck reach %.2f, look %.2f)" % [gyaw, ylim, lyaw])
		if gpitch < plo or gpitch > phi: _fail("J9 gaze", "brain gaze pitch %.2f rad from the chest (look %.2f)" % [gpitch, lpitch])
	# head: no snaps (the head's yaw and pitch in the chest frame: the swim / walk blend pose reports no neck angles)
	var hm: Dictionary = p.headMotion
	var hf: Vector3 = (hm.fwd as Vector3).normalized()
	var hy := atan2(hf.dot(cx), hf.dot(cf))
	var hp := asin(clampf(hf.dot(cy), -1.0, 1.0))
	var pv: Dictionary = b.prev
	var hl := Vector3(hf.dot(cx), hf.dot(cy), hf.dot(cf))      # the head's forward in the chest frame
	if pv.has("ny"):
		# ROOT (B45 interact window): yaw / pitch deltas blow up where the head's forward nears the chest's up (swimming
		# prone, looking ahead), so a smooth turn read 4.7 rad/s; the rate is the angle the head swept in the chest frame
		var rate: float = (pv.hl as Vector3).angle_to(hl) / dt
		b.head_rate = maxf(b.head_rate, rate)
		if rate > BRAIN_HEAD_RATE: _fail("J9 head", "head turned %.1f rad/s against the chest" % rate)
		var w := Vector2(wrapf(hy - pv.ny, -PI, PI), hp - pv.np) / dt
		if pv.has("w"):
			var a: Vector2 = (w - pv.w) / dt
			if pv.has("a"): b.hjerk.append(((a - pv.a) / dt).length())
			pv.a = a
		pv.w = w
	pv.ny = hy; pv.np = hp; pv.hl = hl
	# focus: dwell, cooldowns, no ping-pong
	var fid = o.get("focusId")
	var fs: String = fid if fid != null else ""
	if fs != b.focus:
		if b.focus != "":
			b.left[b.focus] = t
			if t - b.focus_t < BRAIN_FLICKER and fs != "" and not o.get("focusIsSound", false): _fail("J9 focus", "%s held only %.2f s before %s took over" % [b.focus, t - b.focus_t, fs])
		b.focus_t = t
		if fs != "":
			# ping-pong: A, then another thing looked at, then A again within 4 s (turning to a sound and back is not)
			var vis_prev: String = b.get("vis_prev", "")
			if not o.get("focusIsSound", false) and vis_prev != "" and vis_prev != fs and b.left.has(fs) and t - b.left[fs] < BRAIN_PINGPONG \
					and b.left.get(vis_prev, -99.0) > b.left[fs]:
				_fail("J9 focus", "ping-pong back to %s after %.1f s" % [fs, t - b.left[fs]])
			if not o.get("focusIsSound", false): b.vis_prev = fs
			if o.get("focusIsSound", false):
				if t - b.last_snd < BRAIN_SOUND_GAP - 1e-6: _fail("J9 focus", "sound turn %.1f s after the last" % (t - b.last_snd))
				b.last_snd = t; b.sounds += 1
			else:
				if t - b.last_new < BRAIN_FOCUS_GAP: _fail("J9 focus", "new target %s %.2f s after the last" % [fs, t - b.last_new])
				b.last_new = t
				b.looks += 1
		b.focus = fs
	# breath: continuous, paced by effort
	if pv.has("bp"):
		var dph := fposmod(float(o.breathPhase) - pv.bp, 1.0)
		if dph > BRAIN_MAX_HZ * dt * 1.001: _fail("J9 breath", "breath phase jumped %.3f in a tick" % dph)
		if absf(o.breathSignal - pv.bs) / dt > BRAIN_SIG_RATE: _fail("J9 breath", "breath signal %.1f /s" % (absf(o.breathSignal - pv.bs) / dt))
		if absf(o.breathAmp - pv.ba) / dt > BRAIN_AMP_RATE: _fail("J9 breath", "breath amplitude %.2f /s" % (absf(o.breathAmp - pv.ba) / dt))
		if absf(o.breathRate - pv.br) / dt > BRAIN_RATE_RATE: _fail("J9 breath", "breath rate changing %.2f rad/s^2" % (absf(o.breathRate - pv.br) / dt))
	pv.bp = o.breathPhase; pv.bs = o.breathSignal; pv.ba = o.breathAmp; pv.br = o.breathRate
	b.rates.append([t, o.breathRate])

func _brain_end() -> String:
	var b: Dictionary = rec.brain
	if b.looks == 0: _fail("J9 focus", "she never looked at anything")
	if b.sounds == 0: _fail("J9 focus", "she never turned to a sound")
	var win := func(a: float, z: float) -> float:
		var sm := 0.0; var n := 0
		for r in b.rates:
			if r[0] >= a and r[0] < z: sm += r[1]; n += 1
		return sm / maxf(1.0, n)
	var eff_txt := ""
	if cur.opts.has("effort"):
		var e: Array = cur.opts.effort
		var rest: float = win.call(e[0][0], e[0][1]); var peak: float = win.call(e[1][0], e[1][1]); var after: float = win.call(e[2][0], e[2][1])
		eff_txt = ", breath %.2f -> %.2f -> %.2f rad/s" % [rest, peak, after]
		if peak < rest * BRAIN_EFFORT_GAIN: _fail("J9 breath", "sprint breath %.2f rad/s not above rest %.2f x %.1f" % [peak, rest, BRAIN_EFFORT_GAIN])
		if after >= peak: _fail("J9 breath", "breath did not settle after the sprint (%.2f -> %.2f)" % [peak, after])
	var hj: Array = b.hjerk.duplicate(); hj.sort()
	return "; brain: %d looks, %d sound turns, gaze off look max %.2f rad, head rate max %.2f rad/s, head ang. jerk p95 %.0f rad/s3%s" % [
		b.looks, b.sounds, b.gaze_yaw, b.head_rate, hj[int(hj.size() * 0.95)] if hj.size() > 0 else 0.0, eff_txt]

func _film_setup() -> void:
	var rock := Worlds.visual_material as StandardMaterial3D
	rock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if cur.kind == "cave" else BaseMaterial3D.TRANSPARENCY_DISABLED
	rock.albedo_color.a = 0.35 if cur.kind == "cave" else 1.0
	mq = Mannequin.new(); world.add_child(mq)
	var we := WorldEnvironment.new(); var e := Environment.new()
	var under: bool = env.level > -999.0 and cur.p.start.y < env.level - 0.5
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.25, 0.35) if under else Color(0.55, 0.75, 0.88)
	e.background_intensity = 1.2     # nits: the project uses physical light units (as tools/motion_film.gd)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.7, 0.75); e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	if under:
		e.fog_enabled = true; e.fog_light_color = Color(0.08, 0.35, 0.45); e.fog_density = 0.03
		# (motion10 r2 film; critique r1: "B90 is fog ... the wall and the hand contact do not [show]") by a rock face the
		# haze is thinned, the water's surface casts no shadow and a fill light from the open water (the sun is behind
		# the wall there: her body and the wall's face were both in its shadow, a flat silhouette on a flat face) lights
		# her and the face, its shadows marking where her hands meet the rock
		if cur.kind == "swim_wall":
			e.fog_density = FILM_WALL_FOG
			var fill := DirectionalLight3D.new(); fill.light_energy = 1.1; fill.light_intensity_lux = PI * 1.0; fill.shadow_enabled = true
			world.add_child(fill); fill.look_at_from_position(Vector3.ZERO, Vector3(0.75, -0.55, -0.35), Vector3.UP)
	we.environment = e; world.add_child(we)
	if env.level > -999.0:
		var sf := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(60, 0.04, 120); sf.mesh = sb
		var sfm := StandardMaterial3D.new(); sfm.albedo_color = Color(0.75, 0.92, 1.0, 0.45); sfm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sfm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sfm.cull_mode = BaseMaterial3D.CULL_DISABLED; sf.material_override = sfm
		sf.position = Vector3(0, env.level, -20); world.add_child(sf)
		if cur.kind == "swim_wall": sf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 35, 0); sun.light_energy = 1.4; sun.light_intensity_lux = PI * 1.2; sun.shadow_enabled = true; world.add_child(sun)
	cam = Camera3D.new(); cam.fov = 45.0; world.add_child(cam); cam.current = true
	film_case_dir = "%s/%s" % [film, cur.name.split(" ")[0] + ("_" + cur.name.split(" ")[2] if cur.name.begins_with("B12") or cur.name.begins_with("B14") else "")]
	DirAccess.make_dir_recursive_absolute(film_case_dir)
	frame_i = 0
	film_snd = []
	film_gofs = Vector3.ZERO; film_gk = 1.0; film_gsel = Vector2.ZERO; film_gdir = Vector2.ZERO
	film_above_c = Vector3.INF; film_above_h = 0.0

func _film_frame(pose: Dictionary) -> void:
	mq.apply(pose, true)
	var p: Vector3 = body.global_position
	# documentary side camera, on the open side of each world (the wall world's wall is at +x)
	var side := Vector3(-3.2, 0.9, 1.6) if cur.kind in ["wall", "ramp", "step", "stairs", "overhang", "shore"] else Vector3(3.6, 0.8, 1.2)
	if cur.kind == "cave": side = Vector3(4.5, 1.2, 0.5)
	var tgt := p + Vector3(0, 0.75, 0)
	if film_head:
		_film_head(pose)
		return
	if film_close:
		var pel: Vector3 = pose.pelvisPos
		_film_follow(pose, float(maxi(1, tick / 30)) / float(tick))
		tgt = film_track + Vector3(0, 0.08, 0)
		_film_motes(tgt)
		var cp := tgt + cam_side * (2.6 * film_back) + Vector3(0, 0.10, 0)
		if film_front: cp = tgt + (Vector3.UP.cross(cam_side) * 0.90 + cam_side * 0.44) * (2.6 * film_back) + Vector3(0, 0.10, 0)     # (posture) three-quarter front
		if film_legs:     # (swim mix) knees to toes fill the frame: centred between the knees and the feet, 1.25 m out, a little above
			# (half a leg down her body axis from the pelvis, smoothed: the camera does not ride the kick)
			var ax: Vector3 = pose.get("bodyAxisY", Vector3.UP)
			var lgc: Vector3 = pel - ax * 0.50
			var eye_p: Vector3 = body.motor.swimmer.pos     # smoothed relative to her eye, so it does not trail her travel
			film_legs_tgt = (lgc - eye_p) if frame_i == 0 else film_legs_tgt.lerp(lgc - eye_p, 0.25)
			tgt = eye_p + film_legs_tgt
			cp = tgt + cam_side * 1.3 + Vector3(0, 0.15, 0)
		cam.fov = 38.0
		if film_hands and pose.has("skel"):
			var sk0: Dictionary = pose.skel
			var hc: Vector3 = ((sk0["hand_l"] as Transform3D).origin + (sk0["hand_r"] as Transform3D).origin) * 0.5
			film_hands_c = hc if film_hands_c == Vector3.INF else film_hands_c.lerp(hc, 0.2)
			tgt = film_hands_c
			cp = tgt + (cam_side * 0.80 + Vector3.UP.cross(cam_side) * 0.35).normalized() * 0.85 + Vector3(0, 0.30, 0)
			cam.fov = 34.0
		if film_trunk != "" and pose.has("skel"):
			var sk1: Dictionary = pose.skel
			var tc: Vector3 = ((sk1["pelvis"] as Transform3D).origin + (sk1["spine_03"] as Transform3D).origin) * 0.5
			film_hands_c = tc if film_hands_c == Vector3.INF else film_hands_c.lerp(tc, 0.15)
			tgt = film_hands_c
			cp = tgt + (cam_side * 1.9 if film_trunk == "side" else Vector3(0, 2.0, 0) + Vector3.UP.cross(cam_side) * 0.15)
			cam.fov = 45.0
		if not (film_legs or film_hands or film_trunk != "" or film_above) and pose.has("skel"):
			var gd: Array = _film_guard(pose, tgt, cp)     # (motion10 r2 film) her whole body in frame, the camera clear of the level
			tgt = gd[0]; cp = gd[1]
		cam.global_position = cp     # (swim wave4: placed from the low-passed target; the old per-frame ease toward it trailed her travel and is not needed)
		cam.look_at(tgt)
		if film_above and pose.has("skel"): _film_above(pose)
		var fails0: String = "  ".join(rec.fail.map(func(f): return f.substr(0, f.find(" at t="))))
		label.text = "%s\nt = %.1f s   %s   %s" % [cur.name, t, pose.mode, "all checks holding" if fails0 == "" else "FAILING: " + fails0]
		RenderingServer.frame_post_draw.connect(_film_save.bind("%s/f%05d.png" % [film_case_dir, frame_i]), CONNECT_ONE_SHOT)
		frame_i += 1
		return
	cam.global_position = cam.global_position.lerp(p + side, 0.15) if frame_i > 0 else p + side
	cam.look_at(tgt)
	var fails: String = "  ".join(rec.fail.map(func(f): return f.substr(0, f.find(" at t="))))
	label.text = "%s\nt = %.1f s   %s   %s" % [cur.name, t, pose.mode, "all checks holding" if fails == "" else "FAILING: " + fails]
	RenderingServer.frame_post_draw.connect(_film_save.bind("%s/f%05d.png" % [film_case_dir, frame_i]), CONNECT_ONE_SHOT)
	frame_i += 1

## (swim r6) the close camera's side and target, one film frame (fdt s) on. The film runs it each frame; a stick dump
## of a pool case runs it at the film's 30 frames a second as well and records it (rec.cam), so that J71 checks the
## framing without rendering (critique r5 fault 7: "body centre stays within 60 px of its place through release and
## re-start").
func _film_follow(pose: Dictionary, fdt: float) -> void:
	# side-on to her heading, 2.3 m out, framing her from feet to head; the side follows her slowly so turns stay readable
	var pel: Vector3 = pose.pelvisPos
	var br: Vector3 = pose.get("bodyRight", Vector3.RIGHT)
	br.y = 0.0
	if br.length() < 0.1: br = Vector3.RIGHT
	br = br.normalized()
	var act_rest: bool = cur.opts.has("rest") and body.motor.act.kind == "rest" and body.motor.act.holding()
	if act_rest:     # seated / lying: out in the room in front of the seat, a little to one side (her right may be a wall)
		var st: Transform3D = body.motor.act.spec.seat
		var fr: Vector3 = -st.basis.z; fr.y = 0.0
		br = (fr.normalized() * 0.82 + st.basis.x.normalized() * 0.57).normalized()
	var fdir = cur.opts.get("film_dir", null)     # (reflex) a camera fixed in the world, set from her first frame: Vector3(forward, right, up) shares
	if fdir != null:
		if film_n == 0: cam_side = (Vector3.UP.cross(br) * fdir.x + br * fdir.y + Vector3.UP * fdir.z).normalized()
		if cur.opts.get("film_world", false): cam_side = (fdir as Vector3).normalized()     # (or a world direction)
	else:
		if cam_side == Vector3.ZERO or film_n == 0: cam_side = br
		if cam_side.dot(br) < 0.0 and not act_rest: br = -br     # (keep the same side when she reverses)
		cam_side = cam_side.slerp(br, 0.06).normalized()
	# (swim wave4; critique r3: "the camera is bolted to the pelvis") the camera followed the pelvis itself, so the
	# pelvis' heave and her speed's surge never showed (the pool's floor bobbed instead) and the heave read as a
	# head nod. Round 4 followed the pelvis' path through a 0.5 s tracker that carries velocity.
	# (swim r5) ROOT of round 4's "head and chest rock as one block, the head bobs 11 cm" (critique r4): that
	# tracker still passes 70 % of the pelvis' heave at the kick's rate (|H| = sqrt(1 + 4 r^2) / (1 + r^2), r = 2.5),
	# 58 deg late: the CAMERA heaved 6.7 cm with the hips, 130 deg off the head's own 2 cm, so on film the head
	# bobbed ~10 cm, the chest ~9 and the pelvis 8 (0.86 of its 9.6) with the least motion at the waist: the
	# critique's numbers to the cm, on a head the stick dump holds within 2 cm in the world. Round 5's film camera
	# rode the swimmer's KICK-FREE path: the motor's eye point averaged over exactly one kick period (a boxcar nulls
	# what repeats at the kick's rate: heave, surge) carried forward half a period by the mean velocity over the same
	# window, plus the pelvis' offset from the eye low-passed over 1.2 s.
	# (swim r6) ROOT of critique r5 fault 7 ("at release the body slides back about 190 px in frame and returns ...
	# at f956-f970 her legs leave the bottom of the frame"): (a) the box ran over one kick period whether she kicked
	# or not, and the idle beat it runs down to is 0.45 Hz, a 2.2 s box; (b) its carry forward was first order (the
	# mean velocity), so a slowing body was placed a T^2 / 12 behind (0.6 m at 1.5 m/s2 over 2.2 s); (c) the body's
	# offset from the eye was low-passed with no rate carried, so as she rose from the stream line to the float the
	# frame trailed 2 x 1.2 s x the offset's rate; (d) it framed the pelvis, and upright the feet hang 0.95 m under it,
	# at the frame's edge. Now one box frames the BODY'S CENTRE (midway from the crown to the feet; swim r9: her centre of mass), carried forward by
	# its mean velocity: over exactly one kick while she kicks (the motor's phase a cycle back: it nulls the kick's
	# heave and surge), FILM_BOX_MIN_S when she does not (nothing to null) or pushes off, and never longer than her
	# change of speed allows (FILM_BOX_ERR); it lengthens at FILM_BOX_GROW. (Carrying the box's acceleration as well
	# was tried: in a turn the box's lagging acceleration swings the frame along her travel, 64 px.) Land and wading
	# cases keep round 4's tracker (their films were judged on it).
	var sw_m = body.motor.swimmer
	if cur.kind == "pool" and not sw_m.shore_grounded and not sw_m.config.thalassa_exact:
		var bc := _film_centre(pose)
		if film_n == 0 or (film_hist.size() > 0 and ((film_hist[film_hist.size() - 1][0] as Vector3) - bc).length() > 3.0):
			film_hist.clear(); film_ph.clear(); film_box_t = FILM_BOX_MIN_S
			film_mv.clear(); film_cam = bc; film_cam_v = sw_m.vel; film_dk = Vector2.ZERO; film_dl = Vector2.ZERO; film_df = Vector2.ZERO
			film_off = bc - sw_m.pos; film_off_v = Vector3.ZERO; film_vff = sw_m.vel; film_vbc = sw_m.vel
			film_gap = Vector3.ZERO; film_gap_v = Vector3.ZERO
			film_idle = Vector2(1.0 if sw_m.vel.length() < FILM_IDLE_V.x and not sw_m.kick_live else 0.0, 0.0); film_iy = Vector2(bc.y - FILM_IDLE_DROP, 0.0)
			film_bk = Vector2(smoothstep(FILM_BACK_PITCH.x, FILM_BACK_PITCH.y, absf(float(sw_m.att_pitch))), 0.0)
		var bv: Vector3 = sw_m.vel if film_hist.is_empty() else (bc - (film_hist[film_hist.size() - 1][0] as Vector3)) / fdt
		film_hist.append([bc, bv]); film_ph.append(sw_m.kick_ph)
		film_mv.append(Vector2(Vector2(sw_m.vel.x, sw_m.vel.z).length(), sw_m.vel.y))
		while film_hist.size() > int(5.0 / fdt):
			film_hist.pop_front(); film_ph.pop_front(); film_mv.pop_front()
		# exactly one kick: the time back to where the motor's phase was a cycle ago (the beat wanders, a light kick is slower)
		var kp := 2.4
		var ph0: float = film_ph[film_ph.size() - 1] - 1.0
		for k in range(film_ph.size() - 1, 0, -1):
			if film_ph[k - 1] <= ph0:
				kp = (float(film_ph.size() - 1 - k) + (film_ph[k] - ph0) / maxf(1e-9, film_ph[k] - film_ph[k - 1])) * fdt
				break
		# (swim r7) let go, the box is the short one at once: the after-kick (m02 AFTER_KICK) heaves her a third as much
		# as a kick; round 6 held the kick's box through the after-kick and the frame slid 89 px ahead of her. (swim r8:
		# the box's fall from a kick's length to 0.2 s at 2 s/s was critique r7's lurch at the release; the box is only
		# the dolly's anchor now, below, held by its weakest spring once she stops kicking)
		var fT: float = lerpf(FILM_BOX_MIN_S, clampf(kp, 0.5, 2.4), smoothstep(0.03, 0.25, minf(sw_m.kick_amp, sw_m.kick_intent())))
		if sw_m.launch_t >= 0.0: fT = FILM_BOX_MIN_S     # the push-off is one stroke, no beat to null, and a 6 m/s2 start to keep up with
		# no longer than her change of speed along her travel lets it be (a turn's pull is across the picture, toward the camera)
		# (swim r7; critique r6 fault 8: "the boost-onset framing swings about 100 px") her change of speed is read between
		# her velocity now and a kick ago (the beat's surge nulls: the same phase), or, not kicking, FILM_BOX_MIN_S ago:
		# the mean over that window, half a window late. Round 6 read it between two boxes a box apart, a box and a half
		# late, so the box shortened only after the frame had slid (boost onset 77 px, the re-start 62)
		var a_w: float = clampf(kp, 0.5, 2.4) if minf(sw_m.kick_amp, sw_m.kick_intent()) > 0.25 else FILM_BOX_MIN_S
		var a_n := int(round(a_w / fdt))
		if film_hist.size() >= a_n + 4:
			var va: Vector3 = _film_box(3.0)[1]
			var vb: Vector3 = _film_box(3.0, a_n)[1]
			var vm: Vector3 = _film_box(film_box_t / fdt)[1]
			var f_at: float = absf(((va - vb) / (float(a_n) * fdt)).dot(vm.normalized())) if vm.length() > 1e-4 else 0.0
			fT = minf(fT, maxf(FILM_BOX_MIN_S, sqrt(12.0 * FILM_BOX_ERR / maxf(f_at, 1e-6))))
		film_box_t = minf(fT, film_box_t + FILM_BOX_GROW * fdt) if fT > film_box_t else maxf(fT, film_box_t - 2.0 * fdt)
		var fm := _film_box(film_box_t / fdt)
		# (swim r8) the dolly. How far she kicks, critically damped (a push-off is no kick: its turn is the body's own)
		var kw: float = 0.0 if sw_m.launch_t >= 0.0 else smoothstep(0.03, 0.25, minf(sw_m.kick_amp, sw_m.kick_intent()))
		film_dk = _cd_exact(film_dk, kw, FILM_KICK_W, fdt)
		var wk := clampf(film_dk.x, 0.0, 1.0)
		# the motor's kick-free velocity: its level speed's mean over exactly one kick, carried to now by the kick-free
		# change of speed (now against a kick ago: the surge's own part cancels), on its heading now; the vertical's too
		var v_kf: Vector3 = sw_m.vel
		var nk := kp / fdt
		if nk >= 1.0 and nk < float(film_mv.size() - 1) and kp < 2.4:
			var last := film_mv.size() - 1
			var whole := int(floor(nk))
			var fr := nk - float(whole)
			var acc := Vector2.ZERO
			var sp_lo := INF
			var sp_hi := -INF
			for j in range(last - whole + 1, last + 1):
				acc += film_mv[j]
				sp_lo = minf(sp_lo, (film_mv[j] as Vector2).x)
				sp_hi = maxf(sp_hi, (film_mv[j] as Vector2).x)
			acc += (film_mv[last - whole] as Vector2) * fr
			acc /= float(whole) + fr
			var old_sp: float = lerpf((film_mv[last - whole] as Vector2).x, (film_mv[last - whole - 1] as Vector2).x, fr)
			# (swim r9 finish) and never outside the speeds she swam over that kick. ROOT of cam_push_body_px 36 (J71
			# GATED_R9_CAMERA 25) with the other fixes: kicking out of the push-off, a kick ago lies in the push-off's one
			# stroke, and the change against it carried the mean outside the speeds she swam over the kick
			var sp_k: float = clampf(acc.x + ((film_mv[last] as Vector2).x - old_sp) * 0.5, sp_lo, sp_hi)
			# the vertical's mean carried to now the same way: its mean alone ran half a kick late, and swimming straight up
			# then down (B22) the dolly trailed her 1.0-1.2 m
			var old_vy: float = lerpf((film_mv[last - whole] as Vector2).y, (film_mv[last - whole - 1] as Vector2).y, fr)
			var vy_k: float = acc.y + ((film_mv[last] as Vector2).y - old_vy) * 0.5
			var hd := Vector3(sw_m.vel.x, 0.0, sw_m.vel.z)
			v_kf = (hd.normalized() * sp_k if hd.length() > 1e-4 else Vector3.ZERO) + Vector3(0.0, vy_k, 0.0)
		# her body's centre off the motor's point (her attitude turning, her legs' wave), critically damped: slowly while
		# she kicks (its heave nulled), quickly not
		var wo: float = lerpf(FILM_OFF_W.x, FILM_OFF_W.y, wk)
		film_off_v += (wo * wo * ((bc - sw_m.pos) - film_off) - 2.0 * wo * film_off_v) * fdt
		film_off += film_off_v * fdt
		# (swim r9 finish) the gap of her kick-free velocity over the motor's: taken as she kicks, eased out critically
		# damped (exact at any step) as she lets go
		var g_ex := exp(-FILM_GAP_W * fdt)
		var g_k: Vector3 = film_gap_v + film_gap * FILM_GAP_W
		var g_fade: Vector3 = (film_gap + g_k * fdt) * g_ex
		var gv_fade: Vector3 = (film_gap_v - g_k * (FILM_GAP_W * fdt)) * g_ex
		film_gap = g_fade.lerp(v_kf - sw_m.vel, kw)
		film_gap_v = gv_fade * (1.0 - kw)
		var vff: Vector3 = sw_m.vel + film_gap + film_off_v
		# (swim r10; critique r9 fault 7: "the kick-rate bob: 1.95 cm in cruise, 1.67 in boost and 1.49 in the second
		# cruise", asked 1 cm or less) ROOT: kicking, the offset's vertical rate was fed forward to the dolly as well as the
		# box target's height. Her body's centre rises and sinks about the motor's point with her legs' wave, by more in
		# a full kick than in the phrase's light one, and the offset's spring (3 rad/s) passed that change of a kick's
		# mean height a kick at a time, which the box target (a kick's mean, carried to now) already holds still. Kicking,
		# her height is the box target's alone (J71 cam_kbob, the critique's measure: 0.80 / 0.76 / 0.87 cm, round 9 1.95 / 1.67 / 1.56)
		vff.y -= film_off_v.y * wk
		# through a push-off the motor's point stands while she turns about her centre, then her sweep throws it: ride the
		# body's centre itself
		film_vbc += (bv - film_vbc) * (1.0 - exp(-fdt / 0.05))
		film_dl.y += (FILM_LAUNCH_W * FILM_LAUNCH_W * ((1.0 if sw_m.launch_t >= 0.0 else 0.0) - film_dl.x) - 2.0 * FILM_LAUNCH_W * film_dl.y) * fdt
		film_dl.x += film_dl.y * fdt
		# (swim r8; B91, the dive onto the sand) her feet at the floor, not kicking: the floor stops her body before the
		# motor's point (her eye: its floor contact is a prone body's clearance, 0.35 m up). Diving, it ran on at 3.3 m/s
		# for 0.33 s after her feet touched and then stopped dead, and the dolly, fed that, ran 0.39 m under her body's
		# centre and swung 0.2 m over it (r7's box camera, on the body's centre: 0.05 m). There the motor's velocity is
		# not her body's: ride the body's centre, as through a push-off (falling free, the two agree: the ride starts
		# well before her feet touch)
		var gap := INF
		if pose.has("skel"):
			for fk in ["ball_l", "ball_r"]:
				var fp: Vector3 = (pose.skel[fk] as Transform3D).origin
				var hit: Dictionary = renv.ray.call(fp + Vector3(0.0, 0.8, 0.0), fp - Vector3(0.0, 1.2, 0.0))
				if not hit.is_empty(): gap = minf(gap, fp.y - (hit.position as Vector3).y)
		var fl_goal: float = (1.0 - smoothstep(FILM_FLOOR_GAP.x, FILM_FLOOR_GAP.y, gap)) * (1.0 - kw) if is_finite(gap) else 0.0
		film_df = _cd_exact(film_df, fl_goal, FILM_FLOOR_W, fdt)
		vff = vff.lerp(film_vbc, clampf(maxf(film_dl.x, film_df.x), 0.0, 1.0))
		# (swim r10) hanging still, the idle hold on the dolly's height (FILM_IDLE_*)
		var wi_goal: float = (1.0 - kw) * (1.0 - smoothstep(FILM_IDLE_V.x, FILM_IDLE_V.y, sw_m.vel.length())) * (0.0 if sw_m.launch_t >= 0.0 or sw_m.tip_time() >= 0.0 else 1.0) * (1.0 - clampf(film_df.x, 0.0, 1.0))
		film_idle = _cd_exact(film_idle, wi_goal, FILM_IDLE_K, fdt)
		if film_idle.x < 0.01 and wi_goal <= 0.0: film_iy = Vector2(film_cam.y, film_cam_v.y)     # (out of the idle the hold rides with the dolly: it takes over from where the dolly is)
		# (it holds while she bobs about its height, FILM_IDLE_BAND.x each way, and follows her as she drifts past that:
		# rising into the float after a settle, 15 cm over 3 s, a hold at FILM_IDLE_W let her crown up to 16 px of the crop)
		var iy_e: float = absf(bc.y - FILM_IDLE_DROP - film_iy.x)
		film_iy = _cd_exact(film_iy, bc.y - FILM_IDLE_DROP, lerpf(FILM_IDLE_W, FILM_IDLE_W_FAR, smoothstep(FILM_IDLE_BAND.x, FILM_IDLE_BAND.y, iy_e)), fdt)
		var wi := clampf(film_idle.x, 0.0, 1.0)
		film_bk = _cd_exact(film_bk, smoothstep(FILM_BACK_PITCH.x, FILM_BACK_PITCH.y, absf(float(sw_m.att_pitch))), FILM_BACK_K, fdt)
		film_back = _film_scale() * (1.0 + FILM_BACK * clampf(film_bk.x, 0.0, 1.0))
		vff.y = lerpf(vff.y, film_iy.y, wi)
		var aff: Vector3 = (vff - film_vff) / fdt
		film_vff = vff
		# the box target: the box's mean place carried from its middle to now by the mean of its mean velocity and her
		# velocity now (a trapezoid: exact for a steady change of speed). (swim r9 finish: ROOT of the release's lurch,
		# cam_rel1_acc 4.5 m/s2 and her head 32 px in 0.2 s, of cam_push_body_px 30 and of 71 px at the boost onset
		# with the other fixes: round 8 carried it by the box's mean velocity alone, which places a box T long a T^2 / 12
		# off her under a steady change of speed a: braking out of a boost, 2.7 m/s2 on a 0.86 s box, the target ran
		# 17 cm ahead of her and the kicking spring hauled the dolly back.) Her vertical velocity now is the box's: the
		# kick's heave stays nulled (with the motor's own vertical the cruise bob was 2.0 cm)
		var v_now := Vector3(vff.x, (fm[1] as Vector3).y, vff.z)
		var box_tgt: Vector3 = (fm[0] as Vector3) + ((fm[1] as Vector3) + v_now) * (fm[2] * fdt * 0.25)
		box_tgt.y = lerpf(box_tgt.y, film_iy.x, wi)
		# the dolly: its own velocity fed forward, held to the box target by a critically damped spring (stiffening with
		# her kick taken up, slackened at once as she lets go: FILM_KICK_W)
		var w: float = lerpf(FILM_DOLLY_W.x, FILM_DOLLY_W.y, minf(wk, kw))
		film_cam += film_cam_v * fdt
		film_cam_v += (aff + (vff - film_cam_v) * (2.0 * w) + (box_tgt - film_cam) * (w * w)) * fdt
		film_track = film_cam
		film_track_v = film_cam_v
		# the film's own check: how far the body's centre stands from its place in the frame (the camera's target), in
		# the picture's plane, in px at the critique's scale (265 px a metre); reported at the case's end (critique r5: 60 px)
		var dv: Vector3 = bc - film_track
		var ax := _film_axis()
		film_dev.append(Vector2(t, (dv - ax * dv.dot(ax)).length() * 265.0))
		rec.cam.append([snappedf(t, 0.0001), snappedf(film_track.x, 0.0001), snappedf(film_track.y, 0.0001), snappedf(film_track.z, 0.0001),
			snappedf(ax.x, 0.0001), snappedf(ax.y, 0.0001), snappedf(ax.z, 0.0001),
			snappedf(sw_m.pos.x, 0.0001), snappedf(sw_m.pos.y, 0.0001), snappedf(sw_m.pos.z, 0.0001),
			snappedf(sw_m.vel.x, 0.0001), snappedf(sw_m.vel.y, 0.0001), snappedf(sw_m.vel.z, 0.0001),
			snappedf(sw_m.kick_ph, 0.0001), snappedf(sw_m.kick_amp, 0.0001), snappedf(sw_m.kick_intent(), 0.0001), snappedf(sw_m.launch_t, 0.0001), snappedf(film_back, 0.0001)])
	else:
		if film_n == 0: film_track = pel; film_track_v = Vector3.ZERO
		var ferr: Vector3 = pel - film_track
		if ferr.length() > 3.0: film_track = pel; film_track_v = Vector3.ZERO; ferr = Vector3.ZERO     # (a teleport between cases' parts)
		film_track_v += ferr * (fdt / (FILM_TRACK_S * FILM_TRACK_S))
		film_track += (film_track_v + ferr * (2.0 / FILM_TRACK_S)) * fdt
	film_n += 1

## (swim r8) one step of a critically damped follower [place, rate] toward a goal held over the step, exact at any
## step: the film's other springs step explicitly, which holds only while rate x step stays under about 0.6
func _cd_exact(st: Vector2, goal: float, w: float, dt: float) -> Vector2:
	var e: float = st.x - goal
	var k: float = st.y + w * e
	var ex: float = exp(-w * dt)
	return Vector2(goal + (e + k * dt) * ex, (st.y - w * k * dt) * ex)

## (swim r6) the body's centre the close camera frames (the pelvis without a skeleton). Swim r9: her centre of mass
## (critique r8 fault 7: "ride the CoM, not the crown-to-toe centre": round 6's midway from the crown to the feet swung
## with her legs, so the dolly backed away and rose as she tipped into a push-off, and bobbed with the kick's feet in
## cruise), from the skeleton by FILM_SEGMENTS
func _film_centre(pose: Dictionary) -> Vector3:
	if not pose.has("skel"): return pose.pelvisPos
	var sk: Dictionary = pose.skel
	var c := Vector3.ZERO
	var m := 0.0
	for sg in FILM_SEGMENTS:
		var a: Vector3 = (sk[STICK_BONES[sg[0]]] as Transform3D).origin
		var b: Vector3 = (sk[STICK_BONES[sg[1]]] as Transform3D).origin
		c += (a + (b - a) * (sg[3] as float)) * (sg[2] as float)
		m += sg[2] as float
	return c / m

## (swim r6) the close camera's line of sight (toward the camera), as _film_frame places it
func _film_axis() -> Vector3:
	if film_front: return (Vector3.UP.cross(cam_side) * 0.90 + cam_side * 0.44).normalized()
	return cam_side

## (swim r5) the mean of the film history's last 'n' samples (n not whole: the oldest sample is weighed by its share),
## positions and velocities: [mean pos, mean vel, samples used]
func _film_box(n: float, skip: int = 0) -> Array:
	var m := film_hist.size() - skip
	n = clampf(n, 1.0, float(m))
	var sp := Vector3.ZERO; var sv := Vector3.ZERO; var w := 0.0
	var whole := int(floor(n))
	for i in range(whole):
		sp += film_hist[m - 1 - i][0]; sv += film_hist[m - 1 - i][1]; w += 1.0
	var fr := n - float(whole)
	if fr > 1e-6 and whole < m:
		sp += (film_hist[m - 1 - whole][0] as Vector3) * fr; sv += (film_hist[m - 1 - whole][1] as Vector3) * fr; w += fr
	return [sp / w, sv / w, w - 1.0]

## (swim r5; critique r4: "the blockout pool has no texture, so speed cannot be read from the film at all") the film's
## speed and heave reference: small pale motes fixed in the WORLD on a jittered 1.5 m lattice (rows 0.75 m apart in
## height), drawn only round the close camera's target in a pool case. They stream past at her speed and hold their
## height, so surge, drift and heave read against them. Film path only: nothing in the simulation sees them.
const MOTE_STEP := Vector3(1.5, 0.75, 1.5)
const MOTE_N := Vector3i(9, 5, 9)
func _film_motes(tgt: Vector3) -> void:
	if cur.kind != "pool": return
	if film_motes == null or not is_instance_valid(film_motes):
		film_motes = MultiMeshInstance3D.new()
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		var sm := SphereMesh.new(); sm.radius = 0.016; sm.height = 0.032; sm.radial_segments = 8; sm.rings = 4
		var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(0.42, 0.72, 0.80)     # (dimmer than the body: a silhouette mask by brightness leaves them out)
		sm.material = mt; mm.mesh = sm; mm.instance_count = MOTE_N.x * MOTE_N.y * MOTE_N.z
		film_motes.multimesh = mm; film_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		film_motes.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))
		world.add_child(film_motes)
	var c := Vector3i(int(round(tgt.x / MOTE_STEP.x)), int(round(tgt.y / MOTE_STEP.y)), int(round(tgt.z / MOTE_STEP.z)))
	var k := 0
	for ix in range(MOTE_N.x):
		for iy in range(MOTE_N.y):
			for iz in range(MOTE_N.z):
				var g := Vector3i(c.x + ix - MOTE_N.x / 2, c.y + iy - MOTE_N.y / 2, c.z + iz - MOTE_N.z / 2)
				var hsh := float(posmod(g.x * 73856093 ^ g.y * 19349663 ^ g.z * 83492791, 1000)) / 1000.0
				var jit := Vector3(fposmod(hsh * 7.13, 1.0) - 0.5, 0.0, fposmod(hsh * 3.71, 1.0) - 0.5) * 0.9     # (no jitter in height: the rows are level lines)
				film_motes.multimesh.set_instance_transform(k, Transform3D(Basis(), Vector3(g) * MOTE_STEP + jit * MOTE_STEP))
				k += 1

## (motion10 r2 film) the film's ground grid: one tile FILM_GRID_TILE m square, drawn by world position (triplanar): 10 cm
## checks a few percent apart in tone, a thin line each 50 cm and a darker, wider one each metre. Films only: the
## simulation's level is the same blockout boxes, only their picture carries it.
const FILM_GRID_TILE := 1.0      # m a tile
const FILM_GRID_PX := 400        # texels a tile (4 a cm)
const FILM_WALL_FOG := 0.006     # (motion10 r2 film) the film's haze by a rock face (B90), against 0.03 in open water
func _film_grid_tex() -> ImageTexture:
	var n := FILM_GRID_PX
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var cell := n / 10
	for y in n:
		for x in n:
			var v := 1.0 if ((x / cell) + (y / cell)) % 2 == 0 else 0.86
			var dx := mini(x, n - 1 - x); var dy := mini(y, n - 1 - y)     # to the metre line (the tile's edge)
			var hx := absi(x - n / 2); var hy := absi(y - n / 2)            # to the 50 cm line
			if dx < 3 or dy < 3: v = 0.42
			elif hx < 2 or hy < 2: v = 0.62
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## (motion10 r2 film; critique r1: "the camera loses her at both landings (B38 f52-f58, B94 f58-f66) and goes inside
## geometry in B14 f228-f240", "at the top of the stairs (B37 f174-f198) the camera swings below the platform edge and
## hides her legs") the plain close and front cameras, made safe after they are placed: (1) framing, off the swim pool's
## dolly (its framing is J71's): her crown, hands, knees and feet are kept inside the picture's safe area (the caption's
## band left clear at the top) by shifting the camera with its target, eased in and taken at once when she would leave
## it, and by standing back when her body is taller or longer than the area; (2) clearance: the camera's place must not be
## in rock, and the lines from her crown, pelvis, knees and feet to it (and from the target to four points 0.3 m round
## it, so the lens is not at a face) must be open; when they are not, the nearest open view is taken, raised (up to 70
## degrees) or swung about the vertical (a swing is preferred: a raised view foreshortens the legs), its choice held
## (hysteresis) and eased in. Returns [target, camera place].
const FILM_SAFE := Vector4(0.88, 0.88, 0.74, 0.82)     # share of the half picture kept: left, right, top (the caption), bottom
const FILM_G_RATE := 7.0     # degrees a film frame the guard's view turns at most (210 deg/s; twice that while its view is shut)
const FILM_G_ELEV := [0.0, 10.0, 20.0, 30.0, 40.0, 50.0, 60.0, 70.0]
const FILM_G_YAW := [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 180.0]
func _film_guard(pose: Dictionary, tgt: Vector3, cp: Vector3) -> Array:
	var sk: Dictionary = pose.skel
	var hd: Transform3D = sk["head"]
	var crown: Vector3 = hd.origin + hd.basis.y.normalized() * 0.20
	var pts: Array = [crown]
	for b in ["pelvis", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "hand_l", "hand_r", "lowerarm_l", "lowerarm_r"]:
		pts.append((sk[b] as Transform3D).origin)
	var keys: Array = [crown, pts[1], pts[2], pts[3], pts[4] + Vector3(0, 0.03, 0), pts[5] + Vector3(0, 0.03, 0), pts[6] + Vector3(0, 0.03, 0), pts[7] + Vector3(0, 0.03, 0)]
	var framing: bool = cur.kind != "pool"
	if framing:
		var r0: Array = _film_fit(pts, tgt, cp)     # [shift, pull-back factor] the plain camera needs
		film_gk = maxf(r0[1], lerpf(film_gk, r0[1], 0.08))     # stand back at once, come in slowly
		film_gofs = film_gofs.lerp(r0[0], 0.25)
		cp = tgt + (cp - tgt) * film_gk
		tgt += film_gofs; cp += film_gofs
	# clearance
	var d0: Vector3 = cp - tgt
	var dist := d0.length()
	var dn := d0 / dist
	var cands: Array = []
	for e in FILM_G_ELEV:
		for y in FILM_G_YAW:
			var sc: float = 2.5 * e + 0.8 * absf(y) + 0.3 * (absf(e - film_gsel.x) + absf(wrapf(y - film_gsel.y, -180.0, 180.0)))
			cands.append([sc, e, y])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var sel := film_gsel
	var found := false
	for c in cands:
		if _film_clear(keys, tgt, tgt + _film_turn_dir(dn, c[1], c[2]) * dist):
			sel = Vector2(c[1], c[2]); found = true
			break
	if found: film_gsel = sel
	# ease toward the choice, faster if the eased view itself is shut, at most FILM_G_RATE degrees a frame (a swing is
	# a walk round her, not a cut); a long swing goes the way round whose views are open
	var dy := wrapf(film_gsel.y - film_gdir.y, -180.0, 180.0)
	if absf(dy) > 30.0:
		var alt := dy - signf(dy) * 360.0
		var open_a := true; var open_b := true
		for fr in [0.25, 0.5, 0.75]:
			open_a = open_a and _film_clear(keys, tgt, tgt + _film_turn_dir(dn, film_gsel.x, film_gdir.y + dy * fr) * dist)
			open_b = open_b and _film_clear(keys, tgt, tgt + _film_turn_dir(dn, film_gsel.x, film_gdir.y + alt * fr) * dist)
		if open_b and not open_a: dy = alt
	var shut := not _film_clear(keys, tgt, tgt + _film_turn_dir(dn, film_gdir.x, film_gdir.y) * dist)
	var ez := 0.6 if shut else 0.25
	var rate: float = FILM_G_RATE * (2.0 if shut else 1.0)
	film_gdir = Vector2(film_gdir.x + clampf((film_gsel.x - film_gdir.x) * ez, -rate, rate), wrapf(film_gdir.y + clampf(dy * ez, -rate, rate), -180.0, 180.0))
	cp = tgt + _film_turn_dir(dn, film_gdir.x, film_gdir.y) * dist
	if framing:     # the view turned: hold the frame once more, hard (no ease)
		var r1: Array = _film_fit(pts, tgt, cp)
		if r1[1] > 1.0: cp = tgt + (cp - tgt) * r1[1]
		tgt += r1[0]; cp += r1[0]
	return [tgt, cp]

## (motion10 r2 film) the camera's line of sight 'dn' (target to camera) swung 'yaw' degrees about the vertical and
## raised 'elev' degrees (to 80 at most)
func _film_turn_dir(dn: Vector3, elev: float, yaw: float) -> Vector3:
	var d := dn.rotated(Vector3.UP, deg_to_rad(yaw))
	var h := Vector3(d.x, 0.0, d.z)
	var a := minf(asin(clampf(d.y, -1.0, 1.0)) + deg_to_rad(elev), deg_to_rad(80.0))
	if h.length() < 1e-4: return d
	return h.normalized() * cos(a) + Vector3.UP * sin(a)

## (motion10 r2 film) the camera at 'c' is out of rock and sees each key point, and the lens has 0.3 m round it
func _film_clear(keys: Array, tgt: Vector3, c: Vector3) -> bool:
	if renv.point_solid.call(c): return false
	for k in keys:
		if not (renv.ray.call(k, c) as Dictionary).is_empty():
			return false
	var f := (tgt - c).normalized()
	var r := f.cross(Vector3.UP)
	if r.length() < 1e-3: r = Vector3.RIGHT
	r = r.normalized()
	var u := r.cross(f)
	for o in [r, -r, u, -u]:
		if not (renv.ray.call(tgt, c + o * 0.3) as Dictionary).is_empty(): return false
	return true

## (motion10 r2 film) how the camera (cp looking at tgt, the picture 16:9 at cam.fov) must move to hold the points in
## FILM_SAFE: [a world shift for the camera and its target, a factor on its distance (1 = none)]
func _film_fit(pts: Array, tgt: Vector3, cp: Vector3) -> Array:
	var f := (tgt - cp).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f)
	var tv := tan(deg_to_rad(cam.fov * 0.5))
	var th := tv * 1280.0 / 720.0
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for p in pts:
		var q: Vector3 = p - cp
		var dz := maxf(q.dot(f), 0.2)
		var x := q.dot(r) / dz; var y := q.dot(u) / dz
		lo = Vector2(minf(lo.x, x), minf(lo.y, y)); hi = Vector2(maxf(hi.x, x), maxf(hi.y, y))
	var D := (tgt - cp).length()
	var k := maxf(1.0, maxf((hi.x - lo.x) / (th * (FILM_SAFE.x + FILM_SAFE.y)), (hi.y - lo.y) / (tv * (FILM_SAFE.z + FILM_SAFE.w))) * 1.04)
	# the shift at the target's depth, once stood back by k (her extent in the picture shrinks by k about the target)
	lo /= k; hi /= k
	var sx := 0.0; var sy := 0.0
	if hi.x > th * FILM_SAFE.y: sx = hi.x - th * FILM_SAFE.y
	elif lo.x < -th * FILM_SAFE.x: sx = lo.x + th * FILM_SAFE.x
	if hi.y > tv * FILM_SAFE.z: sy = hi.y - tv * FILM_SAFE.z
	elif lo.y < -tv * FILM_SAFE.w: sy = lo.y + tv * FILM_SAFE.w
	return [(r * sx + u * sy) * D * k, k]

## (motion10 r2 film; critique r1: "B21 is shot from behind and above; the turn is strongly foreshortened") --above: her
## whole body from straight above, the picture's top fixed to world -z so each turn reads against the pool floor's grid
## and the motes, centred on her body's centre (eased) at a height that holds her whole length with a margin (it rises
## at once and comes down slowly)
func _film_above(pose: Dictionary) -> void:
	var sk: Dictionary = pose.skel
	var c := _film_centre(pose)
	film_above_c = c if film_above_c == Vector3.INF else film_above_c.lerp(c, 0.3)
	var ext := 0.0
	for b in ["head", "ball_l", "ball_r", "hand_l", "hand_r", "foot_l", "foot_r"]:
		var q: Vector3 = (sk[b] as Transform3D).origin - film_above_c
		ext = maxf(ext, Vector2(q.x, q.z).length())
	cam.fov = 45.0
	var need := (ext + 0.2) / (tan(deg_to_rad(cam.fov * 0.5)) * 0.85) + 0.3
	need = maxf(need, 2.2)
	film_above_h = need if need > film_above_h else lerpf(film_above_h, need, 0.03)
	cam.global_transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), film_above_c + Vector3(0, film_above_h, 0))

func _film_head(pose: Dictionary) -> void:
	# (head upgrade: tighter) near front of her face, 0.8 m out, the face filling the frame so the eyes, lids and jaw
	# read; follows her heading slowly
	var head: Vector3 = pose.headMat.origin
	var fw: Vector3 = -pose.chestBasis.z if pose.has("chestBasis") else Vector3.FORWARD
	if pose.has("bodyRight"):
		var br: Vector3 = pose.bodyRight
		fw = Vector3.UP.cross(br)
	fw.y = 0.0
	if fw.length() < 0.1: fw = Vector3.FORWARD
	fw = fw.normalized()
	if cam_side == Vector3.ZERO or frame_i == 0: cam_side = fw
	cam_side = cam_side.slerp(fw, 0.04).normalized()
	var sv := cam_side.cross(Vector3.UP).normalized()
	var tgt := head + (pose.headMat.basis.y as Vector3).normalized() * 0.06 + Vector3(0, -0.03, 0)
	var cp := tgt + (cam_side * 1.6 + sv * 0.55).normalized() * 0.78 + Vector3(0, 0.06, 0)
	cam.fov = 30.0
	cam.global_position = cam.global_position.lerp(cp, 0.3) if frame_i > 0 else cp
	cam.look_at(tgt)
	if film_fill == null or not is_instance_valid(film_fill):     # a soft fill from the camera's side: the face is not in shade
		film_fill = DirectionalLight3D.new(); film_fill.light_energy = 0.7; film_fill.light_intensity_lux = PI * 0.6; world.add_child(film_fill)
	film_fill.global_transform = Transform3D(cam.global_transform.basis.rotated(Vector3.UP, 0.4), cam.global_position)
	# marks: gaze ray (yellow), the circling fish (orange), sounds (red, 1 s)
	if film_marks == null or not is_instance_valid(film_marks):
		film_marks = MeshInstance3D.new()
		film_marks.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		film_marks.material_override = m
		world.add_child(film_marks)
	var im: ImmediateMesh = film_marks.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var o: Dictionary = rig.brain_out
	if o.has("gazeDirWorld"):
		im.surface_set_color(Color(1, 0.9, 0.2))
		var eye: Vector3 = head + (pose.headMat.basis.y as Vector3).normalized() * 0.1
		var gd: Vector3 = (o.gazeDirWorld as Vector3).normalized()
		for q in [Vector3.ZERO, Vector3(0.002, 0, 0), Vector3(0, 0.002, 0)]:
			im.surface_add_vertex(eye + q + gd * 0.25)
			im.surface_add_vertex(eye + q + gd * 1.6)
	if pose.has("skel") and pose.skel.has("eye_l"):     # (head upgrade) where each eye looks (cyan): the eyes lead
		im.surface_set_color(Color(0.3, 0.95, 1.0))
		for sd in ["eye_l", "eye_r"]:
			var ex: Transform3D = pose.skel[sd]
			im.surface_add_vertex(ex.origin - ex.basis.z.normalized() * 0.03)
			im.surface_add_vertex(ex.origin - ex.basis.z.normalized() * 0.6)
	var marks := []
	if rec.has("brain") and rec.brain.swim:
		marks.append([head + Vector3(3.0 * cos(t * 0.6), 0.6 * sin(t * 0.9), 3.0 * sin(t * 0.6)) - Vector3(0, 0, 0), Color(1, 0.55, 0.1), 0.18])
	for sd in film_snd:
		if t - sd[1] < 1.0: marks.append([sd[0], Color(1, 0.15, 0.15), 0.12 + 0.25 * (t - sd[1])])
	for mk in marks:
		var c: Vector3 = mk[0]
		var r: float = mk[2]
		im.surface_set_color(mk[1])
		for k in 24:
			var a0 := TAU * k / 24.0
			var a1 := TAU * (k + 1) / 24.0
			for ax in [[Vector3.RIGHT, Vector3.UP], [Vector3.RIGHT, Vector3.BACK], [Vector3.UP, Vector3.BACK]]:
				im.surface_add_vertex(c + (ax[0] * cos(a0) + ax[1] * sin(a0)) * r)
				im.surface_add_vertex(c + (ax[0] * cos(a1) + ax[1] * sin(a1)) * r)
	im.surface_end()
	var fid = o.get("focusId")
	var bs: float = o.get("breathSignal", 0.0)
	var bar := "#".repeat(int(round((bs * 0.5 + 0.5) * 12.0)))
	var fails0: String = "  ".join(rec.fail.map(func(f): return f.substr(0, f.find(" at t="))))
	var hdg: Dictionary = rig.head_dbg
	var eye_txt := ""
	if not hdg.is_empty():
		eye_txt = "   eyes %+.0f / %+.0f deg  lids %s  jaw %.0f deg" % [rad_to_deg((hdg.eye_l.x + hdg.eye_r.x) * 0.5), rad_to_deg((hdg.eye_l.y + hdg.eye_r.y) * 0.5),
			"BLINK" if hdg.closure > 0.05 else "open", rad_to_deg(hdg.jaw)]
	label.text = "%s\nt = %.1f s   looking at: %s   breath %s%s\n%s" % [cur.name, t, fid if fid != null else "-", bar, eye_txt, "all checks holding" if fails0 == "" else "FAILING: " + fails0]
	RenderingServer.frame_post_draw.connect(_film_save.bind("%s/f%05d.png" % [film_case_dir, frame_i]), CONNECT_ONE_SHOT)
	frame_i += 1

func _film_save(path: String) -> void:
	root.get_texture().get_image().save_png(path)

## (Route A lever 2) the turnaround: her pose at t = film_turn, eight cameras round her body's centre in a void
var turn_c := Vector3.ZERO
var turn_fill: DirectionalLight3D = null
var turn_b := Basis()
func _turn_start(pose: Dictionary) -> void:
	mq.apply(pose, true)
	var pb: Basis = (pose.pelvisMat as Transform3D).basis.orthonormalized()
	var fw := -pb.z; fw.y = 0.0
	if fw.length() < 0.1: fw = Vector3.FORWARD
	fw = fw.normalized()
	turn_b = Basis(fw.cross(Vector3.UP).normalized(), Vector3.UP, -fw)     # x her right, z her back
	var lo := INF; var hi := -INF
	for k2 in pose.skel:
		if pose.skel[k2] is Transform3D:
			lo = minf(lo, (pose.skel[k2] as Transform3D).origin.y); hi = maxf(hi, (pose.skel[k2] as Transform3D).origin.y)
	turn_c = (pose.skel["pelvis"] as Transform3D).origin
	turn_c.y = 0.5 * (lo + hi)
	var stack: Array = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == mq: continue
		if n is GeometryInstance3D: (n as GeometryInstance3D).visible = false
		stack.append_array(n.get_children())
	turn_fill = DirectionalLight3D.new(); turn_fill.light_energy = 0.7; turn_fill.light_intensity_lux = PI * 1.2; world.add_child(turn_fill)     # a soft key from the camera, so no view is all shade
	root.size = Vector2i(900, 1200)     # portrait, a standing figure
	turn_k = 0
	turn_busy = false

func _turn_step() -> void:
	if turn_busy: return
	var v: Array = TURN_VIEWS[turn_k]
	var sh: Vector3 = v[1]
	var d: Vector3 = (turn_b.x * sh.x + Vector3.UP * sh.y - turn_b.z * sh.z).normalized()
	cam.fov = 38.0
	cam.global_position = turn_c + d * 2.4
	cam.look_at(turn_c, Vector3.UP if absf(d.y) < 0.9 else -turn_b.z)
	turn_fill.global_transform = cam.global_transform
	label.text = "%s   turnaround %s   t = %.1f s" % [cur.name, v[0], t]
	turn_busy = true
	await RenderingServer.frame_post_draw     # the camera's first frame may still carry the last view (TAA): shoot the second
	await RenderingServer.frame_post_draw
	_film_save("%s/turn_%s.png" % [film_case_dir, v[0]])
	turn_k += 1
	turn_busy = false
	if turn_k >= TURN_VIEWS.size(): cur.dur = minf(cur.dur, t + 0.05)

# ---------------------------------------------------------------- breath master clock (J13)
func _in_win(w) -> bool:
	return w is Array and w.size() == 2 and t >= float(w[0]) and t < float(w[1])

func _check_breath(p: Dictionary, dt: float) -> void:
	var o: Dictionary = rig.brain_out
	if not o.has("breathCycle") or dt <= 0.0: return
	if not rec.has("br"):
		rec.br = {"rest": 0.0, "exert": 0.0, "lock_arm": 0.0, "lock_kick": 0.0, "land": 0.0, "land_n": 0, "glances": 0, "on_breath": 0,
			"bt_rate": 0.0, "arm_rate": 0.0, "focus": null, "exhales": 0, "uw": 0}
	var br: Dictionary = rec.br
	var bt := float(o.breathCycle) + float(o.breathPhase)
	if br.has("bt"):
		var d := (bt - float(br.bt)) / dt
		br.bt_rate = maxf(br.bt_rate, d)
		if d < -1e-9: _fail("J13 breath", "breath clock ran backwards %.3f cycles" % (bt - float(br.bt)))
		elif d > BRAIN_MAX_HZ * 1.001: _fail("J13 breath", "breath clock jumped %.3f cycles in a tick (%.2f Hz)" % [bt - float(br.bt), d])
		for k in [["arm", rig.arm_phase], ["kick", rig.kick_phase]]:
			var dp: float = (float(k[1]) - float(br[k[0]])) / dt
			br.arm_rate = maxf(br.arm_rate, dp)
			if dp < -1e-9 or dp > BR_PHASE_MAX: _fail("J13 phase", "%s phase rate %.2f rad/s" % [k[0], dp])
	br.bt = bt; br.arm = rig.arm_phase; br.kick = rig.kick_phase
	br.exhales = int(o.get("exhaleCount", 0)); br.uw = rig.underwater_exhales
	# the skeleton's breathing bones pass J11 like the joints
	if p.has("skel"):
		var sk: Dictionary = p.skel
		var sc: Vector3 = sk.get("breath_scale", {}).get("spine_03", Vector3.ONE)
		_jitter(prev.jit, "skel sternum", (sk.spine_03 as Transform3D) * (Vector3(0, 0.032, -0.080) * sc), JIT_AMP)
		_jitter(prev.jit, "skel shoulderL", (sk.upperarm_l as Transform3D).origin, JIT_AMP)
		_jitter(prev.jit, "skel shoulderR", (sk.upperarm_r as Transform3D).origin, JIT_AMP)
		_jitter(prev.jit, "skel head facing", (sk.head as Transform3D).basis.z.normalized(), JIT_AMP_DIR)
	var spec: Dictionary = cur.opts.get("breath", {})
	if spec.is_empty(): return
	var mm: float = (rig.breath_dbg.get("sternum", Vector3.ZERO) as Vector3).length() * 1000.0
	if _in_win(spec.get("rest")) and rig.moments.kind == "":      # (a small moment bends her back, a sigh is no resting breath)
		br.rest = maxf(br.rest, mm)
		if p.has("skel"):
			var s3: Transform3D = p.skel.spine_03
			var s1: Transform3D = p.skel.spine_01
			var fl := rad_to_deg(s3.basis.y.normalized().angle_to(s1.basis.y.normalized()))
			br.flex_lo = minf(float(br.get("flex_lo", INF)), fl); br.flex_hi = maxf(float(br.get("flex_hi", -INF)), fl)
	if _in_win(spec.get("exert")): br.exert = maxf(br.exert, mm)
	if _in_win(spec.get("exert_jets")) and body.motor.swimmer.jets: br.exert_jets = maxf(float(br.get("exert_jets", 0.0)), mm)
	for w in spec.get("lock", []):
		if _in_win(w):
			br.lock_arm = maxf(br.lock_arm, absf(rig.breath_lock.arm.err))
			br.lock_kick = maxf(br.lock_kick, absf(rig.breath_lock.kick.err))
	var lw: Array = spec.get("land_lock", [])
	for i in lw.size():
		if _in_win(lw[i]) and rig._br_cad > 0.0 and int(o.get("breathLockN", 0)) > 0:
			# over the window: mean step cadence against the mean breath (a step interval is noisy, the lock is not)
			var acc: Array = br.get("land_acc", [])
			while acc.size() <= i: acc.append([0.0, 0.0, 0, {}])
			acc[i][0] += rig._br_cad; acc[i][1] += float(o.breathRate) / TAU
			# (the N held over most of the window, not the last tick's: a lock that moved 8 -> 7 on the window's last
			# tick was judged 0.83 off 7 while it ran 0.17 off 8)
			var nc: Dictionary = acc[i][3]
			nc[int(o.breathLockN)] = int(nc.get(int(o.breathLockN), 0)) + 1
			var best := 0
			for nn in nc:
				if best == 0 or int(nc[nn]) > int(nc[best]): best = nn
			acc[i][2] = best
			br.land_acc = acc
	if spec.get("glance", false):
		var fid = o.get("focusId")
		# looks nobody asked for (not the camera's intent, not a sound): they wait for the breath to turn
		var sk: String = o.get("focusStartKind", "")
		if fid != null and fid != br.focus and not o.get("focusIsSound", false):
			br.all_looks = int(br.get("all_looks", 0)) + 1
			if sk == "breath" or sk == "waited":
				br.glances += 1
				var ph := float(o.breathPhase)
				if (ph > 0.33 and ph < 0.47) or ph > 0.94 or ph < 0.05: br.on_breath += 1
		br.focus = fid

func _breath_end() -> String:
	if not rec.has("br"): return ""
	var br: Dictionary = rec.br
	var txt := "; breath clock max %.2f Hz, %d exhales (%d under water)" % [br.bt_rate, br.exhales, br.uw]
	var spec: Dictionary = cur.opts.get("breath", {})
	if spec.is_empty(): return txt
	if spec.has("rest"):
		txt += ", sternum rest %.1f mm" % br.rest
		if br.rest < BR_REST_MM.x or br.rest > BR_REST_MM.y: _fail("J13 depth", "resting breath moves the sternum %.1f mm (%.1f..%.1f)" % [br.rest, BR_REST_MM.x, BR_REST_MM.y])
		if br.has("flex_hi"):
			var fr: float = float(br.flex_hi) - float(br.flex_lo)
			txt += ", rib cage flex %.1f deg" % fr
			if fr < BR_FLEX_DEG.x or fr > BR_FLEX_DEG.y: _fail("J13 flex", "resting breath bends the rib cage %.1f deg against the lumbar (%.1f..%.1f: not a plank)" % [fr, BR_FLEX_DEG.x, BR_FLEX_DEG.y])
	if spec.has("exert"):
		txt += ", sternum exertion %.1f mm" % br.exert
		if br.exert < BR_EXERT_MM.x or br.exert > BR_EXERT_MM.y: _fail("J13 depth", "breath after effort moves the sternum %.1f mm (%.1f..%.1f)" % [br.exert, BR_EXERT_MM.x, BR_EXERT_MM.y])
		if spec.has("rest") and br.exert < br.rest * BR_EXERT_GAIN: _fail("J13 depth", "effort breath %.1f mm not %.1fx the resting %.1f" % [br.exert, BR_EXERT_GAIN, br.rest])
	if br.has("exert_jets"):
		txt += ", behind the jets %.1f mm" % br.exert_jets
		if br.exert_jets < BR_EXERT_MM.x or br.exert_jets > BR_EXERT_MM.y: _fail("J13 depth", "breath behind the jets moves the sternum %.1f mm (%.1f..%.1f)" % [br.exert_jets, BR_EXERT_MM.x, BR_EXERT_MM.y])
	if spec.has("lock"):
		txt += ", lock err arm %.3f kick %.3f turns" % [br.lock_arm, br.lock_kick]
		if br.lock_arm > BR_LOCK_ERR or br.lock_kick > BR_LOCK_ERR: _fail("J13 lock", "stroke %.3f turns off the breath / kick %.3f off the stroke (max %.2f)" % [br.lock_arm, br.lock_kick, BR_LOCK_ERR])
	if spec.has("land_lock"):
		for a in br.get("land_acc", []):
			var off := absf(float(a[0]) / maxf(1e-6, float(a[1])) - float(a[2]))
			if off >= br.land: br.land = off; br.land_n = int(a[2])
			txt += ", steps/breath %.2f (N=%d)" % [float(a[0]) / maxf(1e-6, float(a[1])), int(a[2])]
		if br.land > BR_LAND_RATIO or br.land_n == 0: _fail("J13 lock", "breath %.2f off a whole fraction (N=%d) of the step cadence" % [br.land, br.land_n])
	if spec.get("glance", false):
		txt += ", free looks on the breath %d/%d (%d looks in all)" % [br.on_breath, br.glances, br.get("all_looks", 0)]
		if br.glances == 0 or float(br.on_breath) < BR_GLANCE_SHARE * br.glances: _fail("J13 glance", "only %d of %d new looks began as the breath turned" % [br.on_breath, br.glances])
	return txt

# ---------------------------------------------------------------- swim wave (J20)
const WAVE_CHAIN := ["chest", "waist", "pelvis", "knee", "ankle", "toe"]
func _check_wave(p: Dictionary, dt: float) -> void:
	var spec: Array = cur.opts.get("wave", [])
	if spec.is_empty() or dt <= 0.0 or p.mode != "swim" or not p.has("bodyBack"): return
	for w in spec:
		if t < float(w.t[0]) or t >= float(w.t[1]): continue
		if not rec.has("wave"): rec.wave = {}
		if not rec.wave.has(w.name):
			rec.wave[w.name] = {"kind": w.kind, "phi": [], "y": {}, "hip": Vector2(INF, -INF), "knee": Vector2(INF, -INF), "pelv": Vector2(INF, -INF),
				"shin": 0.0, "shin_run": 0, "shin_worst": 0, "pitch": 0.0, "spd": 0.0, "n": 0, "phi0": rig.kick_phase, "t0": t, "phi1": rig.kick_phase, "t1": t,
				"kc0": body.motor.swimmer.kick_ph, "kc1": body.motor.swimmer.kick_ph}
		var st: Dictionary = rec.wave[w.name]
		var sw = body.motor.swimmer
		var back: Vector3 = p.bodyBack
		var axis: Vector3 = p.bodyAxisY
		# (swim calib) a free body's recoil tips the body's frame with the kick: the wave is measured in her mean frame
		if rig.swim_back0 != Vector3.ZERO: back = rig.swim_back0; axis = rig.swim_axis0
		var neck: Vector3 = sw.get_camera_transform(rig_t, false).pos     # the camera: the steady point the rig hangs her from
		neck.y -= sw.get_kick_bob()     # (swim calib) less the view's own bob, which the body no longer rides
		var pts := {"head": p.headMat.origin - neck, "neck": p.neckPos - neck, "chest": p.chestPos - neck, "waist": p.waistPos - neck, "pelvis": p.pelvisPos - neck}
		for sd in ["L", "R"]:
			var lg: Dictionary = p["leg" + sd].ik
			pts["knee" + sd] = lg.mid - neck
			pts["ankle" + sd] = lg.eff - neck
			pts["toe" + sd] = (p["leg" + sd].finMat as Transform3D) * Vector3(0, SOLE_TOE, -0.046) - neck
			var th: Vector3 = lg.mid - lg.root
			var hipf := rad_to_deg(atan2(-th.dot(back), -th.dot(axis)))     # thigh from the body axis, + toward the belly (flexion)
			st.hip = Vector2(minf(st.hip.x, hipf), maxf(st.hip.y, hipf))
			var kf := _flex(lg.root, lg.mid, lg.eff)
			st.knee = Vector2(minf(st.knee.x, kf), maxf(st.knee.y, kf))
			# hanging shin: the shin's angle from straight behind her travel
			if sw.vel.length() > 0.8:
				var sh: Vector3 = (lg.eff - lg.mid).normalized()
				var ang := rad_to_deg(acos(clampf(sh.dot(-sw.vel.normalized()), -1.0, 1.0)))
				st.shin = maxf(st.shin, ang)
				var key: String = "run" + sd
				st[key] = (int(st.get(key, 0)) + 1) if ang > WAVE_SHIN_MAX else 0
				st.shin_worst = maxi(st.shin_worst, int(st[key]))
		if not st.has("ps_k"): st.ps_k = []; st.ps_w = []; st.ps_h = []
		st.ps = float(st.get("ps", 0.0)) + rig.ps_w; st.ps_w.append(rig.ps_w); st.ps_k.append(Vector2(_flex(p.legL.ik.root, p.legL.ik.mid, p.legL.ik.eff), _flex(p.legR.ik.root, p.legR.ik.mid, p.legR.ik.eff)))
		st.ps_h.append((((p.armL.eff as Vector3) - p.armL.root) + ((p.armR.eff as Vector3) - p.armR.root)).dot(axis) * 0.5)
		var pv: Vector3 = p.pelvisPos - p.waistPos
		var ptilt := rad_to_deg(atan2(-pv.dot(back), -pv.dot(axis)))
		st.pelv = Vector2(minf(st.pelv.x, ptilt), maxf(st.pelv.y, ptilt))
		# (swim calib) the trunk's bend: the pelvis segment against the chest segment (a free body's recoil tips a rigid
		# trunk too, so a plank is told by its not bending, not by its standing still)
		var cv: Vector3 = p.waistPos - p.chestPos
		var bend := ptilt - rad_to_deg(atan2(-cv.dot(back), -cv.dot(axis)))
		var bd: Vector2 = st.get("bend", Vector2(INF, -INF))
		st.bend = Vector2(minf(bd.x, bend), maxf(bd.y, bend))
		for k in pts:
			if not st.y.has(k): st.y[k] = []
			st.y[k].append((pts[k] as Vector3).dot(back))
		# (swim abzu) travelling, the wave is the motor's packet: fitted against its own phase (TAU a wave), and only
		# while it runs (through the glide nothing moves and there is no phase)
		var trav: bool = rig.swim_dol > 0.5
		var live: bool = not trav or is_finite(rig.swim_wave_phi)
		st.phi.append((rig.swim_wave_phi if live else 0.0) if trav else rig.kick_phase)
		if not st.has("live"): st.live = []
		st.live.append(live)
		_mix_sample(st, p, dt)     # (swim mix)
		if OS.has_environment("BS_WAVE_DUMP"):     # side-view stick figure in the travel frame (x along travel, y world up), for plots
			var fw: Vector3 = Vector3(sw.vel.x, 0, sw.vel.z).normalized()
			var row := [t, rig.kick_phase]
			for q in [p.headMat.origin, p.neckPos, p.chestPos, p.waistPos, p.pelvisPos, p.legL.ik.root, p.legL.ik.mid, p.legL.ik.eff, (p.legL.finMat as Transform3D) * Vector3(0, SOLE_TOE, -0.046),
					p.legR.ik.root, p.legR.ik.mid, p.legR.ik.eff, (p.legR.finMat as Transform3D) * Vector3(0, SOLE_TOE, -0.046), p.armL.root, p.armL.mid, p.armL.eff, p.armR.root, p.armR.mid, p.armR.eff]:
				row.append(snappedf((q - neck).dot(fw), 0.0001)); row.append(snappedf(q.y - neck.y, 0.0001))
			if not rec.has("dump"): rec.dump = []
			rec.dump.append(row)
		st.phi1 = rig.kick_phase; st.t1 = t; st.kc1 = body.motor.swimmer.kick_ph
		var vp := asin(clampf(sw.vel.y / maxf(0.05, sw.vel.length()), -1.0, 1.0))
		st.pitch += rad_to_deg(rig.body_pitch - vp); st.spd += sw.vel.length(); st.n += 1

## least squares y = m + a sin(phi) + b cos(phi): returns [amplitude, lag] with y = m + A sin(phi - lag)
func _wave_fit(phi: Array, y: Array) -> Vector2:
	var n := phi.size()
	if n < 8: return Vector2.ZERO
	var m := 0.0
	for v in y: m += v
	m /= n
	var ss := 0.0; var cc := 0.0; var sc := 0.0; var ys := 0.0; var yc := 0.0; var sm := 0.0; var cm := 0.0
	for i in n:
		sm += sin(phi[i]); cm += cos(phi[i])
	sm /= n; cm /= n
	for i in n:
		var s_ := sin(phi[i]) - sm; var c_ := cos(phi[i]) - cm; var v: float = y[i] - m
		ss += s_ * s_; cc += c_ * c_; sc += s_ * c_; ys += v * s_; yc += v * c_
	var det := ss * cc - sc * sc
	if absf(det) < 1e-9: return Vector2.ZERO
	var a := (ys * cc - yc * sc) / det
	var b := (yc * ss - ys * sc) / det
	return Vector2(sqrt(a * a + b * b), atan2(-b, a))

# ---------------------------------------------------------------- swim mix (J60..J64) BEGIN
## per tick in a wave window: each leg's phase, ankle and toe angles, knee bend, the flutter share and the scissor
func _mix_sample(st: Dictionary, p: Dictionary, dt: float) -> void:
	if not st.has("phiL"):
		st.phiL = []; st.phiR = []; st.mx = {"flut": [], "fv": [], "acc": 0.0, "rate": 0.0, "kick": -INF, "sep": Vector2(INF, -INF), "scis": []}
	var lv: bool = st.live[-1]
	st.phiL.append(rig.swim_leg_ph[-1.0] if lv else 0.0); st.phiR.append(rig.swim_leg_ph[1.0] if lv else 0.0)
	var mx: Dictionary = st.mx
	var back: Vector3 = p.bodyBack
	for sd in ["L", "R"]:
		var lg: Dictionary = p["leg" + sd]
		var shin: Vector3 = (lg.ik.eff - lg.ik.mid).normalized()
		var fin: Transform3D = lg.finMat
		var fy: Vector3 = fin.basis.y.normalized()
		var plant := 90.0 - rad_to_deg(acos(clampf(shin.dot(fy), -1.0, 1.0)))     # 0 foot square to the shin, 90 in line (pointed)
		var kf := _flex(lg.ik.root, lg.ik.mid, lg.ik.eff)
		var toe := 0.0
		if lg.has("toeMat"):
			var ty: Vector3 = (lg.toeMat as Transform3D).basis.y.normalized()
			toe = rad_to_deg(atan2(ty.dot(fin.basis.z.normalized()), ty.dot(fy)))     # + toes bent up (toward the instep)
		for kv in [["plant", plant], ["kflex", kf], ["toe", toe]]:
			var key: String = kv[0] + sd
			if not mx.has(key): mx[key] = []
			mx[key].append(kv[1])
	# the flutter share: its rate and the change in its rate (J60)
	var f: float = rig.swim_flut
	if mx.flut.size() > 0 and dt > 0.0:
		var v: float = (f - mx.flut[-1]) / dt
		mx.rate = maxf(mx.rate, absf(v))
		if mx.fv.size() > 0: mx.acc = maxf(mx.acc, absf(v - mx.fv[-1]) / dt)
		mx.fv.append(v)
	mx.flut.append(f)
	# scissor (J61): left - right ankle toward her back, peak to peak over each kick
	var sep: float = (p.legL.ik.eff - p.legR.ik.eff).dot(back)
	var kick := floorf(rig.kick_phase / TAU)
	if rig.swim_dol > 0.5: kick = float(floori(body.motor.swimmer.kick_ph))     # (swim abzu) travelling, a kick is one of the motor's packets
	if kick != mx.kick:
		if mx.get("nk", 0) >= 2: mx.scis.append(mx.sep.y - mx.sep.x)     # whole kicks only (the window starts mid-kick)
		mx.nk = mx.get("nk", 0) + 1
		mx.kick = kick; mx.sep = Vector2(INF, -INF)
	mx.sep = Vector2(minf(mx.sep.x, sep), maxf(mx.sep.y, sep))

## (swim abzu) the samples taken while the wave runs
static func _live(a: Array, m: Array) -> Array:
	var o := []
	for i in mini(a.size(), m.size()):
		if m[i]: o.append(a[i])
	return o

static func _arr_stats(a: Array) -> Vector4:     # mean, std, min, max
	if a.is_empty(): return Vector4.ZERO
	var m := 0.0; var lo := INF; var hi := -INF
	for v in a: m += v; lo = minf(lo, v); hi = maxf(hi, v)
	m /= a.size()
	var ss := 0.0
	for v in a: ss += (v - m) * (v - m)
	return Vector4(m, sqrt(ss / a.size()), lo, hi)

func _mix_end(name: String, st: Dictionary, _fit: Dictionary) -> String:
	if not st.has("mx"): return ""
	var mx: Dictionary = st.mx
	var fs := _arr_stats(mx.flut)
	var sc := _arr_stats(mx.scis)
	var txt := "\n        mix: flutter share %.2f +- %.2f (%.2f..%.2f), rate max %.2f /s, its change max %.1f /s2; scissor per kick %.0f..%.0f mm (%d kicks)" % [
		fs.x, fs.y, fs.z, fs.w, mx.rate, mx.acc, sc.z * 1000.0, sc.w * 1000.0, mx.scis.size()]
	var lag := {}
	for sd in ["L", "R"]:
		var ph_a: Array = _live(st.get("phi" + sd, st.phi), st.live)
		var pl := _arr_stats(mx["plant" + sd]); var to := _arr_stats(mx["toe" + sd])
		var fp := _wave_fit(ph_a, _live(mx["plant" + sd], st.live)); var fk := _wave_fit(ph_a, _live(mx["kflex" + sd], st.live))
		lag[sd] = wrapf(fp.y - fk.y, -PI, PI)     # + the ankle's pointing comes after the knee's bend
		txt += "\n        foot %s: ankle %.0f..%.0f deg (range %.0f, fit amp %.0f), lags the knee %.2f rad; toe %.0f..%.0f deg (range %.0f)" % [
			sd, pl.z, pl.w, pl.w - pl.z, fp.x, lag[sd], to.z, to.w, to.w - to.z]
		if st.kind == "stroke":
			if pl.w - pl.z < ANK_RANGE: _fail("J62", "%s: ankle %s works %.0f deg (min %.0f: a stiff foot)" % [name, sd, pl.w - pl.z, ANK_RANGE])
			if lag[sd] < ANK_LAG.x or lag[sd] > ANK_LAG.y: _fail("J62", "%s: ankle %s lags the knee %.2f rad (%.1f..%.1f: no fin whip)" % [name, sd, lag[sd], ANK_LAG.x, ANK_LAG.y])
			if to.w - to.z < TOE_RANGE: _fail("J63", "%s: toes %s move %.0f deg (min %.0f)" % [name, sd, to.w - to.z, TOE_RANGE])
		if st.kind == "calm":
			if pl.w - pl.z < ANK_IDLE: _fail("J64", "%s: hovering ankle %s still (%.1f deg, min %.0f)" % [name, sd, pl.w - pl.z, ANK_IDLE])
			if to.w - to.z < TOE_IDLE: _fail("J64", "%s: hovering toes %s still (%.1f deg, min %.0f)" % [name, sd, to.w - to.z, TOE_IDLE])
	if st.kind == "mix":
		if fs.y < MIX_STD or fs.w - fs.z < MIX_RANGE: _fail("J60", "%s: the kick style hardly varies (flutter share %.2f +- %.2f, range %.2f; min %.2f, %.2f)" % [name, fs.x, fs.y, fs.w - fs.z, MIX_STD, MIX_RANGE])
		if mx.rate > MIX_RATE or mx.acc > MIX_ACC: _fail("J60", "%s: the kick style steps (rate %.2f /s, change %.1f /s2; max %.1f, %.1f)" % [name, mx.rate, mx.acc, MIX_RATE, MIX_ACC])
		if sc.w < MIX_SCISSOR or sc.z > sc.w * MIX_SCISSOR_RATIO: _fail("J61", "%s: the legs do not drift between together and scissoring (scissor %.0f..%.0f mm; widest >= %.0f, narrowest <= %.0f %%)" % [name, sc.z * 1000.0, sc.w * 1000.0, MIX_SCISSOR * 1000.0, MIX_SCISSOR_RATIO * 100.0])
	return txt
# ---------------------------------------------------------------- swim mix (J60..J64) END

## J164 (see the header)
const PSW_KNEE := Vector2(80.0, 35.0)     # deg: drawn up at least, stretched out at most
const PSW_APART := 12.0                   # deg between her two knees at any time
func _stroke_end(name: String, st: Dictionary) -> void:
	var n: int = (st.ps_k as Array).size(); var lo := INF; var hi := -INF; var apart := 0.0; var ah := 0.0; var kick := 0; var fwd := 0
	for i in n:
		var k: Vector2 = st.ps_k[i]; if float(st.ps_w[i]) < 0.98: continue
		lo = minf(lo, k.x); hi = maxf(hi, k.x); apart = maxf(apart, absf(k.x - k.y))
		if i == 0 or float(st.ps_w[i - 1]) < 0.98: continue
		if (k.x - (st.ps_k[i - 1] as Vector2).x) * tick < -150.0: kick += 1; fwd += 1 if float(st.ps_h[i]) > float(st.ps_h[i - 1]) else 0      # her knees stretch: the kick
	ah = float(fwd) / maxf(1.0, kick)
	if hi < PSW_KNEE.x or lo > PSW_KNEE.y: _fail("J164", "%s: her knees go %.0f..%.0f deg (at least %.0f, at most %.0f: she does not kick)" % [name, lo, hi, PSW_KNEE.x, PSW_KNEE.y])
	if apart > PSW_APART: _fail("J164", "%s: her knees are %.0f deg apart (at most %.0f)" % [name, apart, PSW_APART])
	if kick > 0 and ah < 0.8: _fail("J164", "%s: her hands come forward in %.0f %% of the kick (at least 80)" % [name, ah * 100.0])
	for sd in ["L", "R"]:
		var pl := _arr_stats(st.mx["plant" + sd]) if st.has("mx") else Vector4.ZERO
		if pl.w - pl.z < ANK_RANGE: _fail("J164", "%s: ankle %s works %.0f deg (at least %.0f)" % [name, sd, pl.w - pl.z, ANK_RANGE])

func _wave_end() -> String:
	if rec.has("dump"):
		var f := FileAccess.open(OS.get_environment("BS_WAVE_DUMP"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rec.dump)); f.close()
	if not rec.has("wave"):
		if not (cur.opts.get("wave", []) as Array).is_empty(): _fail("J20", "no swim wave window was reached")
		return ""
	var txt := ""
	var amp_by := {}
	for name in rec.wave:
		var st: Dictionary = rec.wave[name]
		if st.kind in ["stroke", "mix"] and float(st.get("ps", 0.0)) > 0.5 * float((st.ps_k as Array).size()): st.kind = "report"; _stroke_end(name, st)
		var fit := {}
		for k in st.y:
			# (swim mix) a leg's joints against that leg's own kick phase (the right leg runs from just behind the left,
			# legs together, to opposite, a flutter); the trunk against the kick phase
			var ph_k: Array = st.phi
			if k.ends_with("L") and st.has("phiL"): ph_k = st.phiL
			elif k.ends_with("R") and st.has("phiR"): ph_k = st.phiR
			fit[k] = _wave_fit(_live(ph_k, st.live), _live(st.y[k], st.live))
		var hz: float = (st.phi1 - st.phi0) / maxf(1e-6, st.t1 - st.t0) / TAU
		if rig.swim_dol > 0.5 and st.kind != "calm": hz = float(st.kc1 - st.kc0) / maxf(1e-6, st.t1 - st.t0)     # (swim wave4) travelling: the motor's kick oscillator
		var n: float = maxf(1.0, st.n)
		var a_ch: float = fit.chest.x * 1000.0; var a_pe: float = fit.pelvis.x * 1000.0
		var a_toe: float = maxf(fit.toeL.x, fit.toeR.x) * 1000.0
		amp_by[name] = a_pe
		txt += "\n      wave %s: kick %.2f Hz, speed %.2f m/s, pitch over travel %.0f deg; amp mm head %.1f chest %.1f waist %.1f pelvis %.1f knee %.0f/%.0f ankle %.0f/%.0f toe %.0f/%.0f; hip %.0f..%.0f deg (range %.0f), pelvis tilt range %.0f, trunk bend range %.0f, knee %.0f..%.0f deg, shin worst %.0f deg off trail" % [
			name, hz, st.spd / n, st.pitch / n, fit.head.x * 1000.0, a_ch, fit.waist.x * 1000.0, a_pe, fit.kneeL.x * 1000.0, fit.kneeR.x * 1000.0,
			fit.ankleL.x * 1000.0, fit.ankleR.x * 1000.0, fit.toeL.x * 1000.0, fit.toeR.x * 1000.0, st.hip.x, st.hip.y, st.hip.y - st.hip.x,
			st.pelv.y - st.pelv.x, st.bend.y - st.bend.x, st.knee.x, st.knee.y, st.shin]
		# lags down the chain, unwrapped tail-ward from the chest (each within half a turn of the one before)
		for sd in ["L", "R"]:
			var lags := []
			var last := 0.0
			var ok_chain := true
			for i in WAVE_CHAIN.size():
				var k: String = WAVE_CHAIN[i] + (sd if i >= 3 else "")
				var lag: float = fit[k].y
				if i == 0: last = lag
				else:
					lag = last + wrapf(lag - last, -PI, PI)
					# (swim mix) the right leg runs from just behind the left (legs together) to opposite it (a flutter):
					# off the trunk's wave, so its hip-to-knee step is not judged, only its own knee -> ankle -> toe
					# (swim abzu) the wave starts at the pelvis: the chest and waist hardly move, their lags are not judged
					# (and the right leg, opposite in a flutter, kicks down first: its straight-leg sweep carries knee and
					# ankle together, so it is judged only for not running ahead)
					if i >= 3 and lag - last < (WAVE_LAG_MIN if sd == "L" else -0.10) and not (sd == "R" and i == 3): ok_chain = false
					last = lag
				lags.append(lag)
			txt += "\n        lag %s rad of a wave (from the chest): %s" % [sd, " ".join(lags.map(func(x): return "%.2f" % (x - lags[0])))]
			if st.kind == "stroke":
				if not ok_chain: _fail("J20", "%s: the wave does not travel tail-ward from the pelvis on leg %s (lags %s)" % [name, sd, lags.map(func(x): return snappedf(x - lags[0], 0.01))])
				if sd == "L" and (lags[5] - lags[2] < WAVE_LAG_TOTAL.x or lags[5] - lags[2] > WAVE_LAG_TOTAL.y): _fail("J20", "%s: pelvis to toe lag %.2f rad outside %.1f..%.1f" % [name, lags[5] - lags[2], WAVE_LAG_TOTAL.x, WAVE_LAG_TOTAL.y])
		if st.kind == "stroke":
			if st.bend.y - st.bend.x < WAVE_BEND_MIN: _fail("J20", "%s: the trunk bends %.0f deg (min %.0f: a plank that only tips)" % [name, st.bend.y - st.bend.x, WAVE_BEND_MIN])
			if a_ch < WAVE_CHEST_MM.x or a_ch > WAVE_CHEST_MM.y: _fail("J20", "%s: chest amplitude %.1f mm outside %.0f..%.0f (a plank, or a flailing chest)" % [name, a_ch, WAVE_CHEST_MM.x, WAVE_CHEST_MM.y])
			if a_pe < a_ch * WAVE_PELVIS_RATIO: _fail("J20", "%s: pelvis amplitude %.1f mm not %.1fx the chest's %.1f" % [name, a_pe, WAVE_PELVIS_RATIO, a_ch])
			if a_toe < a_pe * WAVE_TOE_RATIO: _fail("J20", "%s: toe amplitude %.0f mm not %.1fx the pelvis' %.0f" % [name, a_toe, WAVE_TOE_RATIO, a_pe])
			if fit.head.x * 1000.0 > WAVE_HEAD_MM: _fail("J20", "%s: head bobs %.1f mm with the kick (max %.0f)" % [name, fit.head.x * 1000.0, WAVE_HEAD_MM])
			if st.hip.y - st.hip.x < WAVE_HIP_RANGE: _fail("J20", "%s: hip range %.0f deg under %.0f (the kick is not from the hip)" % [name, st.hip.y - st.hip.x, WAVE_HIP_RANGE])
			var knee_max := WAVE_KNEE_BOOST_MAX if name == "sprint" else WAVE_KNEE_MAX
			if st.knee.y > knee_max: _fail("J20", "%s: knee bends %.0f deg (max %.0f: a bicycle kick)" % [name, st.knee.y, knee_max])
			if st.shin_worst > tick / 10: _fail("J20", "%s: a shin hangs %.0f deg off her trail (max %.0f)" % [name, st.shin, WAVE_SHIN_MAX])
			if absf(st.pitch / n) > WAVE_PITCH_MAX: _fail("J20", "%s: body pitched %.0f deg off her travel (max %.0f)" % [name, st.pitch / n, WAVE_PITCH_MAX])
		txt += _mix_end(name, st, fit)     # (swim mix)
	# the wave goes small when she stops stroking
	for name in rec.wave:
		if rec.wave[name].kind == "calm" and amp_by.has("cruise") and amp_by[name] > amp_by.cruise * WAVE_CALM_RATIO:
			_fail("J20", "%s: pelvis still waves %.1f mm (cruise %.1f; max %.2fx)" % [name, amp_by[name], amp_by.cruise, WAVE_CALM_RATIO])
	return txt

# ---------------------------------------------------------------- motion hybrid: stick dump (tools/mocap/gait.py)
## BS_STICK_DUMP=<dir>: each case writes <dir>/<id>.json = {"dt", "names", "rows": [[t, x,y,z per landmark]]}, the drawn
## skeleton's joints, so the same gait metrics run on our rig and on mocap (tools/mocap/compare.py).
const STICK_BONES := {"pelvis": "pelvis", "chest": "spine_03", "neck": "neck_lower", "head": "head",
	"hipL": "thigh_l", "hipR": "thigh_r", "kneeL": "calf_l", "kneeR": "calf_r", "ankleL": "foot_l", "ankleR": "foot_r",
	"toeL": "ball_l", "toeR": "ball_r", "shoulderL": "upperarm_l", "shoulderR": "upperarm_r",
	"elbowL": "lowerarm_l", "elbowR": "lowerarm_r", "wristL": "hand_l", "wristR": "hand_r", "waist": "spine_01"}     # (swim abzu: + waist, and the nose below)
## BS_SKEL_DUMP=<dir>: each case writes <dir>/<id>_<tick>.skel.json = {"dt", "case", "bones": [names], "rows": [[t, per
## bone: origin xyz, basis x xyz, y xyz, z xyz]]}: the frames the body mesh is skinned to (pose.skel, what mannequin.gd
## hands body_model.gd / body_skin.gd), not the IK points the J checks read
func _skel_row(pose: Dictionary) -> void:
	if not pose.has("skel"): return
	var sk: Dictionary = pose.skel
	if not rec.has("skel_names"):
		var nm := []
		for k in sk:
			if sk[k] is Transform3D: nm.append(k)
		rec.skel_names = nm
		rec.skel = []
	var row := [snappedf(t, 0.0001)]
	for k in rec.skel_names:
		var x: Transform3D = sk.get(k, Transform3D())
		var b := x.basis
		for v in [x.origin, b.x, b.y, b.z]:
			row.append(snappedf(v.x, 0.00001)); row.append(snappedf(v.y, 0.00001)); row.append(snappedf(v.z, 0.00001))
	rec.skel.append(row)

## (drawn frames) a debugging aid: every float and vector the swimmer, the rig and the pose hold, every tick
## (BS_VAR_DUMP=<dir>; tests/tools: a one-tick step in a drawn bone is traced to the state that stepped with it)
func _var_row(pose: Dictionary, s) -> void:
	var row := {"t": snappedf(t, 0.0001)}
	for pair in [["s", s], ["r", rig]]:
		var o: Object = pair[1]
		for pr in o.get_property_list():
			if int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0: continue
			_var_put(row, pair[0] + "." + pr.name, o.get(pr.name), 0)
	_var_put(row, "p", pose, 0)
	# (the land gait's own state: the placer's numbers and each foot's)
	var fp = rig.get("world_foot_placer")
	if fp != null:
		for pr in fp.get_property_list():
			if int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0: continue
			if pr.name in ["config", "jump", "sole_print"]: continue
			_var_put(row, "f." + pr.name, fp.get(pr.name), 1)
		for fk in ["L", "R"]:
			var fo: Object = fp.feet[fk]
			for pr in fo.get_property_list():
				if int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0: continue
				_var_put(row, "f.%s.%s" % [fk, pr.name], fo.get(pr.name), 2)
	if not rec.has("vars"): rec.vars = []
	rec.vars.append(row)

func _var_put(row: Dictionary, k: String, v, depth: int) -> void:
	if v is float or v is int: row[k] = v
	elif v is bool: row[k] = 1 if v else 0
	elif v is Vector3: row[k + ".x"] = v.x; row[k + ".y"] = v.y; row[k + ".z"] = v.z
	elif v is Vector2: row[k + ".x"] = v.x; row[k + ".y"] = v.y
	elif v is Dictionary and depth < 3 and k != "p.skel":
		for kk in v: _var_put(row, k + "." + str(kk), v[kk], depth + 1)

func _var_write() -> void:
	if not rec.has("vars"): return
	var d := OS.get_environment("BS_VAR_DUMP")
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open("%s/%s_%d.vars.json" % [d, cur.name.split(" ")[0], tick], FileAccess.WRITE)
	f.store_string(JSON.stringify(rec.vars)); f.close()

func _skel_write() -> void:
	if not rec.has("skel"): return
	var d := OS.get_environment("BS_SKEL_DUMP")
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open("%s/%s_%d.skel.json" % [d, cur.name.split(" ")[0], tick], FileAccess.WRITE)
	f.store_string(JSON.stringify({"dt": 1.0 / float(tick), "case": cur.name, "bones": rec.skel_names, "rows": rec.skel, "body": _body_record()})); f.close()

func _stick_row(pose: Dictionary) -> void:
	if not pose.has("skel"): return
	var sk: Dictionary = pose.skel
	var row := [snappedf(t, 0.0001)]
	for k in STICK_BONES:
		var o: Vector3 = (sk[STICK_BONES[k]] as Transform3D).origin
		row.append(snappedf(o.x, 0.0001)); row.append(snappedf(o.y, 0.0001)); row.append(snappedf(o.z, 0.0001))
	# (swim abzu) the nose: 20 cm ahead of the head joint along the face, for the head's yaw (the names list gets "nose" in _stick_write)
	var nz: Vector3 = (sk["head"] as Transform3D) * Vector3(0, 0.09, -0.20)
	row.append(snappedf(nz.x, 0.0001)); row.append(snappedf(nz.y, 0.0001)); row.append(snappedf(nz.z, 0.0001))
	# (swim flow) the crown: 20 cm up the head's own axis from the head joint (prone, the head's line is where it points; the names list gets "crown")
	var cz: Vector3 = (sk["head"] as Transform3D) * Vector3(0, 0.20, 0)
	row.append(snappedf(cz.x, 0.0001)); row.append(snappedf(cz.y, 0.0001)); row.append(snappedf(cz.z, 0.0001))
	if not rec.has("stick"): rec.stick = []
	rec.stick.append(row)
	# (lever 5 r3) the motor's own state beside the drawn skeleton: [t, eye xyz, att_pitch, floor_press, floor_trim, body centre y]
	var sw = body.motor.swimmer
	if not rec.has("mot"): rec.mot = []
	rec.mot.append([snappedf(t, 0.0001), snappedf(sw.pos.x, 0.0001), snappedf(sw.pos.y, 0.0001), snappedf(sw.pos.z, 0.0001), snappedf(sw.att_pitch, 0.0001),
		snappedf(sw.floor_press, 0.0001), snappedf(sw.floor_trim, 0.0001), snappedf(sw.body_centre_y(), 0.0001),
		sw.vel.length(), sw.vel.x, sw.vel.y, sw.vel.z] + _stick_reflex())     # (living hover) + motor speed, velocity, each hand's reflex contact and weight
## (living hover) [contact L, contact R, weight L, weight R] of the hands' reflexes (limb_reflex out), for the stick dump
func _stick_reflex() -> Array:
	var o: Dictionary = rig.reflex_out if rig != null else {}
	var r := []
	for k in ["L", "R"]: r.append(1 if (o.get(k, {}) as Dictionary).get("contact", false) else 0)
	for k in ["L", "R"]: r.append(snappedf(float((o.get(k, {}) as Dictionary).get("w", 0.0)), 0.001))
	return r

## (model-agnostic, Gary 13 Dec) the loaded body's own lengths with the dump: the checks (check_swim_calib.py,
## check_gait_calib.py) scale their metre bands by these, never by one body's numbers
func _body_record() -> Dictionary:
	if rig == null: return {}
	return {"stature": rig.stature_m, "upper_arm": rig.upper_arm_len, "forearm": rig.forearm_len, "thigh": rig.thigh_len,
		"shin": rig.shin_len, "arm_k": rig.arm_k, "arm_t": [rig.ARM_T.x, rig.ARM_T.y], "stature_t": 1.38}

func _stick_write() -> void:
	if not rec.has("stick"): return
	var d := OS.get_environment("BS_STICK_DUMP")
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open("%s/%s_%d.json" % [d, cur.name.split(" ")[0], tick], FileAccess.WRITE)
	f.store_string(JSON.stringify({"dt": 1.0 / float(tick), "case": cur.name, "names": STICK_BONES.keys() + ["nose", "crown"], "rows": rec.stick, "mot": rec.get("mot", []),
		"cam": rec.cam, "body": _body_record()})); f.close()     # (swim r6) cam: the close camera each film frame, [t, target xyz, line of sight xyz, ...; (swim r10) column 17: its distance over 2.6 m, FILM_BACK]

func _end_case() -> void:
	_stick_write()
	_var_write()
	_skel_write()
	if film_dev.size() > 0:
		# (swim r6; critique r5 fault 7: "body centre within 60 px of its place through release and re-start") the film's
		# own check, film path only: the worst over the case, and in each 5 s of it
		var worst := Vector2.ZERO
		var by5 := {}
		for d: Vector2 in film_dev:
			if d.y > worst.y: worst = d
			var k := int(d.x / 5.0) * 5
			by5[k] = maxf(by5.get(k, 0.0), d.y)
		var parts := []
		for k in by5: parts.append("%d-%d s %.0f" % [k, k + 5, by5[k]])
		print("FILM camera %s: body centre off its place in the frame, worst %.0f px at t=%.1f s (60 asked); by 5 s: %s" % [cur.name.split(" ")[0], worst.y, worst.x, ", ".join(parts)])
	var brain_txt: String = _brain_end() if cur.opts.has("brain") else ""
	brain_txt += _breath_end()
	brain_txt += _posture_end()     # (posture)
	brain_txt += _wave_end()
	brain_txt += _head_end()     # (head upgrade)
	if cur.opts.has("act"): brain_txt += _act_end()
	brain_txt += _rf_end()     # (reflex)
	brain_txt += _support_end()
	brain_txt += _climb_end()     # (motion 10 r1) J130-J135
	brain_txt += _land_end()     # (motion 10 r2) J140-J143
	brain_txt += _snap_end()     # (motion 10 r2 drawn) J152-J158
	brain_txt += _elbow_end()     # (r6 elbows) J94
	brain_txt += _finger_end()     # (fingers 0.1) J99
	brain_txt += _girdle_end()     # (spine r2) J100
	brain_txt += _mc_end()     # (motion10 r1) J136
	if cur.name.begins_with("B44 "): brain_txt += _lowtrail_end()     # (r7 ceiling) J96
	if cur.opts.has("letgo"): brain_txt += _letgo_end()     # (lever 5 round 2)
	if cur.opts.has("seabed"): brain_txt += _seabed_end()     # (rethink L1)
	if _sl_on(): brain_txt += _sandleg_end()     # (rethink L3)
	if cur.opts.has("hover_legs"): brain_txt += _hoverleg_end()     # (hover legs)
	if cur.opts.has("living"): brain_txt += _living_end()     # (living hover)
	var ok: bool = rec.fail.is_empty()
	var w: Dictionary = rec.worst
	var summary := "bone %.2f mm, span %.0f%%, elbow %.0f, knee %.0f, knee back %.0f mm, neck +%.2f, head/chest %.0f, pop %.1f m/s, pelvis %.2f m, rock %d ticks, sole under %.0f mm, stand gap %.0f mm, slide %.0f mm, legs %.0f mm, torso %.0f mm" % [
		w.bone_mm, w.span * 100.0, w.elbow, w.knee, w.knee_back * 1000.0, w.neck, w.head_chest, w.pop, w.pelvis_jump, w.pen_run,
		w.sole_under * 1000.0, w.stand_gap * 1000.0, w.skate * 1000.0, w.leg_overlap * 1000.0, w.torso_sink * 1000.0]
	var jk: Array = rec.jerk.duplicate()
	jk.sort()
	var jerk_p95: float = jk[int(jk.size() * 0.95)] if jk.size() > 0 else 0.0
	var jerk_p50: float = jk[int(jk.size() * 0.50)] if jk.size() > 0 else 0.0
	w["jerk_p95"] = jerk_p95
	w["jerk_p50"] = jerk_p50
	if rec.has("hov"): summary += ", planted sole over the ground at most %.1f mm (%s %.2f s)" % [float(rec.hov[0]) * 1000.0, rec.hov[2], rec.hov[1]]
	if rec.has("fm"): summary += ", foot mesh (J121) rest %.1f skin %.1f ground %.1f slide %.1f mm" % [w.get("fm_rest", 0.0), w.get("fm_skin", 0.0), w.get("fm_ground", 0.0), w.get("fm_slide", 0.0)]
	summary += ", jerk p50 %.0f p95 %.0f m/s3, jitter %d rev/%.1fs" % [jerk_p50, jerk_p95, w.get("jitter", 0), JIT_WIN] + brain_txt
	if OS.has_environment("BS_JITBY"): summary += "\n        jitter by signal %s" % str(rec.get("jit_by", {}))
	if OS.has_environment("BS_JERK"):
		for k in rec.jk_by: summary += "\n        jerk %s rms %.0f" % [k, sqrt(rec.jk_by[k] / maxf(1.0, rec.jerk.size()))]
	var fails: Array = rec.fail.map(func(f): return "%s  (%d ticks)" % [f, rec.count.get(f.substr(0, f.find(" ")), 1)])
	var known := ""
	for k in KNOWN:
		if cur.name.begins_with(k): known = KNOWN[k]
	var tag := "PASS" if ok else "FAIL"
	if known != "": tag = "XPASS" if ok else "KNOWN"
	print("%s  %s  [%s]  %s%s" % [tag, cur.name, ",".join(rec.modes), summary,
		"" if ok else "\n      " + "\n      ".join(fails)])
	results.append({"name": cur.name, "ok": ok, "known": known, "fail": rec.fail, "counts": rec.count, "modes": rec.modes, "worst": w, "reflex": rec.get("reflex", {})})
	world.queue_free()
	world = null
	cur = {}

func _finish() -> bool:
	var npass := 0
	var nknown := 0
	var gate_ok := true
	for r in results:
		if r.ok: npass += 1
		elif r.known != "": nknown += 1
		else: gate_ok = false
	print("M04 body stress tick %d: %d/%d PASS, %d known open%s" % [tick, npass, results.size(), nknown, "  (planted fault: %s)" % fault if fault != "" else ""])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"tick": tick, "fault": fault, "results": results}, "  "))
	quit(0 if gate_ok else 1)
	return true

# ---------------------------------------------------------------- posture (J30..J35) BEGIN
## What is measured is the skeleton that is drawn (pose.skel: follow-through, breath and soft arms included), in her
## own frames: F is the heading (level), the chest's frame for the arms, the pelvis' for the thighs.
func _tilt(y: Vector3, f: Vector3) -> float:     # deg a bone's long axis leans forward of vertical
	return rad_to_deg(atan2(y.dot(f), y.dot(Vector3.UP)))

func _posture_measure(p: Dictionary) -> Dictionary:
	var sk: Dictionary = p.skel
	var m := {}
	var R: Vector3 = p.get("bodyRight", Vector3.RIGHT); R.y = 0.0; R = R.normalized()
	var F := Vector3.UP.cross(R)
	var ch: Transform3D = sk.spine_03
	var cr := ch.basis.x.normalized(); cr.y = 0.0; cr = cr.normalized()
	var cf := Vector3.UP.cross(cr)
	var pv: Transform3D = sk.pelvis
	var pr := pv.basis.x.normalized(); pr.y = 0.0; pr = pr.normalized()
	var pf := Vector3.UP.cross(pr)
	var sh_mid := ((sk.upperarm_l as Transform3D).origin + (sk.upperarm_r as Transform3D).origin) * 0.5
	var hd: Transform3D = sk.head
	var ear: Vector3 = hd * rig.head_pt(Vector3(0, 0.11, 0.0))                    # the skull's centre (the ear's line)
	var ank := ((sk.foot_l as Transform3D).origin + (sk.foot_r as Transform3D).origin) * 0.5
	m.head_fwd = (ear - sh_mid).dot(cf) * 100.0                      # cm: ear ahead of the shoulder line
	m.head_pitch = rad_to_deg(asin(clampf((-hd.basis.z.normalized()).y, -1.0, 1.0)))
	m.look_pitch = rad_to_deg(body.motor.swimmer.pitch)
	m.neck_tilt = _tilt(((sk.head as Transform3D).origin - ch.origin).normalized(), cf)
	m.sh_prot = (sh_mid - ch.origin).dot(cf) * 100.0                 # cm: shoulders ahead of the upper spine
	m.sh_drop = ((p.neckPos as Vector3) - sh_mid).y * 100.0  # cm: shoulders below the base of the skull's neck joint
	m.sh_over_pelvis = (sh_mid - pv.origin).dot(F) * 100.0
	m.pelvis_over_ank = (pv.origin - ank).dot(F) * 100.0
	m.ear_over_ank = (ear - ank).dot(F) * 100.0
	m.thoracic = _tilt(ch.basis.y.normalized(), cf)                  # + = the chest tipped forward (flexed)
	m.lumbar = _tilt(((sk.spine_02 as Transform3D).origin - pv.origin).normalized(), pf)   # the low back's line: - = hollow (lordosis)
	m.pelvis_tilt = _tilt(pv.basis.y.normalized(), pf)               # + = anterior tilt (top forward)
	m.stance = absf(((sk.foot_r as Transform3D).origin - (sk.foot_l as Transform3D).origin).dot(pr)) * 100.0
	m.stagger = absf(((sk.foot_r as Transform3D).origin - (sk.foot_l as Transform3D).origin).dot(pf)) * 100.0
	for sd in ["l", "r"]:
		var side := -1.0 if sd == "l" else 1.0
		var S: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
		var E: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
		var hx: Transform3D = sk["hand_" + sd]
		var H: Vector3 = hx.origin
		var hc: Vector3 = hx * Vector3(0, 0.045, 0)                    # the palm's centre
		m["elbow_" + sd] = _flex(S, E, H)
		m["ua_fwd_" + sd] = rad_to_deg(atan2((E - S).dot(cf), -(E - S).y))
		m["ua_abd_" + sd] = rad_to_deg(atan2((E - S).dot(cr) * side, -(E - S).y))
		m["fa_fwd_" + sd] = rad_to_deg(atan2((H - E).dot(cf), -(H - E).y))
		var hip: Vector3 = (sk["thigh_" + sd] as Transform3D).origin
		var knee: Vector3 = (sk["calf_" + sd] as Transform3D).origin
		var u := clampf((hip.y - hc.y) / maxf(0.05, hip.y - knee.y), -0.6, 1.2)
		var tp := hip.lerp(knee, u)                                   # the thigh's axis at the hand's height
		m["hand_fwd_" + sd] = (hc - tp).dot(pf) * 100.0               # cm ahead of the thigh line
		m["hand_out_" + sd] = (hc - tp).dot(pr) * side * 100.0        # cm outside the thigh's axis
		m["hand_y_" + sd] = (hc.y - hip.y) * 100.0                    # cm above the hip joint
		m["hand_y_chest_" + sd] = (hc.y - ch.origin.y) * 100.0
		var palm := -hx.basis.z.normalized()
		var inward := -cr * side
		m["palm_" + sd] = rad_to_deg(atan2(-palm.dot(cf), palm.dot(inward)))   # 0 = palm to the thigh, + = turned back (pronated), - = forward
		m["thumb_fwd_" + sd] = (hx.basis.x.normalized() * -side).dot(cf)       # the thumb's side of the hand (body_skin): 1 = forward
		m["knee_" + sd] = _flex(hip, knee, (sk["foot_" + sd] as Transform3D).origin)
	return m

const POSTURE_KEYS_LR := ["elbow", "ua_fwd", "ua_abd", "fa_fwd", "hand_fwd", "hand_out", "hand_y", "palm", "thumb_fwd", "knee"]
func _check_posture(p: Dictionary, _dt: float) -> void:
	if not p.has("skel"): return
	var spec: Dictionary = cur.opts.get("posture", {})
	if spec.is_empty() and not OS.has_environment("BS_POSTURE"): return
	var m := _posture_measure(p)
	if OS.has_environment("BS_POSTURE") and int(rec.ticks) % tick == 0:
		print("    posture t=%.1f %s" % [t, JSON.stringify(m).replace("\"", "")])
	if not rec.has("posture"): rec.posture = {}
	for wname in spec:
		var inw := false
		for w in spec[wname]:
			if _in_win(w): inw = true
		if not inw: continue
		# (28 Dec 2026) her resting carriage is what she has between two small moments (small_moments.gd): measured there, and enough of the time has to be left for it
		if wname == "rest": rec["rest_all"] = int(rec.get("rest_all", 0)) + 1
		if wname == "rest" and rig.moments.kind != "": continue
		if wname == "rest": rec["rest_seen"] = int(rec.get("rest_seen", 0)) + 1
		var acc: Dictionary = rec.posture.get(wname, {})
		for k in m:
			var a: Array = acc.get(k, [0, 0.0, INF, -INF])
			a[0] += 1; a[1] += float(m[k]); a[2] = minf(a[2], float(m[k])); a[3] = maxf(a[3], float(m[k]))
			acc[k] = a
		rec.posture[wname] = acc

func _pstat(wname: String, key: String) -> Vector3:     # (mean, min, max); L and R pooled when key has no side
	var acc: Dictionary = rec.posture.get(wname, {})
	var ks := [key] if acc.has(key) else [key + "_l", key + "_r"]
	var n := 0; var sm := 0.0; var lo := INF; var hi := -INF
	for k in ks:
		if not acc.has(k): continue
		var a: Array = acc[k]
		n += a[0]; sm += a[1]; lo = minf(lo, a[2]); hi = maxf(hi, a[3])
	return Vector3(sm / maxf(1.0, n), lo, hi)

func _posture_end() -> String:
	if not rec.has("posture") or rec.posture.is_empty(): return ""
	var txt := ""
	for wname in rec.posture:
		txt += "\n        posture %s:" % wname
		for k in ["elbow", "ua_fwd", "ua_abd", "fa_fwd", "hand_fwd", "hand_out", "hand_y", "hand_y_chest", "palm", "thumb_fwd", "knee", "head_fwd", "head_pitch", "look_pitch", "neck_tilt", "sh_prot", "sh_drop",
				"sh_over_pelvis", "pelvis_over_ank", "ear_over_ank", "thoracic", "lumbar", "pelvis_tilt", "stance", "stagger"]:
			var v := _pstat(wname, k)
			txt += " %s %.1f [%.1f..%.1f]" % [k, v.x, v.y, v.z]
	var band := func(code: String, what: String, v: float, lim: Vector2, unit: String) -> void:
		if v < lim.x or v > lim.y: _fail(code, "%s %.1f %s (%.1f..%.1f)" % [what, v, unit, lim.x, lim.y])
	if rec.has("rest_all") and int(rec.get("rest_seen", 0)) * 4 < int(rec.rest_all): _fail("J30", "standing still is measured in %d of %d ticks only (a quarter at least)" % [int(rec.get("rest_seen", 0)), int(rec.rest_all)])
	if rec.posture.has("rest"):
		var e := _pstat("rest", "elbow")
		band.call("J30", "resting elbow min", e.y, POS_ELBOW, "deg"); band.call("J30", "resting elbow max", e.z, POS_ELBOW, "deg")
		var hf := _pstat("rest", "hand_fwd"); var ho := _pstat("rest", "hand_out"); var pm := _pstat("rest", "palm")
		band.call("J31", "resting hand ahead of the thigh, min", hf.y, POS_HAND_FWD, "cm"); band.call("J31", "resting hand ahead of the thigh, max", hf.z, POS_HAND_FWD, "cm")
		band.call("J31", "resting hand outside the thigh, min", ho.y, POS_HAND_OUT, "cm"); band.call("J31", "resting hand outside the thigh, max", ho.z, POS_HAND_OUT, "cm")
		band.call("J31", "resting palm from facing the thigh, min", pm.y, POS_PALM, "deg"); band.call("J31", "resting palm from facing the thigh, max", pm.z, POS_PALM, "deg")
		if _pstat("rest", "thumb_fwd").y < 0.7: _fail("J31", "resting thumb not forward (%.2f)" % _pstat("rest", "thumb_fwd").y)
		if _pstat("rest", "sh_prot").z > POS_SH_PROT: _fail("J33", "shoulders %.1f cm ahead of the upper spine (max %.1f)" % [_pstat("rest", "sh_prot").z, POS_SH_PROT])
		if _pstat("rest", "sh_drop").y < POS_SH_DROP: _fail("J33", "shoulders held up: %.1f cm under the neck's root (min %.1f)" % [_pstat("rest", "sh_drop").y, POS_SH_DROP])
		band.call("J33", "chest tilt (mean)", _pstat("rest", "thoracic").x, POS_THORACIC, "deg")
		if _pstat("rest", "thoracic").z > 0.0: _fail("J33", "chest tipped %.1f deg forward of plumb at rest" % _pstat("rest", "thoracic").z)
		band.call("J33", "pelvis tilt (mean)", _pstat("rest", "pelvis_tilt").x, POS_PELVIS, "deg")
		band.call("J34", "standing knee (mean)", _pstat("rest", "knee").x, POS_KNEE, "deg")
		band.call("J34", "stance width (mean)", _pstat("rest", "stance").x, POS_STANCE, "cm")
		if absf(_pstat("rest", "pelvis_over_ank").x) > POS_PELVIS_ANK: _fail("J34", "pelvis %.1f cm off the ankles" % _pstat("rest", "pelvis_over_ank").x)
	for wname in ["rest", "walk"]:
		if not rec.posture.has(wname): continue
		var h := _pstat(wname, "head_fwd")
		band.call("J32", "%s: ear ahead of the shoulders, min" % wname, h.y, POS_HEAD_FWD, "cm"); band.call("J32", "%s: ear ahead of the shoulders, max" % wname, h.z, POS_HEAD_FWD, "cm")
		var dp := _pstat(wname, "head_pitch").x - _pstat(wname, "look_pitch").x
		if absf(dp) > POS_HEAD_PITCH: _fail("J32", "%s: head pitched %.1f deg off the look (mean)" % [wname, dp])
	if rec.posture.has("walk"):
		var e2 := _pstat("walk", "elbow")
		band.call("J35", "walking elbow min", e2.y, POS_WALK_ELBOW, "deg"); band.call("J35", "walking elbow max", e2.z, POS_WALK_ELBOW, "deg")
		if e2.z > POS_WALK_ELBOW_TOP: _fail("J36", "walking elbow whips to %.1f deg (max %.1f)" % [e2.z, POS_WALK_ELBOW_TOP])
		if e2.z < POS_WALK_ELBOW_FRONT: _fail("J35", "walking elbow only closes to %.1f deg (min %.1f)" % [e2.z, POS_WALK_ELBOW_FRONT])
	if rec.posture.has("run"):
		var fa_r: Vector3 = _pstat("run", "fa_fwd")
		txt += " run arms (J36): elbow mean %.1f max %.1f, forearm swings %.1f deg fore-aft;" % [_pstat("run", "elbow").x, _pstat("run", "elbow").z, fa_r.z - fa_r.y]
		if fa_r.z - fa_r.y < POS_RUN_FA_SWING: _fail("J36", "running forearm swings only %.1f deg fore-aft (min %.1f): the arm lags" % [fa_r.z - fa_r.y, POS_RUN_FA_SWING])
		if _pstat("run", "elbow").z > POS_RUN_ELBOW_TOP: _fail("J36", "running elbow whips to %.1f deg (max %.1f)" % [_pstat("run", "elbow").z, POS_RUN_ELBOW_TOP])
		if _pstat("run", "elbow").z < POS_RUN_ELBOW: _fail("J35", "running elbow only closes to %.1f deg (min %.1f)" % [_pstat("run", "elbow").z, POS_RUN_ELBOW])
		if _pstat("run", "elbow").x < POS_RUN_ELBOW_MEAN: _fail("J36", "running elbow held at %.1f deg on average (people %.0f+): the arm lags open" % [_pstat("run", "elbow").x, POS_RUN_ELBOW_MEAN])
		if _pstat("run", "hand_y").z < POS_RUN_HAND_HIP: _fail("J35", "running hand rises only %.1f cm above the hip" % _pstat("run", "hand_y").z)
		if _pstat("run", "hand_y_chest").z > POS_RUN_HAND_CHEST: _fail("J35", "running hand %.1f cm from the chest's height (must stay %.1f under)" % [_pstat("run", "hand_y_chest").z, -POS_RUN_HAND_CHEST])
	return txt
# ---------------------------------------------------------------- posture (J30..J35) END

# ---------------------------------------------------------------- head upgrade BEGIN (J40-J44, cases B63-B67)
## J40 eyes     every eye's yaw / pitch in the head inside +-35 / +-25 deg (+0.6 deg), sitting in its socket (0.5 mm);
##              each eye's world direction passes J11 (band JIT_AMP_DIR .. 15x: micro-saccades are in it and must stay
##              rare, intentional saccades over 3 deg are not jitter) while it is free (inside its soft knee; pinned at a
##              limit it rides the head, whose facing J11 checks)
## J41 lead     on every saccade over HD_LEAD_MIN the eyes reach 80 % of their move (first HD_SACC_WIN) before the head has made half of its
##              own (head moving > 0.06 rad in the next 1.2 s); "lead" cases need at least that many such shifts
## J42 blinks   each blink (lid closure > 0.02) lasts HD_BLINK_DUR; blinks start HD_BLINK_GAP apart (refractory .. the
##              longest spontaneous interval); the upper lid stays concentric with its eye and between the closed edge
##              and its open limit, never under HD_LID_OPEN_MIN while the eye is open, at the closed edge when shut;
##              "blink_rate" cases: blinks come faster in the exertion window than at rest (the drawn intervals' scale); "shift_blinks": at least
##              that many blinks with gaze shifts
## J43 jaw      between 0 and JAW_MAX, turning at most HD_JAW_RATE; closed (< 0.01 rad) after 1 s with the head under
##              water; "jaw" windows: closed / open (>= HD_JAW_OPEN)
## J44 neck     28 bones; neck_lower and neck_upper keep NECK_SEG (0.5 mm), neck_upper ends at the skull base 2 cm or
##              less from the head bone
const HD_EYE_PAD := 0.01
const HD_LEAD_MIN := 0.15
const HD_SACC_WIN := 0.10      # s: the eyes' own move (a saccade is 20-55 ms; pinned at a limit they then ride the head)
const HD_BLINK_DUR := Vector2(0.16, 1.15)      # (28 Dec 2026: blink.gd, from a flick to a slow heavy one; people's take 572 +- 25 ms whole, was 0.08..0.22)
const HD_BLINK_GAP := Vector2(0.55, 9.3)
const HD_LID_OPEN_MIN := -0.40
const HD_JAW_RATE := 1.2
const HD_JAW_OPEN := 0.045
const HD_BONES := 28
static var FINGER_RE := RegEx.create_from_string("^(thumb|index|middle|ring|pinky)_0[123]_[lr]$")

## a point at yaw offset / pitch from where she faces, d metres from her eye (the head cases' targets)
func _hd_around(yaw_off: float, pitch: float, d: float) -> Vector3:
	var s = body.motor.swimmer
	return s.pos + BM.fwd(s.yaw + yaw_off, pitch) * d

func _hd_cases() -> void:
	var hf := {"start": Vector3(-8, 0.05, 0)}
	var seq := [2.6, -2.6, 0.0, 1.6, -1.6, 0.7, -2.6, 2.6, 0.0]     # rad: +-150 deg and between
	_case("B63 head: fast look-around, targets at +-150 deg", "wall", hf, 16.0, func(_t): return _pk(),
		{"look": func(tt):
			var i := int(tt / 1.6) % seq.size()
			return _hd_around(seq[i], 0.25 * sin(float(i) * 1.7), 2.2),
		"head": {"lead": 4, "shift_blinks": 1}})
	_case("B64 head: near object, the eyes converge", "wall", hf, 14.0, func(_t): return _pk(),
		{"look": func(tt):
			if tt >= 4.0 and tt < 10.0: return _hd_around(0.12 * sin(tt * 0.9), -0.12, 0.32)
			return _hd_around(0.0, -0.05, 4.0),
		"head": {"verge": [[5.5, 9.5]], "far": [[2.0, 4.0], [12.0, 14.0]]}})
	_case("B65 head: rest, sprint, rest: blink rate and mouth breathing", "wall", {"start": Vector3(-8, 0.05, 18)}, 34.0,
		func(tt):
			var k = _pk(Vector2(0, 1) if (tt >= 12.0 and tt < 18.0) else Vector2.ZERO)
			k.thrust = 1.0 if (tt >= 12.0 and tt < 18.0) else 0.0
			return k, {"head": {"blink_rate": {"rest": [0.0, 12.0], "exert": [18.0, 30.0]}, "jaw": {"closed": [2.0, 12.0], "open": [16.0, 26.0]}}})
	_case("B66 head: swim prone, looking up and forward", "pool", {"start": Vector3(0, -8, 0), "mode": Motor.Mode.SWIM}, 14.0,
		func(tt): return _pk(Vector2(0, 0.6), 0.0, 0.9 if tt < 5.0 else (0.0 if tt < 10.0 else -0.6)), {"head": {"jaw": {"closed": [1.5, 14.0]}}})
	_case("B67 head: idle long stare", "wall", hf, 30.0, func(_t): return _pk(),
		{"look": func(_tt): return _hd_around(0.15, -0.10, 1.6), "head": {"stare": [3.0, 30.0]}})

func _check_head(p: Dictionary, dt: float) -> void:
	if not p.has("skel"): return
	var sk: Dictionary = p.skel
	if not rec.has("hd"):
		rec.hd = {"blinks": [], "b_on": -1.0, "closed": false, "leads": 0, "lead_ok": 0, "pending": [], "sacc_n": -1,
			"jaw_prev": NAN, "under_t": 0.0, "jaw_max": 0.0, "eye_max": 0.0, "verge": {}, "stare_dev": 0.0, "stare_sacc": 0,
			"micro0": -1, "micro1": 0, "jaw_win": {}, "shift_blinks": 0, "lid_min_open": 9.0}
	var h: Dictionary = rec.hd
	if OS.has_environment("HD_DEBUG") and int(rec.ticks) % int(OS.get_environment("HD_DEBUG")) == 0:
		var d: Dictionary = rig.head_dbg
		var hb0: Basis = (sk.head as Transform3D).basis.orthonormalized()
		var g: Vector3 = d.goal
		print("  t=%.2f eyeL %s eyeR %s goal-in-head %s fix-goal %.3f dist %.2f clo %.2f lid %.2f sacc %d micro %d" % [t, (d.eye_l * 57.3).snappedf(0.1), (d.eye_r * 57.3).snappedf(0.1),
			Vector3(g.dot(hb0.x), g.dot(hb0.y), g.dot(-hb0.z)).snappedf(0.01), (d.fix as Vector3).angle_to(g), d.dist, d.closure, d.lid_l, d.sacc_n, d.micro_n])
	# J44
	var n := 0
	for k in sk:
		if sk[k] is Transform3D and not FINGER_RE.search(str(k)): n += 1     # (fingers 0.1: J99 counts the hands' 30)
	if n != HD_BONES: _fail("J44 neck", "%d bones, not %d" % [n, HD_BONES]); return
	var hd: Transform3D = sk.head
	var hb := hd.basis.orthonormalized()
	var nl: Transform3D = sk.neck_lower
	var nu: Transform3D = sk.neck_upper
	var l1 := nl.origin.distance_to(nu.origin)
	var top: Vector3 = nu.origin + nu.basis.y.normalized() * (rig.neck_seg_up if rig.neck_seg_up > 0.0 else rig.neck_seg)
	if absf(l1 - rig.neck_seg) > 0.0005: _fail("J44 neck", "neck_lower %.1f mm (%.0f)" % [l1 * 1000.0, rig.neck_seg * 1000.0])
	if top.distance_to(hd.origin) > 0.02: _fail("J44 neck", "neck_upper ends %.0f mm from the head" % (top.distance_to(hd.origin) * 1000.0))
	# J40
	var hx := hb.x; var hy := hb.y; var hf := -hb.z
	var eyes := {}
	for sd in ["l", "r"]:
		var e: Transform3D = sk["eye_" + sd]
		var f: Vector3 = -e.basis.z.normalized()
		var yaw := atan2(f.dot(hx), f.dot(hf))
		var pitch := asin(clampf(f.dot(hy), -1.0, 1.0))
		eyes[sd] = Vector2(yaw, pitch)
		h.eye_max = maxf(h.eye_max, maxf(absf(yaw) / rig.EYE_YAW_MAX, absf(pitch) / rig.EYE_PITCH_MAX))
		if absf(yaw) > rig.EYE_YAW_MAX + HD_EYE_PAD or absf(pitch) > rig.EYE_PITCH_MAX + HD_EYE_PAD:
			_fail("J40 eyes", "eye_%s at yaw %.0f / pitch %.0f deg in the head" % [sd, rad_to_deg(yaw), rad_to_deg(pitch)])
		var sock: Vector3 = hd * (rig.eye_l if sd == "l" else rig.eye_r)
		if e.origin.distance_to(sock) > 0.0005: _fail("J40 eyes", "eye_%s %.1f mm out of its socket" % [sd, e.origin.distance_to(sock) * 1000.0])
		# pinned at its soft limit the eye is carried by the head (J11 checks the head's facing): it counts while it is free
		if Vector2(yaw / rig.EYE_YAW_MAX, pitch / rig.EYE_PITCH_MAX).length() < rig.EYE_SOFT_KNEE:
			_jitter(prev.jit, "eye_" + sd + " direction", f, JIT_AMP_DIR)
		elif prev.jit.has("eye_" + sd + " direction"):
			var js: Dictionary = prev.jit["eye_" + sd + " direction"]
			js.x = f; js.d = Vector3.ZERO; js.len = 0.0; js.last = 0.0
		# J42 lid: concentric, between its stops
		var lid: Transform3D = sk["lid_" + sd]
		if lid.origin.distance_to(e.origin) > 0.0001: _fail("J42 lid", "lid_%s off its eye's centre" % sd)
		var lf: Vector3 = -lid.basis.z.normalized()
		var la := atan2(lf.dot(hy), lf.dot(hf))
		if la < rig.LID_CLOSED - 0.01 or la > rig.LID_UP_MAX + 0.01: _fail("J42 lid", "lid_%s edge at %.2f rad (%.2f..%.2f)" % [sd, la, rig.LID_CLOSED, rig.LID_UP_MAX])
		var clo: float = (rig.head_dbg.get("shut", Vector2.ZERO) as Vector2)[0 if sd == "l" else 1]      # each lid by its own: they are a few milliseconds apart
		if clo <= 0.0:
			h.lid_min_open = minf(h.lid_min_open, la)
			if la < HD_LID_OPEN_MIN: _fail("J42 lid", "lid_%s down to %.2f rad with the eye open" % [sd, la])
		if clo >= 0.999 and la > rig.LID_CLOSED + 0.01: _fail("J42 lid", "lid_%s shut but its edge at %.2f" % [sd, la])
	var ew: Vector3 = (-(sk.eye_l as Transform3D).basis.z - (sk.eye_r as Transform3D).basis.z).normalized()
	# J41: the eyes lead the head. FIX (Mac run_all 28 Nov, monkey seed 2003): measured in the world, the head's "turn" included
	# her whole body turning with the camera (3.5 rad/s: half of a small shift in 0.05 s, before the neck had moved), and any
	# head motion counted, whichever way. Now: the eyes have arrived when the saccade is over; the head's turn is the head on the
	# neck (chest frame) toward where the gaze went. Planted fault "eyelag" (0.4 s saccades) must fail it.
	var chi: Basis = (sk.spine_03 as Transform3D).basis.orthonormalized().inverse()
	var h_c: Vector3 = chi * hf
	var g_c: Vector3 = chi * ew
	var sn: int = rig.head_dbg.get("sacc_n", 0)
	if h.sacc_n >= 0 and sn > h.sacc_n and float(rig.head_dbg.get("sacc_amp", 0.0)) > HD_LEAD_MIN:
		h.pending.append({"t0": t, "h0": h_c, "g0": g_c, "te": INF, "dir": Vector3.ZERO, "hp": []})
	h.sacc_n = sn
	var keep := []
	for q in h.pending:
		# the eyes have arrived when the rig's saccade is over (the drawn eye is its fixation, inside the eye limits J40 checks):
		# from then on the eye-in-orbit only counter-rolls against the head (the VOR), which a speed test can't tell from a slow saccade
		if q.te == INF and not bool(rig.head_dbg.get("sacc", false)):
			q.te = t
			q.dir = (g_c - (q.g0 as Vector3))
		q.hp.append([t, h_c])
		if t - q.t0 < 1.2: keep.append(q); continue
		if q.te == INF or (q.dir as Vector3).length() < 1e-3: continue
		var dn: Vector3 = (q.dir as Vector3).normalized()
		var hmax := 0.0
		for r in q.hp: hmax = maxf(hmax, ((r[1] as Vector3) - (q.h0 as Vector3)).dot(dn))
		if hmax < 0.06: continue
		var th := INF
		for r in q.hp:
			if ((r[1] as Vector3) - (q.h0 as Vector3)).dot(dn) >= 0.5 * hmax: th = r[0]; break
		var te: float = q.te
		h.leads += 1
		if te <= th: h.lead_ok += 1
		else: _fail("J41 lead", "the head made half its turn (%.2f s) before the eyes arrived (%.2f s)" % [th - q.t0, te - q.t0])
	h.pending = keep
	# J42 blinks
	var clo2: float = rig.head_dbg.get("closure", 0.0)
	if clo2 > 0.02 and h.b_on < 0.0:
		h.b_on = t; h.b_dt = dt
		var bl: Array = h.blinks
		if bl.size() > 0 and t - float(bl[bl.size() - 1][0]) < HD_BLINK_GAP.x: _fail("J42 blink", "blink %.2f s after the last" % (t - float(bl[bl.size() - 1][0])))
		if rig.head_dbg.get("blink_kind", "") == "shift": h.shift_blinks += 1
		bl.append([t, 0.0, float(rig.head_dbg.get("blink_scale", 1.0))])
	elif h.b_on >= 0.0 and clo2 > 0.02: h.b_dt = maxf(h.b_dt, dt)
	elif clo2 <= 0.02 and h.b_on >= 0.0:
		var dur: float = t - h.b_on
		h.blinks[h.blinks.size() - 1][1] = dur
		var slack := maxf(0.0, maxf(h.b_dt, dt) - 1.0 / 30.0)     # measured to the rig's own steps (B40's hitches are long ones)
		if dur < HD_BLINK_DUR.x - slack or dur > HD_BLINK_DUR.y + slack: _fail("J42 blink", "blink lasted %.0f ms" % (dur * 1000.0))
		h.b_on = -1.0
	var last_b: float = float(h.blinks[h.blinks.size() - 1][0]) if h.blinks.size() > 0 else 0.0
	if t - last_b > HD_BLINK_GAP.y + 2.5 * (1.0 if h.blinks.size() == 0 else 0.0) + 0.1: _fail("J42 blink", "no blink for %.1f s" % (t - last_b))
	# J43 jaw
	var jw: Transform3D = sk.jaw
	var jf: Vector3 = -jw.basis.z.normalized()
	var jang := -atan2(jf.dot(hy), jf.dot(hf))
	h.jaw_max = maxf(h.jaw_max, jang)
	if jang < -0.005 or jang > rig.JAW_MAX + 0.005: _fail("J43 jaw", "jaw at %.3f rad (0..%.2f)" % [jang, rig.JAW_MAX])
	if is_finite(h.jaw_prev) and absf(jang - h.jaw_prev) / maxf(dt, 1e-4) > HD_JAW_RATE: _fail("J43 jaw", "jaw turned %.2f rad/s" % (absf(jang - h.jaw_prev) / dt))
	h.jaw_prev = jang
	h.under_t = h.under_t + dt if rig.head_dbg.get("under", false) else 0.0
	if h.under_t > 1.0 and jang > 0.01: _fail("J43 jaw", "mouth open %.3f rad under water" % jang)
	# windows
	var spec: Dictionary = cur.opts.get("head", {})
	var jw_spec: Dictionary = spec.get("jaw", {})
	for kk in jw_spec:
		if _in_win(jw_spec[kk]): h.jaw_win[kk] = maxf(h.jaw_win.get(kk, 0.0), jang) if kk == "closed" else maxf(h.jaw_win.get(kk, 0.0), jang)
	var verge: float = eyes.r.x - eyes.l.x     # eyes turned toward each other (right eye left, left eye right) is negative
	for kk in ["verge", "far"]:
		for w in spec.get(kk, []):
			if _in_win(w):
				var vv: Dictionary = h.verge
				if kk == "verge": vv.near_min = minf(vv.get("near_min", 9.0), -verge)
				else: vv.far_max = maxf(vv.get("far_max", 0.0), absf(verge))
	if _in_win(spec.get("stare")):
		var g = rig.brain_out.get("gazeGoalPos")
		if g is Vector3:
			var cyc: Vector3 = hd * ((rig.eye_l + rig.eye_r) * 0.5)
			h.stare_dev = maxf(h.stare_dev, ew.angle_to(((g as Vector3) - cyc).normalized()) - (rig.head_dbg.get("life", Vector2.ZERO) as Vector2).length())      # apart from the reading of it, spot by spot (core/m04_body/eye_life.gd, tests/test_eye_life.gd)
		if h.micro0 < 0: h.micro0 = rig.head_dbg.get("micro_n", 0); h.sacc0 = sn
		h.micro1 = rig.head_dbg.get("micro_n", 0); h.stare_sacc = sn - int(h.get("sacc0", sn))

func _head_end() -> String:
	if not rec.has("hd"): return ""
	var h: Dictionary = rec.hd
	var spec: Dictionary = cur.opts.get("head", {})
	var durs := []
	for b in h.blinks:
		if b[1] > 0.0: durs.append(b[1])
	durs.sort()
	var txt := "; head: %d blinks (%s ms), %d gaze shifts led by the eyes of %d, eyes up to %.0f %% of range, lid open min %.2f, jaw max %.3f rad" % [
		h.blinks.size(), "%.0f..%.0f" % [durs[0] * 1000.0, durs[durs.size() - 1] * 1000.0] if durs.size() > 0 else "-", h.lead_ok, h.leads, h.eye_max * 100.0,
		h.lid_min_open, h.jaw_max]
	if spec.has("lead") and h.lead_ok < int(spec.lead): _fail("J41 lead", "only %d gaze shifts led by the eyes (want %d)" % [h.lead_ok, spec.lead])
	if spec.has("shift_blinks"):
		txt += ", %d blinks with gaze shifts" % h.shift_blinks
		if h.shift_blinks < int(spec.shift_blinks): _fail("J42 blink", "%d blinks with gaze shifts (want %d)" % [h.shift_blinks, spec.shift_blinks])
	if spec.has("blink_rate"):
		var br_: Dictionary = spec.blink_rate
		var rate := func(w: Array) -> float:
			var nb := 0
			for b in h.blinks:
				if b[0] >= w[0] and b[0] < w[1]: nb += 1
			return nb / (w[1] - w[0]) * 60.0
		var rr: float = rate.call(br_.rest); var re: float = rate.call(br_.exert)
		# (motion hybrid lever 3) judged on the intervals the rig draws (the mean scale exertion put on them), not on the
		# count: 3 random blinks against 3 passed or failed with the breath's timing alone
		var scl := func(w: Array) -> float:
			var sm := 0.0; var nb := 0
			for b in h.blinks:
				if b[0] >= w[0] and b[0] < w[1]: sm += float(b[2]); nb += 1
			return sm / nb if nb > 0 else 1.0
		var sr: float = scl.call(br_.rest); var se: float = scl.call(br_.exert)
		txt += ", blinks/min rest %.1f exertion %.1f (interval scale %.2f / %.2f)" % [rr, re, sr, se]
		if se >= sr - 0.05: _fail("J42 blink", "no faster blinking after effort (interval scale %.2f vs %.2f at rest; %.1f vs %.1f /min)" % [se, sr, re, rr])
	var jws: Dictionary = spec.get("jaw", {})
	if jws.has("closed"):
		txt += ", jaw closed-window max %.3f" % h.jaw_win.get("closed", 0.0)
		if h.jaw_win.get("closed", 0.0) > 0.01: _fail("J43 jaw", "mouth open %.3f rad where it should be closed" % h.jaw_win.closed)
	if jws.has("open"):
		txt += ", jaw open-window max %.3f" % h.jaw_win.get("open", 0.0)
		if h.jaw_win.get("open", 0.0) < HD_JAW_OPEN: _fail("J43 jaw", "mouth only %.3f rad open after effort (>= %.3f)" % [h.jaw_win.get("open", 0.0), HD_JAW_OPEN])
	if spec.has("verge"):
		var nm: float = h.verge.get("near_min", 0.0); var fm: float = h.verge.get("far_max", 0.0)
		txt += ", vergence near min %.3f far max %.3f rad" % [nm, fm]
		if nm < 0.10 or fm > 0.03: _fail("J40 eyes", "vergence near %.3f (>= 0.10) far %.3f (<= 0.03) rad" % [nm, fm])
	if spec.has("stare"):
		var mn: int = h.micro1 - h.micro0
		txt += ", stare: %d micro-saccades, %d saccades, off the target max %.3f rad" % [mn, h.stare_sacc, h.stare_dev]
		if mn < 12 or h.stare_dev > 0.015 or h.stare_sacc > 3: _fail("J40 eyes", "stare: %d micro-saccades (>= 12), %d saccades (<= 3), %.3f rad off (<= 0.015)" % [mn, h.stare_sacc, h.stare_dev])
	return txt
# ---------------------------------------------------------------- head upgrade END
# ---------------------------------------------------------------- rest and ride (B48-B55: stool, bench, bunk, dolphin, manta, turtle, whale shark, humpback)
## Each case is a sequence of steps [phase, delay, action]: wait until the act is in 'phase' ("" = any, "free" = no
## activity) for 'delay' seconds, then do 'action' (sit: request the rest, stand / rise / release, ride: latch onto the
## creature, walk: walk off ahead, look: turn the camera while held). The camera follows her (no snaps when she is let go).
func _act_case(name: String, kind: String, p: Dictionary, dur: float, steps: Array, opts := {}) -> void:
	var o := opts.duplicate()
	o.act = true
	o.steps = steps
	_case(name, kind, p, dur, _act_input(steps, o), o)

func _act_input(steps: Array, o: Dictionary) -> Callable:
	var st := {"i": 0, "since": -1.0, "walk": false, "look": 0.0, "look_t": -1.0}
	return func(tt):
		var a = body.motor.act
		var sw = body.motor.swimmer
		while st.i < steps.size():
			var stp: Array = steps[st.i]
			var ph: String = stp[0]
			var ok: bool = ph == "" or (ph == "free" and not a.active()) or (a.active() and a.phase == ph)
			if not ok:
				st.since = -1.0
				break
			if st.since < 0.0: st.since = tt
			if tt - st.since < float(stp[1]): break
			var act: String = stp[2]
			var done := true
			match act:
				"sit": done = body.motor.request_rest(_rest_spec(o.rest)) or tt - st.since > float(stp[1]) + 1.0
				"stand": a.request_stand()
				"rise": a.request_rise()
				"release": a.release()
				"walk": st.walk = true
				"stop": st.walk = false
				"look": st.look_t = tt
				"ride":
					done = body.motor.request_ride(kit.rider)
					if not done and (o.get("refuse", false) or tt - st.since > float(stp[1]) + 1.2): done = true     # one try when it must refuse; else gave up (J17 judges)
					if done and not a.active(): rec.refused = a.refused
			if not done: break
			if act == "sit" and not a.active(): rec.refused = a.refused
			st.i += 1
			st.since = -1.0
		var yaw: float = sw.target_yaw
		var pitch: float = sw.target_pitch
		if a.active() and a.holding() and a.kind == "rest" and st.look_t >= 0.0:
			var lt: float = tt - st.look_t
			yaw = a.seat_yaw + 1.3 * sin(lt * 0.9)
			pitch = 0.35 * sin(lt * 0.6)
		var k = _pk(Vector2(0, 0.8) if st.walk else Vector2.ZERO, yaw, pitch)
		return k

func _rest_spec(which: String) -> Dictionary:
	var m: Dictionary = kit.markers
	match which:
		"stool": return {"kind": "stool", "seat": m.seat, "extent": Vector2(0.2, 0.2)}
		"bunk": return {"kind": "bunk", "seat": m.sit, "lie": m.lie, "pillow": m.pillow, "extent": Vector2(1.15, 1.15)}
	# bench seats: the bench runs x -0.8..0.8; her right (marker +X) is world -X
	var x: float = (m[which] as Transform3D).origin.x
	return {"kind": "bench", "seat": m[which], "extent": Vector2(0.8 - x, 0.8 + x)}

## Where she waits to latch, in the creature's frame where it will be at the request time: 0.75 of the reach from
## the grab station she comes at (front: the foremost station, from ahead and above; behind: the rearmost, from
## behind and above; side: the middle one, from its right flank), raised until her hanging body clears the creature.
## "far": straight ahead, out of reach. The request comes early (0.15 s) so the creature does not swim through her.
func _ride_place() -> void:
	var r: Dictionary = cur.opts.ride
	var rd = kit.rider
	var f: Dictionary = rd.frame_at(float(r.get("t_req", 0.15)) + 2.0 / tick)
	var xf: Transform3D = f.xform
	var L: float = rd.LENGTH
	var fr: String = r.get("from", "side")
	var off := Vector3(0, 0.5, -0.5 * L - 7.0)
	if fr != "far":
		var sl: Dictionary = rd.prof.slots
		var pick := ""
		for k in sl:
			var u: float = sl[k].body[0]
			if pick == "": pick = k
			var up: float = sl[pick].body[0]
			match fr:
				"front": if u < up: pick = k
				"behind": if u > up: pick = k
				"side": if absf(u - 0.5) < absf(up - 0.5): pick = k
		var bd: Array = sl[pick].body
		var bp := Vector3(bd[1] * L, bd[2] * L, (bd[0] - 0.5) * L)
		var dir: Vector3 = {"front": Vector3(0, 0.55, -0.83), "behind": Vector3(0, 0.55, 0.83), "side": Vector3(0.94, 0.35, 0)}[fr]
		if fr == "side" and bp.x < -0.01: dir.x = -dir.x
		var reach: float = {"manta": 3.6, "turtle": 2.65, "dolphin": 3.25}.get(String(rd.species), 4.0)
		off = bp + dir * (0.75 * reach)
		# clear of the body (sections and wings at rest): the eye 1.3 m above anything under it
		var half: float = 0.5 * L
		var top := 0.0
		for i in 9:
			var zz: float = off.z + (i - 4) * 0.15
			if absf(zz) < half + 0.3:
				top = maxf(top, rd.RADIUS * (0.45 if String(rd.prof.mode) == "flap" else 1.0) * 1.2)
		if String(rd.prof.mode) == "flap" and absf(off.x) < float(rd.prof.span) * 0.5 * rd.scale_k + 0.3: top = maxf(top, 0.25 * L)
		var over_wing: bool = String(rd.prof.mode) == "flap" and absf(off.x) < float(rd.prof.span) * 0.5 * rd.scale_k + 0.3
		if fr != "side" or absf(off.x) < rd.RADIUS * 1.6 + 0.4 or over_wing: off.y = maxf(off.y, top + 1.3)
	cur.p.start = xf * off - Vector3(0, 0.42, 0)     # the body origin (eye - 0.42 swimming)

func _define_act_cases() -> void:
	var stool := {"start": Vector3(0, 0.05, 2)}
	var sit_stand := [["", 0.3, "sit"], ["seated", 2.0, "look"], ["seated", 3.0, "stand"], ["free", 0.3, "walk"]]
	_act_case("B48a stool: walk up, turn, sit, stand, walk off", "stool", stool, 16.0, sit_stand, {"rest": "stool", "expect": ["sit", "seated", "stand", "handoff", "free"]})
	_act_case("B48b stool: sit and stand three times", "stool", stool, 30.0, [["", 0.3, "sit"], ["seated", 1.0, "stand"], ["free", 0.6, "sit"],
		["seated", 1.0, "stand"], ["free", 0.6, "sit"], ["seated", 1.0, "stand"]], {"rest": "stool", "expect": ["seated", "handoff", "free"], "count": {"sit": 3}})
	_act_case("B48c stool: bumped while seated", "stool", stool, 16.0, [["", 0.3, "sit"], ["seated", 6.0, "stand"]], {"rest": "stool", "hits": 0.6, "expect": ["seated", "free"]})
	_act_case("B48d stool: sit, then walk off at once", "stool", stool, 12.0, [["", 0.3, "sit"], ["seated", 0.0, "stand"], ["free", 0.0, "walk"]], {"rest": "stool", "expect": ["seated", "free"]})
	_act_case("B48e stool: from behind", "stool", {"start": Vector3(0.3, 0.05, -3.5)}, 18.0, sit_stand, {"rest": "stool", "expect": ["seated", "free"]})
	_act_case("B48f stool: from the side", "stool", {"start": Vector3(2.5, 0.05, -1.5)}, 18.0, sit_stand, {"rest": "stool", "expect": ["seated", "free"]})
	var bench := {"start": Vector3(0, 0.05, 2)}
	var i := 0
	for sn in ["seat_l", "seat_c", "seat_r"]:
		_act_case("B49%s bench %s: sit, look round, stand, walk off" % ["abc"[i], sn.substr(5)], "bench", bench, 16.0, sit_stand, {"rest": sn, "expect": ["seated", "free"]})
		i += 1
	_act_case("B49d bench from behind, right seat", "bench", {"start": Vector3(0.4, 0.05, -4.0)}, 20.0, sit_stand, {"rest": "seat_r", "expect": ["seated", "free"]})
	var bunk_seq := [["", 0.3, "sit"], ["lying", 1.5, "look"], ["lying", 5.0, "stand"], ["free", 0.3, "walk"]]
	_act_case("B50a bunk: sit on the edge, lie down, roll the head, get up, walk off", "bunk", {"start": Vector3(0, 0.05, 1)}, 22.0, bunk_seq,
		{"rest": "bunk", "expect": ["sit", "seated", "lie", "lying", "rise", "stand", "free"]})
	_act_case("B50b bunk under a low upper bunk (0.68 m clear)", "bunk", {"start": Vector3(0, 0.05, 1), "clear": 0.68}, 22.0, bunk_seq,
		{"rest": "bunk", "expect": ["seated", "lying", "free"]})
	_act_case("B50c bunk: bumped while lying", "bunk", {"start": Vector3(0, 0.05, 1)}, 18.0, [["", 0.3, "sit"], ["lying", 5.0, "stand"]],
		{"rest": "bunk", "hits": 0.7, "expect": ["lying", "free"]})
	# riding: the creature stand-ins on their loops (blockout/blockout_rider.gd)
	var sp_num := {"dolphin": 51, "manta": 52, "turtle": 53, "whale_shark": 54, "humpback": 55}
	for sp in ["dolphin", "manta", "turtle", "whale_shark", "humpback"]:
		var n := 0
		for fr in ["front", "side", "behind"]:
			_act_case("B%d%s ride %s: latch from the %s, ride, let go" % [sp_num[sp], "abc"[n], sp, fr], "ride", {"species": sp, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 12.0,
				[["", 0.15, "ride"], ["ride", 6.0, "release"]], {"ride": {"from": fr}, "expect": ["latch", "ride", "release", "free"]})
			n += 1
	_act_case("B51d ride dolphin round the whole loop (dive, turn, climb, turn)", "ride", {"species": "dolphin", "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 32.0,
		[["", 0.15, "ride"], ["ride", 27.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "release", "free"]})
	_act_case("B51e ride dolphin: let go at full speed in the dive", "ride", {"species": "dolphin", "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 9.0,
		[["", 0.15, "ride"], ["ride", 1.8, "release"]], {"ride": {"from": "behind"}, "expect": ["ride", "release", "free"]})
	_act_case("B51f ride dolphin: latch in the middle of a turn", "ride", {"species": "dolphin", "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 13.5,
		[["", 8.0, "ride"], ["ride", 2.5, "release"]], {"ride": {"from": "side", "t_req": 8.0}, "expect": ["ride", "free"]})
	_act_case("B52d ride manta: latch in a banked turn", "ride", {"species": "manta", "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 26.0,
		[["", 19.0, "ride"], ["ride", 3.5, "release"]], {"ride": {"from": "side", "t_req": 19.0}, "expect": ["ride", "free"]})
	_act_case("B51g dolphin at 0.35 scale (0.9 m): refused, swims on", "ride", {"species": "dolphin", "scale": 0.35, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 5.0,
		[["", 0.15, "ride"]], {"ride": {"from": "side"}, "refuse": true})
	_act_case("B53d turtle at 0.5 scale (0.55 m): refused", "ride", {"species": "turtle", "scale": 0.5, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 5.0,
		[["", 0.15, "ride"]], {"ride": {"from": "side"}, "refuse": true})
	_act_case("B53e turtle at 2.5 scale: grips too wide, refused", "ride", {"species": "turtle", "scale": 2.5, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 5.0,
		[["", 0.15, "ride"]], {"ride": {"from": "side"}, "refuse": true})
	_act_case("B53f turtle at 2.0 scale: rides", "ride", {"species": "turtle", "scale": 2.0, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 11.0,
		[["", 0.15, "ride"], ["ride", 5.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "free"]})
	_act_case("B54d whale shark at 2.0 scale (20 m): rides", "ride", {"species": "whale_shark", "scale": 2.0, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 11.0,
		[["", 0.15, "ride"], ["ride", 5.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "free"]})
	_act_case("B52e manta at 2.0 scale: held on its broad back, rides", "ride", {"species": "manta", "scale": 2.0, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 11.0,
		[["", 0.15, "ride"], ["ride", 5.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "free"]})
	_act_case("B51h dolphin at 1.6 scale: rides", "ride", {"species": "dolphin", "scale": 1.6, "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 11.0,
		[["", 0.15, "ride"], ["ride", 5.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "free"]})
	_act_case("B51i dolphin out of reach: refused, swims on", "ride", {"species": "dolphin", "start": Vector3.ZERO, "mode": Motor.Mode.SWIM}, 4.0,
		[["", 0.15, "ride"]], {"ride": {"from": "far"}, "refuse": true})

const HAND_GRIP := 0.02        # m: the project's hand-contact ceiling
const REST_FOOT_DRIFT := 0.01

func _check_act(p: Dictionary, _dt: float) -> void:
	var a = body.motor.act
	if not rec.has("act"): rec.act = {"phases": [], "grip": 0.0, "cre_pen": {}, "foot": {}, "cre_worst": 0.0, "drift": 0.0, "sits": 0}
	var ra: Dictionary = rec.act
	var ph: String = a.phase if a.active() else "free"
	if ra.phases.is_empty() or ra.phases[-1] != ph:
		ra.phases.append(ph)
		if ph == "sit": ra.sits += 1
	# J14 grip
	if a.active() and a.kind == "ride" and a.phase == "ride":
		for side in ["L", "R"]:
			var nm: String = a._mk(a.slot, "hand_l" if side == "L" else "hand_r")
			var g: Vector3 = a.rider.marker(nm).origin
			var palm: Vector3 = (p["hand" + side + "Mat"] as Transform3D) * Vector3(0, 0.040, 0)
			var e := palm.distance_to(g)
			ra.grip = maxf(ra.grip, e)
			if e > HAND_GRIP: _fail("J14", "palm%s %.0f mm off its grip" % [side, e * 1000.0])
	# J15 creature: spheres against the stand-in's real meshes
	if kit.get("rider") != null:
		var samples := [["head", p.headMat * rig.head_pt(Vector3(0, 0.10, 0)), 0.095 * rig.head_scale], ["chest", p.chestPos, 0.08], ["pelvis", p.pelvisPos, 0.08]]
		for side in ["L", "R"]:
			var arm2: Dictionary = p["arm" + side]
			var lg2: Dictionary = p["leg" + side].ik
			samples.append(["uparm" + side, arm2.root.lerp(arm2.mid, 0.6), 0.032])
			samples.append(["forearm" + side, arm2.mid.lerp(arm2.eff, 0.5), 0.025])
			samples.append(["hand" + side, (p["hand" + side + "Mat"] as Transform3D) * Vector3(0, 0.05, 0), 0.03])
			samples.append(["thigh" + side, lg2.root.lerp(lg2.mid, 0.5), 0.048])
			samples.append(["knee" + side, lg2.mid, 0.038])
			samples.append(["shin" + side, lg2.mid.lerp(lg2.eff, 0.5), 0.034])
			samples.append(["foot" + side, (p["leg" + side].finMat as Transform3D) * Vector3(0, 0.08, -0.02), 0.03])
		var shapes := _creature_shapes(kit.rider)
		for smp in samples:
			var key: String = smp[0]
			var grip_part: bool = key.begins_with("hand") or key.begins_with("forearm")
			var depth := _creature_depth(shapes, smp[1], smp[2] - PEN_MARGIN, grip_part)
			ra.cre_worst = maxf(ra.cre_worst, depth)
			if depth > 0.0:
				ra.cre_pen[key] = ra.cre_pen.get(key, 0) + 1
				if ra.cre_pen[key] == PEN_RUN: _fail("J15", "%s inside the creature (%.0f mm)" % [key, depth * 1000.0])
			else:
				ra.cre_pen[key] = 0
	# J16 resting feet
	if a.active() and a.phase in ["seated", "lying"]:
		for side in ["L", "R"]:
			var ank: Vector3 = p["leg" + side].ik.eff
			var k2: String = a.phase + side
			if not ra.foot.has(k2): ra.foot[k2] = ank
			var d: float = ank.distance_to(ra.foot[k2])
			ra.drift = maxf(ra.drift, d)
			if d > REST_FOOT_DRIFT: _fail("J16", "%s foot%s drifted %.0f mm" % [a.phase, side, d * 1000.0])
	else:
		ra.foot = {}

## The creature stand-in's visible solids: [kind, inverse transform, transform, size] for its ellipsoids and boxes
func _creature_shapes(rd) -> Array:
	var out := []
	var stack: Array = [rd]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is MeshInstance3D and n.visible:
			var gt: Transform3D = (n as MeshInstance3D).global_transform
			if n.mesh is SphereMesh: out.append(["ell", gt.affine_inverse(), gt, (n.mesh as SphereMesh).radius])
			elif n.mesh is BoxMesh: out.append(["box", gt.affine_inverse(), gt, (n.mesh as BoxMesh).size])
			elif n.mesh is CapsuleMesh: out.append(["cap", gt.affine_inverse(), gt, Vector2((n.mesh as CapsuleMesh).radius, (n.mesh as CapsuleMesh).height)])
	return out

## How deep a sphere (c, r) reaches into the stand-in (> 0 overlaps). Boxes are fins / wings / pads: skipped for
## the parts that hold them.
func _creature_depth(shapes: Array, c: Vector3, r: float, grip_part: bool) -> float:
	var best := -INF
	for sh in shapes:
		var q: Vector3 = (sh[1] as Transform3D) * c
		var gt: Transform3D = sh[2]
		match sh[0]:
			"ell":
				var rad: float = sh[3]
				var L := q.length()
				var dir := q / L if L > 1e-6 else Vector3.UP
				var R: float = (gt.basis * (dir * rad)).length()       # the ellipsoid's radius toward the point (world)
				var dw: float = (gt.basis * q).length()                # the point's distance from the centre (world)
				best = maxf(best, R + r - dw)
			"box":
				if grip_part: continue
				var hs: Vector3 = sh[3] * 0.5
				var dq := q.abs() - hs
				var outside := Vector3(maxf(dq.x, 0), maxf(dq.y, 0), maxf(dq.z, 0)).length()
				var inside := minf(maxf(dq.x, maxf(dq.y, dq.z)), 0.0)
				best = maxf(best, r - (outside + inside))
			"cap":
				var rr: float = sh[3].x
				var hh: float = maxf(0.0, sh[3].y * 0.5 - rr)
				var cc := Vector3(0, clampf(q.y, -hh, hh), 0)
				best = maxf(best, rr + r - (q - cc).length())
	return best

func _act_end() -> String:
	var ra: Dictionary = rec.get("act", {"phases": [], "grip": 0.0, "cre_worst": 0.0, "drift": 0.0, "sits": 0})
	if cur.opts.get("refuse", false):
		if ra.phases.has("latch") or ra.phases.has("sit"): _fail("J17", "should have been refused, went %s" % ",".join(ra.phases))
		elif rec.get("refused", "") == "": _fail("J17", "no refusal recorded")
	else:
		var want: Array = cur.opts.get("expect", [])
		var at := 0
		for ph in ra.phases:
			if at < want.size() and ph == want[at]: at += 1
		if at < want.size(): _fail("J17", "never reached '%s' (went %s)" % [want[at], ",".join(ra.phases)])
		var cnt: Dictionary = cur.opts.get("count", {})
		if cnt.has("sit") and ra.sits < cnt.sit: _fail("J17", "sat %d times, wanted %d" % [ra.sits, cnt.sit])
	return ", grip %.0f mm, creature %.0f mm, rest foot drift %.0f mm%s, phases %s" % [maxf(0.0, ra.grip) * 1000.0, maxf(0.0, ra.cre_worst) * 1000.0,
		ra.drift * 1000.0, (", refused: " + rec.refused) if rec.get("refused", "") != "" else "", ",".join(ra.phases)]

var _trf: FileAccess
func _trace_arm(p: Dictionary) -> void:
	if _trf == null: _trf = FileAccess.open(OS.get_environment("BS_TRACE"), FileAccess.WRITE)
	var sk: Dictionary = p.skel
	var ch: Basis = (sk.spine_03 as Transform3D).basis.orthonormalized()
	var line := "%.4f" % t
	for sd in ["l", "r"]:
		var E: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
		var H: Vector3 = (sk["hand_" + sd] as Transform3D).origin
		var S_: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
		var f := ch.inverse() * (H - E).normalized()
		line += " %.4f %.4f %.4f %.2f" % [f.x, f.y, f.z, _flex(S_, E, H)]
	_trf.store_line(line)
	_trf.flush()

# ---------------------------------------------------------------- limb reflexes BEGIN (J50-J56, cases B90-B98)
## core/m04_body/limb_reflex.gd under character_brain.gd reflex_gate (see body_rig "limb reflexes").
##  J50 contact    while a hand reflex says its palm is on a surface, the palm's contact patch on the drawn skeleton (its
##                 lowest pad: the pads under the four knuckles and the two at the heel, on the palm's skin, RF_PALM_PADS)
##                 is within RF_CONTACT (2 cm) of the surface (a hand on its fingertips: its fingertip pads, NT_TIP); whenever a hand reflex has
##                 any weight, no point of the palm or fingers, nor the wrist or elbow, is inside rock
##  J51 weights    every reflex weight stays in 0..1 and changes no faster than its cap (hands RF_W_RATE, toe / stumble
##                 RF_FOOT_RATE, the swim fold RF_FOLD_RATE per second): no step, ever; and passes J11 (no shake)
##  J52 suppressed while the brain holds the reflexes back (seated, lying, riding, an interact focus, the light button,
##                 the stroke), no hand weight grows, and after RF_SUP_GRACE it is under 0.01; cases "reflex_off": every
##                 hand weight under 0.01 the whole case
##  J53 jitter     the drawn hand (position and palm direction) passes J11 while a reflex moves it
##  J54 outcome    each expected reflex [side, kind, by t] reaches weight 0.5 by then (swim_touch: or a hand trails on it) (onsets and contact points are
##                 written to --out so tests/compare_reflex.py can hold 20 Hz to 120 Hz; a peak is where the hand went:
##                 a palm where it first lands, in the world and against her shoulder, a balance / catch / stumble hand
##                 against her shoulder RF_POSE_AT after its onset)
##  J55 toes       ("toes" cases) walking, no point of either sole plate or the toe's tip is more than RF_TOE_SINK (5 mm)
##                 inside rock 2 ticks running (a lip's face as much as the ground)
##  J56 rates      (tests/compare_reflex.py on the --out files) at 20 and 120 Hz the same reflexes, starting within 0.15 s,
##                 landing within 3 cm
## Planted faults: --fault reflexpop (weights skip their spring: J51), --fault palm (the palm aimed 3 cm into the surface:
## J50), --fault leak (the brain's suppression ignored: J52).
const RF_CONTACT := 0.02
## (Route A lever 1c) J50 measures the palm where it touches, not a point a fixed share of the hand from the wrist. Lever
## 1b measured RF_PALM (Thalassa's palm centre, 0.045 along her 0.063 palm, carried to 0.062 along the measured 0.086 palm):
## a point that moves with the hand's length, 0.088 m behind the fingertips the unloading heel tilts about, so it read
## 24 mm on the longer hand and the gate was scaled to 29 mm, past Gary's bar (hands within 2 cm of what they touch). The
## palm's contact patch is its lowest pad: the pads under the knuckles (hand_rig's measured knuckles, on the palm's skin)
## and the heel's two; the gate is RF_CONTACT for every touch again.
static var RF_PALM_PADS: Array = _palm_pads()
static func _palm_pads() -> Array:
	var pz: float = BodyLengths.hand_pt(Vector3(0, 0, -0.016)).z
	var out := []
	for f in HandRig.finger_table(BodyLengths.values()):
		out.append(Vector3((f[1] as Vector2).x, (f[1] as Vector2).y, pz))
	out.append(BodyLengths.hand_pt(Vector3(0.012, 0.012, -0.016)))
	out.append(BodyLengths.hand_pt(Vector3(-0.012, 0.012, -0.016)))
	return out
## m: the palm's contact patch off the surface (its lowest pad; 0 if any pad is inside)
func _palm_off(hx: Transform3D) -> float:
	var best := INF
	for q in RF_PALM_PADS:
		var pq: Vector3 = hx * q
		if wq.point_solid(pq): return 0.0
		var hit: Dictionary = wq.nearest_surface(pq, 0.08)
		if not hit.is_empty(): best = minf(best, float(hit.dist))
	return best
# J57 (lever 5 critique, fault 6): a swimming hand on the seabed is a brush, not a strut (Abzu: a hand trailing or
# stroking the sand at a shallow angle, at glide speed). Each touch: the palm comes down at RF_BRUSH_VIN or slower, the
# shoulder-to-wrist line RF_BRUSH_PLUMB or more off the sand's normal, off again within RF_BRUSH_T, and no other palm
# touch on the seabed for RF_BRUSH_GAP after it. Measured from the drawn palm, whatever placed it
const RF_BRUSH_VIN := 0.30
const RF_BRUSH_PLUMB := 45.0
## r4 R4: the brush arm long, its elbow at most RF_BRUSH_ELBOW on the sand; after it, its wrist rises at most RF_BRUSH_RISE
## over its height as it left the sand before the arm is the swim arm's again (reflex weight under 0.02)
const RF_BRUSH_ELBOW := 50.0
const RF_BRUSH_RISE := 0.060
const RF_BRUSH_REV := 0.010   # m (r5 fault 5: after the brush the wrist went 0, 67, 45, 100 mm: turns of 22 and 55 mm; a slow hover hand-back drifts 5 mm)
const RF_BRUSH_T := 0.50
const RF_BRUSH_GAP := 3.0
# and the tactile touch's resting palms (rethink lever 2: slow near the sand, a hand rests on it): down at RF_BRUSH_VIN or
# slower, no slide over the sand past RF_TOUCH_SLIDE while resting, the arm RF_BRUSH_PLUMB or more off plumb unless she
# is still (under RF_TOUCH_STILL), off the sand by RF_TOUCH_V or RF_TOUCH_STICK after the stick is pushed
const RF_TOUCH_SLIDE := 0.01
const RF_REPLACE := 0.0025
const RF_TOUCH_STILL := 0.06
const RF_TOUCH_V := 0.35
## (natural critique r2 T1: she pushes off her palms; they hold the sand through m02's fingertip push, then peel one by one:
## counted from the push's end, the second hand 0.10-0.25 s after the first, each heel first. Was 0.20 from the stick, which
## encoded the palms springing off before the push)
const RF_TOUCH_STICK := 0.45
const RF_POSE_AT := 0.25     # s after a balance / catch / stumble onset its hand's place is taken (J56)
const RF_W_RATE := 5.3
const RF_FOOT_RATE := 12.5
const RF_FOLD_RATE := 40.0
const RF_SUP_GRACE := 0.6
## (model-agnostic) a case that says "in_reach" holds the reflexes back with something to reach for: over the act a hand
## senses a surface within its reach (limb_reflex out.sensed) for at least RF_SUP_REACH s in all (a touch's notice, 0.22-0.35
## s, and the start of its weight). ROOT of the planted fault "leak" passing B97 on the Route A body: the fault let only
## the right hand go, and on this body the bunk leaves the right hand nothing for long enough (the upper bunk is within
## its 0.84 of an arm for 0.2 s as she lies down and 0.2 s as she rises: an arm of 0.424 m, Thalassa's was 0.473) while
## her left hand has the pillow's side beside it (0.6 of an arm) for the 4 s she lies there. The fault now lets either
## hand go, as a real leak would, and a body or a bunk that leaves neither hand anything fails here instead of passing
## with nothing tested
const RF_SUP_REACH := 0.5
const RF_TOE_SINK := 0.005
static var RF_PALM: Vector3 = BodyLengths.hand_pt(Vector3(0, 0.045, -0.016))     # (Route A lever 1: Thalassa's hand's points on the measured hand)
# J78 natural touch (see the header)
const NT_VREACH := 0.9
const NT_TILT_30 := 10.0
const NT_FLAT := 3.0
const NT_ROLL_MIN := 0.15
const NT_EASE := 1.6
const NT_LOWER := Vector2(0.25, 0.5)
const NT_GIVE := 4.0
const NT_ELBOW := 45.0
const NT_OUT := 0.03
const NT_ANG := Vector2(62.0, 78.0)
const NT_LAG := 0.12
const NT_STILL := 0.02
const NT_HEAD := 8.0
## (the head's turn is reported, not yet gated: hovering, the swim head takes its own look-about (body_rig sa_gaze, lk_w)
## over the brain's gaze and so over the reflex glance; the motion thread owns that code and turns this on with the fix)
const NT_HEAD_GATE := true
const NT_DROP := 0.05
## r2 T1 push off (B91c swim-off): each resting palm stays within NT_DOWN of the sand until her chest has risen NT_RISE, the
## elbows extend NT_EXT deg or more while it pushes, the first palm leaves NT_PEEL s or more before the second, no wrist is
## more than NT_WRIST_UP over the sand before her speed passes 0.10 m/s, and a wrist leaves at NT_PEEL_V or slower against
## its shoulder over its first 0.15 s off the sand
## (arms apart NT_ANG_DIFF is reported, not gated: with both shoulders at one height the angle off plumb follows from the
## arm's reach alone, 62-78 deg for a long arm, so two long arms cannot lie 5 deg apart unless her trunk rolls a little onto
## the palm that takes her, m02 SUP, the motion thread's)
const NT_DOWN := 0.005
const NT_RISE := 0.015               # m: (r8 push: 0.005 -> 0.015) the push starts before the peel: most of its 20-25 mm is up before the first palm leaves (B91c/B91d 21-23 mm at 20-120 Hz; the old ~11 mm push read 10.5-11.2)
const NT_EXT := 8.0                   # deg: (r8 push) kept at 8 though the push now opens the elbows 15-18 deg: the headroom is the shoulder girdle's share to come (fingers_spine s2_trunk), which takes its protraction out of the elbows
const NT_PEEL := 0.10
## (Route A lever 1b) a fingertip hand's wrist rides TOUCH_TIP x sin(tilt) over the sand (limb_reflex: wrist to fingertips,
## Thalassa 0.106 m, her wrists up 61-77 mm in B91c/B91d against 80); on the measured hand (0.150 m: x1.41; 81-103 mm) the
## same tilt puts the wrist higher in proportion, so the limit is Thalassa's 80 mm on her hand, in proportion to the hand
## (lever 1c review: kept. This gate is about the wrist, not the palm's contact: its fingertips stay on the sand, J50's
## NT_TIP, and the wrist stands TOUCH_TIP sin(tilt) over them, the hand's length times an angle the reflex sets. The angle
## is what tells an early lift from a resting hand; on this hand the same angle is 1.41x the height)
static var NT_WRIST_UP: float = 0.08 * BodyLengths.hand_pt(Vector3(0, 0.106, 0)).y / 0.106
const NT_PEEL_V := 0.5
## r2 T2 light rest (both hands down): no two palms flat (under NT_FLAT) together for more than NT_BOTH_FLAT s; each
## resting hand re-grips (its tilt moves NT_REGRIP_TILT deg, or its fingertips lift NT_REGRIP_LIFT) at least every
## NT_REGRIP_GAP s; its wrist bend moves NT_WBEND deg or more in every 2 s; the two arms lie NT_ANG_DIFF deg apart off plumb
const NT_BOTH_FLAT := 1.0
const NT_REGRIP_TILT := 3.0
const NT_REGRIP_LIFT := 0.003
const NT_REGRIP_GAP := 2.5
const NT_WBEND := 4.0
const NT_ANG_DIFF := 5.0
## r3 (natural_critique_r3.md) R1 swim-off on the drawn skeleton, whatever the reflex weight: from the first palm's peel to
## NT_SO_T after the last, once she passes NT_SO_V every forearm NT_SO_FORE deg or more off plumb and every wrist NT_SO_WRIST
## or more over the sand; no elbow over NT_SO_ELBOW in the NT_SO_EL_T after its fingertips leave; a peeled wrist travels on
## along her heading NT_SO_FWD of her chest's travel or more over the NT_SO_FWD_T after it leaves
const NT_SO_T := 1.0
const NT_SO_V := 0.3
const NT_SO_FORE := 40.0
const NT_SO_WRIST := 0.150
const NT_SO_ELBOW := 70.0
const NT_SO_EL_T := 0.5
const NT_SO_FWD := 0.5
const NT_SO_FWD_T := 0.2
## R3 rest: NT_REGRIP_TILT / NT_REGRIP_GAP above (3 deg or 3 mm every 2.5 s); a fingertip hand's tilt never within
## NT_TIP_STILL deg for more than NT_TIP_STILL_T s; each resting hand creeps NT_CREEP over its rest (2 s or more down); the
## arms NT_ANG_DIFF apart on all but NT_ANG_LOW of the ticks both are down
const NT_TIP_STILL := 0.2
const NT_TIP_STILL_T := 1.0
const NT_CREEP := Vector2(0.003, 0.020)
## r5 fault 4 (ceiling_critique_r5.md): at rest the wrists at most NT_REST_SPAN apart across her trunk (shoulders 0.24 m),
## neither more than NT_REST_SIDE off her midline (it had 0.54 m and 0.31 m)
const NT_REST_SPAN := 0.40
const NT_REST_SIDE := 0.20
const NT_ANG_LOW := 0.10
## R5 push: while push_hold, a flat palm's roll NT_PUSH_ROLL or more; no wrist moves NT_PUSH_BACK or more down into the
## sand in one 30 Hz frame from the push's start to NT_SO_EL_T after it leaves
const NT_PUSH_ROLL := 0.9
## (Route A lever 1b) in the push a fingertip hand's wrist rides its tilt about the fingertips (TOUCH_TIP x the angle):
## Thalassa's 5 mm on her 0.106 m mitt, in proportion on the measured hand (0.150 m; B91d's tip wrist 4.7 mm before, 6.7)
## (lever 1c review: kept. Its most, 7.06 mm at 120 Hz in B91d, the same at 56410e0, is the fingertip hand the tick it lets
## go: its tilt steps 0.015 rad (rg_dip eased 0.095 -> 0.053, x TOUCH_TIP_SWAY) about its fingertips, so its wrist moves
## TOUCH_TIP x that angle: wrist to fingertip, the hand's length)
static var NT_PUSH_BACK: float = 0.005 * BodyLengths.hand_pt(Vector3(0, 0.106, 0)).y / 0.106
const NT_PEEL_END := 0.05
## R6: the tilt varies NT_LOWER_TILT deg or more through the lowering
const NT_LOWER_TILT := 3.0
## r4 (natural_critique_r4.md): R2 in the NT_FLICK_T after a hand's fingertips leave, its elbow reverses by more than
## NT_FLICK_REV deg at most once, and turns no faster than NT_FLICK_RATE deg/s while the reflex weight is over 0.1;
## R6 a carried hand's palm angle changes NT_CARRY_TILT deg or more over its first NT_CARRY_WIN off the sand, and the two
## hands' re-grip lifts (fingertips NT_LIFT_ON up) start NT_LIFT_APART s or more apart; R5 on the way down (reflex weight
## over 0.5, fingertips over 8 mm) no fingertip height held within NT_PARK for more than NT_PARK_T, and the hand's tilt
## changes no faster than NT_AIR_TILT deg/s (over 0.1 s)
const NT_FLICK_T := 0.6
const NT_FLICK_REV := 5.0
const NT_FLICK_RATE := 150.0
const NT_CARRY_TILT := 5.0
const NT_CARRY_WIN := 0.4
const NT_LIFT_ON := 0.002
const NT_LIFT_APART := 0.4
const NT_PARK := 0.005
const NT_PARK_T := 0.25
const NT_AIR_TILT := 60.0
## m02's fingertip push under way
func _nt_push_on(sw) -> bool:
	var pt = sw.get("push_t")
	if pt != null: return float(pt) > 0.0
	var p2 = sw.get("_push_t")
	return p2 != null and float(p2) >= 0.0
static var NT_TIP: Vector3 = BodyLengths.hand_pt(Vector3(0, 0.106, -0.016))     # (the fingertips on the palm's side: 5 mm off the sand flat, as the palm)
const RF_HAND_PTS := [Vector3(0, 0.045, -0.014), Vector3(0, 0.106, -0.008), Vector3(0.024, 0.04, -0.011), Vector3(-0.024, 0.04, -0.011),
	Vector3(0, 0.0, -0.010), Vector3(0, 0.04, 0.008)]

func _rf_cases() -> void:
	var swim := Motor.Mode.SWIM
	_case("B90 reflex: swim slowly along a rock wall, hover by it, swim on", "swim_wall", {"start": Vector3(0.58, -8, 6), "mode": swim}, 14.0,
		func(tt): return _pk(Vector2(0, 0.35) if (tt < 5.0 or tt >= 9.0) else Vector2.ZERO), {"reflex": {"expect": [["R", "swim_touch", 7.0]]}, "film_dir": Vector3(-0.45, 0.9, 0.9), "film_world": true})
	_case("B91 reflex: swim low over the seabed, settle, glide", "pool", {"start": Vector3(0, -18.0, 0), "mode": swim}, 20.0,     # (lever 5 round 2: 12 -> 16 s: the fold waits for her coast (m02 TRIM_FOLD_V), and the trim's rest 12-16 s needs room for the fin flutter every 2-4 s; hover legs: 16 -> 20 s, her trailing legs brake her coast less than the frog trim's shins did, so she is at rest from ~16 s: rest 16-20 s)
		func(tt):
			var k = _pk(Vector2(0, 0.3) if (tt >= 4.0 and tt < 8.0) else Vector2.ZERO, 0.0, -0.3)
			# (lever 5) L2 half pressed, as the game reads it (adapters/godot/input_reader.gd: descend_amount is the shaped
			# trigger and descend is only true past 0.5 of it). The case set descend = true with descend_amount 0.5, which
			# the game never sends: descend true made the motor's dive a full one (player_motor input_from_packet)
			k.descend_amount = 0.5 if tt < 4.0 else 0.0; k.descend = k.descend_amount > 0.5
			# (lever 5) she levels off over the sand and hovers a forearm off it (m02, the floor she sees): no hand, knee or
			# toe on the sand at the level-off and her hands 15 cm or more off it at rest (the descent's checks, J71
			# GATED_DESCENT). Round 8 expected a palm on the sand by 9 s: her body had sunk onto it. The seabed's touch is
			# B91b's (the descend button held over the sand: she skims it)
			return k, {"reflex": {"expect": []}, "hover_legs": HL_B91})
	# (lever 5) the descend button held over the sand: she dives, levels off and skims it (m02 FLOOR_SKIM), and her near
	# hand rests on it; let go, she rises a hand's breadth into her hover and the hand comes away
	_case("B91b reflex: hold descend over the seabed, skim it, let go", "pool", {"start": Vector3(0, -18.0, 0), "mode": swim}, 11.0,
		func(tt):
			var k = _pk(Vector2.ZERO, 0.0, -0.3)
			k.descend_amount = 0.5 if tt < 8.5 else 0.0; k.descend = k.descend_amount > 0.5
			return k, {"reflex": {"expect": [["any", "swim_touch", 8.0]]}})
	# (rethink L1, Gary 11 Dec: contact is sensed, not scripted; lever 5 r3's settle onto the knees is retired) slow near
	# the sand: a slow approach down to it (the descend button lightly held, B91C_DESC: a slow head-first descent at
	# 0.6 m/s), the stick let go; she glides onto the skim and slows over the sand, the button still held, then lets it
	# go and swims off. J73 (B91C_*): no limb whip against her pelvis, no one-tick pops, no half-trim after the let-go
	_case("B91c reflex: slow near the sand with descend held, let go, swim off", "pool", {"start": Vector3(0, -18.0, 0), "mode": swim}, B91C_END,
		func(tt):
			var k = _pk(Vector2(0, 0.6) if tt >= B91C_SWIM else Vector2.ZERO, 0.0, -0.3 if tt < B91C_SWIM else 0.0)
			k.descend_amount = B91C_DESC if tt < B91C_LETGO else 0.0; k.descend = false
			return k, {"reflex": {"expect": []}, "seabed": {"letgo": B91C_LETGO, "stick": B91C_SWIM}, "hover_legs": HL_B91C, "living": B91C_SWIM})
	# ... and she swims off with the stick while still holding the button
	_case("B91d reflex: slow near the sand with descend held, swim off with it still held", "pool", {"start": Vector3(0, -18.0, 0), "mode": swim}, B91C_END,
		func(tt):
			var k = _pk(Vector2(0, 0.6) if tt >= B91C_LETGO else Vector2.ZERO, 0.0, -0.3 if tt < B91C_LETGO else 0.0)
			k.descend_amount = B91C_DESC; k.descend = false
			return k, {"reflex": {"expect": []}, "seabed": {"letgo": -1.0, "stick": B91C_LETGO}})
	# (lever 5 round 2; critique_descent fault 3: let go 1.0-1.4 m over the sand she froze in a crooked half-trim, trunk 54-60
	# deg off plumb with her knees bent, from 5 s to 12 s) let go of L2 at 2.6, 2.9 and 3.3 s, out of the tip and the dive
	# at the heights players let go at: within LETGO_SETTLE s she is in a clean float (trunk LETGO_FLOAT deg or less off
	# plumb) or a clean trim (LETGO_TRIM or more), and never held between LETGO_BAND for more than LETGO_HOLD s
	for tg in [2.6, 2.9, 3.3]:
		_case("B91x%d reflex: let go of the descend button at %.1f s" % [int(round(tg * 10.0)), tg], "pool", {"start": Vector3(0, -18.0, 0), "mode": swim}, 9.0,
			func(tt):
				var k = _pk(Vector2.ZERO, 0.0, -0.3)
				k.descend_amount = 0.5 if tt < tg else 0.0; k.descend = false
				return k, {"reflex": {"expect": []}, "letgo": tg})
	_case("B92 reflex: walk up to a wall and stop, turn along it", "wall", {"start": Vector3(-1.2, 0.05, 0)}, 12.0,
		func(tt): return _pk(Vector2(0, 0.5) if tt < 2.75 else Vector2.ZERO, -PI * 0.5 + (clampf((tt - 6.5) * 0.8, 0.0, 0.9) if tt > 6.5 else 0.0)),
		{"reflex": {"expect": [["L", "wall_touch", 5.0], ["R", "wall_touch", 8.5]]}, "film_dir": Vector3(-0.35, -1.0, 0.15)})
	_case("B93 reflex: duck under a low ceiling, stop under it, walk on", "overhang", {"h": 1.50, "start": Vector3(0, 0.05, 4.5)}, 12.0,
		func(tt): return _pk(Vector2(0, 0.5) if (tt < 3.6 or tt >= 8.0) else Vector2.ZERO), {"reflex": {"expect": [["any", "ceiling_brace", 7.0]]}, "film_dir": Vector3(0.6, -0.8, 0.04)})
	_case("B94 reflex: walk off a 1.3 m ledge, hard landing", "drop", {"h": 1.3, "start": Vector3(0, 1.35, -0.6)}, 6.0,
		func(tt): return _pk(Vector2(0, 0.7) if tt < 2.5 else Vector2.ZERO), {"reflex": {"expect": [["both", "balance", 3.5], ["both", "catch", 4.0]]}, "toes": true, "film_dir": Vector3(0.62, 0.78, 0.12)})
	_case("B95 reflex: walk over a 6 cm lip", "lip", {"h": 0.06, "start": Vector3(0, 0.05, 0.8)}, 6.0,
		func(_tt): return _pk(Vector2(0, 0.8)), {"reflex": {"expect": [["any", "toe_clear", 4.0]]}, "toes": true})
	# (the toe clearance lifts the swing foot over the lip, so a real catch is rare by design: the catch is put in as
	# the trailing foot crosses the lip, and the arms and the swing feet must answer it as smoothly at every rate)
	_case("B98 reflex: stumble on a lip (a toe catch put in mid-step)", "lip", {"h": 0.06, "start": Vector3(0, 0.05, 0.8)}, 6.0,
		func(_tt): return _pk(Vector2(0, 0.8)), {"reflex": {"trip": 2.6, "expect": [["both", "stumble", 3.2]]}, "toes": true})
	if OS.has_environment("RF_LIPS"):
		for hh in [0.07, 0.12, 0.18]:
			for run in [false, true]:
				_case("B99 lip %d cm %s" % [int(hh * 100), "run" if run else "walk"], "lip", {"h": hh, "start": Vector3(0, 0.05, 1.6 if run else 0.8)}, 5.0,
					func(_tt): var k = _pk(Vector2(0, 1.0 if run else 0.8)); k.thrust = 1.0 if run else 0.0; return k, {"toes": true, "reflex": {}})
	_act_case("B96 reflex: riding a dolphin, reflexes off", "ride", {"species": "dolphin", "start": Vector3.ZERO, "mode": swim}, 12.0,
		[["", 0.15, "ride"], ["ride", 6.0, "release"]], {"ride": {"from": "side"}, "expect": ["ride", "release", "free"], "reflex": {"off_act": true}})
	_act_case("B97 reflex: seated and lying under a low upper bunk, reflexes off", "bunk", {"start": Vector3(0, 0.05, 1), "clear": 0.68}, 16.0,
		[["", 0.3, "sit"], ["lying", 3.0, "stand"]], {"rest": "bunk", "expect": ["seated", "lying", "free"], "reflex": {"off_act": true, "in_reach": true}})

func _rf_check(p: Dictionary, dt: float) -> void:
	var o: Dictionary = rig.reflex_out
	if o.is_empty() or dt <= 0.0: return
	var spec: Dictionary = cur.opts.get("reflex", {})
	if not rec.has("rf"):
		rec.rf = {"onset": {}, "peak": {}, "peak_rel": {}, "prev": {}, "sup_t": 0.0, "sup_reach": 0.0, "d_max": 0.0, "touch_ticks": 0, "pen_run": {}, "toe_run": {}, "max_w": 0.0}
	var rf: Dictionary = rec.rf
	if spec.has("trip") and t >= float(spec.trip) and not rf.has("tripped") and rig.reflex != null:
		rig.reflex.stumble(1.0)
		rf.tripped = true
	var sk: Dictionary = p.get("skel", {})
	var any_w := 0.0
	for k in ["L", "R"]:
		var h: Dictionary = o[k]
		var w: float = h.w
		any_w = maxf(any_w, w)
		var sd: String = k.to_lower()
		if sk.is_empty(): continue
		var hx: Transform3D = sk["hand_" + sd]
		# J50: on the surface while touching, never inside it
		if h.contact:
			# (a hand on its fingertips only, limb_reflex tip, touches with them: its palm rides ~2-3 cm up, r3 R3)
			var d: float
			if bool((o[k] as Dictionary).get("tip", false)):
				var pc: Vector3 = hx * NT_TIP
				var hit: Dictionary = wq.nearest_surface(pc, 0.08)
				d = hit.dist if not hit.is_empty() else INF
				if wq.point_solid(pc): d = 0.0
			else: d = _palm_off(hx)
			rf.d_max = maxf(rf.d_max, d); rf.touch_ticks += 1
			if d > RF_CONTACT: _fail("J50 contact", "%s palm %.0f mm off the surface it touches (%s)" % [k, d * 1000.0, h.kind])
		if w > 0.01:
			var inside := ""
			for q in RF_HAND_PTS:
				if wq.point_solid(hx * q): inside = "palm/fingers"; break
			if inside == "" and wq.point_solid((sk["lowerarm_" + sd] as Transform3D).origin): inside = "elbow"
			rf.pen_run[k] = (int(rf.pen_run.get(k, 0)) + 1) if inside != "" else 0
			if rf.pen_run[k] >= 2: _fail("J50 inside", "%s %s inside rock (%s, w %.2f)" % [k, inside, h.kind, w])
			# J53: the drawn hand while a reflex moves it
			_jitter(prev.jit, "reflex hand" + k, hx.origin, JIT_AMP)
			_jitter(prev.jit, "reflex palm" + k, hx.basis.z.normalized(), JIT_AMP_DIR)
		# (29 Dec 2026, Gary: "hand should only reach forward when stopping or almost stopping. otherwise it looks more natural for the hand the be behind, trailing, feeling, as she cruises along a surface."
		# skimming the sand she feels it with the hand that trails, feel_along.gd: lying on it, that is her touch)
		if _trails_on(k) and float(rig.along.palm[k]) > 0.6 and not rf.onset.has("swim_trail_" + k): rf.onset["swim_trail_" + k] = t
		# J54: onsets and where the hand went
		if w > 0.5 and h.kind != "":
			var key: String = h.kind + "_" + k
			if not rf.onset.has(key): rf.onset[key] = t
			# (where the hand went: a palm where it first lands, in the world and against her shoulder; a pose hand
			# against her shoulder RF_POSE_AT after its onset)
			var shp: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
			if h.contact and not rf.peak.has(key):
				rf.peak[key] = hx * RF_PALM
				rf.peak_rel[key] = hx * RF_PALM - shp
			elif not h.contact and h.kind in ["balance", "catch", "stumble"] and not rf.peak.has(key) and t >= rf.onset[key] + RF_POSE_AT:
				rf.peak[key] = hx.origin - shp
				rf.peak_rel[key] = hx.origin - shp
		if OS.has_environment("BS_REFLEX") and (w > 0.001 or h.phase != "idle"):
			print("    rf t=%.2f %s %s %s w=%.3f c=%s sup=%s lead=%s" % [t, k, h.kind, h.phase, w, h.contact, o.suppressed, o.lead])
	rf.max_w = maxf(rf.max_w, any_w)
	if not sk.is_empty() and p.mode == "swim":
		_rf_brush(sk, dt, o)
		_rf_natural(sk, dt, o)
	for k in ["footL", "footR"]:
		var f: Dictionary = o[k]
		if f.w > 0.5 and f.kind != "":
			var key2: String = f.kind + "_" + k
			if not rf.onset.has(key2): rf.onset[key2] = t
	# J51: weights bounded and smooth
	for k in ["L", "R", "footL", "footR"]:
		var w2: float = o[k].w
		var kind: String = o[k].kind
		if w2 < -1e-6 or w2 > 1.0 + 1e-6: _fail("J51", "%s reflex weight %.3f outside 0..1" % [k, w2])
		if rf.prev.has(k):
			var rate: float = absf(w2 - float(rf.prev[k])) / dt
			var cap := RF_W_RATE if k.length() == 1 else (RF_FOLD_RATE if (kind == "fin_clear" or rf.prev.get(k + "_kind", "") == "fin_clear") else RF_FOOT_RATE)
			rf["rate_" + k] = maxf(float(rf.get("rate_" + k, 0.0)), rate)
			if rate > cap: _fail("J51", "%s reflex weight stepped %.2f /s (cap %.1f, %s)" % [k, rate, cap, kind])
		_jitter(prev.jit, "reflex weight " + k, Vector3(w2, 0, 0), 0.002)
		rf.prev[k] = w2; rf.prev[k + "_kind"] = kind
	# J52: held back by the brain
	var sup: String = o.suppressed
	if sup != "":
		rf.sup_t += dt
		for k in ["L", "R"]:
			var w3: float = o[k].w
			if rf.prev.has("s" + k) and w3 > float(rf.prev["s" + k]) + 1e-6: _fail("J52", "%s reflex grew while held back (%s)" % [k, sup])
			if rf.sup_t > RF_SUP_GRACE and w3 > 0.01: _fail("J52", "%s reflex weight %.2f %.1f s into '%s'" % [k, w3, rf.sup_t, sup])
	else:
		rf.sup_t = 0.0
	for k in ["L", "R"]: rf.prev["s" + k] = o[k].w
	if body.motor.act.active() and (o.sensed.L != "" or o.sensed.R != ""): rf.sup_reach += dt
	if spec.get("off_act", false) and body.motor.act.active() and any_w > 0.01:
		_fail("J52", "a reflex moved a hand (w %.2f) while %s" % [any_w, body.motor.act.kind])
	# J55: toes over lips and edges
	if cur.opts.get("toes", false) and p.mode.begins_with("shore"):
		for side in ["L", "R"]:
			var fin: Transform3D = p["leg" + side].finMat
			var pts := _sole_points_full(fin)
			if p["leg" + side].has("toeMat"):
				var tm: Transform3D = p["leg" + side].toeMat
				_toe_points(pts, tm)
				pts.append(tm * Vector3(0, SOLE_TOE + rig.fd_toe - 0.11 - rig.fd_ball + 0.008, 0.012))     # the toe's tip, at its front
			var bad := false
			for q in pts:
				if wq.point_solid(q + Vector3.UP * RF_TOE_SINK):     # (a toe lying on the ground is 1 mm in it: deeper than RF_TOE_SINK counts)
					bad = true
					break
			rf.toe_run[side] = (int(rf.toe_run.get(side, 0)) + 1) if bad else 0
			if rf.toe_run[side] >= 2: _fail("J55", "foot%s sole or toe inside rock" % side)

## J57: palm touches on the seabed while she swims (see RF_BRUSH_*)
func _rf_brush(sk: Dictionary, dt: float, o: Dictionary) -> void:
	var rf: Dictionary = rec.rf
	if not rf.has("br"): rf.br = {"n": 0, "vin": 0.0, "plumb": 180.0, "long": 0.0, "last_end": -INF, "L": {}, "R": {}, "tn": 0, "slide": 0.0, "tplumb": 180.0}
	var br: Dictionary = rf.br
	var sw = body.motor.swimmer
	var bspd: float = sw.get_speed()
	br.stick_t = (float(br.get("stick_t", 0.0)) + (0.0 if _nt_push_on(sw) else dt)) if float(sw.input_mag) > 0.1 else 0.0
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var hs: Dictionary = br[k]
		var hx: Transform3D = sk["hand_" + sd]
		var pc: Vector3 = hx * RF_PALM
		var hit: Dictionary = wq.nearest_surface(pc, 0.10, func(_q, nn): return nn.y > 0.7)
		var d: float = INF
		var n := Vector3.UP
		if not hit.is_empty():
			d = hit.dist; n = hit.normal
			if wq.point_solid(pc): d = 0.0
		var vin := 0.0
		if hs.has("pc"): vin = -(pc - (hs.pc as Vector3)).dot(n) / dt
		hs.pc = pc
		# (the speed it comes down at: the most over its last 8 cm to the sand)
		hs.vwin = maxf(float(hs.get("vwin", 0.0)), vin) if d < 0.08 else 0.0
		var on := d < RF_CONTACT
		if on and not hs.get("on", false):
			hs.tact = bool((o[k] as Dictionary).get("tact", false))
		if hs.get("tact", false):
			_rf_touch(k, hs, br, sk, pc, n, on, bspd)
			hs.on = on
			if not on: hs.tact = false
			continue
		if on and not hs.get("on", false):
			br.n += 1; hs.t0 = t
			br.vin = maxf(br.vin, hs.vwin)
			if hs.vwin > RF_BRUSH_VIN: _fail("J57 brush", "%s palm came down on the sand at %.2f m/s (most %.2f)" % [k, hs.vwin, RF_BRUSH_VIN])
			if t - float(br.last_end) < RF_BRUSH_GAP: _fail("J57 brush", "%s palm touched the sand again %.2f s after the last touch (at least %.1f s)" % [k, t - float(br.last_end), RF_BRUSH_GAP])
		if on:
			var wr: Vector3 = hx.origin
			var shp: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
			var ang: float = rad_to_deg(acos(clampf((shp - wr).normalized().dot(n), -1.0, 1.0)))
			br.plumb = minf(br.plumb, ang)
			var elb: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
			var bflex: float = rad_to_deg(acos(clampf((elb - shp).normalized().dot((wr - elb).normalized()), -1.0, 1.0)))
			br.belbow = maxf(float(br.get("belbow", 0.0)), bflex)
			if bflex > RF_BRUSH_ELBOW and not hs.get("f_be", false):
				hs.f_be = true; _fail("J57 brush", "%s brush elbow bent %.0f deg on the sand (most %.0f: a long arm)" % [k, bflex, RF_BRUSH_ELBOW])
			# (r6 elbows, J57 rate: the reference is the wrist where the palm leaves RF_CONTACT, not the last tick inside it:
			# a palm rising 20 mm a 20 Hz tick left from d ~0 and read up to 20 mm more rise than at 120 Hz, which leaves from
			# d ~19 mm; B91c's left hand 64 mm at 20 Hz against 46 at 120 Hz with the same lift)
			hs.b_off = {"y": wr.dot(n) + maxf(0.0, RF_CONTACT - d), "n": n}
			if ang < RF_BRUSH_PLUMB: hs.plumb_run = int(hs.get("plumb_run", 0)) + 1
			else: hs.plumb_run = 0
			if int(hs.plumb_run) == 2: _fail("J57 brush", "%s arm %.0f deg off plumb on the sand (a strut; at least %.0f)" % [k, ang, RF_BRUSH_PLUMB])
			var dur: float = t - float(hs.t0)
			br.long = maxf(br.long, dur)
			if dur > RF_BRUSH_T and not hs.get("long_failed", false):
				hs.long_failed = true
				_fail("J57 brush", "%s palm on the sand longer than %.1f s" % [k, RF_BRUSH_T])
		elif hs.get("on", false):
			br.last_end = t; hs.long_failed = false
		# after the brush, until the swim arm has it again
		if not on and hs.has("b_off"):
			var bo: Dictionary = hs.b_off
			var rise: float = hx.origin.dot(bo.n) - float(bo.y)
			br.brise = maxf(float(br.get("brise", 0.0)), rise)
			# r5 fault 5: no bounce on the way back (the wrist's height turns by more than RF_BRUSH_REV at most once)
			if not hs.has("rv_last"):
				hs.rv_last = true; hs.rv_ext = rise; hs.rv_dir = 0; hs.rv_n = 0
			else:
				var dirn: int = int(hs.rv_dir); var ext: float = float(hs.rv_ext)
				if dirn == 0:
					if absf(rise - ext) > RF_BRUSH_REV: hs.rv_dir = 1 if rise > ext else -1; hs.rv_ext = rise
				elif dirn * (rise - ext) > 0.0: hs.rv_ext = rise
				elif absf(rise - ext) > RF_BRUSH_REV:
					hs.rv_n = int(hs.rv_n) + 1; hs.rv_dir = -dirn; hs.rv_ext = rise
					br.brev = maxi(int(br.get("brev", 0)), int(hs.rv_n))
					if int(hs.rv_n) > 1 and not hs.get("f_rv", false):
						hs.f_rv = true; _fail("J57 brush", "%s wrist bounced after the brush: its height turned %d times by more than %.0f mm (at most once)" % [k, int(hs.rv_n), RF_BRUSH_REV * 1000.0])
			if rise > RF_BRUSH_RISE and not hs.get("f_br", false):
				hs.f_br = true; _fail("J57 brush", "%s wrist rose %.0f mm after the brush before the swim arm took it (most %.0f)" % [k, rise * 1000.0, RF_BRUSH_RISE * 1000.0])
			if float((o[k] as Dictionary).get("w", 0.0)) < 0.02:
				hs.erase("b_off"); hs.erase("rv_last"); hs.f_rv = false
		hs.on = on

## J57 for a tactile touch's resting palm (RF_TOUCH_*)
func _rf_touch(k: String, hs: Dictionary, br: Dictionary, sk: Dictionary, pc: Vector3, n: Vector3, on: bool, bspd: float) -> void:
	if not on: return
	if not hs.get("on", false):
		br.tn += 1; hs.p0 = pc; hs.f_slide = false; hs.f_v = false; hs.f_s = false; hs.plumb_run = 0
		br.vin = maxf(br.vin, hs.vwin)
		if hs.vwin > RF_BRUSH_VIN: _fail("J57 touch", "%s palm came down on the sand at %.2f m/s (most %.2f)" % [k, hs.vwin, RF_BRUSH_VIN])
	# (a re-grip that lifts the hand RF_REPLACE or more puts it down again: its slide is counted from there, r3 R3 creep;
	# judged by its fingertips, its lowest point: by the palm's centre a heel unloaded on her breath as it came down held
	# it "up" and the 8 mm creep was counted as a slide)
	var tipz: float = ((sk["hand_" + k.to_lower()] as Transform3D) * NT_TIP).dot(n)
	# (from the lowest it has rested at since it was last put down: it settles ~2.5 mm after its first touch)
	if not hs.has("tipz0") or not hs.get("on", false): hs.tipz0 = tipz
	elif not bool(hs.get("lifted", false)): hs.tipz0 = minf(float(hs.tipz0), tipz)
	var hgt: float = tipz - float(hs.tipz0)
	if hgt >= RF_REPLACE: hs.lifted = true
	elif bool(hs.get("lifted", false)) and hgt < RF_REPLACE * 0.4: hs.lifted = false; hs.p0 = pc; hs.tipz0 = tipz
	var dp: Vector3 = pc - (hs.p0 as Vector3)
	var sl: float = (dp - n * dp.dot(n)).length()
	if OS.has_environment("BS_NT"): print("    ntsl t=%.3f %s slide %.4f hgt %.4f lifted %s" % [t, k, sl, hgt, str(hs.get("lifted", false))])
	br.slide = maxf(br.slide, sl)
	if sl > RF_TOUCH_SLIDE and not hs.f_slide:
		hs.f_slide = true; _fail("J57 touch", "%s resting palm slid %.0f mm over the sand (most %.0f)" % [k, sl * 1000.0, RF_TOUCH_SLIDE * 1000.0])
	var sd: String = k.to_lower()
	var wr: Vector3 = (sk["hand_" + sd] as Transform3D).origin
	var shp: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
	var ang: float = rad_to_deg(acos(clampf((shp - wr).normalized().dot(n), -1.0, 1.0)))
	if bspd >= RF_TOUCH_STILL:
		br.tplumb = minf(br.tplumb, ang)
		hs.plumb_run = (int(hs.plumb_run) + 1) if ang < RF_BRUSH_PLUMB else 0
		if int(hs.plumb_run) == 2: _fail("J57 touch", "%s arm %.0f deg off plumb on the sand while she moves (a strut; at least %.0f)" % [k, ang, RF_BRUSH_PLUMB])
	if bspd > RF_TOUCH_V and not hs.f_v:
		hs.f_v = true; _fail("J57 touch", "%s palm still on the sand at %.2f m/s (off by %.2f)" % [k, bspd, RF_TOUCH_V])
	if float(br.stick_t) > RF_TOUCH_STICK + 1e-4 and not hs.f_s:
		hs.f_s = true; _fail("J57 touch", "%s palm still on the sand %.2f s after the stick (off by %.2f)" % [k, br.stick_t, RF_TOUCH_STICK])

## J78 natural touch (NT_*)
func _rf_natural(sk: Dictionary, dt: float, o: Dictionary) -> void:
	var rf: Dictionary = rec.rf
	if not rf.has("nt"): rf.nt = {"L": {}, "R": {}, "vreach": 0.0, "n": 0, "tilt30": INF, "roll": INF, "ease": INF, "lower": [INF, 0.0],
		"give": INF, "elbow": 0.0, "out": -INF, "ang": [INF, -INF], "lag": INF, "head": INF, "notice": [], "last_notice": -INF, "last_k": ""}
	var nt: Dictionary = rf.nt
	var sw = body.motor.swimmer
	var bspd: float = sw.get_speed()
	var stick_on: bool = float(sw.input_mag) > 0.1
	var shl: Vector3 = (sk["upperarm_l"] as Transform3D).origin; var shr: Vector3 = (sk["upperarm_r"] as Transform3D).origin
	var hd: Transform3D = sk["head"]
	var face: Vector3 = (hd.basis * Vector3(0, 0, -1)).normalized()
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var side := -1.0 if k == "L" else 1.0
		var ho: Dictionary = o[k]
		var hs: Dictionary = nt[k]
		var hx: Transform3D = sk["hand_" + sd]
		var sh: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
		var el: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
		var wr: Vector3 = hx.origin
		var phase: String = ho.phase
		var tact: bool = ho.get("tact", false)
		var seabed: bool = ho.kind == "swim_touch" and ho.point != null and (ho.normal as Vector3).y > 0.7
		# reach speed against the shoulder
		var rel: Vector3 = wr - sh
		# (r5 approach: not while the swim-off's stroke has the arms, rig _fl: B91d at 120 Hz, a one-tick notice as she passed
		# 0.598 m/s read the stroke's own 1.7 m/s, the reflex's weight 0, as a reach; the stroke has J78 swim-off and J92)
		var so_on: bool = "_fl" in rig and not (rig._fl as Dictionary).is_empty()
		if hs.has("rel") and seabed and phase in ["noticing", "reaching"] and bspd < 0.6 and not so_on:
			var v: float = (rel - (hs.rel as Vector3)).length() / dt
			nt.vreach = maxf(nt.vreach, v)
			if OS.has_environment("BS_NT"): print("    ntv t=%.3f %s %s %.2f w %.2f" % [t, k, phase, v, float(ho.w)])
			if v > NT_VREACH and not hs.get("f_v", false):
				hs.f_v = true; _fail("J78 natural", "%s seabed hand reached at %.2f m/s against the shoulder (most %.1f)" % [k, v, NT_VREACH])
		hs.rel = rel
		var was: String = hs.get("phase", "idle")
		hs.phase = phase
		if not tact:
			if hs.get("live", false) and was in ["reaching"] and not hs.get("down", false) and bspd < NT_STILL and not stick_on:
				_fail("J78 natural", "%s tactile hand went back before it was down, she still (%.3f m/s)" % [k, bspd])
			hs.live = false; hs.flat_now = false; hs.ang_now = NAN
			continue
		var n: Vector3 = (ho.normal as Vector3)
		var pt: Vector3 = ho.point
		var sand_h := func(q: Vector3) -> float: return (q - pt).dot(n)
		var pc: Vector3 = hx * RF_PALM
		var tip: Vector3 = hx * NT_TIP
		var h_pc: float = sand_h.call(pc)
		var h_tip: float = sand_h.call(tip)
		var tilt: float = rad_to_deg(acos(clampf(hx.basis.z.normalized().dot(n), -1.0, 1.0)))
		if OS.has_environment("BS_NT"): print("    nt t=%.3f %s %s pc %.4f tip %.4f tilt %.1f face %s v %.3f" % [t, k, phase, h_pc, h_tip, tilt, str(face), bspd])
		var fa: Vector3 = (wr - el).normalized()
		var bend: float = rad_to_deg(acos(clampf(fa.dot(hx.basis.y.normalized()), -1.0, 1.0)))
		if not hs.get("live", false):
			# a new tactile touch for this hand
			for kk in ["push0", "left", "left_pt", "left_n", "so_w0", "so_c0", "so_fwd_done", "so_wr_prev", "rest_t0", "peel_done", "fl_prev", "fl_dir", "fl_ext", "fl_rev", "ct_lo", "ct_hi", "ct_done", "park", "tilt_hist"]: hs.erase(kk)
			hs.live = true; hs.down = false; hs.t_tip = -1.0; hs.flat = false; hs.trace = []; hs.rest = []; hs.t_notice = t
			hs.face0 = face; hs.headed = false; hs.prev_h = h_pc; hs.give = [bend, bend]; hs.angd = false
			nt.n += 1
			var other: String = "R" if k == "L" else "L"
			if nt.last_k == other and t - float(nt.last_notice) < 1.0:
				var lag: float = t - float(nt.last_notice)
				nt.lag = minf(nt.lag, lag)
				if lag < NT_LAG: _fail("J78 natural", "%s hand noticed the sand %.2f s after the other (at least %.2f: one clock)" % [k, lag, NT_LAG])
			nt.last_notice = t; nt.last_k = k
			nt.notice.append(t)
		# head toward the touch before the hand goes
		if was == "noticing" and phase != "noticing" and not hs.headed:
			hs.headed = true
			var hp: Vector3 = hd.origin
			var to: Vector3 = (pt - hp).normalized()
			var turn: float = rad_to_deg(acos(clampf((hs.face0 as Vector3).dot(to), -1.0, 1.0))) - rad_to_deg(acos(clampf(face.dot(to), -1.0, 1.0)))
			nt.head = minf(nt.head, turn)
			if turn < NT_HEAD and NT_HEAD_GATE: _fail("J78 natural", "%s head turned %.1f deg toward the touch before the hand went (at least %.0f)" % [k, turn, NT_HEAD])
		# fingertips first
		if float(hs.prev_h) > 0.03 and h_pc <= 0.03 and float(hs.t_tip) < 0.0:
			nt.tilt30 = minf(nt.tilt30, tilt)
			if tilt < NT_TILT_30: _fail("J78 natural", "%s palm %.1f deg off flat at 3 cm over the sand (at least %.0f: fingertips first)" % [k, tilt, NT_TILT_30])
		hs.prev_h = h_pc
		if float(hs.t_tip) < 0.0:
			(hs.trace as Array).append([t, h_tip, tilt, float(ho.get("low", -1.0))])
			# r4 R5 on the way down: no park, no fast cock in the air
			if float(ho.w) > 0.5 and h_tip > 0.008:
				var pk: Array = hs.get("park", [])
				pk.append([t, h_tip])
				while pk.size() > 1 and t - float(pk[0][0]) > NT_PARK_T + 1e-6: pk.pop_front()
				hs.park = pk
				if t - float(pk[0][0]) >= NT_PARK_T - dt * 0.5:
					var lo := INF; var hi := -INF
					for e in pk: lo = minf(lo, float(e[1])); hi = maxf(hi, float(e[1]))
					nt.park = minf(float(nt.get("park", INF)), hi - lo)
					if hi - lo < NT_PARK and not hs.get("f_pk", false):
						hs.f_pk = true; _fail("J78 natural", "%s fingertips held within %.1f mm at %.0f mm for %.2f s on the way down (a park)" % [k, (hi - lo) * 1000.0, h_tip * 1000.0, NT_PARK_T])
			if h_tip > 0.008 and float(ho.w) > 0.1:
				var th: Array = hs.get("tilt_hist", [])
				th.append([t, tilt])
				while th.size() > 1 and t - float(th[0][0]) > 0.1 + 1e-6: th.pop_front()
				hs.tilt_hist = th
				if t - float(th[0][0]) >= 0.1 - dt * 0.5:
					var tr8: float = absf(tilt - float(th[0][1])) / (t - float(th[0][0]))
					nt.air_tilt = maxf(float(nt.get("air_tilt", 0.0)), tr8)
					if tr8 > NT_AIR_TILT and not hs.get("f_at", false):
						hs.f_at = true; _fail("J78 natural", "%s hand tilted %.0f deg/s in the air on its way to the sand (most %.0f)" % [k, tr8, NT_AIR_TILT])
			if h_tip < 0.008:
				hs.t_tip = t; hs.down = true; hs.give = [bend, bend]
				# the lowering: back from the touch while the fingertips were coming down
				var tr: Array = hs.trace
				var i := tr.size() - 1
				var vmax := 0.0
				# (from the lowering's own onset, the last tick the reflex had not begun to lower (out low): judged from a
				# height, NT_DROP over the touch, with the reach parking the fingertips ~57 mm up, the 120 Hz tick that first
				# dipped under 8 mm moved the start 0.1 s, 0.49-0.57 s for a 0.32 s lowering, r4. Without that output: its
				# last NT_DROP, the arm's reach brings the hand over its spot, then it lowers; the two run together)
				var by_low: bool = float(tr[i][3]) >= 0.0
				while i > 0 and (float(tr[i - 1][3]) > 0.0 if by_low else float(tr[i - 1][1]) - h_tip <= NT_DROP):
					var vd: float = (float(tr[i - 1][1]) - float(tr[i][1])) / maxf(1e-6, float(tr[i][0]) - float(tr[i - 1][0]))
					if vd < 0.0 and not by_low: break
					vmax = maxf(vmax, vd); i -= 1
				if by_low and i > 0: i -= 1     # (the tick before it began)
				var dur: float = t - float(tr[i][0])
				var tlo := INF; var thi := -INF
				for j in range(i, tr.size()): tlo = minf(tlo, float(tr[j][2])); thi = maxf(thi, float(tr[j][2]))
				nt.ltilt = minf(float(nt.get("ltilt", INF)), thi - tlo)
				if thi - tlo < NT_LOWER_TILT: _fail("J78 natural", "%s tilt moved %.1f deg through the lowering (at least %.0f: not pre-shaped)" % [k, thi - tlo, NT_LOWER_TILT])
				var mean: float = (float(tr[i][1]) - h_tip) / maxf(dur, 1e-6)
				var ease: float = vmax / maxf(mean, 1e-6)
				nt.ease = minf(nt.ease, ease); nt.lower[0] = minf(nt.lower[0], dur); nt.lower[1] = maxf(nt.lower[1], dur)
				if ease < NT_EASE: _fail("J78 natural", "%s fingertips came down at peak/mean %.2f (at least %.1f: eased)" % [k, ease, NT_EASE])
				if dur < NT_LOWER.x or dur > NT_LOWER.y: _fail("J78 natural", "%s lowering took %.2f s (%.2f-%.2f)" % [k, dur, NT_LOWER.x, NT_LOWER.y])
		else:
			var since: float = t - float(hs.t_tip)
			if since <= 0.3: hs.give = [minf(hs.give[0], bend), maxf(hs.give[1], bend)]
			elif not hs.get("gave", false) and since > 0.3:
				hs.gave = true
				var g: float = float(hs.give[1]) - float(hs.give[0])
				nt.give = minf(nt.give, g)
				if g < NT_GIVE: _fail("J78 natural", "%s wrist gave %.1f deg after the fingertips touched (at least %.0f)" % [k, g, NT_GIVE])
			if tilt < NT_FLAT and not hs.flat:
				hs.flat = true
				nt.roll = minf(nt.roll, since)
				if since < NT_ROLL_MIN: _fail("J78 natural", "%s palm flat %.2f s after the fingertips touched (at least %.2f: the heel rolls down)" % [k, since, NT_ROLL_MIN])
			if hs.flat and phase == "contact" and bool(ho.contact):
				# the resting arm
				var ua: Vector3 = (el - sh).normalized()
				var elbow: float = rad_to_deg(acos(clampf(ua.dot((wr - el).normalized()), -1.0, 1.0)))     # (0 straight)
				var rgt: Vector3 = shr - shl; rgt = (rgt - n * rgt.dot(n)).normalized()
				var outb: float = (el - wr).dot(rgt * side)
				var ang: float = rad_to_deg(acos(clampf((sh - wr).normalized().dot(n), -1.0, 1.0)))
				(hs.rest as Array).append([elbow, outb])
				if OS.has_environment("BS_NT"): print("    ntr t=%.3f %s elbow %.1f out %.3f ang %.1f reach %.3f" % [t, k, elbow, outb, ang, (wr - sh).length()])
				if not hs.angd:
					hs.angd = true
					nt.ang = [minf(nt.ang[0], ang), maxf(nt.ang[1], ang)]
					if ang < NT_ANG.x or ang > NT_ANG.y: _fail("J78 natural", "%s arm %.0f deg off plumb as it came to rest (%.0f-%.0f: long and forward)" % [k, ang, NT_ANG.x, NT_ANG.y])
		# r2 T1 the push off, T2 the light rest
		_nt_push_rest(k, hs, nt, sk, h_pc, h_tip, tilt, bend, wr, sh, pt, n, stick_on, bspd, dt, ho)
		# lifting while she is still
		if was in ["reaching", "contact"] and phase == "withdrawing" and bspd < NT_STILL and not stick_on:
			_fail("J78 natural", "%s resting palm lifted while she was still (%.3f m/s)" % [k, bspd])
		if phase == "withdrawing" and not hs.get("rest_done", false):
			hs.rest_done = true
			_nt_rest(k, hs, nt)
	_nt_pair(nt, dt, sk)
	_nt_swimoff(nt, sk, bspd, dt, o)

func _nt_push_rest(k: String, hs: Dictionary, nt: Dictionary, sk: Dictionary, h_pc: float, h_tip: float, tilt: float, bend: float, wr: Vector3, sh: Vector3, pt: Vector3, n: Vector3, stick_on: bool, bspd: float, dt: float, ho: Dictionary) -> void:
	var chest: Vector3 = (sk["spine_03"] as Transform3D).origin
	# (down by its fingertips, ~5 mm up at rest: a heel lifting in a re-grip or the peel's unroll is still a hand on the sand,
	# and a hand on its fingertips rests with its palm tipped up ~23 deg; it has left once its fingertips have, r3 R1)
	var down: bool = bool(hs.get("down", false)) and h_tip < 0.005 + NT_DOWN + 0.003
	var ang: float = rad_to_deg(acos(clampf((sh - wr).normalized().dot(n), -1.0, 1.0)))
	var el: Vector3 = (sk["lowerarm_" + k.to_lower()] as Transform3D).origin
	var flex: float = rad_to_deg(acos(clampf((el - sh).normalized().dot((wr - el).normalized()), -1.0, 1.0)))
	hs.ang_now = ang if down else NAN
	hs.flat_now = down and tilt < NT_FLAT
	# --- T1
	if stick_on and down and not hs.has("push0"):
		hs.push0 = {"y": chest.dot(n), "e0": flex, "emin": flex, "l0": (wr - sh).length()}
	if OS.has_environment("BS_PUSH") and hs.has("push0"):     # (r8 push) per-tick trace of the push off: chest rise and arm lengthening from the stick, elbow, motor speed, pitch, push clock
		var swm = body.motor.swimmer
		print("    push t=%.3f %s down %s hold %s rise %.1f mm arm +%.1f mm flex %.1f vel (%.3f %.3f %.3f) pitch %.4f push_t %.3f" % [t, k, down, bool(ho.get("push_hold", false)),
			(chest.dot(n) - float(hs.push0.y)) * 1000.0, ((wr - sh).length() - float(hs.push0.l0)) * 1000.0, flex, swm.vel.x, swm.vel.y, swm.vel.z, float(swm.att_pitch), float(swm._push_t)])
	# r3 R5 the heel presses while the push holds
	if bool(ho.get("push_hold", false)) and not bool(ho.get("tip", false)) and down:
		var rl: float = float(ho.get("roll", 1.0))
		nt.push_roll = minf(float(nt.get("push_roll", INF)), rl)
		if rl < NT_PUSH_ROLL and not hs.get("f_pr", false):
			hs.f_pr = true; _fail("J78 push", "%s flat palm's roll %.2f while it pushes (at least %.1f: the heel presses)" % [k, rl, NT_PUSH_ROLL])
	if hs.has("push0") and not hs.has("left"):
		var p0: Dictionary = hs.push0
		if p0.has("wr_prev"):
			var dd: float = -(wr - (p0.wr_prev as Vector3)).dot(n) * (1.0 / 30.0) / dt
			nt.so_back = maxf(float(nt.get("so_back", 0.0)), dd)
			if dd > NT_PUSH_BACK and not hs.get("f_sob", false):
				hs.f_sob = true; _fail("J78 push", "%s wrist dropped %.1f mm toward the sand in one 30 Hz frame in the push (most %.0f)" % [k, dd * 1000.0, NT_PUSH_BACK * 1000.0])
		p0.wr_prev = wr
		if down: p0.emin = minf(float(p0.emin), flex)
		else:
			hs.left = t; hs.left_wr = wr - sh; hs.left_pt = pt; hs.left_n = n
			var rise: float = chest.dot(n) - float(p0.y)
			var ext: float = float(p0.e0) - float(p0.emin)
			nt.rise = minf(float(nt.get("rise", INF)), rise); nt.ext = minf(float(nt.get("ext", INF)), ext)
			if rise < NT_RISE: _fail("J78 push", "%s palm left the sand with her chest risen %.1f mm (at least %.0f: she pushes off it)" % [k, rise * 1000.0, NT_RISE * 1000.0])
			if ext < NT_EXT: _fail("J78 push", "%s elbow extended %.1f deg while pushing (at least %.0f)" % [k, ext, NT_EXT])
			var other: Dictionary = nt["R" if k == "L" else "L"]
			if other.has("left") and other.has("push0"):
				var lg: float = t - float(other.left)
				nt.peel = minf(float(nt.get("peel", INF)), lg)
				if lg < NT_PEEL: _fail("J78 push", "%s palm left %.2f s after the other (at least %.2f: one, then the other)" % [k, lg, NT_PEEL])
	# (the push-off peel, she not yet swimming: swimming off past NT_SO_V the hand goes up and on with her, R1's checks)
	if hs.has("left") and t - float(hs.left) <= 0.15 and t > float(hs.left) and bspd < NT_SO_V:
		var v: float = ((wr - sh) - (hs.left_wr as Vector3)).length() / dt
		hs.left_wr = wr - sh
		nt.peel_v = maxf(float(nt.get("peel_v", 0.0)), v)
		if OS.has_environment("BS_NT"): print("    ntpv t=%.3f %s v %.3f" % [t, k, v])
		if v > NT_PEEL_V and not hs.get("f_pv", false):
			hs.f_pv = true; _fail("J78 push", "%s wrist left the sand at %.2f m/s against the shoulder (most %.1f)" % [k, v, NT_PEEL_V])
	if hs.has("push0") and bspd <= 0.10:
		var wup: float = (wr - pt).dot(n)
		nt.wup = maxf(float(nt.get("wup", 0.0)), wup)
		if wup > NT_WRIST_UP and not hs.get("f_wu", false):
			hs.f_wu = true; _fail("J78 push", "%s wrist %.0f mm over the sand before she moved off (most %.0f)" % [k, wup * 1000.0, NT_WRIST_UP * 1000.0])
	# --- T2 (resting, the stick let go)
	if not down or stick_on:
		_nt_rest_end(k, hs, nt)
		hs.rg = null; hs.wb = []; hs.tw = []
		return
	if not hs.has("rest_t0"): hs.rest_t0 = t; hs.rest_p0 = pt
	hs.rest_p1 = pt
	if bool(ho.get("tip", false)):
		var tw: Array = hs.get("tw", [])
		tw.append([t, tilt])
		while tw.size() > 1 and t - float(tw[0][0]) > NT_TIP_STILL_T + 1e-6: tw.pop_front()
		hs.tw = tw
		if t - float(tw[0][0]) >= NT_TIP_STILL_T - dt * 0.5:
			var lo := INF; var hi := -INF
			for e in tw: lo = minf(lo, float(e[1])); hi = maxf(hi, float(e[1]))
			nt.tip_still = minf(float(nt.get("tip_still", INF)), hi - lo)
			if hi - lo < NT_TIP_STILL and not hs.get("f_ts", false):
				hs.f_ts = true; _fail("J78 rest", "%s fingertip hand held one tilt (%.2f deg) for %.1f s (a statue)" % [k, hi - lo, NT_TIP_STILL_T])
	if hs.get("rg") == null: hs.rg = {"t": t, "tmin": tilt, "tmax": tilt, "tip0": h_tip}
	# r4 R6 the two hands' re-grip lifts never on one beat
	hs.tipmin = minf(float(hs.get("tipmin", h_tip)), h_tip) if bool(hs.get("lift_low", true)) else float(hs.get("tipmin", h_tip))
	if h_tip - float(hs.tipmin) >= NT_LIFT_ON and bool(hs.get("lift_low", true)):
		hs.lift_low = false; hs.lift_t = t
		var oth: Dictionary = nt["R" if k == "L" else "L"]
		if oth.has("lift_t"):
			var gap: float = t - float(oth.lift_t)
			nt.lift_gap = minf(float(nt.get("lift_gap", INF)), gap)
			if gap < NT_LIFT_APART: _fail("J78 rest", "%s re-grip lift began %.2f s after the other hand's (at least %.1f: not on one beat)" % [k, gap, NT_LIFT_APART])
	elif h_tip - float(hs.tipmin) < NT_LIFT_ON * 0.4 and not bool(hs.get("lift_low", true)):
		hs.lift_low = true; hs.tipmin = h_tip
	var rg: Dictionary = hs.rg
	rg.tmin = minf(float(rg.tmin), tilt); rg.tmax = maxf(float(rg.tmax), tilt); rg.tip0 = minf(float(rg.tip0), h_tip)
	if float(rg.tmax) - float(rg.tmin) >= NT_REGRIP_TILT or h_tip - float(rg.tip0) >= NT_REGRIP_LIFT:
		nt.rg_gap = maxf(float(nt.get("rg_gap", 0.0)), t - float(rg.t)); nt.rg_n = int(nt.get("rg_n", 0)) + 1
		hs.rg = {"t": t, "tmin": tilt, "tmax": tilt, "tip0": h_tip}
	elif t - float(rg.t) > NT_REGRIP_GAP and not hs.get("f_rg", false):
		hs.f_rg = true; _fail("J78 rest", "%s resting hand did not re-grip for %.1f s (at most %.0f)" % [k, t - float(rg.t), NT_REGRIP_GAP])
	var wb: Array = hs.get("wb", [])
	wb.append([t, bend])
	while wb.size() > 1 and t - float(wb[0][0]) > 2.0 + 1e-6: wb.pop_front()
	hs.wb = wb
	if t - float(wb[0][0]) >= 2.0 - dt * 0.5:
		var lo := INF; var hi := -INF
		for e in wb: lo = minf(lo, float(e[1])); hi = maxf(hi, float(e[1]))
		nt.wbend = minf(float(nt.get("wbend", INF)), hi - lo)
		if hi - lo < NT_WBEND and not hs.get("f_wb", false):
			hs.f_wb = true; _fail("J78 rest", "%s wrist bend moved %.1f deg in 2 s at rest (at least %.0f; %s)" % [k, hi - lo, NT_WBEND, "fingertips" if bool(ho.get("tip", false)) else "flat palm"])

## r2 T2 across both hands, once a tick
func _nt_pair(nt: Dictionary, dt: float, sk: Dictionary = {}) -> void:
	var a: Dictionary = nt.L; var b: Dictionary = nt.R
	# r5 fault 4: both hands down at rest, near shoulder width under her chest (not a wide push-up)
	if not sk.is_empty() and is_finite(float(a.get("ang_now", NAN))) and is_finite(float(b.get("ang_now", NAN))) and bool(a.get("live", false)) and bool(b.get("live", false)):
		var cb: Basis = (sk["spine_03"] as Transform3D).basis.orthonormalized()
		var ch: Vector3 = (sk["spine_03"] as Transform3D).origin
		var wl: Vector3 = (sk["hand_l"] as Transform3D).origin; var wr: Vector3 = (sk["hand_r"] as Transform3D).origin
		var span: float = (wl - wr).dot(cb.x.normalized())
		span = absf(span)
		var side: float = maxf(absf((wl - ch).dot(cb.x.normalized())), absf((wr - ch).dot(cb.x.normalized())))
		nt.rspan = maxf(float(nt.get("rspan", 0.0)), span); nt.rside = maxf(float(nt.get("rside", 0.0)), side)
		if span > NT_REST_SPAN and not nt.get("f_rsp", false):
			nt.f_rsp = true; _fail("J78 rest width", "wrists %.0f mm apart across her at rest (most %.0f: near shoulder width)" % [span * 1000.0, NT_REST_SPAN * 1000.0])
		if side > NT_REST_SIDE and not nt.get("f_rsd", false):
			nt.f_rsd = true; _fail("J78 rest width", "a wrist %.0f mm off her midline at rest (most %.0f)" % [side * 1000.0, NT_REST_SIDE * 1000.0])
	if bool(a.get("flat_now", false)) and bool(b.get("flat_now", false)) and bool(a.get("live", false)) and bool(b.get("live", false)):
		nt.both_flat = float(nt.get("both_flat", 0.0)) + dt
		nt.both_flat_max = maxf(float(nt.get("both_flat_max", 0.0)), float(nt.both_flat))
		if float(nt.both_flat) > NT_BOTH_FLAT and not nt.get("f_bf", false):
			nt.f_bf = true; _fail("J78 rest", "both palms flat on the sand for more than %.1f s (one palm takes her)" % NT_BOTH_FLAT)
	else: nt.both_flat = 0.0
	var al = a.get("ang_now", NAN); var bl = b.get("ang_now", NAN)
	if bool(a.get("live", false)) and bool(b.get("live", false)) and is_finite(float(al)) and is_finite(float(bl)):
		var d: float = absf(float(al) - float(bl))
		if OS.has_environment("BS_NT"): print("    ntang t=%.3f L %.1f R %.1f" % [t, float(al), float(bl)])
		nt.ang_diff = minf(float(nt.get("ang_diff", INF)), d)
		nt.ang_n = int(nt.get("ang_n", 0)) + 1
		if d < NT_ANG_DIFF: nt.ang_low = int(nt.get("ang_low", 0)) + 1

## r3 R3 a rest ends: its creep
func _nt_rest_end(k: String, hs: Dictionary, nt: Dictionary) -> void:
	if not hs.has("rest_t0"): return
	var dur: float = t - float(hs.rest_t0)
	var p0: Vector3 = hs.rest_p0; var p1: Vector3 = hs.rest_p1
	hs.erase("rest_t0")
	if dur < 2.0: return
	var cr: float = (p1 - p0).length()
	nt.creep = [minf(float((nt.get("creep", [INF, 0.0]) as Array)[0]), cr), maxf(float((nt.get("creep", [INF, 0.0]) as Array)[1]), cr)]
	if cr < NT_CREEP.x or cr > NT_CREEP.y: _fail("J78 rest", "%s resting hand crept %.1f mm over its %.1f s rest (%.0f-%.0f)" % [k, cr * 1000.0, dur, NT_CREEP.x * 1000.0, NT_CREEP.y * 1000.0])

## r3 R1 the swim-off on the drawn skeleton (every tick, whatever the reflex weight)
func _nt_swimoff(nt: Dictionary, sk: Dictionary, bspd: float, dt: float, o: Dictionary = {}) -> void:
	var lefts: Array = []
	for k in ["L", "R"]:
		if (nt[k] as Dictionary).has("left"): lefts.append(float(nt[k].left))
	if lefts.is_empty(): return
	var t_last: float = lefts.max()
	if t - t_last > NT_SO_T: return
	var chest: Vector3 = (sk["spine_03"] as Transform3D).origin
	for k in ["L", "R"]:
		var hs: Dictionary = nt[k]
		var sd: String = k.to_lower()
		var sh: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin
		var el: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin
		var wr: Vector3 = (sk["hand_" + sd] as Transform3D).origin
		var flex: float = rad_to_deg(acos(clampf((el - sh).normalized().dot((wr - el).normalized()), -1.0, 1.0)))
		var nn: Vector3 = hs.get("left_n", Vector3.UP); var sp = hs.get("left_pt")
		if sp == null:
			for kk in ["L", "R"]:
				if nt[kk].has("left_pt"): sp = nt[kk].left_pt; nn = nt[kk].left_n
		var fore: float = rad_to_deg(acos(clampf((el - wr).normalized().dot(nn), -1.0, 1.0)))
		var wy: float = (wr - (sp as Vector3)).dot(nn)
		if bspd > NT_SO_V:
			nt.so_fore = minf(float(nt.get("so_fore", INF)), fore); nt.so_wr = minf(float(nt.get("so_wr", INF)), wy)
			if fore < NT_SO_FORE and not hs.get("f_sof", false):
				hs.f_sof = true; _fail("J78 swim-off", "%s forearm %.1f deg off plumb at %.2f m/s (at least %.0f: drawn skeleton, carried with her)" % [k, fore, bspd, NT_SO_FORE])
			if wy < NT_SO_WRIST and not hs.get("f_sow", false):
				hs.f_sow = true; _fail("J78 swim-off", "%s wrist %.0f mm over the sand at %.2f m/s (at least %.0f)" % [k, wy * 1000.0, bspd, NT_SO_WRIST * 1000.0])
		if OS.has_environment("BS_NT"): print("    ntso t=%.3f %s wr %s chest %s sh %s fore %.1f wy %.3f flex %.1f v %.2f" % [t, k, str(wr), str(chest), str(sh), fore, wy, flex, bspd])
		if not hs.has("left"): continue
		var since: float = t - float(hs.left)
		# r4 R2 the elbow after the peel: one opening, no flick
		if since <= NT_FLICK_T:
			var w_now: float = float((o.get(k, {}) as Dictionary).get("w", 0.0))
			if hs.has("fl_prev"):
				var rate: float = absf(flex - float(hs.fl_prev)) / dt
				if w_now > 0.1:
					nt.fl_rate = maxf(float(nt.get("fl_rate", 0.0)), rate)
					if rate > NT_FLICK_RATE and not hs.get("f_flr", false):
						hs.f_flr = true; _fail("J78 hand-back", "%s elbow turned %.0f deg/s %.2f s after its fingertips left, the reflex holding it (most %.0f)" % [k, rate, since, NT_FLICK_RATE])
				# reversals of more than NT_FLICK_REV (from the last extreme)
				var dirn: int = int(hs.get("fl_dir", 0))
				if dirn == 0:
					if absf(flex - float(hs.fl_ext)) > NT_FLICK_REV: hs.fl_dir = 1 if flex > float(hs.fl_ext) else -1; hs.fl_ext = flex
				elif (flex - float(hs.fl_ext)) * dirn > 0.0: hs.fl_ext = flex
				elif absf(flex - float(hs.fl_ext)) > NT_FLICK_REV:
					hs.fl_rev = int(hs.get("fl_rev", 0)) + 1; hs.fl_dir = -dirn; hs.fl_ext = flex
					nt.fl_rev = maxi(int(nt.get("fl_rev", 0)), int(hs.fl_rev))
					if int(hs.fl_rev) > 1 and not hs.get("f_flv", false):
						hs.f_flv = true; _fail("J78 hand-back", "%s elbow reversed %d times by over %.0f deg in the %.1f s after its fingertips left (at most once: a flick)" % [k, int(hs.fl_rev), NT_FLICK_REV, NT_FLICK_T])
			else: hs.fl_ext = flex
			hs.fl_prev = flex
		# r4 R6 the carried hand's palm angle eases
		var hb: Basis = (sk["hand_" + sd] as Transform3D).basis
		var ptilt: float = rad_to_deg(acos(clampf(hb.z.normalized().dot(nn), -1.0, 1.0)))
		if since <= NT_CARRY_WIN:
			hs.ct_lo = minf(float(hs.get("ct_lo", INF)), ptilt); hs.ct_hi = maxf(float(hs.get("ct_hi", -INF)), ptilt)
		elif not hs.get("ct_done", false):
			hs.ct_done = true
			var cr: float = float(hs.ct_hi) - float(hs.ct_lo)
			nt.ctilt = minf(float(nt.get("ctilt", INF)), cr)
			if cr < NT_CARRY_TILT: _fail("J78 hand-back", "%s carried hand held its palm angle within %.1f deg over its first %.1f s off the sand (at least %.0f: not a block)" % [k, cr, NT_CARRY_WIN, NT_CARRY_TILT])
		if since <= NT_SO_EL_T:
			nt.so_el = maxf(float(nt.get("so_el", 0.0)), flex)
			if flex > NT_SO_ELBOW and not hs.get("f_soe", false):
				hs.f_soe = true; _fail("J78 swim-off", "%s elbow %.1f deg %.2f s after its fingertips left (at most %.0f: left behind)" % [k, flex, since, NT_SO_ELBOW])
			# R5: no wrist drops into the sand in a frame through the peel (until its fingertips are NT_PEEL_END clear)
			var tipy: float = (((sk["hand_" + sd] as Transform3D) * NT_TIP) - (sp as Vector3)).dot(nn)
			if tipy >= NT_PEEL_END: hs.peel_done = true
			if hs.has("so_wr_prev") and not hs.get("peel_done", false):
				var dd: float = -(wr - (hs.so_wr_prev as Vector3)).dot(nn) * (1.0 / 30.0) / dt
				nt.so_back = maxf(float(nt.get("so_back", 0.0)), dd)
				if dd > NT_PUSH_BACK and not hs.get("f_sob", false):
					hs.f_sob = true; _fail("J78 push", "%s wrist dropped %.1f mm toward the sand in one 30 Hz frame as it peeled (most %.0f)" % [k, dd * 1000.0, NT_PUSH_BACK * 1000.0])
			hs.so_wr_prev = wr
		if not hs.has("so_w0"): hs.so_w0 = wr; hs.so_c0 = chest
		elif since >= NT_SO_FWD_T and not hs.get("so_fwd_done", false):
			hs.so_fwd_done = true
			var cm: Vector3 = chest - (hs.so_c0 as Vector3); cm -= nn * cm.dot(nn)
			if cm.length() > 0.01:
				var hd: Vector3 = cm.normalized()
				var wm: float = (wr - (hs.so_w0 as Vector3)).dot(hd)
				var share: float = wm / cm.length()
				nt.so_fwd = minf(float(nt.get("so_fwd", INF)), share)
				if share < NT_SO_FWD: _fail("J78 swim-off", "%s peeled wrist went %.0f mm along her heading while her chest went %.0f mm (at least %.0f %%: carried with her)" % [k, wm * 1000.0, cm.length() * 1000.0, NT_SO_FWD * 100.0])

func _nt_rest(k: String, hs: Dictionary, nt: Dictionary) -> void:
	var rs: Array = hs.get("rest", [])
	if rs.is_empty(): return
	var se := 0.0; var mo := -INF
	for r in rs: se += float(r[0]); mo = maxf(mo, float(r[1]))
	var me: float = se / rs.size()
	nt.elbow = maxf(nt.elbow, me); nt.out = maxf(nt.out, mo)
	if me > NT_ELBOW: _fail("J78 natural", "%s resting elbow bent %.0f deg on average (most %.0f: a long soft arm)" % [k, me, NT_ELBOW])
	if mo > NT_OUT: _fail("J78 natural", "%s resting elbow %.0f mm outboard of its wrist (most %.0f)" % [k, mo * 1000.0, NT_OUT * 1000.0])

func _rf_end() -> String:
	if not rec.has("rf"):
		if cur.opts.has("reflex") and not cur.opts.reflex.get("off_act", false): _fail("J54", "no reflex output")
		return ""
	var rf: Dictionary = rec.rf
	var spec: Dictionary = cur.opts.get("reflex", {})
	for e in spec.get("expect", []):
		var side: String = e[0]; var kind: String = e[1]; var by: float = e[2]
		var tl: float = rf.onset.get(kind + "_L", INF); var tr: float = rf.onset.get(kind + "_R", INF)
		var tf: float = minf(rf.onset.get(kind + "_footL", INF), rf.onset.get(kind + "_footR", INF))
		var got: float
		match side:
			"L": got = tl
			"R": got = tr
			"both": got = maxf(tl, tr)
			_: got = minf(minf(tl, tr), tf)
		if kind == "swim_touch" and side == "any": got = minf(got, float(rf.onset.get("swim_trail_L", INF))); got = minf(got, float(rf.onset.get("swim_trail_R", INF)))
		if got > by: _fail("J54", "no %s (%s) by t=%.1f" % [kind, side, by])
	if spec.get("in_reach", false) and rf.sup_reach < RF_SUP_REACH:
		_fail("J52", "a hand had a surface in its reach for %.2f s of the act (at least %.1f): nothing for the brain to hold back, the case proves nothing on this body" % [rf.sup_reach, RF_SUP_REACH])
	var on := []
	for k in rf.onset: on.append("%s %.2f s" % [k, rf.onset[k]])
	rec.reflex = {"onset": rf.onset, "peak": {}, "peak_rel": {}}
	for k in rf.peak: rec.reflex.peak[k] = [rf.peak[k].x, rf.peak[k].y, rf.peak[k].z]
	for k in rf.peak_rel: rec.reflex.peak_rel[k] = [rf.peak_rel[k].x, rf.peak_rel[k].y, rf.peak_rel[k].z]
	var brs := ""
	if rf.has("br") and int(rf.br.n) > 0:
		brs = ", seabed brushes %d (down at %.2f m/s, arm %.0f deg off plumb, longest %.2f s, elbow %.0f deg, rise after %.0f mm, turns %d)" % [rf.br.n, rf.br.vin, rf.br.plumb, rf.br.long, rf.br.get("belbow", 0.0), float(rf.br.get("brise", 0.0)) * 1000.0, int(rf.br.get("brev", 0))]
	if rf.has("br") and int(rf.br.tn) > 0:
		brs += ", resting touches %d (slide %.0f mm, arm moving %.0f deg off plumb)" % [rf.br.tn, rf.br.slide * 1000.0, rf.br.tplumb]
	if rf.has("nt"):
		var nt: Dictionary = rf.nt
		for k in ["L", "R"]:
			if (nt[k] as Dictionary).get("live", false) and not (nt[k] as Dictionary).get("rest_done", false): _nt_rest(k, nt[k], nt)
		if int(nt.n) > 0:
			brs += ", natural touch: %d hands (tilt at 3 cm %.0f deg, flat %.2f s after the tips, ease %.2f over %.2f-%.2f s, wrist gives %.0f deg, elbow %.0f deg, out %.0f mm, arm %.0f-%.0f deg, lag %.2f s, head %.1f deg, notices %s)" % [
				nt.n, nt.tilt30, nt.roll, nt.ease, nt.lower[0], nt.lower[1], nt.give, nt.elbow, nt.out * 1000.0, nt.ang[0], nt.ang[1], nt.lag, nt.head,
				",".join((nt.notice as Array).map(func(x): return "%.2f" % x))]
		if float(nt.vreach) > 0.0: brs += ", seabed reach %.2f m/s" % nt.vreach
		if nt.has("rise"): brs += ", push off: chest rise %.1f mm, elbow ext %.1f deg, peel lag %.2f s, peel %.2f m/s, wrist up %.0f mm" % [float(nt.rise) * 1000.0, nt.ext, nt.get("peel", INF), nt.get("peel_v", 0.0), float(nt.get("wup", 0.0)) * 1000.0]
		if int(nt.get("ang_n", 0)) > 0 and float(nt.get("ang_low", 0)) > NT_ANG_LOW * float(nt.ang_n):
			_fail("J78 rest", "arms within %.0f deg of one angle off plumb on %d of %d ticks with both down (at most %.0f %%)" % [NT_ANG_DIFF, int(nt.ang_low), int(nt.ang_n), NT_ANG_LOW * 100.0])
		if nt.has("fl_rate") or nt.has("park"): brs += ", r4: hand-back elbow rate max %.0f deg/s, reversals %d, carried tilt min %.1f deg, lift gap min %.2f s, park min %.1f mm, air tilt max %.0f deg/s" % [nt.get("fl_rate", 0.0), int(nt.get("fl_rev", 0)), nt.get("ctilt", INF), nt.get("lift_gap", INF), float(nt.get("park", INF)) * 1000.0, nt.get("air_tilt", 0.0)]
		if nt.has("so_fore") or nt.has("so_el"): brs += ", r3: swim-off forearm min %.1f deg, wrist min %.0f mm, elbow max %.1f deg, carried %.2f, drop %.1f mm/frame, push roll min %.2f, lowering tilt min %.1f deg, tip tilt 1 s min %.2f deg, creep %.1f-%.1f mm" % [nt.get("so_fore", INF), float(nt.get("so_wr", INF)) * 1000.0, nt.get("so_el", 0.0), nt.get("so_fwd", INF), float(nt.get("so_back", 0.0)) * 1000.0, nt.get("push_roll", INF), nt.get("ltilt", INF), nt.get("tip_still", INF), float((nt.get("creep", [INF, 0.0]) as Array)[0]) * 1000.0, float((nt.get("creep", [INF, 0.0]) as Array)[1]) * 1000.0]
		if nt.has("rg_n") or nt.has("wbend") or nt.has("ang_n"): brs += ", rest: re-grips %d (longest gap %.1f s), wrist bend 2 s min %.1f deg, both flat %.2f s, arms apart %.1f deg (%d/%d ticks under %.0f), wrists span %.0f mm, side %.0f mm" % [int(nt.get("rg_n", 0)), nt.get("rg_gap", 0.0), nt.get("wbend", INF), nt.get("both_flat_max", 0.0), nt.get("ang_diff", INF), int(nt.get("ang_low", 0)), int(nt.get("ang_n", 0)), NT_ANG_DIFF, float(nt.get("rspan", 0.0)) * 1000.0, float(nt.get("rside", 0.0)) * 1000.0]
	return "; reflex: %s, palm off surface max %.1f mm (%d ticks touching), weight rate max %.2f/%.2f /s, max w %.2f%s" % [
		", ".join(on) if on.size() > 0 else "none", rf.d_max * 1000.0, rf.touch_ticks, rf.get("rate_L", 0.0), rf.get("rate_R", 0.0), rf.max_w, brs]
# ---------------------------------------------------------------- limb reflexes END


# ---------------------------------------------------------------- (rethink L1) B91c/d: slow near the sand
const B91C_DESC := 0.2             # the descend button's travel held (the game's shaped trigger, input_reader: descend_amount; descend only past 0.5)
## (hover legs: 16.5 / 17.5 / 21 -> 17.5 / 18.5 / 22 s) her trim's legs trail now and brake her coast less than the frog
## trim's raised shins did (m02 TRIM_LEGS, legs_broadside ~0.25 against ~0.55): she is first slow near the sand at
## ~12.4 s (22e9f3b: 11.0) and her palms first come to rest a second later than they did. The let-go and the swim-off
## move a second on, so her hover with the button held, palms resting, keeps the length it had
const B91C_LETGO := 17.5           # s: the button let go (B91c), or the stick pushed with it still held (B91d)
const B91C_SWIM := 18.5            # s: she swims off (B91c)
const B91C_END := 22.0

## J73 slow near the sand (rethink L1, Gary 11 Dec: tactile contact is sensed, not scripted; lever 5 r3's kneel and its
##                 checks are retired). B91c/B91d, from the time she is first slow near the sand (horizontal speed under
##                 B91C_SLOW_V, her centre within B91C_NEAR of the sand) until the stick: no toe or ankle moves faster
##                 than B91C_LEG_V against her pelvis (no limb whip), nor does its speed against the pelvis step more
##                 than B91C_LEG_STEP in one tick (no one-tick pop); the wrists are reported beside them (the brush's
##                 reach moves them, judged by J57 and J51, 1.2 m/s at 60 Hz); she is slow near the sand for at least
##                 B91C_SLOW_MIN in all (the case is what it says); after the button is let go (B91c) her trunk is
##                 never held at LETGO_BAND off plumb for more than LETGO_HOLD (no half-trim)
const B91C_SLOW_V := 0.35          # m/s
const B91C_NEAR := 0.45            # m: her centre (m02 body_centre_y) over the sand
const B91C_SLOW_MIN := 2.0         # s
const B91C_LEG_V := 0.8            # m/s
const B91C_LEG_STEP := 0.3         # m/s
## m: the sand's height under 'q' (NAN where there is none)
func _sand_y(q: Vector3) -> float:
	var h: Dictionary = wq.ray_down(q.x, q.z, q.y + 0.6, 3.0)
	return NAN if h.is_empty() else float((h.position as Vector3).y)
func _seabed_row(p: Dictionary, dt: float) -> void:
	var sw = body.motor.swimmer
	var so: Dictionary = cur.opts.seabed
	if not rec.has("sb"): rec.sb = {"band": 0.0, "band_max": 0.0, "slow": 0.0, "t_slow": -1.0, "rows": []}
	var sb: Dictionary = rec.sb
	var stick_t: float = so.stick
	var letgo: float = so.letgo
	if letgo >= 0.0 and t >= letgo:
		var ax: Vector3 = (p.neckPos - p.pelvisPos).normalized()
		var deg := rad_to_deg(acos(clampf(ax.y, -1.0, 1.0)))
		if deg >= LETGO_BAND.x and deg <= LETGO_BAND.y:
			sb.band += dt; sb.band_max = maxf(sb.band_max, sb.band)
		else: sb.band = 0.0
		if sb.band > LETGO_HOLD: _fail("J73", "after letting go her trunk held %.0f-%.0f deg off plumb for over %.1f s (a half-trim)" % [LETGO_BAND.x, LETGO_BAND.y, LETGO_HOLD])
	if t >= stick_t or not p.has("skel"): return
	var sk: Dictionary = p.skel
	var jp := func(b: String) -> Vector3: return (sk[b] as Transform3D).origin
	var pel: Vector3 = jp.call("pelvis")
	var vh := Vector2(sw.vel.x, sw.vel.z).length()
	var near: bool = vh < B91C_SLOW_V and sw.body_centre_y() - _sand_y(pel) < B91C_NEAR
	if near:
		sb.slow += dt
		if sb.t_slow < 0.0: sb.t_slow = t
	if sb.t_slow < 0.0: return
	var row := {"t": t}
	for sd in ["l", "r"]:
		row["ra_" + sd] = (jp.call("foot_" + sd) as Vector3) - pel
		row["rt_" + sd] = (jp.call("ball_" + sd) as Vector3) - pel
		row["rw_" + sd] = (jp.call("hand_" + sd) as Vector3) - pel
	(sb.rows as Array).append(row)

func _seabed_end() -> String:
	if not rec.has("sb"): return ""
	var sb: Dictionary = rec.sb
	if sb.slow < B91C_SLOW_MIN: _fail("J73", "slow near the sand for only %.2f s (at least %.1f: under %.2f m/s, centre within %.2f m)" % [sb.slow, B91C_SLOW_MIN, B91C_SLOW_V, B91C_NEAR])
	var rows: Array = sb.rows
	var dt := 1.0 / float(tick)
	var vmax := 0.0; var smax := 0.0; var vwho := ""; var vt := 0.0; var swho := ""; var st := 0.0
	var wv := 0.0; var ws := 0.0
	var prev := {}
	var nm := {"ra_l": "left ankle", "ra_r": "right ankle", "rt_l": "left toe", "rt_r": "right toe", "rw_l": "left wrist", "rw_r": "right wrist", "": "-"}
	for i in range(1, rows.size()):
		var rw: Dictionary = rows[i]; var rp: Dictionary = rows[i - 1]
		for k in ["ra_l", "ra_r", "rt_l", "rt_r", "rw_l", "rw_r"]:
			var v: float = ((rw[k] as Vector3) - (rp[k] as Vector3)).length() / dt
			if k.begins_with("rw_"):
				wv = maxf(wv, v)
				if prev.has(k): ws = maxf(ws, absf(v - float(prev[k])))
				prev[k] = v
				continue
			if v > vmax: vmax = v; vwho = k; vt = rw.t
			if prev.has(k) and absf(v - float(prev[k])) > smax: smax = absf(v - float(prev[k])); swho = k; st = rw.t
			prev[k] = v
	if vmax > B91C_LEG_V: _fail("J73", "slow near the sand, her %s moves %.2f m/s against her pelvis at %.2f s (at most %.1f: no leg whip)" % [nm[vwho], vmax, vt, B91C_LEG_V])
	if smax > B91C_LEG_STEP: _fail("J73", "slow near the sand, her %s's speed against her pelvis steps %.2f m/s in one tick at %.2f s (at most %.1f: no pop)" % [nm[swho], smax, st, B91C_LEG_STEP])
	return "; slow near the sand: from %.2f s, %.2f s in all; legs vs pelvis %.2f m/s (%s %.2f s), step %.2f (%s %.2f s); wrists %.2f m/s, step %.2f (reported); after letting go longest in %.0f-%.0f deg %.2f s" % [
		sb.t_slow, sb.slow, vmax, nm[vwho], vt, smax, nm[swho], st, wv, ws, LETGO_BAND.x, LETGO_BAND.y, sb.band_max]

# ---------------------------------------------------------------- (rethink L3) J74: the legs on the sand
## J74 legs on the sand (rethink L3, Gary 11 Dec: contact with the seabed is sensed, not scripted). B44, B91b, B91c, B91d:
##                 every tick, no point of either leg (thigh, knee, shin and ankle spheres at the mannequin's radii, the
##                 sole plate's points, the toe's tip) is more than SL_PEN into the sand; a point resting on it (within
##                 SL_TOUCH of it) slides at most SL_SLIDE along it from where it touched down, until it lifts; while she is
##                 slow near the sand (J73's B91C_SLOW_V, B91C_NEAR, the stick let go, before the case's stick) or a leg point rests on it, no knee, ankle or toe tip
##                 moves faster than B91C_LEG_V against her pelvis, nor does its speed step more than B91C_LEG_STEP in a tick
const SL_CASES := ["B44 ", "B91b ", "B91c ", "B91d "]
const SL_PEN := 0.01               # m into the sand
const SL_TOUCH := 0.005            # m: within this of the sand a point rests on it
const SL_SLIDE := 0.015            # m
func _sl_on() -> bool:
	if not cur.is_empty() and OS.has_environment("BS_SL_ALL"): return true     # (probe) J74 on every case
	return not cur.is_empty() and SL_CASES.any(func(c): return (cur.name as String).begins_with(c))
## [name, point, radius] of the leg's flesh
func _sl_points(p: Dictionary) -> Array:
	var out := []
	for sd in ["L", "R"]:
		var lg: Dictionary = p["leg" + sd]
		var ik: Dictionary = lg.ik
		out.append(["thigh" + sd, (ik.root as Vector3).lerp(ik.mid, 0.5), 0.048])
		out.append(["knee" + sd, ik.mid, 0.038])
		out.append(["shin" + sd, (ik.mid as Vector3).lerp(ik.eff, 0.5), 0.034])
		out.append(["ankle" + sd, ik.eff, 0.03])
		var soles := _sole_points_full(lg.finMat)
		if lg.has("toeMat"):
			var tm: Transform3D = lg.toeMat
			_toe_points(soles, tm)
			out.append(["toe" + sd, tm * Vector3(0, rig.toe_len, 0), 0.0])
		for i in soles.size(): out.append(["sole%d%s" % [i, sd], soles[i], 0.0])
	return out
func _sandleg_row(p: Dictionary, dt: float) -> void:
	if not rec.has("sl"): rec.sl = {"pen": 0.0, "pen_who": "", "pen_t": 0.0, "slide": 0.0, "slide_who": "", "slide_t": 0.0, "touch": {}, "runs": [],
		"v": 0.0, "v_who": "", "v_t": 0.0, "st": 0.0, "st_who": "", "st_t": 0.0, "prev": {}, "pv": {}, "min_gap": INF, "gap_who": "", "gap_t": 0.0, "ticks": 0}
	var sl: Dictionary = rec.sl
	var any_touch := false
	var sy := _sand_y(p.pelvisPos)
	for pt in _sl_points(p):
		var nm: String = pt[0]
		var q: Vector3 = pt[1]
		var y := _sand_y(q) if not is_finite(sy) else sy
		if not is_finite(y): continue
		var gap: float = q.y - float(pt[2]) - y
		if gap < sl.min_gap: sl.min_gap = gap; sl.gap_who = nm; sl.gap_t = t
		if -gap > sl.pen: sl.pen = -gap; sl.pen_who = nm; sl.pen_t = t
		var tc: Dictionary = sl.touch
		if gap < SL_TOUCH:
			any_touch = true
			if not tc.has(nm): tc[nm] = {"at": Vector2(q.x, q.z), "t0": t}
			var d: float = (Vector2(q.x, q.z) - (tc[nm].at as Vector2)).length()
			if d > sl.slide: sl.slide = d; sl.slide_who = nm; sl.slide_t = t
		elif tc.has(nm):
			(sl.runs as Array).append([nm, tc[nm].t0, t])
			tc.erase(nm)
	if any_touch: sl.ticks += 1
	var sw = body.motor.swimmer
	var vh := Vector2(sw.vel.x, sw.vel.z).length()
	var stick_t: float = cur.opts.seabed.stick if cur.opts.has("seabed") else INF
	var near: bool = any_touch or (vh < B91C_SLOW_V and sw.body_centre_y() - sy < B91C_NEAR and sw.input_mag < 0.05 and t < stick_t)
	var pel: Vector3 = p.pelvisPos
	var cur_rel := {}
	for sd in ["L", "R"]:
		var lg: Dictionary = p["leg" + sd]
		cur_rel["knee" + sd] = (lg.ik.mid as Vector3) - pel
		cur_rel["ankle" + sd] = (lg.ik.eff as Vector3) - pel
		cur_rel["toe" + sd] = ((lg.toeMat as Transform3D) * Vector3(0, 0.032, 0) if lg.has("toeMat") else (lg.finMat as Transform3D) * Vector3(0, SOLE_TOE, -0.046)) - pel
	var prev: Dictionary = sl.prev
	var pv: Dictionary = sl.pv
	var nv := {}
	if near and not prev.is_empty():
		for k in cur_rel:
			var v: float = ((cur_rel[k] as Vector3) - (prev[k] as Vector3)).length() / dt
			nv[k] = v
			if v > sl.v: sl.v = v; sl.v_who = k; sl.v_t = t
			if pv.has(k) and absf(v - float(pv[k])) > sl.st: sl.st = absf(v - float(pv[k])); sl.st_who = k; sl.st_t = t
	sl.prev = cur_rel if near else {}
	sl.pv = nv
func _sandleg_end() -> String:
	if not rec.has("sl"): return ""
	var sl: Dictionary = rec.sl
	for nm in sl.touch: (sl.runs as Array).append([nm, sl.touch[nm].t0, t])
	if sl.pen > SL_PEN: _fail("J74", "her %s %.1f mm into the sand at %.2f s (at most %.0f)" % [sl.pen_who, sl.pen * 1000.0, sl.pen_t, SL_PEN * 1000.0])
	if sl.slide > SL_SLIDE: _fail("J74", "her %s slid %.1f mm on the sand while resting on it at %.2f s (at most %.0f)" % [sl.slide_who, sl.slide * 1000.0, sl.slide_t, SL_SLIDE * 1000.0])
	if sl.v > B91C_LEG_V: _fail("J74", "near the sand her %s moves %.2f m/s against her pelvis at %.2f s (at most %.1f: no leg whip)" % [sl.v_who, sl.v, sl.v_t, B91C_LEG_V])
	if sl.st > B91C_LEG_STEP: _fail("J74", "near the sand her %s's speed against her pelvis steps %.2f m/s in one tick at %.2f s (at most %.1f: no pop)" % [sl.st_who, sl.st, sl.st_t, B91C_LEG_STEP])
	# the contacts, merged per limb (knee, shin, foot...) into time spans
	var spans := {}
	for r in sl.runs:
		var limb: String = (r[0] as String).rstrip("0123456789LR") + (r[0] as String).right(1)
		if not spans.has(limb): spans[limb] = []
		(spans[limb] as Array).append(Vector2(r[1], r[2]))
	var parts := []
	for limb in spans:
		var arr: Array = spans[limb]
		arr.sort_custom(func(a, b): return a.x < b.x)
		var merged := []
		for v in arr:
			if merged.size() > 0 and v.x <= (merged[-1] as Vector2).y + 0.05: merged[-1] = Vector2(merged[-1].x, maxf(merged[-1].y, v.y))
			else: merged.append(v)
		var ss := []
		for v in merged: ss.append("%.2f-%.2f" % [v.x, v.y])
		parts.append("%s %s" % [limb, " ".join(ss.slice(0, 6))])
	return "; legs on the sand: closest %.1f mm (%s %.2f s), deepest %.1f mm, %d ticks touching, slide %.1f mm (%s), legs vs pelvis %.2f m/s (%s %.2f s), step %.2f (%s %.2f s)%s" % [
		sl.min_gap * 1000.0, sl.gap_who, sl.gap_t, sl.pen * 1000.0, sl.ticks, sl.slide * 1000.0, sl.slide_who, sl.v, sl.v_who, sl.v_t, sl.st, sl.st_who, sl.st_t,
		(", touching: " + "; ".join(parts)) if parts.size() > 0 else ""]

# ---------------------------------------------------------------- (lever 5 round 2) B91x: no half-trim after letting go
const LETGO_SETTLE := 2.5          # s after letting go: by then she floats or trims
const LETGO_FLOAT := 20.0          # deg off plumb or less: a float
const LETGO_TRIM := 80.0           # deg off plumb or more: a trim
const LETGO_BAND := Vector2(30.0, 70.0)   # deg: the half-trim
const LETGO_HOLD := 1.0            # s: the most she may stay in it
func _letgo_row(p: Dictionary, dt: float) -> void:
	var ax: Vector3 = (p.neckPos - p.pelvisPos).normalized()
	var deg := rad_to_deg(acos(clampf(ax.y, -1.0, 1.0)))
	var tg: float = cur.opts.letgo
	if not rec.has("lg"): rec.lg = {"band": 0.0, "band_max": 0.0, "at_settle": NAN, "lo": INF, "hi": -INF}
	var lg: Dictionary = rec.lg
	if t < tg: return
	if deg >= LETGO_BAND.x and deg <= LETGO_BAND.y:
		lg.band += dt
		lg.band_max = maxf(lg.band_max, lg.band)
	else:
		lg.band = 0.0
	if t >= tg + LETGO_SETTLE:
		if is_nan(lg.at_settle): lg.at_settle = deg
		lg.lo = minf(lg.lo, deg); lg.hi = maxf(lg.hi, deg)
		if deg > LETGO_FLOAT and deg < LETGO_TRIM: _fail("J72", "let go at %.1f s, %.1f s on her trunk is %.0f deg off plumb: neither a float (%.0f or less) nor a trim (%.0f or more)" % [tg, t - tg, deg, LETGO_FLOAT, LETGO_TRIM])
	if lg.band > LETGO_HOLD: _fail("J72", "let go at %.1f s, her trunk held %.0f-%.0f deg off plumb for over %.1f s (a half-trim)" % [tg, LETGO_BAND.x, LETGO_BAND.y, LETGO_HOLD])

func _letgo_end() -> String:
	if not rec.has("lg"): return ""
	var lg: Dictionary = rec.lg
	return "; let go: trunk %.0f deg off plumb %.1f s on, %.0f-%.0f after, longest in %.0f-%.0f deg %.2f s" % [lg.at_settle, LETGO_SETTLE, lg.lo, lg.hi, LETGO_BAND.x, LETGO_BAND.y, lg.band_max]

# ---------------------------------------------------------------- (hover legs) J77: the hover's legs trail behind
const HL_B91 := Vector2(16.0, 20.0)      # s: B91's hover (check_swim_calib REST_DESCENT: let go at 8 s, the legs in trim by ~11.5 s, at rest from ~16 s)
const HL_B91C := Vector2(13.0, 17.5)     # s: B91c's hover with descend held: legs in trim from ~11.5 s (m02 TRIM_FOLD_V, TRIM_FOLD_W), slow near the sand from ~12.4 s (J73), until the button's let-go (B91C_LETGO)
const HL_KNEE_MAX := 45.0                # deg: a diver's trailing hover bends the knee 20-45
const HL_SHIN_MAX := 35.0                # deg: the shin off the trunk's line (backward): fins a little raised, not a shin straight up (the old trim: ~90)
const HL_TOE_MIN := 0.10                 # m: toe tips over the sand
const HL_GAP := 0.02                     # m: no leg flesh nearer the sand than this (hands only)
const HL_TRUNK := Vector2(80.0, 95.0)    # deg off plumb: level (check_swim_calib rest_trunk_lo/hi)
func _hoverleg_row(p: Dictionary) -> void:
	if not rec.has("hl"): rec.hl = {"knee": 0.0, "knee_t": 0.0, "shin": 0.0, "shin_t": 0.0, "toe": INF, "toe_t": 0.0, "gap": INF, "gap_who": "", "gap_t": 0.0,
		"tr_lo": INF, "tr_hi": -INF, "n": 0, "knee_sum": 0.0, "shin_sum": 0.0}
	var hl: Dictionary = rec.hl
	var sy := _sand_y(p.pelvisPos)
	if not is_finite(sy): return
	for pt in _sl_points(p):
		var gap: float = (pt[1] as Vector3).y - float(pt[2]) - sy
		if gap < hl.gap: hl.gap = gap; hl.gap_who = pt[0]; hl.gap_t = t
	var w: Vector2 = cur.opts.hover_legs
	if t < w.x or t > w.y: return
	# the trunk's line: pelvis -> chest (Route A lever 1: it was pelvis -> neck, but the neck is not the trunk; on the
	# measured body's 0.208 m neck, against Thalassa's 0.118, the head-up hover's neck tipped that line 1 deg up and the
	# shins read 1 deg further off it with the legs where they were, B91 / B91c)
	var ax: Vector3 = ((p.chestPos as Vector3) - (p.pelvisPos as Vector3)).normalized()
	var tr := rad_to_deg(acos(clampf(ax.y, -1.0, 1.0)))
	hl.tr_lo = minf(hl.tr_lo, tr); hl.tr_hi = maxf(hl.tr_hi, tr)
	hl.n += 1
	for sd in ["L", "R"]:
		var lg: Dictionary = p["leg" + sd]
		var hip: Vector3 = lg.ik.root; var kn: Vector3 = lg.ik.mid; var an: Vector3 = lg.ik.eff
		var flex := 180.0 - rad_to_deg((hip - kn).angle_to(an - kn))
		var shin := rad_to_deg((an - kn).angle_to(-ax))
		hl.knee_sum += flex * 0.5; hl.shin_sum += shin * 0.5
		if flex > hl.knee: hl.knee = flex; hl.knee_t = t
		if shin > hl.shin: hl.shin = shin; hl.shin_t = t
		if lg.has("toeMat"):
			var ty: float = ((lg.toeMat as Transform3D) * Vector3(0, 0.032, 0)).y - sy
			if ty < hl.toe: hl.toe = ty; hl.toe_t = t
func _hoverleg_end() -> String:
	if not rec.has("hl"): return ""
	var hl: Dictionary = rec.hl
	var w: Vector2 = cur.opts.hover_legs
	if hl.n == 0: _fail("J77", "no hover rows in %.1f-%.1f s" % [w.x, w.y]); return ""
	if hl.knee > HL_KNEE_MAX: _fail("J77", "hovering, a knee bent %.0f deg at %.2f s (at most %.0f: the legs trail)" % [hl.knee, hl.knee_t, HL_KNEE_MAX])
	if hl.shin > HL_SHIN_MAX: _fail("J77", "hovering, a shin %.0f deg off the trunk's line at %.2f s (at most %.0f: no shin standing up)" % [hl.shin, hl.shin_t, HL_SHIN_MAX])
	if hl.toe < HL_TOE_MIN: _fail("J77", "hovering, a toe %.3f m over the sand at %.2f s (at least %.2f)" % [hl.toe, hl.toe_t, HL_TOE_MIN])
	if hl.gap < HL_GAP: _fail("J77", "her %s %.1f mm from the sand at %.2f s (at least %.0f: hands only)" % [hl.gap_who, hl.gap * 1000.0, hl.gap_t, HL_GAP * 1000.0])
	if hl.tr_lo < HL_TRUNK.x or hl.tr_hi > HL_TRUNK.y: _fail("J77", "hovering, her trunk %.0f-%.0f deg off plumb (level: %.0f-%.0f)" % [hl.tr_lo, hl.tr_hi, HL_TRUNK.x, HL_TRUNK.y])
	return "; hover legs %.1f-%.1f s: knees max %.1f deg (mean %.1f), shins off trunk max %.1f deg (mean %.1f), toes min %.3f m, trunk %.1f-%.1f deg; closest leg to sand %.1f mm (%s %.2f s)" % [
		w.x, w.y, hl.knee, hl.knee_sum / hl.n, hl.shin, hl.shin_sum / hl.n, hl.toe, hl.tr_lo, hl.tr_hi, hl.gap * 1000.0, hl.gap_who, hl.gap_t]

# ---------------------------------------------------------------- (living hover) J82-J86, B91c
## Gary 11 Dec: "Make sure motion is as natural as possible. Not robotic." The naturalness critique of B91c at c89eb7d
## (plans/girl_body/motion_hybrid/hover_legs/critique/natural_critique.md, faults 4, 5, 7, 8; its bands are its own
## judgement, set clearly outside the measured robotic values). Measured on the drawn skeleton and the motor:
##  J82 living hover  in the held hover (LV_HOVER, the descend button held, palms down): the pelvis wanders LV_PEL_H mm
##                    across the sand (the widest two of its places) and LV_PEL_V mm up and down; the motor's speed is never
##                    under LV_ZERO for more than LV_ZERO_S (no dead-band snap to rest), its RMS is inside LV_RMS (a slow
##                    drift, not a frozen body nor a coast) and it steps at most LV_STEP in a tick
##  J83 balance       each palm that comes to rest on the sand (either hand's reflex contact, before the stick; onsets within
##                    LV_MERGE s are one) settles her chest LV_SETTLE mm toward the sand, its lowest LV_SETTLE_T s after the
##                    contact, and she rises back LV_RECOVER of it within LV_RECOVER_S of the lowest; at the swim-off her chest
##                    has risen LV_PUSH mm over its height at the stick by the tick the motor's speed along her heading has
##                    risen LV_GO over its value at the stick (r8 push: along her heading, the push's up-and-back is not a move off) (her fingertips' push comes before the swim: the critique's "the 18.53 s rise is the
##                    motor's"). (push lift: from the stick, no longer the LV_PUSH_S s before the move: with the palms held
##                    through the push and peeled one by one, natural_critique_r2 T1, the push ends and holds her up a peel
##                    lag, J78 0.10 s or more, before she can move off; LV_PUSH_S is kept for the report)
##  J84 head          over LV_HOVER her face (the head's -z) is pitched LV_NOSE deg (looking ahead and down, not at her navel)
##                    for at least LV_NOSE_SHARE of the ticks, its mean inside too; at the swim-off it lifts at least LV_LIFT deg
##                    from the stick to the tick her speed first passes LV_LIFT_V
##  J85 legs          over LV_LEGS the two knees' correlation lies inside LV_CORR (not one mirrored oscillator), their mean
##                    difference is at least LV_KDIFF deg, the toes' spacing across her body varies at least LV_TOE_SPAN; at the
##                    swim-off one knee leaves its rest (LV_ONSET deg) at least LV_LEAD s before the other
##  J86 approach arms (natural_critique fault 9: "both arms swing forward together into a crooked, chicken-wing push-up
##                    shape") as she slows into her trim the two elbows leave the trail (LV_FLARE_ONSET deg over their bend at
##                    LV_FLARE.x) at least LV_FLARE_LAG s apart, and through the glide-in (LV_GLIDE_IN) a free arm's elbow (the
##                    hand's reflex weight under LV_FREE_W: a reflex reach is limb_reflex's arm) is bent LV_GLIDE_ELBOW deg on average
## (r3 flow; natural_critique_r2 T3, T4, T5, Gary 11 Dec "as natural as possible, not robotic"; the bands are the
## critique's own pass checks) B91c:
##  J87 swim-off pull  the first stroke out of the seabed hover: from the stick to FL_PULL_S on, every tick a hand is
##                    the rig's (its reflex weight under LV_FREE_W) its forearm lies FL_FOREARM deg or more off plumb (no
##                    forearm hanging under her), its elbow is bent FL_ELBOW deg or less and its wrist is FL_WRIST m or more
##                    over the sand; the two pulls start (the wrist swept FL_ONSET m back along her body, shoulder to wrist
##                    on the pelvis-neck line, from its most forward place since its reflex let it go) FL_PULL_LAG s apart or more
##  J88 head nod       after the swim-off's lift (the face's highest pitch in the FL_LIFT_S s after the stick) the face's pitch
##                    changes at most FL_NOD deg in any FL_NOD_S s window over FL_NOD_T s; it eases into the cruise look
##                    (its mean over the case's last FL_CRUISE_S s) over FL_EASE s or more (10 % to 90 % of the way); and
##                    within FL_LOW_S s of the lift it is never lower than the hover look (J84's mean)
##  J89 approach dip   before the hands' reflex first notices the sand (either hand leaves idle), both wrists stay FL_DIP m
##                    or more over it (the flare and the long glide arm do not point down at sand she has not felt), and
##                    from the flare the wrists are FL_SPAN m apart at most (r4 launch, R4: no aeroplane arms)
## (r4 launch) J87's forearm band 40 deg (R1; every tick over 0.3 m/s whoever holds the hand is J78 swim-off's); J90 launch (LN_*, R2), in _launch_end
const FL_PULL_S := 1.5
const FL_FOREARM := 40.0             # (r4 launch, R1: 35 -> 40, the critique r3 band)
const FL_ELBOW := 90.0
const FL_WRIST := 0.150
const FL_ONSET := 0.05
const FL_PULL_LAG := 0.08
const FL_LIFT_S := 1.0
const FL_NOD := 25.0
const FL_NOD_S := 0.5
const FL_NOD_T := 3.0
const FL_CRUISE_S := 0.5
const FL_EASE := 0.8
const FL_LOW_S := 1.0
## (r4 launch; natural_critique_r3 R4) RE-BASED 250 -> 150 mm. The derivation: before she has felt the sand her hand
## may hang relaxed, fingers down, so its lowest point is the fingertips, TOUCH_TIP 0.106 m along the fingers from the
## wrist (limb_reflex; the body_skin hand blob); the fend keeps a swimming hand's skin FEND_SWIM_CLEAR 0.035 m off a
## surface (limb_reflex). 0.106 + 0.035 = 0.141 m, rounded up to 0.150: a wrist this high cannot touch sand with any
## part of a relaxed hand. 250 mm was a height band with no such reason, and only a near-level arm reaches it from
## shoulders 0.25-0.30 m over the sand: it carried the arms out wide (r3 flow's HV_CLEAR 0.31 m, the aeroplane)
const FL_DIP := 0.150
const FL_SPAN := 0.80              # m: (r4 launch, R4) the wrists apart at most from the flare to the notice (3.1 x her 0.254 m shoulders; the critique's 2.2 x span band is 0.56 m: report)
## (r4 launch; natural_critique_r3 R2, Gary 11 Dec "as natural as possible, not robotic") J90 launch, B91c/B91d: in the
## LN_WIN s after her last palm leaves the sand her speed rises at most LN_ACC m/s2 (over LN_ACC_S s), from LN_V.x to LN_V.y m/s
## takes LN_RAMP s or more, and she is at most LN_V1 m/s LN_V1_S s after the palm; in the LN_GATHER_S s before her first
## downbeat a knee is bent LN_GATHER deg or more (she gathers, then kicks: r3 surged 0.13 -> 1.46 m/s in 0.4 s, 5.1 m/s2, on
## knees at 10-14 deg). The bands are the critique's
const LN_WIN := 1.0
const LN_ACC := 3.0
const LN_ACC_S := 0.1
const LN_V := Vector2(0.15, 1.0)
const LN_RAMP := 0.6
const LN_V1 := 1.4
const LN_V1_S := 1.0
const LN_GATHER := 30.0
const LN_GATHER_S := 0.2
## (r7 ceiling, fault 1; critique ceiling_r5: "the legs snap straight in one frame at the end of the kick-off", right knee
## 27 -> 11 deg in one 8 ms tick at 120 Hz, 26 -> 9 in one film frame) J95 launch knee snap, B91c/B91d: from the last palm
## leaving the sand to KS_WIN s after, each drawn knee turns at most KS_RATE deg/s, measured over KS_DT s (at least one tick).
## Before: 410 / 521 / 1331 deg/s at 20 / 30 / 120 Hz (the sweep's end); after: 220-260 (the sweep itself, ~35 deg in 0.2 s)
const KS_WIN := 1.5
const KS_DT := 1.0 / 30.0
const KS_RATE := 330.0
const LV_HOVER := Vector2(14.5, 17.5)
const GD_DRIVE := Vector2(6.0, 12.0)   # (spine r3, Fable critique_trunk.md rank 3; motion r8 asks protraction under ~8 mm past the rest... measured from the rest incl. its 3 mm) mm forward of the rest in the push
const GD_PUSH_ON := 6.0                 # mm forward of the rest: the drive has begun
## (r7 ceiling, fault 3; critique ceiling_r5: "the rest is alive only in the hands and head": trunk 0.19 deg, knees 31 / 26
## deg within 2 for 9 s) J98 rest life, B91c (the living cases): over LV_HOVER her trunk (pelvis to chest) turns RL_TRUNK deg or
## more, and her two knees' ranges add to RL_KNEES deg or more (the breath's lift and her legs' give to it; jitter is J11's).
## Before: trunk 0.19, knees 2.3 + 1.5 (120 Hz)
const RL_TRUNK := 1.0
const RL_KNEES := 5.0
const LV_LEGS := Vector2(13.0, 17.5)
const LV_PEL_H := Vector2(8.0, 30.0)
const LV_PEL_V := Vector2(4.0, 15.0)
const LV_ZERO := 1e-4
const LV_ZERO_S := 0.2
const LV_RMS := Vector2(0.005, 0.03)
const LV_STEP := 0.01
const LV_MERGE := 0.3
const LV_SETTLE := Vector2(3.0, 10.0)
const LV_SETTLE_T := Vector2(0.2, 0.8)
const LV_RECOVER := 0.4
const LV_RECOVER_S := 0.6
const LV_PUSH := Vector2(16.0, 30.0)     # mm: (r8 push: 5-15 -> 16-30) the push shares her rise between the elbows and the shoulder blades (fingers_spine s2_trunk: the motor's ~11 mm left the girdle nothing but the elbows' share), 20-25 mm by the move off; under 16 is the old elbows-only push
const LV_PUSH_S := 0.2
const LV_GO := 0.05                 # m/s: (r8 push) over her speed along her heading at the stick (the push's up-and-back is not a move off)
const LV_NOSE := Vector2(-65.0, -40.0)
const LV_NOSE_SHARE := 0.95
const LV_LOOK_BACK := 0.5           # s: (r5 approach) J84 judges her look from this long after her second hand rests (her eyes come back from it)
const LV_LIFT := 10.0
const LV_LIFT_V := 0.2
const LV_CORR := Vector2(-0.5, 0.5)
const LV_KDIFF := 4.0
const LV_TOE_SPAN := 0.030
const LV_ONSET := 3.0
const LV_LEAD := 0.05
const LV_FLARE := Vector2(7.5, 9.5)
const LV_FLARE_ONSET := 3.0
const LV_FLARE_LAG := 0.08
const LV_GLIDE_IN := Vector2(9.3, 13.2)
const LV_FREE_W := 0.02
const LV_GLIDE_ELBOW := Vector2(20.0, 50.0)
func _living_row(p: Dictionary) -> void:
	if not p.has("skel"): return
	if not rec.has("lv"): rec.lv = []
	var sk: Dictionary = p.skel
	var sw = body.motor.swimmer
	var o: Dictionary = rig.reflex_out
	var hb: Basis = (sk["head"] as Transform3D).basis
	var fz: Vector3 = (hb * Vector3(0, 0, -1)).normalized()
	# (touch fix, model-agnostic) J83's chest height is read at the rib cage's breathing pivot (body_rig breath_pivot), the
	# point of the chest her breath does not move: on Thalassa's skeleton that IS spine_03's origin, where it was read; on
	# the measured one the pivot keeps its place in the trunk, 0.066 m up spine_03, and the origin under it swings 3.3 mm
	# against each breath, which read as a settle of 5.5 mm with 1.4 back (B91c; at the pivot 4.0 and 3.1, main 3.8 and 3.4)
	var r := {"t": t, "pel": (sk["pelvis"] as Transform3D).origin, "ch": ((sk["spine_03"] as Transform3D) * (rig.breath_pivot() as Vector3)).y,
		"tr": rad_to_deg(((sk["spine_03"] as Transform3D).origin - (sk["pelvis"] as Transform3D).origin).angle_to(Vector3.UP)),
		"nose": rad_to_deg(asin(clampf(fz.y, -1.0, 1.0))), "v": sw.vel.length(), "vh": Vector2(sw.vel.x, sw.vel.z).length(), "vf": sw.vel.dot(sw.forward(sw.yaw, 0.0)),
		"c": bool((o.get("L", {}) as Dictionary).get("contact", false)) or bool((o.get("R", {}) as Dictionary).get("contact", false)),
		"gz": _girdle_z(sk),
		"sL": ((sk["upperarm_l"] as Transform3D).origin.y - (sk["pelvis"] as Transform3D).origin.y) * 1000.0,
		"sR": ((sk["upperarm_r"] as Transform3D).origin.y - (sk["pelvis"] as Transform3D).origin.y) * 1000.0}
	var hx: Vector3 = (sk["thigh_r"] as Transform3D).origin - (sk["thigh_l"] as Transform3D).origin
	hx.y = 0.0
	for sd in ["L", "R"]:
		var lg: Dictionary = p["leg" + sd]
		var hip: Vector3 = lg.ik.root; var kn: Vector3 = lg.ik.mid; var an: Vector3 = lg.ik.eff
		r["k" + sd] = 180.0 - rad_to_deg((hip - kn).angle_to(an - kn))
		r["toe" + sd] = (lg.toeMat as Transform3D) * Vector3(0, 0.032, 0) if lg.has("toeMat") else an
	r["lat"] = ((r.toeR as Vector3) - (r.toeL as Vector3)).dot(hx.normalized()) if hx.length() > 1e-4 else 0.0
	for sd in ["l", "r"]:     # (J86) each elbow's bend, each hand's reflex weight
		var ash: Vector3 = (sk["upperarm_" + sd] as Transform3D).origin; var ael: Vector3 = (sk["lowerarm_" + sd] as Transform3D).origin; var awr: Vector3 = (sk["hand_" + sd] as Transform3D).origin
		r["e" + sd] = 180.0 - rad_to_deg((ash - ael).angle_to(awr - ael))
		r["w" + sd] = float((o.get(sd.to_upper(), {}) as Dictionary).get("w", 0.0))
		# (J87, J89) the forearm off plumb, the wrist over the sand, the wrist along her body from its shoulder, the
		# reflex's phase
		var fa := awr - ael
		r["fa" + sd] = rad_to_deg(fa.angle_to(Vector3.DOWN)) if fa.length() > 1e-4 else 90.0
		var sy := _sand_y(awr)
		r["wy" + sd] = awr.y - sy if is_finite(sy) else INF
		var ax: Vector3 = (p.neckPos - p.pelvisPos).normalized()
		r["wa" + sd] = (awr - ash).dot(ax)
		r["ph" + sd] = str((o.get(sd.to_upper(), {}) as Dictionary).get("phase", "idle"))
		r["tr" + sd] = _trails_on(sd.to_upper())
		if OS.has_environment("BS_LV_DUMP"): r["sy" + sd] = ash.y - sy if is_finite(sy) else INF; r["wp" + sd] = awr; r["ep" + sd] = ael; r["sp" + sd] = ash
	if OS.has_environment("BS_LV_DUMP"):
		r["ax"] = (p.neckPos - p.pelvisPos).normalized(); r["vel"] = sw.vel
		var ax2: Vector3 = ((p.neckPos as Vector3) - (p.pelvisPos as Vector3)).normalized()
		for s3 in ["L", "R"]:
			var lg3: Dictionary = p["leg" + s3]
			r["sh" + s3] = rad_to_deg(((lg3.ik.eff as Vector3) - (lg3.ik.mid as Vector3)).angle_to(-ax2))
		r["bkl"] = float(rig._cl_bk[-1.0]) if "_cl_bk" in rig else 0.0; r["bkr"] = float(rig._cl_bk[1.0]) if "_cl_bk" in rig else 0.0; r["cel"] = float(rig._cl_e[-1.0]); r["cer"] = float(rig._cl_e[1.0])
	# (r4 launch) J89's wrist span (R4); J90's first downbeat: s since the motor's first downbeat of a push-off began (-1: none)
	r["span"] = ((sk["hand_l"] as Transform3D).origin - (sk["hand_r"] as Transform3D).origin).length()
	r["ld"] = float(sw.launch_downbeat()) if sw.has_method("launch_downbeat") else -1.0
	# (r5 approach) J91: each wrist from its shoulder (world); J92: a stroke under way (a leg downbeat or the push-off's
	# sweep, the motor's; an arm pull of the swim-off, the rig's _fl: started and not yet through)
	for sd in ["l", "r"]:
		r["wr" + sd] = (sk["hand_" + sd] as Transform3D).origin - (sk["upperarm_" + sd] as Transform3D).origin
	var pull := false
	if not rig._fl.is_empty():
		for s2 in [-1.0, 1.0]:
			if float(rig._fl.on[s2]) >= 0.0 and float(rig._fl.u[s2]) < 0.98: pull = true
	r["stk"] = (sw.has_method("kick_down") and sw.kick_down()) or pull
	r["pull"] = pull
	(rec.lv as Array).append(r)

func _living_end() -> String:
	if not rec.has("lv"): return ""
	var rows: Array = rec.lv
	var stick: float = cur.opts.living
	var at := func(tt: float) -> int:
		for i in rows.size():
			if float(rows[i].t) >= tt - 1e-6: return i
		return rows.size() - 1
	var dt := 1.0 / float(tick)
	# ---- (r7 ceiling, fault 3) J98 rest life
	var rl := rows.filter(func(r): return r.t >= LV_HOVER.x - 1e-6 and r.t <= LV_HOVER.y + 1e-6)
	var rl_txt := ""
	if rl.size() > 2:
		var lo := {"tr": INF, "kL": INF, "kR": INF, "sL": INF, "sR": INF}; var hi := {"tr": -INF, "kL": -INF, "kR": -INF, "sL": -INF, "sR": -INF}
		for r in rl:
			for k in lo: lo[k] = minf(lo[k], float(r[k])); hi[k] = maxf(hi[k], float(r[k]))
		var tr_rg: float = hi.tr - lo.tr; var kn_rg: float = (hi.kL - lo.kL) + (hi.kR - lo.kR)
		if tr_rg < RL_TRUNK: _fail("J98", "rest life: her trunk turns %.2f deg over the rest %.1f-%.1f s (at least %.1f: she breathes, not a statue from the shoulders back)" % [tr_rg, LV_HOVER.x, LV_HOVER.y, RL_TRUNK])
		if kn_rg < RL_KNEES: _fail("J98", "rest life: her knees move %.1f deg between them over the rest (at least %.1f: her legs drift)" % [kn_rg, RL_KNEES])
		rl_txt = "; rest life %.1f-%.1f s: trunk %.2f deg, knees %.1f + %.1f deg, shoulders over the pelvis L %.1f R %.1f mm" % [LV_HOVER.x, LV_HOVER.y, tr_rg, hi.kL - lo.kL, hi.kR - lo.kR, hi.sL - lo.sL, hi.sR - lo.sR]
	rec["rl_txt"] = rl_txt
	# ---- J82 living hover
	var hv := rows.filter(func(r): return r.t >= LV_HOVER.x - 1e-6 and r.t <= LV_HOVER.y + 1e-6)
	var diam := 0.0; var vlo := INF; var vhi := -INF; var zr := 0.0; var zmax := 0.0; var ss := 0.0; var step := 0.0; var step_t := 0.0
	for i in hv.size():
		var a: Vector3 = hv[i].pel
		vlo = minf(vlo, a.y); vhi = maxf(vhi, a.y)
		for j in range(i + 1, hv.size()):
			var b: Vector3 = hv[j].pel
			diam = maxf(diam, Vector2(a.x - b.x, a.z - b.z).length())
		zr = zr + dt if float(hv[i].v) < LV_ZERO else 0.0
		zmax = maxf(zmax, zr)
		ss += float(hv[i].v) * float(hv[i].v)
		if i > 0 and absf(float(hv[i].v) - float(hv[i - 1].v)) > step: step = absf(float(hv[i].v) - float(hv[i - 1].v)); step_t = hv[i].t
	var rms := sqrt(ss / maxf(1.0, hv.size()))
	var pv := (vhi - vlo) * 1000.0
	if diam * 1000.0 < LV_PEL_H.x or diam * 1000.0 > LV_PEL_H.y: _fail("J82", "held hover %.1f-%.1f s: pelvis wanders %.1f mm across the sand (%.0f-%.0f: alive, not pinned)" % [LV_HOVER.x, LV_HOVER.y, diam * 1000.0, LV_PEL_H.x, LV_PEL_H.y])
	elif pv < LV_PEL_V.x or pv > LV_PEL_V.y: _fail("J82", "held hover: pelvis bobs %.1f mm (%.0f-%.0f)" % [pv, LV_PEL_V.x, LV_PEL_V.y])
	elif zmax > LV_ZERO_S: _fail("J82", "held hover: the motor's speed sits at zero %.2f s (at most %.1f: no snap to rest)" % [zmax, LV_ZERO_S])
	elif rms < LV_RMS.x or rms > LV_RMS.y: _fail("J82", "held hover: drift speed RMS %.4f m/s (%.3f-%.3f)" % [rms, LV_RMS.x, LV_RMS.y])
	elif step > LV_STEP: _fail("J82", "held hover: the motor's speed steps %.4f m/s in a tick at %.2f s (at most %.2f)" % [step, step_t, LV_STEP])
	var txt := "; living hover %.1f-%.1f s: pelvis across %.1f mm, bob %.1f mm, speed RMS %.4f m/s, zero run %.2f s, step %.4f" % [LV_HOVER.x, LV_HOVER.y, diam * 1000.0, pv, rms, zmax, step]
	# ---- J83 balance: the settle onto each palm, the push at the swim-off
	var ons := []
	for i in range(1, rows.size()):
		if rows[i].c and not rows[i - 1].c and float(rows[i].t) < stick and (ons.is_empty() or float(rows[i].t) - float(ons[-1]) > LV_MERGE): ons.append(float(rows[i].t))
	var st_parts := []
	if ons.is_empty(): _fail("J83", "no palm came to rest on the sand before the stick")
	for tc: float in ons:
		var i0: int = at.call(tc)
		var y0: float = rows[i0].ch
		var ymin := INF; var tmin := tc
		for i in range(i0, rows.size()):
			if float(rows[i].t) > tc + LV_SETTLE_T.y + 1e-6: break
			if float(rows[i].ch) < ymin: ymin = rows[i].ch; tmin = rows[i].t
		var d := (y0 - ymin) * 1000.0
		var back := -INF
		for i in range(at.call(tmin), rows.size()):
			if float(rows[i].t) > tmin + LV_RECOVER_S + 1e-6: break
			back = maxf(back, (float(rows[i].ch) - ymin) * 1000.0)
		st_parts.append("%.2f s: %.1f mm at +%.2f s, back %.1f" % [tc, d, tmin - tc, back])
		if d < LV_SETTLE.x or d > LV_SETTLE.y: _fail("J83", "a palm rests at %.2f s and her chest settles %.1f mm (%.0f-%.0f: she feels her hands)" % [tc, d, LV_SETTLE.x, LV_SETTLE.y])
		elif tmin - tc < LV_SETTLE_T.x: _fail("J83", "a palm rests at %.2f s and her chest is lowest %.2f s on (%.1f-%.1f)" % [tc, tmin - tc, LV_SETTLE_T.x, LV_SETTLE_T.y])
		elif back < LV_RECOVER * d: _fail("J83", "a palm rests at %.2f s, she settles %.1f mm and rises back only %.1f within %.1f s" % [tc, d, back, LV_RECOVER_S])
	var i_go := -1
	# (r8 push) moving off is her speed along her heading, no longer the motor's whole speed: the push now lifts her 20-25 mm
	# up her arms and straight up (up and back, peak ~0.095 m/s), which is not a move off; the creep over the last palm and the swim are
	var v_st: float = rows[at.call(stick)].vf
	for i in rows.size():
		if float(rows[i].t) >= stick - 1e-6 and float(rows[i].vf) - v_st > LV_GO: i_go = i; break
	var push := NAN
	var push_w := NAN
	if i_go > 0:
		push = (float(rows[i_go].ch) - float(rows[at.call(stick)].ch)) * 1000.0
		push_w = (float(rows[i_go].ch) - float(rows[at.call(float(rows[i_go].t) - LV_PUSH_S)].ch)) * 1000.0
		if push < LV_PUSH.x or push > LV_PUSH.y: _fail("J83", "swim-off: her chest has risen %.1f mm from the stick when she moves off (%.0f-%.0f: the fingertips' push)" % [push, LV_PUSH.x, LV_PUSH.y])
	else: _fail("J83", "swim-off: she never moved off")
	txt += "; balance: settles %s; push %.1f mm from the stick to moving off at %.2f s (%.1f in its last %.1f s)" % ["; ".join(st_parts), push, float(rows[i_go].t) if i_go >= 0 else NAN, push_w, LV_PUSH_S]
	# ---- (spine r2) J100 girdle under load: both shoulders in the rib cage's frame (z to her back, mm): resting on her
	# palms the chest hangs between the shoulder blades (the shoulders sit further back than in the free hover before the
	# first palm), and the push drives them forward along the arms (serratus) before she moves off
	if not ons.is_empty() and i_go > 0:
		var gm := func(a0: float, a1: float) -> float:
			var sm := 0.0; var nn := 0
			for r in rows:
				if float(r.t) >= a0 and float(r.t) <= a1: sm += float(r.gz); nn += 1
			return sm / nn if nn > 0 else NAN
		var g_pre: float = gm.call(float(ons[0]) - 0.8, float(ons[0]) - 0.1)
		var g_rest: float = gm.call(LV_HOVER.x, LV_HOVER.y)
		var g_min := INF; var g_on := INF
		for r in rows:
			if float(r.t) < stick or float(r.t) > float(rows[i_go].t) + 0.3: continue
			g_min = minf(g_min, float(r.gz))
			if g_on == INF and float(r.gz) < g_rest - GD_PUSH_ON: g_on = float(r.t)
		var hang := g_rest - g_pre
		var drive := g_rest - g_min
		txt += "; girdle: hang %.1f mm on the palms, push drive %.1f mm (on %.2f s, moves off %.2f s)" % [hang, drive, g_on, float(rows[i_go].t)]
		# the drive is gated (motion r8 grew the push path to share it: 22 mm of chest rise, elbows 15-18 deg); the hang
		# is reported only (it took the seabed-touch rest wrist life, J78; a joint pass with that thread)
		if drive < GD_DRIVE.x or drive > GD_DRIVE.y: _fail("J100", "girdle: the push drives her shoulders %.1f mm forward of the rest (%.0f-%.0f: from the shoulder blades, under the peel's margin)" % [drive, GD_DRIVE.x, GD_DRIVE.y])
		elif g_on > float(rows[i_go].t): _fail("J100", "girdle: the shoulders drive forward only at %.2f s, after she moves off at %.2f s" % [g_on, float(rows[i_go].t)])
	# ---- J84 head
	# (r5 approach) over the held hover from the later of LV_HOVER.x and LV_LOOK_BACK s after her second hand comes to
	# rest (both reflexes in contact): her eyes go with each hand to the sand (limb_reflex's glance) and come back. With
	# her arms trailing until each hand notices the sand (body_rig HV_SWING_*, natural_critique_r4 R1) the second hand
	# comes from its trail and rests at ~15.3 s (at 14.4 s before), and she watched it down past 14.5 s
	var t_both := INF
	for r in rows:
		if float(r.t) >= stick: break
		if str(r.phl) == "contact" and str(r.phr) == "contact": t_both = r.t; break
	var hv_t0 := maxf(LV_HOVER.x, t_both + LV_LOOK_BACK)
	var hvn := hv.filter(func(r): return float(r.t) >= hv_t0 - 1e-6)
	var nin := 0; var nsum := 0.0; var nlo := INF; var nhi := -INF
	for r in hvn:
		nsum += r.nose; nlo = minf(nlo, r.nose); nhi = maxf(nhi, r.nose)
		if r.nose >= LV_NOSE.x and r.nose <= LV_NOSE.y: nin += 1
	var nmean := nsum / maxf(1.0, hvn.size())
	var nshare := float(nin) / maxf(1.0, hvn.size())
	if hvn.size() < roundi(1.5 / dt): _fail("J84", "held hover: both hands at rest only at %.2f s, %.1f s before the let-go (at least 1.5 s of hover to judge her look)" % [t_both, LV_HOVER.y - hv_t0])
	if nmean < LV_NOSE.x or nmean > LV_NOSE.y or nshare < LV_NOSE_SHARE: _fail("J84", "held hover: face pitched %.1f deg on average (%.1f..%.1f), %.0f %% of ticks inside %.0f..%.0f (at least %.0f %%)" % [nmean, nlo, nhi, nshare * 100.0, LV_NOSE.x, LV_NOSE.y, LV_NOSE_SHARE * 100.0])
	var i_s: int = at.call(stick)
	var i_v := -1
	for i in range(i_s, rows.size()):
		if float(rows[i].v) > LV_LIFT_V: i_v = i; break
	var lift := NAN
	if i_v >= 0:
		lift = float(rows[i_v].nose) - float(rows[i_s].nose)
		if lift < LV_LIFT: _fail("J84", "swim-off: the head lifts %.1f deg before her speed passes %.1f m/s (at %.2f s; at least %.0f: it looks where she goes first)" % [lift, LV_LIFT_V, rows[i_v].t, LV_LIFT])
	txt += "; head: hover from %.2f s face %.1f deg (%.1f..%.1f, %.0f %% inside), swim-off lift %.1f deg by %.2f s" % [hv_t0, nmean, nlo, nhi, nshare * 100.0, lift, float(rows[i_v].t) if i_v >= 0 else NAN]
	# ---- J85 legs
	var lw := rows.filter(func(r): return r.t >= LV_LEGS.x - 1e-6 and r.t <= LV_LEGS.y + 1e-6)
	var n := float(maxi(1, lw.size()))
	var ml := 0.0; var mr := 0.0; var llo := INF; var lhi := -INF
	for r in lw:
		ml += r.kL / n; mr += r.kR / n; llo = minf(llo, r.lat); lhi = maxf(lhi, r.lat)
	var sxy := 0.0; var sxx := 0.0; var syy := 0.0
	for r in lw:
		sxy += (r.kL - ml) * (r.kR - mr); sxx += (r.kL - ml) * (r.kL - ml); syy += (r.kR - mr) * (r.kR - mr)
	var corr := sxy / sqrt(maxf(1e-12, sxx * syy))
	var onset := {}
	for sd in ["L", "R"]:
		for i in range(i_s, rows.size()):
			if absf(float(rows[i]["k" + sd]) - float(rows[i_s]["k" + sd])) > LV_ONSET: onset[sd] = float(rows[i].t); break
	var lead := absf(float(onset.get("L", INF)) - float(onset.get("R", INF))) if onset.size() == 2 else NAN
	if corr < LV_CORR.x or corr > LV_CORR.y: _fail("J85", "hovering, the knees correlate %.2f (%.1f..%.1f: two legs, not one mirrored oscillator)" % [corr, LV_CORR.x, LV_CORR.y])
	elif absf(ml - mr) < LV_KDIFF: _fail("J85", "hovering, the knees differ %.1f deg on average (at least %.0f)" % [absf(ml - mr), LV_KDIFF])
	elif lhi - llo < LV_TOE_SPAN: _fail("J85", "hovering, the toes' spacing varies %.1f mm (at least %.0f)" % [(lhi - llo) * 1000.0, LV_TOE_SPAN * 1000.0])
	elif is_nan(lead) or lead < LV_LEAD: _fail("J85", "swim-off: the knees leave their rest %.3f s apart (at least %.2f: one leads the kick)" % [lead, LV_LEAD])
	txt += "; legs: knees %.1f / %.1f deg (diff %.1f), corr %.2f, toe spacing %.1f mm across, kick lead %.3f s (L %.3f R %.3f)" % [ml, mr, absf(ml - mr), corr, (lhi - llo) * 1000.0, lead, float(onset.get("L", NAN)), float(onset.get("R", NAN))]
	# ---- J86 approach arms
	var fl := {}
	var i_f: int = at.call(LV_FLARE.x)
	for sd in ["l", "r"]:
		for i in range(i_f, rows.size()):
			if float(rows[i].t) > LV_FLARE.y + 1e-6: break
			if float(rows[i]["e" + sd]) - float(rows[i_f]["e" + sd]) > LV_FLARE_ONSET: fl[sd] = float(rows[i].t); break
	var f_lag := absf(float(fl.get("l", INF)) - float(fl.get("r", INF))) if fl.size() == 2 else NAN
	var em := {}
	for sd in ["l", "r"]:
		var es := 0.0; var en := 0
		for r in rows:
			if r.t >= LV_GLIDE_IN.x - 1e-6 and r.t <= LV_GLIDE_IN.y + 1e-6 and float(r["w" + sd]) < LV_FREE_W: es += float(r["e" + sd]); en += 1
		em[sd] = es / en if en > 0 else NAN
	if is_nan(f_lag) or f_lag < LV_FLARE_LAG: _fail("J86", "approach: the elbows leave the trail %.3f s apart (at least %.2f: not on one tick)" % [f_lag, LV_FLARE_LAG])
	for sd in ["l", "r"]:
		if is_nan(float(em[sd])) or float(em[sd]) < LV_GLIDE_ELBOW.x or float(em[sd]) > LV_GLIDE_ELBOW.y: _fail("J86", "glide-in %.1f-%.1f s: the free %s elbow is bent %.1f deg on average (%.0f-%.0f: long and soft, not a chicken wing)" % [LV_GLIDE_IN.x, LV_GLIDE_IN.y, sd.to_upper(), float(em[sd]), LV_GLIDE_ELBOW.x, LV_GLIDE_ELBOW.y])
	txt += "; approach arms: flare L %.3f R %.3f s (apart %.3f), glide-in free elbows L %.1f R %.1f deg" % [float(fl.get("l", NAN)), float(fl.get("r", NAN)), f_lag, float(em.l), float(em.r)]
	txt += _flow_end(rows, stick, nmean, at)
	if OS.has_environment("BS_LV_DUMP"):     # (r3 flow) the living rows, for reading the swim-off frame by frame
		var f := FileAccess.open("%s/lv_%d.json" % [OS.get_environment("BS_LV_DUMP"), tick], FileAccess.WRITE)
		f.store_string(JSON.stringify(rows.map(func(r): return _lv_json(r))))
		f.close()
	return txt + str(rec.get("rl_txt", ""))

func _lv_json(v):
	if v is Vector3: return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]
	if v is Dictionary:
		var d := {}
		for k in v: d[k] = _lv_json(v[k])
		return d
	if v is float and not is_finite(v): return null
	return v

## (r3 flow) J87 swim-off pull, J88 head nod, J89 approach dip (see FL_*)
func _flow_end(rows: Array, stick: float, hover_nose: float, at: Callable) -> String:
	# ---- J87 swim-off pull
	# (r4 launch; natural_critique_r3 R1) every tick over 0.3 m/s, whoever holds the hand, is J78 swim-off's (_nt_swimoff:
	# NT_SO_V, NT_SO_FORE 40 deg, NT_SO_WRIST 150 mm, the reflex thread 9a7df8d); J87 keeps the rig's ticks, its forearm
	# band raised to the same 40 deg
	var i_s: int = at.call(stick)
	var fa_min := {"l": INF, "r": INF}; var fa_t := {"l": NAN, "r": NAN}
	var el_max := {"l": -INF, "r": -INF}; var el_t := {"l": NAN, "r": NAN}
	var wy_min := {"l": INF, "r": INF}; var wy_t := {"l": NAN, "r": NAN}
	var onset := {}; var amax := {"l": -INF, "r": -INF}
	for i in range(i_s, rows.size()):
		var r: Dictionary = rows[i]
		if float(r.t) > stick + FL_PULL_S + 1e-6: break
		for sd in ["l", "r"]:
			if float(r["w" + sd]) >= LV_FREE_W: continue
			amax[sd] = maxf(float(amax[sd]), float(r["wa" + sd]))
			if not onset.has(sd) and float(amax[sd]) - float(r["wa" + sd]) > FL_ONSET: onset[sd] = float(r.t)
			if float(r["w" + sd]) >= LV_FREE_W: continue
			if float(r["fa" + sd]) < float(fa_min[sd]): fa_min[sd] = r["fa" + sd]; fa_t[sd] = r.t
			if float(r["e" + sd]) > float(el_max[sd]): el_max[sd] = r["e" + sd]; el_t[sd] = r.t
			if float(r["wy" + sd]) < float(wy_min[sd]): wy_min[sd] = r["wy" + sd]; wy_t[sd] = r.t
	var p_lag := absf(float(onset.get("l", INF)) - float(onset.get("r", INF))) if onset.size() == 2 else NAN
	for sd in ["l", "r"]:
		var nm: String = "left" if sd == "l" else "right"
		if float(fa_min[sd]) < FL_FOREARM: _fail("J87", "swim-off pull: the %s forearm hangs %.1f deg off plumb at %.2f s (at least %.0f: swept back, not dropped under her)" % [nm, float(fa_min[sd]), float(fa_t[sd]), FL_FOREARM])
		if float(el_max[sd]) > FL_ELBOW: _fail("J87", "swim-off pull: the %s elbow bends %.1f deg at %.2f s (at most %.0f)" % [nm, float(el_max[sd]), float(el_t[sd]), FL_ELBOW])
		if float(wy_min[sd]) < FL_WRIST: _fail("J87", "swim-off pull: the %s wrist %.0f mm over the sand at %.2f s (at least %.0f)" % [nm, float(wy_min[sd]) * 1000.0, float(wy_t[sd]), FL_WRIST * 1000.0])
	if is_nan(p_lag) or p_lag < FL_PULL_LAG: _fail("J87", "swim-off pull: the pulls start %.3f s apart (L %.3f R %.3f; at least %.2f: not one clock)" % [p_lag, float(onset.get("l", NAN)), float(onset.get("r", NAN)), FL_PULL_LAG])
	var txt := "; swim-off pull: forearm off plumb min L %.1f (%.2f s) R %.1f (%.2f s) deg, elbow max L %.1f R %.1f deg, wrist over sand min L %.0f R %.0f mm, onsets L %.3f R %.3f s (apart %.3f)" % [
		float(fa_min.l), float(fa_t.l), float(fa_min.r), float(fa_t.r), float(el_max.l), float(el_max.r), float(wy_min.l) * 1000.0, float(wy_min.r) * 1000.0, float(onset.get("l", NAN)), float(onset.get("r", NAN)), p_lag]
	txt += _launch_end(rows, stick)
	# ---- J88 head nod
	var i_l := i_s; var n_l := -INF
	for i in range(i_s, rows.size()):
		if float(rows[i].t) > stick + FL_LIFT_S + 1e-6: break
		if float(rows[i].nose) > n_l: n_l = rows[i].nose; i_l = i
	var t_l: float = rows[i_l].t
	var nod := 0.0; var nod_t := NAN
	var j0 := i_l
	for i in range(i_l, rows.size()):
		if float(rows[i].t) > t_l + FL_NOD_T + 1e-6: break
		while float(rows[i].t) - float(rows[j0].t) > FL_NOD_S + 1e-6: j0 += 1
		var lo := INF; var hi := -INF
		for j in range(j0, i + 1):
			lo = minf(lo, rows[j].nose); hi = maxf(hi, rows[j].nose)
		if hi - lo > nod: nod = hi - lo; nod_t = rows[i].t
	var t_end: float = rows[-1].t
	var cs := 0.0; var cn := 0
	for r in rows:
		if float(r.t) >= t_end - FL_CRUISE_S - 1e-6: cs += float(r.nose); cn += 1
	var cruise := cs / maxf(1.0, cn)
	var drop := n_l - cruise
	var t10 := NAN; var t90 := NAN
	for i in range(i_l, rows.size()):
		var f := (n_l - float(rows[i].nose)) / drop if absf(drop) > 1e-3 else 1.0
		if is_nan(t10) and f >= 0.1: t10 = rows[i].t
		if is_nan(t90) and f >= 0.9: t90 = rows[i].t; break
	var ease := t90 - t10 if not is_nan(t90) and not is_nan(t10) else NAN
	var low := INF; var low_t := NAN
	for i in range(i_l, rows.size()):
		if float(rows[i].t) > t_l + FL_LOW_S + 1e-6: break
		if float(rows[i].nose) < low: low = rows[i].nose; low_t = rows[i].t
	if nod > FL_NOD: _fail("J88", "after the swim-off's lift (%.2f s) the head pitches %.1f deg within %.1f s (by %.2f s; at most %.0f: no nod)" % [t_l, nod, FL_NOD_S, nod_t, FL_NOD])
	if absf(drop) >= 5.0 and (is_nan(ease) or ease < FL_EASE): _fail("J88", "the head hands the lift (%.1f deg) to the cruise look (%.1f) in %.2f s (10-90 %%; at least %.1f: an eased look)" % [n_l, cruise, ease, FL_EASE])
	if low < hover_nose: _fail("J88", "within %.1f s of the lift the head drops to %.1f deg at %.2f s, under the hover look %.1f" % [FL_LOW_S, low, low_t, hover_nose])
	txt += "; head nod: lift %.1f deg at %.2f s, worst %.1f s swing %.1f deg (by %.2f s), cruise %.1f deg reached over %.2f s (%.2f-%.2f), lowest %.1f deg within %.1f s (hover %.1f)" % [n_l, t_l, FL_NOD_S, nod, nod_t, cruise, ease, t10, t90, low, FL_LOW_S, hover_nose]
	# ---- J89 approach dip
	# (r4 launch; natural_critique_r3 R4) and her arms are not carried out wide: from the flare (LV_FLARE.x) to the notice the
	# two wrists are FL_SPAN m apart at most (r3 flow's HV_CLEAR band carried them out to 1.14 m, an aeroplane)
	var dip := {"l": INF, "r": INF}; var dip_t := {"l": NAN, "r": NAN}; var ntc := NAN
	var span := 0.0; var span_t := NAN
	for r in rows:
		if float(r.t) >= stick or str(r.phl) != "idle" or str(r.phr) != "idle": ntc = r.t; break
		for sd in ["l", "r"]:
			if r["tr" + sd]: continue     # (29 Dec 2026: she feels it already, with the hand that trails; Gary's words at J54 above)
			if float(r["wy" + sd]) < float(dip[sd]): dip[sd] = r["wy" + sd]; dip_t[sd] = r.t
		if float(r.t) >= LV_FLARE.x - 1e-6 and float(r.span) > span: span = r.span; span_t = r.t
	for sd in ["l", "r"]:
		if float(dip[sd]) < FL_DIP: _fail("J89", "approach: the %s wrist %.0f mm over the sand at %.2f s before the reflex notices it (at %.2f s; at least %.0f)" % ["left" if sd == "l" else "right", float(dip[sd]) * 1000.0, float(dip_t[sd]), ntc, FL_DIP * 1000.0])
	if span > FL_SPAN: _fail("J89", "approach: the wrists %.0f mm apart at %.2f s before the reflex notices the sand (at most %.0f: relaxed forward or along her body, not out wide)" % [span * 1000.0, span_t, FL_SPAN * 1000.0])
	txt += "; approach dip: before the reflex notices the sand (%.2f s) the wrists over it min L %.0f mm (%.2f s) R %.0f mm (%.2f s), apart at most %.0f mm (%.2f s)" % [ntc, float(dip.l) * 1000.0, float(dip_t.l), float(dip.r) * 1000.0, float(dip_t.r), span * 1000.0, span_t]
	txt += _carriage_end(rows, ntc)
	txt += _windup_end(rows, stick)
	return txt

## (r5 approach; natural_critique_r4 R1, Gary 11 Dec "as natural as possible, not robotic") J91 approach carriage, B91c:
## from the flare (LV_FLARE.x) to the notice (either hand's reflex leaves idle, J89's):
##  - no wrist moves faster than CA_VMAX m/s against its shoulder (over CA_V_S s, centred: the same span at every rate)
##  - no forearm under CA_FORE deg off plumb, no elbow bent over CA_ELBOW deg (no arm swung straight down under her)
##  - an arm that swings from its trail (the wrist CA_TRAIL m or more behind its shoulder along her pelvis-neck line) to
##    forward (CA_TRAIL or more ahead) takes CA_SWING s or more, from the last tick it was within CA_EDGE of its trailing
##    place to the first within CA_EDGE of its forward place, and two such swings start CA_LAG s apart or more
##  - a wrist held forward (CA_TRAIL or more ahead) moves CA_LIVE m or more (its height or its reach about the shoulder)
##    in every CA_LIVE_S s window (a stretch shorter than that but CA_LIVE_MIN s or longer: over the stretch, the band
##    pro rata), not held dead still
## The bands are the critique's (r4 measured 2.37 / 2.36 m/s, forearms 15-20 deg, elbows 118-125 deg, both arms in 0.67 s
## starting 2-3 frames apart, then held 0.8 s within 12 mm)
const CA_VMAX := 1.2
const CA_V_S := 0.1
const CA_FORE := 40.0
const CA_ELBOW := 90.0
const CA_TRAIL := 0.15
const CA_EDGE := 0.02
const CA_SWING := 0.8
const CA_LAG := 0.2
const CA_LIVE := 0.015
const CA_LIVE_S := 1.0
const CA_LIVE_MIN := 0.5
func _carriage_end(rows: Array, ntc: float) -> String:
	var i0 := -1; var i1 := -1
	for i in rows.size():
		if i0 < 0 and float(rows[i].t) >= LV_FLARE.x - 1e-6: i0 = i
		if float(rows[i].t) < ntc - 1e-6: i1 = i
	if i0 < 0 or i1 <= i0: _fail("J91", "approach carriage: no flare-to-notice window (%.2f s)" % ntc); return ""
	var dt := float(rows[1].t) - float(rows[0].t)
	var hw := maxi(1, roundi(CA_V_S * 0.5 / dt))
	var vmax := {"l": 0.0, "r": 0.0}; var vt := {"l": NAN, "r": NAN}
	var fmin := {"l": INF, "r": INF}; var ft := {"l": NAN, "r": NAN}
	var emax := {"l": -INF, "r": -INF}; var et := {"l": NAN, "r": NAN}
	var sw_on := {}; var sw_len := {}
	var live_min := {"l": INF, "r": INF}; var live_t := {"l": NAN, "r": NAN}
	for sd in ["l", "r"]:
		for i in range(i0, i1 + 1):
			var r: Dictionary = rows[i]
			if i - hw >= 0 and i + hw < rows.size():
				var v: float = ((rows[i + hw]["wr" + sd] as Vector3) - (rows[i - hw]["wr" + sd] as Vector3)).length() / (float(rows[i + hw].t) - float(rows[i - hw].t))
				if v > float(vmax[sd]): vmax[sd] = v; vt[sd] = r.t
			if not r["tr" + sd] and float(r["fa" + sd]) < float(fmin[sd]): fmin[sd] = r["fa" + sd]; ft[sd] = r.t
			if float(r["e" + sd]) > float(emax[sd]): emax[sd] = r["e" + sd]; et[sd] = r.t
		# the swing: the first tick forward after a tick trailing
		var i_tr := -1; var i_fw := -1
		for i in range(i0, i1 + 1):
			var wa: float = rows[i]["wa" + sd]
			if wa <= -CA_TRAIL: i_tr = i
			elif wa >= CA_TRAIL and i_tr >= 0: i_fw = i; break
		if i_fw >= 0:
			var lo := INF; var j_lo := i_fw
			for j in range(i_fw, i0 - 1, -1):
				var wa: float = rows[j]["wa" + sd]
				if wa < lo: lo = wa; j_lo = j
				if wa > lo + CA_EDGE and j < i_tr: break
			var j_s := j_lo
			for j in range(j_lo, i_fw + 1):
				if float(rows[j]["wa" + sd]) <= lo + CA_EDGE: j_s = j
			var hi := -INF
			for j in range(i_fw, rows.size()):
				if float(rows[j].t) > float(rows[i_fw].t) + 1.5 + 1e-6 or float(rows[j].t) >= ntc: break
				hi = maxf(hi, float(rows[j]["wa" + sd]))
			var j_e := i_fw
			for j in range(i_fw, rows.size()):
				if float(rows[j]["wa" + sd]) >= hi - CA_EDGE: j_e = j; break
			sw_on[sd] = float(rows[j_s].t); sw_len[sd] = float(rows[j_e].t) - float(rows[j_s].t)
		# held forward: every CA_LIVE_S window of each forward stretch
		var s0 := -1
		for i in range(i0, i1 + 2):
			var fw: bool = i <= i1 and float(rows[i]["wa" + sd]) >= CA_TRAIL
			if fw and s0 < 0: s0 = i
			if not fw and s0 >= 0:
				var len_s: float = float(rows[i - 1].t) - float(rows[s0].t)
				if len_s >= CA_LIVE_MIN - 1e-6:
					var win := minf(CA_LIVE_S, len_s)
					for a in range(s0, i):
						if float(rows[a].t) + win > float(rows[i - 1].t) + 1e-6: break
						var ylo := INF; var yhi := -INF; var xlo := INF; var xhi := -INF
						for b in range(a, i):
							if float(rows[b].t) > float(rows[a].t) + win + 1e-6: break
							var wy: float = (rows[b]["wr" + sd] as Vector3).y
							ylo = minf(ylo, wy); yhi = maxf(yhi, wy)
							xlo = minf(xlo, float(rows[b]["wa" + sd])); xhi = maxf(xhi, float(rows[b]["wa" + sd]))
						var mv: float = maxf(yhi - ylo, xhi - xlo) / (win / CA_LIVE_S)
						if mv < float(live_min[sd]): live_min[sd] = mv; live_t[sd] = rows[a].t
				s0 = -1
	var nm := {"l": "left", "r": "right"}
	for sd in ["l", "r"]:
		if float(vmax[sd]) > CA_VMAX: _fail("J91", "approach carriage: the %s wrist %.2f m/s against its shoulder at %.2f s (at most %.1f: an unhurried carriage)" % [nm[sd], float(vmax[sd]), float(vt[sd]), CA_VMAX])
		if float(fmin[sd]) < CA_FORE: _fail("J91", "approach carriage: the %s forearm %.1f deg off plumb at %.2f s (at least %.0f: not swung straight down under her)" % [nm[sd], float(fmin[sd]), float(ft[sd]), CA_FORE])
		if float(emax[sd]) > CA_ELBOW: _fail("J91", "approach carriage: the %s elbow bent %.1f deg at %.2f s (at most %.0f)" % [nm[sd], float(emax[sd]), float(et[sd]), CA_ELBOW])
		if sw_len.has(sd) and float(sw_len[sd]) < CA_SWING: _fail("J91", "approach carriage: the %s arm swings from its trail to forward in %.2f s from %.2f s (at least %.1f)" % [nm[sd], float(sw_len[sd]), float(sw_on[sd]), CA_SWING])
		if float(live_min[sd]) < CA_LIVE: _fail("J91", "approach carriage: the %s wrist held forward moves %.1f mm in %.1f s from %.2f s (at least %.0f: it drifts with her, not held dead still)" % [nm[sd], float(live_min[sd]) * 1000.0, CA_LIVE_S, float(live_t[sd]), CA_LIVE * 1000.0])
	var lag := absf(float(sw_on.l) - float(sw_on.r)) if sw_on.size() == 2 else NAN
	if not is_nan(lag) and lag < CA_LAG: _fail("J91", "approach carriage: the two arms' swings start %.2f s apart (L %.2f R %.2f; at least %.1f: one arm leads)" % [lag, float(sw_on.l), float(sw_on.r), CA_LAG])
	return "; approach carriage %.2f-%.2f s: wrist vs shoulder max L %.2f (%.2f s) R %.2f (%.2f s) m/s, forearm min L %.1f R %.1f deg, elbow max L %.1f R %.1f deg, swings L %s R %s, starts apart %s, held-forward motion min L %s R %s mm/s" % [
		float(rows[i0].t), ntc, float(vmax.l), float(vt.l), float(vmax.r), float(vt.r), float(fmin.l), float(fmin.r), float(emax.l), float(emax.r),
		("%.2f s at %.2f" % [float(sw_len.l), float(sw_on.l)]) if sw_len.has("l") else "none", ("%.2f s at %.2f" % [float(sw_len.r), float(sw_on.r)]) if sw_len.has("r") else "none",
		("%.2f s" % lag) if not is_nan(lag) else "n/a", ("%.1f" % (float(live_min.l) * 1000.0)) if is_finite(float(live_min.l)) else "n/a", ("%.1f" % (float(live_min.r) * 1000.0)) if is_finite(float(live_min.r)) else "n/a"]

## (r5 approach; natural_critique_r4 R5) J93 wind-up, B91c: before the stick, in the WU_S s before each of a hand's
## reaches (its reflex goes from noticing to reaching) its wrist rises at most WU_RISE m (the most it climbs between
## any two ticks of the window, earlier to later: the critique's right hand 122 -> 168 mm). The critique's frames
## (f392-f408) span 0.53 s: the rise over WU_S_LONG is printed beside it (not gated)
const WU_S := 0.3
const WU_S_LONG := 0.6
const WU_RISE := 0.020
func _windup_end(rows: Array, stick: float) -> String:
	var parts := []
	for sd in ["l", "r"]:
		for i in range(1, rows.size()):
			if float(rows[i].t) >= stick: break
			if str(rows[i]["ph" + sd]) != "reaching" or str(rows[i - 1]["ph" + sd]) == "reaching": continue
			var tr: float = rows[i].t
			var lo := INF; var rise := 0.0; var rt := NAN
			var lo2 := INF; var rise2 := 0.0
			for j in rows.size():
				var tj: float = rows[j].t
				if tj < tr - WU_S_LONG - 1e-6: continue
				if tj > tr + 1e-6: break
				var wy: float = rows[j]["wy" + sd]
				if not is_finite(wy): continue
				lo2 = minf(lo2, wy); rise2 = maxf(rise2, wy - lo2)
				if tj < tr - WU_S - 1e-6: continue
				lo = minf(lo, wy)
				if wy - lo > rise: rise = wy - lo; rt = tj
			parts.append("%s %.2f s %.1f mm (%.1f s: %.1f mm)" % [sd.to_upper(), tr, rise * 1000.0, WU_S_LONG, rise2 * 1000.0])
			if rise > WU_RISE: _fail("J93", "wind-up: the %s wrist rises %.1f mm in the %.1f s before its reach at %.2f s (by %.2f s; at most %.0f)" % ["left" if sd == "l" else "right", rise * 1000.0, WU_S, tr, rt, WU_RISE * 1000.0])
	return "; wind-up before each reach: %s" % (", ".join(parts) if not parts.is_empty() else "none")

## (r5 approach; natural_critique_r4 R3, Gary 11 Dec "as natural as possible, not robotic") J92 launch strokes, B91c:
## from the end of her first downbeat's sweep to ST_WIN s after it, measured on the motor's speed:
##  - in every ST_GAP s window with no stroke under way on any of its ticks (a leg downbeat or the sweep, the motor's
##    kick_down; an arm pull of the swim-off, the rig's), her speed gains at most ST_GAIN m/s (the speed is made by the
##    strokes she shows, not a servo between them)
##  - her acceleration (over LN_ACC_S s, centred) falls from its peak in the window to under ST_EASE_A m/s2 over ST_EASE s
##    or more (no arrival at a set speed: r4 fell 2.2 -> 0.3 m/s2 in 0.1 s)
##  - she is at most ST_V2 m/s ST_V2_S s after her last palm (an unhurried swim-off: r4 1.70 m/s on the servo, then 2.23)
## The bands are the critique's (r4: 0.56 -> 1.70 m/s over 0.63 s with the legs straight)
## (r7 ceiling, fault 4; critique ceiling_r5: "the launch speed arrives after the stroke that makes it": 0.53 -> 0.59 m/s while
## the left wrist sweeps at 1.8 m/s, then the peak 1.87 m/s2 once both arms are nearly still) J97 pull thrust, B91c/B91d: in
## the PG_S s from the first swim-off arm pull's onset her speed gains at least PG_GAIN m/s, and her acceleration after the
## first downbeat's sweep (J92's peak) is at most PG_ACC m/s2 (no surge once the pulls are done). Before: 0.144 / 0.093 m/s
## and 1.88 m/s2 (20 / 120 Hz)
const PG_S := 0.35
const PG_GAIN := 0.17
const PG_ACC := 1.75
var st_pg_txt := ""
const ST_WIN := 1.5
const ST_GAP := 0.2
const ST_GAIN := 0.10
const ST_EASE_A := 0.5
const ST_EASE := 0.25
const ST_V2 := 1.5
const ST_V2_S := 2.0
func _strokes_end(rows: Array, t_off: float, t_db: float) -> String:
	if is_nan(t_db): _fail("J92", "launch strokes: no first downbeat"); return ""
	var i_se := -1
	for i in rows.size():
		if float(rows[i].t) < t_db - 1e-6: continue
		if float(rows[i].ld) >= 0.0: i_se = i
		elif i_se >= 0: break
	if i_se < 0: _fail("J92", "launch strokes: the first downbeat's sweep never ended"); return ""
	var t_se: float = rows[i_se].t
	var dt := float(rows[1].t) - float(rows[0].t)
	var hw := maxi(1, roundi(LN_ACC_S * 0.5 / dt))
	var gain := -INF; var gain_t := NAN
	var acc := -INF; var acc_i := -1
	var v2 := NAN
	var n_free := 0
	for i in range(i_se, rows.size()):
		var tt: float = rows[i].t
		if is_nan(v2) and tt >= t_off + ST_V2_S - 1e-6: v2 = rows[i].v
		if tt > t_se + ST_WIN + 1e-6: continue
		if i - hw >= 0 and i + hw < rows.size():
			var a := (float(rows[i + hw].v) - float(rows[i - hw].v)) / (float(rows[i + hw].t) - float(rows[i - hw].t))
			if a > acc: acc = a; acc_i = i
		# the ST_GAP window that starts here, if no stroke is under way on any of its ticks
		var free := true; var j_end := -1
		for j in range(i, rows.size()):
			if float(rows[j].t) > tt + ST_GAP + 1e-6: break
			if rows[j].stk: free = false; break
			j_end = j
		if free and j_end > i and float(rows[j_end].t) - tt >= ST_GAP - 0.5 * dt and float(rows[j_end].t) <= t_se + ST_WIN + 1e-6:
			n_free += 1
			var g: float = float(rows[j_end].v) - float(rows[i].v)
			if g > gain: gain = g; gain_t = tt
	var ease := NAN
	if acc_i >= 0:
		for i in range(acc_i, rows.size() - hw):
			var a := (float(rows[i + hw].v) - float(rows[i - hw].v)) / (float(rows[i + hw].t) - float(rows[i - hw].t))
			if a < ST_EASE_A: ease = float(rows[i].t) - float(rows[acc_i].t); break
	# (r7 ceiling, fault 4) J97 pull thrust: her speed gains PG_GAIN m/s or more in the PG_S s from the first arm pull's onset
	var i_pg := -1
	for i in range(i_se - 1 if i_se > 0 else 0, rows.size()):
		if rows[i].pull: i_pg = i; break
	var pg := NAN; var pg_t := NAN
	if i_pg >= 0:
		pg_t = rows[i_pg].t
		for j in range(i_pg, rows.size()):
			if float(rows[j].t) >= pg_t + PG_S - 1e-6: pg = float(rows[j].v) - float(rows[i_pg].v); break
	if acc > PG_ACC: _fail("J97", "pull thrust: her acceleration after the sweep peaks %.2f m/s2 at %.2f s (at most %.2f: the speed comes with the pulls, not after them)" % [acc, float(rows[acc_i].t), PG_ACC])
	if is_nan(pg) or pg < PG_GAIN: _fail("J97", "pull thrust: her speed gains %.3f m/s in the %.2f s from the first pull at %.2f s (at least %.2f: the pulls she shows move her)" % [pg, PG_S, pg_t, PG_GAIN])
	if gain > ST_GAIN: _fail("J92", "launch strokes: her speed gains %.3f m/s in %.1f s from %.2f s with no stroke under way (at most %.2f: the speed is the strokes')" % [gain, ST_GAP, gain_t, ST_GAIN])
	if acc > ST_EASE_A and (is_nan(ease) or ease < ST_EASE): _fail("J92", "launch strokes: her acceleration falls from its peak %.2f m/s2 (%.2f s) to under %.1f in %.2f s (at least %.2f: she eases into her cruise)" % [acc, float(rows[acc_i].t), ST_EASE_A, ease, ST_EASE])
	if is_nan(v2) or v2 > ST_V2: _fail("J92", "launch strokes: %.2f m/s %.1f s after her last palm (at most %.1f: an unhurried swim-off)" % [v2, ST_V2_S, ST_V2])
	st_pg_txt = "; pull thrust %.3f m/s in %.2f s from %.2f s" % [pg, PG_S, pg_t]
	return "; launch strokes from the sweep's end %.2f s: stroke-free gain max %.3f m/s per %.1f s (%.2f s; %d windows), acceleration peak %.2f m/s2 (%.2f s) eased under %.1f over %.2f s, %.2f m/s %.1f s after the last palm" % [
		t_se, gain, ST_GAP, gain_t, n_free, acc, float(rows[acc_i].t) if acc_i >= 0 else NAN, ST_EASE_A, ease, v2, ST_V2_S]

## (r4 launch) J90 launch (see LN_*): measured on the motor's speed (her centre's travel, which the film's body follows)
## and the drawn knees, from the tick her last palm leaves the sand
func _launch_end(rows: Array, stick: float) -> String:
	var i_off := -1
	for i in range(rows.size() - 1, 0, -1):
		if float(rows[i].t) < stick: break
		if rows[i - 1].c and not rows[i].c: i_off = i; break
	if i_off < 0:
		_fail("J90", "launch: no palm left the sand after the stick"); return ""
	var t_off: float = rows[i_off].t
	var dt := float(rows[1].t) - float(rows[0].t)
	var hw := maxi(1, roundi(LN_ACC_S * 0.5 / dt))
	var acc := 0.0; var acc_t := NAN
	var t15 := NAN; var t100 := NAN; var v1 := NAN
	var t_db := NAN
	for i in range(i_off, rows.size()):
		var r: Dictionary = rows[i]
		var tt: float = r.t
		if is_nan(t_db) and float(r.ld) >= 0.0: t_db = tt
		if tt > t_off + LN_WIN + 1e-6: break
		if i - hw >= 0 and i + hw < rows.size():
			var a := (float(rows[i + hw].v) - float(rows[i - hw].v)) / (float(rows[i + hw].t) - float(rows[i - hw].t))
			if a > acc: acc = a; acc_t = tt
		if is_nan(t15) and float(r.v) >= LN_V.x: t15 = tt
		if is_nan(t100) and float(r.v) >= LN_V.y: t100 = tt
		if is_nan(v1) and tt >= t_off + LN_V1_S - 1e-6: v1 = r.v
	if is_nan(t_db):     # (a downbeat that began before the last palm left: search from the stick)
		for i in range(rows.size()):
			if float(rows[i].t) >= stick and float(rows[i].ld) >= 0.0: t_db = rows[i].t; break
	if is_nan(t100):
		for i in range(i_off, rows.size()):
			if float(rows[i].v) >= LN_V.y: t100 = rows[i].t; break
	var kg := -INF; var kg_t := NAN
	if not is_nan(t_db):
		for r in rows:
			if float(r.t) > t_db + 1e-6: break
			if float(r.t) < t_db - LN_GATHER_S - 1e-6: continue
			for sd in ["L", "R"]:
				if float(r["k" + sd]) > kg: kg = r["k" + sd]; kg_t = r.t
	# (r7 ceiling, fault 1) J95 knee snap: each drawn knee's change over KS_DT (at least one tick) from the last palm to KS_WIN after
	var n_ks := maxi(1, roundi(KS_DT / dt))
	var ks := 0.0; var ks_t := NAN; var ks_sd := ""
	for i in range(i_off, rows.size() - n_ks):
		if float(rows[i].t) > t_off + KS_WIN + 1e-6: break
		for sd in ["L", "R"]:
			var kr: float = absf(float(rows[i + n_ks]["k" + sd]) - float(rows[i]["k" + sd])) / (float(rows[i + n_ks].t) - float(rows[i].t))
			if kr > ks: ks = kr; ks_t = rows[i].t; ks_sd = sd
	if ks > KS_RATE: _fail("J95", "launch knee snap: the %s knee turns %.0f deg/s at %.2f s (over %.3f s; at most %.0f: the legs straighten with the sweep, not in a frame)" % [ks_sd, ks, ks_t, float(n_ks) * dt, KS_RATE])
	var ramp := t100 - t15
	if acc > LN_ACC: _fail("J90", "launch: her speed rises %.2f m/s2 at %.2f s (within %.1f s of her last palm at %.2f s; at most %.1f: her kick starts her, she is not towed)" % [acc, acc_t, LN_WIN, t_off, LN_ACC])
	if is_nan(ramp) or ramp < LN_RAMP: _fail("J90", "launch: %.2f to %.2f m/s in %.2f s (%.2f-%.2f s; at least %.1f)" % [LN_V.x, LN_V.y, ramp, t15, t100, LN_RAMP])
	if is_nan(t_db) or kg < LN_GATHER: _fail("J90", "launch: the knees bend at most %.1f deg in the %.2f s before her first downbeat (at %.2f s; at least %.0f: she gathers, then kicks)" % [kg, LN_GATHER_S, t_db, LN_GATHER])
	if is_nan(v1) or v1 > LN_V1: _fail("J90", "launch: %.2f m/s %.1f s after her last palm (at most %.1f: an easy swim-off)" % [v1, LN_V1_S, LN_V1])
	var st_txt := _strokes_end(rows, t_off, t_db)
	st_txt += st_pg_txt
	st_txt += "; launch knee rate max %.0f deg/s (%s %.2f s)" % [ks, ks_sd, ks_t]
	return st_txt + "; launch: last palm off %.2f s, first downbeat %.2f s, knees gathered %.1f deg (%.2f s) in the %.2f s before it, peak acceleration %.2f m/s2 (%.2f s), %.2f to %.2f m/s over %.2f s (%.2f-%.2f), %.2f m/s %.1f s after the palm" % [
		t_off, t_db, kg, kg_t, LN_GATHER_S, acc, acc_t, LN_V.x, LN_V.y, ramp, t15, t100, v1, LN_V1_S]

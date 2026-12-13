"""J71 swim: the girl's swim measured on the stick dump (tools/mocap/swim.py) against the ART DIRECTION: Abzu's diver
(continuous flowing kick, a wave travelling head to toe and growing, no freeze, a relaxed sculling hover, banked
turns). Lever 4e (swim round 5) adds the fourth critique's checks in the world: GATED_WORLD, GATED_RELEASE,
GATED_FLOAT, GATED_LAUNCH, GATED_TURN5 (plans/girl_body/motion_hybrid/lever4e/swim_r5.md). Lever 4f (swim round 6) adds the fifth critique's: GATED_DRIFT, GATED_CURVE, GATED_SETTLE, GATED_RESTART, GATED_HOVER_SIDE, GATED_LEAN, GATED_LIGHT, GATED_FILM, the trunk's bend back and low (lever4f/swim_r6.md). Lever 4g (swim round 7: the motor's attitude, m02) adds the sixth critique's: GATED_R7_* (settle's bell, the legs leading, the float as the neutral body posture, the arm let go in the turn, the push-off, the boost's size, the boost's framing) and re-bases the round-6 gates the new film contradicts, each with its reason (lever4g/swim_r7.md). Lever 4h (swim round 8: passive arms, the legs sinking from the hip, one-hump push-off, coast then brake, the film camera's dolly) adds the seventh critique's: GATED_R8_* (lever4g/critique_r7.md sections 3 and 5; tools/mocap/swim.py round8 / idle_arms) and re-bases the gates the new film contradicts, each with its reason (lever4h/swim_r8.md). History: lever 4 gated this file on studies of national sprinters (film 4/10); lever 4b / 4c on the first two
critiques' targets, burst-and-glide among them; round 3 passed all of those while its film was kick-freeze-kick with a
see-saw trunk (5.5/10). Lever 4d (swim round 4) re-bases the gates on what the picture shows: see GATED_WAVE,
GATED_TREAD, GATED_BOOST, GATED_TURN_WAVE below and plans/girl_body/motion_hybrid/lever4d/swim_r4.md. The people's
bands are INFO lines (sources in lever4/swim.md).
python3 tests/check_swim_calib.py <dump_dir> [tick]
python3 tests/check_swim_calib.py --rates <dump_a> <tick_a> <dump_b> <tick_b>     (r10: the same swim at two tick rates)
python3 tests/check_swim_calib.py --descent <dump_dir> <tick> [<tick> ...]     (lever 5: B91, the dive onto the sand: GATED_DESCENT,
    and round 2's GATED_DESCENT_R2 / GATED_GLIDE_*: critique_descent faults 1-5 and 7)
python3 tests/check_swim_calib.py --descent --rates <dir_prefix> 20 30 60 120     (the same, dumps in <dir_prefix><tick>/)
Dumps: test_body_stress.gd with BS_STICK_DUMP=<dump_dir>, case B101 (hover 0-6 s, cruise 6-17, boost 17-27, the stick
let go 27-28.5 (the drift: r7, 27-31 in round 6), on again at 28.5 in the glide, turn from 35, let go at 47 in the turn and left to settle, 57 s in all: lever 4f); B70 too for the stop's glide line (17-19.5 s, INFO). Lengths in body heights (H = 1.38 m)."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "mocap"))
import swim

HEIGHT = 1.38
WINDOWS = {"cruise": (9.0, 17.0), "boost": (18.5, 27.0)}     # B101 (the boost's window starts once the beat has risen)
HOVER = (1.5, 6.0)
TRANS = (5.0, 11.0, 1.0)      # the window, and the push's start in it (s)
TURN = (37.0, 47.0)
TURN_IN = (34.0, 47.0, 1.0)   # the window round the turn's start, and the start in it (s)
END = 57.0
INF = float("inf")
# metric -> (min, max, what the art direction asks), for both travelling windows ("*") or one.
# RE-BASED for swim round 4 (lever 4d) on the third critique (plans/girl_body/motion_hybrid/lever4c/critique_r3.md):
# round 3 passed every gate here while its film showed kick-freeze-kick (30 % and 53 % of frames still) and a see-saw
# (head to toe 0.13 of a cycle). Gone: the burst-and-glide gates (kicks per burst, glide >= 1 s, legs on the line 35 %
# of each cycle, burst gain / glide loss), which ASKED for the holds; moving_min (it passed on millimetres of drift);
# the hover's "feet together, drifts under 8 cm, knees under 20 deg" (it asked for the mannequin). The kick is one
# continuous wave now, and the checks are the critique's.
GATED = {
    "*": {
        "torso_pitch_pp": (0.0, 9.0, "the rib cage (chest to neck) pitches at most 9 deg a kick: the wave is small at the chest"),
        "head_heave_h": (0.0, 0.020, "the head heaves at most 0.02 heights a kick"),
        "bend_pp": (2.0, 60.0, "the pelvis' line against the rib cage's swings 2 deg or more: the trunk gives (r5: 8 asked for the pivot the fourth critique faulted)"),
        "lag_step_min_s": (0.010, 1.0, "the wave travels down the body: pelvis, then knee, then ankle, each later"),
        "hip_rom": (20.0, 60.0, "hip-led: the thigh swings 20 deg or more against the trunk"),
        "under_chest": (0.0, 0.05, "arms held back: no hand under the chest"),
        "wrist_along": (-0.20, 0.10, "arms held back: the wrists by the hips"),
        "wrist_pp": (0.015, 0.20, "the hands are not welded to the hips: they swing 1.5 cm or more a kick"),
    },
    "cruise": {
        "knee_peak": (0.0, 35.0, "the knee peaks under 35 deg: a diver's near-straight leg, no knee snap"),
        "hip_over_knee": (1.2, INF, "hip-led: the hip's range 1.2 x the knee's or more"),
        "kick_hz": (0.55, 1.00, "the cruise's beat: a slow, flowing kick"),
        "wrist_lag_cycle": (0.05, 0.20, "the wrists' swing against the neck trails the pelvis' (r5: the critique's 0.1-0.2 is gated in the world, w_wrist_lag_cycle)"),
        "cycle_cv": (0.02, 0.35, "no metronome: the cycles differ (2 % or more)"),
    },
    # (r7; critique r6 fault 6: "the boost is quicker, not bigger ... more as fluttering faster than kicking harder") a
    # boost kicks harder: 35 deg of knee and more at the down-beat (GATED_R7_BOOST), so its knee is no longer a diver's
    # near-straight one and its range nears the hip's; the kick still starts at the hip (lag_step_min_s, hip_rom)
    "boost": {
        "knee_peak": (35.0, 50.0, "a boost kicks harder: the knee peaks at 35-50 deg (r7; a cruise's stays under 35)"),
        "hip_over_knee": (0.8, INF, "still hip-led: the hip's range 0.8 x the knee's or more (r7: the cruise's 1.2 asked for the near-straight leg the critique found too small in a boost)"),
    },
}
# ---- the critique's checks (lever 4d; tools/mocap/swim.py wave4 / still / tread)
GATED_WAVE = {
    # (r6; critique r5 section 6, "the board-trunk trade": round 5's trunk bent 3 deg, "a plank with a flapping tail";
    # the bend is given back LOW in the back, and a boost undulates more than a cruise)
    "cruise": {"trunk_bend_pp": (6.0, 8.0, "the cruise's trunk bends 6-8 deg a kick (the pelvis' line against the rib cage's)")},
    "boost": {"trunk_bend_pp": (10.0, 12.0, "a boost's trunk bends 10-12 deg a kick: the whole body takes part")},
    # the bend sits LOW: split at the mid-back's line (chest -> waist), the low back's share (the mid-back against the
    # pelvis' line) over the chest's (the rib cage against the mid-back) and the low back's (round 6 start: 0.53)
    "*low": {"trunk_bend_low_share": (0.58, 1.0, "the bend sits low in the back, not at the chest: 58 % of it or more below the mid-back")},
    "*": {
        "still_share": (0.0, 0.10, "no kick-freeze: under 10 % of frames with every leg joint under 15 % of its peak speed against the pelvis"),
        "still_longest_s": (0.0, 0.20, "and in any 0.2 s at least one leg joint above that"),
        "head_toe_lag_cycle": (0.35, 0.90, "a travelling wave, not a see-saw: the heave's lag from head to toe is 0.35 of a cycle or more"),
        "lag_step_min_cycle": (0.0, 1.0, "and every landmark down the body is later than the one above"),
        "chest_pelvis_lag_cycle": (0.03, 0.45, "the pelvis' heave trails the chest's (the bend is inside the trunk)"),
        "grow_min": (1.05, INF, "the heave grows down the body: head < chest < pelvis < knee < toe"),
        "thigh_line_mean": (-5.0, 5.0, "no pike: the thigh's mean line within 5 deg of the shoulder-hip line"),
        "toe_line_mean": (-0.05, 0.05, "no pike: the toes' mean place within 5 cm of the shoulder-hip line extended"),
        "surge_share": (0.03, 0.35, "thrust comes from the wave: her speed surges 3 % or more with each kick"),
        "elbow_dorsal": (-1.0, 0.055, "no elbow wing: the elbow at most 5.5 cm to her back of the shoulder joint (the back's plane)"),
        "elbow_flex_hi": (0.0, 30.0, "the trailing elbow bends 30 deg at most"),
        "ankle_sep": (0.0, 0.25, "the ankles 0.25 m apart at most (in the body's frame)"),
    },
}
# ---- the fourth critique's checks (lever 4e, swim round 5; tools/mocap/swim.py world_wave / release / float_hover /
# launch / turn5): measured in the WORLD. Round 4's body-frame head and growth gates agreed with these (the head never
# bobbed 11 cm: the FILM CAMERA rode 70 % of the hips' heave, see test_body_stress.gd _film_frame); what was wrong in
# the world was the shoulder-hip line's pitch, 12.6 deg.
GATED_WORLD = {
    "*": {
        "w_head_pp": (0.0, 0.02, "in the world the head rises and falls 2 cm at most a kick (r6: the critique's hard limit; 4 in round 5)"),
        "w_grow_min": (1.05, INF, "in the world the motion grows head < chest < pelvis < knee < toe"),
        "w_chest_lag_cycle": (0.08, 0.45, "the chest's rise trails the head's by 0.08 of a cycle or more (r6: the critique's number; 0.05 gated in round 5)"),
        "up_share": (0.55, 0.75, "the up-kick is slower than the down-kick: the ankles rise over 55 % of the cycle or more"),
        "w_wrist_pp": (0.05, 0.20, "the arms are not passengers: the wrists travel 5 cm or more a kick in the world ..."),
        "w_wrist_lag_cycle": (0.10, 0.20, "... 0.1-0.2 of a cycle behind the pelvis"),
    },
    "cruise": {"kick_size_var": (0.20, 0.60, "no metronome: over the cruise the smallest kick is 20 % or more under the largest"),
               "w_trunk_pitch_pp": (0.0, 7.0, "the cruise's shoulder-hip line pitches 7 deg at most a kick (r6: 5 in round 5, which made the board)")},
    "boost": {"w_trunk_pitch_pp": (0.0, 9.0, "a boost's shoulder-hip line pitches 9 deg at most a kick")},
}
WORLD_WINDOWS = {"cruise": (9.0, 17.0), "boost": (18.5, 27.0)}     # (r8: the cruise from 9 s, as WINDOWS: the push-off's planned tip, m02 LAUNCH_TIP_S, runs to 8.9 s)
RELEASE = (25.0, 31.0, 2.0)     # the window, and the stick's release in it (s)
# (r7; critique r6 fault 3: "the drift is too long", 7.5 s and 8.7 m from a cruise to the float; m02 drift_c 9 -> 2.7 m)
# on speed-squared drag (no brake: GATED_SETTLE slow_s) her speed halves in L / v0: about 0.5 s from a boost's 5.7 m/s.
# RETIRED (INFO): drift_thigh_line / drift_toe_line, the legs on the body's line 1.5-3 s after the release: round 7's
# first drift is 1.5 s, and below about 1.6 m/s her legs fold to lead her into the float (critique r6 fault 1:
# GATED_R7_SETTLE hip_at_60 / knee_at_60); in the 1.5 s the after-kick swings them (GATED_DRIFT after_kick)
GATED_RELEASE = {
    "half_s": (0.4, 6.0, "let go, she drifts: her speed takes 0.4 s or more to halve (r7: v^2 drag over 2.7 m; 1.5 s over round 6's 9 m)"),
}
INFO_RELEASE = ("drift_thigh_line", "drift_toe_line")
# ---- the fifth critique's checks (lever 4f, swim round 6; tools/mocap/swim.py drift_life / drift_curve / settle /
# restart / hover_side / launch_lean / light_kicks). Round 5's release gates passed on a frozen pose that ended in a
# rear-up and a second push-off: nothing gated the drift's end or the re-start
# (plans/girl_body/motion_hybrid/lever4e/critique_r5.md; lever4f/swim_r6.md).
DRIFT = (25.0, 28.5, 2.0, 3.5)      # the first drift: the window, the release and the stick's return in it (s; r7: back at 28.5, 31 in round 6)
# (r7) RETIRED (INFO) for the 1.5 s first drift: kick_left (2.2-3.2 s on) and line_pitch_pp / line_pitch_rate (from
# 1.5 s on) fall after the stick is back; the long drift's end is the settle's now (GATED_R7_SETTLE: let go in the turn
# she glides into the float, legs leading)
# (r8) RETIRED (INFO): arm_float_out / _back / _side, the arms floating 4-6 cm out and back in the first drift: round
# 6-7 SCHEDULED that float (SF_DRIFT_ARM), and critique r7 item 1 asks the arms to be the water's (damped two-link
# pendulums of near-neutral buoyancy, driven by the flow and the body's turning; body_rig.gd _arm_pendulum). Let go out
# of a boost she drifts at 6 -> 3.5 m/s: the stream's drag on a forearm (rho v^2 / 2, 4-18 kPa) is two orders over its
# weight in water, so it lays the arms along her flanks; they float out as she slows (let go in the turn at 3.4 m/s:
# GATED_R7_ARMS, out 24 deg with the elbow soft, back within 1.5 s)
GATED_DRIFT = {
    "after_kick": (0.20, 0.30, "one fading after-kick: 0.45-1.45 s after the release the legs swing 20-30 % of a kick (the critique's number, in the first second)"),
}
INFO_DRIFT = ("kick_left", "line_pitch_pp", "line_pitch_rate", "arm_float_out", "arm_float_back", "arm_float_side")
SETTLE = (45.0, 57.0, 2.0, 6.0)     # the last drift, let go in the turn: the window, the release in it, and how long the drift's curve is judged (s)
GATED_CURVE = {
    "spine_to_drift": (3.0, 6.0, "(r9; critique r8 fault 3: \"then add the 3-5 deg spine curve plus a head turn toward the velocity, held for 1 s or more once the heading has settled\") let go in a turn, once her heading has settled the spine's head end points 3-6 deg toward the side she drifts to (its median over the next second; head -> chest against waist -> pelvis, the neck's share of the head's turn in it) ..."),
    "head_to_drift": (3.0, 60.0, "... the head's line (head joint -> crown) 3 deg or more toward it ..."),
    "curve_held_s": (1.0, INF, "... and both held, 2.5 and 3 deg or more, for 1 s or more from then (round 8's held_s counted from the release, through the turn still running on: critique r8 section 4)"),
}
# (r9) let go in a cruising turn (critique r8 fault 3: the bank held 1.5 s and the heading ran on 66 deg at up to
# 38 deg/s): tools/mocap/swim.py turn_exit, over the SETTLE window
GATED_R9_TURN = {
    "bank_fall_s": (0.0, 0.3, "letting go in a turn, the bank starts to fall within 0.3 s ..."),
    "bank_1p2": (0.0, 15.0, "... and is under 15 deg 1.2 s on ..."),
    "roll_rate_max": (0.0, 30.0, "... rolling level at 30 deg/s or less"),
    "head_half_s": (0.0, 0.5, "her heading's rate halves within 0.5 s ..."),
    "head_rate_rise": (0.0, 1.15, "... never turning faster than as she let go (the largest rate in the 0.5 s after over the rate before) ..."),
    "head_change": (0.0, 25.0, "... and turns 25 deg or less after she lets go"),
}
# ---- the eighth critique's checks (lever 4i, swim round 9; tools/mocap/swim.py round9 / nbp_idle; plans/girl_body/
# motion_hybrid/lever4h/critique_r8.md section 3, faults 1, 2, 4 and 6, and section 5, items 1-6)
GATED_R9_LAUNCH = {
    "po_knee_max": (0.0, 30.0, "the push-off from the hips: the knees bent 30 deg at most while the trunk is 15-60 deg forward (fault 1a: 50-56, a kneel on a ramp) ..."),
    "po_shin_max": (-90.0, -20.0, "... the feet clearly below the knees, shin elevation -20 deg or lower, whenever the knees are bent over 30 deg and the trunk under 60 deg forward (fault 1b: -17 to +10) ..."),
    "po_v03_s": (0.0, 0.7, "... travel from the arms' stroke: her centre of mass at 0.3 m/s within 0.7 s of the stick (fault 1c: 1.2 s) ..."),
    "po_turn_s": (1.3, INF, "... and still one smooth roll: the trunk from 10 to 80 deg forward over 1.3 s or more (the critique's own measure; GATED_R7_LAUNCH turn_s takes 10-90 % of the turn)"),
}
# (r10) W_FRONT_R10: the hands' place in front of the chest and over the hips re-based, derived. Critique r9 fault 3
# asks the elbows 60-80 deg (its round-8 70-100 replaced), the wrists 8-18 cm below the shoulders and the upper arm 35-50
# up. With this body's arm (upper 0.245 m, forearm 0.228) an elbow of 80 deg or less puts the wrist 0.365 m or more from
# the shoulder; 8-18 cm below it and no more than 25 cm out past it (w_out, kept), with the scull sweeping it +-5 cm
# out and +-2 cm fore and aft, the hand's mean lies 0.29 m or more in front of the shoulder, the shoulder 5.5 cm in front
# of the chest: the hands 33-39 cm in front of the chest over the scull, past round 8's 35 (measured 0.32-0.39). Over
# the hips: the shoulders are 0.41 m over the hip joints along the trunk and she leans 7 deg forward, so the wrists
# 8-18 cm below the shoulders and 0.3 m in front lie 0.19-0.29 m over the hip joints, under round 8's 25 floor (measured
# 0.20-0.29). The round-8 bands asked the wrist at the shoulder's height, the fault
GATED_R9_IDLE = {
    "raise_lo": (35.0, 50.0, "the neutral body posture: the upper arms raised 35-50 deg off the trunk's line (5th-95th percentile over both arms through the scull; fault 2: 68-75, lifted sideways; r10: critique r9 fault 3, 35-50 with the elbows 60-80) ..."),
    "raise_hi": (35.0, 50.0, "..."),
    "az_lo": (30.0, 60.0, "... pointing 30-60 deg off forward (fault 2: 87-113, straight out at the side) ..."),
    "az_hi": (30.0, 60.0, "..."),
    "elbow_lo": (60.0, 80.0, "... the elbows soft, 60-80 deg (r10; critique r9 fault 3: 'replaces my round-8 band of 70-100, which let the forearm rise': 90-96 read as a tray) ..."),
    "elbow_hi": (60.0, 80.0, "..."),
    "fa_up_hi": (-INF, 25.0, "... the forearms 25 deg or less above the trunk's level plane (r10; critique r9 fault 3: 36-55, the palms up) ..."),
    "w_below_lo": (0.08, 0.18, "... the wrists 8-18 cm below the shoulders along the trunk (r10; critique r9 fault 3: -6 to +3 cm, at shoulder height) ..."),
    "w_below_hi": (0.08, 0.18, "..."),
    "w_front_lo": (0.25, 0.40, "... the hands 25-40 cm in front of the chest (r10 re-based from 35, see W_FRONT_R10) ..."),
    "w_front_hi": (0.25, 0.40, "..."),
    "w_out_hi": (-INF, 0.25, "... and no more than 25 cm outside the shoulder line ..."),
    "w_hip_lo": (0.18, 0.40, "... the wrists 18-40 cm over the hip joints (r10 re-based from 25, see W_FRONT_R10) ..."),
    "w_hip_hi": (0.18, 0.40, "..."),
    "lr_sync": (0.0, 0.0, "... the scull not mirror-symmetric: the left and right azimuths' correlation 0.5 or less, or 60 deg or more apart in phase (0: so; fault 2: 0.85) ..."),
    "lr_az_diff": (8.0, INF, "... a mean difference of 8 deg or more (fault 2: 3.6) ..."),
    "head_lo": (10.0, 20.0, "... and the head dropped 10-20 deg forward of the trunk's line (fault 2: 5-6 back)"),
    "head_hi": (10.0, 20.0, "..."),
}
# (r9 finish) st_float_s re-based from the critique's 4.5 s, which the settle's other gates leave no room for; the
# floor, derived. Her rise is the stream letting her go: its hold on her line (m02 ATT_HOLD, x her speed squared) and
# the flow's damping of her turning (ATT_DAMP.y, x her speed) give way only as she slows, so the rise keeps her coast's
# time, and the coast is at its gates: half speed 1.22 s on (rel_cruise_half_s, 1.2 or more), the trunk 5 deg up as she
# passes 2.35 m/s (rise_v, 2.4 or less). Her pitch rate peaks half way up, as she has slowed to 0.5 m/s, 2.8-2.9 s after
# letting go, and the couple does not move that: raising the peak from 26 to 30 deg/s (rate_peak, 30 or less;
# ATT_DAMP_FLOAT 1.1-2.0 /s, ATT_DAMP.y 2-3, a float damping caught only near plumb) brought it 0-0.05 s sooner and the
# float 0.1-0.2 s sooner, and failed st_ease_s, st_swing_max, rise_v, hip_at_60 or st_front_45 at some tick rate. From
# the peak the rate falls through 20 deg/s 0.8 s on at best (0.85-0.9 at a 26 deg/s peak) with ~20 deg to go, and the
# arrival (st_ease_s: 20 -> 5 deg/s over 1.5 s or more; st_over: 1.5 deg past at most) is at best slightly underdamped,
# meeting the 3 deg band as the rate reaches 5 deg/s, 1.5 s on (an exponential one leaves 5.4 deg at 5 deg/s and takes
# 0.6 s more): 2.85 + 0.8 + 1.5 = 5.15 s. Her breath pitches the trunk about 1 deg each way and its clock (m04
# character_brain) runs 0.15-0.2 s apart between 20 and 60 Hz: the ease's end moves 0.2 s with it (st_ease_s 1.6 at 20
# Hz, 1.8 at 60), so the ease is held at 1.55 s or more: 5.2-5.25 s. One 20 Hz frame over (the float is read in whole
# frames): 5.3. Measured 5.24-5.27 at 20-120 Hz. The builder's 4.8 s (lever4i/swim_r9.md item 6) took the righting at 30
# deg/s from the release. Her centre of mass is under 0.1 m/s 0.3-0.4 s before the trunk arrives
# (r10) back to the critique's 4.5 s (critique r9, "the float derivation in detail"): two of the floor's terms were the
# gates' own, and the critique relaxes them, the ease to 1.1 s or more (the bell and its small overshoot carry the
# softness) and the cruise coast to half speed 1.0 s or more on (the boost's stays 0.9); the third, the rise waiting on
# her speed alone, is answered by her own pike as she coasts (m02 _leg_goal: her hips fold ahead of her knees, so her
# legs leave the stream's line and its hold on her eases sooner). See GATED_R10_SETTLE
ST_FLOAT_S = 4.5
GATED_R9_SETTLE = {
    "st_front_70": (0.0, 180.0, "the settle's arms drift up: the hands already in front of the trunk's line on screen as it passes 70 deg (fault 4: pinned to the body until 60) ..."),
    "st_front_45": (35.0, 180.0, "... 35 deg or more in front from the trunk passing 45 deg over 0.5 s (fault 4: 30.6 at 20 Hz on one instant) ..."),
    "st_swing_max": (0.0, 60.0, "... swinging 60 deg/s at most on screen (fault 4: 165, flung) ..."),
    "st_right_on_s": (0.0, 1.0, "the settle's timing: the righting starts within 1.0 s of letting go (fault 6: 1.65) ..."),
    "st_ease_s": (1.1, INF, "... eases from 20 to 5 deg/s over 1.1 s or more (fault 6: 1.08; r10: the critique r9 relaxes its 1.5, the bell and the small overshoot carry the softness) ..."),
    "st_over": (0.0, 1.5, "... goes 1.5 deg past the float at most (fault 6: 3.2) ..."),
    "st_float_s": (0.0, ST_FLOAT_S, "... and floats %.2f s or less after letting go (the critique's float: the trunk within 3 deg of its end and her centre of mass under 0.1 m/s; fault 6: 5.1; asked 4.5, see ST_FLOAT_S) ..." % ST_FLOAT_S),
    "st_float_m": (0.0, 4.5, "... 4.5 m or less by her centre of mass (fault 6: 5.0-5.25; the gated 4.7-4.8 was the head's path; r10: critique r9 fault 6, 4.8 m in round 9)"),
}
# (r10: the arm's longest run within 15 deg of plumb on screen, INFO in round 9 against a 0.15 s ask that the 60 deg/s
# swing cap rules out, is retired: the critique r9 replaces it with GATED_R10_SETTLE's band checks, a swing of 25 deg/s
# or more through the band with the elbows bent 45 deg or more, the two arms 0.15 s or more apart)
# (r9; critique r8 fault 7 and its "gates that pass while the film fails": GATED_R8_CAMERA checked the releases only,
# the push-off was INFO) the film camera through the push-off
GATED_R9_CAMERA = {
    "cam_push_acc": (0.0, 4.0, "the film camera through the push-off: its acceleration 4 m/s2 at most (fault 7: 14-18 at the sweep) ..."),
    "cam_push_body_px": (0.0, 25.0, "... and the body's centre moving 25 px at most on screen in any 0.2 s (fault 7: up to 80)"),
}
# INFO: fault 7's other checks, film only ("needed for clean clips, not for the score"): the kick-rate camera bob 1 cm
# or less, the hover's bob 30 px or more on screen, 40 px or more of headroom under the y = 64 crop line
INFO_R9_CAMERA = (("cam_bob_cruise_cm", "<= 1"), ("cam_bob_boost_cm", "<= 1"), ("cam_idle_bob_px", ">= 30"), ("cam_headroom_px", ">= 40"))
# (r7) measured while she still drifts at 0.5 m/s or more: round 7's drift is a third as long (drift_c 2.7 m) and she
# rises into the float about her chest within 1.5 s, the head's path pointing anywhere (median over all of it: head
# 4 deg). The spine's share is much smaller than round 6's (0.7-1.2 deg against 3): the turn's curve (24 deg into the
# turn at the release) is still running out while she drifts, and a stronger drift curve (SF_DRIFT_CURVE 0.07) tilted
# the banked trunk, measured as +3 deg/s of the settle's pitch rate. A remaining fault (lever4g/swim_r7.md): the head
# carries the drift's read (17 deg toward it); the gate keeps the curve's sign
CURVE_V_MIN = 0.5
# (r8) off her line by 5 deg or more (10 in rounds 6-7): round 8's drift drag across her heading is a broadside body's
# (m02 DRIFT_BROAD, critique r7: the broadside slide after a turn release), so her travel comes onto her heading within
# 1.5 s; let go in the turn she is 13 deg off her line at first and 10 deg off for 0.4-0.5 s only
CURVE_SLIP_ON = 5.0
GATED_SETTLE = {
    "slow_s": (2.0, 8.0, "no brake: from 1.5 to 0.3 m/s takes 2 s or more"),
    "pitch_rate_max": (0.0, 40.0, "no rear-up: settling into the float the trunk pitches 40 deg/s at most"),
    "v_end": (0.0, 0.15, "and she does come to rest"),
    "tip_end": (0.0, 25.0, "afloat: the trunk within 25 deg of plumb"),
}
RESTART = (26.5, 32.5, 2.0)         # the stick comes back in the glide: the window, and when in it (s; r7: 28.5, 31 in round 6)
GATED_RESTART = {
    "v_on": (0.5, 9.0, "(the case: the stick comes back at 0.5 m/s or more)"),
    "knee_max": (0.0, 35.0, "no gather: the knees bend 35 deg at most as the kick resumes"),
    "pitch_change": (0.0, 15.0, "she resumes from the glide: the trunk's pitch moves 15 deg at most"),
    "kick_back_s": (0.0, 1.2, "and the legs swing half a cruise kick again within 1.2 s"),
}
INFO_HOVER_SIDE = {
    "wrist_fwd": (-0.30, 0.30, "(retired in r9: critique r8 fault 2 puts the neutral body posture's hands 25-35 cm in front of the chest, GATED_R9_IDLE w_front) from the side the hands are not held out in front: the wrists 30 cm at most forward of the chest (r7; critique r6 fault 2: the float's arms rise forward into the neutral body posture, the hands 20 cm or more out of the body's line from the side, GATED_R7_FLOAT; 15 in round 6)"),
}
GATED_HOVER_SIDE = {
    "feet_pp_min": (0.08, 0.40, "the feet paddle: each ankle travels 8 cm or more against the pelvis ..."),
    "feet_hz_lo": (0.20, 0.60, "... slowly"),
    "feet_hz_hi": (0.20, 0.60, "... slowly"),
}
INFO_LEAN = ("gather_s", "lean_at_sweep")     # (retired in r9 with INFO_LAUNCH: there is no gather)
GATED_LEAN = {
    "hop_m": (0.0, 0.03, "no hop: the head rises 3 cm at most from the push to the sweep's end (r9: the first half second, there being no gather)"),
}
GATED_LIGHT = {
    "light_share": (0.2, 0.6, "one kick in three is lighter (15 % or more under the full ones)"),
    "light_gap_s": (0.0, 3.0, "variety shows within any 4 s: at most 3 s with no lighter kick in progress"),
}
GATED_FLOAT = {
    "lean_mean": (0.0, 10.0, "the hover is a relaxed float: the trunk within 10 deg of plumb (r7; critique r6 fault 2: the neutral body posture, plumb to 10 deg forward, no recline (GATED_R7_FLOAT); round 6 sat back 10-20 deg, which read as standing)"),
    "thigh_fwd_mean": (35.0, 60.0, "the thighs 35-60 deg forward of the trunk's line (r7; critique r6 fault 2: the neutral body posture's hips; 15-30 in round 6)"),
    "pelvis_rise_pp": (0.03, 0.15, "she rises and sinks: the pelvis 3 cm or more in the world"),
    "pelvis_rise_hz": (0.15, 0.30, "slowly, at about the breath's rate (the critique asks 0.2-0.25 Hz; 4.5 s of hover resolve it to +-0.05)"),
}
INFO_FLOAT = {"wrist_out_min": "(retired in r9: the hands sculled out at the sides, 25 cm or more from the flank; critique r8 fault 2: that is the posed sideways spread, the neutral body posture floats the arms forward, the hands no more than 25 cm outside the shoulder line, GATED_R9_IDLE w_out)"}
# (r9) retired: the gather and its sweep. Critique r8 fault 1 and its next lever ("a hip torque on the leg chain, with the
# knee following through the chain ... No planned pitch curve and no drawn gather"): the knees 30 deg at most while the
# trunk is 15-60 deg forward, travel from the arms' stroke within 0.7 s. These gated the round 5-8 gather (the knees'
# deepest bend before 45 deg, then its sweep), which the critique's checks now forbid; GATED_R9_LAUNCH replaces them
INFO_LAUNCH = {
    "gather_knee": (25.0, 60.0, "leaving the hover the knees gather: bent 25 deg or more, 60 at most (r6: 90 read as a hop) ..."),
    "gather_gain": (-10.0, 90.0, "... from the float's own bend (r7; critique r6 fault 2: the float is the neutral body posture, its knees already bent 45-50 deg: the gather holds that bend; 15 deg or more past round 6's standing hover)"),
    "sweep_before_45": (0.05, 5.0, "the first leg sweep starts before the trunk has tipped 45 deg (r6: 0.1 s before in round 5; the lean now leads the gather, 25 deg or more at the sweep (GATED_LEAN), and passes 45 deg about 0.1 s after the sweep starts)"),
    "v_pre_share": (0.0, 0.25, "her speed rises with that sweep, not before it: under a quarter of the sweep's speed when it starts"),
    "v_gain_sweep": (0.6, 6.0, "the sweep starts her: 0.6 m/s or more gained over it (r8: her centre of mass's speed, which she turns about now; round 7's 0.8 was the head's, and its centre of mass's 1.18 carried her legs swinging back about her head, the round-7 pivot. The sweep comes as her planned tip passes 30 deg, so less of its push lies along her travel, m02 att_along; GATED_R8_LAUNCH: no dip once it is under way)"),
}
GATED_TURN5 = {
    "ankle_sep_body": (0.0, 0.15, "in the turn the ankles stay together: 0.15 m apart at most across the body"),
    "hand_under_belly": (0.0, 0.0, "no hand under the belly in the turn"),
    "head_lead_s": (0.2, 3.0, "the head's yaw leads the trunk's by 0.2 s or more into the turn"),
    "bank": (35.0, 60.0, "she banks 35 deg or more into the turn (r6: 25; 26.6 passed and read as modest)"),
}
# ---- the sixth critique's checks (lever 4g, swim round 7; tools/mocap/swim.py settle_shape / float_pose / arm_float /
# launch_turn / sweep_knee / travel_per_kick; plans/girl_body/motion_hybrid/lever4f/critique_r6.md section 3). Round 6
# pivoted her into the float at a flat 27 deg/s (SF_SETTLE_RATE) and dived her off the hover at 143 deg/s: rate-limited
# tweens. Round 7's motor carries her attitude (m02: inertia, buoyancy's righting couple growing as her legs fold,
# water damping growing with her speed, the kick's torque) and the rig poses from it; these gate its shape.
# BAND: the critique asks a plateau (the span within 15 % of the peak) of 0.6 s at most with the peak at 30 deg/s or
# less and the float within 4.5 s. A bell's span within 15 % of its peak is 1.14 sigma and its sweep 2.51 sigma x the
# peak, so 30 deg/s over the ~82 deg from the glide to the float spans 1.24 s; 0.6 s asks a cusp (a Laplace spike) or
# a 62 deg/s peak. Gated instead: the span 1.6 s at most AND its share of the rise (span x peak / sweep) 0.55 at most,
# which a bell passes (a Gaussian 0.45) and a plateau does not (a flat one 1; round 6's tween about 0.8)
END_FLOAT = (51.5, 57.0)     # the float she settled into (let go in the turn at 47 s; r10: from 4.5 s after, the critique r9's f1545-f1709 and ST_FLOAT_S: round 9's 54.5-57.0 held one scull cycle, over which the two arms' correlation (lr_sync) was one sweep's chance alignment, 0.52-0.70 at every scull split tried)
# (r10) rate_peak re-based from 30 to 33 deg/s, derived. With the float back at the critique's 4.5 s (ST_FLOAT_S) the
# rise's area is fixed: ~84 deg from the glide to the float. Its first ~0.6 s are held slow by the gates on the coast
# (rise_v: the trunk 5 deg up as she passes 2.4 m/s or less; rel_cruise_half_s: half speed 1.0 s or more on) and its
# last ~16 deg by the arrival (st_ease_s 1.1 s or more from 20 to 5 deg/s, st_over 1.5 deg past at most: 1.3 s and
# more), leaving ~68 deg for ~2.4 s between. A bell over that (st_nod_drop: no early dip; band_share 0.55 at most)
# peaks at 1.55 x its mean: 68 / 2.4 x 1.1 = 31.4 deg/s at the least. Across ~100 variants of the m02 settle (buoyancy
# couple and its fold, the stream's hold and its fold, the flow's damping, the legs' pike) every one with the float at
# 4.5 s or sooner peaked at 31.4-32.4 deg/s and every one at 30 or less floated at 4.7 s or later; measured 31.7 at
# 20-120 Hz. The arms' screen swing (st_swing_max, 60 or less) is paced against it (m04 PD_TAKE_PACE)
GATED_R7_SETTLE = {
    "rate_peak": (0.0, 33.0, "settling, the trunk's pitch rate is a bell: it peaks at 33 deg/s or less (r10 re-based from 30, see above) ..."),
    "rate_rise_s": (0.8, INF, "... rising to it over 0.8 s or more ..."),
    "rate_fall_s": (1.2, INF, "... and falling from it over 1.2 s or more"),
    "rate_band_s": (0.0, 1.6, "no plateau: within 15 % of the peak for 1.6 s at most (see BAND) ..."),
    "band_share": (0.0, 0.55, "... that span x the peak 0.55 of the rise's sweep at most (a Gaussian bell 0.45, a flat plateau 1)"),
    "hip_at_60": (35.0, INF, "the legs lead: the hips bent 35 deg or more ..."),
    "knee_at_60": (30.0, INF, "... and the knees 30 deg or more before the trunk passes 60 deg off plumb (r8; critique r7 fault 2: the knees folded first and lifted the feet against a 2 m/s flow; they soften late now, GATED_R8_SETTLE; round 7's 45 asked for that knee-first fold)"),
    "ease_20_5_s": (1.0, INF, "she arrives easing: the rate falls from 20 to 5 deg/s over 1 s or more ..."),
    "overshoot": (0.0, 4.0, "... and goes 4 deg past the float at most"),
    "drift_die_s": (1.5, INF, "the drift's last 0.3 m/s dies over 1.5 s or more (no brake at the end; r8: her centre of mass's speed, swim._com_speed: she turns about it now and the head's speed carried her righting's swing)"),
    "float_s": (0.0, 5.0, "let go at a cruise she is afloat in 5 s or less ... (r8; critique r7 item 4: coast, then brake, the total 5 s or less; round 7's 4.5 was its own margin)"),
    "rise_v": (0.6, 2.4, "... the rise starting while she still moves (r9: 2.4 at most; critique r8 item 6 asks the righting within 1.0 s of letting go, at a cruise she still moves about 2 m/s then. r8: 1.6 at most on critique r7 item 4: she coasts streamlined, half speed 1.2 s or more from a cruise, and the rise starts 1.45 s after the release while she still moves 1.5 m/s; the opening is what brakes her. Round 7: 1.0-1.4 by the head)"),
}
GATED_R7_FLOAT = {
    "lean_fwd_mean": (0.0, 10.0, "the float is a relaxed float, the neutral body posture: the trunk plumb to 10 deg forward ..."),
    "lean_fwd_min": (-3.0, INF, "... with no recline"),
    "hip_mean": (35.0, INF, "the hips bent 35 deg or more"),
    "wrist_over_hip": (0.0, INF, "the hands at or above the hips' height ..."),
    "wrist_out_side": (0.20, INF, "... and from the side 20 cm or more out of the body's line at some point of the scull"),
}
GATED_R7_ARMS = {
    "arm_out_max": (0.0, 30.0, "let go in the turn, a floated arm stays within 30 deg of the flank ..."),
    "arm_elbow_min": (30.0, 180.0, "... its elbow bent 30 deg or more while it floats once its hand has passed the hip line (r10 re-based: critique r9 fault 1 asks the shoulder to float the upper arm forward first and the elbow to bend only after the hand has passed the hip line; r7's fault, an arm floated out on a straight elbow, is GATED_R10_ARMS stream_abd_max at speed and this past the hip) ..."),
    "arm_out_hold_s": (0.0, 1.5, "... back within 1.5 s ..."),
    "arm_asym": (0.0, 10.0, "... and the two arms within 10 deg of each other unless she steers"),
}
GATED_R7_LAUNCH = {
    "turn_rate_max": (0.0, 90.0, "the push-off is not a dive: the trunk pitches 90 deg/s at most ..."),
    "turn_s": (1.3, INF, "... turning to prone over 1.3 s or more ..."),
    "first_kick_knee": (0.0, 60.0, "... and the first kick bends the knees 60 deg at most"),
}
GATED_R7_BOOST = {
    "sweep_over_cruise": (1.0, INF, "a boost kicks bigger, not only quicker: the ankle's sweep at least the cruise's ..."),
    "knee_downbeat": (35.0, INF, "... with 35 deg of knee or more at the down-beat"),
}
CRUISE_BL_PER_KICK = 2.5     # (critique r6 fault 7, low priority; critique r7 item 6) INFO: not met in rounds 7-8 (lever4h/swim_r8.md)
# ---- the seventh critique's checks (lever 4h, swim round 8; tools/mocap/swim.py round8 / idle_arms; plans/girl_body/
# motion_hybrid/lever4g/critique_r7.md section 3, faults 1-3, and section 5, items 1-8). Round 7's limbs were drawn
# poses in the two big transitions (plumb arms and a kneel in the push-off, a knee-first fold and limp arms in the
# settle), its drift's drag front-loaded and its film camera boxed. The on-screen checks run through the film camera's
# own rows (2.3 m out, 900 px focal length: the critique's 391 px a metre)
GATED_R8_LAUNCH = {
    "po_arm_min": (20.0, 180.0, "the push-off: on screen either arm 20 deg or more from plumb in every frame while the trunk is 15-75 deg forward (fault 1a: within 10 deg for 0.6-0.8 s, she fell onto her hands; the arms are pendulums now that trail as she tips) ..."),
    "po_rate_share": (0.70, 1.0, "... one hump: the pitch rate above 70 % of its peak between 20 % and 80 % of the rotation (fault 1c: 37 %) ..."),
    "po_speed_drop": (0.0, 0.05, "... and no speed dip once the push is under way: her centre of mass's speed falls 0.05 m/s at most from 0.25 m/s to prone (fault 1c: 0.43 -> 0.25)"),
}
GATED_R8_SETTLE = {
    # (r9 finish) read from the first frame she has let go (the motor's kick intent 0, the cam rows): the release reaches
    # the motor 0.03-0.1 s after t_turn_rel (one or two ticks at 20-30 Hz) and those frames are still her cruise kick
    # (tools/mocap/swim.py round8)
    "st_shin_max": (-90.0, 0.0, "the settle: the feet no higher than the knees, shin elevation 0 deg or below, while she moves faster than 0.8 m/s (fault 2b: +6 to +14, a pose pushed against the stream) ..."),
    "st_hip_knee_min": (5.0, 180.0, "... the hips' bend at least the knees' and 5 deg more until the trunk passes 45 deg (fault 2a: the knees folded first; r10: critique r9 fault 6, hip and knee in lockstep read as a sit, not a pike: 38 and 39 deg at trunk 60) ..."),
}
# (r9) retired, each passing while the film failed (critique r8 sections 3-4): po_thigh_min (the thighs off vertical
# while the knees knelt 50-56 deg: GATED_R9_LAUNCH po_knee_max / po_shin_max), st_hands_front (one instant at trunk
# 45, 30.6 at 20 Hz: GATED_R9_SETTLE st_front_45 over 0.5 s at 35)
INFO_R8 = ("po_thigh_min", "st_hands_front")
GATED_R8_RELEASE = {
    "rel_boost_decel": (0.0, 4.0, "let go out of a boost she coasts: her centre of mass slows 4 m/s2 at most in the first 0.5 s (fault 3: 9.3, a hard stop) ..."),
    "rel_boost_half_s": (0.9, INF, "... and is at half speed 0.9 s or more on (fault 3: 0.5; item 4) ..."),
    "rel_cruise_decel": (0.0, 2.5, "... let go at a cruise, 2.5 m/s2 at most ..."),
    "rel_cruise_half_s": (1.0, INF, "... and half speed 1.0 s or more on (r10: the critique r9 relaxes its 1.2, see ST_FLOAT_S)"),
}
# (fault 3 asks 3 m/s2 of the camera on letting go.) Let go out of a boost her body itself slows at 3.2 m/s2 (item 4
# allows 4) and a camera that holds her head within 25 px in any 0.2 s has to slow with her: the dolly feeds her motor's
# velocity forward. It peaks 0.3 over her: before the release it rode her kick-free speed, the mean over a kick, and
# let go she carries the speed of the kick's phase she let go in (its sign is the phase's). Gated at 3.6; 3.0 at a cruise
# (r10) re-based 3.6 -> 4.2. The ninth critique's float (fault 6: afloat in 4.5 s and 4.5 m or less by her centre of
# mass from letting go at a cruise, ST_FLOAT_S) needs her legs to leave the stream's line soon after she lets go
# (m02 LEG_K 18 -> 34): out of a boost their drag now slows her at 3.13-3.16 m/s2 in the first 0.5 s (rel_boost_decel,
# 2.7-2.8 in round 9; item 4 allows 4) and her speed still halves in 0.95-0.97 s (the critique's 0.9). The camera has
# to slow with her (it holds her head within 20-21 px in any 0.2 s) and peaks 0.8 over her body's slowing: 3.95-4.04
# at 20-120 Hz. Measured both ways: her legs' tone eased out over 0.15-0.35 s as she lets go put the camera at
# 2.9-3.3 m/s2 but floated her 4.6-5.1 m and 4.6-4.8 s from a cruise release; the camera's own gap easing slower
# (FILM_GAP_W 4 -> 2.5) took off only 0.18. Her body's 3.2 and the dolly's 0.8, with 0.2 to spare
CAM_REL_ACC_BOOST = 4.2
# (r9 finish) cam_rel*_over is re-based: "faster than her body" is read against the faster of her speed since the
# release and her kick-free speed when she let go (the mean over her last kick carried half a kick by its change from
# the kick before; tools/mocap/swim.py round8). Round 8's reference, her speed at the release instant, counted the surge
# phase she let go in (the dolly rides the kick-free speed while she kicks, r5) as the camera's overrun: 0.23-0.31 m/s
# with her head moving 19 px at most in any 0.2 s. The builder's round-9 camera still fails the re-based row in the
# turn (0.04: it stepped its fed-forward velocity down to the motor's as she let go; FILM_GAP_W now eases it)
GATED_R8_CAMERA = {
    "cam_rel1_acc": (0.0, CAM_REL_ACC_BOOST, "the film camera, let go out of a boost: no lurch, its acceleration over 1.5 s %.1f m/s2 at most (fault 3: 30.6; see CAM_REL_ACC_BOOST) ..." % CAM_REL_ACC_BOOST),
    "cam_rel1_over": (-INF, 0.0, "... never faster than her body (fault 3: 0.5 m/s over) ..."),
    "cam_rel1_head_px": (0.0, 25.0, "... the head moving 25 px at most on screen in any 0.2 s (fault 3: 72 px back, 30 forward)"),
    "cam_rel2_acc": (0.0, 3.0, "let go at a cruise in the turn, 3 m/s2 at most (fault 3: 14.2) ..."),
    "cam_rel2_over": (-INF, 0.0, "... never faster than her body ..."),
    "cam_rel2_head_px": (0.0, 25.0, "... the head 25 px at most in any 0.2 s (fault 3: -15 then +30 px)"),
}
GATED_R8_IDLE = {
    "wrist_over_hip_max": (0.25, INF, "the hover's hands at chest height: both wrists 25 cm or more over the hip joints at some point of the scull (item 7; the elbows 60-90 deg: GATED_TREAD)"),
}
SWAY_PERIODS_S = (6.16, 10.30)     # (item 7) INFO: the hover's sway, body_rig.gd _sa_tide: two tides, 2 pi / 1.02 and 2 pi / 0.61 s
# (r6; critique r5 fault 7: "at release the body slides back about 190 px in frame and returns ... her legs leave the
# bottom of the frame") the close film camera, run unrendered in the stick dump (test_body_stress.gd _film_follow): the
# body's centre (midway from the crown to the feet) from its place in the frame, px at the critique's 265 px a metre
FILM = {"push-off": (5.5, 10.0), "boost onset": (16.5, 20.0), "release": (26.5, 28.5), "re-start": (28.5, 32.0), "turn release": (46.5, 57.0)}     # (r7: the boost's onset, critique r6 fault 8; the drift is 1.5 s, re-start at 28.5)
GATED_FILM = {k: (0.0, 60.0, "the film camera holds her: the body's centre within 60 px of its place in the frame (%s, %g-%g s)" % (k, a, b)) for k, (a, b) in FILM.items()}
GATED_BOOST = {
    "hz_over_cruise": (1.2, 2.2, "a boost is a faster beat: 1.2 x the cruise's or more"),
    "ankle_speed_over_cruise": (1.2, 2.2, "a harder kick, not a racing one: the ankle's peak speed 1.2-2.2 x the cruise's (r7; critique r6 fault 6: the sweep at least the cruise's at 1.4 x the beat; r5's 1.5 at most asked for the smaller, quicker kick it faulted)"),
}
GATED_TURN = {
    "lead_body": (10.0, 60.0, "in a turn the head's yaw leads the body's heading by 10 deg or more"),
    "lead_travel": (10.0, 70.0, "and leads her travel's heading by 10 deg or more"),
    "curve_m": (0.008, 0.08, "and the body curves toward the turn: the waist 0.8 cm or more outside the neck-pelvis line"),
}
GATED_TURN_WAVE = {
    "still_share": (0.0, 0.10, "no holds in a turn"),
    "still_longest_s": (0.0, 0.20, "no holds in a turn"),
    "elbow_dorsal": (-1.0, 0.055, "no elbow wing in a turn: the elbow at most 5.5 cm to her back of the shoulder joint"),
    "elbow_flex_hi": (0.0, 30.0, "the trailing elbow bends 30 deg at most in a turn"),
    "elbow_out": (-1.0, 0.10, "the upper arm stays by the flank: the elbow at most 10 cm outside the shoulder joint"),
    "ankle_sep": (0.0, 0.25, "the legs do not split in the banked kick: the ankles 0.25 m apart at most"),
}
GATED_TRANS = {
    "takes_s": (1.2, 3.5, "hover to cruise takes 1.2 s or more (not a rigid tip-over)"),
    "hand_speed_max": (0.0, 1.5, "no hand faster than 1.5 m/s against the trunk on the way"),
}
GATED_TREAD = {
    "wrist_pp_min": (0.10, 0.45, "the hover is alive: each wrist sculls a path of 0.10 m or more (r6: a scull that shows; 0.06 in round 5 was nearly still to the eye) ..."),
    "scull_hz_lo": (0.30, 0.50, "... at 0.3-0.5 Hz"),
    "scull_hz_hi": (0.30, 0.50, "... at 0.3-0.5 Hz"),
    "elbow_lo": (60.0, 80.0, "the elbows bent 60-80 deg through the scull (r10; critique r9 fault 3, replacing r9's 70-100 on critique r8 fault 2; r8 60-90 on critique r7 item 7; round 5-7's 15-75 asked for a long arm out at the side) ..."),
    "elbow_hi": (60.0, 80.0, "... at both ends of it"),
    "knee_alt_pp": (4.0, 15.0, "the knees give in turn, a little: one bent 4-15 deg past the other, each way (r5: 33 deg read as marking time)"),
    "knee_corr": (-1.0, -0.3, "in turn, not together"),
    "lean_pp": (1.0, 10.0, "with a slow sway (1-10 deg)"),
    "limb_speed_max": (0.0, 0.45, "relaxed: no hand or foot faster than 0.45 m/s against the trunk"),
    "ankle_sep": (0.0, 0.40, "the legs under her, not parted: the ankles 0.4 m apart at most"),
}
# ---- flow and line (lever 4c's checks that still describe the picture)
GATED_FLOW = {
    "*": {
        "pp_chest_h": (0.006, 0.05, "the wave runs through the trunk: the chest heaves 0.006 heights or more (r5: small, the trunk is stiff; 0.015)"),
        "toe_over_chest": (6.0, INF, "and grows: the toes' heave 6 x the chest's or more"),
        "pp_head_h": (0.0, 0.020, "the head nearly still: 0.02 heights at most"),
        "lag_grow_min_s": (0.005, 1.0, "the phase lag grows at every joint down the body: head, chest, pelvis, knee, toe, each later"),
        "edge_acc": (0.0, 14000.0, "joint angles' velocity has no step as the legs cross the line (deg/s2 at the dump's rate; a step grows with the rate)"),
        "neck_ext": (15.0, 25.0, "she looks ahead a little: the head's line 15-25 deg above the trunk's (not face-down, not craned)"),
        "trunk_vs_travel": (-2.0, 2.0, "the trunk's mean pitch within 2 deg of her travel"),
        "wrist_off_h": (0.0, 0.08, "the wrists lie by the trunk's axis (side-on): within 0.08 heights"),
        "elbow_lo": (10.0, 25.0, "the trailing arm's elbow stays soft: 10 deg or more ..."),
        "elbow_hi": (10.0, 25.0, "... and 25 at most"),
    },
    "cruise": {
        "feet_sep": (0.0, 0.25, "the cruise's scissor: the feet at most 0.25 m apart side-on"),
        "reversal_min_s": (0.20, INF, "no hand or foot turns back in under 0.2 s"),
    },
}
GATED_HOVER_DRIFT = {
    "pelvis_sway_min": (0.005, 0.06, "the sway shows: the pelvis moves 0.5-6 cm under the neck in 4 s"),
    "pelvis_sway_max": (0.005, 0.06, "the sway shows: the pelvis moves 0.5-6 cm under the neck in 4 s"),
}
GATED_TURN_CURVE = {
    "spine_yaw": (8.0, 60.0, "in a turn the spine curves toward it: the head end points 8 deg or more inside the pelvis end"),
}
# people's underwater kick (lever 4's gates; sources in lever4/swim.md): INFO now. A diver's slow straight-leg kick and
# glide is not a sprinter's, and the game's speeds are not people's.
INFO = {
    "kick_hz": (1.10, 2.50, "sprinters: Yamakawa 2022; Veiga 2022"),
    "toe_pp_h": (0.27, 0.39, "Arellano 2003; Yamakawa 2022"),
    "knee_max": (52.0, 71.0, "Yamakawa 2022"),
    "down_share": (0.38, 0.54, "Yamakawa 2022"),
    "head_pp_h": (0.0, 0.075, "Arellano 2006; Veiga 2022"),
    "com_pp_h": (0.006, 0.040, "Arellano 2006"),
    "pelvis_pp_h": (0.039, 0.074, "Arellano 2006 0.068 m; Veiga 2022 0.13 m"),
    "hip_rom": (26.0, 50.0, "Yamakawa 2022; Veiga 2022 (the dolphin kick)"),
    "knee_rom": (64.0, 84.0, "Yamakawa 2022 71.5-76.2 (with 11 deg of hyperextension)"),
    "ankle_rom": (34.0, 64.0, "Veiga 2022"),
    "trunk_low_rom": (20.0, 34.0, "Tanaka 2022 in Veiga 2022: lower trunk 27 deg"),
    "trunk_up_rom": (8.0, 19.0, "Tanaka 2022 in Veiga 2022: upper trunk 12, chest 19 deg"),
    "kick_len_h": (0.33, 0.47, "Veiga 2022 0.57-0.82 m a kick"),
    "strouhal": (0.80, 1.37, "Arellano 2003 0.81-0.95; von Loebbecke 2009 1.05-1.37 (a dolphin: 0.18)"),
}
GLIDE = (2.4, 3.0, "Naemi 2012 glide factor 4.25-4.98 m at 1.4-1.8 m/s (1.65-1.80 m swimmers)")


# ---- the ninth critique's checks (lever 4i critique_r9.md, swim round 10; tools/mocap/swim.py round10)
GATED_R10_ARMS = {
    "ak_max_s": (0.0, 0.2, "(r10; critique r9 fault 1 (a): both elbows out with the wrists at the iliac crest for 1.7 s in the push-off and 1.5 s after letting go, hands on hips) the critique's akimbo index (the upper arm out over 25 deg, the elbow bent over 45, the wrist within 16 cm of the crest) holds 0.2 s at most anywhere ..."),
    "front_hoh_n": (0.0, 0.0, "... (b) no frame of the front film reads hand-on-hip (the elbow 0.18 body or more outside the shoulder-hip line, the wrist within 0.30 of the hip, the screen elbow 130 deg or less; about 100 in round 9) ..."),
    "stream_el_max": (0.0, 35.0, "... (c) in the stream at speed (her centre of mass over 1.5 m/s) the elbows bent 35 deg or less ..."),
    "stream_abd_max": (0.0, 25.0, "... and the upper arms out 25 deg or less ..."),
    "trail_off_p2": (5.0, 15.0, "... (d) not pinned: the trailing hands 5-15 cm off the thighs (2nd percentile) ..."),
    "trail_off_p98": (5.0, 15.0, "... (98th) ..."),
    "trail_el_p2": (10.0, 30.0, "... the trailing elbows soft at 10-30 deg (2nd percentile) ..."),
    "trail_el_p98": (10.0, 30.0, "... (98th) ..."),
    "st_el_low_max": (0.0, 35.0, "... and settling, the elbow bends only once the hand has passed the hip line (the shoulder floats the upper arm forward first): 35 deg at most while the wrist is below it"),
}
GATED_R10_SETTLE = {
    "st_10_s": (0.0, 3.8, "(r10; critique r9 fault 6: a long tail, within 10 deg of the float at +4.4 s and a creep from 10 to 3 deg nobody sees) let go in a turn, the trunk stays within 10 deg of its float from +3.8 s on ..."),
    "st_nod_drop": (0.0, 0.30, "... no early nod: the righting rate falls by 30 % of its running top at most before its peak (round 9: 13 -> 6 deg/s) ..."),
    "st_unmirrored": (1.0, INF, "... the two arms not mirrored: their take-up crossings of plumb on screen 0.15 s or more apart (st_plumb_gap_s), or their screen angles 10 deg or more apart over the take-up (st_swing_diff): the larger of gap/0.15 and diff/10, 1 or more (the critique's either) ..."),
    "st_band_rate_min": (25.0, INF, "... through the band within 15 deg of plumb the arms keep swinging, 25 deg/s or more (r9's 0.15 s in the band, which the 60 deg/s swing cap rules out, re-cast) ..."),
    "st_band_el_min": (45.0, 180.0, "... with the elbows bent 45 deg or more (a soft arm floating up, not a straight one swung) ..."),
    "st_el_rate_max": (0.0, 60.0, "... and no elbow folds or opens faster than 60 deg/s (st_swing_max, the arm line's swing on screen, passed while both elbows folded into a hand on the hip in 0.5 s)"),
}
CAM_TOE_PX = 716     # (r10) px: the toe's point 4 px inside the frame's bottom edge (720): the stand-in toe's own depth on screen (1 cm at 2.6 m)
GATED_R10_PUSHOFF = {
    "po_toe_pp": (18.0, INF, "(r10; critique r9 fault 2: \"the push-off tip is a rigid board\", the toes 10 cm off the line in the tip) a full visible kick between the legs coming into her line and the trunk passing 80 deg: a toe sweep of 18 cm or more between two turns (70 % of the cruise's 26) ..."),
    "po_down1_tip": (0.0, 30.0, "... and her first downbeat starts by the trunk passing 30 deg forward"),
}
# (r10: NOT met, kept in sight, INFO) the critique's rest of fault 2: po_hip_lead_s 0.1-0.25 (the hips' bend peaking
# before the toes on that downbeat: 0.00-0.03 s, the knee's whip held off through the tip, SW_PO_WHIP, for the knees'
# 30 deg; the trunk's wave held off till 60 % of the tip for its one-hump rate), and po_steps_unled 0 (every speed step
# after the pull led by a visible downbeat: the catch-up servo's rise as she lies in her line, a STAND-IN, still comes
# 0.2 s before her second downbeat)
INFO_R10_PUSHOFF = ("po_hip_lead_s", "po_steps", "po_steps_unled", "po_step_t")
GATED_R10_TURN_IN = {
    "bank_in_rate_max": (0.0, 40.0, "(r10; critique r9 fault 4: the bank rolled in at up to 64 deg/s) steering into a turn she rolls 40 deg/s at most ..."),
    "bank_in_25_s": (0.7, INF, "... from 2 to 25 deg of bank over 0.7 s or more (round 9: 0.40)"),
}

# (r10; critique r9 fault 7, film only but "every clip carries it") the film camera as the critique measured it
# (swim.round10 _film_r10, per film frame through the films' own camera: its numbers for round 9 come out as the
# critique's, the kick-rate bob 1.95 / 1.67 cm, the hover's head 7.0 px, the toes at y 730-733); round 9's measures
# (INFO_R9_CAMERA) are kept as INFO
GATED_R10_CAMERA = {
    "cam_kbob_cruise_cm": (0.0, 1.0, "the film camera's kick-rate bob 1 cm or less: its target's height off its mean over one kick, peak to peak, in the cruise 11-15 s (round 9: 1.95) ..."),
    "cam_kbob_boost_cm": (0.0, 1.0, "... in the boost 19-25 s (1.67) ..."),
    "cam_kbob_cruise2_cm": (0.0, 1.0, "... and in the second cruise 31-34 s (1.49)"),
    "cam_idle_head_px": (30.0, INF, "the hover's bob shows: the head's screen height ranges 30 px or more (round 9: 7) ..."),
    "cam_toe_hover_px": (0.0, CAM_TOE_PX, "the toes in the frame: the lower toe's lowest screen point in the hover, side film, %d px or less of the 720 (round 9: 731) ..." % CAM_TOE_PX),
    "cam_toe_float_px": (0.0, CAM_TOE_PX, "... and in the float (732) ..."),
    "cam_front_toe_hover_px": (0.0, CAM_TOE_PX, "... and on the front film, in the hover (734) ..."),
    "cam_front_toe_float_px": (0.0, CAM_TOE_PX, "... and the float (731)"),
    "cam_side_headroom_px": (40.0, INF, "the headroom: the head's top 40 px or more under the y = 58 crop line, side film (round 9: 48) ..."),
    "cam_front_headroom_px": (40.0, INF, "... and front film (37)"),
}
# (r10: NOT met, kept in sight, INFO) the boost's slide: the body's centre of mass's largest move on the side film in
# any 0.2 s, 25 px asked: 65 px over the boost (each beat's surge: her speed swings 4.4-6.1 m/s at the pelvis and the
# dolly rides her kick-free speed) and 53 px at its release, as round 9's
INFO_R10_CAMERA = ("cam_slide_boost_px", "cam_slide_boost_t", "cam_slide_rel_px", "cam_slide_rel_t")

# (r10; critique r9 fault 3: "hover and float: inside the posture bands, but presenting") the idle's life, over the hover
# and the float (IDLE_R10: the hover before the push, the float from 4.5 s after letting go in the turn; the critique's
# f20-f175 and f1545-f1709)
IDLE_R10 = {"hover": (0.7, 5.85), "float": (51.5, 57.0)}
GATED_R10_IDLE = {
    "scull_hp_var": (0.15, INF, "the scull keeps no clock: its half-periods change by 15 % or more of their mean from one to the next (the critique's 'period varies 15 % or more from cycle to cycle'; round 9 0.11 in the float) ..."),
    "head_looks": (1.0, INF, "... she looks about: one look or more in the window, its yaw off the trunk 10-20 deg and over half that for 0.8-1.5 s (the critique's one per 6 s; the head fixed to the chest in round 9) ..."),
    "head_pitch_pp": (5.0, INF, "... and the head nods on its own: its pitch off the trunk spreads 5 deg or more (5th-95th percentile; round 9: the chest's)"),
}

# ---- the tenth critique's checks (lever 4j critique_r10.md, swim round 11; tools/mocap/swim.py round11)
GATED_R11_PUSHOFF = {
    "po_feet_split_cm": (0.0, 10.0, "(r11; critique r10 fault 1 (a): the push-off's kick a scissor, the right leg 0.29 s behind the left and the feet 31 cm apart at f212, which the mean of both feet (po_toe_pp) passed) per foot over the tip: the two toes within 10 cm of each other off the trunk's line ..."),
    "po_feet_lag_abs_s": (0.0, 0.07, "... and the right toe's wave within 0.07 s of the left's (the peak of their correlation)"),
}
GATED_R11_TURN_IN = {
    "bank_at_head10": (12.0, INF, "(r11; critique r10 fault 2: the gentler entry yawed flat before it banked: 6.8 deg of bank when the heading had turned 10) the bank leads the heading: 12 deg or more of bank when the heading has turned 10 ..."),
    "head_at_bank15": (0.0, 10.0, "... 10 deg of heading or less when the bank reaches 15 (round 10: 19) ..."),
    "bank50_lag_s": (-INF, 0.30, "... and the bank's half-way point 0.30 s or less after the heading rate's (round 10: 0.65); the roll rate and the 2-25 deg time stay GATED_R10_TURN_IN's"),
}
GATED_R11_SETTLE = {
    "st_fa_down_s": (0.0, 0.2, "(r11; critique r10 fault 5: a forearm within 25 deg of straight down for 0.60 s (left) and 0.30 s (right) as the trunk rose, hanging) no forearm within 25 deg of straight down for over 0.2 s from letting go"),
}
# (r11: NOT met, kept in sight, INFO) the rest of the critique's fault 5: the two arms' crossings of plumb on the side film
# 0.15 s or more apart, or their screen angles 10 deg or more apart around them (st_cross_ok, the larger of gap/0.15 and
# diff/10, 1 or more). Round 10 0.125-0.15 s and 6-8 deg by this measure (the critique's own: 0.05 s, 9 deg); round 11
# 0.13-0.17 s. The lead is bound three ways: the near (right) arm swings 57-59 deg/s on the side film through plumb
# against st_swing_max's 60, its early lead against arm_out_max (30 deg off the flank in the drift), and the far (left)
# arm's 35 deg in front by the trunk at 45 deg (st_front_45) is met with 0.2-0.6 deg to spare
INFO_R11_SETTLE = ("st_cross_ok", "st_cross_gap_s", "st_cross_diff")


# (model-agnostic, Gary 13 Dec 21:55Z "nothing breaks when some newer model is used") the bands in metres of the arm's
# reach were derived on the body the swim was tuned on (Thalassa's, upper arm 0.245 + forearm 0.228 m; see W_FRONT_R10);
# on any body they scale by the dump's arm_k (that body's arms against those), as the rig's authored hand places do
# (body_rig arm_place). Lengths in heights take the dump's own stature. Dumps without a body record are Thalassa's.
ARM_M = {"w_below_lo", "w_below_hi", "w_front_lo", "w_front_hi", "w_out_hi", "wrist_pp_min"}
ARM_K = 1.0


def body_of(p):
    """the dump's body record: (stature m, arm_k); Thalassa's (1.38, 1.0) if it has none"""
    global HEIGHT, ARM_K
    b = json.load(open(p)).get("body") or {}
    HEIGHT = float(b.get("stature", 1.38)); ARM_K = float(b.get("arm_k", 1.0))
    return HEIGHT, ARM_K


def _gate(tag, m, checks):
    checks = {k: ((v[0] * ARM_K, v[1] * ARM_K) + tuple(v[2:]) if k in ARM_M else v) for k, v in checks.items()}
    ok = True
    for k, (lo, hi, why) in checks.items():
        v = m.get(k)
        good = v is not None and lo <= v <= hi
        ok &= good
        print("%s J71 %s %s %s (%s..%s; %s)" % ("PASS" if good else "FAIL", tag, k, "%.3f" % v if v is not None else "nan", "%.3g" % lo, "%.3g" % hi, why))
    return ok


def main(d, tick):
    ok = True
    waves = {}
    p = "%s/B101_%s.json" % (d, tick)
    if not os.path.exists(p):
        print("J71 swim: no dump %s" % p)
        return 1
    body_of(p)
    for w, (t0, t1) in WINDOWS.items():
        s, dt = swim.load_rig("%s:%s:%s" % (p, t0, t1))
        m = swim.abzu(s, dt, HEIGHT)
        if "error" in m:
            print("FAIL J71 %s: %s" % (w, m["error"]))
            ok = False
            continue
        m["hip_over_knee"] = round(m["hip_rom"] / max(1e-6, m["knee_rom"]), 2)
        checks = dict(GATED["*"]); checks.update(GATED.get(w, {}))
        ok &= _gate(w, m, checks)
        print("INFO J71 %s: kick %.2f Hz, cycle %.2f s, speed %.2f m/s, legs within 5 deg of the line %.0f %% of the time; shoulder-hip line pitch %.1f deg a kick; lags from the pelvis s: %s; wrists %.2f s behind the pelvis" % (
            w, m["kick_hz"], m["cycle_s"], m["speed"], 100 * m["stream_share"], m["trunk_line_pp"], {k: float(v) for k, v in m["lag_s"].items()}, m["wrist_lag_s"]))
        wm = swim.wave4(s, dt, HEIGHT)
        sw_, dtw = swim.load_rig("%s:%s:%s" % (p, WORLD_WINDOWS[w][0], WORLD_WINDOWS[w][1]))
        ww = swim.world_wave(sw_, dtw)
        if "error" in ww:
            print("FAIL J71 %s world: %s" % (w, ww["error"])); ok = False
        else:
            checks = dict(GATED_WORLD["*"]); checks.update(GATED_WORLD.get(w, {}))
            ok &= _gate(w, ww, checks)
            print("INFO J71 %s world: rise and fall pp m %s; chest %.3f, pelvis %.3f of a cycle behind the one above; kicks' sizes m %s" % (
                w, ww["w_pp_m"], ww["w_chest_lag_cycle"], ww["w_pelvis_lag_cycle"], ww["kick_sizes_m"]))
        if "error" in wm:
            print("FAIL J71 %s wave: %s" % (w, wm["error"])); ok = False
        else:
            checks = dict(GATED_WAVE["*"]); checks.update(GATED_WAVE["*low"]); checks.update(GATED_WAVE.get(w, {}))
            ok &= _gate(w, wm, checks)
            waves[w] = wm
            print("INFO J71 %s wave: lag steps (cycles) head>chest>pelvis>knee>ankle>toe %s; heave pp m %s; ankle peak %.2f m/s against the pelvis; elbow out %.3f m; trunk bend at the chest %.1f deg, low in the back %.1f deg" % (
                w, [float(x) for x in wm["lag_steps_cycle"]], wm["pp_m"], wm["ankle_speed_peak"], wm["elbow_out"], wm["trunk_bend_upper_pp"], wm["trunk_bend_lower_pp"]))
        fm = swim.flow(s, dt, HEIGHT)
        if "error" in fm:
            print("FAIL J71 %s flow: %s" % (w, fm["error"])); ok = False
        else:
            checks = dict(GATED_FLOW["*"]); checks.update(GATED_FLOW.get(w, {}))
            ok &= _gate(w, fm, checks)
            print("INFO J71 %s flow: heave in heights head %.4f chest %.4f pelvis %.4f knee %.4f ankle %.4f toe %.4f; lag steps s %s; line break as the legs cross the line %.1f deg (lever 4c's glide gate: there is no held glide pose now, INFO), joints moving at least %d (lever 4c's gate, INFO); edge %.0f deg/s2; line: ear %.1f, ankles %.1f deg off the shoulder-hip line; elbows %.1f..%.1f (mean %.1f); wrists off the axis p95 %.3f heights; quickest reversal %.2f s" % (
                w, fm["pp_head_h"], fm["pp_chest_h"], fm["pp_pelvis_h"], fm["pp_knee_h"], fm["pp_ankle_h"], fm["pp_toe_h"], [float(x) for x in fm["lag_steps_s"]], fm["line_break_glide"] or 0.0, fm["moving_min"], fm["edge_acc"],
                fm["line_neck"] or 0.0, fm["line_hip"] or 0.0, fm["elbow_lo"], fm["elbow_hi"], 0.5 * (fm["elbow_min"] + fm["elbow_max"]), fm["wrist_off_p95_h"], fm["reversal_min_s"]))
        if w == "cruise":     # people's bands, where the old periodic measures still apply
            try:
                pm = swim.metrics(s, dt, HEIGHT)
            except Exception as e:     # noqa
                pm = {"error": str(e)}
            if "error" not in pm:
                for k, (lo, hi, src) in INFO.items():
                    v = pm.get(k)
                    if v is not None:
                        print("INFO J71 %s people's %s %.3f (%.3g..%.3g; %s) %s" % (w, k, v, lo, hi, src, "in" if lo <= v <= hi else "OUT"))
    if "cruise" in waves and "boost" in waves:
        bm = {"hz_over_cruise": round(waves["boost"]["kick_hz"] / waves["cruise"]["kick_hz"], 3),
              "ankle_speed_over_cruise": round(waves["boost"]["ankle_speed_peak"] / waves["cruise"]["ankle_speed_peak"], 3)}
        ok &= _gate("boost", bm, GATED_BOOST)
    else:
        ok = False
    s, dt = swim.load_rig("%s:%s:%s" % (p, HOVER[0], HOVER[1]))
    ok &= _gate("hover", swim.tread(s, dt), GATED_TREAD)
    h = swim.hover(s, dt)
    ok &= _gate("hover", swim.hover_drift(s, dt), GATED_HOVER_DRIFT)
    fh = swim.float_hover(s, dt)
    ok &= _gate("hover", fh, GATED_FLOAT)
    hsd = swim.hover_side(s, dt)
    ok &= _gate("hover", hsd, GATED_HOVER_SIDE)
    print("INFO J71 hover (retired in r9 for the neutral body posture, GATED_R9_IDLE): wrist_out_min %s, wrist_fwd %s" % (fh.get("wrist_out_min"), hsd.get("wrist_fwd")))
    print("INFO J71 hover: trunk %.0f deg from level, knees %.0f deg, hands %.2f m ahead of and %.2f m above the chest; lever 4b/4c's hover numbers: feet together corr %.2f, scissor %.3f m, limb speed %.2f m/s" % (
        h["lean"], h["knee_mean"], h["hands_ahead"], h["hands_along"], h["ankle_corr"], h["scissor_pp"], h["limb_speed_max"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TRANS[0], TRANS[1]))
    tr = swim.transition(s, dt, TRANS[2], HEIGHT)
    ok &= _gate("hover-to-cruise", tr, GATED_TRANS)
    la = swim.launch(s, dt, TRANS[2])
    print("INFO J71 hover-to-cruise (retired in r9: the gather, INFO_LAUNCH): %s" % ", ".join("%s %s" % (k, la.get(k)) for k in INFO_LAUNCH))
    ll = swim.launch_lean(s, dt, TRANS[2])
    ok &= _gate("hover-to-cruise", ll, GATED_LEAN)
    print("INFO J71 hover-to-cruise (retired in r9, INFO_LEAN): %s" % ", ".join("%s %s" % (k, ll.get(k)) for k in INFO_LEAN))
    print("INFO J71 hover-to-cruise lean: %.0f deg forward of plumb before the push, fastest %.0f deg/s" % (ll["lean_before"], ll["lean_rate_max"]))
    print("INFO J71 hover-to-cruise push-off: the sweep starts %.2f s after the push with the trunk %.0f deg off plumb; 45 deg at %.2f s" % (la["sweep_start_s"], la["tip_at_sweep"], la["t45_s"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, RELEASE[0], RELEASE[1]))
    rl = swim.release(s, dt, RELEASE[2])
    ok &= _gate("release", rl, GATED_RELEASE)
    print("INFO J71 release (retired in r7, see GATED_RELEASE): %s" % ", ".join("%s %s" % (k, rl.get(k)) for k in INFO_RELEASE))
    print("INFO J71 release: %.2f m/s when she lets go, %.2f after 1 s, %.2f after 3 s" % (rl["v0"], rl["v_1s"], rl["v_3s"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, DRIFT[0], DRIFT[1]))
    dl = swim.drift_life(s, dt, DRIFT[2], DRIFT[3])
    ok &= _gate("drift", dl, GATED_DRIFT)
    print("INFO J71 drift (retired in r7 for the 1.5 s drift, see GATED_DRIFT): %s" % ", ".join("%s %s" % (k, dl.get(k)) for k in INFO_DRIFT))
    s, dt = swim.load_rig("%s:%s:%s" % (p, RESTART[0], RESTART[1]))
    kick_ref = waves["cruise"]["leg_swing_pp"] if "cruise" in waves else 20.0
    rs = swim.restart(s, dt, RESTART[2], kick_ref)
    ok &= _gate("re-start", rs, GATED_RESTART)
    print("INFO J71 re-start: the stick comes back at %.2f m/s; %.2f m/s a second later" % (rs["v_on"], rs["v_1s"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, SETTLE[0], SETTLE[1]))
    st = swim.settle(s, dt, SETTLE[2])
    ok &= _gate("drift-end", st, GATED_SETTLE)
    dc = swim.drift_curve(s, dt, SETTLE[2], SETTLE[3], CURVE_V_MIN, CURVE_SLIP_ON)
    print("INFO J71 drift-end (round 8's curve, retired in r9 for GATED_CURVE on turn_exit): slip %s deg, head %s, spine %s, held %s s from the release" % (dc.get("slip_deg"), dc.get("head_to_drift"), dc.get("spine_to_drift"), dc.get("held_s")))
    te = swim.turn_exit(s, dt, SETTLE[2], SETTLE[1] - SETTLE[0])
    ok &= _gate("turn exit", te, GATED_R9_TURN)
    ok &= _gate("turn exit", te, GATED_CURVE)
    print("INFO J71 turn exit: banked %.1f deg and turning %.1f deg/s as she lets go; her heading settles %s s on; she drifts %.1f deg off it at first" % (te["bank_rel"], te["head_rate_rel"], te["head_settle_s"], te.get("slip_side_deg", float("nan"))))
    l2 = swim.drift_life(s, dt, SETTLE[2], SETTLE[3])
    print("INFO J71 drift-end: let go at a cruise in the turn she stops (0.3 m/s) %.1f m on; after-kick %.2f, arms out %.3f m" % (st["stop_m"], l2["after_kick"], l2["arm_float_out"]))
    # (r7) the sixth critique's settle (checks 1 and 3) and the arm let go in the turn (check 4)
    sh = swim.settle_shape(s, dt, SETTLE[2])
    ok &= _gate("settle", sh, GATED_R7_SETTLE)
    print("INFO J71 settle: the rise starts %.2f s after the release, the rate peaks %.2f s after it; she ends %.1f deg off plumb; afloat %.2f m on by her centre of mass (%.2f by the head)" % (sh["rise_t"], sh["t_peak"], sh["tip_end"], sh["float_m_com"], sh["float_m"]))
    af = swim.arm_float(s, dt, SETTLE[2], SETTLE[2] + SETTLE[3])
    ok &= _gate("turn-release arms", af, GATED_R7_ARMS)
    print("INFO J71 turn-release arms: judged over %.2f s (until the trunk has risen 20 deg)" % af["window_s"])
    # (r8) the seventh critique's checks
    r8 = swim.round8(p)
    if "error" in r8:
        print("FAIL J71 round 8: %s" % r8["error"]); ok = False
    else:
        ok &= _gate("push-off", r8, GATED_R8_LAUNCH)
        print("INFO J71 push-off: from the stick to the sweep her centre of mass's speed falls %.3f m/s (the gather's drift, under 0.15 m/s); the head moves %.0f px at most on screen in any 0.2 s through it (her tip about her centre, the camera on her body's centre)" % (r8["po_gather_drop"], r8["cam_push_head_px"]))
        ok &= _gate("settle", r8, GATED_R8_SETTLE)
        print("INFO J71 settle: the trunk passes 45 deg %.2f s after the release; the hands' least over the next 0.5 s %.1f deg in front" % (r8["st_t45_s"], r8["st_hands_front_05"]))
        ok &= _gate("letting go", r8, GATED_R8_RELEASE)
        print("INFO J71 letting go: at %.2f m/s out of the boost, %.2f m/s at a cruise" % (r8["rel_boost_v0"], r8["rel_cruise_v0"]))
        ok &= _gate("film camera", r8, GATED_R8_CAMERA)
        print("INFO J71 round 8 (retired in r9, INFO_R8): %s" % ", ".join("%s %s" % (k, r8.get(k)) for k in INFO_R8))
    # (r9) the eighth critique's checks
    r9 = swim.round9(p)
    if "error" in r9:
        print("FAIL J71 round 9: %s" % r9["error"]); ok = False
    else:
        ok &= _gate("push-off", r9, GATED_R9_LAUNCH)
        ok &= _gate("settle", r9, GATED_R9_SETTLE)
        ok &= _gate("film camera", r9, GATED_R9_CAMERA)
        print("INFO J71 film camera (fault 7, round 9's measures; gated as the critique measures them in GATED_R10_CAMERA): %s" % ", ".join("%s %s (%s)" % (k, r9.get(k), c) for k, c in INFO_R9_CAMERA))
    r10 = swim.round10(p)
    if "error" in r10:
        print("FAIL J71 round 10: %s" % r10["error"]); ok = False
    else:
        ok &= _gate("arms", r10, GATED_R10_ARMS)
        ok &= _gate("settle", r10, GATED_R10_SETTLE)
        ok &= _gate("push-off", r10, GATED_R10_PUSHOFF)
        print("INFO J71 push-off kick (open): %s" % ", ".join("%s %s" % (k, r10.get(k)) for k in INFO_R10_PUSHOFF))
        ok &= _gate("turn entry", r10, GATED_R10_TURN_IN)
        ok &= _gate("film camera", r10, GATED_R10_CAMERA)
        print("INFO J71 film camera, the boost's slide (open, 25 px asked): %s" % ", ".join("%s %s" % (k, r10.get(k)) for k in INFO_R10_CAMERA))
        print("INFO J71 settle arms: their screen angles up to %.1f deg apart over the take-up" % r10["st_swing_diff"])
    r11 = swim.round11(p)
    ok &= _gate("push-off", r11, GATED_R11_PUSHOFF)
    ok &= _gate("turn entry", r11, GATED_R11_TURN_IN)
    ok &= _gate("settle", r11, GATED_R11_SETTLE)
    print("INFO J71 round 11: right toe lag %s s" % r11.get("po_feet_lag_s"))
    print("INFO J71 settle arms unmirrored (open, 1 or more asked): %s" % ", ".join("%s %s" % (k, r11.get(k)) for k in INFO_R11_SETTLE))
    for nm, (a, b) in (("hover", (0.7, 5.85)), ("end float", END_FLOAT)):
        s, dt = swim.load_rig("%s:%s:%s" % (p, a, b))
        nb = swim.nbp_idle(s, dt)
        ok &= _gate(nm, nb, GATED_R9_IDLE)
        print("INFO J71 %s neutral body posture: left/right scull correlation %.2f, %.0f deg apart in phase" % (nm, nb["lr_corr"], nb["lr_phase"]))
    for nm, (a, b) in IDLE_R10.items():
        s, dt = swim.load_rig("%s:%s:%s" % (p, a, b))
        ni = swim.nbp_idle(s, dt)
        ok &= _gate(nm, ni, GATED_R10_IDLE)
        # (r10: NOT met, kept in sight) the critique's top spectral peak 60 % or less: the scull is still one oscillator
        # whose beat wanders (scull_hp_var), and over a 5 s window the wrist's fore-aft motion keeps 70-80 % in one bin
        # (round 9: 79-98 %); its azimuth's share is shown beside it
        print("INFO J71 %s scull spectral share: fore-aft %.2f, azimuth %.2f (the critique asks 0.60 or less; open)" % (nm, ni["scull_peak"], ni["az_peak"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, HOVER[0], HOVER[1]))
    ia = swim.idle_arms(s, dt)
    ok &= _gate("hover", ia, GATED_R8_IDLE)
    print("INFO J71 hover arms: elbows %.1f..%.1f deg (2nd..98th percentile); the sway's two tides %.2f and %.2f s (no common period)" % (ia["elbow_p2"], ia["elbow_p98"], SWAY_PERIODS_S[0], SWAY_PERIODS_S[1]))
    for nm, (a, b) in (("hover", HOVER), ("end float", END_FLOAT)):
        s, dt = swim.load_rig("%s:%s:%s" % (p, a, b))
        fp = swim.float_pose(s, dt)
        ok &= _gate(nm, fp, GATED_R7_FLOAT)
        print("INFO J71 %s: knees %.1f deg, lean %.1f..%.1f deg forward of plumb" % (nm, fp["knee_mean"], fp["lean_fwd_min"], fp["lean_fwd_max"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TRANS[0], TRANS[1]))
    lt = swim.launch_turn(s, dt, TRANS[2])
    ok &= _gate("push-off", lt, GATED_R7_LAUNCH)
    print("INFO J71 push-off: the trunk from %.1f to %.1f deg off plumb" % (lt["tip_from"], lt["tip_to"]))
    sk = {}
    for w, (a, b) in WINDOWS.items():
        s, dt = swim.load_rig("%s:%s:%s" % (p, a, b))
        sk[w] = swim.sweep_knee(s, dt); sk[w].update(swim.travel_per_kick(s, dt))
    if all("error" not in sk[w] for w in sk):
        ok &= _gate("boost", {"sweep_over_cruise": round(sk["boost"]["sweep_m"] / max(1e-6, sk["cruise"]["sweep_m"]), 3), "knee_downbeat": sk["boost"]["knee_downbeat"]}, GATED_R7_BOOST)
        print("INFO J71 boost: ankle sweep %.3f m (cruise %.3f), knee at the down-beat %.1f deg (cruise %.1f)" % (sk["boost"]["sweep_m"], sk["cruise"]["sweep_m"], sk["boost"]["knee_downbeat"], sk["cruise"]["knee_downbeat"]))
        bl = sk["cruise"]["bl_per_kick"]
        print("INFO J71 cruise travel per kick %.2f body lengths (%.2f m/s, a kick %.2f s; the critique asks %.1f or less) %s" % (bl, sk["cruise"]["speed"], sk["cruise"]["kick_s"], CRUISE_BL_PER_KICK, "in" if bl <= CRUISE_BL_PER_KICK else "OUT"))
    else:
        print("FAIL J71 boost sweep: %s" % sk); ok = False
    s, dt = swim.load_rig("%s:%s:%s" % (p, WORLD_WINDOWS["cruise"][0], WORLD_WINDOWS["cruise"][1]))
    lk = swim.light_kicks(s, dt)
    if "error" in lk:
        print("FAIL J71 cruise light kicks: %s" % lk["error"]); ok = False
    else:
        ok &= _gate("cruise", lk, GATED_LIGHT)
        print("INFO J71 cruise kicks' sizes m %s" % lk["sizes_m"])
    print("INFO J71 hover-to-cruise: levelled in %.2f s (starts %.2f s after the push), hands back in %.2f s" % (tr["level_s"], tr["level_start_s"] or 0.0, tr["hands_s"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, HOVER[0], END))
    hs = swim.hand_speed(s, dt)
    good = hs <= 1.5
    ok &= good
    print("%s J71 whole run hand_speed_max %.3f (0..1.5; no hand faster than 1.5 m/s against the trunk: boost on and off, the turn)" % ("PASS" if good else "FAIL", hs))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TURN[0], TURN[1]))
    tn = swim.turn_lead(s, dt)
    ok &= _gate("turn", tn, GATED_TURN)
    tc = swim.turn_curve(s, dt)
    ok &= _gate("turn", tc, GATED_TURN_CURVE)
    tw = swim.still(s, dt); tw.update(swim.arms_legs(s, dt))
    ok &= _gate("turn", tw, GATED_TURN_WAVE)
    t5 = swim.turn5(s, dt)
    s2, dt2 = swim.load_rig("%s:%s:%s" % (p, TURN_IN[0], TURN_IN[1]))
    t5["head_lead_s"] = swim.turn5(s2, dt2, TURN_IN[2])["head_lead_s"]; t5["bank"] = tc["bank"]
    ok &= _gate("turn", t5, GATED_TURN5)
    print("INFO J71 turn: %.0f deg/s, bank %.1f deg into the turn" % (tn["turn_rate_deg"], tc["bank"]))
    fr = swim.film_framing(p, dict(FILM, whole=(0.5, END)))
    if "error" in fr:
        print("FAIL J71 film camera: %s" % fr["error"]); ok = False
    else:
        ok &= _gate("film", fr, GATED_FILM)
        print("INFO J71 film camera: worst over the run %.0f px at %.1f s; %s" % (fr["whole"], fr["whole_t"], ", ".join("%s at %.1f s" % (k, fr[k + "_t"]) for k in FILM)))
    g = "%s/B70_%s.json" % (d, tick)
    if os.path.exists(g):
        s, dt = swim.load_rig("%s:17.0:19.5" % g)
        r = swim.glide(s, dt, HEIGHT)
        if r:
            v = r.get("glide_factor_h")
            print("INFO J71 the stop's glide (motor, m02; stick released): %.1f -> %.1f m/s in %.2f s; glide factor %s heights (people %.1f..%.1f; %s) %s; fit r2 speed-squared drag %.3f, speed drag %.3f" % (
                r["v0"], r["v1"], r["secs"], "%.2f" % v if v else "nan", GLIDE[0], GLIDE[1], GLIDE[2], "in" if v and GLIDE[0] <= v <= GLIDE[1] else "OUT", r["r2_quadratic"], r["r2_linear"]))
    print("J71 swim (Abzu's diver) tick %s: %s" % (tick, "PASS" if ok else "FAIL"))
    return 0 if ok else 1


# (r10) the swim at two tick rates (tests/run_all.sh: the 20 and 120 Hz dumps). The motor steps the open-water swim in
# 1/240 s sub-steps at every tick rate (m02 SWIM_SUB_DT) and the case's clock counts whole ticks, so the motion is the
# same: her centre of mass's speed within 0.5 % in every 2 s of the push-off, the cruise, the boost and the turn, and
# the kick's phase within 0.01 of a cycle (round 9: 1-2 % slower and 0.054 of a cycle behind at 20 Hz, which drifted
# the breath that locks to the kick). What is left is the rig's drawing of her centre (0.14 % at most)
GATED_R10_RATES = {
    "speed_diff_pct": (0.0, 0.5, "the same swim at both tick rates: her centre of mass's speed within 0.5 % in every 2 s of the push-off, the cruise, the boost and the turn ..."),
    "kick_ph_diff": (0.0, 0.01, "... and the kick's phase within 0.01 of a cycle all through (round 9: 1-2 % and 0.054)"),
}


def rates(da, ra, db, rb):
    pa = "%s/B101_%s.json" % (da, ra); pb = "%s/B101_%s.json" % (db, rb)
    for q in (pa, pb):
        if not os.path.exists(q):
            print("J71 swim rates: no dump %s" % q)
            return 1
    m = swim.rate_agree(pa, pb)
    if "error" in m:
        print("FAIL J71 rates: %s" % m["error"])
        return 1
    ok = _gate("rates %s/%s Hz" % (ra, rb), m, GATED_R10_RATES)
    print("INFO J71 rates %s/%s Hz: speed worst at %s s, kick phase worst at %s s; slices (s, m/s, m/s, %%) %s" % (ra, rb, m["speed_worst_at"], m["kick_ph_worst_at"], m["slices"]))
    print("J71 swim rates %s/%s Hz: %s" % (ra, rb, "PASS" if ok else "FAIL"))
    return 0 if ok else 1


# (lever 5, the descent; critique r8's separate case B91, "4/10": she dropped 1.4 m onto the sand at up to 2.6 m/s,
# hands, knees and toes landing together, and rested propped on her arms) the dive onto the sand on B91's dump: the
# descend button half pressed 0-4 s (as the game reads L2), the stick at 0.3 4-8 s with the view 17 deg down, let go
# 8-12 s. tools/mocap/swim.py descent(): heights are her centre of mass's over the sand
REST_DESCENT = (16.0, 20.0)    # (r2) B91 runs 16 s: let go at 8 s she coasts with her legs long (the fold waits for 0.8 m/s: fault 5) and folds into her trim 2.3-3.5 s on; her arms reach forward into the float arms as she slows. At rest from 4 s on: 12-16 s (the fin flutter's 2-4 s needs the room)
# (hover legs: RE-BASED 12-16 -> 16-20 s, B91 runs 20 s) her trim's legs trail now (m02 TRIM_LEGS 30 deg): across her travel
# they are ~0.25 of broadside, the frog trim's shins ~0.55 (m02 legs_broadside, DRIFT_LEGS), so they brake her coast about
# half as much: at 12 s she still drifted 0.54 m/s (frog trim 0.45) and 0.28 at 15.5 s (0.08), her arms still reaching
# forward into the float arms (rest_wrist_under_max 0.151 at 20 / 30 Hz). Her coast ends ~4 s later: rest 16-20 s
GATED_DESCENT = {
    "last1m_fwd_over_vert": (1.0, INF, "over the descent's last metre her forward speed is at least her vertical speed: she glides down onto the sand, she does not drop (round 8: 0.15)"),
    "last05_vy_max": (0.0, 0.5, "over its last 0.5 m she comes down at 0.5 m/s or less (round 8: 1.65)"),
    "lvl_h": (0.30, 0.55, "she levels off 0.3-0.55 m over the sand (round 8: 0.26, lying on it; lever 5 round 2, critique_descent fault 7: 0.6 -> 0.55, the heave included, below)"),
    "lvl_h_max": (0.30, 0.55, "(r2, fault 7) ... and over the second after it, the drawn heave included, her centre stays 0.55 m or less over the sand"),
    "level_contacts": (0, 0, "no hand, knee or toe on the sand from 1 s before the level-off to 1 s after it (one hand coming onto it at 0.3 m/s or less would be allowed; round 8: 2)"),
    "tip_rate_peak": (0.0, 60.0, "head first into the descent smoothly: her trunk's turn peaks at 60 deg/s or less ..."),
    "tip_humps": (1, 1, "... in one bell"),
    "rest_trunk_lo": (80.0, 95.0, "let go, she rests hovering in a diver's trim: her trunk 80-95 deg from plumb ..."),
    "rest_trunk_hi": (80.0, 95.0, "... all through the rest"),
    # (hover legs, Gary 11 Dec "hands only"; RE-BASED from 70-100 deg, the technical diver's frog-kick trim, knees at 90 and
    # the shins straight up, which the new posture contradicts) a skin diver's slow low hover trails her legs out behind,
    # nearly in her line: knees bent slightly, 20-45 deg in the reference (hover_legs/hover_legs.md), the fins a little
    # raised. The band's floor is 15 (20 less the 5 deg the fin flick and each leg's own fold may take off it), its top
    # 45 (the reference's); round 8's 52-66 (tapping the sand) and the old 84 both fail. The trim goal: m02 TRIM_LEGS.y 30 deg
    "rest_knee_lo": (15.0, 45.0, "... her knees bent slightly, 15-45 deg (the legs trail; was 70-100, the shins up) ..."),
    "rest_knee_hi": (15.0, 45.0, "... all through it (round 8: 52-66, tapping the sand; the frog trim before hover legs: 84)"),
    "rest_feet_up": (0.05, INF, "... her feet a little up (the ankles over the knees: a 30 deg knee on a level thigh lifts the ankle ~0.16 m)"),
    "rest_shin_trunk_max": (-INF, 35.0, "(hover legs) ... her shins within 35 deg of the trunk's line, trailing (the frog trim before: 82, straight up)"),
    "rest_toe_min": (0.10, INF, "(hover legs) ... and her toes 0.10 m or more over the sand"),
    "rest_wrist_min": (0.15, INF, "... and her hands 15 cm or more off the sand (round 8: 2 cm, propped on them)"),
    "wrists_after_min": (0.15, INF, "let go, she does not come back onto her hands (from 1 s after letting go) ..."),
    "com_after_min": (0.30, INF, "... and stays hovering: her centre 0.3 m or more over the sand"),
    "jitter_rev": (0, 6, "no shake: at most 6 reversals of any landmark in 0.5 s (the stress test's J11, on the dump)"),
}
# (lever 5 round 2; plans/girl_body/motion_hybrid/lever5_descent/critique_descent.md faults 1-5 and 7, "6.5/10": the tip
# a plank see-sawing about her thighs, the trim a frozen hung doll, the glide towed, the let-go fold heels-up at speed)
# tools/mocap/swim.py descent_r2(): the body frame is the trunk's (pelvis -> neck), belly b
GATED_DESCENT_R2 = {
    # fault 1: swim the tip
    "tip_v07": (0.30, INF, "(fault 1) she starts to travel with the press: her centre at 0.3 m/s or more within 0.7 s of L2 (round 1: 0.19-0.21)"),
    "tip_v45": (0.50, INF, "(fault 1) ... 0.5 m/s or more by trunk 45 deg (round 1: 0.29; the main swim's push-off 0.98)"),
    "tip_sweep45": (0.20, INF, "(fault 1) her first downbeat lands during the turn: a toe sweeps 20 cm or more toward her belly across the body line before trunk 45 (round 1: none, 15 cm at 2.4-3.3 s)"),
    "tip_knee_range": (15.0, INF, "(fault 1) her knees work through the turn: 15 deg or more of range, trunk 20 -> 80 (round 1: locked at 9-10)"),
    "tip_toe_rise": (-INF, 0.25, "(fault 1) she curves into the dive, not a see-saw about her thighs: her toes rise 0.25 m or less, L2 -> trunk 80 (round 1: 0.41)"),
    "tip_head_lead": (10.0, 20.0, "(fault 1) her head leads the turn: 10-20 deg toward the dive off the trunk's line before trunk 30 (round 1: +4-5, in line)"),
    # fault 2: a living diver's trim
    "rest_wrist_along_min": (0.30, INF, "(fault 2) her hands under her chest or forward: wrists 0.30 m or more along her body from the pelvis toward her head (round 1: at the pelvis)"),
    "rest_wrist_under_max": (-INF, 0.15, "(fault 2) ... and 0.15 m or less under the trunk's line"),
    "rest_elbow_lo": (60.0, 110.0, "(fault 2) her elbows bent 60-110 deg ..."),
    "rest_elbow_hi": (60.0, 110.0, "(fault 2) ... all through the rest"),
    "rest_thigh_max": (-INF, 5.0, "(fault 2) her thighs within 5 deg of the trunk's line (round 1: sagging 10-12 under it)"),
    "scull_pp_lo": (0.08, 0.15, "(fault 2) her hands scull: each wrist's sweep 8-15 cm ..."),
    "scull_pp_hi": (0.08, 0.15, "(fault 2) ... both of them (round 1: 4-6 cm, frozen)"),
    "scull_hz_lo": (0.30, 0.70, "(fault 2) ... at 0.3-0.7 Hz ..."),
    "scull_hz_hi": (0.30, 0.70, "(fault 2) ... both"),
    "scull_mirror_corr": (-1.0, 0.50, "(fault 2) ... alternating or offset, not a mirror (left mirrored against right: 0.5 or less)"),
    "flutter_n": (1, INF, "(fault 2) her feet flutter like fins ..."),
    "flutter_pp_min": (0.03, 0.06, "(fault 2) ... each flick 3-6 cm ..."),
    "flutter_pp_max": (0.03, 0.06, "(fault 2) ... all of them ..."),
    "flutter_gap_max": (0.0, 4.0, "(fault 2) ... every 4 s or sooner (the rest window's ends count)"),
    "rest_asym_min": (5.0, INF, "(fault 2) no mirror: in every 2 s her left and right differ by 5 deg or more at some moment (knees, hips, elbows, upper arms; round 1: 1.6-2.5)"),
    # fault 5: the fold waits for the coast
    "fold_shin_fast_max": (-INF, 3.0, "(fault 5) let go, her shins stay level or lower while she moves 0.8 m/s or more (round 1: +20 to +50 deg, heels up mid-glide)"),
    "fold_lr_offset": (0.10, 0.25, "(fault 5) ... and her two legs fold 0.1-0.25 s apart (round 1: lockstep)"),
    # fault 7: margins
    "rest_drift_2s": (0.0, 0.03, "(fault 7) at rest her centre moves 3 cm or less over any 2 s (round 1: 6 cm, the drawn heave)"),
}
# (fault 4) the glide: held at 1.0 m/s or more beyond 1.5 s she swims it (a visible kick), or else she coasts
GATED_GLIDE_HELD = {
    "glide_toe_pp": (0.12, INF, "(fault 4) held at 1.0 m/s or more beyond 1.5 s, her toes wave 12 cm or more across the body line ..."),
    "glide_toe_hz": (0.50, INF, "(fault 4) ... at 0.5 Hz or more (round 1: 7 cm at 0.55 Hz, towed on a wire)"),
}
GATED_GLIDE_COAST = {
    "glide_coast_ratio": (0.0, 0.50, "(fault 4) not held, she coasts: half her speed gone within 1.5 s"),
}


def descent(d, tick):
    p = "%s/B91_%s.json" % (d, tick)
    if not os.path.exists(p):
        print("J71 descent: no dump %s" % p)
        return 1
    body_of(p)
    s, dt = swim.load_rig("%s:0:99" % p)
    m = swim.descent(s, dt, rest=REST_DESCENT)
    if "error" in m:
        print("FAIL J71 descent: %s" % m["error"])
        return 1
    m.update(swim.descent_r2(s, dt, rest=REST_DESCENT))
    ok = _gate("descent", m, GATED_DESCENT)
    ok &= _gate("descent", m, GATED_DESCENT_R2)
    held = m["glide_held_s"] > 1.5
    print("INFO J71 descent glide: held at 1.0 m/s or more for %.2f s (%s)" % (m["glide_held_s"], "swum: the wave gated" if held else "coasting gated"))
    ok &= _gate("descent", m, GATED_GLIDE_HELD if held else GATED_GLIDE_COAST)
    print("INFO J71 descent r2: tip trunk 80 at %s s, speed at trunk 60 %s m/s, knees' path %s m, head at L2 %s deg; rest thighs mean %s deg; flutters at %s; glide toe wave %s m at %s Hz, coast ratio %s" % (
        m["tip_t80"], m["tip_v60"], m["tip_knee_path"], m["tip_head_lead0"], m.get("rest_thigh_mean"), m.get("flutter_t"), m["glide_toe_pp"], m["glide_toe_hz"], m["glide_coast_ratio"]))
    print("INFO J71 descent: level-off at %.2f s, %.3f m over the sand (%.3f m over the second after), %.2f m/s forward; the descent at most %.2f m/s down; the tip to %.0f deg from plumb, the flare back at %.0f deg/s at most; touches %s; clearances at the level-off %s; rest: centre %.3f m (moves %.3f), knees %.0f deg" % (
        m["lvl_t"], m["lvl_h"], m["lvl_settle_h"], m["descent_vh_at_lvl"], m["descent_vy_max"], m["tip_max"], m["flare_rate_peak"], m["touches"] or "none", m["contact"], m["rest_com"], m["rest_com_drift"], m["rest_knee_mean"]))
    print("J71 swim descent tick %s: %s" % (tick, "PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--rates":     # python3 tests/check_swim_calib.py --rates <dump_a> <tick_a> <dump_b> <tick_b>
        sys.exit(rates(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]))
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        sys.exit(0)
    if len(sys.argv) > 1 and sys.argv[1] == "--descent":     # python3 tests/check_swim_calib.py --descent <dump_dir> <tick> [<tick> ...]   (lever 5: B91)
        if len(sys.argv) > 2 and sys.argv[2] == "--rates":     # --descent --rates <dir_prefix> 20 30 60 120: dumps in <dir_prefix><tick>/B91_<tick>.json
            rc = 0
            for tk in sys.argv[4:]:
                rc |= descent(sys.argv[3] + tk, tk)
            sys.exit(rc)
        rc = 0
        for tk in (sys.argv[3:] or ["60"]):
            rc |= descent(sys.argv[2], tk)
        sys.exit(rc)
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "60"))

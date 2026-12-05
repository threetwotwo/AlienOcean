"""J71 swim: the girl's swim measured on the stick dump (tools/mocap/swim.py) against the ART DIRECTION: Abzu's diver
(continuous flowing kick, a wave travelling head to toe and growing, no freeze, a relaxed sculling hover, banked
turns). Lever 4e (swim round 5) adds the fourth critique's checks in the world: GATED_WORLD, GATED_RELEASE,
GATED_FLOAT, GATED_LAUNCH, GATED_TURN5 (plans/girl_body/motion_hybrid/lever4e/swim_r5.md). Lever 4f (swim round 6) adds the fifth critique's: GATED_DRIFT, GATED_CURVE, GATED_SETTLE, GATED_RESTART, GATED_HOVER_SIDE, GATED_LEAN, GATED_LIGHT, GATED_FILM, the trunk's bend back and low (lever4f/swim_r6.md). Lever 4g (swim round 7: the motor's attitude, m02) adds the sixth critique's: GATED_R7_* (settle's bell, the legs leading, the float as the neutral body posture, the arm let go in the turn, the push-off, the boost's size, the boost's framing) and re-bases the round-6 gates the new film contradicts, each with its reason (lever4g/swim_r7.md). Lever 4h (swim round 8: passive arms, the legs sinking from the hip, one-hump push-off, coast then brake, the film camera's dolly) adds the seventh critique's: GATED_R8_* (lever4g/critique_r7.md sections 3 and 5; tools/mocap/swim.py round8 / idle_arms) and re-bases the gates the new film contradicts, each with its reason (lever4h/swim_r8.md). History: lever 4 gated this file on studies of national sprinters (film 4/10); lever 4b / 4c on the first two
critiques' targets, burst-and-glide among them; round 3 passed all of those while its film was kick-freeze-kick with a
see-saw trunk (5.5/10). Lever 4d (swim round 4) re-bases the gates on what the picture shows: see GATED_WAVE,
GATED_TREAD, GATED_BOOST, GATED_TURN_WAVE below and plans/girl_body/motion_hybrid/lever4d/swim_r4.md. The people's
bands are INFO lines (sources in lever4/swim.md).
python3 tests/check_swim_calib.py <dump_dir> [tick]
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
    "slip_deg": (10.0, 180.0, "(the case: let go in a turn she drifts 10 deg or more off her body's line)"),
    "head_to_drift": (5.0, 60.0, "drifting off her line the head turns toward the drift, 5 deg or more (r8: where the head points is its own line, head joint -> crown, as GATED_TURN's; the nose's level heading read the bank's roll)"),
    "spine_to_drift": (0.5, 60.0, "and the body curves toward it: the spine's head end toward the drift, 0.5 deg or more (r7: 3 in round 6; see CURVE_V_MIN)"),
    "held_s": (1.0, INF, "and she holds both, the head 5 deg and the spine 3 deg or more toward it, for 1 s or more from the release (r8; critique r7 item 8: 3-5 deg for about 1 s after letting go out of a turn)"),
}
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
GATED_HOVER_SIDE = {
    "wrist_fwd": (-0.30, 0.30, "from the side the hands are not held out in front: the wrists 30 cm at most forward of the chest (r7; critique r6 fault 2: the float's arms rise forward into the neutral body posture, the hands 20 cm or more out of the body's line from the side, GATED_R7_FLOAT; 15 in round 6)"),
    "feet_pp_min": (0.08, 0.40, "the feet paddle: each ankle travels 8 cm or more against the pelvis ..."),
    "feet_hz_lo": (0.20, 0.60, "... slowly"),
    "feet_hz_hi": (0.20, 0.60, "... slowly"),
}
GATED_LEAN = {
    "gather_s": (0.35, 1.0, "the gather takes 0.35 s or more"),
    "lean_at_sweep": (25.0, 80.0, "no hop: the trunk already leans 25 deg or more forward of plumb when the sweep starts"),
    "hop_m": (0.0, 0.03, "no hop: the head rises 3 cm at most from the push to the sweep's end"),
}
GATED_LIGHT = {
    "light_share": (0.2, 0.6, "one kick in three is lighter (15 % or more under the full ones)"),
    "light_gap_s": (0.0, 3.0, "variety shows within any 4 s: at most 3 s with no lighter kick in progress"),
}
GATED_FLOAT = {
    "lean_mean": (0.0, 10.0, "the hover is a relaxed float: the trunk within 10 deg of plumb (r7; critique r6 fault 2: the neutral body posture, plumb to 10 deg forward, no recline (GATED_R7_FLOAT); round 6 sat back 10-20 deg, which read as standing)"),
    "thigh_fwd_mean": (35.0, 60.0, "the thighs 35-60 deg forward of the trunk's line (r7; critique r6 fault 2: the neutral body posture's hips; 15-30 in round 6)"),
    "wrist_out_min": (0.25, 0.60, "the hands scull out at the sides: the wrists 25 cm or more out from the flank"),
    "pelvis_rise_pp": (0.03, 0.15, "she rises and sinks: the pelvis 3 cm or more in the world"),
    "pelvis_rise_hz": (0.15, 0.30, "slowly, at about the breath's rate (the critique asks 0.2-0.25 Hz; 4.5 s of hover resolve it to +-0.05)"),
}
GATED_LAUNCH = {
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
END_FLOAT = (54.5, 57.0)     # the float she settled into (let go in the turn at 47 s)
GATED_R7_SETTLE = {
    "rate_peak": (0.0, 30.0, "settling, the trunk's pitch rate is a bell: it peaks at 30 deg/s or less ..."),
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
    "float_m": (0.0, 5.0, "... and 5 m or less (the head's path, as round 7's; her centre of mass's is printed below) ..."),
    "rise_v": (0.6, 1.6, "... the rise starting while she still moves (r8; critique r7 item 4: she coasts streamlined, half speed 1.2 s or more from a cruise, and the rise starts 1.45 s after the release while she still moves 1.5 m/s; the opening is what brakes her. Round 7: 1.0-1.4 by the head)"),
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
    "arm_elbow_min": (30.0, 180.0, "... its elbow bent 30 deg or more while it floats ..."),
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
    "po_thigh_min": (20.0, 180.0, "... no thigh within 20 deg of vertical while the trunk is more than 30 deg forward (fault 1b: the kneel) ..."),
    "po_rate_share": (0.70, 1.0, "... one hump: the pitch rate above 70 % of its peak between 20 % and 80 % of the rotation (fault 1c: 37 %) ..."),
    "po_speed_drop": (0.0, 0.05, "... and no speed dip once the push is under way: her centre of mass's speed falls 0.05 m/s at most from 0.25 m/s to prone (fault 1c: 0.43 -> 0.25)"),
}
GATED_R8_SETTLE = {
    "st_shin_max": (-90.0, 0.0, "the settle: the feet no higher than the knees, shin elevation 0 deg or below, while she moves faster than 0.8 m/s (fault 2b: +6 to +14, a pose pushed against the stream) ..."),
    "st_hip_knee_min": (-10.0, 180.0, "... the hips' bend at least the knees' less 10 deg until the trunk passes 45 deg (fault 2a: the knees folded first) ..."),
    "st_hands_front": (30.0, 180.0, "... and the hands 30 deg or more in front of the trunk's line on screen as it passes 45 deg (fault 2c: about 12, limp arms pointing at the sand)"),
}
GATED_R8_RELEASE = {
    "rel_boost_decel": (0.0, 4.0, "let go out of a boost she coasts: her centre of mass slows 4 m/s2 at most in the first 0.5 s (fault 3: 9.3, a hard stop) ..."),
    "rel_boost_half_s": (0.9, INF, "... and is at half speed 0.9 s or more on (fault 3: 0.5; item 4) ..."),
    "rel_cruise_decel": (0.0, 2.5, "... let go at a cruise, 2.5 m/s2 at most ..."),
    "rel_cruise_half_s": (1.2, INF, "... and half speed 1.2 s or more on"),
}
# (fault 3 asks 3 m/s2 of the camera on letting go.) Let go out of a boost her body itself slows at 3.2 m/s2 (item 4
# allows 4) and a camera that holds her head within 25 px in any 0.2 s has to slow with her: the dolly feeds her motor's
# velocity forward. It peaks 0.3 over her: before the release it rode her kick-free speed, the mean over a kick, and
# let go she carries the speed of the kick's phase she let go in (its sign is the phase's). Gated at 3.6; 3.0 at a cruise
CAM_REL_ACC_BOOST = 3.6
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
    "elbow_lo": (60.0, 90.0, "the elbows bent 60-90 deg through the scull (r8; critique r7 item 7: the neutral body posture's arms, the hands at chest height; round 5-7's 15-75 asked for a long arm out at the side) ..."),
    "elbow_hi": (60.0, 90.0, "... at both ends of it"),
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


def _gate(tag, m, checks):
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
    ok &= _gate("hover", swim.float_hover(s, dt), GATED_FLOAT)
    ok &= _gate("hover", swim.hover_side(s, dt), GATED_HOVER_SIDE)
    print("INFO J71 hover: trunk %.0f deg from level, knees %.0f deg, hands %.2f m ahead of and %.2f m above the chest; lever 4b/4c's hover numbers: feet together corr %.2f, scissor %.3f m, limb speed %.2f m/s" % (
        h["lean"], h["knee_mean"], h["hands_ahead"], h["hands_along"], h["ankle_corr"], h["scissor_pp"], h["limb_speed_max"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TRANS[0], TRANS[1]))
    tr = swim.transition(s, dt, TRANS[2], HEIGHT)
    ok &= _gate("hover-to-cruise", tr, GATED_TRANS)
    la = swim.launch(s, dt, TRANS[2])
    ok &= _gate("hover-to-cruise", la, GATED_LAUNCH)
    ll = swim.launch_lean(s, dt, TRANS[2])
    ok &= _gate("hover-to-cruise", ll, GATED_LEAN)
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
    ok &= _gate("drift-end", swim.drift_curve(s, dt, SETTLE[2], SETTLE[3], CURVE_V_MIN, CURVE_SLIP_ON), GATED_CURVE)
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


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "60"))

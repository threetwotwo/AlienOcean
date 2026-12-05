"""J71 swim: the girl's swim measured on the stick dump (tools/mocap/swim.py) against the ART DIRECTION: Abzu's diver.
Lever 4 gated this file on published studies of national sprinters' underwater kick; an independent critique of that
swim's film scored it 4/10 against the target (a plank that see-saws, a knee that snaps, a metronome with no glide, a
sleepwalker's hover, welded hands, no lead in a turn). The project's rule is that art direction trumps realism, so the
gates are the critique's targets now; the people's bands that contradict them are INFO lines (each one's reason in
plans/girl_body/motion_hybrid/lever4b/swim_abzu.md; the studies' sources in lever4/swim.md).
python3 tests/check_swim_calib.py <dump_dir> [tick]
Dumps: test_body_stress.gd with BS_STICK_DUMP=<dump_dir>, case B101 (hover 0-6 s, cruise 6-17, boost 17-27, turn from
28); B70 too for the stop's glide line (17-19.5 s, INFO). Lengths in body heights (H = 1.38 m)."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "mocap"))
import swim

HEIGHT = 1.38
WINDOWS = {"cruise": (9.0, 17.0), "boost": (18.0, 27.0)}     # B101 (the boost's window starts once its first burst is done)
HOVER = (1.5, 6.0)
TRANS = (5.0, 11.0, 1.0)      # the window, and the push's start in it (s)
TURN = (30.0, 40.0)
INF = float("inf")
# metric -> (min, max, what the art direction asks), for both travelling windows ("*") or one
GATED = {
    "*": {
        "torso_pitch_pp": (0.0, 5.0, "the rib cage (chest to neck) pitches at most 5 deg a kick: the upper body nearly still"),
        "head_heave_h": (0.0, 0.020, "the head heaves at most 0.02 heights a kick"),
        "bend_pp": (15.0, 60.0, "the pelvis' line against the rib cage's bends 15 deg or more: the wave starts at the pelvis, no plank"),
        "knee_peak": (0.0, 35.0, "the knee peaks under 35 deg: a diver's near-straight leg, no knee snap"),
        "lag_step_min_s": (0.010, 1.0, "the wave travels down the body: pelvis, then knee, then ankle, each later"),
        "hip_rom": (20.0, 60.0, "hip-led: the thigh swings 20 deg or more against the trunk"),
        "hip_over_knee": (1.5, INF, "hip-led: the hip's range 1.5 x the knee's or more"),
        "under_chest": (0.0, 0.05, "arms held back: no hand under the chest"),
        "wrist_along": (-0.20, 0.10, "arms held back: the wrists by the hips"),
        "wrist_pp": (0.015, 0.20, "the hands are not welded to the hips: they swing 1.5 cm or more a kick"),
    },
    "cruise": {
        "kick_hz": (0.45, 0.80, "the cruise kicks at most 0.8 times a second"),
        "stream_share_min": (0.35, 1.0, "in every cycle the legs lie within 5 deg of the body's line 35 % of the time or more"),
        "wrist_lag_cycle": (0.10, 0.20, "the wrists' swing trails the pelvis' by 0.1-0.2 of a cycle"),
        "cycle_cv": (0.02, 0.35, "no metronome: the cycles differ (2 % or more)"),
    },
    "boost": {
        "kicks_min": (1, 3, "a boost is one to three kicks ..."),
        "kicks_max": (1, 3, "a boost is one to three kicks ..."),
        "glide_s_min": (1.0, 6.0, "... then at least 1 s of glide, the legs on the line"),
        "burst_gain": (0.20, 3.0, "the speed rises on the burst (the motor carries the kick): m/s"),
        "glide_loss": (0.10, 2.5, "and coasts down through the glide: m/s"),
        "speed_peak_after_kick_s": (-0.40, 0.45, "the speed peaks with the burst's last down-kick"),
    },
}
GATED_TURN = {
    "lead_body": (10.0, 60.0, "in a turn the head's yaw leads the body's heading by 10 deg or more"),
    "lead_travel": (10.0, 70.0, "and leads her travel's heading by 10 deg or more"),
    "curve_m": (0.008, 0.08, "and the body curves toward the turn: the waist 0.8 cm or more outside the neck-pelvis line"),
}
GATED_TRANS = {
    "takes_s": (1.2, 3.5, "hover to cruise takes 1.2 s or more (not a rigid tip-over)"),
    "hand_speed_max": (0.0, 1.5, "no hand faster than 1.5 m/s against the trunk on the way"),
}
GATED_HOVER = {
    "sway_min": (0.03, 0.30, "the hover is not static: every hand and foot drifts 3 cm or more against the trunk"),
    "lean_pp": (2.0, 14.0, "the trunk sways (2-14 deg): gently"),
    "limb_speed_max": (0.0, 0.35, "gently: no hand or foot faster than 0.35 m/s against the trunk"),
    "ankle_corr": (0.2, 1.0, "not walking: the two feet move together, not in turn"),
    "scissor_pp": (0.0, 0.12, "not walking: the feet's scissor under 12 cm"),
}
# ---- flow, wave and line (lever 4c: the second critique's checks; plans/girl_body/motion_hybrid/lever4c/swim_r3.md)
GATED_FLOW = {
    "*": {
        "grow_min": (1.05, INF, "the heave grows down the body: head < chest < pelvis < knee < toe (the least ratio of one to the one above)"),
        "pp_chest_h": (0.015, 0.05, "the wave runs through the trunk: the chest heaves 0.015 heights or more"),
        "toe_over_chest": (6.0, INF, "and grows: the toes' heave 6 x the chest's or more"),
        "pp_head_h": (0.0, 0.020, "the head nearly still: 0.02 heights at most"),
        "lag_grow_min_s": (0.005, 1.0, "the phase lag grows at every joint down the body: head, chest, pelvis, knee, toe, each later"),
        "moving_min": (4, 99, "no dead hold: in every 0.3 s at least 4 joints move faster than 0.03 m/s against the neck"),
        "edge_acc": (0.0, 14000.0, "joint angles' velocity has no step where the legs leave or regain the line (deg/s2 at the dump's rate; a step grows with the rate)"),
        "line_break_glide": (0.0, 4.0, "gliding, ear, shoulders, hips and ankles lie on one line within 4 deg"),
        "neck_ext": (-10.0, 10.0, "the neck is not craned: the head's line within 10 deg of the trunk's"),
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
    "drift_min": (0.02, 0.08, "the hover's limbs drift: each wrist and ankle 2 cm or more in every 4 s ..."),
    "drift_max": (0.02, 0.08, "... and 8 cm at most"),
    "knee_p95": (0.0, 20.0, "a neutral float: the knees under 20 deg"),
    "pelvis_sway_min": (0.01, 0.04, "the sway shows: the pelvis moves 1-4 cm under the neck in 4 s"),
    "pelvis_sway_max": (0.01, 0.04, "the sway shows: the pelvis moves 1-4 cm under the neck in 4 s"),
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
        kb = m.get("kicks_per_burst") or [0]
        m["kicks_min"] = min(kb); m["kicks_max"] = max(kb)
        checks = dict(GATED["*"]); checks.update(GATED.get(w, {}))
        ok &= _gate(w, m, checks)
        print("INFO J71 %s: %d bursts of %s kicks, cycle %.2f s (%.2f Hz), speed %.2f m/s, on the line %.0f %% of the time, glide %.2f s; shoulder-hip line pitch %.1f deg a kick; lags from the pelvis s: %s; wrists %.2f s behind the pelvis" % (
            w, m["bursts"], sorted(set(kb)), m["cycle_s"], m["cycle_hz"], m["speed"], 100 * m["stream_share"], m["glide_s_med"], m["trunk_line_pp"], m["lag_s"], m["wrist_lag_s"]))
        fm = swim.flow(s, dt, HEIGHT)
        if "error" in fm:
            print("FAIL J71 %s flow: %s" % (w, fm["error"])); ok = False
        else:
            checks = dict(GATED_FLOW["*"]); checks.update(GATED_FLOW.get(w, {}))
            ok &= _gate(w, fm, checks)
            print("INFO J71 %s flow: heave in heights head %.4f chest %.4f pelvis %.4f knee %.4f ankle %.4f toe %.4f; lag steps s %s; joints moving at least %d; edge %.0f deg/s2; line: ear %.1f, ankles %.1f deg off the shoulder-hip line; elbows %.1f..%.1f (mean %.1f); wrists off the axis p95 %.3f heights; quickest reversal %.2f s" % (
                w, fm["pp_head_h"], fm["pp_chest_h"], fm["pp_pelvis_h"], fm["pp_knee_h"], fm["pp_ankle_h"], fm["pp_toe_h"], [float(x) for x in fm["lag_steps_s"]], fm["moving_min"], fm["edge_acc"],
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
    s, dt = swim.load_rig("%s:%s:%s" % (p, HOVER[0], HOVER[1]))
    ok &= _gate("hover", swim.hover(s, dt), GATED_HOVER)
    h = swim.hover(s, dt)
    ok &= _gate("hover", swim.hover_drift(s, dt), GATED_HOVER_DRIFT)
    print("INFO J71 hover: trunk %.0f deg from level, knees %.0f deg, hands %.2f m ahead of and %.2f m above the chest" % (h["lean"], h["knee_mean"], h["hands_ahead"], h["hands_along"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TRANS[0], TRANS[1]))
    tr = swim.transition(s, dt, TRANS[2], HEIGHT)
    ok &= _gate("hover-to-cruise", tr, GATED_TRANS)
    print("INFO J71 hover-to-cruise: levelled in %.2f s (starts %.2f s after the push), hands back in %.2f s" % (tr["level_s"], tr["level_start_s"] or 0.0, tr["hands_s"]))
    s, dt = swim.load_rig("%s:%s:%s" % (p, HOVER[0], 40.0))
    hs = swim.hand_speed(s, dt)
    good = hs <= 1.5
    ok &= good
    print("%s J71 whole run hand_speed_max %.3f (0..1.5; no hand faster than 1.5 m/s against the trunk: boost on and off, the turn)" % ("PASS" if good else "FAIL", hs))
    s, dt = swim.load_rig("%s:%s:%s" % (p, TURN[0], TURN[1]))
    tn = swim.turn_lead(s, dt)
    ok &= _gate("turn", tn, GATED_TURN)
    tc = swim.turn_curve(s, dt)
    ok &= _gate("turn", tc, GATED_TURN_CURVE)
    print("INFO J71 turn: %.0f deg/s, bank %.1f deg into the turn" % (tn["turn_rate_deg"], tc["bank"]))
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

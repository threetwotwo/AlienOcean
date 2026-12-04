"""J71 swim calibration: the girl's swim measured like the swimming papers measure people's underwater kick
(tools/mocap/swim.py) against bands from published studies. Every band's source is in
plans/girl_body/motion_hybrid/lever4/swim.md (short names here). GATED checks fail the run; INFO lines print the
people's band and whether she is in it (the ones that stay OUT name their root in swim.md).
python3 tests/check_swim_calib.py <dump_dir> [tick]
Dumps: test_body_stress.gd with BS_STICK_DUMP=<dump_dir>, case B101 (cruise 9-17 s, sprint 20-27 s); B70 too for the
glide line (17-19.5 s, INFO). Lengths in body heights (H = 1.38 m), so a girl and the adults of the studies compare."""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "mocap"))
import swim

HEIGHT = 1.38
WINDOWS = {"cruise": (9.0, 17.0), "sprint": (20.0, 27.0)}     # B101
# metric -> (min, max, source), per window or for both ("*")
GATED = {
    "*": {
        # kick frequency, Hz. Yamakawa 2022 (flume, 8 national men): 1.46 +- 0.18 at 70 % of top speed, 1.75 at 80 %,
        # 2.11 +- 0.33 at 90 %; Veiga 2022 review: 1.43-2.52; Arellano 2003: 2.14 international, 1.76 age group
        "kick_hz": (1.10, 2.50, "Yamakawa 2022; Veiga 2022"),
        # toe excursion, peak to peak / height. Arellano 2003: 0.343 international, 0.366 age group; Yamakawa 2022:
        # 0.54-0.60 m; Veiga 2022: women 0.48-0.58 m, men 0.41-0.70 m (heights ~1.68 / 1.80 m: 0.23-0.39)
        "toe_pp_h": (0.27, 0.39, "Arellano 2003; Yamakawa 2022"),
        # peak knee flexion, deg. Yamakawa 2022: 63.7 +- 6.9 (70 %) .. 58.7 +- 4.8 (90 %)
        "knee_max": (52.0, 71.0, "Yamakawa 2022"),
        # share of the kick spent on the down-kick. Yamakawa 2022: 46.1 +- 3.7 % (two SD)
        "down_share": (0.38, 0.54, "Yamakawa 2022"),
        # the wave travels from the head down: every landmark later than the one before (head, chest, pelvis, knee,
        # ankle, toe), rad of the kick
        "lag_steps_min": (0.05, 3.2, "von Loebbecke 2009 (a travelling wave, 0.6-0.9 body lengths long)"),
        # head to toe lag, rad. von Loebbecke 2009: wavelength 0.58-0.93 of the streamlined length; head to toe is
        # ~0.6 of that length: 0.65-1.03 wavelengths
        "lag_head_toe": (3.5, 6.6, "von Loebbecke 2009"),
        # hip to toe lag, rad: a hinge at the hip has ~0; the people's band (body wave 2.7-4.6 m/s) is INFO below
        "lag_pelvis_toe": (1.5, 4.5, "Higgs 2017; Shimojo 2019 (body wave velocity)"),
        # head heave / height: Arellano 2006 vertex 0.102 m; Veiga 2022 head-shoulders 0.07-0.11 m (1.75 m adults)
        "head_pp_h": (0.0, 0.075, "Arellano 2006; Veiga 2022"),
        # centre of mass heave / height: Arellano 2006 0.041 +- m (a body hung from a fixed neck heaves 0.077)
        "com_pp_h": (0.006, 0.040, "Arellano 2006"),
        # hands: share of the time a wrist is under the chest (ahead of the waist, on the belly's side, inside the
        # shoulders); the wrist's mean place along the body from the pelvis (heights; hands by the hips ~0)
        "under_chest": (0.0, 0.05, "Abzu's diver (design): arms held back at a cruise"),
        "wrist_along": (-0.20, 0.10, "Abzu's diver (design)"),
    },
    "sprint": {
        # legs together (a dolphin kick): the speed's swing within a kick, m/s peak to peak, and where it peaks
        # (share of the kick from the toes' top: the down-kick ends at 0.46). Higgs 2017: the centre of mass 0.11 +- 0.29
        # m/s faster over the down-kick than the up-kick; Arellano 2006: "peaks at the end of the downward kick"
        "surge_pp": (0.05, 0.40, "Higgs 2017"),
        "surge_peak_phase": (0.25, 0.62, "Arellano 2006"),
        "kick_hz": (1.60, 2.50, "Yamakawa 2022 (80-100 % of top speed)"),
        # hip flexion / extension range, deg, legs together. Yamakawa 2022: 36.0 +- 4.7 .. 32.3 +- 6.8; Veiga 2022:
        # 30-50. (The cruise mixes in an alternating kick, for which no published range was found: INFO there.)
        "hip_rom": (26.0, 50.0, "Yamakawa 2022; Veiga 2022"),
    },
}
INFO = {
    "pelvis_pp_h": (0.039, 0.074, "Arellano 2006 0.068 m; Veiga 2022 0.13 m"),
    "shoulder_pp_h": (0.030, 0.063, "Arellano 2006 0.066 m; Veiga 2022 0.07-0.11 m"),
    "knee_pp_h": (0.078, 0.154, "Arellano 2006 0.136 m; Veiga 2022 0.26-0.27 m"),
    "ankle_pp_h": (0.137, 0.263, "Arellano 2006 0.239 m; Veiga 2022 0.42-0.46 m"),
    "lag_pelvis_toe": (2.7, 4.3, "body wave 2.7-4.6 m/s at ~2 Hz over ~1 m of leg (Higgs 2017; Shimojo 2019)"),
    "hip_rom": (26.0, 50.0, "Yamakawa 2022; Veiga 2022 (the dolphin kick)"),
    "knee_rom": (64.0, 84.0, "Yamakawa 2022 71.5-76.2 (with 11 deg of hyperextension)"),
    "ankle_rom": (34.0, 64.0, "Veiga 2022"),
    "trunk_low_rom": (20.0, 34.0, "Tanaka 2022 in Veiga 2022: lower trunk 27 deg"),
    "trunk_up_rom": (8.0, 19.0, "Tanaka 2022 in Veiga 2022: upper trunk 12, chest 19 deg"),
    "kick_len_h": (0.33, 0.47, "Veiga 2022 0.57-0.82 m a kick"),
    "strouhal": (0.80, 1.37, "Arellano 2003 0.81-0.95; von Loebbecke 2009 1.05-1.37 (a dolphin: 0.18)"),
}
GLIDE = (2.4, 3.0, "Naemi 2012 glide factor 4.25-4.98 m at 1.4-1.8 m/s (1.65-1.80 m swimmers)")


def main(d, tick):
    ok = True
    p = "%s/B101_%s.json" % (d, tick)
    if not os.path.exists(p):
        print("J71 swim calibration: no dump %s" % p)
        return 1
    ms = {}
    for w, (t0, t1) in WINDOWS.items():
        s, dt = swim.load_rig("%s:%s:%s" % (p, t0, t1))
        m = swim.metrics(s, dt, HEIGHT)
        ms[w] = m
        if "error" in m:
            print("FAIL J71 %s: %s" % (w, m["error"]))
            ok = False
            continue
        checks = dict(GATED["*"]); checks.update(GATED.get(w, {}))
        for k, (lo, hi, src) in checks.items():
            v = m.get(k)
            good = v is not None and lo <= v <= hi
            ok &= good
            print("%s J71 %s %s %.3f (people %.3g..%.3g; %s)" % ("PASS" if good else "FAIL", w, k, v if v is not None else float("nan"), lo, hi, src))
        # amplitude grows down the body (Arellano 2006: vertex 13, shoulder 15, hip 29, knee 59, ankle 99 mm)
        ch = [m["shoulder_pp_h"], m["pelvis_pp_h"], m["knee_pp_h"], m["ankle_pp_h"], m["toe_pp_h"]]
        good = all(ch[i + 1] > ch[i] for i in range(4))
        ok &= good
        print("%s J71 %s amplitude grows shoulder < hip < knee < ankle < toe: %s" % ("PASS" if good else "FAIL", w, " ".join("%.3f" % x for x in ch)))
        for k, (lo, hi, src) in INFO.items():
            v = m.get(k)
            if v is not None:
                print("INFO J71 %s %s %.3f (people %.3g..%.3g; %s) %s" % (w, k, v, lo, hi, src, "in" if lo <= v <= hi else "OUT"))
    if "error" not in ms.get("cruise", {"error": 1}) and "error" not in ms.get("sprint", {"error": 1}):
        good = ms["sprint"]["kick_hz"] > ms["cruise"]["kick_hz"]
        ok &= good
        print("%s J71 the beat rises with the speed: cruise %.2f Hz, sprint %.2f Hz (Yamakawa 2022)" % ("PASS" if good else "FAIL", ms["cruise"]["kick_hz"], ms["sprint"]["kick_hz"]))
    g = "%s/B70_%s.json" % (d, tick)
    if os.path.exists(g):
        s, dt = swim.load_rig("%s:17.0:19.5" % g)
        r = swim.glide(s, dt, HEIGHT)
        if r:
            v = r.get("glide_factor_h")
            print("INFO J71 glide (motor, m02): %.1f -> %.1f m/s in %.2f s; glide factor %s heights (people %.1f..%.1f; %s) %s; fit r2 speed-squared drag %.3f, speed drag %.3f" % (
                r["v0"], r["v1"], r["secs"], "%.2f" % v if v else "nan", GLIDE[0], GLIDE[1], GLIDE[2], "in" if v and GLIDE[0] <= v <= GLIDE[1] else "OUT", r["r2_quadratic"], r["r2_linear"]))
    print("J71 swim calibration tick %s: %s" % (tick, "PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "60"))

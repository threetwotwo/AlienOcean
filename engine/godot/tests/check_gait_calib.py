"""J70 gait calibration: the girl's walk and run measured like CMU mocap (tools/mocap/gait.py) against bands from real
people (tests/data/gait_bands.json, built by tools/mocap/make_bands.py). GATED metrics fail the run; the rest print as
INFO with the band (later levers move them into GATED).
python3 tests/check_gait_calib.py <dump_dir> [tick]   (dumps from test_body_stress.gd with BS_STICK_DUMP, case B81)"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "mocap"))
import compare, gait

WINDOWS = {"walk": (2.0, 6.0), "run": (14.0, 18.0)}     # B81: walk at 0.6 stick, run with thrust
# metric -> (slack below the band, slack above): a little room around a handful of actors
GATED = {
    "arm_lag": (0.05, 0.05),     # lever 1 (arms on time): share of a cycle the arm is behind the opposite leg
    "arm_amp": (1.0, 3.0),       # lever 1: first-harmonic shoulder swing, deg
    "list_rng": (1.0, 1.0),      # lever 3 (key poses): pelvis list range, deg (her swing hip drops, as people's)
    "twist_rng": (1.5, 1.5),     # lever 3: chest against pelvis yaw range, deg
    "elbow_mean": (3.0, 3.0),    # lever 3: elbow flexion, deg (walk ~32, run ~109)
    "flight": (0.0, 0.03),       # motion 10 r2 (a run with flight): share of the cycle with no foot on the ground (walk 0, run 0.43-0.60)
}
INFO = ["cadence_fr", "stride", "double", "knee_loading", "knee_swing_peak", "bob_rng", "footL_rng", "lean_mean"]


def main(d, tick):
    bands = json.load(open(os.path.join(HERE, "data", "gait_bands.json")))["gaits"]
    ok = True
    for g, (t0, t1) in WINDOWS.items():
        s, dt, _ = compare.load_rig("%s/B81_%s.json:%s:%s" % (d, tick, t0, t1))
        m = gait.metrics(s, dt, g)
        r = compare.row(m)
        r.update({k: m[k] for k in GATED if k in m})
        for k, (lo, hi) in GATED.items():
            b = bands[g]["band"][k]
            v = r.get(k)
            good = v is not None and b["min"] - lo <= v <= b["max"] + hi
            ok &= good
            print("%s J70 %s %s %.3f (people %.3f..%.3f)" % ("PASS" if good else "FAIL", g, k, v if v is not None else float("nan"), b["min"], b["max"]))
        for k in INFO:
            b = bands[g]["band"].get(k)
            v = r.get(k)
            if b is None or v is None:
                continue
            tag = "in" if b["min"] <= v <= b["max"] else "OUT"
            print("INFO J70 %s %s %.3f (people %.3f..%.3f) %s" % (g, k, v, b["min"], b["max"], tag))
    print("J70 gait calibration tick %s: %s" % (tick, "PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "60"))

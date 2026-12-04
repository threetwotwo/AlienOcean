"""Compare our rig's gait with mocap references: same metrics, same scale (leg lengths).

python3 compare.py --rig DUMP.json:T0:T1[:label] ... --ref CLIP.bvh[:label] ... [--json out.json]
A rig dump is written by tests/test_body_stress.gd with BS_STICK_DUMP=<dir>. T0..T1 picks the steady window (s).
"""
import argparse, json, sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bvh, gait

KEYS = ["speed_fr", "cadence_fr", "stride", "stanceL", "double", "flight", "arm_amp", "arm_lag", "knee_loading", "knee_midstance", "knee_swing_peak", "arm_leg_corr"]
RANGES = ["bob", "hipL", "kneeL", "footL", "shoulderL", "elbowL", "lean", "list", "pyaw", "twist", "clearL"]


def load_rig(spec):
    parts = spec.split(":")
    d = json.load(open(parts[0]))
    t0, t1 = float(parts[1]), float(parts[2])
    rows = np.array([r for r in d["rows"] if t0 <= r[0] <= t1])
    s = {}
    for i, n in enumerate(d["names"]):
        s[n] = rows[:, 1 + 3 * i: 4 + 3 * i]
    return s, d["dt"], parts[3] if len(parts) > 3 else os.path.basename(parts[0])


def load_ref(spec):
    parts = spec.split(":")
    b = bvh.read(parts[0])
    return gait.stick_from_bvh(b), b.frame_time, parts[1] if len(parts) > 1 else os.path.basename(parts[0])


def row(m):
    r = {k: m.get(k) for k in KEYS}
    for k in RANGES:
        sm = m.get("summary", {}).get(k)
        r[k + "_rng"] = sm["range"] if sm else None
    r["lean_mean"] = round(float(np.mean(m["curves"]["lean"])), 1) if "curves" in m else None
    r["elbow_mean"] = round(float(np.mean(m["curves"]["elbowL"])), 1) if "curves" in m else None
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rig", action="append", default=[])
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--json")
    a = ap.parse_args()
    res = []
    for spec in a.rig:
        s, dt, lab = load_rig(spec)
        m = gait.metrics(s, dt, "rig " + lab)
        res.append(m)
    for spec in a.ref:
        s, dt, lab = load_ref(spec)
        m = gait.metrics(s, dt, "ref " + lab)
        res.append(m)
    cols = KEYS + [k + "_rng" for k in RANGES] + ["lean_mean", "elbow_mean"]
    print("%-22s" % "clip" + "".join("%9s" % c[:9] for c in cols))
    for m in res:
        r = row(m)
        print("%-22s" % m["name"][:22] + "".join(("%9.2f" % r[c]) if isinstance(r[c], (int, float)) and r[c] is not None else "%9s" % "-" for c in cols))
    if a.json:
        json.dump(res, open(a.json, "w"))


if __name__ == "__main__":
    main()

"""Build gait reference bands from CMU clips: python3 make_bands.py <cmu_dir> <out.json>
Per gait (walk, run): every metric's min/max/mean over the clips (tools/mocap/gait.py), with the clip list."""
import json, sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bvh, gait, fetch_cmu

KEYS = ["speed_fr", "cadence_fr", "stride", "stanceL", "double", "flight", "arm_amp", "arm_lag", "knee_loading", "knee_swing_peak"]
CURVES = ["bob", "footL", "shoulderL", "list", "twist"]


def main(src, out):
    res = {"source": "CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), cgspeed BVH", "gaits": {}}
    for g in ("walk", "run"):
        rows = []
        for c in fetch_cmu.CLIPS[g]:
            b = bvh.read(os.path.join(src, c + ".bvh"))
            m = gait.metrics(gait.stick_from_bvh(b), b.frame_time, c)
            if not m.get("cycles"):
                continue
            r = {k: m[k] for k in KEYS}
            for k in CURVES:
                r[k + "_rng"] = m["summary"][k]["range"]
            r["elbow_mean"] = float(np.mean(m["curves"]["elbowL"]))
            r["lean_mean"] = float(np.mean(m["curves"]["lean"]))
            rows.append((c, r))
        band = {}
        for k in rows[0][1]:
            v = np.array([r[k] for _, r in rows])
            band[k] = {"min": round(float(v.min()), 3), "max": round(float(v.max()), 3), "mean": round(float(v.mean()), 3)}
        res["gaits"][g] = {"clips": [c for c, _ in rows], "band": band}
    json.dump(res, open(out, "w"), indent=1)
    print(json.dumps({g: {k: (v["min"], v["max"]) for k, v in d["band"].items()} for g, d in res["gaits"].items()}, indent=0))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

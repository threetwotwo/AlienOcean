#!/usr/bin/env python3
"""Style A refine, round A1 pass numbers (plans/look/STYLE_AB.md "Round A1"; Gary 12 Dec 20:12Z "Refine style A").
Reads the frames of tools/coherence_shots.gd (<view>.png/_mask/_depth) and the LC4 json of tests/look_check.py coherence.
A1-1 near sand (< 8 m) median L* 71-82, a* -10..-2, b* <= 8          A1-2 light net on near sand (0-4 m, else 4-8 m): L* p90-p10 <= 18
A1-3 key L* p2/p50/p98 within 5 of 32/59/87, p98 <= 92               A1-4 no saturated horizon band: water row-mean chroma peak <= 1.2x
A1-5 C5px <= 1.3x every class (LC4)    A1-6 C2 <= 5 % every class (LC4)    A1-7 suit L* p99 <= near-sand p90; C1 girl shade 0.7-1.4x
usage: a1_check.py <shots_dir> <lc4.json> [--json out.json]"""
import argparse, json, os
import numpy as np
from PIL import Image

SAND = (255, 0, 0); GIRL = (0, 255, 255); DEPTH_M = 64.0


def lab(path):
    c = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    xyz = lin @ np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]]).T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def view(d, v):
    L = lab(os.path.join(d, v + ".png"))
    m = np.asarray(Image.open(os.path.join(d, v + "_mask.png")).convert("RGB")).astype(int)
    dep = np.asarray(Image.open(os.path.join(d, v + "_depth.png")).convert("L")).astype(np.float64) / 255.0 * DEPTH_M
    cls = lambda c: np.abs(m - np.array(c)).sum(-1) < 30
    sand = cls(SAND); water = np.abs(m).sum(-1) < 30; girl = cls(GIRL)
    r = {"view": v}
    ns = sand & (dep < 8)
    if ns.sum() > 500:
        med = np.median(L[ns], 0); r["near_sand_lab"] = [round(float(x), 1) for x in med]
        r["A1-1"] = bool(71 <= med[0] <= 82 and -10 <= med[1] <= -2 and med[2] <= 8)
        net = {}
        for lo, hi in [(0, 4), (4, 8), (8, 16)]:
            b = sand & (dep >= lo) & (dep < hi)
            if b.sum() > 500: net["%d-%dm" % (lo, hi)] = round(float(np.percentile(L[b, 0], 90) - np.percentile(L[b, 0], 10)), 1)
        r["net_p90_p10"] = net
        # gate on the nearest band only: the look thread's net-off A/B (12 Dec 21:08Z, AO_CAUS_GAIN=-1) showed the 4-16 m spread is
        # sand grooves (Gary: keep full), object shadows and the fog change across the band, not the net (24.6/30.0 with the net off).
        # Far bands are reported, not gated; the net's fade with distance is the water thread's design (a quarter left by 20 m).
        near = net.get("0-4m", net.get("4-8m"))
        r["A1-2"] = bool(near is not None and near <= 18)
        r["sand_p90"] = round(float(np.percentile(L[ns, 0], 90)), 1)
    if v == "key":
        p = np.percentile(L[..., 0], [2, 50, 98]); r["L_p2_p50_p98"] = [round(float(x)) for x in p]
        r["A1-3"] = bool(np.all(np.abs(p - np.array([32, 59, 87])) <= 5) and p[2] <= 92)
    rows = np.where(water.sum(1) > 0.2 * water.shape[1])[0]
    if len(rows) > 60:
        C = np.hypot(L[..., 1], L[..., 2]); rc = np.array([C[y][water[y]].mean() for y in rows])
        ratios = []
        for i in range(len(rows)):
            nb = [rc[j] for j in (i - 20, i + 20) if 0 <= j < len(rows)]
            if len(nb) == 2: ratios.append(rc[i] / max(np.mean(nb), 1e-3))
        if ratios:
            r["horizon_peak"] = round(float(max(ratios)), 2); r["A1-4"] = bool(max(ratios) <= 1.2)
    if girl.sum() > 300:
        e = girl.copy(); r["suit_p99"] = round(float(np.percentile(L[e, 0], 99)), 1)
    return r


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("shots"); ap.add_argument("lc4"); ap.add_argument("--json", default="")
    a = ap.parse_args()
    lc4 = {x["view"]: x for x in json.load(open(a.lc4))}
    out = []
    for v, x in lc4.items():
        r = view(a.shots, v)
        c5 = {k: y.get("x_class_target", y["x_target"]) for k, y in x.get("C5_pixels", {}).items()}; r["C5px"] = c5; r["A1-5"] = bool(all(t <= 1.3 for t in c5.values()))
        c2 = {k: y["out"] for k, y in x["C2"].items()}; r["C2"] = c2; r["A1-6"] = bool(all(t <= 0.05 for t in c2.values()))
        gi = x["C1"].get("girl")
        if gi and "suit_p99" in r and "sand_p90" in r:
            rel = gi["shade"] / gi["bodies_median"] if gi["bodies_median"] else None
            r["girl_shade_rel"] = None if rel is None else round(rel, 2)
            r["A1-7"] = bool(r["suit_p99"] <= r["sand_p90"] and rel is not None and 0.7 <= rel <= 1.4)
        out.append(r)
        checks = [k for k in sorted(r) if k.startswith("A1-")]
        print("%s %s: %s" % ("PASS" if all(r[k] for k in checks) else "FAIL", v,
                             ", ".join("%s %s" % (k, "ok" if r[k] else "FAIL") for k in checks)))
        print("   " + json.dumps({k: r[k] for k in r if not k.startswith("A1-") and k != "view"}))
    if a.json: json.dump(out, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()

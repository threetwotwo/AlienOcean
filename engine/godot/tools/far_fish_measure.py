#!/usr/bin/env python3
"""Far fish measured 0.1.0 (small fish thread, 30 Dec 2026): reads the pictures of tools/far_fish_lab.gd and says how each fish is lit: back, flank and belly in CIE Lab, how much each fish holds
inside its own outline, how the fish differ from each other, and how they stand against what is behind them.
  python3 tools/far_fish_measure.py DIR NAME[,NAME...] --mask NAME_mask --none none [--min-px 10] [--sheet out.png --crop x,y,w,h --zoom 3]
NAME_mask = the same fish in one flat colour, none = the same moment without them."""
import argparse, json, math, sys
import numpy as np
from PIL import Image

def lab(rgb):
    c = np.asarray(rgb, float) / 255.0; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    x = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / np.array([0.9505, 1.0, 1.089])
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)

def pic(d, n): return np.asarray(Image.open(f"{d}/{n}.png").convert("RGB")).astype(int)

def project(j):
    eye, X, Y, Z = (np.array(j[k]) for k in ("eye", "x", "y", "z")); w, h = j["size"]; f = h / 2 / math.tan(math.radians(j["fov"]) / 2)
    def p(q): v = np.asarray(q) - eye; z = -(v @ Z); return np.array([w / 2 + f * (v @ X) / z, h / 2 - f * (v @ Y) / z]), z
    return p

def fish_pixels(j, mask):
    """for every fish: its pixels, each with its place on the fish (x toward the nose, y up, body lengths)"""
    p = project(j); H, W = mask.shape; out = []; who = np.full(mask.shape, -1); best = np.full(mask.shape, 9.0); near = np.full(mask.shape, 1e9); at = {}
    for i, q in enumerate(j["fish"]):
        pos, nose, size = np.array(q[:3]), np.array(q[3:6]), q[6]; nose = nose / np.linalg.norm(nose); side = np.cross([0, 1, 0], nose); side /= np.linalg.norm(side); up = np.cross(nose, side)
        c, z = p(pos)
        if z < 0.3: continue
        ax = p(pos + nose * size)[0] - c; ay = p(pos + up * size)[0] - c; r = np.linalg.norm(ay)
        if abs(ax[0] * ay[1] - ax[1] * ay[0]) < 0.25 * r * r: continue      # (seen from ahead or behind: no side to measure)
        x0, x1, y0, y1 = int(max(c[0] - r, 0)), int(min(c[0] + r, W - 1)), int(max(c[1] - r, 0)), int(min(c[1] + r, H - 1))
        if x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1 + 1, x0:x1 + 1]; inv = np.linalg.inv(np.array([ax, ay]).T); uv = np.stack([xx + 0.5 - c[0], yy + 0.5 - c[1]], -1) @ inv.T
        d = np.hypot(uv[..., 0], uv[..., 1] * 2.2); sub = (slice(y0, y1 + 1), slice(x0, x1 + 1)); win = mask[sub] & (d < 0.62) & (d < best[sub])
        best[sub][win] = d[win]; who[sub][win] = i; at[i] = (sub, uv, np.linalg.norm(ax), z)
    for i, (sub, uv, px, z) in at.items():
        m = who[sub] == i
        if m.sum() < 12: continue
        yy, xx = np.nonzero(m); out.append({"i": i, "px": float(px), "z": float(z), "yx": (yy + sub[0].start, xx + sub[1].start), "u": uv[m][:, 0], "v": uv[m][:, 1]})
    return out

def zones(f):
    """back, flank, belly: by each upright slice's own height, without the head, the tail and the fins' tips"""
    u, v = f["u"], f["v"]; t = np.full(len(u), np.nan)
    for a in np.arange(-0.25, 0.30, 0.05):
        s = (u >= a) & (u < a + 0.05)
        if s.sum() < 3: continue
        lo, hi = v[s].min(), v[s].max(); t[s] = (v[s] - lo) / max(hi - lo, 1e-3)
    return t > 0.72, (t > 0.38) & (t < 0.62), t < 0.25

def measure(d, name, mask, none, min_px=10, bg=None):
    img, bg0, mk, bg = pic(d, name), pic(d, none), pic(d, mask), pic(d, bg or none); m = np.abs(mk - bg0).max(-1) > 24; j = json.load(open(f"{d}/{mask}.json")); L, B = lab(img), lab(bg); rows = []
    for f in fish_pixels(j, m):
        if f["px"] < min_px: continue
        z = zones(f); q = L[f["yx"]]; b = B[f["yx"]]
        if min(k.sum() for k in z) < 2: continue
        rows.append([f["px"], f["z"], *np.concatenate([q[k].mean(0) for k in z]), q[:, 0].std(), *q.mean(0), *b.mean(0), *q[:, 1:].std(0)])
    r = np.array(rows)
    if not len(r): return None
    back, flank, belly = r[:, 2:5], r[:, 5:8], r[:, 8:11]
    return {"name": name, "fish": len(r), "px": [round(float(np.percentile(r[:, 0], k)), 1) for k in (10, 50, 90)], "back": back.mean(0).round(1).tolist(), "flank": flank.mean(0).round(1).tolist(), "belly": belly.mean(0).round(1).tolist(),
            "back_to_belly_L": round(float((belly - back)[:, 0].mean()), 1), "inside_L_sd": round(float(r[:, 11].mean()), 1), "inside_ab_sd": round(float(np.hypot(r[:, 18], r[:, 19]).mean()), 1), "fish_to_fish_L_sd": round(float(r[:, 12].std()), 1),
            "mean": r[:, 12:15].mean(0).round(1).tolist(), "behind": r[:, 15:18].mean(0).round(1).tolist(), "dE_behind": round(float(np.linalg.norm(r[:, 12:15] - r[:, 15:18], axis=1).mean()), 1)}

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("dir"); a.add_argument("names"); a.add_argument("--mask"); a.add_argument("--none", default="none"); a.add_argument("--min-px", type=float, default=10)
    a = a.parse_args()
    for n in a.names.split(","):
        k = a.mask or n + "_mask"; r = measure(a.dir, n, k, a.none, a.min_px); print(json.dumps(r) if r else f"{n}: no fish to measure")

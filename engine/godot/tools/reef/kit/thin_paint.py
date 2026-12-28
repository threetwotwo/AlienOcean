#!/usr/bin/env python3
"""thin_paint.py 0.1.0 (big corals thread, 28 Dec 2026, a TRIAL): writes how thin a finished coral is at every point into the alpha of its paint, so that the sun behind it can come through its thin places alone
(look/coral_life.gdshaderinc coral_through): 1 = thick, as every file has it today; 0 = a few mm. Measured, not painted: twelve rays from each point into the body, the middle one of their lengths (m, as drawn).
Trunks and rock stay solid by themselves. Shape, corners and file size stay as they are; the coarser levels take it from the finest.
  --deep K   a fan's colour from the same measure: the paint of a sea fan lay above what the skin can show in the sun (.64), stem and twig alike, so it came out one flat pink. Its thick limbs go deep, its twigs
             keep the colour it was approved in, below .64, its ends lighter; broad soft patches over all. K = how strongly (0 = leave the paint)
usage (the red fans: --half .02 --deep .47): thin_paint.py <level 0 .glb> <old name> <new name> <scale as drawn> [--half M] [--deep K]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, trimesh
from scipy.spatial import cKDTree
from dye import Glb
u = sys.argv[1:]; opt = lambda k, d: float(u[u.index(k) + 1]) if k in u else d
path, old, new, scale = u[0], u[1], u[2], float(u[3]); half, deep = opt("--half", .055), opt("--deep", 0.); base = None; rng = np.random.default_rng(1)
def rays(V, F):
    m = trimesh.Trimesh(V, F, process=False); N = np.array(m.vertex_normals); ts = []
    for k in range(12):
        d = -N + (.6 * rng.normal(size=N.shape) if k else 0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; o = V - N * .0004; at, i, _ = m.ray.intersects_location(o, d, multiple_hits=False)
        t = np.full(len(V), .4); t[i] = np.linalg.norm(at - o[i], axis=1); ts.append(t)
    return np.median(ts, 0) * scale
for l in ("", "_l1", "_l2", "_l3", "_l4"):
    f = path[:-4] + l + ".glb"
    if not os.path.exists(f): continue
    g = Glb(f); p = g.skins()[0]; V = g.get(p["attributes"]["POSITION"]).astype(float); F = g.get(p["indices"]).reshape(-1, 3).astype(int); C = g.get(p["attributes"]["COLOR_0"])
    if base is None:
        T = rays(V, F); T = np.median(T[cKDTree(V).query(V, k=12)[1]], 1); base = (cKDTree(V), T); print("thickness, cm:", np.percentile(T * 100, [5, 25, 50, 75, 95]).round(1), "thin share", round(float(np.exp(-(T / half) ** 1.5).mean()), 2))
    T = base[1][base[0].query(V, k=4)[1]].mean(1); full = 65535. if C.dtype == np.uint16 else 255.; C[:, 3] = np.clip((1 - np.exp(-(T / half) ** 1.5)) * full, 0, full)
    if deep:
        P = g.paint(p); lo, hi = np.percentile(base[1], [15, 97]); k = np.clip((np.log(np.maximum(T, 1e-4)) - np.log(lo)) / (np.log(hi) - np.log(lo)), 0, 1); r = np.ptp(V, axis=0).max(); w = lambda a, b, c: np.sin(V @ (np.array([a, b, c]) * 6.28 / r) + a * 3)
        soft = .5 * w(1.3, .9, .4) + .5 * w(-1.1, 1.7, .6); P = P / P.max(1)[:, None] * .60; hue = P / P.max(1)[:, None]; q = P * hue ** (deep * 1.3 * k)[:, None] * (1 - .62 * deep * k - .16 * deep * (soft * .5 + .5))[:, None]
        e = (deep * .30 * np.clip(1 - 3 * k, 0, 1) * np.clip(V[:, 1] / V[:, 1].max() * 1.6 - .5, 0, 1))[:, None]; q = q * (1 - e) + (.72 * hue + .28) * .63 * e
        assert C.dtype == np.uint16; C[:, :3] = np.clip(q * full, 0, full)
    g.save(os.path.join(os.path.dirname(path), new + l + ".glb"), old, new)

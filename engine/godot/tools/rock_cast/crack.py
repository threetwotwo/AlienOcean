#!/usr/bin/env python3
"""Cracks and plates for a grown rock: the thin lines that real cliffs have and ours had not.  0.1.0

    crack.py <in.npz> <out.npz> [--record r.json] [--cell .04]

Measured on two scanned cliffs (Poly Haven, CC0): faces stay calm, 3 to 11 % of them is thin crack, and small broken pieces lie
together where the rock is weak. So: beds with uneven spacing, joints that stop at a bed, every line fades somewhere, neighbouring
plates stand a few cm in or out, a weak zone is broken smaller. Lips are worn round (no sharp edges, Gary 28 Dec).

Record (all optional): seed, bed [x,y,z] (across the beds), beds (m between them), plates (m between joints), depth, width (m),
step (m a plate stands in or out), weak (share of the rock broken smaller, 0..1), show (share of the lines that open, 0..1),
calm (m: lumps smaller than this are first taken down), calm_by (0..1), wander (m), keep [[x,y,z,r], ...] (balls left as they are).
"""
import sys, json
import numpy as np
from scipy import ndimage as ND

BASE = dict(seed=1, bed=[0.12, -0.08, 1.0], beds=1.1, plates=1.9, depth=0.16, width=0.05, step=0.045, weak=0.14, show=0.6, calm=0.0, calm_by=0.0, wander=0.22, keep=[])


def noise(shape, h, size, rng, I):
    """Smooth noise, spread 1, features of `size` metres, at the cells I."""
    n = [max(4, int(np.ceil(s * h / size)) + 4) for s in shape]
    return ND.map_coordinates(rng.standard_normal(n).astype(np.float32), [i.astype(np.float32) * h / size + 1.0 for i in I], order=3, mode="nearest").astype(np.float32) / 0.55


def lines(lo, hi, mean, rng, spread=0.8):
    """Uneven places from lo to hi: many near ones, a few far apart."""
    p = [lo - mean * rng.random()]
    while p[-1] < hi: p.append(p[-1] + mean * float(np.exp(spread * rng.standard_normal() - spread ** 2 / 2)))
    return np.array(p)


def near(u, p):
    """(signed way to the nearest line, its number, the number of the gap u lies in)"""
    k = np.clip(np.searchsorted(p, u), 1, len(p) - 1); a, b = u - p[k - 1], p[k] - u
    return np.where(a < b, a, -b), np.where(a < b, k - 1, k), k


def crack(d, h, lo, rec):
    r = dict(BASE, **rec); rng = np.random.default_rng(r["seed"]); d = d.astype(np.float32)
    if r["calm"] > 0 and r["calm_by"] > 0: d = d + r["calm_by"] * (ND.gaussian_filter(d, r["calm"] / h / 2) - d) * (np.abs(d) < 1.0)
    band = np.abs(d) < 0.45; I = np.nonzero(band); P = np.stack([I[k] * h + lo[k] for k in range(3)], 1).astype(np.float32)
    w = np.stack([r["wander"] * noise(d.shape, h, 1.7, rng, I) + 0.02 * noise(d.shape, h, 0.35, rng, I) for _ in range(3)], 1); Q0 = P + w; Q1 = P + 0.3 * w      # small pieces lie in straighter lines than long ones, else they turn to worms
    n0 = np.array(r["bed"], float); n0 /= np.linalg.norm(n0); s = np.cross(n0, [0.35, 1.0, 0.1]); s /= np.linalg.norm(s); t = np.cross(n0, s)
    a1, a2 = rng.uniform(0, np.pi), rng.uniform(1.1, 1.9); n1 = s * np.cos(a1) + t * np.sin(a1) + 0.18 * n0; n2 = s * np.cos(a1 + a2) + t * np.sin(a1 + a2) - 0.12 * n0
    fade = [noise(d.shape, h, 1.5, rng, I) for _ in range(3)]; frail = noise(d.shape, h, 2.6, rng, I); cut = np.quantile(frail, 1 - r["weak"]); frail = np.clip((frail - cut) / 0.35 + 0.5, 0, 1)
    groove = np.zeros(len(P), np.float32); stand = np.zeros(len(P), np.float32)

    def net(Q, beds, plates, depth, width, step, where, open_):
        nonlocal groove, stand
        def luck(i): return np.clip(1.5 * np.random.default_rng(rng.integers(1 << 30)).random(int(i.max()) + 1) - 0.15, 0, 1)[i].astype(np.float32)      # some lines gape, some are hair, some are shut
        u = Q @ n0; pb = lines(u.min(), u.max(), beds, rng); x, ib, kb = near(u, pb); lim = np.quantile(fade[0], 1 - open_)
        put = [(x, np.clip((fade[0] - lim) / 0.5 + 0.5, 0, 1) * luck(ib))]; ident = kb.astype(np.int64)
        for q, n in ((1, n1), (2, n2)):
            v = Q @ n; far = np.zeros(len(v), np.float32); gap = np.zeros(len(v), np.int64); it = np.zeros(len(v), np.int64)
            for k in np.unique(kb):                              # each bed has its own joints: none runs through
                m = kb == k; p = lines(v.min(), v.max(), plates * (1.0 if q == 1 else 1.5), rng); far[m], it[m], gap[m] = near(v[m], p); it[m] += k * 211
            lim = np.quantile(fade[q], 1 - open_); put.append((far, np.clip((fade[q] - lim) / 0.5 + 0.5, 0, 1) * luck(it))); ident = ident * 997 + gap
        g = np.zeros(len(P), np.float32); edge = np.full(len(P), 9.0, np.float32)
        for x, on in put:
            x = np.abs(x); g = np.maximum(g, on * (0.72 * np.exp(-(x / width) ** 2) + 0.28 * np.exp(-x / (3.2 * width)))); edge = np.minimum(edge, x + 0.5 * (1 - on))
        _, inv = np.unique(ident, return_inverse=True); off = np.clip(rng.standard_normal(inv.max() + 1), -1.6, 1.6)[inv] * step
        groove = np.maximum(groove, depth * g * where); stand += off * where * np.clip(edge / (2 * width), 0, 1)
    net(Q0, r["beds"], r["plates"], r["depth"], r["width"], r["step"], 1.0, r["show"])
    if r["weak"] > 0: net(Q1, r["beds"] * 0.6, r["plates"] * 0.42, r["depth"] * 0.8, r["width"] * 0.9, r["step"] * 1.3, frail, r["show"])
    keep = np.ones(len(P), np.float32)
    for x, y, z, R in r["keep"]: keep = np.minimum(keep, np.clip((np.linalg.norm(P - np.array([x, y, z]), axis=1) - R) / 0.8, 0, 1))
    e = np.zeros(d.shape, np.float32); e[I] = (stand - groove) * keep * np.clip((0.45 - np.abs(d[I])) / 0.15, 0, 1)
    e = ND.gaussian_filter(e, min(0.032, 0.65 * r["width"]) / h)      # a line that runs almost along the skin would show the grid as saw teeth
    return d + e


def load(p, cell=0.0):
    z = dict(np.load(p)); h = float(z["h"]); d = z["d"].astype(np.float32) * (float(z["step"]) if "step" in z else 1.0); lo = np.array(z["lo"], float)
    if cell and cell < h * 0.95:
        k = h / cell; n = [int((s - 1) * k) + 1 for s in d.shape]; d = ND.affine_transform(d, [1 / k] * 3, output_shape=n, order=3, mode="nearest"); h = cell
    return d.astype(np.float32), h, lo


if __name__ == "__main__":
    a = sys.argv[1:]; rec = json.load(open(a[a.index("--record") + 1])) if "--record" in a else {}; cell = float(a[a.index("--cell") + 1]) if "--cell" in a else 0.0
    d, h, lo = load(a[0], cell); e = crack(d, h, lo, rec); lab, n = ND.label(e > 0); c = np.bincount(lab.ravel())[1:]
    if n > 1: e = np.where((lab > 0) & (lab != 1 + c.argmax()), -0.02, e)          # crumbs that came loose
    np.savez_compressed(a[1], d=e.astype(np.float32), h=h, lo=lo); print("CRACK", {"cells": list(d.shape), "cell": h, "loose": int(n - 1), "taken_m3": round(float(((d > 0) & (e <= 0)).sum() * h ** 3), 2), "added_m3": round(float(((d <= 0) & (e > 0)).sum() * h ** 3), 2)})

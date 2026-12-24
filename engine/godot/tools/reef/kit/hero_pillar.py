#!/usr/bin/env python3
"""hero_pillar.py 0.2.0 (hero corals thread, 23 Dec 2026): the pillar coral, the skyline piece, redone from scratch.
Built the way a lobed Porites builds its towers: one crust, columns that rise side by side and stay joined for half their height, and every column covered in the small round lobes it grows by. The
oldest stands tallest near the middle, younger ones further out and lower, so the family reads as a castle. A column has no skin of its own to be smooth: single bare columns read as fingers or toes,
with round caps, with lobed ends and with flutes alike (tried 22 and 23 Dec). Foot, water and tones are the kit's.
usage: hero_pillar.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, hero_staghorn as H

# T height of the oldest (m), n columns, r0 its half width at the foot, out = how far the youngest stands from the middle (m), lobe = half width of a lobe (m), seed
SHAPES = {"a": dict(T=1.24, n=9, r0=.130, out=.40, lobe=.046, seed=5), "b": dict(T=.86, n=7, r0=.104, out=.31, lobe=.042, seed=14), "c": dict(T=.56, n=5, r0=.076, out=.22, lobe=.036, seed=22)}
TRIS = {"a": 24000, "b": 16000, "c": 10000}      # the game piece
WAYS = {"gold": ("#8c4a30", "#dfa04c", "#ffedb8"), "ochre": ("#8a4038", "#d98662", "#ffdcb8"), "rose": ("#a04a78", "#ee86a4", "#ffd3cf"), "violet": ("#6650ac", "#a98cf0", "#e9deff")}

def build(shape, way="gold", seat="t0"):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); T, lobe = o["T"], o["lobe"]; cols = []; a0 = g.uniform(0, 6.28)
    for i in range(o["n"]):
        q = i / (o["n"] - 1); a = a0 + 2.399963 * i; d = o["out"] * (.06 if i == 0 else (.42 + .58 * q)); w = np.array([np.cos(a), 0, np.sin(a)]); L = T * (1 if i == 0 else (.86 - .58 * q ** .8) * g.uniform(.9, 1.1)); r0 = o["r0"] * (1 - .38 * q); m = max(8, int(L / .03)); t = np.linspace(0, 1, m); ph = g.uniform(0, 6.28, 4)
        P = w * (d * (1 + .16 * t ** 1.5))[:, None] + np.c_[.022 * np.sin(4 * t + ph[0]), L * t, .022 * np.sin(3.4 * t + ph[1])]; r = r0 * (1.18 - .62 * t ** 1.2) * (1 + .10 * np.sin(L * 12 * t + ph[2])); cols.append((P, r, L))
    R = o["out"] * 1.2 + o["r0"] * 1.4; S = K.Skin([-R - .06, -.09, -R - .06], [R + .06, T + 3 * lobe + .05, R + .06], .0056); C0 = []
    for P, r, L in cols:
        for i in range(len(P) - 1): S.cone(P[i], P[i + 1], r[i], r[i + 1], .006)
        S.cone([0, -.03, 0], [P[0][0] * 1.1, -.030, P[0][2] * 1.1], .09, r[0] * 1.02, .05)
    for c, (P, r, L) in enumerate(cols):      # lobes: each takes the first free spot on its column, a little larger low down, and grows out and up; the end is a crowd of them
        pts = []
        for _ in range(int(900 * L / lobe * .04 / .5) * 3):
            t = g.uniform(.0, 1) ** .9; i = min(int(t * (len(P) - 1)), len(P) - 2); a = g.uniform(0, 6.28); u = np.array([np.cos(a), 0, np.sin(a)]); s = lobe * (1.22 - .42 * t) * g.uniform(.88, 1.12); p = P[i] + (P[i + 1] - P[i]) * g.random() + u * r[i] * .93; pts.append((p, K.unit(u + [0, .75 + .7 * t, 0]), s))
        for _ in range(60): a = g.uniform(0, 6.28); e = g.random() ** .5; pts.append((P[-1] + np.array([np.cos(a) * r[-1] * e, g.uniform(-.2, .6) * lobe, np.sin(a) * r[-1] * e]), K.unit([np.cos(a) * e * .7, 1, np.sin(a) * e * .7]), lobe * g.uniform(.7, 1.0)))
        for p, u, s in pts:      # p = where the lobe's nose comes free; its body runs down the column below it, so a column is a bundle of short fingers with staggered ends
            if p[1] < .03 or (C0 and min(np.sum((np.array(C0) - p) ** 2, axis=1) - (1.30 * s) ** 2) < 0): continue
            if any(np.min(np.linalg.norm(P2 - p, axis=1) - r2) < -.25 * s for k, (P2, r2, _) in enumerate(cols) if k != c): continue      # none grows inside a neighbour
            C0.append(p); w = u * [1, 0, 1]; h = s * g.uniform(2.2, 4.2); q0 = p - [0, h, 0] - w * s * .9; q1 = p + (w * .40 + [0, .30, 0]) * s; S.cone(q0, q1, s * .60, s * .86, .012)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 5); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    sky = H.open_water(S, V, N, reach=.30); groove = np.clip(-K_curve(V, N, Wm) / .0016, 0, 1); crest = np.clip(K_curve(V, N, Wm) / .0016, 0, 1)
    for _ in range(4): sky = .5 * sky + .5 * (Wm @ sky)
    for _ in range(2): groove = .5 * groove + .5 * (Wm @ groove); crest = .5 * crest + .5 * (Wm @ crest)
    top = np.clip(V[:, 1] / T, 0, 1); old, live, tip = map(K.srgb, WAYS[way]); a = np.clip((sky - .10) / .45, 0, 1) * (1 - .55 * groove) * np.clip(.45 + V[:, 1] / (.25 * T), 0, 1); a = np.clip(a, 0, 1)[:, None]; C = old * (1 - a) + live * a; new = crest * np.clip(.25 + .75 * N[:, 1], 0, 1) * (.35 + .65 * top); t = np.clip(1.3 * new, 0, .9)[:, None]; C = C * (1 - t) + tip * t; ramp = .5 * a * (1 - t) + t
    build.seat = np.array([0, 1., 0]); build.info = dict(tips=len(C0), columns=len(cols), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=ramp, N=N, new=new, sky=sky)

def K_curve(V, N, Wm):      # + on a lobe's crown, - in the seam between two (how far a point stands out from the skin round it)
    A = V
    for _ in range(12): A = .5 * A + .5 * (Wm @ A)
    return ((V - A) * N).sum(1)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a_gold"]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_pillar_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

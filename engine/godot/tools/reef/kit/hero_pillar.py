#!/usr/bin/env python3
"""hero_pillar.py 0.1.0 DRAFT, not in any level: shape only: no small bodies yet, not judged (hero corals thread, 22 Dec 2026): the pillar coral, the skyline piece, redone from scratch.
Grown as a family from one crust: the oldest column stands tallest and near the middle, younger ones further out, shorter and leaning away. A column is not a candle: it swells and narrows where good and
poor years left it, soft flutes run up it and wander, split and end, and it narrows to a blunt, lobed end (a smooth round cap reads as a body part; key frame thread, 22 Dec).
Foot, water and tones are the kit's. usage: hero_pillar.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, hero_staghorn as H

# T height of the oldest, n columns, r0 its half width at the foot, out = how far the youngest stands from the middle (m), lean of the youngest, seed
SHAPES = {"a": dict(T=1.05, n=6, r0=.070, out=.24, lean=.42, seed=5), "b": dict(T=.78, n=5, r0=.064, out=.20, lean=.50, seed=14), "c": dict(T=.52, n=4, r0=.052, out=.15, lean=.55, seed=22)}
WAYS = {"rose": ("#b04a86", "#f57fa3", "#ffd3cf"), "gold": ("#b0793a", "#f7c65a", "#fff2bb"), "violet": ("#6650ac", "#a98cf0", "#e9deff")}
STEP = .014

def build(shape, way="rose"):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); cols = []; lobes = []; a0 = g.uniform(0, 6.28)
    for i in range(o["n"]):
        q = i / max(o["n"] - 1, 1); a = a0 + 2.399963 * i; d = o["out"] * (.10 if i == 0 else .62 + .38 * q); out = np.array([np.cos(a), 0, np.sin(a)]); L = o["T"] * (1 if i == 0 else (.80 - .46 * q) * g.uniform(.92, 1.08)); r0 = o["r0"] * (1.08 if i == 0 else 1 - .26 * q); m = int(L / STEP); t = np.linspace(0, 1, m); le = o["lean"] * (.12 if i == 0 else .4 + .6 * q)
        ph = g.uniform(0, 6.28, 4); P = out * (d + le * L * (t - .45 * t ** 2))[:, None] + np.c_[.012 * np.sin(5 * t + ph[0]), L * t * np.sqrt(1 - .35 * le ** 2), .012 * np.sin(4 * t + ph[1])]; P[:, 1] -= .012
        r = r0 * (1.10 - .34 * t) * (1 + .075 * np.sin(L * 15 * t + ph[2]) + .05 * np.sin(L * 27 * t + ph[3])); e = np.clip((1 - t) * L / (1.5 * r0), 0, 1); r = r * (.62 + .38 * np.sin(e * np.pi / 2)); cols.append((P, r, g.uniform(0, 6.28, 6), L))
        nl = 3 if i < 2 else 2; al = g.uniform(0, 6.28)      # young lobes at the end, each its own height
        for q2 in range(nl):
            b = al + 6.283 * q2 / nl + g.uniform(-.3, .3); w = np.array([np.cos(b), 0, np.sin(b)]); k0 = int(m - 1.7 * r0 / STEP); hl = r0 * g.uniform(1.3, 2.7); lobes.append((P[k0] + w * r[k0] * .35, P[-1] + w * r0 * .60 + [0, hl - 1.2 * r0, 0], r0 * .56, r0 * .40))
    allP = np.concatenate([c[0] for c in cols]); R = o["out"] * 1.15 + o["r0"]; S = K.Skin(np.minimum(allP.min(0) - .11, [-R - .06, -.09, -R - .06]), np.maximum(allP.max(0) + .08, [R + .06, .05, R + .06]), .0052)
    for P, r, ph, L in cols:
        for i in range(len(P) - 1): S.cone(P[i], P[i + 1], r[i], r[i + 1], .010)
        S.cone(P[0] - [0, .03, 0], P[3], r[0] * 1.55, r[0] * 1.02, .07)      # each column flares into the crust they share
    for p0, p1, ra, rb in lobes: S.cone(p0, p1, ra, rb, .018)
    for P, r, ph, L in cols: S.cone([0, -.030, 0], [P[0][0] * 1.12, -.034, P[0][2] * 1.12], .060, r[0] * .95, .06)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 4); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    own = np.concatenate([np.full(len(c[0]), k) for k, c in enumerate(cols)]); at = np.concatenate([np.arange(len(c[0])) for c in cols]); j = cKDTree(allP).query(V)[1]; k, i = own[j], at[j]; flute = np.zeros(len(V)); tt = np.zeros(len(V)); end = np.zeros(len(V))
    for c, (P, r, ph, L) in enumerate(cols):      # soft flutes: a crest every 3 to 4 cm round the column; their number changes on the way up, so they split and end
        s = k == c; w = V[s] - P[i[s]]; th = np.arctan2(w[:, 2], w[:, 0]); h = V[s][:, 1]; n = int(round(2 * np.pi * np.median(r) / .037)); wob = .55 * np.sin(h * 7 + ph[0]) + .35 * np.sin(h * 13 + ph[1] + 2 * np.sin(th + ph[4])); mix = np.clip(.5 + 2.2 * np.sin(h * 5.5 + th + ph[2]), 0, 1); f = (1 - mix) * np.cos(n * th + wob) + mix * np.cos((n - 1) * th + wob + ph[3]); flute[s] = f; tt[s] = i[s] / len(P); end[s] = (1 - tt[s]) * L
    fade = np.clip((V[:, 1] - .015) / .05, 0, 1) * np.clip(.55 + end / .05, 0, 1); flute = flute * fade
    for _ in range(3): flute = .5 * flute + .5 * (Wm @ flute)
    V = V + N * (.0055 * flute)[:, None]; V, Wm = K.relax(V, F, 2); N = K.normals(V, F); sky = H.open_water(S, V, N, reach=.30)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky)
    new = np.exp(-(end / .055) ** 1.5); old, live, tip = map(K.srgb, WAYS[way]); a = np.clip(.30 + V[:, 1] / (.30 * o["T"]), 0, 1) * np.clip((sky - .10) / .5, 0, 1) * (.80 + .20 * flute); a = np.clip(a, 0, 1)[:, None]; C = old * (1 - a) + live * a; t = np.clip(.80 * new + .16 * np.clip(flute, 0, 1) * np.clip(tt * 1.5, 0, 1), 0, 1)[:, None]; C = C * (1 - t) + tip * t
    build.info = dict(columns=len(cols), tall_m=[round(float(c[0][-1][1]), 2) for c in cols], size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, N=N, new=new, sky=sky)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a_rose"]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_pillar_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

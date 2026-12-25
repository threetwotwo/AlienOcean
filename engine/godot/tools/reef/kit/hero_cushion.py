#!/usr/bin/env python3
"""hero_cushion.py 0.2.1 (hero corals thread, 25 Dec 2026): a broad, low cushion coral, 1.5 to 1.7 m wide, for the slope nearest the eye, where only small finger corals stood. No stalk and no smooth boulder (those
read as animals, round 57): the lobed brain coral Lobophyllia. Many fleshy lobes, each a big polyp or a short winding row of them, stand side by side on one low mound; each has a puffy pale lip round a deeper
middle, and between them run narrow dark gaps. The lobes keep the size they have on a small colony (6 to 14 cm): they tell the eye how large the cushion is. The mound follows the rock: its rim lies flat on it.
0.2.0: its lobes run down to the stone and its foot widens as it goes down; before, the rim turned under and left a black gap (round 60, both judges).
usage: hero_cushion.py <out dir> <shape_way> <name>      writes <name>.glb and _l1 .. _l4 with their start distances (<name>.json)
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, coral_wear as CW, hero_staghorn as H, hero_export as HE

# mounds: (x, z, half width x, half width z, height), grown into one another; cell = a lobe's width at the rim and on the crown
SHAPES = {"a": dict(seed=5, cell=(.068, .100), mounds=[(0, 0, .56, .50, .27), (.38, .22, .36, .34, .20), (-.36, .24, .32, .30, .17), (-.10, -.36, .34, .28, .18)]),
          "b": dict(seed=17, cell=(.072, .108), mounds=[(0, 0, .48, .46, .30), (-.36, -.12, .34, .36, .19), (.30, -.28, .32, .30, .21), (.24, .34, .34, .28, .15)])}
WAYS = {"rose": ("#5e2150", "#c9587f", "#f3b0ba"), "salmon": ("#6b2a3c", "#cf6a62", "#f6bd9f")}
H_, TALL, GAP = .0062, .058, -.007
LEVELS = ((0.0, 24000), (4.0, 17000), (8.0, 5600), (14.0, 1700), (25.0, 500))

def build(shape, way):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); M = o["mounds"]; lo = [min(m[0] - m[2] for m in M) - .16, -.24, min(m[1] - m[3] for m in M) - .16]; hi = [max(m[0] + m[2] for m in M) + .16, max(m[4] for m in M) + .16, max(m[1] + m[3] for m in M) + .16]
    S = K.Skin(lo, hi, H_); A = S.axes([0, 0, 0], S.D.shape); al = np.s_[:, :, :]; ph = g.uniform(0, 6.28, 8)
    for i, (x, z, a, b, h) in enumerate(M):
        th = np.arctan2(A[2] - z, A[0] - x); w = 1 + .07 * np.cos(3 * th + ph[i]) + .05 * np.cos(5 * th + ph[i + 4]); q = np.sqrt(((A[0] - x) / (a * w)) ** 2 + ((A[2] - z) / (b * w)) ** 2); down = np.clip(-A[1] / .20, 0, 1); q = q / (1 + (.13 + .05 * np.sin(9 * th + ph[i])) * down); y = np.maximum(A[1], 0) / h
        S.join(al, ((np.sqrt(q ** 2.4 + abs(y) ** 2) - 1) * min(a, b, h) * .9).astype(np.float32), .07)
    V, F = S.mesh(); T = max(m[4] for m in M); Q = V[g.choice(len(V), 16000)]; Q = Q[(Q[:, 1] > -.19) & (Q[:, 1] < 9)]; P, z_ = [], []
    cell = (o["cell"][0] + (o["cell"][1] - o["cell"][0]) * np.clip(Q[:, 1] / T, 0, 1)) * np.exp(g.uniform(-.28, .24, len(Q)))
    for p, c in zip(Q, cell):
        if not P or (np.linalg.norm(np.array(P) - p, axis=1) > .44 * (np.array(z_) + c)).all(): P.append(p); z_.append(c)
    P = np.array(P); z_ = np.array(z_); grp = np.arange(len(P)); T3 = cKDTree(P)      # a lobe is one polyp, or two or three in a row that never parted
    for i in g.permutation(len(P)):
        if g.random() < .72 and grp[i] == i and (grp == i).sum() == 1:
            j = i
            for _ in range(int(g.integers(1, 5))):
                n = [k for k in T3.query(P[j], k=5)[1][1:] if (grp == grp[k]).sum() == 1 and grp[k] != grp[i]]
                if not n: break
                j = n[0]; grp[j] = i
    tall = g.uniform(.62, 1.38, len(P))[grp]; hue = g.uniform(-1, 1, len(P))[grp]
    def border(U):      # -> how far a point lies inside its lobe (m), and which lobe
        d, m = T3.query(U, k=9); c = P[m]; far = (d ** 2 - d[:, :1] ** 2) / (2 * np.linalg.norm(c - c[:, :1], axis=2) + 1e-6); far[grp[m] == grp[m[:, :1]]] = 9; return -.010 * np.log(np.exp(-np.minimum(far, .5) / .010).sum(1) + 1e-12), m[:, 0]      # (a soft smallest: where three lobes meet the corners go round, else the cushion reads as cracked mud)
    bend = lambda U: U + .017 * np.c_[CW.noise(U, .085, np.random.default_rng(1), 1), CW.noise(U, .085, np.random.default_rng(2), 1), CW.noise(U, .085, np.random.default_rng(3), 1)]
    k = np.flatnonzero((S.D.ravel() < .115) & (S.D.ravel() > -.03)); U = np.c_[A[0].ravel()[k], A[1].ravel()[k], A[2].ravel()[k]]; b, m = border(bend(U)); lift = np.clip((U[:, 1] + .20) / .10, 0, 1)
    s = np.clip((b - GAP) / .024, 0, 1); rise = np.sqrt(np.clip(1 - (1 - s) ** 2.2, 0, 1)) - .55 * (lambda t: t * t * (3 - 2 * t))(np.clip((b - .010) / .022, 0, 1))      # steep flanks, a thick round lip, a deep dish
    D = S.D.ravel().copy(); D[k] -= (TALL * tall[m] * rise * lift).astype(np.float32); S.D = D.reshape(S.D.shape); S.D = np.maximum(S.D, -(A[1] + .20)).astype(np.float32)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 4); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    b, m = border(bend(V)); sky = H.open_water(S, V, N, .10)
    for _ in range(3): sky = .5 * sky + .5 * (Wm @ sky)
    lip = np.exp(-((b - .008) / .009) ** 2) * np.clip(sky * 1.6 - .5, 0, 1); mid = np.clip((b - .013) / .018, 0, 1); up = np.clip(V[:, 1] / T, 0, 1)
    v = np.clip((.04 + 1.0 * np.clip((sky - .22) / .55, 0, 1) ** 1.3) * (.80 + .20 * up) * (1 - .62 * mid) + .06 * CW.noise(V, .30, g, 2) + .05 * hue[m], 0, 1)[:, None]
    heart, live, tip = map(K.srgb, WAYS[way]); C = heart * (1 - v) * (.28 + .72 * v) + live * v; q = (.80 * lip * (.55 + .45 * up))[:, None]; C = C * (1 - q) + tip * q; C = C * (1 + .10 * hue[m])[:, None]
    old = np.clip((-.13 - V[:, 1]) / .05, 0, 1)[:, None]; C = np.clip(C * (1 - old) + K.srgb("#8f8276") * (.35 + .45 * sky[:, None]) * old, 0, 1)
    build.info = dict(lobes=len(np.unique(grp)), polyps=len(P), size=np.ptp(V, axis=0).round(2).tolist()); return V, F, N, C, np.clip(sky * 1.3, 0, 1) * (1 - old[:, 0])

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); V, F, N, C, live = build(*sw.split("_")); print("CUSHION", len(F), build.info); T = cKDTree(V); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); rep = {}
    for l, (at, tris) in enumerate(LEVELS):
        v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=5)[:2]; v = v.astype(float); i = T.query(v, k=3 if l < 2 else 10)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; c = C[i].mean(1); d = max(at, 1.4)
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, HE.hulls(V, 8) if not l else None, *((np.c_[np.full(len(v), .009), 1 + np.clip(.55 * live[i[:, 0]], .02, .9)], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)

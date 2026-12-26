#!/usr/bin/env python3
"""hero_boulder.py 0.1.0 (hero corals thread, 25 Dec 2026): one great smooth boulder coral, 2.5 m wide (massive Porites): the rest between crowds of small fingers. Until now a dome of 0.55 m stood in for it at 3 times
its size, star cups, foot and all. An old massive colony grows as one body whose surface swells into broad lobes; those that meet close to a narrow valley, the ones at the foot run out over the sand as a low
skirt with shade beneath. Its star cups keep the width they have on a small colony: a great coral has more of them, never larger ones.
usage: hero_boulder.py <out dir> <shape_way> <name>      writes <name>.glb and _l1 .. _l4 with their start distances (<name>.json)
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, coral_wear as CW, hero_staghorn as H, hero_export as HE

# R half widths (x, z) and T height of the body; lobe = half width of its swellings low and high on it; head = lesser bodies grown together with it (x, z, share of its size)
SHAPES = {"a": dict(seed=21, R=(.94, .90), T=1.16, lobe=(.25, .44), head=[(.86, .30, .62), (-.62, .56, .44)]),
          "b": dict(seed=34, R=(.84, .78), T=1.04, lobe=(.24, .42), head=[(-.86, .16, .72), (.72, .44, .52)]),
          "c": dict(seed=71, R=(.98, .86), T=1.30, lobe=(.25, .40), head=[(-.80, .42, .54), (.78, -.24, .66)])}
WAYS = {"violet": ("#5a4a9c", "#9384d2", "#b6a9ea"), "mint": ("#3f8069", "#86c49f", "#b4e2bf"), "ochre": ("#7c4816", "#d3953f", "#efc67e")}
H_, CUP, NEAR = .0125, .015, 2.6
LEVELS = ((0.0, 40000), (6.0, 13000), (12.0, 4000), (20.0, 1300), (32.0, 420))

def build(shape, way):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); Rx, Rz = o["R"]; T = o["T"]; hi_ = lambda s: 1.75 * s
    S = K.Skin([-hi_(Rx), -.30, -hi_(Rz)], [hi_(Rx), T * 1.35, hi_(Rz)], H_); A = S.axes([0, 0, 0], S.D.shape); al = np.s_[:, :, :]
    ph = g.uniform(0, 6.28, (3, 3)); W = [A[i] + .035 * np.sin(3.1 * A[(i + 1) % 3] + ph[i, 0]) + .020 * np.sin(6.7 * A[(i + 2) % 3] + ph[i, 1]) for i in range(3)]      # a slow bend of space: no lobe is a ball
    bodies = [(np.zeros(3), np.array([Rx, T, Rz]))] + [(np.array([x, 0, z]), np.array([Rx * s, T * s * 1.05, Rz * s])) for x, z, s in o["head"]]
    def body(c, r, k=.80):      # widest a third of the way up
        q0 = np.sqrt(((W[0] - c[0]) / r[0]) ** 2 + ((W[2] - c[2]) / r[2]) ** 2); y = W[1] / r[1]; v = np.where(y > .30, (y - .30) / .70, (.30 - y) / .66); return ((np.sqrt(q0 ** 2 + v ** 2) - 1) * r.min() * k).astype(np.float32)
    for c, r in bodies: S.join(al, body(c, r * [.90, .90, .90]), .07)
    S.D = np.maximum(S.D, -(A[1] + .24)).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 8)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]
    N = K.normals(V, F); M = V * [1, .74, 1]; Q = g.choice(len(V), 9000); Q = Q[V[Q, 1] > .0]; P = []      # lobes hang down the flanks like folds of heavy cloth: they grow down as the colony widens, so along the height they are a third longer
    for i in Q:      # each takes the room its size asks for: broad above, where the light is, narrow and crowded at the foot
        u = np.clip(V[i, 1] / T, 0, 1); r = (o["lobe"][0] + (o["lobe"][1] - o["lobe"][0]) * u ** .8) * np.exp(g.uniform(-.50, .28))
        if all(np.linalg.norm(M[i] - p) > .56 * (r + s) for p, s in P): P.append((M[i], r))
    rad = np.array([r for _, r in P]); U = M + .045 * np.c_[CW.noise(V, .42, g, 2), CW.noise(V, .42, g, 2), CW.noise(V, .42, g, 2)]; d, m = cKDTree(np.array([p for p, _ in P])).query(U, k=7); tall = g.uniform(.65, 1.25, len(P))
    q = (1 - (d / (.98 * rad[m])) ** 2) * (.55 + .45 * tall[m]); w = np.exp((q - q.max(1, keepdims=True)) / .055); w /= w.sum(1, keepdims=True); q = np.clip((q * w).sum(1), 0, 1); w = np.exp(-(d / (.8 * rad[m])) ** 2); size = (rad[m] * w).sum(1) / (w.sum(1) + 1e-9); deep = np.clip(.80 + .50 * CW.noise(V, .55, g, 2), .38, 1); fold = 1 - (1 - q ** .62) * deep; f = np.clip((V[:, 1] + .02) / .14, 0, 1); f = f * f * (3 - 2 * f)      # a round shoulder that falls steeply into a narrow valley
    Q = V[g.choice(len(V), 7000)]; B = []      # lesser knobs in loose groups on some lobes, none on others: lumps of one size side by side read as a quilt
    for p, k, z in zip(Q, CW.noise(Q, .60, g, 2), np.exp(g.uniform(np.log(.07), np.log(.15), len(Q)))):
        if k > .38 and p[1] > .10 and all(np.linalg.norm(p - b) > .80 * (z + y) for b, y in B): B.append((p, z))
    e, i = cKDTree(np.array([b for b, _ in B])).query(U / [1, .74, 1], k=4); z = np.array([y for _, y in B])[i]; knob = (np.clip(1 - (e / (1.15 * z)) ** 2, 0, 1) ** 1.3 * z / .12).max(1)
    V = V + N * ((.50 * size * fold - .08) * f + .030 * knob * f + (.010 * CW.noise(V, .24, g, 2) + .0035 * CW.noise(V, .09, g, 1)) * f)[:, None]; V, Wm = K.relax(V, F, 6); N = K.normals(V, F)      # low swellings of a hand's width: it is alive, not blown glass
    # old wounds: one low on a side, one where a valley silted up
    low = np.flatnonzero((V[:, 1] > .06 * T) & (V[:, 1] < .32 * T) & (N[:, 1] > -.2)); gone = CW.patches(V, N, [(V[g.choice(low)], g.uniform(.13, .20)), (V[g.choice(low)], g.uniform(.09, .14))], g, .10, .45); V, N, gone = CW.erode(V, F, N, gone, .012, .006, Wm, g)
    sky = H.open_water(S, V, N, .42)
    for _ in range(8): sky = .5 * sky + .5 * (Wm @ sky)
    crown = np.clip(.04 + .92 * fold ** 1.9 + .16 * np.clip(knob, 0, 1), 0, 1) * (.40 + .60 * np.clip(sky * 1.25, 0, 1)); up = np.clip(V[:, 1] / T, 0, 1); v = np.clip(crown * (.66 + .40 * up) + .14 * CW.noise(V, .30, g, 2), 0, 1)[:, None]
    heart, live, tip = map(K.srgb, WAYS[way]); C = heart * (1 - v) * (.34 + .66 * v) + live * v; w = (np.clip((v[:, 0] - .62) / .38, 0, 1) * .55 * np.clip(N[:, 1] + .35, 0, 1))[:, None]; C = C * (1 - w) + tip * w
    C = CW.paint(np.clip(C, 0, 1), gone, V, N, g); old = np.clip(1 - (V[:, 1] + .02) / .07, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.40 + .45 * sky[:, None]) * old
    build.info = dict(lobes=len(P), knobs=len(B), size=np.ptp(V, axis=0).round(2).tolist()); return V, F, N, C, v[:, 0] * (1 - gone) * (1 - old[:, 0])

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); V, F, N, C, live = build(*sw.split("_")); print("BOULDER", len(F), build.info); T = cKDTree(V); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); rep = {}
    for l, (at, tris) in enumerate(LEVELS):
        v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=4)[:2]; v = v.astype(float); i = T.query(v, k=3 if l < 2 else 10)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; c = C[i].mean(1); r = np.clip(.15 + 1.1 * live[i[:, 0]], .02, .98); d = max(at, 1.8)
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, HE.hulls(V, 10) if not l else None, *((np.c_[np.full(len(v), CUP), 3 + .85 * r], np.c_[np.full(len(v), NEAR), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)

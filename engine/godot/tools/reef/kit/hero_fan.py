#!/usr/bin/env python3
"""hero_fan.py 0.7.0 (hero corals thread, 22 Dec 2026): the big sea fan, redone from scratch: a lace, not a paddle and not a tree.
Grown as a net in one gently cupped sheet across the current: openings share the room (longer on the way out than across), what the net gathers runs home along few ways, and those become ribs as thick
as the lace they carry (pipe model). Ribs come first: a net without them reads as trellis, and fine twigs alone read as wire (22 Dec). A bigger fan is grown larger, never blown up.
Foot, water and tones are the kit's. A shape with a number behind a dot (f.2) is another colony of the kind with a life of its own: broken, bitten, regrown (coral_wear.py).
usage: hero_fan.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import Voronoi, cKDTree
import coral_kit as K, coral_wear as CW, hero_staghorn as H

STEP = .010      # growth step (m)
# W half width, T height, mesh = free water between twigs, tw = half width of a twig, cup = how far the sides bend to the current (share of W), h = skin grid, closed = share of the net's cross ties that grow shut (1), fine = how much thinner the rim's twigs are (.34), ease = how far a branch straightens (8), seed
SHAPES = {"a": dict(W=.46, T=.92, mesh=.047, tw=.0054, cup=.22, h=.0030, seed=3), "b": dict(W=.40, T=.74, mesh=.047, tw=.0054, cup=.28, h=.0030, seed=12), "big": dict(W=.95, T=1.95, mesh=.072, tw=.0068, cup=.20, h=.0038, seed=7),
          "c": dict(W=.48, T=.90, mesh=.036, tw=.0050, cup=.24, h=.0028, seed=21, closed=.22, ease=22, fine=.12),
          "tall": dict(W=1.18, T=2.50, mesh=.054, tw=.0060, cup=.17, h=.0036, seed=5, even=3, closed=.72, ease=10, fine=.34, rib=.025)}      # tall: for places over 1.5 times the small ones. Blown up, a small net has openings as wide as a hand and reads as chain-link fence; here the crown is bigger and the openings are not (calm garden, 24 Dec). even = rounds in which the openings share the room: few leave the cross ties at uneven angles      # c: a whip-like fan, many thin branches and few closed openings
WAYS = {"rose": ("#ae34a4", "#ee64d2", "#ffb8ee"), "orange": ("#c24a2c", "#fb8a3c", "#ffd08c"), "red": ("#8a1622", "#c8222f", "#ee6a58"), "coral": ("#9a2c3c", "#e05258", "#ffab98"), "pink": ("#b2446f", "#ec7da0", "#ffb9ca"), "lavender": ("#7450b4", "#ad8cea", "#dcc8fb"), "violet": ("#8f66d6", "#c4a2ff", "#f0e4ff")}      # red is for 6 m of water; in 1 to 2 m the sun is still red and it goes flat and neon, so the lagoon wears coral (23 Dec)

def grow(W, T, mesh, seed, out=0., even=9):      # out = how much further a coarse net reaches, so its outer twigs stand on the same rim
    g = np.random.default_rng(seed); ph = g.uniform(0, 6.28, 3); y0 = .15 * T; c = np.array([.05 * W, .55 * T])      # the crown: rounder on one side, two or three soft lobes
    def edge(p):      # 0 in the middle, 1 on the rim
        x, y = (p[:, 0] - c[0]) / W, (p[:, 1] - c[1]) / (.47 * T); a = np.arctan2(y, x); return np.hypot(x, y) / (.93 + .055 * np.cos(3 * a + ph[0]) + .035 * np.cos(5 * a + ph[1]))
    O, R0, LONG = np.array([0, -.12 * T]), .67 * T, 2.1      # openings are longer along the way out than across it
    to = lambda p: np.c_[np.arctan2(p[:, 0], p[:, 1] - O[1]) * R0, np.hypot(p[:, 0], p[:, 1] - O[1]) / LONG]; back = lambda q: np.c_[q[:, 1] * LONG * np.sin(q[:, 0] / R0), O[1] + q[:, 1] * LONG * np.cos(q[:, 0] / R0)]
    D = np.c_[g.uniform(-1.3 * W, 1.3 * W, 60000), g.uniform(0, 1.15 * T, 60000)]; e = edge(D); D = D[e < 1.12 + 2 * out]; n = int(np.pi * W * .47 * T / mesh ** 2 * (1.12 + 2 * out) ** 2); D = to(D); A = D[g.choice(len(D), n, False)]
    for _ in range(even): k = cKDTree(A).query(D)[1]; m = np.bincount(k, minlength=n); A = np.c_[np.bincount(k, D[:, 0], n), np.bincount(k, D[:, 1], n)] / np.maximum(m, 1)[:, None]      # openings share the room, as a net under one current does
    vo = Voronoi(A); Q = back(vo.vertices); ok = np.isfinite(Q).all(1) & (np.abs(vo.vertices).max(1) < 9 * T); ok[ok] = edge(Q[ok]) < 1 + out; E = np.array([e for e in vo.ridge_vertices if min(e) >= 0 and ok[e[0]] and ok[e[1]]])
    deg = np.bincount(E.ravel(), minlength=len(Q)); low = (deg == 1) & (Q[:, 1] < .42 * T); E = E[~low[E].any(1)]      # no loose ends hang under the crown
    E = E[np.linalg.norm(Q[E[:, 0]] - Q[E[:, 1]], axis=1) > 1e-6]; u, inv = np.unique(E, return_inverse=True); E = inv.reshape(-1, 2); Q = Q[u]; Q = np.r_[Q, [[0, y0]]]; f = len(Q) - 1; low = np.argsort(np.linalg.norm(Q[:-1] - Q[f], axis=1))
    root = [low[0]]      # the stem parts into a few ribs that spread
    for i in low[:90]:
        d = Q[i] - Q[f]; a = np.arctan2(d[0], d[1])
        if np.linalg.norm(d) < .22 * T and all(abs(a - np.arctan2(*(Q[j] - Q[f]))) > .30 for j in root): root.append(i)
    E = np.r_[E, [[f, i] for i in root]]; w = np.zeros(len(E)); lap = lambda q: np.linalg.norm(q[E[:, 0]] - q[E[:, 1]], axis=1)
    for it in range(7):      # flow keeps to the ways that already carry it, so a few of them become ribs; a rib under pull runs straight
        L = lap(Q); d = Q[E[:, 1]] - Q[E[:, 0]]; m = .5 * (Q[E[:, 1]] + Q[E[:, 0]]) - [0, .3 * y0]; off = 1 - np.abs((d * m).sum(1)) / (L * np.linalg.norm(m, axis=1) + 1e-9); cost = L * (1 + 2.5 * off) / (1 + 30 * w / (w.max() + 1e-9)) ** .5; dist, pre = dijkstra(csr_matrix((cost, (E[:, 0], E[:, 1])), (len(Q),) * 2), False, f, True); order = np.argsort(dist); order = order[np.isfinite(dist[order])]; ld = np.zeros(len(Q))
        for i in order[:0:-1]: ld[i] += np.linalg.norm(Q[i] - Q[pre[i]]) + .5 * mesh; ld[pre[i]] += ld[i]
        w = np.where(pre[E[:, 0]] == E[:, 1], ld[E[:, 0]], np.where(pre[E[:, 1]] == E[:, 0], ld[E[:, 1]], 0)); t = .25 + (w / w.max()) ** .5 * 6; M = np.zeros_like(Q); mm = np.zeros(len(Q)); fr = np.bincount(E.ravel(), minlength=len(Q)) > 1; fr[f] = False
        for a, b in ((0, 1), (1, 0)): np.add.at(M, E[:, a], t[:, None] * Q[E[:, b]]); np.add.at(mm, E[:, a], t)
        rim = np.clip((edge(Q) - .8) / .2, 0, 1); Q[fr] += ((M[fr] / mm[fr][:, None]) - Q[fr]) * (.45 * (1 - .7 * rim[fr]))[:, None]
    P = [np.array([0, -.03])]; par = [-1]
    while P[-1][1] < y0 - STEP: P.append(P[-1] + [STEP * .12 * np.sin(len(P) * .35), STEP]); par.append(len(P) - 2)
    at = {f: len(P) - 1}
    for i in order[1:]:
        a = at[pre[i]]; k = max(1, int(round(np.linalg.norm(Q[i] - Q[pre[i]]) / STEP))); s0 = P[a]
        for j in range(1, k + 1): P.append(s0 + (Q[i] - s0) * j / k); par.append(a if j == 1 else len(P) - 2)
        at[i] = len(P) - 1
    P = np.array(P); par = np.array(par); load = np.zeros(len(P))
    for i in range(len(P) - 1, 0, -1): load[i] += STEP; load[par[i]] += load[i]
    joins = [(at[a], at[b]) for a, b in E if a in at and b in at and pre[a] != b and pre[b] != a]
    return P, par, load, np.maximum(1 - edge(P), 0) * .5 * T, np.zeros(len(P), bool), joins, np.bincount(par[1:], minlength=len(P))

def build(shape, way="rose", seat="t0", coarse=1):      # seat t90: on a wall facing +x; the fan stands out from it and rises, edge to the wall. coarse = the same crown with openings and twigs this many times larger: only its lines (the far levels)
    shape, life = CW.life(shape); o = SHAPES[shape]; lg = CW.rng(o, life); sway = np.zeros(4)
    if life: o = {**o, "seed": o["seed"] + 100 * life, "W": o["W"] * lg.uniform(.86, 1.12), "T": o["T"] * lg.uniform(.86, 1.08), "cup": o["cup"] * lg.uniform(.6, 1.7), "closed": min(o.get("closed", 1), .97) * lg.uniform(.86, 1)}; sway = lg.uniform(-1, 1, 4)      # another fan, and what its life did to it (coral_wear.py)
    W, T, TWIG = o["W"], o["T"], o["tw"] * coarse; P, par, load, top, drop, joins, kids = grow(W, T, o["mesh"] * coarse, o["seed"], .22 * (coarse - 1) * o["mesh"] / W, o.get("even", 9)); g = np.random.default_rng(o["seed"] + 1); torn = []
    if life: rip, torn = CW.tear(P, par, W, T, lg, int(lg.integers(2, 4))); drop = drop | rip; joins = [(i, j) for i, j in joins if not (rip[i] or rip[j])]
    bend = lambda p: np.c_[p[:, 0], p[:, 1], o["cup"] * W * ((p[:, 0] / W) ** 2 - .25 * (p[:, 1] / T)) * np.clip(p[:, 1] / (.3 * T), 0, 1) + .012 * np.sin(p[:, 0] * 9 + p[:, 1] * 5)] + (np.c_[.10 * sway[0] * p[:, 1] ** 2 / T, 0 * p[:, 0], .35 * sway[1] * p[:, 0] * p[:, 1] / T + .05 * W * np.sin(p[:, 0] / W * 3 + 3 * sway[2])] * np.clip(p[:, 1:2] / (.3 * T), 0, 1) if life else 0)
    if o.get("closed", 1) < 1: joins = [e for e in joins if g.random() < o["closed"]]; ends = {k for e in joins for k in e}; drop = drop.copy(); reach = np.zeros(len(P))
    if o.get("closed", 1) < 1:      # a side twig shorter than 3 cm is a bump on its branch, not a twig
        for i in range(len(P) - 1, 0, -1): reach[par[i]] = max(reach[par[i]], 9 if par[i] in ends else 0, (9 if i in ends else reach[i]) + STEP)
        for i in range(1, len(P)): drop[i] = drop[par[i]] or (kids[par[i]] > 1 and i not in ends and reach[i] + STEP < .030)
    main = np.full(len(P), -1)      # a living twig bends, it has no corners: each point eases toward the middle of its own line (forks and ends stay)
    for i in range(1, len(P)):
        if not drop[i] and (main[par[i]] < 0 or load[i] > load[main[par[i]]]): main[par[i]] = i
    k = np.flatnonzero((main >= 0) & (par >= 0) & ~drop); P = P.copy()
    for _ in range(o.get("ease", 8)): P[k] = .5 * P[k] + .25 * (P[par[k]] + P[main[k]])
    tilt = int(seat[1:]); up = K.tip(tilt)[:, 1]; lines = []    # the twigs' own lines, for the far levels (hero_far.py)
    r = np.clip(TWIG * (load / .14) ** .42, TWIG, o.get("rib", .024 * (T / .9) ** .5)) * (1 - o.get("fine", .34) * np.exp(-top / (.10 * T)));      # finest at the rim
    Q = bend(P); TR = K.tip(tilt * .68)
    if tilt:      # what would touch the wall never grew
        Q = Q @ TR.T; drop = drop.copy()
        for i in range(1, len(P)): drop[i] |= drop[par[i]] or (Q[i] @ up < .03 and np.linalg.norm(Q[i]) > .12)
        joins = [(i, j) for i, j in joins if not (drop[i] or drop[j])]
    curves = []
    for i, j in joins:      # a join carries the twig's own direction on and lands softly
        c = Q[i] + (Q[i] - Q[par[i]]) * (.25 * np.linalg.norm(Q[j] - Q[i]) / (np.linalg.norm(Q[i] - Q[par[i]]) + 1e-9)); u = np.linspace(0, 1, 5)[:, None]; B = (1 - u) ** 2 * Q[i] + 2 * u * (1 - u) * c + u ** 2 * Q[j]
        curves.append(B); lines.append((B, np.full(5, TWIG)))
    for i in range(1, len(P)):
        if drop[i] or main[par[i]] == i and par[i] > 0: continue
        c = [par[i], i]
        while main[c[-1]] >= 0: c.append(main[c[-1]])
        lines.append((Q[c], np.minimum(r[c], r[i] * 1.2)))
    if coarse != 1: return lines
    F = .080 * (T / .9) ** .5; S = K.Skin(np.minimum(Q[~drop].min(0) - .03, [-1.9 * F, -.06 if not tilt else -1.9 * F, -1.9 * F]), np.maximum(Q[~drop].max(0) + .03, [1.9 * F, .05 if not tilt else 1.9 * F, 1.9 * F]), o["h"])
    for i in range(1, len(P)):
        if not drop[i]: S.cone(Q[par[i]], Q[i], min(r[par[i]], r[i] * 1.2), r[i], .005)
    for B in curves:
        for a, b in zip(B[:-1], B[1:]): S.cone(a, b, TWIG, TWIG, TWIG * 1.3)
    held = {k for e in joins for k in e}
    for q in [q for q in np.flatnonzero((kids == 0) & ~drop) if q not in held]: S.cone(Q[q], Q[q], *([TWIG * 1.2] * 2 if o.get("closed", 1) == 1 else [r[q] * 1.15] * 2), .009)
    MF = K.tip(tilt); S.cone(MF @ [0, -.03, 0], Q[8] + .02 * TR[:, 1], r[1] * 1.7, r[1] * 1.0, .03)
    for k in range(6): a = 2 * np.pi * (k + g.uniform(-.3, .3)) / 6; S.cone(MF @ [0, -.012, 0], MF @ [np.cos(a) * F * g.uniform(1.0, 1.6), -.034, np.sin(a) * F * g.uniform(1.0, 1.6)], F * .42, .016, .035)
    if tilt: X = S.axes([0, 0, 0], S.D.shape); S.D = np.maximum(S.D, -(sum(X[i] * up[i] for i in range(3)) + .062 * F / .080)).astype(np.float32)      # nothing goes deeper into the wall than a level foot goes into the ground
    V, G = S.mesh(); V, G = K.biggest(V, G); V, Wm = K.relax(V, G, 14); N = K.normals(V, G)
    if ((V[G[:, 0]] * np.cross(V[G[:, 1]], V[G[:, 2]])).sum() < 0): G = G[:, ::-1]; N = K.normals(V, G)
    live_ = np.flatnonzero(~drop); j = live_[cKDTree(Q[live_]).query(V)[1]]; fine = 1 - np.clip((r[j] - TWIG) / (.020 - TWIG), 0, 1); hgt = np.clip(V @ TR[:, 1] / T, 0, 1); new = np.exp(-(top[j] / .05) ** 1.3)
    for _ in range(4): fine = .5 * fine + .5 * (Wm @ fine); new = .5 * new + .5 * (Wm @ new)
    rib, live, tip = map(K.srgb, WAYS[way]); a = np.clip(.25 + .55 * fine + .35 * hgt, 0, 1)[:, None]; C = rib * (1 - a) + live * a; t = (np.clip(.20 * hgt + .60 * new * np.clip(hgt * 2 - .3, 0, 1), 0, 1))[:, None]; C = C * (1 - t) + tip * t; ramp = .5 * np.reshape(a, (-1, 1)) * (1 - t) + t
    if life and coarse == 1:      # round a tear the bare twigs carry turf and crust
        gone = CW.patches(V, N, [(bend(c[None])[0] @ TR.T if tilt else bend(c[None])[0], w * 1.25) for c, w in torn], lg, .10, .45); V, N, gone = CW.erode(V, G, N, gone, -.0010, 0, Wm, lg); C = CW.paint(C, .85 * gone, V, N, lg); new = new * (1 - gone)
    else: gone = np.zeros(len(V))
    build.seat = up; build.skel = lines; build.info = dict(nodes=len(P), joins=len(joins), lace_m=round(float((~drop).sum() * STEP), 1), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=G, C=C, ramp=ramp, N=N, new=new, gone=gone, sky=np.ones(len(V)))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a_rose"]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_fan_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

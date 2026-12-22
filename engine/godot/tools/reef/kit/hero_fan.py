#!/usr/bin/env python3
"""hero_fan.py 0.2.0 (hero corals thread, 22 Dec 2026): the big sea fan, redone from scratch: a lace, not a paddle and not a tree.
Grown the way a gorgonian grows: in one gently cupped sheet across the current, twigs reach for free water; where a twig's end meets a neighbour they join, which makes the net; a rib is as thick as
the lace it carries (pipe model), so a clear stem and a few ribs hold thousands of fine twigs. A bigger fan is grown larger with the SAME twigs, never blown up (a fan scaled to 2.5 m read as tree branches).
Foot, water and tones are the kit's. usage: hero_fan.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, hero_staghorn as H

TWIG, STEP = .0044, .010      # half width of a twig, growth step (m)
# W half width, T height, mesh = free water between twigs, cup = how far the sides bend to the current (share of W), h = skin grid, seed
SHAPES = {"a": dict(W=.46, T=.92, mesh=.027, cup=.22, h=.0030, seed=3), "b": dict(W=.40, T=.74, mesh=.027, cup=.28, h=.0030, seed=12), "big": dict(W=.95, T=1.95, mesh=.036, cup=.20, h=.0038, seed=7)}
WAYS = {"rose": ("#b23a74", "#f2719b", "#ffc6cf"), "orange": ("#c24a2c", "#fb8a3c", "#ffd08c"), "violet": ("#6b46ad", "#ac86f0", "#e8d9ff")}

def grow(W, T, mesh, seed):
    g = np.random.default_rng(seed); ph = g.uniform(0, 6.28, 3); y0 = .16 * T      # the crown: rounder on one side, two or three soft lobes
    n = int(9.0 * W * T / mesh ** 2 * 1.6); A = np.c_[g.uniform(-1.1 * W, 1.1 * W, n), g.uniform(y0, T * 1.02, n)]; c = np.array([.06 * W, .53 * T]); a = np.arctan2((A[:, 1] - c[1]) / (.50 * T), (A[:, 0] - c[0]) / W); r = np.hypot((A[:, 0] - c[0]) / W, (A[:, 1] - c[1]) / (.50 * T))
    A = A[r < .90 + .06 * np.cos(3 * a + ph[0]) + .045 * np.cos(5 * a + ph[1]) + .03 * np.cos(9 * a + ph[2])]; N = [np.array([0., -.03])]; par = [-1]
    while N[-1][1] < y0 * .9: N.append(N[-1] + [STEP * .12 * np.sin(len(N) * .35), STEP]); par.append(len(N) - 2)
    alive = np.ones(len(A), bool)
    for _ in range(900):
        P = np.array(N); m, j = cKDTree(P).query(A); alive &= m > mesh * .50; near = alive & (m < mesh * 4)
        if not near.any(): break
        k = j[near]; v = A[near] - P[k]; v /= np.linalg.norm(v, axis=1)[:, None] + 1e-9; S = np.zeros_like(P); np.add.at(S, k, v); add = []
        for i in np.unique(k):
            back = P[i] - P[par[i]] if par[i] >= 0 else np.array([0, 1.]); v = K.unit(S[i]) + .55 * back / (np.linalg.norm(back) + 1e-9) + .10 * K.unit(P[i] - [0, 0]) + g.normal(size=2) * .16; q = P[i] + STEP * K.unit(v); add.append((q, i))
        T_ = cKDTree(P); new = 0
        for q, i in add:
            if T_.query(q)[0] > STEP * .72: N.append(q); par.append(int(i)); new += 1
        if not new: break
    P = np.array(N); par = np.array(par); kids = np.bincount(par[1:], minlength=len(P)); load = np.zeros(len(P)); top = np.zeros(len(P))
    for i in range(len(P) - 1, 0, -1): load[i] += STEP; load[par[i]] += load[i]; top[par[i]] = max(top[par[i]], top[i] + STEP)
    drop = np.zeros(len(P), bool)      # a side twig that never got two steps out is no stub
    for i in range(1, len(P)): drop[i] = drop[par[i]] or (kids[par[i]] > 1 and top[i] < STEP * 1.5 and kids[i] == 0)
    joins = []; T_ = cKDTree(P)      # ends that reached a neighbour grow into it
    for i in np.flatnonzero((kids == 0) & ~drop):
        d = P[i] - P[par[i]]; best = None
        for q in T_.query_ball_point(P[i], mesh * 1.35):
            v = P[q] - P[i]; L = np.linalg.norm(v)
            if drop[q] or L < STEP * 1.3 or (v @ d) / (L * np.linalg.norm(d)) < -.1: continue
            u = i
            for _ in range(14): u = par[u] if par[u] >= 0 else u
            w = q
            for _ in range(14): w = par[w] if par[w] >= 0 else w
            if u == w: continue
            if best is None or L < best[0]: best = (L, q)
        if best and g.random() < .92: joins.append((i, best[1]))
    return P, par, load, top, drop, joins, kids

def build(shape, way="rose", seat="t0"):      # seat t90: on a wall facing +x; the fan stands out from it and rises, edge to the wall
    o = SHAPES[shape]; W, T = o["W"], o["T"]; P, par, load, top, drop, joins, kids = grow(W, T, o["mesh"], o["seed"]); g = np.random.default_rng(o["seed"] + 1)
    bend = lambda p: np.c_[p[:, 0], p[:, 1], o["cup"] * W * ((p[:, 0] / W) ** 2 - .25 * (p[:, 1] / T)) * np.clip(p[:, 1] / (.3 * T), 0, 1) + .012 * np.sin(p[:, 0] * 9 + p[:, 1] * 5)]
    main = np.full(len(P), -1)      # a living twig bends, it has no corners: each point eases toward the middle of its own line (forks and ends stay)
    for i in range(1, len(P)):
        if not drop[i] and (main[par[i]] < 0 or load[i] > load[main[par[i]]]): main[par[i]] = i
    k = np.flatnonzero((main >= 0) & (par >= 0) & ~drop); P = P.copy()
    for _ in range(8): P[k] = .5 * P[k] + .25 * (P[par[k]] + P[main[k]])
    tilt = int(seat[1:]); up = K.tip(tilt)[:, 1]; lines = []    # the twigs' own lines, for the far levels (hero_far.py)
    r = np.clip(TWIG * (load / .16) ** .40, TWIG, .021 * (T / .9) ** .5); Q = bend(P); TR = K.tip(tilt * .68)
    if tilt:      # what would touch the wall never grew
        Q = Q @ TR.T; drop = drop.copy()
        for i in range(1, len(P)): drop[i] |= drop[par[i]] or (Q[i] @ up < .03 and np.linalg.norm(Q[i]) > .12)
        joins = [(i, j) for i, j in joins if not (drop[i] or drop[j])]
    F = .080 * (T / .9) ** .5; S = K.Skin(np.minimum(Q[~drop].min(0) - .03, [-1.9 * F, -.06 if not tilt else -1.9 * F, -1.9 * F]), np.maximum(Q[~drop].max(0) + .03, [1.9 * F, .05 if not tilt else 1.9 * F, 1.9 * F]), o["h"])
    for i in range(1, len(P)):
        if not drop[i]: S.cone(Q[par[i]], Q[i], min(r[par[i]], r[i] * 1.2), r[i], .003)
    for i, j in joins:      # a join carries the twig's own direction on and lands softly
        c = Q[i] + (Q[i] - Q[par[i]]) * (.5 * np.linalg.norm(Q[j] - Q[i]) / (np.linalg.norm(Q[i] - Q[par[i]]) + 1e-9)); u = np.linspace(0, 1, 5)[:, None]; B = (1 - u) ** 2 * Q[i] + 2 * u * (1 - u) * c + u ** 2 * Q[j]
        lines.append((B, np.full(5, TWIG)))
        for a, b in zip(B[:-1], B[1:]): S.cone(a, b, TWIG, TWIG, .004)
    for q in np.flatnonzero((kids == 0) & ~drop): S.cone(Q[q], Q[q], TWIG * 1.25, TWIG * 1.25, .003)
    MF = K.tip(tilt); S.cone(MF @ [0, -.03, 0], Q[8] + .02 * TR[:, 1], r[1] * 1.7, r[1] * 1.0, .03)
    for k in range(6): a = 2 * np.pi * (k + g.uniform(-.3, .3)) / 6; S.cone(MF @ [0, -.012, 0], MF @ [np.cos(a) * F * g.uniform(1.0, 1.6), -.034, np.sin(a) * F * g.uniform(1.0, 1.6)], F * .42, .016, .035)
    if tilt: X = S.axes([0, 0, 0], S.D.shape); S.D = np.maximum(S.D, -(sum(X[i] * up[i] for i in range(3)) + .062 * F / .080)).astype(np.float32)      # nothing goes deeper into the wall than a level foot goes into the ground
    V, G = S.mesh(); V, G = K.biggest(V, G); V, Wm = K.relax(V, G, 6); N = K.normals(V, G)
    if ((V[G[:, 0]] * np.cross(V[G[:, 1]], V[G[:, 2]])).sum() < 0): G = G[:, ::-1]; N = K.normals(V, G)
    live_ = np.flatnonzero(~drop); j = live_[cKDTree(Q[live_]).query(V)[1]]; fine = 1 - np.clip((r[j] - TWIG) / (.013 - TWIG), 0, 1); hgt = np.clip(V @ TR[:, 1] / T, 0, 1); new = np.exp(-(top[j] / .05) ** 1.3)
    for _ in range(4): fine = .5 * fine + .5 * (Wm @ fine); new = .5 * new + .5 * (Wm @ new)
    rib, live, tip = map(K.srgb, WAYS[way]); a = np.clip(.25 + .55 * fine + .35 * hgt, 0, 1)[:, None]; C = rib * (1 - a) + live * a; t = (np.clip(.20 * hgt + .60 * new * np.clip(hgt * 2 - .3, 0, 1), 0, 1))[:, None]; C = C * (1 - t) + tip * t; ramp = .5 * np.reshape(a, (-1, 1)) * (1 - t) + t
    for i in range(1, len(P)):
        if drop[i] or main[par[i]] == i and par[i] > 0: continue
        c = [par[i], i]
        while main[c[-1]] >= 0: c.append(main[c[-1]])
        lines.append((Q[c], np.minimum(r[c], r[i] * 1.2)))
    build.seat = up; build.skel = lines; build.info = dict(nodes=len(P), joins=len(joins), lace_m=round(float((~drop).sum() * STEP), 1), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=G, C=C, ramp=ramp, N=N, new=new, sky=np.ones(len(V)))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or ["a_rose"]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_fan_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

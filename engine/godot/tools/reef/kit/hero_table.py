#!/usr/bin/env python3
"""hero_table.py 0.2.0 (hero corals thread, 22 Dec 2026): the big table coral, the warm lead of the key view, redone from scratch.
Built the way Acropora hyacinthus builds: one stem off to a side splits into arms that run out level and fork wherever there is room, so they fill a lobed disc; the floor between them closes;
short fingers stand up from it, leaning out toward the rim; and at the rim the arms' own ends are the thin growing edge. From below the arms are the ribs. No sheet with fingers glued on.
The fingers are its bodies up close: round and plain, no tubes on them (tried 22 Dec: gritty).
Water, paint and foot are the staghorn's (hero_staghorn.py) and the kit's (coral_kit.py).
usage: hero_table.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, hero_staghorn as H, coral_wear as CW

# R half width (m), tall = plate height over the seat, off = how far the stem stands from the middle (share of R), arm = room between arms, fing = room between fingers, up = finger height
SHAPES = {"a": dict(R=.50, tall=.30, off=.30, arm=.052, fing=.041, up=.056, lobes=5, seed=4), "b": dict(R=.42, tall=.22, off=.38, arm=.050, fing=.040, up=.052, lobes=4, seed=9)}
WAYS = {"ember": ("#d2643c", "#f77a35", "#ffab60"), "teal": ("#3a7f8c", "#62c9b8", "#d6f6df"), "lilac": ("#8067a8", "#ad90db", "#d4bff4"), "rose": ("#b2547c", "#f0809f", "#ffb8c4"), "softrose": ("#c27a88", "#f0809f", "#ffb8c4")}      # softrose: under water a dark end of #b2566f, or rose's own, turns crimson in the shade (colour strength .62 and .55 on the screen, this one .41; 24 Dec)
STEP = .012

def net(R, arm, off, lobes, g):
    """Arms that share out a lobed disc: free water pulls the nearest arm toward it (space colonisation in the plane). -> points (x, z), parent, order out from the stem"""
    ph = g.uniform(0, 6.28, 3); edge = lambda a: R * (.90 + .085 * np.cos(lobes * a + ph[0]) + .055 * np.cos(2 * a + ph[1]) + .03 * np.cos((2 * lobes + 1) * a + ph[2]))
    A = g.uniform(-1.1 * R, 1.1 * R, (9000, 2)); A = A[np.hypot(*A.T) < edge(np.arctan2(A[:, 1], A[:, 0]))]; c = np.array([off * R, 0.0]); N = [c]; par = [-1]; alive = np.ones(len(A), bool)
    for k in range(7): a = 2 * np.pi * (k + g.uniform(-.25, .25)) / 7; N.append(c + .03 * np.array([np.cos(a), np.sin(a)])); par.append(0)
    for _ in range(160):
        P = np.array(N); m, j = cKDTree(P).query(A); alive &= m > arm * .62
        if not alive.any(): break
        near = alive & (m < arm * 3.2); new = 0
        for i in np.unique(j[near]):
            v = (A[near & (j == i)] - P[i]); v = (v / np.linalg.norm(v, axis=1)[:, None]).sum(0); o = P[i] - c; v = v / (np.linalg.norm(v) + 1e-9) + .45 * o / (np.linalg.norm(o) + 1e-9) + g.normal(size=2) * .10; q = P[i] + STEP * v / np.linalg.norm(v)
            if np.min(np.linalg.norm(np.array(N) - q, axis=1)) > STEP * .7: N.append(q); par.append(int(i)); new += 1
        if not new: break
    return np.array(N), np.array(par), edge

def build(shape, way="ember", seat="t0"):      # seat t45: on a slope whose normal tips to +x; the plate stays level and reaches out over the drop, its stem and crust lie on the stone
    shape, life = CW.life(shape); o = SHAPES[shape]; lg = CW.rng(o, life); tilt = int(seat[1:]); nn = K.tip(tilt)[:, 1]; MF = K.tip(tilt)
    if tilt: o = {**o, "off": -.60, "tall": o["tall"] * 1.12}
    if life: o = {**o, "seed": o["seed"] + 100 * life, "R": o["R"] * lg.uniform(.94, 1.10), "tall": o["tall"] * lg.uniform(.85, 1.15), "off": o["off"] * lg.uniform(.7, 1.3), "lobes": int(lg.integers(3, 7)), "up": o["up"] * lg.uniform(.85, 1.15)}      # another table, and what its life did to it (coral_wear.py)
    g = np.random.default_rng(o["seed"]); R, tall = o["R"], o["tall"]; P, par, edge = net(R, o["arm"], o["off"], o["lobes"], g); broke = []
    if life: stay, broke = CW.cut_net(P, par, R, lg); new = np.cumsum(stay) - 1; par = np.where(par[stay] >= 0, new[par[stay]], -1); P = P[stay]
    n = len(P); c = P[0]
    far = np.zeros(n)      # metres of arm still ahead of a point: its age, so its thickness
    for i in range(n - 1, 0, -1): far[par[i]] = max(far[par[i]], far[i] + STEP)
    ph = g.uniform(0, 6.28, 4); r0 = lambda x, z: np.hypot(x - c[0], z - c[1])
    def level(x, z): d = r0(x, z); a = np.arctan2(z - c[1], x - c[0]); return tall + .10 * R * (d / R) ** 1.5 - .075 * R * np.exp(-(d / (.16 * R)) ** 2) * 1.6 + .045 * R * np.sin(2 * a + ph[0]) * (d / R) ** 1.5 + .010 * np.sin(5.1 * x / R + ph[1]) * np.cos(4.3 * z / R + ph[2])
    Y = level(P[:, 0], P[:, 1]); Q = np.c_[P[:, 0], Y, P[:, 1]]; rad = .0088 + .0135 * np.clip(far / .55, 0, 1) ** .7; S = K.Skin([-1.15 * R, -.10 if not tilt else -.24, -1.15 * R], [1.15 * R, tall + .32 * R + .08, 1.15 * R], .0048)
    X, Yg, Z = S.axes([0, 0, 0], S.D.shape); T = cKDTree(P); d2 = T.query(np.c_[X[:, 0, :].ravel(), Z[:, 0, :].ravel()])[0].reshape(X.shape[0], X.shape[2])      # the floor that closed between the arms: thin, and only where arms are
    top = level(X[:, 0, :], Z[:, 0, :]); th = .0085; S.join(np.s_[:, :, :], np.maximum(abs(Yg - (top + .002)[:, None, :]) - th, (d2 - o["arm"] * .62)[:, None, :]).astype(np.float32), .008)
    for i in range(1, n): S.cone(Q[par[i]] - [0, rad[par[i]] * .55, 0], Q[i] - [0, rad[i] * .55 * (far[i] > .03), 0], rad[par[i]], rad[i], .009)
    foot = np.array([c[0] * (.55 if not tilt else 1.12), 0, .04 * R]); M = tall * .52; w = .043 * (R / .5) ** .7      # the stem leans in from its foot and opens into the arms: narrow, or the table reads as a mushroom
    S.cone(foot + [0, -.03, 0], [c[0] * .8, M, .02 * R], w * 1.12, w * .92, .04); S.cone([c[0] * .8, M, .02 * R], [c[0], tall - .05, c[1]], w * .92, w * 1.05, .05)
    for k in range(7): j = 1 + k; e = Q[j] + (Q[j] - Q[0]) * [3.2, 0, 3.2]; e[1] = level(e[0], e[2]) - .022; S.cone([c[0], tall - .085, c[1]], e, w * .55, .020, .03)
    for k in range(7): a = 2 * np.pi * (k + g.uniform(-.3, .3)) / 7; q = np.array([np.cos(a), 0, np.sin(a)]); S.cone(foot + MF @ [0, -.012, 0], foot + MF @ (q * w * g.uniform(1.5, 2.3) + [0, -.034, 0]), w * .85, .030, .06)
    S.D = np.maximum(S.D, -((X - foot[0]) * nn[0] + Yg * nn[1] + .055)).astype(np.float32)
    # fingers: each stands where the others left room, straight up in the middle, leaning out and shorter toward the rim
    F0 = []; pool = P[g.permutation(n)] + g.normal(size=(n, 2)) * .006; pool = np.concatenate([pool, g.uniform(-R, R, (6000, 2))])
    ok = (np.hypot(*pool.T) < edge(np.arctan2(pool[:, 1], pool[:, 0])) - .030) & (T.query(pool)[0] < o["arm"] * .45); pool = pool[ok]; grid = {}
    for p in pool:
        k = tuple((p // o["fing"]).astype(int)); near = [q for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((k[0] + a, k[1] + b), [])]
        if all(np.hypot(*(p - q)) > o["fing"] * .86 for q in near): grid.setdefault(k, []).append(p); F0.append(p)
    F0 = np.array(F0); shoots = []; ages = []
    for p in F0:
        s = np.hypot(*p) / edge(np.arctan2(p[1], p[0])); h = o["up"] * g.uniform(.6, 1.25) * (1.05 - .45 * s ** 2); u = np.array([p[0], 0, p[1]]) - [c[0], 0, c[1]]; u /= np.linalg.norm(u) + 1e-9; d = K.unit(np.array([0, 1, 0]) + u * (.15 + .75 * s ** 2) + g.normal(size=3) * .17); b = np.array([p[0], level(*p), p[1]]); m = max(3, int(h / .012) + 1); L = [b + d * h * t + [0, .10 * h * t * t, 0] for t in np.linspace(0, 1, m)]; shoots.append(dict(P=np.array(L))); ages.append(np.linspace(h, 0, m))
    for i in np.flatnonzero(far == 0):      # the rim's own ends: they go on outward, turning up a little
        if i == 0 or np.hypot(*P[i]) < .72 * edge(np.arctan2(P[i, 1], P[i, 0])): continue
        d = K.unit((Q[i] - Q[par[i]]) * [1, 0, 1] + [0, .004, 0]); h = g.uniform(.026, .044); L = [Q[i] + d * h * t + [0, .28 * h * t * t, 0] for t in np.linspace(0, 1, 5)]; shoots.append(dict(P=np.array(L), rim=1)); ages.append(np.linspace(h, 0, 5))
    for s, a in zip(shoots, ages):
        r = np.interp(a, [0, .05], [.0108, .0142])
        for i in range(len(r) - 1): S.cone(s["P"][i], s["P"][i + 1], r[i], r[i + 1], .008)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 4); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    t = np.clip(V[:, 1] / (tall * .9), 0, 1)[:, None]; ax = foot * (1 - t) + np.array([c[0], 0, c[1]]) * t; q = V - ax; th = np.arctan2(q[:, 2], q[:, 0]); down = level(V[:, 0], V[:, 2]) - V[:, 1]      # ridges run up the stem and spread under the plate as its ribs do
    rib = np.cos(9 * th + 1.1 * np.sin(V[:, 1] * 16 + ph[3])) * np.clip((down - .018) / .03, 0, 1) * np.clip((V - foot) @ nn / .03 + .4, 0, 1) * np.clip(1.25 - np.hypot(q[:, 0], q[:, 2]) / (3.2 * w), 0, 1); V = V + N * (.0062 * rib)[:, None]; V, Wm = K.relax(V, F, 1); N = K.normals(V, F)
    sky = H.open_water(S, V, N); allP = np.concatenate([s["P"] for s in shoots]); de, j = cKDTree(allP).query(V); back = np.concatenate(ages)[j]; new = np.exp(-(back / .0085) ** 1.6) * (de < .022)
    for _ in range(3): sky = .5 * sky + .5 * (Wm @ sky); new = .5 * new + .5 * (Wm @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); top = np.clip((V[:, 1] - level(V[:, 0], V[:, 2]) + .004) / .012, 0, 1); stand = np.clip((V[:, 1] - level(V[:, 0], V[:, 2]) - .006) / (.75 * o["up"]), 0, 1); a = np.clip((sky - .18) / .50, 0, 1) ** 1.1 * (.22 + .78 * top) * (.62 + .38 * np.maximum(stand, np.clip(np.hypot(V[:, 0], V[:, 2]) / edge(np.arctan2(V[:, 2], V[:, 0])) * 5 - 4.2, 0, 1)))      # dark between the fingers, lit along the rim
    C = heart * (1 - a[:, None]) * (.80 + .20 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.35 + sky, 0, 1))[:, None]; C = C * (1 - t) + tip * t; ramp = .5 * np.reshape(a, (-1, 1)) * (1 - t) + t
    gone = np.zeros(len(V))
    if life:      # the living skin drew back from the breaks, and one old patch lies on the plate
        a = lg.uniform(0, 6.28); q = np.array([np.cos(a), np.sin(a)]) * R * lg.uniform(.2, .6); spots = [(np.array([x[0], level(*x) + .02, x[1]]), r) for x, r in broke + [(q, R * lg.uniform(.14, .26))]]
        gone = CW.patches(V, N, spots, lg, .10, .6); V, N, gone = CW.erode(V, F, N, gone, .0050, .0025, Wm, lg); C = CW.paint(C, gone, V, N, lg); new = new * (1 - gone)
    build.seat = nn
    if tilt: V = V - foot      # the seat is where the stem stands
    build.info = dict(fingers=len(F0), rim=len(shoots) - len(F0), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=ramp, N=N, new=new, sky=sky, gone=gone)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or [s + "_ember" for s in SHAPES]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_table_%s.npz" % q), **{k: v.astype("i4" if k in ("F", "cF") else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

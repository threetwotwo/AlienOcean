#!/usr/bin/env python3
"""mushroom_coral.py 0.2.0 (reef thread, 26 Dec 2026; Gary: "Feel free to create more species"): mushroom corals (Fungia): single discs as wide as a hand, lying loose on rubble and at the sand's edge.
One polyp each, so all its ribs run from the long mouth in the middle to the rim: the first grown stand highest, the later ones fit in between them, lower and thinner. The disc is a low dome, warped as it grew, its rim toothed by the ridges.
They lie in families of five to nine round one large old one, half sunk among rubble at a rock's foot; never one by one, never flat in a row on clean sand.
usage: mushroom_coral.py <out dir> <version> [a_jade ...]    (shapes a b c; paints jade, plum) -> kf_kit_mushroom_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(R=.098, oval=.88, dome=.30, warp=.10, high=.105, ribs=36, seed=3), "b": dict(R=.070, oval=.95, dome=.36, warp=.08, high=.12, ribs=28, seed=12), "c": dict(R=.172, oval=.70, dome=.26, warp=.13, high=.085, ribs=48, seed=27)}      # half width (m), width against length, height against half width, how bent the rim, how high a ridge stands
PAINT = {"jade": dict(deep="#4a3d2c", body="#8a7a4e", crest="#b4dcae"), "plum": dict(deep="#4c2a38", body="#8e5566", crest="#eab6c0")}      # brown between the ridges, only their tops light; darker than this it read as fern leaves; no pale rim (version one read as green sweets from 3 m on)
GRID = (15, 9, 6, 4, 3); NK = (0, 1, 2, 2, 2); ACROSS = ((.0, .19, .33, .44, .56, .67, .81), (.0, .22, .5, .78), (.0, .5))      # per level: from slit to rim, and the points across one ridge: gap, flanks, top
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grow(name, way, lv=0):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); R = o["R"]; nk = NK[lv]; nr = GRID[lv]; n0 = o["ribs"]; ph = g.uniform(0, 6.28, 5); hi0 = np.where(np.arange(n0) % 2 == 0, 1., .66) * g.uniform(.85, 1.1, n0); start0 = np.where(np.arange(n0) % 4 == 0, .04, np.where(np.arange(n0) % 2 == 0, .20, .40)); ribs = n0 // (1, 1, 1, 2, 4)[lv]; hi, start = hi0[::n0 // ribs], start0[::n0 // ribs]
    k = {n: K.srgb(h) for n, h in PAINT[way].items()}; m = lambda A, B, w: A + (B - A) * np.clip(w, 0, 1)[..., None]
    u = (np.arange(ribs)[:, None] + np.array(ACROSS[nk])[None]).ravel(); na = len(u); s = np.r_[np.linspace(.02, 1, nr), 1.0, .70, .0]; S, U = np.meshgrid(s, u, indexing="ij"); under = np.arange(len(s))[:, None] >= nr; r = np.minimum(S, 1.)
    T = U / ribs * 2 * np.pi; T = T + .07 * np.sin(3 * T + ph[2]) * (.35 + .65 * r) + .035 * np.sin(5 * T + ph[3]) * r      # the mesh runs along the ridges at every level, so each keeps its edge
    i = np.floor(U).astype(int) % ribs; w = np.abs(U % 1 - .5) * 2; blade = np.clip(1 - (w / .84) ** 1.8, 0, 1); rise = ss(r, start[i], start[i] + .16)
    tooth = 1 + .055 * (blade * hi[i] - .4) * ss(r, .6, 1.) * (lv < 4); wob = (1 + .06 * np.sin(2 * T + ph[0]) + .045 * np.sin(3 * T + ph[1])) * tooth; x = R * S * wob * np.cos(T); z = R * o["oval"] * S * wob * np.sin(T); x = x + .36 * R * np.cos(T) * np.exp(-(S / .40) ** 2)      # all ridges start along a long slit, not at a point; at the rim each stands out as a tooth
    top = o["dome"] * R * np.clip(1 - r ** 2.4, 0, 1) ** .8; dip = .10 * R * np.exp(-(((x / (.38 * R)) ** 4 + (z / (.06 * R)) ** 2))); rib = o["high"] * R * blade * hi[i] * rise * (.75 + .25 * np.sin(np.pi * np.clip(r, 0, 1))) * (1 - .55 * ss(r, .90, 1.)); bend = o["warp"] * R * r ** 2 * np.sin(2 * T + ph[4]) + .05 * R * r ** 2 * np.sin(3 * T + ph[0])
    y = np.where(under, np.where(S >= 1, -.045 * R, np.where(S > .5, -.13 * R, -.09 * R)), top - dip + rib + .02 * R) + bend + .10 * R
    c = m(np.broadcast_to(k["deep"], S.shape + (3,)), k["body"], blade ** .7 * .9 + .1); c = m(c, k["crest"], ss(blade * (.70 + .30 * hi[i]) * rise, .52, .92)); c = m(c, k["deep"], np.exp(-((x / (.34 * R)) ** 4 + (z / (.05 * R)) ** 2)) * .8); c = m(c, k["deep"], under * .8)
    if lv > 2: c = m(c, k["body"], np.full(S.shape, .25))
    P = np.stack([x, y, z], -1); n = len(s); q = np.arange(n * na).reshape(n, na); j = np.roll(q, -1, 1); A, B, D, E = q[:-1].ravel(), q[1:].ravel(), j[1:].ravel(), j[:-1].ravel(); F = np.r_[np.c_[A, D, B], np.c_[A, E, D]]; V = P.reshape(-1, 3)
    c0 = len(V); V = np.r_[V, V[:na].mean(0)[None]]; C = np.r_[c.reshape(-1, 3), c.reshape(-1, 3)[:na].mean(0)[None]]; F = np.r_[F, np.c_[np.full(na, c0), np.roll(np.arange(na), -1), np.arange(na)]]
    N = K.normals(V, F)
    if N[c0, 1] < 0: F = F[:, ::-1]; N = K.normals(V, F)
    return V, F, N, np.clip(C, 0, 1)


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[3:] or ["%s_%s" % (s, w) for s in SHAPES for w in PAINT]:
        s, way = q.split("_"); row = []
        for lv in range(5):
            V, F, N, C = grow(s, way, lv); nm = "kf_kit_mushroom_%s_%s_%s" % (way, s, ver) + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb"); X.glb(path, nm, V, F, N, np.c_[C, np.full(len(V), .5)], None); row.append(len(F))
            if lv == 0: j, B = SO.load(path); bl = SO.blocks(SO.verts(j, B)); open(path, "wb").write(SO.add(j, B, nm, bl)); size = np.ptp(V, 0).round(3)
        print(q, "size", size, "triangles", row, "solid blocks", len(bl), flush=True)

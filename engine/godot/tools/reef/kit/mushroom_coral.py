#!/usr/bin/env python3
"""mushroom_coral.py 0.1.0 (reef thread, 26 Dec 2026; Gary: "Feel free to create more species"): mushroom corals (Fungia): single discs as wide as a hand, lying loose on rubble and at the sand's edge.
One polyp each, so all its ribs run from the long mouth in the middle to the rim: twelve grown first and stand highest, the later ones fit in between them, lower and thinner. The disc is a low dome, warped as it grew, its rim round, its
underside pale. They lie in families of five to nine, never one by one: a single small disc reads as litter.
usage: mushroom_coral.py <out dir> <version> [a_jade ...]    (shapes a b c; paints jade, plum) -> kf_kit_mushroom_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(R=.115, oval=.90, dome=.27, warp=.10, seed=3), "b": dict(R=.085, oval=.96, dome=.34, warp=.06, seed=12), "c": dict(R=.140, oval=.74, dome=.25, warp=.10, seed=27)}      # half width (m), width against length, height against half width, how bent the rim
PAINT = {"jade": dict(deep="#1c4a44", rib="#5fae8c", crest="#c4e8b8", rim="#b48ad0", mouth="#2c6a58"), "plum": dict(deep="#4a1f4e", rib="#b06aa8", crest="#f0bcd0", rim="#f0a878", mouth="#6a2c62")}
GRID = ((320, 20), (160, 12), (48, 8), (20, 5), (10, 4))      # per level: round, and from the mouth to the rim
RIBS = 80
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grow(name, way, lv=0):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); R = o["R"]; na, nr = GRID[lv]; ph = g.uniform(0, 6.28, 5); hi = np.where(np.arange(RIBS) % 4 == 0, 1., np.where(np.arange(RIBS) % 2 == 0, .70, .46)) * g.uniform(.85, 1.1, RIBS); start = np.where(np.arange(RIBS) % 4 == 0, .05, np.where(np.arange(RIBS) % 2 == 0, .22, .42))
    k = {n: K.srgb(h) for n, h in PAINT[way].items()}; m = lambda A, B, w: A + (B - A) * np.clip(w, 0, 1)[..., None]
    a = np.arange(na) / na * 2 * np.pi; s = np.r_[np.linspace(.02, 1, nr), 1.03 if lv < 3 else 1.02, .72, .0]; S, T = np.meshgrid(s, a, indexing="ij"); under = np.arange(len(s))[:, None] >= nr; r = np.minimum(S, 1.)
    wob = 1 + .05 * np.sin(2 * T + ph[0]) + .035 * np.sin(3 * T + ph[1]); x = R * S * wob * np.cos(T); z = R * o["oval"] * S * wob * np.sin(T); x = x + .34 * R * np.cos(T) * np.exp(-(S / .40) ** 2)      # all ribs start along a long mouth, not at a point
    turn = T + .05 * np.sin(3 * T + ph[2]) * r + .06 * np.sin(5 * T + ph[3]) * r; f = turn / (2 * np.pi) * RIBS; i = np.floor(f).astype(int) % RIBS; w = np.abs((f % 1) - .5) * 2; blade = np.clip(1 - w ** 1.6, 0, 1); rise = ss(r, start[i], start[i] + .25)
    top = o["dome"] * R * np.clip(1 - r ** 2.6, 0, 1) ** .70 + .030 * R * 0; dip = .075 * R * np.exp(-(((x / (.34 * R)) ** 4 + (z / (.055 * R)) ** 2))); rib = R * .046 * blade * hi[i] * rise * (.55 + .45 * r) * (1 - ss(r, .93, 1.0) * .45) * (lv < 2); bend = o["warp"] * R * r ** 2 * np.sin(2 * T + ph[4])
    y = np.where(under, np.where(S > 1, -.035 * R, np.where(S > .5, -.11 * R, -.07 * R)), top - dip + rib + .06 * R) + bend + .11 * R
    c = m(np.broadcast_to(k["deep"], S.shape + (3,)), k["rib"], .22 + .78 * blade ** .8 * rise if lv < 2 else np.full(S.shape, .60)); c = m(c, k["crest"], blade ** 3 * hi[i] * rise * .85 if lv < 2 else np.full(S.shape, .22)); c = m(c, k["rim"], ss(r, .74, .98) * .62); c = m(c, k["mouth"], np.exp(-((x / (.32 * R)) ** 4 + (z / (.045 * R)) ** 2)) * .8); c = m(c, K.srgb("#c9b8a4"), under * .8 * (S < 1))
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

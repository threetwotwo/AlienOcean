#!/usr/bin/env python3
"""giant_clam.py 0.3.0 (reef thread, 26 Dec 2026; Gary: "Feel free to create more species"): giant clams (Tridacna), sunk between the corals, their soft lips open to the sun. A rare find.
Built as the animal is: two thick shells that share one wave along their edge, so they would close tooth in gap; every fold of the shell runs from the hinge to the lip and carries the scales of the
years it grew. The pale shells stand half out of the rock and carry the outline; between them the mantle is one narrow soft sheet from lip to lip, in uneven waves, that sinks to a dark slit in the middle with its breathing hole.
usage: giant_clam.py <out dir> <version> [a_cobalt ...]    (shapes a b c = three old ones of about 60 cm; paints violet, turquoise: pale fluted shells first, they carry the outline from 4 m on; between them a narrow mantle, bright only along its lip) -> kf_kit_clam_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(L=.60, H=.300, folds=5, gape=.086, seed=4), "b": dict(L=.55, H=.290, folds=4, gape=.082, seed=9), "c": dict(L=.63, H=.290, folds=6, gape=.106, seed=22)}      # length, height of the lips over the foot, folds of a shell, half the opening in the middle (m)
PAINT = {"violet": dict(rim="#b8dcf4", edge="#6468b4", body="#3c3a7c", deep="#141232", spot="#8cc4ee"), "turquoise": dict(rim="#d4f4e0", edge="#2f9ca4", body="#136070", deep="#06222a", spot="#a0e8dc")}
SHELL = ("#6e5660", "#ccb2b8", "#ecdadc"); GROWN = ("#8a8a78", "#b88490")      # in the gaps, on the folds, the new edge; what has grown over it: moss and pink crust, as on the rock
GRID = ((110, 48, 230, 62), (56, 22, 110, 28), (24, 8, 46, 13), (14, 5, 24, 8), (8, 4, 13, 6))      # per level: along and up a shell, along and across the mantle. Laid anew each time, so no fold is lost to a simplifier
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grow(name, way, lv=0):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); L, H, n, G = o["L"], o["H"], o["folds"], o["gape"]; ph = g.uniform(-.5, .5); lean = g.uniform(-.06, .06); k_ = L / .46; nq, nv_, mq, mt = GRID[lv]
    # along the lip: q = -1 at one end .. 1 at the other; both shells share the wave, so one's tooth stands before the other's gap
    bend = g.uniform(.16, .30) * g.choice([-1, 1]); w2, w3 = g.uniform(0, 6.28, 2); amp = lambda q: .056 * L * np.sqrt(np.clip(1 - np.abs(q) ** 2.6, 0, 1)) * (1 + .38 * np.sin(2.3 * q + w2)); wave = lambda q: np.sin(np.pi * n * .5 * (q + bend * (1 - q * q) * .5 + .05 * np.sin(4.1 * q + w3)) + np.pi / 2 + ph); lipz = lambda q: amp(q) * wave(q); lipx = lambda q: .5 * L * q; lipy = lambda q: H * (1 - .42 * np.abs(q) ** 2.4 + lean * q) + .028 * L * np.cos(np.pi * n * q + ph)
    gape = lambda q: G * np.clip(1 - np.abs(q) ** 3., 0, 1) ** .8 + .004
    P, F, C = [], [], []; nv = 0
    def grid(p, col, flip):
        nonlocal nv; a, b, _ = p.shape; i = np.arange(a * b).reshape(a, b); A, B, D, E = i[:-1, :-1].ravel(), i[1:, :-1].ravel(), i[1:, 1:].ravel(), i[:-1, 1:].ravel(); f = np.r_[np.c_[A, B, D], np.c_[A, D, E]]; P.append(p.reshape(-1, 3)); C.append(np.broadcast_to(col, p.shape).reshape(-1, 3)); F.append((f[:, ::-1] if flip else f) + nv); nv += a * b
    m = lambda A_, B_, w: A_ + (B_ - A_) * np.clip(w, 0, 1)[..., None]
    q = np.sin(np.linspace(-1, 1, nq) * np.pi / 2) * .985; Q, V = np.meshgrid(q, np.linspace(0, 1, nv_), indexing="ij"); s0, s1, s2 = map(K.srgb, SHELL)
    for s in (1, -1):      # a shell: from under the hinge out over its round back up to the lip
        fold = (.5 + .5 * s * wave(Q)) ** .8; years = V ** 1.2 * (7 + s); year = years % 1; scale = ss(year, .50, .95) * (1 - ss(year, .95, 1.)) * ss(V, .25, .6) * fold * (lv < 2)      # every year's edge stands out on the folds, thin scales
        back = (np.sin(np.pi * V ** .80 * .80) - .588 * V ** 5) * (1 - np.abs(Q) ** 2.2) ** .5; x = lipx(Q) * (.30 + .70 * V ** .62); y = -.05 + (lipy(Q) + .05) * V ** 1.15 + (.075 * L * fold ** 1.5 - .012 * L) * V ** 5 * (1 - np.abs(Q) ** 4); z = s * (gape(Q) * V ** 2 + .17 * L * back) + lipz(Q) * V ** 1.3 + s * (.105 * L * (fold - .30) * ss(V, .05, .45) * (.35 + .65 * V) + .024 * L * scale * (1 - V ** 8)) * (1 - np.abs(Q) ** 6)
        c = m(np.broadcast_to(s0, Q.shape + (3,)), s1, ss(fold, .05, .7) * (.55 + .45 * V)); c = m(c, s2, ss(V, .90, 1.) * .8 + .55 * scale); c = c * (1 - .35 * (lv < 2) * ss(year, .0, .12) * (1 - ss(year, .12, .4)))[..., None] * (.40 + .60 * ss(y, .30 * H, .85 * H))[..., None]; q_ = np.stack([x, y, z], -1); old = K.mottle(q_.reshape(-1, 3) * 1.6).reshape(x.shape); old = old / (np.abs(old).max() + 1e-9); c = m(c, K.srgb(GROWN[0]), ss(old, -.15, .35) * (1 - ss(V, .65, .90)) * .34); c = m(c, K.srgb(GROWN[1]), ss(-old, .10, .50) * (1 - ss(V, .60, .88)) * .34); grid(q_, c, s < 0)
    # the mantle, across: t = -1 (hem outside one shell) .. 0 (the slit) .. 1. To .62 it is the sheet between the lips; then it rolls over the lip, thick and round, and hangs down outside in soft ruffles
    q = np.sin(np.linspace(-1, 1, mq) * np.pi / 2) * .99; Q, T = np.meshgrid(q, np.linspace(-1, 1, mt), indexing="ij"); a = np.abs(T); sg = np.sign(T) + (T == 0); end = np.clip(1 - np.abs(Q) ** 4, 0, 1) ** .5; e = 1e-3
    lz = lambda q_: sg * gape(q_) + lipz(q_); tx, tz = lipx(Q + e) - lipx(Q - e), lz(np.clip(Q + e, -1, 1)) - lz(np.clip(Q - e, -1, 1)); l_ = np.hypot(tx, tz); ox, oz = -tz / l_ * sg, tx / l_ * sg      # outward, square to the lip as it winds
    arc = np.r_[0, np.cumsum(np.hypot(np.diff(lipx(q)), np.diff(lipz(q))))][:, None] * np.ones_like(T); u = arc / k_; ruf = np.sin(u * 2 * np.pi / .066 + sg * .8 + 1.3 * np.sin(u * 17)); R = .0150 * k_ * (.45 + .55 * end) * (.60 + .40 * ss(sg * wave(Q), -1., .1))
    i_ = np.clip(a / .62, 0, 1); th = np.pi * np.clip((a - .62) / .24, 0, 1); d = np.clip((a - .86) / .14, 0, 1); hang = (.006 + .003 * ruf) * k_ * end * d; off = np.where(a > .62, R * (.75 - 1.05 * np.cos(th)) + (.004 + .005 * ruf) * k_ * end * np.sin(np.pi * d ** .8), R * -.30 * ss(i_, .5, 1.))
    x = lipx(Q) * 1.01 + ox * off; z = np.where(a > .62, lz(Q) + oz * off, lipz(Q) + sg * i_ * (gape(Q) - 0 * R) + oz * off); y = lipy(Q) + R * 1.15 * np.sin(th) - hang - .080 * k_ * (1 - ss(i_, .0, .72)) * end + .012 * k_ * np.sin(np.pi * ss(i_, .35, 1.)) * end - .004
    h0 = .30 if L > .4 else -.28; dx, dz = (Q - h0) * L * .5, T / .62 * G; ring = np.exp(-((np.hypot(dx, dz) - .021 * k_) / (.008 * k_)) ** 2); hole = np.exp(-(dx ** 2 + dz ** 2) / (.013 * k_) ** 2); y = y + .040 * k_ * ring - .010 * hole      # the breathing hole on its low chimney
    p = np.stack([x, y, z], -1); W = p.reshape(-1, 3); k = {n_: K.srgb(h) for n_, h in PAINT[way].items()}; c = m(np.broadcast_to(k["deep"], p.shape), k["body"], ss(a, .04, .36)); c = m(c, k["edge"], ss(a, .34, .74) * (.80 + .20 * np.sin(u * 2 * np.pi / .023 + a * 5)))
    if lv < 2:      # spots: each takes the first free place; they were set once on a fine net, so every level wears the same ones
        if lv == 0: gs = np.random.default_rng(o["seed"] + 1); keep = []; aa = a.ravel(); [keep.append(i) for i in gs.permutation(len(W)) if .60 < aa[i] < .84 and (not keep or np.min(((W[keep] - W[i]) ** 2).sum(1)) > (.0240 * k_ ** .5) ** 2)]; grow.spots = {**getattr(grow, "spots", {}), name: (W[keep], gs.uniform(.75, 1.25, len(keep)))}
        at, wide = grow.spots[name]; d, i = cKDTree(at).query(W); b = .0056 * k_ ** .5 * wide[i]; d, b = d.reshape(a.shape), b.reshape(a.shape); c = m(c, k["deep"], .55 * (1 - ss(d, b * 1.2, b * 2.1))); c = m(c, k["spot"], 1 - ss(d, b * .25, b * 1.25))
    else: c = m(c, k["spot"], .12 * ss(a, .6, .8) * (a < .9))
    c = m(c, k["rim"], np.exp(-((a - .890) / .014) ** 2) * .85); c = m(c, k["deep"] * .4, hole); c = m(c, k["edge"], .6 * ring); grid(p, c, True)
    # closed all round (a colony's shadow is thrown by its far side alone, look/reef_cast.gdshader): each hem to its shell's lip, foot to foot, and the two ends
    i1, i2 = (np.arange(nq * nv_).reshape(nq, nv_) + k * nq * nv_ for k in (0, 1)); im = np.arange(mq * mt).reshape(mq, mt) + 2 * nq * nv_; W = np.concatenate(P)
    def strip(a, b):      # two lines of points that run side by side
        i = j = 0; t = []
        while i < len(a) - 1 or j < len(b) - 1:
            if j == len(b) - 1 or (i < len(a) - 1 and (i + 1) / (len(a) - 1) <= (j + 1) / (len(b) - 1)): t.append((a[i], b[j], a[i + 1])); i += 1
            else: t.append((a[i], b[j], b[j + 1])); j += 1
        return np.array(t)
    mid = W.mean(0); close = [strip(i1[:, -1], im[:, -1]), strip(i2[:, -1], im[:, 0]), strip(i1[:, 0], i2[:, 0])]; caps = []
    for e_ in (0, -1): loop = np.r_[i1[e_], im[e_][::-1], i2[e_][::-1]]; caps.append(W[loop].mean(0)); c_ = len(W) + len(caps) - 1; close.append(np.c_[np.full(len(loop), c_), loop, np.roll(loop, -1)])
    P.append(np.array(caps)); C.append(np.tile(K.srgb(SHELL[0]), (2, 1))); W = np.concatenate(P); own = {}      # each new face is turned as its neighbours are: an edge is walked once each way
    [own.__setitem__((a_, b_), 1) for f in F for t in f for a_, b_ in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))]
    for n_, f in enumerate(close): same = sum(((t[a_], t[b_]) in own) - ((t[b_], t[a_]) in own) for t in f for a_, b_ in ((0, 1), (1, 2), (2, 0))); close[n_] = f[:, ::-1] if same > 0 else f
    F += close
    V = np.concatenate(P); F = np.concatenate(F); N = K.normals(V, F); V[:, 1] -= .30 * H; return V, F, N, np.clip(np.concatenate(C), 0, 1)      # sits a third of its height in the rock


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[3:] or ["%s_%s" % (s, w) for s in SHAPES for w in PAINT]:
        s, way = q.split("_"); row = []
        for lv in range(5):
            V, F, N, C = grow(s, way, lv); nm = "kf_kit_clam_%s_%s_%s" % (way, s, ver) + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb"); X.glb(path, nm, V, F, N, np.c_[C, np.full(len(V), .5)], None); row.append(len(F))
            if lv == 0: j, B = SO.load(path); bl = SO.blocks(SO.verts(j, B)); open(path, "wb").write(SO.add(j, B, nm, bl)); size = np.ptp(V, 0).round(2)
        print(q, "size", size, "triangles", row, "solid blocks", len(bl), flush=True)

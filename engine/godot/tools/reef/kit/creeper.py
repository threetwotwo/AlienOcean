#!/usr/bin/env python3
"""creeper.py 0.1.0 (small sea life thread, 27 Dec 2026; the garden's lead: "the seam where rock dips into sand" needs a coral that has grown over the edge): a low coral that creeps down a sloping stone, a crust full of short blunt lobes (as Montipora and Porites grow where the light comes from one side).
How it grows: from one old spot in the middle of the slope it spreads from lobe to lobe over the stone, slower where the ground does not suit it and faster down one or two runnels, so its outline is uneven and tongues run toward the sand. The oldest part is the thickest; the edge is a thin young crust with small buds.
Its frame: y stands square on the slope, +x points downhill. Grown for a slope of 40 degrees (good from 20 to 60): the lobes lean halfway back to the light, and downhill the crust bends up with the ground, as the stone's foot does where it runs into the sand. It goes on 10 cm into the stone, so it closes on uneven rock. Root it on rock at its middle; only a tongue's end may lie on sand.
usage: creeper.py <out dir> <version> [l_rose ...]    (shapes s m l = about 25, 45 and 80 cm; paints rose teal ochre) -> kf_kit_creeper_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first"""
import heapq, os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K
from finger_cushion import write, paint, step

SHAPES = {"s": dict(W=.27, H=.060, r=.0115, seed=35, run=((.02, 1.5),), bend=.05), "m": dict(W=.47, H=.095, r=.0140, seed=31, run=((-.35, 1.9),), bend=.10), "l": dict(W=.82, H=.135, r=.0165, seed=36, run=((-.42, 1.1), (.30, 1.7)), bend=.17)}      # how wide, how high over the stone, a lobe's half width (m); its runnels: where across (in half widths), how strong; from how far downhill the ground bends up (m)
PAINT = {"rose": ("#5c2440", "#c67f9a", "#f6c6d4"), "teal": ("#143c40", "#3f8a84", "#8fc6b4"), "ochre": ("#6a4218", "#cfa050", "#f4dc9c")}      # gap, lobe, its top
TRIS = (20000, 7000, 2400, 800, 240); SLOPE = np.radians(40); LIGHT = np.array([-np.sin(SLOPE), np.cos(SLOPE), 0])


def ground(x, o): d = np.clip(x - o["bend"], 0, None); return .36 * d ** 2 / (d + .12)      # the stone's own line, in this frame


def field(g, n=5, w=.2):      # soft noise in two directions, about -1..1
    k, p = g.normal(size=(n, 2)), g.uniform(0, 6.28, n); k = k / np.linalg.norm(k, axis=1)[:, None] * 6.28 / w * g.uniform(.6, 1.3, (n, 1)); return lambda q: np.sin(q @ k.T + p).sum(-1) / n ** .5


def K_buds(g, Q, w):      # small round swellings w apart, 0..1
    lo, hi = Q.min(0), Q.max(0); B = g.uniform(lo, hi, (int(1.6 * np.prod((hi - lo) / w)), 2)); d = cKDTree(B).query(Q)[0]; return np.clip(1 - (d / (.62 * w)) ** 2, 0, 1)


def grow(name):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); W, H, r0 = o["W"], o["H"], o["r"]; R = W / 2; gap = 2.45 * r0
    # every place where a lobe could stand, evenly apart but never in a grid
    P = []; tree = []
    for p in g.uniform([-1.5, -1.6], [2.3, 1.6], (int(130 * (W / gap) ** 2), 2)) * R:
        if not tree or ((np.array(tree) - p) ** 2).sum(1).min() > gap ** 2: tree.append(p)
    P = np.array(tree); like = field(g, 6, .62 * W); T = cKDTree(P); first = int(((P - [-.12 * R, 0]) ** 2).sum(1).argmin()); cost = np.full(len(P), 9e9); cost[first] = 0; heap = [(0., first)]
    def ease(a, b):      # how fast it spreads from a to b: runnels carry it down, bad ground holds it up, uphill it is slow
        m, d = (a + b) / 2, b - a; down = d[0] / np.linalg.norm(d); run = sum(s * np.exp(-((m[1] / R - z - .10 * np.sin(5 * m[0] / R + z)) / .19) ** 2) for z, s in o["run"]) * (m[0] > -.1 * R)
        return np.exp(.55 * like(m)) * (1 + 1.5 * run * max(down, 0)) * (1 - .22 * max(-down, 0))
    while heap:
        c, i = heapq.heappop(heap)
        if c > cost[i]: continue
        for j in T.query_ball_point(P[i], gap * 1.75):
            if j != i and (n := c + np.linalg.norm(P[j] - P[i]) / ease(P[i], P[j])) < cost[j]: cost[j] = n; heapq.heappush(heap, (n, j))
    order = np.argsort(cost); k = next(k for k in range(8, len(P)) if np.ptp(P[order[:k]], 0).max() > W - gap); keep = order[:k]; near_ = cKDTree(P[keep]); shut = np.array([len(near_.query_ball_point(P[i], gap * 1.6)) >= 5 for i in order[k:]]); keep = np.r_[keep, order[k:][shut]]; others = P[order[k:][~shut]]; P, age = P[keep], 1 - cost[keep] / cost[keep].max()      # age: 1 in the middle, 0 at the youngest edge
    swell = field(g, 5, .45 * W)(P); full = np.clip(age ** .55 * (1 + .30 * swell), .14, 1.15); n = len(P)      # two or three broad swellings, not one button
    # who has grown together: here and there two or three neighbours are one longer lobe
    one = np.arange(n); [one.__setitem__(slice(None), np.where(one == one[b], one[a], one)) for a, b in cKDTree(P).query_pairs(gap * 1.35) if g.random() < .22 and (one == one[a]).sum() + (one == one[b]).sum() < 4]
    tall = g.choice([.45, .75, 1., 1.3], n, p=[.22, .28, .3, .2])[one] * g.uniform(.9, 1.1, n)[one] * (.30 + .70 * np.minimum(full, 1))
    S = K.Skin([P[:, 0].min() - gap, -.17, P[:, 1].min() - gap], [P[:, 0].max() + gap, ground(P[:, 0].max(), o) + H + .03, P[:, 1].max() + gap], .0042 if name != "l" else .0046)
    xx, yy, zz = S.axes([0, 0, 0], S.D.shape); top = yy - ground(xx, o); X2 = xx + .32 * np.clip(top, 0, None); q = np.stack([X2[:, :, :], zz], -1)      # the lobes lean uphill, toward the light: each layer is the one below it, a little further up
    wx, wz = field(g, 5, 3.2 * gap), field(g, 5, 3.2 * gap); near = np.abs(top) < H + .03; Q = q[near]; Q = Q + .20 * gap * np.c_[wx(Q), wz(Q)]      # no border is straight
    A_ = np.r_[P, others]; own = np.r_[one, np.full(len(others), -1)]; kk = 9; d, i = cKDTree(A_).query(Q, k=kk); a = i[:, 0]; other = own[i] != own[a][:, None]; far = np.where(other, (d ** 2 - d[:, :1] ** 2) / (2 * np.linalg.norm(A_[i] - A_[a][:, None], axis=2) + 1e-9), 9)
    away, rim = far.min(1), np.where(own[i] < 0, far, 9).min(1)      # how far it is to the next lobe's border, and to the colony's own
    full_, tall_, wide_ = (np.r_[x_, np.zeros(len(others))] for x_ in (full, tall, .74 + .30 * tall))
    mates = np.where(own[i[:, :4]] == own[a][:, None], d[:, :4], 9.); between = -np.log(np.exp(-mates / (.12 * gap)).sum(1) + 1e-30) * .12 * gap      # a lobe is round where it has room and flat-sided only where it leans on another
    e = np.clip(np.minimum((away - .05 * gap) / (.36 * gap), (.60 * gap * wide_[a] - between) / (.40 * gap)), 0, 1); e = e ** 1.25; cap = np.clip(1 - (1 - e) ** 4, 0, 1) ** .6
    w = 1 / (d[:, :4] ** 2 + (.35 * gap) ** 2); crust = (np.where(own[i[:, :4]] < 0, full_[a][:, None], full_[i[:, :4]]) * w).sum(1) / w.sum(1); bud = K_buds(g, Q, gap * .42)      # each lobe carries a few low buds
    lift = .012 + H * .46 * crust + H * .31 * tall_[a] * cap * (1 + .22 * bud * cap); inside = own[a] >= 0; lift = np.where(inside, lift - (.055 + H * .46 * crust) * (1 - np.clip(rim / (.30 * gap), 0, 1)) ** 3, -.10)      # the edge rounds over and goes into the stone
    D = np.where(top > 0, .03, -.03).astype(np.float32); D[near] = (top[near] - lift) * .55; out = cKDTree(P).query(q.reshape(-1, 2))[0].reshape(xx.shape) - gap * 1.12; D = np.maximum(D, out * .8); D = np.maximum(D, -(top + .10)); S.D = ndimage.gaussian_filter(D.astype(np.float32), .8)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, A = K.relax(V, F, 6); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    h = V[:, 1] - ground(V[:, 0], o); open_ = 1 - np.clip(2.4 * (K.deep(S, V, .024) - .40), 0, 1); end = np.clip(open_ * (.35 + .65 * step(-.1, .8, N @ K.unit(LIGHT + [0, 1, 0]))), 0, 1); v = np.clip(.02 + 1.02 * end ** 1.4, 0, 1)
    # the ground between the lobes is the dark part, however wide and open it lies; a lobe grows lighter to its top (told apart by how open it is alone, broad gaps came out paler than the lobes)
    b = .004; c = np.floor((V[:, [0, 2]] - V[:, [0, 2]].min(0)) / b).astype(int); G = np.full(c.max(0) + 1, 9.); np.minimum.at(G, tuple(c.T), np.where(h > -.02, h, 9)); T_ = np.where(G > 8, -9, G); wide = int(2.2 * gap / b) | 1
    low = ndimage.minimum_filter(G, wide); high = ndimage.maximum_filter(T_, wide); low, high = (ndimage.gaussian_filter(np.where(np.abs(m) > 8, 0, m), gap / b * .5)[tuple(c.T)] for m in (low, high))
    lobe = step(.12, .80, (h - low) / np.maximum(high - low, .008)); v = np.clip((.16 + .84 * lobe) * (.45 + .55 * v) , 0, 1)
    for _ in range(3): v = .5 * v + .5 * (A @ v)
    return V, F, N, v * step(-.035, .012, h), end, len(P)


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True); done = {}
    for q in sys.argv[3:] or ["%s_%s" % (s, p) for s in SHAPES for p in PAINT]:
        s, way = q.split("_")
        if s not in done: done[s] = grow(s)
        V, F, N, v, new, n = done[s]; print(q, n, "lobes,", write(out, "kf_kit_creeper_%s_%s_%s" % (way, s, ver), V, F, N, paint(V, v, PAINT[way]), new, [min(t, int(len(F) * f)) for t, f in zip(TRIS, (.9, .4, .15, .05, .02))], .55, .40), flush=True)

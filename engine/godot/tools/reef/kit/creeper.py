#!/usr/bin/env python3
"""creeper.py 0.3.0 (small sea life thread, 27 Dec 2026; the garden's lead: "the seam where rock dips into sand" needs a coral that has grown over the edge): a low coral that creeps down a sloping stone, a crust of low overlapping shelves with ragged edges (as Montipora and Mycedium creep over a slope).
How it grows: from one old spot in the middle of the slope it spreads from lobe to lobe over the stone, slower where the ground does not suit it and faster down one or two runnels, so its outline is uneven and tongues run toward the sand. The oldest part is the thickest; the edge is a thin young crust with small buds.
Its frame: y stands square on the slope, +x points downhill. Grown for a slope of 40 degrees (good from 20 to 60): downhill the crust bends up with the ground, as the stone's foot does where it runs into the sand. That smooth form is only the draft: for a level reef/creep_on.py grows it again on the real rock of its seat (0.3.0; laid on uneven rock it stood off with a black edge and poked through its neighbours. Gary, 26 Dec: "Lots of artifacts going on"). Root it on rock at its middle; only a tongue's end may lie on sand.
usage: creeper.py <out dir> <version> [l_rose ...]    (shapes s m l = about 25, 45 and 80 cm; paints rose teal ochre) -> kf_kit_creeper_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first"""
import heapq, os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K
from finger_cushion import write, paint, step

SHAPES = {"s": dict(W=.27, H=.060, r=.0115, year=.026, lip=.012, seed=35, run=((.02, 1.5),), bend=.05), "m": dict(W=.47, H=.095, r=.0140, year=.034, lip=.016, seed=31, run=((-.35, 1.9),), bend=.10), "l": dict(W=.82, H=.135, r=.0165, year=.052, lip=.025, seed=36, run=((-.42, 1.1), (.30, 1.7)), bend=.17)}      # how wide, how high over the stone, a lobe's half width (m); its runnels: where across (in half widths), how strong; from how far downhill the ground bends up (m)
PAINT = {"rose": ("#4a2a36", "#ad7787", "#ecc9c6"), "teal": ("#1d3636", "#56807a", "#b3cdb4"), "ochre": ("#54401f", "#b39355", "#ecd9a2")}      # gap, lobe, its top
TRIS = (20000, 7000, 2400, 800, 240); SLOPE = np.radians(40); LIGHT = np.array([-np.sin(SLOPE), np.cos(SLOPE), 0])


def ground(x, o): d = np.clip(x - o["bend"], 0, None); return .36 * d ** 2 / (d + .12)      # the stone's own line, in this frame


def field(g, n=5, w=.2):      # soft noise in two directions, about -1..1
    k, p = g.normal(size=(n, 2)), g.uniform(0, 6.28, n); k = k / np.linalg.norm(k, axis=1)[:, None] * 6.28 / w * g.uniform(.6, 1.3, (n, 1)); return lambda q: np.sin(q @ k.T + p).sum(-1) / n ** .5


def K_buds(g, Q, w):      # small round swellings w apart, 0..1
    lo, hi = Q.min(0), Q.max(0); B = g.uniform(lo, hi, (int(1.6 * np.prod((hi - lo) / w)), 2)); d = cKDTree(B).query(Q)[0]; return np.clip(1 - (d / (.62 * w)) ** 2, 0, 1)


def grow(name, land=None, shut_=None, seed=0):      # land(q) = the real rock's height at places q = (x, z) of this frame, shut_(q) = where it may not go (a neighbour, sand, a drop); without them it grows on the smooth slope of ground()
    o = SHAPES[name]; land = land or (lambda q: ground(q[..., 0], o)); shut_ = shut_ or (lambda q: np.zeros(q.shape[:-1], bool)); g = np.random.default_rng(o["seed"] + seed); W, H, r0 = o["W"], o["H"], o["r"]; R = W / 2; gap = 2.45 * r0
    # every place where a lobe could stand, evenly apart but never in a grid
    P = []; tree = []
    for p in g.uniform([-1.5, -1.6], [2.3, 1.6], (int(130 * (W / gap) ** 2), 2)) * R:
        if not tree or ((np.array(tree) - p) ** 2).sum(1).min() > gap ** 2: tree.append(p)
    P = np.array(tree); like = field(g, 6, .62 * W); T = cKDTree(P); no = shut_(P); first = int((((P - [-.12 * R, 0]) ** 2).sum(1) + 9 * no).argmin()); cost = np.full(len(P), 9e9); cost[first] = 0; heap = [(0., first)]
    def ease(a, b):      # how fast it spreads from a to b: runnels carry it down, bad ground holds it up, uphill it is slow
        m, d = (a + b) / 2, b - a; down = d[0] / np.linalg.norm(d); run = sum(s * np.exp(-((m[1] / R - z - .10 * np.sin(5 * m[0] / R + z)) / .19) ** 2) for z, s in o["run"]) * (m[0] > -.1 * R)
        return np.exp(.55 * like(m)) * (1 + 1.5 * run * max(down, 0)) * (1 - .22 * max(-down, 0))
    while heap:
        c, i = heapq.heappop(heap)
        if c > cost[i]: continue
        for j in T.query_ball_point(P[i], gap * 1.75):
            if j != i and not no[j] and (n := c + np.linalg.norm(P[j] - P[i]) / ease(P[i], P[j])) < cost[j]: cost[j] = n; heapq.heappush(heap, (n, j))
    order = np.argsort(cost); k = next((k for k in range(8, len(P)) if cost[order[k]] > 8e9 or np.ptp(P[order[:k]], 0).max() > W - gap), len(P)); keep = order[:k]; near_ = cKDTree(P[keep]); shut = np.array([len(near_.query_ball_point(P[i], gap * 1.6)) >= 5 and not no[i] for i in order[k:]], bool); kept = np.r_[keep, order[k:][shut]]
    for _ in range(3): near_ = cKDTree(P[kept]); kept = kept[[len(near_.query_ball_point(P[i], gap * 1.7)) >= 4 for i in kept]]      # no thin tails: in the garden they read as loose scraps
    from scipy.sparse import coo_matrix, csgraph; e = cKDTree(P[kept]).query_pairs(gap * 1.75, output_type="ndarray"); l = csgraph.connected_components(coo_matrix((np.ones(len(e)), e.T), shape=(len(kept),) * 2), directed=False)[1]; kept = kept[l == np.bincount(l).argmax()]
    rest = np.setdiff1d(np.arange(len(P)), kept); keep = kept; others = P[rest]; cost = np.minimum(cost, cost[keep].max() + .02); when = cost[np.r_[keep, rest]]; P, age = P[keep], 1 - cost[keep] / cost[keep].max()      # age: 1 in the middle, 0 at the youngest edge
    swell = field(g, 5, .45 * W)(P); full = np.clip(age ** .55 * (1 + .30 * swell), .14, 1.15); n = len(P)      # two or three broad swellings, not one button
    S = K.Skin([P[:, 0].min() - gap, land(P).min() - .17, P[:, 1].min() - gap], [P[:, 0].max() + gap, land(P).max() + H + .03, P[:, 1].max() + gap], .0042 if name != "l" else .0046)
    xx, yy, zz = S.axes([0, 0, 0], S.D.shape); q = np.stack([xx, zz], -1); flat = q[:, 0]; top = yy - land(flat)[:, None]
    A_ = np.r_[P, others]; own = np.r_[np.ones(len(P), int), np.full(len(others), -1)]; full_ = np.r_[full, np.zeros(len(others))]; T_ = cKDTree(A_); near = np.abs(top) < H + .03; Q = q[near]
    f1, f2, f3, wave, bay, thick = field(g, 7, .030), field(g, 7, .016), field(g, 6, .075), field(g, 6, .24), field(g, 7, .10), g.uniform(.45, 1.15, 64)
    # It grew in seasons: each year's shelf creeps out over the ground from under the older one and lifts its ragged edge to the light. (0.2.0; until then blunt lobes of one size stood all over it. Gary, 26 Dec: "like one of those 3d models of Microscopic cell organisms")
    def shelf(q):
        d, i = T_.query(q, k=6); w = 1 / (d ** 2 + (.5 * gap) ** 2); t = (when[np.minimum(i, len(when) - 1)] * w).sum(1) / w.sum(1) / o["year"] + .42 * wave(q) + .20 * bay(q) + .10 * f3(q) + .035 * f1(q) + 8; y = np.floor(t); f = t - y; return f, y.astype(int) % 64, w, i
    def lift_of(q):
        f, y, w, i = shelf(q); d = T_.query(q, k=16); b = np.exp(-.5 * (d[0] / (1.05 * gap)) ** 2); far = gap * 2.4 * ((np.maximum(own[d[1]], 0) * b).sum(1) / (b.sum(1) + 1e-12) - .5) + .22 * gap * f3(q); crust = (full_[i] * w).sum(1) / w.sum(1)
        up = o["lip"] * thick[y] * (1 + .30 * f3(q)) * np.clip(f / .84, 0, 1) ** 1.5 * (1 - step(.88, 1., f)); h = .012 + H * .42 * crust + up + .0016 * f1(q) + .0013 * f2(q); rim = step(0, .5 * gap, far); return np.where(far > 0, h - (.055 + H * .42 * crust + up) * (1 - rim) ** 3, -.10), f, y      # its edge rounds over and goes into the stone; its outline is the soft average of who grew there, not each lobe's own arc (those made a saw)
    lift = lift_of(Q)[0]
    D = np.where(top > 0, .03, -.03).astype(np.float32); D[near] = (top[near] - lift) * .55; out = cKDTree(P).query(q.reshape(-1, 2))[0].reshape(xx.shape) - gap * 1.12; D = np.maximum(D, out * .8); D = np.maximum(D, -(top + .10)); S.D = ndimage.gaussian_filter(D.astype(np.float32), .8)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, A = K.relax(V, F, 6); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    q = V[:, [0, 2]]; h = V[:, 1] - land(q); _, f, y = lift_of(q); open_ = 1 - np.clip(2.4 * (K.deep(S, V, .024) - .42), 0, 1); lip = np.exp(-((f - .86) / .06) ** 2) * step(-.5, .9, f3(q)); end = np.clip(.25 + .5 * f + .3 * lip, 0, 1)
    v = np.clip((.10 + .50 * np.clip(f / .5, 0, 1) ** .8 + .34 * lip + .11 * f2(q) + .05 * f1(q)) * (.45 + .55 * open_), 0, 1)      # dark where a shelf comes out from under the older one, pale only here and there along its living edge
    for _ in range(2): v = .5 * v + .5 * (A @ v)
    b1, b2 = field(g, 6, .16), field(g, 7, .020); dead = step(.75, 1.05, .8 * b1(q) + .35 * b2(q)) * step(.0, .02, h); v = np.clip(v * (1 + .22 * b1(q)) + .10 * b2(q) * v, 0, 1)      # no two parts have one colour; old parts that turf has taken back
    return V, F, N, v * step(-.035, .012, h), end, dead, len(P)


def finish(out, name, way, body):      # its paint, and the five files
    V, F, N, v, new, dead, n = body; C = paint(V, v, PAINT[way]); C += .75 * dead[:, None] * (K.srgb("#585240") * (.55 + .8 * v[:, None]) - C); return "%d lobes, " % n + write(out, name, V, F, N, C, new, [min(t, int(len(F) * f)) for t, f in zip(TRIS, (.9, .4, .15, .05, .02))], .55, .40)


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True); done = {}
    for q in sys.argv[3:] or ["%s_%s" % (s, p) for s in SHAPES for p in PAINT]:
        s, way = q.split("_")
        if s not in done: done[s] = grow(s)
        print(q, finish(out, "kf_kit_creeper_%s_%s_%s" % (way, s, ver), way, done[s]), flush=True)

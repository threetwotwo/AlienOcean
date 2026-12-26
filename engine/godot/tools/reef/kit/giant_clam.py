#!/usr/bin/env python3
"""giant_clam.py 0.6.0 (small sea life thread, 27 Dec 2026; Gary: "Feel free to create more species"): giant clams (Tridacna), sunk between the corals, their soft lips open to the sun. A rare find.
Built as the animal is: two thick shells that share one wave along their edge, so they would close tooth in gap; every fold of the shell runs from the hinge to the lip and carries the scales of the
years it grew. The pale shells stand half out of the rock and carry the outline, a low collar of crust and rubble grown round them closes the join to any ground; between them the mantle is one narrow soft sheet from lip to lip, in uneven waves, that sinks to a dark slit in the middle with its breathing hole.
0.6.0: the mantle is a full, fleshy floor instead of an open bag (two swollen pads that meet in a shallow slit, its lowest point well above the ground, so sand never shows in its mouth and it may sit deeper); each year's edge on a fold is a raised scale, a thin leaf that stands off the shell and flares up, some worn or broken, with fine lines of growth between.
usage: giant_clam.py <out dir> <version> [a_cobalt ...]    (shapes a b c = three old ones of about 60 cm; paints violet, turquoise: pale fluted shells first, they carry the outline from 4 m on; between them a narrow mantle, bright only along its lip) -> kf_kit_clam_<paint>_<shape>_<version>.glb, four coarser levels, solid blocks in the first
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(L=.60, H=.300, folds=5, gape=.086, seed=4), "b": dict(L=.55, H=.290, folds=4, gape=.082, seed=9), "c": dict(L=.63, H=.290, folds=6, gape=.106, seed=22)}      # length, height of the lips over the foot, folds of a shell, half the opening in the middle (m)
PAINT = {"violet": dict(rim="#d2e2f8", edge="#6c68ac", body="#464080", deep="#1a1636", spot="#b4b8e8"), "turquoise": dict(rim="#bcdcd4", edge="#4a8c98", body="#245868", deep="#0c242e", spot="#9cd0cc")}
SHELL = ("#6e5660", "#ccb2b8", "#ecdadc"); GROWN = ("#8a8a78", "#b88490")      # in the gaps, on the folds, the new edge; what has grown over it: moss and pink crust, as on the rock
GRID = ((124, 5, 230, 62), (56, 5, 110, 28), (24, 5, 30, 0), (12, 3, 18, 0), (8, 4, 13, 6))      # per level: along and up a shell, along and across the mantle. Laid anew each time, so no fold is lost to a simplifier
# all but the first and the last level take the lines of the years, the third and fourth those of the folds too: they have too few points for an even net: theirs lie on the shell's own lines, along the crest and the gap of every fold (first and third number: how many steps along, shared out between them) and on the light edge and the dark step of
# every year (second: over how many years; YEAR = where in a year), so its ribs and bands are still there from 4 m on. Until 0.4.0 they fell between the points, and the shell became a smooth pot
YEAR = {0: (.0, .035, .10, .24, .42, .60, .74, .85, .915, .955, .985), 1: (.02, .13, .45, .78, .95), 2: (.13, .90), 3: (.13, .90)}
HEM = {2: (.30, .60, .74, .89, 1.), 3: (.45, .74, 1.)}      # across the mantle: on the sheet, at the lip, over it, on its bright line, the hem
COLLAR = ((260, 36), (140, 20), (44, 9), (22, 7), (10, 5)); CRUST = ("#1e1420", "#634660", "#977286", "#8e7698")      # per level: round it, across it; in the joints, the crust, its lit tops, a lilac crust here and there
ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grow(name, way, lv=0):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); L, H, n, G = o["L"], o["H"], o["folds"], o["gape"]; ph = g.uniform(-.5, .5); lean = g.uniform(-.06, .06); k_ = L / .46; nq, nv_, mq, mt = GRID[lv]
    # along the lip: q = -1 at one end .. 1 at the other; both shells share the wave, so one's tooth stands before the other's gap
    bend = g.uniform(.16, .30) * g.choice([-1, 1]); w2, w3 = g.uniform(0, 6.28, 2); amp = lambda q: .056 * L * np.sqrt(np.clip(1 - np.abs(q) ** 2.6, 0, 1)) * (1 + .38 * np.sin(2.3 * q + w2)); wave = lambda q: np.sin(np.pi * n * .5 * (q + bend * (1 - q * q) * .5 + .05 * np.sin(4.1 * q + w3)) + np.pi / 2 + ph); lipz = lambda q: amp(q) * wave(q); lipx = lambda q: .5 * L * q; lipy = lambda q: H * (1 - .42 * np.abs(q) ** 2.4 + lean * q) + .028 * L * np.cos(np.pi * n * q + ph)
    if lv in HEM:
        t_ = np.linspace(-1, 1, 4001); w_ = wave(t_); turn = t_[1:-1][(np.diff(w_)[1:] * np.diff(w_)[:-1]) < 0]; turn = np.r_[-1, turn[np.abs(turn) < .93], 1]; along = lambda n_: (lambda k_: np.interp(np.arange((len(turn) - 1) * k_ + 1) / k_, np.arange(len(turn)), turn))(round(n_ / (len(turn) - 1))); qs, qm = along(nq) * .985, along(mq) * .99; tm = np.r_[-np.array(HEM[lv])[::-1], 0, HEM[lv]]
    else: qs, qm, tm = np.sin(np.linspace(-1, 1, nq) * np.pi / 2) * .985, np.sin(np.linspace(-1, 1, mq) * np.pi / 2) * .99, np.linspace(-1, 1, mt)
    def rows(s, ages):
        if lv not in YEAR: return np.linspace(0, 1, nv_)
        n_ = GRID[lv][1]; top = int(ages); v = ((np.arange(top - n_, top)[:, None] + YEAR[lv]).ravel() / ages) ** (1 / 1.2); v[-1] = min(v[-1], .992); return np.r_[0, v[1:] if v[0] <= 0 else v[:-1], 1]
    gape = lambda q: G * np.clip(1 - np.abs(q) ** 3., 0, 1) ** .8 + .004
    P, F, C = [], [], []; nv = 0
    def grid(p, col, flip):
        nonlocal nv; a, b, _ = p.shape; i = np.arange(a * b).reshape(a, b); A, B, D, E = i[:-1, :-1].ravel(), i[1:, :-1].ravel(), i[1:, 1:].ravel(), i[:-1, 1:].ravel(); f = np.r_[np.c_[A, B, D], np.c_[A, D, E]]; P.append(p.reshape(-1, 3)); C.append(np.broadcast_to(col, p.shape).reshape(-1, 3)); F.append((f[:, ::-1] if flip else f) + nv); nv += a * b
    m = lambda A_, B_, w: A_ + (B_ - A_) * np.clip(w, 0, 1)[..., None]
    s0, s1, s2 = map(K.srgb, SHELL)
    chance = np.random.default_rng(o["seed"] + 3).random((2, 9, 2 * n + 3))      # how much of each scale has stayed whole: one number for a fold and a year, the same at every level
    luck = lambda q_, y_, s: chance[(1 - s) // 2, np.clip(np.floor(y_ * (2 if lv == 3 else 1)), 0, 8).astype(int), np.clip(np.round((np.asarray(q_) + 1) * n), 0, 2 * n + 2).astype(int)]
    for s in (1, -1):      # a shell: from under the hinge out over its round back up to the lip
        ages = (6.5 + .5 * s) / (2 if lv == 3 else 1); Q, V = np.meshgrid(qs, rows(s, ages), indexing="ij"); fold = (.5 + .5 * s * wave(Q)) ** .8; years = V ** 1.2 * ages; year = years % 1; leaf = ss(fold, .34, .80) * (.40 + .60 * luck(Q, years, s)); scale = (ss(year, .20, .97) ** 1.5) * (1 - ss(year, .955, 1.)) * ss(V, .22, .45) * leaf * (1., 1., .55, .35, 0.)[lv]      # every year's edge stands out on the folds, thin scales
        back = (np.sin(np.pi * V ** .80 * .80) - .588 * V ** 5) * (1 - np.abs(Q) ** 2.2) ** .5; x = lipx(Q) * (.30 + .70 * V ** .62); y = -.05 + (lipy(Q) + .05) * V ** 1.15 + (.075 * L * fold ** 1.5 - .012 * L) * V ** 5 * (1 - np.abs(Q) ** 4); y = y + .050 * L * scale * (1 - V ** 8); z = s * (gape(Q) * V ** 2 + .17 * L * back) + lipz(Q) * V ** 1.3 + s * (.105 * L * np.where(fold < .30, (fold - .30) * (1 - V ** 6), fold - .30) * ss(V, .05, .45) * (.35 + .65 * V) + .072 * L * scale * (1 - V ** 8) + .0016 * L * np.sin(years * 2 * np.pi * 5) * (lv == 0) * ss(V, .1, .3)) * (1 - np.abs(Q) ** 6)
        c = m(np.broadcast_to(s0, Q.shape + (3,)), s1, ss(fold, .05, .7) * (.55 + .45 * V)); c = m(c, s2, ss(V, .90, 1.) * .8 + .55 * scale); c = c * (1 - .50 * (lv < 4) * ss(year, .0, .12) * (1 - ss(year, .12, .4)))[..., None] * (.40 + .60 * ss(y, .30 * H, .85 * H))[..., None]; q_ = np.stack([x, y, z], -1); old = K.mottle(q_.reshape(-1, 3) * 1.6).reshape(x.shape); old = old / (np.abs(old).max() + 1e-9); c = m(c, K.srgb(GROWN[0]), ss(old, -.15, .35) * (1 - ss(V, .65, .90)) * .34); c = m(c, K.srgb(GROWN[1]), ss(-old, .10, .50) * (1 - ss(V, .60, .88)) * .34); grid(q_, c, s < 0)
    # the mantle, across: t = -1 (hem outside one shell) .. 0 (the slit) .. 1. To .62 it is the sheet between the lips; then it rolls over the lip, thick and round, and hangs down outside in soft ruffles
    q = qm; Q, T = np.meshgrid(q, tm, indexing="ij"); nq, nv_, mq, mt = *V.shape, *T.shape; a = np.abs(T); sg = np.sign(T) + (T == 0); end = np.clip(1 - np.abs(Q) ** 4, 0, 1) ** .5; e = 1e-3
    lz = lambda q_: sg * gape(q_) + lipz(q_); tx, tz = lipx(Q + e) - lipx(Q - e), lz(np.clip(Q + e, -1, 1)) - lz(np.clip(Q - e, -1, 1)); l_ = np.hypot(tx, tz); ox, oz = -tz / l_ * sg, tx / l_ * sg      # outward, square to the lip as it winds
    arc = np.r_[0, np.cumsum(np.hypot(np.diff(lipx(q)), np.diff(lipz(q))))][:, None] * np.ones_like(T); u = arc / k_; ruf = np.sin(u * 2 * np.pi / .066 + sg * .8 + 1.3 * np.sin(u * 17)); R = .0150 * k_ * (.45 + .55 * end) * (.60 + .40 * ss(sg * wave(Q), -1., .1))
    i_ = np.clip(a / .62, 0, 1); th = np.pi * np.clip((a - .62) / .24, 0, 1); d = np.clip((a - .86) / .14, 0, 1); hang = (.006 + .003 * ruf) * k_ * end * d; off = np.where(a > .62, R * (.75 - 1.05 * np.cos(th)) + (.004 + .005 * ruf) * k_ * end * np.sin(np.pi * d ** .8), R * -.30 * ss(i_, .5, 1.))
    x = lipx(Q) * 1.01 + ox * off; z = np.where(a > .62, lz(Q) + oz * off, lipz(Q) + sg * i_ * (gape(Q) - 0 * R) + oz * off); y = lipy(Q) + R * 1.15 * np.sin(th) - hang - k_ * (.024 * (1 - i_ ** 2) + .021 * np.exp(-(i_ / .17) ** 2)) * np.clip(1 - Q ** 2, 0, 1) ** .8 + .009 * k_ * ss(i_, .12, .42) * (1 - ss(i_, .42, .92)) * end * (1 + .5 * np.sin(u * 2 * np.pi / .11 + 2 * sg)) - .004
    h0 = .30 if L > .4 else -.28; dx, dz = (Q - h0) * L * .5, T / .62 * G; ring = np.exp(-((np.hypot(dx, dz) - .021 * k_) / (.008 * k_)) ** 2); hole = np.exp(-(dx ** 2 + dz ** 2) / (.013 * k_) ** 2); y = y + .040 * k_ * ring - .010 * hole      # the breathing hole on its low chimney
    p = np.stack([x, y, z], -1); W = p.reshape(-1, 3); k = {n_: K.srgb(h) for n_, h in PAINT[way].items()}; c = m(np.broadcast_to(k["deep"], p.shape), k["body"], ss(a, .04, .36)); c = m(c, k["edge"], ss(a, .34, .74) * (.80 + .20 * np.sin(u * 2 * np.pi / .023 + a * 5)))
    if lv < 2:      # spots: each takes the first free place; they were set once on a fine net, so every level wears the same ones
        if lv == 0: gs = np.random.default_rng(o["seed"] + 1); keep = []; aa = a.ravel(); [keep.append(i) for i in gs.permutation(len(W)) if .60 < aa[i] < .84 and (not keep or np.min(((W[keep] - W[i]) ** 2).sum(1)) > (.0420 * k_ ** .5) ** 2)]; grow.spots = {**getattr(grow, "spots", {}), name: (W[keep], gs.uniform(.75, 1.25, len(keep)))}
        at, wide = grow.spots[name]; d, i = cKDTree(at).query(W); b = .0056 * k_ ** .5 * wide[i]; d, b = d.reshape(a.shape), b.reshape(a.shape); c = m(c, k["deep"], .55 * (1 - ss(d, b * 1.2, b * 2.1))); c = m(c, k["spot"], 1 - ss(d, b * .25, b * 1.25))
    else: c = m(c, k["spot"], .12 * ss(a, .6, .8) * (a < .9))
    c = m(c, k["rim"], np.exp(-((a - .890) / .020) ** 2) * (.92 if lv < 2 else .70)); c = m(c, k["deep"] * .4, hole); c = m(c, k["edge"], .6 * ring); grid(p, c, True)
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
    grow.stone = collar(P, F, C, name, lv, L, H)      # the last points are the collar's
    V = np.concatenate(P); F = np.concatenate(F); N = K.normals(V, F); V[:, 1] -= .30 * H; return V, F, N, np.clip(np.concatenate(C), 0, 1)      # sits a third of its height in the rock



def collar(P, F, C, name, lv, L, H):
    """What the reef has grown round the clam in the years it sat there: a low bank of crust and rubble round its lower third, thick in the shell's folds, running out flat over the ground and on below it, so that no join shows whatever it stands in.
    A closed body of its own, and bare stone: its UV.x is -1, by which look/seabed_surface.gdshader leaves out the velvet of living coral (with it the bank looked like meat)."""
    g = np.random.default_rng(SHAPES[name]["seed"] + 7); n, m = COLLAR[lv]; f = np.linspace(0, 2 * np.pi, n, endpoint=False); many = 760
    if lv == 0:      # how far the shell reaches each way at the height of the rock: measured once on the fine one
        W = np.concatenate(P[:2]); W = W[np.abs(W[:, 1] - .38 * H) < .05]; b = ((np.arctan2(W[:, 2], W[:, 0]) / (2 * np.pi)) % 1 * 72).astype(int); r = np.array([np.hypot(*W[b == i][:, [0, 2]].T).max(initial=0) for i in range(72)]); r = np.where(r > 0, r, np.median(r)); r = sum(np.roll(r, k) * w for k, w in zip((-2, -1, 0, 1, 2), (.1, .2, .4, .2, .1)))
        s_ = [(g.uniform(0, 6.28), g.uniform(0, 6.28)) for _ in range(9)]; collar.of = {**getattr(collar, "of", {}), name: (r, s_, np.c_[g.uniform(0, 2 * np.pi, many), g.uniform(-.1, 1.9, many)], g.random((many, 2)), g.normal(size=(many, 3)))}
    r, s_, at, luck, tilt = collar.of[name]; R = lambda a: np.interp((a / (2 * np.pi)) % 1 * 72, np.arange(73) + .5, np.r_[r, r[0]], period=72); uneven = lambda a, q, w: sum(np.sin((k + 2) * a + s_[k][q]) * w[k] for k in range(len(w)))
    A, T = np.meshgrid(f, np.linspace(0, 1, m, endpoint=False), indexing="ij"); wide = L * (.17 + .075 * uneven(A, 0, (.42, .25, .18, .20, .22, .20, .22, .20, .18))); top = H * (.19 + .085 * uneven(A, 1, (.42, .25, .18, .14, .11)))      # how far it runs out over the ground, a ragged line; how high it climbs
    kt, kd, ky = [0, .07, .17, .36, .60, .90, 1.], [-.30, -.26, .08, .42, .92, 1.75, -.30], [-.55, .92, 1., .46, .08, -.58, -.60]      # its section: up inside the shell, over the crest, down and out flat, on below the ground, and back
    d = np.interp(T, kt, kd); h = np.interp(T, kt, ky); rr = R(A) + d * wide; y = np.where(h > 0, h * top, h * .95 * H * (.8 + .2 * uneven(A, 0, (.5, .4, .3)))); X = np.stack([rr * np.cos(A), y, rr * np.sin(A)], -1); W = X.reshape(-1, 3)
    # rubble and crust: broken pieces of 2 to 5 cm, each lying a little higher or lower and tilted its own way, with a dark joint round it
    w_ = L * .17 * at[:, 1]; q = np.stack([(R(at[:, 0]) + w_) * np.cos(at[:, 0]), np.interp(at[:, 1], [0, .4, .92, 1.75], [.19 * H, .09 * H, .015 * H, -.50 * H]), (R(at[:, 0]) + w_) * np.sin(at[:, 0])], -1); (d1, d2), (i1, i2) = (k.T for k in cKDTree(q).query(W, k=2)); size = L * .036
    off = ((W - q[i1]) * tilt[i1]).sum(1) * .16; bare = ((T > .04) & (T < .90)).reshape(-1); joint = 1 - ss(d2 - d1, .0, .30 * size); lift = (.62 * size * (luck[i1, 0] ** 1.5) + np.clip(off, -.28 * size, .28 * size) - .30 * size * joint) * bare
    grain = cKDTree(g.uniform(-1, 1, (16000, 3)) * [L, H, L]).query(W)[0]; pit = ss(grain, .006, .026); lift = lift if lv < 2 else lift * .8; out = np.stack([np.cos(A) * .4, np.full(A.shape, .92), np.sin(A) * .4], -1).reshape(-1, 3); edge = ss(d, .55, 1.0).reshape(-1); lift = lift * (1.25 + .9 * edge)
    for _ in range((2, 1, 0, 0, 0)[lv]): z = lift.reshape(n, m); lift = (.4 * z + .15 * (np.roll(z, 1, 0) + np.roll(z, -1, 0) + np.roll(z, 1, 1) + np.roll(z, -1, 1))).ravel()      # worn round
    W = W + out * (lift - .004 * pit * bare * (lv < 2))[:, None]; W[:, 1] += .30 * H
    c0, c1, c2, c3 = map(K.srgb, CRUST); mix = lambda a, b, w: a + (b - a) * np.clip(w, 0, 1)[:, None]; own = luck[i1, 1]; c = mix(np.broadcast_to(c1, W.shape), c2, own ** 1.5 * .9); c = mix(c, c3, (own > .86) * .8); c = c * (1.14 - .34 * pit)[:, None]; c = mix(c, c0, joint * (.75 if lv < 2 else .4))
    dd = d.reshape(-1); c = c * (.35 + .65 * ss(dd, -.05, .30))[:, None]      # dark where it meets the shell
    i = np.arange(n * m).reshape(n, m) + sum(len(p) for p in P); a, b, c_, e = i, np.roll(i, -1, 0), np.roll(np.roll(i, -1, 0), -1, 1), np.roll(i, -1, 1); t = np.r_[np.c_[a.ravel(), b.ravel(), c_.ravel()], np.c_[a.ravel(), c_.ravel(), e.ravel()]]; k = t - i[0, 0]
    if np.einsum("ij,ij->i", W[k[:, 0]], np.cross(W[k[:, 1]], W[k[:, 2]])).sum() < 0: t = t[:, ::-1]
    P.append(W); F.append(t); C.append(c); return len(W)


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[3:] or ["%s_%s" % (s, w) for s in SHAPES for w in PAINT]:
        s, way = q.split("_"); row = []
        for lv in range(5):
            V, F, N, C = grow(s, way, lv); nm = "kf_kit_clam_%s_%s_%s" % (way, s, ver) + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb"); X.glb(path, nm, V, F, N, np.c_[C, np.full(len(V), .5)], None, uv=np.c_[np.where(np.arange(len(V)) >= len(V) - grow.stone, -1., 0.), np.zeros(len(V))]); row.append(len(F))
            if lv == 0: j, B = SO.load(path); bl = SO.blocks(SO.verts(j, B)); open(path, "wb").write(SO.add(j, B, nm, bl)); size = np.ptp(V, 0).round(2)
        print(q, "size", size, "triangles", row, "solid blocks", len(bl), flush=True)

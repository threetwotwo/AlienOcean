#!/usr/bin/env python3
"""coral_tree.py 0.1.0 (open world thread, 23 Dec 2026): the giant coral tree of the open world, from scratch (it replaces the look of heads.js v56 once Gary has seen both).
Grown the way a dragon's-blood tree stands: the crown is a few soft pads that leave each other room; every living end in them is fed by one line down to the sand. Followed down, the lines meet two by two, so limbs fork
again and again and thin out by the same law (a branch is as thick as what it carries). The trunk IS those limbs: they come down beside each other, twist, and run out as roots that sink into the sand.
Each end carries a few upright rounded fingers, the living skin. Old wood below is smooth. No two trees share a seed, a number of limbs or an outline.
Far versions come from the same volume on a coarser grid (shape@0.14), never by thinning single fingers.
usage: coral_tree.py <out dir> [shape[@grid m] ...]      shape = old, mid, young, a giant (coral_giants.py) or <name>:<height>:<reach>:<seed>   writes coral_tree_<shape>.npz (V y-up metres, foot at 0; F; N; C linear; live 0..1)"""
import json, math, os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
import coral_kit as K

# H height, R reach of the crown (m); limbs from the foot; pads of the crown; how far it leans; gap = metres between living ends
SHAPES = {"old": dict(H=15.0, R=12.5, limbs=5, pads=11, lean=(1.6, .5), gap=1.12, seed=3), "mid": dict(H=12.0, R=9.0, limbs=4, pads=8, lean=(-1.0, .8), gap=1.05, seed=8), "young": dict(H=8.5, R=5.0, limbs=3, pads=4, lean=(.5, -.4), gap=.98, seed=14)}
def person(H, R, seed):      # any other tree of the wood, by its height, its reach and its own seed: limbs, pads and lean follow from its size
    r = np.random.default_rng(seed + 500); a = r.uniform(0, 6.28); k = .11 * H * r.uniform(.5, 1.1); return dict(H=H, R=R, limbs=int(np.clip(round(1.6 + R * .27 + r.uniform(-.5, .5)), 3, 6)), pads=int(np.clip(round(.55 * R + 3 + r.uniform(-1, 1)), 4, 13)), lean=(k * math.cos(a), k * math.sin(a)), gap=float(np.clip(.90 + .018 * R, .95, 1.14)), seed=seed)
R_END, PIPE = .145, 2.45      # radius of a living end's branch (m); r^PIPE adds up where branches meet
DEEP, LIVE, TIP = "#b8406f", "#ee7299", "#ffb39c"      # old foot, living pink (Gary's #ea6a91, clean), growing ends

def spread(rng, n, test, box, tries=40):      # n points with even room between them, inside `test`
    P = []
    for _ in range(n * 60):
        c = np.stack([rng.uniform(-box, box, tries), rng.uniform(-box, box, tries)], 1); c = c[test(c)]
        if len(c) == 0: continue
        d = cKDTree(np.array(P)).query(c)[0] if P else np.ones(len(c)); P.append(c[d.argmax()])
        if len(P) == n: break
    return np.array(P)

def crown(o, rng):
    """The living ends: points on the top of the crown in pads, and each one's pad."""
    a0 = rng.uniform(0, 6.28, 3); edge = lambda a: o["R"] * (1 + .10 * np.sin(2 * a + a0[0]) + .07 * np.sin(3 * a + a0[1]) + .04 * np.sin(5 * a + a0[2])); inside = lambda c, k=1.0: np.hypot(c[:, 0], c[:, 1]) < edge(np.arctan2(c[:, 1], c[:, 0])) * k
    pad = spread(rng, o["pads"], lambda c: inside(c, .80), o["R"]); T = cKDTree(pad); rp = np.median(T.query(pad, k=2)[0][:, 1]) * .5; lift = rng.uniform(-.5, .5, len(pad)) * .055 * o["H"]
    s = o["gap"]; g = np.arange(-o["R"] * 1.25, o["R"] * 1.25, s); gx, gz = np.meshgrid(g, g); gx[::2] += s / 2; Q = np.c_[gx.ravel(), gz.ravel() * .92] + rng.normal(0, s * .13, (gx.size, 2)); d, i = T.query(Q, k=2); room = (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.linalg.norm(pad[i[:, 0]] - pad[i[:, 1]], axis=1))      # metres to the border with the next pad
    ok = inside(Q) & (room > .62) & (d[:, 0] < rp * 2.1); Q, room, i = Q[ok], room[ok], i[ok, 0]; r = np.hypot(*Q.T) / o["R"]
    y = o["H"] * (.92 - .27 * np.clip(r, 0, 1.2) ** 2.2) + lift[i] + .13 * o["H"] * (1 - np.exp(-room / (.55 * rp))) - .06 * o["H"]      # a wide dome, each pad its own low dome on it
    return np.c_[Q[:, 0], y, Q[:, 1]], i, pad

def split(P, rng):      # the ends one branch feeds, in two groups side by side
    c = P - P.mean(0); u = np.linalg.svd(c[:, [0, 2]], full_matrices=False)[2][0]; s = c[:, [0, 2]] @ u; k = np.quantile(s, rng.uniform(.38, .62)); return s <= k

SIZE = lambda n: R_END * n ** (1 / PIPE)

def limbs(E, B, rng):      # -> branch(), which grows one limb from a point to all the ends it feeds, and the list of living ends it fills
    fingers = []; size = SIZE
    def branch(p, t, idx, depth):
        """from p, going t: to the point where the ends `idx` part; -> nothing, fills B"""
        Q = E[idx]; n = len(idx); c = Q.mean(0); left = math.log2(n) if n > 1 else 0; f = 1 / (1 + .78 * left) if n > 1 else 1.0; q = p + (c - p) * f; run = np.hypot(c[0] - p[0], c[2] - p[2]); q[1] += (-.06 if depth == 0 else -.03) * run * (n > 2)      # limbs first go out, then up
        if n > 1: q = q + rng.normal(0, .045, 3) * np.linalg.norm(q - p)
        L = np.linalg.norm(q - p); t1 = K.unit(K.unit(q - p) * .75 + np.array([0, .35 if n > 3 else .75, 0]) + t * .2); m = max(3, int(L / .28)); s = np.linspace(0, 1, m)[:, None]; h = [(1 + 2 * s) * (1 - s) ** 2, s * (1 - s) ** 2, s * s * (3 - 2 * s), s * s * (s - 1)]
        pts = h[0] * p + h[1] * t * L * .95 + h[2] * q + h[3] * t1 * L * .95; r1 = size(max(n * .62, 1)); B.append((pts, np.linspace(size(n), r1 if n > 1 else R_END, m), depth))
        if n == 1: fingers.append((q, t1)); return
        a = split(Q, rng)
        for g in (idx[a], idx[~a]):
            if len(g): branch(q, K.unit(t1 + .55 * K.unit(E[g].mean(0) - q)), g, depth + 1)
    return branch, fingers

def root(at, a, reach, r, rng, m=14):      # out over the sand, winding a little, thinner and lower until the sand has it: never a blunt end lying on top (a foot has toes, a tree has not)
    u = np.linspace(0, 1, m); a = a + rng.choice([-1, 1]) * rng.uniform(.12, .40) * u ** 1.5 + .07 * np.sin(u * rng.uniform(4, 7)) * u; w = r * (1 - .86 * u ** .8); y = (at[1] + .05) * (1 - u) ** 2.4 - .05 - w * .55 * u - .10 * u * u
    x = np.c_[at[0] + (np.cos(a) * reach - 0 * at[0]) * u, y, at[2] + (np.sin(a) * reach) * u]; return x, np.maximum(w, .06), -2

def grow(o, rng):
    E, pad_i, pad = crown(o, rng); lean = np.array([o["lean"][0], 0, o["lean"][1]]); fork = np.array([0, .33 * o["H"], 0]) + lean * .8; B = []      # B: branches (points, radius at both ends)
    ang = np.arctan2(pad[:, 1] - fork[2], pad[:, 0] - fork[0]); order = np.argsort(ang); cut = np.linspace(0, len(pad), o["limbs"] + 1).round().astype(int); groups = [order[a:b] for a, b in zip(cut, cut[1:])]
    branch, fingers = limbs(E, B, rng); size = SIZE
    n_all = len(E); feet = []; twist = rng.choice([-1, 1]) * rng.uniform(.7, 1.1)
    for j, g in enumerate(groups):
        idx = np.flatnonzero(np.isin(pad_i, g)); r = size(len(idx)); c = E[idx].mean(0); a1 = math.atan2(c[2] - fork[2], c[0] - fork[0]); ring = .55 * size(n_all); hj = fork[1] * rng.uniform(.88, 1.16); m = 26; s = np.linspace(0, 1, m); a = a1 - twist * (1 - s) ** 1.2
        flare = ring * (1 + 1.9 * np.exp(-s * fork[1] / 1.15)); y = -.55 + (hj + .55) * s; x = np.c_[np.cos(a) * flare, y, np.sin(a) * flare] + lean * (s ** 1.6)[:, None] * .8; w = r * (1.06 - .10 * s) * (1 - .22 * np.exp(-s * fork[1] / .8)); B.append((x, w, -1)); feet.append((a[0], r))
        t = K.unit(x[-1] - x[-3] + .55 * K.unit((c - x[-1]) * [1, .35, 1])); branch(x[-1], t, idx, 0)
        for k in (-1, 1): B.append(root(x[7], a[0] + k * rng.uniform(.30, .62), ring * rng.uniform(4.6, 7.4), r * .78, rng))
    return E, B, fingers, pad, fork, lean

def line(S, P, r, k):      # one branch as ONE body (its own pieces meet without a fillet, or it would be beaded), then joined softly to the rest
    i0, i1, sl = S.box(P.min(0), P.max(0), r.max() + 1.5 * k + S.h); X = S.axes(i0, i1); d = np.full(X[0].shape, 9.0, np.float32)
    for i in range(len(P) - 1):
        lo = np.maximum(((np.minimum(P[i], P[i + 1]) - r[i] - 1.5 * k - S.h - S.lo) / S.h).astype(int) - i0, 0); hi = np.minimum(np.ceil((np.maximum(P[i], P[i + 1]) + r[i] + 1.5 * k + S.h - S.lo) / S.h).astype(int) + 1 - i0, d.shape); q = tuple(slice(a, max(a, b)) for a, b in zip(lo, hi))
        v = P[i + 1] - P[i]; Y = [x[q] for x in X]; t = np.clip(sum((Y[a] - P[i][a]) * v[a] for a in range(3)) / max(v @ v, 1e-9), 0, 1); d[q] = np.minimum(d[q], np.sqrt(sum((Y[a] - P[i][a] - t * v[a]) ** 2 for a in range(3))) - (r[i] + (r[i + 1] - r[i]) * t))
    S.join(sl, d, k)

def bodies(V, F, least=.004):      # the tree and the mounds beside it; crumbs go
    n = len(V); lab = connected_components(coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), shape=(n, n)), directed=False)[1]; c = np.bincount(lab); keep = (c >= least * c.max())[lab]; new = np.cumsum(keep) - 1; return V[keep], new[F[keep[F[:, 0]]]]

def swell(P, wave, seed):      # calm, broad unevenness, -1..1, about `wave` metres from one swelling to the next
    lo = P.min(0) - wave; n = np.ceil((P.max(0) + wave - lo) / (wave / 2)).astype(int) + 2; g = gaussian_filter(np.random.default_rng(seed).normal(0, 1, n), 1.0); return np.clip(map_coordinates(g / (2 * g.std()), ((P - lo) / (wave / 2)).T, order=3, mode="nearest"), -1, 1)

def build(shape, h=.066):
    o = SHAPES[shape] if shape in SHAPES else GIANTS[shape][0] if shape in GIANTS else person(*map(float, shape.split(":")[1:3]), int(shape.split(":")[3])); rng = np.random.default_rng(o["seed"]); got = (GIANTS[shape][1] if shape in GIANTS else grow)(o, rng); E, B, fingers, pad, fork, lean = got[:6]; holes, homes = got[6:] if len(got) > 6 else ([], {}); F_ = []; tips = []
    for q, t in fingers:      # each living end: the branch runs on into one leading finger, the others leave it one after another, turning round it (never all from one point: that is a hand); at the rim they lean out
        out = np.array([q[0], 0, q[2]]) / o["R"]; up = K.unit(np.array([0, 1, 0]) + .42 * out * np.linalg.norm(out)); n = rng.choice([2, 3, 4, 5], p=[.2, .35, .3, .15]); a0 = rng.uniform(0, 6.28); T0 = K.unit(np.cross(up, [.3, .1, .9])); T1 = np.cross(up, T0); big = rng.uniform(.75, 1.25)      # no two hands: some ends are old and long, some have only just begun
        L0 = big * rng.uniform(1.05, 1.55); lead = K.unit(up + .7 * t)
        for k in range(n + 1):
            u = 0. if k == 0 else -.60 + 1.15 * (k - .5 + rng.uniform(-.35, .35)) / n; tilt = 0 if k == 0 else rng.uniform(.45, .98); a = a0 + 2.4 * k + rng.uniform(-.35, .35); d = lead if k == 0 else K.unit(up * math.cos(tilt) + (T0 * math.cos(a) + T1 * math.sin(a)) * math.sin(tilt)); L = L0 if k == 0 else big * rng.uniform(.5, 1.05) * (1 - .4 * max(u, 0)); p = q - t * .05 if k == 0 else q + (t * u if u < 0 else lead * u * L0); e = p + d * L * .55; w = rng.uniform(.82, 1.08); d2 = K.unit(d + up * .8); e2 = e + d2 * L * .45
            F_.append((np.array([p, e, e2]), np.array([R_END * .92, .118 * w, .080 * w]))); tips.append(e2)
            if L > .8 and rng.random() < .4:      # a finger that has begun to part again
                side = K.unit(np.cross(d2, rng.normal(0, 1, 3))); e3 = e + K.unit(d2 + .75 * side) * L * rng.uniform(.28, .45); F_.append((np.array([e - d * .06, (e + e3) / 2 + up * .02, e3]), np.array([.108 * w, .096 * w, .078 * w]))); tips.append(e3)
    allP = np.concatenate([b[0] for b in B] + [f[0] for f in F_]); S = K.Skin(allP.min(0) - .6, allP.max(0) + .4, h)
    S.lo[1] = max(S.lo[1], -1.0)
    for P, r, depth in B:
        line(S, P, r, {-1: .55, -2: .45}.get(depth, max(.06, .30 * r[0])))
    fat = max(1., 1.2 * h / .080)      # a finger thinner than the grid would end in a spike
    for P, r in F_: line(S, P, r * fat, .06)
    for _ in range(o.get("mounds", 3 if o["R"] > 6 else 2)):      # low mounds beside the foot, in families
        a = rng.uniform(0, 6.28); d = rng.uniform(3.6, 5.6) * o["H"] / 15; w = rng.uniform(.35, .8) * o["H"] / 15
        for j in range(3): c = np.array([math.cos(a) * d, -.15 * w, math.sin(a) * d]) + rng.normal(0, .55 * w, 3) * [1, .1, 1]; S.cone(c, c + [0, .35 * w, 0], w * (1, .7, .5)[j], w * (.8, .6, .45)[j], .12)
    for a, b, ra, rb in holes: S.cut(a, b, ra, rb, .5)
    V, F = S.mesh(); V, F = bodies(V, F); V, Wm = K.relax(V, F, 6); N = K.normals(V, F)
    dE = cKDTree(E).query(V)[0]; old = np.clip((dE - 1.6) / 4, 0, 1) if shape in GIANTS else 0 * dE; sw = swell(V, 2.0, o["seed"]); V = V + N * (old * (.13 * sw + .05 * swell(V, .75, o["seed"] + 1)))[:, None]; N = K.normals(V, F)      # old wood is not a pipe: it has thickened unevenly
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    tips = np.array(tips); d = cKDTree(tips).query(V)[0]; new = np.exp(-(d / .30) ** 2); dE = cKDTree(E).query(V)[0]; live = np.clip(1.25 - dE / 3.2, 0, 1); high = np.clip(V[:, 1] / fork[1], 0, 1)
    deep, lv, tp = map(K.srgb, (DEEP, LIVE, TIP)); under = np.clip(.62 + .38 * N[:, 1], 0, 1); m = (np.clip(.30 * high + .70 * live, 0, 1) * under)[:, None]; C = deep * (1 - m) + lv * m; t = (new ** 2 * .42)[:, None]; C = C * (1 - t) + tp * t; C = C * (1 + .10 * old * sw)[:, None]
    if homes.get("heart"):      # inside the hollow it is worn smooth and pale, so the light from above has something to fall on
        c = np.array(homes["heart"]); w = np.clip((o.get("room", 1.75) + .25 - np.hypot(V[:, 0] - c[0], V[:, 2] - c[2])) / .5, 0, 1) * np.clip(1.6 - V[:, 1] / 5.5, 0, 1); w = (np.clip(w * 1.6, 0, 1) * .55)[:, None]; C = C * (1 - w) + K.srgb("#f3b9c4") * w
    for _ in range(3): C = .5 * C + .5 * (Wm @ C)
    build.info = dict(ends=len(E), fingers=len(tips), branches=len(B), trunk=round(R_END * len(E) ** (1 / PIPE), 2), size=np.ptp(V, axis=0).round(1).tolist(), tris=len(F))
    build.record = dict(shape=shape, **{k_: v for k_, v in o.items()}, homes=homes, branches=[[np.round(P[:: max(1, len(P) // 4)], 2).tolist(), round(float(r[0]), 3), round(float(r[-1]), 3), int(d_)] for P, r, d_ in B], fingers=[np.round(P, 2).tolist() + [round(float(r[0]), 3)] for P, r in F_])      # what it is grown from, as data
    return dict(V=V, F=F, N=N, C=C, live=live, new=new)

from coral_giants import GIANTS

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or list(SHAPES): n, _, h = q.partition("@"); z = build(n, float(h or .066)); q = n.split(":")[0] + ("_" + h if h else ""); n = n.split(":")[0]; json.dump(build.record, open(os.path.join(out, "coral_tree_%s.json" % n), "w"), separators=(",", ":")); np.savez(os.path.join(out, "coral_tree_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("TREE", q, build.info)

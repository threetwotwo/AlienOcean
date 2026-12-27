#!/usr/bin/env python3
"""crest_grow.py 0.6.0 (rock cast, 27 Dec 2026): one buried rock under a group of corals that stands already. It comes out of the sand only where they grow, as a few broken crests; between them its beds run on under the sand.

Gary, 26 Dec: "Corals are growing on the sand bed again n they aren't supposed to do?" The corals of a finished picture must not move, so here the rock is grown for their feet, not the corals set on a rock.
  1. WANTED  every foot asks for rock at its own height, a hand's breadth wider than the coral; feet that belong together (`groups`) make one crest, and between two crests stays sand (`apart`).
  2. BEDS    all crests are cut from the same beds: planes that dip one way through the whole place, no two equally thick. So a crest ends in a broken step on its high side and runs out under the sand on the other, and all of them look the same way.
  3. JOINTS  a bed breaks along two families of joints, in blocks of a foot or two: no edge is drawn freely.
  4. FEET    where a bed's top misses a foot by a few centimetres it swells to meet it.
  5. WEAR    seams wash out, chips and pits are cast_grow.py's.
Record: {"seed", "feet": [[x, y, z, wide], ...] in the level's frame, "groups": [[numbers of feet], ...], "keep": [[x0, y0, x1, y1, metres to its left, to its right], ...] lanes that stay sand, "clear": [[x, y, r], ...] circles that stay sand,
         "dip": deg, "toward": bearing the beds dip to (deg), "thick": [least, most], "apart": m of sand between two crests, "wide": how far past a coral its rock goes, "past": {"0": the same for one crest}, "slant": how far the second family of joints is from square to the first (.15 = 62 degrees), "wild": share of the joints that never opened (.4), "warp": how much the joints wander (1), "small": m2, a block smaller than this belongs to its neighbour, "whole": [[[x, y], ...], ...] outlines inside which a bed was never broken (one long run beside short blocks: a row of equal ones is paving), "gone": [[[[x, y], ...], m], ...] outlines where so much of the upper bed is gone (a step, a chipped corner: a slab without one is a loaf), "more": [[[[x, y], ...], m, share of the dip (1)], ...] outlines where a bed comes out that far over the sand though the island has none there (a later one lies over an earlier one: a step), "struck": [[x, y, m over the sand, face x, y, z, m deep, m wide], ...] flat breaks that take a corner off, "calm": [[x, y, r], ...] circles without chance chips (one was an eye there), "rim": m, no edge of it is lower (.10), "hold": [[x, y, z], ...] tops that must stay (corals stand there already), "beds": [least, most] m between two seams on a broken face, "seam": [m deep, m half as wide], "hollow": m that the sand's wear took away under the lowest bed (0: a broken side that goes straight into the sand has no shade under it and reads as a loaf), "most": m over the sand, "show": m of rock over the sand at the foot of a coral that is sunk in it}
Or the outline comes from the island rock ("isle", 0.4.0): an island buried here shows a few square metres of its back, and that close its own relief, made for a rock 40 m long, is a smooth hump: it read as dough, and from behind as a crocodile (27 Dec, the garden's start). What shows of it is broken here once more, in beds and joints a hand and a foot wide: where it comes out, how high and which way it falls stays the island's.
        "isle": {"stones": [{"piece", "at"}, ...], "from": folder of the pieces, "least": m over the sand that counts as out (.04)}; "groups" is then not needed: every patch that comes out is one, and feet that stand on none are left out. "skirt": m the rock runs on round it (.35), "under": m under the sand there (.2)
usage: crest_grow.py <record.json> <level folder> <out.npz> [--cell 0.03]        prints how many feet touch rock. The piece's own frame is the level's, its origin at "at" in the file.
"""
import argparse, json, math, os, sys, time
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import grid as G
from cast_grow import chip, late, unit
from rock_way import Sand
from scipy import ndimage as ND
from scipy.ndimage import gaussian_filter, map_coordinates, label
UNDER = 0.42      # m under the sand the beds go on, where they can never be seen


def blocks(u, v, size, seed, wild=0.0):      # the plan cut by two families of joints: a number for every block. Joints are not evenly spaced, rows are shifted. (Counted from the place itself: from the level's middle the rows ended 30 m out, and the garden's start broke in strips 4 m long)
    rng = np.random.default_rng(seed); a = np.cumsum(rng.uniform(0.55, 1.6, 200)) * size + u.min() - 2 * size; i = np.searchsorted(a, u.ravel())
    if wild: i = np.maximum.accumulate(np.where(np.random.default_rng(seed + 1).random(400) < wild, -1, np.arange(400)))[i]      # some joints were never opened: rows of one height and blocks of one size are a wall somebody built
    off = rng.uniform(0, 1, 400)[i] * size; j = np.floor((v.ravel() + off) / (size * rng.uniform(0.7, 1.7 + 1.6 * wild, 400)[i])).astype(int); return np.unique(i * 100003 + j, return_inverse=True)[1].reshape(u.shape)


def shown(r, isle, sand, P, wide, h):      # what of the buried island comes near the sand: its corners and triangles; and the feet that stand on it, at the height it has there
    from scipy.spatial import cKDTree
    from finish_head import read_glb
    V, T = [], []; n = 0
    for s in isle['stones']:
        m = np.array(s['at'], float).reshape(3, 4); v, f = read_glb(os.path.join(isle['from'], s['piece'] + '.glb'))[:2]; v = v.astype(float) @ m[:, :3].T + m[:, 3]; k = (v[:, 2] > sand(v[:, 0], v[:, 1]) - 0.5)[f].any(1); u, q = np.unique(f[k], return_inverse=True); V.append(v[u]); T.append(q.reshape(-1, 3) + n); n += len(u)
    V, T = np.concatenate(V), np.concatenate(T); z = np.array([max(V[i, 2]) if i else -99.0 for i in cKDTree(V[:, :2]).query_ball_point(P[:, :2], 0.09)]); on = z > sand(P[:, 0], P[:, 1]) + isle.get('least', 0.04); P = np.c_[P[on, :2], z[on]]; out = V[V[:, 2] > sand(V[:, 0], V[:, 1])]; at = np.array([*(out[:, :2].min(0) + out[:, :2].max(0)) / 2, 0.0]); at[2] = float(sand(at[:1], at[1:2])[0])
    return dict(r), P, wide[on], at, (out[:, :2], V, T)


def patches(skin, lo2, h, X, S, least, P, r):      # for every patch of rock that comes out: how far each place is from it (< 0 inside); and the height of the rock there
    from rock_way import lay_down
    hi = np.full(X.T.shape, -99.0); lay_down(skin[1], skin[2], lo2[0], lo2[1], h, np.full(hi.shape, 99.0), hi); hi = hi.T; lab, n = label(ND.binary_opening(hi - S > least, iterations=2)); size = np.bincount(lab.ravel()); keep = [k for k in range(1, n + 1) if size[k] * h * h > 0.15]; near = [np.where(lab == k, -ND.distance_transform_edt(lab == k), ND.distance_transform_edt(lab != k)) * h for k in keep]
    q = ((P[:, :2] - lo2) / h).round().astype(int); mine = np.argmin([d[q[:, 0], q[:, 1]] for d in near], 0) if len(P) else np.zeros(0, int); r['groups'] = [np.flatnonzero(mine == g).tolist() for g in range(len(keep))]; return near, np.where(hi - S > least / 2, hi, -99.0)


def within(X, Y, poly):      # the cells inside a drawn outline (even-odd)
    q = np.array(poly, float); m = np.zeros(X.shape, bool)
    for (x0, y0), (x1, y1) in zip(q, np.roll(q, -1, 0)):
        if y0 != y1: m ^= ((Y >= min(y0, y1)) & (Y < max(y0, y1))) & (X < x0 + (Y - y0) * (x1 - x0) / (y1 - y0))
    return m


def grouped(B, few):      # splinters between two joints belong to the block they touch most: alone and a hand higher than what is round them they stand there like a fist
    for _ in range(3):
        n = np.bincount(B.ravel()); small = n[B] < few; out = B.copy()
        if not small.any(): break
        for b in np.unique(B[small]):
            w = np.argwhere(B == b); lo, hi = np.maximum(w.min(0) - 1, 0), w.max(0) + 2; c = B[lo[0]:hi[0], lo[1]:hi[1]]; e = c[ND.binary_dilation(c == b) & (c != b)]
            if len(e): out[B == b] = np.bincount(e).argmax()
        B = np.unique(out, return_inverse=True)[1].reshape(B.shape)
    return B


def grow(r, level, h=0.03, log=print):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); sand = Sand(level); F = np.array(r['feet'], float); isle = r.get('isle'); P, wide = F[:, :3], np.clip(F[:, 3], 0.15, 1.6); at = np.array([*P[:, :2].mean(0), 0.0]); at[2] = float(sand(at[:1], at[1:2])[0])
    if isle: r, P, wide, at, skin = shown(r, isle, sand, P, wide, h)
    lo2 = (P[:, :2] if not isle else skin[0]).min(0) - 2.2; n2 = np.ceil(((P[:, :2] if not isle else skin[0]).max(0) + 2.2 - lo2) / h).astype(int); X, Y = np.meshgrid(lo2[0] + np.arange(n2[0]) * h, lo2[1] + np.arange(n2[1]) * h, indexing='ij'); S = sand(X.ravel(), Y.ravel()).reshape(X.shape); q = ((P[:, :2] - lo2) / h).T; over = P[:, 2] - map_coordinates(S, q, order=1); P[:, 2] += np.clip(r.get('show', 0.0) - over, 0, None)      # a coral sunk in the sand met its rock down there, where nobody sees it: the rock comes up to `show` over the sand and takes the sand's place round its foot
    # sand that stays
    free = np.full(X.shape, 9.0)
    for x0, y0, x1, y1, left, right in r.get('keep', []): a, b = np.array([x0, y0]), np.array([x1, y1]); d = b - a; L = np.linalg.norm(d); d /= L; s = (X - a[0]) * d[0] + (Y - a[1]) * d[1]; t = (X - a[0]) * -d[1] + (Y - a[1]) * d[0]; e = np.maximum(np.maximum(-s, s - L), 0); free = np.minimum(free, np.hypot(np.where(t > 0, np.maximum(t - left, 0), np.maximum(-t - right, 0)), e) - ((e == 0) & (t < left) & (t > -right)) * 0.3)
    for x, y, c in r.get('clear', []): free = np.minimum(free, np.hypot(X - x, Y - y) - c)
    def soft(w, k): c = w / 4; m = np.ceil(np.array(X.shape) * h / c).astype(int) + 2; g = gaussian_filter(np.random.default_rng(r['seed'] + 40 + k).normal(size=(200, 200)), 4)[: m[0], : m[1]]; g = (g - g.mean()) / g.std(); return map_coordinates(g, [(X - lo2[0]) / c, (Y - lo2[1]) / c], order=1)      # (the same at every cell size)
    a = math.radians(r.get('toward', 215)); dip = np.array([math.cos(a), math.sin(a)]); st = np.array([-dip[1], dip[0]]); tilt = math.tan(math.radians(r.get('dip', 11))); u, v = X * dip[0] + Y * dip[1], X * st[0] + Y * st[1]; N = soft(0.5, 1); pu, pv = P[:, :2] @ dip, P[:, :2] @ st
    # which ground each crest asks for: a little past its corals, farther on its high side, where the bed ends in a step
    near = []
    for g_, g in enumerate(r['groups'] if not isle else []):
        past = r.get('past', {}).get(str(g_), r.get('wide', 0.2)); m = np.full(X.shape, 9.0)
        for i in g: du, dv = u - pu[i], v - pv[i]; m = np.minimum(m, np.hypot(np.where(du < 0, np.maximum(-du - r.get('lip', 0.22), 0), du), dv) - 0.30 * wide[i] - past)
        near.append(m)
    if isle: near, back = patches(skin, lo2, h, X, S, isle.get('least', 0.04), P, r)
    near = np.array(near); one = near.argmin(0); m = near.min(0); two = np.sort(near, 0)[1] - m if len(near) > 1 else np.full(X.shape, 9.0); edge = np.maximum(np.maximum(m + 0.06 * N, r.get('apart', 0.35) / 2 - two / 2), 0.10 - free)
    # beds broken into blocks: a block is there or gone, whole, and its top is one flat face that dips with all the others
    w_ = r.get('warp', 1.0); ju, jv = u + 0.36 * v + w_ * (0.10 * soft(0.9, 3) + 0.045 * soft(0.28, 6)), v + r.get('slant', -0.22) * u + w_ * (0.12 * soft(0.8, 4) + 0.045 * soft(0.28, 7)); B = blocks(ju, jv, r.get('block', 0.5), r['seed'] + 5, r.get('wild', 0.0)) * len(near) + one; B = np.unique(B, return_inverse=True)[1].reshape(X.shape); B = grouped(B, r['small'] / h ** 2) if r.get('small') else B; nb = B.max() + 1; cnt = np.bincount(B.ravel()); mean = lambda f: np.bincount(B.ravel(), f.ravel(), nb) / cnt
    grp, bu, bx, by = mean(one.astype(float)).round().astype(int), mean(u), mean(X), mean(Y); fb = B[tuple(np.clip(q.round().astype(int), 0, np.array([B.shape]).T - 1))]; there = mean(edge) < 0.0; level_ = P[:, 2] - 0.015 + tilt * pu      # (each foot's own bed: the height that plane has at u = 0)
    own = isle and np.bincount(B.ravel(), np.where(back > -90, back + tilt * u, 0).ravel(), nb) / np.maximum(np.bincount(B.ravel(), (back > -90).ravel(), nb), 1)      # the height the island's back has over a block, along the beds
    top = np.zeros(nb); th = r.get('thick', [0.07, 0.18]); jump = rng.normal(0, 1, nb); lean = rng.normal(0, r.get('lean', 0.035), (nb, 2))
    for b in range(nb):
        g = np.array(r['groups'][grp[b]], int); on = np.flatnonzero(fb == b)
        if len(on): top[b] = np.median(level_[on]); there[b] = True
        else: k = np.exp(-((P[g, 0] - bx[b]) ** 2 + (P[g, 1] - by[b]) ** 2) / (2 * 0.45 ** 2)) + 1e-9; top[b] = (own[b] if isle else (k * level_[g]).sum() / k.sum()) + (np.clip(jump[b], -1.4, 1.2) * rng.uniform(*th) if rng.random() < r.get('steps', 0.45) and cnt[b] * h * h > 0.12 else 0.0)      # (most joints are closed: a step at every one is a pavement, and a small block that stands up alone is a loaf)
    if isle:      # a crumb of it that comes out alone lies there like something dropped
        lab, k = label(there[B]); lone = np.bincount(lab.ravel()) * h * h < 0.5; lone[0] = False; lone[np.unique(lab[tuple(np.clip(q.round().astype(int), 0, np.array([lab.shape]).T - 1))])] = False; there[np.unique(B[lone[lab]])] = False
    H = top[B] - tilt * u + lean[B, 0] * (u - bu[B]) + lean[B, 1] * (v - mean(v)[B]) + 0.012 * N; o = H - S; most = r.get('most', 0.9); H = np.where(o > most, S + most + 0.25 * (o - most), H)
    bare = mean(np.maximum(H - S, 0)); there &= (bare > r.get('least', 0.05)) | np.isin(np.arange(nb), fb)      # (rock a finger over the sand looks like spilt dough: it is there with its edge, or gone)
    # what the place asks of single beds, by name: a run that was never broken, a piece of the upper bed that is gone. Their outlines wander like every other joint; under a foot the top stays (`hold`)
    wx, wy = X + 0.05 * soft(0.32, 9), Y + 0.05 * soft(0.32, 10)
    for poly in r.get('whole', []):
        m_ = within(wx, wy, poly) & there[B] & (H > S)
        if m_.any(): A = np.c_[X[m_], Y[m_], np.ones(m_.sum())]; H[m_] = A @ np.linalg.lstsq(A, H[m_], rcond=None)[0] + 0.012 * N[m_]; B = np.where(m_, len(there), B); there = np.r_[there, True]
    for poly, drop in r.get('gone', []):
        m_ = within(wx, wy, poly) & there[B]
        if m_.any(): H[m_] -= drop; B = np.where(m_, len(there), B); there = np.r_[there, np.median((H - S)[m_]) > 0.02]
    for poly, high_, *dips in r.get('more', []):      # a bed the place needs where none came out: under a coral wider than its rock, between two blocks that stood there like stepping stones. It dips with all the others (or that share of it: a long one would dive under sand that rises)
        m_ = within(wx, wy, poly); d_ = dips[0] if dips else 1.0
        if m_.any(): A = np.c_[X[m_], Y[m_], np.ones(m_.sum())]; f_ = np.linalg.lstsq(A, S[m_], rcond=None)[0]; lies = f_[0] * X + f_[1] * Y + f_[2]; falls = np.mean(S[m_] + tilt * u[m_]) - tilt * u; H = np.where(m_, high_ + d_ * falls + (1 - d_) * lies + 0.012 * N, H); B = np.where(m_, len(there), B); there = np.r_[there, True]
    if r.get('hold'): P = np.array(r['hold'], float) + [0, 0, 0.015]      # (in place of the feet it was grown for: a coral that has moved since would leave a knob behind)
    if isle:      # rock ends in an edge a hand high or it is not there: where a bed runs out under the sand at 8 degrees it lay there like cardboard. So a foot asks for that much at least, its block comes up whole, and what is lower is cut
        rm = r.get('rim', 0.10); q = ((P[:, :2] - lo2) / h).T; P[:, 2] = np.maximum(P[:, 2], map_coordinates(S, q, order=1) + rm + 0.045); fb = B[tuple(np.clip(q.round().astype(int), 0, np.array([B.shape]).T - 1))]; up = P[:, 2] - 0.015 - map_coordinates(H, q, order=1)
        for b in np.unique(fb): l_ = np.median(up[fb == b]); H = np.where(B == b, H + max(l_, 0.0), H) if l_ > 0.02 else H; there[b] = True
        thin = there[B] & (H - S < rm * (1 + 0.35 * soft(0.25, 11))); B = np.where(thin, len(there), B); there = np.r_[there, False]
        lab, k = label(there[B]); lone = np.bincount(lab.ravel()) * h * h < 0.35; lone[0] = False; lone[np.unique(lab[tuple(np.clip(q.round().astype(int), 0, np.array([lab.shape]).T - 1))])] = False; B = np.where(lone[lab], len(there) - 1, B)
    q = ((P[:, :2] - lo2) / h).T
    under, rim = (r.get('under', 0.2), r.get('skirt', 0.35)) if isle else (UNDER, 1.5); on = there[B]; on[tuple(np.clip(q.round().astype(int), 0, np.array([on.shape]).T - 1))] = True; far = ND.distance_transform_edt(~on) * h if isle else m      # what lies under the sand is never seen: no more of it than a drift may lay bare (with a skirt of 1.5 m two thirds of the first one's skin and maps lay in the sand)
    R = np.where(there[B] & (free > 0.02), H - S, -under * 0.35 - 0.1 * np.clip(far, 0, 2)); R = np.where(far > rim + 0.1, -9.0, R); e = P[:, 2] - 0.015 - map_coordinates(S + R, q, order=1)
    for sg in (0.11, 0.08, 0.06):
        f = c = 0
        for i in range(len(P)): k = np.exp(-((X - P[i, 0]) ** 2 + (Y - P[i, 1]) ** 2) / (2 * sg * sg)); f = f + k * np.clip(e[i], -0.2, 0.2); c = c + k
        R = R + f / (c + 0.08); e = P[:, 2] - 0.015 - map_coordinates(S + R, q, order=1)
    H = S + R; seam = ND.distance_transform_edt(~((B != np.roll(B, 1, 0)) | (B != np.roll(B, 1, 1)))) * h; fd = np.min([np.hypot(X - x, Y - y) for x, y in P[:, :2]], 0); H = H - gaussian_filter(np.where(R > -0.05, 0.05 * np.exp(-(seam / 0.02) ** 2) * np.clip((fd - 0.06) / 0.1, 0, 1) * np.clip(1.6 * soft(0.7, 8) - 0.8, 0, 1), 0), 0.03 / h)      # here and there a joint stands open (softened by a cell: across the grid its line was a saw)
    plane = lambda z: z + tilt * u + 0.03 * soft(1.3, 2); th = np.where(rng.random(400) < 0.3, rng.uniform(0.05, 0.10, 400), rng.uniform(*r.get('beds', [0.18, 0.46]), 400)); T = np.cumsum(th); T += (S.min() + tilt * u.min() - 1.5) - T[0]
    # the body: under that skin, down to a floor in the sand
    lo = np.array([*lo2, min(S[far < rim + 0.1].min() - under - 0.3, 99)]); hi = H[far < rim + 0.1].max() + 0.3; n = np.array([*n2, int((hi - lo[2]) / h) + 1]); z = (lo[2] + np.arange(n[2]) * h)[None, None]; gx, gy = np.gradient(gaussian_filter(H, 1.0), h); s = 1 / np.sqrt(1 + np.minimum(gx * gx + gy * gy, 30))
    d = np.empty((*H.shape, n[2]), np.float32)
    for k_, zz in enumerate(z.ravel()): a_ = H - zz; o_ = a_ > 0; f_ = gaussian_filter(np.where(o_, ND.distance_transform_edt(o_), -ND.distance_transform_edt(~o_)) * h, 1.2, mode='nearest') if o_.any() and not o_.all() else np.sign(a_) * 0.4; d[..., k_] = np.sign(f_) * np.minimum(np.abs(f_), np.where(np.sign(a_) == np.sign(f_), np.abs(a_), 0.4))      # (a height alone rounds every broken edge like a loaf)
    # what wears a broken side is as big as the side is high: a seam and chips made for a step of 40 cm were eye holes and a mouth in one of 13
    foot_ = np.clip(1.6 - np.abs(z - ND.minimum_filter(H, 2 * int(round(0.06 / h)) + 1)[..., None]) / (2 * h), 0, 1).astype(np.float32) if isle else 0.0; d = d * (1 - foot_) + ND.gaussian_filter(d, (1.6, 1.6, 0.6)) * foot_ if isle else d; del foot_      # (where a step stands on the bed below, the grid's stair stood out as a row of teeth)
    d = np.clip(d, -0.4, 0.4); W = z + plane(0.0)[..., None]; ib = np.clip(np.searchsorted(T, W.ravel()), 1, 399); lo_ = np.abs(W.ravel() - T[ib - 1]); hi_ = np.abs(W.ravel() - T[ib]); near_bed = np.minimum(lo_, hi_).reshape(W.shape); open_ = (np.random.default_rng(r['seed'] + 4).random(400) ** 1.6)[np.where(lo_ < hi_, ib - 1, ib)].reshape(W.shape); steep = gaussian_filter(np.clip((1 - s) * 2.2, 0, 1), 0.04 / h if isle else 0)[..., None]; hard = np.random.default_rng(r['seed'] + 3).uniform(0, 1, 400)[np.clip(np.searchsorted(T, W.ravel()), 0, 399)].reshape(W.shape)
    cut_, half = r.get('seam', [0.085, 0.022]); w3 = 2 * int(round(0.12 / h)) + 1; high = np.clip(ND.gaussian_filter(ND.maximum_filter(np.maximum(H, S), w3) - ND.minimum_filter(np.maximum(H, S), w3), 2), 0.0, 1.0) if isle else np.full(H.shape, 9.0); cut_, dug = np.minimum(cut_, 0.35 * high)[..., None], np.minimum(r.get('hollow', 0.0), 0.4 * high)[..., None]; d = d - (steep * (cut_ * open_ * np.exp(-(near_bed / half) ** 2) * np.clip(0.7 + 0.5 * N, 0, 1)[..., None] + np.minimum(0.05, 0.2 * high)[..., None] * hard + dug * np.exp(-((z - S[..., None]) / 0.07) ** 2) * np.clip(0.55 + 0.6 * soft(0.7, 8), 0, 1)[..., None])).astype(np.float32); d = np.minimum(d, np.clip(z - (S - under - 0.15)[..., None], -0.4, 0.4)).astype(np.float32); d = np.minimum(d, np.clip(rim - far, -0.4, 0.4)[..., None]).astype(np.float32); d = G.redistance(d, h, 0.4)
    e3 = d - G.blur(d, max(2, int(round(0.08 / h)))); c = np.argwhere(np.abs(d) < 0.6 * h); c = c[lo[2] + c[:, 2] * h > S[c[:, 0], c[:, 1]] - 0.1]; ft = np.min(np.hypot(*(lo2[k] + c[:, k:k + 1] * h - P[None, :, k] for k in (0, 1))), 1); w = np.clip(e3[c[:, 0], c[:, 1], c[:, 2]] - 0.015, 0, None) ** 1.5 * np.clip((ft - 0.12) / 0.2, 0, 1) + 1e-12; Q = []      # (never under a foot)
    for q_ in r.get('struck', []): w = w * (np.hypot(lo[0] + c[:, 0] * h - q_[0], lo[1] + c[:, 1] * h - q_[1]) > 1.6 * q_[7])      # (no chance chip on a break the place asked for)
    for x_, y_, r_ in r.get('calm', []): w = w * (np.hypot(lo[0] + c[:, 0] * h - x_, lo[1] + c[:, 1] * h - y_) > r_)      # (nor where one was an eye)
    for i in range(r.get('chips', 90)): o_ = rng.choice(len(c), p=w / w.sum()); p = c[o_]; g = unit(unit(np.array(G.grad(d, *map(float, p), 4.0))) + rng.normal(0, 0.35, 3)); big = 0.26 * (i / 3 + 1) ** -0.45; big = min(big, 0.45 * ft[o_], 0.6 * high[p[0], p[1]] + 0.02) if isle else big; Q.append([*(lo + p * h), *g, 0.28 * big, 2.0 * big]); w = w * (1 - np.exp(-(((c - p) * h) ** 2).sum(1) / (2.0 * big) ** 2))
    for x_, y_, up_, *g_, deep_, reach_ in r.get('struck', []): Q.append([x_, y_, up_ + float(sand(np.array([x_]), np.array([y_]))[0]), *unit(np.array(g_, float)), deep_, reach_])      # breaks the place asks for by name: a flat face
    d = G.redistance(chip(d, lo, h, np.array(Q)), h, 0.4); rad = r.get('round', 0.03); b1, b2 = G.blur(d, max(1, int(round(0.4 * rad / h)))), G.blur(d, max(2, int(round(1.2 * rad / h)))); d = late(d, b1, b2, lo, h, r['seed'] + 200, 0.5, np.array([-math.sin(math.atan(tilt)) * dip[0], -math.sin(math.atan(tilt)) * dip[1], math.cos(math.atan(tilt))]), 0.0, r.get('pit', 0.5), 0.008); d = G.redistance(d, h, 0.4)
    lab, k = label(d > 0); few = np.bincount(lab.ravel()) * h ** 3 < 0.004; few[0] = False; d = np.where(few[lab], -h, d) if few.any() else d; d = G.redistance(d, h, 0.4) if few.any() else d      # (a crumb the wear cut loose hangs in the water)
    ix = np.array(((P - [0, 0, 0.0]) - lo) / h).T; miss = map_coordinates(d, ix, order=1, mode='nearest'); out = ((d > 0) & (z > S[..., None])).any(2); from_ = lambda x: 100 * (np.abs(miss) < x).mean()
    lab, cnt = label(out); A = sorted((np.bincount(lab.ravel())[1:] * h * h).round(1))[::-1]; log('feet within 5 cm of the skin %.0f %%, 10 cm %.0f %%, 25 cm %.0f %%; %.0f m2 over the sand, crests of %s m2, highest %.2f m, %.0f s' % (from_(.05), from_(.10), from_(.25), out.sum() * h * h, ', '.join(map(str, [float(x) for x in A if x > 0.3])), ((d > 0) * (z - S[..., None])).max(), time.time() - t0))
    return dict(d=d.astype(np.float32), lo=(lo - at).astype(float), h=h, at=at)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('record', 'level', 'out')]; ap.add_argument('--cell', type=float, default=0.03); a = ap.parse_args(); np.savez(a.out, **grow(json.load(open(a.record)), a.level, a.cell))


if __name__ == '__main__': main()

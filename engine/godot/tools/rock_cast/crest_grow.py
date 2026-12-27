#!/usr/bin/env python3
"""crest_grow.py 0.3.0 (rock cast, 27 Dec 2026): one buried rock under a group of corals that stands already. It comes out of the sand only where they grow, as a few broken crests; between them its beds run on under the sand.

Gary, 26 Dec: "Corals are growing on the sand bed again n they aren't supposed to do?" The corals of a finished picture must not move, so here the rock is grown for their feet, not the corals set on a rock.
  1. WANTED  every foot asks for rock at its own height, a hand's breadth wider than the coral; feet that belong together (`groups`) make one crest, and between two crests stays sand (`apart`).
  2. BEDS    all crests are cut from the same beds: planes that dip one way through the whole place, no two equally thick. So a crest ends in a broken step on its high side and runs out under the sand on the other, and all of them look the same way.
  3. JOINTS  a bed breaks along two families of joints, in blocks of a foot or two: no edge is drawn freely.
  4. FEET    where a bed's top misses a foot by a few centimetres it swells to meet it.
  5. WEAR    seams wash out, chips and pits are cast_grow.py's.
Record: {"seed", "feet": [[x, y, z, wide], ...] in the level's frame, "groups": [[numbers of feet], ...], "keep": [[x0, y0, x1, y1, metres to its left, to its right], ...] lanes that stay sand, "clear": [[x, y, r], ...] circles that stay sand,
         "dip": deg, "toward": bearing the beds dip to (deg), "thick": [least, most], "apart": m of sand between two crests, "wide": how far past a coral its rock goes, "past": {"0": the same for one crest}, "most": m over the sand, "show": m of rock over the sand at the foot of a coral that is sunk in it}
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


def blocks(u, v, size, seed):      # the plan cut by two families of joints: a number for every block. Joints are not evenly spaced, rows are shifted
    rng = np.random.default_rng(seed); a = np.cumsum(rng.uniform(0.55, 1.6, 200)) * size - 60 * size; i = np.searchsorted(a, u.ravel()); off = rng.uniform(0, 1, 400)[i] * size; j = np.floor((v.ravel() + off) / (size * rng.uniform(0.7, 1.7, 400)[i])).astype(int); return np.unique(i * 100003 + j, return_inverse=True)[1].reshape(u.shape)


def grow(r, level, h=0.03, log=print):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); sand = Sand(level); F = np.array(r['feet'], float); P, wide = F[:, :3], np.clip(F[:, 3], 0.15, 1.6); at = np.array([*P[:, :2].mean(0), 0.0]); at[2] = float(sand(at[:1], at[1:2])[0])
    lo2 = P[:, :2].min(0) - 2.2; n2 = np.ceil((P[:, :2].max(0) + 2.2 - lo2) / h).astype(int); X, Y = np.meshgrid(lo2[0] + np.arange(n2[0]) * h, lo2[1] + np.arange(n2[1]) * h, indexing='ij'); S = sand(X.ravel(), Y.ravel()).reshape(X.shape); q = ((P[:, :2] - lo2) / h).T; over = P[:, 2] - map_coordinates(S, q, order=1); P[:, 2] += np.clip(r.get('show', 0.0) - over, 0, None)      # a coral sunk in the sand met its rock down there, where nobody sees it: the rock comes up to `show` over the sand and takes the sand's place round its foot
    # sand that stays
    free = np.full(X.shape, 9.0)
    for x0, y0, x1, y1, left, right in r.get('keep', []): a, b = np.array([x0, y0]), np.array([x1, y1]); d = b - a; L = np.linalg.norm(d); d /= L; s = (X - a[0]) * d[0] + (Y - a[1]) * d[1]; t = (X - a[0]) * -d[1] + (Y - a[1]) * d[0]; e = np.maximum(np.maximum(-s, s - L), 0); free = np.minimum(free, np.hypot(np.where(t > 0, np.maximum(t - left, 0), np.maximum(-t - right, 0)), e) - ((e == 0) & (t < left) & (t > -right)) * 0.3)
    for x, y, c in r.get('clear', []): free = np.minimum(free, np.hypot(X - x, Y - y) - c)
    def soft(w, k): c = w / 4; m = np.ceil(np.array(X.shape) * h / c).astype(int) + 2; g = gaussian_filter(np.random.default_rng(r['seed'] + 40 + k).normal(size=(200, 200)), 4)[: m[0], : m[1]]; g = (g - g.mean()) / g.std(); return map_coordinates(g, [(X - lo2[0]) / c, (Y - lo2[1]) / c], order=1)      # (the same at every cell size)
    a = math.radians(r.get('toward', 215)); dip = np.array([math.cos(a), math.sin(a)]); st = np.array([-dip[1], dip[0]]); tilt = math.tan(math.radians(r.get('dip', 11))); u, v = X * dip[0] + Y * dip[1], X * st[0] + Y * st[1]; N = soft(0.5, 1); pu, pv = P[:, :2] @ dip, P[:, :2] @ st
    # which ground each crest asks for: a little past its corals, farther on its high side, where the bed ends in a step
    near = []
    for g_, g in enumerate(r['groups']):
        past = r.get('past', {}).get(str(g_), r.get('wide', 0.2)); m = np.full(X.shape, 9.0)
        for i in g: du, dv = u - pu[i], v - pv[i]; m = np.minimum(m, np.hypot(np.where(du < 0, np.maximum(-du - r.get('lip', 0.22), 0), du), dv) - 0.30 * wide[i] - past)
        near.append(m)
    near = np.array(near); one = near.argmin(0); m = near.min(0); two = np.sort(near, 0)[1] - m if len(near) > 1 else np.full(X.shape, 9.0); edge = np.maximum(np.maximum(m + 0.06 * N, r.get('apart', 0.35) / 2 - two / 2), 0.10 - free)
    # beds broken into blocks: a block is there or gone, whole, and its top is one flat face that dips with all the others
    ju, jv = u + 0.36 * v + 0.10 * soft(0.9, 3) + 0.045 * soft(0.28, 6), v - 0.22 * u + 0.12 * soft(0.8, 4) + 0.045 * soft(0.28, 7); B = blocks(ju, jv, r.get('block', 0.5), r['seed'] + 5) * len(near) + one; B = np.unique(B, return_inverse=True)[1].reshape(X.shape); nb = B.max() + 1; cnt = np.bincount(B.ravel()); mean = lambda f: np.bincount(B.ravel(), f.ravel(), nb) / cnt
    grp, bu, bx, by = mean(one.astype(float)).round().astype(int), mean(u), mean(X), mean(Y); fb = B[tuple(np.clip(q.round().astype(int), 0, np.array([B.shape]).T - 1))]; there = mean(edge) < 0.0; level_ = P[:, 2] - 0.015 + tilt * pu      # (each foot's own bed: the height that plane has at u = 0)
    top = np.zeros(nb); th = r.get('thick', [0.07, 0.18]); jump = rng.normal(0, 1, nb); lean = rng.normal(0, r.get('lean', 0.035), (nb, 2))
    for b in range(nb):
        g = np.array(r['groups'][grp[b]]); on = np.flatnonzero(fb == b)
        if len(on): top[b] = np.median(level_[on]); there[b] = True
        else: k = np.exp(-((P[g, 0] - bx[b]) ** 2 + (P[g, 1] - by[b]) ** 2) / (2 * 0.45 ** 2)) + 1e-9; top[b] = (k * level_[g]).sum() / k.sum() + (np.clip(jump[b], -1.4, 1.2) * rng.uniform(*th) if rng.random() < r.get('steps', 0.45) and cnt[b] * h * h > 0.12 else 0.0)      # (most joints are closed: a step at every one is a pavement, and a small block that stands up alone is a loaf)
    H = top[B] - tilt * u + lean[B, 0] * (u - bu[B]) + lean[B, 1] * (v - mean(v)[B]) + 0.012 * N; o = H - S; most = r.get('most', 0.9); H = np.where(o > most, S + most + 0.25 * (o - most), H)
    bare = mean(np.maximum(H - S, 0)); there &= (bare > r.get('least', 0.05)) | np.isin(np.arange(nb), fb)      # (rock a finger over the sand looks like spilt dough: it is there with its edge, or gone)
    R = np.where(there[B] & (free > 0.02), H - S, -UNDER * 0.35 - 0.1 * np.clip(m, 0, 2)); R = np.where(m > 1.6, -9.0, R); e = P[:, 2] - 0.015 - map_coordinates(S + R, q, order=1)
    for sg in (0.11, 0.08, 0.06):
        f = c = 0
        for i in range(len(P)): k = np.exp(-((X - P[i, 0]) ** 2 + (Y - P[i, 1]) ** 2) / (2 * sg * sg)); f = f + k * np.clip(e[i], -0.2, 0.2); c = c + k
        R = R + f / (c + 0.08); e = P[:, 2] - 0.015 - map_coordinates(S + R, q, order=1)
    H = S + R; seam = ND.distance_transform_edt(~((B != np.roll(B, 1, 0)) | (B != np.roll(B, 1, 1)))) * h; fd = np.min([np.hypot(X - x, Y - y) for x, y in P[:, :2]], 0); H = H - np.where(R > -0.05, 0.05 * np.exp(-(seam / 0.02) ** 2) * np.clip((fd - 0.06) / 0.1, 0, 1) * np.clip(1.6 * soft(0.7, 8) - 0.8, 0, 1), 0)      # here and there a joint stands open
    plane = lambda z: z + tilt * u + 0.03 * soft(1.3, 2); th = np.where(rng.random(400) < 0.3, rng.uniform(0.05, 0.10, 400), rng.uniform(0.18, 0.46, 400)); T = np.cumsum(th); T += (S.min() + tilt * u.min() - 1.5) - T[0]
    # the body: under that skin, down to a floor in the sand
    lo = np.array([*lo2, min(S[m < 1.6].min() - UNDER - 0.3, 99)]); hi = H[m < 1.6].max() + 0.3; n = np.array([*n2, int((hi - lo[2]) / h) + 1]); z = (lo[2] + np.arange(n[2]) * h)[None, None]; gx, gy = np.gradient(gaussian_filter(H, 1.0), h); s = 1 / np.sqrt(1 + np.minimum(gx * gx + gy * gy, 30))
    d = np.empty((*H.shape, n[2]), np.float32)
    for k_, zz in enumerate(z.ravel()): a_ = H - zz; o_ = a_ > 0; f_ = gaussian_filter(np.where(o_, ND.distance_transform_edt(o_), -ND.distance_transform_edt(~o_)) * h, 1.2, mode='nearest') if o_.any() and not o_.all() else np.sign(a_) * 0.4; d[..., k_] = np.sign(f_) * np.minimum(np.abs(f_), np.where(np.sign(a_) == np.sign(f_), np.abs(a_), 0.4))      # (a height alone rounds every broken edge like a loaf)
    d = np.clip(d, -0.4, 0.4); W = z + plane(0.0)[..., None]; ib = np.clip(np.searchsorted(T, W.ravel()), 1, 399); lo_ = np.abs(W.ravel() - T[ib - 1]); hi_ = np.abs(W.ravel() - T[ib]); near_bed = np.minimum(lo_, hi_).reshape(W.shape); open_ = (np.random.default_rng(r['seed'] + 4).random(400) ** 1.6)[np.where(lo_ < hi_, ib - 1, ib)].reshape(W.shape); steep = np.clip((1 - s) * 2.2, 0, 1)[..., None]; hard = np.random.default_rng(r['seed'] + 3).uniform(0, 1, 400)[np.clip(np.searchsorted(T, W.ravel()), 0, 399)].reshape(W.shape)
    d = d - (steep * (0.085 * open_ * np.exp(-(near_bed / 0.022) ** 2) * np.clip(0.7 + 0.5 * N, 0, 1)[..., None] + 0.05 * hard)).astype(np.float32); d = np.minimum(d, np.clip(z - (S - UNDER - 0.15)[..., None], -0.4, 0.4)).astype(np.float32); d = np.minimum(d, np.clip(1.5 - m, -0.4, 0.4)[..., None]).astype(np.float32); d = G.redistance(d, h, 0.4)
    e3 = d - G.blur(d, max(2, int(round(0.08 / h)))); c = np.argwhere(np.abs(d) < 0.6 * h); c = c[lo[2] + c[:, 2] * h > S[c[:, 0], c[:, 1]] - 0.1]; ft = np.min(np.hypot(*(lo2[k] + c[:, k:k + 1] * h - P[None, :, k] for k in (0, 1))), 1); w = np.clip(e3[c[:, 0], c[:, 1], c[:, 2]] - 0.015, 0, None) ** 1.5 * np.clip((ft - 0.12) / 0.2, 0, 1) + 1e-12; Q = []      # (never under a foot)
    for i in range(r.get('chips', 90)): p = c[rng.choice(len(c), p=w / w.sum())]; g = unit(unit(np.array(G.grad(d, *map(float, p), 4.0))) + rng.normal(0, 0.35, 3)); big = 0.26 * (i / 3 + 1) ** -0.45; Q.append([*(lo + p * h), *g, 0.28 * big, 2.0 * big]); w = w * (1 - np.exp(-(((c - p) * h) ** 2).sum(1) / (2.0 * big) ** 2))
    d = G.redistance(chip(d, lo, h, np.array(Q)), h, 0.4); rad = r.get('round', 0.03); b1, b2 = G.blur(d, max(1, int(round(0.4 * rad / h)))), G.blur(d, max(2, int(round(1.2 * rad / h)))); d = late(d, b1, b2, lo, h, r['seed'] + 200, 0.5, np.array([-math.sin(math.atan(tilt)) * dip[0], -math.sin(math.atan(tilt)) * dip[1], math.cos(math.atan(tilt))]), 0.0, r.get('pit', 0.5), 0.008); d = G.redistance(d, h, 0.4)
    ix = np.array(((P - [0, 0, 0.0]) - lo) / h).T; miss = map_coordinates(d, ix, order=1, mode='nearest'); out = ((d > 0) & (z > S[..., None])).any(2); from_ = lambda x: 100 * (np.abs(miss) < x).mean()
    lab, cnt = label(out); A = sorted((np.bincount(lab.ravel())[1:] * h * h).round(1))[::-1]; log('feet within 5 cm of the skin %.0f %%, 10 cm %.0f %%, 25 cm %.0f %%; %.0f m2 over the sand, crests of %s m2, highest %.2f m, %.0f s' % (from_(.05), from_(.10), from_(.25), out.sum() * h * h, ', '.join(map(str, [float(x) for x in A if x > 0.3])), ((d > 0) * (z - S[..., None])).max(), time.time() - t0))
    return dict(d=d.astype(np.float32), lo=(lo - at).astype(float), h=h, at=at)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('record', 'level', 'out')]; ap.add_argument('--cell', type=float, default=0.03); a = ap.parse_args(); np.savez(a.out, **grow(json.load(open(a.record)), a.level, a.cell))


if __name__ == '__main__': main()

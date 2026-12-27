#!/usr/bin/env python3
"""isle_jobs.py 0.1.0 (rock cast, 27 Dec 2026): what can a world be built from this rock? Buries one island rock many ways and counts what each burial is good for.

Gary, 27 Dec: "Keep experimenting with the shapes, to find ideal ones to use as building blocks for world building."
A good building block is not a handsome rock but one that does many jobs. The jobs are what a swimmer needs from rock (plans/open_world_map: follow, pass through, aim at, rest under, turn into) and what grows needs (stand on):
  wall   a face over 4 m high she can follow for 12 m and more                    gate   a roofed way right through, 2.2 m wide and high, open at two ends
  peak   over 5 m high, and at half its height no wider than 1.2 times that       shelf  level rock over the sand, 1.5 m wide and 8 m2 or more: where corals can stand
  roof   rock over open water, 1.5 to 6 m high, 8 m2 or more: a place to rest     lane   open to the sky, 2 to 6 m wide between two walls over 2.5 m, 8 m long (few single rocks have one: two burials facing each other make it)
  bay    sand with rock over 2 m high round more than 200 degrees of it, 25 m2 or more
Each burial: any side up, any bearing, 35 to 85 % of its height under level sand. A job is worth having when at least one burial in ten does it: then a search (isle_lay.py) finds it for any place.
The last number says how soon the rock gives itself away: how often two burials of it look more alike in outline than burials of two different rocks (.5 = never, 1 = always).

usage: isle_jobs.py <field.npz from isle_grow.py> ... [--n 60] [--out jobs.json]
"""
import argparse, json, math, sys
import numpy as np
from scipy import ndimage as ND
JOBS = ('wall', 'gate', 'peak', 'shelf', 'roof', 'lane', 'bay'); C = 0.5


def turned(rng): q = rng.normal(size=4); w, x, y, z = q / np.linalg.norm(q); return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def stand(P, R, under):
    """Rock over the sand, cells of half a metre: [x, y, up], a margin of 6 m of open water round it."""
    Q = P @ R.T; lo, hi = Q[:, 2].min(), Q[:, 2].max(); Q = Q[Q[:, 2] > lo + under * (hi - lo)]; a = Q.min(0); a[2] = lo + under * (hi - lo); i = np.floor((Q - a) / C).astype(int) + [12, 12, 0]; V = np.zeros(i.max(0) + [13, 13, 5], bool); V[tuple(i.T)] = True; return ND.binary_closing(np.pad(V, ((0, 0), (0, 0), (1, 1)), mode='edge'))[:, :, 1:-1] | V


def jobs(V):
    o = dict.fromkeys(JOBS, 0.0); H = np.where(V.any(2), V.shape[2] - V[:, :, ::-1].argmax(2), 0) * C      # top of the rock
    def largest(M, link=None):
        L, n = ND.label(M, link); return (L, n, np.bincount(L.ravel())[1:]) if n else (L, 0, np.zeros(1))
    out = largest(~V.any(2)); sea = out[0] == (np.argmax(out[2]) + 1); edge = ND.binary_dilation(sea) & (ND.maximum_filter(np.where(V.any(2), H, 0), 5) > 4) & V.any(2); L, n, s = largest(edge, np.ones((3, 3)))      # wall: the longest run of the foot under a face over 4 m
    if n: p = np.argwhere(L == np.argmax(s) + 1); o['wall'] = float(np.linalg.norm(np.ptp(p, axis=0)) * C)
    room = ND.distance_transform_edt(np.pad(~V, ((0, 0), (0, 0), (1, 1)), constant_values=((0, 0), (0, 0), (0, 1))))[:, :, 1:-1] * C > 1.05; over = np.flip(np.maximum.accumulate(np.flip(V, 2), 2), 2); inn = room & over; L, n, s = largest(inn)      # gate: roomy water under a roof that meets the open roomy water in two places apart
    for k in np.argsort(-s)[:4] if n else []:
        A = L == k + 1; m = ND.binary_dilation(A, iterations=2) & room & ~over; q, c, t = largest(m, np.ones((3, 3, 3))); ends = [np.argwhere(q == e + 1).mean(0) for e in range(c) if t[e] > 12]
        if len(ends) > 1: o['gate'] = max(o['gate'], max(np.linalg.norm(a - b) * C for a in ends for b in ends))
    top = H.max(); half = (V[:, :, min(int(top / 2 / C), V.shape[2] - 1)]); i = np.unravel_index(H.argmax(), H.shape); L, n = ND.label(half)      # peak
    if n: k = L[i] or L[tuple(np.argwhere(half)[np.argmin(((np.argwhere(half) - i) ** 2).sum(1))])]; w = np.ptp(np.argwhere(L == k), axis=0).max() * C + C; o['peak'] = float(top / w) if top > 5 else 0.0
    even = (H > 0.5) & (ND.maximum_filter(H, 3) - ND.minimum_filter(H, 3) <= 1.0); s = largest(ND.binary_opening(even, np.ones((3, 3))))[2]; o['shelf'] = float(s[s * C * C >= 8].sum() * C * C)      # all the level rock there is, in pieces of 8 m2 and more
    first = np.where(V.any(2), V.argmax(2), 0) * C; s = largest(ND.binary_opening((first >= 1.5) & (first <= 6), np.ones((3, 3))))[2]; o['roof'] = float(s.max() * C * C)
    tall = H > 2.5; free = ~V.any(2); best = 0
    for ax in (0, 1):      # lane: free cells with a tall wall within 6 m on both sides of them
        f = np.moveaxis(free, ax, 0); t = np.moveaxis(tall, ax, 0); g = np.zeros(f.shape, bool); last = np.full(f.shape[1], -99); 
        for k in range(f.shape[0]):
            w = k - last - 1; hit = t[k] & (w >= 4) & (w <= 12)
            for j in np.nonzero(hit)[0]:
                if f[last[j] + 1:k, j].all(): g[last[j] + 1:k, j] = True
            last = np.where(~f[k], np.where(t[k], k, -99), last)
        L, n, s = largest(g)
        if n: best = max(best, max(np.ptp(np.nonzero(L == k + 1)[1]) + 1 for k in np.argsort(-s)[:3]) * C)
    o['lane'] = float(best)
    ring = np.zeros(free.shape); y, x = np.indices(free.shape)      # bay: how much of the horizon stands higher than 2 m within 9 m
    for a in np.arange(0, 2 * math.pi, math.pi / 12):
        h = np.zeros(free.shape, bool)
        for r in range(2, 19, 2): h |= np.where(H > 2, 1, 0)[np.clip(y + round(r * math.sin(a)), 0, free.shape[0] - 1), np.clip(x + round(r * math.cos(a)), 0, free.shape[1] - 1)] > 0
        ring += h * 15
    s = largest(free & (ring >= 200))[2]; o['bay'] = float(s.max() * C * C); return o


def outline(V, a):
    x, y, z = np.nonzero(V); u = x * math.cos(a) + y * math.sin(a); q = (z.max() + 1) / 24; I = np.zeros((24, 96), bool); j = np.round((u - np.median(u)) / q + 48).astype(int); k = (j >= 0) & (j < 96); I[np.minimum((z[k] / q).astype(int), 23), j[k]] = True; return ND.binary_closing(I)


def alike(A):      # every outline against every other, slid over each other until they fit best, the mirrored one too
    A = np.array(A, np.float32); n = len(A); s = A.sum((1, 2)); o = np.zeros((n, n), np.float32)
    for B in (A, A[:, :, ::-1]):
        for k in range(-18, 19, 2): i = A.reshape(n, -1) @ np.roll(B, k, 2).reshape(n, -1).T; o = np.maximum(o, i / (s[:, None] + s[None] - i))
    return o


WORTH = dict(wall=12, gate=2.5, peak=0.83, shelf=8, roof=8, lane=8, bay=25)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('fields', nargs='+'); ap.add_argument('--n', type=int, default=60); ap.add_argument('--out'); a = ap.parse_args(); T = {}; lines = []; who = []
    print('%-10s' % '' + ''.join('%7s' % j for j in JOBS) + '   jobs a burial   (share of burials that do it)')
    for f in a.fields:
        q = np.load(f); h = float(q['h']); k = max(1, round(C / h / 1.7)); d = q['d'][::k, ::k, ::k]; P = np.argwhere(d > 0) * h * k + q['lo'] + np.random.default_rng(0).uniform(-0.05, 0.05, (int((d > 0).sum()), 3)); rng = np.random.default_rng(5); R = []; O = []
        for _ in range(a.n): V = stand(P, turned(rng), rng.uniform(0.35, 0.85)); R.append(jobs(V)); O.append(outline(V, rng.uniform(0, 2 * math.pi)))
        name = f.rsplit('/', 1)[-1][:-4]; D = np.array([[r[j] >= WORTH[j] for j in JOBS] for r in R]); T[name] = dict(share=dict(zip(JOBS, D.mean(0).round(3).tolist())), jobs=float(D.sum(1).mean()), rows=R); lines += O; who += [name] * a.n; print('%-10s' % name + ''.join('%6.0f%%' % (100 * x) for x in D.mean(0)) + '   %.1f' % D.sum(1).mean(), flush=True)
    who = np.array(who); M = alike(lines); own = who[:, None] == who[None]; far = M[~own]
    for n in T: m = M[np.ix_(who == n, who == n)]; T[n]['known'] = float((m[np.triu_indices(len(m), 1)][:, None] > np.random.default_rng(1).choice(far, 2000)).mean()) if len(far) else 0.0; print('%-10s known again %.2f' % (n, T[n]['known']))
    if a.out: json.dump(T, open(a.out, 'w'))


if __name__ == '__main__': main()

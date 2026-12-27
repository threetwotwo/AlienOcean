#!/usr/bin/env python3
"""isle_under.py 0.2.0 (rock cast, 27 Dec 2026): how an island rock must lie in the sand so that something that stands there already stands on rock.

A tree, a wreck or a door is where it is; the rock comes to it (LESSONS: "bring the rock to the corals, not the corals to the rock"). An island rock has some 3,000 m2 of skin and shows another part of it at every turn, tilt and depth:
this program turns each piece a few hundred ways, slides every one of them under the place in steps of 80 cm at eight depths, and keeps the burials that do what the place asks.

usage: isle_under.py <level folder> <pieces folder> <ask.json> <out.json> --pieces v8_head_isle_s2,v8_head_isle_r2,v8_head_isle_p2 [--tries 400] [--seed 1] [--best 8] [--scale .4,.9] [--beside plan.json: rocks that lie there already; none of the same piece comes in turned less than 50 degrees from one of them, or she sees the same rock twice]
  ask.json: {"middle": [x, y],                    what is looked at: 14 m round it
             "want": [[x, y, weight], ...],       here rock should show, "band" [.1, 1.3] m over the sand (a root's foot); [x, y, weight, least, most] = a band of its own: with "low" points a hand before it, a broken step
             "low":  [[x, y, most], ...],         here rock may stand no higher than `most` over the sand, 0 = none to be seen (a way, a door, another tree's foot)
             "top":  [1.5, 2.5],                  its highest place, m over the sand
             "area": [30, 150],                   how much of it shows, m2
             "face": [x, y],                      toward here its broken side should look (she comes from there)
             "relief": 0.03}                      what a centimetre of steps and gullies in the shown rock is worth, for a low back that is looked down upon; 0 = not asked
Writes the best, unlike each other, as rows for a part's "stones" ({"piece", "at"}), each with its numbers. Then look at them in clay: numbers don't see a face.
"""
import argparse, json, os, sys
import numba
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from finish_head import read_glb
from isle_jobs import turned
from rock_way import Sand, apart
C, REACH, STEP, DEPTHS = 0.4, 14.0, 2, 8      # m a cell; m round the middle; cells a slide; depths tried at each
DISC = np.hypot(*np.mgrid[-3:4, -3:4]) < 3.3


@numba.njit(cache=True)
def slides(H, Z, W, LO, HI, L, band, area, top, x0, edge, step, depths):      # H: the turned rock from above. For every slide the depth with the best score: its score, slide and depth
    n = Z.shape[0]; best = (-9.0, 0, 0, 0.0); wt = W.sum(); iw, jw = np.nonzero(W > 0); il, jl = np.nonzero(L < 90)
    for sx in range(-n + 8, H.shape[0] - 8, step):
        for sy in range(-n + 8, H.shape[1] - 8, step):
            def_top = -99.0
            for k in range(0, len(iw), 3):
                a, b = iw[k] + sx, jw[k] + sy
                if 0 <= a < H.shape[0] and 0 <= b < H.shape[1]: def_top = max(def_top, H[a, b] - Z[iw[k], jw[k]])
            if def_top < -90: continue
            for q in range(depths):
                z = -def_top + band[0] + (top[1] - band[0]) * q / (depths - 1); ok = True
                for k in range(len(il)):
                    a, b = il[k] + sx, jl[k] + sy
                    if 0 <= a < H.shape[0] and 0 <= b < H.shape[1] and H[a, b] - Z[il[k], jl[k]] + z > L[il[k], jl[k]]: ok = False; break
                if not ok: break
                g = 0.0
                for k in range(len(iw)):
                    a, b = iw[k] + sx, jw[k] + sy
                    if 0 <= a < H.shape[0] and 0 <= b < H.shape[1]:
                        e = H[a, b] - Z[iw[k], jw[k]] + z
                        if LO[iw[k], jw[k]] < e < HI[iw[k], jw[k]]: g += W[iw[k], jw[k]]
                g /= wt
                if g < 0.2: continue
                up = 0; far = 0; hi = 0.0
                for i in range(n):
                    a = i + sx
                    if a < 0 or a >= H.shape[0]: continue
                    for j in range(n):
                        b = j + sy
                        if b < 0 or b >= H.shape[1]: continue
                        e = H[a, b] - Z[i, j] + z
                        if e > 0.05: up += 1; far += edge[i, j]; hi = max(hi, e)
                m2 = up * C * C
                s = g - 0.5 * max(top[0] - hi, 0) - 0.5 * max(hi - top[1], 0) - 0.01 * max(area[0] - m2, 0) - 0.01 * max(m2 - area[1], 0) - 0.02 * far * C * C
                if s > best[0]: best = (s, sx, sy, z)
    return best


def above(V, c):      # the rock from above: its corner and the highest skin over each cell
    lo = V[:, :2].min(0) - c; n = ((V[:, :2].max(0) - lo) / c).astype(int) + 2; H = np.full(n, -99.0); i = ((V[:, :2] - lo) / c).astype(int); np.maximum.at(H, (i[:, 0], i[:, 1]), V[:, 2]); return lo, np.where(H < -90, nd.maximum_filter(H, 3), H)


def knobs(E):
    """m2 of rock that sticks out narrower than 2.4 m and more than 40 cm: a finger, a head on a neck, a loose ball. Of the first 1,200 burials under a tree half had one, and it is what the eye finds first."""
    E = np.clip(E, 0, 6); return float((E - nd.grey_opening(E, footprint=DISC) > 0.4).sum() * C * C)


def step(E, way):
    """m2 of broken face (steeper than 50 degrees) that looks toward `way`, a direction: the side she comes along should be the broken one."""
    e = np.clip(E, 0, 6); gx, gy = np.gradient(e, C); return float(((np.hypot(gx, gy) > 1.2) & (-(gx * way[0] + gy * way[1]) > 0.3 * np.hypot(gx, gy))).sum() * C * C)


def relief(E):
    """cm the shown rock stands off its own smooth shape, 2 m wide: steps, gullies, broken edges. A back with little of it reads as poured clay under corals, however well it fits their feet (the garden's start, 27 Dec)."""
    up = E > .05; e = np.clip(E, 0, 6); n = nd.gaussian_filter(up.astype(float), 2.0); return float(100 * np.abs(e - nd.gaussian_filter(e * up, 2.0) / np.maximum(n, .05))[up].mean()) if up.any() else 0.0


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'folder', 'ask', 'out')]; ap.add_argument('--pieces', required=True); ap.add_argument('--tries', type=int, default=400); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--best', type=int, default=8); ap.add_argument('--scale', default='.4,.9'); ap.add_argument('--beside', default=''); a = ap.parse_args()
    q = json.load(open(a.ask)); sand = Sand(a.level); mid = np.array(q['middle'], float); n = int(2 * REACH / C); o = mid - REACH; X, Y = np.meshgrid(o[0] + (np.arange(n) + .5) * C, o[1] + (np.arange(n) + .5) * C, indexing='ij'); Z = sand(X, Y); edge = (np.hypot(X - mid[0], Y - mid[1]) > REACH - 1.2).astype(float)
    def grid(rows, empty, how, c=2):
        A = np.full((n, n), empty); R = np.array(rows, float).reshape(-1, c + 1); i = ((R[:, :2] - o) / C).astype(int); k = ((i >= 0) & (i < n)).all(1); how.at(A, (i[k, 0], i[k, 1]), R[k, c]); return A
    band = np.array(q.get('band', [.1, 1.3]), float); want = [w if len(w) > 3 else [*w, *band] for w in q['want']]; W = grid([w[:3] for w in want], 0.0, np.maximum); LO = grid([w[:4] for w in want], -9.0, np.maximum, 3); HI = grid([[*w[:3], w[4]] for w in want], 99.0, np.minimum, 3); L = grid(q.get('low', []), 99.0, np.minimum); top, area = (np.array(q.get(k, d), float) for k, d in (('top', [1.5, 2.5]), ('area', [30, 150])))
    rng = np.random.default_rng(a.seed); P = {p: (lambda v: v[::max(1, len(v) // 80000)])(read_glb(os.path.join(a.folder, p + '.glb'))[0].astype(float)) for p in a.pieces.split(',')}; s0, s1 = map(float, a.scale.split(',')); got = []; face = None if 'face' not in q else (np.array(q['face'], float) - mid) / np.linalg.norm(np.array(q['face'], float) - mid)
    laid = [(r['piece'], (lambda m: m / np.cbrt(abs(np.linalg.det(m))))(np.array(r['at'], float).reshape(3, 4)[:, :3])) for r in (json.load(open(a.beside))['stones'] if a.beside else [])]
    for t in range(a.tries):
        p = list(P)[t % len(P)]; k = rng.uniform(s0, s1); M = turned(rng) @ np.diag([rng.choice([1.0, -1.0]), 1, 1]) * k
        if any(p == r and np.linalg.det(m) * np.linalg.det(M) > 0 and apart(M / k, m) < 50 for r, m in laid): continue
        V = P[p] @ M.T; lo, H = above(V, C); s, sx, sy, z = slides(H, Z, W, LO, HI, L, band, area, top, 0.0, edge, STEP, DEPTHS)
        if s <= 0: continue
        at = np.array([*(o - lo - np.array([sx, sy]) * C), z]); i, j = np.arange(n) + sx, np.arange(n) + sy; E = np.where((i[:, None] >= 0) & (i[:, None] < H.shape[0]) & (j >= 0) & (j < H.shape[1]), H[np.clip(i, 0, H.shape[0] - 1)][:, np.clip(j, 0, H.shape[1] - 1)] - Z + z, -1.0).clip(-1, 9)
        s -= 1.6 * max(knobs(E) / max((E > .05).sum() * C * C, 1) - 0.05, 0); s += 0.03 * min(step(E, face), 12) if face is not None else 0; s += q.get('relief', 0) * min(relief(E), 12); got.append((s, p, k, np.c_[M, at], E))
    got.sort(key=lambda g: -g[0]); keep = []
    for g in got:      # one after another, but none that shows nearly the same rock as a better one
        if all(np.abs(np.clip(g[4], 0, 3) - np.clip(h[4], 0, 3)).sum() > 0.5 * np.clip(g[4], 0, 3).sum() for h in keep): keep.append(g)
        if len(keep) == a.best: break
    rows = []
    for s, p, k, A, E in keep: up = E > .05; rows.append({'piece': p, 'at': [round(float(x), 5) for x in A.ravel()], 'coat': 'earth', 'score': round(float(s), 2), 'scale': round(k, 2), 'rock under the feet': round(float((W * ((E > LO) & (E < HI))).sum() / W.sum()), 2), 'highest m': round(float(E.max()), 2), 'shows m2': round(float(up.sum() * C * C)), 'knobs m2': round(knobs(E), 1), 'relief cm': round(relief(E), 1), **({'broken face m2': round(step(E, face), 1)} if face is not None else {})}); print(p, {k: v for k, v in rows[-1].items() if k not in ('piece', 'at', 'coat')})
    json.dump({'stones': rows}, open(a.out, 'w'), indent=0); print('%d of %d turns fit' % (len(got), a.tries))


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""rubble_pile.py 0.1.0 (rock cast, 28 Dec 2026): piles at the foot of a big rock, the middle sizes that were missing between its blocks and its crumbs.

Two blind judges on the loose stones in the game: "too few, tiny and thin; middle-sized pieces, half buried, piled at the foot". A slope of fallen stone is made here as it falls: each stone comes down against the rock
and settles where it finds the lowest place on what already lies there; largest first, the smaller ones on and between them, each year's sand round the lowest. Nothing that lies there is taken away.
Few and uneven: one large pile, one or two small, the foot between them stays bare (a rim of stones all round is a flower bed).

usage: rubble_pile.py <part.json> <level folder> <pieces folder> <out.json> --drift <bank.sand>,... --piles "x,y,height,reach;..." [--seed 1] [--clear x,y,r;...]
"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
from rock_fall import Drifted
from rock_way import Sand, read_glb
KINDS, CLEAR, C = tuple('v8_head_fall_' + k for k in 'abcd'), 1.0, 0.10      # rounded, thick stones only; m from a stone's edge to the middle of a way; the pile's height map, m a cell


def turn(rng, tilt):
    q = rng.normal(size=4); q /= np.linalg.norm(q); w, x, y, z = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def skin(v, x0, y0, n):      # the lowest and the highest of a stone over every cell it covers
    i = ((v[:, 0] - x0) / C).astype(int); j = ((v[:, 1] - y0) / C).astype(int); lo, hi = np.full((n, n), 1e9), np.full((n, n), -1e9); k = (i >= 0) & (i < n) & (j >= 0) & (j < n); np.minimum.at(lo, (i[k], j[k]), v[k, 2]); np.maximum.at(hi, (i[k], j[k]), v[k, 2]); return lo, hi


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('part', 'level', 'pieces', 'out')]; ap.add_argument('--drift', required=True); ap.add_argument('--piles', required=True); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--clear', default=''); ap.add_argument('--renew', type=float, default=0.0, help='older lumpy blocks (cast_one, cast_two) longer than this, m, become fallen blocks of the same size in the same place'); ap.add_argument('--kinds', default=','.join(KINDS), help='the stones it piles; v8_head_slab_a..c = broken slabs that still show their layers'); ap.add_argument('--tilt', type=float, default=0.0, help='slabs: least height as they lie, in shares of their length; each then leans 14 to 40 degrees and rests on a third of itself. Level ones read as cut paper in the sand, or as crates'); a = ap.parse_args(); kinds = a.kinds.split(',')
    d = json.load(open(a.part)); rng = np.random.default_rng(a.seed); drift = [Drifted(Sand(a.level), f) for f in a.drift.split(',')]; body = {k: read_glb(os.path.join(a.pieces, k + '.glb'))[0].astype(float) for k in kinds}
    body = {k: (v - (v.min(0) + v.max(0)) / 2, (v.min(0) + v.max(0)) / 2, float(np.ptp(v, 0).max())) for k, v in body.items()}
    rocks = [(Rock(os.path.join(a.pieces, s['piece'] + '.sdf'), 2.0), np.array(s['at'], float).reshape(3, 4), s) for s in d['stones']]; far = lambda p: np.min([k.far(p, M[:, :3], M[:, 3]) for k, M, _ in rocks], 0)
    lanes = [cKDTree(np.concatenate([p + (q - p) * np.linspace(0, 1, 25)[:, None] for w in d.get('ways', {}).values() for w in [np.array(w)[:, :2]] for p, q in zip(w[:-1], w[1:])]))] if d.get('ways') else []
    clear = np.array([[float(v) for v in q.split(',')] for q in a.clear.split(';') if q] + d.get('clear', []), float).reshape(-1, 3); new = {}; told = []
    for spec in a.piles.split(';'):
        px, py, high, reach = [float(v) for v in spec.split(',')]; n = int(2 * (reach + 1.6) / C); x0, y0 = px - n * C / 2, py - n * C / 2; g = np.stack(np.meshgrid(x0 + (np.arange(n) + .5) * C, y0 + (np.arange(n) + .5) * C, indexing='ij'), -1).reshape(-1, 2)
        sand = np.max([q(g[:, 0], g[:, 1]) for q in drift], 0); H = sand.copy().reshape(n, n); sand = H.copy(); up = np.arange(0.0, 3.2, 0.2); near = np.stack([far(np.c_[g, sand.ravel() + u]) for u in up], -1).reshape(n, n, -1)      # how far the big rock is, over every cell and height
        coat = min(rocks, key=lambda r: abs(r[0].far(np.array([[px, py, sand[n // 2, n // 2] + .3]]), r[1][:, :3], r[1][:, 3])[0]))[2]['coat']; sizes = np.r_[high * rng.uniform(1.15, 1.35), high * rng.uniform(0.75, 1.0, 2), high * rng.uniform(0.42, 0.66, 5), high * rng.uniform(0.2, 0.36, 9)]; lies = 0; top = 0
        for s_i, s in enumerate(sizes):
            best = None
            for _ in range(70):
                k = kinds[rng.integers(len(kinds))]; v, mid, big = body[k]; R = turn(rng, 0) * (s / big); w = v @ R.T; f = np.ptp(w, 0)
                if not a.tilt * max(f[0], f[1]) <= f[2] <= 0.72 * max(f[0], f[1]) or (a.tilt and not 0.76 < abs(R[2, 2]) / np.linalg.norm(R[2]) < 0.97): continue      # it lies on a broad side, never on end
                r = reach * (0.18 + 0.75 * rng.random()) if s_i else 0.0; t = rng.uniform(0, 6.283); x, y = px + r * np.cos(t), py + r * np.sin(t); w2 = w[::3] + [x, y, 0]; lo, hi = skin(w2, x0, y0, n); m = lo < 1e8
                if not m.any(): continue
                if lanes and lanes[0].query([x, y])[0] < CLEAR + 0.5 * s: continue
                if any(np.hypot(x - c[0], y - c[1]) < c[2] + 0.5 * s for c in clear): continue
                gap = np.sort((H - lo)[m])[::-1]; z = gap[int((0.35 if a.tilt else 0.10) * len(gap))]; on = float(np.mean((H - sand)[m] > 0.12)); z -= (0.42 - 0.3 * a.tilt if on < 0.4 else 0.16) * f[2]      # it sinks: into the sand by two fifths, among other stones a little
                iz = np.clip(((z - sand[m]) / 0.2).astype(int) + 1, 0, near.shape[2] - 1); fr = near[m][np.arange(m.sum()), iz]; inside = float(np.mean(fr < -0.25))
                if inside > 0.45: continue
                rise = z + f[2] / 2 - np.median(sand[m]); lean = float(np.mean(np.abs(fr) < 0.3)); c = 0.9 * rise + 0.55 * r - 0.8 * lean + 0.7 * inside
                if best is None or c < best[0]: best = (c, k, R, x, y, z, lo, hi, m, mid)
            if best is None: continue
            _, k, R, x, y, z, lo, hi, m, mid = best; H = np.where(m, np.maximum(H, hi + z), H); T = np.array([x, y, z]) - R @ mid; new.setdefault((k, coat), []).append([round(float(q), 5) for q in np.c_[R, T].ravel()]); lies += 1; top = max(top, float((H - sand).max()))
        told.append('%d stones, %.1f m high at (%.1f, %.1f), %s' % (lies, top, px, py, coat))
    if a.renew:
        old = {k: read_glb(os.path.join(a.pieces, k + '.glb'))[0].astype(float) for k in ('v8_head_cast_one', 'v8_head_cast_two')}; n_ = 0
        for r in d['rubble']:
            if r['piece'] not in old: continue
            stay = []
            for m in r['at']:
                M = np.array(m, float).reshape(3, 4); w = old[r['piece']] @ M[:, :3].T + M[:, 3]; f = np.ptp(w, 0)
                if f.max() < a.renew: stay.append(m); continue
                best = None
                for _ in range(200):      # the turn that fills the same room best: what it hid and carried stays hidden and carried
                    k = kinds[rng.integers(len(kinds))]; v, mid, big = body[k]; R = turn(rng, 0); g_ = np.ptp(v[::7] @ R.T, 0); q = float(np.cbrt(np.prod(f) / np.prod(g_))); c = float(np.abs(np.log(g_ * q / f)).sum())
                    if best is None or c < best[0]: best = (c, k, R * q, mid)
                _, k, R, mid = best; T = (w.min(0) + w.max(0)) / 2 - R @ mid; new.setdefault((k, r['coat']), []).append([round(float(q), 5) for q in np.c_[R, T].ravel()]); n_ += 1
            r['at'] = stay
        d['rubble'] = [r for r in d['rubble'] if r['at']]; told.append('%d older blocks renewed' % n_)
    for (k, coat), at in new.items(): d['rubble'].append(dict(piece=k, coat=coat, fresh=0.15, true_to=0.008, at=at))
    json.dump(d, open(a.out, 'w')); print('PILES', *told, sep='\n  ')


if __name__ == '__main__': main()

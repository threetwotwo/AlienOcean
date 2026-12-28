#!/usr/bin/env python3
"""rubble_gather.py 0.1.0 (rock cast, 28 Dec 2026): makes heaps of the stones that lie strewn at the foot of big rocks.

Four fresh viewers named the way's loose stones as out of place ("dropped on the sand like crumbs": all small, flat, lying on the sand, evenly strewn). Gary: "The crumbs are good too. It's rubble system that is needed but might to improve." So no stone is taken away. rock_fall.py
says what falls and where; this says how it lies years later:
  1. SIZES   every heap has a parent: its largest stone is grown to a thick block (--blocks 3: also one of two fifths and one of a quarter of it: without them the crumbs beside a lone block "look unrelated", and two blocks nearly alike were called "placed").
  2. GATHER  a quarter of the small ones lie against the block, on the side towards the rock they fell from; the others keep the trail from the rock to it (all gathered, a fresh viewer saw a smudge and no fall). A few that lie at the rock's own foot stay. The sand between heaps is left empty.
  3. SUNK    the sand has come up round all of them: half of a block (at a third it stood perched), two fifths of a crumb.
Nothing comes nearer to a way than it may (CLEAR), nothing lies in a big rock's middle.

usage: rubble_gather.py <part.json with "stones", "rubble", "ways"> <level folder> <pieces folder> <out.json> --drift <bank.sand>,... [--seed 1] [--big 1.9] [--clear x,y,r;...] [--within x0 y0 x1 y1]
"""
import argparse, json, os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
from rock_fall import Drifted
from rock_way import Sand, read_glb
HEAP, LEAST, MOST, FOOT, CLEAR = 1.6, 1.1, 2.1, 0.30, 1.0      # m: stones nearer than this are one heap; a heap's block, long; so near the big rock a stone lies at its foot and stays; from a stone's edge to the middle of a way
SHARE, SUNK, GATHER = (1.0, 0.42, 0.28), (0.48, 0.45), 0.25      # ...; how many of the small ones lie against a block
CHUNKS = 'v8_head_cast_one', 'v8_head_cast_two'      # what a block is made of: a slab grown to two metres is a torn crust


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('part', 'level', 'pieces', 'out')]; ap.add_argument('--drift', required=True); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--big', type=float, default=1.9); ap.add_argument('--clear', default='', help='x,y,r;...: no block within r of these (moss on a foot)'); ap.add_argument('--blocks', type=int, default=1, help='how many stones of a heap grow'); ap.add_argument('--gather', type=float, default=GATHER, help='share of the small stones drawn right against a block'); ap.add_argument('--within', type=float, nargs=4, help='x0 y0 x1 y1: only the stones there; near a wall that is no rock of the part, leave them out')
    a = ap.parse_args()
    d = json.load(open(a.part)); left = []; rng = np.random.default_rng(a.seed); drift = [Drifted(Sand(a.level), f) for f in a.drift.split(',')]; sand = lambda x, y: float(max(q(np.array([x]), np.array([y]))[0] for q in drift))
    body, S = {}, []
    for r in d['rubble']:
        v = body.setdefault(r['piece'], read_glb(os.path.join(a.pieces, r['piece'] + '.glb'))[0].astype(float)[::5])
        for m in r['at']:
            M = np.array(m, float).reshape(3, 4); w = v @ M[:, :3].T + M[:, 3]; b = a.within; c = (w.min(0) + w.max(0)) / 2
            if b and not (b[0] < c[0] < b[2] and b[1] < c[1] < b[3]): left.append({**r, 'at': [m]}); continue
            S.append(dict(row=r, M=M, xy=(w.min(0) + w.max(0))[:2] / 2, size=float(np.ptp(w, axis=0).max())))
    rocks = [(Rock(os.path.join(a.pieces, s['piece'] + '.sdf'), 2.0), np.array(s['at'], float).reshape(3, 4)) for s in d['stones']]; far = lambda x, y: min(k.far(np.array([[x, y, sand(x, y) + 0.15]]), M[:, :3], M[:, 3])[0] for k, M in rocks)
    way = np.concatenate([p + (q - p) * np.linspace(0, 1, 25)[:, None] for w in d.get('ways', {}).values() for w in [np.array(w)[:, :2]] for p, q in zip(w[:-1], w[1:])]) if d.get('ways') else np.zeros((0, 2)); lane = cKDTree(way) if len(way) else None
    clear = np.array([[float(v) for v in q.split(',')] for q in a.clear.split(';') if q] + d.get('clear', []), float).reshape(-1, 3); shown = lambda p, s: all(np.hypot(*(p - c[:2])) > c[2] + 0.5 * s for c in clear)
    free = lambda p, s: lane is None or lane.query(p)[0] > CLEAR + 0.5 * s
    X = np.array([s['xy'] for s in S]); e = np.array(list(cKDTree(X).query_pairs(HEAP))).reshape(-1, 2); heap = connected_components(coo_matrix((np.ones(len(e)), e.T), (len(X),) * 2))[1]; out = {}; told = []
    for h in np.unique(heap):
        q = sorted((S[i] for i in np.flatnonzero(heap == h)), key=lambda s: -s['size']); n = min(a.blocks, 3, len(q) // 3); big = float(np.clip(a.big * q[0]['size'], LEAST, MOST)) if n else 0; lies = []
        for s in q[:n]:      # blocks: grown where they lie, or a step aside where a way or another block needs the room
            want = max(big * SHARE[len(lies)], s['size']); best = None
            for t in range(160):      # of the places with room the one nearest to the rock and to where it lay: pushed aside at random a block stood out in the open sand
                p = s['xy'] + rng.normal(size=2) * 0.02 * t; w = want * (1 - 0.002 * t)
                if free(p, w) and shown(p, w) and (f := far(*p)) > 0.12 * w and all(np.linalg.norm(p - o) > 0.42 * (w + v) for o, v in lies): c = 0.35 * f + 1.0 * np.linalg.norm(p - s['xy']) - 0.8 * w + (0.5 * np.linalg.norm(p - lies[0][0]) if lies else 0); best = (c, p, w) if best is None or c < best[0] else best
            p, w = best[1:] if best else (s['xy'], s['size']); s['xy'], s['to'] = p, w; lies.append((p, w))
        near = [far(*s['xy']) for s in q]; mid = np.mean([p for p, _ in lies], 0) if lies else q[0]['xy']; g = np.array([far(mid[0] + 0.3, mid[1]) - far(mid[0] - 0.3, mid[1]), far(mid[0], mid[1] + 0.3) - far(mid[0], mid[1] - 0.3)]); home = np.arctan2(-g[1], -g[0]); taken = list(lies)
        for s, f in zip(q[n:], near[n:]):      # crumbs
            s['to'] = s['size']
            if lies and f > FOOT and rng.random() > a.gather:      # the trail of the fall, from the rock to its block: it stays, drawn together by a quarter. With every crumb against a block a fresh viewer saw no fall any more, but a smudge
                p = s['xy'] + 0.25 * (lies[0][0] - s['xy'])
                if free(p, s['size']) and all(np.linalg.norm(p - c) > 0.36 * (s['size'] + u) for c, u in taken): s['xy'] = p
            elif lies and f > FOOT:
                for t in range(80):
                    w = np.array([v for _, v in lies]); o, v = lies[rng.choice(len(lies), p=w / w.sum())]; turn = home + rng.normal(0, 0.75 + 0.01 * t); p = o + (0.36 * v + 0.4 * s['size'] + abs(rng.normal(0, 0.10 + 0.004 * t))) * np.array([np.cos(turn), np.sin(turn)])
                    if free(p, s['size']) and far(*p) > 0 and all(np.linalg.norm(p - c) > 0.36 * (s['size'] + u) for c, u in taken): s['xy'] = p; break
            taken.append((s['xy'], s['size']))
        told.append((len(q), big))
        for i, s in enumerate(q):
            r = s['row']; k = s['to'] / s['size']; A = s['M'][:, :3] * k
            if i < n:
                r = {**r, 'piece': CHUNKS[i % 2]}; v = body.setdefault(r['piece'], read_glb(os.path.join(a.pieces, r['piece'] + '.glb'))[0].astype(float)[::5]); t, u, w = rng.uniform(0, 6.28), *rng.normal(0, 0.22, 2); c_, s_ = np.cos(t), np.sin(t); A = np.array([[1, 0, u], [0, 1, w], [-u, -w, 1]]) / np.sqrt(1 + u * u + w * w) @ np.array([[c_, -s_, 0], [s_, c_, 0], [0, 0, 1]]); A = np.linalg.qr(A)[0] * np.sign(np.diag(np.linalg.qr(A)[1])); A = A * s['to'] / np.ptp((v @ A.T)[:, :2], axis=0).max()
            v = body[r['piece']] @ A.T; lo, hi = v.min(0), v.max(0); x, y = s['xy']; T = np.r_[[x, y] - (lo + hi)[:2] / 2, sand(x, y) - lo[2] - SUNK[i >= n] * (hi - lo)[2]]; block = i < n
            out.setdefault((r['piece'], r['coat'], str(r.get('fresh')), block), {**{a_: b for a_, b in r.items() if a_ != 'at'}, **({'true_to': 0.008} if block else {}), 'at': []})['at'].append([round(float(u), 5) for u in np.c_[A, T].ravel()])
    for r in left: out.setdefault((r['piece'], r['coat'], str(r.get('fresh')), False), {**r, 'at': []})['at'] += r['at']
    d['rubble'] = list(out.values()); json.dump(d, open(a.out, 'w')); print('%d stones as before, in %d heaps; blocks up to %.1f m; the largest heaps: %s' % (sum(len(r['at']) for r in d['rubble']), len(told), max(b for _, b in told), sorted(told, reverse=True)[:6]))


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""isle_lay.py 0.1.0 (rock cast, 27 Dec 2026): buries one rock as big as an island again and again along a way, each time another part of it stands out of the sand.

Gary, 26 Dec: "The rock I'm talking about is also almost like an island. Big. Reliefs. Buried."
A boulder turned eight ways is still a boulder. An island turned, tilted and sunk eight ways is a cliff, a peak, a shelf, a row of teeth: what she sees is a few per cent of it, and never the same few.
For every stop many burials are tried on the ground as it is (which side is up, bearing, mirrored or not, size, distance from the way, depth) and the best is kept: a high face near the way, most of the rock under the sand, nothing hanging free, the way itself open.
A burial that looks like one laid before (outline from where she comes) is passed over.

usage: isle_lay.py <piece .glb | yard mesh .npz> <level folder> <out.json> [--way out] [--stops 24,50,78,98] [--sides -1,1,-1,1] [--coat earth] [--seed 1] [--tries 60]
Writes {"stones": rows for the level's scene.json, "check": the numbers of PASS}. About 5 seconds a stop. See it in clay with way_clay.py, then drift the sand against it with sand_bank.py --only <piece>.
"""
import argparse, json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from rock_way import Rx, Rz, Way, Sand, lay_down
FLIP = np.diag([1, -1, -1.0]); r_ = math.radians
SIDES = {'up': np.eye(3), 'over': FLIP, 'lean': Rx(r_(28)), 'lean over': Rx(r_(-24)) @ FLIP, 'steep': Rx(r_(62)), 'on its side': Rx(r_(96))}      # beds level, level and upside down, tilted, on edge
C = 0.5      # m, a cell of the ground
CLEAR, HANG, SHOWN, UNDER = 3.2, 0.15, (0.12, 0.65), 1.4      # rock to the middle of the way (m); share of what shows that hangs more than 0.4 m free; share of its ground plan that shows; its top under the water's face (m)
PASS = {'rock to the middle of the way (m)': (3.2, 1), 'hangs free, the worst one': (0.15, -1), 'ground plan that shows, the most of any': (0.65, -1), 'top under the surface, the least (m)': (1.4, 1), 'bare way, no rock within 6 m': (0.45, 1), 'two of them, how alike their outlines': (0.78, -1)}


class Ground:
    def __init__(s, sand, way, room=40):
        a, b = way.P[:, :2].min(0) - room, way.P[:, :2].max(0) + room; s.a = a; s.n = ((b - a) / C).astype(int) + 1; s.X, s.Y = np.meshgrid(a[0] + np.arange(s.n[0]) * C, a[1] + np.arange(s.n[1]) * C); s.G = sand(s.X.ravel(), s.Y.ravel()).reshape(s.X.shape)
        s.far = np.full(s.G.shape, 99.0)
        for m in np.arange(0, way.len, 0.5): p = way.at(m); s.far = np.minimum(s.far, np.hypot(s.X - p[0], s.Y - p[1]))


def outline(W, way, m, low, back=13):
    """What stands out of the sand as she sees it from 13 m before, brought to one height: 32 x 80 cells."""
    e, d = way.at(max(m - back, 0)), None; P = W[W[:, 2] > low]; c = P[:, :2].mean(0); d = c - e[:2]; d /= np.linalg.norm(d); x = (P[:, :2] - c) @ np.array([d[1], -d[0]]); q = (P[:, 2].max() - low) / 30; I = np.zeros((32, 80), bool)
    j = np.round(x / q + 40).astype(int); k = (j >= 0) & (j < 80); I[np.clip(((P[k, 2] - low) / q).astype(int), 0, 31), j[k]] = True; return I | np.roll(I, 1, 0) | np.roll(I, 1, 1)


def alike(A, B): f = lambda P, Q: max((P & np.roll(Q, k, 1)).sum() / max((P | np.roll(Q, k, 1)).sum(), 1) for k in range(-14, 15)); return float(max(f(A, B), f(A, B[:, ::-1])))


def bury(V, F, way, g, m, side, sides, rng, tries, before=()):
    best = None; c, d = way.at(m)[:2], way.dir(m)
    for _ in range(tries):
        name = sides[rng.integers(len(sides))]; flip = rng.random() < 0.5; tilted = name not in ('up', 'over'); M = Rz(rng.uniform(0, 2 * math.pi)) @ SIDES[name] @ Rz(rng.uniform(0, 2 * math.pi) if tilted else 0) @ np.diag([-1 if flip else 1, 1, 1.0]) * rng.uniform(0.75, 1.0)
        xy = c + side * rng.uniform(7, 24) * np.array([-d[1], d[0]]) + d * rng.uniform(-6, 6); W = V @ M.T + [*xy, 0]; lo, hi = np.full(g.G.shape, 99.0), np.full(g.G.shape, -99.0); lay_down(W, F, g.a[0], g.a[1], C, lo, hi); on = hi > -90
        if not on.any(): continue
        for high in (3.5, 5.0, 6.5):
            z = float(np.median(g.G[on])) + high - W[:, 2].max(); H = np.where(on, hi + z - g.G, -9); free = np.where(on, lo + z - g.G, 9); out = H > 0.05
            if not out.any(): continue
            n = dict(clear=float(g.far[out].min()), hang=float((out & (free > 0.4)).sum() / out.sum()), shown=float(out.sum() / on.sum()), under=float(-(hi + z)[on].max()))
            if n['clear'] < CLEAR or n['hang'] > HANG or not SHOWN[0] < n['shown'] < SHOWN[1] or n['under'] < UNDER: continue
            near = out & (g.far < 12); n['face'] = float(H[near].max()) if near.any() else 0.0; score = min(n['face'], 6) / 6 + 0.5 * min(near.sum() * C * C / 90, 1) - 1.2 * n['hang'] - 0.06 * abs(n['clear'] - 4) - 0.3 * max(n['shown'] - 0.5, 0)
            if best is not None and score <= best['score']: continue
            I = outline(W + [0, 0, z], way, m, float(np.median(g.G[out]))); like = max([alike(I, q) for q in before] or [0])
            if like < PASS['two of them, how alike their outlines'][0]: best = dict(n, score=score, side_up=name, flip=flip, M=M, at=np.array([*xy, z]), like=like, outline=I, out=out)
    return best


def check(B, way, g):
    shown = np.any([b['out'] for b in B], 0); Y, X = np.nonzero(shown); P = np.stack([g.a[0] + X * C, g.a[1] + Y * C], 1); d = np.array([np.linalg.norm(P - way.at(m)[:2], axis=1).min() for m in np.arange(0, way.len, 1.0)])
    return dict(zip(PASS, (d.min(), max(b['hang'] for b in B), max(b['shown'] for b in B), min(b['under'] for b in B), (d > 6).mean(), max(b['like'] for b in B))))


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('piece', 'level', 'out')]; ap.add_argument('--way', default='out'); ap.add_argument('--stops'); ap.add_argument('--sides'); ap.add_argument('--coat', default='earth'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tries', type=int, default=60); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); g = Ground(sand, way); name = os.path.basename(a.piece).rsplit('.', 1)[0]
    if a.piece.endswith('.npz'): q = np.load(a.piece); V, F = q['0'].astype(float), q['3'].astype(np.int64)
    else:
        from rock_way import Cast
        V, F = Cast(os.path.dirname(a.piece)).shell(name)
    stops = [float(x) for x in a.stops.split(',')] if a.stops else list(np.arange(24, way.len - 3, 26)); side = [int(x) for x in a.sides.split(',')] if a.sides else [-1 if k % 2 == 0 else 1 for k in range(len(stops))]; rng = np.random.default_rng(a.seed); B = []; left = []
    for m, s in zip(stops, side):      # no side comes up twice before every one of them has been up
        left = left if len(left) >= 2 else list(SIDES); b = bury(V, F, way, g, m, s, left, rng, a.tries, [q['outline'] for q in B])
        if b is None: print('%5.0f m: no burial met the limits' % m); continue
        left = [k for k in left if k != b['side_up']]; B.append(b); print('%5.0f m %s: %-11s %s face %.1f m, %.0f %% shows, %.0f %% hangs, %.1f m clear' % (m, 'left' if s > 0 else 'right', b['side_up'], 'mirrored' if b['flip'] else '        ', b['face'], 100 * b['shown'], 100 * b['hang'], b['clear']), flush=True)
    if not B: sys.exit('nothing laid')
    c = check(B, way, g); json.dump({'stones': [{'piece': name, 'at': [round(float(v), 5) for v in np.c_[b['M'], b['at']].reshape(-1)], 'coat': a.coat, 'role': 'isle'} for b in B], 'check': c}, open(a.out, 'w'))
    for k, (w, s) in PASS.items(): print('  %-42s %6.2f  %s' % (k, c[k], 'ok' if (c[k] - w) * s >= 0 else 'MISSED (%s %g)' % ('at least' if s > 0 else 'at most', w)))


if __name__ == '__main__': main()

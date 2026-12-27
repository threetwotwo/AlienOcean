#!/usr/bin/env python3
"""isle_seat.py 0.1.0 (rock cast, 27 Dec 2026): the last fine fit of a buried island rock (isle_under.py finds the burial, this one seats it).

isle_under.py works on a grid of 40 cm, so its best burial can still leave a coral 13 cm beside the rock or ask it to climb half a metre. Here the rock is tilted, turned, moved and scaled a little, some thousand times,
until the feet that stand there need the least lifting. Left free it would lay its smoothest side under them (a tilt of 10 degrees was enough to lose every step of the relief): so it may only move a few degrees, and a broken step can be asked for.

usage: isle_seat.py <level folder> <pieces folder> <ask.json> <in.json> <out.json> [--row 0] [--seconds 25] [--tilt 3.5] [--yaw 7] [--size .06] [--slide .5] [--seed 3]
  in.json: "stones" rows (isle_under.py's, or a plan); row --row is seated, and written with what it reached as the one row of out.json
  ask.json: {"feet": [[x, y, over, wide, most], ...],  a foot, how high it stands over the sand now, how wide the coral is, how far it may be lifted
             "low":  [[x, y, most], ...],             as isle_under.py; [x, y, most, weight] = open sand that counts, each such place for itself
             "step": {"line": [[x0, y0], [x1, y1]], "toward": [dx, dy], "high": [.25, .4], "share": .4}}   along this line, on its side `toward`, the rock should break off that high, hollow underneath, on this share of it
"""
import argparse, json, os, sys, time
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from finish_head import read_glb
from rock_way import Sand
NEAR, LEAST = 0.09, 0.05      # m: whose skin counts for a foot; rock must stand this far over the sand under it


def rot(r):
    (cx, cy, cz), (sx, sy, sz) = np.cos(np.radians(r)), np.sin(np.radians(r)); return np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]) @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])


class Seat:
    def __init__(s, sand, V, ask):
        s.sand, s.ask = sand, ask; F = np.array(ask['feet'], float); s.F, s.L = F, np.array([[*l, 0][:4] for l in ask.get('low', [])], float).reshape(-1, 4); m = F[:, :2].mean(0); s.piv = np.array([*m, float(sand(m[:1], m[1:])[0])])
        P = np.vstack([F[:, :2], s.L[:, :2]]); s.P = P - m; s.G = sand(P[:, 0], P[:, 1]) + np.r_[np.zeros(len(F)), s.L[:, 2]]; s.V = V[np.hypot(*(V[:, :2] - m).T) < np.hypot(*s.P.T).max() + 1.5] - s.piv; s.want = np.maximum(F[:, 2], .12)
        q = ask.get('step'); s.q = q
        if q: a, b = np.array(q['line'], float); s.a = a; s.long = np.linalg.norm(b - a); s.u = (b - a) / s.long; t = np.array(q['toward'], float); t -= s.u * (t @ s.u); s.t = t / np.linalg.norm(t)

    def put(s, p): return (s.V @ rot(p[:3]).T) * p[6] + p[3:6]

    def step(s, Q):      # every 6 cm along the line: how high the rock breaks off there, and how far its foot lies back under its edge
        W = Q[:, :2] + s.piv[:2] - s.a; along, out = W @ s.u, W @ s.t; k = (along > 0) & (along < s.long) & (np.abs(out) < .7); along, out, X = along[k], out[k], Q[k] + s.piv; h = X[:, 2] - s.sand(X[:, 0], X[:, 1]); rows = []
        for c in np.arange(.03, s.long, .06):
            i = np.abs(along - c) < .05; o, z = out[i], h[i]; up = z > .12
            if not up.any(): rows.append((0., 0.)); continue
            edge = o[up].max(); top = z[up & (o > edge - .22)].max(); foot = o[np.abs(z) < .06]; rows.append((top, edge - foot.max() if len(foot) else 0.))
        return np.array(rows)

    def cost(s, p):
        Q = s.put(p); t = cKDTree(Q[:, :2]); h = np.array([Q[i, 2].max() if len(i) else -9. for i in t.query_ball_point(s.P, NEAR)]) + s.piv[2] - s.G; n = len(s.F); r = h[:n]; w = s.F[:, 3]; lift = r - s.F[:, 2]
        c = 1.2 * (r < LEAST).sum() + 4 * (np.abs(np.clip(r, -.5, 2) - s.want) * w).sum() / w.sum() + 6 * np.clip(lift - s.F[:, 4], 0, 1).sum() + (3 * (h[n:] > 0).mean() + (s.L[:, 3] * np.clip(h[n:] / .1, 0, 1)).sum() if len(s.L) else 0); g = None
        if s.q: g = s.step(Q); lo, hi = s.q['high']; good = np.clip(1 - np.maximum(lo - g[:, 0], g[:, 0] - hi) / .12, 0, 1) * np.clip(.35 + g[:, 1] / .12, .35, 1); c += 4 * max(s.q['share'] - good.mean(), 0) / s.q['share']
        return c, r, lift, g


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'folder', 'ask', 'plan', 'out')]; ap.add_argument('--row', type=int, default=0); [ap.add_argument('--' + k, type=float, default=v) for k, v in (('seconds', 25), ('tilt', 3.5), ('yaw', 7), ('size', .06), ('slide', .5))]; ap.add_argument('--seed', type=int, default=3); a = ap.parse_args()
    row = json.load(open(a.plan))['stones'][a.row]; M = np.array(row['at'], float).reshape(3, 4); s = Seat(Sand(a.level), read_glb(os.path.join(a.folder, row['piece'] + '.glb'))[0].astype(float) @ M[:, :3].T + M[:, 3], json.load(open(a.ask)))
    most = np.array([a.tilt, a.tilt, a.yaw, a.slide, a.slide, .3, a.size]); zero = np.array([0, 0, 0, 0, 0, 0, 1.]); rng = np.random.default_rng(a.seed); best = zero; c = s.cost(best); first = c[0]; end = time.time() + a.seconds; n = 0
    while time.time() < end:
        left = (end - time.time()) / a.seconds; p = zero + np.clip(best - zero + rng.normal(size=7) * most * (.08 + .45 * left * left), -most, most); q = s.cost(p); n += 1
        if q[0] < c[0]: best, c = p, q
    A = rot(best[:3]) * best[6]; row = dict(row, at=[round(float(x), 5) for x in np.c_[A @ M[:, :3], A @ (M[:, 3] - s.piv) + best[3:6] + s.piv].ravel()], seat=round(float(c[0]), 2), bare=int((c[1] < LEAST).sum()), lift=[round(float(np.median(c[2])), 2), round(float(c[2].max()), 2)])
    if 'scale' in row: row['scale'] = round(float(row['scale'] * best[6]), 3)
    if c[3] is not None: g = c[3]; lo, hi = s.q['high']; k = (g[:, 0] > lo - .03) & (g[:, 0] < hi + .08); row['step'] = {'share': round(float(k.mean()), 2), 'high': round(float(g[k, 0].mean()), 2) if k.any() else 0, 'hollow': round(float(g[k, 1].mean()), 2) if k.any() else 0}
    json.dump({'stones': [row]}, open(a.out, 'w'), indent=0); print('%s row %d: %d tries, %.2f -> %.2f, moved %s' % (os.path.basename(a.plan), a.row, n, first, c[0], best.round(2).tolist()), {k: row[k] for k in ('bare', 'lift', 'step') if k in row})


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""rubble_out.py 0.1.0 (rock cast, 2 Jan 2027): a rock grown new is often wider at its foot than the old one, and the broken stones that lay there vanish inside it. They are pushed out to its new foot, each along its own shortest way, and sunk into the sand as they were.

Stones on a ledge stay. A stone keeps off her way (--room metres from ways.out of the level's profile) or is left out, and two do not lie in each other.
Run in engine/godot, after the rock and its sand stand.
usage: rubble_out.py <scene part.json> <its drifts .sand> <piece> <out.json> [--level sandboxes/calm_garden] [--room 1.9]"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from rock_way import Sand, read_glb
from rock_fall import Drifted
from isle_build import Rock
ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'sand', 'piece', 'out')]; ap.add_argument('--level', default='sandboxes/calm_garden'); ap.add_argument('--room', type=float, default=1.9); a = ap.parse_args()
S = 'assets/world/lagoon_keyframe/style_nemo/'; w = json.load(open(a.scene)); g = Drifted(Sand(a.level.rstrip('/') + '/'), a.sand); ground = lambda x, y: float(g(np.array([x]), np.array([y]))[0])
W = np.array(json.load(open(a.level.rstrip('/') + '/profile.json'))['ways']['out'])[:, :2]; way = np.concatenate([p + (q - p) * np.linspace(0, 1, 60)[:, None] for p, q in zip(W[:-1], W[1:])])
rocks = [(Rock(S + s['piece'] + '.sdf', 2.0), np.array(s['at'], float).reshape(3, 4), s['piece']) for s in w['stones'] if os.path.exists(S + s['piece'] + '.sdf')]
new = [(k, M) for k, M, p in rocks if p == a.piece]; far = lambda p, R=rocks: np.min([r[0].far(np.atleast_2d(p), r[1][:, :3], r[1][:, 3]) for r in R], 0)
V, lie, todo = {}, [], []
for r in w['rubble']:
    V.setdefault(r['piece'], read_glb(S + r['piece'] + '.glb')[0].astype(float)[::5])
    for m in r['at']:
        M = np.array(m).reshape(3, 4); v = V[r['piece']] @ M[:, :3].T; c = M[:, 3]; h = np.ptp(v[:, 2]); wide = .25 * (np.ptp(v[:, 0]) + np.ptp(v[:, 1])); inside = float((far(v + c, new) < 0).mean())
        (todo if inside > .35 else lie).append([r, m, c, wide, h, v, inside])
moved = gone = 0; lain = [(c[:2], b) for _, _, c, b, *_ in lie]
for r, m, c, b, h, v, _ in sorted(todo, key=lambda t: -t[3]):      # the large ones first, the small ones find room round them
    best = None
    for t in np.linspace(0, 2 * np.pi, 48, endpoint=False):
        for d in np.arange(0, 4.2, .12):
            x, y = c[0] + d * np.cos(t), c[1] + d * np.sin(t)
            if best and d >= best[0]: break
            z = ground(x, y)
            if far([x, y, z + .15 * h]) < .75 * b: continue
            if np.hypot(*(way - [x, y]).T).min() < a.room + b or any(np.hypot(x - q[0], y - q[1]) < .8 * (b + e) for q, e in lain): continue
            best = (d, x, y, z); break
    if best is None: r['at'].remove(m); gone += 1; continue
    _, x, y, z = best; foot = np.median(g(v[:, 0] * .7 + x, v[:, 1] * .7 + y)); m[3], m[7], m[11] = round(x, 5), round(y, 5), round(float(foot - v[:, 2].min() - .3 * h), 5); lain.append((np.array([x, y]), b)); moved += 1
w['rubble'] = [r for r in w['rubble'] if r['at']]; json.dump(w, open(a.out, 'w')); print('%s: %d stones were inside %s, %d pushed out to its foot, %d left out' % (a.out, len(todo), a.piece, moved, gone))

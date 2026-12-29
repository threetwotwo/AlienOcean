#!/usr/bin/env python3
"""boulder_seat.py (rock cast, 29 Dec 2026): big loose stones at the foot of a rock, each one by itself and half sunk.

A pile thrown by rubble_pile.py was judged "melted together or hovering", and after new sand nine of its 24 stones were gone under it and five hung on others. Here every stone keeps its size and turn, the big ones choose first: near where it lay, clear of the others by SPACE of their mean width, not inside a big rock, and with SUNK of its height in the sand.

usage: boulder_seat.py <scene.json> <level folder> <folder with the pieces' .glb and .sdf> <sand.sand> <out.json> [--kinds v8_head_boulder] [--clear "x,y,r;..."]"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock'), os.path.join(HERE, '..', 'reef')]
from isle_build import Rock
from rock_fall import Drifted
from rock_way import Sand, read_glb
SPACE, SUNK, FAR = 0.92, (0.35, 0.5), 3.0      # widths between two; share of its height under the sand; m it may move


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'level', 'pieces', 'sand', 'out')]; ap.add_argument('--kinds', default='v8_head_boulder'); ap.add_argument('--clear', default=''); a = ap.parse_args()
    d = json.load(open(a.scene)); top = Drifted(Sand(a.level), a.sand); rng = np.random.default_rng(2); big = [(Rock(os.path.join(a.pieces, s['piece'] + '.sdf')), np.array(s['at'], float).reshape(3, 4)) for s in d['stones']]; clear = [np.array(c.split(','), float) for c in a.clear.split(';') if c]
    L = []
    for r in d['rubble']:
        if not r['piece'].startswith(a.kinds): continue
        V = read_glb(os.path.join(a.pieces, r['piece'] + '.glb'))[0].astype(float)[::7]; L += [(m, V @ np.array(m, float).reshape(3, 4)[:, :3].T + np.array(m, float).reshape(3, 4)[:, 3], r) for m in r['at']]
    wide = lambda v: float(np.ptp(v[:, :2], axis=0).mean()); L.sort(key=lambda q: -wide(q[1])); at = []; lost = 0
    for m, v, r in L:
        c, w, best = v[:, :2].mean(0), wide(v), None; t = rng.uniform(*SUNK)
        for k in range(700):
            q = np.array([c[0], c[1]]) + (rng.normal(size=2) * FAR * (0.02 + 0.6 * k / 700)); move = q - c; far = np.hypot(*move)
            if far > FAR or any(np.hypot(*(q - p)) < SPACE * (w + u) / 2 for p, u in at) or any(np.hypot(*(q - e[:2])) < e[2] + w / 2 for e in clear): continue
            u = v[:, :2] + move; g = top(u[:, 0], u[:, 1]); low = np.median(g); z = low - t * np.ptp(v[:, 2]) - v[:, 2].min(); p = np.c_[u, v[:, 2] + z]; inside = np.mean([min(R.far(x[None], M[:, :3], M[:, 3])[0] for R, M in big) < 0.02 for x in p[::max(1, len(p) // 40)]])
            shows = (p[:, 2] > g).mean()
            if inside > 0.12 or shows < 0.35: continue
            if best is None or far < best[0]: best = (far, move, z)
            if far < 0.3 * w: break
        if best is None: r['at'].remove(m); lost += 1; continue
        m[3], m[7], m[11] = round(m[3] + best[1][0], 5), round(m[7] + best[1][1], 5), round(m[11] + best[2], 5); at.append((c + best[1], w))
    d['rubble'] = [r for r in d['rubble'] if r['at']]; json.dump(d, open(a.out, 'w')); print('%s: %d stones seated, %d found no place' % (a.out, len(at), lost))


if __name__ == '__main__': main()

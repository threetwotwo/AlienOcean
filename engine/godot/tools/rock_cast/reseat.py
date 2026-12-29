#!/usr/bin/env python3
"""reseat.py (rock cast, 29 Dec 2026): the small stones of a place follow its sand when the sand is laid anew.

Bigger rocks bring higher drifts, and 47 of 419 crumbs along the way out lay wholly under the new sand. Each crumb goes up or down by what the sand under it has moved; one that lay on another stone, stays, unless the sand has buried it.

usage: reseat.py <scene.json> <level folder> <folder with the pieces' .glb> <out.json> --old a.sand,b.sand --new c.sand [--not v8_head_boulder]"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock'), os.path.join(HERE, '..', 'reef')]
from rock_fall import Drifted
from rock_way import Sand, read_glb


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'level', 'pieces', 'out')]; ap.add_argument('--old', required=True); ap.add_argument('--new', required=True); ap.add_argument('--not', dest='skip', default='v8_head_boulder'); a = ap.parse_args()
    ground = Sand(a.level); d = json.load(open(a.scene)); old, new = [[Drifted(ground, f) for f in q.split(',')] for q in (a.old, a.new)]; top = lambda S, x, y: np.max([s(x, y) for s in S], axis=0); moved = 0
    for r in d['rubble']:
        if r['piece'].startswith(a.skip): continue
        V = read_glb(os.path.join(a.pieces, r['piece'] + '.glb'))[0].astype(float)[::7]
        for m in r['at']:
            M = np.array(m, float).reshape(3, 4); v = V @ M[:, :3].T + M[:, 3]; was = top(old, v[:, 0], v[:, 1])
            now = top(new, v[:, 0], v[:, 1]); by = float(np.median(now - was)) if (v[:, 2] - was).min() <= 0.02 else 0.0      # (else it lies on another stone)
            out = (v[:, 2] + by - now).max(); high = np.ptp(v[:, 2]); by += max(0.55 * high - out, 0.0) if out < 0.15 * high else 0.0      # (still under: up until half of it shows)
            m[11] = round(m[11] + by, 5); moved += abs(by) > 0.02
    json.dump(d, open(a.out, 'w')); print('%s: %d stones moved with the sand' % (a.out, moved))


if __name__ == '__main__': main()

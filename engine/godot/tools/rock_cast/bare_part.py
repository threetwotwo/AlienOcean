#!/usr/bin/env python3
"""bare_part.py 0.1.0 (rock cast, 28 Dec 2026): a buried rock drawn only as far as it stands out of the sand.

An island rock is made whole, 240,000 triangles, and nine tenths of it may lie in the ground for good. All of it was drawn: into the picture, the mirror and the maps, about 1.3 million triangles for three rocks nobody
sees half of. The part's rocks keep their own shape for what is hard to swim through; what is drawn becomes a file of its own (the row's key "near", which adapters/godot/scene_place.gd draws in the piece's place): the
triangles that reach higher than DEEP under the sand as it lies there, its drift included. Nothing is moved or thinned, so the picture is the same.

usage: bare_part.py <part.json> <level folder> <baked pieces folder> <out folder> [--deep 0.4]      writes <out>/<piece>_x<dm>_y<dm>.glb and the key "near" into the part's rows; run again after the sand or a rock has moved
"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from near_stones import load, save
from rock_fall import Drifted
from rock_way import Sand


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('part', 'level', 'pieces', 'out')]; ap.add_argument('--deep', type=float, default=0.4); a = ap.parse_args(); D = json.load(open(a.part)); os.makedirs(a.out, exist_ok=True)
    sand = Drifted(Sand(a.level), os.path.splitext(D['ground'][0].replace('res:/', GODOT))[0] + '.sand'); was = now = 0
    for s in D['stones']:
        at, F, say, node = load(os.path.join(a.pieces, s['piece'] + '.glb')); M = np.array(s['at'], float).reshape(3, 4); assert not {'matrix', 'rotation', 'scale', 'translation'} & set(node), 'a moved node: not foreseen'
        W = at['POSITION'].astype(float); W = np.stack([W[:, 0], -W[:, 2], W[:, 1]], 1) @ M[:, :3].T + M[:, 3]; up = W[:, 2] - sand(W[:, 0], W[:, 1]) > -a.deep; k = up[F].any(1); used, G = np.unique(F[k], return_inverse=True)
        f = os.path.join(a.out, '%s_x%d_y%d.glb' % (s['piece'], *np.round(M[:2, 3] * 10))); save(f, {n: v[used] for n, v in at.items()}, G.reshape(-1, 3), {n: q | {'count': len(used)} for n, q in say.items()}, node); s['near'] = 'res://' + os.path.relpath(os.path.abspath(f), GODOT); was += len(F); now += k.sum(); print('%s at (%.0f, %.0f): %d of %d triangles drawn' % (s['piece'], *M[:2, 3], k.sum(), len(F)))
    open(a.part, 'w').write('{\n' + ',\n'.join('%s: %s' % (json.dumps(k), json.dumps(v, separators=(',', ':'))) for k, v in D.items()) + '\n}\n'); print('all: %d of %d' % (now, was))


if __name__ == '__main__': main()

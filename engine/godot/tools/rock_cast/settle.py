#!/usr/bin/env python3
"""settle.py 0.1.0 (rock cast, 2 Jan 2027): no loose stone hangs over the sand. Each round of sand drifts moves the ground under a heap; reseat.py carries the stones along, but one whose neighbour or drift is gone stays in the air (57 of 404 on the way out of the calm garden, up to 1.7 m, seen by two judges as "hovering").

From the largest to the smallest: what carries a stone is the sand or the top of a larger stone under its middle. One that hangs is let down until a third of its height is in the sand (a tenth in the stone that carries it); one that only touches the sand is pressed in as deep. Stones that sit well keep their place to the millimetre.
usage: settle.py <scene part.json> <its drifts .sand> <out.json> [--level sandboxes/calm_garden] [--deep .33]"""
import argparse, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from rock_way import Sand, read_glb
from rock_fall import Drifted
S = 'assets/world/lagoon_keyframe/style_nemo/'; C = .1


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'sand', 'out')]; ap.add_argument('--level', default='sandboxes/calm_garden'); ap.add_argument('--deep', type=float, default=.33); a = ap.parse_args()
    w = json.load(open(a.scene)); g = Drifted(Sand(a.level), a.sand); piece, rows, top = {}, [], {}
    def body(p, m):
        if p not in piece: V, F = read_glb(S + p + '.glb')[:2]; V = np.asarray(V, float); F = np.asarray(F).reshape(-1, 3); piece[p] = np.r_[V, V[F].mean(1)]
        M = np.array(m, float).reshape(3, 4); return piece[p] @ M[:, :3].T + M[:, 3]
    def stand(V):      # the stone as what others can lie on: the highest point in every cell
        k = np.floor(V[:, :2] / C).astype(int)
        for c, z in zip(map(tuple, k), V[:, 2]): top[c] = max(top.get(c, -99.), z)
    for s in w['stones']: stand(body(s['piece'], s['at'])[:])
    for r in w['rubble']: rows += [(np.ptp(body(r['piece'], m), axis=0).max(), r, i) for i, m in enumerate(r['at'])]
    moved, far = 0, 0.
    for size, r, i in sorted(rows, key=lambda t: -t[0]):
        m = r['at'][i]; V = body(r['piece'], m); H = np.ptp(V[:, 2]); low = V[V[:, 2] < V[:, 2].min() + .3 * H]; n = max(1, len(low) // 300); L = low[::n]; sand = g(L[:, 0], L[:, 1]); rock = np.array([top.get(tuple(k), -99.) for k in np.floor(L[:, :2] / C).astype(int)]); rock = np.where(rock < V[:, 2].max(), rock, -99.)
        mid = lambda z: np.median(z)
        on = mid(rock) > mid(sand) + .05; room = V[:, 2].min() - (mid(rock) if on else mid(sand)); want = -(.1 if on else a.deep) * H
        if room > want + .12 * H + (.02 if on else 0): m[11] = round(m[11] + want - room, 4); moved += 1; far = max(far, room - want); V[:, 2] += want - room
        if size > .35: stand(V)
    json.dump(w, open(a.out, 'w')); print('%s: %d of %d stones let down, the farthest by %.2f m' % (a.out, moved, len(rows), far))


if __name__ == '__main__': main()

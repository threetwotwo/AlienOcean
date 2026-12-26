#!/usr/bin/env python3
"""feet_check.py 0.1.0 (garden picture thread, 26 Dec 2026): which corals of a place stand neither in the sand nor on a rock.
Judges said it of every pair of round 78: what ends above the sand looks set down, not grown. A coral's foot = the lowest fifth of what stands within the inner 45 % of its reach.
It hovers when all of the foot is more than 1.5 cm over the drawn sand and none of it touches a rock (measured to the rock's face, not to its points: those lie up to 20 cm apart). --out: each of those goes straight down until its foot is 3 cm in the sand (never more than --most m; what would need more is only named).
usage: feet_check.py scene.json [--out new_scene.json] [--most .15]     run in engine/godot, about 10 s"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef'))
from carpet import normals, sand, stone
from perch import points


def foot(P, M):      # the foot's points, and how far they are over the sand
    V = P @ M[:, :3].T + M[:, 3]; r = np.hypot(V[:, 0] - M[0, 3], V[:, 1] - M[1, 3]); F = V[r < .45 * np.ptp(V[:, :2], axis=0).max()]; F = F[F[:, 2] <= np.percentile(F[:, 2], 20)]; return F, F[:, 2] - sand(F)


def main():
    a = argparse.ArgumentParser(); a.add_argument('scene'); a.add_argument('--out'); a.add_argument('--most', type=float, default=.15); a = a.parse_args(); s = json.load(open(a.scene))
    R, N = [], []
    for x in s['stones']: V, F = stone(x['piece'], x['at']); R.append(V); N.append(normals(V, F))
    R, N = np.concatenate(R), np.concatenate(N); k = R[:, 2] > sand(R) - .1; R, N = R[k], N[k]; T = cKDTree(R); n = moved = 0
    for x in s['reef']:
        if '/kf_' not in x['file'] or not x['at']: continue
        f = x['file'].replace('.glb', '_l1.glb'); P = points(f if os.path.exists(f) else x['file'])
        for i, m in enumerate(x['at']):
            M = np.array(m, float).reshape(3, 4); p = M[:, 3]
            if abs(p[2] - sand(p[None])[0]) > .3: continue
            n += 1; F, h = foot(P, M)
            d, k = T.query(F); face = np.einsum('ij,ij->i', F - R[k], N[k])
            if h.min() < .015 or ((face < .015) & (d < .4)).any(): continue
            down = h.min() + .03; can = down <= a.most; moved += can; print('%-34s %s hovers %.0f cm%s' % (x['file'].split('/')[-1], p.round(2).tolist(), 100 * h.min(), '' if can else ', too much to sink: look at it'))
            if can: M[2, 3] -= down; x['at'][i] = np.round(M, 5).ravel().tolist()
    print('%d corals near the sand, %d seated' % (n, moved if a.out else 0))
    if a.out: json.dump(s, open(a.out, 'w'))


if __name__ == '__main__': main()

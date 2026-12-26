#!/usr/bin/env python3
"""feet_check.py 0.2.0 (garden picture thread, 26 Dec 2026): which corals of a place stand neither in the sand nor on a rock.
Judges said it of every pair of round 78: what ends above the sand looks set down, not grown. A coral's foot = the lowest fifth of what stands within the inner 45 % of its reach.
It hovers when all of the foot is more than 1.5 cm over the drawn sand and none of it touches a rock (measured to the rock's face, not to its points: those lie up to 20 cm apart). --out: each of those goes straight down until its foot is 3 cm in the sand (never more than --most m; what would need more is only named).
--rock: also the corals ON the rocks. Each has a small stone foot of its own (the lowest tenth of its height); on a steep face its lower half stands out in the open, a brown disc under the
bush (round 79, both judges; 329 of 2,037 corals). With --out such a coral goes straight into the rock until at most a twelfth of its foot shows, never more than a quarter of its height or --most.
usage: feet_check.py scene.json [--rock] [--out new_scene.json] [--most .15]     run in engine/godot, about 20 s"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef'))
from carpet import normals, sand, stone
from perch import points


def foot(P, M):      # the foot's points, and how far they are over the sand
    V = P @ M[:, :3].T + M[:, 3]; r = np.hypot(V[:, 0] - M[0, 3], V[:, 1] - M[1, 3]); F = V[r < .45 * np.ptp(V[:, :2], axis=0).max()]; F = F[F[:, 2] <= np.percentile(F[:, 2], 20)]; return F, F[:, 2] - sand(F)


def in_rock(s, T, R, N, most):
    """how much of each coral's stone foot shows beside the rock it stands on; into the rock with those that show it"""
    n = seen = moved = 0
    for x in s['reef']:
        if '/kf_' not in x['file'] or not x['at']: continue
        f = x['file'].replace('.glb', '_l1.glb'); P = points(f if os.path.exists(f) else x['file']); lo, hi = P[:, 2].min(), P[:, 2].max(); B = P[P[:, 2] < lo + .1 * (hi - lo)]
        for i, m in enumerate(x['at']):
            M = np.array(m, float).reshape(3, 4); V = B @ M[:, :3].T + M[:, 3]; d, k = T.query(V)
            if d.min() > .3: continue
            def out(V):      # the share of the foot over both the rock's face and the sand
                k = T.query(V)[1]; return (np.minimum(np.einsum('ij,ij->i', V - R[k], N[k]), V[:, 2] - sand(V)) > .02).mean()
            n += 1; was = out(V)
            if was <= 1 / 12: continue
            seen += 1; way = N[k].mean(0); way /= np.linalg.norm(way) + 1e-9; far = min(most, .25 * (hi - lo) * np.linalg.norm(M[:, 2])); best = (was, 0.)
            for t in np.arange(.01, far + .001, .01):
                o = out(V - t * way)
                if o < best[0] - .01: best = (o, t)
                if o <= 1 / 12: break
            if best[1]: moved += 1; M[:, 3] -= best[1] * way; x['at'][i] = np.round(M, 5).ravel().tolist()
            if was > .5 or best[0] > .25: print('%-34s %s showed %.0f %% of its foot, now %.0f %% (%.0f cm in)' % (x['file'].split('/')[-1], np.round(np.array(m)[[3, 7, 11]], 2).tolist(), 100 * was, 100 * best[0], 100 * best[1]))
    print('%d corals on rock, %d showed more than a twelfth of their foot, %d went in' % (n, seen, moved))


def main():
    a = argparse.ArgumentParser(); a.add_argument('scene'); a.add_argument('--rock', action='store_true'); a.add_argument('--out'); a.add_argument('--most', type=float, default=.15); a = a.parse_args(); s = json.load(open(a.scene))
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
    if a.rock: in_rock(s, T, R, N, a.most)
    if a.out: json.dump(s, open(a.out, 'w'))


if __name__ == '__main__': main()

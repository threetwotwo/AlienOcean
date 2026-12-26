#!/usr/bin/env python3
"""crust_seats.py 0.1.0 (garden picture thread, 26 Dec 2026): seats a body that grows out of one crust (kf_kit_tubes_*_v259 of the reef thread) on a rounded stone, in place of older pieces.
The crust's lowest ring has to lie in the rock or the sand all round, as shallow as it can, so that much crust shows; no neighbour within 3 cm of the tubes. It tries places up to .24 m round the wanted one, six turns, and two ways of leaning between straight up and square to the stone.
usage: crust_seats.py scene.json --out new_scene.json --put FILE,SCALE,x,y [--put ...] [--drop x,y,z ...]     run in engine/godot, about 20 s for two; FILE as in the scene, x,y in the picture's frame, --drop = seats of the pieces taken out (write --drop=-1,2,-3 when the first number is below zero); on open sand it stands upright
26 Dec, the domes: --put .../kf_kit_tubes_violet_c_v259.glb,1.05,2.42,3.72 --put .../kf_kit_tubes_violet_a_v259.glb,.95,1.03,3.54 --drop 2.37,3.68,-7.75 --drop 2.56,3.86,-7.62 --drop 1.03,3.54,-8.93"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef'))
from carpet import normals, sand, stone
from perch import points
norm = lambda v: v / np.linalg.norm(v); near = lambda f: points(f.replace('.glb', '_l1.glb') if os.path.exists(f.replace('.glb', '_l1.glb')) else f)


class Place:
    def __init__(s, scene, c, gone):
        R, N, O = [], [], []; s.c = c
        for x in scene['stones']:
            V, F = stone(x['piece'], x['at']); k = np.hypot(*(V[:, :2] - c).T) < 1.6
            if k.any(): R.append(V[k]); N.append(normals(V, F)[k])
        for x in scene['reef']:
            for m in x['at']:
                m = np.array(m, float).reshape(3, 4)
                if '/kf_' in x['file'] and np.hypot(*(m[:2, 3] - c)) < 1.6 and not gone(m[:, 3]): O.append(near(x['file']) @ m[:, :3].T + m[:, 3])
        s.R, s.N, s.O = np.concatenate(R), np.concatenate(N), cKDTree(np.concatenate(O)); s.T = cKDTree(s.R)

    def over(s, Q): i = s.T.query(Q)[1]; return np.minimum(np.einsum('ij,ij->i', Q - s.R[i], s.N[i]), Q[:, 2] - sand(Q))      # height over rock and sand

    def seat(s, P, k, xy, turn, q):
        z = np.arange(-1, -13, -.04); ray = np.c_[np.tile(xy, (len(z), 1)), z]; ray = ray[np.abs(ray[:, 2] - np.median(s.R[:, 2])) < 3]; p = ray[np.argmax(s.over(ray) < 0)]; n = s.T.query_ball_point(p, .4)
        w = norm(np.array([0, 0, 1.]) * (1 - q) + (norm(s.N[n].mean(0)) if n else np.array([0, 0, 1.])) * q); x = norm(np.cross([0, 1, 0], w)); a, b = np.cos(turn), np.sin(turn); A = np.c_[x, np.cross(w, x), w] @ np.array([[a, -b, 0], [b, a, 0], [0, 0, 1]]) * k; ring, tube = P[:, 2] < -.19, P[:, 2] > .05
        for d in np.arange(.04, -.16, -.02):
            V = P @ A.T + p + w * d; o = s.over(V)
            if o[ring].max() < -.01: break
        hit = (s.O.query(V[tube & (o > .01)])[0] < .03).mean(); return (o[ring].max() > 0) * 5 + hit * 8 + max(0, -d - .04) * 6 + np.hypot(*(xy - s.c)) * .8 - o.max() * .6, np.c_[A, p + w * d], dict(open=round(float(o[ring].max()), 3), hit=round(float(hit), 3), deep=round(float(-d), 2), tall=round(float(o.max()), 2))


def main():
    a = argparse.ArgumentParser(); a.add_argument('scene'); a.add_argument('--out', required=True); a.add_argument('--put', action='append', default=[]); a.add_argument('--drop', action='append', default=[]); a = a.parse_args(); s = json.load(open(a.scene)); D = [np.array(d.split(','), float) for d in a.drop]; gone = lambda p: any(np.linalg.norm(p - d) < .06 for d in D); new = []
    for t in a.put:
        f, k, x, y = t.split(','); c = np.array([x, y], float); P, L = near(f), Place(s, c, gone)
        o = min((L.seat(P, float(k), c + [i * .12, j * .12], r, q) for i in range(-2, 3) for j in range(-2, 3) for r in np.radians(np.arange(0, 360, 60)) for q in (.3, .55)), key=lambda v: v[0]); print(os.path.basename(f), o[1][:, 3].round(2), o[2]); new.append(dict(file=f, start=[0, 3.0, 6.0, 12.0, 24.0], solid=True, to=0, at=[o[1].round(5).ravel().tolist()], light=[.95]))
    for x in s['reef']:
        n = len(x['at']); keep = [i for i, m in enumerate(x['at']) if not gone(np.array([m[3], m[7], m[11]]))]
        if len(keep) < n: print('out:', n - len(keep), os.path.basename(x['file'])); x.update({k: [v[i] for i in keep] for k, v in x.items() if k != 'start' and isinstance(v, list) and len(v) == n})
    s['reef'] += new; json.dump(s, open(a.out, 'w'))


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""tube_seats.py 0.1.0 (garden picture thread, 26 Dec 2026): tube sponges whose tubes all grow out of the rock.
A tube sponge of the kit (kf_calm_tubes*) is a handful of loose tubes made for flat ground. On a rounded stone the outer ones end in the open: a rounded bottom before the rock, seen by the judges of rounds 78 and 79.
Each tube is a part of its own in the mesh; its foot = the lowest eighth. A tube hangs when a point of its foot stands more than 3 cm over both the rock and the sand; a mouth is shut when a neighbour's arm is within 1.5 cm of its rim. With --out such a sponge gets the nearest seat (at most --far m
away, turned, leant at most half way out of the stone, up to 20 cm in) where none hangs, all stand at least 10 cm out and no neighbour grows into a mouth.
usage: tube_seats.py scene.json [--out new_scene.json] [--far .35]     run in engine/godot, about a minute for a garden"""
import argparse, json, os, struct, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef'))
from carpet import normals, sand, stone
from perch import points
norm = lambda v: v / np.linalg.norm(v)


def tubes(file):      # every tube of a sponge: its foot and its mouth
    V = points(file); b = open(file, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); a = j['accessors'][j['meshes'][0]['primitives'][0]['indices']]; v = j['bufferViews'][a['bufferView']]
    F = np.frombuffer(b, {5125: '<u4', 5123: '<u2'}[a['componentType']], a['count'], 28 + n + v.get('byteOffset', 0) + a.get('byteOffset', 0)).astype(int).reshape(-1, 3); w = np.unique(V.round(4), axis=0, return_inverse=True)[1].ravel(); f = w[F]; k = w.max() + 1
    c = connected_components(coo_matrix((np.ones(2 * len(f)), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(k, k)), directed=False)[1][w]; feet, mouths = [], []
    for p in np.unique(c):
        Q = V[c == p]; h = Q[:, 2]; lo, hi = h.min(), h.max()
        if len(Q) > 40: feet.append(Q[h < lo + .125 * (hi - lo)][::3]); mouths.append(Q[h > hi - .06 * (hi - lo)][::3])
    return feet, mouths


def lean(A, w):      # the turned sponge with its way up on w
    up = norm(A[:, 2]); v = np.cross(up, w); K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return (np.eye(3) + K + K @ K / (1 + up @ w)) @ A


def main():
    a = argparse.ArgumentParser(); a.add_argument('scene'); a.add_argument('--out'); a.add_argument('--far', type=float, default=.35); a = a.parse_args(); s = json.load(open(a.scene)); R, N = [], []
    for x in s['stones']: V, F = stone(x['piece'], x['at']); R.append(V); N.append(normals(V, F))
    R, N = np.concatenate(R), np.concatenate(N); T = cKDTree(R); out = lambda Q: (lambda k: np.minimum(np.einsum('ij,ij->i', Q - R[k], N[k]), Q[:, 2] - sand(Q)))(T.query(Q)[1]); rest = hung = 0
    for x in s['reef']:
        if 'kf_calm_tubes' not in x['file'] or not x['at']: continue
        feet, mouths = tubes(x['file']); C, M = np.concatenate(feet), np.concatenate(mouths); ci, mi = [np.repeat(np.arange(len(q)), [len(v) for v in q]) for q in (feet, mouths)]; far = lambda v, i: np.array([v[i == k].max() for k in range(len(feet))])
        for i, m in enumerate(x['at']):
            P = np.array(m, float).reshape(3, 4); bad = (far(out(C @ P[:, :3].T + P[:, 3]), ci) > .03).sum()
            near = []
            for y in s['reef']:
                if '/kf_' not in y['file']: continue
                for k, q in enumerate(y['at']):
                    q = np.array(q).reshape(3, 4)
                    if (y is not x or k != i) and np.linalg.norm(q[:, 3] - P[:, 3]) < 1.4: f = y['file'].replace('.glb', '_l1.glb'); near.append(points(f if os.path.exists(f) else y['file'])[::2] @ q[:, :3].T + q[:, 3])
            near = cKDTree(np.concatenate(near)) if near else None; best = None; up = norm(P[:, 2]); shut = near is not None and near.query(M @ P[:, :3].T + P[:, 3])[0].min() < .015
            if not bad and not shut: rest += 1; continue
            hung += 1
            for d, sx, sy in sorted((round(float(np.hypot(u, v)), 2), u, v) for u in np.arange(-a.far, a.far + .01, a.far / 3) for v in np.arange(-a.far, a.far + .01, a.far / 3)):
                if d > a.far * 1.05 or best and best[0] == 0 and best[1] < d: break
                p = R[T.query(P[:, 3] + [sx, sy, 0])[1]]; n = N[T.query_ball_point(p, .45)].mean(0); n = norm(n + [0, 0, 1e-6])
                for q in (0, .3, .5):
                    w = norm(up * (1 - q) + n * q); B = lean(P[:, :3], w)
                    for t in np.radians(range(0, 360, 30)):
                        A = B @ np.array([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]])
                        for dz in (-.03, -.1, -.2):
                            D = p + w * dz; g = (far(out(C @ A.T + D), ci) > .03).sum()
                            if best and g > best[0]: continue
                            Q = M @ A.T + D; low = -far(-out(Q), mi); g += (low < .1).sum(); g += int(near is not None and near.query(Q)[0].min() < .04)
                            if best is None or (g, d, q, -dz) < best[:4]: best = (g, d, q, -dz, np.c_[A, D])
            print('%-26s %s %d of %d tubes hang%s; %s' % (os.path.basename(x['file']), P[:, 3].round(2).tolist(), bad, len(feet), ', a neighbour grows through a mouth' if shut else '', 'seated %.0f cm away' % (100 * np.linalg.norm(best[4][:, 3] - P[:, 3])) if best[0] == 0 else 'NO good seat (%d faults left), stays' % best[0]))
            if best[0] == 0: x['at'][i] = best[4].round(5).ravel().tolist()
    print('%d tube sponges stand right, %d did not' % (rest, hung))
    if a.out: json.dump(s, open(a.out, 'w'))


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""plant_rock.py 0.1.0 (garden picture thread, 2 Jan 2027): a few corals set by hand on a rock, each with a job, as a part of a level in a file of its own.

A level's scene.json belongs to its lead and the rocks of a way to way_part.py; what somebody plants on those rocks stands in this third file, which the level's profile names in "beside". A new round of either leaves it alone.
Each coral is asked for by a place near the rock. The tool finds the skin there, lets the coral grow out of it (between straight out and straight up), sinks its foot until no hollow shows, and says which are not rooted.

usage: plant_rock.py <plan.json> <rocks.json> <scene.json> <out.json>      in engine/godot; rocks.json = the part with the stones (way_out.json); scene.json = where the distances of the kinds are taken from
plan: {"what": "...", "groups": [{"name": "...", "job": "...", "corals": [{"kind": "kf_fan_tall_amber_v279", "near": [x, y, z], "size": 0.5,
  "out": 0.3        0 = grows straight up, 1 = straight out of the rock;       "lean": [x, y]: and this much to that side
  "face": [x, y]    what has a broad side shows it this way;                   "turn": degrees round its own stem for what has none
  "light": 1.0, "sink": 0.0 (more of it, m), "like": "kf_..." (a kind whose distances it takes, when the scene has none of its own)}]}]}"""
import json, os, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); sys.path[:0] = [os.path.join(HERE, '../blockout'), os.path.join(HERE, '../reef_rock'), HERE]
import garden_step as g
from finish_head import read_glb
from perch import points
BOX = 'assets/world/lagoon_keyframe/style_nemo/'; unit = lambda v: np.asarray(v, float) / (np.linalg.norm(v) + 1e-12)


def skin(stones, near, reach=4.0):      # middles and outward directions of the faces near what is planted
    P, N = [], []
    for q in stones:
        m = np.array(q['at'], float).reshape(3, 4); V, F = read_glb(os.path.join(GODOT, BOX, q['piece'] + '.glb'))[:2]; T = (V.astype(float) @ m[:, :3].T + m[:, 3])[F.astype(int)]; c = T.mean(1); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); s = np.sign(np.einsum('ij,ij->', n, c - c.mean(0))) or 1
        k = near.query(c, distance_upper_bound=reach)[0] < reach; P.append(c[k]); N.append(s * n[k])
    P, N = np.concatenate(P), np.concatenate(N); return P, N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12), cKDTree(P)


def seat(q, rock):
    P, N, tree = rock; size = float(q['size']); broad = 'face' in q; V = points(os.path.join(GODOT, BOX, q['kind'] + '.glb')); a = P[tree.query(q['near'])[1]]; r = max(0.10, 0.16 * size); j = tree.query_ball_point(a, max(r, 0.15)); out = unit(N[j].mean(0))
    k = float(q.get('out', 0.3)); Z = unit(k * out + (1 - k) * np.array([0, 0, 1.0]) + np.r_[q.get('lean', [0, 0]), 0])
    if broad: Y = unit(np.r_[q['face'], 0]); Y = unit(Y - Z * (Y @ Z)); X = np.cross(Y, Z)
    else: t = np.radians(float(q.get('turn', 0))); X = unit(np.cross([0, 1.0, 0], Z) if abs(Z[1]) < .9 else np.cross([1.0, 0, 0], Z)); Y = np.cross(Z, X); X, Y = np.cos(t) * X + np.sin(t) * Y, np.cos(t) * Y - np.sin(t) * X
    d = P - a; h = d @ Z; off = np.linalg.norm(d - h[:, None] * Z, axis=1); foot = (off < r) & (np.abs(h) < 2.5 * r); low = float(np.quantile(h[foot], 0.15)) if foot.sum() > 3 else 0.0; stem = -float(V[:, 2].min()) * size      # how much of it is made to stand in the rock
    at = a + Z * (low + min(stem, 0.06) * 0.5 - 0.02 - float(q.get('sink', 0.0))); M = np.c_[np.c_[X, Y, Z] * size, at]; W = V @ M[:, :3].T + M[:, 3]; F = W[(V[:, 2] < V[:, 2].min() + 0.12 * np.ptp(V[:, 2])) & (np.hypot(V[:, 0], V[:, 1]) < 0.45 * np.ptp(V[:, :2], axis=0).max())]
    d, i = tree.query(F); held = (d < 0.12) | (np.einsum('ij,ij->i', F - P[i], N[i]) < 0); return M, float(held.mean()), W


def main():
    plan, rocks, scene, dest = sys.argv[1:5]; D = json.load(open(plan)); S = json.load(open(rocks)); far = {}
    for e in json.load(open(scene))['reef']: far.setdefault(os.path.basename(e['file'])[:-4], (e['start'], e.get('solid', True), e.get('to', 0)))
    asks = [q for G in D['groups'] for q in G['corals']]; rock = skin(S['stones'], cKDTree([q['near'] for q in asks])); reef, loose = {}, []
    for G in D['groups']:
        for q in G['corals']:
            M, held, W = seat(q, rock); start, solid, to = far[q.get('like', q['kind'])]; e = reef.setdefault(q['kind'], dict(file=BOX + q['kind'] + '.glb', start=start, solid=solid, to=to, at=[], light=[])); e['at'].append([round(float(v), 4) for v in M.reshape(-1)]); e['light'].append(float(q.get('light', 1.0)))
            print('%-10s %-30s at %6.2f %6.2f %6.2f  %.2f m high, foot %3.0f %% in rock' % (G['name'], q['kind'], *M[:, 3], np.ptp(W[:, 2]), 100 * held))
            if held < 0.5: loose.append(q['kind'])
    part = {'schema': 'scene-place/1', 'what': D['what'], 'stones': [], 'reef': list(reef.values())}
    open(dest, 'w').write('{\n' + ',\n'.join('%s: %s' % (json.dumps(k), json.dumps(v, separators=(',', ':'), ensure_ascii=False)) for k, v in part.items()) + '\n}\n'); print('%d corals of %d kinds; not rooted: %s' % (len(asks), len(reef), loose or 'none')); sys.exit(1 if loose else 0)


if __name__ == '__main__': main()

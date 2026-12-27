#!/usr/bin/env python3
"""grit_gone.py 0.1.0 (garden picture thread, 27 Dec 2026): the coarse grit in the sand goes with the rock it lay round.

The calm garden's own sand carries, in its colours' fourth channel, how fine it is (1 = clean, lower = shell grit in the seam at a rock's foot: tools/blockout/garden_ground.py). It was laid once, from the picture's scene. When a part of
a rock goes under the sand afterwards (part_under.py), its grit stayed and drew the old outline as a rose grey patch on clean sand. Here every place whose nearest rock has gone farther off gets clean sand again, softly; where the rock
stands as it stood, no grain changes, and nothing but that one channel is written.

usage: grit_gone.py <ground_near.glb> <old scene.json> <new scene.json> <out.glb>      in engine/godot, a few seconds
"""
import json, os, struct, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); sys.path[:0] = [os.path.join(HERE, '../blockout'), os.path.join(HERE, '../reef_rock'), os.path.join(HERE, '../reef'), HERE]
import garden_step as g
REACH, SOFT, STEP = 2.5, (0.05, 0.40), 0.05      # m: grit lies no farther from a rock than this; so much farther off must the nearest rock be for a grain to begin to go, and for all of it to be gone; how close the points on a rock's face lie


def outline(stones, sand):
    """Where these stones stand over the sand, from above."""
    out = []
    for q in stones:
        m = np.array(q['at'], float).reshape(3, 4); V, F = g.read_glb(os.path.join(g.PIECES, q['piece'] + '.glb'))[:2]; T = (V.astype(float) @ m[:, :3].T + m[:, 3])[np.array(F).reshape(-1, 3)]
        a = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; r = np.random.default_rng(0); i = r.choice(len(T), int(a.sum() / STEP ** 2) + 1, p=a / a.sum()); w = r.random((len(i), 2)); k = w.sum(1) > 1; w[k] = 1 - w[k]
        P = T[i, 0] + w[:, :1] * (T[i, 1] - T[i, 0]) + w[:, 1:] * (T[i, 2] - T[i, 0]); h = P[:, 2] - sand(P); out.append(P[(h > 0) & (h < 1.0), :2])
    return np.concatenate(out)


def main():
    ground, old, new, out = sys.argv[1:5]; s0, s1 = json.load(open(old)), json.load(open(new)); key = lambda q: (q['piece'], tuple(np.round(q['at'], 3)))
    had, has = {key(q) for q in s0['stones']}, {key(q) for q in s1['stones']}; gone = [q for q in s0['stones'] if key(q) not in has]; assert gone, 'no stone changed'
    sand = g.Sand(os.path.join(GODOT, 'sandboxes/calm_garden'), json.load(open(os.path.join(GODOT, 'sandboxes/calm_garden/profile.json')))['ground'])
    b = bytearray(open(ground, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); A = J['meshes'][0]['primitives'][0]['attributes']
    def at(name):
        x = J['accessors'][A[name]]; v = J['bufferViews'][x['bufferView']]; return 28 + n + v.get('byteOffset', 0) + x.get('byteOffset', 0), x['count'], v.get('byteStride', 0), x['componentType']
    o, c, st, ty = at('POSITION'); assert ty == 5126 and st in (0, 12); V = np.frombuffer(bytes(b[o:o + 12 * c]), '<f4').reshape(-1, 3); X = np.c_[V[:, 0], -V[:, 2]]      # (the file is Y up)
    o, c, st, ty = at('COLOR_0'); assert ty == 5121 and st in (0, 4); C = np.frombuffer(bytes(b[o:o + 4 * c]), 'u1').reshape(-1, 4).copy()
    lost = outline(gone, sand); near = np.flatnonzero((cKDTree(lost).query(X, distance_upper_bound=REACH)[0] < REACH) & (C[:, 3] < 255)); stand = lambda s: [q for q in s['stones'] if np.hypot(*(np.array(q['at'])[[3, 7]] - lost.mean(0))) < 80]
    d0, d1 = (cKDTree(outline(stand(s), sand)).query(X[near])[0] for s in (s0, s1)); k = np.clip((d1 - d0 - SOFT[0]) / (SOFT[1] - SOFT[0]), 0, 1); k = k * k * (3 - 2 * k)
    was = C[near, 3].copy(); C[near, 3] = np.round(was + (255 - was.astype(float)) * k).astype('u1'); b[o:o + 4 * c] = C.tobytes(); open(out, 'wb').write(bytes(b)); m = C[near, 3] != was
    print('%d stones changed; grit gone at %d of %d corners, %.1f m2 about [%.1f, %.1f]' % (len(gone), m.sum(), len(X), len({tuple(p) for p in np.floor(X[near][m] / .2).astype(int)}) * .04, *(X[near][m].mean(0) if m.any() else (0, 0))))


main()

#!/usr/bin/env python3
"""part_under.py 0.1.0 (rock cast, 27 Dec 2026): one named part of a finished rock ends in a broken edge and goes under the sand; the rest of the rock, its paint and every coral on it stay to the millimetre.

For a rock that is right but for one lobe. The garden's first reef had a low skirt that left it through a neck a metre wide and 10 cm high and ran on for two metres: from her way in it was a tail (the garden's picture thread, 27 Dec).
Growing the reef anew would have moved the sixty corals on it. Here the corners inside an outline are let down by `deep`, over `edge` metres at its border, and their normals turn with the slope: so the rock breaks off there and its lobe lies buried.
A plan's "rows": {"piece": new name, "from": the piece that stands there, "at": [x, y] of its place, "under": [[[x, y], ...], ...] outlines in the level's frame, "deep": m (.6), "edge": m (.18), "seed"}
LEARNT: a drift laid over such a lobe instead ("dunes", sand_bank.py) looks like a cloth over a box.
usage: part_under.py <plan.json> <level folder (scene.json)> <pieces folder> <out folder>       writes <piece>.glb, says which corals stood there. It wears the old piece's maps: its row in the scene gets "skin": <from> (adapters/godot/scene_place.gd). Then the store, near_stones.py for a stone with "near", the rubble at its foot, sand_bank.py.
"""
import json, math, os, struct, sys
import numpy as np
from scipy import ndimage as nd
C = 0.02      # m a cell of the plan


def slope(polys, deep, edge, seed):      # how far every place goes down (m), and that map's corner
    q = np.concatenate([np.array(p, float) for p in polys]); a = q.min(0) - 1.0; n = np.ceil((q.max(0) + 1.0 - a) / C).astype(int); X, Y = np.meshgrid(a[0] + np.arange(n[0]) * C, a[1] + np.arange(n[1]) * C, indexing='ij'); rng = np.random.default_rng(seed)
    def soft(w): g = nd.gaussian_filter(rng.normal(size=X.shape), w / C / 4); return (g - g.mean()) / g.std()
    X, Y = X + 0.05 * soft(0.5) + 0.02 * soft(0.16), Y + 0.05 * soft(0.5) + 0.02 * soft(0.16); m = np.zeros(X.shape, bool)
    for p in polys:
        p = np.array(p, float); k = np.zeros(X.shape, bool)
        for (x0, y0), (x1, y1) in zip(p, np.roll(p, -1, 0)):
            if y0 != y1: k ^= ((Y >= min(y0, y1)) & (Y < max(y0, y1))) & (X < x0 + (Y - y0) * (x1 - x0) / (y1 - y0))
        m |= k
    t = np.clip(nd.distance_transform_edt(m) * C / edge, 0, 1); return nd.gaussian_filter(deep * t * t * (3 - 2 * t), 0.8), a


def lower(path, out, name, M, H, a):      # the same file with the corners inside the outline let down; everything else byte for byte
    b = bytearray(open(path, 'rb').read()); n = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + n]); body = np.frombuffer(bytes(b[28 + n:]), np.uint8).copy(); K = M[:, :3]; k = np.linalg.norm(K[:, 0]); moved = 0
    def view(i): c = j['accessors'][i]; v = j['bufferViews'][c['bufferView']]; w = {'VEC3': 3, 'VEC4': 4}[c['type']]; assert c['componentType'] == 5126; return np.ndarray((c['count'], w), np.float32, body.data, v.get('byteOffset', 0) + c.get('byteOffset', 0), (v.get('byteStride', 0) or 4 * w, 4)), c
    up = lambda v: np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1); back = lambda v: np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1); gx, gy = np.gradient(H, C)
    for mesh in j['meshes']:
        for q in mesh['primitives']:
            P, c = view(q['attributes']['POSITION']); W = up(P.astype(float)) @ K.T + M[:, 3]; i = (W[:, :2] - a).T / C; f, fx, fy = (nd.map_coordinates(g, i, order=1) for g in (H, gx, gy)); on = f > 1e-4; moved += int(on.sum()); W[:, 2] -= f; P[on] = back((W - M[:, 3]) @ K / k ** 2)[on]; c['min'], c['max'] = P.min(0).tolist(), P.max(0).tolist()
            if 'NORMAL' in q['attributes']: N = view(q['attributes']['NORMAL'])[0]; w = up(N.astype(float)) @ K.T / k; w = w + np.c_[fx * w[:, 2], fy * w[:, 2], 0 * fx]; w /= np.linalg.norm(w, axis=1)[:, None]; N[on] = back(w @ K / k)[on]
            if 'TANGENT' in q['attributes']: T = view(q['attributes']['TANGENT'])[0]; t = up(T[:, :3].astype(float)) @ K.T / k; t[:, 2] -= fx * t[:, 0] + fy * t[:, 1]; t -= w * (t * w).sum(1)[:, None]; t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]; T[on, :3] = back(t @ K / k)[on]
    old = os.path.basename(path)[:-4].split('_x')[0]; s = json.dumps(j, separators=(',', ':')).replace(old, name).encode(); s += b' ' * (-len(s) % 4); d = body.tobytes(); open(out, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(s) + len(d)) + struct.pack('<II', len(s), 0x4E4F534A) + s + struct.pack('<II', len(d), 0x004E4942) + d); return moved


def main(plan, level, pieces, out):
    s = json.load(open(os.path.join(level, 'scene.json'))); os.makedirs(out, exist_ok=True)
    for r in json.load(open(plan))['rows']:
        q = [q for q in s['stones'] if q['piece'] in (r['from'], r['piece']) and math.hypot(q['at'][3] - r['at'][0], q['at'][7] - r['at'][1]) < 0.2]
        if len(q) != 1: raise SystemExit('%s: %d stones %s at %s' % (r['piece'], len(q), r['from'], r['at']))
        M = np.array(q[0]['at'], float).reshape(3, 4); H, a = slope(r['under'], r.get('deep', 0.6), r.get('edge', 0.18), r.get('seed', 1)); n = lower(os.path.join(pieces, r['from'] + '.glb'), os.path.join(out, r['piece'] + '.glb'), r['piece'], M, H, a)
        print('%s: %d corners let down, up to %.2f m' % (r['piece'], n, H.max()))
        for e in s['reef']:
            for i, m in enumerate(e['at']):
                c = ((m[3] - a[0]) / C, (m[7] - a[1]) / C)
                if 0 <= c[0] < H.shape[0] and 0 <= c[1] < H.shape[1] and H[int(c[0]), int(c[1])] > 0.01 and not os.path.basename(e['file']).startswith('seam_'): print('  stood there: %s %d at %.2f, %.2f' % (os.path.basename(e['file'])[:-4], i, m[3], m[7]))


if __name__ == '__main__': main(*sys.argv[1:])

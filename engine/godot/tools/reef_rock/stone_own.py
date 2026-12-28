#!/usr/bin/env python3
"""stone_own.py 0.1.0 (reef rock, 25 Dec 2026): a stone of its own for one place. A great hill sunk into the sand serves as a low ledge in many places, but
there 95 % of its skin, and of its maps, lies buried: what shows is blurred. This takes the shape as it stands in ONE place, cuts it a little under the
sand, and gives the field finish_head.py works on, at the size it stands (scale 1). It sits in the same place with the same outline.
usage: stone_own.py <list.json> <level folder (scene.json, ground.b64, profile.json)> <work dir> <out scene.json> [folder for the old shapes under the new names]
Row key `source` (the record the piece was grown with): the same growth at this place's size, so what shows keeps its carved form. Row key `sink` (m): a part of the stone
that stands apart and shows less than this over the sand goes 0.3 m under it; the ripples cut such a thin sheet into rags, like paint spilt on the sand.
A row of the list: piece (new), from (the piece that stands there), at (x, y of its place), field (the .npz it was made from), cell, seed, rec_keys.
Then: stone_seats.py with the out scene and a swap that names each new piece as itself (old shapes: that last folder), batch.py --stage finish.
"""
import base64, json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '../blockout')]
import grid as G
import cover
from finish_head import read_glb
UNDER = 0.55   # m of stone kept under the sand, so ripples and a shifting bank never bare its cut


class Sand:
    """The level's ground under a point of the scene."""
    def __init__(s, level):
        s.g = json.load(open(os.path.join(level, 'profile.json')))['ground']; s.Z = np.frombuffer(base64.b64decode(open(os.path.join(level, s.g.get('file', 'ground.b64'))).read()), '<i2').reshape(s.g['ny'], s.g['nx']) / 100.0      # its grid lies in the picture's own frame, as the scene does
    def __call__(s, x, y):
        from scipy.ndimage import map_coordinates
        return map_coordinates(s.Z, [(np.ravel(y) - s.g['y0']) / s.g['cell'], (np.ravel(x) - s.g['x0']) / s.g['cell']], order=1, mode='nearest').reshape(np.shape(x))


def shows(V, T, M, sand, h=0.04):
    """How far the stone stands over the sand, seen from above (m, -9 beside it), and the corner of that map."""
    A = (V @ M[:, :3].T + M[:, 3])[T]; c = A.mean(1); A = A[A[:, :, 2].max(1) > sand(c[:, 0], c[:, 1]) - 0.5]; Q = np.concatenate([A[:, 0] * (1 - u - v) + A[:, 1] * u + A[:, 2] * v for u in np.arange(0, 1.01, 0.1) for v in np.arange(0, 1.01 - u, 0.1)])
    lo = Q.min(0)[:2] - 0.2; H = np.full(np.ceil((Q.max(0)[:2] + 0.2 - lo) / h).astype(int) + 1, -9.0); i = np.round((Q[:, :2] - lo) / h).astype(int); np.maximum.at(H, (i[:, 0], i[:, 1]), Q[:, 2] - sand(Q[:, 0], Q[:, 1])); return H, lo


def sunk(H, lo, low, x, y, h=0.04):
    """How high the stone may reach over the sand at x, y: 0.3 m under it at its thin outliers (none higher than `low`), rising a metre a metre away from them."""
    from scipy import ndimage as nd
    L, n = nd.label(nd.binary_closing(H > 0, iterations=2)); thin = np.isin(L, [k for k in range(1, n + 1) if H[(L == k)].max() < low]) & (L > 0)
    if not thin.any(): return np.full(np.shape(x), 9.0)
    p = 100; D = nd.distance_transform_edt(~np.pad(thin, p)) * h; print('%d thin outliers go under the sand, %.2f m2' % (nd.label(thin)[1], (thin & (H > 0)).sum() * h * h)); return -0.3 + np.maximum(0, nd.map_coordinates(D, [(x - lo[0]) / h + p, (y - lo[1]) / h + p], order=1, mode='nearest') - 0.25)


def write_mesh(path, V, T):   # just enough of a .glb for stone_seats.py
    import finish_head as F
    y = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1).astype(np.float32); F.write_glb(path, [dict(name='old', POSITION=y, TEXCOORD_0=np.zeros((len(y), 2), np.float32), F=T)])


def main(rows, level, work, out, old=None):
    rows = json.load(open(rows)); s = json.load(open(os.path.join(level, 'scene.json'))); sand = Sand(level); root = os.path.join(HERE, '../..')
    for r in rows:
        q = [q for q in s['stones'] if q['piece'] == r['from'] and math.hypot(q['at'][3] - r['at'][0], q['at'][7] - r['at'][1]) < 0.2]
        if len(q) != 1: raise SystemExit('%s: %d stones %s at %s' % (r['piece'], len(q), r['from'], r['at']))
        q = q[0]; M = np.array(q['at'], float).reshape(3, 4); k = float(np.linalg.norm(M[:, 0])); R = M[:, :3] / k; g = np.load(r['field'].replace('WORK', work)); src = json.load(open(r['source'].replace('WORK', work))) if 'source' in r else {}; g = cover.footed(g, src['seed'], *src['foot']) if 'foot' in src else g; h0, lo0, d0 = float(g['h']), np.asarray(g['lo'], float), g['d'].astype(np.float32); h = r['cell']
        # the part that shows, in the new piece's own frame (turned as before, but at its true size)
        I = np.argwhere(np.abs(d0) < 0.6 * h0); P = (I * h0 + lo0) * k; W = P @ R.T + M[:, 3]; c = W[:, 2] > sand(W[:, 0], W[:, 1]) - UNDER; P, W = P[c], W[c]; lo = P.min(0) - 0.45; n = np.ceil((P.max(0) + 0.45 - lo) / h).astype(int) + 1
        x, y = np.meshgrid(lo[0] + np.arange(n[0]) * h, lo[1] + np.arange(n[1]) * h, indexing='ij'); w = np.stack([x, y], -1) @ R[:2, :2].T + M[:2, 3]; floor = sand(w[..., 0], w[..., 1]) - M[2, 3]     # the sand, in the piece's own height
        if 'sink' in r: V, T, _ = read_glb(os.path.join(root, 'assets/world/lagoon_keyframe/style_nemo', r['from'] + '.glb')); H, c0 = shows(V.astype(float), T, M, sand); floor2 = floor + sunk(H, c0, r['sink'], w[..., 0], w[..., 1])
        d = np.empty(n, np.float32); own = np.empty(n, np.int32); young = np.empty(n, np.float32)
        for i in range(n[2]):
            z = lo[2] + i * h; p = ((np.stack([x.ravel(), y.ravel(), np.full(x.size, z)], 1) / k - lo0) / h0).astype(np.float32); d[:, :, i] = G.sample(d0, p).reshape(x.shape) * k; young[:, :, i] = G.sample(g['young'].astype(np.float32), p).reshape(x.shape); j = np.clip(np.round(p).astype(int), 0, np.array(d0.shape) - 1); own[:, :, i] = g['owner'][j[:, 0], j[:, 1], j[:, 2]].reshape(x.shape); d[:, :, i] = np.minimum(d[:, :, i], z - (floor - UNDER))
            if 'sink' in r: d[:, :, i] = np.minimum(d[:, :, i], 0.7 * (floor2 - z))
        d = G.redistance(G.blur(d, max(1, int(round(0.6 * h0 * k / h)))), h, 0.4)     # its cells were coarser: no steps of theirs
        q['piece'] = r['piece']; q.pop('coat', None); q['at'] = [round(float(v), 6) for v in np.c_[R, M[:, 3]].reshape(-1)]; t = os.path.join(work, '%s_%d' % (r['piece'], r['seed'])); np.savez(t + '.npz', d=d, lo=lo, h=h, owner=own, young=young)
        C = cover.near(None, root, r['piece'], scene_=s); top = float(sand(W[:, 0], W[:, 1]).min() - M[2, 3]); json.dump({'seed': r['seed'], 'ground': round(top - 0.3, 3), 'corals': np.round(C, 3).tolist(), **({'old': {**src['old'], 'size': round(src['old'].get('size', 1.0) * k, 4)}, 'swell': round(max(0.22, 4 * float(g['h'])) * k, 4), 'broad': src.get('broad', 1.0) * k, 'cover': src.get('cover', 1.0)} if src else {}), **r.get('rec_keys', {})}, open(t + '.json', 'w'))
        if old: V, T, _ = read_glb(os.path.join(root, 'assets/world/lagoon_keyframe/style_nemo', r['from'] + '.glb')); os.makedirs(old, exist_ok=True); write_mesh(os.path.join(old, r['piece'] + '.glb'), V.astype(float) * k, T)
        print('%s: %s cells of %.3f, %d corals in the place, from %s at %.2f of its size' % (r['piece'], tuple(n), h, len(C), r['from'], k), flush=True)
    json.dump(s, open(out, 'w'), separators=(',', ':'))


if __name__ == '__main__': main(*sys.argv[1:])

#!/usr/bin/env python3
"""near_stones.py 0.1.0 (garden picture thread, 27 Dec 2026): a stone finer where she swims past it, and only there.
A stone of the garden has 32,000 to 70,000 triangles for 5 to 25 m, so its sides are 10 to 25 cm long: from 1.5 m its outline over the sand runs in straight pieces of 60 to 130 pixels (Gary,
zoomed in on the phone: "Lots of artifacts going on"). Four times the triangles everywhere would cost a million. Here every side that is longer than MOST pixels, seen from the nearest point
of her way (tools/blockout/coarse_seen.py way(), and ROAM round it), gets a new corner on the curve its two ends' normals describe (PN triangles, Vlachos 2001), and again, three times at most. What lies further away, or deep in the
sand, stays as it is. A side is split for both its triangles at once, so nothing gapes. Paint, picture coordinates and maps stay the stone's own.
Each stone of the scene that needed it gets its own file <out>/<piece>_x<dm>_y<dm>.glb and the key "near" in its row; scene_place.gd draws that file instead of the piece's own shape. What she bumps into stays the piece's.
usage: near_stones.py <scene.json> <level folder> <pieces folder> <out folder> [--most 26] [--write]     run in engine/godot, about a minute"""
import argparse, json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'blockout'), os.path.join(HERE, '..', 'reef'), os.path.join(HERE, '..', 'reef', 'kit')]
from coarse_seen import PX, NEAR, way
from near_level import TYPES, WIDE
import garden_step as g
from scipy.spatial import cKDTree
ROAM = 1.5      # m: how far a player strays from the drawn way without thinking of it
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=1), 1e-9)[:, None]


def load(path):      # the drawn shape of a file: its corners' records, its triangles, and what the file says of them
    b = open(path, 'rb').read(); n = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + n]); body = b[28 + n:]; node = [x for x in j['nodes'] if 'mesh' in x and not x['name'].endswith('_TRI') and '_COL' not in x['name']][0]; q = j['meshes'][node['mesh']]['primitives'][0]
    def get(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(TYPES[a['componentType']]); w = WIDE[a['type']]
        return np.ndarray((a['count'], w), t, body, v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride', 0) or w * t.itemsize, t.itemsize)).copy()
    return {k: get(i) for k, i in q['attributes'].items()}, get(q['indices']).reshape(-1, 3).astype(int), {k: j['accessors'][i] for k, i in q['attributes'].items()}, node


def save(path, at, F, say, node):
    data, views, acc = [], [], []
    def put(A, a, target):
        raw = A.tobytes(); views.append(dict(buffer=0, byteOffset=sum(map(len, data)), byteLength=len(raw), target=target)); data.append(raw + bytes(-len(raw) % 4)); a = {k: v for k, v in a.items() if k not in ('byteOffset', 'min', 'max', 'sparse')}; a.update(bufferView=len(views) - 1, count=len(A)); acc.append(a)
        return len(acc) - 1
    att = {k: put(A, say[k], 34962) for k, A in at.items()}; acc[att['POSITION']].update(min=at['POSITION'].min(0).tolist(), max=at['POSITION'].max(0).tolist()); i = put(F.reshape(-1, 1).astype('<u4'), dict(componentType=5125, type='SCALAR'), 34963)
    raw = b''.join(data); j = dict(asset=dict(version='2.0', generator='near_stones.py'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict({k: v for k, v in node.items() if k != 'children'}, mesh=0)], meshes=[dict(primitives=[dict(attributes=att, indices=i)])], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(raw))])
    h = json.dumps(j, separators=(',', ':')).encode(); h += b' ' * (-len(h) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(h) + len(raw)) + struct.pack('<I4s', len(h), b'JSON') + h + struct.pack('<I4s', len(raw), b'BIN\0') + raw)


def finer(at, F, A, line, sand, most):
    """one round: every side that looks longer than most pixels gets a corner"""
    P = at['POSITION'].astype(float); W, me = np.unique(P.round(4), axis=0, return_inverse=True); me = me.ravel(); N = np.zeros_like(W); np.add.at(N, me, at['NORMAL'].astype(float)); N = unit(N)
    S = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); w = np.sort(me[S], 1); E, k = np.unique(w, axis=0, return_inverse=True); k = k.ravel(); p, q, m, n = W[E[:, 0]], W[E[:, 1]], N[E[:, 0]], N[E[:, 1]]; d = q - p
    here = lambda X: np.stack([X[:, 0], -X[:, 2], X[:, 1]], 1) @ A[:, :3].T + A[:, 3]
    mid = here((p + q) / 2); far = np.maximum(line.query(mid)[0] - ROAM, NEAR); px = np.linalg.norm(d, axis=1) * np.linalg.norm(A[:, 0]) * PX / far; cut = (px > most) & (mid[:, 2] > sand(mid) - .25)
    if not cut.any(): return at, F, 0
    up = np.clip((-(d * m).sum(1)[:, None] * m + (d * n).sum(1)[:, None] * n) / 8, -.12 * np.linalg.norm(d, axis=1)[:, None], .12 * np.linalg.norm(d, axis=1)[:, None]); new = (p + q) / 2 + up
    c = cut[k]; o = np.sort(S, 1); U, u = np.unique(o[c], axis=0, return_inverse=True); of = np.zeros(len(U), int); of[u.ravel()] = k[c]; ids = np.full(len(S), -1); ids[c] = u.ravel() + len(P); a, b, e = ids.reshape(3, -1); out = {}
    for name, R in at.items():
        x, y = R[U[:, 0]].astype(float), R[U[:, 1]].astype(float); v = new[of] if name == 'POSITION' else (x + y) / 2
        if name == 'NORMAL': v = unit(v)
        if name == 'TANGENT': v[:, :3] = unit(v[:, :3]); v[:, 3] = x[:, 3]
        out[name] = np.concatenate([R, np.round(v).astype(R.dtype) if R.dtype.kind == 'u' else v.astype(R.dtype)])
    T = []; three = np.stack([a, b, e], 1); have = three >= 0; many = have.sum(1); T.append(F[many == 0])
    s = many == 3; x, y, z = F[s].T; i, j, l = three[s].T; T += [np.stack(t, 1) for t in ((x, i, l), (i, y, j), (l, j, z), (i, j, l))]
    for r in range(3):      # turned so that the odd side comes last (two cuts) or first (one)
        G, H = np.roll(F, -r, 1), np.roll(three, -r, 1); s = (many == 2) & (H[:, 2] < 0); x, y, z = G[s].T; i, j = H[s, 0], H[s, 1]; T += [np.stack(t, 1) for t in ((i, y, j), (x, i, j), (x, j, z))]
        s = (many == 1) & (H[:, 0] >= 0); x, y, z = G[s].T; i = H[s, 0]; T += [np.stack(t, 1) for t in ((x, i, z), (i, y, z))]
    return out, np.concatenate(T), int(cut.sum())


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('scene', 'level', 'pieces', 'out')]; ap.add_argument('--most', type=float, default=26.); ap.add_argument('--write', action='store_true'); a = ap.parse_args()
    s = json.load(open(a.scene)); prof = json.load(open(os.path.join(a.level, 'profile.json'))); sand = g.Sand(a.level, prof['ground']); line = cKDTree(way(prof['ways'])); os.makedirs(a.out, exist_ok=True); more = 0
    for q in s['stones']:
        q.pop('near', None); A = np.array(q['at'], float).reshape(3, 4); at, F, say, node = load(os.path.join(a.pieces, q['piece'] + '.glb')); n = len(F); rounds = []
        for _ in range(3):
            at, F, cut = finer(at, F, A, line, sand, a.most)
            if not cut: break
            rounds.append(cut)
        if len(F) < 1.02 * n: continue
        f = os.path.join(a.out, '%s_x%d_y%d.glb' % (q['piece'], round(10 * A[0, 3]), round(10 * A[1, 3]))); save(f, at, F, say, node); q['near'] = 'res://' + os.path.relpath(f, '.'); more += len(F) - n
        print('%-28s %s  %6d -> %6d triangles, sides cut %s, %.1f MB' % (q['piece'], A[:, 3].round(1), n, len(F), rounds, os.path.getsize(f) / 1e6), flush=True)
    print('STONES %d more triangles in %d files' % (more, sum('near' in q for q in s['stones'])))
    if a.write: json.dump(s, open(a.scene, 'w'), separators=(',', ':'))


if __name__ == '__main__': main()

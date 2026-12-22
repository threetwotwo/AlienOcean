"""grass_blades.py 0.1.0 (lagoon surfaces thread, 22 Dec 2026): the seagrass tiles' own blades as a table for the game's grass.
Why: GrassField planted its own straps on the tiles' roots and threw the blades away: length from the tile's height, width, lean and
density from constants. The Blender key frame draws the tiles' blades, so the two meadows could never agree. This reads each blade
(a connected piece longer than 12 cm; the shorter pieces are leaf litter) as: root, comb direction, arc length, bend, width, colour.
The bend: every measured blade stands up at its root and turns over the first ~60 % of its length to an angle it then keeps, so one
number (that end angle) gives the blade; it is solved from the blade's own height / arc length (look/seagrass.gdshader bends the same way).
Usage: python grass_blades.py <out.json> <tile.glb>...     (numpy + scipy; the tile's name without a _g<N> tag is its key)
Out: {"tiles": {name: [[x, y, z, dir_x, dir_z, length, bend_rad, width, r, g, b], ...]}} in the tile's own frame (metres, y up, linear colour)."""
import json, re, struct, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

MIN_BLADE = 0.12
TURN = 0.6            # share of the length over which a blade turns (keep equal to BEND_TURN in look/seagrass.gdshader)


def bend_ratio(b, n=64):   # height / length of a blade whose end angle is b
    h = (np.arange(n) + 0.5) / n; r = 1.0 - (1.0 - np.minimum(h / TURN, 1.0)) ** 2
    return np.cos(np.multiply.outer(b, r)).mean(-1)


def load(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        dt = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        sz = np.dtype(dt).itemsize * k; stride = bv.get('byteStride') or sz
        raw = np.frombuffer(B, 'u1', (a['count'] - 1) * stride + sz, bv.get('byteOffset', 0) + a.get('byteOffset', 0))
        x = np.lib.stride_tricks.as_strided(raw, (a['count'], sz), (stride, 1)).copy().view(dt).astype(float)
        return x / np.iinfo(np.dtype(dt)).max if a.get('normalized') else x
    for nd in j['nodes']:
        if 'mesh' not in nd or '_COL' in nd.get('name', ''): continue
        assert not any(k in nd for k in ('translation', 'rotation', 'scale', 'matrix')), 'tile node carries a transform'
        for pr in j['meshes'][nd['mesh']]['primitives']:
            at = pr['attributes']; yield acc(at['POSITION']), acc(pr['indices']).reshape(-1, 3).astype(int), acc(at['COLOR_0'])[:, :3]


def blades(path):
    out = []; prof = []; grid = np.linspace(0.0, 1.5, 151); ratio = bend_ratio(grid)
    for V, F, C in load(path):
        _, first, inv = np.unique(np.round(V / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        f = inv.ravel()[F]; P = V[first]; col = C[first]; N = len(P)
        g = coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (N, N)); nc, lab = connected_components(g, False)
        order = np.argsort(lab, kind='stable'); cut = np.searchsorted(lab[order], np.arange(nc + 1))
        for c in range(nc):
            ix = order[cut[c]:cut[c + 1]]; q = P[ix]; i0 = q[:, 1].argmin(); root = q[i0]
            d = np.linalg.norm(q - root, axis=1)
            if d.max() < MIN_BLADE: continue
            tip = q[d.argmax()] - root; hd = np.array([tip[0], tip[2]]); hd = hd / max(np.linalg.norm(hd), 1e-6)
            k = 9; b = np.minimum((d / d.max() * k).astype(int), k - 1); have = [i for i in range(k) if (b == i).any()]
            cl = np.array([root - root] + [q[b == i].mean(0) - root for i in have] + [tip])
            arc = np.linalg.norm(np.diff(cl, axis=0), axis=1).sum()
            across = np.array([-hd[1], 0.0, hd[0]])
            w = np.median([np.ptp(q[b == i] @ across) for i in have[1:-1]] or [0.014])
            bend = np.interp(-tip[1] / arc, -ratio, grid)
            out.append([*root, *hd, arc, bend, float(np.clip(w, 0.006, 0.022)), *col[ix].mean(0)])
            h = d / d.max(); prof.append([col[ix][np.argsort(np.abs(h - x))[:6]].mean(0) for x in (0.0, 0.5, 1.0)])
    return np.array(out), np.array(prof)


if __name__ == '__main__':
    A = {}
    for p in sys.argv[2:]:
        a, prof = blades(p); nm = re.sub(r'_g\d+$', '', p.rsplit('/', 1)[-1][:-4]); A[nm] = a
        if len(a) == 0: print(nm, 'has no blades'); continue
        print(nm, len(a), 'length %.2f bend %.0f deg width %.1f mm' % (np.median(a[:, 5]), np.degrees(np.median(a[:, 6])), 1e3 * np.median(a[:, 7])), 'colour', np.median(a[:, 8:], 0).round(3), 'root/mid/tip', np.median(prof, 0).round(3).tolist())
    # the lagoon's base tiles (LG_*_L0) are the same meadow before the key frame grew it (longer, wider, more bent, repainted): the growth
    # is read off the tiles that exist both ways, and given to every base tile, so the whole lagoon is one meadow
    pairs = [(A[n], A['kf_' + n[:-3]]) for n in A if n.startswith('LG_') and n.endswith('_L0') and len(A.get('kf_' + n[:-3], [])) > 20]
    if pairs:
        gain = np.median([np.median(k[:, 5:], 0) / np.median(b[:, 5:], 0) for b, k in pairs], 0); print('growth: length, bend, width, r, g, b', gain.round(2), 'from', len(pairs), 'tiles')
        for n in A:
            if n.startswith('LG_') and len(A[n]): A[n][:, 5:] *= gain; A[n][:, 6] = np.minimum(A[n][:, 6], 1.15)
    T = {n: [[round(float(x), 3 if i < 7 else 4) for i, x in enumerate(r)] for r in a] for n, a in A.items()}
    json.dump({'version': '0.1.0', 'tiles': T}, open(sys.argv[1], 'w'), separators=(',', ':'))

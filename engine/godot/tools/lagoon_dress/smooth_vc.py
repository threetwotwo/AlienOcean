# smooth_vc.py in.glb out.glb iters : Laplacian-smooth the first mesh's COLOR_0 in place (byte-identical otherwise)
import json, struct, sys, numpy as np, scipy.sparse as sp
src, dst, it = sys.argv[1], sys.argv[2], int(sys.argv[3])
b = bytearray(open(src, 'rb').read()); jl = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + jl]); B0 = 20 + jl + 8
pr = J['meshes'][0]['primitives'][0]
def view(k):
    a = J['accessors'][k]; v = J['bufferViews'][a['bufferView']]; o = B0 + v.get('byteOffset', 0) + a.get('byteOffset', 0)
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    assert v.get('byteStride', 0) in (0, n * np.dtype(dt).itemsize)
    return o, np.frombuffer(bytes(b[o:o + a['count'] * n * np.dtype(dt).itemsize]), dt).reshape(-1, n).copy(), a
_, F, _ = view(pr['indices']); F = F.reshape(-1, 3)
o, C, a = view(pr['attributes']['COLOR_0'])
_, P, _ = view(pr['attributes']['POSITION'])
n = len(C); e = np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]
# vertices split at UV seams share positions: join them by position so the smoothing crosses seams
key = np.unique(np.round(P / 1e-5).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
m = key.max() + 1; E = key[e]
A = sp.coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(m, m)).tocsr(); A.data[:] = 1
d = np.asarray(A.sum(1)).ravel()
dt = C.dtype; c = C.astype(np.float64) / (65535.0 if dt == np.uint16 else 255.0 if dt == np.uint8 else 1.0)
g = np.zeros((m, c.shape[1])); cnt = np.bincount(key, minlength=m); np.add.at(g, key, c); g /= cnt[:, None]
for _ in range(it): g = 0.5 * g + 0.5 * (A @ g) / np.maximum(d, 1)[:, None]
out = g[key]; out[:, 3:] = c[:, 3:]
out = (np.clip(out, 0, 1) * (65535.0 if dt == np.uint16 else 255.0 if dt == np.uint8 else 1.0)).astype(dt) if dt != np.float32 else out.astype(np.float32)
b[o:o + out.nbytes] = out.tobytes(); open(dst, 'wb').write(b)
print('smoothed', n, 'verts', m, 'positions', it, 'iters')

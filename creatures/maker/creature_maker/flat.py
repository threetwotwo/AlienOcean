"""A built fish's coat from the side with no light on it, in seconds: python -m creature_maker.flat FISH_NEAR.glb OUT.jpg [WIDTH]. Colour maps only, skin, fins and eyes where they stand: a mark that stops
in a line, a stepped fin edge, a band over the wrong fin show here an hour before a picture in the garden does (27 Dec, trevally and clownfish). No look: colours are the paint, not what the light makes of it."""
import io
import json
import struct
import sys

import numpy as np
from PIL import Image

KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
CHUNK = 1500000      # NUM: samples laid at a time (all of them at once took 6 GB on a 5,400 pixel picture)
DENSE = 3            # NUM: samples a pixel
SOLID = 20           # NUM: a point of a fin thinner than this alpha (of 255) is not drawn


def read(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; return json.loads(b[20:20 + n]), b[28 + n:]


def column(J, B, i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); c, d = WIDE[a['type']], KIND[a['componentType']]; s, w = v.get('byteStride', 0), c * np.dtype(d).itemsize
    if s and s != w: return np.frombuffer(B, np.uint8, a['count'] * s, o).reshape(-1, s)[:, :w].copy().view(d).reshape(-1, c)
    return np.frombuffer(B, d, a['count'] * c, o).reshape(-1, c)


def pieces(J, B):
    """every part that has a colour map: (points, uv, faces, picture)"""
    for m in J['meshes']:
        for p in m['primitives']:
            t = J['materials'][p['material']].get('pbrMetallicRoughness', {}).get('baseColorTexture') if 'material' in p else None
            if t is None: continue
            v = J['bufferViews'][J['images'][J['textures'][t['index']]['source']]['bufferView']]; o = v.get('byteOffset', 0)
            yield column(J, B, p['attributes']['POSITION']), column(J, B, p['attributes']['TEXCOORD_0']), column(J, B, p['indices']).reshape(-1, 3).astype(int), np.asarray(Image.open(io.BytesIO(B[o:o + v['byteLength']])).convert('RGBA'))


def side(path, width=1800, ground=190):
    """-> the picture (rows, columns, 3), the fish's nose to the left"""
    parts = list(pieces(*read(path))); P = np.concatenate([q[0] for q in parts]); lo, hi = P.min(0), P.max(0); k = width / (hi[0] - lo[0]); high = int((hi[1] - lo[1]) * k) + 2
    Z = np.full((high, width + 2), -1e9); O = np.full((high, width + 2, 3), ground, np.uint8); r = np.random.default_rng(0)
    for p, uv, f, im in parts:
        A = np.stack([(p[:, 0] - lo[0]) * k, (hi[1] - p[:, 1]) * k, p[:, 2]], -1)[f]; T = uv[f]; e, g = A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]; h, w = im.shape[:2]
        n = np.maximum(1, np.ceil(DENSE * 0.5 * np.abs(e[:, 0] * g[:, 1] - e[:, 1] * g[:, 0]))).astype(int); cut = np.r_[0, np.flatnonzero(np.diff(np.cumsum(n) // CHUNK)) + 1, len(f)]
        for a, b in zip(cut[:-1], cut[1:]):
            i = np.repeat(np.arange(a, b), n[a:b]); u = r.random((len(i), 2)); s = np.sqrt(u[:, 0]); W = np.stack([1 - s, s * (1 - u[:, 1]), s * u[:, 1]], -1)[..., None]; q, t = (A[i] * W).sum(1), (T[i] * W).sum(1)
            c = im[np.clip((t[:, 1] * h).astype(int), 0, h - 1), np.clip((t[:, 0] * w).astype(int), 0, w - 1)]; o = np.argsort(q[:, 2]); o = o[c[o, 3] > SOLID]; x, y, z = q[o, 0].astype(int), q[o, 1].astype(int), q[o, 2]
            top = z > Z[y, x]; Z[y[top], x[top]] = z[top]; O[y[top], x[top]] = c[o][top, :3]
    return O


if __name__ == '__main__': Image.fromarray(side(sys.argv[1], int(sys.argv[3]) if len(sys.argv) > 3 else 1800)).save(sys.argv[2], quality=92)

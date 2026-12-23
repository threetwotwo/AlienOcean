#!/usr/bin/env python3
"""Cuts the drawn sand of a floor pack into smaller pieces (60 fps thread, 23 Dec 2026), so that the engine can leave out what the picture
does not hold and draw the far ones coarser. A 25 m tile is one mesh: the one under the swimmer is near everywhere, so all of it was drawn at full detail.

A piece takes the triangles whose middle lies in its PIECE_M square; no vertex moves and no triangle changes, so the pieces meet exactly.
Godot's own levels of detail (GlbLoader) keep every open edge of a mesh as it is, so they still meet when two neighbours are drawn at different levels
(tests/test_sand_pieces.gd).

  python3 tools/floor/split_sand.py <pack folder> <out folder>     every sand_*.glb of the pack; game_floor.py calls split() for new packs
"""
import glob, json, os, struct, sys
import numpy as np

PIECE_M = 8.4      # a third of a 25.2 m tile. Tried 23 Dec on the lagoon: 12.6 m draws 1.5 times the triangles, 6.3 m more triangles and draws than 8.4 (each open edge stays whole)
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def read(path):
    """-> name, triangles (n, 3), {attribute: (array, accessor)} of a one-mesh GLB"""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); raw = b[28 + n:]
    p = j['meshes'][0]['primitives']
    assert len(j['meshes']) == 1 and len(p) == 1, path + ': one mesh with one surface expected'

    def arr(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; w = WIDE[a['type']]
        assert 'byteStride' not in v, path + ': interleaved'
        return np.frombuffer(raw, TYPES[a['componentType']], a['count'] * w, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, w), a
    return j['meshes'][0]['name'], arr(p[0]['indices'])[0].reshape(-1, 3).astype(np.int64), {k: arr(i) for k, i in p[0]['attributes'].items()}


def split(path, out, piece=PIECE_M):
    """path cut into pieces, written to out as one GLB with a mesh for each; -> their number"""
    name, F, at = read(path); P = at['POSITION'][0]
    c = np.floor(P[F][:, :, [0, 2]].mean(1) / piece + 1e-6).astype(int); keys, owner = np.unique(c, axis=0, return_inverse=True); owner = owner.reshape(-1)
    j = {'asset': {'version': '2.0', 'generator': 'tools/floor/split_sand.py'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(keys)))}],
         'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': []}
    blob = bytearray()

    def put(a, like, kind, box=False):
        while len(blob) % 4: blob.append(0)
        j['bufferViews'].append({'buffer': 0, 'byteOffset': len(blob), 'byteLength': a.nbytes})
        d = {'bufferView': len(j['bufferViews']) - 1, 'componentType': like, 'count': len(a), 'type': kind}
        if box: d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        blob.extend(a.tobytes()); j['accessors'].append(d); return len(j['accessors']) - 1
    for k in range(len(keys)):
        used, idx = np.unique(F[owner == k], return_inverse=True); nm = '%s_p%d' % (name, k); attrs = {}
        for a, (v, acc) in at.items():
            attrs[a] = put(v[used], acc['componentType'], acc['type'], a == 'POSITION')
            if acc.get('normalized'): j['accessors'][-1]['normalized'] = True
        i = put(idx.reshape(-1, 1).astype(np.uint32), 5125, 'SCALAR')
        j['meshes'].append({'name': nm, 'primitives': [{'attributes': attrs, 'indices': i, 'mode': 4}]}); j['nodes'].append({'name': nm, 'mesh': k})
    while len(blob) % 4: blob.append(0)
    j['buffers'] = [{'byteLength': len(blob)}]; t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
    with open(out, 'wb') as f:
        f.write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(t) + len(blob), len(t), 0x4E4F534A) + t + struct.pack('<II', len(blob), 0x004E4942) + blob)
    return len(keys)


if __name__ == '__main__':
    src, dst = sys.argv[1:3]; os.makedirs(dst, exist_ok=True)
    for p in sorted(glob.glob(os.path.join(src, 'sand_*.glb'))):
        print(os.path.basename(p), split(p, os.path.join(dst, os.path.basename(p))), 'pieces')

"""The picture of a built fish's coat without light (creature_maker/flat.py)."""
import io
import json
import struct

import numpy as np
from PIL import Image

from creature_maker import flat


def glb(path, parts):
    """parts: (points, uv, faces, picture)"""
    B, views, accs, imgs, prims = b'', [], [], [], []
    def put(a): nonlocal B; views.append(dict(buffer=0, byteOffset=len(B), byteLength=len(a))); B += a + b'\0' * (-len(a) % 4); return len(views) - 1
    def acc(a, kind, typ): accs.append(dict(bufferView=put(a.tobytes()), componentType=kind, count=len(a), type=typ)); return len(accs) - 1
    for i, (P, U, F, im) in enumerate(parts):
        s = io.BytesIO(); Image.fromarray(im).save(s, 'PNG'); imgs.append(dict(bufferView=put(s.getvalue())))
        prims.append(dict(material=i, attributes=dict(POSITION=acc(np.array(P, np.float32), 5126, 'VEC3'), TEXCOORD_0=acc(np.array(U, np.float32), 5126, 'VEC2')), indices=acc(np.array(F, np.uint16).reshape(-1, 1), 5123, 'SCALAR')))
    J = dict(meshes=[dict(primitives=prims)], accessors=accs, bufferViews=views, images=imgs, textures=[dict(source=i) for i in range(len(parts))], materials=[dict(pbrMetallicRoughness=dict(baseColorTexture=dict(index=i))) for i in range(len(parts))])
    j = json.dumps(J).encode(); j += b' ' * (-len(j) % 4); open(path, 'wb').write(b'glTF' + struct.pack('<II', 2, 28 + len(j) + len(B)) + struct.pack('<I', len(j)) + b'JSON' + j + struct.pack('<I', len(B)) + b'BIN\0' + B)


def test_the_near_side_covers_the_far_one_and_a_clear_web_shows_what_is_behind_it(tmp_path):
    quad = lambda x0, x1, z: [[x0, 0, z], [x1, 0, z], [x1, 1, z], [x0, 1, z]]; uv = [[0, 1], [1, 1], [1, 0], [0, 0]]; f = [0, 1, 2, 0, 2, 3]; one = lambda *c: np.full((8, 8, 4), c, np.uint8)
    glb(tmp_path / 'a.glb', [(quad(0, 2, 0.0), uv, f, one(200, 0, 0, 255)), (quad(0, 1, 0.1), uv, f, one(0, 0, 200, 255)), (quad(1, 2, 0.1), uv, f, one(0, 200, 0, 5))])
    O = flat.side(tmp_path / 'a.glb', 80); mid = O[5:-5]; assert np.median(mid[:, 5:35], (0, 1)).tolist() == [0, 0, 200] and np.median(mid[:, 45:75], (0, 1)).tolist() == [200, 0, 0]

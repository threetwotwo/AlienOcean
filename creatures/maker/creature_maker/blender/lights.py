"""The light directions a mesh is packed with: which way each of its points faces, as the shader reads it. A mesh's own faces tell that well wherever they are of a size; where the maker gives a direction of its own (cage/near.py `lit`), the file carries it."""
import numpy as np


def given(me, normals, at, faces=None):
    """the directions given at the points `at` (normals: one a mesh point, in the mesh's own axes) laid on the corners there; every other corner keeps the direction its faces give it. faces: only at these faces' corners (the lining that
    shares a rim's points looks another way). Left to the faces, the soft edge of a gill cover, a hair of skin turned back under itself, took the light of its underside: a dark chip on the clownfish's white bar and a dull rim
    along every shut gill (29 Dec). -> by how many degrees the mesh still misses them, at worst"""
    at = {int(v) for v in at}; own = {}
    for p in me.polygons:
        if faces is None or faces(p): own.update({int(li): int(v) for li, v in zip(p.loop_indices, p.vertices) if int(v) in at})
    if not own: return 0.0
    li = np.fromiter(own.keys(), int); want = np.array([normals[v] for v in own.values()], float); want /= np.maximum(np.linalg.norm(want, axis=1, keepdims=True), 1e-12)
    def now(): N = np.empty(3 * len(me.loops), np.float32); me.corner_normals.foreach_get('vector', N); return N.reshape(-1, 3)
    N = now(); N[li] = want; me.normals_split_custom_set([tuple(float(x) for x in q) for q in N])
    return round(float(np.degrees(np.arccos(np.clip((now()[li] * want).sum(1), -1, 1)).max())), 1)

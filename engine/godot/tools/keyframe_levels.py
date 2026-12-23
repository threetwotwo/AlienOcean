#!/usr/bin/env python3
"""Far levels for the pieces of a key frame pack (0.1.0, key frame lead, 22 Dec 2026).
The picture's pieces carry film triangles (the garden: 652 M over all places). Each piece over 6,000 triangles gets four coarser versions beside it,
<piece>_l1 .. _l4, a quarter of the triangles each step; tools/keyframe_stage.gd takes for every place the coarsest one that still has a triangle for
about every 11 pixels of the square it covers. Stand-ins for the side by side only: the game's own corals bring their own levels.
Usage: python3 keyframe_levels.py <pack dir>      needs numpy, meshoptimizer"""
import ctypes, json, os, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import meshoptimizer as mo

# the Python package forgets to say what this call takes, so sizes and the error reach the library broken
P, Z, F = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_float
CALL = mo.simplifier.lib.meshopt_simplifyWithAttributes
CALL.argtypes = [P, P, Z, P, Z, Z, P, Z, P, Z, P, Z, F, ctypes.c_uint, P]
CALL.restype = Z

SMALLEST = 6000
TYPES = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def array(doc, blob, i):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    assert "byteStride" not in v, "packed buffers only"
    w = WIDTH[a["type"]]
    return np.frombuffer(blob, TYPES[a["componentType"]], a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)


def write(path, doc, attrs, idx):
    """one mesh, one surface; the node (its place in the file) is kept from doc"""
    doc = json.loads(json.dumps(doc))
    old = doc["accessors"]
    prim = doc["meshes"][0]["primitives"][0]
    acc, views, blob = [], [], b""
    for name, a in list(attrs.items()) + [("", idx.reshape(-1, 1))]:
        src = old[prim["attributes"][name] if name else prim["indices"]]
        e = {"bufferView": len(views), "componentType": src["componentType"], "count": len(a), "type": src["type"]}
        if src.get("normalized"):
            e["normalized"] = True
        if name == "POSITION":
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        raw = a.tobytes()
        views.append({"buffer": 0, "byteLength": len(raw), "byteOffset": len(blob), "target": 34962 if name else 34963})
        blob += raw + b"\0" * (-len(raw) % 4)
        acc.append(e)
    prim["attributes"] = {n: i for i, n in enumerate(attrs)}
    prim["indices"] = len(attrs)
    doc.update(accessors=acc, bufferViews=views, buffers=[{"byteLength": len(blob)}])
    j = json.dumps(doc, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def area(pos, idx):
    q = pos[idx.reshape(-1, 3)]
    return np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1)


def solid(pos, idx):
    """without the triangles that have shrunk to nothing"""
    return idx.reshape(-1, 3)[area(pos, idx) > 1e-12].ravel()


def outward(pos, nrm, idx):
    """joining what lies close turns some triangles over: each faces the way its corners' normals do again"""
    t = idx.reshape(-1, 3)
    q = pos[t]
    back = np.einsum("ij,ij->i", np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), nrm[t].sum(1)) < 0
    t[back] = t[back][:, ::-1]
    return t.ravel()


def coarser(idx, pos, extra, target, full):
    """about target indices of the same form, or idx itself when nothing coarser still holds it (full = the piece's own surface, m2)"""
    out = np.empty(len(idx), np.uint32)
    n = mo.simplify_with_attributes(out, idx, pos, extra, np.array([.3] * 3 + [.6] * 3, np.float32), target_index_count=target, target_error=1.0)
    got = solid(pos, out[:n].copy())
    if len(got) <= target * 1.5 and area(pos, got).sum() > .85 * full:
        return got
    # hundreds of single polyps: the careful way wipes them out one by one; join what lies close instead
    n = mo.simplify_sloppy(out, idx, pos, target_index_count=target, target_error=1.0)
    got = solid(pos, out[:n].copy())
    return outward(pos, extra[:, :3], got) if len(got) and area(pos, got).sum() > .6 * full else idx


def levels(path):
    doc, blob = read(path)
    p = doc["meshes"][0]["primitives"]
    if len(p) != 1 or len(doc["meshes"]) != 1:
        return os.path.basename(path), "more than one surface, left alone"
    at = {k: array(doc, blob, i) for k, i in p[0]["attributes"].items() if k in ("POSITION", "NORMAL", "COLOR_0")}
    idx = array(doc, blob, p[0]["indices"]).astype(np.uint32).ravel()
    pos = np.ascontiguousarray(at["POSITION"], np.float32)
    col = at.get("COLOR_0")
    c = np.zeros((len(pos), 3), np.float32) if col is None else col[:, :3].astype(np.float32) / (65535 if col.dtype == np.uint16 else 1)
    extra = np.ascontiguousarray(np.hstack([at["NORMAL"], c]), np.float32)
    got, cur, full = [], solid(pos, idx), area(pos, idx).sum()
    for k in range(1, 5):
        cur = coarser(cur, pos, extra, max(len(idx) // 4 ** k // 3, 40) * 3, full)
        used, inv = np.unique(cur, return_inverse=True)
        kind = TYPES[doc["accessors"][p[0]["indices"]]["componentType"]]
        write(path[:-4] + "_l%d.glb" % k, doc, {n: np.ascontiguousarray(a[used]) for n, a in at.items()}, inv.astype(kind))
        got.append(len(cur) // 3)
    return os.path.basename(path), [len(idx) // 3] + got


if __name__ == "__main__":
    pack = sys.argv[1]
    scene = json.load(open(os.path.join(pack, "scene.json")))
    todo = sorted({os.path.join(pack, p["file"]) for p in scene["pieces"] if p["group"] == "life" and p["triangles_file"] > SMALLEST})
    table = {}
    with ProcessPoolExecutor() as ex:
        for name, got in ex.map(levels, todo):
            print(name, got)
            if isinstance(got, list):
                table[name[:-4]] = got
    json.dump(table, open(os.path.join(pack, "levels.json"), "w"))

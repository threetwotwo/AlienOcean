#!/usr/bin/env python3
"""near_level.py 0.1.0 (garden picture thread, 27 Dec 2026): one finer level in front of a coral's own levels, for a coral that stands larger or nearer than it was made for.
Gary, zoomed in on the phone: "Lots of artifacts going on". A round coral with 12,000 triangles made 1.5 times as large shows sides of 4 cm from 1.2 m: its arms end in hexagons (tools/blockout/coarse_seen.py finds them).
Each triangle becomes four. A new corner lies on the curve that the two corners' own normals describe (curved PN triangles, Vlachos 2001), not on the flat side, so a round arm becomes round and
an edge that was sharp stays sharp; paint and picture coordinates lie half way. Nothing is made up: no new bump, no other outline than the piece's normals ask for.
It goes into a file of its own beside the piece, <piece>_fine.glb, without the blocks she bumps into. ScenePlace shows it as level -1 to whoever is near enough; a piece without such a file is drawn as before.
Not for thin sheets (plates, shelves): their torn edges come from the thinning of the sheet, and that has to be grown again.
usage: near_level.py <dir with the pieces> <out dir> <piece without .glb> [more pieces]"""
import json, os, struct, sys
import numpy as np
TYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def split(F, n):      # every side once -> its new corner; four triangles for one
    E = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), axis=1); U, i = np.unique(E, axis=0, return_inverse=True); a, b, c = (i.reshape(3, -1) + n); x, y, z = F.T
    return U, np.concatenate([np.stack(t, 1) for t in ((x, a, c), (a, y, b), (c, b, z), (a, b, c))])


def finer(at, F):
    P, N = at["POSITION"].astype(float), at["NORMAL"].astype(float); U, G = split(F, len(P)); p, q, m, n = P[U[:, 0]], P[U[:, 1]], N[U[:, 0]], N[U[:, 1]]; d = q - p
    mid = (p + q) / 2 + (-(d * m).sum(1)[:, None] * m + (d * n).sum(1)[:, None] * n) / 8
    s = m + n; k = 2 * (d * s).sum(1) / np.maximum((d * d).sum(1), 1e-12); v = s - k[:, None] * d; bad = np.linalg.norm(v, axis=1) < 1e-6; v[bad] = m[bad]; v /= np.linalg.norm(v, axis=1)[:, None]      # the normal of that curve half way
    out = {}
    for k_, A in at.items():
        new = mid if k_ == "POSITION" else v if k_ == "NORMAL" else (A[U[:, 0]].astype(float) + A[U[:, 1]]) / 2
        if k_ == "TANGENT": new[:, 3] = A[U[:, 0], 3]
        out[k_] = np.concatenate([A, np.round(new).astype(A.dtype) if A.dtype.kind == "u" else new.astype(A.dtype)])
    return out, G


def near(path, out):
    b = open(path, "rb").read(); n = struct.unpack_from("<I", b, 12)[0]; j = json.loads(b[20:20 + n]); body = b[28 + n:]; views, data = [], []
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = np.dtype(TYPES[a["componentType"]]); w = WIDE[a["type"]]; at = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0) or w * t.itemsize
        return np.ndarray((a["count"], w), t, body, at, (st, t.itemsize)).copy()
    def put(i, A):
        a = j["accessors"][i]; raw = A.tobytes(); data.append(raw + bytes(-len(raw) % 4)); views.append(dict(buffer=0, byteOffset=sum(map(len, data[:-1])), byteLength=len(raw), target=j["bufferViews"][a["bufferView"]].get("target", 34962)))
        a.update(bufferView=len(views) - 1, byteOffset=0, count=len(A)); a.pop("byteOffset")
        if "min" in a: a["min"] = A.min(0).tolist(); a["max"] = A.max(0).tolist()
    tris = [0, 0]; todo = []; me = [x for x in j["nodes"] if "mesh" in x and "_COL_" not in x.get("name", "")]
    if len(me) != 1 or j.get("images"): raise SystemExit("%s: not one plain shape, not made" % path)
    m = j["meshes"][me[0]["mesh"]]; old = j["accessors"]; new = []
    for q in m["primitives"]:
        at = {k: get(i) for k, i in q["attributes"].items()}; F = get(q["indices"]).reshape(-1, 3).astype(int); tris[0] += len(F); at, F = finer(at, F); tris[1] += len(F)
        for k, i in list(q["attributes"].items()): todo.append((len(new), at[k])); new.append(dict(old[i])); q["attributes"][k] = len(new) - 1
        todo.append((len(new), F.reshape(-1, 1).astype("<u4"))); new.append(dict(old[q["indices"]], componentType=5125)); q["indices"] = len(new) - 1
    j["accessors"] = new; keep = {k: v for k, v in me[0].items() if k not in ("children", "mesh")}; j["nodes"] = [dict(keep, mesh=0)]; j["meshes"] = [m]; j["scenes"] = [dict(nodes=[0])]; j["scene"] = 0
    for i, A in todo: put(i, A)
    raw = b"".join(data); j["bufferViews"] = views; j["buffers"] = [dict(byteLength=len(raw))]; h = json.dumps(j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4)
    open(out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(h) + len(raw)) + struct.pack("<I4s", len(h), b"JSON") + h + struct.pack("<I4s", len(raw), b"BIN\0") + raw); return tris


if __name__ == "__main__":
    for name in sys.argv[3:]: print("%s: %d -> %d triangles close by" % (name, *near(os.path.join(sys.argv[1], name + ".glb"), os.path.join(sys.argv[2], name + "_fine.glb"))))

"""A body file (.glb) read, changed and written again: every attribute of every mesh, without the parts nobody touches"""
import json, os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from glb import G, C as TYPE, N as WIDE

class Body:
    def __init__(s, path):
        s.g = G(path); s.j = s.g.j; s.names = [s.j["nodes"][q]["name"] for q in s.j["skins"][0]["joints"]]; s.data = {i: s.raw(i) for i in range(len(s.j["accessors"]))}
    def raw(s, i):
        a = s.j["accessors"][i]; v = s.j["bufferViews"][a["bufferView"]]; d = np.dtype(TYPE[a["componentType"]]); k = WIDE[a["type"]]
        return np.ndarray((a["count"], k), d, s.g.b, v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", 0) or d.itemsize * k, d.itemsize)).copy()
    def prim(s, name): nd = next(q for q in s.j["nodes"] if q.get("name") == name); return s.j["meshes"][nd["mesh"]]["primitives"][0]
    def get(s, pr, k): return s.data[pr["attributes"][k]]
    def put(s, pr, k, v):
        i = pr["attributes"][k]; s.data[i] = v; a = s.j["accessors"][i]; a["count"] = len(v)
        if k == "POSITION": a["min"], a["max"] = v.min(0).tolist(), v.max(0).tolist()
    def tris(s, pr): return s.data[pr["indices"]].reshape(-1, 3).astype(int)
    def joints(s, more):      # more bones, without a pose of their own: the game puts them where they belong (girl_bind.json)
        k = s.j["skins"][0]; n = len(s.j["nodes"]); s.j["nodes"] += [dict(name=b) for b in more]; k["joints"] += list(range(n, n + len(more))); next(q for q in s.j["nodes"] if q.get("name") == "girl_rig")["children"] += list(range(n, n + len(more))); s.names += more
        i = k["inverseBindMatrices"]; s.data[i] = np.concatenate([s.data[i], np.zeros((len(more), 16), s.data[i].dtype)]); s.j["accessors"][i]["count"] = len(s.data[i])
    def write(s, path):
        assert "images" not in s.j; buf = b""; views = []; use = {i: s.j["bufferViews"][a["bufferView"]].get("target") for i, a in enumerate(s.j["accessors"])}
        for i, a in enumerate(s.j["accessors"]):
            b = s.data[i].tobytes(); assert s.data[i].dtype.itemsize * s.data[i].shape[1] % 4 == 0 or use[i] != 34962; buf += b"\0" * (-len(buf) % 4); v = dict(buffer=0, byteOffset=len(buf), byteLength=len(b))
            if use[i]: v["target"] = use[i]
            views.append(v); a["bufferView"] = i; a.pop("byteOffset", None); buf += b
        s.j["bufferViews"] = views; buf += b"\0" * (-len(buf) % 4); s.j["buffers"] = [dict(byteLength=len(buf))]; q = json.dumps(s.j, separators=(",", ":")).encode(); q += b" " * (-len(q) % 4)
        open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(q) + len(buf)) + struct.pack("<I4s", len(q), b"JSON") + q + struct.pack("<I4s", len(buf), b"BIN\0") + buf)

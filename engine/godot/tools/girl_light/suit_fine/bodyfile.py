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

def pieces(P, I):      # welded points, and what hangs together
    key = np.unique((P * 2e5).round().astype(int), axis=0, return_inverse=True)[1].ravel(); par = np.arange(key.max() + 1)
    while True:
        lo = np.minimum.reduce([par[key[I[:, k]]] for k in range(3)]); q = par.copy()
        for k in range(3): np.minimum.at(q, key[I[:, k]], lo)
        q = q[q]
        if (q == par).all(): return key, par[key]
        par = q
def split(b, pr, pick, most=.004):      # every edge of the picked triangles gets a point on the round line through its two ends; the neighbours are cut to fit, so nothing opens
    P, N, I = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float), b.tris(pr); key, c = pieces(P, I); t = pick(P, c)[I].all(1); nk = key.max() + 1; edge = lambda x, y: np.minimum(key[x], key[y]) * nk + np.maximum(key[x], key[y])
    cut = np.unique(np.concatenate([edge(I[t][:, k], I[t][:, (k + 1) % 3]) for k in range(3)])); hit = np.stack([np.isin(edge(I[:, k], I[:, (k + 1) % 3]), cut) for k in range(3)], 1); T = np.nonzero(hit.any(1))[0]; E = np.concatenate([np.c_[I[T][:, k], I[T][:, (k + 1) % 3]][hit[T][:, k]] for k in range(3)])
    ku, inv = np.unique(edge(E[:, 0], E[:, 1]), return_inverse=True); A, B, na, nb_ = P[E[:, 0]], P[E[:, 1]], N[E[:, 0]], N[E[:, 1]]; m = (A + B) / 2; mv = ((m - na * ((m - A) * na).sum(1)[:, None]) + (m - nb_ * ((m - B) * nb_).sum(1)[:, None])) / 2 - m; fit = (na * nb_).sum(1) > .35
    s = np.zeros((len(ku), 3)); k = np.zeros(len(ku)); np.add.at(s, inv, mv * fit[:, None]); np.add.at(k, inv, fit * 1.); s = s / np.maximum(k, 1)[:, None] * 1.05; s *= np.minimum(1, most / np.maximum(np.linalg.norm(s, axis=1), 1e-9))[:, None]
    eu, ei = np.unique(np.sort(E, 1), axis=0, return_index=True); base = len(P); num = {tuple(q): base + i for i, q in enumerate(eu.tolist())}
    for q in pr["attributes"]:
        D = b.get(pr, q); x, y = D[eu[:, 0]], D[eu[:, 1]]
        if q == "POSITION": v = (P[eu[:, 0]] + P[eu[:, 1]]) / 2 + s[inv[ei]]
        elif q in ("NORMAL", "TANGENT"): v = x[:, :3].astype(float) + y[:, :3]; v = np.c_[v / np.maximum(np.linalg.norm(v, axis=1), 1e-9)[:, None], x[:, 3:]]
        elif q in ("JOINTS_0", "WEIGHTS_0"): v = x
        else: v = (x.astype(float) + y) / 2 + (0 if D.dtype.kind == "f" else .5)
        b.put(pr, q, np.concatenate([D, v.astype(D.dtype)]))
    J, Wt = b.get(pr, "JOINTS_0"), b.get(pr, "WEIGHTS_0"); full = 1. if Wt.dtype.kind == "f" else np.iinfo(Wt.dtype).max
    for r, (x, y) in enumerate(eu.tolist()):      # the new point hangs on both ends' joints, the four strongest
        d = {}
        for v in (x, y):
            for a, w in zip(J[v].tolist(), Wt[v].tolist()): d[a] = d.get(a, 0) + w / 2
        o = sorted(d.items(), key=lambda q: -q[1])[:4]; o += [(0, 0.)] * (4 - len(o)); w = [q[1] / sum(q[1] for q in o) * full for q in o]
        if Wt.dtype.kind != "f": w = [int(round(q)) for q in w]; w[0] += int(full) - sum(w)
        J[base + r] = [q[0] for q in o]; Wt[base + r] = w
    F = []; at_ = lambda x, y: num[(x, y) if x < y else (y, x)]
    for q in T.tolist():
        v, h = I[q].tolist(), hit[q].tolist()
        if sum(h) == 3: x, y, z = at_(v[0], v[1]), at_(v[1], v[2]), at_(v[2], v[0]); F += [[v[0], x, z], [x, v[1], y], [z, y, v[2]], [x, y, z]]; continue
        k = h.index(True) if sum(h) == 1 else (h.index(False) + 1) % 3; v = v[k:] + v[:k]; x = at_(v[0], v[1])
        if sum(h) == 1: F += [[v[0], x, v[2]], [x, v[1], v[2]]]
        else: y = at_(v[1], v[2]); F += [[v[0], x, y], [x, v[1], y], [v[0], y, v[2]]]
    rest = np.ones(len(I), bool); rest[T] = False; I = np.concatenate([I[rest], np.array(F)]); big = base + len(eu) > 65535; b.data[pr["indices"]] = I.reshape(-1, 1).astype(np.uint32 if big else np.uint16); a = b.j["accessors"][pr["indices"]]; a["count"] = I.size; a["componentType"] = 5125 if big else 5123

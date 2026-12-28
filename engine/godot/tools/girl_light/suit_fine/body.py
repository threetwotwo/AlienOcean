"""What the body itself takes over, so that the outline moves and light finds real form: evened normals on suit and jacket, round soles that lie close to the boot, the big folds, sunk seams, knee pads and gaiter rolls.
LOD0 and LOD1 share the sheets, so both get the same normals; the far version (LOD2, 13 m on) stays as it is."""
import json, struct
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from glb import G, C as TYPE, N as WIDE
from sheet import *
import legs as L
NEAR, MID = "girl_suit_LOD0", "girl_suit_LOD1"

def even_normals():
    """few triangles left the body's own normals bent from corner to corner; the edge of the sun's shade goes by them and drew those corners on her chest. Evened over 15 mm (sleeves, narrow: 8.5 mm) from the true round form in the old relief"""
    T = tn[:, :3]; B = np.cross(n, T) * np.sign(tn[:, 3:]); o = T * r0[:, :1] + B * r0[:, 1:2] + n * r0[:, 2:]; o /= np.linalg.norm(o, axis=1)[:, None]; tree = cKDTree(p[::2]); q2, n2 = pid[::2], n[::2]; out = {}
    for lod in (NEAR, MID):
        m = glb.mesh(lod); P, N = m["POSITION"].astype(float), m["NORMAL"].astype(float); d, i = tree.query(P, k=8, workers=-1); s = (n2[i] * N[:, None]).sum(2) - d * 200; piece = q2[np.take_along_axis(i, s.argmax(1)[:, None], 1)[:, 0]]; E = N.copy()
        for pc in (SUIT, JACKET):
            k = np.nonzero(piece == pc)[0]; tx = np.nonzero(pid == pc)[0][::9]; tr = cKDTree(p[tx]); arm = g[tx][:, :2].max(1)[tr.query(P[k])[1]] > .6
            for a, near, ar in zip(k, tr.query_ball_point(P[k], .034, workers=-1), arm):
                if len(near) < 4: continue
                c = tx[np.array(near)]; w = np.exp(-((p[c] - P[a]) ** 2).sum(1) / (2 * (.0085 if ar else .015) ** 2)) * np.clip((n[c] @ N[a] - .15) / .5, 0, 1); v = (o[c] * w[:, None]).sum(0); l = np.linalg.norm(v)
                if l > 1e-3: E[a] = v / l
        out[lod] = E.astype(np.float32)
    return out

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
def is_sole(P, c): top = np.full(c.max() + 1, -9.); np.maximum.at(top, c, P[:, 1]); return (top[c] < .03) & (P[:, 1] < .03)

def hug(b, pr):      # the sole's upper rim stood off the boot like a tray: it leans in until it touches
    P = b.get(pr, "POSITION").astype(float); I = b.tris(pr); _, c = pieces(P, I); so = is_sole(P, c); boot = ~so & (P[:, 1] < .09) & (P[:, 1] > -.045) & (np.abs(P[:, 0]) > .05); tr = P[I[boot[I].all(1)]]
    leather = cKDTree(np.einsum("kv,tvc->tkc", np.random.default_rng(1).dirichlet((1, 1, 1), 12), tr).reshape(-1, 3)); v = np.nonzero(so & (P[:, 1] > -.013))[0]; to = np.c_[np.sign(P[v, 0]) * .160, P[v, 1], np.clip(P[v, 2], -.13, 0)] - P[v]; to /= np.maximum(np.linalg.norm(to, axis=1), 1e-6)[:, None]
    s = np.linspace(0, .022, 45); d = leather.query(P[v][:, None] + to[:, None] * s[None, :, None], workers=-1)[0] < .0022; mv = np.where(d.any(1), s[d.argmax(1)], 0); mv = np.array([mv[q].mean() for q in cKDTree(P[v]).query_ball_point(P[v], .016)])
    P[v] += to * (np.minimum(mv, .016) * ss(-.013, .002, P[v, 1]))[:, None]; b.put(pr, "POSITION", P.astype("<f4"))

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

def stand_out(b, pr, forms, k):      # forms: legs.leg() of each side
    P, N = b.get(pr, "POSITION").astype(float), b.get(pr, "NORMAL").astype(float); w = b.get(pr, "WEIGHTS_0").astype(float); w /= np.maximum(w.sum(1), 1e-9)[:, None]; J = b.get(pr, "JOINTS_0").astype(int); c = b.get(pr, "COLOR_0"); loose = c[:, 3] / (1. if c.dtype.kind == "f" else np.iinfo(c.dtype).max); D = np.zeros(len(P))
    for sd, (F, mid, _, rolls) in forms.items():
        s = "l" if sd < 0 else "r"; on = np.array([q in ("thigh_" + s, "calf_" + s, "foot_" + s, "pelvis") for q in b.names]); m = (P[:, 0] * sd > .012) & (P[:, 1] > .215) & (P[:, 1] < .735) & ((w * on[J]).sum(1) > .6) & (loose > .03); Q = P[m]; u = L.round_(Q, sd, mid); y = Q[:, 1]
        sink = sum(dip((y - l) * 1000, 8., 2.6) * (L.knee(u, y) > 4) for l in L.LINES); D[m] = (L.read(F if k == 1 else gaussian_filter(F, 8), u, y) + sink) * k * ss(.735, .70, y) * np.clip(loose[m] / .2, 0, 1)
        m = (P[:, 0] * sd > .05) & (P[:, 1] > .0835) & (P[:, 1] < .200) & (D == 0); D[m] = k * L.read(rolls, L.round_(P[m], sd, mid), P[m, 1])
    b.put(pr, "POSITION", (P + N * D[:, None] * 1e-3).astype("<f4"))

def build(path, out, forms, normals):
    b = Body(path)
    for lod in (NEAR, MID):
        pr = b.prim(lod); N = normals[lod].astype(float); t = b.get(pr, "TANGENT").astype(float); q = t[:, :3] - N * (t[:, :3] * N).sum(1)[:, None]; b.put(pr, "NORMAL", N.astype("<f4")); b.put(pr, "TANGENT", np.c_[q / np.maximum(np.linalg.norm(q, axis=1), 1e-6)[:, None], t[:, 3]].astype("<f4"))
    pr = b.prim(NEAR); hug(b, pr); split(b, pr, lambda P, c: is_sole(P, c) | ((P[:, 1] < .105) & (np.abs(P[:, 0]) > .05)))
    for lod, k in ((NEAR, 1.), (MID, .7)): stand_out(b, b.prim(lod), forms, k)
    b.write(out); print("suit now", len(b.get(pr, "POSITION")), "points,", len(b.tris(pr)), "triangles")

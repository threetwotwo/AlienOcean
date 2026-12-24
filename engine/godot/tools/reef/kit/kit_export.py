#!/usr/bin/env python3
"""kit_export.py 0.1.0: coral_kit.py colonies -> game pieces with their own detail levels.
Every level is the colony's OWN skin with fewer triangles (never another colony), with normals and paint read from the fine skin. Each level is measured against the fine
colony on its silhouette GAPS INCLUDED (8 views, one pixel = one screen pixel at the nearest distance that level is drawn), and a colony that fails stops the export.
usage: kit_export.py <npz dir> <out dir> <version> [name ...]     writes kf_kit_<name>_<version>.glb (near + _COL_0), _l1.glb, _l2.glb, and kit_levels.json
"""
import json, os, struct, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
CUPS = {"table": (.010, .65, 1.4), "tiers": (.010, .65, 1.4), "thicket": (.0095, .65, 1.4), "bush": (.0095, .65, 1.4), "polyps": (.0105, 1, 1.5), "fingers": (.0085, .6, 1.4), "pillar": (.0095, .4, .9), "brain": (.006, .5, 0), "valley": (.0075, .5, 0), "moon": (.009, -1, 0), "fan": (.0075, .9, 0), "tubes": (.007, .35, 0), "soft": (.006, .5, 0)}
def cups(name, new):      # polyp cups as drawn: spacing (m), relief per vertex (all of it at the growing tips, a tenth on old skin; fan, brain and moon even), how near it is full
    x, y, near = CUPS[name]; n = len(new); 
    if name == "polyps": return np.c_[np.full(n, x), 1 + y * (.45 + .55 * np.clip(new, 0, 1) ** .7)], np.tile((near, 0), (n, 1))      # soft bodies side by side instead of pits (relief + 1, look/coral_macro.gdshaderinc 0.4.0)
    rel = np.full(n, y) if near == 0 else y * (.1 + .9 * np.clip(new, 0, 1) ** .7); return np.c_[np.full(n, x), rel], (np.tile((near, 0), (n, 1)) if near else None)
LEVELS = [("", 12000, 1.0, .95), ("_l1", 4000, 5.0, .92), ("_l2", 1000, 12.0, .88)]      # suffix, triangles, nearest distance drawn (m), silhouette overlap wanted
PX = 1080 / (2 * np.tan(np.radians(25)))      # pixels per metre at 1 m, 50 deg view, 1080 lines

def shape(V, F, dist, ref=None):      # 8 masks round the colony, pixels as big as they are on screen at dist
    out = []; k = min(PX / dist, 700.0)
    for i in range(8):
        a, e = i * np.pi / 4, (.15, .6)[i % 2]; r = np.array([np.cos(a), 0, -np.sin(a)]); f = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)]); u = np.cross(f, r); P = np.stack([V @ r, -(V @ u)], 1) * k * 2 + 1.35 * k * 2 / 2 + 8 * 2
        P[:, 1] += .3 * k; n = int(1.45 * k + 16) * 2; im = Image.new("1", (n, n)); d = ImageDraw.Draw(im)
        for t in P[F]: d.polygon([tuple(q) for q in t], fill=1)
        out.append(np.asarray(im.convert("L").resize((n // 2, n // 2), Image.BOX), np.float32) / 255)
    return out
def overlap(A, B): return min(float(np.minimum(a, b).sum() / np.maximum(a, b).sum()) for a, b in zip(A, B))
def form(V, N, F2V, F2, dist, n=20000):      # does a coarse level keep the ROUNDNESS of a branch, not only its outline (fingers became square sticks at 4-6 m, 22 Dec)? 95th percentile of how far its faces lie from the fine skin, in px at dist
    a, b, c = (F2V[F2[:, i]] for i in range(3)); A = np.linalg.norm(np.cross(b - a, c - a), axis=1); rng = np.random.default_rng(3); i = rng.choice(len(F2), n, p=A / A.sum()); u, v = rng.random((2, n)); k = u + v > 1; u[k], v[k] = 1 - u[k], 1 - v[k]
    q = a[i] + u[:, None] * (b - a)[i] + v[:, None] * (c - a)[i]; j = cKDTree(V).query(q)[1]; return float(np.percentile(abs(((q - V[j]) * N[j]).sum(1)), 95) * PX / dist)
def vnorm(V, F):
    f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V); [np.add.at(N, F[:, i], f) for i in range(3)]; return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)

def glb(path, name, V, F, N, C, col=None, uv=None, uv2=None):
    B = b""; views, acc = [], []
    def put(a, t, ct, target, norm=False, mm=False):
        nonlocal B
        B += b"\0" * (-len(B) % 4); views.append({"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes, "target": target}); B += a.tobytes(); d = {"bufferView": len(views) - 1, "componentType": ct, "count": a.size // {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[t], "type": t}
        if norm: d["normalized"] = True
        if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    f4 = lambda a: a.astype("<f4"); at = {"POSITION": put(f4(V), "VEC3", 5126, 34962, mm=True), "NORMAL": put(f4(N), "VEC3", 5126, 34962), "COLOR_0": put(((np.c_[np.clip(C, 0, 1), np.ones(len(C))] if C.shape[1] == 3 else np.clip(C, 0, 1)) * 65535 + .5).astype("<u2"), "VEC4", 5123, 34962, True)}
    if uv is not None: at["TEXCOORD_0"] = put(f4(uv), "VEC2", 5126, 34962)
    if uv2 is not None: at["TEXCOORD_1"] = put(f4(uv2), "VEC2", 5126, 34962)      # the macro skin: cup spacing (m), relief (look/coral_macro.gdshaderinc)
    meshes = [{"name": name, "primitives": [{"attributes": at, "indices": put(F.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]}]; nodes = [{"mesh": 0, "name": name}]
    for k, (v, q) in enumerate(col if isinstance(col, list) else [col] if col is not None else []): meshes.append({"name": name + "_COL_%d" % k, "primitives": [{"attributes": {"POSITION": put(f4(v), "VEC3", 5126, 34962, mm=True), "NORMAL": put(f4(vnorm(v, q)), "VEC3", 5126, 34962)}, "indices": put(q.astype("<u4").ravel(), "SCALAR", 5125, 34963)}]}); nodes.append({"mesh": k + 1, "name": name + "_COL_%d" % k})
    B += b"\0" * (-len(B) % 4); j = json.dumps({"asset": {"generator": "alien ocean tools/reef/kit/kit_export.py", "version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(B)}]}).encode(); j += b" " * (-len(j) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(B), 0x004E4942) + B)

if __name__ == "__main__":
    src, out, ver = sys.argv[1:4]; os.makedirs(out, exist_ok=True); bad = 0; log = {}
    for n in sys.argv[4:] or sorted(f[:-4] for f in os.listdir(src) if f.endswith(".npz")):
        z = np.load(os.path.join(src, n + ".npz")); V, F, C, N = z["V"].astype(float), z["F"], z["C"], z["N"]; T = cKDTree(V); row = {}
        cv, cf = fast_simplification.simplify(V.astype("f4"), F, target_count=400)[:2]
        for sfx, tris, dist, want in LEVELS:
            v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=5)[:2]; i = T.query(v, k=3)[1]; nn = N[i].mean(1); nn /= np.linalg.norm(nn, axis=1)[:, None]; o = overlap(shape(V, F, dist), shape(v.astype(float), f, dist)); ok = o >= want; bad += not ok
            uv, near = cups(n.split("_")[0], z["new"][i[:, 0]]); name = "kf_kit_%s_%s%s" % (n, ver, sfx); glb(os.path.join(out, name + ".glb"), name, v, f, nn, C[i].mean(1), (cv, cf) if sfx == "" else None, uv, z["uv2"][i[:, 0]] if "uv2" in z else near); row[name] = {"tris": len(f), "from_m": dist, "silhouette": round(o, 3)}; print("%s %-26s %6d tris  silhouette %.3f (>= %.2f) from %g m" % ("PASS" if ok else "FAIL", name, len(f), o, want, dist))
        log[n] = row; json.dump(row, open(os.path.join(out, "kit_%s_%s.json" % (n, ver)), "w"), indent=1)
    sys.exit(bad > 0)

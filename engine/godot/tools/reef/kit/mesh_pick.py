"""mesh_pick.py 0.1.0 (reef thread, 24 Dec 2026): which mesh of the library build_cells.gd gives a grown row, and where its vertices land; the same sums in Python (_hash, _tilt, _place), so a row can be looked at
and measured before the cells are built."""
import os, re
import numpy as np
M = 0xffffffff
FREE = re.findall(r'"(\w+)"', re.search(r"FREE_TURN[^\n]*", open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build_cells.gd")).read()).group(0))
STRETCH = 1.6; DRAW = 2.34

def h(a, b): x = (2166136261 ^ (a & M)) & M; x = ((x ^ (b & M)) * 16777619) & M; x ^= x >> 13; x = (x * 1274126177) & M; return ((x ^ (x >> 16)) & M) / 4294967296.
def rnd(v): return int(np.floor(abs(v) + .5) * np.sign(v))

def pick(rows, lib, at=None):      # -> [(cell, number in the cell, row, mesh name, scale)]
    out = []
    for k, q in rows["cells"].items():
        for i, r in enumerate(q):
            if r[7] <= 0: continue
            i = i if at is None else at; a = np.degrees(np.arccos(np.clip(r[6] / np.linalg.norm(r[4:7]), -1, 1))); w = "%s_t%d" % (r[0], min((0, 45, 90), key=lambda t: abs(t - a))); pin = int(r[16]) if len(r) > 16 else 0
            kept = lib.get("kept", {}).get(w) if pin == 1 else None; c = kept or lib["classes"][w]; d = DRAW * r[7]; j = len(c) - 1 if pin >= 10 else min(range(len(c)), key=lambda j: abs(np.log(d / c[j]["W"]))); n = c[j]["seeds"]
            v = (pin - 10) % n if pin >= 10 else int(h(rnd(r[1] * 100), rnd(-r[2] * 100) ^ i) * n) % n; name = "%s_c%d_v%d%s" % (w, j, v, "k" if kept else ""); out.append((k, i, r, name, min(d / lib["meshes"][name]["D"], STRETCH)))
    return out

def rot(ax, a): x, y, z = np.array(ax, float) / np.linalg.norm(ax); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K

def stand(V, e, i, r, s):      # a mesh's vertices (y up, library entry e) where row r, number i of its cell, puts them at scale s
    V = np.c_[V[:, 0], -V[:, 2], V[:, 1]]; N = np.array(r[4:7], float); N /= np.linalg.norm(N); a = np.radians(e["tilt"]); R = rot([0, 0, 1], np.arctan2(N[1], N[0]) if e["tilt"] else h(i, 77) * 2 * np.pi); b = R @ [np.sin(a), 0, np.cos(a)]; ax = np.cross(b, N)
    if np.linalg.norm(ax) > 1e-5: R = rot(ax, np.arccos(np.clip(b @ N, -1, 1))) @ R
    if r[0] in FREE: R = rot(N, h(i, 91) * 2 * np.pi) @ R
    return V @ R.T * s + np.array(r[1:4])

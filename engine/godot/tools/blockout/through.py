#!/usr/bin/env python3
"""through.py 0.1.0 (garden picture thread, 28 Dec 2026): which coral stands straight through another one's plate.
Four blind judges in a row named a tall purple coral that came up through the pink table's lower plate before anything else on it. Bodies that touch at their feet are a grown reef; a stem that comes out of the upper
side of a plate is two things in one place. For every coral with plates (tiers, table, shelf, plate) the skin of each neighbour is cut with the plates' skin; what crosses more than --up metres above the neighbour's own foot counts.
usage: through.py scene.json [--up .25] [--least 12]      in engine/godot; one line a pair: the plate, the neighbour, where, how many of its edges cross, and how far it stands out above; ends with 1 if there is any"""
import argparse, json, os, struct, sys
import numpy as np
from scipy.spatial import cKDTree
PLATES = ("tiers", "table", "shelf", "plate")


def mesh(path):      # -> corners and triangles in the scene's z-up frame
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); p = j["meshes"][0]["primitives"][0]; o = 28 + n
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t, w = {5126: ("<f4", 4), 5125: ("<u4", 4), 5123: ("<u2", 2)}[a["componentType"]]; k = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        return np.ndarray((a["count"], k), t, b, o + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or w * k, w))
    P = get(p["attributes"]["POSITION"]).astype(float); return np.c_[P[:, 0], -P[:, 2], P[:, 1]], get(p["indices"]).reshape(-1, 3).astype(int)


def crossings(V, F, W, G):      # where the edges of the skin W, G go through the skin V, F
    E = np.unique(np.sort(np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]), 1), axis=0); A, B = W[E[:, 0]], W[E[:, 1]]; lo, hi = V.min(0), V.max(0); k = ((np.maximum(A, B) > lo) & (np.minimum(A, B) < hi)).all(1); A, B = A[k], B[k]
    if not len(A): return np.zeros((0, 3))
    T = V[F]; c = T.mean(1); r = np.linalg.norm(T - c[:, None], axis=2).max(1); out = []; near = cKDTree(c).query_ball_point((A + B) / 2, np.linalg.norm(B - A, axis=1) / 2 + np.percentile(r, 98)); i = np.repeat(np.arange(len(A)), [len(q) for q in near]); q = np.concatenate([np.array(q, int) for q in near]) if len(i) else np.zeros(0, int)
    if not len(q): return np.zeros((0, 3))
    d = B[i] - A[i]; e1, e2 = T[q, 1] - T[q, 0], T[q, 2] - T[q, 0]; h = np.cross(d, e2); a = (e1 * h).sum(1); a = np.where(abs(a) < 1e-14, 1e-14, a); s = A[i] - T[q, 0]; u = (s * h).sum(1) / a; g = np.cross(s, e1); v = (d * g).sum(1) / a; t = (e2 * g).sum(1) / a
    k = (u >= 0) & (v >= 0) & (u + v <= 1) & (t >= 0) & (t <= 1); return A[i[k]] + t[k, None] * d[k]


def pairs(s, up=.25, least=12, plates=PLATES):
    kept = {}; all_ = []; load = lambda f: kept.setdefault(f, mesh(f))
    for e in s["reef"]:
        if "/kf_" not in e["file"] or not e["at"]: continue
        f = e["file"].replace("res://", ""); l = f.replace(".glb", "_l1.glb"); f = l if os.path.exists(l) else f; P, F = load(f); r = np.linalg.norm(P[:, :2], axis=1).max()
        for i, m in enumerate(np.array(e["at"], float).reshape(-1, 3, 4)): all_.append((os.path.basename(e["file"])[:-4], i, m, f, r * np.linalg.norm(m[:, 0])))
    C = np.array([a[2][:2, 3] for a in all_]); R = np.array([a[4] for a in all_]); rows = []
    for k, (name, i, m, f, r) in enumerate(all_):
        if not any(w in name for w in plates): continue
        P, F = load(f); V = P @ m[:, :3].T + m[:, 3]
        for q in np.nonzero((np.hypot(*(C - C[k]).T) < R + r) & (np.arange(len(C)) != k))[0]:
            n2, i2, m2, f2, _ = all_[q]; Q, G = load(f2); W = Q @ m2[:, :3].T + m2[:, 3]
            X = crossings(V, F, W, G); X = X[X[:, 2] > m2[2, 3] + up] if len(X) else X
            if len(X) >= least: rows.append(dict(plate=name, pi=i, pat=m[:, 3].round(2).tolist(), other=n2, i=i2, at=m2[:, 3].round(2).tolist(), n=len(X), out=round(float(W[:, 2].max() - np.median(X[:, 2])), 2), z=round(float(np.median(X[:, 2])), 2)))
    return sorted(rows, key=lambda r: -r["n"] * max(r["out"], .05))


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("scene"); a.add_argument("--up", type=float, default=.25); a.add_argument("--least", type=int, default=12); a = a.parse_args(); rows = pairs(json.load(open(a.scene)), a.up, a.least)
    for r in rows: print("%-28s %s  <-  %-30s %s  %4d edges at z %.2f, stands %.2f m out above" % (r["plate"], r["pat"], r["other"], r["at"], r["n"], r["z"], r["out"]))
    print("THROUGH %d corals stand through another's plate" % len(rows)); sys.exit(1 if rows else 0)

#!/usr/bin/env python3
"""perch.py 0.3.0 (reef thread, 26 Dec 2026; below: garden picture thread): places for feather stars in a picture's scene: they climb to where the water runs, so they sit on the highest tips of tall corals and the upper edges of fans.
Looks at every tall coral as drawn (its third level), takes the highest points that stand free, and holds the animal's cup 1 cm into the tip, standing up, leaning a little out of the crown. Never two within --apart metres.
--below .25 --to x,y: not on the tip (one star on the very top reads as a candle flame, round 73) but that far under it, on the side that looks to x,y. --kind wine_b: that one, else by turns.
usage: perch.py scene.json out.json [--near x,y,radius] [--n 6] [--apart 1.4] [--tall .55] [--below m --to x,y] [--kind wine_b]    run in engine/godot; writes the scene with the stars added to "soft" and prints each place
"""
import argparse, json, os, struct
import numpy as np
from scipy.spatial import cKDTree
TYPE = {5126: ("<f4", 4)}


def points(path):      # a file's vertices, turned to the scene's z-up frame
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); a = j["accessors"][j["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
    p = np.ndarray((a["count"], 3), "<f4", b, 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or 12, 4)).astype(float); return np.c_[p[:, 0], -p[:, 2], p[:, 1]]


if __name__ == "__main__":
    q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("--near"); q.add_argument("--n", type=int, default=6); q.add_argument("--apart", type=float, default=1.4); q.add_argument("--tall", type=float, default=.55); q.add_argument("--seed", type=int, default=1); q.add_argument("--below", type=float, default=0); q.add_argument("--to"); q.add_argument("--kind"); o = q.parse_args()
    s = json.load(open(o.scene)); g = np.random.default_rng(o.seed); near = [float(x) for x in o.near.split(",")] if o.near else None; mesh = {}; cloud = []; tips = []
    for x in s["reef"]:
        if "/kf_" not in x["file"] or not x["at"]: continue
        f = x["file"].replace(".glb", "_l2.glb"); f = f if os.path.exists(f) else x["file"]; P = mesh.setdefault(f, points(f))
        for m in x["at"]:
            M = np.array(m).reshape(3, 4)
            if near and np.hypot(M[0, 3] - near[0], M[1, 3] - near[1]) > near[2] + 1: continue
            Q = P @ M[:, :3].T + M[:, 3]; cloud.append(Q); hi = Q[:, 2].max() - M[2, 3]
            if hi >= o.tall and any(k in x["file"] for k in ("fan", "thicket", "staghorn", "upright", "pillar")):
                f = x["file"].split("/")[-1]
                if o.below:
                    B = Q[abs(Q[:, 2] - Q[:, 2].max() + o.below) < .05]; to = np.array([float(v) for v in o.to.split(",")]) if o.to else M[:2, 3] + [0, -1]
                    for k in g.permutation(len(B))[:60]: e = B[k] - B[np.linalg.norm(B[:, :2] - B[k, :2], axis=1) < .16].mean(0); e[2] = 0; e /= np.linalg.norm(e) + 1e-6; w = to - B[k, :2]; tips += [(B[k], B[k] - e, f, hi)] if e[:2] @ w > .7 * np.linalg.norm(w) else []
                else: i = np.argsort(-Q[:, 2])[:max(len(Q) // 50, 1)]; tips += [(Q[k], M[:, 3], f, hi) for k in i[::max(len(i) // 6, 1)]]
    T = cKDTree(np.concatenate(cloud)); C = T.data; best = []
    for t, foot, f, hi in tips:
        if near and np.hypot(t[0] - near[0], t[1] - near[1]) > near[2]: continue
        k = T.query_ball_point(t + (.2 * (t - foot) + [0, 0, .12] if o.below else [0, 0, .22]), .20); best.append((len(k) - .4 * hi * 10, t, foot, f))      # few points where its arms will be, and rather a high coral
    best.sort(key=lambda b: b[0]); got = []; kinds = ["%s_%s" % (w, a) for a in "abc" for w in ("gold", "wine")]
    for c, t, foot, f in best:
        if len(got) == o.n: break
        if any(np.linalg.norm(t - h[0]) < o.apart for h in got): continue
        out = (t - foot) * [1, 1, 0]; up = np.array([0, 0, 1.]) + .9 * out / (np.linalg.norm(out) + .3); up /= np.linalg.norm(up); a = g.uniform(0, 6.28); u = np.cross([np.cos(a), np.sin(a), 0], up); u /= np.linalg.norm(u); w = np.cross(up, u); k = g.uniform(.92, 1.12); got.append((t, np.c_[np.c_[u, w, up] * k, t - up * .010], f, c))
    for i, (t, M, f, c) in enumerate(got): kind = "feather_star_" + (o.kind or kinds[(i + o.seed) % 6]); s["soft"].append({"kind": kind, "dye": "", "at": [M.round(5).ravel().tolist()]}); print(kind, t.round(2), "on", f, "crowding %.0f" % c)
    json.dump(s, open(o.out, "w"))

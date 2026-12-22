#!/usr/bin/env python3
"""cut_outer.py <skin.json> <first outer piece> <out.json> [join m]: the ground of the outer islands alone, from a whole-lagoon skin (reef_skin_dress.gd --game 1).
A lagoon with 142 rocks makes a 590 MB skin that node cannot read; the garden is grown and locked already. Keeps the rocks from piece number <first> on and the sand within
2 m of them, drops the garden's keep lists, and adds isles [[x, y, r, id]]: rocks less than join m (1.5) apart are one island. Also prints the garden's middle for brood.thin."""
import json, sys
import numpy as np
from scipy.spatial import cKDTree
src, first, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]; join = float(sys.argv[4]) if len(sys.argv) > 4 else 1.5
S = json.load(open(src)); P = np.array(S["pos"], np.float32).reshape(-1, 3); I = np.array(S["idx"], np.int64).reshape(-1, 3); T = np.array(S["tri_piece"]); rf = S["rock_from"]
R = I[rf:rf + len(T)]; C = [P[R[T == k].ravel()] for k in range(first, T.max() + 1)]; box = [((c.min(0) + c.max(0)) / 2, np.hypot(*(c.max(0) - c.min(0))[:2]) / 2 * .8) for c in C]; n = len(C); par = list(range(n))
def root(a):
    while par[a] != a: a = par[a]
    return a
for a in range(n):
    for b in range(a):
        if np.hypot(*(box[a][0] - box[b][0])[:2]) - box[a][1] - box[b][1] < join: par[root(a)] = root(b)
ids = {r: i for i, r in enumerate(sorted({root(a) for a in range(n)}))}; S["isles"] = [[round(float(c[0]), 2), round(float(c[1]), 2), round(float(r), 2), ids[root(a)]] for a, (c, r) in enumerate(box)]
rock = R[T >= first]; near = cKDTree(np.concatenate(C)[::7, :2]); sand = I[:rf]; sand = sand[near.query(P[sand].mean(1)[:, :2], distance_upper_bound=2)[0] < 2]
K = np.concatenate([sand, rock]); u, inv = np.unique(K, return_inverse=True); g = P[R[T < first].ravel()]
S.update(pos=[round(float(v), 4) for v in P[u].ravel()], idx=inv.ravel().tolist(), rock_from=len(sand), floor_from=0, tri_piece=(T[T >= first] - first).tolist(), pieces=S["pieces"][first:], keep_items=[], keep_free=[], coral_pts=[], accents=[])
S["split"] = S["split"] if isinstance(S["split"], str) else []; json.dump(S, open(out, "w")); print("outer skin: %d rocks in %d islands, %d rock + %d sand triangles; garden's middle %s" % (n, len(ids), len(rock), len(sand), np.round((g.min(0) + g.max(0))[:2] / 2, 1)))

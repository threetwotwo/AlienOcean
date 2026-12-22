#!/usr/bin/env python3
"""hero_far.py 0.1.0 (hero corals thread, 22 Dec 2026): the far levels of a hero coral, for scenes that stand hundreds of them (the garden: 870 fans).
Cutting a lace or a thicket down by triangle count closes its gaps or tears it. A far level is built again from the coral's own lines instead: each arm or twig is one thin tube with 4 or 3 sides, bent
only where it must be, as wide on average as the round one; the shortest twigs go last, and what is left carries their width. A table is a plate, so it is cut down as it is.
Writes <name>_l1/_l2/_l3.glb (drawn only, no hulls) and prints how well each outline matches the full skin at the distance it starts from.
usage: hero_far.py <out dir> <[table_|fan_]shape_way> <name>
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, hero_staghorn as H, hero_table as HT, hero_fan as HF

# starts at (m, for a colony drawn at scale 1), sides, bend it may lose (m), share of the total length kept; tables: triangles
TUBES = {"fan": ((3.0, 4, .003, 1.0), (7.0, 3, .010, .97), (15.0, 3, .018, .72)), "stag": ((3.5, 5, .003, 1.0), (8.0, 4, .008, 1.0), (16.0, 3, .022, .80))}
TABLE = ((4.0, 6000), (9.0, 1600), (18.0, 450))

def bends(P, tol):      # Douglas-Peucker: the points a line can't do without
    keep = {0, len(P) - 1}; todo = [(0, len(P) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2: continue
        d = P[b] - P[a]; q = P[a + 1:b] - P[a]; t = np.clip(q @ d / (d @ d + 1e-12), 0, 1); e = np.linalg.norm(q - t[:, None] * d, axis=1); k = int(e.argmax())
        if e[k] > tol: k += a + 1; keep.add(k); todo += [(a, k), (k, b)]
    return sorted(keep)

def tubes(lines, sides, tol, share):
    L = np.array([np.linalg.norm(np.diff(P, axis=0), axis=1).sum() for P, _ in lines]); o = np.argsort(-L); n = int(np.searchsorted(np.cumsum(L[o]), share * L.sum() - 1e-6)) + 1; wide = np.pi / (sides * np.sin(np.pi / sides)) * (1 / share) ** .5; V, F, N, m = [], [], [], 0
    for P, r in (lines[i] for i in o[:n]):
        k = bends(P, tol); P, r = P[k], r[k] * wide; d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-12; u = K.unit(np.cross(d[0], [.31, .2, .93]))
        for i in range(len(P)):      # one ring per kept point, turned with the line so it never twists; the end closes to a blunt point
            u = K.unit(u - d[i] * (u @ d[i])); v = np.cross(d[i], u); w = 2 * np.pi * np.arange(sides) / sides; q = np.cos(w)[:, None] * u + np.sin(w)[:, None] * v; V.append(P[i] + q * r[i]); N.append(q)
            if i: a = m + (i - 1) * sides; b = a + sides; j = np.arange(sides); j2 = (j + 1) % sides; F += [np.c_[a + j, a + j2, b + j2], np.c_[a + j, b + j2, b + j]]
        m += len(P) * sides; V.append((P[-1] + d[-1] * r[-1] * .8)[None]); N.append(d[-1][None]); j = np.arange(sides); F.append(np.c_[m - sides + j, m - sides + (j + 1) % sides, np.full(sides, m)]); m += 1
    return np.concatenate(V), np.concatenate(F), np.concatenate(N)

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); kind = sw.split("_")[0] if sw.startswith(("table_", "fan_")) else "stag"; B = {"table": HT, "fan": HF, "stag": H}[kind]; z = B.build(*sw.split("_")[kind != "stag":]); V, G, N, C = z["V"], z["F"], z["N"], z["C"]; T = cKDTree(V); row = {}
    for lv in range(3):
        if kind == "table": at, tris = TABLE[lv]; v, f = fast_simplification.simplify(V.astype("f4"), G, target_count=tris, agg=6)[:2]; i = T.query(v, k=4)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
        else:
            at, sides, tol, share = TUBES[kind][lv]; foot = V[(V[:, 1] > -.02) & (V[:, 1] < .012)]; R = np.percentile(np.hypot(foot[:, 0], foot[:, 2]), 60); lines = B.build.skel + [(np.array([[0, -.03, 0], [0, .004, 0], [0, .05, 0]]), np.array([R * 1.05, R * .85, R * .38]))]; v, f, n = tubes(lines, sides, tol, share); i = T.query(v, k=6)[1]
        o = X.overlap(X.shape(V, G, at), X.shape(v.astype(float), f, at)); row["l%d" % (lv + 1)] = dict(tris=len(f), start_m=at, outline=round(float(o), 3)); X.glb(os.path.join(out, "%s_l%d.glb" % (name, lv + 1)), "%s_l%d" % (name, lv + 1), v, f, n, C[i].mean(1), None, np.c_[np.full(len(v), H.CUP_GAP), np.zeros(len(v))], np.c_[np.full(len(v), 1.5), np.zeros(len(v))])
    print(name, json.dumps(row)); json.dump(row, open(os.path.join(out, name + "_far.json"), "w"), indent=1)

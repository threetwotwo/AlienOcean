#!/usr/bin/env python3
"""hero_far.py 0.2.0 (hero corals thread, 22 Dec 2026): the far levels of a hero coral, for scenes that stand hundreds of them (the garden: 870 fans).
Cutting a lace or a thicket down by triangle count closes its gaps or tears it. A far level is built again from the coral's own lines instead: each arm or twig is one thin tube with 4 or 3 sides, bent
only where it must be, as wide on average as the round one; the shortest twigs go last, and what is left carries their width. A table is a plate, so it is cut down as it is.
Writes <name>_l1 .. _l4.glb (drawn only, no hulls) and prints how well each outline matches the full skin at the distance it starts from.
usage: hero_far.py <out dir> <[table_|fan_]shape_way> <name>
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, hero_staghorn as H, hero_table as HT, hero_fan as HF

# starts at (m, for a colony drawn at scale 1), sides, bend it may lose (m), share of the total length kept; tables: triangles
TUBES = {"fan": ((3.0, 5, .004, 1.0), (7.0, 3, .010, 1.0), (14.0, 3, .022, 1.0), (24.0, 3, .040, 1.0)), "stag": ((3.5, 5, .003, 1.0), (8.0, 4, .008, 1.0), (16.0, 3, .022, .80), (18.0, 1, 1, 26))}
COARSE = (1, 1, 1.35, 1.8)      # a far fan is the same crown grown again as a coarser net of thicker twigs: single thin lines at that distance flicker and read as wire, a skin closed by swelling reads as a paddle
TABLE = ((4.0, 6000), (9.0, 1600), (16.0, 450), (22.0, 90))

def bends(P, tol):      # Douglas-Peucker: the points a line can't do without
    keep = {0, len(P) - 1}; todo = [(0, len(P) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2: continue
        d = P[b] - P[a]; q = P[a + 1:b] - P[a]; t = np.clip(q @ d / (d @ d + 1e-12), 0, 1); e = np.linalg.norm(q - t[:, None] * d, axis=1); k = int(e.argmax())
        if e[k] > tol: k += a + 1; keep.add(k); todo += [(a, k), (k, b)]
    return sorted(keep)

def spikes(lines, n, wide):      # the last level: each of the n longest lines is one three-sided spike from its root to its end
    L = np.array([np.linalg.norm(P[-1] - P[0]) for P, _ in lines]); V, F, N = [], [], []
    for i in np.argsort(-L)[:n]:
        P, r = lines[i]; d = K.unit(P[-1] - P[0]); u = K.unit(np.cross(d, [.31, .2, .93])); v = np.cross(d, u); w = 2 * np.pi * np.arange(3) / 3; q = np.cos(w)[:, None] * u + np.sin(w)[:, None] * v; m = 4 * len(V); V.append(np.r_[P[0] + q * r.mean() * wide * 2, P[-1][None]]); N.append(np.r_[q, d[None]]); F += [(m, m + 1, m + 3), (m + 1, m + 2, m + 3), (m + 2, m, m + 3)]
    return np.concatenate(V), np.array(F), np.concatenate(N)

def plate(V, n=14):      # a table's last level: its own rim in n steps, a shallow top and underside, and the stem as one tapering block
    top = V[:, 1].max(); up = V[V[:, 1] > top * .72]; c = up[:, [0, 2]].mean(0); a = np.arctan2(up[:, 2] - c[1], up[:, 0] - c[0]); r = np.hypot(up[:, 0] - c[0], up[:, 2] - c[1]); w = 2 * np.pi * np.arange(n) / n
    k = [np.abs((a - q + np.pi) % (2 * np.pi) - np.pi) < np.pi / n for q in w]; R = np.array([np.percentile(r[m], 97) for m in k]); y = np.array([up[m][r[m] > .8 * r[m].max(), 1].mean() for m in k]); rim = np.c_[c[0] + R * np.cos(w), y, c[1] + R * np.sin(w)]
    mid = V[(V[:, 1] > top * .3) & (V[:, 1] < top * .5)]; m = mid.mean(0); rs = np.hypot(*(mid - m)[:, [0, 2]].T).mean(); foot = V[(V[:, 1] > 0) & (V[:, 1] < .03)]; f0 = foot.mean(0); rf = np.hypot(*(foot - f0)[:, [0, 2]].T).mean(); g = 2 * np.pi * np.arange(5) / 5; o = np.c_[np.cos(g), np.zeros(5), np.sin(g)]
    P = np.concatenate([rim, [[c[0], top * .93, c[1]]], rim - [0, .012, 0], [[m[0], top * .70, m[2]]], [f0[0], -.02, f0[2]] + o * rf * 1.2, [m[0], top * .74, m[2]] + o * rs * 1.3]); j = np.arange(n); j2 = (j + 1) % n; b = 2 * n + 2; h = np.arange(5); h2 = (h + 1) % 5; d = np.c_[np.cos(w), np.full(n, 1.2), np.sin(w)]
    F = np.concatenate([np.c_[j2, j, np.full(n, n)], np.c_[n + 1 + j, n + 1 + j2, np.full(n, 2 * n + 1)], np.c_[j, j2, n + 1 + j2], np.c_[j, n + 1 + j2, n + 1 + j], np.c_[b + h2, b + h, b + 5 + h], np.c_[b + h2, b + 5 + h, b + 5 + h2]]); N = np.concatenate([d, [[0, 1, 0]], d * [1, -.6, 1], [[0, -1, 0]], o, o]); return P, F, N / np.linalg.norm(N, axis=1)[:, None]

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
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); kind = sw.split("_")[0] if sw.startswith(("table_", "fan_")) else "stag"; B = {"table": HT, "fan": HF, "stag": H}[kind]; z = B.build(*sw.split("_")[kind != "stag":]); V, G, N, C = z["V"], z["F"], z["N"], z["C"]; C = np.c_[C, z["ramp"]] if name.startswith("hero_") else C; T = cKDTree(V); row = {}
    for lv in range(4):
        if kind == "table" and lv == 3: at = TABLE[lv][0]; v, f, n = plate(V); i = T.query(v, k=60)[1]
        elif kind == "table": at, tris = TABLE[lv]; v, f = fast_simplification.simplify(V.astype("f4"), G, target_count=tris, agg=6)[:2]; i = T.query(v, k=4)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
        else:
            at, sides, tol, share = TUBES[kind][lv]; up = B.build.seat; hs = V @ up; foot = V[(hs > -.02) & (hs < .012)]; R = np.percentile(np.linalg.norm(foot - np.outer(foot @ up, up), axis=1), 60); lines = B.build.skel + [(np.array([-.03, .004, .05])[:, None] * up, np.array([R * 1.05, R * .85, R * .38]))]; 
            if kind == "fan":      # the skin's soft joins make its twigs thicker than their lines: same coral on the screen
                if COARSE[lv] > 1: lines = B.build(*sw.split("_")[1:3], *(sw.split("_")[3:] or ["t0"]), coarse=COARSE[lv]) + lines[-1:]
                full = sum(m.sum() for m in X.shape(V, G, at)); g = 1.2
                for _ in range(4): v, f, n = tubes([(P, r * g) for P, r in lines[:-1]] + lines[-1:], sides, tol, share); g *= full / sum(m.sum() for m in X.shape(v, f, at))
            elif sides > 1: v, f, n = tubes(lines, sides, tol, share)
            else:
                wide = 1.5; full = sum(m.sum() for m in X.shape(V, G, at))      # as much coral on the screen as the full skin: widen until the outlines hold the same area
                for _ in range(4): v, f, n = spikes(lines, share, wide); wide = min(wide * .85 * full / sum(m.sum() for m in X.shape(v, f, at)), 6.0)
            i = T.query(v, k=6 if kind != "fan" or lv < 2 else 60)[1]      # a coarse net wears the mean of the twigs round it
            if sides == 1:      # a spike wears its whole arm's paint, not its end's
                o = np.argsort([-np.linalg.norm(P[-1] - P[0]) for P, _ in lines])[:share]; i = np.concatenate([np.repeat(T.query(lines[q][0][np.linspace(0, len(lines[q][0]) - 1, 12).astype(int)])[1][None], 4, 0) for q in o])
        o = X.overlap(X.shape(V, G, at), X.shape(v.astype(float), f, at)); row["l%d" % (lv + 1)] = dict(tris=len(f), start_m=at, outline=round(float(o), 3)); X.glb(os.path.join(out, "%s_l%d.glb" % (name, lv + 1)), "%s_l%d" % (name, lv + 1), v, f, n, C[i].mean(1) * np.r_[np.full(3, .72 if len(f) < 100 and kind == "stag" else 1.), np.ones(C.shape[1] - 3)], None      # spikes shade each other no more: their paint carries it
            , np.c_[np.full(len(v), H.CUP_GAP), np.zeros(len(v))], np.c_[np.full(len(v), 1.5), np.zeros(len(v))])
    print(name, json.dumps(row)); json.dump(row, open(os.path.join(out, name + "_far.json"), "w"), indent=1)

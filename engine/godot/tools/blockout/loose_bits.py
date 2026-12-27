#!/usr/bin/env python3
"""loose_bits.py 0.3.2 (garden picture thread, 27 Dec 2026): the pieces of a coral one by one. rooted.py asks for a coral as a whole: a bunch of loose tubes with one on the rock passed, though three stood on sand.
And Gary, zoomed in on the phone: "Lots of artifacts going on": scraps that hang in the water, rock that comes up through a leaf.
Every coral's near shape is taken apart into what hangs together. A part STANDS ON SAND when its lowest end meets the sand and no rock is within REACH of it; it FLOATS when nothing (rock, sand, its own coral, a neighbour) is within GAP.
Broad thin corals (plates, shelves) are also asked where a stone comes up THROUGH them: rock higher than the leaf over it, away from the stem, counted in 3 cm squares.
A TIP ALONE is the end of an arm that comes out of a rock more than ALONE from the rest of its coral that shows: it reads as a crumb on the stone (0.2.0). Turning the coral by 15 degrees is mostly enough.
A TIP THROUGH A LEAF is a neighbour's arm that comes up out of a broad thin coral; LITTER IN A LEAF is a shell or a broken twig that lies on or in one; FAR FROM ROCK is a coral of which no part that shows is near a stone (0.3.0:
rooted.py asks for the foot, and a foot two metres under the sand passed).
usage: loose_bits.py scene.json [--near 8] [--json out.json]      in engine/godot, about 60 s; --near = metres from her way (0 = all)"""
import json, os, sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import rooted as R, coarse_seen as C
REACH, GAP, LEAST, ALONE = .05, .015, .03, .10; THIN = ("plate", "shelf", "tiers", "table", "folds"); HILL = .18


def parts(path, seen={}):
    if path not in seen:
        V, F = C.read(path); w = np.unique((V / 1e-4).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); G = w[F]; n = w.max() + 1
        lab = connected_components(coo_matrix((np.ones(2 * len(G)), (np.r_[G[:, 0], G[:, 1]], np.r_[G[:, 1], G[:, 2]])), (n, n)), directed=False)[1][w]; seen[path] = V, F, [np.flatnonzero(lab == k) for k in np.unique(lab)]
    return seen[path]


def joined(G, n): return connected_components(coo_matrix((np.ones(2 * len(G)), (np.r_[G[:, 0], G[:, 1]], np.r_[G[:, 1], G[:, 2]])), (n, n)), directed=False)[1]


SEEN = {}


def tips(V, F, M, T, sand, seen=SEEN):      # V, F of one coral, M its seat, T rooted.rock(): [(size, place, how far from the rest)]
    if id(V) not in seen: U, w = np.unique((V / 1e-4).round().astype(np.int64), axis=0, return_inverse=True); w = w.ravel(); X = np.zeros((len(U), 3)); X[w] = V; G = w[F]; seen[id(V)] = X, G, joined(G, len(X))
    X, G, lab = seen[id(V)]; W = X @ M[:, :3].T + M[:, 3]; d, i = T[0].query(W); out = (np.einsum("ij,ij->i", W - T[0].data[i], T[1][i]) > .004) | (d > .6)      # what stands out of the rock
    if out.all(): return []
    H = G[out[G].all(1)]
    if not len(H): return []
    c = joined(H, len(X)); u, n = np.unique(c[H[:, 0]], return_counts=True); show = np.unique(H); r = []
    for q in u[u != u[n.argmax()]]:
        v = np.flatnonzero(c == q); wide = float(np.linalg.norm(np.ptp(W[v], axis=0)))
        if .025 < wide < .6 and len(v) < (lab == lab[v[0]]).sum() and W[v, 2].max() > sand(W[v]).min():
            m = W[v].mean(0); off = float(np.linalg.norm(W[np.setdiff1d(show, v)] - m, axis=1).min()) - wide / 2
            if off > ALONE: r.append((wide, m, off))
    return r


def look(s, sand, line=None, near=8.0):
    T = R.rock(s, sand); rock = T[0]; todo = []; cloud = []; own = []
    for e in R.corals(s):
        V, F, P = parts(e["file"])
        for i, m in enumerate(e["at"]):
            M = np.array(m, float).reshape(3, 4); W = V @ M[:, :3].T + M[:, 3]; k = len(todo); todo.append((e, i, M, W, F, P)); q = W[::max(1, len(W) // 1500)]; cloud.append(q); own.append(np.full(len(q), k))
    tree = cKDTree(np.concatenate(cloud)); own = np.concatenate(own); rows = []
    for k, (e, i, M, W, F, P) in enumerate(todo):
        if line is not None and near and np.linalg.norm(line - M[:, 3], axis=1).min() > near: continue
        name = os.path.basename(e["file"])[:-4]; at = M[:, 3].round(2).tolist()
        rows += [dict(what="tip alone", piece=name, i=i, at=at, part=m.round(2).tolist(), size=round(w_, 2), gap=round(off, 2)) for w_, m, off in tips(parts(e["file"])[0], F, M, T, sand)]
        for p in P if len(P) > 1 or not any(t in name for t in THIN) else []:
            Q = W[p]; wide = float(np.linalg.norm(np.ptp(Q, axis=0)))
            if wide < LEAST: continue
            q = Q[::max(1, len(Q) // 300)]; low = Q[Q[:, 2] <= Q[:, 2].min() + min(.04, .2 * np.ptp(Q[:, 2]))]; low = low[::max(1, len(low) // 60)]; h, d = R.held(T, low); on = float((h & ((d < REACH) | (h & (d >= R.REACH)))).mean()); up = float((low[:, 2] - sand(low)).min())
            if len(P) > 1:
                if up < .02 and on < .3 and M[2, 2] > 0: rows.append(dict(what="stands on sand", piece=name, i=i, at=at, part=Q.mean(0).round(2).tolist(), size=round(wide, 2), rock=round(on, 2))); continue
                rest = np.setdiff1d(np.arange(len(W)), p); inside, dr = R.held(T, q)
                gap = min(float(dr.min()) - R.GRAIN / 2, 0 if (inside & (dr > .02)).any() and (inside & (dr >= R.REACH)).any() else 9, float((q[:, 2] - sand(q)).min()), float(cKDTree(W[rest]).query(q)[0].min()))
                if gap > GAP:
                    dd, ii = tree.query(q, k=8); o = own[ii] != k; gap = min(gap, float(dd[o].min()) - .01 if o.any() else 9)
                if gap > GAP: rows.append(dict(what="floats", piece=name, i=i, at=at, part=Q.mean(0).round(2).tolist(), size=round(wide, 2), gap=round(gap, 3)))
        if any(t in name for t in THIN):
            c = M[:, 3]; r = np.linalg.norm(W - c, axis=1).max(); j = rock.query_ball_point(W.mean(0), r); X = rock.data[j]
            if len(X):
                N = np.linalg.inv(M[:, :3]); L = (X - c) @ N.T; B = (W - c) @ N.T; sc = np.linalg.norm(M[:, 0]); d, ii = cKDTree(B[:, :2]).query(L[:, :2], k=6); up = L[:, 2] - B[ii, 2].max(1); far = np.hypot(*L[:, :2].T) > .25 * np.hypot(*B[:, :2].T).max()
                bad = (d[:, 3] * sc < .05) & (up * sc > .01) & far; Y = L[bad] * sc
                if len(Y) > 3:      # a leaf that grows out of a wall has rock high over it where it goes in: no fault. An island of rock with leaf all round it is one
                    lab = connected_components(cKDTree(Y[:, :2]).sparse_distance_matrix(cKDTree(Y[:, :2]), .09), directed=False)[1]
                    for k_ in np.unique(lab):
                        z = lab == k_; area = len(np.unique((Y[z] / .03).round().astype(int), axis=0)) * .0009; high = float((up[bad][z] * sc).max())
                        if area > .003 and high < HILL: rows.append(dict(what="rock through it", piece=name, i=i, at=at, part=X[bad][z].mean(0).round(2).tolist(), size=round(float(area), 3), up=round(high, 2)))
    return rows


def leaves(s, sand, line=None, near=8.0):      # what comes up through broad thin corals or lies on them, and corals whose stone nobody can see
    T = R.rock(s, sand)[0]; thin, rest, rows = [], [], []; close = lambda c: line is None or not near or np.linalg.norm(line - c, axis=1).min() < near + 2
    for e in R.corals(s):
        n = os.path.basename(e["file"])[:-4]
        for i, m in enumerate(e["at"]):
            M = np.array(m, float).reshape(3, 4); tips(parts(e["file"])[0], parts(e["file"])[1], M, (T, np.zeros_like(T.data)), sand); X, G, _ = SEEN[id(parts(e["file"])[0])]; q = X[::max(1, len(X) // 400)] @ M[:, :3].T + M[:, 3]; q = q[q[:, 2] - sand(q) > -.3]; far = float(T.query(q)[0].min()) if len(q) else 0
            if far > .12: rows.append(dict(what="far from rock", piece=n, i=i, at=M[:, 3].round(2).tolist(), part=M[:, 3].round(2).tolist(), size=0, gap=round(far, 2)))
            if close(M[:, 3]): (thin if any(t in n for t in THIN) else rest).append((n, i, M, X, G))
    all_ = []
    for n, i, M, X, G in thin:
        W = X @ M[:, :3].T + M[:, 3]; a, b, c = (W[G[:, k]] for k in range(3)); f = np.cross(b - a, c - a); N = np.zeros_like(W); [np.add.at(N, G[:, k], f) for k in range(3)]; N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]; up = N @ M[:, 2] > 0; Wu, Nu = W[up], N[up]; t = cKDTree(Wu); r = np.linalg.norm(W - M[:, 3], axis=1).max(); all_.append(np.concatenate([W, (a + b + c) / 3]))
        for g, j, B, Y0, H in rest:
            if np.linalg.norm(M[:, 3] - B[:, 3]) > r + 1.2: continue
            Y = Y0 @ B[:, :3].T + B[:, 3]; d, q = t.query(Y, distance_upper_bound=.35); on = np.isfinite(d); q = np.where(on, q, 0); h = np.where(on, np.einsum("ij,ij->i", Y - Wu[q], Nu[q]), -1); side = np.sqrt(np.maximum(np.where(on, d * d, 1) - h * h, 0)); E = H[(on & (h > 0) & (side < .075))[H].all(1)]
            if not len(E): continue
            lab = joined(E, len(Y)); ij = np.r_[H[:, :2], H[:, 1:]]
            for u in np.unique(lab[E[:, 0]]):
                v = lab == u; w = float(np.linalg.norm(np.ptp(Y[v], axis=0))); ring = np.unique(np.r_[ij[v[ij[:, 0]], 1], ij[v[ij[:, 1]], 0]]); ring = ring[~v[ring]]
                if .02 < w < .5 and h[v].max() < .33 and len(ring) and (h[ring] <= .004).mean() > .8:
                    others = np.setdiff1d(np.flatnonzero((h > 0) | ~on), np.flatnonzero(v)); m = Y[v].mean(0); off = float(np.linalg.norm(Y[others] - m, axis=1).min()) - w / 2 if len(others) else 9
                    if off > .05: rows.append(dict(what="tip through a leaf", piece=g, i=j, at=B[:, 3].round(2).tolist(), part=m.round(2).tolist(), size=round(w, 2), gap=round(off, 2)))
    if all_:
        t = cKDTree(np.concatenate(all_))
        for e in s["reef"]:
            n = os.path.basename(e["file"])[:-4]
            if not n.startswith(("seam_", "debris_")): continue
            A = np.array(e["at"], float).reshape(-1, 3, 4); d = t.query(A[:, :, 3])[0]
            rows += [dict(what="litter in a leaf", piece=n, i=int(i), at=A[i, :, 3].round(2).tolist(), part=A[i, :, 3].round(2).tolist(), size=0, gap=round(float(d[i]), 3)) for i in np.flatnonzero(d < .025)]
    return rows


if __name__ == "__main__":
    a = sys.argv; s = json.load(open(a[1])); box = "sandboxes/calm_garden"; prof = json.load(open(box + "/profile.json")); near = float(a[a.index("--near") + 1]) if "--near" in a else 8.0
    sand = R.g.Sand(box, prof["ground"]); rows = look(s, sand, C.way(prof["ways"]), near) + leaves(s, sand, C.way(prof["ways"]), near); rows.sort(key=lambda r: (r["what"], -r["size"]))
    for r in rows: print("%-19s %-34s at %-24s part %-24s size %.3f %s" % (r["what"], r["piece"], r["at"], r["part"], r["size"], "".join("%s %s " % (k, r[k]) for k in ("rock", "gap", "up") if k in r)))
    n = {w: sum(r["what"] == w for r in rows) for w in ("stands on sand", "floats", "rock through it", "tip alone", "tip through a leaf", "litter in a leaf", "far from rock")}; print("LOOSE", n)
    if "--json" in a: json.dump(rows, open(a[a.index("--json") + 1], "w"))

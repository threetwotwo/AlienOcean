#!/usr/bin/env python3
"""stone_seats.py 0.1.0 (reef rock, 25 Dec 2026): stones of a place take their new shapes, and what lives on them moves out or in with the face under it, so it
sits exactly as deep as it did. Works on a place's own scene.json (stones and reef with 3 x 4 matrices), for every stone and every place it stands in.
usage: stone_seats.py <scene.json> <swap.json: old piece -> new piece> <folder of the .glb files> <out.json> [folder of the new files] [level folder: ground.b64, profile.json]
Where a stone now stands on a foot its belly used to hang over (record key `foot`), what lay or grew under the belly slides straight out to the new face; with the level
folder it stays on the sand there.
"""
import json, os, sys
import numpy as np
from numba import njit, prange
from scipy.spatial import cKDTree
from finish_head import read_glb


@njit(parallel=True, cache=True)
def hit(O, D, A, E, F, far):
    """First triangle (corner A, edges E and F) along each ray: how far, or nan."""
    o = np.full(len(O), np.nan)
    for i in prange(len(O)):
        best = far
        for t in range(len(A)):
            p = np.cross(D[i], F[t]); q = (E[t] * p).sum()
            if abs(q) < 1e-12: continue
            s = O[i] - A[t]; u = (s * p).sum() / q
            if u < 0 or u > 1: continue
            r = np.cross(s, E[t]); v = (D[i] * r).sum() / q
            if v < 0 or u + v > 1: continue
            w = (F[t] * r).sum() / q
            if 0 < w < best: best = w
        if best < far: o[i] = best
    return o


def inside(V, T, P, gap=None):
    """How deep each point lies in the stone (m, below 0 outside), and the nearest corner of its skin at the point's own height with the way out there; with `gap` (m, one a point)
    no two come to stand closer than that."""
    c = V[T].mean(1); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; _, i = cKDTree(c).query(P); d = -((P - c[i]) * n[i]).sum(1)
    side = np.linalg.norm(n[:, :2], axis=1) > 0.5; w = np.array([1, 1, 4.0]); _, j = cKDTree(c[side] * w).query(P * w, k=1 if gap is None else 400)
    if gap is not None:
        s, got = c[side], []
        for a, g in zip(j, gap): f = [not got or np.linalg.norm(np.array(got) - s[b], axis=1).min() > g for b in a]; got.append(s[a[int(np.argmax(f))]]); a[0] = a[int(np.argmax(f))]
        j = j[:, 0]
    m = n[side][j]; m[:, 2] = 0; return d, c[side][j], m / np.linalg.norm(m, axis=1, keepdims=True)


def freed(stones, W, had, got, P, level, gap, deep=0.12):
    """What the new stone has swallowed, set at its new face."""
    from stone_own import Sand
    sand = Sand(level) if level else None; Q = P.copy(); lie = np.abs(P[:, 2] - sand(P[:, 0], P[:, 1])) < 0.25 if level else np.zeros(len(P), bool)
    for q in stones:
        if q['piece'] not in W: continue
        M = np.array(q['at'], float).reshape(3, 4); A, B = ((V @ M[:, :3].T + M[:, 3], T) for V, T in (had[q['piece']], got[q['piece']])); w = np.flatnonzero(((Q > B[0].min(0)) & (Q < B[0].max(0))).all(1))
        if not len(w): continue
        w = w[(inside(*B, Q[w])[0] > deep) & (inside(*A, P[w])[0] < deep)]
        if len(w): _, c, m = inside(*B, Q[w], gap[w]); Q[w, :2] = c[:, :2] + m[:, :2] * np.where(lie[w], 0.08, 0.0)[:, None]
    if level: Q[lie, 2] += sand(Q[lie, 0], Q[lie, 1]) - sand(P[lie, 0], P[lie, 1])
    return Q - P


def main(scene, swap, folder, out, new=None, level=None):
    s = json.load(open(scene)); rows = s['reef'] + s.get('soft', []); W = json.load(open(swap)); mesh = lambda d, n: (lambda V, T, uv: (V.astype(float), T))(*read_glb(os.path.join(d, n + '.glb'))); had, got, tree, at = {}, {}, [], [np.array([v for v in r['at']], float).reshape(-1, 3, 4) for r in rows]
    all_ = np.concatenate([a[:, :, 3] for a in at]); near = np.repeat([0.0 if os.path.basename(r.get('file', '')).startswith(('seam_', 'debris_')) else 0.35 for r in rows], [len(a) for a in at])   # shells and rubble lie on the sand, not on the stone
    own = np.full(len(all_), -1)
    for i, q in enumerate(s['stones']):   # which stone each piece stands on: the nearest skin, of any stone
        n = q['piece']; had[n] = had.get(n) or mesh(folder, n); M = np.array(q['at'], float).reshape(3, 4); V, T = had[n]; c = np.concatenate([V, V[T].mean(1)]) @ M[:, :3].T + M[:, 3]; d, _ = cKDTree(c).query(all_, distance_upper_bound=0.35); w = d < near; near[w] = d[w]; own[w] = i
    move = np.zeros_like(all_); lost = 0
    for i, q in enumerate(s['stones']):
        n = q['piece']; w = np.flatnonzero(own == i)
        if n not in W or not len(w): continue
        got[n] = got.get(n) or mesh(new or folder, W[n]); M = np.array(q['at'], float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); P = (all_[w] - M[:, 3]) @ np.linalg.inv(M[:, :3]).T; V, T = had[n]; fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); mid = V[T].mean(1)
        N = np.array([fn[j].sum(0) for j in cKDTree(mid).query_ball_point(P, 0.35 / k)]) if len(P) else P; j = np.linalg.norm(N, axis=1) < 1e-9; N[j] = fn[cKDTree(mid).query(P[j])[1]] if j.any() else N[j]; N /= np.linalg.norm(N, axis=1, keepdims=True)
        r = 0.5 / k; h = [hit(P + N * r, -N, X[Y[:, 0]], X[Y[:, 1]] - X[Y[:, 0]], X[Y[:, 2]] - X[Y[:, 0]], 2 * r) for X, Y in (had[n], got[n])]; e = h[0] - h[1]; bad = ~np.isfinite(e) | (np.abs(e) * k > 0.35); e[bad] = 0; move[w] = (N * e[:, None]) @ M[:, :3].T; X, Y = got[n]; c = (X[Y].mean(1)) @ M[:, :3].T + M[:, 3]; b = w[bad]; g, j = cKDTree(c).query(all_[b]); far = g > 1.5; lost += far.sum(); move[b] = np.where(far[:, None], 0, c[j] - all_[b])      # its face is gone: the nearest one
    for n in W: had[n] = had.get(n) or mesh(folder, n); got[n] = got.get(n) or mesh(new or folder, W[n])
    out_ = freed(s['stones'], W, had, got, all_ + move, level, np.where(near > 0, 0.45, 0.04)); move += out_; print('%d were under a belly that is stone now: they stand at its new face, moved up to %.2f m' % ((np.abs(out_).max(1) > 0.01).sum(), np.linalg.norm(out_, axis=1).max()))
    a = 0; big = np.linalg.norm(move, axis=1)
    for r, m in zip(rows, at): b = move[a:a + len(m)]; a += len(m); m[:, :, 3] += b; r['at'] = [v if not np.abs(c).max() else [round(float(x), 5) for x in u.reshape(-1)] for v, u, c in zip(r['at'], m, b)]
    for q in s['stones']: q['piece'] = W.get(q['piece'], q['piece'])
    json.dump(s, open(out, 'w'), separators=(',', ':')); print('%d of %d pieces moved with their stone: median %.3f m, 99 %% %.3f, farthest %.3f; %d found no face and stay' % ((big > 0.001).sum(), len(big), np.median(big[big > 0.001]) if (big > 0.001).any() else 0, np.quantile(big, 0.99), big.max(), lost))


if __name__ == '__main__': main(*sys.argv[1:])

"""Old damage cut into a place's stone as real shape, where the eye comes close: zones where the thin crust has come away layer by layer, a few long joints, and chips out of worn edges. What lies between stays calm.
Paint alone never did it: it read as smears or as clay (blind judges, First Cave rounds 14 to 16, 26 Dec 2026). Triangles are only added where something is cut, so a calm top costs what it cost before.
Everything is a function of place, so two pieces that meet are cut alike. Used by first_cave_light.py (last step); carve(parts, box) works on any list of pieces. Needs numpy, scipy."""
import numpy as np
from scipy.spatial import cKDTree
from functools import lru_cache
from numba import njit, prange
FINEST = .011      # m, the shortest edge that is still halved in a cut
CRACK, CHIP = .030, .030      # m deep: a crack, a chip out of an edge
LAYERS = [(.018, 1.05), (.026, 1.65)]      # the crust, from the top: how thick a layer is (m), how rare it is that it is gone
@lru_cache(None)
def grid(seed): return np.random.default_rng(seed).standard_normal((40, 40, 40)).astype("f4")
@njit(parallel=True, fastmath=True, cache=True)
def soft(g, X, Y, Z, lam):      # smooth waves of random strength on a grid of lam metres (cubic B-spline), the same wherever it is asked
    o = np.empty(len(X), np.float32)
    for m in prange(len(X)):
        q = (X[m] / lam, Y[m] / lam, Z[m] / lam); W = np.empty((3, 4)); I = np.empty(3, np.int64); s = 0.0
        for a in range(3):
            i = np.floor(q[a]); f = q[a] - i; I[a] = int(i); W[a, 0] = (1 - f) ** 3 / 6; W[a, 1] = (3 * f ** 3 - 6 * f * f + 4) / 6; W[a, 2] = (-3 * f ** 3 + 3 * f * f + 3 * f + 1) / 6; W[a, 3] = f ** 3 / 6
        for a in range(4):
            for b in range(4):
                for c in range(4): s += W[0, a] * W[1, b] * W[2, c] * g[(I[0] + a) % 40, (I[1] + b) % 40, (I[2] + c) % 40]
        o[m] = s
    return o
def noise3(X, Y, Z, lam, seed): return soft(grid(seed), X, Y, Z, lam) * 2.6
BARE = np.array([.97, .99, .97])      # the bare stone's hue, x its own grey
s3 = lambda x: (lambda q: q * q * (3 - 2 * q))(np.clip(x, 0, 1))

class Damage:
    def __init__(o, v, n, box, seed=5):      # v, n: the stone's own corners and normals, all pieces together
        o.box = box; r = np.random.default_rng(seed); lo, hi = np.array(box); o.at = cKDTree(v); m = max(int(np.prod(hi - lo) / 14), 1); way = r.standard_normal((m, 3)) * [1, 1, .25]; o.joints = [(q, w / np.linalg.norm(w), R) for q, w, R in zip(lo + r.random((m, 3)) * (hi - lo), way, r.uniform(.5, 1.3, m))]      # a few long joints: the planes the rock once split along
        d, i = o.at.query(v, k=32, distance_upper_bound=.20, workers=-1); ok = np.isfinite(d); w = np.where(ok[..., None], v[np.minimum(i, len(v) - 1)] - v[:, None], 0); h = (w * n[:, None]).sum(-1).sum(1) / np.maximum(ok.sum(1), 1) / .20; o.edge = s3((-h - .07) / .16)      # how sharply the stone turns away here: a worn edge
    def __call__(o, p, n):      # -> metres to move outward, how dark (0..1), metres to the nearest break
        dd, j = o.at.query(p, k=4, workers=-1); w = 1 / (dd + .02) ** 2; edge = (o.edge[j] * w).sum(1) / w.sum(1); room = s3(np.minimum(p - o.box[0], np.array(o.box[1]) - p).min(1) / .5); up = s3((n[:, 2] - .1) / .5)
        gap = np.full(len(p), 9.); lost = np.zeros(len(p)); foot = np.zeros(len(p)); t1 = np.cross(n, [.31, .17, .93]); t1 /= np.linalg.norm(t1, axis=1, keepdims=True) + 1e-9; t2 = np.cross(n, t1)
        # The thin crust has come away layer by layer, from the edges inward: each step faces the bare side, no outline round it. Every layer broke along a line of its own; steps side by side at one distance read as a drawn contour map
        for k, (thick, rare) in enumerate(LAYERS):
            def f(q): return noise3(*q.T, .85, 21) + .55 * noise3(*q.T, .33, 60 + k) + .16 * np.abs(noise3(*q.T, .14, 70 + k)) + .9 * edge - rare
            h = .006; c = f(p); steep = np.hypot(f(p + t1 * h) - c, f(p + t2 * h) - c) / h; d = c / np.maximum(steep, 1.2)      # metres from its broken line, inside > 0
            inside = s3(d / .055 + .5) * room * (.35 + .65 * up); lost += thick * inside; gap = np.where(room * up > .05, np.minimum(gap, np.abs(d)), gap); foot = np.maximum(foot, np.exp(-np.clip(d - .008, 0, None) / .03) * inside)
        bare = np.clip(lost / LAYERS[0][0], 0, 1); lost += bare * .0045 * (noise3(*p.T, .06, 91) + .6 * np.abs(noise3(*p.T, .03, 92)))      # where it is gone the rock below is raw
        crack = np.zeros(len(p)); bend = .05 * noise3(*p.T, .5, 51) + .012 * noise3(*p.T, .09, 52) + .006 * np.abs(noise3(*p.T, .03, 53))
        for q, a, R in o.joints:
            r = np.linalg.norm(p - q, axis=1); k_ = r < R; d = np.abs((p[k_] - q) @ a + bend[k_]); wide = .009 * np.clip(1 - r[k_] / R, 0, 1) ** .5 + 1e-4; crack[k_] = np.maximum(crack[k_], np.exp(-(d / wide) ** 2) * s3((1 - r[k_] / R) * 4)); gap[k_] = np.minimum(gap[k_], d)
        bite = s3((noise3(*p.T, .16, 31) + .5 * noise3(*p.T, .06, 32) - .15) / .5) * edge * room; crack *= room
        return -(CRACK * crack + lost + CHIP * bite), np.clip(.9 * crack + .16 * foot + .10 * bare, 0, 1), gap

def carve(parts, box):      # parts: [(v, n, K, t)] -> the same, cut
    V, N = np.concatenate([q[0] for q in parts]), np.concatenate([q[1] for q in parts]); cut = Damage(V, N, box); out = []
    for v, n, K, t in parts:
        v, n, K = v.astype(float), n.astype(float), K.astype(float); t = np.asarray(t, int); lo, hi = np.array(box); c = v[t]
        if not ((c.max(1) > lo) & (c.min(1) < hi)).all(1).any(): out.append((v, n, K, t)); continue
        _, inv = np.unique(np.round(v, 4), axis=0, return_inverse=True); inv = inv.ravel(); D, S, G = cut(v, n)
        for _ in range(7):      # an edge is halved where the cut between its ends is not what its ends say; both its triangles, in either piece, ask the same question
            e = np.sort(np.r_[t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]], 1); E, back = np.unique(e, axis=0, return_inverse=True); back = back.ravel().reshape(3, -1).T; a, b = v[E[:, 0]], v[E[:, 1]]; L = np.linalg.norm(a - b, axis=1); m = (a + b) / 2; hot = (L > FINEST) & ((m > lo) & (m < hi)).all(1); k = np.where(hot)[0]; split = np.zeros(len(E), bool)
            nm = n[E[k]].sum(1); nm /= np.linalg.norm(nm, axis=1, keepdims=True) + 1e-9; miss = np.zeros(len(k)); near = np.full(len(k), 9.)
            for f in (.5, .25, .75):
                d_, _, g_ = cut(a[k] * (1 - f) + b[k] * f, nm); miss = np.maximum(miss, np.abs(d_ - D[E[k, 0]] * (1 - f) - D[E[k, 1]] * f)); near = np.minimum(near, g_)
            split[k] = (miss > .0016) | ((near < L[k] * .3) & (L[k] > .03))
            if not split.any(): break
            k = np.where(split)[0]; a, b = E[k].T; mid = np.full(len(E), -1); mid[k] = len(v) + np.arange(len(k)); p = (v[a] + v[b]) / 2; q = n[a] + n[b]; q /= np.linalg.norm(q, axis=1, keepdims=True) + 1e-9
            on = lambda i: p - ((p - v[i]) * n[i]).sum(1)[:, None] * n[i]; p = p * .4 + (on(a) + on(b)) * .3      # the new corner lies on the round stone, not on its flat face
            v, n, K = np.r_[v, p], np.r_[n, q], np.r_[K, (K[a] + K[b]) / 2]; d_, s_, g_ = cut(p, q); D, S, G = np.r_[D, d_], np.r_[S, s_], np.r_[G, g_]
            M = mid[back]; many = (M >= 0).sum(1); new = [t[many == 0]]
            T, m3 = t[many == 3], M[many == 3]; new += [np.c_[T[:, 0], m3[:, 0], m3[:, 2]], np.c_[m3[:, 0], T[:, 1], m3[:, 1]], np.c_[m3[:, 2], m3[:, 1], T[:, 2]], m3]
            for r in range(3):
                T, m1 = np.roll(t, -r, 1), np.roll(M, -r, 1); o1 = (many == 1) & (m1[:, 0] >= 0); q, x = T[o1], m1[o1, 0]; new += [np.c_[q[:, 0], x, q[:, 2]], np.c_[x, q[:, 1], q[:, 2]]]
                o2 = (many == 2) & (m1[:, 2] < 0); q, x, y = T[o2], m1[o2, 0], m1[o2, 1]; new += [np.c_[x, q[:, 1], y], np.c_[q[:, 0], x, y], np.c_[q[:, 0], y, q[:, 2]]]
            t = np.concatenate(new)
        def turn(w):      # normals of the shape as it stands
            f = np.cross(w[t[:, 1]] - w[t[:, 0]], w[t[:, 2]] - w[t[:, 0]]); q = np.zeros_like(w); [np.add.at(q, t[:, k], f) for k in range(3)]; return q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-12)
        w = v + n * D[:, None]; q0, q1 = turn(v), turn(w); s = np.sign((q0 * n).sum(1).sum() or 1); n2 = n + (q1 - q0) * s * .8; n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-9
        new = s3(-D / .012)[:, None]; K = K.copy(); grey = K[:, :3] @ np.array([.3, .55, .15]); K[:, :3] += (grey[:, None] * BARE - K[:, :3]) * new * .75      # a break shows the bare stone: the olive film of the old tops went brown on every step that faces the warm light off the sand
        K[:, :3] *= 1 - .7 * S[:, None]; K[:, 3] *= 1 - .45 * S; out.append((w, n2, K, t))
    return out

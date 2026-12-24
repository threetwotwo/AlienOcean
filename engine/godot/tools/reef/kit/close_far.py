#!/usr/bin/env python3
"""close_far.py 0.3.0 (hero corals thread, 24 Dec 2026): a worn bush keeps its wear near the eye only. From its third far level on (about 12 m) the gaps between its branches close, a little more at
each level, until it is one soft cushion with its own outline; its dark stems are lifted toward the tips, and the mean brightness stays that of the level before, so nothing jumps where one hands over
to the next. Blind round 18: thinned levels of broken bushes read as "loose floating crumbs over a dark slab" at 9 to 13 m. (A whole bush's far levels are no cure: they are as open as a worn one's.)
The second level stays open: a small bush wears it from about 2 m, and closed it looked like chewing gum there (garden's lead, 24 Dec).
usage: close_far.py <worn piece without .glb> <out dir> <new name> [tips [warm]]      tips = share the pale ends come back toward the living colour (0.33)"""
import os, sys
import numpy as np, fast_simplification
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import measure
import coral_kit as K, kit_export as X
from hero_library import read
LUM = np.array([.2126, .7152, .0722]); LIFT = .55; GAP = {3: .070, 4: .105}; H = .006      # GAP = half the width of a gap that closes (m)

def area_mean(V, F, C): a = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); return (C[F].mean(1) * a[:, None]).sum(0) / a.sum()
def calm(C, tips, warm=0.): c = C[:, :3]; l = c @ LUM; live = np.median(c, 0); hi = np.percentile(l, 98); t = np.clip((l - live @ LUM) / (hi - live @ LUM + 1e-6), 0, 1)[:, None]; c = c - (c - live) * t * tips; return c * (1 - warm * t * [0, .45, 1])      # warm = how much blue the pale ends lose: in a shade lit by blue water a pale pink turned violet (blind round 19)

def solid(V, F):      # the piece as a block of little cubes, inside filled; its open underside is shut by a floor for as long as that takes
    a = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 2; g = np.random.default_rng(0); t = g.choice(len(F), int(a.sum() / H ** 2 * 12), p=a / a.sum()); b = g.dirichlet((1, 1, 1), len(t)); P = (V[F[t]] * b[:, :, None]).sum(1)
    lo = V.min(0) - .10; n = ((V.max(0) + .10 - lo) / H).astype(int) + 1; M = np.zeros(n, bool); M[tuple(((P - lo) / H).round().astype(int).T)] = 1; j = int(round(.10 / H)); M[:, j] |= ndimage.binary_fill_holes(M[:, j:j + 3].any(1)); return ndimage.binary_fill_holes(M), lo

def closed(M, lo, r): D = ndimage.distance_transform_edt(~M) * H < r; E = ndimage.distance_transform_edt(D) * H - r; E = ndimage.gaussian_filter(E, max(1.2, r / H * .22)); v, f, _, _ = measure.marching_cubes(E, 0, spacing=(H,) * 3); return v + lo, f[:, ::-1]

if __name__ == "__main__":
    worn, out, name = sys.argv[1:4]; tips = float(sys.argv[4]) if len(sys.argv) > 4 else 0.; warm = float(sys.argv[5]) if len(sys.argv) > 5 else 0.; os.makedirs(out, exist_ok=True)
    for l in range(5):
        q = "_l%d" % l if l else ""; V, F, N, C, uv, uv2 = read(worn + q + ".glb"); c = calm(C, tips, warm)
        if l == 0: V0, F0, c0, tree = V, F, c, cKDTree(V); M, lo = solid(V, F)
        if l == 2: mean = area_mean(V, F, c)
        if l > 2:
            v, f = closed(M, lo, GAP[l]); f = f if (v[f[:, 0]] * np.cross(v[f[:, 1]], v[f[:, 2]])).sum() > 0 else f[:, ::-1]; big = K.normals(v, f); T = cKDTree(v); V, F = fast_simplification.simplify(v.astype("f4"), f, target_count=len(F), agg=5)[:2]; V = V.astype(float); N = big[T.query(V, k=12)[1]].mean(1); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
            c = c0[tree.query(V, k=40)[1]].mean(1); y = c @ LUM; top = c[y >= np.percentile(y, 80)].mean(0); d = np.clip(1 - y / (top @ LUM), 0, 1)[:, None]; c = c + (top - c) * LIFT * d; c = np.clip(c * (mean @ LUM) / (area_mean(V, F, c) @ LUM), 0, 1); uv = uv2 = None
        X.glb(os.path.join(out, name + q + ".glb"), name + q, V, F, N, c, None, uv, uv2); print(name + q, len(F), (area_mean(V, F, c) @ LUM).round(3))

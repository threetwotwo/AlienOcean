#!/usr/bin/env python3
"""bed_carve.py 0.2.0 (rock cast, 28 Dec 2026): a plan of the ground (heights) becomes a bed of worn, layered stone.

Gary, 28 Dec 2026: "Can the ground beneath the corral trees be more layered, since corral only grows on rocks, the surface should reflect that. In the middle, grandmother sits on the largest rock. Unify its roots to the rock bed", and on an arch with straight joints: "too angular", "Avoid such shapes for rocks."
THE PLAN IS THE SHAPE (Gary, 28 Dec, on 0.1.0, which laid beds of its own across the plan's: "Somehow the layered rock in the coal tree thread looks better", "Better framing perhaps"): every bed is one long quiet line with a calm flat top, at the plan's own steps. The carving only makes it stone: a shallow slot eaten in over each step's foot, round lips, few worn joints, grain at hand size.
So nothing here is straight or square.
Where a root lies on the stone the plan stays as it is (KEEP m round it): the roots are grown over the plan and would float or drown.
usage: bed_carve.py <plan.npz: x0 y0 cell rock sand root bed0 (the bedding, heights) steps (m under it)> <out.npz> --box x0,x1,y0,y1 [--water 0,1: where the current comes from] [--cell .1] [--seed 1] [--under .34] [--furrow .08] [--gone .03] [--fallen 4]
THE WATER (--water, where it comes from) tells why a giant grows here (Gary, 28 Dec: "Each megaflora area should answer the question: What conditions enable for such a thing to grow"): the side that meets it is eaten deeper, most at the foot, and worn smooth; its lee keeps ledges, joints and what fell.
Out: "P","F" the skin (level metres), "N", and "top": the carved surface as heights in the plan's grid (nan outside the box), "soft": 0 ... 1 the eaten beds (for colour and moss), "shade": .2 ... 1.1
"""
import argparse, os, sys
import numpy as np
from numba import njit, prange
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from grid import vnoise, _h
KEEP = (0.15, 0.7)      # m from a root: nothing is carved, all is
DEEP = 1.6      # m the stone goes on under its own surface


@njit(cache=True)
def cells(x, y, s, wide):      # the two nearest of uneven, warped cells: distance to their border (m, about), which cell, a chance of its own
    x += 0.9 * vnoise(x / 2.6, y / 2.6, 0.3, s) + 0.25 * vnoise(x / 0.8, y / 0.8, 0.7, s + 1); y += 0.9 * vnoise(x / 2.6 + 9, y / 2.6, 0.3, s + 2) + 0.25 * vnoise(x / 0.8 + 5, y / 0.8, 0.7, s + 3)
    i0, j0 = int(np.floor(x / wide)), int(np.floor(y / wide)); a = b = 1e9; k = 0.0
    for i in range(i0 - 1, i0 + 2):
        for j in range(j0 - 1, j0 + 2):
            q = np.hypot((i + 0.15 + 0.7 * _h(i, j, 1, s)) * wide - x, (j + 0.15 + 0.7 * _h(i, j, 2, s)) * wide - y)
            if q < a: b = a; a = q; k = _h(i, j, 3, s)
            elif q < b: b = q
    return 0.5 * (b - a), k


@njit(cache=True)
def bed(t, T):      # t m under the bedding: which bed, how far down in it (0 its top, 1 its foot), how thick; under the last step the same row of steps goes on
    n = len(T) - 1; r = np.floor(t / T[n]); t = t - r * T[n]; k = 0
    while k < n - 1 and t >= T[k + 1]: k += 1
    return int(r) * n + k, (t - T[k]) / (T[k + 1] - T[k]), T[k + 1] - T[k]


@njit(cache=True)
def slot(f, d):      # the soft foot of a bed, a third of it high (a thin one: at least 20 cm, or its line is lost from afar): deepest near its floor, its roof the lip's round underside
    q = (1 - f) * d / max(0.38 * d, min(0.20, 0.6 * d)); return 0.0 if q >= 1 or q < 0 else (np.sqrt(1 - ((0.35 - q) / 0.35) ** 2) if q < 0.35 else 0.5 + 0.5 * np.cos(np.pi * (q - 0.35) / 0.65))


@njit(parallel=True, cache=True)
def field(H, B, S, K, G, U, T, x0, y0, z0, h, nz, s, under, furrow, gone):
    nx, ny = H.shape; F = np.empty((nx, ny, nz), np.float32); E = np.zeros((nx, ny, nz), np.float32)
    for i in prange(nx):
        for j in range(ny):
            x, y = x0 + i * h, y0 + j * h; k = K[i, j]; m = U[i, j]; top = H[i, j]; n, f, d = bed(B[i, j] - top, T)
            g = f * f * f * (f * (6 * f - 15) + 10); top -= k * d * (0.75 * (g - f))      # a tread flatter, a riser steeper than the plan's soft one
            e, c = cells(x + 13.7 * (n % 5), y - 9.1 * (n % 7), s, 4.5); top -= k * furrow * np.exp(-(e / 0.13) ** 2) * min(max(0.35 + 1.3 * vnoise(x / 5, y / 5, 0.1, s + 22), 0), 1)      # joints: old, shallow, not everywhere
            if c < gone: q = min(max((e - 0.05) / 0.4, 0), 1); top -= k * 0.34 * q * q * (3 - 2 * q)
            top += k * (1.0 - 0.4 * max(m, 0.0)) * (0.030 * vnoise(x / 0.9, y / 0.9, 0.5, s + 21) + 0.022 * vnoise(x / 0.35, y / 0.35, 0.5, s + 23))
            g = min(G[i, j], 3.0); flat = 1 / np.sqrt(1 + g * g); steep = min(max((g - 0.15) / 0.5, 0), 1); last = -999; cut = 0.0
            for l in range(nz):
                z = z0 + l * h; n, f, d = bed(B[i, j] - z, T); b = slot(f, d) * min(max((d - 0.16) / 0.26, 0.25), 1.0) * min(max(0.68 + 1.1 * vnoise(x / 8, y / 8, n * 1.7, s + 32), 0.10), 1.0)      # a thin bed's seam is faint and every seam comes and goes along its line: all alike were a stack of boards
                if n != last: last = n; e3, c3 = cells(x + 13.7 * _h(n, 1, 9, s) * 3, y + 13.7 * _h(n, 2, 9, s) * 3, s + 60, 3.5); cut = np.exp(-(e3 / 0.12) ** 2) * (1.0 if c3 > 0.45 else 0.2)      # each bed breaks in places of its own: joints right through read as masonry
                w = under * (1 + 0.3 * m) * b * (0.7 + 0.3 * min(d / 0.5, 1.0)) + 1.8 * furrow * cut + (1.0 - 0.5 * max(m, 0.0)) * (0.045 * vnoise(x / 0.8, y / 0.8, z / 0.22, s + 33) + 0.03 * vnoise(x / 0.33, y / 0.33, z / 0.12, s + 34)); E[i, j, l] = b; F[i, j, l] = (top - z) * flat - k * steep * w
    return F, E


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('plan'); ap.add_argument('out'); ap.add_argument('--box', required=True)
    for n, v in (('water', '0,1'), ('cell', .1), ('seed', 1), ('under', .34), ('furrow', .08), ('gone', .03), ('fallen', 4)): ap.add_argument('--' + n, type=type(v), default=v)
    a = ap.parse_args(); z = np.load(a.plan); c = float(z['cell']); X0, X1, Y0, Y1 = map(float, a.box.split(',')); h = a.cell; x = np.arange(X0, X1, h); y = np.arange(Y0, Y1, h); I = (y[:, None] - float(z['y0'])) / c, (x[None] - float(z['x0'])) / c
    at = lambda q, o=1: nd.map_coordinates(q.astype(np.float32), np.broadcast_arrays(*I), order=o, mode='nearest').T
    H, S, B = at(z['rock']), at(z['sand']), at(z['bed0']); d = nd.distance_transform_edt(~z['root']) * c; K = np.clip((at(d) - KEEP[0]) / (KEEP[1] - KEEP[0]), 0, 1); K = K * K * (3 - 2 * K)
    low = np.maximum(H, S - 1.0); shown = H > S - 0.6; z0 = float(low[shown].min()) - 0.8; nz = int((float(H[shown].max()) + 0.8 - z0) / h) + 1; Hs = nd.gaussian_filter(H, 0.06 / h); G = np.hypot(*np.gradient(nd.gaussian_filter(H, 0.3 / h), h)); G = nd.maximum_filter(G, int(0.5 / h) | 1); G = nd.gaussian_filter(G, 0.25 / h)
    w = np.array([float(q) for q in a.water.split(',')]); w /= np.linalg.norm(w); g = np.gradient(nd.gaussian_filter(np.maximum(H, S), 1.2 / h), h); U = np.clip(-(g[0] * w[0] + g[1] * w[1]) / 0.35, -1, 1)      # 1: this side meets the current, -1: its lee
    F, E = field(np.maximum(Hs, z0 + 0.25).astype(np.float32), B.astype(np.float32), S.astype(np.float32), K.astype(np.float32), G.astype(np.float32), U.astype(np.float32), z['steps'].astype(float), X0, Y0, z0, h, nz, a.seed, a.under, a.furrow, a.gone)
    rng = np.random.default_rng(a.seed); lump = nd.gaussian_filter(rng.standard_normal(F.shape, 'f4'), 2.6); lump /= lump.std(); WARP = lambda w, g: lump[tuple(w)]; foot = (S > H) & (S - H < 3) & (nd.maximum_filter(np.maximum(H, S), int(2.6 / h)) - S > 1.0) & (nd.maximum_filter(H, 5) < S - .05) & (at(d) > 1.5) & (nd.minimum_filter(U, int(2 / h)) < -0.3); q = np.argwhere(foot); n = 0
    for p in (q[rng.permutation(len(q))[:a.fallen]] if len(q) else []):      # what came down: worn, sunk a third, most of them near a step's foot
        r = np.array([.80, .55, .26]) * rng.uniform(.5, 1.35); t = rng.uniform(0, np.pi); m = np.array([X0 + p[0] * h, Y0 + p[1] * h, S[tuple(p)] + r[2] * .25]); R = int(1.3 * r[0] / h) + 3; w = [slice(max(int((m[0] - X0) / h) - R, 0), int((m[0] - X0) / h) + R), slice(max(int((m[1] - Y0) / h) - R, 0), int((m[1] - Y0) / h) + R), slice(max(int((m[2] - z0) / h) - R, 0), int((m[2] - z0) / h) + R)]
        g = np.ogrid[tuple(slice(b.start, min(b.stop, F.shape[k])) for k, b in enumerate(w))]; u, v, o = X0 + g[0] * h - m[0], Y0 + g[1] * h - m[1], z0 + g[2] * h - m[2]; u, v = u * np.cos(t) + v * np.sin(t), v * np.cos(t) - u * np.sin(t); e = (1 - (np.abs(u / r[0]) ** 2.6 + np.abs(v / r[1]) ** 2.6 + np.abs((o + .15 * u) / r[2]) ** 2.6) ** (1 / 2.6)) * r[2] + .07 * WARP(w, g); F[tuple(w)] = np.maximum(F[tuple(w)], e.astype(np.float32)); n += 1
    F = nd.gaussian_filter(F, 0.55); F[[0, -1]] = np.minimum(F[[0, -1]], -h); F[:, [0, -1]] = np.minimum(F[:, [0, -1]], -h); F[..., 0] = np.where(True, -h, 0)
    lab, m = nd.label(F > 0); c0 = np.bincount(lab.ravel()); F[(c0[lab] < 0.05 / h ** 3) & (lab > 0)] = -h      # crumbs the wear left hanging
    from skimage.measure import marching_cubes
    P, T, _, _ = marching_cubes(F, 0.0); N = -np.stack([nd.map_coordinates(q, P.T, order=1) for q in np.gradient(nd.gaussian_filter(F, .6))], 1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; soft = nd.map_coordinates(E, P.T, order=1); shade = 1.0      # what of the open water a point sees, from how much stone lies round it at two sizes: this draws the beds' lines
    for wide, k in ((.16, 1.0), (.5, 1.1)): shade = shade - k * np.clip(nd.map_coordinates(nd.gaussian_filter((F > 0).astype(np.float32), wide / h, truncate=2.5), P.T, order=1) - .5, -.12, .45)
    shade = np.clip(shade, .3, 1.1)
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); T = T if (f * N[T[:, 0]]).sum() > 0 else T[:, ::-1]; P = P * h + [X0, Y0, z0]
    s = nd.map_coordinates(S, ((P[:, 0] - X0) / h, (P[:, 1] - Y0) / h), order=1, mode='nearest'); t = (P[:, 2] > s - 0.35)[T].any(1); u, i = np.unique(T[t], return_inverse=True); T = i.reshape(-1, 3); P, N, soft, shade = P[u], N[u], soft[u], shade[u]      # what the sand hides for good is not drawn
    solid = F > 0; L = F.shape[2] - 1 - np.argmax(solid[..., ::-1], 2); up = np.take_along_axis(F, np.minimum(L + 1, F.shape[2] - 1)[..., None], 2)[..., 0]; on = np.take_along_axis(F, L[..., None], 2)[..., 0]; top = np.where(solid.any(2), z0 + h * (L + np.clip(on / np.maximum(on - up, 1e-6), 0, 1)), np.nan)
    np.savez_compressed(a.out, P=P.astype('f4'), F=T.astype('i4'), N=N.astype('f4'), soft=soft.astype('f4'), shade=shade.astype('f4'), top=top.T.astype('f4'), tx0=X0, ty0=Y0, tcell=h); near = at(d) < .3; print('%d triangles, %d boulders; where roots lie the stone is %.0f mm off the plan (95 of 100)' % (len(T), n, 1000 * np.nanpercentile(np.abs(top - H)[near & (H > S)], 95)))


if __name__ == '__main__': main()

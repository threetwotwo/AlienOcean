#!/usr/bin/env python3
"""stone_in.py 0.1.0 (reef rock, 23 Dec 2026): a stone made elsewhere (one closed skin, a .glb with Y up) -> the field finish_head.py works on, so any
rock gets the reef rock's surface: the same shape in the same place, new mesh, maps, collision.
Every cell near the skin holds its true distance to the nearest triangle; inside or outside is read off the skin's crossings along a column.
usage: stone_in.py <stone.glb> <out.npz> <record.json> [--cell 0.015] [--seed 7]   then finish_head.py <out.npz> <record.json> <name> <out dir>
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grid as G


@njit(cache=True, fastmath=True)
def _near(a, b, c, p):
    """Squared distance from p to the triangle a b c (Ericson, Real-Time Collision Detection 5.1.5)."""
    ab, ac, ap = b - a, c - a, p - a; d1, d2 = np.dot(ab, ap), np.dot(ac, ap)
    if d1 <= 0 and d2 <= 0: q = a
    else:
        bp = p - b; d3, d4 = np.dot(ab, bp), np.dot(ac, bp); cp = p - c; d5, d6 = np.dot(ab, cp), np.dot(ac, cp); vc, vb, va = d1 * d4 - d3 * d2, d5 * d2 - d1 * d6, d3 * d6 - d5 * d4
        if d3 >= 0 and d4 <= d3: q = b
        elif vc <= 0 and d1 >= 0 and d3 <= 0: q = a + ab * (d1 / (d1 - d3))
        elif d6 >= 0 and d5 <= d6: q = c
        elif vb <= 0 and d2 >= 0 and d6 <= 0: q = a + ac * (d2 / (d2 - d6))
        elif va <= 0 and d4 - d3 >= 0 and d5 - d6 >= 0: q = b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
        else: s = 1 / (va + vb + vc); q = a + ab * (vb * s) + ac * (vc * s)
    q = p - q; return np.dot(q, q)


@njit(cache=True, fastmath=True)
def _shell(V, F, lo, h, n, band):
    d = np.full((n[0], n[1], n[2]), np.float32(band * band)); p = np.zeros(3)
    for t in range(len(F)):
        a, b, c = V[F[t, 0]], V[F[t, 1]], V[F[t, 2]]; i0 = np.zeros(3, np.int64); i1 = np.zeros(3, np.int64)
        for q in range(3): i0[q] = max(int(math.floor((min(a[q], b[q], c[q]) - band - lo[q]) / h)), 0); i1[q] = min(int(math.ceil((max(a[q], b[q], c[q]) + band - lo[q]) / h)) + 1, n[q])
        for i in range(i0[0], i1[0]):
            for j in range(i0[1], i1[1]):
                for k in range(i0[2], i1[2]):
                    p[0] = lo[0] + i * h; p[1] = lo[1] + j * h; p[2] = lo[2] + k * h; e = _near(a, b, c, p)
                    if e < d[i, j, k]: d[i, j, k] = e
    return np.sqrt(d)


@njit(cache=True, fastmath=True)
def _inside(V, F, lo, h, n):
    """How many times the skin wraps every cell, by its crossings along the cell's column (up = in, down = out). Columns are read a hair off the grid, so no ray runs along an edge."""
    w = np.zeros((n[0], n[1], n[2] + 1), np.int16); ex, ey = 0.0137 * h, 0.0219 * h
    for t in range(len(F)):
        a, b, c = V[F[t, 0]], V[F[t, 1]], V[F[t, 2]]; den = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if den == 0: continue
        for i in range(max(int((min(a[0], b[0], c[0]) - lo[0]) / h) - 1, 0), min(int((max(a[0], b[0], c[0]) - lo[0]) / h) + 2, n[0])):
            for j in range(max(int((min(a[1], b[1], c[1]) - lo[1]) / h) - 1, 0), min(int((max(a[1], b[1], c[1]) - lo[1]) / h) + 2, n[1])):
                x, y = lo[0] + i * h + ex, lo[1] + j * h + ey; u = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / den; v = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / den
                if u < 0 or v < 0 or u + v > 1: continue
                k = int(math.ceil((a[2] + u * (b[2] - a[2]) + v * (c[2] - a[2]) - lo[2]) / h)); w[i, j, min(max(k, 0), n[2])] += -1 if den > 0 else 1   # a face that looks up is where the rock ends
    for i in range(n[0]):
        for j in range(n[1]):
            for k in range(1, n[2] + 1): w[i, j, k] += w[i, j, k - 1]
    return w[:, :, :-1]


def field(V, F, h, pad=6, band=None):
    band = band or 3 * h; lo = np.floor(V.min(0) / h - pad) * h; n = np.ceil((V.max(0) - lo) / h).astype(int) + pad; d = _shell(V, F, lo, h, n, band); w = _inside(V, F, lo, h, n)
    return G.redistance(np.where(w > 0, d, -d).astype(np.float32), h, 0.4), lo, w


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('stone', 'out', 'rec')]; ap.add_argument('--cell', type=float, default=0.015); ap.add_argument('--seed', type=int, default=7); a = ap.parse_args(); t0 = time.time()
    import trimesh
    m = trimesh.load(a.stone, force='mesh', process=False); m.merge_vertices(merge_norm=True, merge_tex=True); v = np.asarray(m.vertices, float); V = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1); F = np.asarray(m.faces, np.int64)
    d, lo, w = field(V, F, a.cell); own = np.zeros(d.shape, np.int32)
    np.savez_compressed(a.out, d=d, lo=lo, h=a.cell, owner=own, young=np.zeros(d.shape, np.float32)); json.dump(dict(seed=a.seed, stone=os.path.basename(a.stone)), open(a.rec, 'w'))
    P = V[::max(1, len(V) // 20000)]; e = np.abs(G.sample(d, ((P - lo) / a.cell).astype(np.float32))); print('%s: %s cells, wraps %d..%d, volume %.2f m3 (skin says %.2f), old skin lies %.1f mm (p95) from the field, %.1f s' % (os.path.basename(a.stone), d.shape, w.min(), w.max(), (d > 0).sum() * a.cell ** 3, m.volume, 1000 * np.percentile(e, 95), time.time() - t0))


if __name__ == '__main__': main()

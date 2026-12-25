"""old_reef.py 0.2.0 (reef rock, 25 Dec 2026): what a reef stone is made of. A reef is not a boulder with a coat: it is old coral, one head grown over the
last, dead and closed over by the next life. (Two critics, 25 Dec: "blurry, cloudy stone with no carved form; corals sit on it instead of growing from it".)
0.1 set heads and tables on the stone one by one: turtle shells and biscuits on a boulder. Here the whole face is the frame:
  heads   old massive corals shoulder to shoulder, an arm wide, each with smaller ones on it down to a palm; round to the light, a deep narrow joint between.
  steps   on steep faces they grew out in tiers: a lip, and shade under it; no tier runs far, none runs level.
  bores   where three heads meet the frame stayed open: a hollow.
Some parts of a face stay at rest. It is quieter right at a living coral's foot; stone_seats.py then moves each coral with the face it stands on.
Record key `old`: {"deep": height of the frame (m as it stands, 0.16), "size": the stone's own metres to one metre as it stands in the place}.
"""
import math
import numpy as np
from numba import njit, prange
from grid import vnoise, _h, at, blur


@njit(parallel=True, cache=True)
def _room(C, lo, g, n):
    """How far (m) each block of space is from the nearest living coral's own foot."""
    o = np.empty((n[0], n[1], n[2]), np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                m = 9.0; x, y, z = lo[0] + i * g, lo[1] + j * g, lo[2] + k * g
                for q in range(len(C)): m = min(m, math.sqrt((x - C[q, 0]) ** 2 + (y - C[q, 1]) ** 2 + (z - C[q, 2]) ** 2) - 0.10 * C[q, 3])
                o[i, j, k] = m
    return o


@njit(cache=True, fastmath=True)
def _s(x, a, b): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)


@njit(cache=True, fastmath=True)
def _cells(u, v, w, seed):
    """Distances to the three nearest points strewn one to a cell, and the nearest one's own number (0..1)."""
    i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); a = b = c = 9.0; o = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                t = (u - p - 0.5 - 0.9 * (_h(p, q, r, seed) - 0.5)) ** 2 + (v - q - 0.5 - 0.9 * (_h(p, q, r, seed + 1) - 0.5)) ** 2 + (w - r - 0.5 - 0.9 * (_h(p, q, r, seed + 2) - 0.5)) ** 2
                if t < a: c, b, a = b, a, t; o = _h(p, q, r, seed + 3)
                elif t < b: c, b = b, t
                elif t < c: c = t
    return math.sqrt(a), math.sqrt(b), math.sqrt(c), o


@njit(cache=True, fastmath=True)
def _head(u, v, w, seed):
    """One layer of heads: 0 in the joint .. 1 on the crown; the head's own number; how much three meet here."""
    a, b, c, o = _cells(u, v, w, seed); t = min((b - a) / 0.55, 1.0); r = math.sqrt(max(1 - (1 - t) ** 2, 0.0)); return (0.55 * r + 0.45 * max(1 - 1.1 * a * a, 0.0)) * (0.55 + 0.45 * o), o, _s(0.30 - (c - a), 0.0, 0.22)


@njit(parallel=True, cache=True, fastmath=True)
def _frame(d, soft, lo, h, room, rlo, g, size, deep, seed, sand):
    o = d.copy(); tone = np.zeros(d.shape, np.float32); nx, ny, nz = d.shape; band = 1.2 * deep * size + 2 * h
    for i in prange(2, nx - 2):
        for j in range(2, ny - 2):
            for k in range(2, nz - 2):
                if abs(d[i, j, k]) > band: continue
                gx, gy, gz = soft[i + 2, j, k] - soft[i - 2, j, k], soft[i, j + 2, k] - soft[i, j - 2, k], soft[i, j, k + 2] - soft[i, j, k - 2]; l = math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9; up = -gz / l
                c = d[i, j, k] / l; x, y, z = (lo[0] + i * h - c * gx) / size, (lo[1] + j * h - c * gy) / size, (lo[2] + k * h - c * gz) / size     # the place on the skin over or under this cell: a head is one body all through, no crumbs
                m = _s(at(room, (lo[0] + i * h - rlo[0]) / g, (lo[1] + j * h - rlo[1]) / g, (lo[2] + k * h - rlo[2]) / g) / size, -0.10, 0.08) * _s(up, -0.55, -0.1) * _s(z - sand / size, -0.25, 0.0)
                if m <= 0: continue
                f = 0.45; wx, wy, wz = vnoise(x / f, y / f, z / f, seed + 1), vnoise(x / f, y / f, z / f, seed + 2), vnoise(x / f, y / f, z / f, seed + 3); calm = 0.45 + 0.55 * _s(vnoise(x / 1.4, y / 1.4, z / 1.4, seed + 4) + 0.5 * vnoise(x / 0.7, y / 0.7, z / 0.7, seed + 5), -0.60, 0.0)
                steep = _s(0.80 - up, 0.0, 0.35); z2 = z - 0.55 * steep * d[i, j, k] / size     # a head on a wall hangs a little: round above, undercut below
                X, Y, Z = x + 0.10 * wx, y + 0.10 * wy, z2 + 0.10 * wz; A = 0.74; u, v, w = 0.36 * X + 0.48 * Y - 0.80 * Z, -0.80 * X + 0.60 * Y, 0.48 * X + 0.64 * Y + 0.60 * Z
                a, oa, ha = _head(u / A, v / A, w / A, seed + 10); b, ob, hb = _head(u / 0.31, v / 0.31, w / 0.31, seed + 20); c3, _, _ = _head(u / 0.13, v / 0.13, w / 0.13, seed + 30)
                q = (z2 + 0.16 * wx + 0.13 * x + 0.09 * y + 0.35 * vnoise(x / 1.6, y / 1.6, 0.0, seed + 6)) / 0.36; n = math.floor(q); t = q - n; run = _s(vnoise(x / 0.8 + 3.1 * n, y / 0.8, 7.7 * n, seed + 7), -0.15, 0.25)
                step = (_s(t, 0.05, 0.32) * (1 - 0.75 * _s(t, 0.42, 1.0)) - 0.35) * run * steep
                e = 0.85 * a + 0.42 * b * (0.45 + 0.55 * a) + 0.13 * c3 * (0.4 + 0.6 * b) + 0.60 * step - 0.55 * ha * (oa > 0.45) - 0.66; e = calm * e + (1 - calm) * (0.10 * b + 0.10 * c3)
                o[i, j, k] = d[i, j, k] + deep * size * m * e; tone[i, j, k] = m * calm * (0.65 * (2 * oa - 1) + 0.35 * (2 * ob - 1))
    return o, tone


def grow(d, lo, h, C, seed, deep=0.16, size=1.0, sand=0.0, log=print):
    """-> the stone's field with its frame, and each head's own tone (-1..1, 0 = the ground at rest)."""
    lo = np.asarray(lo, float); g = max(0.08 * size, 1.5 * h); room = _room(C, lo, g, np.ceil(np.array(d.shape) * h / g).astype(np.int64) + 2); o, tone = _frame(d.astype(np.float32), blur(blur(d.astype(np.float32), max(2, int(round(0.10 * size / h)))), max(2, int(round(0.07 * size / h)))), lo, h, room, lo, g, size, deep, seed + 4000, sand); o = blur(o, 1)
    log('old reef: %.0f %% of the skin taken in, %.0f cm out and %.0f cm in at most' % (100 * float((tone[np.abs(d) < 0.5 * h] != 0).mean()), 100 * float((o - d).max()), 100 * float((d - o).max()))); return o, tone

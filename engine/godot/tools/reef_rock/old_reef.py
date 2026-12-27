"""old_reef.py 0.3.0 (reef rock, 25 Dec 2026): what a reef stone is made of. A reef is not a boulder with a coat: it is old coral, one head grown over the
last, dead and closed over by the next life. (Two critics, 25 Dec: "blurry, cloudy stone with no carved form; corals sit on it instead of growing from it".)
0.1 set heads and tables on the stone one by one: turtle shells and biscuits on a boulder. 0.2 made every
head round, whole and alike: "a molar", "a potato", "dough". Here the whole face is the frame, and it is dead and worn:
  heads   old massive corals shoulder to shoulder, an arm wide, each with smaller ones on it down to a palm; round to the light, a deep narrow joint between.
  steps   on steep faces they grew out in tiers: a lip, and shade under it; no tier runs far, none runs level.
  bores   where three heads meet the frame stayed open: a hollow.
Some parts of a face stay at rest. It is quieter right at a living coral's foot; stone_seats.py then moves each coral with the face it stands on.
Record key `old`: {"deep": height of the frame (m as it stands, 0.16), "size": the stone's own metres to one metre as it stands in the place, "steps": 1, 1.5 or more for a low dome: ledges on its gentle sides too, "soft": share of a last soft pass, .8 (0 keeps a freshly broken edge; it took 3 cm off every one)}.
"""
import math
import numpy as np
from numba import njit, prange
from grid import vnoise, _h, at, blur

MIX = 0.80   # how much a last soft pass takes off the hard edges: a sliver thinner than a cell cannot be closed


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
    """Distances to the three nearest points strewn one to a cell, the nearest one's own number (0..1), and where this place lies on it."""
    i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); a = b = c = 9.0; o = x = y = z = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                e, f, g = u - p - 0.5 - 0.9 * (_h(p, q, r, seed) - 0.5), v - q - 0.5 - 0.9 * (_h(p, q, r, seed + 1) - 0.5), w - r - 0.5 - 0.9 * (_h(p, q, r, seed + 2) - 0.5); t = e * e + f * f + g * g
                if t < a: c, b, a = b, a, t; o = _h(p, q, r, seed + 3); x, y, z = e, f, g
                elif t < b: c, b = b, t
                elif t < c: c = t
    return math.sqrt(a), math.sqrt(b), math.sqrt(c), o, x, y, z


@njit(cache=True, fastmath=True)
def _head(u, v, w, seed, dead):
    """One layer of heads: 0 in the joint .. 1 on the crown; the head's own number; how much three meet here. Old heads die from the top: `dead` of them end in a flat, worn
    crown, and here and there a flank has broken off along a plane; there the edge is hard."""
    a, b, c, o, x, y, z = _cells(u, v, w, seed); t = min((b - a) / 0.55, 1.0); r = math.sqrt(max(1 - (1 - t) ** 2, 0.0)); r += (1 - r) * 0.80 * _s(vnoise(0.8 * u, 0.8 * v, 0.8 * w, seed + 6) + 0.4 * vnoise(2.1 * u, 2.1 * v, 2.1 * w, seed + 7), -0.25, 0.25)     # many joints grew shut: an open one never runs all round a head
    e = (0.55 * r + 0.45 * max(1 - 1.1 * a * a, 0.0)) * (0.55 + 0.45 * o)
    k = int(o * 1e6); p, q = _h(k, 1, 2, seed), _h(k, 3, 4, seed)
    if p < dead: e = min(e, (0.36 + 0.24 * q) * (0.55 + 0.45 * o) + 0.22 * (x * (2 * _h(k, 5, 6, seed) - 1) + y * (2 * _h(k, 7, 8, seed) - 1)) + 0.05 * vnoise(5 * u, 5 * v, 5 * w, seed + 9))
    if _h(k, 9, 1, seed) < 0.60:   # a broken flank: a plane of any lie through the outer half of the head
        g, h, l = 2 * _h(k, 2, 9, seed) - 1, 2 * _h(k, 4, 9, seed) - 1, 2 * _h(k, 6, 9, seed) - 1; n = math.sqrt(g * g + h * h + l * l) + 1e-6; e = min(e, 0.10 + 2.6 * (0.24 + 0.10 * q - (x * g + y * h + z * l) / n) + 0.06 * vnoise(4 * u, 4 * v, 4 * w, seed + 8))
    return max(e, 0.0), o, _s(0.30 - (c - a), 0.0, 0.22)


@njit(parallel=True, cache=True, fastmath=True)
def _frame(d, soft, lo, h, room, rlo, g, size, deep, seed, sand, steps):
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
                steep = _s(0.80 + 0.17 * min(2 * (steps - 1), 1.0) - up, 0.0, 0.35 - 0.20 * min(2 * (steps - 1), 1.0)); z2 = z - 0.55 * steep * d[i, j, k] / size     # a head on a wall hangs a little: round above, undercut below
                X, Y, Z = x + 0.10 * wx, y + 0.10 * wy, z2 + 0.10 * wz; A = 0.74; u, v, w = 0.36 * X + 0.48 * Y - 0.80 * Z, -0.80 * X + 0.60 * Y, 0.48 * X + 0.64 * Y + 0.60 * Z
                sel = _s(vnoise(x / 1.1, y / 1.1, z / 1.1, seed + 13), -0.12, 0.12); a, oa, ha = _head(u / A, v / A, w / A, seed + 10, 0.80)
                if sel > 0: a2, o2, h2 = _head(u / 1.25, v / 1.25, w / 1.25, seed + 40, 0.80); a += (1.15 * a2 - a) * sel; oa += (0.5 + 0.5 * o2 - oa) * sel; ha *= 1 - sel      # here and there one more than an arm wide, or the lumps are all alike, like knuckles
                b, ob, hb = _head(u / 0.33, v / 0.33, w / 0.33, seed + 20, 0.60); c3, oc, _ = _head(u / 0.14, v / 0.14, w / 0.14, seed + 30, 0.3)
                big = _s(oa, 0.34, 0.50); mid = _s(vnoise(x / 0.9, y / 0.9, z / 0.9, seed + 12), -0.35, 0.10)      # sizes: where no large head stands middle ones took the room, and between those many small ones
                q = (z2 + 0.16 * wx + 0.13 * x + 0.09 * y + 0.35 * vnoise(x / 1.6, y / 1.6, 0.0, seed + 6)) / 0.36; n = math.floor(q); t = q - n; run = _s(vnoise(x / 0.8 + 3.1 * n, y / 0.8, 7.7 * n, seed + 7), -0.15, 0.25)
                step = (_s(t, 0.05, 0.32) * (1 - 0.75 * _s(t, 0.42, 1.0)) - 0.35) * run * steep
                worn = 0.5 - abs(vnoise(x / 0.24, y / 0.24, z / 0.24, seed + 14)) + 0.5 * (0.5 - abs(vnoise(x / 0.12, y / 0.12, z / 0.12, seed + 15)))
                e = big * (0.95 * a + 0.16 * b + 0.07 * c3) + (1 - big) * (0.22 * a + mid * (0.52 * b + 0.10 * c3) + (1 - mid) * (0.14 * b + 0.30 * c3)) + 0.60 * steps * step - 0.55 * ha * (oa > 0.45) - 0.52 * big - 0.40 * (1 - big) + 0.16 * worn; e = calm * e + (1 - calm) * (0.10 * b + 0.14 * c3); e = 0.85 * math.tanh(e / 0.85)     # never farther than the field knows its distance, or crumbs float round the stone
                o[i, j, k] = d[i, j, k] + deep * size * m * e; tone[i, j, k] = m * calm * (0.5 * (2 * oa - 1) + 0.3 * (2 * ob - 1) + 0.2 * (2 * oc - 1))
    return o, tone


@njit(parallel=True, cache=True, fastmath=True)
def grain(P, size, seed, px, only_h):
    """What time does to such a face, finer than its form: (height in the stone's metres | how deep in a pit 0..1, mottling -1..1). Pits from a finger to a palm wide, in
    swarms, no two alike; between them a dead, crumbling crust."""
    O = np.zeros((len(P), 1 if only_h else 3), np.float32)
    for i in prange(len(P)):
        x, y, z = P[i] / size; p = px / size; s = 0.0; f = 0.085
        for o in range(5):
            if f < 2.2 * p: break
            s += (0.5 - abs(vnoise(x / f, y / f, z / f, seed + 200 + o))) * f; f *= 0.5
        pit = 0.0; rag = _s(vnoise(x / 0.45, y / 0.45, z / 0.45, seed + 210) + 0.6 * vnoise(x / 0.16, y / 0.16, z / 0.16, seed + 211), -0.35, 0.45)
        for n, a in enumerate((0.115, 0.060, 0.032, 0.017)):
            if a < 4 * p: break
            wx = 0.25 * vnoise(2 * x / a, 2 * y / a, 2 * z / a, seed + 215 + n); u, v, w = 0.36 * x + 0.48 * y - 0.80 * z, -0.80 * x + 0.60 * y, 0.48 * x + 0.64 * y + 0.60 * z; d, _, _, k, _, _, _ = _cells(u / a + wx, v / a + wx, w / a, seed + 220 + 5 * n); r = 0.12 + 0.34 * k
            if k > 0.35: t = _s(1 - d / r, 0.0, 0.65); pit = max(pit, t * (0.4 + 0.6 * rag)); s -= 0.30 * a * r / 0.46 * t * (0.35 + 0.65 * rag)
        O[i, 0] = size * (0.30 + 0.70 * rag) * s * 0.55
        if only_h: continue
        O[i, 1] = pit; O[i, 2] = 0.50 * vnoise(x / 0.11, y / 0.11, z / 0.11, seed + 230) + 0.35 * vnoise(x / 0.045, y / 0.045, z / 0.045, seed + 231) + 0.30 * (2 * rag - 1)
    return O


def grow(d, lo, h, C, seed, deep=0.16, size=1.0, sand=0.0, steps=1.0, soft=MIX, log=print):
    """-> the stone's field with its frame, and each head's own tone (-1..1, 0 = the ground at rest)."""
    lo = np.asarray(lo, float); g = max(0.08 * size, 1.5 * h); room = _room(C, lo, g, np.ceil(np.array(d.shape) * h / g).astype(np.int64) + 2); o, tone = _frame(d.astype(np.float32), blur(blur(d.astype(np.float32), max(2, int(round(0.10 * size / h)))), max(2, int(round(0.07 * size / h)))), lo, h, room, lo, g, size, deep, seed + 4000, sand, steps); o = soft * blur(o, 1) + (1 - soft) * o
    log('old reef: %.0f %% of the skin taken in, %.0f cm out and %.0f cm in at most' % (100 * float((tone[np.abs(d) < 0.5 * h] != 0).mean()), 100 * float((o - d).max()), 100 * float((d - o).max()))); return o, tone

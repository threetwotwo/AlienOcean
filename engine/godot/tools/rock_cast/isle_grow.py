#!/usr/bin/env python3
"""isle_grow.py 0.3.0 (rock cast, 27 Dec 2026): one rock as big as an island, with relief on every side, made to stand mostly buried.

Gary, 27 Dec: "The rock I'm talking about is also almost like an island. Big. Reliefs. Buried."
A boulder shows itself whole, so its copies are found. An island never does: the sand covers most of it, and every depth, turn and tilt uncovers another part. So what counts is relief, everywhere and of every size.
It is made as such rock is made:
  1. BEDS    layers of uneven thickness, hard and soft ones in turn; two sets of joints cut them into blocks, and the joints jump a little from bed to bed. Every few blocks a master joint runs through all beds.
  2. WASTE   the sea takes blocks, one after the other: soft ones, those with many open faces, those on the weather side, those with nothing under them. What is left are cliffs, ledges, overhangs and terraces nobody drew.
  3. CLEFTS  the master joints open, wide enough to swim through; some end blind.
  4. BEND    the whole mass has been bent and sheared a little: no line in it is ruled.
  5. WEAR    corners round, old faces more than fresh ones; shells of all sizes come off; pans and pits are eaten where it lay bare; soft beds stand back.
Other rock of the same size comes out of the same steps, each from something real (record keys, all left out = the stepped island above):
  fins   the soft beds are eaten out nearly to the heart, the hard ones stay as plates: laid flat they are roofs and shelves, set on edge they are walls with lanes between them
  tubes  the sea has worn passages right through, along the joints: gates, whichever side is up
  hollow a great cave whose roof fell in: upright a bowl with one side open, on its side a vault
  relief, master, cleft   how much the height differs from block to block, how many joints stand open and how wide: a forest of towers
  hook   the whole mass lies along a curve: a spur that takes a bay in its arm
  shell  skins of this thickness (m) have come off its faces in plates, so that none is flat for long; edge = how ragged their edges are
  frail  nothing thinner than this is left (m): it broke off long ago, and what hung on it too
  cleave what sticks out breaks off along the rock's own joints and beds, [house walls, carts, tables] to 1000 m2 of skin: broad flat faces, ledges and hard edges that all run one way. split = how deep a piece reaches beside its length, crack = another number breaks it elsewhere.
         (Without it wear and shells leave knobs, and a knob on a big rock is a head, a trunk or a thumb: three blind critics, 27 Dec.) The breaks are found at 0.16 m, so a try at that size shows where they fall
  wear   how wide an edge has worn round (m, 0.26)
  heads  no beds at all: old coral heads grown into each other, large ones first, smaller ones on them wherever there was room; knob = how wide the youngest heads are (m)
Same record + seed = same bytes. Metres, Z = across the beds, middle = origin.

usage: isle_grow.py <record.json> <out.npz> [--cell 0.12]
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef_rock')]
import grid as G
from grid import vnoise, smin, _h
from cast_grow import chip, late, unit


def lines(rng, half, a, b):      # uneven distances from edge to edge
    x = [-half]
    while x[-1] < half: x.append(x[-1] + rng.uniform(a, b) * (1.7 if rng.random() < 0.18 else 1))
    x = np.array(x); return x - (x[0] + x[-1]) / 2


def beds(rng, half, thick, thin):      # a massive bed, then a packet of thin ones, and so on: cliffs and stairs in turn
    x = [-half]
    while x[-1] < half: x.append(x[-1] + rng.uniform(*thick)); [x.append(x[-1] + rng.uniform(*thin)) for _ in range(rng.integers(2, 5))]
    x = np.array(x); return x - (x[0] + x[-1]) / 2


def waste(r, rng):
    """-> the lines of both joint sets and of the beds, which blocks are left, how far each stands back."""
    S = np.array(r['size'], float) / 2; U, V, W = lines(rng, S[0], *r.get('joint', [1.3, 3.4])), lines(rng, S[1], *r.get('joint', [1.3, 3.4])), beds(rng, S[2], r.get('thick', [1.8, 3.6]), r.get('thin', [0.3, 0.9])); n = len(U) - 1, len(V) - 1, len(W) - 1
    c = lambda q: (q[1:] + q[:-1]) / 2; x, y, z = np.meshgrid(c(U), c(V), c(W), indexing='ij'); s = r['seed']; nz = lambda k, f, *p: np.array([vnoise(a * f + 7.7 * k, b * f, e * f, s + k) for a, b, e in zip(*(np.ravel(q) for q in p))]).reshape(np.shape(p[0]))
    y = y - S[1] * r.get('hook', 0) * (2.2 * (x / S[0]) ** 2 - 0.9); a = np.arctan2(y / S[1], x / S[0]); R = np.hypot(x / S[0], y / (S[1] * (0.55 if r.get('hook') else 1))) * (1 + 0.30 * nz(1, 1.0, 1.6 * np.cos(a), 1.6 * np.sin(a), 0 * a) + 0.12 * nz(2, 1.0, 4 * np.cos(a), 4 * np.sin(a), 0 * a))      # capes and bays
    crown = np.clip(1 - R ** 2.4, 0, 1) ** 0.42; hi = S[2] * crown * (0.72 + r.get('relief', 0.62) * nz(3, 0.13, x, y, 0 * x)); lo = -S[2] * crown * (0.78 + r.get('relief', 0.62) * nz(4, 0.11, x, y, 0 * x)); left = (z < hi) & (z > lo) & (R < 0.97); T = np.diff(W); big = T > 1.4; soft = np.where(big, rng.uniform(0, 0.25, n[2]), rng.uniform(0.25, 1.0, n[2])); lead = np.ix_((np.arange(n[0]) // 2) * 2, (np.arange(n[1]) // 2) * 2, np.arange(n[2])); share = lambda q: np.where(big[None, None, :], q[lead], q)      # a massive bed breaks in larger blocks
    if 'fins' in r:      # its share = how far out the soft beds still hold the plates together; every plate has a reach of its own
        g = np.random.default_rng(r['seed'] + 40); reach = np.where(big, g.uniform(0.72, 1.0, n[2]), 0)[None, None, :]; left &= np.where(big[None, None, :], R < reach, R < r['fins'] * (1 + 1.1 * nz(6, 0.12, x, y, 0 * x)))
    heart = (R < r.get('heart', 0) * (1 + 0.9 * nz(7, 0.12, x, y, z))) & (np.abs(z) < S[2] * r.get('root', 0.8)) & left; hold = nz(5, 0.17, x, y, z); lee = unit(r.get('lee', [1, 0.6, 0.2]))
    P = lambda q: np.pad(q, 1)
    for t in range(r.get('years', 9)):
        q = P(left).astype(int); side = 4 - (q[2:, 1:-1, 1:-1] + q[:-2, 1:-1, 1:-1] + q[1:-1, 2:, 1:-1] + q[1:-1, :-2, 1:-1]); under = q[1:-1, 1:-1, :-2]; over = 1 - q[1:-1, 1:-1, 2:]
        front = np.clip((q[:-2, 1:-1, 1:-1] - q[2:, 1:-1, 1:-1]) * lee[0] + (q[1:-1, :-2, 1:-1] - q[1:-1, 2:, 1:-1]) * lee[1] + 0.3, 0, 1)
        p = r.get('rate', 0.16) * (side / 3.0) ** 1.6 * (0.35 + 1.1 * soft) * np.clip(1.0 - 1.5 * hold, 0.1, 2.2) * (0.6 + 0.9 * front) + 0.05 * over * (side > 1) + 0.5 * (under == 0) * (side > 2)
        left &= (share(rng.random(n)) > np.where(big[None, None, :], share(p), p)) | heart
    back = share(0.95 * soft[None, None, :] * rng.uniform(0.3, 1.2, n) + (rng.random(n) < 0.3) * rng.uniform(0.1, 0.8, n))      # a soft bed stands back, a broken block more
    gap = lambda q, w: np.where(rng.random(len(q)) < r.get('master', 0.24), rng.uniform(*w, len(q)), 0)      # master joints: how wide each opens
    return U, V, W, left, back.astype(np.float32), gap(U, r.get('cleft', [0.35, 1.3])), gap(V, r.get('cleft', [0.35, 1.3])), rng.uniform(-0.45, 0.45, (n[2], 2))


@njit(cache=True, fastmath=True)
def slip(m, c, a, t, rough, s):
    e = rough * _h(m, c, a, s) ** 2; g = _h(m, c, a, s + 1) + 0.12; up = _h(m, c, a, s + 2)
    if g < 0.45 and (t > 0.35 + 0.5 * up) == (up < 0.65): e += 1.3 * rough * (0.4 + _h(m, c, a, s + 3))
    return e


@njit(parallel=True, cache=True, fastmath=True)
def field(lo, h, n, A, B, C, U, V, W, left, back, gu, gv, jump, bend, seed, half, rough, fault, root):
    """inside > 0: the union of the blocks that are left. Every block reaches 4 cm into its neighbour, so nothing is cut where nothing is open."""
    F = np.empty((n[0], n[1], n[2]), np.float32); nu, nv, nw = left.shape
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0, y0, z0 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h
                x = x0 + bend * vnoise(x0 * 0.13, y0 * 0.13, z0 * 0.13, seed) + 0.34 * vnoise(x0 * 0.38, y0 * 0.38, z0 * 0.38, seed + 3); y = y0 + bend * vnoise(x0 * 0.13 + 9, y0 * 0.13, z0 * 0.13, seed + 1) + 0.34 * vnoise(x0 * 0.38 + 4, y0 * 0.38, z0 * 0.38, seed + 4)
                z = z0 + 0.8 * bend * vnoise(x0 * 0.10, y0 * 0.10 + 9, z0 * 0.10, seed + 2) + 0.12 * vnoise(x0 * 0.6, y0 * 0.6 + 4, z0 * 0.6, seed + 5)
                for q in range(len(fault)):      # what lies past a fault has slipped along it: beds and joints break off there and go on higher or lower
                    if fault[q, 0] * x + fault[q, 1] * y + fault[q, 2] * z > fault[q, 3]: x += fault[q, 4]; y += fault[q, 5]; z += fault[q, 6]
                u, v, w = A[0] * x + A[1] * y + A[2] * z, B[0] * x + B[1] * y + B[2] * z, C[0] * x + C[1] * y + C[2] * z; kk = min(max(np.searchsorted(W, w) - 1, 0), nw - 1); best = -3.0
                for c in range(max(kk - 1, 0), min(kk + 2, nw)):
                    uu, vv = u - jump[c, 0], v - jump[c, 1]; ii = min(max(np.searchsorted(U, uu) - 1, 0), nu - 1); jj = min(max(np.searchsorted(V, vv) - 1, 0), nv - 1); dz = min(w - W[c], W[c + 1] - w) + 0.04
                    if dz < best: continue
                    for a in range(max(ii - 1, 0), min(ii + 2, nu)):
                        for b in range(max(jj - 1, 0), min(jj + 2, nv)):
                            if not left[a, b, c]: continue
                            q = back[a, b, c]; deep = min(max(2.2 * abs(w) / half - 0.55 - root + 0.9 * vnoise(uu * 0.16, vv * 0.16, w * 0.12, seed + 9), -0.2), 1.0)
                            tall = W[c + 1] - W[c]; e0 = e1 = e2 = e3 = 0.0      # the face itself is broken along small joints: a slip stands back over its whole height, and more above or below one break. (Pockets in a wall read as windows)
                            f0 = uu / 1.7 + 1.1 * vnoise(uu * 0.3, w * 0.10, 3.1 * c, seed + 12); f1 = vv / 1.7 + 1.1 * vnoise(vv * 0.3, w * 0.10, 3.1 * c, seed + 13); m0, m1 = int(math.floor(f0)), int(math.floor(f1)); t = (w - W[c]) / tall; ro = rough * min(max(0.75 + 1.5 * vnoise(uu * 0.17, vv * 0.17, w * 0.2, seed + 40), 0.12), 1.25)      # (and long stretches of it are plain)
                            e0, e1 = slip(m1, c, a, t, ro, seed + 14), slip(m1, c, a, t, ro, seed + 20); e2, e3 = slip(m0, c, b, t, ro, seed + 26), slip(m0, c, b, t, ro, seed + 32)
                            r0 = -0.04 if a > 0 and left[a - 1, b, c] else q + e0; r1 = -0.04 if a < nu - 1 and left[a + 1, b, c] else q + e1; s0 = -0.04 if b > 0 and left[a, b - 1, c] else q + e2; s1 = -0.04 if b < nv - 1 and left[a, b + 1, c] else q + e3
                            r0 = max(r0, 0.5 * gu[a] * deep if gu[a] > 0 else -1.0); r1 = max(r1, 0.5 * gu[a + 1] * deep if gu[a + 1] > 0 else -1.0); s0 = max(s0, 0.5 * gv[b] * deep if gv[b] > 0 else -1.0); s1 = max(s1, 0.5 * gv[b + 1] * deep if gv[b + 1] > 0 else -1.0)
                            f = min(uu - U[a] - r0, U[a + 1] - uu - r1); g = min(vv - V[b] - s0, V[b + 1] - vv - s1); best = max(best, min(min(f, g), dz))
                F[i, j, k] = best
    return F


@njit(cache=True, fastmath=True)
def cap(p0, p1, p2, S, s):      # deepest inside > 0 any of the passages: S rows = two ends, half width, half height
    x, y, z = p0 + 0.9 * vnoise(p0 * 0.16, p1 * 0.16, p2 * 0.16, s) + 0.25 * vnoise(p0 * 0.6, p1 * 0.6, p2 * 0.6, s + 3), p1 + 0.9 * vnoise(p0 * 0.16 + 5, p1 * 0.16, p2 * 0.16, s + 1) + 0.25 * vnoise(p0 * 0.6 + 5, p1 * 0.6, p2 * 0.6, s + 4), p2 + 0.6 * vnoise(p0 * 0.16, p1 * 0.16 + 5, p2 * 0.16, s + 2); b = -9.0
    for i in range(len(S)):
        q = S[i]; ax, ay, az = q[3] - q[0], q[4] - q[1], q[5] - q[2]; l = ax * ax + ay * ay + az * az; t = min(max(((x - q[0]) * ax + (y - q[1]) * ay + (z - q[2]) * az) / l, 0.0), 1.0); w = q[6] * (1 + 0.35 * math.sin(6.3 * t * q[8] + q[9]) + 0.5 * vnoise(p0 * 0.33 + 9 * i, p1 * 0.33, p2 * 0.20, s + 7)); dx, dy, dz = x - q[0] - t * ax, y - q[1] - t * ay, z - q[2] - t * az; f = dz * q[6] / q[7]; b = max(b, min(w - (abs(math.sqrt(dx * dx + dy * dy)) ** 3 + abs(f) ** 3) ** (1 / 3.0), 0.75 * w + dz))      # (a worn passage has a floor and a roof, not the round of a pipe)
    o = vnoise(p0 * 0.30 + 7, p1 * 0.30, p2 * 0.30, s + 8) + 0.45 * vnoise(p0 * 0.95, p1 * 0.95 + 7, p2 * 0.95, s + 9)
    return b + 0.35 * vnoise(p0 * 0.8, p1 * 0.8, p2 * 0.8 + 7, s + 10) + 0.38 * min(max(math.floor(4.0 * o + 0.4), 0), 2)      # (plates have come off its walls and roof as well)


@njit(parallel=True, cache=True, fastmath=True)
def carve(d, lo, h, S, s):
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if d[i, j, k] > -1.0: d[i, j, k] = min(d[i, j, k], -cap(lo[0] + i * h, lo[1] + j * h, lo[2] + k * h, S, s))


def passages(r, A, B, S):      # each runs from side to side, mostly along a joint, no two at one height
    g = np.random.default_rng(r['seed'] + 50); o = []
    for k in range(r.get('tubes', 0)): d = unit((A if k % 2 else B) * [1, 1, 0.3] + g.normal(0, 0.25, 3)); c = S * [*g.uniform(-0.5, 0.5, 2), 1.3 * ((k + 0.5) / r['tubes'] - 0.5) + g.uniform(-0.1, 0.1)]; L = 1.3 * max(S); w = g.uniform(*r.get('bore', [1.5, 2.8])); o.append([*(c - d * L), *(c + d * L), w, w * g.uniform(0.75, 1.25), g.uniform(1.5, 3.5), g.uniform(0, 6.3)])
    if 'hollow' in r: w = r['hollow'] * min(S[0], S[1]); c = S * [0.12, 0.1, 0.62]; o += [[*c, *(c + S * [0.3, 0.05, 0.9]), w, 1.15 * S[2], 0.5, 0], [*c, *(c + S * [1.4, 0.3, 0.2]), 0.62 * w, 0.8 * S[2], 0.5, 1]]
    return np.array(o, float)


@njit(cache=True, fastmath=True)
def shed(x, y, z, s, edge):      # rock loses its skin in plates, one, two or three deep, the edges sharp: how many here (0..3), and how far this place is from having lost one
    o = vnoise(x * 0.22 + 3, y * 0.22, z * 0.22, s + 11) + 0.45 * vnoise(x * 0.7, y * 0.7 + 3, z * 0.7, s + 12) + edge * vnoise(x * 2.3, y * 2.3 + 3, z * 2.3, s + 13); return min(max(math.floor(5.0 * o + 0.3), 0), 3), o


@njit(parallel=True, cache=True, fastmath=True)
def plates(d, lo, h, shell, s, edge):      # d = metres from the skin
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) < 1.15: q = shed(lo[0] + i * h, lo[1] + j * h, lo[2] + k * h, s, edge)[0]; d[i, j, k] -= shell * q * (0.7 + 0.6 * _h(int(q), 1, 2, s))


@njit(cache=True, fastmath=True)
def knobs(x, y, z, s):      # young heads that settled on the old ones, one in most cells, each a size of its own: 0..1, 1 = the top of one
    i, j, k = math.floor(x), math.floor(y), math.floor(z); b = 0.0
    for a in range(-1, 2):
        for c in range(-1, 2):
            for e in range(-1, 2):
                u, v, w = int(i + a), int(j + c), int(k + e); r = 0.75 * _h(u, v, w, s) ** 1.5
                if r > 0.2: q = (u + _h(u, v, w, s + 1) - x) ** 2 + (v + _h(u, v, w, s + 2) - y) ** 2 + (w + _h(u, v, w, s + 3) - z) ** 2; b = max(b, math.sqrt(max(r * r - q, 0.0)))
    return b


@njit(parallel=True, cache=True, fastmath=True)
def lumps(n, lo, h, Q, s, knob, shell, edge):      # heads run together where they met, with a seam
    F = np.full((n[0], n[1], n[2]), -3.0, np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                p0, p1, p2 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; x, y, z = p0 + 0.7 * vnoise(p0 * 0.2, p1 * 0.2, p2 * 0.2, s), p1 + 0.7 * vnoise(p0 * 0.2 + 5, p1 * 0.2, p2 * 0.2, s + 1), p2 + 0.7 * vnoise(p0 * 0.2, p1 * 0.2 + 5, p2 * 0.2, s + 2); a = b = -3.0
                for q in range(len(Q)):
                    u, v, w = (x - Q[q, 0]), (y - Q[q, 1]), (z - Q[q, 2]); e = Q[q, 3] - math.sqrt(u * u + v * v + w * w + (Q[q, 7] ** 2 - 1) * (u * Q[q, 4] + v * Q[q, 5] + w * Q[q, 6]) ** 2)
                    if e > a: b = a; a = e
                    elif e > b: b = e
                c = 0.5 + 0.5 * vnoise(p0 * 0.25, p1 * 0.25, p2 * 0.25 + 9, s + 6); g = 0.7 * c * math.exp(-(a - b) / 0.45) if b > -2.9 else 0.0; F[i, j, k] = a - (g if a < 1.5 else 0.0) + 0.30 * vnoise(p0 * 0.5, p1 * 0.5, p2 * 0.5, s + 8)
                if abs(a) < 2.0 and shell > 0:      # where a head lost none of its skins, young heads sit on it
                    lost, o = shed(p0, p1, p2, s, edge); F[i, j, k] -= shell * lost * (0.7 + 0.6 * _h(int(lost), 1, 2, s))
                    if knob > 0: F[i, j, k] += knob * knobs(p0 / knob, p1 / knob, p2 / knob, s + 20) * min(max(1.0 - 3.0 * o, 0.0), 1.0)
    return F


@njit(parallel=True, cache=True, fastmath=True)
def split(d, lo, h, M, Q, bend, s):
    """M = the three directions the rock splits in. Q rows: which of them, which way, where the new face lies, middle and half length of the piece along the other two, tilt along both. The piece past the face is gone, and what stays has corners."""
    o = d.copy()
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                v = o[i, j, k]
                if v < -1.1: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; e = bend * vnoise(x * 0.17, y * 0.17, z * 0.17, s); f = bend * vnoise(x * 0.17 + 5, y * 0.17, z * 0.17, s + 1); g = 0.10 * vnoise(x * 0.7, y * 0.7, z * 0.7, s + 2); c = (M[0, 0] * x + M[0, 1] * y + M[0, 2] * z + e, M[1, 0] * x + M[1, 1] * y + M[1, 2] * z + f, M[2, 0] * x + M[2, 1] * y + M[2, 2] * z + g)
                for q in range(len(Q)):
                    a = int(Q[q, 0]); p, r = c[(a + 1) % 3] - Q[q, 3], c[(a + 2) % 3] - Q[q, 4]; t = Q[q, 1] * (c[a] - Q[q, 2]) + Q[q, 7] * p + Q[q, 8] * r; w = min(Q[q, 5] - abs(p), Q[q, 6] - abs(r), Q[q, 9] - t)
                    if w > -0.4: v = min(v, -min(t, w))
                o[i, j, k] = v
    return o


def stout(d, h, w):
    """What the sea has left thinner than this (m) has broken off long ago: no strands, no needles; and a piece that only a strand held has gone with it."""
    from scipy.ndimage import distance_transform_edt as far, label
    deep = far(d > 0) * h
    for q in (0.5, 0.35, 0.25, 0.18):      # (but where such a strand carries a tenth of the rock or more, an arch on its leg, it is not cut)
        core = deep > q * w; L, m = label(core); n = np.bincount(L.ravel())[1:]
        if n.max() > 0.9 * n.sum(): break
    return np.minimum(d, (1.8 * q * w - far(L != np.argmax(n) + 1) * h).astype(np.float32))


def cleave(d, lo, h, M, r, rng, band):
    """What sticks out breaks off along the rock's own joints and beds: broad flat faces with hard edges that all run one way, instead of knobs. First pieces as large as a house wall, last ones as a table; so many of each to 1000 m2 of skin."""
    out = []
    for reach, many in zip((5.5, 3.2, 1.8), r['cleave']):
        s = np.argwhere(np.abs(d) < 0.6 * h); e = d - G.blur(d, max(2, round(0.30 * reach / h))); w = np.clip(e[s[:, 0], s[:, 1], s[:, 2]], 0, None) ** 2 + 1e-12; Q = []; many = round(many * len(s) * h * h / 1000)
        for _ in range(6 * many):
            if len(Q) == many: break
            p = s[rng.choice(len(s), p=w / w.sum())]; w = w * (1 - 0.7 * np.exp(-(((s - p) * h) ** 2).sum(1) / (0.4 * reach) ** 2)); c = M @ (lo + p * h); g = M @ unit(np.array(G.grad(d, *map(float, p), 0.25 * reach / h))); a = int(np.argmax(np.abs(g) * rng.uniform(0.6, 1.0, 3))); y = np.sign(g[a]); R = reach * rng.uniform(0.7, 1.3)
            if any(G.at(d, *map(float, p + y * M[a] * t * R / h)) > 0 for t in (0.25, 0.5, 0.75, 1.0, 1.3)): continue      # only where nothing stands before it
            b1, b2 = (a + 1) % 3, (a + 2) % 3; L = [R * (0.35 if b == 2 else 1.0) * rng.uniform(0.7, 1.2) for b in (b1, b2)]; Q.append([a, y, c[a] - y * R * rng.uniform(*r.get('split', [0.06, 0.16])), c[b1], c[b2], *L, *rng.normal(0, 0.07, 2), 1.5 * R]); w = w * (1 - np.exp(-(((s - p) * h) ** 2).sum(1) / (0.8 * R) ** 2))
        out.append(np.array(Q, float)); d = G.redistance(split(d, lo, h, M, out[-1], 0.5, r['seed'] + 400 + r.get('crack', 0)), h, band)
    return out


def heads(r, S, rng):
    """Old coral heads, each a round cushion on the one before: x y z r, the way it grew, how flat."""
    Q = []
    for k in range(r['heads']): a = rng.uniform(0, 2 * math.pi); q = math.sqrt(rng.uniform(0, 0.62)); Q.append([S[0] * q * math.cos(a), S[1] * q * math.sin(a), S[2] * rng.uniform(-0.45, 0.45), S[2] * rng.uniform(0.42, 0.75), *unit(rng.normal(size=3)), rng.uniform(1.3, 2.4)])
    for m, a, b in ((14 * r['heads'], 0.22, 0.42), (40 * r['heads'], 0.09, 0.2)):
        P = np.array(Q)
        for _ in range(m):
            q = P[rng.integers(len(P))]; g = unit(rng.normal(size=3)); c = q[:3] + g * q[3] / math.sqrt(1 + (q[7] ** 2 - 1) * (g @ q[4:7]) ** 2); w = S[2] * rng.uniform(a, b)
            if (np.abs(c) < S * 0.98).all(): Q.append([*(c - 0.55 * w * g), w, *unit(g + rng.normal(0, 0.35, 3)), rng.uniform(1.4, 2.6)])
    return np.array(Q)


def grow(r, h=0.12, log=print, raw=False):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); S = np.array(r['size'], float) / 2; U, V, W, left, back, gu, gv, jump = waste(r, rng); t = math.radians(r.get('turn', 12)); q = t + math.radians(r.get('between', 76)); ln = r.get('lean', 0.22); bend = r.get('bend', 1.1)
    A, B, C = unit([math.cos(t), math.sin(t), ln]), unit([math.cos(q), math.sin(q), -0.7 * ln]), unit([0.05, -0.04, 1]); ext = S * [1.12, 1.18, 1.0] + 1.2; n = np.ceil(2 * ext / h).astype(np.int64) + 1; lo = -ext; band = 1.2
    fl = []
    for k in range(r.get('faults', 3)): a = rng.uniform(0, 2 * math.pi); f = unit([math.cos(a), math.sin(a), rng.uniform(-0.9, 0.9)]); m = unit(np.cross(f, rng.normal(size=3))) * rng.uniform(0.6, 1.0) * r.get('throw', 1.3); fl.append([*f, rng.uniform(-0.45, 0.45) * S[1], *m])
    own = heads(r, S, rng) if 'heads' in r else None
    while True:      # room enough: a rock that reached the edge of its box was cut there as with a saw
        if 'heads' in r: d = lumps(n, lo, h, own, r['seed'] + 100, r.get('knob', 0.0), r.get('shell', 0.0), r.get('edge', 0.18))
        else: d = field(lo, h, n, A, B, C, U, V, W, left, back, gu, gv, jump, bend, r['seed'] + 100, S[2], r.get('rough', 0.55), np.array(fl or np.zeros((0, 7))), r.get('root', 0) if r.get('heart') else 0.0)
        out = np.array([(d[[2, -3]] > 0).any(), (d[:, [2, -3]] > 0).any(), (d[:, :, [2, -3]] > 0).any()])
        if not out.any(): break
        ext = ext + 2.0 * out; n = np.ceil(2 * ext / h).astype(np.int64) + 1; lo = -ext
    if 'tubes' in r or 'hollow' in r: carve(d, lo, h, passages(r, A, B, S), r['seed'] + 60)
    if r.get('frail'): d = stout(d, h, r['frail'])
    d = G.redistance(d, h, band)
    if r.get('shell') and 'heads' not in r: plates(d, lo, h, r['shell'], r['seed'] + 70, r.get('edge', 0.10)); d = G.redistance(d, h, band)      # (joints and beds alone leave faces as flat as a wall of a house)
    if r.get('cleave'):
        M = np.array([A, B, C])
        if raw: return d, lo
        c, l = (d, lo) if h > 0.15 else grow(r, 0.16, log, True)      # where it breaks is found on a coarse growth of the same rock, so it breaks there at every cell size
        for Q in cleave(c, l, max(h, 0.16), M, r, np.random.default_rng(r['seed'] + 90 + r.get('crack', 0)), band): d = G.redistance(split(d, lo, h, M, Q, 0.5, r['seed'] + 400 + r.get('crack', 0)), h, band)
        if r.get('frail'): d = G.redistance(stout(d, h, 0.5 * r['frail']), h, band)
    b1, b2 = G.blur(d, max(1, round(0.14 / h))), G.blur(d, max(2, round(0.45 / h)))
    # shells off what sticks out: few as large as a car, many as a hand cart
    e = d - b2; s = np.argwhere(np.abs(d) < 0.6 * h); w = np.clip(e[s[:, 0], s[:, 1], s[:, 2]] - 0.06, 0, None) ** 1.4 + 1e-12; Q = []
    for k in range(r.get('chips', 0 if 'cleave' in r else 160)):
        p = s[rng.choice(len(s), p=w / w.sum())]; g = unit(unit(np.array(G.grad(d, *map(float, p), 4.0))) + rng.normal(0, 0.35, 3)); big = r.get('chip', 1.5) * (k + 1) ** -0.35; Q.append([*(lo + p * h), *g, 0.30 * big, 2.0 * big]); w = w * (1 - np.exp(-(((s - p) * h) ** 2).sum(1) / (2.0 * big) ** 2))
    if Q: d = G.redistance(chip(d, lo, h, np.array(Q)), h, band)
    b1, b2 = G.blur(d, max(1, round(0.08 / h))), G.blur(d, max(2, round(r.get('wear', 0.26) / h))); k = r.get('coarse', 4.0)
    d = k * late(d / k, b1 / k, b2 / k, lo / k, h / k, r['seed'] + 200, r.get('bed', 0.42), C, r.get('open', 0.03), r.get('pit', 0.5), r.get('swell', 0.022)); d = G.redistance(d, h, 0.6)
    if h < 0.105: k = r.get('fine', 1.7); b1, b2 = G.blur(d, 1), G.blur(d, max(2, round(0.12 / h))); d = G.redistance(k * late(d / k, b1 / k, b2 / k, lo / k, h / k, r['seed'] + 300, 0.36, C, 0.03, 0.45, 0.016), h, 0.6)      # and the same once more, a hand wide
    d = 0.7 * d + 0.3 * G.blur(d, 1)
    from scipy import ndimage
    lab, m = ndimage.label(d > 0)
    if m > 1: c = np.bincount(lab.ravel()); c[0] = 0; d = np.where((lab > 0) & (lab != c.argmax()), -h, d)
    i = np.argwhere(d > 0); size = (i.max(0) - i.min(0)) * h; log('%s: %d of %d blocks left, %.1f x %.1f x %.1f m, %.0f m3, %.0f s' % (r.get('name', 'isle'), left.sum(), left.size, *size, len(i) * h ** 3, time.time() - t0)); return dict(d=d.astype(np.float32), lo=lo, h=h)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.12); a = ap.parse_args(); np.savez_compressed(a.out, **grow(json.load(open(a.record)), a.cell))


if __name__ == '__main__': main()

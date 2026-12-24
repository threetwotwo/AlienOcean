#!/usr/bin/env python3
"""stone_grow.py 0.2.0 (reef rock, 24 Dec 2026): grows a garden stone from its numbers (records/garden2.json: masses, box, cell, seed, beds) to one closed
skin, a .glb with Y up; stone_in.py and finish_head.py take it from there. Ported from the key frame's own rock.py, so without `rest` a stone comes out as in the picture.
`rest` (0..1): a hollow bed is worn where the water reaches it, not evenly all round. Without it every bed line runs level and equally deep round the
whole stone: a tall one reads as stacked pancakes, a low one as a pair of lips. The number is the share of the bed lines that is left plain rock; those
that stay fade out at their ends. It only ever fills, so what sits on the stone keeps its ground.
`shelf` and a share in a mass row (records/garden3.json): the mass is worn into broad shelves with an undercut below each; a row of kind 1 is a fallen block.
usage: stone_grow.py <records.json> <stone> <out.glb> [--rest 0.6] [--cell 0.05]
"""
import argparse, json, math, os, sys
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grid import vnoise, _h


@njit(cache=True, fastmath=True)
def fbm(x, y, z, s, o):
    a = 0.5; r = 0.0
    for i in range(o): r += a * vnoise(x, y, z, s + i * 17); x *= 2.03; y *= 2.03; z *= 2.03; a *= 0.5
    return r


@njit(cache=True, fastmath=True)
def smin(a, b, k): h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25


@njit(cache=True, fastmath=True)
def worley(x, y, z, s):
    i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z)); a = 9.0; b = 9.0; w = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                d = (x - p - _h(p, q, r, s)) ** 2 + (y - q - _h(p, q, r, s + 1)) ** 2 + (z - r - _h(p, q, r, s + 2)) ** 2
                if d < a: b = a; a = d; w = _h(p, q, r, s + 3)
                elif d < b: b = d
    return math.sqrt(a), math.sqrt(b), w


@njit(cache=True, fastmath=True)
def step(x, a, b): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)


@njit(cache=True, fastmath=True)
def shelves(x, y, z, seed, S):
    """A reef slope is a stair, because its beds do not wear alike: the hard top of a bed stands as a shelf, the soft foot of the bed above it is eaten back.
    Gives the height at which the mass's own outline is read here (one height for a whole face, so the face stands up and its top lies flat), and how far the
    rock is cut back: deep at the foot of a bed where the water works, less where it does not, and unevenly from joint block to joint block."""
    u = (z + S[4] * (0.8 * x + 0.6 * y) + 0.22 * S[0] * vnoise(x / (S[0] * 4), y / (S[0] * 4), 3.1, seed + 60)) / S[0]; m = math.floor(u); c = u - m; r = _h(int(m), 7, 1, seed + 61)
    up = 0.30 * c + 0.70 * step(c, 0.80, 1.0); zs = z + (m + up - u) * S[0]
    a, b, w = worley(x / S[2] + 0.4 * m, y / S[2], 0.5, seed + 62 + int(m)); w = (w - 0.5) * step(b - a, 0.0, 0.25) * step(c, 0.0, 0.12) * (1 - step(c, 0.86, 1.0))
    water = step(0.5 + 0.5 * vnoise(x / (S[2] * 1.3) + 5.0 * m, y / (S[2] * 1.3), 0.5, seed + 63), 0.25, 0.6)
    return zs, S[1] * (0.35 + 0.65 * water) * (0.7 + 0.6 * r) * (1 - step(c, 0.10, 0.46)) * step(c, 0.0, 0.07) + 2 * S[3] * w


@njit(cache=True, fastmath=True)
def block(x, y, z, p):
    a, b, g = math.radians(p[4]), math.radians(p[5]), math.radians(p[6]); x, y = math.cos(a) * x + math.sin(a) * y, math.cos(a) * y - math.sin(a) * x
    y, z = math.cos(b) * y + math.sin(b) * z, math.cos(b) * z - math.sin(b) * y; x, z = math.cos(g) * x + math.sin(g) * z, math.cos(g) * z - math.sin(g) * x
    qx, qy, qz = abs(x) - p[9] + p[7], abs(y) - p[10] + p[7], abs(z) - p[11] + p[7]
    d = math.sqrt(max(qx, 0.0) ** 2 + max(qy, 0.0) ** 2 + max(qz, 0.0) ** 2) + min(max(qx, qy, qz), 0.0) - p[7]
    old = 0.55 * x + 0.25 * y + 0.80 * z - 0.62 * (0.55 * p[9] + 0.25 * p[10] + 0.80 * p[11])   # the slanting face along which it once hung on: no block is a box
    return -smin(-d, -old, p[7])


@njit(parallel=True, cache=True, fastmath=True)
def field(lo, h, n, P, seed, bed, bedamp, warp, crack, csize, knob, ksize, rest, lines, shelf):
    """> 0 outside. P rows: kind, centre (3), turn, lean, tip, corner, share, radii (3), k = how softly it joins. Kind 0 = an ellipsoid (turn to corner unused;
    share = how far it is worn into shelves), 1 = a block that broke off: half sizes instead of radii, turned and leaned in degrees, its corners worn round. shelf = height of a shelf, depth of the undercut below it, width of a joint block, how far blocks stand out, dip."""
    F = np.empty((n[0], n[1], n[2]), np.float32); f = 1.0 / (6 * warp)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0, y0, z0 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h
                x = x0 + warp * vnoise(x0 * f, y0 * f, z0 * f, seed) + 0.4 * warp * vnoise(x0 * f * 2.3, y0 * f * 2.3, z0 * f * 2.3, seed + 3)
                y = y0 + warp * vnoise(x0 * f + 9, y0 * f, z0 * f, seed + 1) + 0.4 * warp * vnoise(x0 * f * 2.3 + 4, y0 * f * 2.3, z0 * f * 2.3, seed + 4)
                z = z0 + 0.5 * warp * vnoise(x0 * f, y0 * f + 9, z0 * f, seed + 2); d = 1e3; own = 1e3; join = 0.1; zs, cut = (shelves(x, y, z, seed, shelf) if shelf[0] > 0 else (z, 0.0))
                for q in range(len(P)):
                    p = P[q]
                    if p[0] == 1: own = min(own, block(0.2 * x + 0.8 * x0 - p[1], 0.2 * y + 0.8 * y0 - p[2], 0.2 * z + 0.8 * z0 - p[3], p)); join = p[12]; continue
                    qx, qy, qz = (x - p[1]) / p[9], (y - p[2]) / p[10], (z + p[8] * (zs - z) - p[3]) / p[11]; e = math.sqrt(qx * qx + qy * qy + qz * qz); e = (e - 1) * min(p[9], p[10], p[11]) * (0.6 + 0.4 * min(e, 2.0))
                    d = smin(d, e + p[8] * cut, p[12])
                if abs(d) < 4 * max(bedamp, knob, crack) + 4 * h:
                    zz = z0 + 0.35 * bed * fbm(x0 / (bed * 5), y0 / (bed * 5), 1.7, seed + 20, 2); u = zz / bed + 0.6 * vnoise(0.3, 0.7, zz / (bed * 3), seed + 21); m = int(math.floor(u)); c = u - m; w = _h(m, 3, 1, seed + 5)
                    s = min(c / 0.22, 1.0) * min((1 - c) / 0.12, 1.0); s = s * s * (3 - 2 * s); patch = 0.5 + 0.5 * vnoise(x0 / (bed * 4), y0 / (bed * 4), z0 / (bed * 3), seed + 22)
                    worn = bedamp * (1 - s * (0.55 + 0.75 * w)) * (0.35 + 0.9 * patch)
                    if rest > 0:   # each line between two beds has its own stretch where the water works on it
                        l = m if c < 0.5 else m + 1; g = 0.5 + 0.5 * vnoise(x0 / (bed * 2.6) + 7.3 * l, y0 / (bed * 2.6) - 4.1 * l, 0.37 * l, seed + 40 + 7 * lines) + 0.22 * (_h(l, 5, 2, seed + 41 + 7 * lines) - 0.5)
                        a = 0.18 + 0.64 * rest; go = step(g, a, a + 0.22); w0, w1 = _h(l - 1, 3, 1, seed + 5), _h(l, 3, 1, seed + 5); t = step(c if c < 0.5 else c - 1, -0.45, 0.45); face = 1 - (0.55 + 0.75 * (w0 + (w1 - w0) * t))   # plain rock: from one bed's face to the next without a line
                        worn = min(worn, go * worn + (1 - go) * bedamp * face * (0.35 + 0.9 * patch))
                    a, b, w2 = worley(x0 / csize + 3, y0 / csize, z0 / (csize * 0.8), seed + 6); d += worn + crack * math.exp(-((b - a) / 0.07) ** 2) * (0.3 + 0.9 * patch) - crack * 1.1 * (w2 - 0.5)
                    q0 = min(max(1.4 * vnoise(x0 / (ksize * 9), y0 / (ksize * 9), z0 / (ksize * 9), seed + 30) + 0.35, 0.0), 1.0); a, b, w3 = worley(x0 / ksize, y0 / ksize, z0 / ksize, seed + 7); d -= knob * q0 * max(0.0, 1 - 1.25 * a)
                    d += 0.35 * knob * fbm(x0 / ksize * 0.7, y0 / ksize * 0.7, z0 / ksize * 0.7, seed + 9, 3)
                F[i, j, k] = smin(d, own, join) if own < 1e3 else d   # a fallen block no longer carries the bed lines of the wall it came from
    return F


def grow(r, rest=0.0, cell=None):
    from skimage.measure import marching_cubes
    import trimesh
    h = cell or r['cell']; lo = np.array(r['lo'], float); n = np.ceil((np.array(r['hi']) - lo) / h).astype(int) + 1
    F = field(lo, h, n, np.array(r['masses'], float), r['seed'], *[r[k] for k in ('bed', 'bedamp', 'warp', 'crack', 'csize', 'knob', 'ksize')], rest, r.get('lines', 0), np.array(r.get('shelf', [0] * 5), float)); V, T, _, _ = marching_cubes(np.pad(F, 1, constant_values=5.0), 0.0); V = (V - 1) * h + lo
    if np.einsum('ij,ij->i', V[T[:, 0]], np.cross(V[T[:, 1]], V[T[:, 2]])).sum() < 0: T = T[:, ::-1]
    m = trimesh.Trimesh(np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1), T, process=False); C = m.split(only_watertight=False); big = max(len(c.faces) for c in C); return trimesh.util.concatenate([c for c in C if len(c.faces) > 0.01 * big]), F


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('records', 'stone', 'out')]; ap.add_argument('--rest', type=float); ap.add_argument('--cell', type=float); a = ap.parse_args(); r = json.load(open(a.records))[a.stone]
    m, _ = grow(r, r.get('rest', 0.0) if a.rest is None else a.rest, a.cell); m.export(a.out); print('%s: %d faces, closed %s, %.2f m3' % (a.stone, len(m.faces), m.is_watertight, m.volume))


if __name__ == '__main__': main()

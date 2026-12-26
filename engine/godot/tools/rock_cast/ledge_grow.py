#!/usr/bin/env python3
"""ledge_grow.py 0.2.0 (rock cast, 27 Dec 2026): the top of an old reef bed that comes up through the sand, so that what grows has rock to root on.

Gary, 26 Dec: "Corals are growing on the sand bed again n they aren't supposed to do?" Flat sheets laid on the sand failed nine times here (rug, puddle, pillow, slug): one outline at one height is something
that was put down. A ledge is the opposite, a thing that goes on below:
  1. BEDS    a few beds lie on each other and dip together. Each has an outline of its own, and the one below reaches farther: that is the stair, a hand or two high, a foot or two deep.
  2. JOINTS  an outline runs along two families of joints, in short straight pieces, with bays where blocks went; no edge is drawn freely.
  3. SEAMS   between two beds the soft one is washed out, deepest on the high side: the dark line that says rock from eight metres.
  4. BITS    a block or two of the same beds stands a hand away with sand between, a little lower and tipped.
  5. SAND    the low side dives under it. Its edge is where two surfaces cross, never an edge of the piece. Everything goes on a metre down.
  6. WEAR    chips, wear and pits are cast_grow.py's.
  7. FOOT    the last hand's breadth falls flatter, uneven, and a few crumbs of 5 to 15 cm lie where blocks broke: without them the outline on the sand is clean like a cut-out (garden thread, in the game).
The piece is written as it stands: z up, z = 0 the sand, the high side toward +x. Same record + seed = same bytes.

Record: {"seed", "tilt": dip in degrees, "out": m the top stands over the sand, "skew": joints from square (deg), "beds": [{"thick", "u": [low side, high side], "v": [from, to], "teeth": m a joint face may stand back or out, "step": m from joint to joint}] from the top down,
         "under": how deep a seam is washed out on the high side (m), "seam": how high it is, "runs": share of it that stayed shut (0..1), "bits": [{"toward": bearing (deg, 0 = the high side), "size": [u, v], "out": m over the sand, "gap", "tip": deg}], "gaps": [{"u", "v": a point of it, "wide", "turn", "beds": how many beds from the top (all), "from", "to", "sag": m the block past it has settled, "side": 1 or -1, which side that is}] joints that stand open,  "foot": how far it spreads at the sand (m), "crumbs": how many, "deep": m under the sand, and cast_grow.py's
         "round", "warp", "chips", "chip", "pit", "swell"}
usage: ledge_grow.py <record.json> <out.npz> [--cell 0.02]
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef_rock')]
import grid as G
from grid import vnoise, smin, smax
from cast_grow import chip, late, unit
C2 = 0.015      # cell of the outlines, m


def side(a, b, out, teeth, rng, step=0.5):
    """From a to b along one joint family, stepping in and out along the other: [(along, across), ...]."""
    n = max(1, int(round(abs(b - a) / step * rng.uniform(0.76, 1.24)))); t = np.sort(np.r_[0, (np.arange(1, n) + rng.uniform(-0.3, 0.3, n - 1)) / n, 1]); o = rng.normal(0, 1, n) * teeth
    if n > 2: o[rng.integers(1, n - 1)] -= 1.9 * teeth      # one bay a side at least
    r = []
    for i in range(n): r += [(a + (b - a) * t[i], out + o[i]), (a + (b - a) * t[i + 1], out + o[i])]
    return r


def outline(b, sk, rng):
    """One bed seen from above, corners in metres."""
    (u0, u1), (v0, v1), k, st = b['u'], b['v'], b.get('teeth', 0.10), b.get('step', 0.5); f = lambda sgn: 1 if sgn > 0 else -1
    p = [(y, x) for x, y in side(v0, v1, u1, k, rng, st)] + side(u1, u0, v1, k, rng, st) + [(u0 - (y - u0), x) for x, y in side(v1, v0, u0, k, rng, st)] + [(x, v0 - (y - v0)) for x, y in side(u0, u1, v0, k, rng, st)]; q = []
    for i in range(len(p)):      # some corners are off
        a, c, d = np.array(p[i - 1], float), np.array(p[i], float), np.array(p[(i + 1) % len(p)], float); e, g = np.linalg.norm(a - c), np.linalg.norm(d - c); w = rng.uniform(0.02, 0.22) if rng.random() < 0.75 else 0.015
        q += [c + (a - c) * min(w / max(e, 1e-6), 0.45), c + (d - c) * min(w * rng.uniform(0.5, 1.6) / max(g, 1e-6), 0.45)]
    q = np.array(q); s1, s2 = math.tan(math.radians(sk)), math.tan(math.radians(-0.4 * sk)); return np.stack([q[:, 0] + s1 * q[:, 1], q[:, 1] + s2 * q[:, 0]], 1)


def dist2(polys, lo, n, cuts=()):
    """Signed distance to the union of outlines, inside > 0."""
    from PIL import Image, ImageDraw
    from scipy.ndimage import distance_transform_edt as edt, gaussian_filter
    im = Image.new('L', (n[1] * 3, n[0] * 3), 0); d = ImageDraw.Draw(im)
    for p in polys: d.polygon([((v - lo[1]) / C2 * 3, (u - lo[0]) / C2 * 3) for u, v in p], fill=255)
    for p in cuts: d.polygon([((v - lo[1]) / C2 * 3, (u - lo[0]) / C2 * 3) for u, v in p], fill=0)
    m = np.asarray(im) > 127; return gaussian_filter(((edt(m) - edt(~m)) * C2 / 3)[1::3, 1::3], 0.8).astype(np.float32)


@njit(cache=True, fastmath=True)
def _s2(A, x, y):
    i, j = int(x), int(y)
    if i < 0 or j < 0 or i >= A.shape[0] - 1 or j >= A.shape[1] - 1: return -1.0
    a, b = x - i, y - j; return (1 - a) * ((1 - b) * A[i, j] + b * A[i, j + 1]) + a * ((1 - b) * A[i + 1, j] + b * A[i + 1, j + 1])


@njit(parallel=True, cache=True, fastmath=True)
def beds(lo, h, n, D, L, lo2, Z, R, off, warp, rad, under, u1, seed, sag, runs):
    """D[i]: outline of layer i (beds and seams), Z[i] = (top, bottom), L: 1 = a bed, 0 = a seam; R, off: from the piece's frame to the beds'."""
    F = np.empty((n[0], n[1], n[2]), np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0, y0, z0 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; f = 0.9
                a = warp * vnoise(x0 * f, y0 * f, z0 * f, seed) + 0.45 * warp * vnoise(x0 * 2.7, y0 * 2.7, z0 * 2.7, seed + 3); b = warp * vnoise(x0 * f + 9, y0 * f, z0 * f, seed + 1) + 0.45 * warp * vnoise(x0 * 2.7 + 4, y0 * 2.7, z0 * 2.7, seed + 4); c = 0.5 * warp * vnoise(x0 * 0.7, y0 * 0.7 + 9, z0 * 0.7, seed + 2) + 0.12 * warp * vnoise(x0 * 3.1, y0 * 3.1, z0 * 3.1, seed + 5)
                x, y, z = x0 + a, y0 + b, z0 + c - off; u = R[0, 0] * x + R[0, 1] * y + R[0, 2] * z; v = R[1, 0] * x + R[1, 1] * y + R[1, 2] * z; w = R[2, 0] * x + R[2, 1] * y + R[2, 2] * z; o = -9.0; sg = _s2(sag, (u - lo2[0]) / C2, (v - lo2[1]) / C2); w += sg if sg != -1.0 else 0.0
                for q in range(len(D)):
                    e = _s2(D[q], (u - lo2[0]) / C2, (v - lo2[1]) / C2)
                    if L[q]:      # a bed: its edge is worn round, more on top; its face is not quite upright
                        t = 0.022 * vnoise(u * 1.7, v * 1.7, q * 3.1, seed + 40 + q); m = smin(smin(e + 0.12 * min(Z[q, 0] - w, 0.4) - 0.02, Z[q, 0] + t - w, rad), w - Z[q, 1], 0.4 * rad); o = max(o, m)
                    else:      # a seam: what is left of the soft layer, washed out most on the high side
                        s = min(max((u - (u1[q] - 1.1)) / 1.1, 0.0), 1.0); g = under * (0.35 + 0.65 * s) * (0.75 + 0.5 * vnoise(u * 1.3, v * 1.3, 7.7 * q, seed + 60)) * (1 - runs * min(max(0.5 + 2.2 * vnoise(u * 0.55, v * 0.55, 5.1 * q, seed + 70), 0.0), 1.0)); m = min(e - max(g, 0.03), min(Z[q, 0] + 0.03 - w, w - Z[q, 1] + 0.03)); o = smax(o, m, 0.03)
                F[i, j, k] = o
    return F


@njit(parallel=True, cache=True, fastmath=True)
def _foot(d, lo, h, a, seed):
    o = d.copy()
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            x, y = lo[0] + i * h, lo[1] + j * h; m = min(max(0.75 + 0.9 * vnoise(x * 3.3, y * 3.3, 0.0, seed) + 0.5 * vnoise(x * 8, y * 8, 0.0, seed + 1), 0.05), 1.8)
            for k in range(d.shape[2]):
                t = min(max((0.13 - lo[2] - k * h) / 0.13, 0.0), 2.6); o[i, j, k] += a * m * t * (0.4 + 0.6 * min(t, 1.0))
    return o


def grow(r, h=0.02, log=print):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); B = r['beds']; sk = r.get('skew', 12); th = math.radians(r.get('tilt', 9)); seam = r.get('seam', 0.05); deep = r.get('deep', 1.0); rad = r.get('round', 0.04)
    lo2 = np.array([min(b['u'][0] for b in B), min(b['v'][0] for b in B)]) - 1.1; hi2 = np.array([max(b['u'][1] for b in B), max(b['v'][1] for b in B)]) + 1.1; n2 = np.ceil((hi2 - lo2) / C2).astype(int) + 1; D, L, Z, U = [], [], [], []; z = 0.0; P = [outline(b, sk, rng) for b in B]
    def slots(i):      # sand across the ledge, or a joint that opened in the upper beds only (`beds`: how many of them)
        o = []
        for k, g in enumerate(r.get('gaps', [])):
            q = np.random.default_rng(r['seed'] * 31 + k); a = math.radians(g.get('turn', 0)); w = g['wide'] / 2; e = np.array([math.cos(a), math.sin(a)]); m = np.array([-e[1], e[0]]); c = np.array([g.get('u', 0), g.get('v', 0)]); L2 = q.uniform(-0.35, 0.35, 9) * w; L3 = q.uniform(-0.35, 0.35, 9) * w + q.normal(0, 0.03, 9); s = np.linspace(-6, 6, 9) if g.get('from') is None else np.linspace(g['from'], g['to'], 9)
            if i < g.get('beds', 99): o.append([c + e * s[j] + m * (w + L2[j] + L3[j]) for j in range(9)] + [c + e * s[j] - m * (w + L2[j] - L3[j]) for j in range(8, -1, -1)])
        return o
    sag = np.zeros(n2, np.float32); gu, gv = np.meshgrid(lo2[0] + np.arange(n2[0]) * C2, lo2[1] + np.arange(n2[1]) * C2, indexing='ij')
    for g in r.get('gaps', []): a = math.radians(g.get('turn', 0)); sag += np.clip(0.5 + (-math.sin(a) * (gu - g.get('u', 0)) + math.cos(a) * (gv - g.get('v', 0))) * g.get('side', 1) / 0.05, 0, 1).astype(np.float32) * g.get('sag', 0)      # past the joint the block has settled (sag < 0: it was lifted)
    for i, b in enumerate(B):
        last = i == len(B) - 1; bot = z - b['thick'] if not last else -deep - 3.0; D.append(dist2([P[i]], lo2, n2, slots(i))); L.append(1); Z.append((z, bot)); U.append(b['u'][1])
        if not last: D.append(np.minimum(D[-1], dist2([P[i + 1]], lo2, n2, slots(i + 1)))); L.append(0); Z.append((bot, bot - seam)); U.append(b['u'][1]); z = bot - seam
    R = np.array([[math.cos(th), 0, math.sin(th)], [0, 1, 0], [-math.sin(th), 0, math.cos(th)]]); rows = R      # rows: the beds' u, v, w in the piece's frame, u rising toward +x
    ext = np.array([[c[0] * R[0, 0], c[1]] for p in P for c in p]); off = r['out'] - max(np.array([c[0], c[1], 0]) @ R[:, 2] for c in P[0]); lo = np.array([ext[:, 0].min() - 0.5, ext[:, 1].min() - 0.5, -deep - 0.3]); hi = np.array([ext[:, 0].max() + 0.5, ext[:, 1].max() + 0.5, r['out'] + 0.4])
    bits = []; free = np.max(D, 0)
    for b in r.get('bits', []):      # a block of the same bed beside it: pushed out along its bearing until sand lies between, sunk and tipped a little
        s = b['size']; q = dict(u=[-s[0] / 2, s[0] / 2], v=[-s[1] / 2, s[1] / 2], teeth=0.03); p = np.array(outline(q, sk, rng)); a = math.radians(b['toward']); e = np.array([math.cos(a), math.sin(a)]); f = np.concatenate([p, 0.5 * (p + np.roll(p, 1, 0))])
        for t in np.arange(0.4, 9, 0.02):
            j = np.clip(((f + e * t - lo2) / C2).astype(int), 0, n2 - 1)
            if free[j[:, 0], j[:, 1]].max() < -b.get('gap', 0.10): break
        c = e * t; bits.append((b, p, c)); w = np.array([c[0] * R[0, 0], c[1]]); lo[:2] = np.minimum(lo[:2], w + p.min(0) - 0.5); hi[:2] = np.maximum(hi[:2], w + p.max(0) + 0.5)
    n = np.ceil((hi - lo) / h).astype(np.int64) + 1; wp = r.get('warp', 0.05); F = beds(lo, h, n, np.array(D), np.array(L), lo2, np.array(Z), rows, off, wp, rad, r.get('under', 0.17), np.array(U), r['seed'] + 100, sag, r.get('runs', 0.0))
    for b, p, c in bits:
        l3 = p.min(0) - 0.8; m3 = np.ceil((p.max(0) + 0.8 - l3) / C2).astype(int) + 1; a = th + math.radians(b.get('tip', 0)); R3 = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]); at = np.array([c[0] * R[0, 0], c[1]])
        F = np.maximum(F, beds(lo - [*at, 0], h, n, np.array([dist2([p], l3, m3)]), np.array([1]), l3, np.array([(0.0, -deep - 3.0)]), R3, b['out'], wp, rad, 0.0, np.zeros(1), r['seed'] + 100, np.zeros((2, 2), np.float32), 0.0))
    d = G.redistance(F, h, 0.4); zz = lo[2] + np.arange(n[2]) * h; d = np.minimum(d, np.clip(zz + deep, -0.4, 0.4).astype(np.float32)[None, None])
    from scipy.ndimage import gaussian_filter, map_coordinates      # where a top runs out flat on the sand it goes under it at once: a sheet a finger high is cut into rags by the ripples and reads as spilt paint
    H = np.where((d > 0).any(2), zz[d.shape[2] - 1 - np.argmax((d > 0)[:, :, ::-1], 2)], -0.4); H = gaussian_filter(np.clip(H, -0.1, 0.3), 0.05 / h); t = np.clip((H - 0.01) / 0.07, 0, 1); dive = (0.20 * (1 - t * t * (3 - 2 * t))).astype(np.float32); i, j = np.meshgrid(np.arange(n[0]), np.arange(n[1]), indexing='ij')
    d = G.redistance(np.stack([map_coordinates(d, [i, j, k + dive / h], order=1, mode='nearest') for k in range(n[2])], 2).astype(np.float32), h, 0.4)
    ft = r.get('foot', 0.08)
    if ft: d = G.redistance(_foot(d, lo, h, ft, r['seed'] + 300), h, 0.4)
    lip = r.get('lip', 0.05); d = np.minimum(d, G.redistance(lip - 1e-4 + G.redistance(d - lip, h, 0.4), h, 0.4))
    e = d - G.blur(d, max(2, int(round(0.08 / h)))); s = np.argwhere(np.abs(d) < 0.6 * h); s = s[lo[2] + s[:, 2] * h > -0.25]; w = np.clip(e[s[:, 0], s[:, 1], s[:, 2]] - 0.022, 0, None) ** 1.5 + 1e-12; Q = []
    for q in range(r.get('chips', 30)):
        p = s[rng.choice(len(s), p=w / w.sum())]; g = unit(unit(np.array(G.grad(d, float(p[0]), float(p[1]), float(p[2]), 4.0))) + rng.normal(0, 0.35, 3)); big = 0.30 * (q + 1) ** -0.45 * r.get('chip', 0.8); Q.append([*(lo + p * h), *g, 0.28 * big, 2.0 * big]); w = w * (1 - np.exp(-(((s - p) * h) ** 2).sum(1) / (2.0 * big) ** 2))
    if Q: d = G.redistance(chip(d, lo, h, np.array(Q)), h, 0.4)
    s = np.argwhere((np.abs(d) < 0.6 * h) & (np.abs(zz)[None, None] < 0.6 * h)); K = []
    for q in range(r.get('crumbs', 7) if len(s) else 0):      # where the edge is broken most: near the corners of what shows
        p = lo + s[rng.integers(len(s))] * h; g = np.array(G.grad(d, *map(float, (p - lo) / h), 3.0)); g[2] = 0; g = unit(g); R = 0.085 * (q + 1) ** -0.35 * rng.uniform(0.75, 1.15); K.append((p + g * (R + rng.uniform(0.02, 0.20)) + [0, 0, R * rng.uniform(-0.25, 0.25)], R, rng.normal(size=(9, 3))))
    b1, b2 = G.blur(d, max(1, int(round(0.40 * rad / h)))), G.blur(d, max(2, int(round(1.2 * rad / h)))); d = late(d, b1, b2, lo, h, r['seed'] + 200, 0.5, rows[2], 0.0, r.get('pit', 0.6), r.get('swell', 0.010)); d = G.redistance(d, h, 0.4); d = 0.6 * d + 0.4 * G.blur(d, 1)
    for c, R, N in K:      # a crumb: nine planes round a middle, its edges worn
        a = np.maximum(((c - 1.6 * R - lo) / h).astype(int), 0); b = np.minimum(((c + 1.6 * R - lo) / h).astype(int) + 2, n); X = np.stack(np.meshgrid(*[lo[i] + np.arange(a[i], b[i]) * h - c[i] for i in range(3)], indexing='ij'), -1); N = N / np.linalg.norm(N, axis=1, keepdims=True); k = 14 / R
        f = -np.log(np.exp(k * (X @ N.T - R * (0.72 + 0.28 * np.abs(N[:, 0])))).sum(-1)) / k; w = tuple(slice(i, j) for i, j in zip(a, b)); d[w] = np.maximum(d[w], f)
    d = np.minimum(d, np.clip(zz + deep, -0.4, 0.4).astype(np.float32)[None, None])
    ii = np.argwhere((d > 0) & (zz[None, None] > 0)); e = lo + ii.min(0) * h, lo + ii.max(0) * h
    log('%s: over the sand %.2f x %.2f m, %.2f m out, %.0f s' % (r.get('name', 'ledge'), *(e[1] - e[0])[:2], e[1][2], time.time() - t0)); return dict(d=d.astype(np.float32), lo=lo, h=h)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.02); a = ap.parse_args(); np.savez_compressed(a.out, **grow(json.load(open(a.record)), a.cell))


if __name__ == '__main__': main()

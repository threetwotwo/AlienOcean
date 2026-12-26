#!/usr/bin/env python3
"""cast_grow.py 0.2.0 (rock cast, 27 Dec 2026): grows a rock that is finished on every side, so one piece can be laid, leaned, stood up or turned over.

A reef head (tools/reef_rock) has a foot, a top and an underside; turned over it shows the wrong faces. A stone that came off a ledge has none. So it is made as one is:
  1. LOOSE   it comes away along the planes the ledge was already cut by: two beds, two sets of joints, one fault. Those families run through everything that follows, so
             steps, spalls and cracks lie parallel to the big faces. That is what makes a rock read as rock and not as a lump.
  2. BREAK   its corners and edges snap off along planes of their own, few and large.
  3. STEP    blocks leave its flanks along the families: ledges, notches, overhangs, most on one side (`lee`), so no two sides are alike. Shallow ones leave the plain faces stepped by a hand.
  4. CHIP    shells of every size come off what sticks out.
  5. WEAR    what sticks out rounds, old faces more than fresh ones; hollows keep their edge.
  6. BEDS    here and there a line between two beds opens, in runs, never all round (0.1 cut on every joint: a stack of luggage).
  7. PITS    the sea eats scoops along bare edges, in swarms.
Same record + seed = same bytes. Metres; the piece's own frame, its middle is the origin. Nothing in it is an up or a down.

Record: {"seed", "size": [x, y, z], "skew": how far the families lean from square (deg), "breaks": corners snapped off, "bite": how much each takes (0..1), "steps", "deep": how deep a step cuts (share of the piece),
         "spalls": shallow ones, "lee": [x, y, z], "round": wear in m, "chips", "chip", "bed": distance of the bed lines, "open", "pit", "swell", "warp", "fault": [tilt deg, share kept] a slanting end, "top": thin sheets gone from the bed's surface,
         "given": cuts asked for by name}
usage: cast_grow.py <record.json> <out.npz> [--cell 0.02]
"""
import argparse, json, math, os, sys, time
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef_rock'))
import grid as G
from grid import vnoise, smin, smax, _h


def unit(v): v = np.asarray(v, float); return v / (np.linalg.norm(v) + 1e-12)


def cut(r, rng):
    """-> planes of the body (n, d, edge) and the wedges that left it: [[planes], ...]. Volumes are counted on points strewn through the rock, so a cut takes what it is told to."""
    S = np.array(r['size'], float) / 2; sk = math.radians(r.get('skew', 14)); rad = r.get('round', 0.06)
    tilt = lambda n, a: unit(n + a * rng.normal(size=3) * 0.6)
    F = [tilt(np.array([0, 0, 1.0]), 0.12), tilt(np.array([1.0, 0, 0]), math.tan(sk)), tilt(np.array([0, 1.0, 0]), math.tan(sk))]; lee = unit(r.get('lee', [1, 0.5, 0.4]))
    P = rng.uniform(-1.15, 1.15, (60000, 3)) * S; body = []
    def add(n, d, k): body.append((*n, d, k))
    for f, s in zip(F, (S[2], S[0], S[1])):
        for sg in (1, -1): n = tilt(sg * f, 0.05); add(n, s, rad * rng.uniform(0.5, 1.3))
    if 'fault' in r: t, keep = r['fault']; n = unit(np.array([math.cos(math.radians(t)), 0.25 * rng.normal(), math.sin(math.radians(t))])); q = P[np.all(P @ np.array(body)[:, :3].T < np.array(body)[:, 3], axis=1)]; add(n, float(np.quantile(q @ n, keep)), rad * 0.6)
    P = P[np.all(P @ np.array(body)[:, :3].T < np.array(body)[:, 3], axis=1)]; used = []; V0 = len(P)
    # corners and edges: where two or three families meet, the farthest out first
    cand = [np.array([a, b, c], float) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if abs(a) + abs(b) + abs(c) >= 2]; rng.shuffle(cand)
    for q in range(r.get('breaks', 6)):
        best = max(cand, key=lambda c: (min([1 - unit(c) @ u for u in used] or [1]) + 0.25 * rng.random() + 0.25 * unit(c) @ lee)); used.append(unit(best)); w = best[0] * F[1] / S[0] + best[1] * F[2] / S[1] + best[2] * F[0] / S[2]; n = tilt(unit(w), 0.30)
        d = float(np.quantile(P @ n, 1 - r.get('bite', 0.09) * rng.uniform(0.35, 1.5))); add(n, d, rad * rng.uniform(0.4, 1.6)); P = P[P @ n < d]
    W = []
    def take(N, D, lo_, hi_, edge):
        nonlocal P
        g = np.all([P @ n > d for n, d in zip(N, D)], axis=0); v = g.mean()
        if lo_ < v < hi_: W.append([(*n, d, edge) for n, d in zip(N, D)]); P = P[~g]; return True
        return False
    def side(i): return F[i] * (1 if rng.random() < 0.5 + 0.38 * np.sign(F[i] @ lee) * min(1, 2 * abs(F[i] @ lee)) else -1)
    def depth(n, share): t = P @ n; return float(t.max() - share * (t.max() - t.min()))
    for w in r.get('given', []): N = [tilt(F[abs(i) - 1] * np.sign(i), 0.05) for i, _ in w]; take(N, [depth(n, q) for n, (_, q) in zip(N, w)], 0.001, 0.5, rad * 0.4)      # cuts the record asks for: [[family 1 z, 2 x, 3 y with its sign, share], ...]
    dp = r.get('deep', 0.24)
    def steps(count, first, lo_, hi_, edge):
        for q in range(count):      # a block leaves an edge and takes the whole length of it, or most: a box out of the middle of a face is a window, and a window is what people know a stone by
            for _ in range(40):
                k = list(rng.permutation(3)[:2]); N = [tilt(side(i), 0.07) for i in k]; D = [depth(N[0], first()), depth(N[1], rng.uniform(0.6, 1.3) * dp if edge > 0.3 else rng.uniform(0.25, 0.75))]
                if rng.random() < 0.6: m = [i for i in range(3) if i not in k][0]; n = unit(tilt(side(m), 0.05) + 0.35 * N[0] + 0.25 * N[1]); N.append(n); D.append(depth(n, rng.uniform(0.55, 0.85)))      # it ends in a slanting break, never square
                if take(N, D, lo_, hi_, rad * edge * rng.uniform(0.6, 1.4)): break
    steps(r.get('steps', 3), lambda: dp * rng.uniform(0.6, 1.35), 0.012, 0.13, 0.6)
    steps(r.get('spalls', 6), lambda: rng.uniform(0.03, 0.07), 0.002, 0.04, 0.25)
    for q in range(r.get('top', 0)):      # the bed's own surface: thin sheets gone from it, a hand high at most, so something can root there
        for _ in range(40):
            n, m, l = tilt(F[0], 0.03), unit(rng.normal() * F[1] + rng.normal() * F[2]), unit(rng.normal() * F[1] + rng.normal() * F[2])
            if take([n, m, l], [depth(n, rng.uniform(0.05, 0.17)), depth(m, rng.uniform(0.25, 0.7)), depth(l, rng.uniform(0.4, 0.95))], 0.003, 0.10, rad * 0.25): break
    return np.array(body), W, F, len(P) / V0


@njit(parallel=True, cache=True, fastmath=True)
def field(lo, h, n, B, W, nw, warp, seed):
    """inside > 0. B: planes of the body (n, d, edge radius); W: wedges that left, up to three planes each."""
    F = np.empty((n[0], n[1], n[2]), np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x0, y0, z0 = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; f = 0.62
                x = x0 + warp * vnoise(x0 * f, y0 * f, z0 * f, seed) + 0.3 * warp * vnoise(x0 * 2.1, y0 * 2.1, z0 * 2.1, seed + 3)
                y = y0 + warp * vnoise(x0 * f + 9, y0 * f, z0 * f, seed + 1) + 0.3 * warp * vnoise(x0 * 2.1 + 4, y0 * 2.1, z0 * 2.1, seed + 4)
                z = z0 + warp * vnoise(x0 * f, y0 * f + 9, z0 * f, seed + 2) + 0.3 * warp * vnoise(x0 * 2.1, y0 * 2.1 + 4, z0 * 2.1, seed + 5); v = 9.0
                for b in range(len(B)): v = smin(v, B[b, 3] - (B[b, 0] * x + B[b, 1] * y + B[b, 2] * z), B[b, 4] + 0.004)
                for w in range(len(W)):
                    u = 9.0; e = 0.02
                    for q in range(nw[w]): u = smin(u, W[w, q, 0] * x + W[w, q, 1] * y + W[w, q, 2] * z - W[w, q, 3], 0.03); e = max(e, W[w, q, 4])
                    v = smin(v, -u, e)
                F[i, j, k] = v
    return F


@njit(parallel=True, cache=True, fastmath=True)
def chip(d, lo, h, Q):
    """Q rows: point, normal of the new face, depth, reach: what lies past the plane within a ball of `reach` round the point is gone; the scar is slightly hollow."""
    o = d.copy(); nx, ny, nz = d.shape
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz):
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; v = o[i, j, k]
                for q in range(len(Q)):
                    a, b, c = x - Q[q, 0], y - Q[q, 1], z - Q[q, 2]; rr = a * a + b * b + c * c
                    if rr > (Q[q, 7] + 0.4) ** 2: continue
                    s = Q[q, 6] + a * Q[q, 3] + b * Q[q, 4] + c * Q[q, 5] + 0.03 * Q[q, 7] * (1 - rr / Q[q, 7] ** 2); v = min(v, -min(s, Q[q, 7] - math.sqrt(rr)))
                o[i, j, k] = v
    return o


@njit(parallel=True, cache=True, fastmath=True)
def late(d, b1, b2, lo, h, seed, bed, nb, open_, pit, swell):
    """wear, open joints, swells and pits in one go. b1, b2: the field blurred over a palm and over a forearm."""
    o = np.empty(d.shape, np.float32); nx, ny, nz = d.shape
    for i in prange(nx):
        for j in range(ny):
            for k in range(nz):
                v = d[i, j, k]
                if abs(v) > 0.34: o[i, j, k] = v; continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h
                m = 0.5 + 0.5 * vnoise(x * 1.1, y * 1.1, z * 1.1, seed + 11); t = min(max(1.5 * m - 0.25, 0.0), 1.0)
                w = min(v, (1 - t) * (b1[i, j, k] + 0.012) + t * (b2[i, j, k] + 0.020)) if v < 0.3 else v      # only what sticks out: a hollow is never filled
                # a line between two beds, in runs: a step (the softer bed stands back) with a thin open edge
                u = (x * nb[0] + y * nb[1] + z * nb[2]) / bed + 0.22 * vnoise(x * 0.8, y * 0.8, z * 0.8, seed + 20); mm = math.floor(u); c = u - mm; run = vnoise(x * 1.1 + 5.3 * mm, y * 1.1, z * 1.1, seed + 21) + 0.4 * vnoise(x * 2.9, y * 2.9, z * 2.9, seed + 22) - 0.12
                if run > 0:
                    run = min(run * 3.0, 1.0); soft = _h(int(mm), 3, 1, seed + 23); g = min(c, 1 - c) * bed / 0.022; w -= open_ * run * (math.exp(-g * g) + 0.45 * soft * min(c / 0.25, 1.0) * min((1 - c) / 0.10, 1.0))
                edge = min(max((v - b1[i, j, k]) / 0.02, -1.0), 1.0)      # > 0 hollow, < 0 edge ... of the unworn stone
                w += swell * (0.7 * vnoise(x * 2.3, y * 2.3, z * 2.9, seed + 31) + 0.3 * vnoise(x * 5.3, y * 5.3, z * 6.1, seed + 32))
                sw = vnoise(x * 0.9, y * 0.9, z * 0.9, seed + 41) + 0.6 * vnoise(x * 2.7, y * 2.7, z * 2.7, seed + 42) + 0.5 * max(edge, 0.0) - 0.05
                if sw > 0.0 and pit > 0:
                    for s in range(3):
                        c = (0.17, 0.095, 0.052)[s]; u, vv, ww = x / c + 0.3 * vnoise(x * 6, y * 6, z * 6, seed + 43), y / c, z / c; p, q, r = int(math.floor(u)), int(math.floor(vv)), int(math.floor(ww)); e = 9.0; kk = 0.0
                        for aa in range(p - 1, p + 2):
                            for bb in range(q - 1, q + 2):
                                for cc in range(r - 1, r + 2):
                                    dd = (u - aa - _h(aa, bb, cc, seed + 50 + s)) ** 2 + (vv - bb - _h(aa, bb, cc, seed + 53 + s)) ** 2 + (ww - cc - _h(aa, bb, cc, seed + 56 + s)) ** 2
                                    if dd < e: e = dd; kk = _h(aa, bb, cc, seed + 59 + s)
                        rr = 0.12 + 0.40 * kk * kk
                        if kk > 0.45: q1 = max(1 - math.sqrt(e) / rr, 0.0); w -= pit * c * rr * min(sw * 2.2, 1.0) * q1 * (2 - q1)
                o[i, j, k] = w
    return o


def grow(r, h=0.02, log=print):
    t0 = time.time(); rng = np.random.default_rng(r['seed']); B, W, Fm, kept = cut(r, rng); rad = r.get('round', 0.06); wp = r.get('warp', 0.05); pad = 0.30 + 2 * wp
    ext = np.array(r['size']) * 0.62 + pad; n = np.ceil(2 * ext / h).astype(np.int64) + 1; lo = -ext; ww = np.zeros((max(len(W), 1), 3, 5)); nw = np.zeros(max(len(W), 1), np.int64)
    for i, w in enumerate(W): nw[i] = len(w); ww[i, :len(w)] = w
    F = field(lo, h, n, B, ww[:len(W)], nw, wp, r['seed'] + 100); d = G.redistance(F, h, 0.4)
    # nothing thinner than a palm lasts
    lip = r.get('lip', 0.09); d = np.minimum(d, G.redistance(lip - 1e-4 + G.redistance(d - lip, h, 0.4) * 1.0, h, 0.4)) if lip else d
    e = d - G.blur(d, max(2, int(round(0.10 / h)))); s = np.argwhere(np.abs(d) < 0.6 * h); w = e[s[:, 0], s[:, 1], s[:, 2]]; w = np.clip(w - 0.030, 0, None) ** 1.5 + 1e-12; Q = []
    for q in range(r.get('chips', 14)):      # shells: few large, many small, and only off an edge: a scoop in the middle of a face is an eye
        p = s[rng.choice(len(s), p=w / w.sum())]; g = np.array(G.grad(d, float(p[0]), float(p[1]), float(p[2]), 4.0)); g = unit(unit(g) + rng.normal(0, 0.35, 3)); big = 0.30 * (q + 1) ** -0.6 * r.get('chip', 1.0)
        x = lo + p * h; Q.append([*x, *g, 0.30 * big, 2.0 * big]); w = w * (1 - np.exp(-(((s - p) * h) ** 2).sum(1) / (2.0 * big) ** 2))
    if Q: d = G.redistance(chip(d, lo, h, np.array(Q)), h, 0.4)
    b1, b2 = G.blur(d, max(1, int(round(0.40 * rad / h)))), G.blur(d, max(2, int(round(1.2 * rad / h))))
    d = late(d, b1, b2, lo, h, r['seed'] + 200, r.get('bed', 0.42), Fm[0], r.get('open', 0.035), r.get('pit', 0.5), r.get('swell', 0.010)); d = G.redistance(d, h, 0.4); d = 0.6 * d + 0.4 * G.blur(d, 1)
    from scipy import ndimage
    lab, q = ndimage.label(d > 0)
    if q > 1: c = np.bincount(lab.ravel()); c[0] = 0; d = np.where((lab > 0) & (lab != c.argmax()), -h, d)
    ii = np.argwhere(d > 0); a = np.maximum(ii.min(0) - int(0.3 / h), 0); b = ii.max(0) + int(0.3 / h) + 1; mid = lo + (ii.min(0) + ii.max(0)) / 2 * h; ext = (ii.max(0) - ii.min(0)) * h
    log('%s: %.0f %% of the block left, %.2f x %.2f x %.2f m, %.1f m3, %.0f s' % (r.get('name', 'rock'), 100 * kept, *ext, len(ii) * h ** 3, time.time() - t0)); return dict(d=d[a[0]:b[0], a[1]:b[1], a[2]:b[2]].astype(np.float32), lo=lo + a * h - mid, h=h)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.02); a = ap.parse_args(); np.savez_compressed(a.out, **grow(json.load(open(a.record)), a.cell))


if __name__ == '__main__': main()

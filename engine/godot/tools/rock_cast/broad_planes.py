#!/usr/bin/env python3
"""broad_planes.py 0.1.0 (rock cast, 29 Dec 2026): the cure for dough. A carved rock whose faces swell softly takes the light everywhere alike: in sun it reads as clay, in shade as one flat dark patch. Real rock broke along planes.
The skin is parted into cells a metre or two wide, each is laid flat and turned its own way, and a broken step stands where two meet: light falls differently on every one, also where only the sky and the sand light it.
As a program (a finished field d, lo, h, with whatever else it holds, stays complete): broad_planes.py in.npz out.npz [--size 2.6 --tilt 24 --deep 0.40 --seed 5] [--fine 1.1] [--foot 3.6 0.34]
  --fine: a second, smaller set over the first; --foot: up to this height (m) no pit narrower than twice the second number stays (two dark hollows over a pale foot read as a skull)
As a part: planes(d, h, lo, ...), close(d, h, r), open_(d, h, r).
Learnt on the stone wave and the rocks at her start: `soft` (how far the bite is blurred) at most 3 cm, else it is dough again; closing the result by more than 13 cm all over makes dough too, so only the foot gets more; several seeds, look at each from her places; chips on top of the planes only made it lumpy.
"""
import argparse, os, sys, time
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
from rock_edges import noise


def planes(d, h, lo, size=1.8, tilt=16, deep=0.30, seed=3, flat=1.25, keep=None, step=0.05, warp=0.22, soft=0.03):
    """d > 0 inside, metres; keep: 0..1, how much of it a place takes (thin lips little)"""
    r = np.random.default_rng(seed); I = np.nonzero(np.abs(d) < deep + 0.25); v = d[I]; X = np.stack([lo[k] + h * I[k].astype(np.float32) for k in range(3)], 1).astype(np.float32)
    s = nd.gaussian_filter(d, 2.5); N = np.stack([-nd.sobel(s, axis=k)[I] for k in range(3)], 1).astype(np.float32); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    Q = X + warp * size / 1.8 * np.stack([noise(d.shape, h, 0.9, r, I) for _ in range(3)], 1); Q = np.c_[Q[:, 0], Q[:, 1], Q[:, 2] * flat, 0.55 * size * N]      # the direction counts too: two sides of an edge are never one plane
    on = np.abs(v) < 0.75 * h; k = r.permutation(np.flatnonzero(on)); cell = np.floor(Q[k, :3] / size).astype(int) * np.array([1, 1009, 1000003]); u = np.unique(cell.sum(1) + np.floor(N[k, 2] * 1.5).astype(int) * 7919, return_index=True)[1]; S = Q[k[u]]
    some = k[:60000]
    for _ in range(3): c = cKDTree(S).query(Q[some], workers=2)[1]; n = np.bincount(c, minlength=len(S)); S = np.stack([np.bincount(c, Q[some][:, j], len(S)) / np.maximum(n, 1) for j in range(Q.shape[1])], 1)[n > 0]      # evened out
    c = cKDTree(S).query(Q, workers=3)[1]; m = len(S); cn = np.bincount(c[on], minlength=m) + 1e-9; mean = lambda a: np.bincount(c[on], a[on], m) / cn; A = np.stack([mean(N[:, j]) for j in range(3)], 1); A /= np.linalg.norm(A, axis=1, keepdims=True) + 1e-9; C = np.stack([mean(X[:, j]) for j in range(3)], 1)
    t = np.radians(tilt) * r.uniform(0.45, 1.25, m); a = r.normal(size=(m, 3)); a -= (a * A).sum(1, keepdims=True) * A; a /= np.linalg.norm(a, axis=1, keepdims=True); A = A * np.cos(t)[:, None] + a * np.sin(t)[:, None]; off = r.uniform(-1, 1, m) * step
    e = np.clip(((C[c] - X) * A[c]).sum(1) + off[c] - v, -deep, deep) * (1 if keep is None else keep[I]); g = np.zeros(d.shape, np.float32); g[I] = e * np.clip((deep + 0.25 - np.abs(v)) / 0.12, 0, 1)
    return (d + nd.gaussian_filter(g, soft / h)).astype(np.float32), m


def far(b, h): return nd.distance_transform_edt(b).astype(np.float32) * h
def close(o, h, r): q = far(~(far(o <= 0, h) > r), h) - r; return np.maximum(o, np.clip(nd.gaussian_filter(np.clip(q, -0.4, 0.4), 0.5) - 1.5 * h, -0.6, 0.6))      # what a ball of r cannot reach from outside becomes stone
def open_(o, h, r): q = r - far(~(far(o > 0, h) > r), h); return np.minimum(o, np.clip(nd.gaussian_filter(np.clip(q, -0.4, 0.4), 0.5) + 1.5 * h, -0.6, 0.6))      # what it cannot reach from inside becomes water


def one_body(d, h):      # the largest piece alone, no hollow inside it
    lab = nd.label(d > 0)[0]; c = np.bincount(lab.ravel()); c[0] = 0; d = np.where((lab > 0) & (lab != c.argmax()), -h, d); return np.where(nd.binary_fill_holes(d > 0) & (d <= 0), h, d).astype(np.float32)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('i'); ap.add_argument('o'); [ap.add_argument('--' + k, type=float, default=v) for k, v in dict(size=2.6, tilt=24, deep=0.40, seed=5, fine=0.0, pits=0.125).items()]; ap.add_argument('--foot', type=float, nargs=2); a = ap.parse_args(); t0 = time.time()
    z = dict(np.load(a.i)); d, h, lo = z['d'].astype(np.float32), float(z['h']), z['lo']; was = (d > 0).sum(); half = nd.maximum_filter(far(d > 0, h), size=int(1.4 / h) | 1); keep = np.clip((half - 0.30) / 0.70, 0.12, 1).astype(np.float32)      # a thin lip breaks into holes: there little
    d, m = planes(d, h, lo, a.size, a.tilt, a.deep, int(a.seed), keep=keep, step=0.07); print('%d planes, %.0f s' % (m, time.time() - t0), flush=True)
    if a.foot: w = np.clip(a.foot[0] - (lo[2] + h * np.arange(d.shape[2])), 0, 1).astype(np.float32)[None, None]; d = d + (close(d, h, a.foot[1]) - d) * w
    if a.fine: d, m = planes(d, h, lo, a.fine, a.tilt / 2, 0.14, int(a.seed) + 4, keep=keep, step=0.03); print('%d small ones, %.0f s' % (m, time.time() - t0), flush=True)
    d = one_body(open_(close(d, h, a.pits), h, a.pits), h); z['d'] = np.clip(d, -0.6, 0.6)
    if 'cleft' in z: g = nd.gaussian_filter((d > 0).astype(np.float32), 0.16 / h); z['cleft'] = np.maximum(z['cleft'] * 0.6, np.clip((g - 0.57) / 0.18, 0, 0.85) * (np.abs(d) < 0.3)).astype(np.float32)      # dark where the new skin is hollow, not where the old one was
    np.savez(a.o, **z); print('%.1f m3 of %.1f, %.0f s' % ((d > 0).sum() * h ** 3, was * h ** 3, time.time() - t0))


if __name__ == '__main__': main()

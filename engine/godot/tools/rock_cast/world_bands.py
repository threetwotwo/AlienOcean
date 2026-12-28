#!/usr/bin/env python3
"""world_bands.py 0.1.0 (rock cast, 28 Dec 2026): level bands for rocks that are already placed: one body of rock, cut out, not a pile.

The caves thread's finding on photos of real caves (28 Dec 2026): "the beds run level and unbroken from wall to wall ... the fallen blocks show the same beds". The same rock stands there at several heights, so the bands come from the world's height at each place. Mesh, outline, collision and UV of every piece stay to the byte: only maps are made.
  per piece      T_<piece>_N5.png (grain only, no coral cushions), T_<piece>_ORM5.png, T_<piece>_RC5.png (its own beds, where a row has no map of its own)
  per placement  T_<piece>_RC5_<row>.png, RGBA: R seam to crown, G tone, B quiet kind, A = growth (the moss thread writes it: .5 = bare, above it turf, below it crust)
usage: world_bands.py <place.json with "stones"> <pieces/baked folder> <out> --rows 0-20 [--res 2048] [--seed 7] [--dip .03,.05] [--plain v8_head_drip_]      row numbers as in the file; a stone's row then takes "map": "<row>"
"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ND
from scipy.sparse import coo_matrix
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import finish_head as FH
from grid import vnoise
from numba import njit, prange
from stone_skin import stone


@njit(parallel=True, cache=True)
def wave(P, k, s):
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): o[i] = vnoise(P[i, 0] * k, P[i, 1] * k, P[i, 2] * k * 0.3, s)
    return o


class Strata:      # one set of beds for a whole place
    def __init__(s, lo, hi, seed, thick=(0.45, 1.3)):
        rng = np.random.default_rng(seed); e, soft = [lo], []
        while e[-1] < hi: q = len(soft) > 0 and not soft[-1] and rng.random() < 0.55; e.append(e[-1] + (rng.uniform(0.10, 0.22) if q else rng.uniform(*thick) * rng.choice([0.35, 0.8, 1.25, 1.9]))); soft.append(bool(q))
        s.e, s.soft, s.thick = np.array(e), np.array(soft), np.diff(e); n = len(soft); s.tone = np.clip(0.5 + 0.34 * rng.normal(size=n), 0.05, 0.98); s.kind = np.where(np.convolve(rng.normal(size=n + 2), [0.5, 1, 0.5], 'valid') * 0.7 + 0.45 > 0.5, 0.62, 0.05); s.tone[s.soft] = 0.25; s.kind[s.soft] = 0.9
    def run(s, z): i = np.clip(np.searchsorted(s.e, z, side='right') - 1, 0, len(s.soft) - 1); return (i + np.clip((z - s.e[i]) / s.thick[i], 0, 0.9999)).astype(np.float32)


def edges(V, F):      # how far a point stands out of its surroundings (1/m, about), smoothed over the mesh
    u, i = np.unique(np.round(V, 4), axis=0, return_inverse=True); i = i.ravel(); f = i[F]; n = len(u); a = np.concatenate([f[:, 0], f[:, 1], f[:, 2]]); b = np.concatenate([f[:, 1], f[:, 2], f[:, 0]]); W = coo_matrix((np.ones(2 * len(a)), (np.r_[a, b], np.r_[b, a])), shape=(n, n)).tocsr(); d = np.maximum(np.asarray(W.sum(1)).ravel(), 1); A = lambda x: (W @ x) / (d[:, None] if x.ndim > 1 else d)
    N = np.zeros_like(u); c = np.cross(u[f[:, 1]] - u[f[:, 0]], u[f[:, 2]] - u[f[:, 0]]); [np.add.at(N, f[:, k], c) for k in range(3)]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); m = u
    for _ in range(6): m = A(m)
    r = ((u - m) * N).sum(1)
    for _ in range(2): r = A(r)
    return np.clip(r / (np.std(r) + 1e-9), -2, 2)[i].astype(np.float32) / 2, N[i]


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('place', 'baked', 'out')]; ap.add_argument('--rows', default='0-999'); ap.add_argument('--res', type=int, default=2048); ap.add_argument('--seed', type=int, default=7); ap.add_argument('--dip', default='.03,.05'); ap.add_argument('--plain', default='v8_head_drip_'); a = ap.parse_args()
    L = json.load(open(a.place))['stones']; r0, r1 = (int(v) for v in a.rows.split('-')); dip = [float(v) for v in a.dip.split(',')]; os.makedirs(a.out, exist_ok=True); R = a.res; S = Strata(-60, 20, a.seed); save = lambda x, f: Image.fromarray((np.clip(np.nan_to_num(x), 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(a.out, f), compress_level=3)
    for p in sorted({s['piece'] for i, s in enumerate(L)}):
        V, F, uv = FH.read_glb(os.path.join(a.baked, p + '.glb')); V = V.astype(np.float64); F = F.astype(np.int64); edge, N = edges(V, F); tri, bc = FH.raster(uv, F, R); cov = tri >= 0; t, b = tri[cov], bc[cov]; w = np.c_[b, 1 - b.sum(1)]; P = np.einsum('ij,ijk->ik', w, V[F[t]]); Nm = np.einsum('ij,ijk->ik', w, N[F[t]]); Nm /= np.maximum(np.linalg.norm(Nm, axis=1, keepdims=True), 1e-9); E = (w * edge[F[t]]).sum(1); tan = FH.tangents(V, N, uv, F); Tm = np.einsum('ij,ijk->ik', w, tan[F[t], :3]); Tm /= np.maximum(np.linalg.norm(Tm, axis=1, keepdims=True), 1e-9); Bm = np.cross(Nm, Tm) * tan[F[t, 0], 3][:, None]
        ao = np.asarray(Image.open(os.path.join(a.baked, 'T_%s_ORM4.png' % p)).resize((R, R), Image.BOX))[..., 2][cov] / 255.0; plain = p.startswith(a.plain)
        page = lambda x: (lambda q: (q.__setitem__(cov, x), FH.fill(q, cov))[1])(np.zeros((R, R, x.shape[1]), np.float32))
        zero, h = np.zeros(len(P), np.float32), [stone(P + d * 0.012, np.full(len(P), 0.5, np.float32), np.zeros(len(P), np.float32), np.zeros(len(P), np.float32), a.seed, np.zeros(1, np.uint8), True, np.zeros(len(P), np.float32))[:, 0] for d in (0 * Tm, Tm, Bm)]
        n = np.stack([-(h[1] - h[0]) / 0.012, -(h[2] - h[0]) / 0.012, np.ones(len(P))], 1); n /= np.linalg.norm(n, axis=1, keepdims=True); save(page(n * 0.5 + 0.5), 'T_%s_N5.png' % p); save(page(np.stack([ao, np.full(len(P), 0.9), ao], 1)), 'T_%s_ORM5.png' % p)
        def paint(M, name):
            k = np.linalg.norm(M[:, 0]); Q = P @ M[:, :3].T + M[:, 3]; Nw = Nm @ M[:, :3].T / k; z = Q[:, 2] + dip[0] * Q[:, 0] + dip[1] * Q[:, 1] + 0.30 * wave(Q, 0.14, 3) + 0.05 * wave(Q, 0.8, 4); r = S.run(z); bi = r.astype(int); wall = np.clip((np.hypot(Nw[:, 0], Nw[:, 1]) - 0.25) / 0.4, 0, 1); wall = (wall * wall * (3 - 2 * wall)).astype(np.float32); G = stone(Q, r, zero, wall, a.seed, S.soft.astype(np.uint8), False, zero)
            if plain: G[:, 1] *= 0.25; G[:, 3] *= 0.25; tone, kind = 0.6, 0.25
            else: f = r - bi; nx = np.clip(bi + 1, 0, len(S.soft) - 1); q = np.clip((f - 0.93) / 0.07, 0, 1) * 0.5; tone, kind = (A[bi] * (1 - q) + A[nx] * q for A in (S.tone, S.kind))
            top = np.clip((Nw[:, 2] - 0.35) / 0.5, 0, 1); rc = np.stack([np.clip(0.36 + 0.12 * G[:, 2] + 0.26 * E + 0.36 * top - 0.62 * G[:, 1] + 0.22 * G[:, 3] + 0.12 * (ao - 0.6), 0, 1), np.clip(tone + 0.14 * G[:, 2] + 0.42 * G[:, 3] - 0.25 * G[:, 1], 0, 1), np.clip(kind + 0.12 * G[:, 2] + 0.18 * G[:, 3], 0, 1)], 1)
            x = page(rc); save(x if name[-1] == '5' else np.dstack([x, np.full((R, R), 0.5)]), 'T_%s_%s.png' % (p, name))
        paint(np.eye(3, 4), 'RC5'); rows = [i for i, s in enumerate(L) if s['piece'] == p and r0 <= i <= r1]
        for i in rows: paint(np.array(L[i]['at'], float).reshape(3, 4), 'RC5_%d' % i)
        print(p, rows, flush=True)


if __name__ == '__main__': main()

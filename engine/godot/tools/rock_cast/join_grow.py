#!/usr/bin/env python3
"""join_grow.py 0.1.0 (rock cast, 28 Dec 2026): the join between two things, grown: root and rock, rock and rock, a coral's foot and its stone.

Gary, 28 Dec 2026, on round root ends on the rock bed: "Can we have better mesh blending?" Until now the blend was paint: near each other both skins leaned to one light and one colour (rock_surface.gdshader mate_*), but the shapes still cut each other in a hard corner. Here the shape itself flows over:
both bodies are fields (metres to the skin, + inside); where they come close, a soft union fills the corner, wide in one place and narrow in the next; only that collar becomes a mesh. Its rim runs out just under both skins, so nothing of either body changes and no edge stands open. Made once for a place, it costs what its few thousand triangles cost.
COLOR_0: r = how much of the first body it is (1) or of the second (0), g = how open the corner is, for whoever paints it.
usage: join_grow.py <A.glb|.npz> <B.glb|.npz> <out.glb> [--at-a 12 numbers, 3x4 row by row] [--at-b ...] [--wide .35] [--uneven .5] [--cell .04] [--creep .5: 1 = the first body spreads far over the second, 0 = the other way] [--box x0,y0,z0,x1,y1,z1] [--seed 1]
"""
import argparse, json, os, sys, time
import numpy as np
from scipy import ndimage as ND
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from room_grow import noise
DIP = 0.02      # m: how far under a skin the collar's rim ends


def load(path, at):      # -> the body's points and triangles in the place's metres
    from finish_head import read_glb
    if path.endswith('.npz'): from way_grey import grown; P, _, _, F = grown(path)
    else: P, F, _ = read_glb(path)
    M = np.array(at, float).reshape(3, 4); return np.asarray(P, float) @ M[:, :3].T + M[:, 3], np.asarray(F)


def field(P, F, lo, n, h, reach):      # metres to the skin over the box's cells, + inside, exact near the skin
    import trimesh; from scipy.spatial import cKDTree
    hi = lo + n * h; T = P[F]; near = ((T.max(1) > lo - reach) & (T.min(1) < hi + reach)).all(1); T = T[near]
    if not len(T): return np.full(n, -reach, np.float32)
    area = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; k = np.maximum(1, np.ceil(area / (0.6 * h) ** 2)).astype(int); i = np.repeat(np.arange(len(T)), k); r = np.random.default_rng(0).random((len(i), 2)); s = np.sqrt(r[:, :1]); w = np.c_[1 - s, s * (1 - r[:, 1:]), s * r[:, 1:]]
    Q = np.einsum('ij,ijk->ik', w, T[i]); N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12); C = np.stack(np.meshgrid(*[lo[q] + h * np.arange(n[q]) for q in range(3)], indexing='ij'), -1).reshape(-1, 3); d, j = cKDTree(Q).query(C, k=6, distance_upper_bound=reach, workers=-1); ok = np.isfinite(d[:, 0]); out = np.full(len(C), np.nan, np.float32); jj = np.where(np.isfinite(d[ok]), j[ok], j[ok][:, :1]); v = C[ok][:, None] - Q[jj]; o = np.einsum('ijk,ijk->ij', v, N[i[jj]]); s_ = -np.sign(o.mean(1)); out[ok] = np.where(np.abs(o.min(1)) < 1.5 * h, np.minimum(np.abs(o).mean(1), d[ok][:, 0] + 1e-6), d[ok][:, 0]) * s_; out = out.reshape(n)
    far = np.isnan(out); lab, m = ND.label(far)      # beyond reach: a whole pocket is in or out as its neighbours say
    if m: g = ND.grey_dilation(np.where(far, -1e9, out), 3); vote = ND.mean(np.where(g > -1e8, np.sign(g), np.nan) if False else np.where(g > -1e8, np.sign(g), 0), lab, np.arange(1, m + 1)); out = np.where(far, np.concatenate([[0], np.where(vote > 0, reach, -reach)])[lab], out)
    return out.astype(np.float32)


def grow(A, B, wide=0.35, uneven=0.5, h=0.04, creep=0.5, box=None, seed=1, log=print):
    from skimage.measure import marching_cubes
    t0 = time.time(); rng = np.random.default_rng(seed); reach = 2.2 * wide
    lo, hi = (np.array(box[:3], float), np.array(box[3:], float)) if box else (np.maximum(A[0].min(0), B[0].min(0)) - reach, np.minimum(A[0].max(0), B[0].max(0)) + reach); n = np.ceil((hi - lo) / h).astype(int)
    if (n <= 0).any(): raise SystemExit('they do not come near each other')
    if np.prod(n) > 6e7: raise SystemExit('box of %s cells: give --box or a larger --cell' % n)
    a, b = field(*A, lo, n, h, reach), field(*B, lo, n, h, reach); w = wide * np.clip(1 + uneven * (0.7 * noise(tuple(n), 1.6 * wide + 0.25, h, rng) + 0.4 * noise(tuple(n), 0.5 * wide + 0.10, h, rng)), 0.25, 2.0)      # wide here, narrow there
    a2, b2 = a + (creep - 0.5) * 0.0, b; q = np.clip(w - np.abs(a2 - b2), 0, None); u = np.maximum(a2, b2) + q * q / (4 * w) - DIP      # soft union, all of it lowered by the dip: where it adds nothing it lies under both skins
    lean = (creep - 0.5) * 1.6; share = np.clip(0.5 + 0.5 * (a - b) / w + lean * 0.5, 0, 1)
    P, F, _, _ = marching_cubes(np.pad(u, 1, constant_values=-reach), 0.0); P = P - 1; s = lambda f: ND.map_coordinates(f, P.T, order=1, mode='nearest'); over = -np.maximum(s(a), s(b)); keep = (over > -DIP * 0.9)[F].any(1) & ((P > 1.5) & (P < n - 2.5)).all(1)[F].all(1)      # only what stands out of both, and one row more
    F = F[keep]; used, inv = np.unique(F, return_inverse=True); F = inv.reshape(-1, 3); P = P[used]
    import trimesh; m = trimesh.Trimesh(P * h + lo, F, process=False); c = m.split(only_watertight=False) if len(F) else []; log('%.0f s: %d triangles in %d collars' % (time.time() - t0, len(F), len(c)))
    c_ = m.triangles; v = np.einsum('ij,ij->i', np.cross(c_[:, 1] - c_[:, 0], c_[:, 2] - c_[:, 0]), np.stack([ND.map_coordinates(g, m.triangles_center.T * 0 + ((m.triangles_center - lo) / h).T, order=1) for g in np.gradient(u)], 1)).sum() if len(F) else 0
    if v > 0: F = F[:, ::-1]
    s = lambda f: ND.map_coordinates(f, P.T, order=1, mode='nearest'); return P * h + lo, F, s(share), s(np.clip(q / np.maximum(w, 1e-6), 0, 1)), dict(lo=lo, h=h, u=u)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('a', 'b', 'out')]; one = '1,0,0,0,0,1,0,0,0,0,1,0'; [ap.add_argument(k, default=one) for k in ('--at-a', '--at-b')]; [ap.add_argument(k, type=float, default=v) for k, v in (('--wide', .35), ('--uneven', .5), ('--cell', .04), ('--creep', .5))]; ap.add_argument('--box'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tris', type=int, default=0); a = ap.parse_args(); num = lambda s: [float(v) for v in s.split(',')]
    from finish_head import write_glb
    from way_clay import normals
    P, F, share, deep, _ = grow(load(a.a, num(a.at_a)), load(a.b, num(a.at_b)), a.wide, a.uneven, a.cell, a.creep, num(a.box) if a.box else None, a.seed); N = normals(P, F); yup = lambda x: np.stack([x[:, 0], x[:, 2], -x[:, 1]], 1).astype(np.float32)
    write_glb(a.out, [dict(name='join', POSITION=yup(P), NORMAL=yup(N), COLOR_0=np.c_[share, deep, 0 * deep, 0 * deep + 1].astype(np.float32), F=F)])


if __name__ == '__main__': main()

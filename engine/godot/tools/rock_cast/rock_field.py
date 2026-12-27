#!/usr/bin/env python3
"""rock_field.py 0.1.0 (rock cast, 27 Dec 2026): how far every point round a finished rock lies from its skin, as a small block of numbers beside the piece.

Two island rocks pushed into each other are a new rock, if no line shows where they meet. A rock that knows how far away the other one's skin is can lean its own light and colour toward it (look/rock_surface.gdshader mate_*, set by adapters/godot/scene_place.gd for stones that touch):
our own mesh blend (Gary, 27 Dec: "can we use mesh blend"), without a pass over the whole picture. The same block tells corals and small life where rock is.

usage: rock_field.py <piece.glb or a grown field.npz> ... [--cell 0.25] [--to folder/name.sdf]        writes <piece>.sdf beside it: 8 floats (corner x y z, cell, counts x y z, reach), then bytes x first, y (up), z; 128 = the skin, 255 = `reach` outside, 0 = as far inside. The game's own axes.
"""
import argparse, os, sys
import numpy as np
from numba import njit
from scipy.ndimage import distance_transform_edt as far
sys.path[:0] = [os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reef_rock')]
from finish_head import read_glb
REACH = 1.5      # m


@njit(cache=True)
def cross(P, F, lo, c, n, H):      # where the upright line through every cell's middle goes through the skin: +1 going out, -1 going in, per cell above
    for t in range(len(F)):
        a, b, d = P[F[t, 0]], P[F[t, 1]], P[F[t, 2]]; e = (b[0] - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (b[1] - a[1])
        if e == 0: continue
        i0 = max(int(np.ceil((min(a[0], b[0], d[0]) - lo[0]) / c)), 0); i1 = min(int(np.floor((max(a[0], b[0], d[0]) - lo[0]) / c)), n[0] - 1); j0 = max(int(np.ceil((min(a[1], b[1], d[1]) - lo[1]) / c)), 0); j1 = min(int(np.floor((max(a[1], b[1], d[1]) - lo[1]) / c)), n[1] - 1)
        for i in range(i0, i1 + 1):
            for j in range(j0, j1 + 1):
                x, y = lo[0] + i * c, lo[1] + j * c; u = ((x - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (y - a[1])) / e; v = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / e
                if u < 0 or v < 0 or u + v > 1: continue
                k = int(np.ceil((a[2] + u * (b[2] - a[2]) + v * (d[2] - a[2]) - lo[2]) / c)); H[i, j, min(max(k, 0), n[2] - 1)] += -1 if e > 0 else 1


def block(P, F, c):
    """-> corner, distances outside > 0 [x, y, z], Z up. Solid by winding, on a grid twice as fine, so that the skin lies true to an eighth of a cell or so."""
    f = c / 2; lo = P.min(0) - REACH - c + 1.7e-4; n = (np.ceil((np.ptp(P, 0) + 2 * REACH + 2 * c) / c).astype(np.int64) + 1) * 2; H = np.zeros(n, np.int16); cross(P.astype(np.float64), F, lo, f, n, H); W = np.cumsum(H, 2); inn = W > 0 if (W > 0).sum() > (W < 0).sum() else W < 0
    d = (far(~inn) - far(inn)).astype(np.float32) * f; d -= np.sign(d) * 0.5 * f; return lo + f / 2, (d.reshape(n[0] // 2, 2, n[1] // 2, 2, n[2] // 2, 2).mean((1, 3, 5)))


def grown(path, c):      # the same from a field of isle_grow.py, before the piece is finished: a place can be tried with it (isle_build.py)
    q = np.load(path); h = float(q['h']); k = max(1, round(c / h)); n = np.array(q['d'].shape) // k; d = np.clip(q['d'][: n[0] * k, : n[1] * k, : n[2] * k], -0.5, 0.5).reshape(n[0], k, n[1], k, n[2], k).mean((1, 3, 5)); w = int(np.ceil(REACH / (h * k))) + 1; d = np.pad(d, w, constant_values=-0.5)
    far_ = (far(d <= 0) - far(d > 0)).astype(np.float32) * h * k; far_ -= np.sign(far_) * 0.5 * h * k; return q['lo'] + (0.5 * (k - 1) - w * k) * h, np.where(np.abs(d) < 0.35, -d, far_), h * k      # near the skin the field knows its distance, farther out it is counted in cells


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('glb', nargs='+'); ap.add_argument('--to'); ap.add_argument('--cell', type=float, default=0.25); a = ap.parse_args()
    for p in a.glb:
        c = a.cell
        if p.endswith('.npz'): lo, d, c = grown(p, c)
        else: P, F = read_glb(p)[:2]; lo, d = block(P, F, c)
        g = d.transpose(0, 2, 1)[:, :, ::-1]; n = g.shape      # to the game's axes: x, up, -y
        head = np.array([lo[0], lo[2], -(lo[1] + (d.shape[1] - 1) * c), c, *n, REACH], '<f4'); q = a.to or os.path.splitext(p)[0] + '.sdf'; open(q, 'wb').write(head.tobytes() + np.clip(np.round(127.5 + 127.5 * g / REACH), 0, 255).astype(np.uint8).transpose(2, 1, 0).tobytes()); print('%s: %s, %.1f MB, %.0f m3 of rock' % (q, n, g.size / 1e6, (d < 0).sum() * c ** 3))


if __name__ == '__main__': main()

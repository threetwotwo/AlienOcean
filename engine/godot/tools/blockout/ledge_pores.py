#!/usr/bin/env python3
"""The skin of rock whose beds and joints are already modelled (the First Cave: tools/blockout/first_cave.py): fields of small bored pits with bare chalky stone between, no cracks and no crusts, which would lie
across the true joints like paint. One tile, SIDE m square, that repeats without a seam, for sides and tops (look/rock_surface.gdshader wide_*).
Writes pores_c.png (RGB = the paint, as a factor round 0.5; A = 1 open, less in a pit) and pores_n.png (normal, v up = green). Usage: ledge_pores.py <out folder>. Needs numpy, scipy, Pillow."""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
SIDE, N = 3.0, 2048; PX = SIDE / N; rng = np.random.default_rng(4)

def noise(n, seed): g = np.random.default_rng(seed).standard_normal((n, n)); y, x = np.mgrid[0:N, 0:N] / N; o = map_coordinates(g, [y * n, x * n], order=3, mode="grid-wrap"); return ((o - o.mean()) / o.std()).astype("f4")
def fractal(n, seed, k): return sum(noise(n * 2 ** i, seed + i) * .6 ** i for i in range(k)) / 1.25
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

field = fractal(4, 10, 3); P = rng.uniform(0, SIDE, (16000, 2)); f = field[(P[:, 1] / PX).astype(int), (P[:, 0] / PX).astype(int)]; keep = rng.random(len(P)) < step(-.05, 1.3, f) + .005; P = P[keep]      # where the borers settled: thick here, none there
R = np.exp(rng.normal(np.log(.0085), .38, len(P))).clip(.004, .021); way = rng.uniform(0, np.pi, len(P)); long = rng.uniform(1.0, 1.9, len(P))
y, x = np.mgrid[0:N, 0:N].astype("f4") * PX; W = np.c_[(x + .004 * noise(120, 40)).ravel() % SIDE, (y + .004 * noise(120, 41)).ravel() % SIDE]
_, I = cKDTree(P, boxsize=SIDE).query(W, k=3, distance_upper_bound=.045, workers=-1); pit = np.zeros(N * N, "f4")
for k in range(3):
    ok = np.where(I[:, k] < len(P))[0]; i = I[ok, k]; d = (W[ok] - P[i] + SIDE / 2) % SIDE - SIDE / 2; c, s = np.cos(way[i]), np.sin(way[i]); a = (d[:, 0] * c + d[:, 1] * s) / long[i]; b = -d[:, 0] * s + d[:, 1] * c; pit[ok] = np.maximum(pit[ok], (1 - step(.45, 1.0, np.hypot(a, b) / R[i])) * np.clip(R[i] / .010, .5, 1.3))
pit = pit.reshape(N, N); grain = fractal(60, 60, 4); lump = fractal(9, 80, 4)
h = .010 * lump + .0020 * grain - .010 * pit; near = gaussian_filter(h, 7, mode="wrap")
open_ = np.clip(1 - .45 * pit - .25 * np.clip((near - h) / .006, 0, 1), .1, 1)
col = np.ones((N, N, 3), "f4") * (.5 * (1 + .10 * fractal(5, 120, 5) + .05 * grain + .25 * np.clip((h - near) / .006, -.5, .5)))[..., None]; t = fractal(3, 140, 4)[..., None]; col *= 1 + t * np.array([.08, .01, -.055]); col *= (1 - .14 * np.clip(pit, 0, 1))[..., None]; col *= .5 / col.mean()
g = lambda a, ax: (np.roll(a, -1, ax) - np.roll(a, 1, ax)) / (2 * PX); nx, ny = -g(h, 1), -g(h, 0); q = np.sqrt(nx ** 2 + ny ** 2 + 1); im = lambda a: np.clip(np.round(a * 255), 0, 255).astype("u1")
to = sys.argv[1]; os.makedirs(to, exist_ok=True); Image.fromarray(im(np.dstack([np.clip(col, 0, 1), open_]))[::-1]).save(os.path.join(to, "pores_c.png")); Image.fromarray(im(np.dstack([nx / q, ny / q, 1 / q]) * .5 + .5)[::-1]).save(os.path.join(to, "pores_n.png")); print(len(P), "pits, mean", col.mean((0, 1)).round(3))

#!/usr/bin/env python3
"""The skin of rock whose beds and joints are already modelled (the First Cave: tools/blockout/first_cave.py): fields of small bored pits with bare chalky stone between, no cracks and no crusts, which would lie
across the true joints like paint. One tile, SIDE m square, that repeats without a seam, for sides and tops (look/rock_surface.gdshader wide_*).
Writes pores_c.png (RGB = the paint, as a factor round 0.5; A = 1 open, less in a pit) and pores_n.png (normal, v up = green). Usage: ledge_pores.py <out folder> [pores | fine]. Needs numpy, scipy, Pillow."""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
# two skins: "pores" for walls seen from afar, "fine" for a room she swims close to (matte grain, few pits; its broad patches of colour lie in the wall's own paint)
KIND = sys.argv[2] if len(sys.argv) > 2 else "pores"
MANY, BIG, LO, HI, DEEP, DARK, SHUT, LUMP, PATCH = {"pores": (16000, .0085, .004, .021, .010, .14, .45, .010, 0.0), "fine": (34000, .0054, .0026, .013, .0070, .24, .45, .012, .05), "carved": (17000, .0062, .0022, .034, .0060, .03, .30, .014, .30)}[KIND]
SIDE, N = 3.0, 2048; PX = SIDE / N; rng = np.random.default_rng(4)

def noise(n, seed): g = np.random.default_rng(seed).standard_normal((n, n)); y, x = np.mgrid[0:N, 0:N] / N; o = map_coordinates(g, [y * n, x * n], order=3, mode="grid-wrap"); return ((o - o.mean()) / o.std()).astype("f4")
def fractal(n, seed, k): return sum(noise(n * 2 ** i, seed + i) * .6 ** i for i in range(k)) / 1.25
def even(n, seed, k):      # the same bands of size without a lattice's own stripes, for stone seen close
    w = np.hypot(*np.meshgrid(np.fft.fftfreq(N, 1 / N), np.fft.rfftfreq(N, 1 / N), indexing="ij")); a = np.where(w < 1, 0, np.maximum(w, n) ** -1.75) * np.exp(-(w / (n * 2.0 ** k)) ** 2); o = np.fft.irfft2(np.fft.rfft2(np.random.default_rng(seed).standard_normal((N, N))) * a, s=(N, N)); return ((o - o.mean()) / o.std()).astype("f4")
NEAR = KIND != "pores"
if NEAR: fractal = even
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

field = fractal(4, 10, 3); P = rng.uniform(0, SIDE, (MANY, 2)); f = field[(P[:, 1] / PX).astype(int), (P[:, 0] / PX).astype(int)]; keep = rng.random(len(P)) < (step(-.05, 1.3, f) + .005 if KIND == "pores" else .8 * step(.35, 1.6, f) if KIND == "fine" else .95 * step(.35, 1.5, f) + .006); P = P[keep]      # where the borers settled: thick here, none there
R = np.exp(rng.normal(np.log(BIG), .62 if KIND == "carved" else .38, len(P))).clip(LO, HI); way = rng.uniform(0, np.pi, len(P)); long = rng.uniform(1.0, 1.9, len(P))
y, x = np.mgrid[0:N, 0:N].astype("f4") * PX; W = np.c_[(x + .004 * noise(120, 40)).ravel() % SIDE, (y + .004 * noise(120, 41)).ravel() % SIDE]
_, I = cKDTree(P, boxsize=SIDE).query(W, k=3, distance_upper_bound=.045, workers=-1); pit = np.zeros(N * N, "f4")
for k in range(3):
    ok = np.where(I[:, k] < len(P))[0]; i = I[ok, k]; d = (W[ok] - P[i] + SIDE / 2) % SIDE - SIDE / 2; c, s = np.cos(way[i]), np.sin(way[i]); a = (d[:, 0] * c + d[:, 1] * s) / long[i]; b = -d[:, 0] * s + d[:, 1] * c; pit[ok] = np.maximum(pit[ok], (1 - step(.45 if KIND == "pores" else 0, 1.0, np.hypot(a, b) / R[i])) * np.clip(R[i] / (BIG * 1.18), .5, 1.3))
pit = pit.reshape(N, N); grain = fractal(*((60, 60, 4) if KIND == "pores" else (170, 60, 2)))      # (a stone seen from a metre: millimetres of matte grain; blotches of 5 cm read as a smeared picture, 25 Dec)
lump = fractal(9, 80, 4)
h = LUMP * lump + (.0010 if KIND == "carved" else .0020) * grain - DEEP * pit; near = gaussian_filter(h, 7, mode="wrap")
open_ = np.clip(1 - SHUT * pit - .25 * np.clip((near - h) / .006, 0, 1), .1, 1)
col = np.ones((N, N, 3), "f4") * (.5 * (1 + (.10 if KIND == "pores" else .05) * fractal(5, 120, 5) + (.022 if KIND == "carved" else .05) * grain + (.12 if KIND == "carved" else .25) * np.clip((h - near) / .006, -.5, .5)))[..., None]; t = fractal(3, 140, 4)[..., None]; col *= 1 + t * (np.array([.08, .01, -.055]) * (.4 if PATCH else 1)); col *= (1 - DARK * np.clip(pit, 0, 1))[..., None]; 
if PATCH: m = fractal(2 if KIND == "carved" else 4, 200, 2 if KIND == "carved" else 4)[..., None]; e = np.tanh(.7 * m) if KIND == "carved" else step(.2, .8, np.abs(m)) * np.sign(m); col *= 1 + PATCH * e * np.where(m > 0, np.array([.05, -.45, .8]), np.array([-.6, .6, -.1]))
col *= .5 / col.mean()
g = lambda a, ax: (np.roll(a, -1, ax) - np.roll(a, 1, ax)) / (2 * PX); nx, ny = -g(h, 1), -g(h, 0); q = np.sqrt(nx ** 2 + ny ** 2 + 1); im = lambda a: np.clip(np.round(a * 255), 0, 255).astype("u1")
to = sys.argv[1]; os.makedirs(to, exist_ok=True); Image.fromarray(im(np.dstack([np.clip(col, 0, 1), open_]))[::-1]).save(os.path.join(to, KIND + "_c.png")); Image.fromarray(im(np.dstack([nx / q, ny / q, 1 / q]) * .5 + .5)[::-1]).save(os.path.join(to, KIND + "_n.png")); print(len(P), "pits, mean", col.mean((0, 1)).round(3))

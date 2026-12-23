#!/usr/bin/env python3
"""The skin of a wall of layered reef rock (look/rock_surface.gdshader, wide_*): one tile, SIDE m square, that repeats without a seam. Thin beds of uneven thickness, each worn round and set
a little in or out, broken along joints, with cracks across them and crusts in patches with a clear edge. u runs along the wall, v up it.
Writes stone_c.png (RGB = the paint, as a factor round 0.5; A = how deep in a crack or groove it lies, 1 = open) and stone_n.png (normal, v up = green). Usage: ledge_stone.py <out folder>. Needs numpy, scipy, Pillow."""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
SIDE, N = 5.0, 2048; PX = SIDE / N; rng = np.random.default_rng(12)

def noise(nu, nv, seed):      # smooth, sd 1, nu by nv humps a tile
    g = np.random.default_rng(seed).standard_normal((nv, nu)); y, x = np.mgrid[0:N, 0:N] / N; o = map_coordinates(g, [y * nv, x * nu], order=3, mode="grid-wrap"); return ((o - o.mean()) / o.std()).astype("f4")
def fractal(n, seed, oct_=4): return sum(noise(n * 2 ** k, n * 2 ** k, seed + k) * .55 ** k for k in range(oct_)) / 1.35
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

y, x = np.mgrid[0:N, 0:N].astype("f4") * PX; v = (y + .16 * noise(3, 2, 1) + .035 * noise(11, 6, 2) + .010 * noise(40, 20, 3)) % SIDE
cut = [0.0]
while cut[-1] < SIDE - .9: cut.append(cut[-1] + (rng.uniform(.55, 1.15) if rng.random() < .7 else rng.uniform(.14, .26)))
cut = np.array(cut); n = len(cut); i = np.searchsorted(cut, v, "right") - 1; lo, hi = cut[i], np.r_[cut[1:], SIDE][i]; thick = hi - lo; d = np.minimum(v - lo, hi - v)      # m to the bed's own edge
# joints: each bed is broken at its own places
u = x + .05 * noise(9, 14, 5) + .015 * noise(40, 50, 6); near = np.full((N, N), 9.0, "f4"); block = np.zeros((N, N), int)
for k in range(n):
    m = i == k; T = (np.r_[cut[1:], SIDE] - cut)[k]; js = np.sort(rng.uniform(0, SIDE, max(1, int(SIDE / (T * rng.uniform(1.6, 3.2)))))); q = u[m] % SIDE; j = np.searchsorted(js, q) % len(js); a = np.abs(q[:, None] - js[None]); a = np.minimum(a, SIDE - a).min(1); near[m] = a; block[m] = k * 97 + j
tone = rng.standard_normal(n * 97 + 97); out = rng.standard_normal(n * 97 + 97)
r = np.minimum(.045, thick * .4); edge = np.minimum(d, np.where(near < 9, near + .012 * noise(60, 60, 7), 9)); round_ = np.where(edge < r, r - np.sqrt(np.clip(r * r - (r - np.clip(edge, 0, None)) ** 2, 0, None)), 0)
base = rng.standard_normal(n)[i] * .022 + out[block] * .012; crack = np.abs(fractal(3, 30, 5)); crack2 = np.abs(fractal(5, 50, 5)); hold = step(-.3, .7, noise(4, 4, 60)); c = np.clip((1 - step(.004, .028, crack)) * hold + (1 - step(.004, .022, crack2)) * step(.7, 1.3, noise(4, 4, 61)), 0, 1)
h = base - round_ * 1.15 - .022 * c + .006 * fractal(12, 70, 5) + .0012 * noise(170, 170, 80); pit = step(1.35, 1.9, noise(110, 110, 90)) * step(.2, 1.2, noise(5, 5, 91)); h -= .008 * pit
patch = lambda f, s, w=.10: step(w, w + .10, fractal(f, s, 6) - .35)      # crusts: a clear edge, a little raised
cr1, cr2, cr3 = patch(4, 110), patch(5, 130), patch(6, 150); h += .004 * np.maximum(np.maximum(cr1, cr2), cr3)
wear = gaussian_filter(h, 9, mode="wrap"); open_ = np.clip(1 - np.clip((wear - h) / .022, 0, 1) * .8 - .35 * c - np.clip((gaussian_filter(h, 28, mode="wrap") - h) / .05, 0, .5), .08, 1)
col = np.ones((N, N, 3), "f4") * (.5 + .055 * tone[(i * 97)][..., None] + .03 * tone[block][..., None] + .03 * fractal(9, 170, 5)[..., None] + .16 * np.clip((h - wear) / .016, -.4, .6)[..., None])
hue = tone[(i * 97 + 55)][..., None]; col *= 1 + hue * np.array([.07, .015, -.05])      # beds run from cream to blue-grey
for m, k in ((cr1, (1.34, 1.24, 1.12)), (cr2, (1.12, .68, .86)), (cr3, (.80, .74, 1.04))): col = col * (1 - .6 * m[..., None]) + col * np.array(k) * .6 * m[..., None]
col *= (1 - .55 * c)[..., None] * (1 - .35 * pit)[..., None]
g = lambda a, ax: (np.roll(a, -1, ax) - np.roll(a, 1, ax)) / (2 * PX); nx, ny = -g(h, 1), -g(h, 0); nn = np.sqrt(nx ** 2 + ny ** 2 + 1); im = lambda a: np.clip(np.round(a * 255), 0, 255).astype("u1")
to = sys.argv[1]; os.makedirs(to, exist_ok=True); Image.fromarray(im(np.dstack([np.clip(col, 0, 1), open_]))[::-1]).save(os.path.join(to, "stone_c.png")); Image.fromarray(im(np.dstack([nx / nn, ny / nn, 1 / nn]) * .5 + .5)[::-1]).save(os.path.join(to, "stone_n.png")); print("mean", col.mean((0, 1)), "open", open_.mean(), "beds", n)

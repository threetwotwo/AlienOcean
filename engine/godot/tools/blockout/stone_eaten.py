#!/usr/bin/env python3
"""The First Cave's stone, for sides and tops (look/rock_surface.gdshader wide_*): broken relief, and pits from a few millimetres to 2.5 cm in loose groups with bare calm stone between. One height drives both the
bend of the light and the paint: a hollow is darker by its DEPTH, the same from every side. Relief shown by the light's direction alone drew brush strokes over every boulder (blind judges, five rounds, 25 Dec).
The broad colours are those of ledge_pores.py "carved". One tile, 3 m square, seamless. Writes eaten_c.png and eaten_n.png. Usage: stone_eaten.py <folder with carved_c.png> <out folder>. Needs numpy, Pillow."""
import os, sys
import numpy as np
from PIL import Image
CARVED, OUT = sys.argv[1:3]; N = 2048; LO, HI = 2.6, 8.5      # a pit's radius in pixels of 1.5 mm; at 26 they read as ink blots
rng = np.random.default_rng(8); f = np.fft.fftfreq(N); fx, fy = np.meshgrid(f, f); w = np.hypot(fx, fy); w1 = w.copy(); w1[0, 0] = 1
blur = lambda a, s: np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * np.pi ** 2 * w * w * s * s)).real
def noise(lo, hi, p):      # waves of lo to hi pixels, the long ones stronger by the power p
    A = (1 / w1) ** p * np.exp(-(w1 * lo) ** 4) * (1 - np.exp(-(w1 * hi) ** 4)); A[0, 0] = 0; q = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * A).real; return (q / q.std()).astype("f4")

where = np.clip((noise(150, 900, 1.5) + .1) / 1.3, 0, 1) ** 1.3      # where the borers settled; about half stays bare
rough = noise(4, 300, 1.9); pit = np.zeros((N, N), "f4"); taken = np.zeros((N, N), bool)
rad = np.sort(np.clip(LO * (1 - rng.random(9000)) ** (-1 / 2.4), LO, HI))[::-1]; X, Y = rng.integers(0, N, (2, 9000)); wob = [noise(14, 60, 1.5) for _ in (0, 1)]; many = 0
for x, y, R in zip(X, Y, rad):      # the big ones first, small ones in the room they leave
    if rng.random() > where[y, x] or taken[y, x]: continue
    m = int(R * 2.4) + 3; o = np.arange(-m, m + 1); I = np.ix_((y + o) % N, (x + o) % N); s = rng.uniform(.75, 1.0); t = rng.uniform(0, np.pi)
    a, b = o[None] + wob[0][I] * R * .22, o[:, None] + wob[1][I] * R * .22; d = np.hypot(a * np.cos(t) + b * np.sin(t), (b * np.cos(t) - a * np.sin(t)) / s) / R
    pit[I] = np.minimum(pit[I], -(R ** .6) * rng.uniform(.6, 1) * np.clip(1.25 - d, 0, 1) ** .8); taken[I] |= d < 1.5; many += 1
rel = noise(5, 40, 1.2) * .35 * (.4 + where) + noise(20, 140, 1.6) * .6 + rough * .4
band = lambda s: (lambda q: q / q.std())(blur(rel, s) - blur(rel, 3 * s)); deep = .5 * band(1.2) + .7 * band(4) + .7 * band(13); deep = np.clip(deep / deep.std(), -2.5, 1.8)      # over (+) or under (-) its own surroundings, at three sizes

c = np.asarray(Image.open(os.path.join(CARVED, "carved_c.png")).convert("RGBA")).copy(); col = np.stack([blur(c[..., k].astype("f4"), 14) for k in range(3)], -1)
m = np.exp(.12 * deep + 1.5 * np.maximum(pit / HI ** .6, -.45)); c[..., :3] = np.clip(col * (m / m.mean())[..., None], 0, 255)
h = rel * 1.6 + pit * 2.2; g = lambda ax: (np.roll(h, -1, ax) - np.roll(h, 1, ax)) / 2
carved = np.asarray(Image.open(os.path.join(CARVED, "carved_n.png")).convert("RGB"), "f4") / 127.5 - 1; k = carved[..., 0].std() / g(1).std(); n = np.stack([-g(1) * k, g(0) * k, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
os.makedirs(OUT, exist_ok=True); Image.fromarray(c).save(os.path.join(OUT, "eaten_c.png")); Image.fromarray(np.uint8(np.clip(n * 127.5 + 127.5, 0, 255))).save(os.path.join(OUT, "eaten_n.png")); print(many, "pits")

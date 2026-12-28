#!/usr/bin/env python3
"""quiet_stone.py 0.1.0 (rock cast, 28 Dec 2026): a close-up stone for rock whose own form carries the layers.

The canyon wall's tile (canyons/stone_c.png) has beds, long cracks and pink patches drawn into it: on a carved bed they lay across the real layers and looked like ink and meat (first pictures, 28 Dec). This one has none: worn lime stone with soft swellings, a fine grain and a few groups of shallow pits; its colour stays within a few parts of a hundred of grey, the mesh's own paint does the rest. It repeats without a seam.
usage: quiet_stone.py <folder> [--name quiet] [--size 1024] [--wide 2.4: m the tile covers in the game]
Out: <name>_c.png: paint as a factor round .5, alpha = how open; <name>_n.png: the relief's slopes. For a level's "ledges": "other": {"stone": <name>, "tile": wide}.
"""
import argparse, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('out')
    for n, v in (('name', 'quiet'), ('size', 1024), ('wide', 2.4), ('seed', 3)): ap.add_argument('--' + n, type=type(v), default=v)
    a = ap.parse_args(); n = a.size; px = a.wide / n; r = np.random.default_rng(a.seed); f = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.rfftfreq(n)[None]) / px      # waves a metre
    def noise(lo, hi, fall): s = np.where((f >= lo) & (f <= hi), np.maximum(f, 1e-6) ** -fall, 0); q = np.fft.irfft2(np.fft.rfft2(r.standard_normal((n, n))) * s, (n, n)); return q / q.std()
    G = lambda q, m: nd.gaussian_filter(q, m / px, mode='wrap'); swell, grain, fine = noise(1 / a.wide, 5, 1.6), noise(5, 60, 1.5), noise(40, 200, .6); H = .010 * swell + .0022 * grain + .0005 * fine      # m
    group = np.clip(noise(.8, 2.5, 1.) - .7, 0, 1); pit = np.zeros((n, n)); k = r.integers(0, n, (9000, 2)); k = k[r.random(len(k)) < group[tuple(k.T)] * .5]
    for (y, x), R in zip(k, r.lognormal(np.log(.009), .45, len(k))):      # shallow, no two alike, their rims worn round
        m = int(2.2 * R / px) + 2; d = np.mgrid[-m:m + 1, -m:m + 1] * px; t = r.uniform(0, np.pi); u, v = d[0] * np.cos(t) + d[1] * np.sin(t), d[1] * np.cos(t) - d[0] * np.sin(t); e = np.exp(-((u / R) ** 2 + (v / (R * r.uniform(.5, .9))) ** 2) ** 1.4); iy, ix = np.arange(y - m, y + m + 1) % n, np.arange(x - m, x + m + 1) % n; pit[np.ix_(iy, ix)] = np.maximum(pit[np.ix_(iy, ix)], e * min(R / .009, 1.6))
    H = H - .006 * pit; low = np.clip((G(H, .012) - H) / .004, -1, 1.5) * .5 + np.clip((G(H, .06) - H) / .014, -1, 1.5) * .5; paint = .5 * (1 - .20 * low + .05 * noise(.8, 4, 1.2) + .015 * fine); hue = .025 * noise(1 / a.wide, 3, 1.5)
    c = np.dstack([paint * (1 + hue), paint, paint * (1 - hue), np.clip(1 - .45 * np.clip(low, 0, 1), 0, 1)]); gy, gx = [np.roll(H, -1, k) - np.roll(H, 1, k) for k in (0, 1)]; s = np.dstack([-gx, gy, 0 * gx]) / (2 * px); s[..., 2] = 1; s /= np.linalg.norm(s, axis=2, keepdims=True)
    os.makedirs(a.out, exist_ok=True); im = lambda q: Image.fromarray((np.clip(q, 0, 1) * 255 + .5).astype('u1')); im(c).save(os.path.join(a.out, a.name + '_c.png')); im(s * .5 + .5).save(os.path.join(a.out, a.name + '_n.png')); print('pits', len(k), 'paint', c.reshape(-1, 4).mean(0).round(3), c.reshape(-1, 4).std(0).round(3), 'slope', np.hypot(gx, gy).mean() / (2 * px))


if __name__ == '__main__': main()

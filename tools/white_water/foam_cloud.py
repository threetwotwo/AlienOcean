#!/usr/bin/env python3
"""foam_cloud.py OUT.png [size 1024] [seed 7] : foam as soft cloudy wisps (29 Dec 2026; Gary: "I would be happy if the look can match sea of thieves. It's more fitting", "Soft cloudy wisps. Can you use cloud work?").
The game's own cloud laws (look/sky_map.glsl: cirrus_d, threads of a bent field in a wide one; puffs, round heads on the full parts; dens, a thin skin that lets light through and a full heart) worked out once on a tile that repeats.
The tile is 16 m wide; u runs down the wind, v along the crests, and the wisps are drawn out along v.
r = how full it is here (every value as often: a share m of the water lies under foam where r > 1 - m), g = the round heads' relief, ba = the slope of both / 2 + .5"""
import sys, numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
out = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 1024; rng = np.random.default_rng(int(sys.argv[3]) if len(sys.argv) > 3 else 7); M = 16.0
k = np.fft.fftfreq(N, M / N); KU, KV = np.meshgrid(k, k)
def noise(lo, hi, slope, along=1.0):      # waves of lo to hi metres, longer along v
    K = np.hypot(KU, KV * along); K[0, 0] = 1e9; a = np.fft.fft2(rng.standard_normal((N, N))) * np.where((K > 1 / hi) & (K < 1 / lo), K ** (-slope), 0.0); r = np.real(np.fft.ifft2(a)); return r / r.std()
def at(f, u, v): return map_coordinates(f, [np.mod(v, M) * N / M, np.mod(u, M) * N / M], order=1, mode='grid-wrap')
g = (np.arange(N) + 0.5) * M / N; U, V = np.meshgrid(g, g)
u, v = U.copy(), V.copy()
for lo, hi, far in ((2.0, 9.0, 0.34), (0.5, 2.5, 0.085), (0.12, 0.6, 0.018)): a, b = noise(lo, hi, 1.8), noise(lo, hi, 1.8); u, v = u + far * at(a, u, v), v + 1.2 * far * at(b, u, v)      # bent, three times
wide = at(noise(1.6, 9.0, 1.7, 1.5), u, v); fine = at(noise(0.05, 2.4, 1.45, 2.2), u, v)
def heads(size):
    n = int((M / size) ** 2); p = rng.random((n, 2)) * M; q = np.concatenate([p + np.array([i, j]) * M for i in (-1, 0, 1) for j in (-1, 0, 1)])
    uu, vv = U + 0.18 * size * at(noise(size, size * 5, 1.5), U, V), V + 0.18 * size * at(noise(size, size * 5, 1.5), U, V)
    return np.clip(1 - (cKDTree(q).query(np.stack([np.mod(uu, M).ravel(), np.mod(vv, M).ravel()], 1), workers=4)[0].reshape(N, N) / (0.75 * size)) ** 2, 0, 1)
puff = 0.55 * heads(0.62) + 0.30 * heads(0.27) + 0.15 * heads(0.12)
full = 0.74 * wide + 0.68 * fine; f = full + 0.70 * (puff - puff.mean()) * (1 / (1 + np.exp(-2.5 * (full - 0.4))))
f = gaussian_filter(f, 0.6 * N / 1024, mode='wrap'); r = np.empty(N * N); r[np.argsort(f.ravel(), kind='stable')] = (np.arange(N * N) + 0.5) / (N * N); r = r.reshape(N, N)
h = 0.07 * gaussian_filter(np.clip(full, -1.5, 2.5), N / 512, mode='wrap') + 0.05 * gaussian_filter(puff, N / 400, mode='wrap'); d = 2 * M / N
gu, gv = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / d, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / d
from PIL import Image
im = np.stack([r, np.clip(puff / np.percentile(puff, 99.5), 0, 1), np.clip(gu * 0.5 + 0.5, 0, 1), np.clip(gv * 0.5 + 0.5, 0, 1)], -1); Image.fromarray((im * 255 + 0.5).astype(np.uint8), 'RGBA').save(out)

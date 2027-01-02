#!/usr/bin/env python3
"""foam_bubbles.py OUT.png [size 1024] [seed 5] : foam from close by (1 Jan 2027; Gary: "Need close up shots of foam."). Seen from a few metres the cloud tile (foam_cloud.py) was marbled oil: its threads are bent noise, and
foam that near is a raft of bubbles in which holes open. So it is made that way: holes of all sizes, packed until none fits, each growing at a pace of its own size: what is left between them is a lace with round windows, thick
where three of them meet, then threads, then scraps. Over it lie bubbles, packed the same way; a bubble is whole or gone, so every rim is made of them.
The tile is M = 2.56 m wide. r = how late this spot falls bare (every value as often: a share m of the water lies under foam where r > 1 - m), g = how high the foam stands, ba = its slope / 2 + .5"""
import sys, numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image
out = sys.argv[1]; N = int(sys.argv[2]) if len(sys.argv) > 2 else 1024; rng = np.random.default_rng(int(sys.argv[3]) if len(sys.argv) > 3 else 5); M = 2.56; px = M / N
def rank(f): r = np.empty(N * N); r[np.argsort(f.ravel(), kind='stable')] = (np.arange(N * N) + 0.5) / (N * N); return r.reshape(N, N)
def noise(lo, hi, slope):
    k = np.fft.fftfreq(N, px); KU, KV = np.meshgrid(k, k); K = np.hypot(KU, KV); K[0, 0] = 1e9; r = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.where((K > 1 / hi) & (K < 1 / lo), K ** (-slope), 0.0))); return r / r.std()
def pack(r_max, r_min, steps, tries, gap, few=0.0):      # balls that do not touch, the great ones first (few: how much rarer the great ones are)
    gap_to = np.full((N, N), 1e3); c = []
    for r in np.geomspace(r_max, r_min, steps):
        for _ in range(tries if few == 0 else min(int(tries * (r_max / r) ** few), 200000)):
            i, j = rng.integers(N, size=2); rr = r * rng.uniform(0.88, 1.12)
            if gap_to[j, i] < rr * (1 + gap): continue
            rr = min(rr * 1.25, gap_to[j, i] / (1 + gap)); c.append((i, j, rr)); w = min(int((rr + 2.2 * r_max) / px) + 2, N // 2); a = np.arange(-w, w); d = np.hypot(*np.meshgrid(a, a)) * px - rr; jj, ii = np.ix_((j + a) % N, (i + a) % N); gap_to[jj, ii] = np.minimum(gap_to[jj, ii], d)
    return np.array(c)
def near(c, reach, power):      # for every spot: how far off the nearest ball is, in its own radii; and which one
    f = np.full((N, N), 9.0); who = np.zeros((N, N), int)
    for n, (i, j, r) in enumerate(c):
        w = min(int(r * reach / px) + 2, N // 2); a = np.arange(-w, w); d = np.hypot(*np.meshgrid(a, a)) * px / r * (r / r0) ** power; jj, ii = np.ix_((int(j) + a) % N, (int(i) + a) % N); o = f[jj, ii]; s = d < o; o[s] = d[s]; f[jj, ii] = o; q = who[jj, ii]; q[s] = n; who[jj, ii] = q
    return f, who
r0 = 0.1; holes = pack(0.30, 0.016, 26, 900, 0.03); W, _ = near(holes, 3.2, -0.12)      # (-.12: a small hole opens a little later than a great one)
g = np.arange(N); U, V = np.meshgrid(g, g); bu, bv = noise(0.2, 1.2, 1.5), noise(0.2, 1.2, 1.5); fu, fv = noise(0.05, 0.3, 1.5), noise(0.05, 0.3, 1.5)      # the water under it runs: no window stays a circle
W = map_coordinates(W, [V + (0.045 * bv + 0.006 * fv) / px, U + (0.070 * bu + 0.006 * fu) / px], order=1, mode='grid-wrap')
bub = pack(0.0190, 0.0030, 20, 110, 0.0, 3.9)      # (mostly small ones, a great one here and there; as many great ones as would fit lay in rows like a honeycomb)
r0 = 0.01; B, who = near(bub, 2.4, 0.0); ij = bub[:, :2].astype(int); own = W[ij[:, 1], ij[:, 0]][who]; dome = np.sqrt(np.clip(1 - np.minimum(B, 1) ** 2, 0, 1)) * (bub[:, 2][who] / 0.0100) ** 0.8
L = 0.55 * W + 0.45 * own + 0.07 * (dome - dome.mean()) + 0.055 * noise(0.03, 0.25, 1.2); lace = rank(gaussian_filter(L, 0.5, mode='wrap'))
thick = gaussian_filter(np.clip(W, 0, 1.6), 0.012 / px, mode='wrap'); thick = (thick - thick.min()) / (np.percentile(thick, 99.5) - thick.min())
h = 0.055 * np.clip(thick, 0, 1.1) + 0.0030 * gaussian_filter(dome, 0.8, mode='wrap') + 0.010 * (noise(0.08, 0.6, 1.5)); d = 2 * px; hs = gaussian_filter(h, 0.8, mode='wrap'); gu, gv = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) / d, (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) / d
hi = (h - np.percentile(h, 0.5)) / (np.percentile(h, 99.5) - np.percentile(h, 0.5)); im = np.stack([lace, np.clip(hi, 0, 1), np.clip(gu * 0.5 + 0.5, 0, 1), np.clip(gv * 0.5 + 0.5, 0, 1)], -1); Image.fromarray((im * 255 + 0.5).astype(np.uint8), 'RGBA').save(out)
print(len(holes), 'holes', len(bub), 'bubbles, slope rms %.2f' % np.hypot(gu, gv).std())

"""How foam dies 0.1.0 (29 Dec 2026). Gary on film 3: "And make sure they die off in a good way".
A sheet of foam does not fade: holes open in it where water wells up, they grow, the foam between them is pushed together
into walls (lace), the walls thin, tear into threads and clots, and those go last. So this tile holds, for every spot,
WHEN it opens: holes of all sizes are born one after the other, each grows at its own pace from its own middle, and a spot
opens when the first of them reaches it. Read against how much foam is left (0..1), one tile gives every age, and the
same holes grow from picture to picture. Evened out so that the share of white is just that number.
One tile, L metres, repeats without a seam.  R = how long it lasts (0 opens first, 1 goes last).
Use: python foam_age.py out.png [preview.png]"""
import sys, numpy as np
from PIL import Image
N, L = 512, 4.0
rng = np.random.default_rng(5); m = L / N; yy, xx = np.mgrid[0:N, 0:N] * m
def noise(cell, seed):      # smooth, repeats with the tile
    r = np.random.default_rng(seed); k = max(1, int(round(L / cell))); g = r.normal(size=(k, k)); f = np.zeros((N, N), complex); G = np.fft.fft2(g); q = np.fft.fftfreq(k, 1 / k).astype(int)
    for i, a in enumerate(q):
        for j, b in enumerate(q): f[a % N, b % N] = G[i, j]
    o = np.fft.ifft2(f * np.exp(-0.5 * ((np.fft.fftfreq(N, 1 / N)[:, None] / (0.5 * k)) ** 2 + (np.fft.fftfreq(N, 1 / N)[None] / (0.5 * k)) ** 2))).real; return o / o.std()
wx = 0.055 * noise(0.5, 1) + 0.016 * noise(0.12, 2) + 0.005 * noise(0.04, 3); wy = 0.055 * noise(0.5, 4) + 0.016 * noise(0.12, 5) + 0.005 * noise(0.04, 6)
T = np.full((N, N), 9.0)
#        size m, how many per m2, born from..to (0..1 of the foam's life), grows m per life
for size, dens, t0, t1, v in [(0.55, 3.2, 0.02, 0.35, 0.52), (0.24, 13.0, 0.10, 0.60, 0.28), (0.10, 60.0, 0.22, 0.80, 0.14), (0.045, 260.0, 0.35, 0.92, 0.07)]:
    had = np.zeros((0, 2))
    for q in range(int(dens * L * L)):
        c = rng.random((12 if size > 0.05 else 4, 2)) * L      # each new hole opens where there is room (the best of a dozen tries), as wells of water do
        if len(had): d = np.abs(c[:, None] - had[None]); d = np.minimum(d, L - d); c = c[np.argmax((d ** 2).sum(-1).min(1))][None]
        cx, cy = c[0]; had = np.vstack([had, c[:1]]); b = rng.uniform(t0, t1); g = v * rng.uniform(0.6, 1.5); R = (1.15 - b) * g + 0.12; e = rng.uniform(0.7, 1.4); a = rng.uniform(0, np.pi); k = int(min(np.ceil(R / m) + 14, N // 2 - 1)); o = np.arange(-k, k + 1); ix, iy = int(cx / m), int(cy / m); s = np.ix_((iy + o) % N, (ix + o) % N)
        dx = (o[None] * m + ix * m - cx) + wx[s]; dy = (o[:, None] * m + iy * m - cy) + wy[s]; u = (dx * np.cos(a) + dy * np.sin(a)) * e; w = (-dx * np.sin(a) + dy * np.cos(a)) / e
        T[s] = np.minimum(T[s], b + np.sqrt(u * u + w * w) / g)
T += 0.045 * noise(0.16, 7) + 0.03 * noise(0.05, 8)      # walls hold in some places longer: they end as threads and clots
def soft(a, w): return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * w / m) ** 2 * (np.fft.fftfreq(N)[:, None] ** 2 + np.fft.fftfreq(N)[None] ** 2))).real
lo = soft(T, 0.42); T = (T - lo) / np.sqrt(soft((T - lo) ** 2, 0.42)) + 0.10 * noise(0.9, 10)      # every square metre has its share of holes: where foam lies thick or thin is the sea's to say, not the tile's
r = np.empty(N * N); r[np.argsort(T.ravel())] = (np.arange(N * N) + 0.5) / (N * N); A = r.reshape(N, N)
Image.fromarray((A * 255).astype(np.uint8)).save(sys.argv[1])
if len(sys.argv) > 2:
    o = [np.clip((A - (1 - c)) / 0.10, 0, 1) for c in (0.9, 0.7, 0.5, 0.3, 0.15, 0.06)]; Image.fromarray((np.vstack([np.hstack(o[:3]), np.hstack(o[3:])]) * 255).astype(np.uint8)).save(sys.argv[2])

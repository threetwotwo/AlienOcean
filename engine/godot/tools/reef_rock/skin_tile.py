#!/usr/bin/env python3
"""skin_tile.py 0.1.0 (reef rock, 22 Dec 2026): what a dead reef rock looks like at arm's length, as one seamless 0.30 m tile.
Grown in the order it happens: a massive coral's cups crowd each other into a comb (each cup about 9 mm); it dies and the sea wears the walls down,
more here, less there; smooth coralline crusts settle, spread until they meet, and end in a raised lobed lip; borers open small holes in families
where no crust protects the rock. So most of the tile is calm crust, with islands of old cups between (R10: no noise, every mark has a maker).
usage: skin_tile.py <out dir>   -> T_Rock_Grown_{BC,N,ORM}.png (BC = brightness only, ORM.b = height, as the other detail tiles)
"""
import sys, os
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
N, TILE = 1024, 0.30; PX = TILE / N
rng = np.random.default_rng(5); yy, xx = (np.mgrid[0:N, 0:N] + 0.5) * PX

def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(size, octaves, seed):
    """seamless smooth noise, about -1..1; size = its largest feature (m)"""
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N, 1 / N); k = np.hypot(*np.meshgrid(f, f)) * size / TILE
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * np.where((k > 0.3) & (k < 2.0 ** octaves), 1 / np.maximum(k, 0.7) ** 1.7, 0)).real; return z / z.std() / 2
def blur(z, m):
    f = np.fft.fftfreq(N, PX); return np.fft.ifft2(np.fft.fft2(z) * np.exp(-2 * np.pi ** 2 * m * m * np.add.outer(f ** 2, f ** 2))).real
def near(P, k, x=xx, y=yy):
    T = cKDTree(P % TILE, boxsize=TILE); return T.query(np.c_[x.ravel() % TILE, y.ravel() % TILE], k=k, workers=-1)

def cups(size):
    """a comb: founders bud into the free room until every cup is crowded (relaxed cells), then the walls stand between them"""
    n = int((TILE / size) ** 2); P = rng.uniform(0, TILE, (n, 2))
    for q in range(6):
        _, o = near(P, 1); dx = (xx.ravel() - P[o, 0] + TILE / 2) % TILE - TILE / 2; dy = (yy.ravel() - P[o, 1] + TILE / 2) % TILE - TILE / 2; c = np.maximum(np.bincount(o, minlength=n), 1)
        P = (P + 0.7 * np.c_[np.bincount(o, dx, n) / c, np.bincount(o, dy, n) / c]) % TILE
    wx, wy = noise(0.03, 2, 3) * 0.0012, noise(0.03, 2, 4) * 0.0012; d, o = near(P, 2, xx + wx, yy + wy); d = d.reshape(N, N, 2); o = o[:, 0].reshape(N, N)
    wall = np.exp(-((d[..., 1] - d[..., 0]) / (0.20 * size)) ** 2); a = np.arctan2((yy - P[o, 1] + TILE / 2) % TILE - TILE / 2, (xx - P[o, 0] + TILE / 2) % TILE - TILE / 2)
    septa = (0.5 + 0.5 * np.cos(a * 12 + o)) * ss(d[..., 0], 0.10 * size, 0.30 * size); return wall, septa, ss(d[..., 0], 0.0, 0.32 * size)

def crusts(n):
    """settlers of different age; each spreads at its own pace, runs ahead where the rock suits it, and stops at a neighbour's edge"""
    P = rng.uniform(0, TILE, (n, 2)); R = rng.uniform(0.012, 0.034, n) * (1 + 0.6 * (rng.random(n) > 0.75)); x, y = xx + noise(0.05, 2, 8) * 0.007 + noise(0.012, 1, 9) * 0.0012, yy + noise(0.05, 2, 10) * 0.007 + noise(0.012, 1, 11) * 0.0012
    d, o = near(P, 6, x, y); s = R[o] - d; b = np.sort(s, 1); i = np.argmax(s, 1); return s.max(1).reshape(N, N), (b[:, -1] - np.maximum(b[:, -2], 0)).reshape(N, N), o[np.arange(N * N), i].reshape(N, N), R

def grow():
    wall, septa, floor = cups(0.0095); worn = ss(noise(0.10, 2, 20), -0.7, 0.5)            # 1 = walls worn flat
    h = 0.0011 * (0.55 * wall + 0.16 * septa * (1 - worn) + 0.45 * floor) * (1 - 0.72 * worn) - 0.0002 * worn
    m, meet, who, R = crusts(34); cov = ss(m, 0.0, 0.0011); lip = np.exp(-(np.maximum(m - 0.0016, 0) / 0.0030) ** 2) * cov; seam = np.exp(-(meet / 0.0011) ** 2) * cov
    crust = 0.0011 + 0.0009 * lip + 0.00006 * np.cos(m / 0.0042 * 2 * np.pi) * np.exp(-m / 0.018) - 0.0006 * seam + noise(0.035, 1, 30) * 0.00025
    h = h * (1 - cov) + (0.35 * blur(h, 0.004) + crust) * cov
    hole = np.zeros((N, N)); w = (1 - cov) * (0.3 + worn)                                   # borers: families, where nothing covers the rock
    for f in range(3):
        c = np.unravel_index(rng.choice(N * N, p=(w / w.sum()).ravel()), (N, N)); cx, cy = xx[c], yy[c]
        for q in range(rng.integers(3, 6)):
            px, py, r = cx + rng.normal(0, .014), cy + rng.normal(0, .014), rng.uniform(0.0011, 0.0021); d = np.hypot((xx - px + TILE / 2) % TILE - TILE / 2, (yy - py + TILE / 2) % TILE - TILE / 2); hole = np.maximum(hole, 1 - ss(d, 0.7 * r, 1.15 * r))
    h = h - 0.0035 * hole; tone = np.random.default_rng(2).uniform(-1, 1, len(R))[who]
    l = 1 + cov * (0.035 + 0.05 * tone + 0.10 * lip - 0.10 * seam) + (1 - cov) * (-0.05 + 0.10 * wall * (1 - worn) - 0.16 * (1 - floor) * (1 - 0.8 * worn)) - 0.45 * hole
    return h, l, cov

if __name__ == '__main__':
    h, l, cov = grow(); out = sys.argv[1]; os.makedirs(out, exist_ok=True); h = blur(h, 0.00025); l = blur(l, 0.0002)
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * PX), (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * PX); n = np.dstack([-gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    H = np.clip((h - np.median(h)) / 0.004 + 0.5, 0, 1); L = np.clip(0.5 * l / l.mean(), 0, 1); sv = lambda a, s: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(out, f'T_Rock_Grown_{s}.png'))
    sv(np.dstack([L] * 3), 'BC'); sv(n * 0.5 + 0.5, 'N'); sv(np.dstack([np.ones_like(H), np.full_like(H, .85), H]), 'ORM')
    print('crust cover %.2f, slope p50 %.2f p95 %.2f, brightness spread %.3f, mean %.3f' % (cov.mean(), *np.percentile(np.hypot(gx, gy), [50, 95]), (l / l.mean()).std(), L.mean()))

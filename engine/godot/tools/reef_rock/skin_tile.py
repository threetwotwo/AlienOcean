#!/usr/bin/env python3
"""skin_tile.py 0.3.0 (reef rock, 25 Dec 2026): what a dead reef rock looks like at arm's length, as two seamless 0.60 m tiles; and a living one's (Rock_Living, cover.py).
Top (Rock_Grown): what lies in the sun is grazed every day, so it is calm: broad worn swells and a few shallow dimples, nothing else.
Wall (Rock_Grown_Wall): where grazers do not reach, the stone dissolves in patches: soft hollows a few centimetres wide with small ones among them,
clean stone between the patches. The rock material shows the wall tile on walls, under lips and in creases, the top tile on lit tops.
0.1.0 drew the outlines of crusts; at a metre they read as flaking plaster (both critics, 22 Dec), so no mark here has an outline (R10).
Living: tufts of turf and small soft bodies, 1 to 4 cm wide, round on top, meeting in soft creases; the light sits on the tips, the creases are deep.
usage: skin_tile.py <out dir>   -> T_Rock_{Grown,Grown_Wall,Living}_{BC,ORM}.png (BC = brightness only, ORM.g = 0.5 = leaves the coat as it is, ORM.b = height)
"""
import sys, os
import numpy as np
from PIL import Image
N, TILE, DEEP = 1024, 0.60, 0.010; PX = TILE / N   # DEEP = the height (m) that fills the ORM.b range
yy, xx = (np.mgrid[0:N, 0:N] + 0.5) * PX

def noise(size, octaves, seed):
    """seamless smooth noise, about -1..1; size = its largest feature (m)"""
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N, 1 / N); k = np.hypot(*np.meshgrid(f, f)) * size / TILE
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * np.where((k > 0.3) & (k < 2.0 ** octaves), 1 / np.maximum(k, 0.7) ** 1.7, 0)).real; return z / z.std() / 2

def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def band(size, seed):
    """seamless noise of one size of feature (m), about -1..1: where the stone happens to be softer"""
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N, 1 / N); k = np.hypot(*np.meshgrid(f, f)) * size / TILE
    z = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * np.exp(-((k - 0.8) / 0.28) ** 2)).real; return z / z.std() / 2

def top(): return 0.0013 * noise(0.16, 2, 20), 1 + 0.035 * noise(0.12, 2, 22)

def wall():
    # stone dissolves where it is softer and where it has begun: round hollows of 2 to 4 cm in loose patches, one soft slope from rim to floor
    old = ss(noise(0.30, 1, 40), -0.45, 0.60); soft = lambda n, t: np.clip(n - t, 0, None) ** 1.4; big = soft(band(0.052, 41) + 0.35 * old, 0.42) * old; small = soft(band(0.030, 42) + 0.35 * old, 0.62) * old
    d = big + 0.55 * small; d = d / (1 + 0.7 * d); return 0.0014 * noise(0.13, 2, 30) - 0.0095 * d, 1 + 0.035 * noise(0.10, 2, 32) - 0.55 * d

def living():
    up = 0.35 * noise(0.20, 2, 50); b = lambda size, seed: np.clip(np.sqrt(band(size, seed) ** 2 + 0.02) * 1.5 - 0.2, 0, 1.4)  # a wave folded up at zero: round bodies, a crease where they meet
    d = b(0.046, 51) * (0.75 + 0.5 * up) + 0.32 * b(0.022, 52) + 0.10 * b(0.011, 53); d /= np.percentile(d, 99); return 0.0085 * (d - 0.5), 0.70 + 0.55 * ss(d, 0.05, 0.95) + 0.05 * noise(0.12, 2, 54)

if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); sv = lambda a, s: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(out, 'T_Rock_%s.png' % s))
    for tag, (h, l) in (('Grown', top()), ('Grown_Wall', wall()), ('Living', living())):
        H = np.clip((h - np.median(h)) / DEEP + (0.5 if tag == 'Living' else 0.7), 0, 1); L = np.clip(0.5 * l / l.mean(), 0, 1); s = np.hypot(np.gradient(h, PX, axis=0), np.gradient(h, PX, axis=1))
        sv(np.dstack([L] * 3), tag + '_BC'); sv(np.dstack([np.ones_like(H), np.full_like(H, .5), H]), tag + '_ORM'); print('Rock_%s: slope p50 %.2f p95 %.2f, brightness spread %.3f, mean %.3f' % (tag, *np.percentile(s, [50, 95]), (l / l.mean()).std(), L.mean()))

"""Ripples and shell sand for the lagoon's own floor (lagoon floor thread, 23 Dec 2026), used by game_floor.py --ripples.

The lagoon's swell (SeaSpectrum.LAGOON) turns the sand into low wave ripples (ripples.py), crests across the way it runs. They lie on open sand only: grass and
coral still the water over them, a rock's foot is scoured smooth, and in patches they wash out by themselves."""
import json, math, os
import numpy as np
from scipy import ndimage
from ripples import Ripples, shell_share

WAVE, HEIGHT, SWELL_DEG = 0.56, 0.085, 40.0      # m, m, degrees in the world's x and z (SeaSpectrum.LAGOON.swell_deg)
FOOT, GRASS = (0.08, 0.5), (0.15, 0.8)           # m from rock or coral ground / from the nearest leaf's foot: none up to the first, full from the second
MOST, PAINT, GRAIN_M = 0.7, np.array([.875, .785, .64]) ** 2.2, 0.5      # share of shell in the best hollow; its dry paint, nearer the sand's than in the garden (the lagoon's sand is darker); width of the tile of pieces, m (finer than the garden's .8)
SLOPE = 2.0      # the sun's slope gain this floor asks of the ground shader (slope_k)


def smooth(e0, e1, x): x = np.clip((x - e0) / (e1 - e0), 0, 1); return x * x * (3 - 2 * x)


def grass_roots(man, godot):
    """Every leaf's foot of the lagoon's meadows, layout x and y: the tiles of the layout (seagrass_meadow.json) and the big beds (meadow_beds.bin)."""
    out = []; T = json.load(open(os.path.join(godot, 'world_dress/seagrass_meadow.json')))['tiles']
    for it in man['items']:
        L = T.get(it['p'])
        if not L: continue
        v = np.array(L)[:, [0, 2]]; a = float(it.get('rot', 0.0)); c, s = math.cos(a), math.sin(a)
        out.append(np.c_[v[:, 0] * c + v[:, 1] * s + it['at'][0], v[:, 0] * s - v[:, 1] * c + it['at'][1]])
    b = open(os.path.join(godot, 'assets/world/meadow/meadow_beds.bin'), 'rb').read(); n = int(np.frombuffer(b[8:12], '<u4')[0]); h = json.loads(b[16:16 + n]); q = h['square']
    R = np.frombuffer(b[16 + n:], '<u2').reshape(-1, 8)
    for i, j, at, k in h['squares']: r = R[at:at + k]; out.append(np.c_[(i + r[:, 0] / 65535) * q, -(j + r[:, 1] / 65535) * q])
    return np.concatenate(out)


def lay(G, W, man, sand, hard, edge, godot):
    """-> ripples (m, added to the sand), share of coarse shell sand, both on the layout grid G; hard: True where rock, coral or grown stone stands"""
    a = math.radians(SWELL_DEG); u, w = math.cos(a), math.sin(a); R = Ripples(3, WAVE, HEIGHT, (W.c * u - W.s * w, -(W.s * u + W.c * w)))      # the swell's way, turned into the layout
    g = grass_roots(man, godot); i, j = np.rint(G.ij(g[:, 0], g[:, 1])).astype(int); ok = (i >= 0) & (j >= 0) & (i < sand.shape[0]) & (j < sand.shape[1])
    m = np.ones(sand.shape, bool); m[i[ok], j[ok]] = False; open_ = smooth(*GRASS, ndimage.distance_transform_edt(m) * G.r) * smooth(*FOOT, ndimage.distance_transform_edt(~hard) * G.r) * edge
    gy, gx = np.gradient(sand, G.r); open_ *= 1 - smooth(.2, .45, np.hypot(gx, gy))         # not on a bank steeper than about 15 degrees
    h = R(G.X, G.Y) * open_; hy, hx = np.gradient(sand + h, G.r); n = np.sqrt(1 + hx ** 2 + hy ** 2)
    share = shell_share(R, G.X, G.Y, h, -(hx * R.d[0] + hy * R.d[1]) / n, MOST, 0.0) * edge
    print('ripples on %.0f %% of the sand, shell sand on %.0f %%, grass feet %d' % (100 * (open_ > .5)[~hard].mean(), 100 * share[~hard].mean(), len(g)))
    return h, share, open_

"""Where the calm garden's stones and corals meet its sand (floor thread, 25 Dec 2026).

Beside a film still the garden looked unfinished first of all here: each stone met the sand in one sharp line, often with a dark gap under its lower edge. Sand that
a swell moves does not lie like that. It heaps up on the side the waves come from, is washed out a little on the lee side, and what is too coarse to be carried,
broken coral and shell, stays in the seam. This works all three out from the scene itself, so a new scene only needs a new run.

  Feet(things, base)     things = the level's scene (garden_scene.json), base(points [n, 2]) -> the ground without banks, m
    .bank(Q)             how much higher (or lower) the sand lies there, m
    .share(Q)            how much of the ground coarse shell sand covers, 0 to 1
    .on_sand             (thing, place) of all that stands on open sand and has to rise with it
    .gap(Q)              m to the nearest stone's foot (less than 0: under the stone)
Frame: the key picture's (x right, y away, z up, sand under the camera at 0)."""
import os
import numpy as np, trimesh
from scipy.interpolate import RegularGridInterpolator
from scipy.ndimage import binary_fill_holes, distance_transform_edt, gaussian_filter, maximum_filter, minimum_filter

GODOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../engine/godot'))
LO, HI, CELL = np.array([-28., -34.]), np.array([38., 34.]), .05      # m: the reef, her way in and the sand round them
FROM = np.array([-.55, -.83])                                        # where the swell comes from: the ripples' own (garden_ground.py)
RISE, PER_M, MOST = .05, .06, .15                                    # m the sand climbs a stone's weather side: at the least, more for each metre the stone stands high, at the most
FILL = .10                                                           # m: a stone's belly lower than this over the ground has sand packed under it
TOE = .06                                                            # m: what stands lower than this over the sand at a stone's rim is covered
REACH = 3.4                                                          # a bank runs out this many times its height: its steepest sand lies at 30 degrees
SEAM = .5                                                            # m: past this no coarse grain is left
MEET = 2.0                                                           # m round the picture's own middle: girl and snapper are framed there, so its open sand keeps its height


def load(file):
    """A piece's corners (z up) and triangles, all its parts together."""
    m = trimesh.load(os.path.join(GODOT, file), force='mesh', process=False); v = np.asarray(m.vertices); return np.c_[v[:, 0], -v[:, 2], v[:, 1]], np.asarray(m.faces)


def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def noise(shape, metres, seed): f = gaussian_filter(np.random.default_rng(seed).normal(size=shape), metres / CELL / 2, mode='wrap'); return f / f.std()


class Feet:
    def __init__(self, things, base, seed=4):
        x, y = np.arange(LO[0], HI[0] + CELL, CELL), np.arange(LO[1], HI[1] + CELL, CELL); X, Y = np.meshgrid(x, y); Q = np.c_[X.ravel(), Y.ravel()]; g = base(Q).reshape(X.shape); 
        self.x, self.y, self.g = x, y, g; top, low = np.full(X.shape, -1e3), np.full(X.shape, 1e3)
        for t in things:
            if t['kind'] != 'stone': continue
            V, F = load(t['file'])
            for p in t['places']:
                p = np.array(p).reshape(3, 4); m = trimesh.Trimesh(V @ p[:, :3].T * t.get('fit', 1.0) + p[:, 3], F, process=False); s, _ = trimesh.sample.sample_surface(m, int(min(m.area * 5000, 900000)), seed=seed); s = s[((s[:, :2] > LO) & (s[:, :2] < HI)).all(1)]
                j, i = ((s[:, 1] - LO[1]) / CELL).round().astype(int), ((s[:, 0] - LO[0]) / CELL).round().astype(int); np.maximum.at(top, (j, i), s[:, 2]); np.minimum.at(low, (j, i), s[:, 2])
        # The foot as she sees it: these stones are round below, so the line where they touch the ground lies hidden under their belly. Sand fills that hollow as far
        # out as the belly hangs lower than a bank is high; only from there on is there open sand.
        over = maximum_filter(top, 3) - g; low = minimum_filter(low, 3) - g; inside = binary_fill_holes((over > .05) & (low < FILL)); self.over = over
        self.d = d = (distance_transform_edt(~inside) - distance_transform_edt(inside)) * CELL; self.under = np.where((over > .05) & ~inside, low, 9.)
        # a stone's height by its foot, and how far that foot looks into the swell
        high = np.clip(maximum_filter(np.where(inside, over, 0), int(1.2 / CELL)), 0, 3); gy, gx = np.gradient(gaussian_filter(d, .25 / CELL), CELL); face = (gx * FROM[0] + gy * FROM[1]) / np.linalg.norm(FROM); weather = smooth(-.35, .55, face); wild = np.clip(1 + .35 * noise(X.shape, 1.3, seed), .45, 1.25)
        H = gaussian_filter(np.minimum((RISE + PER_M * high) * (.25 + .75 * weather) * wild, MOST), .12 / CELL)
        lip = maximum_filter(np.where(inside & (low > 0) & (low < FILL), low + .02, 0), int(.35 / CELL)); H = np.maximum(H, gaussian_filter(lip, .1 / CELL))      # no slit stays open under a stone's lower lip, on the lee side either
        u = np.maximum(self.d, 0); w = np.maximum(-self.d, 0)
        z = H * np.clip(1 - u / (REACH * H), 0, 1) ** 2 * (1 - smooth(.35, .9, w)) - .045 * (1 - weather) * np.exp(-((u - .24) / .13) ** 2) * (self.d > 0) * smooth(.3, 1., high)
        # corals that stand on open sand: a low cushion round each foot
        c, r = [], []; self.on_sand = []
        for t in things:
            if t['kind'] in ('stone', 'sand'): continue
            V = None
            for l, p in enumerate(t['places']):
                p = np.array(p).reshape(3, 4); a = p[:2, 3]
                if not ((a > LO + .5) & (a < HI - .5)).all(): continue
                j, i = ((a[::-1] - LO[::-1]) / CELL).round().astype(int)
                if inside[j, i] or abs(p[2, 3] - g[j, i]) > .15 or abs(np.linalg.det(p[:, :3])) < 1e-9: continue
                self.on_sand.append((t, l))
                if t['kind'] == 'shell' or 'file' not in t or 'PACK ONLY' in t['file']: continue
                if V is None: V, _ = load(t['file'])
                v = V @ p[:, :3].T * t.get('fit', 1.0) + p[:, 3]; low = v[np.abs(v[:, 2] - g[j, i]) < .06]
                if len(low) > 8: c.append(a); r.append(np.clip(np.percentile(np.hypot(*(low[:, :2] - a).T), 70), .03, .5))
        self.corals = len(c); self.coral = np.full(X.shape, 9.)
        for a, b in zip(c, r):
            j, i = ((a[::-1] - LO[::-1]) / CELL).round().astype(int); k = int((b + .6) / CELL); s = np.s_[max(j - k, 0):j + k + 1, max(i - k, 0):i + k + 1]; self.coral[s] = np.minimum(self.coral[s], np.hypot(X[s] - a[0], Y[s] - a[1]) - b)
        e = np.maximum(self.coral, 0); z = np.maximum(z, np.where(z >= -.001, .045 * np.clip(1 - e / .16, 0, 1) ** 2 * wild, z)); meet = 1 - smooth(MEET + .1, MEET + .6, np.hypot(X, Y))
        kept = np.clip(z, -.015, .015 + (MOST - .015) * np.clip(1 - (self.d - .12) / .12, 0, 1)); z = z + (kept - z) * meet
        toe = np.where((over > -.03) & (over < TOE) & (d < .6), over + .015, -1); z = gaussian_filter(np.maximum(z, toe), .03 / CELL)      # a stone's nearly level toe goes under the sand: left out, it lies there like a cut-out sheet
        near = np.minimum(np.maximum(self.d, 0), e + .04); patch = np.clip(.55 + .45 * noise(X.shape, .45, seed + 1), .05, 1.2); s = np.exp(-(near / .17) ** 1.4) * patch * (1 - smooth(.8 * SEAM, SEAM, near)); self.seam = np.clip(s, 0, 1)
        f = lambda a, fill: RegularGridInterpolator((y, x), a, bounds_error=False, fill_value=fill); self._z, self._s, self._d = f(z, 0.), f(self.seam, 0.), f(self.d, 9.); self._o = f(over, -9.); self.z = z

    def bank(self, Q): return self._z(Q[:, ::-1])
    def share(self, Q): return self._s(Q[:, ::-1])
    def gap(self, Q): return self._d(Q[:, ::-1])
    def buried(self, Q): return self._o(Q[:, ::-1])      # m of stone over the ground: nobody sees the sand there

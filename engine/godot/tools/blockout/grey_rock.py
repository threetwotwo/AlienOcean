"""Rock for the grey test levels, grown as numbers: a solid minus its water, walked over by marching cubes, and the record's mesh file.
Used by low_way_level.py and home_caves_level.py. Needs numpy, scipy, scikit-image."""
import base64, gzip, math, os
import numpy as np
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes
CELL = 0.5                                        # m: the rock's grid

def noise(shape, lam, seed):                      # smooth value noise, lam in cells, sd 1
    r = np.random.default_rng(seed); n = [int(math.ceil(s / lam)) + 4 for s in shape]; g = r.standard_normal(n)
    out = map_coordinates(g, np.meshgrid(*[np.arange(s) / lam + 1.5 for s in shape], indexing="ij"), order=3, mode="reflect"); return out / out.std()
def smax(a, b, k): h = np.clip(.5 + .5 * (a - b) / k, 0, 1); return b * (1 - h) + a * h + k * h * (1 - h)
def smin(a, b, k): return -smax(-a, -b, k)

def mesh(sd, o):                                  # solid where sd > 0; o = map x, y, z of cell 0
    v, t, _, _ = marching_cubes(np.pad(sd, 1, constant_values=-1.0), 0.0, spacing=(CELL,) * 3); v = v - CELL + np.array(o); t = t[:, ::-1]
    n = np.zeros_like(v); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for k in range(3): np.add.at(n, t[:, k], f)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; c = v[t].mean(1) + n[t].mean(1) * .3      # normals must point out of the rock
    if map_coordinates(sd, ((c - np.array(o)) / CELL).T, order=1, mode="nearest").mean() > map_coordinates(sd, ((v[t].mean(1) - np.array(o)) / CELL).T, order=1, mode="nearest").mean(): n = -n; t = t[:, ::-1]
    return v, n, t

def write_rock(parts, path, mid):                 # parts = [(points, normals, triangles)], map metres; the file is from `mid`, in cm (see blockout_kit.gd _rock)
    P, N, T = [], [], []; k = 0
    for v_, n_, t_ in parts: P.append(v_ - np.array([mid[0], mid[1], 0])); N.append(n_); T.append(t_ + k); k += len(v_)
    P, N, T = np.vstack(P), np.vstack(N), np.vstack(T); assert len(P) < 65536 and abs(P).max() < 327, (len(P), abs(P).max())
    raw = np.array([len(P), len(T)], "<i4").tobytes() + np.round(P * 100).astype("<i2").tobytes() + np.round(N * 127).astype("i1").tobytes() + T.astype("<u2").tobytes(); open(path, "w").write(base64.b64encode(gzip.compress(raw, 9, mtime=0)).decode())
    return len(P), len(T)

def normals(p, t):                                # weighted by area
    n = np.zeros_like(p); f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    for k in range(3): np.add.at(n, t[:, k], f)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)

class Column:                                     # every wall a vertical line crosses
    def __init__(s, p, t): s.v = p[t]; s.lo, s.hi = s.v[:, :, :2].min(1), s.v[:, :, :2].max(1)
    def __call__(s, x, y):
        k = np.where((s.lo[:, 0] <= x) & (s.hi[:, 0] >= x) & (s.lo[:, 1] <= y) & (s.hi[:, 1] >= y))[0]; a, b, c = s.v[k, 0], s.v[k, 1], s.v[k, 2]; D = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1]); D = np.where(abs(D) < 1e-9, 1e-9, D)
        u = ((b[:, 1] - c[:, 1]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (y - c[:, 1])) / D; v = ((c[:, 1] - a[:, 1]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (y - c[:, 1])) / D; m = (u >= 0) & (v >= 0) & (u + v <= 1)
        return np.sort(u[m] * a[m, 2] + v[m] * b[m, 2] + (1 - u[m] - v[m]) * c[m, 2])
    def span(s, x, y, at): h = s(x, y); lo, hi = h[h < at], h[h > at]; return float(lo[-1]) if len(lo) else None, float(hi[0]) if len(hi) else None      # floor and roof of the water at this height

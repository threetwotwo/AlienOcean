"""Layered reef rock for a finished place: beds of stone lying on each other, each worn round, broken in blocks along its joints, some pushed out over the one below (a ledge to
stand corals on, shade under it), some worn back. Grown as numbers over any wall whose distance field is known; walked over by marching cubes. Solid where > 0, metres.
Used by canyons_level.py. Needs numpy, scipy, scikit-image."""
import math
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom
from scipy.spatial import cKDTree

def noise2(X, Y, lam, seed):                      # smooth value noise over the map, lam in m, sd about 1
    r = np.random.default_rng(seed); g = r.standard_normal((64, 64)); return map_coordinates(g, [(X / lam) % 63, (Y / lam) % 63], order=3, mode="grid-wrap") * 1.55
def noise3(X, Y, Z, lam, seed):
    r = np.random.default_rng(seed); g = r.standard_normal((40, 40, 40)).astype("f4"); return map_coordinates(g, [(X / lam) % 40, (Y / lam) % 40, (Z / lam) % 40], order=3, mode="grid-wrap") * 1.9
def both(a, b, r):                                # solid in both, the edge between them worn round
    u, v = np.maximum(r - a, 0), np.maximum(r - b, 0); return np.where((a > r) & (b > r), np.minimum(a, b), np.minimum(r - np.hypot(u, v), np.maximum(np.minimum(a, b), r)))
def either(a, b, k): h = np.clip(.5 + .5 * (a - b) / k, 0, 1); return b * (1 - h) + a * h + k * h * (1 - h)

def wall_field(Z, x0, y0, X, Y, zs, step=2.0):    # metres into the rock, sideways, at each height: from a height map (1 m cells, cell 0 at x0, y0)
    k = 4; big = zoom(gaussian_filter(Z, .8), k, order=1); lv = np.arange(zs[0], zs[-1] + step, step); f = []
    for z in lv:
        m = big > z; d = (distance_transform_edt(m) - distance_transform_edt(~m)) / k if m.any() and (~m).any() else np.full(big.shape, 30.0 if m.all() else -30.0)
        d = gaussian_filter(np.clip(d, -30, 30), 3); f.append(map_coordinates(d, [(Y - y0) * k * (big.shape[0] - 1) / (Z.shape[0] - 1) / k, (X - x0) * k * (big.shape[1] - 1) / (Z.shape[1] - 1) / k], order=1, mode="nearest"))
    return np.stack(f), lv

def bedding(z0, z1, seed, thick=(1.1, 2.4), thin=(.35, .7)):      # [(foot, top, thick?)]: a thick bed, then one or two thin ones
    r = np.random.default_rng(seed); z = z0; o = []
    while z < z1:
        t = r.uniform(*thick); o.append((z, z + t, 1)); z += t
        for _ in range(int(r.integers(1, 3))): t = r.uniform(*thin); o.append((z, z + t, 0)); z += t
    return o

def layered(D, X, Y, zs, beds, seed, out=1.3, back=1.3, wave=1.3, dip=(.03, .05), block=4.2, lost=.16):
    """D(k) = metres into the wall at height zs[k] (nx, ny). Returns the solid (nx, ny, nz)."""
    r = np.random.default_rng(seed); nz = len(zs); F = np.full(X.shape + (nz,), -9.0, "f4"); lift = dip[0] * (X - 130) + dip[1] * (Y - 15) + .35 * noise2(X, Y, 11, seed + 1)
    xy = np.c_[X.ravel(), Y.ravel()]; lo, hi = xy.min(0) - 6, xy.max(0) + 6
    for i, (a, b, big) in enumerate(beds):
        n = int((hi - lo).prod() / (block * (1.0 if big else .7)) ** 2); c = r.uniform(lo, hi, (n, 2)); d, j = cKDTree(c).query(xy, k=2); v = c[j[:, 1]] - c[j[:, 0]]; gap = ((d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.hypot(*v.T))).reshape(X.shape); j = j[:, 0].reshape(X.shape)
        push = r.normal(0, .38, n); push[r.random(n) < lost] -= 1.7; top = r.uniform(-.22, .12, n); tx, ty = r.normal(0, .045, (2, n))
        off = (out * r.uniform(.5, 1.5) if big else r.choice([-back, -back, out * .9])) + wave * noise2(X, Y, 13, seed + 20 + i) * (1 if big else .7) + push[j]
        tilt = lift + top[j] + tx[j] * (X - c[j, 0]) + ty[j] * (Y - c[j, 1]); rr = min(.42, (b - a) * .42)
        for k in np.nonzero((zs > a - 1.0 + lift.min()) & (zs < b + 1.0 + lift.max()))[0]:
            s = zs[k] - lift; side = both(D(k) + off, gap + .10, .4) if big else D(k) + off
            F[..., k] = np.maximum(F[..., k], both(side, np.minimum(s - a + .12, b + (tilt - lift) + .10 - s), rr))
    for k in range(nz): F[..., k] = either(F[..., k], D(k) - back - .4, .3)      # the heart of the wall behind the beds
    return F

def shade_of(F, cell, reach=1.1):                 # 0..1: how open each place on the surface is, from the rock round it
    return 1 - np.clip(gaussian_filter((F > 0).astype("f4"), reach / cell / 1.6), 0, 1)

def fallen(F, X, Y, zs, floor, room, n, seed, size=(1.1, 2.6)):      # slabs that broke off a ledge and lie on the sand at the wall's foot, tipped; room = m to her way
    r = np.random.default_rng(seed); step = X[1, 0] - X[0, 0]; free = np.argwhere((room > 1.2) & (room < 4.5) & (F[..., int(np.searchsorted(zs, -17.5))] < .4)); put = []
    for i, j in r.permutation(free):
        p = np.array([X[i, j], Y[i, j]]); a, b = r.uniform(*size), r.uniform(.35, .75)
        if len(put) >= n: break
        if any(np.hypot(*(p - q)) < 6.5 for q in put) or room[i, j] < a + .5: continue
        put.append(p); w = int(4.5 / step); s = (slice(max(i - w, 0), i + w), slice(max(j - w, 0), j + w)); t, u, v = r.uniform(0, 6.28), r.uniform(-.35, .35), r.uniform(-.35, .35); dx, dy = (X[s] - p[0])[..., None], (Y[s] - p[1])[..., None]; dz = zs - floor(*p) - b * .7
        e, f = dx * math.cos(t) + dy * math.sin(t), -dx * math.sin(t) + dy * math.cos(t); h = dz - u * e - v * f; c = a * r.uniform(.6, .85); F[s] = np.maximum(F[s], both(both(a - np.abs(e) - .25 * np.sin(f * 1.7 + t), c - np.abs(f) - .2 * np.sin(e * 1.9), .4), b - np.abs(h), .3))
    return len(put)

def sky_seen(P, N, solid, o, cell, n=40, far=34.0):      # 0..1: how much of the sky's light reaches each point, by rays through a grid of solid cells (nx, ny, nz; cell 0 at o)
    k = np.arange(n); z = 1 - (k + .5) / n * .9; r = np.sqrt(1 - z * z); a = k * 2.3999632; d = np.c_[r * np.cos(a), r * np.sin(a), z]; w = np.clip(N @ d.T + .35, 0, None) * z; seen = np.ones((len(P), n), bool); Q = P + N * .7; top = np.array(solid.shape) - 1
    for s in np.r_[np.arange(.4, 6, cell), np.arange(6, far, cell * 2)]:
        i = np.round((Q[:, None] + d[None] * s - o) / cell).astype(int); inside = ((i >= 0) & (i <= top)).all(2); i = np.clip(i, 0, top); seen &= ~(solid[i[..., 0], i[..., 1], i[..., 2]] & inside)
    return (seen * w).sum(1) / (w.sum(1) + 1e-6)

#!/usr/bin/env python3
"""The ground of the calm garden (plans/look/dream_dec22/keyframes/garden_big_shapes.jpg; lagoon floor thread, 24 Dec 2026).

A sand lane runs away from the camera, tips over a ledge at about 6.4 m and falls into the blue, lower on the right. The picture's own formula
(garden_shapes_dec23/k11.py: `sand`, `edge` and the lines after them) stood its sand at up to 74 degrees past the lip and in the gully on the right,
where the camera can't see it; loose sand stands at 32. `relax` lets sand fill in below whatever is steeper, so the lip keeps its place and its outline
in the picture (within 9 of 900 pixels) and a swimmer who looks over it finds sand that lies as sand does.

  ground(x, y) -> height (m) on a grid, picture frame: x right, y away, z up.
Needs numba (engine/godot/tools/reef_rock's requirements)."""
import os, sys
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../engine/godot/tools/reef_rock'))
from grid import vnoise

LEDGE = 6.4          # m: where the lane ends
REPOSE = 0.62        # tan(32 deg), as in game_floor.py
DEEP = -15.0         # m: the bottom of the fall
BANK = 1.2           # m: level sand round the reef before it slides off
CELL = 0.06          # m: the grid the sand settles on
NEAR = [(i, j, float(np.hypot(i, j))) for i in range(-2, 3) for j in range(-2, 3) if (i, j) != (0, 0) and (abs(i) < 2 or abs(j) < 2) and np.gcd(i, j) == 1]


@njit(parallel=True, fastmath=True)
def _noise(P, s):          # the picture's noise (src/uw.py), number for number
    o = np.empty((len(P), 4), np.float32)
    for i in prange(len(P)):
        for j, f in enumerate((.35, .55, .8, 3.5)):
            q = 0.0; a = .6; g = f
            for k in range(4): q += a * vnoise(P[i, 0] * g + j * 7, P[i, 1] * g, P[i, 2] * g, s + j * 31 + k); g *= 2.1; a *= .5
            o[i, j] = q
    return o


def edge(x):
    """How far away the lane ends, across it."""
    return LEDGE + .45 * np.sin(x * 1.9 + .6) + .10 * np.abs(x) - 1.15 * np.clip((x - .1) / .8, -.6, 1.) + .16 * np.sin(x * 6.3 + 1.)


def bottom(r):
    """The fall's bottom, r metres from the lane. Past 60 m, where the water hides it, it climbs back to the lane's level: the water draws a floor at the
    level's own depth wherever the drawn one ends, and a rim 15 m under that floor showed as a straight edge with plain blue below it."""
    t = np.clip((r - 60.) / 50., 0, 1); return DEEP * (1 - t * t * (3 - 2 * t))


def picture(X, Y, amp=.14):
    """The picture's ground without its ripples."""
    P = np.c_[X.ravel(), Y.ravel(), 0 * X.ravel()].astype(float); n, m = _noise(P * .35, 5), _noise(P * 1.1, 6); z = (n[:, 0] * amp * 1.6 + m[:, 1] * .10 - .10).reshape(X.shape)
    t = np.maximum(Y - edge(X), 0); z = z - np.where(t < 1.2, .42 * t * t, .605 + 1.05 * (t - 1.2))
    return np.maximum(z - 1.1 * np.exp(-((X - .60) / .70) ** 2) * np.clip((Y - 2.2) / 3, 0, 1) ** 1.5, bottom(np.hypot(X, Y)))


def relax(z, r):
    """Raises only: no place lies further under its neighbours than loose sand can stand."""
    for _ in range(4000):
        q = np.pad(z, 2, mode='edge'); n = z
        for i, j, l in NEAR: n = np.maximum(n, q[2 + i:2 + i + z.shape[0], 2 + j:2 + j + z.shape[1]] - REPOSE * r * l)
        if np.abs(n - z).max() < 1e-4: break
        z = n
    return z


def sides(X, Y, reef, cell):
    """How far the ground has gone down (m) on the reef's other sides. The picture's formula knows only the lip in front and left a flat plain to the left, right
    and behind: a swimmer saw it end in a straight pale line at eye level. The sand lies level under the reef and `BANK` round it, then slides off, sooner
    here and later there. reef = points [n, 2] that stand on the ground, the lane among them."""
    from scipy.ndimage import gaussian_filter
    from scipy.spatial import cKDTree
    k = np.unique(np.round(np.asarray(reef) / .2), axis=0) * .2; d = cKDTree(k).query(np.c_[X.ravel(), Y.ravel()], workers=-1)[0].reshape(X.shape)
    P = np.c_[X.ravel(), Y.ravel(), 0 * X.ravel()].astype(float); n = _noise(P * .45, 23)[:, 0].reshape(X.shape); d = gaussian_filter(d, .5 / cell, mode='nearest')
    t = np.maximum(d - BANK * (1 + np.clip(2.2 * n, -.6, 1.2)), 0); s = REPOSE * .8; w = s / .30      # .15 t^2 until it is as steep as `s`, then straight on
    return np.where(t < w, .15 * t * t, .15 * w * w + s * (t - w))


def ground(lo, hi, cell=CELL, reef=None):
    """-> xs, ys, heights [y, x] between two corners"""
    x, y = (np.arange(lo[k], hi[k] + cell, cell) for k in (0, 1)); X, Y = np.meshgrid(x, y); z = picture(X, Y)
    if reef is not None: z = np.maximum(z - sides(X, Y, reef, cell), bottom(np.hypot(X, Y)))
    return x, y, relax(z, cell)


def lane():
    """The lane itself and the place the picture is taken from, as points of the reef: level sand stays under both."""
    X, Y = np.meshgrid(np.arange(-2.6, 2.7, .2), np.arange(-3.5, 9., .2)); w = Y < edge(X) + 1.5; return np.c_[X[w], Y[w]]


def laid(lo, hi, near=30., over=4., reef=None):
    """-> f(points [n, 2]) -> height: finely settled within `near` metres of the lane, coarsely (0.4 m) out to the corners"""
    from scipy.interpolate import RegularGridInterpolator
    f = []
    for a, b, c in ((np.full(2, -near), np.full(2, near), CELL), (np.asarray(lo), np.asarray(hi), .4)):
        x, y, z = ground(a, b, c, reef); f.append(RegularGridInterpolator((y, x), z, bounds_error=False, fill_value=None))

    def at(Q):
        w = np.clip((near - np.abs(Q).max(1)) / over, 0, 1); q = np.clip(Q[:, ::-1], -near, near); return w * f[0](q) + (1 - w) * f[1](Q[:, ::-1])
    return at

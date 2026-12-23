#!/usr/bin/env python3
"""The key frame garden's ground with real ripples (lagoon floor thread, 23 Dec 2026).

The garden pack's sand is 1.6 million triangles in Blender, thinned to 60,000 for the game: edges of 38 cm, so its low relief was gone and the game's sand
read as "smooth and nearly white" (blind judges, 23 Dec). This lays a graded grid over the same ground: close cells in the lane the camera sees, wide ones
outside it, with tools/floor/ripples.py on top, washed out against the stones.

  python3 tools/floor/garden_sand.py <pack dir> <out.glb> [--height .075] [--wave .42] [--swell .82,.57]
"""
import argparse, json, os
import numpy as np, trimesh
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from ripples import Ripples

ap = argparse.ArgumentParser(); ap.add_argument('pack'); ap.add_argument('out')
ap.add_argument('--height', type=float, default=.075); ap.add_argument('--wave', type=float, default=.42); ap.add_argument('--seed', type=int, default=1)
ap.add_argument('--swell', default='.82,.57'); ap.add_argument('--cell', type=float, default=.03)
ap.add_argument('--lag', type=float, default=0., help='most of the ground that coarse shell sand covers in a hollow (0 = none; the stage then needs SAND=lag)')
a = ap.parse_args()
sc = json.load(open(os.path.join(a.pack, 'scene.json')))
old = trimesh.load(os.path.join(a.pack, 'mesh/sand.glb'), force='mesh', process=False)
V = np.c_[old.vertices[:, 0], -old.vertices[:, 2], old.vertices[:, 1]]                 # picture frame: x right, y away, z up
C = np.asarray(old.visual.vertex_colors)[:, :3] / 255.0
lo, hi = V.min(0), V.max(0)


def axis(lo, hi, a0, a1, cell, grow=1.12):
    """close cells from a0 to a1, each next one `grow` wider outside"""
    mid = np.linspace(a0, a1, int(round((a1 - a0) / cell)) + 1); out = [mid]
    for end, s in ((lo, -1), (hi, 1)):
        p, c, l = (a0 if s < 0 else a1), cell, []
        while (p - end) * s < 0: c = min(c * grow, 1.2); p = p + s * c; l.append(p)
        if l: l[-1] = end
        out.append(np.array(l))
    return np.unique(np.concatenate(out))


gx, gy = axis(lo[0], hi[0], -2.6, 2.6, a.cell), axis(lo[1], hi[1], -0.4, 6.5, a.cell, 1.08)
X, Y = np.meshgrid(gx, gy); P = np.c_[X.ravel(), Y.ravel()]
z = LinearNDInterpolator(V[:, :2], V[:, 2])(P); bad = np.isnan(z); z[bad] = NearestNDInterpolator(V[:, :2], V[:, 2])(P[bad])
col = NearestNDInterpolator(V[:, :2], C)(P)
# the stones wash the ripples out about their feet
feet = []
for p in sc['pieces']:
    if not p['group'].startswith('stone'): continue
    m = trimesh.load(os.path.join(a.pack, p['file']), force='mesh', process=False); q = np.c_[m.vertices[:, 0], -m.vertices[:, 2], m.vertices[:, 1]]
    for t in p['places']:
        T = np.array(t).reshape(3, 4); w = q @ T[:, :3].T + T[:, 3]; feet.append(w[(w[:, 2] < .35) & (np.abs(w[:, 0]) < 8) & (w[:, 1] < 16)])
feet = np.concatenate(feet); g = NearestNDInterpolator(V[:, :2], V[:, 2])(feet[:, :2]); feet = feet[np.abs(feet[:, 2] - g) < .1]
d = cKDTree(feet[:, :2]).query(P)[0]; near = np.clip((d - .06) / .4, 0, 1); near = near * near * (3 - 2 * near)
R = Ripples(a.seed, a.wave, a.height, [float(s) for s in a.swell.split(',')])
# a cell wider than a sixth of a ripple can't hold it: it goes flat there instead of jagged
cx, cy = np.gradient(gx), np.gradient(gy); W = np.maximum(*np.meshgrid(cx, cy)).ravel(); hold = np.clip((a.wave / 4 - W) / (a.wave / 12), 0, 1)
h = R(P[:, 0], P[:, 1]) * near * hold; z = z + h
Z = z.reshape(X.shape); dy, dx = np.gradient(Z, gy, gx); n = np.stack([-dx, -dy, np.ones_like(Z)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); n = n.reshape(-1, 3)
r, c = X.shape; i = np.arange(r * c).reshape(r, c); q = [i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()]
F = np.concatenate([np.c_[q[0], q[1], q[2]], np.c_[q[0], q[2], q[3]]])
m = trimesh.Trimesh(np.c_[P[:, 0], z, -P[:, 1]], F, vertex_normals=np.c_[n[:, 0], n[:, 2], -n[:, 1]], process=False)
alpha = np.full(len(col), 255.)
if a.lag > 0:      # the swell rolls the coarse grains off the crests and they stay in the hollows, a little more on the side it comes from; nothing where the water is still
    t = np.clip(h / (.5 * a.height), -1, 1); rough = np.clip(np.sqrt(gaussian_filter((h.reshape(X.shape) / a.height) ** 2, 6)).ravel() / .3, 0, 1)
    down = -(n[:, 0] * R.d[0] + n[:, 1] * R.d[1]); low = np.clip((.35 - t) / .9 + 1.2 * down, 0, 1); low = low * low * (3 - 2 * low)
    patch = .5 + .5 * np.tanh(1.1 * (R._n(R.na, P[:, 0] + 3, P[:, 1], .9) + .5 * R._n(R.nx, P[:, 0], P[:, 1], .28)))
    share = a.lag * low * rough * (.55 + .45 * patch); share = np.maximum(share, .16 + .06 * patch); alpha = 255 * (1 - share)
    col = np.tile((np.array([.85, .75, .59]) ** 2.2), (len(col), 1))      # broken shell, stained: linear, dry
    print('coarse shell sand on %.0f %% of the lane' % (100 * share[(np.abs(P[:, 0]) < 1.5) & (P[:, 1] > 0) & (P[:, 1] < 6)].mean()))
m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.c_[(col * 255).round(), alpha.round()].astype('uint8'))
m.export(a.out)
s = (np.abs(P[:, 0]) < 1.5) & (P[:, 1] > 0) & (P[:, 1] < 6); sl = np.degrees(np.arccos(np.clip(n[s, 2], -1, 1)))
print('%s: %d triangles, ripples %.0f mm high, slope p50 %.0f p95 %.0f deg, stones %d feet' % (a.out, len(F), 1000 * np.subtract(*np.percentile(h[s], [99, 1])), *np.percentile(sl, [50, 95]), len(feet)))

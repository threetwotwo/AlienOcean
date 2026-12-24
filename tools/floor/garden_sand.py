#!/usr/bin/env python3
"""The key frame garden's ground with real ripples (lagoon floor thread, 23 Dec 2026).

The garden pack's sand is 1.6 million triangles in Blender, thinned to 60,000 for the game: edges of 38 cm, so its low relief was gone and the game's sand
read as "smooth and nearly white" (blind judges, 23 Dec). This lays a graded grid over the same ground: close cells in the lane the camera sees, wide ones
outside it, with tools/floor/ripples.py on top, washed out against the stones.

  python3 tools/floor/garden_sand.py <pack dir> <out.glb> [--height .075] [--wave .42] [--swell .82,.57]
--ledge: the ground of the calm garden instead (garden_ledge.py): the lane tips over a ledge into the blue; needs no sand in the pack.
"""
import argparse, json, os
import numpy as np, trimesh
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from scipy.spatial import Delaunay, cKDTree
from ripples import SHELL, Ripples, shell_share

ap = argparse.ArgumentParser(); ap.add_argument('pack'); ap.add_argument('out')
ap.add_argument('--height', type=float, default=.075); ap.add_argument('--wave', type=float, default=.42); ap.add_argument('--seed', type=int, default=1)
ap.add_argument('--swell', default='.82,.57'); ap.add_argument('--cell', type=float, default=.03)
ap.add_argument('--aniso', type=float, default=.18, help='how strictly the crests keep to the swell: low = short, forking; high = long straight rows'); ap.add_argument('--bend', type=float, default=.35); ap.add_argument('--calm', type=float, default=.65)
ap.add_argument('--fine', default='', help='a second, finer train on top: height,wave,swell x,swell y (m); it ends by 8.5 m from the eye, before a crest is thinner than a few dots')
ap.add_argument('--small', default='', help='the smallest train, right before the eye (with --ledge): height,wave,swell x,swell y,crisp (m); whole to 3 m from the eye, gone by 5 m')
ap.add_argument('--lag', type=float, default=0., help='most of the ground that coarse shell sand covers in a hollow (0 = none; the stage then needs SAND=lag)')
ap.add_argument('--paint', default='f2dfab,e5ca90', help='with --ledge: the dry sand and its darker patches; a warm cream that comes out as the picture\'s sand in the garden\'s light')
ap.add_argument('--ledge', action='store_true', help='the ground of the calm garden, from its formula'); a = ap.parse_args()
sc = json.load(open(os.path.join(a.pack, 'scene.json')))


def standing():
    """Where the pack's stones and corals stand (x, y): the ground keeps its height there"""
    out = []
    for p in sc['pieces']:
        T = np.array(p['places']).reshape(-1, 3, 4)
        if p['group'].startswith('stone'):
            m = trimesh.load(os.path.join(a.pack, p['file']), force='mesh', process=False); q = np.c_[m.vertices[:, 0], -m.vertices[:, 2], m.vertices[:, 1]]
            for t in T: w = q @ t[:, :3].T + t[:, 3]; g = GL.picture(w[:, 0], w[:, 1]); out.append(w[w[:, 2] > g - .3, :2])
        elif p['group'] in ('life', 'hero'): out.append(T[:, :2, 3])
    return np.concatenate(out)


if a.ledge:
    import garden_ledge as GL
    from scipy.interpolate import RegularGridInterpolator
    lo, hi = np.array([-120., -120.]), np.array([120., 120.]); laid = GL.laid(lo, hi, reef=np.concatenate([GL.lane(), standing()]))      # the end of the sand lies past where the water lets anyone see
    base = foot = laid; paint = lambda Q: np.tile(np.array([.835, .651, .361]), (len(Q), 1)); LANE = 8.0      # #ecd3a2, linear
else:
    old = trimesh.load(os.path.join(a.pack, 'mesh/sand.glb'), force='mesh', process=False)
    V = np.c_[old.vertices[:, 0], -old.vertices[:, 2], old.vertices[:, 1]]                 # picture frame: x right, y away, z up
    C = np.asarray(old.visual.vertex_colors)[:, :3] / 255.0
    lo, hi = V.min(0), V.max(0); lin, nst, dye = LinearNDInterpolator(V[:, :2], V[:, 2]), NearestNDInterpolator(V[:, :2], V[:, 2]), NearestNDInterpolator(V[:, :2], C)
    base = lambda Q: np.where(np.isnan(lin(Q)), nst(Q), lin(Q)); foot = nst; paint = dye; LANE = 6.5


def axis(lo, hi, a0, a1, cell, grow=1.12):
    """close cells from a0 to a1, each next one `grow` wider outside"""
    mid = np.linspace(a0, a1, int(round((a1 - a0) / cell)) + 1); out = [mid]
    for end, s in ((lo, -1), (hi, 1)):
        p, c, l = (a0 if s < 0 else a1), cell, []
        while (p - end) * s < 0: c = min(c * grow, max(1.2, abs(p) / 12)); p = p + s * c; l.append(p)
        if l: l[-1] = end
        out.append(np.array(l))
    return np.unique(np.concatenate(out))


def rings(lo, hi, c0, c1, cell, grow=.12, heart=None):
    """-> points, the cell's size at each: close cells in the box c0..c1, then rings round it, each point's cell wider the further out it lies. On a plain grid the
    box's narrow rows ran on to the rim: 128,000 of the calm garden's 325,000 triangles lay past 10 m.
    heart = (corner, corner, cell): a box inside with closer cells still, for the smallest ripples before the eye."""
    n = np.round((c1 - c0) / cell).astype(int); x, y = (np.linspace(c0[k], c1[k], n[k] + 1) for k in (0, 1)); X, Y = np.meshgrid(x, y)
    out, size, d, c = [np.c_[X.ravel(), Y.ravel()]], [np.full(X.size, cell)], 0., cell
    if heart:
        h0, h1, hc = heart; q = out[0]; w = ((q > h0 - .6 * cell) & (q < h1 + .6 * cell)).all(1); out[0], size[0] = q[~w], size[0][~w]
        q = np.stack(np.meshgrid(*[np.linspace(h0[k], h1[k], int(round((h1[k] - h0[k]) / hc)) + 1) for k in (0, 1)]), -1).reshape(-1, 2); out.append(q); size.append(np.full(len(q), hc))
    while True:
        c = min(c * (1 + grow), max(.7, d / 14)); d += c; u, v = np.maximum(c0 - d, lo), np.minimum(c1 + d, hi); last = (u <= lo).all() and (v >= hi).all()
        k = np.maximum(np.round((v - u) / c).astype(int), 1); ex, ey = (np.linspace(u[j], v[j], k[j] + 1) for j in (0, 1))
        q = np.concatenate([np.c_[ex, np.full(len(ex), u[1])], np.c_[ex, np.full(len(ex), v[1])], np.c_[np.full(len(ey) - 2, u[0]), ey[1:-1]], np.c_[np.full(len(ey) - 2, v[0]), ey[1:-1]]])
        out.append(q); size.append(np.full(len(q), c))
        if last: P = np.concatenate(out); _, i = np.unique(P.round(6), axis=0, return_index=True); return P[i], np.concatenate(size)[i]


if a.ledge and a.lag: ap.error('--lag needs the plain grid; the calm garden has no shell sand')
gx, gy = axis(lo[0], hi[0], -2.6, 2.6, a.cell), axis(lo[1], hi[1], -0.4, LANE, a.cell, 1.08)
X, Y = np.meshgrid(gx, gy); P = np.c_[X.ravel(), Y.ravel()]
if a.ledge: P, W = rings(lo, hi, np.array([-2.2, -.4]), np.array([2.2, 7.2]), a.cell, heart=(np.array([-1.3, -.2]), np.array([1.4, 3.])) + (a.cell * .6,) if a.small else None)
else: W = np.maximum(*np.meshgrid(np.gradient(gx), np.gradient(gy))).ravel()
z = base(P); col = paint(P)
# the stones wash the ripples out about their feet
feet = []
for p in sc['pieces']:
    if not p['group'].startswith('stone'): continue
    m = trimesh.load(os.path.join(a.pack, p['file']), force='mesh', process=False); q = np.c_[m.vertices[:, 0], -m.vertices[:, 2], m.vertices[:, 1]]
    for t in p['places']:
        T = np.array(t).reshape(3, 4); w = q @ T[:, :3].T + T[:, 3]; feet.append(w[(w[:, 2] < .35) & (np.abs(w[:, 0]) < 8) & (w[:, 1] < 16)])
feet = np.concatenate(feet); g = foot(feet[:, :2]); feet = feet[np.abs(feet[:, 2] - g) < .1]
d = cKDTree(feet[:, :2]).query(P)[0]; near = np.clip((d - .06) / .4, 0, 1); near = near * near * (3 - 2 * near)
R = Ripples(a.seed, a.wave, a.height, [float(s) for s in a.swell.split(',')], a.bend, a.calm, aniso=a.aniso)
# a cell wider than a sixth of a ripple can't hold it: it goes flat there instead of jagged
hold = np.clip((a.wave / 4 - W) / (a.wave / 12), 0, 1)
h = R(P[:, 0], P[:, 1]) * near * hold
if a.fine:
    fh, fw, *fs = [float(s) for s in a.fine.split(',')]; f = np.clip((fw / 5 - W) / (fw / 15), 0, 1); far = np.clip((8.5 - np.hypot(P[:, 0], P[:, 1] + 2)) / 3, 0, 1)
    h = h + Ripples(a.seed + 6, fw, fh, fs, .35, .9, aniso=.10)(P[:, 0], P[:, 1]) * near * f * far * far * (3 - 2 * far)
if a.small:
    sh, sw, *ss = [float(s) for s in a.small.split(',')]; f = np.clip((sw / 5 - W) / (sw / 15), 0, 1); far = np.clip((5. - np.hypot(P[:, 0], P[:, 1] + 2)) / 2, 0, 1)
    h = h + Ripples(a.seed + 9, sw, sh, ss[:2], .22, .8, aniso=.12, crisp=ss[2])(P[:, 0], P[:, 1]) * near * f * far * far * (3 - 2 * far)
if a.ledge:      # past the lip sand slides, it does not ripple
    e = np.array([.05, 0]); steep = np.hypot(base(P + e) - base(P - e), base(P + e[::-1]) - base(P - e[::-1])) / .1; q_ = np.clip((.50 - steep) / .30, 0, 1); h = h * q_ * q_ * (3 - 2 * q_)
z = z + h
if a.ledge:
    F = Delaunay(P).simplices; e1, e2 = P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]; area = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; F = F[np.abs(area) > 1e-9]; area = area[np.abs(area) > 1e-9]
    F[area < 0] = F[area < 0][:, ::-1]; n = trimesh.Trimesh(np.c_[P, z], F, process=False).vertex_normals
else:
    Z = z.reshape(X.shape); dy, dx = np.gradient(Z, gy, gx); n = np.stack([-dx, -dy, np.ones_like(Z)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); n = n.reshape(-1, 3)
    r, c = X.shape; i = np.arange(r * c).reshape(r, c); q = [i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()]
    F = np.concatenate([np.c_[q[0], q[1], q[2]], np.c_[q[0], q[2], q[3]]])
m = trimesh.Trimesh(np.c_[P[:, 0], z, -P[:, 1]], F, vertex_normals=np.c_[n[:, 0], n[:, 2], -n[:, 1]], process=False)
alpha = np.full(len(col), 255.)
if a.lag > 0:      # the swell rolls the coarse grains off the crests and they stay in the hollows, a little more on the side it comes from; nothing where the water is still
    share = shell_share(R, X, Y, h.reshape(X.shape), (n[:, 0] * R.d[0] + n[:, 1] * R.d[1]).reshape(X.shape), a.lag).ravel(); alpha = 255 * (1 - share); col = np.tile(SHELL, (len(col), 1))
    print('coarse shell sand on %.0f %% of the lane' % (100 * share[(np.abs(P[:, 0]) < 1.5) & (P[:, 1] > 0) & (P[:, 1] < 6)].mean()))
m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.c_[(col * 255).round(), alpha.round()].astype('uint8'))
m.export(a.out)
if a.ledge: json.dump(dict(own_ripples=1, sand_paint=a.paint.split(','), sand_slope=3.5 if a.fine else 2, lag=a.lag > 0, lag_grain_m=.8), open(os.path.splitext(a.out)[0] + '.json', 'w'))      # what this ground asks of the sand shader (LayeredFloor.ground_of)
s = (np.abs(P[:, 0]) < 1.5) & (P[:, 1] > 0) & (P[:, 1] < 6); sl = np.degrees(np.arccos(np.clip(n[s, 2], -1, 1)))
print('%s: %d triangles, ripples %.0f mm high, slope p50 %.0f p95 %.0f deg, stones %d feet' % (a.out, len(F), 1000 * np.subtract(*np.percentile(h[s], [99, 1])), *np.percentile(sl, [50, 95]), len(feet)))

#!/usr/bin/env python3
"""bed_skin.py 0.1.0 (rock cast, 28 Dec 2026): a carved bed (bed_carve.py) becomes game parts: painted, thinned, cut.

The paint is the mesh's own (COLOR), so it costs the game nothing: the coat "umber" (world_dress/dress_cell.gd COATS: grey violet, the giant coral trees' stone) with its three depths laid by form. Tops light, faces deeper, eaten slots deepest; a lip the water rubs is a little paler; every bed has a slight tone of its own, so the layers read from afar without more dark lines. Broad and calm: no spots (Gary, 28 Dec: "Make sure it's not too noisy. Tasteful.").
usage: bed_skin.py <carved.npz> <raw folder> [--name bed] [--keep .08] [--side 16] [--plan plan.npz: bed0, steps, for the beds' tones] [--near near.npz: x0 y0 cell near, m to the coral that stands on it] [--melt=x,y,z,r: a thumb of stone that goes]
Beside each raw lies <part>_soft.f32: a number a point, 0 ... 1 the eaten beds, for the moss.
Then: godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <out folder> coral_trees no_life
"""
import argparse, os, sys
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'blockout'), os.path.join(HERE, '..', 'reef_rock')]
UMBER = ('94877a', '6f6366', '564c52'); WARM = np.array([1.0, 0.56, 0.62])      # the coat before the place's lime green water has taken a third of its red (measured in the game's picture): painted as it should look it came out slate green, the sand's cousin
lin = lambda h: np.array([((int(h[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)])


def broad(P, wide, seed):      # soft patches `wide` m across, -1 ... 1
    r = np.random.default_rng(seed); lo = P.min(0) - 1; n = np.ceil((P.max(0) - lo + 2) / (wide / 3)).astype(int) + 3; g = nd.gaussian_filter(r.standard_normal(n), 1.3); g /= g.std() * 2
    return np.clip(nd.map_coordinates(g, ((P - lo) / (wide / 3)).T, order=1), -1, 1)


def paint(P, N, soft, shade, plan=None, near=None):
    top, side, deep = (lin(h) * WARM for h in UMBER); deep = deep * 0.7; up = np.clip((N[:, 2] - 0.25) / 0.6, 0, 1); up = up * up * (3 - 2 * up); C = side + 0.5 * (top - side) * up[:, None]      # half way only: at the coat's full top it lay as pale as the sand round it (7pCD, first picture in the game's light)
    C = C * (1 - up[:, None] * np.array([0.09, -0.02, -0.04]))      # in full sun the tops went terracotta, the pink tree's own colour (7pCD, 28 Dec)
    dark = np.clip((0.95 - shade) / 0.30, 0, 1) ** 0.8 * 0.95 + 0.2 * np.clip(soft, 0, 1) * (1 - up); dark = np.clip(dark, 0, 1)[:, None]; C = C * (1 - dark) + deep * dark
    C = C * (1 + 0.55 * np.clip(shade - 1.0, 0, 0.1) / 0.1 * 0.7)[:, None]      # the rubbed lip
    if plan is not None:      # each bed's tone
        c = float(plan['cell']); at = nd.map_coordinates(plan['bed0'], ((P[:, 1] - float(plan['y0'])) / c, (P[:, 0] - float(plan['x0'])) / c), order=1, mode='nearest') - P[:, 2]; T = plan['steps']; r = np.floor(at / T[-1]); k = np.searchsorted(T, at - r * T[-1], side='right') - 1; n = (r * (len(T) - 1) + k).astype(int)
        tone = np.random.default_rng(7).uniform(-1, 1, (64, 2)); q = tone[n % 64] * (1 - 0.4 * up)[:, None]; C = C * (1 + 0.17 * q[:, :1]) * (1 + 0.035 * q[:, 1:] * np.array([1, 0, -1]))
    if near is not None:      # round a root the stone lies a shade deeper: her skin's crust stands out against it
        c = float(near['cell']); m = nd.map_coordinates(near['near'], ((P[:, 1] - float(near['y0'])) / c, (P[:, 0] - float(near['x0'])) / c), order=1, mode='nearest'); C = C * (1 - 0.26 * np.exp(-(m / 0.4) ** 2))[:, None]; C = C * (1 + (0.75 * np.exp(-(m / 0.6) ** 2) * np.clip(0.75 + 0.5 * broad(P, 1.6, 3), 0.2, 1))[:, None] * np.array([0.10, -0.22, 0.02]))      # and the pink of coralline crusts, which live in such shade, runs out over it in clouds (six judges, 2 Jan: from pink to brown in one line)
    C = C * (1 + 0.09 * broad(P, 5.0, 3))[:, None] * (1 + 0.05 * broad(P, 9.0, 4)[:, None] * np.array([1, -0.2, -1]))
    return np.c_[np.clip(C, 0.02, 1), np.clip(0.25 + 0.75 * np.clip(shade, 0, 1), 0, 1) * np.clip(0.7 + 0.3 * N[:, 2], 0.45, 1)]


def melt(P, F, vals, at):      # a thumb the carving left standing by itself wears down into the slope behind it: the skin round it is drawn tight, full in the middle, nothing at the rim
    x, y, z, r = at; d = np.linalg.norm(P - [x, y, z], axis=1); m = np.flatnonzero(d < 1.6 * r); no = np.full(len(P), -1); no[m] = np.arange(len(m)); f = no[F[(no[F] >= 0).all(1)]]; from scipy.sparse import coo_matrix
    i, j = np.r_[f[:, 0], f[:, 1], f[:, 2]], np.r_[f[:, 1], f[:, 2], f[:, 0]]; W = coo_matrix((np.ones(2 * len(i)), (np.r_[i, j], np.r_[j, i])), (len(m),) * 2).tocsr(); W.data[:] = 1; n = np.asarray(W.sum(1)).ravel(); k = (np.clip((1.5 - d[m] / r) / .7, 0, 1) * (n > 3))[:, None]; q = np.c_[P[m], np.column_stack(vals)[m]]; q0 = q.copy()
    for _ in range(900): q += .5 * k * (W @ q / np.maximum(n, 1)[:, None] - q)
    print('melted %d points, at most %.2f m' % (len(m), np.linalg.norm(q[:, :3] - q0[:, :3], axis=1).max())); P = P.copy(); P[m] = q[:, :3]; out = [np.array(v) for v in vals]; c = 3
    for v in out: w = 1 if v.ndim == 1 else v.shape[1]; v[m] = q[:, c] if v.ndim == 1 else q[:, c:c + w]; c += w
    return P, out


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('carved'); ap.add_argument('out')
    for n, v in (('name', 'bed'), ('keep', .08), ('side', 16.), ('plan', ''), ('near', ''), ('melt', '')): ap.add_argument('--' + n, type=type(v), default=v)
    a = ap.parse_args(); os.makedirs(a.out, exist_ok=True); z = np.load(a.carved); P, F, N = z['P'].astype(float), z['F'], z['N'].astype(float)
    soft, shade = z['soft'], z['shade']; import canyons_level as CL
    if a.melt:
        P, (N, soft, shade) = melt(P, F, [N, soft, shade], [float(q) for q in a.melt.split(',')]); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    from fast_simplification import simplify      # (pip install fast_simplification)
    thin = lambda v, t, keep: simplify(v.astype('f4'), t.astype('i4'), 1 - keep, agg=4)
    C = paint(P, N, soft, shade, np.load(a.plan) if a.plan else None, np.load(a.near) if a.near else None); v, t = thin(P - P.mean(0), F, a.keep); v = v + P.mean(0); v = v.astype(float); t = np.asarray(t); q = cKDTree(P).query(v, k=6)[1]; C = C[q].mean(1); soft = soft[q].mean(1); n = N[q[:, :3]].mean(1); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    e = v[t]; f = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]); t = t if (f * n[t[:, 0]]).sum() > 0 else t[:, ::-1]; vc, tc = thin(v, np.ascontiguousarray(t), 0.2); vc = vc.astype(float); nc = n[cKDTree(v).query(vc)[1]]; m, mc = v[t].mean(1)[:, :2], vc[tc].mean(1)[:, :2]; cuts = []

    def cut(i, j):
        long = np.ptp(m[i], axis=0)
        if long.max() <= a.side: cuts.append((i, j)); return
        k = long.argmax(); at = np.median(m[i, k]); cut(i[m[i, k] < at], j[mc[j, k] < at]); cut(i[m[i, k] >= at], j[mc[j, k] >= at])
    cut(np.arange(len(t)), np.arange(len(tc)))
    for k, (i, j) in enumerate(cuts):
        at = lambda s: os.path.join(a.out, '%s_%02d%s.raw' % (a.name, k, s)); u, w = np.unique(t[i], return_inverse=True); uc, wc = np.unique(tc[j], return_inverse=True); w, wc = w.reshape(-1, 3), wc.reshape(-1, 3); no = np.zeros((len(uc), 3))
        CL.raw(at(''), v[u], n[u], C[u], w); soft[u].astype('<f4').tofile(at('_soft').replace('.raw', '.f32')); CL.raw(at('_col'), vc[uc], no, no, wc); CL.raw(at('_shade'), vc[uc] - nc[uc] * 0.12, nc[uc], no, wc)
    print(len(F), 'triangles to', len(t), '(bump and shade', len(tc), ') in', len(cuts), 'parts;', 'paint', C.min(0).round(3), np.median(C, 0).round(3), C.max(0).round(3))


if __name__ == '__main__': main()

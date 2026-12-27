"""The Canyons' walls as solid rock, for a level that shows them from outside (27 Dec 2026). In the Canyons they are shells: only what is seen from the canyon was kept. A back sewn onto a shell leaves a seam
(tried, and Gary saw its holes), so here shell and back are never two things: the shell is read as the front of a mass, the mass is worked out as one field and skinned once.
  python3 tools/blockout/wall_solid.py shells <raw folder> <out folder> <name> PIECE,PIECE,...      -> <name>_00: those shells as one closed rock. What is wrapped by them (winding number) is rock; away from them it wears in beds and blocks
  python3 tools/blockout/wall_solid.py grown <raw folder> <out folder> <name> WALL [cap]             -> <name>_00: one of picture_walls.WALLS grown in a box that holds all of it (in the Canyons its box saws it off)
Each writes _col and _shade too (coral_trees_bake.gd makes them .res), and says how many open edges stand over the sand: that must be 0."""
import base64, glob, json, os, sys
import numpy as np
from numba import njit, prange
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, maximum_filter, minimum_filter, zoom
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from skimage.measure import label, marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from one_wall import settled
import canyons_level as CL, first_cave_light as FC, picture_walls as PW
from grid import vnoise, _h
CELL, LOW = .3, -20.5      # m: the coarse grid; the level at which the shells are mirrored, or their open feet would let the inside out
WRAP, THICK, LIP, BEFORE, FINE, RIM, THIN = .22, .8, .75, 2.8, .15, .45, .9      # wrapped by so much of the shells a place is rock; a skin that wraps nothing is a slab, m; the rock goes on so far round a skin's edge; and before a sawn face; the grid the skin is made on; a front's own ragged edge, so wide, is not followed: it hung over the rock like roots
CALM = .6      # the bare back's pink and orange so far toward their mean: in the full sun outside they are paint
ROCK = [.33, .245, .215]      # the bare back's mean colour: the front's brown grey

@njit(parallel=True, fastmath=True, cache=True)
def winding(Q, T):      # near a face its true solid angle, from 4 m on its area alone (a third of a percent off, 20 times faster)
    o = np.zeros(len(Q), np.float32); M = np.empty((len(T), 6))
    for t in range(len(T)):
        a, b, c = T[t, :3], T[t, 3:6], T[t, 6:]; M[t, :3] = (a + b + c) / 3; M[t, 3:] = np.cross(b - a, c - a) / 2
    for i in prange(len(Q)):
        s = 0.; px, py, pz = Q[i]
        for t in range(len(T)):
            x, y, z = M[t, 0] - px, M[t, 1] - py, M[t, 2] - pz; r = x * x + y * y + z * z
            if r > 16.: s += .5 * (x * M[t, 3] + y * M[t, 4] + z * M[t, 5]) / (r * np.sqrt(r)); continue
            ax, ay, az, bx, by, bz, cx, cy, cz = T[t, 0] - px, T[t, 1] - py, T[t, 2] - pz, T[t, 3] - px, T[t, 4] - py, T[t, 5] - pz, T[t, 6] - px, T[t, 7] - py, T[t, 8] - pz
            a, b, c = (ax * ax + ay * ay + az * az) ** .5, (bx * bx + by * by + bz * bz) ** .5, (cx * cx + cy * cy + cz * cz) ** .5
            s += np.arctan2(ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx), a * b * c + (ax * bx + ay * by + az * bz) * c + (bx * cx + by * cy + bz * cz) * a + (cx * ax + cy * ay + cz * az) * b)
        o[i] = s / (2 * np.pi)
    return o

@njit(parallel=True, fastmath=True)
def carve(P, seed):      # m the back is worn in: beds that lie nearly flat, each worn back its own way and broken by its own upright joints into blocks, over broad bays; never outward, so nothing grows into a way
    o = np.zeros(len(P), np.float32); bed = 1.7
    for i in prange(len(P)):
        x, y, z = P[i]; bay = .5 + .5 * vnoise(x / 5., y / 5., z / 14., seed) + .25 * vnoise(x / 2.2, y / 2.2, z / 6., seed + 1); zz = z + .05 * x - .03 * y + .35 * vnoise(x / 7., y / 7., 1.7, seed + 2); u = zz / bed + .9 * vnoise(.3, .7, zz / (bed * 2.4), seed + 3); k = np.floor(u); c = u - k
        s = min(c / .22, 1.) * min((1 - c) / .3, 1.); s = 1 - (1 - s) ** 2.5; back = .5 + .5 * vnoise(x / 4.5, y / 4.5, k * 5.3, seed + 4)      # (a bed's lip is round, the slot under it narrow)
        a, b, w = PW.worley(x / 3.4 + .2 * vnoise(x / 1.5, y / 1.5, k, seed + 6), y / 3.4 + .2 * vnoise(x / 1.5 + 5, y / 1.5, k, seed + 7), k * 9.7 + .5, seed + 8)
        o[i] = .45 * max(bay, 0.) + .75 * (1 - s) + .9 * back + .45 * w + .3 * np.exp(-((b - a) / .07) ** 2) * s
    return o

def coarse(v, t, c):      # one point a cell: far off a shell counts by its area alone
    _, w = np.unique(np.floor(v / c).astype(int), axis=0, return_inverse=True); w = w.ravel(); n = np.bincount(w); p = np.c_[[np.bincount(w, v[:, k]) / n for k in range(3)]].T; t = w[t]; return p[t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]]

def spread(e, far):      # points all over these faces, so far apart at most: (points, which face)
    many = np.clip(np.ceil(np.linalg.norm(e - np.roll(e, 1, 1), axis=2).max(1) / far), 1, 60).astype(int); P, I = [np.zeros((0, 3))], [np.zeros(0, int)]
    for q in np.unique(many): b = np.array([(i + 1 / 3, j + 1 / 3, q - i - j - 2 / 3) for i in range(q) for j in range(q - i)] + [(i + 2 / 3, j + 2 / 3, q - i - j - 4 / 3) for i in range(q - 1) for j in range(q - 1 - i)]) / q; k = np.flatnonzero(many == q); P.append((b @ e[k]).reshape(-1, 3)); I.append(np.repeat(k, len(b)))
    return np.concatenate(P), np.concatenate(I)

def sawn(v, t):      # which faces lie in a side of the box the piece was grown in
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); big = np.linalg.norm(f, axis=1); m = v[t].mean(1); on = ((np.abs(f[:, :2]) > .97 * big[:, None]) & (np.minimum(m - v.min(0), v.max(0) - m)[:, :2] < .15)).any(1); return on & (big[on].sum() / 2 > 4)

def big_parts(v, t, least):
    a = np.r_[t[:, [0, 1]], t[:, [1, 2]]]; l = connected_components(coo_matrix((np.ones(len(a)), a.T), (len(v),) * 2))[1][t[:, 0]]; t = t[np.bincount(l)[l] > least]; use, r = np.unique(t, return_inverse=True); return v[use], r.reshape(-1, 3)

def open_edges(v, t): _, w = np.unique(np.round(v, 4), axis=0, return_inverse=True); w = w.ravel()[t]; w = w[(w[:, 0] != w[:, 1]) & (w[:, 1] != w[:, 2]) & (w[:, 2] != w[:, 0])]; E, c = np.unique(np.sort(np.concatenate([w[:, [0, 1]], w[:, [1, 2]], w[:, [2, 0]]]), 1), axis=0, return_counts=True); return int((c % 2 == 1).sum())

def closed(v, t):      # a pin hole that the skin's maker or the thinning left: a lid over its own edge
    E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); _, b, c = np.unique(np.sort(E, 1), axis=0, return_inverse=True, return_counts=True); E = E[c[b.ravel()] == 1]
    if not len(E): return v, t
    n, l = connected_components(coo_matrix((np.ones(len(E)), E.T), (len(v),) * 2)); u, l = np.unique(l[E[:, 0]], return_inverse=True); mid = np.array([v[E[l == k]].reshape(-1, 3).mean(0) for k in range(len(u))]); return np.r_[v, mid], np.r_[t, np.c_[E[:, ::-1], len(v) + l]]

def write(OUT, name, v, N, C, t):
    at = lambda s: os.path.join(OUT, name + '_00' + s + '.raw'); vc, tc = closed(*CL.skin_down(v, t, .15)); nc = N[cKDTree(v).query(vc)[1]]; CL.raw(at(''), v, N, C, t); CL.raw(at('_col'), vc, 0 * vc, np.zeros((len(vc), 3)), tc); CL.raw(at('_shade'), vc - nc * .3, nc, np.zeros((len(vc), 3)), tc)
    print(name + '_00', len(t), 'triangles, solid', len(tc), '; open edges', open_edges(v, t), 'and', open_edges(vc, tc), '; box', v.min(0).round(1), v.max(0).round(1))

def normals(F, h, lo): g = [np.gradient(F, h, axis=k) for k in range(3)]; return lambda x: (lambda q: -q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-9))(np.c_[[map_coordinates(a, ((x - lo) / h).T, order=1, mode='nearest') for a in g]].T)
def outward(v, t, nn): m = v[t].mean(1); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); return t if (f * nn(m)).sum() > 0 else t[:, ::-1]
bare_sky = lambda v, N: np.clip(.45 + .5 * N[:, 2], .2, 1) * np.clip(.45 + (v[:, 2] - LOW) / 22, .4, 1)

def shells(RAW, OUT, name, pieces):
    V, N, K, S, R, cuts = [], [], [], [], [], [np.zeros((0, 3))]
    for p in pieces.split(','):
        v, n, k, t = FC.read(os.path.join(RAW, p + '.raw')); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * n[t].sum(1)).sum() > 0 else t[:, ::-1]; S.append(coarse(v, t, 1.)); on = sawn(v, t); cuts.append(spread(v[t[on]], .4)[0]); t = t[~on]; E, c = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True); R.append(v[E[c == 1]].mean(1))
        q, i = spread(v[t], .14); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); f /= np.linalg.norm(f, axis=1, keepdims=True) + 1e-12; V.append(q); N.append(f[i]); K.append(k[t].mean(1)[i])
    V, N, K, S = map(np.concatenate, (V, N, K, S)); far = cKDTree(np.concatenate(R)).query(V, distance_upper_bound=RIM, workers=-1)[0] == np.inf; V, N, K = V[far], N[far], K[far]; cut = np.concatenate(cuts); T = np.r_[S, S[:, ::-1] * [1, 1, -1] + [0, 0, 2 * LOW]].reshape(-1, 9)
    lo = np.r_[V[:, :2].min(0) - 6, LOW + .5]; hi = np.r_[V[:, :2].max(0) + 6, min(V[:, 2].max() + .6, -.2)]; m = np.ceil((hi - lo) / (2 * CELL)).astype(int) + 1; n = 2 * m - 1; grid = lambda h, n: np.stack(np.meshgrid(*[lo[k] + h * np.arange(n[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3)
    print('fronts', len(V), 'points, shell faces', len(T), ', sawn', len(cut), ', grid', n); W = zoom(winding(grid(2 * CELL, m), T).reshape(m), n / m, order=1, grid_mode=False); P = grid(CELL, n)
    tree = cKDTree(V); _, few = np.unique(np.floor(V / .4).astype(int), axis=0, return_index=True); d, i = cKDTree(V[few]).query(P, workers=-1); i = few[i]; e = P - V[i]; out = (e * N[i]).sum(1); side = np.linalg.norm(e - out[:, None] * N[i], axis=1); c = cKDTree(cut).query(P, distance_upper_bound=BEFORE, workers=-1)[0] if len(cut) else np.full(len(P), np.inf)
    solid = ((W.ravel() > WRAP) | ((out < 0) & (d < THICK)) | ((c < BEFORE) & ~((out > 0) & (side < 1.)))).reshape(n); L = label(solid); b = np.bincount(L.ravel()); b[0] = 0; solid = b[L] * CELL ** 3 > 3
    D = distance_transform_edt(solid) - distance_transform_edt(~solid); D = (D - np.sign(D) * .5) * CELL; far = np.clip((d - .5) / 2.2, 0, 1); D = gaussian_filter(D, 1.).ravel() * (1 - far) + far * gaussian_filter(minimum_filter(maximum_filter(D, 9), 9), 2.5).ravel(); D = np.maximum(D, np.where(c < .8, .8 - c, -99)); D += LIP * np.clip(1 - (d - .5) / 1.2, 0, 1)
    # the skin: on a finer grid, and where a front is, the front itself says where the rock ends
    k = int(round(CELL / FINE)); n2 = k * (n - 1) + 1; F = gaussian_filter(zoom(D.reshape(n), n2 / n, order=1, grid_mode=False).astype('f4'), 1.2).ravel(); skin = np.flatnonzero((F > -.2) & (F < 3.5)); f = np.clip((zoom(d.reshape(n), n2 / n, order=1, grid_mode=False).ravel()[skin] - .5) / 2.2, 0, 1); x = np.c_[np.unravel_index(skin, n2)] * FINE + lo; x += normals(gaussian_filter(F.reshape(n2), 3.), FINE, lo)(x) * F[skin][:, None]; F[skin] -= carve(x, 41) * f * f * (3 - 2 * f);      # how deep it is worn is asked at the skin the point lies under: asked at the point itself it made caves with torn lips
    near = np.flatnonzero(zoom(d.reshape(n), n2 / n, order=1, grid_mode=False).ravel() < 1.3); Q = np.c_[np.unravel_index(near, n2)] * FINE + lo; d, i = tree.query(Q, k=4, workers=-1); e = Q[:, None] - V[i]; o = (e * N[i]).sum(2); side = np.linalg.norm(e[:, 0] - o[:, :1] * N[i[:, 0]], axis=1)
    soft = gaussian_filter(F.reshape(n2), .7).ravel(); F[skin] += np.clip(2 * f, 0, 1) * (soft[skin] - F[skin])      # (the blocks' edges stood in steps of the grid)
    w = 1 / (d + .03) ** 2; o = (o * w).sum(1) / w.sum(1); f = F[near]; front = np.clip(1.4 - side / .25, 0, 1); f = front * np.where(d[:, 0] < .9, np.minimum(-o, np.maximum(f, .3 - np.abs(o) * .2)), np.minimum(f, -o)) + (1 - front) * np.minimum(f, np.where(o > 0, .35 - o, 9)); F[near] = f; F = F.reshape(n2)
    q = np.concatenate(R); q = np.unique(np.round((q - lo) / FINE).astype(int), axis=0); q = q[((q >= 0) & (q < n2)).all(1)]; e = np.ones(n2, bool); e[tuple(q.T)] = 0; e = np.clip(1.5 - distance_transform_edt(e) * FINE / .6, 0, 1).astype('f4'); shut = gaussian_filter(minimum_filter(maximum_filter(F, 5), 5), 1.2); F += e * (np.maximum(shut, F) - F)      # where a front ended, the groove between it and the grown rock is filled: rock goes on there
    F[[0, -1]] = -1; F[:, [0, -1]] = -1; F[:, :, [0, -1]] = -1; v, t, _, _ = marching_cubes(F, 0., spacing=(FINE,) * 3); v, t = big_parts(v + lo, t, 6000); v, t = closed(*CL.skin_down(v, t, .3)); nn = normals(gaussian_filter(F, .8), FINE, lo); t = outward(v, t, nn); Nv = nn(v)
    d, i = tree.query(v, k=6); own = np.clip(1.3 - d[:, 0] / .6, 0, 1)[:, None]; paint = PW.stone_paint(PW.to_picture(v).astype(float), t, 19, 1.3)[0]; paint = paint / paint.mean(0) * ROCK; paint += CALM * (ROCK - paint); C = own * K[i].mean(1) + (1 - own) * np.c_[paint, bare_sky(v, Nv)]; off = cKDTree(v[t].mean(1)).query(V[few])[0]; print('new skin from the old fronts, m: half', np.percentile(off, [50, 90, 99]).round(2)); write(OUT, name, v, Nv, C, t)

def grown(RAW, OUT, name, wall, cap=''):
    P, lo, hi, h, seed, _, _, keep = PW.WALLS[wall]; P = [[*p[:2], max(p[2], lo[1] + 1.5 * (p[0] == 1 and p[8] > 5)), *p[3:]] for p in P]      # (their long spine ran on past the box: now it begins in it)
    q = np.array(P, float); ends = np.r_[q[:, 1:4] - (q[:, 9:12] + 1.), q[:, 1:4] + (q[:, 9:12] + 1.)][np.r_[q[:, 0], q[:, 0]] == 0]
    for r in q[q[:, 0] == 1]: R = max(r[7], r[8]) * r[9:12] + 1.6; ends = np.r_[ends, [r[1:4] - R, r[1:4] + R, r[4:7] - R, r[4:7] + R]]
    a, b = np.array(lo, float), np.array(hi, float); a[:2] -= np.ceil(np.maximum(a[:2] - ends.min(0)[:2], 0) / h) * h; b[:2] = np.maximum(b[:2], ends.max(0)[:2]); PW.WALLS[wall] = (P, tuple(a), tuple(b), *PW.WALLS[wall][3:]); F, o, cell = PW.grown(wall); print(wall, 'box', lo[:2], hi[:2], 'now', a[:2].round(1), b[:2].round(1), '; rock at its sides', int((F[[1, -2]] > 0).sum() + (F[:, [1, -2]] > 0).sum()))
    old = [FC.read(f) for f in glob.glob(os.path.join(RAW, 'pic%s_0?.raw' % wall))]; ov, ok = np.concatenate([a[0] for a in old]), np.concatenate([a[2] for a in old])
    n = int(round(THIN / cell[0])) | 1; e = np.ones(F.shape, bool); q = np.round((ov - o) / cell).astype(int); q = q[((q >= 0) & (q < F.shape)).all(1)]; e[tuple(q.T)] = 0; e = np.clip(distance_transform_edt(e) * cell[0] - .8, 0, 1); thick = gaussian_filter(maximum_filter(minimum_filter(F, n), n), 1.); F = F + e * (np.minimum(F, thick) - F)      # a bed worn thinner than that is gone: it stood over the top like torn paper. The front is left alone
    z = o[2] + cell[2] * np.arange(F.shape[2]); w = np.clip((z - ov[:, 2].max() + 1.9) / .5, 0, 1) * (cap == 'cap'); shut = minimum_filter(maximum_filter(F, n + 2), n + 2); whole = gaussian_filter(maximum_filter(minimum_filter(shut, n), n), 1.); F = F + w * (whole - F)      # "cap": its highest bed lies on the wall, no slot under it: against the light it was a torn sheet
    F = np.pad(F[:, :, :], ((0, 0), (0, 0), (1, 0)), constant_values=-1); o = o - [0, 0, cell[2]]; v, t, _, _ = marching_cubes(F, 0., spacing=tuple(cell)); v, t = big_parts(v + o, t, 1500); full = cKDTree(v), PW.paint(wall, v, t); v, t = CL.skin_down(v, t, keep); nn = normals(gaussian_filter(F, .5), cell[0], o); t = outward(v, t, nn); Nv = nn(v); dz, _ = settled(v, t); v[:, 2] -= dz; print('caps go down', np.unique(dz).round(2), 'm')
    d, i = cKDTree(ov).query(v); own = np.clip(1.5 - d / .4, 0, 1)[:, None]; c = full[1][full[0].query(v, k=4)[1]].mean(1)      # the front keeps the colour and the sky it has in the Canyons
    write(OUT, name, v, Nv, own * ok[i] + (1 - own) * np.c_[c + CALM * (c.mean(0) - c), bare_sky(v, Nv)], t)

if __name__ == '__main__': os.makedirs(sys.argv[3], exist_ok=True); globals()[sys.argv[1]](*sys.argv[2:])

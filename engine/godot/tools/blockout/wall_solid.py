"""The Canyons' walls as solid rock, for a level that shows them from outside (27 Dec 2026). In the Canyons they are shells: only what is seen from the canyon was kept. A back sewn onto a shell leaves a seam
(tried, and Gary saw its holes), so here shell and back are never two things: the shell is read as the front of a mass, the mass is worked out as one field and skinned once.
  python3 tools/blockout/wall_solid.py shells <raw folder> <out folder> <name> PIECE,PIECE,...      -> <name>_00, _01, ...: those shells as one closed rock, cut into parts of 15 m. What is wrapped by them (winding number) is rock; away from them it wears in beds and blocks
  python3 tools/blockout/wall_solid.py grown <raw folder> <out folder> <name> WALL [cap]             -> <name>_00: one of picture_walls.WALLS grown in a box that holds all of it (in the Canyons its box saws it off)
Each writes _col and _shade too (coral_trees_bake.gd makes them .res), and says how many open edges stand over the sand: that must be 0.
The bare side tells one story (SCAR, BLOCKS, story(), 28 Dec): a corner came down. <part>_fresh.f32 says for each point how fresh the break is (0 to 1), for whoever grows moss there; <part>_pore.f32 the same for porous stone. WALL_FIELD=<npz> keeps the field before the story."""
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
CELL, LOW, BARE_Y = .3, -20.5, 38.      # m: the coarse grid; (and north of which line of the garden's map the bare side ends); the level at which the shells are mirrored, or their open feet would let the inside out
CRACKS = dict(seed=14, bed=[.10, .05, 1.], beds=2.2, plates=4.2, depth=.20, width=.10, step=.05, weak=.05, show=.40, wander=.3)      # rock_cast/crack.py's record; {} = none
WRAP, THICK, LIP, BEFORE, FINE, RIM, THIN, HOLLOW = .22, 3.2, .75, 2.8, .1, .45, .9, 13      # wrapped by so much of the shells a place is rock; a skin that wraps nothing is a slab, m; the rock goes on so far round a skin's edge; and before a sawn face; the grid the skin is made on; a front's own ragged edge, so wide, is not followed: it hung over the rock like roots; a hollow at the back narrower than so many cells is filled with rock: a thin bent wall looked melted, however it was broken
SEED = 61      # how the bare back breaks: chosen in clay among five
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
def carve(P, seed):      # m the back is worn in: beds thick and thin, broken by upright joints that run in two directions into blocks with flat faces, each fallen back or left standing its own way, some gone; never outward, so nothing grows into a way
    o = np.zeros(len(P), np.float32); top = np.zeros(80, np.float64); z = -26.
    for k in range(1, 80): z += .55 + 2.1 * _h(k, 5, 2, seed) ** 1.6; top[k] = z      # thin beds are many, thick ones few
    for i in prange(len(P)):
        x, y, z = P[i]; bay = max(.45 + .6 * vnoise(x / 6., y / 6., z / 16., seed) + .2 * vnoise(x / 2.4, y / 2.4, z / 6., seed + 1), 0.); p, q = int(np.floor((.83 * x + .56 * y + .8 * vnoise(x / 5., y / 5., 3.3, seed + 17)) / 4.3)), int(np.floor((-.56 * x + .83 * y) / 5.1)); zz = z + .12 * x - .07 * y + .35 * vnoise(x / 8., y / 8., 1.7, seed + 2) + 1.5 * (_h(p, q, 3, seed + 18) - .5); k = 0      # tall cracks run through all beds, and beyond one the beds lie higher or lower: beds that ran on level all along were a wall built by a mason
        while k < 78 and top[k + 1] < zz: k += 1
        h = top[k + 1] - top[k]; low, high = zz - top[k], top[k + 1] - zz; soft = _h(k, 9, 4, seed + 5) < .22      # a soft bed is a slot
        # the block of this bed the place lies in: cells drawn out along the joints (true distance to the nearest joint, so that a crack is as wide everywhere)
        size = (1.3 + .8 * h) * (.8 + 1.5 * _h(k, 2, 6, seed + 15)); a = .5 + .25 * (_h(k, 1, 1, seed + 6) - .5); ca, sa = np.cos(a), np.sin(a); wx, wy = x + .25 * vnoise(x / 1.7, y / 1.7, k * 3.1, seed + 7), y + .25 * vnoise(x / 1.7 + 7, y / 1.7, k * 3.1, seed + 7); u, v = (wx * ca + wy * sa) / size, (-wx * sa + wy * ca) / size; iu, iv = int(np.floor(u)), int(np.floor(v)); b1 = 99.; bu = bv = 0.; bi = bj = 0
        for p in range(iu - 1, iu + 2):
            for q in range(iv - 1, iv + 2):
                cu, cv = p + .2 + .6 * _h(p, q, k, seed + 8), q + .2 + .6 * _h(p, q, k, seed + 9); d = (u - cu) ** 2 + (v - cv) ** 2
                if d < b1: b1 = d; bu, bv, bi, bj = cu, cv, p, q
        e = 99.
        for p in range(iu - 2, iu + 3):
            for q in range(iv - 2, iv + 3):
                if p == bi and q == bj: continue
                cu, cv = p + .2 + .6 * _h(p, q, k, seed + 8), q + .2 + .6 * _h(p, q, k, seed + 9); du, dv = cu - bu, cv - bv; n = np.sqrt(du * du + dv * dv); e = min(e, ((cu + bu) / 2 - u) * du / n + ((cv + bv) / 2 - v) * dv / n)
        e *= size; w = _h(bi, bj, k, seed + 10); back = .6 * w + (.35 if w > .82 else 0.) + .4 * _h(k, 7, 7, seed + 11); face = ((u - bu) * (_h(bi, bj, k, seed + 12) - .5) + (v - bv) * (_h(bi, bj, k, seed + 13) - .5)) * size * .5      # its face stands a little askew
        edge = min(e, low, high); broken = .13 + .3 * max(vnoise(x / .9, y / .9, z / .9, seed + 14), 0.)      # edges are broken off, not round
        calm = min(max(.62 + 1.3 * vnoise(x / 3.1, y / 3.1, z / 2.3, seed + 19), .12), 1.)      # in some places the joints are shut and the stone is whole
        o[i] = min(.5 * bay + max(back + face, 0.) * (.5 + .5 * calm), 1.25) + calm * ((.3 if soft else 0.) + max(broken - edge, 0.) * .8 + .32 * max(1 - e / .11, 0.) * (.1 + 1.1 * _h(bi + bj, k, 3, seed + 16)) + .22 * max(1 - low / .12, 0.))
    return o

def coarse(v, t, c):      # one point a cell: far off a shell counts by its area alone
    _, w = np.unique(np.floor(v / c).astype(int), axis=0, return_inverse=True); w = w.ravel(); n = np.bincount(w); p = np.c_[[np.bincount(w, v[:, k]) / n for k in range(3)]].T; t = w[t]; return p[t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]]

def spread(e, far):      # points all over these faces, so far apart at most: (points, which face)
    many = np.clip(np.ceil(np.linalg.norm(e - np.roll(e, 1, 1), axis=2).max(1) / far), 1, 60).astype(int); P, I = [np.zeros((0, 3))], [np.zeros(0, int)]
    for q in np.unique(many): b = np.array([(i + 1 / 3, j + 1 / 3, q - i - j - 2 / 3) for i in range(q) for j in range(q - i)] + [(i + 2 / 3, j + 2 / 3, q - i - j - 4 / 3) for i in range(q - 1) for j in range(q - 1 - i)]) / q; k = np.flatnonzero(many == q); P.append((b @ e[k]).reshape(-1, 3)); I.append(np.repeat(k, len(b)))
    return np.concatenate(P), np.concatenate(I)

def sawn(v, t):      # which faces lie in a side of the box the piece was grown in
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); big = np.linalg.norm(f, axis=1); m = v[t].mean(1); on = ((np.abs(f[:, :2]) > .97 * big[:, None]) & (np.minimum(m - v.min(0), v.max(0) - m)[:, :2] < .15)).any(1); return on & (big[on].sum() / 2 > 4)

def big_parts(v, t, least, keep=()):      # keep: boxes (middle, half as wide) whose parts stay, however small
    a = np.r_[t[:, [0, 1]], t[:, [1, 2]]]; l = connected_components(coo_matrix((np.ones(len(a)), a.T), (len(v),) * 2))[1][t[:, 0]]; mine = np.zeros(l.max() + 1, bool)
    for m, r in keep: k = (np.abs(v[t[:, 0]] - m) < r).all(1); mine[l[k]] = True
    t = t[(np.bincount(l)[l] > least) | (mine & (np.bincount(l) > 500))[l]]; use, r = np.unique(t, return_inverse=True); return v[use], r.reshape(-1, 3)

def open_edges(v, t): _, w = np.unique(np.round(v, 4), axis=0, return_inverse=True); w = w.ravel()[t]; w = w[(w[:, 0] != w[:, 1]) & (w[:, 1] != w[:, 2]) & (w[:, 2] != w[:, 0])]; E, c = np.unique(np.sort(np.concatenate([w[:, [0, 1]], w[:, [1, 2]], w[:, [2, 0]]]), 1), axis=0, return_counts=True); return int((c % 2 == 1).sum())

def closed(v, t):      # a pin hole that the skin's maker or the thinning left: a lid over its own edge
    E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); _, b, c = np.unique(np.sort(E, 1), axis=0, return_inverse=True, return_counts=True); E = E[c[b.ravel()] == 1]
    if not len(E): return v, t
    n, l = connected_components(coo_matrix((np.ones(len(E)), E.T), (len(v),) * 2)); u, l = np.unique(l[E[:, 0]], return_inverse=True); mid = np.array([v[E[l == k]].reshape(-1, 3).mean(0) for k in range(len(u))]); return np.r_[v, mid], np.r_[t, np.c_[E[:, ::-1], len(v) + l]]

def write(OUT, name, v, N, C, t, own=None, sunk=.3, side=15.):
    """<name>_00, _01, ...: cut into parts no longer than `side`. The game takes a part's level of detail by the nearest point of its box: as one piece of 58 m the wall was drawn in full wherever she stood near its box."""
    vc, tc = closed(*CL.skin_down(v, t, .15)); nc = N[cKDTree(v).query(vc)[1]]; print(name, len(t), 'triangles, solid', len(tc), '; open edges', open_edges(v, t), 'and', open_edges(vc, tc), '; box', v.min(0).round(1), v.max(0).round(1)); m, mc = v[t].mean(1)[:, :2], vc[tc].mean(1)[:, :2]; v, N, C, t = (v, N, C, t) if own is None else broken(v, t, N, own, C); cuts = []
    def cut(a, b):
        long = np.ptp(m[a], axis=0)
        if long.max() <= side: cuts.append((a, b)); return
        k = long.argmax(); at = np.median(m[a, k]); cut(a[m[a, k] < at], b[mc[b, k] < at]); cut(a[m[a, k] >= at], b[mc[b, k] >= at])
    cut(np.arange(len(t)), np.arange(len(tc)))
    for k, (a, b) in enumerate(cuts):
        at = lambda s: os.path.join(OUT, '%s_%02d%s.raw' % (name, k, s)); u, w = np.unique(t[a], return_inverse=True); uc, wc = np.unique(tc[b], return_inverse=True); wc = wc.reshape(-1, 3); no = np.zeros((len(uc), 3)); CL.raw(at(''), v[u], N[u], C[u, :4], w.reshape(-1, 3)); C.shape[1] > 4 and [C[u, 4 + q].astype('<f4').tofile(at(k_).replace('.raw', '.f32')) for q, k_ in enumerate(('_fresh', '_pore')[:C.shape[1] - 4])]; CL.raw(at('_col'), vc[uc], 0 * vc[uc], no, wc); CL.raw(at('_shade'), vc[uc] - nc[uc] * sunk, nc[uc], no, wc)
    print(name, 'in', len(cuts), 'parts of', [len(a) for a, _ in cuts])

def normals(F, h, lo): g = [np.gradient(F, h, axis=k) for k in range(3)]; return lambda x: (lambda q: -q / (np.linalg.norm(q, axis=1, keepdims=True) + 1e-9))(np.c_[[map_coordinates(a, ((x - lo) / h).T, order=1, mode='nearest') for a in g]].T)
def broken(v, t, N, own, C, turn=.8):      # an edge that broke off is an edge: a corner takes its light from the faces that lie within so much (cosine) of its own, and a point on an edge is there once for each side. One smooth normal for all made every block a loaf
    e = v[t]; f = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]); u = f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-12); c = t.ravel(); face = np.repeat(np.arange(len(t)), 3); o = np.argsort(c, kind='stable'); many = np.bincount(c, minlength=len(v)); first = np.r_[0, np.cumsum(many)[:-1]]
    k = many[c]; a = np.repeat(np.arange(len(c)), k); b = o[np.repeat(first[c], k) + np.arange(len(a)) - np.repeat(np.r_[0, np.cumsum(k)[:-1]], k)]; like = (u[face[a]] * u[face[b]]).sum(1) > turn; g = np.zeros((len(c), 3))
    for j in range(3): g[:, j] = np.bincount(a[like], f[face[b[like]], j], len(c))
    g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-12; w = np.maximum(own[c], .3); g = w * N[c] + (1 - w) * g; g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-12
    all_ = np.stack([np.bincount(c, g[:, j], len(v)) for j in range(3)], 1); all_ /= np.linalg.norm(all_, axis=1, keepdims=True) + 1e-12; least = np.ones(len(v)); np.minimum.at(least, c, (g * all_[c]).sum(1)); g = np.where((least > .95)[c][:, None], all_[c], g)      # no edge here: one point is enough (twice as many stopped the coarser levels early)
    _, one, back = np.unique(np.c_[c, np.round(g * 4)].astype(int), axis=0, return_index=True, return_inverse=True)
    return v[c[one]], g[one], C[c[one]], back.reshape(-1, 3)
def outward(v, t, nn): m = v[t].mean(1); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); return t if (f * nn(m)).sum() > 0 else t[:, ::-1]
bare_sky = lambda v, N: np.clip(.45 + .5 * N[:, 2], .2, 1) * np.clip(.45 + (v[:, 2] - LOW) / 22, .4, 1)

def sand():      # the garden's sand on the Canyons' axes: a foot goes into it
    D = os.path.join(CL.HERE, 'sandboxes', 'calm_garden'); L = json.load(open(os.path.join(D, 'profile.json'))); g = L['ground']; G = np.frombuffer(base64.b64decode(open(os.path.join(D, 'ground.b64')).read()), '<i2').reshape(g['ny'], g['nx']) / 100.; x, y, a = L['ledges']['from']; c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
    return lambda p, axis=None: (x + c * p[:, 0] - s * p[:, 1], y + s * p[:, 0] + c * p[:, 1])[axis] if axis is not None else map_coordinates(G, [y + s * p[:, 0] + c * p[:, 1] - g['y0'], x + c * p[:, 0] - s * p[:, 1] - g['x0']], order=1, mode='nearest')

def shells(RAW, OUT, name, pieces):
    V, N, K, S, R, cuts = [], [], [], [], [], [np.zeros((0, 3))]
    for p in pieces.split(','):
        v, n, k, t = FC.read(os.path.join(RAW, p + '.raw')); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * n[t].sum(1)).sum() > 0 else t[:, ::-1]; S.append(coarse(v, t, 1.)); on = sawn(v, t); cuts.append(spread(v[t[on]], .4)[0]); t = t[~on]; E, c = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True); R.append(v[E[c == 1]].mean(1))
        q, i = spread(v[t], .14); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); f /= np.linalg.norm(f, axis=1, keepdims=True) + 1e-12; V.append(q); N.append(f[i]); K.append(k[t].mean(1)[i])
    V, N, K, S = map(np.concatenate, (V, N, K, S)); far = cKDTree(np.concatenate(R)).query(V, distance_upper_bound=RIM, workers=-1)[0] == np.inf; V, N, K = V[far], N[far], K[far]; cut = np.concatenate(cuts); T = np.r_[S, S[:, ::-1] * [1, 1, -1] + [0, 0, 2 * LOW]].reshape(-1, 9)
    lo = np.r_[V[:, :2].min(0) - 10, LOW + .5]; hi = np.r_[V[:, :2].max(0) + 10, min(V[:, 2].max() + .6, -.2)]; m = np.ceil((hi - lo) / (2 * CELL)).astype(int) + 1; n = 2 * m - 1; grid = lambda h, n: np.stack(np.meshgrid(*[lo[k] + h * np.arange(n[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3)
    print('fronts', len(V), 'points, shell faces', len(T), ', sawn', len(cut), ', grid', n); W = zoom(winding(grid(2 * CELL, m), T).reshape(m), n / m, order=1, grid_mode=False); P = grid(CELL, n)
    tree = cKDTree(V); _, few = np.unique(np.floor(V / .4).astype(int), axis=0, return_index=True); d, i = cKDTree(V[few]).query(P, workers=-1); i = few[i]; e = P - V[i]; out = (e * N[i]).sum(1); side = np.linalg.norm(e - out[:, None] * N[i], axis=1); c = cKDTree(cut).query(P, distance_upper_bound=BEFORE, workers=-1)[0] if len(cut) else np.full(len(P), np.inf)
    solid = ((W.ravel() > WRAP) | ((out < 0) & (d < THICK)) | ((c < BEFORE) & ~((out > 0) & (side < 1.)))).reshape(n); L = label(solid); b = np.bincount(L.ravel()); b[0] = 0; solid = b[L] * CELL ** 3 > 3
    D = distance_transform_edt(solid) - distance_transform_edt(~solid); D = (D - np.sign(D) * .5) * CELL; far = np.clip((d - .5) / 2.2, 0, 1); near = gaussian_filter(D, 1.).ravel() * (1 - far); shut = lambda n, s: near + far * gaussian_filter(minimum_filter(maximum_filter(np.pad(D, n, constant_values=-9), n), n)[(slice(n, -n),) * 3], s).ravel()
    before = np.clip((sand()(P, 1) - BARE_Y) / 4., 0, 1)      # beyond this line is the canyon, where the fronts are looked at: nothing is filled or thickened there, or an arm of rock hangs before them
    D = before * shut(9, 2.5) + (1 - before) * shut(HOLLOW, 2.); D = np.maximum(D, np.where(c < .8, .8 - c, -99)); D += np.maximum(LIP * np.clip(1 - (d - .5) / 1.2, 0, 1), .8 * far * (1 - before) * np.clip((V[:, 2].max() - 1. - P[:, 2]) / 3, 0, 1))      # as much as the wear takes on the mean: a thin wall was worn through, or left smooth to save it
    # the skin: on a finer grid, and where a front is, the front itself says where the rock ends
    k = int(round(CELL / FINE)); n2 = k * (n - 1) + 1; F = gaussian_filter(zoom(D.reshape(n), n2 / n, order=1, grid_mode=False).astype('f4'), 1.2).ravel(); skin = np.flatnonzero((F > -.2) & (F < 3.5)); f = np.clip((zoom(d.reshape(n), n2 / n, order=1, grid_mode=False).ravel()[skin] - .5) / .7, 0, 1); x = np.c_[np.unravel_index(skin, n2)] * FINE + lo; x += normals(gaussian_filter(F.reshape(n2), 3.), FINE, lo)(x) * F[skin][:, None]; foot = np.clip((x[:, 2] - sand()(x)) / .7, 0, 1); nn = normals(gaussian_filter(F.reshape(n2), 3.), FINE, lo)(x); thick = np.max([map_coordinates(F.reshape(n2), ((x - a * nn - lo) / FINE).T, order=1, mode='nearest') for a in (.4, .8, 1.2, 1.7)], 0); F[skin] -= (np.minimum(carve(x, SEED), .75 * np.maximum(thick, 0)) * (.35 + .65 * foot) - .1 * (1 - foot)) * f * f * (3 - 2 * f);      # how deep it is worn is asked at the skin the point lies under: asked at the point itself it made caves with torn lips. Never deeper than three quarters of the rock that lies behind that point, or a joint is a slit one sees through
    near = np.flatnonzero(zoom(d.reshape(n), n2 / n, order=1, grid_mode=False).ravel() < 1.3); Q = np.c_[np.unravel_index(near, n2)] * FINE + lo; d, i = tree.query(Q, k=4, workers=-1); e = Q[:, None] - V[i]; o = (e * N[i]).sum(2); side = np.linalg.norm(e[:, 0] - o[:, :1] * N[i[:, 0]], axis=1)
    soft = gaussian_filter(F.reshape(n2), .65).ravel(); F[skin] += np.clip(2 * f, 0, 1) * (soft[skin] - F[skin])      # (the blocks' edges stood in steps of the grid)
    n = int(round(1.7 / FINE)) | 1; F = F.reshape(n2); x = np.zeros(F.size, 'f4'); x[skin] = f; F = np.maximum(F, np.where(x.reshape(n2) > 0, minimum_filter(maximum_filter(F, n), n) - .42, -99))      # no crack or slot goes in further than that: where several met they made a dark hole, and the wall looked hollow
    n = int(round(1.1 / FINE)) | 1; whole = gaussian_filter(maximum_filter(minimum_filter(F, n), n), 1.); x = np.zeros(F.size, 'f4'); x[skin] = f; z = V[:, 2].max() - lo[2] - FINE * np.arange(n2[2]); F = (F + x.reshape(n2) * np.clip((4.5 - z) / 1.5, 0, 1) * np.clip((F - whole - .12) / .15, 0, 1) * (np.minimum(whole, F) - F)).ravel()      # what the wear left thinner than that, a horn or a post on the top, has fallen (lower down it would eat the ledges)
    g = np.stack(np.meshgrid(lo[0] + FINE * np.arange(n2[0]), lo[1] + FINE * np.arange(n2[1]), indexing='ij'), -1).reshape(-1, 2); g = np.clip((sand()(g) + .8 - lo[2]) / FINE, 0, n2[2] - 2); g0 = g.astype(int); D = F.reshape(-1, n2[2]); up = g[:, None] - np.arange(n2[2])[None]; foot = np.take_along_axis(D, g0[:, None], 1) * (1 - g + g0)[:, None] + np.take_along_axis(D, g0[:, None] + 1, 1) * (g - g0)[:, None] + .22 * FINE * up; x = np.zeros(F.size, 'f4'); x[skin] = f; D[:] = np.where(up > 0, np.minimum(D, foot + 3 * (1 - x.reshape(D.shape))), D); F = D.ravel()      # a foot goes down steeply: thin and flat it lay on the sand like a cloth's hem
    w = 1 / (d + .03) ** 2; o = (o * w).sum(1) / w.sum(1); f = F[near]; front = np.clip(1.4 - side / .25, 0, 1); f = front * np.where(d[:, 0] < .9, np.minimum(-o, np.maximum(f, .3 - np.abs(o) * .2)), np.minimum(f, -o)) + (1 - front) * np.minimum(f, np.where(o > 0, .35 - o, 9)); F[near] = f; F = F.reshape(n2)
    q = np.concatenate(R); q = np.unique(np.round((q - lo) / FINE).astype(int), axis=0); q = q[((q >= 0) & (q < n2)).all(1)]; e = np.ones(n2, bool); e[tuple(q.T)] = 0; e = np.clip(1.5 - distance_transform_edt(e) * FINE / .6, 0, 1).astype('f4'); n = 2 * int(round(.3 / FINE)) + 1; shut = np.maximum(gaussian_filter(minimum_filter(maximum_filter(F, n), n), .18 / FINE), F); F += e * (np.minimum(shut, gaussian_filter(maximum_filter(minimum_filter(shut, n + 2), n + 2), .1 / FINE)) - F)      # where a front ended, the groove between it and the grown rock is filled, and a spike of its ragged edge is broken off: rock goes on there
    F = fallen(F, lo)
    n = int(round(.9 / FINE)) | 1; z = V[:, 2].max() - lo[2] - FINE * np.arange(n2[2]); w = np.clip(4.5 - z, 0, 1); F += w * (gaussian_filter(np.minimum(maximum_filter(minimum_filter(F, n), n), F), .8) - F)      # what stands on the top, thinner than that, is gone too: an old front's ragged edge lay there as a skin a hand thick, and two horns of it stood against the light
    if os.environ.get('WALL_FIELD'): np.savez(os.environ['WALL_FIELD'], F=F.astype('f4'), lo=lo)      # to try a story on it in seconds
    F, fresh = story(F, lo)
    F[[0, -1]] = -1; F[:, [0, -1]] = -1; F[:, :, [0, -1]] = -1; v, t, _, _ = marching_cubes(F, 0., spacing=(FINE,) * 3); v, t = big_parts(v + lo, t, 6000, blocks()); v, t = closed(*CL.skin_down(v, t, .26 * (FINE / .15) ** 2)); nn = normals(gaussian_filter(F, .12 / FINE), FINE, lo); t = outward(v, t, nn); Nv = nn(v)
    # An underside is lit by the bright sand below it. (Where a front ended under rock of its own it was dark; that rock is gone here, and the dark stayed as a black patch like a hole: there the new light counts.) Rock round a point shuts out its light: cracks dark, broken edges bright. With the open sky's light alone the blocks looked like dough in the game
    d, i = tree.query(v, k=6); own = np.clip(1.3 - d[:, 0] / .6, 0, 1)[:, None]; paint = PW.stone_paint(PW.to_picture(v).astype(float), t, 19, 1.3)[0]; paint = paint / paint.mean(0) * ROCK; paint += CALM * (ROCK - paint); shut = [map_coordinates(gaussian_filter((F > 0).astype('f4'), a / FINE), ((v + Nv * .6 * a - lo) / FINE).T, order=1, mode='nearest') for a in (.18, .5)]; shut = np.clip(1 - 1.5 * (.5 * shut[0] + .5 * shut[1] - .275), .22, 1.18)[:, None]; C = np.c_[paint * (.45 + .55 * shut), np.clip(bare_sky(v, Nv)[:, None] * shut, .2 + .22 * np.clip(-Nv[:, 2:], 0, 1), 1)]; old = K[i].mean(1); print('too dark in the old fronts', int(((old[:, 3] < .5 * C[:, 3]) & (own[:, 0] > .3)).sum())); own = own * np.clip(old[:, 3:] / (.5 * C[:, 3:]) * 2 - 1, 0, 1); C = own * old + (1 - own) * C; C[:, :3] *= 1 - DIM * fresh.dim(v)[:, None]; q = fresh(v)[:, None]; C[:, :3] += q * (FRESH * (.55 + .45 * shut) * (C[:, :3].mean(1, keepdims=True) / C[:, :3].mean()).clip(.9, 1.1) - C[:, :3]); C = np.c_[C, q, fresh.pore(v)]; off = cKDTree(v[t].mean(1)).query(V[few])[0]; print('new skin from the old fronts, m: half', np.percentile(off, [50, 90, 99]).round(2)); write(OUT, name, v, Nv, C, t, own * (1 - q), .12)

def fallen(F, lo, neck=.6, hold=.45, most=10., times=3):
    """A stone on a neck too thin for it has fallen (Gary, 28 Dec: "are these floating rocks?"; in the haze the neck behind it was not seen). A stone is a thick core with the rock nearest to it; it goes, cut across the neck, if it is under `most` m3
    and touches the rest with less than `hold` of one side of a cube its size. So does a loose piece of that size. It lies where it fell, straight below, a third in the sand (Gary, 28 Dec: "Why are you taking out the rubble and broken rock. They are good for framing too")."""
    h = 2 * FINE; S = F[::2, ::2, ::2] > 0; first = S.copy(); W = label(S, connectivity=1); n = np.bincount(W.ravel()) * h ** 3; n[0] = 0; S &= n[W] > most; stones = [W == k for k in np.flatnonzero((n <= most) & (n > .3))]
    for _ in range(times):
        core = distance_transform_edt(S) * h > neck / 2; L = np.where(S, label(core, connectivity=1)[tuple(distance_transform_edt(~core, return_distances=False, return_indices=True))], 0); V = np.bincount(L.ravel()) * h ** 3; A = np.zeros(len(V))
        for k in range(3): a = np.moveaxis(L, k, 0); m = (a[:-1] != a[1:]) & (a[:-1] > 0) & (a[1:] > 0); A += np.bincount(a[:-1][m], minlength=len(V)) + np.bincount(a[1:][m], minlength=len(V))
        go = (V < most) & (A * h * h / 1.5 < hold * V ** (2 / 3)); go[0] = 0; stones += [L == k for k in np.flatnonzero(go & (V > .3))]; S &= ~go[L]      # (/ 1.5: a slanting cut is counted in steps)
        if not go.any(): break
    gone = first & ~S; soft = lambda m, w: gaussian_filter((distance_transform_edt(m) - distance_transform_edt(~m)).clip(-9, 9) * h, w); out = -soft(gone, 1.) - .1; lies = np.full(S.shape, -9.)
    for m in stones:
        p = np.argwhere(m); foot, tall = p[:, 2].min(), np.ptp(p[:, 2]) + 1; ground = (sand()(p[:, :2].mean(0)[None] * h + lo[:2])[0] - lo[2]) / h - .33 * tall; low = max(int(round(foot - ground)), 0); down = next((d for d in range(tall, low) if S[p[:, 0], p[:, 1], np.maximum(p[:, 2] - d, 0)].mean() > .2), low)      # (a ledge below stops it)
        q = p - [0, 0, down]; q = q[q[:, 2] >= 0]; b = np.zeros_like(m); b[tuple(q.T)] = 1; lies = np.maximum(lies, soft(b, .7)); print('a stone of', round(len(p) * h ** 3, 1), 'm3 fell', round(down * h, 1), 'm to', (q.mean(0) * h + lo).round(1), 'on', 'sand' if down == low else 'a ledge')
    grow = lambda e: zoom(e, np.array(F.shape) / e.shape, order=1, grid_mode=False); return np.maximum(np.minimum(F, grow(out)), grow(lies)) if gone.any() else F

# The bare side's story (Gary, 28 Dec: "Kind of look too barren now. Needs some thing. Complexity. Visual cues. Stories."), on the garden's map: a corner came down. One calm pale face where it broke off, two or three large clean blocks at its foot, trailing round the corner to the
# gap. "The old one was cleaner and have less artifacts": no slivers, no crumbs.
SCAR = [((90.6, 28.8), (-.72, -.69), 1.9, .16, -11.2, 3.6), ((97.6, 25.2), (-.04, -1.0), 1.2, .10, -8.9, 3.4)]      # the break's two faces, each one joint of the rock, open to the side and to the top: where the old skin stood; which way it looks; m deep; how far it leans back; the bed it stands on; half as wide, m
BLOCKS = [((93.6, 22.7), (3.2, 2.4, 1.9), 150, 24), ((97.8, 22.9), (2.1, 1.5, 1.2), 74, -31), ((96.3, 21.2), (1.2, 1.0, .8), 38, 27)]      # where; long, wide, high; turned; tipped
SHUT = [((98.5, 26.0), -6.35, .9), ((97.9, 27.5), -5.15, .85), ((92.0, 29.3), -5.35, .8)]      # a hollow that is closed: over the long dark one it was the eye to its mouth, and the wall's low end an animal's head; the long one stays, for fish. The last: a lone pit over the way through, a nostril. Where; m high; half as wide, m
PORES = [((89.4, 30.6), -8.2, 1.7, 1.9, 44, 2)]      # old reef stone, eaten into holes: only in one patch, along the beds and beside the hollows, calm faces between them (Gary: "not too noisy"). Middle, m high, half as long, half as high, how many, seed. One wide mouth, a few half that, then small ones
HOLES = [((91.0, 27.6), -8.7, (91.9, 38.4), -12.6, 1.85, 2.8, 17, .8)]      # a way right through beside the gap, high enough for her: light stands in it; and a deep low hollow for fish. From where, m high, to where, m high; half as wide, half as high; how far it leans, degrees; how much of its width is gone at the top (1 = a point: a square one high up was a window in a house)
DIM = .42      # so much darker lies the old film in the seams between the beds: in the bright water their own shade alone did not draw them
FRESH = np.array([.47, .375, .325])      # the inside of this rock: its own hue, lighter

def blunt(q, r=.10): q = np.sort(np.asarray(q), 0); a, b = q[0], q[1]; h = np.clip(.5 + .5 * (b - a) / r, 0, 1); return a * h + b * (1 - h) - r * h * (1 - h)      # inside all of these faces, m; where two meet the edge is worn by a hand's width, not a knife

def worn(F, lo, r=.15):
    """Every edge that stands out is worn round, as wide as a ball of r m (Gary, 28 Dec, on this wall and the block at its foot: "some parts of the rock ... are too sharp angular"): the rock is what such a ball can fill, rolled about inside it. A hollow keeps its edge, faces and outline stay where they are, nothing grows,
    so no way gets narrower. At .26 the beds' ledges melted together and the wall was dough (a fresh viewer, 28 Dec); the loose blocks carry their own, wider wear (BLOCKS). Only on the bare side: the canyon's own fronts are looked at from in there."""
    n = np.array(F.shape); gy, gx = [lo[k] + FINE * np.arange(n[k]) for k in (1, 0)]; at = sand(); g = np.stack(np.meshgrid(gx, gy, indexing='ij'), -1).reshape(-1, 2); w = np.clip((BARE_Y + 1. - at(np.c_[g, 0 * g[:, 0]], 1)) / 4., 0, 1).reshape(n[0], n[1]); i, j = [np.flatnonzero(w.max(1 - k) > 0) for k in (0, 1)]; c = slice(i[0], i[-1] + 1), slice(j[0], j[-1] + 1); A = F[c]; w = w[c][:, :, None]
    G = np.sqrt(sum(np.gradient(gaussian_filter(A, .7), FINE, axis=k) ** 2 for k in range(3))); near = np.clip(A / np.clip(G, .35, 3), -.12, .12); solid = A > 0; d = distance_transform_edt(solid).astype('f4') * FINE - FINE / 2; d = np.where(np.abs(near) < .12, np.where(solid, np.maximum(near, 0), near), np.where(solid, d, -.12))
    core = d > r; out, at_ = distance_transform_edt(~core, return_indices=True); ball = gaussian_filter((r + (d[tuple(at_)] - r) - out * FINE).astype('f4'), 1.1); k = np.minimum(A, np.where(ball > .5 * r, A, ball)); F = F.copy(); F[c] = A + w * (k - A); return F

def seams(F, lo, most=.2):
    """What lies hollow between two beds is eaten deeper, so that the beds still read once their lips are worn round (without it the worn wall was dough: no line left to say how big it is). Two widths: the narrow seam, and the broad hollow under a bed. Nothing stands out farther than before."""
    n = np.array(F.shape); gy, gx = [lo[k] + FINE * np.arange(n[k]) for k in (1, 0)]; g = np.stack(np.meshgrid(gx, gy, indexing='ij'), -1).reshape(-1, 2); w = np.clip((BARE_Y + 1. - sand()(np.c_[g, 0 * g[:, 0]], 1)) / 4., 0, 1).reshape(n[0], n[1])[:, :, None].astype('f4'); A = np.clip(F, -1.2, 1.2); cut = 0
    for wide, k in ((.22, 2.4), (.5, 1.0)): s = wide / FINE; cut = cut + k * np.clip(gaussian_filter(A, (1.6 * s, 1.6 * s, s)) - gaussian_filter(A, .5 * s) - .012, 0, 1)      # longer along a bed than across it: level seams first
    cut = w * gaussian_filter(most * np.tanh(cut / most), .6); return F - cut, cut / most

def onto(g): at = sand(); O = [at(np.array([[0., 0, 0], [1, 0, 0]]), k) for k in (0, 1)]; c, s = O[0][1] - O[0][0], O[1][1] - O[1][0]; return np.array([c * (g[0] - O[0][0]) + s * (g[1] - O[1][0]), -s * (g[0] - O[0][0]) + c * (g[1] - O[1][0])])      # a place on the garden's map, on the wall's own axes

def blocks(): return [(np.r_[onto(g), sand()(np.r_[onto(g), 0.][None])[0] - .02 * b[2]], .6 * b[0]) for g, b, _, _ in BLOCKS]      # they lie free of the wall: as small loose parts they would be swept out

def story(F, lo):
    """-> the field with it, and which points are a fresh break: 0 old skin ... 1 broken"""
    at = sand(); n = np.array(F.shape); back = onto; F = F.copy(); young = np.zeros(F.shape, 'f4'); eaten = np.zeros(F.shape, 'f4'); rim = np.full(F.shape, -9., 'f4')
    def near(g, z, R): m = np.r_[back(g), z]; a = np.clip(((m - R - lo) / FINE).astype(int), 0, n - 1); b = np.clip(((m + R - lo) / FINE).astype(int) + 1, 1, n); x = np.stack(np.meshgrid(*[lo[k] + FINE * np.arange(a[k], b[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3); return tuple(slice(i, j) for i, j in zip(a, b)), np.c_[at(x, 0), at(x, 1), x[:, 2]]
    wavy = lambda g, w, k: np.array([vnoise(a / w, b / w, d / w, k) for a, b, d in g], 'f4')
    for g0, z0, r in SHUT:
        w, g = near(g0, z0, 2.5 * r); n1 = 2 * int(round(r / FINE)) + 1; full = gaussian_filter(minimum_filter(maximum_filter(F[w], n1), n1), 1.5); k = np.clip(2 - np.linalg.norm(g - np.r_[g0, z0], axis=1) / r, 0, 1).reshape(full.shape); F[w] += k * np.maximum(full - F[w], 0)
    for g0, look, deep, lean, low, half in SCAR:
        look = np.array(look) / np.hypot(*look); w, g = near(g0, low + 3., 7.); e = g[:, :2] - g0; out, along, z = e @ look, e @ [-look[1], look[0]], g[:, 2]
        up = z - low; step = .5 * np.clip((along - .55 * up + .9) / .2, 0, 1); q = blunt([out + deep - step - lean * up, up + .16 * along - .08 * out, half + .30 * up - along + .5 * out, half - .42 * up + along + .9 * out], .6) + .05 * wavy(g, 1.1, 71); young[w] = np.maximum(young[w], np.clip(1.5 - np.abs(q) / .2, 0, 1).reshape(young[w].shape) * (F[w] > -.2)); F[w] = np.minimum(F[w].ravel(), -q).reshape(F[w].shape)      # its two sides lean the same way, as this rock's joints do, and one more joint steps the face (upright sides and one flat face made a garage door of it); the sides flare open (a side square to the face was a black slit with a jagged edge); it stands on a bed and is open above: a roof over it made a window of it
    for k, (g0, z0, g1, z1, wide, high, lean, point) in enumerate(HOLES):      # a block or two is gone out of the wall: flat faces along the rock's joints, none level, narrower inside, its rim worn
        p, q1 = np.r_[g0, z0], np.r_[g1, z1]; L = np.linalg.norm(q1 - p); f = (q1 - p) / L; r = np.cross(f, [0, 0, 1.]); r /= np.linalg.norm(r); u = np.cross(r, f); b = np.radians(lean); r, u = r * np.cos(b) + u * np.sin(b), u * np.cos(b) - r * np.sin(b); w, g = near((p[:2] + q1[:2]) / 2, (z0 + z1) / 2, L / 2 + 2 * max(wide, high)); e = g - p; t, x, y = e @ f, e @ r, e @ u; way = 1 - .22 * np.clip(np.sin(np.pi * np.clip(t / L, 0, 1)), 0, 1)
        thin = 1 - (.8 if point < .5 else 0) * np.clip(np.abs(x + .3 * wide) / (1.3 * wide), 0, 1) ** 1.5; o = .5 * point * wide * (y / high + 1) - .3 * point * wide; q = blunt([wide * way - x - .10 * y - 1.25 * o, wide * way + x - .12 * np.maximum(y, 0) + .42 * np.minimum(y, 0) - .75 * o, high * way * thin - y + .20 * x, high * way * thin + y + .10 * x, t + 1.5, L + (1.5 if k == 0 else 0) - t], .45) + .07 * wavy(g, .8, 91 + k); young[w] = np.maximum(young[w], .6 * np.clip(1.5 - np.abs(q) / .2, 0, 1).reshape(young[w].shape) * (F[w] > -.2)); F[w] = np.minimum(F[w].ravel(), -q).reshape(F[w].shape); rim[w] = np.maximum(rim[w], q.reshape(F[w].shape))
    F = worn(F, lo); full = F; F, dim = seams(F, lo)      # before the pores: the ball does not fit between them and took them away
    for g0, z0, r in SHUT: w, g = near(g0, z0, 2.5 * r); k = np.clip(2 - np.linalg.norm(g - np.r_[g0, z0], axis=1) / r, 0, 1).reshape(dim[w].shape); F[w] += k * (full[w] - F[w]); dim[w] *= 1 - k      # what was closed stays closed
    # last what time opened: a few long thin cracks and beds a little in and out of each other, as on scanned cliffs (rock_cast/crack.py); none at an opening, a break or a place that was closed
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rock_cast')); from crack import crack
    keep = [[*back(g), z, R] for g, z, R in [(np.array(a[0:1][0]), a[1], 2.2 * a[2]) for a in SHUT] + [(np.array(a[0]), a[1], 1.2 * max(a[4], a[5]) + .6) for a in HOLES] + [(np.array(a[2]), a[3], 1.2 * max(a[4], a[5]) + .6) for a in HOLES]]
    F = crack(np.clip(F, -3, 3), FINE, lo, dict(CRACKS, keep=keep)) if CRACKS else F; np.save(os.environ["WALL_CRACKED"], F.astype("f2")) if os.environ.get("WALL_CRACKED") else None
    for g0, z0, long, high, count, seed in PORES:      # each pore goes in square to the face it sits in; none on a fresh break, none in the rim of an opening (it went ragged like torn paper)
        w, g = near(g0, z0, long + 1.4); f = F[w]; rng = np.random.default_rng(seed); G = np.stack(np.gradient(gaussian_filter(f, 4), FINE), -1).reshape(-1, 3); O = [at(np.array([[0., 0, 0], [1, 0, 0]]), v) for v in (0, 1)]; ca, sa = O[0][1] - O[0][0], O[1][1] - O[1][0]; G = np.c_[ca * G[:, 0] - sa * G[:, 1], sa * G[:, 0] + ca * G[:, 1], G[:, 2]]; skin = np.flatnonzero((np.abs(f.ravel()) < .06) & (young[w].ravel() < .3) & (rim[w].ravel() < -.55)); e = g[skin] - np.r_[g0, z0]; far = np.hypot(np.linalg.norm(e[:, :2], axis=1) / long, (e[:, 2] + .12 * e[:, 0]) / high); skin, far = skin[far < 1], far[far < 1]; cut = np.full(len(g), -9., 'f4'); had = []
        south = -G[skin] @ np.r_[0, -1., 0] / (np.linalg.norm(G[skin], axis=1) + 1e-6) > .2; skin, far = skin[south], far[south]
        warp = np.c_[wavy(g, .5, seed), wavy(g, .5, seed + 1), wavy(g, .5, seed + 2)]      # no pore is round
        for j in range(count * 40):
            if len(had) == count or not len(skin): break
            i = rng.integers(len(skin)); c = g[skin[i]]; r = max(min(.55, .22 * long) * (len(had) + 1) ** -.42, .2) * (1 - .3 * far[i]); d = min([np.linalg.norm(c - d) / (r + q) for d, q in had] or [1.])
            if d < .72 or (d > 1.25 and rng.random() < .93): continue      # they eat into one another, and new ones start at the rim of old ones: bunches with calm stone between, not a sieve
            had.append((c, r)); m = G[skin[i]]; m = m / (np.linalg.norm(m) + 1e-6); a = np.cross(m, [0, 0, 1.]); a /= np.linalg.norm(a) + 1e-6; b = np.cross(a, m); x = g - c - .3 * r * m + .5 * r * warp; cut = np.maximum(cut, r - np.sqrt((x @ a / 1.45) ** 2 + (x @ b / .84) ** 2 + (x @ m / 1.1) ** 2))
        cut = cut.reshape(f.shape); eaten[w] = np.maximum(eaten[w], np.clip(1 + cut / .3, 0, 1)); q = np.clip(.5 + .5 * (cut + f) / .12, 0, 1); F[w] = -(q * cut - (1 - q) * f + .12 * q * (1 - q)); F[w] += .6 * eaten[w] * (gaussian_filter(F[w], .6) - F[w])      # worn rims: cut sharp they were black paper on the stone
    for k, (g0, size, turn, tip) in enumerate(BLOCKS):
        size = np.array(size); z = at(np.r_[back(g0), 0.][None])[0] - .02 * size[2]; w, g = near(g0, z, .9 * size[0]); a, b = np.radians(turn), np.radians(tip); e = g - np.r_[g0, z]; u = np.c_[np.cos(a) * e[:, 0] + np.sin(a) * e[:, 1], -np.sin(a) * e[:, 0] + np.cos(a) * e[:, 1], e[:, 2]]; u = np.c_[np.cos(b) * u[:, 0] + np.sin(b) * u[:, 2], u[:, 1], -np.sin(b) * u[:, 0] + np.cos(b) * u[:, 2]]; rng = np.random.default_rng(410 + k); f = []
        for j in range(3):
            for sign in (1, -1): m = np.eye(3)[j] * sign + rng.normal(size=3) * .17; m /= np.linalg.norm(m); f.append(size[j] / 2 - u @ m)      # six faces, none square to another
        for _ in range(3): m = rng.normal(size=3); m[2] = abs(m[2]); m /= np.linalg.norm(m); f.append((np.abs(m) * size).sum() / 2 * rng.uniform(.52, .68) - u @ m)      # three corners broken off flat
        q = blunt(f, .42 * size[2]) + .13 * wavy(g, 1.5, 80 + k) + .06 * wavy(g * [1, 1, 2.2], .7, 85 + k); own = (np.argmin(f, 0) == 2 * (k % 2) + 1) & (np.abs(q) < .3); young[w] = np.maximum(young[w], own.reshape(young[w].shape)); F[w] = np.maximum(F[w], q.reshape(F[w].shape))      # the side it broke along is fresh, the rest is old skin
    young = gaussian_filter(young, .8); marks = lambda G: lambda v: np.clip(map_coordinates(G, ((v - lo) / FINE).T, order=1, mode='nearest') * 1.2 - .1, 0, 1); fresh = marks(young); fresh.pore = marks(eaten); fresh.dim = marks(gaussian_filter(maximum_filter(dim, 3), .7)); return F, fresh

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

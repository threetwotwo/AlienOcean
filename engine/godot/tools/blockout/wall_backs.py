"""Backs for a place's walls that another level shows from outside (27 Dec 2026). The Canyons' walls are shells, grown to be seen from the canyon: from the calm garden one looked into the hollow.
Here the hollow is closed as one mass: how far a point is wrapped by the shells (their winding number) says what is rock, and where that rock has no skin it gets one, laid in the same beds.
  python3 tools/blockout/wall_backs.py <raw folder> <out folder> <level whose "ledges" borrow them, e.g. calm_garden> [name, default back]
writes <name>_00.raw, _col.raw, _shade.raw on the walls' own axes (coral_trees_bake.gd makes them .res; then name the piece in that level's "parts")."""
import json, os, sys
import numpy as np
from numba import njit, prange
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from skimage.measure import label, marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import canyons_level as CL, first_cave_light as FC, picture_walls as PW
from grid import vnoise, _h
CELL, RIM, LOW, WRAP, THICK, LIP, BEFORE = .3, .14, -20.5, .22, .8, .75, 2.8      # WRAP: wrapped by so much of a shell a place is rock; THICK m: a skin that wraps nothing is a slab; LIP m: the back reaches so far round a skin's edge. The rest, m: the grid; how deep the back lies under a skin that is there; the level at which the shells are mirrored, or their open feet would let the inside out

@njit(parallel=True, fastmath=True, cache=True)
def winding(Q, T):
    o = np.zeros(len(Q), np.float32)
    for i in prange(len(Q)):
        s = 0.; px, py, pz = Q[i]
        for t in range(len(T)):
            ax, ay, az, bx, by, bz, cx, cy, cz = T[t, 0] - px, T[t, 1] - py, T[t, 2] - pz, T[t, 3] - px, T[t, 4] - py, T[t, 5] - pz, T[t, 6] - px, T[t, 7] - py, T[t, 8] - pz
            a, b, c = (ax * ax + ay * ay + az * az) ** .5, (bx * bx + by * by + bz * bz) ** .5, (cx * cx + cy * cy + cz * cz) ** .5
            s += np.arctan2(ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx), a * b * c + (ax * bx + ay * by + az * bz) * c + (bx * cx + by * cy + bz * cz) * a + (cx * ax + cy * ay + cz * az) * b)
        o[i] = s / (2 * np.pi)
    return o

@njit(parallel=True, fastmath=True, cache=False)
def carve(P, seed):      # m the back is worn in: uneven beds that dip a little, broken into blocks that stand out and fall back, over broad bays; never outward, so nothing grows into a way
    o = np.zeros(len(P), np.float32); bed = 1.9
    for i in prange(len(P)):
        x, y, z = P[i]; bay = .5 + .5 * vnoise(x / 5., y / 5., z / 14., seed) + .25 * vnoise(x / 2.2, y / 2.2, z / 6., seed + 1); zz = z + .07 * x - .05 * y + .9 * vnoise(x / 7., y / 7., 1.7, seed + 2); u = zz / bed + 1.1 * vnoise(.3, .7, zz / (bed * 2.4), seed + 3); k = np.floor(u); c = u - k
        s = min(c / .3, 1.) * min((1 - c) / .16, 1.); s = s * s * (3 - 2 * s); patch = min(max(.5 + 1.1 * vnoise(x / 4., y / 4., z / 4., seed + 4), .08), 1.)
        a, b, w = PW.worley(x / 3.1 + .3 * vnoise(x / 2., y / 2., z / 2., seed + 6), y / 3.1 + .3 * vnoise(x / 2. + 5, y / 2., z / 2., seed + 7), zz / 2.3, seed + 8)
        o[i] = .5 * max(bay, 0.) + 1.1 * (1 - s * (.45 + .75 * _h(int(k), 3, 1, seed + 5))) * patch + 1.0 * w + .35 * np.exp(-((b - a) / .1) ** 2)
    return o

def open_edges(v, n, t):      # (edge, the skin's normal there) where a skin ends
    _, w = np.unique(np.round(v, 3), axis=0, return_inverse=True); w = w.ravel(); E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); q = np.sort(w[E], 1); _, b, c = np.unique(q, axis=0, return_inverse=True, return_counts=True); E = E[(c[b.ravel()] == 1) & (q[:, 0] != q[:, 1])]; return np.c_[v[E].reshape(-1, 6), n[E].sum(1)]

def sawn(v, t):      # (which faces lie in a side of the box the piece was grown in, points all over them, under .4 m apart)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); big = np.linalg.norm(f, axis=1); m = v[t].mean(1); on = ((np.abs(f[:, :2]) > .97 * big[:, None]) & (np.minimum(m - v.min(0), v.max(0) - m)[:, :2] < .15)).any(1)
    if big[on].sum() / 2 < 4: return on & False, np.zeros((0, 3))
    e = v[t[on]]; many = np.clip(np.ceil(np.linalg.norm(e - np.roll(e, 1, 1), axis=2).max(1) / .4), 1, 24).astype(int); return on, np.concatenate([(np.array([(a, b, q - a - b) for a in range(q + 1) for b in range(q + 1 - a)]) / q @ e[many == q]).reshape(-1, 3) for q in np.unique(many)])

def wound(Q, T, kept):      # the slow part, kept beside the result while the walls stay the same
    if os.path.exists(kept) and (lambda k: k['q'].shape == Q.shape and np.allclose(k['q'][-1], Q[-1]) and k['n'] == T.sum())(np.load(kept)): return np.load(kept)['w']
    w = winding(Q, T); np.savez(kept, q=Q, n=T.sum(), w=w); return w

def coarse(v, t, c):      # one point a cell: far off a shell counts by its area alone
    _, w = np.unique(np.floor(v / c).astype(int), axis=0, return_inverse=True); w = w.ravel(); n = np.bincount(w); p = np.c_[[np.bincount(w, v[:, k]) / n for k in range(3)]].T; t = w[t]; return p[t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]]

def main():
    RAW, OUT, LEVEL = sys.argv[1:4]; name = (sys.argv[4:5] or ['back'])[0]; os.makedirs(OUT, exist_ok=True); own = json.load(open(os.path.join(CL.HERE, 'sandboxes', LEVEL, 'profile.json')))['ledges']['parts']
    V, N, K, S, X, Z, cuts = [], [], [], [], [], [], []
    for p in own:
        if p.startswith(name): continue
        v, n, k, t = FC.read(os.path.join(RAW, p + '.raw')); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * n[t].sum(1)).sum() > 0 else t[:, ::-1]; S.append(coarse(v, t, 1.3)); X.append(open_edges(v, n, t)); on, c = sawn(v, t); Z.append(on); cuts.append(c); m = v[t].mean(1); a = n[t].sum(1); V.append(m); N.append(a / (np.linalg.norm(a, axis=1, keepdims=True) + 1e-9)); K.append(k[t].mean(1))
    V, N, K, S, Z = map(np.concatenate, (V, N, K, S, Z)); mir = S[:, ::-1] * [1, 1, -1] + [0, 0, 2 * LOW]; T = np.r_[S, mir].reshape(-1, 9)
    # a wall that ends at its growing box ends in a plane, as if sawn: before such a face stands more rock, worn like the rest, and the plane binds nothing
    flat = Z; cut = cKDTree(np.concatenate(cuts)); print('sawn faces', int(flat.sum()))
    lo = np.r_[V[:, :2].min(0) - 5 - BEFORE, LOW + .5]; hi = np.r_[V[:, :2].max(0) + 5 + BEFORE, min(V[:, 2].max() + .6, -.2)]; n = np.ceil((hi - lo) / CELL).astype(int) + 1; ax = [lo[k] + CELL * np.arange(n[k]) for k in range(3)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    m = (n + 1) // 2 + 1; Q = np.stack(np.meshgrid(*[lo[k] + 2 * CELL * np.arange(m[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3); W = map_coordinates(wound(Q, T, os.path.join(OUT, name + '_wound.npz')).reshape(m), np.stack(np.meshgrid(*[np.arange(k) / 2 for k in n], indexing='ij')), order=1).astype('f4')      # (smooth but for the skin itself, and there the skin decides)
    print('grid', n, 'faces', len(T), 'rock %.0f m3' % ((W > .5).sum() * CELL ** 3))
    V, N, K = V[~flat], N[~flat], K[~flat]; tree = cKDTree(V); d, near_i = tree.query(P); out = ((P - V[near_i]) * N[near_i]).sum(1)      # > 0: before the skin
    c, i = cut.query(P, distance_upper_bound=BEFORE + .6); side = np.linalg.norm(P - V[near_i] - out[:, None] * N[near_i], axis=1); more = (c < BEFORE) & ~((out > 0) & (side < 1.))      # round its corners too, but never before a grown skin
    solid = more.reshape(n) | (W > WRAP) | ((out < 0) & (d < THICK)).reshape(n); L = label(solid); big = np.bincount(L.ravel()); big[0] = 0; solid = big[L] * CELL ** 3 > .4
    D = distance_transform_edt(solid) - distance_transform_edt(~solid); D = gaussian_filter((D - np.sign(D) * .5) * CELL, 1.).ravel()
    far = np.clip((d - .5) / 2.2, 0, 1); D = np.maximum(D - carve(P, 41) * far * far * (3 - 2 * far), np.where(c < .8, .8 - c, -99)); near = d < 1.2; D = D + LIP * np.clip(1 - (d - .5) / 1.2, 0, 1); D[near] = np.minimum(D[near], -out[near] - RIM); D = D.reshape(n); D[[0, -1]] = -1; D[:, [0, -1]] = -1; D[:, :, -1] = -1
    v, t, _, _ = marching_cubes(D, 0., spacing=(CELL,) * 3); v = v + lo; m = v[t].mean(1); q, j = tree.query(m); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); f /= np.linalg.norm(f, axis=1, keepdims=True) + 1e-12
    G = gaussian_filter(D, .7); I = lambda x: ((x - lo) / CELL).T; nn = lambda x: (lambda g: -g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9))(np.c_[[map_coordinates(np.gradient(G, CELL, axis=k), I(x), order=1, mode='nearest') for k in range(3)]].T)
    if (f * nn(m)).sum() < 0: t = t[:, ::-1]; f = -f
    e = m - V[j]; o = (e * N[j]).sum(1); t = t[~((o < 0) & (o > -.45) & (np.linalg.norm(e - o[:, None] * N[j], axis=1) < .14) & ((f * N[j]).sum(1) > .3))]      # right under a skin that is there it is not needed; past the skin's edge it is
    use, r = np.unique(t, return_inverse=True); v, t = v[use], r.reshape(-1, 3); a = np.r_[t[:, [0, 1]], t[:, [1, 2]]]; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    lab = connected_components(coo_matrix((np.ones(len(a)), a.T), (len(v),) * 2))[1]; size = np.bincount(lab[t[:, 0]], minlength=lab.max() + 1); t = t[size[lab[t[:, 0]]] > 500]; use, r = np.unique(t, return_inverse=True); v, t = CL.skin_down(v[use], r.reshape(-1, 3), .4); Nv = nn(v)
    # a seam from every open edge to the back behind it, so that no slit is left between the two
    X = np.concatenate(X); b = cKDTree(v); (da, ia), (db, ib) = b.query(X[:, :3]), b.query(X[:, 3:6]); go = np.maximum(da, db) < 2.; X, ia, ib = X[go], ia[go], ib[go]; k = len(v); e = len(X); sv = np.r_[X[:, :3], X[:, 3:6], v[ia], v[ib]]; r = np.arange(e)
    st = np.r_[np.c_[r + e, r, r + 2 * e], np.c_[r + e, r + 2 * e, r + 3 * e]]; sf = np.cross(sv[st[:, 1]] - sv[st[:, 0]], sv[st[:, 2]] - sv[st[:, 0]]); a = np.linalg.norm(sf, axis=1) > 1e-5; sn = np.zeros((4 * e, 3))
    for c in range(3): np.add.at(sn, st[a][:, c], sf[a])
    v = np.r_[v, sv]; Nv = np.r_[Nv, sn / (np.linalg.norm(sn, axis=1, keepdims=True) + 1e-9)]; t = np.r_[t, st[a] + k]; print('seams at', e, 'open edges of', len(go))
    paint = PW.stone_paint(PW.to_picture(v).astype(float), t, 19, 1.3)[0]; paint = paint / paint.mean(0) * [.33, .245, .215]; sky = np.clip(.45 + .5 * Nv[:, 2], .2, 1) * np.clip(.45 + (v[:, 2] - LOW) / 22, .4, 1); C = np.c_[paint, sky]
    at = lambda s: os.path.join(OUT, name + '_00' + s + '.raw'); CL.raw(at(''), v, Nv, C, t); vc, tc = CL.skin_down(v, t, .15); nc = Nv[cKDTree(v).query(vc)[1]]; CL.raw(at('_col'), vc, 0 * vc, np.zeros((len(vc), 3)), tc); CL.raw(at('_shade'), vc - nc * .22, nc, np.zeros((len(vc), 3)), tc); print(name + '_00', len(t), 'triangles, solid', len(tc), 'box', v.min(0).round(1), v.max(0).round(1))

if __name__ == '__main__': main()

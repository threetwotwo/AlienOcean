"""One more of the picture's walls (picture_walls.WALLS) set into the Canyons as they stand, without growing the whole place anew: its pieces as raw files, and the corals of a wall
that already has them, moved over and set down on the new stone. The full build (canyons_level.py) grows it too, from the same list.
  python3 tools/blockout/one_wall.py NAME <raw folder of the level's pieces> <out folder> <the wall its corals come from> [picture metres to move them: x y] [level pieces that will not stand there, by commas]
writes pic<NAME>_NN.raw, _col.raw, _shade.raw and <NAME>_life.json (rows for the level's "forest" "life", NAME last in each: another level can ask for that wall's alone).Then, once coral_trees_bake.gd has made them .res:  one_wall.py install NAME <out folder>   names the piece in the Canyons' record,
then  one_wall.py settle NAME <raw folder> <out folder>   lets caps that the beds' wear cut loose come down onto the mass, with their corals (bake again after it),
and  one_wall.py loose PIECE <raw folder> <out folder>   puts a wall's loose slivers (under 15 m2) into a piece of their own, PIECEb, so that another level can leave them out., hands over its corals, and takes out those of before that now lie inside it."""
import json, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import canyons_level as CL, first_cave_light as FC, ledge_rock as LR, picture_walls as PW

def settled(v, t, crumb=300):      # -> (m each point goes down, faces that stay): the beds' wear can cut a wall's cap loose, and it hung in the water; it comes down until it lies on the mass under it. Crumbs go
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _, w = np.unique(np.round(v, 3), axis=0, return_inverse=True); w = w.ravel()[t]; a = np.r_[w[:, :2], w[:, 1:]]; l = connected_components(coo_matrix((np.ones(len(a)), a.T), (w.max() + 1,) * 2))[1][w[:, 0]]; c = np.bincount(l); m = v[t].mean(1); q = np.floor(m[:, :2] / .2).astype(int) - np.floor(m[:, :2].min(0) / .2).astype(int); dz = np.zeros(len(v)); stay = c[l] >= crumb
    body = l == c.argmax(); size = q.max(0) + 1
    for i in np.flatnonzero((c >= crumb) & (np.arange(len(c)) != c.argmax())):
        s = l == i; low = np.full(size, np.inf); np.minimum.at(low, tuple(q[s].T), m[s, 2]); b = body & (m[:, 2] < low[tuple(q.T)] + .3); top = np.full(size, -np.inf); np.maximum.at(top, tuple(q[b].T), m[b, 2]); g = (low - top)[np.isfinite(low) & np.isfinite(top)]
        if len(g) > 20 and np.percentile(g, 25) > 0: dz[np.unique(t[s])] = np.percentile(g, 25) + .12
    return dz, stay

def settle(name, RAW, OUT):      # the same for a wall that stands already, with the corals on it
    os.makedirs(OUT, exist_ok=True); n = 'pic%s_00' % name; v, N, K, t = FC.read(os.path.join(RAW, n + '.raw')); dz, stay = settled(v, t); tree = cKDTree(v); print(n, 'caps go down', np.unique(dz).round(2), 'm; faces of crumbs gone', int((~stay).sum()))
    for s in ('', '_col', '_shade'):
        a, b, c, d = FC.read(os.path.join(RAW, n + s + '.raw')); j = tree.query(a)[1]; a[:, 2] -= dz[j]; loose = np.ones(len(v), bool); loose[t[stay]] = False; d = d[~loose[j][d].any(1)]; use, r = np.unique(d, return_inverse=True); CL.raw(os.path.join(OUT, n + s + '.raw'), a[use], b[use], c[use], r.reshape(-1, 3))
    p = os.path.join(CL.HERE, 'sandboxes/canyons/profile.json'); r = json.load(open(p)); k = 0
    for q in r['forest']['life']:
        if len(q) > 7 and q[7] == name: e = float(dz[tree.query(q[1])[1]]); q[1][2] = round(q[1][2] - e, 2); k += e > 0
    json.dump(r, open(p, 'w'), separators=(',', ':')); print(k, 'corals went down with them')

def loose(p, RAW, OUT, most=15.):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    os.makedirs(OUT, exist_ok=True); v, N, K, t = FC.read(os.path.join(RAW, p + '.raw')); _, w = np.unique(np.round(v, 3), axis=0, return_inverse=True); w = w.ravel()[t]; a = np.r_[w[:, :2], w[:, 1:]]; l = connected_components(coo_matrix((np.ones(len(a)), a.T), (w.max() + 1,) * 2))[1][w[:, 0]]
    area = np.bincount(l, np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1) / 2); off = area[l] < most; tree = cKDTree(v[t].mean(1))
    for s in ('', '_col', '_shade'):
        a, b, c, d = FC.read(os.path.join(RAW, p + s + '.raw')); o = off[tree.query(a[d].mean(1))[1]]
        for e, k in (('', ~o), ('b', o)): use, r = np.unique(d[k], return_inverse=True); CL.raw(os.path.join(OUT, p + e + s + '.raw'), a[use], b[use], c[use], r.reshape(-1, 3))
    f = os.path.join(CL.HERE, 'sandboxes/canyons/profile.json'); r = json.load(open(f)); r['ledges']['parts'] += [p + 'b'] * (p + 'b' not in r['ledges']['parts']); json.dump(r, open(f, 'w'), separators=(',', ':')); print(p, int((~off).sum()), 'faces stay,', p + 'b', int(off.sum()))

def main():
    name, RAW, OUT, FROM = sys.argv[1:5]; move = np.array(sys.argv[5:7] or [0, 0], float); gone = (sys.argv[7:8] or [''])[0].split(','); os.makedirs(OUT, exist_ok=True); L = json.load(open(os.path.join(CL.HERE, 'sandboxes/canyons/profile.json'))); g = L['ground']; import base64
    G = np.frombuffer(base64.b64decode(open(os.path.join(CL.HERE, 'sandboxes/canyons/ground.b64')).read()), '<i2').reshape(g['ny'], g['nx']) / 100.; ground = lambda x, y: map_coordinates(G, [np.asarray(y) - g['y0'], np.asarray(x) - g['x0']], order=1, mode='nearest')
    F, o, cell = PW.grown(name); v, t, _, _ = marching_cubes(F, 0., spacing=tuple(cell)); v = v + o; t = t[:, ::-1]; m = v[t].mean(1); t = t[m[:, 2] > np.minimum(ground(m[:, 0], m[:, 1]) - .8, o[2] + 1.)]; use, r = np.unique(t, return_inverse=True); v, t = v[use], r.reshape(-1, 3)      # (its foot is cut by its own depth, not by the Canyons' ground: past the walls that rises to close the place, and took half a tower's skin where the calm garden's sand lies deep)
    full = cKDTree(v), PW.paint(name, v, t); v, t = CL.skin_down(v, t, PW.WALLS[name][7]); I = ((v - o) / cell).T; S = gaussian_filter(F, .5); N = -np.c_[[map_coordinates(np.gradient(S, cell[k], axis=k), I, order=1, mode='nearest') for k in range(3)]].T; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * N[t].mean(1)).sum() > 0 else t[:, ::-1]
    # what stands between a stone and the sky: every other piece's skin, half a metre a cell
    go, gc = np.array([o[0] - 40, o[1] - 40, -28.]), .5; box = np.zeros((int((80 + F.shape[0] * cell[0]) / gc), int((80 + F.shape[1] * cell[1]) / gc), 56), bool); pts = [v]
    for p in [p for p in L['ledges']['parts'] if p not in gone]: a, _, _, b = FC.read(os.path.join(RAW, p + '.raw')); q = a[b]; pts += [q.mean(1), a]
    q = np.floor((np.concatenate(pts) - go) / gc).astype(int); q = q[((q >= 0) & (q < box.shape)).all(1)]; box[tuple(q.T)] = True; sky = LR.sky_seen(v, N, box, go, gc)
    dust = (lambda x: x * x * (3 - 2 * x))(np.clip(1 - (v[:, 2] - ground(v[:, 0], v[:, 1]) + .22 * LR.noise3(*v.T, 1.4, 21)) / .7, 0, 1))[:, None] * .8; K = np.c_[full[1][full[0].query(v, k=4)[1]].mean(1) * (1 - dust) + np.array([.55, .49, .41]) * dust, sky]
    vc, tc = CL.skin_down(v, t, .1); nc = N[cKDTree(v).query(vc)[1]]; n = 'pic%s_00' % name; at = lambda s: os.path.join(OUT, n + s + '.raw'); CL.raw(at(''), v, N, K, t); CL.raw(at('_col'), vc, 0 * vc, 0 * vc, tc); CL.raw(at('_shade'), vc - nc * .22, nc, 0 * vc, tc)
    # corals: where the other wall has them, on this one's nearest stone that faces the same way
    old = np.concatenate([FC.read(os.path.join(RAW, p + '.raw'))[0] for p in L['ledges']['parts'] if p.startswith('pic' + FROM)]); have = cKDTree(old); tree = cKDTree(np.c_[v, N * 1.2]); rows = []
    for q in L['forest']['life']:
        if have.query(q[1])[0] > .35: continue
        p = PW.to_level(PW.to_picture(np.array([q[1]], float)) + [[*move, 0]])[0]; d, i = tree.query(np.r_[p, np.array(q[2]) * 1.2])
        if d > 1.6 or v[i, 2] < ground([v[i, 0]], [v[i, 1]])[0] + .1 or v[i, 2] > -2.4: continue
        rows.append([q[0], np.round(v[i] - .03 * N[i], 2).tolist(), np.round(N[i], 2).tolist(), *q[3:5], round(float(.45 + .55 * sky[i]), 2), *(q[6:7] or [None]), name])
    json.dump(rows, open(os.path.join(OUT, name + '_life.json'), 'w'), separators=(',', ':')); print(n, len(t), 'triangles, solid', len(tc), '; corals', len(rows), '; sky %.2f to %.2f' % tuple(np.percentile(sky, [5, 95])), '; box', v.min(0).round(1), v.max(0).round(1))

def install(name, OUT):
    p = os.path.join(CL.HERE, 'sandboxes/canyons/profile.json'); r = json.load(open(p)); n = 'pic%s_00' % name; F, o, cell = PW.grown(name); life = r['forest']['life']; at = np.array([q[1] for q in life]); inside = map_coordinates(F, ((at - o) / cell).T, order=1, cval=-9, mode='constant') > .12
    mine = np.array([len(q) > 7 and q[7] == name for q in life]); r['forest']['life'] = [q for q, a in zip(life, inside | mine) if not a] + json.load(open(os.path.join(OUT, name + '_life.json'))); r['ledges']['parts'] += [n] * (n not in r['ledges']['parts'])
    json.dump(r, open(p, 'w'), separators=(',', ':')); print(n, 'in;', int((inside & ~mine).sum()), 'old corals lay inside it; now', len(r['forest']['life']))

if __name__ == '__main__': settle(*sys.argv[2:5]) if sys.argv[1] == 'settle' else loose(*sys.argv[2:5]) if sys.argv[1] == 'loose' else install(*sys.argv[2:4]) if sys.argv[1] == 'install' else main()

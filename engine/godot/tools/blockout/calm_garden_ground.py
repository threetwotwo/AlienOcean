#!/usr/bin/env python3
"""The ground of the calm garden as a place to swim in (thread "Make the calm garden playable", 24 Dec 2026).

The key picture stands on a mound of sand (tools/floor/garden_sand.py --ledge) that falls 15 m on every side and ends in nothing. In the world it lies in
the bowl the map keeps for it (plans/open_world_map, world_v313.npz), with a way in from the south-west and a way out to the Canyons. This joins the two:
the picture's own sand, corner for corner, as far as the picture's camera sees it, then its slope runs out onto the map's ground.

Frame: the key picture's (x right, y away, z up), metres, z = 0 at the SEA'S SURFACE (the picture's own z less 9)."""
import numpy as np, trimesh
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import Delaunay, cKDTree

DEPTH = 9.0                                   # m: the picture's sand below the surface
PLACE = (238.0, -30.0, 61.0)                  # where the picture's camera foot lies on the map (m east, m north) and the compass way it looks (thread UeSC, 24 Dec)
ZERO = (460, 640)                             # the map's row and column of its middle
# the ways, on the map: east, north, how deep she swims, half of the free width (UeSC's path.json, 24 Dec)
WAY_IN = [[176.8, -27.0, -9.4, 3], [191.5, -27.3, -7.9, 5], [207.3, -35.5, -10.2, 4], [224.1, -34.2, -8.5, 2.5], [238, -30, -7.6, 1.3], [240.9, -28.9, -7.5, 1.3], [257.7, -22.9, -7.4, 2.5]]
WAY_OUT = [[270.2, -35.3, -5, 4], [280.2, -50.2, -9, 5], [292.1, -63.8, -9.4, 6], [305.3, -75.9, -10.2, 7], [319.9, -86.2, -11.7, 7], [336.5, -92, -13.5, 6], [350.1, -96, -14.4, 5]]
MIDDLE = np.array([0.0, 8.0])                 # of the reef
NEAR = 17.0                                   # m from it: the picture's own corners are kept to here
OLD, CLEAR = 22.0, 44.0                       # m: the map's own two reef hills stand inside OLD (the picture's stones took their place); from CLEAR on its ground is untouched
START = (-30.0, -47.0, 24.0)                  # x, y, radius (m): round her start the picture's sand goes on past its 60 m, under the two reefs she meets first
REPOSE = 0.60                                 # the steepest loose sand (31 degrees)
STRIP, UNDER = 0.10, 0.012                    # m: the strip under the seam of near and far ground reaches this far to both sides, this much lower
OVER = 1.6                                    # m of free water under the line she swims

_a = np.radians(PLACE[2]); RIGHT, AWAY = np.array([np.cos(_a), -np.sin(_a)]), np.array([np.sin(_a), np.cos(_a)])
def from_map(p): p = np.atleast_2d(np.asarray(p, float)); d = p[:, :2] - PLACE[:2]; return np.c_[d @ RIGHT, d @ AWAY, p[:, 2:]]
def to_map(q): q = np.atleast_2d(np.asarray(q, float)); return np.array(PLACE[:2]) + q[:, :1] * RIGHT + q[:, 1:2] * AWAY


def along(way, step=0.5):
    """points every `step` metres of a way, its depth and width between them"""
    w = np.asarray(way, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w[:, :3], axis=0), axis=1))]; t = np.arange(0, s[-1] + step, step)
    return np.c_[[np.interp(t, s, w[:, k]) for k in range(w.shape[1])]].T


def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


class Ground:
    def __init__(self, sand, world, lo=(-95, -100), hi=(155, 115), cell=0.5, canyons=None):
        m = trimesh.load(sand, force='mesh', process=False); self.mesh = m; v = np.asarray(m.vertices)
        self.V = np.c_[v[:, 0], -v[:, 2], v[:, 1] - DEPTH]; self.F = np.asarray(m.faces)
        self.x, self.y = np.arange(lo[0], hi[0] + cell, cell), np.arange(lo[1], hi[1] + cell, cell); X, Y = np.meshgrid(self.x, self.y); self.cell = cell
        Q = np.c_[X.ravel(), Y.ravel()]; M = np.nan_to_num(LinearNDInterpolator(self.V[:, :2], self.V[:, 2])(Q), nan=-DEPTH - 15).reshape(X.shape)
        r = np.hypot(X - MIDDLE[0], Y - MIDDLE[1]); M = np.where((r > 60) & (np.hypot(X - START[0], Y - START[1]) > START[2]), -DEPTH - 15, M)      # its far rim climbs again, to hide its end: here the map goes on, but not under her start, where a pit would open
        Z = np.load(world)['Z'].astype(float); p = to_map(Q); W = map_coordinates(Z, [p[:, 1] + ZERO[0], p[:, 0] + ZERO[1]], order=1).reshape(X.shape)
        W = np.minimum(W, -1.2); self.ways = [from_map(along(w)) for w in (WAY_IN, WAY_OUT)]; P = np.concatenate(self.ways); d, i = cKDTree(P[:, :2]).query(Q)
        d, i = d.reshape(X.shape), i.reshape(X.shape); free = P[i, 2] - OVER + np.maximum(d - P[i, 3], 0) * REPOSE; W = np.minimum(W, free)      # the way lies open
        W = self._slide(W); W = gaussian_filter(W, 1.2 / cell)
        w = gaussian_filter(np.random.default_rng(5).normal(size=r.shape), 9 / cell); w = r + 5 * w / w.std()      # no ring drawn with a compass round the mound
        W = W - 9 * (1 - smooth(OLD, CLEAR, w)); k = 1.6; h = np.clip(.5 + .5 * (M - W) / k, 0, 1); Z = np.where(r < NEAR, M, W * (1 - h) + M * h + k * h * (1 - h)); self.Z = np.where(r < NEAR, M, self._slide(Z))
        if canyons: self.Z = meet(X, Y, self.Z, canyons, self._slide)
        self.world = W; self.r = r; self.d = d; self.middle, self.near = MIDDLE, NEAR
        n = np.asarray(m.vertex_normals); self.N = np.c_[n[:, 0], -n[:, 2], n[:, 1]]; self.C = np.asarray(m.visual.vertex_colors)

    def take(self, V, F, N, C, middle, near):
        """other sand in the picture's place, drawn as far as `near` m from `middle` (tools/floor/garden_ground.py)"""
        self.V, self.F, self.N, self.C, self.middle, self.near = V, F, N, C, np.asarray(middle, float), near; X, Y = np.meshgrid(self.x, self.y); self.r = np.hypot(X - middle[0], Y - middle[1])

    def _slide(self, Z):
        """sand steeper than it can lie slides down: no place stands higher over its neighbours than REPOSE allows (lowers only)"""
        for _ in range(400):
            n = Z
            for ax in (0, 1):
                for s in (1, -1): q = np.roll(Z, s, ax) + REPOSE * self.cell; e = [slice(None)] * 2; e[ax] = 0 if s > 0 else -1; q[tuple(e)] = 1e9; n = np.minimum(n, q)
            if np.abs(n - Z).max() < 1e-3: break
            Z = n
        return Z

    def at(self, Q):
        Q = np.atleast_2d(Q); return map_coordinates(self.Z, [(Q[:, 1] - self.y[0]) / self.cell, (Q[:, 0] - self.x[0]) / self.cell], order=1, mode='nearest')

    def meshes(self):
        """-> near (the picture's own sand, its colours) and far, each (points, triangles, normals, colours): they share the corners of the seam"""
        rv = np.hypot(*(self.V[:, :2] - self.middle).T); keep = (rv[self.F] < self.near).all(1); F = self.F[keep]; used = np.unique(F); back = np.full(len(rv), -1); back[used] = np.arange(len(used)); nV, nF = self.V[used], back[F]
        E = np.sort(np.concatenate([nF[:, [0, 1]], nF[:, [1, 2]], nF[:, [2, 0]]]), 1); u, c = np.unique(E, axis=0, return_counts=True); rim = nV[np.unique(u[c == 1])]
        # the far ground: close cells by the seam and along the ways, wide ones where nobody goes
        X, Y = np.meshgrid(self.x, self.y); r, d = self.r, self.d; want = np.clip(np.minimum(.45 + .05 * np.maximum(r - self.near, 0), .9 + .08 * np.maximum(d - 5, 0)), .5, 4.0)
        edge = lambda I, J: (np.isin(I, (0, X.shape[0] - 1)) & (J % 8 == 0)) | (np.isin(J, (0, X.shape[1] - 1)) & (I % 8 == 0))
        lvl = np.clip(np.floor(np.log2(want / self.cell + 1e-6)), 0, 3).astype(int); step = 2 ** lvl; I, J = np.indices(X.shape); pick = (I % step == 0) & (J % step == 0) | edge(I, J)
        near = cKDTree(rim[:, :2]).query(np.c_[X[pick], Y[pick]])[0]; inside = np.hypot(X[pick] - self.middle[0], Y[pick] - self.middle[1]) < self.near - .3
        q = np.c_[X[pick], Y[pick], self.Z[pick]][~inside & (near > .3)]; P = np.concatenate([rim, q]); T = Delaunay(P[:, :2]).simplices
        edge_, all_rim = nV[u[c == 1]][:, :, :2], np.flatnonzero((T < len(rim)).all(1)); m = P[T[all_rim]].mean(1)[:, :2]; a, b = edge_[:, 0], edge_[:, 1]      # what spans the hole lies under the near ground; what fills a notch of its saw-toothed rim has to stay
        cross = lambda q: ((a[:, 1] > q[1]) != (b[:, 1] > q[1])) & (q[0] < (b[:, 0] - a[:, 0]) * (q[1] - a[:, 1]) / np.where(a[:, 1] == b[:, 1], 1, b[:, 1] - a[:, 1]) + a[:, 0]); c = P[T[all_rim]][:, :, :2]
        look = np.concatenate([m[:, None], .47 * c + .47 * np.roll(c, 1, 1) + .06 * m[:, None]], 1); T = np.delete(T, all_rim[[all(cross(q).sum() % 2 == 1 for q in p) for p in look]], 0)      # (the middle and just inside each side: one that is only partly covered stays)
        e1, e2 = P[T[:, 1], :2] - P[T[:, 0], :2], P[T[:, 2], :2] - P[T[:, 0], :2]; A = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; T = T[np.abs(A) > 1e-9]; A = A[np.abs(A) > 1e-9]; T[A < 0] = T[A < 0][:, ::-1]
        g = np.gradient(self.Z, self.cell); s = [map_coordinates(k, [(P[:, 1] - self.y[0]) / self.cell, (P[:, 0] - self.x[0]) / self.cell], order=1) for k in g]; n = np.c_[-s[1], -s[0], np.ones(len(P))]; n /= np.linalg.norm(n, axis=1)[:, None]
        N = self.N[used]; t = cKDTree(nV[:, :2]).query(rim[:, :2])[1]; n[:len(rim)] = N[t]
        C = self.C[used]
        # Two pieces that only share an edge let single pixels of dark through between them (their far forms are thinned apart from each other): a strip of the same sand lies just under the whole seam
        k = np.sort(nF[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1); _, w, c = np.unique(k, axis=0, return_index=True, return_counts=True); w = w[c == 1]; i, j = k[w].T; mid = nV[nF[w // 3]].mean(1)[:, :2]
        d = nV[j, :2] - nV[i, :2]; d /= np.linalg.norm(d, axis=1)[:, None]; o = np.c_[-d[:, 1], d[:, 0]]; o *= np.sign(((nV[i, :2] - mid) * o).sum(1))[:, None]; S, sn = [], []
        for v, along_, out in ((i, -1, -1), (j, 1, -1), (j, 1, 1), (i, -1, 1)):
            q = STRIP * (along_ * .5 * d + out * o); S.append(np.c_[nV[v, :2] + q, nV[v, 2] - (N[v, :2] * q).sum(1) / N[v, 2] - UNDER]); sn.append(N[v])
        k, z = len(P), len(w); r = np.arange(z); B = np.concatenate([np.c_[k + r, k + z + r, k + 2 * z + r], np.c_[k + r, k + 2 * z + r, k + 3 * z + r]]); P, n, T = np.concatenate([P] + S), np.concatenate([n] + sn), np.concatenate([T, B])
        e1, e2 = P[B[:, 1], :2] - P[B[:, 0], :2], P[B[:, 2], :2] - P[B[:, 0], :2]; f = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0] < 0; T[-len(B):][f] = B[f][:, ::-1]
        return (nV, nF, N, C), (P, T, n, np.tile(np.r_[C[:, :3].mean(0).round(), 255].astype('uint8'), (len(P), 1)))


def write(path, part):
    P, F, n, C = part; m = trimesh.Trimesh(np.c_[P[:, 0], P[:, 2], -P[:, 1]], F, vertex_normals=np.c_[n[:, 0], n[:, 2], -n[:, 1]], process=False); m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=C); m.export(path)


# ---- where the garden ends and the Canyons begin (map thread, 27 Dec 2026) ----
CANYONS = (240.0, -112.0)                     # the Canyons level's zero on the map (m east, m north); its x is east, its y north
MEET, THEIRS = 104.0, 114.0                   # m along the way out's last leg: from MEET on the ground turns into the Canyons' own sand, from THEIRS on it is that sand
LEG = np.array([0.77, 0.64])                  # that leg's direction


def sand_of(record):
    """a level's ground (the "ground" of its profile.json) -> its heights (nan where it has none), x0, y0"""
    import base64, json, os
    g = json.load(open(record))['ground']; h = np.frombuffer(base64.b64decode(open(os.path.join(os.path.dirname(record), g['file'])).read()), '<i2').reshape(g['ny'], g['nx']).astype(float) / 100
    assert g['cell'] == 1.0; h[h < -99] = np.nan; return h, g['x0'], g['y0']


def meet(X, Y, Z, canyons, slide=None):
    """The garden's ground runs into the Canyons' own: one sand under both levels, so the Canyons' walls stand in it here as they do there. The map's ground knows
    only a soft valley at that place; the walls and their flat floor came later. X, Y, Z: a grid of the garden's frame; slide: Ground._slide of that grid's step."""
    h, x0, y0 = sand_of(canyons); p = to_map(np.c_[X.ravel(), Y.ravel()]) - CANYONS; C = map_coordinates(np.nan_to_num(h, nan=1e6), [p[:, 1] - y0, p[:, 0] - x0], order=1, cval=1e6).reshape(X.shape)
    w = smooth(MEET, THEIRS, X * LEG[0] + Y * LEG[1]); w[C > 0] = 0; n = Z * (1 - w) + np.where(C > 0, 0, C) * w; return np.where(w > 0, slide(n) if slide else n, Z)


def main():
    """python3 tools/blockout/calm_garden_ground.py: lays meet() into the ground as it stands (sandboxes/calm_garden/ground.b64 and ground_far.glb) without making the garden anew. Once only: it starts from the ground as it was before (git show <commit>:.../ground.b64)"""
    import base64, json, os, struct, types
    G = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')); rec = os.path.join(G, 'sandboxes/calm_garden/profile.json'); Z, x0, y0 = sand_of(rec); X, Y = np.meshgrid(np.arange(Z.shape[1]) + x0, np.arange(Z.shape[0]) + y0)
    N = meet(X, Y, Z, os.path.join(G, 'sandboxes/canyons/profile.json'), lambda z: Ground._slide(types.SimpleNamespace(cell=1.0), z)); D = N - Z; print('ground: %d m2 moved, %.1f to %.1f m' % ((np.abs(D) > .02).sum(), D.min(), D.max()))
    # the drawn ground: only its corners' places and normals, straight in the file (trimesh would work out all normals anew, and the seam to the near ground needs its own)
    f = os.path.join(G, 'assets/world/calm_garden/ground_far.glb'); b = bytearray(open(f, 'rb').read()); k = struct.unpack_from('<I', b, 12)[0]; j = json.loads(b[20:20 + k]); has = j['meshes'][0]['primitives'][0]['attributes']
    def corners(what): a = j['accessors'][has[what]]; return np.frombuffer(b, '<f4', a['count'] * 3, 28 + k + j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3)
    v, n = corners('POSITION'), corners('NORMAL'); at = lambda A: map_coordinates(A, [-v[:, 2] - y0, v[:, 0] - x0], order=1, mode='nearest')
    w = v[:, 0] * LEG[0] - v[:, 2] * LEG[1] > MEET; d = np.where(w, at(N) - v[:, 1], 0); moved = np.abs(d) > .005; gy, gx = np.gradient(N); q = np.c_[-at(gx), np.ones(len(v)), at(gy)]; q /= np.linalg.norm(q, axis=1)[:, None]; v[:, 1] += d; n[moved] = q[moved]
    a = j['accessors'][has['POSITION']]; a['min'], a['max'] = v.min(0).tolist(), v.max(0).tolist(); t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4); rest = bytes(b[20 + k:])
    open(f, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(t) + len(rest), len(t), 0x4E4F534A) + t + rest)
    open(os.path.join(G, 'sandboxes/calm_garden/ground.b64'), 'w').write(base64.b64encode(np.round(N * 100).astype('<i2').tobytes()).decode()); print('%d of %d corners of the drawn ground moved' % (moved.sum(), len(v)))


if __name__ == '__main__': main()

"""Far and near levels of corals that are made of many small bodies: the balls and stems of a soft coral tree, the arms of a cup coral's polyps, the polyps on a leather coral.
Folding such a coral's triangles together (Blender's decimate) breaks every ball into a crumb, and it can never fall under two triangles a ball. So each level is BUILT from what the coral
is made of: every body is measured once (a ball: middle and size; a limb: the line of its middle and its width along it) and drawn again with as many faces as the level can pay for,
its light still that of the true round form. Farther off, neighbouring balls melt into one larger ball that covers the same picture. How deep a spot lies between the others darkens its paint.
Used by picture_corals.py (thinned). Test: python3 coral_parts.py. Needs numpy, scipy."""
import numpy as np
from scipy.cluster.vq import kmeans2
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
MANY = 300          # bodies: a coral with fewer is one skin, not a heap of parts
SMALL = 400         # triangles: a body with more is a skin of its own (the leather coral's cushion)
unit = lambda a: a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-12)

def parts(V, T):      # -> corners once, triangles, which body each corner belongs to
    _, one, inv = np.unique(np.round(V, 5), axis=0, return_index=True, return_inverse=True); t = inv.ravel()[T]; n = len(one)
    k, l = connected_components(coo_matrix((np.ones(2 * len(t)), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (n, n)), False); return one, t, l, k

def made_of_parts(V, T): return parts(V, T)[3] > MANY

def ball(faces):      # a unit ball of 8, 20 or 80 faces
    if faces == 8: v = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1.]]); return v, np.array([[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]])
    g = (1 + 5 ** .5) / 2; v = unit(np.array([[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1.]]))
    t = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    if faces == 20: return v, t
    a, b, c = t.T; m = np.r_[v[a] + v[b], v[b] + v[c], v[c] + v[a]]; w = np.r_[v, unit(m)]; k, n = len(v), len(t); x = k + np.arange(n); y = x + n; z = y + n; t = np.r_[np.c_[a, x, z], np.c_[x, b, y], np.c_[z, y, c], np.c_[x, y, z]]
    _, one, inv = np.unique(np.round(w, 6), axis=0, return_index=True, return_inverse=True); return w[one], inv.ravel()[t]
SWELL = {8: 1.25, 20: 1.10, 80: 1.03}      # a ball of few flat faces covers less of the picture than the round one

def measure(V, K, one, t, l, k):      # every small body as a ball (middle, size, paint) or a limb (stations: middle, width, paint)
    v = V[one]; c = K[one]; many = np.bincount(l[t[:, 0]], minlength=k); balls, limbs = [], []; order = np.argsort(l, kind="stable"); cut = np.searchsorted(l[order], np.arange(k + 1))
    for i in np.where(many <= SMALL)[0]:
        s = order[cut[i]:cut[i + 1]]; q = v[s]; m = q.mean(0); _, w, ax = np.linalg.svd(q - m, full_matrices=False); w = w / len(q) ** .5
        if w[0] < 1.35 * w[2]: balls.append(np.r_[m, np.linalg.norm(q - m, axis=1).mean(), c[s].mean(0)]); continue
        h = (q - m) @ ax[0]; e = np.linspace(h.min(), h.max(), 6); g = []
        for a, b in zip(e[:-1], e[1:]):      # five stations; an empty one takes the line between its neighbours
            on = (h >= a) & (h <= b)
            if on.sum() < 3: g.append(np.r_[m + ax[0] * (a + b) / 2, np.nan, c[s].mean(0)]); continue
            z = q[on].mean(0); d = q[on] - z; d -= np.outer(d @ ax[0], ax[0]); g.append(np.r_[z, np.linalg.norm(d, axis=1).max(), c[s][on].mean(0)])
        g = np.array(g); ok = ~np.isnan(g[:, 3])
        for j in range(7): g[:, j] = np.interp(np.arange(5), np.where(ok)[0], g[ok, j])
        g[0, :3] += ax[0] * (e[0] - e[1]) / 2; g[-1, :3] += ax[0] * (e[1] - e[0]) / 2; limbs.append(g)
    return np.array(balls).reshape(-1, 7), np.array(limbs).reshape(-1, 5, 7), many > SMALL

def draw_balls(B, faces):
    v, t = ball(faces); n = len(v); V = B[:, None, :3] + v[None] * B[:, 3, None, None] * SWELL[faces]; N = np.broadcast_to(v, V.shape); K = np.broadcast_to(B[:, None, 4:], V.shape)
    return V.reshape(-1, 3), N.reshape(-1, 3), K.reshape(-1, 3), (t[None] + np.arange(len(B))[:, None, None] * n).reshape(-1, 3)

def draw_limbs(L, sides, stations, tip=.6):      # tapered, each end closed by a low point: a round tip that faces along the limb, never a flat cut that takes its light from the side
    g = L[:, np.round(np.linspace(0, 4, stations)).astype(int)]; way = unit(g[:, -1, :3] - g[:, 0, :3]); x = unit(np.cross(way, np.where(np.abs(way[:, 2:]) < .8, [[0, 0, 1.]], [[1., 0, 0]]))); y = np.cross(way, x); a = np.arange(sides) / sides * 2 * np.pi; swell = 1 / np.cos(np.pi / sides) ** .5
    d = x[:, None] * np.cos(a)[:, None] + y[:, None] * np.sin(a)[:, None]; V = g[:, :, None, :3] + d[:, None] * g[:, :, 3, None, None] * swell; lean = np.zeros(stations); lean[0], lean[-1] = -tip, tip; N = unit(d[:, None] + way[:, None, None] * lean[:, None, None]); K = np.broadcast_to(g[:, :, None, 4:], V.shape); n = stations * sides + 2; m = len(L)
    V = np.concatenate([V.reshape(m, -1, 3), (g[:, 0, :3] - way * g[:, 0, 3:4] * .3)[:, None], (g[:, -1, :3] + way * g[:, -1, 3:4] * .4)[:, None]], 1); N = np.concatenate([N.reshape(m, -1, 3), -way[:, None], way[:, None]], 1); K = np.concatenate([K.reshape(m, -1, 3), g[:, :1, 4:], g[:, -1:, 4:]], 1)
    i, j = [q.ravel() for q in np.meshgrid(np.arange(stations - 1), np.arange(sides), indexing="ij")]; p, q = i * sides + j, i * sides + (j + 1) % sides; j = np.arange(sides); k = (j + 1) % sides; e = (stations - 1) * sides; t = np.r_[np.c_[p, q, p + sides], np.c_[q, q + sides, p + sides], np.c_[j * 0 + n - 2, k, j], np.c_[j * 0 + n - 1, e + j, e + k]]
    return V.reshape(-1, 3), N.reshape(-1, 3), K.reshape(-1, 3), (t[None] + np.arange(m)[:, None, None] * n).reshape(-1, 3)

def draw_trunk(g, sides, rings, seed):      # a soft coral's trunk (up is +y, it stands at y = 0): folds that run up it, a foot that spreads over the stone and closes in it. The picture's is a plain pipe cut off flat; at 2.4 times its size the cut hung out of the ledge (judges, 25 Dec)
    g = g if g[0, 1] < g[-1, 1] else g[::-1]; r = np.random.default_rng(seed); y0, y1 = g[0, 1], g[-1, 1]; w = np.array([-.045, -.022, -.004, .012, .035, .07, .12])[:max(rings - 2, 3)]; y = np.r_[w, np.linspace(max(w[-1], .06), y1, rings - len(w) + 1)[1:]]; at = np.array([np.interp(y, g[:, 1], g[:, i]) for i in range(7)]).T; at[:, 1] = y
    wide = at[:, 3] * np.interp(y, [-.045, -.022, -.004, .012, .035, .07, .12], [.35, .98, 1.2, 1.16, 1.02, .93, .9]); a = np.arange(sides) / sides * 2 * np.pi; A, Y = np.meshgrid(a, y); f, q = r.uniform(0, 2 * np.pi, 2); k = 5 if sides < 16 else 7
    fold = .6 * np.cos(k * A + f + 4 * Y / .2) + .4 * np.cos((k + 4) * A + q - 3 * Y / .2) * (sides > 16); deep = np.interp(y, [-.01, .02, .12], [.17, .12, .06])[:, None]; R = wide[:, None] * (1 + deep * fold); V = np.dstack([at[:, :1] + R * np.cos(A), Y, at[:, 2:3] + R * np.sin(A)])
    da = np.roll(V, -1, 1) - np.roll(V, 1, 1); N = unit(np.cross(np.gradient(V, axis=0), da)); out = V - np.dstack([np.broadcast_to(at[:, :1], A.shape), Y, np.broadcast_to(at[:, 2:3], A.shape)]); N = np.where((N * out).sum(2, keepdims=True) < 0, -N, N)
    K = at[:, None, 4:] * (np.interp(y, [-.01, .03, .1], [.40, .66, 1])[:, None] * (1 + .42 * np.minimum(fold, .15)))[..., None]; n = len(y); i, j = [m.ravel() for m in np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij")]; p, o = i * sides + j, i * sides + (j + 1) % sides
    return V.reshape(-1, 3), N.reshape(-1, 3), K.reshape(-1, 3), np.r_[np.c_[p, p + sides, o], np.c_[o, p + sides, o + sides]]

def melt(B, to, seed=3):      # neighbouring balls as one: it covers what they covered
    if len(B) <= to: return B
    m, l = kmeans2(B[:, :3], to, minit="++", seed=seed); o = []
    for i in range(to):
        q = B[l == i]
        if len(q): c = np.average(q[:, :3], axis=0, weights=q[:, 3] ** 2); o.append(np.r_[c, min((.72 * (q[:, 3] ** 2).sum()) ** .5, np.linalg.norm(q[:, :3] - c, axis=1).max() + q[:, 3].mean()), np.average(q[:, 4:], axis=0, weights=q[:, 3] ** 2)])
    return np.array(o)

def openness(V, N, B, near=16):      # how much of the sky before a spot its neighbouring balls leave open
    if len(B) < 2: return np.ones(len(V))
    d, i = cKDTree(B[:, :3]).query(V, k=min(near, len(B))); q = B[i]; w = unit(q[..., :3] - V[:, None]); r = np.clip(q[..., 3] / np.maximum(d, 1e-9), 0, 1); own = d < q[..., 3] * 1.3; return np.clip(1 - (r ** 2 * np.clip((w * N[:, None]).sum(-1), 0, 1) * ~own).sum(1) * .55, 0, 1)

def hidden(V, T, B):      # faces that lie wholly inside other balls
    if len(B) < 2: return np.zeros(len(T), bool)
    c = V[T].mean(1); d, i = cKDTree(B[:, :3]).query(np.r_[V, c], k=6); inside = (d < B[i, 3] * .93).any(1); n = len(V); return inside[:n][T].all(1) & inside[n:]

# a level: faces of a ball, balls it may keep, (sides, stations) of a limb, share of the limbs, triangles of the skin beneath
SOFT = ((80, 0, (8, 5), 1.0, 4000), (20, 0, (9, 3), 1.0, 1200), (20, 120, (6, 2), 1.0, 500), (20, 42, (4, 2), .4, 200), (20, 18, (4, 2), .25, 80))
FINE = ((8, 0, (3, 2), 1.0, 5000), (8, 700, (3, 2), .36, 2000), (8, 260, (3, 2), .11, 700), (8, 90, (3, 2), .035, 260), (8, 34, (3, 2), .01, 100))      # thousands of polyps: thinner from the start
ARMS = (None, None, (8, 190, (3, 2), .45, 500), (8, 60, (3, 2), .16, 200), (8, 26, (3, 2), .06, 80))      # some hundred arms, seen one by one (an anemone, a cup coral): near by, folding still leaves each about 50 or 14 triangles and keeps the paint of its tip, so those two levels stay folded (None)
TRUNK = ((28, 11), (22, 9), (14, 8), (8, 6), (6, 5))      # sides and rings of a soft coral's one trunk, near to far
STEM = .18          # how much of its heads' colour a pale stem carries (bare white ones read as unpainted pegs; over .2 the tint of the gold ones takes hold of the stem too: lime green)
DEEP = .46          # how dark the deepest spot's paint is, x the open one's

def levels(V, N, K, T, skin_down):      # -> [(corners, normals, paint, triangles)], near to far
    one, t, l, k = parts(V, T); B, L, skin = measure(V, K, one, t, l, k); out = []; r = np.random.default_rng(5); rank = r.permutation(len(L)); fat = np.argsort(np.argsort(-L[:, :, 3].mean(1) * np.linalg.norm(L[:, -1, :3] - L[:, 0, :3], axis=1))) if len(L) else rank
    thick = L[:, :, 3].mean(1) > 3 * np.median(L[:, :, 3].mean(1)) if len(L) else np.zeros(0, bool); far = SOFT if len(B) < 1500 and len(L) < 300 else FINE if k > 1500 else ARMS; on = skin[l[t[:, 0]]]; tree = cKDTree(V)
    stems = far is SOFT
    if stems and len(B) and len(L): L[..., 4:] = .74 * ((1 - STEM) * L[..., 4:] + STEM * B[:, 4:].mean(0))
    mass = kmeans2(B[:, :3], 14, minit="++", seed=3)[0] if stems and len(B) > 60 else None      # the round heads the balls gather in
    for level, e in enumerate(far):
        if e is None: out.append(None); continue
        faces, keep, (sides, stations), share, under = e
        b = melt(B, keep) if keep else B; got = [draw_balls(b, faces)] if len(b) else []
        if len(L):
            stay = thick | (rank < share * len(L)) if thick.any() else fat < share * len(L); q = L[stay].copy(); q[~thick[stay], :, 3] *= share ** -.5      # fewer arms, each wider: the same share of the picture stays covered
            big = np.zeros(len(q), bool); trunk = thick[stay] & stems
            if stems: big[np.argsort(np.where(trunk, 0, -L[stay][:, :, 3].mean(1) * np.linalg.norm(L[stay][:, -1, :3] - L[stay][:, 0, :3], axis=1)))[:6]] = True; big &= ~trunk; got += [draw_trunk(L[i], *TRUNK[level], i) for i in np.where(thick)[0]]
            for m, s in ((thick[stay] & ~trunk, (max(sides + 2, 5), min(stations, 3))), (big, (sides + 3, stations + 1)), (~thick[stay] & ~big, (sides, stations))):
                if m.any(): got.append(draw_limbs(q[m], *s, tip=.1 if stems else .6))      # (a stem runs on into the next one: leaning its ends' light made each piece of the trunk a facet of its own)
        v, n, c, f = [np.concatenate(x) for x in zip(*[(a, b_, c_, d + 0) for a, b_, c_, d in got])] if got else [np.zeros((0, 3))] * 3 + [np.zeros((0, 3), int)]
        if got: at = np.cumsum([0] + [len(g[0]) for g in got[:-1]]); f = np.concatenate([g[3] + a for g, a in zip(got, at)])
        c = c * (DEEP + (1 - DEEP) * openness(v, n, b))[:, None] if len(b) else c
        if len(b) and faces > 8: f = f[~hidden(v, f, b)]
        if on.any(): use, s = np.unique(t[on], return_inverse=True); w, g = skin_down(V[one][use], s.reshape(-1, 3), min(1, under / on.sum())); i = tree.query(w, k=3)[1]; f = np.r_[f, g + len(v)]; v, n, c = np.r_[v, w], np.r_[n, unit(N[i].mean(1))], np.r_[c, K[i].mean(1)]
        e = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); back = (e * n[f].mean(1)).sum(1) < 0; f[back] = f[back][:, ::-1]
        if mass is not None: a = n * 0; w = np.arange(len(v)) < len(b) * len(ball(faces)[0]); h = mass[cKDTree(mass).query(v)[1]]; a[w] = unit(v - h)[w] * .55; n = unit(n + a)      # a head takes the light as one round mass, its balls lie on that
        use, f = np.unique(f, return_inverse=True); f = f.reshape(-1, 3); v, n, c = v[use], n[use], c[use]; out.append((v, n, c, f.astype("i4")))
    return out

if __name__ == "__main__":      # a heap of balls on stems must keep its size and its cover at every level, and really grow lighter
    r = np.random.default_rng(1); bv, bt = ball(80); at = unit(r.normal(size=(500, 3))) * .2; V = np.concatenate([a + bv * .013 for a in at]); T = np.concatenate([bt + i * len(bv) for i in range(500)]); N = np.tile(bv, (500, 1)); K = np.full_like(V, .5); assert made_of_parts(V, T)
    def cover(v, t): q = v[t][:, :, :2]; g = np.zeros((90, 90), bool); w = r.dirichlet((1, 1, 1), 40); p = np.einsum("kc,tcd->tkd", w, q).reshape(-1, 2); i = np.clip(((p + .25) / .5 * 90).astype(int), 0, 89); g[i[:, 0], i[:, 1]] = True; return g.mean()
    full = cover(V, T); L = levels(V, N, K, T, None); print("cover", round(full, 3), [round(cover(q[0], q[3]), 3) for q in L], "triangles", len(T), [len(q[3]) for q in L]); assert all(abs(cover(q[0], q[3]) / full - 1) < .14 for q in L[:4]); assert all(len(a[3]) > 1.4 * len(b[3]) for a, b in zip(L, L[1:])); print("GREEN")

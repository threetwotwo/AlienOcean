"""cords.py 0.1.0 (giant tree thread, 27 Dec 2026): one closed skin over thousands of living cords.
A giant is a bundle of cords (coral trees now, kelp later): each cord is a line of points with a radius, folds that run along it, and a fillet with which it grows into its neighbours. The skin is the
zero of one distance field, worked out block by block only where there is skin (numba), so a tree 44 m wide can be cut at 3 to 5 cm on a small machine. The fillet is a share of the THINNER cord:
that is why strands stay strands (tools/reef/kit/coral_tree.py used one fillet of 55 cm on the trunk and melted seven limbs into a smooth cone).
Cord(P, r, k=.35, fold=(n, depth), flat=(w, t), out=None)   P n x 3 metres y up; r n radii; k fillet as a share of the thinner radius; fold = folds round it and how deep they cut (share of r);
flat = width and thickness of its section as shares of r, `out` (n x 3) = the way its thin side looks. ball(c, r, k): a knob.   skin(cords, h) -> V, F, N (gradient of the field), W (which cord), S (m along it)."""
import numpy as np
from numba import njit, prange
from skimage import measure
BIG = 9.0

class Cord:
    __slots__ = ("P", "r", "k", "fold", "flat", "out", "tag", "seed", "kin", "hem")
    def __init__(s, P, r, k=.35, fold=(0, 0.), flat=(1., 1.), out=None, tag=0, seed=0):
        s.P = np.asarray(P, float).reshape(-1, 3); s.r = np.broadcast_to(np.asarray(r, float), (len(s.P),)).copy(); s.k, s.fold, s.flat, s.out, s.tag, s.seed, s.kin = k, fold, flat, out, tag, seed, -1; s.hem = None      # hem: how far (m) its skin runs out over the stone, if not as far as a thin root's
def ball(c, r, k=.3, tag=0): c = np.asarray(c, float); return Cord(np.array([c, c + [0, 1e-3, 0]]), r, k, tag=tag)

def frames(P, out):      # at every point a side and a front across the cord, carried along without spinning (or held to `out`)
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-12; E = np.zeros_like(P)
    if out is not None: E = out - (out * T).sum(1)[:, None] * T; E /= np.linalg.norm(E, axis=1)[:, None] + 1e-12; return T, E
    e = np.cross(T[0], [0.31, 0.17, 0.93]); e /= np.linalg.norm(e) + 1e-12
    for i in range(len(P)): e = e - (e @ T[i]) * T[i]; e /= np.linalg.norm(e) + 1e-12; E[i] = e
    return T, E

def pack(cords):
    A, B, RA, RB, EA, EB, S0, S1, I = [[] for _ in range(9)]; Q = np.zeros((len(cords), 11))
    for i, c in enumerate(cords):
        T, E = frames(c.P, c.out); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c.P, axis=0), axis=1))]
        A.append(c.P[:-1]); B.append(c.P[1:]); RA.append(c.r[:-1]); RB.append(c.r[1:]); EA.append(E[:-1]); EB.append(E[1:]); S0.append(s[:-1]); S1.append(s[1:]); I.append(np.full(len(c.P) - 1, i))
        g = np.random.default_rng(c.seed + 7919 * i); Q[i, :10] = c.k, c.fold[0], c.fold[1], c.flat[0], c.flat[1], g.uniform(0, 6.283), g.uniform(-.5, .5), g.uniform(0, 6.283), g.uniform(.5, 1.1), g.uniform(0, 6.283)
    cat = np.concatenate; return cat(A), cat(B), cat(RA), cat(RB), cat(EA), cat(EB), cat(S0), cat(S1), cat(I).astype(np.int64), Q

@njit(fastmath=True, cache=True)
def _part(x0, x1, y0, y1, z0, z1, lo, h, seg, A, B, RA, RB, EA, EB, S0, S1, I, Q, D, W, S, C):
    for x in range(x0, x1):
        px = lo[0] + x * h
        for y in range(y0, y1):
            py = lo[1] + y * h
            for z in range(z0, z1):
                pz = lo[2] + z * h; o = BIG; ro = BIG; wo = -1; so = 0.; i = 0; m = len(seg); near = BIG
                while i < m:
                    c = I[seg[i]]; q0 = Q[c]; best = BIG; br = 1.; bs = 0.; bf = 0.
                    while i < m and I[seg[i]] == c:      # one cord is one body: its own pieces meet without a fillet
                        g = seg[i]; i += 1
                        vx = B[g, 0] - A[g, 0]; vy = B[g, 1] - A[g, 1]; vz = B[g, 2] - A[g, 2]; wx = px - A[g, 0]; wy = py - A[g, 1]; wz = pz - A[g, 2]
                        t = (wx * vx + wy * vy + wz * vz) / (vx * vx + vy * vy + vz * vz + 1e-12); t = 0. if t < 0. else 1. if t > 1. else t
                        wx -= t * vx; wy -= t * vy; wz -= t * vz; r = RA[g] + (RB[g] - RA[g]) * t; dd = np.sqrt(wx * wx + wy * wy + wz * wz)
                        if q0[3] != 1. or q0[4] != 1.:
                            ex = EA[g, 0] + (EB[g, 0] - EA[g, 0]) * t; ey = EA[g, 1] + (EB[g, 1] - EA[g, 1]) * t; ez = EA[g, 2] + (EB[g, 2] - EA[g, 2]) * t
                            a = wx * ex + wy * ey + wz * ez; b2 = max(dd * dd - a * a, 0.); de = np.sqrt((a / q0[4]) ** 2 + b2 / (q0[3] * q0[3])); d = (de - r) * (dd / (de + 1e-9) if de > 1e-6 else 1.) if de > r * .3 else (de - r) * min(q0[3], q0[4])
                        else: d = dd - r
                        if q0[1] > 0. and d < .6 * r + .2:      # folds along it: round backs, sharp valleys, wandering as they run
                            ex = EA[g, 0]; ey = EA[g, 1]; ez = EA[g, 2]; L = np.sqrt(vx * vx + vy * vy + vz * vz) + 1e-9; fx = (vy * ez - vz * ey) / L; fy = (vz * ex - vx * ez) / L; fz = (vx * ey - vy * ex) / L
                            ph = np.arctan2(wx * fx + wy * fy + wz * fz, wx * ex + wy * ey + wz * ez); s = S0[g] + (S1[g] - S0[g]) * t
                            w1 = q0[5] + q0[6] * s + .7 * np.sin(q0[8] * s + q0[7]); m1 = q0[1]
                            e2 = min((2.2 * h * m1 / (r + 1e-6)) ** 2 * .25, .35); f = min(np.sqrt(np.cos(.5 * (m1 * ph + w1 * 1.0 + .9 * np.sin(2 * ph + q0[9] + .35 * s))) ** 2 + e2), 1.); f2 = min(np.sqrt(np.cos(.5 * ((2 * m1 + 1) * ph - w1 * 1.7 + q0[9] + .8 * np.sin(.9 * s))) ** 2 + 3 * e2), 1.)      # no valley narrower than the skin's own mesh can show: else it comes out as a row of beads
                            am = q0[2] * (.65 + .35 * np.sin(.8 * s + q0[9])); d += r * am * ((1. - f) ** 1.6 + .35 * (1. - f2) ** 1.4)
                        if d < best: best = d; br = r; bs = S0[g] + (S1[g] - S0[g]) * t
                    if best < near: near = best; wo = c; so = bs
                    k = q0[0] * min(br, ro) if ro < BIG else 0.
                    if k > 0. and min(br, ro) > 2.8 * h: k = max(k, 1.7 * h)      # never narrower than the mesh can show: two strands that only just touched left a row of holes, like stitches
                    if k <= 1e-6: 
                        if best < o: o = best; ro = br
                    else:
                        u = .5 + .5 * (o - best) / k; u = 0. if u < 0. else 1. if u > 1. else u; o = o * (1 - u) + best * u - k * u * (1 - u); ro = ro * (1 - u) + br * u
                for j in range(C.shape[0]):      # what the current wore away or the heart that rotted: smooth hollows
                    vx = C[j, 3] - C[j, 0]; vy = C[j, 4] - C[j, 1]; vz = C[j, 5] - C[j, 2]; wx = px - C[j, 0]; wy = py - C[j, 1]; wz = pz - C[j, 2]
                    t = (wx * vx + wy * vy + wz * vz) / (vx * vx + vy * vy + vz * vz + 1e-12); t = 0. if t < 0. else 1. if t > 1. else t; dd = C[j, 6] + (C[j, 7] - C[j, 6]) * t - np.sqrt((wx - t * vx) ** 2 + (wy - t * vy) ** 2 + (wz - t * vz) ** 2); k = C[j, 8]
                    u = .5 + .5 * (dd - o) / k; u = 0. if u < 0. else 1. if u > 1. else u; o = o * (1 - u) + dd * u + k * u * (1 - u)
                D[x, y, z] = o; W[x, y, z] = wo; S[x, y, z] = so

@njit(fastmath=True, cache=True)
def _field(lo, h, n, seg, A, B, RA, RB, EA, EB, S0, S1, I, Q, D, W, S, C):      # in parts of 8 x 8 x 8 points, each looking only at the cords that can reach it: ten times fewer
    m = 8; own = np.empty(len(seg), np.int64); rad = .866 * (m - 1) * h * 1.0001
    for x in range(0, n, m):
        for y in range(0, n, m):
            for z in range(0, n, m):
                cx = lo[0] + (x + (m - 1) * .5) * h; cy = lo[1] + (y + (m - 1) * .5) * h; cz = lo[2] + (z + (m - 1) * .5) * h; k = 0
                for i in range(len(seg)):
                    g = seg[i]; vx = B[g, 0] - A[g, 0]; vy = B[g, 1] - A[g, 1]; vz = B[g, 2] - A[g, 2]; wx = cx - A[g, 0]; wy = cy - A[g, 1]; wz = cz - A[g, 2]; t = (wx * vx + wy * vy + wz * vz) / (vx * vx + vy * vy + vz * vz + 1e-12); t = 0. if t < 0. else 1. if t > 1. else t
                    r = max(RA[g], RB[g]); c = I[g]; reach = r * max(Q[c, 3], Q[c, 4], 1.) + Q[c, 0] * r + Q[c, 10] + 2.5 * h + rad
                    if (wx - t * vx) ** 2 + (wy - t * vy) ** 2 + (wz - t * vz) ** 2 < reach * reach: own[k] = g; k += 1
                if k: _part(x, min(x + m, n), y, min(y + m, n), z, min(z + m, n), lo, h, own[:k], A, B, RA, RB, EA, EB, S0, S1, I, Q, D, W, S, C)

@njit(parallel=True, cache=True)
def _fields(L, h, n, start, seg, A, B, RA, RB, EA, EB, S0, S1, I, Q, C):
    D = np.full((len(L), n, n, n), np.float32(BIG)); W = np.full((len(L), n, n, n), np.int32(-1)); S = np.zeros((len(L), n, n, n), np.float32)
    for b in prange(len(L)): _field(L[b], h, n, seg[start[b]:start[b + 1]], A, B, RA, RB, EA, EB, S0, S1, I, Q, D[b], W[b], S[b], C)
    return D, W, S

def skin(cords, h=.05, holes=(), floor=None, n=48, box=None, rock=None, spread=.25):
    """holes [(a, b, ra, rb, fillet)]; floor: nothing is kept below this height (m). rock(x, z) -> height of the stone she stands on, 1 where it is stone and 0 where it is sand, and a noise 0 to 1:
    the roots (tag 3) grow fast to it, their skin runs out over the stone in a ragged crust up to `spread` m wide, thinner and thinner until it goes under it. The body stays closed: the crust's rim lies in the rock."""
    A, B, RA, RB, EA, EB, S0, S1, I, Q = pack(cords); Q[:, 10] = [(min(spread, max(1.5 * float(c.r.max()), .07)) if getattr(c, "hem", None) is None else c.hem) * (rock is not None and c.tag == 3) for c in cords]; C = np.array([[*a, *b, ra, rb, k] for a, b, ra, rb, k in holes], float).reshape(-1, 9); pad = np.maximum(RA, RB) * np.maximum(1, Q[I, 3:5].max(1)) * 1.02 + Q[I, 0] * np.maximum(RA, RB) + Q[I, 10] + 2.5 * h
    lo = np.minimum(A, B) - pad[:, None]; hi = np.maximum(A, B) + pad[:, None]; g0 = lo.min(0) if box is None else np.array(box[0], float); g1 = hi.max(0) if box is None else np.array(box[1], float)
    if floor is not None: g0[1] = max(g0[1], floor)
    w = n * h; i0 = np.maximum(np.floor((lo - g0) / w).astype(int), 0); nb = np.ceil((g1 - g0) / w).astype(int); i1 = np.minimum(np.floor((hi - g0) / w).astype(int), nb - 1); lists = {}
    for s in range(len(A)):
        for x in range(i0[s, 0], i1[s, 0] + 1):
            for y in range(i0[s, 1], i1[s, 1] + 1):
                for z in range(i0[s, 2], i1[s, 2] + 1): lists.setdefault((x, y, z), []).append(s)
    hems = np.array([9. if getattr(c, "hem", None) is None else c.hem for c in cords])
    line = I * 1e4 + S0; thick = lambda w, s: (lambda i: np.where(w >= 0, RA[i] + (RB[i] - RA[i]) * np.clip((s - S0[i]) / (S1[i] - S0[i] + 1e-9), 0, 1), .1))(np.clip(np.searchsorted(line, w * 1e4 + s, side="right") - 1, 0, len(line) - 1))      # how thick the nearest cord is there
    keys = sorted(lists); Vs, Fs, Ns, Ws, Ss = [], [], [], [], []; at = 0; m = n + 3      # one cell of overlap below and two above: gradients at the seam are those of the neighbour
    for q in range(0, len(keys), 64):
        K_ = keys[q:q + 64]; L = np.array(K_, float) * w + g0 - h; seg = [np.array(lists[k]) for k in K_]; start = np.r_[0, np.cumsum([len(s) for s in seg])]; D, W, S = _fields(L, h, m, start, np.concatenate(seg), A, B, RA, RB, EA, EB, S0, S1, I, Q, C)
        for b in range(len(K_)):
            d = D[b] if rock is None else grown_to(D[b], L[b], h, rock, spread, lambda: thick(W[b].astype(float), S[b]), lambda: hems[np.maximum(W[b], 0).astype(int)]); c = d[1:-1, 1:-1, 1:-1]; e = d
            for a in range(3): e = .5 * e.take(np.arange(1, e.shape[a] - 1), a) + .25 * (e.take(np.arange(0, e.shape[a] - 2), a) + e.take(np.arange(2, e.shape[a]), a))
            c = np.minimum(c, e)      # a crack narrower than the grid is closed all along (half caught by it, it was a row of stitches); nothing gets thinner
            if not (c.min() < 0 < c.max()): continue
            v, f, _, _ = measure.marching_cubes(c, 0.0); u = v + 1; j = np.clip(np.floor(u).astype(int), 0, m - 2); t = u - j; gr = np.gradient(d); nn = np.zeros((len(v), 3))
            for a in range(3):
                for cx in (0, 1):
                    for cy in (0, 1):
                        for cz in (0, 1): nn[:, a] += (t[:, 0] if cx else 1 - t[:, 0]) * (t[:, 1] if cy else 1 - t[:, 1]) * (t[:, 2] if cz else 1 - t[:, 2]) * gr[a][j[:, 0] + cx, j[:, 1] + cy, j[:, 2] + cz]
            r = np.round(u).astype(int); Vs.append((np.array(K_[b]) * n + v)); Fs.append(f + at); Ns.append(nn); Ws.append(W[b][r[:, 0], r[:, 1], r[:, 2]]); Ss.append(S[b][r[:, 0], r[:, 1], r[:, 2]]); at += len(v)
    V, F, N, W, S = map(np.concatenate, (Vs, Fs, Ns, Ws, Ss)); key = np.round(V * 512).astype(np.int64); key = key[:, 0] * 2 ** 42 + key[:, 1] * 2 ** 21 + key[:, 2]; _, first, inv = np.unique(key, return_index=True, return_inverse=True)      # the blocks share the points on their seams
    V, N, W, S, F = V[first] * h + g0, N[first], W[first], S[first], inv[F]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]
    return V, F, N, W, S

def grown_to(d, lo, h, rock, spread, thick, hem):
    """the field of a root (d, one block) joined to the stone under it"""
    a = np.arange(len(d)) * h; X, Z = np.meshgrid(lo[0] + a, lo[2] + a, indexing="ij"); H, stone, q = [k.reshape(X.shape) for k in rock(X.ravel(), Z.ravel())]; body = getattr(rock, "body", None)
    if lo[1] > H.max() + 1.2 or lo[1] + a[-1] < H.min() - (1.0 if body is None else 3.0): return d
    if body is None: gx, gz = np.gradient(H, h); up = (lo[1] + a)[None, :, None] - H[:, None, :]; s = up / np.sqrt(1 + gx ** 2 + gz ** 2)[:, None, :] + (.30 * (1 - stone))[:, None, :]
    else:      # off the face of the carved stone itself, steep ones and brows too
        near = np.argwhere((d > -.35) & (d < spread + .25)); s = np.full(d.shape, BIG)
        if not len(near): return d
        s[tuple(near.T)] = body.off(near * h + lo)[0]
        if s.min() > .5: return d
    s = s + (.030 + .024 * (q - .5))[:, None, :]      # the stone's own skin, a finger under what is seen of it
    r = thick(); rim = np.minimum(np.clip(1.5 * r, .07, spread), hem()) * (.55 + .45 * q)[:, None, :]; e = np.clip((d / rim - .5) / .45, 0, 1); s = s + .30 * e * e * (3 - 2 * e)      # and it has gone under before it ends: a rim that stood out left slits between two roots
    k = np.clip(1.0 * r, .05, .15); u = np.minimum(d, s) - np.maximum(k - np.abs(d - s), 0) ** 2 / (4 * k)      # (a thin root keeps a thin edge: one fillet for all made stumps of their ends)
    return np.where(d < BIG * .5, np.minimum(d, np.maximum(u, d - rim)), d).astype(d.dtype)

def relax(V, F, rounds=3, lam=.5, mu=-.53):
    """the last steps of the grid out of the skin, without shrinking it (Taubin)"""
    from scipy.sparse import coo_matrix, diags
    e = np.vstack([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); A = coo_matrix((np.ones(len(e) * 2, np.float32), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(V), len(V))).tocsr(); A.data[:] = 1; A = (diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)).astype(np.float32) @ A).tocsr(); V = V.astype(np.float32)
    for _ in range(rounds):
        for k in (lam, mu): V = V + np.float32(k) * (A @ V - V)
    return V

@njit(parallel=True, cache=True)
def _measure(V, W, at, P, E, T, A):
    out = np.zeros((len(V), 3), np.float32)
    for i in prange(len(V)):
        best = 1e9; c = W[i]
        for g in range(at[c], at[c + 1] - 1):
            a = P[g]; v = P[g + 1] - a; w = V[i] - a; t = (w * v).sum() / ((v * v).sum() + 1e-12); t = min(max(t, 0.), 1.); d = w - v * t; q = (d * d).sum()
            if q < best: best = q; e = E[g] * (1 - t) + E[g + 1] * t; n = T[g] * (1 - t) + T[g + 1] * t; e = e - n * (e * n).sum(); e = e / (np.sqrt((e * e).sum()) + 1e-9); f = np.cross(n, e); out[i, 0] = (d * e).sum(); out[i, 1] = (d * f).sum(); out[i, 2] = A[g] * (1 - t) + A[g + 1] * t
    return out
class Strands:
    """every point in the measure of a strand: how far from the strand's line (two directions across, m) and how far along it (m). What grows along a strand (its fine lines) is drawn in this space"""
    def __init__(s, cords):
        P, E, T, A = [], [], [], []
        for c in cords: t, e = frames(c.P, c.out); P.append(c.P); E.append(e); T.append(t); A.append(np.r_[0, np.cumsum(np.linalg.norm(np.diff(c.P, axis=0), axis=1))])
        s.at = np.r_[0, np.cumsum([len(p) for p in P])]; s.P, s.E, s.T, s.A = map(np.concatenate, (P, E, T, A))
    def save(s): return dict(sP=s.P.astype("f4"), sE=s.E.astype("f4"), sT=s.T.astype("f4"), sA=s.A.astype("f4"), sat=s.at)
def in_strand(z, V, W): return _measure(V.astype("f8"), W.astype("i8"), z["sat"].astype("i8"), *[z[k].astype("f8") for k in ("sP", "sE", "sT", "sA")])

"""Long soft ridges along the wood of a giant coral tree, finer ones on them, as on a real tree-sized gorgonian; the living tips stay smooth. The key frame's own recipe (dream_dec22/src/treeskin.py):
a limb's direction is the one no normal of a tube points to, and noise is smeared along it. Usage: python3 tools/blockout/tree_grain.py <work folder>, between the two runs of tree_grain.gd. Needs numpy, scipy, numba."""
import glob, os, sys
import numpy as np
from numba import njit, prange
from scipy.spatial import cKDTree
HIGH = ((2.4, 2.2, .11), (4.6, 1.2, .03)); TONE = (.26, .12)      # each kind: ridges in a metre, m they run on, m they stand out; and how much lighter their tops are

@njit(cache=False, fastmath=True)
def cell(i, j, k, s):
    h = (i * 374761393 + j * 668265263 + k * 1274126177 + s * 144665) & 0xffffffff; h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; return ((h ^ (h >> 16)) & 0xffff) / 32767.5 - 1.
@njit(cache=False, fastmath=True)
def noise(x, y, z, s):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z)); f, g, h = x - i, y - j, z - k; f, g, h = f * f * (3 - 2 * f), g * g * (3 - 2 * g), h * h * (3 - 2 * h); o = 0.
    for a in range(2):
        for b in range(2):
            for c in range(2): o += (f if a else 1 - f) * (g if b else 1 - g) * (h if c else 1 - h) * cell(i + a, j + b, k + c, s)
    return o
@njit(parallel=True, cache=False, fastmath=True)
def smear(V, D, f, L, m, s):
    o = np.empty(len(V))
    for i in prange(len(V)):
        t_ = 0.; w = 0.
        for k in range(-m, m + 1): t = L * k / m; g = 1. - abs(t) / (L * 1.15); t_ += g * noise((V[i, 0] + D[i, 0] * t) * f, (V[i, 1] + D[i, 1] * t) * f, (V[i, 2] + D[i, 2] * t) * f, s); w += g * g
        o[i] = np.tanh(2.6 * t_ / np.sqrt(w))
    return o

def grain(V, N, reach=1.1, seeds=24000):
    r = np.random.default_rng(1); I = r.choice(len(V), min(seeds, len(V)), replace=False); P, Q = V[I], N[I]; T = cKDTree(P)
    d, j = T.query(P, k=90, distance_upper_bound=reach); ok = np.isfinite(d); j = np.where(ok, j, 0); q = Q[j] * ok[..., None]; D = np.linalg.eigh(np.einsum("ika,ikb->iab", q, q))[1][:, :, 0]
    for _ in range(3): s = np.sign(np.einsum("ika,ia->ik", D[j], D)); D = (D[j] * (s * ok)[..., None]).sum(1); D /= np.linalg.norm(D, axis=1)[:, None] + 1e-9      # neighbours agree
    dd, jj = T.query(V, k=4); w = 1 / (dd + .02); s = np.sign((D[jj] * D[jj[:, :1]]).sum(-1)); o = (D[jj] * (s * w)[..., None]).sum(1); return o / (np.linalg.norm(o, axis=1)[:, None] + 1e-9)

STEP = .16      # m: no edge on old wood stays longer, or the ridges fall between the points of the skin
def finer(V, N, C, T):      # every long edge gets a point in its middle, on the round skin between its ends (Vlachos and others, 2001), until none is left; no cracks
    for _ in range(4):
        E = np.sort(T[:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2), axis=1); e, inv = np.unique(E, axis=0, return_inverse=True); inv = inv.reshape(-1, 3); a, b = e.T; d = V[b] - V[a]; cut = (np.linalg.norm(d, axis=1) > STEP) & (np.minimum(1 - C[a, 3] * 3, 1 - C[b, 3] * 3) > .5)
        if not cut.any(): break
        a, b, d = a[cut], b[cut], d[cut]; n = N[a] + N[b]; n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; new = np.full(len(e), -1); new[cut] = len(V) + np.arange(cut.sum())
        V = np.r_[V, (V[a] + V[b]) / 2 + n * ((d * (N[b] - N[a])).sum(1) / 8)[:, None]]; N = np.r_[N, n]; C = np.r_[C, (C[a] + C[b]) / 2]; M = new[inv]; k = (M >= 0).sum(1); out = [T[k == 0]]
        q, m = T[k == 3], M[k == 3]; out += [np.c_[q[:, 0], m[:, 0], m[:, 2]], np.c_[m[:, 0], q[:, 1], m[:, 1]], np.c_[m[:, 2], m[:, 1], q[:, 2]], m]
        for s in range(3):
            w = (k == 1) & (M[:, s] >= 0); q, m = np.roll(T[w], -s, 1), M[w, s]; out += [np.c_[q[:, 0], m, q[:, 2]], np.c_[m, q[:, 1], q[:, 2]]]
            w = (k == 2) & (M[:, s] < 0); q, m = np.roll(T[w], -s, 1), np.roll(M[w], -s, 1); out += [np.c_[q[:, 2], m[:, 2], m[:, 1]], np.c_[q[:, 0], q[:, 1], m[:, 1]], np.c_[q[:, 0], m[:, 1], m[:, 2]]]
        T = np.concatenate(out)
    return V, N, C, T

for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.skin"))):
    b = open(f, "rb").read(); n, k = np.frombuffer(b, "<u4", 2); V, N = np.frombuffer(b, "<f4", 6 * n, 8).reshape(2, n, 3).astype(float); C = np.frombuffer(b, "<f4", 4 * n, 8 + 24 * n).reshape(n, 4).astype(float); T = np.frombuffer(b, "<i4", k, 8 + 40 * n).reshape(-1, 3); V, N, C, T = finer(V, N, C, T); n = len(V); D = grain(V, N)
    old = 1 - np.clip(C[:, 3] * 3, 0, 1); a1 = np.cross(N, np.where(np.abs(N[:, 1:2]) < .9, [[0, 1., 0]], [[1., 0, 0]])); a1 /= np.linalg.norm(a1, axis=1)[:, None]; a2 = np.cross(N, a1); h = np.zeros(n); g1 = np.zeros(n); g2 = np.zeros(n); tone = np.zeros(n); e = .02
    for i, ((k, L, high), t) in enumerate(zip(HIGH, TONE)): u = smear(V, D, k, L, 9, i + 3); h += high * u; tone += t * u; g1 += high * (smear(V + a1 * e, D, k, L, 9, i + 3) - u) / e; g2 += high * (smear(V + a2 * e, D, k, L, 9, i + 3) - u) / e
    M = N - (a1 * g1[:, None] + a2 * g2[:, None]) * old[:, None]; M /= np.linalg.norm(M, axis=1)[:, None]; C[:, :3] = np.clip(C[:, :3] * np.sqrt(np.clip(1 + old * tone, .4, 1.6))[:, None], 0, 1)      # (the paint is kept as its square root)
    open(f[:-5] + ".grain", "wb").write(np.array([n, T.size], "<u4").tobytes() + (V + N * (h * old)[:, None]).astype("<f4").tobytes() + M.astype("<f4").tobytes() + C.astype("<f4").tobytes() + T.astype("<i4").tobytes()); print(os.path.basename(f), n, "points,", k // 3, "->", len(T), "triangles, ridges up to %.2f m, the skin turns by %.0f degrees on average" % (np.abs(h * old).max(), np.degrees(np.arccos(np.clip((M * N).sum(1), -1, 1)))[old > .9].mean() if (old > .9).any() else 0))

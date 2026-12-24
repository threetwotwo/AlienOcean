"""Long soft ridges along the wood of a giant coral tree, finer ones on them, as on a real tree-sized gorgonian; the living tips stay smooth. The key frame's own recipe (dream_dec22/src/treeskin.py):
a limb's direction is the one no normal of a tube points to, and noise is smeared along it. Usage: python3 tools/blockout/tree_grain.py <work folder>, between the two runs of tree_grain.gd. Needs numpy, scipy, numba."""
import glob, os, sys
import numpy as np
from numba import njit, prange
from scipy.spatial import cKDTree
HIGH = ((3.6, 1.7, .055 * 1.8), (9., .9, .018 * 1.8)); TONE = (.26, .12)      # each kind: ridges in a metre, m they run on, m they stand out; and how much lighter their tops are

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

for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.skin"))):
    b = open(f, "rb").read(); n = int(np.frombuffer(b, "<u4", 1)[0]); V, N = np.frombuffer(b, "<f4", 6 * n, 4).reshape(2, n, 3).astype(float); C = np.frombuffer(b, "<f4", 4 * n, 4 + 24 * n).reshape(n, 4).copy(); D = grain(V, N)
    old = 1 - np.clip(C[:, 3] * 3, 0, 1); a1 = np.cross(N, np.where(np.abs(N[:, 1:2]) < .9, [[0, 1., 0]], [[1., 0, 0]])); a1 /= np.linalg.norm(a1, axis=1)[:, None]; a2 = np.cross(N, a1); h = np.zeros(n); g1 = np.zeros(n); g2 = np.zeros(n); tone = np.zeros(n); e = .02
    for i, ((k, L, high), t) in enumerate(zip(HIGH, TONE)): u = smear(V, D, k, L, 9, i + 3); h += high * u; tone += t * u; g1 += high * (smear(V + a1 * e, D, k, L, 9, i + 3) - u) / e; g2 += high * (smear(V + a2 * e, D, k, L, 9, i + 3) - u) / e
    M = N - (a1 * g1[:, None] + a2 * g2[:, None]) * old[:, None]; M /= np.linalg.norm(M, axis=1)[:, None]; C[:, :3] = np.clip(C[:, :3] * np.sqrt(np.clip(1 + old * tone, .4, 1.6))[:, None], 0, 1)      # (the paint is kept as its square root)
    open(f[:-5] + ".grain", "wb").write((V + N * (h * old)[:, None]).astype("<f4").tobytes() + M.astype("<f4").tobytes() + C.astype("<f4").tobytes()); print(os.path.basename(f), n, "points, ridges up to %.2f m, the skin turns by %.0f degrees on average" % (np.abs(h * old).max(), np.degrees(np.arccos(np.clip((M * N).sum(1), -1, 1)))[old > .9].mean() if (old > .9).any() else 0))

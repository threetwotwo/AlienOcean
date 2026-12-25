#!/usr/bin/env python3
"""far_feet.py 0.1.0 (hero corals, 25 Dec 2026): the far levels of the big corals stand on the same stone foot as the near one.
Found by tests/made_vs_drawn.py: from 3 m on the wide lobed foot shrank to a stub under the stem, and a sea fan's took the coral's own pink. Cause: hero_far.py builds
a far level from the coral's lines (stem and arms), and the foot is no line. Here the near level's own foot, as its outline (lobe tips and the dips between them) with a rim and a low top, goes under every far level.
usage: mesh_arrays.gd -- out <lib> <work> <names>; far_feet.py <work>; mesh_arrays.gd -- add <lib> <work>"""
import glob, os, re, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
CORNERS = {1: 20, 2: 14, 3: 10, 4: 7}      # of the foot's outline; six triangles each, three on the last level (open below)


def read(f):
    b = open(f, "rb").read(); nv, ni = np.frombuffer(b, "<u4", 2); at = 8; out = []
    for n, k, t in ((nv, 3, "<f4"), (nv, 3, "<f4"), (nv, 4, "<f4"), (ni // 3, 3, "<i4")): out.append(np.frombuffer(b, t, n * k, at).reshape(-1, k)); at += n * k * 4
    return out


def foot(V, C, I, tilt):      # the stone faces that hang together round the seat; twigs that lie low are not of it
    a = np.radians(tilt); h = V[:, 0] * np.sin(a) + V[:, 1] * np.cos(a); r = np.hypot(V[:, 0] * np.cos(a) - V[:, 1] * np.sin(a), V[:, 2])
    _, w = np.unique(np.round(V, 5), axis=0, return_inverse=True); w = w.ravel(); F = w[I]; keep = (C[I][:, :, 3].max(1) < .10) & (h[I].max(1) < .10) & (r[I].max(1) < .30); F, J = F[keep], I[keep]
    n = w.max() + 1; g = coo_matrix((np.ones(2 * len(F)), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (n, n)); lab = connected_components(g, False)[1]
    big = np.bincount(lab[F[:, 0]]).argmax(); J = J[lab[F[:, 0]] == big]; F = w[J]; ids, F = np.unique(F, return_inverse=True); first = np.zeros(n, int); first[w[::-1]] = np.arange(len(V))[::-1]
    return V[first[ids]], C[first[ids]], F.reshape(-1, 3)


def pad(v, c, tilt, n, last):
    a = np.radians(tilt); up, x, z = np.array([np.sin(a), np.cos(a), 0]), np.array([np.cos(a), -np.sin(a), 0]), np.array([0, 0, 1.]); h, u, w = v @ up, v @ x, v @ z; mid = np.array([np.median(u), np.median(w)]); u, w = u - mid[0], w - mid[1]
    r, b = np.hypot(u, w), ((np.arctan2(w, u) / (2 * np.pi)) % 1 * 60).astype(int) % 60; R = np.array([r[b == i].max() if (b == i).any() else np.nan for i in range(60)]); ok = np.isfinite(R); g = np.arange(60); R = np.interp(g, g[ok], R[ok], period=60)
    P = R[:, None] * np.c_[np.cos((g + .5) / 60 * 2 * np.pi), np.sin((g + .5) / 60 * 2 * np.pi)]; pick = [int(R.argmax()), (int(R.argmax()) + 20) % 60, (int(R.argmax()) + 40) % 60]
    while len(pick) < n:      # the outline's own corner that the polygon so far misses most
        pick.sort(); best = (-1, 0)
        for i, j in zip(pick, pick[1:] + [pick[0] + 60]):
            for k in range(i + 1, j): A, B, q = P[i], P[j % 60], P[k % 60]; d = B - A; e = abs(d[0] * (q - A)[1] - d[1] * (q - A)[0]) / max(np.hypot(*d), 1e-9); best = max(best, (e, k % 60))
        pick.append(best[1])
    P = P[sorted(pick)]; lo, hi = np.percentile(h, 1), np.percentile(h[r < .35 * R[b]], 75); q = r / R[b]; at = lambda x: np.percentile(h[abs(q - x) < .10], 75); rings = [(.0, lo), (.88, lo)] * (not last) + [(1., .5 * (lo + at(.95))), (.60, at(.60))]; V = [np.r_[P * k, [[0, 0]]][:n] for k, _ in rings]; H = [q for _, q in rings]
    V = np.concatenate([(p[:, :1] + mid[0]) * x + (p[:, 1:] + mid[1]) * z + q * up for p, q in zip(V, H)] + [(mid[0] * x + mid[1] * z + hi * up)[None]]); F = []
    for k in range(len(rings) - 1): F += [t for i in range(n) for t in ((k * n + i, k * n + n + i, k * n + (i + 1) % n), (k * n + (i + 1) % n, k * n + n + i, k * n + n + (i + 1) % n))]
    k = (len(rings) - 1) * n; F = np.array(F + [(k + i, len(V) - 1, k + (i + 1) % n) for i in range(n)]); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    full = np.linalg.norm(fn, axis=1) > 1e-12; F, fn = F[full], fn[full]
    if (fn[-n:] @ up).mean() < 0: F = F[:, ::-1]; fn = -fn
    m = np.zeros_like(V); [np.add.at(m, F[:, k], fn) for k in range(3)]; return V, m / np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-12), c[((V[:, None] - v[None]) ** 2).sum(-1).argmin(1)], F


def main(work):
    for f in sorted(glob.glob(os.path.join(work, "*_l0.bin"))):
        n = os.path.basename(f)[:-7]; V, N, C, I = read(f); tilt = int(re.search(r"_t(\d+)_", n)[1]); v, c, F = foot(V, C, I, tilt); s = []
        for l, k in CORNERS.items():
            if not os.path.exists(os.path.join(work, "%s_l%d.bin" % (n, l))): continue
            p, m, col, q = pad(v, c, tilt, k, l == 4); s.append(len(q))
            with open(os.path.join(work, "%s_l%d.add.bin" % (n, l)), "wb") as o: o.write(np.array([len(p), q.size], "<u4").tobytes() + b"".join(a.astype("<f4").tobytes() for a in (p, m, col)) + q.astype("<i4").tobytes())
        print(n, "foot", len(F), "->", s, "reach %.2f m" % np.linalg.norm(v, axis=1).max())


if __name__ == "__main__": main(sys.argv[1])

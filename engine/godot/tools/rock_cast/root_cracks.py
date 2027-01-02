#!/usr/bin/env python3
"""The cracks that a giant's main roots go into (2 Jan 2027; two judges on the coral trees' rock: "Roots that grow into the cracks"). usage: root_cracks.py <stone.npz> <ways.npz> <out.npz> [<ground.npz> <ground out.npz>]
stone.npz (bed_carve.py): P, F, N, shade, and top (its heights in a grid, tx0, ty0, tcell). ways.npz (grandmother.py writes <out>/ways.npz): X = points along every main root from where the stone begins to hold it, r = how thick it is there, k = which root, all in the level's metres.
A root wedges the rock apart for as long as it lives: the stone closes round it on both sides (a crack wider than the root was a trench, and the root an arm laid in it), and past the root's end the crack runs on, narrower and narrower. Its lips are round. The points of the stone are only moved (into the rock, along the way out of it a hand or two around), so its faces, its paint and its blocks stay as they are.
The stone before the cracks stays in the file (P0, N0): the root finds its way over that one (grow.py Stone), or it would fall into its own crack.
ground.npz (tools/blockout/tree_bed_compose.py): rock, sand, height, rocky in a grid; the cracks are let into it too, the sand stays as it lies, and height0, rocky0 are the ground before the cracks."""
import sys
import numpy as np
from scipy.spatial import cKDTree
def after(X, r, k, rng):      # the crack runs on past the root's end: 1.4 to 2.6 m, winding, along the stone
    L = []
    for j in np.unique(k):
        Y, w = X[k == j], r[k == j]; t = Y[-1] - Y[-min(14, len(Y))]; t /= np.linalg.norm(t); n = int(rng.uniform(1.4, 2.6) * (.5 + .5 * min(w[0] / .25, 1)) / .06); a = np.cumsum(rng.normal(0, .10, n)); a -= np.linspace(0, a[-1] * .5, n); L.append((Y[-1], t, a, w[-1], w[0], j))
    return L
def cracks(z, X, r, k, seed=5):
    """-> S (n x 3, middle of the cracks on the stone), half width, depth"""
    P, N = z["P"].astype(float), z["N"].astype(float); tree = cKDTree(P); rng = np.random.default_rng(seed); on = lambda Q: (lambda i: (P[i].mean(1), N[i].mean(1)))(tree.query(Q, k=6)[1]); S, B, D = [], [], []
    for j in np.unique(k): m = k == j; s, _ = on(X[m]); w = r[m]; u = np.linspace(0, 1, m.sum()); S.append(s); B.append(w * .86 + .01); D.append(np.clip(u * 3.0, 0, 1) * (.25 * w + .02) + np.clip((u - .8) / .2, 0, 1) * .16)
    for p, t, a, w, w0, j in after(X, r, k, rng):
        q = on(p[None])[0][0]; L = []
        for i, b in enumerate(a):
            s, n = on(q[None]); s, n = s[0], n[0] / np.linalg.norm(n[0]); t = t - n * (t @ n); t /= np.linalg.norm(t); g = np.cross(n, t); d = t + g * np.tan(np.clip(b - (a[i - 1] if i else 0), -.5, .5)); t = d / np.linalg.norm(d); L.append(s); q = s + t * .06
        L = np.array(L); u = np.linspace(0, 1, len(L)); S.append(L); B.append((w * .86 + .01) * (1 - u) ** .7 + .065 * (1 - .4 * u)); D.append((.25 * w + .18) * (1 - u) ** .6 + .02)
    return np.vstack(S), np.concatenate(B), np.concatenate(D)
def open_(Q, n, S, B, D):      # how deep each point Q of the stone goes in: round lips, steep sides, a narrow floor
    t = cKDTree(S); d, i = t.query(Q, k=8, distance_upper_bound=1.3); ok = np.isfinite(d); i = np.where(ok, i, 0); e = Q[:, None] - S[i]; h = (e * n[:, None]).sum(2); across = np.sqrt(np.maximum((e * e).sum(2) - h * h, 0)); v = np.where(ok & (np.abs(h) < .7), across / B[i], 9.); s = np.clip((1.22 - v) / .60, 0, 1); return (D[i] * s * s * (3 - 2 * s)).max(1)
def sink(T, x0, y0, c, S, B, D):      # a grid of heights with the cracks in it
    gy, gx = np.gradient(T, c); i, j = np.nonzero(np.isfinite(T) & np.isfinite(gx) & np.isfinite(gy)); Q = np.c_[x0 + j * c, y0 + i * c, T[i, j]]; k = cKDTree(S[:, :2]).query(Q[:, :2], distance_upper_bound=1.2)[0] < 1.2; i, j, Q = i[k], j[k], Q[k]; n = np.c_[-gx[i, j], -gy[i, j], np.ones(len(i))]; n /= np.linalg.norm(n, axis=1)[:, None]; T = T.copy(); T[i, j] -= open_(Q, n, S, B, D) * np.maximum(n[:, 2], .5); return T.astype("f4")
def main(a, ways, b, ground=None, out=None):
    z = dict(np.load(a)); w = np.load(ways); S, B, D = cracks(z, w["X"].astype(float), w["r"].astype(float), w["k"]); P, N = z["P"].astype(float), z["N"].astype(float); near = np.flatnonzero(cKDTree(S).query(P, distance_upper_bound=1.2)[0] < 1.2)
    n = cKDTree(P[near]).query_ball_point(P[near], .30, workers=-1); n = np.array([N[near[i]].mean(0) for i in n]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; d = open_(P[near], n, S, B, D); z["P0"], z["N0"] = z["P"].copy(), z["N"].copy(); P[near] -= n * d[:, None]
    F = z["F"]; hit = np.zeros(len(P), bool); hit[near[d > .002]] = True; f = hit[F].any(1); m = np.zeros((len(P), 3)); T = P[F[f]]; c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); [np.add.at(m, F[f][:, q], c) for q in range(3)]; m /= np.linalg.norm(m, axis=1)[:, None] + 1e-12; N[hit] = m[hit] * np.sign((m[hit] * N[hit]).sum(1).mean()); z["P"], z["N"] = P.astype("f4"), N.astype("f4")
    sh = z["shade"].astype(float); sh[near] *= 1 - .50 * np.clip(d / .22, 0, 1) ** .8; z["shade"] = sh.astype("f4"); z["crack"] = np.zeros(len(P), "f4"); z["crack"][near] = d
    z["top"] = sink(z["top"].astype(float), float(z["tx0"]), float(z["ty0"]), float(z["tcell"]), S, B, D)
    if ground:
        q = dict(np.load(ground)); R, H = q["rock"].astype(float), q["sand"]; q["height0"], q["rocky0"] = q["height"], q["rocky"]; q["rock"] = sink(R, float(q["x0"]), float(q["y0"]), float(q["cell"]), S, B, D); q["height"] = np.maximum(q["rock"], H); t = np.clip((q["rock"] - H + .02) / .08, 0, 1); new = np.abs(q["rock"] - R) > 1e-4; q["rocky"] = np.where(new, t * t * (3 - 2 * t), q["rocky"]).astype("f4"); np.savez(out, **q)
    np.savez(b, **z); print("cracks", len(np.unique(w["k"])), "points moved", int((d > .002).sum()), "deepest %.2f m" % d.max())
if __name__ == "__main__": main(*sys.argv[1:6])

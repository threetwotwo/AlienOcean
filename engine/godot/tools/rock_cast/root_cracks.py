#!/usr/bin/env python3
"""The cracks that a giant's main roots go into (2 Jan 2027; two judges on the coral trees' rock: "Roots that grow into the cracks"). usage: root_cracks.py <stone.npz> <ways.npz> <out.npz> [<ground.npz> <ground out.npz>]
stone.npz (bed_carve.py): P, F, N, shade, and top (its heights in a grid, tx0, ty0, tcell). ways.npz (grandmother.py writes <out>/ways.npz): X = points along every main root from where the stone begins to hold it, r = how thick it is there, k = which root, all in the level's metres.
A root wedges the rock apart for as long as it lives: the stone closes round it on both sides (a crack wider than the root was a trench, and the root an arm laid in it), and past the root's end the crack runs on, narrower and narrower. Its lips are round. The points of the stone are only moved (into the rock, along the way out of it a hand or two around), so its faces, its paint and its blocks stay as they are.
And it RISES round them (six judges, 2 Jan: "The rock never reacts. No root sits in a groove, no rock rises around one"): reef rock grows for as long as the root does, so along each root it stands up in a low shoulder on both sides, highest just beside it, uneven, out to a root's breadth or so, and the root lies in it to its middle; over the tips of the finer ones it closes. Where they touch it is dark.
The stone before the cracks stays in the file (P0, N0, shade0): the root finds its way over that one (grow.py Stone), or it would fall into its own crack.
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
def shoulder(w, seed=9, high=.44, most=.34):
    """the rock beside the roots: XA, wa, ba, ma of ways.npz -> f(Q, n) = how far each point Q of the stone rises (m), how much of the light it keeps"""
    X, r, b, m = (w[k].astype(float) for k in ("XA", "wa", "ba", "ma")); rng = np.random.default_rng(seed); start = np.flatnonzero(np.r_[True, np.diff(m) < 0]); un = np.ones((2, len(X)))
    for a, z in zip(start, np.r_[start[1:], len(X)]): q = np.arange(0, m[z - 1] + .9, .8); un[:, a:z] = [np.interp(m[a:z], q, rng.uniform(.45, 1.35, len(q))) for _ in range(2)]
    h = np.minimum(high * r, most) * np.clip((m - .9) / 1.3, 0, 1); tip = w["ta"].astype(float) if "ta" in w else 0 * r; h = np.maximum(h, tip * (1.9 * r + .03)); un = np.where(tip > 0, np.maximum(un, 1), un); out = .22 + 1.5 * r * (.7 + .3 * un[0]); t = cKDTree(X); g = np.gradient(X, axis=0); g /= np.linalg.norm(g, axis=1)[:, None] + 1e-9; st = lambda x: (lambda v: v * v * (3 - 2 * v))(np.clip(x, 0, 1))
    def f(Q, n):
        d, i = t.query(Q, k=10, distance_upper_bound=2.4); ok = np.isfinite(d); i = np.where(ok, i, 0); e = Q[:, None] - X[i]; k = (e * n[:, None]).sum(2); e = e - k[..., None] * n[:, None]; side = (np.cross(g[i], n[:, None]) * e).sum(2) > 0; v = np.where(ok & (np.abs(k) < 1.1), np.linalg.norm(e, axis=2) - b[i], 9.); u = np.where(side, un[0][i], un[1][i])
        up = h[i] * u * np.where(v < .10, .55 + .45 * st((v + .22) / .32), st(1 - (v - .10) / out[i])); return up.max(1), 1 - ((.50 * np.exp(-np.clip(v, 0, 9) / .10) + .22 * np.exp(-np.clip(v, 0, 9) / .35)) * np.clip(r[i] / .12, 0, 1)).max(1)
    return f, X
def sink(T, x0, y0, c, S, B, D, rise=None):      # a grid of heights with the cracks in it, and the shoulders round the roots
    if rise is not None:
        gy, gx = np.gradient(T, c); i, j = np.nonzero(np.isfinite(T) & np.isfinite(gx) & np.isfinite(gy)); Q = np.c_[x0 + j * c, y0 + i * c, T[i, j]]; k = cKDTree(rise[1][:, :2]).query(Q[:, :2], distance_upper_bound=2.2)[0] < 2.2; i, j, Q = i[k], j[k], Q[k]; n = np.c_[-gx[i, j], -gy[i, j], np.ones(len(i))]; n /= np.linalg.norm(n, axis=1)[:, None]; T = T.copy(); T[i, j] += rise[0](Q, n)[0] * np.maximum(n[:, 2], .35)
    gy, gx = np.gradient(T, c); i, j = np.nonzero(np.isfinite(T) & np.isfinite(gx) & np.isfinite(gy)); Q = np.c_[x0 + j * c, y0 + i * c, T[i, j]]; k = cKDTree(S[:, :2]).query(Q[:, :2], distance_upper_bound=1.2)[0] < 1.2; i, j, Q = i[k], j[k], Q[k]; n = np.c_[-gx[i, j], -gy[i, j], np.ones(len(i))]; n /= np.linalg.norm(n, axis=1)[:, None]; T = T.copy(); T[i, j] -= open_(Q, n, S, B, D) * np.maximum(n[:, 2], .5); return T.astype("f4")
def main(a, ways, b, ground=None, out=None):
    z = dict(np.load(a)); w = np.load(ways); S, B, D = cracks(z, w["X"].astype(float), w["r"].astype(float), w["k"]); P, N = z["P"].astype(float), z["N"].astype(float); rise = shoulder(w) if "XA" in w else None; near = np.flatnonzero(cKDTree(S if rise is None else np.vstack([S, rise[1]])).query(P, distance_upper_bound=2.2)[0] < 2.2)
    on = cKDTree(P[near]).query_ball_point(P[near], .30, workers=-1); n = np.array([N[near[i]].mean(0) for i in on]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; d = open_(P[near], n, S, B, D); up, lit = rise[0](P[near], n) if rise else (0 * d, 1); n2 = n.copy(); up = up * np.clip(1 - d / .06, 0, 1); up, n2 = np.array([up[i].mean() for i in on]), np.array([n[i].mean(0) for i in on]); n2 /= np.linalg.norm(n2, axis=1)[:, None] + 1e-9;      # (each point its own way out: under a lip they crossed and the rock folded)
    z["P0"], z["N0"] = z["P"].copy(), z["N"].copy(); P[near] += n2 * up[:, None] - n * d[:, None]
    F = z["F"]; hit = np.zeros(len(P), bool); hit[near[(d > .002) | (up > .002)]] = True; f = hit[F].any(1); m = np.zeros((len(P), 3)); T = P[F[f]]; c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); [np.add.at(m, F[f][:, q], c) for q in range(3)]; m /= np.linalg.norm(m, axis=1)[:, None] + 1e-12; N[hit] = m[hit] * np.sign((m[hit] * N[hit]).sum(1).mean()); z["P"], z["N"] = P.astype("f4"), N.astype("f4")
    z["shade0"] = z["shade"]; sh = z["shade"].astype(float); sh[near] *= (1 - .50 * np.clip(d / .22, 0, 1) ** .8) * lit; z["shade"] = sh.astype("f4"); z["crack"] = np.zeros(len(P), "f4"); z["crack"][near] = d
    z["top"] = sink(z["top"].astype(float), float(z["tx0"]), float(z["ty0"]), float(z["tcell"]), S, B, D, rise)
    if ground:
        q = dict(np.load(ground)); R, H = q["rock"].astype(float), q["sand"]; q["height0"], q["rocky0"] = q["height"], q["rocky"]; q["rock"] = sink(R, float(q["x0"]), float(q["y0"]), float(q["cell"]), S, B, D, rise); q["height"] = np.maximum(q["rock"], H); t = np.clip((q["rock"] - H + .02) / .08, 0, 1); new = np.abs(q["rock"] - R) > 1e-4; q["rocky"] = np.where(new, t * t * (3 - 2 * t), q["rocky"]).astype("f4"); np.savez(out, **q)
    np.savez(b, **z); print("cracks", len(np.unique(w["k"])), "points moved", int((d > .002).sum()), "deepest %.2f m" % d.max(), "; rock raised", int((np.asarray(up) > .002).sum()), "points, at most %.2f m" % np.max(up))
if __name__ == "__main__": main(*sys.argv[1:6])

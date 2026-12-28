#!/usr/bin/env python3
"""crust_map.py 0.1.0 (coral trees thread, 28 Dec 2026; Gary: "Can we have better mesh blending?"): what grows on a rock does not stop at a line, it runs out over the stone as a thin ragged crust. This writes, seen from above, the colour of the neighbour
along the line where the two meet and how close that line is; look/rock_surface.gdshader ("crust_k") draws the crust with it, pixel by pixel, and in the neighbour's own light.
usage: crust_map.py <out folder/name> [--reach=.45] [--cell=.05] <skin.npz (V, F, C; metres of its own)>:<east,north,foot,turn> ...      (GIANT_GROUND and GIANT_STONE as for the giants: the stone they grow on)
-> <name>_c.png  the neighbour's colour, alpha = how far from the line: 0 at `reach`, 1 at .10 m under the body itself     <name>_y.png  red, green: the lowest and the highest place of the line round here; blue, alpha: the way out from it (x and z in the game), as long as there is room for a crust     and one line of numbers for the level's record"""
import sys, os, json, math
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, binary_closing, distance_transform_edt, maximum_filter
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "reef", "kit", "giants"))
from grow import over
IN = .10      # m under the body that the picture still tells apart (look/crust.gdshaderinc CRUST_IN)
def meeting(V, F, C, stand):      # the line itself: a point every few cm in the level's metres (east, north, up), and the colour of the skin just over it
    low = V[F][:, :, 1].min(1) < 1.6; u, f = np.unique(F[low], return_inverse=True); f = f.reshape(-1, 3); P, K = V[u], C[u]; d = over(P, stand)[0]; b = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) / 6.; g = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); g *= np.sign((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum()); N = np.zeros_like(P)
    for j in range(3): np.add.at(N, f[:, j], g)      # which way the skin looks: out of the body
    q = f[(d[f].mean(1) > 0) & (d[f].mean(1) < 1.2)]; m = np.einsum('bk,fkc->bfc', b, P[q]).reshape(-1, 3); e = np.unique(np.sort(np.vstack([f[:, :2], f[:, 1:], f[:, [2, 0]]]), 1), axis=0); e = e[(d[e[:, 0]] > 0) != (d[e[:, 1]] > 0)]; e = e[np.abs(d[e]).max(1) < .5]
    a, b = np.where((d[e[:, 0]] > 0)[:, None], e, e[:, ::-1]).T; t = (d[a] / (d[a] - d[b]))[:, None]; Q = P[a] + (P[b] - P[a]) * t; N = N[a] / np.maximum(np.linalg.norm(N[a], axis=1), 1e-12)[:, None] * (1 - t) + N[b] / np.maximum(np.linalg.norm(N[b], axis=1), 1e-12)[:, None] * t; x0, y0, z0, turn = stand; c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); lev = lambda Q: np.c_[x0 + c * Q[:, 0] + s * Q[:, 2], y0 + s * Q[:, 0] - c * Q[:, 2], z0 + Q[:, 1]]; return lev(Q), K[a], lev(m), np.c_[c * N[:, 0] + s * N[:, 2], s * N[:, 0] - c * N[:, 2]]
def build(P, K, M, N, reach, cell):
    lo = np.floor(P.min(0)[:2] - reach - cell); n = np.ceil((P.max(0)[:2] + reach + cell - lo) / cell).astype(int); X, Y = np.meshgrid(lo[0] + (np.arange(n[0]) + .5) * cell, lo[1] + (np.arange(n[1]) + .5) * cell); G = np.c_[X.ravel(), Y.ravel()]; k = 24
    d, i = cKDTree(P[:, :2]).query(G, k=k, distance_upper_bound=reach * 1.6, workers=-1); ok = np.isfinite(d); i = np.where(ok, i, 0); w = np.where(ok, 1 / (np.where(ok, d, 1) ** 2 + .05 ** 2), 0); s = np.maximum(w.sum(1), 1e-9)
    col = (w[..., None] * K[i]).sum(1) / s[:, None]; y = P[i, 2]; near_ = ok & (d < d[:, :1] + .12); far = np.where(ok[:, 0], d[:, 0], 9)
    # how far from the line, and close to it on which side: below 0 under the body itself. Without a side the distance has a kink right at the line, which five centimetres a texel cannot hold, and a narrow crust got teeth, one for each texel
    ij = np.floor((M[:, :2] - lo) / cell).astype(int); ij = ij[((ij >= 0) & (ij < n)).all(1)]; skin = np.zeros((n[1], n[0])); skin[ij[:, 1], ij[:, 0]] = 1; skin = binary_closing(skin > 0, np.ones((3, 3)))
    u = np.where(ok, np.exp(-(np.where(ok, d, 1) / (.03 + .5 * d[:, :1].clip(0, 1))) ** 2), 0); u /= np.maximum(u.sum(1), 1e-9)[:, None]; n_ = N[i] / np.maximum(np.linalg.norm(N[i], axis=2), .2)[..., None]; side = (u * ((G[:, None] - P[i, :2]) * n_).sum(2)).sum(1); t_ = np.clip((far - .03) / .05, 0, 1)
    e = np.abs(side) * (1 - t_) + far * t_; e = np.where((side < 0) & (far < IN) & (skin.ravel() | (far < .03)), -e, e); a = np.clip((reach - e) / (reach + IN), 0, 1).reshape(n[1], n[0])      # (farther under it nobody looks, and the side is guessed)
    away = G - P[i[:, 0], :2]; away /= np.maximum(far, 1e-4)[:, None]; way = (u[..., None] * n_).sum(1); way = way * (1 - t_)[:, None] + away * t_[:, None]; way = way / np.maximum(np.hypot(*way.T), 1e-4)[:, None] * ok[:, :1]; ylo, yhi = np.where(near_, y, 99).min(1), np.where(near_, y, -99).max(1); near = ok[:, 0]; ylo[~near] = yhi[~near] = P[:, 2].min(); im = lambda q: q.reshape(n[1], n[0], -1)
    # room: a crust runs out before a root's end, over open stone; along a root's side it is a finger wide, thin roots carry little of it (as wide as before a great one it lay round them like a stain), and a gap between two roots stays a gap
    share = gaussian_filter(skin.astype(float), .18 / cell)
    gap = maximum_filter(np.where(skin, 0, distance_transform_edt(~skin) * cell), size=int(.7 / cell) | 1); st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); at = np.clip(((P[i[:, 0], :2] - lo) / cell).astype(int), 0, n - 1); thick = maximum_filter(distance_transform_edt(skin) * cell, size=int(.6 / cell) | 1); room = gaussian_filter(st(.20, .60, gap) * (.2 + .8 * st(.05, .20, im(thick[at[:, 1], at[:, 0]])[..., 0])) * (.18 + .82 * st(.50, .33, im(share[at[:, 1], at[:, 0]])[..., 0])), .06 / cell); way = way * room.ravel()[:, None]; print("room: a tenth, half, nine tenths of the places near the line", np.round(np.percentile(room.ravel()[near], (10, 50, 90)), 2))
    return lo, n, im(col), a, im(ylo)[..., 0], im(yhi)[..., 0], im(way)
if __name__ == "__main__":
    if not os.environ.get("GIANT_GROUND"): sys.exit("GIANT_GROUND (and GIANT_STONE): what ground?")
    opt = dict(k[2:].split("=") for k in sys.argv[1:] if k.startswith("--")); out, *trees = [k for k in sys.argv[1:] if not k.startswith("--")]; reach, cell = float(opt.get("reach", .45)), float(opt.get("cell", .05)); P, K, M, N = [], [], [], []
    for t in trees: f, s = t.rsplit(":", 1); z = np.load(f); p, k, m, v = meeting(z["V"].astype(float), z["F"], z["C"].astype(float), tuple(map(float, s.split(",")))); P.append(p); K.append(k); M.append(m); N.append(v); print(os.path.basename(f), len(p), "places on the line")
    P, K, M, N = np.vstack(P), np.vstack(K), np.vstack(M), np.vstack(N); lo, n, col, a, ylo, yhi, way = build(P, K, M, N, reach, cell); y0, y1 = P[:, 2].min() - .1, P[:, 2].max() + .1; srgb = np.where(col <= .0031308, col * 12.92, 1.055 * np.maximum(col, 1e-9) ** (1 / 2.4) - .055); b = lambda q: (np.clip(q, 0, 1) * 255 + .5).astype("u1")
    # north up in the level is -z in the game: the picture's first row is the northernmost
    Image.fromarray(np.dstack([b(srgb), b(a)])[::-1], "RGBA").save(out + "_c.png"); Image.fromarray(np.dstack([b((ylo - y0) / (y1 - y0)), b((yhi - y0) / (y1 - y0)), b(.5 + .5 * way[..., 0]), b(.5 - .5 * way[..., 1])])[::-1], "RGBA").save(out + "_y.png")
    print(json.dumps(dict(crust=dict(map=os.path.basename(out), at=[round(float(lo[0]), 3), round(float(lo[1] + n[1] * cell), 3)], size=[round(float(n[0] * cell), 3), round(float(n[1] * cell), 3)], y=[round(float(y0), 3), round(float(y1), 3)], reach=reach))), n, "%.1f %% of it near a line" % (100 * (a > 0).mean()))

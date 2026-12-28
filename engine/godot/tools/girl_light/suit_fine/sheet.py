"""Every texel of her suit's sheet and the place on her body (at rest, metres) it belongs to; the few tools all parts of the suit are painted with."""
import json, os, sys
import numpy as np, numba as nb
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(HERE))
from scipy.spatial import cKDTree
from glb import G
GIRL = os.environ.get("GIRL", os.path.join(HERE, "../../../assets/girl/light")) + "/"      # today's girl.glb, girl_suit_color.png, girl_suit_relief.png, girl_bind.json
S = 4096      # texels of the new sheet; the old one had 2048, a little under one to the millimetre, and every fine edge on her shoulders came out in steps

@nb.njit
def _raster(uv, I, S):
    f = -np.ones((S, S), np.int32); b = np.zeros((S, S, 3), np.float32)
    for t in range(len(I)):
        a, c, d = uv[I[t, 0]] * S - .5, uv[I[t, 1]] * S - .5, uv[I[t, 2]] * S - .5
        x0 = max(int(np.floor(min(a[0], c[0], d[0]))) - 1, 0); x1 = min(int(np.ceil(max(a[0], c[0], d[0]))) + 1, S - 1)
        y0 = max(int(np.floor(min(a[1], c[1], d[1]))) - 1, 0); y1 = min(int(np.ceil(max(a[1], c[1], d[1]))) + 1, S - 1)
        den = (c[1] - d[1]) * (a[0] - d[0]) + (d[0] - c[0]) * (a[1] - d[1])
        if abs(den) < 1e-9: continue
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                w0 = ((c[1] - d[1]) * (x - d[0]) + (d[0] - c[0]) * (y - d[1])) / den; w1 = ((d[1] - a[1]) * (x - d[0]) + (a[0] - d[0]) * (y - d[1])) / den; w2 = 1 - w0 - w1; m = min(w0, w1, w2)
                if m >= -.02 and (f[y, x] < 0 or m >= 0): f[y, x] = t; b[y, x, 0] = w0; b[y, x, 1] = w1; b[y, x, 2] = w2
    return f, b

glb = G(GIRL + "girl.glb"); M = glb.mesh("girl_suit_LOD0"); I = M["idx"].astype(int); JOINTS = [glb.j["nodes"][i]["name"] for i in glb.j["skins"][0]["joints"]]
_f, _b = _raster(M["TEXCOORD_0"].astype(float), I, S); ok = _f >= 0
def at(V): return (V[I[_f[ok]]] * _b[ok][:, :, None]).sum(1).astype(np.float32)
def share(m, names, side): on = np.array([q.startswith(names) and q.endswith(side) for q in JOINTS]); return (m["WEIGHTS_0"].astype(float) * on[m["JOINTS_0"].astype(int)]).sum(1)
p, n, tn = (at(M[k].astype(float)).astype(np.float64) for k in ("POSITION", "NORMAL", "TANGENT"))
ARM, LEG = ("upperarm", "lowerarm", "hand"), ("thigh", "calf", "foot", "ball")
g = at(np.stack([share(M, w, s) for w in (ARM, LEG) for s in ("_l", "_r")], 1))      # whose cloth it is: left arm, right arm, left leg, right leg
def _piece():      # which piece of the suit each triangle is of (the list is in README.md; pieces.png has the old sheet's size). One too small for that sheet is of its neighbours' piece
    f, _ = _raster(M["TEXCOORD_0"].astype(float), I, 2048); q = np.asarray(Image.open(HERE + "/pieces.png")).astype(int); c = np.zeros((len(I), 64), int); np.add.at(c, (f[f >= 0], q[f >= 0]), 1); key = np.unique((M["POSITION"].astype(float) * 2e5).round().astype(int), axis=0, return_inverse=True)[1].ravel()[I]
    while (c.sum(1) == 0).any():
        v = np.zeros((key.max() + 1, 64), int); [np.add.at(v, key[:, k], c) for k in range(3)]; e = c.sum(1) == 0; n = v[key[e]].sum(1)
        if n.sum() == 0: break
        c[e] = n
    return c.argmax(1)
tri_piece = _piece(); pid = tri_piece[_f[ok]]
SUIT, JACKET, BELT, STRAPS, SOLES = 0, 1, 4, (5, 6), (17, 18)

lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055)
hsv = lambda c: (c.max(1), 1 - c.min(1) / np.maximum(c.max(1), 1e-6))      # how light, how full of colour
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
aa = lambda d, w=.45: ss(w, -w, d)                                           # 1 inside a line (d < 0), soft over a texel
mix = lambda A, B, k: A * (1 - k[:, None]) + B * k[:, None]
cord = lambda q, w: np.sqrt(np.clip(1 - (q / w) ** 2, 0, 1)) * w             # a round cord w thick
dip = lambda q, w, d: -d * np.exp(-(q / w) ** 2)                            # the furrow beside it
wrap = lambda F: np.pad(F, ((0, 0), (2, 2)), mode="wrap")
YEL, CRM, TEAL = (lin(np.array(c)) for c in ((.925, .632, .075), (.965, .925, .83), (.13, .31, .35)))      # her suit's own three colours
THREAD = YEL * np.array([.72, .52, .45])
C0, N0 = (np.asarray(Image.open(GIRL + "girl_suit_%s.png" % k).convert("RGB").resize((S, S), Image.BICUBIC)) for k in ("color", "relief"))
c0 = lin(C0[ok] / 255.); r0 = N0[ok] / 255. * 2 - 1; r0 /= np.linalg.norm(r0, axis=1)[:, None]
if os.path.exists(GIRL + "girl.npz"):      # shoulder.py laid the cloth anew there: the old relief, which knew the old crumbs, says nothing about it
    z = np.load(GIRL + "girl.npz"); d, i = cKDTree(z["at"]).query(p, distance_upper_bound=.006); m = np.where(np.isfinite(d) & (pid == 0), np.r_[z["own"], 0][i], 0)[:, None]; r0 = r0 * (1 - m) + np.array([0, 0, 1.]) * m; r0 /= np.linalg.norm(r0, axis=1)[:, None]

col = c0.copy(); G3 = np.zeros_like(p); keep = np.ones(len(p))      # the paint; the slope of what is added; how much of the old relief stays
_a = np.cross(n, np.where(np.abs(n[:, :1]) < .8, [[1., 0, 0]], [[0, 1., 0]])); _a /= np.linalg.norm(_a, axis=1)[:, None]; _b2 = np.cross(n, _a)
def slope(f, m, e=.0007):      # f(places) = height in m, for the texels m
    P, A, B = p[m], _a[m], _b2[m]; return A * ((f(P + A * e) - f(P - A * e)) / (2 * e))[:, None] + B * ((f(P + B * e) - f(P - B * e)) / (2 * e))[:, None]
def deeper(c, k):      # in a fold the cloth's own colour gets deeper, white stays white
    own = c / np.maximum(c.max(1), 1e-4)[:, None]; return c * np.power(np.maximum(own, .02), (.55 * k)[:, None]) * (1 - .22 * k)[:, None]
def thread(dist, run, on=1.): return aa(np.abs(dist) - .75, .5) * (np.mod(run, 6.4) < 4.1) * on      # stitches 4 mm long, 2.4 mm apart
def felt(k):      # cloth, not vinyl: short fibres, only just there; not on the boots' rubber
    fz = gaussian_filter(np.random.default_rng(5).normal(size=ok.shape), (.7 * S / 2048, 1.1 * S / 2048)); fz /= fz.std(); gx, gy = np.gradient(fz, axis=1)[ok] * S / 2048, np.gradient(fz, axis=0)[ok] * S / 2048
    on = np.isin(pid, (SUIT, JACKET)) & ~((pid == SUIT) & (p[:, 1] < .075) & (np.abs(p[:, 0]) > .05)); G3[:] += (_a * gx[:, None] + _b2 * gy[:, None]) * (k * on)[:, None]; col[:] *= (1 + .012 * np.clip(fz[ok], -2, 2) * on)[:, None]

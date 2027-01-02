#!/usr/bin/env python3
"""The foam grains' map (engine/godot/tools/grain_bench.gd) seen from above in the sun, drawn by the same law as engine/godot/look/foam_grains.gdshaderinc, so that the law can be judged in seconds. python -I grains_view.py DIR [out.png] [x y size (m)] """
import sys, glob, os
import numpy as np
from PIL import Image
D = sys.argv[1]; out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(D, "sheet.png"); win = [float(v) for v in sys.argv[3:6]] or [0.0, 0.0, 25.0]
L = 25.0; M = 2048; N = 256; P = 640
tile = np.asarray(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../engine/godot/assets/sea/white/foam_near.png")).convert("RGBA")).astype(np.float32) / 255
def mips(a):
    o = [a]
    while len(o) < 7: b = o[-1]; o.append(0.25 * (b[::2, ::2] + b[1::2, ::2] + b[::2, 1::2] + b[1::2, 1::2]))
    return o
def bil(a, u, v, wrap=False):
    h, w = a.shape[:2]; x = u * w - 0.5; y = v * h - 0.5; i = np.floor(x).astype(int); j = np.floor(y).astype(int); f = x - i; g = y - j
    if a.ndim == 3: f = f[..., None]; g = g[..., None]
    q = (lambda c, n: c % n) if wrap else (lambda c, n: np.clip(c, 0, n - 1)); i0, i1, j0, j1 = q(i, w), q(i + 1, w), q(j, h), q(j + 1, h)
    return (a[j0, i0] * (1 - f) + a[j0, i1] * f) * (1 - g) + (a[j1, i0] * (1 - f) + a[j1, i1] * f) * g
def lod(m, u, v, l, wrap=False):
    i = int(min(max(l, 0), 5.99)); f = min(max(l, 0), 5.99) - i; return bil(m[i], u, v, wrap) * (1 - f) + bil(m[i + 1], u, v, wrap) * f
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
tm = mips(tile); px = win[2] / P; xs = win[0] + (np.arange(P) + 0.5) * px - win[2] / 2; ys = win[1] + win[2] / 2 - (np.arange(P) + 0.5) * px; X, Y = np.meshgrid(xs, ys); U, V = X / L + 0.5, Y / L + 0.5; t_ = L / M
def foam(mp, fp):      # the same as grain_foam in look/foam_grains.gdshaderinc
    l = max(np.log2(max(fp, 1e-5) / t_), 0.0); base = max(l, SOFT); d = 8 * lod(mp, U, V, base); wide = 8 * lod(mp, U, V, base + 2.5); near = 1 - ss(0.008, 0.035, fp)
    lt = np.log2(max(fp * 1024 / TILE, 1)); a = lod(tm, X / TILE, Y / TILE, lt, True); b = lod(tm, Y / (TILE * 2.9) + 0.37, X / (TILE * 2.9) + 0.37, lt - 1.5, True)
    m = 1 - np.exp(-FULL * d); w = float(np.clip(6 * fp, 0.06, 0.5)); op = 0.62 * a[..., 0] + 0.38 * b[..., 0]; op = np.clip((op - 0.5) * 1.35 + 0.5, 0, 1)
    c = ss(-w, w, op - 1 + m * (1 + 2 * w) - w) * ss(0.02, 0.12, m); c = near * c + (1 - near) * ss(0.05, 0.85, m)
    h = (1 - np.exp(-0.35 * d)) + 0.30 * near * (a[..., 1] - 0.5) + 0.16 * near * (b[..., 1] - 0.5); return c, h, d, wide, a
TILE, SOFT, FULL = (float(os.environ.get(k, v)) for k, v in (("TILE", 0.8), ("SOFT", 1.3), ("FULL", 0.9)))
ims = []
for f in sorted(glob.glob(os.path.join(D, "m_*.raw"))):
    b = np.fromfile(f, np.float16); mp = mips(b[:M * M * 2].reshape(M, M, 2).astype(np.float32)[..., 0]); w = b[M * M * 2:].reshape(N, N, 4).astype(np.float32)
    c, h, d, wide, a = foam(mp, px); gy, gx = np.gradient(h, px); sl = (gx + gy) * 0.035; sh = np.clip(1.0 + 0.55 * sl, 0.55, 1.18) * (0.80 + 0.20 * ss(0.1, 0.9, h))
    dep = bil(w[..., 1], U, V); air = ss(0.02, 1.2, wide)[..., None]; sea = np.array([0.02, 0.13, 0.27]) * (1 - 0.75 * air) + np.array([0.13, 0.45, 0.55]) * 0.75 * air
    rock = np.clip(1 - dep / 0.35, 0, 1)[..., None]; base = sea * (1 - rock) + np.array([0.36, 0.25, 0.17]) * rock; white = np.array([0.88, 0.92, 0.94]) * sh[..., None]
    o = np.clip(base * (1 - c[..., None]) + white * c[..., None], 0, 1); ims.append(Image.fromarray((o ** (1 / 1.25) * 255).astype(np.uint8))); print(os.path.basename(f), "layers mean %.3f most %.1f, share under foam %.3f" % (d.mean(), d.max(), (c > 0.5).mean()))
n = min(len(ims), 3); r = (len(ims) + n - 1) // n; W = Image.new("RGB", (n * P, r * P))
for i, im in enumerate(ims): W.paste(im, ((i % n) * P, (i // n) * P))
W.save(out)

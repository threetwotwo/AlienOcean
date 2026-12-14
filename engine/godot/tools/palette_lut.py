#!/usr/bin/env python3
"""Palette-discipline LUT (style A refine, thread "Refine the Finding Nemo look", 12 Dec 2026; STYLE_AB.md A1-6).
Builds a 3-D colour LUT that pulls every colour's hue/chroma (a*, b*) a bounded step toward the target frame's palette (v7c,
32 k-means Lab centres, the same palette LC4 C2 scores against) and keeps L* (the value plan stays the owners' and look's).
Bounded on purpose (R3/R4): near misses (a few dE) join the palette; a far miss (wrong paint, wrong light) moves at most CAP dE and
still fails C2, so the fault stays visible to its owner. Output: an sRGB->sRGB table for Godot Environment.adjustment_color_correction
(tonemap.glsl: after tonemap + contrast/saturation, in sRGB, sampled at uvw = colour through an sRGB view), saved as an N*N x N PNG strip (slice b along x) + .npy.
Registered in TOOLS.md (palette_lut). Loaded in game shots by tools/coherence_shots.gd AO_COH_LUT=<out>.png.
usage: palette_lut.py build <target.png> <out_prefix> [--n 33 --s 0.6 --cap 8 --sigma 7]
       palette_lut.py apply <lut.npy> <in.png> <out.png>"""
import argparse
import numpy as np
from PIL import Image

M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
WP = np.array([0.95047, 1.0, 1.08883])


def to_lab(rgb):
    c = rgb / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    xyz = lin @ M.T / WP
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def to_rgb(lab):
    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], -1)
    xyz = np.where(f > 0.206893, f ** 3, (f - 16 / 116) / 7.787) * WP
    lin = np.clip(xyz @ np.linalg.inv(M).T, 0, 1)
    c = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)
    return np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8)


def palette(target, k=32):
    small = to_lab(np.asarray(Image.open(target).convert('RGB').resize((160, 90))).astype(float)).reshape(-1, 3)
    rng = np.random.default_rng(0); c = small[rng.choice(len(small), k, replace=False)].copy()
    for _ in range(25):
        lab = ((small[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        for j in range(k):
            if (lab == j).any(): c[j] = small[lab == j].mean(0)
    return c


def pull(lab, pal, s, cap, sigma, lw=0.5):
    x = lab.reshape(-1, 3)
    d2 = (lw * (x[:, None, 0] - pal[None, :, 0])) ** 2 + ((x[:, None, 1:] - pal[None, :, 1:]) ** 2).sum(-1)
    w = np.exp(-(d2 - d2.min(1, keepdims=True)) / (sigma * sigma))      # soft nearest: smooth LUT, no seams between palette cells
    tgt = (w[..., None] * pal[None, :, 1:]).sum(1) / w.sum(1, keepdims=True)
    dv = tgt - x[:, 1:]; m = np.linalg.norm(dv, axis=1, keepdims=True)
    step = np.minimum(s * m, cap) / np.maximum(m, 1e-6)
    out = x.copy(); out[:, 1:] += dv * step
    return out.reshape(lab.shape)


def build(a):
    pal = palette(a.target); n = a.n
    if a.warm_light:   # Gary 14 Dec "warmer sand, inviting, alive and soft": the target's light, low-chroma centres (lit sand) move to cream-gold
        lmin, da, db = (float(v) for v in a.warm_light.split(','))
        sel = (pal[:, 0] > lmin) & (np.hypot(pal[:, 1], pal[:, 2]) < 25.0)
        pal[sel, 1] += da; pal[sel, 2] += db
        print('warm_light: %d of %d centres moved by a* %+.1f b* %+.1f' % (sel.sum(), len(pal), da, db))
    g = (np.arange(n) + 0.5) / n * 255.0                                  # texel centres: Godot samples the LUT at uvw = colour, no half-texel offset
    r, gg, b = np.meshgrid(g, g, g, indexing='ij')                      # lut[r,g,b]
    rgb = np.stack([r, gg, b], -1)
    lab = to_lab(rgb.reshape(-1, 3)).reshape(n, n, n, 3)
    o = to_rgb(pull(lab, pal, a.s, a.cap, a.sigma).reshape(-1, 3)).reshape(n, n, n, 3).astype(np.float32)
    np.save(a.out + '.npy', o)
    # Godot strip: width n*n (slice index = blue, x = red), height n (y = green)
    strip = np.zeros((n, n * n, 3), np.uint8)
    for bi in range(n): strip[:, bi * n:(bi + 1) * n] = o[:, :, bi].transpose(1, 0, 2).astype(np.uint8)
    Image.fromarray(strip).save(a.out + '.png')
    smooth = max(float(np.abs(np.diff(o, axis=ax)).max()) for ax in range(3))
    print('LUT %s: n %d s %.2f cap %.1f sigma %.1f; largest neighbour step %.1f/255 (grid step %.1f)' % (a.out, n, a.s, a.cap, a.sigma, smooth, 255 / (n - 1)))


def apply(lut, img):
    n = lut.shape[0]; x = np.clip(img.astype(np.float32) / 255.0 * n - 0.5, 0, n - 1)   # as Godot: textureLod(lut, colour), clamp to edge
    i0 = np.clip(np.floor(x).astype(int), 0, n - 2); f = x - i0
    out = np.zeros(img.shape, np.float32)
    for dr in (0, 1):
        for dg in (0, 1):
            for db in (0, 1):
                w = (f[..., 0] if dr else 1 - f[..., 0]) * (f[..., 1] if dg else 1 - f[..., 1]) * (f[..., 2] if db else 1 - f[..., 2])
                out += w[..., None] * lut[i0[..., 0] + dr, i0[..., 1] + dg, i0[..., 2] + db]
    return np.clip(out + 0.5, 0, 255).astype(np.uint8)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); sp = ap.add_subparsers(dest='cmd', required=True)
    b = sp.add_parser('build'); b.add_argument('target'); b.add_argument('out')
    b.add_argument('--n', type=int, default=33); b.add_argument('--s', type=float, default=0.6)
    b.add_argument('--cap', type=float, default=8.0); b.add_argument('--sigma', type=float, default=7.0)
    b.add_argument('--warm_light', default='', help='Lmin,da,db: shift the light low-chroma palette centres (lit sand) by (a*, b*)')
    p = sp.add_parser('apply'); p.add_argument('lut'); p.add_argument('inp'); p.add_argument('outp')
    a = ap.parse_args()
    if a.cmd == 'build': build(a)
    else:
        Image.fromarray(apply(np.load(a.lut), np.asarray(Image.open(a.inp).convert('RGB')))).save(a.outp)

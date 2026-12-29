#!/usr/bin/env python3
"""Grow the Milky Way 0.4.0 (sky thread, 29 Dec 2026): the galaxy as it is built, seen from inside, instead of a painted stripe. GENTLE: soft light, no grain, few dust shapes, one bright half.

A disc of old gold stars with a bar and a round heart, four winding arms of young blue-white ones, thin dust along the arms' inner edges torn into threads. Every point of the strip looks out
through it, from near to far: stars add light, the dust in front takes it away, the blue first. So the dark lanes, the bright windows between them and the gold heart are not drawn, they come out.

0.2.0 had eight sheets of torn dust and star grain, after real photos. Gary, 29 Dec: "the new milky way might be too noisy. the old one looks more gentle." So 0.1.0's galaxy is back, with gentle(): the haze falls
off sooner (dark sky beside the band), a peach heart, rose edges, and nothing brighter than the map can hold (a cut red turned the heart green).

0.4.0 (round 4, "from good to 10/10"): the heart's two halves were equally bright, so neither led. layers(): one half leads and the other falls back, 0.2.0's near dust lies soft over the edges as a second depth, and the
band pales away from the heart, so it ends before the picture's corner.

Map: galactic longitude left to right (0 = the heart, in the middle; it grows to the LEFT, as seen from inside), latitude B_MAX .. -B_MAX top to bottom. Linear light, stored as sqrt.
Usage: python3 grow_milky_way.py OUT.png [--w 4096] [--steps 80] [--seed 7]   (3 min, 0.4.0: 20 s more)   also writes OUT.webp.bin = assets/sky/milky_way.webp.bin
"""
import argparse, math
import numpy as np
from numba import njit, prange
from PIL import Image

B_MAX = math.radians(42.0)
R0 = 8.0            # kpc from the heart to us

@njit(cache=True)
def h3(i, j, k, s):
    n = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791) ^ (s * 1640531527)
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return (n & 0xffffff) / 16777215.0

@njit(cache=True)
def vn(x, y, z, s):
    i = math.floor(x); j = math.floor(y); k = math.floor(z); fx = x - i; fy = y - j; fz = z - k
    fx = fx * fx * fx * (fx * (fx * 6 - 15) + 10); fy = fy * fy * fy * (fy * (fy * 6 - 15) + 10); fz = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
    i = int(i); j = int(j); k = int(k); r = 0.0
    for a in range(2):
        for b in range(2):
            for c in range(2):
                r += h3(i + a, j + b, k + c, s) * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
    return 2 * r - 1

@njit(cache=True)
def fbm(x, y, z, s, n, g):
    a = 1.0; r = 0.0; t = 0.0
    for o in range(n):
        r += a * vn(x, y, z, s + o); t += a; a *= g
        x, y, z = 1.93 * (0.8 * x - 0.6 * y) + 3.1, 1.93 * (0.6 * x + 0.8 * y) - 1.7, 1.97 * z + 5.3
    return r / t

@njit(cache=True)
def threads(x, y, z, s, n):      # dust: sheets and threads, 0 .. 1
    a = 1.0; r = 0.0; t = 0.0
    for o in range(n):
        v = 1.0 - abs(vn(x, y, z, s + o)) * 1.6; v = max(v, 0.0); r += a * v * v; t += a; a *= 0.58
        x, y, z = 2.03 * (0.8 * x - 0.6 * y) + 1.3, 2.03 * (0.6 * x + 0.8 * y) + 4.1, 2.07 * z - 2.9
    return r / t

@njit(cache=True)
def arm(R, th, shift):      # how close to a winding arm, 0 .. 1; pitch about 13 degrees
    p = 2.0 * (th - math.log(max(R, 0.3) / 3.6) / math.tan(math.radians(13.0)) + shift)
    c = 0.5 + 0.5 * math.cos(p)
    p2 = p + math.pi
    d = 0.5 + 0.5 * math.cos(p2)
    return c ** 5 + 0.7 * d ** 7

@njit(parallel=True, cache=True)
def grow(W, H, steps, seed, zsun):
    out = np.zeros((H, W, 3), np.float32); dustmap = np.zeros((H, W), np.float32)
    s0 = 0.06; s1 = 15.0; pix = 2 * math.pi / W; q = (s1 / s0) ** (1.0 / steps)
    for py in prange(H):
        b = B_MAX * (1.0 - 2.0 * (py + 0.5) / H)
        cb = math.cos(b); sb = math.sin(b)
        for px in range(W):
            l = math.pi * (1.0 - 2.0 * (px + 0.5) / W)
            dx = cb * math.cos(l); dy = cb * math.sin(l); dz = sb
            tr = 1.0; tg = 1.0; tb = 1.0; r = 0.0; g = 0.0; bl = 0.0; s = s0; tau = 0.0
            jit = h3(px, py, 1, seed)
            for i in range(steps):
                ds = s * (q - 1.0); m = s + ds * (0.5 + 0.5 * (jit - 0.5))
                x = R0 - m * dx; y = -m * dy; z = m * dz + zsun      # the heart at 0
                R = math.sqrt(x * x + y * y); th = math.atan2(y, x)
                az = abs(z); n0 = min(max(int(math.log(1.0 / (m * pix * 2.2 * 4.2)) / 0.7), 1), 5)
                if az < 2.2:
                    warp = 0.35 * fbm(x * 0.9, y * 0.9, z * 2.0, seed + 40, 2, 0.5)
                    A = arm(R, th + warp * 0.35, 0.55)
                    Ai = arm(R, th + warp * 0.35 + 0.16, 0.55)
                    clump = math.exp(1.5 * fbm(x * 1.7, y * 1.7, z * 3.0, seed + 3, min(n0, 4), 0.6))
                    cl2 = math.exp(1.1 * fbm(x * 0.8, y * 0.8, z * 2.2, seed + 5, 3, 0.55)); old = 0.62 * math.exp(-(R - R0) / 2.7) * math.exp(-az / 0.26) * cl2
                    ca = math.cos(0.45); sa = math.sin(0.45); bx = x * ca + y * sa; by = -x * sa + y * ca
                    rb = math.sqrt((bx / 1.9) ** 2 + (by / 0.85) ** 2 + (z / 0.75) ** 2)
                    heart = 60.0 * math.exp(-1.9 * rb)
                    young = 2.1 * math.exp(-(R - R0) / 3.4) * math.exp(-az / 0.15) * (0.10 + A) * clump if R > 2.4 else 0.0
                    halo = 0.006
                    # gas that glows where stars are born: small knots in the arms
                    kn = fbm(x * 4.2, y * 4.2, z * 7.0, seed + 11, min(n0, 3), 0.55)
                    gas = max(kn - 0.34, 0.0) * 90.0 * A * math.exp(-az / 0.07) * math.exp(-(R - R0) / 4.0) if R > 2.8 and m > 0.9 else 0.0
                    # dust: a thin sheet, thickest along the arms' inner edges, torn into threads
                    if az < 0.75:
                        n = min(max(int(math.log(1.0 / (m * pix * 2.2 * 2.6)) / 0.7), 1), 8)
                        tw = fbm(x * 3.7 - 2.0, y * 3.7, z * 6.0, seed + 70, 2, 0.5); zd = z - 0.07 * fbm(x * 0.9 + 3.0, y * 0.9, 0.0, seed + 60, 2, 0.5); ad = abs(zd); body = 0.5 + 0.5 * fbm(x * 1.9 + 7.0, y * 1.9, zd * 3.4, seed + 21, min(n, 3), 0.55)
                        th_ = threads(x * 2.6 + 0.8 * warp + 0.6 * tw, y * 2.6 - 0.5 * tw, zd * 5.4 + 0.5 * tw + 0.35 * x, seed + 31, n)
                        dust = 46.0 * math.exp(-ad / 0.085) * (0.22 + 0.95 * Ai) * math.exp(-(R - R0) / 6.5) * max(body - 0.36, 0.0) ** 1.3 * 3.4 * th_ ** 2.6 * 2.2
                        if R < 2.6: dust *= 0.35
                        if m < 0.4: dust *= (m / 0.4) ** 2
                    else: dust = 0.0
                    k = dust * ds; tau += k
                    ar = math.exp(-0.74 * k); ag = math.exp(-1.0 * k); ab = math.exp(-1.34 * k)
                    er = 1.16 * old + 1.30 * heart + 0.80 * young + 1.45 * gas + halo
                    eg = 1.00 * old + 1.00 * heart + 0.98 * young + 0.42 * gas + halo
                    eb = 0.76 * old + 0.62 * heart + 1.32 * young + 0.80 * gas + 1.1 * halo
                    mr = 0.5 * (1 + ar); mg = 0.5 * (1 + ag); mb = 0.5 * (1 + ab)
                    r += er * ds * tr * mr; g += eg * ds * tg * mg; bl += eb * ds * tb * mb
                    tr *= ar; tg *= ag; tb *= ab
                s *= q
            out[py, px, 0] = r; out[py, px, 1] = g; out[py, px, 2] = bl; dustmap[py, px] = tau
    return out, dustmap

def finish(im):
    """The heart is fifty times the arms' light; an eye sees them side by side. So the light is pressed together, and the colours are kept and cleared: gold heart, blue-lilac arms."""
    from scipy.ndimage import gaussian_filter
    Y = np.array([.2126, .7152, .0722]); im = np.stack([gaussian_filter(im[..., c], 0.7, mode=("nearest", "wrap")) for c in range(3)], -1)
    lum = im @ Y; ref = np.percentile(lum, 97); L = lum / ref; L = np.maximum(L - 0.75 * np.percentile(L, 8), 0) ** 1.2
    P = 1.55 * L / (1 + 0.6 * L)
    c = im / np.maximum(lum[..., None], 1e-6); c = c / np.array([1.16, 1.0, 0.74])       # what most stars give = white
    cool = np.array([0.76, 0.92, 1.46]); rose = np.array([1.08, 0.94, 1.12]); warm = np.array([1.14, 0.99, 0.70]); k = np.clip(np.log2(np.maximum(gaussian_filter(L, 3 * im.shape[1] / 1536, mode=("nearest", "wrap")), 1e-3) / 0.55) / 3.0, 0, 1)[..., None]
    c = np.maximum(1 + 1.35 * (c - (c @ Y)[..., None]) , 0.05) * np.where(k < .5, cool + (rose - cool) * 2 * k, rose + (warm - rose) * (2 * k - 1)); c /= (c @ Y)[..., None]
    return np.clip(np.sqrt(np.clip(c * P[..., None] / 2.2, 0, 1)) * 255 + .5, 0, 255).astype(np.uint8)

# ---- 0.2.0's dust, eight sheets near to far, torn at every size (its own noise: a little rougher)
SHEETS = np.array([0.14, 0.22, 0.36, 0.60, 1.0, 1.7, 2.8, 4.6])      # kpc
@njit(cache=True)
def rough(x, y, z, s, n, g):
    a = 1.0; r = 0.0; t = 0.0
    for o in range(n):
        r += a * vn(x, y, z, s + o); t += a; a *= g
        x, y, z = 1.93 * (0.8 * x - 0.6 * y) + 3.1, 1.93 * (0.6 * x + 0.8 * y) - 1.7, 1.93 * z + 5.3
    return r / t
@njit(cache=True)
def torn(x, y, z, s, n):
    a = 1.0; r = 0.0; t = 0.0
    for o in range(n):
        v = max(1.0 - abs(vn(x, y, z, s + o)) * 1.7, 0.0); r += a * v * v; t += a; a *= 0.6
        x, y, z = 2.03 * (0.8 * x - 0.6 * y) + 1.3, 2.03 * (0.6 * x + 0.8 * y) + 4.1, 2.03 * z - 2.9
    return r / t
@njit(parallel=True, cache=True)
def dust_sheets(W, H, sheets, seed):      # how much dust stands before each point of the band
    out = np.zeros((H, W), np.float32); pix = 2 * math.pi / W
    for py in prange(H):
        b = B_MAX * (1.0 - 2.0 * (py + 0.5) / H); cb = math.cos(b); dz = math.sin(b)
        for px in range(W):
            l = math.pi * (1.0 - 2.0 * (px + 0.5) / W); dx = cb * math.cos(l); dy = cb * math.sin(l); tau = 0.0
            for k in range(len(sheets)):      # clouds torn at every size. Near ones look big and stand high over the band, far ones are small and low
                D = sheets[k]; f = 5.2 * (D / 0.36) ** 0.62; thick = math.atan(0.052 / D) + 0.020
                z_ = (b + 0.030 * rough(dx * 3.0, dy * 3.0, 0.0, seed + 60 + k, 3, 0.5) * (1.0 + 0.5 / D)) / thick
                if abs(z_) > 4.5: continue
                R = math.sqrt((R0 - D * dx) ** 2 + (D * dy) ** 2); inner = math.exp(-(R - R0) / 5.0) * (1.0 if R > 2.4 else 0.3)
                sx = seed + 200 + 17 * k; n = min(max(int(math.log(1.0 / (pix * f * 1.6)) / 0.66), 2), 10); x = dx * f; y = dy * f; z = dz * f * 1.35
                w1 = rough(x * 0.8, y * 0.8, z * 0.8, sx + 1, 4, 0.55); w2 = rough(x * 0.8 + 9.0, y * 0.8, z * 0.8, sx + 2, 4, 0.55); w3 = rough(x * 0.8, y * 0.8 + 9.0, z * 0.8, sx + 3, 4, 0.55)
                x += 0.62 * w1; y += 0.62 * w2; z += 0.75 * w3
                c = rough(x, y, z, sx + 5, n, 0.60) + 0.55 * (torn(x * 1.5, y * 1.5, z * 1.5, sx + 9, min(n, 8)) - 0.42) + (0.03 if k < 3 else 0.20) - 0.13 * z_ * z_
                d = (0.22 if k < 3 else 0.36) * inner * math.exp(-0.25 * abs(z_)) * (math.exp(2.3 * math.tanh(2.35 * c)) - 0.80 if c > -0.04 else 0.0); t = min(max((D - 0.10) / 0.35, 0.0), 1.0)
                tau += max(d, 0.0) * (0.55 + 0.45 * t * t * (3 - 2 * t))
            out[py, px] = tau
    return out

def layers(a, tau, lead=0.62, dust=0.52, side=1):
    """Depth: soft near dust off the band, one half of the heart leads (side: 1 = the one over the lane), the band pales away from it. a = finish()'s picture, tau = dust_sheets, any size"""
    from scipy.ndimage import gaussian_filter
    H, W = a.shape[:2]; t = gaussian_filter(np.minimum(tau, 1.3), 1.7 * tau.shape[1] / 2048, mode=("nearest", "wrap")); t = np.asarray(Image.fromarray(t.astype(np.float32)).resize((W, H), Image.BICUBIC))
    b = np.degrees(B_MAX) * (1 - 2 * (np.arange(H) + .5) / H)[:, None]; l = 180 * (1 - 2 * (np.arange(W) + .5) / W)[None, :]
    def ss(p, q, x): u = np.clip((x - p) / (q - p), 0, 1); return u * u * (3 - 2 * u)
    f = np.exp(-dust * t * (0.25 + 0.75 * ss(2.0, 5.5, np.abs(b)))) * (1 - (1 - lead) * ss(-3.0, 5.0, side * b) * np.exp(-(l / 34.0) ** 2)) * (1 - 0.62 * ss(24.0, 78.0, np.abs(l)))
    return np.sqrt((a.astype(np.float32) / 255) ** 2 * f[..., None]) * 255

def gentle(a, haze=0.14, gold=0.72, hold=0.42):
    from scipy.ndimage import gaussian_filter
    L = (a.astype(np.float32) / 255) ** 2 * 2.2; Y = np.array([.2126, .7152, .0722], np.float32); y = L @ Y; soft = gaussian_filter(y, 22 * a.shape[1] / 4096, mode=("nearest", "wrap"))
    low = np.percentile(y, 20); y1 = np.maximum(y - 0.75 * low, 0.12 * y); y2 = y1 * (y1 / (y1 + haze)) ** .55 * 1.18
    c = L / np.maximum(y[..., None], 1e-5); k = np.clip((soft - 0.28) / 0.75, 0, 1); k = (k * k * (3 - 2 * k))[..., None]; m = np.clip((soft - 0.16) / 0.4, 0, 1)[..., None] * gold
    c = c * (1 - m) + (np.array([1.36, 0.84, 1.22]) * (1 - k) + np.array([1.72, 0.86, 0.44]) * k) * m; c /= (c @ Y)[..., None]
    w = hold * y2 * (0.55 + 0.8 * y2); y2 = (-0.55 + np.sqrt(0.3025 + 3.2 * w)) / 1.6      # (the sky's program lifts the bright parts: y (.55 + .8 y))
    o = np.sqrt(np.clip(c * y2[..., None] / 2.2, 0, 1)); return np.clip(o * 255 + np.random.default_rng(3).random(o.shape), 0, 255).astype(np.uint8)

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("out"); a.add_argument("--w", type=int, default=4096); a.add_argument("--steps", type=int, default=80); a.add_argument("--seed", type=int, default=7); a.add_argument("--raw", default="")
    a = a.parse_args(); W = a.w; H = int(round(W * (2 * B_MAX) / (2 * math.pi) / 4) * 4)
    import time; t = time.time(); im, tau = grow(W, H, a.steps, a.seed, 0.02)
    lum = im @ np.array([.2126, .7152, .0722]); print("%d x %d, %.0f s, light: middle %.3f, 99 %% %.3f, most %.3f; dust middle %.2f, 90 %% %.2f" % (W, H, time.time() - t, np.median(lum), np.percentile(lum, 99), lum.max(), np.median(tau), np.percentile(tau, 90)))
    if a.raw: np.save(a.raw, im)
    out = Image.fromarray(gentle(layers(finish(im), dust_sheets(2048, int(round(2048 * (2 * B_MAX) / (2 * math.pi) / 4) * 4), SHEETS, a.seed)))); out.save(a.out); out.save(a.out.rsplit(".", 1)[0] + ".webp.bin", "WEBP", quality=95)

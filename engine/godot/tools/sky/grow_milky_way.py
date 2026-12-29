#!/usr/bin/env python3
"""Grow the Milky Way 0.2.0 (sky thread, 29 Dec 2026): the galaxy as it is built, seen from inside, in layers, instead of a painted stripe.

Round 2, after real night photos (Gary: "check photo refs of things like patagonia night sky", "layers/"): plans/look/night_dec29/PHOTOS.md. The first one looked airbrushed. What the photos have and it lacked:
dust torn into ragged clouds at every size, near ones whose threads reach far out of the band; light that is grainy, because it is stars; small rose clouds with blue clusters in them; two side galaxies.

A disc of old gold stars with a round heart, four winding arms of young blue-white ones. Eight sheets of dust stand between us and it, near to far. Each piece of starlight is behind the sheets
nearer than it: they take it away, the blue first. So lanes, bright windows and brown rims are not drawn, they come out.

Map: galactic longitude left to right (0 = the heart, in the middle; it grows to the LEFT, as seen from inside), latitude B_MAX .. -B_MAX top to bottom. Linear light, stored as sqrt.
Usage: python3 grow_milky_way.py OUT.png [--w 6144] [--seed 7]      then: python3 -c "Image.open(OUT).save('milky_way.webp.bin', 'WEBP', quality=94)"
"""
import argparse, math, time
import numpy as np
from numba import njit, prange
from PIL import Image

B_MAX = math.radians(42.0)
R0 = 8.0            # kpc from the heart to us
SHEETS = np.array([0.14, 0.22, 0.36, 0.60, 1.0, 1.7, 2.8, 4.6])      # kpc
SIDE = [      # the two side galaxies: longitude, latitude, wide (degrees), how flat, turn, light, seed
    (-37.0, -27.5, 6.6, 0.50, 28.0, 1.0, 5), (-15.0, -33.0, 3.4, 0.62, -35.0, 0.72, 9)]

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
        x, y, z = 1.93 * (0.8 * x - 0.6 * y) + 3.1, 1.93 * (0.6 * x + 0.8 * y) - 1.7, 1.93 * z + 5.3
    return r / t

@njit(cache=True)
def threads(x, y, z, s, n):      # sheets and threads, 0 .. 1
    a = 1.0; r = 0.0; t = 0.0
    for o in range(n):
        v = max(1.0 - abs(vn(x, y, z, s + o)) * 1.7, 0.0); r += a * v * v; t += a; a *= 0.6
        x, y, z = 2.03 * (0.8 * x - 0.6 * y) + 1.3, 2.03 * (0.6 * x + 0.8 * y) + 4.1, 2.03 * z - 2.9
    return r / t

@njit(cache=True)
def arm(R, th, shift):      # how close to a winding arm, 0 .. 1; pitch about 13 degrees
    p = 2.0 * (th - math.log(max(R, 0.3) / 3.6) / math.tan(math.radians(13.0)) + shift)
    c = 0.5 + 0.5 * math.cos(p); d = 0.5 - 0.5 * math.cos(p)
    return c ** 5 + 0.7 * d ** 7

@njit(cache=True)
def stars_between(l, b, s0, s1, zsun, out):      # smooth starlight of one stretch of the way: old, heart, young
    cb = math.cos(b); sb = math.sin(b); cl = math.cos(l); sl = math.sin(l); n = 7; o = 0.0; h = 0.0; y_ = 0.0
    q = (s1 / s0) ** (1.0 / n); s = s0
    for i in range(n):
        ds = s * (q - 1); m = s + 0.5 * ds; x = R0 - m * cb * cl; y = -m * cb * sl; z = m * sb + zsun; R = math.sqrt(x * x + y * y); az = abs(z)
        o += ds * math.exp(-(R - R0) / 2.7) * (0.60 * math.exp(-az / 0.24) + 0.05 * math.exp(-az / 0.9))
        ca = math.cos(0.45); sa = math.sin(0.45); bx = x * ca + y * sa; by = -x * sa + y * ca
        h += ds * 52.0 * math.exp(-2.0 * math.sqrt((bx / 1.9) ** 2 + (by / 0.85) ** 2 + (z / 0.72) ** 2))
        if R > 2.2: y_ += ds * 2.0 * math.exp(-(R - R0) / 3.4) * math.exp(-az / 0.13) * (0.12 + arm(R, math.atan2(y, x), 0.55))
        s *= q
    out[0] = o; out[1] = h; out[2] = y_

@njit(parallel=True, cache=True)
def grow(W, H, sheets, seed, zsun, neb, side):
    light = np.zeros((H, W, 3), np.float32); gas = np.zeros((H, W, 3), np.float32); dustmap = np.zeros((H, W), np.float32); N = len(sheets); pix = 2 * math.pi / W
    for py in prange(H):
        b = B_MAX * (1.0 - 2.0 * (py + 0.5) / H); cb = math.cos(b); sb = math.sin(b); e = np.zeros(3)
        for px in range(W):
            l = math.pi * (1.0 - 2.0 * (px + 0.5) / W); dx = cb * math.cos(l); dy = cb * math.sin(l); dz = sb
            tau = 0.0; r = 0.0; g = 0.0; bl = 0.0; near = 0.04
            taus = 0.0
            # star clouds: the far light stands in heaps, each heap made of smaller ones
            heap = math.exp(0.85 * fbm(dx * 7.0, dy * 7.0, dz * 11.0, seed + 90, 7, 0.62)); heap2 = math.exp(1.25 * fbm(dx * 13.0 + 5.0, dy * 13.0, dz * 21.0, seed + 95, 7, 0.66))
            for k in range(N + 1):
                far = sheets[k] if k < N else 14.0
                stars_between(l, b, near, far, zsun, e); near = far
                tr = math.exp(-0.72 * tau); tg = math.exp(-1.0 * tau); tb = math.exp(-1.36 * tau); hp = heap if k > 3 else 1.0; h2 = heap2 if k > 3 else 1.0
                r += tr * (1.14 * e[0] * hp + 1.30 * e[1] * hp + 0.80 * e[2] * h2); g += tg * (1.00 * e[0] * hp + 1.00 * e[1] * hp + 0.98 * e[2] * h2); bl += tb * (0.80 * e[0] * hp + 0.60 * e[1] * hp + 1.36 * e[2] * h2)
                if k == 3: taus = tau
                if k == N: break
                # one sheet of dust: clouds torn at every size. Near ones look big and stand high over the band, far ones are small and low
                D = sheets[k]; f = 5.2 * (D / 0.36) ** 0.62; thick = math.atan(0.052 / D) + 0.020
                z_ = (b + 0.030 * fbm(dx * 3.0, dy * 3.0, 0.0, seed + 60 + k, 3, 0.5) * (1.0 + 0.5 / D)) / thick
                if abs(z_) > 4.5: continue
                R = math.sqrt((R0 - D * dx) ** 2 + (D * dy) ** 2); inner = math.exp(-(R - R0) / 5.0) * (1.0 if R > 2.4 else 0.3)
                sx = seed + 200 + 17 * k; n = min(max(int(math.log(1.0 / (pix * f * 1.6)) / 0.66), 2), 10)
                x = dx * f; y = dy * f; z = dz * f * 1.35
                w1 = fbm(x * 0.8, y * 0.8, z * 0.8, sx + 1, 4, 0.55); w2 = fbm(x * 0.8 + 9.0, y * 0.8, z * 0.8, sx + 2, 4, 0.55); w3 = fbm(x * 0.8, y * 0.8 + 9.0, z * 0.8, sx + 3, 4, 0.55)
                x += 0.62 * w1; y += 0.62 * w2; z += 0.75 * w3
                body = fbm(x, y, z, sx + 5, n, 0.60); th_ = threads(x * 1.5, y * 1.5, z * 1.5, sx + 9, min(n, 8))
                c = body + 0.55 * (th_ - 0.42) + (0.03 if k < 3 else 0.20) - 0.13 * z_ * z_
                d = (0.22 if k < 3 else 0.36) * inner * math.exp(-0.25 * abs(z_)) * (math.exp(2.3 * math.tanh(2.35 * c)) - 0.80 if c > -0.04 else 0.0)
                tau += max(d, 0.0) * (0.55 + 0.45 * smooth(0.10, 0.45, D))
            dustmap[py, px] = tau
            # rose clouds where stars are born, each with its own threads, and the blue stars that light it
            gr = 0.0; gg = 0.0; gb = 0.0
            for i in range(len(neb)):
                nl, nb, nw, ns, nk, nblue = neb[i]; u = l - nl
                if u > math.pi: u -= 2 * math.pi
                if u < -math.pi: u += 2 * math.pi
                u *= cb; v = b - nb
                if abs(u) > 2.2 * nw or abs(v) > 2.2 * nw: continue
                u /= nw; v /= nw; q1 = fbm(u * 1.3 + ns, v * 1.3, ns, seed + 400, 7, 0.60); q2 = threads(u * 1.6 + ns, v * 1.6, ns + 0.4 * q1, seed + 420, 7)
                rr = math.sqrt(u * u + v * v) + 0.55 * q1
                a = 2.3 * nk * math.exp(-2.6 * rr * rr) * (0.22 + 1.6 * q2 * q2 * q2) * math.exp(-0.40 * taus)
                gr += a; gg += 0.30 * a; gb += 0.52 * a
                a = nblue * nk * math.exp(-9.0 * ((u - 0.25) ** 2 + (v - 0.1) ** 2)) * (0.6 + 0.8 * q2); gr += 0.42 * a; gg += 0.62 * a; gb += 1.15 * a
            for i in range(len(side)):      # the side galaxies: an uneven bar in a haze of stars, a rose spot at its end
                nl, nb, nw, flat, turn, nk, ns = side[i]; u = (l - nl) * cb; v = b - nb
                if abs(u) > 2 * nw or abs(v) > 2 * nw: continue
                u /= nw; v /= nw; ct = math.cos(turn); st = math.sin(turn); u, v = u * ct + v * st, (v * ct - u * st) / flat
                q1 = fbm(u * 2.2 + ns, v * 2.2, ns, seed + 500, 7, 0.62); q2 = fbm(u * 5.0 + ns, v * 5.0, ns + 4.0, seed + 520, 6, 0.66); u += 0.22 * q1; v += 0.25 * fbm(u * 2.0, v * 2.0 + ns, ns, seed + 540, 4, 0.55)
                bar = math.exp(-(u * 2.4) ** 2 - (v * 4.6) ** 2); haze = math.exp(-2.9 * (u * u + v * v) ** 0.75)
                a = nk * (0.52 * bar + 0.34 * haze * math.exp(2.2 * q1)) * math.exp(1.5 * q2); gr += 0.92 * a; gg += 0.98 * a; gb += 1.22 * a
                a = nk * 0.9 * math.exp(-90.0 * ((u - 0.30) ** 2 + (v * flat - 0.13) ** 2)) + nk * 0.4 * math.exp(-260.0 * ((u + 0.22) ** 2 + (v * flat + 0.10) ** 2)); gr += a; gg += 0.36 * a; gb += 0.62 * a
            gas[py, px, 0] = gr; gas[py, px, 1] = gg; gas[py, px, 2] = gb
            light[py, px, 0] = r; light[py, px, 1] = g; light[py, px, 2] = bl
    return light, gas, dustmap

@njit(cache=True)
def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)

def clouds_of_gas(rng, n):      # where stars are born: near the plane, more of them toward the heart's side, few big, many small
    out = []
    for i in range(n):
        l = rng.normal(0, 55) if rng.random() < .75 else rng.uniform(-180, 180); b = rng.normal(0, 1.7); w = min(0.36 * (1 - rng.random()) ** -0.66, 2.8); out.append((math.radians(l), math.radians(b * (1 + .25 * w)), math.radians(w), rng.uniform(0, 90), rng.uniform(.5, 1.25) * (1.1 if w < .8 else .7), rng.uniform(.2, .8)))
    return np.array(out)

def finish(light, gas, seed):
    """The heart is fifty times the arms' light; an eye sees them side by side. So the light is pressed together, and the colours are kept and cleared: gold heart, pearl and blue-lilac arms, brown rims."""
    from scipy.ndimage import gaussian_filter
    Y = np.array([.2126, .7152, .0722]); W = light.shape[1]; rng = np.random.default_rng(seed)
    blur = lambda a, s: gaussian_filter(a, s, mode=("nearest", "wrap"))
    lum = light @ Y; ref = np.percentile(lum, 97); L = lum / ref; fl = np.percentile(L, 30); L = 0.5 * (L - fl + np.sqrt((L - fl) ** 2 + (0.35 * fl) ** 2)) ** 1.0; L = 1.12 * L ** 1.42
    P = 1.55 * L / (1 + 0.62 * L)
    # it is stars: grain of two sizes, stronger where few of them make the light
    grain = blur(rng.standard_normal(L.shape), 0.62) * 2.2; g2 = blur(rng.standard_normal(L.shape), 1.5) * 5.2; P = P * np.exp((0.19 * grain + 0.10 * g2) - 0.02)
    spark = blur((rng.random(L.shape) > 1 - 0.012 * np.clip(L, 0, 1.4)).astype(np.float32) * rng.pareto(2.2, L.shape).clip(0, 6), 0.55) * 1.5; P = P + 0.32 * spark * np.clip(L, 0.05, 1) ** .5
    c = light / np.maximum(lum[..., None], 1e-6); c = c / np.array([1.13, 1.0, 0.80])       # what most stars give = white
    cool = np.array([0.86, 0.92, 1.36]); rose = np.array([1.07, 0.95, 1.10]); warm = np.array([1.13, 0.98, 0.84]); k = np.clip(np.log2(np.maximum(blur(L, 2.2 * W / 1536), 1e-3) / 0.40) / 3.0, 0, 1)[..., None]
    c = np.maximum(1 + 1.25 * (c - (c @ Y)[..., None]), 0.05) * np.where(k < .5, cool + (rose - cool) * 2 * k, rose + (warm - rose) * (2 * k - 1)); c /= (c @ Y)[..., None]
    out = c * P[..., None] + 0.85 * gas * np.exp(0.20 * grain)[..., None]
    return np.clip(np.sqrt(np.clip(out / 2.2, 0, 1)) * 255 + rng.random(out.shape), 0, 255).astype(np.uint8)

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("out"); a.add_argument("--w", type=int, default=6144); a.add_argument("--seed", type=int, default=7)
    a = a.parse_args(); W = a.w; H = int(round(W * (2 * B_MAX) / (2 * math.pi) / 4) * 4); t = time.time(); rng = np.random.default_rng(a.seed + 1)
    side = np.array([(math.radians(l), math.radians(b), math.radians(w), f, math.radians(tu), k, s) for l, b, w, f, tu, k, s in SIDE])
    light, gas, tau = grow(W, H, SHEETS, a.seed, 0.02, clouds_of_gas(rng, 64), side)
    print("%d x %d, %.0f s; dust middle %.2f, 90 %% %.2f" % (W, H, time.time() - t, np.median(tau), np.percentile(tau, 90)))
    Image.fromarray(finish(light, gas, a.seed)).save(a.out)

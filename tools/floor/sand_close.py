#!/usr/bin/env python3
"""The sand's close relief, one tile for every place (1 Jan 2027, thread "Make sand look real up close").

Between the grain (a tile of 17 mm) and the built ripples (16 cm and up) the sand had no form at all, so from an arm's length it was a smooth sheet.
This grows what lies between, in the order it happens on a sea bed, on a square that meets itself at its edges:
  1. small wave ripples, 6 to 8 cm, from an anisotropic Swift-Hohenberg flow: crests wander, fork and end by themselves;
  2. life works the sand over: hundreds of small mounds and funnels, one after the other, each rubbed down by all that comes later
     (loose sand creeps downhill: diffusion), so most are soft and old and a few are fresh.
     Nothing in it may be an eye-catcher: one clear snail's furrow would be met again every 1.6 m;
  3. coarse bits roll into the hollows.
Writes RGBA, 8 bits: R, G = slope along x and y (0.5 = level, full scale = SLOPE), B = height over what lies within a hand's width (HEIGHT metres from black to white), A = coarse bits gathered 0..1.
Usage: python3 tools/floor/sand_close.py [out.png] [--seed 7]      (40 s; the numbers it prints are in sand_close.gdshaderinc)
"""
import argparse, os
import numpy as np
from PIL import Image

N = 1024; SIZE = 1.6; SLOPE = 0.6; HEIGHT = 0.016      # dots, metres a side, full scale of a slope, full scale of the height
HERE = os.path.dirname(os.path.abspath(__file__))


def grow(seed=7, n=N, size=SIZE):
    r = np.random.default_rng(seed); cell = size / n
    k = 2 * np.pi * np.fft.fftfreq(n, cell); kx, ky = np.meshgrid(k, k[:n // 2 + 1]); kx, ky = np.meshgrid(k[:n // 2 + 1], k); k2 = kx * kx + ky * ky
    ff = np.fft.rfft2; fi = lambda q: np.fft.irfft2(q, s=(n, n))
    soft = lambda a, m: fi(ff(a) * np.exp(-0.5 * k2 * m * m))
    field = lambda m: (lambda a: (a - a.mean()) / a.std())(soft(r.standard_normal((n, n)), m))
    # 1. ripples: u grows at the wave length LAM, best across the current (x here), held by -u^3
    lam = 0.072; k0 = 2 * np.pi / lam; u = 0.1 * r.standard_normal((n, n)); dt = 0.5
    lin = 0.35 - ((k2 / k0 ** 2 - 1) ** 2) * 1.6 - 0.55 * (ky / k0) ** 2
    for _ in range(260):
        u = fi((ff(u + dt * (0.45 * u * u - u ** 3))) / (1 - dt * np.minimum(lin, 0.35)))
    u = soft(u, 0.002); u = (u - u.mean()) / u.std(); u = np.exp(0.55 * u); u = (u - u.mean()) / u.std()      # waves leave sharp crests and round troughs
    where = 1 / (1 + np.exp(-2.6 * (field(0.16) + 0.3)))      # ripples stand in patches, life has flattened the rest
    h = 0.0034 * u * where
    # 2. life
    y, x = np.mgrid[0:n, 0:n] * cell
    def at(cx, cy):
        return (x - cx + size / 2) % size - size / 2, (y - cy + size / 2) % size - size / 2
    ages = 9; per = 26
    for age in range(ages):
        for _ in range(per):
            cx, cy = r.uniform(0, size, 2); dx, dy = at(cx, cy); a = r.uniform(0, np.pi); e = r.uniform(0.75, 1.0)
            d = np.hypot((dx * np.cos(a) + dy * np.sin(a)) * e, (-dx * np.sin(a) + dy * np.cos(a)) / e)
            w = 0.010 * np.exp(r.normal(0.35, 0.45)); q = r.random()
            if q < 0.58: h += 0.26 * w * np.exp(-(d / (1.25 * w)) ** 2)                                             # a mound
            else: h += -0.20 * w * np.exp(-(d / (0.9 * w)) ** 2) + 0.05 * w * np.exp(-((d - 1.9 * w) / (0.7 * w)) ** 2)      # a funnel and the sand thrown out of it
        h = soft(h, 0.0048 if age < ages - 1 else 0.0024)
    h += 0.00040 * field(0.007) + 0.0008 * field(0.055)      # the unevenness of sand that has been moved by hand-wide eddies
    # 3. coarse bits: in hollows of hand width
    low = soft(h, 0.006) - soft(h, 0.045); low = -low / low.std()
    much = 1 / (1 + np.exp(-2.0 * (low - 0.7 + 0.5 * field(0.03)))); g = field(0.0016)
    bits = np.clip((g - 1.9 + 1.7 * much) / 0.5, 0, 1)      # single bits, 3 to 6 mm, as many as roll there; from afar they are a tint
    h += 0.0005 * soft(bits, 0.0012)
    fine = field(0.0017); h += 0.00013 * fine      # what single grains leave, so that the nearest sand is not wax
    h -= h.mean(); f = ff(h)
    return h - 0.9 * soft(h, 0.035) + 0.00016 * fine, fi(1j * kx * f), fi(1j * ky * f), bits


def main():
    a = argparse.ArgumentParser(); a.add_argument('out', nargs='?', default=os.path.join(HERE, '../../engine/godot/look/sand_close.png')); a.add_argument('--seed', type=int, default=7); o = a.parse_args()
    h, sx, sy, bits = grow(o.seed)
    b = lambda v: np.clip(np.round(v * 255), 0, 255).astype(np.uint8)
    im = np.dstack([b(0.5 + 0.5 * sx / SLOPE), b(0.5 + 0.5 * sy / SLOPE), b(0.5 + h / HEIGHT), b(bits)])
    Image.fromarray(im, 'RGBA').save(o.out, optimize=True)
    s = np.hypot(sx, sy); print('height %.1f to %.1f mm, spread %.2f mm; slope spread %.3f, 99th %.3f, clipped %.5f; coarse %.2f; %d kB' % (h.min() * 1e3, h.max() * 1e3, h.std() * 1e3, s.std(), np.percentile(s, 99), (s > SLOPE).mean(), bits.mean(), os.path.getsize(o.out) / 1000))


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""The sand's close relief, one tile for every place (1 Jan 2027, thread "Make sand look real up close").

Between the grain (a tile of 17 mm) and the built ripples (16 cm and up) the sand had no form at all, so from an arm's length it was a smooth sheet.
This grows what lies between on a square that meets itself at its edges. Shaped after photos of shallow Bahamas sand (James St. John, CC BY 2.0; links: project files plans/sand/close_jan1/PHOTOS.md):
  1. life first: soft old mounds and funnels (loose sand creeps downhill: diffusion). Nothing in it may be an eye-catcher: one clear snail's furrow would be met again every 1.6 m;
  2. wave ripples, LAM apart, over it: an anisotropic Swift-Hohenberg flow says where the crests run, wander, fork and end; the swell gives them their form: THIN SHARP CRESTS, WIDE ROUND TROUGHS;
  3. a weaker swell across it leaves small ripples like the rungs of a ladder, only down in the troughs, gone at the crests;
  4. the swell sorts the sand: coarse, darker bits stay ON THE CRESTS, pale fine sand lies in the troughs.
Writes RGBA, 8 bits: R, G = slope along x and y (0.5 = level, full scale = SLOPE), B = height over what lies within a hand's width (HEIGHT metres from black to white), A = coarse bits gathered 0..1.
Usage: python3 tools/floor/sand_close.py [out.png] [--seed 7]      (its numbers stand in look/sand_close.gdshaderinc)
"""
import argparse, os
import numpy as np
from PIL import Image
from scipy.ndimage import label

N = 1024; SIZE = 1.6; SLOPE = 0.6; HEIGHT = 0.016      # dots, metres a side, full scale of a slope, full scale of the height
HERE = os.path.dirname(os.path.abspath(__file__))


def grow(seed=7, n=N, size=SIZE):
    r = np.random.default_rng(seed); cell = size / n
    k = 2 * np.pi * np.fft.fftfreq(n, cell); kx, ky = np.meshgrid(k, k[:n // 2 + 1]); kx, ky = np.meshgrid(k[:n // 2 + 1], k); k2 = kx * kx + ky * ky
    ff = np.fft.rfft2; fi = lambda q: np.fft.irfft2(q, s=(n, n))
    soft = lambda a, m: fi(ff(a) * np.exp(-0.5 * k2 * m * m))
    field = lambda m: (lambda a: (a - a.mean()) / a.std())(soft(r.standard_normal((n, n)), m))
    def waves(lam, ax, way, steps, straight):
        """Where crests run: a flow that grows waves LAM long, best with their crests across `way` (0 = x, 1 = y). Gives the phase (0 = trough, +-pi = crest) and how whole the wave is there (0 at a fork)."""
        k0 = 2 * np.pi / lam; u = 0.1 * r.standard_normal((n, n)); dt = 0.5; kq, kw = (ky, kx) if way == 0 else (kx, ky)
        lin = 0.35 - ((k2 / k0 ** 2 - 1) ** 2) * ax - straight * (kq / k0) ** 2
        for _ in range(steps): u = fi((ff(u - dt * u ** 3)) / (1 - dt * np.minimum(lin, 0.35)))
        q = np.fft.fft2(u); K = k if way == 0 else k[:, None]; w = np.fft.ifft2(q * (K > 0) * 2)      # the wave and its quarter step behind: its phase
        m = np.abs(w); return np.angle(w), np.clip(m / np.median(m), 0, 1)
    def crested(p, whole, sharp):
        """A trough round as a bowl up to a crest; the crest is a few grains wide. 0..1"""
        d = np.abs(p) / np.pi; return (d ** 2 * (1 - sharp) + sharp * d ** 3.2) * whole + 0.38 * (1 - whole)
    y, x = np.mgrid[0:n, 0:n] * cell
    def at(cx, cy):
        return (x - cx + size / 2) % size - size / 2, (y - cy + size / 2) % size - size / 2
    # 1. life
    h = np.zeros((n, n)); ages = 9; per = 26
    for age in range(ages):
        for _ in range(per):
            cx, cy = r.uniform(0, size, 2); dx, dy = at(cx, cy); a = r.uniform(0, np.pi); e = r.uniform(0.75, 1.0)
            d = np.hypot((dx * np.cos(a) + dy * np.sin(a)) * e, (-dx * np.sin(a) + dy * np.cos(a)) / e)
            w = 0.010 * np.exp(r.normal(0.35, 0.45)); q = r.random()
            if q < 0.58: h += 0.26 * w * np.exp(-(d / (1.25 * w)) ** 2)                                             # a mound
            else: h += -0.20 * w * np.exp(-(d / (0.9 * w)) ** 2) + 0.05 * w * np.exp(-((d - 1.9 * w) / (0.7 * w)) ** 2)      # a funnel and the sand thrown out of it
        h = soft(h, 0.0048)
    # 2. the swell's ripples: whole nearly everywhere, lower where life has been at them
    lam = 0.10; p, whole = waves(lam, 0.9, 0, 110, 0.22)
    bend = 0.9 * field(0.11); p = np.angle(np.exp(1j * (p + bend)))      # no swell comes from one side alone: crests wander
    up = crested(p, whole, 0.45) * (1 + 0.22 * field(0.08)); stand = 1 / (1 + np.exp(-2.4 * (field(0.17) + 0.75)))
    # 3. the rungs between them
    p2, whole2 = waves(0.036, 1.2, 1, 140, 0.35)
    own, many = label(np.abs(p) < 0.86 * np.pi);
    for a, b in [(own[0], own[-1]), (own[:, 0], own[:, -1])]:      # a trough that leaves at one edge comes in at the other
        for i, j in set(zip(a[(a > 0) & (b > 0)], b[(a > 0) & (b > 0)])): own[own == j] = i
    p2 = np.angle(np.exp(1j * (p2 + r.uniform(0, 2 * np.pi, many + 1)[own] + 0.7 * field(0.05))))      # each trough has rungs of its own
    down = np.clip(1 - (np.abs(p) / np.pi / 0.72) ** 2, 0, 1) * whole; rung = 1 / (1 + np.exp(-3.0 * (field(0.15) - 0.75)))
    h = h * (1 - 0.65 * stand) + 0.0115 * stand * up + 0.0026 * crested(p2, whole2, 0.5) * down * rung
    h = soft(h, 0.0016) + 0.00030 * field(0.007) + 0.0008 * field(0.055)      # the unevenness of sand that has been moved by hand-wide eddies
    # 4. coarse bits: on the crests, few elsewhere
    top = np.clip((np.abs(p) / np.pi - 0.55) / 0.35, 0, 1) * whole * stand; much = np.clip(0.04 + 0.7 * top + 0.12 * field(0.03), 0, 1); g = field(0.0016)
    bits = np.clip((g - 2.1 + 1.9 * much) / 0.5, 0, 1)      # single bits, 3 to 6 mm, as many as the swell left there; from afar they are a tint
    h += 0.0005 * soft(bits, 0.0012)
    fine = field(0.0017); h += 0.00013 * fine      # what single grains leave, so that the nearest sand is not wax
    h -= h.mean(); f = ff(h)
    return h - soft(h, 0.06) + 0.00016 * fine, fi(1j * kx * f), fi(1j * ky * f), bits


def main():
    a = argparse.ArgumentParser(); a.add_argument('out', nargs='?', default=os.path.join(HERE, '../../engine/godot/look/sand_close.png')); a.add_argument('--seed', type=int, default=7); o = a.parse_args()
    h, sx, sy, bits = grow(o.seed)
    b = lambda v: np.clip(np.round(v * 255), 0, 255).astype(np.uint8)
    im = np.dstack([b(0.5 + 0.5 * sx / SLOPE), b(0.5 + 0.5 * sy / SLOPE), b(0.5 + h / HEIGHT), b(bits)])
    Image.fromarray(im, 'RGBA').save(o.out, optimize=True)
    s = np.hypot(sx, sy); print('height %.1f to %.1f mm, spread %.2f mm; slope spread %.3f, 99th %.3f, clipped %.5f; coarse %.2f; %d kB' % (h.min() * 1e3, h.max() * 1e3, h.std() * 1e3, s.std(), np.percentile(s, 99), (s > SLOPE).mean(), bits.mean(), os.path.getsize(o.out) / 1000))


if __name__ == '__main__': main()

"""A species read by eye off ONE sharp, flat, side-on photo: the photo squared to the fish's own frame, a grid to read places off, colours, and the few shapes a reader needs.

  python -m species_tracer.one_photo square PHOTO sx sy tx ty OUT.png [px a length]      # the snout's pixel and the tail root's -> snout (0, 0), tail root (1, 0), y up
  python -m species_tracer.one_photo crop OUT.png x0 x1 y0 y1 CROP.png [enlarge]         # a piece of it under a grid each 0.05, its numbers on it
  python -m species_tracer.one_photo lab OUT.png x,y x,y ...                             # Lab there, the middle of a patch 0.01 wide

What is read goes into living/<species>.json (living.py; marks_seen, fins_seen, ground_tone: read_coat.py), then `read_coat hand`. line() and patch() below write its marks.
25 Dec 2026: four species read this way held up at once where the blend of many photos (read_coat.skin) had lost their stripes. Photos under a non-commercial licence are for
measuring only: none of these pictures goes into the repo, the game or a page."""
import sys
import numpy as np
from PIL import Image, ImageDraw
from .living import smooth

FRAME = (-0.06, 1.32, -0.5, 0.5)      # x from, to, y from, to that a squared photo shows


def square(photo, snout, tail, K=1400):
    """the photo turned, scaled and, where the fish looks right, mirrored into its own frame; K px a length"""
    im = Image.open(photo).convert('RGB'); s, d = np.asarray(snout, float), np.asarray(tail, float) - np.asarray(snout, float); L = float(np.hypot(*d)); u = d / L; v = np.array([u[1], -u[0]]); v = v if v[1] < 0 else -v
    x0, x1, y0, y1 = FRAME; a = L / K; o = s + x0 * L * u + y1 * L * v
    return im.transform((int((x1 - x0) * K), int((y1 - y0) * K)), Image.AFFINE, (u[0] * a, -v[0] * a, o[0], u[1] * a, -v[1] * a, o[1]), Image.BICUBIC), L


def scale(im): return im.width / (FRAME[1] - FRAME[0])


def crop(im, x0, x1, y0, y1, by=2.0, step=0.05):
    """a piece of a squared photo, enlarged, under a grid whose lines carry their numbers"""
    K = scale(im); px = lambda x: (x - FRAME[0]) * K; py = lambda y: (FRAME[3] - y) * K; c = im.crop(tuple(int(round(v)) for v in (px(x0), py(y1), px(x1), py(y0)))); c = c.resize((int(c.width * by), int(c.height * by)), Image.BICUBIC); d = ImageDraw.Draw(c)
    for n in range(int(np.ceil(x0 / step - 1e-6)), int(x1 / step + 1e-6) + 1): X = (n * step - x0) * K * by; d.line((X, 0, X, c.height), fill=(0, 160, 255)); d.text((X + 3, 3), f'{n * step:.2f}', fill=(255, 0, 0))
    for n in range(int(np.ceil(y0 / step - 1e-6)), int(np.floor(y1 / step + 1e-6)) + 1): Y = (y1 - n * step) * K * by; d.line((0, Y, c.width, Y), fill=(0, 160, 255)); d.text((3, Y + 3), f'{n * step:.2f}', fill=(255, 0, 0))
    return c


def lab(im, x, y, r=0.005):
    """the colour at a place, the middle of a patch 2 r wide"""
    from creature_maker import ao_style; from creature_maker.record import srgb_to_lin
    K = scale(im); j, i = (x - FRAME[0]) * K, (FRAME[3] - y) * K; q = np.asarray(im.crop((int(j - r * K), int(i - r * K), int(j + r * K) + 1, int(i + r * K) + 1)), float).reshape(-1, 3) / 255
    return np.round(ao_style.lab(np.asarray(srgb_to_lin(np.median(q, 0)))), 1).tolist()


_out = lambda P: [[round(float(a), 4), round(float(b), 4)] for a, b in P]


def line(P, w):
    """a stripe along the points P, w wide (or widths from its start to its end) -> a closed outline for marks_seen"""
    from scipy.interpolate import PchipInterpolator
    P = np.asarray(P, float); q = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; P = PchipInterpolator(q, P)(np.linspace(0, q[-1], 3 * len(P))); t = np.linspace(0, 1, len(P)); w = np.interp(t, np.linspace(0, 1, np.size(w)), np.atleast_1d(w)) if np.size(w) > 1 else np.full(len(P), float(w))
    d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n = np.c_[-d[:, 1], d[:, 0]] * w[:, None] / 2; return _out(np.r_[P + n, (P - n)[::-1]])


def patch(P, corners=()):
    """a closed patch through the points P, one clean curve but at the corners (their numbers in P)"""
    return _out(smooth([*map(list, P), list(P[0])], 4 * len(P), [i for i in corners if i])[:-1])


CLICK, CORNER = 0.0022, 55.0      # NUM: how far off (share of the length) a reader's click is; a turn sharper than this (degrees, over the points beside it) is meant


def calm(O, click=CLICK, corner=CORNER):
    """an outline read point by point -> one calm curve but at its corners: a band's edge on a living fish sweeps, and straight pieces between clicks show as facets on a close fish"""
    from scipy.interpolate import UnivariateSpline, splprep, splev
    P = np.asarray(O, float); P = P[np.r_[True, np.linalg.norm(np.diff(P, axis=0), axis=1) > 1e-6]]; P = P[:-1] if np.allclose(P[0], P[-1]) else P; n = len(P)
    if n < 6: return _out(P)
    a, b = P - np.roll(P, 1, 0), np.roll(P, -1, 0) - P; turn = np.degrees(np.abs(np.arctan2(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0], (a * b).sum(1)))); C = np.nonzero(turn > corner)[0]
    if not len(C): t, _ = splprep(np.r_[P, P[:1]].T, s=n * click ** 2, per=1); return _out(np.c_[tuple(splev(np.linspace(0, 1, 4 * n, endpoint=False), t))])
    out = []
    for i, c in enumerate(C):
        e = C[(i + 1) % len(C)]; q = P[np.arange(c, e + (0 if e > c else n) + 1) % n]; t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        if len(q) > 3: w = np.ones(len(q)); w[[0, -1]] = 50; s = np.linspace(0, t[-1], 4 * len(q)); q = np.c_[tuple(UnivariateSpline(t, q[:, k], w=w, k=3, s=len(q) * click ** 2)(s) for k in (0, 1))]
        out.append(q[:-1])
    return _out(np.concatenate(out))


def spot(x, y, r, tall=1.25):
    a = np.linspace(0, 2 * np.pi, 12, endpoint=False); return _out(np.c_[x + r * np.cos(a), y + tall * r * np.sin(a)])


def main(a):
    if a[0] == 'square': im, L = square(a[1], (float(a[2]), float(a[3])), (float(a[4]), float(a[5])), int(a[7]) if len(a) > 7 else 1400); im.save(a[6]); print(f'{L:.0f} px a length'); return 0
    im = Image.open(a[1]).convert('RGB')
    if a[0] == 'crop': crop(im, *map(float, a[2:6]), float(a[7]) if len(a) > 7 else 2.0).save(a[6]); return 0
    if a[0] == 'lab':
        for q in a[2:]: x, y = map(float, q.split(',')); print(q, lab(im, x, y))
        return 0
    return 2


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))

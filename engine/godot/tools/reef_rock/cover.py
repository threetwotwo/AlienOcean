#!/usr/bin/env python3
"""cover.py 0.4.0 (reef rock, 25 Dec 2026): the living cover of a reef stone, up to two centimetres high. In a living reef no lit stone is bare: whatever finds
room settles, the kinds push against each other until they close, and stone shows only where the light does not come. (Gary, 25 Dec: "the scene/assets look
unfinished. Compared to a movie still"; the film stills show the same: no bare rock anywhere.)
  near()    the corals that stand on a stone, read from the place's own scene.json: which family each belongs to, where its foot is, how wide it is.
  Field     who holds the ground: every coral seeds its own family round itself; far from any, two quiet kinds share it in wide territories.
  lie()     what lies at a point: a colony a foot or two wide, with a thick round lip of its own where it meets its neighbour, made of round bodies of one
            size, packed, light on top. (Two critics, 24 Dec: film cover is always an organism one can name, never a lumpy surface. 0.1 gave every body
            a hard seam, a lizard's skin; 0.2 let everything run into everything, mud; 0.3 gave every colony a colour of its own, cracked tiles.) One colour
            rules a face; cushions a hand or two wide carry the light, the bodies sit on them.
  mounds()  the same cover's body, swelling out of the stone's own shape: the outline is cushions too, 5 cm out or in at most.
  paint()   deep in the seams, full on the body, pale on the crown where the light falls; darker round a coral's foot, where the two touch.
What stands up (3 to 10 cm) is the reef's low carpet, pieces of their own; the shape of the stone and the seats on it do not change.
"""
import json, math, os, re, struct
import numpy as np
from numba import njit, prange
import grid as G
from grid import vnoise, _h
from scipy.ndimage import gaussian_filter
from kin import family

# crown, body, seam (sRGB bytes): the corals' own hues, a step darker and quieter than they are, so the corals lead
FAMILY = {'rose': ((190, 140, 148), (150, 104, 118), (84, 50, 68)), 'violet': ((160, 150, 200), (116, 106, 162), (58, 52, 98)), 'green': ((140, 188, 150), (82, 130, 113), (44, 78, 78)),
          'gold': ((200, 180, 114), (146, 128, 82), (82, 68, 48)), 'olive': ((158, 168, 122), (116, 128, 90), (58, 70, 56)), 'mauve': ((188, 158, 174), (146, 118, 142), (80, 62, 92))}
NAMES = list(FAMILY); QUIET = (NAMES.index('olive'), NAMES.index('mauve'))


def lin(c): c = np.asarray(c, float) / 255; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def near(scene, root, piece, was='', scene_=None):
    """(n, 5): foot x, y, z in the piece's own frame (z up), half width (m), family."""
    s = scene_ or json.load(open(scene)); at = [np.array(q['at']).reshape(3, 4) for q in s['stones'] if q['piece'] in (piece, was)]; out = []
    if not at: raise SystemExit(piece + ' is not in ' + scene)
    at = [max(at, key=lambda A: np.linalg.norm(A[:, 0]))]   # a stone that stands in several places: its own map is the largest one's, the others wear a coat (`coats`)
    for r in s['reef']:
        k = family(r['file'])
        if k is None: continue
        b = open(os.path.join(root, r['file']), 'rb').read(); j = json.loads(b[20:20 + struct.unpack('<I', b[12:16])[0]]); lo, hi = (np.array([j['accessors'][p['attributes']['POSITION']][e] for m in j['meshes'] for p in m['primitives']]) for e in ('min', 'max')); w = 0.25 * float((hi.max(0) - lo.min(0))[[0, 2]].sum())
        out += [[*(np.linalg.inv(A[:, :3]) @ (q[:, 3] - A[:, 3])), w * np.linalg.norm(q[:, 0]) / np.linalg.norm(A[:, 0]), NAMES.index(k)] for q in (np.array(v).reshape(3, 4) for v in r['at']) for A in at]
    return np.array(out)


def one(C, fam):
    """The whole stone in the colour of one family (record key `one`), whatever stands on it."""
    if fam: C = C.copy(); C[:, 4] = NAMES.index(fam)
    return C


@njit(parallel=True, cache=True, fastmath=True)
def _hold(C, lo, h, n, nf, seed, broad, reach):
    """How strongly each family holds each block of space."""
    W = np.zeros((n[0], n[1], n[2], nf), np.float32)
    for i in prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h
                for q in range(len(C)):
                    r = C[q, 3]; d = math.sqrt((x - C[q, 0]) ** 2 + (y - C[q, 1]) ** 2 + (z - C[q, 2]) ** 2) / (reach * (0.35 + 1.1 * r))
                    if d < 3: W[i, j, k, int(C[q, 4])] += (0.15 + r) * math.exp(-d * d)
                a = vnoise(x / broad, y / broad, z / broad, seed + 5); m = 0.05 + 0.30 * W[i, j, k, :nf - 2].max(); W[i, j, k, nf - 2] = m * (1 + 0.6 * a); W[i, j, k, nf - 1] = m * (1 - 0.6 * a)   # never one colour alone: the two quiet kinds show here and there as guests
    return W


class Field:
    def __init__(s, C, lo, hi, seed, broad=1.6, reach=1.0, quiet=None):   # reach: how far from its foot a coral still colours the stone; what no coral explains goes to the quiet kinds
        s.h = max(0.08, float(np.max(np.asarray(hi) - lo)) / 160); s.lo = np.asarray(lo, float) - s.h; s.C = C[((C[:, :3] > s.lo - 1) & (C[:, :3] < np.asarray(hi) + 1)).all(1)]; s.seed = seed
        s.W = _hold(s.C, s.lo, s.h, np.ceil((np.asarray(hi) - s.lo) / s.h).astype(np.int64) + 2, len(NAMES), seed, broad, reach)
        if quiet: k = NAMES.index(quiet); s.W[..., QUIET[0] + QUIET[1] - k] *= 0.35; s.W[..., k] *= 1.3   # which of the two quiet kinds fills the free faces


@njit(cache=True, fastmath=True)
def _s(x, a, b): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)


@njit(cache=True, fastmath=True)
def _pads(x, y, z, a, seed, lo, soft):
    """Soft round bodies that grew into each other: height (0..about 1), the tone of the body on top, how much one body alone holds the place (1) or two meet (0)."""
    u, v, w = x / a, y / a, z / a; i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); s = t = m = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                g = _h(p, q, r, seed + 3); R = lo + (1.12 - lo) * g   # small ones between the large
                e = ((u - p - _h(p, q, r, seed)) ** 2 + (v - q - _h(p, q, r, seed + 1)) ** 2 + (w - r - _h(p, q, r, seed + 2)) ** 2) / (R * R)
                if e < 1: b = math.exp(soft * R * (1 - e) * 1.15); s += b; m = max(m, b); t += b * (2 * _h(p, q, r, seed + 4) - 1)
    return (math.log(s) / soft, t / s, m / s) if s > 0 else (0.0, 0.0, 0.0)


@njit(cache=True, fastmath=True)
def _fbm(x, y, z, a, n, seed):
    s = 0.0; k = 1.0; f = 1 / a
    for o in range(n): s += k * vnoise(x * f, y * f, z * f, seed + o); f *= 2.03; k *= 0.55
    return s


@njit(cache=True, fastmath=True)
def _two(u, v, w, jit, seed):
    """The two nearest of the points strewn one to a cell: distance and place of the first, distance and place of the second (in cells), and the first one's cell."""
    i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); f1 = f2 = 99.0; a = b = c = d = e = f = 0.0; p1 = q1 = r1 = 0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                x, y, z = p + 0.5 + jit * (_h(p, q, r, seed) - 0.5), q + 0.5 + jit * (_h(p, q, r, seed + 1) - 0.5), r + 0.5 + jit * (_h(p, q, r, seed + 2) - 0.5); t = (u - x) ** 2 + (v - y) ** 2 + (w - z) ** 2
                if t < f1: f2, d, e, f = f1, a, b, c; f1, a, b, c = t, x, y, z; p1, q1, r1 = p, q, r
                elif t < f2: f2, d, e, f = t, x, y, z
    return math.sqrt(f1), math.sqrt(f2), a, b, c, d, e, f, p1, q1, r1


@njit(parallel=True, cache=True, fastmath=True)
def lie(P, sky, W, lo, h, seed, px, only_h, felt=0.38, spots=1.0):
    """height (m) | how high on its own body (0 crease .. 1 crown), tone (-1..1), how closed the cover is, how near the colony's rim (0..1), the families' shares."""
    n = W.shape; O = np.zeros((len(P), 1 if only_h else 5 + n[3]), np.float32); S = max(0.46, 40 * px)
    for i in prange(len(P)):
        X, Y, Z = P[i]; x, y, z = 0.36 * X + 0.48 * Y - 0.80 * Z, -0.80 * X + 0.60 * Y, 0.48 * X + 0.64 * Y + 0.60 * Z
        # the colony: its own ground a foot or two wide, a wavy rim
        a, b, c = _fbm(x, y, z, 0.24, 3, seed + 1), _fbm(x, y, z, 0.24, 3, seed + 5), _fbm(x, y, z, 0.24, 3, seed + 9); g = 0.16 * S / 0.46 * 0.6
        u, v, w = (x + g * a) / S, (y + g * b) / S, (z + g * c) / S; f1, f2, a1, b1, c1, a2, b2, c2, p, q, r = _two(u, v, w, 0.9, seed + 13)
        edge = S * (f2 * f2 - f1 * f1) / (2 * math.sqrt((a1 - a2) ** 2 + (b1 - b2) ** 2 + (c1 - c2) ** 2) + 1e-6); k = _h(p, q, r, seed + 20); k2 = _h(p, q, r, seed + 21)
        # its bodies: one size in a colony, packed, round on top, a soft crease where they meet
        A = max(0.030 + 0.030 * k, 5.5 * px); wx, wy, wz = 0.10 * A * a, 0.10 * A * b, 0.10 * A * c; e1, e2, _, _, _, _, _, _, p3, q3, r3 = _two((x + wx) / A, (y + wy) / A, (z + wz) / A, 0.95, seed + 30 + int(90 * k2))
        t = (e2 - e1) / (e1 + e2 + 1e-6); dome = 0.55 * math.sqrt(max(1 - (e1 / 0.86) ** 2, 0.0)) + 0.45 * (1 - (1 - t) ** 2)   # a ball, and a soft crease where two of them meet
        k3 = _h(p3, q3, r3, seed + 22); rim = _s(edge, 0.0, max(0.022, 2.5 * px)); fine = _fbm(x, y, z, 0.022, 2, seed + 40) if px < 0.006 else 0.0
        tf = 1.0 if _h(p, q, r, seed + 24) < felt else 0.0      # this share of the colonies is turf: a felt of soft tufts, no single body to be seen (their tone still shows as a net of cells close by: `spots` 0 takes it out)
        if tf: fl = _fbm(x, y, z, max(0.055, 6 * px), 3, seed + 44); dome = min(max(0.55 + 0.55 * fl, 0.0), 1.0)
        ball = dome; cu, _, _ = _pads(x + 0.05 * a, y + 0.05 * b, z + 0.05 * c, max(0.19, 9 * px), seed + 60, 0.45, 9.0); cu = min(1.15 * cu, 1.0)
        d = 0.030 * max(1.0, 9 * px / 0.19) * cu + (0.001 + 0.003 * k2) * rim + (0.56 * A * (0.8 + 0.4 * k3) if tf == 0 else 0.013 * max(1.0, 6 * px / 0.055)) * dome * (0.75 + 0.25 * rim) + 0.0010 * fine; O[i, 0] = d
        if only_h: continue
        lip = math.exp(-((edge - max(0.030, 3 * px)) / max(0.022, 2.5 * px)) ** 2)
        O[i, 1] = min(max(0.10 + 0.62 * cu + 0.42 * (ball - 0.5) * (0.5 + 0.5 * rim) + 0.10 * rim + 0.05 * fine, 0.0), 1.0)      # the light lies on the cushions; a single body shows by its own roundness, no line is drawn round it
        O[i, 2] = 0.16 * (2 * _h(p, q, r, seed + 23) - 1) + 0.12 * (2 * k3 - 1) * (spots if tf else 1.0) + 0.35 * _fbm(x, y, z, 0.5, 2, seed + 70) + 0.12 * lip; O[i, 3] = 0.75 + 0.25 * _s(sky[i], 0.0, 0.05); O[i, 4] = lip
        # the family that rules here, one running into the next over a hand's length
        g0 = min(max((X - lo[0]) / h + 0.9 * a, 0.0), n[0] - 1.01); g1 = min(max((Y - lo[1]) / h + 0.9 * b, 0.0), n[1] - 1.01); g2 = min(max((Z - lo[2]) / h + 0.9 * c, 0.0), n[2] - 1.01); i0, i1, i2 = int(g0), int(g1), int(g2); g0 -= i0; g1 -= i1; g2 -= i2; all_ = 1e-9
        for f in range(n[3]):
            v = 0.0
            for e in range(8):
                e0, e1, e2_ = e & 1, (e >> 1) & 1, e >> 2; v += W[i0 + e0, i1 + e1, i2 + e2_, f] * (g0 if e0 else 1 - g0) * (g1 if e1 else 1 - g1) * (g2 if e2_ else 1 - g2)
            v *= 1 + 0.30 * _fbm(x, y, z, 0.6, 2, seed + 50 + 3 * f); v = max(v, 0.0) ** 4; O[i, 5 + f] = v; all_ += v
        for f in range(n[3]): O[i, 5 + f] /= all_
    return O


@njit(parallel=True, cache=True, fastmath=True)
def mounds(d, lo, h, seed, a, turned=False):
    """The body of the cover, in the stone's own field (d > 0 inside): low mounds a wide that swell out of it and run into each other, so the outline is
    grown too and not only painted. As much is taken between them as is laid on, so
    corals and sand keep their seat: 5 cm out or in at most. Nothing under a lip."""
    o = d.copy(); H = 0.55 * a; top = 0.05; nx, ny, nz = d.shape
    for i in prange(1, nx - 1):
        for j in range(1, ny - 1):
            for k in range(1, nz - 1):
                if abs(d[i, j, k]) > top + 2 * h: continue
                gx, gy, gz = d[i + 1, j, k] - d[i - 1, j, k], d[i, j + 1, k] - d[i, j - 1, k], d[i, j, k + 1] - d[i, j, k - 1]; up = -gz / (math.sqrt(gx * gx + gy * gy + gz * gz) + 1e-9)
                if turned: up = 0.5      # a rock for any side has no underside
                if up < -0.45: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; x += 0.25 * a * vnoise(x / a, y / a, z / a, seed + 81); y += 0.25 * a * vnoise(x / a, y / a, z / a, seed + 82)
                p, _, _ = _pads(x, y, z, a, seed + 83, 0.45, 12.0); q, _, _ = _pads(x, y, z, 0.5 * a, seed + 90, 0.4, 12.0) if 0.5 * a > 3 * h else (0.0, 0.0, 0.0)
                w = 0.45 + 0.55 * _s(_fbm(x, y, z, 1.1, 2, seed + 95), -0.25, 0.2); o[i, j, k] += top * math.tanh(H / top * w * (0.72 * p + 0.28 * q - 0.46)) * _s(up, -0.45, 0.05)
    return o


@njit(parallel=True)
def _talus(out, far, lo, h, z0, k1, seed):
    """The body under the belly: far = how far each column lies outside the stone's outline at z0 (m, inside below 0)."""
    for i in prange(out.shape[0]):
        for j in range(out.shape[1]):
            x, y = lo[0] + i * h, lo[1] + j * h; rib = min(max(0.95 + 1.5 * vnoise(x / 2.3, y / 2.3, 0.0, seed) + 0.5 * vnoise(x / 0.9, y / 0.9, 3.0, seed + 1), 0.12), 2.3)      # buttresses and gullies
            for k in range(k1):
                z = lo[2] + k * h; t = z0 - z; u = t / 0.85 + 0.9 * vnoise(x / 2.6, y / 2.6, z / 5.0, seed + 2); f = u - math.floor(u); s = min(max((f - 0.55) / 0.45, 0.0), 1.0); v = min(max(0.35 * t + 0.65 * 0.85 * (math.floor(u) + s * s * (3 - 2 * s) - 0.5), 0.0), t)      # it comes down in steps: a wall, then a shelf
                o = (0.16 * v + 0.075 * v * v) * rib; o = 3.0 * math.tanh(o / 3.0) + min(t, 1.0) * 0.16 * vnoise(x / 0.7, y / 0.7, z / 0.6, seed + 3); out[i, j, k] = min(max((o - far[i, j]) * 0.8, -0.4), 0.4)


def footed(g, seed, z0, base, room=3.4):
    """A stone's belly stands on a foot (record key `foot`: [z0, base], its own metres): from the height z0 it widens and breaks up on its way down, like the talus and old
    coral at a reef's foot, and ends at `base`, which must lie under the sand of every place it stands in. A shape grown to be sunk tapers in one straight cut under its belly,
    and where the sand lies low that cut shows. Above z0 nothing changes."""
    from scipy.ndimage import distance_transform_edt as edt
    h = float(g['h']); lo = np.asarray(g['lo'], float); p = int(math.ceil(room / h)); k0 = max(0, int((base - 0.5 - lo[2]) / h)); fill = {'d': -0.4, 'young': 0, 'owner': 0}
    g = {k: np.pad(np.asarray(g[k])[:, :, k0:], ((p, p), (p, p), (0, 0)), constant_values=fill.get(k, 0)) if np.shape(g[k]) == np.shape(g['d']) else g[k] for k in (g.files if hasattr(g, 'files') else g)}; lo = lo + [-p * h, -p * h, k0 * h]
    d = g['d'].astype(np.float32); k1 = int((z0 - lo[2]) / h); s = d[:, :, k1] > 0; far = gaussian_filter((edt(~s) - edt(s)) * h, 0.15 / h).astype(np.float32); low = np.full_like(d, -0.4); _talus(low, far, lo, h, z0, k1, seed + 300)
    d = np.maximum(d, low); z = lo[2] + np.arange(d.shape[2]) * h; d = np.minimum(d, np.clip(z - base, -0.4, 0.4).astype(np.float32)[None, None]); g.update(d=G.redistance(d, h, 0.4), lo=lo); return g


def rolled(d, lo, h, seed, r, sand=0.0):
    """A thick round edge where the stone runs out flat on the sand (record key `rim`, its radius in m): the growing front of what covers it, a little uneven. Steep sides stay."""
    from scipy import ndimage
    Z = lo[2] + np.arange(d.shape[2]) * h; out = ((d > 0) & (Z > sand - 0.06)).any(2); top = np.where(out, np.where(d > 0, Z, -9).max(2), -9.0); e = ndimage.distance_transform_edt(out) * h - ndimage.distance_transform_edt(~out) * h
    low = 1 - ss(ndimage.gaussian_filter(np.where(out, np.clip(top - sand, 0, 0.6), 0) , 0.08 / h) / np.maximum(ndimage.gaussian_filter(out.astype(float), 0.08 / h), 0.05), 0.12, 0.26)
    x, y = (lo[k] + np.arange(d.shape[k]) * h for k in (0, 1)); X, Y = np.meshgrid(x, y, indexing='ij'); n = np.array([vnoise(a * 4.0, b * 4.0, 0.0, seed + 140) for a, b in zip(X.ravel(), Y.ravel())]).reshape(X.shape)
    R = r * (1 + 0.45 * n) * ndimage.gaussian_filter(low, 0.05 / h); t = R[:, :, None] - np.sqrt((e - 0.85 * R)[:, :, None] ** 2 + (Z[None, None] - sand - 0.45 * R[:, :, None]) ** 2); t = np.where(R[:, :, None] > 0.03, t, -1.0)
    k = 0.05; q = np.clip(0.5 + 0.5 * (t - d) / k, 0, 1); return (d * (1 - q) + t * q + k * q * (1 - q) * (np.abs(t - d) < k)).astype(np.float32)


@njit(parallel=True, cache=True, fastmath=True)
def feet(P, C):
    """1 in the open, less close to where a coral stands: the shade and the dirt of a foot."""
    o = np.ones(len(P), np.float32)
    for i in prange(len(P)):
        for q in range(len(C)):
            r = 0.55 * C[q, 3] + 0.03; e = ((P[i, 0] - C[q, 0]) ** 2 + (P[i, 1] - C[q, 1]) ** 2 + (P[i, 2] - C[q, 2]) ** 2) / (r * r)
            if e < 6: o[i] *= 1 - 0.55 * math.exp(-e)
    return o


@njit(parallel=True, cache=True, fastmath=True)
def _guest(P, seed, broad):
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): o[i] = 0.42 * _s(_fbm(P[i, 0] / broad, P[i, 1] / broad, P[i, 2] / broad, 1.3, 3, seed + 120), 0.10, 0.55)
    return o


def coat(S, P, fam, seed, broad=1.6):
    """The same cover in the colour of one family, with a little of its quiet kin in soft patches."""
    o = S.copy(); o[:, 5:] = 0; g = _guest(P, seed + 7 * NAMES.index(fam), broad); o[:, 5 + NAMES.index(fam)] = 1 - g; o[:, 5 + NAMES.index('olive' if fam in ('green', 'gold') else 'mauve')] += g; return o


def shaped(S, fine, wide, tone, G, P, seed):
    """On a stone with a frame of its own (old_reef.py) light and dark follow that form first, the cushions second: pale on what stands out, deep between and in the pits;
    each old head a little its own; in the hollows, out of the light, a crust of the quiet kind."""
    o = S.copy(); f = 0.50 + 2.0 * fine + 1.0 * wide; o[:, 1] = np.clip(0.42 * S[:, 1] + 0.58 * f + 0.17 * G[:, 2] - 0.50 * G[:, 1], 0, 1); o[:, 2] = 0.8 * S[:, 2] + 0.35 * tone + 0.45 * G[:, 2]
    k = 0.55 * ss(0.06 - fine - 0.8 * wide + 0.35 * _guest(P, seed + 60, 0.8), 0.06, 0.22)[:, None]; q = np.zeros_like(o[:, 5:]); own = S[:, 5:].argmax(1); q[np.arange(len(q)), np.where((own == NAMES.index('green')) | (own == NAMES.index('gold')) | (own == QUIET[0]), QUIET[0], QUIET[1])] = 1; o[:, 5:] = S[:, 5:] * (1 - k) + q * k; return o


def paint(bare, S, up, sky, foot, shades={}):
    """Linear rgb. bare: the stone under it, seen only where the cover is open. shades: this stone's own crown, body and seam for a family (record key `shades`), where its rock must stand back from corals of the same colour."""
    r, tone, close, cu = S[:, 1:5].T; F = np.array([[lin(c) for c in shades.get(n, FAMILY[n])] for n in NAMES]); crown, body, seam = (S[:, 5:] @ F[:, i] for i in range(3)); mix = lambda a, b, t: a * (1 - t[:, None]) + b * t[:, None]
    sun = ss(sky, 0.25, 0.65); c = mix(seam, body, ss(r, -0.10, 0.40)); c = mix(c, crown, ss(r, 0.40, 1.0) * (0.45 + 0.55 * sun))
    c = c * ((1 + 0.22 * tone) * (0.68 + 0.32 * ss(sky, 0.03, 0.40)) * foot)[:, None]; return mix(bare * 0.45, c, close)


if __name__ == '__main__':   # cover.py <scene.json> <game folder> <piece> <record.json> [the stone's name before]: the corals of the place go into the stone's record
    import sys
    C = near(*sys.argv[1:4], *sys.argv[5:]); r = json.load(open(sys.argv[4])); r['corals'] = np.round(C, 3).tolist(); json.dump(r, open(sys.argv[4], 'w')); print(sys.argv[3], len(C), 'corals in the place')

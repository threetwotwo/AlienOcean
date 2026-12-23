"""skin.py 0.1.0 (reef rock, 23 Dec 2026): the surface of a reef rock from 5 mm to half a metre: what the sea has taken out of the stone and what has
settled on it. Paint and relief come from the same settlers: a crust is a plate a few millimetres thick with a lobed, pale, raised growing edge, and its
colour stops where its edge stops. (Until 0.4 the coat was painted by noise and the relief came from other noise: up close that is a stained ball, Gary
23 Dec: "rocks look unfinished, textures does not seem polished".)
  settle()  settlers on the rock: territories half a metre wide (ground), each filled by few big, more middling and many small plates that do not lie on
            each other: they grow until they meet. Rose and violet crusts, olive turf, a little rust sponge where it is dark, young corals in the light.
  relief()  height (m) and what lies there at any point: dissolved pits with sharp rims, borer holes, bites, then the settlers over them.
  coat()    the colour, from the light each spot gets and from what lies there.
"""
import math
import numpy as np
from numba import njit, prange
import grid as G
from grid import vnoise

ROSE, VIOLET, TURF, SPONGE, SPAT = 1, 2, 3, 4, 5   # TURF is no plate: it has no edge of its own, only ground
SHARE = (0.15, 0.15, 0.10)   # of a rock's skin that is rose, violet, turf ground
SIZES = ((0.25, 0.10, 0.72), (0.15, 0.06, 0.74), (0.085, 0.02, 0.80), (0.045, -0.02, 0.95), (0.024, -0.05, 1.10))   # plate radius (m), how firm the ground must be, how close plates of a size lie (1 = touching)


def lin(c): c = np.asarray(c, float) / 255; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


@njit(parallel=True, cache=True, fastmath=True)
def margins(P, seed):
    """How far each spot runs ahead or lags: lobes of two sizes (0.22 and 0.08 of the unit), -1..1."""
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): x, y, z = P[i]; o[i] = 0.62 * vnoise(x * 4.5, y * 4.5, z * 4.5, seed) + 0.38 * vnoise(x * 13, y * 13, z * 13, seed + 1)
    return o


def ground(P, seed, f):
    """How firmly a growth holds each spot: whole sides of a rock where it does well (2 m) and territories in them (half a metre)."""
    return 0.50 * margins(P * 0.11, seed + 11) + 0.70 * margins(P * f, seed) + 0.28 * margins(P * 1.5, seed + 7)


@njit(cache=True)
def _darts(P, N, score, kind, order, R0, least, close, chance, rnd, have, n0, head, nxt, lo, gs, gn):
    """Settlers of one size in random order: each takes its spot if the ground is firm enough and no plate is in the way; on weaker ground it stays smaller."""
    n = n0; reach = int(math.ceil((0.25 * 1.35 + 0.25 * 1.35) / gs))
    for w in range(len(order)):
        i = order[w]; s = score[i]
        if s < least or rnd[w, 0] > chance * min(1.0, 0.35 + (s - least) * 5): continue
        R = R0 * (0.72 + 0.62 * rnd[w, 1]) * min(1.0, 0.7 + 2.2 * (s - least)); c = P[i]
        if kind[i] == 4: R = min(R, 0.075)      # a sponge stays under its ledge
        if kind[i] == 5: R = R0 * (0.45 + 1.15 * rnd[w, 1] ** 2)      # most young corals are small
        a = np.floor((c - lo) / gs).astype(np.int64); ok = True
        for p in range(max(a[0] - reach, 0), min(a[0] + reach + 1, gn[0])):
            for q in range(max(a[1] - reach, 0), min(a[1] + reach + 1, gn[1])):
                for r in range(max(a[2] - reach, 0), min(a[2] + reach + 1, gn[2])):
                    e = head[p, q, r]
                    while e >= 0 and ok:
                        g = 0.0
                        for t in range(3): g += (have[e, t] - c[t]) ** 2
                        if math.sqrt(g) < close * (R + have[e, 3]): ok = False
                        e = nxt[e]
                    if not ok: break
                if not ok: break
            if not ok: break
        if not ok: continue
        if n >= len(have): break
        have[n, 0] = c[0]; have[n, 1] = c[1]; have[n, 2] = c[2]; have[n, 3] = R; have[n, 4] = kind[i]; have[n, 5] = 2 * rnd[w, 2] - 1; have[n, 6] = N[i, 0]; have[n, 7] = N[i, 1]; have[n, 8] = N[i, 2]
        nxt[n] = head[a[0], a[1], a[2]]; head[a[0], a[1], a[2]] = n; n += 1
    return n


def grounds(P, seed, up, sky, bar=None, big=1.0, cover=1.0):
    """Firmness of rose, violet and turf at points, against each other: above 0 it holds the spot. The light rules: rose keeps out of the dark, violet out of the sun, turf needs both light and a slope it can lie on.
    big: a hill twenty metres high is seen from far, so its territories are `big` times as wide; cover: how much of the usual share they hold."""
    P = P / big
    q = np.random.default_rng(seed + 61).uniform(0.7, 1.3, 3); deep = 1 - ss(sky, 0.08, 0.34); sun = ss(sky, 0.34, 0.70); bars = []
    def share(x, n): bars.append(np.quantile(x[::max(1, len(x) // 40000)], 1 - SHARE[n] * cover * q[n]) if bar is None else bar[n]); return x - bars[-1]
    r = share(ground(P, seed + 277, 0.40) - 0.15 * deep, 0); v = share(ground(P, seed + 297, 0.36) - 0.40 * sun, 1); t = share(ground(P, seed + 317, 0.45) - 0.5 * (1 - ss(sky, 0.35, 0.6)) - 0.35 * (1 - ss(up, -0.1, 0.4)), 2)
    return np.stack([r - np.maximum(np.maximum(v, t), 0), v - np.maximum(np.maximum(r, t), 0), t - np.maximum(np.maximum(r, v), 0)], 1), bars


def settle(P, N, sky, young, cell, seed, px, keep=None, big=1.0, cover=1.0):
    """P N: points of the grown surface (one per cell of size `cell`), sky their light, young broken faces (0..1). px: a texel (m); nothing smaller than 3 of them settles."""
    rng = np.random.default_rng(seed + 700); X, bar = grounds(P, seed, N[:, 2], sky, None, big, cover); turf = X[:, 2]; X = X[:, :2] - 0.3 * young[:, None] - 1.2 * np.clip(turf + 0.02, 0, None)[:, None]; kind = X.argmax(1) + 1; s = X.max(1); ok = np.ones(len(P), bool) if keep is None else keep
    dark = ss(sky, 0.30, 0.12) * 1.0; m = margins(P * 0.5, seed + 801) + 0.4 * margins(P * 2, seed + 802); g = m - np.quantile(m, 0.80); sp = np.where(dark > 0.5, 0.6 * g, -1); kind = np.where(sp > np.maximum(s, 0.02), SPONGE, kind); s = np.maximum(s, sp)
    gs = 0.25; lo = P.min(0) - 0.01; gn = np.ceil((P.max(0) - lo) / gs).astype(np.int64) + 1; head = np.full(tuple(gn), -1, np.int64); have = np.zeros((400000, 9)); nxt = np.full(400000, -1, np.int64); n = 0; I = np.flatnonzero(ok)
    for R0, least, close in SIZES:
        R0 *= big
        if R0 < 3 * px: continue
        k = int(min(len(I), 60000 + 3 * len(P) * cell * cell / (R0 * R0))); o = I[rng.integers(0, len(I), k)]; n = _darts(P, N, s, kind.astype(np.float64), o, R0, least, close, 0.9 if R0 > 0.05 else 0.55, rng.uniform(size=(k, 3)), have, n, head, nxt, lo, gs, gn)
    # young corals: a few discs the size of a coin to a palm, in families on lit bare stone
    lit = ok & (s < -0.02) & (turf < -0.02) & (sky > 0.45) & (N[:, 2] > 0.1); m = margins(P * 0.9, seed + 811) + 0.5 * margins(P * 4, seed + 812); g = np.where(lit, m - (np.quantile(m[lit], 0.90) if lit.sum() > 50 else 9), -1)
    if 0.018 > 3 * px and (g > 0).any():
        J = np.flatnonzero(g > 0); o = J[rng.integers(0, len(J), 6000)]; n = _darts(P, N, g, np.full(len(P), float(SPAT)), o, 0.021, 0.0, 1.6, 0.35, rng.uniform(size=(6000, 3)), have, n, head, nxt, lo, gs, gn)
    return have[:n].copy(), bar


@njit(cache=True)
def _bins(pl, lo, gs, gn, start, items, fill):
    for q in range(len(pl)):
        r = pl[q, 3] * 1.36 + 0.02; a = np.empty(3, np.int64); b = np.empty(3, np.int64)
        for t in range(3): a[t] = max(int((pl[q, t] - r - lo[t]) / gs), 0); b[t] = min(int((pl[q, t] + r - lo[t]) / gs), gn[t] - 1)
        for i in range(a[0], b[0] + 1):
            for j in range(a[1], b[1] + 1):
                for k in range(a[2], b[2] + 1):
                    c = (i * gn[1] + j) * gn[2] + k
                    if fill: items[start[c + 1] - 1] = q; start[c + 1] -= 1
                    else: start[c + 1] += 1


def bins(pl, lo, hi, gs=0.12):
    """Which settlers can reach each block of space."""
    lo = np.asarray(lo, float) - 0.05; gn = np.ceil((np.asarray(hi) - lo + 0.05) / gs).astype(np.int64) + 1; st = np.zeros(int(np.prod(gn)) + 1, np.int64); _bins(pl, lo, gs, gn, st, np.zeros(0, np.int64), False)
    st = np.cumsum(st); fill = st.copy(); it = np.zeros(int(st[-1]), np.int64); _bins(pl, lo, gs, gn, fill, it, True); return lo, gs, gn, st, it


@njit(cache=True, fastmath=True)
def _cells(x, y, z, a, seed, part, big, sharp):
    """Hollows or cushions: one per cell of size a where the cell has one (part 0..1), 0.28 to big of a wide. 0..1, 1 in the middle; sharp 1 = a cup with a crisp rim, 0 = a soft dimple."""
    u, v, w = x / a, y / a, z / a; i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); o = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                w0 = min((part - G._h(p, q, r, seed + 3)) / 0.18, 1.0)   # one that only just began is shallow (a yes or no here cuts them in half)
                if w0 <= 0: continue
                e = math.sqrt((u - p - G._h(p, q, r, seed)) ** 2 + (v - q - G._h(p, q, r, seed + 1)) ** 2 + (w - r - G._h(p, q, r, seed + 2)) ** 2) / (0.28 + (big - 0.28) * G._h(p, q, r, seed + 4))
                if e < 1: t = 1 - e * e; o = max(o, w0 * t * (sharp + (1 - sharp) * t))
    return o


@njit(cache=True, fastmath=True)
def _puffs(x, y, z, a, seed):
    """Cushions packed side by side, each about a wide: 1 on top, 0 in the crease where two meet."""
    u, v, w = x / a, y / a, z / a; i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); f1 = 9.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                e = (u - p - G._h(p, q, r, seed)) ** 2 + (v - q - G._h(p, q, r, seed + 1)) ** 2 + (w - r - G._h(p, q, r, seed + 2)) ** 2
                if e < f1: f1 = e
    return max(1 - f1 / 0.62, 0.0)


@njit(cache=True, fastmath=True)
def _s(x, a, b): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)


CH = 10   # height, kind, cover, pale edge, hue, age (0 at the edge, 1 in the middle), cavity, bite, grain (0..1), turf (0..1)


@njit(parallel=True, cache=True, fastmath=True)
def relief(P, N, por, turf, pl, lo, gs, gn, st, it, bore, bite, seed, px, only_h):
    """What lies at each point P (m) of a surface with outward normals N. turf: how firmly turf holds the spot (grounds). por: where the stone is open to dissolving (0..1). px: a texel (m): edges are never drawn finer than two of them."""
    O = np.zeros((len(P), 1 if only_h else CH), np.float32); w = max(0.0075, 1.8 * px); thick = max(0.0045, 0.36 * w); fine = 1.0 if px < 0.006 else 0.0
    for i in prange(len(P)):
        X, Y, Z = P[i]; x, y, z = 0.36 * X + 0.48 * Y - 0.80 * Z, -0.80 * X + 0.60 * Y, 0.48 * X + 0.64 * Y + 0.60 * Z      # patterns are read on a turned grid, or their cells line up with the rock's own beds
        h = 0.0085 * vnoise(x * 8, y * 8, z * 8, seed + 26) + 0.0022 * vnoise(x * 23, y * 24, z * 24, seed + 27); c = 0.0      # worn swells: no face of a rock is flat for longer than a hand
        # the stone: hollows a hand wide, cups and pores in them, gathered in runs; crisp rims
        t = min(max((vnoise(x * 3.1, y * 3.1, z * 3.1, seed + 20) + 0.45 * vnoise(x * 9, y * 9, z * 9, seed + 21) + 1.5 * por[i] - 0.26) / 0.8, 0.0), 1.0)
        if t > 0.02:
            q1, q2, q3 = 0.012 * vnoise(x * 19, y * 19, z * 19, seed + 33), 0.012 * vnoise(x * 19, y * 19, z * 19, seed + 34), 0.006 * vnoise(x * 45, y * 45, z * 45, seed + 35)
            e = _cells(x + q1, y + q2, z + q3, 0.150, seed + 36, 0.80 * t, 0.58, 0.3); a = _cells(x + q1 * 0.5 + q3, y + q2 * 0.5, z, 0.064, seed + 30, 0.80 * t, 0.62, 0.75); h -= 0.018 * e + 0.0105 * a; c = max(0.35 * e, 0.75 * a)
            if fine > 0: b = _cells(x + q3 * 0.5, y, z, 0.027, seed + 40, 0.80 * t, 0.60, 0.8); h -= 0.0046 * b; c = max(c, 0.7 * b)
        for q in range(len(bore)):
            u, v, k = X - bore[q, 0], Y - bore[q, 1], Z - bore[q, 2]; r = bore[q, 3]
            if abs(u) > 1.3 * r or abs(v) > 1.3 * r: continue
            e = math.sqrt(u * u + v * v + k * k) / r
            if e < 1.25: b = 1 - _s(e, 0.45, 1.2); h -= 1.2 * r * b; c = max(c, b)
        # who lies here: the plate whose edge is farthest away, and how near the next one comes
        d1 = -1.0; d2 = -1.0; o = -1; f3 = 0.0032 * vnoise(x * 62, y * 62, z * 62, seed + 3); a0, a1, a2 = int((X - lo[0]) / gs), int((Y - lo[1]) / gs), int((Z - lo[2]) / gs)
        if 0 <= a0 < gn[0] and 0 <= a1 < gn[1] and 0 <= a2 < gn[2]:
            cc = (a0 * gn[1] + a1) * gn[2] + a2
            for s in range(st[cc], st[cc + 1]):
                q = it[s]; u, v, k = X - pl[q, 0], Y - pl[q, 1], Z - pl[q, 2]; R = pl[q, 3]; r = math.sqrt(u * u + v * v + k * k)
                if r > 1.36 * R + 0.02: continue
                g = 2.3 / R; e = 0.0 if pl[q, 4] == 5 else 0.34 * vnoise(x * g, y * g, z * g, seed + 1000 + q) + 0.15 * vnoise(x * 2.4 * g, y * 2.4 * g, z * 2.4 * g, seed + 1001 + q)
                e = R * (1.0 + e) - r + (0 if pl[q, 4] == 5 else f3) - 0.9 * R * max(0.35 - (N[i, 0] * pl[q, 6] + N[i, 1] * pl[q, 7] + N[i, 2] * pl[q, 8]), 0.0)
                if e > d1: d2 = d1; d1 = e; o = q
                elif e > d2: d2 = e
        kd = 0; m = 0.0; ed = 0.0; age = 0.0; tu = 0.0; hue = 0.0
        if o >= 0 and d1 > -0.02:
            kd = int(pl[o, 4]); R = pl[o, 3]; hue = pl[o, 5]; e = d1; sm = _s(d1 - d2, 0.0, 0.8 * w) if d2 > 0 else 1.0   # inside: how far to the open edge; sm falls to 0 on the seam with a neighbour: they meet there, no stone shows
            T = thick * (1 + 0.35 * hue)
            if kd <= 2:
                m = _s(e, 0.0, 0.8 * w); h *= 1 - 0.8 * _s(e, 0.0, 0.03); c *= 1 - 0.8 * _s(e, 0.0, 0.03); b = (e - 1.1 * w) / (0.75 * w); ed = math.exp(-b * b) * m * (0.4 + 0.6 * sm); age = min(max(e, 0.0) / (0.7 * R), 1.0)
                h += T * (m * (0.65 + 0.35 * sm) + 0.40 * ed - 0.25 * age)
                if e > 0:
                    if fine > 0 and kd == 1: b = 0.5 + 0.5 * vnoise(x * 52, y * 52, z * 52, seed + 50); g = _puffs(x, y, z, 0.030 / max(0.6, 1 + 0.4 * hue), seed + 52) if fine > 0 and hue > -0.2 else 0.5; h += (0.0024 * b * b + 0.0017 * g) * _s(e, w, 4 * w); tu = 0.5 * b + 0.5 * g
                    if kd == 2: b = math.cos(e * 6.283 / (2.2 * w)) * math.exp(-e / (7 * w)); g = vnoise(x * 34, y * 34, z * 34, seed + 51); h += (0.13 * T * b + 0.0011 * g) * m; tu = 0.5 + 0.3 * b + 0.2 * g
                    c = max(c, 0.30 * (1 - _s(e, 0.0, 0.7 * w)), 0.35 * (1 - sm))
                else: c = max(c, 0.30 * _s(e, -1.5 * w, 0.0))   # the edge stands over the stone: a thin shadow under it
            elif kd == 4:
                m = _s(e, 0.0, w); b = _cells(x, y, z, 0.034, seed + 70, 0.55 * _s(e, 0.008, 0.02), 0.40, 0.4) if fine > 0 else 0.0; h *= 1 - m; h += 1.7 * T * m - 0.004 * b; c = max(c * (1 - m), 0.8 * b, 0.7 * _s(e, -w, 0.0) * (1 - m)); age = min(max(e, 0.0) / (0.7 * R), 1.0)
            else:
                r = min(max(1 - d1 / R, 0.0), 1.0); m = _s(d1, 0.0, 0.3 * R); b = (r - 0.60) / 0.28; ed = math.exp(-b * b) * m
                n0, n1, n2 = pl[o, 6], pl[o, 7], pl[o, 8]; t0, t1, t2 = n1 * 0.81 - n2 * 0.5, n2 * 0.3 - n0 * 0.81, n0 * 0.5 - n1 * 0.3; u, v, k = X - pl[o, 0], Y - pl[o, 1], Z - pl[o, 2]; g = math.sqrt(t0 * t0 + t1 * t1 + t2 * t2) + 1e-6      # its ribs run out from the mouth
                b = math.atan2((u * (n1 * t2 - n2 * t1) + v * (n2 * t0 - n0 * t2) + k * (n0 * t1 - n1 * t0)) / g, (u * t0 + v * t1 + k * t2) / g); tu = 0.5 + 0.5 * math.cos(11 * b) * _s(r, 0.15, 0.45) if R > 6 * px else 0.5; h = h * (1 - m) + 0.30 * R * m * (0.50 + 0.38 * ed + 0.14 * tu) if d1 > 0 else h; c = max(c * (1 - m), 0.6 * _s(d1, -0.006, 0.0) * (1 - m), 0.35 * m * math.exp(-(r / 0.22) ** 2)); age = 1 - r
        # turf over all of it: a felt of puffs, thick in the middle of its ground, thinning to single tufts at the edge
        tf = 0.0; e = turf[i] + 0.045 * vnoise(x * 11, y * 11, z * 11, seed + 60)
        if e > -0.05:
            g = 1.0 / max(1.0, px / 0.0045); k = 0.006 * vnoise(x * 40, y * 40, z * 40, seed + 63); a = _puffs(x + k, y - k, z, 0.042 / g, seed + 61); b = _puffs(x, y + k, z - k, 0.015 / g, seed + 62) if fine > 0 else a; b = 0.62 * a + 0.38 * b * (0.4 + 0.6 * a)
            tf = _s(e + 0.11 * (b - 0.55), -0.015, 0.035); k = _s(e, -0.01, 0.06); h = h * (1 - 0.92 * k) + tf * (0.0020 + 0.0058 * b * (0.45 + 0.55 * k)) / g; c = max(c * (1 - 0.97 * tf), tf * 0.45 * _s(b, 0.50, 0.05)); m *= 1 - tf; ed *= 1 - tf; tu = tu * (1 - tf) + b * tf
        b = 0.0
        for q in range(len(bite)):
            u, v, k = X - bite[q, 0], Y - bite[q, 1], Z - bite[q, 2]
            if u * u + v * v + k * k > 0.0025: continue
            a = u * bite[q, 3] + v * bite[q, 4] + k * bite[q, 5]; p = math.sqrt(max(u * u + v * v + k * k - a * a, 0.0)) / bite[q, 7]; e = (a / bite[q, 6]) ** 2 + p * p
            if e < 1: t = 1 - e; b = max(b, min(1.0, 2.2 * t)); h -= 0.0022 * t
        O[i, 0] = h
        if not only_h: O[i, 1] = kd; O[i, 2] = m; O[i, 3] = ed; O[i, 4] = hue; O[i, 5] = age; O[i, 6] = c; O[i, 7] = b; O[i, 8] = tu; O[i, 9] = tf
    return O


def coat(P, seed, up, sky, young, cv, own, S, lob, pal, film_k, broad=0.0, crack=0.0):
    """The colour at each point: linear rgb, as the stone is to be seen. Light decides the bare stone: cream in the sun, mauve on the walls, plum where it is deep; a broken face is young and
    pale; its hollows hold dirt and shade. Over that lies what settled there (S, from relief()), each plate its own tone, paler at its growing edge, worn toward the stone in its old middle."""
    c = {k: lin(v) for k, v in pal.items()}; mix = lambda a, b, t: a * (1 - t[:, None]) + b * t[:, None]; kd = np.rint(S[:, 1]).astype(int); M, ed, hue, age, cav, bite, tu, tf = S[:, 2:].T
    s = sky + 0.10 * lob; sun = ss(s, 0.34, 0.70); deep = 1 - ss(s, 0.08, 0.34); a = mix(np.tile(c['wall'], (len(up), 1)), c['sun'], sun); a = mix(a, c['deep'], deep); a = mix(a, c['young'], 0.55 * young * (1 - deep) * (1 - sun))
    fl = film_k * ss(up + 0.10 * lob, 0.86, 0.95) * ss(sky, 0.5, 0.75) * (1 - ss(cv, 2, 6)); a = mix(a, c['film'], fl)       # sand settles on flat tops
    st = 0.6 * margins(P * 2.2, seed + 401) + 0.4 * margins(P * 6.5, seed + 402); a = mix(a, c['turf'], 0.22 * ss(st, 0.05, 0.55) * (1 - deep)); a = a * (1 + 0.10 * ss(-st, 0.0, 0.5))[:, None]      # bare is never one colour: a thin green film here, washed stone there
    a = mix(a, c['pit'], 0.46 * cav * (1 - M) * (1 - tf)); grow = 1 - 0.28 * deep
    for k, name, cover in ((ROSE, 'crust', 0.58), (VIOLET, 'crust2', 0.58), (SPONGE, 'sponge', 0.60), (SPAT, 'spat', 0.75)):
        w = np.flatnonzero((kd == k) & (M > 0))
        if not len(w): continue
        g = np.tile(c[name], (len(w), 1)) * grow[w, None] * (1 + 0.16 * hue[w])[:, None]
        if k <= 2: g = mix(g, a[w], 0.30 * age[w]); g = mix(g, c['edge'], 0.42 * ed[w] * (1 - 0.7 * deep[w])); g = g * (0.93 + 0.12 * tu[w])[:, None]
        if k == SPAT: g = mix(g, c['edge'], 0.6 * ed[w]); g = g * ((1 - 0.5 * cav[w]) * (0.86 + 0.28 * tu[w]))[:, None]
        if k == SPONGE: g = g * (1 - 0.6 * cav[w])[:, None]
        a[w] = mix(a[w], g, cover * M[w])
    a = mix(a, np.tile(c['turf'], (len(a), 1)) * (grow * (0.78 + 0.36 * tu) * (1 + 0.16 * st))[:, None], 0.68 * tf)
    a = a * (1 - 0.40 * cav * (kd > 0) * (kd != SPONGE) * (kd != SPAT))[:, None]
    a = a * ((1 + own) * (1 - 1.3 * np.clip(broad, -0.16, 0.22)) * (1 + 0.10 * ss(cv, 4, 14) * (1 - deep)) * (1 - 0.6 * crack))[:, None]      # dirt gathers in the hollows, grazers keep swells clean and rims pale
    return mix(a, c['bite'], 0.6 * bite), sun, deep, fl

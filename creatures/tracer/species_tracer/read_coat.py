"""The living fish's colours and marks, read off the same photos as its shape (read_living.py), by the machine.

  python -m species_tracer.read_coat RECORD.json DIR LIVING.json OUT_DIR      # skin.png, views.jpg, read.png (the skin over the paint read off it), paint.json
  python -m species_tracer.read_coat hand LIVING.json OUT_DIR                 # paint.json read whole by a reader off one sharp photo, no blend of many needed
  python -m species_tracer.read_coat dress RECORD.json OUT_DIR/paint.json OUT.json

How: every side view that agrees with the others is laid flat (s along the fish, h between its own belly and back), so a stripe lies at the same place in each. The water's tint and the light's fall
from back to belly are taken out by the photos themselves (even_light: each is brought to the middle of all), small differences in place by sliding each on to one that leads (slide), and the
middle of the lot is one clean living skin, with no glare, no shadow and no single fish's scars. The last tint they all share goes out by the belly, white in most reef fish (WHITE); a fish with a
coloured belly names its own white place (LIVING.json white [s0, s1, h0, h1]); --no-white for one with no white at all.
"""
import json, os, sys
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')      # (three forked workers, each with threads of its own, stand in each other's way)
import numpy as np
from PIL import Image
from scipy import ndimage as ND
from . import read_living as RL
from .living import body, by_hand

NX, NY = 720, 260          # the flat skin's samples: along the length, from back to belly
IN = 0.985                 # of the half depth: the outermost rim is water as much as skin
ROUNDS = 3
ODD = 0.6                  # a view whose marks follow the others' less than this share as well as most do is another pattern (young, dead, wrong kind) and is left out
WHITE = (84.0, 0.0, 2.0)   # Lab of a living fish's palest skin
BELLY = (0.35, 0.7, -0.85, -0.55)          # where that is: s from, to, h from, to. A fish coloured to the belly says its own place, LIVING.json white [s0, s1, h0, h1]
FROM_ABOVE = 0.22          # the light all photos share comes from above and pales every back; a half depth, logs. CALIBRATED on the snapper: its yellow back read 4 L* under its belly, by hand on five photos 8 to 12
SMOOTH = 0.003             # of the length: grain goes, a line 0.01 wide stays
MIRROR_C = 20.0            # a belly of more colour than this (Lab chroma) is pigment, whatever the family's skin is said to be: a red squirrelfish got a sky blue belly from 'scale edges silvery white' (25 Dec)
EDGE = 0.03                # of the length at the lips and the tail's root where the photos do not meet
VEIL = 0.9                 # of the light at the darkest spot
INTO = 8                   # samples inside the rim where a mark is read that runs on over it
RIM = 0.84                 # half depths: past this the photos see the edge, the fins' feet and the water
APART = 24.0               # Lab: nearer than this to the ground a colour is the ground's own play
LEAST, PIECE = 0.006, 0.0012       # of the side: a colour, and one piece of it, smaller than this is noise
PALE = (75.0, 34.0)        # a back lighter (L*) and less coloured (chroma) than this is a pale fish's
SOFT = 0.03                # a border wider than this (of the length) is a tint that runs out, not an edge
BANDED = 1.2               # so many times more skin wears one colour than the fitted ground
WIDE = 0.035               # of the length from a mark's edge to its middle: a broad one
MEET = 8                   # samples (0.01 of the length)
FIN_TALL = 0.6             # of the length: over the tallest fin
IRIS = (0.095, 0.48)       # luminance of an iris, and of its ring, that the style's own brightness suits: the convict surgeonfish's
EVEN = 6.0                 # Lab: a mark's field, held to this either side of its border and smoothed 0.004 of the length, draws a clean line and not the blend's crumbs
FAINT = 1.4                # APARTs: a soft tint nearer to its ground than this is shade
BLACK = (22.0, 48.0)       # L*: darker is black, lighter keeps its colour
S_, H_ = np.linspace(0, 1, NX), np.linspace(1, -1, NY)


def lin(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
def srgb(a): a = np.clip(a, 0, 1); return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)
def lab(a):
    from skimage.color import rgb2lab
    return rgb2lab(srgb(a))
def rgb(L):
    from skimage.color import lab2rgb
    return lin(np.clip(lab2rgb(L), 0, 1))


def flat(T, v, LV):
    """one view's side laid flat, linear light; under a raised fin the fish read from all of them says where its body ends"""
    e = {}
    for s in ('top', 'bot'):
        r = np.interp(RL.X, *body(LV[s]).T); z = ~T.under(s); e[s] = np.interp(S_, RL.X, r + np.interp(RL.X, RL.X[z], (getattr(v, s) - r)[z]) if z.any() else r)
    m, a = (e['top'] + e['bot']) / 2, (e['top'] - e['bot']) / 2 * IN; P = np.stack([np.broadcast_to(S_, (NY, NX)), m + H_[:, None] * a], -1)
    w = v.px(P.reshape(-1, 2)); on = ND.binary_erosion(np.asarray(Image.open(f"{v.d}/{v.q['photo']}.mask.png")) > 128, iterations=max(1, int(0.004 * v.q['L']))); on = ND.map_coordinates(on.astype(np.float32), [w[:, 1], w[:, 0]], order=1, cval=0).reshape(NY, NX) > 0.5
    U = lin(v.skin(P.reshape(-1, 2)).reshape(NY, NX, 3)).astype(np.float32)
    if on.mean() > 0.6: ix = ND.distance_transform_edt(~on, return_distances=False, return_indices=True); U = U[ix[0], ix[1]]          # past the fish's own edge the photo is water: the nearest skin stands there
    return U


def clear(U):
    """the water's veil taken off: light the water itself throws into the lens, the same over the whole fish. Every fish has one black thing on its side, the pupil: what is brighter than that there is veil"""
    return np.clip(U - veil(U), 0, None)


def light_of(U, R):
    """how U's light stands to R's: a gain a colour, sloping from back to belly -> three (at the middle, per half depth), logs"""
    q = np.log((U + 0.01) / (R + 0.01))[::4, ::4]; h = np.broadcast_to(H_[::4, None], q.shape[:2]); A = np.c_[np.ones(h.size), h.ravel()]; out = []
    for c in range(3):
        y = q[..., c].ravel(); w = np.ones(len(y))
        for _ in range(8): k = np.linalg.lstsq(A * w[:, None], y * w, rcond=None)[0]; w = 1 / np.sqrt(1 + ((y - A @ k) / 0.15) ** 2)          # (a glare or a shadow does not count)
        out.append(k)
    return np.array(out)


def even_light(U, R): k = light_of(U, R); return np.clip((U + 0.01) * np.exp(-(k[:, 0] + H_[:, None, None] * k[:, 1])) - 0.01, 0, 4)


def veil(U): return VEIL * np.percentile(U.reshape(-1, 3), 0.4, 0)


FINS = dict(d1='dorsal', d2='dorsal2', d='dorsal', an='anal', caudal='caudal', pelvic='pelvic')


def fins(T, K, LV, R):
    """each fin's colour, near its root and near its rim, on the photos that show it open, in the light the skin is read in; (the side fins lie over the skin and are clear: not read)"""
    from skimage.draw import polygon2mask
    got = {}
    for v in K:
        raw = flat(T, v, LV); z = veil(raw); k = light_of(clear(raw), R); m = np.asarray(Image.open(f"{v.d}/{v.q['photo']}.mask.png"), np.float32) / 255
        for f, e in T.fins.items():
            if f not in FINS: continue
            lo, hi = e.min(0), e.max(0); n = 70; g = np.stack(np.meshgrid(np.linspace(lo[0], hi[0], n), np.linspace(lo[1], hi[1], n)), -1); on = polygon2mask((n, n), ((e - lo) / (hi - lo) * (n - 1))[:, ::-1]); P = g[on]
            t, b = (np.interp(P[:, 0], T.x, q) for q in (T.top, T.bot)); out = np.where(P[:, 0] > 1, P[:, 0] - 1, np.maximum(P[:, 1] - t, b - P[:, 1])); ok = out > 0.012; P, out = P[ok], out[ok]
            if len(P) < 60: continue
            w = RL.to_px(v.q['p'], P, v.q['flip']); seen = ND.map_coordinates(m, [w[:, 1], w[:, 0]], order=1, cval=0) > 0.8
            if seen.mean() < 0.6: continue
            a = np.asarray(photo_(v), np.float32) / 255; c = np.stack([ND.map_coordinates(a[..., i], [w[:, 1], w[:, 0]], order=1, mode='nearest') for i in range(3)], -1); c = np.clip(lin(c) - z, 0, None) * np.exp(-(k[:, 0] + np.sign(P[:, 1:]) * 0.5 * k[:, 1])); L = lab(c[None])[0]; far = out > np.quantile(out, 0.7)
            got.setdefault(FINS[f], []).append([np.median(L[seen & ~far], 0), np.median(L[seen & far], 0) if (seen & far).sum() > 10 else [np.nan] * 3])
    return {f: dict(lab=np.nanmedian([g[0] for g in G], 0).round(1).tolist(), tip_lab=np.nanmedian([g[1] for g in G], 0).round(1).tolist(), photos=len(G)) for f, G in got.items() if len(G) >= 3}


def photo_(v): return RL.photo(v.d, v.q)


def tone(R):
    """the one mix of L, a, b that carries this fish's marks (black bars: L; blue lines on yellow: b)"""
    q = lab(R).reshape(-1, 3); q = q - q.mean(0); return np.linalg.svd(q[::7], full_matrices=False)[2][0] / q.std()


def _hats(n, k):
    """k smooth humps along n samples"""
    x = np.linspace(0, k - 1, n)[:, None] - np.arange(k); return np.interp(np.abs(x), np.linspace(0, 2, 41), [(4 - 6 * t * t + 3 * t ** 3) / 6 if t < 1 else (2 - t) ** 3 / 6 for t in np.linspace(0, 2, 41)])


def _whole(A0, B0, E, c, x, y):
    """where along the fish it lies as a whole: a fish turned a little toward the lens shows its head short and its tail long"""
    ny, nx = A0.shape
    A, B = ND.gaussian_filter(A0, 3), ND.gaussian_filter(B0, 3); u = np.linspace(0, 1, nx); best = (-9, None); m = (slice(5, -5), slice(8, -8)); a = A[m] - A[m].mean()
    for d0 in np.linspace(-0.08, 0.08, 17):
        for d1 in np.linspace(-0.08, 0.08, 17):
            for q in (-0.05, 0, 0.05):
                v = u + d0 * (1 - u) + d1 * u + 4 * q * u * (1 - u); i = v * (nx - 1); i0 = np.clip(i.astype(int), 0, nx - 2); t = np.clip(i - i0, 0, 1); b = (B[:, i0] * (1 - t) + B[:, i0 + 1] * t)[m]; b = b - b.mean()
                k_ = float((a * b).sum() / np.sqrt((b * b).sum() * (a * a).sum() + 1e-9)) - 1.0 * (d0 * d0 + d1 * d1 + q * q) / 0.08 ** 2 * 0.05
                if k_ > best[0]: best = (k_, v - u)
    c[1] = np.linalg.lstsq(E, np.broadcast_to(best[1] * (nx - 1), (ny, nx)).ravel(), rcond=None)[0]; f = (E @ c.T).T.reshape(2, ny, nx); B = ND.map_coordinates(B, [y, x + f[1]], order=1, mode='nearest'); a, best = A[m], (-9, None)
    for d0 in np.linspace(-0.08, 0.08, 9):          # (then up or down, the head and the tail each by its own: long stripes)
        for d1 in np.linspace(-0.08, 0.08, 9):
            v = (d0 * (1 - u) + d1 * u)[None] * (ny - 1); b = ND.map_coordinates(B, [y + v, x], order=1, mode='nearest')[m]; k_ = float(np.corrcoef(a.ravel(), b.ravel())[0, 1]) - 0.03 * (d0 * d0 + d1 * d1) / 0.08 ** 2
            if k_ > best[0]: best = (k_, v)
    c[0] = np.linalg.lstsq(E, np.broadcast_to(best[1], (ny, nx)).ravel(), rcond=None)[0]; return c


def slide(U, R, w, grid=(5, 11), stiff=0.02, only=3, near=False):
    """how far U's marks lie from R's (rows, columns): one smooth sheet over the whole side, a few humps each way, first by the broad marks, then the fine. (A free flow, every point its own way, tore
    the bars to rags.) near: they lie on each other already but for the last hundredth of the length: a finer sheet, no search."""
    if near: grid, stiff = (6, 22), 0.006
    k = 4; g = lambda a: ND.zoom(ND.gaussian_filter(lab(a) @ w, k / 2), 1 / k, order=1); A0, B0 = g(R), g(U); ny, nx = A0.shape; E = np.einsum('ia,jb->ijab', _hats(ny, grid[0]), _hats(nx, grid[1])).reshape(ny * nx, -1); n = E.shape[1]; c = np.zeros((2, n))
    y, x = np.mgrid[0:ny, 0:nx]; d2 = lambda m: np.diff(np.eye(m), 2, axis=0); I = [np.eye(m) for m in grid]; Z = np.r_[np.kron(d2(grid[0]), I[1]), np.kron(I[0], d2(grid[1])), 0.12 * np.eye(n)]; Z = Z.T @ Z
    first = c.copy()
    if not near: first = _whole(A0, B0, E, c, x, y); c = first.copy()
    for s, it in ((4, 10), (2, 10), (1, 10)) if near else ((8, 12), (4, 12), (1.5, 12))[:only]:
        A, B = ND.gaussian_filter(A0, s), ND.gaussian_filter(B0, s); t = A.std() + 1e-6; A, B = A / t, B / t
        for _ in range(it):
            f = (E @ c.T).T.reshape(2, ny, nx); b = ND.map_coordinates(B, [y + f[0], x + f[1]], order=1, mode='nearest'); r = A - b; r = r - ND.gaussian_filter(r, 12); q = 1 / np.sqrt(1 + (r / 0.4) ** 2); dy, dx = np.gradient(b)
            J = np.c_[E * (q * dy).reshape(-1, 1), E * (q * dx).reshape(-1, 1)]; H = J.T @ J; m = stiff * ny * nx * 0.05; H[:n, :n] += m * Z; H[n:, n:] += m * Z; rhs = J.T @ (q * r).ravel() - m * np.r_[Z @ (c[0] - first[0]), Z @ (c[1] - first[1])]
            c = c + 0.8 * np.linalg.solve(H, rhs).reshape(2, n)
    f = (E @ c.T).T.reshape(2, ny, nx) * k; return np.stack([ND.zoom(v, (NY / ny, NX / nx), order=1) for v in f])


def slid(U, f): y, x = np.mgrid[0:NY, 0:NX]; return np.stack([ND.map_coordinates(U[..., c], [y + f[0], x + f[1]], order=1, mode='nearest') for c in range(3)], -1)


def _each(f, U):
    """f over every view, three at a time (forked: the photos are not copied)"""
    import multiprocessing as mp
    global _JOB
    _JOB = (f, U)
    with mp.get_context('fork').Pool(min(3, len(U))) as P: return P.map(_one, range(len(U)))


def _one(i): return _JOB[0](_JOB[1][i])


def skin(T, K, LV, white='belly'):
    """-> (the living skin, flat, linear; every view brought to it). One fish leads: the one most like the rest. The others are slid on to it, so the middle of them all stays sharp; then the
    whole is slid to where the marks lie on the middle fish."""
    raw = [clear(flat(T, v, LV)) for v in K]; U = [u / max(np.median(u), 1e-3) * 0.2 for u in raw]; R = np.median(U, 0)
    for _ in range(ROUNDS): U = [even_light(u, R) for u in U]; R = np.median(U, 0)
    w = tone(R); g = lambda a: ND.gaussian_filter(lab(a) @ w, 4)[20:-20, 40:-40].ravel(); like = lambda W, R: np.array([np.corrcoef(g(u), g(R))[0, 1] for u in W])
    for _ in range(2): W = _each(lambda u: slid(u, slide(u, R, w, only=1)), U); R = np.median(W, 0)
    q = like(W, R); lead = int(q.argmax()); R = U[lead]; keep = q > ODD * q.max()
    for _ in range(2): F = _each(lambda u: slide(u, R, w), U); W = [slid(u, f) for u, f in zip(U, F)]; q = like(W, R); keep = q > ODD * np.median(q); R = np.median([u for u, k in zip(W, keep) if k], 0)
    for _ in range(3): N = _each(lambda u: slid(u, slide(u, R, w, near=True)), W); R = np.median([u for u, k in zip(N, keep) if k], 0)
    W = N; back = -np.median([f for f, k in zip(F, keep) if k], 0); W = np.array([slid(u, back) for u, k in zip(W, keep) if k]); R = np.median(W, 0)
    hw = -0.7
    if white: s0, s1, h0, h1 = BELLY if white == 'belly' else white; hw = (h0 + h1) / 2; z = R[(H_ > h0) & (H_ < h1)][:, (S_ > s0) & (S_ < s1)]; k = rgb(np.array(WHITE)[None, None])[0, 0] / np.median(z.reshape(-1, 3), 0)
    else: k = np.array([1.0, 1, 1])
    k = k * np.exp(-FROM_ABOVE * (H_ - hw))[:, None, None]; return R * k, W * k, lead


# ---------------------------------------------------------------- what lies on the skin
def back_share(p, h): t = np.clip((h - p[6]) / p[7] + 0.5, 0, 1); return t * t * (3 - 2 * t)          # the maker's own rule (maps.py: paint.ground.line, soft)
def shades(p, h): t = back_share(p, np.asarray(h, float))[..., None]; return p[3:6] * (1 - t) + p[:3] * t


def ground(L, ok):
    """the skin between the marks: (back colour, belly colour, line, soft) and the same laid over the side; marks are the few points that do not follow it"""
    from scipy.optimize import least_squares
    m = ok[::6, ::8]; h = np.broadcast_to(H_[::6, None], m.shape)[m]; Y = L[::6, ::8][m]; y = [np.median(Y[z], 0) for z in (h > 0.4, h < -0.4)]; best = None
    from scipy.cluster.vq import kmeans2
    for ln in (-0.5, 0, 0.5):
        for so in (0.5, 1.4):
            r = least_squares(lambda p: ((shades(p, h) - Y) / 5).ravel(), np.r_[y[0], y[1], ln, so], loss='cauchy', bounds=([-200] * 6 + [-0.8, 0.3], [200] * 6 + [0.8, 2.0]))
            if best is None or r.cost < best.cost: best = r
    q, w = kmeans2(Y, 6, seed=1, minit='++'); c = q[np.bincount(w, minlength=6).argmax()]; c = np.median(Y[np.linalg.norm(Y - c, axis=1) < APART], 0); at = lambda g: float((np.linalg.norm(Y - g, axis=1) < 0.7 * APART).mean())
    if at(c) > BANDED * at(shades(best.x, h)): best.x = np.r_[black(c), black(c), 0.0, 1.0]          # a banded fish has no one middle colour: its broadest band is the ground the others lie on
    p = best.x.copy(); p[:3], p[3:6] = black(p[:3]), black(p[3:6]); return p, np.broadcast_to(shades(p, H_)[:, None], L.shape)


def under_eye(f, eye, turns=12):
    """a mark that comes to the eye on one side and leaves it on the other goes on under it: every straight way across the eye, the better of them"""
    r = 1.5 * eye[2]; cy, cx = (1 - eye[1]) / 2 * (NY - 1), eye[0] * (NX - 1); ry, rx = r / eye[3] / 2 * (NY - 1), r * (NX - 1); y, x = np.mgrid[0:NY, 0:NX]; Y, X_ = (y - cy) / ry, (x - cx) / rx; on = np.hypot(Y, X_) < 1; Y, X_ = Y[on], X_[on]; best = np.full(len(Y), -99.0)
    for a in np.linspace(0, np.pi, turns, endpoint=False):
        dy, dx = np.sin(a), np.cos(a); b = Y * dy + X_ * dx; k = np.sqrt(np.maximum(b * b - (Y * Y + X_ * X_ - 1.1), 0)); e = [ND.map_coordinates(f, [cy + ry * (Y + t * dy), cx + rx * (X_ + t * dx)], order=1, mode='nearest') for t in (-b + k, -b - k)]; best = np.maximum(best, np.minimum(*e))
    f = f.copy(); f[on] = best; return f


def black(c):
    """what is nearly black has no colour a photo through water can tell: the blue left in it is the water's"""
    t = np.clip((c[0] - BLACK[0]) / (BLACK[1] - BLACK[0]), 0, 1); return np.array([c[0], *(np.asarray(c[1:]) * (0.1 + 0.9 * t * t * (3 - 2 * t)))])


def tone_of(on, f, G, L, W, odd=False):
    """a mark's own colour, in its core. Of a narrow one each fish's own, where it stands clearest: in the middle of them all a narrow bar is half its soft edge. odd: a piece of another colour than f was measured from: its middle, not where it is most like that one"""
    d = ND.distance_transform_edt(np.pad(on, 1))[1:-1, 1:-1]; core = d > 0.5 * d.max() if odd else on & (f >= np.quantile(f[on], 0.6)); mid = np.median(L[core], 0)
    if d.max() > WIDE * NX or not len(W): return black(mid)
    far = lambda q: np.linalg.norm(q - G[core], axis=1); return black(np.median([(lambda q: np.median(q[far(q) >= np.quantile(far(q), 0.6)], 0))(lab(u)[core]) for u in W], 0))


def layers(R, eye=None, W=()):
    """-> (ground, [{lab, field (> 0 inside), share, tint}]): the colours that are not the ground's, the one that takes most of the skin first"""
    from scipy.cluster.vq import kmeans2
    L = lab(ND.gaussian_filter(R, (SMOOTH * NX, SMOOTH * NX, 0))); s, h = np.meshgrid(S_, H_); ok = (s > EDGE) & (s < 1 - EDGE) & (np.abs(h) < RIM)
    if eye: ok &= np.hypot((s - eye[0]), (h - eye[1]) * eye[3]) > 1.5 * eye[2]
    p, G = ground(L, ok); D = L - G; far = np.linalg.norm(D, axis=2); left = ok & (far > APART); C = []
    for _ in range(5):          # the strongest colour left; what lies between it and the ground is its own soft edge
        if left.mean() < LEAST: break
        q = D[left]; c, w = kmeans2(q, min(3, len(q) // 50 + 1), seed=1, minit='++'); n = np.bincount(w, minlength=len(c)); c = c[n > 0.15 * len(q)]; c = max(c, key=np.linalg.norm); t = (D @ c) / (c @ c); off = np.linalg.norm(D - np.clip(t, 0, 1.6)[..., None] * c, axis=2)
        mine = left & (t > 0.35) & (off < np.maximum(APART, 0.45 * far))
        if mine.mean() >= LEAST: C.append(np.median(D[mine & (t > 0.7)], 0) if (mine & (t > 0.7)).sum() > 30 else c)
        left &= ~mine & ~((t > 0.2) & (off < APART))
    out = []
    for i, c in enumerate(C):
        d = [np.linalg.norm(D, axis=2), *(np.linalg.norm(D - k, axis=2) for j, k in enumerate(C) if j != i)]; f = np.min(d, 0) - np.linalg.norm(D - c, axis=2)
        if eye:      
            f = under_eye(f, eye)
        for z in (h > RIM, h < -RIM): r = np.nonzero(z[:, 0])[0]; k = r[-1] + INTO if r[0] == 0 else r[0] - INTO; f = np.where(z, np.maximum(f, f[k]), f)          # what comes to the rim runs on over it
        f = np.where(np.abs(h) > RIM - 0.12, ND.gaussian_filter1d(f, 5, axis=0), f)
        for z in (S_ < EDGE, S_ > 1 - 0.4 * EDGE): r = np.nonzero(z)[0]; k = r[-1] + INTO if r[0] == 0 else r[0] - INTO; f = np.where(z, f[:, k:k + 1], f)          # and what comes to the lips or the tail
        lab_, n = ND.label(f > 0); met = (s > EDGE) & (s < 1 - 0.4 * EDGE); a = ND.sum((f > 0) & (np.abs(h) < RIM) & met, lab_, range(1, n + 1)); inner = ND.minimum(np.where(met, np.abs(h), 9), lab_, range(1, n + 1)); keep = np.isin(lab_, 1 + np.nonzero((a >= PIECE * NX * NY) & (np.asarray(inner) < 0.7))[0]); f = np.where(keep, np.maximum(f, 1e-3), np.minimum(f, -1e-3))
        if not keep.any(): continue
        edge = ND.binary_dilation(keep) & ~keep; step = np.linalg.norm(np.stack([ND.gaussian_gradient_magnitude(L[..., k], 1) for k in range(3)], -1), axis=2)[edge].mean() * NX / np.linalg.norm(c)      # the border's steepness, whole steps a length
        soft = float(1 / max(step, 1e-3)); names, n = ND.label(keep); T_ = [tone_of(names == k + 1, f, G, L, W) for k in range(n)]; big = max(range(n), key=lambda k: (names == k + 1).sum()); left_ = set(range(n))
        while left_:          # pieces far apart may differ (an orange saddle on the snout, a lemon side): each family of like pieces is a mark
            k0 = big if big in left_ else max(left_, key=lambda k: (names == k + 1).sum()); fam = [k for k in left_ if np.linalg.norm(T_[k] - T_[k0]) < 0.8 * APART]; left_ -= set(fam); on = np.isin(names, [k + 1 for k in fam]); own = tone_of(on, f, G, L, W, k0 != big)
            if soft > SOFT and np.linalg.norm(own - np.median(G[on], 0)) < FAINT * APART: continue          # the ground's own shade, under a fin or a bulge
            out.append(dict(lab=own, field=np.where(on | ~keep, f, -1e-3), share=float(on.mean()), soft_SL=soft, pieces=len(fam)))
    out = sorted(out, key=lambda q: -q['soft_SL'])          # soft tints lie under sharp marks
    for i, q in enumerate(out):          # and where two marks meet, the lower goes on under the upper: no line of ground between them
        for u in out[i + 1:]: a, b = q['field'] > 0, u['field'] > 0; m = ND.binary_dilation(a, iterations=MEET) & ND.binary_closing(np.pad(a | b, MEET), iterations=MEET // 2)[MEET:-MEET, MEET:-MEET]; q['field'] = np.where(m, np.maximum(q['field'], 1.0), q['field'])
    return p, out


def heights(LV, P):
    """[[x, y], ...] in living.py's frame -> [[s, h], ...] as the maker reads a mark over a fin (fins._run_on): the height in half depths of the body it stands on, behind the tail's root in the root's own"""
    P = np.asarray(P, float); x = np.clip(P[:, 0], 0.002, 1); t, b = (np.interp(x, *body(LV[s]).T) for s in ('top', 'bot')); m = (t + b) / 2; return np.c_[P[:, 0], (P[:, 1] - m) / ((t - b) / 2)]


def seen(LV, O):
    """heights() undone: [[s, h], ...] -> [[x, y], ...] in living.py's frame"""
    O = np.asarray(O, float); x = np.clip(O[:, 0], 0.002, 1); t, b = (np.interp(x, *body(LV[s]).T) for s in ('top', 'bot')); return np.c_[O[:, 0], (t + b) / 2 + O[:, 1] * (t - b) / 2]


def lean(LV, s, side, back):
    """from the body's rim at s out over the fin, back by so many lengths a length of height"""
    e = body(LV['top' if side > 0 else 'bot']); y0 = float(np.interp(s, *e.T)); u = np.linspace(0, FIN_TALL, 14); x = s + back * u; rim = side * np.interp(x, *e.T); return heights(LV, np.c_[x, side * np.maximum(side * y0 + u, np.where(x < 1, rim + 0.3 * u, -9))]).round(4).tolist()          # (never back into the body it left)


def along(o, step=0.02):
    """a reader's few corners -> an outline fine enough that its straight sides stay straight in half depths"""
    o = np.asarray(o, float); return np.concatenate([np.linspace(a, b, max(2, int(np.ceil(np.linalg.norm(b - a) / step))), endpoint=False) for a, b in zip(o, np.roll(o, -1, 0))])


def paint(p, Q, src, onto_fins=0, LV=None, T=None):
    """(onto_fins, LIVING.json: the bands go on up the back and belly fins, as on a moorish idol, and lean back so many lengths a length of height; T, the outline: only where a fin stands) the maker's own words for it: ground, and one grown layer a colour (coats.py)"""
    from skimage.measure import approximate_polygon, find_contours
    from . import coats
    r = lambda v: [round(float(x), 1) for x in v]; up, lo = r(p[:3]), r(p[3:6]); M = []
    for i, q in enumerate(Q):
        f = np.pad(ND.gaussian_filter(np.clip(q['field'], -EVEN, EVEN), 3), ((int(0.18 * NY),) * 2, (0, 0)), mode='edge'); f = np.pad(f, 1, constant_values=-1.0); O = []; k = int(0.18 * NY) + 1
        for c in find_contours(f, 0.0):
            a = 0.5 * float((c[:-1, 1] * c[1:, 0] - c[1:, 1] * c[:-1, 0]).sum())
            if a * coats._SIGN < PIECE * NX * NY: continue          # (a hole, or a speck)
            c = approximate_polygon(c, 0.7)[:-1]; O.append(np.round(np.c_[(c[:, 1] - 1) / (NX - 1), (1 - 2 * (c[:, 0] - k) / (NY - 1)) * IN], 4))
        if onto_fins:          # what leaves the body by its rim runs on over the fin, back as the fin's rays lean
            for n, o in enumerate(O):
                far = np.abs(o[:, 1]) > 1.25; e = []
                if T is not None: far &= np.where(o[:, 1] > 0, *(np.interp(o[:, 0], RL.X, T.under(k).astype(float)) > 0.5 for k in ('top', 'bot')))
                for j, (s, h) in enumerate(o):
                    if not far[j]: e.append([s, h]); continue
                    run = lean(LV, s, np.sign(h), onto_fins); e += (run if not far[j - 1] else []) + [run[-1]] + (run[::-1] if not far[(j + 1) % len(o)] else [])
                O[n] = np.round(np.array(e), 4)
        O = [o.tolist() for o in O]
        if O: M.append(coats._mark(dict(name=f'colour {i + 1}, {len(O)} pieces', fins=bool(onto_fins), **(dict(fade_SL=round(q['soft_SL'] / 2, 3)) if q['soft_SL'] > SOFT else {})), q['lab'], O, src))
    return dict(ground=dict(back=dict(lab=up), belly=dict(lab=lo), line=round(float(p[6]), 3), soft=round(float(p[7]), 3), _origin=src), marks=M)


def retone(LV, M):
    """a colour the reader corrects against the photos: LIVING.json marks_tone [{at [s, h], lab, from}], for the topmost mark that holds that point"""
    from skimage.measure import points_in_poly
    for q in LV.get('marks_tone', []):
        for m in reversed(M):
            if any(points_in_poly([q['at']], o)[0] for o in m['prepattern']['outlines']): m['lab'] = list(q['lab']); m['_tone'] = 'by eye: ' + q['from']; break
    return M


def reground(LV, P):
    """the ground set right by a reader, where the photos mix a kept fish's colours with a wild one's: LIVING.json ground_tone {back, belly, from}"""
    q = LV.get('ground_tone')
    if q: P['ground']['back']['lab'], P['ground']['belly']['lab'], P['ground']['_tone'] = list(q['back']), list(q['belly']), 'by eye: ' + q['from']
    if LV.get('living'): P['ground']['living'] = LV['living']
    return P


def lies(LV, q):
    """how a mark's pigment lies, for the maker's coat/pigment.py: LIVING.json living (true, or {calm, cell}) for all its marks, and a mark's own `thin` [[x, y, reach, how much], ...]: where a reader sees it
    run thin on the living fish. (Every mark of one even colour from edge to edge: "does not look grown", Gary, 26 Dec.)"""
    w = q.get('living', LV.get('living'))
    if not w: return None
    w = dict(w) if isinstance(w, dict) else {}
    if q.get('thin'): t = np.asarray(q['thin'], float); w['thin'] = np.c_[heights(LV, t[:, :2]), t[:, 2:]].round(4).tolist()
    if (w.get('seams') or {}).get('at'): t = np.asarray(w['seams']['at'], float); w['seams'] = dict(w['seams'], at=np.c_[heights(LV, t[:, :2]), t[:, 2:]].round(4).tolist())
    return w or True


def by_eye(LV, M):
    """small marks where the photos do not meet (the tail's root, the lips), seen on most of them and placed by a reader: LIVING.json marks_seen [{name, from, dots [[s, h, half length, half height], ...] or
    outlines [[[x, y], ...], ...] in living.py's frame, fins true if it lies on them, as_drawn true: its outline is not evened. From the side a flat forehead is a sliver: evening by .003 of the
    length moved a squirrelfish's silver stripes sideways by more than their own width, 28 Dec; or, better on a brow or a back,
    above [[[x, z], ...], ...]: drawn from above, z out from the midline in body lengths, under 0 across it}], in the colour of the darkest mark read"""
    from . import coats
    from .one_photo import calm
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False); dark = min((m['lab'] for m in M), key=lambda c: c[0], default=[14.0, 0, 0])
    out = [coats._mark(dict(name=q['name'], fins=bool(q.get('fins')), living=lies(LV, q), **{k: q[k] for k in ('fade_SL', 'airbrush', 'heart', 'dense', 'shine', 'own_hue') if k in q}), q.get('lab', dark), [along(o).round(4).tolist() for o in q['above']] if q.get('above') else [heights(LV, along(o if q.get('as_drawn') else calm(o))).round(4).tolist() for o in q['outlines']] if q.get('outlines') else [np.round(np.c_[s + ds * np.cos(a), h + dh * np.sin(a)], 4).tolist() for s, h, ds, dh in q['dots']], 'MEASURED, by eye: ' + q['from']) for q in LV.get('marks_seen', [])]
    for m, q in zip(out, LV.get('marks_seen', [])):
        if q.get('above'): m['prepattern']['above'] = True; m['run_on'] = False
        if m['run_on']: m['prepattern']['seen'] = [seen(LV, o).round(4).tolist() for o in m['prepattern']['outlines']]
    return out


def grown_rows(LV):
    """the scales' own pattern, measured on the photos and grown on the scale rows: LIVING.json scale_lines {lab, from, soft, rows (coats.rows)}. With `reach` in place of `rows` the maker's own scales carry it (corrected)"""
    from . import coats
    q = LV.get('scale_lines'); q = q if (q or {}).get('rows') else None; return [coats._mark(dict(name='scale lines', fins=False, soft=q.get('soft', 0.25)), q['lab'], coats.rows(dict(q['rows'], half=[[x, float((np.interp(x, *body(LV['top']).T) - np.interp(x, *body(LV['bot']).T)) / 2)] for x in np.linspace(0.05, 1, 40)])), 'MEASURED spacing, the lines grown on the scale rows: ' + q['from'])] if q else []


def corrected(LV, P, read_fins):
    """the machine's reading with a reader's words over it; marks_read {keep: false, from}: a coat whose marks the machine can not tell from the fins and the water, all placed by the reader"""
    P = reground(LV, P); M = P['marks'] if (LV.get('marks_read') or {}).get('keep', True) else []
    q = LV.get('scale_lines')          # each scale in two tones, a pale free edge that reaches `reach` [back, belly] scale lengths into it: the maker's skin.pale_edge
    if q and q.get('reach'): P['ground']['scales'] = {k: q[k] for k in ('lab', 'reach', 'soft', 'share') if k in q}
    M = retone(LV, M); P['marks'] = grown_rows(LV) + M + by_eye(LV, M); P['eye'] = LV.get('iris'); P['fins'] = {**read_fins, **seen_fins(LV)}; return P


def by_reader(LV):
    """a coat read whole by a reader off one sharp photo (LIVING.json ground_tone, marks_seen, fins_seen, iris), where no blend of many is needed or can hold its stripes"""
    q = LV['ground_tone']; g = dict(back={}, belly={}, line=q.get('line', -0.3), soft=q.get('soft', 1.0), _origin='MEASURED by a reader: ' + q['from'])
    return corrected(dict(LV, marks_read=dict(keep=False)), dict(ground=g, marks=[]), {})


def seen_fins(LV):
    """a fin too few photos show open, or a clear one the machine does not read: its colour by a reader, LIVING.json fins_seen {fin: {lab, tip_lab, from}, and what else he reads on it: film (0 clear to 1 solid), web, ray, ray_film, rims, lead, root, as record.py takes them}"""
    return {f: dict(lab=q['lab'], tip_lab=q.get('tip_lab', q['lab']), photos='by eye, ' + q['from'], **{k: q[k] for k in ('film', 'web', 'ray', 'ray_film', 'hem', 'rims', 'split', 'lead', 'root') if k in q}) for f, q in (LV.get('fins_seen') or {}).items()}


def drawn(p, M):
    """the paint laid flat again: what a reader holds beside the skin"""
    from skimage.draw import polygon
    I = np.repeat(shades(p, H_)[:, None], NX, 1)
    for m in M:
        if m['prepattern'].get('above'): continue      # (drawn from above: no side view holds it)
        a = np.zeros((NY, NX), np.float32)
        for o in m['prepattern']['outlines']: o = np.array(o); a[polygon((1 - o[:, 1] / IN) / 2 * (NY - 1), o[:, 0] * (NX - 1), a.shape)] = 1
        a = ND.gaussian_filter(a, max(m.get('fade_SL', 0) * NX / 2, 0.7))[..., None]; I = I * (1 - a) + np.array(m['lab']) * a
    return rgb(I)


def dark_eye(E):
    """a style gives every fish one bright iris; a fish whose iris is dark (a foxface's lies black in its black mask) says how much darker: paint.eye.look bright, ring (creature_maker eye_look.maps.styled_iris)"""
    l = lambda h: float(lin(np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])) @ [0.2126, 0.7152, 0.0722]); g = lambda h, of: round(float(np.clip(l(h) / of, 0.06, 1)), 2)
    return dict(bright=g(E['iris'], IRIS[0]), ring=g(E.get('iris_ring', E['iris']), IRIS[1])) if l(E['iris']) < 0.5 * IRIS[0] else None


def dress(D, P):
    """a record in the paint read: ground, marks and the fins that were read; what the photos do not show (eye, teeth, side fin, how clear a fin is) stays. Eight steps of ready.py count it as its own."""
    import copy
    D, P = copy.deepcopy(D), copy.deepcopy(P); A = D['record']['paint']; o = P['ground']['_origin']; G = A['ground']; back, belly = P['ground']['back']['lab'], P['ground']['belly']['lab']
    for k, v in (('back', back), ('belly', belly)): G[k] = dict(G.get(k) or {}, lab=v)
    G.update(line=P['ground']['line'], soft=P['ground']['soft'], shade=dict(back_L=back[0], belly_L=belly[0]), _origin=o); G.pop('regions', None); G.pop('scales', None); G.pop('living', None); G.update({k: P['ground'][k] for k in ('scales', 'living') if k in P['ground']}); A['marks'] = P['marks']; A['_origin_marks'] = o; F = A.setdefault('fins', {})
    for k, v in P['fins'].items(): F[k] = dict(F.get(k) or {}, lab=v['lab'], tip_lab=v['tip_lab'], **{q: v[q] for q in ('film', 'web', 'ray', 'ray_film', 'hem', 'rims', 'split', 'lead', 'root') if q in v}, _origin=f"{o}; {v['photos']}" + (' photos show it open' if isinstance(v['photos'], int) else ''))
    if P.get('eye'): A['eye'] = dict(A.get('eye') or {}, **P['eye']); A['eye'].pop('look', None); d = dark_eye(P['eye']); A['eye'].update(dict(look=d) if d else {})
    if np.hypot(*belly[1:]) > MIRROR_C and 'silver' in str((D['record'].get('skin') or {}).get('type', '')): D['record']['skin']['type'] = 'pigmented'; D['record']['skin']['_origin_type'] = f'{o}: a coloured belly is no mirror (its scale edges may shine: scale_lines)'
    ax = D['record'].get('outline', {}).get('_living_axis')
    for m in A['marks']:          # what runs on over a fin lies there where the reader saw it (fins._run_on)
        q = m['prepattern'].pop('seen', None)
        if q and ax: SL = float(D['record']['outline']['end']); m['prepattern']['places'] = [[[x, round(y + (ax[0] + (ax[1] - ax[0]) * x) / SL, 4)] for x, y in o] for o in q]
    if P['fins']: F['all'] = dict(F.get('all') or {}, lab=np.median([v['lab'] for v in P['fins'].values()], 0).round(1).tolist())
    if back[0] > PALE[0] and np.hypot(*back[1:]) < PALE[1]: D['record'].setdefault('style', {})['pure'] = 0.35          # a pale fish stays pale: the style would take its tint to a full colour
    if (D['record'].get('_hand') or {}).get('laid'): by_hand(D['record'], D['record']['_hand']['laid'])          # what a finisher says is laid last, over the photos' colours too
    return D


def main(a):
    if a[0] == 'hand': os.makedirs(a[2], exist_ok=True); json.dump(by_reader(json.load(open(a[1]))), open(a[2] + '/paint.json', 'w'), indent=1); return 0
    if a[0] == 'dress':
        D = dress(json.load(open(a[1])), json.load(open(a[2]))); D['record']['paint']['as_seen'] = True; json.dump(D, open(a[3], 'w'), indent=1); return 0
    D = json.load(open(a[0])); T = RL.Outline(D); K = RL.consensus(T, RL.views(T, a[1])); LV = json.load(open(a[2])); os.makedirs(a[3], exist_ok=True); R, U, lead = skin(T, K, LV, None if "--no-white" in a else LV.get('white', 'belly'))
    im = lambda q: Image.fromarray((srgb(q) * 255).astype(np.uint8)); im(R).save(a[3] + '/skin.png'); n = -(-len(U) // 4); S = Image.new('RGB', (4 * NX // 2, n * NY // 2))
    for i, u in enumerate(U): S.paste(im(u).resize((NX // 2, NY // 2)), (i % 4 * NX // 2, i // 4 * NY // 2))
    S.save(a[3] + '/views.jpg'); np.save(a[3] + '/skin.npy', R.astype(np.float32)); e = LV.get('eye') or LV.get('eye_seen'); eye = None
    if e: x = e['x']; t, b = (float(np.interp(x, *body(LV[s]).T)) for s in ('top', 'bot')); eye = (x, (2 * e['y'] - t - b) / (t - b), e.get('R', T.eye[2]), (t - b) / 2)
    p, Q = layers(R, eye, U); P = paint(p, Q, f"MEASURED: the middle of {len(U)} living fish, iNaturalist (species_tracer.read_coat); photos as in the living shape", LV.get('onto_fins', 0), LV, T); P = corrected(LV, P, fins(T, K, LV, R)); json.dump(P, open(a[3] + '/paint.json', 'w'), indent=1); im(np.r_[R, drawn(p, P['marks'])]).save(a[3] + '/read.png')
    np.save(a[3] + '/views.npy', U.astype(np.float16)); print(P['fins']); print(P['ground']['back']['lab'], P['ground']['belly']['lab'], P['ground']['line'], [(np.round(q['lab']).tolist(), q['pieces'], round(q['share'], 3), round(q['soft_SL'], 3)) for q in Q]); print(len(U), 'of', len(K), 'views, led by', K[lead].q['photo']); return 0


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))

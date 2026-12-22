#!/usr/bin/env python3
"""coral_kit.py 0.1.0 (reef life, 22 Dec 2026): the reef's small corals, redone from scratch as a kit of eight colonies (plans/look/REDO_DEC22.md).
Five shape words only (table, antler, dome, fingers, fan), each readable at 6 m, with thick rounded edges and one paint box.
Every colony is GROWN as a skeleton or a shell and then given ONE closed skin: a distance field with soft joins, cut once at a few mm. So no part is stuck on another, no
edge is thinner than MIN_R, and a coarser detail level is the same skin with fewer triangles, never another colony.
Paint is three tones of one hue family laid by growth: old skin low and in the clefts, living skin over it, new growth at the tips and rims.
usage: coral_kit.py <out dir> [name ...]     writes <name>.npz (V y-up metres, F, C linear 0..1, N) ; import: build(name) -> V, F, C
"""
import os, sys
import numpy as np
from skimage import measure
from scipy import ndimage, sparse

MIN_R = 0.011          # thinnest half width anywhere (2.2 cm: two pixels at 8 m in a 1080 frame)
BIG = 9.0

def srgb(h): c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

# ---------------------------------------------------------------- skin: a distance field on a grid
class Skin:
    def __init__(self, lo, hi, h):
        self.h = h; self.lo = np.array(lo, float) - 5 * h; n = np.ceil((np.array(hi) + 5 * h - self.lo) / h).astype(int) + 1
        self.D = np.full(n, BIG, np.float32); self.T = np.full(n, 1.0, np.float32)     # distance to the skin; distance to the nearest growing tip (metres)
    def axes(self, i0, i1): return np.meshgrid(*[self.lo[a] + self.h * np.arange(i0[a], i1[a]) for a in range(3)], indexing="ij")
    def box(self, lo, hi, pad):
        i0 = np.maximum(np.floor((np.array(lo) - pad - self.lo) / self.h).astype(int), 0); i1 = np.minimum(np.ceil((np.array(hi) + pad - self.lo) / self.h).astype(int) + 1, self.D.shape)
        return i0, i1, tuple(slice(a, b) for a, b in zip(i0, i1))
    def join(self, sl, d, k):      # soft union: a fillet of size k where two parts meet
        o = self.D[sl]; q = np.clip(.5 + .5 * (o - d) / k, 0, 1); self.D[sl] = o * (1 - q) + d * q - k * q * (1 - q)
    def cone(self, a, b, ra, rb, k):
        a, b = np.array(a, float), np.array(b, float); i0, i1, sl = self.box(np.minimum(a, b), np.maximum(a, b), max(ra, rb) + k * 1.5 + self.h); X = self.axes(i0, i1)
        v = b - a; t = np.clip(sum((X[i] - a[i]) * v[i] for i in range(3)) / max(v @ v, 1e-9), 0, 1)
        self.join(sl, np.sqrt(sum((X[i] - a[i] - t * v[i]) ** 2 for i in range(3))) - (ra + (rb - ra) * t), k)
    def mesh(self):
        V, F, _, _ = measure.marching_cubes(np.pad(self.D, 1, constant_values=BIG), 0.0); V = V - 1
        V = V * self.h + self.lo; return V, F

def relax(V, F, n=6, l=.5, m=-.53):      # Taubin smoothing: takes the grid steps out, keeps the size
    E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0); N = len(V)
    A = sparse.coo_matrix((np.ones(2 * len(E)), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), (N, N)).tocsr(); W = sparse.diags(1 / np.asarray(A.sum(1)).ravel()) @ A
    for i in range(n):
        for s in (l, m): V = V + s * (W @ V - V)
    return V, W

def normals(V, F):
    f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V)
    for i in range(3): np.add.at(N, F[:, i], f)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)

def biggest(V, F):      # one body only: a crumb the cut left behind is not coral
    n, l = sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (len(V), len(V))), directed=False)
    k = l == np.bincount(l).argmax(); m = np.cumsum(k) - 1; F = F[k[F].all(1)]; return V[k], m[F]

def deep(S, V, r):      # how much of a ball of radius r round each point is coral: about .5 on a flat, more in a cleft, less on a tip
    o = ndimage.gaussian_filter((S.D < 0).astype(np.float32), r / S.h / 1.5); return ndimage.map_coordinates(o, ((V - S.lo) / S.h).T, order=1, mode="nearest")

def paint(V, F, S, new, old, live, tip, cleft=.05):
    """new = 0..1 share of new growth; old, live, tip = the three tones."""
    c = np.clip((deep(S, V, cleft) - .42) / .35, 0, 1); h = np.clip((V[:, 1] - V[:, 1].min()) / np.ptp(V[:, 1]), 0, 1)
    a = np.clip(np.clip(.15 + 1.5 * h, 0, 1) * (1 - .75 * c), 0, 1)[:, None]; C = srgb(old) * (1 - a) + srgb(live) * a; t = (new ** 1.3 * (1 - .5 * c))[:, None]; return C * (1 - t) + srgb(tip) * t

def finish(S, new_fn, tones, cleft=.05, sm=6):
    V, F = S.mesh(); V, F = biggest(V, F); V, W = relax(V, F, sm); C = paint(V, F, S, np.clip(new_fn(V), 0, 1), *tones, cleft=cleft)
    for i in range(4): C = .5 * C + .5 * (W @ C)
    return V, F, C

# ---------------------------------------------------------------- growth
def rot(v, ax, a): ax = ax / np.linalg.norm(ax); return v * np.cos(a) + np.cross(ax, v) * np.sin(a) + ax * (ax @ v) * (1 - np.cos(a))
def unit(v): return v / (np.linalg.norm(v) + 1e-12)

def antler(rng, stems, height, spread, r0, forks, up, gap=2.3, open_=.62, taper=.84, L0=None):
    """Forking stems from one foot. A shoot keeps going where there is room and stops short of its neighbours; every end is blunt."""
    seg, tips = [], []; nodes = []; L0 = L0 or height * .42
    def clear(o, p, r, own):      # crowded = growing TOWARD a neighbour that is already close; two stems parting from one foot are not
        for q, s, i in nodes:
            if i not in own and (d := np.linalg.norm(p - q)) < gap * (r + s) * .5 + .3 * r and d < np.linalg.norm(o - q): return False
        return True
    q = [];
    for i in range(stems):
        a = 2 * np.pi * (i + .35 * rng.uniform(-1, 1)) / max(stems - (1 if stems > 4 else 0), 1); s = 0 if (stems > 4 and i == stems - 1) else rng.uniform(.75, 1)
        q.append((np.array([np.cos(a) * r0 * 1.1 * s, 0, np.sin(a) * r0 * 1.1 * s]), unit(np.array([np.cos(a) * spread * s, 1, np.sin(a) * spread * s])), r0 * rng.uniform(.88, 1.08), L0 * rng.uniform(.8, 1.15), 0, (i,), rng.uniform(0, np.pi)))
    k = stems
    while q:
        q.sort(key=lambda s: s[4]); p, d, r, L, g, own, roll = q.pop(0); n = max(3, int(L / (r * .8))); st = L / n; w = unit(np.cross(d, rng.normal(size=3))); r1 = max(r * taper, MIN_R * 1.25); stop = False; mine = [p]
        for j in range(n):
            d = unit(d + up * st / height * np.array([0, 1, 0]) + w * .10 * np.sin(3 * j / n + roll)); e = p + d * st
            if e[1] > height or (j > 0 and not clear(p, e, r1, own)): stop = True; break
            a, b = r + (r1 - r) * j / n, r + (r1 - r) * (j + 1) / n; seg.append((p, e, a, b)); p = e; mine.append(p)
        for m in mine[1:]: nodes.append((m, r1, own[-1]))
        if stop or g >= forks: tips.append((p, r1)); continue
        ax = unit(np.cross(d, unit(np.array([np.cos(roll), .15, np.sin(roll)])))); f = open_ * rng.uniform(.85, 1.15); part = rng.uniform(.38, .62)
        for s, sh in ((1, part), (-1, 1 - part)):
            k += 1; q.append((p, unit(rot(d, ax, s * f * 2 * (1 - sh) * .62)), r1 * (.93 if sh > .5 else .88), L * rng.uniform(.66, .88), g + 1, own + (k,), roll + np.pi / 2 + rng.uniform(-.5, .5)))
    return seg, tips

def skin_branches(seg, tips, h, k, foot, tones, glow, extra=None):
    P = np.array([s[0] for s in seg] + [s[1] for s in seg]); R = max(max(s[2:]) for s in seg); f = foot
    S = Skin(np.minimum(P.min(0) - R, [-f, -.05, -f]), np.maximum(P.max(0) + R * 1.4, [f, 0, f]), h)
    for a, b, ra, rb in seg: S.cone(a, b, ra, rb, k)
    for p, r in tips: S.cone(p, p, r * 1.13, r * 1.13, k * .8)      # a growing end swells a little: blunt, never a spike
    S.cone([0, -.02, 0], [0, .012, 0], foot * .72, foot * .55, k * 2.5)      # the foot it holds the rock with
    if extra: extra(S)
    T = np.array([t[0] for t in tips])
    from scipy.spatial import cKDTree; tree = cKDTree(T); return S, (lambda V: np.exp(-np.maximum(tree.query(V)[0] - R * .55, 0) / glow))

def plate(S, c, R, rng, t=.017, dish=.12, lobes=5, ruffle=.018, tilt=(0, 0), k=.03):
    """One table: a lobed, dished sheet with a rim that waves more the farther it grew. t = half thickness. Returns share-of-radius for paint."""
    i0, i1, sl = S.box([c[0] - R * 1.35, c[1] - .2 * R - .1, c[2] - R * 1.35], [c[0] + R * 1.35, c[1] + .5 * R + .1, c[2] + R * 1.35], .02); X, Y, Z = S.axes(i0, i1); x, z = X - c[0], Z - c[2]; th = np.arctan2(z, x); ro = np.hypot(x, z)
    ph = rng.uniform(0, 6.28, 8); A = lambda n, i: np.cos(n * th + ph[i])
    Rt = R * (1 + .10 * A(2, 0) + .085 * A(lobes, 1) + .045 * A(lobes * 2 + 1, 2) - .11 * (.5 + .5 * A(lobes, 3)) ** 5); u = ro / Rt
    zs = c[1] + dish * R * (ro / R) ** 2 + tilt[0] * x + tilt[1] * z + ruffle * np.clip(u, 0, 1.15) ** 4 * (A(lobes + 2, 4) + .6 * A(2 * lobes + 3, 5)) + .003 * np.clip(u * 4 - 3.0, 0, 1) * np.cos((7 * lobes) * th + 3 * np.sin(4 * u + ph[6]))
    sl_ = 2 * dish * u * .8 + ruffle / R * 3 * u ** 2; dz = (Y - zs) / np.sqrt(1 + sl_ ** 2); tt = t * (1.25 - .3 * np.clip(u, 0, 1)); d = np.hypot(np.maximum(ro - (Rt - tt), 0) * .92, dz) - tt; S.join(sl, d, k)
    return lambda V: np.hypot(V[:, 0] - c[0], V[:, 2] - c[2]) / (R * (1 + .10 * np.cos(2 * np.arctan2(V[:, 2] - c[2], V[:, 0] - c[0]) + ph[0])))

def meander(V, F, W, wave, seed, steps=70):      # labyrinth of ridge and valley grown on the dome itself (short push, longer pull)
    e = np.linalg.norm(V[F[:, 0]] - V[F[:, 1]], axis=1).mean(); n = max(2, int((wave * .23 / e) ** 2)); x = np.random.default_rng(seed).normal(size=len(V))
    def blur(y, m):
        for _ in range(m): y = .4 * y + .6 * (W @ y)
        return y
    for i in range(steps): a = blur(x, n); b = blur(a, int(n * 1.8)); y = a - b; x = np.tanh(2.2 * y / (y.std() + 1e-9))
    return blur(x, max(1, n // 5))

# ---------------------------------------------------------------- the kit
TONES = {"cream": ("#7f7699", "#e2cfa4", "#fbf4dc"), "teal": ("#2f6474", "#58aaa6", "#c4ecd9"), "orange": ("#8c3a3a", "#ee7a3c", "#ffc98a"), "lilac": ("#5a5690", "#9c8fce", "#e6dcf6"),
         "ochre": ("#80708c", "#dcb074", "#f8e8b8"), "sage": ("#5a7f88", "#b4cf94", "#f0f2cc"), "rose": ("#7a3f6c", "#cf7596", "#fbc9c4")}

def table(rng, tone, R=.45, H=.26):
    S = Skin([-R * 1.4, -.05, -R * 1.4], [R * 1.4, H + .5 * R, R * 1.4], .0062); off = np.array([.12 * R, 0, -.06 * R])
    S.cone([0, -.03, 0], [0, .03, 0], .115, .085, .05); S.cone([0, .02, 0], off * .6 + [0, H * .62, 0], .075, .062, .04); S.cone(off * .6 + [0, H * .6, 0], off + [0, H - .035, 0], .062, .05, .04)
    u = plate(S, off + [0, H, 0], R, rng, tilt=(.07, .04), k=.05)
    return finish(S, lambda V: np.clip((u(V) - .72) / .3, 0, 1) * (V[:, 1] > H * .8), TONES[tone], .07)

def tiers(rng, tone, R=.34):
    S = Skin([-R * 1.9, -.05, -R * 1.9], [R * 1.9, .72, R * 1.9], .0062); U = []; c = np.zeros(3); a = rng.uniform(0, 6.28)
    S.cone([0, -.03, 0], [0, .05, 0], .13, .10, .05); y = [.14, .31, .46]; rr = [1, .78, .52]
    for i in range(3):
        n0 = np.array([np.cos(a + i * 2.3), 0, np.sin(a + i * 2.3)]) * R * (.30, .52, .30)[i] + [0, y[i], 0]; n = n0; S.cone(c, n - [0, .02, 0], (.095, .075, .06)[i], (.055, .045, .035)[i], .05); U.append((plate(S, n, R * rr[i], rng, t=.0165, lobes=4 + i % 2, ruffle=.015, dish=.15, tilt=tuple(rng.uniform(-.1, .1, 2)), k=.04), n[1])); c = n
    def new(V):
        d = np.stack([abs(V[:, 1] - n - .03) for _, n in U], 1).argmin(1); return np.choose(d, [np.clip((u(V) - .72) / .3, 0, 1) for u, _ in U]) * (V[:, 1] > .11)
    return finish(S, new, TONES[tone], .06)

def thicket(rng, tone, **k):
    a = dict(stems=8, height=.56, spread=.95, r0=.041, forks=4, up=.8, open_=.9, taper=.87, L0=.17, gap=1.9); a.update(k); seg, tips = antler(rng, **a); S, new = skin_branches(seg, tips, .0062, .022, .14, TONES[tone], .05); return finish(S, new, TONES[tone], .045)

def fingers(rng, tone, n=17, R=.27, H=.42):
    seg, tips = [], []; g = np.pi * (3 - 5 ** .5)
    for i in range(n):
        s = ((i + .4) / n) ** .5; a = i * g + rng.uniform(-.25, .25); r = .044 * rng.uniform(.88, 1.12) * (1.08 - .22 * s); top = H * (1 - .55 * s * s) * rng.uniform(.72, 1.05); b = np.array([np.cos(a) * s * R * .5, .0, np.sin(a) * s * R * .5]); e = np.array([np.cos(a) * s * R * 1.08, top, np.sin(a) * s * R * 1.08]); m = (b + e) / 2 + [np.cos(a) * .02 * s, -.0, np.sin(a) * .02 * s]
        seg += [(b, m, r * 1.05, r), (m, e, r, r * .86)]; tips.append((e, r * .84))
    S, new = skin_branches(seg, tips, .0058, .02, R * .95, TONES[tone], .07); return finish(S, new, TONES[tone], .05)

def brain(rng, tone, R=.30, H=.30):
    S = Skin([-R * 1.3, -.06, -R * 1.3], [R * 1.3, H * 1.3, R * 1.3], .0056); X, Y, Z = S.axes([0, 0, 0], S.D.shape); th = np.arctan2(Z, X); w = 1 + .05 * np.cos(2 * th + 1) + .035 * np.cos(3 * th + 2.2); y0 = H * .34      # widest a third of the way up: the rim tucks under
    q = np.sqrt((X / (R * w)) ** 2 + (Z / (R * w)) ** 2 + np.where(Y > y0, ((Y - y0) / (H - y0)), (y0 - Y) / (y0 * 1.75)) ** 2); S.D = ((q - 1) * min(R, H) * .8).astype(np.float32); S.cone([0, -.05, 0], [0, .02, 0], R * .74, R * .7, .04)
    V, F = S.mesh(); V, F = biggest(V, F); V, W = relax(V, F, 6); N = normals(V, F); m = meander(V, F, W, .078, int(rng.integers(1e6))); f = np.clip((V[:, 1] - .02) / .05, 0, 1); V = V + N * (.012 * m * f)[:, None]; V, W = relax(V, F, 2)
    t = TONES[tone]; g = np.clip(.62 + .55 * m, 0, 1)[:, None]; h = np.clip(V[:, 1] / H * 1.5, 0, 1)[:, None]; C = srgb(t[0]) * (1 - g) + (srgb(t[1]) * (1 - .45 * h) + srgb(t[2]) * .45 * h) * g; C = C * (.72 + .28 * h); return V, F, C

def lobes(rng, tone, R=.34, n=15):
    S = Skin([-R * 1.5, -.05, -R * 1.5], [R * 1.5, R * 1.5, R * 1.5], .0062); g = np.pi * (3 - 5 ** .5); T = []
    for i in range(n):
        s = ((i + .15) / n) ** .5; a = i * g + rng.uniform(-.3, .3); r = R * (.44 - .15 * s) * rng.uniform(.85, 1.15); y = R * .80 * (1 - s * s * .85) * rng.uniform(.9, 1.08); p = np.array([np.cos(a) * s * R * .82, max(y, r * .75), np.sin(a) * s * R * .82]); S.cone(p * [.55, .1, .55], p, r * .8, r, .03); T.append((p, r))
    def new(V): return np.max([np.exp(-np.maximum(np.linalg.norm(V - (p + [0, r * .8, 0]), axis=1) - r * .2, 0) / (r * .55)) for p, r in T], 0) * .8
    return finish(S, new, TONES[tone], .06)

def fan(rng, tone, W=.42, H=.78):
    """A net of ribs in one gently curved plane: ribs reach for open water (space colonisation), thick at the foot, never under MIN_R, holes a hand wide."""
    pts = [];
    while len(pts) < 1500:
        x, y = rng.uniform(-1, 1), rng.uniform(.10, 1); e = np.sqrt(np.clip(1 - ((y - .56) / .46) ** 2, 0, 1)) * (.92 + .08 * np.cos(5 * x + 1)) - .16 * np.exp(-((x - .25) / .12) ** 2) * (y > .75)
        if abs(x) < e: pts.append((x * W, y * H))
    A = np.array(pts); N = [np.array([0, .0])]; par = [-1]; st = .02; alive = np.ones(len(A), bool)
    while N[-1][1] < .12 * H: N.append(N[-1] + [0.004, st]); par.append(len(N) - 2)
    for _ in range(90):
        P = np.array(N); d = np.linalg.norm(A[:, None] - P[None], axis=2); j = d.argmin(1); m = d.min(1); alive &= m > .030
        if not alive.any(): break
        for i in np.unique(j[alive]):
            v = unit((A[alive & (j == i)] - P[i])).sum(0) if False else ((A[alive & (j == i)] - P[i]) / m[alive & (j == i)][:, None]).sum(0); q = P[i] + unit(unit(v) + rng.normal(size=2) * .12) * st
            if np.linalg.norm(np.array(N) - q, axis=1).min() > st * .62: N.append(q); par.append(int(i))
    while True:      # a side shoot shorter than four steps never made it: no stubs on the ribs
        n = len(N); ch = [[] for _ in range(n)]
        for i in range(1, n): ch[par[i]].append(i)
        cut = set()
        for i in range(1, n):
            if ch[i]: continue
            c = [i]
            while len(ch[par[c[-1]]]) == 1 and par[c[-1]] > 0: c.append(par[c[-1]])
            if len(c) < 4: cut |= set(c)
        if not cut: break
        keep = [i for i in range(n) if i not in cut]; mp = {o: j for j, o in enumerate(keep)}; N = [N[i] for i in keep]; par = [-1 if par[i] < 0 else mp[par[i]] for i in keep]
    n = len(N); load = np.zeros(n)
    kids = np.bincount([p for p in par if p >= 0], minlength=n); load[kids == 0] = 1
    for i in range(n - 1, 0, -1): load[par[i]] += load[i]
    r = np.clip(.0085 * load ** .36, MIN_R, .034); bend = lambda p: np.array([p[0], p[1], .16 * (p[0] / W) ** 2 * W + .05 * np.sin(p[1] / H * 3) - .0]); seg = [(bend(N[par[i]]), bend(N[i]), r[par[i]], r[i]) for i in range(1, n)]; tips = [(bend(N[i]), r[i] * 1.05) for i in range(n) if kids[i] == 0]
    S, new = skin_branches(seg, tips, .0056, .012, .085, TONES[tone], .05); return finish(S, lambda V: np.clip(new(V) * .8 + .3 * np.clip(V[:, 1] / H - .3, 0, 1), 0, 1), TONES[tone], .035, 5)

KIT = {"table": (table, "orange", 3), "tiers": (tiers, "lilac", 5), "thicket": (thicket, "cream", 2), "bush": (lambda g, t: thicket(g, t, stems=10, height=.36, spread=1.7, r0=.029, forks=4, up=1.0, L0=.13, open_=.9, taper=.89, gap=1.9), "teal", 4),
       "fingers": (fingers, "lilac", 1), "brain": (brain, "sage", 7), "lobes": (lobes, "ochre", 6), "fan": (fan, "rose", 9)}
def build(name, tone=None, seed=None): f, t, s = KIT[name]; return f(np.random.default_rng(seed or s), tone or t)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for n in sys.argv[2:] or KIT:
        V, F, C = build(n); np.savez_compressed(os.path.join(out, n + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4"), N=normals(V, F).astype("f4")); print("KIT %-8s %6d tris  %.2f x %.2f x %.2f m" % (n, len(F), *np.ptp(V, axis=0)))

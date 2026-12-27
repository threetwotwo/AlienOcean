#!/usr/bin/env python3
"""coral_kit.py 0.4.0 (reef life, 22 Dec 2026): the reef's small corals, redone from scratch as a kit of nine colonies (plans/look/REDO_DEC22.md).
Five shape words only (table, antler, dome, fingers, fan), each readable at 6 m, with thick rounded edges and one paint box.
Every colony is GROWN as a skeleton or a shell and then given ONE closed skin: a distance field with soft joins, cut once at a few mm. So no part is stuck on another, no
edge is thinner than MIN_R, and a coarser detail level is the same skin with fewer triangles, never another colony.
Paint is three tones of one hue family laid by growth: old skin low and in the clefts, living skin over it, new growth at the tips and rims.
Each colony is grown for the slope it sits on (tilt 0, 45 or 90 degrees, seat normal tipped to +x, the reef library's bands): branching ones lean halfway back to the light,
tables stay level and reach out from the wall, domes hug it. Its foot always lies along the seat.
usage: coral_kit.py <out dir> [name[_t<tilt>][_v<variant>][_s] ...]   (_s = small)     writes <name>.npz (V y-up metres, F, C linear 0..1, N) ; import: build(name) -> V, F, C
"""
import os, sys
import numpy as np
from scipy import ndimage, sparse
from scipy.sparse import csgraph
from scipy.spatial import cKDTree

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
    def cut(self, a, b, ra, rb, k):      # a hollow, its rim rounded over k
        a, b = np.array(a, float), np.array(b, float); i0, i1, sl = self.box(np.minimum(a, b), np.maximum(a, b), max(ra, rb) + k * 1.5 + self.h); X = self.axes(i0, i1)
        v = b - a; t = np.clip(sum((X[i] - a[i]) * v[i] for i in range(3)) / max(v @ v, 1e-9), 0, 1); d = (ra + (rb - ra) * t) - np.sqrt(sum((X[i] - a[i] - t * v[i]) ** 2 for i in range(3)))
        o = self.D[sl]; q = np.clip(.5 + .5 * (d - o) / k, 0, 1); self.D[sl] = o * (1 - q) + d * q + k * q * (1 - q)
    def cone(self, a, b, ra, rb, k):
        a, b = np.array(a, float), np.array(b, float); i0, i1, sl = self.box(np.minimum(a, b), np.maximum(a, b), max(ra, rb) + k * 1.5 + self.h); X = self.axes(i0, i1)
        v = b - a; t = np.clip(sum((X[i] - a[i]) * v[i] for i in range(3)) / max(v @ v, 1e-9), 0, 1)
        self.join(sl, np.sqrt(sum((X[i] - a[i] - t * v[i]) ** 2 for i in range(3))) - (ra + (rb - ra) * t), k)
    def mesh(self):
        from skimage import measure      # (only the builder needs it: a machine that seats corals may lack it)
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
    n, l = csgraph.connected_components(sparse.coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (len(V), len(V))), directed=False)
    k = l == np.bincount(l).argmax(); m = np.cumsum(k) - 1; F = F[k[F].all(1)]; return V[k], m[F]

def deep(S, V, r):      # how much of a ball of radius r round each point is coral: about .5 on a flat, more in a cleft, less on a tip
    o = ndimage.gaussian_filter((S.D < 0).astype(np.float32), r / S.h / 1.5); return ndimage.map_coordinates(o, ((V - S.lo) / S.h).T, order=1, mode="nearest")

def place(V, S, new, cleft=.05):
    """Where on the paint ramp each vertex lies: up from the foot, down again in clefts and in the heart of the colony, on to 1 where it grows (new = 0..1)."""
    c = np.clip((deep(S, V, cleft) - .42) / .35, 0, 1); h = np.clip((V[:, 1] - V[:, 1].min()) / np.ptp(V[:, 1]), 0, 1)
    return .5 * np.clip(np.clip(.05 + 1.5 * h, 0, 1) * (1 - .8 * c), 0, 1) * (1 - (t := new ** 1.3 * (1 - .5 * c))) + t

MOTTLE = .085      # how far a coral's own tone wanders along its paint ramp: living tissue is never one even coat ("bare, model-like": garden judges, 23 Dec)
def mottle(V):      # soft patches 4 to 9 cm wide, -1..1, the same on every bake of a colony
    g = np.random.default_rng(int(1e4 * np.ptp(V[:, 0]) + len(V))); f = np.zeros(len(V))
    for w in (.09, .06, .04): d = g.normal(size=(3, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; f += w ** .5 * np.prod([np.sin(V @ d[i] * 2 * np.pi / w * .6 + g.uniform(0, 6.28)) for i in range(2)], 0)
    return np.clip(f / (f.std() * 2 + 1e-9), -1, 1)

def finish(S, new_fn, tones, cleft=.05, sm=6, at=None):
    V, F = S.mesh(); V, F = biggest(V, F); V, W = relax(V, F, sm); new = np.clip(new_fn(V), 0, 1); v = at(V) if at else place(V, S, new, cleft)
    for i in range(4): v = .5 * v + .5 * (W @ v)
    v = v + MOTTLE * mottle(V)
    finish.new = new; return V, F, ramp(v, tones)

# ---------------------------------------------------------------- growth
def tip(a): a = np.radians(a); return np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]])      # turns up (y) toward +x by a
def rot(v, ax, a): ax = ax / np.linalg.norm(ax); return v * np.cos(a) + np.cross(ax, v) * np.sin(a) + ax * (ax @ v) * (1 - np.cos(a))
def unit(v): return v / (np.linalg.norm(v) + 1e-12)

def root(S, n, F, k, up=.035, d=.62):
    """The holdfast every coral stands on: a skirt of old skeleton that spreads as it goes down, F wide where it meets level rock, and reaches d x F under the seat. Rock is never level: wherever its
    surface lies inside that depth the skirt meets it with a wide, flared edge, so the foot follows the stone. Nothing goes deeper (a thin ledge is not pierced from below). The seat checks
    (SurfGrow.seat o.foot, build_cells _foot_gap) ask for rock under ALL of it. finish.foot = (F, d x F) goes into the library."""
    n = np.asarray(n, float); d = d * F; X = S.axes([0, 0, 0], S.D.shape); h = sum(X[i] * n[i] for i in range(3)); r = np.sqrt(np.maximum(sum(X[i] ** 2 for i in range(3)) - h * h, 0))
    q = np.clip((h + d) / (d + up), 0, 1.3); w = F * (1.16 - .62 * q ** 2.2); S.join(np.s_[:, :, :], (np.maximum(r - w, h - up) * .85).astype(np.float32), k); S.D = np.maximum(S.D, -(h + d)).astype(np.float32); finish.foot = (F, d)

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

def skin_branches(seg, tips, h, k, foot, tones, glow, tilt=0, lean=.5, swell=1.13, collar=0):
    M = tip(tilt * lean); seg = [(M @ np.append(a, 0)[:3], M @ np.append(b, 0)[:3], ra, rb) for a, b, ra, rb in seg]; tips = [(M @ np.append(p, 0)[:3], r) for p, r in tips]; n = tip(tilt)[:, 1]
    P = np.array([s[0] for s in seg] + [s[1] for s in seg]); R = max(max(s[2:]) for s in seg); f = foot
    S = Skin(np.minimum(P.min(0) - R, [-1.3 * f] * 3), np.maximum(P.max(0) + R * 1.4, [1.3 * f, .05, 1.3 * f]), h)
    for a, b, ra, rb in seg: S.cone(a, b, ra, rb, k)
    for p, r in tips: S.cone(p, p, r * swell, r * swell, k * .8)      # a growing end swells a little: blunt, never a spike
    if collar:      # one lone stem: old skeleton climbs it, so where the foot sits deep the stem still meets the stone as a flare, not as a peg
        for q, w in ((.45, .46), (1, .34)): S.cone(-.3 * foot * n, (n + unit(M[:, 1])) * .5 * collar * foot * q, foot * .66, foot * w, foot * .45)
    root(S, n, foot, max(k * 1.6, foot * .22))
    T = np.array([t[0] for t in tips])
    tree = cKDTree(T); return S, (lambda V: np.exp(-np.maximum(tree.query(V)[0] - R * .55, 0) / glow))

def plate(S, c, R, rng, t=.017, dish=.12, lobes=7, ruffle=.04, tilt=(0, 0), k=.03, ridge=.003, ribs=7):
    """One table: a lobed, dished sheet with a rim that waves more the farther it grew. t = half thickness. Returns share-of-radius for paint."""
    ruffle = ruffle * R
    i0, i1, sl = S.box([c[0] - R * 1.35, c[1] - .2 * R - .1, c[2] - R * 1.35], [c[0] + R * 1.35, c[1] + .5 * R + .1, c[2] + R * 1.35], .02); X, Y, Z = S.axes(i0, i1); x, z = X - c[0], Z - c[2]; th = np.arctan2(z, x); ro = np.hypot(x, z)
    ph = rng.uniform(0, 6.28, 8); A = lambda n, i: np.cos(n * th + ph[i])
    Rt = R * (1 + .035 * A(2, 0) + .05 * A(lobes, 1) + .022 * A(lobes * 2 + 1, 2) - .05 * (.5 + .5 * A(lobes, 3)) ** 4); u = ro / Rt      # a round disc with soft lobes, no corners
    zs = c[1] + dish * R * (ro / R) ** 2 + tilt[0] * x + tilt[1] * z + ruffle * np.clip(u, 0, 1.15) ** 4 * (A(lobes + 2, 4) + .6 * A(2 * lobes + 3, 5)) + ridge * np.clip(u * 1.8 - .35, 0, 1) * np.cos(int(ribs * lobes) * th + 1.2 * np.sin(4 * u + ph[6]))
    sl_ = 2 * dish * u * .8 + ruffle / R * 3 * u ** 2; dz = (Y - zs) / np.sqrt(1 + sl_ ** 2); tt = t * (1.0 + .45 * np.clip(u * 2 - 1, 0, 1)); d = np.hypot(np.maximum(ro - (Rt - tt), 0) * .92, dz) - tt; S.join(sl, d, k)
    return lambda V: np.hypot(V[:, 0] - c[0], V[:, 2] - c[2]) / (R * (1 + .035 * np.cos(2 * np.arctan2(V[:, 2] - c[2], V[:, 0] - c[0]) + ph[0])))

def meander(V, F, W, wave, seed, steps=70):      # labyrinth of ridge and valley grown on the dome itself (short push, longer pull)
    e = np.linalg.norm(V[F[:, 0]] - V[F[:, 1]], axis=1).mean(); n = max(2, int((wave * .23 / e) ** 2)); x = np.random.default_rng(seed).normal(size=len(V))
    def blur(y, m):
        for _ in range(m): y = .4 * y + .6 * (W @ y)
        return y
    for i in range(steps): a = blur(x, n); b = blur(a, int(n * 1.8)); y = a - b; x = np.tanh(2.2 * y / (y.std() + 1e-9))
    return blur(x, max(1, n // 5))

# ---------------------------------------------------------------- the kit
# A colony carries ONE number per vertex, its place v on a paint ramp: 0 = foot, heart and clefts, .5 = the living skin, 1 = the growing rim. A tone is what the ramp shows at 0, .5 and 1
# (sRGB). The locked look (Gary, 22 Dec, plans/look/dream_dec22/LOCKED_LOOK.md): light, clean colours side by side; foot and heart only as dark as it takes to look round and rooted. v travels as the vertex alpha, so in the game any
# colony can wear any tone (look/coral_tones.gdshaderinc, written from this table by tones_inc()): more colours without one more mesh. Order = the tone's number in the game, from 1; append only.
TONES = {"cream": ("#a48a86", "#e6cd9f", "#fbf0d6"), "teal": ("#548b96", "#83c5b5", "#cdf0e0"), "orange": ("#b34a3c", "#ee8a45", "#ffcf8f"), "lilac": ("#8a68ba", "#bb92e2", "#f0dcfb"),
         "sage": ("#5f8c5c", "#a2c866", "#e2f0a4"), "ochre": ("#e2aa62", "#ffd766", "#fff4c0"), "rose": ("#c27a88", "#ee84a0", "#ffc6cf"),
         "moss": ("#6c8276", "#aebf90", "#e4ebc6"), "sea": ("#3a7080", "#6cada6", "#b4ddd2"), "wine": ("#b2687c", "#da6c8e", "#f7b6c4"),
         "petal": ("#d8648c", "#fbb9c8", "#f9dde0"), "mauve": ("#9a68ab", "#e0b4e2", "#f5e6f3"),
         "salmon": ("#9c4a38", "#eea98a", "#f6e0d0"), "grape": ("#3f2661", "#956cc9", "#cfb5ee"), "oldrose": ("#8c4150", "#e9a6ae", "#f3dcd9"), "orchid": ("#8f76c8", "#cdb2f0", "#efe6fb"),
         "iris": ("#59427e", "#ad93d4", "#cbb6e7")}      # moss = sage, quieter: for a big old dome that must not lead
def ramp(v, t):
    a, b, c = (srgb(q) for q in t); v = np.clip(v, 0, 1)[:, None]; return np.c_[np.where(v < .5, a + (b - a) * v * 2, b + (c - b) * (v * 2 - 1)), v]
OWN_PAINT = .09      # below this place on the ramp the file's own paint shows: the holdfast's old stone (worn.py stone)
def tones_inc(path):
    rows = ",\n\t".join("vec3(%.4f, %.4f, %.4f)" % tuple(srgb(q)) for t in TONES.values() for q in t); n = len(TONES)
    open(path, "w").write("""// Coral tones 0.1.0 (reef thread, 22 Dec 2026). WRITTEN by tools/reef/kit/coral_kit.py tones_inc(); change the colours there, never here.
// A kit coral's vertex alpha is its place on a paint ramp (0 foot and heart, .5 living skin, 1 growing rim); INSTANCE_CUSTOM.z of a grown colony is 10 + the tone it wears (less than 10 = the paint in its file: cells from before 0.6 carry their seat normal there),
// 50 + the tone: a library with stone feet (kit/worn.py), where the ramp starts at .09 and below that the file's own paint shows, old overgrown skeleton. INSTANCE_CUSTOM.w how light it is (1 = as painted). %s
const vec3 CORAL_TONES[%d] = {
\t%s};
vec3 coral_tone(vec3 own, float v, float tone, float light) {
\tif (tone < 10.5) return tone > 9.5 ? own * light : own;
\tfloat foot = tone > 50.5 ? clamp(1.4 - v * 16.0, 0.0, 1.0) : 0.0; tone -= tone > 50.5 ? 40.0 : 0.0;
\tint i = clamp(int(tone + 0.5) - 11, 0, %d) * 3; v = clamp(v, 0.0, 1.0) * 2.0;
\tvec3 c = v < 1.0 ? mix(CORAL_TONES[i], CORAL_TONES[i + 1], v) : mix(CORAL_TONES[i + 1], CORAL_TONES[i + 2], v - 1.0);\n\treturn light * mix(c, own, foot);
}
""" % (", ".join("%d %s" % (i + 1, k) for i, k in enumerate(TONES)), 3 * n, rows, n - 1))

def table(rng, tone, tilt=0, R=.45, H=.25):
    n = tip(tilt)[:, 1]; w = np.sin(np.radians(tilt)); H = H * (1 - .35 * w); out = np.array([.62 * R * w, 0, 0]); off = np.array([.12 * R * (1 - w), 0, -.06 * R]) + out; S = Skin([-R * 1.4, -.4 * w - .16, -R * 1.4], [R * 2.1, H + .5 * R, R * 1.4], .0062)
    q = (R / .45) ** .8; root(S, n, .17 * q, .05 * q); m = off * .6 + [0, H * .55, 0]; S.cone(.02 * n, m, .105 * q, .085 * q, .05 * q); S.cone(m, off + [0, H - .035, 0], .085 * q, .10 * q, .06 * q)      # a short thick foot that opens into the plate
    u = plate(S, off + [0, H, 0], R, rng, tilt=(.07, .04), k=.07, ridge=.0038 * q, ribs=8, ruffle=.038); ph = rng.uniform(0, 6.28, 3); c = off
    def new(V):      # the growing rim: pale, wider here and narrower there; ridges run out to it
        th = np.arctan2(V[:, 2] - c[2], V[:, 0] - c[0]); w = .20 + .10 * np.sin(3 * th + ph[0]) + .06 * np.sin(7 * th + ph[1]); return (np.clip((u(V) - (1 - w)) / .16, 0, 1) * .9 + .22 * np.clip(u(V) * 1.6 - .5, 0, 1) * np.clip((V[:, 1] - H + .02) / .03, 0, 1)) * (V[:, 1] > H * .7)
    return finish(S, new, TONES[tone], .05)

def tiers(rng, tone, tilt=0, R=.25, n=4):
    """One plate coral: shelves of uneven size fan out from one off-centre base, each a scoop that starts IN the base and rises outward; the older the lower and wider. On a wall they climb it."""
    N = tip(tilt)[:, 1]; w = np.sin(np.radians(tilt)); k = R / .25; F = .135 * k ** .8; S = Skin([-R * 1.9, -R * 1.7 * w - .14, -R * 1.9], [R * 2.2, R * 2.1, R * 1.9], .0058); U = []
    a0 = 0 if w > .1 else rng.uniform(0, 6.28); side = rng.choice([-1, 1]); turn = np.array([0, 1.25, -1.05, .35, 2.2]) * side + rng.uniform(-.25, .25, 5); size = np.array([1, .80, .70, .50, .42]) * rng.uniform(.88, 1.08, 5); y = .055 * k
    root(S, N, F, .05 * k); top = np.zeros(3); B = []
    for i in range(n):
        r = R * size[i]; t = a0 + turn[i] * (1 - .45 * w); o = np.array([np.cos(t), 0, np.sin(t)]); h = y - .62 * R * w; on = -h * np.cos(np.radians(tilt)) / w if w > .1 else 0; c = o * r * rng.uniform(.52, .66) + [.02 * k * w + on, h, 0] + np.array([0, 0, side * (i % 2 - .5) * .22 * R]) * w; rise = rng.uniform(.16, .34)
        b = np.array([on, h - .03 * k, c[2] * .55]) if w > .1 else o * .02 * k + [0, y * .75, 0]; S.cone(b, b + (c - b) * [.62, 1, .62] - [0, .012 * k, 0], .062 * k * size[i] ** .5, .03 * k, .045 * k)      # the thick start of the scoop
        B.append(b + N * .012 * k)
        U.append((plate(S, c, r, rng, t=.0128, lobes=4 + i % 3, ruffle=.058, dish=.13, tilt=(o[0] * rise, o[2] * rise), k=.03), c[1])); y += (.085 + .035 * rng.uniform(-1, 1)) * k * (1 + .55 * w); top = np.array([0, c[1] - .045 * k, 0]) * (1 - w)
    S.cone(-.02 * N, top + N * .02 * k, .085 * k, .035 * k, .05 * k)      # the base they share, hidden between them
    for p, q in zip(B, B[1:]): S.cone(p, q, .058 * k, .05 * k, .05 * k)      # and climbs from shelf to shelf: one growth, never brackets of their own
    S.D = np.maximum(S.D, -(sum(X * q for X, q in zip(S.axes([0, 0, 0], S.D.shape), N)) + finish.foot[1])).astype(np.float32)      # what grew into the wall ends with the foot
    def new(V):
        d = np.stack([abs(V[:, 1] - h - .02) for _, h in U], 1).argmin(1); return np.choose(d, [np.clip((u(V) - .74) / .28, 0, 1) for u, _ in U]) * np.clip((V @ N - .03) / .04, 0, 1)
    return finish(S, new, TONES[tone], .05)

def thicket(rng, tone, tilt=0, foot=.14, **k):
    a = dict(stems=8, height=.56, spread=.95, r0=.041, forks=4, up=.8, open_=.9, taper=.87, L0=.17, gap=1.9); a.update(k); seg, tips = antler(rng, **a); S, new = skin_branches(seg, tips, .0062, .022, foot, TONES[tone], .05, tilt); return finish(S, new, TONES[tone], .045)

def fingers(rng, tone, tilt=0, n=17, R=.27, H=.42, r0=.044):
    seg, tips = [], []; g = np.pi * (3 - 5 ** .5)
    lead = set(rng.choice(max(3, n // 4), 1 + (n > 10), replace=False).tolist())      # one or two that outgrew the rest; the outermost are the youngest
    for i in range(n):
        s = ((i + .4) / n) ** .5; a = i * g + rng.uniform(-.25, .25); r = r0 * rng.uniform(.88, 1.12) * (1.08 - .22 * s); top = H * (1 - .55 * s * s) * rng.uniform(.72, 1.0) * (1.34 if i in lead else .72 if s > .72 else 1); b = np.array([np.cos(a) * s * R * .5, .0, np.sin(a) * s * R * .5]); e = np.array([np.cos(a) * s * R * 1.08, top, np.sin(a) * s * R * 1.08]); m = (b + e) / 2 + [np.cos(a) * .02 * s, -.0, np.sin(a) * .02 * s]
        seg += [(b, m, r * 1.08, r * .98), (m, e, r * .98, r * .70)]; tips.append((e, r * .68))
        if i in lead: f = m + (e - m) * .45; k = f + np.array([np.cos(a + 1.9) * .105, H * .24, np.sin(a + 1.9) * .105]); seg.append((f, k, r * .8, r * .62)); tips.append((k, r * .6))      # a leader has begun to fork
    S, new = skin_branches(seg, tips, .0058, .02, R * .95, TONES[tone], .12, tilt, .65, 1.); return finish(S, new, TONES[tone], .05)

def dome(R, H, h=.0056):      # widest a third of the way up: the rim tucks under
    S = Skin([-R * 1.3, -.5 * R, -R * 1.3], [R * 1.3, H * 1.3, R * 1.3], h); X, Y, Z = S.axes([0, 0, 0], S.D.shape); th = np.arctan2(Z, X); w = 1 + .05 * np.cos(2 * th + 1) + .035 * np.cos(3 * th + 2.2); y0 = H * .34
    q = np.sqrt((X / (R * w)) ** 2 + (Z / (R * w)) ** 2 + np.where(Y > y0, ((Y - y0) / (H - y0)), (y0 - Y) / (y0 * 1.75)) ** 2); S.D = ((q - 1) * min(R, H) * .8).astype(np.float32); root(S, [0, 1, 0], R * .8, .05, .03, .42)
    V, F = S.mesh(); V, F = biggest(V, F); V, W = relax(V, F, 6); return V, F, W, normals(V, F)

def dome_paint(V, H, t, g):      # g 0..1: groove to crest
    h = np.clip(V[:, 1] / H * 1.5, 0, 1); return ramp(np.clip(g, 0, 1) * (.36 + .44 * h), t)

def pillar(rng, tone, tilt=0, n=4, H=.84, r0=.062, spread=.115, ribs=6):
    """The skyline coral: a few tall spires from one foot, one clear leader. A spire is a bundle of ribs that grew up side by side and fused, turning a little as they climbed;
    each rib stops where it stopped, so the top is a stepped crown and never a round cap."""
    seg, tips = [], []; a0 = rng.uniform(0, 6.28)
    for i in range(n):
        a = a0 + 2 * np.pi * i / n + rng.uniform(-.3, .3); h = H * (1 if i == 0 else rng.uniform(.45, .8)); r = r0 * (1.15 if i == 0 else rng.uniform(.8, .95)); k = .5 if i == 0 else 1; o = np.array([np.cos(a), 0, np.sin(a)]); m = max(6, int(h / .06)); ph = rng.uniform(0, 6.28, 2)
        axis = lambda t: o * spread * k + o * .11 * h * k * t ** 1.4 + [.013 * np.sin(4 * t + ph[0]), h * t - .01, .013 * np.sin(5 * t + ph[1])]
        T = np.linspace(0, .84, m); seg += [(axis(T[q]), axis(T[q + 1]), r * (1 - .5 * T[q]), r * (1 - .5 * T[q + 1])) for q in range(m - 1)]
        ends = rng.permutation(np.linspace(.5, 1, ribs)); turn = rng.uniform(.5, .9) * rng.choice([-1, 1])
        for b in range(ribs):
            w = 2 * np.pi * b / ribs + rng.uniform(-.2, .2); e = ends[b]; T = np.linspace(0, e, m)
            P = [axis(t) + r * (.88 - .52 * t) * (1 + .5 * max(0, t - e + .12) / .12 * (e < .9)) * np.array([np.cos(w + turn * t), 0, np.sin(w + turn * t)]) for t in T]; q = [r * (.46 - .12 * t) for t in T]
            seg += [(P[u], P[u + 1], q[u], q[u + 1]) for u in range(m - 1)]; tips.append((P[-1], q[-1]))
    S, new = skin_branches(seg, tips, .0066, .013, spread + r0 * 1.5, TONES[tone], .06, tilt, .15, 1.0); return finish(S, new, TONES[tone], .06)

def brain(rng, tone, tilt=0, R=.30, H=.30):
    V, F, W, N = dome(R, H); m = meander(V, F, W, .078, int(rng.integers(1e6))); f = np.clip((V[:, 1] - .02) / .05, 0, 1); V = V + N * (.012 * m * f)[:, None]; V, W = relax(V, F, 2)
    return V @ tip(tilt * .9).T, F, dome_paint(V, H, TONES[tone], .62 + .55 * m)

def valley(rng, tone, tilt=0, R=.45, H=.42, wave=.15):
    """The big old dome of a rock: broad soft ridges with a fine line along their crest and valleys as wide as a hand (Colpophyllia), two lobes that grew into one, its skirt tucked under."""
    V, F, W, N = dome(R, H, .0072); a = rng.uniform(0, 6.28); q = np.array([np.cos(a), .75, np.sin(a)]); q /= np.linalg.norm(q); U = (V - [0, H * .34, 0]) / [R, H, R]; U /= np.linalg.norm(U, axis=1)[:, None] + 1e-9; V = V + U * (.30 * R * np.clip(U @ q, 0, 1) ** 3 - .10 * R * np.exp(-((U @ np.array([-np.sin(a), 0, np.cos(a)]) - .35) / .14) ** 2))[:, None]; V, W = relax(V, F, 4)
    m = meander(V, F, W, wave, int(rng.integers(1e6))); f = np.clip((V[:, 1] + .10) / .07, 0, 1); b = np.clip(m * 1.3, -1, 1); crest = np.exp(-((m - np.percentile(m, 97)) / .10) ** 2); N = normals(V, F); V = V + N * ((.0135 * b - .003 * crest) * f)[:, None]; V, W = relax(V, F, 4)
    return V @ tip(tilt * .9).T, F, dome_paint(V, H, TONES[tone], .56 + .42 * b - .10 * crest)

def moon(rng, tone, tilt=0, R=.27, H=.35, cell=.095):
    """A dome of large round cups that pushed each other into place: every polyp head took the room its neighbours left (relaxed cells on the dome's own skin)."""
    V, F, W, N = dome(R, H); P0 = V; n = max(12, int(2.9 * np.pi * R * (R + H) * .5 / (cell * cell * .87))); P = V[rng.choice(len(V), n, replace=False)]; Q = V[rng.choice(len(V), 6000)]
    for _ in range(25): i = cKDTree(P).query(Q)[1]; P = np.array([Q[i == k].mean(0) if (i == k).any() else P[k] for k in range(n)]); P = V[cKDTree(V).query(P)[1]]
    d = cKDTree(P).query(V, k=2)[0]; e = (d[:, 1] - d[:, 0]) / cell      # 0 in the groove between two heads, 1 at a head's middle
    b = np.sqrt(np.clip(1 - (1 - np.clip(e * 1.15, 0, 1)) ** 2, 0, 1)); c = np.exp(-(d[:, 0] / (cell * .17)) ** 2); f = np.clip((V[:, 1] - .01) / .05, 0, 1); V = V + N * ((.026 * b - .008 * c - .012) * f)[:, None]; V, W = relax(V, F, 4)
    k = cKDTree(P).query(V)[1]; M = tip(tilt * .9); N2 = N[cKDTree(P0).query(P)[1]][k] @ M.T; A = np.cross([0, 0, 1.], N2); A /= np.linalg.norm(A, axis=1)[:, None] + 1e-5; B = np.cross(N2, A); d3 = (V - P[k]) @ M.T
    moon.uv2 = np.c_[(d3 * A).sum(1), (d3 * B).sum(1)] / cell      # where on its head a vertex lies, in the head's own frame (look/coral_macro.gdshaderinc)
    return V @ M.T, F, dome_paint(V, H, TONES[tone], b * 1.05 - .55 * c)

def fan(rng, tone, tilt=0, W=.42, H=.78, foot=.095):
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
    S, new = skin_branches(seg, tips, .0056, .012, foot, TONES[tone], .05, tilt, collar=1.5); return finish(S, lambda V: np.clip(new(V) * .8 + .3 * np.clip(V[:, 1] / H - .3, 0, 1), 0, 1), TONES[tone], .035, 5)

def tubes(rng, tone, tilt=0, n=7, H=.42, R=.040, apart=.74, splay=1., low=.38, pale=.42):
    """Tube sponge: chimneys of uneven height from one foot, each wider toward an open mouth. The wall is alive: it swells and narrows along its length, soft ribs run up it, and the mouth has a rolled lip
    that is never quite level (a plain cone with a flat cut read as a sawn pipe: garden judges, 23 Dec). The inside is dark. A vase, not a post: slim foot, full shoulder, many fine ribs (six to eight
    strong ones made it square), and every mouth leans outward, so a diver beside it looks into the hole (garden round 8, 23 Dec).
    apart = how far the feet stand from each other (.74: they touch), splay = how far they lean out, low = the shortest one's share of the height, pale = how pale the rim is: single slim pipes that spread are `pipes` in KIT."""
    N = tip(tilt)[:, 1]; M = tip(tilt * .8); F = R * 2.1 + .010 * n; seg = []; a0 = rng.uniform(0, 6.28); up = np.array([0, 1, 0])
    for i in range(n):
        a = a0 + i * 2.4 + rng.uniform(-.2, .2); q = R * apart * i ** .5; h = H * (1 if i == 0 else rng.uniform(low, max(.86, low + .1))); r = R * rng.uniform(.82, 1.12); o = np.array([np.cos(a), 0, np.sin(a)])
        b = o * q - up * .02; e = o * R * (1.18 + .10 * n) * 1.12 * (i / max(n - 1, 1)) ** .5 * (1.25 + .5 * h / H) * splay + up * h * (1 - .10 * (splay - 1) * (i / max(n - 1, 1)) ** .5); m = b * .55 + e * .45 + o * .016 * (i > 0); seg.append((M @ b, M @ m, M @ e, r))
    P = np.array([p for s in seg for p in s[:3]]); S = Skin(np.minimum(P.min(0), [-1.3 * F] * 3) - .02, np.maximum(P.max(0) + R * 1.8, [1.3 * F, .05, 1.3 * F]), .0044)
    X = S.axes([0, 0, 0], S.D.shape); bores = []; ways = []
    for b, m, e, r in seg:      # each chimney is finished at its mouth before it joins the others, so no mouth cuts a neighbour
        T = Skin([0] * 3, [0] * 3, S.h); T.lo, T.D = S.lo, np.full(S.D.shape, BIG, np.float32); T.cone(b, m, r * .66, r * .94, .020); T.cone(m, e, r * .94, r * 1.08, .016)
        d = unit(e - m); L = np.linalg.norm(e - b); u = unit(np.cross(d, [.3, .2, 1.])); v = np.cross(d, u); Y = [X[i] - e[i] for i in range(3)]; t = sum(Y[i] * d[i] for i in range(3)); x, y = sum(Y[i] * u[i] for i in range(3)), sum(Y[i] * v[i] for i in range(3))
        w = np.sqrt(x * x + y * y); th = np.arctan2(y, x); k, f0, f1, f2 = int(rng.integers(12, 16)), *rng.uniform(0, 6.28, 3); og = unit(e - d * (e @ d) + 1e-6); f0 = float(np.arctan2(og @ v, og @ u)) + rng.uniform(-.5, .5); top = -.42 * w * np.cos(th - f0) + .04 * r * np.cos(3 * th + f1)      # where the mouth ends: a little askew
        swell = .060 * np.sin(t / r * 1.05 + f1) + .035 * np.sin(t / r * 2.3 + 2 * np.cos(th - f2)); rib = .022 * np.cos(k * th + f2 + .5 * np.sin(t / r * .8 + f0)) * np.clip(-t / r - .15, 0, 1)
        wall = T.D - r * (swell * np.clip(-t / r, 0, 1) + rib) * np.clip(w / r, 0, 1)
        wall = np.maximum(wall, t - top); lip = np.sqrt((w - r * .93) ** 2 + (t - top) ** 2) - r * .165; q = np.clip(.5 + .5 * (wall - lip) / (.35 * r), 0, 1); wall = wall * (1 - q) + lip * q - .35 * r * q * (1 - q)
        S.join(np.s_[:, :, :], wall.astype(np.float32), .010); bores.append(np.maximum(w - r * (.72 + .10 * np.clip(1 + (t - top) / (.5 * r), 0, 1)), -(t + min(.55 * L, .20)))[...] + BIG * (t > r)); ways.append((u, v, k, f0, f1, f2))
    root(S, N, F, .03)
    for q in bores: S.D = np.maximum(S.D, -q).astype(np.float32)
    def at(V):
        val = np.zeros(len(V)); best = np.full(len(V), 9.)
        for (b, m, e, r), (u, v, k, f0, f1, f2) in zip(seg, ways):
            d = unit(e - m); t = (V - e) @ d; w = np.linalg.norm(V - e - t[:, None] * d, axis=1); th = np.arctan2((V - e) @ v, (V - e) @ u); L = np.linalg.norm(e - b); g = np.clip(1 + t / L, 0, 1)
            rib = .05 * np.cos(k * th + f2 + .5 * np.sin(t / r * .8 + f0)); q = np.where(w < r * .80, .55 * np.exp(-np.maximum(-t - .008, 0) / .016), np.clip(.12 + .50 * g + rib + pale * np.exp(-(np.minimum(t, 0) / (.62 * r)) ** 2), 0, 1)); z = abs(w - r); hit = (z < best) & (t > -L * 1.1) & (t < r); val[hit] = q[hit]; best = np.minimum(best, np.where((t > -L * 1.1) & (t < r), z, 9.))
        return val
    return finish(S, lambda V: np.zeros(len(V)), TONES[tone], .05, 4, at)

def soft_far(seg, tips, C, big, foot, tilt, lumps, a):
    """What a few hundred triangles can still say of a soft coral: from 2 m a cloud of eight big soft heads, from 5 m one round ball. Thinned from its florets a cloud became a handful of shards (lagoon, 5 m, 23 Dec)."""
    S, _ = skin_branches(seg, tips, .0040, .014, foot, None, .05, tilt, .7)
    for c in C:
        if not lumps: S.cone(c, c, .053 * big, .053 * big, .012); continue
        S.cone(c, c, .040 * big, .038 * big, .012); a += 1.7
        for i in range(lumps): h = 1 - 2 * (i + .5) / lumps; t = a + i * np.pi * (3 - 5 ** .5); o = np.array([np.sqrt(1 - h * h) * np.cos(t), h * .8, np.sqrt(1 - h * h) * np.sin(t)]) * .034 * big; S.cone(c + o, c + o, .0228 * big, .0228 * big, .006)
    V, F = biggest(*S.mesh()); return relax(V, F, 3)[0].astype(float), F

def soft(rng, tone, tilt=0, stems=7, H=.42, r0=.0205, forks=3, foot=.10):
    """Soft coral tree (Dendronephthya): water-filled stems that carry clouds of polyps. A cloud is two dozen round florets grown into one, the colour sits in them, and the trunk is pale."""
    seg, tips = antler(rng, stems, H * .84, .85, r0, forks, .7, gap=2.9, open_=.95, taper=.80, L0=H * .34); S, _ = skin_branches(seg, tips, .0032, .014, foot, TONES[tone], .05, tilt, .7); M = tip(tilt * .7); C = np.array([M @ p for p, r in tips]); B = []
    NB, big = (34, 1.0) if stems > 5 else (20, .84)      # a young tree has fewer, not finer, florets: what its far versions can still carry
    for c in C:
        S.cone(c, c, .034 * big, .034 * big, .004)      # the cloud is solid: florets round nothing left holes into a dark hollow, and half the triangles went to its inside (garden stage, 23 Dec)
        for i in range(NB):      # florets the size of a pea all round a ball, grown into each other like a cauliflower (the locked garden picture; a dozen cherries read as lumps: judges, 23 Dec)
            h = 1 - 2 * (i + .5) / NB; t = i * np.pi * (3 - 5 ** .5) + rng.uniform(-.3, .3); o = np.array([np.sqrt(1 - h * h) * np.cos(t), h * .8, np.sqrt(1 - h * h) * np.sin(t)]) * rng.uniform(.040, .047) * big; r = rng.uniform(.0120, .0148) * big * (1 if stems > 5 else 1.12); S.cone(c + o, c + o, r, r, .0012); B.append(np.r_[c + o, r])
    B = np.array(B); T = cKDTree(B[:, :3]); G = cKDTree(C)
    far = {l: soft_far(seg, tips, C, big, foot, tilt, lumps, rng.uniform(0, 6.28)) for l, lumps in ((2, 8), (3, 0))}
    def at(V):
        d, i = T.query(V); g = G.query(V)[0]; q = np.clip((.046 * big - g) / (.012 * big), 0, 1); h = np.clip((V[:, 1] - V[:, 1].min()) / np.ptp(V[:, 1]), 0, 1); out = np.clip((g - .052 * big) / .014, 0, 1) * np.clip((d - B[i, 3]) / .004, 0, 1); lo = np.clip((V[:, 1] - C[G.query(V)[1], 1]) / .05 * .5 + .5, 0, 1); up = np.clip((V[:, 1] - B[i, 1]) / B[i, 3] * .5 + .5, 0, 1); skin = (.24 + .05 * lo + .19 * up ** 1.4 + .04 * h) * (1 - q); b = np.clip((V @ tip(tilt)[:, 1]) / foot, 0, 1); b = b * b * (3 - 2 * b); return .08 + (skin * (1 - out) + (.88 + .12 * h) * out - .08) * b      # b: the holdfast wears the tone's deepest shade and pales over one foot radius: pale right down to the rock its rim read as a sawn-off stump under a ledge (floor thread, 23 Dec). Florets deep in the clefts and light on their crowns, stems pale and glassy: a real one's trunk is clear water in a thin skin, and the locked garden's are its lightest colour (vertex colours read 23 Dec; they were painted deepest until then)
    R = finish(S, lambda V: np.zeros(len(V)), TONES[tone], .04, 3, at); finish.far = far; return R

# kind -> grower, tone, seed, what a small one is grown with. A small colony is a YOUNG one: fewer stems at nearly full thickness, never the big one shrunk to wires.
bush = lambda g, t, tilt=0, **k: thicket(g, t, tilt, **{**dict(stems=10, height=.36, spread=1.7, r0=.029, forks=4, up=1.0, L0=.13, open_=.9, taper=.89, gap=1.9), **k})
KIT = {"table": (table, "orange", 3, dict(R=.24, H=.14)), "tiers": (tiers, "lilac", 5, dict(R=.165, n=3)), "thicket": (thicket, "cream", 2, dict(stems=5, height=.31, r0=.032, L0=.11, forks=3, foot=.09)),
       "bush": (bush, "teal", 4, dict(stems=6, height=.22, r0=.024, L0=.085, forks=3, foot=.075)), "fingers": (fingers, "lilac", 1, dict(n=8, R=.15, H=.25, r0=.036)), "brain": (brain, "ochre", 7, dict(R=.16, H=.15)),
       "valley": (valley, "moss", 11, dict(R=.2, H=.19, wave=.10)), "moon": (moon, "sage", 6, dict(R=.15, H=.18, cell=.08)), "fan": (fan, "rose", 9, dict(W=.24, H=.44, foot=.06)), "pillar": (pillar, "cream", 8, dict(n=3, H=.42, r0=.045, spread=.07, ribs=5)),
       "tubes": (tubes, "lilac", 10, dict(n=4, H=.24, R=.030)), "pipes": (lambda g, t, tilt=0, **k: tubes(g, t, tilt, **{**dict(n=9, H=.46, R=.034, apart=1.05, splay=2.6, low=.5, pale=.75), **k}), "iris", 10, dict(n=5, H=.30, R=.026)), "soft": (soft, "rose", 12, dict(stems=4, H=.25, r0=.017, forks=2, foot=.07))}
VARIANTS = 3
def build(name, tone=None, tilt=0, v=0, small=False): f, t, s, k = KIT[name]; finish.far = None; return f(np.random.default_rng(s + 100 * v + 50 * small), tone or t, tilt, **(k if small else {}))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for n in sys.argv[2:] or KIT:
        q = n.split("_"); o = {a[0]: a[1:] for a in q[1:]}; V, F, C = build(q[0], None, int(o.get("t", 0)), int(o.get("v", 0)), "s" in o); np.savez_compressed(os.path.join(out, n + ".npz"), **({"uv2": moon.uv2.astype("f4")} if q[0] == "moon" else {}), new=(finish.new if q[0] not in ("moon", "brain", "valley") else np.ones(len(V))).astype("f4"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4"), N=normals(V, F).astype("f4")); print("KIT %-14s %6d tris  %.2f x %.2f x %.2f m" % (n, len(F), *np.ptp(V, axis=0)))

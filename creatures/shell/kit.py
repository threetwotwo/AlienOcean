"""kit.py 0.2.0: what every animal in a jointed shell shares (shrimp.py, crab.py, star.py).
An animal is a list of Surfaces, each closed and each a formula P(u, v): u along the piece, v once round it. The formula gives every detail level, the colour and the relief,
so all levels are one shape. Two makers cover all of it: tube() = a limb, sheet() = a plate with two faces (shell over the back, petal, claw, fan), both bent as you like.
A bone sits at every living joint; pieces are rigid between joints, as a shell is, and slide over the soft body under them.
Frame here: x forward, y left, z up, one unit = the length of the back shell. Files: metres, head toward -z, y up. All bones rest unturned, so a pose is written in the body's own axes.
A clear piece is painted twice, over black and over white: what differs is glass (albedo alpha), and the shader marches into the body behind it through the picture `inside` (place there: UV2 = x, z; COLOR a = y).
COLOR_0: r = how much light comes through (0 thick, 1 thin edge), g = shade from its neighbours at rest, b = 1 on an eye; a = what it is made of: 0 dense, ROD or PLATE = thin clear flesh (a limb, a blade: the light's way
through it follows from its shape alone), from .1 up a window into the body. An eye's UV2.x = how far a point lies from the way it looks (cosine): the shader finds that way again however the eye turns.
"""
import json, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', 'giants'), os.path.join(HERE, '..', 'cave')]
from giants import grid, hull, lin, normals, png, ss, tangent_normal
from cave_life import noise

A = np.array
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
mix = lambda c, d, k: c + (d - c) * np.asarray(k)[..., None]
lerp = lambda a, b, k: a + (b - a) * k

def curve(pts):
    """a smooth line through pts, by true length: t 0..1 -> points; .length, .d(t) = direction"""
    from scipy.interpolate import CubicSpline, PchipInterpolator
    pts = A(pts, float); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); L = s[-1]
    f = (CubicSpline if len(pts) > 2 else PchipInterpolator)(s / L, pts, axis=0); g = f.derivative()
    c = lambda t: f(np.clip(t, 0, 1)); c.length = L; c.d = lambda t: unit(g(np.clip(t, 0, 1))); return c

class Surface:
    """name; f(u, v) -> points; n x m quads at the finest level; bone = name, or a function (u, v) -> [(name or an array of names, weight), ...]; paint(P, u, v) -> (colour, relief height);
    thin(u, v, P) -> 0..1; share = the name of the surface whose picture it wears (its mirror twin); clear = True (a window into the body), 'rod' or 'plate'; soft = what one looks through (near by it is drawn with the hairs): True, flesh; 'glass', a clear wall with something in it; 'stem', a clear limb; 'cloud', a body that thins out toward its rim; 'flesh', one that stays whole up to its rim; ball = (middle, way it looks) of an eye"""
    def __init__(s, name, f, n, m, bone, paint, thin=0., eye=None, share=None, dens=1., least=(3, 5), far=True, inner=.5, clear=False, ball=None, soft=False):
        s.soft = soft; s.name, s.f, s.n, s.m, s.bone, s.paint, s.thin, s.eye, s.share, s.dens, s.least, s.far, s.inner, s.clear, s.ball = name, f, n, m, bone, paint, thin, eye, share, dens, least, far, inner, clear, ball      # clear: a window into the body (the shader looks inside it)
        P = f(*np.meshgrid(np.linspace(0, 1, 33), np.linspace(0, 1, 49), indexing='ij')); s.high = np.linalg.norm(np.diff(P, axis=0), axis=-1).sum(0).max(); s.wide = np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1).max() * .5 / (1 - inner)
        s.flip = _volume(P) < 0
    def round_(s, k):
        m = max(int(round(s.m / k)), s.least[1])
        if s.inner == .5: return np.linspace(0, 1, m + 1)
        i = max(int(round(m * s.inner)), 3); return np.concatenate([np.linspace(0, .5, m - i + 1), np.linspace(.5, 1, i + 1)[1:]])      # the face everybody sees gets the triangles: shared evenly, half of them lay inside and every back was a polygon
    def across(s, v): return np.where(v <= .5, v * 2 * (1 - s.inner), 1 - (1 - v) * 2 * s.inner)      # where v lies in the picture: the face nobody sees takes less of it
    def along(s, x): return np.where(x <= 1 - s.inner, x / (2 * (1 - s.inner)), 1 - (1 - x) / (2 * s.inner))
    def rows(s, k):
        n = max(int(round(s.n / k)), s.least[0]); u = np.linspace(0, 1, n + 1); return lerp(u, .5 - .5 * np.cos(np.pi * u), .8)      # rows gather at both ends, where an outline turns fastest: evenly spaced, every tip was a cut corner

ROD, PLATE = .06, .085
def thinning(K): return np.interp(np.linspace(0, 1, K), [0, 1 / 3, 2 / 3, 1], [1., .8, .5, .12])      # how a hair of K points narrows to its tip
class Hairs(Surface):
    """bristles: roots, bends and tips (n x 4 x 3, or more points for a long hair that curls), how thick each is at its root; one bone, or one a hair. Each is a ribbon of two faces that narrows to nothing, rolled its own way, so that a fringe never vanishes as a whole"""
    def __init__(s, name, pts, r, bone, paint, thin=.9, share=None, dens=.5, finest=1.6, seed=0):
        s.pts = A(pts, float); s.r = np.broadcast_to(np.asarray(r, float), (len(s.pts),)); long = np.median(np.linalg.norm(np.diff(s.pts, axis=1), axis=-1).sum(1)); w = float(np.median(s.r)); s.long, s.finest, s.seed = long, finest, seed
        s.soft = False; s.name, s.bone, s.paint, s.thin, s.eye, s.share, s.dens, s.far, s.inner, s.clear, s.ball, s.flip = name, bone, paint, thin, None, share, dens, False, .5, 'plate', None, False; s.high, s.wide = long, max(4 * w, .02)
        c = curve(s.pts[0]); up = unit(np.cross(c.d(.5), [.3, .5, .8])); s.f = lambda u, v: c(u) + up * ((v - .5) * s.wide)[..., None]
    def mesh(s):
        n = len(s.pts); d = unit(np.gradient(s.pts, axis=1)); g = np.random.default_rng(s.seed); a = g.uniform(0, np.pi, n)[:, None, None]; e = unit(np.cross(d, unit(g.normal(size=(1, 1, 3))))); e = e * np.cos(a) + np.cross(d, e) * np.sin(a); K = s.pts.shape[1]; t = np.linspace(0, 1, K); half = s.r[:, None] * thinning(K); P = np.stack([s.pts - e * half[..., None], s.pts + e * half[..., None]], 2).reshape(n, 2 * K, 3); N = np.repeat(np.cross(d, e), 2, axis=1)
        q = A([[2 * i + x for x in w] for i in range(K - 1) for w in ((0, 1, 2), (2, 1, 3))]); F = (q[None] + 4 * K * np.arange(n)[:, None, None]); F = np.concatenate([F, F[..., ::-1] + 2 * K], 1).reshape(-1, 3); P = np.concatenate([P, P], 1); N = np.concatenate([N, -N], 1); a, b, c = P.reshape(-1, 3)[F[0]]
        if np.cross(b - a, c - a) @ N.reshape(-1, 3)[F[0, 0]] < 0: F = F[:, ::-1]
        U = np.tile(np.repeat(t, 2), 2); V = np.tile([0., 1.], 2 * K); return P.reshape(-1, 3), F, np.tile(U, n), np.tile(V, n), N.reshape(-1, 3)
class Thorns(Hairs):
    """stiff spines of a shell: round cones with a bent back, each wearing the very skin it stands on. on = (the piece they stand on, u, v of each root)"""
    def __init__(s, name, pts, r, on, seed=0, finest=3.):
        super().__init__(name, pts, r, on[0].bone, None, thin=.35, share=on[0].share or on[0].name, finest=finest, seed=seed); s.on = on
    def mesh(s):
        n = len(s.pts); q = s.pts[:, [0, 2, 3]]; d = unit(np.gradient(q, axis=1)); e = unit(np.cross(d, A([.31, .52, .79]))); g = np.cross(d, e); w = np.arange(5) * 2 * np.pi / 5; ring = e[:, :, None] * np.cos(w)[None, None, :, None] + g[:, :, None] * np.sin(w)[None, None, :, None]; P = q[:, :, None] + ring * (s.r[:, None] * A([1., .62, .04]))[..., None, None]; N = unit(ring + .25 * d[:, :, None])
        a = A([[i * 5 + j, i * 5 + (j + 1) % 5, i * 5 + 5 + j] for i in (0, 1) for j in range(5)]); b = A([[i * 5 + (j + 1) % 5, i * 5 + 5 + (j + 1) % 5, i * 5 + 5 + j] for i in (0,) for j in range(5)]); f = np.concatenate([a, b]); F = (f[None] + 15 * np.arange(n)[:, None, None]).reshape(-1, 3); P, N = P.reshape(-1, 3), N.reshape(-1, 3); x, y, z = P[F[0]]
        if np.cross(y - x, z - x) @ N[F[0, 0]] < 0: F = F[:, ::-1]
        return P, F, np.repeat(np.asarray(s.on[1], float), 15), np.repeat(np.asarray(s.on[2], float), 15), N
class Eggs(Hairs):
    """a clutch: small round eggs side by side on a bed, each looking out its own way; all wear one small picture (u = from the pole that looks out to the one that lies on the bed, v = round it). at, out = where each is and which way it looks; bone = one name an egg"""
    def __init__(s, name, at, out, r, bone, paint, seed=0, finest=3.):
        super().__init__(name, np.stack([at, at + unit(A(out, float)) * .01, at + unit(A(out, float)) * .02], 1), r, bone, paint, thin=.25, finest=finest, seed=seed); s.out = unit(A(out, float)); s.dens = 4.; s.high, s.wide = np.pi * float(np.median(s.r)), 2 * np.pi * float(np.median(s.r))
        s.f = lambda u, v, r=float(np.median(s.r)): np.stack([np.sin(u * np.pi) * np.cos(v * 2 * np.pi), np.sin(u * np.pi) * np.sin(v * 2 * np.pi), np.cos(u * np.pi)], -1) * r
    def mesh(s):
        n = len(s.pts); g = np.random.default_rng(s.seed); e = unit(np.cross(s.out, unit(g.normal(size=(n, 3))))); q = np.cross(s.out, e); us = A([0., .25, .53]); m = 6; v = np.linspace(0, 1, m + 1); U, V = np.meshgrid(us, v, indexing='ij'); a, b = (U * np.pi).ravel(), (V * 2 * np.pi).ravel(); D = s.out[:, None] * np.cos(a)[None, :, None] + (e[:, None] * np.cos(b)[None, :, None] + q[:, None] * np.sin(b)[None, :, None]) * np.sin(a)[None, :, None]      # (what lies on the bed is not there: nobody sees it)
        P = s.pts[:, :1] + D * s.r[:, None, None]; w = m + 1; f = A([t for i in range(len(us) - 1) for j in range(m) for t in (((i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1),) + (((i * w + j, (i + 1) * w + j + 1, i * w + j + 1),) if i else ()))]); F = (f[None] + len(a) * np.arange(n)[:, None, None]).reshape(-1, 3); P, N = P.reshape(-1, 3), D.reshape(-1, 3); x, y, z = P[F[0]]
        if np.cross(y - x, z - x) @ N[F[0, 1]] < 0: F = F[:, ::-1]
        return P, F, np.tile(U.ravel(), n), np.tile(V.ravel(), n), N
def outward(f, u, v, e=2e-3):
    """points of a surface and which way its skin looks there"""
    P = f(u, v); n = unit(np.cross(f(np.clip(u + e, 0, 1), v) - f(np.clip(u - e, 0, 1), v), f(u, v + e) - f(u, v - e))); return P, n
def bristle(root, way, long, bend=(0, 0, 0), jit=.15, seed=0):
    """hairs for Hairs(): from every root along its way, bending over toward `bend`, no two alike"""
    g = np.random.default_rng(seed); root = np.atleast_2d(A(root, float)); way = unit(np.broadcast_to(A(way, float), root.shape) + g.normal(0, jit, root.shape)); L = (np.broadcast_to(np.asarray(long, float), (len(root),)) * np.exp(g.normal(0, .16, len(root))))[:, None, None]; t = np.linspace(0, 1, 4)[None, :, None]
    return root[:, None] + (way[:, None] * t + np.broadcast_to(A(bend, float), root.shape)[:, None] * t ** 2) * L
def rim_of(mid, u, b, deep=.04):
    """points on a blade's rim and the way out of it there"""
    u, b = np.broadcast_arrays(np.asarray(u, float), np.asarray(b, float)); P = mid(u, b); return P, unit(P - mid(lerp(u, .5, deep), b * (1 - deep)))

def _volume(P):
    V = P.reshape(-1, 3) - P.mean((0, 1)); F = grid(P.shape[0], P.shape[1], False); return np.einsum('ij,ij->', V[F[:, 0]], np.cross(V[F[:, 1]], V[F[:, 2]]))

def tube(path, r1, r2=None, up=(0, 0, 1), square=2., ends=(.12, .12), shape=None):
    """a limb along path (points or a curve): r1(t) half its width sideways, r2(t) half its height; ends = how much of each end rounds off; shape(t, a) = a factor on the radius"""
    c = path if callable(path) else curve(path); r1 = _fn(r1); r2 = r1 if r2 is None else _fn(r2); up = unit(A(up, float))
    def f(u, v):
        d = c.d(u); side = unit(np.cross(up, d)); top = np.cross(d, side); a = v * 2 * np.pi; ca, sa = np.cos(a), np.sin(a); e = 2 / square; ca, sa = np.sign(ca) * np.abs(ca) ** e, np.sign(sa) * np.abs(sa) ** e
        k = np.sqrt(np.clip(1 - (1 - np.clip(u / ends[0], 0, 1)) ** 2, 0, 1)) * np.sqrt(np.clip(1 - (1 - np.clip((1 - u) / ends[1], 0, 1)) ** 2, 0, 1))
        if shape is not None: k = k * shape(u, a)
        return c(u) + side * (r1(u) * k * ca)[..., None] + top * (r2(u) * k * sa)[..., None]
    f.curve = c; return f
def _fn(r):
    if callable(r): return r
    if np.ndim(r) == 0: return lambda t: np.full(np.shape(t), float(r))
    from scipy.interpolate import PchipInterpolator
    r = A(r, float); return PchipInterpolator(np.linspace(0, 1, len(r)), r) if r.ndim == 1 else PchipInterpolator(r[:, 0], r[:, 1])

def sheet(mid, thick, round_u=10., round_b=10., bias=0., face=None, away=None):
    """a plate: mid(u, b) = its middle surface, b -1 .. 1 across; thick(u, b) = half its thickness. v runs over the outer face, round the rim, back over the inner one.
    face = the way the outer one looks, or away = a point it turns its back to"""
    thick = thick if callable(thick) else (lambda u, b, t=thick: np.full(np.shape(u), float(t)))
    def normal(u, b, e=2e-3): return unit(np.cross(mid(np.clip(u + e, 0, 1), b) - mid(np.clip(u - e, 0, 1), b), mid(u, np.clip(b + e, -1, 1)) - mid(u, np.clip(b - e, -1, 1))))
    p, q = A([.5]), A([.3]); look = A(face, float) if face is not None else mid(p, q)[0] - A(away, float) if away is not None else None; turn = 1. if look is None or normal(p, q)[0] @ look >= 0 else -1.
    def f(u, v):
        v = np.mod(v, 1.) if np.any((v < 0) | (v > 1)) else v; out = v <= .5; b = np.where(out, 4 * v - 1, 3 - 4 * v); b = np.sin(b * np.pi / 2) * .35 + b * .65      # rows gather at the rim, where the outline is
        n = normal(u, b) * turn
        k = np.sqrt(np.clip(1 - np.abs(b) ** round_b, 0, 1)) * np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** round_u, 0, 1)); return mid(u, b) + n * (thick(u, b) * k * np.where(out, 1 + bias, -1 + bias))[..., None]
    return f
def cushion(line, wide, dome, up, out, hollow=.35, close=2.6, wave=0., seed=1):
    """a thick pad: line = the way it lies, wide = (lo, hi) how far it reaches against and along `up`, dome = how high its outer face swells toward `out`, hollow = how much of that the inner face has. The two meet in one clear edge"""
    c = curve(line); lo, hi, dome = _fn(wide[0]), _fn(wide[1]), _fn(dome); up, out = unit(A(up, float)), unit(A(out, float))
    def f(u, v):
        d = c.d(u); w = unit(up - d * (d @ up)[..., None]); n = np.cross(d, w); n = n * np.sign(n @ out)[..., None]; a = v * 2 * np.pi; k = np.clip(1 - np.abs(2 * u - 1) ** close, 0, 1) ** .5; ca, sa = np.cos(a), np.sin(a)
        y = np.where(ca > 0, hi(u), lo(u)) * np.sign(ca) * np.abs(ca) ** .85 * k; P = c(u) + w * y[..., None] + n * (dome(u) * k ** .8 * np.where(sa > 0, np.abs(sa) ** .9, -hollow * np.abs(sa) ** .9))[..., None]
        return P * 1. if not wave else P + (w * np.sign(ca)[..., None] + d * (2 * u - 1)[..., None] * .5) * (wave * noise(P * 9, seed) * np.abs(ca) ** 3)[..., None]
    return f
def marks(polys, box, soft=.022, px=220):
    """fields of colour read off a living animal, as one map of depth: how far inside a field a point (x, y) lies, in units, below 0 outside. Corners are rounded as a skin draws them. box = x0, y0, x1, y1"""
    from PIL import Image, ImageDraw
    from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
    x0, y0, x1, y1 = box; W, H = int((x1 - x0) * px), int((y1 - y0) * px); D = np.full((H, W), -9.)
    for q in polys: im = Image.new('1', (W, H)); ImageDraw.Draw(im).polygon([((x - x0) * px, (y - y0) * px) for x, y in q], fill=1); on = np.array(im); D = np.maximum(D, gaussian_filter(np.where(on, distance_transform_edt(on), -distance_transform_edt(~on)) / px, soft * px))
    return lambda x, y: map_coordinates(D, [(np.asarray(y) - y0) * px, (np.asarray(x) - x0) * px], order=1, mode='nearest')
def leaf(axis, across, lo, hi, camber=0., curl=0., teeth_lo=None, teeth_hi=None):
    """the middle surface of a petal: axis = its line (points), across = the way its width runs, lo(t) and hi(t) = how far it reaches to either side; camber bows it across, curl(t) twists it (rad);
    teeth_lo, teeth_hi (t) = thorns that stand out of the rim alone"""
    c = axis if callable(axis) else curve(axis); lo, hi, camber, curl = _fn(lo), _fn(hi), _fn(camber), _fn(curl); across = unit(A(across, float))
    def mid(u, b):
        d = c.d(u); w = unit(across - d * (d @ across)[..., None]); n = np.cross(d, w); a = curl(u)[..., None]; w, n = w * np.cos(a) + n * np.sin(a), n * np.cos(a) - w * np.sin(a)
        x = lerp(-lo(u), hi(u), (b + 1) / 2) * np.sqrt(np.clip(1 - np.abs(2 * u - 1) ** 14, 0, 1))      # both ends close in a round
        if teeth_lo: x = x - teeth_lo(u) * np.clip(-b, 0, 1) ** 9
        if teeth_hi: x = x + teeth_hi(u) * np.clip(b, 0, 1) ** 9
        return c(u) + w * x[..., None] + n * (camber(u) * (1 - b ** 2))[..., None]
    mid.curve = c; return mid

# ---- patterns that are grown, not placed
def sown(f, size, seed, vs=(0., .5), room=1.25, most=160, tries=5000):
    """places on a surface where spots begin, none nearer to another than both have room to grow: size(P, u, v) = how wide one grows there (0 = none). -> seeds for grown_spots"""
    g = np.random.default_rng(seed); u, v = g.random(tries), g.uniform(*vs, tries); P = f(u, v); R = size(P, u, v); out = []; C = np.zeros((0, 3)); r = np.zeros(0)
    for i in [i for i in np.argsort(-R * np.exp(g.normal(0, .30, tries))) if R[i] > 0]:      # the widest first: they take their room and the small ones fill what is left
        k = R[i] * np.exp(g.normal(0, .22))
        if len(C) and (np.linalg.norm(C - P[i], axis=1) < (r + k) * room).any(): continue
        C, r = np.concatenate([C, P[i:i + 1]]), np.append(r, k); out.append((P[i], k, g.normal(size=3), 1 + .9 * g.random() ** 3))
        if len(out) >= most: break
    return out
def grown_spots(P, seeds, gap, wob=.03, f=5., seed=1, round_=.026):
    """how deep each point lies inside a spot, in units (below 0: outside). Every seed spreads evenly until it reaches its own size or comes within `gap` of a neighbour: where they crowd,
    they press each other into rounded cells with even lanes between, as the living coat has. seeds = [(point, radius, axis, stretch)]"""
    Q = P + wob * np.stack([noise(P * f, seed), noise(P * f, seed + 7), noise(P * f, seed + 13)], -1); D = []; R = A([s[1] for s in seeds])
    if len(seeds) > 20:      # many: only the few that lie near a point can own it
        from scipy.spatial import cKDTree
        c, ax, st = A([s[0] for s in seeds], float), unit(A([s[2] for s in seeds], float)), A([s[3] for s in seeds], float); near = cKDTree(c).query(Q.reshape(-1, 3), 7)[1].reshape(Q.shape[:-1] + (7,)); d = Q[..., None, :] - c[near]; al = (d * ax[near]).sum(-1); W = np.sqrt(np.maximum((d ** 2).sum(-1) - al ** 2, 0) + (al / st[near]) ** 2) - R[near]; k = np.argsort(W, -1)[..., :3]; i, w = np.take_along_axis(near, k, -1), np.take_along_axis(W, k, -1)
    else:
        for c, r, ax, st in seeds: d = Q - A(c); ax = unit(A(ax, float)); al = d @ ax; D.append(np.sqrt(np.maximum((d ** 2).sum(-1) - al ** 2, 0) + (al / st) ** 2))
        W = np.stack(D, -1) - R; i = np.argsort(W, -1)[..., :3]; w = np.take_along_axis(W, i, -1)
    own = -w[..., 0]
    own = own + 1.23 * round_; k = 1.73 * round_; g = [(w[..., j] - w[..., 0] - gap) / 2 for j in (1, 2)]; m = np.minimum(np.minimum(own, g[0]), g[1]); soft = -k * np.log(np.exp(-(own - m) / k) + np.exp(-(g[0] - m) / k) + np.exp(-(g[1] - m) / k)) + m
    if soft.ndim == 2 and min(soft.shape) > 8: from scipy.ndimage import gaussian_filter; soft = gaussian_filter(soft, [np.clip(round_ / (np.median(np.linalg.norm(np.diff(P, axis=a), axis=-1)) + 1e-6), 0, 60) for a in (0, 1)], mode='nearest')      # a skin draws its edges short: no corner stays sharp
    return soft, np.maximum(R[i[..., 0]], .05), i[..., 0]
_MAZE = {}
def maze(x, y):
    """winding lines two substances draw as they spread and feed on each other (Gray and Scott), worked out once on a tile that repeats. 0..1, one unit = one wavelength"""
    from scipy.ndimage import map_coordinates
    if not _MAZE:
        n = 160; r = np.random.default_rng(4); V = np.zeros((n, n), 'f4')
        for p, q in r.integers(0, n - 8, (60, 2)): V[p:p + 7, q:q + 7] = .5
        U = 1 - V; F, K = .055, .062
        lap = lambda Z: .2 * (np.roll(Z, 1, 0) + np.roll(Z, -1, 0) + np.roll(Z, 1, 1) + np.roll(Z, -1, 1)) + .05 * (np.roll(Z, (1, 1), (0, 1)) + np.roll(Z, (1, -1), (0, 1)) + np.roll(Z, (-1, 1), (0, 1)) + np.roll(Z, (-1, -1), (0, 1))) - Z
        for _ in range(5000): uv = U * V * V; U += lap(U) - uv + F * (1 - U); V += .5 * lap(V) + uv - (F + K) * V
        a, b = np.percentile(V, [4, 96]); G = np.abs(np.fft.fft2(V - V.mean())) ** 2; k = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)); _MAZE['t'] = (np.clip((V - a) / (b - a), 0, 1), n / max((G * k).sum() / G.sum(), 1))
    T, w = _MAZE['t']; return map_coordinates(T, [np.asarray(y) * w, np.asarray(x) * w], order=1, mode='grid-wrap')
def cells(x, y, seed=0):
    """plates that spread from scattered points until they touch: 0 on the seam between two, 1 in the middle of one. One unit = one plate"""
    x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float)); x, y = x + .16 * np.sin(y * 2.3 + 1), y + .16 * np.sin(x * 2.1); i, j = np.floor(x), np.floor(y); D = []
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): h = np.sin((i + a) * 127.1 + (j + b) * 311.7 + seed) * 43758.5; g = np.sin((i + a) * 269.5 + (j + b) * 183.3 + seed) * 24634.6; D.append(np.hypot(i + a + .5 + .8 * (h - np.floor(h) - .5) - x, j + b + .5 + .8 * (g - np.floor(g) - .5) - y))
    D = np.sort(np.stack(D, -1), -1); return np.clip((D[..., 1] - D[..., 0]) / .6, 0, 1)

# ---- the picture all pieces share
def pack(surfs, W, H, pad=6):
    """places every surface that owns its picture in W x H, all at one density (times its own dens)"""
    own = [s for s in surfs if s.share is None]
    def tryit(q):
        S = sorted(((max(int(s.high * q * s.dens), 6) + 2 * pad, max(int(s.wide * q * s.dens), 8) + 2 * pad, s.name) for s in own), reverse=True); sky = [(0, 0, W)]; R = {}      # skyline: every piece as low and then as far left as it fits
        for h, w, n in S:
            best = None
            for i, (x, _, _) in enumerate(sky):
                if x + w > W: break
                y = max(b for a, b, c in sky[i:] if a < x + w)
                if y + h <= H and (best is None or y < best[0]): best = (y, x)
            if best is None: return None
            y, x = best; R[n] = (x + pad, y + pad, w - 2 * pad, h - 2 * pad); new = []
            for a, b, c in sky:
                if a + c <= x or a >= x + w: new.append((a, b, c)); continue
                if a < x: new.append((a, b, x - a))
                if a + c > x + w: new.append((x + w, b, a + c - x - w))
            sky = sorted(new + [(x, y + h, w)])
        return R
    lo, hi = 10., 4000.
    for _ in range(40): q = (lo * hi) ** .5; lo, hi = (q, hi) if tryit(q) else (lo, q)
    return tryit(lo), lo
def _go(i): return _ONE(_OWN[i])
def paint_all(surfs, W, H, relief=1., pad=10):
    R, q = pack(surfs, W, H, pad); C = np.full((H, W, 4), .5); C[..., 3] = 1; N = np.zeros((H, W, 3)); N[..., 2] = 1
    def one(s):      # (beyond its first and last row a piece has no slope of its own: it carries that row's on, or a dark dot sits where the net closes)
        x, y, w, h = R[s.name]; v, u = np.meshgrid((np.arange(-pad, w + pad) + .5) / w, np.clip((np.arange(-pad, h + pad) + .5) / h, 0, 1)); v1 = s.along(np.mod(v, 1.)); P = s.f(u, v1); c, r = s.paint(P, u, v1)
        if s.clear: c1 = s.paint(P, u, v1, 1.)[0]; k = np.clip(1 - (c1 - c).mean(-1), 0, 1); base = s.paint(P, u, v1, None)[0]; c = np.concatenate([np.where((k > .04)[..., None], c / np.maximum(k, .04)[..., None], base), k[..., None]], -1)
        elif c.shape[-1] == 3: c = np.concatenate([c, np.ones(c.shape[:-1] + (1,))], -1)      # (a dense coat may give a fourth number of its own: how glazed it is there)
        n = unit(np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))) * (-1 if s.flip else 1); u2 = np.clip(u, .5 / h, 1 - .5 / h)
        t = tangent_normal(P + n * (np.asarray(r) * relief)[..., None], P, False, 1.); t = np.where(np.isfinite(t), t, A([0, 0, 1.])); t[:pad], t[h + pad:] = t[pad], t[h + pad - 1]; return np.clip(c, 0, 1).astype('f4'), unit(t).astype('f4')
    global _ONE; _ONE = one; maze(np.zeros(1), np.zeros(1)); own = sorted((s for s in surfs if s.share is None), key=lambda s: -R[s.name][2] * R[s.name][3]); import multiprocessing as mp
    global _OWN; _OWN = own
    with mp.get_context('fork').Pool() as pool:
        for s, (c, t) in zip(own, pool.imap(_go, range(len(own)))): x, y, w, h = R[s.name]; at = np.s_[y - pad:y + h + pad, x - pad:x + w + pad]; C[at] = c; N[at] = t
    return C, N, R, q
def cut(s, u, v, P):
    """the net's squares cut in two, each along the diagonal that lies nearer to the true surface: a groove that crosses the net aslant stays one line and does not climb in steps"""
    a, b = np.meshgrid((u[1:] + u[:-1]) / 2, (v[1:] + v[:-1]) / 2, indexing='ij'); c = s.f(a, b); i = np.arange(P.shape[0] * P.shape[1]).reshape(P.shape[:2]); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1)
    one, two = (np.linalg.norm((x + y) / 2 - c, axis=-1) for x, y in ((P[:-1, :-1], P[1:, 1:]), (P[1:, :-1], P[:-1, 1:]))); w = (two < .97 * one - 1e-7)[..., None]; return np.concatenate([np.where(w, q[..., [0, 1, 3]], q[..., [0, 1, 2]]), np.where(w, q[..., [1, 2, 3]], q[..., [0, 2, 3]])]).reshape(-1, 3)
def build(surfs, bones, R, W, H, k, far=False):
    """one detail level: k = how much coarser than the finest. -> V F UV colour normals joints weights (kit frame)"""
    names = {b: i for i, b in enumerate(bones)}; out = [[] for _ in range(8)]; F = []; at = 0; tris = {}; walls = []
    for s in surfs:
        if far and not s.far: continue
        if isinstance(s, Hairs):
            if k > s.finest: continue
            p, f, hu, hv, no = s.mesh(); x, y, tw, th = R[s.share or s.name]; c = np.zeros((len(p), 4)); c[:, 0], c[:, 1], c[:, 3] = s.thin, 1, 0. if isinstance(s, Eggs) else PLATE; J = np.zeros((len(p), 4), 'u2'); J[:, 0] = names[s.bone] if isinstance(s.bone, str) else np.repeat([names[b] for b in s.bone], len(p) // len(s.pts)); hv = s.on[0].across(hv) if isinstance(s, Thorns) else hv; Wt = np.zeros((len(p), 4)); Wt[:, 0] = 1
            own = type(s) is Hairs; half = np.repeat(s.r, 4 * s.pts.shape[1]) * np.tile(np.repeat(thinning(s.pts.shape[1]), 2), 2 * len(s.pts)) * np.tile([-1., 1.], 2 * s.pts.shape[1] * len(s.pts)) if own else 0 * p[:, 0]      # (a hair knows its own half width: the shader keeps it from falling between two pixels)
            for o, a in zip(out, (p, np.stack([(x + hv * tw) / W, (y + hu * th) / H], -1), c, no, J, Wt, np.stack([half, 0 * half], -1) if own else p[:, [0, 2]], np.full(len(p), own))): o.append(a)
            F.append(f + at); at += len(p); tris[s.name] = len(f); continue
        u = s.rows(k); v = s.round_(k); m = len(v) - 1; U_, V_ = np.meshgrid(u, v, indexing='ij'); P = s.f(U_, V_); P[:, -1] = P[:, 0]; f = cut(s, u, v, P); f = f[:, ::-1] if s.flip else f
        p = P.reshape(-1, 3); _, w = np.unique(np.round(p / 2e-5).astype(np.int64), axis=0, return_inverse=True); ar = np.linalg.norm(np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), axis=1); f = f[ar > 1e-10]
        x, y, tw, th = R[s.share or s.name]; uv = np.stack([(x + s.across(V_) * tw) / W, (y + U_ * th) / H], -1).reshape(-1, 2); c = np.zeros((len(p), 4)); c[:, 3] = {'rod': ROD, 'plate': PLATE, False: 0.}[s.clear] if s.clear is not True else .1 + .45 * (np.clip(p[:, 1], -1, 1) + 1); c[:, 1] = 1
        c[:, 0] = (s.thin(U_, V_, P) if callable(s.thin) else np.full(U_.shape, s.thin)).ravel()
        p2 = p[:, [0, 2]]
        if s.eye is not None:
            c[:, 2] = s.eye(U_, V_).ravel()
            if s.ball: p2 = np.stack([s.ball[2](p) if len(s.ball) > 2 else unit(p - A(s.ball[0])) @ unit(A(s.ball[1], float)), 0 * p[:, 0]], -1)
        see = bool(s.soft) and (k <= 1.6 or s.soft in ('glass', 'cloud', 'flesh'))      # flesh and clear limbs are see-through near by alone; a body of glass is glass from afar too
        if see: c[:, 2] = {'glass': .70, 'stem': .74, 'cloud': .85, 'flesh': .90, 'gel': .97}.get(s.soft, 1.); c[:, 2] -= .04 * (s.soft == 'glass' and s.clear != 'plate') * (V_.ravel() > .5); p2 = 0 * p2      # (.66: a glass wall's inner face, that is its far side as one looks through)
        J = np.zeros((len(p), 4), 'u2'); Wt = np.zeros((len(p), 4))
        if isinstance(s.bone, tuple):      # (names, knots): a soft skin over a chain of joints, bending over a short stretch at each knot (u)
            nm, kn = s.bone; kn = A(kn); uu = U_.ravel(); i = np.clip(np.searchsorted(kn, uu, 'right') - 1, 0, len(nm) - 1); j = np.array([min(range(1, len(kn)), key=lambda z: abs(kn[z] - x)) for x in u])[np.repeat(np.arange(len(u)), m + 1)]; n_ = np.array([names[x] for x in nm])
            near = np.abs(uu - kn[j]) < .035; w_ = ss((uu - kn[j]) / .035, -1, 1); J[:, 0] = np.where(near, n_[j - 1], n_[i]); J[:, 1] = np.where(near, n_[j], 0); Wt[:, 0] = np.where(near, 1 - w_, 1); Wt[:, 1] = np.where(near, w_, 0)
        elif callable(s.bone):
            for j, (b, wt) in enumerate(s.bone(U_, V_)): J[:, j] = names[b] if isinstance(b, str) else np.vectorize(names.get)(b).ravel(); Wt[:, j] = np.broadcast_to(wt, U_.shape).ravel()
        else: J[:, 0] = names[s.bone]; Wt[:, 0] = 1
        stem = s.soft == 'stem' and k <= 1.6; c[:, 3] = np.where(stem, float(p[:, 1].mean() > 0), c[:, 3]); lay = (p, uv, c, normals(p, f, w.ravel()), J, Wt / Wt.sum(1, keepdims=True), p2, np.full(len(p), see))
        if stem:      # what one sees through is laid on in the order of the list: a clear limb is there twice, before the body and after it, and the shader shows the one that is right for the side one looks from (COLOR a = 1: a left one)
            for o, a in zip(out, lay): o.append(a); o.append(a + [0, 0, .02, 0] if a is c else a)
            F.insert(0, f + at); F.append(f + at + len(p)); at += 2 * len(p); tris[s.name] = 2 * len(f); continue
        if s.soft == 'glass':      # a glass wall has two faces: the inner one, seen on its far side, is drawn before everything that lies in it. Each has points of its own, told apart by a shade of their mark: Godot's importer walks over a net from neighbour to neighbour, so with points shared at the rim it drew the near wall straight after the far one, and what lies between them was hidden in parts
            if not walls: F.append(None)      # here the near walls go in, those behind first: through the belly one sees the tail, never the other way round
            far_ = V_.ravel()[f].mean(1) > .5; one = .70 + 0 * c[:, 2]; two = one + (.01 if s.clear == 'plate' else -.04)
            for g, b in ((f[far_], two), (f[~far_], one)):
                keep, at_ = np.unique(g, return_inverse=True); c2 = c.copy(); c2[:, 2] = b
                for o, a in zip(out, lay): o.append((c2 if a is c else a)[keep])
                F.insert(0, at_.reshape(-1, 3) + at) if b is two else walls.append((p[g, 0].mean(), at_.reshape(-1, 3) + at)); at += len(keep)
            tris[s.name] = len(f); continue
        for o, a in zip(out, lay): o.append(a)
        F.append(f + at); at += len(p); tris[s.name] = len(f)
    F = [g for f in F for g in ([f] if f is not None else [w for _, w in sorted(walls, key=lambda z: z[0])])]
    V, UV, C, N, J, Wt, P2, hair = (np.concatenate(o) for o in out); return V, np.concatenate(F), UV, C, N, J, Wt, tris, P2, hair

def open_sky(V, F, N, P=None, Q=None, res=.022, dirs=110, near=.06):
    """how much of the light from all round (more from above) reaches each point past the animal's own parts, 0..1: the solid is seen from many sides as a height picture"""
    P, Q = (V, F) if P is None else (P, Q); r = np.random.default_rng(1); a, b, c = P[Q[:, 0]], P[Q[:, 1]], P[Q[:, 2]]; ar = np.linalg.norm(np.cross(b - a, c - a), axis=1); i = r.choice(len(Q), 420000, p=ar / ar.sum()); s = r.random((len(i), 2)); s = np.where(s.sum(1, keepdims=True) > 1, 1 - s, s); pts = a[i] + (b[i] - a[i]) * s[:, :1] + (c[i] - a[i]) * s[:, 1:]
    k = np.arange(dirs) + .5; z = 1 - 2 * k / dirs; w = k * 2.399963; D = np.stack([np.sqrt(1 - z * z) * np.cos(w), np.sqrt(1 - z * z) * np.sin(w), z], -1); got = np.zeros(len(V)); most = np.full(len(V), 1e-6)
    for d in D:
        t = unit(np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0])); e = np.cross(d, t); lo = np.array([(pts @ t).min(), (pts @ e).min()]) - 3 * res; q = lambda X: np.floor((np.stack([X @ t, X @ e], -1) - lo) / res).astype(int)
        g = q(pts); n = g.max(0) + 4; H = np.full(n, -9.); np.maximum.at(H, (g[:, 0], g[:, 1]), pts @ d); v = np.clip(q(V + N * .02), 0, n - 1); h = (V + N * .02) @ d; f = np.clip(N @ d, 0, 1) * (.4 + .6 * max(d[2], 0)); got += f * (1 - np.clip((H[v[:, 0], v[:, 1]] - h - near) / near, 0, 1)); most += f
    return got / most

to_game = lambda V, k=1.: np.stack([-V[..., 1], V[..., 2], -V[..., 0]], -1) * k
def solids(mesh, bones, groups, size, most=120):
    """what can be touched: one convex body a group {bone: [bones whose skin it wraps]}, in game metres from that bone's joint"""
    V, J, W = mesh[0], mesh[5], mesh[6]; names = list(bones); main = J[np.arange(len(J)), W.argmax(1)]; out = []
    for b, own in groups.items():
        P = to_game(V[np.isin(main, [names.index(o) for o in own])] - A(bones[b][1], float), size); k = np.arange(most) + .5; z = 1 - 2 * k / most; w = k * 2.399963; D = np.stack([np.sqrt(1 - z * z) * np.cos(w), np.sqrt(1 - z * z) * np.sin(w), z], -1)
        P = P - P.mean(0) * 0; Q = P / (P.std(0) + 1e-6); keep = sorted(set((Q @ D.T).argmax(0).tolist()))      # the outermost point each way round, measured in the shape's own stretch: a flat claw keeps its rim
        out.append(dict(bone=b, points=np.round(P[keep], 5).ravel().tolist()))
    return out
def glb(path, name, mesh, bones, size, extras, pics=()):
    """one skinned mesh, its hairs (if it has any) as a second surface. bones = {name: (parent or None, point)}, every one unturned at rest"""
    V, F, UV, C, N, J, Wt = mesh[:7]; V, N = to_game(V, size), to_game(N); B = []; views = []; acc = []
    def put(a, ct, ty, target=None, norm=False, mm=False):
        b = a.tobytes(); b += b'\0' * (-len(b) % 4); views.append(dict(buffer=0, byteOffset=sum(map(len, B)), byteLength=len(b), **({'target': target} if target else {}))); B.append(b)
        acc.append(dict(bufferView=len(views) - 1, componentType=ct, count=a.size if ty == 'SCALAR' else len(a), type=ty, **({'normalized': True} if norm else {}), **(dict(min=a.min(0).astype(float).tolist(), max=a.max(0).astype(float).tolist()) if mm else {}))); return len(acc) - 1
    hair = mesh[9] if len(mesh) > 9 else np.zeros(len(V), bool); P2 = mesh[8] if len(mesh) > 8 else mesh[0][:, [0, 2]]; prims = []
    for i, w in enumerate((~hair, hair)):
        if not w.any(): continue
        new = np.cumsum(w) - 1; f = new[F[w[F[:, 0]]]]; at = dict(POSITION=put(V[w].astype('<f4'), 5126, 'VEC3', 34962, mm=True), NORMAL=put(N[w].astype('<f4'), 5126, 'VEC3', 34962), TEXCOORD_0=put(UV[w].astype('<f4'), 5126, 'VEC2', 34962), TEXCOORD_1=put(P2[w].astype('<f4'), 5126, 'VEC2', 34962), COLOR_0=put(np.round(np.clip(C[w], 0, 1) * 65535).astype('<u2'), 5123, 'VEC4', 34962, True), JOINTS_0=put(J[w].astype('<u2'), 5123, 'VEC4', 34962), WEIGHTS_0=put(Wt[w].astype('<f4'), 5126, 'VEC4', 34962)); prims.append(dict(attributes=at, indices=put(f.astype('<u4').ravel(), 5125, 'SCALAR', 34963), material=i))
    names = list(bones); pos = {b: to_game(A(bones[b][1], float), size) for b in names}; M = np.tile(np.eye(4), (len(names), 1, 1)); M[:, 3, :3] = [-pos[b] for b in names]; ib = put(M.astype('<f4'), 5126, 'MAT4')
    nodes = [dict(name=name, mesh=0, skin=0, extras=extras), dict(name='rig', children=[])]
    for b in names: par = bones[b][0]; nodes.append(dict(name=b, translation=(pos[b] - (pos[par] if par else 0)).tolist()))
    for i, b in enumerate(names): par = bones[b][0]; q = nodes[2 + names.index(par)] if par else nodes[1]; q.setdefault('children', []).append(2 + i)
    mat = dict(name='skin', pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.4)); imgs = []
    for p in pics: b = open(p, 'rb').read(); n = len(b); b += b'\0' * (-n % 4); views.append(dict(buffer=0, byteOffset=sum(map(len, B)), byteLength=n)); B.append(b); imgs.append(dict(name=os.path.basename(p)[:-4], mimeType='image/png', bufferView=len(views) - 1))
    if imgs: mat['pbrMetallicRoughness']['baseColorTexture'] = dict(index=0); mat['normalTexture'] = dict(index=1)
    if len(imgs) > 2: mat['emissiveTexture'] = dict(index=2)      # what lies inside a clear body
    D = dict(asset=dict(version='2.0', generator='creatures/shell/kit.py 0.2.0'), scene=0, scenes=[dict(nodes=[0, 1])], nodes=nodes, meshes=[dict(name=name, primitives=prims)], materials=[mat] + [dict(name='hair')] * (len(prims) > 1), skins=[dict(inverseBindMatrices=ib, joints=list(range(2, 2 + len(names))))], accessors=acc, bufferViews=views, buffers=[dict(byteLength=sum(map(len, B)))])
    if imgs: D['images'] = imgs; D['textures'] = [dict(source=i) for i in range(len(imgs))]
    j = json.dumps(D, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); b = b''.join(B); open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(b)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(b), 0x004E4942) + b)

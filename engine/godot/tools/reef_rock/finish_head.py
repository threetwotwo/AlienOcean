"""finish_head.py 0.1.0: one grown head (grow_head.py's field) -> the game's piece: a light mesh, its collision, and maps that hold what the
mesh lets go. Everything is read from the same field the rock was grown in, so nothing is cast by rays and no seam or miss can appear:
  mesh   the field's surface, thinned where it is quiet, kept at edges and hollows; normals are the field's own.
  N      the field's normal at every texel + the close-up layer (crust margins, borer holes, dissolved pits), against the mesh's own frame.
  ORM    R = open to the light within 0.5 m, G = roughness, B = cavity.
  BC     the coat, grown by light: a crust per settler, each with its own tolerance, so a zone's edge is a row of crust margins.
Writes <out>/<name>.glb (body, <name>_TRI its collision skin; Y up, TANGENT and COLOR_0 in it) and T_<name>_{BC,N,ORM}.png.
Run: python3 finish_head.py <grown.npz> <record.json> <name> <out dir> [--tris 30000] [--res 2048] [--no-col]
"""
import argparse, json, math, os, struct, sys, time
import numpy as np
from numba import njit, prange
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grid as G
from grid import vnoise
from grow_head import surface, families

PALETTE = {  # sRGB bytes, as seen (the game lays nothing on them). Warm rose-cream stone in the sun, mauve walls, plum shade: a middle tone between the pale sand and the corals, which stay the bright ones.
    'sun': (180, 161, 149), 'wall': (157, 135, 147), 'deep': (122, 106, 134), 'film': (192, 181, 160), 'young': (184, 170, 160), 'bite': (206, 198, 188),
    # what grows flat on it, and the pale growing edge of a crust
    'crust': (178, 122, 140), 'crust2': (142, 122, 158), 'turf': (137, 139, 104), 'edge': (208, 190, 182)}
COAT = 'BC2'   # the colour map's name, T_<piece>_BC2.png: a new coat for all is a new number here and in world_dress/dress_cell.gd COAT, so no store file is overwritten and no rock changes its name
SHARE = (0.24, 0.20, 0.15)   # of a rock's skin: rose crust, violet crust, olive turf; the rest is bare stone
SPREAD, EDGE = 0.52, 0.20   # how much of the stone a growth covers, how pale its edge is. More of it and the rock is camouflage, less and it is plaster (T3 at 1 m, four steps side by side, 23 Dec)


def lin(c): c = np.asarray(c, float) / 255; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def mesh_of(d, lo, h, tris):
    from skimage import measure
    import fast_simplification, trimesh
    f = d.copy(); f[0] = f[-1] = -h; f[:, 0] = f[:, -1] = -h; f[:, :, 0] = f[:, :, -1] = -h
    from scipy import ndimage
    air, n = ndimage.label(f <= 0); f = np.where((air > 1) & (f <= 0), 0.5 * h, f)   # a bubble shut in the rock is rock (label 1 holds the corner, the open water)
    for k in range(12):   # a pinch (two skins that touch along one edge) leaves an edge with four faces: the rock there is healed, a hand of cells wide, and the skin drawn again
        v, t, _, _ = measure.marching_cubes(f, 0.0, spacing=(h, h, h), gradient_direction='ascent')
        m = trimesh.Trimesh(v + lo, t, process=True); parts = m.split(only_watertight=False); m = max(parts, key=lambda p: len(p.faces))   # loose crumbs are not part of a head
        v2, t2 = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), max(0.0, 1 - tris / len(m.faces)), agg=(3, 5, 7)[k % 3])
        m2 = trimesh.Trimesh(np.round(v2, 5), t2, process=True); F2 = m2.faces; m2.update_faces((F2[:, 0] != F2[:, 1]) & (F2[:, 1] != F2[:, 2]) & (F2[:, 2] != F2[:, 0]))   # a sliver stays: taken out, it would leave a hole
        if m2.is_watertight: break
        u, c = np.unique(np.sort(m2.edges, axis=1), axis=0, return_counts=True); soft = G.blur(f, 2)
        for q in (m2.vertices[u[c != 2]].mean(1) - lo) / h:
            a = np.maximum(np.floor(q - 7).astype(int), 0); b = np.floor(q + 8).astype(int); w = np.ogrid[a[0]:b[0], a[1]:b[1], a[2]:b[2]]; sl = tuple(slice(x, y) for x, y in zip(a, b)); r = np.sqrt(sum((x - y) ** 2 for x, y in zip(w, q)))[:f[sl].shape[0], :f[sl].shape[1], :f[sl].shape[2]]
            t = np.clip((7 - r) / 3, 0, 1); f[sl] = f[sl] * (1 - t) + soft[sl] * t
    trimesh.repair.fix_normals(m2)
    return m2, dict(high=len(m.faces), dropped_parts=len(parts) - 1, tris=len(m2.faces), watertight=bool(m2.is_watertight))


def spread(shape, I, val, passes=(2, 3, 4)):
    """Values known on surface cells -> a field round the surface."""
    a = np.zeros(shape, np.float32); w = np.zeros(shape, np.float32); a[I[:, 0], I[:, 1], I[:, 2]] = val; w[I[:, 0], I[:, 1], I[:, 2]] = 1; out = None; got = None
    for r in passes:
        aa, ww = G.blur(a, r), G.blur(w, r)
        o = np.where(ww > 1e-4, aa / np.maximum(ww, 1e-6), 0)
        if out is None: out, got = o, ww > 1e-3
        else: out = np.where(got, out, o); got = got | (ww > 1e-3)
    return out


@njit(cache=True)
def raster(uv, T, res):
    """Texel -> triangle and barycentrics (texel centres)."""
    tri = np.full((res, res), -1, np.int32); bc = np.zeros((res, res, 2), np.float32)
    for t in range(len(T)):
        a, b, c = uv[T[t, 0]] * res - 0.5, uv[T[t, 1]] * res - 0.5, uv[T[t, 2]] * res - 0.5
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12: continue
        for y in range(max(int(math.floor(min(a[1], b[1], c[1]))) - 1, 0), min(int(math.ceil(max(a[1], b[1], c[1]))) + 2, res)):
            for x in range(max(int(math.floor(min(a[0], b[0], c[0]))) - 1, 0), min(int(math.ceil(max(a[0], b[0], c[0]))) + 2, res)):
                u = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / den; v = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / den; w = 1 - u - v
                e = -0.02
                if u >= e and v >= e and w >= e and (tri[y, x] < 0 or (u >= 0 and v >= 0 and w >= 0)): tri[y, x] = t; bc[y, x, 0] = u; bc[y, x, 1] = v
    return tri, bc


@njit(parallel=True, cache=True, fastmath=True)
def project(d, h, P, N, reach):
    """Slide each texel's point along the mesh normal onto the grown surface (grid coordinates); returns the field's outward normal there."""
    o = np.empty(P.shape, np.float32); n = np.empty(P.shape, np.float32)
    for i in prange(len(P)):
        x, y, z = P[i]; s = 0.0
        for q in range(6):
            v = G.at(d, x, y, z) / h
            if abs(s + v) > reach / h: v = 0.0
            x += N[i, 0] * v; y += N[i, 1] * v; z += N[i, 2] * v; s += v
        o[i, 0] = x; o[i, 1] = y; o[i, 2] = z; n[i, 0], n[i, 1], n[i, 2] = G.grad(d, x, y, z, 1.0)
    return o, n


@njit(cache=True, fastmath=True)
def _cells(x, y, z, a, seed, part, big):
    """Dissolved pits: one per cell of size a where the cell has one (part 0..1), 0.28 to big of a wide. Returns 0..1, 1 in a pit's middle."""
    u, v, w = x / a, y / a, z / a; i, j, k = int(math.floor(u)), int(math.floor(v)), int(math.floor(w)); o = 0.0
    for p in range(i - 1, i + 2):
        for q in range(j - 1, j + 2):
            for r in range(k - 1, k + 2):
                w0 = min((part - G._h(p, q, r, seed + 3)) / 0.18, 1.0)   # a pit that only just began is shallow (a yes or no here cut pits in half: jagged flakes)
                if w0 <= 0: continue
                e = math.sqrt((u - p - G._h(p, q, r, seed)) ** 2 + (v - q - G._h(p, q, r, seed + 1)) ** 2 + (w - r - G._h(p, q, r, seed + 2)) ** 2) / (0.28 + (big - 0.28) * G._h(p, q, r, seed + 4))
                if e < 1: t = 1 - e * e; o = max(o, w0 * t * t)
    return o


@njit(parallel=True, cache=True, fastmath=True)
def closeup(P, por, crust, bore, bite, seed):
    """The 5 mm to 8 cm layer at points P (m): height (m), which crust kind (0..1), how far a crust covers the stone (0..1), cavity. por = where the stone is
    open to dissolving (0..1). crust rows x y z r kind, oldest first; holes x y z r; bites: middle, direction along, half length, half width."""
    n = len(P); H = np.empty(n, np.float32); K = np.empty(n, np.float32); M = np.empty(n, np.float32); C = np.empty(n, np.float32); S = np.empty(n, np.float32)
    for i in prange(n):
        x, y, z = P[i]; h = 0.0; c = 0.0; k = 0.5; m = 0.0; pad = 0.0
        # the stone: pits in patches, never everywhere
        t = min(max((vnoise(x * 3.1, y * 3.1, z * 3.1, seed + 20) + 0.45 * vnoise(x * 9, y * 9, z * 9, seed + 21) + 2.6 * por[i] - 1.15) / 0.6, 0.0), 1.0)
        if t > 0.02:
            e = _cells(x + 0.03 * vnoise(x * 8, y * 8, z * 8, seed + 33), y, z * 1.25, 0.170, seed + 35, 0.55 * t, 0.55); a = _cells(x, y, z, 0.080, seed + 30, 0.60 * t, 0.62); b = _cells(x, y, z, 0.036, seed + 40, 0.5 * t, 0.6); h -= 0.024 * e + 0.0085 * a + 0.0032 * b; c = max(0.8 * e, 0.55 * a, 0.35 * b)
        # crusts run over it: lobed margins, thinning out to nothing; the younger lies on the older
        wx = 0.05 * vnoise(x * 9, y * 9, z * 9, seed) + 0.007 * vnoise(x * 26, y * 26, z * 26, seed + 3); f = 0.0
        for q in range(len(crust)):
            u, v, w = x - crust[q, 0], y - crust[q, 1], z - crust[q, 2]; e = u * u + v * v + w * w
            if e > 2.2 * crust[q, 3] ** 2: continue
            g = crust[q, 3] * (1 + 0.9 * wx / 0.05 * 0.35) - math.sqrt(e)
            if g > 0: t = min(g / 0.05, 1.0); t = t * t * (3 - 2 * t); k = k * (1 - t) + crust[q, 4] * t if m > 0 else crust[q, 4]; m = max(m, t); pad = max(pad, min(g / 0.09, 1.0))
        t = pad * pad * (3 - 2 * pad); h = h * (1 - 0.7 * t); c = c * (1 - 0.7 * t)   # they fill the small pits and stand no proud edge: a step reads as a line drawn on the rock
        for q in range(len(bore)):
            u, v, w = x - bore[q, 0], y - bore[q, 1], z - bore[q, 2]; r = bore[q, 3]; e = math.sqrt(u * u + v * v + w * w) / r
            if e < 1.25: t = min(max((e - 0.45) / 0.75, 0.0), 1.0); t = 1 - t * t * (3 - 2 * t); h -= 1.2 * r * t; c = max(c, t)
        b = 0.0
        for q in range(len(bite)):
            u, v, w = x - bite[q, 0], y - bite[q, 1], z - bite[q, 2]
            if u * u + v * v + w * w > 0.0025: continue
            a = u * bite[q, 3] + v * bite[q, 4] + w * bite[q, 5]; p = math.sqrt(max(u * u + v * v + w * w - a * a, 0.0)) / bite[q, 7]; e = (a / bite[q, 6]) ** 2 + p * p
            if e < 1: t = 1 - e; b = max(b, min(1.0, 2.2 * t)); h -= 0.0022 * t
        H[i] = h; K[i] = k; M[i] = m; C[i] = c; S[i] = b
    return H, K, M, C, S


@njit(parallel=True, cache=True, fastmath=True)
def margins(P, seed):
    """How far each spot runs ahead or lags: the lobes (12 and 4 cm) every zone's edge follows, -1..1."""
    o = np.empty(len(P), np.float32)
    for i in prange(len(P)): x, y, z = P[i]; o[i] = 0.62 * vnoise(x * 4.5, y * 4.5, z * 4.5, seed) + 0.38 * vnoise(x * 13, y * 13, z * 13, seed + 1)
    return o


def fill(px, cov):
    """Pull-push: every texel outside the charts takes its nearest covered neighbours' mean, so mips never mix in a foreign colour."""
    L = [(px * cov[..., None], cov.astype(np.float32))]
    while L[-1][0].shape[0] > 1:
        c, w = L[-1]; s = (c.shape[0] + 1) // 2; q = 2 * s - c.shape[0]; c = np.pad(c, ((0, q), (0, q), (0, 0))); w = np.pad(w, ((0, q), (0, q))); L.append((c.reshape(s, 2, s, 2, -1).sum((1, 3)), w.reshape(s, 2, s, 2).sum((1, 3))))
    f = L[-1][0] / np.maximum(L[-1][1], 1e-6)[..., None]
    for c, w in reversed(L[:-1]): f = np.where(w[..., None] > 0, c / np.maximum(w, 1e-6)[..., None], np.repeat(np.repeat(f, 2, 0), 2, 1)[:c.shape[0], :c.shape[1]])
    return f


def ground(P, seed, f):
    """How firmly a growth holds each spot: whole sides of a rock where it does well (2 m), territories in them (half a metre), satellites round their
    edges (a hand). Without the first a big rock is speckled all over like camouflage."""
    return 0.50 * margins(P * 0.11, seed + 11) + 0.70 * margins(P * f, seed) + 0.28 * margins(P * 1.5, seed + 7)


def coat(P, seed, up, sky, ao, young, cv, own, K, M, cav, bite, lob, pal, film_k, broad=0.0, crack=0.0):
    """The coat at each point: linear rgb, as the stone is to be seen. Light decides the zone: cream in the sun, mauve on the walls, plum where it is deep.
    On that bare stone rose crust, violet crust and olive turf hold ground against each other: whoever stands firmest has the spot, bare stone where none
    does, and a crust's growing edge is pale. A broken face is young, pale stone."""
    c = {k: lin(v) for k, v in pal.items()}; mix = lambda a, b, t: a * (1 - t[:, None]) + b[None] * t[:, None]
    s = sky + 0.10 * lob; sun = ss(s, 0.34, 0.70); deep = 1 - ss(s, 0.08, 0.34); a = mix(np.tile(c['wall'], (len(up), 1)), c['sun'], sun); a = mix(a, c['deep'], deep)
    a = mix(a, c['young'], 0.55 * young * (1 - deep) * (1 - sun))
    fl = film_k * ss(up + 0.10 * lob, 0.86, 0.95) * ss(sky, 0.5, 0.75) * (1 - ss(cv, 2, 6)); a = mix(a, c['film'], fl)       # sand settles on flat tops
    q = np.random.default_rng(seed + 61).uniform(0.6, 1.4, 3); own_share = lambda x, n: x - np.quantile(x[::max(1, len(x) // 40000)], 1 - SHARE[n] * q[n])      # each rock its own mix, half of it bare
    r = own_share(ground(P, seed + 277, 0.40) - 0.15 * deep, 0); v = own_share(ground(P, seed + 297, 0.36) - 0.40 * sun, 1)                                       # rose keeps out of the dark, violet out of the sun
    t = own_share(ground(P, seed + 317, 0.45) - 0.5 * (1 - ss(sky, 0.35, 0.6)) - 0.35 * (1 - ss(up, -0.1, 0.4)), 2)                                               # turf needs light and a slope it can lie on
    for x, o1, o2, k in ((v, r, t, 'crust2'), (t, r, v, 'turf'), (r, v, t, 'crust')):
        x = x - np.maximum(np.maximum(o1, o2), 0); a = mix(a, c[k], SPREAD * ss(x, -0.025, 0.060) * (1 - 0.35 * deep))
        if k != 'turf': a = mix(a, c['edge'], EDGE * np.exp(-((x - 0.02) / 0.03) ** 2) * (1 - deep))
    a *= (1 + own)[:, None] * (1 - 1.3 * np.clip(broad, -0.16, 0.22))[:, None]                              # life and dirt gather in the hollows, grazers keep the swells clean
    g = (c['crust2'][None] * (1 - K[:, None]) + c['crust'][None] * K[:, None]) * (0.80 + 0.20 * sun)[:, None] * (1 - 0.28 * deep)[:, None]; a = a * (1 - 0.45 * M[:, None]) + g * 0.45 * M[:, None]
    a = a * (1 + 0.10 * ss(cv, 4, 14) * (1 - deep))[:, None]            # grazed rims are paler
    a = a * ((1 - 0.5 * cav) * (1 - 0.6 * crack))[:, None]; return mix(a, c['bite'], 0.6 * bite), sun, deep, fl


def dry(a, P, up, sky, sea, seed):
    """What stands out of the sea (record key `sea`, the still surface in the piece's own metres): a dark band of film where the swell wets it, pale limestone
    over that, grey runs where the rain comes down, green on the flats the spray no longer reaches. Neutral stone: under water the
    rose of the coat is taken back by the water, in the air it would read as skin."""
    z = P[:, 2] - sea + 0.05 * margins(P * 0.6, seed + 91); t = ss(z, 0.20, 0.45); band = ss(z, -0.12, 0.02) * (1 - ss(z, 0.22, 0.45)); mix = lambda x, y, k: x * (1 - k[:, None]) + y * k[:, None]
    b = mix(np.tile(lin((149, 154, 152)), (len(a), 1)), lin((211, 216, 212))[None], ss(sky, 0.25, 0.7)); b = b * (1 - 0.22 * ss(margins(P * np.array([1.3, 1.3, 0.12]), seed + 92), 0.0, 0.5))[:, None]
    b = mix(b, lin((83, 116, 62))[None], 0.9 * ss(up + 0.12 * margins(P * 0.8, seed + 93), 0.66, 0.84) * ss(z, 0.65, 0.95) * ss(margins(P * 0.3, seed + 94), -0.35, 0.05))
    return mix(mix(a, b, t), lin((70, 77, 66))[None], 0.7 * band)


def finish(g, rec, name, out, tris, res, col=True, pal=None, log=print, on=None):
    t0 = time.time(); d = g['d'].astype(np.float32); lo = g['lo']; h = float(g['h']); young = g['young'].astype(np.float32); seed = rec['seed']; rng = np.random.default_rng(seed + 900)
    pal = {**PALETTE, **(pal or {}), **{k: tuple(v) for k, v in rec.get('palette', {}).items()}}
    if on is None: m, info = mesh_of(d, lo, h, tris); log('mesh %.1f s %s' % (time.time() - t0, info))
    # light and form on the grown surface, once
    Ps, Ns, cv, sh = surface(d, lo, h); I = np.clip(np.round((Ps - lo) / h).astype(int), 0, np.array(d.shape) - 1); D = G.dirs(96)
    LT = G.light(d, h, ((Ps - lo) / h).astype(np.float32), Ns.astype(np.float32), D, 0.5, -1e9); sky = spread(d.shape, I, LT[:, 1]); ao = spread(d.shape, I, LT[:, 0]); cvf = spread(d.shape, I, cv.astype(np.float32)); log('light %.1f s' % (time.time() - t0))
    # settlers of the close-up layer: crusts in families where the light is half (walls, rims' undersides), borers in the shade
    above = Ps[:, 2] > -0.05; up = Ns[:, 2]; area = above.sum() * h * h; q = np.exp(-((LT[:, 1] - 0.28) / 0.14) ** 2) * above * (young[I[:, 0], I[:, 1], I[:, 2]] < 0.5)
    cr = [[*Ps[i], [0.34, 0.24, 0.17, 0.11, 0.08][min(n, 4)] * rng.uniform(0.75, 1.3), float(kd)] for f in families(Ps, q, rng, int(area * rec.get('crusts_m2', 0.7)), [2, 5], 0.36, 0.7) for kd in [rng.uniform() < 0.55] for n, i in enumerate(f)]
    crust = np.array(cr or np.zeros((0, 5))); shy = np.clip(0.30 - LT[:, 1], 0, 0.3) * above
    B = [[*(Ps[i] + Ns[i] * 0.1 * r), r] for f in families(Ps, shy * (up < 0.4), rng, int(area * 0.6), [5, 11], 0.06, 0.60) for i in f for r in [rng.uniform(0.003, 0.0065)]]; B = np.array(B or np.zeros((0, 4)))
    # a parrotfish grazes a sunlit rim in passes: a few short scrapes side by side, all running about the same way
    bites = []
    for f in families(Ps, np.clip(cv - 2.5, 0, 6) * above * (up > 0.25) * (LT[:, 1] > 0.5), rng, int(area * rec.get('grazed_m2', 1.1)), [5, 11], 0.10, 0.35):
        t = np.cross(Ns[f[0]], rng.normal(size=3)); t /= np.linalg.norm(t)
        for i in f: a = t + 0.25 * rng.normal(size=3); a -= Ns[i] * (a @ Ns[i]); a /= np.linalg.norm(a); L = rng.uniform(0.010, 0.020); bites.append([*Ps[i], *a, L, L * rng.uniform(0.30, 0.45)])
    bites = np.array(bites or np.zeros((0, 8)))
    por = spread(d.shape, I, (np.clip(0.75 - LT[:, 1] + 0.05 * np.clip(cv - 2, 0, 5) * (up < 0.3), 0, 0.6) * (up < 0.75)).astype(np.float32)); wide = G.blur(G.blur(d, max(1, int(round(0.11 / h)))), max(1, int(round(0.06 / h)))); bw = float(wide[I[:, 0], I[:, 1], I[:, 2]].std()) + 1e-9; crk = g['crack'].astype(np.float32) if 'crack' in g else np.zeros(d.shape, np.float32); ov = np.random.default_rng(seed + 5).uniform(-0.05, 0.05, 512); owner = g['owner'].astype(int); log('settlers: %d crusts, %d borer holes, %d bites' % (len(crust), len(B), len(bites)))
    # charts
    bs = G.blur(d, 1); gn = lambda P: np.stack(_grad(bs, ((P - lo) / h).astype(np.float32)), 1)
    if on is None:
        import xatlas
        V = np.asarray(m.vertices, np.float32); F = np.asarray(m.faces, np.uint32); at = xatlas.Atlas(); at.add_mesh(V, F)
        co = xatlas.ChartOptions(); co.max_cost = 4.0; co.normal_deviation_weight = 1.5; po = xatlas.PackOptions(); po.resolution = res; po.padding = 6; po.bilinear = True
        at.generate(co, po); vm, T, uv = at[0]; V = V[vm]; T = T.astype(np.int64); uv = uv.astype(np.float64); log('charts %.1f s: %d charts, %.0f %% used, atlas %dx%d' % (time.time() - t0, at.chart_count, 100 * at.utilization, at.width, at.height))
        if at.atlas_count > 1: raise SystemExit('more than one atlas page')
        k = max(at.width, at.height) / res; uv = uv * np.array([at.width, at.height]) / (max(at.width, at.height))   # square page
    else: V, T, uv = read_glb(on)   # a new coat on the finished piece: same mesh, same charts, only the colour map is made again
    N = gn(V); tan = tangents(V, N, uv, T)
    # texels
    tri, bc = raster(uv, T, res); cov = tri >= 0; t = tri[cov]; b = bc[cov]; w3 = np.c_[b, 1 - b.sum(1)][:, :, None]
    def lerp(A): return (A[T[t]] * w3).sum(1)
    P = lerp(V); Nm = lerp(N); Nm /= np.linalg.norm(Nm, axis=1, keepdims=True); Tm = lerp(tan[:, :3]); Tm /= np.maximum(np.linalg.norm(Tm, axis=1, keepdims=True), 1e-6); sg = tan[T[t, 0], 3]; Bm = np.cross(Nm, Tm) * sg[:, None]
    Q, Nh = project(d, h, ((P - lo) / h).astype(np.float32), Nm.astype(np.float32), 0.05); texel = math.sqrt(np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1).sum() / 2 / cov.sum()); log('texels %.1f s: %.1f mm each, %.2f %% off the grown surface' % (time.time() - t0, 1000 * texel, 0))
    bad = ~(np.linalg.norm(Nh, axis=1) > 0.5) | ~np.isfinite(Q).all(1); Nh[bad] = Nm[bad]; Q[bad] = ((P - lo) / h)[bad]
    Pw = Q * h + lo; e = 0.0025; U = np.cross(Nh, np.where(np.abs(Nh[:, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]])); U /= np.linalg.norm(U, axis=1, keepdims=True); Vv = np.cross(Nh, U)
    po_ = G.sample(por, Q); H, K, M, C, S = closeup(Pw, po_, crust, B, bites, seed); H1 = closeup(Pw + U * e, po_, crust, B, bites, seed)[0]; H2 = closeup(Pw + Vv * e, po_, crust, B, bites, seed)[0]
    Nd = Nh - U * ((H1 - H) / e)[:, None] - Vv * ((H2 - H) / e)[:, None]; Nd /= np.linalg.norm(Nd, axis=1, keepdims=True); log('close-up %.1f s' % (time.time() - t0))
    A = np.stack([Tm, Bm, Nm], 2); tn = np.linalg.solve(A, Nd[:, :, None])[:, :, 0]; tn[:, 2] = np.maximum(tn[:, 2], 0.08); tn /= np.linalg.norm(tn, axis=1, keepdims=True)
    own_f = spread(d.shape, I, ov[owner[I[:, 0], I[:, 1], I[:, 2]] % 512].astype(np.float32)); own_at = lambda q: G.sample(own_f, q)
    g1 = lambda f: G.sample(f, Q); s_ = g1(sky); a_ = g1(ao); y_ = np.clip(g1(young), 0, 1); c_ = g1(cvf); rgb, sun, deep, fl = coat(Pw, seed, Nh[:, 2], s_, a_, y_, c_, own_at(Q), K, M, C, S, margins(Pw, seed + 50), pal, rec.get('film', 0.7), 0.11 * g1(wide) / bw, np.clip(g1(crk), 0, 1))
    if 'sea' in rec: rgb = dry(rgb, Pw, Nh[:, 2], s_, rec['sea'], seed)
    def page(x):
        p = np.zeros((res, res, x.shape[1]), np.float32); p[cov] = x; return fill(p, cov)
    os.makedirs(out, exist_ok=True); save = lambda tag, p: Image.fromarray((np.clip(p, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, 'T_%s_%s.png' % (name, tag)))
    if on is not None: save(COAT, srgb(page(rgb))); return log('coat %.1f s' % (time.time() - t0))
    p = page(tn); p /= np.maximum(np.linalg.norm(p, axis=2, keepdims=True), 1e-6); save('N', p * 0.5 + 0.5)
    save('ORM', page(np.stack([a_ * (1 - 0.5 * C), 0.86 + 0.06 * sun - 0.10 * deep, C], 1))); save(COAT, srgb(page(rgb)))
    # vertex paint: the same coat, for anything that draws the piece without its maps
    qv = ((V - lo) / h).astype(np.float32); gv = lambda f: G.sample(f, qv); Hv, Kv, Mv, Cv, _ = closeup(V.astype(np.float64), gv(por), crust, B[:0], bites[:0], seed)
    vc = coat(V.astype(np.float64), seed, N[:, 2], gv(sky), gv(ao), np.clip(gv(young), 0, 1), gv(cvf), own_at(qv), Kv, Mv, Cv, 0 * Cv, margins(V.astype(np.float64), seed + 50), pal, rec.get('film', 0.7), 0.11 * gv(wide) / bw, np.clip(gv(crk), 0, 1))[0]
    if 'sea' in rec: vc = dry(vc, V.astype(np.float64), N[:, 2], gv(sky), rec['sea'], seed)
    solid = []
    if col:   # static rock: one closed skin of the same field, exact to about a centimetre, so a coral's foot and a hand meet what is drawn (hulls stood up to 6 cm proud)
        import fast_simplification
        cvv, cf = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), max(0.0, 1 - rec.get('solid_tris', max(3000, tris // 10)) / len(m.faces))); solid = [(cvv, cf)]
    yup = lambda x: np.stack([x[:, 0], x[:, 2], -x[:, 1]], 1).astype(np.float32)
    write_glb(os.path.join(out, name + '.glb'), [dict(name=name, POSITION=yup(V), NORMAL=yup(N), TANGENT=np.c_[yup(tan[:, :3]), tan[:, 3]].astype(np.float32), TEXCOORD_0=uv.astype(np.float32), COLOR_0=np.c_[vc, np.ones(len(vc))].astype(np.float32), F=T)]
              + [dict(name=name + '_TRI', POSITION=yup(np.asarray(v)), F=np.asarray(f)) for v, f in solid])
    info.update(name=name, texel_mm=round(1000 * texel, 1), res=res, area=round(float(m.area), 1), crusts=len(crust), solid_tris=sum(len(f) for v, f in solid), bounds=m.bounds.round(2).tolist(), s=round(time.time() - t0, 1)); json.dump(info, open(os.path.join(out, name + '.json'), 'w'), indent=1)
    log('done %.1f s' % (time.time() - t0)); return info


@njit(parallel=True, cache=True, fastmath=True)
def _grad(f, Q):
    a = np.empty(len(Q), np.float32); b = np.empty(len(Q), np.float32); c = np.empty(len(Q), np.float32)
    for i in prange(len(Q)): a[i], b[i], c[i] = G.grad(f, Q[i, 0], Q[i, 1], Q[i, 2], 1.0)
    return a, b, c


def tangents(V, N, uv, T):
    """Per-vertex frame in glTF's convention (w = sign of the bitangent, v down the picture as glTF stores it -> Godot's +Y up)."""
    e1, e2 = V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]; u1, u2 = uv[T[:, 1]] - uv[T[:, 0]], uv[T[:, 2]] - uv[T[:, 0]]; r = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]; r = np.where(np.abs(r) < 1e-14, 1e-14, r)
    a = (e1 * u2[:, 1:2] - e2 * u1[:, 1:2]) / r[:, None]; b = (e2 * u1[:, 0:1] - e1 * u2[:, 0:1]) / r[:, None]; ar = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True)
    a = a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9) * ar; b = b / np.maximum(np.linalg.norm(b, axis=1, keepdims=True), 1e-9) * ar
    A = np.zeros_like(N); B = np.zeros_like(N)
    for q in range(3): np.add.at(A, T[:, q], a); np.add.at(B, T[:, q], b)
    A = A - N * (A * N).sum(1, keepdims=True); l = np.linalg.norm(A, axis=1, keepdims=True); alt = np.cross(N, [[0.3, 0.5, 0.81]]); A = np.where(l > 1e-9, A / np.maximum(l, 1e-9), alt / np.linalg.norm(alt, axis=1, keepdims=True))
    return np.c_[A, np.where((np.cross(N, A) * -B).sum(1) < 0, -1.0, 1.0)]   # -B: +green is up the picture, uv.v runs down it


def read_glb(path):
    """The body of a piece write_glb() wrote: vertices back in the record's metres (Z up), triangles, uv."""
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); B = b[28 + n:]; q = J['meshes'][0]['primitives'][0]
    def get(i): x = J['accessors'][i]; v = J['bufferViews'][x['bufferView']]; w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[x['type']]; return np.frombuffer(B, {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[x['componentType']], x['count'] * w, v.get('byteOffset', 0)).reshape(-1, w)
    P = get(q['attributes']['POSITION']); return np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).astype(np.float32), get(q['indices']).reshape(-1, 3).astype(np.int64), get(q['attributes']['TEXCOORD_0']).astype(np.float64)


def write_glb(path, meshes):
    J = {'asset': {'version': '2.0', 'generator': 'reef_rock/finish_head.py'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(meshes)))}], 'nodes': [], 'meshes': [], 'accessors': [], 'bufferViews': [], 'buffers': []}; B = bytearray()
    def add(a, target, typ, ct, mm=False):
        while len(B) % 4: B.append(0)
        J['bufferViews'].append({'buffer': 0, 'byteOffset': len(B), 'byteLength': a.nbytes, 'target': target}); B.extend(a.tobytes()); x = {'bufferView': len(J['bufferViews']) - 1, 'componentType': ct, 'count': len(a), 'type': typ}
        if mm: x['min'] = a.min(0).tolist(); x['max'] = a.max(0).tolist()
        J['accessors'].append(x); return len(J['accessors']) - 1
    for i, m in enumerate(meshes):
        at = {k: add(np.ascontiguousarray(m[k], np.float32), 34962, {2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[m[k].shape[1]], 5126, k == 'POSITION') for k in ('POSITION', 'NORMAL', 'TANGENT', 'TEXCOORD_0', 'COLOR_0') if k in m}
        f = np.ascontiguousarray(m['F'].reshape(-1), np.uint32 if len(m['POSITION']) > 65535 else np.uint16)
        J['meshes'].append({'name': m['name'], 'primitives': [{'attributes': at, 'indices': add(f, 34963, 'SCALAR', 5125 if f.dtype == np.uint32 else 5123), 'mode': 4}]}); J['nodes'].append({'name': m['name'], 'mesh': i})
    while len(B) % 4: B.append(0)
    J['buffers'].append({'byteLength': len(B)}); j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + bytes(B))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('grown', 'rec', 'name', 'out')]; ap.add_argument('--tris', type=int, default=30000); ap.add_argument('--res', type=int, default=2048); ap.add_argument('--no-col', action='store_true'); ap.add_argument('--on', help='a finished .glb of this name: only its colour map is made again')
    a = ap.parse_args(); finish(np.load(a.grown), json.load(open(a.rec)), a.name, a.out, a.tris, a.res, not a.no_col, on=a.on)

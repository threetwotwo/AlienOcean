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
import skin as K
import cover, old_reef
from skin import lin, ss, margins

PALETTE = {  # sRGB bytes, as seen (the game lays nothing on them). Warm rose-cream stone in the sun, mauve walls, plum shade: a middle tone between the pale sand and the corals, which stay the bright ones.
    'sun': (180, 161, 149), 'wall': (157, 135, 147), 'deep': (122, 106, 134), 'film': (192, 181, 160), 'young': (184, 170, 160), 'bite': (206, 198, 188),
    # what grows flat on it, and the pale growing edge of a crust
    'crust': (180, 132, 142), 'crust2': (146, 129, 162), 'turf': (140, 140, 112), 'edge': (208, 190, 182), 'sponge': (190, 116, 78), 'spat': (206, 160, 128), 'pit': (92, 78, 98)}
LIVING = '4'   # a living stone's maps (cover.py) lie beside its bare ones; the game takes them where they are
SKIN = '3'   # the maps' names, T_<piece>_{BC,N,ORM}3.png: a new skin for all is a new number here and in world_dress/dress_cell.gd SKIN, so no store file is overwritten and no rock changes its name


def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)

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
        if m2.is_watertight and (len(m2.faces) <= 1.02 * tris or k % 3 == 2): break   # a gentle thinning may stop short of the number asked for: then a firmer one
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


def fill(px, cov):
    """Pull-push: every texel outside the charts takes its nearest covered neighbours' mean, so mips never mix in a foreign colour."""
    L = [(px * cov[..., None], cov.astype(np.float32))]
    while L[-1][0].shape[0] > 1:
        c, w = L[-1]; s = (c.shape[0] + 1) // 2; q = 2 * s - c.shape[0]; c = np.pad(c, ((0, q), (0, q), (0, 0))); w = np.pad(w, ((0, q), (0, q))); L.append((c.reshape(s, 2, s, 2, -1).sum((1, 3)), w.reshape(s, 2, s, 2).sum((1, 3))))
    f = L[-1][0] / np.maximum(L[-1][1], 1e-6)[..., None]
    for c, w in reversed(L[:-1]): f = np.where(w[..., None] > 0, c / np.maximum(w, 1e-6)[..., None], np.repeat(np.repeat(f, 2, 0), 2, 1)[:c.shape[0], :c.shape[1]])
    return f


def dry(a, P, up, sky, sea, seed):
    """What stands out of the sea (record key `sea`, the still surface in the piece's own metres): a dark band of film where the swell wets it, pale limestone
    over that, grey runs where the rain comes down, green on the flats the spray no longer reaches. Neutral stone: under water the
    rose of the coat is taken back by the water, in the air it would read as skin."""
    z = P[:, 2] - sea + 0.05 * margins(P * 0.6, seed + 91); t = ss(z, 0.20, 0.45); band = ss(z, -0.12, 0.02) * (1 - ss(z, 0.22, 0.45)); mix = lambda x, y, k: x * (1 - k[:, None]) + y * k[:, None]
    b = mix(np.tile(lin((149, 154, 152)), (len(a), 1)), lin((211, 216, 212))[None], ss(sky, 0.25, 0.7)); b = b * (1 - 0.22 * ss(margins(P * np.array([1.3, 1.3, 0.12]), seed + 92), 0.0, 0.5))[:, None]
    b = mix(b, lin((83, 116, 62))[None], 0.9 * ss(up + 0.12 * margins(P * 0.8, seed + 93), 0.66, 0.84) * ss(z, 0.65, 0.95) * ss(margins(P * 0.3, seed + 94), -0.35, 0.05))
    return mix(mix(a, b, t), lin((70, 77, 66))[None], 0.7 * band)


def finish(g, rec, name, out, tris, res, col=True, pal=None, log=print, on=None):
    t0 = time.time()
    if 'foot' in rec: g = cover.footed(g, rec['seed'], *rec['foot'])   # no belly over a straight cut
    h = float(g['h']); s = np.asarray(g['d']) > 0; box = tuple(slice(max(i[0] - w, 0), i[-1] + w + 1) for w, i in ((math.ceil(0.4 / h), np.flatnonzero(s.any(ax))) for ax in ((1, 2), (0, 2), (0, 1))))   # the arch fills a third of its grid
    lo = np.asarray(g['lo']) + [b.start * h for b in box]; g = {k: np.asarray(v)[box] if np.shape(v) == s.shape else v for k, v in g.items()}; del s
    d = g['d'].astype(np.float32); young = g['young'].astype(np.float32); seed = rec['seed']; rng = np.random.default_rng(seed + 900)
    if 'rim' in rec: d = cover.rolled(d, lo, h, seed, rec['rim'])
    turned = bool(rec.get('any')); bare_ = turned or bool(rec.get('rc'))   # any: a rock that may lie on any side (tools/rock_cast), nothing in it is an up, so light is only how open a place is. rc (any too): what depends on the place is left to the shader: the map RC holds no
    # colour, only how high on the living body a point lies, its tone and the share of the quiet kind, and ORM's blue is how much of the light from above comes there
    if 'corals' in rec and rec.get('swell', 1) > 0: d = cover.mounds(d, lo, h, seed, rec.get('swell', max(0.22, 4 * h)), turned)   # the living cover has a body: the stone's outline is cushions too
    own_tone = None
    if 'old' in rec: d, own_tone = old_reef.grow(d, lo, h, np.array(rec['corals'], float), seed, sand=rec.get('ground', 0.0), log=log, **rec['old'])   # its frame: old corals, steps and hollows
    pal = {**PALETTE, **(pal or {}), **{k: tuple(v) for k, v in rec.get('palette', {}).items()}}
    if on is None: m, info = mesh_of(d, lo, h, tris); log('mesh %.1f s %s' % (time.time() - t0, info))
    # charts
    bs = G.blur(d, 1); gn = lambda P: np.stack(_grad(bs, ((P - lo) / h).astype(np.float32)), 1)
    if on is None:
        import xatlas
        V0 = np.asarray(m.vertices, np.float32); F = np.asarray(m.faces, np.uint32)
        under = V0[F.astype(np.int64)][:, :, 2].max(1) < rec['ground'] - 0.12 if rec.get('bury') else np.zeros(len(F), bool)   # record key `bury`: what never leaves the sand gets a scrap of the maps, and what is seen gets the rest (a ledge is half buried)
        best = None
        for cost, bend, cut in ((4.0, 1.5, 0), (2.0, 4.0, 125), (2.0, 4.0, 250), (1.0, 3.0, 125)):   # a chart that had to stretch far leaves a blurred patch on the stone: then the skin is cut into smaller ones (none larger than its share of the whole)
            at = xatlas.Atlas(); at.add_mesh(V0, F[~under]); under.any() and at.add_mesh(V0 * 0.12, F[under]); co = xatlas.ChartOptions(); co.max_cost = cost; co.normal_deviation_weight = bend; co.max_chart_area = float(m.area) / cut if cut else 0.0; po = xatlas.PackOptions(); po.resolution = res; po.padding = 6; po.bilinear = True
            at.generate(co, po); vm, T, uv = at[0]; V = V0[vm]; T = T.astype(np.int64); uv = uv.astype(np.float64); seen = len(T)
            if under.any(): v2, t2, u2 = at[1]; T = np.r_[T, t2.astype(np.int64) + len(V)]; V = np.r_[V, V0[v2]]; uv = np.r_[uv, u2.astype(np.float64)]
            a, b = uv[T[:, 1]] - uv[T[:, 0]], uv[T[:, 2]] - uv[T[:, 0]]; A3 = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1); A2 = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) * (at.width * at.height)
            A2, A3 = A2[:seen], A3[:seen]; thin = A3[A2 < A3 / 3 * A2.sum() / A3.sum()].sum() / A3.sum(); log('charts %.1f s: %d charts, %.0f %% used, atlas %dx%d, %.2f %% of the skin stretched' % (time.time() - t0, at.chart_count, 100 * at.utilization, at.width, at.height, 100 * thin))
            if best is None or thin < best[0]: best = (thin, V, T, uv, at, seen)
            if thin < 0.0010: break
        _, V, T, uv, at, seen = best
        if at.atlas_count > 1: raise SystemExit('more than one atlas page')
        uv = uv * np.array([at.width, at.height]) / (max(at.width, at.height))   # square page
    else: V, T, uv = read_glb(on); seen = len(T)   # a new skin on the finished piece: same mesh, same charts, only the maps are made again
    N = gn(V); N[(N * N).sum(1) < 0.25] = (0, 0, -1)      # its flat base, buried
    tan = tangents(V, N, uv, T); tri, bc = raster(uv, T, res); cov = tri >= 0; area = np.linalg.norm(np.cross(V[T[:seen, 1]] - V[T[:seen, 0]], V[T[:seen, 2]] - V[T[:seen, 0]]), axis=1).sum() / 2; px = math.sqrt(area / (cov & (tri < seen)).sum()); log('texels %.1f s: %.1f mm each' % (time.time() - t0, 1000 * px))
    # light and form on the grown surface, once
    Ps, Ns, cv, sh = surface(d, lo, h); I = np.clip(np.round((Ps - lo) / h).astype(int), 0, np.array(d.shape) - 1); D = G.dirs(96)
    LT = G.light(d, h, ((Ps - lo) / h).astype(np.float32), Ns.astype(np.float32), D, 0.5, -1e9); sky = spread(d.shape, I, LT[:, 1]); ao = spread(d.shape, I, LT[:, 0]); cvf = spread(d.shape, I, cv.astype(np.float32))
    if turned: sky = ao; LT[:, 1] = LT[:, 0]
    log('light %.1f s' % (time.time() - t0))
    # who settles: crusts, turf, sponge, young corals (skin.py); borers in the shade. Record keys `broad` and `cover`: a hill seen from far wears wide, few territories
    wide_ = (float(rec.get('broad', 1.0)), float(rec.get('cover', 1.0)))
    above = Ps[:, 2] > rec.get('ground', -0.05); up = np.full(len(Ps), 0.6) if turned else Ns[:, 2]; skin_m2 = above.sum() * h * h; shy = np.clip(0.30 - LT[:, 1], 0, 0.3) * above; pl, bar = K.settle(Ps, np.c_[Ns[:, :2], up] if turned else Ns, LT[:, 1], young[I[:, 0], I[:, 1], I[:, 2]], h, seed, px, above, *wide_); lob = K.bins(pl, Ps.min(0), Ps.max(0))
    j = rng.permutation(len(Ps))[:120000]; Pj, Nj, cj, uj, Lj, aj, sj = Ps[j], Ns[j], cv[j], up[j], LT[j, 1], above[j], shy[j]      # a big rock has half a million cells of skin: where these few marks fall needs no more than this
    B = [[*(Pj[i] + Nj[i] * 0.1 * r), r] for f in families(Pj, sj * (uj < 0.4), rng, int(min(skin_m2, 60) * 0.6), [5, 11], 0.06, 0.60) for i in f for r in [rng.uniform(0.003, 0.0065)]] if px < 0.004 else []; B = np.array(B or np.zeros((0, 4)))
    # a parrotfish grazes a sunlit rim in passes: a few short scrapes side by side, all running about the same way
    bites = []
    for f in families(Pj, np.clip(cj - 2.5, 0, 6) * aj * (uj > 0.25) * (Lj > 0.5), rng, int(min(skin_m2, 60) * rec.get('grazed_m2', 1.1)), [5, 11], 0.10, 0.35) if px < 0.005 else []:
        t = np.cross(Nj[f[0]], rng.normal(size=3)); t /= np.linalg.norm(t)
        for i in f: a = t + 0.25 * rng.normal(size=3); a -= Nj[i] * (a @ Nj[i]); a /= np.linalg.norm(a); L = rng.uniform(0.010, 0.020); bites.append([*Pj[i], *a, L, L * rng.uniform(0.30, 0.45)])
    bites = np.array(bites or np.zeros((0, 8)))
    por = spread(d.shape, I, (np.clip(0.75 - LT[:, 1] + 0.05 * np.clip(cv - 2, 0, 5) * (up < 0.3), 0, 0.6) * (up < 0.75)).astype(np.float32)); wide = G.blur(G.blur(d, max(1, int(round(0.11 / h)))), max(1, int(round(0.06 / h)))); bw = float(wide[I[:, 0], I[:, 1], I[:, 2]].std()) + 1e-9; crk = g['crack'].astype(np.float32) if 'crack' in g else np.zeros(d.shape, np.float32)
    ov = np.random.default_rng(seed + 5).uniform(-0.05, 0.05, 512); own = spread(d.shape, I, ov[g['owner'].astype(int)[I[:, 0], I[:, 1], I[:, 2]] % 512].astype(np.float32)); log('settlers %.1f s: %s, %d borer holes, %d bites' % (time.time() - t0, ', '.join('%d %s' % ((pl[:, 4] == k).sum(), n) for k, n in ((1, 'rose'), (2, 'violet'), (4, 'sponge'), (5, 'young'))), len(B), len(bites)))
    at_ = lambda q, P, S, up: K.coat(P, seed, up, G.sample(sky, q), np.clip(G.sample(young, q), 0, 1), G.sample(cvf, q), G.sample(own, q), S, margins(P, seed + 50), pal, rec.get('film', 0.7), 0.11 * G.sample(wide, q) / bw, np.clip(G.sample(crk, q), 0, 1))
    skin = lambda P, n, q, turf, only_h, bores=B, bs=bites: K.relief(P, n, G.sample(por, q), turf, pl, *lob, bores, bs, seed, px, only_h)
    turf_ = lambda q, P, up: K.grounds(P, seed, up, G.sample(sky, q), bar, *wide_)[0][:, 2].astype(np.float32) - 0.3 * np.clip(G.sample(young, q), 0, 1)
    liv = cover.Field(cover.one(np.array(rec['corals'], float), rec.get('one')), Ps.min(0), Ps.max(0), seed, reach=rec.get('reach', 1.0), quiet=rec.get('quiet')) if 'corals' in rec else None   # a living stone (cover.py): the corals that stand on it, and between them no bare rock
    size = rec['old'].get('size', 1.0) if 'old' in rec else 1.0; form_ = [np.clip(-G.blur(d, max(1, int(round(r * size / h)))) / (r * size), -0.6, 0.6) for r in (0.07, 0.16)] if 'old' in rec else None   # how far a place stands out of its surroundings, a hand and a foot wide
    maps = {k: np.zeros((cov.sum(), 3), np.float32) for k in ('N', 'ORM', 'BC')}; t_, b_ = tri[cov], bc[cov]; e = max(0.0020, 0.5 * px)
    for c0 in range(0, len(t_), 1500000):   # a page of 4096 at once would need 6 GB
        c = slice(c0, c0 + 1500000); t, b = t_[c], b_[c]; w3 = np.c_[b, 1 - b.sum(1)][:, :, None]; lerp = lambda A: (A[T[t]] * w3).sum(1)
        P = lerp(V); Nm = lerp(N); Nm /= np.maximum(np.linalg.norm(Nm, axis=1, keepdims=True), 1e-6); Tm = lerp(tan[:, :3]); Tm /= np.maximum(np.linalg.norm(Tm, axis=1, keepdims=True), 1e-6); Bm = np.cross(Nm, Tm) * tan[T[t, 0], 3][:, None]
        Q, Nh = project(d, h, ((P - lo) / h).astype(np.float32), Nm.astype(np.float32), 0.05); bad = ~(np.linalg.norm(Nh, axis=1) > 0.5) | ~np.isfinite(Q).all(1); Nh[bad] = Nm[bad]; Q[bad] = ((P - lo) / h)[bad]
        Pw = Q * h + lo; U = np.cross(Nh, np.where(np.abs(Nh[:, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]])); U /= np.linalg.norm(U, axis=1, keepdims=True); Vv = np.cross(Nh, U); Nh = Nh.astype(np.float64)
        up_ = np.full(len(Pw), 0.6) if turned else Nh[:, 2]
        tf = turf_(Q, Pw, up_); S = skin(Pw, Nh, Q, tf, False)
        if liv: L = lambda P, only_h: cover.lie(P, sk, liv.W, liv.lo, liv.h, seed, px, only_h, rec.get('felt', 0.80 if form_ else 0.38), rec.get('spots', 1.0)); W_ = lambda P, only_h: old_reef.grain(P, size, seed, px, only_h) if form_ else np.zeros((len(P), 3), np.float32); sk = G.sample(sky, Q); S2 = L(Pw, False); Gr = W_(Pw, False); S[:, 6] *= 0.3; H1, H2 = (0.35 * (skin(Pw + q * e, Nh, Q, tf, True)[:, 0] - S[:, 0]) + L(Pw + q * e, True)[:, 0] - S2[:, 0] + W_(Pw + q * e, True)[:, 0] - Gr[:, 0] for q in (U, Vv))
        else: H1, H2 = (skin(Pw + q * e, Nh, Q, tf, True)[:, 0] - S[:, 0] for q in (U, Vv))
        Nd = Nh - U * (H1 / e)[:, None] - Vv * (H2 / e)[:, None]; Nd /= np.linalg.norm(Nd, axis=1, keepdims=True)
        tn = np.stack([(Nd * Tm).sum(1), (Nd * Bm).sum(1), (Nd * Nm).sum(1)], 1); tn[:, 2] = np.maximum(tn[:, 2], 0.08); maps['N'][c] = tn / np.linalg.norm(tn, axis=1, keepdims=True)
        worn = (lambda x: cover.shaped(x, G.sample(form_[0], Q), G.sample(form_[1], Q), G.sample(own_tone, Q), Gr, Pw, seed)) if form_ else (lambda x: x)
        if liv: S0 = S2; S2 = worn(S2)
        rgb, sun, deep, fl = at_(Q, Pw, S, up_)
        if 'sea' in rec: rgb = dry(rgb, Pw, Nh[:, 2], G.sample(sky, Q), rec['sea'], seed)
        shut = 0.5 * S[:, 6]
        for q in rec.get('coats', []) if liv else []: maps.setdefault('BC_' + q, np.zeros((cov.sum(), 3), np.float32))[c] = cover.paint(rgb, worn(cover.coat(S0, Pw, q, seed)), Nh[:, 2], sk, 1.0)   # the ruling colour of another place this stone stands in
        if liv: rgb = cover.paint(rgb, S2, Nh[:, 2], sk, cover.feet(Pw, liv.C), rec.get('shades', {})); shut = 1 - (1 - 0.5 * (1 - S2[:, 1]) * S2[:, 3]) * (1 - shut)
        if bare_: q = cover._guest(Pw, seed + 7, 1.6); rgb = np.stack([S2[:, 1], np.clip(0.5 + 0.5 * S2[:, 2], 0, 1), np.maximum(q, S2[:, 5 + cover.QUIET[0]] + S2[:, 5 + cover.QUIET[1]])], 1)
        maps['BC'][c] = rgb; maps['ORM'][c] = np.stack([G.sample(ao, Q) * (1 - shut), 0.86 + 0.06 * sun - 0.10 * deep, sk if bare_ else S[:, 6]], 1)
    log('skin %.1f s' % (time.time() - t0))
    def page(x): p = np.zeros((res, res, x.shape[1]), np.float32); p[cov] = x; return fill(p, cov)
    os.makedirs(out, exist_ok=True); small = rec.get('store_res', res); save = lambda tag, p: (lambda q: q if small == res else q.resize((small, small), Image.BOX))(Image.fromarray((np.clip(p, 0, 1) * 255 + 0.5).astype(np.uint8))).save(os.path.join(out, 'T_%s_%s%s%s.png' % (name, tag[:2] if tag[:3] == 'BC_' else tag, LIVING if liv else SKIN, tag[2:] if tag[:3] == 'BC_' else '')), compress_level=3)
    p = page(maps.pop('N')); p /= np.maximum(np.linalg.norm(p, axis=2, keepdims=True), 1e-6); save('N', p * 0.5 + 0.5); save('ORM', page(maps.pop('ORM'))); save('RC' if bare_ else 'BC', page(maps.pop('BC')) if bare_ else srgb(page(maps.pop('BC'))))
    for k in [k for k in maps if k[:3] == 'BC_']: save(k, srgb(page(maps.pop(k))))
    if on is not None: return log('new skin %.1f s' % (time.time() - t0))
    # vertex paint: the same coat, for anything that draws the piece without its maps
    qv = ((V - lo) / h).astype(np.float32); V8 = V.astype(np.float64); vc = at_(qv, V8, skin(V8, N.astype(np.float64), qv, turf_(qv, V8, N[:, 2]), False, B[:0], bites[:0]), N[:, 2])[0]
    if 'sea' in rec: vc = dry(vc, V8, N[:, 2], G.sample(sky, qv), rec['sea'], seed)
    solid = []
    if col:   # static rock: one closed skin of the same field, exact to about a centimetre, so a coral's foot and a hand meet what is drawn (hulls stood up to 6 cm proud)
        import fast_simplification
        cvv, cf = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), max(0.0, 1 - rec.get('solid_tris', max(3000, tris // 10)) / len(m.faces))); solid = [(cvv, cf)]
    yup = lambda x: np.stack([x[:, 0], x[:, 2], -x[:, 1]], 1).astype(np.float32)
    write_glb(os.path.join(out, name + '.glb'), [dict(name=name, POSITION=yup(V), NORMAL=yup(N), TANGENT=np.c_[yup(tan[:, :3]), tan[:, 3]].astype(np.float32), TEXCOORD_0=uv.astype(np.float32), COLOR_0=np.c_[vc, np.ones(len(vc))].astype(np.float32), F=T)]
              + [dict(name=name + '_TRI', POSITION=yup(np.asarray(v)), F=np.asarray(f)) for v, f in solid])
    info.update(name=name, texel_mm=round(1000 * px, 1), res=res, area=round(float(m.area), 1), settlers=len(pl), solid_tris=sum(len(f) for v, f in solid), bounds=m.bounds.round(2).tolist(), s=round(time.time() - t0, 1)); json.dump(info, open(os.path.join(out, name + '.json'), 'w'), indent=1)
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
        at = {k: add(np.ascontiguousarray(m[k], np.float32), 34962, {2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[m[k].shape[1]], 5126, k == 'POSITION') for k in ('POSITION', 'NORMAL', 'TANGENT', 'TEXCOORD_0', 'TEXCOORD_1', 'COLOR_0') if k in m}
        f = np.ascontiguousarray(m['F'].reshape(-1), np.uint32 if len(m['POSITION']) > 65535 else np.uint16)
        J['meshes'].append({'name': m['name'], 'primitives': [{'attributes': at, 'indices': add(f, 34963, 'SCALAR', 5125 if f.dtype == np.uint32 else 5123), 'mode': 4}]}); J['nodes'].append({'name': m['name'], 'mesh': i})
    while len(B) % 4: B.append(0)
    J['buffers'].append({'byteLength': len(B)}); j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(B), 0x004E4942) + bytes(B))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('grown', 'rec', 'name', 'out')]; ap.add_argument('--tris', type=int, default=30000); ap.add_argument('--res', type=int, default=2048); ap.add_argument('--no-col', action='store_true'); ap.add_argument('--on', help='a finished .glb of this name: only its colour map is made again')
    a = ap.parse_args(); finish(np.load(a.grown), json.load(open(a.rec)), a.name, a.out, a.tris, a.res, not a.no_col, on=a.on)

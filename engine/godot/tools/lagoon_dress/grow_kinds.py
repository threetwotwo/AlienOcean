"""grow_kinds.py 0.5.0 (thread "Make the grass react to her", 29 Dec 2026): grows small beds of the other kinds of seagrass, as the table of leaves GrassField.plant() reads (the columns of
grow_meadow.py: x y z, foot lean, own side, along, cross, droop, length, width, age, canopy, tone, phase, slope of the bed's top).
  paddle  Halophila ovalis: a thin runner puts up a small rosette of oval leaves on stalks every few centimetres; a low carpet that thins out over the sand
  noodle  Syringodium isoetifolium: tufts of 3 to 6 thin round strands that cross; close and soft, going over with the water
Sizes stand a little over life so they read from where she swims (paddle x 3, noodle x 1.4).
Usage: python tools/lagoon_dress/grow_kinds.py out.json kind:x:z:radius[:seed] ...
       python tools/lagoon_dress/grow_kinds.py --edge world_dress/seagrass_meadow.json world_dress/lagoon_v8.json world_dress/seagrass_kinds.json"""
import json, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from grow_meadow import LANES
KIND = {"paddle": dict(gap=0.070, L=(0.13, 0.23), slim=0.29, top=0.13), "noodle": dict(gap=0.062, L=(0.24, 0.58), slim=0.0, top=0.30)}

STRETCH = np.array([1.15, 0.87])


def smooth(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)


class Slow:      # slow fields over a piece of ground, each from its own noise
    def __init__(s, lo, hi, rng): s.lo = np.asarray(lo, float) - 0.6; s.n = np.ceil((np.asarray(hi) + 0.6 - s.lo) / 0.05).astype(int); s.rng = rng
    def read(s, f): return lambda p: map_coordinates(f, ((p - s.lo) / 0.05 - 0.5).T, order=1, mode='nearest')
    def field(s, m): f = gaussian_filter(s.rng.standard_normal(s.n), m / 0.05); return s.read(f / f.std())


def round_bed(kind, R, seed):
    rng = np.random.default_rng(seed); F = Slow((-R - 0.5,) * 2, (R + 0.5,) * 2, rng); big, front = F.field(0.9), F.field(0.35)
    return bed(kind, F, lambda p: R * (0.92 + 0.30 * np.clip(big(p), -1.3, 1.3) + 0.10 * front(p)) - np.hypot(*(p * STRETCH).T), rng)


PIECE = 4500    # leaves: a patch is laid in pieces of at most about so many, so that only the one she is in takes a place among the bent leaves (GrassField._touch_kinds). Few and full: each is
                # drawn in 7 versions (distances, shade, mirror), and squares of 2.5 m, 35 for two patches, handed the Mac 71 KB in one picture, where 64 fit (tools/perf_runner/handover_count)
def pieces(P, n, rng):      # n groups of places lying together
    c = P[rng.choice(len(P), n, replace=False)]
    for _ in range(40): q = cKDTree(c).query(P)[1]; c = np.array([P[q == k].mean(0) if (q == k).any() else c[k] for k in range(n)])
    return q, c
CLEAR = 0.5     # m: a patch keeps this far from rock and corals, where its ground is known
def off_rock(path, x, z):
    """How far a place of the patch is from the nearest rock or coral, less CLEAR (m); from a file of patch_ground.gd"""
    m = json.load(open(path)); n = m['n']; sand = [v for k, v in m['who'].items() if k.startswith('Sand')]; g = np.array(m['g'])[:, 0].reshape(n, n); d = distance_transform_edt(np.isin(g, sand)) * 0.1; lo = np.array([m['c'][1], m['c'][0]]) - (n - 1) * 0.05
    return lambda p: map_coordinates(d, ((p[:, ::-1] + [z, x] - lo) / 0.1).T, order=1, mode='constant', cval=0.0) - CLEAR


def patch(name, x, y, z, rn, rp, seed, ground=None):
    """One meadow of its own on open sand: noodle in the middle (about rn m), paddle round it, running out at about rp; longer across than along the way she comes by. Bays and tongues, no round plate."""
    rng = np.random.default_rng(seed); F = Slow((-rp * 1.7,) * 2, (rp * 1.7,) * 2, rng); big, tongue, front, lobe, tuft = F.field(1.5), F.field(0.55), F.field(0.22), F.field(1.1), F.field(0.38); r = lambda p: np.hypot(*(p * STRETCH).T)
    body = lambda p: rn * (1.0 + 0.36 * np.clip(big(p), -1.6, 1.4) + 0.20 * np.clip(tongue(p), -1.8, 1.8) + 0.05 * front(p)) - r(p)
    core = lambda p: np.maximum(body(p), np.minimum(0.34 * (tuft(p) - 1.15 + 0.35 * body(p)), 0.3)); o = []      # and loose tufts ahead of it, fewer the farther out
    rim = lambda p: np.minimum(0.55 * (body(p) + (rp - rn) * (0.75 + 0.75 * np.clip(lobe(p), -1.1, 1.3)) + 0.30 * tongue(p)), 0.25 - core(p))      # thins out slowly over the sand (0.55); paddle also stands a little way in among the noodle's feet
    tall = lambda p: 0.42 + 0.58 * smooth(body(p) / 1.5)      # the oldest, longest stand in the middle; the front is young and low, so the patch rises from the sand and has no wall
    if rn == 0: rim = lambda p: 0.55 * (rp * (1.0 + 0.30 * np.clip(big(p), -1.6, 1.2)) + 0.45 * tongue(p) - r(p)) - 0.55 * np.maximum(tuft(p) - 0.5, 0)      # paddle alone: a thin carpet with holes in it
    if ground: far = off_rock(ground, x, z); near_, core_ = rim, core; rim = lambda p: np.minimum(near_(p), far(p)); core = lambda p: np.minimum(core_(p), far(p))
    for kind, inside in (("noodle", core), ("paddle", rim))[rn == 0:]:
        L = np.array(bed(kind, F, inside, rng, tall if kind == "noodle" else None)); q, c = pieces(L[:, [0, 2]], -(-len(L) // PIECE), np.random.default_rng(1)); print(name, kind, len(L), 'leaves', np.bincount(q))
        for k, (cx, cz) in enumerate(c):
            M = L[q == k].copy(); M[:, 0] -= cx; M[:, 2] -= cz
            o.append({"kind": kind, "name": "%s_%s_%d" % (name, kind, k), "at": [round(x + cx, 3), y, round(z + cz, 3)], "leaves": [[round(float(v), {11: 4, 15: 5}.get(i, 3)) for i, v in enumerate(a)] for a in M]})
    return o


def edge(kind, F, d, lane, seed):
    """Round a meadow of long grass, as sea grasses follow one another out over the sand: noodle in places along its front, paddle beyond, running out. d = how far out of the meadow (m)."""
    rng = np.random.default_rng(seed); G = Slow(F.lo + 0.6, F.lo + F.n * 0.05 - 0.6, rng); big, front = G.field(0.8), G.field(0.3)
    if kind == "noodle": return bed(kind, G, lambda p: np.minimum(0.02 + 0.50 * np.clip(big(p), -1.5, 1.2) + 0.06 * front(p) - np.abs(d(p) - 0.30), lane(p) - 0.15), rng)
    return bed(kind, G, lambda p: np.minimum(np.minimum(0.50 + 0.62 * np.clip(big(p), -1.2, 1.6) + 0.12 * front(p) - d(p), 3.0 * (d(p) + 0.12)), lane(p)), rng)


def bed(kind, F, inside, rng, tall=None):
    """inside(p) = how far inside the bed p lies (m), below 0 outside"""
    k = KIND[kind]; mound, hue, turn = F.field(0.40), F.field(0.6), F.field(0.7); lo, hi = F.lo + 0.1, F.lo + F.n * 0.05 - 0.1
    m = int(9 * np.prod(hi - lo) / k["gap"] ** 2); p = rng.uniform(lo, hi, (m, 2)); rim = inside(p); ok = rim > -0.05; p, rim = p[ok], rim[ok]; m = len(p)
    keep = rng.random(m) < smooth(rim / (0.55 if kind == "paddle" else 0.25)) * 0.999 ; p, rim = p[keep], rim[keep]
    near = k["gap"] * (1 + (0.9 if kind == "paddle" else 0.5) * (1 - smooth(rim / 0.6))); tree = cKDTree(p); gone = np.zeros(len(p), bool); mine = []
    for i in range(len(p)):      # no two shoots nearer than the kind's own gap
        if gone[i]: continue
        mine.append(i); gone[tree.query_ball_point(p[i], near[i])] = True
    p, rim = p[mine], rim[mine]; M, H, T = np.clip(mound(p), -1.6, 1.6), hue(p), turn(p); full = 0.55 + 0.45 * smooth(rim / 0.5) if tall is None else tall(p); e = 0.05; ux, uz = np.array([e, 0]), np.array([0, e])
    amp = k["top"] * 0.16; gx, gz = amp * (mound(p + ux) - mound(p - ux)) / (2 * e), amp * (mound(p + uz) - mound(p - uz)) / (2 * e); out = []
    for i, (x, z) in enumerate(p):
        s = full[i] * (1 + (0.12 if kind == "paddle" else 0.26) * M[i]); th = rng.random() * 2 * np.pi; fan = np.array([np.cos(th), np.sin(th)]); tone = float(np.clip(0.4 * M[i] + 0.6 * H[i] + rng.normal(0, 0.25), -2, 2)); canopy = k["top"] * s * 1.1
        n = int(rng.integers(2, 5)) if kind == "paddle" else int(rng.integers(3, 7))      # a small rosette; a tuft
        for q in range(n):
            L = (k["L"][0] + (k["L"][1] - k["L"][0]) * rng.beta(2.2, 1.6)) * s; a = th + 2 * np.pi * q / n + rng.normal(0, 0.35); f = np.array([np.cos(a), np.sin(a)]); old = float(rng.random() ** 2)
            if kind == "paddle": foot, side, along, over, W = f * 0.30 + rng.normal(0, 0.06, 2), f * 1.0 + rng.normal(0, 0.15, 2), 0.5, rng.uniform(0.95, 1.35), L * k["slim"] * rng.uniform(0.9, 1.1)
            else: foot, side, along, over, W = f * 0.20 + rng.normal(0, 0.10, 2), f * 0.55 + rng.normal(0, 0.25, 2), 0.9, max(rng.uniform(0.62, 1.4) + 0.12 * M[i], 0.62), 0.0078 * rng.uniform(0.85, 1.15)
            o = np.array([x, z]) + f * (0.006 if kind == "paddle" else 0.012) + rng.normal(0, 0.004, 2)
            out.append([o[0], 0.0, o[1], *foot, *side, along, 0.3 * T[i] + rng.normal(0, 0.12), over, L, W, old, canopy, tone, rng.random() * 2 * np.pi, gx[i], gz[i]])
    return [[round(float(v), 4) for v in r] for r in out]


def meadows(table, layout, out, seed=29):      # both kinds round every meadow of the table, tile by tile in the tile's own frame: {"kinds": {kind: {tile: leaves}}}
    src = {n: np.array(v) for n, v in json.load(open(table))["tiles"].items() if len(v)}; A = {"paddle": {}, "noodle": {}}
    lay = {i["p"]: (np.array([i["at"][0], -i["at"][1]]), float(i.get("rot", 0.0))) for i in json.load(open(layout))["items"] if i["p"] in src}
    turned = lambda v, a: np.stack([v[..., 0] * np.cos(a) + v[..., 1] * np.sin(a), -v[..., 0] * np.sin(a) + v[..., 1] * np.cos(a)], -1)      # as Basis(UP, a)
    for bed_, names in {"layout": [n for n in src if n in lay], "old": [n for n in src if n not in lay and n.startswith("LG_seagrass_m2")]}.items():
        if not names: continue
        at = [lay.get(n, (np.zeros(2), 0.0)) for n in names]; W = [turned(src[n][:, [0, 2]], a) + o for n, (o, a) in zip(names, at)]; P = np.concatenate(W); own = np.repeat(np.arange(len(W)), [len(w) for w in W]); near = cKDTree(P)
        F = Slow(P.min(0) - 2.2, P.max(0) + 2.2, np.random.default_rng(seed)); h = np.zeros(F.n); ij = ((P - F.lo) / 0.05).astype(int); np.add.at(h, (ij[:, 0], ij[:, 1]), 1.0)
        foot = gaussian_filter(h, 0.12 / 0.05) / 0.05 ** 2 > 45.0; d = gaussian_filter((distance_transform_edt(~foot) - distance_transform_edt(foot)) * 0.05, 1.5); lane = np.full(F.n, 9.0)
        q = np.stack(np.meshgrid(*[np.arange(k) for k in F.n], indexing='ij'), -1) * 0.05 + F.lo + 0.025
        for *way, width in (LANES if bed_ == "layout" else []):
            for a, b in zip(way, way[1:]):
                a, b = np.array([a[0], -a[1]]), np.array([b[0], -b[1]]); t = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); lane = np.minimum(lane, np.hypot(*np.moveaxis(q - a - t[..., None] * (b - a), -1, 0)) - 0.5 * width)
        for kn, kind in enumerate(A):
            L = np.array(edge(kind, F, F.read(d), F.read(lane), seed + 7 * kn)); of = own[near.query(L[:, [0, 2]])[1]]; print(bed_, kind, len(L), 'leaves')
            for i, n in enumerate(names):
                M = L[of == i].copy(); o, a = at[i]
                if not len(M): continue
                M[:, 1] = np.median(src[n][:, 1]); M[:, [0, 2]] -= o
                for c in ([0, 2], [3, 4], [5, 6], [16, 17]): M[:, c] = turned(M[:, c], -a)
                A[kind][n] = [[round(float(v), {11: 4, 15: 5}.get(c, 3)) for c, v in enumerate(r)] for r in M]
    json.dump({"version": "0.3.0", "seed": seed, "kinds": A}, open(out, 'w'), separators=(',', ':'))


if __name__ == '__main__':
    if sys.argv[1] == '--edge': meadows(*sys.argv[2:5]); sys.exit()
    if sys.argv[1] == '--patch':      # out.json name:x:y:z:noodle radius:paddle radius[:seed[:ground.json of patch_ground.gd]] ...   (noodle radius 0 = paddle alone)      (game metres; y = about the sand's height)
        P = [q for a in sys.argv[3:] for a in [a.split(':')] for q in patch(a[0], *map(float, a[1:6]), int(a[6]) if len(a) > 6 else 7, a[7] if len(a) > 7 else None)]
        json.dump({"version": "0.5.0", "patches": P}, open(sys.argv[2], 'w'), separators=(',', ':')); sys.exit()
    P = []
    for i, a in enumerate(sys.argv[2:]):
        a = a.split(':'); L = round_bed(a[0], float(a[3]), int(a[4]) if len(a) > 4 else 7 + i); P.append({"kind": a[0], "name": "%s_%d" % (a[0], i), "at": [float(a[1]), float(a[2])], "leaves": L}); print(a[0], len(L), 'leaves')
    json.dump({"version": "0.1.0", "patches": P}, open(sys.argv[1], 'w'), separators=(',', ':'))

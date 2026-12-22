"""grow_meadow.py 0.5.0 (thread "Rebuild the seagrass", 22 Dec 2026): grows the lagoon's seagrass meadows as tape seagrass grows, as a
table of leaves for adapters/godot/grass_field.gd (style "ribbon") and look/ribbon_grass.gdshader.

Why: every earlier meadow was one leaf per point of an even field, so it read as combed wire: no sheaves, bare stalks at its edge, one
height. Tape seagrass (Enhalus acoroides) is built the other way round: a runner under the sand puts up a small sheaf of 3 to 5 flat ribbons
every hand's breadth, the oldest outside. What the eye reads (sheaves, soft shoulders at the edge, a high middle, leaves lying over each
other the way the water runs) comes from that.

  habitat   where a meadow may grow: the footprint the layout already has (the roots in world_dress/grass_blades.json, all tiles laid out as the
            layout lays them, so two tiles that overlap make one bed) and the sand round it. Its front wanders, so it has tongues and bays
            (none thinner than half a metre: that would be one row of leaves); the lanes (paths of open sand, LANES) stay bare
  swell     one slow field, about 2 m from swell to swell: height, spacing, droop and tone follow it together, so the top rolls. Three more turn the
            lean, shift the green, and say how far the leaves roll over: nearly standing in one place, laid over a metre on
  runners   start in its densest places, step forward, wander, branch at 50 to 70 degrees, turn away from crowded sand, stop at the rim
  sheaves   one per runner step; its size is its distance from the rim: young shoots two or three deep on open sand, then the bed closes,
            full height a metre on
  leaves    2 to 5 ribbons a sheaf, near together at the sand. One rule for every length: a leaf rises for half its length, then rolls over once
            with the current; a short leaf is a narrow, stiffer one and rolls less
  canopy    the bed as one body: how high the leaves stand round a sheaf (what a leaf has above it decides how dark it is) and which way that
            top slopes there (the side of a swell that faces the sun is the lit one)

Rules ported from life/colony_maker/meadow.js (13 Nov, tape_hero: runners, shoots in one plane, young rim, a slow height field).
Not carried over: its one-leaf-at-a-time collision test and its frozen flutter (the leaf's curve is now the shader's, and moves).
Usage (from engine/godot): python tools/lagoon_dress/grow_meadow.py world_dress/grass_blades.json world_dress/lagoon_v8.json world_dress/seagrass_meadow.json [seed]
(numpy + scipy; deterministic. The layout must be the one the level loads, lagoon_v8.json: the tiles lie elsewhere in the older one)
Out: {"tiles": {tile: [[x, y, z, sx, sz, rx, rz, along, cross, droop, length, width, age, canopy, tone, phase, gx, gz], ...]}} metres and radians,
tile frame, y up. s = the lean of the leaf's foot (a turn from upright toward s). The leaf bows over by `droop` toward its own side r plus
along * (the way the current runs) + cross * (across it), so the whole bed shares one sweep. g = how the top of the bed climbs there (m per m).
A tile whose ground is all lane is in the table with no leaves: GrassField then draws nothing there."""
import json, re, sys
import numpy as np
from scipy.ndimage import binary_opening, gaussian_filter, distance_transform_edt, label, map_coordinates

CELL = 0.05
RIBBON = {"len": 1.60, "width": 0.030, "slender": 21.0, "step": 0.11, "spacing": (0.092, 0.155), "size": 0.96}      # slender: a leaf shorter than width x slender is narrower in step
FRINGE, CORE = 0.42, 1.20      # m from the rim: where the young shoots end and the bed closes, where it has its full height
FOOT = 0.14      # look/ribbon_leaf.gdshaderinc foot_share: how much of its lean a leaf has at the sand; the rest comes as h3 (4 - 3h)
LANES = [((1.25, 0.23), (1.35, 5.5), (1.60, 11.0), 1.5)]      # open sand, layout metres (x, y ... width): the path to the arch's gate, which leads the eye through it (key frame lead, 22 Dec)


def smooth(x): x = np.clip(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x)


class Field:
    def __init__(s, pts, lanes, rng):
        lo = pts.min(0) - 1.6; n = np.ceil((pts.max(0) + 1.6 - lo) / CELL).astype(int); s.lo = lo; s.n = n
        s.h = np.clip(s.spread(pts, np.ones(len(pts)), 0.16) / 95.0, 0, 1)       # 95 roots a square metre = a closed bed
        def slow(sig): f = gaussian_filter(rng.standard_normal(n), sig / CELL); return f / f.std()
        s.mound, s.turn, s.hue = slow(0.55), slow(0.75), slow(0.75); w = np.clip(0.5 + 0.42 * slow(0.34), 0, 1)
        f = gaussian_filter(np.random.default_rng(int(n[0]) * 997 + int(n[1])).standard_normal(n), 0.50 / CELL); s.lie = f / f.std()      # how far the leaves roll over here: nearly standing in one place, laid over a metre on
        foot = s.h > 0.22; sd = (distance_transform_edt(foot) - distance_transform_edt(~foot)) * CELL
        q = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing='ij'), -1) * CELL + lo + 0.5 * CELL; lane = np.full(n, 9.0)
        for *way, width in lanes:
            for a, b in zip(way, way[1:]):
                a, b = np.array([a[0], -a[1]]), np.array([b[0], -b[1]]); t = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
                lane = np.minimum(lane, np.hypot(*np.moveaxis(q - a - t[..., None] * (b - a), -1, 0)) - 0.5 * width)
        s.inside = (sd > 1.05 * w - 1.00) & (s.mound > -2.0) & (lane > 0.35 * w - 0.10)       # the front comes and goes: bays and tongues, no straight side
        r = int(0.25 / CELL); disc = np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r + 0.3; s.inside = binary_opening(s.inside, disc)      # no tongue thinner than half a metre: it would be one row of leaves with sand behind it
        part, k = label(s.inside); s.inside &= (np.bincount(part.ravel()) * CELL ** 2 > 0.5)[part]      # a patch of less than half a square metre is a tick on the sand, not a meadow
        s.mound, s.turn, s.hue, s.lie = (np.clip(f, -1.6, 1.6) for f in (s.mound, s.turn, s.hue, s.lie))
        s.d = distance_transform_edt(s.inside) * CELL
        g = np.gradient(gaussian_filter(s.d, 0.2 / CELL)); s.out = np.stack([-g[0], -g[1]], -1)
    def spread(s, pts, v, sig):
        """v per square metre, each point spread over a soft disc of sig metres."""
        h = np.zeros(s.n); ij = ((pts - s.lo) / CELL).astype(int); np.add.at(h, (ij[:, 0], ij[:, 1]), v); return gaussian_filter(h, sig / CELL) / CELL ** 2
    def at(s, a, p): return float(map_coordinates(a, ((np.asarray(p) - s.lo) / CELL - 0.5)[:, None], order=1, mode='nearest')[0])
    def rim(s, p): return s.at(s.d, p)
    def outward(s, p):
        v = np.array([s.at(s.out[..., 0], p), s.at(s.out[..., 1], p)]); return v / max(np.hypot(*v), 1e-6)


def runners(F, rng):
    """[x, z, heading, order]: a tuft's place on its runner."""
    tufts = []; grid = {}
    def near(p, r):
        i, j = int(p[0] // 0.3), int(p[1] // 0.3)
        return any(np.hypot(p[0] - q[0], p[1] - q[1]) < r for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((i + a, j + b), ()))
    def put(p, th, order):
        tufts.append((p[0], p[1], th, order)); grid.setdefault((int(p[0] // 0.3), int(p[1] // 0.3)), []).append(p)
    def gap(p): lo, hi = RIBBON["spacing"]; k = smooth(F.rim(p) / FRINGE); m = lo * (1.0 - 0.18 * F.at(F.mound, p) - 0.16 * F.at(F.lie, p)); return hi - (hi - m) * k
    pts = np.argwhere(F.inside) * CELL + F.lo + CELL * rng.random((int(F.inside.sum()), 2))
    order = sorted(range(len(pts)), key=lambda i: -F.rim(pts[i]) + 0.02 * rng.random())
    for i in order:                                             # founders: the deepest free sand first, then what the runners missed
        p = pts[i]
        if F.rim(p) < 0.03 or near(p, gap(p) * (1.6 if len(tufts) < 3 else 1.15)): continue
        tips = [(p, rng.random() * 2 * np.pi, 0)]; put(p, tips[0][1], 0)
        while tips:
            q, th, k = tips.pop(0)
            for turn in (0.0, 0.5, -0.5, 1.0, -1.0):            # a crowded tip turns away before it stops
                t2 = th + turn + rng.normal(0, 0.22); s = q + RIBBON["step"] * rng.uniform(0.9, 1.35) * np.array([np.cos(t2), np.sin(t2)])
                if F.rim(s) > 0.0 and not near(s, gap(s)): break
            else: continue
            put(s, t2, k + 1); tips.append((s, t2, k + 1))
            if rng.random() < 0.35: tips.append((s, t2 + rng.choice([-1, 1]) * np.radians(rng.uniform(50, 70)), k + 1))
    for x, z, _, k in list(tufts):                              # the front: here and there a runner that has met bare sand goes on over it, a young shoot every hand or two
        p = np.array([x, z])
        if F.rim(p) > 0.12 or rng.random() > 0.12: continue
        v = F.outward(p); th = np.arctan2(v[1], v[0]) + rng.normal(0, 0.4)
        for i in range(rng.integers(1, 3)):
            th += rng.normal(0, 0.3); p = p + rng.uniform(0.13, 0.22) * np.array([np.cos(th), np.sin(th)])
            if F.rim(p) > 0.0 or near(p, 0.13): break
            put(p, th, -1)
    P = np.array([t[:2] for t in tufts])                        # a sheaf far from every other reads as a tick on the sand, not as a meadow
    return [t for t, p in zip(tufts, P) if (np.hypot(*(P - p).T) < 0.35).sum() > 5]


def roll(L, old): return 0.55 + 0.90 * np.minimum(L / 1.0, 1.0) + 0.20 * old       # how far over a leaf's end lies (rad from upright): 45 degrees for a hand-high one, just past level for the oldest long one


def stands(L, over, h=(np.arange(12) + 0.5) / 12):
    """How high a leaf stands (m)."""
    return L * float(np.maximum(np.cos(over * (FOOT + (1.0 - FOOT) * h ** 3 * (4.0 - 3.0 * h))), 0.0).mean())


def grow(pts, lanes, rng):
    F = Field(pts, lanes, rng); T = runners(F, rng); out = []; of = []; P = np.array([t[:2] for t in T]); S = []; N = []
    for x, z, th, k in T:
        r = F.rim((x, z)); s = 0.09 + 0.09 * min(r / FRINGE, 1.0) + 0.82 * smooth((r - 0.4 * FRINGE) / (CORE - 0.4 * FRINGE))
        s *= RIBBON["size"] * (1.0 + 0.28 * F.at(F.mound, (x, z))) * rng.choice([1.0, 0.88, 0.76], p=[0.6, 0.25, 0.15])
        S.append(float(np.clip(s if k >= 0 else rng.uniform(0.08, 0.16), 0.08, 1.0))); N.append(int(rng.integers(3, 5) if r < FRINGE or k < 0 else rng.integers(3, 6)))
    top = np.array([stands(RIBBON["len"] * s * 0.88, roll(RIBBON["len"] * s * 0.88, 0.5)) for s in S])
    w = F.spread(P, np.ones(len(P)), 0.18); body = (F.spread(P, top ** 4, 0.18) / np.maximum(w, 1e-6)) ** 0.25      # the tops round a place, the tallest count most
    body *= smooth(w / 60.0); hill = np.gradient(gaussian_filter(body, 0.20 / CELL), CELL)      # a lone sheaf has light from every side, the middle of a meadow has not
    for i, (x, z, th, k) in enumerate(T):
        s = S[i]; m = F.at(F.mound, (x, z)); lie = F.at(F.lie, (x, z)); canopy = F.at(body, (x, z)); g = [F.at(hill[0], (x, z)), F.at(hill[1], (x, z))]; free = 1.0 - smooth(F.rim((x, z)) / 0.5)      # at the edge: light comes in from the side, and the leaves have room to spread
        tone = 0.75 * m + 0.75 * F.at(F.hue, (x, z)) + rng.normal(0, 0.12); turn = 0.34 * F.at(F.turn, (x, z)); plane = th + rng.normal(0, 0.8); c = np.array([x, z])
        for q in range(N[i]):                                   # one sheaf: its leaves leave the sand together and all go over the way the water runs
            old = q / (N[i] - 1.0)                              # 0 = the youngest, inside; 1 = the oldest, outside
            fan = np.array([np.cos(plane), np.sin(plane)]) * (1.0 if q % 2 else -1.0)
            L = min(RIBBON["len"] * s * (0.64 + 0.58 * old - 0.34 * old ** 3) * rng.uniform(0.92, 1.08), 1.55)
            W = min(RIBBON["width"], L / RIBBON["slender"]) * (0.92 + 0.10 * min(1.4 * old, 1.0)) * rng.uniform(0.95, 1.05)
            foot = fan * (0.05 + 0.15 * old + 0.14 * free) + rng.normal(0, 0.06 + 0.08 * free, 2); side_ = fan * (0.08 + 0.12 * old) + rng.normal(0, 0.07, 2)
            along = rng.uniform(1.0, 1.2); cross = turn + rng.normal(0, 0.11); over = max(roll(L, old) * (1.0 - 0.08 * m + 0.20 * lie) * rng.uniform(0.86, 1.14), 0.61)
            o = c + fan * 0.004 * q + (0.03 * min(s + 0.3, 1.0) + 0.03 * free) * np.sqrt(rng.random()) * np.array([np.cos(q * 2.4), np.sin(q * 2.4)])
            out.append([o[0], 0.0, o[1], *foot, *side_, along, cross, over, L, W, old, canopy * (1.0 - 0.7 * free), float(np.clip(tone + rng.normal(0, 0.12), -2, 2)), 0.0, *g]); of.append(i)
    A = np.array(out); A[:, 15] = np.random.default_rng(len(A)).uniform(0, 2 * np.pi, len(A))
    return A, T, np.array(of)


if __name__ == '__main__':
    src = json.load(open(sys.argv[1]))["tiles"]; seed = int(sys.argv[4]) if len(sys.argv) > 4 else 22; T = {n: [] for n in src}; every = []
    lay = {i["p"]: (np.array([i["at"][0], -i["at"][1]]), float(i.get("rot", 0.0))) for i in json.load(open(sys.argv[2]))["items"] if i["p"] in src}
    def turned(v, a): return np.stack([v[..., 0] * np.cos(a) + v[..., 1] * np.sin(a), -v[..., 0] * np.sin(a) + v[..., 1] * np.cos(a)], -1)      # a turn about up, as Basis(UP, a)
    beds = {"layout": [n for n in src if len(src[n]) and n in lay]}      # the layout's tiles together; a tile only other layouts use grows with its own meadow, where it was cut
    for n in src:
        if len(src[n]) and n not in lay: beds.setdefault(n if n.endswith('_r') else re.sub(r'(_\d+){2}(_L\d)?$', '', n), []).append(n)
    for gi, (bed, names) in enumerate(sorted(beds.items())):
        at = [lay.get(n, (np.zeros(2), 0.0)) for n in names]; B = [np.array(src[n]) for n in names]
        pts = np.concatenate([turned(b[:, [0, 2]], a) + o for (o, a), b in zip(at, B)]); ys = np.concatenate([b[:, 1] for b in B]); own = np.repeat(np.arange(len(B)), [len(b) for b in B])
        A, tufts, of = grow(pts, LANES if bed == "layout" else [], np.random.default_rng(seed * 1000 + gi)); every.append(A)
        root = np.array([np.argmin(((pts - np.array(t[:2])) ** 2).sum(1)) for t in tufts])[of]; A[:, 1] = ys[root]
        for i, n in enumerate(names):                           # a sheaf belongs to the tile whose old root is nearest
            L = A[own[root] == i]
            if not len(L): print('%-28s all lane: no leaves' % n); continue
            L[:, [0, 2]] -= at[i][0]
            for c in ([0, 2], [3, 4], [5, 6], [16, 17]): L[:, c] = turned(L[:, c], -at[i][1])
            T[n] = [[round(float(v), {11: 4, 15: 5}.get(c, 3)) for c, v in enumerate(r)] for r in L]
            print('%-28s %5d leaves  length %.2f (p90 %.2f) width %.0f mm  canopy %.2f' % (n, len(L), np.median(L[:, 10]), np.percentile(L[:, 10], 90), 1e3 * np.median(L[:, 11]), np.median(L[:, 13])))
    json.dump({"version": "0.5.0", "seed": seed, "tiles": T}, open(sys.argv[3], "w"), separators=(",", ":")); A = np.concatenate(every)
    print('leaves', len(A), 'length %.2f (p90 %.2f, max %.2f) width %.0f mm' % (np.median(A[:, 10]), np.percentile(A[:, 10], 90), A[:, 10].max(), 1e3 * np.median(A[:, 11])))

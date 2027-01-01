"""grow_meadow.py 0.8.0 (thread "Rebuild the seagrass", 22 Dec 2026): grows the lagoon's seagrass meadows as tape seagrass grows, as a
table of leaves for adapters/godot/grass_field.gd (style "ribbon") and look/ribbon_grass.gdshader.

Why: every earlier meadow was one leaf per point of an even field, so it read as combed wire: no sheaves, bare stalks at its edge, one
height. Tape seagrass (Enhalus acoroides) is built the other way round: a runner under the sand puts up a small sheaf of 3 to 5 flat ribbons
every hand's breadth, the oldest outside. What the eye reads (sheaves, soft shoulders at the edge, a high middle, leaves lying over each
other the way the water runs) comes from that.

  habitat   where a meadow may grow: the footprint the layout already has (the roots in world_dress/grass_blades.json, all tiles laid out as the
            layout lays them, so two tiles that overlap make one bed) and the sand round it. Its front wanders, so it has tongues and bays
            (none thinner than 70 cm: that would be a row of leaves with sand behind it); the lanes (paths of open sand, LANES) stay bare
  swell     one slow field, about 2 m from swell to swell: height, spacing, droop and tone follow it together, so the top rolls. Three more turn the
            lean, shift the green, and say how far the leaves roll over: a little more upright in one place, a rounder arch a metre on
  runners   start in its densest places, step forward, wander, branch at 50 to 70 degrees, turn away from crowded sand, stop at the rim
  sheaves   one per runner step. The bed is whole right up to its front: broad arching leaves half a metre long stand on the rim itself, full height
            a metre on. Before it, here and there, one whole shoot that has gone on over the sand; never a tick of two leaves
  leaves    2 to 5 ribbons a sheaf, near together at the sand. One rule for every length: a leaf rises for half its length, then rolls over once
            with the current; a short leaf is a narrow, stiffer one and rolls less
  canopy    the bed as one body: how high the leaves stand round a sheaf (what a leaf has above it decides how dark it is) and which way that
            top slopes there (the side of a swell that faces the sun is the lit one)

Rules ported from life/colony_maker/meadow.js (13 Nov, tape_hero: runners, shoots in one plane, young rim, a slow height field).
Not carried over: its one-leaf-at-a-time collision test and its frozen flutter (the leaf's curve is now the shader's, and moves).
Usage (from engine/godot): python tools/lagoon_dress/grow_meadow.py world_dress/grass_blades.json world_dress/lagoon_v8.json world_dress/seagrass_meadow.json [seed]
(numpy + scipy; deterministic. The layout must be the one the level loads, lagoon_v8.json: the tiles lie elsewhere in the older one)
       ... --ground <map.json> <out.bin> [seed] [layout version]     big beds on a map of where grass may stand, 16 bytes a leaf (adapters/godot/meadow_beds.gd)
       ... --clear <beds.bin>                                             no leaf of it reaches anything solid in its level (tests/test_grass_in_level.gd L3 found so)
       ... --clumps <scene.json> <out.bin>          single old plants at a rock's foot, at the places a picture's scene file has its "grass" pieces
Out: {"tiles": {tile: [[x, y, z, sx, sz, rx, rz, along, cross, droop, length, width, age, canopy, tone, phase, gx, gz], ...]}} metres and radians,
tile frame, y up. s = the lean of the leaf's foot (a turn from upright toward s). The leaf bows over by `droop` toward its own side r plus
along * (the way the current runs) + cross * (across it), so the whole bed shares one sweep. g = how the top of the bed climbs there (m per m).
A tile whose ground is all lane is in the table with no leaves: GrassField then draws nothing there."""
import json, re, sys
import numpy as np
from scipy.ndimage import binary_opening, gaussian_filter, distance_transform_edt, label, map_coordinates

CELL = 0.05
RIBBON = {"len": 1.60, "width": 0.030, "slender": 21.0, "step": 0.11, "spacing": (0.092, 0.120), "size": 0.96}      # slender: a leaf shorter than width x slender is narrower in step
RIM, CORE = 0.26, 1.10         # the size of a sheaf on the rim itself, a share of the longest (it drifts with the mounds: an old piece of front stands high, a young one low); m from the rim: where the bed has its full height
FOOT = 0.14      # look/ribbon_leaf.gdshaderinc foot_share: how much of its lean a leaf has at the sand; the rest comes as h3 (4 - 3h)
LANES = [((1.25, 0.23), (1.35, 5.5), (1.60, 11.0), 1.5)]      # open sand, layout metres (x, y ... width): the path to the arch's gate, which leads the eye through it (key frame lead, 22 Dec)


def smooth(x): x = np.clip(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x)


class Field:
    def __init__(s, lo, hi, ground, lanes, rng, over=1.0):
        """ground(field) -> how much of a bed may stand here, 0..1; over = how far (m) the front may wander out past it"""
        lo = lo - 1.6; n = np.ceil((hi + 1.6 - lo) / CELL).astype(int); s.lo = lo; s.n = n; s.h = ground(s)
        def slow(sig): f = gaussian_filter(rng.standard_normal(n), sig / CELL); return f / f.std()
        s.mound, s.turn, s.hue = slow(0.55), slow(0.75), slow(0.75); w = np.clip(0.5 + 0.42 * slow(0.34), 0, 1)
        f = gaussian_filter(np.random.default_rng(int(n[0]) * 997 + int(n[1])).standard_normal(n), 0.50 / CELL); s.lie = f / f.std()      # how far the leaves roll over here: a little more upright in one place, a rounder arch a metre on
        foot = s.h > 0.22; sd = (distance_transform_edt(foot) - distance_transform_edt(~foot)) * CELL
        q = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing='ij'), -1) * CELL + lo + 0.5 * CELL; lane = np.full(n, 9.0)
        for *way, width in lanes:
            for a, b in zip(way, way[1:]):
                a, b = np.array([a[0], -a[1]]), np.array([b[0], -b[1]]); t = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
                lane = np.minimum(lane, np.hypot(*np.moveaxis(q - a - t[..., None] * (b - a), -1, 0)) - 0.5 * width)
        s.inside = (sd > 1.05 * w - over) & (s.mound > -2.0) & (lane > 0.35 * w - 0.10)       # the front comes and goes: bays and tongues, no straight side
        r = int(0.35 / CELL); disc = np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r + 0.3; s.inside = binary_opening(s.inside, disc)      # no tongue thinner than 70 cm: it would be a row of leaves with sand behind it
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


def old_roots(pts): return lambda F: np.clip(F.spread(pts, np.ones(len(pts)), 0.16) / 95.0, 0, 1)       # 95 roots a square metre = a closed bed


def ground_map(m):
    """A map of where grass may stand (plans/look/roam/meadows_*/meadow_ground_*.json: digits 0..9, metres in the game's own x and z)."""
    a = np.array([[int(c) for c in r] for r in m['full']], float).T / 9.0; o, c = np.array(m['origin']), m['cell']
    def at(F):
        q = [(np.arange(F.n[k]) + 0.5) * CELL + F.lo[k] - o[k] for k in (0, 1)]; return map_coordinates(a, np.meshgrid(q[0] / c - 0.5, q[1] / c - 0.5, indexing='ij'), order=1, mode='constant')
    return a, o, c, at


def runners(F, rng):
    """[x, z, heading, order]: a tuft's place on its runner."""
    tufts = []; grid = {}
    def near(p, r):
        i, j = int(p[0] // 0.3), int(p[1] // 0.3)
        return any(np.hypot(p[0] - q[0], p[1] - q[1]) < r for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((i + a, j + b), ()))
    def put(p, th, order):
        tufts.append((p[0], p[1], th, order)); grid.setdefault((int(p[0] // 0.3), int(p[1] // 0.3)), []).append(p)
    def gap(p): lo, hi = RIBBON["spacing"]; k = min(F.rim(p) / 0.5, 1.0); m = lo * (1.0 - 0.18 * F.at(F.mound, p) - 0.10 * F.at(F.lie, p)); return hi - (hi - m) * k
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
    P = np.array([t[:2] for t in tufts])                        # a sheaf far from every other reads as a tick on the sand, not as a meadow
    return [t for t, p in zip(tufts, P) if (np.hypot(*(P - p).T) < 0.35).sum() > 5]


def roll(L, old): return 0.70 + 0.80 * np.minimum(L / 1.0, 1.0) + 0.20 * old       # how far over a leaf's end lies (rad from upright): 45 degrees for a hand-high one, just past level for the oldest long one


def stands(L, over, h=(np.arange(12) + 0.5) / 12):
    """How high a leaf stands (m)."""
    return L * float(np.maximum(np.cos(over * (FOOT + (1.0 - FOOT) * h ** 3 * (4.0 - 3.0 * h))), 0.0).mean())


def sheaf(rng, c, plane, s, n, canopy, g, free, side, m, lie, tone, turn, most=9.0):
    """The leaves of one sheaf: they leave the sand together and all go over the way the water runs."""
    out = []
    for q in range(n):
        old = q / (n - 1.0)                                     # 0 = the youngest, inside; 1 = the oldest, outside
        fan = np.array([np.cos(plane), np.sin(plane)]) * (1.0 if q % 2 else -1.0)
        L = min(RIBBON["len"] * s * (0.64 + 0.58 * old - 0.34 * old ** 3) * rng.uniform(0.74, 1.12), 1.55)
        W = min(RIBBON["width"], L / RIBBON["slender"]) * (0.92 + 0.10 * min(1.4 * old, 1.0)) * rng.uniform(0.95, 1.05)
        foot = fan * (0.05 + 0.15 * old + 0.14 * free) + rng.normal(0, 0.06 + 0.08 * free, 2); side_ = fan * (0.08 + 0.12 * old) + rng.normal(0, 0.07, 2)
        along = rng.uniform(0.85, 1.2); cross = turn + rng.normal(0, 0.27); over = float(np.clip(roll(L, old) * (1.0 - 0.08 * m + 0.13 * lie) * rng.uniform(0.74, 1.14), 0.64, 1.78))
        if L > 0.3 and stands(L, over) > 1.12 * most: L *= 1.12 * most / stands(L, over)      # none stands alone above the others
        o = c + fan * 0.004 * q + (0.03 * min(s + 0.3, 1.0) + 0.03 * free) * np.sqrt(rng.random()) * np.array([np.cos(q * 2.4), np.sin(q * 2.4)])
        out.append([o[0], 0.0, o[1], *foot, *side_, along, cross, over, L, W, old, canopy * (1.0 - 0.8 * side), float(np.clip(tone + rng.normal(0, 0.12), -2, 2)), 0.0, *g])
    return out


def finish(out):
    A = np.array(out); A[:, 15] = np.random.default_rng(len(A)).uniform(0, 2 * np.pi, len(A)); return A


CLUMP = {"r": 0.10, "sheaves": 11, "size": 0.45}      # m, how many, share of the longest leaf: about 40 leaves from a hand of sand, fanned out to a round head, 35 to 75 cm tall
def clumps(places, rng):
    """Old single plants in a pocket of sand at a rock's foot: a runner that found no way on branched where it stood. places = [x, z, size] each; the tallest sheaves
    in the middle, light from every side, one green a plant."""
    out = []
    for x, z, k in places:
        n = CLUMP["sheaves"]; tone = rng.normal(0, 0.6); turn = rng.normal(0, 0.2); lie = rng.normal(0, 0.8); a0 = rng.random() * 6.28; top = 0.75 * RIBBON["len"] * CLUMP["size"] * k
        for i in range(n):
            f = np.sqrt((i + 0.4) / n); a = a0 + 2.39996 * i + rng.normal(0, 0.3); d = np.array([np.cos(a), np.sin(a)]); r = CLUMP["r"] * k * f * rng.uniform(0.85, 1.15)
            s = CLUMP["size"] * k * (1.0 - 0.42 * f ** 2) * rng.uniform(0.85, 1.12)
            L = sheaf(rng, np.array([x, z]) + d * r, a + rng.normal(0, 0.8), s, int(rng.integers(3, 6)), top * (1.0 - 0.3 * f), -d * 0.8 * f, 0.6 * f, 0.6 * f, 0.0, lie, tone, turn)
            for q in L: q[3:7] = [q[3] + 0.34 * f * d[0], q[4] + 0.34 * f * d[1], q[5] + 0.45 * f * d[0], q[6] + 0.45 * f * d[1]]      # the outer ones lean out
            out += L
    return finish(out)


def grow(F, rng):
    T = runners(F, rng); out = []; of = []; P = np.array([t[:2] for t in T]); S = []; N = []
    for x, z, th, k in T:
        r = F.rim((x, z)); rim = float(np.clip(RIM + 0.11 * F.at(F.mound, (x, z)), 0.21, 0.42)); s = rim + (1.0 - rim) * (0.4 * smooth(r / 0.35) + 0.6 * smooth((r - 0.2) / (CORE - 0.2)))
        s *= RIBBON["size"] * (1.0 + 0.28 * F.at(F.mound, (x, z))) * rng.choice([1.0, 0.88, 0.76], p=[0.6, 0.25, 0.15])
        s *= 0.68 + 0.32 * smooth(((np.hypot(*(P - (x, z)).T) < 0.35).sum() - 6) / 14.0)      # a shoot with few others round it is young and short
        S.append(float(np.clip(s, 0.08, 1.0))); N.append(int(rng.integers(4, 6) if r < 0.35 else rng.integers(3, 6)))
    top = np.array([stands(RIBBON["len"] * s * 0.88, roll(RIBBON["len"] * s * 0.88, 0.5)) for s in S])
    w = F.spread(P, np.ones(len(P)), 0.18); body = (F.spread(P, top ** 4, 0.18) / np.maximum(w, 1e-6)) ** 0.25      # the tops round a place, the tallest count most
    body *= smooth(w / 60.0); hill = np.gradient(gaussian_filter(body, 0.20 / CELL), CELL)      # a lone sheaf has light from every side, the middle of a meadow has not
    for i, (x, z, th, k) in enumerate(T):
        s = S[i]; m = F.at(F.mound, (x, z)); lie = F.at(F.lie, (x, z)); canopy = F.at(body, (x, z)); g = [F.at(hill[0], (x, z)), F.at(hill[1], (x, z))]; free, side = [1.0 - smooth(F.rim((x, z)) / w) for w in (0.5, 0.8)]      # at the edge: light comes in from the side, and the leaves have room to spread
        tone = 0.75 * m + 0.75 * F.at(F.hue, (x, z)) + rng.normal(0, 0.12); turn = 0.34 * F.at(F.turn, (x, z)); plane = th + rng.normal(0, 0.8); c = np.array([x, z])
        out += sheaf(rng, c, plane, s, N[i], canopy, g, free, side, m, lie, tone, turn, max(canopy, top[i])); of += [i] * N[i]
    return finish(out), T, np.array(of)


SQUARE = 2.0      # m: the beds are kept and drawn in squares this wide (adapters/godot/meadow_beds.gd)
def pack(A, path, head):
    """Leaves to 16 bytes each, square by square, in each square by rank (GrassField.rank: which leaves stay when there are fewer), so the first n are always a fair sample.
    x, z (of the square), phase: 16 bit. Then 8 bit: foot lean x, z (0.85 rad); tip lean along and across the current (2.65 rad); length (1.6 m); width (40 mm);
    age (3 bit) + tone (5 bit, -2..2); canopy (1.6 m); slope of the bed's top x, z (1.2)"""
    ph = np.round(A[:, 15] / (2 * np.pi) * 65536) % 65536; rank = (ph / 65536 * 61.8034) % 1.0; q = np.floor(A[:, [0, 2]] / SQUARE).astype(int); o = np.lexsort((rank, q[:, 1], q[:, 0])); A, q, ph = A[o], q[o], ph[o]
    d = A[:, [5, 6]] + np.stack([A[:, 7], A[:, 8]], -1); d *= A[:, 9:10] / np.hypot(*d.T)[:, None]      # its own side of the sheaf (no way is special) and the way the current runs
    u8 = lambda v, m: np.clip(np.round(v / m * 255), 0, 255).astype(np.uint8); i8 = lambda v, m: np.clip(np.round(v / m * 127), -127, 127).astype(np.int8)
    R = np.zeros(len(A), np.dtype([('x', '<u2'), ('z', '<u2'), ('ph', '<u2'), ('foot', 'i1', 2), ('tip', 'i1', 2), ('L', 'u1'), ('W', 'u1'), ('at', 'u1'), ('up', 'u1'), ('g', 'i1', 2)])); f = np.round((A[:, [0, 2]] / SQUARE - q) * 65535).astype(np.uint16)
    R['x'], R['z'], R['ph'] = f[:, 0], f[:, 1], ph; R['foot'], R['tip'], R['g'] = i8(A[:, 3:5], 0.85), i8(d, 2.65), i8(A[:, 16:18], 1.2); R['L'], R['W'], R['up'] = u8(A[:, 10], 1.6), u8(A[:, 11], 0.04), u8(A[:, 13], 1.6)
    R['at'] = np.round(A[:, 12] * 7).astype(int) | (np.clip(np.round((A[:, 14] + 2) / 4 * 31), 0, 31).astype(int) << 3)
    c, at, n = np.unique(q, axis=0, return_index=True, return_counts=True); head = dict(head, square=SQUARE, leaves=len(A), squares=[[int(a[0]), int(a[1]), int(i), int(k)] for a, i, k in zip(c, at, n)])
    b = json.dumps(head, separators=(',', ':')).encode(); b += b' ' * (-len(b) % 16)
    open(path, 'wb').write(b'MEADOW1\0' + np.array([len(b), 0], '<u4').tobytes() + b + R.tobytes()); return len(c)


if __name__ == '__main__':
    if sys.argv[1] == '--ground':      # beds on a map of where grass may stand, all in one file
        m = json.load(open(sys.argv[2])); a, o, c, at = ground_map(m); ij = np.argwhere(a > 0); seed = int(sys.argv[4]) if len(sys.argv) > 4 else 22; rng = np.random.default_rng(seed * 1000 + 100)
        A, T, _ = grow(Field(o + ij.min(0) * c, o + (ij.max(0) + 1) * c, at, [], rng, over=0.45), rng)
        k = pack(A, sys.argv[3], {"version": "0.8.0", "seed": seed, "ground": m['version'], "layout": sys.argv[5] if len(sys.argv) > 5 else m['manifest']}); print('leaves', len(A), 'sheaves', len(T), 'squares', k); sys.exit()
    if sys.argv[1] == '--clear':       # said of a bed file once tests/test_grass_in_level.gd L3 has found that none of its leaves can reach a rock or a coral: the game then need not ask
        b = open(sys.argv[2], 'rb').read(); n = int(np.frombuffer(b[8:12], '<u4')[0]); h = json.dumps(dict(json.loads(b[16:16 + n]), clear=True), separators=(',', ':')).encode(); h += b' ' * (-len(h) % 16)
        open(sys.argv[2], 'wb').write(b[:8] + np.array([len(h), 0], '<u4').tobytes() + h + b[16 + n:]); print('clear'); sys.exit()
    if sys.argv[1] == '--clumps':      # single plants at the places a picture has them: {"name", "pieces": [{"group": "grass", "places": [3 x 4 matrix, z up, ...]}]}
        m = json.load(open(sys.argv[2])); M = np.array([q for p in m['pieces'] if p['group'] == 'grass' for q in p['places']]).reshape(-1, 3, 4)
        A = clumps(np.stack([M[:, 0, 3], -M[:, 1, 3], np.linalg.norm(M[:, :, 2], axis=1) * 1.25], 1), np.random.default_rng(22))
        k = pack(A, sys.argv[3], {"version": "0.8.0", "seed": 22, "ground": m['name'], "layout": m['name']}); print('plants', len(M), 'leaves', len(A), 'length %.2f to %.2f' % (A[:, 10].min(), A[:, 10].max()), 'squares', k); sys.exit()
    src = json.load(open(sys.argv[1]))["tiles"]; seed = int(sys.argv[4]) if len(sys.argv) > 4 else 22; T = {n: [] for n in src}; every = []
    lay = {i["p"]: (np.array([i["at"][0], -i["at"][1]]), float(i.get("rot", 0.0))) for i in json.load(open(sys.argv[2]))["items"] if i["p"] in src}
    def turned(v, a): return np.stack([v[..., 0] * np.cos(a) + v[..., 1] * np.sin(a), -v[..., 0] * np.sin(a) + v[..., 1] * np.cos(a)], -1)      # a turn about up, as Basis(UP, a)
    beds = {"layout": [n for n in src if len(src[n]) and n in lay]}      # the layout's tiles together; a tile only other layouts use grows with its own meadow, where it was cut
    for n in src:
        if len(src[n]) and n not in lay: beds.setdefault(n if n.endswith('_r') else re.sub(r'(_\d+){2}(_L\d)?$', '', n), []).append(n)
    for gi, (bed, names) in enumerate(sorted(beds.items())):
        at = [lay.get(n, (np.zeros(2), 0.0)) for n in names]; B = [np.array(src[n]) for n in names]
        pts = np.concatenate([turned(b[:, [0, 2]], a) + o for (o, a), b in zip(at, B)]); ys = np.concatenate([b[:, 1] for b in B]); own = np.repeat(np.arange(len(B)), [len(b) for b in B])
        rng = np.random.default_rng(seed * 1000 + gi); A, tufts, of = grow(Field(pts.min(0), pts.max(0), old_roots(pts), LANES if bed == "layout" else [], rng), rng); every.append(A)
        root = np.array([np.argmin(((pts - np.array(t[:2])) ** 2).sum(1)) for t in tufts])[of]; A[:, 1] = ys[root]
        for i, n in enumerate(names):                           # a sheaf belongs to the tile whose old root is nearest
            L = A[own[root] == i]
            if not len(L): print('%-28s all lane: no leaves' % n); continue
            L[:, [0, 2]] -= at[i][0]
            for c in ([0, 2], [3, 4], [5, 6], [16, 17]): L[:, c] = turned(L[:, c], -at[i][1])
            T[n] = [[round(float(v), {11: 4, 15: 5}.get(c, 3)) for c, v in enumerate(r)] for r in L]
            print('%-28s %5d leaves  length %.2f (p90 %.2f) width %.0f mm  canopy %.2f' % (n, len(L), np.median(L[:, 10]), np.percentile(L[:, 10], 90), 1e3 * np.median(L[:, 11]), np.median(L[:, 13])))
    json.dump({"version": "0.8.0", "seed": seed, "tiles": T}, open(sys.argv[3], "w"), separators=(",", ":")); A = np.concatenate(every)
    print('leaves', len(A), 'length %.2f (p90 %.2f, max %.2f) width %.0f mm' % (np.median(A[:, 10]), np.percentile(A[:, 10], 90), A[:, 10].max(), 1e3 * np.median(A[:, 11])))

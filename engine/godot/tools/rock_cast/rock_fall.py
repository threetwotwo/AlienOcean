#!/usr/bin/env python3
"""rock_fall.py 0.6.0 (rock cast, 28 Dec 2026): the rubble of a place. Every stone in it broke off a rock that stands there, and lies where it fell.

Gary, 27 Dec, on "a good rock shows how it was made": "For number two make a accompanying robust rubble system".
Our own older rubble lost seven blind comparisons for one reason (LESSONS.md, floor, 22 Dec: "rubble needs a parent"): stones were strewn, so they came from nowhere. Here nothing is strewn:
  1. SOURCE   the skin of a rock is searched for what is about to go: steep or hanging faces, edges that stick out, high enough to fall. A few such places a rock, well apart; between them the foot stays clean.
  2. FALL     straight down past the rock to the sand, then on, the way the face looked and the way the ground falls. How far depends on the height of the fall.
  3. BREAK    one block, a few pieces of half its size, more of a quarter, many of a tenth: the same law breaking rock follows everywhere. The heavy ones roll out farthest, crumbs stay at the foot and round the block they came off.
  4. REST     each comes down in its turn on what already lies there: the sand, or the stones that fell before it, against which it leans. On sand it lies on a side it can lie on and has sunk in; a fall is old or young as a whole, old ones lie deeper.
  5. AGE      (Gary, 27 Dec: "what makes good ruble") about every third fall is young: sharp pieces (SHARP), pale and bare, high on the sand, and a scar on the rock above. The old ones are worn, overgrown and deep in the sand, and their scar has healed.
  6. SCAR     where a young block broke off the rock is fresh: "scars" on that rock (place and size), pale and bare in the game (look/rock_surface.gdshader).
Pieces are the loose rocks of the cast, any side up, and thin slabs: the same few, never seen as the same.

usage: rock_fall.py <place.json from isle_build.py, or a scene with "stones"> <level folder> <folder with the big rocks' .sdf> <folder with the pieces' .glb or .sdf> <out.json> [--pieces a,b,c] [--of v8_head_isle] [--much 1.0] [--seed 1] [--drift bank.sand] [--walls walls.f32 from level_walls.gd] [--ask x,y,size[,coat]]
A place may stand against walls that are not its own (the Canyons', behind the end of the first way): with --walls no stone lies in them, and --ask wants one more heap at a place, broken off the wall above it, its block (size in m) at the very spot, half in the wall if need be: it stands high there and closes a wall's torn foot.
--ask with --add: only the asked heaps are laid, broken off the big rocks themselves, and every stone that lies there already stays where it is. --few: each asked heap is a few large blocks, no slabs, no flakes, hardly a crumb. For a view that wants broken rock in front (Gary, 28 Dec, on the arch without its low ledge: "Why are you taking out the rubble and broken rock. They are good for framing too").
A place's "clear" ([[x, y, r], ...]: a root's foot, a den, a door) stays free of stones.
Adds "rubble": [{"piece", "coat", "at": [3 x 4, ...]}] to the place, "scars": [[x, y, z, size]] to its rocks and "falls": where each came from. Prints its pass numbers (CHECKS) and says which is missed. The sand drifts first, the stones fall on it: sand_bank.py for the big rocks, then this with its .sand. Laid on the bare ground, 215 of 303 stones of the first way were under a drift that came later (27 Dec). Then way_clay.py to lookst the larger ones.
"""
import argparse, json, math, os, sys
import numpy as np
from scipy.spatial import ConvexHull, cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
from rock_way import Way, Sand
WORN = 0.15      # how bare an old fallen stone is beside its rock: it was turned over in its fall and the sand scours it, so it is never as overgrown
HIGH, APART, CLEAR = 1.4, 7.0, 1.2      # m: a fall is at least this high; between two falls of one rock; from a stone to the middle of a way
SHARES = ((1, 1.0, 1.0), (4, 0.40, 0.68), (10, 0.20, 0.36), (22, 0.09, 0.17))      # how many, and how large beside the block
FEW = ((1, 1.0, 1.0), (3, 0.55, 0.85), (3, 0.26, 0.42), (4, 0.10, 0.17))      # a heap that frames a view: a few large, clean blocks (Gary, 28 Dec, on a wall cut into many small layers: "The old one was cleaner and have less artifacts")
CHECKS = dict(reach=1.0, sunk=(0.18, 0.55), crowd=0.75, open=0.75, leans=(0.10, 0.45), hangs=0.0)      # a stone lies no farther from under its source than the fall was high; its share under the sand; how clumped (Clark and Evans: 1 = strewn by chance); share of the ground within 14 m of the rocks that stays bare; share of the stones that lie on or against another; stones that touch nothing


class Drifted:
    """The sand as it is drawn: the level's ground and what has drifted on it (sand_bank.py's .sand)."""
    def __init__(s, ground, path): b = open(path, 'rb').read(); x, z, s.c, n, m = np.frombuffer(b, '<f4', 5); s.ground = ground; s.R = np.frombuffer(b, '<f2', offset=20).reshape(int(m), int(n), -1)[::-1, :, 0].astype(float); s.at = x, -z - (int(m) - 1) * s.c
    def __call__(s, x, y): from scipy.ndimage import map_coordinates; return s.ground(x, y) + map_coordinates(s.R, [(np.ravel(y) - s.at[1]) / s.c, (np.ravel(x) - s.at[0]) / s.c], order=1, mode='constant').reshape(np.shape(x))


class Wall:
    """Rock that belongs to the level: open sheets of triangles. How far a point is from it (> 0 = in the water), and where something is about to fall off it."""
    def __init__(s, T):
        T = np.asarray(T, float).reshape(-1, 3, 3); n = np.cross(T[:, 2] - T[:, 0], T[:, 1] - T[:, 0]); l = np.linalg.norm(n, axis=1); T, n, l = T[l > 1e-9], n[l > 1e-9], l[l > 1e-9]; rng = np.random.default_rng(0); i = np.repeat(np.arange(len(T)), np.ceil(0.5 * l / 0.012).astype(int)); u = np.sort(rng.random((len(i), 2)), 1); w = np.c_[u[:, 0], u[:, 1] - u[:, 0], 1 - u[:, 1]]; s.P = (T[i] * w[:, :, None]).sum(1); s.N = (n / l[:, None])[i]; s.tree = cKDTree(s.P)
    def far(s, p, M=None, at=None): d, i = s.tree.query(p, 4); return d[..., 0] * np.where(((np.asarray(p)[..., None, :] - s.P[i]) * s.N[i]).sum(-1).sum(-1) >= 0, 1, -1)
    def over(s, xy, sand, rng, least=2 * HIGH):      # the best source for a heap whose block shall lie at xy
        k = (np.linalg.norm(s.P[:, :2] - xy, axis=1) < 5) & (s.N[:, 2] < 0.4); P, N = s.P[k], s.N[k]; h = P[:, 2] - sand(P[:, 0], P[:, 1]); k = (h > least) & (h < 6); P, N, h = P[k], N[k], h[k]; best = (9e9, None)
        for i in rng.permutation(len(P))[:400]:
            x, f, z = land(s, None, None, P[i], N[i], sand)
            if x is not None: best = min(best, (np.linalg.norm(x + 0.4 * h[i] * f - xy), (P[i], N[i], h[i])), key=lambda q: q[0])
        return best[1]


class Piece:
    """A loose rock: its points about its middle, the sides it can lie on, how wide it is."""
    def __init__(s, name, V):
        s.name = name; h = ConvexHull(V); s.V = V[h.vertices]; s.all = V[:: max(1, len(V) // 1500)]; s.mid = V.mean(0); s.wide = 2 * np.sqrt(((V - s.mid) ** 2).sum(1)).max(); n, i = np.unique(np.round(h.equations[:, :3], 1), axis=0, return_inverse=True); i = i.ravel(); area = np.bincount(i, 0.5 * np.linalg.norm(np.cross(*(V[h.simplices[:, k]] - V[h.simplices[:, 0]] for k in (1, 2))), axis=1)); s.down = []
        for k in np.argsort(-area)[:14]:
            u = np.average(h.equations[i == k, :3], axis=0, weights=np.ones((i == k).sum())); u /= np.linalg.norm(u); C = V[np.unique(h.simplices[i == k])]; low = (V @ u).max() - (s.mid @ u); s.down.append((u, area[k] / max(low, 1e-3) ** 2))      # a wide face near the middle holds best
        w = np.array([q[1] for q in s.down]); s.p = w / w.sum(); s.tall = np.array([np.ptp(s.V @ q[0]) for q in s.down]) / s.wide      # (how high it stands on each)


def turn(a, b):      # the shortest turn that brings a onto b
    v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c) if c > -0.999 else np.diag([1.0, -1.0, -1.0])


def loose(k, M, at, sand, rng):
    """Places on a rock from which something is about to fall: points, the way each looks, height over the sand, how loose."""
    i = np.argwhere(np.abs(k.d) < 0.55 * k.c); i = i[((i > 1) & (i < np.array(k.d.shape) - 2)).all(1)]; g = np.stack([k.d[tuple((i + o).T)] - k.d[tuple((i - o).T)] for o in np.eye(3, dtype=int)], 1); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; i, g = i[(g ** 2).sum(1) > 0.5], g[(g ** 2).sum(1) > 0.5]; q = k.lo + i * k.c; up = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1); P = up(q) @ M.T + at; N = up(g) @ M.T; N /= np.linalg.norm(N, axis=1, keepdims=True); h = P[:, 2] - sand(P[:, 0], P[:, 1]); ok = (h > HIGH) & (N[:, 2] < 0.4); P, N, h = P[ok], N[ok], h[ok]
    if len(P) == 0: return P, N, h, h
    o = rng.normal(size=(24, 3)); o *= 1.1 / np.linalg.norm(o, axis=1, keepdims=True); out = (k.far((P[:, None] + o[None]).reshape(-1, 3), M, at) > 0).reshape(len(P), -1).mean(1); return P, N, h, np.clip(out - 0.45, 0, 1) ** 2 * (1 + 1.5 * (N[:, 2] < -0.15)) * np.minimum(h, 6)


def land(k, M, at, p, n, sand):      # down past the rock: the first step outward from which the way to the sand is free
    f = n[:2] / max(np.linalg.norm(n[:2]), 1e-6)
    for s in np.arange(0.2, 3.6, 0.3):
        x = p[:2] + s * f; z = float(sand(x[:1], x[1:])[0]); line = np.stack([np.full(14, x[0]), np.full(14, x[1]), np.linspace(z + 0.2, p[2], 14)], 1)
        if k.far(line, M, at).min() > 0.12: return x, f, z
    return None, f, 0


class Heap:
    """What lies under the next stone: the sand, and the stones that came before it, as heights on a fine grid."""
    C = 0.06
    def __init__(s, mid, sand, wide=7.0): a = np.arange(-wide, wide, s.C); s.lo = mid - wide; s.n = len(a); x, y = np.meshgrid(a + mid[0], a + mid[1], indexing='ij'); s.z = sand(x.ravel(), y.ravel()).reshape(x.shape); s.sand = s.z.copy()
    def cell(s, p): return tuple(np.clip(((p[:, :2] - s.lo) / s.C).astype(int), 0, s.n - 1).T)
    def lie(s, y, r):      # the ground there as a plane: its slope, and how much of it is stone
        g = np.stack(np.meshgrid(*[np.arange(-r, r + 0.01, max(s.C, r / 4))] * 2, indexing='ij'), -1).reshape(-1, 2); g = g[(g ** 2).sum(1) <= r * r]; c = s.cell(g + y); z = s.z[c]; f = np.linalg.lstsq(np.c_[g, np.ones(len(g))], z, rcond=None)[0]; return f[:2], float((z > s.sand[c] + 0.02).mean())
    def add(s, V):
        from scipy.ndimage import grey_closing
        c = s.cell(V); t = np.full(s.z.shape, -99.0); np.maximum.at(t, c, V[:, 2]); i0, i1, j0, j1 = c[0].min(), c[0].max() + 1, c[1].min(), c[1].max() + 1; q = np.pad(t[i0:i1, j0:j1], 4, constant_values=-99.0); q = grey_closing(q, 7)[4:-4, 4:-4]; s.z[i0:i1, j0:j1] = np.maximum(s.z[i0:i1, j0:j1], q)


def fall(k, M, at, src, kinds, sand, lines, taken, rng, much, young=None, rocks=(), ask=None, clear=(), upright=True, shares=SHARES):
    p, n, h = src; x, f, z = land(k, M, at, p, n, sand)
    if x is None: return []
    e = 0.8; dn = -np.array([float(sand(x[:1] + e, x[1:])[0] - sand(x[:1] - e, x[1:])[0]), float(sand(x[:1], x[1:] + e)[0] - sand(x[:1], x[1:] - e)[0])]) / (2 * e); go = f + 1.4 * dn; go /= np.linalg.norm(go); side = np.array([-go[1], go[0]]); H = p[2] - z; big = float(np.clip(0.26 * H * rng.uniform(0.75, 1.3), 0.45, 2.3)); old = rng.uniform(0, 1) if young is None else rng.uniform(0, 0.1) if young else rng.uniform(0.4, 1); kinds = [q for q in kinds if q.sharp == bool(young) or ask is not None] or kinds; out = []; first = None; high = H
    if ask is not None: b = k.P[k.tree.query(np.r_[ask[:2], z + 0.5 * ask[2]])[1]]; go = ask[:2] - b[:2]; go /= max(np.linalg.norm(go), 1e-6); side = np.array([-go[1], go[0]]); big = ask[2]; H = 1.7 * big; x = ask[:2] - 0.3 * go * H; old = 0.1      # (its spread follows the block, not the wall's height)
    few = shares is FEW; heap = Heap(x + go * 0.3 * H, sand, max(7.0, 3.5 * big))
    def foot(y, near):      # back towards the rock, until a stone there lies against it
        q = y
        for _ in range(24):
            y2 = q - go * 0.12
            if k.far(np.array([[*y2, float(sand(y2[:1], y2[1:])[0]) + near]]), M, at)[0] < near: return q
            q = y2
        return y
    for c, (count, a, b) in enumerate(shares):
        for _ in range(count if c == 0 else max(1, round(count * much * rng.uniform(0.7, 1.3)))):
            for _ in range(30):
                s = big * rng.uniform(a, b); q = kinds[rng.integers(len(kinds))] if c or ask is None or not upright else max(kinds, key=lambda q: q.tall.min()); r = 0.5 * s
                if ask is not None and c == 0: y = ask[:2]
                elif c < 2: y = x + go * H * ((0.28 + 0.27 * rng.random()) if c == 0 else (0.12 + 0.28 * rng.random())) + side * rng.normal(0, 0.10 + 0.07 * c) * H
                elif rng.random() < 0.55 or first is None: y = foot(x + (ask is not None) * 0.6 * go * H + side * rng.normal(0, 0.24) * H, max(0.30 * s, 0.08)) + go * abs(rng.normal(0, 0.06)) * H * (rng.random() < 0.6)      # crumbs at the rock's foot, many right against it; the heavy block rolls farthest
                else: t = rng.uniform(0, 2 * math.pi); y = first[0] + (first[1] * rng.uniform(0.9, 1.7) + r) * np.array([math.cos(t), math.sin(t)])      # and what broke when the block came down
                if np.linalg.norm(y - x) > CHECKS['reach'] * H: continue
                g = float(sand(y[:1], y[1:])[0]); m = np.array([y[0], y[1], g + 0.25 * s])
                if not (ask is not None and c == 0) and min(o.far(m[None], A, b)[0] for o, A, b in [(k, M, at), *rocks]) < 0.28 * s or (lines.query(m)[0] < CLEAR + 0.5 * s if lines else False) or any(np.hypot(*(y - c[:2])) < c[2] + 0.5 * s for c in clear): continue
                gap = [np.linalg.norm(y - u) / (r + v) for u, v in taken]; on = min(gap, default=9) < 0.70
                if few and min(gap, default=9) < 0.95: continue      # large blocks side by side: one on the tip of another reads as a cairn somebody built
                if on and (c == 0 or min(gap) < 0.30 or rng.random() > 0.35): continue      # most find room beside the others, some come to lie on them
                gx, stone = heap.lie(y, max(0.12, 0.8 * r)); steep = np.linalg.norm(gx); gx = gx * min(1, 0.75 / max(steep, 1e-6)); up = np.array([-gx[0], -gx[1], 1.0]) + np.r_[rng.normal(0, 0.10, 2), 0]; up /= np.linalg.norm(up)
                w = q.p * (q.tall > 0.7) if ask is not None and upright and c == 0 else q.p * (q.tall < np.median(q.tall)) if few else q.p; u = q.down[rng.choice(len(q.down), p=w / w.sum())][0]; t = rng.uniform(0, 2 * math.pi); R = turn(np.array([0, 0, 1.0]), up) @ np.array([[math.cos(t), -math.sin(t), 0], [math.sin(t), math.cos(t), 0], [0, 0, 1]]) @ turn(u, np.array([0, 0, -1.0])); T = R * (s / q.wide); V = (q.all - q.mid) @ T.T; lo, hi = V[:, 2].min(), V[:, 2].max(); sunk = float(np.clip(0.22 + 0.12 * few + 0.22 * old + rng.normal(0, 0.04), *CHECKS['sunk'])); W = V + np.r_[y, 0]; under = heap.z[heap.cell(W)]; rest = (under - W[:, 2]).max() - 0.04 * (hi - lo); flat = g - lo - sunk * (hi - lo); lean = bool(stone > 0.08 and rest > flat); z = rest if lean else min(flat, rest)      # it comes down until it touches a stone; on sand alone it sinks in
                o = np.array([y[0], y[1], z]) - T @ q.mid; W[:, 2] += z; heap.add(W); air = float((W[:, 2] - under).min()); taken.append((y, r)); out.append(dict(piece=q.name, at=[round(float(v), 5) for v in np.c_[T, o].reshape(-1)], xy=y, r=r, sunk=float(np.clip((g - lo - z) / (hi - lo), 0, 1)) if not lean else None, lean=lean, air=air, size=s, src=p, H=H, high=high, x=x)); first = first or (y, r); break
    return out


def view(f, all_rocks, sand):
    """Where to stand to see a fall and the face it came off at once: 7 m away, the place from which least is hidden, the sun behind if it can be."""
    mid = np.mean([q['xy'] for q in f[:6]], axis=0); best = (-1, None); see = np.array([[*q['xy'], float(sand(q['xy'][:1], q['xy'][1:])[0]) + 0.5 * q['size']] for q in f[:12]] + [f[0]['src'] + 0.4 * np.r_[(mid - f[0]['src'][:2]) / max(np.linalg.norm(mid - f[0]['src'][:2]), 0.1), 0]] * 4)
    for t in np.arange(0, 2 * math.pi, math.pi / 12):
        e = np.r_[mid + 7 * np.array([math.cos(t), math.sin(t)]), 0]; e[2] = float(sand(e[:1], e[1:2])[0]) + 1.8; line = e + np.linspace(0, 1, 24)[None, :, None] * (see - e)[:, None]; free = np.min([k.far(line.reshape(-1, 3), M, at).reshape(len(see), -1) for k, M, at in all_rocks], axis=0); v = ((free[:, :-3] > 0.05).all(1) & (line[..., 2] > sand(line[..., 0].ravel(), line[..., 1].ravel()).reshape(line.shape[:2]) - 0.05)[:, :-3].all(1)).mean() + 0.3 * min(free[0, 0], 2) / 2 - 0.2 * math.cos(t - 0.57)      # (the sun of yard.py at her back)
        if v > best[0]: best = (v, e)
    return [round(float(v), 2) for v in best[1]]


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('place', 'level', 'rocks', 'folder', 'out')]; ap.add_argument('--pieces', default='v8_head_cast_one,v8_head_cast_two,v8_head_cast_slab'); ap.add_argument('--sharp', default='v8_head_cast_shard,v8_head_cast_flake'); ap.add_argument('--of', default='v8_head_isle'); ap.add_argument('--much', type=float, default=1.0); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--drift'); ap.add_argument('--walls'); ap.add_argument('--ask', action='append', default=[]); ap.add_argument('--add', action='store_true'); ap.add_argument('--few', action='store_true'); a = ap.parse_args(); rng = np.random.default_rng(a.seed); sand = Sand(a.level); sand = Drifted(sand, a.drift) if a.drift else sand; d = json.load(open(a.place)); clear = np.array(d.get('clear', []), float).reshape(-1, 3); kinds = []
    for n in (a.pieces + ',' + a.sharp).split(','):
        f = os.path.join(a.folder, n + '.glb')
        if os.path.exists(f): from rock_way import read_glb; V = np.unique(read_glb(f)[0].astype(float), axis=0)[::3]
        else: V = Rock(os.path.join(a.folder, n + '.sdf'), 0.0).body
        kinds.append(Piece(n, V)); kinds[-1].sharp = n in a.sharp.split(',')
    lines = cKDTree(np.concatenate([np.array(d[w])[:, :3] for w in ('way', 'high') if d.get(w)])) if d.get('way') else None; stones = [s for s in d['stones'] if s['piece'].startswith(tuple(a.of.split(',')))]; R = {n: Rock(os.path.join(a.rocks, n + '.sdf'), 2.0) for n in {s['piece'] for s in stones}}; every, taken, turn_ = [], [], int(rng.integers(3))
    wall = Wall(np.fromfile(a.walls, '<f4')) if a.walls else None; all_rocks = [(R[s['piece']], np.array(s['at'], float).reshape(3, 4)[:, :3], np.array(s['at'], float).reshape(3, 4)[:, 3]) for s in stones] + [(wall, None, None)] * bool(wall)      # no stone lies in any of them
    blocks = [q for q in kinds if q.name in ('v8_head_cast_one', 'v8_head_cast_two', 'v8_head_cast_shard')] if a.few else kinds      # (slabs and flakes on edge read as slivers)
    if a.add:
        from rock_way import read_glb
        T = []
        for s in stones: q = read_glb(os.path.join(a.folder, s['piece'] + '.glb')); A = np.array(s['at'], float).reshape(3, 4); T.append((q[0].astype(float) @ A[:, :3].T + A[:, 3])[np.asarray(q[1])])
        wall = Wall(np.concatenate(T)); wide = {q.name: q for q in kinds}
        for r in d.get('rubble', []):
            for m in r['at']: m = np.array(m).reshape(3, 4); q = wide[r['piece']]; taken.append(((m[:, :3] @ q.mid + m[:, 3])[:2], 0.5 * q.wide * np.linalg.norm(m[:, 0])))
        stones, had = [], d.get('rubble', [])
    for ask in a.ask:
        *xy, coat = (ask.split(',') + ['earth'])[:4]; xy = np.array(xy, float); got = max((fall(wall, None, None, src, blocks, sand, lines, list(taken) if a.add else [], rng, a.much, None, all_rocks, xy, clear, not a.add, FEW if a.few else SHARES) for _ in range(6) if (src := wall.over(xy[:2], sand, rng, min(2 * HIGH, 0.9 * xy[2]) if a.add else 2 * HIGH))), key=len, default=[]); assert len(got) >= 6, 'no room or no wall for a heap at ' + ask; [q.update(coat=coat, young=False) for q in got]; taken += [(q['xy'], q['r']) for q in got]; every.append(got); print('%-20s 1 fall, %d stones, %.1f m high, the largest %.1f m' % ('asked for at ' + ask, len(got), got[0]['high'], got[0]['size']))
    for s in stones:
        A = np.array(s['at'], float).reshape(3, 4); M, at = A[:, :3], A[:, 3]; k = R[s['piece']]; P, N, h, w = loose(k, M, at, sand, rng); mine = []
        if len(P) == 0 or w.sum() == 0: continue
        many = int(np.clip(np.ptp(P[:, :2], axis=0).sum() / 14, 1, 5))
        for _ in range(12 * many):
            if len(mine) >= many or w.sum() <= 0: break
            i = rng.choice(len(P), p=w / w.sum()); w = w * (np.linalg.norm(P[:, :2] - P[i, :2], axis=1) > 1.0); got = fall(k, M, at, (P[i], N[i], h[i]), kinds, sand, lines, taken, rng, a.much, young := (turn_ := turn_ + 1) % 3 == 1, all_rocks, None, clear)
            if len(got) < 6: turn_ -= 1; taken = taken[:len(taken) - len(got)] if got else taken; continue      # it came to nothing: no room, or it fell on the rock itself
            w = w * (np.linalg.norm(P[:, :2] - P[i, :2], axis=1) > APART); mine.append(got); [q.update(coat=s.get('coat', ''), young=young) for q in got]
        s['scars'] = [[round(float(v), 2) for v in (*f[0]['src'], 0.62 * f[0]['size'])] for f in mine if f[0]['young']]; every += mine; print('%-20s %d falls, %d stones, the highest %.1f m, the largest %.1f m' % (s['piece'], len(mine), sum(map(len, mine)), max([f[0]['H'] for f in mine] or [0]), max([q['size'] for f in mine for q in f] or [0])))
    if a.add:
        rows = {(r['piece'], r['coat'], r['fresh']): r for r in had}
        for f in every:
            for q in f: k = (q['piece'], q['coat'], WORN); rows.setdefault(k, dict(piece=k[0], coat=k[1], fresh=k[2], at=[]))['at'].append(q['at'])
        d['rubble'] = list(rows.values()); hangs = sum(q['air'] > 0.01 for f in every for q in f); json.dump(d, open(a.out, 'w')); return print('%d stones added in %d heaps, %d of them touch nothing, %s' % (sum(map(len, every)), len(every), hangs, a.out))
    S = [q for f in every for q in f]; X = np.array([q['xy'] for q in S]); big = X[[q['size'] > 0.3 for q in S]]; lo, hi = X.min(0) - 6, X.max(0) + 6; near = cKDTree(X); G = np.stack(np.meshgrid(*[np.arange(lo[i], hi[i], 0.5) for i in (0, 1)]), -1).reshape(-1, 2); z = sand(G[:, 0], G[:, 1]); wet = np.ones(len(G), bool); close = np.zeros(len(G), bool)
    for s in stones: A = np.array(s['at']).reshape(3, 4); q = R[s['piece']].far(np.c_[G, z + 0.3], A[:, :3], A[:, 3]); wet &= q > 0; close |= (np.linalg.norm(G - (R[s['piece']].body @ A[:, :3].T + A[:, 3])[:, None, :2][::40].reshape(-1, 1, 2), axis=2).min(0) < 14)
    ground = wet & close; crowd = near.query(X, 2)[0][:, 1].mean() / (0.5 / math.sqrt(len(X) / (0.25 * ground.sum()))); bare = 1 - sum(math.pi * q['r'] ** 2 for q in S) / (0.25 * ground.sum()); bare_near = (near.query(G[ground])[0] > 0.9).mean(); reach = max(np.linalg.norm(q['xy'] - q['x']) / q['H'] for q in S); sunk = [q['sunk'] for q in S if not q['lean']]; leans = np.mean([q['lean'] for q in S]); hangs = sum(q['air'] > 0.01 for q in S)
    for n, v, ok in (('farthest from under its source, in heights of its fall', reach, reach <= CHECKS['reach']), ('least and most sunk', '%.2f to %.2f' % (min(sunk), max(sunk)), min(sunk) > CHECKS['sunk'][0] - 0.005 and max(sunk) < CHECKS['sunk'][1] + 0.005), ('clumped (1 = strewn by chance)', crowd, crowd < CHECKS['crowd']), ('ground round the rocks with no stone within .9 m', bare_near, bare_near > CHECKS['open']), ('share that lies on or against another stone', leans, CHECKS['leans'][0] <= leans <= CHECKS['leans'][1]), ('stones that touch nothing', '%d' % hangs, hangs <= CHECKS['hangs'])): print('  %-58s %s  %s' % (n, v if isinstance(v, str) else '%.2f' % v, 'ok' if ok else 'MISSED'))
    rows = {}; [rows.setdefault((q['piece'], q['coat'], int(q['young'])), []).append(q['at']) for q in S]; d['rubble'] = [{'piece': p, 'coat': c, 'fresh': 1 if y else WORN, 'at': v} for (p, c, y), v in sorted(rows.items())]; d['falls'] = [{'middle': [round(float(v), 2) for v in (*np.mean([q['xy'] for q in f[:6]], axis=0), float(sand(f[0]['xy'][:1], f[0]['xy'][1:])[0]) + 0.3)], 'from': [round(float(v), 2) for v in f[0]['src']], 'eye': view(f, all_rocks, sand), 'high': round(float(f[0]['high']), 1), 'stones': len(f), 'young': bool(f[0]['young']), 'largest': round(f[0]['size'], 2)} for f in every]; json.dump(d, open(a.out, 'w')); print('%d stones in %d falls, %s' % (len(S), len(every), a.out))


if __name__ == '__main__': main()

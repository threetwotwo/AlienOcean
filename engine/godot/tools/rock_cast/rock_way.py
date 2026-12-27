#!/usr/bin/env python3
"""rock_way.py 0.4.0 (rock cast, 27 Dec 2026): lays the cast along a way, so that rock leads her from one place to the next.

Gary, 26 Dec: "We need some rock assets too. Helps to ground the scene as well as guide the player from point to point."
What leads a swimmer is not an arrow but a next thing to swim to (plans/open_world_map/WHITE_SPACE.md: empty but aimed). So a way is written as a sentence of five words:
  MARK   a landmark on the outside of a bend, so it stands ahead of her as she comes, on the shoulder of the ground where it rises over her own height: beds that come out of the sand, two or three stones left standing on them that lean the way she should go, and what broke off round about. Out of three pieces every landmark gets an outline of its own (outcrop(), measured in PASS).
  BANK   (asked for in the place record) a ledge by itself: the bed the landmarks stand on shows there again. It carries what grows.
  RIDGE  a long low back far off to the side, running with the way: the lines meet where she is going.
  GATE   two landmarks at the end, one each side. What lies between them is the next place.
  REST   everything else: bare sand. At least half the way.
Rock that is still in place lies along the ground, as beds do; only what has fallen lies on any side. One rock serves many times, and the guard holds two copies in one view at least 60 degrees apart AS SHE SEES THEM (the bearing between them counts as a turn too) and never quite a half turn. The mirrored rock counts as another one.

usage: rock_way.py <place.json> <level folder (profile.json, ground.b64)> <pieces folder> <out.json> [--seed 1]
  place.json: {"way": name in the profile's "ways", or [[x, y, z, free, free], ...], "dip": bearing the beds rise toward (deg), "coat", "marks": [m along the way, ...] (left out: looked for), "sides": [1 = left, -1, ...] (left out: the outside of the bend), "banks", "ridges": [[m along, side, out], ...] more of them, "gate": true}
Writes {"stones": rows for the level's scene.json, "check": the numbers}. The numbers it must meet stand in PASS below; it says so when one is missed.
"""
import argparse, json, math, os, sys
import numba
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from finish_head import read_glb
from stone_own import Sand
FIN, LOOSE, LEDGES, RIDGE = 'v8_head_cast_fin2', ('v8_head_cast_one', 'v8_head_cast_two'), ('v8_head_ledge_a2', 'v8_head_ledge_b2'), 'v8_head_ridge_a2'
# Landmarks, see outcrop(): what rises out of the bed, the lead first: (piece, height, ahead, toward the way: in shares of the landmark's height; turned from straight ahead, None = any side up; share under the ground)
KINDS = [[(FIN, 1.0, 0, 0, 0.25, 0.32), (FIN, 0.62, 0.16, 0.24, -0.35, 0.34)],                                                        # two blades
         [(FIN, 1.0, 0, 0, 0.9, 0.32), (FIN, 0.74, -0.30, 0.12, 0.7, 0.34), (FIN, 0.46, -0.54, 0.20, 1.1, 0.36)],                        # a row of teeth, rising ahead
         [(FIN, 1.0, 0, 0, -0.5, 0.34), (LOOSE[1], 0.52, -0.16, 0.30, None, 0.46), (LOOSE[0], 0.36, 0.26, 0.26, None, 0.48)],            # a blade out of a boulder heap
         [(FIN, 0.96, 0.10, 0.26, 0.5, 0.34), (LOOSE[1], 0.62, 0, -0.14, None, 0.46)],                                                   # a heap with its crest at one end
         [(LOOSE[0], 0.72, 0, 0, None, 0.46), (LOOSE[1], 0.52, -0.22, 0.40, None, 0.46), (LOOSE[0], 0.34, 0.40, -0.30, None, 0.46)]]      # a broad worn hump: for a door, it is too low to be swum to from afar
PASS = {'next landmark in her picture, share of the way': (0.95, 1), 'open water or far ground behind its top': (0.90, 1), 'two copies in one view, least turn apart (deg)': (60, 1), 'nearest to a half turn (deg)': (10, 1), 'bare way (no rock but broken pieces within 8 m)': (0.45, 1), 'longest busy stretch (s)': (10, -1), 'rock to the middle of the way (m)': (1.6, 1), 'hangs free below, the worst landmark, seen from above': (0.03, -1), 'two landmarks, how alike their outlines': (0.78, -1)}
FREE = 0.05, 0.12      # the share of one stone that may hang free, a leaning tall one: with open water under its lower side a stone on a hillside floats
BED, RUBBLE = 0.38, 7      # how far a landmark's middle lies behind the place where the ground carries it, in shares of its height; broken pieces round it
WIDEST = 1.15      # no piece of a landmark is longer than this share of its height, lying down or not: a block that lies flat grew into a hill
LEAN = math.pi / 2      # the fin's own frame leans to -y: turned by this it leans ahead
SPEED = 3.4      # m/s, her cruise (plans/open_world_map/ROUTE_RHYTHM.md)


def Rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]])
def Rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def apart(A, B): return math.degrees(math.acos(max(-1, min(1, (np.trace(A.T @ B) - 1) / 2))))
def any_side(rng): q = rng.normal(size=4); w, x, y, z = q / np.linalg.norm(q); return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Way:
    def __init__(s, pts):
        s.P = np.array(pts, float); s.L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(s.P[:, :2], axis=0), axis=1))]; s.len = s.L[-1]
    def at(s, m): return np.array([np.interp(m, s.L, s.P[:, k]) for k in range(s.P.shape[1])])
    def dir(s, m, span=6.0): d = s.at(min(m + span, s.len))[:2] - s.at(max(m - span, 0))[:2]; return d / np.linalg.norm(d)
    def bend(s, m): a, b = s.dir(m - 8, 5) if m > 8 else s.dir(m), s.dir(min(m + 8, s.len), 5); return a[0] * b[1] - a[1] * b[0]      # > 0: turns left


class Cast:
    def __init__(s, folder): s.d = folder; s.m = {}
    def V(s, n):
        if n not in s.m: v, f = read_glb(os.path.join(s.d, n + '.glb'))[:2]; s.m[n] = v.astype(float)[::7], v.astype(float), f
        return s.m[n][0]
    def shell(s, n): s.V(n); return s.m[n][1:]


@numba.njit(cache=True)
def lay_down(P, F, x0, y0, c, lo, hi):      # the lowest and the highest rock over every cell of the ground
    for t in range(len(F)):
        a, b, d = P[F[t, 0]], P[F[t, 1]], P[F[t, 2]]; det = (b[1] - d[1]) * (a[0] - d[0]) + (d[0] - b[0]) * (a[1] - d[1])
        if abs(det) < 1e-12: continue
        for i in range(max(int((min(a[0], b[0], d[0]) - x0) / c), 0), min(int((max(a[0], b[0], d[0]) - x0) / c) + 2, lo.shape[1])):
            for j in range(max(int((min(a[1], b[1], d[1]) - y0) / c), 0), min(int((max(a[1], b[1], d[1]) - y0) / c) + 2, lo.shape[0])):
                x, y = x0 + i * c, y0 + j * c; u = ((b[1] - d[1]) * (x - d[0]) + (d[0] - b[0]) * (y - d[1])) / det; v = ((d[1] - a[1]) * (x - d[0]) + (a[0] - d[0]) * (y - d[1])) / det
                if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6: z = u * a[2] + v * b[2] + (1 - u - v) * d[2]; lo[j, i] = min(lo[j, i], z); hi[j, i] = max(hi[j, i], z)


def over(sand, shells, c=0.1):
    """Rock over the sand, cell by cell: how high its underside and its top lie over the ground there."""
    a = np.min([P[:, :2].min(0) for P, _ in shells], 0) - c; n = ((np.max([P[:, :2].max(0) for P, _ in shells], 0) - a) / c).astype(int) + 2; lo, hi = np.full((n[1], n[0]), 99.0), np.full((n[1], n[0]), -99.0)
    for P, F in shells: lay_down(P, F, a[0], a[1], c, lo, hi)
    k = hi > -99; y, x = np.nonzero(k); g = sand(a[0] + x * c, a[1] + y * c); return lo[k] - g, hi[k] - g
def hangs(lo, hi): v = hi > 0.02; return float((lo[v] > 0.05).mean()) if v.any() else 0.0      # the share of a rock, seen from above, with open water between it and the sand
def settle(sand, shell, M, at, most, deepest):
    """Lets a stone down until no more than `most` of it hangs free, by `deepest` at the most."""
    lo, hi = over(sand, [(shell[0] @ M.T + at, shell[1])]); D = np.arange(0, deepest + 0.01, 0.05); k = [hangs(lo - d, hi - d) for d in D]; return D[next((i for i, v in enumerate(k) if v <= most), int(np.argmin(k)))]


def seat(sand, V, at, line, spare):
    """How high a stone lies when all of it that is under `line` is under the sand on EVERY side (but for the share `spare`). Seated by its middle alone, a stone on a hillside hung free below."""
    v = V[V[:, 2] < line]; return float(np.quantile(sand(v[:, 0] + at[0], v[:, 1] + at[1]) - np.maximum(v[:, 2], line - 0.05), spare))


def rim(sand, V0, V, at):      # a bed lies by its own sand line (height 0 in its file), tilted as it is: half of that line and more under the sand, the rest open as broken beds are
    k = np.abs(V0[:, 2]) < 0.05; return float(np.quantile(sand(V[k, 0] + at[0], V[k, 1] + at[1]) - V[k, 2], 0.6))


def lay(way, sand, cast, q, seed):
    rng = np.random.default_rng(seed); S = []; coat = q.get('coat', 'earth'); dip = math.radians(q.get('dip', 0)); side = 0
    h = lambda x, y: float(sand(np.array(x), np.array(y)))
    def put(piece, xy, R, scale, sink, role, loose, flip=False):
        M = R @ np.diag([-1 if flip else 1, 1, 1]) * scale; V = cast.V(piece) @ M.T; low, top = V[:, 2].min(), V[:, 2].max(); z = seat(sand, V, xy, low + sink * (top - low), 0.03) if loose else rim(sand, cast.V(piece), V, xy) - sink
        if role != 'fallen': z -= settle(sand, cast.shell(piece), M, np.array([*xy, z]), FREE[piece == FIN], 0.3 * (top - low))
        S.append(dict(piece=piece, M=M, R=R, at=np.array([*xy, z]), role=role, loose=loose, flip=flip, r=float(np.abs(V[:, :2]).max()), top=z + top, low=z + low, coat=coat)); return S[-1]
    def off(m, sd, out): p, d = way.at(m), way.dir(m); return p[:2] + out * sd * np.array([-d[1], d[0]])
    def stand(m, sd, tall):
        """How far out a tall rock stands: the first place from the way's edge where it rises over her own height, so that she sees it against the water. That is the shoulder of a valley, where rock crops out of the sand in the sea too; the floor stays bare."""
        p = way.at(m); O = np.arange(max(3.6, 0.72 * p[3]) + 0.9, 14.6, 0.5); T = np.array([h(*off(m, sd, o)) + tall - p[2] for o in O]); k = np.argmax(T > 1.3) if (T > 1.3).any() else int(T.argmax()); return O[k], T[k]
    def in_place(piece, m, sd, out, role, scale, sink, far=5.0):      # rock that still lies where it grew: along the way within a hand, its beds rising as all beds of the place do, on the evenest ground near by, lying along it: a hillside of rock is the upper face of its beds. Tilted by 12 degrees at most, as they were first, their lower edges hung a metre over the sand
        r = 0.42 * cast.V(piece)[:, :2].max() * 2 * scale; g = np.array([(x * r, y * r) for x in (-1, -.5, 0, .5, 1) for y in (-1, -.5, 0, .5, 1) if x * x + y * y < 1.3]); best = None
        for dm in np.arange(-far, far + 0.1, 1.0):
            for do in np.arange(-0.3 * far, 0.8 * far + 0.1, 0.5):
                c = off(min(max(m + dm, 1), way.len - 1), sd, out + do); z = sand(*(c + g).T); k, res, *_ = np.linalg.lstsq(np.c_[g, np.ones(len(g))], z, rcond=None); cost = np.abs(z - np.c_[g, np.ones(len(g))] @ k).max() + 0.6 * max(math.hypot(k[0], k[1]) - 0.35, 0) + 0.008 * (abs(dm) + 2 * abs(do))
                if best is None or cost < best[0]: best = (cost, m + dm, c, k)
        _, m, c, k = best; d = way.dir(m); y = math.atan2(d[1], d[0]) + sd * math.pi / 2 + rng.uniform(-0.2, 0.2); t = min(math.hypot(k[0], k[1]), 0.7); u = np.array([-k[0], -k[1], 0]) * (t / max(math.hypot(k[0], k[1]), 1e-6)) + [0, 0, 1]; u /= np.linalg.norm(u); v = np.array([0, 0, 1.0]); w = np.cross(v, u); K = np.array([[0, -w[2], w[1]], [w[2], 0, -w[0]], [-w[1], w[0], 0]]); T = np.eye(3) + K + K @ K / (1 + v @ u)
        return put(piece, c, T @ Rz(y + (math.pi if math.cos(y - dip) < 0 else 0)), scale, sink, role, False)
    def outcrop(m, sd, high, kind, role, flip):
        """A landmark, built as the sea makes one: beds of rock come out of the sand (two ledges, one on the other, tilted with the ground), what was hard is left standing on them, and what broke off lies round about, smaller the farther off.
        So no tall stone meets the sand, and out of the same few pieces every place gets an outline of its own. One tall stone alone, turned about its upright axis, is found again at once (blind looks at the first pictures, 27 Dec: "the same leaning spire recurs", then, with one block beside each, "the same recipe repeats"). What leans, leans the way she should go."""
        go = way.dir(min(m + 6, way.len)); yaw = math.atan2(go[1], go[0]); u = np.array([math.cos(yaw), math.sin(yaw)]); side = -sd * np.array([-u[1], u[0]]); c, k = math.cos(0.16), math.sin(0.16); out = stand(m, sd, high)[0] + BED * high
        n0 = len(S); lower = in_place(LEDGES[1], m, sd, out, 'bed', 0.29 * high * rng.uniform(0.95, 1.08), 0.06, 2.0); up = lower['R'][:, 2]; w = 0.27 * high * rng.uniform(0.9, 1.1); T = lower['R'] @ Rz(rng.uniform(1.0, 2.2)); at = lower['at'] + 0.10 * high * np.array([*(rng.uniform(-1, 1) * u - side), 0]); V = cast.V(LEDGES[0]) @ T.T * w; at = at + up * 0.07 * high; at[2] -= settle(sand, cast.shell(LEDGES[0]), T * w, at, FREE[0], 0.12 * high)
        S.append(dict(piece=LEDGES[0], M=T * w, R=T, at=at, role='bed', loose=False, flip=False, r=float(np.abs(V[:, :2]).max()), top=float(at[2] + V[:, 2].max()), low=float(at[2]), coat=coat)); first = None
        for piece, part, ahead, near, turn, sink in kind:
            R = any_side(rng) if turn is None else Rz(yaw) @ np.array([[c, 0, k], [0, 1, 0], [-k, 0, c]]) @ Rz(LEAN + turn + rng.uniform(-0.2, 0.2)); xy = lower['at'][:2] + high * (ahead * u + near * side); sc = min(part * high / np.ptp((cast.V(piece) @ R.T)[:, 2]) / (1 - sink), WIDEST * high / np.ptp(cast.V(piece), axis=0).max()); f = put(piece, xy, R, sc, sink, 'mate' if first else role, True, flip)
            if piece == FIN: S.pop(); f = put(piece, xy, R, sc * min(max(part * high / (f['top'] - h(*xy)), 1.0), 1.4), sink, f['role'], True, flip)      # on a hillside it goes in deeper: grown so that it stands as high as asked
            f['sink'] = sink; first = first or f; flip = not flip
        for n in range(RUBBLE):      # what broke off
            sc = high * 0.075 * (n + 1.5) ** -0.45 * rng.uniform(0.8, 1.2); a = yaw + sd * -math.pi / 2 + rng.uniform(-1.9, 1.9); d = high * (0.36 + 0.07 * n * rng.uniform(0.6, 1.3)); put(LOOSE[n % 2], lower['at'][:2] + d * np.array([math.cos(a), math.sin(a)]), any_side(rng), sc, rng.uniform(0.45, 0.65), 'fallen', True)['loose'] = False
        for s in S[n0:]: s['of'] = n0      # one landmark
        first['top'] = max(s['top'] for s in S[n0:]); return first
    marks = q['marks']
    for i, m in enumerate(marks):      # a mark rises a fifth of the stretch it is seen across: 11 degrees of her view when it first counts; at half that it is one more stone (first look in the game)
        w = way.bend(m); first = -1 if w > 0.05 else 1 if w < -0.05 else -side or 1; s = 0.2 * (m - marks[i - 1] if i else 26) * rng.uniform(0.95, 1.12); reach = {sd: stand(m, sd, s) for sd in (1, -1)}
        side = first if reach[first][1] > 1.3 or reach[first][1] >= reach[-first][1] else -first      # the outside of the bend, where the ground carries it; two in a row on one side only if the ground says so
        if q.get('sides'): side = q['sides'][i]
        outcrop(m, side, s, KINDS[(i + seed) % 4], 'mark', i % 2 == 1)
    for m, sd, out in q.get('banks', []): in_place(LEDGES[len(S) % 2], m, sd, out, 'bank', rng.uniform(0.95, 1.12), 0.04)
    for m, sd, out in q.get('ridges', []): in_place(RIDGE, m, sd, out, 'ridge', rng.uniform(1.0, 1.2), 0.10)
    if q.get('gate'): e = way.len - q.get('gate_before', 5.0); outcrop(e, 1, 5.6, KINDS[4], 'gate', len(marks) % 2 == 1); outcrop(e - 2.0, -1, 4.2, KINDS[(len(marks) + seed) % 4], 'gate', len(marks) % 2 == 0)
    return S, marks


def seen(way, S, m, wide=50.0, far=34.0):      # the game's picture reaches 53 degrees to each side; past 36 m the water takes a stone
    p = way.at(m); d = way.dir(m); o = []
    for i, s in enumerate(S):
        v = s['at'][:2] - p[:2]; r = np.linalg.norm(v)
        if 1.0 < r < far and v @ d / r > math.cos(math.radians(wide)): o.append((i, math.atan2(v[1], v[0]), r))
    return o


def turns(way, S):
    """Every pair of loose copies that share a view: the least turn between them as she sees them, and the largest."""
    T = {}
    for m in np.arange(0, way.len, 2.0):
        o = [q for q in seen(way, S, m) if S[q[0]]['loose']]
        for a in range(len(o)):
            for b in range(a):
                i, j = o[b][0], o[a][0]
                if S[i]['piece'] == S[j]['piece'] and S[i]['flip'] == S[j]['flip']: t = apart(Rz(-o[b][1]) @ S[i]['R'], Rz(-o[a][1]) @ S[j]['R']); u = T.get((i, j), (180, 0)); T[i, j] = (min(u[0], t), max(u[1], t))
    return T
def outlines(way, S, cast):
    """How alike two landmarks look as she comes: their outlines from 13 m before each, brought to one height and laid over each other, the mirrored one too. 1 = the same; one stone seen twice .92 to .94, strangers .5 to .83."""
    G = []; L = []
    for s in S:
        if s['role'] in ('mark', 'gate'): G.append([s])
        elif s['role'] in ('mate', 'fallen', 'bed') and G: G[-1].append(s)
    for g in G:
        c = g[0]['at']; t = np.arange(0, way.len, 1.0); m = t[np.argmin([np.linalg.norm(way.at(k)[:2] - c[:2]) for k in t])]; e = way.at(max(m - 13, 0)); d = c[:2] - e[:2]; d /= np.linalg.norm(d); P = np.concatenate([cast.V(s['piece']) @ s['M'].T + s['at'] for s in g if s['role'] != 'bed']); x = (P[:, :2] - c[:2]) @ np.array([d[1], -d[0]]); top = P[:, 2].max(); low = top - (g[0]['top'] - g[0]['low']) * (1 - g[0]['sink']); q = (top - low) / 30; keep = P[:, 2] > low
        I = np.zeros((32, 80), bool); i = np.clip(((P[keep, 2] - low) / q).astype(int), 0, 31); j = np.clip((x[keep] / q + 40).astype(int), 0, 79); I[i, j] = True; I |= np.roll(I, 1, 0) | np.roll(I, 1, 1); L.append(I)
    f = lambda A, B: max((A & np.roll(B, k, 1)).sum() / max((A | np.roll(B, k, 1)).sum(), 1) for k in range(-14, 15)); return max([max(f(L[a], L[b]), f(L[a], L[b][:, ::-1])) for a in range(len(L)) for b in range(a)] or [0])
def fault(T): return {k: max(62 - lo, 0) + max(hi - 170, 0) for k, (lo, hi) in T.items() if lo < 62 or hi > 170}


def check(way, S, marks, sand, cast):
    step = np.arange(0, way.len, 1.0); M = [s for s in S if s['role'] in ('mark', 'gate')]; view = against = 0; busy = []; bare = 0; near = 9.0; t = np.array([way.at(m) for m in step]); G = [s for s in S]
    for m, p in zip(step, t):
        o = [i for i, _, r in seen(way, M, m, 46, 36)]; ok = []
        for i in o:      # is it hidden by the ground or by another rock?
            e = np.array([*M[i]['at'][:2], M[i]['top'] - 0.4]); L = p[None, :3] + np.linspace(0.05, 0.93, 30)[:, None] * (e - p[:3]); free = (sand(L[:, 0], L[:, 1]) < L[:, 2]).all() and not any(((np.linalg.norm(L[:, :2] - s['at'][:2], axis=1) < 0.7 * s['r']) & (L[:, 2] < s['top'])).any() for s in S if s.get('of', -1) != M[i]['of'])
            if free: r = np.linalg.norm(e[:2] - p[:2]); B = p[None, :3] + (1 + np.linspace(2, 15, 14)[:, None] / r) * (e - p[:3]); ok.append((sand(B[:, 0], B[:, 1]) < B[:, 2]).all())      # what lies behind it within 15 m is as dark and as near as it is
        view += bool(ok) or way.len - m < 10; against += any(ok) or way.len - m < 10
        d = min(np.linalg.norm(s['at'][:2] - p[:2]) - s['r'] for s in S if s['role'] not in ('ridge', 'fallen')); busy.append(d < 6.5); bare += d >= 6.5
        near = min(near, min(np.linalg.norm(s['at'][:2] - p[:2]) - 0.8 * s['r'] if s['top'] > p[2] - 0.9 else 9 for s in S))
    run = b = 0
    for x in busy: b = b + 1 if x else 0; run = max(run, b)
    T = turns(way, S) or {0: (180, 90)}; lo, half = min(v[0] for v in T.values()), 180 - max(v[1] for v in T.values()); n = len(step); return dict(zip(PASS, (view / n, against / max(view, 1), lo, half, bare / n, run / SPEED, near, max(hangs(*over(sand, [(cast.shell(s['piece'])[0] @ s['M'].T + s['at'], cast.shell(s['piece'])[1]) for s in S if s.get('of') == o])) for o in {s['of'] for s in S if 'of' in s}), outlines(way, S, cast))))


def one(way, sand, cast, q, seed):
    rng = np.random.default_rng(seed + 900); S, marks = lay(way, sand, cast, q, seed)
    def again(i):      # another side up, or the mirrored rock; its foot keeps its place
        s = dict(S[i]); sc = np.linalg.norm(s['M'][:, 0]); up = s['role'] in ('mark', 'gate') or s['piece'] == FIN; s['flip'] = rng.random() < 0.5; s['R'] = Rz(rng.uniform(-0.5, 0.5)) @ s['R'] if up else any_side(rng)      # a tall one keeps its lean
        s['M'] = s['R'] @ np.diag([-1 if s['flip'] else 1, 1, 1]) * sc; z = cast.V(s['piece']) @ s['M'].T; s['at'] = np.array([*s['at'][:2], seat(sand, z, s['at'], z[:, 2].min() + s.get('sink', 0.3) * np.ptp(z[:, 2]), 0.03)]); s['at'][2] -= settle(sand, cast.shell(s['piece']), s['M'], s['at'], FREE[s['piece'] == FIN], 0.3 * np.ptp(z[:, 2])) if s['role'] != 'fallen' else 0; s['top'], s['low'] = s['at'][2] + z[:, 2].max(), s['at'][2] + z[:, 2].min(); return s
    F = fault(turns(way, S)); k = 0
    while F and k < 60:      # the guard: one of the worst pair is laid again, and stays so if that helps
        i = max(F, key=F.get)[rng.integers(2)]; old, S[i] = S[i], again(i); G = fault(turns(way, S)); k += 1
        if sum(G.values()) < sum(F.values()): F = G
        else: S[i] = old
    c = check(way, S, marks, sand, cast); return S, marks, c, sum(min((c[n] - w) * g / max(abs(w), 1e-6), 0.05) for n, (w, g) in PASS.items())


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('place', 'level', 'pieces', 'out')]; ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tries', type=int, default=60); a = ap.parse_args(); q = json.load(open(a.place)); prof = json.load(open(os.path.join(a.level, 'profile.json'))); way = Way(prof['ways'][q['way']] if isinstance(q['way'], str) else q['way']); sand = Sand(a.level); cast = Cast(a.pieces); best = None; rng = np.random.default_rng(a.seed)
    for t in range(1 if q.get('marks') else a.tries):      # where the marks stand is looked for, not guessed: the try that comes nearest to the pass numbers wins
        r = dict(q) if q.get('marks') else {**q, 'marks': [float(m) for m in np.arange(rng.uniform(13, 24), way.len - 18, rng.uniform(24, 30))]}; got = one(way, sand, cast, r, a.seed + t)
        if best is None or got[3] > best[3]: best = got
    S, marks, c, _ = best; print('%s: %.0f m, %d stones (%s), marks at %s m' % (a.place, way.len, len(S), ', '.join('%d %s' % (sum(s['piece'] == p for s in S), p[8:]) for p in dict.fromkeys(s['piece'] for s in S)), [round(m) for m in marks]))
    for n, v in c.items(): w, sg = PASS[n]; print('  %-52s %6.2f  %s %s' % (n, v, 'at least' if sg > 0 else 'at most', w) + ('' if (v - w) * sg >= 0 else '   MISSED'))
    json.dump({'stones': [{'piece': s['piece'], 'at': [round(float(v), 5) for v in np.c_[s['M'], s['at']].reshape(-1)], 'coat': s['coat'], 'role': s['role']} for s in S], 'check': {k: round(float(v), 3) for k, v in c.items()}, 'marks': [round(float(m), 1) for m in marks]}, open(a.out, 'w'), indent=1)


if __name__ == '__main__': main()

#!/usr/bin/env python3
"""rock_way.py 0.2.0 (rock cast, 27 Dec 2026): lays the cast along a way, so that rock leads her from one place to the next.

Gary, 26 Dec: "We need some rock assets too. Helps to ground the scene as well as guide the player from point to point."
What leads a swimmer is not an arrow but a next thing to swim to (plans/open_world_map/WHITE_SPACE.md: empty but aimed). So a way is written as a sentence of five words:
  MARK   a tall fin on the outside of a bend, so it stands ahead of her as she comes, on the shoulder of the ground where it rises over her own height. It leans the way she should go (every other one mirrored, so two never look the same). A smaller block or two fell from it and lie at its foot.
  BANK   a ledge a few strokes before a mark: the bed the mark stands on shows there again. It carries what grows.
  RIDGE  a long low back far off to the side, running with the way: the lines meet where she is going.
  GATE   two standing stones at the end. What lies between them is the next place.
  REST   everything else: bare sand. At least half the way.
All rock of one place dips the same way, as beds do; only what has fallen lies on any side. One rock serves many times, and the guard holds two copies in one view at least 60 degrees apart AS SHE SEES THEM (the bearing between them counts as a turn too) and never quite a half turn. The mirrored rock counts as another one.

usage: rock_way.py <place.json> <level folder (profile.json, ground.b64)> <pieces folder> <out.json> [--seed 1]
  place.json: {"way": name in the profile's "ways", or [[x, y, z, free, free], ...], "dip": bearing the beds rise toward (deg), "coat", "marks": [m along the way, ...] (left out: looked for), "sides": [1 = left, -1, ...] (left out: the outside of the bend), "banks", "ridges": [[m along, side, out], ...] more of them, "gate": true}
Writes {"stones": rows for the level's scene.json, "check": the numbers}. The numbers it must meet stand in PASS below; it says so when one is missed.
"""
import argparse, json, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from finish_head import read_glb
from stone_own import Sand
FIN, TALL, LOOSE, LEDGES, RIDGE = 'v8_head_cast_fin2', 0.8 * 4.0, ('v8_head_cast_one', 'v8_head_cast_two'), ('v8_head_ledge_a2', 'v8_head_ledge_b2'), 'v8_head_ridge_a2'
PASS = {'next mark in view, share of the way': (0.95, 1), 'open water or far ground behind its top': (0.90, 1), 'two copies in one view, least turn apart (deg)': (60, 1), 'nearest to a half turn (deg)': (10, 1), 'bare way (no rock within 8 m)': (0.45, 1), 'longest busy stretch (s)': (10, -1), 'rock to the middle of the way (m)': (1.6, 1)}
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
        if n not in s.m: s.m[n] = read_glb(os.path.join(s.d, n + '.glb'))[0].astype(float)[::7]
        return s.m[n]


def lay(way, sand, cast, q, seed):
    rng = np.random.default_rng(seed); S = []; coat = q.get('coat', 'earth'); dip = math.radians(q.get('dip', 0)); side = 0
    h = lambda x, y: float(sand(np.array(x), np.array(y)))
    def put(piece, xy, R, scale, sink, role, loose, flip=False):
        M = R @ np.diag([-1 if flip else 1, 1, 1]) * scale; V = cast.V(piece) @ M.T; low, top = V[:, 2].min(), V[:, 2].max(); z = h(*xy) - (low + sink * (top - low)) if loose else h(*xy) - sink; S.append(dict(piece=piece, M=M, R=R, at=np.array([*xy, z]), role=role, loose=loose, flip=flip, r=float(np.abs(V[:, :2]).max()), top=z + top, coat=coat)); return S[-1]
    def off(m, sd, out): p, d = way.at(m), way.dir(m); return p[:2] + out * sd * np.array([-d[1], d[0]])
    def stand(m, sd, tall):
        """How far out a tall rock stands: the first place from the way's edge where it rises over her own height, so that she sees it against the water. That is the shoulder of a valley, where rock crops out of the sand in the sea too; the floor stays bare."""
        p = way.at(m); O = np.arange(max(3.6, 0.72 * p[3]) + 0.9, 14.6, 0.5); T = np.array([h(*off(m, sd, o)) + tall - p[2] for o in O]); k = np.argmax(T > 1.3) if (T > 1.3).any() else int(T.argmax()); return O[k], T[k]
    def in_place(piece, m, sd, out, role, scale, sink):      # rock that still lies where it grew: along the way within a hand, its beds rising as all beds of the place do, on the evenest ground near by, and tilted with it (12 degrees at most): on a slope or in a trough one edge hangs free and the other drowns
        r = 0.42 * cast.V(piece)[:, :2].max() * 2 * scale; g = np.array([(x * r, y * r) for x in (-1, -.5, 0, .5, 1) for y in (-1, -.5, 0, .5, 1) if x * x + y * y < 1.3]); best = None
        for dm in np.arange(-5, 5.1, 1.0):
            for do in np.arange(-1.5, 4.1, 0.5):
                c = off(min(max(m + dm, 1), way.len - 1), sd, out + do); z = sand(*(c + g).T); k, res, *_ = np.linalg.lstsq(np.c_[g, np.ones(len(g))], z, rcond=None); cost = np.abs(z - np.c_[g, np.ones(len(g))] @ k).max() + 0.6 * max(math.hypot(k[0], k[1]) - 0.12, 0) + 0.008 * (abs(dm) + 2 * abs(do))
                if best is None or cost < best[0]: best = (cost, m + dm, c, k)
        _, m, c, k = best; d = way.dir(m); y = math.atan2(d[1], d[0]) + sd * math.pi / 2 + rng.uniform(-0.2, 0.2); t = min(math.hypot(k[0], k[1]), 0.21); u = np.array([-k[0], -k[1], 0]) * (t / max(math.hypot(k[0], k[1]), 1e-6)) + [0, 0, 1]; u /= np.linalg.norm(u); v = np.array([0, 0, 1.0]); w = np.cross(v, u); K = np.array([[0, -w[2], w[1]], [w[2], 0, -w[0]], [-w[1], w[0], 0]]); T = np.eye(3) + K + K @ K / (1 + v @ u)
        return put(piece, c, T @ Rz(y + (math.pi if math.cos(y - dip) < 0 else 0)), scale, sink, role, False)
    def tall(m, sd, scale, turn, role, flip):      # the lean points the way, so two of them never differ by a half turn: every other one is the mirrored stone
        go = way.dir(min(m + 6, way.len)); yaw = math.atan2(go[1], go[0]); out, up = stand(m, sd, TALL * scale); c, k = math.cos(.16), math.sin(.16)
        return put(FIN, off(m, sd, out), Rz(yaw) @ np.array([[c, 0, k], [0, 1, 0], [-k, 0, c]]) @ Rz(turn), scale, 0.20, role, True, flip), out, yaw
    marks = q['marks']
    for i, m in enumerate(marks):      # a mark rises a fifth of the stretch it is seen across: 11 degrees of her view when it first counts; at half that it is one more stone (first look in the game)
        w = way.bend(m); first = -1 if w > 0.05 else 1 if w < -0.05 else -side or 1; s = 0.2 * (m - marks[i - 1] if i else 26) / TALL * rng.uniform(0.92, 1.1); reach = {sd: stand(m, sd, TALL * s) for sd in (1, -1)}
        side = first if reach[first][1] > 1.3 or reach[first][1] >= reach[-first][1] else -first      # the outside of the bend, where the ground carries it; two in a row on one side only if the ground says so
        if q.get('sides'): side = q['sides'][i]
        f, out, yaw = tall(m, side, s, LEAN + rng.uniform(-0.6, 0.6), 'mark', i % 2 == 1)
        for k, sc in enumerate((0.56, 0.31)[:1 + (i % 2)]):      # what fell from it, on the side of the way and a little ahead
            a = yaw - side * (0.75 + 1.0 * k + rng.uniform(-0.15, 0.15)); sc *= rng.uniform(0.92, 1.12) * s; put(LOOSE[(i + k) % 2], f['at'][:2] + (1.0 * s + 1.1 * sc) * np.array([math.cos(a), math.sin(a)]), any_side(rng), sc, rng.uniform(0.24, 0.40), 'fallen', True)
        if i % 3 != 1 or q.get('all_banks'): in_place(LEDGES[(i // 2) % 2], m - 4.2, side, max(out - 1.2, 0.72 * way.at(m)[3] + 2.4), 'bank', rng.uniform(0.95, 1.1), 0.04)      # the bed it stands on shows again a few strokes before it
    for m, sd, out in q.get('banks', []): in_place(LEDGES[len(S) % 2], m, sd, out, 'bank', rng.uniform(0.95, 1.12), 0.04)
    for m, sd, out in q.get('ridges', []): in_place(RIDGE, m, sd, out, 'ridge', rng.uniform(1.0, 1.2), 0.10)
    if q.get('gate'): tall(way.len - q.get('gate_before', 5.0), 1, 1.75, 0.35, 'gate', False); tall(way.len - q.get('gate_before', 5.0) - 2.0, -1, 1.35, 2.3, 'gate', True)      # both lean ahead and over the way: a door
    return S, marks


def seen(way, S, m, wide=50.0, far=34.0):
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
def fault(T): return {k: max(62 - lo, 0) + max(hi - 170, 0) for k, (lo, hi) in T.items() if lo < 62 or hi > 170}


def check(way, S, marks, sand):
    step = np.arange(0, way.len, 1.0); M = [s for s in S if s['role'] in ('mark', 'gate')]; view = against = 0; busy = []; bare = 0; near = 9.0; t = np.array([way.at(m) for m in step]); G = [s for s in S]
    for m, p in zip(step, t):
        o = [i for i, _, r in seen(way, M, m, 35, 36)]; ok = []
        for i in o:      # is it hidden by the ground or by another rock?
            e = np.array([*M[i]['at'][:2], M[i]['top'] - 0.4]); L = p[None, :3] + np.linspace(0.05, 0.93, 30)[:, None] * (e - p[:3]); free = (sand(L[:, 0], L[:, 1]) < L[:, 2]).all() and not any(((np.linalg.norm(L[:, :2] - s['at'][:2], axis=1) < 0.7 * s['r']) & (L[:, 2] < s['top'])).any() for s in S if s is not M[i])
            if free: r = np.linalg.norm(e[:2] - p[:2]); B = p[None, :3] + (1 + np.linspace(2, 15, 14)[:, None] / r) * (e - p[:3]); ok.append((sand(B[:, 0], B[:, 1]) < B[:, 2]).all())      # what lies behind it within 15 m is as dark and as near as it is
        view += bool(ok) or way.len - m < 10; against += any(ok) or way.len - m < 10
        d = min(np.linalg.norm(s['at'][:2] - p[:2]) - s['r'] for s in S if s['role'] != 'ridge'); busy.append(d < 6.5); bare += d >= 6.5
        near = min(near, min(np.linalg.norm(s['at'][:2] - p[:2]) - 0.8 * s['r'] if s['top'] > p[2] - 0.9 else 9 for s in S))
    run = b = 0
    for x in busy: b = b + 1 if x else 0; run = max(run, b)
    T = turns(way, S) or {0: (180, 90)}; lo, half = min(v[0] for v in T.values()), 180 - max(v[1] for v in T.values()); n = len(step); return dict(zip(PASS, (view / n, against / max(view, 1), lo, half, bare / n, run / SPEED, near)))


def one(way, sand, cast, q, seed):
    rng = np.random.default_rng(seed + 900); S, marks = lay(way, sand, cast, q, seed)
    def again(i):      # another side up, or the mirrored rock; its foot keeps its place
        s = dict(S[i]); sc = np.linalg.norm(s['M'][:, 0]); up = s['role'] in ('mark', 'gate'); s['flip'] = s['flip'] if s['role'] == 'gate' else rng.random() < 0.5; s['R'] = s['R'] @ Rz(rng.uniform(-0.5, 0.5)) if up else any_side(rng)      # a tall one keeps its lean
        s['M'] = s['R'] @ np.diag([-1 if s['flip'] else 1, 1, 1]) * sc; z = cast.V(s['piece']) @ s['M'].T; z0 = float(sand(np.array(s['at'][0]), np.array(s['at'][1]))); s['at'] = np.array([*s['at'][:2], z0 - (z[:, 2].min() + (0.20 if up else 0.3) * np.ptp(z[:, 2]))]); s['top'] = s['at'][2] + z[:, 2].max(); return s
    F = fault(turns(way, S)); k = 0
    while F and k < 60:      # the guard: one of the worst pair is laid again, and stays so if that helps
        i = max(F, key=F.get)[rng.integers(2)]; old, S[i] = S[i], again(i); G = fault(turns(way, S)); k += 1
        if sum(G.values()) < sum(F.values()): F = G
        else: S[i] = old
    c = check(way, S, marks, sand); return S, marks, c, sum(min((c[n] - w) * g / max(abs(w), 1e-6), 0.05) for n, (w, g) in PASS.items())


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('place', 'level', 'pieces', 'out')]; ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tries', type=int, default=60); a = ap.parse_args(); q = json.load(open(a.place)); prof = json.load(open(os.path.join(a.level, 'profile.json'))); way = Way(prof['ways'][q['way']] if isinstance(q['way'], str) else q['way']); sand = Sand(a.level); cast = Cast(a.pieces); best = None; rng = np.random.default_rng(a.seed)
    for t in range(1 if q.get('marks') else a.tries):      # where the marks stand is looked for, not guessed: the try that comes nearest to the pass numbers wins
        r = dict(q) if q.get('marks') else {**q, 'marks': [float(m) for m in np.arange(rng.uniform(13, 24), way.len - 18, rng.uniform(24, 30))]}; got = one(way, sand, cast, r, a.seed + t)
        if best is None or got[3] > best[3]: best = got
    S, marks, c, _ = best; print('%s: %.0f m, %d stones (%s), marks at %s m' % (a.place, way.len, len(S), ', '.join('%d %s' % (sum(s['piece'] == p for s in S), p[8:]) for p in dict.fromkeys(s['piece'] for s in S)), [round(m) for m in marks]))
    for n, v in c.items(): w, sg = PASS[n]; print('  %-52s %6.2f  %s %s' % (n, v, 'at least' if sg > 0 else 'at most', w) + ('' if (v - w) * sg >= 0 else '   MISSED'))
    json.dump({'stones': [{'piece': s['piece'], 'at': [round(float(v), 5) for v in np.c_[s['M'], s['at']].reshape(-1)], 'coat': s['coat'], 'role': s['role']} for s in S], 'check': {k: round(float(v), 3) for k, v in c.items()}, 'marks': [round(float(m), 1) for m in marks]}, open(a.out, 'w'), indent=1)


if __name__ == '__main__': main()

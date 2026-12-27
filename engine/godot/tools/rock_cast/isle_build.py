#!/usr/bin/env python3
"""isle_build.py 0.3.0 (rock cast, 27 Dec 2026): builds a place out of a few island rocks. Say what should stand where along a way; it finds which rock, which side up and how deep in the sand does it.

Gary, 26 Dec: "The rock I'm talking about is also almost like an island. Big. Reliefs. Buried." and "find ideal ones to use as building blocks for world building".
An island rock turned, tilted and sunk is another rock every time: what stands out of the sand is a few per cent of it, and never the same few. So a place is not modelled, it is asked for in words, and thousands of burials are tried for each:
  gate:m         the way itself runs through the rock at m metres: a roof over it, rock on both sides
  wall:m:left    a face over 3 m high beside the way, 2 to 6 m off, for as long as can be. Two of them facing each other are a lane
  peak:m:right   high and slender beside the way: what she swims toward
  roof:m:left    a roof over open water beside the way, to rest under
  bay:m:right    sand with rock round it, open to the way
  veil:m:left    a rock that stands between her and the next of these: it takes the goal out of sight for a while and gives it back when she is round it
  fork:m:left    the same rock in the middle of the way, and two ways round it that meet again behind it: the low one over the sand on the other side, the high one on this side, over its shoulder (HIGH m above the sand)
  A plus behind a word (fork:45:left+) pushes a second rock of another kind into the first: two rocks, one new outline (Gary, 27 Dec: "Could potentially use mesh blend to combine rocks")
WHAT LEADS HER (Gary, 27 Dec: "What makes a space truly interesting in the way it guides the player"): she sees a part of something, loses it, and finds it again closer. So at every stop the next goal must show (PEEK), then be gone for some metres (GONE), then stand before her (AGAIN). Where no veil or fork was asked for, it may stay in sight: that is the rest between two questions. The program counts that from her eye along the way and says where it fails.
Every burial leaves the way open (CLEAR), stays under the water's face (UNDER) and mostly in the sand (SHOWN). No rock comes up the same side twice in a place, and two burials may run into each other: where they meet no line shows (rock_field.py).

usage: isle_build.py <level folder> <pieces folder> <out.json> --pieces v8_head_isle_a,v8_head_isle_b --words "peak:24:right gate:50 wall:78:left wall:78:right" [--way out] [--coat earth] [--seed 1] [--tries 1500] [--free "106,60,4 112,66,6": circles that stay open (doors, places of arrival)] [--start earlier.json --keep "gate:50": these words stay as they were, the rest is tried again]
Each piece needs its block of distances beside it (rock_field.py). Writes {"stones": rows for the level's scene.json, "words": what each does, in numbers}. Then way_clay.py to look, sand_bank.py for the sand against it.
"""
import argparse, json, math, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, map_coordinates
from scipy.spatial import ConvexHull
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from rock_way import Rx, Rz, Way, Sand, any_side
REACH = 4.0      # m round a rock in which its distance is known: more than any CLEAR
HIGH = 6.0
FAR = 42.0      # m: how far a rock still stands out from the water behind it (measured in the calm garden, 27 Dec: .28 darker at 20 m, .11 at 40 m, so .10 at 42). The clay had shown the arch from 65 m; in the game nobody sees it from there
CLEAR = dict(veil=1.7, fork=1.5, gate=1.25, wall=1.9, peak=3.0, roof=2.0, bay=2.5)      # m from the middle of the way to rock, every way
UNDER, SHOWN, ENOUGH = 1.3, (0.10, 0.62), dict(veil=0.55, fork=0.85, gate=2.8, wall=0.75, peak=0.90, roof=0.60, bay=0.58)      # m under the surface; share of the rock over the sand; from this score on a word is said

JOINED = (0.12, 0.6)
PLAIN = 0.12      # a rock whose outline fills its own hull is a ball or a loaf (Gary, 27 Dec: "What makes rocks good"; our first answer: it reads at a glance)
LEAN = dict(veil=1.35, fork=1.5, gate=2.4, wall=1.35, peak=1.15, roof=2.2, bay=1.5)      # rock that comes out of the ground is widest at the ground: this much wider it may get higher up
HANG = dict(veil=0.12, fork=0.22, gate=0.42, wall=0.10, peak=0.12, roof=0.50, bay=0.14)      # and this share of it may stand over open water: more, and it is a stone set down on its belly
PEEK, GONE, AGAIN, LOST = 0.10, 5.0, 0.40, 0.08      # share of the next goal she sees from a stop at least; metres on the way there it is out of sight; share she sees 11 m before it; out of sight = less than this share of it shows


class Rock:
    """A piece as its block of distances: how far is any point from its skin (> 0 = in the water)."""
    def __init__(s, path, reach=REACH):
        b = open(path, 'rb').read(); h = np.frombuffer(b, '<f4', 8); n = h[4:7].astype(int); j = max(1, round(0.3 / h[3])) if reach else 1; s.c = float(h[3]) * j; s.reach = reach or float(h[7]); w = round(reach / s.c); s.lo = h[:3] - w * s.c; s.name = os.path.basename(path)[:-4]
        d = (np.frombuffer(b, np.uint8, offset=32).reshape(n[2], n[1], n[0]).transpose(2, 1, 0)[::j, ::j, ::j].astype(np.float32) / 127.5 - 1) * float(h[7]); s.d = np.pad(d, w, constant_values=s.reach)
        if reach: s.d = np.where(s.d < 0, s.d, np.maximum(s.d, distance_transform_edt(s.d > 0) * s.c - s.c / 2)).astype(np.float32)      # the file knows 1.5 m round the rock, the search needs more
        i = np.argwhere(s.d < 0); g = s.lo + i * s.c; s.body = np.stack([g[:, 0], -g[:, 2], g[:, 1]], 1)[:: max(1, len(g) // 6000)]      # (the file speaks the game's axes, the tools have Z up)
    def far(s, p, M, at): k = np.linalg.norm(M[:, 0]); q = (p - at) @ M / k ** 2; g = (np.stack([q[..., 0], q[..., 2], -q[..., 1]], -1) - s.lo) / s.c; return k * map_coordinates(s.d, np.moveaxis(g, -1, 0), order=1, mode='constant', cval=s.reach)


def outline(T, d):
    """How much the shape against the light says at one glance, 0 .. 1: seen along d, the share of its own hull that is water. A ball or a loaf has next to none of it (.05), a stair, a spur or an arch a quarter."""
    q = np.stack([T[:, 0] * -d[1] + T[:, 1] * d[0], T[:, 2]], 1); c = 0.5; g = np.unique(np.floor(q / c).astype(int), axis=0); k = np.concatenate([g + o for o in ([0, 0], [1, 0], [0, 1], [1, 1])]); return 1 - len(g) / ConvexHull(k).volume if len(g) > 12 else 0.0


class Sight:
    """What she sees of a goal on her way from the stop before it: rays from her eye, every 1.5 m, to points all over what stands of it out of the sand."""
    def __init__(s, way, sand, W, m0, m1, rng):
        T = W[W[:, 2] > sand(W[:, 0], W[:, 1]) + 0.3]; s.to = T[rng.choice(len(T), min(160, len(T)), replace=False)]; s.m = np.arange(m0, m1 - 5, 1.5); s.eye = np.array([way.at(k)[:3] + [0, 0, 0.6] for k in s.m]); u = np.array([way.dir(k) for k in s.m]); r = s.to[None] - s.eye[:, None]; l = np.linalg.norm(r[..., :2], axis=2); s.see = (r[..., 0] * u[:, None, 0] + r[..., 1] * u[:, None, 1]) / l > 0.64      # (ahead of her: 50 degrees to each side)
        t = np.linspace(0.03, 1, 44)[None, None, :, None]; L = np.linalg.norm(r, axis=2)[..., None]; s.ray = s.eye[:, None, None] + r[:, :, None] * t; s.on = (1 - t[..., 0]) * L > 1.6; s.goal = (s.m0, s.m1) = (m0, m1); s.see &= L[..., 0] < FAR; s.see &= ~((s.ray[..., 2] < sand(s.ray[..., 0].ravel(), s.ray[..., 1].ravel()).reshape(s.ray.shape[:3])) & s.on).any(2)
    def cut(s, k, M, at): i = np.flatnonzero(s.see); R = s.ray.reshape(-1, *s.ray.shape[2:])[i]; c = np.zeros(s.see.size, bool); c[i] = ((k.far(R, M, at) < 0) & s.on.reshape(-1, s.on.shape[2])[i]).any(1); return s.see & ~c.reshape(s.see.shape)
    def least(s, see): v = see.mean(1); k = int(GONE / 1.5); return float(np.convolve(v[2:], np.ones(k) / k, 'valid').min()) if len(v) > k + 2 else 1.0      # how much of it shows on the darkest stretch
    def read(s, see):      # -> seen at the stop, metres out of sight, seen 11 m before
        v = see.mean(1); gone = v < LOST; peek = v[s.m < s.m0 + 5].max(); after = np.flatnonzero(v >= PEEK); gone[: after[0] if len(after) else 0] = False; return float(peek), 1.5 * float(gone.sum()), float(v[np.argmin(np.abs(s.m - (s.m1 - 11)))])


class Place:
    """What is asked of every burial for one word: points where water must be, points where rock is wanted."""
    def __init__(s, way, sand, kind, m, side, high=None):
        s.kind, s.side, s.base = kind, side, None; t = np.arange(max(m - 34, 0), min(m + 34, way.len), 1.0); P = np.array([way.at(k)[:3] for k in t]); s.free = np.concatenate([P + [0, 0, h] for h in (-0.5, 0.2, 0.9)]); s.free = s.free if high is None else np.concatenate([s.free] + [np.array([high.at(k)[:3] for k in np.arange(max(m - 34, 0), min(m + 34, high.len), 1.0)]) + [0, 0, h] for h in (-0.5, 0.2, 0.9)]); s.p = way.at(m)[:3].copy(); s.d = np.array([*way.dir(m), 0.0]); s.n = np.array([-s.d[1], s.d[0], 0.0]) * (side or 1); s.sand = sand
        near = np.array([way.at(np.clip(m + k, 0, way.len))[:3] for k in np.arange(-7, 7.1, 1.0)]); dirs = [np.array([*way.dir(np.clip(m + k, 0, way.len)), 0.0]) for k in np.arange(-7, 7.1, 1.0)]; nn = np.array([[-d[1], d[0], 0] for d in dirs]) * (side or 1); o = np.arange(1.5, 6.1, 0.5)
        if kind == 'gate': a = near[4:11]; s.up = a[:, None] + np.arange(1.5, 8, 0.5)[None, :, None] * [0, 0, 1]; s.l = a[:, None] + o[None, :, None] * nn[4:11, None] + [0, 0, 0.4]; s.r = a[:, None] - o[None, :, None] * nn[4:11, None] + [0, 0, 0.4]
        if kind in ('wall', 'veil', 'fork'): g = near[:, None] + o[None, :, None] * nn[:, None]; s.l = g + [0, 0, 0.5]; s.r = g + [0, 0, 2.6]
        if kind in ('roof', 'bay'):
            q = s.p + s.n * (6.0 if kind == 'roof' else 8.5); a = np.arange(0, 2 * math.pi, math.pi / 8); s.q = np.array([[q[0] + r * math.cos(b), q[1] + r * math.sin(b), 0] for r in (0.0, 1.2, 2.2) for b in (a if r else a[:1])]); s.q[:, 2] = sand(s.q[:, 0], s.q[:, 1]) + 1.0; s.up = s.q[:, None] + np.arange(1.0, 5.6, 0.5)[None, :, None] * [0, 0, 1]
            r = np.arange(3.0, 9.1, 0.5); s.l = q + np.stack([np.cos(a)[:, None] * r, np.sin(a)[:, None] * r, 0 * a[:, None] * r], -1); s.l[..., 2] = sand(s.l[..., 0].ravel(), s.l[..., 1].ravel()).reshape(s.l.shape[:2]) + 1.7
    def score(s, k, M, at, W):
        z = s.sand(W[:, 0], W[:, 1]); out = W[:, 2] > z; share = out.mean()
        if not SHOWN[0] < share < SHOWN[1] or W[:, 2].max() > -UNDER + 1e-3: return 0.0
        T, h = W[out], (W[:, 2] - z)[out]; A = np.bincount((h / 0.8).astype(int)); A = A[: max(1, np.count_nonzero(A > 0.04 * A.max()))]; lean = (A / np.minimum.accumulate(A)).max(); far = (np.abs((T[:, :2] - s.p[:2]) @ s.d[:2]) > 11).mean()      # how much wider it gets on its way up (a head on a neck, a mushroom); how much of it stands in the quiet stretches before and after
        if lean > LEAN[s.kind]: return 0.0
        F = T[::3].copy(); F[:, 2] += 0.3 - h[::3]
        if (k.far(F, M, at) > 0).mean() > HANG[s.kind]: return 0.0
        if s.base is not None:      # grown into the rock that stands here already: a third of it, give or take, is inside the other
            b, inn = s.base, s.base[0].far(T, *s.base[1:3]) < 0
            if not JOINED[0] < inn.mean() < JOINED[1]: return 0.0
            T = np.concatenate([T[~inn], b[3]])
        v = s.does(k, M, at, T, h, share); return v * (1 - 0.6 * far) * (0.5 + 0.5 * np.clip((outline(T, s.d) - 0.08) / PLAIN, 0, 1)) if v > 0 else 0.0
    def hides(s, q, v): p, g, a = q.read(v); return min(p / PEEK, 1) * min(a / AGAIN, 1) * (0.6 * (1 - q.least(v)) ** 2 + 0.4 * min(g / GONE, 1))
    def does(s, k, M, at, T, h, share):
        hit = lambda A: (k.far(A, M, at) < 0).any(1)
        if s.kind == 'gate': return 1.6 * min(hit(s.up).mean() / 0.55, 1) + 0.7 * min(hit(s.l).mean() / 0.5, 1) + 0.7 * min(hit(s.r).mean() / 0.5, 1) - 0.5 * max(share - 0.45, 0)
        if s.kind == 'wall': return float((hit(s.l) & hit(s.r)).mean())
        if s.kind == 'peak': top = T[T[:, 2] > T[:, 2].max() - 2.0]; wide = np.ptp(top[:, :2], axis=0).max(); o = top[:, :2].mean(0) - s.p[:2]; return 0.0 if o @ s.n[:2] < 3 or np.linalg.norm(o) > 17 else min(h.max() / 8, 1) * np.clip(1.4 - wide / 10, 0, 1)
        if s.kind == 'roof': return float((hit(s.up) & (k.far(s.q, M, at) > 0.3)).mean())
        if s.kind in ('veil', 'fork'): return min(s.hides(q, q.cut(k, M, at)) for q in s.sights)
        return float(hit(s.l).mean() / 0.75) * float((k.far(s.q, M, at) > 0.3).mean() > 0.95)


def bent(way, sand, words, high=False):
    """A straight lane shows everything at once. Where a veil stands the way swings round it, as water and animals do, 2 m over the sand; the high way passes a fork's rock on its other side, over its shoulder."""
    t = np.arange(0, way.len, 1.0); P = np.array([way.at(k)[:3] for k in t]); up = 2.0 + 0 * t
    for _, k, m, side in words:
        if k not in ('veil', 'fork'): continue      # (a joined rock is twice as wide: its two words, + and ++, each push the way out once)
        d = way.dir(m); b = np.exp(-((t - m) / 8.0) ** 2); o = high and k == 'fork'; P[:, :2] += (side * (5.0 if o else -5.5) * b)[:, None] * np.array([-d[1], d[0]]); up += (HIGH - 2.0) * b * o
    P[:, 2] = np.maximum(P[:, 2], sand(P[:, 0], P[:, 1]) + up); P[:, 2] = np.minimum(P[:, 2], -2.2); return Way(P)


def turns(way, m, room=20.0):
    t = np.arange(max(m - room, 0), min(m + room, way.len) - 6, 0.5); a = np.array([way.dir(k) for k in t]); b = np.array([way.dir(k + 6) for k in t]); z = np.array([way.at(k)[2] for k in t]); return np.degrees(np.arccos(np.clip((a * b).sum(1), -1, 1))).max(), z.max() - z[0]


def settle(way, sand, put, m, side, room=17.0):
    """The low way round a veil or a fork, once its rock stands: as water would run, by the low ground and close round the rock's foot. (Swung out by a fixed 11 m it climbed the sand bank beside it: map thread, 27 Dec.)"""
    from skimage.graph import route_through_array; from scipy.ndimage import gaussian_filter1d
    c, m0, m1 = 0.4, max(m - room, 0.5), min(m + room, way.len - 0.5); a, b = way.at(m0)[:3], way.at(m1)[:3]; lo = np.minimum(a, b)[:2] - 14; n = np.ceil((np.maximum(a, b)[:2] + 14 - lo) / c).astype(int); g = lo + (np.stack(np.meshgrid(*map(np.arange, n), indexing='ij'), -1) + 0.5) * c; q = g.reshape(-1, 2); z = sand(q[:, 0], q[:, 1])
    clear = lambda x, h: np.min([k.far(np.c_[x, h + u], M, at) for k, M, at, _ in put for u in (1.4, 2.0, 2.7, 3.2)], axis=0)
    d = clear(q, z); t = np.clip(((q - a[:2]) @ (b - a)[:2]) / ((b - a)[:2] ** 2).sum(), 0, 1); up = np.maximum(z - (a[2] + t * (b - a)[2] - 2.0), -1.5); cost = 1 + 1.2 * np.maximum(up + 0.5, 0) ** 1.5 + 1.5 * np.maximum(CLEAR['fork'] + 1.2 - d, 0); cost[d < CLEAR['fork'] + 0.15] = 1e4
    W = np.concatenate([(k.body @ M.T + at) for k, M, at, w in put if w == m]); W = W[W[:, 2] > sand(W[:, 0], W[:, 1])]; e = way.dir(m); f = np.array([-e[1], e[0]]) * side; v = q - W[:, :2].mean(0); cost[(v @ f > 0) & (np.abs(v @ np.array(e)) < 1.0)] = 1e4      # not round its other side: that is the high way
    path, _ = route_through_array(cost.reshape(n), *[tuple(((x[:2] - lo) / c).astype(int)) for x in (a, b)]); X = lo + (np.array(path) + 0.5) * c; X = np.concatenate([[way.at(k)[:2] for k in np.arange(max(m0 - 8, 0), m0, c)], X, [way.at(k)[:2] for k in np.arange(m1, min(m1 + 8, way.len), c)]])
    for u in (3.0, 2.4, 1.8, 1.2):      # as calm a curve as leaves the way open
        Y = gaussian_filter1d(X, u / c, axis=0, mode='nearest'); Y[0], Y[-1] = X[0], X[-1]
        if clear(Y, sand(Y[:, 0], Y[:, 1])).min() >= CLEAR['fork'] - 0.05: break
    i = lambda k: np.array([way.at(j)[:2] for j in k]).reshape(-1, 2); Y = np.concatenate([i(np.arange(0, max(m0 - 8, 0), c)), Y, i(np.arange(min(m1 + 8, way.len), way.len, c))]); h = np.array([way.at(k)[2] for k in np.arange(0, way.len, 0.5)]); H = np.array([way.at(k)[:2] for k in np.arange(0, way.len, 0.5)]); far = np.array([np.argmin(((H - y) ** 2).sum(1)) for y in Y]); mid = np.array([np.exp(-((0.5 * j - m) / 12) ** 4) for j in far]); g = sand(Y[:, 0], Y[:, 1]) + 2.0; Z = np.minimum(np.maximum(g, h[far] * (1 - mid) + g * mid), -2.2); Z = np.maximum(gaussian_filter1d(Z, 2.0 / c, mode='nearest'), g - 0.4); P = np.c_[Y, Z][::2]; new = Way(np.vstack([P, np.r_[Y[-1], Z[-1]]])); return new, new.len - way.len


def say(rocks, pl, rng, tries, used):
    """Turns a rock any side up, sinks it until its top stands at a drawn height, slides it toward the way until it just leaves the way open, and asks what it does there."""
    best = (0.0,); deepest = -UNDER - float(pl.sand(np.array(pl.p[0]), np.array(pl.p[1])))
    for t in range(tries):
        if t < 0.65 * tries or best[0] == 0: k = rocks[rng.integers(len(rocks))]; R = any_side(rng); flip = rng.random() < 0.5; s = rng.uniform(0.6, 1.0); along = rng.uniform(-12, 12); top = rng.uniform(0.35, 1.0) * deepest
        else: k, R0, flip, s0, along0, top0 = best[1:7]; a = 0.12; R = Rz(rng.normal(0, a)) @ Rx(rng.normal(0, a)) @ R0; s = np.clip(s0 + rng.normal(0, 0.04), 0.6, 1.0); along = along0 + rng.normal(0, 1.0); top = np.clip(top0 + rng.normal(0, 0.4), 2.0, deepest)      # the last third searches round the best one
        if any(k.name == n and np.degrees(np.arccos(np.clip(abs(R[2] @ u), 0, 1))) < 35 for n, u in used): continue      # the side that is up here was up before
        M = R @ np.diag([-1 if flip else 1, 1, 1.0]) * s; base = k.body @ M.T; mid = (base.max(0) + base.min(0)) / 2; o = np.arange(-11, 11.1, 1.0) if pl.kind == 'gate' else np.arange(2, 40, 1.0)
        at = pl.p[None] + pl.n * o[:, None] + pl.d * along - [*mid[:2], 0]; at[:, 2] = -UNDER - (deepest - top) - base[:, 2].max(); clear = [k.far(pl.free, M, x).min() >= CLEAR[pl.kind] for x in at]; ok = np.flatnonzero(clear)
        for i in (ok if pl.kind == 'gate' else ok[:1]):
            v = pl.score(k, M, at[i], base + at[i])
            if v > best[0]: best = (v, k, R, flip, s, along, top, M, at[i])
    return best


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'folder', 'out')]; ap.add_argument('--pieces', required=True); ap.add_argument('--words', required=True); ap.add_argument('--way', default='out'); ap.add_argument('--coat', default='earth'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tries', type=int, default=1500); ap.add_argument('--free', default=''); ap.add_argument('--start'); ap.add_argument('--new', default=''); ap.add_argument('--keep', default=''); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); rocks = [Rock(os.path.join(a.folder, p + '.sdf')) for p in a.pieces.split(',')]; rng = np.random.default_rng(a.seed); rows, used, put, goals = [], [], [], []
    words = [(w, w.split(':')[0], float(w.split(':')[1]), {'left': 1, 'right': -1}.get(w.split(':')[-1].rstrip('+'), 0)) for q in a.words.split() for w in ([q, q + '+'] if q.endswith('+') else [q])]; stops = sorted({m for _, k, m, _ in words if k not in ('veil', 'fork')}); fork = any(w[1] == 'fork' for w in words); ways = [bent(way, sand, words)] + ([bent(way, sand, words, True)] if fork else [])
    def look(way, m1, W): v = Sight(way, sand, W, max([m for m in stops if m < m1], default=0.0), m1, np.random.default_rng(int(10 * m1))); [setattr(v, 'see', v.cut(*q[:3])) for q in put if q[3] != m1]; return v
    for w, kind, m, side in sorted(words, key=lambda q: q[1] in ('veil', 'fork')):      # the goals first, then what hides them
        pl = Place(ways[0], sand, kind, m, side, ways[1] if fork and kind != 'gate' else None)
        for x, y, c in (map(float, q.split(',')) for q in a.free.split()): t = np.arange(0, 6.3, 0.5); c = max(c - CLEAR[kind], 0.1); q = np.array([[x + f * c * math.cos(b), y + f * c * math.sin(b)] for f in (0.0, 0.5, 1.0) for b in t]); pl.free = np.concatenate([pl.free] + [np.c_[q, sand(q[:, 0], q[:, 1]) + h] for h in (1.0, 2.5, 5.0)])
        if w.endswith('++'):
            if not rows or rows[-1]['word'] != w[:-1]: continue
            q = put[-1]; W = q[0].body @ q[1].T + q[2]; pl.base = (*q[:3], W[W[:, 2] > sand(W[:, 0], W[:, 1])])
        if kind in ('veil', 'fork'): g = min((g for g in goals if g[0] > m), key=lambda g: g[0]); pl.sights = [look(y, *g) for y in (ways if kind == 'fork' else ways[:1])]; pl.p[:2] += pl.n[:2] * (2.0 if kind == 'fork' else 0)
        b = (0.0,); old = next((r for r in json.load(open(a.start))['stones'] if r['word'] == w), None) if a.start and w in a.keep.split() else None
        if old: A = np.array(old['at']).reshape(3, 4); k = next(q for q in rocks if q.name == old['piece']); f = np.linalg.norm(A[:, 0]); b = (old['score'], k, A[:, :3] / f, np.linalg.det(A[:, :3]) < 0, f, 0, 0, A[:, :3], A[:, 3])
        for _ in range(0 if old else 4):      # until it is said well
            b = max(b, say([k for k in rocks if (pl.base is None or k is not pl.base[0]) and (not a.new or k.name in a.new.split(','))], pl, rng, a.tries, used), key=lambda q: q[0])
            if b[0] >= ENOUGH[kind]: break
        if b[0] == 0: print('%-16s no burial does it' % w, flush=True); continue
        k, M, at = b[1], b[7], b[8]; used.append((k.name, b[2][2])); put.append((k, M, at, m)); rows.append({'piece': k.name, 'at': [round(float(v), 5) for v in np.c_[M, at].reshape(-1)], 'coat': a.coat, 'role': kind, 'm': m, 'word': w, 'score': round(float(b[0]), 2)}); print('%-16s %-20s %s%.2f of its size, %.2f %s' % (w, k.name, 'mirrored, ' if b[3] else '', b[4], b[0], 'ok' if b[0] >= ENOUGH[kind] else 'WEAK (%.2f)' % ENOUGH[kind]), flush=True)
        if kind not in ('veil', 'fork') and not w.endswith('++'): goals.append((m, k.body @ M.T + at))
    low = {}
    for w, kind, m, side in words:
        if kind in ('veil', 'fork') and not w.endswith('++') and any(q[3] == m for q in put): ways[0], more = settle(ways[0], sand, put, m + sum(v for k, v in low.items() if k < m), side); low[m] = more; print('%-8s runs close round the rock at %g m, %+.1f m on the way, turns at most %.0f degrees in 6 m, climbs %.1f m' % ('low way', m, more, *turns(ways[0], m)))
    new = lambda y, m: m + (sum(v for k, v in low.items() if k < m) if y is ways[0] else 0)
    for r in rows: r['m'] = round(new(ways[0], r['m']), 1)
    led = []
    for y, name in zip(ways, ('low way', 'high way')):
        for m, W in sorted(goals, key=lambda g: g[0]): v = Sight(y, sand, W, new(y, max([k for k in stops if k < m], default=0.0)), new(y, m), np.random.default_rng(int(10 * m))); [setattr(v, 'see', v.cut(*q[:3])) for q in put if q[3] != m]; p, g, n = v.read(v.see); veil = any(k in ('veil', 'fork') and max([j for j in stops if j < m], default=0.0) < q < m for _, k, q, _ in words); ok = p >= PEEK and n >= AGAIN and (g >= GONE or not veil); led.append({'way': name, 'goal': m, 'from': v.m0, 'peek': round(p, 2), 'gone_m': g, 'again': round(n, 2), 'shows': [round(float(q), 2) for q in v.see.mean(1)], 'veil': veil, 'ok': ok}); print('%-8s goal at %3.0f m: she sees %3.0f %% of it from the stop before, it is gone for %4.1f m, 11 m before it she sees %3.0f %%  %s' % (name, m, 100 * p, g, 100 * n, 'ok' if ok else 'NOT YET'))
    json.dump({'stones': rows, 'led': led, 'way': np.round(ways[0].P, 2).tolist(), 'high': np.round(ways[1].P, 2).tolist() if fork else []}, open(a.out, 'w'))


if __name__ == '__main__': main()

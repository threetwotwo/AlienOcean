#!/usr/bin/env python3
"""isle_build.py 0.1.0 (rock cast, 27 Dec 2026): builds a place out of a few island rocks. Say what should stand where along a way; it finds which rock, which side up and how deep in the sand does it.

Gary, 26 Dec: "The rock I'm talking about is also almost like an island. Big. Reliefs. Buried." and "find ideal ones to use as building blocks for world building".
An island rock turned, tilted and sunk is another rock every time: what stands out of the sand is a few per cent of it, and never the same few. So a place is not modelled, it is asked for in words, and thousands of burials are tried for each:
  gate:m         the way itself runs through the rock at m metres: a roof over it, rock on both sides
  wall:m:left    a face over 3 m high beside the way, 2 to 6 m off, for as long as can be. Two of them facing each other are a lane
  peak:m:right   high and slender beside the way: what she swims toward
  roof:m:left    a roof over open water beside the way, to rest under
  bay:m:right    sand with rock round it, open to the way
Every burial leaves the way open (CLEAR), stays under the water's face (UNDER) and mostly in the sand (SHOWN). No rock comes up the same side twice in a place, and two burials may run into each other: where they meet no line shows (rock_field.py).

usage: isle_build.py <level folder> <pieces folder> <out.json> --pieces v8_head_isle_a,v8_head_isle_b --words "peak:24:right gate:50 wall:78:left wall:78:right" [--way out] [--coat earth] [--seed 1] [--tries 1500]
Each piece needs its block of distances beside it (rock_field.py). Writes {"stones": rows for the level's scene.json, "words": what each does, in numbers}. Then way_clay.py to look, sand_bank.py for the sand against it.
"""
import argparse, json, math, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, map_coordinates
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from rock_way import Rx, Rz, Way, Sand, any_side
REACH = 4.0      # m round a rock in which its distance is known: more than any CLEAR
CLEAR = dict(gate=1.25, wall=1.9, peak=3.0, roof=2.0, bay=2.5)      # m from the middle of the way to rock, every way
UNDER, SHOWN, ENOUGH = 1.3, (0.10, 0.62), dict(gate=2.2, wall=0.62, peak=0.60, roof=0.60, bay=0.58)      # m under the surface; share of the rock over the sand; from this score on a word is said

LEAN = dict(gate=2.4, wall=1.35, peak=1.15, roof=2.2, bay=1.5)      # rock that comes out of the ground is widest at the ground: this much wider it may get higher up
HANG = dict(gate=0.42, wall=0.10, peak=0.12, roof=0.50, bay=0.14)      # and this share of it may stand over open water: more, and it is a stone set down on its belly


class Rock:
    """A piece as its block of distances: how far is any point from its skin (> 0 = in the water)."""
    def __init__(s, path, reach=REACH):
        b = open(path, 'rb').read(); h = np.frombuffer(b, '<f4', 8); n = h[4:7].astype(int); j = max(1, round(0.3 / h[3])) if reach else 1; s.c = float(h[3]) * j; s.reach = reach or float(h[7]); w = round(reach / s.c); s.lo = h[:3] - w * s.c; s.name = os.path.basename(path)[:-4]
        d = (np.frombuffer(b, np.uint8, offset=32).reshape(n[2], n[1], n[0]).transpose(2, 1, 0)[::j, ::j, ::j].astype(np.float32) / 127.5 - 1) * float(h[7]); s.d = np.pad(d, w, constant_values=s.reach)
        if reach: s.d = np.where(s.d < 0, s.d, np.maximum(s.d, distance_transform_edt(s.d > 0) * s.c - s.c / 2)).astype(np.float32)      # the file knows 1.5 m round the rock, the search needs more
        i = np.argwhere(s.d < 0); g = s.lo + i * s.c; s.body = np.stack([g[:, 0], -g[:, 2], g[:, 1]], 1)[:: max(1, len(g) // 6000)]      # (the file speaks the game's axes, the tools have Z up)
    def far(s, p, M, at): k = np.linalg.norm(M[:, 0]); q = (p - at) @ M / k ** 2; g = (np.stack([q[..., 0], q[..., 2], -q[..., 1]], -1) - s.lo) / s.c; return k * map_coordinates(s.d, np.moveaxis(g, -1, 0), order=1, mode='constant', cval=s.reach)


class Place:
    """What is asked of every burial for one word: points where water must be, points where rock is wanted."""
    def __init__(s, way, sand, kind, m, side):
        s.kind, s.side = kind, side; t = np.arange(max(m - 34, 0), min(m + 34, way.len), 1.0); P = np.array([way.at(k)[:3] for k in t]); s.free = np.concatenate([P + [0, 0, h] for h in (-0.5, 0.2, 0.9)]); s.p = way.at(m)[:3].copy(); s.d = np.array([*way.dir(m), 0.0]); s.n = np.array([-s.d[1], s.d[0], 0.0]) * (side or 1); s.sand = sand
        near = np.array([way.at(np.clip(m + k, 0, way.len))[:3] for k in np.arange(-7, 7.1, 1.0)]); dirs = [np.array([*way.dir(np.clip(m + k, 0, way.len)), 0.0]) for k in np.arange(-7, 7.1, 1.0)]; nn = np.array([[-d[1], d[0], 0] for d in dirs]) * (side or 1); o = np.arange(1.5, 6.1, 0.5)
        if kind == 'gate': a = near[4:11]; s.up = a[:, None] + np.arange(1.5, 8, 0.5)[None, :, None] * [0, 0, 1]; s.l = a[:, None] + o[None, :, None] * nn[4:11, None] + [0, 0, 0.4]; s.r = a[:, None] - o[None, :, None] * nn[4:11, None] + [0, 0, 0.4]
        if kind == 'wall': g = near[:, None] + o[None, :, None] * nn[:, None]; s.l = g + [0, 0, 0.5]; s.r = g + [0, 0, 2.6]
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
        return s.does(k, M, at, T, h, share) * (1 - 0.6 * far)
    def does(s, k, M, at, T, h, share):
        hit = lambda A: (k.far(A, M, at) < 0).any(1)
        if s.kind == 'gate': return 1.6 * min(hit(s.up).mean() / 0.55, 1) + 0.7 * min(hit(s.l).mean() / 0.5, 1) + 0.7 * min(hit(s.r).mean() / 0.5, 1) - 0.5 * max(share - 0.45, 0)
        if s.kind == 'wall': return float((hit(s.l) & hit(s.r)).mean())
        if s.kind == 'peak': top = T[T[:, 2] > T[:, 2].max() - 2.0]; wide = np.ptp(top[:, :2], axis=0).max(); o = top[:, :2].mean(0) - s.p[:2]; return 0.0 if o @ s.n[:2] < 3 or np.linalg.norm(o) > 17 else min(h.max() / 8, 1) * np.clip(1.4 - wide / 10, 0, 1)
        if s.kind == 'roof': return float((hit(s.up) & (k.far(s.q, M, at) > 0.3)).mean())
        return float(hit(s.l).mean() / 0.75) * float((k.far(s.q, M, at) > 0.3).mean() > 0.95)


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
    ap = argparse.ArgumentParser(); [ap.add_argument(x) for x in ('level', 'folder', 'out')]; ap.add_argument('--pieces', required=True); ap.add_argument('--words', required=True); ap.add_argument('--way', default='out'); ap.add_argument('--coat', default='earth'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--tries', type=int, default=1500); a = ap.parse_args()
    way = Way(json.load(open(os.path.join(a.level, 'profile.json')))['ways'][a.way]); sand = Sand(a.level); rocks = [Rock(os.path.join(a.folder, p + '.sdf')) for p in a.pieces.split(',')]; rng = np.random.default_rng(a.seed); rows, notes, used = [], [], []
    for w in a.words.split():
        kind, m, *side = w.split(':'); b = say(rocks, Place(way, sand, kind, float(m), {'left': 1, 'right': -1}[side[0]] if side else 0), rng, a.tries, used)
        if b[0] == 0: print('%-16s no burial does it' % w); continue
        used.append((b[1].name, b[2][2])); rows.append({'piece': b[1].name, 'at': [round(float(v), 5) for v in np.c_[b[7], b[8]].reshape(-1)], 'coat': a.coat, 'role': kind, 'm': float(m)}); notes.append({'word': w, 'piece': b[1].name, 'score': round(float(b[0]), 2)}); print('%-16s %-20s %s%.2f of its size, %.2f %s' % (w, b[1].name, 'mirrored, ' if b[3] else '', b[4], b[0], 'ok' if b[0] >= ENOUGH[kind] else 'WEAK (%.2f)' % ENOUGH[kind]), flush=True)
    json.dump({'stones': rows, 'words': notes}, open(a.out, 'w'))


if __name__ == '__main__': main()

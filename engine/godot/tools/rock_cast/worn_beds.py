#!/usr/bin/env python3
"""worn_beds.py 0.5.0 (rock cast, 2 Jan 2027): a grown rock whose layers went soft ("like stacked clay", the big cliff) made firm again, its outline kept. It works on the FIELD event_grow.py wrote, never on the finished mesh, and takes a record (cuts/cliff_worn.json):
  1 "open"   a gap made larger where she sees it: crooked, unlike ellipsoids [[middle], [half sizes, the first along the way through: longer than the rock is thick, or the far rim is left in tatters], turn, tilt], no two alike, so it never comes out round or mirrored
  2 "planes" broad_planes.py breaks the skin into large faces; here they may only take stone away, never fill, or they plaster the notches between the layers over (that lost the layers in the first try)
    Leave "planes" out where the rock should be calm: seen close they also left small dents and worms (the big cliff has none)
  3 the stairs of the grid go from nearly level faces: a step of up to half a cell is taken out, every real edge stays (plain smoothing took both: dough)
  4 "clean"  radius in metres: thin flakes and torn edges a ball of that size does not fit go, round the gap only (over the whole rock it drew rings and worms); the gap is cut once more at the very end, smooth, for planes and cracks at its rim had torn the arch's underside (Gary, 2 Jan 2027: "I see artifacts. Not clean")
  5 "trim"   like "open", for a thin foot that would lie on the sand as a sheet
  3b "beds"  each bed stands back its own small step and a thin crack runs between two, both fading in and out along the rock
  6 "slits"  metres: short upright slits up to twice that wide are closed, level by level; the grooves along the beds stay. A short wavy line on a face is not from here: it is the skin's own joint running flat along the face (stone_skin: "joints" 0 in the field file, as the rock arch has)
  7 "pieces" a rock in several pieces (a wall with its end broken off): every body of at least this share of the largest stays, e.g. .05. Left out, only the largest stays
  8 "blocks" each bed is parted by its own crooked joints into blocks of unlike length, and some of them broke off long ago: they stand back, the face a little tipped, the corners worn. A bed thicker than `upto` stays whole: a foot scoured by sand; breaks on it, slanted or in benches, came out as scars and worms. Evenly round rims all along read as cushions (two blind judges on all five rocks, 2 Jan 2027). Flat cuts set on the rims instead looked like cookie cutters
usage: worn_beds.py <grown.npz> <record.json> <out.npz>      then stone_skin.py. 90 s for 21 million cells, about 4 GB"""
import json, os, sys
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import broad_planes as BP


def gap(d, lo, h, blobs, seed=4):
    """> 0 in the gap, about metres: the blobs run into each other softly, and its wall swells a little, so that it is neither creased nor a perfect oval"""
    G = np.meshgrid(*[lo[i] + np.arange(d.shape[i]) * h for i in range(3)], indexing='ij', sparse=True); s = None
    for c, r, turn, tilt in blobs:
        x, y, w = [(g - k).astype(np.float32) for g, k in zip(G, c)]; a = np.cos(turn) * x + np.sin(turn) * y; b = -np.sin(turn) * x + np.cos(turn) * y; b, w = np.cos(tilt) * b + np.sin(tilt) * w, -np.sin(tilt) * b + np.cos(tilt) * w
        q = (1 - np.sqrt((a / r[0]) ** 2 + np.abs(b / r[1]) ** 2.6 + np.abs(w / r[2]) ** 2.6)) * min(r[1:]); e = np.exp(np.clip(q / .25, -40, 40)); s = e if s is None else s + e
    return .25 * np.log(s) + .16 * wavy(d.shape, h, 2.4, np.random.default_rng(seed))


def wavy(n, h, s, rng): c = rng.normal(size=[int(k * h / s) + 4 for k in n]); return nd.zoom(c, [k / m for k, m in zip(n, c.shape)], order=3)[:n[0], :n[1], :n[2]].astype(np.float32)


def no_stairs(f, s, w): f = np.clip(f, -.6, .6); g = nd.gaussian_filter(f, s); e = f - g; return g + np.sign(e) * np.maximum(np.abs(e) - w, 0)


MANY = [1.]      # a body smaller than this share of the largest is a crumb and goes


def one(d): l, _ = nd.label(d > 0); c = np.bincount(l.ravel()); c[0] = 0; return np.where((d > 0) & (c < MANY[0] * c.max())[l], -.02, d).astype(np.float32)


def beds(d, run, soft, thick, h, o, calm):
    rng = np.random.default_rng(int(o.get('seed', 2))); run = nd.gaussian_filter(run, .8); b = np.floor(run).astype(int); n = len(soft); bold = np.r_[np.asarray(thick) > o.get('least', 0), False].astype(np.float32); back = np.r_[np.where(soft, o.get('soft', .26), rng.uniform(0, o.get('step', .16), n)), 0]
    N = lambda s: wavy(d.shape, h, s, rng)
    fade = np.clip(.62 + .5 * N(2.6), 0, 1) * calm; g = np.sqrt(sum(np.square(np.gradient(nd.gaussian_filter(run, 1.), h, axis=i)) for i in range(3))); r = run - np.floor(run); m = np.minimum(r, 1 - r) / np.maximum(g, .05)
    side = np.where(r < .5, b - 1, b + 1); k = np.clip(m / .14, 0, 1); k = .5 * (1 - k * k * (3 - 2 * k)); own = back[np.clip(b, 0, n)]; step = (own + (back[np.clip(side, 0, n)] - own) * k).astype(np.float32)      # from one bed to the next by the true distance to the joint: told cell by cell, its edge had teeth
    crack = np.exp(-(m / .085) ** 2) * o.get('crack', .17) * np.clip(.35 + .7 * N(o.get('run', 1.6)), 0, 1) * calm * bold[np.clip(b, 0, n)]
    return nd.gaussian_filter(d - fade * step - nd.gaussian_filter(crack, 1.) * 1.25, .45)


def no_slits(d, h, r):      # short upright slits closed: two blocks that stand a hand apart read as a keyhole or a worm, not as rock. Level by level, so the long grooves along the beds stay
    n = int(round(r / h)); k = np.hypot(*np.mgrid[-n:n + 1, -n:n + 1]) <= n + .2; s = np.pad(d > 0, ((n, n), (n, n), (0, 0))); c = np.stack([nd.binary_closing(s[..., i], k) for i in range(s.shape[2])], 2)[n:-n, n:-n]; new = c & (d <= 0)
    f = nd.gaussian_filter(np.where(new, .6 * h, np.clip(d, -2 * h, 2 * h)), 1.); near = nd.gaussian_filter(nd.binary_dilation(new, iterations=3).astype(np.float32), 1.); return (d + (np.maximum(f, d) - d) * np.clip(near * 1.5, 0, 1)).astype(np.float32)


def blocks(d, run, thick, lo, h, o):
    rng = np.random.default_rng(int(o.get('seed', 3))); from_ = np.nonzero((np.abs(d) < .9)); b = np.clip(np.floor(nd.gaussian_filter(run, .8)[from_]).astype(int), 0, len(thick) - 1); W = [wavy(d.shape, h, 1.7, rng)[from_] * o.get('warp', .22) for _ in 'xy']; X = np.stack([lo[i] + h * from_[i] + W[i] for i in range(2)], 1).astype(np.float32); z = (lo[2] + h * from_[2]).astype(np.float32); run = nd.gaussian_filter(run, .8)[from_]
    back = np.zeros(len(b), np.float32); a0, a1 = X.min(0), X.max(0); calm = np.clip(.5 + .9 * wavy(d.shape, h, o.get('group', 3.5), rng)[from_], 0, 1)
    for k in np.unique(b):      # a thick bed falls in benches of its height too; the joints in each stand upright (joints at any slant drew an X on the face)
        t = float(thick[k])
        if t > o.get('upto', 2.2): continue
        tall = max(1, int(round(t / o.get('tall', 1.5)))); M = np.flatnonzero(b == k); bench = np.clip(((run[M] - k) * tall + .25 * (W[0][M] + W[1][M]) / max(o.get('warp', .22), .01) * (tall > 1)).astype(int), 0, tall - 1); t /= tall
        for l in range(tall):
            m = M[bench == l]; size = float(np.clip(o.get('long', 1.7) * t, *o.get('size', [1.1, 3.2]))) * rng.uniform(.8, 1.25); n = int(np.prod((a1 - a0) / size)) + 2; S = rng.uniform(a0, a1, (n, 2)); off = (rng.random(n) < o.get('share', .28)) * rng.uniform(*o.get('deep', [.18, .5]), n) * min(1., .5 + t); tip = rng.normal(0, o.get('tip', .16), (n, 2))
            if not len(m): continue
            q, c = cKDTree(S).query(X[m], k=2, workers=3); i, j = c.T; e = (q[:, 1] ** 2 - q[:, 0] ** 2) / (2 * np.linalg.norm(S[i] - S[j], axis=1) + 1e-6); f = lambda a: np.where(off[a] > 0, np.maximum(off[a] + ((X[m] - S[a]) * tip[a]).sum(1), .0), 0)      # e: metres to the joint
            w = np.clip(e / o.get('soft', .16), 0, 1); w = .5 * (1 - w * w * (3 - 2 * w)); u, v = f(i), f(j); back[m] = u + (v - u) * w
    whole = nd.maximum_filter(np.minimum(BP.far(d > 0, h), 3.), size=int(2.6 / h) | 1)[from_]; calm = calm * np.clip((whole - o.get('thin', .7)) / .3, 0, 1)      # a narrow leg keeps all its blocks, or it breaks through
    g = np.zeros(d.shape, np.float32); g[from_] = np.minimum(back, .35 * whole) * calm * np.clip((.9 - np.abs(d[from_])) / .2, 0, 1) * np.clip((z - o.get('above', -99.)) / .5, 0, 1); return nd.gaussian_filter(d - nd.gaussian_filter(g, o.get('worn', .09) / h), .5)


def main(src, rec, out):
    R = json.load(open(rec)); MANY[0] = float(R.get('pieces', 1.)); z = dict(np.load(src, allow_pickle=True)); h = float(z['h']); d = z['d'].astype(np.float32); was = (d > 0).sum(); cut = gap(d, z['lo'], h, R['open']) if R.get('open') else None; take = lambda d, g: np.minimum(d, np.clip(-g, -.6, .6)).astype(np.float32); R.setdefault('planes', {})
    d = d if cut is None else take(d, cut); d = take(d, gap(d, z['lo'], h, R['trim'], 9)) if R.get('trim') else d; o = R['planes']
    calm = np.ones(d.shape, np.float32) if cut is None else np.clip((-cut - .25) / .7, 0, 1).astype(np.float32); p = d
    if o:
        half = nd.maximum_filter(BP.far(d > 0, h), size=int(1.4 / h) | 1); keep = np.clip((half - .3) / .7, .12, 1).astype(np.float32) * np.maximum(calm, .05)
        p, _ = BP.planes(d, h, z['lo'], o.get('size', 3.2), o.get('tilt', 15), o.get('deep', .34), int(o.get('seed', 8)), keep=keep, step=.07); p = BP.open_(BP.close(p, h, .125), h, .125)
    d = no_stairs(d, 2.6, .045); d = one(np.minimum(no_stairs(p, 2., .03), d + .02) if o else d); d = one(beds(d, z['run'], z['soft'], z['thick'], h, R.get('beds', {}), calm)); r = R.get('clean', .25); n = BP.open_(d, h, r); far_ = np.ones(d.shape, np.float32) if cut is None else np.clip((-cut - .8) / .8, 0, 1).astype(np.float32); d = far_ * d + (1 - far_) * n
    d = one(blocks(d, z['run'], np.asarray(z['thick'], float), z['lo'], h, R['blocks'])) if R.get('blocks') else d; d = no_slits(d, h, R['slits']) if R.get('slits') else d; d = one(d if cut is None else take(d, cut)); z['d'] = d.astype(np.float16); np.savez(out, **z); print('%.0f m3 of %.0f' % ((d > 0).sum() * h ** 3, was * h ** 3))


if __name__ == '__main__': main(*sys.argv[1:4])

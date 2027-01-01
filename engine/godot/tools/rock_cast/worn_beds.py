#!/usr/bin/env python3
"""worn_beds.py 0.1.0 (rock cast, 2 Jan 2027): a grown rock whose layers went soft ("like stacked clay", the big cliff) made firm again, its outline kept. It works on the FIELD event_grow.py wrote, never on the finished mesh, and takes a record (cuts/cliff_worn.json):
  1 "open"   a gap made larger where she sees it: crooked, unlike ellipsoids [[middle], [half sizes], turn, tilt], no two alike, so it never comes out round or mirrored
  2 "planes" broad_planes.py breaks the skin into large faces; here they may only take stone away, never fill, or they plaster the notches between the layers over (that lost the layers in the first try)
  3 the stairs of the grid go from nearly level faces: a step of up to half a cell is taken out, every real edge stays (plain smoothing took both: dough)
  4 "beds"   each bed stands back its own small step and a thin crack runs between two, both fading in and out along the rock
usage: worn_beds.py <grown.npz> <record.json> <out.npz>      then stone_skin.py. 90 s for 21 million cells, about 4 GB"""
import json, os, subprocess, sys, tempfile
import numpy as np
from scipy import ndimage as nd


def opened(d, lo, h, blobs):
    G = np.meshgrid(*[lo[i] + np.arange(d.shape[i]) * h for i in range(3)], indexing='ij', sparse=True); cut = None
    for c, r, turn, tilt in blobs:
        x, y, w = [g - k for g, k in zip(G, c)]; a = np.cos(turn) * x + np.sin(turn) * y; b = -np.sin(turn) * x + np.cos(turn) * y; b, w = np.cos(tilt) * b + np.sin(tilt) * w, -np.sin(tilt) * b + np.cos(tilt) * w
        q = (1 - np.sqrt((a / r[0]) ** 2 + np.abs(b / r[1]) ** 2.6 + np.abs(w / r[2]) ** 2.6)) * min(r[1:]); cut = q if cut is None else np.maximum(cut, q)
    return np.minimum(d, np.maximum(-cut, -.6)).astype(np.float32)


def no_stairs(f, s, w): f = np.clip(f, -.6, .6); g = nd.gaussian_filter(f, s); e = f - g; return g + np.sign(e) * np.maximum(np.abs(e) - w, 0)


def one(d): l, _ = nd.label(d > 0); c = np.bincount(l.ravel()); c[0] = 0; return np.where((d > 0) & (l != c.argmax()), -.02, d).astype(np.float32)


def beds(d, run, soft, h, o):
    rng = np.random.default_rng(int(o.get('seed', 2))); b = np.floor(run).astype(int); n = len(soft); back = np.r_[np.where(soft, o.get('soft', .26), rng.uniform(0, o.get('step', .16), n)), 0]
    def N(s): c = rng.normal(size=[int(k * h / s) + 4 for k in d.shape]); return nd.zoom(c, [k / m for k, m in zip(d.shape, c.shape)], order=3)[:d.shape[0], :d.shape[1], :d.shape[2]].astype(np.float32)
    fade = np.clip(.62 + .5 * N(2.6), 0, 1); g = np.sqrt(sum(np.square(np.gradient(nd.gaussian_filter(run, 1.), h, axis=i)) for i in range(3))); r = nd.gaussian_filter(run, .8); r = r - np.floor(r); m = np.minimum(r, 1 - r) / np.maximum(g, .05)
    crack = np.exp(-(m / .085) ** 2) * o.get('crack', .17) * np.clip(.35 + .7 * N(1.6), 0, 1)
    return nd.gaussian_filter(d - fade * nd.gaussian_filter(back[np.clip(b, 0, n)].astype(np.float32), 1.2) - nd.gaussian_filter(crack, 1.) * 1.25, .45)


def main(src, rec, out):
    R = json.load(open(rec)); z = dict(np.load(src, allow_pickle=True)); h = float(z['h']); d = z['d'].astype(np.float32); was = (d > 0).sum(); d = opened(d, z['lo'], h, R['open']) if R.get('open') else d
    with tempfile.TemporaryDirectory() as t:
        np.savez(t + '/a.npz', **(z | {'d': d})); subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'broad_planes.py'), t + '/a.npz', t + '/b.npz'] + [q for k, v in R['planes'].items() for q in ('--' + k, str(v))], check=True); p = np.load(t + '/b.npz')['d'].astype(np.float32)
    d = one(np.minimum(no_stairs(p, 2., .03), no_stairs(d, 2.6, .045) + .02)); d = one(beds(d, z['run'], z['soft'], h, R.get('beds', {}))); z['d'] = d.astype(np.float16); np.savez(out, **z); print('%.0f m3 of %.0f' % ((d > 0).sum() * h ** 3, was * h ** 3))


if __name__ == '__main__': main(*sys.argv[1:4])

#!/usr/bin/env python3
"""bed_cut.py 0.1.0 (rock cast, 28 Dec 2026): cuts beds into a rock that already stands: its outline stays, its faces get the ledges and grooves the arch and the stone wave have.

Layers that are only painted on a round rock look drawn with a pen (the big cliff, 28 Dec 2026). A bed is a step in the stone: a hard one stands out and throws a shadow, the soft one under it is washed back.
Everything goes inward from today's skin, at most "deep" m, so what the rock does for the picture stays (Gary, 28 Dec: "It helped to frame the scene"). Beds are the PLACE's: they come from the world's height at the stone's row, all tilt one way.
usage: bed_cut.py <piece.glb> <place.json> <row> <record.json> <out.npz> [--cell .1]      then stone_skin.py <out.npz>, rock_field.py
record (metres in the world): "dip" [x, y] rise a metre, "beds" [thickness of a hard bed, of the soft one over it, ...] from "start" (world height) upwards, repeated, each a little different; "deep" .35; "wander" .3: how much the beds wave; "melt" .5: how much of the rock's own small lumps goes; "floor": world height under which nothing is kept (what is always buried costs paper); "keep" [[x, y, z, r], ...]: places that stay as they are; "add" [[x, y, z, rx, ry, rz], ...]: a little more stone there
"""
import argparse, json, os, sys
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from event_grow import signed
from finish_head import read_glb
from room_grow import noise
import rock_field as RF


def cut(glb, at, r, cell):
    P, F = read_glb(glb)[:2]; M = np.array(at, float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); h = cell / k; RF.REACH = 0.9 / k; lo, d = RF.block(P, F, 2 * h); RF.REACH = 1.5; d = np.clip(-d * k, -1.2, 1.2).astype(np.float32)      # deep in the rock is positive here, world metres
    z = sum(M[2, b] * (np.arange(d.shape[b]) * 2 * h + lo[b]).reshape([-1 if c == b else 1 for c in range(3)]) for b in range(3)) + M[2, 3]; on = np.argwhere((d > 0) & (z > r.get('floor', -1e9) - 0.5)); i0 = np.maximum(on.min(0) - 5, 0); i1 = np.minimum(on.max(0) + 6, d.shape); d = d[tuple(slice(a, b) for a, b in zip(i0, i1))]; lo = lo + i0 * 2 * h; d = nd.zoom(d, [(2 * m - 1) / m for m in d.shape], order=1)      # only what stands above the floor, twice as fine
    n = d.shape; X = np.meshgrid(*[np.arange(m) * h + l for m, l in zip(n, lo)], indexing='ij'); W = [sum(M[a, b] * X[b] for b in range(3)).astype(np.float32) + np.float32(M[a, 3]) for a in range(3)]; del X
    rng = np.random.default_rng(r.get('seed', 1)); q = nd.gaussian_filter(d, 0.3 / cell); d = d + r.get('melt', 0.5) * (q - d)      # the small lumps go, the form stays
    for x, y, z, a, b, c in r.get('add', []): e = (1 - np.sqrt(((W[0] - x) / a) ** 2 + ((W[1] - y) / b) ** 2 + ((W[2] - z) / c) ** 2)) * min(a, b, c); s = np.clip(0.5 + 0.5 * (d - e) / 0.5, 0, 1); d = e + (d - e) * s + 0.5 * s * (1 - s)
    w = W[2] - r['dip'][0] * W[0] - r['dip'][1] * W[1] + r.get('wander', 0.3) * noise(n, 9 / cell, 1.0, rng) + 0.05 * noise(n, 2.2 / cell, 1.0, rng)
    t = np.array(r['beds'], float); want = w[d > -0.2]; start = r['start']; T = []
    while start + sum(T) < want.max() + 0.5: T += list(t * np.where(np.arange(len(t)) % 2 == 0, rng.uniform(0.75, 1.3, len(t)), rng.uniform(0.8, 1.2, len(t))))
    T = np.array(T); E = start + np.cumsum(T); i = np.clip(np.searchsorted(E, w), 0, len(T) - 1); f = np.clip((w - (E - T)[i]) / T[i], 0, 0.9999).astype(np.float32); soft = np.arange(len(T)) % 2 == 1
    back = np.where(soft, rng.uniform(0.55, 1.0, len(T)), rng.uniform(0.0, 0.42, len(T))) * r.get('deep', 0.35); m = np.clip(0.72 + 0.45 * noise(n, 5 / cell, 1.0, rng), 0.25, 1.15)      # no bed is as deep all along
    # a hard bed is roundest at its lower lip; the soft one goes deepest right under the next hard one
    own = np.where(soft[i], back[i] * (0.35 + 0.65 * np.clip(f / 0.75, 0, 1) ** 1.5), back[i] + 0.10 * np.abs(2 * f - 1) ** 5)
    for x, y, z, a in r.get('keep', []): m = m * np.clip((np.sqrt((W[0] - x) ** 2 + (W[1] - y) ** 2 + (W[2] - z) ** 2) - a) / 0.8, 0, 1)
    # blocks gone from the hard beds' edges, along two old joints: large and few
    u = np.array(r.get('joint', [0.55, 1.95])); b = i // 2; gone = np.zeros(n, np.float32)
    for a in u: s = W[0] * np.cos(a) + W[1] * np.sin(a) + 0.18 * noise(n, 1.6 / cell, 1.0, rng); wd = 2.6; c = np.floor(s / wd + b * 0.37); g = np.abs(np.sin(c * 12.9898 + b * 78.233 + a * 9)) * 43.7 % 1.0; e = np.abs((s / wd + b * 0.37) % 1.0 - 0.5); gone = np.maximum(gone, (g < r.get('gone', 0.16)) * np.clip((0.5 - e) / 0.03, 0, 1))
    g = [np.gradient(nd.gaussian_filter(d, 2), axis=b) for b in range(3)]; up = sum(np.float32(M[2, b] / k) * g[b] for b in range(3)) / -np.sqrt(sum(x * x for x in g) + 1e-9); m = m * (1 - 0.85 * np.clip((up - 0.35) / 0.4, 0, 1)); del g      # what looks up keeps its height: beds are cut into sides, not into a top
    d = d - m * nd.gaussian_filter(own.astype(np.float32), 0.45) - 0.55 * r.get('deep', 0.35) * nd.gaussian_filter((gone * ~soft[i]).astype(np.float32), 0.5) * (m > 0.2)
    d = signed(d > 0, cell) * 0.6 + np.clip(d, -cell, cell) * 0.4; d = nd.gaussian_filter(d, 0.7)
    if 'floor' in r: d = np.minimum(d, W[2] - r['floor'])
    l, c = nd.label(d > 0); s = np.bincount(l.ravel()) * cell ** 3 < 3.0; s[0] = False; d = np.where(s[l], -cell, d)      # crumbs go; two legs of one rock that only meet under the floor both stay
    return dict(d=np.clip(d, -0.6, 0.6).astype(np.float32) / k, lo=lo, h=h, run=(i + f).astype(np.float32), fresh=np.clip(nd.gaussian_filter(gone * 0.6 * ~soft[i], 1), 0, 1).astype(np.float32), soft=soft, thick=T / k, young=np.zeros(n, np.uint8), owner=np.zeros(n, np.int8), warm=0.5, joints=r.get('joints', 0.4), scale=k)


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(q) for q in ('piece', 'place', 'row', 'record', 'out')]; ap.add_argument('--cell', type=float, default=0.07); a = ap.parse_args(); s = json.load(open(a.place))['stones'][int(a.row)]; o = cut(a.piece, s['at'], json.load(open(a.record)), a.cell); np.savez(a.out, **o); print(a.out, o['d'].shape, 'h %.3f' % o['h'], '%.0f m3' % ((o['d'] > 0).sum() * o['h'] ** 3), len(o['soft']), 'beds')


if __name__ == '__main__': main()

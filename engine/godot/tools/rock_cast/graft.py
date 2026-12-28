#!/usr/bin/env python3
"""graft.py 0.1.0 (rock cast, 28 Dec 2026): one part of a rock renewed, the rest untouched: round a place the new field counts, outside it the old one, between them a slow change.

A roof piece stands in a room and closes it. Its hole had to be redrawn, and growing the piece anew moved its outer edge by a metre.
usage: graft.py <old.npz> <new.npz> <out.npz> --at x,y[,z] --in m --out m      (metres from the place; without z it is a column)
"""
import sys
import numpy as np
from scipy import ndimage as ND


def main():
    a = sys.argv; g = lambda k: [float(v) for v in a[a.index(k) + 1].split(',')]; o, n = np.load(a[1]), np.load(a[2]); f = lambda z: z['d'].astype(np.float32) * float(z['step'] if 'step' in z else 1); d, h, lo, e, k, l2 = f(o), float(o['h']), o['lo'], f(n), float(n['h']), n['lo']; at = g('--at')
    x = [lo[i] + h * np.arange(d.shape[i]) for i in range(3)]; r = np.sqrt(sum(np.square(v - c).reshape([-1 if j == i else 1 for j in range(3)]) for i, (v, c) in enumerate(zip(x, at)))); w = np.clip((r - g('--in')[0]) / (g('--out')[0] - g('--in')[0]), 0, 1); w = w * w * (3 - 2 * w)
    pad = lambda i: (lo[i] + h * np.arange(d.shape[i]) - l2[i]) / k; J, K = np.meshgrid(pad(1), pad(2), indexing='ij'); out = np.empty_like(d)
    for i, p in enumerate(pad(0)): q = ND.map_coordinates(e, [np.full(J.shape, p), J, K], order=1, cval=-0.6); u = np.broadcast_to(w[i] if w.shape[0] > 1 else w[0], q.shape); out[i] = np.clip(q, -0.6, 0.6) * (1 - u) + np.clip(d[i], -0.6, 0.6) * u
    lab, m = ND.label(out > 0); c = np.bincount(lab.ravel()); c[0] = 0; out = np.where((lab > 0) & (lab != c.argmax()), -h, out); np.savez_compressed(a[3], d=out, h=h, lo=lo); print('GRAFT', out.shape, h, 'loose bits taken off:', m - 1)


if __name__ == '__main__': main()

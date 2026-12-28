#!/usr/bin/env python3
"""boulder_grow.py 0.1.0 (rock cast, 29 Dec 2026): boulders the sea has had for ages: big round simple shapes, their skin rough all over.

Gary, 29 Dec 2026, a frame of a real dive ("real life dive."): boulders lie shoulder to shoulder, all sizes, half sunk; every one is a simple round form, and its skin is a net of small lumps with dark hollows between, bright on the crests. No flat side, no edge, and no two outlines alike: each is two or three rounded blocks grown into one.
usage: boulder_grow.py <out.npz> --seed n [--size x,y,z] [--cell .03]      then stone_skin.py (--tris 5000 --res 1024), rock_field.py
"""
import argparse, os, sys
import numpy as np
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
from bed_cut import domes
from event_grow import signed
from room_grow import noise


def grow(seed, size, h):
    r = np.random.default_rng(seed); S = np.array(size, float); lo = -S * 0.5 - 0.35; n = np.ceil((S + 0.7) / h).astype(int); X = np.stack(np.meshgrid(*[lo[k] + h * np.arange(n[k]) for k in range(3)], indexing='ij'), -1).astype(np.float32); d = np.full(tuple(n), -9.0, np.float32)
    for k in range(3):
        a = S * 0.5 * ([0.86, 0.62, 0.5][k]) * r.uniform(0.85, 1.1, 3); c = (S * 0.5 - a) * r.uniform(-1, 1, 3) * [1, 1, 0.6]; t = r.uniform(0, np.pi); R = np.array([[np.cos(t), np.sin(t), 0], [-np.sin(t), np.cos(t), 0], [0, 0, 1]]); q = np.abs((X - c) @ R.T / a); e = (1 - (q ** 2.5).sum(-1) ** (1 / 2.5)) * a.min(); s = np.clip(0.5 + 0.5 * (e - d) / 0.22, 0, 1); d = d + (e - d) * s + 0.22 * s * (1 - s) if k else e      # not balls: a little squared, as blocks are that wore round
    d = d + 0.07 * S.min() * noise(d.shape, 0.55 * S.min() / h, 1.0, r) * 0.6; on = np.abs(d) < 0.3; P = X[on].astype(np.float64) + seed * 7.0; P += 0.05 * np.sin(5 * P[:, [1, 2, 0]]); m = np.clip(0.75 + 0.35 * noise(d.shape, 0.7 / h, 1.0, r)[on], 0.25, 1); d[on] += m * (0.075 * (domes(P, 0.30, 3) - 0.5) + 0.05 * (domes(P, 0.13, 7) - 0.5))
    d = nd.gaussian_filter(signed(d > 0, h) * 0.4 + np.clip(d, -h, h) * 0.6, 0.6); l, c = nd.label(d > 0); b = np.bincount(l.ravel()); b[0] = 0; d = np.where((l > 0) & (l != b.argmax()), -h, d); w = X[..., 2] + 0.18 * X[..., 0] + 0.10 * noise(d.shape, 1.2 / h, 1.0, r); T = np.array([0.75, 0.10, 0.5, 0.08, 0.95, 0.1, 0.6, 0.1, 9.0]); E = -1.6 + np.cumsum(T); i = np.clip(np.searchsorted(E, w), 0, len(T) - 1)
    return dict(d=d.astype(np.float32), lo=lo, h=h, run=(i + np.clip((w - (E - T)[i]) / T[i], 0, 0.9999)).astype(np.float32), fresh=np.zeros(d.shape, np.float32), soft=np.arange(len(T)) % 2 == 1, thick=T, tone=np.clip(0.55 + 0.2 * r.normal(size=len(T)), 0.2, 0.9), kind=np.where(r.random(len(T)) < 0.25, 0.45, 0.0), seam=0.35, joints=0.0, warm=0.5, rough=np.full(d.shape, 0.9, np.float32), grit=1.3, mottle=0.9, form=0.8, cleft=np.zeros(d.shape, np.float32), young=np.zeros(d.shape, np.uint8), owner=np.zeros(d.shape, np.int8))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--seed', type=int, default=1); ap.add_argument('--size', default='2,1.6,1.3'); ap.add_argument('--cell', type=float, default=0.03); a = ap.parse_args(); o = grow(a.seed, [float(v) for v in a.size.split(',')], a.cell); np.savez(a.out, **o); print(a.out, o['d'].shape, '%.1f m3' % ((o['d'] > 0).sum() * a.cell ** 3))

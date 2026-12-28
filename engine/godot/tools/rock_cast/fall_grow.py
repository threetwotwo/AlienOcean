#!/usr/bin/env python3
"""fall_grow.py 0.1.0 (rock cast, 28 Dec 2026): one block that fell from a big rock, long ago: a few calm broken faces, every edge worn round, one or two hair cracks.

The older loose stones are lumpy all over, the big rocks are calm: beside each other they did not look like one stone. A block breaks along its beds (two wide faces, nearly even) and across them (four to six faces, none square to another).
usage: fall_grow.py <record.json> <out.npz> [--cell .03]      record: seed, size [long, wide, thick] m, faces 5, round .13 (m, how far the edges are worn), hollow .022, chip 1 (corners broken off), cracks {crack.py's record}
"""
import json, sys
import numpy as np
from scipy import ndimage as ND
from crack import crack, noise


def grow(r, h=0.03):
    rng = np.random.default_rng(r['seed']); S = np.array(r['size'], float); pad = 1.0; lo = -S / 2 - pad; n = np.ceil((S + 2 * pad) / h).astype(int); g = np.stack(np.meshgrid(*[lo[k] + h * np.arange(n[k]) for k in range(3)], indexing='ij'), -1).astype(np.float32)
    I = np.indices(tuple(n)).reshape(3, -1); nz = lambda s: noise(tuple(n), h, s, rng, I).reshape(tuple(n)); g = g + 0.045 * S[0] * np.stack([nz(0.7 * S[0]) for _ in range(3)], -1) * 0.8
    planes = []; f = r.get('faces', 5); a0 = rng.uniform(0, 6.28)
    for k in range(f):      # across the beds: leaning, each its own way
        a = a0 + 6.283 * (k + rng.uniform(-0.24, 0.24)) / f; t = rng.uniform(-0.32, 0.38); u = np.array([np.cos(a), np.sin(a), t]); e = np.hypot(np.cos(a) * S[0], np.sin(a) * S[1]) / 2 * rng.uniform(0.80, 1.0); planes.append((u / np.linalg.norm(u), e))
    for s in (1, -1): u = np.array([rng.normal(0, 0.10), rng.normal(0, 0.10), s]); planes.append((u / np.linalg.norm(u), S[2] / 2 * rng.uniform(0.86, 1.0)))
    for _ in range(r.get('chip', 1)): a = rng.uniform(0, 6.28); u = np.array([np.cos(a), np.sin(a), rng.choice([-1, 1]) * rng.uniform(0.6, 1.0)]); u /= np.linalg.norm(u); planes.append((u, float(np.sum(np.abs(u) * S / 2)) * rng.uniform(0.56, 0.70)))
    R = r.get('round', 0.13); k_ = R * 0.55; e = sum(np.exp(np.clip((g @ u.astype(np.float32) - w) / k_, -40, 40)) for u, w in planes); d = -k_ * np.log(e + 1e-12)      # faces meet softly
    d = d - r.get('hollow', 0.022) * np.clip(nz(0.45 * S[0]), 0, 2) + 0.004 * nz(0.3)
    sg = lambda m: (ND.distance_transform_edt(m) - ND.distance_transform_edt(~m)) * h
    d = sg(d > 0); d = sg(d > 0.4 * R) + 0.4 * R; d = ND.gaussian_filter(d, max(0.035 / h, 1.1)).astype(np.float32)
    d = crack(d, h, lo, {**dict(seed=r['seed'] + 5, beds=0.45 * S[2], plates=0.8 * S[0], depth=0.06, width=0.022, step=0.008, weak=0, show=0.26, wander=0.05, bed=[0.05, -0.08, 1]), **r.get('cracks', {})})
    lab, m = ND.label(d > 0); c = np.bincount(lab.ravel()); c[0] = 0; d = np.where((lab > 0) & (lab != c.argmax()), -h, d); return dict(d=d.astype(np.float32), h=h, lo=lo)


if __name__ == '__main__':
    a = sys.argv; z = grow(json.load(open(a[1])), float(a[a.index('--cell') + 1]) if '--cell' in a else 0.03); np.savez_compressed(a[2], **z); print('FALL', a[2], z['d'].shape)

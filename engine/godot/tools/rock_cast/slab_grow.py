#!/usr/bin/env python3
"""slab_grow.py 0.3.0 (rock cast, 28 Dec 2026; 1 Jan 2027: blocks of three metres): loose broken stone that still shows its layers.

The loose stones so far were round lumps in the old coral skin; beside the layered rocks they read as "a few potato shapes" (two blind judges) and stood out in the cave. A stone that broke off a layered rock is a slab: flat top and bottom where it parted along its beds, steep sides where it parted along two sets of joints, one end stepped because every layer broke at its own length. Then the sea wore its edges round (Gary, 28 Dec 2026: "too sharp angular").
usage: slab_grow.py <record.json> <out.npz> [--cell 0.02]      then stone_skin.py. Record: {"seed", "size": [long, wide, high] m, "skew" (degrees between the joints), "step" (m, how unevenly the layers end), "lost" (a corner's share of the length that is gone from the upper layers), "worn" m, "beds": [shares of the height] instead of chance ones, "wander" m: how far its layers bow, "fade" 0..1: how much of a layer's line runs out into whole stone (at 0 they go all the way round, and a large block is a sandwich), "bites": corners and edges broken off, "old" m: how round years on the sand have made it (.1), pitted on top, "paint": seed of a large block's own stone}
"""
import argparse, json, os, sys
import numpy as np
from scipy import ndimage as ND
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from event_grow import noise, signed


def grow(r, h):
    rng = np.random.default_rng(r['seed']); L, W, H = r['size']; g = np.array([L, W, H]) / 2 + np.array([0.45, 0.6, 0.25 + 3 * r.get('wander', 0)]); n = np.ceil(2 * g / h).astype(int); lo = -h * n / 2; X, Y, Z = np.meshgrid(*[(lo[k] + h * np.arange(n[k])).astype(np.float32) for k in range(3)], indexing='ij', sparse=True); shape = tuple(n)
    big, mid = noise(shape, [L * 0.45, W * 0.6, H * 0.9], h, rng), noise(shape, 0.32, h, rng); flat = noise(shape[:2], L * 0.5, h, rng)[..., None]
    e, soft = [-H / 2 - 0.3], [False]
    while e[-1] < H / 2: q = not soft[-1] and rng.random() < 0.6; e.append(e[-1] + (rng.uniform(0.03, 0.05) if q else H * rng.uniform(0.16, 0.42))); soft.append(bool(q))
    if 'beds' in r: b_ = np.cumsum([0.0] + r['beds']); e = [-H / 2 - 0.3] + list(-H / 2 + H * b_[1:-1] / b_[-1]) + [H / 2 + 0.3]; soft = [False] + [b < 0.07 for b in r['beds']]
    e, soft = np.array(e), np.array(soft[1:]); q = Z + 0.04 * H * flat + (r['wander'] * noise(shape[:2], L * 0.33, h, rng)[..., None] if r.get('wander') else 0); bed = np.clip(np.searchsorted(e, q, side='right') - 1, 0, len(soft) - 1); rise = np.clip((q - e[bed]) / np.diff(e)[bed], 0, 1).astype(np.float32); bed = np.broadcast_to(bed, shape); st = r.get('step', 0.08)
    w1, w2 = rng.uniform(0.10, 0.28, 2) * rng.choice([-1, 1], 2); d = np.minimum(H / 2 - q - 0.02 * mid - 0.05 * np.clip(big, -1.2, 1.2) - H * np.maximum(0, w1 * X / L * 2 + w2 * Y / W * 2), q + H / 2 - 0.02 * mid); a = np.radians(r.get('skew', 72)); up = np.clip((Z + H / 2) / H, 0, 1); lost = r.get('lost', 0.3) * L * ND.gaussian_filter1d(np.sort(rng.random(len(soft))), 0.6)
    runs = np.clip(1 - r['fade'] * (0.9 - 1.3 * noise(shape, [L * 0.28, L * 0.28, H * 0.5], h, rng)), 0, 1) if r.get('fade') else 1.0
    for k, (c, s, out) in enumerate(((1, 0, L), (-1, 0, L), (np.cos(a), np.sin(a), W), (-np.cos(a), -np.sin(a), W))):      # four sides: two families of joints, each layer at its own length
        own = rng.uniform(-1, 1, len(soft)) * st + np.where(soft, 0.35 * st + 0.02, 0) + (lost if k == 0 else 0); lean = rng.uniform(-0.22, 0.22); d = np.minimum(d, out / 2 - X * c - Y * s - lean * Z - own[bed] * runs - 0.06 * W * np.clip(big, -1.3, 1.3) - 0.015 * mid)
    c = rng.uniform(0.25, 0.4, 2); d = np.minimum(d, (L / 2 * (1 - c[0]) + W / 2 * (1 - c[1]) - (X * 0.8 - Y * 0.75)) * 0.75 + 0.05 * mid); d = np.minimum(d, (L / 2 * (1 - c[1]) + W / 2 * (1 - c[0]) + (X * 0.7 - Y * 0.85)) * 0.75 - 0.35 * Z + 0.05 * mid)      # two corners went long ago
    for _ in range(r.get('bites', 0)):      # a corner or a length of edge that broke off: a bowed face across it, never the same slant twice
        v = rng.normal(size=3) * [1, 1, 0.8]; v /= np.linalg.norm(v); t = np.abs(v[0]) * L / 2 + np.abs(v[1]) * W / 2 + np.abs(v[2]) * H / 2; d = np.minimum(d, t * rng.uniform(0.60, 0.74) - (X * v[0] + Y * v[1] + Z * v[2]) + 0.05 * W * np.clip(big, -1.2, 1.2) + 0.02 * mid)
    d = signed(d > 0, h); w = r.get('worn', 0.06); d = signed(d > w, h) + w; d = np.minimum(d, 0.6); seam = np.exp(-(np.minimum(rise, 1 - rise) * np.diff(e)[bed] / 0.018) ** 2) * 0.016 * np.clip(0.6 + 0.6 * mid, 0, 1) * runs; d = ND.gaussian_filter((d - seam - 0.012 * np.where(soft[bed], 1, 0) + 0.008 * mid).astype(np.float32), 0.02 / h)
    lab, c = ND.label(d > 0); u = np.bincount(lab.ravel()); u[0] = 0; d = np.where((lab > 0) & (lab != u.argmax()), -h, d); fresh = np.clip((X - L / 2 + lost[bed] + 0.25) / 0.2, 0, 1) * r.get('fresh', 0.5)
    old = r.get('old', 0.0)      # m: lain there for years: every edge and corner round, as much stone as before
    if old:
        v0 = (d > 0).sum(); f = signed(d > 0, h); d0 = signed(f > 0.09, h) + 0.09; f = np.clip(d0, -0.35, 0.35); f = ND.gaussian_filter(f.astype(np.float32), old / h); f = f - np.quantile(f, 1 - v0 / f.size); lump = noise(shape, 0.2, h, rng); f = f + 0.012 * lump + 0.02 * mid; d = signed((f > 0) & (d0 > -0.05), h).astype(np.float32); d = ND.gaussian_filter(d, 0.015 / h)
    part = 2 / max(len(soft), 2)      # its colour and lines go by two broad layers: with lines in every thin one a stone was a stack of planks
    return dict(d=np.clip(d, -0.3, 0.3).astype(np.float32), lo=lo, h=h, run=(np.full(shape, 0.5) if old else np.clip((bed + rise) * part, 0, 1.999)).astype(np.float32), fresh=np.broadcast_to(fresh, shape).astype(np.float32), soft=np.zeros(2, bool), thick=np.full(2, H / 2), young=np.zeros(shape, np.uint8), owner=np.zeros(shape, np.int8), **(dict(rough=np.full(shape, 0.75, np.float32) * np.clip(0.4 + 0.8 * up, 0, 1).astype(np.float32), cleft=np.zeros(shape, np.float32), grit=1.0, mottle=0.8, form=0.8) if old else {}))


def paint(z, seed, h):      # a large block's own stone: rough where a slow noise says so, its two broad layers a little apart in tone
    rng = np.random.default_rng(seed); s = z['d'].shape; n = noise(s, [0.9, 0.9, 0.45], h, rng) + 0.35 * noise(s, [0.3, 0.3, 0.2], h, rng); b = len(z['soft'])
    z.update(rough=np.clip(0.4 + 0.5 * n, 0, 1).astype(np.float32), tone=np.clip(0.52 + 0.18 * rng.normal(size=b), 0.3, 0.8), kind=np.clip(0.34 + 0.1 * rng.normal(size=b), 0.15, 0.55), grit=0.9, form=0.5, mottle=0.35, seam=0.9)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.02); a = ap.parse_args(); r = json.load(open(a.record)); z = grow(r, a.cell); 'paint' in r and paint(z, r['paint'], a.cell); np.savez(a.out, **z); print(a.out, z['d'].shape, '%.2f m3' % ((z['d'] > 0).sum() * a.cell ** 3))

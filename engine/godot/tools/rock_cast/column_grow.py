#!/usr/bin/env python3
"""column_grow.py 0.1.0 (caves thread, 2 Jan 2027): a pillar of dripstone as water builds it, at its true size: a field for stone_skin.py.

A small dripstone stretched to ten metres was one smooth lump, and in the First Cave it is the nearest bare rock she passes. In a real one (reference/real_caves_dec28/017, 018, 025.jpg) water ran down it for ages:
it is a bundle of rounded strands with deep grooves between, some end in a tip on the way down, others grew up from the floor; here and there the flow spread into a skirt like a bell and dripped off its torn edge. The two halves met somewhere, never in the middle.
usage: column_grow.py <record.json> <out.npz> [--cell .05]      then stone_skin.py <out.npz> <name> <dir>, rock_field.py
record: "seed", "high" m, "columns": [{"at": [x, y], "r": waist m, "waist": 0..1 of its height, "top", "foot": how much wider its ends are (x r), "strands": n, "lean": [x, y] m from foot to top, "sand": m up where the sand lies (its foot widens down to there, not to a buried end), "mound": m,
"from", "to": 0..1 (a stump or a broken one), "skirts": [{"z": 0..1 its lower edge, "side": degrees, "wide": degrees, "out" m, "long" m}]}]"""
import argparse, json, os, sys
import numpy as np
from scipy import ndimage as ND
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from event_grow import signed


def line(rng, z, step, amp):      # a slow wander along the height
    k = np.arange(z[0] - 2 * step, z[-1] + 3 * step, step); return (amp * ND.gaussian_filter1d(np.interp(z, k, rng.normal(size=len(k))), 0.4 * step / (z[1] - z[0]))).astype(np.float32)


def join(a, b, k):      # the larger of two, with a fillet k metres wide
    s = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return a + (b - a) * s + k * s * (1 - s)


def column(c, rng, X, Y, z, H, d):
    t = z / H; w = c.get('waist', 0.6); r = c['r']; g0 = c.get('sand', 0.0) / H; R = r * (1 + c.get('top', 0.5) * np.clip((t - w) / (1 - w), 0, 1) ** 2.2 + c.get('foot', 0.6) * np.clip((w - t) / (w - g0), 0, 1.2) ** (4.5 if g0 > 0 else 2.6)) * (1 + line(rng, z, 1.3, 0.17)); lean = c.get('lean', [0, 0])
    cx, cy = [c['at'][k] + lean[k] * t + line(rng, z, 2.6, 0.10) for k in (0, 1)]; a, b = c.get('from', 0.0), c.get('to', 1.0); n = c.get('strands', 15); top = b * H + 0.0 if b > 0.99 else b * H + 0.45 * (X - c['at'][0]) - 0.3 * (Y - c['at'][1]) + 0.05 * np.sin(9 * X + 4 * Y) + 0.03 * np.sin(13 * Y - 5 * X)
    x, y = X[..., None] - cx, Y[..., None] - cy; rad = np.sqrt(x * x + y * y) + 1e-4; th = np.arctan2(y, x).astype(np.float32); own = np.where((t >= a) & (t <= (b if b > 0.99 else b + 0.1)), R * 0.80, -1.0) - rad
    th0 = np.cumsum(rng.uniform(0.45, 1.6, n)); th0 = th0 / th0[-1] * 2 * np.pi; gap = np.diff(np.concatenate([[th0[-1] - 2 * np.pi], th0])); best = np.full(own.shape, -9.0, np.float32)
    for k in range(n):      # the strands
        g = gap[k]; q = rng.random(); hi, lo = (1.0, rng.uniform(0.18, 0.72)) if q < 0.45 else (rng.uniform(0.3, 0.75), 0.0) if q < 0.65 else (1.0, 0.0)      # hangs, grew up from the floor, or runs all the way
        hi, lo = (min(hi, b), max(lo, a)) if b > 0.99 else (b + 0.1, a); rho = R * np.clip(0.62 * g, 0.13, 0.42) * (1 + line(rng, z, 0.9, 0.13)) * (1 + 0.25 * np.exp(-((z - lo * H - 0.5) / 0.45) ** 2) * (lo > 0.02)); tip = np.clip((z - lo * H) / (0.9 if lo > 0.02 else 1e-3), 0, 1) ** 0.6 * np.clip((hi * H - z) / (0.8 if hi < b - 0.01 else 1e-3), 0, 1) ** 0.5
        p = th0[k] + line(rng, z, 2.2, 0.10); out = R * rng.uniform(0.90, 1.06) - 0.45 * rho; s = np.where(tip > 0, rho * tip, -1.0) - np.sqrt((x - out * np.cos(p)) ** 2 + (y - out * np.sin(p)) ** 2); best = np.maximum(best, s)
    if c.get('mound'):      # what the drips built round its foot: low, wider on some sides, and the strands run out into it
        v = R * 0.62 + (0.28 * R + c['mound']) * (1 + 0.35 * np.sin(2 * th + 1.0) + 0.2 * np.sin(5 * th + 0.4)) * np.exp(-np.clip(z - c['sand'] + 0.25, -0.05, None) / 0.45) - rad; best = join(best, np.where(t <= b, v, -9.0).astype(np.float32), 0.22)
    for s in c.get('skirts', []):      # where the flow spread and dripped off
        e = (th - np.radians(s['side']) + np.pi) % (2 * np.pi) - np.pi; m = np.clip(1.25 - (np.abs(e) / np.radians(s['wide'] / 2)) ** 2, 0, 1); k = int(s.get('teeth', 7)); tc = np.cumsum(rng.uniform(0.35, 1.7, k)); tc = (tc / tc[-1] - 0.55) * np.radians(s['wide']); tw = np.radians(s['wide']) / k * rng.uniform(0.45, 1.1, k); tl = rng.uniform(0.05, 1.0, k) ** 1.4; hang = np.max([l * np.clip(1 - np.abs(e - q) / (1.4 * v), 0, 1) ** 1.7 for q, v, l in zip(tc, tw, tl)], 0); edge = s['z'] * H + s.get('torn', 0.7) * (0.6 - hang) + 0.9 * (1 - m) + 0.5 * s.get('tilt', 0) * e      # no two tips alike: even ones are toes
        up = (z - edge) / s['long']
        rr = R * 0.9 + s['out'] * m * np.clip(1 - up, 0, 1) ** 1.3 * (1 - 0.20 * (1 - hang)); v = np.minimum(rr - rad, (z - edge) * 0.8); v = np.where((m > 0) & (up < 1), v, -9); best = np.maximum(best, v)
    own = join(own, best, 0.05).astype(np.float32); own = own if b > 0.99 else np.minimum(own, top[..., None] - z); return join(d, own, 0.10).astype(np.float32)


def grow(r, h):
    rng = np.random.default_rng(r['seed']); H = r['high']; P = np.array([c['at'] + [c['r'] * (1 + max(c.get('top', .5), c.get('foot', .6))) + 0.7] for c in r['columns']]); lo = np.array([(P[:, 0] - P[:, 2]).min(), (P[:, 1] - P[:, 2]).min(), -0.25]); hi = np.array([(P[:, 0] + P[:, 2]).max(), (P[:, 1] + P[:, 2]).max(), H + 0.25])
    n = np.ceil((hi - lo) / h).astype(int); ax = [(lo[k] + h * np.arange(n[k])).astype(np.float32) for k in range(3)]; X, Y = np.meshgrid(ax[0], ax[1], indexing='ij'); d = np.full(n, -9.0, np.float32)
    for c in r['columns']: d = column(c, rng, X, Y, ax[2], H, d); rng.integers(7)
    d = np.minimum(d, np.minimum(ax[2], H - ax[2])); d = ND.gaussian_filter(np.clip(signed(d > 0, h) * 0.5 + np.clip(d, -2 * h, 2 * h) * 0.5, -0.6, 0.6), 0.7); l, c = ND.label(d > 0); u = np.bincount(l.ravel()); u[0] = 0; d = np.where((l > 0) & (l != u.argmax()), -h, d)
    groove = np.clip((ND.gaussian_filter((d > 0).astype(np.float32), 0.16 / h) - 0.52) / 0.25, 0, 1); b = 2; pr = np.random.default_rng(r['seed'] + 5)
    return dict(d=np.clip(d, -0.5, 0.5).astype(np.float32), lo=lo, h=h, run=np.full(n, 0.5, np.float32), fresh=np.zeros(n, np.float32), soft=np.zeros(b, bool), thick=np.full(b, 1.0), young=np.zeros(n, np.uint8), owner=np.zeros(n, np.int8), joints=0.0,      # one stone all through: a bed of its own for each strand drew a thin line along every groove
                tone=np.clip(0.50 + 0.13 * pr.normal(size=b), 0.3, 0.75), kind=np.clip(0.34 + 0.08 * pr.normal(size=b), 0.15, 0.5), rough=np.full(n, 0.35, np.float32), cleft=groove.astype(np.float32), grit=0.7, form=0.8, mottle=0.3, seam=0.0)


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('record'); ap.add_argument('out'); ap.add_argument('--cell', type=float, default=0.05); a = ap.parse_args(); z = grow(json.load(open(a.record)), a.cell); np.savez(a.out, **z); print(a.out, z['d'].shape, '%.1f m3' % ((z['d'] > 0).sum() * a.cell ** 3))

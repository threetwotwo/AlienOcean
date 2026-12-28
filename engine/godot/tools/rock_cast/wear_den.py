#!/usr/bin/env python3
"""wear_den.py 0.2.0 (rock cast, 28 Dec 2026): a broken hole in a rock's face, worn into a den: a low mouth that stands on the sand, leaning, its brow higher at one side, deep enough to be dark.

Made for the big cliff (v8_head_isle_p2): where one bed had broken out, a straight-cut niche was left, read as a garage door or a mouth. Its crest and outline, which frame the scene, are not touched: only the box is.
Works on the grown field before finish_head.py, in the piece's own axes, for a face that looks towards -z with "up" along -x (as that cliff lies in its field). First the hole is filled again from the face round it, then the den is worn in.
usage: wear_den.py <field.npz> <out.npz> [--record r.json]      record: seed; box [x0, y0, x1, y1] (what is renewed); at [x, y] (the mouth's foot); up (x of its brow); wide [left, right] m; deep m; crop [[x, y, z], [x, y, z]]
        mouth [[y, metres up], ...] (0.2.0) its outline drawn as a line round it, in place of the arch of "wide"; soft [least, most] m: how gently its rim rolls in, changing along it; floor [[y, share of deep], ...]; lips [[y, up, wide, high, out], ...]: a bed that stands out over it (+) or a piece that broke off beside it (-); beds m: how far the rim steps with the beds, dip: how they climb with y
Gary, 28 Dec, on the arch: "For any opening avoid making it too perfect/ mirrored. Openings need character:personality". So a mouth is drawn, not computed from a middle and two half widths: its high point sits off to one side, the two sides broke in different ways, and it is a crack here, a low slot there.
"""
import json, sys
import numpy as np
from scipy import ndimage as ND
BASE = dict(seed=56, box=[-6.75, -6.75, 0.9, -0.3], at=[-1.5, -2.75], up=-5.05, wide=[1.5, 2.35], deep=2.6, crop=[[-13, -9, -9], [1, 3, 2]])


def den(d, o, h, r):
    nx, ny, nz = d.shape

    def hills(s, seed): n = ND.gaussian_filter(np.random.default_rng(seed).standard_normal((nx, ny)), s / h); return n / n.std()
    S = d > 0; K = np.where(S.any(2), S.argmax(2), nz - 1); I, J = np.indices(K.shape); d1, d0 = d[I, J, K], d[I, J, np.maximum(K - 1, 0)]
    H = -((K - np.where((d1 > 0) & (d0 < 0), d1 / np.maximum(d1 - d0, 1e-6), 0)) * h + o[2]); m5 = ND.median_filter(H, 5); H = np.where(np.abs(H - m5) > 0.045, m5, H)      # how far the face stands out, over every cell
    X, Y = np.meshgrid(o[0] + np.arange(nx) * h, o[1] + np.arange(ny) * h, indexing='ij'); a, b = 0.35 * hills(1.0, r['seed']), 0.35 * hills(1.0, r['seed'] + 1); x0, y0, x1, y1 = r['box']
    hole = (X > x0) & (X < x1) & (Y > y0) & (Y < y1); P = np.where(hole, H[~hole & (X > x0 - 0.75) & (X < x1 - 0.9) & (Y > y0 - 0.25) & (Y < y1 + 1.3)].mean(), H); G = ND.zoom(P, 0.5, order=1); m = ND.zoom(hole.astype(np.uint8), 0.5, order=0) > 0
    for _ in range(3000): G = np.where(m, (np.roll(G, 1, 0) + np.roll(G, -1, 0) + np.roll(G, 1, 1) + np.roll(G, -1, 1)) / 4, G)
    P = np.where(hole, ND.zoom(G, (nx / G.shape[0], ny / G.shape[1]), order=1), H)
    cy = r['at'][1] + 0.22 * (X - r['at'][0]); half = np.where(Y < cy, *r['wide']) * (1 + 0.30 * b); v = np.clip(np.abs(Y - cy) / half, 0, 1.6)
    top = r['up'] + 0.75 * a + np.where(Y < cy, 1.7 * np.clip(v, 0, 1.3) ** 4.5, 2.1 * np.clip(v, 0, 1.3) ** 1.25) + 0.12 * (Y - cy); ins = np.clip((X - top) / 0.55, 0, 1) * np.clip((1.12 - v) / 0.42, 0, 1); ins = ins * ins * (3 - 2 * ins); D = r['deep'] * ins * (1 + 0.10 * b)
    if 'mouth' in r:
        up = r['at'][0] - X; q = np.array(r['mouth'], float); wob = hills(0.45, r['seed'] + 7); bd = up - r.get("dip", 0.3) * Y + 0.12 * b; e = np.cumsum(np.r_[0.0, np.random.default_rng(r['seed']).uniform(0.22, 0.62, 40)]) - 4; bi = np.clip(np.searchsorted(e, bd) - 1, 0, 39); bw = np.random.default_rng(r['seed'] + 3).uniform(-1, 1, 41)[bi]; bw = ND.gaussian_filter(bw, 0.05 / h) * r.get('beds', 0.14)
        y_, u_ = (Y + 0.10 * wob + bw).ravel(), (up + 0.07 * hills(0.4, r['seed'] + 8)).ravel(); inn = np.zeros(y_.size, bool); far = np.full(y_.size, 99.0)
        for (ya, ua), (yb, ub) in zip(q, np.roll(q, -1, 0)):
            inn ^= ((ua > u_) != (ub > u_)) & (y_ < (yb - ya) * (u_ - ua) / (ub - ua + 1e-9) + ya); k = np.clip(((y_ - ya) * (yb - ya) + (u_ - ua) * (ub - ua)) / ((yb - ya) ** 2 + (ub - ua) ** 2 + 1e-9), 0, 1); far = np.minimum(far, np.hypot(y_ - ya - k * (yb - ya), u_ - ua - k * (ub - ua)))
        sd = ND.gaussian_filter(np.where(inn, far, -far).reshape(X.shape), 0.08 / h); so = np.interp(hills(0.9, r['seed'] + 9), [-1.2, 1.2], r.get('soft', [0.25, 0.9])); ins = np.clip(sd / so + 0.15, 0, 1); ins = ins * ins * (3 - 2 * ins); fl = np.array(r.get('floor', [[-99, 1], [99, 1]]), float); D = r['deep'] * ins * np.interp(Y, fl[:, 0], fl[:, 1]) * (1 + 0.12 * b)
        for ly, lu, lw, lh, lo_ in r.get('lips', []): t = np.clip(1.25 - np.sqrt(((Y - ly + 0.15 * wob) / lw) ** 2 + ((up - lu - r.get("dip", 0.3) * (Y - ly) + 0.10 * b) / lh) ** 2), 0, 1) / 0.5; D = D - lo_ * np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)) * (1 - ins if lo_ > 0 else 1)
    D = D + 0.12 * np.exp(-((X - (r['up'] - 1.0 + 0.10 * Y + 0.3 * b)) / 0.22) ** 2) * np.clip((Y - y0 - 0.45) / 1.5, 0, 1) * np.clip((y1 - 0.6 - Y) / 1.2, 0, 1)      # one worn seam over the brow
    edge = ND.distance_transform_edt(hole) * h; inner = (X > x0 + 0.55) & (X < r['up'] + 0.45) & (Y > y0 + 0.75) & (Y < y1 - 0.7); fine = ND.gaussian_filter(inner.astype(float), 0.2 / h) * np.clip(H - ND.gaussian_filter(H, 0.3 / h), -0.06, 0.06)      # the old face's own grain stays over the brow
    w = np.clip(edge / 0.5, 0, 1); w = w * w * (3 - 2 * w); N = H * (1 - w) + (P - D + 0.05 * hills(0.35, r['seed'] + 5) + fine) * w; N = np.where(hole, ND.gaussian_filter(N, 0.09 / h), N)
    z = o[2] + np.arange(nz)[None, None] * h; gx, gy = np.gradient(ND.gaussian_filter(N, 1), h); new = np.clip((z + N[..., None]) / np.sqrt(1 + gx ** 2 + gy ** 2)[..., None], -0.6, 0.6)
    deep = np.clip((z + N[..., None] - 0.7) / 0.5, 0, 1); on = ND.gaussian_filter(np.clip((edge - 0.05) / 0.35, 0, 1), 1)[..., None] * (1 - deep); on = np.where(z + N[..., None] < -0.45, np.clip(edge / 0.3, 0, 1)[..., None], on); on = np.where(z + np.maximum(H, N)[..., None] < -0.7, 0, on)
    return np.where(hole[..., None], d * (1 - on) + new * on, d).astype(np.float32)


def main():
    a = sys.argv; r = dict(BASE, **(json.load(open(a[a.index('--record') + 1])) if '--record' in a else {})); z = dict(np.load(a[1])); h, st = float(z['h']), float(z['step']) if 'step' in z else 1.0; lo = np.array(z['lo'], float); c = np.array(r['crop'], float)
    i, j = np.floor((c[0] - lo) / h).astype(int), np.ceil((c[1] - lo) / h).astype(int); s = tuple(slice(p, q) for p, q in zip(i, j)); old = z['d'][s].astype(np.float32) * st; new = den(old, lo + i * h, h, r)
    z['d'][s] = np.round(new / st).astype(z['d'].dtype) if st != 1.0 else new; np.savez_compressed(a[2], **z); print('DEN', {'taken_m3': round(float(((old > 0) & (new <= 0)).sum() * h ** 3), 1), 'added_m3': round(float(((old <= 0) & (new > 0)).sum() * h ** 3), 1)})


if __name__ == '__main__': main()

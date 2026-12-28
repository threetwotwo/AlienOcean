#!/usr/bin/env python3
"""split_grow.py 0.2.0 (rock cast, 28 Dec 2026): one big rock that broke in two long ago: both faces of the break match, one half leans away, and the gap is a way through.

Two blind judges on the broken formations: "one can't see that the pieces once belonged together". So they are not two rocks set side by side: one crag is grown (room_grow.py's, without its well), cut along one bent face, and the smaller half is turned about its foot and slid.
usage: split_grow.py <record.json> <out_a.npz> <out_b.npz> [--cell .08]
record: whole {room_grow.py's record of a "shaft"; its well is shut}, cut {at m along x from the middle, lean (x a metre up), bend m, seed}, fall {tilt degrees, slide m, sink m, twist degrees}, wear m (the break's own edges), blunt m (how round every tip ends), peak [left, right] m, fall_off [left, right] m a metre away from the break, cracks {crack.py's record}, foot {high m: under this height a half may not draw in on its way down, flare m a metre, lump m}: a rock that broke where it stood is broad where it meets the sand; without it the halves stood like loose teeth
"""
import json, sys
import numpy as np
from scipy import ndimage as ND
from crack import crack, noise
from room_grow import grow


def stands(w, h):
    """the whole from a rock that is there already, as it stands in the level: field (its stored field), at (its twelve numbers), from [x, y, z] (the new piece's origin), turn (degrees: the new x axis is the way the halves part), size [x, y, z] half widths and height"""
    q = np.load(w['field']); A = np.array(w['at'], float).reshape(3, 4); t = np.radians(w.get('turn', 0)); R = np.array([[np.cos(t), -np.sin(t), 0], [np.sin(t), np.cos(t), 0], [0, 0, 1]]); s = w['size']; lo = np.array([-s[0], -s[1], 0.0]); n = np.ceil(np.array([2 * s[0], 2 * s[1], s[2]]) / h).astype(int); k = np.linalg.norm(A[:, 0])
    P = np.stack(np.meshgrid(*[lo[i] + h * np.arange(n[i]) for i in range(3)], indexing='ij')).reshape(3, -1); P = np.linalg.solve(A[:, :3], R @ P + np.array(w['from'])[:, None] - A[:, 3:]); d = ND.map_coordinates(q['d'].astype(np.float32), (P - q['lo'][:, None]) / float(q['h']), order=1, mode='nearest').reshape(n) * float(q['step'] if 'step' in q else 1) * k
    near = np.abs(d) > 0.25; e = (ND.distance_transform_edt(d > 0) - ND.distance_transform_edt(d <= 0)) * h; return dict(d=np.where(near, e, d).astype(np.float32), lo=lo, h=h)


def main():
    a = sys.argv; r = json.load(open(a[1])); h = float(a[a.index('--cell') + 1]) if '--cell' in a else 0.08; w = {'seed': 5, **r['whole']}; q = stands(w, h) if 'field' in w else grow({'kind': 'shaft', 'well': -9.0, 'mouths': [], 'rooms': [], 'shelves': [], **w}, h); d, lo = q['d'], q['lo']; n = d.shape; c, f, W = r['cut'], r['fall'], r.get('wear', 0.22)
    X, Y, Z = np.meshgrid(*[lo[k] + h * np.arange(n[k], dtype=np.float32) for k in range(3)], indexing='ij'); rng = np.random.default_rng(c.get('seed', 5)); I = np.indices(n).reshape(3, -1); bent = c.get('bend', 0.7) * noise(n, h, 4.0, rng, I).reshape(n) + 0.10 * noise(n, h, 1.1, rng, I).reshape(n)
    s = (X - c['at'] - c.get('lean', 0.12) * Z - bent) / np.sqrt(1 + c.get('lean', 0.12) ** 2); foot = 0.0
    sm = lambda p, t: (lambda u: p * (1 - u) + t * u - 0.5 * W * u * (1 - u))(np.clip(0.5 + 0.5 * (p - t) / (0.5 * W), 0, 1))      # both at once, the edge between them worn round
    fall_ = r.get('fall_off', [0.0, 0.0]); hi = r.get('peak', [99.0, 99.0]); roof = lambda t, k, hi: (hi + 0.35 * bent - k * np.clip(t - 0.8, 0, 99) - Z) / np.sqrt(1 + k * k)      # each half is highest at the break and falls away from it: two peaks on one half were a cat's ears
    left, right = sm(sm(d, -s), roof(-s, fall_[0], hi[0])), sm(sm(d, s), roof(s, fall_[1], hi[1]))
    t, k = np.radians(f.get('tilt', 9)), np.radians(f.get('twist', 0)); R = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]]) @ np.array([[np.cos(k), -np.sin(k), 0], [np.sin(k), np.cos(k), 0], [0, 0, 1]])
    p0 = np.array([c['at'] + c.get('lean', 0.12) * foot, 0, foot]); T = p0 + [f.get('slide', 1.8), f.get('side', 0.0), -f.get('sink', 0.3)]; e = 4.0; m = np.ceil((np.array(n) * h + [e, 0, 0]) / h).astype(int); o = np.stack(np.meshgrid(*[lo[k_] + h * np.arange(m[k_], dtype=np.float32) for k_ in range(3)], indexing='ij'), 0).reshape(3, -1)
    back = R.T @ (o - T[:, None]) + p0[:, None]; right = ND.map_coordinates(right, (back - lo[:, None]) / h, order=1, mode='constant', cval=-0.6).reshape(m).astype(np.float32)
    ball = r.get('blunt', 0.55); sg = lambda m_: ((ND.distance_transform_edt(m_) - ND.distance_transform_edt(~m_)) * h).astype(np.float32)      # what is thinner than two balls breaks off, tips end round: no hook, no blade
    for name, x, sd in ((a[2], left, 1), (a[3], right, 2)):
        y = sg(x > 0); y = sg(y > ball) + ball; keep = np.clip((Z.min() + 1.2 - (lo[2] + h * np.arange(x.shape[2])[None, None])) / 0.6, 0, 1); x = ND.gaussian_filter(np.where(y < x, y, np.minimum(x, y + 0.12)), 0.9) * (1 - keep) + x * keep
        if 'foot' in r:
            b = r['foot']; g = lo[2] + h * np.arange(x.shape[2]); top = b.get('high', 3.5) + 0.8 * noise(x.shape[:2] + (1,), h, 3.0, rng, np.indices(x.shape[:2] + (1,)).reshape(3, -1)).reshape(x.shape[:2]); lump = b.get('lump', 0.25) * noise(x.shape, h, 1.4, rng, np.indices(x.shape).reshape(3, -1)).reshape(x.shape); y = x.copy()
            for i in range(x.shape[2] - 2, -1, -1): on = np.clip((top - g[i]) / 1.2, 0, 1); y[:, :, i] = np.maximum(y[:, :, i], y[:, :, i + 1] + h * (b.get('flare', 0.12) - 1.6 * (1 - on)))
            x = ND.gaussian_filter(np.where(y > x + 0.02, y + lump * np.clip((y - x) / 0.5, 0, 1), x), 1.2); x = np.maximum(x, y - 0.5)
        x = crack(np.clip(x, -0.8, 0.8), h, lo, {**dict(seed=w['seed'] + sd, beds=1.5, plates=3.0, depth=0.16, width=0.07, step=0.03, weak=0.08, show=0.35), **r.get('cracks', {})}); lab, z = ND.label(x > 0); b = np.bincount(lab.ravel()); b[0] = 0; x = np.where((lab > 0) & (lab != b.argmax()), -h, x); g = np.argwhere(x > 0)
        np.savez_compressed(name, d=x.astype(np.float32), h=h, lo=lo); print('SPLIT', name, np.round((g.max(0) - g.min(0)) * h, 1).tolist(), 'm', round(len(g) * h ** 3), 'm3')


if __name__ == '__main__': main()

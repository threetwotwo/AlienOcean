#!/usr/bin/env python3
"""sand_over_floor.py 0.1.0 (caves thread, 2 Jan 2027): lets the sand win where a carved room's own rock floor lies at the sand's height.

A room cut out of one body of rock (canyons_level.py, rooms) brings a floor of its own, laid at the same height as the place's ground. The two cut through each other in sharp scraps all along her way.
Here the sand is raised over that floor, `over` m at least, as smooth as sand lies, and meets the room's walls where they turn up. Nothing else of the ground moves.
usage: sand_over_floor.py <rock.bin of mesh_dump.gd> <profile.json> <out.b64> --way "x,y;x,y;..." [--wide 5] [--over .16] [--most 1.3] [--side .3] [--life profile.json] [--dry]      prints what it raises and the room left above the sand"""
import argparse, base64, json, os
import numpy as np
from scipy import ndimage as ND


def read(p):
    r = json.load(open(p)); g = r['ground']; f = os.path.normpath(os.path.join(os.path.dirname(p), g['file'])); return g, np.frombuffer(base64.b64decode(open(f).read()), '<i2').reshape(g['ny'], g['nx']) / 100.0


def points(T, rng, per=80):      # points spread evenly over triangles
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1) + 1e-9; i = np.repeat(np.arange(len(T)), np.ceil(a / 2 * per).astype(int)); r = rng.random((len(i), 2)); o = r.sum(1) > 1; r[o] = 1 - r[o]
    return T[i, 0] + r[:, :1] * (T[i, 1] - T[i, 0]) + r[:, 1:] * (T[i, 2] - T[i, 0]), np.abs(n[i, 2] / a[i])


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument(k) for k in ('rock', 'profile', 'out')]; ap.add_argument('--way', required=True)
    for k, v in (('wide', 5.0), ('over', .16), ('most', 1.3), ('side', .3)): ap.add_argument('--' + k, type=float, default=v)
    ap.add_argument('--life', help='write the record without the corals the sand buries'); ap.add_argument('--dry', action='store_true'); a = ap.parse_args(); g, H = read(a.profile); x0, y0 = g['x0'], g['y0']; h = .25
    W = np.array([[float(q) for q in p.split(',')] for p in a.way.split(';')]); L = np.concatenate([p + (q - p) * np.linspace(0, 1, 40)[:, None] for p, q in zip(W, W[1:])])
    V = np.fromfile(a.rock, '<f4').reshape(-1, 3, 3); V = np.stack([V[..., 0], -V[..., 2], V[..., 1]], -1); lo, hi = W.min(0) - a.wide - 2, W.max(0) + a.wide + 2
    V = V[((V[..., 0].max(1) > lo[0]) & (V[..., 0].min(1) < hi[0]) & (V[..., 1].max(1) > lo[1]) & (V[..., 1].min(1) < hi[1]))]; P, nz = points(V, np.random.default_rng(0))
    n = np.ceil((hi - lo) / h).astype(int); I = np.floor((P[:, :2] - lo) / h).astype(int); k = ((I >= 0) & (I < n)).all(1); P, nz, I = P[k], nz[k], I[k]; at = lambda Z, x, y: ND.map_coordinates(Z, [np.asarray(y) - y0, np.asarray(x) - x0], order=1)
    C = np.stack(np.meshgrid(*[lo[j] + (np.arange(n[j]) + .5) * h for j in (0, 1)], indexing='ij'), -1); far = np.sqrt(((C[:, :, None] - L[None, None, ::4]) ** 2).sum(-1)).min(-1); near = far < a.wide
    d = P[:, 2] - at(H, P[:, 0], P[:, 1]); F = np.full(n, -99.0); q = (nz > .9) & (d > -.6) & (d < np.interp(far[tuple(I.T)], [1.2, 2.8], [a.most, a.side]))      # a bench along the wall that stands clear of the sand stays rock
    np.maximum.at(F, tuple(I[q].T), P[q, 2]); F[~near] = -99
    lab, _ = ND.label(ND.binary_closing(F > -90, iterations=1)); on = np.unique(lab[tuple(np.clip(np.floor((L - lo) / h).astype(int), 0, n - 1).T)]); floor = (F > -90) & np.isin(lab, on[on > 0])      # the floor she swims over, not a ledge beside it
    # the ground's own grid: every node near the floor stands `over` above the highest floor within reach, then as smooth as sand lies, never lower
    c = C[floor]; z = F[floor] + a.over; i, j = c[:, 1] - y0, c[:, 0] - x0; i0, j0 = np.floor(i).astype(int), np.floor(j).astype(int); fi, fj = i - i0, j - j0; corners = [(i0 + p_, j0 + q_, (fi if p_ else 1 - fi) * (fj if q_ else 1 - fj)) for p_ in (0, 1) for q_ in (0, 1)]
    S, M = np.zeros(H.shape), np.zeros(H.shape)
    for r, q_, w in corners: np.add.at(S, (r, q_), w * z); np.add.at(M, (r, q_), w)
    m = M > .05; new = np.where(m, ND.gaussian_filter(S, .7) / np.maximum(ND.gaussian_filter(M, .7), 1e-6), H)      # the floor's own run, smoothed
    for _ in range(60):      # where the floor still looks out the nodes round it rise, each by its share
        lack = np.maximum(z - .06 - sum(new[r, q_] * w for r, q_, w in corners), 0); up = np.zeros(H.shape); [np.maximum.at(up, (r, q_), w * lack) for r, q_, w in corners]; new = new + up * .7
    new = np.maximum(new, H); up = np.where(m, np.clip(new - H, 0, 1.0), 0); rim = ND.binary_dilation(m, iterations=2) & ~m; new = np.where(rim, H + .7 * ND.maximum_filter(up, 3), new)      # it runs on into the walls, not down a step at their feet; never more than the floor beside it rose
    roof = np.full(n, 99.0); u = (d > 1.6) & (nz > .5); np.minimum.at(roof, tuple(I[u].T), P[u, 2]); Z = at(new, C[..., 0], C[..., 1]); gone = floor & (F > Z - .04); room = (roof - Z)[floor & (far < .8)]
    print('raised %d nodes, mean %.2f m, most %.2f m; rock floor still within 4 cm or above: %d of %d cells (before %d); room over the sand on her way: least %.1f m, before %.1f' % ((new > H + .01).sum(), (new - H)[new > H + .01].mean(), (new - H).max(), gone.sum(), floor.sum(), (floor & (F > at(H, C[..., 0], C[..., 1]) - .04)).sum(), room.min(), (roof - at(H, C[..., 0], C[..., 1]))[floor & (far < .8)].min()))
    if a.dry: return
    open(a.out, 'w').write(base64.b64encode(np.round(new * 100).astype('<i2').tobytes()).decode())
    if a.life:      # a coral that would stand mostly in sand goes: corals live on rock
        t = open(a.profile).read(); r = json.loads(t); L = r['forest']['life']; Q = np.array([e[1] for e in L]); deep = at(new, Q[:, 0], Q[:, 1]) - Q[:, 2]; was = at(H, Q[:, 0], Q[:, 1]) - Q[:, 2]; out = (deep - was > .02) & (deep > .25 * np.array([e[3] for e in L])) & (deep < 3); r['forest']['life'] = [e for e, o in zip(L, out) if not o]
        open(a.life, 'w').write(json.dumps(r, separators=(',', ':')) + ('\n' if t.endswith('\n') else '')); print('corals', len(L), 'taken out', int(out.sum()), 'still standing a little in the sand', int(((deep > .05) & (deep - was > .02) & ~out).sum()))


if __name__ == '__main__': main()

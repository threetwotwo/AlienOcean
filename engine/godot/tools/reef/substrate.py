#!/usr/bin/env python3
"""substrate.py <skin.json> <grow.json> [--max 0.35] [--list N]: world rule R16 hard ground (Gary 13 Dec: corals and fans never grow
straight from sand) for SurfGrow colonies. For each colony base (x, y, z in the skin frame) finds the nearest skin triangle (exact
point-triangle distance over the k nearest centroids) and reports what it roots on:
  rock  = a rock-piece triangle (index >= skin.rock_from)
  sand  = the ground grid or a sand skirt (index < rock_from), with no rock within half the drawn foot radius (ds x r / 2, ds 1.17)
  none  = no skin within --max m (floating; the build seat check drops these)
Sand dwellers (halimeda, turtle_grass, seagrass, free-living kinds in SAND_OK) are exempt. Prints per-kind counts and an R16 line;
exit 1 when any non-exempt colony roots on sand. Writes <grow>.substrate.json (per-colony verdicts) with --write.
Same nearest-face idea as buried.py SIGNED=1 (the agreed buried bar)."""
import json, sys, math, collections
import numpy as np
from scipy.spatial import cKDTree

SAND_OK = {'halimeda', 'turtle_grass', 'seagrass', 'fungia', 'free_living'}
def closest(p, a, b, c):  # Ericson, real-time collision detection 5.1.5, vectorised over triangles
    ab, ac, ap = b - a, c - a, p - a
    d1, d2 = (ab * ap).sum(1), (ac * ap).sum(1)
    bp = p - b; d3, d4 = (ab * bp).sum(1), (ac * bp).sum(1)
    cp = p - c; d5, d6 = (ab * cp).sum(1), (ac * cp).sum(1)
    va, vb, vc = d3 * d6 - d5 * d4, d5 * d2 - d1 * d6, d1 * d4 - d3 * d2
    den = va + vb + vc; den[den == 0] = 1e-12
    v, w = vb / den, vc / den
    q = a + ab * v[:, None] + ac * w[:, None]
    m = (d1 <= 0) & (d2 <= 0); q[m] = a[m]
    m = (d3 >= 0) & (d4 <= d3); q[m] = b[m]
    m = (d6 >= 0) & (d5 <= d6); q[m] = c[m]
    m = (vc <= 0) & (d1 >= 0) & (d3 <= 0); t = d1 / np.where(d1 - d3 == 0, 1e-12, d1 - d3); q[m] = (a + ab * t[:, None])[m]
    m = (vb <= 0) & (d2 >= 0) & (d6 <= 0); t = d2 / np.where(d2 - d6 == 0, 1e-12, d2 - d6); q[m] = (a + ac * t[:, None])[m]
    m = (va <= 0) & ((d4 - d3) >= 0) & ((d5 - d6) >= 0); t = (d4 - d3) / np.where((d4 - d3) + (d5 - d6) == 0, 1e-12, (d4 - d3) + (d5 - d6))
    q[m] = (b + (c - b) * t[:, None])[m]
    return np.linalg.norm(q - p, axis=1)


class Ground:
    """skin -> verdict(colony row [kind, x, y, z, nx, ny, nz, r]) = ('rock' | 'sand' | 'none', distance m)."""
    def __init__(self, skin, maxd=0.35, k=48, ds=1.17):
        P = np.asarray(skin['pos'], float).reshape(-1, 3); I = np.asarray(skin['idx'], np.int64).reshape(-1, 3)
        self.RF = skin.get('rock_from', len(I)); self.A, self.B, self.C = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
        self.tree = cKDTree((self.A + self.B + self.C) / 3); self.maxd, self.k, self.ds = maxd, k, ds
    def verdict(self, c):
        A, B, C, RF = self.A, self.B, self.C, self.RF
        p = np.array(c[1:4], float); _, ii = self.tree.query(p, k=self.k); ii = np.atleast_1d(ii)
        d = closest(p, A[ii], B[ii], C[ii]); j = int(np.argmin(d)); t, dist = int(ii[j]), float(d[j])
        v = 'none' if dist > self.maxd else ('rock' if t >= RF else 'sand')
        if v == 'sand':     # sand laps a foot that grips rock (seat SAND LAPS): rock within half the drawn foot radius of the base counts as rooted on rock
            rk = ii[ii >= RF]
            if len(rk) and closest(p, A[rk], B[rk], C[rk]).min() <= max(0.05, 0.5 * self.ds * (c[7] if len(c) > 7 else 0.1)): v = 'rock'
        return v, dist

if __name__ == '__main__':
    a = sys.argv[1:]
    opt = lambda k, d: type(d)(a[a.index(k) + 1]) if k in a else d
    LIST = opt('--list', 0)
    skin, grow = json.load(open(a[0])), json.load(open(a[1]))
    G = Ground(skin, opt('--max', 0.35), opt('--k', 48), opt('--ds', 1.17))
    cols = [(cell, c) for cell, L in grow['cells'].items() for c in L]
    by = collections.defaultdict(collections.Counter); out = []; bad = []
    for cell, c in cols:
        k = c[0]; v, dist = G.verdict(c)
        by[k][v] += 1; out.append([k, *c[1:4], v, round(dist, 3)])
        if v == 'sand' and k not in SAND_OK: bad.append((k, c[1:4], dist, c[7] if len(c) > 7 else None))
    for k in sorted(by): print(f'{k:16s} ' + '  '.join(f'{v} {by[k][v]}' for v in ('rock', 'sand', 'none')) + ('  (sand dweller)' if k in SAND_OK else ''))
    n = sum(1 for _, c in cols if c[0] not in SAND_OK)
    print(f'R16 substrate (colonies): {n - len(bad)}/{n} sessile colonies on hard ground, {len(bad)} on sand' + (' PASS' if not bad else ' FAIL'))
    for b in bad[:LIST]: print('  SAND', b[0], [round(x, 2) for x in b[1]], 'r', b[3])
    if '--write' in a: json.dump(out, open(a[1].replace('.json', '') + '.substrate.json', 'w'))
    sys.exit(1 if bad else 0)

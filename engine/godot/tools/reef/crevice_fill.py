#!/usr/bin/env python3
"""crevice_fill.py <skin> <base grow> <keep skin> <out grow> x,y,r:cover:zbare [...]: small encrusters and rosettes clustered in the crevices of
one rock, thinning to bare lit crowns (coherence lead 14 Dec, v069 pair: hero rock lower shelf, undercut and left boulder nearly bare vs r7c).

The field drives the distribution, not hand-placed spots. Each rock triangle in the circle gets a settlement weight:
  crevice  = how far the rock within 0.3 m stands above the triangle's tangent plane (a groove or the foot of a step: shelter, less grazing)
  undercut = faces turned down (nz < -0.2: shade-tolerant encrusters and cups, Done 1982)
  crown    = lit tops (nz > 0.8 above zbare) get none: the sunlit crown stays bare stone.
Colonies are thrown by weight with a size spectrum (drawn r 0.06-0.18 m, lognormal) and a standoff to every live colony of the base grow and to
each other. The process stops when the circle's rock cover (region_cover.py measure) reaches the target. Kinds: crust (encrusting), cup_coral and
wall_plates (rosettes). build_cells drapes all three onto the rock. Keep spheres (keep skin: items seated hard) are respected. The output holds
only the new rows; compose_regions.py --add appends them, so no slot of the base moves."""
import json, math, sys
import numpy as np
from scipy.spatial import cKDTree
YAW, AX, AZ = 0.92806851863861, 24.0, 20.0
c0, s0 = math.cos(-YAW), math.sin(-YAW)
def lay(X, Y): gx, gz = X - AX, -Y - AZ; return c0 * gx + s0 * gz, -(-s0 * gx + c0 * gz)
S = json.load(open(sys.argv[1])); G = json.load(open(sys.argv[2])); KF = json.load(open(sys.argv[3])).get('keep_free', []); out = sys.argv[4]
DS = 1.17; SY = S['surface_y']; rng = np.random.default_rng(70)
P = np.array(S['pos']).reshape(-1, 3); I = np.array(S['idx']).reshape(-1, 3)[S['rock_from']:]
A, B, C = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; cen = (A + B + C) / 3; nrm = np.cross(B - A, C - A); ar = np.linalg.norm(nrm, axis=1) / 2; nrm /= np.linalg.norm(nrm, axis=1)[:, None] + 1e-12
L = np.array([lay(x, y) for x, y in cen[:, :2]]); z = cen[:, 2] + SY
T = cKDTree(cen)
live = [r for k in G['cells'] for r in G['cells'][k] if r[7] > 0 and r[0] not in ('halimeda', 'turtle_grass', 'seagrass')]
placed = []; KINDS = (('crust', 0.45), ('cup_coral', 0.30), ('wall_plates', 0.25))
def free(p, r):
    for q in live + placed:
        if (p[0] - q[1]) ** 2 + (p[1] - q[2]) ** 2 + (p[2] - q[3]) ** 2 < (DS * (r + q[7])) ** 2: return False
    return not any((p[0] - k[0]) ** 2 + (p[1] - k[1]) ** 2 + (p[2] - k[2]) ** 2 < (k[3] + DS * r) ** 2 for k in KF)
def cover(m):
    cols = [q for q in live + placed]; CT = cKDTree(np.array([q[1:4] for q in cols])); rr = np.array([q[7] * DS for q in cols])
    hit = np.array([any(np.linalg.norm(np.array(cols[j][1:4]) - cen[i]) < rr[j] for j in CT.query_ball_point(cen[i], 0.6)) for i in m])
    return (ar[m] * hit).sum() / ar[m].sum()
log = {}
for spec in sys.argv[5:]:
    c, tgt, zbare = spec.split(':'); x, y, R = map(float, c.split(',')); tgt, zbare = float(tgt), float(zbare)
    m = np.where((np.hypot(L[:, 0] - x, L[:, 1] - y) < R) & (z > 0.05))[0]
    crev = np.zeros(len(m))
    for j, i in enumerate(m):
        nb = T.query_ball_point(cen[i], 0.3); d = (cen[nb] - cen[i]) @ nrm[i]; crev[j] = np.clip(d[d > 0].sum() / max(1, len(nb)) / 0.06, 0, 1)
    under = (nrm[m, 2] < -0.2) * 0.6; crown = (nrm[m, 2] > 0.8) & (z[m] > zbare)
    w = np.where(crown, 0, np.clip(crev + under + 0.08, 0, 1)) * ar[m]; w /= w.sum()
    c0v = cover(m); n0 = len(placed); tries = 0
    while tries < 4000:
        tries += 1; i = m[rng.choice(len(m), p=w)]
        r = float(np.clip(rng.lognormal(math.log(0.09), 0.35), 0.06, 0.18)) / DS
        u, v = rng.random(2)
        if u + v > 1: u, v = 1 - u, 1 - v
        p = A[i] + u * (B[i] - A[i]) + v * (C[i] - A[i])
        if not free(p, r): continue
        k = rng.choice([q[0] for q in KINDS], p=[q[1] for q in KINDS])
        if k == 'wall_plates' and nrm[i, 2] > 0.6: k = 'cup_coral'     # plate whorls stand on walls; tops take cups
        placed.append([str(k), round(float(p[0]), 4), round(float(p[1]), 4), round(float(p[2]), 4), round(float(nrm[i, 0]), 4), round(float(nrm[i, 1]), 4), round(float(nrm[i, 2]), 4), round(r, 4)])
        if (len(placed) - n0) % 10 == 0 and cover(m) >= tgt: break
    log[spec] = {'cover_before': round(c0v, 3), 'cover_after': round(cover(m), 3), 'added': len(placed) - n0, 'tries': tries}
cells = {}
for r in placed: cells.setdefault('%d,%d' % (math.floor(r[1] / 64), math.floor(-r[2] / 64)), []).append(r)
g = dict(G); g['cells'] = cells; g['total'] = len(placed); g['crevice_fill'] = log
json.dump(g, open(out, 'w')); print('CREVICE_FILL', json.dumps(log))

#!/usr/bin/env python3
"""region_cover.py <skin> <grow> x,y,r [x,y,r ...]: living cover on ALL rock (tops and faces, above the sand) in layout circles: share of rock
area within a colony's drawn radius (ds 1.17) of its base, plus colony count and kinds. Coherence lead r7h ask: dress bald rocks to 30-40 %."""
import json, math, sys, collections
import numpy as np
from scipy.spatial import cKDTree
YAW, AX, AZ = 0.92806851863861, 24.0, 20.0
def lay(X, Y):
    gx, gz = X - AX, -Y - AZ; c, s = math.cos(-YAW), math.sin(-YAW)
    return c * gx + s * gz, -(-s * gx + c * gz)
S = json.load(open(sys.argv[1])); g = json.load(open(sys.argv[2]))
P = np.array(S['pos']).reshape(-1, 3); I = np.array(S['idx']).reshape(-1, 3)[S['rock_from']:]
A, B, C = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; c = (A + B + C) / 3; ar = np.linalg.norm(np.cross(B - A, C - A), axis=1) / 2
L = np.array([lay(x, y) for x, y in c[:, :2]]); z = c[:, 2] + S['surface_y']
rows = [cc for k in g['cells'] for cc in g['cells'][k] if cc[0] not in ('halimeda', 'turtle_grass')]
cols = np.array([[cc[1], cc[2], cc[3], cc[7] * 1.17] for cc in rows]); T = cKDTree(cols[:, :3])
for spec in sys.argv[3:]:
    x, y, r = map(float, spec.split(',')); m = np.where((np.hypot(L[:, 0] - x, L[:, 1] - y) < r) & (z > 0.05))[0]
    cov = np.array([any(np.linalg.norm(cols[j, :3] - c[i]) < cols[j, 3] for j in T.query_ball_point(c[i], 2.5)) for i in m])
    inr = [cc for cc in rows if math.hypot(lay(cc[1], cc[2])[0] - x, lay(cc[1], cc[2])[1] - y) < r and cc[3] + S['surface_y'] > 0.05]
    print(f'{spec}: rock {ar[m].sum():.2f} m2, cover {(ar[m] * cov).sum() / max(1e-9, ar[m].sum()):.2f}, colonies {len(inr)} {dict(collections.Counter(cc[0] for cc in inr).most_common(6))}')

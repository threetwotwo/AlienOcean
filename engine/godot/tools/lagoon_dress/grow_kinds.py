"""grow_kinds.py 0.1.0 (thread "Make the grass react to her", 29 Dec 2026): grows small beds of the other kinds of seagrass, as the table of leaves GrassField.plant() reads (the columns of
grow_meadow.py: x y z, foot lean, own side, along, cross, droop, length, width, age, canopy, tone, phase, slope of the bed's top).
  paddle  Halophila ovalis: a thin runner puts up one pair of small round leaves on stalks every few centimetres; a low carpet that thins out over the sand
  noodle  Syringodium isoetifolium: 2 or 3 thin round strands a shoot, shoots a few centimetres apart; close and soft, all going over with the water
  fern    Halophila spinulosa: single upright fronds, a hand's breadth or less apart, that lean with the water and look every way
Sizes stand a little over life so they read from where she swims (paddle x 2, fern x 1.8, noodle x 1.4).
Usage: python tools/lagoon_dress/grow_kinds.py out.json kind:x:z:radius[:seed] ..."""
import json, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
KIND = {"paddle": dict(gap=0.040, L=(0.10, 0.17), slim=0.36, top=0.13), "noodle": dict(gap=0.036, L=(0.26, 0.50), slim=0.0, top=0.30), "fern": dict(gap=0.052, L=(0.17, 0.33), slim=0.31, top=0.24)}


def smooth(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)


def bed(kind, R, seed):
    k = KIND[kind]; rng = np.random.default_rng(seed); n = int((2 * R + 1.2) / 0.05); lo = -0.5 * n * 0.05
    def slow(s): f = gaussian_filter(rng.standard_normal((n, n)), s / 0.05); f /= f.std(); return lambda p: map_coordinates(f, ((p - lo) / 0.05 - 0.5).T, order=1, mode='nearest')
    mound, front, hue, turn = slow(0.40), slow(0.35), slow(0.6), slow(0.7)
    m = int(9 * (2 * R + 1) ** 2 / k["gap"] ** 2); p = rng.uniform(-R - 0.5, R + 0.5, (m, 2)); rim = R * (1 + 0.13 * front(p)) - np.hypot(*p.T)      # how far inside the bed's wandering edge
    keep = rng.random(m) < smooth(rim / (0.55 if kind == "paddle" else 0.25)) * 0.999 + (rim > 0) * 0.05; p, rim = p[keep], rim[keep]
    near = k["gap"] * (1 + (0.9 if kind == "paddle" else 0.5) * (1 - smooth(rim / 0.6))); tree = cKDTree(p); gone = np.zeros(len(p), bool); mine = []
    for i in range(len(p)):      # no two shoots nearer than the kind's own gap
        if gone[i]: continue
        mine.append(i); gone[tree.query_ball_point(p[i], near[i])] = True
    p, rim = p[mine], rim[mine]; M, H, T = np.clip(mound(p), -1.6, 1.6), hue(p), turn(p); full = 0.55 + 0.45 * smooth(rim / 0.5); e = 0.05; ux, uz = np.array([e, 0]), np.array([0, e])
    amp = k["top"] * 0.16; gx, gz = amp * (mound(p + ux) - mound(p - ux)) / (2 * e), amp * (mound(p + uz) - mound(p - uz)) / (2 * e); out = []
    for i, (x, z) in enumerate(p):
        s = full[i] * (1 + 0.16 * M[i]); th = rng.random() * 2 * np.pi; fan = np.array([np.cos(th), np.sin(th)]); tone = float(np.clip(0.4 * M[i] + 0.6 * H[i] + rng.normal(0, 0.25), -2, 2)); canopy = k["top"] * s * 1.1
        for q in range({"paddle": 2, "noodle": int(rng.integers(2, 4)), "fern": 1}[kind]):
            L = (k["L"][0] + (k["L"][1] - k["L"][0]) * rng.beta(2.2, 1.6)) * s; f = fan * (1 if q % 2 else -1); old = float(rng.random() ** 2)
            if kind == "paddle": foot, side, along, over, W = f * 0.30 + rng.normal(0, 0.08, 2), f * 0.9 + rng.normal(0, 0.2, 2), 0.55, rng.uniform(0.75, 1.25), L * k["slim"] * rng.uniform(0.9, 1.1)
            elif kind == "noodle": foot, side, along, over, W = f * 0.10 + rng.normal(0, 0.08, 2), f * 0.12 + rng.normal(0, 0.12, 2), 1.0, rng.uniform(0.75, 1.25) + 0.12 * M[i], 0.0055 * rng.uniform(0.85, 1.15)
            else: foot, side, along, over, W = rng.normal(0, 0.12, 2), f * 0.45 + rng.normal(0, 0.15, 2), 0.7, rng.uniform(0.35, 0.95), L * k["slim"] * rng.uniform(0.9, 1.1)
            o = np.array([x, z]) + f * 0.004 + rng.normal(0, 0.004, 2)
            out.append([o[0], 0.0, o[1], *foot, *side, along, 0.3 * T[i] + rng.normal(0, 0.12), over, L, W, old, canopy, tone, rng.random() * 2 * np.pi, gx[i], gz[i]])
    return [[round(float(v), 4) for v in r] for r in out]


if __name__ == '__main__':
    P = []
    for i, a in enumerate(sys.argv[2:]):
        a = a.split(':'); L = bed(a[0], float(a[3]), int(a[4]) if len(a) > 4 else 7 + i); P.append({"kind": a[0], "name": "%s_%d" % (a[0], i), "at": [float(a[1]), float(a[2])], "leaves": L}); print(a[0], len(L), 'leaves')
    json.dump({"version": "0.1.0", "patches": P}, open(sys.argv[1], 'w'), separators=(',', ':'))

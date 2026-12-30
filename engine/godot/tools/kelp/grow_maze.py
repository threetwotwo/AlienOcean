#!/usr/bin/env python3
"""grow_maze.py 0.1.0 (thread "Grow a forest of kelp", 30 Dec 2026): a first short stretch of the kelp maze, a test place to feel how it swims.
Gary, 29 Dec: "Underwater corn field maze"; 30 Dec "Ok" to one short stretch of real maze.
A plan of cells (CELL m wide) with the right way through it and its dead ends; every side of a cell that leads nowhere is a wall. A wall is two rows of plants set in turn, young ones between
them that close the lowest metre (measured 29 Dec: two rows 1.1 m apart hide 99 %). Light tells the way: the roof is open where the sun then falls on the right way, closed over the dead ends.
STAND-IN: the plants stand on low sandy backs; the ribs of rock a holdfast needs come with the real layout.
usage: grow_maze.py <sandbox folder> [--seed 7]"""
import argparse, base64, json, math, os
import numpy as np
from scipy.ndimage import gaussian_filter
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('--seed', type=int, default=7); a = ap.parse_args(); rng = np.random.default_rng(a.seed)
CELL, DEPTH = 7.0, 17.6
RIGHT = [(0, -2), (0, -1), (-1, -1), (-1, 0), (0, 0), (0, 1), (1, 1), (1, 2)]      # south to north; the last opens into the free water
WRONG = [[(0, -1), (1, -1), (2, -1)], [(0, 1), (-1, 1), (-1, 2)]]
OPEN = [((0, -2), (0, -3)), ((1, 2), (1, 3))]                                       # its two mouths
SUN, CURRENT = (-0.136, 0.291, 0.947), (0.14, 0.06)
cells = set(RIGHT) | {c for w in WRONG for c in w}; links = {frozenset(p) for w in [RIGHT] + WRONG for p in zip(w, w[1:])} | {frozenset(p) for p in OPEN}
walls = {}
for c in cells:
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        n = (c[0] + d[0], c[1] + d[1]); k = frozenset((c, n))
        if k not in links: m = ((c[0] + n[0]) / 2 * CELL, (c[1] + n[1]) / 2 * CELL); t = (abs(d[1]), abs(d[0])); walls[k] = (np.array(m), np.array(t, float))
NX = NY = 161; X0 = Y0 = -40.0; G = 0.5; gx, gy = np.meshgrid(X0 + G * np.arange(NX), Y0 + G * np.arange(NY)); Z = -DEPTH + 0.25 + gaussian_filter(rng.standard_normal((NY, NX)), 6) * 1.6
near = np.full(Z.shape, 1e9)
for m, t in walls.values(): q = np.stack([gx - m[0], gy - m[1]], -1); s = np.clip(q @ t, -CELL / 2, CELL / 2); near = np.minimum(near, np.hypot(q[..., 0] - s * t[0], q[..., 1] - s * t[1]))
Z += 0.45 * np.exp(-(near / 1.3) ** 2)
def ground(x, y): return float(Z[int(round((y - Y0) / G)), int(round((x - X0) / G))])
bend = [(rng.uniform(.25, .4), rng.uniform(0, 6.28), rng.uniform(.25, .5)) for _ in range(2)]
plants = []
def plant(x, y, age, stems, long_, leaf=1.0):
    x += bend[0][0] * math.sin(bend[0][2] * y * 2 + bend[0][1]); y += bend[1][0] * math.sin(bend[1][2] * x * 2 + bend[1][1]); z = ground(x, y); hr = 0.14 + 0.34 * age; st = []
    for q in range(stems):
        b = 2 * math.pi * (q + rng.uniform(-.3, .3)) / stems; rr = hr * (.05 + .27 * rng.random()); st.append([rr * math.cos(b), rr * math.sin(b), long_(-z), rng.uniform(0, 6.283), rng.uniform(1.0, 1.35) * leaf, age, rng.uniform(.26, .38), 0.0])
    plants.append({'at': [x, y, z - .05], 'r': hr, 'tilt': [0.0, 0.0], 'stems': st})
seen = []
for m, t in walls.values():
    side = np.array([-t[1], t[0]])
    for row in (-1, 0, 1):
        for s in np.arange(-CELL / 2 + (0.62 if row == 1 else 0), CELL / 2 + .01, 1.25 if row else 0.95):
            p = m + t * s + side * row * 0.5 + rng.uniform(-.12, .12, 2)
            if any(r == abs(row) and (p[0] - x) ** 2 + (p[1] - y) ** 2 < .8 ** 2 for x, y, r in seen): continue      # (where walls meet, no plant twice)
            seen.append((p[0], p[1], abs(row)))
            if row: plant(p[0], p[1], rng.uniform(.6, .95), int(rng.integers(7, 11)), lambda d: d * rng.uniform(.35, .8) if rng.random() < .15 else d * rng.uniform(1.03, 1.1) + rng.uniform(3.0, 11.0))
            else: plant(p[0], p[1], 0.12, 8, lambda d: rng.uniform(1.4, 4.2), 1.0)
walls_n = len(plants)
for x, y in rng.uniform(-36, 36, (900, 2)):      # the forest it stands in
    if len(plants) >= walls_n + 60: break
    if min(max(abs(x - c[0] * CELL), abs(y - c[1] * CELL)) for c in cells) < CELL / 2 + 2.2 or abs(x) < 4 and y < -10 or abs(x - CELL) < 4 and y > 10 or any(math.hypot(x - p['at'][0], y - p['at'][1]) < 2.6 for p in plants[walls_n:]): continue
    plant(x, y, rng.uniform(.5, 1.0), int(rng.integers(8, 14)), lambda d: d * rng.uniform(1.03, 1.1) + rng.uniform(4, 13))
# light on the right way: no stem lies where the sun has to come through (as in grow_kelp.py)
way = np.array(RIGHT, float) * CELL; leg = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]; up = np.array(SUN[:2]) / SUN[2]; c = np.array(CURRENT) / np.hypot(*CURRENT); side = np.array([-c[1], c[0]])
holes = [np.array([np.interp(q, leg, way[:, 0]), np.interp(q, leg, way[:, 1])]) + up * 13.0 for q in np.arange(0, leg[-1] + .1, 5.4)]
for p in plants:
    d = -p['at'][2]; foot = np.array(p['at'][:2])
    for s in p['stems']:
        for q in np.arange(0.0, max(s[2] - d, 0), 0.4):
            at = foot + (c + side * (s[3] / 6.283 - .5) * .5) * (3.0 + .65 * q)
            if any(np.hypot(*(at - h)) < 2.5 for h in holes): s[2] = d + max(q, .4); break
top = np.array([[p['at'][0] + c[0] * 4, p['at'][1] + c[1] * 4, sum(s[2] for s in p['stems'] if s[2] > -p['at'][2])] for p in plants])
for p in plants:
    d2 = (top[:, 0] - p['at'][0]) ** 2 + (top[:, 1] - p['at'][1]) ** 2; cover = min(float((top[:, 2] * np.exp(-d2 / 3.6 ** 2)).sum() / 330.0), 1.6)
    for s in p['stems']: s[7] = cover; s[:] = [round(float(v), 3) for v in s]
    p['at'] = [round(float(v), 3) for v in p['at']]; p['r'] = round(p['r'], 3)
w = lambda n: open(os.path.join(a.out, n), 'w')
w('ground.b64').write(base64.b64encode(np.round(Z * 100).astype('<i2').tobytes()).decode())
json.dump({'schema': 'kelp/1', 'current': CURRENT, 'bed': .35, 'eddy': .15, 'depth': DEPTH, 'leaf': .76, 'leaf_wide': .31, 'wall': 'give', 'walls': [[round(float(v), 2) for v in (*m, *t, CELL / 2)] for m, t in walls.values()], 'plants': plants}, w('kelp.json'), separators=(',', ':'))
json.dump({'schema': 'sandbox-profile/1', 'level': 'kit-level/1', 'id': 'kelp_maze', 'note': 'A first short stretch of the kelp maze (Gary, 29 Dec 2026: "Underwater corn field maze"). A test place. Written by tools/kelp/grow_maze.py.', 'hour': 13.5, 'light': 'kelp_forest', 'skins': {'ground': 'sand'},
  'ground': {'file': 'ground.b64', 'nx': NX, 'ny': NY, 'x0': X0, 'y0': Y0, 'cell': G, 'shade': False}, 'kelp': 'kelp.json', 'water': {'depth': DEPTH, 'stream': .1}, 'swimmer': 'girl', 'spawn': {'at': [0, -21, -14.5], 'yaw': 0}, 'way': [[round(float(x), 2), round(float(y), 2), -14.2] for x, y in way]}, w('profile.json'), indent=1)
print('walls', len(walls), 'plants', len(plants), 'of them in walls', walls_n, 'stems', sum(len(p['stems']) for p in plants), 'pieces', sum(math.ceil(s[2] / 3) for p in plants for s in p['stems']))

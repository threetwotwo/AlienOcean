#!/usr/bin/env python3
"""grow_kelp.py 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): grows a kelp forest and the place it stands in.

Gary, 28 Dec: "Each megaflora area should answer the question: What conditions enable for such a thing to grow". Here:
  ROCK     ribs of rock run up the slope with sand between them (spurs and grooves, cut by the swell). A holdfast needs rock; on sand nothing holds. So plants stand on the ribs and
           the sand between is her way.
  WATER    a slope where cold, rich water comes up, open to the swell.
  LIGHT    a young plant needs sun at the bottom. Under a closed canopy none comes up; where a storm tore old ones out there is a clearing with young ones round it.
Plants settle one after another, best place first: rock under them, room beside their elders (the older, the more). Age decides stems, length, what lies along the surface.

usage: grow_kelp.py <sandbox folder> <pieces folder with .sdf> [--seed 4] [--plants 74]
writes ground.b64, rocks.json (scene-place/1), kelp.json; prints the checks (every foot on rock: K7)
"""
import argparse, base64, json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'rock_cast'), os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('pieces'); ap.add_argument('--seed', type=int, default=4); ap.add_argument('--plants', type=int, default=110); a = ap.parse_args(); rng = np.random.default_rng(a.seed)

X0, Y0, NX, NY, CELL = -70.0, -70.0, 281, 281, 0.5
WAY = np.array([[4, -46], [1, -32], [-4, -20], [-3, -8], [1, 3], [5, 14], [3, 26], [-4, 40]], float)      # her way: the groove
GLADE = (1.0, 3.0, 7.5)                                                                                      # the clearing: x, y, radius
CURRENT = (0.14, 0.06)                                                                                       # m/s at the surface: across the ribs, a little up the slope
x = X0 + CELL * np.arange(NX); y = Y0 + CELL * np.arange(NY); X, Y = np.meshgrid(x, y)
def noise(s, k): n = gaussian_filter(rng.standard_normal((NY, NX)), s / CELL, mode='wrap'); return n / n.std() * k
def off_way(px, py):      # m from the middle of her way
    p = np.stack([np.asarray(px, float), np.asarray(py, float)], -1); d = np.full(p.shape[:-1], 1e9)
    for q0, q1 in zip(WAY[:-1], WAY[1:]): e = q1 - q0; t = np.clip(((p - q0) @ e) / (e @ e), 0, 1); d = np.minimum(d, np.linalg.norm(p - q0 - t[..., None] * e, axis=-1))
    return d
W = off_way(X, Y); G = np.hypot(X - GLADE[0], Y - GLADE[1])
Z = -17.6 + 0.045 * Y + noise(9, 0.35) + noise(3, 0.06) - 0.5 * np.exp(-(W / 3.5) ** 2) - 0.25 * np.exp(-(G / 6) ** 4)
def sand(px, py): i = (np.asarray(px) - X0) / CELL; j = (np.asarray(py) - Y0) / CELL; i0 = np.clip(i.astype(int), 0, NX - 2); j0 = np.clip(j.astype(int), 0, NY - 2); u = i - i0; v = j - j0; return (Z[j0, i0] * (1 - u) + Z[j0, i0 + 1] * u) * (1 - v) + (Z[j0 + 1, i0] * (1 - u) + Z[j0 + 1, i0 + 1] * u) * v

# the ribs: rock laid along lines that run with her way, 7 m apart, some stretches missing, each piece sunk
def Rx(t): c, s = math.cos(t), math.sin(t); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Rz(t): c, s = math.cos(t), math.sin(t); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
KINDS = ['v8_head_isle_s2', 'v8_head_isle_p6', 'v8_head_isle_r2']; have = {k: Rock(os.path.join(a.pieces, k + '.sdf')) for k in KINDS}; stones = []; rows = []
for off in (-25, -17, -9.5, 8.5, 16, 24.5):
    for s in np.arange(-38, 42, 8.5):
        yy = s + rng.uniform(-2, 2); xx = np.interp(yy, WAY[:, 1], WAY[:, 0]) + off + rng.uniform(-1.2, 1.2)
        if rng.random() < 0.18 or math.hypot(xx - GLADE[0], yy - GLADE[1]) < GLADE[2] + 1.5: continue
        best = None
        for _ in range(24):
            k = KINDS[rng.integers(len(KINDS))]; r = have[k]; size = np.ptp(r.body, axis=0); M = Rz(math.radians(rng.normal(8, 14))) @ Rx(rng.choice([0, math.pi, 0.35, -0.35])) @ Rz(rng.uniform(0, 2 * math.pi)); w0 = r.body @ M.T
            sc = rng.uniform(6.5, 9.5) / max(np.ptp(w0[:, 0]), np.ptp(w0[:, 1])); w0 = w0 * sc; wid = np.ptp(w0[:, 0]) / np.ptp(w0[:, 1]); top = rng.uniform(0.9, 2.3) if abs(off) < 20 else rng.uniform(1.2, 3.4)
            at = np.array([xx - w0[:, 0].mean(), yy - w0[:, 1].mean(), sand(xx, yy) + top - w0[:, 2].max()]); w1 = w0 + at; up = w1[:, 2] > sand(w1[:, 0], w1[:, 1])
            if up.sum() < 20 or off_way(w1[up, 0], w1[up, 1]).min() < 2.6: continue
            sc2 = len(np.unique(np.floor(w1[up, :2] / 0.5).astype(int), axis=0)) - 30 * max(wid - 0.9, 0)
            if best is None or sc2 > best[0]: best = (sc2, k, M * sc, at)
        if best: stones.append({'piece': best[1], 'at': np.c_[best[2], best[3]].round(5).ravel().tolist(), 'coat': 'earth', 'role': 'a rib of the reef the kelp holds on to'}); rows.append((have[best[1]], best[2], best[3]))
k = 'v8_head_isle_r2'; r = have[k]; w0 = r.body * (3.6 / np.ptp(r.body[:, :2], axis=0).max()); at = np.array([GLADE[0] + 1.6 - w0[:, 0].mean(), GLADE[1] + 1.2 - w0[:, 1].mean(), float(sand(GLADE[0], GLADE[1])) + 0.75 - w0[:, 2].max()])
M0 = np.eye(3) * (3.6 / np.ptp(r.body[:, :2], axis=0).max()); stones.append({'piece': k, 'at': np.c_[M0, at].round(5).ravel().tolist(), 'coat': 'earth', 'role': 'the low rock in the clearing: a place to rest and look up'}); rows.append((r, M0, at))

# rock's top over every half metre, and how level it is
gx = np.arange(-36, 36.1, 0.4); gy = np.arange(-44, 44.1, 0.4); GX, GY = np.meshgrid(gx, gy); top = np.full(GX.shape, -99.0); S0 = sand(GX, GY)
for r, M, at in rows:
    w1 = r.body @ M.T + at; m = (GX > w1[:, 0].min() - .5) & (GX < w1[:, 0].max() + .5) & (GY > w1[:, 1].min() - .5) & (GY < w1[:, 1].max() + .5)
    if not m.any(): continue
    zs = np.arange(0.0, 4.0, 0.1); P = np.stack([np.repeat(GX[m][:, None], len(zs), 1), np.repeat(GY[m][:, None], len(zs), 1), S0[m][:, None] + zs[None]], -1); ins = r.far(P.reshape(-1, 3), M, at).reshape(P.shape[:2]) < 0; h = np.where(ins, zs[None], -1).max(1); top[m] = np.maximum(top[m], np.where(h > 0.12, S0[m] + h, -99))
rock = top > -90; gz = np.where(rock, top, S0); sx = np.hypot(*np.gradient(gz, 0.4))
# plants settle: the best place first, each keeps others off, the older the wider
score = np.where(rock & (sx < 1.1), 1.0, 0.0) * (0.6 + 0.4 * rng.random(GX.shape)) * np.clip((off_way(GX, GY) - 2.4) / 1.5, 0, 1) * np.clip((np.hypot(GX - GLADE[0], GY - GLADE[1]) - GLADE[2]) / 1.5, 0, 1); edge = np.clip((34 - np.abs(GX)) / 8, 0.15, 1) * np.clip((42 - np.abs(GY)) / 6, 0.15, 1); score *= edge
plants = []; base_n = 0
for i in range(a.plants):
    j = np.unravel_index(np.argmax(score * (0.75 + 0.25 * rng.random(score.shape))), score.shape)
    if score[j] < 0.05: break
    px, py, pz = GX[j], GY[j], top[j]; g = math.hypot(px - GLADE[0], py - GLADE[1]) - GLADE[2]; young = (g < 3.5 and rng.random() < 0.55) or rng.random() < 0.10; age = rng.uniform(0.15, 0.4) if young else rng.uniform(0.55, 1.0); hr = 0.14 + 0.34 * age
    room = 1.5 + 1.9 * age; score *= 1 - np.exp(-((GX - px) ** 2 + (GY - py) ** 2) / (0.62 * room) ** 2); n = int(round(2 + 9 * age + rng.uniform(-1, 1.5))); st = []; depth = -pz
    for q in range(n):
        b = 2 * math.pi * (q + rng.uniform(-.3, .3)) / n; rr = hr * (0.35 + 0.6 * rng.random()); fresh = rng.random() < 0.16
        L = depth * rng.uniform(0.3, 0.8) if (young or fresh) else depth * rng.uniform(1.05, 1.12) + rng.uniform(1.0, 7.0) * age
        st.append([rr * math.cos(b), rr * math.sin(b), L, rng.uniform(0, 6.283), rng.uniform(0.85, 1.18) * (0.85 if young else 1.0), age, rng.uniform(0.26, 0.38), 0.0])
    plants.append({'at': [round(float(px), 3), round(float(py), 3), round(float(pz) - 0.05, 3)], 'r': round(hr, 3), 'stems': st})
# what stands over whom: leaves at the surface, downstream of their feet, seen along the sun
c = np.array(CURRENT) / np.hypot(*CURRENT); top_at = np.array([[p['at'][0] + c[0] * 4.0, p['at'][1] + c[1] * 4.0, sum(s[2] for s in p['stems'] if s[2] > -p['at'][2])] for p in plants])
for p in plants:
    d2 = (top_at[:, 0] - p['at'][0]) ** 2 + (top_at[:, 1] - p['at'][1]) ** 2; cover = float((top_at[:, 2] * np.exp(-d2 / 3.6 ** 2)).sum() / 330.0)
    for s in p['stems']: s[7] = round(cover, 3); s[:] = [round(float(v), 3) for v in s]
raw = np.round(Z * 100).astype('<i2').tobytes(); open(os.path.join(a.out, 'ground.b64'), 'w').write(base64.b64encode(raw).decode())
json.dump({'schema': 'scene-place/1', 'what': 'the ribs of rock the kelp holds on to: written by tools/kelp/grow_kelp.py', 'ground': [], 'pools': [], 'stones': stones, 'rubble': [], 'clear': [], 'dunes': []}, open(os.path.join(a.out, 'rocks.json'), 'w'), separators=(',', ':'))
json.dump({'schema': 'kelp/1', 'current': CURRENT, 'bed': 0.35, 'eddy': 0.1, 'depth': 17.6, 'plants': plants}, open(os.path.join(a.out, 'kelp.json'), 'w'), separators=(',', ':'))
L = [s[2] for p in plants for s in p['stems']]; on = [min(np.min(np.abs(r.far(np.array([[p['at'][0], p['at'][1], p['at'][2]]]), M, at))) for r, M, at in rows) for p in plants]
print('stones %d, rock %.0f m2 | plants %d, stems %d, %.1f km of stem, about %d leaves | K7 furthest foot from rock %.2f m | nearest plant to her way %.1f m' % (len(stones), rock.sum() * .16, len(plants), len(L), sum(L) / 1000, sum(L) * 4, max(on), min(off_way(p['at'][0], p['at'][1]) for p in plants)))

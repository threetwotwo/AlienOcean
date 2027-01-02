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
The sand drifted against the ribs (ground) is made for this layout by tools/rock_cast/sand_bank.py: grow anew, then run that anew too.
"""
import argparse, base64, json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'rock_cast'), os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('pieces'); ap.add_argument('--seed', type=int, default=4); ap.add_argument('--plants', type=int, default=170); ap.add_argument('--map', default='', help='a .npy of heights on this grid: the island\'s own ground in place of the made slope'); ap.add_argument('--heart', action='store_true', help='plants as pillars round one wide open heart, one old giant, the roof open where the sun falls into it'); ap.add_argument('--lay', default='', help='this forest as solved by tools/kelp/kelp_lay.gd: the opening is cut from it'); a = ap.parse_args(); rng = np.random.default_rng(a.seed)

X0, Y0, NX, NY, CELL = -70.0, -70.0, 281, 281, 0.5
WAY = np.array([[4, -46], [1, -32], [-4, -20], [-3, -8], [1, 3], [5, 14], [3, 26], [-4, 40]], float)      # her way: the groove
GLADE = (1.0, 3.0, 7.5)                                                                                      # the clearing: x, y, radius
SUN = (-0.136, 0.291, 0.947)
if a.heart: WAY = np.array([[2, -46], [1, -20], [0, 0], [0, 8], [-1, 40]], float); GLADE = (0.0, 4.0, 7.5)
CURRENT = (0.14, 0.06)                                                                                       # m/s at the surface: across the ribs, a little up the slope
x = X0 + CELL * np.arange(NX); y = Y0 + CELL * np.arange(NY); X, Y = np.meshgrid(x, y)
def noise(s, k): n = gaussian_filter(rng.standard_normal((NY, NX)), s / CELL, mode='wrap'); return n / n.std() * k
def off_way(px, py):      # m from the middle of her way
    p = np.stack([np.asarray(px, float), np.asarray(py, float)], -1); d = np.full(p.shape[:-1], 1e9)
    for q0, q1 in zip(WAY[:-1], WAY[1:]): e = q1 - q0; t = np.clip(((p - q0) @ e) / (e @ e), 0, 1); d = np.minimum(d, np.linalg.norm(p - q0 - t[..., None] * e, axis=-1))
    return d
W = off_way(X, Y); G = np.hypot(X - GLADE[0], Y - GLADE[1])
Z = -17.6 + 0.045 * Y + noise(9, 0.35) + noise(3, 0.06) - 0.5 * np.exp(-(W / 3.5) ** 2) - 0.25 * np.exp(-(G / 6) ** 4)
DEPTH = 17.6
if a.map: Z = np.load(a.map) + noise(9, 0.2) + noise(3, 0.05) - 0.5 * np.exp(-(W / 3.5) ** 2); DEPTH = round(float(-np.median(Z[np.hypot(X, Y) < 25])), 1)
def sand(px, py): i = (np.asarray(px) - X0) / CELL; j = (np.asarray(py) - Y0) / CELL; i0 = np.clip(i.astype(int), 0, NX - 2); j0 = np.clip(j.astype(int), 0, NY - 2); u = i - i0; v = j - j0; return (Z[j0, i0] * (1 - u) + Z[j0, i0 + 1] * u) * (1 - v) + (Z[j0 + 1, i0] * (1 - u) + Z[j0 + 1, i0 + 1] * u) * v

# the ribs: rock laid along lines that run with her way, 7 m apart, some stretches missing, each piece sunk
def Rx(t): c, s = math.cos(t), math.sin(t); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Rz(t): c, s = math.cos(t), math.sin(t); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
# the pieces and how they lie are the rock thread's word (29 Dec 2026): worn round stones, never one alone, turned about the vertical only, leaning 10 degrees at most, sunk by 40 to 50 % of their height
# the big ones are its ribs, made for this forest and for their real size: scale .85 to 1.15, sand .3 to 1 m under their origin (0 of the piece), their tops level enough for many plants
BIG = ['v8_head_rib_a', 'v8_head_rib_b', 'v8_head_rib_c']; RIBS = ['v8_head_stone_a', 'v8_head_stone_c', 'v8_head_stone_d']; SIDE = ['v8_head_boulder_a', 'v8_head_boulder_b']; have = {k: Rock(os.path.join(a.pieces, k + '.sdf')) for k in BIG + RIBS + SIDE}; stones = []; rows = []
def lay(k, x, y, long_, turn, role, free=2.2, sink=(0.40, 0.50)):      # one stone, its middle at x, y, so long; not laid when it would stand in her way or in the clearing
    r = have[k]; b = r.body; e = np.ptp(b[:, :2], axis=0); M = Rz(turn - (0 if e[1] >= e[0] else math.pi / 2)) @ Rx(math.radians(rng.uniform(-8, 8))) * (long_ if k in BIG else long_ / e.max()); w = b @ M.T; h = np.ptp(w[:, 2])
    at = np.array([x - (w[:, 0].min() + w[:, 0].max()) / 2, y - (w[:, 1].min() + w[:, 1].max()) / 2, float(sand(x, y)) + (rng.uniform(*sink) if k in BIG else h * (1 - rng.uniform(*sink)) - w[:, 2].max())]); w = w + at; up = w[:, 2] > sand(w[:, 0], w[:, 1])
    if not up.any() or off_way(w[up, 0], w[up, 1]).min() < free: return False
    stones.append({'piece': k, 'at': np.c_[M, at].round(5).ravel().tolist(), 'coat': 'bluff', 'role': role}); rows.append((r, M, at)); return True
for off in (-25, -17, -9.5, 8.5, 16, 24.5):
    for s in np.arange(-38, 42, 8.5):
        yy = s + rng.uniform(-2, 2); xx = np.interp(yy, WAY[:, 1], WAY[:, 0]) + off + rng.uniform(-1.2, 1.2)
        if rng.random() < 0.10 or math.hypot(xx - GLADE[0], yy - GLADE[1]) < GLADE[2] + 1.5: continue
        turn = math.radians(rng.normal(-6, 12)); big = rng.uniform(7.0, 9.0); order = rng.permutation(RIBS); first = BIG[len(stones) % 3]; near = abs(off) < 12; role = 'a rib of the reef the kelp holds on to'
        for q in range(8):
            if lay(first, xx + np.sign(off) * 0.4 * q, yy, rng.uniform(0.85, 1.15), turn + rng.choice([0, math.pi]), role, sink=(0.3, 0.5) if near else (0.3, 1.0)): xx += np.sign(off) * 0.4 * q; break
        else: continue
        for side, k in ((1, order[1]), (-1, order[2])):
            d = side * big * rng.uniform(0.42, 0.55); lay(k, xx - math.sin(turn) * d + rng.normal(0, 0.7), yy + math.cos(turn) * d, big * rng.uniform(0.5, 0.78), turn + rng.normal(0, 0.35), role)
        for _ in range(rng.integers(1, 3)): u = rng.uniform(-0.5, 0.5) * big; lay(SIDE[rng.integers(2)], xx + rng.choice([-1, 1]) * big * rng.uniform(0.30, 0.40), yy + u, rng.uniform(1.0, 2.6), rng.uniform(0, 6.28), 'a boulder beside it', sink=(0.3, 0.5))
lay('v8_head_stone_c', GLADE[0] + 1.6, GLADE[1] + 1.2, 3.8, 0.9, 'the low rock in the clearing: a place to rest and look up', free=0.0, sink=(0.45, 0.5))

# rock's top over every half metre, and how level it is
gx = np.arange(-36, 36.1, 0.4); gy = np.arange(-44, 44.1, 0.4); GX, GY = np.meshgrid(gx, gy); top = np.full(GX.shape, -99.0); S0 = sand(GX, GY)
for r, M, at in rows:
    w1 = r.body @ M.T + at; m = (GX > w1[:, 0].min() - .5) & (GX < w1[:, 0].max() + .5) & (GY > w1[:, 1].min() - .5) & (GY < w1[:, 1].max() + .5)
    if not m.any(): continue
    zs = np.arange(0.0, 4.0, 0.1); P = np.stack([np.repeat(GX[m][:, None], len(zs), 1), np.repeat(GY[m][:, None], len(zs), 1), S0[m][:, None] + zs[None]], -1); ins = r.far(P.reshape(-1, 3), M, at).reshape(P.shape[:2]) < 0; h = np.where(ins, zs[None], -1).max(1); top[m] = np.maximum(top[m], np.where(h > 0.12, S0[m] + h, -99))
rock = top > -90; gz = np.where(rock, top, S0); sx = np.hypot(*np.gradient(gz, 0.4))
# plants settle: the best place first, each keeps others off, the older the wider
score = np.where(rock & (sx < 1.1), 1.0, 0.0) * (0.6 + 0.4 * rng.random(GX.shape)) * np.clip((off_way(GX, GY) - 1.8) / 1.2, 0, 1) * np.clip((np.hypot(GX - GLADE[0], GY - GLADE[1]) - GLADE[2]) / 1.5, 0, 1); edge = np.clip((34 - np.abs(GX)) / 8, 0.15, 1) * np.clip((42 - np.abs(GY)) / 6, 0.15, 1); score *= edge
if a.heart:      # pillars: three to five plants whose crowns share one stretch of rock, open water of 7 m and more between pillar and pillar
    PIL = np.array([[-8, -19], [9, -17], [-14, -6], [14, -3], [-14.5, 9], [14.5, 11], [-8, 20], [7, 9], [12, 24], [-22, 0], [22, 5], [-20, 20], [20, 22], [0, 29], [-19, -22], [20, -20], [-27, 11], [28, -8]], float); score *= np.exp(-(np.min([np.hypot(GX - u, GY - v) for u, v in PIL], axis=0) / 1.7) ** 2)
plants = []; base_n = 0
for i in range(a.plants):
    j = np.unravel_index(np.argmax(score * (0.75 + 0.25 * rng.random(score.shape))), score.shape)
    if score[j] < 0.05: break
    px, py, pz = GX[j], GY[j], top[j]; g = math.hypot(px - GLADE[0], py - GLADE[1]) - GLADE[2]; young = (g < 3.5 and rng.random() < 0.55) or rng.random() < 0.10; age = rng.uniform(0.15, 0.4) if young else rng.uniform(0.55, 1.0); hr = 0.14 + 0.34 * age
    room = 1.15 + 1.5 * age; score *= 1 - np.exp(-((GX - px) ** 2 + (GY - py) ** 2) / (0.62 * room) ** 2); n = int(round(2 + 12 * age + rng.uniform(-1, 2))); st = []; depth = -pz
    for q in range(n):
        b = 2 * math.pi * (q + rng.uniform(-.3, .3)) / n; rr = hr * (0.05 + 0.27 * rng.random())      # (all rise from the crown of the holdfast)
        dx, dy = rr * math.cos(b), rr * math.sin(b); fresh = rng.random() < 0.16
        L = depth * rng.uniform(0.3, 0.8) if (young or fresh) else depth * rng.uniform(1.05, 1.12) + rng.uniform(6.0, 17.0) * age
        st.append([dx, dy, L, rng.uniform(0, 6.283), rng.uniform(1.0, 1.35) * (0.85 if young else 1.0), age, rng.uniform(0.26, 0.38), 0.0])
    jj, ii = j; w_ = np.array([[gz[min(max(jj + v, 0), gz.shape[0] - 1), min(max(ii + u, 0), gz.shape[1] - 1)] for u in (-1, 0, 1)] for v in (-1, 0, 1)]); tilt = [float(np.clip((w_[1, 2] - w_[1, 0]) / 0.8, -0.8, 0.8)), float(np.clip((w_[2, 1] - w_[0, 1]) / 0.8, -0.8, 0.8))]      # how the rock leans here: the holdfast lies on it
    plants.append({'at': [round(float(px), 3), round(float(py), 3), round(float(pz) - 0.05, 3)], 'r': round(hr, 3), 'tilt': [round(t, 3) for t in tilt], 'stems': st})
# the roof is not whole: where a boil in the current keeps the tops apart the sun falls through. A stem ends where it would grow into such an opening (Gary 29 Dec: "Why does lighting feels flat in the scene")
def open_roof(plants):
    r = np.random.default_rng(61); c = np.array(CURRENT) / np.hypot(*CURRENT); side = np.array([-c[1], c[0]]); holes = [(x + r.uniform(-1.6, 1.6), y + r.uniform(-1.6, 1.6), r.uniform(1.5, 2.6)) for i, y in enumerate(np.arange(-42, 46, 6.4)) for x in np.arange(-36 + 3.6 * (i % 2), 38, 7.2)]
    # and where the sun, at this place's hour (SUN: towards it, x y up), falls on her way at the depth she swims: she goes from shade into light and back
    leg = np.r_[0, np.cumsum(np.hypot(*np.diff(WAY, axis=0).T))]; up = np.array(SUN[:2]) / SUN[2]
    for q in np.arange(5.0, leg[-1], 8.0): at = np.array([np.interp(q, leg, WAY[:, 0]), np.interp(q, leg, WAY[:, 1])]) + up * 12.5; holes.append((at[0], at[1], 2.4))
    for p in plants:
        d = -p['at'][2]; foot = np.array(p['at'][:2])
        for s in p['stems']:
            if s[2] <= d: continue
            way = (s[3] / 6.283 - 0.5) * 0.5      # each lies a little to its own side
            for q in np.arange(0.0, s[2] - d, 0.4):
                at = foot + (c + side * way) * (3.0 + 0.65 * q)
                if any((at[0] - h[0]) ** 2 + (at[1] - h[1]) ** 2 < h[2] ** 2 for h in holes): s[2] = d + max(q, 0.6); break
if not a.heart: open_roof(plants)
else:      # the old giant, her landmark: on the far side of the heart, twice the stems of any other
    k = min(range(len(plants)), key=lambda i: math.hypot(plants[i]['at'][0] - 7, plants[i]['at'][1] - 9)); g_ = plants[k]; g_['r'] = 1.1; g_['stems'] = []
    for q in range(84): b = rng.uniform(0, 6.283); rr = 1.35 * math.sqrt(rng.random()); g_['stems'].append([rr * math.cos(b), rr * math.sin(b), -g_['at'][2] * (rng.uniform(.9, 1.03) if q % 4 else rng.uniform(.45, .85)), rng.uniform(0, 6.283), rng.uniform(1.15, 1.5), 1.0, rng.uniform(.26, .38), 0.0])      # (it reaches the surface and stops: a crown, no roof, so it stands in the sun itself)
if a.lay:
    L_ = json.load(open(a.lay)); S_ = np.array(SUN) / np.linalg.norm(SUN); A_ = np.array([GLADE[0], GLADE[1], -DEPTH]); all_ = [s for p in plants for s in p['stems']]; assert len(L_) == len(all_), 'solve this forest first'; cut = 0
    for s, l_ in zip(all_, L_):
        q = np.array(l_) - A_; t = q @ S_; r_ = np.linalg.norm(q - np.outer(t, S_), axis=1); hit = np.nonzero(r_ < 4.2)[0]
        if not any(s is u for u in g_['stems']):      # and nothing else hangs between the giant and the sun, from its middle up
            q = np.array(l_) - np.array([g_['at'][0], g_['at'][1], -13.0]); t = q @ S_; r_ = np.linalg.norm(q - np.outer(t, S_), axis=1); h2 = np.nonzero((t > 0) & (r_ < 4.5))[0]; hit = np.array(sorted([*hit[:1], *h2[:1]]))
        else: hit = []
        if len(hit): s[2] = max(s[2] * hit[0] / (len(l_) - 1) - .8, 1.5); cut += 1
    print('stems cut for the great opening', cut)
# what stands over whom: leaves at the surface, downstream of their feet, seen along the sun
c = np.array(CURRENT) / np.hypot(*CURRENT); top_at = np.array([[p['at'][0] + c[0] * 4.0, p['at'][1] + c[1] * 4.0, sum(s[2] for s in p['stems'] if s[2] > -p['at'][2])] for p in plants])
for p in plants:
    d2 = (top_at[:, 0] - p['at'][0]) ** 2 + (top_at[:, 1] - p['at'][1]) ** 2; cover = float((top_at[:, 2] * np.exp(-d2 / 3.6 ** 2)).sum() / 330.0)
    for s in p['stems']: s[7] = round(cover, 3); s[:] = [round(float(v), 3) for v in s]
raw = np.round(Z * 100).astype('<i2').tobytes(); open(os.path.join(a.out, 'ground.b64'), 'w').write(base64.b64encode(raw).decode())
json.dump({'schema': 'scene-place/1', 'what': 'the ribs of rock the kelp holds on to: written by tools/kelp/grow_kelp.py', 'ground': [] if a.map else ['res://assets/world/kelp_forest/kelp_sand.glb'], 'pools': [], 'stones': stones, 'rubble': [], 'clear': [], 'dunes': []}, open(os.path.join(a.out, 'rocks.json'), 'w'), separators=(',', ':'))
json.dump({'schema': 'kelp/1', 'current': CURRENT, 'bed': 0.35, 'eddy': 0.15, 'depth': DEPTH, 'leaf': 0.76, 'leaf_wide': .31, 'plants': plants, **({'look': {'floor_far': 1.0}} if a.heart else {})}, open(os.path.join(a.out, 'kelp.json'), 'w'), separators=(',', ':'))
L = [s[2] for p in plants for s in p['stems']]; on = [min(np.min(np.abs(r.far(np.array([[p['at'][0], p['at'][1], p['at'][2]]]), M, at))) for r, M, at in rows) for p in plants]
print('stones %d, rock %.0f m2 | plants %d, stems %d, %.1f km of stem, about %d leaves | K7 furthest foot from rock %.2f m | nearest plant to her way %.1f m' % (len(stones), rock.sum() * .16, len(plants), len(L), sum(L) / 1000, sum(L) * 4, max(on), min(off_way(p['at'][0], p['at'][1]) for p in plants)))

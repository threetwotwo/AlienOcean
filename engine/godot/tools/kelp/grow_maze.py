#!/usr/bin/env python3
"""grow_maze.py 0.1.0 (thread "Grow a forest of kelp", 30 Dec 2026): a first short stretch of the kelp maze, a test place to feel how it swims.
Gary, 29 Dec: "Underwater corn field maze"; 30 Dec "Ok" to one short stretch of real maze.
A plan of cells (CELL m wide) with the right way through it and its dead ends; every side of a cell that leads nowhere is a wall. A wall is two rows of plants set in turn, young ones between
them that close the lowest metre (measured 29 Dec: two rows 1.1 m apart hide 99 %). Light tells the way: the roof is open where the sun then falls on the right way, closed over the dead ends.
A holdfast needs rock: under every wall lies a low rib of it (the rock thread's three, as long as a wall), sunk so that a hand's to a knee's height shows, sand drifted against it; stones where walls meet.
On sand nothing holds, so the ways between are bare. That is why the maze is where it is.
usage: grow_maze.py <sandbox folder> <pieces folder with .sdf> [--seed 7]"""
import argparse, base64, json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [os.path.join(HERE, '..', 'rock_cast'), os.path.join(HERE, '..', 'reef_rock')]
from isle_build import Rock
ap = argparse.ArgumentParser(); ap.add_argument('out'); ap.add_argument('pieces'); ap.add_argument('--seed', type=int, default=7); ap.add_argument('--lay', default=''); a = ap.parse_args(); rng = np.random.default_rng(a.seed)
CELL, DEPTH = 7.0, 17.6
RIGHT = [(0, -2), (0, -1), (-1, -1), (-1, 0), (0, 0), (0, 1), (1, 1), (1, 2)]      # south to north; the last opens into the free water
WRONG = [[(0, -1), (1, -1), (2, -1)], [(0, 1), (-1, 1), (-1, 2)]]
OPEN = [((0, -2), (0, -3)), ((1, 2), (1, 3))]                                       # its two mouths
SUN, CURRENT = (-0.113, 0.625, 0.773), (0.14, 0.06)      # towards the sun under water at hour 15.8 (the light file's turn 4): low and ahead of her as she comes in, so leaves hang between it and her eye and glow
cells = set(RIGHT) | {c for w in WRONG for c in w}; links = {frozenset(p) for w in [RIGHT] + WRONG for p in zip(w, w[1:])} | {frozenset(p) for p in OPEN}
walls = {}
for c in cells:
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        n = (c[0] + d[0], c[1] + d[1]); k = frozenset((c, n))
        if k not in links: m = ((c[0] + n[0]) / 2 * CELL, (c[1] + n[1]) / 2 * CELL); t = (abs(d[1]), abs(d[0])); walls[k] = (np.array(m), np.array(t, float))
NX = NY = 161; X0 = Y0 = -40.0; G = 0.5; gx, gy = np.meshgrid(X0 + G * np.arange(NX), Y0 + G * np.arange(NY)); Z = -DEPTH + 0.25 + gaussian_filter(rng.standard_normal((NY, NX)), 6) * 1.6
near = np.full(Z.shape, 1e9)
for m, t in walls.values(): q = np.stack([gx - m[0], gy - m[1]], -1); s = np.clip(q @ t, -CELL / 2, CELL / 2); near = np.minimum(near, np.hypot(q[..., 0] - s * t[0], q[..., 1] - s * t[1]))
Z += 0.3 * np.exp(-(near / 2.2) ** 2)
def ground(x, y): return float(Z[int(round((y - Y0) / G)), int(round((x - X0) / G))])
BIG = ['v8_head_rib_a', 'v8_head_rib_b', 'v8_head_rib_c']; SMALL = ['v8_head_stone_a', 'v8_head_stone_c', 'v8_head_stone_d', 'v8_head_boulder_a', 'v8_head_boulder_b']; have = {k: Rock(os.path.join(a.pieces, k + '.sdf')) for k in BIG + SMALL}; stones = []; rows = []; r2 = np.random.default_rng(a.seed + 90)
def lay(k, x, y, size, turn, sink, role):      # as in grow_kelp.py: turned about the vertical, leaning little, sunk (ribs: m of sand over their origin; stones: that share of their height)
    r = have[k]; c, s = math.cos(turn), math.sin(turn); M = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]]) * size; w = r.body @ M.T; h = np.ptp(w[:, 2])
    at = np.array([x - (w[:, 0].min() + w[:, 0].max()) / 2, y - (w[:, 1].min() + w[:, 1].max()) / 2, ground(x, y) + (-sink if k in BIG else h * (1 - sink) - w[:, 2].max())]); stones.append({'piece': k, 'at': np.c_[M, at].round(5).ravel().tolist(), 'coat': 'bluff', 'role': role}); rows.append((r, M, at, (w + at).min(0), (w + at).max(0)))
for i, (m, t) in enumerate(sorted(walls.values(), key=lambda w: (*w[0], *w[1]))): lay(BIG[i % 3], *m, r2.uniform(.85, .95), (0 if t[1] else -math.pi / 2) + r2.normal(0, .07) + r2.choice([0, math.pi]), r2.uniform(.35, .6), 'the rib a wall of the maze holds on to')
for e in sorted({tuple(np.round(m + t * q * CELL / 2, 2)) for m, t in walls.values() for q in (-1, 1)}):      # where walls end or meet: worn stones, never one alone
    for q in range(3): lay(SMALL[r2.integers(5)], e[0] + r2.normal(0, .55), e[1] + r2.normal(0, .55), r2.uniform(.9, 1.7), r2.uniform(0, 6.28), r2.uniform(.4, .5), 'broken off the ribs')
def foot(x, y):      # the top of the rock there, or the sand; and how high the rock stands out
    z = ground(x, y); up = np.arange(0, 1.6, .04); best = -1.0
    for r, M, at, lo, hi in rows:
        if lo[0] < x < hi[0] and lo[1] < y < hi[1]:
            ins = r.far(np.c_[np.full(len(up), x), np.full(len(up), y), z + up], M, at) < 0
            if ins.any(): best = max(best, float(up[ins].max()))
    return z + max(best, 0.0), best
bend = [(rng.uniform(.25, .4), rng.uniform(0, 6.28), rng.uniform(.25, .5)) for _ in range(2)]
plants = []; on = []
def plant(x, y, age, stems, long_, leaf=1.0):
    x += bend[0][0] * math.sin(bend[0][2] * y * 2 + bend[0][1]); y += bend[1][0] * math.sin(bend[1][2] * x * 2 + bend[1][1]); z, rise = foot(x, y); hr = 0.14 + 0.34 * age
    best = None      # it settles on rock level enough to hold all its roots: at an edge the mound hung over
    for q, b in [(0, 0)] + [(q, b) for q in (.2, .4, .6, .8) for b in np.arange(0, 6.28, .785)]:
        u, v = x + q * math.cos(b), y + q * math.sin(b); z2, up = foot(u, v)
        if up <= .05: continue
        bad = max(z2 - foot(u + .9 * hr * i, v + .9 * hr * j)[0] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))) + .25 * q
        if best is None or bad < best[0]: best = (bad, u, v, z2, up)
        if bad < .22: break
    if best: _, x, y, z, rise = best
    on.append(rise); st = []
    for q in range(stems):
        b = 2 * math.pi * (q + rng.uniform(-.3, .3)) / stems; rr = hr * (.05 + .27 * rng.random()); st.append([rr * math.cos(b), rr * math.sin(b), long_(-z), rng.uniform(0, 6.283), rng.uniform(1.0, 1.35) * leaf, age, rng.uniform(.26, .38), 0.0])
    g = [(foot(x + .25 * i, y + .25 * j)[0]) for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))]; plants.append({'at': [x, y, z - .05], 'r': hr, 'tilt': [min(max((g[0] - g[1]) / .5, -.5), .5), min(max((g[2] - g[3]) / .5, -.5), .5)], 'stems': st})
seen = []; short = []; signs_at = []; inner = []
for m, t in walls.values():
    side = np.array([-t[1], t[0]])
    # a wall is plants, not a hedge: old ones with thick bundles of stems step forward by turns, two metres and more apart, no two alike; between and behind them half-grown and young ones close the wall, in the shade (critic, 30 Dec)
    q = -CELL / 2 + rng.uniform(0, .5); face = rng.choice([-1, 1])
    while q < CELL / 2 + .2:
        p = m + t * q + side * face * rng.uniform(.35, .85); q += rng.uniform(.75, 1.45); face = -face if rng.random() < .8 else face
        if any(k_ and (p[0] - x) ** 2 + (p[1] - y) ** 2 < 1.0 for x, y, k_ in seen): continue      # (where walls meet, no plant twice)
        seen.append((p[0], p[1], 1)); old = rng.random(); plant(p[0], p[1], .55 + .45 * old, int(8 + 9 * old + rng.integers(0, 3)), lambda d: d * rng.uniform(.35, .8) if rng.random() < .15 else d * rng.uniform(1.03, 1.1) + rng.uniform(3.0, 11.0))
    for q in np.arange(-CELL / 2, CELL / 2 + .01, .85):
        p = m + t * q + rng.uniform(-.14, .14, 2)
        if any(not k_ and (p[0] - x) ** 2 + (p[1] - y) ** 2 < .7 ** 2 for x, y, k_ in seen): continue
        seen.append((p[0], p[1], 0)); inner.append(len(plants)); plant(p[0], p[1], .3, 12, lambda d: rng.uniform(1.4, 4.2) if rng.random() < .5 else rng.uniform(5.0, 14.0), .95)
# the sign: where a wall stands between two parts of the right way, going through it is the short cut. There something has grazed: a few plants of the wall are bitten down to stumps, 1.3 m from its middle. Nobody
# who comes for the first time sees more than a gap low in the leaves; who has been through knows it (Gary, 30 Dec: "a short cut for people who have done the maze many times")
for i, c in enumerate(RIGHT):
    for n in RIGHT[i + 2:]:
        k = frozenset((c, n))
        if abs(c[0] - n[0]) + abs(c[1] - n[1]) != 1 or k not in walls: continue
        m, t = walls[k]; at = m + t * 1.3; short.append([round(float(v), 2) for v in at]); signs_at.append((at, t))
        for p in plants:
            if np.hypot(*(np.array(p['at'][:2]) - at)) < 0.95:
                for s in p['stems']: s[2] = rng.uniform(.35, 1.3)
walls_n = len(plants)
for x, y in rng.uniform(-36, 36, (900, 2)):      # the forest it stands in
    if len(plants) >= walls_n + 60: break
    if min(max(abs(x - c[0] * CELL), abs(y - c[1] * CELL)) for c in cells) < CELL / 2 + 2.2 or abs(x) < 4 and y < -10 or abs(x - CELL) < 4 and y > 10 or any(math.hypot(x - p['at'][0], y - p['at'][1]) < 2.6 for p in plants[walls_n:]): continue
    lay(SMALL[r2.integers(3)], x + bend[0][0] * math.sin(bend[0][2] * y * 2 + bend[0][1]), y + bend[1][0] * math.sin(bend[1][2] * x * 2 + bend[1][1]), r2.uniform(1.7, 2.4), r2.uniform(0, 6.28), r2.uniform(.4, .5), 'the stone a plant holds on to')
    plant(x, y, rng.uniform(.5, 1.0), int(rng.integers(8, 14)), lambda d: d * rng.uniform(1.03, 1.1) + rng.uniform(4, 13))
# the sign itself, on both sides of each good short cut, just beside the grazed gap: one young pale plant with gold edges (age over 1.5 in the record says so). There is no other like it in the maze and it never lies:
# a newcomer passes it and thinks nothing of it, a regular knows it (Gary's idea of 30 Dec, sharpened by the maze study of 1 Jan: one kind of sign, on both sides)
for at, t in signs_at:
    for s_ in (-1, 1): q = np.array(at) - t * 1.25 + np.array([-t[1], t[0]]) * s_ * 1.3; plant(q[0], q[1], .25, 6, lambda d: d * rng.uniform(1.04, 1.1), .8); [s.__setitem__(5, 2.0) for s in plants[-1]['stems']]
# the garden at the end of the first wrong way: where the fish that tempts her lives (Gary, 2 Jan 2027, on the fish: "Yes looks Pretty good"; maze study of 1 Jan: a wrong way must lead to something lovely). One low
# stone in a pool of sun, a great anemone on its top, one clump of tubes at its shoulder, low fingers at its foot (SCATTER_RULES: one leader, others of other shapes that touch it, clean sand round them)
GARDEN = np.array([14.3, -7.7]); g3 = np.random.default_rng(a.seed + 7)
def rock(k, x, y, size, turn, out_):      # as lay(), but by how high it stands out of the sand
    r_ = have[k]; c_, s_ = math.cos(turn), math.sin(turn); M = np.array([[c_, -s_, 0], [s_, c_, 0], [0, 0, 1.0]]) * size; w_ = r_.body @ M.T; at = np.array([x - (w_[:, 0].min() + w_[:, 0].max()) / 2, y - (w_[:, 1].min() + w_[:, 1].max()) / 2, ground(x, y) + out_ - w_[:, 2].max()])
    stones.append({'piece': k, 'at': np.c_[M, at].round(5).ravel().tolist(), 'coat': 'bluff', 'role': "the garden's stone: the fish swims its rounds about it"}); rows.append((r_, M, at, (w_ + at).min(0), (w_ + at).max(0)))
rock('v8_head_boulder_a', *GARDEN, 1.9, 0.6, .95); rock('v8_head_stone_a', GARDEN[0] - 1.35, GARDEN[1] - .45, 1.25, 2.2, .42); rock('v8_head_stone_d', GARDEN[0] - .8, GARDEN[1] + 1.35, .85, 4.0, .26)
reef, soft = {}, []
def grow(file, start, dx, dy, size, turn, hold, lean=(0, 0)):      # its foot goes down to the lowest rock under it
    x, y = GARDEN + (dx, dy); z = min(foot(x + hold * size * i, y + hold * size * j)[0] for i, j in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1))); up_ = np.array([lean[0], lean[1], 1.0]); up_ /= np.linalg.norm(up_); e = np.cross([0, 1.0, 0], up_); e /= np.linalg.norm(e); B = np.c_[e, np.cross(up_, e), up_]
    c_, s_ = math.cos(turn), math.sin(turn); m = np.c_[B @ np.array([[c_, -s_, 0], [s_, c_, 0], [0, 0, 1.0]]) * size, [x, y, z]].round(4).ravel().tolist(); print('garden', file, 'at', round(x, 2), round(y, 2), round(z, 2))
    if start is None: soft.append({'kind': file, 'dye': '', 'at': [m]})
    else: reef.setdefault(file, {'file': 'assets/world/lagoon_keyframe/style_nemo/' + file + '.glb', 'start': start, 'solid': True, 'to': 0, 'light': [], 'at': []}); reef[file]['light'].append(1.0); reef[file]['at'].append(m)
TUBES, FINGERS = [0, 3.0, 6.0, 12.0, 24.0], [0, 2.4, 4.5, 9.5, 15.0]
grow('anemone_magnifica', None, -.42, -.05, 1.9, .4, .16); grow('kf_kit_tubes_gold_a_v269', TUBES, .6, .5, 1.5, 2.0, .1, (.12, .1)); grow('kf_kit_fingers_gold_c_v240', FINGERS, -1.25, -.55, 1.1, 1.1, .25); grow('kf_kit_fingers_rose_a_v240', FINGERS, -.95, .85, 1.0, .3, .25)
# light on the right way: no stem lies where the sun has to come through (as in grow_kelp.py)
way = np.array(RIGHT, float) * CELL; leg = np.r_[0, np.cumsum(np.hypot(*np.diff(way, axis=0).T))]; up = np.array(SUN[:2]) / SUN[2]; c = np.array(CURRENT) / np.hypot(*CURRENT); side = np.array([-c[1], c[0]])
holes = [np.array([np.interp(q, leg, way[:, 0]), np.interp(q, leg, way[:, 1])]) + up * 13.0 for q in np.arange(0, leg[-1] + .1, 5.4)]; holes = [(h, 2.5) for h in holes]
for p in plants:
    d = -p['at'][2]; foot = np.array(p['at'][:2])
    for s in p['stems']:
        for q in np.arange(0.0, max(s[2] - d, 0), 0.4):
            at = foot + (c + side * (s[3] / 6.283 - .5) * .5) * (3.0 + .65 * q)
            if any(np.hypot(*(at - h)) < wide_ for h, wide_ in holes): s[2] = d + max(q, .4); break
# a window for the garden: every stem ends where it would come into the sun's way to the stone. Where a stem really hangs and lies only the solved ropes know (tools/kelp/kelp_lay.gd, 16 s): grow
# once, solve, grow again with --lay; lengths alone change, so the other stems stay as solved (guessing from the plants' feet left the stone dark four times, 2 Jan)
cut = 0
if a.lay:
    L_ = json.load(open(a.lay)); S_ = np.array(SUN) / np.linalg.norm(SUN); A_ = np.array([GARDEN[0] - .6, GARDEN[1] - .1, -16.0]); all_ = [s for p in plants for s in p['stems']]; assert len(L_) == len(all_), 'solve this forest first'
    for s, l_ in zip(all_, L_):
        q = np.array(l_) - A_; t = q @ S_; r_ = np.linalg.norm(q - np.outer(t, S_), axis=1); hit = np.nonzero((t > 1.0) & (r_ < 2.0 + .05 * t))[0]
        if len(hit): s[2] = max(s[2] * hit[0] / (len(l_) - 1) - .8, 1.2) * rng.uniform(.88, 1.0); cut += 1
print('stems cut for the garden\'s window', cut)
top = np.array([[p['at'][0] + c[0] * 4, p['at'][1] + c[1] * 4, sum(s[2] for s in p['stems'] if s[2] > -p['at'][2])] for p in plants])
inner = set(inner)
for k, p in enumerate(plants):
    d2 = (top[:, 0] - p['at'][0]) ** 2 + (top[:, 1] - p['at'][1]) ** 2; cover = (1.5 if k in inner else 1.0) * min(float((top[:, 2] * np.exp(-d2 / 3.6 ** 2)).sum() / 330.0), 1.6)
    for s in p['stems']: s[7] = cover; s[:] = [round(float(v), 3) for v in s]
    p['at'] = [round(float(v), 3) for v in p['at']]; p['r'] = round(p['r'], 3); p['tilt'] = [round(float(v), 3) for v in p['tilt']]
w = lambda n: open(os.path.join(a.out, n), 'w')
w('ground.b64').write(base64.b64encode(np.round(Z * 100).astype('<i2').tobytes()).decode())
json.dump({'schema': 'kelp/1', 'current': CURRENT, 'bed': .35, 'eddy': .15, 'depth': DEPTH, 'leaf': .76, 'leaf_wide': .31, 'wall': 'squeeze', 'walls': [[round(float(v), 2) for v in (*m, *t, CELL / 2)] for m, t in walls.values()], 'signs': short, 'plants': plants}, w('kelp.json'), separators=(',', ':'))
json.dump({'schema': 'sandbox-profile/1', 'level': 'kit-level/1', 'id': 'kelp_maze', 'note': 'A first short stretch of the kelp maze (Gary, 29 Dec 2026: "Underwater corn field maze"). A test place. Written by tools/kelp/grow_maze.py.', 'hour': 15.8, 'light': 'kelp_forest', 'skins': {'ground': 'sand'},
  # the garden has its own light: in the sun her eye finds the colours again, the water is a little clearer and the sun's net runs over the stone ("neutral": metres down to which it takes the water's colour back out)
  'rooms': [{'what': "the batfish's garden", 'at': [float(GARDEN[0]), float(GARDEN[1]), -14.5], 'r': 5.2, 'edge': 2.6, 'water': {'neutral': 15.4, 'ev': -.35, 'silt': 3.5, 'clear': 7.0, 'net': .5, 'sand_red': 1.3, 'glow_beams': 16.0, 'film_contrast': 1.55}}],
  'ground': {'file': 'ground.b64', 'nx': NX, 'ny': NY, 'x0': X0, 'y0': Y0, 'cell': G, 'shade': False}, 'beside': ['rocks.json'], 'stones': {'sand': '4f4a3c', 'paint': 0.8, 'floor': 0.14, 'pits': 0.15, 'shade': 0.3, 'deep': 1.25}, 'kelp': 'kelp.json', 'tempter': {'species': 'batfish', 'long': .62, 'way': [[1.5, -5.9, -13.0], [3.6, -6.9, -13.0], [8.0, -7.1, -13.3], [11.0, -7.0, -14.6], [14.2, -7.4, -15.3]], 'params': {'round_r': 1.6, 'round_v': 0.35}, 'from': [0, -1], 'look': {'silver_diffuse': 1.0}}, 'water': {'depth': DEPTH, 'stream': .1}, 'swimmer': 'girl', 'spawn': {'at': [0, -21, -14.5], 'yaw': 0}, 'way': [[round(float(x), 2), round(float(y), 2), -14.2] for x, y in way]}, w('profile.json'), indent=1)
json.dump({'schema': 'scene-place/1', 'what': 'the ribs of rock the walls of the maze hold on to: written by tools/kelp/grow_maze.py', 'ground': [], 'pools': [], 'stones': stones, 'rubble': [], 'reef': list(reef.values()), 'soft': soft, 'clear': [], 'dunes': []}, w('rocks.json'), separators=(',', ':'))
on = np.array(on); print('stones', len(stones), 'plants on rock %.0f %%, rock stands %.2f to %.2f m out of the sand under them' % ((on > 0).mean() * 100, *np.percentile(on[on > 0], [10, 90])))
print('walls', len(walls), 'plants', len(plants), 'of them in walls', walls_n, 'stems', sum(len(p['stems']) for p in plants), 'pieces', sum(math.ceil(s[2] / 3) for p in plants for s in p['stems']))

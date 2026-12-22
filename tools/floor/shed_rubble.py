#!/usr/bin/env python3
"""Shed rubble 0.3.0 (lagoon floor thread, 22 Dec 2026): coral rubble as the broken skeleton of the colonies standing above it.

Method: Fable, project files plans/look/v8/critic/fable_rubble_method_dec22.md. Five earlier rubbles grew convex solids from their own centre
(solidity .97-1.00) and laid them in bands round rock feet: rock kit, shards, eggs. Here no piece is without a parent: every piece is a cut of a
coral colony (Debris Maker coral_rubble_kit_v3: table, thicket, crest coral), lies where a colony of that kind would drop it (coral_apron v2's
rule: who sheds, how old, how deep), and if the colony stands on a rock it has slid to that rock's foot, down-current, into notches and
under ledges. Piles lie SPACING apart; the rest of every foot stays bare.

aprons(...) -> dict(V, F, C, pieces, swell): layout metres, linear colour; pieces = the placement record the checks read (checks()).
Called by game_floor.py --shed <kit folder>. Needs numpy, scipy, trimesh, fast_simplification and engine/godot/tools/lagoon_dress/kf_paint.py.
"""
import json, math, os, random, sys
import numpy as np
from scipy import ndimage

VERSION = '0.3.0'
SHED = {'table': ('table',), 'staghorn': ('thicket',), 'finger': ('thicket', 'crest_coral')}       # brains and boulders hardly break
STAGE_MIX = (('fresh', 0.05), ('broken', 0.15), ('colonised', 0.50), ('encrusted', 0.30))          # a calm lagoon's rubble is old
BURY = {'fresh': (0.0, 0.10), 'broken': (0.10, 0.25), 'colonised': (0.25, 0.50), 'encrusted': (0.30, 0.60)}
CLASSES = (('anchor', 2, 0.16, 0.24, 3000, (0.35, 0.50)), ('mid', 7, 0.10, 0.18, 2200, None), ('small', 14, 0.05, 0.09, 400, None),
           ('chip', 20, 0.025, 0.04, 80, None))   # name, pieces a pile, longest side m, triangles, burial (None = by stage)
CHIP_CAM = 4.0        # m: chips only this near a camera
SPACING = 1.1         # m: every colony that sheds has its pile, centres this far apart; those the fixed cameras see choose first
FINE_CAM, COARSE = 6.0, 0.3        # farther than this (m) from every fixed camera a piece has this share of the triangles
ROCK_R, ROCK_FULL = 0.45, 1.2         # m: a rock this wide sheds too (small corals cover it): one pile in its lee, a full one at ROCK_FULL
REACH, EFOLD = 0.9, 0.25                # m from a rock's foot
FULL_R = 0.4         # m: a colony this wide sheds a full pile, a smaller one its share by area; under MIN_R none worth a pile
MIN_R = 0.2
PILE_R = 0.45         # m: a pile's spread along the foot
SWELL, SWELL_R = 0.04, 0.3              # m: smooth sand swell under a pile, over its radius + this
RIM, RING = (-0.28, 0.20), 1.8         # m: pieces round a coral's own base lie this far inside / outside its edge, RING times a rock foot's count
WET = 0.85            # the game wets its sand, not this paint
KIN = 0.35            # pull toward the rock's own colour within KIN_M of it
KIN_M = 0.3
CUR = (0.7, -0.7)


def _kit(folder):
    import trimesh
    out = []
    for p in json.load(open(os.path.join(folder, 'index.json')))['pieces']:
        s = p['size_m']
        if p['kind'] not in ('table', 'thicket', 'crest_coral') or s[2] > (0.55 if p['kind'] == 'table' else 0.7) * max(s[:2]): continue   # only pieces that lie flat
        out.append(dict(p, path=os.path.join(folder, p['file'])))
    return out


def _lod(cache, p, tris):
    """The kit piece rounded as the reef's style (Taubin 8, then 10 Laplacian passes: fewer, softer knuckles) and cut to tris; its own colours carried by nearest vertex. -> V z-up at rest on 0, F, C"""
    key = (p['file'], tris)
    if key in cache: return cache[key]
    import trimesh
    from scipy.spatial import cKDTree
    if p['file'] not in cache:
        g = list(trimesh.load(p['path'], process=False).geometry.values())[0]; v = np.asarray(g.vertices); v = np.c_[v[:, 0], -v[:, 2], v[:, 1]]
        try: c = np.asarray(g.visual.vertex_attributes['color'])[:, :3].astype(float)
        except Exception: c = np.asarray(g.visual.to_color().vertex_colors)[:, :3] / 255.0
        c = c / max(1.0, c.max()); m = trimesh.Trimesh(v, g.faces, process=False); m.merge_vertices(merge_tex=True, merge_norm=True)
        c = c[cKDTree(v).query(m.vertices)[1]] if len(c) == len(v) else np.full((len(m.vertices), 3), 0.5)
        trimesh.smoothing.filter_taubin(m, iterations=8); trimesh.smoothing.filter_laplacian(m, iterations=10); cache[p['file']] = (m, c)
    m, c = cache[p['file']]; q = m.simplify_quadric_decimation(face_count=tris) if len(m.faces) > tris else m
    v = np.asarray(q.vertices).copy(); v[:, :2] -= (v[:, :2].min(0) + v[:, :2].max(0)) / 2; v[:, 2] -= v[:, 2].min()
    cache[key] = (v, np.asarray(q.faces), c[cKDTree(m.vertices).query(q.vertices)[1]]); return cache[key]


def _normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V)
    for k in range(3): np.add.at(N, F[:, k], n)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)


def sources(G, LF, man, pieces, eyes, foot, knoll):
    """What sheds: the layout's colonies, then every rock (its small corals are the reef's, not in the layout) -> [(kind, x, y, R, where the pile lies)]."""
    out = []; d, (ni, nj) = ndimage.distance_transform_edt(foot, return_indices=True); u = np.array(CUR) / math.hypot(*CUR); size = {}
    for it in man['items']:
        k = next((k for k in SHED if k in it['p']), None)
        if k is None or knoll in it.get('role', '') or not it['p'].startswith('kf_'): continue
        if it['p'] not in size:
            V = LF.load_glb(os.path.join(pieces, it['p'] + '.glb'))[0]; size[it['p']] = 0.25 * float(np.ptp(V[:, 0]) + np.ptp(V[:, 1]))
        x, y = it['at'][:2]; R = size[it['p']] * float(it.get('s', 1.0))
        if R < MIN_R: continue
        cx, cy = x + u[0] * R / 3, y + u[1] * R / 3; i, j = (int(round(float(v))) for v in G.ij(cx, cy)); on = bool(foot[i, j])
        if on: cx, cy = G.xs[nj[i, j]], G.ys[ni[i, j]]          # it has slid to the nearest sand off that rock
        out.append(dict(kind=k, x=x, y=y, R=R, cx=float(cx), cy=float(cy), on_rock=on, item=it['p']))
    lab, n = ndimage.label(foot); size = np.sqrt(np.bincount(lab.ravel(), minlength=n + 1) / math.pi) * G.r
    for k, (sy, sx) in enumerate(ndimage.find_objects(lab), 1):
        if size[k] < ROCK_R: continue
        m = np.pad(lab[sy, sx] == k, 2); e = np.argwhere(ndimage.binary_dilation(m) & ~m) - 2 + [sy.start, sx.start]; e = e[((e >= 0) & (e < foot.shape)).all(1)]
        e = e[~foot[e[:, 0], e[:, 1]]]; b = e[np.argmax(G.xs[e[:, 1]] * u[0] + G.ys[e[:, 0]] * u[1])]; x, y = float(G.xs[b[1]]), float(G.ys[b[0]])        # its down-current end
        out.append(dict(kind='finger', x=x, y=y, R=FULL_R * max(0.5, min(1.0, size[k] / ROCK_FULL) ** 0.5), cx=x, cy=y, on_rock=True, item=f'rock {k}'))
    return out


def aprons(G, LF, man, pieces, kit_dir, sand, plate, rock_top, rock_base, rock_col, eyes, looks, knoll, taken=None, seed=43, log=print):
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'engine', 'godot', 'tools', 'lagoon_dress'))
    os.environ.setdefault('AO_STYLE', 'nemo'); import kf_paint
    rng = random.Random(seed); bed = np.maximum(sand, plate); res = G.r
    foot = (rock_top > bed + 0.01) & (rock_base < bed + 0.05); clear = np.where(rock_top > -5, rock_base - bed, 9.0)     # room under a ledge
    d_foot = ndimage.distance_transform_edt(~foot) * res
    notch = ndimage.gaussian_filter(foot.astype(float), 0.3 / res); catch = (notch > 0.5) | ((clear > 0.25) & (clear < 0.6))
    src = sources(G, LF, man, pieces, eyes, foot, knoll)
    def open_line(e, s):    # nothing of the rock between the eye and a hand's height over the pile
        t = np.linspace(0.03, 0.97, 200); x, y = e[0] + t * (s['cx'] - e[0]), e[1] + t * (s['cy'] - e[1]); i, j = (np.rint(np.asarray(v)).astype(int) for v in G.ij(x, y))
        zs = G.sample(bed, np.array([s['cx']]), np.array([s['cy']]))[0] + 0.05; z = e[2] + t * (zs - e[2]); return not ((z < rock_top[i, j]) & (z > rock_base[i, j])).any()
    def seen(s):    # how large a pile here stands in the fixed views
        w = 0.0
        for e, l in zip(eyes, looks):
            if not open_line(e, s): continue
            a = np.array([s['cx'] - e[0], s['cy'] - e[1]]); b = np.array([l[0] - e[0], l[1] - e[1]]); r = np.linalg.norm(a)
            if r > 0.8 and a @ b > 0.75 * r * np.linalg.norm(b): w += 1 / r ** 2
        return w * min(1.0, s['R'] / FULL_R) ** 2
    piles = []
    for s in src: s['seen'] = round(float(seen(s)), 4)
    for s in sorted(src, key=lambda q: (not q['item'].startswith('rock'), q['seen']), reverse=True):
        if all(math.hypot(s['cx'] - p['cx'], s['cy'] - p['cy']) >= SPACING for p in piles): piles.append(s)
    swell = np.zeros_like(sand); d_plate = ndimage.distance_transform_edt(plate <= sand) * res
    for p in piles:
        r = np.hypot(G.X - p['cx'], G.Y - p['cy']); swell = np.maximum(swell, SWELL * LF.sstep(PILE_R + SWELL_R, 0.1, r))
    swell *= LF.sstep(0.05, 0.3, d_plate); bed = np.maximum(sand + swell, plate)
    kit = _kit(kit_dir); cache = {}; Vs, Fs, Cs, rec = [], [], [], []; o = 0
    d_base = np.where(plate > sand, -ndimage.distance_transform_edt(plate > sand), ndimage.distance_transform_edt(plate <= sand)) * res if (plate > sand).any() else np.full(sand.shape, 9.0)
    d_taken = ndimage.distance_transform_edt(~taken) * res if taken is not None and taken.any() else np.full(sand.shape, 9.0)
    near_rock = ndimage.distance_transform_edt(~(rock_top > -5), return_indices=True)[1]
    for n, p in enumerate(piles):
        de = min(math.hypot(p['cx'] - e[0], p['cy'] - e[1]) for e in eyes); near = de < CHIP_CAM; mine = []
        ring = not p['on_rock'] and d_base[tuple(int(round(float(v))) for v in G.ij(p['x'], p['y']))] <= 0
        for cls, count, lo, hi, tris, bur in CLASSES:
            if cls == 'chip' and not near: continue
            for _ in range(max(1, round(count * min(1.0, p['R'] / FULL_R) ** 2 * (RING if ring else 1.0)))):
                L = lo * (hi / lo) ** rng.random() * (0.7 if ring and cls == 'anchor' else 1.0)
                for _try in range(400):
                    d = rng.gammavariate(2.0, EFOLD * (0.45 if cls == 'anchor' else 1.0) * (0.8 if p['on_rock'] else max(0.6, p['R'] * 1.6))); a = rng.uniform(0, 2 * math.pi)
                    if d > REACH: continue
                    x, y = p['cx'] + d * math.cos(a), p['cy'] + d * math.sin(a); i, j = (int(round(float(v))) for v in G.ij(x, y))
                    if ring:         # it stands on its own old pieces: the loose ones lie round their rim, most in the lee
                        t = rng.uniform(0, p['R'] + REACH); x, y = p['x'] + t * math.cos(a), p['y'] + t * math.sin(a); i, j = (int(round(float(v))) for v in G.ij(x, y))
                        if not RIM[0] < d_base[i, j] < RIM[1] or rng.random() > 0.45 + 0.55 * max(0.0, (math.cos(a) * CUR[0] + math.sin(a) * CUR[1]) / math.hypot(*CUR)): continue
                    if d_taken[i, j] < 0.4 * L: continue       # no piece stands in a living colony
                    if foot[i, j] or clear[i, j] < 0.6 * L or (p['on_rock'] and d_foot[i, j] > REACH): continue
                    if p['on_rock'] and rng.random() > math.exp(-d_foot[i, j] / EFOLD): continue
                    if not p['on_rock'] and math.hypot(x - p['x'], y - p['y']) < 0.25 * p['R']: continue
                    if rng.random() > (1.0 if catch[i, j] else 1 / 3): continue
                    gap = min([math.hypot(x - q[0], y - q[1]) - 0.5 * (L + q[2]) * 0.8 for q in mine] + [d_foot[i, j] - 0.5 * L] + ([d_base[i, j] - 0.5 * L] if ring else []))
                    if mine and gap > 0.02: continue                                   # it touches the pile or the rock
                    if any(math.hypot(x - q[0], y - q[1]) < 0.35 * (L + q[2]) * 0.8 for q in mine if q[2] > 0.6 * L): continue     # not inside a piece its own size
                    break
                else: continue
                u, acc, st = rng.random(), 0.0, 'encrusted'
                for s_, w in STAGE_MIX:
                    acc += w
                    if u <= acc: st = s_; break
                fam = SHED[p['kind']]; c = [q for q in kit if q['kind'] in fam and q['stage'] == st and 0.7 <= L / max(q['size_m'][:2]) <= 1.3] \
                    or sorted((q for q in kit if q['kind'] in fam), key=lambda q: abs(math.log(L / max(q['size_m'][:2]))))[:3]
                q = rng.choice(c); st = q['stage']; V, F, Ck = _lod(cache, q, tris if de < FINE_CAM else int(tris * COARSE)); k = min(1.3, L / float(np.ptp(V[:, :2], axis=0).max())); V = V * k
                a = rng.uniform(0, 2 * math.pi); ca, sa = math.cos(a), math.sin(a); V = V @ np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1]]).T
                hgt = float(np.ptp(V[:, 2])); low = V[V[:, 2] < 0.3 * hgt]; zb = float(np.median(G.sample(bed, low[:, 0] + x, low[:, 1] + y)))
                z = zb - rng.uniform(*(bur or BURY[st])) * hgt; base = zb; rests = False
                for (qx, qy, ql, qtop) in mine:       # it lies up against the bigger piece it landed on, its low end still in the bed
                    if math.hypot(x - qx, y - qy) < 0.45 * (L + ql) and ql > L: z = max(z, min(qtop - 0.6 * hgt, zb - 0.01)); rests = True
                z -= max(0.0, float((V[:, 2] + z - G.sample(bed, V[:, 0] + x, V[:, 1] + y)).min()) + 0.005)      # on a slope it falls until it touches
                W = V + np.array([x, y, z]); C = kf_paint.rubble(st, W, vc=Ck, z_sand=base, N=_normals(W, F)); C = np.clip(C[:, :3] * WET, 0, 1)
                if d_foot[i, j] < KIN_M:
                    ri, rj = near_rock[:, i, j]; C = C * (1 - KIN) + KIN * rock_col(G.xs[rj], G.ys[ri])
                Vs.append(W); Fs.append(F + o); Cs.append(np.c_[C, np.ones(len(C))]); o += len(W); mine.append((x, y, L, z + hgt))
                rec.append(dict(pile=n, cls=cls, file=q['file'], kit=q['kind'], colony=p['kind'], x=round(x, 3), y=round(y, 3), L=round(L, 3), d_foot=round(float(d_foot[i, j]), 3),
                                d_col=round(math.hypot(x - p['x'], y - p['y']), 3), R=round(p['R'], 3), on_rock=p['on_rock'], rests=rests, tris=len(F)))
    log(f'shed rubble: {len(rec)} pieces in {len(piles)} piles')
    return dict(src=src, V=np.vstack(Vs), F=np.vstack(Fs), C=np.vstack(Cs), pieces=rec, piles=piles, swell=swell)


def checks(R):
    """Fable's pass table (1-6) on the built mesh and the placement record -> {check: (value, pass)}."""
    import trimesh
    V, F = R['V'], R['F']; o = 0; sol, flat, c60, c30 = [], [], [], []
    for r in R['pieces']:
        f = F[o:o + r['tris']]; o += r['tris']
        if r['L'] < 0.05: continue
        m = trimesh.Trimesh(V[f.min():f.max() + 1], f - f.min(), process=False); sol.append(m.volume / max(m.convex_hull.volume, 1e-12))
        n, a = m.face_normals, m.area_faces; seeds = np.argsort(-a)[:60]; flat.append(max(float(a[(n @ n[s]) > math.cos(math.radians(12))].sum()) for s in seeds) / float(a.sum()))
        if r['L'] >= 0.08: g = np.degrees(m.face_adjacency_angles); c60.append((g > 60).mean()); c30.append((g > 30).mean())
    L = np.array([r['L'] for r in R['pieces']]); P = np.array([[r['x'], r['y']] for r in R['pieces']]); sol = np.array(sol)
    from scipy.spatial import cKDTree
    nn = cKDTree(P).query(P, k=2)[0][:, 1]; area = math.pi * 10.0 ** 2; ce = nn.mean() / (0.5 / math.sqrt(len(P) / area))
    kin = np.mean([r['kit'] in SHED[r['colony']] and (r['d_foot'] <= REACH if r['on_rock'] else r['d_col'] <= 1.5 * r['R'] + 0.9) for r in R['pieces']])
    s = np.percentile(L, 84) / np.percentile(L, 16)
    return {'1 solidity median / share under .90': (round(float(np.median(sol)), 3), round(float((sol < 0.9).mean()), 2), bool(np.median(sol) <= 0.80 and (sol < 0.9).mean() >= 0.6)),
            '2 pieces with a parent': (round(float(kin), 3), bool(kin == 1)), '3 flat share median': (round(float(np.median(flat)), 3), bool(np.median(flat) <= 0.10)),
            '4 creases over 60 / 30 deg': (round(float(np.mean(c60)), 4), round(float(np.mean(c30)), 3), bool(np.mean(c60) <= 0.01 and np.mean(c30) <= 0.12)),
            '5 D84/D16, median, max m': (round(float(s), 2), round(float(np.median(L)), 3), round(float(L.max()), 3), bool(s >= 2.8 and L.max() <= 0.35)),
            '6 Clark-Evans, gap/length': (round(float(ce), 2), round(float(np.median(nn / L)), 2), bool(ce <= 0.70 and np.median(nn / L) <= 1.0))}

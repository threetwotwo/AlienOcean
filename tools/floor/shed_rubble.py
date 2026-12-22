#!/usr/bin/env python3
"""Shed rubble 0.5.0 (lagoon floor thread, 22 Dec 2026): broken coral in the lee of the rock it fell from.

Every piece is a cut of a coral colony (Debris Maker coral_rubble_kit_v3), of the kind that stands on that rock. It comes to rest where the current
leaves the rock, in the notches first, never on open sand. 0.4.0 (blind critics on PR 426: a flat twig cluster repeated in the open, lying on the sand): few
chunky worn pieces, a third to two thirds sunk with sand banked on them, no shape twice in a pile before all were used. 0.5.0 (critics: putty lozenges dropped at
random): only pieces that still show the coral they broke from, a forked branch or a table's edge, in twos and threes, one large, tilted into the sand.

aprons(...) -> dict(V, F, C, pieces, piles, swell): layout metres, linear colour; swell = what the sand gains round the pieces.
Called by game_floor.py --shed <kit folder>. Needs numpy, scipy, trimesh, fast_simplification and engine/godot/tools/lagoon_dress/kf_paint.py.
"""
import json, math, os, random, sys
import numpy as np
from scipy import ndimage

VERSION = '0.5.0'
SHED = {'table': ('table',), 'staghorn': ('thicket',), 'finger': ('thicket', 'crest_coral')}       # brains and boulders hardly break
STAGES = ('colonised', 'encrusted', 'broken')      # a calm lagoon's rubble is old
BURY = (0.18, 0.36)   # share of its height a piece lies sunk (deeper, and a fork shows only as a row of pebbles)
DRIFT = 0.25          # sand banked on a piece: this share of what stands out, most on its lee side
FORK = (0.28, 0.55)   # volume / volume of its hull: under it a tangle of twigs, over it a pebble; between them a piece still forks or has a broken edge
THICK = 0.30          # its shortest over its longest side at least
TILT = (15, 45)       # degrees: one end is in the sand, the other stands out
GROW = 3.5            # a worn nub may stand for one up to this much larger
TONE, TONE_K = np.array([0.50, 0.44, 0.36]), 0.65      # linear: bleached coral, warm cream-grey, mixed in by this share (the older stages' turf went olive in shade)
CLASSES = (('anchor', 1, 0.24, 0.32, 1500), ('mid', 1, 0.14, 0.18, 800), ('small', 1, 0.06, 0.09, 300))     # name, pieces a pile, longest side m, triangles
SPACING = 2.2         # m: piles of one rock stand this far apart
FINE_CAM, COARSE = 6.0, 0.4         # farther than this (m) from every fixed camera a piece has this share of the triangles
ROCK_R, PER_M = 0.45, 1.6           # a rock this wide (m) has a group in its lee, a bigger one one per this many metres of its radius
REACH, EFOLD = 0.6, 0.16            # m from a rock's foot
PILE_R = 0.30         # m: a group's spread along the foot
SWELL, SWELL_R = 0.03, 0.3          # m: smooth sand swell under a pile, over its radius + this
KIN = 0.2             # pull toward the rock's own colour
CUR = (0.7, -0.7)     # the lagoon's current, layout frame


def _kit(folder):
    import trimesh
    out = []
    for p in json.load(open(os.path.join(folder, 'index.json')))['pieces']:
        s = p['size_m']
        if p['kind'] not in ('table', 'thicket', 'crest_coral') : continue
        out.append(dict(p, path=os.path.join(folder, p['file'])))
    return out


def _lod(cache, p, tris):
    """The kit piece rounded as the reef's style (Taubin 6, then 2 Laplacian passes: worn, but the break still shows) and cut to tris; its own colours carried by nearest vertex. -> V z-up at rest on 0, F, C"""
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
        trimesh.smoothing.filter_taubin(m, iterations=6); trimesh.smoothing.filter_laplacian(m, iterations=2); cache[p['file']] = (m, c)
    m, c = cache[p['file']]; q = m.simplify_quadric_decimation(face_count=tris) if len(m.faces) > tris else m
    v = np.asarray(q.vertices).copy(); v[:, :2] -= (v[:, :2].min(0) + v[:, :2].max(0)) / 2; v[:, 2] -= v[:, 2].min()
    cache[key] = (v, np.asarray(q.faces), c[cKDTree(m.vertices).query(q.vertices)[1]]); return cache[key]


def _normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V)
    for k in range(3): np.add.at(N, F[:, k], n)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)


def sources(G, man, foot, knoll):
    """Every rock's lee: where what breaks off its corals comes to rest -> [(kind of coral, x, y on the sand at the foot, pile size 0-1)]."""
    out = []; u = np.array(CUR) / math.hypot(*CUR); lab, n = ndimage.label(foot); size = np.sqrt(np.bincount(lab.ravel(), minlength=n + 1) / math.pi) * G.r
    b = ndimage.gaussian_filter(foot.astype(float), 0.25 / G.r); gy, gx = np.gradient(b); lee = -(gx * u[0] + gy * u[1]) / (np.hypot(gx, gy) + 1e-9)      # +1: the current leaves the rock here
    near = ndimage.distance_transform_edt(~foot, return_indices=True)[1]; rim = ndimage.binary_dilation(foot) & ~foot; own = np.where(rim, lab[near[0], near[1]], 0); kinds = {}
    for it in man['items']:
        k = next((k for k in SHED if k in it['p']), None)
        if k is None or not it['p'].startswith('kf_') or knoll in it.get('role', ''): continue
        i, j = (int(round(float(v))) for v in G.ij(*it['at'][:2])); kinds.setdefault(int(lab[i, j]), []).append((k, it['at'][0], it['at'][1])) if 0 <= i < G.ny and 0 <= j < G.nx else None
    for k in range(1, n + 1):
        if size[k] < ROCK_R: continue
        e = np.argwhere((own == k) & (lee > 0.5)); e = e[np.argsort(-lee[e[:, 0], e[:, 1]] * (b[e[:, 0], e[:, 1]] + 0.3))]; got = []      # a notch in the lee holds the most
        for i, j in e:
            x, y = float(G.xs[j]), float(G.ys[i])
            if len(got) >= max(1, round(size[k] / PER_M)): break
            if any(math.hypot(x - a, y - c) < SPACING for a, c in got): continue
            got.append((x, y)); q = min(kinds.get(k, [('finger', x, y)]), key=lambda q: math.hypot(q[1] - x, q[2] - y))[0]
            out.append(dict(kind=q, x=x, y=y, k=max(0.4, min(1.0, size[k])), rock=k))
    return out


def aprons(G, LF, man, kit_dir, sand, plate, rock_top, rock_base, rock_col, eyes, knoll, taken=None, seed=43, log=print):
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'engine', 'godot', 'tools', 'lagoon_dress'))
    os.environ.setdefault('AO_STYLE', 'nemo'); import kf_paint, trimesh
    bed = np.maximum(sand, plate); res = G.r; foot = (rock_top > bed + 0.01) & (rock_base < bed + 0.05); clear = np.where(rock_top > -5, rock_base - bed, 9.0)     # room under a ledge
    d_foot = ndimage.distance_transform_edt(~foot) * res; piles = sources(G, man, foot, knoll); swell = np.zeros_like(sand)
    for p in piles: swell = np.maximum(swell, SWELL * p['k'] * LF.sstep(PILE_R + SWELL_R, 0.1, np.hypot(G.X - p['x'], G.Y - p['y'])))
    if taken is not None: d_taken = ndimage.distance_transform_edt(~(taken | (plate > sand))) * res; swell *= LF.sstep(0.05, 0.3, d_taken)
    else: d_taken = np.full(sand.shape, 9.0)
    bed = np.maximum(sand + swell, plate); cache = {}; kit = []; Vs, Fs, Cs, rec = [], [], [], []; o = 0; drift = np.zeros_like(sand); u = np.array(CUR) / math.hypot(*CUR)
    for q in _kit(kit_dir):
        if q['stage'] not in STAGES: continue
        V, F, _ = _lod(cache, q, 800); s = np.ptp(V, axis=0); m = trimesh.Trimesh(V, F, process=False)
        if FORK[0] <= abs(m.volume) / m.convex_hull.volume <= FORK[1] and s.min() / s.max() >= THICK: kit.append(q)
    near_rock = ndimage.distance_transform_edt(~(rock_top > -5), return_indices=True)[1]
    for n, p in enumerate(piles):
        rng = random.Random(f'{seed} {p["x"]:.1f} {p["y"]:.1f}'); de = min(math.hypot(p['x'] - e[0], p['y'] - e[1]) for e in eyes); mine = []      # a pile depends on its own place only
        c = [q for q in kit if q['kind'] in SHED[p['kind']]]; c = c if len(c) >= 5 else kit; deck = []
        for cls, count, lo, hi, tris in CLASSES:
            for _ in range(count if cls != 'small' or p['k'] > 0.6 else 0):
                L = lo * (hi / lo) ** rng.random()
                for _try in range(400):
                    a = rng.uniform(0, 2 * math.pi); t = PILE_R * math.sqrt(rng.random()); x, y = p['x'] + t * math.cos(a), p['y'] + t * math.sin(a); i, j = (int(round(float(v))) for v in G.ij(x, y))
                    if not (0 <= i < G.ny and 0 <= j < G.nx) or foot[i, j] or clear[i, j] < 0.6 * L or d_foot[i, j] > REACH or d_taken[i, j] < 0.5 * L: continue
                    if rng.random() > math.exp(-max(0.0, d_foot[i, j] - 0.4 * L) / (EFOLD * (0.5 if cls == 'anchor' else 1.0))): continue
                    if any(math.hypot(x - q[0], y - q[1]) < 0.40 * (L + q[2]) for q in mine): continue
                    break
                else: continue
                if not deck: deck = rng.sample(c, len(c))                    # every shape once before any comes again
                q = next((q for q in deck if L / max(q['size_m'][:2]) <= GROW), None) or max(c, key=lambda q: max(q['size_m'][:2]))
                if q in deck: deck.remove(q)
                V, F, Ck = _lod(cache, q, tris if de < FINE_CAM else int(tris * COARSE)); V = V * min(GROW, L / float(np.ptp(V[:, :2], axis=0).max()))
                a, b = rng.uniform(0, 2 * math.pi), math.radians(rng.choice((-1, 1)) * rng.uniform(*TILT)); ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
                V = V @ (np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, cb, -sb], [0, sb, cb]])).T; V[:, 2] -= V[:, 2].min(); hgt = float(V[:, 2].max()); low = V[V[:, 2] < 0.3 * hgt]
                zb = float(np.median(G.sample(bed, low[:, 0] + x, low[:, 1] + y))); z = zb - rng.uniform(*BURY) * hgt
                z -= max(0.0, float((V[:, 2] + z - G.sample(bed, V[:, 0] + x, V[:, 1] + y)).min()) + 0.005)      # on a slope it falls until it touches
                W = V + np.array([x, y, z]); out_ = max(0.0, z + hgt - zb); cx, cy = x + 0.3 * L * u[0], y + 0.3 * L * u[1]; drift = np.maximum(drift, DRIFT * out_ * np.exp(-((G.X - cx) ** 2 + (G.Y - cy) ** 2) / (0.6 * L + 0.04) ** 2))
                C = np.clip(kf_paint.rubble(q['stage'], W, vc=Ck, z_sand=zb - 0.1, N=_normals(W, F))[:, :3], 0, 1); lum = C @ np.array([0.2126, 0.7152, 0.0722]); ri, rj = near_rock[:, i, j]
                C = (1 - TONE_K) * C + TONE_K * TONE * np.clip(lum / max(float(np.median(lum)), 1e-3), 0.75, 1.25)[:, None] * rng.uniform(0.9, 1.08); C = C * (1 - KIN) + KIN * rock_col(G.xs[rj], G.ys[ri])
                Vs.append(W); Fs.append(F + o); Cs.append(np.c_[np.clip(C, 0, 1), np.ones(len(C))]); o += len(W); mine.append((x, y, L))
                rec.append(dict(pile=n, cls=cls, file=q['file'], x=round(x, 3), y=round(y, 3), L=round(L, 3), d_foot=round(float(d_foot[i, j]), 3), tris=len(F)))
    log(f'shed rubble: {len(rec)} pieces in {len(piles)} piles, {len({r["file"] for r in rec})} shapes')
    return dict(V=np.vstack(Vs), F=np.vstack(Fs), C=np.vstack(Cs), pieces=rec, piles=piles, swell=swell + drift * ~foot)


def checks(R):
    """{check: (value, pass)}: pieces lie at a rock's foot, sizes vary, no pile repeats a shape before all were used."""
    L = np.array([r['L'] for r in R['pieces']]); far = max(r['d_foot'] for r in R['pieces']); s = np.percentile(L, 84) / np.percentile(L, 16)
    rep = max(max(np.unique([r['file'] for r in R['pieces'] if r['pile'] == n], return_counts=True)[1]) for n in {r['pile'] for r in R['pieces']})
    return {'1 farthest from a rock, m': (far, bool(far <= REACH)), '2 D84/D16': (round(float(s), 2), bool(s >= 1.8)), '3 most copies of a shape in a pile': (int(rep), bool(rep <= 1))}

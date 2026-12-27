#!/usr/bin/env python3
"""garden_step.py 0.6.0 (garden picture thread, 26 Dec 2026): one more reef into a place that stands already, without building the whole place again.
Works on the place's own scene.json (stones and corals as 3 x 4 matrices) from a plan in words, so the plan is the source and nothing is moved by hand:
  reefs     stones already in the game, turned, scaled and sunk to a height over the sand, each with a coat of corals grown on its own surface: whole fields of one kind, largest on the crest, seats taken from the stone's faces
  keep_n    the place may not hold more living corals than before: as many go out as come in, first those standing inside a bigger one, then the smallest seen from the fewest places on the ways, never one wider than 1.2 m (a place's leaders)
            with "box" [[x, y], [x, y]] no new stone: the bare faces of the stone of that piece nearest to "at" get corals there, round those it wears
  at_most   how many living corals the place may hold when all is done: the ones too many go as with keep_n
  gather    a mound's crowd of small equal corals becomes a few large smooth forms and broad touching cushions of one kind and colour (see gather)
  apart     no copies side by side: every small coral of a hill gets a real other shape of its colour, turn, lean and size, no mesh twice within a metre; small groups with one leader and bare rock between them, places and colours stay (see apart)
  group     a few pieces of different build set by hand, the large ones first, small corals under them go (see group)
  put       one large coral of the kit on the sand with small ones round its foot (see put)
  cover     bare rock that an eye sees gets small corals of the field beside it, only as many as it takes (see cover)
  drift     a low bed of small corals on the sand at a reef's foot (see drift)
  new       [[piece, [where its levels begin]], ...] pieces of the kit the place has none of yet, so that gather and drift may choose them; then, if wanted, "soft" = she swims through it (sea whips), and a number = "fine" in the scene: it keeps its near shapes so many times as far (a clam's painted ribs)
  newer     [[piece, piece], ...] the same coral in a newer make, in the same seats: nothing else moves
  drop      [[file word, [x, y, z], r], ...] single corals that go (one that sticks out over nothing), before all the rest
  hidden    the same, as the very last thing, so nothing else moves: corals no view can see, near an eye, where each is a whole bush to draw
  tidy      true in a place's last plan: files no coral uses any more leave the scene, so the game does not load them
  chips_to  m from the eye at which the broken bits and shells round the reefs' feet end (a bit of 5 cm is 3 points of 1280 wide at 8 m)
  soft      one swaying coral or anemone that stands already gets another size and seat: "near" its place [x, y, z], "k" x its model's size, "at" [x, y], "sink" m into the sand there
  free      places animals need stay bare: {"name", "at": [[x, y, z, r], ...]}, no coral's body within r of them; "cover" takes the same list as "leave", "gather" as [x, y, r]
  swap      corals of some files in a box become another file of the same height ("kinds": [[from, to], ...]; a red fan is brown at 12 m, a lavender one still lavender)
  paint     how light the corals of a few files stand in a box (x, y, and z if wanted): "light" = x of their own paint, "times" = x of what they have, "least" = none under x of their own paint
  ledge     half-buried ledges (the rock kit's: high broken side, low side under the sand): {"name", "piece", "at": [x, y], "turn": degrees, "scale", "sink": m, "fit": m it may shift, to lie under the corals that stand there (root_on.fit finds place and turn), "seats": [[file word, x, y, z], ...] corals set onto it by hand, "gather": m from how far round it corals may come onto it, "reach": how far each may move}
  root      the last step of every plan since 27 Dec 2026 (Gary: corals don't grow on the sand bed): what stands on sand slides onto rock at most "reach" m (.6) away; "drop": true = what finds none leaves. Without it a plan that puts a new coral on sand is refused (rooted.py)
            "clear": .9 = afterwards, what is rooted but still lies on bare sand beside its stone slides up it, at most so many metres (rooted.py --seen)
usage: garden_step.py <place folder> <plan.json> [--out scene.json]      then the coats (garden_coats.py) are laid again
A plan: {"reefs": [{"name", "piece", "at": [x, y], "top": m over the sand, "scale", "turn": degrees, "fields": [["lilac", 0.6], ["teal", 0.4]] crest first, "wide": m of its widest corals, "cover": share of the
seats, "bare_to": [x, y] the side left bare, "pack": how close they stand, share of their two widths, "steep": how far a seat may lean outwards, z of the way out of the stone (-.05; -.4 = under an overhang too), "light": x of the corals' paint, "seed"}]}
Frame: the place's, x right, y away, z over the sea."""
import argparse, base64, json, os, struct, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE, os.path.join(HERE, '../reef_rock')]
import garden_coats
from finish_head import read_glb
PIECES = os.path.join(GODOT, 'assets/world/lagoon_keyframe/style_nemo')
# a field's kinds: the files whose name holds one of these words, as they stand in the scene already (so nothing new has to be loaded)
FIELD = {'lilac': ('thicket_e0_lilac', 'thicket_e1_lilac', 'thicket_e2_lilac'), 'bluebell': ('_bluebell_',), 'orchid': ('_orchid_',), 'teal': ('bush_teal_o', 'bush_teal_w'), 'gold': ('staghorn_a0_gold', 'staghorn_a1_gold', 'staghorn_a2_gold', 'staghorn_a3_gold', 'staghorn_a4_gold'), 'goldfinger': ('fingers_gold_a', 'fingers_gold_b', 'fingers_gold_c', 'fingers_gold_e', 'fingers_gold_f'),
         'cream': ('thicket_e_cream', 'thicket_e1_cream', 'thicket_e2_cream'), 'rose': ('bush_rose_o', 'bush_rose_w'), 'rosethicket': ('thicket_f0_rose', 'thicket_f1_rose', 'thicket_f2_rose', 'thicket_f3_rose'), 'mintdome': ('dome_b1_mint', 'dome_b2_mint', 'dome_b4_mint'), 'violetdome': ('dome_a1_violet', 'dome_a2_violet', 'dome_a3_violet'),
         'violetplate': ('plate_a1_violet', 'plate_a2_violet', 'plate_a3_violet'), 'mintplate': ('plate_b1_mint', 'plate_b2_mint', 'plate_b3_mint'), 'pinkplate': ('plate_a1_pink', 'plate_a2_pink'), 'violetfan': ('fan_tall_lavender', 'fan_tall1_lavender', 'fan_tall2_lavender'),
         'pinkfan': ('fan_tall_pink', 'fan_tall1_pink', 'fan_tall2_pink'), 'lilacpillar': ('pillar_a_lilac', 'pillar_b_lilac')}
HUES = ('lilac', 'bluebell', 'orchid', 'teal', 'gold', 'cream', 'rose', 'mint', 'violet', 'salmon', 'pink', 'lavender', 'ochre')
norm = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Sand:
    """the ground's height as it is seen: the level's map, and over it the sand that has drifted against the rocks (tools/rock_cast/sand_bank.py, a file named *bank* among the ground's "drawn")"""
    def __init__(self, box, g):
        self.h = np.frombuffer(base64.b64decode(open(os.path.join(box, g['file'])).read()), '<i2').reshape(g['ny'], g['nx']) / 100.0; self.o = (g['x0'], g['y0']); self.c = g['cell']; self.bank = None
        for f in g.get('drawn', []):
            if 'bank' in os.path.basename(f): sys.path.append(os.path.join(HERE, '../rock_cast')); from sand_bank import drawn; P = drawn(f.replace('res:/', GODOT))[0]; self.bank = cKDTree(P[:, :2]), P[:, 2]
    def __call__(self, p):
        p = np.atleast_2d(p); z = self.bed(p)
        if self.bank is None: return z
        d, i = self.bank[0].query(p[:, :2], k=4, distance_upper_bound=.13); w = 1 / np.maximum(d, 1e-4); w[~np.isfinite(d)] = 0; k = w.sum(1) > 0; h = np.r_[self.bank[1], 0]; z[k] = np.maximum(z[k], (w[k] * h[i[k]]).sum(1) / w[k].sum(1)); return z
    def bed(self, p):
        p = np.atleast_2d(p); u = np.clip((p[:, 0] - self.o[0]) / self.c, 0, self.h.shape[1] - 1.001); v = np.clip((p[:, 1] - self.o[1]) / self.c, 0, self.h.shape[0] - 1.001); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; h = self.h
        return h[j, i] * (1 - a) * (1 - b) + h[j, i + 1] * a * (1 - b) + h[j + 1, i] * (1 - a) * b + h[j + 1, i + 1] * a * b


def size(file):
    """how wide and how high a coral's file is at scale 1 (z up)"""
    b = open(os.path.join(GODOT, file), 'rb').read(4000000); n = struct.unpack('<I', b[12:16])[0]; d = json.loads(b[20:20 + n]); lo = np.full(3, 9e9); hi = -lo
    for m in d['meshes']:
        if 'COL' in m.get('name', '').upper(): continue
        for p in m['primitives']: a = d['accessors'][p['attributes']['POSITION']]; lo = np.minimum(lo, a['min']); hi = np.maximum(hi, a['max'])
    return max(hi[0] - lo[0], hi[2] - lo[2]), hi[1]


def seats(V, F, sand, gap, r, steep=-.05):
    """points on the stone's faces, a gap apart, with the way out of the stone there"""
    p, q, k = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; n = np.cross(q - p, k - p); a = np.linalg.norm(n, axis=1); n = norm(n)
    j = r.choice(len(F), int(a.sum() / 2 / (gap * gap / 5)), p=a / a.sum()); u = r.random((len(j), 2)); f = u.sum(1) > 1; u[f] = 1 - u[f]; S = p[j] + u[:, :1] * (q - p)[j] + u[:, 1:] * (k - p)[j]; M = n[j]
    if np.einsum('ij,ij->i', S - V.mean(0), M).mean() < 0: M = -M
    ok = (M[:, 2] > steep) & (S[:, 2] > sand(S) + .3); S, M = S[ok], M[ok]; t = cKDTree(S); free = np.ones(len(S), bool); keep = []
    for i in r.permutation(len(S)):
        if free[i]: keep.append(i); free[t.query_ball_point(S[i], gap)] = False
    return S[keep], norm(np.array([M[t.query_ball_point(S[i], .4)].mean(0) for i in keep]))


def reef(s, by, sand, d, ways):
    r = np.random.default_rng(d['seed']); X, F, _ = read_glb(os.path.join(PIECES, d['piece'] + '.glb')); X = X.astype(float); near = []
    if 'box' in d:      # a stone that stands already: only its faces in the box, round the corals it wears
        q = min((q for q in s['stones'] if q['piece'] == d['piece']), key=lambda q: np.hypot(*(np.array(q['at']).reshape(3, 4)[:, :3] @ X.mean(0) + np.array(q['at']).reshape(3, 4)[:, 3] - np.r_[d['at'], 0])[:2])); m = np.array(q['at']).reshape(3, 4); V = X @ m[:, :3].T + m[:, 3]
        near = [(np.array(c)[[3, 7, 11]], .8 * size(e['file'])[0] * np.linalg.norm(np.array(c)[[0, 4, 8]])) for e in s['reef'] if 'light' in e for c in e['at'] if all(a - 2 < v < b + 2 for a, v, b in zip(d['box'][0], (c[3], c[7]), d['box'][1]))]; at = np.array(d['at'], float)
    else:
        a = np.radians(d['turn']); R = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.]]) * d['scale']
        c = np.r_[(X[:, :2].min(0) + X[:, :2].max(0)) / 2, X[:, 2].max()]; at = np.array(d['at'], float); T = np.r_[at, sand(at)[0] + d['top']] - R @ c; V = X @ R.T + T; s['stones'].append({'piece': d['piece'], 'at': np.round(np.c_[R, T].reshape(-1), 4).tolist()})
    out = V[:, 2] > sand(V); foot = V[out]; lane = min(cKDTree(w).query(foot[:, :2])[0].min() for w in ways); C, N = seats(V, F, sand, .3, r, d.get('steep', -.05))
    if 'box' in d: ok = ((C[:, :2] > d['box'][0]) & (C[:, :2] < d['box'][1])).all(1); C, N = C[ok], N[ok]
    lo, hi = C[:, 2].min(), C[:, 2].max(); mid = np.median(C[:, :2], axis=0); w0 = np.percentile(np.linalg.norm(C[:, :2] - mid, axis=1), 90); b = np.array(d.get('bare_to', [0, 0]), float); b = b - mid if np.any(b) else b * 0; b /= max(np.hypot(*b), 1e-9)
    wav = np.sin(C @ (r.normal(0, 1, (6, 3)) * 1.1).T + r.uniform(0, 6.28, 6)).sum(1) / 2.4; high = (C[:, 2] - lo) / (hi - lo) - .5 * ((C[:, :2] - mid) @ b) / w0 + .12 * wav; order = np.argsort(-high); order = order[:int(len(order) * d.get('cover', .8))]
    cut = np.cumsum([f[1] for f in d['fields']]); got = []; step = {}
    for no, i in enumerate(order):
        f = int(np.searchsorted(cut, min(no / len(order) + .06 * wav[i], cut[-1] - 1e-6))); f = min(f, len(cut) - 1); kind = d['fields'][f][0]; w = d['wide'] * (1.2 if f not in step else r.uniform(.55, 1.0)) * (1.25 if 'fan' in kind else 1); step.setdefault(f, 0)
        if any(np.linalg.norm(C[i] - x) < d.get('pack', .33) * (w + y) for x, y in got + near): continue
        e = by[kind][int(r.integers(len(by[kind])))]; k = w / e['size'][0 if 'fan' not in kind else 1]; up = norm(.6 * N[i] + .5 * np.array([0, 0, 1.])); y = r.normal(0, 1, 3) if 'fan' not in kind else np.r_[ways[0][0] - at, 0]; y = norm(y - up * (y @ up)); x = np.cross(y, up)
        e['e']['at'].append(np.round(np.c_[x * k, y * k, up * k, C[i] - up * .05 * w].reshape(-1), 4).tolist())
        e['e'].setdefault('light', []).append(round(float(d.get('light', .84) * (.86 + .28 * (C[i, 2] - lo) / (hi - lo))), 3)); got.append((C[i], w)); step[f] += 1
    print('%s: stone %.1f m wide, top %.1f over the sand, %d corals, %.1f m clear of her ways' % (d['name'], np.ptp(foot[:, :2], axis=0).max(), foot[:, 2].max() - sand(at)[0], len(got), lane)); return len(got)


def out(s, n, added, ways, sand):
    """n living corals go: first those inside a bigger one, then the smallest that few places on her ways can see"""
    P = []; L = [(e, i) for e in s['reef'] if 'light' in e for i in range(len(e['at']))]; wide = {e['file']: size(e['file']) for e in s['reef'] if 'light' in e}
    for e, i in L: m = np.array(e['at'][i]).reshape(3, 4); P.append([*(m[:, 3] + m[:, 2] * .5 * wide[e['file']][1]), wide[e['file']][0] * np.linalg.norm(m[:, 0])])
    P = np.array(P); t = cKDTree(P[:, :3]); inside = np.zeros(len(P)); new = np.array([(id(e), i) in added for e, i in L])
    for a in range(len(P)):
        for b in t.query_ball_point(P[a, :3], 1.2):
            if P[b, 3] > 1.15 * P[a, 3]: inside[a] = max(inside[a], 1 - np.linalg.norm(P[a, :3] - P[b, :3]) / (.5 * P[b, 3]))
    ST = np.concatenate([(lambda X, m: X[::3] @ m[:, :3].T + m[:, 3])(read_glb(os.path.join(PIECES, q['piece'] + '.glb'))[0].astype(float), np.array(q['at']).reshape(3, 4)) for q in s['stones']]); seen = np.zeros(len(P), int); B = np.radians(2.5)
    W = np.concatenate([a + (b - a) * np.linspace(0, 1, max(2, int(np.linalg.norm(b - a) / 2.5)))[:, None] for w in ways for a, b in zip(w, w[1:])]); Z = np.maximum(sand(W) + 1.4, -8.2)
    for x, y, z in np.c_[W, Z]:
        for o in ((0, 0, 0), (2.5, 0, .6), (-2.5, 0, .6), (0, 2.5, .6), (0, -2.5, .6)):
            v = np.array([x, y, z]) + o; q = ST - v; l = np.linalg.norm(q, axis=1); k = (l < 32) & (l > .3); q, l = q[k], l[k]; H = np.full((72, 145), 1e9)
            np.minimum.at(H, ((np.arcsin(np.clip(q[:, 2] / l, -1, 1)) / B + 36).astype(int).clip(0, 71), (np.arctan2(q[:, 1], q[:, 0]) / B + 72).astype(int).clip(0, 144)), l)
            q = P[:, :3] - v; l = np.linalg.norm(q, axis=1); seen += (l < 27) & (l < H[(np.arcsin(np.clip(q[:, 2] / l, -1, 1)) / B + 36).astype(int).clip(0, 71), (np.arctan2(q[:, 1], q[:, 0]) / B + 72).astype(int).clip(0, 144)] + .7 + .25 * P[:, 3])
    o = [i for i in np.lexsort((P[:, 3], seen, -(inside > .3).astype(int), -(seen == 0).astype(int))) if not new[i] and P[i, 3] < 1.2][:n]; go = {}
    for i in o: go.setdefault(id(L[i][0]), set()).add(L[i][1])
    for e in s['reef']:
        if id(e) in go: keep = [i for i in range(len(e['at'])) if i not in go[id(e)]]; [e.__setitem__(k, [e[k][i] for i in keep]) for k in ('at', 'light', 'clump', 'role') if k in e]
    print('out: %d corals, %d never seen, %d inside a bigger one, widest of the others %.2f m' % (len(o), (seen[o] == 0).sum(), ((inside[o] > .3) & (seen[o] > 0)).sum(), P[o, 3][(inside[o] <= .3) & (seen[o] > 0)].max(initial=0)))


def bare(s, sand, at, r, steep, rng, low=.15):
    """points on the stones within r of a place where a coral could stand, and the way out of the stone there, in random order: as many a square metre on every stone"""
    X, N, A = [np.zeros((0, 3))], [np.zeros((0, 3))], [np.zeros(0)]
    for q in s['stones']:
        m = np.array(q['at']).reshape(3, 4); V, F = read_glb(os.path.join(PIECES, q['piece'] + '.glb'))[:2]; V = V.astype(float) @ m[:, :3].T + m[:, 3]
        if np.linalg.norm(V[:, :2] - at, axis=1).min() > r: continue
        T = V[F]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1); n = norm(n); c = T.mean(1); n = n if np.einsum('ij,ij->i', c - V.mean(0), n).mean() > 0 else -n; k = (np.linalg.norm(c[:, :2] - at, axis=1) < r) & (n[:, 2] > steep) & (a > 0); X.append(c[k]); N.append(n[k]); A.append(a[k])
    X, N, A = np.concatenate(X), np.concatenate(N), np.concatenate(A); k = X[:, 2] > sand(X) + low if len(X) else []; X, N, A = X[k], N[k], A[k]; o = rng.choice(len(X), min(len(X), 3000), replace=False, p=A / A.sum()) if len(X) else []; return X[o], N[o]


def gather(s, d, sand):
    """A mound's crowd of small equal corals becomes a few large smooth forms with calm fields of one colour round them ("too many small equal finger corals", both critics, round 56).
    big: [[file words, width m, colours of the crowd it stands in (or any)], ...] each takes the seat of the small coral with the most small ones round it that faces the eye, and those under it go. fields: [[[x, y, z], r, field], ...] the branching corals within r of a point
    take the field's kind, at the width they had. A large form stands nearly upright, a table level, and only where the reef is no steeper than "flat" (z of the way out of it). far_from: [[x, y, z, k], ...] an eye no large form may stand nearer to than k times its width. thin: this share of the small ones left (under .8 m) goes, first those whose nearest neighbours have another colour.
    cushions: [n, big, little] the small branching corals become n cushions, as films pack them (both critics, 25 Dec: "dotted, not massed"): each of the one kind and colour that has most of its ground, big m wide in the middle, little at its rim, "gap" of the two widths apart so that they touch;
    bare rock between them that faces the eye gets seats too ("fill": 0 = not, "steep": how far it may lean). "kinds": [[colour, kind], ...] in place of the most common one. "sizes": [1.35, 1, .65] = side by side three clearly different ones (all alike they read as copies). "reach": how far past a cushion's rim bare rock is filled (1.25), "near": how close the ones on bare rock stand (.37). "under": how close to a table's foot they may stand, share of its width (.45 = none under it). "leave": [[x, y, r], ...] nothing changes there; the clownfish's home is always left, it must be seen from in front"""
    wide = {e['file']: size(e['file'])[0] for e in s['reef'] if 'light' in e}; at, eye = np.array(d['at'], float), np.array(d['eye'], float); had = 0
    free = lambda p: np.all([np.linalg.norm(p - x, axis=1) > r for *x, r in d.get('leave', [])] or [np.ones(len(p), bool)], axis=0)
    def corals():
        L = [(e, i) for e in s['reef'] if 'light' in e for i in range(len(e['at']))]; M = np.array([e['at'][i] for e, i in L]).reshape(-1, 3, 4); w = np.array([wide[e['file']] for e, i in L]) * np.linalg.norm(M[:, :, 0], axis=1); return L, M, w, (np.linalg.norm(M[:, :2, 3] - at[:2], axis=1) < d['r']) & free(M[:, :2, 3])
    def go(L, o):
        k = {}
        for i in o: k.setdefault(id(L[i][0]), set()).add(L[i][1])
        for e in s['reef']:
            if id(e) in k: q = [i for i in range(len(e['at'])) if i not in k[id(e)]]; [e.__setitem__(n, [e[n][i] for i in q]) for n in ('at', 'light', 'clump', 'role') if n in e]
    twig = lambda e: any(w in e['file'] for w in ('thicket', 'fingers', 'bush', 'staghorn')); hue = lambda e: next((w for w in HUES if w in e['file']), '')
    set_ = []
    for words, w, *among in d.get('big', []):
        L, M, W, near = corals(); had = had or int(near.sum()); P = M[:, :, 3]; U = norm(M[:, :, 2]); small = np.array([twig(e) for e, i in L]) & (W < d.get('lead', 1.6)); own = np.array([not among or hue(e) in among[0] for e, i in L]); t = cKDTree(P); best = (-1, 0)
        for i in np.flatnonzero(near & small):
            q = np.array(t.query_ball_point(P[i], .5 * w)); see = norm(eye - P[i]) @ U[i]; lead = q[~small[q]]
            if see < .15 or U[i][2] < d.get('flat', .45) or any(np.linalg.norm(P[i] - x) < w * k for *x, k in d.get('far_from', [])) or (len(lead) and (W[lead] > .5 * w).any()) or any(np.linalg.norm(P[i] - x) < .62 * (w + y) for x, y in set_): continue
            v = ((small & own)[q].sum() - (small & ~own)[q].sum()) * (.4 + see) / (1 + .04 * np.linalg.norm(eye - P[i])); best = max(best, (v, i))
        if best[0] < 0: print('  no seat for a', words, w); continue
        i = best[1]; e = min((e for e in s['reef'] if 'light' in e and any(a in e['file'] for a in words)), key=lambda e: abs(wide[e['file']] * 2 - w)); k = w / wide[e['file']]; up = norm((.25 if any('tiers' in a or 'plate' in a for a in words) else .5) * U[i] + [0, 0, .7]); x = norm(np.cross(up, M[i, :, 1] / np.linalg.norm(M[i, :, 1]))); y = np.cross(up, x)
        c = np.round(np.c_[x * k, y * k, up * k, P[i] - up * d.get('sink', .16) * w].reshape(-1), 4).tolist(); lit = float(np.median([a['light'][j] for a, j in (L[q] for q in t.query_ball_point(P[i], .5 * w))])); set_.append((P[i], w))
        r = np.linalg.norm(P - P[i], axis=1); go(L, np.flatnonzero((r < .36 * w + .3 * W) & (W < .8 * w))); e['at'].append(c); e['light'].append(round(lit, 3)); [e[n].append(e[n][-1]) for n in ('clump', 'role') if n in e]
    for p, r, kind in d.get('fields', []):
        L, M, W, near = corals(); had = had or int(near.sum()); to = [e for e in s['reef'] if 'light' in e and any(w in e['file'] for w in FIELD[kind])]; o = [i for i in np.flatnonzero(np.linalg.norm(M[:, :, 3] - p, axis=1) < r) if twig(L[i][0]) and not any(L[i][0] is e for e in to)]
        for n, i in enumerate(o): e, j = L[i]; a = to[n % len(to)]; m = M[i].copy(); m[:, :3] *= wide[e['file']] / wide[a['file']]; a['at'].append(np.round(m.reshape(-1), 4).tolist()); a['light'].append(e['light'][j]); [a[q].append(e[q][j] if q in e else a[q][-1]) for q in ('clump', 'role') if q in a]
        go(L, o)
    if 'cushions' in d:
        some = d.get('sizes', [1]); vary = lambda i: some[(int(i) * 7 + int(i) // 5) % len(some)]; n, wide_, slim = d['cushions']; L, M, W, near = corals(); had = had or int(near.sum()); P = M[:, :, 3]; o = np.flatnonzero(near & (W < d.get('lead', 1.6)) & np.array([twig(e) for e, i in L])); X = P[o]
        kind = lambda e: next(k for k in ('staghorn', 'thicket', 'fingers', 'bush') if k in e['file']); mid = [X[np.argmin(np.linalg.norm(X - X.mean(0), axis=1))]]
        while len(mid) < n: mid.append(X[np.argmax(np.min([np.linalg.norm(X - c, axis=1) for c in mid], axis=0))])
        for _ in range(12): z = np.argmin([np.linalg.norm(X - c, axis=1) for c in mid], axis=0); mid = [X[z == c].mean(0) if (z == c).any() else mid[c] for c in range(n)]
        gone = []; new = []; extra = []; rng = np.random.default_rng(7); rock = bare(s, sand, at, d['r'], d.get('steep', .3), rng)
        if len(rock[0]): see = norm(eye - rock[0]); see = (np.einsum('ij,ij->i', see, rock[1]) > .05) & free(rock[0][:, :2]); rock = rock[0][see], rock[1][see]
        for c in range(n):
            q = o[z == c]
            if len(q) < 4: continue
            vote = {}
            for i in q: k = (hue(L[i][0]), kind(L[i][0])); vote[k] = vote.get(k, 0) + W[i]
            k = tuple(d['kinds'][c % len(d['kinds'])]) if 'kinds' in d else max(vote, key=vote.get); of = [e for e in s['reef'] if 'light' in e and twig(e) and (hue(e), kind(e)) == k and wide[e['file']] > .5]; r = np.linalg.norm(P[q] - mid[c], axis=1); R = max(np.quantile(r, .9), .1); got = []; more_ = []
            for i, x in sorted(zip(q, r), key=lambda v: v[1]):
                w = (wide_ + (slim - wide_) * min(x / R, 1)) * vary(i)
                if all(np.linalg.norm(P[i] - P[j]) > d.get('gap', .27) * (w + y) for j, y in got): got.append((i, w))
            if d.get('fill', 1) and len(rock[0]):
                lead = [i for i in np.flatnonzero(np.linalg.norm(P - mid[c], axis=1) < R + 1.5) if not twig(L[i][0])]; near_ = np.flatnonzero(np.argmin([np.linalg.norm(rock[0] - m, axis=1) for m in mid], axis=0) == c)
                for f in near_:
                    p = rock[0][f]; x = np.linalg.norm(p - mid[c]); w = (wide_ + (slim - wide_) * min(x / R, 1)) * vary(f)
                    if x > d.get('reach', 1.25) * R or any(np.linalg.norm(p - q_) < d.get('near', .37) * (w + y) for q_, y in [(P[j], y) for j, y in got] + more_) or any(np.linalg.norm(p - P[i]) < (.25 if 'tube' in L[i][0]['file'] or 'pillar' in L[i][0]['file'] else d.get('under', .45) if 'tiers' in L[i][0]['file'] else .45) * W[i] + .15 * w for i in lead): continue
                    more_.append((p, w)); up = norm(.5 * rock[1][f] + [0, 0, .7]); b = rng.uniform(0, 6.283); x_ = norm(np.cross(np.cross(up, [np.cos(b), np.sin(b), 0]), up)); extra.append((k, w, np.c_[x_, np.cross(up, x_), up, p - .06 * w * up], of))
            for i, w in got: j = min(range(len(of)), key=lambda j: abs(wide[of[j]['file']] - w) + .15 * ((i * 7 + j * 3) % 5) / 5); m = M[i].copy(); m[:, :3] *= w / wide[of[j]['file']] / np.linalg.norm(m[:, 0]); new.append((of[j], m, L[i]))
            gone += list(q); print('  cushion of %s %s: %d of %d corals stay, %d on bare rock, %.2f to %.2f m wide' % (*k, len(got), len(q), len(more_), max(w for i, w in got), min(w for i, w in got)))
        new = [(e, m, L_[0]['light'][L_[1]], {q: L_[0][q][L_[1]] for q in ('clump', 'role') if q in L_[0]}) for e, m, L_ in new]; go(L, gone)
        lit0 = float(np.median([n[2] for n in new])) if new else .8
        for k, w, m, of in extra: e = of[int(np.argmin([abs(wide[a['file']] - w) + .1 * rng.random() for a in of]))]; m = m.copy(); m[:, :3] *= w / wide[e['file']]; new.append((e, m, lit0, {}))
        for e, m, lit, more in new: e['at'].append(np.round(m.reshape(-1), 4).tolist()); e['light'].append(lit); [e[q].append(more[q] if q in more else e[q][-1]) for q in ('clump', 'role') if q in e]
    L, M, W, near = corals(); had = had or int(near.sum()); t = cKDTree(M[:, :, 3]); small = np.flatnonzero(near & (W < .8) & np.array([twig(e) for e, i in L])); odd = [np.mean([hue(L[j][0]) != hue(L[i][0]) for j in t.query(M[i, :, 3], 7)[1][1:]]) + .3 * (.8 - W[i]) for i in small]
    go(L, small[np.argsort(-np.array(odd), kind='stable')[:int(d.get('thin', 0) * len(small))]] if len(small) else []); n = int(corals()[3].sum()); print('gather %s: %d corals, %d before' % (d['name'], n, had))


def put(s, sand, d):
    """One large coral of the kit on the sand by hand of the plan: {"file", "start": where its levels begin, if the place has none of it yet, "at": [x, y], "scale", "turn": degrees, "sink": m, "light", "foot": [[field, how many, width m], ...] small corals round its foot,
    "side": degrees of the middle of that arc, "arc": its length}. It stands square to the ground under it; what it covers goes. On rock: "m", the 12 numbers of its row, "sink", m; "skirt": [how many, width m] small ones of "field" close under its rim on the side of "eye", "skirt_light" their light."""
    path = 'assets/world/lagoon_keyframe/style_nemo/%s.glb' % d['file']; e = next((e for e in s['reef'] if e['file'] == path), None)
    if e is None: e = {'file': path, 'start': d['start'], 'solid': True, 'to': 0, 'at': [], 'light': []}; s['reef'].append(e)
    if 'm' in d:      # stood by its maker's own numbers, on rock: what its body runs through goes, what stands under it stays
        m = np.array(d['m'], float).reshape(3, 4); m[:, 3] -= norm(m[:, 2]) * d.get('sink', 0); V = read_glb(os.path.join(GODOT, path))[0].astype(float) @ m[:, :3].T + m[:, 3]; body = cKDTree(V); n = 0
        def through(p, up, w, h): r = V - p; k = r @ up; return ((np.linalg.norm(r - k[:, None] * up, axis=1) < .4 * w) & (k > -.05) & (k < h)).mean()
        ball, c0 = any(w in d['file'] for w in ('dome', 'brain', 'boulder')), V.mean(0); within = lambda p, up, h: ball and any(np.linalg.norm(q - c0) < np.linalg.norm(V[body.query(q)[1]] - c0) for q in (p, p + .35 * h * up, p + .7 * h * up))      # one that stands in a round one, or grows up into it: its tips would stick out of the face
        twigs = [o for o in s['reef'] if 'light' in o and any(w in o['file'] for w in ('fingers', 'bush', 'thicket', 'staghorn'))]
        for o in s['reef']:
            if 'light' not in o: continue
            W, H = size(o['file']); keep = []
            for i, q in enumerate(o['at']): q = np.array(q).reshape(3, 4); k = np.linalg.norm(q[:, 0]); keep += [i] if np.linalg.norm(q[:, 3] - m[:, 3]) > 2 or not (o in twigs and within(q[:, 3], norm(q[:, 2]), H * k)) and through(q[:, 3], norm(q[:, 2]), W * k, H * k) < d.get('clear', .008) else []
            if len(keep) < len(o['at']) and o not in twigs: print('put: %s takes the place of %d %s' % (d['file'], len(o['at']) - len(keep), o['file'].split('/')[-1]))      # a large form that goes is said: the child of a boulder took the teal shelf away unseen (26 Dec); "clear" .3 keeps it
            n += len(o['at']) - len(keep); [o.__setitem__(k, [o[k][i] for i in keep]) for k in ('at', 'light', 'clump', 'role') if k in o]
        e['at'].append(np.round(m.reshape(-1), 4).tolist()); e['light'].append(d.get('light', 1.0)); got = []; rng = np.random.default_rng(d.get('seed', 1))
        if 'skirt' in d:      # small ones close under its rim on the side that is seen: no black gap, and it looks grown there
            c, w = d['skirt']; X, N = bare(s, sand, m[:2, 3], np.linalg.norm(V[:, :2] - m[:2, 3], axis=1).max() + .5 * w, -.2, rng); see = np.einsum('ij,ij->i', norm(np.array(d['eye'], float) - X), N); far = body.query(X)[0]; of = [o for o in twigs if any(v in o['file'] for v in FIELD[d['field']])]
            for i in sorted(np.flatnonzero((see > .15) & (far < .6 * w) & (X[:, 2] < m[2, 3] + .3)), key=lambda i: far[i]):
                g = w * rng.uniform(.75, 1.25); up = norm(.7 * N[i] + [0, 0, .5]); o = min(of, key=lambda o: abs(size(o['file'])[0] - g) + .15 * rng.random()); k = g / size(o['file'])[0]
                if len(got) >= c or within(X[i], up, k * size(o['file'])[1]) or any(np.linalg.norm(X[i] - q) < .42 * (g + y) for q, y in got) or through(X[i], up, g, k * size(o['file'])[1]) > .02: continue
                for q in twigs:      # the smaller ones that stood there
                    keep = [a for a, v in enumerate(q['at']) if np.linalg.norm(np.array(v)[[3, 7, 11]] - X[i]) > .4 * g or size(q['file'])[0] * np.linalg.norm(np.array(v)[[0, 4, 8]]) > g]; [q.__setitem__(v, [q[v][a] for a in keep]) for v in ('at', 'light', 'clump', 'role') if v in q]
                got.append((X[i], g)); b = rng.uniform(0, 6.283); x = norm(np.cross(np.cross(up, [np.cos(b), np.sin(b), 0]), up)); o['at'].append(np.round(np.c_[x * k, np.cross(up, x) * k, up * k, X[i] - .06 * g * up].reshape(-1), 4).tolist()); o['light'].append(d.get('skirt_light', 1.0)); [o[v].append(o[v][-1]) for v in ('clump', 'role') if v in o]
        print('put: %s on rock, %d in its place went, %d close under it' % (d['file'], n, len(got))); return
    V = read_glb(os.path.join(GODOT, path))[0].astype(float); half = np.abs(V[:, :2]).max(0) * d['scale']; at = np.array(d['at'], float); a = np.radians(d.get('turn', 0)); q = .5 * half.max(); h = lambda x, y: float(sand([[x, y]])[0])
    up = norm(np.array([h(at[0] - q, at[1]) - h(at[0] + q, at[1]), h(at[0], at[1] - q) - h(at[0], at[1] + q), 2 * q])); x = norm(np.cross(np.cross(up, [np.cos(a), np.sin(a), 0]), up)); y = np.cross(up, x); P = np.r_[at, h(*at)] - up * d.get('sink', .1); inside = lambda p: ((((p - P) @ x) / half[0]) ** 2 + (((p - P) @ y) / half[1]) ** 2)
    n = 0
    for o in s['reef']:
        keep = [i for i, m in enumerate(o['at']) if inside(np.array(m)[[3, 7, 11]]) > .7 or not -.5 < m[11] - P[2] < .7 * V[:, 2].max() * d['scale']]; n += len(o['at']) - len(keep); [o.__setitem__(k, [o[k][i] for i in keep]) for k in ('at', 'light', 'clump', 'role') if k in o]
    e['at'].append(np.round(np.c_[x * d['scale'], y * d['scale'], up * d['scale'], P].reshape(-1), 4).tolist()); e['light'].append(d.get('light', 1.0)); ring = [(k, w) for k, m, w in d.get('foot', []) for _ in range(m)]; rng = np.random.default_rng(d.get('seed', 1)); rng.shuffle(ring)
    for i, (k, w) in enumerate(ring):
        w = float(w) * rng.uniform(.75, 1.2); b = np.radians(d.get('side', 0) + d.get('arc', 200) * ((i + .5) / len(ring) - .5) + rng.uniform(-8, 8)); r = 1 / np.hypot(np.cos(b) / (half[0] + .3 * w), np.sin(b) / (half[1] + .3 * w)); c = P + r * (np.cos(b) * x + np.sin(b) * y); of = [o for o in s['reef'] if 'light' in o and any(v in o['file'] for v in FIELD[k])]
        o = min(of, key=lambda o: abs(size(o['file'])[0] - w) + .1 * rng.random()); g = w / size(o['file'])[0]; b2 = rng.uniform(0, 6.283); o['at'].append(np.round([np.cos(b2) * g, -np.sin(b2) * g, 0, c[0], np.sin(b2) * g, np.cos(b2) * g, 0, c[1], 0, 0, g, h(c[0], c[1]) - .04], 4).tolist()); o['light'].append(d.get('light', 1.0)); [o[v].append(o[v][-1]) for v in ('clump', 'role') if v in o]
    print('put: %s at %s, %.1f x %.1f m, %d in its place went, %d at its foot' % (d['file'], d['at'], 2 * half[0], 2 * half[1], n, len(ring)))


def rounds(s, d, share=.18):
    """The small corals that grow up into a round one ("put", dome or brain): by their real bodies, once all stand. More than this share of one inside, and its tips stick out of the round one's face."""
    if 'm' not in d or not any(w in d['file'] for w in ('dome', 'brain', 'boulder')): return
    m = np.array(d['m'], float).reshape(3, 4); m[:, 3] -= norm(m[:, 2]) * d.get('sink', 0); V = read_glb(os.path.join(GODOT, 'assets/world/lagoon_keyframe/style_nemo/%s.glb' % d['file']))[0].astype(float) @ m[:, :3].T + m[:, 3]; c = V.mean(0); r = np.linalg.norm(V - c, axis=1); t = cKDTree(V); n = 0
    for o in s['reef']:
        if 'light' not in o or not any(w in o['file'] for w in ('fingers', 'bush', 'thicket', 'staghorn')): continue
        X = None; keep = []
        for i, q in enumerate(o['at']):
            q = np.array(q).reshape(3, 4)
            if np.linalg.norm(q[:, 3] - c) < r.max() + .5: X = read_glb(os.path.join(GODOT, o['file']))[0].astype(float)[::7] if X is None else X; Y = X @ q[:, :3].T + q[:, 3]; keep += [i] if (np.linalg.norm(Y - c, axis=1) < r[t.query(Y)[1]]).mean() < share else []
            else: keep.append(i)
        n += len(o['at']) - len(keep); [o.__setitem__(k, [o[k][i] for i in keep]) for k in ('at', 'light', 'clump', 'role') if k in o]
    print('rounds: %d grew into %s' % (n, d['file']))


def cover(s, sand, d):
    """Bare rock that an eye sees gets small corals of the field that grows beside it ("bare brown slab like a mat", both critics, rounds 61 and 62). "eye", "to": a view of 1280 x 720 points, 100 degrees wide; "box": [x0, y0, x1, y1] in it; "at", "r": the ground it may lie on;
    "wide": [m, ...] taken in turn, the widest first; "least": how many of the points (100 a square metre) one must hide to be worth its cost; "most": how many; "light"; "low": how near the sand rock still counts, m (.15). A seat inside a large coral's body is none."""
    eye, to = np.array(d['eye'], float), np.array(d['to'], float); f = norm(to - eye); r = norm(np.cross(f, [0, 0, 1])); u = np.cross(r, f); rng = np.random.default_rng(d.get('seed', 3)); b = d['box']
    def px(P): q = P - eye; z = np.maximum(q @ f, .05); return 640 + 533 * (q @ r) / z, 360 - 533 * (q @ u) / z, q @ f
    X, N = bare(s, sand, np.array(d['at'], float), d['r'], -.4, rng, d.get('low', .15)); x, y, z = px(X); H = np.full((92, 162), 1e9); cell = lambda x, y: ((y / 8 + 1).astype(int).clip(0, 91), (x / 8 + 1).astype(int).clip(0, 161)); k = z > .3; np.minimum.at(H, tuple(c[k] for c in cell(x, y)), z[k])
    k &= (x > b[0]) & (x < b[2]) & (y > b[1]) & (y < b[3]) & (np.einsum('ij,ij->i', norm(eye - X), N) > .08) & (z < H[cell(x, y)] + .12); X, N = X[k], N[k]; ray = norm(X - eye); far = np.linalg.norm(X - eye, axis=1); open_ = np.ones(len(X), bool); big = []
    def hides(c, up, w, h): q = c - eye; l = ray @ q; p = q - l[:, None] * ray; a = p @ up; return ((np.linalg.norm(p - a[:, None] * up, axis=1) / (.43 * w)) ** 2 + (a / min(.55 * h, .43 * w)) ** 2 < 1) & (l < far + .3 * w) & (l > .2)
    for e in s['reef']:
        if 'light' not in e: continue
        W, h = size(e['file'])
        for m in e['at']:
            m = np.array(m).reshape(3, 4); g = np.linalg.norm(m[:, 0])
            if np.linalg.norm(m[:, 3] - X.mean(0)) > 6: continue
            open_ &= ~hides(m[:, 3] + m[:, 2] * .45 * h, norm(m[:, 2]), W * g, h * g)
            if not any(v in e['file'] for v in ('bush', 'fingers', 'thicket', 'staghorn')): big.append((m[:, 3] + m[:, 2] * .3 * h, W * g, .47 if any(v in e['file'] for v in ('dome', 'brain', 'boulder')) else .3))
    lawn = np.min([np.linalg.norm(X + .15 * N - q[:3], axis=1) - q[3] for q in d['leave']], axis=0) if d.get('leave') else np.full(len(X), 9.); k = lawn > 0; X, N, ray, far, open_, lawn = X[k], N[k], ray[k], far[k], open_[k], lawn[k]      # an animal's place: no body may reach into it
    n0 = int(open_.sum()); got = []; of = [(e, size(e['file'])) for e in s['reef'] if 'light' in e and any(v in e['file'] for v in FIELD[d['field']])]; free = ~np.any([(np.linalg.norm(X - c, axis=1) < .4 * w) | (np.linalg.norm(X + .15 * norm(.5 * N + [0, 0, .7]) - c, axis=1) < y * w) for c, w, y in big], axis=0) if big else np.ones(len(X), bool)
    while len(got) < d.get('most', 20):
        w = d['wide'][len(got) % len(d['wide'])]; o = np.flatnonzero(open_ & free & (lawn > .45 * w)); best = (0, 0)
        for i in (rng.choice(o, min(len(o), 120), replace=False) if len(o) else []): up = norm(.5 * N[i] + [0, 0, .7]); best = max(best, (int((hides(X[i] + up * .2 * w, up, w, .5 * w) & open_).sum()), int(i)))
        if best[0] < d.get('least', 6): break
        i = best[1]; up = norm(.5 * N[i] + [0, 0, .7]); e, (W, h) = min(of, key=lambda v: abs(v[1][0] - w) + .4 * rng.random()); k = w / W; a = rng.uniform(0, 6.283); q = norm(np.cross(np.cross(up, [np.cos(a), np.sin(a), 0]), up)); open_ &= ~hides(X[i] + up * .2 * w, up, w, .5 * w); got.append(i)
        e['at'].append(np.round(np.c_[q * k, np.cross(up, q) * k, up * k, X[i] - .08 * w * up].reshape(-1), 4).tolist()); e['light'].append(d.get('light', .9)); [e[v].append(e[v][-1]) for v in ('clump', 'role') if v in e]
    print('cover %s: %d corals over bare rock, %d of %d points still bare' % (d['name'], len(got), open_.sum(), n0))


def drift(s, sand, d):
    """A low bed of small corals on the sand at a reef's foot, so that single pieces there join up ("ornaments set out one by one like a shop display", critics, 25 Dec): an ellipse "long" x "wide" m, "turn" degrees, "size": [middle, rim] m, touching in the middle, thinning out at the rim, in patches of one kind
    along its length ("fields": [[field, share], ...]); nothing where a stone or another coral stands already"""
    rng = np.random.default_rng(d.get('seed', 1)); a = np.radians(d.get('turn', 0)); R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]); u = rng.uniform(-1, 1, (900, 2)); u = u[np.hypot(*u.T) < 1]; u = u[np.argsort(np.hypot(*u.T))]; u = u[rng.random(len(u)) > 1.9 * (np.hypot(*u.T) - .5)]
    C = u * [d['long'] / 2, d['wide'] / 2] @ R.T + d['at']; Z = sand(C); L = [(np.array(m)[[3, 7, 11]], size(e['file'])[0] * np.linalg.norm(np.array(m)[[0, 4, 8]])) for e in s['reef'] if 'light' in e for m in e['at'] if np.hypot(m[3] - d['at'][0], m[7] - d['at'][1]) < d['long']] + [(np.array(m)[[3, 7, 11]], .62 * np.linalg.norm(np.array(m)[[0, 4, 8]])) for q in s['soft'] if q['kind'] == 'anemone_magnifica' for m in q['at'] if np.hypot(m[3] - d['at'][0], m[7] - d['at'][1]) < d['long']]; T = []
    for q in s['stones']: m = np.array(q['at']).reshape(3, 4); V = read_glb(os.path.join(PIECES, q['piece'] + '.glb'))[0].astype(float) @ m[:, :3].T + m[:, 3]; T.append(V[np.linalg.norm(V[:, :2] - d['at'], axis=1) < d['long']])
    T = np.concatenate(T); t = cKDTree(T[:, :2]) if len(T) else None; got = []; cut = np.cumsum([x for _, x in d['fields']]) / sum(x for _, x in d['fields'])
    for c, z, v in zip(C, Z, u):
        w = d['size'][0] + (d['size'][1] - d['size'][0]) * np.hypot(*v)
        if (t and any(T[i, 2] > z + .25 for i in t.query_ball_point(c, .2))) or any(np.hypot(*(p[:2] - c)) < .3 * (w + y) for p, y in L) or any(np.hypot(*(p - c)) < .34 * (w + y) for p, y, _ in got): continue
        got.append((c, w, d['fields'][int(np.searchsorted(cut, min((v[0] + rng.uniform(-.12, .12) + 1) / 2, .999)))][0]))
    for c, w, k in got:
        of = [o for o in s['reef'] if 'light' in o and any(x in o['file'] for x in FIELD[k])]; o = min(of, key=lambda o: abs(size(o['file'])[0] - w) + .15 * rng.random()); g = w / size(o['file'])[0]; b = rng.uniform(0, 6.283); q = .3 * w; n = norm(np.array([sand([[c[0] - q, c[1]]])[0] - sand([[c[0] + q, c[1]]])[0], sand([[c[0], c[1] - q]])[0] - sand([[c[0], c[1] + q]])[0], 2 * q]))
        x = norm(np.cross(np.cross(n, [np.cos(b), np.sin(b), 0]), n)); o['at'].append(np.round(np.c_[x * g, np.cross(n, x) * g, n * g, [c[0], c[1], float(sand([c])[0]) - .05 * w]].reshape(-1), 4).tolist()); o['light'].append(d.get('light', 1.0)); [o[v].append(o[v][-1]) for v in ('clump', 'role') if v in o]
    print('drift %s: %d corals' % (d['name'], len(got)))


def free(s, d):
    """Rock and water an animal needs: every coral whose body comes within r of one of "at": [[x, y, z, r], ...] goes ("name": whose place it is). Bodies: a disc of .42 of the width, from the foot up to its height."""
    n = 0; Q = np.array(d['at'], float)
    for e in s['reef']:
        if 'light' not in e: continue
        w, h = size(e['file']); keep = []
        for i, m in enumerate(e['at']):
            m = np.array(m).reshape(3, 4); k = np.linalg.norm(m[:, 0]); c = m[:, 3] + np.linspace(0, h, 5)[:, None] * m[:, 2]
            if (np.linalg.norm(c[:, None] - Q[None, :, :3], axis=2).min(0) - .42 * w * k < Q[:, 3]).any(): n += 1
            else: keep.append(i)
        [e.__setitem__(v, [e[v][i] for i in keep]) for v in ('at', 'light', 'clump', 'role') if v in e]
    print('free %s: %d corals went' % (d['name'], n))


def apart(s, d):
    """No copies side by side ("too copy pasted", Gary, 24 and 26 Dec): the small corals within "r" of "at" keep their place, their colour and about their width, but stand in little groups that each have a leader, and no shape has its twin near.
    "groups": [[colour words, corals in a group, [form, ...]], ...], a form = a list of file words of one way to grow (bush, antler, pad); groups side by side lead with different ones, "lead" (.65) of a group wear its own form, the rest the form of a neighbour. "far": m a twin must be away (1.5).
    "sizes": what the leader, the next ones and the small ones are times what they were ([1.35, 1, .7]; a leader close to a large form does not grow over it); "rest": this share goes, small ones midway between two groups first, so that calm rock shows there (0); "lean": degrees more or less (10); "stand": [[file words], share] forms with open arms grow up toward the light, not square to a steep face, where they hung over the sand ([["staghorn"], .6]); "keep": [[x, y, z, r], ...] nothing changes there; "others": [[file words], ...] large forms that only trade shapes among themselves (place, size and turn stay)."""
    rng = np.random.default_rng(d.get('seed', 1)); wide = {}; at = np.array(d['at'], float); far = d.get('far', 1.5); twig = ('thicket', 'fingers', 'bush', 'staghorn'); R = []; n0 = 0
    for e in s['reef']:
        if 'light' in e: wide[e['file']] = size(e['file'])
    near = lambda p: np.linalg.norm(p[:2] - at) < d['r'] and all(np.linalg.norm(p - np.array(q[:3])) > q[3] for q in d.get('keep', []))
    for e in s['reef']:
        if 'light' not in e: continue
        for i, m in enumerate(e['at']): m = np.array(m).reshape(3, 4); k = np.linalg.norm(m[:, 0]); R.append({'e': e, 'i': i, 'm': m, 'p': m[:, 3], 'w': k * wide[e['file']][0], 'f': e['file'], 'in': near(m[:, 3]), 'new': None})
    P = np.array([q['p'] for q in R]); tree = cKDTree(P); files = {id(e): e for e in s['reef'] if 'light' in e}; pool = lambda words: [e for e in files.values() if any(w in e['file'] for w in words)]; now = lambda i: (R[i]['new'] or R[i]['e'])['file']; out_ = set(); n0 = sum(q['in'] for q in R)
    def twin(i, f): return sum((1 - np.linalg.norm(P[i] - P[j]) / far) + .6 for j in tree.query_ball_point(P[i], far) if j != i and j not in out_ and now(j) == f)
    todo = []
    for words, each, forms in d['groups']:
        o = [i for i, q in enumerate(R) if q['in'] and q['w'] < d.get('wide', 1.1) and any(w in q['f'] for w in words) and any(w in q['f'] for w in twig)]
        if not o: continue
        X = P[o]; n = max(1, round(len(o) / each)); mid = [X[np.argmin(np.linalg.norm(X - X.mean(0), axis=1))]]
        while len(mid) < n: mid.append(X[np.argmax(np.min([np.linalg.norm(X - c, axis=1) for c in mid], axis=0))])
        mid = np.array(mid)
        for _ in range(15): z = np.argmin(np.linalg.norm(X[:, None] - mid[None], axis=2), axis=1); mid = np.array([X[z == c].mean(0) if (z == c).any() else mid[c] for c in range(n)])
        D = np.linalg.norm(X[:, None] - mid[None], axis=2); q = np.sort(D, axis=1); edge = q[:, 0] / np.maximum(q[:, 1], .01) if n > 1 else np.zeros(len(o)); w = np.array([R[i]['w'] for i in o])
        gone = np.argsort(-(edge - .9 * w), kind='stable')[:int(d.get('rest', 0) * len(o))]; out_ |= {o[g] for g in gone}; led = {}
        for c in sorted(range(n), key=lambda c: -np.sum(z == c)):      # each group leads with the form its neighbours lead with least
            near_ = sorted(led, key=lambda b: np.linalg.norm(mid[b] - mid[c]))[:4]; led[c] = min(range(len(forms)), key=lambda k: (sum(led[b] == k for b in near_ if np.linalg.norm(mid[b] - mid[c]) < 1.6), sum(v == k for v in led.values()), k))
        for c in range(n):
            g = [i for i, y in zip(o, z) if y == c and i not in out_]; g.sort(key=lambda i: np.linalg.norm(P[i] - mid[c]) - .8 * R[i]['w'])
            for r, i in enumerate(g): k = led[c] if r == 0 or rng.random() < d.get('lead', .65) else (led[c] + 1 + int(rng.integers(max(1, len(forms) - 1)))) % len(forms); todo.append((i, forms[k], 0 if r == 0 else 1 if r < .55 * len(g) else 2, sum(forms, [])))
        print('  %s: %d corals in %d groups, %d gone for rest, leading: %s' % (words[0], len(o), n, len(gone), ' '.join(forms[led[c]][0] for c in range(n))))
    for words in d.get('others', []): todo += [(i, words, -1, words) for i, q in enumerate(R) if q['in'] and any(w in q['f'] for w in words)]
    for turn in range(8):
        for i, form, rank, any_ in ([todo[j] for j in rng.permutation(len(todo))]):
            of = pool(any_); w = R[i]['w']; best = min(of, key=lambda e: 3 * twin(i, e['file']) + 1.4 * (not any(v in e['file'] for v in form)) + .5 * abs(np.log(w / wide[e['file']][0])) + .2 * rng.random() - (.25 if (R[i]['new'] or R[i]['e']) is e else 0)); R[i]['new'] = best
    some = d.get('sizes', [1.35, 1, .7]); lean = np.radians(d.get('lean', 10)); stand = d.get('stand', [('staghorn',), .6]); add = []
    for i, form, rank, any_ in todo:
        q = R[i]; e = q['new']; m = q['m']; w = q['w'] * (1 if rank < 0 else some[rank] * rng.uniform(.88, 1.14)); w = min(w, d.get('widest', 1.05)) if rank >= 0 else w; w = min(w, q['w']) if rank == 0 and any(j not in out_ and R[j]['new'] is None and np.linalg.norm(P[j] - P[i]) < .42 * (w + R[j]['w']) for j in tree.query_ball_point(P[i], 1.6) if not any(v in R[j]['f'] for v in twig)) else w; k = w / wide[e['file']][0]; up = norm(m[:, 2]); a = rng.uniform(0, 6.283); up = norm(up + np.tan(lean * rng.random()) * norm(np.cross(up, [np.cos(a), np.sin(a), .3]))) if rank >= 0 else up; up = norm((1 - stand[1]) * up + [0, 0, stand[1]]) if rank >= 0 and any(v in e['file'] for v in stand[0]) else up; b = rng.uniform(0, 6.283); x = norm(np.cross(np.cross(up, [np.cos(b), np.sin(b), 0]), up)) if rank >= 0 else norm(m[:, 0]); r = q['e']; j = q['i']; out_.add(i)
        add.append((e, np.round(np.c_[x * k, np.cross(up, x) * k, up * k, m[:, 3]].reshape(-1), 4).tolist(), r['light'][j], {v: r[v][j] for v in ('clump', 'role') if v in r}))
    go = {}
    for i in out_: go.setdefault(id(R[i]['e']), set()).add(R[i]['i'])
    for e in s['reef']:
        if id(e) in go: keep = [i for i in range(len(e['at'])) if i not in go[id(e)]]; [e.__setitem__(v, [e[v][i] for i in keep]) for v in ('at', 'light', 'clump', 'role') if v in e]
    for e, m, lit, more in add: e['at'].append(m); e['light'].append(lit); [e[v].append(more[v] if v in more else (e[v][-1] if e[v] else 0)) for v in ('clump', 'role') if v in e]
    L = [(e['file'], np.array(m)[[3, 7, 11]]) for e in s['reef'] if 'light' in e for m in e['at']]; P = np.array([p for f, p in L]); N = np.array([f for f, p in L]); o = [i for i in range(len(P)) if near(P[i])]; t = np.mean([((np.linalg.norm(P - P[i], axis=1) < 1) & (N == N[i])).sum() > 1 for i in o])
    print('apart %s: %d corals, %d before; %.0f %% have a twin within 1 m' % (d['name'], len(o), n0, 100 * t))


def group(s, sand, d):
    """One group of corals by hand of the plan, as a reef has them: one large, some middle, some small, each another shape, and nothing round it ("grouping", "white space", Gary, 26 Dec). "at": [x, y] on the sand, or [x, y, z] = the rock nearest to it; "to": degrees of the side it opens to.
    "large", "middle", "small": [[file, width m, degrees round the middle (0 = "to"), how far out in m, light, lean, turn], ...], the last ones may be left out (light 1.0; lean = share of the rock's own way out, .5, 0 = upright; turn in degrees, else by chance, "seed"). "sink": share of the width (.07); "clear": small corals within so many m of the middle go first."""
    rng = np.random.default_rng(d.get('seed', 1)); at = np.array(d['at'], float); rock = bare(s, sand, at[:2], d.get('r', 2.2), -.3, rng) if len(at) == 3 else None; n = gone = 0; base = np.radians(d.get('to', 0))
    if rock: i = np.argmin(np.linalg.norm(rock[0] - at, axis=1)); c, N = rock[0][i], rock[1][i]
    else: c = np.r_[at, sand([at])[0]]
    if 'clear' in d:
        for e in s['reef']:
            if 'light' in e and any(v in e['file'] for v in ('thicket', 'fingers', 'bush', 'staghorn')): keep = [i for i, m in enumerate(e['at']) if np.linalg.norm(np.array(m)[[3, 7, 11]] - c) > d['clear']]; gone += len(e['at']) - len(keep); [e.__setitem__(v, [e[v][i] for i in keep]) for v in ('at', 'light', 'clump', 'role') if v in e]
    if rock: side = np.array([np.cos(base), np.sin(base), 0]); y = norm(side - (side @ N) * N) if abs(side @ N) < .95 else norm(np.array([0, 0, -1.]) + N[2] * N); x = np.cross(N, y)
    for f, w, *more in d.get('large', []) + d.get('middle', []) + d.get('small', []):
        a, out_, lit, lean, turn = (list(more) + [0, 0, 1.0, .5, None][len(more):])[:5]; a = np.radians(a); path = 'assets/world/lagoon_keyframe/style_nemo/%s.glb' % f; e = next(e for e in s['reef'] if e['file'] == path)
        if rock: q = c + out_ * (np.cos(a) * y + np.sin(a) * x); i = np.argmin(np.linalg.norm(rock[0] - q, axis=1)); p = rock[0][i]; up = norm(lean * rock[1][i] + [0, 0, max(1 - lean, .05)])
        else:
            q = at + out_ * np.array([np.cos(base + a), np.sin(base + a)]); h = lambda x, y: float(sand([[x, y]])[0]); g = .3 * w; p = np.r_[q, h(*q)]; up = norm(lean * norm(np.array([h(q[0] - g, q[1]) - h(q[0] + g, q[1]), h(q[0], q[1] - g) - h(q[0], q[1] + g), 2 * g])) + [0, 0, 1 - lean])
        k = w / size(path)[0]; b = rng.uniform(0, 6.283); b = b if turn is None else np.radians(turn); v = norm(np.cross(np.cross(up, [np.cos(b), np.sin(b), 0]), up)); e['at'].append(np.round(np.c_[v * k, np.cross(up, v) * k, up * k, p - d.get('sink', .07) * w * up].reshape(-1), 4).tolist()); e['light'].append(round(lit * d.get('light', 1), 3)); [e[z].append(e[z][-1] if e[z] else 0) for z in ('clump', 'role') if z in e]; n += 1
    print('group %s: %d corals at %s, %d small ones made room' % (d['name'], n, np.round(c, 1).tolist(), gone))


def drop(s, picks):
    for word, at, r in picks:
        n = 0
        for e in s['reef']:
            gone = [i for i, q in enumerate(e['at']) if 'light' in e and word in e['file'] and np.linalg.norm(np.array(q)[[3, 7, 11]] - at) < r]; n += len(gone)
            if gone: print('drop: %d %s at %s' % (len(gone), word, at)); [e.__setitem__(k, [v for i, v in enumerate(e[k]) if i not in gone]) for k in ('at', 'light', 'clump', 'role') if k in e]
        if not n: print('drop: NOTHING, no %s at %s' % (word, at))


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('place'); ap.add_argument('plan'); ap.add_argument('--out'); a = ap.parse_args(); s = json.load(open(os.path.join(a.place, 'scene.json'))); rec = json.load(open(os.path.join(a.place, 'profile.json'))); plan = json.load(open(a.plan))
    sand = Sand(a.place, rec['ground']); ways = [np.array(w)[:, :2] for w in rec['ways'].values()]; count = lambda: sum(len(e['at']) for e in s['reef'] if 'light' in e); n0 = count(); all_ = sum(len(e['at']) for e in s['reef']); by = {}
    for k in {f[0] for d in plan['reefs'] for f in d['fields']}: by[k] = [{'e': e, 'size': size(e['file'])} for e in s['reef'] if 'light' in e and any(w in e['file'] for w in FIELD[k])]; assert by[k], 'no such field in the place: ' + k
    had = {id(e): len(e['at']) for e in s['reef']}; import rooted; loose = rooted.check(s, sand)[0]; had_sand = len(loose)
    dense = [np.concatenate([p + (q - p) * np.linspace(0, 1, 40)[:, None] for p, q in zip(w, w[1:])]) for w in ways]
    for d in plan['reefs']: reef(s, by, sand, d, dense)
    added = {(id(e), i) for e in s['reef'] for i in range(had[id(e)], len(e['at']))}
    if plan.get('keep_n', True): out(s, count() - n0, added, ways, sand)
    for f, start, *more in plan.get('new', []):
        path = 'assets/world/lagoon_keyframe/style_nemo/%s.glb' % f
        if not any(e['file'] == path for e in s['reef']): size(path); s['reef'].append({'file': path, 'start': start, 'solid': 'soft' not in more, 'to': 0, 'at': [], 'light': [], **{'fine': x for x in more if x != 'soft'}})
    drop(s, plan.get('drop', []))
    home = [[*rec['family']['at'], .85]] if 'family' in rec else []
    lives = [json.load(open(os.path.join(GODOT, q['file'].replace('res://', '')))) for q in rec.get('dwell', []) if 'file' in q]; taken = home + [[*q['at'][:2], q['r'] + .6] for q in lives]      # where an animal of this place lives
    for d in plan.get('gather', []): gather(s, {**d, 'leave': d.get('leave', []) + home}, sand)
    for d in plan.get('apart', []): apart(s, d)
    for d in plan.get('ledge', []):      # rock first, then what grows on it
        if 'fit' in d: import root_on; root_on.fit(s, sand, d, np.concatenate([np.array(w, float)[:, :2] for w in json.load(open(os.path.join(a.place, 'profile.json')))['ways'].values()]), loose)
        a_ = np.radians(d['turn']); k = d.get('scale', 1.0); R = np.array([[np.cos(a_), -np.sin(a_), 0], [np.sin(a_), np.cos(a_), 0], [0, 0, 1.]]) * k; at = np.array(d['at'], float); s['stones'].append({'piece': d['piece'], 'at': np.round(np.c_[R, np.r_[at, sand(at)[0] - d.get('sink', 0)]].reshape(-1), 4).tolist()}); print('ledge: %s, %s x %.2f' % (d['name'], d['piece'], k))
        for w, *xyz in d.get('seats', []):
            m = min((m for e in s['reef'] if w in e['file'] for m in e['at']), key=lambda m: np.hypot(m[3] - xyz[0], m[7] - xyz[1])); m[3], m[7], m[11] = xyz
    for d in plan.get('soft', []):
        q, i = min(((q, i) for q in s['soft'] for i in range(len(q['at']))), key=lambda v: np.linalg.norm(np.array(v[0]['at'][v[1]])[[3, 7, 11]] - d['near'])); m = np.array(q['at'][i]).reshape(3, 4); k0 = np.linalg.norm(m[:, 0]); at = d.get('at', m[:2, 3].tolist())
        q['at'][i] = np.round(np.c_[m[:, :3] * d['k'] / k0, np.r_[at, sand(np.array(at, float))[0] - d['sink']]].reshape(-1), 5).tolist(); print('soft: %s, %.2f x its size (%.2f before)' % (d['name'], d['k'], k0))
    for d in plan.get('put', []): put(s, sand, d)
    for d in plan.get('drift', []): drift(s, sand, d)
    for d in plan.get('group', []):
        for x, y, r in taken: assert np.hypot(d['at'][0] - x, d['at'][1] - y) > r, '%s: an animal lives at %.1f, %.1f, within %.2f m (profile.json, family and dwell)' % (d['name'], x, y, r)
        group(s, sand, d)
    for d in plan.get('put', []): rounds(s, d)
    for d in plan.get('cover', []): cover(s, sand, d)
    for d in plan.get('put', []): rounds(s, d)
    for d in plan.get('free', []): free(s, d)
    if 'at_most' in plan and count() > plan['at_most']: out(s, count() - plan['at_most'], set(), ways, sand)
    for d in plan.get('swap', []):
        n = 0
        for a_, b_ in d['kinds']:
            f, o = (next(e for e in s['reef'] if '/kf_%s_v' % k in e['file'] and 'light' in e) for k in (a_, b_)); k = size(f['file'])[1] / size(o['file'])[1]
            go = [i for i, q in enumerate(f['at']) if all(a < v < b for a, v, b in zip(d['box'][0], (q[3], q[7], q[11]), d['box'][1]))]; n += len(go)
            for i in go: o['at'].append([round(v * (1 if j % 4 == 3 else k), 4) for j, v in enumerate(f['at'][i])]); [o[v].append(f[v][i] if v in f else o[v][-1]) for v in ('light', 'clump', 'role') if v in o]
            for v in ('at', 'light', 'clump', 'role'):
                if v in f: f[v] = [q for i, q in enumerate(f[v]) if i not in go]
        print('swap: %d corals (%s)' % (n, d['what'][:60]))
    for d in plan.get('paint', []):
        n = 0
        for e in s['reef']:
            if 'light' not in e or not any(w in e['file'] for w in d['files']): continue
            for i, q in enumerate(e['at']):
                if all(a < v < b for a, v, b in zip(d['box'][0], (q[3], q[7], q[11]), d['box'][1])): e['light'][i] = d['light'] if 'light' in d else max(e['light'][i], d['least']) if 'least' in d else round(e['light'][i] * d['times'], 3); n += 1
        print('paint: %d corals %s (%s)' % (n, 'at %.2f' % d['light'] if 'light' in d else 'at least %.2f' % d['least'] if 'least' in d else 'x %.2f' % d['times'], d['what'][:60]))
    drop(s, plan.get('hidden', []))
    import root_on
    if 'root' in plan: root_on.root(s, sand, plan['root'].get('reach', .6), [[*d['at'], d['gather'], d['reach']] for d in plan.get('ledge', []) if 'gather' in d], plan['root'].get('drop', False))
    if plan.get('root', {}).get('clear'): root_on.clear(s, sand, plan['root']['clear'])
    bad = rooted.check(s, sand)[0]; assert len(bad) <= had_sand, '%d corals would stand on sand, %d before: seat them on rock, or add "root" (rooted.py --list names them)' % (len(bad), had_sand)
    if plan.get('tidy'): s['reef'] = [e for e in s['reef'] if e['at']]
    if 'chips_to' in plan: [e.__setitem__('to', min(e['to'] or 1e4, plan['chips_to'])) for e in s['reef'] if 'light' not in e]
    for a_, b_ in plan.get('newer', []): size('assets/world/lagoon_keyframe/style_nemo/%s.glb' % b_); [e.__setitem__('file', e['file'].replace(a_, b_)) for e in s['reef']]
    print('coats: ' + '; '.join(garden_coats.lay(s['stones'], s['reef']))); print('%d stones, %d corals (%d before), %d with shells (%d before)' % (len(s['stones']), count(), n0, sum(len(e['at']) for e in s['reef']), all_))
    json.dump(s, open(a.out or os.path.join(a.place, 'scene.json'), 'w'), separators=(',', ':'))


if __name__ == '__main__': main()

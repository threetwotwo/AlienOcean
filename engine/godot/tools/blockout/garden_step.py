#!/usr/bin/env python3
"""garden_step.py 0.3.0 (garden picture thread, 25 Dec 2026): one more reef into a place that stands already, without building the whole place again.
Works on the place's own scene.json (stones and corals as 3 x 4 matrices) from a plan in words, so the plan is the source and nothing is moved by hand:
  reefs     stones already in the game, turned, scaled and sunk to a height over the sand, each with a coat of corals grown on its own surface: whole fields of one kind, largest on the crest, seats taken from the stone's faces
  keep_n    the place may not hold more living corals than before: as many go out as come in, first those standing inside a bigger one, then the smallest seen from the fewest places on the ways, never one wider than 1.2 m (a place's leaders)
            with "box" [[x, y], [x, y]] no new stone: the bare faces of the stone of that piece nearest to "at" get corals there, round those it wears
  gather    a mound's crowd of small equal corals becomes a few large smooth forms and broad touching cushions of one kind and colour (see gather)
  drop      [[file word, [x, y, z], r], ...] single corals that go (one that sticks out over nothing)
  paint     how light the corals of a few files stand in a box (x, y, and z if wanted): "light" = x of their own paint, "times" = x of what they have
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
FIELD = {'lilac': ('thicket_e0_lilac', 'thicket_e1_lilac', 'thicket_e2_lilac'), 'bluebell': ('_bluebell_',), 'orchid': ('_orchid_',), 'teal': ('bush_teal_o', 'bush_teal_w'), 'gold': ('staghorn_a0_gold', 'staghorn_a1_gold', 'staghorn_a2_gold', 'staghorn_a3_gold', 'staghorn_a4_gold'),
         'cream': ('thicket_e_cream', 'thicket_e1_cream', 'thicket_e2_cream'), 'rose': ('bush_rose_o', 'bush_rose_w'), 'mintdome': ('dome_b1_mint', 'dome_b2_mint', 'dome_b4_mint'), 'violetdome': ('dome_a1_violet', 'dome_a2_violet', 'dome_a3_violet'),
         'violetplate': ('plate_a1_violet', 'plate_a2_violet', 'plate_a3_violet'), 'mintplate': ('plate_b1_mint', 'plate_b2_mint', 'plate_b3_mint'), 'pinkplate': ('plate_a1_pink', 'plate_a2_pink'), 'violetfan': ('fan_tall_lavender', 'fan_tall1_lavender', 'fan_tall2_lavender'),
         'pinkfan': ('fan_tall_pink', 'fan_tall1_pink', 'fan_tall2_pink'), 'lilacpillar': ('pillar_a_lilac', 'pillar_b_lilac')}
HUES = ('lilac', 'bluebell', 'orchid', 'teal', 'gold', 'cream', 'rose', 'mint', 'violet', 'salmon', 'pink', 'lavender', 'ochre')
norm = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Sand:
    def __init__(self, box, g): self.h = np.frombuffer(base64.b64decode(open(os.path.join(box, g['file'])).read()), '<i2').reshape(g['ny'], g['nx']) / 100.0; self.o = (g['x0'], g['y0']); self.c = g['cell']
    def __call__(self, p):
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


def gather(s, d):
    """A mound's crowd of small equal corals becomes a few large smooth forms with calm fields of one colour round them ("too many small equal finger corals", both critics, round 56).
    big: [[file words, width m, colours of the crowd it stands in (or any)], ...] each takes the seat of the small coral with the most small ones round it that faces the eye, and those under it go. fields: [[[x, y, z], r, field], ...] the branching corals within r of a point
    take the field's kind, at the width they had. A large form stands nearly upright, a table level, and only where the reef is no steeper than "flat" (z of the way out of it). far_from: [[x, y, z, k], ...] an eye no large form may stand nearer to than k times its width. thin: this share of the small ones left (under .8 m) goes, first those whose nearest neighbours have another colour.
    cushions: [n, big, little] the small branching corals become n cushions, as films pack them (both critics, 25 Dec: "dotted, not massed"): each of the one kind and colour that has most of its ground, big m wide in the middle, little at its rim, "gap" of the two widths apart so that they touch"""
    wide = {e['file']: size(e['file'])[0] for e in s['reef'] if 'light' in e}; at, eye = np.array(d['at'], float), np.array(d['eye'], float); had = 0
    def corals():
        L = [(e, i) for e in s['reef'] if 'light' in e for i in range(len(e['at']))]; M = np.array([e['at'][i] for e, i in L]).reshape(-1, 3, 4); w = np.array([wide[e['file']] for e, i in L]) * np.linalg.norm(M[:, :, 0], axis=1); return L, M, w, np.linalg.norm(M[:, :2, 3] - at[:2], axis=1) < d['r']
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
        n, wide_, slim = d['cushions']; L, M, W, near = corals(); had = had or int(near.sum()); P = M[:, :, 3]; o = np.flatnonzero(near & (W < d.get('lead', 1.6)) & np.array([twig(e) for e, i in L])); X = P[o]
        kind = lambda e: next(k for k in ('staghorn', 'thicket', 'fingers', 'bush') if k in e['file']); mid = [X[np.argmin(np.linalg.norm(X - X.mean(0), axis=1))]]
        while len(mid) < n: mid.append(X[np.argmax(np.min([np.linalg.norm(X - c, axis=1) for c in mid], axis=0))])
        for _ in range(12): z = np.argmin([np.linalg.norm(X - c, axis=1) for c in mid], axis=0); mid = [X[z == c].mean(0) if (z == c).any() else mid[c] for c in range(n)]
        gone = []; new = []
        for c in range(n):
            q = o[z == c]
            if len(q) < 4: continue
            vote = {}
            for i in q: k = (hue(L[i][0]), kind(L[i][0])); vote[k] = vote.get(k, 0) + W[i]
            k = max(vote, key=vote.get); of = [e for e in s['reef'] if 'light' in e and twig(e) and (hue(e), kind(e)) == k and wide[e['file']] > .5]; r = np.linalg.norm(P[q] - mid[c], axis=1); R = max(np.quantile(r, .9), .1); got = []
            for i, x in sorted(zip(q, r), key=lambda v: v[1]):
                w = wide_ + (slim - wide_) * min(x / R, 1)
                if all(np.linalg.norm(P[i] - P[j]) > d.get('gap', .27) * (w + y) for j, y in got): got.append((i, w))
            for i, w in got: j = min(range(len(of)), key=lambda j: abs(wide[of[j]['file']] - w) + .15 * ((i * 7 + j * 3) % 5) / 5); m = M[i].copy(); m[:, :3] *= w / wide[of[j]['file']] / np.linalg.norm(m[:, 0]); new.append((of[j], m, L[i]))
            gone += list(q); print('  cushion of %s %s: %d of %d corals stay, %.2f to %.2f m wide' % (*k, len(got), len(q), max(w for i, w in got), min(w for i, w in got)))
        new = [(e, m, L_[0]['light'][L_[1]], {q: L_[0][q][L_[1]] for q in ('clump', 'role') if q in L_[0]}) for e, m, L_ in new]; go(L, gone)
        for e, m, lit, more in new: e['at'].append(np.round(m.reshape(-1), 4).tolist()); e['light'].append(lit); [e[q].append(more[q] if q in more else e[q][-1]) for q in ('clump', 'role') if q in e]
    L, M, W, near = corals(); had = had or int(near.sum()); t = cKDTree(M[:, :, 3]); small = np.flatnonzero(near & (W < .8) & np.array([twig(e) for e, i in L])); odd = [np.mean([hue(L[j][0]) != hue(L[i][0]) for j in t.query(M[i, :, 3], 7)[1][1:]]) + .3 * (.8 - W[i]) for i in small]
    go(L, small[np.argsort(-np.array(odd), kind='stable')[:int(d.get('thin', 0) * len(small))]] if len(small) else []); n = int(corals()[3].sum()); print('gather %s: %d corals, %d before' % (d['name'], n, had))


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('place'); ap.add_argument('plan'); ap.add_argument('--out'); a = ap.parse_args(); s = json.load(open(os.path.join(a.place, 'scene.json'))); rec = json.load(open(os.path.join(a.place, 'profile.json'))); plan = json.load(open(a.plan))
    sand = Sand(a.place, rec['ground']); ways = [np.array(w)[:, :2] for w in rec['ways'].values()]; count = lambda: sum(len(e['at']) for e in s['reef'] if 'light' in e); n0 = count(); all_ = sum(len(e['at']) for e in s['reef']); by = {}
    for k in {f[0] for d in plan['reefs'] for f in d['fields']}: by[k] = [{'e': e, 'size': size(e['file'])} for e in s['reef'] if 'light' in e and any(w in e['file'] for w in FIELD[k])]; assert by[k], 'no such field in the place: ' + k
    had = {id(e): len(e['at']) for e in s['reef']}
    dense = [np.concatenate([p + (q - p) * np.linspace(0, 1, 40)[:, None] for p, q in zip(w, w[1:])]) for w in ways]
    for d in plan['reefs']: reef(s, by, sand, d, dense)
    added = {(id(e), i) for e in s['reef'] for i in range(had[id(e)], len(e['at']))}
    if plan.get('keep_n', True): out(s, count() - n0, added, ways, sand)
    for word, at, r in plan.get('drop', []):
        for e in s['reef']:
            gone = [i for i, q in enumerate(e['at']) if 'light' in e and word in e['file'] and np.linalg.norm(np.array(q)[[3, 7, 11]] - at) < r]
            if gone: print('drop: %d %s at %s' % (len(gone), word, at)); [e.__setitem__(n, [v for i, v in enumerate(e[n]) if i not in gone]) for n in ('at', 'light', 'clump', 'role') if n in e]
    for d in plan.get('gather', []): gather(s, d)
    for d in plan.get('paint', []):
        n = 0
        for e in s['reef']:
            if 'light' not in e or not any(w in e['file'] for w in d['files']): continue
            for i, q in enumerate(e['at']):
                if all(a < v < b for a, v, b in zip(d['box'][0], (q[3], q[7], q[11]), d['box'][1])): e['light'][i] = d['light'] if 'light' in d else round(e['light'][i] * d['times'], 3); n += 1
        print('paint: %d corals %s (%s)' % (n, 'at %.2f' % d['light'] if 'light' in d else 'x %.2f' % d['times'], d['what'][:60]))
    print('coats: ' + '; '.join(garden_coats.lay(s['stones'], s['reef']))); print('%d stones, %d corals (%d before), %d with shells (%d before)' % (len(s['stones']), count(), n0, sum(len(e['at']) for e in s['reef']), all_))
    json.dump(s, open(a.out or os.path.join(a.place, 'scene.json'), 'w'), separators=(',', ':'))


if __name__ == '__main__': main()

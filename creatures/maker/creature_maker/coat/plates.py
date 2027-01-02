"""Bony plates: the shell of a boxfish or a cowfish, grown over the whole skin, roof and belly too.

A boxfish's skin lies over a case of bone plates, five to seven sided, that meet edge to edge. Its coat hangs on them (iNaturalist 698910927, 232793733, 610839832, 727705706): the seams show as a net, dark
runs from the seams inward until a whole plate is brown, and a spot sits in the middle of a plate. Marks drawn as outlines are placed by length and height (record prepattern.outlines), so on a box nothing
could lie on the flat roof or under the belly; these are read in space.

Record: a grown layer of paint.marks with the word `plates`:
  size   [[x, SL], ...]  how wide a plate is along the body          zone  {x: [from, to]}, where the case begins and ends, and h: [[x, low, high], ...]: only the skin between these two heights (a belly's plates have a colour of their own, and are the flank's own plates run on)          seed  one seed and one size = one lattice, shared by every layer that names it
  draw   'seam': the lines between plates, `wide` (SL), and `more` [[x, h, reach along, reach in height, how much], ...]: where the dark runs on from the seams into the plates (1 = to their middle), its edge as soft as `melt` (plate widths)
         'spot': a spot in the middle of plates, `r` [[x, low, high], ...] its radius (SL) at the lower and at the upper edge of the body; `apart` the same way: how far apart plates with a spot lie (unset: every plate)
         'middle': each plate from its seam (0) to its middle (1)
         Without `apart` a plate is in every layer the same plate: seams, middles and spots are read off one lattice, so a spot sits in the middle of its own plate.
  much   how strong the layer is, one number or [[x, low, high], ...] along the body (a cowfish's plates show on its flank and hardly on its face)
  vary   how much one spot's size, or one plate's strength, strays from the next (share)          soft  an edge's width (SL)          eye  no spot nearer to the eye's middle than this (eye radii)
         (`eye` may be two numbers: how near, and how far out from the middle plane, SL, the skin beside an eye begins: seen from the side the forehead between two eyes lies near them too)
  strung [[[x, y, z], ...], ...] with 'spot': no plates, but spots along lines laid on the skin (SL; a line off the middle plane has a twin on the other side), `gap` (SL) apart: the bow of blue spots between a cowfish's horns
  room   no spot nearer than this to skin that is not shell (plate widths; layers that must carry the same spots, a spot and its rim, need the same room)

The shell ends where the skin is soft or open: at the lips, round the eye, at the side fins' feet, the gill slit and the nostrils (`hard`, from the maker) and at both ends of `zone` (the tail's stalk).
Not coat/skin.head_places, which strews a head's scales in space too: that is one size for all, never settled, so its cells have three to nine sides and lie as they fell. Bone plates grow until they meet."""
import numpy as np
from scipy.spatial import cKDTree
from .skin import field, smooth

ROUNDS = 12          # NUM: rounds of settling (Lloyd): most plates six sided, some five or seven, none alike
GRAINS = 60          # NUM: points of skin a plate is settled on
STREW = 0.77         # NUM: strewn this close (plate widths) they are as many as plates of that width fill the skin
SPARE = 0.866        # a six sided plate's area over its width squared
SEED, VARY, SOFT, EYE = 1, 0.12, 0.002, 1.35      # DEFAULTS: of the words above
BAND = 0.03          # NUM: half the width of a band's edge (section heights)
ROOM, MELT = 0.5, 0.12      # DEFAULTS: of the words `room` and `melt`
EYE_BARE = 1.12, 1.4  # ESTIMATE from the same photos: from the ring of soft skin round the eye (eye radii) to where the seams are whole


OFF = 1.03, 1.12      # NUM: how far off the case's own outline (share of its height) a layer begins to end, and is gone: cut off at 1.06 it left a jagged step on a cowfish's forehead, round the feet of its horns


def _along(T, x, h=None):
    """a table's value at x (and between the body's lower and upper edge, h -1 .. 1)"""
    if np.isscalar(T): return np.full(np.shape(x), float(T))
    T = np.asarray(T, float); lo = np.interp(x, T[:, 0], T[:, 1])
    return lo if T.shape[1] < 3 or h is None else lo + (np.interp(x, T[:, 0], T[:, 2]) - lo) * (np.clip(h, -1, 1) + 1) / 2


STRAY = 0.16         # DEFAULT: how far a strung spot strays from its place on the line (share of the gap): grown, not set with a ruler


def strung(V, F, w):
    """the middles of spots along the record's lines, on the skin V, F"""
    rng = np.random.default_rng(int(w.get('seed', SEED))); gap = float(w['gap']); T = V[F]; mid = T.mean(1); out = []
    lines = [np.array(l, float) * [1, 1, g] for l in w['strung'] for g in ((1, -1) if min(p[2] for p in l) >= 0 < max(p[2] for p in l) else (1,))]
    for l in lines:
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))]; n = max(int(round(s[-1] / gap)), 1); q = np.linspace(0, s[-1], n + 1); q[1:-1] += rng.normal(size=n - 1).clip(-1.5, 1.5) * STRAY * gap
        Q = np.stack([np.interp(q, s, l[:, k]) for k in range(3)], 1) + rng.normal(size=(n + 1, 3)).clip(-1.5, 1.5) * STRAY * gap / 2
        k = np.unique(cKDTree(mid).query(Q, k=min(40, len(mid)))[1]); a, b = np.sqrt(rng.random((400, len(k), 1))), rng.random((400, len(k), 1)); S = (T[k, 0] * (1 - a) + T[k, 1] * a * (1 - b) + T[k, 2] * a * b).reshape(-1, 3); out.append(S[cKDTree(S).query(Q)[1]])
    return np.concatenate(out)


def height(form, P):
    c, a = form.sec(np.clip(P[:, 0], 0, form.XEND))[:2]; return (P[:, 1] - c) / np.maximum(a, 1e-6)


def within(w, x, h):
    """1 where the layer's band of heights lies (record zone.h), 0 off it, BAND wide at its edges"""
    H = (w.get('zone') or {}).get('h'); return 1.0 if H is None else smooth(-BAND, BAND, h - _along([q[:2] for q in H], x)) * (1 - smooth(-BAND, BAND, h - _along([[q[0], q[2]] for q in H], x)))


def lattice(V, F, form, w):
    """the middles of the plates (n, 3) on the skin V, F: as many as the case's area holds, settled until each lies in the middle of its own plate"""
    V, F = np.asarray(V, float), np.asarray(F, int); rng = np.random.default_rng(int(w.get('seed', SEED))); A, B, C = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]; x0, x1 = (w.get('zone') or {}).get('x', (0.0, form.XEND))
    area = np.linalg.norm(np.cross(B - A, C - A), axis=1) / 2; mid = (A + B + C) / 3; on = (mid[:, 0] > x0) & (mid[:, 0] < x1) & (np.abs(height(form, mid)) < 1.03); share = np.where(on, area / _along(w['size'], mid[:, 0]) ** 2, 0.0)      # (horns stand out of the case: no plates on them)
    n = max(int(round(share.sum() / SPARE)), 3); k = rng.choice(len(F), n * GRAINS, p=share / share.sum()); a, b = np.sqrt(rng.random(len(k))), rng.random(len(k)); S = A[k] * (1 - a)[:, None] + B[k] * (a * (1 - b))[:, None] + C[k] * (a * b)[:, None]
    near = cKDTree(S).query_ball_point(S, STREW * _along(w['size'], S[:, 0]), workers=-1); free = np.ones(len(S), bool); keep = []
    for q in range(len(S)):      # strewn one by one, none too near the next, until none finds room: from places tossed at random they settled in pairs
        if free[q]: keep.append(q); free[near[q]] = False
    Q = S[keep]; n = len(Q)
    for _ in range(ROUNDS):
        i = cKDTree(Q).query(S, workers=-1)[1]; m = np.bincount(i, minlength=n); Q = np.where(m[:, None] > 0, np.stack([np.bincount(i, S[:, d], n) for d in range(3)], 1) / np.maximum(m, 1)[:, None], Q)
    return S[cKDTree(S).query(Q)[1]]      # (onto the skin: the middle of a plate bent round a ridge lies under it)


def spotted(Q, form, w, eye=None, hard=None):
    """which plates carry a spot: all, or a scatter with none nearer to the next than `apart`, and none at the eye's rim"""
    rng = np.random.default_rng(int(w.get('seed', SEED)) + 7); h = height(form, Q); on = np.ones(len(Q), bool)
    if eye is not None:
        far, out = np.append(np.atleast_1d(w.get('eye', EYE)), 0.0)[:2]; on &= (np.hypot(Q[:, 0] - eye['x'], Q[:, 1] - eye['y']) > far * eye['d'] / 2) | (np.abs(Q[:, 2]) < out)
    if hard is not None: on &= hard > 0.9
    if w.get('apart') is None: return on
    d = _along(w['apart'], Q[:, 0], h); kept = []
    for i in rng.permutation(np.nonzero(on)[0]):
        if not kept or (np.linalg.norm(Q[kept] - Q[i], axis=1) > np.minimum(d[kept], d[i])).all(): kept.append(i)
    on = np.zeros(len(Q), bool); on[kept] = True; return on


def roomy(P, Q, w, hard):
    """1 for each plate whose spot lies whole on shell: half a spot at a slit, a lip or a nostril is a smudge, so the next plate along gets it"""
    soft = P[hard < 0.9]; return np.ones(len(Q)) if not len(soft) else (cKDTree(soft).query(Q)[0] > w.get('room', ROOM) * _along(w['size'], Q[:, 0])).astype(float)


def paired(C, toss, w, form, pair):
    """the spots round a pair of fins' roots, where the right flank wears the left one's coat (maps.both_alike): one that reached in there from the right alone was half wiped away (yellow boxfish, 2 Jan).
    So the left side's stand on both sides there, and the right side's own give way to them. C: the spots' middles, toss: how each strays in size -> both, for the spots that stand"""
    q, s, reach = pair.roots, pair.side, pair.reach; left = C[:, 2] * s >= 0; near = cKDTree(q).query(np.c_[C[:, :2], np.abs(C[:, 2]) * s])[0] < reach + _along(w['size'], C[:, 0])
    M = C[left & near] * [1.0, 1.0, -1.0]; stay = left | ~near
    if len(M) and w.get('apart') is not None: stay &= left | (cKDTree(M).query(C)[0] > 0.75 * _along(w['apart'], C[:, 0], height(form, C)))
    return np.r_[C[stay], M], np.r_[toss[stay], toss[left & near]]


def read(P, Q, w, form, eye=None, hard=None, pair=None):
    """a layer at the points P: 0 where it is not, 1 where it is whole. hard: at each point, how much shell lies under it (1 all)"""
    n = len(Q); toss = np.random.default_rng(int(w.get('seed', SEED)) + 13).normal(size=n).clip(-2, 2); vary, soft, draw = float(w.get('vary', VARY)), float(w.get('soft', SOFT)), w.get('draw', 'seam'); out = np.zeros(len(P)); x0, x1 = (w.get('zone') or {}).get('x', (0.0, form.XEND))
    near = np.nonzero((P[:, 0] > x0 - 0.03) & (P[:, 0] < x1 + 0.03) & ((np.abs(height(form, P)) < OFF[1]) | bool(w.get('strung'))))[0]      # (a line laid on the skin may climb a horn's foot, off the case)
    if draw == 'spot':
        on = np.nonzero(spotted(Q, form, w, eye, None if hard is None else roomy(P, Q, w, hard)))[0]; C, far = (Q[on], toss[on]) if pair is None or w.get('strung') or not len(on) else paired(Q[on], toss[on], w, form, pair); r = _along(w['r'], C[:, 0], height(form, C)) * (1 + vary * far); T = P[near]; bend = 0.10 * np.c_[field(T, 71, 0.03), field(T, 72, 0.03), field(T, 73, 0.03)]      # (no spot is a circle: its outline is bent a tenth of its size)
        d, i = cKDTree(C).query(T, k=min(3, len(C))); d, i = d.reshape(len(T), -1), i.reshape(len(T), -1); v = np.zeros(len(T))
        for j in range(d.shape[1]):
            R = np.maximum(r[i[:, j]], 1e-6); e = np.linalg.norm(T - C[i[:, j]] + bend * R[:, None], axis=1); u = 1 - smooth(R - soft / 2, R + soft / 2, e)
            v = np.maximum(v, u)
        out[near] = v * within(w, T[:, 0], height(form, T)); return out
    T = P[near]; d, i = cKDTree(Q).query(T, k=min(4, n)); size = _along(w['size'], T[:, 0]); e = np.full(len(T), np.inf)
    for j in range(1, d.shape[1]): gap = np.linalg.norm(Q[i[:, j]] - Q[i[:, 0]], axis=1); e = np.minimum(e, (d[:, j] ** 2 - d[:, 0] ** 2) / np.maximum(2 * gap, 1e-9))      # how far the seam is
    ends = smooth(x0 - 0.02, x0 + 0.03, T[:, 0]) * (1 - smooth(x1 - 0.03, x1 + 0.02, T[:, 0]))      # the case runs out under the skin
    ends = ends * (1 - smooth(*OFF, np.abs(height(form, T))))      # (... and out at a horn's foot, which climbs away from the case)
    if hard is not None: ends = ends * hard[near]
    ends = ends * within(w, T[:, 0], height(form, T))
    if eye is not None: ends = ends * smooth(*EYE_BARE, np.hypot(T[:, 0] - eye['x'], T[:, 1] - eye['y']) / (eye['d'] / 2))
    if draw == 'middle': out[near] = smooth(0, 1, 2 * e / size) * np.clip(1 + vary * toss[i[:, 0]], 0, 1) * ends; return out
    h = height(form, T); more = np.zeros(len(T))
    for x, y, rx, ry, much in w.get('more') or []: more = np.maximum(more, much * np.exp(-2 * (((T[:, 0] - x) / rx) ** 2 + ((h - y) / ry) ** 2)))
    if (more > 0).any(): more = more * np.clip(1 + 0.5 * field(T, 75, 0.05) + vary * toss[i[:, 0]], 0, 2)
    wide = w.get('wide', 0.004) / 2 * (1 + 0.35 * field(T, 74, 0.04)) + more * size * 0.55; s = soft / 2 + float(w.get('melt', MELT)) * size * np.clip(more, 0, 1)
    out[near] = (1 - smooth(wide - s, wide + s, e)) * ends; return out


def strength(P, w, form): return _along(w.get('much', 1.0), P[:, 0], height(form, P))


def layer(P, w, V, F, form, eye=None, hard=None, made=None, pair=None):
    """one layer of the record at the skin points P. made: the lattices grown so far on this skin, by their words (one lattice for all layers that name it alike)"""
    if w.get('strung'): w = dict(w, draw='spot', size=float(w['gap']))
    k = repr((w['size'], (w.get('zone') or {}).get('x'), w.get('seed', SEED), w.get('strung'))); made = {} if made is None else made
    if k not in made: made[k] = strung(np.asarray(V, float), np.asarray(F, int), w) if w.get('strung') else lattice(V, F, form, w)
    return read(P, made[k], w, form, eye, hard, pair) * strength(P, w, form)

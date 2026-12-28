#!/usr/bin/env python3
"""erode.py 0.1.0 (rock cast, 28 Dec 2026): one erosion for every rock. A finished rock goes in, an older one comes out, with the list of what fell off it.

Gary, 28 Dec 2026: "There should be an erosion engine/modifier for rock work ?", "Make sure it's not too noisy. Tasteful. Strong framing."
Each tool so far wore only the kind of rock it grew (isle_grow.py waste, grow_head.py undercut and pits, wall_solid.py HOLES and PORES by hand). Here the four forces work on any solid (a field: how deep each point lies in the rock, m):
  BREAK     beds and two sets of joints cut the rock into blocks. One that is mostly gone falls whole, one that is mostly there stands with its flat faces: large clean planes that all run along the same joints.
  WEAR      soft beds step back, hard ones stay as ledges.
  DISSOLVE  the sea eats holes along the soft beds, most where it is steep or shaded, in bunches that eat into one another; calm stone between them.
  SCOUR     moving sand cuts the foot back above the sand line.
THE OUTLINE IS LOCKED: no force but DISSOLVE and SCOUR moves the skin more than "lock" metres (less where the rock is thin: a neck cut through once took a whole tower with it), and no force builds outward past it. So what a rock does for the picture stays (Gary: "It helped to frame the scene").
Out: the field; "young" (0 old skin ... 1 fresh break) and "pore" (0 ... 1) for colour and for what may grow there; "fell": blocks gone, middle and size, for the rubble at the foot (rock_fall.py).
usage: erode.py <field.npz> <out.npz> --bed x,y,z (up through the beds, the rock's own frame) --up x,y,z (the world's up, same frame) [--sand m along up] [--lock .45] [--break .5] [--wear .35] [--dissolve .5] [--scour 0] [--block 2.5,5] [--thick 1.1,2.4] [--thin .35,.7] [--turn deg] [--edge .06] [--slim .35: thinner than twice this breaks off] [--seed 1] [--hold x,y,z,r;...: what stays] [--half: every second cell, a trial]
"""
import argparse, math, os, sys
import numpy as np
from numba import njit, prange
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'reef_rock')]
import grid as G
from grid import vnoise, _h
M = 40      # joints counted each way from the middle


@njit(cache=True)
def bed(w, W): return min(max(np.searchsorted(W, w) - 1, 0), len(W) - 2)


@njit(cache=True)
def uvw(x, y, z, A, B, C, s):      # metres along the two joint sets and up through the beds; all bend a little together
    n = 0.40 * vnoise(x / 9, y / 9, z / 9, s) + 0.04 * vnoise(x / 1.3, y / 1.3, z / 1.3, s + 1)
    return A[0] * x + A[1] * y + A[2] * z + n, B[0] * x + B[1] * y + B[2] * z - n, C[0] * x + C[1] * y + C[2] * z + n


@njit(cache=True)
def cell(u, wide, b, k, s):      # which block of its bed: joints of one bed do not run on into the next, blocks are not all as wide
    q = u / wide + 7.3 * _h(b, k, 2, s); i = math.floor(q); a = i + 0.5 * (_h(i, b, k, s + 3) - 0.5); e = i + 1 + 0.5 * (_h(i + 1, b, k, s + 3) - 0.5)
    if q < a: i -= 1; e = a; a = i + 0.5 * (_h(i, b, k, s + 3) - 0.5)
    elif q > e: i += 1; a = e; e = i + 1 + 0.5 * (_h(i + 1, b, k, s + 3) - 0.5)
    return min(max(i + M, 1), 2 * M - 2), (q - a) * wide, (e - q) * wide


@njit(cache=True)
def count(d, lo, h, A, B, C, W, wide, s):      # how much of each block is there, and where its middle is
    N = np.zeros((len(W) - 1, 2 * M, 2 * M), np.int32); I = np.zeros_like(N); P = np.zeros((len(W) - 1, 2 * M, 2 * M, 3))
    for i in range(0, d.shape[0], 2):
        for j in range(0, d.shape[1], 2):
            for k in range(0, d.shape[2], 2):
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; u, v, w = uvw(x, y, z, A, B, C, s); b = bed(w, W); p, q = cell(u, wide[b], b, 0, s)[0], cell(v, wide[b], b, 1, s)[0]; N[b, p, q] += 1
                if d[i, j, k] > 0: I[b, p, q] += 1; P[b, p, q, 0] += x; P[b, p, q, 1] += y; P[b, p, q, 2] += z
    return N, I, P


@njit(parallel=True, cache=True)
def blocks(d, lo, h, A, B, C, W, wide, soft, keep, s, width):      # m into the solid that the standing blocks make
    o = d.copy()
    for i in prange(d.shape[0]):
        for j in range(d.shape[1]):
            for k in range(d.shape[2]):
                if abs(d[i, j, k]) > width: continue
                u, v, w = uvw(lo[0] + i * h, lo[1] + j * h, lo[2] + k * h, A, B, C, s); b = bed(w, W); p, u0, u1 = cell(u, wide[b], b, 0, s); q, v0, v1 = cell(v, wide[b], b, 1, s); me = keep[b, p, q]; r = 9.0; t = soft[b]
                if keep[b, p - 1, q] != me: r = min(r, u0 + (-t if me else t))
                if keep[b, p + 1, q] != me: r = min(r, u1 + (-t if me else t))
                if keep[b, p, q - 1] != me: r = min(r, v0 + (-t if me else t))
                if keep[b, p, q + 1] != me: r = min(r, v1 + (-t if me else t))
                for c, g in ((b - 1, w - W[b]), (b + 1, W[b + 1] - w)):
                    if 0 <= c < len(wide) and keep[c, cell(u, wide[c], c, 0, s)[0], cell(v, wide[c], c, 1, s)[0]] != me: r = min(r, g)
                o[i, j, k] = r if me else -r
    return o


@njit(parallel=True, cache=True)
def holes(d, lo, h, A, B, C, W, up, thin, much, s, width):      # m the sea has eaten in: bunches of holes, flat along the beds
    o = np.zeros(d.shape, np.float32)
    for i in prange(2, d.shape[0] - 2):
        for j in range(2, d.shape[1] - 2):
            for k in range(2, d.shape[2] - 2):
                if abs(d[i, j, k]) > width: continue
                x, y, z = lo[0] + i * h, lo[1] + j * h, lo[2] + k * h; u, v, w = uvw(x, y, z, A, B, C, s); b = bed(w, W); g = np.array([d[i - 2, j, k] - d[i + 2, j, k], d[i, j - 2, k] - d[i, j + 2, k], d[i, j, k - 2] - d[i, j, k + 2]]); top = (g[0] * up[0] + g[1] * up[1] + g[2] * up[2]) / (math.sqrt(g[0] ** 2 + g[1] ** 2 + g[2] ** 2) + 1e-6)
                here = vnoise(u / 5, v / 5, w / 3, s + 9) + (0.25 if thin[b] else -0.15) - 0.9 * max(top - 0.25, 0) - (0.75 - 0.6 * much)
                if here <= 0: continue
                here = min(here / 0.25, 1.0); best = 0.0
                for size, n in ((1.1, 0), (0.5, 1)):
                    a, c, e = u / size / 1.35 + 0.25 * vnoise(x / 0.4, y / 0.4, z / 0.4, s + 20), v / size / 1.35 + 0.25 * vnoise(x / 0.4, y / 0.4, z / 0.4, s + 21), w / size / 0.8 + 0.2 * vnoise(x / 0.4, y / 0.4, z / 0.4, s + 22); ia, ic, ie = math.floor(a), math.floor(c), math.floor(e)
                    for ja in range(ia - 1, ia + 2):
                        for jc in range(ic - 1, ic + 2):
                            for je in range(ie - 1, ie + 2):
                                if _h(ja, jc, je, s + 30 + n) > (0.45 if n == 0 else 0.35): continue
                                r = (0.30 + 0.32 * _h(ja, jc, je, s + 31 + n)) * here; best = max(best, size * (r - math.sqrt((a - ja - _h(ja, jc, je, s + 33 + n)) ** 2 + (c - jc - _h(ja, jc, je, s + 35 + n)) ** 2 + (e - je - _h(ja, jc, je, s + 37 + n)) ** 2)))
                o[i, j, k] = best
    return o


def held(rows, lo, h, n):
    """0 ... 1: where the old rock stays as it is. For what makes the picture and is thin: an arch's leg, a gate's edge. x,y,z,r in the rock's own frame, ';' between."""
    k = np.zeros(n, np.float32)
    for q in [v for v in rows.split(';') if v]:
        x, y, z, r = map(float, q.split(',')); g = np.ogrid[tuple(slice(0, m) for m in n)]; k = np.maximum(k, np.clip(1 + (r - np.sqrt(sum((lo[i] + h * g[i] - v) ** 2 for i, v in enumerate((x, y, z))))) / 1.2, 0, 1).astype(np.float32))
    return k


def stout(e, r, h):
    """What is thinner than twice r breaks off: tongues, slivers, stones on a stalk. What is left keeps its edges."""
    if r <= 0: return e
    from scipy import ndimage
    d = ndimage.distance_transform_edt(e > 0) * h; o = ndimage.distance_transform_edt(d < r) * h; back = r + max(0.8 * r, 2 * h) - o      # grown back so much further than it was cut that a square corner is whole again (it lies .73 r outside the ball), never past the rock itself; without it every edge went round
    return np.minimum(e, back).astype(np.float32)


def whole(e, calm, h):
    """No limb comes off: where a joint has cut through the neck of a large part, the old rock comes back there and only there."""
    from scipy import ndimage
    for turn in range(6):
        lab, m = ndimage.label(e > 0); c = np.bincount(lab.ravel()); c[0] = 0; big = [q for q in np.argsort(-c)[1:] if c[q] > 0.004 * c.sum()]
        if not big: break
        near = ndimage.distance_transform_edt(lab != c.argmax()) * h
        for q in big: k = ndimage.distance_transform_edt(lab != q) * h; gap = np.where(calm > 0, k + near, 99).min(); m = (k + near < gap + 0.5 + 0.4 * turn) & (calm > e); e[m] = calm[m]
    return e


def erode(d, lo, h, a):
    lo = np.array(lo, float); rng = np.random.default_rng(a.seed); unit = lambda t: (lambda v: v / np.linalg.norm(v))(np.array([float(q) for q in t.split(',')])); two = lambda t: [float(q) for q in t.split(',')]; C, up = unit(a.bed), unit(a.up); t = math.radians(a.turn)
    X = np.cross(C, [0.0, 0, 1] if abs(C[2]) < 0.9 else [1.0, 0, 0]); X /= np.linalg.norm(X); Y = np.cross(C, X); A, B = X * math.cos(t) + Y * math.sin(t), Y * math.cos(t) - X * math.sin(t); A = A + 0.14 * C; A /= np.linalg.norm(A); B = B - 0.10 * C; B /= np.linalg.norm(B)      # joints stand nearly square to the beds, not quite
    thick, thin, block = two(a.thick), two(a.thin), two(a.block); R = float(np.linalg.norm(np.array(d.shape) * h)) / 2; mid = float(C @ (lo + np.array(d.shape) * h / 2)); W, weak = [mid - R - 1], []
    while W[-1] < mid + R + 1:
        for _ in range(rng.integers(1, 3)): W.append(W[-1] + rng.uniform(*thick)); weak.append(0)
        for _ in range(rng.integers(1, 3)): W.append(W[-1] + rng.uniform(*thin)); weak.append(1)
    W, weak = np.array(W), np.array(weak); wide = np.where(weak == 0, rng.uniform(*block, len(weak)), rng.uniform(*block, len(weak)) * 0.7); soft = np.where(weak == 1, a.wear * rng.uniform(0.6, 1.0, len(weak)), 0.0); s = a.seed * 11
    f = G.redistance(d.astype(np.float32), h, 2.5); f = np.where(np.abs(f) < 2.4, f, np.sign(d) * 2.4).astype(np.float32); calm = G.blur(f, max(1, round(0.35 / h)))      # knobs of a hand's width are no form
    N, I, P = count(calm, lo, h, A, B, C, W, wide, s); full = I / np.maximum(N, 1); luck = np.random.default_rng(a.seed + 5).random(full.shape); score = full + 0.35 * getattr(a, 'break') * (luck - 0.5); o = np.argsort(-score, axis=None); keep = np.zeros(full.size, bool); keep[o[:np.searchsorted(np.cumsum(N.ravel()[o]), I.sum() * (1 - 0.05 * getattr(a, 'break')))]] = True; keep = keep.reshape(full.shape)      # as much stands as there was, less what BREAK takes: a plain half-full rule ate a narrow rock to 60 %
    if os.environ.get('SAY'): say = lambda n, q: print(n, round(float((q > 0).sum()) * h ** 3)); say('in', d); say('far', f); say('calm', calm)
    b = blocks(calm, lo, h, A, B, C, W, wide, soft, keep, s, 1.8); k = min(1.0, 2 * getattr(a, 'break')) if getattr(a, 'break') < 0.5 else 1.0; b = k * b + (1 - k) * calm
    from scipy import ndimage
    room = np.minimum(a.lock, 0.45 * np.maximum(ndimage.maximum_filter(calm, 2 * int(0.8 / h) + 1), 0)); room = room * (1 - held(a.hold, lo, h, d.shape)); e = np.minimum(np.maximum(b, calm - room), calm + 0.25 * a.lock); k = held(a.hold, lo, h, d.shape); e = np.where(k > 0, np.maximum(stout(e, a.slim, h), k * e + (k - 1) * a.lock), stout(e, a.slim, h)).astype(np.float32) if a.hold else stout(e, a.slim, h); e = whole(e, calm, h); e = G.redistance(e.astype(np.float32), h, 1.2); e = whole(G.blur(e, max(1, round(a.edge / h))), calm, h) if a.edge > 0 else e; e = ((1 - k) * e + k * f).astype(np.float32) if a.hold else e; young = np.clip((calm - e) / (0.5 * a.lock) - 0.3, 0, 1) * (1 - k)      # held = the old rock itself, knobs and all: its smoothed copy made a brow into a thumb
    if os.environ.get('SAY'): say('blocks', b); say('locked', e)
    if a.scour > 0 and a.sand is not None:
        z = sum(up[q] * (lo[q] + h * np.arange(d.shape[q])).reshape([-1 if p == q else 1 for p in range(3)]) for q in range(3)) - a.sand; e = e - a.scour * np.exp(-(np.maximum(z - 0.35, 0) / 0.45) ** 2).astype(np.float32) * (z > -1.5)
    pore = np.zeros_like(e)
    if a.dissolve > 0: o = holes(e, lo, h, A, B, C, W, up, weak, a.dissolve, s, 1.4); pore = np.clip(o / 0.08, 0, 1); q = e.copy(); m = o > 0; q[m] = np.minimum(e[m], -(o[m])); e = G.redistance(whole(q, calm, h).astype(np.float32), h, 1.0)
    lab, m = ndimage.label(e > 0); c = np.bincount(lab.ravel()); c[0] = 0; e = np.where((lab > 0) & (lab != c.argmax()), -h, e).astype(np.float32); lost = 1 - c.max() / max(c.sum(), 1)
    if lost > 0.02: print('A LIMB CAME OFF: %.0f %% of the rock; give it less break or lock' % (100 * lost))
    gone = np.argwhere(~keep & (full > 0.25)); fell = np.array([[*(P[tuple(g)] / I[tuple(g)]), wide[g[0]], wide[g[0]], W[g[0] + 1] - W[g[0]], full[tuple(g)]] for g in gone]).reshape(-1, 7)
    print('%d beds, %.1f %% of its size, %d blocks fell, %d loose bits gone, %.1f %% of the skin eaten' % (len(weak), 100 * c.max() / max(float((d > 0).sum()), 1), len(fell), m - 1, 100 * float((pore[np.abs(e) < h] > .5).mean()))); return e, young.astype(np.float32), pore.astype(np.float32), fell


def load(path): g = np.load(path); return g['d'].astype(np.float32) * (float(g['step']) if 'step' in g.files else 1.0), np.array(g['lo'], float), float(g['h'])


def asks(argv=None): ap = argparse.ArgumentParser(); ap.add_argument('field'); ap.add_argument('out'); ap.add_argument('--bed', required=True); ap.add_argument('--up', required=True); ap.add_argument('--sand', type=float); [ap.add_argument('--' + n, default=v, type=type(v)) for n, v in (('lock', 0.45), ('break', 0.5), ('wear', 0.35), ('dissolve', 0.5), ('scour', 0.0), ('block', '2.5,5'), ('thick', '1.1,2.4'), ('thin', '.35,.7'), ('turn', 20.0), ('edge', 0.06), ('seed', 1), ('slim', 0.35))]; ap.add_argument('--hold', default=''); ap.add_argument('--half', action='store_true'); return ap.parse_args(argv)


def broken(w, fields):      # for cast.py: a piece of cast.json with "from" (a finished field) and "erode" (the arguments above)
    a = asks([w['from'], '-'] + ['--%s=%s' % q for q in w['erode'].items()]); d, lo, h = load(os.path.join(fields, w['from'])); return dict(d=erode(d, lo, h, a)[0], lo=lo, h=h)


def main():
    a = asks()
    d, lo, h = load(a.field)
    if a.half: d = d[::2, ::2, ::2]; h *= 2
    e, young, pore, fell = erode(d, lo, h, a); np.savez(a.out, d=e, lo=lo, h=h, young=(255 * young).astype(np.uint8), pore=(255 * pore).astype(np.uint8), fell=fell)


if __name__ == '__main__': main()

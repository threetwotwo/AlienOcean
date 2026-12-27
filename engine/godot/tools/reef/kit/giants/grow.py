"""grow.py 0.1.0 (giant tree thread, 27 Dec 2026): the growth rules every giant shares; a giant itself is a short record of its life (grandmother.py).
Every living end is fed by a line down to the sand. High up the lines run together into limbs (a branch is as thick as what it carries, r^2.45 adds up). On the trunk they stay apart, as the strands of a
real tree-sized gorgonian or a strangler fig do: they wander, draw to each other, part for whatever stood in their way (a door, a window), and each bundle runs out over the sand as a root of its own.
Ends are the heads of a bubblegum coral (Paragorgia arborea: inaturalist.org/observations/142743767): a cluster of round knobs, each one a polyp's house."""
import math, sys, os
import numpy as np
from scipy.spatial import cKDTree
from scipy.interpolate import PchipInterpolator
from cords import Cord, ball
V = lambda *a: np.array(a, float); unit = lambda v: v / (np.linalg.norm(v) + 1e-12)
R_END, PIPE = .105, 2.45
GAP, HEAD = .74, .165      # m from one living end to the next in a crown, and the size of the smallest head: many small ones make her look big, few large ones made a bonsai of her
size = lambda n: R_END * max(n, 1e-6) ** (1 / PIPE)

def curve(P, step=.22):      # a smooth line through the points P, evenly stepped
    P = np.array(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(Q) - 2):
        t = np.linspace(0, 1, 24, endpoint=i == len(Q) - 3)[:, None]; a, b, c, d = Q[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return even(np.vstack(out), step)
def even(X, step=.22, *more):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; n = max(3, int(np.ceil(s[-1] / step)) + 1); u = np.linspace(0, s[-1], n); f = lambda A: np.stack([np.interp(u, s, A[:, k]) for k in range(A.shape[1])], 1) if A.ndim > 1 else np.interp(u, s, A)
    return f(X) if not more else (f(X), *[f(np.asarray(m, float)) for m in more])
def wander(n, rng, wave, step):      # calm noise along a line, -1..1
    m = max(3, int(n * step / wave) + 3); return np.clip(PchipInterpolator(np.linspace(0, 1, m), rng.uniform(-1, 1, m))(np.linspace(0, 1, n)), -1, 1)
def across(X):      # two directions across a line, carried along
    from cords import frames
    T, E = frames(X, None); return T, E, np.cross(T, E)
def crook(X, rng, amp, wave=2.2):      # an old limb is never a clean arc: slow bends, none at its two ends
    X = even(X); T, E, F = across(X); n = len(X); w = np.sin(np.linspace(0, math.pi, n)) ** .7; return X + (E * wander(n, rng, wave, .22)[:, None] + F * wander(n, rng, wave * 1.3, .22)[:, None]) * (amp * w)[:, None]

def soften(X, r, most=.45):
    """a line may not bend tighter than its own thickness allows (r in metres, or one value a point): there its skin would fold into itself in steps"""
    X = np.array(X, float); r = np.broadcast_to(r, (len(X),))
    for _ in range(400):
        d = np.diff(X, axis=0); L = np.linalg.norm(d, axis=1) + 1e-9; t = d / L[:, None]; bend = np.linalg.norm(np.diff(t, axis=0), axis=1) / (.5 * (L[1:] + L[:-1])) * r[1:-1]; m = np.clip(bend / most - 1, 0, 1)
        if m.max() < .05: break
        m = np.convolve(np.r_[0, np.where(m > 0, .5, 0), 0], [1, 1, 1, 1, 1], "same").clip(0, .5); m[[0, -1]] = 0; Y = X.copy(); Y[1:-1] += m[1:-1, None] * (X[:-2] + X[2:] - 2 * X[1:-1]) * .9; X = Y
    return X

def sand_at(stands):
    """the sand of the coral trees' place round a giant that stands at (east, north, height of its foot, turn in degrees), in its own metres (its foot = 0)"""
    import base64, json; from scipy.ndimage import map_coordinates
    G = os.path.join(os.path.dirname(os.path.abspath(__file__)), *[".."] * 4, "sandboxes", "grey_trees"); g = json.load(open(G + "/profile.json"))["ground"]; Z = np.frombuffer(base64.b64decode(open(G + "/ground.b64").read()), "<i2").reshape(g["ny"], g["nx"]) / 100.; x0, y0, z0, a = stands; c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    def at(x, z): x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)); return map_coordinates(Z, [y0 + s * x - c * z - g["y0"], x0 + c * x + s * z - g["x0"]], order=1, mode="nearest") - z0
    return at

def rock_at(stands, file):
    """the sand of sand_at() with the half-buried rocks on it (a height map of the rock thread: top = what a root lies on, sand or rock, rock = m of rock over the sand; level metres, rows along y): roots run over them and hold them. -> ground(x, z), rock(x, z) > 0 where rock shows"""
    from scipy.ndimage import map_coordinates; q = np.load(file); sand = sand_at(stands); x0, y0, z0, a = stands; c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); rock = np.nan_to_num(q["rock"], nan=-1.).astype(float); cell = float(q["cell"])
    def over(x, z): x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)); return map_coordinates(rock, [(y0 + s * x - c * z - float(q["y0"])) / cell, (x0 + c * x + s * z - float(q["x0"])) / cell], order=1, mode="constant", cval=-1.)
    return lambda x, z: sand(x, z) + np.maximum(over(x, z), 0), over

def drape(T, rock):
    """roots that meet a rock lie on its faces: every line that runs near one is stepped closely and held off the stone square to its face (held by height alone it cut through every steep side, and only slivers of it showed; sunk in by a fifth it drowned in the stone's own knobs and came out again under its brow as pegs)"""
    e = .12; done = 0
    for c in T.C:
        if c.tag not in (0, 3) or len(c.P) < 4 or c.P[:, 1].min() > 3: continue
        g = T.ground(c.P[:, 0], c.P[:, 2]); near = (rock(c.P[:, 0], c.P[:, 2]) > .03) & (c.P[:, 1] - g < .9) & (c.P[:, 1] - g > -1.2)
        if near.sum() < 2: continue
        k = np.linspace(0, len(c.P) - 1, 4 * len(c.P) - 3); i = np.arange(len(c.P)); f = lambda a: np.interp(k, i, a); X = np.stack([f(c.P[:, 0]), f(c.P[:, 1]), f(c.P[:, 2])], 1); r = f(c.r); m = f(near.astype(float))[:, None]; m = np.minimum(m * 2, 1); d = np.clip(f(c.P[:, 1] - g), -1.2, .9)
        for turn in range(3):
            h = T.ground(X[:, 0], X[:, 2]); n = np.stack([T.ground(X[:, 0] - e, X[:, 2]) - T.ground(X[:, 0] + e, X[:, 2]), np.full(len(X), 2 * e), T.ground(X[:, 0], X[:, 2] - e) - T.ground(X[:, 0], X[:, 2] + e)], 1); n /= np.linalg.norm(n, axis=1)[:, None]
            Q = np.c_[X[:, 0], h, X[:, 2]] + n * np.where(d > -.38, np.maximum(d, .15 * r + .02), d)[:, None] if turn == 0 else X + n * np.clip((h + .10 * r + .015 - X[:, 1]) * n[:, 1], 0, .5)[:, None] * (d > -.38)[:, None]; X = X * (1 - m) + Q * m
            for _ in range(5): X[1:-1] += .5 * m[1:-1] * (.5 * (X[:-2] + X[2:]) - X[1:-1])
        on = (m[:, 0] > .3) & (d > -.38)
        g_ = np.random.default_rng(c.seed + 5); X[:, [0, 2]] += (np.c_[wander(len(X), g_, .55, .08), wander(len(X), g_, .55, .08)] * .05 * m)      # feeling its way (where the face falls steeply they hung as straight as pipes)
        dy = np.diff(X[:, 1], prepend=X[0, 1]); dh = np.r_[0, np.linalg.norm(np.diff(X[:, [0, 2]], axis=0), axis=1)]; fell = np.cumsum(np.maximum(-dy - .6 * dh, 0) * m[:, 0]); go = unit((X[-1] - X[0]) * [1, 0, 1] + 1e-9); X += np.cross([0, 1, 0], go)[None] * (fell * g_.choice([-1, 1]) * g_.uniform(.20, .75) * (.7 + .3 * wander(len(X), g_, .6, .08)))[:, None]      # down a face she goes aslant, looking for a crack (plumb down she was wax that had run)
        for turn in range(3): X[1:-1] += .25 * m[1:-1] * (.5 * (X[:-2] + X[2:]) - X[1:-1]); h = T.ground(X[:, 0], X[:, 2]); X[:, 1] = np.where(on & (rock(X[:, 0], X[:, 2]) > .03), np.maximum(X[:, 1], h + .10 * r + .015), X[:, 1])      # and where the stone breaks off she goes over its edge and straight down its face (smoothed there, she cut the corner through the stone)
        a_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; b_ = np.linspace(0, a_[-1], max(len(X), int(a_[-1] / .05) + 1)); X, r, on = np.stack([np.interp(b_, a_, X[:, q]) for q in range(3)], 1), np.interp(b_, a_, r), np.interp(b_, a_, on * 1.) > .5      # (asked every 5 cm: one long step down through the stone went unseen)
        g_ = T.ground(X[:, 0], X[:, 2]); hid = on & (X[:, 1] < g_ - 1.0 * r) & (rock(X[:, 0], X[:, 2]) > .05); out_ = np.flatnonzero(~hid & on)
        if c.tag == 3 and len(out_) and hid[:max(out_[0], 1)].any(): X[:, 1] -= 4; c.P, c.r = X[:4], r[:4] * .3; done += 1; continue      # a root that would begin inside the stone and come out of it with a cut top: there is none
        deep_ = (X[:, 1] < g_ - .65 * r) & (rock(X[:, 0], X[:, 2]) > .05) & (X[:, 1] > -.3) & (r < .13) & (np.cumsum(np.linalg.norm(np.diff(X, axis=0, append=X[-1:]), axis=1)[::-1])[::-1] < 3.4); hid = hid | deep_ & np.roll(deep_, -1)      # (a thin one near its end too that ran through the stone and showed once more, cut off, in its side)
        end = np.flatnonzero(hid & (np.arange(len(X)) > (out_[0] if len(out_) else len(X)))); X, r = (X[:end[0] + 2], r[:end[0] + 2]) if len(end) and end[0] > 6 else (X, r)      # and one that goes in does not come out again
        left = np.cumsum(np.linalg.norm(np.diff(X, axis=0, append=X[-1:]), axis=1)[::-1])[::-1]; X[:, 1] -= (1.5 * r + .03) * np.clip(1 - left / min(.9, .2 * left[0] + .01), 0, 1) ** 1.5; c.k = min(c.k, .10)      # its end sinks in, over the last hand's breadths only (a fifth of a long root sank into the boulder it was to hang from); and side by side they stay round (melted into each other they were slabs)
        c.P, c.r = even(X, .11, r); c.out = None; done += 1
    return done

def ease(T, rock, stay=(), quiet=(), most=.35):
    """and none of them bends tighter than its thickness allows: over an edge of the stone a root goes in one curve, a little off it if need be, as a rope would lie (held to the stone every 5 cm they had knees and elbows). Only where they meet rock; `stay`: cords that keep their shape; `quiet`: places (point, radius) where somebody lives and nothing moves. An end that shows runs out thin. Moves lines, adds none and drops none. -> {cord: how each of its points moved}"""
    from scipy.ndimage import gaussian_filter1d as blur, maximum_filter1d as widest; e = .12; moved = {}; stay = set(stay)
    for i, c in enumerate(T.C):
        if i in stay or c.tag not in (0, 3) or len(c.P) < 6 or c.P[:, 1].min() > 3: continue
        X0, r = c.P, c.r; g = T.ground(X0[:, 0], X0[:, 2]); near = (rock(X0[:, 0], X0[:, 2]) > .0) & (np.abs(X0[:, 1] - g) < .8)
        if near.sum() < 3: continue
        w = blur(widest(near.astype(float), 7), 3.); w[[0, -1]] = 0
        for q, far in quiet: w *= np.clip((np.linalg.norm(X0 - q, axis=1) - r - far) / .5, 0, 1)
        w = w[:, None]; left = np.cumsum(np.linalg.norm(np.diff(X0, axis=0, append=X0[-1:]), axis=1)[::-1])[::-1]; free = blur((X0[:, 1] > g - .9 * r).astype(float), 1.) > .5; X = X0.copy(); wide = np.clip(2.1 * r, .11, .36)
        for turn in range(10):
            X = X * (1 - w) + soften(X, wide) * w; h = T.ground(X[:, 0], X[:, 2]); n = np.stack([T.ground(X[:, 0] - e, X[:, 2]) - T.ground(X[:, 0] + e, X[:, 2]), np.full(len(X), 2 * e), T.ground(X[:, 0], X[:, 2] - e) - T.ground(X[:, 0], X[:, 2] + e)], 1); n /= np.linalg.norm(n, axis=1)[:, None]
            sunk = np.clip((h - .15 * r - X[:, 1]) * n[:, 1], 0, .5) * free * w[:, 0] * np.clip((left - .15) / .5, 0, 1)
            if turn < 9: X = X + blur(n * widest(sunk, 5)[:, None], 2.0, axis=0) * .8
        d = X - X0; far = np.linalg.norm(d, axis=1); X = X0 + d * np.minimum(1, most / np.maximum(far, 1e-6))[:, None]
        thin = X[-1, 1] > T.ground(X[-1:, 0], X[-1:, 2])[0] - 1.1 * r[-1] and w[-4:].max() > .5
        if thin: c.r = np.maximum(r * np.interp(left, [0, .55], [.30, 1]), np.minimum(r, .032))
        if far.max() > .015 or thin: c.P = X; moved[i] = (X0, r, X - X0)
    return moved

def carried(moved, P, reach=.12):
    """where a point P goes that lay on one of the lines `ease` moved: along with it, the less the further off it lay"""
    if not moved: return np.zeros((len(P), 3))
    X, r, d = (np.concatenate([m[k] for m in moved.values()]) for k in range(3)); q, j = cKDTree(X).query(P, k=6); w = np.clip(1.6 - (q - r[j]) / reach, 0, 1) * np.exp(-((q - q[:, :1]) / .08) ** 2); return (d[j] * (w / (w.sum(1)[:, None] + 1e-9) * w.max(1)[:, None])[..., None]).sum(1)

# ---- crowns
def cloud(c, R, thick, rng, gap=1.05, tilt=(0, 0), stretch=1.0, turn=0.):
    """One cloud of a crown: living ends on a low dome round c (its middle, at the rim's height), closer grown in the middle, its outline uneven."""
    a0 = rng.uniform(0, 6.28, 3); g = np.arange(-R * 1.3, R * 1.3, gap); x, z = np.meshgrid(g, g); x[::2] += gap / 2; Q = np.c_[x.ravel(), z.ravel() * .90] + rng.normal(0, gap * .16, (x.size, 2)); a = np.arctan2(Q[:, 1], Q[:, 0]); e = R * (1 + .11 * np.sin(2 * a + a0[0]) + .08 * np.sin(3 * a + a0[1]) + .05 * np.sin(5 * a + a0[2])); q = np.hypot(*Q.T) / e; ok = q < 1; Q, q = Q[ok], q[ok]
    y = thick * (np.sqrt(np.clip(1 - q ** 2.4, 0, 1)) - .18) + rng.normal(0, .10, len(Q)) + tilt[0] * Q[:, 0] + tilt[1] * Q[:, 1]; Q[:, 0] *= stretch; ct, st = math.cos(turn), math.sin(turn); Q = Q @ np.array([[ct, st], [-st, ct]])
    return np.c_[c[0] + Q[:, 0], c[1] + y, c[2] + Q[:, 1]], q

class Tree:
    def __init__(s, seed, fine=False): s.fine, s.tops = fine, []; s.rng = np.random.default_rng(seed); s.kind = np.random.default_rng(seed + 100); s.C = []; s.ends = []; s.heads = []; s.ground = lambda x, z: 0 * np.asarray(x, float)      # ground: how high the sand lies there (m, the tree's foot = 0)
    def cord(s, *a, **k): k.setdefault("seed", len(s.C)); s.C.append(Cord(*a, **k)); return s.C[-1]
    def kin(s, since, name=None):      # all cords grown since then are of one kind of flesh: they share a tone
        s.n_kin = getattr(s, "n_kin", -1) + 1; [setattr(c, "kin", s.n_kin) for c in s.C[since:] if c.kin < 0]
    def branch(s, p, t, E, idx, depth=0, r0=None):
        """from p, going t, to the point where the ends E[idx] part, and on from there"""
        rng = s.rng; Q = E[idx]; n = len(idx); c = Q.mean(0); r = size(n) if r0 is None else r0
        if n == 1: q = Q[0]; f = 1.
        else:
            reach = np.linalg.norm(c - p); spread = max(np.linalg.norm((Q - c)[:, [0, 2]], axis=1).max(), .3); f = np.clip(1 - .95 * spread / (reach + .3 * spread), .22, .80); q = p + (c - p) * f; q[1] -= .10 * spread; q += rng.normal(0, .05, 3) * np.linalg.norm(q - p)      # it runs bare for as long as its ends lie close together, seen from where it stands
        L = np.linalg.norm(q - p); d = unit(q - p); t1 = unit(d * .8 + V(0, .30 if n > 3 else .9, 0) + t * .15); u = np.linspace(0, 1, max(4, int(L / .2) + 2))[:, None]; h = [(1 + 2 * u) * (1 - u) ** 2, u * (1 - u) ** 2, u * u * (3 - 2 * u), u * u * (u - 1)]
        X = h[0] * p + h[1] * t * L * .9 + h[2] * q + h[3] * t1 * L * .9; X = crook(X, rng, min(.16 * L ** .8, .30), 1.6) if L > .8 else even(X); r1 = size(n * .66) if n > 1 else R_END * (.92 if not s.fine else .58); w = np.linspace(r, r1, len(X)); w = w * (1 + .10 * wander(len(w), rng, .9, .22)); s.cord(X, w, k=.42, fold=(4, .16) if r > .20 else (0, 0.), tag=1)
        if n == 1: s.heads.append((X, t1)); return
        P2 = Q[:, [0, 2]] - c[[0, 2]]
        if n >= 10 and depth == 0: m = 3 + (n > 26) + (n > 60); a = np.arctan2(P2[:, 1], P2[:, 0]) + rng.uniform(0, 6.28); o = np.argsort(a % 6.2832); parts = np.array_split(o, np.cumsum(rng.dirichlet(np.full(m, 9.)) * n).astype(int)[:-1])      # under a cloud the ribs part like those of an umbrella
        else: ax = np.linalg.svd(P2, full_matrices=False)[2][0]; k = P2 @ ax; cut = np.quantile(k, rng.uniform(.36, .64)); parts = [np.flatnonzero(k <= cut), np.flatnonzero(k > cut)]
        for g in parts:
            if len(g): s.branch(q, unit(t1 + .8 * unit(Q[g].mean(0) - q)), E, idx[g], depth + 1)
    def head(s, q, t, mid, big=1.):      # the living end: a cluster of round knobs, largest at its crown, a few loose ones down its stem; or, a patch of the crown at a time, short fingers or a low notched palm (all of them knobs looked like popcorn)
        if s.fine: d = unit((X_ := np.asarray(q))[-1] - np.asarray(mid)); s.tops.append((X_[-min(len(X_), 4):].copy(), unit(np.asarray(t, float)), unit(d * [1, .4, 1]), big, len(s.C))); s.ends.append((X_[-1], .22)); return      # (a fine giant: her ends are sprays of twigs, veins.py twigs(); as clusters of knobs they were cauliflower against the light)
        X = q; q = X[-1]; kind = .5 + .30 * math.sin(1.7 * q[0] + .9 * q[1]) * math.cos(1.5 * q[2] - .6 * q[1]) + s.kind.uniform(-.34, .34); rng = s.rng if .30 < kind < .66 else s.kind; out = unit((q - mid) * [1, .4, 1]); up = unit(V(0, 1, 0) + .45 * out + .4 * t); R = max(big * HEAD * .74 * 3.2 ** rng.power(.8), .125); c = q + up * R * .55; n = int(rng.integers(7, 12)) if R > .17 else 6; e1 = unit(np.cross(up, [.3, .2, .9])); e2 = np.cross(up, e1)
        if kind <= .30:      # a small bush: stems all round it, each with a bead at its end, none as long as the next (five long ones side by side were a hand)
            m = 6 + int(R > .17) + int(R > .25) + int(rng.integers(0, 3)); a0 = rng.uniform(0, 6.28)
            for i in range(m): z = 1 - (i + .4) / m * .95; a = 2.39996 * i + a0 + rng.uniform(-.25, .25); o = math.sqrt(1 - z * z); d = unit(up * (z + .25) + (e1 * math.cos(a) + e2 * math.sin(a)) * o); L = R * rng.uniform(1.0, 1.75); r = max(R * rng.uniform(.20, .27), .045); e = q + up * R * .25 + d * L; s.cord(np.array([q - t * .12, q + up * R * .22 + d * L * .45, e]), np.array([R_END * .85, r, r * .95]), k=.45, tag=2); s.C.append(ball(e, r * rng.uniform(1.25, 1.55), .25, 2)); s.ends.append((e + d * r, r * 1.7))
            return
        if kind >= .66:      # a palm: broad across the water, thin along it, its rim in many small lobes
            a = rng.uniform(-.5, .5); w = unit(e1 * math.cos(a) + e2 * math.sin(a)); m = 6 + int(R > .18) + 2 * int(R > .26); r = max(R * .30, .05); s.cord(np.array([q - t * .1, q + up * R * .45, q + up * R * .95]), np.array([R_END, R * .42, R * .36]), k=.6, tag=2)
            for f in np.linspace(-1, 1, m) + rng.uniform(-.07, .07, m): b = f * 1.15; e = q + up * R * (.30 + 1.25 * math.cos(b)) * rng.uniform(.9, 1.1) + w * R * 1.35 * math.sin(b); s.cord(np.array([q + up * R * .35, q + up * R * .6 + w * R * .6 * math.sin(b), e]), np.array([r * 1.2, r * 1.3, r]), k=.8, tag=2); s.C.append(ball(e, r * rng.uniform(1.0, 1.35), .3, 2)); s.ends.append((e + unit(e - q) * r * .7, r * 1.6))
            return
        s.cord(np.array([q - t * .1, c]), np.array([R_END, R * .62]), k=.5, tag=2); s.C.append(ball(c + up * R * .28, R * .62, .30, 2))
        for i in range(n):
            z = 1 - (i + .5) / n * 1.35; a = 2.39996 * i + rng.uniform(-.25, .25); w = math.sqrt(max(1 - z * z, 0)); d = up * z + (e1 * math.cos(a) + e2 * math.sin(a)) * w; r = R * rng.uniform(.36, .50) * (1.05 - .25 * (i / n)); s.C.append(ball(c + d * R * .92, r, .28, 2)); s.ends.append((c + d * (R * .92 + r * .8), r))
        for _ in range(rng.integers(1, 4)): i = int(rng.uniform(.25, .9) * (len(X) - 1)); a = rng.uniform(0, 6.28); d = unit(e1 * math.cos(a) + e2 * math.sin(a) + .3 * up); s.C.append(ball(X[i] + d * R_END * .95, rng.uniform(.06, .10), .35, 2)); s.ends.append((X[i] + d * R_END * 1.6, .1))
    def crown(s, p, t, c, R, thick, gap=1.05, r0=None, big=1., **k):
        E, q = cloud(c, R, thick, s.rng, gap, **k); s.branch(np.array(p, float), unit(np.array(t, float)), E, np.arange(len(E)), 0, r0); mid = V(c[0], c[1] - 2.5, c[2])
        for (h, t1) in s.heads: s.head(h, t1, mid, big)
        s.heads = []; return len(E)

    def crown_on(s, lines, c, R, thick, gap=GAP, big=1., **k):
        """the cloud a limb carries, each strand of the limb running on into its own share of it: nothing ends, nothing is set on"""
        since = len(s.C); E, q = cloud(c, R, thick, s.rng, gap, **k); P = np.array([Y[-1] for Y, _ in lines]); t = [unit(Y[-1] - Y[-4]) for Y, _ in lines]; r = np.array([k_[-1] for _, k_ in lines]); D = P - P.mean(0) + .5 * (np.array(t) - np.mean(t, 0)); a = np.arctan2(D[:, 2], D[:, 0]); o = np.argsort(a); b = np.arctan2(E[:, 2] - c[2], E[:, 0] - c[0]); eo = np.argsort(b); n = len(E)
        share = r[o] ** PIPE; cut = np.r_[0, np.round(np.cumsum(share / share.sum()) * n)].astype(int); mid = (cut[1:] + cut[:-1]) // 2; best = min(range(0, n, 2), key=lambda z: (1 - np.cos(b[eo[(mid + z) % n]] - a[o])).sum()); m = V(c[0], c[1] - 2.5, c[2])
        for i, j in enumerate(o):
            idx = eo[(np.arange(cut[i], cut[i + 1]) + best) % n]
            if len(idx): s.branch(P[j], t[j], E, idx, 1, r[j])
        for (h, t1) in s.heads: s.head(h, t1, m, big)
        s.heads = []; s.kin(since); return n

    # ---- strands
    def wound(s, X, w, m, twist=.9, spread=.62, thin=.60, fold=(4, .20), k=.30, start=None, tag=0, close=(0., 0.), core=.60, foot=None, part=0.):
        """A limb as what it is: m strands wound round each other along X, whole radius w. twist: rad in 3 m; part: over the last so much of its length its strands leave it one by one, each to its own branch; close: the share of its length over which they draw together at its foot and its end. -> the strands' lines and radii"""
        rng = s.rng; since = len(s.C); X, w = even(X, .2, np.broadcast_to(np.asarray(w, float), (len(X),))); X = soften(X, w * 1.15); T, E, F = across(X); n = len(X); u = np.linspace(0, 1, n); out = []; a0 = np.arange(m) * 6.283 / m + rng.uniform(0, 6.28) if start is None else np.asarray(start); f = np.clip(rng.dirichlet(np.full(m, 5.)) * m, .35, 1.9); g = np.minimum(np.clip(u / close[0], 0, 1) if close[0] else 1, np.clip((1 - u) / close[1], 0, 1) if close[1] else 1) * np.ones(n); g = .35 + .65 * np.sin(g * math.pi / 2)
        for j in range(m): a = a0[j] + twist * u * n * .2 / 3 + .55 * wander(n, rng, 2.5, .2); rs = w * thin * f[j] ** .5 * (1 + .16 * wander(n, rng, 1.3, .2)); o = w * spread * g * (1 + .20 * wander(n, rng, 1.8, .2)); Y = X + (E * np.cos(a)[:, None] + F * np.sin(a)[:, None]) * o[:, None]; rs = rs * np.clip(1.6 * g - .6, .25, 1); Y, rs = foot(Y, rs, X[-1], w[-1]) if foot else (Y, rs); e_ = max(6, int(len(Y) * (1 - part * rng.random() ** 1.5))); Y, rs = Y[:e_], rs[:e_]; s.cord(Y, rs, k=k, fold=fold, tag=tag); out.append((Y, rs))
        q = w * (core + (.92 - core) * np.clip((1 - g) / .65, 0, 1)); e = n if close[1] else max(4, int(n * .95)); Y, rs = X[:e], (q * np.interp(u, [0, .75, 1], [1, 1, .62 if e < n else 1]))[:e]
        if foot: t = Y[-1] - Y[-2]; d = np.linspace(0, 1, 9)[1:, None]; Y = np.vstack([Y, Y[-1] + d * [t[0] * 2, -Y[-1][1] - .5, t[2] * 2]]); rs = np.r_[rs, rs[-1] * (1 + 1.6 * d[:, 0] ** 3)]      # and it too goes down into the sand (it hung there as a blunt stub), wider where it enters it (else it stood on it like a sawn-off pipe)
        s.cord(Y, rs, k=k, tag=tag); s.kin(since); return out      # (where they draw together they become one body; where they part, its middle thins out between them)
    def root(s, p, a, reach, r, split=True, tag=3, k=.34, bend=1., give=False, arch=0., far=False):
        """out over the sand from p towards a (radians): down in the flare of a buttress, then winding along the sand, parting once or twice, lower and thinner until the sand has it. give: only its line, for a strand that runs on into it; arch: m that it stands free of the sand on its way, where the current took the sand from under it; far: one of the great ones, that comes down from higher in a long slope and lies on the sand for most of its way"""
        rng = s.rng; n = max(8, int(reach / .2)); u = np.linspace(0, 1, n); st = reach / n; a = a + bend * (rng.choice([-1, 1]) * rng.uniform(.10, .45) * u ** 1.4 + (.20 * wander(n, rng, 1.7, st) if not far else .62 * np.minimum(3 * u, 1) * wander(n, rng, 3.0, st))); d = np.c_[np.cos(a), 0 * a, np.sin(a)] * st; X = np.array(p, float) + np.r_[np.zeros((1, 3)), np.cumsum(d[:-1], 0)]; w = r * ((1.30 - .78 * u ** .9) if far else (1 - .72 * u ** .9)) * (1 - (.82 if far else .55) * u ** 5)
        low = -(.10 if far else .35) * w - min(.62, .15 * reach) * u ** (4.5 if far else 2.2) + .16 * w * wander(n, rng, 1.3, st); lam = max(.55, .74 * p[1]) * (2.3 if far else 1.); g = s.ground(X[:, 0], X[:, 2]); ref = p[1] * .4 if p[1] < .35 else p[1] - .05; g = g + (ref - g[0]) * (1 if g[0] > ref else 0) * np.exp(-u * 3); low = low + g; low += arch * np.sin(np.pi * np.clip((u - .22) / .5, 0, 1)) ** 2; X[:, 1] = low + (p[1] - low[0]) * np.exp(-u * reach / lam); X[:, 1] -= (.55 * w * np.clip(wander(n, rng, 2.4, st), -.3, 1.2) * np.clip(4 * u - .8, 0, 1) if far else 0.); keep = max(4, int((X[:, 1] > g - .35 - w * .6).sum())); X, w = X[:keep], np.maximum(w[:keep], .045)
        if not give: s.cord(X, w, k=k, fold=(3, .18) if r > .3 else (0, 0.), tag=tag)
        if far and len(X) > 12:      # a great root is a rope, not a pipe: strands of its own wind along it and leave it one after another, each on its own way into the sand
            up = np.gradient(X, axis=0); up /= np.linalg.norm(up, axis=1)[:, None]; side = np.cross(up, [0, 1, 0]); side /= np.linalg.norm(side, axis=1)[:, None]; top = np.cross(side, up); m = len(X)
            for j, f in enumerate((.30, .46, .62, .80)):
                e = int(min(f + rng.uniform(-.07, .07), .97) * m); b0 = rng.integers(0, 3); e = min(max(e, b0 + 6), m); i = np.arange(b0, e); ph = rng.uniform(0, 6.283) + rng.choice([-1, 1]) * (i * st / rng.uniform(1.6, 2.6)); ph = np.pi / 2 + (np.abs((ph / np.pi) % 2 - 1) * 2 - 1) * 1.45; q = rng.uniform(.38, .56) * w[i] * np.interp(i, [b0, b0 + 6], [.6, 1]); o = (w[i] * .98 - q * .22)[:, None]; Q = X[i] + o * (np.cos(ph)[:, None] * side[i] + np.sin(ph)[:, None] * top[i])
                g_ = 1 if np.cos(ph[-1]) > 0 else -1; way = np.arctan2(side[e - 1] @ [0, 0, 1], side[e - 1] @ [1, 0, 0]); aw = np.arctan2(up[e - 1][2], up[e - 1][0]); turn = np.sign((way - aw + np.pi) % (2 * np.pi) - np.pi) * g_; Z, zw = s.root(Q[-1], aw + turn * rng.uniform(.25, .5), max(reach * (1 - f) * rng.uniform(.7, 1.1), 1.6), q[-1], give=True, split=True, tag=tag, bend=.8)
                Q = np.vstack([Q, Z[1:]]); q = np.r_[q, zw[1:]]; c = np.exp(-((np.arange(len(Q)) - e + b0) / 4.) ** 2)[:, None]
                for _ in range(12): Q[1:-1] += .45 * c[1:-1] * (Q[:-2] + Q[2:] - 2 * Q[1:-1])
                s.cord(soften(Q, q), q, k=.05, fold=(3, .22), tag=tag)
        if split and reach > 2.2:
            for f in ([.42, .66] if far else [.30, .58] if reach > 4.5 else [.42]):
                i = int(f * n)
                if i < len(X) - 3 and rng.random() < .65: s.root(X[i], a[i] + rng.choice([-1, 1]) * rng.uniform(.35, .65), reach * (1 - f) * rng.uniform(.9, 1.2), w[i] * .78, reach > 4 and f < .5, tag=tag)
        return X, w
    def tie(s, X, w, lines, k=.5, fold=(3, .18), tag=0):
        """a late strand along X that comes out of one of `lines` and goes into another: its two ends lie in the middle of what stands nearest"""
        A = np.vstack(lines); T = cKDTree(A); a, b = A[T.query(X[0])[1]], A[T.query(X[-1])[1]]; X = curve(np.vstack([a, X[2:-2:3], b]), .2); u = np.linspace(0, 1, len(X)); w = w * (1 + .2 * wander(len(X), s.rng, .9, .2)) * (.45 + .55 * np.sin(np.pi * u) ** .5); s.cord(soften(X, w), w, k=k, fold=fold, tag=tag)
    def prop(s, p, a, far, r, tag=3):
        """a root that left the trunk high up and stands free: the sand it once lay on is gone"""
        rng = s.rng; o = lambda d, y, e=0.: np.array(p, float) * [1, 0, 1] + V(math.cos(a + e) * d, y, math.sin(a + e) * d); X = crook(curve([V(*p) - [math.cos(a) * .5, -.9, math.sin(a) * .5], p, o(.9, p[1] + .05), o(far * .45, p[1] * .86, .05), o(far * .78, p[1] * .42, .12), o(far, .05, .16), o(far + .7, -.12, .18)]), rng, .14, 1.6); w = r * np.interp(np.linspace(0, 1, len(X)), [0, .3, .75, 1], [.8, 1., .82, .95]); s.cord(X, w, k=.4, fold=(3, .20), tag=tag)
        for g in (-1, 0, 1): s.root(X[-4], a + .16 + g * rng.uniform(.5, .8), rng.uniform(2.0, 3.4), r * (.8 if g == 0 else .62), tag=tag)

def ring(M, r, y, drift, twist, rng=None, noise=.5, doors=(), windows=(), R=None, top=None):
    """Strands coming down round a hollow: angles th[level, strand]. Each keeps its way, wanders, draws to a neighbour that runs close by, keeps out of doors and windows [(angle, y, half width m, half height m)],
    and near the sand is drawn into its bundle (drift: [(angle, share of the strands)])."""
    dy = -(y[1] - y[0]); th = np.zeros((len(y), M)); th[0] = np.sort(rng.uniform(0, 6.283, M)) if top is None else top; own = np.asarray(drift); ph = rng.uniform(0, 6.28, (M, 3)); wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
    for i in range(1, len(y)):
        a = th[i - 1]; Rr = R(y[i]); x = wr(a[:, None] - a[None]) * Rr; gap = np.abs(x) - .85 * (r[:, None] + r[None]); f = -np.sign(x) * (np.where((gap > 0) & (gap < .9), .55 * np.sin(np.pi * np.clip(gap / .9, 0, 1)), 0) + np.where(gap < -.25 * (r[:, None] + r[None]), -.55, 0)); np.fill_diagonal(f, 0); v = f.sum(1).clip(-.8, .8) + noise * (np.sin(1.1 * y[i] + ph[:, 0]) + .6 * np.sin(2.3 * y[i] + ph[:, 1])) * .5 - twist * Rr
        for da, dy_, hw, hh in list(doors) + list(windows):
            q = (y[i] - dy_) / hh; q = max(abs(q) - .35, 0) / .65 if y[i] > dy_ or dy_ > 1.8 else 0.
            if q < 1.6: need = hw * math.sqrt(max(1 - (q / 1.6) ** 2, 0)) + r; e = wr(a - da) * Rr; push = np.clip(need - np.abs(e), 0, 1.5); v += np.where(e >= 0, 1, -1) * push * 2.2
        k = np.clip((3.4 - y[i]) / 2.4, 0, 1); v += k * 1.2 * np.clip(wr(own - a) * Rr, -1.6, 1.6); th[i] = a + v * dy / Rr
    return th

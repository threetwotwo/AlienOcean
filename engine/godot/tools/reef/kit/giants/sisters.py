"""The Sisters: two giant coral trees that sprouted too close, leaned on one another and crossed (27 Dec 2026). One gate, two lives; from no side may they read as one tree and its copy.
The elder reached for the light: a tall rope of strands, wrung as she turned after the sun, open where they part; she would fall if long roots did not hold her from behind like stays; her crown is
wide flat terraces, blown to one side. The younger grew in her shade and carries her: a short broad bole on knees of roots, thick where the other lies on her; her crown is low round domes, and from
their rims hangs a veil of thin strands in locks, with a room behind it; where some of them reached the sand they became posts.
Ways: low through the gate, high through the window over the crossing, and in behind the curtain.
usage: sisters.py <out folder> [h=.05]      frame: x = the way they lean, y up, z = the way through the gate"""
import sys, os, json, time, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cords, settle
from grow import *
from scipy.spatial import cKDTree

STANDS = (33, 8, -21.23, 80); wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
ELDER = dict(axis=[(3.5, 10.6, .7), (2.3, 9.0, .95), (.5, 7.2, 1.15), (-1.5, 5.2, 1.15), (-3.3, 3.0, .85), (-4.2, 1.2, .5), (-4.5, -.35, .4)], w=[(0, .80), (.3, .98), (.55, 1.04), (.78, 1.14), (.92, 1.50), (1, 2.15)], bundles=7, thick=(.36, .52), twist=1.55, wander=.32, open=.94, crown=[
    dict(c=(7.6, 16.8, 1.6), R=5.0, thick=1.8, via=[(4.6, 12.2, .9), (6.2, 13.9, 1.5)], m=8, turn=.3, stretch=1.15), dict(c=(2.0, 14.2, -4.8), R=3.9, thick=1.2, via=[(3.4, 11.9, -.8), (2.8, 12.9, -2.9)], m=7, turn=1.1),
    dict(c=(13.8, 12.3, -2.4), R=4.1, thick=1.2, via=[(5.4, 11.5, .3), (8.4, 11.4, -.9), (11.6, 11.2, -1.7)], m=7, turn=.2, stretch=1.2), dict(c=(5.6, 12.6, 8.6), R=3.6, thick=1.1, via=[(4.2, 11.7, 2.3), (4.9, 12.0, 5.2)], m=6, turn=.8), dict(c=(16.6, 14.9, 4.4), R=2.8, thick=1.0, via=[(6.0, 12.0, 1.2), (10.0, 13.1, 2.4), (14.2, 14.2, 3.4)], m=5),
    dict(c=(-3.4, 14.0, 1.4), R=2.6, thick=1.0, via=[(3.0, 12.2, 1.1), (1.2, 13.2, 1.5), (-1.4, 13.1, 1.5)], m=4)])      # the last: one arm bends back over the gap and lies on her sister's crown: the window over the crossing
YOUNGER = dict(axis=[(-3.6, 8.3, -.8), (-1.9, 7.8, -1.15), (.4, 6.9, -1.4), (2.8, 5.1, -1.25), (4.3, 3.0, -.8), (4.9, 1.1, -.45), (5.0, -.35, -.4)], w=[(0, .92), (.25, 1.12), (.42, 1.36), (.65, 1.30), (.82, 1.55), (.93, 2.0), (1, 2.75)], bundles=8, thick=(.46, .72), twist=.42, wander=.5, open=.80, crown=[      # (her crown keeps off the small one at the end of the Grandmother's long limb, which lies at NEIGHBOUR)
    dict(c=(-8.2, 12.3, 1.2), R=4.6, thick=3.0, via=[(-5.2, 9.3, -.5), (-6.9, 10.6, .5)], m=8, turn=.5), dict(c=(-12.3, 9.0, 4.6), R=3.4, thick=2.3, via=[(-5.8, 8.9, .6), (-8.6, 8.5, 2.6), (-11.0, 7.9, 3.9)], m=7), dict(c=(-9.4, 14.2, -5.6), R=2.9, thick=1.7, via=[(-5.0, 9.7, -.9), (-6.6, 11.8, -2.6), (-8.2, 12.6, -4.4)], m=6), dict(c=(-8.4, 9.8, 7.6), R=2.9, thick=2.0, via=[(-5.6, 9.0, 1.2), (-7.4, 8.9, 4.8)], m=6)])
NEIGHBOUR = (V(-6.7, 7.8, -4.3), 4.7)
GATE, WINDOW = [(0, 1.5, -11), (0, 1.75, -5), (0, 1.95, 0), (0, 1.75, 5), (0, 1.5, 11)], [(-1.0, 9.6, -7), (-1.0, 9.7, 0), (-1.0, 9.6, 7)]
ROUTES = [[(5.3, 3.9, 11.4), (2.5, 3.2, 2.6), (.3, 3.1, -3.2), (-2.1, 2.9, -9.5)], [(2.5, 3.2, 2.6), (-.1, 3.1, -8.7)]]      # the level's own way comes through here, swum slowly and in a rush
CURTAIN = [(-4.2, 3.0, 9.5), (-7.6, 3.2, 4.2), (-9.2, 3.2, -1.5), (-10.0, 3.0, -9.0)]
WAYS = [(GATE, 1.9), (WINDOW, .95), (CURTAIN, 1.05), *((w, .95) for w in ROUTES)]      # what stays free, and how far from its middle

def upper(a, b): return np.vstack([np.linspace(p, q, 24) for p, q in zip(a, a[1:])]), b
def clear_of(P, more=0.): return np.min([cKDTree(X).query(P)[0] - r for X, r in (upper(*w) for w in WAYS)], axis=0) - more      # m of water left between a point and the edge of the nearest way
def open_ways(T, since=0):
    for X, r in (upper(*w) for w in WAYS):
        t = cKDTree(X)
        for c in T.C[since:]:
            d, i = t.query(c.P); push = np.clip(r + c.r - d, 0, .6)
            if push.max() > 0: w = push[:, None] * (c.P - X[i]) / (d[:, None] + 1e-6); w = np.apply_along_axis(lambda x: np.convolve(np.pad(x, 2, mode="edge"), [.1, .2, .4, .2, .1], "valid"), 0, w) if len(c.P) > 3 else w; c.P = c.P + w

def one(T, S, who, roots):
    """one of the two: bundles of strands wound down her leaning trunk, each fed by a limb of her crown and running out over the sand as a root of its own"""
    rng = T.rng; since = len(T.C); X = curve(S["axis"], .15); X = crook(X, rng, .16 if who else .10, 3.0); n = len(X); u = np.linspace(0, 1, n); w = np.interp(u, *np.array(S["w"]).T) * (1 + .06 * wander(n, rng, 2.2, .15)); _, E, F = across(X); M = S["bundles"]; f = rng.uniform(*S["thick"], M); a0 = np.cumsum(f) / f.sum() * 6.283 + rng.uniform(0, 6.28); foot = X[-1]; paths, limbs = [], []
    lines = [X + (E * np.cos(a)[:, None] + F * np.sin(a)[:, None]) * (S["open"] * w * (1 + .10 * wander(n, rng, 2., .15)) - .35 * f[j])[:, None] for j in range(M) for a in [a0[j] + S["twist"] * u * n * .15 / 3 + S["wander"] * wander(n, rng, 2.6, .15)]]
    for c in S["crown"]:      # a limb begins deep in the trunk, among the strands that feed it
        p = [X[int(.30 * n)], X[int(.14 * n)], X[0], *c["via"]]; end = V(*c["c"]) - [0, c["thick"] * .35 + 1.0, 0]; v = V(*c["via"][-1]); Y = crook(curve([*p, end - [0, .7, 0] + (v - end) * [.2, 0, .2], end]), rng, .20, 2.4); k = len(cloud(c["c"], c["R"], c["thick"], np.random.default_rng(3), GAP)[0]); q = np.linspace(0, 1, len(Y)); r = size(k) * np.interp(q, [0, .10, .30, 1], [.20, .52, .98, .82]) * (1 + .10 * wander(len(Y), rng, 1.5, .22)); paths.append((Y, r, k)); limbs.append(T.wound(Y, r, c["m"] + 7, twist=1.0 if not who else .6, close=(.12, 0.), thin=.36, spread=.82, k=.12, core=.52, part=.26))
    out_ = [unit(Y[int(.45 * len(Y))] - X[0]) for Y, _, _ in paths]; load = np.array([k for *_, k in paths], float); todo = load / load.sum() * M; to = {}
    for j in np.argsort([-max((L[0] - X[0]) @ o for o in out_) for L in lines]): s = [(lines[j][0] - X[0]) @ o + 1.2 * min(todo[i], 1) for i, o in enumerate(out_)]; to[j] = int(np.argmax(s)); todo[to[j]] -= 1
    def foot_of(a):
        def go(Y, q, mid, w_):
            d = Y[-1] - foot; b = math.atan2(d[2], d[0]); e = np.hypot(d[0], d[2]) / max(w[-1], .1); inner = e < .45; b = b + rng.normal(0, .12); reach, bend, arch = roots(b, q[-1], rng); Z, k = T.root(Y[-1], b, reach * (.45 if inner else 1.), q[-1], bend=bend, give=True, arch=arch, split=reach > 1.6, far=reach > 4.8 and not who); L = np.vstack([Y, Z[1:]]); k = np.r_[q, k[1:]]; m = len(Y); g = np.exp(-((np.arange(len(L)) - m) / 4.) ** 2)[:, None]
            for _ in range(14): L[1:-1] += .45 * g[1:-1] * (L[:-2] + L[2:] - 2 * L[1:-1])
            return L, k
        return go
    for j, L in enumerate(lines):
        P, r, _ = paths[to[j]]; i0 = int(rng.uniform(.34, .46) * len(P)); cut = int(rng.uniform(.10, .20) * n); L = L[cut:]; up = L[0]; side = unit(up - P[max(i0 - 5, 0)]); hook = P[i0] + side * r[i0] * .45; L = np.vstack([curve([P[min(i0 + 5, len(P) - 1)] + side * r[i0] * .3, hook, (up + hook) / 2 + side * .12, up, L[5]])[:-4], L[5:]]); q = np.linspace(0, 1, len(L))
        T.wound(L, f[j] * np.interp(q, [0, .22, .7, 1], [.50, .92, .98, 1.12]) * (1 + .09 * wander(len(L), rng, 1.8, .18)), int(round(8 + 13 * f[j] + rng.uniform(0, 3))), twist=rng.uniform(.7, 1.3) if not who else rng.uniform(.3, .8), spread=.88, thin=.27, fold=(3, .22), k=.10, core=.54, foot=foot_of(0))
    T.cord(X[int(.06 * n):], np.interp(u, [0, .3, .8, 1], [.35, .55 if who else .30, .70 if who else .34, .9 if who else .5])[int(.06 * n):] * (w / w.mean())[int(.06 * n):], k=.3, tag=0)      # her heart: the younger is solid, through the elder's rope one sees water
    for c, L in zip(S["crown"], limbs): T.crown_on(L, c["c"], c["R"], c["thick"], turn=c.get("turn", 0), stretch=c.get("stretch", 1), big=1. if who else .92)
    for Y, r, _ in paths:      # side branches with small crowns, so that no limb is a bare pipe with a ball at its end
        side = rng.choice([-1, 1]); long = np.linalg.norm(np.diff(Y, axis=0), axis=1).sum()
        for g in np.arange(.52, .92, 1.7 / long) + rng.uniform(-.02, .02):
            j = int(min(g, .93) * (len(Y) - 1)); t = unit(Y[min(j + 3, len(Y) - 1)] - Y[max(j - 3, 0)]); o = unit(np.cross(t, [0, 1, 0])) * side; side = -side; h, d, Rr = (rng.uniform(.5, 1.2), rng.uniform(1.2, 2.2), rng.uniform(.9, 1.6)) if not who else (rng.uniform(.6, 1.5), rng.uniform(.8, 1.6), rng.uniform(.7, 1.2)); q = Y[j] + [0, r[j] + h, 0] + o * (r[j] + d) + t * rng.uniform(.2, .9)
            if clear_of(q[None], Rr + .3)[0] < 0: continue
            w0 = size(11 * Rr ** 1.6); Z = crook(curve([Y[j] - t * .5, Y[j] + (o * .8 + [0, .35, 0]) * r[j], q - [0, h * .45, 0] - o * d * .15, q]), rng, .10); T.crown_on(T.wound(Z, w0 * np.interp(np.linspace(0, 1, len(Z)), [0, .3, 1], [1.5, 1.05, .9]), 3, twist=1.2, fold=(3, .15), k=.3), q + V(0, .5, 0), Rr, (.30 if not who else .7) * Rr, .62, big=.85)
    T.who.append((since, len(T.C), who)); T.trunk.append((X, w)); T.lines.append(lines); return paths

def veil(T, rng, many=7):
    """what hangs from the younger's domes: her veil. Thin soft strands in locks, as hair hangs and willow, each lock from neighbouring branch ends near the rim, long and short together, swept one way by the current; between two locks there is room to swim through.
    (First they hung evenly, each with small heads all along: strings of beads, and the big head at each end a bell pull.)"""
    a, b, _ = T.who[1]; B = [c for c in T.C[a:b] if c.tag == 1 and len(c.P) > 3]; P = np.array([c.P[-2] for c in B]); mid = np.array([c["c"] for c in YOUNGER["crown"]]); R = np.array([c["R"] for c in YOUNGER["crown"]]); d = np.linalg.norm(P[:, None, [0, 2]] - mid[None][:, :, [0, 2]], axis=2) / R; k = d.argmin(1); rim = d.min(1); ok = np.flatnonzero((rim > .50) & (rim < 1.04) & (P[:, 0] < -5.2)); since = len(T.C); got = 0; sand = lambda p: float(T.ground(p[0], p[2])[0]); locks = []
    for i in rng.permutation(ok):
        c = P[i]
        if len(locks) == many or any(np.hypot(*(c - q)[[0, 2]]) < 1.5 or (len(locks) > 2 and min(np.hypot(*(c - q)[[0, 2]]) for q in locks) > 3.4) for q in locks): continue
        near = ok[np.hypot(*(P[ok] - c)[:, [0, 2]].T) < .95]; near = near[np.argsort(np.linalg.norm(P[near] - c, axis=1))][:5]; full = c[1] - sand(c) - rng.uniform(.5, 3.4); s0 = len(T.C); hung = 0
        if full < 2.6: continue
        N_ = 90; share = np.c_[wander(N_, rng, 3.4, .12), wander(N_, rng, 3.4, .12)]      # the whole lock bends as one
        for m, t in enumerate(np.resize(near, max(len(near), 5)) if len(near) < 5 else near):
            p = P[t]; o = unit((p - mid[k[t]]) * [1, 0, 1]); L = full * (rng.uniform(.80, 1.) if m == 0 else rng.uniform(.38, .95)); n = max(int(L / .16), 10); u = np.linspace(0, 1, n); y = u * L; e = rng.uniform(0, 6.283)
            to = (c - p) * [1, 0, 1]; X = p + to * (.34 * step_(y / 2.2))[:, None] + o * (.34 * np.minimum(y, 1.) ** .7)[:, None] + V(math.cos(e), 0, math.sin(e)) * (.10 + .30 * step_((y - 2.) / max(L - 2., 1)))[:, None] * np.minimum(y, 1)[:, None] + V(.16, 0, .26) * (y / 6)[:, None] ** 1.8 * 2.2
            sh = np.stack([np.interp(y, np.arange(N_) * .12, share[:, q]) for q in (0, 1)], 1); X[:, [0, 2]] += sh * (.055 * y ** 1.1)[:, None] + np.c_[wander(n, rng, 1.5, .16), wander(n, rng, 1.5, .16)] * (.045 * np.minimum(y, 2))[:, None]; X[:, 1] = p[1] + .08 * np.sin(np.pi * np.minimum(y / .7, 1)) - y
            if clear_of(X, .18).min() < 0 or L < 1.6 or np.linalg.norm(X - NEIGHBOUR[0], axis=1).min() < NEIGHBOUR[1] + .2: continue
            w = np.interp(u, [0, .12, .8, 1], [.074, .056, .045, .042]) * (1 + .10 * wander(n, rng, .9, .16)); T.cord(X, w, k=.12, tag=3); T.ends.append((X[-1], .22)); hung += 1; g = rng.uniform(.6, 1.4)
            while g < L - .5:      # and here and there a short twig of its own that curls up to the light
                q = X[int(g / L * (n - 1))]; b_ = rng.uniform(0, 6.283); v = V(math.cos(b_), 0, math.sin(b_)); h = rng.uniform(.16, .42) * (1 - .4 * g / L); T.cord(curve([q, q + v * h * .5 - V(0, .03, 0), q + v * h * .8 + V(0, h * .35, 0), q + v * h * .85 + V(0, h * .8, 0)], .07), np.linspace(.046, .041, len(curve([q, q + v * h * .5 - V(0, .03, 0), q + v * h * .8 + V(0, h * .35, 0), q + v * h * .85 + V(0, h * .8, 0)], .07))), k=.25, tag=3); T.ends.append((q + v * h * .85 + V(0, h * .8, 0), .10)); g += rng.uniform(.6, 1.7)
        if hung: locks.append(c); got += hung; T.kin(s0)
    T.who.append((since, len(T.C), 1)); return dict(locks=len(locks), strands=got)
step_ = lambda x: (lambda t: t * t * (3 - 2 * t))(np.clip(x, 0, 1))

def props(T, rng):
    """where strands of the veil once reached the sand they took hold: they come from many places along her limb, draw together, wind round each other as the two sisters do, and part again before the sand. On these she carries her own crown.
    (First each was one round post: poles, or the legs of a bird.)"""
    since = len(T.C); out = []; a, b, _ = T.who[1]; L = np.vstack([c.P for c in T.C[a:b] if c.tag in (0, 1) and len(c.P) > 3]); L = L[L[:, 1] > 6.4]; t = cKDTree(L[:, [0, 2]])
    for top, foot, m, R in (((-10.8, 3.6), (-12.0, 5.4), 6, .30), ((-7.6, 5.6), (-8.2, 7.4), 5, .23)):
        g = float(T.ground(foot[0], foot[1])[0]); f = V(foot[0], g, foot[1]); ph = rng.uniform(0, 6.283); turn = rng.choice([-1, 1]) * rng.uniform(4.2, 5.4)
        for k in range(m):
            a = ph + k * 6.283 / m + rng.normal(0, .2); q = V(top[0], 0, top[1]) + V(math.cos(a), 0, math.sin(a)) * rng.uniform(.6, 1.7); near = t.query_ball_point(q[[0, 2]], .6); near = near if near else [t.query(q[[0, 2]])[1]]; p = L[near[int(np.argmin(L[near][:, 1]))]]; n = int((p[1] - g) / .18); u = np.linspace(0, 1, n); r = rng.uniform(.075, .135)
            wide = R * np.interp(u, [0, .30, .62, .82, 1], [2.2, 1.0, .85, 1.1, 2.9]); mid = V(top[0], 0, top[1]) + (f - V(top[0], g, top[1])) * step_(u)[:, None] + np.c_[wander(n, np.random.default_rng(int(foot[0] * -10)), 3.2, .18), 0 * u, wander(n, np.random.default_rng(int(foot[1] * 10)), 3.2, .18)] * (.22 * np.sin(np.pi * u))[:, None]; an = a + turn * np.clip(u - .12, 0, .8) + .30 * wander(n, rng, 2.0, .18)
            Y = np.c_[mid[:, 0] + np.cos(an) * wide, p[1] + (g - .15 - p[1]) * u, mid[:, 2] + np.sin(an) * wide]; e = step_(u / .24)[:, None]; Y = p * (1 - e) + Y * e; Y[:, 1] = p[1] + (g - .15 - p[1]) * u; Y = np.vstack([p + (p - Y[2]) * [.3, 0, .3] + [0, .25, 0], Y]); w = r * np.interp(np.linspace(0, 1, len(Y)), [0, .06, .2, .6, .9, 1], [1.9, 1.25, .95, .85, 1.1, 1.35]); T.cord(soften(Y, w), w, k=.22, fold=(3, .16), tag=3)
            d = Y[-1] - f; T.root(Y[-1] + [0, .30, 0], math.atan2(d[2], d[0]), rng.uniform(1.0, 2.0), r * 1.2, split=False)
        out.append(foot)
    T.who.append((since, len(T.C), 1)); return out

def sisters(seed=37, sand=True):
    T = Tree(seed); rng = T.rng; T.ground = sand_at(STANDS) if sand else T.ground; T.who, T.trunk, T.lines = [], [], []
    def stays(b, r, rng):      # away from her lean they run long and nearly straight, under tension; toward the gate they dive
        back = -math.cos(b); return (rng.uniform(5.0, 8.6) if back > .55 else rng.uniform(2.6, 4.4) if back > -.2 else rng.uniform(1.3, 2.1)), .35 if back > .55 else .8, rng.uniform(.25, .5) if back > .3 and rng.random() < .3 else 0.
    def knees(b, r, rng): inner = -math.cos(b); return (rng.uniform(1.3, 2.2) if inner > .5 else rng.uniform(2.6, 5.2)), 1.2, 0.
    p0 = one(T, ELDER, 0, stays); p1 = one(T, YOUNGER, 1, knees)
    since = len(T.C)
    for y, a, far, r in ((3.6, 2.66, 5.2, .22), (4.4, 3.42, 6.6, .25), (2.7, 3.92, 4.0, .17), (5.3, 3.02, 8.0, .20)):      # the stays that left the sand: it was carried off under them
        X, w = T.trunk[0]; i = int(np.argmin(np.abs(X[:, 1] - y))); d = V(math.cos(a), 0, math.sin(a)); p = X[i] + d * w[i] * .6; f = V(X[i][0] + d[0] * far, 0, X[i][2] + d[2] * far); f[1] = float(T.ground(f[0], f[2])[0]); Y = crook(curve([X[max(i - 20, 0)] + d * w[max(i - 20, 0)] * .38, X[max(i - 10, 0)] + d * w[max(i - 10, 0)] * .70, p + d * w[i] * .32, p + (f - p) * .32 + [0, .09 * y, 0], p + (f - p) * .66 + [0, .19 * y, 0], p + (f - p) * .90 + [0, .14 * y, 0], f + [0, .05, 0], f + d * .45 - [0, .6, 0]]), rng, .34, 2.3); T.wound(Y, r * np.interp(np.linspace(0, 1, len(Y)), [0, .10, .24, .6, .85, 1], [.30, .62, 1.0, .74, .85, 1.35]), 5, twist=1.9, spread=.86, thin=.50, k=.10, close=(.24, 0.), core=.42)      # (its strands began full and side by side ON the trunk: a sausage laid against it. They leave it from within, as one, and part on their way)
        for g in (-1, 1): T.root(f + [0, .30, 0], a + g * rng.uniform(.3, .8), rng.uniform(2.4, 3.8), r * .8)
    T.kin(since); T.who.append((since, len(T.C), 0))
    if os.environ.get("GIANT_GROUND"):      # the rock they stand on: roots that run to its edge and go down over it, on every side but the gate's
        A, B = T.trunk; feet = [X[np.argmin(X[:, 1])] for X, _ in (A, B)]
        for who in (0, 1):
            p, o = feet[who], feet[1 - who]; to = math.atan2((o - p)[2], (o - p)[0]); g_ = np.random.default_rng(61 + who); since = len(T.C); keep_rng, T.rng = T.rng, g_; w0 = [A, B][who][1][int(np.argmin([A, B][who][0][:, 1]))]
            for b in to + np.linspace(.95, 2 * math.pi - .95, 9 if who == 0 else 8) + g_.uniform(-.12, .12, 9 if who == 0 else 8): f = p * [1, 0, 1] + V(math.cos(b), 0, math.sin(b)) * (w0 * .8 + .2); f[1] = float(T.ground(f[0], f[2])[0]) + .40; T.grip(f, b, g_.uniform(8, 12.5), g_.uniform(.20, .33), drop=2.6)
            T.rng = keep_rng; T.kin(since); T.who.append((since, len(T.C), who))
    since = len(T.C); A, B = T.trunk
    for ya, yb, z, w, sag in ((4.9, 4.8, .0, .22, .45), (5.2, 4.9, -.5, .17, .40), (4.6, 5.1, .5, .15, .50), (5.4, 5.3, .25, .20, .20), (8.1, 7.6, -.1, .20, -.35), (8.6, 7.9, .35, .14, -.5)):      # woven across the top of the gate, and in the fork above the crossing: two bare trunks over a gap are a pair of legs
        a, b = (X[0][np.argmin(np.abs(X[0][:, 1] - y))] for X, y in ((A, ya), (B, yb))); u = np.linspace(0, 1, 22); Y = a + (b - a) * u[:, None]; Y[:, 1] += sag * np.sin(np.pi * u) + .05 * wander(22, rng, .8, .2); Y[:, 2] += z + .10 * wander(22, rng, .9, .2); T.tie(Y, w, T.lines[0] + T.lines[1])
    T.who.append((since, len(T.C), 1)); T.posts = props(T, rng); T.hung = veil(T, rng); open_ways(T); T.info = dict(veil=T.hung, cords=len(T.C)); return T

def who_of(T): w = np.full(len(T.C), -1, "i1"); [w.__setitem__(slice(a, b), k) for a, b, k in T.who]; return w
def homes(T):
    A, B = T.trunk; r = lambda p: [round(float(v), 2) for v in p]; i = np.unravel_index(np.argmin(np.linalg.norm(A[0][:, None] - B[0][None], axis=2)), (len(A[0]), len(B[0]))); x = (A[0][i[0]] + B[0][i[1]]) / 2
    return dict(gate=[0, 1.95, 0], crossing=r(x), window=[-1.0, 9.7, 0], line_of_light=[-1.6, 12, 0], curtain=[-9.2, 3.2, -1.5], crown_high=[8, 18.6, 1.8], crown_low=[-8, 14.4, -1.4], **({"niche": r(T.niche)} if hasattr(T, "niche") else {}))

def years(T, h=.10):
    """what the years left on them, read off the skin of a first coarse growing"""
    rng = np.random.default_rng(6); tags = np.array([c.tag for c in T.C]); P, F, N, W, _ = cords.skin(T.C, h, floor=-1.4); S = settle.Skin(P, N, W, tags); who = who_of(T)[W]; up = P[:, 1] - T.ground(P[:, 0], P[:, 2]); wood = np.isin(S.tag, (0, 3)); free = clear_of(P); holes = []; dist, near = zip(*[cKDTree(X).query(P) for X, _ in T.trunk]); x = np.array(homes(T)["crossing"])
    both = sum(np.abs(d - np.interp(near_, np.arange(len(w_)), w_)) for d, near_, (_, w_) in zip(dist, near, T.trunk)); w = (np.linalg.norm(P - x - [0, -.2, 1.2], axis=1) < 1.9) & (N[:, 2] > .05) & (S.join > .10) & wood      # where the one lies on the other (in the open bark of one of them it was an eye)
    if w.any(): i = np.flatnonzero(w)[np.argmin(both[w])]; n = unit(N[i] + V(0, 0, .8)); holes.append((P[i] + n * .25, P[i] - n * .42, .30, .24, .12)); T.niche = P[i] + n * .1      # the niche between them, where the pair of butterflyfish sleeps
    T.homes = homes(T); shun = [(p, r + .1) for X, r in (upper(*k) for k in WAYS[:2]) for p in X[::5] if abs(p[2]) < 3]
    def up_her(k): X, _ = T.trunk[k]; Xt = cKDTree(X); t = -np.gradient(X, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; return lambda p, n, turn: (lambda i: t[i] * 1.0 + V(0, .35, 0) + .60 * turn * np.cross(t[i], n))(Xt.query(p)[1])
    for k, many, thick, long in ((0, 4, (.060, .10), (5., 11.)), (1, 7, (.060, .105), (3.5, 8.5))): foot = T.trunk[k][0][-1]; r = np.hypot(P[:, 0] - foot[0], P[:, 2] - foot[2]); at = wood & (who == k) & (up > .03) & (up < .5) & (N[:, 1] > .05) & (r < T.trunk[k][1][-1] + 1.3) & (free > .25); print("climbers", k, at.sum()); settle.climbers(T, S, at.astype(float), many, rng, up_her(k), shun=shun, apart=.9, thick=thick, long=long, heads=.45, berth=1.0, forks=1)
    for k, turn, many in ((1, -1., 2), (0, -1., 1)):      # the clasp: each sends young strands over onto the other, and they wind round her as arms do, in the colour of the one they come from (as strands laid round a trunk they were straps, and square across the grain a stick: they climb as they wind)
        X, t = T.trunk[1 - k][0], cKDTree(T.trunk[1 - k][0]); g = -np.gradient(X, axis=0); g /= np.linalg.norm(g, axis=1)[:, None]; at = wood & (who == k) & (dist[1 - k] < T.trunk[1 - k][1].mean() + .85) & (np.linalg.norm(P - x, axis=1) < 3.0) & (free > .15); print("clasp", k, at.sum())
        settle.climbers(T, S, at.astype(float), many, rng, lambda p, n, side: (lambda i, q: unit(np.cross(g[i], q)) * turn - .40 * unit(q) + .85 * g[i])(t.query(p)[1], p - X[t.query(p)[1]]), shun=shun, apart=1.1, thick=(.065, .105), long=(5.0, 8.5), heads=.3, berth=.8, forks=0)
    settle.buds(T, S, (wood & (up > .8) & (up < 9) & (N[:, 1] > -.3) & (free > .4) & (who == 1)) * (.04 + S.join ** 1.5), 5, rng, many=(2, 4), big=(.16, .28)); settle.buds(T, S, (wood & (up > .8) & (up < 11) & (free > .4) & (who == 0)) * (.03 + S.join ** 1.5), 2, rng, many=(2, 3), big=(.15, .24))
    settle.shoots(T, S, (wood & (up > 1.4) & (N[:, 1] > .35) & (free > .8)) * (.3 + S.join) * np.where(who == 1, 1.2, .8), 15, rng); return holes, P, W

if __name__ == "__main__":
    out = sys.argv[1]; h = float(sys.argv[2]) if len(sys.argv) > 2 else .05; os.makedirs(out, exist_ok=True); t0 = time.time(); T = sisters(); n = len(T.C); say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True); say(T.info); holes, P0, W0 = years(T); open_ways(T, n); w = who_of(T); late = np.flatnonzero(w < 0); own = who_of(T)[:n]; w[late] = own[W0[cKDTree(P0).query(np.array([T.C[i].P[0] for i in late]))[1]]]
    say(len(T.C), "cords"); V_, F, N, W, S = cords.skin(T.C, h, holes=holes, floor=-3.8 if rock_at(STANDS) else -1.4, rock=rock_at(STANDS)); V_ = lip(no_scraps(cords.relax(V_, F, 6), F, STANDS), F, STANDS); say("skin", len(V_), len(F), "size", np.ptp(V_, 0).round(1)); json.dump(dict(homes=T.homes, info=T.info, ways=dict(zip(("gate", "window", "curtain", "her way", "her way in a rush"), WAYS))), open(os.path.join(out, "sisters.json"), "w"), indent=1)
    np.savez(os.path.join(out, "sisters.npz"), V=V_.astype("f4"), F=F.astype("i4"), N=N.astype("f4"), C=np.full((len(V_), 3), .5, "f4"), W=W.astype("i4"), S=S.astype("f4"), **cords.Strands(T.C).save(), tag_of=np.array([c.tag for c in T.C], "i1"), kin_of=np.array([c.kin for c in T.C], "i4"), who_of=w, stand=np.array(STANDS, "f4"), tips=np.array([np.r_[p, r] for p, r in T.ends], "f4"))

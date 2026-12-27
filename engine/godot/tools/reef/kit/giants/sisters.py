"""The Sisters: two giant coral trees that sprouted too close, leaned on one another and crossed (27 Dec 2026). One gate, two lives; from no side may they read as one tree and its copy.
The elder reached for the light: a tall rope of strands, wrung as she turned after the sun, open where they part; she would fall if long roots did not hold her from behind like stays; her crown is
wide flat terraces, blown to one side. The younger grew in her shade and carries her: a short broad bole on knees of roots, thick where the other lies on her; her crown is low round domes, and from
their rims hang long whips to just over the sand: a curtain with a room behind it.
Ways: low through the gate, high through the window over the crossing, and in behind the curtain.
usage: sisters.py <out folder> [h=.05]      frame: x = the way they lean, y up, z = the way through the gate"""
import sys, os, json, time, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cords, settle
from grow import *
from scipy.spatial import cKDTree

STANDS = (33, 8, -21.23, 80); wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
ELDER = dict(axis=[(3.5, 10.6, .7), (2.3, 9.0, .95), (.5, 7.2, 1.15), (-1.5, 5.2, 1.15), (-3.3, 3.0, .85), (-4.2, 1.2, .5), (-4.5, -.35, .4)], w=[(0, .80), (.3, .98), (.55, 1.04), (.8, 1.16), (1, 1.50)], bundles=7, thick=(.36, .52), twist=1.55, wander=.32, open=.94, crown=[
    dict(c=(8.0, 16.2, 1.8), R=5.7, thick=1.7, via=[(4.6, 12.2, .9), (6.2, 13.9, 1.5)], m=8, turn=.3, stretch=1.15), dict(c=(2.2, 14.7, -4.4), R=3.9, thick=1.2, via=[(3.4, 11.9, -.8), (2.8, 12.9, -2.9)], m=7, turn=1.1),
    dict(c=(13.6, 13.0, -2.0), R=4.1, thick=1.2, via=[(5.4, 11.5, .3), (8.4, 11.7, -.9), (11.6, 11.9, -1.5)], m=7, turn=.2, stretch=1.2), dict(c=(5.6, 13.2, 8.2), R=3.7, thick=1.1, via=[(4.2, 11.7, 2.3), (4.9, 12.0, 5.2)], m=6, turn=.8), dict(c=(16.4, 15.6, 3.8), R=2.9, thick=1.0, via=[(6.0, 12.0, 1.2), (10.0, 13.1, 2.4), (14.2, 14.2, 3.4)], m=5),
    dict(c=(-3.4, 14.0, 1.4), R=2.6, thick=1.0, via=[(3.0, 12.2, 1.1), (1.2, 13.2, 1.5), (-1.4, 13.1, 1.5)], m=4)])      # the last: one arm bends back over the gap and lies on her sister's crown: the window over the crossing
YOUNGER = dict(axis=[(-3.6, 8.3, -.8), (-1.9, 7.7, -1.15), (.2, 6.5, -1.4), (2.3, 4.7, -1.25), (3.8, 2.7, -.8), (4.4, 1.0, -.45), (4.5, -.35, -.4)], w=[(0, .92), (.25, 1.12), (.42, 1.42), (.65, 1.38), (.85, 1.72), (1, 2.15)], bundles=8, thick=(.46, .72), twist=.42, wander=.5, open=.80, crown=[
    dict(c=(-8.0, 11.0, -1.4), R=4.7, thick=3.2, via=[(-5.2, 9.2, -.9), (-6.8, 9.8, -1.2)], m=8, turn=.5), dict(c=(-12.8, 8.8, 2.2), R=3.7, thick=2.4, via=[(-5.8, 8.8, 0), (-8.8, 8.3, 1.0), (-11.4, 7.6, 1.9)], m=7), dict(c=(-7.2, 8.9, -7.4), R=3.4, thick=2.2, via=[(-4.8, 8.7, -2.6), (-6.2, 7.9, -5.2)], m=6), dict(c=(-5.4, 9.9, 5.6), R=3.3, thick=2.2, via=[(-4.6, 8.9, 1.4), (-5.2, 8.9, 3.7)], m=6)])
GATE, WINDOW = [(0, 1.5, -11), (0, 1.75, -5), (0, 1.95, 0), (0, 1.75, 5), (0, 1.5, 11)], [(-1.0, 9.6, -7), (-1.0, 9.7, 0), (-1.0, 9.6, 7)]
CURTAIN = [(-4.2, 3.0, 9.5), (-7.6, 3.2, 4.2), (-9.2, 3.2, -1.5), (-10.0, 3.0, -9.0)]
WAYS = [(GATE, 1.9), (WINDOW, .95), (CURTAIN, 1.05)]      # what stays free, and how far from its middle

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
        p = [X[int(.30 * n)], X[int(.14 * n)], X[0], *c["via"]]; end = V(*c["c"]) - [0, c["thick"] * .35 + 1.0, 0]; v = V(*c["via"][-1]); Y = crook(curve([*p, end - [0, .7, 0] + (v - end) * [.2, 0, .2], end]), rng, .20, 2.4); k = len(cloud(c["c"], c["R"], c["thick"], np.random.default_rng(3), GAP)[0]); q = np.linspace(0, 1, len(Y)); r = size(k) * np.interp(q, [0, .10, .30, 1], [.20, .52, .98, .82]) * (1 + .10 * wander(len(Y), rng, 1.5, .22)); paths.append((Y, r, k)); limbs.append(T.wound(Y, r, c["m"] + 3, twist=1.0 if not who else .6, close=(.12, 0.), thin=.44, spread=.78, k=.14, core=.52, part=.26))
    out_ = [unit(Y[int(.45 * len(Y))] - X[0]) for Y, _, _ in paths]; load = np.array([k for *_, k in paths], float); todo = load / load.sum() * M; to = {}
    for j in np.argsort([-max((L[0] - X[0]) @ o for o in out_) for L in lines]): s = [(lines[j][0] - X[0]) @ o + 1.2 * min(todo[i], 1) for i, o in enumerate(out_)]; to[j] = int(np.argmax(s)); todo[to[j]] -= 1
    def foot_of(a):
        def go(Y, q, mid, w_):
            d = Y[-1] - foot; b = math.atan2(d[2], d[0]); e = np.hypot(d[0], d[2]) / max(w[-1], .1); inner = e < .45; b = b + rng.normal(0, .12); reach, bend, arch = roots(b, q[-1], rng); Z, k = T.root(Y[-1], b, reach * (.45 if inner else 1.), q[-1], bend=bend, give=True, arch=arch, split=reach > 1.6); L = np.vstack([Y, Z[1:]]); k = np.r_[q, k[1:]]; m = len(Y); g = np.exp(-((np.arange(len(L)) - m) / 4.) ** 2)[:, None]
            for _ in range(14): L[1:-1] += .45 * g[1:-1] * (L[:-2] + L[2:] - 2 * L[1:-1])
            return L, k
        return go
    for j, L in enumerate(lines):
        P, r, _ = paths[to[j]]; i0 = int(rng.uniform(.34, .46) * len(P)); cut = int(rng.uniform(.10, .20) * n); L = L[cut:]; up = L[0]; side = unit(up - P[max(i0 - 5, 0)]); hook = P[i0] + side * r[i0] * .45; L = np.vstack([curve([P[min(i0 + 5, len(P) - 1)] + side * r[i0] * .3, hook, (up + hook) / 2 + side * .12, up, L[5]])[:-4], L[5:]]); q = np.linspace(0, 1, len(L))
        T.wound(L, f[j] * np.interp(q, [0, .22, .7, 1], [.50, .92, .98, 1.12]) * (1 + .09 * wander(len(L), rng, 1.8, .18)), int(round(5 + 9 * f[j] + rng.uniform(0, 3))), twist=rng.uniform(.7, 1.3) if not who else rng.uniform(.3, .8), spread=.84, thin=.35, fold=(3, .22), k=.12, core=.56, foot=foot_of(0))
    T.cord(X[int(.06 * n):], np.interp(u, [0, .3, .8, 1], [.35, .55 if who else .30, .70 if who else .34, .9 if who else .5])[int(.06 * n):] * (w / w.mean())[int(.06 * n):], k=.3, tag=0)      # her heart: the younger is solid, through the elder's rope one sees water
    for c, L in zip(S["crown"], limbs): T.crown_on(L, c["c"], c["R"], c["thick"], turn=c.get("turn", 0), stretch=c.get("stretch", 1), big=1. if who else .92)
    for Y, r, _ in paths:      # side branches with small crowns, so that no limb is a bare pipe with a ball at its end
        side = rng.choice([-1, 1]); long = np.linalg.norm(np.diff(Y, axis=0), axis=1).sum()
        for g in np.arange(.52, .92, 1.7 / long) + rng.uniform(-.02, .02):
            j = int(min(g, .93) * (len(Y) - 1)); t = unit(Y[min(j + 3, len(Y) - 1)] - Y[max(j - 3, 0)]); o = unit(np.cross(t, [0, 1, 0])) * side; side = -side; h, d, Rr = (rng.uniform(.5, 1.2), rng.uniform(1.2, 2.2), rng.uniform(.9, 1.6)) if not who else (rng.uniform(.6, 1.5), rng.uniform(.8, 1.6), rng.uniform(.7, 1.2)); q = Y[j] + [0, r[j] + h, 0] + o * (r[j] + d) + t * rng.uniform(.2, .9)
            if clear_of(q[None], Rr + .3)[0] < 0: continue
            w0 = size(11 * Rr ** 1.6); Z = crook(curve([Y[j] - t * .5, Y[j] + (o * .8 + [0, .35, 0]) * r[j], q - [0, h * .45, 0] - o * d * .15, q]), rng, .10); T.crown_on(T.wound(Z, w0 * np.interp(np.linspace(0, 1, len(Z)), [0, .3, 1], [1.5, 1.05, .9]), 3, twist=1.2, fold=(3, .15), k=.3), q + V(0, .5, 0), Rr, (.30 if not who else .7) * Rr, .62, big=.85)
    T.who.append((since, len(T.C), who)); T.trunk.append((X, w)); T.lines.append(lines); return paths

def round_(T, who, s0, a0, turn, w, off, rise=0.):
    """a strand that grew round her sister: out of its own trunk, over the other's back and in again"""
    X, r = T.trunk[1 - who]; _, E, F = across(X); n = 34; u = np.linspace(0, 1, n); i = np.clip((s0 + rise * (u - .5)) * (len(X) - 1), 0, len(X) - 1).astype(int); a = a0 + turn * u + .10 * wander(n, T.rng, 1.2, .2); Y = X[i] + (E[i] * np.cos(a)[:, None] + F[i] * np.sin(a)[:, None]) * (r[i] * off + .10 * np.sin(np.pi * u))[:, None]; since = len(T.C); T.tie(Y, w, T.lines[who]); T.kin(since); T.who.append((since, len(T.C), who))

def whips(T, many, rng):
    """what hangs from the younger's domes: long soft whips, each out of the end of a branch near the rim, a little swept by the current, a head at its tip and small ones along it; they end over the sand, and leave every way free"""
    a, b, _ = T.who[1]; B = [c for c in T.C[a:b] if c.tag == 1 and len(c.P) > 3]; P = np.array([c.P[-2] for c in B]); mid = np.array([c["c"] for c in YOUNGER["crown"]]); R = np.array([c["R"] for c in YOUNGER["crown"]]); d = np.linalg.norm(P[:, None, [0, 2]] - mid[None][:, :, [0, 2]], axis=2) / R; k = d.argmin(1); rim = d.min(1); ok = (rim > .52) & (rim < 1.02) & (P[:, 0] < -5.2); laid = []; since = len(T.C); got = 0; sand = lambda p: float(T.ground(p[0], p[2])[0])
    for i in rng.permutation(np.flatnonzero(ok)):
        p = P[i]; o = unit((p - mid[k[i]]) * [1, 0, 1])
        if any(np.hypot(*(p - q)[[0, 2]]) < .62 for q in laid): continue
        low = sand(p) + rng.choice([rng.uniform(.9, 2.0), rng.uniform(2.0, 4.6)], p=[.45, .55]); L = p[1] - low
        if L < 2.0: continue
        n = int(L / .22); u = np.linspace(0, 1, n); X = p + o * (.42 * np.minimum(u * L, 1.0) ** .7)[:, None] + V(.10, 0, .16) * (L * u ** 1.8)[:, None] + np.c_[wander(n, rng, 2.4, .22), 0 * u, wander(n, rng, 2.4, .22)] * (.05 * L * u ** .8)[:, None]; X[:, 1] = p[1] + .10 * np.sin(np.pi * np.minimum(u * L / .8, 1)) - L * u
        if clear_of(X, .22).min() < 0: continue
        laid.append(p); s0 = len(T.C); r = .085 * (1 - .38 * u) * (1 + .10 * wander(n, rng, .8, .22)); T.cord(X, r, k=.5, tag=1); got += 1
        for m in range(3, n - 2, 2):      # heads along it, opposite each other by turns, smaller and closer toward its tip
            if rng.random() < .22: continue
            b_ = 2.4 * m + rng.uniform(-.5, .5); v = V(math.cos(b_), -.35, math.sin(b_)); s = rng.uniform(.10, .20) * (1 - .3 * u[m]); T.cord(np.array([X[m], X[m] + v * s * .6, X[m] + v * s + V(0, -.03, 0)]), np.array([r[m] * .8, .045, .042]), k=.4, tag=1); c = X[m] + v * s; T.C.append(ball(c, rng.uniform(.062, .098), .3, 2)); T.ends.append((c + v * .06, .11))
        T.head(X, unit(X[-1] - X[-3] + V(0, -.4, 0)), X[-1] + V(0, 2, 0), rng.uniform(.55, .85)); T.kin(s0)
    T.who.append((since, len(T.C), 1)); return got

def sisters(seed=37, sand=True):
    T = Tree(seed); rng = T.rng; T.ground = sand_at(STANDS) if sand else T.ground; T.who, T.trunk, T.lines = [], [], []
    def stays(b, r, rng):      # away from her lean they run long and nearly straight, under tension; toward the gate they dive
        back = -math.cos(b); return (rng.uniform(5.0, 8.6) if back > .55 else rng.uniform(2.6, 4.4) if back > -.2 else rng.uniform(1.3, 2.1)), .35 if back > .55 else .8, rng.uniform(.25, .5) if back > .3 and rng.random() < .3 else 0.
    def knees(b, r, rng): inner = -math.cos(b); return (rng.uniform(1.3, 2.2) if inner > .5 else rng.uniform(2.6, 5.2)), 1.2, 0.
    p0 = one(T, ELDER, 0, stays); p1 = one(T, YOUNGER, 1, knees)
    since = len(T.C)
    for y, a, far, r in ((3.6, 2.72, 5.6, .24), (4.4, 3.42, 7.0, .27), (2.9, 3.86, 4.6, .20), (5.3, 3.05, 8.2, .22)):      # the stays that left the sand: it was carried off under them
        X, w = T.trunk[0]; i = int(np.argmin(np.abs(X[:, 1] - y))); d = V(math.cos(a), 0, math.sin(a)); p = X[i] + d * w[i] * .6; f = V(X[i][0] + d[0] * far, 0, X[i][2] + d[2] * far); f[1] = float(T.ground(f[0], f[2])[0]); Y = crook(curve([X[max(i - 9, 0)] + d * w[i] * .3, p, p + (f - p) * .30 + [0, .10, 0], p + (f - p) * .66 + [0, -.05, 0], f + [0, .05, 0], f + d * .8 - [0, .35, 0]]), rng, .10, 2.2); T.wound(Y, r * np.interp(np.linspace(0, 1, len(Y)), [0, .12, .8, 1], [.7, 1., .95, 1.25]), 3, twist=1.6, spread=.66, thin=.62, k=.3, core=.5)
        for g in (-1, 1): T.root(f + [0, .12, 0], a + g * rng.uniform(.4, .9), rng.uniform(1.4, 2.6), r * .7)
    T.kin(since); T.who.append((since, len(T.C), 0))
    for q in ((0, .40, .2, 3.6, .24, 1.02, .05), (0, .47, 2.2, 3.9, .19, 1.06, -.07), (0, .33, 4.4, 3.2, .15, 1.04, .08), (1, .50, .6, 3.7, .26, 1.03, -.05), (1, .43, 2.9, 3.4, .18, 1.08, .07), (1, .58, 4.6, 3.0, .15, 1.04, .04)): round_(T, *q)      # the clasp
    since = len(T.C); A, B = T.trunk
    for ya, yb, z, w, sag in ((4.1, 3.9, .0, .22, .75), (4.7, 4.2, -.5, .17, .62), (3.7, 4.6, .5, .15, .70), (4.9, 4.9, .25, .20, .35), (8.1, 7.6, -.1, .20, -.35), (8.6, 7.9, .35, .14, -.5)):      # woven across the top of the gate, and in the fork above the crossing: two bare trunks over a gap are a pair of legs
        a, b = (X[0][np.argmin(np.abs(X[0][:, 1] - y))] for X, y in ((A, ya), (B, yb))); u = np.linspace(0, 1, 22); Y = a + (b - a) * u[:, None]; Y[:, 1] += sag * np.sin(np.pi * u) + .05 * wander(22, rng, .8, .2); Y[:, 2] += z + .10 * wander(22, rng, .9, .2); T.tie(Y, w, T.lines[0] + T.lines[1])
    T.who.append((since, len(T.C), 1)); T.hung = whips(T, 46, rng); open_ways(T); T.info = dict(whips=T.hung, cords=len(T.C)); return T

def who_of(T): w = np.full(len(T.C), -1, "i1"); [w.__setitem__(slice(a, b), k) for a, b, k in T.who]; return w
def homes(T):
    A, B = T.trunk; r = lambda p: [round(float(v), 2) for v in p]; i = np.unravel_index(np.argmin(np.linalg.norm(A[0][:, None] - B[0][None], axis=2)), (len(A[0]), len(B[0]))); x = (A[0][i[0]] + B[0][i[1]]) / 2
    return dict(gate=[0, 1.95, 0], crossing=r(x), window=[-1.0, 9.7, 0], line_of_light=[-1.6, 12, 0], curtain=[-9.2, 3.2, -1.5], crown_high=[8, 18.6, 1.8], crown_low=[-8, 14.4, -1.4], **({"niche": r(T.niche)} if hasattr(T, "niche") else {}))

def years(T, h=.10):
    """what the years left on them, read off the skin of a first coarse growing"""
    rng = np.random.default_rng(6); tags = np.array([c.tag for c in T.C]); P, F, N, W, _ = cords.skin(T.C, h, floor=-1.4); S = settle.Skin(P, N, W, tags); who = who_of(T)[W]; up = P[:, 1] - T.ground(P[:, 0], P[:, 2]); wood = np.isin(S.tag, (0, 3)); free = clear_of(P); holes = []; dist, near = zip(*[cKDTree(X).query(P) for X, _ in T.trunk]); x = np.array(homes(T)["crossing"])
    w = (np.linalg.norm(P - x - [0, -.2, 1.5], axis=1) < 1.1) & (N[:, 2] > .15) & (S.join > .15) & wood
    if w.any(): i = np.flatnonzero(w)[np.argmax(S.join[w])]; n = unit(N[i] + V(0, 0, .8)); holes.append((P[i] + n * .25, P[i] - n * .42, .30, .24, .12)); T.niche = P[i] + n * .1      # the niche between them, where the pair of butterflyfish sleeps
    T.homes = homes(T); shun = [(p, r + .1) for X, r in (upper(*k) for k in WAYS[:2]) for p in X[::5] if abs(p[2]) < 3]
    def up_her(k): X, _ = T.trunk[k]; Xt = cKDTree(X); t = -np.gradient(X, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; return lambda p, n, turn: (lambda i: t[i] * 1.0 + V(0, .35, 0) + .60 * turn * np.cross(t[i], n))(Xt.query(p)[1])
    for k, many, thick, long in ((0, 17, (.07, .14), (6., 12.5)), (1, 24, (.075, .18), (3.5, 8.5))): foot = T.trunk[k][0][-1]; r = np.hypot(P[:, 0] - foot[0], P[:, 2] - foot[2]); at = wood & (who == k) & (up > .03) & (up < .5) & (N[:, 1] > .05) & (r < T.trunk[k][1][-1] + 1.3) & (free > .25); print("climbers", k, at.sum()); settle.climbers(T, S, at.astype(float), many, rng, up_her(k), shun=shun, apart=.75, thick=thick, long=long)
    settle.buds(T, S, (wood & (up > .25) & (up < 9) & (N[:, 1] > -.3) & (free > .4) & (who == 1)) * (.04 + S.join ** 1.5), 26, rng, big=(.22, .42)); settle.buds(T, S, (wood & (up > .25) & (up < 11) & (free > .4) & (who == 0)) * (.03 + S.join ** 1.5), 11, rng, big=(.18, .30))
    settle.shoots(T, S, (wood & (up > 1.4) & (N[:, 1] > .35) & (free > .8)) * (.3 + S.join) * np.where(who == 1, 1.6, .7), 34, rng); return holes, P, W

if __name__ == "__main__":
    out = sys.argv[1]; h = float(sys.argv[2]) if len(sys.argv) > 2 else .05; os.makedirs(out, exist_ok=True); t0 = time.time(); T = sisters(); n = len(T.C); say = lambda *a: print(round(time.time() - t0, 1), *a, flush=True); say(T.info); holes, P0, W0 = years(T); open_ways(T, n); w = who_of(T); late = np.flatnonzero(w < 0); own = who_of(T)[:n]; w[late] = own[W0[cKDTree(P0).query(np.array([T.C[i].P[0] for i in late]))[1]]]
    say(len(T.C), "cords"); V_, F, N, W, S = cords.skin(T.C, h, holes=holes, floor=-1.4); V_ = cords.relax(V_, F); say("skin", len(V_), len(F), "size", np.ptp(V_, 0).round(1)); json.dump(dict(homes=T.homes, info=T.info), open(os.path.join(out, "sisters.json"), "w"), indent=1)
    np.savez(os.path.join(out, "sisters.npz"), V=V_.astype("f4"), F=F.astype("i4"), N=N.astype("f4"), C=np.full((len(V_), 3), .5, "f4"), W=W.astype("i4"), S=S.astype("f4"), **cords.Strands(T.C).save(), tag_of=np.array([c.tag for c in T.C], "i1"), kin_of=np.array([c.kin for c in T.C], "i4"), who_of=w, stand=np.array(STANDS, "f4"), tips=np.array([np.r_[p, r] for p, r in T.ends], "f4"))

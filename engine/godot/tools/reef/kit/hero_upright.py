#!/usr/bin/env python3
"""hero_upright.py 0.3.0 (hero corals thread, 26 and 27 Dec 2026): four tall corals of clearly different build. Gary, 26 Dec: "See in which ways you can lessen the copy and paste look. Complexity and grouping and
verticality etc". Three round thickets of one build made up two thirds of the garden's lilac, so any two neighbours had the same outline whatever their turn and size. Each shape here follows a growth of its own:
  g  antler   few long arms, wide apart, that fork seldom and reach to one side (Acropora on open sand, in still water)      h  tower   one leaning column with side arms all round, long below, short above (Acropora loripes, Seriatopora towers)
  i  shelves  a bare stem that opens into three level shelves of arms grown together, each out to another side (Acropora clathrata)      j  worn   an old crown, one half alive and tall, the other broken off to stubs, with young shoots and the fallen arm at its foot
  k  mound    a broad crown of many arms, higher on one side      l  hill  a tall leaning one      m  bank  a long low one, open in the middle      = the LARGE finger bushes, 1.4 to 1.8 m, that replace small thickets laid over 2.2 times their size (their
     arms came out as thick six-sided posts). They grow as the small ones do (hero_staghorn.grow: all shoots at once, each stops where a neighbour stands), with the small ones' arms: a larger bush has more arms, not thicker ones
Arms are as thick as a thicket's (1.3 times shape e of hero_staghorn.py, the size most stand at), so a tall one is more coral and not a small one blown up. Stand them at .8 to 1.2 times their size.
usage: hero_upright.py <out dir> <version> [g_lilac ...]      -> kf_thicket_<shape>_<paint>_<version>.glb and four coarser levels      (option --grey: the bare forms only, as .npz)
"""
import os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, hero_staghorn as H, coral_wear as CW, kit_export as X, hero_export as HE, hero_far as HF
from calm_tips import calm

ST = .014      # one step of growth
UP = np.array([0, 1.0, 0])
WAYS = {**H.WAYS, "violet": ("#5a3684", "#a27dcc", "#dfc4ee"), "bluebell": ("#5b4ba8", "#8b78d6", "#beaef0"), "orchid": ("#9c66c4", "#c692d8", "#e8c2e8"), "teal": ("#236a70", "#3c9f98", "#a4dccb")}      # bluebell as the garden's lead dyed the staghorns of the same hill, 26 Dec
FAR = {3: (4, .030, 1.0), 4: (3, .055, .88), "crown": {3: (4, .050, .88), 4: (3, .11, .66)}}      # the two farthest levels: sides of an arm, how far its line may be straightened (m), share of the arms kept
BUMPS = {"g": .0215}      # metres between the small cups on its arms: at 4 m against open water the smooth antler looked too clean (a judge and the garden's threads, 26 Dec)
SEED = {"g": 5, "h": 9, "i": 4, "j": 12, "k": 3, "l": 5, "m": 8}
TRIS = (12000, 6000, 2000, 0, 0)      # of the skin itself; then far()
CROWN = {"k": dict(W=.92, D=.84, H=.98, stems=17, flat=1.0, bud=.083, room=.076, seed=27, clear=.45, keep=.06, free=.20, first=.16, lift=.6, lobe=.12, base=.17),
         "l": dict(W=.74, D=.70, H=1.34, stems=12, flat=1.0, bud=.083, room=.076, seed=58, clear=.35, keep=.06, free=.22, first=.18, lift=.4, lobe=.16, base=.08),
         "m": dict(W=1.25, D=.82, H=.78, stems=19, flat=1.12, bud=.083, room=.076, seed=20, clear=.45, keep=.06, free=.20, first=.16, lift=.6, lobe=.14, base=.19)}
LEAN = {"k": (.12, .05), "l": (.24, -.08), "m": (-.06, .10)}      # how far the crown leans for each metre of height
FINE = {"g": (24000, 9000, 2400, 0, 0), **{k: (36000, 12000, 3400, 0, 0) for k in CROWN}}      # bumps, and three times the arms, need them


class Colony:
    """Shoots that grow one after another and stop where another arm already stands."""
    def __init__(self, seed): self.g = np.random.default_rng(seed); self.S = []
    def arm(self, p, d, L, r0, r1, lift=.05, forks=(), par=-1, room=.075, free=.10, dead=0.):      # forks: (share of the length, angle, share of the length it gets, side)
        g = self.g; P = [np.array(p, float)]; d = K.unit(np.array(d, float)); w = g.normal(size=3); ph = g.uniform(0, 6.28); me = len(self.S); old = [(q["P"], j) for j, q in enumerate(self.S) if j != par]; T = cKDTree(np.concatenate([q for q, _ in old])) if old else None
        for i in range(int(L / ST)):
            d = K.unit(d + UP * lift * (1 - d[1]) + .035 * np.sin(i * ST * 13 + ph) * K.unit(w)); q = P[-1] + d * ST
            if T is not None and i * ST > free and T.query(q)[0] < room: break
            P.append(q)
        P = np.array(P); n = len(P); self.S.append(dict(P=P, r=np.linspace(r0, r1, n) ** 1.0, par=par, dead=dead, end=n * ST > .8 * L))
        for at, ang, share, side in forks:
            i = min(int(at * n), n - 2)
            if i < 3: continue
            t = K.unit(P[i] - P[i - 3]); u = K.unit(np.cross(t, UP) + 1e-6); v = np.cross(t, u); o = u * np.cos(side) + v * np.sin(side); a = np.radians(ang); r = self.S[me]["r"][i]
            yield_ = (P[i], t * np.cos(a) + o * np.sin(a), L * share, r * .94, max(r1, r * .62)); self.todo.append((yield_, me))
        return me
    todo = []


def side(a): return np.array([np.cos(a), 0, np.sin(a)])


def antler(c):
    g = c.g; c.todo = []; way = .6      # the side it reaches to; every fork has a strong arm and a weak one, so no two ends stand like a pair of ears
    m = c.arm([0, -.05, 0], UP + side(way) * .18, .24, .082, .066, lift=0.); top = c.S[m]["P"][-3]      # all stand on one short stock: arms that left the ground each for itself were cut apart by any rounded stone
    for a, L, e, r, y in ((way - .15, 1.22, 38, .056, 0), (way + 1.45, .88, 50, .048, 0), (way - 1.5, .94, 56, .050, .02), (way + 2.9, .58, 42, .045, .01), (way + .6, .60, 66, .042, .05)):
        o = side(a); e = np.radians(e); c.arm(top - UP * y, o * np.sin(e) + UP * np.cos(e), L, r, .022, lift=.028, par=m, forks=[(.26, 58, .42, g.uniform(-.8, .8)), (.44, 48, .62, np.pi + g.uniform(-.8, .8)), (.68, 52, .24, g.uniform(-.8, .8)), (.84, 44, .20, np.pi + g.uniform(-1, 1))], room=.105, free=.2)
    first = list(c.todo); c.todo = []
    for (p, d, L, r0, r1), par in first: c.arm(p, d, L, r0, .021, lift=.050, forks=[(.38, 50, .42, g.uniform(0, 6.28)), (.70, 46, .30, g.uniform(0, 6.28))] if L > .38 else [], par=par, room=.085, free=.11)
    for (p, d, L, r0, r1), par in list(c.todo): c.arm(p, d, L, min(r0, .034), .021, lift=.05, par=par, room=.070, free=.08)


def tower(c):
    g = c.g; c.todo = []; lean = np.array([.34, 0, .12]); m = c.arm([0, -.03, 0], UP + lean * 1.1, 1.30, .100, .040, lift=.010); P = c.S[m]["P"]; n = len(P); y = .12
    c.arm(P[int(.55 * n)], UP - lean * .9, .62, .056, .030, lift=.05, par=m, room=.07, free=.15); two = len(c.S) - 1      # a second, lower head
    def dress(j, y, far, near, a=.4):
        P = c.S[j]["P"]; n = len(P)
        while y < .97:
            i = int(y * n); a += 2.4 + g.uniform(-.5, .5); o = side(a); r = c.S[j]["r"][i]; y += g.uniform(.022, .060)
            if g.random() < .16: continue      # here one broke off or never came
            long = (far * (1 - y) + near) * g.uniform(.55, 1.35) * (1.25 if o @ lean > 0 else .75); e = np.radians(80 - 40 * y + g.uniform(-9, 9))
            c.arm(P[i], o * np.sin(e) + UP * np.cos(e), long + r, min(.042, r * .8), .023, lift=.095, par=j, room=.056, free=r + .03, forks=[(.50, 52, .55, g.uniform(-.9, .9)), (.72, 46, .35, np.pi + g.uniform(-.9, .9))] if long > .24 else [])
    dress(m, y, .46, .09); dress(two, .25, .16, .08, 2.)
    for (p, d, L, r0, r1), par in list(c.todo): c.arm(p, d, L, r0, .022, lift=.09, par=par, room=.052, free=.06)


def shelves(c):
    g = c.g; m = c.arm([0, -.03, 0], [.34, 1, -.16], .60, .100, .064, lift=.02); P = c.S[m]["P"]; c.floor = []
    for y, a0, R, wide, fall in ((.26, 2.6, .66, 1.15, .02), (.58, -.45, .70, 1.05, .10), (.97, 1.5, .50, 2.5, .16)):      # height on the stem, the side it grows to, how far, how wide it opens (half angle), how steeply it climbs
        i0 = min(int(y * len(P)), len(P) - 1); q0 = P[i0] - UP * .10 * (y < .9); k = int(2 * wide * R / .098); mids = []; ph = g.uniform(0, 6.28)
        for i in range(k + 1):
            u = 2 * i / k - 1; a = a0 + wide * u + g.uniform(-.05, .05); o = side(a); L = R * (1 - .42 * abs(u) ** 2.5) * (1 + .13 * np.sin(5 * a + ph)) * g.uniform(.93, 1.07); X = np.linspace(0, 1, int(L / ST))
            Q = q0 + o * (X * L)[:, None] + UP * (.115 * (1 - np.exp(-X * 5)) + fall * L * X + .03 * np.sin(3 * a + ph) * X)[:, None]      # leaves the stem upward like a vault, then runs out level
            c.S.append(dict(P=Q, r=np.interp(X, [0, .35, 1], [.052, .030, .021]), par=m, dead=0., end=True)); mids.append(Q)
            for s in np.arange(.40, .97, .13):
                if g.random() < .85 and s * L > .15: b = Q[int(s * (len(Q) - 1))] + side(a + 1.57) * g.uniform(-.03, .03); c.arm(b, o * (.2 + .6 * s) + UP + .22 * g.normal(size=3), g.uniform(.045, .085) * (1.25 - .4 * s), .022, .019, lift=.05, par=len(c.S) - 1, room=.0)
        c.floor.append(mids)


def worn(c):
    g = c.g; c.todo = []
    for k in range(8):      # the living half: tall and close
        a = -1.3 + 2.6 * k / 7 + g.uniform(-.12, .12); o = side(a); e = np.radians((14, 44)[k % 2] + g.uniform(-4, 8)); s = (.06, .16)[k % 2]
        c.arm(o * s + [0, -.03, 0], o * np.sin(e) + UP * np.cos(e), g.uniform(.80, 1.12) if k % 2 == 0 else g.uniform(.50, .74), .056, .023, lift=.04, forks=[(.34, 52, .42, g.uniform(-.9, .9)), (.54, 46, .46, np.pi + g.uniform(-.9, .9)), (.76, 44, .26, g.uniform(-.9, .9))], room=.074, free=.18)
    for (p, d, L, r0, r1), par in list(c.todo): c.arm(p, d, L, r0, .022, lift=.07, par=par, room=.064, free=.08)
    for k in range(7):      # the other half: stubs snapped off low, one still tall, and young shoots out of their living feet
        a = np.pi + (-1.25 + 2.5 * k / 6) + g.uniform(-.15, .15); o = side(a); s = (.10, .25)[k % 2]; e = np.radians(g.uniform(24, 56)); L = (.10, .16, .13, .40, .11, .18, .12)[k]
        j = c.arm(o * s + [0, -.03, 0], o * np.sin(e) + UP * np.cos(e), L, .056, .046, lift=.02, room=.05, dead=1.)
        if k in (1, 4, 6): P = c.S[j]["P"]; c.arm(P[len(P) // 3], o + UP * .9, g.uniform(.15, .26), .025, .020, lift=.07, par=j, room=.03, forks=[(.55, 48, .5, 0.)])
    n0 = len(c.S); a = np.pi - .35; o = side(a); t = side(a + 1.35); j = c.arm(o * .27 + [0, .012, 0], t + o * .55 - UP * .05, .56, .046, .026, lift=0., room=0., dead=1.); P = c.S[j]["P"]      # the arm that fell, lying where it came down
    for i, s in ((10, 1), (21, -1), (30, 1)): c.arm(P[i], t * .75 + o * s * .8 + UP * .22, .20 - .03 * (i > 20), .034, .022, lift=.0, par=j, room=0., dead=1.)


def bumps(S, SH, RR, gap, g):      # every arm carries small cups all round, larger and closer toward its growing end; the end itself is a cluster of them; a few buds that never became arms stand on the long ones. The lines of the arms stay, so the outline does
    for s, r in zip(SH, RR):
        P = s["P"]; n = len(P); L = n * ST
        if s["dead"] or n < 6: continue
        y = .10 if s["par"] < 0 else .035
        while y < L - .004:
            i = min(int(y / ST), n - 2); t = K.unit(P[i + 1] - P[max(i - 1, 0)]); u = K.unit(np.cross(t, UP) + 1e-6); v = np.cross(t, u); near = np.clip(1 - (L - y) / .30, 0, 1); k = max(int(2 * np.pi * r[i] / gap * (.62 + .25 * near)), 3); a0 = g.uniform(0, 6.28)
            for j in range(k):
                if g.random() < .22 - .15 * near: continue
                a = a0 + 6.28 * j / k + g.uniform(-.35, .35); o = u * np.cos(a) + v * np.sin(a); q = P[i] + t * g.uniform(-.4, .4) * gap; c = g.uniform(.0062, .0090) * (1 + .25 * near); S.cone(q + o * (r[i] - .3 * c), q + o * (r[i] + .42 * c) + t * c * .9, c, c * .82, .0035)
            y += gap * g.uniform(.80, 1.15) * (1 - .15 * near)
        t = K.unit(P[-1] - P[-4]); u = K.unit(np.cross(t, UP) + 1e-6); v = np.cross(t, u)
        for j in range(4): a = 1.57 * j + g.uniform(-.5, .5); o = u * np.cos(a) + v * np.sin(a); c = r[-1] * g.uniform(.40, .58); S.cone(P[-1] + o * r[-1] * .45, P[-1] + o * r[-1] * .62 + t * r[-1] * g.uniform(.15, 1.05), c, c * .85, .005)      # an uneven end
    for j in [j for j, s in enumerate(SH) if len(s["P"]) * ST > .55 and not s["dead"]][1:4]:      # short side knobs
        P, r = SH[j]["P"], RR[j]; i = int(len(P) * g.uniform(.30, .62)); t = K.unit(P[i + 1] - P[i - 1]); o = K.unit(np.cross(t, g.normal(size=3))); o = K.unit(o + UP * .3 + t * .4); L = g.uniform(.080, .125); S.cone(P[i] + o * r[i] * .6, P[i] + o * (r[i] + L), .021, .017, .010)


def crown(shape):
    def f(c):
        S, st = H.grow(**CROWN[shape]); A = H.age(S, st); g = c.g; lx, lz = LEAN[shape]; side_ = g.uniform(0, 6.28); hurt = set()
        for j, (s, a) in enumerate(zip(S, A)):
            P = s["P"] + np.c_[lx * np.maximum(s["P"][:, 1], 0) ** 1.3, 0 * a, lz * np.maximum(s["P"][:, 1], 0) ** 1.3]; q = P[-1] - P[0]; low = P[-1][1] < .62 * CROWN[shape]["H"]
            lost = s["par"] in hurt; broke = not lost and s["order"] == 1 and low and np.cos(np.arctan2(P[-1][2], P[-1][0]) - side_) > .45 and g.random() < .45      # one side of the skirt took a blow: stubs, and what they carried is gone
            r = np.interp(a, [0, .10, .45, 1.1], [.0225, .0265, .036, .056]) * g.uniform(.92, 1.08)
            if lost: hurt.add(j); P, r = P[:0], r[:0]
            elif broke: hurt.add(j); k = max(int(len(P) * g.uniform(.35, .6)), 6); P, r = P[:k], r[:k]
            c.S.append(dict(P=P, r=r, par=s["par"], dead=float(broke), end=True))
        k = np.cumsum([len(s["P"]) > 4 for s in c.S]) - 1; c.S = [{**s, "par": int(k[s["par"]]) if s["par"] >= 0 else -1} for s in c.S if len(s["P"]) > 4]
    return f


GROW = {"g": antler, "h": tower, "i": shelves, "j": worn, **{k: crown(k) for k in CROWN}}
FOOT = {"g": .150, "h": .165, "i": .160, "j": .27, "k": .30, "l": .21, "m": .30}      # narrow and flat: on a sloping rock a wide one shows its underside like a skirt


def build(shape, way="lilac"):
    c = Colony(SEED[shape]); GROW[shape](c); g = np.random.default_rng(SEED[shape] + 50); SH = c.S; allP = np.concatenate([s["P"] for s in SH]); RR = [CW.lumpy(s["P"], s["r"], g, .10) for s in SH]
    S = K.Skin(np.minimum(allP.min(0) - .07, [-.32, -.12, -.32]), np.maximum(allP.max(0) + .07, [.32, .1, .32]), .0068)
    for mids in getattr(c, "floor", []):      # the shelf's floor: neighbours grown together, open again toward the rim
        for A, B in zip(mids, mids[1:]):
            for i in range(3, int(.74 * min(len(A), len(B))), 2):
                a, b = A[i], B[i]; m = (a + b) / 2 - UP * .006
                if np.linalg.norm(a - b) < .16: S.cone(a, m, .021, .016, .012); S.cone(m, b, .016, .021, .012)
    for s, r in zip(SH, RR):
        P = s["P"]
        for i in range(len(P) - 1): S.cone(P[i], P[i + 1], r[i], r[i + 1], .013)
    if shape in BUMPS: bumps(S, SH, RR, BUMPS[shape], np.random.default_rng(SEED[shape] + 70))
    for q, r in zip(SH, RR):      # an arm that broke ends in a rough slanting face, never in a round tip
        if q["dead"]:
            e = q["P"][-1]; t = K.unit(e - q["P"][-3]); n = K.unit(t + .55 * g.normal(size=3)); i0, i1, sl = S.box(e, e, 2.2 * r[-1]); X = S.axes(i0, i1); h = sum((X[k] - e[k]) * n[k] for k in range(3)) + .007 * np.sin(X[0] * 95 + X[1] * 60 + e[0] * 99) * np.cos(X[2] * 80); u = np.sqrt(sum((X[k] - e[k]) ** 2 for k in range(3))) - 1.9 * r[-1]
            S.D[sl] = np.where(u < 0, np.maximum(S.D[sl], h), S.D[sl])
    F0 = FOOT[shape]; ax, ay, az = S.axes([0, 0, 0], S.D.shape); w = np.arctan2(az, ax); rim = F0 * (1 + .12 * np.sin(2 * w + 1) + .10 * np.sin(5 * w + 2) + .06 * np.sin(9 * w)); d = np.hypot(ax, az) / rim      # the foot: a crust that spreads over the stone and thins out, lobed at its edge
    S.join(np.s_[:, :, :], ((ay - .042 * np.exp(-(d / .42) ** 2) - .004 + .095 * d ** 2.5) * .8).astype(np.float32) + np.maximum(d - 1.12, 0).astype(np.float32) * F0, .035); S.D = np.maximum(S.D, -(ay + .10)).astype(np.float32)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    build.floor = getattr(c, "floor", []); build.lines = [(s["P"], r) for s, r in zip(SH, RR)]; build.shoots = SH; return V, F, N, S, W


def paint(V, F, N, S, W, shape, way):      # as a thicket's: the open water a point sees decides heart or living skin, the distance behind an arm's end the pale growth
    L = build.lines; g = np.random.default_rng(SEED[shape] + 60); allP = np.concatenate([p for p, _ in L]); back = np.concatenate([np.arange(len(p) - 1, -1, -1) * ST for p, _ in L]); thick = np.concatenate([r for _, r in L]); dead = np.concatenate([np.full(len(s["P"]), s["dead"]) for s in build.shoots])
    de, i = cKDTree(allP).query(V); new = np.exp(-(back[i] / .058) ** 1.5) * (de < thick[i] + .022) * (1 - dead[i]) * np.clip(V[:, 1] / .05 - 1, 0, 1); sky = H.open_water(S, V, N)
    for _ in range(6): sky = .5 * sky + .5 * (W @ sky); new = .5 * new + .5 * (W @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); young = 1 - np.clip((back[i] - .10) / .75, 0, 1) * .55      # a crown has so many ends that full pale ones turned the whole bush cream in the sun (t, two lines down); old wood is deeper in colour than this year's arms
    a = np.clip((sky - .16) / .52, 0, 1) ** 1.1 * np.clip(.34 + V[:, 1] / .55, 0, 1) * (.55 + .45 * young); C = heart * (1 - a[:, None]) * (.80 + .20 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.45 + sky, 0, 1))[:, None] * (.65 if shape in CROWN else 1.); C = C * (1 - t) + tip * t; C = C * (1 + .07 * K.mottle(V))[:, None]
    spots = [(p, .055) for s in build.shoots if s["dead"] for p in s["P"][3::3]] + [(s["P"][min(8, len(s["P"]) - 1)], .08) for s in build.shoots if s["par"] < 0 and not s["dead"] and g.random() < .3]      # what broke is dead to its foot; elsewhere a patch crept up from below
    gone = CW.patches(V, N, spots, g) if spots else np.zeros(len(V)); V, N, gone = CW.erode(V, F, N, gone, .0030, .0018, W, g); C = CW.paint(C, gone, V, N, g)
    old = np.clip((.035 - V[:, 1]) / .06, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.42 + .30 * sky[:, None]) * old      # the crust over the stone is old and bare
    return V, N, calm(np.clip(C, 0, 1)), new * (1 - gone), sky


def far(V, F, at, lv, shape):      # the coral from its own lines, as much of it on the screen as the full skin has. A skin cut down to 600 triangles ends in torn spikes
    sides, tol, share = (FAR["crown"] if shape in CROWN else FAR)[lv]; R = FOOT[shape]; foot = [(np.array([[0, -.07, 0], [0, 0, 0], [0, .05, 0]]), np.array([R * 1.1, R * .85, R * .4]))]; L = build.lines; sheets = []
    if build.floor: L = L[:1]
    for mids in build.floor:      # a shelf is one thin sheet from here on, its rim going in and out with the arms' ends
        m = mids[::1 if lv == 3 else 3]; n = len(m); q = np.array([Q[int(len(Q) * .28)] for Q in m]); e = np.array([Q[-1] - (Q[-1] - Q[0]) * .10 * (k % 2) for k, Q in enumerate(m)]); c = m[0][0]; t = np.array([0, .040, 0]); x = np.r_[q + t, e + t, e - t * .3, [c + t * .5, c - UP * .07]]
        a = np.arange(n - 1); b = a + n; d = b + n; top = np.full(n - 1, 3 * n); f = np.r_[np.c_[top, a + 1, a], np.c_[a, a + 1, b + 1], np.c_[a, b + 1, b], np.c_[b, b + 1, d + 1], np.c_[b, d + 1, d], np.c_[top + 1, d, d + 1]]
        o = np.array([K.unit((p - c) * [1, 0, 1]) for p in e]); N = np.r_[np.tile(UP, (n, 1)), o * .5 + UP * .8, o * .6 - UP * .7, [UP, -UP]]; sheets.append((x, f, N / np.linalg.norm(N, axis=1)[:, None]))
    full = sum(m.sum() for m in X.shape(V, F, at)); g = 1.1
    for _ in range(1 if sheets else 4):
        v, f, n = HF.tubes([(p, r * g) for p, r in L] + foot, sides, tol, share, 1.25); g *= full / sum(m.sum() for m in X.shape(v, f, at))
    for x, k, m in sheets: f = np.r_[f, k + len(v)]; v = np.r_[v, x]; n = np.r_[n, m]
    return v, f, n


def write(out, name, V, F, N, C, sky, shape):
    T = cKDTree(V); row = []
    for lv, n in enumerate(FINE.get(shape, TRIS)):
        at = (1.5, 4, 9, 14, 24)[lv]; nm = name + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb")
        if lv < 3: v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=n, agg=5)[:2]; v = v.astype(float)
        else: v, f, m = far(V, F, at, lv, shape)
        i = T.query(v, k=(3, 3, 8, 20, 40)[lv])[1]
        if lv < 3: m = N[i].mean(1); m /= np.linalg.norm(m, axis=1)[:, None] + 1e-9
        w = np.clip(sky[i[:, 0]] * 1.3, 0, 1) * np.clip(v[:, 1] / .06 - 1, 0, 1); X.glb(path, nm, v, f, m, C[i].mean(1), HE.hulls(V, 14) if not lv else None, np.c_[np.full(len(v), H.CUP_GAP * .9), .55 * w * (lv < 2)], np.c_[np.full(len(v), 1.5), np.zeros(len(v))])
        row.append("%d (%.3f)" % (len(f), X.overlap(X.shape(V, F, at), X.shape(v, f, at))))
    return "triangles (outline kept) " + ", ".join(row)


if __name__ == "__main__":
    grey = "--grey" in sys.argv; av = [a for a in sys.argv[1:] if a != "--grey"]; out, ver = av[:2]; os.makedirs(out, exist_ok=True)
    for q in av[2:] or [s + "_lilac" for s in GROW]:
        s, way = q.split("_"); V, F, N, S, W = build(s, way); nm = "kf_thicket_%s_%s_%s" % (s, way, ver); extra = {}
        if not grey: V, N, C, new, sky = paint(V, F, N, S, W, s, way); print(q, write(out, nm, V, F, N, C, sky, s), flush=True); extra = dict(C=C.astype("f4"))
        np.savez(os.path.join(out, nm + ".npz"), V=V.astype("f4"), F=F.astype("i4"), N=N.astype("f4"), **extra); print(q, len(build.shoots), "shoots", len(F), np.ptp(V, 0).round(2), flush=True)

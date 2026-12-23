"""coral_giants.py 0.1.0 (open world thread, 23 Dec 2026): the few giant coral trees with a life behind them (Gary 23 Dec 11:45Z: "megaflora that supposed to
inspire and awe ... a bit more character", 11:46Z "They can have story and habitats to several species too"). Each is a skeleton for coral_tree.py: what happened
to it decides how its trunk stands; limbs, crown and fingers then grow by the same rules as every other tree. Old and healed, never dead or white.
homes = named places for animals, metres in the tree's own frame (y up, foot at 0)."""
import math
import numpy as np
import coral_kit as K

V = lambda *a: np.array(a, float)

def curve(P, n=26):      # a smooth line through the points P
    P = np.array(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []; m = max(3, n // (len(P) - 1))
    for i in range(1, len(Q) - 2):
        t = np.linspace(0, 1, m, endpoint=i == len(Q) - 3)[:, None]; a, b, c, d = Q[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out)

def toe(B, rng, a, at, reach, r, high=1.1):      # a root running out over the sand from `at`
    p1 = V(at[0] + math.cos(a) * reach, -.4, at[2] + math.sin(a) * reach); B.append((curve([at, (at + p1) / 2 + V(0, high * .35, 0) - V(0, at[1] * .12, 0), p1], 12), np.linspace(r, r * .45, 12), -2))

def dome(o, rng, at=(0, 0), H=None, R=None, pads=None, stretch=(1, 1)):      # a crown of its own: ends and which pad each belongs to
    from coral_tree import crown
    q = dict(o, H=H or o["H"], R=R or o["R"], pads=pads or o["pads"]); E, i, pad = crown(q, rng); E = E * [stretch[0], 1, stretch[1]] + [at[0], 0, at[1]]; return E, i, pad * stretch + np.array(at)

def sectors(E, i, pad, c, n, rng):      # the pads round c in n neighbouring groups -> [(ends, middle)]
    a = np.argsort(np.arctan2(pad[:, 1] - c[1], pad[:, 0] - c[0])); cut = np.linspace(0, len(pad), n + 1).round().astype(int); return [np.flatnonzero(np.isin(i, a[p:q])) for p, q in zip(cut, cut[1:])]

def grandmother(o, rng):
    """The oldest. Her heart rotted out long ago: three huge limbs and four lesser ones stand in a ring round a room, with a tall door on the way in and one
    toward the stump. One limb grew too heavy, lay down on the sand and rose again."""
    from coral_tree import SIZE, limbs
    E, i, pad = dome(o, rng); E2, i2, pad2 = dome(o, rng, at=(20.0, 3.0), H=9.4, R=4.8, pads=4); E3, i3, pad3 = dome(o, rng, at=(12.6, 2.3), H=4.6, R=2.0, pads=2); n1 = len(E); n2 = n1 + len(E2); E = np.vstack([E, E2, E3]); B = []; branch, fingers = limbs(E, B, rng); lean = V(-.5, 0, .3); fork = V(0, 6.4, 0) + lean
    ang = np.arctan2(pad[:, 1], pad[:, 0]) % 6.2832; ends = np.cumsum([1.35, .62, 1.15, .62, .70, 1.30, .54]); ends = ends / ends[-1] * 6.2832; own = np.searchsorted(ends, (ang - .5) % 6.2832); ringed = []      # the big ones feed the most
    for k in range(7):
        idx = np.flatnonzero(np.isin(i, np.flatnonzero(own == k)))
        if not len(idx): continue
        c = E[idx].mean(0); a1 = math.atan2(c[2], c[0]); r = 1.45 * SIZE(len(idx)) + .18; s = np.linspace(0, 1, 28); a = a1 - .55 * (1 - s) ** 1.2; hi = rng.uniform(5.6, 7.4); ring = 3.05 * (1 + .75 * np.exp(-s * 6 / 1.3)) - .55 * s; y = -.5 + (hi + .5) * s; x = np.c_[np.cos(a) * ring, y, np.sin(a) * ring] + lean * (s ** 1.5)[:, None]
        B.append((x, r * (1.18 - .30 * s), -1)); branch(x[-1], K.unit(x[-1] - x[-3] + .6 * K.unit((c - x[-1]) * [1, .35, 1])), idx, 0)
        ringed.append((a[8] % 6.2832, a[0], x, r))
    near = lambda w: min(ringed, key=lambda q: abs((q[0] - w + 3.1416) % 6.2832 - 3.1416)); da, db = near(4.85)[0], near(2.75)[0]; off = lambda a, d: abs((a - d + 3.1416) % 6.2832 - 3.1416)
    for a0, foot, x, r in ringed:      # roots over the sand; where a door goes through a strand its roots part to both sides
        for g in (-1, 0, 1):
            w = foot + g * rng.uniform(.17, .27)
            if min(off(w, da), off(w, db)) > .42: toe(B, rng, w, x[6], rng.uniform(4.2, 6.6), r * .62)
    for d in (da, db):
        for g in (-1, 1): toe(B, rng, d + g * rng.uniform(.60, .72), V(math.cos(d + g * .55) * 3.3, 1.9, math.sin(d + g * .55) * 3.3), rng.uniform(3.4, 5.2), .85)
    ringed.sort(key=lambda q: q[0])
    for p, q in zip(ringed, ringed[1:] + ringed[:1]):      # the gaps between the strands have long grown shut
        gap = (q[0] - p[0]) % 6.2832; m = max(1, int(round(gap / .55)) - 1)
        for j in range(m): w = p[0] + gap * (j + 1) / (m + 1); hi = rng.uniform(4.4, 5.6); B.append((np.array([[math.cos(w) * R, y, math.sin(w) * R] for R, y in ((3.9, -.5), (3.2, 1.0), (2.9, 2.6), (2.65, hi))]), np.array([.95, .85, .80, .62]), -1))
    idx = np.arange(n1, n2); elbow = curve([V(2.4, 5.0, .5), V(4.8, 6.1, .7), V(8.2, 5.7, 1.9), V(10.6, 3.1, 2.7), V(12.6, 1.0, 2.3), V(15.2, .9, 3.3), V(17.0, 2.2, 3.7), V(18.3, 4.0, 3.1)], 64); B.append((elbow, np.linspace(1.45, .68, len(elbow)) * (1 + .07 * np.sin(np.linspace(0, 17, len(elbow)))), -1)); branch(elbow[-1], K.unit(elbow[-1] - elbow[-4]), idx, 0)
    p = V(12.5, 1.3, 2.3); B.append((curve([p, p + V(-.15, .9, .1), p + V(.05, 1.6, 0)], 8), np.linspace(.6, .40, 8), -1)); branch(p + V(.05, 1.6, 0), V(0, 1, 0), np.arange(n2, len(E)), 0)      # new growth where it touches the light on the sand
    for a in (1.2, 2.0, 4.4, 5.2): toe(B, rng, a, V(13.8, 1.0, 3.0), rng.uniform(2.2, 3.2), .5)      # it took root where it lies
    way = lambda a, d, y: V(math.cos(a) * d, y, math.sin(a) * d)
    holes = [(V(0, .9, 0), V(-.2, 5.0, .1), 2.45, 1.7), (V(-.2, 5.0, .1), V(-.5, 10.0, .3), 1.35, 1.9), (V(0, 1.1, 0), way(da, 10, .9), 1.45, 1.75), (V(0, 1.1, 0), way(db, 10, .9), 1.25, 1.5), (V(3.0, 6.4, 1.5), V(3.9, 5.6, 2.9), .22, .32)]      # room, chimney, two round doors, each an arch through one great root; a crack where the heavy limb leaves
    return E, B, fingers, pad, fork, lean, holes, {"heart": [0, 1.4, 0], "bed": [1.2, .1, 1.3], "door_a": way(da, 4.2, 1.4).round(2).tolist(), "door_b": way(db, 4.2, 1.3).round(2).tolist(), "chimney": [-.4, 7.5, .2], "under_the_elbow": [8.0, 1.4, 1.8], "elbow": [13.6, 2.0, 2.8], "crack": [3.4, 6.0, 2.2], "crown": [0, 15.5, 0]}

def fallen(o, rng):
    """A storm laid it over and tore half its roots out. It lived: along the trunk, now a bridge, new limbs grew straight up."""
    from coral_tree import SIZE, limbs
    E, i, pad = dome(o, rng, at=(1.5, 0), stretch=(1.22, .74)); B = []; branch, fingers = limbs(E, B, rng); T = curve([V(-8.5, 1.7, .4), V(-6.9, 2.9, .2), V(-3.0, 4.5, -.4), V(1.6, 4.9, -.2), V(6.0, 3.8, .5), V(9.4, 1.4, .8), V(11.6, -.5, 1.4)], 60); u = np.linspace(0, 1, len(T)); rt = 1.45 - .75 * u; B.append((T, rt, -1))
    B.append((T[:44] + np.c_[0 * u[:44], .55 * np.sin(u[:44] * 9), .75 * np.cos(u[:44] * 9)], .78 * rt[:44], -1))      # two strands wound round each other
    at = np.array([.24, .37, .50, .64, .79]); X = np.array([T[int(a * (len(T) - 1))] for a in at]); mid = X[:, 0] + np.array([-2.6, -1, .2, 1.4, 2.8]); own = np.abs(E[:, 0][:, None] + rng.normal(0, .25, (len(E), 1)) - mid[None]).argmin(1)
    for k in range(5):
        idx = np.flatnonzero(own == k); r = SIZE(len(idx)); a, p = X[k] + V(0, .3, 0), X[k] + V(rng.uniform(-.3, .5), rng.uniform(2.0, 3.2), rng.uniform(-.5, .5)); c = curve([a, (a + p) / 2 + V(rng.uniform(-.2, .3), 0, rng.uniform(-.3, .3)), p], 14); B.append((c, np.linspace(r * 1.3, r, len(c)), -1)); branch(p, K.unit(c[-1] - c[-3]), idx, 0)
    c, u1, u2, back = V(-8.9, 1.6, .3), K.unit(V(-.62, .78, 0)), V(0, 0, 1), V(-.78, -.30, 0)      # the root plate, torn out of the sand and still standing on its edge, taller than she is long
    for k in range(9):
        th = 6.283 * k / 9 + rng.uniform(-.2, .2); d = math.cos(th) * u1 + math.sin(th) * u2; L = rng.uniform(4.4, 5.8) * (.76 + .24 * math.cos(th)); q = c + d * L * .55 + back * .55; r = rng.uniform(.62, .84); B.append((curve([c + d * .3, c + d * L * .3 + back * .1, q], 14), np.linspace(r, r * .62, 14), -2))
        for g in (-1, 1) if k % 3 else (-1, 0, 1):
            f = K.unit(d + .55 * g * (math.cos(th) * u2 - math.sin(th) * u1) + back * rng.uniform(.1, .5)); l = L * rng.uniform(.38, .62); e = q + f * l + V(0, -.10 * l, 0)
            if e[1] > -.5: B.append((curve([q, q + f * l * .5 + V(0, .06 * l, 0), e], 12), np.linspace(r * .60, .13, 12), 0))
    for a in (.7, 5.6): toe(B, rng, a, V(-7.8, 1.5, .2), rng.uniform(2.6, 3.8), .55)
    for a in (-.6, .5, 1.6): toe(B, rng, a, V(10.2, .5, 1.0), rng.uniform(1.8, 2.8), .42)
    return E, B, fingers, pad, V(0, 6.5, 0), V(0, 0, 0), [(V(-8.2, -.05, .9), V(-8.6, -.05, 3.4), .24, .34)], {"den": [-8.4, .15, 2.0], "under_the_bridge": [0, 1.5, 0], "on_the_bridge": [3.6, 6.0, .1], "torn_roots": [-10.8, 3.0, .2], "far_end": [9.0, .7, 2.4], "crown": [1.5, 14, 0]}

def sisters(o, rng):
    """Two that sprouted too close. They leaned on one another, crossed, and grew into one crown with a line of light between its halves."""
    from coral_tree import SIZE, limbs
    Ea, ia, pa = dome(o, rng, at=(6.6, 1.2), H=16.0, R=8.6, pads=8); Eb, ib, pb = dome(o, rng, at=(-6.9, -1.0), H=13.6, R=7.6, pads=7); E = np.vstack([Ea, Eb]); B = []; branch, fingers = limbs(E, B, rng)
    for foot, side, z, Ek, ik, pk, off, hi in ((-4.3, 1, .75, Ea, ia, pa, 0, 8.4), (4.1, -1, -.75, Eb, ib, pb, len(Ea), 7.4)):
        core = curve([V(foot, -.5, z * .4), V(foot * .86, 2.4, z * .7), V(foot * .36, 4.9, z), V(-foot * .20, hi - .9, z * .8), V(-foot * .52, hi + .4, z * .5)], 40); u = np.linspace(0, 1, len(core))
        for j, idx in enumerate(sectors(Ek, ik, pk, pk.mean(0), 4, rng)):
            c = Ek[idx].mean(0); r = 1.12 * SIZE(len(idx)); a = 6.283 * j / 4 + 2.0 * side * u; w = .62 * (1 + 1.3 * np.exp(-u * 9)); x = core + np.c_[np.cos(a) * w, 0 * u, np.sin(a) * w]; B.append((x, r * (1.12 - .18 * u), -1)); branch(x[-1], K.unit(x[-1] - x[-3] + .5 * K.unit((c - x[-1]) * [1, .4, 1])), idx + off, 0)
            for k in (-1, 1): toe(B, rng, 6.283 * j / 4 + k * .35, x[5], rng.uniform(2.0, 3.2), r * .7)
    return E, B, fingers, np.vstack([pa, pb]), V(0, 7, 0), V(0, 0, 0), [], {"gate": [0, 1.8, 0], "crossing": [0, 6.6, 0], "line_of_light": [0, 12, 0], "crown_high": [6.6, 15, 1.2], "crown_low": [-6.9, 12.6, -1]}

def tiptoe(o, rng):
    """The current took the sand from under it. It stands on its own roots, and what was underground is now a tent of shade."""
    from coral_tree import SIZE, limbs
    E, i, pad = dome(o, rng, at=(.8, -.4)); B = []; branch, fingers = limbs(E, B, rng); lean = V(1.0, 0, -.5)
    for idx in sectors(E, i, pad, (0, 0), 5, rng):
        c = E[idx].mean(0); a1 = math.atan2(c[2], c[0]); r = 1.1 * SIZE(len(idx)); s = np.linspace(0, 1, 20); a = a1 - 1.0 * (1 - s); y = 5.0 + (rng.uniform(7.4, 8.4) - 5.0) * s; w = .80 + .25 * (1 - s) ** 2; x = np.c_[np.cos(a) * w, y, np.sin(a) * w] + lean * (s ** 1.5)[:, None]; B.append((x, r * (1.08 - .08 * s), -1)); branch(x[-1], K.unit(x[-1] - x[-3] + .55 * K.unit((c - x[-1]) * [1, .35, 1])), idx, 0)
    n = 8; a = np.arange(n) * 6.283 / n + rng.normal(0, .13, n)
    for k in range(n):
        R = rng.uniform(5.0, 6.4); d = V(math.cos(a[k]), 0, math.sin(a[k])); t = V(-d[2], 0, d[0]) * rng.uniform(-.7, .7); q = R * d + t; h = rng.uniform(.95, 1.15); B.append((curve([d * .5 + V(0, 6.2, 0), d * 1.3 + V(0, 5.5 * h, 0), d * R * .55 + t * .4 + V(0, 4.1 * h, 0), d * R * .87 + t * .8 + V(0, 1.7, 0), q + V(0, -.5, 0)], 28), np.linspace(.64, .34, 28), 0))
        if k % 2: b = a[k] + rng.uniform(.35, .5); B.append((curve([d * R * .56 + t * .4 + V(0, 4.1 * h, 0), V(math.cos(b) * R * .8, 1.9, math.sin(b) * R * .8), V(math.cos(b) * R * .95, -.5, math.sin(b) * R * .95)], 14), np.linspace(.40, .22, 14), 0))
    foot = np.array([b[0][-1] for b in B if len(b[0]) and b[0][-1][1] < -.3]); fa = np.arctan2(foot[:, 2], foot[:, 0]); door = 1.05; order = np.sort(fa % 6.283)      # a curtain of thin roots: small ones slip through, big ones stay out, and one gap is the girl's
    for g0, g1 in zip(order, np.r_[order[1:], order[0] + 6.283]):
        m = int(round((g1 - g0) * 4.8 / .85)) - 1
        for q in range(m):
            b = g0 + (g1 - g0) * (q + 1) / (m + 1) + rng.normal(0, .03)
            if math.cos(b - door) > -.15: continue      # only at the back, where the small ones shelter; in front it stands open
            u, R = V(math.cos(b), 0, math.sin(b)), rng.uniform(4.6, 5.4); B.append((curve([u * 1.2 + V(0, 5.5, 0), u * R * .62 + V(0, 4.0, 0), u * R * .90 + V(0, 1.7, 0), u * R + V(0, -.5, 0)], 20), np.linspace(.20, .12, 20), 0))
    return E, B, fingers, pad, V(0, 6, 0), lean, [], {"tent": [0, 1.3, 0], "her_gap": [5.0 * math.cos(1.95), 1.3, 5.0 * math.sin(1.95)], "between_the_roots": [4.4, .8, 0], "crown": [.8, 13.6, -.4]}

GIANTS = {"grandmother": (dict(H=17.2, R=15.6, pads=15, gap=1.20, seed=11, mounds=4, room=2.6), grandmother), "fallen": (dict(H=14.2, R=9.6, pads=10, gap=1.08, seed=23, mounds=2), fallen), "sisters": (dict(H=16.0, R=8.6, pads=8, gap=1.08, seed=37), sisters), "tiptoe": (dict(H=16.0, R=10.4, pads=9, gap=1.08, seed=41, mounds=3), tiptoe)}

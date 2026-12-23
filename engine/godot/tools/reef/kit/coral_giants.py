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
    """The oldest. Her heart rotted out long ago: the trunk is a ring of strands round a room. One limb grew too heavy, lay down on the sand and rose again."""
    from coral_tree import SIZE, limbs
    E, i, pad = dome(o, rng); E2, i2, pad2 = dome(o, rng, at=(16.0, 3.0), H=8.6, R=4.4, pads=4); E3, i3, pad3 = dome(o, rng, at=(9.4, 2.3), H=4.4, R=2.0, pads=2); n1 = len(E); n2 = n1 + len(E2); E = np.vstack([E, E2, E3]); B = []; branch, fingers = limbs(E, B, rng); lean = V(-.5, 0, .3); fork = V(0, 5.6, 0) + lean
    for idx in sectors(E[:n1], i, pad, (0, 0), 8, rng):
        c = E[idx].mean(0); a1 = math.atan2(c[2], c[0]); r = 1.22 * SIZE(len(idx)); s = np.linspace(0, 1, 26); a = a1 - .75 * (1 - s) ** 1.2; ring = 2.25 * (1 + .85 * np.exp(-s * 5.6 / 1.2)) + .15 * s; y = -.5 + (rng.uniform(5.2, 6.6) + .5) * s; x = np.c_[np.cos(a) * ring, y, np.sin(a) * ring] + lean * (s ** 1.5)[:, None]
        B.append((x, r * (1.12 - .22 * s), -1)); branch(x[-1], K.unit(x[-1] - x[-3] + .6 * K.unit((c - x[-1]) * [1, .35, 1])), idx, 0)
        for k in (-1, 1): toe(B, rng, a[0] + k * rng.uniform(.14, .26), x[6], rng.uniform(3.2, 4.8), r * .72)
    idx = np.arange(n1, n2); elbow = curve([V(1.6, 4.3, .5), V(3.6, 5.0, .7), V(6.3, 4.7, 1.9), V(8.1, 2.5, 2.7), V(9.6, .75, 2.3), V(11.6, .7, 3.3), V(13.2, 1.9, 3.7), V(14.4, 3.4, 3.1)], 56); B.append((elbow, np.linspace(1.15, .62, len(elbow)) * (1 + .07 * np.sin(np.linspace(0, 17, len(elbow)))), -1)); branch(elbow[-1], K.unit(elbow[-1] - elbow[-4]), idx, 0)
    p = V(9.3, 1.0, 2.3); B.append((curve([p, p + V(-.15, .9, .1), p + V(.05, 1.5, 0)], 8), np.linspace(.55, .40, 8), -1)); branch(p + V(.05, 1.5, 0), V(0, 1, 0), np.arange(n2, len(E)), 0)      # new growth where it touches the light on the sand
    for a in (1.2, 2.0, 4.4, 5.2): toe(B, rng, a, V(10.8, .9, 3.0), rng.uniform(1.8, 2.6), .42)      # it took root where it lies
    holes = [(V(0, .7, 0), V(-.2, 4.3, .1), 1.75, 1.25), (V(-.2, 4.3, .1), V(-.5, 8.5, .3), 1.0, 1.35)] + [(V(0, 1.15, 0), V(math.cos(a) * 6, .9, math.sin(a) * 6), 1.15, 1.35) for a in (2.45, 5.35)] + [(V(1.9, 5.6, 1.2), V(2.6, 5.0, 2.3), .20, .30)]      # room, chimney, two doors; a crack where the heavy limb leaves
    return E, B, fingers, pad, fork, lean, holes, {"heart": [0, 1.4, 0], "door_a": [-3.4, 1, 2.6], "door_b": [2.4, 1, -3.2], "chimney": [-.4, 6.5, .2], "under_the_elbow": [5.9, 1.1, 1.8], "crown": [0, 14.5, 0]}

def fallen(o, rng):
    """A storm laid it over and tore half its roots out. It lived: along the trunk, now a bridge, new limbs grew straight up."""
    from coral_tree import SIZE, limbs
    E, i, pad = dome(o, rng, at=(1.5, 0), stretch=(1.22, .74)); B = []; branch, fingers = limbs(E, B, rng); T = curve([V(-9.6, -.4, .4), V(-7.2, 2.6, .2), V(-3.0, 4.5, -.4), V(1.6, 4.9, -.2), V(6.0, 3.8, .5), V(9.4, 1.4, .8), V(11.6, -.5, 1.4)], 60); u = np.linspace(0, 1, len(T)); rt = 1.45 - .75 * u; B.append((T, rt, -1))
    B.append((T[:44] + np.c_[0 * u[:44], .55 * np.sin(u[:44] * 9), .75 * np.cos(u[:44] * 9)], .78 * rt[:44], -1))      # two strands wound round each other
    at = np.array([.24, .37, .50, .64, .79]); X = np.array([T[int(a * (len(T) - 1))] for a in at]); mid = X[:, 0] + np.array([-2.6, -1, .2, 1.4, 2.8]); own = np.abs(E[:, 0][:, None] + rng.normal(0, .25, (len(E), 1)) - mid[None]).argmin(1)
    for k in range(5):
        idx = np.flatnonzero(own == k); r = SIZE(len(idx)); a, p = X[k] + V(0, .3, 0), X[k] + V(rng.uniform(-.3, .5), rng.uniform(2.0, 3.2), rng.uniform(-.5, .5)); c = curve([a, (a + p) / 2 + V(rng.uniform(-.2, .3), 0, rng.uniform(-.3, .3)), p], 14); B.append((c, np.linspace(r * 1.3, r, len(c)), -1)); branch(p, K.unit(c[-1] - c[-3]), idx, 0)
    for a, e, L in ((2.55, .62, 3.3), (3.15, 1.02, 3.0), (3.75, .50, 3.6)):      # the roots it lost hold on: a torn fan, still standing up at that end, each parting once
        d = V(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)); p = V(-8.6, 1.0, .3); q = p + d * L * .6; B.append((curve([p, p + d * L * .3 + V(0, .15, 0), q], 14), np.linspace(.78, .42, 14), -2))
        for g in (-1, 1): f = K.unit(d + .42 * g * V(-math.sin(a), .25 * g, math.cos(a)) + V(0, .25, 0)); B.append((curve([q, q + f * L * .25, q + f * L * rng.uniform(.42, .6) + V(0, .12, 0)], 10), np.linspace(.42, .20, 10), -2))
    for a in (.6, 1.4, 5.0, 5.8): toe(B, rng, a, V(-7.8, 1.5, .2), rng.uniform(2.6, 3.8), .55)
    for a in (-.6, .5, 1.6): toe(B, rng, a, V(10.2, .5, 1.0), rng.uniform(1.8, 2.8), .42)
    return E, B, fingers, pad, V(0, 6.5, 0), V(0, 0, 0), [(V(-8.6, -.05, .9), V(-9.0, -.05, 3.4), .24, .34)], {"den": [-9.3, .2, 2.2], "under_the_bridge": [0, 1.5, 0], "on_the_bridge": [3.6, 6.0, .1], "torn_roots": [-10.8, 1.6, .2], "far_end": [9.0, .7, 2.4], "crown": [1.5, 14, 0]}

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

GIANTS = {"grandmother": (dict(H=16.6, R=13.6, pads=13, gap=1.14, seed=11), grandmother), "fallen": (dict(H=14.2, R=9.6, pads=10, gap=1.08, seed=23, mounds=2), fallen), "sisters": (dict(H=16.0, R=8.6, pads=8, gap=1.08, seed=37), sisters), "tiptoe": (dict(H=16.0, R=10.4, pads=9, gap=1.08, seed=41, mounds=3), tiptoe)}

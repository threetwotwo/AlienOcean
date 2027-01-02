"""The Grandmother, the oldest of the giant coral trees (Gary 26 Dec 2026: one giant first, one you can swim all the way around and into). What happened to her:
her heart rotted out long ago, and what stands is a ring of strands round a tall room, open to the light above; two doors where the strands parted; one limb grew too heavy, lay down on the sand,
took root and rose again; the current took the sand from under some of her roots. Crown: one great cloud, five lesser ones at their own heights, with open water between them.
usage: grandmother.py <out folder> [h=.05]"""
import math, sys, os, json, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cords
from grow import *
import settle

DOOR_A, DOOR_B = 4.85, 2.77      # towards her way in, and towards the stump
CLOUDS = [  # middle, reach, how thick; the limb leaves the trunk at the angle a (rad) and height y, and swings through these points. The first two are one great cloud on two limbs
    dict(c=(-7.4, 15.2, -4.4), R=5.6, thick=2.5, a=3.75, y=8.6, via=[(-3.3, 10.7, -2.2), (-4.0, 12.2, -2.0), (-6.0, 13.3, -3.2)], m=5, turn=.4),
    dict(c=(1.6, 17.0, -1.0), R=5.2, thick=2.4, a=4.75, y=9.0, via=[(-.4, 11.1, -2.4), (.9, 12.8, -1.9), (.6, 14.2, -1.0)], m=5, turn=1.2),
    dict(c=(-13.6, 11.6, .2), R=4.5, thick=1.8, a=2.75, y=7.8, via=[(-5.4, 9.2, 1.7), (-8.6, 9.2, .8), (-11.8, 10.0, .3)], m=5, turn=.2, stretch=1.1),
    dict(c=(13.8, 12.0, -8.4), R=5.2, thick=2.0, a=5.75, y=8.4, via=[(4.6, 9.9, -2.7), (7.6, 10.3, -5.4), (11.4, 10.5, -7.4)], m=5, turn=.9),
    dict(c=(5.8, 14.6, 9.4), R=4.6, thick=2.0, a=1.15, y=8.6, via=[(1.9, 10.8, 3.7), (4.3, 11.8, 5.8), (4.9, 13.2, 8.0)], m=5),
    dict(c=(-5.6, 10.7, 12.6), R=3.8, thick=1.6, a=1.95, y=7.8, via=[(-2.4, 9.5, 4.6), (-4.2, 9.2, 7.6), (-5.2, 9.5, 11.2)], m=4),
    dict(c=(-7.0, 10.6, -17.2), R=4.4, thick=1.7, a=4.25, y=8.0, via=[(-2.6, 9.6, -4.8), (-4.2, 9.2, -9.6), (-6.4, 9.4, -15.0)], m=5, stretch=1.1),
    dict(c=(7.4, 13.1, -14.2), R=3.9, thick=1.8, a=5.15, y=8.2, via=[(2.0, 10.2, -4.4), (4.2, 11.2, -8.2), (6.4, 12.1, -12.2)], m=5, turn=.6),      # (left of it the water stays open: there the way through the forest climbs from the shade up over the crowns)
    dict(c=(12.8, 11.7, 2.6), R=3.8, thick=1.7, a=.35, y=8.4, via=[(4.4, 10.2, 1.2), (7.6, 10.4, 1.5), (11.2, 10.4, 2.3)], m=4)]
CABLES = [(5.62, .84), (6.06, .66), (6.50, .92), (6.96, .70), (7.40, .88), (7.86, .62), (8.28, .86), (3.53, .88), (4.07, .92),
          (5.50, .50, 5.26), (4.22, .46, 4.90), (3.40, .48, 3.18), (2.14, .44, 2.84)]      # the ring at the sand: angle, radius (m), and its angle high up if not .42 on: the last four stood over the doors and were parted by them; each a bundle of strands
DOORS = (DOOR_A, DOOR_B); LIFT = 1.8      # m her trunk was raised, and her crown and roots spread wider with it (Gary, 27 Dec: "grandma tree canopy and roots can spread wider. perhaps trunk a little higher too"; before: 41 x 29 m, 18.7 m high)
GRIPS = [(158, 15, .34), (168, 17, .42), (178, 14, .30), (187, 19, .46), (198, 17, .34), (208, 18, .38), (110, 12, .30), (102, 15, .42), (90, 17, .36), (78, 18, .44), (66, 16, .32), (55, 17, .40), (40, 16, .34), (224, 16, .38), (292, 16, .36), (306, 18, .42), (322, 16, .34), (340, 16, .36)]      # roots over the edge of the rock she stands on: where to (degrees from east towards north), how long, how thick (m); none between 232 and 284, where the sand runs up to her south door
MAINS = {      # her main roots: how thick at the trunk (m), at its end, from which share of its length on it lies in a crack, its way (east, north, metres of the level) from her foot over the beds into the rock, and where it parts: (share of its length, how thick there as a share of it, the way on)
    'A': (1.0, 0.1, 0.66, [(7.3, -7.9), (6.0, -6.9), (4.6, -6.1), (3.2, -5.7), (1.8, -5.3), (0.6, -4.7), (-0.5, -3.9), (-1.4, -3.0), (-2.1, -2.0), (-2.4, -1.0), (-2.9, -0.1), (-3.3, 0.7)], [(0.17, 0.46, [(4.9, -4.4), (5.2, -3.3), (4.6, -2.3), (4.1, -1.4), (3.6, -0.7)]), (0.25, 0.80, [(4.0, -4.8), (3.6, -3.8), (3.1, -2.8), (2.3, -2.0), (1.4, -1.2), (0.6, -0.3), (0.1, 0.5)])]),      # (every root keeps to its bed or steps down: one that climbed a bed and dropped again was a bent knee to all four judges)
    'B': (1.08, 0.11, 0.66, [(7.2, -9.6), (5.4, -9.7), (4.0, -9.0), (2.5, -8.1), (1.0, -7.8), (-0.5, -8.1), (-1.8, -9.0), (-3.3, -9.2), (-4.5, -8.6), (-5.7, -8.8), (-6.6, -9.5), (-7.1, -10.6)], [(0.28, 0.74, [(1.4, -7.0), (0.2, -6.0), (-1.3, -5.7), (-2.7, -4.9), (-3.6, -3.7), (-4.7, -3.1), (-5.8, -3.2)]), (0.47, 0.52, [(-0.9, -9.6), (-2.1, -10.9), (-3.3, -11.6), (-4.2, -12.8), (-5.0, -13.2)])]),
    'C': (0.74, 0.09, 0.62, [(7.8, -11.4), (6.2, -11.7), (5.4, -12.7), (4.2, -13.2), (3.0, -13.1), (1.9, -13.8), (1.4, -15.2), (0.4, -15.9), (0.1, -17.3), (-0.6, -18.3), (-1.3, -18.8)], [(0.3, 0.6, [(4.1, -14.4), (4.6, -15.1), (4.4, -16.0), (4.8, -17.0)])]),
    'D': (1.04, 0.11, 0.62, [(12.2, -4.2), (12.2, -2.8), (11.7, -1.6), (11.3, -0.3), (11.2, 1.0), (11.3, 2.3), (11.0, 3.6), (10.6, 4.6), (10.2, 5.5), (9.9, 6.5), (9.5, 7.4)], [(0.19, 0.7, [(12.1, -0.2), (12.9, 0.7), (13.6, 1.8), (13.5, 2.8), (13.6, 4.1), (14.0, 5.4), (13.6, 6.3)]), (0.36, 0.52, [(10.1, 0.7), (9.1, 1.2), (8.3, 2.0), (7.6, 2.9), (7.0, 3.9)])]),
    'E': (0.86, 0.09, 0.62, [(14.3, -4.7), (15.0, -3.5), (16.2, -2.8), (17.1, -2.1), (17.7, -0.9), (17.6, 0.7), (18.1, 1.9), (18.9, 2.8), (18.8, 4.4), (19.5, 5.7), (20.3, 6.6), (20.1, 7.7)], [(0.36, 0.56, [(16.7, 1.8), (16.4, 3.2), (17.0, 4.6), (16.8, 5.6), (16.1, 6.2)]), (0.55, 0.55, [(20.0, 2.6), (20.8, 3.2), (21.5, 2.8)])]),
    'F': (0.62, 0.09, 0.6, [(16.2, -6.6), (17.9, -5.3), (19.5, -4.6), (21.1, -3.8), (22.5, -2.9)], []),
    'G': (0.74, 0.09, 0.5, [(16.8, -8.6), (18.2, -9.0), (19.5, -8.5), (20.6, -8.8), (21.7, -9.2), (23.2, -9.0), (24.7, -8.7), (25.2, -7.6), (25.6, -6.2), (25.7, -4.9)], [(0.28, 0.55, [(20.3, -7.8), (21.5, -7.3), (22.8, -7.5), (23.6, -6.8), (24.2, -5.9)])]),
    'H': (1.02, 0.11, 0.66, [(16.0, -11.8), (16.7, -13.2), (16.7, -14.9), (17.6, -16.2), (19.1, -16.5), (20.3, -17.3), (21.1, -18.5), (21.4, -19.8), (21.2, -21.0)], [(0.24, 0.5, [(16.1, -16.5), (16.3, -18.1), (17.0, -19.5), (18.1, -20.6), (18.6, -21.8)]), (0.5, 0.76, [(20.6, -15.9), (22.2, -16.2), (23.6, -17.0), (25.1, -16.8), (26.4, -17.4), (27.2, -18.5)])]),
    'I': (0.8, 0.09, 0.62, [(13.1, -13.7), (13.0, -15.1), (13.9, -16.5), (13.7, -18.1), (14.4, -19.5), (15.5, -20.4), (15.4, -21.8), (14.8, -22.9), (15.1, -24.2)], [(0.52, 0.56, [(13.8, -20.6), (13.6, -21.5), (13.9, -22.6)])])}
THIN = [("A", .18, -1, 3.2, .11), ("B", .20, -1, 4.2, .12), ("C", .25, 1, 2.8, .09), ("D", .16, 1, 3.6, .12), ("E", .16, -1, 3.2, .10), ("E", .30, 1, 3.4, .10), ("G", .24, 1, 3.8, .11), ("H", .18, -1, 4.4, .12), ("I", .26, -1, 3.6, .10)]      # the few thin ones between: from which main root, where along it, to which side, how long, how thick (m)
WINDOWS = [(3.80, 4.9, .42, 1.0), (1.32, 4.4, .36, 1.0), (5.86, 3.6, .30, .9), (.45, 5.0, .30, .9)]
axis = lambda y: np.c_[-.8 * (np.clip(y, 0, 99) / 8) ** 1.5, y, .35 * (np.clip(y, 0, 99) / 8) ** 1.5]
def R(y): return np.interp(y, [-.6, .3, 1.0, 2.0, 3.5, 5.4, 8.2, 10.4], [5.8, 4.85, 4.10, 3.52, 3.15, 2.90, 2.70, 2.75])

STANDS = (12, -9, -22.12, 42)      # in sandboxes/coral_trees: east, north, height of her foot, turn in degrees
sand_here = lambda: sand_at(STANDS, before=True)      # the ground she stands on, in her own metres, as it was before her main roots parted the rock: her roots follow it (and grown over the cracks she would be another tree: her numbers go on from root to crown)

def grandmother(seed=11, sand=True):
    T = Tree(seed); rng = T.rng; T.ground = sand_here() if sand else T.ground; y = np.arange(7.0 + LIFT, 1.45, -.15); own, r, top = np.array([(a, w, t[0] if t else a + .42) for a, w, *t in CABLES]).T; o = np.argsort(own); own, r, top = own[o], r[o], top[o]; M = len(r)
    th = ring(M, r, y, own, -.07, rng=rng, doors=[(DOOR_A, 1.0, 1.18, 1.95), (DOOR_B, 1.0, 1.20, 1.80)], windows=WINDOWS, R=R, top=top + rng.normal(0, .04, M), noise=.45)
    layer = rng.uniform(-.14, .14, M); lines = []; polar = lambda a, yy, off=0.: axis(np.atleast_1d(yy)) + np.c_[np.cos(a), 0 * np.atleast_1d(a), np.sin(a)] * (R(np.atleast_1d(yy)) + off)[:, None]; limb_of = {}; roots = []; wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
    for j in range(M):      # which limb a bundle feeds: the one that leaves the ring nearest to it
        a = th[:, j]; d = [abs(wr(a[0] - c["a"])) / (c["R"] ** .5) for c in CLOUDS] + [abs(wr(a[0] - .12)) / 2.4]; limb_of[j] = int(np.argmin(d)); lines.append(polar(a, y, layer[j] + .10 * wander(len(y), rng, 1.6, .15)))
    fall = curve([(2.75, 3.4, .4), (2.95, 4.7, .42), (3.7, 6.1, .6), (5.1, 7.05, .95), (7.0, 7.0, 1.4), (8.9, 5.75, 1.95), (10.7, 3.4, 2.5), (12.7, 1.15, 2.5), (14.9, .55, 3.1), (16.9, 1.3, 3.8), (18.4, 3.2, 3.5), (18.9, 5.2, 2.8)]); fall = crook(fall, rng, .28, 3.0); fw = np.interp(np.linspace(0, 1, len(fall)), [0, .05, .12, .20, .32, .5, .7, 1], [.30, .55, .84, 1.04, 1.16, 1.14, 1.0, .66])      # she carries it from low down: it leaves the ring slim and swells on its way out (thick from its first metre it hung on her like a ham)
    paths, limbs = [], []; ringed = np.vstack(lines); near = lambda p, yy: ringed[np.argmin(np.linalg.norm((ringed - [p[0], yy, p[2]]) * [1, 1.6, 1], axis=1))]
    for c in CLOUDS:
        p0 = polar(np.array([c["a"]]), np.array([c["y"]]))[0]; end = V(*c["c"]) - [0, c["thick"] * .35 + 1.3, 0]; v = V(*c["via"][-1]); X = crook(curve([near(p0, c["y"] - 3.0), near(p0, c["y"] - 1.5), p0 + [0, .1, 0], *c["via"], end - [0, .9, 0] + (v - end) * [.16, 0, .16], end]), rng, .22, 2.6); n = len(cloud(c["c"], c["R"], c["thick"], np.random.default_rng(3), GAP)[0]); w = size(n) * np.interp(np.linspace(0, 1, len(X)), [0, .08, .17, .32, 1], [.12, .34, .66, 1.02, .84]); paths.append((X, w, n))
    fall[0] = near(fall[0], 3.2); fall = soften(fall, fw * .8); fw[:6] = np.linspace(.2, fw[6], 6); paths.append((fall, fw, 60)); print('bundles to limbs', limb_of)
    for i, (X, w, n) in enumerate(paths): m = CLOUDS[i]["m"] + 4 if i < len(CLOUDS) else 10; w = w * (1 + .13 * wander(len(X), rng, 1.5, .22)) * np.interp(np.linspace(0, 1, len(X)), [0, .6, 1], [1, 1, .74]); limbs.append(T.wound(X, w, m, twist=.8 if i < len(CLOUDS) else .6, close=(.12, 0.), thin=.44, spread=.78, k=.12, core=.54, part=.40 if i < len(CLOUDS) else .26))
    def along(p, r0, way, reach=None):      # a strand that looks into the room: down, then along the foot of the wall, so that the room stays open and its wall stands in a woven sill, not on legs
        q = p - axis(np.array([p[1]]))[0]; a, d = math.atan2(q[2], q[0]), math.hypot(q[0], q[2]); door = min(DOORS, key=lambda x: abs(wr(a - x))); room = abs(wr(a - door)) * 3.2 - .9; way = -way if way * wr(door - a) > 0 and room < 1.6 else way; reach = reach or rng.uniform(2.2, 3.8); reach = min(reach, max(room, .9)) if way * wr(door - a) > 0 else reach
        u = np.linspace(0, 1, max(8, int(reach / .2))); d1 = R(.2) - 1.05 + rng.uniform(-.15, .15); rr = d + (d1 - d) * np.clip(u * reach / 1.5, 0, 1) ** .8 - .35 * u ** 2 * rng.uniform(.2, 1.) + .10 * wander(len(u), rng, 1.1, .2); b = a + way * np.clip(u * reach - .45, 0, 9) / 3.2 * (1 - .3 * np.exp(-u * reach)); w = r0 * (1.12 - .62 * u ** .9); low = -.12 * w - .55 * u ** 2.5 + np.minimum(T.ground(np.cos(b) * rr, np.sin(b) * rr), .35); y1 = low + (p[1] - low[0]) * np.exp(-(u * reach / (.62 * p[1])) ** 1.25); X = np.c_[np.cos(b) * rr, y1, np.sin(b) * rr]; X[0] = p; return X, w
    T.feet = []; great = []      # the ways the great roots took: some twenty, never two side by side (left to chance they lay in sheaves, like the teeth of a rake)
    def foot_of(a):      # each strand of a bundle becomes a root of its own; those that look into the room go straight down into the sand; none lies in a doorway
        def go(Y, q, mid, w):
            n0, Y0, q0 = len(T.C), Y.copy(), q.copy()
            e, front = (Y[-1] - mid) @ V(-math.sin(a), 0, math.cos(a)) / w, (Y[-1] - mid) @ V(math.cos(a), 0, math.sin(a)) / w; out = a + .55 * e + rng.normal(0, .05); r0 = q[-1]
            for da in (DOOR_A, DOOR_B):
                if abs(wr(out - da)) < .60: out = da + math.copysign(.60, wr(a - da))
            if front > -.40 or abs(e) > .62: far = front > -.1 and all(abs(wr(out - b)) > .15 for b in great) and min(abs(wr(out - d)) for d in DOORS) > .62; great.extend([out] if far else []); r0 = max(r0 * 1.35, .42) if far else r0; q = q * np.interp(np.arange(len(q)), [len(q) * .5, len(q) - 1], [1., r0 / q[-1]]); X, k = T.root(Y[-1], out, rng.uniform(9.5, 15.5) if far else (rng.uniform(3.2, 5.8) + 7.0 * max(r0 - .42, 0)) * (1. if front > 0 else .65), r0, bend=.8, give=True, arch=rng.uniform(.3, .55) if r0 < .42 and front > 0 and rng.random() < .22 else 0., far=far)
            else: X, k = along(Y[-1], r0, rng.choice([-1, 1]) if abs(e) < .15 else math.copysign(1, e))
            Z, k = np.vstack([Y, X[1:]]), np.r_[q, k[1:]]; n = len(Y); w_ = np.exp(-((np.arange(len(Z)) - n) / 4.) ** 2)[:, None]
            for _ in range(14): Z[1:-1] += .45 * w_[1:-1] * (Z[:-2] + Z[2:] - 2 * Z[1:-1])
            T.feet.append((n0, len(T.C), Y0, q0, front > -.40 or abs(e) > .62)); return Z, k      # (cords n0 to here are branches of this strand's own old root, the next one is the strand itself: reroot)
        return go
    for j, X in enumerate(lines):      # each bundle of the trunk runs on into its limb
        P, w, n = paths[limb_of[j]]; i0 = int(rng.uniform(.13, .22) * len(P)); X = X[y <= max(P[i0][1] - 1.1, 3.6)]; up = X[0]; side = unit(up - P[max(i0 - 6, 0)]); hook = P[i0] + side * w[i0] * .45; X = np.vstack([curve([P[i0 + 4] + side * w[i0] * .3, hook, (up + hook) / 2 + V(0, .1, 0), up, X[4]])[:-4], X[4:]])
        k = r[j] * np.interp(np.linspace(0, 1, len(X)), [0, .2, .7, 1], [.50, .92, .95, 1.12]) * (1 + .10 * wander(len(X), rng, 1.8, .18)); T.wound(X, k, int(round(6 + 7 * r[j] + rng.uniform(0, 3))), twist=rng.uniform(.6, 1.1), spread=.84, thin=.35, fold=(3, .22), k=.12, core=.56, foot=foot_of(th[-1, j]))      # many thin strands that stay apart: with few that melted together each bundle was a thigh
    # what holds the limb that lay down: strands that come up out of the sand beside her second foot and run on along its underside, pulled straight by its weight
    for a, y0, to, w, e in ((.52, 2.2, .40, .34, .55), (-.24, 1.9, .34, .30, -.60), (.16, 2.6, .46, .38, .05)):
        n = len(fall); i = np.linspace(.11, to, 9) * (n - 1); q = fall[i.astype(int)]; g = np.gradient(fall, axis=0)[i.astype(int)]; side = np.cross(g, [0, 1, 0]); side /= np.linalg.norm(side, axis=1)[:, None]; dn = np.cross(side, g); dn = dn / np.linalg.norm(dn, axis=1)[:, None]; dn *= -np.sign(dn[:, 1:2]); f = fw[i.astype(int)][:, None]
        X = curve(np.vstack([polar(np.linspace(a * 1.25, a, 4), np.linspace(y0, 4.2, 4), .16), q + (dn * math.cos(e) + side * math.sin(e)) * f * .86]), .2); u = np.linspace(0, 1, len(X)); k = w * np.interp(u, [0, .25, .6, 1], [.9, 1.1, .9, .35]); X = soften(X, k); X, k = foot_of(a)(X[::-1], k[::-1], X[0] - [math.cos(a) * .1, 0, math.sin(a) * .1], .6); T.cord(X, k, k=.55, fold=(3, .16))
    # late strands that crossed the bundles on their way down and grew fast to them: they come out of one and go into another
    for a0, a1, y0, y1, w in ((.9, 2.0, 8.4, 2.3, .25), (3.2, 4.3, 8.3, 3.0, .28), (5.9, 5.45, 8.3, 3.2, .22), (3.95, 3.5, 5.6, 1.0, .24), (1.0, .35, 7.0, 1.4, .26), (2.3, 1.7, 8.0, 3.8, .18), (6.2, 7.0, 8.3, 2.8, .22), (.2, .8, 6.0, 1.6, .16), (4.9, 5.7, 7.6, 4.4, .20), (3.0, 2.4, 7.4, 4.8, .17)): n = 30; u = np.linspace(0, 1, n); aa = a0 + (a1 - a0) * u ** 1.2 + .12 * wander(n, rng, 1.4, .2); yy = np.linspace(y0, y1, n); T.tie(polar(aa, yy, .80 + .10 * wander(n, rng, 1.2, .2)), w, lines)
    for d in DOORS:      # and across the top of each door: without them two bundles leaned together over a gap, and it looked like a pair of legs
        for a0, a1, y0, y1, w, o in (((-.62, .60, 4.0, 2.75, .27, .34), (.66, -.50, 3.75, 2.95, .22, .48), (-.40, .52, 3.15, 3.65, .17, .22), (.30, -.66, 4.7, 3.3, .20, .40)) if d == DOOR_A else ((-.70, .55, 4.9, 2.85, .22, .30), (.50, -.62, 5.6, 3.9, .17, .36))): n = 24; u = np.linspace(0, 1, n); g = 1 if d == DOOR_A else -1; T.tie(polar(d + g * (a0 + (a1 - a0) * u) + .05 * wander(n, rng, .9, .15), y0 + (y1 - y0) * u ** 1.3 - .22 * np.sin(np.pi * u) + .10 * wander(n, rng, .8, .15), o * np.ones(n)), w, lines)
    # what closes the wall between two bundles: a thin strand set back into the room, and where their feet meet in the sand, one body; none where a door or a window is
    for j in range(M):
        j2 = (j + 1) % M; mid = th[:, j] + wr(th[:, j2] - th[:, j]) / 2; free = np.abs(wr(th[:, j2] - th[:, j])) * R(y) - .8 * (r[j] + r[j2]); door = min(abs(wr(mid[-1] - DOOR_A)), abs(wr(mid[-1] - DOOR_B))) < .45
        if door: continue
        low = np.array([mid[-1] + g * wr(th[-1, j2] - th[-1, j]) for g in np.linspace(-.5, .5, 7)]); X = np.c_[np.cos(low), 0 * low, np.sin(low)] * (R(.3) - .75); X[:, 1] = T.ground(X[:, 0], X[:, 2]) - .36 + .08 * wander(7, rng, .5, .2); T.cord(even(X), .42 + .10 * wander(len(even(X)), rng, .8, .2), k=.6, tag=3)
        if any(abs(wr(mid[len(y) // 2] - a)) * 3.1 < hw + .35 for a, _, hw, _ in WINDOWS): continue
        T.wound(polar(mid + .05 * wander(len(y), rng, 1.5, .15), y, -.42), np.clip(free.mean() * .75, .26, .44) * np.interp(np.linspace(0, 1, len(y)), [0, .3, 1], [.5, .9, 1.1]), 3, twist=.8, fold=(3, .2), k=.25, foot=lambda Y, q, m_, w_, a=mid[-1]: (lambda X, k: (np.vstack([Y, X[1:]]), np.r_[q, k[1:]]))(*along(Y[-1], q[-1] * 1.1, rng.choice([-1, 1]))))
    # she and the rock hold each other: roots that run to the edge of her bed and go down over it, most where one comes to her
    if GRIPS and os.environ.get("GIANT_GROUND"):
        keep_rng, T.rng = T.rng, np.random.default_rng(23); since = len(T.C)
        for deg, reach, r0 in GRIPS: b = math.radians(STANDS[3] - deg); near = lambda q, D=DOORS: sum((math.copysign(1.4, wr(math.atan2(q[1], q[0]) - d)) * np.array([-q[1], q[0]]) / (np.hypot(*q) + 1e-6) * max(0., 1 - abs(wr(math.atan2(q[1], q[0]) - d)) * np.hypot(*q) / 2.6) for d in D), np.zeros(2)); T.grip(polar(np.array([b]), np.array([.55]), -.35)[0], b, reach, r0, keep_out=near)
        T.kin(since); T.rng = keep_rng; T.grips = (since, len(T.C)); print("roots over the edge", len(T.C) - since)
    # the limb that lay down: roots where it touches, new shoots along its back
    for f, a, l in ((.50, 1.3, 5.0), (.535, 4.6, 4.2), (.60, 1.9, 4.0), (.63, 5.0, 5.2), (.70, 1.2, 4.4), (.73, 4.2, 3.6)): i = int(f * len(fall)); hangs = fall[i][1] - fw[i] - float(T.ground(fall[i][0], fall[i][2])[0]); [T.root(fall[i + int(rng.integers(-2, 3))] + V(math.cos(a + e), 0, math.sin(a + e)) * fw[i] * .45 - [0, .15, 0], a + e, l * rng.uniform(.6, 1.15), q, split=q > .28, k=.55) for e, q in zip(rng.uniform(-.75, .75, 4), (.36, .24, .17, .13)) if hangs < .7]      # (from higher up they stood there as straight sticks)
    for f, h, Rr, th_ in ((.42, 2.0, 1.15, .7), (.56, 3.3, 2.0, 1.1), (.70, 1.5, .9, .5)): i = int(f * len(fall)); p = fall[i] + V(0, fw[i] * .5, 0); q = p + V(rng.uniform(-.5, .2), h, rng.uniform(-.5, .5)); w0 = size(14 * Rr); X = crook(curve([p - V(.3, .3, 0), p + V(.1, h * .4, 0), q]), rng, .12); T.crown_on(T.wound(X, w0 * np.interp(np.linspace(0, 1, len(X)), [0, .35, 1], [1.5, 1.05, .95]), 3, twist=1.2, fold=(3, .15), k=.4), q + V(0, .8, 0), Rr, th_, .62, big=.8)
    # and what the long limbs bear on their way: side branches with small crowns of their own, up and out, so that no limb is a bare pipe with a ball at its end
    shaft = np.array([[-.95, 9.0, .4], [-1.4, 11.4, .5], [-1.7, 14.1, .1]])
    for i, (X, w, n) in enumerate(paths[:len(CLOUDS)]):
        L = np.linalg.norm(np.diff(X, axis=0), axis=1).sum(); side = rng.choice([-1, 1])
        for f in np.arange(.36, .90, 1.75 / L) + rng.uniform(-.03, .03):
            j = int(np.clip(f, 0, .92) * (len(X) - 1)); t = unit(X[min(j + 3, len(X) - 1)] - X[max(j - 3, 0)]); out = unit(np.cross(t, [0, 1, 0])) * side; side = -side; h, o, Rr = rng.uniform(.7, 1.9), rng.uniform(.9, 1.9), rng.uniform(.75, 1.45); q = X[j] + [0, w[j] + h, 0] + out * (w[j] + o) + t * rng.uniform(.2, .9)
            if np.linalg.norm(shaft - q, axis=1).min() < Rr + 1.5 or q[1] > 15.2: continue
            w0 = size(11 * Rr ** 1.6); Y = crook(curve([X[j] - t * .5, X[j] + (out * .8 + [0, .35, 0]) * w[j], q - [0, h * .45, 0] - out * o * .15, q]), rng, .10); T.crown_on(T.wound(Y, w0 * np.interp(np.linspace(0, 1, len(Y)), [0, .3, 1], [1.5, 1.05, .9]), 3, twist=1.2, fold=(3, .15), k=.3), q + V(0, .55, 0), Rr, .45 * Rr, .62, big=.85)
    open_ways(T, homes_of(fall, fw))
    counts = [T.crown_on(L, c["c"], c["R"], c["thick"], turn=c.get("turn", 0), stretch=c.get("stretch", 1)) for c, L in zip(CLOUDS, limbs)]
    counts.append(T.crown_on(limbs[-1], (19.0, 8.0, 2.2), 3.9, 2.0)); T.fall, T.fw, T.limbs = fall, fw, paths; T.info = dict(ends=counts, cords=len(T.C)); return T

def seat_young(T, gone):
    """the young strands that climb her, and the buds: those that began on an old root begin where they meet the wood now, and what has no wood under it any more is gone. -> which cords to take away"""
    from scipy.spatial import cKDTree
    big = [c for i, c in enumerate(T.C) if i not in gone and c.tag in (0, 3) and len(c.P) > 3]; P, r = np.vstack([c.P for c in big]), np.concatenate([c.r for c in big]); t = cKDTree(P); away = set(); stem = False; free = lambda Q: (lambda d, i: (d - r[i]).min(1))(*t.query(Q, k=40)); lost = []
    for i, c in enumerate(T.C):
        if i in gone or c.tag not in (2, 4): stem = False; continue
        if c.tag == 2:      # the heads of a bud go with it
            if stem: away.add(i); lost.append(c.P)
            continue
        stem = False
        if c.P[:, 1].min() > 4: continue
        d = free(c.P)
        if len(c.P) < 8: stem = d[0] > .12; stem and (away.add(i), lost.append(c.P)); continue
        on = d < .16; run = np.array([on[j:j + 5].all() for j in range(len(on))]); j = int(np.argmax(run)) if run.any() else -1
        if j < 0 or len(c.P) - j < 8: away.add(i); lost.append(c.P); stem = True; continue
        if j: lost.append(c.P[:j]); c.P, c.r = c.P[j:].copy(), c.r[j:].copy(); n_ = P[t.query(c.P[:5])[1]] - c.P[:5]; n_ /= np.linalg.norm(n_, axis=1)[:, None] + 1e-9; c.P[:5] += n_ * np.linspace(.30, 0, 5)[:, None]; c.r[:5] *= np.linspace(.55, 1, 5)
    if lost: L = cKDTree(np.vstack(lost)); T.ends = [e for e in T.ends if e[0][1] > 4 or L.query(e[0])[0] > .16]
    print("young strands that lost their wood", sum(len(T.C[i].P) >= 8 for i in away), "of", sum(c.tag == 4 and len(c.P) >= 8 for c in T.C), "and pieces of buds and heads", sum(len(T.C[i].P) < 8 for i in away)); return away
def reroot(T, rng_=31):
    """Her roots of 2 January 2027 (two judges, 29 Dec: "Many thin roots of one kind lie over the rock and do not seem to carry the trunk"; Gary: "Ok. Proceed."): every strand of her trunk that comes down outside runs on into one of a few main roots (MAINS) instead of a root of its own,
    so that each is as thick as what it carries and grows thinner as its strands end; the main roots go into cracks of the rock, and only a few thin ones lie between. Done when all else has grown: the old roots are grown first and taken away here, or the same numbers would grow another trunk and crown."""
    keep, T.rng = T.rng, np.random.default_rng(rng_); rng = T.rng; wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi; c, s = math.cos(math.radians(STANDS[3])), math.sin(math.radians(STANDS[3])); own = lambda W: np.array([(c * (x - STANDS[0]) + s * (y - STANDS[1]), s * (x - STANDS[0]) - c * (y - STANDS[1])) for x, y in W])
    gone = set(range(*T.grips)) if hasattr(T, "grips") else set(); coming = {k: [] for k in MAINS}; M = {}; lines = []
    for k, (r0, r1, crack, W, forks) in MAINS.items(): W = own(W); M[k] = (*T.main_root(np.vstack([W[0] * .76, W]), r0 * 1.05, r1, crack, within=1.1), math.atan2(W[0][1], W[0][0]))
    down = [(n1, Y, q, math.atan2(Y[-1][2], Y[-1][0])) for n0, n1, Y, q, outward in T.feet if outward]; gone |= {i for n0, n1, _, _, outward in T.feet if outward for i in range(n0, n1)}; full = {k: M[k][1].max() ** 2 for k in M}; full = {k: v / sum(full.values()) * len(down) for k, v in full.items()}
    for j in rng.permutation(len(down)): i, Y, q, a = down[j]; k = min(M, key=lambda k: abs(wr(a - M[k][4])) * 4.2 + 2.6 * len(coming[k]) / full[k]); coming[k].append((i, Y, q, wr(a - M[k][4]) * 4.2))      # to the nearest, and the thick ones get more
    for c_ in T.C:      # the middle of a bundle was broad where it went into the sand, under its many roots: with these gone it lay in the door as a round plate
        if c_.tag == 0 and len(c_.P) > 20 and c_.P[-1][1] < 0 and c_.r[-1] > 1.3 * c_.r[-10]: c_.r[-9:] = np.minimum(c_.r[-9:], c_.r[-10] * 1.1)
    since = len(T.C)
    for k, (X, w, out, m, a0) in M.items():
        n = len(X); L = sorted(coming[k], key=lambda z: z[3]); more = max(9 - len(L), 0); N = len(L) + more; last = rng.permutation(np.linspace(.26, .97, N)); lead = np.arange(N) % 3 == 1; last[lead] = np.maximum(last[lead], rng.uniform(.55, .97, lead.sum())); wide = np.interp(np.linspace(0, 1, n), [0, .10, .30, .55, 1], [1.4, 1.75, 1.6, 1.35, 1.10]); T.bed_of(X, w, wide); slot = [None] * N
        for j, i in enumerate(np.round(np.linspace(0, N - 1, len(L))).astype(int) if L else []): slot[i] = L[j]
        span = [None] * N; alive = np.zeros(n)
        for j, one in enumerate(slot): i0 = int(min((.9 + .75 * abs(one[3]) + rng.uniform(0, .5) + 1.1) / (m[-1] / n), n * .28)) if one else 7; span[j] = (i0, min(max(int(last[j] * n), i0 + 14), n - 2)); alive[span[j][0]:span[j][1]] += 1
        alive = np.convolve(np.pad(alive, 6, mode="edge"), np.ones(13) / 13, "valid")
        for j, one in enumerate(slot):      # those that come down on its right side run along its right side, and so on over its back; where too few come down it has strands of its own
            i, Y, q, e = one or (None, None, None, 0.); i0, i1 = span[j]
            Q, k_ = T.strand_on(X, w, np.pi * (.5 + .76 * (.5 - (j + .5) / N)), np.clip(2.2 / np.maximum(alive, 1), .20, .27) * (rng.uniform(1.30, 1.60) if j % 3 == 1 else rng.uniform(.60, .95)), i0, i1, rng.choice([-1, 1]) * rng.uniform(.3, 1.3), lift=.10 if j % 3 == 1 else -.12, wide=wide)      # every third leads, and the thin ones lie in the folds between: as thick as each other they closed to one smooth skin
            if not one: T.cord(soften(Q, k_), k_, k=.045, fold=(3, .24), tag=3); continue
            t0 = unit(Y[-1] - Y[-3]); t1 = unit(Q[2] - Q[0]); d = np.linalg.norm(Q[0] - Y[-1]); u = np.linspace(0, 1, max(int(d / .15), 4))[1:-1, None]; B = (2 * u ** 3 - 3 * u ** 2 + 1) * Y[-1] + (u ** 3 - 2 * u ** 2 + u) * d * t0 * 1.1 + (3 * u ** 2 - 2 * u ** 3) * Q[0] + (u ** 3 - u ** 2) * d * t1 * 1.1; Z = np.vstack([Y, B, Q]); r = np.r_[q, np.linspace(q[-1], k_[0], len(B)), k_]; T.C[i].P, T.C[i].r = soften(Z, r), r
        lines.append((X, w, int((crack - .10) * n), wide))
        for f, share, W in MAINS[k][4]:      # where it parts
            i = int(f * n); W = own(W); p = X[max(i - 6, 0)][[0, 2]], X[i][[0, 2]]; x, v, o, g = T.main_root(np.vstack([*p, W]), w[i] * share, MAINS[k][1], .55, rise=0., thick=((0, .70), (.10, 1.), (.45, .70), (.78, .42), (1., .15))); x[:6] = X[i - 6:i]; x[1:-1][:14] = soften(x[:16], v[:16])[1:-1]; nn = len(x); wide = np.interp(np.linspace(0, 1, nn), [0, .2, .5, 1], [1.2, 1.5, 1.35, 1.10]); T.bed_of(x, v, wide, k=.18); up = T.frame(X)[1]; g = min(13, n - 1 - i, nn - 7); web = .5 * (x[6:6 + g] + X[i:i + g]); far = np.linalg.norm(x[6:6 + g] - X[i:i + g], axis=1); g = max(int((far < 1.6 * w[i]).sum()), 4); q = w[i] * np.linspace(.62, .20, g); T.cord(soften(web[:g] - up[i:i + g] * (.30 * w[i] + .25 * far[:g, None]), q), q, k=.25, tag=3); lines.append((x, v, int(.45 * nn), wide))
            for j, b in enumerate(rng.permutation(np.linspace(.35, .92, 5))): q, r = T.strand_on(x, v, np.pi * (.5 + .58 * ((j + .5) / 5 - .5)), (.35, .34)[j % 2] * rng.uniform(.9, 1.1), 2, max(int(b * nn), 16), rng.choice([-1, 1]) * rng.uniform(.1, .5), lift=(-.10, -.04, .02, -.04, -.10)[j], wide=wide); T.cord(soften(q, r), r, k=.045, fold=(3, .24), tag=3)
    for k, f, side, reach, r in THIN: X, w, out, m, a0 = M[k]; i = int(f * len(X)); d = unit(X[i + 4] - X[i - 4]); e = side * rng.uniform(.65, 1.); T.creep(X[i], V(d[0] * math.cos(e) - d[2] * math.sin(e), d[1], d[0] * math.sin(e) + d[2] * math.cos(e)), reach, r)
    for X, w, *_ in list(lines):      # before the rock takes it a root lets fingers go, each into a joint of its own: without them it was an arm laid in a gap
        side = rng.choice([-1, 1]); n = len(X)
        for f in (.52, .68): i = int((f + rng.uniform(-.04, .04)) * n); d = unit(X[min(i + 4, n - 1)] - X[i - 4]); e = side * rng.uniform(.45, .85); side = -side; T.creep(X[i], V(d[0] * math.cos(e) - d[2] * math.sin(e), d[1], d[0] * math.sin(e) + d[2] * math.cos(e)), rng.uniform(1.2, 2.1), max(w[i] * rng.uniform(.36, .52), .055), k=.14)
    if FINE: fine(T, lines, rng)
    for q in T.C: q.hem = .004      # thick wood lies on the rock with a clean edge: a crust round it, however narrow, looked like melted wax (the stone's shader paints one: crust_map.py)
    T.kin(since); open_ways(T, T.homes, clear=.90, only=[T.C[i] for L in coming.values() for i, *_ in L] + T.C[since:]); gone |= seat_young(T, gone); T.C = [q for i, q in enumerate(T.C) if i not in gone]; T.rng = keep; T.mains = lines; print("main roots", len(MAINS), "with", {k: len(v) for k, v in coming.items()}, "strands; old roots taken away", len(gone)); return T

FINE = True
def fine(T, lines, rng):
    """the finer web that grows out of the main roots (two judges, 2 Jan, on few thick ones alone: "isolated roots stand on the rock like legs"; "the dense web carries the weight"): each lets branches go to both sides, half as thick as itself and less, and these branch once more. They keep away from each other and never cross: crossing, they were a tangle of strings"""
    from scipy.spatial import cKDTree
    mx, mw, mb = np.vstack([X for X, *_ in lines]), np.concatenate([w for _, w, *_ in lines]), np.concatenate([w * ((b - .62) * .8 + .46) for _, w, _, b in lines]); t = cKDTree(mx); st = lambda x: x * x * (3 - 2 * x)
    def up(Q): d, i = t.query(Q, k=6); return (np.minimum(.40 * mw[i], .31) * st(np.clip(1 - (d - mb[i] - .10) / (.22 + 1.28 * mw[i]), 0, 1))).max(1)
    grown = [X for X, *_ in lines]; todo = []
    for a, (X, w, i0, b) in enumerate(lines):
        L = .12 * len(X); n = len(X); side = rng.choice([-1, 1]); F = np.linspace(.20, .66, 4 if L > 9 else 2)
        for f in F: i = int((f + rng.uniform(-.03, .03)) * n); todo.append((1, a, i, side, np.clip(.66 * L * (1 - f) * rng.uniform(.8, 1.2), 2., 6.5), max(w[i] * rng.uniform(.30, .44), .10))); side = -side
    while todo:      # the thickest first: they take the best places
        todo.sort(key=lambda z: (z[0], -z[5])); order, a, i, side, reach, r = todo.pop(0); X = grown[a]; d = unit(X[min(i + 4, len(X) - 1)] - X[max(i - 4, 0)]); e = side * rng.uniform(.42, .75); far = cKDTree(np.vstack([Y if j != a else Y[:max(i - 12, 0)] if i > 12 else Y[-1:] for j, Y in enumerate(grown)]))
        got = T.creep(X[i], V(d[0] * math.cos(e) - d[2] * math.sin(e), d[1], d[0] * math.sin(e) + d[2] * math.cos(e)), reach, r, k=.16, shy=(far, .75 if order == 1 else .5, .9 if order == 1 else .6), up=up)
        if got is None: continue
        x, v = got; grown.append(x); lines.append((x, v, len(x), np.full(len(x), 1.1)))      # (its place in a crack, len(x) = none: the rock grows over its tip instead)
        if order == 1 and len(x) > 22: i = int(rng.uniform(.34, .52) * len(x)); todo.append((2, len(grown) - 1, i, -side, reach * rng.uniform(.40, .60), max(v[i] * .66, .065)))
    print("roots and their branches", len(lines))

def ways_out(T, path):      # where the stone begins to hold each main root, for the cracks they go into (tools/rock_cast/root_cracks.py), in the level's metres
    c, s = math.cos(math.radians(STANDS[3])), math.sin(math.radians(STANDS[3])); lev = lambda V: np.c_[STANDS[0] + c * V[:, 0] + s * V[:, 2], STANDS[1] + s * V[:, 0] - c * V[:, 2], STANDS[2] + V[:, 1]]; M = T.mains; np.savez(path, X=np.vstack([lev(X)[i:] for X, w, i, _ in M]), r=np.concatenate([w[i:] for X, w, i, _ in M]), k=np.repeat(np.arange(len(M)), [len(X) - i for X, w, i, _ in M]), XA=np.vstack([lev(X) for X, *_ in M]), wa=np.concatenate([w for _, w, *_ in M]), ba=np.concatenate([w * ((b - .62) * .8 + .46) for _, w, _, b in M]), ma=np.concatenate([np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))] for X, *_ in M]), ta=np.concatenate([np.clip(1 - .12 * np.arange(len(X))[::-1] / .45, 0, 1) * (i == len(X)) for X, _, i, _ in M]))      # XA, wa, ba, ma: all of every root, its radius, half its breadth, metres along it, for the rock that rises round it; ta: 0 to 1 over the last half metre of the finer ones, whose tips it covers

def ways_of(H): H = {k: V(*v) for k, v in H.items()}; line = lambda *q: np.vstack([np.linspace(a, b, 30) for a, b in zip(q, q[1:])]); return np.vstack([line(H["door_a"] * [1.7, 1, 1.7], H["door_a"], H["heart"], H["door_b"], H["door_b"] * [1.7, 1, 1.7]), line(H["heart"], H["chimney"])])      # door, heart, door, and up the chimney
def open_ways(T, H, since=0, clear=.84, only=None):      # who lives in her keeps her ways open: no strand grows into them
    from scipy.spatial import cKDTree
    free = ways_of(H); near_ = cKDTree(free)
    for c in only or T.C[since:]:
        for _ in range(4):      # (once was not enough for a thick root whose neighbours along its length held it back: 54 cm were left of a door)
            d, i = near_.query(c.P); push = np.clip(clear + c.r - d, 0, .5)
            if not (since or only or len(c.P) > 3) or push.max() < .01: break
            w = push[:, None] * (c.P - free[i]) / (d[:, None] + 1e-6); w = np.apply_along_axis(lambda x: np.convolve(np.pad(x, 2, mode="edge"), [.1, .2, .4, .2, .1], "valid"), 0, w); c.P = c.P + w

def years(T, h=.10):      # what the years left on her: read off the skin of a first, coarse growing. -> the hollows
    rng = np.random.default_rng(5); T.homes = homes(T); tags = np.array([c.tag for c in T.C]); P, F, N, W, _ = cords.skin(T.C, h, floor=-.9); S = settle.Skin(P, N, W, tags); g = T.ground(P[:, 0], P[:, 2]); up = P[:, 1] - g; q = P[:, [0, 2]] - axis(P[:, 1])[:, [0, 2]]; r = np.linalg.norm(q, axis=1); inside = (r < R(P[:, 1]) - .2) & (P[:, 1] < 7.5 + LIFT); wood = S.tag != 2; way = np.min([np.linalg.norm(P - np.array(T.homes[k]), axis=1) for k in ("door_a", "door_b", "heart", "chimney")], axis=0) > 1.75
    holes = []; old = wood & way & ~inside
    for k, (y0, y1, a, rr) in enumerate(((2.6, 5.2, "fall", .46), (8.8, 13.0, None, .34), (8.8, 13.0, "right", .30))):      # limbs that broke: far out on the limb that lay down, one high up on the other side (two side by side on the bend of a limb looked like the eyes of an eel); only where the wood is broad and even (on a single strand the collar stood out like a handle)
        w = old & (up > y0) & (up < y1) & (S.join < .35); w &= (np.abs((np.arctan2(q[:, 1], q[:, 0]) - a + math.pi) % (2 * math.pi) - math.pi) < .22) & (r < R(P[:, 1]) + 2) if isinstance(a, float) else (r > 5) & (N[:, 1] < .5) & (N[:, 1] > -.3) & (P[:, 0] > 10.5 if a == "fall" else P[:, 0] > 4. if a == "right" else P[:, 0] < -2.5)
        c = np.flatnonzero(w); c = rng.choice(c, min(len(c), 500), False)
        if not len(c): print("no place for scar", k); continue
        even_ = [np.linalg.norm(N[S.t.query_ball_point(P[j], rr * 1.7)].mean(0)) for j in c]; i = c[int(np.argmax(even_))]; near = S.t.query_ball_point(P[i], rr); n = settle.unit(N[near].mean(0)); holes.append(settle.scar(T, P[i], n, rr, rng)); T.homes["scar_%d" % k] = (P[i] + n * .5).round(2).tolist()
    foot = np.hypot(q[:, 0], q[:, 1]); doors = [(np.array(T.homes[k]) * [f, 1, f], d) for k in ("door_a", "door_b") for f, d in ((.78, 1.15), (1., 1.3), (1.25, 1.35))] + [(q, .98) for q in ways_of(T.homes)[::4]]      # (pressed out of a way after they had grown, they lay in the wood as red stains)
    def up_her(p, n, turn): d = p[[0, 2]] - axis(np.array([p[1]]))[0][[0, 2]]; e = d / (np.linalg.norm(d) + 1e-6); k = math.exp(-max(p[1], 0) / 1.1); return V(-1.5 * k * e[0] - .55 * turn * e[1], 1., -1.5 * k * e[1] + .55 * turn * e[0])
    def along_limb(p, n, turn): i = int(np.clip(np.argmin(np.linalg.norm(T.fall - p, axis=1)), 1, len(T.fall) - 2)); t = settle.unit(T.fall[i - 1] - T.fall[i + 1]); return t + .5 * turn * np.cross(t, n)
    at = np.arctan2(q[:, 1], q[:, 0]); jamb = np.min([np.abs(np.abs((at - d + math.pi) % (2 * math.pi) - math.pi) - .58) for d in DOORS], axis=0) < .10; sand = (up > .02) & (up < .35) & (N[:, 1] > .1) & np.isin(S.tag, (0, 3)); settle.climbers(T, S, (sand & (foot > 4.2) & (foot < 6.6) & (P[:, 0] < 5.5) & np.all([np.linalg.norm(P - c, axis=1) > d + .1 for c, d in doors[:6]], axis=0)) * (1. + (5 if getattr(T.ground, 'body', None) is None else 2) * jamb), 36 if getattr(T.ground, 'body', None) is None else 30, rng, up_her, shun=doors, apart=.85, long=(4.5, 14.5), thick=(.07, .145))
    settle.climbers(T, S, sand & (P[:, 0] > 9.5) & (P[:, 0] < 15.5) & (np.linalg.norm(P[:, None, [0, 2]] - T.fall[None, ::4, [0, 2]], axis=2).min(1) < 1.8), 9, rng, along_limb, shun=[(np.array(T.homes["scar_0"]), 1.0)] if "scar_0" in T.homes else (), apart=1.25, long=(3.5, 8.0), thick=(.06, .125))
    low = np.clip(1 - np.maximum(up - 5, 0) / 7, .15, 1); n0 = len(T.C); settle.buds(T, S, (old & (up > .25) & (N[:, 1] > -.4)) * (.04 + S.join ** 1.5) * low, 26, rng, big=(.24, .42)); n1 = len(T.C); on = np.abs(P[:, 0] - 11) < 7
    settle.shoots(T, S, (old & (up > 1.2) & (up < 12) & (N[:, 1] > .45)) * (.3 + S.join) * (1 + 1.5 * on), 34, rng)
    if getattr(T.ground, "body", None) is not None:      # her roots over the rock stay bare: red heads out there drew the eye before she did
        out = lambda q: q[1] < 1.6 and math.hypot(q[0], q[2]) > 5.6; T.C = [c for i, c in enumerate(T.C) if not (n0 <= i < n1 and out(c.P[0]))]; T.ends = [e for e in T.ends if not out(e[0])]
    return holes

def homes(T): return homes_of(T.fall, T.fw)
def homes_of(f, fw):      # named places for animals and for her, metres in her own frame (y up, foot at 0)
    p = lambda a, d, y: [round(math.cos(a) * d, 2), y, round(math.sin(a) * d, 2)]; i = int(.40 * len(f)); under = f[i]; j = int(np.argmin(f[8:-8, 1])) + 8
    return dict(heart=[-.1, 1.4, .05], bed=p(1.0, 1.55, .2), door_a=p(DOOR_A, 3.45, 1.15), door_b=p(DOOR_B, 3.45, 1.15), chimney=[-.95, 9.0, .4], above=[-1.4, 11.4, .5], under_the_elbow=[round(under[0] - .8, 2), 1.5, round(under[2], 2)], elbow=[round(f[j][0], 2), round(f[j][1] + fw[j] + .35, 2), round(f[j][2], 2)], crown=[-2.5, 19.6, -1.8], shoulders=[[-3.4, 6.6 + LIFT, 2.2], [2.7, 7.0 + LIFT, 3.0], [3.4, 6.6 + LIFT, -1.6], [-2.6, 7.2 + LIFT, -3.0]])

if __name__ == "__main__":
    out = sys.argv[1]; h = float(sys.argv[2]) if len(sys.argv) > 2 else .05; os.makedirs(out, exist_ok=True); t0 = time.time(); T = grandmother(); n = len(T.C); holes = years(T); open_ways(T, T.homes, n, .85); reroot(T) if os.environ.get("GIANT_GROUND") else None; print(T.info, len(T.C), round(time.time() - t0, 1), flush=True); V_, F, N, W, S = cords.skin(T.C, h, holes=holes, floor=-3.6 if rock_at(STANDS) else -.9, rock=rock_at(STANDS)); V_ = lip(no_scraps(cords.relax(V_, F), F, STANDS), F, STANDS); print("skin", len(V_), len(F), round(time.time() - t0, 1), "s size", np.ptp(V_, 0).round(1))
    ways_out(T, os.path.join(out, "ways.npz")) if hasattr(T, "mains") else None; json.dump(dict(homes=T.homes, info=T.info), open(os.path.join(out, "grandmother.json"), "w"), indent=1)
    C = np.tile([.5, .5, .5], (len(V_), 1)); np.savez(os.path.join(out, "grandmother.npz"), V=V_.astype("f4"), F=F.astype("i4"), N=N.astype("f4"), C=C.astype("f4"), W=W.astype("i4"), S=S.astype("f4"), **cords.Strands(T.C).save(), tag_of=np.array([c.tag for c in T.C], "i1"), kin_of=np.array([c.kin for c in T.C], "i4"), stand=np.array(STANDS, "f4"), tips=np.array([np.r_[p, r] for p, r in T.ends], "f4"), room=np.array([[k, *axis(np.array([k]))[0][[0, 2]], min(R(k), 3.75)] for k in np.arange(-.6, 8. + LIFT, .2)], "f4"))      # room: her hollow, level by level: height, middle, how far out her wall stands (at the sand not to where her feet spread: the creases under them shone like her room)

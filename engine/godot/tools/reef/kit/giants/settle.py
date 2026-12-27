"""settle.py 0.1.0 (giant tree thread, 27 Dec 2026): what the years leave on a giant once it stands. It reads the skin of a first, coarse growing and answers with more cords and hollows for the second.
A giant made only of its big strands looks cast yesterday. Real old corals: limbs that broke and healed to a lipped stub, young shoots where light falls on old wood, and crowds of round young polyp houses where strands meet.
All of it gathers at joins, shoulders and feet; the big backs stay calm (plans/look/STYLE.md)."""
import math
import numpy as np
from scipy.spatial import cKDTree
from cords import Cord, ball
from grow import V, unit, curve, crook, across, even, soften, wander, size, R_END

class Skin:
    """the first skin as a place to settle on: points, outward ways, whose they are, how much they lie in a join (0 a free back .. 1 between strands)"""
    def __init__(s, P, N, W, tags):
        s.P, s.N, s.W, s.tag = P, N, W, tags[W]; s.t = cKDTree(P); g = np.random.default_rng(0); q = P + N * .30; d = s.t.query(q, workers=-1)[0]; s.join = np.clip(1 - d / .30, 0, 1)      # 30 cm out from a free back there is only water; in a join there is the next strand
    def pick(s, w, rng, apart, n):      # n points by weight w, at least `apart` m from each other
        out = []; p = w / w.sum(); c = rng.choice(len(p), min(n * 40, int((p > 0).sum())), False, p)
        for i in c:
            if all(np.linalg.norm(s.P[i] - s.P[j]) > apart for j in out): out.append(i)
            if len(out) == n: break
        return out

def buds(T, S, w, families, rng, many=(2, 6), big=(.17, .40)):
    """living heads that sit on old wood without a stem: the largest in the join, smaller ones round it. (Loose single knobs were tried first: at this size they read as dirt.)"""
    for i in S.pick(w, rng, 1.6, families):
        since = len(T.C); j = np.array(S.t.query_ball_point(S.P[i], .85)); j = j[S.N[j] @ S.N[i] > -.2]; k = np.exp(-(np.linalg.norm(S.P[j] - S.P[i], axis=1) / .45) ** 2) * (.3 + S.join[j]); got = []; n = int(rng.integers(*many))
        for q in rng.choice(len(j), min(len(j), 60), False, k / k.sum()):
            R = big[0] + (big[1] - big[0]) * rng.power(.8) * (1. if not got else .72)
            if any(np.linalg.norm(S.P[j[q]] - c) < .95 * (R + r) for c, r in got): continue
            p, v = S.P[j[q]], S.N[j[q]]; got.append((p, R)); c = p + v * R * .30; T.C.append(ball(c, R * .80, .25, 1)); m = int(rng.integers(8, 14)); e1 = unit(np.cross(v, [.3, .2, .9])); e2 = np.cross(v, e1); a0 = rng.uniform(0, 6.28)
            for x in range(m): z = 1 - (x + .5) / m * .95; a = 2.39996 * x + a0; o = math.sqrt(1 - z * z); d = v * z + (e1 * math.cos(a) + e2 * math.sin(a)) * o; r = R * rng.uniform(.30, .42); T.C.append(ball(c + d * R * .86, r, .14, 2)); T.ends.append((c + d * (R * .86 + r * .8), r))
            if len(got) == n: break
        T.kin(since)

def bushes(T, S, w, families, rng, many=(1, 4), big=(.35, .8)):
    """small bushes of fine twigs straight out of the old bark, where light falls (veins.py twigs): new life on her. As thick shoots with heads they were hands holding on to her"""
    for i in S.pick(w, rng, 1.5, families):
        near = np.array(S.t.query_ball_point(S.P[i], .40))
        for q in rng.choice(near, int(rng.integers(*many)), False): p, n = S.P[q], unit(S.N[S.t.query_ball_point(S.P[q], .15)].mean(0)); T.tops.append((np.array([p - n * .16, p - n * .08, p - n * .01]), unit(n * .8 + V(0, .7, 0) + rng.normal(0, .15, 3)), unit(n * [1, .3, 1]), rng.uniform(*big), -1 - int(S.W[q]))); T.ends.append((p + n * .05, .10))

def shoots(T, S, w, families, rng, tall=(.5, 1.5), many=(2, 6)):
    """young shoots on old wood, where light falls: each one a small tree of its own kind"""
    for i in S.pick(w, rng, 1.6, families):
        since = len(T.C); near = np.array(S.t.query_ball_point(S.P[i], .55)); H = rng.uniform(*tall)
        for q in rng.choice(near, int(rng.integers(*many)), False):
            p, n = S.P[q], S.N[q]; h = H * rng.uniform(.45, 1.); t = unit(n * .55 + V(0, 1.0, 0) + rng.normal(0, .22, 3)); a = R_END * rng.uniform(.52, .72) * (h / .8) ** .3; e = p + n * .1 + t * h; X = crook(curve([p - n * a * 1.2, p + n * h * .28, e]), rng, .05, .7); T.cord(X, np.linspace(a * 1.35, a * .85, len(X)), k=.6, tag=1); T.head(X, unit(X[-1] - X[-2]), p, rng.uniform(.38, .55))
            if h > .5:
                for _ in range(rng.integers(2, 4)): m = X[int(len(X) * rng.uniform(.4, .75))]; e = m + unit(rng.normal(0, .6, 3) + V(0, .8, 0) + n * .5) * h * .45; Y = curve([m, (m + e) / 2 + n * .05, e], .12); T.cord(Y, a * .75, k=.5, tag=1); T.head(Y, unit(Y[-1] - Y[-2]), p, .36)
        T.kin(since)

def climbers(T, S, w, many, rng, way, shun=(), apart=1.0, long=(4.0, 10.5), thick=(.095, .20), heads=1., berth=.55, forks=9):
    """young strands that climb the old wood out of the sand, wind round it, part, and end in a small head or sink back in. Without them old wood is one large smooth form, and that close up reads as a thigh.
    way(p, n, turn) -> where they strive, at a point of the skin; most turn the same way round her, some against it and cross the others. heads: how many and how large the living heads on them (1: as the Grandmother's). berth: how far (m) each keeps off those before it. forks: how often one may part. shun: places (point, metres) that stay free: her doors"""
    st = .16; laid = np.zeros((0, 3))
    for i in S.pick(w, rng, apart, many):
        since = len(T.C); turn = 1. if rng.random() < .75 else -1.; todo = [(S.P[i], None, rng.uniform(*thick), rng.uniform(*long), 0)]
        while todo:
            p, t, r, L, depth = todo.pop(); others = cKDTree(laid) if len(laid) else None; n = max(int(L / st), 6); bend = .20 * wander(n, rng, 1.3, st); X = []; fork = [] if depth > min(forks, 1) or L < 1.6 else [int(n * f) for f in rng.uniform(.22, .72, 1 + (L > 3.5) + (L > 7))][:forks]
            for m in range(n):
                near = S.t.query_ball_point(p, .24); k = S.t.query(p)[1]; q, v = S.P[k], unit(S.N[near].mean(0)) if near else S.N[k]; lift = max(((S.P[near] - q) @ v).max(), 0) if near else 0
                if len(X) > 4 and any(np.linalg.norm(q - c) < d for c, d in shun): break
                X.append(q + v * (r * .38 + .55 * min(lift, .16))); g = way(q, v, turn); g = unit(g - v * (g @ v)); c = others.query_ball_point(q, berth) if others and m > 5 else ()
                if len(c): c = laid[c]; e = q - c[np.argmin(np.linalg.norm(c - q, axis=1))]; e = e - v * (e @ v); g = unit(g + 1.6 * unit(e) * max(1 - np.linalg.norm(e) / berth, 0))      # it keeps off the strands before it (left to themselves they all ran together into one orange lump)
                t = g if t is None else unit(.74 * t + .26 * g)
                t = unit(t - v * (t @ v) + np.cross(v, t) * bend[m]); p = q + t * st
                if m in fork and (L - m * st) > 2.2: todo.append((p, unit(t + np.cross(v, t) * rng.choice([-1, 1]) * rng.uniform(.32, .62)), r * rng.uniform(.62, .85), (L - m * st) * rng.uniform(.65, 1.), depth + 1))
            if len(X) < 8: continue      # (stopped at a door at once)
            X = np.array(X); u = np.linspace(0, 1, len(X)); tips = rng.random() < (.65 if depth else .35) * (.4 + .6 * heads) and (heads >= 1 or X[-1][1] > T.ground(X[-1][0], X[-1][2])[0] + .8); k = np.maximum(r * (1.12 - .42 * u ** 1.2) * (1. if tips else np.interp(u, [.45, .9, 1], [1, .42, .3])), .06) * (1 + .12 * wander(len(X), rng, .8, st))
            for _ in range(3): X[1:-1] = .5 * X[1:-1] + .25 * (X[:-2] + X[2:])
            if not depth: X[0] -= [0, .25, 0]
            if tips: X = np.vstack([X, X[-1] + (v * .7 + V(0, .5, 0) + t * .4) * rng.uniform(.10, .26)]); k = np.r_[k, k[-1]]
            else: j = min(max(len(X) // 3, 3), 6); X[-j:] -= v * np.maximum(k[-j:, None], .09) * np.linspace(0, 2.4, j)[:, None] ** 1.3      # it thins out and sinks in (cut off full and round it looked like a tongue), and within a metre: where it lay level with the wood for longer its colour was a red stain
            T.cord(X, k, k=.42, tag=4); laid = np.vstack([laid, X])
            for m in np.flatnonzero(rng.random(len(X)) < .03 * heads):      # and buds along it, more where it is old: a strand without them looked poured
                if not 3 < m < len(X) - 5 or (heads < 1 and X[m][1] < T.ground(X[m][0], X[m][2])[0] + .9): continue
                h = S.t.query(X[m])[1]; v_ = S.N[h]; d = unit(v_ + .8 * rng.choice([-1, 1]) * np.cross(v_, unit(X[m + 1] - X[m - 1])) + V(0, .5, 0)); b = rng.uniform(.10, .34); Y = np.array([X[m], X[m] + d * (k[m] + b * .5), X[m] + d * (k[m] + b * .6) + V(0, b * .4, 0)]); T.cord(Y, np.array([k[m] * .8, .062, .058]), k=.4, tag=4); T.head(Y, unit(Y[-1] - Y[-2]), X[m] - v_, rng.uniform(.30, .52) * (.7 + .3 * heads))
            if tips: T.head(X, unit(X[-1] - X[-2]), S.P[k_ := S.t.query(X[-1])[1]] - S.N[k_], rng.uniform(.6, .95) * (.6 + .4 * heads))
        T.kin(since)

def scar(T, p, n, r, rng, deep=.45):
    """where a limb broke off long ago: the wood closed over it from all sides to a low collar round a hollow. (Long stubs were tried first: they read as pipes.) -> the hollow"""
    u = unit(np.cross(n, [.2, .3, .9])); v = np.cross(n, u); a0 = rng.uniform(0, 6.28); w = np.linspace(0, 2 * math.pi, 30); oval = 1 + .34 * np.cos(2 * (w - a0)) + .13 * np.sin(3 * w + a0) + .06 * np.sin(5 * w)
    for k, (d, up, t) in enumerate(((1.05, -.12, .26),)): X = p + n * r * up + (u * np.cos(w)[:, None] + v * np.sin(w)[:, None]) * (r * d * oval)[:, None]; T.cord(X, r * t * (1 + .28 * np.sin(w * 2 + a0 + k) * (.7 + .3 * np.sin(w))), k=.9, tag=0)
    return (p + n * r * .5 + u * r * .35, p - n * r * deep - u * r * .35, r * .62, r * .34, .20)

# ---- homes (Gary, 27 Dec: "Create more stories within its skin and spaces. It's a home for many, including flora."): each is made by something that happened to her, and is as large as the one who lives in it needs
def broken(T, base, way, L, R, hole, rng, long_side=None, perch_side=1, tag=0):
    """a limb that tore off long ago: a stub of the strands that carried it, torn off unevenly (long on the side it was bent to, there in splinters), its heart rotted out from the end: a hollow. A level side twig, broken too, is a lookout. (Its lookout was a knob on top at first: with the hole and the splinters the whole was the head of a crocodile.)
    base: deep in the trunk; way: where it pointed; L: from base to the torn end; R: its radius; hole (radius, depth). -> the hollow to cut, homes {mouth, way, r, perch}"""
    since = len(T.C); d = unit(way); base = np.asarray(base, float); e1 = unit(np.cross(d, [.13, .97, .2])); e2 = np.cross(d, e1); dn = V(0, -1, 0) if long_side is None else unit(long_side); dn = unit(dn - d * (dn @ d)); m = 11; a0 = rng.uniform(0, 6.28); n = 34; u = np.linspace(0, 1, n); g = np.linspace(-.5, .5, n)
    line = curve([base, base + d * L * .30, base + d * L * .62 - dn * L * .03, base + d * L], L / (n - 1))[:n]; line = np.stack([np.interp(u, np.linspace(0, 1, len(line)), line[:, i]) for i in range(3)], 1); line += (e1 * wander(n, rng, .9, L / n)[:, None] + e2 * wander(n, rng, .9, L / n)[:, None]) * (.10 * np.sin(np.pi * u))[:, None]; ahead = np.gradient(line, axis=0); ahead /= np.linalg.norm(ahead, axis=1)[:, None]; tail = lambda q: np.stack([np.interp(q, u, line[:, i]) for i in range(3)], 1) + ahead[-1] * np.maximum(q - 1, 0)[:, None] * L
    for k in range(m):      # what tore: each strand let go at a place of its own, none in line with its neighbour
        a = a0 + k * 6.2832 / m + rng.normal(0, .10); s = (e1 * math.cos(a) + e2 * math.sin(a)) @ dn; end = .955 + .20 * np.clip((s - .15) / .85, 0, 1) ** 1.3 * rng.uniform(.75, 1.15) + rng.uniform(-.045, .035); q = np.linspace(0, end, n); t = a + .9 * (q - .5) + .12 * wander(n, rng, .9, L / n); o_ = e1 * np.cos(t)[:, None] + e2 * np.sin(t)[:, None]; wide = R * np.interp(q, [0, .30, .55, .85, 1.2], [1.05, 1.02, .96, .98, 1.04]) * (1 + .08 * wander(n, rng, .7, L / n)); r = R * rng.uniform(.25, .36); X = tail(q) + o_ * (wide - r)[:, None]; w = r * np.interp(q / end, [0, .5, .74, .90, 1], [1.1, 1.0, .86, .50, .16]) if s > .15 else r * np.interp(q / end, [0, .5, .92, .98, 1], [1.1, 1.0, .92, .72, .45]); T.cord(X, np.maximum(w, .034), k=.26, fold=(3, .22), tag=tag)
    for k in range(7):      # and the shards between them, thin, on the side it was bent to (a ring of even stumps was a tooth)
        a = rng.normal(0, .75); o_ = dn * math.cos(a) + np.cross(d, dn) * math.sin(a); e_ = rng.uniform(1.0, 1.19); q = np.linspace(.80, e_, 12); X = tail(q) + o_ * (R * rng.uniform(.62, .98) + (q - .8)[:, None] * L * rng.uniform(-.05, .16)); T.cord(X, np.interp(np.linspace(0, 1, 12), [0, .5, 1], [.060, .046, .030]), k=.10, fold=(0, 0), tag=tag)
    j = int(.80 * n); T.cord(line[:j], R * np.interp(u[:j], [0, .3, .7, .8], [.90, .80, .70, .60]), k=.3, tag=tag); up = unit(V(0, 1, 0) - ahead[-1] * ahead[-1][1]); side = unit(np.cross(V(0, 1, 0), d)) * (1 if perch_side > 0 else -1); i = int(.70 * n); tw = np.array([line[i] + side * R * .4, line[i] + side * R * 1.0 + V(0, .06, 0), line[i] + side * (R + .22) + V(0, .10, 0), line[i] + side * (R + .42) + V(0, .105, 0) + d * .05]); Y = curve(tw, .08); T.cord(Y, np.interp(np.linspace(0, 1, len(Y)), [0, .5, .9, 1], [.105, .082, .066, .040]), k=.8, fold=(3, .20), tag=tag); T.cord(curve(np.array([Y[int(.62 * len(Y))], Y[int(.62 * len(Y))] + V(0, .09, 0) + side * .05, Y[int(.62 * len(Y))] + V(0, .17, 0) + side * .14]), .05), .036, k=.5, tag=tag)      # a side twig, broken too: level, as thick as a wrist, a lookout for a fish that sits
    T.kin(since); r, deep = hole; h = ahead[-3]; mouth = line[-1]; return (mouth + h * .6, mouth - h * deep, r * 1.15, r * .80, .06), dict(mouth=mouth, way=h, r=r, deep=deep, perch=tw[-1] - side * .10 + V(0, .08, 0))

def cup(T, p, n, R, rng, tag=0):
    """a nest of roots: strands that once grew round something soft (a sponge, long gone) and closed again beyond it: a basket on her bark, open to the light. (As a burl of round lobes it was a toad.)
    -> the hollow to cut, homes {bed, r, lip}"""
    since = len(T.C); out = unit(np.asarray(n, float) * [1, 0, 1]); side = np.cross(V(0, 1, 0), out); p = np.asarray(p, float); c = p + out * R * .62; lean = rng.choice([-1, 1])
    for k, (h, wide, r) in enumerate(((.02, 1.10, .15), (-.06, 1.06, .13), (-.20, 1.08, .16), (-.30, 1.00, .12), (-.44, 1.0, .17), (-.56, .90, .13), (-.70, .80, .17), (-.84, .62, .15), (-1.02, .42, .16))):
        a = np.linspace(-.12, 1.12, 16) * np.pi; tilt = lean * (.46 if k % 2 else -.20) + rng.uniform(-.10, .10); x = np.cos(a) * wide * rng.uniform(.95, 1.05); y = h + tilt * x + .07 * wander(16, rng, .5, .1) - .16 * np.sin(np.clip(a, 0, np.pi)); z = np.sin(a) * wide * rng.uniform(.98, 1.12); X = c + R * (side * x[:, None] + out * (z - .22)[:, None] + V(0, 1, 0) * y[:, None]); g = lean * (1 if k % 2 else -1); up_, dn_ = (0, -1) if g > 0 else (-1, 0)      # one end comes down out of the bark, the other runs on down it
        def tail(e, i, u): b = X[e] - out * R * (.42 * i + .10 * i * i) + V(0, 1, 0) * u * R * i * .42 + side * np.sign(x[e]) * R * .10 * i; return b
        A = [tail(0, i, 1 if up_ == 0 else -1) for i in (3, 2, 1)]; B = [tail(-1, i, 1 if up_ == -1 else -1) for i in (1, 2, 3)]; Y = curve(np.vstack([A, X[1:-1:2], B]), .09); w = R * r * np.interp(np.linspace(0, 1, len(Y)), [0, .2, .5, .8, 1], [.8, 1., 1.05, 1., .6] if g > 0 else [.6, 1., 1.05, 1., .8]) * (1 + .16 * wander(len(Y), rng, .5, .09)); T.cord(soften(Y, w), w, k=.12, fold=(3, .16), tag=tag)
    T.C.append(ball(c - V(0, R * .40, 0) - out * R * .10, R * .62, .5, tag)); T.C.append(ball(c - V(0, R * .20, 0) - out * R * .45, R * .62, .5, tag)); T.kin(since)      # (a shallow bowl: in a deep one she who lives there could not be seen from the way)
    return (c + V(0, R * 1.30, 0) + out * R * .85, c + V(0, R * .34, 0) + out * R * .04, R * .84, R * .62, .06), dict(bed=c - V(0, R * .26, 0), r=R * .70, lip=c + out * R * .92 + V(0, R * .16, 0), way=out)

# ---- age (Gary, 27 Dec: "The tree should show its age"): an old tree dies in strips and lives on in the rest. Where a limb tore off or a root starved, the strand between them died with it: its bark fell long ago, the wood stands bare, dry and furrowed, a little sunk, and the living wood on both sides swells over its edges year by year without ever closing. (Bristlecone pines and yews do it; so do old corals, whose dead sides the living skin creeps over again.)
def dies(T, b, y0, y1, rng, sink=.34, lip=.15, wide=1.05, top=1.5, foot=.7):
    """b: a strand of her trunk (sisters.py one: line, r, cords, axis; "with": the cords of a neighbour that lies on the same place); dead from y0 to y1 m, closing over `top` m above and `foot` m below. -> the strip for the paint: a row (point, way out, half width, how dead) for every step of it; the lips' cords are in T.lips"""
    L, f, X = b["line"], b["r"], b["axis"]; tr = cKDTree(X); ax = np.gradient(X, axis=0); ax /= np.linalg.norm(ax, axis=1)[:, None]; S = lambda x: (lambda t: t * t * (3 - 2 * t))(np.clip(x, 0, 1)); dead = lambda y: S((y - y0) / foot) * S((y1 - y) / top)
    def way(P): i = tr.query(P)[1]; o = P - X[i]; o = o - (o * ax[i]).sum(1)[:, None] * ax[i]; return i, o / (np.linalg.norm(o, axis=1)[:, None] + 1e-9)
    for c in [c for a_, b_ in (b["cords"], *b.get("with", ())) for c in T.C[a_:b_]]:
        g = dead(c.P[:, 1])
        if g.max() < .05 or len(c.P) < 4: continue
        c.P = c.P - way(c.P)[1] * (sink * f * g)[:, None]; c.r = c.r * (1 - .20 * g); c.k = .05; c.fold = (6, .34); c.out = None
    L, r_ = even(L, .10, np.full(len(L), f)); m = (L[:, 1] > y0 - .15) & (L[:, 1] < y1 + .1) & (np.arange(len(L)) < len(L) - 1); i0, i1 = np.flatnonzero(m)[[0, -1]]; P = L[i0:i1 + 1]; i, o = way(P); side = np.cross(ax[i], o); g = dead(P[:, 1]); half = f * wide * np.sqrt(np.clip(g, 0, 1)) * (1 + .16 * wander(len(P), rng, 1.4, .10)); far = np.linalg.norm(P - X[i], axis=1) + .46 * f; since = len(T.C)
    for q in (-1, 1):
        h = half * (1 + .12 * wander(len(P), rng, .9, .10)) + lip * .55; e = o * far[:, None] + side * (q * h)[:, None]; e = e / np.linalg.norm(e, axis=1)[:, None] * far[:, None]; Y = X[i] + e + o * (.02 * f); w = lip * (.62 + .48 * np.sqrt(np.clip(g, 0, 1))) * (1 + .24 * wander(len(P), rng, .8, .10)); n = min(8, len(Y) // 4); t = np.linspace(1, 0, n); Y[:n] -= o[:n] * (t ** 2 * .30)[:, None]; Y[-n:] -= o[-n:] * (t[::-1] ** 2 * .30)[:, None] * (1 if y0 > .6 else 0); T.cord(soften(Y, w), w, k=.42, fold=(3, .14), tag=0)
    T.lips = getattr(T, "lips", []) + list(range(since, len(T.C))); T.kin(since); return np.c_[P - o * (sink * f * g)[:, None], o, half, g]

def fallen(T, way_, R, rng, tag=0):
    """the limb that tore off lies where it came down, sunk into the sand by its own years, its torn end toward where it came from. way_: points on the ground plane (x, z) from its thin end to the torn one. -> the hollow in its torn end, a home as good as the one above it"""
    since = len(T.C); W_ = curve(np.array([[p[0], 0, p[1]] for p in way_], float), .10); n = len(W_); q = np.linspace(0, 1, n); g = T.ground(W_[:, 0], W_[:, 2]); g = np.convolve(np.pad(g, 6, mode="edge"), np.full(13, 1 / 13), "valid"); w = R * np.interp(q, [0, .25, .5, .78, 1], [.60, .72, .90, .96, 1.04]) * (1 + .10 * wander(n, rng, .8, .1)); X = W_ + V(0, 1, 0) * (g + w * .10 + .20 * R * np.sin(q * 7.5 + 1.2) + .40 * R * np.clip(q - .7, 0, 1) / .3)[:, None]; D, E, F = across(X); m = 9; a0 = rng.uniform(0, 6.28); up = V(0, 1, 0)
    for k in range(m):      # its strands, wound as on the tree; at the torn end each let go at a place of its own
        a = a0 + k * 6.283 / m + 1.7 * q + .25 * wander(n, rng, 1.2, .1); r = w * rng.uniform(.30, .42); Y = X + (E * np.cos(a)[:, None] + F * np.sin(a)[:, None]) * (w - r * .9)[:, None]; e = rng.uniform(-.10, .02) if k % 3 else rng.uniform(.02, .07); L = np.linalg.norm(np.diff(X, axis=0), axis=1).sum()
        if e > 0: t = np.linspace(0, e, max(3, int(e * L / .08)))[1:]; o = unit(Y[-1] - X[-1]); Y = np.vstack([Y, Y[-1] + D[-1] * (t * L)[:, None] + o * (t * L * rng.uniform(-.1, .35))[:, None]]); r = np.r_[r, np.full(len(t), r[-1])]
        else: Y, r = Y[:int(n * (1 + e))], r[:int(n * (1 + e))]
        r = r * np.interp(np.linspace(0, 1, len(r)), [0, .80, .93, 1], [1, .92, .50, .12]); T.cord(Y, np.maximum(r, .030), k=.10, fold=(4, .30), tag=tag)
    for k in range(15):      # and thin shards between them, longest on the side it was bent to (without them the end was the mouth of a pipe)
        a = a0 + k * .419 + rng.normal(0, .12); o = E[-1] * math.cos(a) + F[-1] * math.sin(a); long = rng.uniform(.06, .20) + .26 * max(0., o @ unit(V(.3, 1, 0))) * rng.random(); i = int(.90 * n); t = np.linspace(0, 1, 9)[:, None]; Y = X[i] + (X[-1] - X[i] + D[-1] * long) * t + o * (w[-1] * rng.uniform(.66, .96) * (1 + rng.uniform(-.10, .14) * t)); T.cord(Y, np.interp(t[:, 0], [0, .5, 1], [.056, .040, .014]), k=.08, fold=(0, 0), tag=tag)
    T.cord(X[:int(.88 * n)], (w * .62)[:int(.88 * n)], k=.3, tag=tag)
    for at, turn, long, r0, lift in ((.0, .22, .9, .80, -.16), (.12, -.62, 1.0, .66, .05), (.36, .80, .74, .56, .95), (.40, -.95, .85, .50, .16)):      # and its branches, snapped short: one still stands up like a horn, the rest lie on the sand or end in it
        i = int(at * n); r0 = r0 * w[i]; e = -D[i] * math.cos(turn) + unit(np.cross(up, D[i])) * math.sin(turn); m_ = max(8, int(long / .08)); u = np.linspace(0, 1, m_); Y = X[i] + e * (long * u)[:, None] + up * (lift * long * u ** 1.5)[:, None] + (np.cross(up, e) * wander(m_, rng, .5, .08)[:, None] + up * wander(m_, rng, .6, .08)[:, None]) * (.16 * long * np.sin(np.pi * u))[:, None]; T.cord(Y, r0 * np.interp(u, [0, .15, .7, .94, 1], [1.25, 1, .74, .62, .25]), k=.35, fold=(4, .24), tag=tag)
    T.kin(since); T.downed = getattr(T, "downed", []) + list(range(since, len(T.C))); T.torn = getattr(T, "torn", []) + [dict(X=X, w=w, first=since, m=m, up=unit(V(.3, 1, 0)))]; d = D[-3]; mouth = X[-1]; r = R * .38; return (mouth + d * .5, mouth - d * .75, r * 1.05, r * .75, .05), dict(mouth=mouth, way=d, r=r, deep=.75)

def torn(T, seed=5, thick=.026, apart=.034):
    """the torn ends of what fell, as wood breaks: along its grain. The end is a bundle of fibres side by side, and each let go where it was weakest: neighbours nearly together, so they stay slabs; slab beside slab at quite another length, slanting to a point at one edge; longest on the side it was bent to, thin on the face, stepped toward the heart. (Round strands that each ran out to a tip of its own were the fingers of a dead hand; loose thin splinters round the hole were the teeth of a mouth.)
    To be called when all else has settled: it changes cords where they lie and adds the others behind the last, so nothing that was picked by chance elsewhere falls differently. -> how many it added"""
    rng = np.random.default_rng(seed); had = len(T.C); slab = {}
    for t in getattr(T, "torn", []):
        X, w, up = t["X"], t["w"], t["up"]; D, E, F = across(X); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))] ; s -= s[-1]; R = w[-1]; back = .80; i0 = int(np.searchsorted(s, -back)); at = lambda q: np.stack([np.interp(q, s, X[:, i]) for i in range(3)], 1) + D[-1] * np.maximum(q, 0)[:, None]; side = lambda A, q: np.stack([np.interp(q, s, A[:, i]) for i in range(3)], 1)
        for i in range(t["first"], t["first"] + t["m"]):      # the strands themselves end inside the bundle
            c = T.C[i]; k = c.P[:, :] @ D[-1] < (X[-1] @ D[-1] - .22); k[:4] = True; full = c.r[: int(.75 * len(c.r))][-1]; P = c.P[k]; r = np.maximum(c.r[k], .92 * full * np.linspace(1, .86, k.sum())); r[-3:] *= [.9, .7, .45]; new = type(c)(P, r, c.k, c.fold, c.flat, None, c.tag, c.seed); new.kin = c.kin; T.C[i] = new
        n = 9; b = np.cumsum(rng.uniform(.5, 1.5, n)); b = b / b[-1] * 6.2832; b0 = np.r_[0, b[:-1]]; mid = (b + b0) / 2; o = E[-1] * np.cos(mid)[:, None] + F[-1] * np.sin(mid)[:, None]; g = np.clip(o @ up, 0, 1); tall = .04 + .50 * g ** 1.2 * rng.uniform(.35, 1., n) + rng.uniform(0, .08, n); low = rng.uniform(-.26, -.05, n); skew = np.where(rng.random(n) < .5, rng.uniform(.06, .25, n), rng.uniform(.75, .94, n)); step = rng.uniform(.35, .80, n); rough = np.where(rng.random(97) < .28, rng.uniform(.70, .84, 97), rng.uniform(.95, 1.12, 97)); c_ = np.sort(rng.uniform(0, 6.2832, 34)); small = rng.uniform(0, .075, 35); lean = rng.random(35) < .5; free = list(range(t["first"] + t["m"], t["first"] + t["m"] + 15))
        for f in np.arange(R - thick, .40 * R, -apart * .92):
            many = int(round(6.2832 * f / apart)); a0 = rng.uniform(0, 6.28)
            for i in range(many):
                a = (a0 + 6.2832 * i / many) % 6.2832; j = min(int(np.searchsorted(b, a)), n - 1); x = (a - b0[j]) / (b[j] - b0[j]); tri = x / skew[j] if x < skew[j] else (1 - x) / (1 - skew[j]); e = low[j] + (tall[j] - low[j]) * tri ** 1.15 - (1 - f / R) * step[j] + rng.normal(0, .006); v = int(np.searchsorted(c_, a)); lo_, hi_ = (c_[v - 1] if v else c_[-1] - 6.2832), (c_[v] if v < 34 else c_[0] + 6.2832); u = (a - lo_) / (hi_ - lo_ + 1e-9); e += small[v] * ((u if lean[v] else 1 - u) - .5); e = max(e, -.42); q = np.linspace(-back, e, 14); wind = a + .10 * (q / back); y = f - .07 * np.clip((-.45 - q) / .35, 0, 1) + .02 * np.maximum(q, 0); P = at(q) + (side(E, q) * np.cos(wind)[:, None] + side(F, q) * np.sin(wind)[:, None]) * y[:, None]; r = thick * rough[(i * 7 + int(f * 1000)) % 97] * np.interp(np.linspace(0, 1, 14), [0, .25, .86, 1], [.55, 1, 1, .72])
                new = dict(k=.42, fold=(0, 0), tag=0)
                if free: q_ = free.pop(0); c = Cord(P, r, seed=T.C[q_].seed, **new); c.kin = T.C[q_].kin; T.C[q_] = c
                else: T.cord(P, r, **new).kin = T.C[t["first"]].kin; q_ = len(T.C) - 1
                slab.setdefault((t["first"], j), []).append((e, q_))
    T.downed = getattr(T, "downed", []) + list(range(had, len(T.C))); T.slab = np.arange(len(T.C)); [T.slab.__setitem__([q for _, q in b_], max(b_)[1]) for b_ in slab.values()]; return len(T.C) - had      # slab: whose lines a fibre wears: those of the longest in its slab (each with its own, their borders lay 3 cm apart and the wood was black)

def lay_again(T, V_, F, N, W, S, h, holes):
    """the fallen wood skinned anew, on its own and twice as fine, in place of what lay there. All other points of the skin keep their place and their order"""
    import cords
    old = np.isin(W, T.downed); more = torn(T); ids = np.array(T.downed); L = [T.C[i] for i in ids]; seeds = [c.seed for c in L]
    for j, c in enumerate(L): c.seed += 7919 * int(ids[j] - j)      # (a cord's folds hang on its number)
    v, f, n, w, s = cords.skin(L, h * .45, holes=holes, floor=-1.4); [setattr(c, "seed", q) for c, q in zip(L, seeds)]; v = cords.relax(v, f, 6); at = np.cumsum(~old) - 1; F = at[F[~old[F].any(1)]]; m = int((~old).sum())
    return np.vstack([V_[~old], v]), np.vstack([F, f + m]), np.vstack([N[~old], n]), np.r_[W[~old], T.slab[ids[w]]], np.r_[S[~old], s], more

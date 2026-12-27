"""settle.py 0.1.0 (giant tree thread, 27 Dec 2026): what the years leave on a giant once it stands. It reads the skin of a first, coarse growing and answers with more cords and hollows for the second.
A giant made only of its big strands looks cast yesterday. Real old corals: limbs that broke and healed to a lipped stub, young shoots where light falls on old wood, and crowds of round young polyp houses where strands meet.
All of it gathers at joins, shoulders and feet; the big backs stay calm (plans/look/STYLE.md)."""
import math
import numpy as np
from scipy.spatial import cKDTree
from cords import Cord, ball
from grow import V, unit, curve, crook, soften, wander, size, R_END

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

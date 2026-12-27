"""veins.py 0.1.0 (giant tree thread, 27 Dec 2026): the young net that climbs a giant's old wood, grown on her skin as leaf veins and strangler roots grow.
Gary, 27 Dec: "Vein work can be more refined too. Create more stories within its skin and spaces."
Before (settle.climbers) every strand was laid for itself: as thick at its end as at its foot, seldom parted, joined to nothing: straps. Here nothing is laid. The skin holds places that want life (`wish`), a few strands start from the
sand, and at every step each place pulls the nearest strand toward it (space colonisation: Runions et al. 2005, how leaf veins are grown); a place that is reached pulls no more. So the net is close where life is wanted and leaves the rest
bare; a strand is as thick as what it feeds (r^MURRAY adds up, as in blood vessels and roots); neighbours that meet grow together, as fig roots do. All of it lies as closed tubes half in the skin: painted on the skin itself, whose points stand a hand apart, their colour had a sprayed edge.
grow(P, N, wish, seeds, grain, rng) -> Net;  Net.chains() -> [(points, radii, how young 0..1, order, runs on into another)];  tubes(...) -> a closed mesh for the fine ones"""
import math
import numpy as np
from scipy.spatial import cKDTree
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
STEP, MURRAY, TIP = .085, 2.35, .0085      # m a step; how thicknesses add up; radius of the finest end

class Net:
    def __init__(s): s.P, s.N, s.up, s.root, s.links = [], [], [], [], []      # points, the wood's way out there, whom each grew from, from which seed, late joins (a, b)
    def add(s, p, n, up, root): s.P.append(p); s.N.append(n); s.up.append(up); s.root.append(root); return len(s.P) - 1
    def weigh(s, tip=TIP, most=.125):
        n = len(s.P); up = np.array(s.up); feed = np.zeros(n); kids = np.bincount(up[up >= 0], minlength=n)
        for i in range(n - 1, -1, -1):
            if kids[i] == 0: feed[i] = tip ** MURRAY
            if up[i] >= 0: feed[up[i]] += feed[i]
        s.r = np.minimum(feed ** (1 / MURRAY), most); far = np.zeros(n)      # far: m to the youngest end it feeds
        for i in range(n - 1, -1, -1):
            if up[i] >= 0: far[up[i]] = max(far[up[i]], far[i] + np.linalg.norm(s.P[i] - s.P[up[i]]))
        s.far = far; return s
    def chains(s):
        """each strand from where it leaves its mother to its end; at every fork the stronger one runs on"""
        n = len(s.P); kids = [[] for _ in range(n)]; out = []
        for i, u in enumerate(s.up):
            if u >= 0: kids[u].append(i)
        todo = [(i, None, 0) for i in range(n) if s.up[i] < 0]
        while todo:
            i, mother, order = todo.pop(); idx = [] if mother is None else [mother]
            while True:
                idx.append(i); k = sorted(kids[i], key=lambda q: -s.r[q] - 1e-4 * s.far[q])
                if not k: break
                todo += [(q, i, order + 1) for q in k[1:]]; i = k[0]
            if len(idx) > 2: out.append((np.array(idx), order))
        return out

def grow(P, N, wish, seeds, grain, rng, apart=.26, reach=1.3, done=.20, keep=.55, most=5000, rounds=400, room=None):
    """P, N: the skin (points, ways out); wish 0..1: how much life each point wants; seeds: numbers of points where strands start; grain(p, n) -> where they run by themselves (along her fibres); keep: how firmly a strand holds its way; room: how far apart two wishes lie where wish = 1 (`apart`) .. 0"""
    t = cKDTree(P); w = wish / wish.max(); order = rng.permutation(np.flatnonzero(w > .02)); order = order[rng.random(len(order)) < w[order]]; A = []; cell = {}; g = apart * 2.2      # the wishes: closer where more is wanted, never closer than `apart`
    for i in order:
        d = apart * (1.9 - .9 * w[i]); c = tuple(np.floor(P[i] / g).astype(int)); near = [j for a in (-1, 0, 1) for b in (-1, 0, 1) for e in (-1, 0, 1) for j in cell.get((c[0] + a, c[1] + b, c[2] + e), ())]
        if all(np.sum((P[i] - P[j]) ** 2) > d * d for j in near): A.append(i); cell.setdefault(c, []).append(i)
        if len(A) == most: break
    A = np.array(A); Q, QN = P[A], N[A]; live = np.ones(len(A), bool); S = Net(); D = []
    for q in seeds: S.add(P[q], N[q], -1, len(D)); D.append(unit(grain(P[q], N[q])))
    way = list(D); kids = [0] * len(way); near_i = np.zeros(len(A), int); near_d = np.full(len(A), 9.); fresh = 0
    for _ in range(rounds):
        X = np.array(S.P); XN = np.array(S.N)
        d = np.linalg.norm(Q[:, None] - X[None, fresh:], axis=2) if len(X) - fresh < 400 else None
        if d is None: d, j = cKDTree(X[fresh:]).query(Q)
        else: j = d.argmin(1); d = d[np.arange(len(Q)), j]
        ok = d < near_d; near_d = np.where(ok, d, near_d); near_i = np.where(ok, j + fresh, near_i); live &= near_d > done; fresh = len(X); face = (QN * XN[near_i]).sum(1) > -.15; pull = live & (near_d < reach) & face
        if not pull.any(): break
        was = len(S.P)
        for i in np.unique(near_i[pull]):
            if kids[i] > 2: live[pull & (near_i == i)] = False; continue
            m = pull & (near_i == i); v = unit(Q[m] - X[i]).sum(0); n = XN[i]; v = unit(v - n * (v @ n)); w0 = way[i]; gr = unit(grain(X[i], n)); v = unit((1 - keep) * v + keep * (.62 * w0 + .38 * gr) + rng.normal(0, .10, 3)); v = unit(v - n * (v @ n)); p = X[i] + v * STEP; k = t.query(p)[1]
            if N[k] @ n < -.2: continue
            nn = unit(N[t.query_ball_point(P[k], .20)].mean(0)); q = P[k] + (p - P[k]) - nn * ((p - P[k]) @ nn)      # onto the skin, without falling into every seam
            if len(S.P) and near_d.size and np.min(np.sum((X[max(i - 1, 0):] - q) ** 2, 1)) < (STEP * .35) ** 2: kids[i] += 1; continue
            S.add(q, nn, int(i), S.root[i]); way.append(v); kids[i] += 1; kids.append(0)
        if len(S.P) == was: live[pull] = False      # what cannot be reached is given up
        if len(S.P) == was and not live.any(): break
        if len(S.P) == was: fresh = max(len(X) - 1, 0)
    S.unmet = int(live.sum()); S.wishes = len(A); return S.weigh()

def join(S, rng, far=.42, share=.35):
    """late joins: a young end that has come close to a strand of another line grows into it"""
    X = np.array(S.P); up = np.array(S.up); ends = np.flatnonzero(np.bincount(up[up >= 0], minlength=len(X)) == 0); t = cKDTree(X); out = []
    for i in ends:
        if rng.random() > share: continue
        a = i; line = set()
        for _ in range(14): line.add(int(a)); a = up[a] if up[a] >= 0 else a
        c = [j for j in t.query_ball_point(X[i], far) if j not in line and S.r[j] > S.r[i] * 1.1 and S.N[j] @ S.N[i] > .3 and up[j] not in line]
        if c: j = min(c, key=lambda q: np.linalg.norm(X[q] - X[i])); out.append((int(i), int(j)))
    S.links = out; return S

def lines(S, rng, smooth=4):
    """the net as strands to draw: [(X, r, young, order, way out, number of seed)], smoothed, evenly stepped, thick ones first"""
    P = np.array(S.P); N = np.array(S.N); end = dict(S.links); out = []
    for idx, order in S.chains():
        idx = list(idx) + ([end[int(idx[-1])]] if int(idx[-1]) in end else []); X = P[idx].copy(); r = S.r[idx].copy(); n = N[idx]; young = np.exp(-S.far[idx] / 1.9)
        if order: r[0] = r[1]; r = np.minimum(r, r[1] * 1.02)      # a child leaves its mother with its own thickness, from inside her
        if int(idx[-1]) in end.values() and len(idx) > 3: r[-1] = r[-2] * 1.1; young[-3:] *= .4
        for _ in range(smooth): X[1:-1] += .5 * (.5 * (X[:-2] + X[2:]) - X[1:-1]); r[1:-1] = .5 * r[1:-1] + .25 * (r[:-2] + r[2:])
        out.append((X, r, young, order, unit(n), S.root[idx[1]]))
    return out

def twigs(tops, rng, wind=(0, 0, 0), long=(.30, .70), many=(4, 7), r=(.030, .043), fork=.75, spread=.9, ground=None, dead=()):
    """the living ends of a crown: sprays of twigs, each a small copy of how the whole tree stands (open and swept one way by the wind, or short and close). tops: (last bit of the branch X, where it goes, outward, size). Twigs leave the branch at different heights, reach for the light,
    fork once or twice, no two of one length; one in ten is snapped off. dead: (place, r): there nothing grew again, a few stubs are left. -> strands as lines() gives them"""
    out = []; wind = np.asarray(wind, float); seed = 0
    for X, t, o, big, *_ in tops:
        q = X[-1]; e1 = unit(np.cross(t, [.31, .22, .93])); e2 = np.cross(t, e1); gone = any(np.linalg.norm(q - np.asarray(c)) < r_ for c, r_ in dead); m = int(rng.integers(*many)) if not gone else int(rng.integers(1, 3)); a0 = rng.uniform(0, 6.283); size = rng.uniform(*long) * big; seed += 1
        for k in range(m):
            z = 1 - .80 * (k + .3) / m; a = a0 + 2.39996 * k + rng.uniform(-.3, .3); d = unit(t * z * 1.1 + (e1 * math.cos(a) + e2 * math.sin(a)) * math.sqrt(1 - min(z, 1) ** 2) * spread + .25 * o + .35 * wind); L = size * rng.uniform(.55, 1.15) * (1.15 - .35 * k / m) * (1 if not gone else .45); cut = rng.random() < .10 or gone; L *= .5 if cut and not gone else 1
            back = np.interp(k / m, [0, 1], [0, min(len(X) - 1, 2.4)]); i = len(X) - 1 - int(back); p = X[i] + (X[max(i - 1, 0)] - X[i]) * (back % 1); r0 = rng.uniform(*r) * (L / .5) ** .35; n = max(4, int(L / .085)); Y = [p - d * .02]; v = d
            for j in range(n): v = unit(v + V3(0, .20, 0) * (.6 + .4 * j / n) + .16 * wind + rng.normal(0, .13, 3)); Y.append(Y[-1] + v * L / n)
            Y = np.array(Y); u = np.linspace(0, 1, len(Y)); w = r0 * (1.06 - .28 * u); out.append((Y, w, np.clip(.15 + .85 * u ** 1.4, 0, 1) * (0 if gone else 1), 1 if not cut else 9, None, seed))
            if cut: continue
            side = rng.choice([-1, 1])
            for g in np.arange(.34, .86, .30) + rng.uniform(-.07, .07):
                if rng.random() > fork: continue
                j = int(g * n); v = unit(Y[j + 1] - Y[j]); c = unit(np.cross(v, unit(q - Y[0] + rng.normal(0, .5, 3)) + [.01, .02, 0])); a = side * rng.uniform(.6, .95); side = -side; h = unit(v * math.cos(a) + c * math.sin(a) + V3(0, .18, 0)); l = L * (1 - g) * rng.uniform(.65, 1.15) + .06; b = max(3, int(l / .09)); Z = [Y[j]]
                for _ in range(b): h = unit(h + V3(0, .16, 0) + .10 * wind + rng.normal(0, .12, 3)); Z.append(Z[-1] + h * l / b)
                y = np.linspace(0, 1, b + 1); out.append((np.array(Z), np.maximum(w[j] * .80 * (1 - .20 * y), .012), .3 + .7 * y, 2, None, seed))
    return out
V3 = lambda *a: np.array(a, float)
def shades(L, wide=1.25):
    """what the twigs' shadows need: three flat sides, a bend in the middle, only the leaders"""
    P, F, N = [], [], []; at = 0
    for X, r, _, order, *_ in L:
        if order == 2: continue
        Q = X[[0, len(X) // 2, -1]]; w = np.array([r[0], r[len(r) // 2], r[-1] * .6]) * wide; T = unit(Q[-1] - Q[0]); B = unit(np.cross(T, [.2, .1, .97])); C = np.cross(B, T); a = np.arange(3) * 2 * math.pi / 3; d = B * np.cos(a)[:, None] + C * np.sin(a)[:, None]; p = (Q[:, None] + d[None] * w[:, None, None]).reshape(-1, 3); q = np.arange(9).reshape(3, 3); v = np.roll(q, -1, 1); f = np.vstack([np.c_[q[:-1].ravel(), q[1:].ravel(), v[:-1].ravel()], np.c_[v[:-1].ravel(), q[1:].ravel(), v[1:].ravel()], [[6, 7, 8], [2, 1, 0]]])
        if (np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])[:12] * np.tile(d, (3, 1))[f[:12, 0]]).sum() < 0: f = f[:, ::-1]
        P.append(p); F.append(f + at); N.append(np.tile(d, (3, 1))); at += 9
    return np.vstack(P), np.vstack(F), np.vstack(N)

def put(out, at, X, r, y, T, d, ring, a, u, seed, order, m, sides, flat=False):
    """one closed tube of m rings into the lists; flat: its end is a break, not a round tip"""
    tip = X[-1] + T[-1] * r[-1] * (.9 if not flat else .15); q = np.arange(m * sides).reshape(m, sides); w = np.roll(q, -1, 1)
    F = np.vstack([np.c_[q[:-1].ravel(), w[:-1].ravel(), q[1:].ravel()], np.c_[w[:-1].ravel(), w[1:].ravel(), q[1:].ravel()], np.c_[q[-1], w[-1], np.full(sides, m * sides)], np.c_[w[0], q[0], np.full(sides, m * sides + 1)]]); P_ = np.vstack([ring.reshape(-1, 3), tip, X[0] - T[0] * r[0] * .5]); M = np.vstack([d.reshape(-1, 3), T[-1], -T[0]])
    if (np.cross(P_[F[:, 1]] - P_[F[:, 0]], P_[F[:, 2]] - P_[F[:, 0]]) * M[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    full = lambda v: np.r_[np.repeat(v, sides), v[-1], v[0]]; own = np.c_[np.r_[np.tile(np.cos(a), m), 0, 0] * full(r), np.r_[np.tile(np.sin(a), m), 0, 0] * full(r), full(u)]
    for o, v in zip(out, (P_, F + at, M, own, full(r), full(y), np.full(len(P_), seed), np.full(len(P_), order))): o.append(v)
    return at + len(P_)

def tubes(L, V, N, rng, sink=.30, ask=48):
    """the strands as closed tubes, half laid into the final skin V, N, the thick ones broader where they lie on it and with a few folds: rings close where they are thin or bend, a foot that starts inside the mother, an end that swells to a small living bud or dives in.
    -> V, F, N, own (across, across, along), r, young, seed, order"""
    t = cKDTree(V); out = [[] for _ in range(8)]; at = 0
    for X, r, young, order, n, seed in L:
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; m = max(4, int(s[-1] / max(1.9 * np.median(r), .030)) + 1) if n is not None else len(X); u = np.linspace(0, s[-1], m); f = lambda A: np.stack([np.interp(u, s, A[:, k]) for k in range(A.shape[1])], 1)
        X, r, y = f(X), np.interp(u, s, r), np.interp(u, s, young); c = np.random.default_rng(int(1e6 * abs(X[0, 0])) % 2 ** 31); e = s[-1] - u
        if n is None:      # a free twig
            r = r * (1 + (.30 * np.exp(-((e - .8 * r[-1]) / (1.1 * r[-1])) ** 2) if order != 9 else 0)); nn = np.tile(unit(np.cross(X[-1] - X[0], [.2, .1, .97])), (m, 1)); sides = 4 if r.max() < .026 else 5; big = 0 * u[:, None]; T = unit(np.gradient(X, axis=0)); a = np.arange(sides) * 2 * math.pi / sides; B = unit(np.cross(T, nn)); C = np.cross(B, T); d = B[:, None] * np.cos(a)[None, :, None] + C[:, None] * np.sin(a)[None, :, None]; ring = X[:, None] + d * r[:, None, None]
            at = put(out, at, X, r, y, T, d, ring, a, u, seed, order, m, sides, flat=order == 9); continue
        nn = unit(f(n)); k = np.array(t.query(X, k=ask)[1]); q = V[k] - X[:, None]; h = (q * nn[:, None]).sum(2); wide = np.linalg.norm(q - h[..., None] * nn[:, None], axis=2); lift = np.where((wide < np.maximum(r, .03)[:, None]) & (np.abs(h) < .30), h, -9).max(1); lift = np.where(lift > -8, lift, h[:, :6].mean(1).clip(-.1, .1))      # up to the highest skin under it: it bridges the seams between the old strands (asked of its nearest points alone, a strand that ran inside a ridge stayed there and only its ends came out: loose gold worms)
        for _ in range(3): lift[1:-1] = np.maximum(.5 * lift[1:-1] + .25 * (lift[:-2] + lift[2:]), lift[1:-1] - .01)
        X = X + nn * (lift + r * (1 - 2 * sink))[:, None]
        r = r * (1 + .16 * np.interp(u, np.arange(0, s[-1] + .4, .13), c.uniform(-1, 1, len(np.arange(0, s[-1] + .4, .13))))); bud = c.random() < .55
        if bud: r = r * (1 + .45 * np.exp(-((e - .02) / .022) ** 2)); X = X + nn * (np.exp(-e / .05) * .012)[:, None]
        else: r = r * np.clip(.25 + e / .16, 0, 1); X = X - nn * (np.exp(-e / .035) * r * 1.6)[:, None]
        sides = 7 if np.median(r) < .02 else 9 if np.median(r) < .04 else 13; r = r * (1 + (.35 * np.exp(-u / .07) if order else 0))      # wider where it leaves its mother
        if not order and s[-1] > .6: X = X - nn * (np.exp(-u / .09) * r * 2.)[:, None]; r = r * np.clip(.40 + u / .5, 0, 1)      # a strand without a mother comes out of the bark (it began with a cut end, like a hose)
        T = unit(np.gradient(X, axis=0)); B = unit(np.cross(T, nn)); C = np.cross(B, T); a = np.arange(sides) * 2 * math.pi / sides; d = B[:, None] * np.cos(a)[None, :, None] + C[:, None] * np.sin(a)[None, :, None]; big = np.clip((r - .02) / .05, 0, 1)[:, None]; g = 1 + big * (.16 * np.cos(3 * a[None] + 2.6 * u[:, None] + c.uniform(0, 6)) + .10 * np.cos(5 * a[None] - 1.7 * u[:, None] + c.uniform(0, 6))); ring = X[:, None] + (B[:, None] * (np.cos(a)[None] * (1 + .30 * big * (1 - np.sin(a)[None]) / 2))[..., None] + C[:, None] * np.sin(a)[None, :, None]) * (r[:, None] * g)[..., None];
        at = put(out, at, X, r, y, T, d, ring, a, u, seed, order, m, sides)
    V_, F_, N_, *rest = [np.concatenate(o) for o in out]
    return V_, F_, N_, *rest

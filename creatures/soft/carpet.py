#!/usr/bin/env python3
"""carpet.py 0.3.0: the body of a carpet anemone (Stichodactyla): one thick living sheet, held to the rock all over, that has grown far wider than the place it holds. Such a sheet has to buckle, and because the rock holds it down
it does not fold anyhow: it rises in round backs of one width, which wander, branch and close, with tight valleys between them. That law is written down as the Swift-Hohenberg equation (a skin growing on something that holds it), and it is run here:
nothing is laid out by hand. Toward the rim, where the sheet grows most and the edge is free, the backs run outward and end in lobes. Each back then swells over its valleys and sinks a little downhill, as soft flesh full of water does.
(First tried: a cloth of points that grows, bends and collides. It made thin crumpled cloth, or rolled itself up; 1 Jan 2027.)
field(C, seed) -> u on a grid: 1 on the backs, -1 in the valleys.   place(C, seed)(X) -> where the flat sheet's places X (unit disc) lie (m, y = away from the rock).
C: size (half its width, m), wide (from one back to the next, m), high (how high the backs stand over the valleys, m), swell (how far a back bulges over its valleys, m), dome (how much higher the middle lies, m), lobes (backs that reach the rim),
uneven (how unlike in width they are), rough (the same for their height), locks (how far the fingers part into locks), bays (how deep the valleys cut into the rim), patchy (how unlike in length they are from place to place), hollows: places (x, z, radius; 1 = the rim) where the sheet stays down and open, as it does where its fish live, fall (how far the rim goes down below the foot's level, m), lean (how far a back leans to one side, m), hang (x, z: which way is downhill on its rock and how far soft flesh sinks that way, m), seat: optional, the name of a file in seats/: the rock of its place, which it then lies on; long: stretched along x, z; off: how far from that file's middle (x, z, m)
"""
import numpy as np
A = np.array; N_ = 192

def ss(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def waves(p, seed, f, n=7):
    r = np.random.default_rng(seed); o = 0.
    for _ in range(n): d = r.normal(size=p.shape[-1]); o = o + np.sin(p @ (d / np.linalg.norm(d) * f * r.uniform(.6, 1.2)) + r.uniform(0, 6.3))
    return o / n ** .5 / .8

KEPT = {}
def field(C, seed, steps=420):
    key = repr(sorted((k, v) for k, v in C.items())), seed
    if key in KEPT: return KEPT[key]
    half = 1.35; x = (np.arange(N_) + .5) / N_ * 2 * half - half; X, Z = np.meshgrid(x, x, indexing="ij"); q = np.hypot(X, Z); th = np.arctan2(Z, X); P = np.stack([X, Z], -1)
    k0 = 6.2832 / (C["wide"] / C["size"]); f = np.fft.fftfreq(N_, 2 * half / N_) * 6.2832; kk = (f[:, None] ** 2 + f[None] ** 2) / k0 ** 2
    phase = C["lobes"] * th + 1.3 * waves(np.stack([np.cos(th), np.sin(th)], -1), seed + 3, 2.2) + .5 * waves(P, seed + 4, 3.); u = .9 * np.cos(phase) * ss(q, .35, .9) + .5 * waves(P, seed + 5, k0) * (1 - ss(q, .45, .95))
    grow = .55 - 2.2 * ss(q, 1.02, 1.30); dt = .35; L = 1 / (1 + dt * (1 - kk) ** 2)
    wx, wz = X + C["uneven"] * .10 * waves(P, seed + 41, 4.5), Z + C["uneven"] * .10 * waves(P, seed + 42, 4.5)      # (no hollow is round)
    pit = sum((1.6 * np.exp(-(((wx - a) ** 2 + (wz - b) ** 2) / r_ ** 2) ** 1.5) for a, b, r_ in C.get("hollows", ())), 0 * X)
    for _ in range(steps): u = np.real(np.fft.ifft2(np.fft.fft2(u + dt * (grow * u + (.25 - pit) * u * u - pit * .6 - u ** 3)) * L))
    KEPT[key] = np.tanh(u / .55); return KEPT[key]

def at(F, x, half=1.35):      # smooth reading between the grid's points
    from scipy.ndimage import map_coordinates
    i = (x + half) / (2 * half) * N_ - .5; return map_coordinates(F, [i[..., 0], i[..., 1]], order=3, mode="nearest")

SEATS = {}
def seat(C):      # the rock it sits on, as it lies in its place (tools/place_look.gd SEAT): frame and heights
    import json, os
    from scipy.ndimage import gaussian_filter
    n = C["seat"]
    if n not in SEATS: q = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "seats", n + ".json"))); q["rows"] = gaussian_filter(A(q["rows"]), .035 / q["step"]); SEATS[n] = q      # (soft flesh bridges what is narrower than itself)
    return SEATS[n]
def rock(C, x, z):
    if "seat" in C:
        from scipy.ndimage import map_coordinates
        q = seat(C); return map_coordinates(q["rows"], [(x - q["x0"]) / q["step"], (z - q["z0"]) / q["step"]], order=1, mode="nearest")
    r = np.hypot(x, z) / C["size"]; return -C["fall"] * ss(r, .45, 1.25)

def place(C, seed):
    F = field(C, seed); R = C["size"]; e = .012; hx, hz = C.get("hang", (0., 0.)); off = A(C.get("off", (0., 0.)))
    def f(X):
        w = X + C["uneven"] * .30 * np.stack([waves(X, seed + 8, 2.6), waves(X, seed + 9, 2.6)], -1) * .33; q = np.linalg.norm(X, axis=-1); th = np.arctan2(X[..., 1], X[..., 0])
        u = at(F, w); g = np.stack([at(F, w + A([e, 0])) - at(F, w - A([e, 0])), at(F, w + A([0, e])) - at(F, w - A([0, e]))], -1) / (2 * e)      # how steep it is there
        up = .5 + .5 * u; back = up ** .70; edge = ss(q, .80, 1.0)
        out = 1 + .07 * np.sin(2 * th + seed) + .05 * np.sin(3 * th + 2.2 * seed) + C.get("bays", .11) * u * ss(q, .55, 1.) + .07 * waves(np.stack([np.cos(th), np.sin(th)], -1), seed + 18, 2.) * q      # backs end in lobes, valleys in bays
        xz = X * (R * out)[..., None] * A(C.get("long", (1., 1.))); tall = np.clip(.75 + .32 * waves(X, seed + 12, 2.4) + C.get("rough", 0.) * waves(X, seed + 13, 5.5), .25, 1.35)
        gl = np.linalg.norm(g, axis=-1, keepdims=True) + 1e-9; xz = xz - g / gl * (C["swell"] * np.tanh(gl[..., 0] / 7.) * ss(up, .30, .85) * (1 - .6 * edge))[..., None]      # it swells over its valleys
        lean = np.stack([waves(X, seed + 15, 2.8), waves(X, seed + 16, 2.8)], -1); xz = xz + lean * (C.get("lean", .03) * up ** 1.5 * (1 - edge))[..., None]      # no back stands straight: each leans over one of its valleys
        y = .012 + C["dome"] * (1 - q ** 2) + C["high"] * back * tall * (1 - .30 * edge); y = y * (1 - ss(q, .90, 1.02) * .80)      # the rim turns down to the rock
        xz = xz + A([hx, hz]) * (up * (.4 + .6 * ss(q, .0, .9)) * (y / (C["high"] + C["dome"])))[..., None]
        xz = xz + off; return np.stack([xz[..., 0], y + rock(C, xz[..., 0], xz[..., 1]), xz[..., 1]], -1), up
    return f

def disc(step):      # a round sheet of evenly spaced points -> X (unit disc), T (upper face up), which points are the rim, in order
    from scipy.spatial import Delaunay
    n = max(int(round(1 / step)), 4); X = [(0., 0.)]
    for i in range(1, n + 1): m = 6 * i; a = np.arange(m) / m * 6.2832 + (i * .7 if i < n else 0); X += list(zip(np.cos(a) * i / n, np.sin(a) * i / n))
    X = A(X); T = Delaunay(X).simplices; c = X[T]; a, b = c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]; s = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]; T = T[np.abs(s) > 1e-9]; s = s[np.abs(s) > 1e-9]; return X, np.where((s > 0)[:, None], T[:, ::-1], T), np.arange(len(X) - 6 * n, len(X))

def eased(P, T, rim, k):      # a coarse skin cannot follow the tightest folds: it goes the middle way there instead of through itself
    if k <= 0: return P
    S, c = np.zeros_like(P), np.zeros(len(P))
    for a, b in ((0, 1), (1, 2), (2, 0)):
        for i, j in ((a, b), (b, a)): np.add.at(S, T[:, i], P[T[:, j]]); np.add.at(c, T[:, i], 1)
    Q = P + k * (S / np.maximum(c, 1)[:, None] - P); Q[rim] = P[rim]; return Q

def normals(P, T):
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P)
    for k in range(3): np.add.at(N, T[:, k], f)
    return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)

def lean_of(d):      # a direction as soft_life.py writes an arm's lean: the turn from upright, toward x and z
    m = np.arccos(np.clip(d[:, 1], -1, .99999)); w = d[:, [0, 2]]; return w / (np.linalg.norm(w, axis=1)[:, None] + 1e-9) * np.minimum(m, 2.9)[:, None]

def spread_out(P, sizes, seed):
    """of many places those that keep their distance: first the widest spaced (sizes[0]), then what fits between them, and so on. The order is the rank: fewer arms still stand evenly all over"""
    from scipy.spatial import cKDTree
    r = np.random.default_rng(seed); n = len(P); state = np.zeros(n, int); order = []; t = cKDTree(P); pr = r.random(n)      # 0 free, 1 taken, 2 too near
    for d in sizes:
        state[state == 2] = 0; took = np.flatnonzero(state == 1)
        if len(took): dd, _ = cKDTree(P[took]).query(P, distance_upper_bound=d); state[(dd < d) & (state == 0)] = 2
        e = t.query_pairs(d, output_type="ndarray"); new = []
        for _ in range(40):
            f = (state[e[:, 0]] == 0) & (state[e[:, 1]] == 0); e = e[f]; best = np.zeros(n); np.maximum.at(best, e[:, 0], pr[e[:, 1]]); np.maximum.at(best, e[:, 1], pr[e[:, 0]])
            win = np.flatnonzero((state == 0) & (pr > best)); 
            if not len(win): break
            state[win] = 1; new.append(win); w = np.zeros(n, bool); w[win] = True; state[e[w[e[:, 0]], 1]] = 2; state[e[w[e[:, 1]], 0]] = 2
        new = np.concatenate(new) if new else np.zeros(0, int); order.append(r.permutation(new))
    return np.concatenate(order)

class Murk:
    """how much light the body and its fingers let through, asked on a grid of little boxes: rays from anywhere, all at once"""
    def __init__(s, solid, thick, step=.009):
        s.st = step; s.lo = solid.min(0) - .06; n = np.ceil((solid.max(0) + .06 - s.lo) / step).astype(int); s.G = np.zeros(n)
        for X, w in ((solid, 9.), (thick[0], thick[1])): np.add.at(s.G, tuple(((X - s.lo) / step).astype(int).T), w)
        s.G[:] = np.minimum(s.G, 1.2)
    def through(s, X, D, reach=.24, skip=.010):      # X: places, D: directions -> share let through, one a place and direction
        k = int(reach / s.st); o = np.zeros((len(X), len(D)))
        for i in range(k):
            p = X[:, None] + D[None] * (skip + (i + .5) * s.st); c = ((p - s.lo) / s.st).astype(int); ok = ((c >= 0) & (c < s.G.shape)).all(-1); c = np.clip(c, 0, A(s.G.shape) - 1); o += s.G[c[..., 0], c[..., 1], c[..., 2]] * ok
        return np.exp(-1.15 * o)

LIGHT = {}
def grown(S, seed):
    """the whole animal at its finest: its skin, its fingers and the light at each, once for all its levels"""
    key = S["disc"], S["arms"]["n"], repr(sorted((k, v) for k, v in S["carpet"].items())), seed
    if key in LIGHT: return LIGHT[key]
    C, a = S["carpet"], S["arms"]; r = np.random.default_rng(seed + 7); f = place(C, seed); upw = A(seat(C)["up"] if "seat" in C else (0., 1., 0.)); upw = upw / np.linalg.norm(upw)
    X, T, _ = disc(.016); P, up = f(X); N = normals(P, T); ar = np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1) / 2; area = ar.sum(); d = (area / a["n"] * .60) ** .5
    k = r.choice(len(T), int(a["n"] * 9), p=ar / area); u, v = r.random((2, len(k))); w = u + v > 1; u[w], v[w] = 1 - u[w], 1 - v[w]; b = np.stack([1 - u - v, u, v], -1)[..., None]; on = lambda q: (q[T[k]] * (b if q.ndim > 1 else b[..., 0])).sum(1)
    R, NN, U, Q = on(P), on(N), on(up), on(X); NN /= np.linalg.norm(NN, axis=1)[:, None]; i = spread_out(R, [d * 3.2, d * 1.75, d], seed + 2); R, NN, U, Q = R[i], NN[i], U[i], Q[i]; q = np.linalg.norm(Q, axis=1)
    # which way they lie: square out of the flesh, then toward the light, and all neighbours a little the same way, as the water left them
    x = R / C["size"]; flow = np.stack([waves(x, seed + 31, 3.0), waves(x, seed + 32, 3.0) * .5, waves(x, seed + 33, 3.0)], -1); flow -= NN * (flow * NN).sum(1)[:, None]
    lock = np.stack([waves(x, seed + 37 + j, 11.) for j in range(3)], -1); lock -= NN * (lock * NN).sum(1)[:, None]      # and in locks of a few dozen, each its own way: where two locks part, one sees in between them
    tip = NN * .85 + lock * S["carpet"].get("locks", 0.) + flow * S["comb"] + upw * .38 + r.normal(size=R.shape) * S["wild"]; tip /= np.linalg.norm(tip, axis=1)[:, None]; ft = NN + flow * .15 + r.normal(size=R.shape) * S["wild"] * .5; ft /= np.linalg.norm(ft, axis=1)[:, None]
    L = a["len"] * (.62 + .42 * ss(U, .05, .7)) * (1 + C.get("patchy", .12) * waves(x, seed + 34, 8.)) * r.uniform(.82, 1.12, len(R)); foot, tp = lean_of(ft), lean_of(tip); turn = np.linalg.norm(foot - tp, axis=1) > 2.2; tp[turn] = foot[turn]
    mid = R + ft * (L * .5)[:, None]; end = mid + tip * (L * .5)[:, None]
    fill = np.concatenate([R + ft * (L * h)[:, None] for h in (.15, .35)] + [mid + tip * (L * h)[:, None] for h in (.1, .25, .4)]); skin = np.concatenate([P - N * .004, P - N * .012, (P[T].mean(1) - N[T[:, 0]] * .008)]); M = Murk(skin, (fill, S.get("murk", .34) * 7000 / a["n"]))
    g = np.arange(56) + .5; z = 1 - 2 * g / 56; s = np.sqrt(1 - z * z); D = np.stack([s * np.cos(g * 2.39996), z, s * np.sin(g * 2.39996)], -1); sky = .06 + .94 * np.clip(D @ upw, 0, 1); hs = (0., .35, .70, 1.); O, V0, V1 = [], [], []
    def ask(X): t = M.through(X, D); return (t * sky).sum(1) / sky.sum(), t.mean(1), 3 * (t[..., None] * D[None]).mean(1)
    for h in hs: o, v0, v1 = ask(np.where(h < .5, 1, 0) * (R + ft * (L * h)[:, None] + NN * .003) + np.where(h < .5, 0, 1) * (mid + tip * (L * (h - .5))[:, None])); O.append(o); V0.append(v0); V1.append(v1)
    tone = np.clip(.5 + .36 * waves(x, seed + 35, 4.) + r.normal(size=len(R)) * .18, 0, 1); ph = 6.2832 * np.mod(.30 * waves(x, seed + 36, 2.) + r.random(len(R)) * .12, 1)
    tall = R @ upw; lo, hi = np.quantile(tall, [.05, .50]); low_ = lambda q: 1 - ss(q @ upw, lo, hi)      # its lower part, turned from the sun for most of the day, is darker and more violet
    O, V0, V1 = (np.stack(v, 1) for v in (O, V0, V1)); seen = V0[:, 3] + np.linalg.norm(V1[:, 3], axis=1) > .15      # where no light gets in no eye looks in: what stands there is left out (one finger in five)
    LIGHT[key] = dict(f=f, ask=ask, low=low_, n=int(seen.sum()), **{k: v[seen] for k, v in dict(R=R - NN * .003, foot=foot, tip=tp, L=L, tone=tone, ph=ph, O=O, V0=V0, V1=V1).items()}, hs=hs); return LIGHT[key]

"""flora.py 0.1.0 (giant tree thread, 27 Dec 2026): the plants that live on a giant. Gary, 27 Dec: "It's a home for many, including flora."
Three kinds, each where the real one settles: turtleweed (Chlorodesmis: tufts of bright green hair) on backs in full light; coin algae (Halimeda: chains of green lime coins) hanging out of cracks in half shade; and a turf that is short because one fish keeps it so.
Meshes: a tuft or a chain in its own metres, foot at 0, y = out of the wood (coins: they hang, y = down the wall is up to the seat). Two levels: near, and from FAR m on fewer and thicker parts (9v67: thin parts vanish from 3 m on).
usage: flora.py <looks.npz> <tree.json> <raw folder> <name>      writes flora_<kind>_<level>.raw and <name>_flora.json {kind: [[3 x 4 row major, own number], ...], "soft": [{kind, at}]} in the tree's own metres (adapters/godot/giant_flora.gd)"""
import sys, os, json, math
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from finish import raw, srgb, calm, step
unit = lambda v: np.asarray(v, float) / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12); V3 = lambda *a: np.array(a, float)

class Mesh:
    def __init__(s): s.P, s.N, s.C, s.U, s.F, s.n = [], [], [], [], [], 0
    def add(s, P, N, C, along, own, F): P = np.asarray(P, float); s.P.append(P); s.N.append(np.asarray(N, float)); s.C.append(np.broadcast_to(C, (len(P), 3))); s.U.append(np.c_[np.broadcast_to(along, len(P)), np.full(len(P), own)]); s.F.append(np.asarray(F) + s.n); s.n += len(P)
    def save(s, f): P, N, C, U, F = map(np.vstack, (s.P, s.N, s.C, s.U, s.F)); raw(f, P, N, C, np.ones(len(P)), F, U); return len(F)

def blade(M, X, w, side, col, own, a0=0., a1=1.):      # a ribbon along X, w wide, lit as if it were round: its ways out lean toward the tip and up
    n = len(X); u = np.linspace(a0, a1, n); T = unit(np.gradient(X, axis=0)); S = unit(side - T * (T @ side)[:, None]); P = np.stack([X - S * w[:, None], X + S * w[:, None]], 1).reshape(-1, 3); face = np.cross(S, T); k = np.arange(n - 1) * 2; M.add(P, np.stack([unit(face * .6 - S * .5 + V3(0, .5, 0)), unit(face * .6 + S * .5 + V3(0, .5, 0))], 1).reshape(-1, 3), np.repeat(col, 2, 0), np.repeat(u, 2), own, np.vstack([np.c_[k, k + 1, k + 2], np.c_[k + 1, k + 3, k + 2]]))

def turtleweed(level, rng):
    """a cushion of soft hair: every hair leaves one small foot, the outer ones lie, the inner stand, all bend over at their ends; dark and close at the foot, bright at the tips"""
    M = Mesh(); m, wide, n = ((150, .0030, 6), (46, .0085, 4))[level]; root, mid, tip = srgb("#1c4a18"), srgb("#5cb52c"), srgb("#c4ec5a")
    for i in range(m):
        r = math.sqrt((i + .5) / m); a = 2.39996 * i + rng.uniform(-.3, .3); o = V3(math.cos(a), 0, math.sin(a)); L = rng.uniform(.085, .15) * (1.1 - .25 * r); d = unit(o * (.15 + 1.25 * r) + V3(0, 1.15 - .55 * r, 0) + rng.normal(0, .10, 3)); X = [o * .030 * r + V3(0, -.012, 0)]
        for j in range(n - 1): X.append(X[-1] + d * L / (n - 1)); d = unit(d + (o * .20 - V3(0, .20 * r + .12, 0)) * (j + 1) / n * 1.5 + rng.normal(0, .09, 3))
        u = np.linspace(0, 1, n); t = rng.uniform(.85, 1.15); col = np.where(u[:, None] < .5, root + (mid - root) * (u[:, None] * 2), mid + (tip - mid) * (u[:, None] * 2 - 1)) * t; blade(M, np.array(X), wide * np.interp(u, [0, .3, 1], [.9, 1.1, .35]), unit(np.cross(o + V3(.01, 0, .02), [0, 1, 0]) + rng.normal(0, .5, 3)), col, rng.random())
    return M

def coin(M, c, up, face, w, col, own, along, k):      # one lime coin: broader than long, a kidney, thick in its middle
    side = unit(np.cross(up, face)); a = np.arange(k) * 2 * math.pi / k; r = w * (1 + .16 * np.cos(2 * a) - .22 * np.exp(-((a - math.pi * 1.5) / .5) ** 2)); rim = c + side * (r * np.cos(a))[:, None] + up * (r * .82 * np.sin(a))[:, None]; f = face * w * .20; P = np.vstack([rim, c + f, c - f]); N = np.vstack([unit((rim - c) + face * w * .15), face, -face]); q = np.arange(k); s = np.roll(q, -1); shade = np.r_[np.full(k, 1.16), .88, .80][:, None]
    M.add(P, N, col * shade, along, own, np.vstack([np.c_[q, s, np.full(k, k)], np.c_[s, q, np.full(k, k + 1)]]))

def coins(level, rng):
    """a bunch of chains that hangs out of a crack: coin on coin, each turned a little against the last, parting into two and three; no two of one size; the oldest pale with lime, the youngest at the ends a fresh light green"""
    M = Mesh(); chains, k, big = ((13, 7, 1.), (6, 5, 1.75))[level]; old, mid, young, lime = srgb("#35682c"), srgb("#57a03a"), srgb("#a4dc62"), srgb("#d3d8bc")
    for i in range(chains):
        a = rng.uniform(-1.2, 1.2); d = unit(V3(math.sin(a) * .9, rng.uniform(-.1, .5), rng.uniform(.5, 1.0))); todo = [(V3(math.sin(a) * .035, 0, 0), d, 0, int(rng.integers(8, 15)))]; own = rng.random()
        while todo:
            p, d, j, n = todo.pop(); face = unit(np.cross(d, [1, .1, .2]) + rng.normal(0, .3, 3))
            while j < n:
                u = j / n; w = rng.uniform(.0075, .0135) * (1.15 - .4 * u) * big; d = unit(d + V3(0, -.34, 0) * (1 - u * .4) + rng.normal(0, .15, 3)); face = unit(face - d * (d @ face) + rng.normal(0, .28, 3)); face = unit(face - d * (d @ face)); p = p + d * w * .86; t = max(u, .02); col = (old + (mid - old) * min(t * 2, 1)) if t < .5 else mid + (young - mid) * (t * 2 - 1); pale = .75 if rng.random() < (.16 if u < .6 else .03) else 0; coin(M, p, d, face, w, (col * (1 - pale) + lime * pale) * rng.uniform(.85, 1.15), own, .15 + .85 * u, k); p = p + d * w * .80; j += 1 if level == 0 else 2
                if 1 < j < n - 2 and rng.random() < .22: todo.append((p.copy(), unit(d + unit(np.cross(d, face)) * rng.choice([-1, 1]) * .8), j, n - int(rng.integers(0, 3))))
    return M

def turf(level, rng):
    """a hand's breadth of lawn: short fine blades cropped at one height, a few that were missed"""
    M = Mesh(); m, wide = ((64, .0022), (22, .0062))[level]; root, mid, tip = srgb("#2c4018"), srgb("#769a34"), srgb("#c6cc62"); red = srgb("#8a4a3a")
    for i in range(m):
        r = .085 * math.sqrt((i + .5) / m); a = 2.39996 * i; p = V3(math.cos(a) * r, -.004, math.sin(a) * r) + rng.normal(0, .004, 3) * [1, 0, 1]; L = rng.uniform(.018, .027) * (1.7 if rng.random() < .05 else 1); d = unit(rng.normal(0, .30, 3) + V3(0, 1, 0)); X = np.array([p, p + d * L * .5, p + unit(d + rng.normal(0, .35, 3) * [1, 0, 1]) * L]); t = mid * rng.uniform(.8, 1.2) if rng.random() > .14 else red; blade(M, X, wide * np.array([1, .9, .3]), unit(rng.normal(0, 1, 3) * [1, 0, 1]), np.array([root, t, .5 * t + .5 * tip]), rng.random())
    return M

def frame(up, x, k): up = unit(up); x = unit(np.asarray(x, float) - up * (up @ np.asarray(x, float))); return np.stack([x, up, np.cross(x, up)], 1) * k
def row(B, p, own): return [round(float(v), 4) for v in np.c_[B, p].ravel()] + [round(float(own), 3)]

def settle(q, tree, seed=5):
    """who grows where. Families, not strewing: one large, its young round it, then bare wood"""
    rng = np.random.default_rng(seed); V, F, N, ao, bare, lawn = (q[k] for k in ("V", "F", "N", "ao", "bare", "lawn")); T = V[F]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1); H = tree["place"]; g = lambda k: np.array(H[k].get("mid", H[k].get("mouth", H[k].get("bed"))), float); low = V[F[:, 0], 1] < 10.5
    ar = ar * (1 + 11 * lawn[F].mean(1)); f = rng.choice(np.flatnonzero(low), 200000, p=ar[low] / ar[low].sum())      # (the lawn is asked twelve times as closely: its blades stand 7 cm apart)
    b = rng.dirichlet((1, 1, 1), len(f)); at = lambda A: (A[F[f]] * (b[..., None] if A.ndim > 1 else b)).sum(1); P, n, ao, bare, lawn = at(V), unit(at(N)), at(ao), at(bare), at(lawn); t = cKDTree(P); smooth = unit(np.array([n[j].mean(0) for j in t.query_ball_point(P, .10)])); steady = (n * smooth).sum(1); far = lambda k, r: np.linalg.norm(P - g(k), axis=1) > r; keep = (bare < .1) & (lawn < .05) & far("cup", .55) & far("broken_limb", .55); out = {"turtleweed": [], "coins": [], "turf": []}
    def families(w, many, apart):      # their places, by weight
        got = []
        for i in rng.choice(len(P), min(6000, int((w > 0).sum())), False, w / w.sum()):
            if all(np.linalg.norm(P[i] - P[j]) > apart for j in got): got.append(i)
            if len(got) == many: break
        return got
    light = step(.05, .75, smooth[:, 1]) * step(.42, .18, ao) * step(1.2, 2.0, P[:, 1]) * step(9.6, 8.6, P[:, 1]) * keep * (steady > .9)
    if "cup" in H: light = light * (1 + 9 * np.exp(-(np.linalg.norm(P - g("cup"), axis=1) / .95) ** 2))      # most of all round the nest, where what falls from its guest feeds them
    for i in families(light, 26, 1.05):
        near = np.array(t.query_ball_point(P[i], .42)); near = near[light[near] > .15]; put = []
        for j in [i, *rng.permutation(near)[:60]]:
            k = rng.uniform(1.25, 1.75) if not put else rng.uniform(.45, 1.0)
            if any(np.linalg.norm(P[j] - p) < .095 * (k + r) for p, r in put): continue
            put.append((P[j], k)); a = rng.uniform(0, 6.283); out["turtleweed"].append(row(frame(smooth[j] + V3(0, .55, 0), [math.cos(a), .1, math.sin(a)], k), P[j] - smooth[j] * .004, rng.random()))
            if len(put) == int(rng.integers(3, 7)): break
    crack = step(.30, .48, ao) * step(.80, .62, ao) * step(.62, .30, np.abs(smooth[:, 1] + .05)) * step(1.6, 2.4, P[:, 1]) * step(9., 7.5, P[:, 1]) * keep
    for i in families(crack, 13, 1.35):
        near = np.array(t.query_ball_point(P[i], .60)); near = near[(crack[near] > .2) & (np.abs(P[near, 1] - P[i, 1]) < .5)]; put = []
        for j in [i, *rng.permutation(near)[:80]]:
            k = rng.uniform(1.2, 1.7) if not put else rng.uniform(.6, 1.15)
            if any(np.linalg.norm(P[j] - p) < .085 * (k + r) for p, r in put): continue
            put.append((P[j], k)); o = unit(smooth[j] * [1, .15, 1]); B = np.stack([np.cross([0, 1, 0], o), V3(0, 1, 0), o], 1) * k; out["coins"].append(row(B, P[j] - smooth[j] * .015, rng.random()))      # (they hang: up is up, whatever the wall does)
            if len(put) == int(rng.integers(3, 8)): break
    if "lawn" in H:      # close, but for the bare patch where the eggs lie
        c = np.flatnonzero((lawn > .5) & (smooth[:, 1] > .35)); nest = P[c[np.argmin(np.linalg.norm(P[c] - (g("lawn") + [.25, 0, .3]), axis=1))]] if len(c) else g("lawn"); tree["place"]["lawn"]["nest"] = np.round(nest, 3).tolist(); put = np.zeros((0, 3)); grid = {}
        for j in rng.permutation(c):
            if np.linalg.norm(P[j] - nest) < .17: continue
            key = tuple(np.floor(P[j] / .075).astype(int))
            if any(np.linalg.norm(P[j] - p) < .068 for a in (-1, 0, 1) for b_ in (-1, 0, 1) for e in (-1, 0, 1) for p in grid.get((key[0] + a, key[1] + b_, key[2] + e), ())): continue
            grid.setdefault(key, []).append(P[j]); a = rng.uniform(0, 6.283); out["turf"].append(row(frame(smooth[j] + V3(0, .2, 0), [math.cos(a), .1, math.sin(a)], rng.uniform(.85, 1.2)), P[j] - smooth[j] * .002, rng.random()))
    soft = []
    def seat(kind, j, k, up=None, sink=.0): a = rng.uniform(0, 6.283); u = smooth[j] if up is None else unit(up); soft.append(dict(kind=kind, at=row(frame(u, [math.cos(a), .1, math.sin(a)], k), P[j] - smooth[j] * sink, 0)[:12]))
    if "cup" in H: j = int(np.argmin(np.linalg.norm(P - g("cup"), axis=1) - .12 * smooth[:, 1])); seat("anemone_magnifica", j, 1.35, up=[.10, 1, .22], sink=.03)
    if "niche" in tree["homes"]:      # sun corals in the dark under the crossing: they need no light, and open at night
        x = np.array(tree["homes"]["niche"], float); w = (smooth[:, 1] < -.15) * step(2.6, .4, np.linalg.norm(P - x, axis=1)) * (np.linalg.norm(P - x, axis=1) > .42) * step(.15, .4, ao) * keep; put = []
        for i in families(w, 5, .75):
            near = np.array(t.query_ball_point(P[i], .34)); near = near[w[near] > 0]
            for j in [i, *rng.permutation(near)[:40]]:
                k = rng.uniform(.75, 1.1)
                if any(np.linalg.norm(P[j] - p) < .12 * (k + r) for p, r in put): continue
                put.append((P[j], k)); seat("sun_coral", j, k, sink=.02)
                if len(put) % 4 == 0: break
    stay = (P[:, 0] < -5.0) & (P[:, 0] > -9.5) & (P[:, 1] > .7) & (P[:, 1] < 4.6) & (smooth[:, 1] > .35) & (np.abs(P[:, 2]) < 5.5) & keep; kinds = ["feather_star_gold_a", "feather_star_wine_b", "feather_star_gold_c", "feather_star_wine_a", "feather_star_gold_b"]      # feather stars on the backs of the long roots, where the current comes
    for m, i in enumerate(families(stay.astype(float), 5, 1.5) if stay.sum() > 50 else []): seat(kinds[m % 5], i, rng.uniform(.85, 1.15), sink=.0)
    return out, soft

if __name__ == "__main__":
    look, tj, to, name = sys.argv[1:5]; tree = json.load(open(tj)); rng = np.random.default_rng(3)
    for k, make in (("turtleweed", turtleweed), ("coins", coins), ("turf", turf)): print(k, "triangles", [make(l, np.random.default_rng(30 + l)).save(os.path.join(to, "flora_%s_%d.raw" % (k, l))) for l in (0, 1)])
    out, soft = settle(dict(np.load(look)), tree); json.dump({**out, "soft": soft}, open(os.path.join(to, name + "_flora.json"), "w")); json.dump(tree, open(tj, "w"), indent=1); print("plants", {k: len(v) for k, v in out.items()}, "soft", [s["kind"] for s in soft])

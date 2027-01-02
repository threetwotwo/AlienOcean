"""grow.py 0.1.0 (giant tree thread, 27 Dec 2026): the growth rules every giant shares; a giant itself is a short record of its life (grandmother.py).
Every living end is fed by a line down to the sand. High up the lines run together into limbs (a branch is as thick as what it carries, r^2.45 adds up). On the trunk they stay apart, as the strands of a
real tree-sized gorgonian or a strangler fig do: they wander, draw to each other, part for whatever stood in their way (a door, a window), and each bundle runs out over the sand as a root of its own.
Ends are the heads of a bubblegum coral (Paragorgia arborea: inaturalist.org/observations/142743767): a cluster of round knobs, each one a polyp's house."""
import math, sys, os
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from scipy.interpolate import PchipInterpolator
from cords import Cord, ball
V = lambda *a: np.array(a, float); unit = lambda v: v / (np.linalg.norm(v) + 1e-12)
R_END, PIPE = .105, 2.45
GAP, HEAD = .74, .165      # m from one living end to the next in a crown, and the size of the smallest head: many small ones make her look big, few large ones made a bonsai of her
size = lambda n: R_END * max(n, 1e-6) ** (1 / PIPE)

def curve(P, step=.22):      # a smooth line through the points P, evenly stepped
    P = np.array(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(Q) - 2):
        t = np.linspace(0, 1, 24, endpoint=i == len(Q) - 3)[:, None]; a, b, c, d = Q[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return even(np.vstack(out), step)
def even(X, step=.22, *more):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; n = max(3, int(np.ceil(s[-1] / step)) + 1); u = np.linspace(0, s[-1], n); f = lambda A: np.stack([np.interp(u, s, A[:, k]) for k in range(A.shape[1])], 1) if A.ndim > 1 else np.interp(u, s, A)
    return f(X) if not more else (f(X), *[f(np.asarray(m, float)) for m in more])
def wander(n, rng, wave, step):      # calm noise along a line, -1..1
    m = max(3, int(n * step / wave) + 3); return np.clip(PchipInterpolator(np.linspace(0, 1, m), rng.uniform(-1, 1, m))(np.linspace(0, 1, n)), -1, 1)
def across(X):      # two directions across a line, carried along
    from cords import frames
    T, E = frames(X, None); return T, E, np.cross(T, E)
def crook(X, rng, amp, wave=2.2):      # an old limb is never a clean arc: slow bends, none at its two ends
    X = even(X); T, E, F = across(X); n = len(X); w = np.sin(np.linspace(0, math.pi, n)) ** .7; return X + (E * wander(n, rng, wave, .22)[:, None] + F * wander(n, rng, wave * 1.3, .22)[:, None]) * (amp * w)[:, None]

def soften(X, r, most=.45):
    """a line may not bend tighter than its own thickness allows (r in metres, or one value a point): there its skin would fold into itself in steps"""
    X = np.array(X, float); r = np.broadcast_to(r, (len(X),))
    for _ in range(400):
        d = np.diff(X, axis=0); L = np.linalg.norm(d, axis=1) + 1e-9; t = d / L[:, None]; bend = np.linalg.norm(np.diff(t, axis=0), axis=1) / (.5 * (L[1:] + L[:-1])) * r[1:-1]; m = np.clip(bend / most - 1, 0, 1)
        if m.max() < .05: break
        m = np.convolve(np.r_[0, np.where(m > 0, .5, 0), 0], [1, 1, 1, 1, 1], "same").clip(0, .5); m[[0, -1]] = 0; Y = X.copy(); Y[1:-1] += m[1:-1, None] * (X[:-2] + X[2:] - 2 * X[1:-1]) * .9; X = Y
    return X

def sand_at(stands, before=False):
    """the sand of the coral trees' place round a giant that stands at (east, north, height of its foot, turn in degrees), in its own metres (its foot = 0). before: as the rock was before her main roots parted it (tools/rock_cast/root_cracks.py)"""
    import base64, json; from scipy.ndimage import map_coordinates
    if os.environ.get("GIANT_GROUND"):      # a finer ground than the place's own metre grid: the rock bed she stands on (x0, y0, cell, height; tools/blockout/tree_bed.py)
        q = np.load(os.environ["GIANT_GROUND"]); x0, y0, z0, a = stands; c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); up_ = lambda n: q[n + "0"] if before and n + "0" in q else q[n]; H, K_, k = up_("height"), up_("rocky"), float(q["cell"])
        def at(x, z): x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)); return map_coordinates(H, [(y0 + s * x - c * z - float(q["y0"])) / k, (x0 + c * x + s * z - float(q["x0"])) / k], order=1, mode="nearest") - z0
        at.stone = lambda x, z: map_coordinates(K_, [(y0 + s * np.asarray(x, float) - c * np.asarray(z, float) - float(q["y0"])) / k, (x0 + c * np.asarray(x, float) + s * np.asarray(z, float) - float(q["x0"])) / k], order=1, mode="nearest")      # 1 on rock, 0 on sand
        at.body = stone_of(stands, before); return at
    G = os.path.join(os.path.dirname(os.path.abspath(__file__)), *[".."] * 4, "sandboxes", "grey_trees"); g = json.load(open(G + "/profile.json"))["ground"]; Z = np.frombuffer(base64.b64decode(open(G + "/ground.b64").read()), "<i2").reshape(g["ny"], g["nx"]) / 100.; x0, y0, z0, a = stands; c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    def at(x, z): x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)); return map_coordinates(Z, [y0 + s * x - c * z - g["y0"], x0 + c * x + s * z - g["x0"]], order=1, mode="nearest") - z0
    return at

def rock_at(stands):
    """the rock she stands on (GIANT_GROUND), for cords.skin: (x, z) in her own metres -> its height, 1 on stone and 0 on sand, and a soft noise 0 to 1 that makes the crust of her roots ragged. None: she stands in sand"""
    if not os.environ.get("GIANT_GROUND"): return None
    from scipy.ndimage import map_coordinates, gaussian_filter
    q = np.load(os.environ["GIANT_GROUND"]); x0, y0, z0, a = stands; c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); H, R, k = q["height"], q["rocky"], float(q["cell"]); n = gaussian_filter(np.random.default_rng(77).normal(0, 1, (256, 256)), 1.6, mode="wrap") + .6 * gaussian_filter(np.random.default_rng(78).normal(0, 1, (256, 256)), .8, mode="wrap"); n = np.clip(.5 + .28 * n / n.std(), 0, 1)
    def at(x, z): X, Y = x0 + c * x + s * z, y0 + s * x - c * z; ij = [(Y - float(q["y0"])) / k, (X - float(q["x0"])) / k]; return map_coordinates(H, ij, order=1, mode="nearest") - z0, map_coordinates(R, ij, order=1, mode="nearest"), map_coordinates(n, [Y / .14, X / .14], order=1, mode="wrap")
    at.body = stone_of(stands); return at

class Stone:
    """the carved stone itself (GIANT_STONE = its mesh: P, N in the level's metres), in the giant's own metres: how far a point stands off its face (< 0 inside), the way out of it there, and how far away the nearest of it is.
    Heights alone know no steep face: a root laid on them hung like a wax drip in front of the rock, and the crust that should have joined the two ended in a torn paper edge."""
    def __init__(s, path, stands, near=26., before=False):      # before: the stone as it was before her roots parted it (tools/rock_cast/root_cracks.py)
        q = np.load(path); x0, y0, z0, a = stands; c, t = math.cos(math.radians(a)), math.sin(math.radians(a)); P, N = [q[n + "0" if before and n + "0" in q else n].astype(float) for n in "PN"]; k = np.hypot(P[:, 0] - x0, P[:, 1] - y0) < near; P, N = P[k] - [x0, y0, z0], N[k]
        turn = lambda A: np.c_[c * A[:, 0] + t * A[:, 1], A[:, 2], t * A[:, 0] - c * A[:, 1]]; s.P, s.N = turn(P), turn(N); sh = "shade0" if "shade0" in q else "shade"; s.shade = (q[sh][k] if sh in q else np.ones(k.sum())).astype(float); s.tree = cKDTree(s.P)
    def off(s, Q, far=.7, k=5):
        d, i = s.tree.query(Q, k=k, distance_upper_bound=far, workers=-1); ok = np.isfinite(d[:, 0]); out, n = np.full(len(Q), 9.), np.tile([0., 1., 0.], (len(Q), 1)); i = np.where(np.isfinite(d), i, 0)[ok]; e = d[ok]; w = np.where(np.isfinite(e), 1 / (e * e + .0009), 0.); w /= w.sum(1)[:, None]
        m = (w[..., None] * s.N[i]).sum(1); m /= np.linalg.norm(m, axis=1)[:, None] + 1e-9; out[ok] = (w * ((Q[ok][:, None] - s.P[i]) * s.N[i]).sum(2)).sum(1); n[ok] = m; return out, n, d[:, 0]
def over(P, stands):
    """how far points of a giant stand off what she grows on, the sand or the carved stone, whichever is nearer (m, < 0 under it), and the way out of it there. None where no stone is given (GIANT_STONE)"""
    if not os.environ.get("GIANT_STONE"): return None
    from scipy.ndimage import map_coordinates
    q = np.load(os.environ["GIANT_GROUND"]); x0, y0, z0, a = stands; c, t = math.cos(math.radians(a)), math.sin(math.radians(a)); k = float(q["cell"])
    sand = P[:, 1] - map_coordinates(q["sand"], [(y0 + t * P[:, 0] - c * P[:, 2] - float(q["y0"])) / k, (x0 + c * P[:, 0] + t * P[:, 2] - float(q["x0"])) / k], order=1, mode="nearest") + z0
    d, n, _ = stone_of(stands).off(P); m = sand < d; d = np.where(m, sand, d); n[m] = [0, 1, 0]; return d, n
def no_scraps(V, F, stands, least=.5):
    """a root that dips under the stone or the sand and comes up again for less than `least` m2 looks like a scrap somebody dropped: such an end stays under. The skin itself stays closed: it is only drawn in"""
    if not os.environ.get("GIANT_STONE"): return V
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    low = np.flatnonzero(V[:, 1] < 1.6); d, n = over(V[low], stands); out = np.ones(len(V), bool); out[low] = d > 0
    e = np.vstack([F[:, :2], F[:, 1:]]); e = e[out[e].all(1)]; _, who = connected_components(coo_matrix((np.ones(len(e), "i1"), (e[:, 0], e[:, 1])), (len(V),) * 2), directed=False); T = V[F]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 6; size = np.bincount(who[F].ravel(), np.repeat(ar, 3) * out[F].ravel(), who.max() + 1)
    s = out[low] & (size[who[low]] < least) & (d < .6); V = V.copy(); V[low[s]] -= n[s] * (d[s] + .04)[:, None]; print("scraps drawn in", len(np.unique(who[low[s]])), "with", int(s.sum()), "points"); return V
def lip(V, F, stands, high=.07, least=.12):
    """where the skin goes under the stone or the sand it does so over a small round lip, as living tissue ends on a rock. Before, it sank in as flat as the rock lies: a few millimetres up or down moved the line a hand's width, and it was drawn as teeth. Small spots of bare rock within the skin (under `least` m2) are grown over"""
    if not os.environ.get("GIANT_STONE"): return V
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    low = np.flatnonzero(V[:, 1] < 1.6); d, n = over(V[low], stands); full = np.full(len(V), 9.); full[low] = d; to = np.full(len(V), -1); to[low] = np.arange(len(low)); T = V[F]; fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); ar = np.linalg.norm(fn, axis=1) / 6
    face = np.zeros((len(V), 3)); [np.add.at(face, F[:, k], fn) for k in range(3)]; up = np.zeros(len(V)); up[low] = (face[low] * n).sum(1) / (np.linalg.norm(face[low], axis=1) + 1e-12)
    under = full < 0; e = np.vstack([F[:, :2], F[:, 1:]]); e = e[under[e].all(1)]; _, who = connected_components(coo_matrix((np.ones(len(e), "i1"), (e[:, 0], e[:, 1])), (len(V),) * 2), directed=False); m = who.max() + 1; size = np.bincount(who[F].ravel(), np.repeat(ar, 3) * under[F].ravel(), m); worst = np.full(m, 9.); np.minimum.at(worst, who[low], np.where(under[low], np.minimum(up[low], 1 + (d + .05) * 99), 9.))
    spot = under[low] & (size[who[low]] < least) & (worst[who[low]] > .3); d2 = np.where(spot, .004 - .2 * d, d)
    e = to[np.vstack([F[:, :2], F[:, 1:], F[:, [2, 0]]])]; e = e[(e >= 0).all(1)]; A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(low),) * 2).tocsr(); deg = np.maximum(np.asarray(A.sum(1)).ravel(), 1); u = up[low]
    for _ in range(3): u = .4 * u + .6 * (A @ u) / deg
    flat = np.clip((u - .40) / .35, 0, 1); w = flat * (np.abs(d) < .45); e = e[(w[e] > 0).all(1)]; A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(low),) * 2).tocsr(); W = np.maximum(A @ w, 1e-9); q = d2.copy()      # the line itself runs calm: what lies flat on the rock takes the height of its neighbours within a hand's width (a root's steep sides do not: a thin one would sink)
    for _ in range(14): q = np.where(w > 0, .4 * q + .6 * (A @ (w * q)) / W, q)
    d2 = d2 + (q - d2) * flat * np.clip((.13 - np.abs(d2)) / .10, 0, 1); a = np.abs(d2); to_ = np.where(a < high, np.sign(d2) * np.sqrt(a * high), d2); to_ = d + (to_ - d) * np.maximum(flat, spot); V = V.copy(); V[low] += (n * (to_ - d)[:, None]).astype(V.dtype); print("lip", int((a < high).sum()), "points; bare spots grown over", len(np.unique(who[low[spot]])), "with", int(spot.sum()), "points"); return V
def stone_of(stands, before=False): return Stone(os.environ["GIANT_STONE"], stands, before=before) if os.environ.get("GIANT_STONE") else None

# ---- crowns
def cloud(c, R, thick, rng, gap=1.05, tilt=(0, 0), stretch=1.0, turn=0.):
    """One cloud of a crown: living ends on a low dome round c (its middle, at the rim's height), closer grown in the middle, its outline uneven."""
    a0 = rng.uniform(0, 6.28, 3); g = np.arange(-R * 1.3, R * 1.3, gap); x, z = np.meshgrid(g, g); x[::2] += gap / 2; Q = np.c_[x.ravel(), z.ravel() * .90] + rng.normal(0, gap * .16, (x.size, 2)); a = np.arctan2(Q[:, 1], Q[:, 0]); e = R * (1 + .11 * np.sin(2 * a + a0[0]) + .08 * np.sin(3 * a + a0[1]) + .05 * np.sin(5 * a + a0[2])); q = np.hypot(*Q.T) / e; ok = q < 1; Q, q = Q[ok], q[ok]
    y = thick * (np.sqrt(np.clip(1 - q ** 2.4, 0, 1)) - .18) + rng.normal(0, .10, len(Q)) + tilt[0] * Q[:, 0] + tilt[1] * Q[:, 1]; Q[:, 0] *= stretch; ct, st = math.cos(turn), math.sin(turn); Q = Q @ np.array([[ct, st], [-st, ct]])
    return np.c_[c[0] + Q[:, 0], c[1] + y, c[2] + Q[:, 1]], q

class Tree:
    def __init__(s, seed): s.rng = np.random.default_rng(seed); s.kind = np.random.default_rng(seed + 100); s.C = []; s.ends = []; s.heads = []; s.ground = lambda x, z: 0 * np.asarray(x, float)      # ground: how high the sand lies there (m, the tree's foot = 0)
    def cord(s, *a, **k): k.setdefault("seed", len(s.C)); s.C.append(Cord(*a, **k)); return s.C[-1]
    def kin(s, since, name=None):      # all cords grown since then are of one kind of flesh: they share a tone
        s.n_kin = getattr(s, "n_kin", -1) + 1; [setattr(c, "kin", s.n_kin) for c in s.C[since:] if c.kin < 0]
    def branch(s, p, t, E, idx, depth=0, r0=None):
        """from p, going t, to the point where the ends E[idx] part, and on from there"""
        rng = s.rng; Q = E[idx]; n = len(idx); c = Q.mean(0); r = size(n) if r0 is None else r0
        if n == 1: q = Q[0]; f = 1.
        else:
            reach = np.linalg.norm(c - p); spread = max(np.linalg.norm((Q - c)[:, [0, 2]], axis=1).max(), .3); f = np.clip(1 - .95 * spread / (reach + .3 * spread), .22, .80); q = p + (c - p) * f; q[1] -= .10 * spread; q += rng.normal(0, .05, 3) * np.linalg.norm(q - p)      # it runs bare for as long as its ends lie close together, seen from where it stands
        L = np.linalg.norm(q - p); d = unit(q - p); t1 = unit(d * .8 + V(0, .30 if n > 3 else .9, 0) + t * .15); u = np.linspace(0, 1, max(4, int(L / .2) + 2))[:, None]; h = [(1 + 2 * u) * (1 - u) ** 2, u * (1 - u) ** 2, u * u * (3 - 2 * u), u * u * (u - 1)]
        X = h[0] * p + h[1] * t * L * .9 + h[2] * q + h[3] * t1 * L * .9; X = crook(X, rng, min(.16 * L ** .8, .30), 1.6) if L > .8 else even(X); r1 = size(n * .66) if n > 1 else R_END * .92; w = np.linspace(r, r1, len(X)); w = w * (1 + .10 * wander(len(w), rng, .9, .22)); s.cord(X, w, k=.42, fold=(4, .16) if r > .20 else (0, 0.), tag=1)
        if n == 1: s.heads.append((X, t1)); return
        P2 = Q[:, [0, 2]] - c[[0, 2]]
        if n >= 10 and depth == 0: m = 3 + (n > 26) + (n > 60); a = np.arctan2(P2[:, 1], P2[:, 0]) + rng.uniform(0, 6.28); o = np.argsort(a % 6.2832); parts = np.array_split(o, np.cumsum(rng.dirichlet(np.full(m, 9.)) * n).astype(int)[:-1])      # under a cloud the ribs part like those of an umbrella
        else: ax = np.linalg.svd(P2, full_matrices=False)[2][0]; k = P2 @ ax; cut = np.quantile(k, rng.uniform(.36, .64)); parts = [np.flatnonzero(k <= cut), np.flatnonzero(k > cut)]
        for g in parts:
            if len(g): s.branch(q, unit(t1 + .8 * unit(Q[g].mean(0) - q)), E, idx[g], depth + 1)
    def head(s, q, t, mid, big=1.):      # the living end: a cluster of round knobs, largest at its crown, a few loose ones down its stem; or, a patch of the crown at a time, short fingers or a low notched palm (all of them knobs looked like popcorn)
        X = q; q = X[-1]; kind = .5 + .30 * math.sin(1.7 * q[0] + .9 * q[1]) * math.cos(1.5 * q[2] - .6 * q[1]) + s.kind.uniform(-.34, .34); rng = s.rng if .30 < kind < .66 else s.kind; out = unit((q - mid) * [1, .4, 1]); up = unit(V(0, 1, 0) + .45 * out + .4 * t); R = max(big * HEAD * .74 * 3.2 ** rng.power(.8), .125); c = q + up * R * .55; n = int(rng.integers(7, 12)) if R > .17 else 6; e1 = unit(np.cross(up, [.3, .2, .9])); e2 = np.cross(up, e1)
        if kind <= .30:      # a small bush: stems all round it, each with a bead at its end, none as long as the next (five long ones side by side were a hand)
            m = 6 + int(R > .17) + int(R > .25) + int(rng.integers(0, 3)); a0 = rng.uniform(0, 6.28)
            for i in range(m): z = 1 - (i + .4) / m * .95; a = 2.39996 * i + a0 + rng.uniform(-.25, .25); o = math.sqrt(1 - z * z); d = unit(up * (z + .25) + (e1 * math.cos(a) + e2 * math.sin(a)) * o); L = R * rng.uniform(1.0, 1.75); r = max(R * rng.uniform(.20, .27), .045); e = q + up * R * .25 + d * L; s.cord(np.array([q - t * .12, q + up * R * .22 + d * L * .45, e]), np.array([R_END * .85, r, r * .95]), k=.45, tag=2); s.C.append(ball(e, r * rng.uniform(1.25, 1.55), .25, 2)); s.ends.append((e + d * r, r * 1.7))
            return
        if kind >= .66:      # a palm: broad across the water, thin along it, its rim in many small lobes
            a = rng.uniform(-.5, .5); w = unit(e1 * math.cos(a) + e2 * math.sin(a)); m = 6 + int(R > .18) + 2 * int(R > .26); r = max(R * .30, .05); s.cord(np.array([q - t * .1, q + up * R * .45, q + up * R * .95]), np.array([R_END, R * .42, R * .36]), k=.6, tag=2)
            for f in np.linspace(-1, 1, m) + rng.uniform(-.07, .07, m): b = f * 1.15; e = q + up * R * (.30 + 1.25 * math.cos(b)) * rng.uniform(.9, 1.1) + w * R * 1.35 * math.sin(b); s.cord(np.array([q + up * R * .35, q + up * R * .6 + w * R * .6 * math.sin(b), e]), np.array([r * 1.2, r * 1.3, r]), k=.8, tag=2); s.C.append(ball(e, r * rng.uniform(1.0, 1.35), .3, 2)); s.ends.append((e + unit(e - q) * r * .7, r * 1.6))
            return
        s.cord(np.array([q - t * .1, c]), np.array([R_END, R * .62]), k=.5, tag=2); s.C.append(ball(c + up * R * .28, R * .62, .30, 2))
        for i in range(n):
            z = 1 - (i + .5) / n * 1.35; a = 2.39996 * i + rng.uniform(-.25, .25); w = math.sqrt(max(1 - z * z, 0)); d = up * z + (e1 * math.cos(a) + e2 * math.sin(a)) * w; r = R * rng.uniform(.36, .50) * (1.05 - .25 * (i / n)); s.C.append(ball(c + d * R * .92, r, .28, 2)); s.ends.append((c + d * (R * .92 + r * .8), r))
        for _ in range(rng.integers(1, 4)): i = int(rng.uniform(.25, .9) * (len(X) - 1)); a = rng.uniform(0, 6.28); d = unit(e1 * math.cos(a) + e2 * math.sin(a) + .3 * up); s.C.append(ball(X[i] + d * R_END * .95, rng.uniform(.06, .10), .35, 2)); s.ends.append((X[i] + d * R_END * 1.6, .1))
    def crown(s, p, t, c, R, thick, gap=1.05, r0=None, big=1., **k):
        E, q = cloud(c, R, thick, s.rng, gap, **k); s.branch(np.array(p, float), unit(np.array(t, float)), E, np.arange(len(E)), 0, r0); mid = V(c[0], c[1] - 2.5, c[2])
        for (h, t1) in s.heads: s.head(h, t1, mid, big)
        s.heads = []; return len(E)

    def crown_on(s, lines, c, R, thick, gap=GAP, big=1., **k):
        """the cloud a limb carries, each strand of the limb running on into its own share of it: nothing ends, nothing is set on"""
        since = len(s.C); E, q = cloud(c, R, thick, s.rng, gap, **k); P = np.array([Y[-1] for Y, _ in lines]); t = [unit(Y[-1] - Y[-4]) for Y, _ in lines]; r = np.array([k_[-1] for _, k_ in lines]); D = P - P.mean(0) + .5 * (np.array(t) - np.mean(t, 0)); a = np.arctan2(D[:, 2], D[:, 0]); o = np.argsort(a); b = np.arctan2(E[:, 2] - c[2], E[:, 0] - c[0]); eo = np.argsort(b); n = len(E)
        share = r[o] ** PIPE; cut = np.r_[0, np.round(np.cumsum(share / share.sum()) * n)].astype(int); mid = (cut[1:] + cut[:-1]) // 2; best = min(range(0, n, 2), key=lambda z: (1 - np.cos(b[eo[(mid + z) % n]] - a[o])).sum()); m = V(c[0], c[1] - 2.5, c[2])
        for i, j in enumerate(o):
            idx = eo[(np.arange(cut[i], cut[i + 1]) + best) % n]
            if len(idx): s.branch(P[j], t[j], E, idx, 1, r[j])
        for (h, t1) in s.heads: s.head(h, t1, m, big)
        s.heads = []; s.kin(since); return n

    # ---- strands
    def wound(s, X, w, m, twist=.9, spread=.62, thin=.60, fold=(4, .20), k=.30, start=None, tag=0, close=(0., 0.), core=.60, foot=None, part=0.):
        """A limb as what it is: m strands wound round each other along X, whole radius w. twist: rad in 3 m; part: over the last so much of its length its strands leave it one by one, each to its own branch; close: the share of its length over which they draw together at its foot and its end. -> the strands' lines and radii"""
        rng = s.rng; since = len(s.C); X, w = even(X, .2, np.broadcast_to(np.asarray(w, float), (len(X),))); X = soften(X, w * 1.15); T, E, F = across(X); n = len(X); u = np.linspace(0, 1, n); out = []; a0 = np.arange(m) * 6.283 / m + rng.uniform(0, 6.28) if start is None else np.asarray(start); f = np.clip(rng.dirichlet(np.full(m, 5.)) * m, .35, 1.9); g = np.minimum(np.clip(u / close[0], 0, 1) if close[0] else 1, np.clip((1 - u) / close[1], 0, 1) if close[1] else 1) * np.ones(n); g = .35 + .65 * np.sin(g * math.pi / 2)
        for j in range(m): a = a0[j] + twist * u * n * .2 / 3 + .55 * wander(n, rng, 2.5, .2); rs = w * thin * f[j] ** .5 * (1 + .16 * wander(n, rng, 1.3, .2)); o = w * spread * g * (1 + .20 * wander(n, rng, 1.8, .2)); Y = X + (E * np.cos(a)[:, None] + F * np.sin(a)[:, None]) * o[:, None]; rs = rs * np.clip(1.6 * g - .6, .25, 1); Y, rs = foot(Y, rs, X[-1], w[-1]) if foot else (Y, rs); e_ = max(6, int(len(Y) * (1 - part * rng.random() ** 1.5))); Y, rs = Y[:e_], rs[:e_]; s.cord(Y, rs, k=k, fold=fold, tag=tag); out.append((Y, rs))
        q = w * (core + (.92 - core) * np.clip((1 - g) / .65, 0, 1)); e = n if close[1] else max(4, int(n * .95)); Y, rs = X[:e], (q * np.interp(u, [0, .75, 1], [1, 1, .62 if e < n else 1]))[:e]
        if foot: t = Y[-1] - Y[-2]; d = np.linspace(0, 1, 9)[1:, None]; Y = np.vstack([Y, Y[-1] + d * [t[0] * 2, -Y[-1][1] - .5, t[2] * 2]]); rs = np.r_[rs, rs[-1] * (1 + 1.6 * d[:, 0] ** 3)]      # and it too goes down into the sand (it hung there as a blunt stub), wider where it enters it (else it stood on it like a sawn-off pipe)
        s.cord(Y, rs, k=k, tag=tag); s.kin(since); return out      # (where they draw together they become one body; where they part, its middle thins out between them)
    def root(s, p, a, reach, r, split=True, tag=3, k=.34, bend=1., give=False, arch=0., far=False):
        """out over the sand from p towards a (radians): down in the flare of a buttress, then winding along the sand, parting once or twice, lower and thinner until the sand has it. give: only its line, for a strand that runs on into it; arch: m that it stands free of the sand on its way, where the current took the sand from under it; far: one of the great ones, that comes down from higher in a long slope and lies on the sand for most of its way"""
        rng = s.rng; n = max(8, int(reach / .2)); u = np.linspace(0, 1, n); st = reach / n; a = a + bend * (rng.choice([-1, 1]) * rng.uniform(.10, .45) * u ** 1.4 + (.20 * wander(n, rng, 1.7, st) if not far else .62 * np.minimum(3 * u, 1) * wander(n, rng, 3.0, st))); d = np.c_[np.cos(a), 0 * a, np.sin(a)] * st; X = np.array(p, float) + np.r_[np.zeros((1, 3)), np.cumsum(d[:-1], 0)]; w = r * ((1.30 - .78 * u ** .9) if far else (1 - .72 * u ** .9)) * (1 - (.82 if far else .55) * u ** 5)
        low = -(.10 if far else .35) * w - min(.62, .15 * reach) * u ** (4.5 if far else 2.2) + .16 * w * wander(n, rng, 1.3, st); lam = max(.55, .74 * p[1]) * (2.3 if far else 1.); g = s.ground(X[:, 0], X[:, 2]); g = g + (p[1] * .4 - g[0]) * (1 if g[0] > p[1] * .4 else 0) * np.exp(-u * 3); low = low + g; low += arch * np.sin(np.pi * np.clip((u - .22) / .5, 0, 1)) ** 2; X[:, 1] = low + (p[1] - low[0]) * np.exp(-u * reach / lam); X[:, 1] -= (.55 * w * np.clip(wander(n, rng, 2.4, st), -.3, 1.2) * np.clip(4 * u - .8, 0, 1) if far else 0.); keep = max(4, int((X[:, 1] > g - .35 - w * .6).sum())); X, w = X[:keep], np.maximum(w[:keep], .045)
        if getattr(s.ground, "body", None) is not None and keep > 8:      # where the bed breaks off under it, it lies against the face
            gx = np.abs(s.ground(X[:, 0] + .2, X[:, 2]) - s.ground(X[:, 0] - .2, X[:, 2])) + np.abs(s.ground(X[:, 0], X[:, 2] + .2) - s.ground(X[:, 0], X[:, 2] - .2)); at = np.clip((gx / .4 - .6) / .6, 0, 1); at = np.convolve(np.pad(at, 3, mode="edge"), np.ones(7) / 7, "valid") * np.clip(np.arange(keep) * st / 1.2 - .4, 0, 1); X = s.press(X, w, .35, at)
        if not give: s.cord(X, w, k=k, fold=(3, .18) if r > .3 else (0, 0.), tag=tag)
        if far and len(X) > 12:      # a great root is a rope, not a pipe: strands of its own wind along it and leave it one after another, each on its own way into the sand
            up = np.gradient(X, axis=0); up /= np.linalg.norm(up, axis=1)[:, None]; side = np.cross(up, [0, 1, 0]); side /= np.linalg.norm(side, axis=1)[:, None]; top = np.cross(side, up); m = len(X)
            for j, f in enumerate((.30, .46, .62, .80)):
                e = int(min(f + rng.uniform(-.07, .07), .97) * m); b0 = rng.integers(0, 3); e = min(max(e, b0 + 6), m); i = np.arange(b0, e); ph = rng.uniform(0, 6.283) + rng.choice([-1, 1]) * (i * st / rng.uniform(1.6, 2.6)); ph = np.pi / 2 + (np.abs((ph / np.pi) % 2 - 1) * 2 - 1) * 1.45; q = rng.uniform(.38, .56) * w[i] * np.interp(i, [b0, b0 + 6], [.6, 1]); o = (w[i] * .98 - q * .22)[:, None]; Q = X[i] + o * (np.cos(ph)[:, None] * side[i] + np.sin(ph)[:, None] * top[i])
                g_ = 1 if np.cos(ph[-1]) > 0 else -1; way = np.arctan2(side[e - 1] @ [0, 0, 1], side[e - 1] @ [1, 0, 0]); aw = np.arctan2(up[e - 1][2], up[e - 1][0]); turn = np.sign((way - aw + np.pi) % (2 * np.pi) - np.pi) * g_; Z, zw = s.root(Q[-1], aw + turn * rng.uniform(.25, .5), max(reach * (1 - f) * rng.uniform(.7, 1.1), 1.6), q[-1], give=True, split=True, tag=tag, bend=.8)
                Q = np.vstack([Q, Z[1:]]); q = np.r_[q, zw[1:]]; c = np.exp(-((np.arange(len(Q)) - e + b0) / 4.) ** 2)[:, None]
                for _ in range(12): Q[1:-1] += .45 * c[1:-1] * (Q[:-2] + Q[2:] - 2 * Q[1:-1])
                s.cord(soften(Q, q), q, k=.05, fold=(3, .22), tag=tag)
        if split and reach > 2.2:
            for f in ([.42, .66] if far else [.30, .58] if reach > 4.5 else [.42]):
                i = int(f * n)
                if i < len(X) - 3 and rng.random() < .65: s.root(X[i], a[i] + rng.choice([-1, 1]) * rng.uniform(.35, .65), reach * (1 - f) * rng.uniform(.9, 1.2), w[i] * .78, reach > 4 and f < .5, tag=tag)
        return X, w
    def tie(s, X, w, lines, k=.5, fold=(3, .18), tag=0):
        """a late strand along X that comes out of one of `lines` and goes into another: its two ends lie in the middle of what stands nearest"""
        A = np.vstack(lines); T = cKDTree(A); a, b = A[T.query(X[0])[1]], A[T.query(X[-1])[1]]; X = curve(np.vstack([a, X[2:-2:3], b]), .2); u = np.linspace(0, 1, len(X)); w = w * (1 + .2 * wander(len(X), s.rng, .9, .2)) * (.45 + .55 * np.sin(np.pi * u) ** .5); s.cord(soften(X, w), w, k=k, fold=fold, tag=tag)
    def grip(s, p, a, reach, r, drop=2.4, split=2, tag=3, keep_out=None, lean=0):
        """a root that holds the rock: out over the bed towards a (radians), and where the bed breaks off down over its edge, bed by bed, close to the stone, parting there like a hand; its ends go into the rock's cracks"""
        rng = s.rng; st = .10; q = np.array([p[0], p[2]], float); y0 = float(s.ground(*q)[0]); n = int(reach / st); wd = .55 * wander(n + 1, rng, 2.6, st); d = V(math.cos(a), math.sin(a))[:2]; L = []; e = .16; edge = []; was = 0.; stone = getattr(s.ground, "stone", None); off = 0; body = getattr(s.ground, "body", None) is not None; lean0 = (rng.choice([-1, 1]) if not lean else lean) * rng.uniform(.25, .90) if body else 0.; quick = .20
        for i in range(n):
            g = s.ground(q[0] + np.array([0, e, -e, 0, 0]), q[1] + np.array([0, 0, 0, e, -e])); G = np.array([g[1] - g[2], g[3] - g[4]]) / (2 * e); m = float(np.hypot(*G)); k = np.clip((m - .3) / .7, 0, 1) * .6; want = (1 - k) * np.array([math.cos(a + wd[i]), math.sin(a + wd[i])]) - k * G / (m + 1e-6)
            if body and m > .7:      # down a steep face it is no plumb line: it goes aslant over the face, now to one side, now to the other, as it finds its hold (turn = its angle from straight down, on the face itself; a branch keeps to its own side of the root it left, or the two close into a ring)
                D = -G / (m + 1e-6); quick = .20 + .35 * np.clip(m - .7, 0, 1); turn = np.clip(lean0 + 1.2 * wd[i], -1.05, 1.05); f = np.clip((m - .7) / .6, 0, 1); steep = math.sin(turn) * np.array([-D[1], D[0]]) + math.cos(turn) / math.sqrt(1 + m * m) * D; want = (1 - f) * want + f * 1.6 * steep / np.linalg.norm(steep)
            if keep_out is not None: want = want + keep_out(q)
            if stone is not None:      # it holds rock: on a level bed it turns away from open sand (never at an edge: there it goes down), and where it gets there all the same it soon ends (a thin one lying across a sand lane was a wire)
                b_ = stone(q[0] + np.array([0, .35, -.35, 0, 0]), q[1] + np.array([0, 0, 0, .35, -.35])); want = want + .8 * max(0., 1 - m / .5) * np.array([b_[1] - b_[2], b_[3] - b_[4]]); off = off + 1 if b_[0] < .4 else 0
                if off * st > (.25 if r < .16 else 1.1): break
            d = (1 - quick) * d + quick * want; quick = .20; d /= np.linalg.norm(d); nn = np.array([-G[0], 1., -G[1]]); nn /= np.linalg.norm(nn); L.append((q[0], g[0], q[1], *nn, m)); fall = float(G @ d); q = q + d * st / math.sqrt(1 + min(fall * fall, 60.))
            if m > .8 >= was: edge.append(i)
            was = m
            if y0 - g[0] > drop: break
        L = np.array(L); n = len(L)
        if n < 12: return
        u = np.linspace(0, 1, n); w = r * (1.08 - .86 * u ** .8) * (1 + .12 * wander(n, rng, 1.2, st)); up = np.array([np.convolve(np.pad(c, 4, mode="edge"), np.ones(9) / 9, "valid") for c in L[:, 3:6].T]).T; up /= np.linalg.norm(up, axis=1)[:, None]
        X = L[:, :3] + up * (w * (.42 - 1.3 * np.clip((u - .88) / .12, 0, 1) ** 2))[:, None]; X[0] = p; h = np.exp(-np.arange(n) * st / .9)[:, None]; X = X + (np.array(p) - (L[0, :3] + up[0] * w[0] * .42)) * h * (np.arange(n) > 0)[:, None]; w = np.maximum(w * np.where(u > .75, 1 - .7 * (u - .75) / .25, 1), .045)
        X = s.press(X, w, .42 - (2.6 + .07 / w) * np.clip((u - .86) / .14, 0, 1) ** 2, np.clip(1 - 1.15 * h[:, 0], 0, 1))      # its tip goes right into the stone: only just under, it came out again below the brow as a peg
        j_ = slice(None, None, 2 if r > .14 else 1); s.cord(X[j_], w[j_], k=.22, fold=(3, .20) if r > .2 else (0, 0.), tag=tag)
        if split:
            at = []      # one at a time, a good way apart, thick and thin: several from one spot are a hand
            for i in sorted([max(int(i - rng.uniform(.2, 1.4) / st), 6) for i in edge[:3]] + [int(rng.uniform(.25, .75) * n)]):
                if i < n - 10 and (not at or i - at[-1] > 1.5 / st): at.append(i)
            for f in (rng.uniform(.62, .74), rng.uniform(.80, .90)):      # and thin ones near its end, as water parts on a slope
                i = int(f * n)
                if r > .10 and i < n - 5 and rng.random() < .8: j = min(i + 4, n - 1); b = math.atan2(L[j, 2] - L[i, 2], L[j, 0] - L[i, 0]); o_ = rng.choice([-1, 1]); s.grip(X[i], b + o_ * rng.uniform(.4, .9), rng.uniform(1.3, 2.6), max(w[i] * rng.uniform(.40, .65), .04), drop=.9, split=0, tag=tag, keep_out=keep_out, lean=o_)
            side = rng.choice([-1, 1])
            for i in at: j = min(i + 4, n - 1); b = math.atan2(L[j, 2] - L[i, 2], L[j, 0] - L[i, 0]); side *= rng.choice([-1, -1, 1]); s.grip(X[i], b + side * rng.uniform(.30, .75), max((n - i) * st * rng.uniform(.8, 1.3), 2.6), w[i] * rng.uniform(.42, .82), drop=max(drop - (y0 - L[i, 1]), .6), split=split - 1, tag=tag, keep_out=keep_out, lean=side)
    # ---- main roots: few, thick, each on a way of its own over the rock and into a crack of it
    def main_root(s, way, r0, r1=.10, crack=.62, rise=.75, amp=.16, thick=((0, 1.), (.10, .86), (.28, .68), (.50, .48), (.78, .26), (1., .09)), within=0.):
        """the middle line of a main root: `way` (n x 2, her own metres) from the foot of her trunk to where it goes into the rock. Thick where the trunk stands on it, thinner all the way; half sunk, over the beds' edges and down their faces close to the
        stone, and in its last three quarters of a metre it dives into its crack (sunk little by little over metres its skin grazed the stone: torn flaps, and scraps of it came out again further on). crack: from which share of its length on the rock has parted. within: m of it that stand inside the trunk, slim at first (begun at the trunk's foot it was a ball there). -> line, radius, how far it stands out (share of its radius), metres along it"""
        rng = s.rng; X = curve(np.c_[way[:, 0], 0 * way[:, 0], way[:, 1]], .12); Y = gaussian_filter1d(X, 7., axis=0, mode="nearest"); e = np.clip(np.minimum(np.arange(len(X)), np.arange(len(X))[::-1]) / 12., 0, 1)[:, None]; X = X + (Y - X) * e; n = len(X);      # (no elbows: with them it was an octopus's arm)
        t = np.gradient(X, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; u = np.linspace(0, 1, n); X = X + np.c_[-t[:, 2], 0 * u, t[:, 0]] * (amp * wander(n, rng, 2.4, .12) * np.clip(4 * u, 0, 1) * np.clip(6 * (1 - u), 0, 1))[:, None]
        X[:, 1] = s.ground(X[:, 0], X[:, 2]); X = even(X, .12); n = len(X); t = np.gradient(X, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; e = np.c_[-t[:, 2], 0 * t[:, 0], t[:, 0]]; e = np.apply_along_axis(lambda x: np.convolve(np.pad(x, 4, mode="edge"), np.ones(9) / 9, "valid"), 0, e); e /= np.linalg.norm(e, axis=1)[:, None] + 1e-6; X = X + e * (1.3 * amp * (wander(n, rng, 1.2, .12) + np.sin(np.arange(n) * .12 * 2 * math.pi / 1.7 + rng.uniform(0, 6.28))) * np.clip((np.abs(t[:, 1]) - .3) / .35, 0, 1) * np.clip(.12 * (n - 1 - np.arange(n)) / .5, 0, 1))[:, None]; m = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; u = m / m[-1]; w = np.maximum(r0 * np.interp(u, *np.array(thick).T) * (1 + .13 * wander(n, rng, 1.7, .12) * np.clip(5 * u, 0, 1)), r1); w = w * (np.interp(m, [0, within + .5], [.45, 1]) if within else 1)
        out = np.interp(u, [0, .12, .30, .80, 1], [.50, .44, .36, .30, .18]); dive = np.clip(1 - (m[-1] - m) / .75, 0, 1); out = out - dive ** 1.6 * (1.1 + .22 / np.maximum(w, .05)); X[:, 1] += out * w; free = np.exp(-m / 1.1); hold = np.clip(1 - 1.6 * free, 0, 1); foot = X.copy()
        X = s.press(X, w, out, hold); X = soften(X, w * .7); X = s.press(X, w, out, hold); X[:, 1] += rise * r0 * free; return X, w, out, m
    def bed_of(s, X, w, wide, k=.12, tag=3):
        """the body of a main root: broad and low, `wide` times as broad as it is high, and deep enough to fill what lies hollow under it (round and high it lay on the rock like a pipe, with a dark gap where a ledge drops; its two sides stand a third of their girth out of the rock, or they graze it and end in torn flaps)"""
        side, top = s.frame(X); g = (w * (wide - .62) * .80)[:, None] * side
        for q, r, d in ((g, .50, 0.), (-g, .50, 0.), (0 * g, .62, 0.), (.48 * g, .64, .20), (-.48 * g, .64, .20)): s.cord(soften(s.lay(X + q - top * (d * w)[:, None], X, (.26 - d) * w, w), w * r), w * r, k=k, fold=(3, .16) if d < .1 else (0, 0.), tag=tag)
    def lay(s, P, X, most, w):
        """what runs along a root (X) beside its middle keeps to the stone under itself: no farther out of it than `most` (m; below 0 = in it). Carried along at the middle's height, its side stood in the air where a ledge drops beside it, like a fin. No farther down than half the root's girth (w), or a wide root came apart at the edge of a bed"""
        body = getattr(s.ground, "body", None)
        if body is None: return P
        m = np.r_[0, np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=1))]; hold = np.clip(1 - 1.6 * np.exp(-m / 1.1), 0, 1); Q0 = P
        for _ in range(4): d, n, far = body.off(P, .95); P = P - (.8 * np.clip(d - most, 0, .4) * hold * np.where(np.isfinite(far), 1., 0.))[:, None] * n
        D = P - Q0; l = np.linalg.norm(D, axis=1); return Q0 + D * np.minimum(1, .5 * w / np.maximum(l, 1e-9))[:, None]
    @staticmethod
    def frame(X):      # across a root on the rock: to its right, and out of the rock
        T = np.gradient(X, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; side = np.cross(T, [0, 1, 0]); side = gaussian_filter1d(side / (np.linalg.norm(side, axis=1)[:, None] + 1e-9), 2., axis=0, mode="nearest"); side /= np.linalg.norm(side, axis=1)[:, None] + 1e-9; return side, np.cross(side, T)
    def strand_on(s, X, w, a, r, i0, i1, drift=0., close=7, lift=0., wide=None):
        """a strand that runs along a main root (X, w) from its point i0 to i1: at the angle a round it (0 = its right side, pi / 2 = its back), r thick (a share of w); where it ends it goes down into the root, so that the root grows thinner strand by strand, as it grew thicker"""
        side, top = s.frame(X); wide = np.ones(len(X)) if wide is None else wide; i = np.arange(i0, i1); n = len(i); v = (i - i0) / max(n - 1, 1); a = a + drift * v + .45 * wander(n, s.rng, 2.6, .12); a = np.clip(a, .36, math.pi - .36)      # (one that lay at the stone's height along the root's side was a flat hem)
       
        end = np.clip((i1 - 1 - i) / (1. * close), 0, 1); end = end * end * (3 - 2 * end); q = (r[i] if np.ndim(r) else r) * w[i] * (1 + .14 * wander(n, s.rng, 1.1, .12)) * (.45 + .55 * end); o = (w[i] * ((.92 + lift) * end + .10) - q * .30 * end)[:, None]; P = X[i] + o * ((np.cos(a) * wide[i])[:, None] * side[i] + (np.sin(a) * np.interp(wide[i], [1, 1.6, 2], [1, .76, .66]))[:, None] * top[i]); return soften(s.lay(P, X[i], w[i] * (np.sin(a) ** 2 + .24), w[i]), q), q
    def creep(s, p, d, reach, r, tag=3, k=.3, shy=None, up=None):
        """a thin root that feels its way over the stone from p towards d and turns into the joints between the beds: of the ways before it it takes the one that lies deepest. It thins out and goes in. shy: (tree of points of other roots, how near it may come, m, from which metre of its own on): it turns away from them, and ends before one it cannot pass. up(X): how far the rock will rise there (root_cracks.py shoulder). -> line, radius"""
        b = s.ground.body; rng = s.rng; st = .09; q = np.array(p, float); d = d0 = unit(np.array(d, float)); X, M = [], []; bias = .25 * wander(int(reach / st) + 1, rng, .9, st)
        for i in range(int(reach / st)):
            h, n, far = b.off(q[None], 1.2)
            if not np.isfinite(far[0]): break
            n = n[0]; q = q - n * h[0]; d = unit(d - n * (d @ n)); g = np.cross(n, d); X.append(q.copy()); M.append(n); a = np.array([-.75, -.5, -.25, 0, .25, .5, .75]); D = d * np.cos(a)[:, None] + g * np.sin(a)[:, None]; e, j = b.tree.query(q + D * .20, k=4); c = b.shade[np.minimum(j, len(b.P) - 1)].mean(1) + .30 * np.maximum(e.mean(1) - .12, 0) / .1 + .10 * (a - bias[i]) ** 2
            if shy and i * st > shy[2]:
                near = shy[0].query(q + D * .45)[0]; c = c + 1.6 * np.clip(1 - near / shy[1], 0, 1) + 1.5 * np.clip(.55 - D @ d0, 0, 1)      # (and keeps its course: turning away from all it met it curled up like a worm)
                if near.max() < .35 * shy[1]: break
            d = unit(.62 * d + .38 * D[int(np.argmin(c))]); q = q + d * st
        if len(X) < 7: return
        X, M = np.array(X), np.array(M); u = np.linspace(0, 1, len(X)); w = np.maximum(r * (1 - (.86 if shy else .62) * u ** (.8 if shy else 1.2)) * (1 + .14 * wander(len(X), rng, .7, st)), .042 if shy else .028)
        for _ in range(3): M[1:-1] = .5 * M[1:-1] + .25 * (M[:-2] + M[2:]); X[1:-1] = .5 * X[1:-1] + .25 * (X[:-2] + X[2:])
        X = X + M * ((.28 if shy else .45) * w - np.clip(1 - (1 - u) * len(X) * st / .35, 0, 1) ** 1.6 * (1.5 * w + .12))[:, None] + (0 if up is None else M * (up(X) * np.clip(np.arange(len(X)) * st / .6, 0, 1))[:, None]); X[0] = p; s.cord(X, w, k=k, tag=tag); return X, w
    def press(s, X, w, sunk, hold):
        """a line X of a root (radii w) laid against the face of the carved stone: `sunk` (share of w) of it stands out of the stone, `hold` 0..1 how firmly each point is held to it"""
        body = getattr(s.ground, "body", None)
        if body is None: return X
        X = np.array(X, float)
        for _ in range(5):
            d, n, far = body.off(X, .95); m = (np.clip(sunk * w - d, -.4, .4) * hold * np.where(np.isfinite(far), 1., 0.))[:, None] * n; X = X + .8 * m
            Y = X.copy(); Y[1:-1] += .30 * hold[1:-1, None] * (X[:-2] + X[2:] - 2 * X[1:-1]); X = Y
        return X
    def prop(s, p, a, far, r, tag=3):
        """a root that left the trunk high up and stands free: the sand it once lay on is gone"""
        rng = s.rng; o = lambda d, y, e=0.: np.array(p, float) * [1, 0, 1] + V(math.cos(a + e) * d, y, math.sin(a + e) * d); X = crook(curve([V(*p) - [math.cos(a) * .5, -.9, math.sin(a) * .5], p, o(.9, p[1] + .05), o(far * .45, p[1] * .86, .05), o(far * .78, p[1] * .42, .12), o(far, .05, .16), o(far + .7, -.12, .18)]), rng, .14, 1.6); w = r * np.interp(np.linspace(0, 1, len(X)), [0, .3, .75, 1], [.8, 1., .82, .95]); s.cord(X, w, k=.4, fold=(3, .20), tag=tag)
        for g in (-1, 0, 1): s.root(X[-4], a + .16 + g * rng.uniform(.5, .8), rng.uniform(2.0, 3.4), r * (.8 if g == 0 else .62), tag=tag)

def ring(M, r, y, drift, twist, rng=None, noise=.5, doors=(), windows=(), R=None, top=None):
    """Strands coming down round a hollow: angles th[level, strand]. Each keeps its way, wanders, draws to a neighbour that runs close by, keeps out of doors and windows [(angle, y, half width m, half height m)],
    and near the sand is drawn into its bundle (drift: [(angle, share of the strands)])."""
    dy = -(y[1] - y[0]); th = np.zeros((len(y), M)); th[0] = np.sort(rng.uniform(0, 6.283, M)) if top is None else top; own = np.asarray(drift); ph = rng.uniform(0, 6.28, (M, 3)); wr = lambda a: (a + math.pi) % (2 * math.pi) - math.pi
    for i in range(1, len(y)):
        a = th[i - 1]; Rr = R(y[i]); x = wr(a[:, None] - a[None]) * Rr; gap = np.abs(x) - .85 * (r[:, None] + r[None]); f = -np.sign(x) * (np.where((gap > 0) & (gap < .9), .55 * np.sin(np.pi * np.clip(gap / .9, 0, 1)), 0) + np.where(gap < -.25 * (r[:, None] + r[None]), -.55, 0)); np.fill_diagonal(f, 0); v = f.sum(1).clip(-.8, .8) + noise * (np.sin(1.1 * y[i] + ph[:, 0]) + .6 * np.sin(2.3 * y[i] + ph[:, 1])) * .5 - twist * Rr
        for da, dy_, hw, hh in list(doors) + list(windows):
            q = (y[i] - dy_) / hh; q = max(abs(q) - .35, 0) / .65 if y[i] > dy_ or dy_ > 1.8 else 0.
            if q < 1.6: need = hw * math.sqrt(max(1 - (q / 1.6) ** 2, 0)) + r; e = wr(a - da) * Rr; push = np.clip(need - np.abs(e), 0, 1.5); v += np.where(e >= 0, 1, -1) * push * 2.2
        k = np.clip((3.4 - y[i]) / 2.4, 0, 1); v += k * 1.2 * np.clip(wr(own - a) * Rr, -1.6, 1.6); th[i] = a + v * dy / Rr
    return th

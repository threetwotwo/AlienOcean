"""A chimney through the First Cave's roof, along the midday sun, so that its light lands where the nurse sharks sleep (12 to 1 o'clock with the Canyons' turn). Cut through every rock piece it meets, with
walls of its own; she can swim up it. And the picture's sleeping nurse shark as one body for the game's own three (blockout_colony.gd "rest"). Usage: first_cave_light.py <raw folder> <pack>, after first_cave.py, before coral_trees_bake.gd. Run again, it starts from the uncut pieces it kept (raw folder/uncut)."""
import base64, json, os, shutil, struct, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from canyons_level import raw, skin_down
import picture_corals
from picture_corals import glb
from ledge_rock import noise3
from carve_stone import carve
SUN = np.array([.19, -.028, .981]); SUN = SUN / np.linalg.norm(SUN)      # toward the midday sun, in the water
LOW, HIGH = -12.0, -1.0      # m; the roof lies between these heights
# Two openings: where the light lands at a quarter to one, how wide, how many times as long. The first wakes the sleeping sharks; the small one lies over the teal corals, which stood in the shade (every blind judge, 25 Dec).
# One long opening over both looked as good, but it laid sun on the beds the sharks move to for shade (tests/run_cave_noon.sh N1, N3, N4).
HOLES = [("cavelight", [25.7, -20.4, -19.3], 1.75, 1.0), ("cavelight2", [21.2, -20.7, -18.9], 1.15, 1.35)]
def over(foot, wide, long):
    global FOOT, WIDE, LONG, E1, E2
    FOOT, WIDE, LONG = np.array(foot), wide, long; E1 = np.cross([0, 1.0, 0], SUN); E1 /= np.linalg.norm(E1); E2 = np.cross(SUN, E1)      # along the hole, across it; along it all is measured in LONG metres, so an oval is a circle to what follows
over(*HOLES[0][1:])

def rim(a, h):      # its width by angle and height: uneven, wider at both mouths
    x, y = np.cos(a) * 1.6, np.sin(a) * 1.6; return WIDE * (1 + .16 * noise3(x + 9, y + 9, h * .5 + 20, 1.5, 31) + .06 * noise3(x + 9, y + 9, h + 20, .5, 32))
def flat(v):
    d = v - FOOT; h = d @ SUN; x, y = d @ E1 / LONG, d @ E2; return np.arctan2(y, x), np.hypot(x, y), h
def read(f):
    b = open(f, "rb").read(); nv, ni = struct.unpack("<ii", b[:8]); a = np.frombuffer(b, "<f4", nv * 10, 8); q = lambda s: (lambda m: np.c_[m[:, 0], -m[:, 2], m[:, 1]].astype(float))(a[s * nv * 3:(s + 1) * nv * 3].reshape(-1, 3))
    return q(0), q(1), a[nv * 6:].reshape(-1, 4).astype(float), np.frombuffer(b, "<i4", ni, 8 + nv * 40).reshape(-1, 3)[:, ::-1].copy()

def fine(v, N, K, t, most=.45):      # wide faces near the hole are quartered first: a flat lid (shadow and collision pieces are coarse) has no corner inside it, so it stayed shut (24 Dec)
    while True:
        Q = v[t]; c = Q.mean(1); wide = np.linalg.norm(Q - np.roll(Q, 1, 1), axis=2).max(1); _, r, h = flat(c); e = np.where((wide > most) & (r < 2.6 + wide) & (c[:, 2] > LOW - wide) & (c[:, 2] < HIGH + wide))[0]
        if not len(e): return v, N, K, t
        a, b, c = t[e].T; k = len(v); m = len(e); mid = lambda q: np.r_[q, (q[a] + q[b]) / 2, (q[b] + q[c]) / 2, (q[c] + q[a]) / 2]; v, N, K = mid(v), mid(N), mid(K); x = k + np.arange(m); y = x + m; z = y + m
        t = np.r_[np.delete(t, e, 0), np.c_[a, x, z], np.c_[x, b, y], np.c_[z, y, c], np.c_[x, y, z]]

def cut(v, t):      # faces wholly inside go; what is left is pulled out to the rim, so the hole's edge is clean
    a, r, h = flat(v); R = rim(a, h); on = (v[:, 2] > LOW) & (v[:, 2] < HIGH) & (r < R); t = t[~on[t].all(1)]; e = np.where(on)[0]
    v = v.copy(); v[e] = FOOT + SUN * h[e, None] + (E1 * LONG * np.cos(a[e])[:, None] + E2 * np.sin(a[e])[:, None]) * R[e, None]; return v, t, len(e)

BEDS = [[25.9, -20.9, 285, 3.0], [24.5, -19.3, 62, 2.8], [24.85, -20.75, -8, 2.6]]      # the picture's: x, y, heading (degrees from east, against the clock), length
def shark(RAW, PACK):      # the seven parts of its scene (its src/nurse.py) in one: 1 m long, nose north, belly at 0
    V, N, K, T, k = [], [], [], [], 0
    for j in range(7):
        a, n, c, t = glb(os.path.join(PACK, "mesh", "nurse0_%d.glb" % j)); V.append(a); N.append(n); K.append(c[:, :3]); T.append(t + k); k += len(a)
    V, N, K, T = [np.concatenate(q).astype(float) for q in (V, N, K, T)]; g = lambda q: np.c_[-q[:, 2], -q[:, 0], q[:, 1]]; V, N = g(V), g(N); T = T.astype(int)      # its nose lies to -x, up is +y
    v, t = skin_down(V, T, .3); i = cKDTree(V).query(v, k=3)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1, keepdims=True); f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); t = t if (f * n[t].mean(1)).sum() > 0 else t[:, ::-1]
    C = np.c_[(lambda c: (c * .45 + c.mean(1, keepdims=True) * .55) * [.66, .62, .62])(K[i].mean(1)), np.full(len(v), .6)]      # a grey tan: its own brown glowed orange in the sunbeam
    raw(os.path.join(RAW, "nurse_shark.raw"), v, n, C, t); print("shark", v.min(0).round(2), v.max(0).round(2), len(t), "triangles")

SHEET = (18.5, 32.5, -27.0, -13.5)      # x, x, y, y of the sand with the picture's own ripples
UNDER = .06                             # m the 1 m ground lies below it
covered = lambda x, y: (x > SHEET[0] + .8) & (x < SHEET[1] - .8) & (y > SHEET[2] + .8) & (y < SHEET[3] - .8)

def hollow(P, low=-19.74, whole=1.9, edge=2.2):      # the sharks lie at -19.66 in a bed they have worn into the sand: it stood 11 cm over their bellies and swallowed the front one's jaw (24 Dec)
    g = P["ground"]; f = os.path.join(HERE, "sandboxes", "canyons", "ground.b64"); G = np.frombuffer(base64.b64decode(open(f).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0; y, x = np.mgrid[0:g["ny"], 0:g["nx"]]
    if g.pop("sheets", None): G = np.where(covered(x + g["x0"], y + g["y0"]), G + UNDER, G)      # run again: the ground comes back up first, or it would sink a little every time
    d = np.min([np.hypot(x * g["cell"] + g["x0"] - bx - t * m * np.cos(np.radians(a)), y * g["cell"] + g["y0"] - by - t * m * np.sin(np.radians(a))) for bx, by, a, m in BEDS for t in (-.4, 0, .4)], axis=0); k = np.clip((whole + edge - d) / edge, 0, 1); k = k * k * (3 - 2 * k)
    G = np.minimum(G, G + (low - G) * k); open(f, "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode()); print("bed in the sand:", int((k > 0).sum()), "cells")

NOON = [np.array([x, -.028, (1 - x * x - .028 ** 2) ** .5]) for x in (.07, .13, .19, .25, .32)]      # the sun in the water, a quarter past twelve to a quarter past one
TURF = np.array([.135, .15, .075])      # paint of the short algae that live where the sun falls
def turf(RAW, parts, cell=.12, lo=np.array([10., -32., -21.5]), hi=np.array([42., -8., .5])):      # Stone the sun reaches is never bare and pale: algae take it. Where a midday ray gets down through the hole or a crack, the paint sinks to theirs, soft at the edge; left pale it burnt out to white beside the dim room (25 Dec)
    from numba import njit, prange
    @njit(parallel=True)
    def free(V, lo, c, O, s):
        o = np.zeros(len(O), np.float32)
        for i in prange(len(O)):
            p = (O[i] - lo) / c; k = 4.0; ok = True
            while ok:
                q = p + s * k; a, b, d = int(q[0]), int(q[1]), int(q[2]); k += .7
                if d >= V.shape[2] or a < 0 or b < 0 or a >= V.shape[0] or b >= V.shape[1]: break
                if d >= 0 and V[a, b, d]: ok = False
            o[i] = ok
        return o
    n = np.ceil((hi - lo) / cell).astype(int); V = np.zeros(n, np.uint8); r = np.random.default_rng(1); mine = [q for q in parts if q.startswith("cave")]
    for q in parts:
        f = os.path.join(RAW, q + "_shade.raw")
        if not os.path.exists(f): continue
        v, _, _, t = read(f); Q = v[t]; Q = Q[((Q.max(1) > lo) & (Q.min(1) < hi)).all(1)]
        if not len(Q): continue
        m = np.ceil(np.linalg.norm(np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0]), axis=1) / 2 / cell ** 2 * 5).astype(int) + 1; i = np.repeat(np.arange(len(Q)), m); a, b = r.random((2, len(i))); w = a + b > 1; a[w], b[w] = 1 - a[w], 1 - b[w]; g = ((Q[i, 0] + (Q[i, 1] - Q[i, 0]) * a[:, None] + (Q[i, 2] - Q[i, 0]) * b[:, None] - lo) / cell).astype(int); g = g[((g >= 0) & (g < n)).all(1)]; V[tuple(g.T)] = 1
    bare = os.path.join(RAW, "bare"); os.makedirs(bare, exist_ok=True); [shutil.copy(os.path.join(RAW, q + ".raw"), bare) for q in mine]      # (kept, so that a second run paints clean stone)
    all_ = [read(os.path.join(RAW, q + ".raw")) for q in mine]; v = np.concatenate([q[0] for q in all_]); N = np.concatenate([q[1] for q in all_]); sun = np.mean([free(V, lo, cell, v + N * .2, s) * (N @ s > .1) for s in NOON], axis=0) ** .5
    k = cKDTree(v).query(v, k=40, workers=-1)[1][:, ::3]; soft = sun[k].mean(1); soft = soft[k].mean(1); soft = np.clip(soft * 1.5 + .25 * (soft > .02) * noise3(*v.T, .35, 77), 0, 1); tone = 1 + .35 * noise3(*v.T, .22, 78) * .6; at = 0
    for q, (a, b, K, t) in zip(mine, all_):
        w = soft[at:at + len(a), None] * .82; at += len(a); K = K.copy(); K[:, :3] = K[:, :3] * (1 - w) + (TURF * tone[at - len(a):at, None] + K[:, :3] * .12) * w; raw(os.path.join(RAW, q + ".raw"), a, b, K, t)
    print("algae where the sun falls: %.1f %% of the cave's stone" % (100 * (soft > .4).mean()))

BANK = (.3, .05, .25)      # m: how near stone the ripples fade, how high the sand lies up against it, how wide that bank is
LOWEST = .07      # m: stone standing less than this out of the sand lies under it
SAND = ["#f2e8b4", "#e0d59e"]
def sheet(RAW, PACK, P):      # the cave's floor in 6 cm cells: the level's own heights, over them the ripples of the picture (30 cm apart, 6 cm high). On the 1 m ground the sand lay there blank
    from scipy.ndimage import gaussian_filter, label, map_coordinates, maximum_filter
    g = P["ground"]; f = os.path.join(HERE, "sandboxes", "canyons", "ground.b64"); G = np.frombuffer(base64.b64decode(open(f).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0
    s = np.load(os.path.join(PACK, "sand_heights.npz")); hx, hy, z = s["x"], s["y"], s["z"]; c = hx[1] - hx[0]; r = z - gaussian_filter(z, .25 / c); i = np.where((hx >= SHEET[0]) & (hx <= SHEET[1]))[0]; j = np.where((hy >= SHEET[2]) & (hy <= SHEET[3]))[0]; X, Y = np.meshgrid(hx[i], hy[j], indexing="ij")
    e = np.clip(np.minimum.reduce([X - SHEET[0], SHEET[1] - X, Y - SHEET[2], SHEET[3] - Y]) / 1.2, 0, 1); e = e * e * (3 - 2 * e); H = map_coordinates(gaussian_filter(G, .0001), [Y - g["y0"], X - g["x0"]], order=1); H = H + (gaussian_filter(H, .35 / c) - H) * e; Z = H + np.clip(r[np.ix_(i, j)], -.06, .08) * 1.6 * e - .05 * (1 - e)
    v = np.concatenate([read(os.path.join(RAW, q + ".raw"))[0] for q in P["ledges"]["parts"] if q.startswith("cave") and "light" not in q]); v = v[(v[:, 0] > SHEET[0] - 1) & (v[:, 0] < SHEET[1] + 1) & (v[:, 1] > SHEET[2] - 1) & (v[:, 1] < SHEET[3] + 1)]
    h = map_coordinates(H, [(v[:, 0] - hx[i[0]]) / c, (v[:, 1] - hy[j[0]]) / c], order=1, mode="nearest"); shore = v[(v[:, 2] - h > -.02) & (v[:, 2] - h < .07)]; d = cKDTree(shore[:, :2]).query(np.c_[X.ravel(), Y.ravel()], workers=-1)[0].reshape(X.shape); d = gaussian_filter(d, .05 / c); q = lambda m: (lambda k: k * k * (3 - 2 * k))(np.clip(d / m, 0, 1))
    Z = H + (Z - H) * q(BANK[0]) + BANK[1] * (1 - q(BANK[2])) * e      # sand drifts up against stone and lies smooth there. Ripples run straight into a flat stone showed their crests only: a sawtooth along every edge, yellow streaks on the slabs, a pale chip where a stone just came through (judges, 25 Dec)
    # Stone that comes through the sand by less than a hand's breadth lies under it: small tips, and wide stone that lies almost level there (its thin wavy rim lay on the sand like a cut-out sheet: judges, 25 Dec). It ends where the stone really rises
    top = np.full(Z.shape, -99.); dice = np.random.default_rng(3)
    for q in P["ledges"]["parts"]:
        if not q.startswith("cave") or "light" in q: continue
        p, _, _, t = read(os.path.join(RAW, q + ".raw")); Q = p[t]; m = Q.mean(1); Q = Q[(m[:, 0] > SHEET[0]) & (m[:, 0] < SHEET[1]) & (m[:, 1] > SHEET[2]) & (m[:, 1] < SHEET[3]) & (m[:, 2] < H.max() + .4)]; area = np.linalg.norm(np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0]), axis=1) / 2; m = (area / (c * c) * 6).astype(int) + 1; i_ = np.repeat(np.arange(len(Q)), m); a, b = dice.random((2, len(i_))); w = a + b > 1; a[w], b[w] = 1 - a[w], 1 - b[w]; q = Q[i_, 0] + (Q[i_, 1] - Q[i_, 0]) * a[:, None] + (Q[i_, 2] - Q[i_, 0]) * b[:, None]
        a = np.round((q[:, 0] - hx[i[0]]) / c).astype(int); b = np.round((q[:, 1] - hy[j[0]]) / c).astype(int); w = (a >= 0) & (b >= 0) & (a < Z.shape[0]) & (b < Z.shape[1]); a, b, q = a[w], b[w], q[w]; w = q[:, 2] - H[a, b] < .35; np.maximum.at(top, (a[w], b[w]), q[w, 2])
    up = top - Z; low = (up > 0) & (up < LOWEST); L, k = label(up > 0); size = np.bincount(L.ravel()); tall = np.zeros(k + 1); np.maximum.at(tall, L.ravel(), np.where(up > -1, up, 0).ravel()); chips = (L > 0) & np.isin(L, np.where((size * c * c < .15) & (tall < .14))[0]); under = low | chips; Z0 = Z
    lift = np.where(under, np.clip(up, 0, .12) + .025, 0); lift = gaussian_filter(maximum_filter(lift, 5), 1.3); Z = Z + lift; print(k, "stones through the sand,", len(np.unique(L[chips])), "of them chips, covered; flat stone covered: %.1f of %.1f m2 lower than %.0f cm; sand raised by at most %.2f m; still through and that low: %.2f m2" % (low.sum() * c * c, (up > 0).sum() * c * c, LOWEST * 100, (Z - Z0).max(), ((top > Z) & (top - Z < .02)).sum() * c * c))
    dx, dy = np.gradient(Z, c); N = np.dstack([-dx, -dy, np.ones_like(Z)]); N /= np.linalg.norm(N, axis=2, keepdims=True); n, m = Z.shape
    def out(k, name, col):
        x, y, q, w = X[::k, ::k], Y[::k, ::k], Z[::k, ::k], N[::k, ::k]; a, b = q.shape; u, v = [t.ravel() for t in np.meshgrid(np.arange(a - 1), np.arange(b - 1), indexing="ij")]; p = u * b + v; t = np.r_[np.c_[p, p + b, p + 1], np.c_[p + b, p + b + 1, p + 1]]; V = np.c_[x.ravel(), y.ravel(), q.ravel()]; raw(os.path.join(RAW, name), V, w.reshape(-1, 3), np.ones((len(V), 4)), t); return len(t)
    print("sand sheet:", out(1, "cavesand.raw", 0), "triangles, ripples", np.percentile(r[np.ix_(i, j)], [2, 98]).round(3)); out(3, "cavesand_col.raw", 1)
    y, x = np.mgrid[0:g["ny"], 0:g["nx"]]; x = x + g["x0"]; y = y + g["y0"]; on = covered(x, y); G = np.where(on, G - UNDER, G); open(f, "w").write(base64.b64encode(np.round(G * 100).astype("<i2").tobytes()).decode()); g["sheets"] = [P["ledges"]["dir"] + "/cavesand"]; g["sheet_paint"] = SAND      # (the light in there is blue: the picture's olive cream needs a yellower sand)

def open_roof(RAW, keep, parts, name):      # one opening (over()) through every rock piece it meets, and its own walls as the part `name`
    edge = []; paint = []
    for n in parts:
        for k in ("", "_col", "_shade"):
            f = os.path.join(RAW, n + k + ".raw"); o = os.path.join(keep, n + k + ".raw")
            if not os.path.exists(f): continue
            v, N, K, t = read(f); v, N, K, t = fine(v, N, K, t) if k else (v, N, K, t); a, r, h = flat(v); near = (v[:, 2] > LOW) & (v[:, 2] < HIGH) & (r < 3.2)
            if not near.any():
                continue
            if k == "": edge.append(v[near]); paint.append(K[near])
            w, s, moved = cut(v, t)
            if len(s) == len(t) and not moved:
                continue
            if not os.path.exists(o): shutil.copy(f, o)
            raw(f, w, N, K, s)
            if k == "": print(n, len(t) - len(s), "faces out,", moved, "corners to the rim")
    # ---- its walls: from the roof's underside to the reef's top, found all round
    B = np.concatenate(edge); K = np.concatenate(paint); a, r, h = flat(B); nA, nH = 110, 40; A = np.arange(nA) / nA * 2 * np.pi; lo, hi = np.empty(nA), np.empty(nA)
    for i, x in enumerate(A):
        m = (np.abs((a - x + np.pi) % (2 * np.pi) - np.pi) < .22) & (r > WIDE * .85) & (r < WIDE * 1.5); lo[i], hi[i] = np.percentile(h[m], 1), np.percentile(h[m], 99)
    soft = lambda q: sum(np.roll(q, j) for j in (-2, -1, 0, 1, 2)) / 5; lo, hi = soft(lo) - .05, soft(hi) + .02; print("roof from", (FOOT[2] + lo * SUN[2]).round(1).min(), "to", (FOOT[2] + hi * SUN[2]).round(1).max())
    u = np.linspace(0, 1, nH)[:, None]; H = lo + (hi - lo) * u; AA = np.broadcast_to(A, H.shape); R = rim(AA.ravel(), H.ravel()).reshape(H.shape) + .03; g = lambda q: q.reshape(-1, 1)
    v = FOOT + SUN * g(H) + (E1 * LONG * g(np.cos(AA)) + E2 * g(np.sin(AA))) * g(R); i, j = np.meshgrid(np.arange(nH - 1), np.arange(nA), indexing="ij"); p = (i * nA + j).ravel(); q = (i * nA + (j + 1) % nA).ravel(); t = np.r_[np.c_[p, p + nA, q], np.c_[q, p + nA, q + nA]]
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); c = v[t].mean(1); inward = -(c - FOOT - SUN * ((c - FOOT) @ SUN)[:, None])
    if (f * inward).sum() < 0: t = t[:, ::-1]; f = -f
    n = np.zeros_like(v); [np.add.at(n, t[:, k], f) for k in range(3)]; n /= np.linalg.norm(n, axis=1, keepdims=True); near = cKDTree(B).query(v, k=6)[1]; C = K[near].mean(1); C[:, 3] = np.clip(.35 + .6 * g(np.broadcast_to(u, H.shape))[:, 0], 0, 1)
    raw(os.path.join(RAW, name + ".raw"), v, n, C, t); z = np.zeros_like(v); raw(os.path.join(RAW, name + "_col.raw"), v, z, z, t); raw(os.path.join(RAW, name + "_shade.raw"), v - n * .12, n, z, t)

WORN = ((23.0, -26.8, -21.5), (33.5, -14.0, -16.3))      # x, y, z: the low rock she swims close to, cut with old damage (carve_stone.py)
def wear(RAW):      # only what is seen: collision and shadow pieces keep their shape, no cut is deeper than 7 cm
    names = sorted(f[:-4] for f in os.listdir(RAW) if f.startswith("caven_") and f[8:] == ".raw"); old = [read(os.path.join(RAW, n + ".raw")) for n in names]
    for n, a, b in zip(names, old, carve(old, WORN)):
        if len(b[3]) != len(a[3]): raw(os.path.join(RAW, n + ".raw"), *b); print(n, len(a[3]), "->", len(b[3]), "triangles")

def main():
    RAW = sys.argv[1]; bare = os.path.join(RAW, "bare"); [shutil.move(os.path.join(bare, f), os.path.join(RAW, f)) for f in (os.listdir(bare) if os.path.isdir(bare) else [])]; shark(RAW, sys.argv[2]); F = os.path.join(HERE, "sandboxes", "canyons", "profile.json"); P = json.load(open(F)); keep = os.path.join(RAW, "uncut"); os.makedirs(keep, exist_ok=True); parts = [q for q in P["ledges"]["parts"] if not q.startswith("cavelight")]
    for f in os.listdir(keep): shutil.copy(os.path.join(keep, f), os.path.join(RAW, f))      # whole again, then cut
    out = 0; as_laid = os.path.join(RAW, "life_bare.json")      # the corals as first_cave.py laid them: a second run must not root the rooted ones again
    if os.path.exists(as_laid): P["forest"]["life"] = json.load(open(as_laid))
    else: json.dump(P["forest"]["life"], open(as_laid, "w"))
    for name, *hole in HOLES:
        over(*hole); open_roof(RAW, keep, parts, name); life = P["forest"]["life"]; a, r, h = flat(np.array([q[1] for q in life])); on = (np.array([q[1][2] for q in life]) > LOW) & (r < rim(a, h) + .25); out += on.sum(); P["forest"]["life"] = [q for q, o in zip(life, on) if not o]
    over(*HOLES[0][1:]); P["ledges"]["parts"] = parts + [q[0] for q in HOLES]; print(out, "corals over the holes out")
    P["less"] = {"colonies": ["nurse_shark"]}; P.pop("more", None); P["heap"] = json.load(open(os.path.join(HERE, "sandboxes", "canyons", "heap.json")))      # the three sharks are alive (core/m35_lives/heap.gd); BEDS here = where they lie in the picture, "beds" there = the same bodies nose first
    P["bodies"] = {"glassy_sweeper": "res://assets/creatures/glassy_sweeper/body.res"}      # the picture's own fish for the clouds under the roof (sweeper_bake.gd)
    P["ledges"]["chimney"] = {"foot": FOOT.tolist(), "up": SUN.round(4).tolist()}      # (tests/test_chimney.gd)
    P["ledges"]["hue"] = .8; P["ledges"]["other"] = [{"begins": b, "stone": k, "tile": 3.0, "hue": h, "tone": t, **({"holes": .024, "bump": .8, "one": 16, "top_soft": 1.5} if b == "cave" else {})} for b, k, h, t in (("cave", "pitted", .9, .8), ("wall", "pores", .8, .62), ("room", "pores", .8, .62), ("pic", "pores", .8, .62))]      # (tools/blockout/ledge_pores.py; "eaten": stone_eaten.py)
    ground, kept = os.path.join(HERE, "sandboxes", "canyons", "ground.b64"), os.path.join(RAW, "ground_bare.b64")      # the ground as canyons_level.py left it: dug again from an already dug one, the bed's slopes sank 8 cm more with every run and a shark hung 28 cm over the sand (N12)
    if os.path.exists(kept): shutil.copy(kept, ground); P["ground"].pop("sheets", None)
    elif P["ground"].get("sheets"): sys.exit("the ground is dug already and its first state is not in the raw folder: run canyons_level.py, or put its ground.b64 there as ground_bare.b64")
    else: shutil.copy(ground, kept)
    skin = [read(os.path.join(RAW, q + ".raw")) for q in P["ledges"]["parts"] if q.startswith("cave")]; v, n, K = [np.concatenate([q[i] for q in skin]) for i in range(3)]; tree = cKDTree(v); lo, hi = v.min(0), v.max(0)
    P["forest"]["life"] = picture_corals.great(picture_corals.rooted(P["forest"]["life"], v, n, lambda q: .45 + .55 * K[tree.query(q, k=5)[1]][..., 3].mean(1), lambda p: (p > lo).all() and (p < hi).all()))
    hollow(P); sheet(RAW, sys.argv[2], P); turf(RAW, P["ledges"]["parts"]); wear(RAW)      # (last: a second run starts from the uncarved pieces in raw folder/bare)
    json.dump(P, open(F, "w"), separators=(",", ":"))

if __name__ == "__main__": main()

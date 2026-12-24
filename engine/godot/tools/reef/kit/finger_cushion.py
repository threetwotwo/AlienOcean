#!/usr/bin/env python3
"""finger_cushion.py 0.1.0 (reef thread, 25 Dec 2026; judges on the calm garden: "one branch shape does most of the work"): a low broad cushion of upright fingers.
From afar one closed mound with a finely toothed edge, where a bush is open and forked; near, round pale tips over dark gaps, as on the anemone the judges called film level.
How it grows: a low mound of old skeleton that turns under at its foot; young fingers stand all over it at even gaps, each growing straight up at first and more and more outward toward the rim, up to one common crown that
is higher on the light side and has two or three lobes. Some fork near the top, a few were broken and healed short, the rim's are the youngest and shortest.
usage: finger_cushion.py <out dir> <version> [a_violet ...]   (shapes a b c; paints violet rose gold teal) -> kf_kit_fingers_<paint>_<shape>_<version>.glb and four coarser levels, solid blocks in the first"""
import os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coral_kit as K, kit_export as X, solid as SO

SHAPES = {"a": dict(R=.34, H=.29, r=.0185, seed=11, oval=.92, lobes=.10), "b": dict(R=.46, H=.30, r=.0200, seed=24, oval=.74, lobes=.16), "c": dict(R=.58, H=.34, r=.0220, seed=37, oval=.86, lobes=.13)}      # half width, height, a finger's radius (m)
PAINT = {"violet": ("#4a2a70", "#a27dcc", "#eedcf4"), "rose": ("#7a2f45", "#df8496", "#fbdcd4"), "gold": ("#7a4a1e", "#dba04a", "#fcecc0"), "teal": ("#1d5a66", "#58b3a5", "#dcf6e2")}      # gap, finger, tip
TRIS = (22000, 8000, 2800, 900, 260)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def grow(name):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); R, H, r0 = o["R"], o["H"], o["r"]; ph = g.uniform(0, 6.28, 3); light = g.uniform(0, 6.28)
    rim = lambda a: 1 + o["lobes"] * np.sin(2 * a + ph[0]) + .6 * o["lobes"] * np.sin(3 * a + ph[1]); gap = 2.55 * r0; pts = []      # even gaps, never a grid: darts thrown until none fits
    for p in g.uniform(-1.15, 1.15, (60000, 2)) * R * .80:
        a = np.arctan2(p[1], p[0]); d = np.hypot(p[0], p[1] / o["oval"]) / (R * .80 * rim(a))
        if d < 1 and (not pts or min(np.hypot(p[0] - q[0], p[1] - q[1]) for q in pts) > gap * (1 - .16 * d)): pts.append((p[0], p[1], d, a))
    seg, tips = [], []; mound = lambda d: H * (.46 - .28 * d ** 2.4)
    for x, z, d, a in pts:
        out = np.array([np.cos(a), 0, np.sin(a)]); crown = H * (1 - .60 * d ** 2.2) * (1 + .10 * np.cos(a - light) * d) * g.uniform(.90, 1.07); b = np.array([x, mound(d) - .03, z]); r = r0 * g.uniform(.86, 1.14) * (1.05 - .20 * d); broken = g.random() < .05
        if broken: crown = mound(d) + (crown - mound(d)) * .45
        up = K.unit(np.array([0, 1.0, 0]) + out * (1.35 * d ** 1.9) + .13 * g.normal(size=3)); L = max((crown - b[1]) / max(up[1], .45), .07); L = min(L, H * .9) * (1 - .30 * d ** 2); m = b + K.unit(up + [0, .35, 0]) * L * .5; e = m + K.unit(up + out * .20 * d) * L * .5
        seg += [(b, m, r * 1.06, r), (m, e, r, r * .94)]; tips.append((e, r * 1.0))
        if g.random() < .22 and not broken: s = g.uniform(0, 6.28); f = m + (e - m) * .35; k = f + K.unit(up * 1.0 + .75 * np.array([np.cos(s), 0, np.sin(s)])) * L * .42; seg.append((f, k, r * .92, r * .86)); tips.append((k, r * .95))      # a fork: two blunt ends
    P = np.array([s[1] for s in seg]); S = K.Skin([P[:, 0].min() - .05, -.16, P[:, 2].min() - .05], [P[:, 0].max() + .05, P[:, 1].max() + .05, P[:, 2].max() + .05], .0058)
    xx, yy, zz = S.axes([0, 0, 0], S.D.shape); a = np.arctan2(zz, xx); q = np.hypot(xx, zz / o["oval"]) / (R * .80 * rim(a)); S.join(np.s_[:, :, :], (np.sqrt(q ** 2 + ((yy - H * .10) / (H * .38)) ** 2) - 1) * H * .30, .01)      # the mound: widest a hand over the stone, so its underside turns in
    S.join(np.s_[:, :, :], np.maximum(q - .52 - .10 * np.clip(yy / H, -1, 1), (yy - H * .10) / (R * .8)) * R * .7, .05)      # the foot: old skeleton, narrower than the crown
    for a_, b_, ra, rb in seg: S.cone(a_, b_, ra, rb, .007)
    for p, r in tips: S.cone(p, p, r, r, .010)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 6); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    T = np.array([t[0] for t in tips]); d, i = cKDTree(T).query(V); high = np.array([np.clip((t[1] - mound(min(np.hypot(t[0], t[2] / o["oval"]) / R, 1))) , .05, 1) for t in T])[i]
    end = 1 - np.clip(d / (.75 * high + .02), 0, 1); open_ = 1 - np.clip(2 * (K.deep(S, V, .035) - .42), 0, 1); v = np.clip(.62 * step(.0, .62, end) * (.45 + .55 * open_) + .38 * step(.70, .93, end) * step(-.3, .5, N[:, 1] + .2), 0, 1)
    for _ in range(3): v = .5 * v + .5 * (W @ v)
    return V, F, N, v * step(-.10, .06, V[:, 1]), end, len(pts)


def paint(V, v, tones):
    lo, mid, hi = map(K.srgb, tones); t = v[:, None]; C = np.where(t < .55, lo + (mid - lo) * (t / .55), mid + (hi - mid) * ((t - .55) / .45)); return np.clip(C * (1 + .07 * K.mottle(V))[:, None], 0, 1)


def write(out, name, V, F, N, C, new, tris, polyps, bare):
    """One colony as five files. polyps = how strong its small bodies stand out (1 = as on a bush), bare = by how much they fade on a growing end; solid blocks go into the first file."""
    T = cKDTree(V); C = np.c_[C, np.full(len(V), .5)]; row = []
    for lv, t in enumerate(tris):
        a, f = fast_simplification.simplify(V.astype("f4"), F, target_count=t, agg=5)[:2]; i = T.query(a, k=3 if lv < 3 else 16)[1]; m = N[i].mean(1); m /= np.linalg.norm(m, axis=1)[:, None]; nm = name + ("_l%d" % lv if lv else ""); path = os.path.join(out, nm + ".glb")
        uv, near = X.cups("polyps", new[i[:, 0]]); uv[:, 1] = 1 + (uv[:, 1] - 1) * (polyps - bare * step(.80, .97, new[i[:, 0]])); X.glb(path, nm, a, f, m, C[i].mean(1), None, *((uv, near) if lv < 3 else (None, None))); row.append(len(f))
        if lv == 0: j, B = SO.load(path); bl = SO.blocks(SO.verts(j, B)); open(path, "wb").write(SO.add(j, B, nm, bl))
    return "wide %.2f x %.2f, high %.2f, triangles %s, solid blocks %d" % (*np.ptp(V[:, [0, 2]], 0), V[:, 1].max(), row, len(bl))


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True); done = {}
    for q in sys.argv[3:] or ["%s_%s" % (s, p) for s in SHAPES for p in PAINT]:
        s, way = q.split("_")
        if s not in done: done[s] = grow(s)
        V, F, N, v, new, n = done[s]; print(q, n, "fingers,", write(out, "kf_kit_fingers_%s_%s_%s" % (way, s, ver), V, F, N, paint(V, v, PAINT[way]), new, TRIS, .55, .40), flush=True)

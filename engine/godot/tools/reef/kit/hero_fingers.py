#!/usr/bin/env python3
"""hero_fingers.py 0.1.0 (hero corals thread, 25 Dec 2026): finger corals that are no round balls. finger_cushion.py (reef thread) grows three shapes by one rule, an oval mound highest in its middle; sixty of
them side by side "look copied" (both blind judges, round 60). Same coral, same fingers, same paint and far levels here, but a ground plan of its own for each: bodies of different height grown into one another.
  d  a flat mat, 1.6 m long, with bays in its edge       e  lopsided: high at one end, runs out low at the other       f  a third of it broken off: stubs and old bare stone, and young fingers coming back
The foot spreads as it goes down and its toes lie on the rock, so no black gap is left under the crown.
usage: hero_fingers.py <out dir> <version> [d_gold ...]      -> kf_kit_fingers_<paint>_<shape>_<version>.glb and four coarser levels
"""
import os, sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates
import coral_kit as K, finger_cushion as FC, coral_wear as CW

# bodies: (x, z, half width x, half width z, turn in degrees, height); r = a finger's radius; gone = (x, z, radius) of what broke off
SHAPES = {"d": dict(seed=52, r=.0205, bodies=[(-.38, .04, .40, .30, 20, .21), (.10, -.12, .42, .30, -25, .25), (.52, .12, .32, .24, 40, .17), (.02, .30, .26, .20, 10, .15)]),
          "e": dict(seed=64, r=.0215, bodies=[(-.30, 0, .36, .38, 0, .44), (.14, .10, .38, .30, -20, .27), (.52, -.04, .28, .22, 15, .15), (.10, -.28, .24, .18, 30, .18)]),
          "f": dict(seed=77, r=.0225, bodies=[(-.08, 0, .52, .46, 15, .37), (-.44, -.22, .24, .22, 0, .22), (.10, .38, .30, .20, 0, .20)], gone=(.36, -.22, .34))}
TRIS = (30000, 10500, 3600, 1150, 330)
step = FC.step


def plan(o):      # -> f(x, z) = how far out a place lies (0 a body's middle, 1 the edge of the whole), the crown's height there, and the way outward
    B = [(x, z, a, b, np.radians(t), h) for x, z, a, b, t, h in o["bodies"]]; ph = np.random.default_rng(o["seed"] + 1).uniform(0, 6.28, (len(B), 2))
    def f(x, z):
        D, H, G = [], [], []
        for (cx, cz, a, b, t, h), p in zip(B, ph):
            u = (x - cx) * np.cos(t) + (z - cz) * np.sin(t); v = -(x - cx) * np.sin(t) + (z - cz) * np.cos(t); an = np.arctan2(v / b, u / a); D.append(np.hypot(u / a, v / b) / (1 + .09 * np.sin(2 * an + p[0]) + .08 * np.sin(3 * an + p[1]))); H.append(h); G.append((x - cx, z - cz))
        D = np.array(D); w = np.exp(-(D - D.min(0)) / .16); w /= w.sum(0); d = -.10 * np.log(np.exp(-np.minimum(D, 9) / .10).sum(0)); h = sum(wi * hi for wi, hi in zip(w, H)); gx, gz = (sum(wi * g[k] for wi, g in zip(w, G)) for k in (0, 1)); n = np.hypot(gx, gz) + 1e-6; return np.clip(d, 0, None), h, gx / n, gz / n
    return f


def grow(name):
    o = SHAPES[name]; g = np.random.default_rng(o["seed"]); r0 = o["r"]; f = plan(o); gone = o.get("gone"); gap = 2.5 * r0; ragged = lambda x, z: 1 + .16 * np.sin(5 * np.arctan2(z, x) + 1) + .10 * np.sin(11 * np.arctan2(z, x))
    lost = (lambda x, z: np.hypot(x - gone[0], z - gone[1]) / (gone[2] * ragged(x - gone[0], z - gone[1]))) if gone else (lambda x, z: np.full(np.shape(x), 9.0))
    lo = min(b[0] - max(b[2:4]) for b in o["bodies"]), min(b[1] - max(b[2:4]) for b in o["bodies"]); hi = max(b[0] + max(b[2:4]) for b in o["bodies"]), max(b[1] + max(b[2:4]) for b in o["bodies"]); Q = g.uniform(lo, hi, (40000, 2)); d, h, ox, oz = f(Q[:, 0], Q[:, 1]); L_ = lost(Q[:, 0], Q[:, 1]); keep = []; P = np.zeros((0, 2))
    for i in np.flatnonzero(d < .80):
        if not len(P) or ((P - Q[i]) ** 2).sum(1).min() > (gap * (1 - .16 * d[i])) ** 2: P = np.r_[P, Q[i:i + 1]]; keep.append(i)
    seg, tips, high, young = [], [], [], []; mound = lambda d, h: h * (.46 - .28 * np.minimum(d, 1.2) ** 2.4)
    for i in keep:
        x, z = Q[i]; e_ = d[i] / .80; out = np.array([ox[i], 0, oz[i]]); base = mound(d[i], h[i]); crown = h[i] * (1 - .62 * e_ ** 2.4) * g.uniform(.86, 1.10); r = r0 * g.uniform(.84, 1.14) * (1.05 - .18 * e_); broken = g.random() < .06; kid = False
        if L_[i] < 1:
            if g.random() < .45: continue
            kid = g.random() < .35; base *= .45; crown = base + (.055 if kid else .030) * g.uniform(.7, 1.3); r *= .72 if kid else 1.0      # what broke: stubs of old skeleton, here and there a young finger
        elif broken: crown = base + (crown - base) * .45
        if L_[i] >= 1 and L_[i] < 1.35: out = out * .4 + K.unit(np.array([gone[0] - x, 0, gone[1] - z])) * .35      # beside the gap they lean into the light it let in
        b = np.array([x, base - .03, z]); up = K.unit(np.array([0, 1.0, 0]) + out * (1.25 * e_ ** 1.9) + .15 * g.normal(size=3)); L = max((crown - b[1]) / max(up[1], .45), .045 if L_[i] < 1 else .07); L = min(L, .26) * (1 - .28 * e_ ** 2); m = b + K.unit(up + [0, .35, 0]) * L * .5; e = m + K.unit(up + out * .20 * e_) * L * .5
        seg += [(b, m, r * 1.06, r), (m, e, r, r * .94)]; tips.append((e, r)); high.append(L); young.append(1.0 if L_[i] >= 1 or kid else 0.0)
        if g.random() < .24 and not broken and L_[i] >= 1: s = g.uniform(0, 6.28); q = m + (e - m) * .35; k = q + K.unit(up + .75 * np.array([np.cos(s), 0, np.sin(s)])) * L * .42; seg.append((q, k, r * .92, r * .86)); tips.append((k, r * .95)); high.append(L); young.append(1.0)
    E = np.array([s[1] for s in seg]); S = K.Skin([E[:, 0].min() - .10, -.17, E[:, 2].min() - .10], [E[:, 0].max() + .10, E[:, 1].max() + .05, E[:, 2].max() + .10], .0062); X, Y, Z = S.axes([0, 0, 0], S.D.shape)
    dd, hh, _, _ = f(X[:, 0, :], Z[:, 0, :]); ll = lost(X[:, 0, :], Z[:, 0, :]); hh = hh * (.45 + .55 * step(.85, 1.15, ll)); q = (dd / .80)[:, None, :]; hh = hh[:, None, :]; al = np.s_[:, :, :]
    S.join(al, ((np.sqrt(q ** 2 + ((Y - hh * .10) / (hh * .38)) ** 2) - 1) * hh * .30).astype(np.float32), .012)
    toe = 1 + .10 * np.sin(9 * np.arctan2(Z[:, 0, :], X[:, 0, :]) + 2) + .06 * np.sin(17 * np.arctan2(Z[:, 0, :], X[:, 0, :])); down = np.clip((.04 - Y) / .16, 0, 1); S.join(al, np.maximum((q / toe[:, None, :] - (.70 + .34 * down ** 1.5)) * .30, Y - .06).astype(np.float32), .05)      # the foot: narrow under the crown, spreading over the stone in toes
    for a, b, ra, rb in seg: S.cone(a, b, ra, rb, .007)
    for p, r in tips: S.cone(p, p, r, r, .010)
    S.D = np.maximum(S.D, -(Y + .15)).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 6); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    de, i = cKDTree(np.array([t[0] for t in tips])).query(V); hi_, live = np.array(high)[i], np.array(young)[i]
    end = 1 - np.clip(de / (.75 * hi_ + .02), 0, 1); open_ = 1 - np.clip(2 * (K.deep(S, V, .035) - .42), 0, 1); v = np.clip(.62 * step(.0, .62, end) * (.45 + .55 * open_) + .38 * step(.70, .93, end) * step(-.3, .5, N[:, 1] + .2), 0, 1); dead = 1 - live; dead = np.maximum(dead, (1 - step(.80, .98, lost(V[:, 0], V[:, 2]))) * (1 - live * step(.35, .6, end)))
    for _ in range(3): v = .5 * v + .5 * (W @ v); dead = .5 * dead + .5 * (W @ dead)
    grow.open = open_; return V, F, N, v * step(-.10, .06, V[:, 1]) * (1 - dead), end * (1 - dead), len(keep), dead


if __name__ == "__main__":
    out, ver = sys.argv[1:3]; os.makedirs(out, exist_ok=True); done = {}
    for q in sys.argv[3:] or [s + "_gold" for s in SHAPES]:
        s, way = q.split("_")
        if s not in done: done[s] = (*grow(s), grow.open)
        V, F, N, v, new, n, dead, open_ = done[s]; C = FC.paint(V, v, FC.PAINT[way]); g = np.random.default_rng(3); x = K.srgb("#9a8a78") * (.45 + .55 * open_[:, None]) * (1 + .22 * CW.noise(V, .07, g, 2))[:, None]; tone = K.srgb(FC.PAINT[way][1]); x = .70 * x + .30 * x.mean() * tone / tone.mean(); C = np.clip(C * (1 - dead[:, None]) + x * dead[:, None], 0, 1); nm = "kf_kit_fingers_%s_%s_%s" % (way, s, ver)
        old = np.clip((-.02 - V[:, 1]) / .07, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.40 + .30 * open_[:, None]) * old; np.savez_compressed(os.path.join(out, nm + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); print(q, n, "fingers,", FC.write(out, nm, V, F, N, C, new, TRIS, .55, .40), flush=True)

#!/usr/bin/env python3
"""hero_species.py 0.1.0 (hero corals thread, 26 Dec 2026): large corals of kinds the garden did not have. Gary, 26 Dec: "Feel free to create more species, using the same rule of arrangement and pleasant aesthetics".
Chosen by outline: none comes near a thicket, a dome, a plate or a fan. Each is grown by the rule of the real one:
  elkhorn  Acropora palmata: few arms, each widening to a broad palm with a notched edge, all turned to the light
  whip     Junceella, Ellisella: a loose bunch of thin rods that bend one way
  harp     Ctenocella: a stem that bends level, and rods of even spacing that rise from it, longest in the middle      blade   Millepora platyphylla: standing walls that meet and grow into one another, their upper edge lobed and pale
usage: hero_species.py <out dir> <version> [elkhorna_honey ...] [--grey]
"""
import os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
from scipy.interpolate import CubicSpline
import coral_kit as K, hero_staghorn as H, coral_wear as CW, kit_export as X, hero_export as HE, hero_far as HF, hero_upright as HU
from calm_tips import calm

UP = np.array([0, 1.0, 0]); side = HU.side; unit = K.unit
SEED = {"harp": 2, "blade": 6}


class Form:      # everything a kind is made of: cones (a, b, ra, rb), and the growing ends the paint asks for
    def __init__(self, seed): self.g = np.random.default_rng(seed); self.C = []; self.ends = []; self.lines = []; self.sheets = []; self.points = []
    def cone(self, a, b, ra, rb, k=.012): self.C.append((np.array(a, float), np.array(b, float), ra, rb, k))
    def line(self, P, r, k=.012):
        P = np.array(P, float); r = np.broadcast_to(r, len(P)); self.lines.append((P, np.array(r)))
        for i in range(len(P) - 1): self.cone(P[i], P[i + 1], r[i], r[i + 1], k)


def vane(f, P, face, w0, w1, t0, t1, lobes, dish=.16, gap=.0055, root=.06, floor=.46, split=None):      # one flat arm as one sheet: rays run out from its narrow root, and each goes on as far as its lobe grew. Fingers set on a plate looked like a hand
    n = max(int(np.linalg.norm(np.diff(P, axis=0), axis=1).sum() / gap), 8); X_ = np.linspace(0, 1, n); P = CubicSpline(np.linspace(0, 1, len(P)), P)(X_); D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1)[:, None]; B = np.cross(D, face); face = unit(face - D.mean(0) * (face @ D.mean(0))); B /= np.linalg.norm(B, axis=1)[:, None]
    W_ = w0 + (w1 - w0) * np.clip((X_ - root) / (.90 - root), 0, 1) ** 1.1; T_ = t0 + (t1 - t0) * X_ ** .7; m = int(2 * w1 / gap) | 1; U = np.linspace(-1, 1, m); ph = f.g.uniform(0, 6.28, 3); rim = []; Q_, R_ = [], []
    for u in U:
        end = max(h * max(1 - (abs(u - c) / w) ** 3.2, 0) ** .5 for c, w, h in lobes); end = np.clip(max(end, floor - .10 * u * u) * (1 + .018 * np.sin(19 * u + ph[0])), 0, 1); end = end if split is None else end - .30 * np.exp(-((u - split) / .10) ** 2); k = max(int(end * (n - 1)), 3)      # one deep split a palm: it parts into two unequal halves, a hand does not
        x = X_[:k + 1]; Q = P[:k + 1] + B[:k + 1] * (u * (W_[:k + 1] - T_[:k + 1]))[:, None] + face * (dish * u * u * W_[:k + 1] + (.012 * np.sin(3.5 * u + 4 * x + ph[1]) + .002 * np.sin(11 * u + ph[2])) * x)[:, None]; Q_.append(Q); R_.append(T_[:k + 1] * (1 - .20 * u * u)); f.ends.append(Q[-1]); rim.append(Q)
    f.points.append((np.concatenate(Q_), np.concatenate(R_), .018)); f.sheets.append((rim, T_, face))


# an old one and a young one; arms: (the way it goes, from the side the colony leans to, in degrees; where on the trunk it leaves; how far from upright; length; half width of its palm)
AGE = {"a": dict(seed=3, trunk=(.40, .150), arms=[(6, .40, 68, 1.08, .250, .30), (-66, .72, 50, .76, .205, -.65), (76, .56, 60, .84, .225, .70), (150, .50, 72, .64, .190, -.35), (-142, .90, 38, .60, .180, .60), (30, 1.0, 22, .64, .205, -.55)]),
       "c": dict(seed=34, trunk=(.21, .100), arms=[(-12, .50, 64, .58, .155, .45), (112, .70, 56, .46, .135, -.6), (-128, .75, 46, .42, .130, .5), (45, 1.0, 20, .36, .120, -.6)])}


def elkhorn(f, who="a"):      # few arms: each leaves the trunk round, bends up to the light and widens to a palm whose far edge splits into short blunt lobes. Many narrow ones from one point read as a tuft of plumes (garden's lead, 26 Dec)
    o_ = AGE[who]; g = f.g; h, r0 = o_["trunk"]; way = .5; Y = np.linspace(0, 1, 9); trunk = np.array([side(way) * .10 * h * y * y * 2 + UP * (h * 1.06 * y - .06) for y in Y]); f.line(trunk, np.interp(Y, [0, .25, 1], [1.35 * r0, r0, .72 * r0]), .05)
    for a, at, e, L, w1, roll in o_["arms"]:
        a = way + np.radians(a); e = np.radians(e); o = side(a); p = np.array([np.interp(at, Y, trunk[:, c]) for c in range(3)]); X_ = np.linspace(0, 1, 16); tw = side(a + 1.57); s_ = g.uniform(-.10, .10); d0 = o * np.sin(e) + UP * np.cos(e)
        P = np.array([p + d0 * L * x + UP * L * (.26 * x ** 2.2) + tw * L * s_ * np.sin(2.6 * x) - o * L * .05 * x ** 3 for x in X_]); mid = unit(P[-1] - P[5]); face = unit(UP * np.sin(e) - o * np.cos(e) * .9 + tw * roll); q = int(g.integers(3, 6)) if w1 > .16 else 3
        c = np.linspace(-.78, .78, q) + g.uniform(-.07, .07, q); hh = g.uniform(.88, .97, q); hh[int(q / 2 + g.uniform(-.8, .8))] = 1.0; w = 1.06 / q * g.uniform(.80, 1.30, q); r1 = r0 * (.36 + .09 * L); vane(f, P, face, r1, w1, r1 * .92, .0215, list(zip(c, w, hh)), dish=.10, root=.22, floor=.89, split=(c[:-1] + c[1:])[int(g.integers(q - 1))] / 2)


# a loose bunch: rods, the height of the tallest, how far the bunch leans, the half width of its foot
WHIP = {"a": dict(seed=11, n=8, h=1.85, lean=.30, foot=.13), "b": dict(seed=27, n=6, h=1.45, lean=.42, foot=.11), "c": dict(seed=41, n=5, h=1.0, lean=.24, foot=.08)}


def whip(f, who="a"):      # Junceella, Ellisella: rods that never branch above their foot, all bent one way by the same current, no two of one height
    o_ = WHIP[who]; g = f.g; n, H_ = o_["n"], o_["h"]; way = .4; hs = np.r_[1.0, .60 + .33 * g.permutation(np.linspace(0, 1, n - 1))] * H_; R = o_["foot"]; Z = np.linspace(0, 1, 26)
    for i in range(n):
        a = i * 2.4 + g.uniform(-.3, .3); d = R * .80 * np.sqrt((i + .3) / n); b = side(a) * d; h = hs[i]; w = side(way + g.uniform(-.30, .30)); q = side(way + 1.57); ph = g.uniform(0, 6.28); le = o_["lean"] * g.uniform(.75, 1.30); r = .0165 * (.80 + .20 * h / H_) * g.uniform(.92, 1.08)
        P = np.array([b + UP * (h * (z - .10 * le * z ** 3) - .05 * (z == 0)) + side(a) * h * .10 * np.sin(1.5 * z) + w * h * le * z ** 2.1 + q * h * .020 * np.sin(4.6 * z + ph) * z + w * h * .014 * np.sin(7 * z + ph) * z for z in Z]); f.line(P, np.interp(Z, [0, .05, .14, .8, 1], [1.7 * r, 1.25 * r, r, .92 * r, .72 * r]), .010); f.ends.append(P[-1])


def harp(f):
    g = f.g; f.line([[0, -.07, 0], [.01, .10, 0], [0, .24, 0]], [.075, .050, .040]); top = np.array([0, .22, 0])
    for a, L, hi, gap in ((.35, .62, .92, .062), (.35 + np.pi - .5, .56, .80, .062), (1.9, .40, .66, .064)):      # each arm bends level and carries its row
        o = side(a); X_ = np.linspace(0, 1, 14); P = np.array([top + o * L * x + UP * (.13 * np.sin(1.9 * x) + .10 * x * x) + side(a + 1.57) * .05 * np.sin(2.4 * x) for x in X_]); f.line(P, np.linspace(.036, .017, 14)); m = int(L / gap)
        for j in range(m + 1):
            x = (j + .35) / (m + .35); q = np.array([np.interp(x, X_, P[:, c]) for c in range(3)]); h = hi * (.52 + .48 * np.sin(np.pi * (.22 + .66 * x))) * g.uniform(.93, 1.06); lean = o * (.16 + .20 * x) + side(a + 1.57) * g.uniform(-.05, .05); Z = np.linspace(0, 1, 10); ph = g.uniform(0, 6.28)
            R = np.array([q + UP * h * z + lean * h * (z - .55 * z * z) + side(a + 1.57) * .012 * np.sin(5 * z + ph) for z in Z]); f.line(R, np.interp(Z, [0, .1, .9, 1], [.018, .0150, .0142, .0135])); f.ends.append(R[-1])


def blade(f):
    g = f.g; f.cone([0, -.08, 0], [0, .05, 0], .30, .22, .06); walls = [(.0, .0, .2, .62, .80), (.10, .20, 1.25, .46, .66), (-.16, -.16, 1.05, .50, .72), (.26, -.10, 2.3, .40, .54), (-.24, .20, 2.7, .42, .50), (.02, -.34, .15, .38, .44), (.36, .22, .5, .30, .36), (-.42, -.04, .3, .30, .34)]      # middle, the way it runs, half length x 2, height
    for cx, cz, a, L, h in walls:
        o = side(a); q = side(a + 1.57); n = int(L / .013); bend = g.uniform(-.16, .16); ph = g.uniform(0, 6.28, 4); lean = q * g.uniform(-.12, .12); rim = []
        for i in range(n + 1):
            u = 2 * i / n - 1; top = h * (1 - .55 * abs(u) ** 2.4) * (1 + .10 * np.sin(8 * u + ph[0]) + .07 * np.sin(17 * u + ph[1]) + .03 * np.sin(33 * u + ph[3])); c = np.array([cx, -.05, cz]) + o * u * L * .5; P = [c + (o * u * .10 * z + lean * z) * h + q * (bend * u * u * L + .022 * np.sin(5 * u + ph[2] + 2.2 * z)) + UP * (top + .05) * z for z in (0, .35, .7, .93, 1.0)]; rim.append(P)
            for p, r, ra, rb in zip(P, P[1:], (.040, .028, .021, .017), (.028, .021, .017, .014)): f.cone(p, r, ra, rb, .008)
        f.sheets.append(rim); f.ends += [P[-1] for P in rim[::3]]


AGES = dict(elkhorn=AGE, whip=WHIP); GROW = dict(elkhorn=elkhorn, whip=whip, harp=harp, blade=blade); STEP = dict(elkhorn=.0075, whip=.0055, harp=.0058, blade=.0068)


def build(kind):
    kind, who = (kind[:-1], kind[-1]) if kind[-1] in "abc" and kind[:-1] in GROW else (kind, "a"); f = Form(AGES[kind][who]["seed"] if kind in AGES else SEED[kind]); GROW[kind](f, *((who,) if kind in AGES else ())); P = np.concatenate([[p for c in f.C for p in c[:2]]] + [q for q, _, _ in f.points]); S = K.Skin(P.min(0) - .08, P.max(0) + .06, STEP[kind])
    for a, b, ra, rb, k in f.C: S.cone(a, b, ra, rb, k)
    for Q, t, k in f.points:      # a sheet: every point of space asks how far its nearest place on the sheet is
        i0, i1, sl = S.box(Q.min(0), Q.max(0), .075); X_ = S.axes(i0, i1); q = np.c_[X_[0].ravel(), X_[1].ravel(), X_[2].ravel()]; d, i = cKDTree(Q).query(q, distance_upper_bound=.085, workers=-1); ok = np.isfinite(d); h = np.full(len(q), .09, np.float32); h[ok] = d[ok] - t[i[ok]]; S.join(sl, h.reshape(X_[0].shape), k)
    ax, ay, az = S.axes([0, 0, 0], S.D.shape); R = FOOT[kind + who]; w = np.arctan2(az, ax); d = np.hypot(ax, az) / (R * (1 + .12 * np.sin(2 * w + 1) + .10 * np.sin(5 * w + 2) + .06 * np.sin(9 * w)))      # the crust it stands on, as hero_upright.py's
    S.join(np.s_[:, :, :], ((ay - .042 * np.exp(-(d / .42) ** 2) - .004 + .095 * d ** 2.5) * .8).astype(np.float32) + np.maximum(d - 1.12, 0).astype(np.float32) * R, .035); S.D = np.maximum(S.D, -(ay + .10)).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    return V, F, N, S, W, f


def paint(V, F, N, S, W, f, way):      # the growing rim is pale, the old middle deep; what sees little open water keeps the heart's colour
    E = np.array(f.ends); de = cKDTree(E).query(V)[0]; sky = H.open_water(S, V, N); new = np.exp(-(de / .038) ** 1.4) * np.clip(V[:, 1] / .05 - 1, 0, 1)
    for _ in range(5): sky = .5 * sky + .5 * (W @ sky); new = .5 * new + .5 * (W @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); far_ = np.clip((de - .08) / .55, 0, 1); a = np.clip((sky - .16) / .52, 0, 1) ** 1.1 * np.clip(.34 + V[:, 1] / .5, 0, 1) * (1 - .42 * far_); C = heart * (1 - a[:, None]) * (.80 + .20 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.5 + sky, 0, 1))[:, None]; C = (C * (1 - t) + tip * t) * (1 + .08 * K.mottle(V))[:, None]
    old = np.clip((.035 - V[:, 1]) / .06, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.42 + .30 * sky[:, None]) * old; return calm(np.clip(C, 0, 1)), new, sky


def slim(sheet, cols, rows):      # one flat arm as a slab of a few corners, its rim where the rays really end
    rim, T_, face = sheet; j = np.linspace(0, len(rim) - 1, cols).round().astype(int); A = []
    for q in j: a = max(0, q - 2); b = min(len(rim), q + 3); q = max(range(a, b), key=lambda k: len(rim[k])); Q = rim[q]; A.append(np.array([Q[int(x * (len(Q) - 1))] for x in np.linspace(0, 1, rows)]))
    A = np.array(A); th = np.linspace(T_[0] * .8, T_[-1] * .75, rows)[None, :, None]; n = cols * rows; X_ = np.r_[(A + face * th).reshape(-1, 3), (A - face * th).reshape(-1, 3)]; id_ = np.arange(n).reshape(cols, rows); a, b, c, d = id_[:-1, :-1].ravel(), id_[1:, :-1].ravel(), id_[1:, 1:].ravel(), id_[:-1, 1:].ravel(); top = np.r_[np.c_[a, b, c], np.c_[a, c, d]]
    edge = np.r_[id_[0, :], id_[1:, -1], id_[-1, -2::-1]]; e0, e1 = edge[:-1], edge[1:]; f = np.r_[top, top[:, ::-1] + n, np.c_[e0, e1, e1 + n], np.c_[e0, e1 + n, e0 + n]]; mid = A.reshape(-1, 3).mean(0); out = A.reshape(-1, 3) - mid; out /= np.linalg.norm(out, axis=1)[:, None] + 1e-9; N = np.r_[face + .5 * out, -face + .5 * out]
    if (np.cross(X_[top[0, 1]] - X_[top[0, 0]], X_[top[0, 2]] - X_[top[0, 0]]) @ face) < 0: f = f[:, ::-1]
    return X_, f, N / np.linalg.norm(N, axis=1)[:, None]


def far(V, F, f, at, lv, R):      # the two farthest levels from what the coral is made of: rods as tubes, sheets as slabs
    sides, tol = ((4, .03), (3, .055))[lv - 3]; tol = tol if f.sheets else tol * .4; foot = [(np.array([[0, -.07, 0], [0, 0, 0], [0, .05, 0]]), np.array([R * 1.1, R * .85, R * .5]))]; full = sum(m.sum() for m in X.shape(V, F, at)); g = 1.1; S_ = [slim(s, *((9, 3), (5, 2))[lv - 3]) for s in f.sheets]
    for _ in range(1 if S_ else 4): v, k, n = HF.tubes([(p, r * g) for p, r in f.lines] + foot, sides, tol, 1.0, 1.25); g *= full / sum(m.sum() for m in X.shape(v, k, at))
    for a, b, c in S_: k = np.r_[k, b + len(v)]; v = np.r_[v, a]; n = np.r_[n, c]
    return v, k, n


def write(out, name, V, F, N, C, sky, f, R, tris):
    T = cKDTree(V); row = []
    for lv in range(5):
        at = (1.5, 4, 9, 14, 24)[lv]; nm = name + ("_l%d" % lv if lv else "")
        if lv < 3: v, k = fast_simplification.simplify(V.astype("f4"), F, target_count=tris[lv], agg=5)[:2]; v = v.astype(float)
        else: v, k, m = far(V, F, f, at, lv, R)
        i = T.query(v, k=(3, 3, 8, 20, 40)[lv])[1]
        if lv < 3: m = N[i].mean(1); m /= np.linalg.norm(m, axis=1)[:, None] + 1e-9
        w = np.clip(sky[i[:, 0]] * 1.3, 0, 1) * np.clip(v[:, 1] / .06 - 1, 0, 1); X.glb(os.path.join(out, nm + ".glb"), nm, v, k, m, C[i].mean(1), HE.hulls(V, 14) if not lv and "whip" not in name else None, np.c_[np.full(len(v), H.CUP_GAP * .9), .55 * w * (lv < 2)], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]); row.append("%d (%.3f)" % (len(k), X.overlap(X.shape(V, F, at), X.shape(v, k, at))))
    return "triangles (outline kept) " + ", ".join(row)


WAYS = {"honey": ("#a5832f", "#ecd25c", "#fdf5c0"), "lavender": ("#7560b4", "#bfa4f2", "#efe4ff"), "rose": ("#8e3d58", "#e2849c", "#fbd5d4")}
FOOT = dict(elkhorna=.19, elkhornc=.12, whipa=.17, whipb=.15, whipc=.11)
TRIS = dict(elkhorna=(12000, 6000, 2000), elkhornc=(6000, 3000, 1000), whipa=(9000, 4500, 1800), whipb=(7000, 3500, 1400), whipc=(5000, 2500, 1000))


if __name__ == "__main__":
    grey = "--grey" in sys.argv; av = [a for a in sys.argv[1:] if a != "--grey"]; out, ver = av[:2]; os.makedirs(out, exist_ok=True)
    for q in av[2:]:
        kind, way = q.split("_"); V, F, N, S, W, f = build(kind); name = "kf_%s_%s_%s_%s" % (kind[:-1], kind[-1], way, ver)
        if not grey: C, new, sky = paint(V, F, N, S, W, f, way); print(q, write(out, name, V, F, N, C, sky, f, FOOT[kind], TRIS[kind]))
        np.savez(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), N=N.astype("f4")); print(q, len(F), np.ptp(V, 0).round(2), flush=True)

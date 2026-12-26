#!/usr/bin/env python3
"""hero_species.py 0.4.0 (hero corals thread, 26 Dec 2026): large corals of kinds the garden did not have. Gary, 26 Dec: "Feel free to create more species, using the same rule of arrangement and pleasant aesthetics".
Chosen by outline: none comes near a thicket, a dome, a plate or a fan. Each is grown by the rule of the real one:
  elkhorn  Acropora palmata: few arms, each widening to a broad palm with a notched edge, all turned to the light
  whip     Junceella, Ellisella: a loose bunch of thin rods that bend one way
usage: hero_species.py <out dir> <version> [elkhorna_honey ...] [--grey]
"""
import os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
from scipy.interpolate import CubicSpline
import coral_kit as K, hero_staghorn as H, coral_wear as CW, kit_export as X, hero_export as HE, hero_far as HF, hero_upright as HU
from calm_tips import calm

UP = np.array([0, 1.0, 0]); side = HU.side; unit = K.unit


class Form:      # everything a kind is made of: cones (a, b, ra, rb), and the growing ends the paint asks for
    def __init__(self, seed): self.g = np.random.default_rng(seed); self.C = []; self.ends = []; self.lines = []; self.sheets = []; self.points = []; self.stone = []; self.guests = []
    def cone(self, a, b, ra, rb, k=.012): self.C.append((np.array(a, float), np.array(b, float), ra, rb, k))
    def line(self, P, r, k=.012):
        P = np.array(P, float); r = np.broadcast_to(r, len(P)); self.lines.append((P, np.array(r)))
        for i in range(len(P) - 1): self.cone(P[i], P[i + 1], r[i], r[i + 1], k)


def rough(g, s, *waves):      # an uneven line: smooth noise of the given sizes (m) and heights along the places s, nowhere the same twice
    out = np.zeros(len(s)); lo, hi = s.min(), s.max()
    for size, amp in waves: n = max(int((hi - lo) / size) + 2, 4); out += amp * CubicSpline(np.linspace(lo, hi, n), g.uniform(-1, 1, n))(s)
    return out


def vane(f, P, face, w0, w1, t0, t1, lobes, dish=.16, gap=.0055, root=.06, floor=.46, split=None):      # one flat arm as one sheet: rays run out from its narrow root, and each goes on as far as its lobe grew. Fingers set on a plate looked like a hand
    # 0.2.0: from 7 m the first ones were smooth even blades, a toy (garden's lead). A real palm's rim is where it grows and where it breaks: knobs of 2 to 6 cm, narrow notches, a lobe or two snapped off, sides as uneven as the end, low ribs that run out into the knobs
    g = np.random.default_rng(int(abs(P[-1][0]) * 1e4) + int(abs(P[-1][2]) * 1e5)); L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum()
    n = max(int(L / gap), 8); X_ = np.linspace(0, 1, n); P = CubicSpline(np.linspace(0, 1, len(P)), P)(X_); D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1)[:, None]; B = np.cross(D, face); face = unit(face - D.mean(0) * (face @ D.mean(0))); B /= np.linalg.norm(B, axis=1)[:, None]
    W_ = w0 + (w1 - w0) * np.clip((X_ - root) / (.90 - root), 0, 1) ** 1.1; T_ = t0 + (t1 - t0) * X_ ** .7; m = int(2 * w1 / gap) | 1; U = np.linspace(-1, 1, m); ph = f.g.uniform(0, 6.28, 3); rim = []; Q_, R_ = [], []; at = U * w1
    end = np.max([h * np.maximum(1 - (np.abs(U - c) / w) ** 2.6, 0) ** .5 for c, w, h in lobes], 0); end = np.maximum(end, floor - .10 * U * U)
    if split is not None: end = end - .30 * np.exp(-((U - split) / .10) ** 2)
    end = end + rough(g, at, (.055, .045 / L), (.024, .020 / L)); snapped = np.zeros(m, bool)
    for c in g.uniform(-.85, .85, int(g.integers(1, 3))): end -= g.uniform(.05, .12) / L * np.exp(-((at - c * w1) / g.uniform(.008, .014)) ** 2)
    for c, w, h in [q for q in lobes if g.random() < .30][:2]: cut = h - g.uniform(.10, .18) / L; q = (np.abs(U - c) < w * .9) & (end > cut); end[q] = (cut + rough(g, at, (.03, .012 / L)))[q]; snapped |= q      # broken off some time ago: a short uneven edge that no longer grows
    side_ = [rough(g, X_ * L, (.07, .10), (.03, .05)) for _ in range(2)]; rib = 1 + rough(g, at, (.035, .16)); end = np.clip(end, .1, 1)
    for i, u in enumerate(U):
        k = max(int(end[i] * (n - 1)), 3); x = X_[:k + 1]; wide = 1 + side_[int(u > 0)][:k + 1] * abs(u) ** 5 * np.clip((x - root) * 4, 0, 1)
        Q = P[:k + 1] + B[:k + 1] * (u * (W_[:k + 1] - T_[:k + 1]) * wide)[:, None] + face * (dish * u * u * W_[:k + 1] + (.012 * np.sin(3.5 * u + 4 * x + ph[1]) + .002 * np.sin(11 * u + ph[2])) * x)[:, None]; Q_.append(Q); R_.append(T_[:k + 1] * (1 - .20 * u * u) * (1 + (rib[i] - 1) * x)); rim.append(Q)
        if not snapped[i]: f.ends.append(Q[-1])
    f.points.append((np.concatenate(Q_), np.concatenate(R_), .014)); f.sheets.append((rim, T_, face))


# an old one and a young one; arms: (the way it goes, from the side the colony leans to, in degrees; where on the trunk it leaves; how far from upright; length; half width of its palm)
AGE = {"a": dict(seed=3, trunk=(.40, .150), arms=[(6, .40, 68, 1.08, .250, .30), (-66, .72, 50, .76, .205, -.65), (76, .56, 60, .84, .225, .70), (150, .50, 72, .64, .190, -.35), (-142, .90, 38, .60, .180, .60), (30, 1.0, 22, .64, .205, -.55)]),
       "b": dict(seed=52, trunk=(.20, .092), arms=[(-8, .58, 72, .74, .195, .40), (-104, .66, 58, .44, .150, -.6), (92, .74, 52, .56, .175, .6), (168, .84, 60, .42, .140, .4), (-46, 1.0, 26, .46, .165, -.5)]),
       "c": dict(seed=34, trunk=(.21, .100), arms=[(-12, .50, 64, .58, .155, .45), (112, .70, 56, .46, .135, -.6), (-128, .75, 46, .42, .130, .5), (45, 1.0, 20, .36, .120, -.6)])}


def elkhorn(f, who="a"):      # few arms: each leaves the trunk round, bends up to the light and widens to a palm whose far edge splits into short blunt lobes. Many narrow ones from one point read as a tuft of plumes (garden's lead, 26 Dec)
    o_ = AGE[who]; g = f.g; h, r0 = o_["trunk"]; way = .5; Y = np.linspace(0, 1, 9); trunk = np.array([side(way) * .10 * h * y * y * 2 + UP * (h * 1.06 * y - .06) for y in Y]); f.line(trunk, np.interp(Y, [0, .25, 1], [1.35 * r0, r0, .72 * r0]), .05)
    for a, at, e, L, w1, roll in o_["arms"]:
        a = way + np.radians(a); e = np.radians(e); o = side(a); p = np.array([np.interp(at, Y, trunk[:, c]) for c in range(3)]); X_ = np.linspace(0, 1, 16); tw = side(a + 1.57); s_ = g.uniform(-.10, .10); d0 = o * np.sin(e) + UP * np.cos(e)
        P = np.array([p + d0 * L * x + UP * L * (.26 * x ** 2.2) + tw * L * s_ * np.sin(2.6 * x) - o * L * .05 * x ** 3 for x in X_]); mid = unit(P[-1] - P[5]); face = unit(UP * np.sin(e) - o * np.cos(e) * .9 + tw * roll); q = int(g.integers(3, 6)) if w1 > .16 else 3
        c = np.linspace(-.78, .78, q) + g.uniform(-.12, .12, q); hh = g.uniform(.78, .95, q); hh[int(q / 2 + g.uniform(-.8, .8))] = 1.0; w = 1.06 / q * g.uniform(.62, 1.55, q); r1 = r0 * (.36 + .09 * L); vane(f, P, face, r1, w1, r1 * .92, .0215, list(zip(c, w, hh)), dish=.10, root=.22, floor=.80, split=(c[:-1] + c[1:])[int(g.integers(q - 1))] / 2)


# a loose bunch: rods, the height of the tallest, how far the bunch leans, the half width of its foot
WHIP = {"a": dict(seed=11, n=9, h=1.85, lean=.40, foot=.150, rubble=(.30, 1.45, .9)), "b": dict(seed=27, n=8, h=1.45, lean=.47, foot=.135, rubble=(.25, 1.15, 2.3)), "c": dict(seed=41, n=6, h=1.0, lean=.34, foot=.08)}


def rubble(f, R, seed, long, way):      # what a bunch of whips really holds on to: a flat patch of old broken coral, half in the sand and longer one way, that thins out into it. The first foot, a round lump with a cushion and a tuft, read as a flowerpot (both judges, 26 Dec, round 74)
    g = np.random.default_rng(seed); o = side(way); q = side(way + 1.57); put = lambda p, r, k: (f.cone(p, p + np.array([.004, 0, 0]), r, r, k), f.stone.append((p, r)))
    for i in range(9): a = i * 2.4; d = R * .42 * np.sqrt((i + .5) / 9); r = R * g.uniform(.30, .42); put(o * np.cos(a) * d * long + q * np.sin(a) * d + UP * (R * g.uniform(.10, .17) - r), r, .03)      # the low slab under it all
    for i in range(64):      # broken arms and lumps, large near the middle, small and further apart outward
        a = g.uniform(0, 6.28); x = g.uniform(.10, 1) ** .7; p = o * np.cos(a) * R * x * long + q * np.sin(a) * R * x; r = R * g.uniform(.05, .11) * (1.15 - .60 * x); y = R * .16 * (1 - x) ** .8 - .035 * x ** 3 + r * g.uniform(-.45, .15); b = side(g.uniform(0, 6.28)) + UP * g.uniform(-.18, .22)
        L = r * (g.uniform(1.6, 4.2) if g.random() < .6 else .3); f.cone(p + UP * y - b * L * .5, p + UP * y + b * L * .5, r, r * g.uniform(.72, 1), .006); f.stone.append((p + UP * y, r))
    return R * .14


def whip(f, who="a"):      # Junceella, Ellisella: rods that never branch above their foot, all bent one way by the same current, no two of one height
    o_ = WHIP[who]; g = f.g; n, H_ = o_["n"], o_["h"]; way = .4; hs = np.r_[1.0, .60 + .33 * g.permutation(np.linspace(0, 1, n - 1))] * H_; R = o_["foot"]; Z = np.linspace(0, 1, 26); up_ = rubble(f, o_["rubble"][0], o_["seed"], *o_["rubble"][1:]) if "rubble" in o_ else 0
    for i in range(n):
        a = i * 2.4 + g.uniform(-.3, .3); d = R * .80 * np.sqrt((i + .3) / n); b = side(a) * d; h = hs[i]; w = side(way + g.uniform(-.20, .20)); q = side(way + 1.57); ph = g.uniform(0, 6.28); le = o_["lean"] * g.uniform(.88, 1.14); r = .0165 * (.80 + .20 * h / H_) * g.uniform(.92, 1.08)
        P = np.array([b + UP * (up_ * .9 + h * (z - .55 * le * le * z ** 3.4) - .05 * (z == 0)) + side(a) * h * .085 * np.sin(1.5 * z) + w * h * le * z ** 2.5 + q * h * .020 * np.sin(4.6 * z + ph) * z + w * h * .014 * np.sin(7 * z + ph) * z for z in Z]); f.line(P, np.interp(Z, [0, .05, .14, .8, 1], [1.6 * r, 1.15 * r, .95 * r, .95 * r, 1.08 * r]), .010); f.ends.append(P[-1])


AGES = dict(elkhorn=AGE, whip=WHIP); GROW = dict(elkhorn=elkhorn, whip=whip); STEP = dict(elkhorn=.0075, whip=.0055)


def build(kind):
    kind, who = kind[:-1], kind[-1]; f = Form(AGES[kind][who]["seed"]); GROW[kind](f, who); P = np.concatenate([[p for c in f.C for p in c[:2]]] + [q for q, _, _ in f.points]); S = K.Skin(P.min(0) - .08, P.max(0) + .06, STEP[kind])
    for a, b, ra, rb, k in f.C: S.cone(a, b, ra, rb, k)
    for Q, t, k in f.points:      # a sheet: every point of space asks how far its nearest place on the sheet is
        i0, i1, sl = S.box(Q.min(0), Q.max(0), .075); X_ = S.axes(i0, i1); q = np.c_[X_[0].ravel(), X_[1].ravel(), X_[2].ravel()]; d, i = cKDTree(Q).query(q, distance_upper_bound=.085, workers=-1); ok = np.isfinite(d); h = np.full(len(q), .09, np.float32); h[ok] = d[ok] - t[i[ok]]; S.join(sl, h.reshape(X_[0].shape), k)
    ax, ay, az = S.axes([0, 0, 0], S.D.shape); R = FOOT[kind + who]; w = np.arctan2(az, ax); d = np.hypot(ax, az) / (R * (1 + .12 * np.sin(2 * w + 1) + .10 * np.sin(5 * w + 2) + .06 * np.sin(9 * w)))      # the crust it stands on, as hero_upright.py's
    S.join(np.s_[:, :, :], ((ay - .042 * np.exp(-(d / .42) ** 2) - .004 + .095 * d ** 2.5) * .8).astype(np.float32) + np.maximum(d - 1.12, 0).astype(np.float32) * R, .035); S.D = np.maximum(S.D, -(ay + .10)).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    return V, F, N, S, W, f


def paint(V, F, N, S, W, f, way, kind):      # the growing rim is pale, the old middle deep; what sees little open water keeps the heart's colour
    E = np.array(f.ends); de = cKDTree(E).query(V)[0]; sky = H.open_water(S, V, N); palm = kind == 'elkhorn'; new = (.72 * np.exp(-(de / .034) ** 1.4) + .28 * np.exp(-de / .09) if palm else np.exp(-(de / .038) ** 1.4)) * np.clip(V[:, 1] / .05 - 1, 0, 1)      # a palm's pale edge fades far into its darker body
    for _ in range(5): sky = .5 * sky + .5 * (W @ sky); new = .5 * new + .5 * (W @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); far_ = np.clip((de - .08) / .55, 0, 1); a = np.clip((sky - .16) / .52, 0, 1) ** 1.1 * np.clip(.34 + V[:, 1] / .5, 0, 1) * (1 - (.66 if palm else .42) * far_ ** (.7 if palm else 1)); C = heart * (1 - a[:, None]) * (.80 + .20 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.5 + sky, 0, 1))[:, None]; C = (C * (1 - t) + tip * t) * (1 + .08 * K.mottle(V))[:, None]
    if not palm:      # a rod is oldest at its foot: it starts deep in its own colour, wins its light over the lower half, and its last tenth is new and pale. One even violet from foot to tip read as plastic (garden's lead, 26 Dec)
        Q = np.concatenate([CubicSpline(np.linspace(0, 1, len(P)), P)(np.linspace(0, 1, 90)) for P, _ in f.lines]); z = np.tile(np.linspace(0, 1, 90), len(f.lines))[cKDTree(Q).query(V)[1]]
        for _ in range(4): z = .5 * z + .5 * (W @ z)
        up = lambda a, b: (lambda q: q * q * (3 - 2 * q))(np.clip((z - a) / (b - a), 0, 1))[:, None]; C = C * (1 - (1 - up(0, .55)) * (1 - .30 * np.array(heart) / np.max(heart) - .12)); q = .85 * up(.84, .97); C = C * (1 - q) + tip * q
    old = np.clip((.035 - V[:, 1]) / .06, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.42 + .30 * sky[:, None]) * old
    if f.stone:      # the rubble is crusted pink and ochre
        rod = np.min([np.linalg.norm(V[:, None] - np.repeat(P, 4, 0)[None], axis=2).min(1) - r[8] for P, r in f.lines], 0) if len(V) < 4e4 else np.min([cKDTree(np.array([P[0] + (P[1] - P[0]) * t for t in np.linspace(0, 1, 9)] + [P[1] + (P[2] - P[1]) * t for t in np.linspace(0, 1, 9)] + list(P[2:]))).query(V)[0] - r[2] for P, r in f.lines], 0)
        on = np.clip((rod - .006) / .008, 0, 1) * (V[:, 1] < .26); m = np.clip(.5 + .5 * K.mottle(V * 1.7), 0, 1)[:, None]; crust = (K.srgb("#74486a") * m + K.srgb("#7c7058") * (1 - m)) * (.34 + .80 * sky[:, None])
        for c, r, kind_ in f.guests: q = np.clip((r - np.linalg.norm(V - c, axis=1)) / (.12 * r), 0, 1)[:, None]; own = {"cushion": ("#8c3f3c", "#f0a58c"), "fingers": ("#2f7d74", "#a8ecd8")}[kind_]; lit = np.clip((sky - .25) / .5, 0, 1)[:, None]; crust = crust * (1 - q) + (K.srgb(own[0]) * (1 - lit) + K.srgb(own[1]) * lit) * q
        dust = (np.clip((.062 - V[:, 1]) / .05, .12, .72) * (.7 + .6 * (m[:, 0] - .5)))[:, None]; crust = crust * (1 - dust) + K.srgb("#c2ab84") * (.45 + .55 * sky[:, None]) * dust      # sand lies on what is low: without it the patch was a dark blot on the pale floor
        for _ in range(3): on = .5 * on + .5 * (W @ on)
        C = C * (1 - on[:, None]) + crust * on[:, None]
    return calm(np.clip(C, 0, 1)), new, sky


def slim(sheet, cols, rows):      # one flat arm as a slab of a few corners, its rim where the rays really end
    rim, T_, face = sheet; j = np.linspace(0, len(rim) - 1, cols).round().astype(int); A = []
    for q in j: a = max(0, q - 2); b = min(len(rim), q + 3); q = max(range(a, b), key=lambda k: len(rim[k])); Q = rim[q]; A.append(np.array([Q[int(x * (len(Q) - 1))] for x in np.linspace(0, 1, rows)]))
    A = np.array(A); th = np.linspace(T_[0] * .8, T_[-1] * .75, rows)[None, :, None]; n = cols * rows; X_ = np.r_[(A + face * th).reshape(-1, 3), (A - face * th).reshape(-1, 3)]; id_ = np.arange(n).reshape(cols, rows); a, b, c, d = id_[:-1, :-1].ravel(), id_[1:, :-1].ravel(), id_[1:, 1:].ravel(), id_[:-1, 1:].ravel(); top = np.r_[np.c_[a, b, c], np.c_[a, c, d]]
    edge = np.r_[id_[0, :], id_[1:, -1], id_[-1, -2::-1]]; e0, e1 = edge[:-1], edge[1:]; f = np.r_[top, top[:, ::-1] + n, np.c_[e0, e1, e1 + n], np.c_[e0, e1 + n, e0 + n]]; mid = A.reshape(-1, 3).mean(0); out = A.reshape(-1, 3) - mid; out /= np.linalg.norm(out, axis=1)[:, None] + 1e-9; N = np.r_[face + .5 * out, -face + .5 * out]
    if (np.cross(X_[top[0, 1]] - X_[top[0, 0]], X_[top[0, 2]] - X_[top[0, 0]]) @ face) < 0: f = f[:, ::-1]
    return X_, f, N / np.linalg.norm(N, axis=1)[:, None]


def far(V, F, f, at, lv, R):      # the two farthest levels from what the coral is made of: rods as tubes, sheets as slabs
    sides, tol = ((4, .03), (3, .055))[lv - 3]; tol = tol if f.sheets else tol * .4; foot = [(np.array([[0, -.07, 0], [0, 0, 0], [0, .05, 0]]), np.array([R * 1.1, R * .85, R * .5]))]; foot = foot if not f.stone else [(np.array([[0, -.07, 0], [0, .005, 0], [0, .045, 0]]), np.array([R * 1.15, R * 1.05, R * .60]))] + [(np.array([c - UP * r * .5, c + UP * r * .1, c + UP * r * .7]), np.array([r * .8, r * .8, r * .35])) for c, r, _ in f.guests]; full = sum(m.sum() for m in X.shape(V, F, at)); g = 1.1; S_ = [slim(s, *((9, 3), (5, 2))[lv - 3]) for s in f.sheets]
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


WAYS = {"honey": ("#7a5a20", "#d6aa3a", "#fff8da"), "lavender": ("#9a83dc", "#d3bcff", "#f8f0ff"), "rose": ("#c06078", "#f5a3b4", "#ffe6e0"), "cream": ("#b59a78", "#f0dcb8", "#fffaf0")}
FOOT = dict(elkhorna=.19, elkhornb=.15, elkhornc=.12, whipa=.37, whipb=.29, whipc=.11)
TRIS = dict(elkhorna=(12000, 6000, 2000), elkhornb=(8000, 4000, 1400), elkhornc=(6000, 3000, 1000), whipa=(12000, 6000, 2000), whipb=(10000, 5000, 1700), whipc=(5000, 2500, 1000))


if __name__ == "__main__":
    grey = "--grey" in sys.argv; av = [a for a in sys.argv[1:] if a != "--grey"]; out, ver = av[:2]; os.makedirs(out, exist_ok=True)
    for q in av[2:]:
        kind, way = q.split("_"); V, F, N, S, W, f = build(kind); name = "kf_%s_%s_%s_%s" % (kind[:-1], kind[-1], way, ver)
        if not grey: C, new, sky = paint(V, F, N, S, W, f, way, kind[:-1]); print(q, write(out, name, V, F, N, C, sky, f, FOOT[kind], TRIS[kind]))
        np.savez(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), N=N.astype("f4")); print(q, len(F), np.ptp(V, 0).round(2), flush=True)

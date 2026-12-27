#!/usr/bin/env python3
"""hero_staghorn.py 0.2.0 (hero corals thread, 22 Dec 2026): the big staghorn, redone from scratch. Skin, foot and tone helpers are the reef kit's (coral_kit.py).
Grown the way Acropora grows: every shoot keeps ONE leading polyp at its end and goes on for as long as it has open water; side shoots bud a little way behind that end, lean out and
turn up to the light. A shoot's thickness is its age (how far it lies behind the ends it carries), so arms taper all the way without a rule for it.
Close up it is made of bodies: the small tubes the side polyps sit in, real shapes that point up the arm, thickest behind the ends and worn away on old skin. They are a second mesh, so the
game can bring them in near the eye only (hero_export.py: _near).
Paint is baked from the shape: how much open water a point sees decides heart or live skin, distance behind the end decides the pale growth.
A shape with a number behind a dot (f.2) is another colony of the kind with a life of its own: broken, bitten, regrown (coral_wear.py).
usage: hero_staghorn.py <out dir> [shape ...]    writes hero_staghorn_<shape>.npz (V y-up metres, F, C linear, N, new; cV cF cC cN = the tubes, cS = the way each of their points sinks back into the arm, and how far) ; import: build(shape)
"""
import os, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
import coral_kit as K, coral_wear as CW

R_TIP, R_OLD, AGE = .0092, .0225, .50      # arm radius at a growing end, at the foot, and the age (m behind the end) where it is full
CUP_R, CUP_L, CUP_GAP, CUP_BACK = .0045, .0072, .0152, .19      # tube radius, length, spacing on the skin, how far behind the ends they stand (m)
# shape: half width, half depth, height, main stems, how flat the outer ones start (0 up .. 1 level), distance between buds, seed
SHAPES = {"a": dict(W=.50, D=.44, H=.56, stems=10, flat=.98, bud=.086, room=.047, seed=11), "b": dict(W=.60, D=.46, H=.48, stems=9, flat=1.08, bud=.085, room=.046, seed=15, clear=.45), "c": dict(W=.47, D=.45, H=.58, stems=9, flat=.88, bud=.082, room=.047, seed=50),
          "d": dict(W=.44, D=.42, H=.64, stems=7, flat=1.10, bud=.068, room=.054, seed=33, clear=.35, tip=.0205, old=.040, keep=.050, free=.18, first=.17, lift=.4), "e": dict(W=.52, D=.50, H=.62, stems=8, flat=1.18, bud=.068, room=.054, seed=6, clear=.35, tip=.0205, old=.040, keep=.050, free=.18, first=.17, lift=.4), "f": dict(W=.50, D=.38, H=.50, stems=8, flat=1.15, bud=.064, room=.050, seed=47, clear=.35, pale=.022, tip=.0190, old=.036, keep=.045, free=.16, first=.15, lift=.4),      # stout ones: few thick arms with round pale ends. Far off they read as a calm field of soft knobs, thin arms read as needles (24 Dec, calm garden)
          "young": dict(W=.25, D=.23, H=.29, stems=7, flat=.95, bud=.070, room=.041, seed=7)}      # a young one: fewer arms at the same thickness
CRUST = .235      # how far the crust creeps out from the middle of a colony 1 m in half width (m); it goes with the root of its size
# old skin and heart, live skin, growing end (albedo before light). Light, clean, happy: the locked look (Gary 22 Dec 16:45Z, plans/look/dream_dec22/LOCKED_LOOK.md), no dark heart.
# Their tips stand a third closer to the living colour since v218: paler ones read as speckle from afar (blind round 18, 24 Dec).
# gold, bluebell, lilac and rose (and the dome's violet) set by the garden's lead against the approved picture in the game's light, 24 Dec (c14.png)
WAYS = {"cream": ("#a08068", "#dcc296", "#fff3dc"), "gold": ("#b27c43", "#fbc866", "#feefb6"), "violet": ("#7d5fa0", "#c0a0d4", "#f0dbf4"), "iris": ("#5c48ac", "#a387e1", "#ddc9fe"), "rose": ("#9c3976", "#e37bab", "#eab2bb"), "green": ("#4d8064", "#93cf86", "#ecf8c6"), "lilac": ("#8563b8", "#c9a4ef", "#ead8fa"), "bluebell": ("#6050be", "#ac94fe", "#c4b1ff"), "blush": ("#bc5773", "#e7869b", "#f6c2bc")}      # blush = the pink of a coral that stands in blue shade: its pale tips hold half as much blue as red, so they do not turn violet (blind round 21)

def grow(W, D, H, stems, flat, bud, room, seed, st=.012, clear=0, keep=.055, free=.05, first=.10, lift=1., lobe=0., base=.035, **_):
    """-> list of shoots: (points, parent shoot, index on it). One step of all shoots at a time, so neighbours compete for the same water.
    lobe: how unevenly the crown reaches out (0 = an even dome). base: how far from the middle the outer stems leave the crust (m): twenty stems from one point starve each other.
    clear: an arm lower than this slope turns up, so the colony stands free of a round stone (22 Dec: low arms sank into a knoll and poke out of it)."""
    g = np.random.default_rng(seed); S = []; up = np.array([0, 1.0, 0])
    ph = seed * 1.7; inside = lambda p, m: (p[0] / W) ** 2 + (p[2] / D) ** 2 + (max(p[1], 0) / H) ** 2 < m * (1 + lobe * (np.sin(2 * np.arctan2(p[2], p[0]) + ph) + .6 * np.sin(3 * np.arctan2(p[2], p[0]) + 2 * ph)) * min(np.hypot(p[0], p[2]) / (.5 * W), 1)) ** 2      # lobe: a large crown reaches farther on some sides, or it is a ball
    def add(p, d, par, i, order, m): S.append(dict(P=[np.array(p, float)], d=K.unit(d), par=par, i=i, order=order, m=m, live=True, last=0, roll=g.uniform(0, 6.28), w=g.normal(size=3), gap=bud * g.uniform(.6, 1.2)))
    for k in range(stems):
        a = 2.399963 * k + g.uniform(-.25, .25); s = ((k + .35) / stems) ** .6; e = flat * s * 1.45      # lean from upright
        add([np.cos(a) * base * s, -.02, np.sin(a) * base * s], [np.cos(a) * np.sin(e), np.cos(e), np.sin(a) * np.sin(e)], -1, 0, 0, g.uniform(.80, 1.0) ** 2)
    for t in range(120):
        P = np.concatenate([np.array(s["P"]) for s in S]); own = np.concatenate([np.full(len(s["P"]), j) for j, s in enumerate(S)]); T = cKDTree(P); n0 = len(S)
        for j in range(n0):
            s = S[j]
            if not s["live"]: continue
            p = s["P"][-1]; L = len(s["P"]) * st; near = [q for q in T.query_ball_point(p + s["d"] * .02, room * 1.7) if own[q] != j and own[q] != s["par"] and S[own[q]]["par"] != j]
            away = K.unit(sum((p - P[q]) / (np.linalg.norm(p - P[q]) + .01) ** 2 for q in near)) if near else 0
            if near and min(np.linalg.norm(p + s["d"] * st - P[q]) for q in near) < room and L > (free if s["order"] == 0 else .05): s["live"] = False; continue      # no room: it stops
            turn = lift * (.045 if s["order"] == 0 else .075); s["d"] = K.unit(s["d"] + up * turn * (1 - s["d"][1]) + away * .10 + up * .30 * (clear > 0 and p[1] < clear * (np.hypot(p[0], p[2]) - .05) + .03) + .05 * np.sin(L * 22 + s["roll"]) * K.unit(s["w"])); q = p + s["d"] * st
            if not inside(q, s["m"]) or q[1] < .0 and L > .06: s["live"] = False; continue
            s["P"].append(q)
            if L - s["last"] > s["gap"] and L > (first if s["order"] == 0 else .045) and s["order"] < 3:      # a bud, one bud length behind the end
                i = max(len(s["P"]) - 3, 1); s["last"] = L; s["gap"] = bud * g.uniform(.7, 1.25); s["roll"] += 2.4; u = K.unit(np.cross(s["d"], [.31, .2, .93])); v = np.cross(s["d"], u); o = u * np.cos(s["roll"]) + v * np.sin(s["roll"])
                o = K.unit(o + K.unit(s["P"][i] * [1, 0, 1]) * .45 + up * .15); a = np.radians(g.uniform(42, 60)); add(s["P"][i], s["d"] * np.cos(a) + o * np.sin(a), j, i, s["order"] + 1, s["m"] * g.uniform(.88, 1.06))
        if not any(s["live"] for s in S): break
    keep = [j for j, s in enumerate(S) if len(s["P"]) * st > keep or s["par"] < 0]; keep = set(keep)      # a bud that never got room is no stub
    ok = {}
    for j, s in enumerate(S):
        if j in keep and (s["par"] < 0 or s["P"][-1][1] > .15) and (s["par"] < 0 or s["par"] in ok): ok[j] = len(ok)
    return [dict(P=np.array(S[j]["P"]), par=ok.get(S[j]["par"], -1), i=S[j]["i"], order=S[j]["order"]) for j in ok], st

def on_slope(S, M, n):      # the colony turned with its stone; an arm that would run into the stone never grew, nor did what it carried
    out, new = [], {}
    for j, s in enumerate(S):
        P = s["P"] @ M.T; h = P @ n; low = np.flatnonzero((h < .035) & (np.linalg.norm(P, axis=1) > .10)); k = low[0] if len(low) else len(P)
        if s["par"] >= 0 and (s["par"] not in new or s["i"] >= len(out[new[s["par"]]]["P"])) or k < 5: continue
        new[j] = len(out); out.append({**s, "P": P[:k], "par": new.get(s["par"], -1)})
    return out

def age(S, st):      # metres to the farthest end each point carries
    A = [np.arange(len(s["P"]) - 1, -1, -1) * st for s in S]
    for j in range(len(S) - 1, -1, -1):
        p = S[j]["par"]
        if p >= 0: i = S[j]["i"]; A[p][:i + 1] = np.maximum(A[p][:i + 1], A[j][0] * .9 + (i - np.arange(i + 1)) * st)
    return A
radius = lambda a, o={}: o.get("tip", R_TIP) + (o.get("old", R_OLD) - o.get("tip", R_TIP)) * np.clip(a / AGE, 0, 1) ** .8

def open_water(S, V, N, reach=.26, n=40):
    """0..1: share of the upper sky a point sees through the colony (rays through the distance grid): the dark heart, from the shape itself."""
    k = np.arange(n) + .5; y = 1 - 1.25 * k / n; r = np.sqrt(1 - y * y); a = 2.399963 * k; Q = np.c_[r * np.cos(a), y, r * np.sin(a)]; w = np.clip(N @ Q.T + .25, 0, 1) * (.35 + .65 * np.clip(Q[:, 1] + .3, 0, 1)); hit = np.zeros((len(V), n), bool)
    solid = (S.D < 0).astype(np.float32)
    for t in np.linspace(.014, reach, 16):
        for j in range(n): hit[:, j] |= ndimage.map_coordinates(solid, ((V + N * .004 + Q[j] * t - S.lo) / S.h).T, order=0, mode="constant") > 0
    return ((~hit) * w).sum(1) / w.sum(1)

def tubes(S, shoots, ages, V, N, sky, rng, o_):
    """The side polyps' tubes: base ring in the skin, a lip that flares and is cut on the slant (its lower side is the longer one), a pit. 5 sides."""
    T = cKDTree(V); base, ax, tan, size, back = [], [], [], [], []
    for s, a in zip(shoots, ages):
        P = s["P"]; m = len(P); x = 0.0; ring = 0; L = (m - 1) * .012; f = lambda q: np.array([np.interp(q, np.arange(m) * .012, P[:, c]) for c in range(3)])
        q = L - .006
        while q > .012 and L - q < CUP_BACK:
            c = f(q); d = K.unit(f(min(q + .006, L)) - f(q - .006)); r = radius(np.interp(q, np.arange(m) * .012, a), o_) * .98; u = K.unit(np.cross(d, [.31, .2, .93])); v = np.cross(d, u); n = max(5, int(round(2 * np.pi * r / CUP_GAP))); b = L - q
            for k in range(n):
                if b > .10 and rng.random() < (b - .10) / (CUP_BACK - .10): continue
                w = 2 * np.pi * (k + .5 * (ring % 2)) / n + rng.uniform(-.12, .12); o = u * np.cos(w) + v * np.sin(w); base.append(c + o * r + d * rng.uniform(-.002, .002)); ax.append(o); tan.append(d); size.append(rng.uniform(.82, 1.15) * (.60 + .40 * min(b / .03, 1)) * (1 - .35 * b / CUP_BACK)); back.append(b)
            ring += 1; q -= CUP_GAP * .87
    base, ax, tan, size, back = map(np.array, (base, ax, tan, size, back)); dist, i = T.query(base); ok = (dist < .008) & (sky[i] > .22) & ((N[i] * ax).sum(1) > .55)      # not where another arm has grown over the spot
    B, o, d, z, back, i = V[i][ok], N[i][ok], tan[ok], size[ok], back[ok], i[ok]; d = d - o * (d * o).sum(1)[:, None]; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; e = np.cross(o, d); out = o * .66 + d * .75; n = len(B); G = 5; w = 2 * np.pi * np.arange(G) / G; vv, cc = [], []
    for rad, l, slant in ((1.30, -.10, 0), (.98, 1.0, .26)):      # foot ring, lip ring
        for k in range(G): vv.append(B + z[:, None] * (CUP_R * rad * (e * np.sin(w[k]) + (d * .80 - o * .60) * np.cos(w[k])) + out * CUP_L * (l - slant * np.cos(w[k]) * (l > 0)))); cc.append(np.full(n, 0 if l < 0 else 1))
    vv.append(B + z[:, None] * out * CUP_L * .35); cc.append(np.full(n, 2)); M = 2 * G + 1; X = np.stack(vv, 1).reshape(-1, 3); part = np.stack(cc, 1).ravel(); f = []
    for k in range(G): k2 = (k + 1) % G; f += [(k, k2, G + k2), (k, G + k2, G + k), (G + k, G + k2, 2 * G)]
    F = (np.array(f)[None] + (np.arange(n) * M)[:, None, None]).reshape(-1, 3); q = X[F]; cen = np.repeat(B + z[:, None] * out * CUP_L * .5, len(f), 0)
    wall = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); flip = (wall[:2] * (q[:2].mean(1) - cen[:2])).sum() < 0
    if flip: F = F[:, ::-1]
    Nn = K.normals(X, F); Nn = (lambda q: q / np.linalg.norm(q, axis=1)[:, None])(.40 * Nn + .60 * np.repeat(o, M, 0)); rise = ((X - np.repeat(B, M, 0)) * np.repeat(o, M, 0)).sum(1) + .003; return X, F, Nn, part, np.repeat(i, M), np.c_[np.repeat(o, M, 0), rise]

def build(shape, way="gold", seat="t0"):      # seat t45: on a slope whose normal tips to +x (the reef library's bands); the colony leans halfway back to the light, its crust lies along the stone
    shape, life = CW.life(shape); o = SHAPES[shape]; lg = CW.rng(o, life)
    if life: o = {**o, "seed": o["seed"] + 100 * life, "W": o["W"] * lg.uniform(.88, 1.10), "D": o["D"] * lg.uniform(.85, 1.15), "H": o["H"] * lg.uniform(.85, 1.05), "flat": o["flat"] * lg.uniform(.90, 1.08), "stems": o["stems"] + int(lg.integers(0, 3))}      # another colony of the kind, and what its life did to it (coral_wear.py)

    if life:      # seeds differ a lot in how full they grow: of six, the one as full as its untouched kin
        full = len(grow(**SHAPES[shape])[0]); o["seed"] = min((o["seed"] + 1000 * k for k in range(6)), key=lambda s: abs(len(grow(**{**o, "seed": s})[0]) - full))
    rng = np.random.default_rng(o["seed"] + 5); shoots, st = grow(**o); tilt = int(seat[1:]); n = K.tip(tilt)[:, 1]
    if tilt: shoots = on_slope(shoots, K.tip(tilt * .5), n)
    A = age(shoots, st); RR = [radius(a, o) for a in A]; dead = np.zeros(len(shoots))
    if life: shoots, A, RR, dead = CW.storm(shoots, A, RR, st, o["W"], lg, hit=.34 if "tip" in o else .20, finger=.72 * o.get("tip", R_TIP)); RR = [CW.lumpy(s["P"], q, lg) for s, q in zip(shoots, RR)]
    allP = np.concatenate([s["P"] for s in shoots])
    S = K.Skin(np.minimum(allP.min(0) - .03, [-.2, -.10, -.2]), np.maximum(allP.max(0) + .03, [.2, .05, .2]), .0046) if not tilt else K.Skin(np.minimum(allP.min(0) - .03, [-.28, -.28, -.28]), np.maximum(allP.max(0) + .03, [.28, .28, .28]), .0046)
    for s, r in zip(shoots, RR):
        P = s["P"]
        for i in range(0, len(P) - 1): S.cone(P[i], P[i + 1], r[i], r[i + 1], .009)
    M = K.tip(tilt); K.root(S, n, .5 * CRUST * o["W"] ** .5, .022, .04, .5)      # the crust: a low skirt, and tongues of it creeping out over the stone, no two alike
    for j in range(7):
        w = 2 * np.pi * (j + rng.uniform(-.3, .3)) / 7; L = rng.uniform(.62, 1.0) * CRUST * o["W"] ** .5; q = np.array([np.cos(w), 0, np.sin(w)]); S.cone(M @ [0, -.012, 0], M @ (q * L + [0, -.030, 0]), .040, .019, .045)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 5); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    ends = np.array([s["P"][-1] for s in shoots]); de, back = cKDTree(allP).query(V); back = np.concatenate(A)[back]; new = np.exp(-(back / o.get("pale", .030 + 1.5 * (o.get("tip", R_TIP) - R_TIP))) ** 1.5) * (de < .026 + o.get("tip", R_TIP)) * np.clip((V @ n) / .05 - 1, 0, 1); sky = open_water(S, V, N)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky); new = .5 * new + .5 * (Wm @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); a = np.clip((sky - .16) / .52, 0, 1) ** 1.1 * np.clip(.30 + (V @ n) / (.5 * o["H"]), 0, 1); C = heart * (1 - a[:, None]) * (.80 + .20 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.45 + sky, 0, 1))[:, None]; C = C * (1 - t) + tip * t; ramp = .5 * np.reshape(a, (-1, 1)) * (1 - t) + t
    if life:      # what never healed is dead from its broken end down; one more patch crept up from the foot
        low = [(s["P"][min(len(s["P"]) - 1, 8)], lg.uniform(.05, .10)) for s in shoots if s["par"] < 0 and lg.random() < .3]; brk = [(s["P"][-1], .045 + .05 * d) for s, d in zip(shoots, dead) if d > 0]
        gone = CW.patches(V, N, low + brk, lg); V, N, gone = CW.erode(V, F, N, gone, .0022, .0014, Wm, lg); C = CW.paint(C, gone, V, N, lg); new = new * (1 - gone)
    else: gone = np.zeros(len(V))
    build.seat = n; build.skel = [(s["P"], q) for s, q in zip(shoots, RR)]      # the arms' own lines, for the far levels (hero_far.py)
    build.info = dict(tips=len(ends), shoots=len(shoots), size=np.ptp(V, axis=0).round(2).tolist(), arms=float(sum(len(s["P"]) for s in shoots) * st))
    if "tip" in o: return dict(V=V, F=F, C=C, N=N, new=new, sky=sky, ramp=ramp, gone=gone)      # a stout one stays plain: small tubes on thick arms read as barnacles
    X, G, Xn, part, i, b = tubes(S, shoots, A, V, N, sky, rng, o); c = C[i]; lip = live * .62 + tip * .38; k = np.clip(a[i], .12, 1)[:, None]; cC = np.where((part == 0)[:, None], c * .85, np.where((part == 1)[:, None], c * (1 - .75 * k) + lip * .75 * k, c * .55))
    build.info.update(tubes=len(X) // 11, cup_tris=len(G)); return dict(V=V, F=F, C=C, N=N, new=new, sky=sky, ramp=ramp, gone=gone, cR=ramp[i], cV=X, cF=G, cC=cC, cN=Xn, cS=b)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or [s + "_" + w for s in SHAPES for w in ("gold",)]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_staghorn_%s.npz" % q), **{k: v.astype("i4" if k in ("F", "cF") else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

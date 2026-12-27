#!/usr/bin/env python3
"""hero_shelf.py 0.3.0 (hero corals thread, 25 Dec 2026; big corals, 27 Dec): a great shelf coral, about 2 m wide: broad scoops one over the other, the form both blind judges like best over a field of small corals (round 57). Until now
the kit's little stack of 0.5 m stood there at 2 to 4.6 times its size, with rims as thick as a wrist and nothing on them that tells how large they are. Grown as plate corals grow (Montipora, Echinopora):
one crust climbs the rock and sends out a shelf wherever light still falls; the lower ones are older, wider and reach farther out, the young ones on top are small and steep. Each is poured out of the crust like
a trumpet, thins to its rim and carries forking ribs a finger apart (hero_plate.leaf), whatever the size of the shelf.
  a = for level or gently sloping rock, shelves to three sides; b = for a flank (the rock's face looks up at 30 degrees, out along +x), shelves climb it.
0.2.0: the crust runs out over the rock as a living mantle in low overlapping terraces, over the edge of the rock and down its side (round 60, both judges: "a black hole under the teal shelf, placed, not grown").
0.3.0 (27 Dec, Gary on a zoom of the rose one: "Lots of artifacts going on"): (1) as many triangles as its size asks for, even-sided (thin_sheet.even), not 24,000 for every size; (2) with --ground its mantle and small shelves
grow on the very rock it stands on: made for a round boulder, they had come out through the side of a ledge as loose pink blades. Such a coral fits its own seat only, one file a seat.
usage: hero_shelf.py <out dir> <shape_way> <name> [--ground scene.json <file in it> <which of its seats>]      writes <name>.glb and _l1 .. _l4 with their start distances (<name>.json)
"""
import json, os, sys
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, coral_wear as CW, hero_staghorn as H, hero_export as HE, hero_plate as HP, thin_sheet as TS

# each shelf: (half width m, height m, direction in degrees (0 = +x), rise = how steeply it looks up outward, reach = how far its middle stands from the crust, share of its half width)
SHAPES = {"a": dict(seed=7, tilt=0, shelves=[(.86, .15, 20, .14, .58), (.70, .22, 150, .20, .58), (.64, .27, 262, .22, .58), (.68, .41, 66, .20, .48), (.54, .50, 196, .28, .50), (.50, .62, 322, .30, .42), (.36, .74, 110, .34, .30)]),
          "b": dict(seed=19, tilt=60, shelves=[(.74, -.56, 18, .16, .54), (.84, -.27, -20, .15, .56), (.60, -.07, 36, .22, .50), (.74, .16, 2, .20, .50), (.54, .38, -30, .28, .46), (.46, .56, 22, .32, .42)])}
WAYS = {"teal": ("#17505a", "#419c9b", "#a8e2cf"), "rose": ("#74305f", "#d65f8f", "#f6abb6")}
H_ = .0085
MANTLE = 1.12      # a: how far out its crust drapes over the rock, m; it falls away as a boulder does, so on level rock it is simply buried

RIB = (.052, .0105)      # how far apart its ribs stand and how deep, m: three triangles across each, or a rib is lost and the leaf reads as a petal
GROUND = None      # the rock of its own seat (thin_sheet.Ground), or None = a round boulder

def mantle(x, z):      # -> how far out a place lies (1 = the crust's edge), the crust's height there, how near it is to the lip of one of its terraces
    a = np.arctan2(z, x); s = np.hypot(x, z) / (1 + .09 * np.sin(3 * a + 1) + .06 * np.sin(7 * a + 2) + .035 * np.sin(13 * a)); f = (s * 5.6 + .30 * np.sin(5 * a + 4 * s) + .16 * np.sin(11 * a + 1)) % 1.0
    if GROUND is not None:      # on real rock: a crust a finger thick that thins out and dips under the stone before its edge and before any cliff
        t = np.clip((s - .62) / .36, 0, 1); lo = GROUND.low(x, z); up = GROUND(x, z); t = np.maximum(t, np.clip((up - lo - .16) / .16, 0, 1)); return s / MANTLE, (up + .022 + .055 * f ** 1.6 * np.clip(s / .4, 0, 1)) * (1 - t) + (lo - .14) * t, f
    return s / MANTLE, .10 - .50 * s ** 2.6 + .065 * f ** 1.6 * np.clip(s / .4, 0, 1), f
def edge(x, z):      # over 0 = a cliff or an undercut within a hand's width: no crust there, it would hang out of the rock's side
    return np.clip((GROUND(x, z) - GROUND.low(x, z) - .26) * .5, -.1, .1)
LEVELS = ((0.0, 120000), (5.0, 36000), (10.0, 9000), (18.0, 2400), (30.0, 700))

def build(shape, way):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); sh = o["shelves"]; a = np.radians(o["tilt"]); n = np.array([np.sin(a), np.cos(a), 0]); wall = o["tilt"] > 10; lift = 0.0; up_wall = np.array([-np.cos(a), np.sin(a), 0]); P = []
    if GROUND is not None:      # its rock may stand higher than the seat's zero point: the lowest great shelf must clear it by a hand
        r, h, d, rise, reach = sh[0]; q = np.radians(d); w = np.linspace(0, 6.28, 24); m = (np.cos(q) * r * reach, np.sin(q) * r * reach); lift = float(np.clip(np.percentile(np.concatenate([GROUND(m[0] + k * r * np.cos(w), m[1] + k * r * np.sin(w)) for k in (.2, .5, .8)]), 80) + .06 - h, 0, .20))
    for r, h, d, rise, reach in sh:
        h = h + lift; q = np.radians(d + g.uniform(-6, 6)); u = np.array([np.cos(q), 0, np.sin(q)]); b = up_wall * (h / np.sin(a)) + [0, 0, .30 * np.sin(h * 7)] if wall else np.array([.10 * np.sin(h * 5), h, .10 * np.cos(h * 4)]); 
        if GROUND is not None:      # a neighbour in its way: it stays smaller on that side
            mid = lambda k: b * [1, 0, 1] + [0, h, 0] + u * r * k * reach + [0, r * k * reach * rise * .6, 0]
            for k in (1, .9, .8):
                if GROUND.hits(mid(k), r * k, u, rise) < 4: break
            r = r * k; print("shelf", round(h, 2), "grown to", k, GROUND.hits(mid(k), r, u, rise))
        P.append((b - n * .07 * wall, b * [1, 0, 1] + [0, h, 0] + u * r * reach + [0, r * reach * rise * .6, 0], r, u, rise))
    g2 = np.random.default_rng(o["seed"] + 100); young = []      # small shelves that its mantle sends out further down, where the light comes in under the great ones; their own dice, so the great ones stay as they were
    for k in range(0 if wall else 24):
        ring = k % 3; q = 2 * np.pi * (k // 3 + ring / 3 + g2.uniform(-.13, .13)) / 8; u = np.array([np.cos(q), 0, np.sin(q)]); s = (.50, .68, .86)[ring] * g2.uniform(.95, 1.05) / mantle(u[0], u[2])[0]; r = (.30, .33, .28)[ring] * g2.uniform(.85, 1.18); y = lambda t: float(mantle(u[0] * t, u[2] * t)[1])
        rise = -(.06, .18, .30)[ring] + g2.uniform(-.06, .08)
        if GROUND is not None:
            t = np.array([s - .14, s, s + r * .6]); e = GROUND(u[0] * t, u[2] * t); s1 = u * (s - .14)
            if GROUND.low(s1[0], s1[2]) < e[0] - .22 or e[0] < -.45 or e[1] < e[0] - .3: continue      # no rock to stand on
            rise = float(np.clip((e[2] - e[0]) / (.14 + r * .6), -.35, .30)) + .08; w = np.linspace(0, 6.28, 16); m = u * (s + r * .12); D = np.concatenate([np.stack([m[0] + k * r * np.cos(w), m[2] + k * r * np.sin(w)], 1) for k in (.3, .6, .9)]); base = e[0] + .02 - rise * (s - .14)
            over = float(np.clip((GROUND(D[:, 0], D[:, 1]) - (base + .02 + rise * (D @ u[[0, 2]]))).max(), 0, .14)); y = lambda t, b=base + over, k=rise: float(b + k * t)      # lifted until no knob of the rock comes through it
            if GROUND.hits(u * (s + r * .12) + [0, y(s + .08) + .085, 0], r, u, rise) > 2: continue
        young.append((u * (s - .14) + [0, y(s - .14) - .04, 0], u * (s + r * .12) + [0, y(s + .08) + .085, 0], r, u, rise))
    lo = np.min([c - [1.4 * r, .30 * r + .12, 1.4 * r] for _, c, r, _, _ in P + young] + [[-.5, -.22, -.5] if wall else [-1.36, -.98, -1.36]], 0); top_ = .2 if GROUND is None else .85; hi = np.max([c + [1.4 * r, .55 * r + .10, 1.4 * r] for _, c, r, _, _ in P + young] + [[.5, .2, .5] if wall else [1.36, top_, 1.36]], 0); S = K.Skin(lo, hi, H_)
    # the crust: it climbs from shelf to shelf, lumpy, wide at the foot
    B = sorted([p[0] for p in P], key=lambda b: b[1]); foot = [np.zeros(3)] if not wall else []
    for k, (p, q) in enumerate(zip(foot + B[:-1] if not wall else B, B if not wall else B[1:])): S.cone(p, q - [0, (.06 if k + 1 < len(B) else .17) * (not wall), 0], .15 - .09 * (not wall) * p[1], .14 - .09 * (not wall) * q[1], .10)
    if not wall:
        for k in range(9): v = 2 * np.pi * (k + g.uniform(-.3, .3)) / 9; S.cone([0, .10 + lift, 0], [np.cos(v) * g.uniform(.24, .40), -.12 + lift, np.sin(v) * g.uniform(.24, .40)], .15, .07, .10)
    else:
        for k in range(16): b = B[int(g.integers(len(B)))]; v = g.uniform(0, 6.28); e = b + (up_wall * np.sin(v) + np.array([0, 0, np.cos(v)])) * g.uniform(.16, .38); S.cone(b, e - n * .03, .11, .06, .08)
    leaves = []
    for (b, c, r, u, rise), (_, h, *_r) in zip(P, sh):
        low = np.array([0, .09 if b[1] == B[-1][1] and not wall else 0, 0])      # under the topmost shelf it stays below the leaf: it had stood up in its middle like a button
        S.cone(b - low, b + (c - b) * [.45, .7, .45] - [0, .02, 0] - low, .10 * (r / .6) ** .5, .05, .09)      # the thick start of the scoop
        leaves.append(HP.leaf(S, c, r, g, RIB[0], t=.0135, dish=.10, lobes=int(g.integers(4, 7)), ruffle=.050 * g.uniform(.8, 1.3), tilt=(u[0] * rise, u[2] * rise), stem=(b[0], b[2]), drop=.13 * r / .6, deep=RIB[1], teeth=.30, lip=.38))
    for b, c, r, u, rise in young: S.cone(b, b + (c - b) * .6 - [0, .02, 0], .07, .04, .08); leaves.append(HP.leaf(S, c, r, g2, RIB[0], t=.0125, dish=.10, lobes=int(g2.integers(3, 5)), ruffle=.035, tilt=(u[0] * rise, u[2] * rise), stem=(b[0], b[2]), drop=.10 * r / .6, deep=RIB[1], teeth=.30, lip=.38))
    P = P + young; A = S.axes([0, 0, 0], S.D.shape); hi_ = A[0] * n[0] + A[1] * n[1]; t1 = A[0] * up_wall[0] + A[1] * up_wall[1] if wall else A[0]; ra, rb = (.98, .56) if wall else (.70, .62); an = np.arctan2(A[2] / rb, t1 / ra); q = np.hypot(t1 / ra, A[2] / rb) / (1 + .10 * np.sin(3 * an + 1) + .07 * np.sin(7 * an + 2) + .04 * np.sin(13 * an)); lump = .014 * np.sin(17 * t1 + 1) * np.sin(15 * A[2] + 2)
    if wall: S.join(np.s_[:, :, :], ((np.sqrt(q ** 2.6 + ((np.maximum(hi_ - lump, -.20) + .20) / .275) ** 2) - 1) * .24).astype(np.float32), .06)
    else:
        q, cap, _ = (w[:, None, :] for w in mantle(A[0][:, 0, :], A[2][:, 0, :])); S.join(np.s_[:, :, :], np.maximum(np.maximum((A[1] - cap) * .62, (cap - .13 - A[1]) * .62), np.maximum((q - 1) * MANTLE, 0 * q - 9 if GROUND is None else edge(A[0][:, 0, :], A[2][:, 0, :])[:, None, :])).astype(np.float32), .03)
    S.D = np.maximum(S.D, -(A[0] * n[0] + A[1] * n[1] + (.20 if wall else .95 if GROUND is None else .42))).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    hgt = np.stack([np.abs(V[:, 1] - c[1] - .10 * r * np.minimum(l(V), 1.3) ** 2 - rise * ((V[:, 0] - c[0]) * u[0] + (V[:, 2] - c[2]) * u[2])) + 9 * (l(V) > 1.18) for l, (b, c, r, u, rise) in zip(leaves, P)], 1); near = hgt.argmin(1); on = np.clip(1 - (hgt.min(1) - .05) / .07, 0, 1)
    out = np.choose(near, [np.clip(l(V), 0, 1.1) for l in leaves]) * on; rib = np.choose(near, [np.clip(l.rib(V), -1, 1) for l in leaves]) * on; top = np.clip(N[:, 1] * 2 + .3, 0, 1)
    rise_ = V @ n; f = np.clip((rise_ + .02) / .10, 0, 1); V = V + N * (.0045 * CW.noise(V, .17, g, 2) * f * top)[:, None]; N = K.normals(V, F)      # a sheet that grew over uneven ground
    sky = H.open_water(S, V, N, .55); new = np.clip((out - .93 - .03 * CW.noise(V, .30, g, 1) + .015 * rib) / .08, 0, 1); band = np.exp(-((out - .70 - .03 * CW.noise(V, .4, g, 1)) / .035) ** 2) + .7 * np.exp(-((out - .48) / .04) ** 2)
    new = new * (1 - np.clip((np.choose(near, [l(V) for l in leaves]) - 1.02) / .05, 0, 1))      # only a shelf's own rim is new growth, not the crust beyond it
    low = np.flatnonzero((out > .55) & (out < .85) & (top > .9)); gone = CW.patches(V, N, [(V[g.choice(low)], g.uniform(.10, .16)), (V[g.choice(low)], g.uniform(.06, .10))], g, .08, .6) * np.clip(N[:, 1] * 3, 0, 1) * (GROUND is None); V, N, gone = CW.erode(V, F, N, gone, .004, .004, Wm, g)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky)
    for _ in range(3): new = .5 * new + .5 * (Wm @ new)
    new = new * (1 - gone); v = np.clip((.16 + .95 * np.clip((sky - .10) / .60, 0, 1)) * (.42 + .58 * top) * (.45 + .55 * np.clip(out * 1.15, 0, 1) ** 1.2) + .07 * band * top + .20 * rib * top + .10 * CW.noise(V, .35, g, 2), 0, 1)[:, None]
    crust = ((1 - on) * np.clip(1 - (rise_ - (.10 if GROUND is None else np.maximum(GROUND(V[:, 0], V[:, 2]), -.4) + .08)) / .10, 0, 1))[:, None]; v = np.maximum(v, crust * np.clip(.60 + .14 * CW.noise(V, .10, g, 2) + .08 * CW.noise(V, .03, g, 1) + (0 if wall else .34 * mantle(V[:, 0], V[:, 2])[2] ** 2 - .10), 0, 1)[:, None])      # the apron lies in the shelves' shade: its own paint must not be dark as well
    heart, live, tip = map(K.srgb, WAYS[way]); C = heart * (1 - v) * (.40 + .60 * v) + live * v; q = (.80 * new * (.35 + .65 * np.clip(sky * 1.4, 0, 1)))[:, None]; C = C * (1 - q) + tip * q; C = CW.paint(np.clip(C, 0, 1), gone, V, N, g)
    old = np.clip(1 - (rise_ + .13) / .05 if wall else (mantle(V[:, 0], V[:, 2])[0] - .965) / .03, 0, 1)[:, None] * (1 - on[:, None]); C = C * (1 - old) + K.srgb("#8f8276") * (.40 + .45 * sky[:, None]) * old
    build.info = dict(shelves=len(sh), small=len(young), size=np.ptp(V, axis=0).round(2).tolist(), seat=n.round(3).tolist()); return V, F, N, C, v[:, 0] * (1 - gone) * (1 - old[:, 0])

def buried(V, N):      # 1 = deeper than 3 cm in its own rock: nobody sees it
    import trimesh
    o = np.zeros(len(V))
    for q in GROUND.stones if GROUND is not None else []: h = q.ray.intersects_first((V + [0, 0, 0]).astype(float), np.tile([.02, 1.0, .03], (len(V), 1))); ok = h >= 0; o[ok] = np.maximum(o[ok], q.face_normals[h[ok]][:, 1] > 0)
    return o

if __name__ == "__main__":
    a = sys.argv[1:]; out, sw, name = a[:3]; os.makedirs(out, exist_ok=True)
    if "--ground" in a: q = a[a.index("--ground") + 1:]; GROUND = TS.Ground(q[0], q[1], int(q[2]))
    V, F, N, C, live = build(*sw.split("_")); print("SHELF", len(F), build.info, flush=True); T = cKDTree(V); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); rep = {}; dark = buried(V, N); w = TS.seen(V, F, N, dark); print("buried %.2f" % dark.mean(), flush=True); src = (V, F, N, w)
    for l, (at, tris) in enumerate(LEVELS):
        v, f = TS.even(*src[:3], tris, src[3]); n, A = TS.carry(V, N, np.c_[C, live, w], v, f, T); c = A[:, :3]; d = max(at, 1.6)
        if l < 3: src = (v, f, n, A[:, 4])      # each level out of the one before: it stays on the same lines, so a change of level is quiet
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, HE.hulls(V, 14) if not l else None, *((np.c_[np.full(len(v), H.CUP_GAP), .60 * A[:, 3]], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)

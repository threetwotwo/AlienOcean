#!/usr/bin/env python3
"""hero_shelf.py 0.1.0 (hero corals thread, 25 Dec 2026): a great shelf coral, about 2 m wide: broad scoops one over the other, the form both blind judges like best over a field of small corals (round 57). Until now
the kit's little stack of 0.5 m stood there at 2 to 4.6 times its size, with rims as thick as a wrist and nothing on them that tells how large they are. Grown as plate corals grow (Montipora, Echinopora):
one crust climbs the rock and sends out a shelf wherever light still falls; the lower ones are older, wider and reach farther out, the young ones on top are small and steep. Each is poured out of the crust like
a trumpet, thins to its rim and carries forking ribs a finger apart (hero_plate.leaf), whatever the size of the shelf.
  a = for level or gently sloping rock, shelves to three sides; b = for a flank (the rock's face looks up at 30 degrees, out along +x), shelves climb it.
usage: hero_shelf.py <out dir> <shape_way> <name>      writes <name>.glb and _l1 .. _l4 with their start distances (<name>.json)
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, coral_wear as CW, hero_staghorn as H, hero_export as HE, hero_plate as HP

# each shelf: (half width m, height m, direction in degrees (0 = +x), rise = how steeply it looks up outward, reach = how far its middle stands from the crust, share of its half width)
SHAPES = {"a": dict(seed=7, tilt=0, shelves=[(.86, .15, 20, .14, .58), (.70, .22, 150, .20, .58), (.64, .27, 262, .22, .58), (.68, .41, 66, .20, .48), (.54, .50, 196, .28, .50), (.50, .62, 322, .30, .42), (.36, .74, 110, .34, .30)]),
          "b": dict(seed=19, tilt=60, shelves=[(.74, -.56, 18, .16, .54), (.84, -.27, -20, .15, .56), (.60, -.07, 36, .22, .50), (.74, .16, 2, .20, .50), (.54, .38, -30, .28, .46), (.46, .56, 22, .32, .42)])}
WAYS = {"teal": ("#17505a", "#419c9b", "#a8e2cf"), "rose": ("#74305f", "#d65f8f", "#f6abb6")}
H_ = .0085
LEVELS = ((0.0, 46000), (5.0, 16000), (10.0, 5200), (18.0, 1600), (30.0, 520))

def build(shape, way):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); sh = o["shelves"]; a = np.radians(o["tilt"]); n = np.array([np.sin(a), np.cos(a), 0]); wall = o["tilt"] > 10; up_wall = np.array([-np.cos(a), np.sin(a), 0]); P = []
    for r, h, d, rise, reach in sh:
        q = np.radians(d + g.uniform(-6, 6)); u = np.array([np.cos(q), 0, np.sin(q)]); b = up_wall * (h / np.sin(a)) + [0, 0, .30 * np.sin(h * 7)] if wall else np.array([.10 * np.sin(h * 5), h, .10 * np.cos(h * 4)]); P.append((b - n * .07 * wall, b * [1, 0, 1] + [0, h, 0] + u * r * reach + [0, r * reach * rise * .6, 0], r, u, rise))
    lo = np.min([c - [1.4 * r, .30 * r + .12, 1.4 * r] for _, c, r, _, _ in P] + [[-.5, -.22, -.5]], 0); hi = np.max([c + [1.4 * r, .55 * r + .10, 1.4 * r] for _, c, r, _, _ in P] + [[.5, .2, .5]], 0); S = K.Skin(lo, hi, H_)
    # the crust: it climbs from shelf to shelf, lumpy, wide at the foot
    B = sorted([p[0] for p in P], key=lambda b: b[1]); foot = [np.zeros(3)] if not wall else []
    for p, q in zip(foot + B[:-1] if not wall else B, B if not wall else B[1:]): S.cone(p, q - [0, .06 * (not wall), 0], .15 - .09 * (not wall) * p[1], .14 - .09 * (not wall) * q[1], .10)
    if not wall:
        for k in range(9): v = 2 * np.pi * (k + g.uniform(-.3, .3)) / 9; S.cone([0, .10, 0], [np.cos(v) * g.uniform(.24, .40), -.12, np.sin(v) * g.uniform(.24, .40)], .15, .07, .10)
    else:
        for k in range(16): b = B[int(g.integers(len(B)))]; v = g.uniform(0, 6.28); e = b + (up_wall * np.sin(v) + np.array([0, 0, np.cos(v)])) * g.uniform(.16, .38); S.cone(b, e - n * .03, .11, .06, .08)
    leaves = []
    for (b, c, r, u, rise), (_, h, *_r) in zip(P, sh):
        S.cone(b, b + (c - b) * [.45, .7, .45] - [0, .02, 0], .10 * (r / .6) ** .5, .05, .09)      # the thick start of the scoop
        leaves.append(HP.leaf(S, c, r, g, .035, t=.0135, dish=.10, lobes=int(g.integers(4, 7)), ruffle=.050 * g.uniform(.8, 1.3), tilt=(u[0] * rise, u[2] * rise), stem=(b[0], b[2]), drop=.13 * r / .6, deep=.0075))
    A = S.axes([0, 0, 0], S.D.shape); S.D = np.maximum(S.D, -(A[0] * n[0] + A[1] * n[1] + .20)).astype(np.float32); V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 5); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    hgt = np.stack([np.abs(V[:, 1] - c[1] - .10 * r * np.minimum(l(V), 1.3) ** 2 - rise * ((V[:, 0] - c[0]) * u[0] + (V[:, 2] - c[2]) * u[2])) + 9 * (l(V) > 1.18) for l, (b, c, r, u, rise) in zip(leaves, P)], 1); near = hgt.argmin(1); on = np.clip(1 - (hgt.min(1) - .05) / .07, 0, 1)
    out = np.choose(near, [np.clip(l(V), 0, 1.1) for l in leaves]) * on; rib = np.choose(near, [np.clip(l.rib(V), -1, 1) for l in leaves]) * on; top = np.clip(N[:, 1] * 2 + .3, 0, 1)
    rise_ = V @ n; f = np.clip((rise_ + .02) / .10, 0, 1); V = V + N * (.0045 * CW.noise(V, .17, g, 2) * f * top)[:, None]; N = K.normals(V, F)      # a sheet that grew over uneven ground
    sky = H.open_water(S, V, N, .55); new = np.clip((out - .93 - .03 * CW.noise(V, .30, g, 1) + .015 * rib) / .08, 0, 1); band = np.exp(-((out - .70 - .03 * CW.noise(V, .4, g, 1)) / .035) ** 2) + .7 * np.exp(-((out - .48) / .04) ** 2)
    low = np.flatnonzero((out > .55) & (out < .85) & (top > .9)); gone = CW.patches(V, N, [(V[g.choice(low)], g.uniform(.10, .16)), (V[g.choice(low)], g.uniform(.06, .10))], g, .08, .6) * np.clip(N[:, 1] * 3, 0, 1); V, N, gone = CW.erode(V, F, N, gone, .004, .004, Wm, g)
    for _ in range(6): sky = .5 * sky + .5 * (Wm @ sky)
    for _ in range(3): new = .5 * new + .5 * (Wm @ new)
    new = new * (1 - gone); v = np.clip((.16 + .95 * np.clip((sky - .10) / .60, 0, 1)) * (.42 + .58 * top) * (.45 + .55 * np.clip(out * 1.15, 0, 1) ** 1.2) + .07 * band * top + .20 * rib * top + .10 * CW.noise(V, .35, g, 2), 0, 1)[:, None]
    heart, live, tip = map(K.srgb, WAYS[way]); C = heart * (1 - v) * (.40 + .60 * v) + live * v; q = (.80 * new * (.35 + .65 * np.clip(sky * 1.4, 0, 1)))[:, None]; C = C * (1 - q) + tip * q; C = CW.paint(np.clip(C, 0, 1), gone, V, N, g)
    old = np.clip(1 - (rise_ + .02) / .09, 0, 1)[:, None] * (1 - on[:, None]); C = C * (1 - old) + K.srgb("#8f8276") * (.40 + .45 * sky[:, None]) * old
    build.info = dict(shelves=len(sh), size=np.ptp(V, axis=0).round(2).tolist(), seat=n.round(3).tolist()); return V, F, N, C, v[:, 0] * (1 - gone) * (1 - old[:, 0])

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); V, F, N, C, live = build(*sw.split("_")); print("SHELF", len(F), build.info); T = cKDTree(V); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); rep = {}
    for l, (at, tris) in enumerate(LEVELS):
        v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=5)[:2]; v = v.astype(float); i = T.query(v, k=3 if l < 2 else 6)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; c = C[i].mean(1); d = max(at, 1.6)
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, HE.hulls(V, 14) if not l else None, *((np.c_[np.full(len(v), H.CUP_GAP), .60 * live[i[:, 0]]], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)

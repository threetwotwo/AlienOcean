#!/usr/bin/env python3
"""hero_leaf.py 0.4.0 (big corals, 28 Dec 2026): a leaf coral as a rosette (Montipora capricornis, Turbinaria reniformis), in the place and size of hero_plate.py's three sorts.
Why a new form: the plates were discs on a post, their ribs ran over the rim as points 3 cm apart and the rim was thinner than the middle: "torn, jagged edges and stretched, paper-like surface" (blind judges, 28 Dec, 34 and 40 of 100).
How the living one is built, and how this is: a crust creeps over the rock and sends up scoops one after the other, a golden turn apart. The old ones low, wide and nearly level, the young ones in the middle small and steep. A
scoop is one sheet of even thickness with a ROUND lip (the lip is where it grows, it is never the thinnest part), and because its rim grows faster than its heart the rim is too long for it and lies in a few broad waves.
So each scoop is a sheet in space (leaf_at), and the coral is everything nearer to it than half a thickness: no height field, a rim may stand up or curl.
used by hero_plate.py (shapes w1, w2, w3), hero_export.py and hero_far.py as plate_w1_pink ..."""
import numpy as np
from scipy.spatial import cKDTree
import coral_kit as K, coral_wear as CW, hero_staghorn as H

# crowns: (x, z, scoops, R = reach of its oldest scoop, top = how high its youngest stands, how steep the young ones rise, share of the turn between two scoops). w1 one crown leaning to one side, w2 two crowns grown into each other, w3 low and wide
SHAPES = {"w1": dict(turn=20, seed=11, crowns=[(.0, .0, 7, .46, .34, .80, 1.0)]),
          "w2": dict(turn=200, seed=23, crowns=[(-.10, .04, 7, .40, .31, .85, 1.0), (.20, -.10, 5, .30, .20, .70, 1.0)]),
          "w3": dict(turn=140, seed=37, crowns=[(.02, .0, 8, .48, .25, .56, 1.0), (-.17, .16, 3, .27, .20, .66, 1.0)]),
          # w4 to w6: the mint ones. Broad low terraces, fewer and larger scoops, so a green reef gets another habit than the pink and violet crowns: w4 one wide fan of terraces, w5 two steps down a slope, w6 a full crown with small young leaves
          "w4": dict(turn=70, seed=52, crowns=[(.0, .0, 6, .52, .30, .52, 1.0)]),
          "w5": dict(turn=310, seed=61, crowns=[(-.12, .02, 5, .46, .30, .50, 1.0), (.22, .08, 4, .34, .12, .45, 1.0)]),
          "w6": dict(turn=250, seed=74, crowns=[(.02, -.02, 9, .45, .36, .74, 1.0)])}
T_ = .0105      # half a thickness, m, on the coral as grown (the garden draws it 1 to 2.3 times)
GOLD = 137.5

def leaf_at(L, s, f):
    """s 0..1 from the crust to the lip, f -1..1 across -> the middle of the sheet, in the coral's frame"""
    a = L["az"] + f * L["fan"]; w = np.cos(f * np.pi / 2) ** .35 * .42 + .58 * np.cos(f * 1.15) ** .8; r = L["R"] * w * (1 + .05 * np.sin(2.3 * f * np.pi + L["p"][0]) + .035 * np.sin(4.1 * f * np.pi + L["p"][1]))      # its outline: a broad fan, one or two shallow bays
    c = np.sin(np.clip(s, 0, 1) * np.pi / 2) ** .9      # outward fast, then slower: a scoop
    run = r * (.30 * s + .70 * s ** 1.15); up = L["R"] * (L["steep"] * (1 - np.exp(-3.0 * s)) / .95 + L["cup"] * s ** 2.6) * (.55 + .45 * w)
    r2 = L["cut"]; bay = np.exp(-((f - r2[0]) / .10) ** 2) * r2[1]; run = run * (1 - bay * s ** 2)      # where something grazed or a twig fell, the rim stayed back; it healed round
    wave = L["R"] * L["wave"] * s ** 2.4 * (np.sin(L["m"] * f * np.pi + L["p"][2] + .6 * s) + .25 * np.sin((L["m"] * 1.9) * f * np.pi + L["p"][3]))
    lean = wave * .45      # the wave goes outward as much as up, as cloth does, not only up and down
    return np.stack([L["b"][0] + (run - lean * s) * np.cos(a), L["b"][1] + up + wave, L["b"][2] + (run - lean * s) * np.sin(a)], -1)

def ridge(L, s, f):      # -> 0 in a groove .. 1 on a crest, and how loud it is there. A leaf coral lays a low ridge beside the last one as its rim moves out: they follow the rim, run together and part again, and are never as even as a comb (a blank sheet read as rubber: four judges, 28 Dec)
    p = L["p"]; rim = (1 - s) * L["R"]; w = rim / .031 + .55 * np.sin(2.6 * f + p[0]) + .32 * np.sin(7.3 * f + p[1] + rim * 9) + .16 * np.sin(17 * f + p[2] - rim * 14); loud = np.clip(.72 + .38 * np.sin(4.3 * f + p[3]) * np.sin(rim * 17 + p[1]), 0, 1)
    return (.5 + .5 * np.sin(2 * np.pi * w)) ** .65, loud * np.clip(rim / .012 - .6, 0, 1) * np.clip(s * 3 - .35, 0, 1)

def build(shape, way="pink", seat="t0"):
    import hero_plate as HL
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); S = K.Skin([-.68, -.13, -.68], [.68, .68, .68], .0050); leaves = []
    for cx, cz, n, R0, top, rise, _ in o["crowns"]:
        q = g.uniform(0, 6.28); side = np.array([np.cos(q), 0, np.sin(q)]) * .52 * R0; at = np.array([cx, 0, cz])      # it climbs toward the light and so to one side, its young scoops stand off the middle and beside each other: a whorl round one point was a rose (judge, 28 Dec)
        for k in range(n):
            y = k / (n - 1); az = np.radians(o["turn"] + GOLD * k * (1 - .22 * (y > .45)) + g.uniform(-24, 24)); R = R0 * (1 - .46 * y ** .9) * g.uniform(.80, 1.12); u = np.array([np.cos(az), 0, np.sin(az)])
            leaves.append(dict(az=az, R=R, fan=np.radians(80 + 14 * (1 - y) + g.uniform(-10, 6)), steep=.05 + rise * y ** 1.1 + g.uniform(-.05, .10), cup=.10 + .14 * y + g.uniform(-.05, .08), wave=.060 * g.uniform(.7, 1.5), m=g.uniform(1.5, 2.9), p=g.uniform(0, 6.28, 4), cut=(g.uniform(-.7, .7), g.uniform(0, .30) * (g.random() < .6)),
                b=at + side * (y - .3) + u * .035 * (1 - y) + [0, .012 + top * .60 * y ** 1.1, 0]))
        S.cone(at - [0, .02, 0], at + [0, top * .38, 0], .125, .028, .06)      # the heart they rise from: never seen, only no hole
    n = len(leaves)
    ss = np.linspace(0, 1, 150); ff = np.sin(np.linspace(-1, 1, 330) * np.pi / 2); pts, tag, sh = [], [], []
    for k, L in enumerate(leaves):
        s, f = np.meshgrid(ss, ff, indexing="ij"); P = leaf_at(L, s, f).reshape(-1, 3); s = s.ravel(); f = f.ravel(); pts.append(P); tag.append(np.full(len(P), k)); sh.append(np.c_[s, f])
        i0, i1, sl = S.box(P.min(0) - .03, P.max(0) + .03, .02); X = np.stack(S.axes(i0, i1), -1).reshape(-1, 3); d, j = cKDTree(P).query(X, distance_upper_bound=.05, workers=-1); far = ~np.isfinite(d); j[far] = 0
        a = L["az"] + f[j] * L["fan"]; q = s[j]; t = T_ * (1.35 - .35 * np.clip(q / .5, 0, 1) + .10 * np.clip((q - .90) / .1, 0, 1))      # stout at the crust, even over the sheet, the lip a little fuller
        c_, on_ = ridge(L, q, f[j]); t = t + .0038 * (c_ - .55) * on_      # the ridges of its years, on both faces
        dd = np.where(far, .06, d - t).astype(np.float32).reshape(tuple(np.array(i1) - i0)); S.join(sl, dd, .022)
    K.root(S, np.array([0, 1.0, 0]), .16, .07, up=.012)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, W = K.relax(V, F, 10); N = K.normals(V, F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]; N = K.normals(V, F)
    P = np.concatenate(pts); tag = np.concatenate(tag); sh = np.concatenate(sh); j = cKDTree(P).query(V, workers=-1)[1]; s = sh[j, 0]; k = tag[j]; on = np.clip(1 - (np.linalg.norm(V - P[j], axis=1) - .016) / .02, 0, 1)
    sky = H.open_water(S, V, N); size = np.array([L["R"] for L in leaves])[k]; rim = (1 - s) * size; loud = .62 + .38 * np.sin(7 * sh[j, 1] + 2.1 * k) * np.sin(3.1 * sh[j, 1] + k); new = np.clip(1 - rim / ((.030 if way != "sea" else .034) + .050 * loud), 0, 1) ** 1.3 * loud * on      # this year's growth: paler, a soft hem of uneven width (one even pale line was icing on a cake)
    deep = np.clip(1.12 - .62 * (1 - s * on) ** 1.4, 0, 1); live = deep * np.clip(.30 + .62 * np.clip((sky - .10) / .5, 0, 1) + .22 * s * on, 0, 1) * (.70 + .30 * np.clip(N[:, 1] * 2 + .6, 0, 1)); year = np.zeros(len(V))
    for q in range(n): m = k == q; c_, on_ = ridge(leaves[q], s[m], sh[j[m], 1]); year[m] = (c_ - .62) * on_ * on[m]
    for _ in range(8): sky = .5 * sky + .5 * (W @ sky); new = .5 * new + .5 * (W @ new); live = .5 * live + .5 * (W @ live)
    # sea: a leaf-green sheet in the shade is spinach, not coral (2 Jan 2027): a light mint body, its years a little stronger; a dark body with a white rim was blown glass
    heart, mid, tip = map(K.srgb, HL.WAYS[way]); a = live[:, None]; q = ((.74 if way != "sea" else .80) * new)[:, None]; g2 = np.random.default_rng(o["seed"] + 5); C = (heart * (1 - a) + mid * a) * (1 + ((1 if way != "sea" else 1.25) * np.where(year < 0, .80, .20) * year + .07 * CW.noise(V, .16, g2))[:, None]) * (1 - q) + tip * q; ramp = .5 * live * (1 - new) + new
    # (.80: the coral skin of the game caps a paint at .64 in its brightest channel, so that nothing burns out in the sun; painted brighter than that, crest and groove came out alike and the leaf was blank rubber)
    build.seat = np.array([0, 1.0, 0]); build.info = dict(plates=n, size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=np.clip(C * .80, 0, 1), ramp=ramp, N=N, new=new, sky=np.clip(sky * 1.3, 0, 1))

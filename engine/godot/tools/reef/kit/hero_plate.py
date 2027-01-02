#!/usr/bin/env python3
"""hero_plate.py 0.3.0 (hero corals thread, 25 Dec 2026): the big plate coral, the calm form a colour field needs (STYLE.md, big calm shapes): broad waving plates, no fingers.
Built the way Turbinaria and Montipora build: one leading plate grows out from a stem that stands off to a side and waves more the farther it grew; lower on the same stem older, smaller shelves
go on where light still falls past it. The shelves also keep it from reading as a mushroom. Plates, foot and water are the reef kit's (coral_kit.plate, coral_kit.root).
A shape with a number behind a dot (f.2) is another colony of the kind with a life of its own: broken, bitten, regrown (coral_wear.py).
0.3.0 (both critics beside the film stills: "smooth modelling clay on a mushroom stem", "cut sheets"): a plate is no longer a disc set on a post. It is poured out of its stem like a trumpet
(Turbinaria), thins toward its rim, and carries the ribs its skeleton grows along: they start at the stem and fork as the plate widens, so they stay one hand's finger apart; each ends in a small lobe, so
the rim is uneven by growth and not by a wave. Ribs are shape, not paint, and the underside follows them, so the sheet is folded and nowhere worn through; in the grooves between them the colour is deeper, and only the last few centimetres, this year's growth, are pale.
usage: hero_plate.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
import coral_kit as K, coral_wear as CW, hero_staghorn as H

# R half width of the leading plate, H its height, off = how far the stem stands from its middle (share of R), lean = the way it tips to the light, shelves = (share of R, share of H, direction in degrees), t half thickness
SHAPES = {"a": dict(R=.45, H=.33, off=(.22, -.10), lean=(.10, .05), lobes=5, ruffle=.060, shelves=((.56, .56, 200), (.44, .34, 75)), t=.0125, seed=5),
          "b": dict(R=.44, H=.31, off=(-.20, .14), lean=(-.06, .10), lobes=4, ruffle=.070, shelves=((.60, .60, 330), (.46, .38, 120), (.36, .22, 230)), t=.0125, seed=14)}
WAYS = {"pink": ("#b2566f", "#ec8fa4", "#f8b2ae"), "mint": ("#4f8f78", "#8fcaa6", "#cdf0d4"), "sea": ("#4c8b93", "#74cfc6", "#bdeadf"), "violet": ("#6a5cae", "#a698e2", "#d6ccfb"), "gold": ("#a8742f", "#e8b765", "#fbe3ac")}

RIB = .050      # m from rib to rib at most: they fork before it gets wider

def ribs(rho, th, ph):      # 1 on a crest, -1 in a groove. rho = way from the stem, th = direction seen from it
    n = np.maximum(2 * np.pi * rho / RIB, 1e-3); e = np.log2(np.maximum(n / 9, 1)) + .30 * np.sin(4 * th + ph[1]) + .22 * np.sin(11 * th + ph[0]); e = np.maximum(e, 0); k = np.floor(e); f = np.clip((e - k - .25) / .75, 0, 1); f = f * f * (3 - 2 * f); w = th + .10 * np.sin(rho * 9 + ph[0]) + .05 * np.sin(rho * 21 + ph[1])
    a = 9 * 2 ** k; one = np.cos(a * w + np.pi * (k > 0)); two = np.cos(2 * a * w + np.pi); return (one * (1 - f) + two * f) * np.clip(rho / .10 - .3, 0, 1)      # (a crest forks: a groove opens in its middle)

def leaf(S, c, R, g, k, t, dish, lobes, ruffle, tilt, stem, drop, deep=.0085, teeth=1.0, lip=.60):
    """One plate into S. c = its middle, stem = (x, z) of what it grew from, drop = how far its trumpet reaches down there, deep = height of the ribs, teeth = how far each rib stands out over the rim (1 = a point of 3 cm: a saw on a large leaf), lip = how much thinner the rim is than the middle. Returns share of its own reach, for paint."""
    i0, i1, sl = S.box([c[0] - R * 1.35, c[1] - .25 * R - drop - .1, c[2] - R * 1.35], [c[0] + R * 1.35, c[1] + .5 * R + .1, c[2] + R * 1.35], .02); X, Y, Z = S.axes(i0, i1); x, z = X[:, :1, :] - c[0], Z[:, :1, :] - c[2]; x, z = np.broadcast_arrays(x, z)
    ph, ph2 = g.uniform(0, 6.28, 8), g.uniform(0, 6.28, 2)
    def reach(x, z):
        th = np.arctan2(z, x); A = lambda n, i: np.cos(n * th + ph[i]); return R * (1 + .035 * A(2, 0) + .05 * A(lobes, 1) + .022 * A(lobes * 2 + 1, 2) - .05 * (.5 + .5 * A(lobes, 3)) ** 4), A
    Rt, A = reach(x, z); ro = np.hypot(x, z); qx, qz = x + c[0] - stem[0], z + c[2] - stem[1]; rho = np.hypot(qx, qz); rib = ribs(rho, np.arctan2(qz, qx), ph2); u = ro / Rt; th_ = np.arctan2(z, x)
    loud = np.clip(.55 + .35 * np.sin(5 * th_ + ph[2]) + .30 * np.sin(12 * th_ + ph[6]), .05, 1.1); Rt = Rt + .015 * teeth * loud * rib * np.clip(u, 0, 1) ** 3 + .010 * np.sin(23 * np.arctan2(z, x) + ph[7]) * A(3, 5)
    zs = c[1] + dish * R * u ** 2 + tilt[0] * x + tilt[1] * z + ruffle * R * np.clip(u, 0, 1.15) ** 4 * (A(lobes + 2, 4) + .6 * A(2 * lobes + 3, 5)) - drop * np.exp(-(rho / (.30 * R)) ** 1.3)
    gx, gz = np.gradient(zs[:, 0, :], S.h); lean = np.sqrt(1 + gx ** 2 + gz ** 2)[:, None, :]; tt = t * (1.15 - lip * np.clip(u, 0, 1) ** 1.5)      # thin where it is young
    side = (Y - zs) / lean; d = np.hypot(np.maximum(ro - (Rt - tt), 0) * .92, side) - tt - deep * np.clip(1.25 - .7 * u, .45, 1) * rib * np.where(side > 0, 1, -.60); S.join(sl, d.astype(np.float32), k)
    def share(V): x, z = V[:, 0] - c[0], V[:, 2] - c[2]; return np.hypot(x, z) / reach(x, z)[0]
    share.rib = lambda V: ribs(np.hypot(V[:, 0] - stem[0], V[:, 2] - stem[1]), np.arctan2(V[:, 2] - stem[1], V[:, 0] - stem[0]), ph2); return share

def build(shape, way="pink", seat="t0"):
    if seat != "t0": sys.exit("hero_plate: only for level seats so far")
    if shape[0] == "w":      # the rosettes of 28 Dec: thick round lips, no post (hero_leaf.py)
        import hero_leaf as LE; z = LE.build(shape, way); build.seat, build.info = LE.build.seat, LE.build.info; return z
    shape, life = CW.life(shape); o = SHAPES[shape]; lg = CW.rng(o, life)
    if life: o = {**o, "seed": o["seed"] + 100 * life, "R": o["R"] * lg.uniform(.90, 1.10), "H": o["H"] * lg.uniform(.82, 1.18), "lobes": int(lg.integers(3, 6)), "ruffle": o["ruffle"] * lg.uniform(.70, 1.0), "lean": tuple(lg.uniform(-.16, .16, 2)), "shelves": tuple((a * lg.uniform(.8, 1.2), b * lg.uniform(.88, 1.1), c + lg.uniform(-70, 70)) for a, b, c in o["shelves"])}
    g = np.random.default_rng(o["seed"]); R, T, t = o["R"], o["H"], o["t"]; n = np.array([0, 1.0, 0]); S = K.Skin([-1.5 * R, -.13, -1.5 * R], [1.5 * R, T + .5 * R, 1.5 * R], .0050)
    scar = []
    def shelf(c, r, k, **q):      # one plate; a life cuts its rim (a slab broken off, a few bites) and heals the corners before it joins the rest
        if not life: return leaf(S, c, r, g, k, stem=(0, 0), **q)
        T_ = K.Skin.__new__(K.Skin); T_.h, T_.lo, T_.D, T_.T = S.h, S.lo, np.full_like(S.D, K.BIG), S.T; u = leaf(T_, c, r, g, k, stem=(0, 0), **q); a = lg.uniform(0, 6.28)
        if r == R or lg.random() < .5: scar.extend(CW.slab(T_, c, np.array([np.cos(a), 0, np.sin(a)]), r, lg))
        scar.extend(CW.bites(T_, c, r, lg, int(lg.integers(2, 6)))); CW.heal(T_, r, .055); S.join(np.s_[:, :, :], T_.D, k); return u
    lead = np.array([-o["off"][0] * R, T, -o["off"][1] * R]); K.root(S, n, .13, .05); w = .046      # the stem stands on the seat, the plate reaches out over it
    P = [shelf(lead, R, .05, t=t, dish=.10, lobes=o["lobes"], ruffle=o["ruffle"], tilt=o["lean"], drop=.46 * T)]; at = [(lead, R)]
    S.cone([0, -.02, 0], [0, T * .60, 0], w * 1.7, w * 1.15, .07)
    for s, h, d in o["shelves"]:      # each starts in the stem and rises outward
        a = np.radians(d); u = np.array([np.cos(a), 0, np.sin(a)]); r = R * s; c = u * r * .74 + [0, T * h, 0]
        P.append(shelf(c, r, .03, t=t * .92, dish=.12, lobes=4, ruffle=o["ruffle"] * 1.1, tilt=(u[0] * .20, u[2] * .20), drop=.07)); at.append((c, r))
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 8); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    sky = H.open_water(S, V, N); near = np.stack([np.abs(V[:, 1] - c[1] - .10 * r * u(V) ** 2) + 9 * (u(V) > 1.25) for u, (c, r) in zip(P, at)], 1).argmin(1); out = np.choose(near, [np.clip(u(V), 0, 1.1) for u in P]); up = np.clip(V[:, 1] / .10, 0, 1)
    ph = g.uniform(0, 6.28, 2); th = np.arctan2(V[:, 2], V[:, 0]); rib = np.choose(near, [np.clip(u.rib(V), -1, 1) for u in P]) * up; new = np.clip((out - .90 - .035 * np.sin(3 * th + ph[0]) + .02 * rib) / .09, 0, 1) * up * np.clip((np.hypot(V[:, 0], V[:, 2]) - .11) / .08, 0, 1)      # the growing rim, pale; years of growth lie behind it as two soft bands
    band = np.exp(-((out - .66 - .03 * np.sin(2 * th + ph[1])) / .05) ** 2) + .6 * np.exp(-((out - .42) / .06) ** 2); live = np.clip(.30 + .75 * np.clip((sky - .12) / .5, 0, 1) + .06 * band + .16 * rib, 0, 1) * (.35 + .65 * up) * (.72 + .28 * np.clip(N[:, 1] * 2 + .6, 0, 1))
    for _ in range(10): sky = .5 * sky + .5 * (Wm @ sky); new = .5 * new + .5 * (Wm @ new); live = .5 * live + .5 * (Wm @ live)
    heart, mid, tip = map(K.srgb, WAYS[way]); a = live[:, None]; q = (.85 * new)[:, None]; C = (heart * (1 - a) + mid * a) * (1 - q) + tip * q; low = (.5 - .5 * rib)[:, None] * np.clip(N[:, 1:2] * 2, 0, 1); own = mid / mid.max(); C = C * (1 - .42 * low * (1 - own ** 1.5 * .55)) * (.93 - .10 * low); ramp = .5 * a * (1 - q) + q
    if life:      # no plate is a poured sheet: hummocks where it grew over something, terraces of its years, a dead patch where sand lay on it
        f = np.clip(V[:, 1] / .10, 0, 1) * (N[:, 1] > .2); wide = CW.noise(V, .11, lg); yr = np.sin((out + .05 * CW.noise(V, .20, lg)) * 2 * np.pi * lg.uniform(4.5, 6)) ; V = V + N * ((.0050 * np.clip(wide, 0, 1) ** 2 + .0016 * yr) * f)[:, None]
        a = lg.uniform(0, 6.28); q = lead + np.array([np.cos(a), .10, np.sin(a)]) * R * lg.uniform(.25, .60); j = np.argmin(((V - q) ** 2).sum(1)); spots = [(V[j], R * lg.uniform(.16, .30))] + [(p, w) for p, w in scar if lg.random() < .5]
        gone = CW.patches(V, N, spots, lg, .10, .7) * np.clip(N[:, 1] * 3, 0, 1); V, N, gone = CW.erode(V, F, N, gone, .0030, .0045, Wm, lg); C = CW.paint(C * (1 + .05 * yr * f)[:, None], gone, V, N, lg); new = new * (1 - gone)
    build.seat = n; build.info = dict(plates=len(P), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=ramp, N=N, new=new, sky=np.clip(sky * 1.3, 0, 1))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or [s + "_pink" for s in SHAPES]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_plate_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

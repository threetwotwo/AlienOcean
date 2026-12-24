#!/usr/bin/env python3
"""hero_plate.py 0.2.0 (hero corals thread, 24 Dec 2026): the big plate coral, the calm form a colour field needs (STYLE.md, big calm shapes): broad smooth waving plates, no fingers.
Built the way Turbinaria and Montipora build: one leading plate grows out from a stem that stands off to a side and waves more the farther it grew; lower on the same stem older, smaller shelves
go on where light still falls past it. The shelves also keep it from reading as a mushroom. Plates, foot and water are the reef kit's (coral_kit.plate, coral_kit.root).
A shape with a number behind a dot (f.2) is another colony of the kind with a life of its own: broken, bitten, regrown (coral_wear.py).
usage: hero_plate.py <out dir> [shape_way ...]
"""
import os, sys
import numpy as np
import coral_kit as K, coral_wear as CW, hero_staghorn as H

# R half width of the leading plate, H its height, off = how far the stem stands from its middle (share of R), lean = the way it tips to the light, shelves = (share of R, share of H, direction in degrees), t half thickness
SHAPES = {"a": dict(R=.45, H=.40, off=(.22, -.10), lean=(.10, .05), lobes=5, ruffle=.060, shelves=((.56, .56, 200), (.44, .34, 75)), t=.0125, seed=5),
          "b": dict(R=.44, H=.36, off=(-.20, .14), lean=(-.06, .10), lobes=4, ruffle=.070, shelves=((.60, .60, 330), (.46, .38, 120), (.36, .22, 230)), t=.0125, seed=14)}
WAYS = {"pink": ("#b2566f", "#ec8fa8", "#ffc6d2"), "mint": ("#4f8f78", "#8fcaa6", "#cdf0d4"), "violet": ("#6a5cae", "#a698e2", "#d6ccfb"), "gold": ("#a8742f", "#e8b765", "#fbe3ac")}

def build(shape, way="pink", seat="t0"):
    if seat != "t0": sys.exit("hero_plate: only for level seats so far")
    shape, life = CW.life(shape); o = SHAPES[shape]; lg = CW.rng(o, life)
    if life: o = {**o, "seed": o["seed"] + 100 * life, "R": o["R"] * lg.uniform(.90, 1.10), "H": o["H"] * lg.uniform(.82, 1.18), "lobes": int(lg.integers(3, 6)), "ruffle": o["ruffle"] * lg.uniform(.70, 1.0), "lean": tuple(lg.uniform(-.16, .16, 2)), "shelves": tuple((a * lg.uniform(.8, 1.2), b * lg.uniform(.88, 1.1), c + lg.uniform(-70, 70)) for a, b, c in o["shelves"])}
    g = np.random.default_rng(o["seed"]); R, T, t = o["R"], o["H"], o["t"]; n = np.array([0, 1.0, 0]); S = K.Skin([-1.5 * R, -.13, -1.5 * R], [1.5 * R, T + .5 * R, 1.5 * R], .0055)
    scar = []
    def shelf(c, r, k, **q):      # one plate; a life cuts its rim (a slab broken off, a few bites) and heals the corners before it joins the rest
        if not life: return K.plate(S, c, r, g, k=k, **q)
        T_ = K.Skin.__new__(K.Skin); T_.h, T_.lo, T_.D, T_.T = S.h, S.lo, np.full_like(S.D, K.BIG), S.T; u = K.plate(T_, c, r, g, k=k, **q); a = lg.uniform(0, 6.28)
        if r == R or lg.random() < .5: scar.extend(CW.slab(T_, c, np.array([np.cos(a), 0, np.sin(a)]), r, lg))
        scar.extend(CW.bites(T_, c, r, lg, int(lg.integers(2, 6)))); CW.heal(T_, r); S.join(np.s_[:, :, :], T_.D, k); return u
    lead = np.array([-o["off"][0] * R, T, -o["off"][1] * R]); K.root(S, n, .13, .04); w = .050      # the stem stands on the seat, the plate reaches out over it
    P = [shelf(lead, R, .05, t=t, dish=.10, lobes=o["lobes"], ruffle=o["ruffle"], tilt=o["lean"], ridge=.0022, ribs=5)]; at = [(lead, R)]
    S.cone([0, -.02, 0], [0, T * .55, 0], w * 1.25, w * .95, .05); S.cone([0, T * .55, 0], [0, T - .02, 0], w * .95, w * 1.15, .07)
    for s, h, d in o["shelves"]:      # each starts in the stem and rises outward
        a = np.radians(d); u = np.array([np.cos(a), 0, np.sin(a)]); r = R * s; c = u * r * .74 + [0, T * h, 0]; b = np.array([0, T * h - .045, 0]); S.cone(b, c - u * r * .30 - [0, .012, 0], w * .85, .026, .045)
        P.append(shelf(c, r, .03, t=t * .92, dish=.12, lobes=4, ruffle=o["ruffle"] * 1.1, tilt=(u[0] * .20, u[2] * .20), ridge=.0018, ribs=5)); at.append((c, r))
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 8); N = K.normals(V, F)
    if ((V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0): F = F[:, ::-1]; N = K.normals(V, F)
    sky = H.open_water(S, V, N); near = np.stack([np.abs(V[:, 1] - c[1] - .10 * r * u(V) ** 2) + 9 * (u(V) > 1.25) for u, (c, r) in zip(P, at)], 1).argmin(1); out = np.choose(near, [np.clip(u(V), 0, 1.1) for u in P]); up = np.clip(V[:, 1] / .10, 0, 1)
    ph = g.uniform(0, 6.28, 2); th = np.arctan2(V[:, 2], V[:, 0]); new = np.clip((out - .84 - .05 * np.sin(3 * th + ph[0])) / .16, 0, 1) ** 1.3 * up      # the growing rim, pale; years of growth lie behind it as two soft bands
    band = np.exp(-((out - .66 - .03 * np.sin(2 * th + ph[1])) / .05) ** 2) + .6 * np.exp(-((out - .42) / .06) ** 2); live = np.clip(.30 + .75 * np.clip((sky - .12) / .5, 0, 1) + .10 * band, 0, 1) * (.35 + .65 * up) * (.72 + .28 * np.clip(N[:, 1] * 2 + .6, 0, 1))
    for _ in range(10): sky = .5 * sky + .5 * (Wm @ sky); new = .5 * new + .5 * (Wm @ new); live = .5 * live + .5 * (Wm @ live)
    heart, mid, tip = map(K.srgb, WAYS[way]); a = live[:, None]; q = (.85 * new)[:, None]; C = (heart * (1 - a) + mid * a) * (1 - q) + tip * q; ramp = .5 * a * (1 - q) + q
    if life:      # no plate is a poured sheet: hummocks where it grew over something, terraces of its years, a dead patch where sand lay on it
        f = np.clip(V[:, 1] / .10, 0, 1) * (N[:, 1] > .2); wide = CW.noise(V, .11, lg); yr = np.sin((out + .05 * CW.noise(V, .20, lg)) * 2 * np.pi * lg.uniform(4.5, 6)) ; V = V + N * ((.0050 * np.clip(wide, 0, 1) ** 2 + .0016 * yr) * f)[:, None]
        a = lg.uniform(0, 6.28); q = lead + np.array([np.cos(a), .10, np.sin(a)]) * R * lg.uniform(.25, .60); j = np.argmin(((V - q) ** 2).sum(1)); spots = [(V[j], R * lg.uniform(.16, .30))] + [(p, w) for p, w in scar if lg.random() < .5]
        gone = CW.patches(V, N, spots, lg, .10, .7) * np.clip(N[:, 1] * 3, 0, 1); V, N, gone = CW.erode(V, F, N, gone, .0095, .0050, Wm, lg); C = CW.paint(C * (1 + .05 * yr * f)[:, None], gone, V, N, lg); new = new * (1 - gone)
    build.seat = n; build.info = dict(plates=len(P), size=np.ptp(V, axis=0).round(2).tolist()); return dict(V=V, F=F, C=C, ramp=ramp, N=N, new=new, sky=np.clip(sky * 1.3, 0, 1))

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for q in sys.argv[2:] or [s + "_pink" for s in SHAPES]:
        z = build(*q.split("_")); np.savez_compressed(os.path.join(out, "hero_plate_%s.npz" % q), **{k: v.astype("i4" if k == "F" else "f4") for k, v in z.items()}); print("HERO", q, len(z["F"]), build.info)

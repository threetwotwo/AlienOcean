#!/usr/bin/env python3
"""hero_tiers.py 0.4.0 (hero corals thread, 25 Dec 2026): one great table coral in tiers, for the place the eye meets first (the pink crown of the calm garden's arch). There a soft coral stood at 5.5 times its
size: a slab on a block. Built the way old Acropora hyacinthus stands: a ribbed stalk leans out of a wide foot and forks; every limb opens like a vault into arms that run out level and share a lobed disc, the
floor between them closes thin, short fingers stand on it, and at the rim the arms' own ends are the edge. Each younger plate reaches out over the older one beside it, so light falls between them.
Its arms and fingers have the size they have on a small table (hero_table.py): a great coral has more of them, never larger ones.
usage: hero_tiers.py <out dir> <shape_way> <name>      writes <name>.glb and _l1 .. _l4 with their start distances (far.json)
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, hero_staghorn as H, hero_table as HT, hero_export as HE

# each tier: R half width, y height, at = its middle (x, z), limb = where on the plate its limb comes up (share of R, towards the stalk), seed
# lean_to = how far each plate falls (rise over run) towards front: on the edge of a drop the plates reach out over it, and so a swimmer below sees their tops
SHAPES = {"a": dict(seed=11, stalk=.125, lean=(.04, -.05), fork=.26, front=(-.40, .92), tiers=[dict(R=1.0, y=1.24, at=(.04, -.06), lobes=5, lean_to=.30), dict(R=.68, y=.88, at=(-.74, .06), lobes=4, lean_to=.38), dict(R=.52, y=.52, at=(.44, .64), lobes=3, lean_to=.42)])}
# e: the same table, read from afar. Each plate is a shallow dish with broad folds that deepen to its rim (light and shade a swimmer can see from 7 m), its paint one slow run from a deep rose middle to a pale growing rim, and the fingers' own light and dark kept low: at full strength they are noise on a flat slab.
SHAPES["e"] = {**SHAPES["a"], "dish": .15, "folds": .050, "run": True, "whole": True}
RUN = {"rose": ("#a8405f", "#d9667f", "#f2b3ab")}
WAYS = {"rose": ("#943c5c", "#de5e7a", "#f89096"), "calmrose": ("#a2506a", "#a04860", "#b45e70")}
CALM = {"calmrose": .45}      # how much of the light and dark between fingers, floor and stalk is left. For a table seen edge on whose front fingers alone stand in the sun: they read as a string of lamps (garden's lead, 26 Dec)
ARM, FING, UP, H_ = .062, .043, .048, .0064
LEVELS = ((0.0, 56000), (5.0, 18000), (10.0, 5600), (18.0, 1600), (30.0, 500))

def build(shape, way="rose"):
    o = SHAPES[shape]; g = np.random.default_rng(o["seed"]); ts = o["tiers"]
    lo = np.array([min(t["at"][0] - 1.12 * t["R"] for t in ts), -.16, min(t["at"][1] - 1.12 * t["R"] for t in ts)]); hi = np.array([max(t["at"][0] + 1.12 * t["R"] for t in ts), max(t["y"] + (.22 + t["lean_to"]) * t["R"] for t in ts) + .06, max(t["at"][1] + 1.12 * t["R"] for t in ts)])
    S = K.Skin(lo, hi, H_); w = o["stalk"]; fork = np.array([o["lean"][0], o["fork"], o["lean"][1]]); shoots, ages, floors, info = [], [], [], []
    # the stalk: a flared foot of old skeleton, then a waist, then the fork
    S.cone([0, -.12, 0], [fork[0] * .4, .05, fork[2] * .4], w * 1.45, w * 1.05, .05); S.cone([fork[0] * .4, .05, fork[2] * .4], fork, w * 1.05, w * .95, .05)
    for k in range(9): a = 2 * np.pi * (k + g.uniform(-.3, .3)) / 9; q = np.array([np.cos(a), 0, np.sin(a)]); S.cone([0, .06, 0], q * w * g.uniform(1.9, 2.7) + [0, -.085, 0], w * .70, .030, .07)
    for t in ts:
        R = t["R"]; m = np.array([t["at"][0], t["at"][1]]); to = np.array([fork[0], fork[2]]) - m; c = to / (np.linalg.norm(to) + 1e-9) * min(np.linalg.norm(to), .52 * R)      # the limb meets its plate on the stalk's side
        ang = np.arctan2(c[1], c[0]); P, par, edge = HT.net(R, ARM, np.linalg.norm(c) / R, t["lobes"], g); rot = np.array([[np.cos(ang), -np.sin(ang)], [np.sin(ang), np.cos(ang)]]); P = P @ rot.T; e0 = edge; edge = lambda a, e0=e0, ang=ang: e0(a - ang); n = len(P); ph = g.uniform(0, 6.28, 3)
        far = np.zeros(n)
        for i in range(n - 1, 0, -1): far[par[i]] = max(far[par[i]], far[i] + HT.STEP)
        fr = np.array(o["front"]) * t["lean_to"]
        def level(x, z, R=R, c=P[0], ph=ph, y=t["y"], fr=fr, dish=o.get("dish", .085), fold=o.get("folds", 0), nf=t["lobes"] * 2 - 1): d = np.hypot(x - c[0], z - c[1]) / R; a = np.arctan2(z - c[1], x - c[0]); return y - fr[0] * x - fr[1] * z + R * (dish * d ** 1.6 + fold * np.cos(nf * a + 1.1 * np.sin(2 * a + ph[1]) + ph[2]) * np.clip(d, 0, 1.2) ** 1.7 - .10 * np.exp(-(d / .17) ** 2) + .045 * np.sin(2 * a + ph[0]) * d ** 1.5) + .009 * np.sin(4.6 * x / R + ph[1]) * np.cos(3.9 * z / R + ph[2])
        W = lambda p, y, m=m: np.array([p[0] + m[0], y, p[1] + m[1]])
        Y = level(P[:, 0], P[:, 1]); Q = np.c_[P[:, 0] + m[0], Y, P[:, 1] + m[1]]; rad = .0085 + .024 * np.clip(far / 1.0, 0, 1) ** .9      # an arm is as thick as what it carries
        i0, i1, sl = S.box([m[0] - 1.12 * R, Y.min() - .03, m[1] - 1.12 * R], [m[0] + 1.12 * R, Y.max() + .03, m[1] + 1.12 * R], .02); GX, GY, GZ = S.axes(i0, i1); T = cKDTree(P)
        px, pz = GX[:, 0, :] - m[0], GZ[:, 0, :] - m[1]; d2 = T.query(np.c_[px.ravel(), pz.ravel()])[0].reshape(px.shape); top = level(px, pz); r_ = np.clip(np.hypot(px, pz) / R, 0, 1); th = .0105 - .0040 * r_ ** 2      # thinner to the rim
        S.join(sl, np.maximum(abs(GY - (top + .002)[:, None, :]) - th[:, None, :], (d2 - ARM * .60)[:, None, :] if not o.get("whole") else np.minimum(d2 - ARM * .60, R * (np.hypot(px, pz) / edge(np.arctan2(pz, px)) - .90))[:, None, :]).astype(np.float32), .008)
        for i in range(1, n): S.cone(Q[par[i]] - [0, rad[par[i]] * .8, 0], Q[i] - [0, rad[i] * .8 * (far[i] > .03), 0], rad[par[i]], rad[i], .010)
        # the limb and the vault: ribs leave the limb low and flatten out under the plate
        J = W(P[0], level(*P[0]) - .085); lw = w * (.50 + .42 * R / .8); B0 = fork; B1 = fork * .25 + J * .75; B1[1] = fork[1] * .72 + J[1] * .28; E = [(1 - q) ** 2 * B0 + 2 * q * (1 - q) * B1 + q * q * J for q in np.linspace(0, 1, 7)]; rr = np.linspace(w * .90, lw * .62, 7)      # it leaves the stalk outwards and turns up, as living limbs do
        for i in range(6): S.cone(E[i], E[i + 1], rr[i], rr[i + 1], .05)
        for k in range(11):
            a = 2 * np.pi * (k + g.uniform(-.22, .22)) / 11; u = np.array([np.cos(a), np.sin(a)]); reach = min(.34 * R + .05, .85 * R)
            if np.hypot(*(P[0] + u * reach)) > .92 * R: reach *= .45
            L = [J + [0, -.05, 0]] + [W(P[0] + u * reach * s, level(*(P[0] + u * reach * s)) - .020 - .11 * (1 - s) ** 2) for s in (.35, .7, 1.0)]; q = np.linspace(lw * .50, .012, 4)
            for i in range(3): S.cone(L[i], L[i + 1], q[i], q[i + 1], .028)
        # fingers
        pool = P[g.permutation(n)] + g.normal(size=(n, 2)) * .006; pool = np.concatenate([pool, g.uniform(-R, R, (int(24000 * R * R), 2))]); ok = (np.hypot(*pool.T) < edge(np.arctan2(pool[:, 1], pool[:, 0])) - .030) & (T.query(pool)[0] < ARM * .45); grid = {}; F0 = []
        for p in pool[ok]:
            k = tuple((p // FING).astype(int))
            if all(np.hypot(*(p - q)) > FING * .86 for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((k[0] + a, k[1] + b), [])): grid.setdefault(k, []).append(p); F0.append(p)
        for p in F0:
            s = np.hypot(*p) / edge(np.arctan2(p[1], p[0])); h = UP * g.uniform(.55, 1.25) * (1.05 - .45 * s ** 2); u = np.array([p[0] - P[0][0], 0, p[1] - P[0][1]]); u /= np.linalg.norm(u) + 1e-9; d = K.unit(np.array([0, 1, 0]) + u * (.15 + .80 * s ** 2) + g.normal(size=3) * .17)
            shoots.append(np.array([W(p, level(*p)) + d * h * q + [0, .10 * h * q * q, 0] for q in np.linspace(0, 1, 4)])); ages.append(np.linspace(h, 0, 4))
        rim = [i for i in np.flatnonzero(far == 0) if i and np.hypot(*P[i]) > .72 * edge(np.arctan2(P[i, 1], P[i, 0]))]
        for i in rim: d = K.unit((Q[i] - Q[par[i]]) * [1, 0, 1] + [0, .004, 0]); h = g.uniform(.026, .046) * (.62 if o.get("whole") else 1); shoots.append(np.array([Q[i] + d * h * q + [0, .28 * h * q * q, 0] for q in np.linspace(0, 1, 4)])); ages.append(np.linspace(h, 0, 4))
        floors.append((m, R, level, edge)); info.append(dict(fingers=len(F0), rim=len(rim), arms=n))
    for s, a in zip(shoots, ages):
        r = np.interp(a, [0, .05], [.0100, .0135]) * (1.28 if o.get("whole") else 1)
        for i in range(3): S.cone(s[i], s[i + 1], r[i], r[i + 1], .008)
    V, F = S.mesh(); V, F = K.biggest(V, F); V, Wm = K.relax(V, F, 4)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0: F = F[:, ::-1]
    N = K.normals(V, F)
    # which plate a point belongs to, and how far over or under its floor it lies
    up_ = np.full(len(V), -9.0); u01 = np.zeros(len(V))
    for m, R, level, edge in floors:
        x, z = V[:, 0] - m[0], V[:, 2] - m[1]; s = np.hypot(x, z) / edge(np.arctan2(z, x)); d = V[:, 1] - level(x, z); k = (s < 1.12) & (abs(d) < abs(up_)) & (d > -.06); up_[k] = d[k]; u01[k] = s[k]
    stalk = np.clip((-.05 - up_) / .05, 0, 1); c0 = np.array([0, 0, 0]) + fork * np.clip(V[:, 1:2] / fork[1], 0, 1); th = np.arctan2(V[:, 2] - c0[:, 2], V[:, 0] - c0[:, 0])
    V = V + N * (.0060 * np.cos(11 * th + 1.2 * np.sin(V[:, 1] * 13)) * stalk * np.clip(V[:, 1] / .05 + 1, 0, 1))[:, None]; V, Wm = K.relax(V, F, 2); N = K.normals(V, F)      # ridges run up the stalk
    sky = H.open_water(S, V, N, .34); allP = np.concatenate(shoots); de, j = cKDTree(allP).query(V); back = np.concatenate(ages)[j]; new = np.exp(-(back / .0095) ** 1.6) * (de < .022)
    for _ in range(3): sky = .5 * sky + .5 * (Wm @ sky); new = .5 * new + .5 * (Wm @ new)
    heart, live, tip = map(K.srgb, WAYS[way]); stand = np.clip((up_ - .006) / (.75 * UP), 0, 1); on = np.clip((up_ + .004) / .012, 0, 1); a = np.clip((sky - .15) / .50, 0, 1) * (.30 + .30 * on + .40 * stand) * (.86 + .14 * u01)      # the floor between the fingers and the underside keep the dark paint, the fingers the living one
    q = CALM.get(way, 1.0); a = a * q + .55 * (1 - q); C = heart * (1 - a[:, None]) * (.62 + .38 * a[:, None]) + live * a[:, None]; t = (new * np.clip(.35 + sky, 0, 1))[:, None]; t = .8 * q * t; C = C * (1 - t) + tip * t
    if o.get("run"):
        c3 = [K.srgb(h) for h in RUN[way]]; u = np.clip(u01, 0, 1)[:, None]; m1 = np.clip(u / .62, 0, 1); m1 = m1 * m1 * (3 - 2 * m1); m2 = np.clip((u - .66) / .34, 0, 1) ** 1.5; B = c3[0] * (1 - m1) + c3[1] * m1; B = B * (1 - m2) + c3[2] * m2
        relief = np.clip((sky - .15) / .50, 0, 1) * (.35 + .65 * stand); under = np.clip((-up_ - .004) / .02, 0, 1); B = B * (.66 + .34 * relief)[:, None] * (1 - .30 * under)[:, None]; B = B * (1 - .30 * t) + c3[2] * .30 * t; B *= np.minimum(1, .62 / B.max(1))[:, None]; C = (C * 1.5 + np.array([.05, .02, .025])) * stalk[:, None] + B * (1 - stalk[:, None])
    old = np.clip(1 - (V[:, 1] + .02) / .10, 0, 1)[:, None]; C = C * (1 - old) + K.srgb("#8f8276") * (.55 + .45 * sky[:, None]) * old      # the foot is old bare stone
    build.info = info; build.size = np.ptp(V, axis=0).round(2).tolist(); return V, F, N, C, sky, floors

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); V, F, N, C, sky, floors = build(*sw.split("_")); print("TIERS", len(F), build.size, build.info); T = cKDTree(V); np.savez_compressed(os.path.join(out, name + ".npz"), V=V.astype("f4"), F=F.astype("i4"), C=C.astype("f4")); rep = {}
    for l, (at, tris) in enumerate(LEVELS):
        v, f = fast_simplification.simplify(V.astype("f4"), F, target_count=tris, agg=5)[:2]; v = v.astype(float); i = T.query(v, k=3 if l < 2 else 8)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; c = C[i].mean(1); w = np.clip(sky[i[:, 0]] * 1.3, 0, 1) * np.clip(v[:, 1] / .06 - 1, 0, 1); d = max(at, 1.5)
        X.glb(os.path.join(out, name + ("_l%d" % l if l else "") + ".glb"), name, v, f, n, c, [(a, b) for a, b in HE.hulls(V, 12)] if not l else None, *((np.c_[np.full(len(v), H.CUP_GAP * .9), .55 * w], np.c_[np.full(len(v), 1.5), np.zeros(len(v))]) if l < 2 else (None, None)))
        rep["l%d" % l] = dict(start_m=at, tris=len(f), outline=round(X.overlap(X.shape(V, F, d), X.shape(v, f, d)), 3))
    print(json.dumps(rep)); json.dump(rep, open(os.path.join(out, name + ".json"), "w"), indent=1)

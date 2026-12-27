#!/usr/bin/env python3
"""hero_far.py 0.7.0 (hero corals thread, 24 Dec 2026): the far levels of a hero coral, for scenes that stand hundreds of them (the garden: 870 fans).
Cutting a lace or a thicket down by triangle count closes its gaps or tears it. A far level is built again from the coral's own lines instead: each arm or twig is one thin tube with 4 or 3 sides, bent
only where it must be, as wide on average as the round one; the shortest twigs go last, and what is left carries their width. A table is a plate and a pillar a solid, so they are cut down as they are.
Writes <name>_l1 .. _l4.glb (drawn only, no hulls) and prints how well each outline matches the full skin at the distance it starts from.
usage: hero_far.py <out dir> <[table_|fan_|pillar_|plate_|dome_|brain_]shape_way> <name>
"""
import json, os, sys
import numpy as np, fast_simplification
from scipy.spatial import cKDTree
import coral_kit as K, kit_export as X, hero_staghorn as H, hero_table as HT, hero_fan as HF, hero_pillar as HP, hero_plate as HL, hero_dome as HD, hero_brain as HB, coral_wear as CW, thin_sheet as TS

# starts at (m, for a colony drawn at scale 1), sides, bend it may lose (m), share of the total length kept; tables: triangles
TUBES = {"fan": ((3.0, 4, .005, 1.0), (7.0, 3, .010, 1.0), (14.0, 3, .022, 1.0), (24.0, 3, .040, 1.0)), "stag": ((3.5, 6, .003, 1.0), (9.5, 5, .008, 1.0), (14.0, 4, "clubs", 44), (26.0, 3, "clubs", 26)),
         "lib": ((3.5, 5, .004, 1.0), (8.0, 4, .012, 1.0), (16.0, 4, "clubs", 34), (18.0, 3, "clubs", 11))}      # lib = for the reef grower, which stands them by the hundred: the lagoon has 700,000 triangles for its whole reef
COARSE = (1, 1, 2.0, 2.8)      # a far fan is the same crown grown again as a coarser net of thicker twigs: single thin lines at that distance flicker and read as wire, a skin closed by swelling reads as a paddle
TABLE = ((4.0, 6000), (9.0, 1600), (16.0, 450), (22.0, 90))
PILLAR = ((4.0, 8000), (9.0, 2400), (16.0, 700), (24.0, 180))      # for the middle size; the others in proportion to their game piece

TONE = {"stout": (1.06, 1.20, .90, .90), "thin": (1.06, 1.11, .84, .84)}      # paint of a far staghorn, by level: fewer arms shade each other less and fatter ones more, so the same paint jumped by up to 9/255 where one level hands over to the next (measured in the game's light at each switch, 24 Dec)
PLATE = ((4.0, 3600), (9.0, 1100), (16.0, 380), (26.0, 130)); BIG = ((6.0, 22000), (9.0, 5000), (16.0, 1200), (26.0, 300)); WORN = ((6.0, 7000),) + PLATE[1:]      # BIG = the garden's own (kf_), which stand at up to 2.4 times their size (27 Dec, thin_sheet.py)
#      # a worn plate: with 3,600 triangles its dead patch lost rim and depth and lay there like a stain (garden, 24 Dec)
BRAIN = ((4.0, 5000), (7.5, 1800), (13.0, 500), (20.0, 80))      # its ridges are its form and thinner than a dome's heads: they stay longer
DOME = ((2.4, 4000), (4.5, 1200), (9.5, 420), (15.0, 80))      # its heads are its form: they stay as long as they are 2 pixels deep

def bends(P, tol):      # Douglas-Peucker: the points a line can't do without
    keep = {0, len(P) - 1}; todo = [(0, len(P) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2: continue
        d = P[b] - P[a]; q = P[a + 1:b] - P[a]; t = np.clip(q @ d / (d @ d + 1e-12), 0, 1); e = np.linalg.norm(q - t[:, None] * d, axis=1); k = int(e.argmax())
        if e[k] > tol: k += a + 1; keep.add(k); todo += [(a, k), (k, b)]
    return sorted(keep)

def clubs(lines, n, sides, wide):      # a far thicket: the main arms and the ends that stand farthest apart, each one straight arm with a round end. Spikes and thin tubes read as needles there (24 Dec, calm garden)
    E = np.array([P[-1] for P, _ in lines]); L = np.array([np.linalg.norm(P[-1] - P[0]) for P, _ in lines]); pick = [int(L.argmax())]; d = np.linalg.norm(E - E[pick[0]], axis=1)
    while len(pick) < min(n, len(lines)): i = int((d * (.5 + L / L.max())).argmax()); pick.append(i); d = np.minimum(d, np.linalg.norm(E - E[i], axis=1)); d[pick] = -1
    V, F, N, at, m = [], [], [], [], 0; w = 2 * np.pi * np.arange(sides) / sides; j = np.arange(sides); j2 = (j + 1) % sides
    for i in pick:
        P, r = lines[i]; d_ = K.unit(P[-1] - P[0]); u = K.unit(np.cross(d_, [.31, .2, .93])); v = np.cross(d_, u); q = np.cos(w)[:, None] * u + np.sin(w)[:, None] * v; R = np.array([r[0], r[-1] * 1.12]) * wide; l = np.linalg.norm(P[-1] - P[0]); e = P[-1] - d_ * min(R[1] * .5, .4 * l)
        V += [P[0] + q * R[0], e + q * R[1], (P[-1] + d_ * R[1] * .55)[None]]; N += [q, q + .35 * d_, d_[None]]; at += [P[0]] * sides + [e + (P[-1] - e) * .4] * sides + [P[-1]]; a = m; b = m + sides; F += [np.c_[a + j, a + j2, b + j2], np.c_[a + j, b + j2, b + j], np.c_[b + j, b + j2, np.full(sides, b + sides)]]; m += 2 * sides + 1
    N = np.concatenate(N); return np.concatenate(V), np.concatenate(F), N / np.linalg.norm(N, axis=1)[:, None], np.array(at)      # at: where on its own arm each point takes its paint

def plate(V, n=14):      # a table's last level: its own rim in n steps, a shallow top and underside, and the stem as one tapering block
    top = V[:, 1].max(); up = V[V[:, 1] > top * .72]; c = up[:, [0, 2]].mean(0); a = np.arctan2(up[:, 2] - c[1], up[:, 0] - c[0]); r = np.hypot(up[:, 0] - c[0], up[:, 2] - c[1]); w = 2 * np.pi * np.arange(n) / n
    k = [np.abs((a - q + np.pi) % (2 * np.pi) - np.pi) < np.pi / n for q in w]; R = np.array([np.percentile(r[m], 97) for m in k]); y = np.array([up[m][r[m] > .8 * r[m].max(), 1].mean() for m in k]); rim = np.c_[c[0] + R * np.cos(w), y, c[1] + R * np.sin(w)]
    mid = V[(V[:, 1] > top * .3) & (V[:, 1] < top * .5)]; m = mid.mean(0); rs = np.hypot(*(mid - m)[:, [0, 2]].T).mean(); foot = V[(V[:, 1] > 0) & (V[:, 1] < .03)]; f0 = foot.mean(0); rf = np.hypot(*(foot - f0)[:, [0, 2]].T).mean(); g = 2 * np.pi * np.arange(5) / 5; o = np.c_[np.cos(g), np.zeros(5), np.sin(g)]
    P = np.concatenate([rim, [[c[0], top * .93, c[1]]], rim - [0, .012, 0], [[m[0], top * .70, m[2]]], [f0[0], -.02, f0[2]] + o * rf * 1.2, [m[0], top * .74, m[2]] + o * rs * 1.3]); j = np.arange(n); j2 = (j + 1) % n; b = 2 * n + 2; h = np.arange(5); h2 = (h + 1) % 5; d = np.c_[np.cos(w), np.full(n, 1.2), np.sin(w)]
    F = np.concatenate([np.c_[j2, j, np.full(n, n)], np.c_[n + 1 + j, n + 1 + j2, np.full(n, 2 * n + 1)], np.c_[j, j2, n + 1 + j2], np.c_[j, n + 1 + j2, n + 1 + j], np.c_[b + h2, b + h, b + 5 + h], np.c_[b + h2, b + 5 + h, b + 5 + h2]]); N = np.concatenate([d, [[0, 1, 0]], d * [1, -.6, 1], [[0, -1, 0]], o, o]); return P, F, N / np.linalg.norm(N, axis=1)[:, None]

def bands(lines, tol):      # twigs of a sheet from 7 m on: a flat band front and back in the sheet, its edges' normals turned outward so it still shades round. Four triangles a step, a tube has six and a cap
    A = np.concatenate([P for P, _ in lines]); T = cKDTree(A); V, F, N, m = [], [], [], 0
    for P, r in lines:
        k = bends(P, tol); P, r = P[k], r[k] * 1.08; d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-12; near = A[T.query(P[len(P) // 2], k=min(60, len(A)))[1]]; z = np.linalg.svd(near - near.mean(0), full_matrices=False)[2][2]; s = np.cross(d, z); s /= np.linalg.norm(s, axis=1)[:, None] + 1e-12; j = np.arange(len(P) - 1)
        for q in (1, -1):
            o = q * z; V.append(np.c_[P - s * r[:, None] + o * r[:, None] * .3, P + s * r[:, None] + o * r[:, None] * .3].reshape(-1, 3)); N.append(np.c_[o - .8 * s, o + .8 * s].reshape(-1, 3)); a = m + 2 * j; f = np.r_[np.c_[a, a + 1, a + 3], np.c_[a, a + 3, a + 2]]; w = V[-1][f - m]
            if (np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]) @ o).sum() < 0: f = f[:, ::-1]
            F.append(f); m += 2 * len(P)
    N = np.concatenate(N); return np.concatenate(V), np.concatenate(F), N / np.linalg.norm(N, axis=1)[:, None]

def tubes(lines, sides, tol, share, knob=0):      # knob: the last ring stands this much wider just behind the end, so the end is round and not a point
    L = np.array([np.linalg.norm(np.diff(P, axis=0), axis=1).sum() for P, _ in lines]); o = np.argsort(-L); n = int(np.searchsorted(np.cumsum(L[o]), share * L.sum() - 1e-6)) + 1; wide = np.pi / (sides * np.sin(np.pi / sides)) * (1 / share) ** .5; V, F, N, m = [], [], [], 0
    for P, r in (lines[i] for i in o[:n]):
        k = bends(P, tol); P, r = P[k], r[k] * wide
        if knob: r[-1] *= knob; P = P.copy(); P[-1] -= K.unit(P[-1] - P[-2]) * min(r[-1] * .4, .3 * np.linalg.norm(P[-1] - P[-2]))
        dome = bool(knob) and sides > 5      # near the eye the end gets one ring more, or it looks cut like a crystal
        if dome: b = K.unit(P[-1] - P[-2]) * r[-1]; k = [.42, .76]; P = np.r_[P, [P[-1] + b * x for x in k]]; r = np.r_[r, [r[-1] * (1 - x * x) ** .5 for x in k]]
        d = np.gradient(P, axis=0); d /= np.linalg.norm(d, axis=1)[:, None] + 1e-12; u = K.unit(np.cross(d[0], [.31, .2, .93]))
        for i in range(len(P)):      # one ring per kept point, turned with the line so it never twists; the end closes to a blunt point
            u = K.unit(u - d[i] * (u @ d[i])); v = np.cross(d[i], u); w = 2 * np.pi * np.arange(sides) / sides; q = np.cos(w)[:, None] * u + np.sin(w)[:, None] * v; V.append(P[i] + q * r[i]); x = k[i - len(P) + len(k)] if dome and i >= len(P) - len(k) else 0; N.append(q * (1 - x * x) ** .5 + x * d[i])
            if i: a = m + (i - 1) * sides; b = a + sides; j = np.arange(sides); j2 = (j + 1) % sides; F += [np.c_[a + j, a + j2, b + j2], np.c_[a + j, b + j2, b + j]]
        m += len(P) * sides; V.append((P[-1] + d[-1] * r[-1] * (.37 if dome else .5 if knob else .8))[None]); N.append(d[-1][None]); j = np.arange(sides); F.append(np.c_[m - sides + j, m - sides + (j + 1) % sides, np.full(sides, m)]); m += 1
    return np.concatenate(V), np.concatenate(F), np.concatenate(N)

def under(v, f, V, N, slack=-.001, wide=.06, most=.013):
    """A plate's coarse level lies under its fine skin. The coarse one throws the near one's sun shadow (reef_cell.gd _light_copy), and wherever its few big triangles stood above the folded sheet they
    shaded it: small black spots that looked like holes (25 Dec)."""
    v = v.astype(float).copy(); Q = V[N[:, 1] > .35]; y0 = v[:, 1].copy()
    for _ in range(6):
        t = v[f]; up = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])[:, 1]; k = np.where(up > 1e-9)[0]; drop = np.zeros(len(v)); T = cKDTree(Q[:, [0, 2]]); c = t[k][:, :, [0, 2]].mean(1); r = np.linalg.norm(t[k][:, :, [0, 2]] - c[:, None], axis=2).max(1)
        for j, l in zip(k, T.query_ball_point(c, r)):
            if not l: continue
            a, b, c_ = t[j]; p = Q[l]; d = (b[2] - c_[2]) * (a[0] - c_[0]) + (c_[0] - b[0]) * (a[2] - c_[2])
            x = ((b[2] - c_[2]) * (p[:, 0] - c_[0]) + (c_[0] - b[0]) * (p[:, 2] - c_[2])) / d; y = ((c_[2] - a[2]) * (p[:, 0] - c_[0]) + (a[0] - c_[0]) * (p[:, 2] - c_[2])) / d; w = np.c_[x, y, 1 - x - y]
            e = w @ t[j][:, 1] - p[:, 1] + slack; m = (w > -.02).all(1) & (np.abs(e) < .025) & (e > 5e-4)
            if m.any(): i = np.argmax(np.where(m, e, 0)); g = e[i] * w[i].clip(0) / (w[i].clip(0) ** 2).sum(); drop[f[j]] = np.maximum(drop[f[j]], np.minimum(g, 1.5 * e[i]))
        if drop.max() < 5e-4: break
        top = drop > 0; near, i = cKDTree(v[top]).query(v[~top], distance_upper_bound=wide); q = np.where(~top)[0]; ok = np.isfinite(near); drop[q[ok]] = drop[np.where(top)[0][i[ok]]]; v[:, 1] = np.maximum(v[:, 1] - drop, y0 - most)      # its underside goes down with it, so the two never cross
    return v

if __name__ == "__main__":
    out, sw, name = sys.argv[1:4]; os.makedirs(out, exist_ok=True); kind = sw.split("_")[0] if sw.startswith(("table_", "fan_", "pillar_", "plate_", "dome_", "brain_")) else "stag"; B = {"table": HT, "fan": HF, "pillar": HP, "plate": HL, "dome": HD, "brain": HB, "stag": H}[kind]; z = B.build(*sw.split("_")[kind != "stag":]); V, G, N, C = z["V"], z["F"], z["N"], z["C"]; z = CW.for_grower(z, B.build.seat) if name.startswith("hero_") and "." in sw else z; C = z["C"]; C = np.c_[C, z["ramp"]] if name.startswith("hero_") else C; T = cKDTree(V); row = {}
    for lv in range(4):
        if kind == "table" and lv == 3: at = TABLE[lv][0]; v, f, n = plate(V); i = T.query(v, k=60)[1]
        elif kind in ("table", "pillar", "plate", "dome", "brain"): at, tris = dict(table=TABLE, pillar=PILLAR, plate=BIG if name.startswith("kf_") else WORN if "." in sw else PLATE, dome=DOME, brain=BRAIN)[kind][lv]; tris = tris if kind != "pillar" else int(tris * HP.TRIS[sw.split("_")[1]] / 16000); v, f = TS.even(V, G, N, tris, TS.seen(V, G, N)) if kind == "plate" and tris > 4000 else fast_simplification.simplify(V.astype("f4"), G, target_count=tris, agg=6)[:2]; i = T.query(v, k=4)[1]; n = N[i].mean(1); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
        else:
            at, sides, tol, share = TUBES["lib" if kind == "stag" and name.startswith("hero_") and "." in sw else kind][lv]; up = B.build.seat; hs = V @ up; foot = V[(hs > -.02) & (hs < .012)]; R = np.percentile(np.linalg.norm(foot - np.outer(foot @ up, up), axis=1), 60); lines = B.build.skel + [(np.array([-.03, .004, .05])[:, None] * up, np.array([R * 1.05, R * .85, R * .38]))]; 
            if kind == "fan":      # the skin's soft joins make its twigs thicker than their lines: same coral on the screen
                if COARSE[lv] > 1: lines = B.build(*sw.split("_")[1:3], *(sw.split("_")[3:] or ["t0"]), coarse=COARSE[lv]) + lines[-1:]
                full = sum(m.sum() for m in X.shape(V, G, at)); g = 1.2; r0 = HF.SHAPES[sw.split("_")[1].split(".")[0]]["tw"]
                thin = [lv == 1 and r.max() < 1.7 * r0 for _, r in lines[:-1]] + [False]
                for _ in range(4):
                    L = [(P, r * g) for P, r in lines[:-1]] + lines[-1:]; v, f, n = tubes([q for q, t in zip(L, thin) if not t], sides, tol, share)
                    if any(thin): v2, f2, n2 = bands([q for q, t in zip(L, thin) if t], tol); v, f, n = np.r_[v, v2], np.r_[f, f2 + len(v)], np.r_[n, n2]
                    g *= full / sum(m.sum() for m in X.shape(v, f, at))
            elif tol != "clubs":
                g = 1.1; full = sum(m.sum() for m in X.shape(V, G, at))      # its arms melt together where they meet, so they are thicker than their lines (24 Dec: without this a carpet of them read as wire from 5 m)
                for _ in range(3): v, f, n = tubes([(P, r * g) for P, r in lines[:-1]] + lines[-1:], sides, tol, share, 1.25); g *= full / sum(m.sum() for m in X.shape(v, f, at))
            else:
                wide = 1.3; full = sum(m.sum() for m in X.shape(V, G, at))      # as much coral on the screen as the full skin: widen until the outlines hold the same area
                for _ in range(5): v, f, n, wear = clubs(lines[:-1], share, sides, wide); wide = min(wide * full / sum(m.sum() for m in X.shape(v, f, at)), 3.2)
                v2, f2, n2 = tubes(lines[-1:], sides, .02, 1.0); v, f, n = np.r_[v, v2], np.r_[f, f2 + len(v)], np.r_[n, n2]; wear = np.r_[wear, v2]
            i = T.query(wear if tol == "clubs" else v, k=16 if tol == "clubs" else 6 if kind != "fan" or lv < 2 else 60)[1]      # a coarse net wears the mean of the twigs round it
        if kind == "plate" and lv > 0: v = under(v, f, V, N)
        paint = C[i].mean(1)
        if kind == "stag" and not name.startswith("hero_"): paint = np.clip(paint * TONE["stout" if "free" in H.SHAPES[sw.split("_")[0].split(".")[0]] else "thin"][lv], 0, 1)      # hero_*: the grower paints, its ramp stays
        near = kind == "dome" and lv == 0; o = X.overlap(X.shape(V, G, at), X.shape(v.astype(float), f, at)); row["l%d" % (lv + 1)] = dict(tris=len(f), start_m=at, outline=round(float(o), 3)); X.glb(os.path.join(out, "%s_l%d.glb" % (name, lv + 1)), "%s_l%d" % (name, lv + 1), v, f, n, paint, None, np.c_[np.full(len(v), .014 if near else H.CUP_GAP), .5 * np.clip(z["sky"][T.query(v)[1]], 0, 1) if near else np.zeros(len(v))], np.c_[np.full(len(v), 2.4 if near else 1.5), np.zeros(len(v))])
    print(name, json.dumps(row)); json.dump(row, open(os.path.join(out, name + "_far.json"), "w"), indent=1)

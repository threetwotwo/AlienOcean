#!/usr/bin/env python3
"""garden_reef.py 0.1.0 (reef thread, 22 Dec 2026): grows a dense reef garden on the ground the game draws. In: a reef-skin file (reef_skin_dress.gd --game 1) and the coral kit library;
out: reef-cells/1 rows for build_cells.gd. It replaces the settlement run of surfgrow.js for the lagoon: that one thinned single corals by a cover cap, this one lays FAMILIES, as the garden key
frame does (plans/look/dream_dec22/README.md): one big leader where the light is best, many followers of its own kind that touch it and shrink outward, a few unlike small ones at its foot,
then small ones into the gaps that are left. Every kind picks its ground by slope and light; a family wears one tone; quiet faces stay bare on purpose.
Row: [kind, x, y, z, nx, ny, nz, r, 1, 0, 1, 1, 1, tone number (kit/coral_kit.py TONES, from 1), light]. Frame as grow_cells.js: x = godot x, y = -godot z, z = godot y - surface.
usage: garden_reef.py <skin.json> <library.json> <out.json> [key=value ...]      (keys: see OPT)
"""
import json, os, sys
import numpy as np, trimesh
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit"))
OPT = dict(seed=7, per_m2=32., gap=.8, bare=.06, thin_from=9., thin_to=30., thin_lo=.25, cx=21., cy=-19., top=.10, big=1.0, skip="arch")
# kind: slope it takes (nz from, to), sky it needs (from, to), leader width (m), followers (n), their size against the leader (near it, at the edge), weight, tones and how often
K = {"table": dict(nz=(.6, 1), sky=(.45, 1), D=(.75, 1.35), n=(4, 8), kid=(.68, .38), w=1.2, tone=dict(sea=1, lilac=1, ochre=.8, rose=.5)),
     "staghorn": dict(nz=(.45, 1), sky=(.4, 1), D=(.65, 1.25), n=(8, 15), kid=(.68, .34), w=1.3, tone=dict(cream=1.3, lilac=1, ochre=.5)),
     "leather": dict(nz=(.05, 1), sky=(.25, 1), D=(.5, .95), n=(10, 20), kid=(.74, .36), w=1.7, tone=dict(rose=1.4, teal=1, orange=.7, sage=.6)),
     "finger": dict(nz=(.4, 1), sky=(.35, 1), D=(.4, .75), n=(5, 11), kid=(.62, .34), w=.7, tone=dict(lilac=.8, sage=1, rose=.6)),
     "wall_plates": dict(nz=(-.2, .7), sky=(.15, .8), D=(.5, 1.05), n=(6, 12), kid=(.70, .38), w=1.2, tone=dict(ochre=1, lilac=.8, orange=.7)),
     "brain": dict(nz=(.5, 1), sky=(.3, 1), D=(.38, .78), n=(2, 5), kid=(.58, .34), w=.6, tone=dict(ochre=1, orange=.4, moss=.4)),
     "boulder": dict(nz=(.45, 1), sky=(.2, 1), D=(.4, .85), n=(2, 5), kid=(.52, .30), w=.4, tone=dict(sage=1, moss=.5)),
     "fan": dict(nz=(-.75, .35), sky=(.05, .75), D=(.5, 1.1), n=(3, 8), kid=(.70, .36), w=.8, tone=dict(wine=1.3, orange=1)),
     "tubes": dict(nz=(.0, 1), sky=(.05, .75), D=(.32, .6), n=(4, 10), kid=(.72, .42), w=.8, tone=dict(lilac=1.3, ochre=.8, orange=.4)),
     "soft_tree": dict(nz=(-.9, .8), sky=(.03, .7), D=(.35, .7), n=(9, 18), kid=(.78, .42), w=1.0, tone=dict(rose=1.3, wine=.8, orange=.7, lilac=.5))}
GUEST = {"leather": 1.4, "brain": .8, "boulder": .7, "soft_tree": .5, "tubes": .5, "wall_plates": .8}      # small ones that move in at a leader's foot and into gaps
TONES = ["cream", "teal", "orange", "lilac", "sage", "ochre", "rose", "moss", "sea", "wine"]; DRAW = 2.34

def field(P, scale, rng):      # smooth random field, about -1..1
    f = np.zeros(len(P))
    for _ in range(9): k = rng.normal(size=3); k *= 2 * np.pi / scale / np.linalg.norm(k) * rng.uniform(.6, 1.3); f += np.cos(P @ k + rng.uniform(0, 6.28))
    return f / 2.6

def main(skin, libp, out, **kw):
    o = {**OPT, **kw}; rng = np.random.default_rng(int(o["seed"])); d = json.load(open(skin)); lib = json.load(open(libp)); V = np.array(d["pos"], float).reshape(-1, 3); I = np.array(d["idx"], int).reshape(-1, 3); a, b = d["rock_from"], d.get("floor_from", len(I))
    mesh = trimesh.Trimesh(V, I, process=False); ray = trimesh.ray.ray_pyembree.RayMeshIntersector(mesh, scale_to_box=False) if hasattr(trimesh.ray, "ray_pyembree") else mesh.ray
    T = V[I[a:b]]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(n, axis=1) / 2; ok = A > 1e-9; piece = np.array(d["tri_piece"])[ok]; T, n, A = T[ok], n[ok] / (2 * A[ok])[:, None], A[ok]
    N = int(A.sum() * 170); i = rng.choice(len(T), N, p=A / A.sum()); w = rng.dirichlet((1, 1, 1), N); P = (T[i] * w[..., None]).sum(1); nn = n[i]; pc = piece[i]
    def hit(O, D_):      # distance to the first face along D_, inf = open water
        t = np.full(len(O), np.inf); loc, ir, _ = ray.intersects_location(O, D_, multiple_hits=False); t[ir] = np.linalg.norm(loc - O[ir], axis=1); return t
    flip = np.zeros(len(P), bool); free = hit(P + nn * .004, nn); up = np.tile([0., 0, 1], (len(P), 1)); back = np.zeros(len(P), bool)
    # living rock: not under the sand, not inside or pressed against another piece, under low water, not a hand-placed coral's seat
    loc, ir, it = ray.intersects_location(P + nn * .004, up, multiple_hits=False); fn = mesh.face_normals[it]; hid = np.zeros(len(P), bool); hid[ir] = (fn[:, 2] > 0)      # the first thing above shows its TOP from below: we are inside or buried
    keep = ~hid & ~np.isin(pc, [m for m, q in enumerate(d["pieces"]) if o["skip"] and o["skip"] in str(q)]) & (free > .16) & (P[:, 2] < -o["top"] - .05)
    for k in d.get("keep_free", []): keep &= np.linalg.norm(P - k[:3], axis=1) > k[3] + .02
    P, nn, free, pc = P[keep], nn[keep], free[keep], pc[keep]; q = (np.arange(20) + .5) / 20; ph = np.arange(20) * 2.39996; r = np.sqrt(q); H = np.c_[r * np.cos(ph), r * np.sin(ph), np.sqrt(1 - q)]
    t1 = np.cross(nn, np.where(abs(nn[:, 2:3]) < .9, [[0, 0, 1.]], [[1., 0, 0]])); t1 /= np.linalg.norm(t1, axis=1)[:, None]; t2 = np.cross(nn, t1); sky = np.zeros(len(P))
    for h in H: D_ = t1 * h[0] + t2 * h[1] + nn * h[2]; sky += (hit(P + nn * .02, D_) > 2.5) * np.where(D_[:, 2] > 0, 1, .3) / 20
    # how far the rock falls away under a foot of radius f: worst of 8 rim points, along the seat normal
    F = np.array([.02, .04, .07, .11, .16, .22]); gap = np.zeros((len(P), len(F)))
    for j, f in enumerate(F):
        for t in np.arange(8) * np.pi / 4: O = P + (t1 * np.cos(t) + t2 * np.sin(t)) * f + nn * (f + .05); g = hit(O, -nn) - (f + .05); gap[:, j] = np.maximum(gap[:, j], np.where(np.isfinite(g), g, 9))
    area = len(P) / N * A.sum(); dist = np.hypot(P[:, 0] - o["cx"], P[:, 1] - o["cy"]); th = 1 + (o["thin_lo"] - 1) * np.clip((dist - o["thin_from"]) / (o["thin_to"] - o["thin_from"]), 0, 1); quiet = field(P, 1.5, rng); qk = np.quantile(quiet, o["bare"]); living = nn[:, 2] > -.3; want = float((th * living).sum() / N * A.sum() * o["per_m2"])
    print("living rock %.0f m2 (%.0f of it not underside), want %d colonies" % (area, area * living.mean(), want), flush=True)
    cell = .35; grid = {}; rows = []; X = []; R = []; fam = []; key = lambda p: tuple(np.floor(p / cell).astype(int)); feet = lib["feet"]; names = list(K)
    def fits(p, r, k):
        m = int(np.ceil((r + .7) / cell)); c = key(p); near = [j for x in range(-m, m + 1) for y in range(-m, m + 1) for z in range(-m, m + 1) for j in grid.get((c[0] + x, c[1] + y, c[2] + z), ())]
        if not near: return True
        q = np.array(X)[near] if False else np.array([X[j] for j in near]); s = np.array([R[j] for j in near]); return bool((np.linalg.norm(q - p, axis=1) > (s + r) * k).all())
    def put(j, kind, D, tone, light, k=.55):
        ft = feet[kind]; f = ft[0] * D; g = np.interp(f, F, gap[j]); cap = 1.6 * free[j]
        if g > ft[1] * D * .85 or D > cap or P[j, 2] + D * .62 * max(nn[j, 2], .35) > -o["top"] or not fits(P[j], D / 2, k): return False
        X.append(P[j]); R.append(D / 2); grid.setdefault(key(P[j]), []).append(len(X) - 1); rows.append([kind, *np.round(P[j] , 4).tolist(), *np.round(nn[j], 4).tolist(), round(D / DRAW, 4), 1, 0, 1, 1, 1, TONES.index(tone) + 1, round(light, 3)]); return True
    pick = lambda q: list(q)[rng.choice(len(q), p=np.array(list(q.values()), float) / sum(q.values()))]; tr = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(P)
    # families: the best-lit open places first
    used = {}      # how much of the reef each tone has: no colour owns the view
    order = np.argsort(-(sky * .6 + .5 * rng.random(len(P)) + .15 * (nn[:, 2] > .5)))
    for j in order:
        if quiet[j] < qk: continue
        g = o["gap"] * rng.uniform(.75, 1.3) / th[j] ** .5; c = [f for f in fam if np.linalg.norm(f[0] - P[j]) < 2.6 * g]
        if any(np.linalg.norm(f[0] - P[j]) < g for f in c): continue
        w = np.array([K[k]["w"] * (K[k]["nz"][0] <= nn[j, 2] <= K[k]["nz"][1]) * (K[k]["sky"][0] <= sky[j] <= K[k]["sky"][1]) * (.12 if any(f[1] == k for f in c) else 1) for k in names])
        if w.sum() <= 0: continue
        kind = names[rng.choice(len(names), p=w / w.sum())]; k = K[kind]; tn = {t: v * (.08 if any(f[2] == t for f in c) else 1) / (1 + 12 * used.get(t, 0) / (1 + sum(used.values()))) ** 2 for t, v in k["tone"].items()}; tone = pick(tn); D = 0
        for s in (1, .8, .62, .5):
            D = rng.uniform(*k["D"]) * s * o["big"]
            if put(j, kind, D, tone, rng.uniform(.94, 1.08), .62): break
        else: continue
        used[tone] = used.get(tone, 0) + D * D; fam.append((P[j], kind, tone)); reach = D * .5 + .30 + .75 * D; J = np.array(tr.query_ball_point(P[j], reach)); J = J[(nn[J] @ nn[j] > .1) & (nn[J, 2] >= k["nz"][0] - .2) & (quiet[J] > qk - .15)]; rng.shuffle(J); J = J[:700]; e = np.linalg.norm(P[J] - P[j], axis=1); J = J[np.argsort(e * rng.uniform(.8, 1.25, len(J)))]; m = 0; n_ = int(rng.integers(*k["n"]) * min(1, .5 + .5 * th[j]))
        for q in J:
            if m >= n_: break
            u = min(np.linalg.norm(P[q] - P[j]) / reach, 1); m += put(q, kind, max(.09, D * (k["kid"][0] + (k["kid"][1] - k["kid"][0]) * u) * rng.uniform(.75, 1.2)), tone, rng.uniform(.9, 1.12), .50)
        gk = pick({a_: v for a_, v in GUEST.items() if a_ != kind}); gt = pick(K[gk]["tone"]); m = 0
        for q in J[:260]:
            if m >= 4: break
            if K[gk]["nz"][0] <= nn[q, 2] <= K[gk]["nz"][1]: m += put(q, gk, rng.uniform(.13, .32), gt, rng.uniform(.9, 1.1), .52)
    n1 = len(rows)
    # gaps: the widest first, each by what fits it, of the nearest family's kind or a guest, until the number is there
    KD = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree; ft = KD(np.array([f[0] for f in fam])); fi = ft.query(P)[1]; lone = (quiet >= qk) & (rng.random(len(P)) < th ** 1.5)
    for turn in range(6):
        t = KD(np.array(X)); dd, ii = t.query(P, k=6); clear = (dd - np.array(R)[ii]).min(1); order = np.argsort(-clear * (.6 + .4 * th) * rng.uniform(.8, 1.2, len(P))); n0 = len(rows)
        for j in order[:int((clear > .03).sum())]:
            if len(rows) >= want: break
            if not lone[j]: continue
            f = fam[fi[j]]; kind = f[1]; tone = f[2]
            if rng.random() < .4 or not K[kind]["nz"][0] - .1 <= nn[j, 2] <= K[kind]["nz"][1]:
                c = {a_: v for a_, v in GUEST.items() if K[a_]["nz"][0] <= nn[j, 2] <= K[a_]["nz"][1]}
                if not c: continue
                kind = pick(c); tone = list(K[kind]["tone"])[(fi[j] + turn) % len(K[kind]["tone"])]
            D = float(np.clip(clear[j] * 2.1, .10, .50)) * rng.uniform(.65, 1)
            put(j, kind, D, tone, rng.uniform(.92, 1.1), .52) or put(j, kind, max(.09, D * .55), tone, rng.uniform(.92, 1.1), .52)
        if len(rows) >= want or len(rows) - n0 < 20: break
    D = 2 * np.array(R); cl = ((0, .12), (.12, .25), (.25, .5), (.5, 1), (1, 9)); W = P[living]; cov = np.zeros(len(W), bool); wt = __import__("scipy.spatial", fromlist=["cKDTree"]).cKDTree(W)
    for p, r_ in zip(X, R): cov[wt.query_ball_point(p, r_ * .8)] = True
    core = dist < o["thin_from"]; cc = np.hypot(np.array(X)[:, 0] - o["cx"], np.array(X)[:, 1] - o["cy"]) < o["thin_from"]; ca = (core & living).sum() / N * A.sum()
    rep = {"families": len(fam), "colonies": len(rows), "of_families": n1, "core_m2": round(float(ca)), "core_per_m2": round(float(cc.sum() / ca), 1), "core_by_width": {"%g-%g" % c: round(float(((D >= c[0]) & (D < c[1]) & cc).sum() / ca), 2) for c in cl}, "core_bare": round(float(1 - cov[core[living]].mean()), 3), "bare": round(float(1 - cov.mean()), 3), "tones": {t: round(float(sum((DRAW * r[7]) ** 2 for r in rows if r[13] == i + 1) / sum((DRAW * r[7]) ** 2 for r in rows)), 2) for i, t in enumerate(TONES)}, "kinds": {k: sum(r[0] == k for r in rows) for k in names}}
    print(json.dumps(rep)); cells = {}
    for r in rows: cells.setdefault("%d,%d" % (np.floor(r[1] / d["cell"]), np.floor(-r[2] / d["cell"])), []).append(r)
    json.dump({"format": "reef-cells/1", "preset": "garden", "frame": "x = godot x, y = -godot z, z = godot y - surface_y", "surface_y": d["surface_y"], "cell": d["cell"], "grower": "tools/reef/garden_reef.py 0.1.0", "options": o, "report": rep, "fields": ["k", "x", "y", "z", "nx", "ny", "nz", "r", "val", "desat", "R", "G", "B", "tone", "light"], "cells": cells}, open(out, "w"))

if __name__ == "__main__": main(*sys.argv[1:4], **{k: v if k == "skip" else float(v) for k, v in (a.split("=") for a in sys.argv[4:])})

#!/usr/bin/env python3
"""root_on.py 0.5.0 (28 Dec: --whole also turns a leaf coral away from what stands up through it; big corals thread, clear() by the garden picture thread, 27 Dec 2026): every coral of a place that stands on sand (rooted.py) goes onto rock near it, or is named so that it gets rock or leaves.
Run it as the LAST step of a layout, after the stones and ledges stand: a coral slides to the nearest free place on a stone's face where its own foot fits (a wide one from up to .4 of its width), keeps its size, its turn and its light, and leans as corals on a slope do.
usage: root_on.py scene.json --out new.json [--reach .6] [--drop] [--clear .9] [--whole plate_w]      in engine/godot; --clear: what is rooted but still lies on bare sand beside its stone slides up it, at most so many metres; --drop: what finds no rock within reach leaves the place (else it stays and is listed); --whole KIND: leaf corals whose leaves the stone cuts through (loose slivers lie on the rock) lean along with it, turn and rise until each leaf seen hangs on its crown"""
import argparse, json, os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
import rooted as R
from through import crossings, mesh as through_mesh
g = R.g

def faces(s, sand):      # places on the stones a coral may take: over the sand, not under an overhang; with the way out of the stone, smoothed over a hand's width
    P, N = [], []; r = np.random.default_rng(1)
    for q in s["stones"]:
        m = np.array(q["at"]).reshape(3, 4); V, F = g.read_glb(os.path.join(g.PIECES, q["piece"] + ".glb"))[:2]; V = V.astype(float) @ m[:, :3].T + m[:, 3]; T = V[np.array(F).reshape(-1, 3)]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1); n = g.norm(n)
        if np.einsum("ij,ij->i", T.mean(1) - V.mean(0), n) @ a < 0: n = -n
        i = r.choice(len(T), int(a.sum() / 2 / .07 ** 2), p=a / a.sum()); w = r.dirichlet([1, 1, 1], len(i)); X = (T[i] * w[:, :, None]).sum(1); k = X[:, 2] > sand(X) + .01; P.append(X[k]); N.append(n[i][k])
    P, N = np.concatenate(P), np.concatenate(N); t = cKDTree(P); N = g.norm(np.array([N[j].mean(0) for j in t.query_ball_point(P, .15)])); k = N[:, 2] > .05; return P[k], N[k]

def fit(s, sand, d, way, loose):
    """lays a ledge under the corals that stand round it on sand instead of pulling them onto it: tries places up to d["fit"] m from "at" and every 15 degrees (or within "turn_by" of "turn"), and takes the one that carries
    the most coral where it stands now, leaves the least bare top, and shows its high broken side (+X) to her way. d gets the "at" and "turn" found; loose = rows of rooted.check, those it carries come off that list."""
    V, F = g.read_glb(os.path.join(g.PIECES, d["piece"] + ".glb"))[:2]; T = (V.astype(float) * d.get("scale", 1.0))[np.array(F).reshape(-1, 3)]; w = np.random.default_rng(0).dirichlet([1, 1, 1], (len(T), 6)); X = np.einsum("tkc,tcj->tkj", w, T).reshape(-1, 3); X[:, 2] -= d.get("sink", 0)
    c = .06; half = np.abs(X[:, :2]).max() + 2 * c; n = int(2 * half / c) + 1; top = np.full((n, n), -9.0); ij = ((X[:, :2] + half) / c).astype(int); np.maximum.at(top, (ij[:, 0], ij[:, 1]), X[:, 2]); up = np.argwhere(top > .03) * c - half + c / 2; up = up[::4]
    at0 = np.array(d["at"], float); rows = [r for r in loose if np.hypot(*(np.array(r["at"][:2]) - at0)) < d.get("gather", 2.6)]; P = np.array([r["at"][:2] for r in rows]).reshape(-1, 2); W = np.array([r["wide"] for r in rows])
    every = np.array([np.array(m).reshape(3, 4)[:2, 3] for e in s["reef"] if "/kf_" in e["file"] for m in e["at"]]); every = every[np.linalg.norm(every - at0, axis=1) < half + 2]; near = way[np.linalg.norm(way - at0, axis=1).argmin()] - at0; to_way = np.arctan2(near[1], near[0]); f = d.get("fit", .6); best = (-9e9,)
    for turn in np.arange(0, 360, 15) if "turn_by" not in d else d["turn"] + np.arange(-d["turn_by"], d["turn_by"] + 1, 10):
        a = np.radians(turn); Q = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
        for x in np.arange(-f, f + .01, .2):
            for y in np.arange(-f, f + .01, .2):
                at = at0 + [x, y]; L = (P - at) @ Q; k = ((L + half) / c).astype(int); ok = ((k >= 0) & (k < n)).all(1); h = np.where(ok, top[k[:, 0].clip(0, n - 1), k[:, 1].clip(0, n - 1)], -9); on = np.clip((h - .02) / .10, 0, 1)
                bare = (cKDTree(every).query(up @ Q.T + at)[0] > .45).mean() * len(up) * 4 * c * c; score = (on * W).sum() - .35 * bare + .5 * np.cos(a - to_way)
                if score > best[0]: best = (score, at, turn, (on > .4).sum(), bare, on, h)
    print("fit: %s to %s, turn %d: %d of %d corals stand over it as they are, %.1f m2 bare" % (d["name"], best[1].round(2).tolist(), best[2], best[3], len(rows), best[4])); d["at"], d["turn"] = best[1].round(2).tolist(), float(best[2]); lift = {(r["file"], *r["at"]): h for r, h in zip(rows, best[6]) if h > .02}; q = np.radians(best[2]); turned = np.array([[np.cos(q), -np.sin(q)], [np.sin(q), np.cos(q)]]); z0 = float(sand(best[1][None])[0])
    for e in s["reef"]:      # what the ledge comes up under is lifted onto it, never left standing inside the rock
        for m in e["at"] if "/kf_" in e["file"] else ():
            M = np.array(m, float).reshape(3, 4); h = lift.get((os.path.basename(e["file"])[:-4], *M[:, 3].round(2).tolist()))
            if h is None and any(q in e["file"] for q in R.ON_SAND): k = ((((M[:2, 3] - best[1]) @ turned) + half) / c).astype(int); h = top[k[0], k[1]] if ((k >= 0) & (k < n)).all() else -9; h = h if h > .02 else None      # those that live on sand too
            if h is not None and z0 + h - .05 > M[2, 3]: m[11] = round(z0 + h - .05, 4)
    held = [id(r) for r, o in zip(rows, best[5]) if o > .4]; loose[:] = [r for r in loose if id(r) not in held]

def root(s, sand, reach=.6, zones=(), drop=False):
    """zones: [[x, y, r, reach], ...] round a new ledge the corals may come from farther off. -> what is left on sand (rows of rooted.check); s is changed in place"""
    rows, n = R.check(s, sand); rock = R.rock(s, sand); P, N = faces(s, sand); T = cKDTree(P); by = {os.path.basename(e["file"])[:-4]: e for e in s["reef"] if "/kf_" in e["file"]}
    bad = {(r["file"], r["i"]) for r in rows}; C, W = [], []
    for e in s["reef"]:
        if "/kf_" not in e["file"]: continue
        w = g.size(e["file"])[0]; nm = os.path.basename(e["file"])[:-4]
        for i, m in enumerate(e["at"]):
            if (nm, i) not in bad: m = np.array(m).reshape(3, 4); C.append(m[:, 3]); W.append(w * np.linalg.norm(m[:, 0]))
    near = lambda M: max([reach] + [q for x, y, r, q in zones if np.hypot(M[0, 3] - x, M[1, 3] - y) < r])
    moved, left, far = 0, [], []
    for r in sorted(rows, key=lambda r: -r["wide"]):      # the large ones choose first
        e = by[r["file"]]; M = np.array(e["at"][r["i"]], float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); w = r["wide"]; f = os.path.join(R.GODOT, e["file"]); l = f.replace(".glb", "_l1.glb"); V = R.points(l if os.path.exists(l) else f); lo, hi = V[:, 2].min(), V[:, 2].max(); B = R.foot(V)
        j = np.array(T.query_ball_point(M[:, 3], max(near(M), .4 * w))); best = None
        if len(j):
            Q = np.array(C); q_ = P[j] - M[:, 3]; d = np.hypot(q_[:, 0], q_[:, 1]) + .3 * np.abs(q_[:, 2]); room = np.array([(np.linalg.norm(Q - p, axis=1) / (.33 * (w + np.array(W)))).min() for p in P[j]]); own = min(.62, (np.linalg.norm(Q - M[:, 3], axis=1) / (.33 * (w + np.array(W)))).min()); cost = d + 1.2 * np.clip(1 - room, 0, 1) + .5 * np.clip((.45 if w > 1 else .2) - N[j][:, 2], 0, 1)
            tried = np.zeros((0, 3))      # (own: never more crowded than it stood before)
            for q in np.argsort(cost):
                if room[q] < own - .02 or (len(tried) and np.linalg.norm(tried - P[j[q]], axis=1).min() < .12): continue      # not the same place forty times
                if len(tried) > 40: break
                tried = np.r_[tried, P[j[q]][None]]
                for lean, sink in ((.6, .05), (.6, .13), (.15, .1), (.15, .18)):      # leaning out as corals on a slope do; a broad foot goes deeper, or stands upright
                    u = g.norm(lean * N[j[q]] + .5 * np.array([0, 0, 1.])); y = g.norm(M[:, 1] - u * (M[:, 1] @ u)); A = np.c_[np.cross(y, u) * k, y * k, u * k, P[j[q]] - u * (sink * min(w, 2.0))]; on = R.held(rock, B @ A[:, :3].T + A[:, 3])[0].mean()
                    if on >= .55: best = A; break
                if best is not None: break
        if best is None: left.append(r); continue
        e["at"][r["i"]] = np.round(best.ravel(), 4).tolist(); C.append(best[:, 3]); W.append(w); moved += 1; far.append(np.linalg.norm(best[:, 3] - M[:, 3]))
    if drop:
        for nm, e in by.items():
            go = {r["i"] for r in left if r["file"] == nm}
            if go: L = len(e["at"]); keep = [i for i in range(L) if i not in go]; [e.__setitem__(q, [e[q][i] for i in keep]) for q in ("at", "light", "clump", "role") if q in e]
    print("ROOT_ON %d corals stood on sand: %d now on rock (moved %.2f m in the middle, %.2f at most), %d without rock in reach%s" % (len(rows), moved, np.median(far or [0]), max(far or [0]), len(left), ", taken out" if drop else "")); return left

def clear(s, sand, reach=.9, most=.3):
    """second pass, after root(): what is rooted but still LOOKS as if it grew out of sand (rooted.touches) goes to the nearest place on the stone where at most `most` of its line touches bare sand. -> what found none; s is changed in place"""
    rows = R.touches(s, sand); top = R.tops(s, sand); rock = R.rock(s, sand); P, N = faces(s, sand); T = cKDTree(P); by = {os.path.basename(e["file"])[:-4]: e for e in R.corals(s)}; bad = {(r["file"], r["i"]) for r in rows}; C, W, left, far = [], [], [], []
    for n, e in by.items():
        w = g.size(e["file"])[0]
        for i, m in enumerate(e["at"]):
            if (n, i) not in bad: m = np.array(m, float).reshape(3, 4); C.append(m[:, 3]); W.append(w * np.linalg.norm(m[:, 0]))
    for r in sorted(rows, key=lambda r: -r["wide"]):
        e = by[r["file"]]; M = np.array(e["at"][r["i"]], float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); w = r["wide"]; f = os.path.join(R.GODOT, e["file"]); l = f.replace(".glb", "_l1.glb"); V = R.points(l if os.path.exists(l) else f); B = R.foot(V); V = V[::max(1, len(V) // 4000)]; best = None; high = np.ptp(V[:, 2]) * k; stiff = high > 1.1 * w or w > 1.3 and high < .6 * w      # a pillar stands up and a broad plate lies as it lay: tilted by the slope they look fallen
        j = np.array(T.query_ball_point(M[:, 3], max(reach, .5 * w)))
        if len(j):
            Q, q_ = np.array(C), P[j] - M[:, 3]; den = .33 * (w + np.array(W)); room = np.array([(np.linalg.norm(Q - p, axis=1) / den).min() for p in P[j]]); own = min(.62, (np.linalg.norm(Q - M[:, 3], axis=1) / den).min()); cost = np.hypot(q_[:, 0], q_[:, 1]) + .4 * np.abs(q_[:, 2]) + np.clip(1 - room, 0, 1) + .4 * np.clip((.45 if w > 1 else .2) - N[j][:, 2], 0, 1); tried = np.zeros((0, 3))
            for q in np.argsort(cost):
                if room[q] < own - .02 or (len(tried) and np.linalg.norm(tried - P[j[q]], axis=1).min() < .10): continue
                if len(tried) > 70: break
                tried = np.r_[tried, P[j[q]][None]]
                for lean, sink in ((.6, .05), (.6, .13), (.15, .1)):
                    u = M[:, 2] / k if stiff else g.norm(lean * N[j[q]] + .5 * np.array([0, 0, 1.])); y = g.norm(M[:, 1] - u * (M[:, 1] @ u)); A = np.c_[np.cross(y, u) * k, y * k, u * k, P[j[q]] - u * (sink * min(w, 2.0))]
                    if R.held(rock, B @ A[:, :3].T + A[:, 3])[0].mean() < .6: continue
                    a, b = R.bare(V @ A[:, :3].T + A[:, 3], sand, top); fa, fb = R.bare(B @ A[:, :3].T + A[:, 3], sand, top); best = A if (a < .012 or b < most) and (fa == 0 or fb < .5) else None; break
                if best is not None: break
        if best is None: left.append(r); continue
        e["at"][r["i"]] = np.round(best.ravel(), 4).tolist(); C.append(best[:, 3]); W.append(w); far.append(np.linalg.norm(best[:, 3] - M[:, 3]))
    print("CLEAR %d corals looked as if they stood on sand: %d slid up their stone (%.2f m in the middle, %.2f at most), %d found no place" % (len(rows), len(far), np.median(far or [0]), max(far or [0]), len(left))); return left

def animals(s, sand, reach=1.2, most=.35):
    """large sea anemones that sit on bare sand go onto the nearest rock where at most 30 % of what is under them is bare. -> how many found no place (lay a ledge under those); s is changed in place"""
    top = R.tops(s, sand); F, N = faces(s, sand); T = cKDTree(F); C, W = [], []; left = 0
    for e in R.corals(s):
        w = g.size(e["file"])[0]
        for m in e["at"]: m = np.array(m, float).reshape(3, 4); C.append(m[:, 3]); W.append(w * np.linalg.norm(m[:, 0]))
    for e in s.get("soft", []):
        if "anemone" in e["kind"]:
            for m in e["at"]: m = np.array(m).reshape(3, 4); C.append(m[:, 3]); W.append(.8 * np.linalg.norm(m[:, 0]))
    C, W = np.array(C), np.array(W)
    for e, i, c, k, b in R.animals(s, sand, most, top=top):
        me = np.linalg.norm(C - c, axis=1); near = (me < 2 * reach + 2) & (me > 1e-3); A, B = C[near], .33 * (.8 * k + W[near]); j = np.array(T.query_ball_point(c, max(reach, .5 * k)), int); best = None
        if len(j):
            room = np.array([(np.linalg.norm(A - p, axis=1) / B).min() for p in F[j]]); own = min(.7, (np.linalg.norm(A - c, axis=1) / B).min()); cost = np.linalg.norm(F[j] - c, axis=1) + np.clip(1 - room, 0, 1) + .6 * np.clip(.75 - N[j][:, 2], 0, 1); tried = np.zeros((0, 3))
            for q in j[np.argsort(cost)]:
                r = room[np.flatnonzero(j == q)[0]]
                if r < own - .05 or N[q][2] < .35 or (len(tried) and np.linalg.norm(tried - F[q], axis=1).min() < .08): continue
                if len(tried) > 120: break
                tried = np.r_[tried, F[q][None]]
                if R.under(F[q], k, top) < .3: best = q; break
        if best is None: left += 1; continue
        M = np.array(e["at"][i], float).reshape(3, 4); u = g.norm(.7 * N[best] + .4 * np.array([0, 0, 1.])); y = g.norm(M[:, 1] - u * (M[:, 1] @ u)); C[me.argmin()] = F[best]; e["at"][i] = np.c_[np.cross(y, u) * k, y * k, u * k, F[best] - u * .05 * k].round(5).ravel().tolist()
    return left

def sliver(rock, V, F):      # what of a body stands out of the stone: m2 of it that hangs on nothing you see (pieces cut off by the stone), and the share of all of it you see
    P, way = rock; d, i = P.query(V); up = (d > .5) | (np.einsum("ij,ij->i", V - P.data[i], way[i]) > 0); T = F[up[F].all(1)]; a = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 2; b = a[up[F].all(1)]
    if not len(T): return a.sum(), 0.
    c = connected_components(coo_matrix((np.ones(2 * len(T)), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (len(V),) * 2), directed=False)[1][T[:, 0]]; w = np.bincount(c, b); return float(b.sum() - w.max()), float(b.sum() / a.sum())

def beside(s, kind):      # -> near(D, M) = the tall corals (fans, pillars, branches) that could stand up through a leaf coral with the points D at M: [their points, triangles, foot]
    kept, all_ = {}, []
    for e in R.corals(s):
        if not any(w in e["file"] for w in ("kf_fan", "kf_pillar", "kf_staghorn", "kf_thicket", "kf_whip")): continue
        f = e["file"].replace("res://", ""); l = os.path.join(R.GODOT, f.replace(".glb", "_l1.glb")); P, F = kept.setdefault(f, through_mesh(l if os.path.exists(l) else os.path.join(R.GODOT, f)))
        for m in e["at"]: m = np.array(m, float).reshape(3, 4); all_.append((P, F, m, np.linalg.norm(P[:, :2], axis=1).max() * np.linalg.norm(m[:, 0])))
    C = np.array([a[2][:, 3] for a in all_]); W = np.array([a[3] for a in all_])
    def near(D, M): j = np.flatnonzero(np.linalg.norm(C[:, :2] - M[:2, 3], axis=1) < W + np.linalg.norm(D[:, :2], axis=1).max() * np.linalg.norm(M[:, 0])); return [(all_[i][0] @ all_[i][2][:, :3].T + all_[i][2][:, 3], all_[i][1], all_[i][2][:, 3]) for i in j]
    return near

def whole(s, sand, kind, most=.03):
    """leaf corals of `kind`: a level crown on a slope is cut by its stone, and the ends of the low leaves lie on the rock as loose petals. The living one creeps along the rock and lifts its leaves off it, so it leans with the stone and rises a little. -> what still has more than `most` of its sheet loose; s is changed in place"""
    rock = R.rock(s, sand); P, N = faces(s, sand); T = cKDTree(P); top = R.tops(s, sand); left, was, now, n = [], [], [], 0; near = beside(s, kind); freed = [0, 0]
    for e in R.corals(s):
        if kind not in e["file"]: continue
        f = os.path.join(R.GODOT, e["file"]); V, F = g.read_glb(f.replace(".glb", "_l3.glb"))[:2]; V = V.astype(float); V = np.c_[V[:, 0], -V[:, 2], V[:, 1]]; F = np.array(F).reshape(-1, 3); V, F = weld(V, F); area = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1).sum() / 2; D = R.points(f.replace(".glb", "_l1.glb")); B = R.foot(D)      # the same foot as the check asks about
        for i, m in enumerate(e["at"]):
            M = np.array(m, float).reshape(3, 4); k = np.linalg.norm(M[:, 0]); by = near(D, M); fair = []; u0 = M[:, 2] / k; way = g.norm(N[T.query(M[:, 3], 8)[1]].mean(0)); best = None
            for lean in (0, .35, .7, 1.):
                u = g.norm((1 - lean) * u0 + lean * way)
                if u[2] < .55: continue
                for turn in (0, 60, 120, 180, 240, 300):
                    y = g.norm(M[:, 1] - u * (M[:, 1] @ u)); x = np.cross(y, u); c, q = np.cos(np.radians(turn)), np.sin(np.radians(turn)); x, y = c * x + q * y, c * y - q * x
                    for rise in (0, .04, .08):
                        A = np.c_[x * k, y * k, u * k, M[:, 3] + way * rise * k]; W = V @ A[:, :3].T + A[:, 3]; loose, seen = sliver(rock, W, F); loose /= area * k * k
                        if best is None: first = loose
                        cost = loose + .35 * max(0, .80 - seen) + .02 * lean + .3 * rise + .004 * (turn > 0)
                        if by and best is not None and cost < best[0] + .06 and loose <= most: fair.append((cost, A, loose, seen))
                        if best is not None and cost >= best[0]: continue
                        if best is not None and (R.held(rock, B @ A[:, :3].T + A[:, 3])[0].mean() < .6 or R.bare(D @ A[:, :3].T + A[:, 3], sand, top)[0] > max(.011, base)): continue
                        if best is None: base = R.bare(D @ A[:, :3].T + A[:, 3], sand, top)[0]
                        best = cost, A, loose, seen
            if by:      # among turns about as good, the one nothing stands up through (0.5.0: two lavender fans came up through new leaves on the big hill's crown)
                tall = lambda A: sum(min(len(X[X[:, 2] > at[2] + .25]), 300) for q, g2, at in by for X in [crossings(DV @ A[:, :3].T + A[:, 3], DF, q, g2)]); DV, DF = through_mesh(f.replace(".glb", "_l1.glb")); old = tall(best[1]); freed[0] += old >= 12; pick = best, old
                for q in sorted(fair, key=lambda q: q[0]) if old >= 12 else []:
                    if q[0] > best[0] + .06 or R.held(rock, B @ q[1][:, :3].T + q[1][:, 3])[0].mean() < .6 or R.bare(D @ q[1][:, :3].T + q[1][:, 3], sand, top)[0] > max(.011, base): continue
                    t = tall(q[1])
                    if q[0] + 2e-4 * t < pick[0][0] + 2e-4 * pick[1]: pick = q, t
                best = pick[0]; freed[1] += pick[1] >= 12
            was.append(first); now.append(best[2]); n += best[2] < first - 1e-4; e["at"][i] = np.round(best[1].ravel(), 4).tolist()
            if best[2] > most: left.append(dict(file=os.path.basename(e["file"]), i=i, loose=round(best[2], 3), at=best[1][:, 3].round(2).tolist()))
    was, now = np.array(was), np.array(now); print("WHOLE %d leaf corals: with loose slivers (over %.0f %% of the sheet) %d -> %d, in the middle %.1f -> %.1f %%, %d set better; a tall neighbour stands up through %d -> %d" % (len(was), most * 100, (was > most).sum(), (now > most).sum(), 100 * was.mean(), 100 * now.mean(), n, *freed)); return left

def weld(V, F):      # one point for each place: a seam in the paint is no gap in the body
    q, i = np.unique(np.round(V / 1e-4).astype(np.int64), axis=0, return_inverse=True); return q * 1e-4, i.ravel()[F]

def main():
    a = argparse.ArgumentParser(); a.add_argument("scene"); a.add_argument("--out", required=True); a.add_argument("--reach", type=float, default=.6); a.add_argument("--zones", type=json.loads, default=[]); a.add_argument("--drop", action="store_true"); a.add_argument("--clear", type=float); a.add_argument("--whole"); a = a.parse_args(); s = json.load(open(a.scene))
    box = os.path.join(R.GODOT, "sandboxes", "calm_garden"); sand = g.Sand(box, json.load(open(os.path.join(box, "profile.json")))["ground"]); left = root(s, sand, a.reach, a.zones, a.drop); left += whole(s, sand, a.whole) if a.whole else []; left += clear(s, sand, a.clear) if a.clear else []; left = whole(s, sand, a.whole) if a.whole and a.clear else left;      # (a coral that slid up its stone leans anew)
    animals(s, sand) if a.clear else None; json.dump(s, open(a.out, "w"), separators=(",", ":")); json.dump(left, open(a.out.replace(".json", "_left.json"), "w"))

if __name__ == "__main__": main()

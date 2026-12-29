#!/usr/bin/env python3
"""cave_cups.py 0.1.0 (small sea life thread, 28 Dec 2026): cup corals (Tubastraea and its small kin), orange and yellow, under ledges and on the shaded stone round a cave's opening.
They need no sun but live on what the water carries in, so in real caves they sit thick by the opening, on faces that look down or away from the light, and thin out within a few metres; none stands deep in the dark, none in the sun, where the turf wins.
Each cup is a short stalk with a rim, a dark mouth and ten pointed tentacles, an arm of look/soft_life.gdshader drawn by adapters/godot/cave_tufts.gd (the same file form as cave_tufts.py).
usage (in engine/godot): cave_cups.py <rocks.json> <folder with vol.json> <out.tufts> --hole x,y,z [--reach 6] [--above z] [--beside x.tufts] [--cups 1800] [--eyes x,y,z;x,y,z;...]      --eyes: from where she looks; a patch no eye can see is not grown; --above: the sand; --beside: other growth it keeps clear of"""
import json, os, sys
import numpy as np
HERE = os.environ.get("KIT") or os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "..")]
import trimesh
from scipy.spatial import cKDTree
from collections import defaultdict
from trimesh.ray.ray_pyembree import RayMeshIntersector
from finger_cushion import step
from ledge_film import noise
from cave_tufts import seen
from cave_moss import rock, suns, LIFT, Z_UP

STALK, MOUTH = np.array([.46, .20, .10]), np.array([.42, .13, .06]); RIMS = np.array([[.78, .50, .15], [.64, .30, .11]]); ENDS = np.array([[.86, .68, .30], [.76, .41, .15]])      # sRGB: golden and orange kinds, one kind to a patch
PACKED = .00072      # m2 of stone one cup takes in a closed colony
SHARE = .34      # as in cave_tufts.gd


def cup():      # one cup of radius 1, foot to rim = 1: how far out, how high, round, what it is (0 stalk, 1 rim, 2 mouth, 3 tentacle's root, 4 its end)
    v, f = [], []; q = np.arange(6) * np.pi / 3
    for r, h, k in ((.78, 0., 0), (1., .92, 1)): v += [(r, h, a, k) for a in q]
    for i in range(6): j = (i + 1) % 6; f += [(i, i + 6, j), (j, i + 6, j + 6), (i + 6, 12, j + 6)]
    v.append((0., .74, 0., 2))
    for i in range(10): a = i * np.pi / 5; n = len(v); v += [(.88, .92, a - .20, 3), (.88, .92, a + .20, 3), (2.15 if i % 2 else 1.75, 1.18 if i % 2 else 1.30, a, 4)]; f.append((n, n + 2, n + 1))
    return np.array(v), np.array(f)


if __name__ == "__main__":
    a = sys.argv[1:]; opt = {k: a[a.index(k) + 1] for k in ("--hole", "--reach", "--cups", "--eyes", "--above", "--beside") if k in a}; src, light, out = a[:3]; O = np.array(list(map(float, opt["--hole"].split(",")))); reach = float(opt.get("--reach", 6)); many = int(opt.get("--cups", 1800)); g = np.random.default_rng(8)
    D = json.load(open(src)); H = {}; V, F, o = [], [], 0; own = []
    for r in D["stones"] + D["rubble"]:
        for m in ([r["at"]] if not isinstance(r["at"][0], list) else r["at"]):
            M = np.array(m).reshape(3, 4); loose = isinstance(r["at"][0], list)
            if loose and M[2, 3] < O[2] - 4: continue      # what lies on the floor bears none
            v, _, _, f = H.setdefault(r["piece"], rock(r["piece"])); V.append(v @ M[:, :3].T + M[:, 3]); F.append(f + o); own.append(np.full(len(f), not loose)); o += len(v)
    V, F, own = np.concatenate(V), np.concatenate(F), np.concatenate(own); rays = RayMeshIntersector(trimesh.Trimesh(V, F, process=False)); T = V[F]; T = T[own & (np.linalg.norm(T.mean(1) - O, axis=1) < reach + 1)]
    c = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(c, axis=1) / 2; n_ = c / np.maximum(2 * area, 1e-12)[:, None]; N0 = 300000; k = g.choice(len(T), N0, p=area / area.sum()); u = np.sqrt(g.random(N0)); w = g.random(N0); p = T[k, 0] * (1 - u)[:, None] + T[k, 1] * (u * (1 - w))[:, None] + T[k, 2] * (u * w)[:, None]; n = n_[k]
    d = np.linalg.norm(p - O, axis=1); ok = (d < reach) & (n[:, 2] < .12) & (p[:, 2] > float(opt.get("--above", -1e9)));
    if "--beside" in opt: q = np.fromfile(opt["--beside"], "<f4"); q = q[4 + int(q[3]) * 3:].reshape(int(q[0]), int(q[1]), int(q[2]))[:, 0, 8:11]; ok &= cKDTree((q - [0, LIFT, 0]) @ Z_UP.T).query(p)[0] > .07
    p, n, d = p[ok], n[ok], d[ok]
    free = np.ones(len(p), bool); _, ri, ti = rays.intersects_location(p + .012 * n, n, multiple_hits=False); w = V[F[ti]]; free[ri] = (np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]) * n[ri]).sum(1) < 0; p, n, d = p[free], n[free], d[free]
    if "--eyes" in opt: q = seen(rays, p, n, opt["--eyes"]); p, n, d = p[q], n[q], d[q]
    sun = np.zeros(len(p))
    for s in suns(json.load(open(os.path.join(light, "vol.json")))["sun"]): s = np.asarray(s, float); s = s / np.linalg.norm(s); f_ = (n @ s) > .05; hit = np.zeros(len(p), bool); hit[f_] = ~rays.intersects_any(p[f_] + .02 * n[f_], np.repeat(s[None], f_.sum(), 0)); sun += hit
    print("points", len(p), "ever in the sun %.0f %%" % (100 * (sun > 0).mean()))
    wide, clump = noise(g, .9)(p), noise(g, .20)(p); down = step(.12, -.40, n[:, 2]); by = step(reach, 1.5, d) ** .8; full = down * by * (sun < 3) * step(.15, .75, .75 * wide + .35 * clump + .6 * (by - .30)); full = full * step(-.05, .40, noise(g, .75)(p)); full = np.where(full > .15, full, 0)
    print("grows on %.1f m2 of %.0f" % ((full > 0).sum() * area.sum() / N0, len(p) * area.sum() / N0))
    order = np.flatnonzero(full); order = order[np.argsort(-(full[order] + 1.1 * g.random(len(order))), kind="stable")]; heart, wide_ = [], []      # colonies: the best places first, bare stone between them
    for i in order:
        r = .075 + .19 * full[i] * g.random() ** 2
        if heart and np.min(np.linalg.norm(p[heart] - p[i], axis=1) - .80 * (np.array(wide_) + r)) < 0: continue
        heart.append(i); wide_.append(r)
        if np.sum(np.pi * np.array(wide_) ** 2) > many * PACKED: break
    heart, wide_ = np.array(heart), np.array(wide_); tree = cKDTree(p[heart]); mid = T.mean(1); size = np.linalg.norm(T - mid[:, None], axis=2).max(1); near = np.array([len(q) > 0 for q in tree.query_ball_point(mid, size + .20)]); T, n_, area = T[near], n_[near], area[near]
    k = g.choice(len(T), int(9000 * area.sum()), p=area / area.sum()); u = np.sqrt(g.random(len(k))); w = g.random(len(k)); x = T[k, 0] * (1 - u)[:, None] + T[k, 1] * (u * (1 - w))[:, None] + T[k, 2] * (u * w)[:, None]; m = n_[k]
    e, whose = tree.query(x); e = e / wide_[whose]; frayed = .95 + .50 * noise(g, .16)(x) + .25 * noise(g, .05)(x); ok = (e < frayed) & (m[:, 2] < .15) & ((m * n[heart][whose]).sum(1) > .2); x, m, e, whose = x[ok], m[ok], e[ok], whose[ok]      # each colony is one kind, its cups smaller toward the rim, where they are young
    R = .0155 * g.uniform(.75, 1.25, len(x)) * (1.1 - .45 * np.clip(e, 0, 1)); keep = []; cell = defaultdict(list)
    for i in np.argsort(e + .15 * g.random(len(e))):
        c_ = tuple(np.floor(x[i] / .05).astype(int)); by_ = [j for a_ in (-1, 0, 1) for b_ in (-1, 0, 1) for z_ in (-1, 0, 1) for j in cell[(c_[0] + a_, c_[1] + b_, c_[2] + z_)]]
        if by_ and np.min(np.linalg.norm(x[by_] - x[i], axis=1) - 1.08 * (R[by_] + R[i])) < 0: continue
        keep.append(i); cell[c_].append(i)
    print("colonies", len(heart), "cups", len(keep)); lots = g.random(len(heart)); p, n, d = x, m, np.linalg.norm(x - O, axis=1); clump = 1 - 2 * np.clip(e, 0, 1); wide = lots[whose]
    keep = np.array(keep); at = np.array([len(q) for q in cKDTree(x[keep]).query_ball_point(x[keep], .12)]); keep = keep[at > 7]      # no lone cups: they read as spots
    k = g.permutation(keep); p, n, R, wide, clump, d = p[k], n[k], R[k], wide[k], clump[k], d[k]; N = len(p); L = R * g.uniform(1.3, 2.6, N) * (1 + .5 * np.clip(clump, -1, 1))
    def lean(v): v = v @ Z_UP; v = v / np.linalg.norm(v, axis=1)[:, None]; m = np.arccos(np.clip(v[:, 1], -1, 1)); h = np.maximum(np.hypot(v[:, 0], v[:, 2]), 1e-6); return np.c_[v[:, 0] / h, v[:, 2] / h] * np.minimum(m, 2.7)[:, None]
    foot = n + .30 * g.normal(size=(N, 3)); A = lean(foot); B = A; root = (p - .003 * n) @ Z_UP; root[:, 1] += LIFT; C, f = cup(); K = len(C); kind = (wide > .38).astype(int); ends = ENDS[kind]; tone = g.uniform(-.12, .12, N)[:, None]; spin = g.uniform(0, 6.28, N); axis = (foot / np.linalg.norm(foot, axis=1)[:, None]) @ Z_UP
    t = np.zeros((N, K, 27), "<f4"); side = np.cross(axis, [0, 0, 1.]); side /= np.linalg.norm(side, axis=1)[:, None]; other = np.cross(axis, side)
    for i, (r, h, q, what) in enumerate(C):
        what = int(what); w = t[:, i]; cs, sn = np.cos(q + spin), np.sin(q + spin); w[:, :3] = root + axis * (h * L)[:, None]; w[:, 3] = [.18, .80, .22, .70, 1.][what]; col = RIMS[kind] if what in (1, 3) else (MOUTH if what == 2 else STALK) * np.ones((N, 1)); col = ends if what == 4 else .5 * col + .5 * ends if what == 3 else col
        w[:, 4:7] = np.clip(col * (1 + tone), 0, 1); w[:, 8:11] = root; w[:, 11] = h; w[:, 12:14] = A; w[:, 14:16] = B; w[:, 16] = L; w[:, 17] = g.uniform(0, 6.28, N); w[:, 18] = cs * r * R; w[:, 19] = sn * r * R; w[:, 20] = (np.arange(N) + .5) / N; w[:, 23] = .5
        out_ = side * cs[:, None] + other * sn[:, None]; m = out_ if what < 2 else axis * 1.; m = m if what < 3 else axis + .4 * out_; w[:, 24:27] = m / np.linalg.norm(m, axis=1)[:, None]
    np.r_[np.array([N, K, 27, len(f)], "<f4"), np.array(f, "<f4").ravel(), t.ravel()].astype("<f4").tofile(out); m = np.percentile(d, [10, 50, 90])
    print("cups %d, triangles near %d, far %d; from the opening %.1f %.1f %.1f m" % (N, N * len(f), int(N * SHARE) * len(f), *m)); np.save(out + ".npy", np.c_[p, n])      # (cave_moss.py --cups lays a crust under them)

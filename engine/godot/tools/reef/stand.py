#!/usr/bin/env python3
"""stand.py 0.3.0 (reef thread, 24 Dec 2026): does every coral near the garden stand on rock with its whole foot, and do its arms stay on this side of the stone? Found by the blind judges: a mint coral hung before a
rock by a cut stalk (a third of its foot lay over the edge) and a "drop" floated under it (the tip of an arm that had gone into the rock and out again). The seat check of the build asks 7 rays at the foot;
this one asks the real mesh. For each colony within <reach> m of <centre>: hang = share of the foot's underside that is in open water, poke = share of the coral that comes out of the rock in loose pieces,
rim = share of the foot that hovers more than 12 mm over the rock (a lobe of it then curls into the water like a dark hook).
A colony over HANG, POKE or RIM is set up to 4 cm deeper (an 18th value in its row: how far the build raises it along its normal; its place and so its shape stay), and if that is not enough moved up to 12 cm, turned up to 24 degrees or drawn up to a quarter smaller until it passes; if nothing helps it keeps the best place found and is listed.
usage: stand.py <rows.json> <library dir> <skin.json or .npz> <out.json> <x,y,z> <reach> [check]      rows and centre in the rows' frame"""
import json, os, sys
import numpy as np, trimesh
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit"))
from hero_library import read
from mesh_pick import pick, stand as place
HANG, POKE, RIM = .30, .0015, .04

def measure(ray, FN, V, F, N, p, depth):
    U = np.tile(N, (len(V), 1)); hit = np.full(len(V), -1); d = np.full(len(V), 9.); loc, ir, it = ray.intersects_location(V + N * 1e-4, U, multiple_hits=False); hit[ir] = it; d[ir] = np.linalg.norm(loc - V[ir], axis=1)
    inside = (hit >= 0) & ((FN[hit] * N).sum(1) > 0); h = (V - p) @ N; foot = h < -.55 * depth; hang = float((~inside[foot]).mean()) if foot.any() else 0.
    f = np.nonzero((h < 0) & ~inside)[0]; far = np.full(len(f), .3); loc, ir, _ = ray.intersects_location(V[f], np.tile(-N, (len(f), 1)), multiple_hits=False); far[ir] = np.linalg.norm(loc - V[f][ir], axis=1); rim = float((far > .012).sum() / max((h < 0).sum(), 1))
    o = ~inside; E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]]]); E = E[o[E].all(1)]; n, c = connected_components(coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), (len(V),) * 2), directed=False); size = np.bincount(c[o], minlength=n); main = size.max() if len(size) else 0
    return hang, float((size.sum() - main - (size == 1).sum()) / len(V)), rim, float(main / len(V))

def raised(ray, P, N, R, depth):      # build_cells.gd's own sum: a seat deep in the stone is raised until the middle of the foot is level with it, as far as the foot's lowest side stays in. None = the build leaves this coral out
    n = len(P); X = np.cross(N, np.where(np.abs(N[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]])); X /= np.linalg.norm(X, axis=1)[:, None]; Y = np.cross(N, X); t = np.arange(1, 25) * 2 * np.pi / 12; c = np.r_[0, np.cos(t) * np.where(np.arange(1, 25) < 13, .5, 1)]; s = np.r_[0, np.sin(t) * np.where(np.arange(1, 25) < 13, .5, 1)]
    O = P[:, None] + (X[:, None] * c[None, :, None] + Y[:, None] * s[None, :, None]) * R[:, None, None]; NN = np.repeat(N[:, None], 25, 1); up = R + .05; A = O + NN * up[:, None, None]; gap = np.full((n, 25), 1e9); loc, ir, _ = ray.intersects_location(A.reshape(-1, 3), -NN.reshape(-1, 3), multiple_hits=False)
    d = np.linalg.norm(loc - A.reshape(-1, 3)[ir], axis=1) - np.repeat(up, 25)[ir]; ok = d < np.repeat(R, 25)[ir] + .1; gap.reshape(-1)[ir[ok]] = d[ok]; worst = gap.max(1); mid = np.sort(gap, 1)[:, 12]; return [None if w > f else max(0., min(-m, .9 * f - w)) for w, m, f in zip(worst, mid, depth)]

if __name__ == "__main__":
    rows, libd, skin, out = sys.argv[1:5]; c = np.array([float(q) for q in sys.argv[5].split(",")]); reach = float(sys.argv[6]); only = len(sys.argv) > 7
    d = json.load(open(rows)); lib = json.load(open(libd + "/library.json"))
    if skin.endswith(".npz"): S = np.load(skin); V, I, a = S["V"], S["I"], int(S["a"])
    else: S = json.load(open(skin)); V, I, a = np.array(S["pos"], "f4").reshape(-1, 3), np.array(S["idx"], "i4").reshape(-1, 3), int(S["rock_from"])
    m = trimesh.Trimesh(V, I[a:], process=False); ray = trimesh.ray.ray_pyembree.RayMeshIntersector(m, scale_to_box=False); FN = m.face_normals; near = trimesh.proximity.ProximityQuery; g = np.random.default_rng(4); cache = {}; done = []
    whole = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(V, I, process=False), scale_to_box=False); un = lambda v: np.array(v, float) / np.linalg.norm(v)
    def lift(r, n, s):      # (a row that already says how far keeps its word)
        if len(r) > 17: return r[17]
        e = lib["meshes"][n]["foot"]; return raised(whole, np.array([r[1:4]], float), un(r[4:7])[None], np.array([e[0] * s]), np.array([e[1] * s]))[0]
    def look(i, r, n, s, up):
        e = lib["meshes"][n]
        if n not in cache:
            Q, F, *_ = read(os.path.join(libd, e["chain"][0]["file"])); u, inv = np.unique(np.round(Q / .0015), axis=0, return_inverse=True); cache[n] = (u * .0015, inv.ravel()[F])
        N = un(r[4:7]); W = place(cache[n][0], e, i, r, s) + N * up; return measure(ray, FN, W, cache[n][1], N, np.array(r[1:4]) + N * up, e["foot"][1] * s)
    def write(r, up): r += [2 ** 24 - 1] * (16 - len(r)) + [0] * (17 - max(len(r), 16)); r[17:] = [round(float(up), 4)]
    left = 0
    for k, i, r, n, s in pick(d, lib):
        if np.linalg.norm(np.array(r[1:4]) - c) > reach or r[0] == "fan" or "foot" not in lib["meshes"][n]: continue
        up = lift(r, n, s)
        if up is None: left += 1; continue
        q = look(i, r, n, s, up); bad = lambda q: max(q[0] / HANG, q[1] / POKE, q[2] / RIM)
        if bad(q) <= 1: continue
        was = q; best = (bad(q), 0, list(r), q, up)
        if not only:
            N0 = un(r[4:7]); P0 = np.array(r[1:4], float)
            for dip in (.01, .02, .03, .04):
                u2 = up - dip * min(s / .5, 1); q2 = look(i, r, n, s, u2)
                if bad(q2) < best[0]: best = (bad(q2), 99, list(r), q2, u2)
                if best[0] <= 1: break
            for t in range(90 if best[0] > 1 else 0):
                f = (t + 10) / 100; dv = g.normal(size=3); dv -= (dv @ N0) * N0; o = P0 + dv / np.linalg.norm(dv) * .12 * f * g.random() ** .5; loc, _, it = ray.intersects_location([o + N0 * .12], [-N0], multiple_hits=False)
                if not len(loc) or np.linalg.norm(loc[0] - o) > .12: continue
                r2 = list(r[:17]); r2[1:7] = [round(float(x), 4) for x in (*loc[0], *un(N0 + g.normal(size=3) * .24 * f))]; r2[7] = round(r[7] * (1 - .25 * f * g.random()), 4); n2, s2 = next((n_, s_) for _, _, _, n_, s_ in pick({"cells": {k: [r2]}}, lib, i)); u2 = lift(r2, n2, s2)
                if u2 is None: continue
                u2 -= .02 * g.random() * min(s2 / .5, 1); q2 = look(i, r2, n2, s2, u2); cost = max(bad(q2), 1) * 4 + np.linalg.norm(loc[0] - P0) / .12 + (1 - r2[7] / r[7]) * 3 + max(0, was[3] - q2[3]) * 3 + (0 if n2 == n else 6)
                if best[1] == 0 or cost < best[1]:
                    if bad(q2) < best[0] or bad(q2) <= 1: best = (bad(q2), cost, r2, q2, u2)
            r[:] = best[2]; write(r, best[4])
        done.append((n, best[0] <= 1)); print(k, i, n, "tone", r[13] if len(r) > 13 else "", "D %.2f" % (r[7] * 2.34), "hang %.2f poke %.3f rim %.2f" % was[:3], "" if only else "-> hang %.2f poke %.3f rim %.2f %s" % (*best[3][:3], "ok" if best[0] <= 1 else "STILL"))
    print("%d the build leaves out anyway: not looked at" % left)
    if not only:      # none may end under the sand: it goes back to where it stood
        sand = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(V, I[:a], process=False), scale_to_box=False); old = json.load(open(rows))["cells"]; under = lambda r: bool(sand.intersects_any([np.array(r[1:4], float)], [[0, 0, 1.]])[0]); back = 0
        for k, q in d["cells"].items():
            for i, r in enumerate(q):
                if r != old[k][i] and under(r) and not under(old[k][i]): q[i] = old[k][i]; back += 1
        print("%d went back: the sand would have covered them" % back)
    print("%d stood badly, %d still do" % (len(done), sum(not q[1] for q in done)));
    if not only: json.dump(d, open(out, "w"))

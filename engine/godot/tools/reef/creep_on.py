#!/usr/bin/env python3
"""creep_on.py 0.1.0 (small sea life thread, 27 Dec 2026): the last step of a layout with creepers: each one in the scene is grown again on the real rock of its own seat (kit/creeper.py grow(land, shut_)). It follows every bump of the stone, so its edge closes; it stops 2 cm short of its neighbours, of sand and of drops, so nothing of it pokes through a leaf or hangs over an edge; and no two are alike.
Why: one ready form laid on uneven rock stood off it with a black edge and its tips came through the pink plate as loose scraps (Gary, 26 Dec, zoomed in: "Lots of artifacts going on").
usage: creep_on.py scene.json out.json VERSION DIR [--skip 6,8]      (skip = numbers of creepers, in the scene's order, that are taken out; pink on a mauve rock read as raw meat)      run in engine/godot; DIR = where the new files go; run it again whenever stones or corals near a creeper move"""
import json, os, re, sys
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "kit")]
from carpet import stone, sand, STONES
from nest import put
import creeper as C
from ledge_film import split
CELL, STEP, OFF = .006, .010, .020      # the height map's cell; how much the rock may rise or fall from cell to cell (a steeper place is a drop); how far it stays from others (m)
BANK = "assets/world/calm_garden/ground_bank.glb"      # the sand that has drifted onto the rocks' feet
READ = {}; rel = lambda f: os.path.relpath(f, os.path.dirname(STONES))[:-4]


def near(name, at, M, o, w):      # a body's skin near the seat, in the creeper's own frame (x downhill, y square off the slope), in small triangles
    if name not in READ: READ[name] = stone(name, np.eye(3, 4))
    V, F = READ[name]; at = np.array(at, float).reshape(3, 4); V = V @ at[:, :3].T + at[:, 3]; q = (V - M[:, 3]) @ np.linalg.inv(M[:, :3]).T; V = np.c_[q[:, 0], q[:, 2], -q[:, 1]]; lo, hi = V[F].min(1), V[F].max(1)
    F = F[((lo < [w, .45, w]) & (hi > [-w, -.45, -w])).all(1)]
    if not len(F): return np.zeros((0, 3)), np.zeros((0, 3))
    u, i = np.unique(F, return_inverse=True); V, F = split(V[u], i.reshape(-1, 3), .012); n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    b = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]]) / [[3], [6], [6], [6]]; return np.concatenate([(V[F] * k[None, :, None]).sum(1) for k in b]), np.tile(n, (4, 1))


def seat(s, M, o):
    w = o["W"] * 1.25; n = int(2 * w / CELL) + 1; cell = lambda P: tuple(((P[:, [0, 2]] + w) / CELL).round().astype(int).clip(0, n - 1).T); inside = lambda P: P[(np.abs(P[:, [0, 2]]) < w).all(1) & (np.abs(P[:, 1]) < .45)]
    R = [near(x["piece"], x["at"], M, o, w) for x in s["stones"]]; A = np.concatenate([r[0] for r in R]); up = np.concatenate([r[1] for r in R])[:, 1] > .25; hs = {}
    for a, b, h in zip(*cell(A[up]), A[up][:, 1]): hs.setdefault((a, b), []).append(h)
    c = n // 2; land = np.full((n, n), np.nan); start = min(((a, b) for a, b in hs if np.hypot(a - c, b - c) * CELL < .06), key=lambda k: min(abs(h) for h in hs[k]) + .3 * np.hypot(k[0] - c, k[1] - c) * CELL); land[start] = min(hs[start], key=abs); todo = [start]
    while todo:      # from the seat's middle over the rock, never across a drop
        a, b = todo.pop()
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            k = a + d[0], b + d[1]
            if k in hs and np.isnan(land[k]):
                h = min(hs[k], key=lambda h: abs(h - land[a, b]))
                if abs(h - land[a, b]) < STEP * np.hypot(*d): land[k] = max(x for x in hs[k] if x <= h + .006); todo.append(k)
    hole = np.isnan(land); far, i = ndimage.distance_transform_edt(hole, return_indices=True); land = land[tuple(i)]; no = ndimage.binary_dilation(hole & (ndimage.minimum_filter(far, 1) > 1.5), iterations=2)      # (single empty cells are only the net's)
    land = ndimage.gaussian_filter(land, 1.0); g = (np.arange(n) * CELL - w); X, Z = np.meshgrid(g, g, indexing="ij"); P = np.c_[X.ravel(), -Z.ravel(), land.ravel()] @ M[:, :3].T + M[:, 3]; no |= (P[:, 2] < sand(P) + .006).reshape(n, n)
    others = [A] + [near(rel(r["file"]), a, M, o, w)[0] for r in s["reef"] if "creeper" not in r["file"] for a in r["at"] if np.linalg.norm(np.array(a).reshape(3, 4)[:, 3] - M[:, 3]) < 2.6] + [near(rel(BANK), np.eye(3, 4), M, o, w)[0]] * os.path.exists(BANK)
    for r in s["soft"]:      # an anemone or a feather star: a disc about its foot as wide as half its size
        for a in r["at"]: a = np.array(a, float).reshape(3, 4); u = np.linspace(0, 6.28, 40); d = .5 * np.linalg.norm(a[:, 0]) * np.linspace(0, 1, 12); D = a[:, 3] + np.stack([np.outer(d, np.cos(u)), np.outer(d, np.sin(u)), 0 * np.outer(d, u)], -1).reshape(-1, 3); q = (D - M[:, 3]) @ np.linalg.inv(M[:, :3]).T; others.append(np.c_[q[:, 0], q[:, 2], -q[:, 1]])
    for k, Q in enumerate(others):
        Q = inside(Q)
        if len(Q): h = Q[:, 1] - land[cell(Q)]; Q = Q[(h > (.03 if k == 0 else -.01)) & (h < o["H"] + .045)]; hit = np.zeros((n, n), bool); hit[cell(Q)] = True; no |= ndimage.distance_transform_edt(~hit) * CELL < OFF if hit.any() else False
    at = lambda q: [(q[..., 0] + w) / CELL, (q[..., 1] + w) / CELL]
    return (lambda q: ndimage.map_coordinates(land, at(q), order=1, mode="nearest")), (lambda q: ndimage.map_coordinates(no.astype(float), at(q), order=1, mode="constant", cval=1) > .3), 1 - no.mean()


def main():
    scene, out, ver, to = sys.argv[1:5]; skip = {int(v) for v in sys.argv[6].split(",")} if "--skip" in sys.argv else set(); s = json.load(open(scene)); jobs = []
    for r in s["reef"]:
        m = re.search(r"kf_kit_creeper_([a-z]+)_([sml])\d*_v", r["file"])
        if m: jobs += [(m[1], m[2], r["start"], a) for a in r["at"]]
    s["reef"] = [r for r in s["reef"] if "kf_kit_creeper_" not in r["file"]]; os.makedirs(to, exist_ok=True)
    for k, (way, size, start, a) in enumerate(jobs, 1):
        if k in skip: continue
        M = np.array(a, float).reshape(3, 4); o = C.SHAPES[size]; name = "kf_kit_creeper_%s_%s%d_%s" % (way, size, k, ver)
        try: land, shut, free = seat(s, M, o); b = C.grow(size, land, shut, k); area = np.ptp(b[0][:, [0, 2]], 0)
        except (ValueError, IndexError, StopIteration) as e: print(name, "NOT GROWN at %s:" % M[:, 3].round(2).tolist(), 'no room', flush=True); continue
        if area.max() < .5 * o["W"]: print(name, "LEFT OUT at %s: room for %.2f x %.2f m only" % (M[:, 3].round(2).tolist(), *area), flush=True); continue
        print(name, "at %s, %.0f %% of its place free," % (M[:, 3].round(2).tolist(), 100 * free), C.finish(to, name, way, b), flush=True); put(s, "assets/world/lagoon_keyframe/style_nemo/%s.glb" % name, start, M[:, :3], M[:, 3])
    json.dump(s, open(out, "w"))


if __name__ == "__main__": main()

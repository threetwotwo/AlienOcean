#!/usr/bin/env python3
"""wall_moss.py 0.1.0 (small sea life thread, 28 Dec 2026; Gary, 28 Dec, on the canyon walls: "corals can be the finishing touches/accents. Moss should take priority"): turf on a big wall.
Turf is a felt a few millimetres high, so on a wall it is colour and not shape: this tints the wall's own point colours (what tools/blockout/wall_solid.py writes, before coral_trees_bake.gd). No program, picture or triangle more.
Where it grows is worked out at every point, from what turf needs (the Unreal era's head life rule, 14 Nov 2026): light on it, a slope it can hold, a hollow where silt and wet stay; not in the dark, not where sand scours the foot, not on rock that broke lately.
It thickens toward the opening the wall leads to. Broad patches come from one slow field, and the same field is what kit/moss.py seats its raised tufts by (life()), so tufts stand in turf and never on bare stone.
usage (in engine/godot): wall_moss.py turf <raw in> <raw out> <name> [fresh dir]      every <name>_NN.raw is read as one wall and written again; all else is copied. fresh dir: <name>_NN.fresh.npy, 0 old rock to 1 fresh break, a number a point"""
import glob, json, os, re, shutil, sys
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import canyons_level as CL, first_cave_light as FC
from finger_cushion import step
from ledge_film import noise

GAP = (85., 41., -10.5)      # the opening it leads to, garden axes
TURF, DEEP = (.150, .162, .066), (.066, .076, .034)      # linear: the felt in the light, and where it lies thick in a hollow
MOST = .90      # so much of the rock's own colour it hides at the thickest: stone shows through a felt
SEED = 11


def stand():      # the canyon's axes -> the garden's
    L = json.load(open(os.path.join(HERE, "../../../sandboxes/calm_garden/profile.json")))["ledges"]["from"]; a = np.radians(L[2]); R = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]); return lambda v: v @ R.T + [L[0], L[1], 0], lambda n: n @ R.T


def read(folder, name):      # all parts as one wall, in the garden's axes
    files = [f for f in sorted(glob.glob(os.path.join(folder, name + "_*.raw"))) if re.search(r"_\d\d\.raw$", f)]; P, D = stand(); V, N, C, F, n = [], [], [], [], [0]
    for f in files: v, m, c, t = FC.read(f); V.append(P(v)); N.append(D(m)); C.append(c); F.append(t + n[-1]); n.append(n[-1] + len(v))
    return files, *map(np.concatenate, (V, N, C, F)), n


def hollow(V, N, F, r):      # how far the rock round a point stands over it, as a share of r: a crack or the back of a ledge > 0, an edge < 0
    A = V[F]; c = A.mean(1); w = np.linalg.norm(np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]), axis=1) + 1e-9; k = np.unique(np.floor(c / (r / 4)).astype(int), axis=0, return_inverse=True)[1].ravel(); W = np.bincount(k, w); q = np.stack([np.bincount(k, w * c[:, j]) / W for j in range(3)], 1)      # one point for each small box of skin, weighed by its size
    d, i = cKDTree(q).query(V, k=64, distance_upper_bound=r, workers=-1); ok = i < len(q); i = np.where(ok, i, 0); g = np.where(ok, W[i] * (1 - (np.where(ok, d, 0) / r) ** 2), 0); return (((q[i] - V[:, None]) * N[:, None]).sum(2) * g).sum(1) / np.maximum(g.sum(1), 1e-9) / r


def life(V, N, C, F, floor, fresh=None, seed=SEED):      # 0 bare to 1 thick
    g = np.random.default_rng(seed); wide, mid, small = (noise(g, w)(V) for w in (5.5, 1.7, .55)); near, far = hollow(V, N, F, .45), hollow(V, N, F, 1.5); high = V[:, 2] - floor(V); gap = np.exp(-(np.linalg.norm(V[:, :2] - GAP[:2], axis=1) / 9.) ** 2)
    lit = step(.16, .48, C[:, 3]) * step(-.35, .25, N[:, 2]); top = step(.30, .85, N[:, 2]); nook = np.clip(4.5 * near, -1, 1) * .55 + np.clip(5. * far, -1, 1) * .45
    want = .60 * top + .95 * nook + .52 * wide + .24 * mid + .10 * small + .50 * gap - .30      # a broad field decides, the hollow draws it in, the small one only frays its edge
    t = step(-.12, .55, want) * lit * step(.25, 1.1, high + .3 * mid + .12 * small)
    return t if fresh is None else t * (1 - fresh)


def turf(src, out, name, fresh=None):
    os.makedirs(out, exist_ok=True); files, V, N, C, F, n = read(src, name); from moss import floor
    fr = np.concatenate([np.load(os.path.join(fresh, os.path.basename(f)[:-4] + ".fresh.npy")) for f in files]) if fresh else None; t = life(V, N, C, F, floor, fr); g = np.random.default_rng(SEED + 1)
    tone = np.clip(.62 + .30 * np.clip(-4 * hollow(V, N, F, .45), -1, 1) + .16 * noise(g, .9)(V) + .10 * noise(g, .3)(V), 0, 1)[:, None]; felt = np.array(DEEP) + tone * (np.array(TURF) - DEEP); own = C[:, :3].mean(1, keepdims=True); felt = felt * (.55 + .45 * np.clip(own / own.mean(), .4, 1.6))      # the stone's own light and dark goes on under it
    K = C.copy(); K[:, :3] += MOST * t[:, None] * (felt - C[:, :3])
    for f in glob.glob(os.path.join(src, "*.raw")):
        if f not in files: shutil.copy(f, out)
    for f, a, b in zip(files, n[:-1], n[1:]): v, m, _, q = FC.read(f); CL.raw(os.path.join(out, os.path.basename(f)), v, m, K[a:b], q)
    A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); see = V[F].mean(1)[:, 2] > floor(V[F].mean(1)); s = t[F].mean(1); print(name, len(files), "parts; of what stands over the sand", "%.0f %% thick, %.0f %% thin, %.0f %% bare" % tuple(100 * (A * see * m).sum() / (A * see).sum() for m in (s > .6, (s > .15) & (s <= .6), s <= .15)))


if __name__ == "__main__": globals()[sys.argv[1]](*sys.argv[2:])

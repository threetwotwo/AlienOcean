#!/usr/bin/env python3
"""wall_moss.py 0.2.0 (small sea life thread, 28 Dec 2026; Gary, 28 Dec, on the canyon walls: "corals can be the finishing touches/accents. Moss should take priority"): turf on a big wall.
Turf is a felt a few millimetres high, so on a wall it is colour and not shape: this tints the wall's own point colours (what tools/blockout/wall_solid.py writes, before coral_trees_bake.gd). No program, picture or triangle more.
Where it grows is worked out at every point, from what turf needs (the Unreal era's head life rule, 14 Nov 2026): light on it, a slope it can hold, a hollow where silt and wet stay; not in the dark, not where sand scours the foot, not on rock that broke lately.
It thickens toward the opening the wall leads to. Broad patches come from one slow field; a few BEDS, chosen by hand where she looks first, are where it has stood longest. Raised tufts (kit/moss.py --wall) were tried on this wall three ways and lost each time to the felt alone: up close they looked stuck on (28 Dec).
usage (in engine/godot): wall_moss.py turf <raw in> <raw out> <name>      every <name>_NN.raw is read as one wall and written again. Beside <name>_NN.raw may lie the rock thread's marks, a number a point: <name>_NN_fresh.f32 (0 old rock, 1 fresh break), <name>_NN_pore.f32 (0 calm, 1 porous); turf keeps off both."""
import glob, json, os, re, shutil, sys
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import canyons_level as CL, first_cave_light as FC
from finger_cushion import step
from ledge_film import noise

GAP = (85., 41., -10.5)      # the opening it leads to, garden axes
TURF, DEEP = (.105, .138, .048), (.048, .064, .026)      # linear: the felt in the light, and where it lies thick in a hollow
MOST = .95      # so much of the rock's own colour it hides at the thickest: stone shows through a felt
SUN = np.array([.10, -.62, .78])      # where the light stands over the garden: on the side turned from it turf came out black, like mould (28 Dec)
SEED = 11
BEDS = [(95.6, 26.9, -7.3, 1.20), (92.2, 24.1, -10.0, 1.05), (98.7, 29.3, -4.9, .70)]      # garden axes and reach in metres: the hollow over the broken corner; the top of the one fallen block that kept its old skin; the saddle under the summit


def stand():      # the canyon's axes -> the garden's
    L = json.load(open(os.path.join(HERE, "../../../sandboxes/calm_garden/profile.json")))["ledges"]["from"]; a = np.radians(L[2]); R = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]); return lambda v: v @ R.T + [L[0], L[1], 0], lambda n: n @ R.T


def part(f):      # its points, their colours and how much of the felt each can carry (the rock thread's marks: nothing has settled on a fresh break yet, and pores stay open)
    v, m, c, t = FC.read(f); marks = [np.fromfile(q, "<f4") for q in (f[:-4] + "_fresh.f32", f[:-4] + "_pore.f32") if os.path.exists(q)]; return v, m, np.c_[c, step(.5, .1, np.max([np.zeros(len(v)), *marks], 0))], t


def read(folder, name):      # all parts as one wall, in the garden's axes
    files = [f for f in sorted(glob.glob(os.path.join(folder, name + "_*.raw"))) if re.search(r"_\d\d\.raw$", f)]; P, D = stand(); V, N, C, F, n = [], [], [], [], [0]
    for f in files: v, m, c, t = part(f); V.append(P(v)); N.append(D(m)); C.append(c); F.append(t + n[-1]); n.append(n[-1] + len(v))
    return files, *map(np.concatenate, (V, N, C, F)), n


def hollow(V, N, F, r):      # how far the rock round a point stands over it, as a share of r: a crack or the back of a ledge > 0, an edge < 0
    A = V[F]; c = A.mean(1); w = np.linalg.norm(np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]), axis=1) + 1e-9; k = np.unique(np.floor(c / (r / 4)).astype(int), axis=0, return_inverse=True)[1].ravel(); W = np.bincount(k, w); q = np.stack([np.bincount(k, w * c[:, j]) / W for j in range(3)], 1)      # one point for each small box of skin, weighed by its size
    d, i = cKDTree(q).query(V, k=64, distance_upper_bound=r, workers=-1); ok = i < len(q); i = np.where(ok, i, 0); g = np.where(ok, W[i] * (1 - (np.where(ok, d, 0) / r) ** 2), 0); return (((q[i] - V[:, None]) * N[:, None]).sum(2) * g).sum(1) / np.maximum(g.sum(1), 1e-9) / r


def life(V, N, C, F, floor, seed=SEED):      # 0 bare to 1 thick
    g = np.random.default_rng(seed); wide, mid, small = (noise(g, w)(V) for w in (5.5, 1.7, .55)); near, far = hollow(V, N, F, .45), hollow(V, N, F, 1.5); high = V[:, 2] - floor(V); gap = np.exp(-(np.linalg.norm(V[:, :2] - GAP[:2], axis=1) / 9.) ** 2)
    lit = step(.16, .48, C[:, 3]) * step(-.35, .25, N[:, 2]) * (.12 + .88 * step(-.05, .45, N @ SUN)); top = step(.30, .85, N[:, 2]); nook = np.clip(4.5 * near, -1, 1) * .55 + np.clip(5. * far, -1, 1) * .45
    want = .60 * top + .95 * nook + .52 * wide + .24 * mid + .10 * small + .50 * gap - .10      # a broad field decides, the hollow draws it in, the small one only frays its edge
    t = step(-.12, .55, want) * lit * step(.25, 1.1, high + .3 * mid + .12 * small)
    q = np.array(BEDS); d = np.linalg.norm(V[:, None] - q[None, :, :3], axis=2) / q[:, 3]; bed = np.exp(-(d * (1 + .28 * np.clip(mid, -1.5, 1.5) + .22 * np.clip(small, -1.5, 1.5))[:, None]) ** 4).max(1) * step(-.65, -.05, N[:, 2]) * step(-.45, .05, N @ SUN) * (.80 + .20 * np.clip(small, -1, 1))
    return np.maximum(t, bed) * C[:, 4]


def finer(v, m, c, f, near, h=.24):      # a wall's large calm faces have points a metre apart: where moss stands they are split until the turf round it has points to be painted on. Every edge is asked by its own two ends, so both sides of a seam split alike
    while True:
        E, i = np.unique(np.sort(f[:, [0, 1, 1, 2, 2, 0]].reshape(-1, 2), 1), axis=0, return_inverse=True); i = i.reshape(-1, 3); mid = (v[E[:, 0]] + v[E[:, 1]]) / 2; long = np.linalg.norm(v[E[:, 0]] - v[E[:, 1]], axis=1); go = (long > h) & (near(mid) < long / 2)
        if not go.any(): return v, m, c, f
        new = np.full(len(E), -1); new[go] = len(v) + np.arange(go.sum()); half = lambda a: np.r_[a, (a[E[go, 0]] + a[E[go, 1]]) / 2]; v, m, c = half(v), half(m), half(c); m /= np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]; k = new[i]; n = (k >= 0).sum(1); out = [f[n == 0]]
        a, q = f[n == 3], k[n == 3]; out += [np.c_[a[:, 0], q[:, 0], q[:, 2]], np.c_[q[:, 0], a[:, 1], q[:, 1]], np.c_[q[:, 2], q[:, 1], a[:, 2]], q]
        for r in range(3):
            w = np.roll(np.arange(3), -r); a, q = f[:, w], k[:, w]; one = (n == 1) & (q[:, 0] >= 0); out += [np.c_[a[one, 0], q[one, 0], a[one, 2]], np.c_[q[one, 0], a[one, 1], a[one, 2]]]; two = (n == 2) & (q[:, 2] < 0); out += [np.c_[q[two, 0], a[two, 1], q[two, 1]], np.c_[a[two, 0], q[two, 0], q[two, 1]], np.c_[a[two, 0], q[two, 1], a[two, 2]]]
        f = np.concatenate(out)


def turf(src, out, name):
    os.makedirs(out, exist_ok=True); from moss import floor
    P, _ = stand(); q = np.array(BEDS); near = lambda x: (np.linalg.norm(P(x)[:, None] - q[None, :, :3], axis=2) - 1.25 * q[:, 3]).min(1); old = src; src = os.path.join(out, "_finer"); os.makedirs(src, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(old, name + "_??.raw"))): a = part(f); b = finer(*a, near); g = os.path.join(src, os.path.basename(f)); CL.raw(g, b[0], b[1], b[2][:, :4], b[3]); (1 - b[2][:, 4]).astype("<f4").tofile(g[:-4] + "_fresh.f32"); print(os.path.basename(f), len(a[3]), "->", len(b[3])) if len(b[3]) > len(a[3]) else None
    files, V, N, C, F, n = read(src, name)
    t = life(V, N, C, F, floor)
    g = np.random.default_rng(SEED + 1)
    tone = np.clip(.62 + .30 * np.clip(-4 * hollow(V, N, F, .45), -1, 1) + .16 * noise(g, .9)(V) + .10 * noise(g, .3)(V), 0, 1)[:, None]; felt = np.array(DEEP) + tone * (np.array(TURF) - DEEP); own = C[:, :3].mean(1, keepdims=True); felt = felt * (.55 + .45 * np.clip(own / own.mean(), .4, 1.6))      # the stone's own light and dark goes on under it
    K = C[:, :4].copy(); K[:, :3] += MOST * t[:, None] * (felt - C[:, :3])
    for f, a, b in zip(files, n[:-1], n[1:]): v, m, _, q = FC.read(f); g = os.path.join(out, os.path.basename(f)); CL.raw(g, v, m, K[a:b], q); C[a:b, :4].astype('<f4').tofile(g[:-4] + '.stone')      # (.stone: coral_trees_bake.gd chooses the coarser levels by it)
    shutil.rmtree(src)
    A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); see = V[F].mean(1)[:, 2] > floor(V[F].mean(1)); s = t[F].mean(1); print(name, len(files), "parts; of what stands over the sand", "%.0f %% thick, %.0f %% thin, %.0f %% bare" % tuple(100 * (A * see * m).sum() / (A * see).sum() for m in (s > .6, (s > .15) & (s <= .6), s <= .15)))


if __name__ == "__main__": globals()[sys.argv[1]](*sys.argv[2:])

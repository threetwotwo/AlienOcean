#!/usr/bin/env python3
"""bed_moss.py 0.1.0 (small sea life thread, 28 Dec 2026; Gary: "Ok more rock work and test moss", on the Grandmother: "Only where her roots meet the sand"): a little turf on the rock beds under the giant coral trees.
Colour on the stone's own points, as on the canyon wall (wall_moss.py): no piece, picture or work per pixel. It follows the worn joints between the beds and the steps' lee sides, in few broken patches: from afar it draws the layers. Never on her skin, never on the lit tops where her roots lie, hardly any before her north door, where nothing may draw the eye before she does.
usage (in engine/godot): bed_moss.py <raw in> <raw out> [name]      beside <name>_NN.raw lies <name>_NN_soft.f32, how worn the rock is (0 to 1). Then coral_trees_bake.gd <raw out> <folder> <level> no_life"""
import glob, os, sys
import numpy as np
HERE = os.environ.get("KIT") or os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import canyons_level as CL, first_cave_light as FC
from scipy.spatial import cKDTree
from finger_cushion import step
from ledge_film import noise
from wall_moss import finer, hollow

HER = np.array([12., -9.])      # where the Grandmother stands; her door looks north (+y), the current with the food comes from there
TURF, DEEP, MOST = np.array([.140, .160, .052]), np.array([.066, .078, .028]), .95      # linear. A little redder than on the canyon wall, whose green came out emerald down here


def life(V, N, C, F, seed=11):      # C: colour, how open it lies, how worn. 0 bare to 1 thick
    g = np.random.default_rng(seed); wide, mid, small = (noise(g, w)(V) for w in (5., 1.3, .4)); near = hollow(V, N, F, .5); d = V[:, :2] - HER
    side = step(.985, .86, N[:, 2]) * step(-.6, -.1, N[:, 2]); joint = np.clip(1.25 * step(.03, .30, C[:, 4]) + .8 * np.clip(5 * near, 0, 1), 0, 1); lee = .75 + .35 * step(.2, -.4, N[:, 1])
    front = step(17., 10., np.hypot(*d.T)) * step(1., 5., d[:, 1])      # the ground before her door
    patch = step(-.45, .15, .8 * wide + .38 * mid + .12 * small + .3 * np.clip(6 * near, -1, 1)); open_ = step(.45, .65, C[:, 3])      # in deep shade it went black, like mould
    return np.clip(joint * side * lee * patch * open_ * (1 - .55 * front), 0, 1)


if __name__ == "__main__":
    src, out, name = sys.argv[1], sys.argv[2], (sys.argv[3:] or ["bed"])[0]; os.makedirs(out, exist_ok=True); files = sorted(glob.glob(os.path.join(src, name + "_??.raw"))); P = []
    for f in files: v, m, c, t = FC.read(f); s = np.clip(np.fromfile(f[:-4] + "_soft.f32", "<f4"), 0, 1); P.append([v, m, np.c_[c, s], t])
    def one(P): n = np.cumsum([0] + [len(p[0]) for p in P]); return (*(np.concatenate([p[k] for p in P]) for k in range(3)), np.concatenate([p[3] + a for p, a in zip(P, n)]), n)
    V, N, C, F, n = one(P); k = cKDTree(V[life(V, N, C, F) > .40]); before = len(F); P = [list(finer(*p, lambda x: k.query(x)[0] - .05, .50)) for p in P]
    V, N, C, F, n = one(P); t = life(V, N, C, F); g = np.random.default_rng(12); tone = np.clip(.6 + .22 * noise(g, .7)(V) + .14 * noise(g, .3)(V) - 1.2 * np.clip(hollow(V, N, F, .5), -.3, .3), 0, 1)[:, None]; felt = DEEP + tone * (TURF - DEEP); own = C[:, :3].mean(1, keepdims=True); felt = felt * (.6 + .4 * np.clip(own / own.mean(), .5, 1.5))
    K = C[:, :4].copy(); K[:, :3] += MOST * t[:, None] * (felt - K[:, :3])
    for f, p, a, b in zip(files, P, n[:-1], n[1:]): q = os.path.join(out, os.path.basename(f)); CL.raw(q, p[0], p[1], K[a:b], p[3]); C[a:b, :4].astype("<f4").tofile(q[:-4] + ".stone")
    A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); s = t[F].mean(1); near = np.hypot(*(V[F].mean(1)[:, :2] - HER).T) < 22
    for w, m in (("all", near | True), ("within 22 m of her", near)): print(w, "%.1f %% thick, %.1f %% thin" % (100 * (A * m * (s > .5)).sum() / (A * m).sum(), 100 * (A * m * (s > .15) * (s <= .5)).sum() / (A * m).sum()))
    print("triangles", before, "->", len(F))

#!/usr/bin/env python3
"""tree_moss.py 0.1.0 (small sea life thread, 28 Dec 2026; Gary, 28 Dec, on the garden's moss: "These moss can be reused for grandma coral trees"): a little turf on a giant coral tree.
As on the canyon wall (wall_moss.py) the felt is colour and not shape: it tints the giant's own point colours. No piece, program, picture or triangle more; raised tufts looked stuck on.
She is a living coral, so it is sparse and keeps to what is dead or shaded out: old wood only, the backs of roots and low limbs, in the folds between strands, where silt lies. Never on young tips, the gold strands or the flanks; the tree stays the star.
usage (in engine/godot): raw_of.gd first (a baked giant -> raw blocks), then tree_moss.py <raw in> <raw out> <giant>, then coral_trees_bake.gd <raw out> <folder> <level> no_life"""
import glob, os, struct, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
import first_cave_light as FC
from finger_cushion import step
from ledge_film import noise
from wall_moss import hollow

TURF, DEEP = (.112, .150, .062), (.058, .082, .038)      # linear. A clear soft green: half mixed with her violet it went brown, like dirt (28 Dec)
MOST, HIGH, SEED = .94, 7.5, 5      # how much of her own colour it hides; no higher than this over the sand, m


def life(V, N, C, F, seed=SEED):      # 0 bare to 1 thick; axes of the tree, z up from its foot
    g = np.random.default_rng(seed); wide, mid, small = (noise(g, w)(V) for w in (3.2, 1.3, .35)); near = hollow(V, N, F, .30); far = hollow(V, N, F, .9)
    paint = C[:, :3] ** 2; gold = step(1.5, 2.6, paint[:, 0] / np.maximum(paint[:, 2], 1e-3)); old = step(.12, .02, np.clip(C[:, 3], 0, 1))
    back = step(.35, .85, N[:, 2]); low = step(HIGH, HIGH - 3.5, V[:, 2] + .5 * mid) * step(.15, .7, V[:, 2] + .15 * small)
    want = .75 * back + .55 * np.clip(4 * near, -1, 1) + .35 * np.clip(3 * far, -1, 1) + .85 * wide + .22 * mid + .07 * small - .50
    return step(.10, .42, want) * step(.15, .45, N[:, 2]) * low * old * (1 - gold)


def read(folder, name):
    files = sorted(glob.glob(os.path.join(folder, name + ".part??.raw"))); V, N, C, F, n = [], [], [], [], [0]
    for f in files: v, m, c, t = FC.read(f); V.append(v); N.append(m); C.append(c); F.append(t + n[-1]); n.append(n[-1] + len(v))
    return files, *map(np.concatenate, (V, N, C, F)), n


def turf(src, out, name):
    os.makedirs(out, exist_ok=True); files, V, N, C, F, n = read(src, name); t = life(V, N, C, F); g = np.random.default_rng(SEED + 1)
    tone = np.clip(.6 - .35 * np.clip(4 * hollow(V, N, F, .30), -1, 1) + .18 * noise(g, .7)(V), 0, 1)[:, None]; felt = np.array(DEEP) + tone * (np.array(TURF) - DEEP); K = C.copy(); K[:, :3] = np.sqrt(np.clip(C[:, :3] ** 2 + MOST * t[:, None] * (felt - C[:, :3] ** 2), 0, 1))      # (her colours are kept as square roots)
    for f, a, b in zip(files, n[:-1], n[1:]):      # only the colours change: every other byte stays, so do the coarser levels (.stone)
        q = bytearray(open(f, "rb").read()); k = 8 + (b - a) * 24; to = os.path.join(out, os.path.basename(f)); open(to[:-4] + ".stone", "wb").write(q[k:k + (b - a) * 16]); q[k:k + (b - a) * 16] = K[a:b].astype("<f4").tobytes(); open(to, "wb").write(q)
    A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); s = t[F].mean(1); low = V[F].mean(1)[:, 2] < HIGH; print(name, len(files), "blocks; of her skin below %.1f m %.1f %% is thick turf, %.1f %% thin" % (HIGH, *(100 * (A * low * m).sum() / (A * low).sum() for m in (s > .6, (s > .15) & (s <= .6)))))


if __name__ == "__main__": turf(*sys.argv[1:4])

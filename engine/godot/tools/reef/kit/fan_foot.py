#!/usr/bin/env python3
"""fan_foot.py 0.1.0 (big corals thread, 27 Dec 2026): the last step of every sea fan: a real foot. A sea fan holds on with a crust: the stem flares and runs into the
stone in a few uneven lobes. Ours was one more line of the net (hero_far.py: the foot as a tube with the twigs' four sides), so from 3 m on it stood on the bare rock as a flat pink paper cone.
Here each level's old foot is taken off and the same crust, with as many sides as that level can carry, goes under the stem. Every other point keeps its place, paint and normal; the solid blocks too.
Its lobes run down like the roots of a tree, steeper the farther out, so on a sloping or bumpy stone they end IN the stone and not over it.
usage: fan_foot.py <in dir> <out dir> <new version, as v279> <piece with its old version ...>      (all levels, _fine included)"""
import glob, json, os, re, struct, sys
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
import coral_kit as K, kit_export as X
SIDES = {"_fine": (48, 14), "": (36, 11), "_l1": (30, 8), "_l2": (18, 5), "_l3": (9, 3), "_l4": (6, 2)}      # round the stem, from the stem to the rim
TYPES = {5126: ("<f4", 1), 5123: ("<u2", 65535), 5121: ("u1", 255), 5125: ("<u4", 1)}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
CUT = .046      # of a fan .9 m high: the old foot ends below this (m)


def read(path):
    B = open(path, "rb").read(); n = struct.unpack("<I", B[12:16])[0]; j = json.loads(B[20:20 + n])
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t, top = TYPES[a["componentType"]]; w = WIDE[a["type"]]; t = np.dtype(t)
        x = np.ndarray((a["count"], w), t, B, 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * w, t.itemsize)); return x / top if a.get("normalized") else x.copy()
    out = {m["name"]: ({k: get(i) for k, i in m["primitives"][0]["attributes"].items()}, get(m["primitives"][0]["indices"]).reshape(-1, 3)) for m in j["meshes"]}
    return out


def crust(R, r0, sides, rings, seed, at=(0, 0)):      # -> points, faces, normals, share of the way to the rim. R = mean reach, r0 = the stem's radius
    g = np.random.default_rng(seed); n = 5 + seed % 3; mid = 2 * np.pi * (np.arange(n) + g.uniform(-.36, .36, n)) / n; far = g.uniform(.55, 1.35, n); wide = g.uniform(.34, .60, n); ph = g.uniform(0, 6.28, 6)
    ang = lambda w, m: np.abs((w - m + np.pi) % (2 * np.pi) - np.pi); w = 2 * np.pi * np.arange(sides) / sides
    lobe = lambda w: np.max([f * np.exp(-(ang(w, m) / b) ** 2) for m, f, b in zip(mid, far, wide)], axis=0)
    L = lobe(w); reach = np.maximum(R * (1.55 + .75 * L) * (1 + .05 * np.sin(7 * w + ph[0]) + .035 * np.sin(11 * w + ph[1])), 1.6 * r0); s = np.linspace(0, 1, rings + 1) ** 1.35; P = []
    for u in s:      # steeper the farther out: whatever way the stone leans, a lobe runs INTO it. A wide foot of any one form hung in the air on the first steep stone (27 Dec): it stays slim here, and the crust that spreads over the stone is grown on the stone itself (tools/reef/fan_crust.py)
        q = r0 * .97 + (reach - r0 * .97) * u; y = R * (.52 * np.exp(-u / .085) + (.10 + .34 * L) * (1 - u) - 3.2 * u ** 1.9 + .05 * np.sin(q / R * 5 + 2 * w + ph[2]) * np.sin(5 * w + ph[3]) * min(6 * u, 1))
        P.append(np.c_[at[0] + q * np.cos(w), y * np.ones(sides), at[1] + q * np.sin(w)])
    V = np.concatenate(P); m = len(P); i = np.arange(sides); i2 = (i + 1) % sides
    F = np.concatenate([np.r_[np.c_[k * sides + i, (k + 1) * sides + i2, (k + 1) * sides + i], np.c_[k * sides + i, k * sides + i2, (k + 1) * sides + i2]] for k in range(m - 1)] + [np.c_[np.full(sides, m * sides), i2, i], np.c_[np.full(sides, m * sides + 1), (m - 1) * sides + i, (m - 1) * sides + i2]])
    V = np.r_[V, [[at[0], V[:sides, 1].mean() + .3 * r0, at[1]], [at[0], -3.2 * R, at[1]]]]; N = K.normals(V, F)
    if (N[sides // 2, [0, 2]] @ (V[sides // 2, [0, 2]] - at)) < 0: F = F[:, ::-1]; N = -N
    return V, F, N, np.r_[np.repeat(s, sides), 0, 1]


def one(a, b, name, level, seed, stem_r):
    M = read(a); main = [k for k in M if "_COL_" not in k][0]; at, F = M[main]; P = at["POSITION"].astype(float); size = (P[:, 1].max() / .9) ** .5; cut = CUT * size      # the old foot grew with the root of the height (hero_fan.py F)
    lab = connected_components(csr_matrix((np.ones(3 * len(F)), (F.ravel(), np.roll(F, 1, 1).ravel())), (len(P),) * 2), False)[1]; top = np.full(lab.max() + 1, -9.); np.maximum.at(top, lab, P[:, 1])
    ring = np.linalg.norm(P[:, [0, 2]], axis=1) < .13 * size; old = (P[F, 1].max(1) < cut) | (top[lab[F[:, 0]]] < 2.2 * cut) & ring[F].any(1)      # a foot that is a body of its own goes whole
    stem = ring & (P[:, 1] < 4 * cut); mid, r0 = stem_r; Fk = F[~old]; used = np.unique(Fk); new = np.full(len(P), -1); new[used] = np.arange(len(used))
    R = .038 * size; v, f, n, u = crust(R, r0, *SIDES[level], seed, mid); k = len(used); col = at["COLOR_0"]; root = col[stem][:, :3].mean(0); edge = .70 * root * .75 + .30 * K.srgb("#7d6660"); t = np.clip(u / .5, 0, 1)[:, None]; dip = np.clip(.95 + .35 * v[:, 1:2] / R, .55, 1); C = (root * (1 - t) + edge * t) * np.where(u[:, None] > .05, dip, 1)
    join = lambda key, x: np.r_[at[key][used], x.astype(at[key].dtype)]; row = lambda key: np.tile(np.median(at[key], 0), (len(v), 1))
    uv = join("TEXCOORD_0", row("TEXCOORD_0")) if "TEXCOORD_0" in at else None; uv2 = join("TEXCOORD_1", row("TEXCOORD_1")) if "TEXCOORD_1" in at else None
    X.glb(b, name, join("POSITION", v), np.r_[new[Fk], f + k], join("NORMAL", n), join("COLOR_0", np.c_[C, np.ones(len(C))] if col.shape[1] == 4 else C), [(m["POSITION"], g) for q, (m, g) in M.items() if "_COL_" in q] or None, uv, uv2)
    return "%s: %d faces of the old foot off, %d on, stem %.0f mm, reach %.0f mm" % (os.path.basename(b), old.sum(), len(f), 1e3 * r0, 1e3 * R)


def stem_of(path):      # where the stem stands and how thick it is, read from the fullest net and used by all levels
    P = [v for k, v in read(path).items() if "_COL_" not in k][0][0]["POSITION"].astype(float); size = (P[:, 1].max() / .9) ** .5; q = P[(np.linalg.norm(P[:, [0, 2]], axis=1) < .06 * size) & (P[:, 1] > 1.25 * CUT * size) & (P[:, 1] < 2.1 * CUT * size)][:, [0, 2]]
    mid = (q.max(0) + q.min(0)) / 2; return mid, np.percentile(np.linalg.norm(q - mid, axis=1), 60)


if __name__ == "__main__":
    src, out, ver = sys.argv[1:4]; os.makedirs(out, exist_ok=True)
    for piece in sys.argv[4:]:
        seed = sum(map(ord, re.sub(r"_(pink|lavender|amber|red|violet|orange|rose|coral)?_?v\d+\w*$", "", piece)))      # one shape, one foot, whatever its paint
        st = stem_of(os.path.join(src, piece + ".glb"))
        for lv in SIDES:
            a = os.path.join(src, piece + lv + ".glb")
            if os.path.exists(a): nm = re.sub(r"_v\d+\w*$", "_" + ver, piece) + lv; print(one(a, os.path.join(out, nm + ".glb"), nm, lv, seed, st))

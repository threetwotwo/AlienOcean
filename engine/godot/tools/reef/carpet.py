#!/usr/bin/env python3
"""Carpet 0.1.0 (reef thread, 25 Dec 2026): the low life that covers a garden's stones between its big corals. Gary: "the scene/assets look unfinished. Compared to a movie still".
In a film's reef, and in a living one, hardly any stone is bare: small colonies grow side by side until they touch, and stone shows only in the dark gaps between them.
Grown on the stone's own surface, so nothing floats: the skin of the stone inside a patch is taken over, divided finely, and rises where bodies stand on it; at the patch's edge it dives back into the stone.
  patches   the surface is shared out among seeds (nearest seed, border bent by noise); a patch is one colony: one kind, one paint. Between two patches a gap stays, and there the stone is seen, in shade
  kinds     knobs: small round fingers side by side     cushions: fist-sized soft domes. What is flatter than 2 cm is painted in the stone's own maps, not made here
  paint     one family a stone, or two where the big corals on it are of two; the family of those corals, much darker and duller, so that those lead; tops a little lighter than the hollows. Never a colour of its own
  where     all over the stone but its undersides, highest in a ring round the big corals' feet (low at the stem itself, so that it stays seen) and along the sand; at an edge whole bodies stand alone and get smaller, none is cut. Places that must stay free: --free. Low (under 8 cm): --low
usage: carpet.py scene.json OUT_DIR VERSION [--free="x,y,z,r x,y,z,r"] [--stones name|#n ...] [--family stone=lilac,#8=teal+rose,...]
writes kf_carpet_<n>_<version>.glb with levels, and OUT_DIR/carpet.json: entries for the scene's "reef" list"""
import glob, argparse, base64, json, os, struct, sys
import numpy as np, fast_simplification
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "kit"))
import kit_export as X
GODOT = os.path.normpath(os.path.join(HERE, "../..")); STONES = "assets/world/lagoon_keyframe/style_nemo/baked/%s.glb"; FILES = "assets/world/lagoon_keyframe/style_nemo/%s.glb"
KIND = {"knobs": dict(gap=.034, high=.046, sharp=1.6), "cushions": dict(gap=.066, high=.050, sharp=1.2)}      # m between bodies, m high, how round-shouldered a body is
SAND = .03      # m over the sand: nothing grows there, the current scours it
GAP = .003      # m: half the bare seam between two patches
FAMILY = {"rose": "rose", "pink": "rose", "salmon": "rose", "teal": "teal", "mint": "teal", "green": "teal", "sage": "teal", "gold": "gold", "ochre": "gold", "cream": "gold", "lilac": "lilac", "violet": "lilac", "bluebell": "lilac", "lavender": "lilac"}
PAINT = {"rose": ("#9c5e6d", "#d09ca2"), "teal": ("#507e6f", "#98c6a1"), "gold": ("#8c7a4e", "#d2be7e"), "lilac": ("#6f65a0", "#aea4d4")}      # from the body to a step over the crown of the stones' own skin (rock thread, 25 Dec): between bushes they lie in shade


def lin(h): c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=1), 1e-12)[:, None]


def step(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)


def noise(P, size, seed, k=4):
    g = np.random.default_rng(seed); f = 0
    for w in size / 1.8 ** np.arange(k): d = unit(g.normal(size=(9, 3))) * (2 * np.pi / w * g.uniform(.6, 1.2, 9))[:, None]; f = f + w ** .7 * np.cos(P @ d.T + g.uniform(0, 6.28, 9)).sum(1)
    return f / (np.std(f) + 1e-9)


def stone(name, at):      # its skin in the scene's frame (z up)
    b = open(os.path.join(GODOT, STONES % name), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; V, F, o = [], [], 0
    def acc(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC3": 3}[a["type"]]; return np.frombuffer(B, {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    for m in [m for m in j["meshes"] if not m.get("name", "").endswith("_TRI")]:      # (the solid copy is coarser: bodies grown on it became shards)
        for p in m["primitives"]: v = acc(p["attributes"]["POSITION"]); V.append(v); F.append(acc(p["indices"]).reshape(-1, 3).astype(int) + o); o += len(v)
    V = np.concatenate(V).astype(float); F = np.concatenate(F); M = np.array(at).reshape(3, 4); P = np.c_[V[:, 0], -V[:, 2], V[:, 1]] @ M[:, :3].T + M[:, 3]
    _, i, inv = np.unique((P * 1e4).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); F = inv.ravel()[F]; return P[i], F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]


MAPS = {}
def skin(name, at, P):      # the colour of the stone's own skin near each point (its BC map), or None where it has no map yet
    from PIL import Image
    f = sorted(glob.glob(os.path.join(GODOT, os.path.dirname(STONES), "T_%s_BC[0-9].png" % name)))
    if not f: return None
    if f[-1] not in MAPS: q = Image.open(f[-1]).convert("RGB"); MAPS[f[-1]] = np.asarray(q.resize((512, 512), Image.BOX), float) / 255 if q.width >= 256 else None
    im = MAPS[f[-1]]
    if im is None: return None
    b = open(os.path.join(GODOT, STONES % name), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; p = j["meshes"][0]["primitives"][0]["attributes"]
    def acc(i, k): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; return np.frombuffer(B, "<f4", a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    V, uv = acc(p["POSITION"], 3), acc(p["TEXCOORD_0"], 2) % 1.0; M = np.array(at).reshape(3, 4); C = im[(uv[:, 1] * 511).astype(int), (uv[:, 0] * 511).astype(int)]
    return C[cKDTree(np.c_[V[:, 0], -V[:, 2], V[:, 1]] @ M[:, :3].T + M[:, 3]).query(P, k=12)[1]].mean(1)


def family_of(c):      # the family whose hue is nearest
    a = lambda q: unit((q - q.mean())[None])[0]; return max(PAINT, key=lambda k: a(np.asarray(c)) @ a(np.array([int(PAINT[k][1][i:i + 2], 16) for i in (1, 3, 5)]) / 255))


def normals(V, F): n = np.zeros_like(V); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); [np.add.at(n, F[:, k], f) for k in range(3)]; return unit(n)


def split(V, F, C):      # every triangle in four; C = values carried along
    E = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); E, inv = np.unique(E, axis=0, return_inverse=True); n, m = len(V), len(F); a, b, c = (len(V) + inv.ravel().reshape(3, m))
    return np.r_[V, V[E].mean(1)], np.concatenate([np.c_[F[:, 0], a, c], np.c_[a, F[:, 1], b], np.c_[c, b, F[:, 2]], np.c_[a, b, c]]), np.r_[C, C[E].mean(1)]


def scatter(V, F, gap, g):      # points about gap apart on the skin
    A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 2; n = int(6 * A.sum() / gap ** 2) + 8; i = g.choice(len(F), n, p=A / A.sum()); r = np.sort(g.random((n, 2)), 1); w = np.c_[r[:, 0], r[:, 1] - r[:, 0], 1 - r[:, 1]]
    P = (V[F[i]] * w[:, :, None]).sum(1); keep = np.ones(n, bool); T = cKDTree(P); nb = T.query_ball_point(P, gap * .78)
    for k in range(n):
        if keep[k]: q = np.array(nb[k]); keep[q[q > k]] = False
    return P[keep]


def sand(V):      # the level's own ground under each point (profile.json "ground": a height every metre)
    box = os.path.join(GODOT, "sandboxes/calm_garden"); r = json.load(open(os.path.join(box, "profile.json")))["ground"]; h = np.frombuffer(base64.b64decode(open(os.path.join(box, r["file"])).read()), "<i2").reshape(r["ny"], r["nx"]) / 100
    return ndimage.map_coordinates(h, [(V[:, 1] - r["y0"]) / r["cell"], (V[:, 0] - r["x0"]) / r["cell"]], order=1, mode="nearest")


def bodies(kind, V, N, F, into, feet, scale, g, seed):      # -> how high the skin rises over the stone, how near a body's top a point is (0..1)
    k = KIND[kind]; gap = k["gap"] * scale; S = scatter(V, F, gap, g); i = cKDTree(V).query(S)[1]; rim = into[i] + .02 * g.normal(size=len(S)); S, i, rim = S[rim > .10 * gap], i[rim > .10 * gap], rim[rim > .10 * gap]
    if len(S) < 16: return None
    near = cKDTree(S).query_pairs(1.9 * gap, output_type="ndarray"); L = connected_components(coo_matrix((np.ones(len(near)), (near[:, 0], near[:, 1])), (len(S),) * 2), False)[1]; many = np.bincount(L)[L] >= 16; S, i, rim = S[many], i[many], rim[many]      # a group of sixteen or more, or none: single ones read as litter
    if len(S) < 7: return None
    size = g.uniform(.90, 1.12, len(S)) * (1 + .12 * np.clip(noise(S, .6, seed + 1), -1.2, 1.2)) * (.72 + .28 * step(0, 2.0 * gap, rim)); tall = size * (.80 + .45 * feet[i]) * k["high"] * scale ** .8
    q = V + .08 * gap * np.c_[noise(V, 2.4 * gap, seed + 2, 2), noise(V, 2.4 * gap, seed + 3, 2), noise(V, 2.4 * gap, seed + 4, 2)]; d, j = cKDTree(S).query(q, k=min(5, len(S)))
    x = d / (gap * .56 * size[j]); dome = np.where(x < 1, (1 - np.minimum(x, 1) ** (2 * k["sharp"])) ** .62, 0); h = (dome * tall[j]).max(1); return h, np.clip((dome * size[j]).max(1), 0, 1) ** 1.1


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("scene"); ap.add_argument("out"); ap.add_argument("version"); ap.add_argument("--free", default=""); ap.add_argument("--stones", nargs="*"); ap.add_argument("--family", default=""); ap.add_argument("--low", default="0,0,-9,2.0"); a = ap.parse_args()
    d = json.load(open(a.scene)); os.makedirs(a.out, exist_ok=True); said = dict(x.split("=") for x in a.family.split(",") if x); low_at = np.array([float(x) for x in a.low.split(",")]); free = np.array([[float(x) for x in f.split(",")] for f in a.free.split() if f]).reshape(-1, 4); entries, number = [], 0
    seats, fam, big = [], [], []      # the big corals: where, of which family, how much each counts
    for r in d["reef"]:
        w = next((FAMILY[w] for w in reversed(os.path.basename(r["file"])[:-4].split("_")) if w in FAMILY), None)
        if w: [(seats.append([m[3], m[7], m[11]]), fam.append(w), big.append(np.linalg.norm([m[0], m[4], m[8]]))) for m in r["at"]]
    seats, fam, big = np.array(seats), np.array(fam), np.array(big); near = cKDTree(seats); names = sorted(PAINT)
    for number_, s in enumerate(d["stones"]):
        me = lambda q: q == "#%d" % number_ or s["piece"].endswith(q)      # a stone by its place in the scene, or by the end of its piece's name
        if a.stones and not any(map(me, a.stones)): continue
        V, F = stone(s["piece"], s["at"]); N = normals(V, F); area = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1) / 2; edge = np.sqrt(np.median(area) * 2.31); seed = sum(map(ord, s["piece"])) + number_; g = np.random.default_rng(seed)
        smooth = N.copy(); E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
        for _ in range(int(np.clip((.10 / edge) ** 2, 2, 14))): t = smooth.copy(); np.add.at(t, E[:, 0], smooth[E[:, 1]]); np.add.at(t, E[:, 1], smooth[E[:, 0]]); smooth = unit(t)
        mean = V.copy(); E2 = np.r_[E, E[:, ::-1]]; deg = np.bincount(E2[:, 0], minlength=len(V))[:, None].clip(1)
        for _ in range(int(np.clip((.12 / edge) ** 2 * 2, 4, 40))): mean = np.stack([np.bincount(E2[:, 0], mean[E2[:, 1], c], len(V)) for c in range(3)], 1) / deg
        hollow = ((mean - V) * smooth).sum(1)      # m a point lies under the stone's shape at hand size: its seams
        ground = sand(V)
        wide = np.clip(.055 * np.sqrt(area.sum() / 2) + 1.1, 1.3, 3.0); scale = float(np.clip((area.sum() / 40) ** .22, 1, 1.25))      # patches grow with the stone: a hill far off carries large ones
        cover = step(-.55, -.15, smooth[:, 2] + .05 * noise(V, 1.0, seed)) * step(ground + SAND, ground + SAND + .08, V[:, 2] + .03 * noise(V, .5, seed + 9)); P0 = scatter(V, F, wide, g); warp = V + .13 * wide * np.c_[noise(V, wide, seed + 6), noise(V, wide, seed + 7), noise(V, wide, seed + 8)]
        for x in free: cover *= step(x[3], x[3] + .06, np.linalg.norm(V - x[:3], axis=1))
        q, own = cKDTree(P0).query(warp, k=2); own = own[:, 0]; seam = (q[:, 1] - q[:, 0]) / 2; into = np.minimum(seam - GAP, .25 * (cover - .35) / .65); foot, i_ = near.query(V); ring = .07 + .16 * np.clip(big[i_], .5, 2.0); patchy = noise(V, .55, seed + 21, 2); spots = np.maximum(ring * (1 + .35 * patchy) - foot, np.where((hollow > .012) & (foot < ring + .22), .05, -.05) + .05 * patchy); into = np.minimum(into, spots); feet = np.exp(-(foot / .32) ** 2) - .9 * np.exp(-(foot / .085) ** 2)      # m from the patch's edge inward
        votes = np.zeros((len(P0), len(names)))
        for k, p in enumerate(P0):
            for i in near.query_ball_point(p, 1.8 * wide): votes[k, names.index(fam[i])] += big[i] / (.3 + np.linalg.norm(seats[i] - p))
        rank = np.argsort(-votes.sum(0)); own_ = [names[rank[0]]] + [names[rank[1]]] * int(votes.sum(0)[rank[1]] > .55 * votes.sum(0)[rank[0]]); own_ = next((v.split("+") for q_, v in said.items() if me(q_)), own_); side = noise(P0, 3.5 * wide, seed + 12, 1)
        for k in range(len(P0)): b = votes[k, [names.index(o) for o in own_]] * (1 + .3 * side[k] * np.array([1, -1][:len(own_)])); votes[k] = 0; votes[k, names.index(own_[int(b.argmax())])] = 1
        full = 0.0
        for k in range(len(P0)):
            sel = F[(own[F] == k).any(1) & (into[F] > -.07 * scale).any(1)]
            if len(sel) < 12: continue
            u, inv = np.unique(sel, return_inverse=True); f = inv.reshape(-1, 3); m = into[u].copy(); m[own[u] != k] = -np.maximum(seam[u][own[u] != k], .004); v, c = V[u], np.c_[smooth[u], m, cover[u], feet[u]]
            if (m > .02).sum() < 8: continue
            fine = .0072 * scale ** 1.4; times = int(np.clip(round(np.log2(edge / fine)), 0, 4))
            for _ in range(times): v, f, c = split(v, f, c)
            f = f[(c[f][:, :, 3] > -.05 * scale).any(1)]; u, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3); v, c = v[u], c[u]; n = unit(c[:, :3])
            if len(f) < 40: continue
            kind = g.choice(["knobs", "cushions"]); got = bodies(kind, v, n, f, c[:, 3], c[:, 5], scale, g, seed + 31 * k)
            if got is None: continue
            h, top = got; h = np.where(np.linalg.norm(v - low_at[:3], axis=1) < low_at[3], np.minimum(h, .052), h); rise = h * (h > 0) - .015 * (h <= .001); stay = (h[f] > .001).any(1); used, f = np.unique(f[stay], return_inverse=True); f = f.reshape(-1, 3)
            if len(f) < 200: continue
            v, c, n, rise, top = v[used], c[used], n[used], rise[used], top[used]; p = v + n * rise[:, None]; nn = normals(p, f); full += ((np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) / 2) * ((rise[f].mean(1) > .006) & (n[f][:, :, 2].mean(1) > 0))).sum()
            under = skin(s["piece"], s["at"], (v[c[:, 3] > 0])[::max(1, int((c[:, 3] > 0).sum() / 400))]); mine = family_of(under.mean(0)) if under is not None else names[votes[k].argmax()]      # what stands on a skin is of that skin's colour
            low, high = map(lin, PAINT[mine]); t = np.clip(.95 * top + .08 * noise(v, .45, seed + k), 0, 1)[:, None]; tone = g.uniform(.84, 1.12); col = np.clip((low + (high - low) * t) * tone, 0, 1); col = np.c_[col, np.full(len(col), .5)]
            seat = (v[c[:, 3] > 0]).mean(0); q = p - seat; yup = lambda x: np.c_[x[:, 0], x[:, 2], -x[:, 1]]; q, nn = yup(q), yup(nn); T = cKDTree(q); name = "kf_carpet_%d_%s" % (number, a.version); number += 1; tris = [max(int(len(f) * x), 60) for x in (.50, .16, .045, .013)]
            uv, uv2 = X.cups("polyps", np.full(len(q), .8)); size = np.ptp(q, 0).max(); row = []
            for lv, want in enumerate(tris):
                vv, ff = fast_simplification.simplify(q.astype("f4"), f, target_count=want, agg=5)[:2]; i = T.query(vv, k=3)[1].reshape(len(vv), -1); m_ = nn[i].mean(1); nm = name + ("_l%d" % lv if lv else "")
                X.glb(os.path.join(a.out, nm + ".glb"), nm, vv, ff, unit(m_), col[i].mean(1), None, *((uv[i[:, 0]], uv2[i[:, 0]]) if lv < 2 else (None, None))); row.append(len(ff))
            entries.append({"file": FILES % name, "start": [0, 2, 5, 11], "solid": False, "to": 0, "at": [[1, 0, 0, round(seat[0], 4), 0, 1, 0, round(seat[1], 4), 0, 0, 1, round(seat[2], 4)]], "light": [1.0]})
            print("%-22s %-3d %s %-5s wide %.2f m, triangles %s, rises %.0f to %.0f mm" % (s["piece"], number - 1, mine, kind, size, row, *(1000 * np.percentile(rise[c[:, 3] > .1] if (c[:, 3] > .1).any() else rise, [5, 95]))), flush=True)
        seen = area[(smooth[F][:, :, 2].mean(1) > 0) & ((V[:, 2] - ground)[F].mean(1) > .05)].sum(); print("%s: families %s, scale %.2f, %d %% of its upper side covered" % ("#%d %s" % (number_, s["piece"]), own_, scale, 100 * full / seen), flush=True)
    json.dump(entries, open(os.path.join(a.out, "carpet.json"), "w")); print(len(entries), "patches")


if __name__ == "__main__": main()

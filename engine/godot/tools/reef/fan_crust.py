#!/usr/bin/env python3
"""fan_crust.py 0.2.0 (big corals thread, 27 Dec 2026): the last step of a layout with sea fans near her way: the crust each one holds on with, grown on the real stone of its own seat. A fan's own
foot (kit/fan_foot.py) is slim, because one ready form can't lie on every stone: it hung in the air over the first steep one. This crust starts at the stem and creeps over the stone in a few uneven
lobes; every point lies on the stone's own face, it stops before a drop and before sand. Its lobes end round and thick, as wax that ran and stopped (sharp thin ends read as a torn petal laid on the stone,
garden picture thread), and its outer third takes the colour of the stone.
usage: fan_crust.py scene.json out.json VERSION DIR [--near 5]      (near = metres from her way in) run in engine/godot; DIR = where the new files go; it names fans
that stand at the edge of a drop, where no foot can look right; run it again when a stone or a fan near her way moves"""
import json, os, re, sys
import numpy as np, trimesh
from shapely.geometry import LineString, Point, Polygon
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "kit")]
from carpet import stone, sand
from nest import put
import coral_kit as K, kit_export as X, fan_foot as FF
SIDES = 48; BLUNT, BEAD = .018, .012      # of a fan .9 m high: no end narrower than twice BLUNT, how wide the rounded rim is (m)
ROCK = {"mauve": "#6f6078", "violet": "#6f6078"}      # the coats of the stones; all others are brown
NAME = re.compile(r"kf_fan_(\w+?)_(pink|lavender|amber|red|violet|orange|rose)_v\d+$")


def off_way(p, W):      # metres from her way, seen from above
    d = []
    for a, b in zip(W[:-1], W[1:]): t = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1); d.append(np.linalg.norm(a + t * (b - a) - p))
    return min(d)


def meet(mesh, o, d):      # the first face each line meets: its point and the face's normal, nan where it meets none
    P = np.full((len(o), 3), np.nan); N = P.copy(); hit, ray, tri = mesh.ray.intersects_location(o, d, multiple_hits=False)
    if len(ray): P[ray] = hit; N[ray] = mesh.face_normals[tri]      # (none at all: an empty answer has another shape)
    return P, N


def grow(mesh, M, r0, size, seed):      # -> points, normals, faces (z up, in the place), share of the way out
    up = M[:, 2] / np.linalg.norm(M[:, 2]); g = np.random.default_rng(seed); c, n = meet(mesh, (M[:, 3] + up * .35)[None], -up[None]); c, n = c[0], n[0]
    if not np.isfinite(c).all() or np.linalg.norm(c - M[:, 3]) > .30: return None
    ring = [c + .05 * (np.cos(a) * u + np.sin(a) * v) for u, v in [np.linalg.svd(n[None])[2][1:]] for a in np.linspace(0, 6.28, 13)[:-1]]; q = meet(mesh, np.array(ring) + n * .12, np.tile(-n, (12, 1)))[1]; n = K.unit(n + np.nansum(q, 0))      # the stone's lean round the stem, not one small face's
    u = K.unit(np.cross(n, [.3, .2, .9])); v = np.cross(n, u); k = 5 + seed % 3; mid = 2 * np.pi * (np.arange(k) + g.uniform(-.36, .36, k)) / k; far = g.uniform(.55, 1.35, k); wide = g.uniform(.42, .78, k); ph = g.uniform(0, 6.28, 4)
    w = 2 * np.pi * np.arange(SIDES) / SIDES; ang = np.abs((w[:, None] - mid + np.pi) % (2 * np.pi) - np.pi); L = (far * np.exp(-(ang / wide) ** 4)).max(1); D = np.cos(w)[:, None] * u + np.sin(w)[:, None] * v; want = size * (.074 + .046 * L) * (1 + .09 * np.sin(6 * w + ph[0]) + .05 * np.sin(11 * w + ph[1]))
    S = 40; far_ = np.linspace(0, want.max(), S + 1)[1:]; o = c + (D[:, None] * far_[None, :, None]) + n * .15; P, N = meet(mesh, o.reshape(-1, 3), np.tile(-n, (SIDES * S, 1))); P = P.reshape(SIDES, S, 3); N = N.reshape(SIDES, S, 3); h = (P - c) @ n; step = far_[0]
    bad = ~np.isfinite(h) | (np.abs(np.diff(np.c_[np.zeros(SIDES), h], axis=1)) > 1.6 * step + .004) | (np.nan_to_num(P[..., 2], nan=-99) < sand(np.nan_to_num(P).reshape(-1, 3)).reshape(SIDES, S) + .008)      # a drop, a hole, sand
    end = np.where(bad.any(1), far_[np.maximum(bad.argmax(1) - 1, 0)], 9.); free = np.minimum(want, .92 * end); r = BLUNT * size; xy = np.c_[np.cos(w), np.sin(w)]
    round_ = lambda q: q.buffer(1.2 * r).buffer(-1.2 * r); body = Polygon(xy * free[:, None]); cut = Polygon(xy * np.minimum(.95 * end, 3.)[:, None]); core = Point(0, 0).buffer(1.5 * r0, 32)
    body = round_(body).intersection(cut).buffer(-r).buffer(r, 32).union(core); reach = np.array([body.intersection(LineString([(0, 0), 3 * d])).length for d in xy])      # what is narrower than a thumb goes: also the spike a drop leaves, and with it its neighbours' sides
    if body.geom_type != "Polygon": reach = np.maximum(np.minimum(reach, free), 1.5 * r0)
    for _ in range(2): reach = np.minimum(reach, .5 * reach + .25 * (np.roll(reach, 1) + np.roll(reach, -1)) + .004)
    b = BEAD * size * np.minimum(1, reach / (5 * BEAD * size)); V, share = [], []; inner, outer = (0, .08, .2, .4, .65, .85), (1.9, 1.3, .9, .55, .25, .06, 0)      # rings: shares of the way to the bead, then in widths of the bead from the rim
    for k_, z in [(0, z) for z in inner] + [(1, z) for z in outer]:
        q = .8 * r0 + (reach - 2.2 * b - .8 * r0) * z if k_ == 0 else reach - z * b; t = q / reach; d = (reach - q) / b
        x = np.clip(q / step - 1, 0, S - 1.001); i = x.astype(int); f = (x - i)[:, None]; j = np.arange(SIDES); A, B = P[j, i], P[j, i + 1]; p = np.where(np.isfinite(A), A, c + D * q[:, None]); B = np.where(np.isfinite(B), B, p); p = p * (1 - f) + B * f
        x = np.clip(d, 0, 1); thick = size * (.030 * np.exp(-(q - .8 * r0) / (.016 * size)) + .0085 * np.sqrt(1 - (1 - x) ** 2) + .0040 * np.exp(-((d - 1) / .8) ** 2) * x - .004 * (1 - x) ** 4 + .0024 * np.sin(q / size * 95 + 3 * np.sin(2 * w + ph[2])) * np.sin(8 * w + ph[3] + q / size * 30) * np.clip(d - 1, 0, 1)); V.append(p + n * thick[:, None]); share.append(t)
    RINGS = len(V) - 1
    V = np.concatenate(V); i = np.arange(SIDES); i2 = (i + 1) % SIDES; F = np.concatenate([np.r_[np.c_[k * SIDES + i, (k + 1) * SIDES + i, (k + 1) * SIDES + i2], np.c_[k * SIDES + i, (k + 1) * SIDES + i2, k * SIDES + i2]] for k in range(RINGS)])
    m = np.zeros_like(V); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (fn @ n).sum() < 0: F = F[:, ::-1]; fn = -fn
    for a in range(3): np.add.at(m, F[:, a], fn)
    return V, m / (np.linalg.norm(m, axis=1)[:, None] + 1e-12), F, np.concatenate(share), reach, (end < .09 * size).mean()


def main():
    scene, out, ver, to = sys.argv[1:5]; near = float(sys.argv[6]) if "--near" in sys.argv else 5.; s = json.load(open(scene)); os.makedirs(to, exist_ok=True); W = np.array(json.load(open(os.path.join(os.path.dirname(scene), "profile.json")))["ways"]["in"])[:, :2]; k = 0; jobs = []
    s["reef"] = [r for r in s["reef"] if "kf_fan_crust_" not in r["file"]]; kept = {}
    for r in s["reef"]:
        q = NAME.search(r["file"][:-4]); jobs += [(q, r["file"], a, r.get("light", [1.] * len(r["at"]))[i]) for i, a in enumerate(r["at"]) if off_way(np.array([a[3], a[7]]), W) < near] if q else []
    for q, file, a, light in jobs:
        k += 1; M = np.array(a, float).reshape(3, 4); big = np.linalg.norm(M[:, 0]); soup = []
        for x in s["stones"]:
            key = (x["piece"], tuple(x["at"]))
            if key not in kept: V, F = stone(*key); kept[key] = V, F, V[F].min(1), V[F].max(1)
            V, F, lo, hi = kept[key]; m = ((lo < M[:, 3] + .5) & (hi > M[:, 3] - .5)).all(1); soup.append(V[F[m]])
        T = np.concatenate(soup); own = np.repeat(np.arange(len(soup)), [len(q_) for q_ in soup]); rock = ROCK.get(s["stones"][own[np.linalg.norm(T.mean(1) - M[:, 3], axis=1).argmin()]].get("coat"), "#7a6040") if len(T) else ""; name = "kf_fan_crust_%s%d_%s" % (q[2], k, ver)
        if not len(T): print(name, "NO STONE at", M[:, 3].round(2).tolist()); continue
        A = FF.read(file); at = [v for n_, v in A.items() if "_COL_" not in n_][0][0]; P = at["POSITION"].astype(float); size = (P[:, 1].max() / .9) ** .5 * big; mid, r0 = FF.stem_of(file); low = (np.linalg.norm(P[:, [0, 2]], axis=1) < .05 * size / big) & (P[:, 1] > .05) & (P[:, 1] < .12); root = np.median(at["COLOR_0"][low][:, :3], 0)
        b = grow(trimesh.Trimesh(T.reshape(-1, 3), np.arange(3 * len(T)).reshape(-1, 3), process=False), M, r0 * big, size, k + 11)
        if b is None: print(name, "THE STEM MEETS NO STONE at", M[:, 3].round(2).tolist()); continue
        V, N, F, t, reach, edge = b; V = V - M[:, 3]; turn = lambda x: np.c_[x[:, 0], x[:, 2], -x[:, 1]]; e = np.clip((t - .50) / .42, 0, 1)[:, None]; e = e * e * (3 - 2 * e); C = root * (1 - e) + (.12 * root + .88 * K.srgb(rock)) * e; C = C * (1 + .16 * K.mottle(V / size * 3))[:, None]      # old and grown over toward the rim
        X.glb(os.path.join(to, name + ".glb"), name, turn(V), F, turn(N), np.c_[C, np.ones(len(C))], None, np.c_[np.full(len(V), .0126), np.zeros(len(V))], np.c_[np.full(len(V), 1.5), np.zeros(len(V))]); put(s, "assets/world/lagoon_keyframe/style_nemo/%s.glb" % name, [0], np.eye(3), M[:, 3]); s["reef"][-1]["light"] = [light]
        print(name, "at", M[:, 3].round(2).tolist(), "reach %.0f to %.0f mm" % (1e3 * reach.min(), 1e3 * reach.max()), "AT A DROP: move the fan back from the edge" if edge > .2 else "", flush=True)
    json.dump(s, open(out, "w"))


if __name__ == "__main__": main()

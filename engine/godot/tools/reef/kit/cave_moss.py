#!/usr/bin/env python3
"""cave_moss.py 0.2.0 (small sea life thread, 28 Dec 2026; Gary: "Cave mosses", "Real photos are the bar now"): what grows on the rocks of a dim sea cave, worked out from the light.
In real caves the light decides: green turf only where sun falls in, a thin rose and dark red crust in the half dark, bare rock behind (23 photos and two studies, reference/real_caves_dec28/SOURCES.md).
One reusable rock stands in many places, so the growth is not on its mesh but in a map of that one place: one channel, A = .5 bare, above it turf and below it crust, the farther the thicker (so neither has a rim of the other). The rock's shader mixes it in from a map it reads already.
usage (in engine/godot): cave_moss.py <rocks.json> <folder with vol.f16 + vol.json> <out> [rows, e.g. 0,21; "none" for the small stones alone]
writes moss_<row>.png (2048, grey), the rock's own layered map T_<piece>_RC5_<map>.png with the moss in its fourth channel (tools/rock_cast/stone_skin.py makes the other three), prints how much of each rock wears what, and rocks_moss.json: the same level with its "rubble" rows parted by light, "moss" .22 crust or .90 turf (small stones lie any side up, so their shader lets it grow on whatever faces up)
The light: the place's own grid (tools/blockout/place_light.py) for what comes from all sides, and rays to the sun over its day for where its patches fall. Run it again when rocks or light change."""
import json, os, struct, sys, time
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, map_coordinates
HERE = os.environ.get("KIT") or os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, ".."), os.path.join(HERE, "../../blockout")]
from finger_cushion import step
from ledge_film import noise

BAKED, LIFT, SIDE, WIDE, SUN = "assets/world/lagoon_keyframe/style_nemo/baked", 2.4, 2048, 512, 2e4      # the water's surface stands 2.4 over the garden's zero (LagoonWaterField.SURFACE_Y); growth is worked out at 512 and finished with the rock's own grain at 2048
Z_UP = np.array([[1., 0, 0], [0, 0, -1], [0, 1, 0]])      # a glb's y up -> the garden's z up


def rock(piece):
    b = open(os.path.join(BAKED, piece + ".glb"), "rb").read(); L = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + L]); data = b[28 + L:]; p = j["meshes"][0]["primitives"][0]
    def get(k):
        a = j["accessors"][k]; v = j["bufferViews"][a["bufferView"]]; w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
        return np.frombuffer(data, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    q = p["attributes"]; return get(q["POSITION"]) @ Z_UP.T, get(q["NORMAL"]) @ Z_UP.T, get(q["TEXCOORD_0"]).astype("f8"), get(p["indices"]).reshape(-1, 3).astype(np.int64)


def spread(uv, F, val, n):      # the points' values laid out on the rock's map: every triangle filled with points closer than a pixel, the gaps from their nearest
    t = uv[F] * n; side = np.linalg.norm(t - np.roll(t, 1, 1), axis=2).max(1); m = np.clip(np.ceil(1.6 * side).astype(int), 1, 80); out = np.zeros((n, n, val.shape[1]), "f4"); has = np.zeros((n, n), bool)
    for k in np.unique(m):
        a, b = np.meshgrid(np.arange(k + 1) / k, np.arange(k + 1) / k); s = a + b <= 1.0001; w = np.stack([1 - a[s] - b[s], a[s], b[s]], 1); f = F[m == k]
        for f in np.array_split(f, len(f) * len(w) // 3000000 + 1):
            p = np.clip((np.einsum("kc,fcd->fkd", w, uv[f]) * n).astype(int), 0, n - 1).reshape(-1, 2); out[p[:, 1], p[:, 0]] = np.einsum("kc,fcd->fkd", w, val[f]).reshape(-1, val.shape[1]); has[p[:, 1], p[:, 0]] = True
    i = distance_transform_edt(~has, return_distances=False, return_indices=True); return out[i[0], i[1]], has


def grow(p, n, sun, sky, to, seed=5):      # -1 full crust .. 0 bare .. 1 full turf, by powers of ten of the light: the open reef has 4.4; turf lives down to about a fortieth of that, crusts to about a thousandth
    g = np.random.default_rng(seed); wide, mid, small, other = (noise(g, w) for w in (3.2, .9, .28, 1.7)); wide, mid, small, other = wide(p), mid(p), small(p), other(p + 40.)
    E = np.log10(10 ** sky + SUN * sun); up = n[:, 2]
    crust = step(1.35, 2.3, E + .45 * wide + .30 * mid - .25 * step(.3, .9, up)) * step(-.45, .45, .7 * other + .45 * mid + .30 * small) * (1 - .75 * step(2.5, 3.1, E))      # broken into patches: half the stone stays bare even where it could grow. In the sun turf takes its place
    air = step(2.1, 2.9, sky + .20 * wide + .20 * mid)      # beside an opening light comes from all sides: there it also grows on steep faces and hangs under the rim (0.2.0)
    face = np.maximum(np.maximum(up, .9 * (n @ to)), .62 * air)
    turf = step(1.95, 2.85, E + .30 * wide + .28 * mid + .15 * small + .35 * up) * step(-.05, .45, face) * step(-1.05, .10, .6 * wide + .5 * mid + .3 * small)
    bald = step(3.5, 4.0, E) * step(-.22, -.62, .45 * mid + .40 * small + .30 * wide)      # where the sun stands longest the grazers keep a few places short, never a whole face: bare stone in full sun burns white, and a cave's lit rock is darker than its sand (Gary 29 Dec: "Moss work?")
    turf = turf * (1 - .30 * bald)
    turf = np.maximum(turf, (.84 + .12 * small + .10 * mid) * step(2.2, 2.75, E) * step(-.25, .20, face))      # between the cushions a closed brown film
    near = smooth(p, (turf > .08).astype(float), .20)      # a hand's breadth of bare stone between the two: where they met, a seam ran across the rock
    return np.where(turf > .04, turf, -.40 * crust * step(.10, .0, near) * step(.04, .0, turf))


def spots(p, has, near):      # where on the rock every pixel of the full map lies
    P = np.zeros((WIDE, WIDE, 3), "f4"); P[has] = p; P = P[near[0], near[1]]; return np.stack([np.asarray(Image.fromarray(P[..., k]).resize((SIDE, SIDE), Image.BILINEAR)) for k in range(3)], -1)


def suns(at, many=42):      # the sun's way over the day round the hour the place is lit at, bent by the water's surface: growth remembers every day, not one moment. Many places of it: with seven, the edge of each one's shade stood in the moss as a jagged seam (28 Dec)
    s = np.array([at[0], -at[2], at[1]]); e = np.arcsin(s[2]); a = np.arctan2(s[1], s[0]); k = np.arange(many) + .5; r = np.sqrt(k / many); f = k * 2.39996
    return [np.array([np.cos(q) * np.cos(b), np.cos(q) * np.sin(b), np.sin(q)]) for q, b in zip(e + .17 * r * np.sin(f), a + .75 * r * np.cos(f))]


def smooth(p, v, m):      # the mean of v within about m metres on the rock, across the seams of its map
    c = np.floor(p / m).astype(int); c -= c.min(0); w = c.max(0) + 1; key = np.ravel_multi_index(c.T, w); u, i = np.unique(key, return_inverse=True); n = np.bincount(i); at = np.stack([np.bincount(i, p[:, k]) / n for k in range(3)], 1); mean = np.bincount(i, v) / n
    d, q = cKDTree(at).query(p, k=min(12, len(at)), workers=2); g = n[q] * np.exp(-(d / m) ** 2); return (g * mean[q]).sum(1) / np.maximum(g.sum(1), 1e-9)


if __name__ == "__main__":
    import trimesh
    cups = np.concatenate([np.load(f)[:, :3] for f in sys.argv.pop(sys.argv.index("--cups") + 1).split(",")]) if "--cups" in sys.argv else None; sys.argv = [q for q in sys.argv if q != "--cups"]      # what cave_cups.py grew: no coral stands on clean rock, a crust lies under each colony and runs out a hand or two beyond it
    src, light, out = sys.argv[1:4]; rows = None if len(sys.argv) < 5 else [] if sys.argv[4] == "none" else [int(x) for x in sys.argv[4].split(",")]; os.makedirs(out, exist_ok=True); t0 = time.time(); S = json.load(open(src))["stones"]; H = {}
    for s in S: H.setdefault(s["piece"], rock(s["piece"]))
    M = [np.array(s["at"]).reshape(3, 4) for s in S]; big = [i for i, s in enumerate(S) if "drip" not in s["piece"]]
    n = np.cumsum([0] + [len(H[S[i]["piece"]][0]) for i in big]); every = trimesh.Trimesh(np.concatenate([H[S[i]["piece"]][0] @ M[i][:, :3].T + M[i][:, 3] for i in big]), np.concatenate([H[S[i]["piece"]][3] + a for i, a in zip(big, n)]), process=False)
    from trimesh.ray.ray_pyembree import RayMeshIntersector; rays = RayMeshIntersector(every)
    J = json.load(open(os.path.join(light, "vol.json"))); gx, gy, gz = J["n"]; vol = np.fromfile(os.path.join(light, "vol.f16"), "<f2").reshape(6, gy, gz, gx, 4).astype("f4"); soft = (vol[..., :3] @ [.2, .6, .2]).mean(0); wet = vol[0, ..., 3]
    def glow(p):
        c = [(p[:, 2] + LIFT - J["org"][1]) / J["up"], (-p[:, 1] - J["org"][2]) / J["across"], (p[:, 0] - J["org"][0]) / J["across"]]; return map_coordinates(soft, c, order=1, mode="nearest") / np.maximum(map_coordinates(wet, c, order=1, mode="nearest"), .05)
    print("ready %.0f s" % (time.time() - t0))
    D = json.load(open(src)); parted, count = [], [0, 0, 0]
    for r in D.get("rubble", []):
        at = np.array(r["at"]).reshape(-1, 3, 4); p = at[:, :, 3] + [0, 0, .35]; sun = sum((~rays.intersects_any(p, np.tile(d, (len(p), 1)))) * d[2] for d in suns(J["sun"])) / 42; E = np.log10(np.maximum(glow(p) + SUN * sun, 1e-3)); kind = (E > 1.9).astype(int) + (E + .15 * noise(np.random.default_rng(3), 2.5)(p) > 3.38)
        for j, m in enumerate((0, .22, .90)):
            k = np.nonzero(kind == j)[0]; count[j] += len(k)
            if len(k): parted.append({**{q: v for q, v in r.items() if q != "moss"}, "at": [r["at"][x] for x in k], **({"moss": m} if m else {})})
    D["rubble"] = parted
    for i in big: D["stones"][i]["moss"] = 1.0; D["stones"][i].setdefault("map", str(i))
    json.dump(D, open(os.path.join(out, "rocks_moss.json"), "w"), separators=(",", ":")); print("small stones: %d bare, %d crust, %d turf" % tuple(count))
    for i in rows if rows is not None else big:
        s = S[i]; V, N, uv, F = H[s["piece"]]; R = M[i][:, :3]; k = np.linalg.norm(R[:, 0]); f, has = spread(uv, F, np.c_[V @ R.T + M[i][:, 3], N @ R.T / k], WIDE); p, nn = f[has][:, :3].astype("f8"), f[has][:, 3:].astype("f8"); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        sun = np.zeros(len(p))
        S_ = suns(J["sun"])
        for d in S_:
            face = nn @ d; c = np.nonzero(face > .02)[0]; free = ~rays.intersects_any(p[c] + .06 * nn[c] + .02 * d, np.tile(d, (len(c), 1))); sun[c] += free * face[c] / len(S_)
        sun = smooth(p, sun, .22); sky = np.log10(np.maximum(glow(p + .9 * nn), 1e-3)); np.savez_compressed(os.path.join(out, "at_%d.npz" % i), p=p.astype("f4"), n=nn.astype("f4"), sun=sun.astype("f4"), sky=sky.astype("f4"), has=has)
        a = grow(p, nn, sun, sky, S_[0]);
        if cups is not None: d = cKDTree(cups).query(p, distance_upper_bound=2.)[0]; e = np.random.default_rng(6); a = np.where(a > .04, a, np.minimum(a, -.62 * step(.62, .06, np.minimum(d, 9.) + .22 * noise(e, .45)(p) + .10 * noise(e, .16)(p))))
        A = np.zeros((WIDE, WIDE), "f4"); A[has] = a; j_ = distance_transform_edt(~has, return_distances=False, return_indices=True); A = A[j_[0], j_[1]]
        rc = np.asarray(Image.open(next(q for q in (os.path.join(BAKED, "T_%s_RC%d.png" % (s["piece"], k_)) for k_ in (4, 5)) if os.path.exists(q))).convert("RGB").resize((SIDE, SIDE), Image.BOX)).astype("f4") / 255; A = np.array(Image.fromarray(A).resize((SIDE, SIDE), Image.BICUBIC))
        thick = np.abs(A); live = thick > .01; q = spots(p, has, j_)[live]; g = np.random.default_rng(9); tuft = np.zeros_like(A); tuft[live] = .55 * noise(g, .17)(q) + .45 * noise(g, .07)(q)
        thick = np.clip(thick + (.42 * tuft + .55 * (rc[..., 1] - .5) + .35 * (.45 - rc[..., 0])) * np.clip(5 * thick * (1.25 - thick), 0, 1), 0, 1); fine = np.zeros_like(A); fine[live] = .4 * noise(g, .13)(q) + .35 * noise(g, .06)(q) + .35 * noise(g, .035)(q); thick *= np.clip(.88 + .24 * fine, .55, 1); A = .5 + .5 * np.sign(A) * thick      # it thins out in tufts that follow the stone's own pits and seams: one closed skin with a sharp rim looked cut out and laid on (the caves thread, 28 Dec). Its thickness goes up and down inside too, which the shader draws as light and dark: on smooth layered stone an even mat looked like paint
        Image.fromarray((A * 255).astype("u1")).save(os.path.join(out, "moss_%d.png" % i)); own = "T_%s_RC5_%s.png" % (s["piece"], s.get("map", i))
        base = next((q for q in (own, "T_%s_RC5.png" % s["piece"], "T_%s_RC4.png" % s["piece"]) if os.path.exists(os.path.join(BAKED, q))), own)      # (a rock made for one place has its bands in its only map)
        if os.path.exists(os.path.join(BAKED, base)): m = Image.open(os.path.join(BAKED, base)).convert("RGB"); m.putalpha(Image.fromarray((A * 255).astype("u1")).resize(m.size, Image.BOX)); m.save(os.path.join(out, own), compress_level=6)
        print("   crust %.0f %%, turf %.0f %%" % (100 * (a < -.2).mean(), 100 * (a > .3).mean()))
        print("%2d %-16s sun reaches %4.1f %%  soft light (powers of ten) %s  %.0f s" % (i, s["piece"], 100 * (sun > .1).mean(), np.percentile(sky, [5, 25, 50, 75, 95]).round(2), time.time() - t0), flush=True)

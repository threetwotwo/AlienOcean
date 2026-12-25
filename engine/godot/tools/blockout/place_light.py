#!/usr/bin/env python3
"""The light of a place with real rock, worked out once and kept (water and light thread, 24 Dec 2026).
  1. godot --headless --path . --script res://tools/blockout/place_light_in.gd -- res://sandboxes/canyons/profile.json <work folder> 11
  2. python3 tools/blockout/place_light.py sandboxes/canyons/profile.json <work folder>
  3. godot --headless --path . --script res://tools/blockout/place_light_out.gd -- <work folder> res://assets/world/canyons/light.res
Rays through the level's own rock and ground: sun through the holes in its roof, sky, the glow of the water, light thrown back from wall to wall (place_light.cpp). Run it again when the rock has changed.
Needs g++, numpy, scipy. About two minutes."""
import base64, json, os, struct, subprocess, sys, time
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, map_coordinates
HERE = os.path.dirname(os.path.abspath(__file__)); prof, work = sys.argv[1:3]; opt = dict(a.lstrip("-").split("=") for a in sys.argv[3:])
C, GS, GY, RAYS, PASSES = float(opt.get("cell", .5)), float(opt.get("across", 1.25)), float(opt.get("up", 1.25)), int(opt.get("rays", 160)), int(opt.get("passes", 4))
ROCK = [float(x) for x in opt.get("rock", ".34,.30,.33").split(",")]      # the mean paint of the drawn rock
half = lambda a: np.minimum(a, 65000).astype("<f2")      # a half number ends at 65,504: one sunlit spot over it became endless light, and the whole picture black
t0 = time.time(); L = json.load(open(os.path.join(work, "light.json"))); rec = json.load(open(prof)); Y0, WY = L["y0"], L["water_y"]
tri = np.fromfile(os.path.join(work, "rock.f32"), "<f4").reshape(-1, 3, 3); lo, hi = tri.min((0, 1)), tri.max((0, 1)); lo[1] += Y0; hi[1] += Y0

own = rec
while "ground" not in own: prof = os.path.join(HERE, "..", "..", own["base"].removeprefix("res://")); own = json.load(open(prof))      # a level that stands on another one's ground
g = own["ground"]; gz = np.frombuffer(base64.b64decode(open(os.path.join(os.path.dirname(prof), os.path.basename(g["file"]))).read()), "<i2").reshape(g["ny"], g["nx"]) / 100.0
col = lambda x: np.clip(np.round((x - g["x0"]) / g["cell"]).astype(int), 0, g["nx"] - 1); row = lambda y: np.clip(np.round((y - g["y0"]) / g["cell"]).astype(int), 0, g["ny"] - 1); low = max(lo[1] - Y0 - 1, float(gz[row(-hi[2]):row(-lo[2]) + 1, col(lo[0]):col(hi[0]) + 1].min()))      # the deepest sand under it, but not the open sea's floor beside it: 1 m under the lowest rock at most
o = np.array([lo[0] - 2, min(-23.0, low - 1.5) + Y0, lo[2] - 2]); n = np.array([int((hi[0] + 2 - o[0]) / C) + 1, int((WY + 1 - o[1]) / C) + 1, int((hi[2] + 2 - o[2]) / C) + 1])      # x, y, z cells
kind = np.zeros((n[1], n[2], n[0]), np.uint8)
xs, zs = o[0] + np.arange(n[0]) * C, o[2] + np.arange(n[2]) * C; X, Z = np.meshgrid(xs, zs)
top = map_coordinates(gz, [(-Z - g["y0"]) / g["cell"], (X - g["x0"]) / g["cell"]], order=1, mode="nearest") + Y0; ys = o[1] + np.arange(n[1]) * C
# the rock's skin: points close together on every triangle, the cells they fall in; what the open water can't reach behind it is rock too
e1, e2 = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]; side = np.maximum(np.linalg.norm(e1, axis=1), np.maximum(np.linalg.norm(e2, axis=1), np.linalg.norm(e2 - e1, axis=1))); m = np.clip(np.ceil(side / (.45 * C)).astype(int), 1, 60)
for k in np.unique(m):
    q = tri[m == k]; a, b = np.meshgrid(np.arange(k + 1) / k, np.arange(k + 1) / k); s = a + b <= 1.0001; a, b = a[s], b[s]
    for q in np.array_split(q, len(q) * len(a) // 4000000 + 1):
        p = (q[:, None, 0] + (q[:, 1] - q[:, 0])[:, None] * a[None, :, None] + (q[:, 2] - q[:, 0])[:, None] * b[None, :, None]).reshape(-1, 3); i = np.round((p + [0, Y0, 0] - o) / C).astype(int); ok = ((i >= 0) & (i < n)).all(1); i = i[ok]; kind[i[:, 1], i[:, 2], i[:, 0]] = 1
kind[ys[:, None, None] < top[None]] = 2
lab, _ = label(kind == 0); up = min(int((WY - .3 - o[1]) / C), n[1] - 1); open_ = np.unique(lab[up][kind[up] == 0]); sizes = np.bincount(lab.ravel()); open_ = open_[sizes[open_] > 2000]; wet = np.isin(lab, open_); kind[(kind == 0) & ~wet] = 1
print("solid %.0f %% of %s cells, %.0f s" % (100 * (kind > 0).mean(), "x".join(map(str, n)), time.time() - t0))
dist = (distance_transform_edt(kind == 0) * C).astype("<f4"); sm = gaussian_filter((kind > 0).astype("f4"), 1.3); G = -np.stack(np.gradient(sm), -1)[..., [2, 0, 1]]; G /= np.maximum(np.linalg.norm(G, axis=-1, keepdims=True), 1e-9); nr = np.round(G * 120).astype(np.int8)
# the points: a point just inside the rock is moved out onto its face
go = np.array([lo[0] + .5, min(-20.5, low) + Y0, lo[2] + .5]); gn = np.array([int((hi[0] - go[0]) / GS) + 1, int((WY - .1 - go[1]) / GY) + 1, int((hi[2] - go[2]) / GS) + 1])
J, K, I = np.meshgrid(*[np.arange(q) for q in (gn[1], gn[2], gn[0])], indexing="ij"); pos = np.stack([go[0] + I * GS, go[1] + J * GY, go[2] + K * GS, np.ones(I.shape)], -1).reshape(-1, 4).astype("<f4"); c = np.clip(np.round((pos[:, :3] - o) / C).astype(int), 0, n - 1)
d_in, near = distance_transform_edt(kind > 0, return_indices=True); inside = kind[c[:, 1], c[:, 2], c[:, 0]] > 0; dd = d_in[c[:, 1], c[:, 2], c[:, 0]] * C; q = near[:, c[:, 1], c[:, 2], c[:, 0]]
move = inside & (dd < .9 * GS); pos[move, :3] = np.stack([o[0] + q[2] * C, o[1] + q[0] * C, o[2] + q[1] * C], 1)[move]; pos[inside & ~move, 3] = 0
print("points %s, %.0f %% in the water, %.0f s" % ("x".join(map(str, gn)), 100 * pos[:, 3].mean(), time.time() - t0))
sand = np.array(L["sand_nits"]) * np.pi / (np.array(L["sun_e"]) * np.exp(-np.array(L["sun_loss"]) * (WY - L["floor_y"])) + np.array(L["sky_e"]) * np.exp(-np.array(L["loss"]) * (WY - L["floor_y"])))
head = struct.pack("<3i4f3i5f2if", *map(int, n), *o, C, *map(int, gn), *go, GS, GY, RAYS, PASSES, WY) + struct.pack("<18f", *L["sun"], *L["sun_e"], *L["sun_loss"], *L["sky_e"], *L["loss"], *L["glow"]) + struct.pack("<7f", L["glow_g"], *ROCK, *np.clip(sand, .1, .8))
lf = os.path.join(HERE, "..", "..", "world_dress", "light", str(rec.get("light", "")) + ".json"); rooms = [q for q in (json.load(open(lf)).get("rooms", []) if os.path.exists(lf) else []) if "scatter" in q]      # one silty room a place
head += struct.pack("<5f", rooms[0]["at"][0], WY + rooms[0]["at"][2], -rooms[0]["at"][1], rooms[0]["r"], rooms[0]["scatter"]) if rooms else struct.pack("<5f", 0, 0, 0, 0, 1)
b = os.path.join(work, "place_light"); subprocess.run(["g++", "-O3", "-march=native", "-ffast-math", "-fopenmp", "-std=c++17", "-o", b, os.path.join(HERE, "place_light.cpp")], check=True)
with open(os.path.join(work, "in.bin"), "wb") as f:
    f.write(head)
    for a in (kind, dist, nr, pos): f.write(np.ascontiguousarray(a).tobytes())
subprocess.run([b, os.path.join(work, "in.bin"), os.path.join(work, "out.bin")], check=True)
v = np.fromfile(os.path.join(work, "out.bin"), "<f4"); P = int(gn.prod()); vol = v[:P * 24].reshape(6 * gn[1], gn[2], gn[0], 4)
# the water's own light: the mean of all directions as a share of the open water's at that depth (what its brightest twentieth gets)
A = vol[:gn[1], ..., 3] > .5; M = np.where(A[..., None], vol[..., :3].reshape(6, gn[1], gn[2], gn[0], 3).mean(0), 0); opn = np.array([np.percentile(M[j][A[j]], 95, axis=0) if A[j].sum() > 20 else [np.nan] * 3 for j in range(gn[1])])
for j in range(gn[1]): opn[j] = opn[j] if np.isfinite(opn[j]).all() else np.nanmin(opn, 0)
opn = gaussian_filter(opn, (1.5, 0), mode="nearest"); M = np.minimum(M / opn[:, None, None], 1.2)
def spread(rgb, a, n=3):      # rock beside water takes its neighbours' light, faintly: what is read between a point in water and one in rock is the water's
    out, w = rgb * a[..., None], a.astype("f4")
    for _ in range(n):
        s, sw = np.zeros_like(out), np.zeros_like(w)
        for ax in range(3):
            for d_ in (1, -1): s += np.roll(out, d_, ax); sw += np.roll(w, d_, ax)
        new = (w <= 0) & (sw > 0); out[new] = s[new] / sw[new][:, None] * .1; w[new] = .1
    return np.concatenate([out, w[..., None]], -1)
half(np.stack([spread(vol.reshape(6, gn[1], gn[2], gn[0], 4)[f][..., :3], A) for f in range(6)])).tofile(os.path.join(work, "vol.f16")); half(spread(M, A)).tofile(os.path.join(work, "glow.f16")); np.savez_compressed(os.path.join(work, "look.npz"), kind=kind, beam=(v[P * 24:].reshape(kind.shape) * 255).astype(np.uint8), o=o, c=C)
json.dump({"org": [float(go[0]), float(go[1]), float(go[2])], "across": GS, "up": GY, "n": [int(q) for q in gn], "sand_nits": L["sand_nits"], "hour": L["hour"], "sun": L["sun"]}, open(os.path.join(work, "vol.json"), "w"))
print("done, %.0f s, %.1f MB" % (time.time() - t0, vol.size * 2 / 1e6))

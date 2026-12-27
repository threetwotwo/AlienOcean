#!/usr/bin/env python3
"""coarse_seen.py 0.1.0 (garden picture thread, 27 Dec 2026): which corals show their triangles to her. Gary, zoomed into a pink leaf coral on the phone: "Lots of artifacts going on".
A piece is made with a fixed number of triangles, and the layout then makes it larger: one 2.6 m wide with 24,000 triangles has sides of 7 cm, which are 40 to 50 pixels from where she swims past.
For every coral it takes the longest side of the middle triangle (half of the skin has longer ones), at the size it stands here, and how many pixels that is on a picture 2560 wide at the nearest
point of her way in and the first part of her way out (never nearer than 1.2 m). Over MOST pixels = its finest level is too coarse for its place. A flat stone foot counts too, so look at each one.
usage: coarse_seen.py scene.json [--most 30] [--out list.json]     run in engine/godot, about 20 s"""
import json, os, struct, sys
import numpy as np
PX = 1440 / 2 / 0.7536      # pixels per metre at 1 m: a picture 1440 high, the game's own lens (ScenePlace.LENS)
NEAR, REACH = 1.2, 14.0     # m: the camera never comes nearer; corals further from her way than this are not asked


def way(ways):
    P = np.concatenate([np.array(ways["in"])[:, :3], np.array(ways["out"])[:3, :3]])
    return np.concatenate([a + (b - a) * np.linspace(0, 1, int(np.linalg.norm(b - a) / .4) + 1, endpoint=False)[:, None] for a, b in zip(P[:-1], P[1:])])


def read(path):      # every surface of a file, z up; pieces with paint in their corners have no picture coordinates
    b = open(path, "rb").read(); n = struct.unpack_from("<I", b, 12)[0]; j = json.loads(b[20:20 + n]); V, F, k = [], [], 0
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4", 5122: "<i2"}[a["componentType"]]; w = {"SCALAR": 1, "VEC3": 3}[a["type"]]; at = 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0) // np.dtype(t).itemsize or w
        return np.lib.stride_tricks.as_strided(np.frombuffer(b, t, (a["count"] - 1) * st + w, at), (a["count"], w), (st * np.dtype(t).itemsize, np.dtype(t).itemsize))
    for m in [j["meshes"][x["mesh"]] for x in j["nodes"] if "mesh" in x and "_COL_" not in x.get("name", "")]:      # (not the blocks she bumps into)
        for q in m["primitives"]: P = get(q["attributes"]["POSITION"]).astype(float); V.append(np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)); F.append(get(q["indices"]).reshape(-1, 3).astype(int) + k); k += len(P)
    return np.concatenate(V), np.concatenate(F)


def mesh(path, seen={}):
    if path not in seen:
        V, F = read(path); T = V[F]
        side = np.linalg.norm(T - np.roll(T, 1, 1), axis=2).max(1); area = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
        o = np.argsort(side); seen[path] = V[::max(1, len(V) // 400)], side[o][np.searchsorted(np.cumsum(area[o]) / area.sum(), .5)], len(F)
    return seen[path]


def coarse(scene, line):
    out = []
    for e in scene["reef"]:
        if "/kf_" not in e["file"]: continue
        V, side, n = mesh(e["file"])
        for a in e["at"]:
            A = np.array(a, float).reshape(3, 4); size = np.linalg.norm(A[:, 0])
            if np.linalg.norm(line - A[:, 3], axis=1).min() > REACH: continue
            P = V @ A[:, :3].T + A[:, 3]; d = max(NEAR, float(np.sqrt(((P[:, None] - line[None]) ** 2).sum(2).min())))
            out.append(dict(px=round(side * size * PX / d, 1), side_cm=round(100 * side * size, 1), from_m=round(d, 1), size=round(size, 2), triangles=n, want=int(n * (side * size * PX / d / 12) ** 2), piece=os.path.basename(e["file"])[:-4], at=A[:, 3].round(2).tolist()))
    return sorted(out, key=lambda r: -r["px"])


if __name__ == "__main__":
    a = sys.argv; most = float(a[a.index("--most") + 1]) if "--most" in a else 30.0
    R = coarse(json.load(open(a[1])), way(json.load(open("sandboxes/calm_garden/profile.json"))["ways"])); bad = [r for r in R if r["px"] > most]
    for r in bad: print("%4.0f px  %4.1f cm at %4.1f m  x%.2f  %6d triangles, 12 px asks for %7d  %s %s" % (r["px"], r["side_cm"], r["from_m"], r["size"], r["triangles"], r["want"], r["piece"], r["at"]))
    print("COARSE %d of %d corals she passes show triangles over %d pixels" % (len(bad), len(R), most))
    if "--out" in a: json.dump(bad, open(a[a.index("--out") + 1], "w"), indent=1)

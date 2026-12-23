#!/usr/bin/env python3
"""garden_skin.py 0.1.0: the ground of a picture's scene pack (scene.json + mesh/*.glb: sand and stones) in the form garden_reef.py grows on, so the same grower and the same settings serve a picture and a level.
Rows frame as the reef's: x, y, z up, z = 0 at the water's surface. A piece placed by hand keeps its place (keep_free, hero pieces of the pack).
usage: garden_skin.py <scene.json> <pack dir> <out.json> [surface height in the pack's frame, m = 6]
"""
import json, os, sys
import numpy as np, trimesh
def ground(p): return p["group"] == "sand" or p["piece"].startswith("stone_")
def load(path):      # glTF is y up, the pack z up
    m = trimesh.load(path, force="mesh", process=False); v = np.asarray(m.vertices); return np.c_[v[:, 0], -v[:, 2], v[:, 1]], np.asarray(m.faces)
if __name__ == "__main__":
    s = json.load(open(sys.argv[1])); top = float(sys.argv[4]) if len(sys.argv) > 4 else 6.0; V, F, own, names, n = [], [], [], [], 0; a = None
    for p in sorted((p for p in s["pieces"] if ground(p)), key=lambda p: p["group"] != "sand"):
        v, f = load(os.path.join(sys.argv[2], p["file"])); M = np.array(p["places"][0]).reshape(3, 4); v = v @ M[:, :3].T + M[:, 3] - [0, 0, top]
        if p["group"] != "sand": own += [len(names)] * len(f); names.append(p["piece"])
        elif a is None: a = 0
        a = a + len(f) if p["group"] == "sand" else a; V.append(v); F.append(f + n); n += len(v); print(p["piece"], len(f), v.min(0).round(1), v.max(0).round(1))
    V, F = np.concatenate(V), np.concatenate(F); json.dump({"pos": V.round(4).ravel().tolist(), "idx": F.ravel().tolist(), "rock_from": a, "floor_from": len(F), "tri_piece": own, "pieces": names, "keep_free": [], "surface_y": 0.0, "cell": 64.0, "sun": s["sun"]["to_sun_in_water"]}, open(sys.argv[3], "w"))

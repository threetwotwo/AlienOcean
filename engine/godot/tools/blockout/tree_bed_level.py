#!/usr/bin/env python3
"""The rock bed under the coral trees put into their level (28 Dec 2026; Gary: "Can the ground beneath the corral trees be more layered, since corral only grows on rocks ... In the middle, grandmother sits on the largest rock. Unify its roots to the rock bed").
usage: tree_bed_level.py <in profile.json> <out profile.json> <bed.npz> <ground file name> [rock parts: ../folder/name,...] [keep=<name of a giant that is regrown on the bed: its corals are seated by giant_in_place.py>]
bed.npz (tools/blockout/tree_bed.py, or the carved stone in the same grid): x0, y0, cell, height (what one sees), rock, sand, rocky (0 to 1), today.
The sand of the level goes down between the rocks, on a grid of half a metre; what grew on the sand at a tree's foot stands on the rock now, and what would stand on bare sand goes."""
import sys, os, json, base64
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); src, dst, bed, gname, *rest = sys.argv[1:]; P = json.load(open(src)); q = np.load(bed); C = float(q["cell"]); X0, Y0 = float(q["x0"]), float(q["y0"]); H, R, S, K = (q[k].astype(float) for k in ("height", "rock", "sand", "rocky")); NY, NX = H.shape
one = lambda Q, v, u: map_coordinates(Q, [np.atleast_1d(v), np.atleast_1d(u)], order=1, mode="nearest").reshape(np.shape(v)); at = lambda Q, x, y: one(Q, (np.asarray(y, float) - Y0) / C, (np.asarray(x, float) - X0) / C)
g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(HERE, "sandboxes", "coral_trees", "ground.b64")).read()), "<i2").reshape(127, 219) / 100.; old = lambda x, y: one(G, np.asarray(y, float) + 60, np.asarray(x, float) + 112)
# the sand: its own height where it is seen, well under the rock where it is not (two surfaces a hand apart would flicker through each other)
c = .5; x = -112 + np.arange(437) * c; y = -60 + np.arange(253) * c; XX, YY = np.meshgrid(x, y); Z = old(XX, YY); inn = (XX > X0 + .5) & (XX < X0 + (NX - 1) * C - .5) & (YY > Y0 + .5) & (YY < Y0 + (NY - 1) * C - .5)
low = np.minimum(gaussian_filter(S, .15 / C), R - .12); s = np.where(K > .5, np.minimum(low, R - .35), S); z = at(s, XX, YY); Z = np.where(inn, z, Z); f = os.path.join(HERE, "sandboxes", "coral_trees", gname); open(f, "w").write(base64.b64encode(np.round(Z * 100).astype("<i2").tobytes()).decode())
P["ground"] = {**g, "file": "../coral_trees/" + gname, "nx": 437, "ny": 253, "x0": -112, "y0": -60, "cell": c}
# the small corals
gy, gx = np.gradient(gaussian_filter(R, .12 / C), C); keep, on, bare = [], 0, 0
for r in P["forest"]["life"]:
    x_, y_, z_ = r[1]
    if not (X0 + 1 < x_ < X0 + NX * C - 1 and Y0 + 1 < y_ < Y0 + NY * C - 1) or z_ - float(old(x_, y_)) > .13 or r[2][2] < .86: keep.append(r); continue
    if at(K, x_, y_) < .6: bare += 1; continue
    n = np.array([-float(at(gx, x_, y_)), -float(at(gy, x_, y_)), 1.]); n /= np.linalg.norm(n)
    if n[2] < .75: bare += 1; continue
    keep.append([r[0], [x_, y_, round(float(at(R, x_, y_)) - .03, 2)], [round(float(v), 2) for v in n], *r[3:]]); on += 1
print("small corals", len(P["forest"]["life"]), "stand on the new rock", on, "gone from bare sand", bare); P["forest"]["life"] = keep
for k in rest:
    if not k.startswith("keep="): P["ledges"]["parts"] = [p for p in P["ledges"]["parts"] if "bed_" not in p] + k.split(",")
json.dump(P, open(dst, "w"), separators=(",", ":"))

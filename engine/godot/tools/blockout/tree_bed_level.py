#!/usr/bin/env python3
"""The rock bed under the coral trees put into their level (28 Dec 2026; Gary: "Can the ground beneath the corral trees be more layered, since corral only grows on rocks ... In the middle, grandmother sits on the largest rock. Unify its roots to the rock bed").
usage: tree_bed_level.py <in profile.json> <out profile.json> <bed.npz> <ground file name> [rock parts: ../folder/name,...] [bank=<folder for the sand against the rocks beside>] [keep=<name of a giant that is regrown on the bed: its corals are seated by giant_in_place.py>]
bed.npz (tools/blockout/tree_bed.py, or the carved stone in the same grid): x0, y0, cell, height (what one sees), rock, sand, rocky (0 to 1), today.
The sand of the level goes down between the rocks, on a grid of half a metre; what grew on the sand at a tree's foot stands on the rock now, and what would stand on bare sand goes."""
import shutil, sys, os, json, base64, struct
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."); src, dst, bed, gname, *rest = sys.argv[1:]; P = json.load(open(src)); q = np.load(bed); C = float(q["cell"]); X0, Y0 = float(q["x0"]), float(q["y0"]); H, R, S, K = (q[k].astype(float) for k in ("height", "rock", "sand", "rocky")); NY, NX = H.shape
one = lambda Q, v, u: map_coordinates(Q, [np.atleast_1d(v), np.atleast_1d(u)], order=1, mode="nearest").reshape(np.shape(v)); at = lambda Q, x, y: one(Q, (np.asarray(y, float) - Y0) / C, (np.asarray(x, float) - X0) / C)
g = P["ground"]; G = np.frombuffer(base64.b64decode(open(os.path.join(HERE, "sandboxes", "coral_trees", "ground.b64")).read()), "<i2").reshape(127, 219) / 100.; old = lambda x, y: one(G, np.asarray(y, float) + 60, np.asarray(x, float) + 112)
# the sand: one smooth sheet that runs on under the rock and goes down there (a cut along the edge comes out as teeth on a grid of half a metre)
c = .5; x = -112 + np.arange(437) * c; y = -60 + np.arange(253) * c; XX, YY = np.meshgrid(x, y); Z = old(XX, YY); inn = (XX > X0 + .5) & (XX < X0 + (NX - 1) * C - .5) & (YY > Y0 + .5) & (YY < Y0 + (NY - 1) * C - .5)
z = at(S, XX, YY); Z = np.where(inn, z, Z); f = os.path.join(HERE, "sandboxes", "coral_trees", gname); open(f, "w").write(base64.b64encode(np.round(Z * 100).astype("<i2").tobytes()).decode())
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
if P["forest"].get("sapling"): q_ = P["forest"]["sapling"][1]; was = q_[2]; q_[2] = round(max(float(at(R, q_[0], q_[1])), float(at(S, q_[0], q_[1]))) - .04, 2); print("the young tree stands", round(q_[2] - was, 2), "m lower, on", "rock" if at(K, q_[0], q_[1]) > .5 else "sand")      # (it hung three metres over the ground: tests/test_young_tree.gd Y3)
for k in rest:
    if not k.startswith(("keep=", "bank=")): P["ledges"]["parts"] = [p for p in P["ledges"]["parts"] if "bed_" not in p] + k.split(",")
def lower(src_, dst_, y_of):
    """a .glb of one mesh with every point at another height, all else (paint, UVs, order) as it was; its normals follow the new shape"""
    b = open(src_, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); buf = bytearray(b[28 + n:]); pr = j["meshes"][0]["primitives"][0]; view = lambda k: (lambda a: (a, j["bufferViews"][a["bufferView"]]["byteOffset"] + a.get("byteOffset", 0)))(j["accessors"][k])
    a, o = view(pr["attributes"]["POSITION"]); V = np.frombuffer(bytes(buf[o:o + 12 * a["count"]]), "<f4").reshape(-1, 3).copy(); V[:, 1] = y_of(V); buf[o:o + 12 * a["count"]] = V.astype("<f4").tobytes(); a["min"], a["max"] = V.min(0).tolist(), V.max(0).tolist()
    k, o = view(pr["indices"]); F = np.frombuffer(bytes(buf[o:o + k["count"] * {5125: 4, 5123: 2}[k["componentType"]]]), {5125: "<u4", 5123: "<u2"}[k["componentType"]]).reshape(-1, 3); c_ = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros((len(V), 3)); [np.add.at(N, F[:, q_], c_) for q_ in range(3)]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
    a, o = view(pr["attributes"]["NORMAL"]); had = np.frombuffer(bytes(buf[o:o + 12 * a["count"]]), "<f4").reshape(-1, 3); N *= np.sign((N * had).sum(1).sum()) or 1; buf[o:o + 12 * a["count"]] = N.astype("<f4").tobytes()
    h = json.dumps(j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4); open(dst_, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(h) + len(buf)) + struct.pack("<I4s", len(h), b"JSON") + h + struct.pack("<I4s", len(buf), b"BIN\0") + bytes(buf))
# sand that lies against the big rocks beside (a sheet of its own over the ground): it goes down with the ground, or it hangs there as a plate
for k in rest:
    if not k.startswith("bank="): continue
    name = k[5:]; new = lambda x, y: one(np.round(Z * 100) / 100, (np.asarray(y, float) + 60) / c, (np.asarray(x, float) + 112) / c); os.makedirs(os.path.join(HERE, "assets", "world", name), exist_ok=True); beside = []
    for b in P["beside"]:
        r = json.load(open(os.path.join(HERE, "sandboxes", "coral_trees", b))); to = []
        for i, f in enumerate(r["ground"]):
            at_ = f"assets/world/{name}/bank{i or ''}.glb"; lower(os.path.join(HERE, f[6:]), os.path.join(HERE, at_), lambda V: V[:, 1] + new(V[:, 0], -V[:, 2]) - old(V[:, 0], -V[:, 2])); to.append("res://" + at_); w_ = os.path.join(HERE, f[6:-4] + ".sand"); os.path.exists(w_) and shutil.copy(w_, os.path.join(HERE, at_[:-4] + ".sand"))      # (how far it lies over the ground, and its shade: both stay)
        for m in [m for g_ in r.get("rubble", []) for m in g_["at"]]: m[11] = round(m[11] + float(new(m[3], m[7])) - float(old(m[3], m[7])), 5)      # fallen stones lie on the sand and go with it
        r["ground"] = to; b2 = "../coral_trees/" + os.path.basename(b).replace(".json", "_bed.json"); json.dump(r, open(os.path.join(HERE, "sandboxes", "coral_trees", b2), "w"), separators=(",", ":")); beside.append(b2)
    P["beside"] = beside
json.dump(P, open(dst, "w"), separators=(",", ":"))

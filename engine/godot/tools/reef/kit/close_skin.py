#!/usr/bin/env python3
"""close_skin.py 0.1.0 (hero corals thread, 25 Dec 2026): gives a finished stony coral the close surface of its own kind (look/coral_macro.gdshaderinc 0.5.0). Two critics beside the film stills: plates,
dome and brain corals are "one and the same smooth material".
  dome   low star cups side by side, 22 to 26 mm wide; full to 2.6 m from the eye, gone at 5.2
  both   the smooth old base turns under the crown (it stuck out like a tray wherever the stone falls away) and wears a duller crust
  brain  a comb of fine blades on the walls; and two flesh colours: the valleys deeper and turned toward VALLEY, the ridges as they were
It rewrites the numbers of a finished .glb (all levels alike; the solid blocks stay the same bytes), so the pieces can stand where the old ones stood.
Run it last, after calm_tips.py. usage: close_skin.py <in dir> <out dir> <new version, as v226> <piece with its old version ...>"""
import json, os, re, struct, sys
import numpy as np
WIDTH = {"VEC2": 2, "VEC3": 3, "VEC4": 4}; TYPES = {5126: ("<f4", 1.0), 5123: ("<u2", 65535.0), 5121: ("u1", 255.0)}
CUP = {"a": .024, "b": .022, "c": .026}; NEAR = 2.6; CELL = .034
VALLEY = np.array([.52, .10, .42])      # linear; the floor between a lilac brain's ridges, a deep warm violet

def view(B, j, n, i):
    c = j["accessors"][i]; v = j["bufferViews"][c["bufferView"]]; t, top = TYPES[c["componentType"]]; t = np.dtype(t); k = WIDTH[c["type"]]
    return np.ndarray((c["count"], k), t, B, 28 + n + v.get("byteOffset", 0) + c.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * k, t.itemsize)), top

CRUST = np.array([.21, .15, .17]); LOW, HIGH, IN = -.05, .09, .40      # the base narrows by IN from HIGH down to LOW (m above the seat)

def under(B, j, n, at):      # -> how much of each point is base, 0 to 1
    P, N = view(B, j, n, at["POSITION"])[0], view(B, j, n, at["NORMAL"])[0]; y = P[:, 1].astype(float); t = np.clip((HIGH - y) / (HIGH - LOW), 0, 1); w = t * t * (3 - 2 * t); f = 1 - IN * w; df = IN * 6 * t * (1 - t) / (HIGH - LOW)
    q = N.astype(float); q[:, 1] -= df / f * (P[:, 0] * N[:, 0] + P[:, 2] * N[:, 2]); q[:, 0] /= f; q[:, 2] /= f; N[:] = q / np.linalg.norm(q, axis=1)[:, None]; P[:, 0] *= f; P[:, 2] *= f
    c = j["accessors"][at["POSITION"]]; lo, hi = c["min"], c["max"]; assert all(P.min(0) >= np.array(lo) - 1e-4) and all(P.max(0) <= np.array(hi) + 1e-4); return w      # (the stated bounds stay: a little wide is right)

def one(a, b, name, level):
    B = bytearray(open(a, "rb").read()); n = struct.unpack("<I", B[12:16])[0]; j = json.loads(B[20:20 + n]); brain = "_brain_" in name
    for p in (p for m in j["meshes"] for p in m["primitives"]):
        at = p["attributes"]
        if "COLOR_0" not in at: continue
        w = under(B, j, n, at); x, top = view(B, j, n, at["COLOR_0"]); c = x[:, :3] / top; l = (c @ [.2126, .7152, .0722])[:, None]; m = (.75 * w)[:, None]; c = c * (1 - m) + (.45 * c + .55 * CRUST * (.6 + l / .5)) * m * .80; x[:, :3] = (np.clip(c, 0, 1) * top).round() if top > 1 else c
        if brain:      # how deep a point lies between the ridges: its paint against the brightest round it (the grower darkened the grooves by depth)
            x, top = view(B, j, n, at["COLOR_0"]); c = x[:, :3] / top; l = c @ [.2126, .7152, .0722]; lo, hi = np.percentile(l, [12, 80]); t = np.clip((l - lo) / (hi - lo), 0, 1); d = ((1 - t) ** 1.4)[:, None] * .62
            living = (c[:, 2] > c[:, 1] * 1.15)[:, None]; q = c * (1 - d) + VALLEY * (.35 + .65 * t[:, None]) * d * .62; c = np.where(living, q, c); x[:, :3] = (np.clip(c, 0, 1) * top).round() if top > 1 else c
        if level > 1 or "TEXCOORD_0" not in at: continue      # from the second far level on nobody stands near enough
        uv = view(B, j, n, at["TEXCOORD_0"])[0]; old = np.clip(uv[:, 1], 0, 1)
        if brain: uv[:, 0] = CELL; uv[:, 1] = 5 + (np.clip(old * 2, .02, .98) if level == 0 else .5)
        else: uv[:, 0] = CUP[name.split("_dome_")[1][0]]; uv[:, 1] = 3 + np.clip(.15 + old * 1.6, .02, .98)
        if "TEXCOORD_1" in at: view(B, j, n, at["TEXCOORD_1"])[0][:, 0] = NEAR
    open(b, "wb").write(bytes(B))

if __name__ == "__main__":
    src, out, ver = sys.argv[1:4]; os.makedirs(out, exist_ok=True)
    for name in sys.argv[4:]:
        new = re.sub(r"_v\d+$", "_" + ver, name); assert new != name, name
        for l, q in enumerate(("", "_l1", "_l2", "_l3", "_l4")): one(os.path.join(src, name + q + ".glb"), os.path.join(out, new + q + ".glb"), name, l)
        print(new)

#!/usr/bin/env python3
"""calm_tips.py 0.1.0 (hero corals thread, 24 Dec 2026; first tried by the garden's lead): the last paint step of a coral whose pale ends burn out to white in the sun. A living pale tip gives back
about .6 of the light; ours gave .8 to 1. Where the strongest channel lies over KNEE, only SHARE of the rest stays: the hue and every colour below are untouched, and all levels get the same step, so
no level switch shows. It rewrites the colour bytes of a finished .glb and nothing else (shape, normals, levels and solid blocks are the same bytes). Run it again after growing any of these anew.
Take the newest file of each piece: run tools/fetch_assets.py first (24 Dec: eight bushes were repainted from files that did not have their solid blocks yet).
usage: calm_tips.py <in dir> <out dir> <new version, as v224> <piece with its old version ...>"""
import json, os, re, struct, sys
import numpy as np
KNEE, SHARE = .5, .45
TYPES = {5126: ("<f4", 1.0), 5123: ("<u2", 65535.0), 5121: ("u1", 255.0)}; WIDTH = {"VEC3": 3, "VEC4": 4}

def calm(c):      # c = linear colours, n x 3
    h = c.max(1); return c * np.where(h > KNEE, (KNEE + (h - KNEE) * SHARE) / np.maximum(h, 1e-6), 1.0)[:, None]

def one(a, b):      # returns the brightest channel (99 %) before and after
    B = bytearray(open(a, "rb").read()); n = struct.unpack("<I", B[12:16])[0]; j = json.loads(B[20:20 + n]); seen = {}
    for p in (p for m in j["meshes"] for p in m["primitives"]):
        i = p["attributes"].get("COLOR_0")
        if i is None or i in seen: continue
        c = j["accessors"][i]; v = j["bufferViews"][c["bufferView"]]; t, top = TYPES[c["componentType"]]; k = WIDTH[c["type"]]; t = np.dtype(t)
        x = np.ndarray((c["count"], k), t, B, 28 + n + v.get("byteOffset", 0) + c.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * k, t.itemsize)); r = x[:, :3] / top; q = calm(r); x[:, :3] = (q * top).round() if top > 1 else q
        seen[i] = (np.percentile(r.max(1), 99), np.percentile(q.max(1), 99))
    assert seen, a + ": no vertex colours"; open(b, "wb").write(bytes(B)); return max(seen.values())

if __name__ == "__main__":
    src, out, ver = sys.argv[1:4]; os.makedirs(out, exist_ok=True)
    for name in sys.argv[4:]:
        new = re.sub(r"_v\d+$", "_" + ver, name); assert new != name, name; row = [one(os.path.join(src, name + l + ".glb"), os.path.join(out, new + l + ".glb")) for l in ("", "_l1", "_l2", "_l3", "_l4")]; print(new, "brightest paint, level 0 to 4:", " ".join("%.2f>%.2f" % r for r in row))

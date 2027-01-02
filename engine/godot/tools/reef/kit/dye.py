#!/usr/bin/env python3
"""dye.py 0.4.0 (28 Dec: cap = under the coral skin's ceiling; reef thread, 25 Dec 2026; 26 Dec: the bodies seen from close by, _near, come along): a finished coral piece in another colour of its family, without growing it again. Its light and dark stay as painted (feet deep, rims pale), only the colour is new:
paint = colour x (own lightness / the piece's mean lightness) ^ 0.8, the rule the garden key frame was drawn with (garden_shapes_dec23/k11.py `tint`). The mean is taken over the surface of the near level, so every far level lands on the same colour.
usage: dye.py <in dir> <piece> <out dir> <new piece> <#colour | xR,G,B | #deep,#body,#pale | cap[S]>          (x.88,1,1.2 = its own paint times these, linear: a measured correction, no new colour; cap = its own paint, whole, darkened until nine tenths of its skin lie under what the coral skin can show (.70 in the brightest channel, .64 after a placed coral's usual light), S = its contrast from foot to tip, 1 = as painted, 1.15 a little more; three colours = its darkest, middle and lightest paint become these, so warm feet and pale rims keep a colour of their own) writes <new piece>.glb and _l1 .. _l4; dye.py --mean <file.glb> prints a file's mean lightness (for the soft animals, dyed in their shader)
"""
import json, os, struct, sys
import numpy as np
LUM = np.full(3, 1 / 3); lin = lambda c: np.where(c <= .04045, c / 12.92, ((np.maximum(c, 0) + .055) / 1.055) ** 2.4); srgb = lambda h: lin(np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255)
TYPE = {5121: ("u1", 1), 5123: ("<u2", 2), 5125: ("<u4", 4), 5126: ("<f4", 4)}; WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)

class Glb:
    def __init__(s, path):
        b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; s.j = json.loads(b[20:20 + n]); s.bin = bytearray(b[28 + n:])
    def get(s, i):      # a view into the file: writing to it writes the file
        a = s.j["accessors"][i]; v = s.j["bufferViews"][a["bufferView"]]; t, z = TYPE[a["componentType"]]; w = WIDE[a["type"]]; return np.ndarray((a["count"], w), t, s.bin, v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or z * w, z))
    def skins(s): return [p for m in s.j["meshes"] for p in m["primitives"] if "COLOR_0" in p["attributes"]]
    def paint(s, p):      # linear, whatever the file keeps: 8 bit is sRGB (soft_life.py), 16 bit is linear (the kits)
        C = s.get(p["attributes"]["COLOR_0"])[:, :3]; return lin(C / 255.) if C.dtype == np.uint8 else C / (65535. if C.dtype.kind == "u" else 1.)
    def lit(s, p): V = s.get(p["attributes"]["POSITION"]).astype(float); F = s.get(p["indices"]).reshape(-1, 3); return s.paint(p)[F].mean(1), np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1)
    def mean(s):
        a = b = 0.
        for p in s.skins(): V = s.get(p["attributes"]["POSITION"]).astype(float); F = s.get(p["indices"]).reshape(-1, 3); A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); a += (A * (s.paint(p) @ LUM)[F].mean(1)).sum(); b += A.sum()
        return a / b
    def save(s, path, old, new):
        t = json.dumps(s.j, separators=(",", ":")).replace(old, new).encode(); t += b" " * (-len(t) % 4); open(path, "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(t) + len(s.bin)) + struct.pack("<I", len(t)) + b"JSON" + t + struct.pack("<I", len(s.bin)) + b"BIN\0" + bytes(s.bin))

if __name__ == "__main__":
    if sys.argv[1] == "--mean": print("%.4f" % Glb(sys.argv[2]).mean()); sys.exit()
    src, old, out, new, colour = sys.argv[1:6]; os.makedirs(out, exist_ok=True); cap = float(colour[3:] or 1) if colour[:3] == 'cap' else 0; times = np.array([float(q) for q in colour[1:].split(',')]) if colour[0] == 'x' else None; three = colour.split(',') if colour[0] == '#' and ',' in colour else None; colour = three[1] if three else colour; near = Glb(os.path.join(src, old + ".glb")); m = near.mean(); ends = np.percentile(np.concatenate([near.paint(p) @ LUM for p in near.skins()]), (3, 50, 98)); wash = lambda c: np.stack([np.interp(c @ LUM, ends, [srgb(q)[i] for q in three]) for i in range(3)], 1); got = []
    if cap: TOP = lambda c: np.maximum(c.max(1), 1e-3); P, W = zip(*[near.lit(p) for p in near.skins()]); P, W = np.concatenate(P), np.concatenate(W); o = np.argsort(TOP(P)); c9 = TOP(P)[o][np.searchsorted(np.cumsum(W[o]), .9 * W.sum())]; low = lambda c: c * min(1., .70 / c9) * np.minimum((TOP(c) / c9)[:, None], 1.1) ** (cap - 1)
    for l in ("", "_near", "_fine", "_l1", "_l2", "_l3", "_l4"):
        if l in ("_near", "_fine") and not os.path.exists(os.path.join(src, old + l + ".glb")): continue
        g = Glb(os.path.join(src, old + l + ".glb")); done = set()
        for p in g.skins():
            i = p["attributes"]["COLOR_0"]
            if i in done: continue
            done.add(i); C = g.get(i); assert C.dtype == np.dtype("<u2"), "only the kits' 16 bit paint"; C[:, :3] = np.clip(low(g.paint(p)) if cap else g.paint(p) * times if times is not None else wash(g.paint(p)) if three else srgb(colour) * ((g.paint(p) @ LUM) / m)[:, None] ** .8, 0, 1) * 65535 + .5; g.j["accessors"][i].pop("min", None); g.j["accessors"][i].pop("max", None)
        g.save(os.path.join(out, new + l + ".glb"), old, new); got.append(round(g.mean() / (m if times is not None or cap else float(srgb(colour) @ LUM)), 2))
    print(new, colour, "mean lightness against the colour's own, near to far:", got)

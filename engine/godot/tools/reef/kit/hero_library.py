#!/usr/bin/env python3
"""hero_library.py 0.3.1 (reef thread, 24 Dec 2026): puts the hero corals thread's big staghorns, tables and sea fans into a kit library, so the grower places THEIR shape wherever one wider
than half a metre stands: staghorns and tables on level rock and on slopes (seat bands 0 and 45), fans on walls (90). Smaller ones and the other bands stay the kit's own. In: hero_<kind>_<shape>[_t<seat>]_v218.glb with _l1 to _l4 (hero_export.py --ramp: the kit's paint
ramp in the vertex alpha, worn, the foot at alpha 0 in old stone paint) and their start distances, far_levels.json. The library's fine class of that kind is replaced; the halfway width between the two classes becomes HALF.
usage: hero_library.py <library dir from kit_library.py> <hero pieces dir> <far_levels.json> <out dir>
"""
import json, os, shutil, struct, sys
import numpy as np
import kit_export as X
HERO = {("staghorn", 0): ["hero_staghorn_%s_v218" % s for s in ("a1", "a2", "b1", "b4", "c2", "c3")], ("staghorn", 45): ["hero_staghorn_%s_t45_v218" % s for s in ("a1", "b1", "b3", "b4", "c1", "c2")],
        ("table", 0): ["hero_table_%s_v218" % s for s in ("a1", "a2", "b1", "b2")], ("table", 45): ["hero_table_%s_t45_v218" % s for s in ("a1", "a2", "b1", "b2")], ("fan", 90): ["hero_fan_%s_t90_v218" % s for s in ("a1", "a2", "b1", "b2")]}; HALF = .5; CULL = 40.0; REF = .65
TYPES = {5126: "<f4", 5125: "<u4", 5123: "<u2"}; WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def read(path):      # the drawn mesh of a hero piece (its first one; the others are its collision hulls)
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def get(i): a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; w = WIDTH[a["type"]]; return np.frombuffer(B, TYPES[a["componentType"]], a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    p = j["meshes"][0]["primitives"][0]; at = p["attributes"]; return get(at["POSITION"]).astype(float), get(p["indices"]).reshape(-1, 3), get(at["NORMAL"]), get(at["COLOR_0"]) / 65535., get(at["TEXCOORD_0"]) if "TEXCOORD_0" in at else None, get(at["TEXCOORD_1"]) if "TEXCOORD_1" in at else None

def foot_stone(V, C, tilt):      # the coral's own green (foot colour of the ramp) ends where the stem leaves its foot: the flat rim that lies on the rock is old skeleton. Found by the judges: a green smear on the rock behind a bush
    a = np.radians(tilt); h = V[:, 0] * np.sin(a) + V[:, 1] * np.cos(a); r = np.hypot(V[:, 0] * np.cos(a) - V[:, 1] * np.sin(a), V[:, 2]); s = lambda x, lo, hi: (lambda t: t * t * (3 - 2 * t))(np.clip((x - lo) / (hi - lo), 0, 1))
    C = C.copy(); C[:, 3] *= 1 - (1 - s(h, .02, .085)) * (1 - s(r, .15, .21)); return C

def main(lib_dir, hero_dir, far, out):
    if os.path.abspath(lib_dir) != os.path.abspath(out): shutil.rmtree(out, ignore_errors=True); shutil.copytree(lib_dir, out)
    lib = json.load(open(os.path.join(out, "library.json"))); far = json.load(open(far)); M = lib["meshes"]
    for (kind, tilt), names in HERO.items():
        key = "%s_t%d" % (kind, tilt); a = np.radians(tilt)
        for n in [n for n in M if n.startswith(key + "_c1_")]: [os.remove(os.path.join(out, c["file"])) for c in M.pop(n)["chain"]]
        W = []
        for v, h in enumerate(names):
            name = "%s_c1_v%d" % (key, v); chain = []
            for l in range(5):
                V, F, N, C, uv, uv2 = read(os.path.join(hero_dir, h + ("_l%d" % l if l else "") + ".glb")); C = foot_stone(V, C, tilt) if kind != "fan" else C; f = "%s_c%d.glb" % (name, l); X.glb(os.path.join(out, f), name, V, F, N, C, None, uv if l < 2 else None, uv2 if l < 2 else None)
                q = far[h]["l%d" % l] if l else {"from_m_at_scale_1": 0, "outline_match": 1}; chain.append({"file": f, "tris": len(F), "budget": len(F), "from_m": q.get("from_m_at_scale_1", q.get("start_m")), "silhouette": q.get("outline_match", q.get("outline")), "form_px": 0})
                if l: continue
                d = V[:, 0] * np.sin(a) + V[:, 1] * np.cos(a); u = V[:, 0] * np.cos(a) - V[:, 1] * np.sin(a); r = np.hypot(u, V[:, 2]); D = 2 * r.max(); H = d.max(); ol = np.zeros(72); w = -V[:, 2]; np.maximum.at(ol, np.clip((d / H * 6).astype(int), 0, 5) * 12 + np.minimum(((np.arctan2(w, u) / (2 * np.pi)) % 1 * 12).astype(int), 11), r)
                foot = [float(np.percentile(r[abs(d + .02) < .015], 98)), float(-d.min())]
            W.append(D); M[name] = {"kind": kind, "maker_kind": h, "seed_id": h, "tilt": tilt, "cls": 1, "D": round(D, 4), "H": round(H, 4), "foot": [round(q, 4) for q in foot], "outline": np.round(ol / D, 3).tolist(), "chain": chain, "ref_w": round(D, 4), "cull_m": round(CULL * (D / REF) ** .5, 2)}
        big = float(np.mean(W)); c = lib["classes"][key]; c[1:] = [{"W": round(big, 4), "n": 0, "seeds": len(names)}]; c[0]["W"] = round(HALF ** 2 / big, 4)      # the build takes the class nearest in log width: their boundary is HALF
        for e in M.values():
            if e["kind"] == kind and e["tilt"] == tilt: e["W_cls"] = c[e["cls"]]["W"]
            if e["kind"] == kind: q = lib["feet"][kind]; q[0] = round(max(q[0], e["foot"][0] / e["D"]), 4); q[1] = round(min(q[1], e["foot"][1] / e["D"]), 4)
        print(key, [(M["%s_c1_v%d" % (key, v)]["D"], M["%s_c1_v%d" % (key, v)]["foot"], [q["tris"] for q in M["%s_c1_v%d" % (key, v)]["chain"]]) for v in range(len(names))], c, lib["feet"][kind])
    json.dump(lib, open(os.path.join(out, "library.json"), "w"), indent=1)

if __name__ == "__main__": main(*sys.argv[1:5])

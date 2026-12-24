#!/usr/bin/env python3
"""keep_shapes.py 0.1.0 (reef thread, 24 Dec 2026): takes kinds of an older coral library into a new one, beside the new shapes, each name with a "k" at its end and the old size classes under "kept".
A grown row whose 17th value is 1 wears the very shape it had (its place in the rows file and its size pick it, as before); the only change is the old stone paint at its foot (worn.stone).
For places that were judged better as they stood. usage: keep_shapes.py <old library dir> <new library dir> <kind,kind>"""
import json, os, sys
import numpy as np
import coral_kit as K, kit_export as X, worn
from hero_library import read

if __name__ == "__main__":
    old, new, kinds = sys.argv[1], sys.argv[2], sys.argv[3].split(","); A = json.load(open(old + "/library.json")); B = json.load(open(new + "/library.json")); n = 0
    B["kept"] = {k: c for k, c in A["classes"].items() if k.rsplit("_t", 1)[0] in kinds}
    for name, e in A["meshes"].items():
        if e["kind"] not in kinds: continue
        e = json.loads(json.dumps(e)); up = K.tip(e["tilt"])[:, 1]
        for c in e["chain"]:
            V, F, N, C, uv, uv2 = read(os.path.join(old, c["file"])); C = worn.stone(C, V, up, np.random.default_rng([n, 8])); l = c["file"].rsplit("_c", 1)[1]; c["file"] = name + "k_c" + l; X.glb(os.path.join(new, c["file"]), name + "k", V, F, N, C, None, uv, uv2)
        B["meshes"][name + "k"] = e; n += 1
    json.dump(B, open(new + "/library.json", "w"), indent=1); print("kept", n, "shapes of", kinds)

"""Shell meshes for the Godot shell beds (sand audit, 29 Nov 2026; Gary: "We had a shell thread that did shell work with its levels
of degradation. Use those assets?").

Reads the Debris Maker's bake (life/debris_maker/world/handover_v82/sketch_bake.json, debris.js rev 4: keys kind|stage|variant|detail;
pos float32 xyz m, base at z = 0, island frame z up; nrm int8 xyz / 127; col RGBA8 sRGB; idx uint16 unless i32) and keeps only the
shells (cockle, cone, top shell, giant clam) at the four stages the floor shows (fresh, broken, colonised, encrusted) and the two
light details (tiny ~200 tris, sketch ~900). Same encoding, so engine/godot/core/world/shell_beds.gd decodes it as the bake.

Run: python3 -I tools/shell_beds/extract_shells.py <sketch_bake.json> assets/world/shells/shell_meshes.json
"""
import json, sys

KINDS = ("cockle", "cone", "top_shell", "giant_clam")
STAGES = ("fresh", "broken", "colonised", "encrusted")
DETAILS = ("tiny", "sketch")

src, out = sys.argv[1], sys.argv[2]
d = json.load(open(src))
keep = {}
for k, v in d["meshes"].items():
    kind, stage, var, det = k.split("|")
    if kind in KINDS and stage in STAGES and det in DETAILS:
        keep[k] = {f: v[f] for f in ("pos", "nrm", "col", "idx", "i32", "b", "tris")}
json.dump({"format": "alien-ocean/shell-meshes/1", "from": "life/debris_maker/world/handover_v82/sketch_bake.json",
           "made_src": d.get("made"), "meshes": keep}, open(out, "w"), separators=(",", ":"))
print(len(keep), "meshes ->", out)

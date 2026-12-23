#!/usr/bin/env python3
"""build_cells.py (reef thread, 23 Dec 2026): build_cells.gd with one process a cell, then one report and one list of dropped colonies. The processes share the library's meshes and write none that is there;
a library without meshes is refused (run build_cells.gd once without --only).
usage: build_cells.py <godot> <jobs> --grow rows.json --out res://... [every other option of build_cells.gd]      (run in engine/godot; cloud: VK_ICD_FILENAMES set, xvfb-run installed)
"""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
godot, jobs = sys.argv[1], int(sys.argv[2]); a = dict(zip(sys.argv[3::2], sys.argv[4::2])); out = a["--out"].replace("res://", ""); drop = a.get("--dropped_out"); lib = a["--lib"].replace("res://", "")
rows = json.load(open(a["--grow"]))["cells"]; keys = sorted(rows, key=lambda k: len(rows[k])); os.makedirs(out, exist_ok=True)
def one(k):
    b = {**a, "--only": k}; t = k.replace(",", "_")
    if drop: b["--dropped_out"] = drop + "." + t
    r = subprocess.run(["xvfb-run", "-a", godot, "--path", ".", "--rendering-driver", "vulkan", "--script", "res://tools/reef/build_cells.gd", "--"] + [q for kv in b.items() for q in kv], capture_output=True, text=True)
    bad = [l for l in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in l or "Failed loading" in l]; print(k, len(rows[k]), "exit", r.returncode, bad[:2], flush=True); return r.returncode or bool(bad)
if not os.path.isdir(lib + "/meshes") or not os.listdir(lib + "/meshes"): sys.exit("the library has no meshes yet: run build_cells.gd once without --only")
with ThreadPoolExecutor(jobs) as p: rc = max(map(int, p.map(one, reversed(keys))))
R = None; D = []
for k in rows:
    f = "%s/cells_report_%s.json" % (out, k.replace(",", "_")); q = json.load(open(f)); os.remove(f); R = R or q; R["cells"].update(q["cells"])
    if drop: g = drop + "." + k.replace(",", "_"); D += json.load(open(g)); os.remove(g)
json.dump(R, open(out + "/cells_report.json", "w"), indent=1)
if drop: json.dump(D, open(drop, "w"))
print("BUILD", "FAIL" if rc else "OK", len(rows), "cells,", sum(c["colonies"] for c in R["cells"].values()), "colonies,", len(D), "dropped"); sys.exit(rc)

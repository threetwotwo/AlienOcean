#!/usr/bin/env python3
"""garden_rows.py 0.1.0: the corals of a picture's scene pack as reef rows (for garden_reef.py onto=), and what the grower added or took out again as a list for the stage.
usage: garden_rows.py rows <scene.json> <pack dir> <out rows.json> [surface m]      |      garden_rows.py list <rows before> <rows after> <out list.json> [surface m] [scene.json, pack dir: with places for the stage]"""
import json, os, sys
import numpy as np
from garden_skin import load
if __name__ == "__main__":
    if sys.argv[1] == "rows":
        s = json.load(open(sys.argv[2])); top = float(sys.argv[5]) if len(sys.argv) > 5 else 6.0; R = []; name = []
        for p in s["pieces"]:
            if p["group"] not in ("life", "hero"): continue
            v, _ = load(os.path.join(sys.argv[3], p["file"])); w = 2 * np.percentile(np.hypot(v[:, 0], v[:, 1]), 98)
            for i, m in enumerate(p["places"]):
                M = np.array(m).reshape(3, 4); k = np.linalg.norm(M[:, 0]); n = M[:, 2] / np.linalg.norm(M[:, 2]); R.append([p["piece"], *(M[:, 3] - [0, 0, top]).round(4).tolist(), *n.round(4).tolist(), round(w * k / 2.34, 4), 1, 0, 1, 1, 1, 1, 1.0, i])
        json.dump({"cells": {"0,0": R}}, open(sys.argv[4], "w")); print(len(R), "corals")
    else:
        a, b = (json.load(open(f))["cells"] for f in sys.argv[2:4]); top = float(sys.argv[5]) if len(sys.argv) > 5 else 6.0; A = a["0,0"]; B = b["0,0"]; new = B[len(A):] + [r for c, R in b.items() if c != "0,0" for r in R]
        out = {"add": [{"kind": r[0], "at": [r[1], r[2], round(r[3] + top, 4)], "up": r[4:7], "width_m": round(r[7] * 2.34, 3), "tone": int(r[13])} for r in new], "take_out": [[x[0], x[15]] for x, y in zip(A, B) if x[7] > 0 and y[7] == 0]}
        if len(sys.argv) > 7:      # ready for the stage: the pack's own table pieces at the tables' places (3x4, local to world), one turn each
            s = json.load(open(sys.argv[6])); wide = {}; rng = np.random.default_rng(3); kind = {4: "htable_lilac_0", 6: "htable_ember_0", 7: "htable_ember_0"}
            for p in s["pieces"]:
                if p["piece"] in kind.values(): v, _ = load(os.path.join(sys.argv[7], p["file"])); wide[p["piece"]] = 2 * np.percentile(np.hypot(v[:, 0], v[:, 1]), 98)
            for t in out["add"]: t["piece"] = kind[t["tone"]]; k = t["width_m"] / wide[t["piece"]]; a = rng.uniform(0, 6.28); c, q = k * np.cos(a), k * np.sin(a); x, y, z = t["at"]; t["place"] = [round(float(e), 4) for e in (c, -q, 0, x, q, c, 0, y, 0, 0, k, z)]
            f = next(p["file"] for p in s["pieces"] if p["piece"] == "stone_TP"); v, _ = load(os.path.join(sys.argv[7], f)); hi = v[:, 2].max(); c = v[v[:, 2] > hi - .15].mean(0); w = np.ptp(v[:, :2], axis=0).min(); out["stands"] = []      # the stage's stones are drawn where they stand in the picture, so the place carries the stone's top to the table's foot
            for x, y, z, h, d in json.load(open(sys.argv[3])).get("stands", []): k = max(d / w, (h + .1) / np.ptp(v[:, 2])); out["stands"].append({"piece": "stone_TP", "place": [round(float(e), 4) for e in (k, 0, 0, x - c[0] * k, 0, k, 0, y - c[1] * k, 0, 0, k, z + top + h + .02 - hi * k)], "high_m": h, "wide_m": round(float(k * w), 2)})
        json.dump(out, open(sys.argv[4], "w"), indent=1); print(len(out["add"]), "tables in,", len(out["take_out"]), "corals out")

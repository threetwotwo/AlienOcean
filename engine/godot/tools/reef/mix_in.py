#!/usr/bin/env python3
"""mix_in.py 0.1.0 (reef thread, 26 Dec 2026): gives a share of a field's teal or rose bushes the broad form (kf_kit_bush_<dye>_b1..b3): low, wide, few thick blades. Critics counted one bush thirty times on a hill; three ages of one form are still one form.
Seats stay where they are and keep their width. Broad ones stand in small clusters, not salt and pepper: a seat turns broad where a slow noise over the hill is high, so the hill keeps large quiet areas of either form. Neighbours are never the same shape.
usage: mix_in.py scene.json out.json VERSION --dye teal [--near x,y,radius] [--share .35] [--narrow .45] [--widest .95]     run in engine/godot; bushes narrower than --narrow m stay as they are, and none gets wider than --widest: blown up, its blades look like a succulent's
"""
import argparse, json, re
import numpy as np
WIDE = {"o": .91, "w": .62, "y": .33}; BROAD = {"b1": .60, "b2": .68, "b3": .47}; START = [0, 2.2, 5.4, 13.5, 19.0]
q = argparse.ArgumentParser(); q.add_argument("scene"); q.add_argument("out"); q.add_argument("version"); q.add_argument("--dye", default="teal"); q.add_argument("--near"); q.add_argument("--share", type=float, default=.35); q.add_argument("--narrow", type=float, default=.45); q.add_argument("--widest", type=float, default=.95); q.add_argument("--seed", type=int, default=1); o = q.parse_args()
s = json.load(open(o.scene)); g = np.random.default_rng(o.seed); near = [float(x) for x in o.near.split(",")] if o.near else (0, 0, 1e9); seats = []
for r in s["reef"]:
    m = re.search(r"kf_kit_bush_%s_([owy])\d_" % o.dye, r["file"])
    if m: seats += [(r, i, np.array(a).reshape(3, 4), m[1]) for i, a in enumerate(r["at"]) if np.hypot(a[3] - near[0], a[7] - near[1]) < near[2] and np.linalg.norm(np.array(a).reshape(3, 4)[:, 0]) * WIDE[m[1]] > o.narrow]
P = np.array([M[:, 3] for _, _, M, _ in seats]); k = g.normal(size=(7, 3)); k = k / np.linalg.norm(k, axis=1)[:, None] * 2 * np.pi / g.uniform(1.6, 3.2, 7)[:, None]; n = np.cos(P @ k.T + g.uniform(0, 6.28, 7)).sum(1); pick = np.argsort(-n)[:round(o.share * len(seats))]; stand = []; gone = {}; new = {}
for i in pick:
    r, j, M, age = seats[i]; near_ = lambda b: min([np.linalg.norm(M[:, 3] - p) for p, c in stand if c == b] or [99]); b = max(BROAD, key=near_); stand.append((M[:, 3], b)); K = M.copy(); w = np.linalg.norm(M[:, 0]) * WIDE[age]; K[:, :3] *= WIDE[age] / BROAD[b] * min(1, o.widest / w); e = new.setdefault(b, {"at": [], "light": []}); e["at"].append(K.round(5).ravel().tolist()); e["light"].append(r["light"][j] if r.get("light") else .75); gone.setdefault(id(r), set()).add(j)
for r in s["reef"]:
    x = gone.get(id(r))
    if x: n_ = len(r["at"]); [r.__setitem__(c, [v for a, v in enumerate(r[c]) if a not in x]) for c in list(r) if isinstance(r[c], list) and len(r[c]) == n_ and c != "start"]
s["reef"] = [r for r in s["reef"] if r["at"]] + [{"file": "assets/world/lagoon_keyframe/style_nemo/kf_kit_bush_%s_%s_%s.glb" % (o.dye, b, o.version), "start": START, "solid": True, "to": 0, **e} for b, e in sorted(new.items())]
json.dump(s, open(o.out, "w")); print("%d of %d %s bushes are broad now" % (len(pick), len(seats), o.dye), {b: len(e["at"]) for b, e in sorted(new.items())})

#!/usr/bin/env python3
"""Clean film, measured (tools/clean_film.gd). python3 clean_measure.py <folder> -> a table and measures.json.
error   mean difference (of 255) between the last swum frame and the true picture
shimmer mean change from frame to frame while nothing moves (6 frames); p99 = the liveliest hundredth of the picture
edge    the sharpness kept: how much fine detail (against a 3 px blur) the swum frame has, 1 = as the true picture. Over 1 = made-up grain
All by part of the picture: water (top 38 %), middle, bottom."""
import json, sys, os
import numpy as np
from PIL import Image, ImageFilter
D = sys.argv[1]
def im(n): return Image.open(os.path.join(D, n + ".png")).convert("RGB")
def arr(n): return np.asarray(im(n), np.int16)
def fine(n):
    i = im(n).convert("L"); return np.abs(np.asarray(i, np.int16) - np.asarray(i.filter(ImageFilter.GaussianBlur(3)), np.int16)).astype(np.float32)
names = list(json.load(open(os.path.join(D, "clean.json"))))
H = im(names[0] + "_still_0").size[1]
parts = {"all": slice(0, H), "water": slice(0, int(H * .38)), "middle": slice(int(H * .38), int(H * .62)), "bottom": slice(int(H * .62), H)}
truth = arr("truth") if os.path.exists(os.path.join(D, "truth.png")) else None
tf = fine("truth") if truth is not None else None
res = {}
for n in names:
    s = [arr(f"{n}_still_{i}") for i in range(6)]
    ch = np.mean([np.abs(b - a).max(2) for a, b in zip(s, s[1:])], 0)
    r = {"shimmer": {k: round(float(ch[v].mean()), 2) for k, v in parts.items()}, "shimmer_p99": {k: round(float(np.percentile(ch[v], 99)), 1) for k, v in parts.items()}}
    if truth is not None:
        w = np.abs(arr(f"{n}_swim_3") - truth).mean(2); f = fine(f"{n}_swim_3")
        r["error"] = {k: round(float(w[v].mean()), 2) for k, v in parts.items()}; r["edge"] = {k: round(float(f[v].mean() / tf[v].mean()), 2) for k, v in parts.items()}
    res[n] = r
json.dump(res, open(os.path.join(D, "measures.json"), "w"), indent=1)
for m in ("error", "edge", "shimmer", "shimmer_p99"):
    print(m)
    for n in names:
        if m in res[n]: print("  %-12s" % n, "  ".join(f"{k} {v:6.2f}" for k, v in res[n][m].items()))

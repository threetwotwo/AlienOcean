#!/usr/bin/env python3
"""paint_over.py 0.1.0 (big corals thread, 28 Dec 2026): which corals of a place are painted brighter than their skin can show, the worst seen first. The coral skin (look/coral_life.gdshaderinc, coral_life_paint) caps a paint at
.64 in its brightest channel: above it stem and tip come out alike in the sun, one flat colour, like plastic (the red sea fans until 28 Dec). For each kind: seen = its share of all that corals take up in her view, every metre and
a half of the place's ways, looking ahead, 45 degrees to each side, to 16 m (what stands behind something else counts too: an upper bound). over = share of its skin above the cap. lost = how much of its light and dark the cap takes
(spread of log lightness, file less shown; .10 can be seen, the old fans had .11). Each placed coral's own light is counted in. Sorted by seen x lost. Nothing is changed.
BEFORE REPAINTING: the garden's golden corals (lost .12, a quarter of her first view) were repainted under the cap (dye.py cap1.12): stems 10 of 255 deeper, and from her start, 14 m off, the picture was the same to the eye. It pays for a coral she
passes within about 6 m whose stem and twig should differ (the red fans, .11), not for a hill in the distance.
usage: paint_over.py <place folder> [--json out.json]     (half a minute; the files must be fetched)"""
import json, os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "kit"))
import numpy as np
from dye import Glb
place = sys.argv[1]; s = json.load(open(os.path.join(place, "scene.json"))); ways = json.load(open(os.path.join(place, "profile.json")))["ways"]; CAP = .64
eyes = []
for w in ways.values():
    if not isinstance(w, list): continue
    w = np.array([q[:3] for q in w], float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))]
    for t in np.arange(0, L[-1] - .5, 1.5): p, q = [np.array([np.interp(x, L, w[:, j]) for j in range(3)]) for x in (t, min(t + 2, L[-1]))]; d = q - p; eyes.append((p, d / (np.linalg.norm(d) + 1e-9)))
def paint(f, k):      # k = the lights its placed corals have: the skin takes .35 of them, before the cap (reef_cell.gd tint_of)
    g = Glb(f); a = b = 0; out = []; lo = hi = 0
    for p in g.skins():
        V = g.get(p["attributes"]["POSITION"]).astype(float); F = g.get(p["indices"]).reshape(-1, 3).astype(int); C = g.paint(p).astype(float)[F].mean(1); A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); out.append((C, A)); r = np.ptp(V, axis=0).max()
    C, A = [np.concatenate(x) for x in zip(*out)]; m = np.maximum(C.max(1), 1e-3); sp = lambda c: (lambda l: np.sqrt(np.average((l - np.average(l, weights=A)) ** 2, weights=A)))(np.log(np.maximum(c @ [.3, .59, .11], 5e-3)))
    ks = .65 + .35 * np.clip(np.quantile(k, (.1, .3, .5, .7, .9)), .6, 1.25); return r, float(np.mean([A[m * q > CAP].sum() / A.sum() for q in ks])), sp(C), float(np.mean([sp(C * np.minimum(q, CAP / m)[:, None]) for q in ks])), np.average(C, axis=0, weights=A)
rows = {}; kind = lambda f: re.sub(r"_v\d+$", "", os.path.basename(f)[:-4])
for r in s["reef"]:
    try: size, over, was, now, col = paint(r["file"], r.get("light", [1.]))
    except Exception as e: print("no", r["file"], str(e)[:60]); continue
    if "seam_" in r["file"] or "debris" in r["file"]: continue
    M = np.array(r["at"], float).reshape(-1, 3, 4); P = M[:, :, 3]; R = np.linalg.norm(M[:, :, 0], axis=1) * size; seen = 0
    for p, d in eyes: q = P - p; z = np.linalg.norm(q, axis=1); k = (z < 16) & (q @ d > .7 * z); seen += (R[k] ** 2 / np.maximum(z[k], 1) ** 2).sum()
    rows[kind(r["file"])] = dict(n=len(P), seen=seen, over=round(over, 2), lost=round(was - now, 3), left=round(now, 3), paint=col.round(2).tolist(), file=os.path.basename(r["file"]))
T = sum(v["seen"] for v in rows.values())
for v in rows.values(): v["seen"] = round(100 * v["seen"] / T, 2)
o = sorted(rows.items(), key=lambda q: -q[1]["seen"] * max(q[1]["lost"], 0)); print(len(eyes), "looks along", list(ways)); print("%-38s %4s %6s %5s %5s %5s  %s" % ("kind", "n", "seen%", "over", "lost", "left", "paint"))
for k, v in o[:45]: print("%-38s %4d %6.2f %5.2f %5.2f %5.2f  %s" % (k, v["n"], v["seen"], v["over"], v["lost"], v["left"], v["paint"]))
print("seen, with lost > .10: %.0f %%" % sum(v["seen"] for v in rows.values() if v["lost"] > .10))
if "--json" in sys.argv: json.dump(dict(o), open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)

#!/usr/bin/env python3
"""Checks tests/roam_check.py on drawn-by-hand frames: each fault fires on its own planted frame and none on a good one. No game, no assets."""
import numpy as np, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import roam_check as R

V = {"at": [0, 1.2, 0], "yaw_deg": 0.0, "pitch_deg": 0.0, "fov": 74.0}


def frame(*blocks):
    """Sand below the horizon, water above, then blocks (class, x0, x1, y0, y1 as frame shares, metres)."""
    h, w = 108, 192
    m = np.zeros((h, w, 3), np.uint8); d = np.full((h, w), 255, np.uint8)
    m[h // 2:] = R.COL["sand"]; d[h // 2:] = 20
    for c, x0, x1, y0, y1, dist in blocks:
        s = np.s_[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)]; m[s] = R.COL[c]
        d[s] = round(dist / R.DEPTH_M * 255) if dist else np.clip(-V["at"][1] / np.minimum(R.height(V, h, w), -1e-3) / R.DEPTH_M * 255, 0, 255)[s]   # no distance: lying on the floor
    return R.measure(m, d, V)


good = frame(("rock", 0, .3, .3, .6, 2), ("coral", 0, .15, .3, .5, 2), ("rock", .5, .8, .35, .55, 6), ("coral", .5, .6, .35, .5, 6))
cases = [("good", good, []),
         ("nothing but sand", frame(), ["EMPTY", "FLAT"]),
         ("bare rock", frame(("rock", 0, .3, .3, .6, 2), ("rock", .5, .8, .35, .55, 6)), ["BARREN"]),
         ("one row of heads", frame(("rock", 0, .8, .4, .55, 6), ("coral", 0, .3, .4, .5, 6)), ["FLAT"]),
         ("lens in a rock", frame(("rock", 0, .7, 0, 1, .4), ("coral", 0, .1, 0, .5, .4)), ["BLOCKED"]),
         ("flat pavement is floor", frame(("rock", 0, 1, .75, 1, None)), ["EMPTY", "FLAT"])]
bad = [(n, r["faults"], w) for n, r, w in cases if r["faults"] != w]
m = np.zeros((108, 192, 3), np.uint8); m[:54] = (90, 200, 190); m[54:] = R.COL["sand"]     # the lit sea stands in the mask: refused, not measured
try: R.measure(m, np.full((108, 192), 255, np.uint8), V | {"name": "planted"}); bad.append(("sea in the mask", "measured", "refused"))
except SystemExit: pass
for b in bad: print("FAIL", *b)
print("RESULT", "FAIL" if bad else "PASS", len(cases) + 1, "frames"); sys.exit(bool(bad))

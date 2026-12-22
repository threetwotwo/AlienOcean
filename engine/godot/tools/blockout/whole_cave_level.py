#!/usr/bin/env python3
"""Writes the whole cave in grey (sandboxes/grey_whole_cave): all thirteen rooms of Gary's locked cave in one level, put together from the levels that
were tested one by one. Nothing is made here but the ground over it all: rock, stands, animals, light are read from grey_home_caves, grey_east_caves
and grey_cathedral, so a change there is a change here (run this after them).
Usage: whole_cave_level.py <world.npz> <home_thin.npz> <hall_far.npz> <east_thin.npz> <south_thin.npz>"""
import base64, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from east_caves_level import LANE, ground
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sandboxes"); MID = (-10.0, 10.0); X, Y = (-262, 262), (-142, 147)
WEST = {"shafts": [([-140, 104, -9], 3.6, -17.5, 9, [.6, 1.7]), ([-170, 92, -9], 1.8, -28, 6, [.5, 1.2])]}      # the openings over the way home: middle, radius, foot, beams, their widths (map metres)

def main():
    out = os.path.join(S, "grey_whole_cave"); os.makedirs(out, exist_ok=True); W = np.load(sys.argv[1]); R = [np.load(a) for a in sys.argv[2:6]]; P = [q["p"].astype(float) for q in R]; off = np.cumsum([0] + [len(q) for q in P])
    nx, ny = X[1] - X[0] + 1, Y[1] - Y[0] + 1; x0, y0 = int(MID[0] + X[0]), int(MID[1] + Y[0]); G, H, K = ground(W["Zin"], np.vstack(P), np.vstack([q["i"] + o for q, o in zip(R, off)]), x0, y0, nx, ny, LANE)
    G16 = np.round(np.clip(G, -300, 2) * 100).astype("<i2"); G16[H] = -32768; open(os.path.join(out, "ground.b64"), "w").write(base64.b64encode(G16.tobytes()).decode())
    lv = {k: json.load(open(os.path.join(S, k, "profile.json"))) for k in ("grey_home_caves", "grey_east_caves", "grey_cathedral")}; shapes, C, V, I, rooms, pools, shafts = [], [], [], [], {}, [], []
    for k, r in lv.items():
        d = [r["map_middle"][0] - MID[0], r["map_middle"][1] - MID[1], 0]; mv = lambda q: [round(q[0] + d[0], 2), round(q[1] + d[1], 2), *q[2:]]
        cave = r["cave"]; hall = k == "grey_cathedral"
        for s in r["shapes"]:
            if not hall and not (k == "grey_home_caves" and s[1]["file"] == "hall.b64"): shapes.append([s[0], {**s[1], "file": f"../{k}/{s[1]['file']}"}, [d[0], d[1], 0], 0])
        for c in r["colonies"]:
            if c["species"] == "glassy_sweeper" and not hall: continue                             # the hall's own cloud is enough
            C.append({**c, "at": [mv(q) for q in c["at"]]})
        V += [{**v, "route": [mv(q) for q in v["route"]]} for v in r["visitors"]]; I += [{**i, "at": mv(i["at"])} for i in r["items"]]
        if not hall: rooms.update({a: mv(q) for a, q in r["rooms"].items()}); pools += [{**q, "at": mv(q["at"])} for q in cave["pools"] if not (k == "grey_home_caves" and q["reach"] == 85)]; shafts += [{**q, "at": mv(q["at"])} for q in cave.get("shafts", [])]
    shafts += [{"at": [a[0] - MID[0], a[1] - MID[1], a[2]], "r": r_, "foot": f, "n": n, "w": w} for a, r_, f, n, w in WEST["shafts"]]
    json.dump({"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_whole_cave", "hour": 11.0, "roofed": True, "note": "All thirteen rooms of Gary's locked cave in plain grey. Built by tools/blockout/whole_cave_level.py from the levels of its parts; edit those, not this.",
               "map_middle": list(MID), "ground": {"file": "ground.b64", "nx": nx, "ny": ny, "x0": X[0], "y0": Y[0], "cell": 1.0}, "spawn": {"at": [251 - 0, 94, -12], "yaw": 355}, "shapes": shapes, "colonies": C, "visitors": V, "items": I, "schools": [], "rooms": rooms, "cave": {"dark": .08, "clear": .3, "pools": pools, "shafts": shafts}},
              open(os.path.join(out, "profile.json"), "w"), separators=(",", ":")); print("shapes", len(shapes), "colonies", len(C), "rooms", rooms, "holes", int(H.sum()))
main()

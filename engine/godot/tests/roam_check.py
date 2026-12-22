#!/usr/bin/env python3
"""roam_check.py 0.1.0 (thread "Make the reef look good from anywhere", 22 Dec 2026): what random swimmer views are made of.

Reads a scan (tools/coherence_shots.gd with AO_COH_ROAM + AO_COH_SCAN=1: <view>_mask.png, <view>_depth.png, views.json) and prints,
per zone, how many views are empty, flat or blocked, and the worst views. Geometry only: light and finish are the critic's job.

Usage: python3 tests/roam_check.py <scan_dir> [--json out.json] [--worst 10]
Per view (shares of the frame):
  life   coral + grass + fish + shell            forms  life + rock standing over 0.2 m
  near / mid / far   forms within 3 m / 3-8 m / 8-20 m (WORLD_RULES 9: layers)
  sand, water        bare floor, open water
  sky    how high the highest form stands in the frame's own column span, 0 = none, 1 = top of the frame
  cover  coral / (coral + rock): how much of the reef rock in view is alive (views with > 2 % of it)
Faults, one view can have several:
  EMPTY    forms < 5 %                 nothing to look at
  BARREN   forms >= 5 % but life < 2 % rock with nothing living on it
  FLAT     fewer than 2 of the 3 layers hold >= 2 %, and no near form fills a quarter of the frame (no depth to the picture)
  BLOCKED  > 45 % of the frame nearer than 0.6 m
"""
import argparse, json, math, os
import numpy as np
from PIL import Image

DEPTH_M = 64.0
LOW = 0.2          # m over the floor: a form stands at least this high (the depth image steps 0.25 m along the ray)
COL = {"girl": (0, 255, 255), "fish": (255, 0, 255), "shell": (255, 128, 0), "grass": (255, 255, 0), "rock": (0, 255, 0),
       "coral": (0, 0, 255), "staghorn": (0, 60, 255), "brain": (0, 120, 255), "table": (0, 180, 255), "sand": (255, 0, 0),
       "water": (0, 0, 0), "other": (128, 128, 128)}
CORAL = ("coral", "staghorn", "brain", "table")
FAULTS = ("EMPTY", "BARREN", "FLAT", "BLOCKED")


def height(v, h, w):
    """World height (m over the lagoon floor's y 0) per metre along each pixel's ray, and the eye's own height."""
    y, p = math.radians(v["yaw_deg"]), math.radians(v["pitch_deg"]); t = math.tan(math.radians(v["fov"]) / 2)
    X, Y = np.meshgrid(((np.arange(w) + .5) / w * 2 - 1) * t * w / h, (1 - (np.arange(h) + .5) / h * 2) * t)
    return (math.sin(p) + Y * math.cos(p)) / np.sqrt(1 + X * X + Y * Y)


def measure(mask, depth, v):
    names = list(COL)
    pal = np.array([COL[n] for n in names], np.int32)
    D = ((mask[..., None, :].astype(np.int32) - pal) ** 2).sum(-1); k = D.argmin(-1)
    off = float((D.min(-1) > 60 ** 2).mean())     # flat class colours only, bar the smoothed edges: more means something drew itself into the mask
    if off > 0.10: raise SystemExit(f"{v['name']}: {100 * off:.0f} % of the mask is no class colour, so nothing here can be measured (22 Dec: the sea stood in every mask and an empty view counted as full)")
    d = depth.astype(np.float32) / 255.0 * DEPTH_M
    share = {n: float((k == i).mean()) for i, n in enumerate(names)}
    life = np.isin(k, [names.index(n) for n in CORAL + ("grass", "fish", "shell")])
    up = v["at"][1] + d * height(v, *d.shape) > LOW     # flat pavement and rubble are floor, not a form
    form = (life | (k == names.index("rock"))) & up
    solid = k != names.index("water")
    r = {"sand": share["sand"], "water": share["water"], "rock": share["rock"], "grass": share["grass"], "fish": share["fish"],
         "coral": sum(share[n] for n in CORAL), "other": share["other"], "life": float(life.mean()), "forms": float(form.mean()),
         "near": float((form & (d < 3)).mean()), "mid": float((form & (d >= 3) & (d < 8)).mean()),
         "far": float((form & (d >= 8) & (d < 20)).mean()), "block": float((solid & (d < 0.6)).mean())}
    solid_px = r["coral"] + r["rock"]
    r["cover"] = r["coral"] / solid_px if solid_px > 0.02 else None     # living share of the reef rock in view
    rows = np.flatnonzero(form.mean(1) > 0.01)
    r["sky"] = float(1 - rows[0] / form.shape[0]) if len(rows) else 0.0
    f = []
    if r["forms"] < 0.05: f.append("EMPTY")
    elif r["life"] < 0.02: f.append("BARREN")
    if r["near"] < 0.25 and sum(r[b] >= 0.02 for b in ("near", "mid", "far")) < 2: f.append("FLAT")
    if r["block"] > 0.45: f.append("BLOCKED")
    r["faults"] = f
    return r


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("dir"); ap.add_argument("--json"); ap.add_argument("--worst", type=int, default=10)
    a = ap.parse_args()
    views = json.load(open(os.path.join(a.dir, "views.json")))
    for v in views:
        g = lambda s: np.asarray(Image.open(os.path.join(a.dir, v["name"] + s)).convert("RGB"))
        v.update(measure(g("_mask.png"), g("_depth.png")[..., 0], v))
    for z in dict.fromkeys(v["zone"] for v in views):
        s = [v for v in views if v["zone"] == z]; n = len(s)
        clean = sum(not v["faults"] for v in s)
        print(f"{z}: {n} views, {100 * clean / n:.0f} % clean | " + ", ".join(f"{f} {100 * sum(f in v['faults'] for v in s) / n:.0f} %" for f in FAULTS))
        for m in ("forms", "life", "coral", "grass", "fish", "rock", "sand", "water", "near", "mid", "far", "sky", "cover", "other"):
            q = np.percentile([v[m] for v in s if v[m] is not None] or [float("nan")], [10, 50, 90]); print(f"   {m:6s} p10 {100 * q[0]:5.1f}  median {100 * q[1]:5.1f}  p90 {100 * q[2]:5.1f} %")
    w = sorted(views, key=lambda v: (-len(v["faults"]), v["life"]))[:a.worst]
    for v in w: print("WORST", v["name"], "+".join(v["faults"]) or "-", "at (%.1f, %.1f, %.1f)" % tuple(v["layout_at"]), "life %.1f %% forms %.1f %%" % (100 * v["life"], 100 * v["forms"]))
    if a.json: json.dump(views, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()

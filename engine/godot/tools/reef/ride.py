#!/usr/bin/env python3
"""ride.py 0.1.0 (reef life, 22 Dec 2026): a grown reef follows its rocks onto the game's ground.
The reef was grown on rocks as the manifest places them; the game then seats each rock on the drawn floor (DressCell.seat), up to 20 cm
lower, and the reef cells stayed where they were: corals hung over their rock. Each colony is moved by the seating of the rock it grew
on (its nearest rock triangle, taken in the unseated frame); colonies of the sand go to the drawn sand under them. Rows keep their slot
(slot index picks the mesh), so nothing else about the reef changes.
The rock's own shape may have been rebuilt since too (r5c -> k6 heads): with the skin the reef was grown on given last, each colony then keeps
the height over (or depth in) the rock it was seated with, measured along its own seat normal, on the rock as it is drawn now.
usage: ride.py <skin.json from reef_skin_dress.gd --game 1> <grow.json> <out.json> [<skin.json the reef was grown on>]
"""
import json, sys
import numpy as np, trimesh
SAND = {"halimeda", "turtle_grass", "seagrass"}

def along(mesh, q, n, up=0.35, down=0.6):
    """signed height of q over the mesh along n (nan = no surface between up above and down below)"""
    o = q + n * up; loc, ri, _ = mesh.ray.intersects_location(o, -n, multiple_hits=False); h = np.full(len(q), np.nan)
    d = np.linalg.norm(loc - o[ri], axis=1); ok = d < up + down; h[ri[ok]] = d[ok] - up
    return h

def main(skin_p, grow_p, out_p, old_p=None):
    S = json.load(open(skin_p)); g = json.load(open(grow_p))
    if not S.get("pieces"): sys.exit("skin has no pieces: make it with --game 1")
    if g.get("rides"): sys.exit("already rides on " + g["rides"])
    P = np.array(S["pos"], float).reshape(-1, 3); I = np.array(S["idx"], int).reshape(-1, 3); a, b = S["rock_from"], S["floor_from"]
    dy = np.array([p["dy"] for p in S["pieces"]])[np.array(S["tri_piece"])]
    T = P[I[a:b]].copy(); T[:, :, 2] -= dy[:, None]
    rock = trimesh.Trimesh(T.reshape(-1, 3), np.arange(len(T) * 3).reshape(-1, 3), process=False)
    ground = trimesh.Trimesh(P, I[:a], process=False)
    rows = [r for k in g["cells"] for r in g["cells"][k]]
    q = np.array([r[1:4] for r in rows], float); _, d, t = trimesh.proximity.closest_point(rock, q); mv = dy[t].copy()
    sand = np.array([r[0] in SAND for r in rows]) & (d > 0.02)
    if sand.any():
        o = q[sand] + [0, 0, 3.0]; loc, ri, _ = ground.ray.intersects_location(o, np.repeat([[0, 0, -1.0]], len(o), 0), multiple_hits=False)
        z = np.full(len(o), np.nan); z[ri] = loc[:, 2]; m = z - q[sand][:, 2]; mv[sand] = np.where(np.isfinite(m), m, 0)
    p = q.copy(); p[:, 2] += mv; n = np.array([r[4:7] for r in rows], float); n /= np.linalg.norm(n, axis=1)[:, None]
    if old_p:
        O = json.load(open(old_p)); PO = np.array(O["pos"], float).reshape(-1, 3); IO = np.array(O["idx"], int).reshape(-1, 3)
        old = trimesh.Trimesh(PO, IO[O["rock_from"]:], process=False); hard = trimesh.Trimesh(P, I[a:], process=False)
        was, now = along(old, q, n), along(hard, p, n); k = np.isfinite(was) & np.isfinite(now) & (abs(was - now) < 0.3) & ~sand
        p[k] -= n[k] * (now - was)[k, None]; print("RESEAT %d on the rock as drawn now, moved p50 %.3f p90 %.3f m; no rock under %d" % (k.sum(), *np.percentile(abs(was - now)[k], [50, 90]), (~k & ~sand).sum()))
    for r, v in zip(rows, p): r[1:4] = [round(float(x), 4) for x in v]
    g["rides"] = skin_p.split("/")[-1]; json.dump(g, open(out_p, "w"))
    live = np.array([r[7] > 0 for r in rows])
    print("RIDE %d colonies, moved p50 %.3f p90 %.3f max %.3f m; over 5 cm: %d; on sand %d (moved p50 %.3f)" % (live.sum(), *np.percentile(abs(mv[live]), [50, 90, 100]), (abs(mv[live]) > .05).sum(), (sand & live).sum(), np.median(mv[sand]) if sand.any() else 0))
main(*sys.argv[1:5])

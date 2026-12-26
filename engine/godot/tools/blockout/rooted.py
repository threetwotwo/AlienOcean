#!/usr/bin/env python3
"""rooted.py 0.2.0 (big corals thread, 27 Dec 2026): do a place's corals root on rock? WORLD_RULES R16 (Gary 13 Dec "corals must not grow from sand", again 26 Dec: "Corals are growing on the sand bed again").
The lagoon's grower asks for hard ground at every seat; a place laid out by garden_step.py had no such check, so corals set "on the sand at a reef's foot" crept back in. This one reads a finished scene, whoever laid it out.
A coral's foot = the lowest eighth of its body near its middle. It is rooted when at least half of the foot's points lie within REACH of a stone's face that stands over the drawn sand, or inside the stone.
Kinds that do live on sand (mushroom corals, giant clams) are named in ON_SAND and are not asked; broken bits and shells are no corals.
usage: rooted.py scene.json [--list] [--json out.json] [--most N]      in engine/godot, about 20 s; ends with 1 if more than N corals (0) stand on sand"""
import argparse, json, os, sys
import numpy as np
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__)); GODOT = os.path.normpath(os.path.join(HERE, "../..")); sys.path[:0] = [HERE, os.path.join(HERE, "../reef_rock"), os.path.join(HERE, "../reef")]
import garden_step as g
from perch import points
ON_SAND = ("mushroom", "disc_", "clam", "fungia")
REACH, GRAIN = .12, .05

def rock(s, sand):      # points on every stone's face over the sand, GRAIN apart, and the way out of the stone there
    out, way = [], []; r = np.random.default_rng(0)
    for q in s["stones"]:
        m = np.array(q["at"]).reshape(3, 4); V, F = g.read_glb(os.path.join(g.PIECES, q["piece"] + ".glb"))[:2]; T = (V.astype(float) @ m[:, :3].T + m[:, 3])[np.array(F).reshape(-1, 3)]
        n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); a = np.linalg.norm(n, axis=1) / 2; n = n if (n * (T.mean(1) - T.mean((0, 1)))).sum() > 0 else -n; i = r.choice(len(T), int(a.sum() / GRAIN ** 2), p=a / a.sum()); w = r.random((len(i), 2)); o = w.sum(1) > 1; w[o] = 1 - w[o]; P = T[i, 0] + w[:, :1] * (T[i, 1] - T[i, 0]) + w[:, 1:] * (T[i, 2] - T[i, 0]); k = P[:, 2] > sand(P) - .02; out.append(P[k]); way.append(g.norm(n[i][k]))
    return cKDTree(np.concatenate(out)), np.concatenate(way)

def held(T, V):      # which points touch a stone's face or lie inside the stone; and how far each is from the nearest face
    T, way = T; d, i = T.query(V); return (d < REACH) | ((d < .6) & (np.einsum("ij,ij->i", V - T.data[i], way[i]) < 0)), d

def foot(P):      # the lowest eighth (at most 10 cm: a tall fan stands on its stem, not on its net) of what stands within the inner 45 % of its reach: a broad table's low rim is no foot
    F = P[np.hypot(P[:, 0], P[:, 1]) < .45 * np.ptp(P[:, :2], axis=0).max()]; F = F if len(F) > 5 else P; lo = F[:, 2].min(); F = F[F[:, 2] <= lo + min(np.ptp(P[:, 2]) / 8, .1)]; return F[::max(1, len(F) // 60)]

def corals(s):
    for e in s["reef"]:
        if "/kf_" in e["file"] and e["at"] and not any(w in e["file"] for w in ON_SAND): yield e

def check(s, sand):
    """-> one row a coral that is not rooted: file, number in its list, place, width, share of the foot on rock, metres to the nearest rock"""
    T = rock(s, sand); rows, n = [], 0
    for e in corals(s):
        f = os.path.join(GODOT, e["file"]); l = f.replace(".glb", "_l1.glb"); P = points(l if os.path.exists(l) else f); B = foot(P); wide = np.ptp(P[:, :2], axis=0).max()
        for i, m in enumerate(e["at"]):
            M = np.array(m, float).reshape(3, 4); V = B @ M[:, :3].T + M[:, 3]; h, d = held(T, V); n += 1; on = float(h.mean())
            if on < .5 and abs(V[:, 2] - sand(V)).min() < .35: rows.append(dict(file=os.path.basename(e["file"])[:-4], i=i, at=M[:, 3].round(2).tolist(), wide=round(float(wide * np.linalg.norm(M[:, 0])), 2), on=round(on, 2), rock_m=round(float(d.min()), 2)))
    return rows, n

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("scene"); a.add_argument("--list", action="store_true"); a.add_argument("--json"); a.add_argument("--most", type=int, default=0); a = a.parse_args(); s = json.load(open(a.scene)); box = os.path.join(GODOT, "sandboxes", "calm_garden") if not os.path.exists(os.path.join(os.path.dirname(a.scene), "profile.json")) else os.path.dirname(a.scene)
    sand = g.Sand(box, json.load(open(os.path.join(box, "profile.json")))["ground"]); rows, n = check(s, sand); far = sum(r["rock_m"] > .5 for r in rows)
    if a.list: [print("%-32s %s  %.2f m wide, %3.0f %% of its foot on rock, rock %.2f m away" % (r["file"], r["at"], r["wide"], 100 * r["on"], r["rock_m"])) for r in rows]
    if a.json: json.dump(rows, open(a.json, "w"))
    print("ROOTED %s: %d corals, %d stand on sand (%d of them more than half a metre from any rock)" % ("ok" if len(rows) <= a.most else "FAIL", n, len(rows), far)); sys.exit(len(rows) > a.most)

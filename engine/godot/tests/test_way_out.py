#!/usr/bin/env python3
"""Big rocks beside a level's own things (tools/rock_cast/way_part.py), asked without the game: the way out of the calm garden (sandboxes/calm_garden/way_out.json), or with --part another place's, e.g. the gate of the leaning trees. 27 Dec 2026, about 10 s.
W1 both ways are open: rock no nearer than 1.5 m, 1.2 m of water under her   W2 the fallen stones lie on the sand as it is drawn, not under it (215 of 303 did)   W3 no drift is steeper than sand can stand, or the ground's surface paints it as bare hard ground (asked where the ground alone is under 28 degrees: on a hillside that is nearly as steep as sand can stand, the edges of its 1 m grid decide, not the drift)
W4 the small sub has 3.5 m of free water round it   W5 every file it names is there
W6 no stone and no drift on the places its "clear" keeps (a root's foot, a den)
Usage: test_way_out.py [--part sandboxes/coral_trees/rocks.json] [--fault under|steep|sub|clear]      the fault must fail
The parts a profile names stand together: their rocks, stones and sand all count, and a part without ways is asked for its neighbour's. A place without any is asked for the level's trail, swum 1.9 m over the sand, with 1.1 m of room."""
import json, os, sys
import numpy as np
G = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); sys.path[:0] = [os.path.join(G, "tools/rock_cast"), os.path.join(G, "tools/reef_rock")]
from isle_build import Rock
from rock_fall import Drifted
from rock_way import Sand, read_glb
FAULT = sys.argv[sys.argv.index("--fault") + 1] if "--fault" in sys.argv else ""; PART = sys.argv[sys.argv.index("--part") + 1] if "--part" in sys.argv else "sandboxes/calm_garden/way_out.json"; BOX, FILE = os.path.split(os.path.join(G, PART)); A = os.path.join(G, "assets/world/lagoon_keyframe/style_nemo"); fails = []
def say(k, ok, text): fails.append(k) if not ok else None; print("PASS" if ok else "FAIL", k, text)
D = json.load(open(os.path.join(BOX, FILE))); P = json.load(open(os.path.join(BOX, "profile.json"))); files = [os.path.join(G, f[6:]) for f in D["ground"]]; need = files + [os.path.splitext(f)[0] + ".sand" for f in files] + [os.path.join(A, q, s["piece"] + e) for s in D["stones"] for q in ("", "baked") for e in (".glb", ".sdf")] + [os.path.join(G, s["near"][6:]) for s in D["stones"] if "near" in s]
gone = [f for f in need if not os.path.exists(f)]; say("W5", not gone and any(q.endswith(FILE) for q in P.get("beside", [])), "files: %d of %d, named by the profile" % (len(need) - len(gone), len(need)))
if gone: sys.exit("run tools/fetch_assets.py: " + ", ".join(gone[:3]))
MORE = [json.load(open(os.path.join(BOX, q))) for q in P.get("beside", []) if q != FILE]; laid = [need[len(files)]] + [os.path.join(G, f[6:-4] + ".sand") for q in MORE for f in q.get("ground", [])]      # the ways go past every part's rocks, over every part's sand
for q in MORE: D.setdefault("ways", q["ways"]) if q.get("ways") else None
ground = Sand(BOX); sands = [Drifted(ground, f) for f in dict.fromkeys(laid)]; sand = sands[0]; top = lambda x, y: np.max([q(x, y) for q in sands], axis=0); have = {}; rows = [(have.setdefault(s["piece"], Rock(os.path.join(A, s["piece"] + ".sdf"))), np.array(s["at"], float).reshape(3, 4)) for q in [D] + MORE for s in q.get("stones", [])]; room = lambda p: np.min([k.far(p, M[:, :3], M[:, 3]) for k, M in rows], axis=0)
trail = np.array(P["ground"].get("trail", []), float); ways, ROOM = (D["ways"], 1.5) if D.get("ways") else ({"trail": np.c_[trail[:, :2], ground(trail[:, 0], trail[:, 1]) + 1.9]}, 1.1)
for n, w in ways.items():
    w = np.array(w)[:, :3]; w = np.concatenate([a + (b - a) * np.linspace(0, 1, 12)[:, None] for a, b in zip(w[:-1], w[1:])]); w[:, 2] = w[:, 2] if D.get("ways") else ground(w[:, 0], w[:, 1]) + 1.9; r, u = room(w), w[:, 2] - top(w[:, 0], w[:, 1]); say("W1", r.min() > ROOM and u.min() > 1.2, "%s: rock %.1f m away at least, %.1f m of water under her" % (n, r.min(), u.min()))
under = total = 0
for r in [r for q in [D] + MORE for r in q.get("rubble", [])]:
    V = read_glb(os.path.join(A, r["piece"] + ".glb"))[0].astype(float)[::7]
    for m in r["at"]: M = np.array(m).reshape(3, 4); v = V @ M[:, :3].T + M[:, 3]; total += 1; under += (v[:, 2] - top(v[:, 0], v[:, 1]) + (1.0 if FAULT == "under" else 0) * -1).max() < 0
say("W2", under <= 0.05 * total, "%d of %d stones lie wholly under the sand" % (under, total))
g = sand.R.copy(); y, x = np.mgrid[:g.shape[0], :g.shape[1]]; Z = sand(sand.at[0] + x * sand.c, sand.at[1] + y * sand.c); Z = Z + g * (1.0 if FAULT == "steep" else 0); dy, dx = np.gradient(Z, sand.c); gy, gx = np.gradient(Z - g, sand.c); s = np.degrees(np.arctan(np.hypot(dx, dy))); bare = np.degrees(np.arctan(np.hypot(gx, gy))); q = np.stack([sand.at[0] + x * sand.c, sand.at[1] + y * sand.c, Z + 0.05], -1).reshape(-1, 3)
on = (g > 0.03) & (room(q).reshape(g.shape) > 0.3) & (bare < 28); steep = (s[on] > 37).mean(); say("W3", steep < 0.01, "%.1f %% of the drift is steeper than 37 degrees (steepest hundredth: %.0f)" % (100 * steep, np.percentile(s[on], 99)))
for v in P.get("vessels", []): at = np.array(v["at"], float) - ([-25, 14, 0] if FAULT == "sub" else [0, 0, 0]); far = min(np.linalg.norm(k.body @ M[:, :3].T + M[:, 3] - at, axis=1).min() for k, M in rows); up = at[2] - top(at[:1], at[1:2])[0]; say("W4", far > 3.5 and up > 1.5, "%s: %.1f m to the nearest big rock, %.1f m over the sand" % (v["kind"], far, up))
C = np.array(D.get("clear", []), float).reshape(-1, 3) + ([3, 0, 0] if FAULT == "clear" else [0, 0, 0]); xy = np.array([np.array(m).reshape(3, 4)[:2, 3] for r in D["rubble"] for m in r["at"]])
if len(C): t = np.linspace(0, 6.3, 24); deep = max(sand.R[tuple(np.round((np.stack([y + q * r * np.sin(t), x + q * r * np.cos(t)]) - np.array([[sand.at[1]], [sand.at[0]]])) / sand.c).astype(int))].max() for x, y, r in C for q in (0, 0.5, 0.95)); near = min((np.hypot(*(xy - c[:2]).T) - c[2]).min() for c in C); say("W6", deep < 0.03 and near > 0, "drift there %.2f m at most, the nearest stone %.1f m outside" % (deep, near))
sys.exit(bool(fails))

#!/usr/bin/env python3
"""The mother triggerfish's nest in the coral trees' open sand (sandboxes/grey_tree_nest): that place's sand is drawn from meshes, so her dish is laid on it: a low crater whose skirt sinks under the sand round it.
  AO_PARTS_OFF=nest_place godot --headless --path . --script res://tools/blockout/sand_patch.gd -- res://sandboxes/grey_tree_nest/profile.json 53.5 -21.5 4 0.125 /tmp/patch.json      the sand as it lies, WITHOUT the nest's part
  python3 tools/blockout/nest_dish.py /tmp/patch.json
Writes assets/world/coral_trees_nest_r1/dish.glb, sandboxes/coral_trees/nest_place.json and world_dress/coral_trees_nest.json. 2 Jan 2027."""
import json, math, os, random, sys
import numpy as np, trimesh
P = json.load(open(sys.argv[1])); HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../sandboxes/grey_tree_nest"); CX, CY, Y0 = 53.5, -21.5, 2.4
MID, TOP, WIDE, OUT = 0.03, 0.40, 1.30, 3.3      # m over the sand at the eggs and on the rim; the rim's middle; where the skirt is under
H = np.array([[np.nan if q is None else q for q in r] for r in np.array(P["h"], dtype=object).reshape(P["k"], P["k"])], float); assert not np.isnan(H).any()
def sand(x, y):
    u, v = (x - P["x"] + P["half"]) / P["step"], (y - P["y"] + P["half"]) / P["step"]; i, j = min(int(u), P["k"] - 2), min(int(v), P["k"] - 2); u -= i; v -= j
    return (H[j, i] * (1 - u) + H[j, i + 1] * u) * (1 - v) + (H[j + 1, i] * (1 - u) + H[j + 1, i + 1] * u) * v
def up(x, y):      # the dish over the sand: uneven rim, steep inside, long outside
    a = math.atan2(y, x); r = math.hypot(x, y) * (1 + 0.05 * math.sin(3 * a + 1) + 0.03 * math.sin(5 * a)); top = TOP * (1 + 0.22 * math.cos(a - 0.6) + 0.1 * math.sin(4 * a + 2))
    if r < WIDE: s = r / WIDE; return MID + (top - MID) * (s * s * (3 - 2 * s)) ** 1.1
    s = min((r - WIDE) / (OUT - WIDE), 1.0); return top * (1 - s) ** 3.0 - 0.06 * s * s * (3 - 2 * s)
def h(x, y): return sand(CX + x, CY + y) + up(x, y)
RINGS, TURN = 56, 96; V, F = [[CX, h(0, 0), -CY]], []
for i in range(1, RINGS + 1):
    r = OUT * 1.06 * (i / RINGS) ** 1.1
    V += [[CX + r * math.cos(t), h(r * math.cos(t), r * math.sin(t)), -(CY + r * math.sin(t))] for t in (2 * math.pi * k / TURN for k in range(TURN))]
for k in range(TURN):
    q = (k + 1) % TURN; F.append([0, 1 + k, 1 + q])
    for i in range(RINGS - 1): a, b = 1 + i * TURN, 1 + (i + 1) * TURN; F += [[a + k, b + k, b + q], [a + k, b + q, a + q]]
m = trimesh.Trimesh(np.array(V), np.array(F), process=False)
if m.face_normals[:, 1].mean() < 0: m.invert()
m.vertex_normals; m.export(os.path.join(HERE, "../../assets/world/coral_trees_nest_r1/dish.glb"), include_normals=True)
R = random.Random(11); bits = {k: [] for k in "abcd"}
for i in range(330):      # the bank she threw up, on one side (tools/blockout/nest_level.py)
    heap = i % 5 != 0; a = R.gauss(0.6, 0.62) if heap else R.uniform(0, 2 * math.pi); big = R.random() ** 3.5; out = abs(R.gauss(0.0, 0.34 if heap else 0.75)); r = WIDE * (R.uniform(0.55, 0.95) if i % 11 == 0 else 1.0 + out - 0.06); k = (0.03 + 0.12 * big) / (1.0 + 0.9 * out); x, y = r * math.cos(a), r * math.sin(a)
    if math.hypot(x, y) > 3.4: continue
    u, v, w = R.uniform(0, 2 * math.pi), R.uniform(-.5, .5), R.uniform(-.5, .5); cu, su, cv, sv, cw, sw = math.cos(u), math.sin(u), math.cos(v), math.sin(v), math.cos(w), math.sin(w)
    M = [[cu * cv, cu * sv * sw - su * cw, cu * sv * cw + su * sw], [su * cv, su * sv * sw + cu * cw, su * sv * cw - cu * sw], [-sv, cv * sw, cv * cw]]
    bits["abcd"[i % 4]].append([round(q, 4) for j, t in enumerate((CX + x, CY + y, sand(CX + x, CY + y) + max(up(x, y), 0) + 0.12 * k)) for q in [c * k for c in M[j]] + [t]])
json.dump({"schema": "scene-place/1", "what": "written by tools/blockout/nest_dish.py", "ground": ["res://assets/world/coral_trees_nest_r1/dish.glb"], "stones": [], "reef": [], "soft": [], "rubble": [{"piece": "v8_head_stone_" + k, "coat": "umber", "fresh": 0, "at": v} for k, v in bits.items()]}, open(os.path.join(HERE, "../coral_trees/nest_place.json"), "w"))
json.dump({"nest": [CX, round(h(0, 0) + Y0, 3), -CY], "solids": []}, open(os.path.join(HERE, "../../world_dress/coral_trees_nest.json"), "w")); print("DISH", len(V), "points", len(F), "faces; nest", h(0, 0), "rim", max(up(1.35 * math.cos(t), 1.35 * math.sin(t)) for t in np.linspace(0, 6.28, 90)))

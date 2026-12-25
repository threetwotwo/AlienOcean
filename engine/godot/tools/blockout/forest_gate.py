"""The corals of the forest gate picture (plans/look/dream_dec22/keyframes/forest_gate.jpg) in the game's Coral Trees: where the picture's camera looks, its corals stand in place of the level's own small
life (its maker left the small single pieces on the open sand out on purpose); everywhere else the level keeps its own. Run after coral_trees_level.py, and before coral_trees_bake.gd's corals:
  forest_gate.py <pack: scene.json of forest_gate_pack, and mesh/ with the GLBs of canyons_pack, garden_pack_big_shapes and forest_gate_pack together> <raw out> [kit]
  godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw out> <out folder> coral_trees"""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "..", "reef_rock"))
import picture_corals as PC
from canyons_level import at_once, skin_down
PACK, RAW = sys.argv[1:3]; os.makedirs(RAW, exist_ok=True)
PC.TINT = {n + i: t for n, t in (("thicket_cream_", [1.0, .86, .62]), ("staghorn_gold_", [1.05, .74, .48])) for i in "01"} | {"hfan_rose_0": [.95, .84, .42], "hfan_violet_0": [.85, .85, .6]}      # the gate lies in warm light: the cream thickets stood there chalk white beside the picture's sand brown, the gold ones pale
if "kit" in sys.argv: PC.kit(PACK, RAW, skin_down, at_once); sys.exit()      # only the corals' shapes and paint again; where they stand stays (forest_cliffs.py has moved some)
CAM, LOOK, HALF, FAR, DOWN = np.array([42., 10.5]), np.array([22., 5.9]), 47., 46., 22.5      # the picture's camera, degrees to each side, m; its zero lies this far under the water
F = os.path.join(HERE, "..", "..", "sandboxes", "coral_trees", "profile.json"); P = json.load(open(F)); life = P["forest"]["life"]
def seen(at): d = np.asarray(at, float)[:2] - CAM; far = np.hypot(*d); w = (LOOK - CAM) / np.hypot(*(LOOK - CAM)); return far < 3 or (far < FAR and np.dot(d, w) / far > np.cos(np.radians(HALF)))
own = [r for r in life if not r[0].startswith("pic_") and not seen(r[1])]
new = PC.rows(PACK, lambda q: np.asarray(q, float) - [0, 0, DOWN], lambda at: np.ones(len(at)), None)
P["forest"]["life"] = own + new; json.dump(P, open(F, "w"), separators=(",", ":")); PC.kit(PACK, RAW, skin_down, at_once)
print("own", len(life), "->", len(own), "and", len(new), "of the picture")

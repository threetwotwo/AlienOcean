"""python3.13 lop_golden.py atlas.blend OUT.json : where every joint of the Lop stands at rest, in ten poses, in every mood and tucked in on a ship, in game axes. tests/test_atlas_rig.gd holds adapters/godot/atlas_rig.gd against it."""
import bpy, sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from mathutils import Matrix, Vector; import lop_pose as LP
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); LP.rest(); G = Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
flat = lambda M: [round(M[r][c], 6) for c in range(4) for r in range(3)]      # three axes, then the place
def up(n):
    p = bpy.data.objects[n].parent
    while p and p.name not in LP.REST: p = p.parent
    return p.name if p else ""
def now(): bpy.context.view_layer.update(); return {n: flat(G @ bpy.data.objects[n].matrix_world @ G.inverted()) for n in LP.REST}
LP.blades(0, 0); LP.arms(0); out = {"parent": {n: up(n) for n in LP.REST}, "rest": now(), "poses": []}
def pose(t, blades, work=False):
    LP.blades(*blades); LP.arms(t, *([LP.WORK["L"], LP.WORK["R"]] if work else [])); out["poses"].append({"t": t, "blades": blades, "work": work, "at": now()})
for t in (0, .2, .4, .6, .7, .85, 1): pose(t, (0, 0))
pose(0, (25, 62)); pose(1, (78, -8), True); pose(.8, (78, -8), True)
for m in LP.MOODS: LP.arms(0); LP.mood(m); out["poses"].append({"t": 0, "mood": m, "at": now()})
for k in (.5, 1.):      # half way to his seat on a ship, and tucked in
    LP.arms(0); LP.lids(0); LP.look(0, 0)
    for s in "lr": LP.blade(s, 70, -8, 6, k)
    out["poses"].append({"t": 0, "blade": [70, -8, 6, k], "at": now()})
out["axis"] = {n: [round(x, 6) for x in (G.to_3x3() @ Vector(bpy.data.objects[n]["axis"]))] for n in ("ear_l", "ear_r")}
json.dump(out, open(sys.argv[2], "w"), separators=(",", ":")); print("GOLDEN", len(LP.REST), "joints", len(out["poses"]), "poses")

"""Route A lever 1 (plans/girl_body/BODY_ROUTE.md s4, s10): build the player girl's body in MPFB 2 and export its
GameEngine skeleton as data. Runs on Blender's Python (bpy 5.3, MPFB 2.0.18 installed as the extension
bl_ext.user_default.mpfb; see README.md here).

    python -I mpfb_girl.py OUT_DIR [--stature 1.45] [--blend BIG_DIR/girl_route_a.blend]

Writes OUT_DIR/girl_route_a.mpfb.json (MPFB's own human preset: macros, rig, nothing else; the body is data) and
OUT_DIR/girl_route_a_skeleton.json (every GameEngine bone's head, tail and roll in metres, Blender axes: +Z up, -Y the
body's front, +X her left; the mesh's stature and the macros it was built with).

The girl is 11 (docs/DESIGN.md 1.1): MPFB/MakeHuman age 0.2083 = 11 years (MakeHuman maps 1..25 years linearly onto
0..0.5: (11 - 1) / 48), gender 0 (female, full), the other macros at MPFB's defaults (universal race, average muscle,
weight, proportions). Only the height macro moves: it is searched so that the body mesh (vertex group "body", helpers
excluded) stands STATURE metres from sole to vertex.
"""
import sys, os, json, importlib, argparse
import bpy, addon_utils

ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("--stature", type=float, default=1.45)
ap.add_argument("--blend", default="")
args = ap.parse_args(sys.argv[1:])

bpy.utils.refresh_script_paths()
if addon_utils.enable("bl_ext.user_default.mpfb", default_set=True, handle_error=None) is None:
    sys.exit("MPFB is not installed as bl_ext.user_default.mpfb (see README.md)")
M = "bl_ext.user_default.mpfb"
mpfb = importlib.import_module(M)
HS = importlib.import_module(M + ".services.humanservice").HumanService
TS = importlib.import_module(M + ".services.targetservice").TargetService
HOP = importlib.import_module(M + ".entities.objectproperties").HumanObjectProperties

AGE_YEARS = 11.0
MACROS = {"gender": 0.0, "age": (AGE_YEARS - 1.0) / 48.0, "muscle": 0.5, "weight": 0.5, "proportions": 0.5,
          "height": 0.5, "cupsize": 0.5, "firmness": 0.5,
          "race": {"asian": 1.0 / 3.0, "caucasian": 1.0 / 3.0, "african": 1.0 / 3.0}}

for o in list(bpy.data.objects): bpy.data.objects.remove(o)

def body_extent(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    gi = obj.vertex_groups["body"].index
    zs = [ (ev.matrix_world @ v.co).z for v in me.vertices if any(g.group == gi and g.weight > 0.5 for g in obj.data.vertices[v.index].groups) ]
    ev.to_mesh_clear()
    return min(zs), max(zs)

def build(height):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    mac = json.loads(json.dumps(MACROS)); mac["height"] = height
    bm = HS.create_human(macro_detail_dict=mac, feet_on_ground=True)
    lo, hi = body_extent(bm)
    return bm, hi - lo, lo

lo_h, hi_h = 0.0, 1.0
bm, st, z0 = build(0.5)
print("height 0.5 -> stature %.4f" % st)
for _ in range(18):
    mid = 0.5 * (lo_h + hi_h)
    bm, st, z0 = build(mid)
    if st < args.stature: lo_h = mid
    else: hi_h = mid
    if abs(st - args.stature) < 0.0005: break
height = mid
print("height %.5f -> stature %.4f (sole z %.4f)" % (height, st, z0))
if abs(st - args.stature) > 0.002: sys.exit("could not reach the stature")

rig = HS.add_builtin_rig(bm, "game_engine", import_weights=True)
os.makedirs(args.out, exist_ok=True)
HS.serialize_to_json_file(bm, os.path.join(args.out, "girl_route_a.mpfb.json"))
bones = {}
for b in rig.data.bones:
    h = rig.matrix_world @ b.head_local; t = rig.matrix_world @ b.tail_local
    bones[b.name] = {"head": [round(h.x, 5), round(h.y, 5), round(h.z - z0, 5)],
                     "tail": [round(t.x, 5), round(t.y, 5), round(t.z - z0, 5)],
                     "parent": b.parent.name if b.parent else None}
# landmarks from the body mesh (vertex group "body"), sole at z 0
dg = bpy.context.evaluated_depsgraph_get(); ev = bm.evaluated_get(dg); me = ev.to_mesh()
gi = bm.vertex_groups["body"].index
V = [ev.matrix_world @ v.co for v in me.vertices if any(g.group == gi and g.weight > 0.5 for g in bm.data.vertices[v.index].groups)]
V = [type(v)((v.x, v.y, v.z - z0)) for v in V]
ev.to_mesh_clear()
sh_z = bones["upperarm_l"]["head"][2]; hj_z = bones["head"]["head"][2]
prof = {}
for v in V:      # the face's front profile on the midline: the most forward point of each 5 mm band
    if abs(v.x) < 0.004 and sh_z < v.z < hj_z and v.y < -0.02:
        k = round(v.z * 200); prof[k] = min(prof.get(k, 9.0), v.y)
ks = sorted(prof)
jump = max(range(1, len(ks)), key=lambda i: prof[ks[i - 1]] - prof[ks[i]])     # the chin's underside: the profile steps forward
foot = [v for v in V if v.x > 0.05 and v.z < 0.12]
land = {"vertex_z": round(max(v.z for v in V), 5), "chin_z": round(ks[jump] / 200.0, 5),
        "heel_y": round(max(v.y for v in foot), 5), "toe_y": round(min(v.y for v in foot), 5),
        "foot_w": round(max(v.x for v in foot) - min(v.x for v in foot), 5)}
# the hand's girth (the rig has none): each phalanx's mean radius about its bone over its middle half, and the palm's
# half thickness on its palm side (along the palm's normal, 30-70 % of the way from the wrist to the middle knuckle)
for m in bm.modifiers: m.show_viewport = False
dg = bpy.context.evaluated_depsgraph_get(); me = bm.evaluated_get(dg).to_mesh()
vgi = {g.name: g.index for g in bm.vertex_groups}
def wverts(bone, wmin):
    gi = vgi[bone]
    return [bm.matrix_world @ me.vertices[v.index].co for v in bm.data.vertices if any(g.group == gi and g.weight >= wmin for g in v.groups)]
def bhead(n): return rig.matrix_world @ rig.data.bones[n].head_local
def btail(n): return rig.matrix_world @ rig.data.bones[n].tail_local
girth = {}
for f in ["index", "middle", "ring", "pinky", "thumb"]:
    rr = []
    for i in (1, 2, 3):
        n = "%s_0%d_l" % (f, i); h = bhead(n); ax = (btail(n) - h).normalized(); L = (btail(n) - h).length
        rs = [((p - h) - ax * (p - h).dot(ax)).length for p in wverts(n, 0.6) if 0.25 * L < (p - h).dot(ax) < 0.75 * L]
        rr.append(round(sum(rs) / len(rs), 5))
    girth[f] = rr
w = bhead("hand_l"); ay = (bhead("middle_01_l") - w).normalized(); L = (bhead("middle_01_l") - w).length
ac = bhead("index_01_l") - bhead("pinky_01_l"); ax = (ac - ay * ac.dot(ay)).normalized(); nn = ay.cross(ax)
zs = [(p - w).dot(nn) for p in wverts("hand_l", 0.8) if 0.3 * L < (p - w).dot(ay) < 0.7 * L and abs((p - w).dot(ax)) < 0.012]
tip = btail("thumb_03_l") - w     # the palm's side: the one the thumb's tip lies to
side = 1.0 if tip.dot(nn) > 0.0 else -1.0
girth["palm_z"] = round(max(z * side for z in zs), 5); girth["back_z"] = round(max(-z * side for z in zs), 5)
land["hand_girth"] = girth
print("landmarks", land)
out = {"source": "MPFB %s (makehumancommunity/mpfb2), rig game_engine; assets and output CC0 (LICENSE.md C, D)" % ".".join(map(str, mpfb.VERSION)),
       "axes": "Blender: +Z up, -Y front, +X her left; metres; sole at z 0",
       "age_years": AGE_YEARS, "macros": {**MACROS, "height": round(height, 5)},
       "stature_m": round(st, 4), "landmarks": land, "bones": bones}
json.dump(out, open(os.path.join(args.out, "girl_route_a_skeleton.json"), "w"), indent=1)
if args.blend:
    os.makedirs(os.path.dirname(args.blend), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=args.blend)
print("wrote", args.out)

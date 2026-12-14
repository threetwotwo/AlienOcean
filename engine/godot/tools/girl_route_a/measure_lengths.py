"""Route A lever 1: measure the rig's segment lengths from the MPFB GameEngine export (plain Python, no bpy).

    python3 -I measure_lengths.py [ASSET_DIR]      (default: engine/godot/assets/girl/route_a)

Reads ASSET_DIR/girl_route_a_skeleton.json (tools/girl_route_a/mpfb_girl.py) and bone_map.json, writes
ASSET_DIR/girl_route_a_lengths.json: every length our rig (core/m04_body/body_rig.gd, hand_rig.gd, the stand-in
adapters/godot/body_skin.gd) takes from the body, how each is measured, and Thalassa's 1.38 m value it replaces
("thalassa", kept for thalassa_exact and the golden traces). core/m04_body/body_lengths.gd loads it at the rig's start.
Fails if the bone map does not cover every bone the measures use.

Landmark notes (our rig's points are not all the GameEngine bones' heads):
 - our chest point (spine_03's origin, pose chestPos) sits SH_UP under the shoulder joints (body_rig shoulder_l =
   chest + up 0.044), so the export's chest point is the upperarm heads' height less SH_UP;
 - our pelvis point is the hip joints' line (thigh heads), the torso's split pelvis-waist : waist-chest is ours
   (0.160 : 0.195, Thalassa's standing spans), its total is measured;
 - the head joint is the skull base (GameEngine head.head); the stand-in head is remapped about it: scale = the
   export's chin-to-vertex over the stand-in's (0.254 m), its chin as far under the joint as the export's.
"""
import json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ASSET = sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(HERE, "..", "..", "assets", "girl", "route_a"))
SH_UP = 0.044                       # body_rig: the shoulder joints over the chest point
STANDIN_HEAD = (-0.024, 0.230)      # body_skin head loft: chin and vertex, head local y (Thalassa's stylised head)
THALASSA = {                        # today's rig (1.38 m), body_rig.gd / hand_rig.gd before lever 1
    "stature_m": 1.38, "thigh_len": 0.345, "shin_len": 0.335, "upper_arm_len": 0.245, "forearm_len": 0.228,
    "shoulder_half_w": 0.132, "hip_half_w": 0.088, "pelvis_waist_len": 0.160, "waist_chest_len": 0.195,
    "neck_len": 0.118, "neck_base": 0.045, "neck_seg": 0.040, "head_scale": 1.0, "head_drop": 0.0,
    "hand_len": 0.063,
    "fingers": {"index": [[0.0165, 0.060], [0.022, 0.013, 0.010]], "middle": [[0.0055, 0.063], [0.024, 0.015, 0.011]],
                "ring": [[-0.0055, 0.060], [0.022, 0.014, 0.010]], "pinky": [[-0.0165, 0.054], [0.017, 0.011, 0.009]]},
    "thumb_cmc": [0.017, 0.010], "thumb_len": [0.026, 0.016, 0.013],
    "finger_r": {"index": 0.0064, "middle": 0.0068, "ring": 0.0062, "pinky": 0.0054}, "thumb_r": 0.0068, "palm_z": 0.016,
    "foot": {"ankle_h": 0.050, "heel_back": 0.026, "ball_fwd": 0.110, "toe_len": 0.032, "foot_len": 0.168, "foot_w": 0.056}}

sk = json.load(open(os.path.join(ASSET, "girl_route_a_skeleton.json")))
bmap = json.load(open(os.path.join(ASSET, "bone_map.json")))["map"]
B = sk["bones"]; LM = sk["landmarks"]
need = ["pelvis", "spine_03", "neck_01", "head", "upperarm_l", "upperarm_r", "lowerarm_l", "hand_l", "thigh_l", "thigh_r",
        "calf_l", "foot_l", "ball_l"] + ["%s_0%d_l" % (f, i) for f in ("thumb", "index", "middle", "ring", "pinky") for i in (1, 2, 3)]
missing = [n for n in need if n not in B or bmap.get(n) is None]
if missing: sys.exit("bone map / export lacks: %s" % missing)

def v(n, end="head"): return B[n][end]
def sub(a, b): return [a[i] - b[i] for i in range(3)]
def dot(a, b): return sum(a[i] * b[i] for i in range(3))
def ln(a): return math.sqrt(dot(a, a))
def seg(n): return ln(sub(v(n, "tail"), v(n)))
def nrm(a): l = ln(a); return [x / l for x in a]

hip_z = 0.5 * (v("thigh_l")[2] + v("thigh_r")[2])
chest_z = 0.5 * (v("upperarm_l")[2] + v("upperarm_r")[2]) - SH_UP
torso = chest_z - hip_z
t_split = THALASSA["pelvis_waist_len"] / (THALASSA["pelvis_waist_len"] + THALASSA["waist_chest_len"])
head_h = LM["vertex_z"] - LM["chin_z"]
head_scale = head_h / (STANDIN_HEAD[1] - STANDIN_HEAD[0])
chin_below = v("head")[2] - LM["chin_z"]            # the export's chin under its head joint
head_drop = STANDIN_HEAD[0] * head_scale + chin_below  # head-local y' = y * scale - drop

# hand frame (left): y along wrist -> middle knuckle, x across toward the thumb's side (index side)
w = v("hand_l"); mk = v("middle_01_l")
ay = nrm(sub(mk, w))
ac = sub(v("index_01_l"), v("pinky_01_l")); ax = nrm(sub(ac, [ay[i] * dot(ac, ay) for i in range(3)]))
x_mid = 0.5 * (dot(sub(v("index_01_l"), w), ax) + dot(sub(v("pinky_01_l"), w), ax))     # our hand bone runs down the knuckle line's middle
def hand_xy(p): d = sub(p, w); return [round(dot(d, ax) - x_mid, 5), round(dot(d, ay), 5)]
fingers = {f: [hand_xy(v(f + "_01_l")), [round(seg("%s_0%d_l" % (f, i)), 5) for i in (1, 2, 3)]] for f in ("index", "middle", "ring", "pinky")}
hand_len = ln(sub(mk, w))
G = LM["hand_girth"]     # mesh: each phalanx's mean radius, the palm's half thickness (mpfb_girl.py)
finger_r = {f: G[f][0] for f in ("index", "middle", "ring", "pinky")}     # the knuckle's radius: the first phalanx's

ank = v("foot_l"); ball = v("ball_l")
foot = {"ankle_h": round(ank[2], 5), "heel_back": round(LM["heel_y"] - ank[1], 5), "ball_fwd": round(ank[1] - ball[1], 5),
        "toe_len": round(seg("ball_l"), 5), "foot_len": round(LM["heel_y"] - LM["toe_y"], 5), "foot_w": LM["foot_w"]}

M = {"stature_m": sk["stature_m"], "thigh_len": seg("thigh_l"), "shin_len": seg("calf_l"),
     "upper_arm_len": seg("upperarm_l"), "forearm_len": seg("lowerarm_l"),
     "shoulder_half_w": 0.5 * abs(v("upperarm_l")[0] - v("upperarm_r")[0]),
     "hip_half_w": 0.5 * abs(v("thigh_l")[0] - v("thigh_r")[0]),
     "pelvis_waist_len": torso * t_split, "waist_chest_len": torso * (1.0 - t_split),
     "neck_len": v("head")[2] - chest_z, "neck_base": v("neck_01")[2] - chest_z, "neck_seg": 0.5 * seg("neck_01"),
     "head_scale": head_scale, "head_drop": head_drop, "hand_len": hand_len,
     "fingers": fingers, "thumb_cmc": hand_xy(v("thumb_01_l")), "thumb_len": [round(seg("thumb_0%d_l" % i), 5) for i in (1, 2, 3)],
     "finger_r": finger_r, "thumb_r": G["thumb"][1], "palm_z": G["palm_z"], "foot": foot}
# (lever 1b) the arm's split. MPFB's GameEngine joints sit on MakeHuman's own measuring landmarks (its rulers
# upperarm 8274->10037, lowerarm 10040->10548: within ~1 cm of the joints along the arm), and the arm's whole reach is a
# child's (span 2 x (shoulder half width + upper arm + forearm + wrist->fingertip 0.156 on the mesh) = 0.98 x stature;
# children of 11: about 1.0), but the elbow sits high: upper arm : forearm 1.07, where Dempster's joint-centre segments
# (Winter 2009, Table 4.1 / Fig 4.1, after Drillis & Contini 1966: glenohumeral axis -> elbow axis 0.186 H, elbow axis ->
# wrist 0.146 H) give 1.27. The measured shoulder -> wrist is kept and split at Dempster's ratio (lever1.md, "1b").
ARM_SPLIT = 0.186 / (0.186 + 0.146)
M["mpfb_upper_arm_len"] = M["upper_arm_len"]; M["mpfb_forearm_len"] = M["forearm_len"]
arm = M["upper_arm_len"] + M["forearm_len"]
M["upper_arm_len"] = arm * ARM_SPLIT; M["forearm_len"] = arm * (1.0 - ARM_SPLIT)
for k in M:
    if isinstance(M[k], float): M[k] = round(M[k], 5)
HOW = {"thigh_len": "thigh_l head -> tail", "shin_len": "calf_l head -> tail", "upper_arm_len": "(1b) upperarm_l + lowerarm_l lengths (shoulder -> wrist) x 0.186/0.332 (Dempster / Winter Table 4.1 split)",
       "forearm_len": "(1b) the same x 0.146/0.332; MPFB's own split kept as mpfb_upper_arm_len / mpfb_forearm_len", "shoulder_half_w": "half the upperarm heads' spacing (x)",
       "hip_half_w": "half the thigh heads' spacing (x)",
       "pelvis_waist_len": "torso (chest point z - thigh heads z) x our split 0.160/0.355",
       "waist_chest_len": "torso x 0.195/0.355", "neck_len": "chest point -> head.head (skull base), z",
       "neck_base": "chest point -> neck_01.head, z", "neck_seg": "neck_01 length / 2 (neck_lower, neck_upper)",
       "head_scale": "mesh chin -> vertex over the stand-in head's 0.254", "head_drop": "stand-in head-local y' = y*scale - drop (chin as far under the joint as the export's)",
       "hand_len": "hand_l head -> middle_01_l head", "fingers": "per finger: knuckle (x to thumb side, y along) in the hand frame, phalanx lengths (_01.._03 head -> tail)",
       "thumb_cmc": "thumb_01_l head in the hand frame (x, y)", "thumb_len": "thumb_01..03_l lengths",
       "finger_r": "each finger's knuckle radius: its first phalanx's mean radius about the bone (mesh)",
       "thumb_r": "the thumb's radius: thumb_02's mean radius (thumb_01 is the thenar)", "palm_z": "the palm's half thickness on the palm side (mesh, along the palm's normal)", "foot": "measured, NOT applied in lever 1 (the sole plate stays; see lever1.md)"}
out = {"source": sk["source"], "skeleton": "girl_route_a_skeleton.json", "age_years": sk["age_years"],
       "applied": [k for k in M if k not in ("stature_m", "foot", "mpfb_upper_arm_len", "mpfb_forearm_len")], "measured": M, "thalassa": THALASSA, "how": HOW}
json.dump(out, open(os.path.join(ASSET, "girl_route_a_lengths.json"), "w"), indent=1)
print("%-18s %9s %9s %7s" % ("segment", "thalassa", "measured", "change"))
for k in M:
    if isinstance(M[k], float) and isinstance(THALASSA.get(k), float):
        print("%-18s %9.4f %9.4f %+6.1f%%" % (k, THALASSA[k], M[k], (M[k] / THALASSA[k] - 1.0) * 100.0 if THALASSA[k] else 0.0))
print("fingers", fingers, "thumb", M["thumb_cmc"], M["thumb_len"]); print("foot", foot)

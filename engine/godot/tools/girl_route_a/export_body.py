"""Route A lever 2 (plans/girl_body/BODY_ROUTE.md s6.3, s7, s10): export the MPFB 2 body of the 11-year-old girl to glTF,
renamed onto our skeleton, with LODs, the region masks in vertex colour and the bind frames our rig needs. Runs on
Blender's Python (bpy 5.3, MPFB 2.0.18; see README.md here) and the creature export stage's LOD step
(creatures/maker/creature_maker/blender/lods.py, meshoptimizer).

    python -I export_body.py BLEND_IN OUT_DIR [--blend OUT_BLEND]

BLEND_IN is lever 1's girl_route_a.blend (mpfb_girl.py: MPFB human, GameEngine rig, 1.45 m). Writes
  OUT_DIR/girl_body.glb             the body (3 LODs, eyes, armature with OUR bone names), CC0 like its source
  OUT_DIR/girl_body_bind.json       per bone: the rest frame in our rig's conventions (Godot axes) that the game binds
                                    the mesh with (adapters/godot/body_model.gd), the LOD tri counts, shape keys, how
What is done to the MPFB body, in order:
  1. its macro targets (age 11, female, height to 1.45 m) are baked into the mesh; MakeHuman's own expression units
     (core MPFB data, CC0: eye closure L/R, mouth open) are added as shape keys on top (LOD0 only), each the mean of the
     three race variants (the body's race macro is 1/3 each);
  2. the helper geometry is cut away (tights, skirt, hair, teeth, tongue, lash and eye helpers): the suit is the body's
     own surface. Two eyes are built as UV spheres on the helper eyes' centres and size (pupil and iris as clean rings,
     painted in vertex colour like the stand-in's), weighted 1.0 to eye_l / eye_r;
  3. turned to face -Y in Blender (glTF/Godot -Z, our rig's front), soles at z 0;
  4. the armature is renamed onto ours (assets/girl/route_a/bone_map.json): Root dropped; neck_01 split at its middle into
     neck_lower + neck_upper (weights split by the vertex's place along the bone, a smooth 25-75 % hand-over); eye_l/r,
     lid_l/r (on the eye centres) and jaw (our rig's hinge) added. The lids and jaw carry no weights: blink and mouth are
     the shape keys (body_model.gd drives them from the rig's lid and jaw angles);
  5. the region masks go to COLOR_0 (BODY_ROUTE 6.3): R skin (the face's front cone, as the stand-in: the back and top of
     the head are the suit's hood; the hands; the feet), G the suit's coral trim (a stripe down each side of the torso and
     the outside / inside of each limb, on the bone's hinge axis as the stand-in), B painted features (the soles, the
     brows, the upper lash line on the eyelid's rim). The eyes carry their colour as COLOR_0 and UV2.x = 1;
  6. LOD1 and LOD2 from meshoptimizer (lods.simplify: seam-aware, the LODs share LOD0's vertices, weights and colours).
Route A lever 3a adds, behind AO_GIRL_BODY=mpfb like the rest:
  7. the foot plate the rig stands on, measured on this mesh (bind json "foot_plate": ankle height over the sole, heel /
     toe ends, the plate's corners where the sole touches flat ground, the ball; the mean of both feet in the foot
     bone's frame, levelled by the sole's own pitch). The rig takes it in place of the stand-in's (body_rig set_foot);
  8. the face: expression units as shape keys brow_raise, brow_knit, smile, squint, lips_close (each a weighted mix of
     MakeHuman units), the lips closed at rest (LIPS_CLOSED of mouth-compression baked in, mouth-open taken back until
     the lips' inner edges meet), and a small "face" mesh: the upper lashes (MPFB's lash helper, moving with eye
     closure), simple teeth (the teeth helpers, the lower set moving with mouth open) and a dark mouth bag behind them,
     in vertex colour, weighted 1.0 to the head, with the same shape keys.
No hair (lever 4), no style sculpt (lever 3b). The eyebrows01 / eyelashes01 / faceunits01 packs were not reachable from the
build box (their host is blocked and the makehuman-assets repository asks for credentials), so brows and lashes are painted.
"""
import sys, os, json, math, gzip, argparse, importlib.util
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ap = argparse.ArgumentParser()
ap.add_argument("blend_in")
ap.add_argument("out")
ap.add_argument("--blend", default="")
ap.add_argument("--lod1", type=int, default=12000)
ap.add_argument("--lod2", type=int, default=4000)
args = ap.parse_args(sys.argv[1:])

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
ASSET = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "girl", "route_a"))
spec = importlib.util.spec_from_file_location("lods", os.path.join(REPO, "creatures", "maker", "creature_maker", "blender", "lods.py"))
LODS = importlib.util.module_from_spec(spec); spec.loader.exec_module(LODS)
LEN = json.load(open(os.path.join(ASSET, "girl_route_a_lengths.json")))["measured"]
BMAP = json.load(open(os.path.join(ASSET, "bone_map.json")))["map"]

import addon_utils
bpy.utils.refresh_script_paths()
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True, handle_error=None)
MPFB_DATA = os.path.join(os.path.dirname(importlib.import_module("bl_ext.user_default.mpfb").__file__), "data")

bpy.ops.wm.open_mainfile(filepath=args.blend_in)
human = bpy.data.objects["Human"]
rig = bpy.data.objects["Human.rig"]
me = human.data
NV = len(me.vertices)

# ------------------------------------------------------------------ 1. bake the macros, add the expression units
def read_target(path):
    d = {}
    with gzip.open(path, "rt") as f:
        for ln in f:
            p = ln.split()
            if len(p) == 4 and not ln.startswith("#"): d[int(p[0])] = (float(p[1]), float(p[2]), float(p[3]))
    return d

kb = me.shape_keys.key_blocks
B0 = np.array([v.co[:] for v in kb["Basis"].data])
mix = B0.copy()
for k in kb:
    if k.name == "Basis": continue
    assert k.relative_key.name == "Basis"
    mix += k.value * (np.array([v.co[:] for v in k.data]) - B0)
# (lever 3a) the face: each shape key is a sum of MakeHuman's expression units (CC0 core data), at a weight; the
# style is simplified (style A), so a few broad shapes, symmetric (felt expressions are; papers: character_motion)
UNITS = {"eye_close_l": [("eye-left-closure", 1.0)], "eye_close_r": [("eye-right-closure", 1.0)], "mouth_open": [("mouth-open", 1.0)],
         "brow_raise": [("eyebrows-left-up", 1.0), ("eyebrows-right-up", 1.0), ("eyebrows-left-inner-up", 0.35), ("eyebrows-right-inner-up", 0.35)],
         "brow_knit": [("eyebrows-left-down", 0.8), ("eyebrows-right-down", 0.8), ("eyebrows-left-inner-up", 0.25), ("eyebrows-right-inner-up", 0.25)],
         "smile": [("mouth-corner-puller", 0.9), ("mouth-upward-retraction", 0.15)],
         "squint": [("eye-left-slit", 1.0), ("eye-right-slit", 1.0)],
         "lips_close": [("mouth-compression", 1.0)]}
LIPS_CLOSED = 0.3     # share of mouth-compression baked into the rest mesh: the lips meet at rest (they stood 1.8 mm apart)
# MakeHuman target files are in its own units (decimetres, Y up, Z front): as MPFB loads them (TargetService), x, -z, y / 10
deltas = {}
for nm, units in UNITS.items():
    dsum = np.zeros_like(B0)
    for unit, wt in units:
        for race in ("african", "asian", "caucasian"):
            for i, (x, y, z) in read_target(os.path.join(MPFB_DATA, "targets", "expression", "units", race, unit + ".target.gz")).items():
                dsum[i] += np.array((x, -z, y)) * 0.1 / 3.0 * wt
    deltas[nm] = dsum
# MPFB loads targets on a base scaled 1:10 already; verify the scale against MPFB's own loader on one unit
tk = importlib.import_module("bl_ext.user_default.mpfb.services.targetservice").TargetService.load_target(
    human, os.path.join(MPFB_DATA, "targets", "expression", "units", "caucasian", "mouth-open.target.gz"), weight=0.0, name="probe")
probe = np.array([v.co[:] for v in tk.data]) - B0
mine = np.zeros_like(B0)
for i, (x, y, z) in read_target(os.path.join(MPFB_DATA, "targets", "expression", "units", "caucasian", "mouth-open.target.gz")).items():
    mine[i] = np.array((x, -z, y)) * 0.1
sel = np.abs(probe).sum(1) > 1e-6
ratio = np.linalg.norm(probe[sel]) / max(1e-9, np.linalg.norm(mine[sel]))
cosang = float((probe[sel] * mine[sel]).sum() / (np.linalg.norm(probe[sel]) * np.linalg.norm(mine[sel])))
print("target loader check: |mpfb| / |mine| = %.4f, cos %.5f" % (ratio, cosang))
for nm in deltas: deltas[nm] *= ratio
assert cosang > 0.999, "target axes differ from MPFB's loader"
human.shape_key_clear()
LIP_PAIR = (474, 493)      # hm08 base vertices: the upper lip's inner edge and the lower lip's, on the midline
gap0 = float(np.linalg.norm(mix[LIP_PAIR[0]] - mix[LIP_PAIR[1]]))
# the lips closed at rest (baked: every LOD has it): a little of mouth-compression for the lips' shape, then mouth-open
# taken back until the two inner edges meet (the jaw closes by that share: about 2 mm at the chin)
mix += LIPS_CLOSED * deltas.pop("lips_close")
d_mo = deltas["mouth_open"]; gv = mix[LIP_PAIR[0]] - mix[LIP_PAIR[1]]; dg = d_mo[LIP_PAIR[0]] - d_mo[LIP_PAIR[1]]
k_close = float(np.clip((gv @ dg) / (dg @ dg), 0.0, 0.2))        # least squares: gv - k dg -> 0
mix -= k_close * d_mo
print("lips: mouth-open taken back x %.3f" % k_close)
print("lips at rest: inner edges %.2f mm apart, closed %.2f mm" % (gap0 * 1000, float(np.linalg.norm(mix[LIP_PAIR[0]] - mix[LIP_PAIR[1]])) * 1000))
for i, v in enumerate(me.vertices): v.co = Vector(mix[i])
me.update()

# ------------------------------------------------------------------ 2. groups, helper cut, eyes
vgi = {g.name: g.index for g in human.vertex_groups}
def members(name, wmin=0.5):
    gi = vgi[name]
    return [v.index for v in me.vertices if any(g.group == gi and g.weight > wmin for g in v.groups)]
body_ids = set(members("body"))
P = np.array([v.co[:] for v in me.vertices])
z0 = min(P[i][2] for i in body_ids)
eye_c = {}; eye_r = {}
for sd, hn in (("l", "helper-l-eye"), ("r", "helper-r-eye")):
    ids = members(hn); Q = P[ids]
    c = Q.mean(0); eye_c[sd] = c; eye_r[sd] = float(np.linalg.norm(Q - c, axis=1).mean())
print("eyes (blender, unrotated):", {k: (eye_c[k].round(4).tolist(), round(eye_r[k], 4)) for k in eye_c})

# the suit is the body's surface (BODY_ROUTE 4 step 3; she is about 11, the suit is modest): MakeHuman's nipple and genital
# forms are smoothed out of it, and it bridges the cleft between the buttocks (MakeHuman's landmark groups and boxes on the
# pelvis, three rings round them: Laplacian
# smoothing flattens the forms into the suit's surface, then Taubin passes even it out without shrinking it further)
adj = [[] for _ in range(NV)]
for e in me.edges:
    a, b = e.vertices
    if a in body_ids and b in body_ids: adj[a].append(b); adj[b].append(a)
wsm = np.zeros(NV)
for gname_, wmin in (("nipple", 0.0), ("nippleTip", 0.0), ("genitals", 0.0)):
    if gname_ in vgi:
        for i in members(gname_, wmin):
            if i in body_ids: wsm[i] = 1.0
# the groin: the base's female crotch contour (no landmark group on the body itself; 'genitals' is helper geometry, cut below):
# the front of the pelvis between the thighs, from the hip joints' height down to the crotch, fading out at the edges
hipj = 0.5 * (np.array(rig.data.bones["thigh_l"].head_local[:]) + np.array(rig.data.bones["thigh_r"].head_local[:]))
for i in body_ids:
    x, y, z = P[i]
    wx = 1.0 - min(1.0, max(0.0, (abs(x) - 0.028) / 0.022))
    wz = min(1.0, max(0.0, (z - (hipj[2] - 0.12)) / 0.02)) * (1.0 - min(1.0, max(0.0, (z - (hipj[2] + 0.01)) / 0.03)))
    wy = 1.0 if y < hipj[1] + 0.005 else 0.0
    wsm[i] = max(wsm[i], wx * wz * wy)
    # and the back: the suit bridges the cleft between the buttocks (neoprene does not follow it in)
    bx = 1.0 - min(1.0, max(0.0, (abs(x) - 0.020) / 0.020))
    bz = min(1.0, max(0.0, (z - (hipj[2] - 0.13)) / 0.02)) * (1.0 - min(1.0, max(0.0, (z - (hipj[2] + 0.05)) / 0.03)))
    if y > hipj[1] + 0.02: wsm[i] = max(wsm[i], bx * bz)
for ring in (0.75, 0.5, 0.25):
    edge = [i for i in range(NV) if wsm[i] == 0.0 and any(wsm[j] > ring for j in adj[i])]
    for i in edge: wsm[i] = ring
Q = P.copy()
for it in range(80):
    for lam in ((0.6,) if it < 40 else (0.5, -0.53)):
        nq = Q.copy()
        for i in np.nonzero(wsm)[0]:
            if adj[i]: nq[i] = Q[i] + lam * wsm[i] * (Q[adj[i]].mean(0) - Q[i])
        Q = nq
# the chest: each nipple is taken back to the smooth surface round it: a quadric fitted to the chest in a ring 1.6-3.2 cm
# from the tip (MakeHuman's 'nippleTip' group), in the ring's own plane; inside 1.0 cm the surface IS the quadric, fading
# back to the mesh by 1.6 cm (a diffusion flattens a bump this wide too slowly: the tip stood 3.5 mm proud after 80 passes)
if "nippleTip" in vgi:
    tip_all = [i for i in members("nippleTip", 0.0) if i in body_ids]
    for sgn in (1.0, -1.0):
        ti = [i for i in tip_all if Q[i][0] * sgn > 0]
        if not ti: continue
        c = Q[ti].mean(0); dd = np.linalg.norm(Q - c, axis=1)
        ring = [i for i in body_ids if 0.016 < dd[i] < 0.032 and Q[i][1] < c[1] + 0.02]
        rc = Q[ring].mean(0); _, _, vt = np.linalg.svd(Q[ring] - rc); e1, e2, nn = vt[0], vt[1], vt[2]
        loc = lambda p_: np.array([(p_ - rc) @ e1, (p_ - rc) @ e2, (p_ - rc) @ nn])
        R_ = np.array([loc(Q[i]) for i in ring]); u_, v_, h_ = R_[:, 0], R_[:, 1], R_[:, 2]
        A_ = np.stack([np.ones_like(u_), u_, v_, u_ * u_, u_ * v_, v_ * v_], 1); coef = np.linalg.lstsq(A_, h_, rcond=None)[0]
        for i in body_ids:
            if dd[i] < 0.016 and Q[i][1] < c[1] + 0.02:
                l_ = loc(Q[i]); hq = coef @ np.array([1, l_[0], l_[1], l_[0] ** 2, l_[0] * l_[1], l_[1] ** 2])
                w_ = 1.0 - min(1.0, max(0.0, (dd[i] - 0.010) / 0.006))
                Q[i] = Q[i] + nn * (hq - l_[2]) * w_
moved = np.linalg.norm(Q - P, axis=1)
if "nippleTip" in vgi:
    tip_i = [i for i in members("nippleTip", 0.0) if i in body_ids]
    for nm_, PP in (("before", P), ("after", Q)):
        for sgn in (1.0, -1.0):
            ti = [i for i in tip_i if P[i][0] * sgn > 0]; c = PP[ti].mean(0)
            dd = np.linalg.norm(PP - c, axis=1); ring = [i for i in body_ids if 0.009 < dd[i] < 0.013 and PP[i][1] < c[1] + 0.02]
            rc = PP[ring].mean(0); u, sv, vt = np.linalg.svd(PP[ring] - rc); nn = vt[2] * (1 if vt[2][1] < 0 else -1)
            print("nipple %s side %+d: tip over the 1.1 cm ring plane %.4f m" % (nm_, sgn, float((c - rc) @ nn)))
print("suit smoothing: %d verts (%s), moved max %.4f m" % (int((wsm > 0).sum()), {g: len([i for i in members(g, 0.0) if i in body_ids]) for g in ("nipple", "genitals") if g in vgi}, float(moved.max())))
for i in np.nonzero(wsm)[0]: me.vertices[i].co = Vector(Q[i])
P = Q
me.update()
# (lever 3a) the face's small parts from MakeHuman's own helper geometry (CC0 base mesh): the upper lashes (a simple
# strip on each upper lid, which the eye closure units move with the lid) and the teeth (the lower row rides mouth-open).
# They become their own mesh (girl_face), coloured in vertex colour like the eyes, weighted to the head.
FACE_PARTS = {"helper-l-eyelashes-2": "lash", "helper-r-eyelashes-2": "lash", "helper-upper-teeth": "teeth", "helper-lower-teeth": "teeth"}
FACE_COL = {"lash": (0.035, 0.024, 0.020), "teeth": (0.60, 0.57, 0.52)}       # linear: dark brown-black; off-white
face_ids = []; face_kind = {}
for g_, kind_ in FACE_PARTS.items():
    for i in members(g_, 0.5):
        if i not in face_kind: face_ids.append(i); face_kind[i] = kind_
face_pos = {i: n for n, i in enumerate(face_ids)}
lower_teeth = set(members("helper-lower-teeth", 0.5))
face_polys = [[face_pos[v] for v in pp.vertices] for pp in me.polygons if all(v in face_pos for v in pp.vertices)]
face_P = P[face_ids].copy()
face_D = {k: deltas[k][face_ids].copy() for k in deltas}
print("face parts: %d verts, %d faces (%s)" % (len(face_ids), len(face_polys), {k: sum(1 for i in face_ids if face_kind[i] == k) for k in FACE_COL}))
# delete everything but the body
bpy.context.view_layer.objects.active = human
for m in list(human.modifiers):
    if m.type == "MASK": human.modifiers.remove(m)
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
keep_old = sorted(body_ids)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in body_ids], context="VERTS")
bm.to_mesh(me); bm.free(); me.update()
assert len(me.vertices) == len(keep_old)
old_of = np.array(keep_old)          # new vertex i was base vertex old_of[i]
for g in list(human.vertex_groups):
    if g.name.startswith("helper") or g.name.startswith("joint") or g.name in ("body", "HelperGeometry", "JointCubes", "Left", "Mid", "Right"):
        human.vertex_groups.remove(g)

# ------------------------------------------------------------------ 3. face -Y (glTF / Godot -Z), soles at 0
R180 = Matrix.Rotation(math.pi, 4, "Z")
T = Matrix.Translation((0, 0, -z0)) @ R180
me.transform(T); me.update()
for k in deltas: deltas[k] = deltas[k][old_of] * np.array([-1.0, -1.0, 1.0])
for k in face_D: face_D[k] = face_D[k] * np.array([-1.0, -1.0, 1.0])
face_P = np.array([(T @ Vector(p_))[:] for p_ in face_P])
for sd in eye_c: eye_c[sd] = np.array(T @ Vector(eye_c[sd]))
# her left eye now at -X (Blender); keep our names: l = her left
rig.data.transform(T)
me.materials.clear()

def bhead(n): return np.array(rig.data.bones[n].head_local[:])
def btail(n): return np.array(rig.data.bones[n].tail_local[:])
MP = {b.name: (bhead(b.name), btail(b.name)) for b in rig.data.bones}   # MPFB joints, final Blender space

# ------------------------------------------------------------------ 4. armature onto our names
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
eb = rig.data.edit_bones
if "Root" in eb:
    for c in eb["Root"].children: c.parent = None
    eb.remove(eb["Root"])
nk = eb["neck_01"]; nh, nt = Vector(nk.head), Vector(nk.tail); mid = (nh + nt) * 0.5
nk.name = "neck_lower"; nk.tail = mid
nu = eb.new("neck_upper"); nu.head = mid; nu.tail = nt; nu.parent = nk; nu.roll = nk.roll
eb["head"].parent = nu
for sd in ("l", "r"):
    for nm in ("eye_", "lid_"):
        e = eb.new(nm + sd); e.head = Vector(eye_c[sd]); e.tail = Vector(eye_c[sd]) + Vector((0, 0.02, 0)); e.parent = eb["head"]
hj = Vector(MP["head"][0])
s = float(LEN["head_scale"]); drop = float(LEN["head_drop"])
JAW_HINGE_Y = 0.072 * s - drop       # body_rig JAW_HINGE (0, 0.072, 0) on the measured head (BodyLengths.head_pt)
j = eb.new("jaw"); j.head = hj + Vector((0, 0, JAW_HINGE_Y)); j.tail = j.head + Vector((0, 0.03, 0)); j.parent = eb["head"]
TWIST_K = 3       # forearm twist bones per arm (see below)
FOOT = {}         # (lever 3a) the measured foot, per side (rest frames below)
CORNER_H = 0.007  # m: the sole under a plate corner at most this over the ground (the corner point stands 4 mm over it: within 3-4 mm of the skin)
INF = float("inf")
for sd in ("l", "r"):
    la = eb["lowerarm_" + sd]
    for k in range(1, TWIST_K + 1):
        tb = eb.new("lowerarm_tw%d_%s" % (k, sd)); tb.head = la.head; tb.tail = la.tail; tb.roll = la.roll; tb.parent = la
for b in eb: b.use_deform = True
bpy.ops.object.mode_set(mode="OBJECT")
# neck weights: split by the place along neck_01
# (Blender renamed the vertex group with the bone: neck_lower holds neck_01's weights)
g_lo = human.vertex_groups["neck_01"] if "neck_01" in human.vertex_groups else human.vertex_groups["neck_lower"]
g_lo.name = "neck_lower"; g_up = human.vertex_groups.new(name="neck_upper")
nh_a, nt_a = np.array(nh[:]), np.array(nt[:]); ax = nt_a - nh_a; L2 = float(ax @ ax)
for v in me.vertices:
    for g in list(v.groups):
        if g.group == g_lo.index and g.weight > 0.0:
            w0 = g.weight
            t = float((np.array(v.co[:]) - nh_a) @ ax) / L2
            u = min(1.0, max(0.0, (t - 0.25) / 0.5)); u = u * u * (3 - 2 * u)
            g_lo.add([v.index], w0 * (1 - u), "REPLACE"); g_up.add([v.index], w0 * u, "REPLACE")
BONE_SET = set(b.name for b in rig.data.bones)
dropped = [g.name for g in human.vertex_groups if g.name not in BONE_SET]
for nm in dropped: human.vertex_groups.remove(human.vertex_groups[nm])     # MakeHuman's landmark groups (no bone, no weight)
print("dropped %d non-bone vertex groups" % len(dropped))
OUR_BONES = [b.name for b in rig.data.bones]

# ------------------------------------------------------------------ rest frames in our rig's conventions (Godot axes)
def G(v): return np.array([v[0], v[2], -v[1]])          # Blender (front -Y after the turn) -> glTF / Godot
def nrm(v): return v / np.linalg.norm(v)
def perp(v, d): return v - d * float(v @ d)
X, Y, Z = np.eye(3)
W = {n: (G(MP[n][0]), G(MP[n][1])) for n in MP}          # joints, Godot
F = {}
def put(n, o, x, y): y = nrm(y); x = nrm(perp(x, y)); F[n] = (o, x, y, np.cross(x, y))
I3 = (X, Y, Z)
# torso (body_rig _skeleton): pelvis = the hip joints' line; chest = the shoulders' height less SH_UP, at their depth
p0 = 0.5 * (W["thigh_l"][0] + W["thigh_r"][0])
shm = 0.5 * (W["upperarm_l"][0] + W["upperarm_r"][0])
p3 = shm - Y * 0.044
F["pelvis"] = (p0, X, Y, Z); F["spine_03"] = (p3, X, Y, Z)
Lt = float(np.linalg.norm(p3 - p0)); t0 = Y * Lt; t1 = Y * Lt
for nm, u in (("spine_01", 0.36), ("spine_02", 0.68)):
    h00 = 2 * u ** 3 - 3 * u ** 2 + 1; h10 = u ** 3 - 2 * u ** 2 + u; h01 = -2 * u ** 3 + 3 * u ** 2; h11 = u ** 3 - u ** 2
    pos = p0 * h00 + t0 * h10 + p3 * h01 + t1 * h11
    tan = nrm(p0 * (6 * u * u - 6 * u) + t0 * (3 * u * u - 4 * u + 1) + p3 * (-6 * u * u + 6 * u) + t1 * (3 * u * u - 2 * u))
    put(nm, pos, X, tan)
# neck (body_rig _head_upgrade): base neck_base up the chest, two segments of neck_seg to the skull base
n2 = W["head"][0]; n0 = p3 + Y * float(LEN["neck_base"]); seg = float(LEN["neck_seg"])
ch = n2 - n0; dl = float(np.linalg.norm(ch)); chn = ch / dl
pole = nrm(perp(-Z - Z, chn)); n1 = n0 + ch * 0.5 + pole * math.sqrt(max(0.0, seg * seg - dl * dl * 0.25))
put("neck_lower", n0, X, n1 - n0); put("neck_upper", n1, X, n2 - n1)
F["head"] = (n2, X, Y, Z)
for sd in ("l", "r"):
    F["eye_" + sd] = (G(eye_c[sd]), X, Y, Z); F["lid_" + sd] = (G(eye_c[sd]), X, Y, Z)
F["jaw"] = (n2 + Y * JAW_HINGE_Y, X, Y, Z)
for sd, sg in (("l", -1.0), ("r", 1.0)):
    # clavicle: the sternoclavicular joint (chest + up 0.035 + side 0.018) to the shoulder, z forward
    sc = p3 + Y * 0.035 + X * (sg * 0.018); sh = W["upperarm_" + sd][0]
    put("clavicle_" + sd, sc, np.cross(nrm(sh - sc), -Z), sh - sc)
    # arm: our elbow splits MPFB's shoulder -> wrist at our upper arm / forearm lengths, in the arm's own plane
    wr = W["hand_" + sd][0]; em = W["lowerarm_" + sd][0]
    a, b = float(LEN["upper_arm_len"]), float(LEN["forearm_len"]); d = float(np.linalg.norm(wr - sh)); u = (wr - sh) / d
    xa = (a * a - b * b + d * d) / (2 * d); h = math.sqrt(max(0.0, a * a - xa * xa)); side = nrm(perp(em - sh, u))
    el = sh + u * xa + side * h
    yu = nrm(el - sh); yl = nrm(wr - el); hx = nrm(np.cross(yl, yu))     # the hinge: x = y_lower x y_upper (body_rig seg_xf)
    put("upperarm_" + sd, sh, hx, yu); put("lowerarm_" + sd, el, hx, yl)
    # hand (measure_lengths / BodyLengths.hand_pt): y wrist -> middle knuckle, x across the knuckles (the thumb's side on L,
    # the little finger's on R), origin on the knuckle line's middle
    mk = W["middle_01_" + sd][0]; ay = nrm(mk - wr)
    ac = W["index_01_" + sd][0] - W["pinky_01_" + sd][0]; axk = nrm(perp(ac, ay))
    x_mid = 0.5 * (float((W["index_01_" + sd][0] - wr) @ axk) + float((W["pinky_01_" + sd][0] - wr) @ axk))
    hxv = axk if sd == "l" else -axk
    put("hand_" + sd, wr + axk * x_mid, hxv, ay)
    hz = F["hand_" + sd][3]
    tip = W["thumb_03_" + sd][1] - wr
    print("hand %s: back-of-hand z . thumb tip = %.4f (palm side < 0)" % (sd, float(tip @ hz)))
    ts = 1.0 if sd == "l" else -1.0
    hb = np.array([F["hand_" + sd][1], F["hand_" + sd][2], F["hand_" + sd][3]]).T
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        nrm_pl = -hz if f != "thumb" else hb @ nrm(np.array([-ts * 0.85, 0.1, -0.3]))    # hand_rig: the flexion axis = y x n
        for i in (1, 2, 3):
            n = "%s_0%d_%s" % (f, i, sd); o, tl = W[n]; y = nrm(tl - o)
            put(n, o, np.cross(y, nrm(perp(nrm_pl, y))), y)
    # leg: hinge +X (both legs, body_rig dump); foot (lever 3a): the rig's foot IS the mesh's foot. The origin is MPFB's
    # ankle joint; y forward along the foot and z up, levelled so that the sole's heel and its toe pads lie on one plane
    # (MPFB's rest foot points its toes 1.5 deg down); the rig's ankle height, sole plate and toe joint are read off it
    # (FOOT below -> the bind json's foot_plate, which body_rig takes under AO_GIRL_BODY=mpfb: BodyLengths.foot_plate)
    hp = W["thigh_" + sd][0]; kn = W["calf_" + sd][0]; an = W["foot_" + sd][0]; bl = W["ball_" + sd][0]
    put("thigh_" + sd, hp, X, kn - hp); put("calf_" + sd, kn, X, an - kn)
    fy0 = nrm(perp(bl - an, Y)); fx = nrm(np.cross(fy0, Y))
    gi_f = {human.vertex_groups[n].index for n in ("foot_" + sd, "ball_" + sd)}
    FV = np.array([G(v.co[:]) for v in me.vertices if sum(g.weight for g in v.groups if g.group in gi_f) > 0.3])
    L0 = np.stack([(FV - an) @ fx, (FV - an) @ fy0, (FV - an) @ Y], 1)
    hz = L0[L0[:, 1] < 0.0]; tz = L0[L0[:, 1] > 0.07]
    hl = hz[np.argmin(hz[:, 2])]; tl = tz[np.argmin(tz[:, 2])]          # the heel's and the forefoot's lowest points
    pitch = math.atan2(tl[2] - hl[2], tl[1] - hl[1])                  # < 0: toes down
    fy = nrm(fy0 * math.cos(pitch) + Y * math.sin(pitch)); fz = nrm(np.cross(fx, fy))
    LL = np.stack([(FV - an) @ fx, (FV - an) @ fy, (FV - an) @ fz], 1)
    under = float(LL[:, 2].min())                                     # the sole's underside (foot z): -ankle height
    con = LL[LL[:, 2] < under + 0.004]                                # the contact patch: the sole within 4 mm of the ground
    heel_y, toe_y = float(con[:, 1].min()), float(con[:, 1].max())
    # the plate's corners (the rig's plate is one for both feet, symmetric about the foot's y axis, while the heel sits
    # 8 mm to the outside and the toes taper): on the row, 8-30 mm in from each end, where the sole is at most CORNER_H
    # over the ground at +x and at -x (a ray map of the sole), the row that gives the widest plate
    bvh = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [pp.vertices[:] for pp in me.polygons])
    def sole_h(x_, y_):
        q = an + fx * x_ + fy * y_ + fz * (under - 0.02)
        hit = bvh.ray_cast(Vector((q[0], -q[2], q[1])), Vector((fz[0], -fz[2], fz[1])), 0.06)
        return INF if hit[0] is None else float((G(hit[0][:]) - an) @ fz - under)
    def corner(y_end, dirn):
        best = (0.0, 0.0)
        for ins in np.arange(0.008, 0.0301, 0.002):
            y_ = y_end + dirn * ins; w_ = 0.0
            for x_ in np.arange(0.004, 0.045, 0.001):
                if max(sole_h(x_, y_), sole_h(-x_, y_)) <= CORNER_H: w_ = x_     # (between the toes the ray misses: the outer toes count)
            if w_ > best[1] + 1e-9: best = (float(ins), float(w_))
        return best
    hc, toe_c = corner(heel_y, 1.0), corner(toe_y, -1.0)
    ball_l = np.array([(bl - an) @ fx, (bl - an) @ fy, (bl - an) @ fz])
    FOOT[sd] = {"ankle_h": -under, "heel_y": heel_y, "toe_y": toe_y, "heel_corner_in": hc[0], "hw_heel": hc[1],
                "toe_corner_in": toe_c[0], "hw_toe": toe_c[1], "ball_y": float(ball_l[1]), "ball_z": float(ball_l[2]),
                "heel_back": float(-LL[:, 1].min()), "toe_tip": float(LL[:, 1].max()), "half_width": float(0.5 * (LL[:, 0].max() - LL[:, 0].min())),
                "pitch_deg": math.degrees(pitch)}
    F["foot_" + sd] = (an, fx, fy, fz)
    F["ball_" + sd] = (bl, fx, fy, fz)
    print("%s: MPFB elbow %.4f off ours; foot: %s" % (sd, float(np.linalg.norm(em - el)), {k: round(v, 4) for k, v in FOOT[sd].items()}))
missing = [n for n in OUR_BONES if n not in F and "_tw" not in n]     # (the twist bones take the forearm's frame below)
assert not missing, missing

# forearm twist (no MPFB twist bones; our rig's forearm frame keeps the elbow's hinge and the hand rolls on its own, so all the
# forearm's roll showed at the wrist: a candy-wrap to a point in B91c's trailing arms). The forearm's weight is shared along
# it, from our elbow to the wrist, between lowerarm and TWIST_K twist bones that body_model.gd turns by k / TWIST_K of the
# hand's roll about the forearm: the roll spreads over the forearm as the radius carries it, in steps of a third
for sd in ("l", "r"):
    o_, x_, y_, z_ = F["lowerarm_" + sd]
    for k in range(1, TWIST_K + 1): F["lowerarm_tw%d_%s" % (k, sd)] = (o_, x_, y_, z_)
    flen = float(LEN["forearm_len"])
    g_la = human.vertex_groups["lowerarm_" + sd]
    g_tw = [g_la] + [human.vertex_groups.new(name="lowerarm_tw%d_%s" % (k, sd)) for k in range(1, TWIST_K + 1)]
    for v in me.vertices:
        w0 = next((g.weight for g in v.groups if g.group == g_la.index), 0.0)
        if w0 <= 0.0: continue
        t = min(1.0, max(0.0, float((G(v.co[:]) - o_) @ y_) / flen)) * TWIST_K
        j = min(TWIST_K - 1, int(t)); s_ = t - j
        g_la.add([v.index], 0.0, "REPLACE")
        for k, gg in enumerate(g_tw):
            ww = w0 * ((1.0 - s_) if k == j else (s_ if k == j + 1 else 0.0))
            if ww > 0.0: gg.add([v.index], ww, "REPLACE")
    for v in me.vertices:      # drop the zeroed lowerarm entries
        if any(g.group == g_la.index and g.weight == 0.0 for g in v.groups): g_la.remove([v.index])
OUR_BONES = [b.name for b in rig.data.bones]

# ------------------------------------------------------------------ 5. region masks in COLOR_0
V = np.array([G(v.co[:]) for v in me.vertices])
me.calc_loop_triangles()
NRM = np.array([G(v.normal[:]) for v in me.vertices])
gname = {g.index: g.name for g in human.vertex_groups}
Wt = [dict((gname[g.group], g.weight) for g in v.groups if g.weight > 0.0) for v in me.vertices]
def frame_inv(n, p):
    o, x, y, z = F[n]; d = p - o; return np.array([d @ x, d @ y, d @ z])
def ss(a, b, x): t = min(1.0, max(0.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
HANDS = [n for n in OUR_BONES if n.startswith(("hand_", "thumb_", "index_", "middle_", "ring_", "pinky_"))]
FEET = ["foot_l", "foot_r", "ball_l", "ball_r"]
TRIM = ["pelvis", "spine_01", "spine_02", "spine_03", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r"] + \
    ["lowerarm_tw%d_%s" % (k, sd) for k in range(1, TWIST_K + 1) for sd in ("l", "r")]
face_c = np.array([0.0, 0.075 * s - drop, 0.0])       # body_skin _style_masks: the face cone's apex, head local
# the upper lash line: the eyelid's margin, where the lid's skin lies on the eye (just outside its sphere, in front, above the
# centre; the hm08 lids fold back into a closed pocket inside the eye, so there is no boundary loop to follow)
rim = set()
for sd in ("l", "r"):
    ec = G(eye_c[sd]); r0 = eye_r[sd]
    for i in range(len(V)):
        dv = V[i] - ec; dd = float(np.linalg.norm(dv))
        if r0 * 0.98 < dd < r0 * 1.10 and -dv[2] > 0.45 * r0 and dv[1] > 0.12 * r0: rim.add(i)
print("lash line verts:", len(rim))
col = np.zeros((len(me.vertices), 4), np.float32); col[:, 3] = 1.0
for i in range(len(me.vertices)):
    w = Wt[i]; tot = sum(w.values()) or 1.0
    p = V[i]
    hl = frame_inv("head", p)
    hd = nrm(hl - face_c)
    face = ss(0.30, 0.60, -hd[2]) * (1.0 - ss(0.62, 0.82, hd[1]))
    skin = sum(w.get(k, 0.0) for k in ("head", "jaw")) / tot * face
    skin += sum(w.get(k, 0.0) for k in HANDS + FEET) / tot
    skin = min(1.0, skin)
    dom = max(w, key=w.get) if w else ""
    mark = 0.0
    if dom in TRIM:
        lp = frame_inv(dom, p); r = math.hypot(lp[0], lp[2])
        if r > 1e-4: mark = ss(0.94, 0.98, abs(lp[0]) / r)
    feat = 0.0
    if dom in FEET and NRM[i][1] < -0.6 and p[1] < 0.015: feat = 1.0          # the soles
    if i in rim: feat = 1.0                                                    # the upper lash line
    # the brows: a soft band over each eye, front of the head, a little thinner at the outer end
    for sd in ("l", "r"):
        ec = frame_inv("head", G(eye_c[sd])); dx = hl[0] - ec[0] * 1.08; sg = 1.0 if ec[0] > 0 else -1.0
        u = dx * sg / 0.019                                                    # -1 inner end .. 1 outer end
        yc = ec[1] + 0.0175 * s / 0.769 - 0.004 * u * u
        th = (0.0034 - 0.0010 * max(0.0, u)) * s / 0.769
        if abs(u) < 1.15 and hl[2] < ec[2] + 0.004:
            feat = max(feat, (1.0 - ss(0.85, 1.15, abs(u))) * (1.0 - ss(th * 0.6, th, abs(hl[1] - yc))))
    col[i] = (skin, mark * (1.0 - skin), feat, 1.0)
ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", col.ravel()); me.color_attributes.active_color = ca
me.uv_layers[0].name = "UV0"

# shape keys back on (LOD0 only)
human.shape_key_add(name="Basis", from_mix=False)
base_now = np.array([v.co[:] for v in me.vertices])
for nm, dlt in deltas.items():
    k = human.shape_key_add(name=nm, from_mix=False)
    co = base_now + dlt
    k.data.foreach_set("co", co.ravel())
    print("shape %s: max %.4f m over %d verts" % (nm, float(np.linalg.norm(dlt, axis=1).max()), int((np.linalg.norm(dlt, axis=1) > 1e-5).sum())))

# ------------------------------------------------------------------ eyes: UV spheres on the helper eyes (as the stand-in's)
SCLERA = (0.66, 0.65, 0.63); IRIS = (0.20, 0.33, 0.42); PUPIL = (0.03, 0.03, 0.04)      # body_skin.gd (linear)
RINGS = [(0.0, PUPIL), (0.17, PUPIL), (0.21, IRIS), (0.38, IRIS), (0.43, SCLERA), (0.75, SCLERA), (1.1, SCLERA), (1.6, SCLERA), (2.2, SCLERA), (math.pi, SCLERA)]
SEGS = 20
verts = []; faces = []; cols = []; grp = []
for sd in ("l", "r"):
    c = eye_c[sd]; r = eye_r[sd]; base = len(verts)
    for ph, cc in RINGS:
        for k in range(SEGS):
            th = 2 * math.pi * k / SEGS
            d = Vector((math.sin(ph) * math.cos(th), math.cos(ph), math.sin(ph) * math.sin(th)))     # pole at the front (+Y after the turn)
            verts.append(Vector(c) + d * r); cols.append(cc); grp.append("eye_" + sd)
    for i in range(len(RINGS) - 1):
        for k in range(SEGS):
            a = base + i * SEGS + k; b = base + i * SEGS + (k + 1) % SEGS
            faces.append((a, b, b + SEGS, a + SEGS))
em_ = bpy.data.meshes.new("girl_eyes"); em_.from_pydata([v[:] for v in verts], [], faces); em_.update()
for p in em_.polygons: p.use_smooth = True
ec_ = em_.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
ec_.data.foreach_set("color", np.array([list(c) + [1.0] for c in cols], np.float32).ravel()); em_.color_attributes.active_color = ec_
u0 = em_.uv_layers.new(name="UV0"); u1 = em_.uv_layers.new(name="UV1")
for l in em_.loops: u0.data[l.index].uv = (0.0, 1.0); u1.data[l.index].uv = (1.0, 1.0)     # glTF/Godot UV (0,0), UV2 (1,0): all feature
eyes = bpy.data.objects.new("girl_eyes", em_); bpy.context.scene.collection.objects.link(eyes)
for sd in ("l", "r"):
    g = eyes.vertex_groups.new(name="eye_" + sd); g.add([i for i in range(len(verts)) if grp[i] == "eye_" + sd], 1.0, "REPLACE")
eyes.parent = rig; m = eyes.modifiers.new("rig", "ARMATURE"); m.object = rig

# ------------------------------------------------------------------ (lever 3a) the face's small parts: lashes and teeth
# The lash strip is one sheet: it gets a back copy (its own vertices, reversed) so it shows from behind with back faces
# culled (the grey stand-in material); the teeth are closed shapes
fv = [Vector(p_) for p_ in face_P]; ff = [list(f_) for f_ in face_polys]; fcol = [FACE_COL[face_kind[i]] for i in face_ids]
fdl = {k: list(face_D[k]) for k in face_D}
nf0 = len(fv)
lash_v = sorted({v for f_ in face_polys for v in f_ if face_kind[face_ids[v]] == "lash"})
back = {}
for v in lash_v:
    back[v] = len(fv); fv.append(fv[v].copy()); fcol.append(fcol[v])
    for k in fdl: fdl[k].append(fdl[k][v])
for f_ in face_polys:
    if face_kind[face_ids[f_[0]]] == "lash": ff.append([back[v] for v in reversed(f_)])
# the mouth's inside: the hm08 mouth is a shallow pocket open into the head, so an open mouth (the rig opens the jaw when
# she breathes hard on land, mouth_open up to 0.35) showed the inside of the skull. A simple bag closes it: the back part of
# an ellipsoid round the teeth (open toward the lips, faces turned inward), dark; its lower half drops with the lower teeth
tv = np.array([fv[n_][:] for n_, i in enumerate(face_ids) if face_kind[i] == "teeth"])
lo_t = [n_ for n_, i in enumerate(face_ids) if i in lower_teeth]
d_lo = np.mean([fdl["mouth_open"][n_] for n_ in lo_t], axis=0)
bc = np.array([0.0, float(tv[:, 1].max()) - 0.028, float(tv[:, 2].mean())]); ba = np.array([0.025, 0.032, 0.019])
y_cut = float(tv[:, 1].max()) - 0.004                                   # the rim: just behind the front teeth
BAG = (0.10, 0.03, 0.03)
nb0 = len(fv); NU, NV_ = 16, 10
rings = []
for a_ in range(NV_ + 1):
    ph = math.pi * a_ / NV_                                             # from the back pole (-Y) to the front (+Y)
    ring = []
    for b_ in range(NU):
        th = 2 * math.pi * b_ / NU
        d = np.array([math.sin(ph) * math.cos(th), -math.cos(ph), math.sin(ph) * math.sin(th)])
        q = bc + d * ba
        if q[1] > y_cut: break
        ring.append(len(fv)); fv.append(Vector(q)); fcol.append(BAG)
        sh = min(1.0, max(0.0, (bc[2] - q[2]) / ba[2]))
        for k in fdl: fdl[k].append(d_lo * sh if k == "mouth_open" else np.zeros(3))
    if len(ring) < NU: break
    rings.append(ring)
for r0, r1 in zip(rings[:-1], rings[1:]):
    for b_ in range(NU):
        ff.append([r0[b_], r1[b_], r1[(b_ + 1) % NU], r0[(b_ + 1) % NU]][::-1])     # inward
print("mouth bag: %d verts, rim at y %.4f (front teeth %.4f)" % (len(fv) - nb0, y_cut, float(tv[:, 1].max())))
fm_ = bpy.data.meshes.new("girl_face"); fm_.from_pydata([v[:] for v in fv], [], ff); fm_.update()
for p_ in fm_.polygons: p_.use_smooth = True
fca = fm_.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
fca.data.foreach_set("color", np.array([list(c_) + [1.0] for c_ in fcol], np.float32).ravel()); fm_.color_attributes.active_color = fca
fu0 = fm_.uv_layers.new(name="UV0"); fu1 = fm_.uv_layers.new(name="UV1")
for l in fm_.loops: fu0.data[l.index].uv = (0.0, 1.0); fu1.data[l.index].uv = (1.0, 1.0)      # as the eyes: all feature, own colour
face = bpy.data.objects.new("girl_face", fm_); bpy.context.scene.collection.objects.link(face)
fg = face.vertex_groups.new(name="head"); fg.add(list(range(len(fv))), 1.0, "REPLACE")
face.parent = rig; m = face.modifiers.new("rig", "ARMATURE"); m.object = rig
face.shape_key_add(name="Basis", from_mix=False)
fb0 = np.array([v[:] for v in fv])
for nm in deltas:
    k = face.shape_key_add(name=nm, from_mix=False); k.data.foreach_set("co", (fb0 + np.array(fdl[nm])).ravel())

# ------------------------------------------------------------------ 6. LODs
human.name = "girl_body_LOD0"; me.name = "girl_body_LOD0"
for p in me.polygons: p.use_smooth = True
def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
T0 = tris(human)
lods = []
for tgt, nm in ((args.lod1, "girl_body_LOD1"), (args.lod2, "girl_body_LOD2")):
    tmp_keys = human.data.shape_keys
    lo, nt = LODS.simplify(human, tgt / T0, nm, error=0.05)
    lo.parent = rig
    for pp in lo.data.polygons: pp.use_smooth = True
    lods.append((lo, nt)); print(nm, nt, "tris (asked %d)" % tgt)
TE = tris(eyes); TF = tris(face)
print("LOD0 body %d tris, eyes %d" % (T0, TE))

# ------------------------------------------------------------------ export
os.makedirs(args.out, exist_ok=True)
for o in bpy.data.objects: o.select_set(False)
for o in [rig, human, eyes, face] + [l for l, _ in lods]: o.select_set(True)
bpy.context.view_layer.objects.active = rig
glb = os.path.join(args.out, "girl_body.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                          export_skins=True, export_def_bones=False, export_leaf_bone=False, export_morph=True, export_morph_normal=True,
                          export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                          export_active_vertex_color_when_no_material=True, export_tangents=False, export_rest_position_armature=True)
bind = {"about": "Route A lever 2 (tools/girl_route_a/export_body.py): rest frames of OUR rig's bones on the MPFB girl mesh in "
                 "girl_body.glb, Godot axes (front -Z, her left -X, up +Y, soles at y 0). Each frame is what body_rig.gd "
                 "would draw if she stood in the mesh's rest pose: origin, then the basis columns x, y, z. adapters/godot/body_model.gd "
                 "binds the mesh with their inverses; the eye, lid and jaw bones keep the mesh's own place on the head "
                 "(their offset from the head frame) and take only the rig's rotation.",
        "source": "MPFB 2.0.18 GameEngine rig on girl_route_a.blend (lever 1); assets and output CC0",
        "bones": {n: {"o": [round(float(c), 6) for c in F[n][0]], "x": [round(float(c), 6) for c in F[n][1]],
                      "y": [round(float(c), 6) for c in F[n][2]], "z": [round(float(c), 6) for c in F[n][3]]} for n in OUR_BONES},
        "twist": {"bones": ["lowerarm_tw%d_%s" % (k, sd) for sd in ("l", "r") for k in range(1, TWIST_K + 1)], "k": TWIST_K,
                  "how": "lowerarm_twK_S: the lowerarm's frame turned about its y by K / k of the hand's roll about the forearm (body_model.gd)"},
        "foot_plate": dict({k: round(float(0.5 * (FOOT["l"][k] + FOOT["r"][k])), 5) for k in FOOT["l"]}, how=
            "(lever 3a) the mesh's foot in the rig's foot frame (origin the ankle joint, y forward, z up, levelled heel to toe "
            "pads): ankle_h the ankle over the sole's underside; heel_y / toe_y the ends of the contact patch (the sole within "
            "4 mm of the ground); the plate's corners heel_corner_in / toe_corner_in in from those ends, hw_heel / hw_toe off the axis; ball_y / ball_z the toe joint (MPFB ball); heel_back / "
            "toe_tip / half_width the whole foot. body_rig's foot plate under AO_GIRL_BODY=mpfb (BodyLengths.foot_plate)"),
        "eye_radius": round(float(np.mean(list(eye_r.values()))), 5),
        "shape_keys": {k: " + ".join("%s x %.2f" % u for u in UNITS[k]) for k in UNITS if k != "lips_close"},
        "lips_closed": "mouth-compression x %.2f baked into the rest mesh" % LIPS_CLOSED,
        "lods": {"LOD0": T0, "LOD1": lods[0][1], "LOD2": lods[1][1], "eyes": TE, "face": TF},
        "lod_from_m": {"LOD0": 0.0, "LOD1": 4.0, "LOD2": 12.0},
        "stature_m": round(float(V[:, 1].max()), 4)}
json.dump(bind, open(os.path.join(args.out, "girl_body_bind.json"), "w"), indent=1)
print("stature", bind["stature_m"], "glb", os.path.getsize(glb), "bytes")
if args.blend:
    bpy.ops.wm.save_as_mainfile(filepath=args.blend)
print("wrote", args.out)

## M04 Body, Godot adapter (Route A lever 2, plans/girl_body/BODY_ROUTE.md s4 step 6, s10): the girl's REAL body, the
## MPFB 2 mesh of an 11-year-old girl (CC0; tools/girl_route_a/export_body.py -> assets/girl/route_a/girl_body.glb, listed
## in assets.lock.json, and girl_body_bind.json), skinned by bone name to the same procedural skeleton the stand-in uses
## (core/m04_body/body_rig.gd _skeleton + hand_rig.gd: 28 bones and the 30 finger bones). Switch: AO_GIRL_BODY=mpfb
## (mannequin.gd); unset = the stand-in (adapters/godot/body_skin.gd) exactly as before. Same interface as body_skin.gd
## (apply(bones), bound), so the rig and the motion are untouched: nothing is retargeted at runtime.
##
## The bind: girl_body_bind.json holds, for each of our bones, the frame body_rig.gd would draw if she stood in the mesh's rest
## pose (its conventions: limbs y along the bone and x the hinge; hand y to the middle knuckle, x across the knuckles; fingers
## x the flexion axis; foot y forward, z up, the sole on the rig's plate plane), built by the export from the MPFB joints and
## our measured lengths (lever 1). The Skin binds each mesh joint with that frame's inverse, so a vertex follows its bones as
## the rig moves them. The eye, lid and jaw bones keep the mesh's own place on the head and take only the rig's rotation (the
## rig's eye points are the stand-in head's, scaled). Blink and mouth are MakeHuman's expression units (shape keys on LOD0)
## driven by the rig's lid and jaw angles; (lever 3a) brow_raise, brow_knit, smile and squint by the rig's face channels
## (body_rig _head_upgrade, bones["face"]), on LOD0 and the small "face" mesh (lashes, teeth, mouth bag). Forearm twist: the rig's forearm frame keeps the elbow's hinge and the hand rolls on
## its own, so three twist bones on the forearm (export: its weight shared along it) turn by 1/3, 2/3 and all of the hand's
## roll about the forearm, as the radius carries it (without them the wrist wrung to a point in B91c's trailing arms).
## Collision is unchanged: the motor's capsule and the rig's contact points (SOLE_PTS, finger pads, hand and knee points),
## none from this mesh. LODs: LOD0 (26,756 tris + eyes 720) to 4 m, LOD1 (~12k + eyes) to 12 m, LOD2 (~4k, no eyes) beyond
## (visibility ranges; the counts are in the bind json). Godot may also thin each LOD on import (its own mesh LOD).
extends Node3D

const BodySkin := preload("res://adapters/godot/body_skin.gd")
const RIG := preload("res://core/m04_body/body_rig.gd")
const GLB := "res://assets/girl/route_a/girl_body.glb"
const BIND := "res://assets/girl/route_a/girl_body_bind.json"
const BONES: Array = BodySkin.BONES
## bones placed on the head by the mesh: the rig's rotation, the mesh's offset from the head frame
const ON_HEAD := ["eye_l", "eye_r", "lid_l", "lid_r", "jaw"]
## mouth_open is MakeHuman's full gape (about 4 cm at the chin on this head): the rig's JAW_MAX breath opening is a small share
const MOUTH_AT_JAW_MAX := 0.35

var skel := Skeleton3D.new()
var idx := {}
var rest := {}          # bone -> rest frame (skeleton space), our conventions
var head_off := {}      # ON_HEAD bone -> its rest frame in the head's rest frame
var lods: Array[MeshInstance3D] = []
var eyes: MeshInstance3D = null
var face: MeshInstance3D = null      # (lever 3a) the lashes, the teeth and the mouth's inside (vertex colour, like the eyes)
var strain_share := 1.0              # share of the rig's knitted brow and squint that shows (girl_model.gd: a child who swims hard doesn't look cross)
var face_now := {}                  # the shapes as last set
var brow_rest := 0.0                 # share of brow_knit at rest; below 0 = the inner ends of her brows up, open and gentle
var smile_rest := 0.0                # share of the smile on her face at rest (girl_model.gd: her sculpted face is quite still)
var face_shape := {}                 # shape key name -> blend shape index on the face mesh
var mat_body := ShaderMaterial.new()     # look/standin_lit.gdshader reading the masks (masks_in_color): ceramic grey and dark features
var mat_eyes := ShaderMaterial.new()     # the same shader, the eyes' own vertex colour
var bound := false
var loaded := false
var shape := {}         # shape key name -> blend shape index on LOD0
var twist := []         # [bone, side, share] for the forearm twist bones

static func available() -> bool:
	return ResourceLoader.exists(GLB) and FileAccess.file_exists(BIND)

func _ready() -> void:
	SeaFloorMap.mark_mover(self)   # moves: never frozen into the sea floor map
	add_child(skel)
	for b in BONES:
		idx[b] = skel.add_bone(b)
	mat_body.shader = load("res://look/standin_lit.gdshader"); mat_body.set_shader_parameter("roughness_v", BodySkin.STANDIN_ROUGHNESS)
	mat_body.set_shader_parameter("masks_in_color", true)
	mat_eyes.shader = mat_body.shader; mat_eyes.set_shader_parameter("roughness_v", 0.3)
	loaded = _load()

static func _v3(a: Array) -> Vector3: return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _load() -> bool:
	if not available():
		push_error("body_model: %s or %s missing (python3 tools/fetch_assets.py)" % [GLB, BIND])
		return false
	var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIND))
	for n in bind.bones:
		var f: Dictionary = bind.bones[n]
		rest[n] = Transform3D(Basis(_v3(f.x), _v3(f.y), _v3(f.z)), _v3(f.o))
	for b in BONES:
		if not rest.has(b):
			push_error("body_model: no rest frame for %s" % b)
			return false
	var tw: Dictionary = bind.get("twist", {})
	for b in tw.get("bones", []):
		idx[b] = skel.add_bone(b)
		var k := int(String(b).get_slice("_", 1).trim_prefix("tw"))     # lowerarm_tw2_l -> 2
		twist.append([b, String(b).right(1), float(k) / float(tw.get("k", 3))])
	for b in ON_HEAD: head_off[b] = (rest["head"] as Transform3D).affine_inverse() * rest[b]
	var inst: Node = (load(GLB) as PackedScene).instantiate()
	var src_skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var ranges: Dictionary = bind.get("lod_from_m", {"LOD0": 0.0, "LOD1": 4.0, "LOD2": 12.0})
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var src: Skin = mi.skin
		var sk := Skin.new()
		for i in src.get_bind_count():
			var nm := String(src.get_bind_name(i))
			if nm == "" or not idx.has(nm): nm = src_skel.get_bone_name(src.get_bind_bone(i))
			if not idx.has(nm):
				push_error("body_model: mesh joint %s is not one of our bones" % nm)
				inst.free()
				return false
			sk.add_bind(idx[nm], (rest[nm] as Transform3D).affine_inverse())
		var m := MeshInstance3D.new()
		m.name = mi.name
		m.mesh = mi.mesh
		m.skin = sk
		skel.add_child(m)
		m.skeleton = m.get_path_to(skel)
		if String(mi.name).contains("face"):
			face = m
			m.material_override = mat_eyes
			m.visibility_range_end = float(ranges.get("LOD1", 4.0))     # (small parts: drawn where LOD0 is)
			for k in (m.mesh as ArrayMesh).get_blend_shape_count():
				face_shape[String((m.mesh as ArrayMesh).get_blend_shape_name(k))] = k
		elif String(mi.name).contains("eyes"):
			eyes = m
			m.material_override = mat_eyes
			m.visibility_range_end = float(ranges.get("LOD2", 12.0))     # (720 tris: not drawn where LOD2 is)
		else:
			m.material_override = mat_body
			var lod := String(mi.name).get_slice("_", 2)     # girl_body_LOD1 -> LOD1
			var lo: float = float(ranges.get(lod, 0.0))
			var nxt := {"LOD0": "LOD1", "LOD1": "LOD2"}
			m.visibility_range_begin = lo
			m.visibility_range_end = float(ranges[nxt[lod]]) if nxt.has(lod) else 0.0
			lods.append(m)
			if lod == "LOD0":
				for k in (m.mesh as ArrayMesh).get_blend_shape_count():
					shape[String((m.mesh as ArrayMesh).get_blend_shape_name(k))] = k
	inst.free()
	return not lods.is_empty()

## mannequin.gd _water_material: the scene's body material (look/body_style_nemo.gdshader under AO_STYLE=nemo, else
## look/body_surface.gdshader); the body reads its region masks from vertex colour, the eyes keep theirs
func take_water_material(sm: ShaderMaterial) -> void:
	var bm := sm.duplicate() as ShaderMaterial
	bm.set_shader_parameter("masks_in_color", true)
	for m in lods: m.material_override = bm
	if eyes != null: eyes.material_override = sm
	if face != null: face.material_override = sm

func apply(bones: Dictionary) -> void:
	if not loaded: return
	bound = true
	var inv := skel.global_transform.affine_inverse()
	var hd: Transform3D = inv * (bones["head"] as Transform3D) if bones.has("head") else Transform3D()
	hd = Transform3D(hd.basis.orthonormalized(), hd.origin)
	for b in BONES:
		if not bones.has(b): continue
		var x: Transform3D = inv * bones[b]
		var q := x.basis.orthonormalized().get_rotation_quaternion()
		var o := x.origin
		if b in ON_HEAD: o = hd * (head_off[b] as Transform3D).origin
		skel.set_bone_pose_position(idx[b], o)
		skel.set_bone_pose_rotation(idx[b], q)
	# forearm twist: the hand's roll about the forearm since the rest pose (swing-twist about the forearm's own y)
	var roll := {}
	for sd in ["l", "r"]:
		if not (bones.has("lowerarm_" + sd) and bones.has("hand_" + sd)): continue
		var lo: Basis = (inv * (bones["lowerarm_" + sd] as Transform3D)).basis.orthonormalized()
		var hn: Basis = (inv * (bones["hand_" + sd] as Transform3D)).basis.orthonormalized()
		var a0: Basis = (rest["lowerarm_" + sd] as Transform3D).basis.inverse() * (rest["hand_" + sd] as Transform3D).basis
		var q := ((lo.inverse() * hn) * a0.inverse()).get_rotation_quaternion()
		roll[sd] = [lo, wrapf(2.0 * atan2(q.y, q.w), -PI, PI)]
	for t in twist:
		if not roll.has(t[1]): continue
		var lo2: Basis = roll[t[1]][0]
		skel.set_bone_pose_position(idx[t[0]], skel.get_bone_pose_position(idx["lowerarm_" + t[1]]))
		skel.set_bone_pose_rotation(idx[t[0]], (lo2 * Basis(Vector3.UP, float(roll[t[1]][1]) * float(t[2]))).get_rotation_quaternion())
	var bsc: Dictionary = bones.get("breath_scale", {})
	for b in ["spine_01", "spine_02", "spine_03"]:
		skel.set_bone_pose_scale(idx[b], bsc.get(b, Vector3.ONE))
	# the face's shapes (on LOD0 and the face mesh: the lashes ride the lids, the lower teeth the mouth)
	if lods.is_empty(): return
	var w := {}
	var hb := hd.basis
	# blink: the rig's upper lid angle (body_rig: lid = Basis(head x, angle) * head) -> MakeHuman's eye closure
	for sd in ["l", "r"]:
		if not bones.has("lid_" + sd): continue
		var rel := hb.inverse() * (inv * (bones["lid_" + sd] as Transform3D)).basis.orthonormalized()
		var la := atan2(rel.y.z, rel.y.y)
		w["eye_close_" + sd] = clampf((RIG.LID_OPEN - la) / (RIG.LID_OPEN - RIG.LID_CLOSED), 0.0, 1.0)
		w["eye_half_" + sd] = 4.0 * float(w["eye_close_" + sd]) * (1.0 - float(w["eye_close_" + sd]))      # half way down a straight line runs through the eyeball: this shape keeps the lid on it (the girl has it)
		w["eye_up_" + sd] = clampf((la - RIG.LID_OPEN) / (RIG.LID_UP_MAX - RIG.LID_OPEN), 0.0, 1.0)      # and up with her eyes: a lid that stayed low as she looked up from a swim made her sulk
	if bones.has("jaw"):
		var rj := hb.inverse() * (inv * (bones["jaw"] as Transform3D)).basis.orthonormalized()
		var jaw := -atan2(rj.y.z, rj.y.y)
		w["mouth_open"] = clampf(jaw / RIG.JAW_MAX, 0.0, 1.0) * MOUTH_AT_JAW_MAX
	# (lever 3a) the expression channels the rig's head works out from the brain (body_rig FACE_MOOD): brows, smile, squint.
	# The squint narrows the open eye, so a blink takes it over (the two units both move the lids: summed they overshoot)
	var fc: Dictionary = bones.get("face", {})
	var shut := maxf(float(w.get("eye_close_l", 0.0)), float(w.get("eye_close_r", 0.0)))
	for k in ["brow_raise", "brow_knit", "smile", "squint"]:
		w[k] = float(fc.get(k, 0.0)) * ((1.0 - shut) if k == "squint" else 1.0) * (strain_share if k in ["brow_knit", "squint"] else 1.0)
	for k in ["brow_l", "brow_r", "brow_aside"]: w[k] = float(fc.get(k, 0.0))      # her brows follow her eyes (core/m04_body/brow_trail.gd); a body without these shapes keeps still
	w["smile"] = lerpf(smile_rest * (1.0 - clampf(float(w["brow_knit"]) * 3.0, 0.0, 1.0)), maxf(1.0, smile_rest), float(w["smile"]))      # her mouth at rest; strain and worry take it away
	w["brow_knit"] = lerpf(brow_rest, 1.0, float(w["brow_knit"]))
	face_now = w
	var m0: MeshInstance3D = lods[0]
	for k in w:
		if shape.has(k): m0.set_blend_shape_value(shape[k], w[k])
		if face != null and face_shape.has(k): face.set_blend_shape_value(face_shape[k], w[k])

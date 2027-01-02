## M04 Body, Godot adapter: the finished girl made light for the game (25 Dec 2026). The same skeleton, bind and face shapes as
## body_model.gd, with her own suit, skin, hair, eyes and glass (assets/girl/light, built by game/low.py, bake.py, rig.py of the girl's
## builder; her hair by locks.py). Switch: AO_GIRL_BODY=girl (mannequin.gd). On top of the rig's bones this file moves what hangs on her:
##  - her hair: some sixty real locks that move in the water, a rig of their own on the head bone (girl_hair.gd)
##  - the eyes: the ball stays in the head, its iris is turned by the shader (look/girl_light_eye.gdshader)
extends "res://adapters/godot/body_model.gd"

const DIR := "res://assets/girl/light/"
const SMILE_REST := 1.35      # the sculpted face is still and reads stern from afar: a closed smile a third over the shape's own full one is what reads as friendly from 3 m ...
const BROW_REST := -0.55      # ... with the inner ends of her brows a little up (26 Dec 2026: flat brows and 0.45 of the smile took her charm away; brow_raise lifts the outer ends and made her look cross)
const STRAIN_SHARE := 0.35    # and a swim doesn't make her frown
const EYE_UP_SHARE := 0.4     # of the rig's gaze upwards: her iris is wide (36 deg of the ball, a real one 29), at a real eye's 25 deg up it went under the lid and she looked bored
const EYE_END := 0.235      # rad: here her pupil still stands whole beside the corner of her eye; the last 2 deg before it are for her eyes' small hops
const EYE_SIDE := Vector2(0.11, 0.205)      # rad: sideways her iris follows the rig's gaze as it is up to the first and nears the second, never past it: for the same wide iris the rig's 35 deg (a person's) put half her pupil behind the corner of the eye, a sly look (29 Dec 2026, seen when her eyes got real things to look at); her head goes the rest
const LID_DOWN := 0.5         # of her eyes' way down her lids follow (a person's 0.85): over her wide iris they stood on half the pupil as she looked at her hand, a sly look again (29 Dec 2026)
const LID_UP_UV := 0.22       # how far the upper lid's edge goes up with eye_up at full, in the eye's own measure (1 = 30 mm): the lid's shade on the eye goes with it
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")
## metres from which the next, lighter version is drawn
const FAR := {"LOD0": 0.0, "LOD1": 4.5, "LOD2": 13.0}
## Her suit has coarser copies of its own (FAR). Godot makes more by itself on import, in the made pose, where the sleeves lie crumpled in the armpits: the first of them already loses a third of the cloth of each upper arm, and drawn small
## (from 3 m on, 540 lines high) she swam with a hole for an arm (found by the plankton thread, 29 Dec 2026). So those are never drawn. Test: test_girl_arms.gd A3
const OWN_STEPS := 128.0

var mats := {}              # name -> ShaderMaterial
var eye_mi := {}            # side -> MeshInstance3D (hung on the head)
var eye_rest := {}          # side -> [centre, basis] in the mesh's own (rest) space
var _t_last := -1.0
var _chest := Vector3.INF
var gear := {}
## her hair: real locks that move in the water (adapters/godot/girl_hair.gd, 25 Dec 2026).
const Hair := preload("res://adapters/godot/girl_hair.gd")
var hair: Node3D = null
## the thick suit's say in her pose: arms, hands and swimming legs keep out of jacket, pack, head and each other (core/m04_body/suit_room.gd, 25 Dec 2026)
const SuitRoom := preload("res://core/m04_body/suit_room.gd")
var room: RefCounted = null
var calm: RefCounted = null      # core/m04_body/calm_limbs.gd (AO_CALM_LIMBS=0: without)
## her hands on things: hold("L", record, part), let_go("L") (core/m04_body/arm_hold.gd, 26 Dec 2026)
const ArmHold := preload("res://core/m04_body/arm_hold.gd")
var hands: RefCounted = null
## how softly light goes round her skin, face and hands alike (0 = the film model's law; Gary, 26 Dec 2026: "shading seems to hard")
const SKIN_SOFT := 0.6
## her baggy suit moves by itself (core/m04_body/suit_cloth.gd, 26 Dec 2026; AO_SUIT_CLOTH=0: stiff)
const SuitCloth := preload("res://core/m04_body/suit_cloth.gd")
var cloth: RefCounted = null
## her backpack, a thing of its own on her back (adapters/godot/girl_pack.gd, 27 Dec 2026; AO_GIRL_PACK=0: without)
const Pack := preload("res://adapters/godot/girl_pack.gd")
var pack: Node3D = null
var in_air := 0.0       # 1 = her head is out of the water: the hair falls and swings as in air (actor_rig.gd)
var rides = null        # the moving room her head is in (Transform3D), or null (actor_rig.gd)
var on_land := 0.0      # 0 swimming, 1 standing or walking (actor_rig.gd)
var _clock := 0.0
var by_picture := false      # (tests: as before 28 Dec 2026)

static func girl_available() -> bool:
	return ResourceLoader.exists(DIR + "girl.glb") and FileAccess.file_exists(DIR + "girl_bind.json")

## One of her sheets with its smaller copies: Godot reads a picture without them, and a stitch or fold finer than a dot of the screen then glitters instead of melting away (28 Dec 2026; AO_GIRL_MIPS=0 = without)
func _tex(n: String) -> Texture2D:
	var at := DIR + n + ".png"; var slopes := n.ends_with("_relief"); if OS.get_environment("AO_GIRL_MIPS") == "0": return load(at)
	var img := Kept.map(at, slopes, true, slopes or n.begins_with("girl_suit")) if FileAccess.file_exists(at) else (load(at) as Texture2D).get_image()      # slopes and the suit's big sheet packed for the card; her skin's soft colours whole
	if not img.has_mipmaps(): img.generate_mipmaps(slopes)
	return Kept.packed(ImageTexture.create_from_image(img), at)

func _load() -> bool:
	var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "girl_bind.json"))
	for n in bind.bones:
		var f: Dictionary = bind.bones[n]
		rest[n] = Transform3D(Basis(_v3(f.x), _v3(f.y), _v3(f.z)), _v3(f.o))
	for n in bind.twist.bones: idx[n] = skel.add_bone(n)
	for n in bind.get("hips_front", []): idx[n] = skel.add_bone(n); hips_front.append(String(n))
	for n in (bind.get("arm_share", {}) as Dictionary).get("bones", []): idx[n] = skel.add_bone(n); arm_share = bind.arm_share.turn
	for n in (bind.get("palm", {}) as Dictionary).get("bones", []): idx[n] = skel.add_bone(n); palms.append(String(n))
	if OS.get_environment("AO_CALM_LIMBS") != "0": calm = preload("res://core/m04_body/calm_limbs.gd").new()
	if OS.get_environment("AO_SUIT_ROOM") != "0": room = SuitRoom.new(bind, DIR + "girl_room.bin")
	if OS.get_environment("AO_SUIT_CLOTH") != "0": cloth = SuitCloth.new(bind, rest)
	for e in bind.get("belt_ends", []): for q in e: _belt.append([Vector3(q.p[0], q.p[1], q.p[2]), q.b, q.w, q.k, q.kw])
	for b in bind.twist.bones: twist.append([b, String(b).right(1), float(int(String(b).get_slice("_", 1).trim_prefix("tw"))) / float(bind.twist.k)])
	smile_rest = SMILE_REST; brow_rest = BROW_REST; strain_share = STRAIN_SHARE
	var hinv: Transform3D = (rest["head"] as Transform3D).affine_inverse()
	for b in ON_HEAD: head_off[b] = hinv * (rest[b] as Transform3D)
	for k in ["suit", "skin"]:
		var sheet: String = "suit_fine" if k == "suit" else k      # tools/girl_light/suit_fine
		mats[k] = _mat("girl_light", {"tex_color": _tex("girl_%s_color" % sheet), "tex_relief": _tex("girl_%s_relief" % sheet), "skin_v": 1.0 if k == "skin" else 0.0, "skin_soft": SKIN_SOFT if k == "skin" else 0.0})
		mats[k + "_far"] = _mat("girl_light", {"far": 1.0, "skin_v": 1.0 if k == "skin" else 0.0, "skin_soft": SKIN_SOFT if k == "skin" else 0.0})
	if bind.has("hand"):      # her hands have a sheet of their own (tools/girl_light/hands.py)
		mats["hands"] = _mat("girl_light", {"tex_color": _tex("girl_hands_color"), "tex_relief": _tex("girl_hands_relief"), "skin_v": 1.0, "skin_soft": SKIN_SOFT, "fold_soft": 0.72}); mats["hands_far"] = _mat("girl_light", {"far": 1.0, "skin_v": 1.0, "skin_soft": SKIN_SOFT})
		hands = ArmHold.new(bind)
	if bind.has("hand_ball"): ball = [_v3(bind.hand_ball[0]), _v3(bind.hand_ball[1])]
	mats["film"] = _mat("girl_light_glass", {"only_under": 1.0}); mats["film"].render_priority = 2      # after the underwater view (0) and the marine snow (1)
	var inst: Node = (load(DIR + "girl.glb") as PackedScene).instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		var m := MeshInstance3D.new()
		m.name = nm; m.mesh = mi.mesh
		if nm.begins_with("girl_eye_"):
			var sd := nm.right(1); var fr: Array = bind.eyes[sd]
			var o := _v3(fr[0])
			var bs := Basis(_v3(fr[1]) - o, _v3(fr[2]) - o, _v3(fr[3]) - o)
			eye_rest[sd] = [o, bs, (_v3(fr[4]) - o).length() / bs.x.length()]
			var em := _mat("girl_light_eye", {"eye_o": o, "eye_b": bs, "pupil_r": (_v3(fr[4]) - o).length() / bs.x.length(), "iris_r": (_v3(fr[5]) - o).length() / bs.x.length()})
			mats["eye_" + sd] = em; m.material_override = em; m.visibility_range_end = FAR.LOD2
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			skel.add_child(m); eye_mi[sd] = m
			continue
		var sk := Skin.new(); var src: Skin = mi.skin; var ss: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
		for i in src.get_bind_count():
			var bn := String(src.get_bind_name(i))
			if bn == "" or not idx.has(bn): bn = ss.get_bone_name(src.get_bind_bone(i))
			sk.add_bind(idx[bn], (rest[bn] as Transform3D).affine_inverse())
		m.skin = sk
		skel.add_child(m); m.skeleton = m.get_path_to(skel)
		m.extra_cull_margin = 0.8      # lying flat she reaches out of the standing box
		var part := nm.get_slice("_", 1)      # suit, skin, hands, film
		m.material_override = mats[part]
		var lod := nm.get_slice("_", 2) if nm.contains("LOD") else ""
		if part in ["suit", "skin", "hands"]:
			m.visibility_range_begin = FAR[lod]
			m.visibility_range_end = {"LOD0": FAR.LOD1, "LOD1": FAR.LOD2, "LOD2": 0.0}[lod]
			if lod == "LOD2": m.material_override = mats[part + "_far"]
			if part == "suit": m.lod_bias = OWN_STEPS      # 1 Jan 2027: see there
			if part == "skin" and lod == "LOD0":
				lods.push_front(m)
				for k in (m.mesh as ArrayMesh).get_blend_shape_count(): shape[String((m.mesh as ArrayMesh).get_blend_shape_name(k))] = k
			else: lods.append(m)
			if m.find_blend_shape_by_name(&"ball_l") >= 0: swell.append(m)
		elif part == "film":
			m.visibility_range_end = FAR.LOD2; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gear[nm] = m
	_one_box(gear)
	inst.free()
	if Hair.available(): hair = Hair.new(); skel.add_child(hair); hair.load_from(rest["head"]); mats["hair"] = hair.mat
	if Pack.available():
		pack = Pack.new(); add_child(pack)
		for i in pack.mats.size(): mats["pack%d" % i] = pack.mats[i]
	if OS.get_environment("AO_GIRL_FINISH") != "0": put_finish(FINISH)      # Gary, 28 Dec 2026: "2: Softly painted", "Hazel green"
	for k in ["suit", "skin", "hands"]: if mats.has(k) and gear.has("girl_%s_LOD0" % k): mats[k].set_shader_parameter("wet_sheet", WetBody.sheet_m(gear["girl_%s_LOD0" % k].mesh))
	WetBody.soft(skel, ["suit", "skin", "hands", "suit_far", "skin_far", "hands_far", "hair"].filter(func(k: String) -> bool: return mats.has(k)).map(func(k: String) -> ShaderMaterial: return mats[k]) + (pack.mats if pack != null else []), 0.9, Vector3(0, 0.95, 0))      # out of the sea she is wet, and dries
	return not lods.is_empty() and eye_mi.size() == 2

## HER FINISH (28 Dec 2026, Gary: "Girl lighting still looks flat", "Basically like a fish coat layer that address the plastic look"): a coat grown in thin layers on face and hands (blood near the skin in
## cheeks, nose and joints, cool temples, uneven moist, light through ears), the water's light from a side, folds of cloth and hair deeper in their own colour, a grown iris. How the sheets are made:
## tools/girl_light/README.md "Her finish". AO_GIRL_FINISH=0: the girl before it.
const FINISH := {
	"skin": {"tex_color": "girl_skin_coat_color", "tex_coat": "girl_skin_coat", "coat_k": 1.0, "turn_k": 0.35, "form_k": 1.0, "form_shade": Vector3(1.35, 1.12, 1.03), "edge_k": 1.0, "plane_k": 0.2, "level_k": 1.0, "bounce_k": 0.8, "sun_pow": 1.4, "form_lit": Vector3(1.42, 1.38, 1.28), "film_k": 2.2, "plane_n": 4.0, "brush_w": 0.38, "plane_e": 0.36},
	"hands": {"tex_color": "girl_hands_coat_color", "tex_coat": "girl_hands_coat", "coat_k": 1.0, "turn_k": 0.4, "form_k": 1.0, "edge_k": 1.0, "plane_k": 0.15, "level_k": 0.88, "bounce_k": 0.5, "sun_pow": 1.4, "form_lit": Vector3(1.42, 1.38, 1.28), "form_shade": Vector3(1.25, 1.02, 0.98), "thin_k": 0.9, "thin_tone": Vector3(1.0, 0.46, 0.30), "thin_lo": 0.22, "film_k": 2.2, "plane_n": 4.0, "brush_w": 0.38, "plane_e": 0.36},
	"suit": {"form_k": 1.15, "dye_k": 0.45, "edge_k": 0.8, "plane_k": 0.4, "cloth_dark": 0.36, "cloth_glow": 0.35, "level_k": 0.60, "bounce_k": 0.3, "sun_pow": 1.8, "net_gain": 2.0, "form_lit": Vector3(1.12, 1.06, 0.94), "form_shade": Vector3(0.95, 0.95, 1.06), "plane_n": 3.0, "big_n": 0.25},
	"hair": {"soft_k": 1.0, "shut_k": 0.9, "loose": 0.4, "form_k": 1.15, "dye_k": 0.45, "edge_k": 0.8, "plane_k": 0.4, "plane_n": 3.0},
	"eye_l": {"iris_tex": "girl_iris", "iris_k": 1.0, "white_k": 0.6, "iris_out": Vector3(0.080, 0.092, 0.030), "iris_in": Vector3(0.36, 0.18, 0.042), "iris_lit": Vector3(0.24, 0.255, 0.095), "iris_rim": Vector3(0.016, 0.017, 0.008)},
	"eye_r": {"iris_turn": 0.37, "iris_tex": "girl_iris", "iris_k": 1.0, "white_k": 0.6, "iris_out": Vector3(0.080, 0.092, 0.030), "iris_in": Vector3(0.36, 0.18, 0.042), "iris_lit": Vector3(0.24, 0.255, 0.095), "iris_rim": Vector3(0.016, 0.017, 0.008)}}
var finished := false
func put_finish(f: Dictionary) -> void:
	finished = true
	for p in f:
		if not mats.has(p): continue
		for k in f[p]: (mats[p] as ShaderMaterial).set_shader_parameter(k, _tex(f[p][k]) if f[p][k] is String else f[p][k])
		if mats.has(p + "_far"):      # far off the same light, without the sheets
			for k in f[p]: if String(k).begins_with("form_") or k in ["edge_k", "dye_k", "cloth_dark", "cloth_glow", "plane_k", "plane_n", "level_k", "bounce_k", "sun_pow", "net_gain"]: (mats[p + "_far"] as ShaderMaterial).set_shader_parameter(k, f[p][k])
## the side her soft light may stand on: her right hand's, flat over the ground, as her chest is turned
func _light_side() -> void:
	var r: Vector3 = skel.global_transform.basis * (_pose("spine_03").basis * ((rest["spine_03"] as Transform3D).basis.inverse() * Vector3.RIGHT)); r.y = 0.0
	for p in ["skin", "hands", "suit", "hair", "skin_far", "hands_far", "suit_far"]: if mats.has(p): (mats[p] as ShaderMaterial).set_shader_parameter("her_right", r)

## The near, middle and far version of one part take turns by the distance to the middle of their box. Their own boxes differ by centimetres, so at some distances
## round 4.5 m none of them was drawn and the suit was gone for a moment: they share one box.
static func _one_box(parts: Dictionary) -> void:
	var box := {}
	for nm in parts:
		if String(nm).contains("LOD"): var k := String(nm).get_slice("_", 1); var b: AABB = parts[nm].mesh.get_aabb(); box[k] = (box[k] as AABB).merge(b) if box.has(k) else b
	for nm in parts:
		if String(nm).contains("LOD"): parts[nm].custom_aabb = box[String(nm).get_slice("_", 1)]

func _mat(sh: String, v: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/%s.gdshader" % sh)
	for k in v: m.set_shader_parameter(k, v[k])
	return m

## the scene's light settings (wrap, light net) from the body's water material; her colours and maps are her own
func take_water_material(sm: ShaderMaterial) -> void:
	for k in ["wrap_k", "caustic_strength"]:
		var v = sm.get_shader_parameter(k)
		if v != null:
			for m in mats.values(): (m as ShaderMaterial).set_shader_parameter(k, v)

func apply(bones: Dictionary) -> void:
	# the skeleton goes where she is: a mesh with face shapes is culled, and its far version chosen, by the box it was made in, not by its bones,
	# so with the skeleton left at the world's origin her face went when she had swum a few metres
	if bones.has("pelvis"): skel.global_transform = Transform3D(Basis(), (bones["pelvis"] as Transform3D).origin - (rest["pelvis"] as Transform3D).origin)
	var t := Time.get_ticks_usec() * 1e-6 if Engine.is_editor_hint() else float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	var dt := clampf(t - _t_last, 0.0, 0.1) if _t_last >= 0.0 else 0.0
	# In her seat, seen through her own eyes, her hair, jacket and pack are not moved. What she did meanwhile is no motion of this step, so as she is seen whole again they start afresh from how she is now
	if _hidden and not headless:
		if hair != null: hair.started = false
		if cloth != null: cloth.started = false
		if pack != null: pack._was = null
	_hidden = headless
	_t_last = t
	# The game poses her once in every one of its steps, and a picture may bring one step, two or three: each step counts for itself, never the picture's time. Until 28 Dec 2026 all of this counted by the picture. At an
	# even 60 pictures a second that is the same; at the Mac's 30 to 36 ms the first step of a picture was taken for two: the part that takes her limbs' jumps let them through (its limit grows with the square of
	# the time), and hair, jacket and pack were pushed by a time she had not moved in (Gary: "during mac runs i still see snapping jittering"; tests/test_mac_frames.gd). Who poses her once a picture (films, benches) has the picture's
	var own := get_physics_process_delta_time() if Engine.is_in_physics_frame() and not by_picture else (_clock if _clock > 0.0 else dt); _clock = 0.0
	if bones.has("spine_03"):
		var o: Vector3 = bones["spine_03"].origin; var since := own if o.distance_to(_chest) < 1.0 else 0.0; _chest = o
		if calm != null: bones = calm.step(bones, on_land, since)
		if room != null and room.ok: bones = room.clear(bones, on_land, since)
	if hands != null and hands.ready(): hands.step(bones, dt)      # last: a hand that holds stays on the handle
	super.apply(bones)
	if not loaded: return
	_hips_front()
	_arms()
	_palms(bones)
	_thumbs()
	_lips(float(face_now.get("mouth_open", 0.0)))
	_no_head()
	if headless: return
	var hd := Transform3D(Basis(skel.get_bone_pose_rotation(idx["head"])), skel.get_bone_pose_position(idx["head"]))
	var fc: Dictionary = bones.get("face", {}); _apply_eyes(hd, float(fc.get("pupil", 1.0)), fc.get("life", Vector2.ZERO))
	if finished: _light_side()
	if cloth != null and cloth.ok: cloth.ride(rides); _cloth(own)
	if pack != null: pack.air = in_air; pack.ride(rides); carry_pack(own)
	if hair != null: hair.air = in_air; hair.ride(rides); var z := _solids(); hair.step(skel.global_transform * hd, z, own); touch_hair(z)

## the front of her jacket's hem is an elastic band: a thigh that rises pushes it up, a thigh that swings back lets go of it. Two joints of its own (tools/girl_light/rig.py HIPF) go with the thighs but keep only
## HEM_BACK of their way backwards; on the thigh itself the hem was pulled down like a tongue in every long stride (27 Dec 2026)
const HEM_BACK := 0.05      # rad: so far back it still follows, then ever less
var hips_front := PackedStringArray()
func _hips_front() -> void:
	for b in hips_front:
		var th := "thigh_" + b.right(1); var pel := _pose("pelvis") * (rest["pelvis"] as Transform3D).affine_inverse(); var o: Vector3 = (rest[th] as Transform3D).origin
		var rel := pel.affine_inverse() * _pose(th) * (rest[th] as Transform3D).affine_inverse(); var way := rel.basis * Vector3.DOWN; var past := maxf(atan2(way.z, -way.y) - HEM_BACK, 0.0)
		var bs := Basis(Vector3.RIGHT, past * past / (past + 0.10)) * rel.basis if past > 0.0 else rel.basis
		var x := pel * Transform3D(bs, rel * o - bs * o) * (rest[b] as Transform3D); skel.set_bone_pose_position(idx[b], x.origin); skel.set_bone_pose_rotation(idx[b], x.basis.get_rotation_quaternion())

## five bones in each arm that share its turn (tools/girl_light/suit_fine/arm_bones.py, 28 Dec 2026, Gary: "the shoulder bicep area seems off"). With the whole turn in one joint the sleeve was wrung thin at the shoulder and
## caved in when she reached. "round": half of the arm's swing away from her chest; "tw0" to "tw2": all of the swing, and 0, 1/3, 2/3 of how far the arm has turned about itself; "bend": half of the elbow's bend
var arm_share := []
func _arms() -> void:
	if arm_share.is_empty(): return
	var chest := _pose("spine_03") * (rest["spine_03"] as Transform3D).affine_inverse(); var qc := chest.basis.get_rotation_quaternion()
	for s in ["_l", "_r"]:
		var ra: Transform3D = rest["upperarm" + s]; var rl: Transform3D = rest["lowerarm" + s]; var a := _pose("upperarm" + s); var l := _pose("lowerarm" + s); var ax := (rl.origin - ra.origin).normalized()
		var qa := (a.basis * ra.basis.inverse()).get_rotation_quaternion(); var rel := qc.inverse() * qa; var swing := Quaternion(ax, (rel * ax).normalized()); var own := swing.inverse() * rel; var turn := wrapf(2.0 * atan2(Vector3(own.x, own.y, own.z).dot(ax), own.w), -PI, PI)
		_put("upperarm_round" + s, Transform3D(Basis(qc * Quaternion().slerp(swing, 0.5)) * ra.basis, (a.origin + chest * ra.origin) * 0.5))
		for i in 3: _put("upperarm_tw%d%s" % [i, s], Transform3D(Basis(qc * swing * Quaternion(ax, turn * float(arm_share[i]))) * ra.basis, a.origin))
		_put("lowerarm_bend" + s, Transform3D(Basis(qa.slerp((l.basis * rl.basis.inverse()).get_rotation_quaternion(), 0.5)) * rl.basis, l.origin))

## four bones in each palm, one behind each finger (tools/girl_light/hands.py CUP, 28 Dec 2026, Gary: "Fingers. Maybe add more bones/motion. Feeling of graceful fingers, tactile"): the palm cups and opens. Whoever moves
## her fingers may turn them (bones["palm_ring_l"] in the world, core/m04_body/hand_rig.gd); left alone they go with the hand, and she looks as she did without them
var palms := PackedStringArray()
func _palms(bones: Dictionary) -> void:
	var inv := skel.global_transform.affine_inverse()
	for b in palms:
		var h := "hand_" + b.right(1); _put(b, inv * (bones[b] as Transform3D) if bones.has(b) else _pose(h) * (rest[h] as Transform3D).affine_inverse() * (rest[b] as Transform3D))

## the ball of her thumb is a muscle: it swells as the thumb closes (tools/girl_light/hands.py BALL). By joints alone the skin there sinks in, and the palm of a hand that holds something looked hollow (Gary, 27 Dec 2026:
## "Palm looks a bit funky still"). How far the thumb has closed is read from where its first bone points, whoever moved it
const PALM_FLAT := 0.85      # so much of the palm's painted lines goes: pressed skin is smooth, and in the shade under a thumb they read as creases
var _parted := 0.0
## Her skin knows how shut in each point is with her mouth closed (tools/girl_light/suit_fine/folds.py): as her lips part that shade lets go of teeth and tongue
func _lips(open: float) -> void:
	var t := smoothstep(0.0, 0.10, open)
	if t == _parted or (absf(t - _parted) < 0.01 and t > 0.0 and t < 1.0): return
	_parted = t; mats["skin"].set_shader_parameter("parted", t)
var swell: Array[MeshInstance3D] = []
var ball: Array[Vector3] = []      # where that bone points in the open hand and in the shut one, her hand's frame
var swollen := {"l": 0.0, "r": 0.0}
func _thumbs() -> void:
	if swell.is_empty() or ball.is_empty(): return
	var a := ball[0]; var b := ball[1] - a
	for s in swollen:
		var y := _pose("hand_" + s).basis.inverse() * _pose("thumb_01_" + s).basis.y; if s == "r": y.x = -y.x
		var t := smoothstep(0.0, 1.0, (y - a).dot(b) / b.length_squared()); if absf(t - float(swollen[s])) < 0.002: continue
		swollen[s] = t
		for m in swell: m.set_blend_shape_value(m.find_blend_shape_by_name("ball_" + s), t)
		mats["hands"].set_shader_parameter("shut", Vector2(swollen.l, swollen.r) * PALM_FLAT)

## last of all the cloth: it follows the finished pose and moves nothing but itself
func _cloth(dt: float) -> void:
	var m := []; m.resize(cloth.used.size()); var at := {}
	for b in cloth.used: m[cloth.used[b]] = _pose(b) * (rest[b] as Transform3D).affine_inverse()
	for b in ["pelvis", "spine_02", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]: at[b] = skel.get_bone_pose_position(idx[b])
	cloth.step(m, skel.global_position, at, clampf(maxf(in_air, 0.0), 0.0, 1.0), dt); show_cloth()
const PACK_RISE := 0.0025      # m ... and lifts it by its straps: this is how her breath is seen from the player's own place, behind her
const PACK_LUNG := Vector2(0.0066, 0.0020)      # m a full breath at rest carries her pack out: her chest's, her belly's (suit_cloth.gd LUNG, behind)
var _belt := []      # what the two loose belt ends lie on: [place in the made pose, joints, shares, the cloth's knots, shares], ten for each end, from the top down
func carry_pack(dt: float, kept := PackedFloat32Array()) -> void:
	var a := _pose("spine_01") * (rest["spine_01"] as Transform3D).affine_inverse(); var b := _pose("spine_02") * (rest["spine_02"] as Transform3D).affine_inverse(); var on := a.interpolate_with(b, Pack.ON["spine_02"])
	if cloth != null and cloth.ok: on.origin += (on.basis * pack.home.basis.z).normalized() * cloth.lungs.dot(PACK_LUNG) + on.basis.y.normalized() * (cloth.lungs.x * PACK_RISE)      # her back swells under it
	if cloth != null and cloth.ok and not _belt.is_empty():
		# where her jacket is now, seen from the pack: ten places under each end (tools/girl_light/suit_fine/belt_ends.py), bent with her and swollen as the cloth is
		var seen: Transform3D = (on.orthonormalized() * pack.home).affine_inverse(); var m := {}
		for k in _belt.size():
			var q: Array = _belt[k]; var at := Vector3.ZERO
			for u in q[1].size():
				if not m.has(q[1][u]): m[q[1][u]] = _pose(q[1][u]) * (rest[q[1][u]] as Transform3D).affine_inverse()
				at += ((m[q[1][u]] as Transform3D) * (q[0] as Vector3)) * float(q[2][u])
			for u in q[3].size(): var e: Vector4 = cloth.out[q[3][u]]; at += Vector3(e.x, e.y, e.z) * float(q[4][u])
			at = seen * at; pack.lie[k / 10][k % 10] = Vector2(at.y, at.z)
	if kept.is_empty(): pack.step(skel.global_transform * on, dt)
	else: pack.put_back(kept, skel.global_transform * on, skel.global_position)
## What her shaders are told (the cloth, where her eyes look) is drawn between the game's steps like her joints: ViewSmoother calls these two, once a step and once a picture. Left at the last step the jacket went by
## whole steps over a body that went smoothly, 3 to 6 mm to and fro at the Mac's 30 pictures a second (28 Dec 2026)
var _told := [[], []]      # last step but one, last step: cloth.out, axis, mid, fold, fold2, left eye, right eye
func keep_step() -> void:
	_told[0] = _told[1]; var a := []
	if cloth != null and cloth.ok: for v: PackedVector4Array in [cloth.out, cloth.axis, cloth.mid, cloth.fold, cloth.fold2]: a.append(v.duplicate())
	else: a = [null, null, null, null, null]
	for sd in ["l", "r"]: a.append(eye_told.get(sd))
	_told[1] = a
func draw_between(f: float) -> void:
	var a: Array = _told[0]; var b: Array = _told[1]
	if a.size() != b.size() or b.is_empty(): return
	for k in 5:
		if a[k] == null or b[k] == null or a[k] == b[k] or a[k].size() != b[k].size(): continue
		var u: PackedVector4Array = a[k]; var v: PackedVector4Array = b[k]; var o := PackedVector4Array(); o.resize(v.size())
		for i in v.size(): o[i] = u[i].lerp(v[i], f)
		(mats["suit"] as ShaderMaterial).set_shader_parameter(["cloth_d", "cloth_axis", "cloth_mid", "cloth_fold", "cloth_fold2"][k], o)
	for k in 2:
		if a[5 + k] == null or b[5 + k] == null or a[5 + k] == b[5 + k]: continue
		var u: Basis = a[5 + k]; var v: Basis = b[5 + k]; (mats["eye_" + ["l", "r"][k]] as ShaderMaterial).set_shader_parameter("eye_b", Basis(u.x.lerp(v.x, f), u.y.lerp(v.y, f), u.z.lerp(v.z, f)))
func show_cloth() -> void:
	var s: ShaderMaterial = mats["suit"]; s.set_shader_parameter("cloth_on", 1.0); s.set_shader_parameter("cloth_d", cloth.out); s.set_shader_parameter("cloth_axis", cloth.axis); s.set_shader_parameter("cloth_mid", cloth.mid); s.set_shader_parameter("cloth_fold", cloth.fold); s.set_shader_parameter("cloth_fold2", cloth.fold2)

## seen from her own eyes (seated in a vessel): she sees her arms, hands and legs; what is above her waist is folded away behind her back, out of the picture
const SEEN := ["upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky", "palm", "thigh", "calf", "foot", "ball", "pelvis", "spine_01"]
var headless := false; var _was_headless := false; var _hidden := false
func _no_head() -> void:
	if headless:
		var back := _pose("spine_01") * Vector3(0, 0.05, 0.16)
		for b in idx:
			if SEEN.any(func(k) -> bool: return String(b).begins_with(k)): continue
			skel.set_bone_pose_scale(idx[b], Vector3.ONE * 0.001); skel.set_bone_pose_position(idx[b], back)
	if headless == _was_headless: return
	if not headless:
		for b in idx: skel.set_bone_pose_scale(idx[b], Vector3.ONE)
	if hair != null: hair.visible = not headless
	if pack != null: pack.visible = not headless
	for k in gear: if not (String(k).contains("suit") or String(k).contains("skin") or String(k).contains("hands")): gear[k].visible = not headless
	for e in eye_mi: eye_mi[e].visible = not headless
	_was_headless = headless
## what can be held: one record in the part's own frame (project files plans/companions/GRIPS.md)
func hold(side: String, g: Dictionary, part: Node3D = null) -> void:
	if hands != null and hands.ready(): hands.hold(side, g, part)
func let_go(side: String) -> void:
	if hands != null: hands.let_go(side)

func _process(d: float) -> void: _clock += d      # the picture's own time, for whoever poses her once a picture

## what no lock may go through: her neck, the collar round it, her shoulders, back, the top of her pack and her sleeves, as capsules in the world [from, to, radius]
func _solids() -> Array:
	var g := skel.global_transform; var at := func(b: String, r: Vector3) -> Vector3: return g * (_pose(b) * ((rest[b] as Transform3D).affine_inverse() * r))
	var out := [[at.call("neck_upper", Vector3(0, 1.225, -0.004)), at.call("head", Vector3(0, 1.330, 0.000)), 0.060], [at.call("neck_lower", Vector3(0, 1.185, 0.0)), at.call("neck_lower", Vector3(0, 1.232, 0.0)), 0.089],
		[at.call("spine_03", Vector3(-0.130, 1.150, 0.0)), at.call("spine_03", Vector3(0.130, 1.150, 0.0)), 0.077], [at.call("spine_03", Vector3(-0.080, 1.065, 0.044)), at.call("spine_03", Vector3(0.080, 1.065, 0.044)), 0.088],
		[at.call("spine_03", Vector3(-0.013, 1.124, 0.075)), at.call("spine_03", Vector3(0.013, 1.124, 0.075)), 0.044],      # her back rises to the collar there
		[at.call("spine_02", Vector3(-0.045, 0.885, 0.108)), at.call("spine_02", Vector3(0.045, 0.885, 0.108)), 0.096]]
	for s in ["_l", "_r"]:      # her sleeves
		var a: Vector3 = g * _pose("upperarm" + s).origin; var e: Vector3 = g * _pose("lowerarm" + s).origin; var h: Vector3 = g * _pose("hand" + s).origin
		out.append([a.lerp(e, 0.15), e, 0.066]); out.append([e, e.lerp(h, 0.9), 0.052])
	return out

## from how a joint was made to where it is now, in the world
func _from_rest(b: String) -> Transform3D: return skel.global_transform * _pose(b) * (rest[b] as Transform3D).affine_inverse()
func touch_hair(z: Array) -> void: hair.touches(_from_rest("spine_03"), _from_rest("neck_lower"), _shoulders(), z.slice(-4))
## her shoulders for her hair: each as its arm carries it, and halfway between arm and chest, where the cloth hangs on both
func _shoulders() -> Array:
	var c := _from_rest("spine_03"); var out := []
	for s in ["_l", "_r"]:
		var a := _from_rest("upperarm_round" + s); var o: Vector3 = (rest["upperarm_round" + s] as Transform3D).origin; var b := Basis(c.basis.get_rotation_quaternion().slerp(a.basis.get_rotation_quaternion(), 0.5)); out.append(a); out.append(Transform3D(b, (a * o + c * o) * 0.5 - b * o))
	return out
func _put(b: String, x: Transform3D) -> void:
	skel.set_bone_pose_position(idx[b], x.origin); skel.set_bone_pose_rotation(idx[b], x.basis.get_rotation_quaternion())
func _pose(b: String) -> Transform3D: return Transform3D(Basis(skel.get_bone_pose_rotation(idx[b])), skel.get_bone_pose_position(idx[b]))

static func eye_side(a: float) -> float:
	var k := EYE_SIDE.x; var room := EYE_SIDE.y - k
	return a if absf(a) <= k or OS.get_environment("AO_GIRL_EYE_SIDE") == "0" else signf(a) * (k + room * tanh((absf(a) - k) / room))
## her eyes' small hops (core/m04_body/eye_life.gd) keep their size at the end of the eye's way: with the glance itself they were pressed flat there and her eyes stood still whenever she looked aside. A hop that would go past the end goes back in instead
static func eye_hop(a: float, hop: float) -> float:
	var x := eye_side(a - hop) + hop; var over := absf(x) - EYE_END
	return x if over <= 0.0 or hop == 0.0 or OS.get_environment("AO_GIRL_EYE_SIDE") == "0" else signf(x) * (EYE_END - over)
var eye_told := {}      # what each eye's shader was told last
func _apply_eyes(hd: Transform3D, pupil := 1.0, hop := Vector2.ZERO) -> void:
	for sd in eye_mi:
		(eye_mi[sd] as MeshInstance3D).transform = hd * (rest["head"] as Transform3D).affine_inverse()
		var g := (hd.basis.inverse() * Basis(skel.get_bone_pose_rotation(idx["eye_" + sd]))).orthonormalized()
		var e := g.get_euler(); var up := e.x - hop.y
		g = Basis.from_euler(Vector3(up * (EYE_UP_SHARE if up > 0.0 else 1.0) + hop.y, eye_hop(e.y, -hop.x), e.z))
		var dip: float = face_now.get("eye_close_" + sd, 0.0) if RIG.Blink.NEW else 0.0      # a real eye rolls two degrees down and towards the nose under a falling lid and comes back with it (28 Dec 2026)
		if dip > 0.0: g = Basis.from_euler(Vector3(-0.040 * dip, (-0.020 if sd == "l" else 0.020) * dip, 0.0)) * g
		(mats["eye_" + sd] as ShaderMaterial).set_shader_parameter("eye_b", g * (eye_rest[sd][1] as Basis)); eye_told[sd] = g * (eye_rest[sd][1] as Basis)
		(mats["eye_" + sd] as ShaderMaterial).set_shader_parameter("pupil_r", float(eye_rest[sd][2]) * pupil)      # (core/m04_body/eye_life.gd)
		(mats["eye_" + sd] as ShaderMaterial).set_shader_parameter("lid_up", LID_UP_UV * float(face_now.get("eye_up_" + sd, 0.0)))


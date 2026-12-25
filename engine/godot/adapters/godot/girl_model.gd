## M04 Body, Godot adapter: the finished girl made light for the game (25 Dec 2026). The same skeleton, bind and face shapes as
## body_model.gd, with her own suit, skin, hair, eyes and glass (assets/girl/light, built by game/low.py, bake.py, rig.py of the girl's
## builder). Switch: AO_GIRL_BODY=girl (mannequin.gd). On top of the rig's bones this file moves what hangs on her:
##  - the skirt: twelve panels hinged at the belt; a thigh that comes up carries the panels over it outwards (no cloth sim)
##  - the curl on her crown (three joints) and the bob (eight round her head): they lag behind the head in the water
##  - the eyes: the ball stays in the head, its iris is turned by the shader (look/girl_light_eye.gdshader)
extends "res://adapters/godot/body_model.gd"

const DIR := "res://assets/girl/light/"
const BodyLengths := preload("res://core/m04_body/body_lengths.gd")
## metres from which the next, lighter version is drawn
const FAR := {"LOD0": 0.0, "LOD1": 4.5, "LOD2": 13.0}
const HAIR_END := 30.0
## the skirt over a thigh: the thigh's thickness with its trouser leg at the hip and at the knee (m), and the cloth's own
const THIGH_R := [0.092, 0.074]
const SKIRT_LEN := 0.30
const SKIRT_MAX := 1.75     # rad: a little past level
## hair in water: how far it leans for 1 m/s of water past it (rad), its own swing (rad/s) and damping
const CURL_LEAN := 0.42; const CURL_W := 5.5; const CURL_Z := 0.62
const BOB_LEAN := 0.16; const BOB_W := 6.5; const BOB_Z := 0.75

var mats := {}              # name -> ShaderMaterial
var eye_mi := {}            # side -> MeshInstance3D (hung on the head)
var eye_rest := {}          # side -> [centre, basis] in the mesh's own (rest) space
var skirt: Array = []       # [bone, rest]
var skirt_a := PackedFloat32Array()
var curl: Array = []
var bob: Array = []
var lean := {}              # bone -> [angle vector, its speed] (head frame)
var _head_last := Vector3.INF
var _t_last := -1.0
var _v := Vector3.ZERO
var gear := {}

static func girl_available() -> bool:
	return ResourceLoader.exists(DIR + "girl.glb") and FileAccess.file_exists(DIR + "girl_bind.json")

func _tex(n: String) -> Texture2D: return load(DIR + n + ".png")

func _load() -> bool:
	var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "girl_bind.json"))
	for n in bind.bones:
		var f: Dictionary = bind.bones[n]
		rest[n] = Transform3D(Basis(_v3(f.x), _v3(f.y), _v3(f.z)), _v3(f.o))
	for n in bind.skirt + bind.curl + bind.bob + bind.twist.bones: idx[n] = skel.add_bone(n)
	for b in bind.twist.bones: twist.append([b, String(b).right(1), float(int(String(b).get_slice("_", 1).trim_prefix("tw"))) / float(bind.twist.k)])
	skirt = bind.skirt; curl = bind.curl; bob = bind.bob; skirt_a.resize(skirt.size())
	for b in curl + bob: lean[b] = [Vector3.ZERO, Vector3.ZERO]
	var hinv: Transform3D = (rest["head"] as Transform3D).affine_inverse()
	for b in ON_HEAD: head_off[b] = hinv * (rest[b] as Transform3D)
	for k in ["suit", "skin"]:
		mats[k] = _mat("girl_light", {"tex_color": _tex("girl_%s_color" % k), "tex_relief": _tex("girl_%s_relief" % k), "skin_v": 1.0 if k == "skin" else 0.0})
		mats[k + "_far"] = _mat("girl_light", {"far": 1.0, "skin_v": 1.0 if k == "skin" else 0.0})
	mats["locks"] = _mat("girl_light_hair", {}); mats["hair"] = _mat("girl_light_hair", {"under": 1.0}); mats["film"] = _mat("girl_light_glass", {})
	var inst: Node = (load(DIR + "girl.glb") as PackedScene).instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		var m := MeshInstance3D.new()
		m.name = nm; m.mesh = mi.mesh
		if nm.begins_with("girl_eye_"):
			var sd := nm.right(1); var fr: Array = bind.eyes[sd]
			var o := _v3(fr[0])
			var bs := Basis(_v3(fr[1]) - o, _v3(fr[2]) - o, _v3(fr[3]) - o)
			eye_rest[sd] = [o, bs]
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
		var part := nm.get_slice("_", 1)      # suit, skin, locks, hair, film
		m.material_override = mats[part]
		var lod := nm.get_slice("_", 2) if nm.contains("LOD") else ""
		if part in ["suit", "skin"]:
			m.visibility_range_begin = FAR[lod]
			m.visibility_range_end = {"LOD0": FAR.LOD1, "LOD1": FAR.LOD2, "LOD2": 0.0}[lod]
			if lod == "LOD2": m.material_override = mats[part + "_far"]
			if part == "skin" and lod == "LOD0":
				lods.push_front(m)
				for k in (m.mesh as ArrayMesh).get_blend_shape_count(): shape[String((m.mesh as ArrayMesh).get_blend_shape_name(k))] = k
			else: lods.append(m)
		elif part == "locks":
			if lod == "LOD1": m.visibility_range_begin = FAR.LOD1; m.visibility_range_end = HAIR_END
			else: m.visibility_range_end = FAR.LOD1
		elif part == "film":
			m.visibility_range_end = FAR.LOD2; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gear[nm] = m
	_one_box(gear)
	inst.free()
	return not lods.is_empty() and eye_mi.size() == 2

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
	super.apply(bones)
	if not loaded: return
	var t := Time.get_ticks_usec() * 1e-6 if Engine.is_editor_hint() else float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	var dt := clampf(t - _t_last, 0.0, 0.1) if _t_last >= 0.0 else 0.0
	_t_last = t
	_apply_skirt(dt)
	var hd := Transform3D(Basis(skel.get_bone_pose_rotation(idx["head"])), skel.get_bone_pose_position(idx["head"]))
	_apply_eyes(hd)
	_apply_hair(hd, dt)

func _put(b: String, x: Transform3D) -> void:
	skel.set_bone_pose_position(idx[b], x.origin); skel.set_bone_pose_rotation(idx[b], x.basis.get_rotation_quaternion())
func _pose(b: String) -> Transform3D: return Transform3D(Basis(skel.get_bone_pose_rotation(idx[b])), skel.get_bone_pose_position(idx[b]))

## each panel stands out just as far as the thigh under it needs; its neighbours follow half way, so the cloth stays one round
func _apply_skirt(dt: float) -> void:
	var pv := _pose("pelvis") ; var s1 := _pose("spine_01")
	var rp: Transform3D = pv * (rest["pelvis"] as Transform3D).affine_inverse(); var rs: Transform3D = s1 * (rest["spine_01"] as Transform3D).affine_inverse()
	var base := Transform3D(Basis(rp.basis.get_rotation_quaternion().slerp(rs.basis.get_rotation_quaternion(), 0.45)), Vector3.ZERO)      # as the belt's own weights (WAIST in rig.py)
	var n := skirt.size(); var want := PackedFloat32Array(); want.resize(n); var fr: Array = []
	for i in n:
		var r: Transform3D = rest[skirt[i]]
		var o := (rp * r.origin) * 0.55 + (rs * r.origin) * 0.45
		fr.append(Transform3D(base.basis * r.basis, o))
	for sd in ["l", "r"]:
		var a := _pose("thigh_" + sd).origin; var b := _pose("calf_" + sd).origin
		for i in n:
			var f: Transform3D = fr[i]; var fi := f.affine_inverse(); var pa := fi * a; var pb := fi * b
			for k in 9:
				var u := float(k) / 8.0; var p := pa.lerp(pb, u); var r := lerpf(THIGH_R[0], THIGH_R[1], u)
				if absf(p.x) >= r: continue
				var h := sqrt(r * r - p.x * p.x); var z := p.z; var d := Vector2(z, p.y).length()      # panel plane: z out, -y down
				if d < h * 1.02 or d > SKIRT_LEN + 0.05: continue
				var ang := atan2(z, -p.y) + asin(clampf(h / d, 0.0, 1.0))      # the panel touches the round of the thigh
				if z > -0.10: want[i] = maxf(want[i], ang)
	var rest_ang := 0.23      # how far the skirt already flares as made (its hem lies 7 cm outside the belt over 30 cm)
	for i in n: want[i] = clampf(want[i] - rest_ang, 0.0, SKIRT_MAX)
	var sm := want.duplicate()
	for i in n: sm[i] = maxf(want[i], 0.5 * maxf(want[(i + 1) % n], want[(i + n - 1) % n]))
	for i in n:
		var c := 1.0 if dt <= 0.0 else 1.0 - exp(-dt * (26.0 if sm[i] > skirt_a[i] else 7.0))      # pushed out at once, sinks back slowly in water
		skirt_a[i] += (sm[i] - skirt_a[i]) * c
		var f: Transform3D = fr[i]
		_put(skirt[i], Transform3D(f.basis * Basis(Vector3.RIGHT, -skirt_a[i]), f.origin))

func _apply_eyes(hd: Transform3D) -> void:
	for sd in eye_mi:
		(eye_mi[sd] as MeshInstance3D).transform = hd * (rest["head"] as Transform3D).affine_inverse()
		var g := (hd.basis.inverse() * Basis(skel.get_bone_pose_rotation(idx["eye_" + sd]))).orthonormalized()
		(mats["eye_" + sd] as ShaderMaterial).set_shader_parameter("eye_b", g * (eye_rest[sd][1] as Basis))

func _apply_hair(hd: Transform3D, dt: float) -> void:
	var hr: Transform3D = rest["head"]; var g := skel.global_transform; var pw := g * (hd * Vector3(0, 0.15, 0))
	var v := Vector3.ZERO
	if dt > 1e-4 and _head_last != Vector3.INF:
		v = (pw - _head_last) / dt
		if v.length() > 12.0: v = Vector3.ZERO      # she was put somewhere else
		_v = _v.lerp(v, 1.0 - exp(-dt * 14.0))
	_head_last = pw
	var hv := (g.basis * hd.basis).inverse() * _v      # her head through the water, in her head's frame
	var drag := hv * (hv.length() / (0.6 + hv.length())) if hv.length() > 1e-4 else Vector3.ZERO
	var par := hd
	var pr := hr
	for i in curl.size():
		var b: String = curl[i]; var r: Transform3D = rest[b]
		_spring(b, Vector3.UP.cross(-drag) * CURL_LEAN * (0.7 + 0.5 * i), CURL_W, CURL_Z, dt, 0.55)
		var x := par * (pr.affine_inverse() * r); x.basis = hd.basis * _turn(lean[b][0]) * (hd.basis.inverse() * x.basis)
		_put(b, x); par = x; pr = r
	for b in bob:
		var r: Transform3D = rest[b]; var out := (hr.basis.inverse() * r.basis.z).normalized()
		var w := Vector3.DOWN.cross(-drag) * BOB_LEAN
		var ax := Vector3.DOWN.cross(out).normalized(); var open := w.dot(ax)
		w -= ax * minf(open, 0.0) * 0.75      # inwards lies her neck: hair is pressed on it, not through it
		_spring(b, w, BOB_W, BOB_Z, dt, 0.42)
		var x := hd * (hr.affine_inverse() * r); x.basis = hd.basis * _turn(lean[b][0]) * (hr.basis.inverse() * r.basis)
		_put(b, x)

static func _turn(w: Vector3) -> Basis: return Basis(w.normalized(), w.length()) if w.length() > 1e-5 else Basis()
func _spring(b: String, to: Vector3, w: float, z: float, dt: float, most: float) -> void:
	if to.length() > most: to = to.normalized() * most
	var s: Array = lean[b]; var left := dt
	while left > 1e-6:
		var h := minf(left, 1.0 / 60.0); left -= h
		s[1] += ((to - s[0]) * w * w - s[1] * 2.0 * z * w) * h; s[0] += s[1] * h

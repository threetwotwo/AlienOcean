## Girl pose film 1.0.0 (26 Dec 2026): pictures of her in poses the game made, in the game's own paint and light, without playing up to them: tools/girl_clip_dump.gd writes
## the poses of a whole course in seconds, this draws the ones asked for (a second each after the minute it takes to load). The same moment, from the same side, before and after a change.
##   DUMP=file.bin   SHOTS="time:azimuth:elevation:metres:bone,..."  azimuth 180 = from the front, 0 = from behind, 90 = from her right, all against the way her hips face;
##   LOD=1|2 her lighter versions   metres = how far away the camera stands (34 degrees high)   OUT=dir (0.jpg, 1.jpg ...)   W=900 HH=900   HOURS=11
## Run: GALLIVM_PERF=no_aos_sampling DUMP=/tmp/swim.bin SHOTS="10.8:90:0:2:spine_03" OUT=/tmp/p xvfb-run -a godot --path . --rendering-driver vulkan -s res://tools/girl_pose_film.gd
extends SceneTree
const DEEP := 6.0
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var wr: WorldRoot; var cam: Camera3D; var her: Node3D; var shots: PackedStringArray; var rows: Array = []; var names: Array; var n_hair := 0; var n_cloth := 0; var each_ := 0; var i := -1; var wait := 40

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "900")), int(_env("HH", "900"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	shots = _env("SHOTS", "1:150:5:3:spine_01").split(","); DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/pose"))
	var f := FileAccess.open(_env("DUMP", "/tmp/girl_clip.bin"), FileAccess.READ); var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8()); names = head.bones; n_hair = int(head.hair) - 1
	n_cloth = int(head.get("cloth", 0)); each_ = 1 + 12 * (names.size() + 1 + n_hair) + n_cloth; var each := each_
	while f.get_length() - f.get_position() >= each * 4: rows.append(f.get_buffer(each * 4).to_float32_array())
	wr = WorldRoot.new(); wr.floor_y = -DEEP; root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); pl.subdivide_width = 60; pl.subdivide_depth = 60; sand.mesh = pl; sand.position.y = -DEEP
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9); sand.material_override = m; root.add_child(sand)
	her = load("res://adapters/godot/girl_model.gd").new(); root.add_child(her)
	if _env("LOD", "") != "":      # her version for far away, seen close
		for k in her.gear:
			if String(k).contains("LOD"): her.gear[k].visible = String(k).ends_with("LOD" + _env("LOD", "0")); her.gear[k].visibility_range_begin = 0.0; her.gear[k].visibility_range_end = 0.0

static func _m(r: PackedFloat32Array, at: int) -> Transform3D:
	return Transform3D(Basis(Vector3(r[at], r[at + 1], r[at + 2]), Vector3(r[at + 3], r[at + 4], r[at + 5]), Vector3(r[at + 6], r[at + 7], r[at + 8])), Vector3(r[at + 9], r[at + 10], r[at + 11]))

func _shoot(s: String) -> void:
	var q := s.split(":"); var t := float(q[0]); var r: PackedFloat32Array = rows[0]
	for x in rows: if absf(x[0] - t) < absf(r[0] - t): r = x
	var sk: Skeleton3D = her.skel; var x := {}
	for k in names.size():
		var b := String(names[k]); x[b] = _m(r, 1 + 12 * k) * (her.rest[b] as Transform3D if her.rest.has(b) else Transform3D())
		if her.idx.has(b): sk.set_bone_global_pose(her.idx[b], x[b])
	var p: Transform3D = x["pelvis"]; sk.position = Vector3(0, -DEEP + (2.6 if _env("LAND", "") == "" else 1.0), 0) - p.origin; her._apply_eyes(x["head"])
	var hs: Skeleton3D = her.hair.skel; var at := 1 + 12 * names.size(); var J: int = her.hair.NJ; hs.global_transform = sk.global_transform * _m(r, at); var back := _m(r, at).affine_inverse()
	for j in her.hair.n:
		for k in J: hs.set_bone_global_pose(1 + j * J + k, back * _m(r, at + 12 * (1 + j * J + k)) * Transform3D(Basis(), her.hair.rest[j * (J + 1) + k]))
	if her.cloth != null and n_cloth == 0: her._cloth(0.0)      # poses without a past: the cloth at rest, but folds and legs press flat
	for f in [["smile", her.smile_rest], ["brow_raise", her.brow_rest]]:      # her face at rest, as in the game
		if her.shape.has(f[0]): (her.lods[0] as MeshInstance3D).set_blend_shape_value(her.shape[f[0]], f[1])
	if n_cloth > 0 and her.cloth != null and _env("STIFF", "") == "":      # her cloth as it lay in that moment
		her.cloth.set_all([r, each_ - n_cloth]); her.show_cloth()
	var fw := (p.basis * (her.rest["pelvis"] as Transform3D).basis.inverse()) * Vector3(0, 0, -1); var up := (p.basis * (her.rest["pelvis"] as Transform3D).basis.inverse()) * Vector3.UP
	var ahead := fw * up.y - up * fw.y; var yaw := atan2(-ahead.x, -ahead.z)      # the way she goes, upright or lying on her front
	var az := yaw + deg_to_rad(float(q[1])); var el := deg_to_rad(float(q[2])); var to: Vector3 = sk.global_transform * (x[q[4]] as Transform3D).origin
	cam.look_at_from_position(to + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * float(q[3]), to, Vector3.UP); wr.set_fov(34.0); wr.apply(cam.global_position.y)

func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1; RenderingServer.render_loop_enabled = wait < 5; root.size = Vector2i(int(_env("W", "900")), int(_env("HH", "900")))
		if i < 0 and wait == 39: _shoot(shots[0])
		return false
	if i >= 0: root.get_texture().get_image().save_jpg("%s/%d.jpg" % [_env("OUT", "/tmp/pose"), i], 0.93)
	i += 1
	if i >= shots.size(): print("POSE ", i, " pictures, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
	_shoot(shots[i]); wait = 5
	return false

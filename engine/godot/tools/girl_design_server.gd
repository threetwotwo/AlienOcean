## Girl design render server (22 Dec 2026, thread "Redesign and rebuild the girl"): loads the game once through coherence_shots, holds
## it, then draws posed design meshes (tools/girl_design/*.py) in the real lagoon light on request, so a look round costs a minute.
## Run as coherence_shots.gd, plus AO_GD_DIR=<folder>. It writes info.json (cameras and the girl's bones in the dress frame), then
## waits for cmd.json {"id", "jobs":[{"name","view"|"eye","at","fov","parts","w","h","settle"}]}; "quit" ends it. Each job's parts file is
## a float32 pack in the dress placement frame (x right, y into the scene, z up, metres).
extends "res://tools/coherence_shots.gd"
var gd := OS.get_environment("AO_GD_DIR")
var made: Node3D = null
var made_from := ""

func _next_view() -> void:
	stage = "serve"
	_serve()

func _b() -> Transform3D:
	var o := dc.to_world([0.0, 0.0, 0.0])
	return Transform3D(Basis(dc.to_world([1.0, 0.0, 0.0]) - o, dc.to_world([0.0, 1.0, 0.0]) - o, dc.to_world([0.0, 0.0, 1.0]) - o), o)

func _arr(v: Vector3) -> Array: return [v.x, v.y, v.z]

func _serve() -> void:
	var inv := _b().affine_inverse()
	var info := {"cams": {}, "bones": {}, "water": g.world_root.water.level}
	var ct: Transform3D = g.cam.global_transform
	info.cams["girl"] = {"eye": _arr(inv * ct.origin), "at": _arr(inv * (ct.origin - ct.basis.z)), "up": _arr(inv.basis * ct.basis.y), "fov": g.cam.fov}
	for v in views:
		if v[1] == "fixed": info.cams[v[0]] = {"eye": _arr(inv * v[2]), "at": _arr(inv * v[3]), "fov": v[4]}
	for sk in root.find_children("*", "Skeleton3D", true, false):
		if not str(sk.get_path()).contains("ActorRig"): continue
		for i in sk.get_bone_count(): info.bones[sk.get_bone_name(i)] = _arr(inv * (sk.global_transform * sk.get_bone_global_pose(i)).origin)
	var f := FileAccess.open(gd.path_join("info.json"), FileAccess.WRITE); f.store_string(JSON.stringify(info, " ")); f.close()
	print("GD READY")
	var girl_cam := ct; var girl_fov: float = g.cam.fov
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		if str(x.get_path()).contains("ActorRig"): x.visible = false
	var last := ""
	while true:
		await process_frame
		if not FileAccess.file_exists(gd.path_join("cmd.json")): continue
		var c = JSON.parse_string(FileAccess.get_file_as_string(gd.path_join("cmd.json")))
		if c == null or str(c.id) == last: continue
		last = str(c.id)
		if c.get("quit", false): break
		for j in c.jobs:
			var t0_ := Time.get_ticks_msec()
			if j.has("hook"):   # a small script with `static func run(server)`: settings can be tried without the long first load
				var hs := GDScript.new(); hs.source_code = FileAccess.get_file_as_string(j.hook); hs.reload(); hs.run(self)
			if j.get("parts", "") != made_from or c.get("reload", true): _make(j.get("parts", ""))
			var sz := Vector2i(int(j.get("w", 960)), int(j.get("h", 540))); var k: float = j.get("ss", 1.0)
			root.size = Vector2i(roundi(sz.x * k), roundi(sz.y * k))
			if j.get("view", "") == "girl":
				g.cam.global_transform = girl_cam; g.world_root.set_fov(girl_fov); g.cam.fov = girl_fov; _repick()
			else:
				g.world_root.set_fov(j.fov); _aim(["x", "fixed", dc.to_world(j.eye), dc.to_world(j.at), j.fov])
			for i in int(j.get("settle", 24)): await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			if im.get_size() != sz: im.resize(sz.x, sz.y, Image.INTERPOLATE_LANCZOS)
			im.save_png(gd.path_join(j.name + ".png"))
			print("GD SHOT ", j.name, " ", (Time.get_ticks_msec() - t0_) / 1000.0, " s")
		var d := FileAccess.open(gd.path_join("done"), FileAccess.WRITE); d.store_string(last); d.close()
	quit(0)

const KIND := {"skin": [0.60, 0.10, 1.0, 0.0], "eye": [0.12, 0.8, 0.0, 1.0], "matte": [0.9, 0.0, 0.0, 0.0], "hair": [0.55, 0.35, 0.0, 0.0],
	"suit": [0.80, 0.18, 0.0, 0.0], "shell": [0.60, 0.30, 0.0, 0.0], "light": [0.40, 0.4, 0.0, 0.0]}   # roughness, sheen, skin, cornea

func _make(path: String) -> void:
	if made != null: made.free(); made = null
	made_from = path
	if path == "": return
	made = Node3D.new(); made.name = "GirlDesign"; root.add_child(made); made.global_transform = _b()
	var sh := _shader(FileAccess.get_file_as_string(gd.path_join("girl_design.gdshader")))
	var f := FileAccess.open(path, FileAccess.READ)
	var head = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	for p in head:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(int(p.n) * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(int(p.n) * 12).to_vector3_array()
		var col := f.get_buffer(int(p.n) * 16).to_float32_array()
		a[Mesh.ARRAY_CUSTOM0] = col
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.t) * 12).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.name = p.name; var mat := ShaderMaterial.new(); mat.shader = sh
		var k: Array = KIND[p.kind]; mat.set_shader_parameter("rough_v", k[0]); mat.set_shader_parameter("sheen_k", k[1]); mat.set_shader_parameter("skin_v", k[2]); mat.set_shader_parameter("cornea", k[3])
		mat.set_shader_parameter("wrap_k", 0.25); mat.set_shader_parameter("caustic_strength", 1.0)
		mi.material_override = mat; made.add_child(mi)
		# her shadow is cast by the far side of each closed piece: the soft sun filter otherwise finds the lit skin itself and draws false shade and dots on it
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caster := MeshInstance3D.new(); caster.mesh = m; caster.name = str(p.name) + "_shadow"; caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.material_override = _caster(sh.code); made.add_child(caster)

var shaders := {}   # one compiled shader per source text, kept between pictures: a new one per piece costs minutes and gigabytes in the cloud
func _shader(code: String) -> Shader:
	if not shaders.has(code):
		var sh := Shader.new(); sh.code = code; shaders[code] = sh
	return shaders[code]

func _caster(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = _shader(code.replace("cull_back", "cull_front").replace("NORMAL * 0.009", "NORMAL * 0.001")); return m

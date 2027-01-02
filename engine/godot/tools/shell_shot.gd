## Shell shot 0.1.0: a shell animal (fish/shell_animal.gd) at arm's length in the game's own water on a pale slab, a picture per camera or a run of frames.
## CAMS=side,q,front,face,back,top,low,meet  OUT=dir  W HH  DEPTH  HOURS   MOOD=calm|her|rival|food|fright   FRAMES=n (first camera, 1/30 s apart)  WALK=1: it walks round, WALK=side: to and fro sideways, as crabs do   WHO=folder in assets/creatures   PAIR=1   MATE=folder: a second one with that body (a male beside WHO=female/), both in profile (FIRST: where the first one stands, APART: metres between them)   TAG   LODM=.05: the level for far away, seen close
## LIVE=file: stays open; when that file appears it takes the next order from it, KEY=value lines (CAMS, OUT, KIND, TAG, MOOD, WALK, PAIR, FRAMES, WHO, FOVLESS), reads mesh and scripts afresh, and removes it; QUIT=1 ends it
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/shell_shot.gd
extends SceneTree
const AT := {"side": [Vector3(-1, 0.22, -0.05), 0.31], "q": [Vector3(-0.75, 0.35, -0.8), 0.31], "front": [Vector3(-0.2, 0.22, -1), 0.27], "face": [Vector3(-0.5, 0.25, -0.9), 0.24], "back": [Vector3(-0.6, 0.4, 0.8), 0.31], "top": [Vector3(-0.15, 1, -0.3), 0.42], "low": [Vector3(-0.8, 0.02, -0.7), 0.40], "meet": [Vector3(-0.7, 0.5, -0.8), 1.2], "far": [Vector3(-0.7, 0.5, -0.8), 3.0], "photo": [Vector3(-0.03, 0.10, -1), 0.24], "close": [Vector3(-0.28, 0.16, -1), 0.115]}      # way to the eye, metres off
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var idle := false
var wr: WorldRoot; var cam: Camera3D; var a: Array = []; var cams := _env("CAMS", "side,q,front").split(","); var frames := int(_env("FRAMES", "0")); var ci := -1; var wait := 3; var n := 0; var t := 0.0; var y := 0.0

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "720"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.02; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); y = -float(_env("DEPTH", "3.0"))
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.30, 0.24, 0.30)); m.set_shader_parameter("roughness_base", 0.9)
	for q in [[Vector3(120, 0.2, 120), y - 0.42], [Vector3(0.5, 0.06, 0.42), y - 0.03]]:
		var s := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[0]; s.mesh = b; s.material_override = m; s.position.y = q[1]; root.add_child(s)
	_cast()
func _cast() -> void:
	for h in a: h.free()
	a.clear(); t = 0.0
	var kind: GDScript = load("res://fish/%s.gd" % _env("KIND", "harlequin_shrimp"))
	for i in (2 if _env("PAIR", "") == "1" or _env("MATE", "") != "" else 1):
		var h: Node3D = kind.new(); root.add_child(h); if _env("LODM", "") != "": h.lod_m = [float(_env("LODM", "")), 2.6]
		h.dress(_env("MATE", "") if i == 1 and _env("MATE", "") != "" else _env("WHO", ""), i + 1, 1.0 - 0.14 * i if _env("MATE", "") == "" else (float(_env("MATE_SIZE", "1.0")) if i == 1 else 1.0)); h.ground = _slab; h.pose(_place(i)[0], _place(i)[1], Vector3.UP, 0.0); a.append(h)
func _slab(p: Vector3, _up: Vector3) -> Vector3: return Vector3(p.x, y, p.z)
func _place(i: int) -> Array:
	if _env("WALK", "") == "side": var s_ := sin(t * 0.9 + i * PI) * 0.045; return [Vector3(s_ + 0.005, y, 0.02), Vector3(0.12 * sin(t * 0.6), 0, -1)]      # a crab goes sideways
	if _env("WALK", "") == "1": var w := t * 0.28 + i * PI; return [Vector3(cos(w) * 0.12, y, sin(w) * 0.12), Vector3(-sin(w), 0, cos(w))]
	if _env("MATE", "") != "": return [Vector3(0.02 * i, y, float(_env("FIRST", "-0.055")) + float(_env("APART", "0.16")) * i), Vector3(0, 0, -1)]      # one behind the other, at one scale
	return [Vector3(0.0 + 0.10 * i, y, 0.06 * i), Vector3(0, 0, -1).rotated(Vector3.UP, 0.7 * i)]
func _process(_d: float) -> bool:
	var dt := 1.0 / 30.0; t += dt
	if idle:
		var f := _env("LIVE", ""); if not FileAccess.file_exists(f): OS.delay_msec(100); return false
		OS.delay_msec(100); for l in FileAccess.get_file_as_string(f).split("\n", false): var kv := l.split("=", true, 1); OS.set_environment(kv[0], kv[1])
		DirAccess.remove_absolute(f)
		if _env("QUIT", "") == "1": quit(); return true
		var of := "res://assets/creatures/%s/%s" % [_env("KIND", "harlequin_shrimp"), _env("WHO", "")]
		for p in ["res://fish/shell.gdshader", "res://fish/shell_hair.gdshader", of + "body.glb", of + "body_LOD1.glb", of + "body_LOD2.glb"]: ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		cams = _env("CAMS", "side").split(","); frames = int(_env("FRAMES", "0")); ci = -1; n = 0; wait = 3; idle = false; _cast()
	for i in a.size(): if _env("MOOD", "calm") != "calm": a[i].feel(_env("MOOD", "calm"), 1.0, cam.global_position)
	for i in a.size(): var p := _place(i); a[i].pose(p[0], p[1], Vector3.UP, dt)
	if wait > 0: wait -= 1; return false
	if frames > 0 and ci == 0:
		root.get_texture().get_image().save_jpg("%s/f_%03d.jpg" % [_env("OUT", "user://"), n], 0.93); n += 1
		if n >= frames: return _done()
		return false
	if ci >= 0: root.get_texture().get_image().save_png("%s/%s%s.png" % [_env("OUT", "user://"), cams[ci], _env("TAG", "")]); print("SHOT ", cams[ci], " ", Time.get_ticks_msec() / 1000)
	ci += 1
	if ci >= cams.size(): return _done()
	wait = int(_env("WAIT", "24")); var v: Array = AT[cams[ci]]; var c := Vector3(0, y + float(_env("MID", "0.045")), 0.0) if cams[ci] not in ["face", "close"] else Vector3(0, y + float(_env("FACE_Y", "0.05")), float(_env("FACE_Z", "-0.028"))); var way: Vector3 = v[0]; cam.look_at_from_position(c + way.normalized() * float(v[1]) * float(_env("NEAR", "1")), c, Vector3.UP); wr.set_fov(26.0); wr.apply(cam.global_position.y); return false
func _done() -> bool:
	FileAccess.open(_env("OUT", "user://") + "/done", FileAccess.WRITE).store_string("ok"); print("DONE ", _env("OUT", ""))
	if _env("LIVE", "") == "": quit(); return true
	idle = true; return false

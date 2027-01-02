## Shell on soft 0.1.0: a crab or shrimp (fish/shell_animal.gd) seated on a soft animal (adapters/godot/soft_life.gd) in the game's own water on plain sand: where it sits, how it stands, how the arms give way.
## KIND=porcelain_crab WHO=folder  SOFT=anemone_magnifica SIZE=1.0   SEAT=degrees round (0 = toward +z),degrees up from level as seen from the animal's middle   SHUT=seconds a hand has lain on the anemone   FACE=degrees its look is turned from straight out
## CAMS=q,front,side,top,her,wide   OUT=dir   NEAR=1   ACT=what it does first   NEARBY=1: she is where the camera is   RUSH=n: she rushes at it from the n-th step on   FRAMES=n: a run of n pictures of the first camera, 1/15 s apart   LIVE=file: stays open and takes orders, KEY=value lines, as tools/shell_shot.gd
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/shell_on_soft.gd
extends SceneTree
const AT := {"key": [48.0, -5.0, 1.10], "q": [40.0, 28.0, 0.42], "front": [0.0, 14.0, 0.40], "side": [82.0, 12.0, 0.42], "top": [10.0, 70.0, 0.42], "her": [18.0, 24.0, 0.95], "wide": [24.0, 16.0, 1.9], "face": [22.0, 16.0, 0.26]}      # degrees round from its look, degrees up, metres off
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var wr: WorldRoot; var cam: Camera3D; var life: SoftLife; var a: Node3D; var n := 0; var frames := int(_env("FRAMES", "0")); var cams := _env("CAMS", "q,her").split(","); var ci := -1; var wait := 3; var t := 40.0; var idle := false; var y := 0.0

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "960"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.02; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); y = -float(_env("DEPTH", "3.0"))
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	var s := MeshInstance3D.new(); var b := PlaneMesh.new(); b.size = Vector2(120, 120); s.mesh = b; s.material_override = m; s.position.y = y; root.add_child(s)
	life = SoftLife.new(); root.add_child(life); life.time_fn = func(): return t
	life.add(_env("SOFT", "anemone_magnifica"), Transform3D(Basis.from_scale(Vector3.ONE * float(_env("SIZE", "1"))), Vector3(0, y, 0)))
	var ws := WaterSway.new(); ws.flow = wr.water.flow; ws.time_fn = func(): return t
	root.add_child(ws)
	KeptShade.take.call_deferred(root)      # (its sun shadows are the kept ones, as in the garden)

class Host extends Node3D:
	var soft: SoftLife; var movers = preload("res://adapters/godot/leaf_movers.gd").new()
var host := Host.new(); var seat: SoftPerch; var plug: Node3D
func _cast() -> void:      # (the game's own plug, blockout/blockout_perch.gd, with the camera for her eyes)
	if plug != null: plug.free(); host.movers.parts_fn.clear()
	host.soft = life; life.movers = host.movers; var at := _env("SEAT", "45,22").split_floats(","); plug = load("res://blockout/blockout_perch.gd").new(); plug.setup([{"animal": _env("KIND", "porcelain_crab"), "round": at[0], "rise": at[1], "turned": float(_env("FACE", "0")), "seed": int(_env("SEED", "1"))}], host, _env("WHO", "")); root.add_child(plug)
	seat = plug.ones[0].seat; a = plug.ones[0].body; if _env("LODM", "") != "": a.lod_m = [float(_env("LODM", "")), 2.6]
	if plug.ones[0].mind != null and _env("ACT", "") != "": plug.ones[0].mind._next(_env("ACT", ""))
	print("PERCH %d of %d feet hold an arm, %.1f mm over the skin, nearest arm %.1f mm off" % [seat.held, a.legs.size(), seat.high * 1000.0, seat.clear * 1000.0]); _tick(0.0)
	if _env("SHUT", "") == "": return
	life.touch_fn = func() -> Array: return [[seat.at, seat.at + Vector3.UP * 0.1, 0.05]]
	for i in int(60.0 * float(_env("SHUT", "0"))): _tick(1.0 / 60.0)      # (a hand has lain on it for so many seconds)

func _tick(dt: float) -> void:
	var rush := _env("RUSH", "") != "" and n > int(_env("RUSH", "0")); plug._eye = cam.global_position if rush or _env("NEARBY", "") == "1" else Vector3(0, 1e3, 0); plug._eye = seat.at + (cam.global_position - seat.at).limit_length(0.9) if rush else plug._eye
	a.eye_at = func() -> Vector3: return cam.global_position      # (it is seen from close by all the same)
	plug.live(plug.ones[0], dt, 3.0 if rush else 0.0); host.movers.tick(); host.movers.frame(dt, 1.0, cam.global_position, [], AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)); life.tick(dt)

func _process(_d: float) -> bool:
	var dt := 1.0 / 30.0; t += dt
	if idle:
		var f := _env("LIVE", ""); if not FileAccess.file_exists(f): OS.delay_msec(100); return false
		OS.delay_msec(100); for l in FileAccess.get_file_as_string(f).split("\n", false): var kv := l.split("=", true, 1); OS.set_environment(kv[0], kv[1])
		DirAccess.remove_absolute(f); if _env("QUIT", "") == "1": quit(); return true
		for p in ["res://adapters/godot/soft_perch.gd"]: ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
		cams = _env("CAMS", "q").split(","); ci = -1; wait = 3; n = 0; frames = int(_env("FRAMES", "0")); idle = false; _cast()
	if a == null: _cast()
	if frames > 0 and ci == 0: _tick(dt); t += dt      # (two steps for a picture of a run)
	_tick(dt)
	if wait > 0: wait -= 1; return false
	if frames > 0 and ci == 0:
		n += 1; root.get_texture().get_image().save_jpg("%s/f%s_%03d.jpg" % [_env("OUT", "user://"), _env("TAG", ""), n], 0.93)
		if n < frames: return false
		cams = PackedStringArray([])
	elif ci >= 0: root.get_texture().get_image().save_png("%s/%s%s.png" % [_env("OUT", "user://"), cams[ci], _env("TAG", "")]); print("SHOT ", cams[ci], " ", Time.get_ticks_msec() / 1000)
	ci += 1
	if ci >= cams.size():
		print("DONE ", _env("TAG", "")); if _env("LIVE", "") == "": quit(); return true
		idle = true; return false
	wait = int(_env("WAIT", "24")); var v: Array = AT[cams[ci]]; var c: Vector3 = seat.at + seat.moved + seat.up * 0.02; var flat := Vector3(0, 0, 1) if cams[ci] == "key" else Vector3(seat.look.x, 0, seat.look.z).normalized(); var way := flat.rotated(Vector3.UP, deg_to_rad(v[0])); way = way * cos(deg_to_rad(v[1])) + Vector3.UP * sin(deg_to_rad(v[1]))
	cam.look_at_from_position(c + way * float(v[2]) * float(_env("NEAR", "1")), c, Vector3.UP); wr.set_fov(26.0 if cams[ci] != "wide" else 34.0); wr.apply(cam.global_position.y); return false

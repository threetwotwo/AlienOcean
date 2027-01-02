## Soft shot 0.1.0: the soft life (adapters/godot/soft_life.gd) in the game's own water on plain sand, a picture per camera or a run of frames.
## Loads in about a minute in the cloud, so shape, light and motion are judged here before a level.
## CAMS=cup_garden (the key frame's pixels at 3.2 m),cup_mid,cup_side,foot,all,near,arm,cup,cup_off,under,far   OUT=dir   W HH   FRAMES=n (a run of n frames of the first camera, 1/15 s apart)   TOUCH=1: a hand (grey ball) comes into the
## great anemone; it gives way and folds in   DEPTH=metres of water   HOURS=clock
## SHOW=kind,kind,..: these in a row, 36 cm apart, instead of the usual party (cams row, row_near, row_top)
## FRESH=dir: the bodies read from there (soft_life.py's OUT), not the imported ones   SHUT=0..1: folded in so far   CAMS for one animal alone (SHOW=kind): film,above,close,level,her
## LIVE=file: stays open and takes orders, KEY=value lines (QUIT=1 ends it); skin and bodies are read anew each time, so a round takes seconds
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/soft_shot.gd
extends SceneTree
const Fresh := preload("res://tools/soft_fresh.gd")

const AT := {"film": [Vector3(0.0, 0.22, 1.42), Vector3(0.0, 0.16, 0.0), 30.0], "above": [Vector3(0.42, 0.66, 0.78), Vector3(0.0, 0.18, 0.0), 36.0], "close": [Vector3(0.13, 0.40, 0.50), Vector3(0.02, 0.26, 0.04), 34.0], "level": [Vector3(0.30, 0.27, 0.52), Vector3(0.0, 0.24, 0.0), 34.0], "her": [Vector3(0.6, 0.75, 2.0), Vector3(0.0, 0.15, 0.0), 34.0], "d2": [Vector3(0.0, 0.5, 2.05), Vector3(0.0, 0.2, 0.0), 23.0], "d3": [Vector3(0.0, 0.7, 2.9), Vector3(0.0, 0.2, 0.0), 16.5], "d5": [Vector3(0.0, 1.0, 4.4), Vector3(0.0, 0.2, 0.0), 11.0], "d8": [Vector3(0.0, 1.9, 8.3), Vector3(0.0, 0.2, 0.0), 5.8], "d10": [Vector3(0.0, 2.3, 10.0), Vector3(0.0, 0.2, 0.0), 4.8],
	"row": [Vector3(0.0, 0.42, 1.30), Vector3(0.0, 0.10, 0.0), 45.0], "row_near": [Vector3(0.0, 0.26, 0.45), Vector3(0.0, 0.10, 0.0), 60.0], "row_top": [Vector3(0.0, 1.1, 0.5), Vector3(0.0, 0.05, 0.0), 45.0], "foot": [Vector3(-0.38, 0.20, 0.80), Vector3(-0.50, 0.12, 0.0), 40.0], "all": [Vector3(0.05, 0.62, 1.75), Vector3(0.05, 0.10, 0.0), 52.0], "near": [Vector3(-0.45, 0.42, 0.85), Vector3(-0.50, 0.17, 0.0), 50.0], "arm": [Vector3(-0.30, 0.30, 0.42), Vector3(-0.46, 0.20, 0.05), 48.0], "cup": [Vector3(0.25, 0.42, 0.95), Vector3(0.55, 0.16, -0.12), 34.0], "cup_garden": [Vector3(0.45, 0.62, 3.05), Vector3(0.55, 0.17, -0.12), 22.9], "cup_mid": [Vector3(0.45, 0.95, 5.0), Vector3(0.55, 0.17, -0.12), 22.9], "cup_side": [Vector3(1.25, 0.24, 1.75), Vector3(0.55, 0.15, -0.12), 22.9], "cup_off": [Vector3(0.75, 0.25, 3.3), Vector3(0.55, 0.15, -0.12), 18.0], "under": [Vector3(-0.62, 0.07, 0.75), Vector3(-0.50, 0.13, 0.0), 45.0], "far": [Vector3(0.6, 1.0, 6.5), Vector3(0.0, 0.1, 0.0), 40.0]}
const SET := [["anemone_magnifica", Vector3(-0.50, 0, 0), 1.0, 0.0], ["anemone_long", Vector3(0.10, 0, 0.18), 1.0, 0.2], ["leather_toadstool", Vector3(0.55, 0, -0.12), 1.05, 0.0], ["pulse_xenia", Vector3(0.62, 0, 0.42), 1.1, 0.0], ["pulse_xenia", Vector3(0.86, 0, 0.30), 0.8, 0.3], ["sun_coral", Vector3(-0.12, 0, 0.62), 1.0, 0.0], ["sun_coral", Vector3(0.20, 0, 0.74), 0.7, 0.3], ["anemone_magnifica", Vector3(-1.05, 0, -0.75), 1.3, -0.5], ["leather_toadstool", Vector3(0.10, 0, -0.75), 1.5, 0.4]]

class Ball extends RefCounted:      # one body with the fields SoftLife reads of LeafMovers
	var a := PackedVector4Array(); var b := PackedVector4Array(); var c := PackedVector4Array(); var bound := Vector4(0, -1e6, 0, 0); var count := 0
	func at(p: Vector3, r: float) -> void:
		a.resize(64); b.resize(64); c.resize(64); a[0] = Vector4(p.x, p.y, p.z, r); b[0] = Vector4(p.x + 0.2, p.y + 0.12, p.z + 0.1, r); c[0] = Vector4(0, 0, 1, 0.15); bound = Vector4(p.x, p.y, p.z, 0.5); count = 1

var wr: WorldRoot
var cam: Camera3D
var life: SoftLife
var ball := Ball.new()
var hand: MeshInstance3D
var cams := _env("CAMS", "all").split(",")
var frames := int(_env("FRAMES", "0"))
var ci := -1
var wait := 3
var n := 0
var t := 40.0

static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var floor_y := -float(_env("DEPTH", "3.0"))
	var pl := PlaneMesh.new(); pl.size = Vector2(120, 120); var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader")
	m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	var s := MeshInstance3D.new(); s.mesh = pl; s.material_override = m; s.position.y = floor_y; root.add_child(s)
	life = SoftLife.new(); life.position.y = floor_y; root.add_child(life); life.time_fn = func(): return t
	var show := Array(_env("SHOW", "").split(",", false)); var row := SET if show.is_empty() else range(show.size()).map(func(i): return [show[i], Vector3((i - (show.size() - 1) * 0.5) * 0.36, 0, 0), 1.0, 0.0])      # SHOW=kind,kind: these in a row instead
	_rows = row; _place()
	KeptShade.take.call_deferred(root)
	var ws := WaterSway.new(); ws.flow = wr.water.flow; ws.time_fn = func(): return t; root.add_child(ws)
	hand = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.045; sp.height = 0.09; hand.mesh = sp; hand.material_override = m; hand.visible = _env("TOUCH", "") == "1"; root.add_child(hand)
	life.touch_fn = func(): return [[hand.global_position - life.global_position, hand.global_position - life.global_position, 0.045]] if hand.visible and hand.global_position.distance_to(life.global_position + Vector3(-0.5, 0.15, 0)) < 0.24 else []

var _rows: Array; var idle := false
func _place() -> void:      # (their shadows too are named to the kept shade, as in a place)
	if _env("FRESH", "") != "":
		for c in life.get_children(): c.free()
		life.animals.clear(); life._by.clear(); life._folded.clear(); SoftLife._mats.clear(); SoftLife._meshes.clear();
		for q in _rows:
			if SoftLife._mats.has(q[0]): continue
			Fresh.read(q[0], _env("FRESH", ""))
	for q in _rows: life.add(q[0], Transform3D(Basis(Vector3.UP, q[1].x * 7.0).scaled(Vector3.ONE * q[2]), q[1]), q[3])
	for o in life.animals: o.shut = float(_env("SHUT", "0")); o.was = o.shut; o.wait = 1e6 if o.shut > 0.0 else 0.0

func _process(d: float) -> bool:
	t += d
	if idle:
		var f := _env("LIVE", ""); OS.delay_msec(100); if not FileAccess.file_exists(f): return false
		OS.delay_msec(100); for l in FileAccess.get_file_as_string(f).split("\n", false): var kv := l.split("=", true, 1); OS.set_environment(kv[0], kv[1])
		DirAccess.remove_absolute(f); if _env("QUIT", "") == "1": quit(); return true
		cams = _env("CAMS", "film").split(","); ci = -1; wait = 3; idle = false; _place(); KeptShade.take(root)
	if hand.visible:
		var k := clampf((n - 12) / 24.0, 0.0, 1.0) - clampf((n - 50) / 20.0, 0.0, 1.0); hand.global_position = life.global_position + Vector3(-0.05, 0.42, 0.30).lerp(Vector3(-0.42, 0.24, 0.10), k * k * (3.0 - 2.0 * k)); ball.at(hand.global_position, 0.045); life.movers = ball
	life.tick(d)
	if wait > 0: wait -= 1; return false
	if frames > 0 and ci == 0:
		root.get_texture().get_image().save_jpg("%s/soft_%03d.jpg" % [_env("OUT", "user://"), n], 0.93); n += 1
		if n >= frames: quit(); return true
		return false
	if ci >= 0: root.get_texture().get_image().save_png("%s/soft_%s%s.png" % [_env("OUT", "user://"), cams[ci], _env("TAG", "")]); print("SOFT ", cams[ci], " ", Time.get_ticks_msec() / 1000)
	ci += 1
	if ci >= cams.size():
		print("DONE ", _env("TAG", "")); if _env("LIVE", "") == "": quit(); return true
		idle = true; return false
	wait = int(_env("WAIT", "48"))
	var a: Array = AT[cams[ci]]; cam.look_at_from_position(life.global_position + a[0], life.global_position + a[1], Vector3.UP); wr.set_fov(a[2]); wr.apply(cam.global_position.y)
	return false

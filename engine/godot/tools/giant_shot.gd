## Giant shot 0.1.0: the whale and the manta (fish/giant_swimmer.gd) in the game's own water over plain sand, a picture per camera.
## Loads in about a minute in the cloud, so the skin and its motion are judged here before a big level.
## SP=humpback|manta   CAMS=side,below,front,far,belly,back   OUT=dir   W=960 HH=540   T=seconds into the swim   GREY=1 = today's stand-in beside it
## DEPTH=metres of water   HOURS=clock
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/giant_shot.gd
extends SceneTree

const AT := {"side": [Vector3(1.0, 0.05, 0.10), 58.0], "below": [Vector3(0.45, -0.38, -0.80), 66.0], "front": [Vector3(0.35, 0.12, -1.05), 60.0], "far": [Vector3(3.0, 0.1, 1.2), 40.0], "belly": [Vector3(0.18, -0.62, -0.42), 72.0], "back": [Vector3(0.22, 0.55, 0.50), 70.0]}      # where the eye stands, in lengths (spans for the manta)

var wr: WorldRoot
var cam: Camera3D
var g: Node3D
var cams := _env("CAMS", "side,below").split(",")
var ci := -1
var wait := 3

static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sp := _env("SP", "humpback")
	g = (load("res://blockout/blockout_rider.gd") if _env("GREY", "") == "1" else load("res://fish/giant_swimmer.gd")).new()
	g.species = sp; g.paused = true; g.t = float(_env("T", "2.0")); g.origin = Vector3(0, float(_env("UP", "-5.0")), 0); root.add_child(g)
	var pl := PlaneMesh.new(); pl.size = Vector2(300, 300)
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader")
	m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	var s := MeshInstance3D.new(); s.mesh = pl; s.material_override = m; s.position.y = float(_env("FLOOR", "-16")); root.add_child(s)

func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if ci >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [_env("OUT", "user://"), _env("SP", "humpback"), cams[ci], _env("TAG", "")]); print("GIANT ", cams[ci], " ", Time.get_ticks_msec() / 1000)
	ci += 1
	if ci >= cams.size(): quit(); return true
	wait = 48
	var a: Array = AT[cams[ci]]; var size: float = g.LENGTH if g.species == "humpback" else float(g.prof.span)
	cam.look_at_from_position(g.global_position + a[0] * size, g.global_position, Vector3.UP); wr.set_fov(a[1]); wr.apply(cam.global_position.y)
	return false

## Coherence shots 0.1.0 (thread "Raise the visual bar to coherence", 12 Dec 2026): the five scene cameras of plans/look/COHERENCE.md
## rendered through the game itself (GameRoot, the key-frame place, the girl, two trevally schools), each as three aligned frames:
##   <view>.png        the game frame (the game camera with its underwater view, WorldRoot light, post)
##   <view>_mask.png   class mask: every mesh drawn flat in its class colour (CLASSES below), background black (water/sky)
##   <view>_depth.png  view distance, grey = metres / DEPTH_M (linear, written as exact sRGB bytes)
## The game is paused while a view is shot, so the three frames line up pixel for pixel. Read by tests/look_check.py coherence (LC4).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 --script res://tools/coherence_shots.gd -- \
##        <pieces_dir> <worldtex_dir> <dress_pieces_dir> <out_dir> [w h]
## Env: AO_HOUR (default 10.5), AO_COH_SWIM (seconds the girl swims before the shots, default 6), AO_COH_SETTLE (frames per view
##      before saving, default 24: SDFGI and TAA settle), AO_COH_VIEWS (comma list, default all), AO_COH_FAULT=flatgirl|warmrock
##      (planted faults for LC4: the girl drawn unshaded white; the rocks lit by their own warm unshaded colour).
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const DEPTH_M := 64.0
# class -> [sRGB colour (bytes), path patterns]. First match wins. Order matters (rubble before coral).
const CLASSES := [
	["girl", Color8(0, 255, 255), ["ActorRig"]],
	["fish", Color8(255, 0, 255), ["@school"]],
	["shell", Color8(255, 128, 0), ["ShellBeds"]],
	["grass", Color8(255, 255, 0), ["seagrass", "Grass"]],
	["rock", Color8(0, 255, 0), ["SB_Bommie", "SB_Skirt", "rubble", "Rock", "Wall"]],
	["coral", Color8(0, 0, 255), ["kf_", "LG_boulder", "LG_brain", "LG_finger", "LG_staghorn", "LG_table", "colony", "Coral"]],
	["sand", Color8(255, 0, 0), ["LG_floor", "ReefSeabed", "Terrain", "terrain", "Seabed", "floor"]],
]
const HIDE := ["UnderwaterView", "Motes", "Bubbles", "_shadow", "SeaSurface", "GodRay"]

var g: GameRoot
var out := ""
var dc: DressCell
var views := []            # [name, kind, a, b, vfov]
var vi := -1
var stage := ""
var wait := 0
var settle := 24
var swim := 6.0
var saved := {}            # node -> material_override
var hidden := []
var cam_env_saved = null
var cam_comp_saved = null
var school_ids := {}
var fault := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[3]; DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(int(a[4]) if a.size() > 4 else 960, int(a[5]) if a.size() > 5 else 540)
	settle = int(OS.get_environment("AO_COH_SETTLE")) if OS.get_environment("AO_COH_SETTLE") != "" else 24
	swim = float(OS.get_environment("AO_COH_SWIM")) if OS.get_environment("AO_COH_SWIM") != "" else 6.0
	fault = OS.get_environment("AO_COH_FAULT")
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	var manifest := "res://world_dress/lagoon_keyframe.json"
	dc = DressCell.new(); dc.setup(manifest, a[2])
	var lane_a := dc.to_world([0.5, -1.5, 1.0])
	g = GameRoot.new()
	g.pieces_dir = a[0]; g.worldtex_dir = a[1]; g.dress_manifest = manifest; g.dress_pieces = a[2]
	g.start_hour = float(OS.get_environment("AO_HOUR")) if OS.get_environment("AO_HOUR") != "" else 10.5
	g.spawn_feet = lane_a + Vector3(0, -0.2, 0)
	g.schools = [{"species": "trevally", "home": dc.to_world([-1.4, 4.2, 1.6]), "seed": 3},
		{"species": "trevally", "home": dc.to_world([-4.0, 9.5, 2.2]), "seed": 5}]
	g.input_source = _input
	root.add_child.call_deferred(g)
	g.ready.connect(_on_ready)

func _on_ready() -> void:
	var lane_b := dc.to_world([-5.2, 7.4, 1.0]); var lane_a := dc.to_world([0.5, -1.5, 1.0])
	var d := lane_b - lane_a; d.y = 0.0; d = d.normalized()
	g.cam.yaw = atan2(-d.x, -d.z); g.cam.pitch = -0.12
	await physics_frame; await physics_frame
	print("DRESS ", g.seat_dress())
	var m: Dictionary = g._dress.manifest
	var want := OS.get_environment("AO_COH_VIEWS").split(",", false)
	var all := [["girl", "game", null, null, 0.0]]
	for cn in ["key", "gate", "wide"]:
		var c: Dictionary = m.cams[cn]
		all.append([cn, "fixed", g._dress.on_sand(c.at), g._dress.on_sand(c.look), float(c.vfov)])
	all.append(["school", "fixed", g._dress.on_sand([0.9, 0.4, 1.0]), dc.to_world([-1.4, 4.2, 1.6]), 50.0])
	for v in all:
		if want.is_empty() or v[0] in want: views.append(v)
	stage = "swim"

func _input(t: float):
	var k = Packet.new()
	if t < swim: k.move = Vector2(0, 0.5)
	return k

func _process(_d: float) -> bool:
	if stage == "" or g == null or not g.ready_done: return false
	match stage:
		"swim":
			if g.clock.t >= swim:
				for s in g.school_nodes:
					for x in s.find_children("*", "GeometryInstance3D", true, false): school_ids[x] = true
					if s is GeometryInstance3D: school_ids[s] = true
				paused = true
				_next_view()
		"beauty", "mask", "depth":
			wait -= 1
			if wait == 0:
				RenderingServer.frame_post_draw.connect(_save.bind(views[vi][0], stage), CONNECT_ONE_SHOT)
			elif wait < -2:
				_advance()
	return false

func _next_view() -> void:
	vi += 1
	if vi >= views.size():
		print("COHERENCE SHOTS ", views.size(), " views -> ", out)
		quit(0); return
	var v: Array = views[vi]
	if v[1] == "fixed":
		var cam: Camera3D = g.cam
		cam.global_position = v[2]
		cam.look_at(v[3], Vector3.UP)
		cam.fov = v[4]
	_start("beauty", settle)

func _start(s: String, frames: int) -> void:
	stage = s; wait = frames
	if s == "beauty" and fault != "": _plant_fault()
	if s == "mask" or s == "depth": _override(s)

func _advance() -> void:
	if stage == "beauty": _restore(); _start("mask", 3)
	elif stage == "mask": _restore(); _start("depth", 3)
	else: _restore(); _next_view()

func _save(view: String, s: String) -> void:
	var name := view + ("" if s == "beauty" else "_" + s) + ".png"
	root.get_texture().get_image().save_png(out.path_join(name))
	print("SHOT ", name)

func _class_of(n: Node) -> int:
	if school_ids.has(n): return 1
	var p := str(n.get_path())
	for i in CLASSES.size():
		for pat in CLASSES[i][2]:
			if pat != "@school" and p.contains(pat): return i
	return -1

static func _lin(c: Color) -> Color:
	return c.srgb_to_linear()

func _flat(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;\nuniform vec3 c;\nvoid fragment(){ ALBEDO = c; }\n"
	var m := ShaderMaterial.new(); m.shader = sh
	var l := _lin(col); m.set_shader_parameter("c", Vector3(l.r, l.g, l.b))
	return m

var _depth_mat: ShaderMaterial = null
func _depth() -> ShaderMaterial:
	if _depth_mat == null:
		var sh := Shader.new()
		# grey byte = d / DEPTH_M exactly: write the linear value whose sRGB encoding is that byte
		sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;\nvoid fragment(){ float v = clamp(length(VERTEX) / %.1f, 0.0, 1.0); float l = v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4); ALBEDO = vec3(l); }\n" % DEPTH_M
		_depth_mat = ShaderMaterial.new(); _depth_mat.shader = sh
	return _depth_mat

func _override(s: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	cam_env_saved = g.cam.environment; cam_comp_saved = g.cam.compositor
	g.cam.environment = env; g.cam.compositor = Compositor.new()
	root.use_taa = false
	var mats := {}
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		var p := str(x.get_path())
		var hide := false
		for h in HIDE: if p.contains(h): hide = true
		if hide:
			if x.visible: hidden.append(x); x.visible = false
			continue
		saved[x] = x.material_override
		if s == "depth": x.material_override = _depth()
		else:
			var ci := _class_of(x)
			var col: Color = Color8(128, 128, 128) if ci < 0 else CLASSES[ci][1]
			if ci < 0 and vi == 0 and s == "mask": print("UNCLASSIFIED ", p, " [", x.get_class(), "]")
			if not mats.has(col): mats[col] = _flat(col)
			x.material_override = mats[col]

func _restore() -> void:
	for x in saved: if is_instance_valid(x): x.material_override = saved[x]
	saved.clear()
	for x in hidden: if is_instance_valid(x): x.visible = true
	hidden.clear()
	if cam_env_saved != null or cam_comp_saved != null or stage != "beauty":
		g.cam.environment = cam_env_saved; g.cam.compositor = cam_comp_saved
		cam_env_saved = null; cam_comp_saved = null

func _plant_fault() -> void:
	# planted faults (look_check.py coherence must FAIL on these): a stand-in lit by its own rig, not the scene's light
	var want := "girl" if fault == "flatgirl" else "rock"
	var col := Color(0.97, 0.97, 0.97) if fault == "flatgirl" else Color(0.85, 0.55, 0.30)
	var m := _flat(col)
	for x in root.find_children("*", "GeometryInstance3D", true, false):
		var ci := _class_of(x)
		if ci >= 0 and CLASSES[ci][0] == want:
			saved[x] = x.material_override; x.material_override = m

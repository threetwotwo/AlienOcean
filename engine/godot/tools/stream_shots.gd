## Stream shots 0.1.0 (open world streaming thread, 4 Dec 2026): pictures of the streamed 4 x 4 km open world (GameRoot world =
## "island") for the 0.12.0 page. For each shot the girl (the streaming viewer) is moved to a place, the streamer settles, and a
## camera of our own frames the view; the tier view tints LIVE green, FAR amber, HORIZON blue.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan \
##        --script res://tools/stream_shots.gd -- <out_dir> [w h [before]]   ("before": the old reef-ring world, top + 3/4 views)
extends SceneTree

var g: GameRoot
var cam: Camera3D
var out := "user://stream_shots"
var shots := []
var si := -1
var wait := 0
var settled := 0
var before := false
var above := false                 # "above": in-game drone views over the island, real sea, sky and light (Gary 4 Dec)
var game_shader := {}
const MAP := preload("res://tools/stream_map.gdshader")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	var w := int(a[1]) if a.size() > 2 else 1280
	var h := int(a[2]) if a.size() > 2 else 720
	before = a.size() > 3 and a[3] == "before"
	above = a.size() > 3 and a[3] == "above"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(w, h)
	g = GameRoot.new()
	g.world = "" if before else "island"
	g.use_camera = false
	g.bubbles_on = false
	g.with_mannequin = false
	g.spawn_feet = Vector3(24.0, 1.2, 22.0)
	g.ready.connect(_setup)
	root.add_child(g)
	process_frame.connect(_tick)

var map_env := Environment.new()
var map_attr := CameraAttributesPractical.new()
var game_attr: CameraAttributes
var game_env: Environment

func _setup() -> void:
	map_env.background_mode = Environment.BG_COLOR; map_env.background_color = Color(0.05, 0.07, 0.12)
	map_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam = Camera3D.new(); cam.near = 0.1; cam.fov = 60.0
	g.add_child(cam); cam.current = true
	g.world_root.attach_camera(cam)
	game_attr = cam.attributes; game_env = cam.environment
	if before:
		shots = [["0_before_top", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), false, false],
			["0_before_threequarter_above", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), false, false]]
		_next(); return
	var wh: WorldHeight = g.world_height
	if OS.get_environment("AO_NODEPTH") == "1": RenderingServer.global_shader_parameter_set("water_depth_rect", Vector4.ZERO)   # A/B: water without the world depth map
	if above:
		var sy := wh.surface_y
		var lag := Vector3(24, sy - 1.0, 22)
		shots = [
			["a1_lagoon_30m", lag, Vector3(60, sy + 30, 90), Vector3(0, sy - 3, -40), false, true],
			["a2_reef_edge_120m", lag, Vector3(-260, sy + 120, -260), Vector3(-120, sy - 10, -120), false, true],
			["a3_atoll_400m", lag, Vector3(500, sy + 400, 500), Vector3(0, sy - 20, 0), false, true],
			["a4_straight_down_250m", lag, Vector3(-40, sy + 250, -60), Vector3(-40.5, sy, -60.5), false, true],
			["a5_atoll_1200m", lag, Vector3(0, sy + 1200, 700), Vector3(0, sy, -50), false, true],
		]
		_next(); return
	var s := wh.surface_y
	# a reef-wall spot: walk out from the lagoon to where the ground first falls past 18 m deep
	var wall := Vector3.ZERO
	for r in range(150, 900, 4):
		var d := s - wh.y_at(-r * 0.7, -r * 0.7)
		if d > 18.0: wall = Vector3(-r * 0.7, 0.0, -r * 0.7); break
	var wy := wh.y_at(wall.x, wall.z)
	# in-water views: the camera 5 m over the ground, looking 25 m along the slope (fog distance 65 m)
	var gv := func(x: float, z: float, dx: float, dz: float, up: float = 5.0) -> Array:
		var c := Vector3(x, wh.y_at(x, z) + up, z)
		var l := Vector3(x + dx, wh.y_at(x + dx, z + dz) + 1.0, z + dz)
		return [c, l]
	var slope := func(dir: Vector2, depth: float) -> Vector2:     # first spot out along dir where the ground is depth m down
		for r in range(100, 1500, 2):
			if s - wh.y_at(dir.x * r, dir.y * r) > depth: return dir * r
		return dir * 1500.0
	var e40: Vector2 = slope.call(Vector2(1, 0), 40.0)
	var n40: Vector2 = slope.call(Vector2(0, -1), 40.0)
	var v3: Array = gv.call(e40.x + 15.0, e40.y, -25.0, 0.0)
	var v6: Array = gv.call(wall.x - 6.0, wall.z - 6.0, 18.0, 18.0, 4.0)
	var v7: Array = gv.call(wall.x - 20.0, wall.z - 20.0, 14.0, 14.0, 2.0)
	var v8: Array = gv.call(n40.x, n40.y - 15.0, 0.0, 25.0)
	v7[1] = Vector3(wall.x, s - 2.0, wall.z)   # from low on the slope, up toward the reef crest and the surface
	shots = [
		# name, girl (viewer) place, camera, look at, tiers tinted, sea drawn (map shots: no sea, relief-map shader)
		["1_top_tiers", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), true, false],
		["2_top_relief", Vector3(24, 1.2, 22), Vector3(0, 1400, 500), Vector3(0, 0, -60), false, false],
		["3_slope_east_40m", v3[0], v3[0], v3[1], false, true],
		["4_threequarter_above", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), false, false],
		["5_threequarter_above_tiers", Vector3(24, 1.2, 22), Vector3(420, 260, 420), Vector3(0, -20, 0), true, false],
		["6_front_reef_wall", v6[0], v6[0], v6[1], false, true],
		["7_below_reef_wall", v7[0], v7[0], v7[1], false, true],
		["8_slope_north_40m", v8[0], v8[0], v8[1], false, true],
		["9_side_world_tiers", Vector3(1000, s - 1.0, 20), Vector3(2600, 300, 20), Vector3(0, -500, 20), true, false],
	]
	_next()

func _next() -> void:
	si += 1
	if si >= shots.size():
		print("SHOTS done -> ", out); quit(0); return
	var sh: Array = shots[si]
	var b = g.girl.body
	b.global_position = sh[1]; b.velocity = Vector3.ZERO
	b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
	cam.far = 4000.0 if sh[5] else 6000.0             # in water: the game camera's far plane (Camera3D default)
	cam.global_position = sh[2]
	cam.look_at(sh[3], Vector3.UP)
	# map shots (no sea): the relief-map shader with the same morph; in-water shots: the game's own seabed shader
	for t in (g.terrain.mats if g.terrain != null else {}):
		var m: ShaderMaterial = g.terrain.mats[t]
		if not game_shader.has(t): game_shader[t] = m.shader
		m.shader = game_shader[t] if sh[5] else MAP
		var tint := Vector3.ONE
		if sh[4]: tint = {"live": Vector3(0.45, 1.3, 0.45), "far": Vector3(1.4, 1.05, 0.35), "horizon": Vector3(0.4, 0.6, 1.5)}[t]
		m.set_shader_parameter("tier_tint", tint)
	g.mounts.set_mount("sea", sh[5])
	cam.environment = game_env if sh[5] else map_env  # map shots: a plain background, no haze, no exposure (unshaded relief)
	cam.attributes = game_attr if sh[5] else map_attr
	wait = 0; settled = 0

func _tick() -> void:
	if si < 0 or si >= shots.size(): return
	wait += 1
	if g.streamer == null or (g.streamer.pending.is_empty() and g.streamer.queue.is_empty()): settled += 1
	else: settled = 0
	if settled < 12 or wait < 20: return
	var p: String = out.path_join(shots[si][0] + ".png")
	root.get_texture().get_image().save_png(p)
	var nl := 0; var nf := 0
	for id in (g.streamer.nodes if g.streamer != null else {}):
		if id.ends_with("|live"): nl += 1
		else: nf += 1
	print("SHOT %s (live %d, far %d, after %d frames)" % [p, nl, nf, wait])
	_next()

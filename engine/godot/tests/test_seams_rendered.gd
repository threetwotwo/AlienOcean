## 0.12.0 open world streaming, S4 rendered (open world streaming thread, 4 Dec 2026; critique condition 1): the streamed ground
## as the GPU really draws it (the game's seabed shader with its vertex morph, the hole cuts written into the index buffers, the
## live / far / horizon meshes), looked at from a camera over the eye with the water and the sky left out (a magenta background).
## A pixel of background with ground above it in the same column is light through the ground: a crack, a T-junction pinhole or
## a missing node. Counted every frame through teleport fills (the loader's fill hold), while moving at 25 m/s, and in 8 headings
## at rest, at 5 places (lagoon, reef wall, 1 km east, 1.55 km north, 2 km out to the south-west).
## Pass: 0 such pixels in every frame. Planted fault (-- --fault nomorph): morph bands off: tier edges crack and it must FAIL.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan \
##        --script res://tests/test_seams_rendered.gd [-- --fault nomorph]
extends SceneTree

var g: GameRoot
var cam: Camera3D
var fault := ""
# kept 450 m inside the world's edge: past +-2048 m there is no ground at all (the edge is a known open item: PLAN.md "Later"),
# and a camera near it sees under the world, which is not a seam
var places := [Vector2(24, 22), Vector2(-150, -150), Vector2(1000, 20), Vector2(20, -1550), Vector2(-1400, 1400)]
var pi := -1
var phase := ""
var f := 0
var heading := 0
var holes_total := 0
var worst := {"n": 0, "where": ""}
var frames := 0
var surface := 4.0
var by := {}        # "phase place" -> pixels
var by_worst := {}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--fault": fault = a[i + 1]
	var res := 480
	for i in a.size(): if a[i] == "--width": res = int(a[i + 1])
	root.size = Vector2i(res, res * 9 / 16)
	DisplayServer.window_set_size(root.size)
	g = GameRoot.new()
	g.world = "island"; g.use_camera = false; g.bubbles_on = false; g.with_mannequin = false
	g.spawn_feet = Vector3(24.0, 1.2, 22.0)
	g.ready.connect(_setup)
	root.add_child(g)
	process_frame.connect(_tick)

func _setup() -> void:
	if g.terrain == null: print("FAIL no streamed world (run tools/fetch_assets.py)"); quit(1); return
	surface = g.world_height.surface_y
	cam = Camera3D.new(); cam.near = 0.5; cam.far = 6000.0; cam.fov = 70.0
	g.add_child(cam); cam.current = true
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(1, 0, 1)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env; cam.attributes = CameraAttributesPractical.new()
	g.mounts.set_mount("sea", false)
	if fault == "nomorph":
		for t in g.terrain.mats: g.terrain.mats[t].set_shader_parameter("morph_band", Vector2.ZERO)
	_next_place()

func _girl_to(p: Vector2) -> void:
	var b = g.girl.body
	b.global_position = Vector3(p.x, surface - 1.0, p.y); b.velocity = Vector3.ZERO
	b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false

func _next_place() -> void:
	pi += 1
	if pi >= places.size(): _finish(); return
	_girl_to(places[pi]); phase = "fill"; f = 0; heading = 0

func _aim(h: float) -> void:
	## over the eye (the girl), above the water, looking down across the live ring into far and horizon
	var e: Vector3 = g.girl.body.global_position
	cam.global_position = Vector3(e.x, surface + 45.0, e.z)
	var d := Vector3(cos(h), 0.0, sin(h))
	cam.look_at(cam.global_position + d * 100.0 + Vector3(0, -55.0, 0), Vector3.UP)

func _tick() -> void:
	if pi < 0 or pi >= places.size(): return
	frames += 1
	f += 1
	match phase:
		"fill":                            # every frame after the teleport until the loader is idle
			_aim(0.6)
			if f > 2: _count("fill %d f%d" % [pi, f])
			if f > 30 and g.streamer.pending.is_empty() and g.streamer.queue.is_empty() and g.streamer.hidden.is_empty():
				phase = "turn"; f = 0
		"turn":                            # 8 headings at rest
			_aim(heading * TAU / 8.0)
			if f % 3 == 0:
				_count("turn %d h%d" % [pi, heading]); heading += 1
				if heading >= 8: phase = "move"; f = 0
		"move":                            # 25 m/s for 3 s (60 frames at 20 m a frame-second: 1.25 m a frame)
			var b = g.girl.body
			var dir := Vector2(-places[pi].x, -places[pi].y).normalized() if places[pi].length() > 500.0 else Vector2(1, 0)
			b.global_position += Vector3(dir.x, 0.0, dir.y) * 1.25; b.velocity = Vector3.ZERO
			_aim(atan2(dir.y, dir.x))
			if f > 1: _count("move %d f%d" % [pi, f])
			if f >= 60: _next_place()

func _count(where: String) -> void:
	var img := root.get_texture().get_image()
	var w := img.get_width(); var h := img.get_height()
	var n := 0
	for x in w:
		var ground := false
		for y in h:
			var c := img.get_pixel(x, y)
			var bg := c.r > 0.8 and c.g < 0.15 and c.b > 0.8
			if not bg: ground = true
			elif ground: n += 1
	holes_total += n
	var key := where.get_slice(" ", 0) + " " + where.get_slice(" ", 1)
	by[key] = by.get(key, 0) + n
	if n > by_worst.get(key, 0):
		by_worst[key] = n; img.save_png("user://seam_%s.png" % key.replace(" ", "_"))
	if n > worst.n: worst = {"n": n, "where": where}
	if n > 0 and holes_total - n == 0:
		img.save_png("user://seam_hole_first.png")
		print("HOLE first at %s: %d px (saved user://seam_hole_first.png)" % [where, n])

func _finish() -> void:
	var ok := holes_total == 0
	for k in by: if by[k] > 0: print("   %s: %d px (worst frame %d, user://seam_%s.png)" % [k, by[k], by_worst[k], k.replace(" ", "_")])
	print("S4R %s  light through the ground: %d px over %d frames at %d places; worst frame %d px (%s)" % ["PASS" if ok else "FAIL", holes_total, frames, places.size(), worst.n, worst.where])
	print("RESULT %s%s" % ["PASS" if ok else "FAIL", (" (fault " + fault + ")") if fault != "" else ""])
	g.streamer.drain()
	quit(0 if ok else 1)

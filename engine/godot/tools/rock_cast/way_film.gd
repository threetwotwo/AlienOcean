extends SceneTree
## Way film 0.1.0 (rock cast, 27 Dec 2026): she swims a level's way from end to end through the game's own input, seen through the game's own camera. Shows what leads her: a still cannot.
## Run: GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 (12: half the pictures, half the time) --script res://tools/rock_cast/way_film.gd -- --record sandboxes/calm_garden/profile.json --way out --out DIR [--size W H] [--hide "v8_head_cast*,v8_head_ledge*"] [--from m] [--secs s]
## Writes DIR/f_0000.jpg and so on, from her first stroke to the last point of the way. --path "[[x,y,z],...]" swims a way of your own in place of the level's. --skip N does not draw the first N pictures (to look at one moment). --hide leaves nodes out by name, for the picture before.
const KitPlay := preload("res://adapters/godot/kit_play.gd")
const Packet := preload("res://core/m01_input/input_packet.gd")
const Y0 := LagoonWaterField.SURFACE_Y
var a := {"--record": "", "--way": "out", "--out": "/tmp/way", "--hide": "", "--from": "0", "--secs": "60", "--path": "", "--skip": "0"}
var size_ := Vector2i(960, 540); var m: Node; var g: Node; var way := PackedVector3Array(); var long := PackedFloat32Array([0.0]); var turn_ := Vector2.ZERO; var n := 0; var saved := 0; var her := 0.0
const SETTLE := 30      # frames before the first picture: the light builds up

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	root.size = size_; Engine.physics_ticks_per_second = 60; Engine.max_physics_steps_per_frame = 8; DirAccess.make_dir_recursive_absolute(a["--out"])
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; g.input_source = _pad; root.add_child.call_deferred(m)
	var pts: Array = g.kit_level.ways[a["--way"]] if a["--path"] == "" else JSON.parse_string(a["--path"])
	for q: Array in pts: way.append(Vector3(q[0], q[2] + Y0, -q[1])); if way.size() > 1: long.append(long[-1] + way[-1].distance_to(way[-2]))
	her = float(a["--from"])

func _at(s: float) -> Vector3:
	for k in range(1, way.size()): if s <= long[k]: return way[k - 1].lerp(way[k], (s - long[k - 1]) / (long[k] - long[k - 1]))
	return way[-1]

func _pad(_t: float):      # her eyes rest on the way a few strokes ahead, turned as a thumb turns them
	var inp = Packet.new()
	if m.kit == null or not g.ready_done or n < SETTLE: return inp
	var c: Vector3 = g.girl.centre()
	while her < long[-1] and _at(her).distance_to(c) < 7.0: her += 0.1
	var d := _at(her) - c; var e := Vector2(wrapf(atan2(-d.x, -d.z) - g.cam.yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - g.cam.pitch)
	turn_ = turn_.lerp((e * 2.0).limit_length(1.2), 0.08); inp.look = turn_ / maxf(0.2, m.kit.cam_core.look_scale()) * Vector2(-1, 1); inp.move = Vector2(0, 1.0); return inp

func _process(d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if root.size != size_: root.size = size_      # the game's start sets its own window size
	if n == 0:
		var b = g.girl.body; var to := _at(her + 7.0) - _at(her); b.global_position = _at(her); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		b.motor.swimmer.yaw = atan2(-to.x, -to.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.core = g.cam.core.get_script().new(); g.cam.yaw = b.motor.swimmer.yaw; g.cam.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		for k: String in String(a["--hide"]).split(",", false): for q: Node in root.find_children(k, "", true, false): if q.get("visible") == true: q.visible = false
	n += 1
	var draw := n < SETTLE or n - SETTLE >= int(a["--skip"]); RenderingServer.render_loop_enabled = draw
	if n >= SETTLE and not draw: saved += 1
	elif n >= SETTLE: RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
	return n > SETTLE and (g.girl.centre().distance_to(way[-1]) < 3.0 or saved * d > float(a["--secs"]))

func _save() -> void:
	root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [a["--out"], saved], 0.92); 
	print("EYE %d x %.1f room %.2f her %.2f all %.2f veil %.3f film %.2f roof %.3f under %s exp %.6f ev100 %.3f meter %.2f sees %.4f sky %.2f" % [saved, g.cam.global_position.x, WorldRoot.of_level("ev", 0.0), WorldRoot.of_level("ev", 0.0) + g.world_root._lag, g.world_root._bias0 + g.world_root._adapt, g.world_root.agx_fx.veil, g.world_root.agx_fx.film, g.world_root.roof_light, g.world_root._under0, g.world_root.exposure, g.world_root.cam_attr.exposure_multiplier, g.world_root._meter_ev, g.world_root.meter_sees, g.world_root.sky_seen]); saved += 1

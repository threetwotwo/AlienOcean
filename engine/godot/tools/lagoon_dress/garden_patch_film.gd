## Garden patch film 0.1.0 (thread "Make the grass react to her", 1 Jan 2027): a corner of a place (a sandbox profile, thinned by hand to what stands near), with the real girl swimming a way, for a first
## look at grass planted there: AO_GRASS_GARDEN=<file of grow_kinds.py --patch>. The whole garden with pictures does not fit this machine.
## AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/lagoon_dress/garden_patch_film.gd -- orders.json
## orders: {"profile": res path, "way": [[x, y, z], ...], "pace": .45, "shots": [{"out": folder, "from": s, "to": s, "every": ticks, "fov": 50, "eye": "hers" | {"at": [x,y,z], "to": [x,y,z]}}]}      game metres
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var m: KitPlay; var o := {}; var n := 0; var k := 0; var eye: Camera3D; var left := 0; var turn_ := Vector2.ZERO; var ready_ := false
func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func _initialize() -> void:
	Engine.physics_ticks_per_second = 60; o = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); root.size = Vector2i(960, 540); _start.call_deferred()
func _start() -> void:
	m = KitPlay.new(); m.g = KitPlay.make_game(o.profile); m.g.input_source = _pad; root.add_child(m)
	for i in 8: await physics_frame
	for c in m.ui.get_children(): if c is CanvasItem or c is CanvasLayer: c.visible = false
	var g := m.g; eye = Camera3D.new(); eye.near = 0.05; eye.far = 400.0; root.add_child(eye); eye.attributes = g.cam.attributes; eye.environment = g.cam.environment; eye.cull_mask = g.cam.cull_mask
	var q := PhysicsRayQueryParameters3D.create(_v(o.way[1]) + Vector3(0, 3, 0), _v(o.way[1]) - Vector3(0, 12, 0)); print("F ready ", Time.get_ticks_msec() / 1000, " she ", g.girl.centre(), " ground ", g.get_world_3d().direct_space_state.intersect_ray(q).get("position"), " ", g.grass.stats); ready_ = true
func _pad(_t: float):
	var inp = Packet.new(); if not ready_ or k >= o.way.size(): return inp
	var c: Vector3 = m.g.girl.centre()
	while k < o.way.size() - 1 and c.distance_to(_v(o.way[k])) < 1.2: k += 1
	var d := _v(o.way[k]) - c; var e := Vector2(wrapf(atan2(-d.x, -d.z) - m.g.cam.yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - m.g.cam.pitch)
	turn_ = turn_.lerp((e * 2.0).limit_length(1.2), 0.08); inp.look = turn_ * Vector2(-1, 1); inp.move = Vector2(0, float(o.get("pace", 0.45))); return inp
func _physics_process(_d: float) -> bool:
	if not ready_: return false
	n += 1; var t := n / 60.0; var want := {}; left = 0
	for s: Dictionary in o.shots:
		if t <= float(s.to): left += 1
		if t >= float(s.from) and t <= float(s.to) and n % int(s.every) == 0: want = s
	RenderingServer.render_loop_enabled = not want.is_empty() or n < 4      # only what is kept is drawn (needs --fixed-fps)
	if not want.is_empty(): _shot.call_deferred(want, n)
	return left == 0 and n > 10
func _shot(s: Dictionary, at: int) -> void:
	DirAccess.make_dir_recursive_absolute(s.out)
	if s.eye is String: m.g.cam.make_current()
	else: eye.fov = s.fov; eye.look_at_from_position(_v(s.eye.at), _v(s.eye.to)); eye.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [s.out, at], 0.93); print("F ", at, " she ", m.g.girl.centre())

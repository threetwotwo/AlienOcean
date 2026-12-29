## One fish going about its day on the small stage, in the game's own light and at its own size (fish movement thread, 28 Dec 2026): tools/fish_gaits.gd shows the movement alone in a bare tank, this shows it
## as it will be seen. A camera swims beside the fish, both eased, and swims round it when it shows its tail for long (ROUND, 1/s; 0 = it stays on the side it starts on). All stage.gd and fish_eats.gd settings hold (STAGE=sand = bare rolling sand, up in a minute;
## STAGE=key R=13 REEF=1 = the lagoon's corner). AO_GAIT=0 = as before 28 Dec.
##   GOES="boxfish:1@0,0,0.3~0.5|16|3.6|1;cowfish:..."   species:how many@place~how far they roam | seconds | how many lengths wide | seed [| how long it is, m (else as its export says)]
##   FRAMES=dir   dir/N_species/f0000.jpg at FPS (24) a second, and `done`
## Run: GALLIVM_PERF=no_aos_sampling STAGE=sand GOES=... FRAMES=/tmp/x xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 -s res://tools/fish_goes.gd
extends "res://tools/fish_eats.gd"

func _run() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); RenderingServer.render_loop_enabled = false      # (needs --fixed-fps; no GPU particles here)
	var all := _env("GOES").split(";", false)
	if _env("STAGE") == "sand": _sand()
	else:
		await _place(_env("STAGE", "key")); _as_drawn(root); var spots: Array[Vector3] = []
		for q in all: spots.append(_spot(q.get_slice("|", 0)))
		_reef(spots)
	await physics_frame; await physics_frame
	var k := 0
	for q in all: await _go(k, q.split("|")); k += 1
	OS.kill(OS.get_process_id())      # (as in fish_eats.gd: quit() at times never comes back after a film)

func _go(k: int, q: PackedStringArray) -> void:
	var w := q[0]; var s := FishSchool.new(); s.species_id = w.get_slice(":", 0); s.count = int(w.get_slice(":", 1).get_slice("@", 0)); s.seed_ = int(q[3]) * 101
	s.home = _spot(w); s.home_radius_m = float(w.get_slice("~", 1)); s.curious = 0.0; s.water_y = wr.water.water_y; s.current = wr.water.current; s.threaded = false; s.near_px = 60.0; s.lod_px = Vector2(20, 10); s.process_mode = Node.PROCESS_MODE_DISABLED
	if q.size() > 4: s.body_m = float(q[4])
	root.add_child(s); SeaFloorMap.mark_mover(s); await physics_frame; await physics_frame
	var bl: float = s.sim.bl; var fps := float(_env("FPS", "24")); var dt := 1.0 / fps; var fov := 30.0; var far: float = 0.5 * float(q[2]) * bl / (tan(deg_to_rad(fov * 0.5)) * 16.0 / 9.0); cam.near = minf(0.02, 0.2 * far)
	var dir := _env("FRAMES").path_join("%d_%s" % [k, s.species_id]); DirAccess.make_dir_recursive_absolute(dir)
	var off := Vector3(0, 0.26, 1).normalized() * far; if _env("FROM") != "": var a := _env("FROM").split_floats(","); off = Vector3(sin(deg_to_rad(a[0])) * cos(deg_to_rad(a[1])), sin(deg_to_rad(a[1])), cos(deg_to_rad(a[0])) * cos(deg_to_rad(a[1]))) * far
	var see := func(aim: Vector3) -> void: cam.look_at_from_position(aim + off, aim, Vector3.UP); wr.cam_attr.frustum_near = cam.near; wr.set_fov(fov); wr.apply(cam.global_position.y)
	see.call(s.home); for f in int(2.0 * fps): s.advance(dt); see.call(s._cur[0])      # (where it is, not where it was last drawn: that one stood lengths away, and the camera set off after it)
	var aim: Vector3 = s._prev[0].lerp(s._cur[0], s._at_alpha); var last := aim; var pan := Vector3.ZERO; RenderingServer.render_loop_enabled = true
	for f in range(-12, int(float(q[1]) * fps)):
		s.advance(dt); var p: Vector3 = s._prev[0].lerp(s._cur[0], s._at_alpha)
		off = _beside(off, s._xf[0].basis.x, dt)
		pan = pan.lerp((p - last) / dt, 1.0 - exp(-dt * 1.5)); last = p; aim += pan * dt; aim = aim.lerp(p, 1.0 - exp(-dt * 2.2)); see.call(aim)
		await RenderingServer.frame_post_draw
		if f >= 0: root.get_texture().get_image().save_jpg(dir.path_join("f%04d.jpg" % f), 0.93)
	RenderingServer.render_loop_enabled = false; FileAccess.open(dir.path_join("done"), FileAccess.WRITE).store_string("ok"); s.queue_free(); await physics_frame

## A camera that wants the fish's face or flank: between 30 and 105 degrees off its nose it stays where it is, else it swims round, slowly, the shorter way.
func _beside(off: Vector3, nose: Vector3, dt: float) -> Vector3:
	var to := Vector2(off.x, off.z).angle_to(Vector2(nose.x, nose.z)); var over := maxf(absf(to) - deg_to_rad(105), 0.0) - maxf(deg_to_rad(30) - absf(to), 0.0)
	return off.rotated(Vector3.UP, -signf(to) * over * (1.0 - exp(-dt * float(_env("ROUND", "0.7")))))

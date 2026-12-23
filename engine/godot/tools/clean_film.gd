extends "res://tools/coherence_shots.gd"
## Clean film 0.1.0 (23 Dec 2026, thread "Make the moving picture clean"): what the smoothing and the enlarging do to a MOVING picture, at the
## real window size. One load, many settings, the same metres swum with each. For every setting in AO_CLEAN:
##   swim   the world is held and the lens swims AO_CLEAN_STEPS steps (30 a second, 0.8 m/s, turning 8 degrees a second); the last 4 are saved.
##          The last pose is the same for all, so <name>_swim_3.png can be laid over the true picture.
##   still  the lens stands: 6 frames in a row. What changes between them is shimmer.
##   run    the lens stands and the world runs (fish, sea, grass): the last 4 of AO_CLEAN_STEPS frames.
## and once truth.png: the last pose at full size, no enlarging, TAA settled for AO_CLEAN_TRUTH frames (0 = none).
## AO_CLEAN="name=mode:scale[:still0],..."  mode fsr1 | fsr2 | metalfx | none; still0 = the reef sends its picks as before 23 Dec
## Run as coherence_shots.gd (same arguments and settings), with --script res://tools/clean_film.gd --fixed-fps 30, AO_COH_ROAM_KEEP=key.
## Measured by tools/clean_measure.py.

const MODES := {"fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2, "metalfx": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "none": Viewport.SCALING_3D_MODE_BILINEAR}
var steps := int(OS.get_environment("AO_CLEAN_STEPS")) if OS.get_environment("AO_CLEAN_STEPS") != "" else 16
var log_ := {}
var from := Transform3D.IDENTITY

func _next_view() -> void:
	stage = ""; _all()

func _pose(i: int) -> void:      # step i of the swim; the last one is the view itself
	var back := float(steps - 1 - i) / 30.0
	var b := from.basis.rotated(Vector3.UP, deg_to_rad(8.0 * back))
	g.cam.global_transform = Transform3D(b, from.origin + from.basis.z * 0.8 * back)

func _set_mode(mode: String, scale: float) -> void:
	root.scaling_3d_mode = MODES[mode]; root.scaling_3d_scale = scale
	root.use_taa = TestLevel.needs_taa(MODES[mode])
	lvl.mesh_detail()

func _world(on: bool) -> void:
	g.clock.paused = not on; Engine.time_scale = 1.0 if on else 0.0
	if g.sea is SeaSurface and (g.sea as SeaSurface).fft: (g.sea as SeaSurface).fft.hold = not on

func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))

func _all() -> void:
	var v: Array = views[0]
	g.mounts.set_mount("camera", false); g.girl.visible = false
	g.cam.fov = v[4]; g.world_root.set_fov(v[4]); g.cam.global_position = v[2]; g.cam.look_at(v[3], Vector3.UP)
	from = g.cam.global_transform
	_world(false)
	for i in settle: await process_frame
	for part in OS.get_environment("AO_CLEAN").split(",", false):
		var name_ := part.get_slice("=", 0); var f := part.get_slice("=", 1).split(":"); var t := Time.get_ticks_msec()
		_set_mode(f[0], float(f[1])); ReefCell.still = not "still0" in f
		for i in steps:
			_pose(i); await process_frame
			if i >= steps - 4: await _shot("%s_swim_%d" % [name_, i - steps + 4])
		for i in 8: await process_frame
		for i in 6: await process_frame; await _shot("%s_still_%d" % [name_, i])
		_world(true)
		for i in steps:
			await process_frame
			if i >= steps - 4: await _shot("%s_run_%d" % [name_, i - steps + 4])
		_world(false)
		log_[name_] = {"mode": f[0], "scale": float(f[1]), "size": [root.size.x, root.size.y], "still": ReefCell.still}
		print("CLEAN %s done in %.0f s" % [name_, (Time.get_ticks_msec() - t) / 1000.0])
		var jf := FileAccess.open(out.path_join("clean.json"), FileAccess.WRITE); jf.store_string(JSON.stringify(log_, " ")); jf.close()
	var n := int(OS.get_environment("AO_CLEAN_TRUTH")) if OS.get_environment("AO_CLEAN_TRUTH") != "" else 16
	if n > 0:
		_set_mode("none", 1.0)
		for i in n: _pose(steps - 1); await process_frame
		await _shot("truth")
	print("CLEAN FILM done -> ", out)
	quit(0)

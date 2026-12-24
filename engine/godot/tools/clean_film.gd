extends "res://tools/coherence_shots.gd"
## Clean film 0.2.0 (0.2.0: 60 steps, FSR 2 at 0.42 needs some 45 frames before its edges are whole; 23 Dec 2026, thread "Make the moving picture clean"): what the smoothing and the enlarging do to a MOVING picture, at the
## real window size. One load, many settings, the same metres swum with each. For every setting in AO_CLEAN:
##   swim   the world is held and the lens swims AO_CLEAN_STEPS steps (30 a second, 0.8 m/s, turning 8 degrees a second); the last AO_CLEAN_KEEP (4) are saved.
##          The last pose is the same for all, so the last <name>_swim_*.png can be laid over the true picture.
##   still  the lens stands: 6 frames in a row. What changes between them is shimmer.
##   run    the lens stands and the world runs (fish, sea, grass): the last AO_CLEAN_KEEP of 24 frames.
## and once truth.png: the last pose at full size, no enlarging, TAA settled for AO_CLEAN_TRUTH frames (0 = none). AO_CLEAN_RUN=0 leaves the runs out.
## AO_CLEAN="name=mode:scale[:still0][:react1][:soft0.02][:smaa][:oldwater],..."  mode fsr1 | fsr2 | metalfx | none; still0 = the reef sends its picks as before 23 Dec; react1 = FSR 2 with the full reactive mask, as before 24 Dec; soft0.02 = the water overhead as a soft mirror, ripple 0.02; smaa = Godot's edge smoothing after it (FSR 2 leaves small steps on what moves fast)
## Run as coherence_shots.gd (same arguments and settings), with --script res://tools/clean_film.gd --fixed-fps 30, AO_CLEAN_VIEW=key; on a Mac tools/clean_film.sh does it all
## (full screen: the game's own size; Metal has the metalfx mode, the cloud does not).
## Measured by tools/clean_measure.py.

const MODES := {"fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2, "metalfx": Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "none": Viewport.SCALING_3D_MODE_BILINEAR}
var steps := int(OS.get_environment("AO_CLEAN_STEPS")) if OS.get_environment("AO_CLEAN_STEPS") != "" else 60
var keep := int(OS.get_environment("AO_CLEAN_KEEP")) if OS.get_environment("AO_CLEAN_KEEP") != "" else 4
var aa0 := Viewport.SCREEN_SPACE_AA_DISABLED
var ripple0 := WorldRoot.RIPPLE
var log_ := {}
var from := Transform3D.IDENTITY

func _wait_ready() -> void:      # the run-up at the size the game draws too (at full size it took the cloud 20 minutes)
	await super._wait_ready()
	_set_mode("fsr1", 0.42)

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

func _levers(f: PackedStringArray) -> void:
	ReefCell.still = not "still0" in f; AgxEffect.react = 1.0 if "react1" in f else 0.0
	var r := ripple0
	for w in f: if w.begins_with("soft"): r = float(w.substr(4))
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if "smaa" in f else aa0
	SeaFreshEffect.ON = not "oldwater" in f; if "oldwater" in f: r = -1.0
	WorldRoot.RIPPLE = r; SeaMirrorEffect.soft = r >= 0.0; RenderingServer.global_shader_parameter_set("water_ripple", r)

func _world(on: bool) -> void:
	g.clock.paused = not on; Engine.time_scale = 1.0 if on else 0.0
	if g.sea is SeaSurface and (g.sea as SeaSurface).fft: (g.sea as SeaSurface).fft.hold = not on

func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))

func _all() -> void:
	if OS.get_environment("AO_CLEAN_FULL") == "1":
		root.mode = Window.MODE_FULLSCREEN
		for i in 60: await process_frame
	out_size = root.size
	var name0 := OS.get_environment("AO_CLEAN_VIEW") if OS.get_environment("AO_CLEAN_VIEW") != "" else "key"
	var found := views.filter(func(w): return w[0] == name0 and w[1] == "fixed")
	if found.is_empty(): push_error("clean_film: no fixed view called " + name0); quit(1); return
	var v: Array = found[0]
	g.mounts.set_mount("camera", false); g.girl.visible = false
	g.cam.fov = v[4]; g.world_root.set_fov(v[4]); g.cam.global_position = v[2]; g.cam.look_at(v[3], Vector3.UP)
	from = g.cam.global_transform
	_world(false)
	_set_mode("fsr1", 0.42)      # settle at the size the game draws, not at full size
	for i in settle: await process_frame
	var parts := OS.get_environment("AO_CLEAN").split(",", false)
	for part in parts:      # first everything in the held world, so that all settings and the true picture show the same moment
		var name_ := part.get_slice("=", 0); var f := part.get_slice("=", 1).split(":")
		_set_mode(f[0], float(f[1])); _levers(f)
		for i in steps:
			_pose(i); await process_frame
			if i >= steps - keep: await _shot("%s_swim_%02d" % [name_, i - steps + keep])
		for i in 8: await process_frame
		for i in 6: await process_frame; await _shot("%s_still_%02d" % [name_, i])
		log_[name_] = {"mode": f[0], "scale": float(f[1]), "size": [root.size.x, root.size.y], "mode_used": root.scaling_3d_mode, "still": ReefCell.still}
		var jf := FileAccess.open(out.path_join("clean.json"), FileAccess.WRITE); jf.store_string(JSON.stringify(log_, " ")); jf.close()
		print("CLEAN %s swum" % name_)
	var n := int(OS.get_environment("AO_CLEAN_TRUTH")) if OS.get_environment("AO_CLEAN_TRUTH") != "" else 16
	if n > 0:
		_levers(PackedStringArray())
		_set_mode("none", 1.0)
		for i in n:
			_pose(steps - 1); await process_frame
		await _shot("truth")
	for part in (parts if OS.get_environment("AO_CLEAN_RUN") != "0" else PackedStringArray()):
		var name_ := part.get_slice("=", 0); var f := part.get_slice("=", 1).split(":")
		_set_mode(f[0], float(f[1])); _levers(f)
		_world(true)
		for i in 24:
			await process_frame
			if i >= 24 - keep: await _shot("%s_run_%02d" % [name_, i - 24 + keep])
		_world(false)
		print("CLEAN %s ran" % name_)
	print("CLEAN FILM done -> ", out)
	quit(0)

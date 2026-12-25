## Every level draws by the player's graphics preset (adapters/godot/graphics.gd), a place built from a record (KitPlay) like the lagoon: until 25 Dec 2026 such a place was
## drawn at every pixel of a Retina screen. The cloud's screen is not one, so AO_SCALE stands for it. Rendered:
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_graphics.gd [-- --fault]      (--fault: the place is put up without its preset, G1 must fail; --fault2: AO_QUALITY_LINES=0, G6 must fail)
extends SceneTree

func _initialize() -> void:
	OS.set_environment("AO_SCALE", "0.42"); OS.set_environment("AO_PRESET", "quality"); _run.call_deferred()

func _run() -> void:
	var m := KitPlay.new(); m.profile = "res://tests/data/plain_place.json"; root.add_child(m)
	while m.kit == null or not m.g.ready_done: await process_frame
	var ok := true
	if "--fault" in OS.get_cmdline_user_args(): root.scaling_3d_scale = 1.0; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var a := is_equal_approx(root.scaling_3d_scale, 0.42) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and not root.use_taa and absf(root.mesh_lod_threshold - 1.0 / 0.42) < 0.01
	ok = _say(a, "G1 a place in Quality: drawn at 0.42 of each side, FSR 2 with SMAA, meshes as fine as a drawn pixel (%.2f, mode %d)" % [root.scaling_3d_scale, root.scaling_3d_mode]) and ok
	ok = _say(m.g.world_root.light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and Engine.max_fps == 30, "G2 Quality: four shadow cascades, held at %d" % Engine.max_fps) and ok
	ok = _say(m.ui.graphics_get.is_valid() and m.ui.graphics_get.call() == "quality", "G3 the pause menu offers the preset") and ok
	Graphics.apply(root, m.g.world_root.light, "performance"); await process_frame      # (not through the menu, which would save it)
	ok = _say(root.content_scale_size.y == 1080 and m.g.world_root.light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and Engine.max_fps == 60, "G4 Performance: %s, two cascades, held at %d" % [root.content_scale_size, Engine.max_fps]) and ok
	var bush := _begins("kf_kit_bush.glb"); var fan := _begins("kf_fan_a.glb"); Graphics.apply(root, m.g.world_root.light, "quality"); var full := _begins("kf_kit_bush.glb")
	ok = _say(is_equal_approx(full, 10.0) and is_equal_approx(bush, 10.0 * Graphics.CORAL_DETAIL) and is_equal_approx(fan, 10.0), "G5 a coral's next level begins at %.1f m in Quality, %.1f in Performance, a sea fan's at %.1f in both" % [full, bush, fan]) and ok
	OS.set_environment("AO_SCALE", ""); OS.set_environment("AO_FINE_SCREEN", "1"); if "--fault2" in OS.get_cmdline_user_args(): OS.set_environment("AO_QUALITY_LINES", "0")
	root.size = Vector2i(2704, 1696); await process_frame; Graphics.apply(root, m.g.world_root.light, "quality")
	var drawn := root.content_scale_size.y * root.scaling_3d_scale
	ok = _say(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT and root.content_scale_size == Vector2i(2296, 1440) and absf(drawn - 0.42 * 1696.0) < 1.0 and absf(root.mesh_lod_threshold * root.scaling_3d_scale - 1.0) < 0.01, "G6 Quality on the Mac's screen (%s): %.0f lines drawn, enlarged to %s" % [root.size, drawn, root.content_scale_size]) and ok
	Graphics.apply(root, m.g.world_root.light, "performance"); Graphics.apply(root, m.g.world_root.light, "quality"); var back := root.content_scale_size.y * root.scaling_3d_scale
	root.size = Vector2i(1280, 800); await process_frame; Graphics.apply(root, m.g.world_root.light, "quality")
	ok = _say(is_equal_approx(back, drawn) and root.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED and is_equal_approx(root.scaling_3d_scale, 0.42), "G7 the same after Performance and back; a small window keeps its own size (%.2f of %s)" % [root.scaling_3d_scale, root.size]) and ok
	print("== GRAPHICS: ", "ALL GREEN" if ok else "RED"); quit(0 if ok else 1)

## Where the second level of a coral of 1 m begins in a place's reef, for the preset of now
func _begins(file: String) -> float:
	var c := ReefCell.new(); c.lens = 0.7536; var me := BoxMesh.new(); me.resource_name = file
	for l in 2: var mm := MultiMesh.new(); mm.mesh = me; c.draw_mm.append(mm); c.draw_win.append(Vector3(10.0 * l, 10.0 if l == 0 else 1e4, float(l))); c.draw_tsq.append(Vector2(1e6, 0.0 if l == 1 else 1e6)); c.draw_tier.append(l)
	c._shade_init(); var cam := Camera3D.new(); cam.fov = rad_to_deg(atan(c.lens)) * 2.0; root.add_child(cam); c._set_fpx(ReefCell.view_of(cam, 0.0)); var at: float = c._win[1].x
	cam.free(); c.free(); return at

func _say(good: bool, what: String) -> bool:
	print("PASS " if good else "FAIL ", what); return good

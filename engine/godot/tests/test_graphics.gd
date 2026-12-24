## Every level draws by the player's graphics preset (adapters/godot/graphics.gd), a place built from a record (KitPlay) like the lagoon: until 25 Dec 2026 such a place was
## drawn at every pixel of a Retina screen. The cloud's screen is not one, so AO_SCALE stands for it. Rendered:
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_graphics.gd [-- --fault]      (--fault: the place is put up without its preset, G1 must fail)
extends SceneTree

func _initialize() -> void:
	OS.set_environment("AO_SCALE", "0.42"); OS.set_environment("AO_PRESET", "quality"); _run.call_deferred()

func _run() -> void:
	var m := KitPlay.new(); m.profile = "res://sandboxes/grey_garden/profile.json"; root.add_child(m)
	while m.kit == null or not m.g.ready_done: await process_frame
	var ok := true
	if "--fault" in OS.get_cmdline_user_args(): root.scaling_3d_scale = 1.0; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var a := is_equal_approx(root.scaling_3d_scale, 0.42) and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and not root.use_taa and absf(root.mesh_lod_threshold - 1.0 / 0.42) < 0.01
	ok = _say(a, "G1 a place in Quality: drawn at 0.42 of each side, FSR 2 with SMAA, meshes as fine as a drawn pixel (%.2f, mode %d)" % [root.scaling_3d_scale, root.scaling_3d_mode]) and ok
	ok = _say(m.g.world_root.light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and Engine.max_fps == 30, "G2 Quality: four shadow cascades, held at %d" % Engine.max_fps) and ok
	ok = _say(m.ui.graphics_get.is_valid() and m.ui.graphics_get.call() == "quality", "G3 the pause menu offers the preset") and ok
	Graphics.apply(root, m.g.world_root.light, "performance"); await process_frame      # (not through the menu, which would save it)
	ok = _say(root.content_scale_size.y == 1080 and m.g.world_root.light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and Engine.max_fps == 60, "G4 Performance: %s, two cascades, held at %d" % [root.content_scale_size, Engine.max_fps]) and ok
	print("== GRAPHICS: ", "ALL GREEN" if ok else "RED"); quit(0 if ok else 1)

func _say(good: bool, what: String) -> bool:
	print("PASS " if good else "FAIL ", what); return good

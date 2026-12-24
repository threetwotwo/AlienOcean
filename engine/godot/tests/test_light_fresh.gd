## Moving sunlight under FSR 2 (look/light_fresh.glsl; clean picture thread, 24 Dec 2026). Sand under waves, drawn at the Mac's 0.42 and enlarged by FSR 2, against the same moment drawn in full:
##   L1 the sun's net runs: the sand comes nearer to the full picture than without the cure. (FSR 2 laid the ribbons over where they had been: hard, ragged patches)
##   L2 the net stands still: the cure keeps its hands off, the picture stays as calm from frame to frame as FSR 2 makes it by itself (a first try took the lens jitter for moving light)
##   L3 the rim is no darker than what lies beside it
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tests/test_light_fresh.gd [-- --fault]     --fault = the cure is off: L1 and L3 must fail (FSR 2 mixes black into the rim while things move)
extends SceneTree
const RUN := 40; const FULL := 0; const CURED := 1; const BARE := 2
var wr: WorldRoot; var cam: Camera3D; var bad := 0; var pics := {}

func _box(size: Vector3, at: Vector3, c: Vector3) -> void:
	var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = size; b.mesh = m; var p := ShaderMaterial.new(); p.shader = load("res://look/body_surface.gdshader"); b.material_override = p
	p.set_shader_parameter("masks_in_color", false); p.set_shader_parameter("tint", c); p.set_shader_parameter("roughness_base", 0.9); b.position = at; root.add_child(b)

func _initialize() -> void:
	root.size = Vector2i(768, 448)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var y := wr.water.level; cam.position = Vector3(0, y - 1.0, 0); cam.rotation_degrees = Vector3(-35, 0, 0)
	_box(Vector3(60, 0.2, 60), Vector3(0, y - 2.5, 0), Vector3(0.5, 0.44, 0.33)); _box(Vector3(0.5, 0.6, 0.5), Vector3(0.6, y - 2.1, -2.4), Vector3(0.05, 0.04, 0.04))
	_go.call_deferred()

## the picture after RUN frames, the waves running to second 600 or standing there
func _shot(how: int, runs: bool) -> PackedByteArray:
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if how == FULL else Viewport.SCALING_3D_MODE_FSR2; root.scaling_3d_scale = 1.0 if how == FULL else 0.42; root.use_taa = false
	LightFreshEffect.ON = how == CURED and not "--fault" in OS.get_cmdline_user_args()
	for i in RUN:
		wr._surface.fft.time_s = 600.0 + (float(i - RUN + 1) / 30.0 if runs else 0.0); await process_frame      # (the net is made of the sea's own waves)
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); pics.size_ = im.get_size(); pics.shake = 0.0
	if not runs:
		var last := im.get_data()
		for i in 6:
			await process_frame; await RenderingServer.frame_post_draw
			var j := root.get_texture().get_image(); j.convert(Image.FORMAT_RGB8); var d := j.get_data(); pics.shake += _off(last, d) / 6.0; last = d
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT").path_join("lf_%d_%s.png" % [how, "runs" if runs else "still"]))
	return im.get_data()

## mean difference inside the picture, 8 pixels from its rim
func _off(a: PackedByteArray, b: PackedByteArray) -> float:
	var s := 0; var n := 0; var z: Vector2i = pics.size_
	for y in range(8, z.y - 8, 2): for x in range(8, z.x - 8, 2):
		var i := (y * z.x + x) * 3 + 1; s += absi(a[i] - b[i]); n += 1
	return float(s) / n

## how much darker the picture's outermost pixels are than the full picture's
func _rim(a: PackedByteArray, b: PackedByteArray) -> float:
	var s := 0; var n := 0; var z: Vector2i = pics.size_
	for y in range(8, z.y - 8): for x: int in [0, 1, z.x - 2, z.x - 1]:
		var i := (y * z.x + x) * 3 + 1; s += b[i] - a[i]; n += 1
	return float(s) / n

func _say(id: String, yes: bool, what: String) -> void: print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

func _go() -> void:
	if RenderingServer.get_rendering_device() == null: print("light fresh: no Vulkan or Metal here: FAIL"); quit(1); return
	for i in 60: await process_frame
	wr._surface.fft.hold = true
	wr.apply(cam.position.y)
	var full := await _shot(FULL, true); var cured := await _shot(CURED, true); var bare := await _shot(BARE, true)
	var c := _off(cured, full); var b := _off(bare, full)
	_say("L1", c < 0.8 * b, "the net runs: %.2f of 255 off the full picture, without the cure %.2f (under .8 of it)" % [c, b])
	await _shot(CURED, false); var shake: float = pics.shake; await _shot(BARE, false); var shake0: float = pics.shake
	_say("L2", shake < shake0 + 0.05, "the net stands: the picture changes by %.3f a frame, without the cure %.3f (at most .05 more)" % [shake, shake0])
	_say("L3", _rim(cured, full) < 3.0, "the net runs: the rim is %.1f darker than in full (under 3), without the cure %.1f" % [_rim(cured, full), _rim(bare, full)])
	print("light fresh: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0)

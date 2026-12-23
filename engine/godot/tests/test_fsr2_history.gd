## FSR 2 may trust the frames before (24 Dec 2026, thread "Make the moving picture clean"). Godot hands FSR 2 the picture's alpha as its reactive
## mask, and our colour pass (AgxEffect) wrote 1 there: every pixel "new", nothing smoothed. Thin bars drawn at half size, the lens moving
## sideways: with the pass in place the picture must come as near to the true one (full size, 4 x MSAA) as without the pass.
## Planted fault: AO_FSR2_REACT=1 (as before) must FAIL.
## Run (needs a drawing driver): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_fsr2_history.gd
extends SceneTree
const PASS_AT := 1.1      # error with the pass / error without it
var cam: Camera3D

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	_go.call_deferred()

func _swum(n: int) -> PackedByteArray:      # the picture at the end of n small steps
	for i in n:
		cam.position.x = -0.01 * (n - 1 - i); await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_data()

static func _off(a: PackedByteArray, b: PackedByteArray) -> float:
	var s := 0
	for i in a.size(): s += absi(a[i] - b[i])
	return float(s) / a.size()

func _go() -> void:
	if RenderingServer.get_rendering_device() == null: print("FSR 2 history: no Vulkan or Metal here, FSR 2 can't be tested: FAIL"); quit(1); return
	cam = Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 0, 4); cam.make_current()
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.1, 0.4, 0.6)
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 120:
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.03, 1.0, 0.03)
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color.from_hsv(rng.randf(), 0.7, 0.9); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material = mat; m.mesh = b; root.add_child(m)
		m.position = Vector3(rng.randf_range(-3, 3), rng.randf_range(-1.7, 1.7), rng.randf_range(-1, 1)); m.rotation = Vector3(rng.randf(), rng.randf(), rng.randf() * 3.0)
	root.msaa_3d = Viewport.MSAA_4X
	var want := await _swum(6)
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2; root.scaling_3d_scale = 0.5
	var bare := _off(await _swum(40), want)
	var fx := AgxEffect.new(); fx.mode = 1      # the pass as it is, the colours left alone
	var c := Compositor.new(); c.compositor_effects = [fx]; we.compositor = c
	var ours := _off(await _swum(40), want)
	var ok := ours < bare * PASS_AT
	print("FSR 2 history: error %.2f of 255 with our colour pass, %.2f without it (limit x %.1f): %s" % [ours, bare, PASS_AT, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

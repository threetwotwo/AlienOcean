## Still corals stay still for the smoothing (23 Dec 2026, thread "Make the moving picture clean"). A reef pick packs the corals in view to the
## front of a MultiMesh, so slots change hands though no coral moves; Godot takes last frame's place by slot, and TAA then smears or drops the
## smoothing of every packed coral. 600 thin bars are packed anew every frame through ReefCell._send: the picture must stay the still one.
## And the rows go into the store the list has: a new store for every change, or one Godot was told of, is drawn as a moving thing, every corner worked out twice (adapters/godot/still_rows.gd, 28 Dec).
## Planted faults: AO_REEF_STILL=0 (sent as Godot takes it) and AO_STILL_ROWS=0 (a new store each time) must FAIL.
## Run (needs a drawing driver): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_still_corals.gd
extends SceneTree
const N := 600
const PASS_AT := 1.0      # of 255, mean over the picture; measured 0.6 with the cure, 4.6 without
var rows := PackedFloat32Array()

func _initialize() -> void:
	root.size = Vector2i(640, 360); root.use_taa = true
	_go.call_deferred()

func _go() -> void:
	var c := Camera3D.new(); root.add_child(c); c.position = Vector3(0, 0, 4); c.make_current()
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.1, 0.4, 0.6); root.add_child(e)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in N:
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf() * 3.0)); var p := Vector3(rng.randf_range(-3, 3), rng.randf_range(-1.7, 1.7), rng.randf_range(-2, 1))
		var col := Color.from_hsv(rng.randf(), 0.7, 0.9)
		rows.append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, col.r, col.g, col.b, 1.0])
	var bar := BoxMesh.new(); bar.size = Vector3(0.03, 0.5, 0.03)
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bar.material = mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = bar; mm.instance_count = N
	mm.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; root.add_child(mi)
	ReefCell._send(mm, rows); var store := RenderingServer.multimesh_get_buffer_rd_rid(mm.get_rid())
	for f in 40: await process_frame
	await RenderingServer.frame_post_draw
	var want := root.get_texture().get_image().get_data(); var worst := 0.0
	for f in 8:
		var k := ((f * 37 + 11) % N) * 16
		ReefCell._send(mm, rows.slice(k) + rows.slice(0, k)); mm.visible_instance_count = N
		await RenderingServer.frame_post_draw
		var got := root.get_texture().get_image().get_data(); var s := 0
		for i in range(0, got.size(), 7): s += absi(got[i] - want[i])
		worst = maxf(worst, s * 7.0 / got.size())
	var ok := worst < PASS_AT
	print("still corals: worst mean difference to the still picture %.2f of 255 (limit %.1f): %s" % [worst, PASS_AT, "PASS" if ok else "FAIL"])
	var same := store.is_valid() and RenderingServer.multimesh_get_buffer_rd_rid(mm.get_rid()) == store
	print("still corals: the list keeps its store: %s" % ("PASS" if same else "FAIL"))
	quit(0 if ok and same else 1)

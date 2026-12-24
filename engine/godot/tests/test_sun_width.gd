## How soft a still shadow's edge is: as soft as the sun is wide (WorldRoot.set_sun_width), no more.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sun_width.gd   (-- --fault: the full width handed to Godot, as until 24 Dec, must fail W1)
##   W1 a straight edge h above the floor under a sun a degrees wide: its soft edge is 2 h tan(a / 2) wide, within 25 %. (The light's run-up is 60 m here: Godot
##      widens the edge of a caster close to the shadow camera, which is another matter)
extends SceneTree

const CASES := [[5.0, 1.0], [10.0, 1.0], [10.0, 0.5]]   # degrees, m
var bad := 0

func _initialize() -> void: _go()
func _go() -> void:
	RenderingServer.directional_shadow_atlas_set_size(8192, true); RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	var vp := SubViewport.new(); vp.size = Vector2i(800, 200); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.rotation_degrees = Vector3(-89.9, 0, 0); sun.directional_shadow_max_distance = 8.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_pancake_size = 60.0; sun.light_intensity_lux = 1.0; sun.light_energy = 0.5; vp.add_child(sun)
	var m := StandardMaterial3D.new(); m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(20, 20); fl.material_override = m; vp.add_child(fl)
	var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); b.mesh.size = Vector3(4, 0.02, 8); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; vp.add_child(b)
	var cam := Camera3D.new(); vp.add_child(cam); cam.fov = rad_to_deg(2.0 * atan(0.25 / 3.0)); cam.look_at_from_position(Vector3(0, 3, 0), Vector3.ZERO, Vector3.FORWARD); cam.make_current()   # 2 m across the picture
	for c in CASES:
		WorldRoot.set_sun_width(sun, c[0])
		if "--fault" in OS.get_cmdline_user_args(): sun.light_angular_distance = c[0]
		b.position = Vector3(-2, c[1], 0)
		for k in 8: await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); var lin := []
		for x in 800:
			var s := 0.0
			for y in range(40, 160): s += im.get_pixel(x, y).srgb_to_linear().g
			lin.append(s / 120.0)
		var lo: float = lin[5]; var hi: float = lin[794]; var x0 := -1; var x1 := 0
		for x in 800:
			var f: float = (lin[x] - lo) / maxf(hi - lo, 1e-6)
			if x0 < 0 and f > 0.02: x0 = x
			if f < 0.98: x1 = x
		var got := (x1 - x0) * 2.0 / 800.0; var want: float = 2.0 * c[1] * tan(deg_to_rad(c[0]) * 0.5) * 0.91      # 2 to 98 % of a disc's edge = 0.91 of its width
		var ok: bool = hi > lo * 1.5 and absf(got / want - 1.0) < 0.25
		print("PASS " if ok else "FAIL ", "W1 a sun %.0f degrees wide, an edge %.1f m up: soft over %.3f m, should be %.3f" % [c[0], c[1], got, want]); if not ok: bad += 1
	quit(1 if bad else 0)

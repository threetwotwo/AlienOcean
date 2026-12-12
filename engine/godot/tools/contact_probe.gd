## Contact probe 0.1.0 (thread "Test the Godot 4.8 upgrade", 12 Dec 2026): sun-lit floor with small casters, some with cast_shadow OFF like our grass and shell beds.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/contact_probe.gd -- <out.png>   (A/B: a project override.cfg with
##      [rendering] lights_and_shadows/contact_shadow/enabled=true, Godot 4.8+). Reports nothing itself: diff the two PNGs.
extends SceneTree
func _box(pos: Vector3, size: Vector3, cast: bool, rot := 0.0) -> void:
	var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = size; mi.mesh = m
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.75, 0.72, 0.65); mat.roughness = 1.0; mi.material_override = mat
	mi.position = pos; mi.rotation.y = rot
	if not cast: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
func _initialize() -> void:
	root.size = Vector2i(960, 540)
	_run.call_deferred()
func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	_box(Vector3(0, -0.05, 0), Vector3(20, 0.1, 20), true)
	for i in 6:   # pebbles 4-8 cm, cast shadows
		_box(Vector3(-1.0 + i * 0.35, 0.03, 0.4), Vector3(0.06, 0.06, 0.06), true, i)
	for i in 6:   # shells: flat 6 cm, cast_shadow OFF
		_box(Vector3(-1.0 + i * 0.35, 0.01, -0.2), Vector3(0.07, 0.02, 0.05), false, i)
	for i in 8:   # grass blades: 1 cm x 25 cm, cast_shadow OFF
		_box(Vector3(-1.0 + i * 0.25, 0.125, -0.8), Vector3(0.01, 0.25, 0.03), false, i * 0.4)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_intensity_lux = 2.0; root.add_child(sun)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.3, 0.4, 0.5)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.4, 0.5, 0.6); env.ambient_light_energy = 0.15
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0.2, 1.1, 1.8); cam.look_at(Vector3(-0.1, 0.0, -0.2)); cam.current = true
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()

## Substrate probe 0.1.0 (sand audit thread, 5 Dec 2026): the ground material (look/ground_surface.gdshader) on three rock spheres that
## carry the substrate record in CUSTOM2 (x = hard, y = reef framework), lit by a plain sun: bare bedded rock (1, 0), half (0.5, 0.5),
## living reef framework (0, 1). Checks the mesh channel path the streamed atoll cells use (substrate_on = 1).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/substrate_probe.gd -- <worldtex dir> <out.png>
extends SceneTree

func _sphere(hard: float, frame: float) -> ArrayMesh:
	var s := SphereMesh.new(); s.radius = 2.0; s.height = 4.0; s.radial_segments = 96; s.rings = 48
	var a := s.get_mesh_arrays()
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var c := PackedFloat32Array(); c.resize(n * 4)
	for i in n: c[4 * i] = hard; c[4 * i + 1] = frame
	a[Mesh.ARRAY_CUSTOM2] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	return m

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1500, 600)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.25, 0.35, 0.45)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.5, 0.6, 0.7); env.environment.ambient_light_energy = 2000.0; env.environment.background_energy_multiplier = 2000.0; env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.light_intensity_lux = 40000.0; sun.rotation_degrees = Vector3(-50, -30, 0); root.add_child(sun)
	var mat := WorldTextures.make_material(args[0]); mat.set_shader_parameter("substrate_on", 1.0); mat.set_shader_parameter("glit", 0.0); mat.set_shader_parameter("share", 0.0)   # all rock: the sand share is the ground mesh's own (COLOR alpha)
	var i := 0
	for hf in [[1.0, 0.0], [0.5, 0.5], [0.0, 1.0]]:
		var mi := MeshInstance3D.new(); mi.mesh = _sphere(hf[0], hf[1]); mi.material_override = mat
		mi.position = Vector3((i - 1) * 4.6, 0, 0); root.add_child(mi); i += 1
	var cam := Camera3D.new(); var ca := CameraAttributesPhysical.new(); ca.auto_exposure_enabled = false; WorldRoot.no_dof(ca); cam.attributes = ca; cam.position = Vector3(0, 0.8, 8.5); cam.fov = 60; root.add_child(cam); cam.look_at(Vector3(0, 0, 0))
	for k in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	quit()

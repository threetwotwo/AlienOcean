extends SceneTree
const K := preload("res://adapters/godot/kept_shade.gd")
static var AOK := OS.get_environment("AOK") if OS.get_environment("AOK") != "" else ".7"
static var SH := "shader_type spatial; uniform sampler2D knob : filter_linear_mipmap, repeat_disable; uniform float on = 0.0; varying vec2 kuv;
void vertex(){ kuv = CUSTOM0.xy; }
void fragment(){ ALBEDO = COLOR.rgb; ROUGHNESS = .8; SPECULAR = .2;
 if (on > .5) { vec4 k = texture(knob, kuv); float open = (k.a - .1) / .9; vec2 t1 = dFdx(kuv), t2 = dFdy(kuv); vec3 T = (dFdx(VERTEX) * t2.y - dFdy(VERTEX) * t1.y) * sign(t1.x * t2.y - t2.x * t1.y); vec3 N = NORMAL; T = normalize(T - N * dot(N, T)); vec3 B = cross(N, T); vec2 q = k.rg * 2.0 - 1.0; NORMAL = normalize(T * q.x + B * q.y + N * sqrt(max(1.0 - dot(q, q), .02))); ALBEDO *= k.b * 2.0 * mix(1.0, open, AOK); } }"
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); root.size = Vector2i(640, 560); var KM = load("res://tools/coral_knobs/knob_map.gd")
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(.02, .1, .14); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(.5, .65, .8); env.environment.ambient_light_energy = .5; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 35, 0); sun.light_energy = 1.0; sun.light_intensity_lux = 3.2; env.environment.background_intensity = 1.0; sun.shadow_enabled = true; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = float(OS.get_environment("FOV")) if OS.get_environment("FOV") != "" else 40.0; root.add_child(cam); var d := float(a[2]); var mid := float(OS.get_environment("MID")) if OS.get_environment("MID") != "" else 1.0; cam.look_at_from_position(Vector3(0, mid + d * .45, d), Vector3(0, mid, 0)); cam.make_current()
	var fine: Mesh = KM.body(a[0]); var i := 0; var rows := [[fine, null]]
	for b in a.slice(3): var m: Mesh = load(b + ".res"); var im := Image.load_from_file(b + ".png"); im.generate_mipmaps(); rows.append([m, ImageTexture.create_from_image(im)])
	var shown := []
	for r in rows:
		var g := MeshInstance3D.new(); g.mesh = r[0]; var sm := ShaderMaterial.new(); sm.shader = Shader.new(); sm.shader.code = SH.replace("AOK", AOK); g.material_override = sm; if r[1]: sm.set_shader_parameter("knob", r[1]); sm.set_shader_parameter("on", 1.0)
		root.add_child(g); g.rotation_degrees.y = float(OS.get_environment("YAW")); g.visible = false; shown.append(g)
	var W := Image.create_empty(640 * shown.size(), 560, false, Image.FORMAT_RGB8)
	for q in shown.size():
		for w in shown.size(): shown[w].visible = w == q
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); W.blit_rect(im, Rect2i(0, 0, 640, 560), Vector2i(640 * q, 0))
	W.save_png(a[1]); print("VIEW done"); OS.kill(OS.get_process_id())

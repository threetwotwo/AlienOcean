## Every species' own movement, filmed and measured (fish movement thread, 28 Dec 2026; Gary: "Fish should be able to be identified by its movement alone"). One fish of the game's own school code
## (adapters/godot/school_node.gd) in a bare tank with a floor, painted plainly, without the world. wears=... puts every species' movement on ONE body in plain grey, so that nothing but the
## movement tells them apart. AO_GAIT=0 = as it was before 28 Dec.
##   film:    xvfb-run godot --path engine/godot --rendering-driver vulkan --resolution 960x540 --script res://tools/fish_gaits.gd -- OUT SPECIES[,SPECIES] [wears=acanthurus_triostegus_nemo] [grey] [secs=14] [seed=1] [wide=4.6] [count=1] [follow] [home=6]
##   measure: godot --headless --path engine/godot --script res://tests/test_gaits.gd   (what the picture shows as numbers)
## SPECIES: a school record's name (core/m31_school/school_species.json). Out: OUT/SPECIES/f0000.jpg ... at 24 pictures a second, OUT/SPECIES/done
extends SceneTree

const School := preload("res://adapters/godot/school_node.gd")
const DT := 1.0 / 24.0

var out := ""; var who: PackedStringArray; var o := {}; var school: Node3D; var tank: Node3D; var cam: Camera3D; var f := 0; var at := 0; var bl := 1.0; var plain: Shader; var aim := Vector3.ZERO; var pan := Vector3.ZERO; var last := Vector3.ZERO

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; who = a[1].split(",")
	for q in a.slice(2): o[q.get_slice("=", 0)] = q.get_slice("=", 1) if "=" in q else "1"
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); code = code.substr(0, code.find("\nvoid fragment()")).replace("render_mode ", "render_mode unshaded, ")
	var coat := "vec3(0.62)" if o.has("grey") else "texture(albedo_tex, UV).rgb"
	plain = Shader.new(); plain.code = code + "\nvoid fragment() { if (alpha_mode > 0 && texture(albedo_tex, UV).a < max(alpha_cut, 0.25)) discard; vec3 n = normalize(NORMAL), l = normalize((VIEW_MATRIX * vec4(-0.25, 0.85, 0.45, 0.0)).xyz); float d = dot(n, l); d = fan_on > 0.5 ? 0.25 + 0.6 * abs(d) : max(d, 0.0); ALBEDO = %s * (0.34 + 0.80 * d); }\n" % coat
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.20, 0.42, 0.56)
	cam = Camera3D.new(); cam.environment = env; cam.fov = 24.0; cam.near = 0.01; cam.far = 60.0; root.add_child.call_deferred(cam)

func _tank() -> void:
	var name_ := who[at]; school = School.new(); school.species_id = name_; school.wears = o.get("wears", ""); school.count = int(o.get("count", "1")); school.seed_ = int(o.get("seed", "1")) * 101 + absi(name_.hash()) % 97; school.threaded = false; school.near_px = 60.0; school.process_mode = Node.PROCESS_MODE_DISABLED
	tank = Node3D.new(); root.add_child(tank); school.home_radius_m = 0.0; root.add_child(school); bl = school.sim.bl; var low := -0.95 * bl
	school.sim.p.R_home = float(o.get("home", "6")); school.sim.p.depth_lo = 0.45; school.sim.p.depth_hi = 1.9; school.sim.p.surface_clear = 0.1
	for i in school.sim.N: school.sim.x[i] *= 0.3; school.sim.e[i] = Vector3(1.0 if (i + at) % 2 == 0 else -1.0, 0.0, 0.15).normalized(); school.look_fwd[i] = school.sim.e[i]
	school.sim.x_prev = school.sim.x.duplicate(); if o.has("wears"): school.sim.L.fill(1.0); school._p_size.fill(1.0)      # (one size for all)
	var g := StaticBody3D.new(); var s := CollisionShape3D.new(); s.shape = BoxShape3D.new(); s.shape.size = Vector3(60, 1, 60) * bl; g.position = Vector3(0, low - 0.5 * bl, 0); g.add_child(s); tank.add_child(g)
	var m := MeshInstance3D.new(); m.mesh = PlaneMesh.new(); m.mesh.size = Vector2(60, 60) * bl; m.position = Vector3(0, low, 0); tank.add_child(m)
	var sand := ShaderMaterial.new(); sand.shader = Shader.new()
	sand.shader.code = "shader_type spatial; render_mode unshaded; uniform float bl; uniform vec3 fish; varying vec3 w; void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { vec2 g = abs(fract(w.xz / bl) - 0.5); float d = length(w.xz / bl), l = smoothstep(0.485, 0.497, max(g.x, g.y)); float sh = exp(-dot(w.xz - fish.xz, w.xz - fish.xz) / (0.045 * bl * bl)) * exp(-(fish.y - w.y) / (1.2 * bl)); ALBEDO = mix(mix(vec3(0.045, 0.125, 0.185), vec3(0.030, 0.090, 0.140), l) * (1.0 - 0.45 * sh), vec3(0.018, 0.070, 0.125), smoothstep(4.0, 11.0, d)); }"
	sand.set_shader_parameter("bl", bl); m.material_override = sand; m.extra_cull_margin = 100.0
	for c in school.get_children():
		if c is MultiMeshInstance3D and c.multimesh.mesh != null: for k in c.multimesh.mesh.get_surface_count():
			var q := c.multimesh.mesh.surface_get_material(k) as ShaderMaterial
			if q != null: q.shader = plain; q.next_pass = null; q.set_shader_parameter("who_on", 0.0)
	tank.set_meta("from", Engine.get_physics_frames()); school.set_meta("sand", sand); if school.head != null: school.head.hold_acts()
	DirAccess.make_dir_recursive_absolute(out.path_join(name_)); f = -48; aim = Vector3.ZERO      # (two seconds to settle)
	var wide := float(o.get("wide", "4.6")) * bl; var far := 0.5 * wide / (tan(deg_to_rad(cam.fov * 0.5)) * 16.0 / 9.0); cam.position = Vector3(0, 0.40 * far, 0.92 * far); cam.set_meta("off", cam.position); cam.look_at(Vector3(0, -0.1 * bl, 0))

## What a bite or a jet stirs up is lit by the game's sea, which is not here: the dust is painted plainly, the single grains are left out.
func _dust() -> void:
	if school.suction == null: return
	for b in school.suction._pool: b.node.layers = 0
	var c = school.suction.cloud
	if c == null or c.has_meta("plain"): return
	c.set_meta("plain", 1); var m := ShaderMaterial.new(); m.shader = Shader.new(); c.material_override = m
	m.shader.code = "shader_type spatial; render_mode unshaded, depth_draw_never; varying float a; void vertex() { a = INSTANCE_CUSTOM.x; } void fragment() { ALBEDO = vec3(0.86, 0.80, 0.66); ALPHA = 0.55 * a * pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5); }"

func _process(_d: float) -> bool:
	if cam == null or not cam.is_inside_tree(): return false
	if school == null: _tank(); return false
	if f > 2: root.get_texture().get_image().save_jpg(out.path_join(who[at]).path_join("f%04d.jpg" % (f - 3)), 0.93)
	if f > 2 + float(o.get("secs", "14")) / DT:
		FileAccess.open(out.path_join(who[at]).path_join("done"), FileAccess.WRITE).store_string("ok"); school.free(); tank.free(); school = null; at += 1; f = 0
		if at >= who.size(): quit(); return true
		return false
	if Engine.get_physics_frames() < 2 + int(tank.get_meta("from", 0)): return false      # (the floor can be felt from the next physics step on)
	while f < 0: school.advance(DT); f += 1
	school.advance(DT); f += 1; _dust()
	var p: Vector3 = school._prev[0].lerp(school._cur[0], school._at_alpha); school.get_meta("sand").set_shader_parameter("fish", p)
	if o.has("follow"):      # (a camera swimmer: it follows where the fish is and how fast it goes, both eased, so that a steady swimmer stays in the middle and a dart still leaves it behind for a moment)
		if f <= 1: aim = p; pan = Vector3.ZERO; last = p
		pan = pan.lerp((p - last) / DT, 1.0 - exp(-DT * 1.5)); last = p; aim += pan * DT; aim = aim.lerp(p, 1.0 - exp(-DT * 2.2)); cam.position = aim + cam.get_meta("off")
	return false

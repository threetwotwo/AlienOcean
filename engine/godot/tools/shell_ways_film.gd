## Every crab's and shrimp's own movement, filmed on grey stand-ins in a bare tank (crab and shrimp movement thread, 28 Dec 2026), as tools/fish_gaits.gd does for fish. AO_SHELL_WAYS=0 or old=1: as it was before.
##   xvfb-run -a godot --path engine/godot --rendering-driver vulkan --resolution 640x360 --script res://tools/shell_ways_film.gd -- OUT KIND[,KIND] [wears=cleaner_shrimp] [secs=14] [seed=1] [coat] [act=pick] [her=4:9] [rush=9.5] [near=0.5] [from=side|front|q|top|back] [fps=24] [wide=0.2] [aim=0.03] [follow=1.2] [look]
## act: it does only that. her=a:b she is there from second a to b, before it, `near` metres off; rush: at that second she darts at it. Out: OUT/KIND/f0000.jpg ...
extends SceneTree
const SIDES := {"q": Vector3(-0.75, 0.38, -0.75), "side": Vector3(-1, 0.16, -0.22), "front": Vector3(-0.12, 0.30, -1), "top": Vector3(-0.1, 1, -0.2), "back": Vector3(-0.45, 0.42, 1)}
var out := ""; var who: PackedStringArray; var opt := {}; var at := -1; var f := 0; var a: ShellAnimal; var mind; var cam: Camera3D; var dt := 1.0 / 24.0; var aim := Vector3.ZERO; var way := Vector3.ONE; var far := 0.3; var t := 0.0; var old := false; var tag := {}

func _initialize() -> void:
	var g := OS.get_cmdline_user_args(); out = g[0]; who = g[1].split(","); for q in g.slice(2): opt[q.get_slice("=", 0)] = q.get_slice("=", 1) if "=" in q else "1"
	dt = 1.0 / float(opt.get("fps", "24")); old = opt.has("old") or not ShellWays.on
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.05, 0.13, 0.19); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.55, 0.72, 0.85); env.ambient_light_energy = 0.55; env.background_intensity = 1.0
	cam = Camera3D.new(); cam.environment = env; cam.fov = 22.0; cam.near = 0.01; cam.far = 20.0; root.add_child(cam)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -128, 0); sun.light_energy = 1.0; sun.light_intensity_lux = 2.6; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 2.0; sun.shadow_bias = 0.01; sun.shadow_normal_bias = 0.2; root.add_child(sun)
	var m := MeshInstance3D.new(); m.mesh = PlaneMesh.new(); m.mesh.size = Vector2(6, 6); root.add_child(m); var s := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec3 w; void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { vec2 g = abs(fract(w.xz / 0.02) - 0.5); float l = smoothstep(0.47, 0.492, max(g.x, g.y)); ALBEDO = mix(vec3(0.075, 0.125, 0.16), vec3(0.045, 0.085, 0.115), l); ROUGHNESS = 1.0; }"
	s.shader = sh; m.material_override = s

func _next() -> bool:
	if a != null: a.free(); a = null
	at += 1; if at >= who.size(): quit(); return false
	var kind := who[at]; var body: String = opt.get("wears", kind); var of: String = ShellWays.file().kinds.get(body, {}).get("like", body); a = load("res://fish/%s.gd" % of).new(); root.add_child(a); a.dress("" if of == body else body.trim_prefix(of + "_") + "/", int(opt.get("seed", "1"))); a.ground = func(p: Vector3, _u: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
	a.eye_at = func() -> Vector3: return a.global_position
	if not opt.has("coat"):
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.72, 0.72, 0.70); mat.roughness = 0.75
		for c in a.skel.get_children():
			if not (c is MeshInstance3D): continue
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; c.layers = 1
			for k in c.mesh.get_surface_count(): c.set_surface_override_material(k, mat)
			if c.name == "skin0": c.visibility_range_end = 0.0
			else: c.visible = false
	mind = null
	if not old and a.move_as(kind, int(opt.get("seed", "1")), body): mind = load("res://fish/shell_mind.gd").new(a, int(opt.get("seed", "1"))); mind.roam = float(opt.get("roam", "0.12")); mind.start(Vector3.ZERO, Vector3(-0.35, 0, -1)); if opt.has("act"): mind.long = 0.0
	way = SIDES[opt.get("from", "q")].normalized(); far = 0.5 * float(opt.get("wide", "0.22")) / (tan(deg_to_rad(cam.fov * 0.5)) * 16.0 / 9.0); aim = Vector3(0, float(opt.get("aim", "0.03")), 0); t = 0.0; f = 0; tag = {}
	DirAccess.make_dir_recursive_absolute(out.path_join(kind)); return true

func _her() -> void:
	var h: PackedStringArray = String(opt.get("her", "")).split(":", false); var here := h.size() == 2 and t > float(h[0]) and t < float(h[1]); var rush := float(opt.get("rush", "-9")); var d := float(opt.get("near", "0.5")); var p := Vector3(-0.35, 0.10, -1).normalized() * d + Vector3(0, 0.08, 0)
	if opt.has("look"): p = p.rotated(Vector3.UP, 0.62 * sin(t * 1.6)) + Vector3(0, 0.25 * d * sin(t * 1.3), 0)      # (she swims from side to side: do its eyes go with her?)
	mind.her = p if here or (t > rush and t < rush + 0.5) else Vector3.INF; mind.her_v = 3.0 if t > rush and t < rush + 0.5 else 0.2
## As the game has them today: the walk of blockout/blockout_shells.gd (class One) on a flat floor, the limbs by each body's own script
var o := {}
func _today(d: float) -> void:
	if o.get("of") != a: o = {"of": a, "rng": RandomNumberGenerator.new(), "at": Vector2.ZERO, "goal": Vector2.ZERO, "face": 0.0, "turn": 0.0, "state": "rest", "wait": 2.0}; o.rng.seed = int(opt.get("seed", "1")) * 77 + 5; o.wait = o.rng.randf_range(2.0, 6.0)
	mind = {"her": Vector3.INF, "her_v": 0.0, "act": ""}; _her(); var u := Vector3(-0.35, 0, -1).normalized(); var w := Vector3.UP.cross(u); var roam := float(opt.get("roam", "0.12")); var side := "crab" in who[at]; var eye: Vector3 = mind.her if mind.her != Vector3.INF else Vector3(0, 0, 99); var pos: Vector3 = u * o.at.x + w * o.at.y; var off := eye.distance_to(pos); var fast: float = mind.her_v; mind = null; o.wait -= d
	if off < 1.4 and fast > 1.6:
		if o.state != "back": var y := pos - eye; o.goal = Vector2(y.dot(u), y.dot(w)).normalized() * roam; o.state = "back"
		o.wait = 5.0
	elif o.wait > 0.0 and not (o.state == "walk" and o.at.distance_to(o.goal) < 0.004): pass
	elif o.state == "rest":
		if off > 0.5: o.state = "walk"; o.goal = Vector2.from_angle(o.rng.randf() * TAU) * roam * sqrt(o.rng.randf()); o.wait = 12.0; o.turn = o.rng.randf_range(-0.7, 0.7)
	else: o.wait = o.rng.randf_range(2.0, 5.0) if o.state == "back" else o.rng.randf_range(5.0, 16.0); o.state = "rest"
	if off < 2.2 and o.state != "walk": var e := eye - pos; o.turn = clampf(atan2(e.dot(w), e.dot(u)), -1.1, 1.1)
	if o.state != "rest":
		var step: Vector2 = o.goal - o.at; if step.length() > 0.004: o.at += step.limit_length(a.top_speed() * (0.85 if o.state == "back" else 0.45) * d)
		if o.state == "walk" and not side and step.length() > 0.01: o.turn = step.angle()
	o.face += clampf(wrapf(o.turn - o.face, -PI, PI), -1.5 * d, 1.5 * d)
	if o.state == "back": a.feel("fright", 1.0, eye)
	elif off < 2.2: a.feel("her", clampf((2.2 - off) / 0.8, 0.0, 1.0), eye)
	else: a.feel("calm")
	a.pose(u * o.at.x + w * o.at.y, u * cos(o.face) + w * sin(o.face), Vector3.UP, d)
func _tick(d: float) -> void:
	t += d
	if mind != null:
		_her(); if opt.has("act") and mind.t >= mind.long - d and mind.flip_t < 0.0: mind._next(opt.act)
		mind.step(d); mind.pose(d)
	else: _today(d)
	if a._net != null: a._net.visible = false

func _process(_d: float) -> bool:
	if a == null: return not _next()
	if f > 2: root.get_texture().get_image().save_jpg(out.path_join(who[at]).path_join("f%04d.jpg" % (f - 3)), 0.92)
	if f > 2 + float(opt.get("secs", "14")) / dt: FileAccess.open(out.path_join(who[at]).path_join("acts.json"), FileAccess.WRITE).store_string(JSON.stringify(tag)); return not _next()
	if f == 0:
		for k in 30: _tick(1.0 / 24.0)
		aim = a.global_position + Vector3(0, float(opt.get("aim", "0.03")), 0)
	var n := ceili(dt * 47.0)
	for k in n: _tick(dt / n)
	f += 1; if mind != null: tag["%05.2f" % ((f - 3) * dt)] = mind.act
	if not opt.has("still"): aim = aim.lerp(a.global_position + Vector3(0, float(opt.get("aim", "0.03")), 0), 1.0 - exp(-dt * float(opt.get("follow", "1.2"))))
	cam.look_at_from_position(aim + way * far, aim, Vector3.UP); return false

## Hair lab 1.0.0 (25 Dec 2026): her hair and neck in motion, plain light, no sea: a film in a minute or two where the game's own water takes ten. For movement and shape, not for colour.
## The player's stick swims her (hang 3 s, swim, turn left, turn right, climb, dive, sprint, stop, hang); the cameras: over = above and behind her (0.7 m up, 1.3 m back), back = close behind her head,
## side = beside her head, game = the game's own camera.  Env: OUT=dir CAMS=over,back FROM=0 TO=24 FPS=15 or SHOTS=1,5,9  W=640 HH=480
## Run: AO_GIRL_BODY=girl OUT=/tmp/hl xvfb-run -a godot --path . --rendering-driver vulkan -s res://tools/girl_hair_lab.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const Rig := preload("res://adapters/godot/camera_rig.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
const SH := "shader_type spatial; render_mode cull_back; varying float tw; float h1(float x){return fract(sin(x*91.17)*4375.85);} float st(float x){float f=fract(x);return mix(h1(floor(x)),h1(floor(x)+1.0),smoothstep(0.2,0.8,f))-0.5;} varying vec3 tv; void vertex(){tv=normalize(mat3(MODELVIEW_MATRIX)*TANGENT);} void fragment(){ float x=UV.x+1.5*sin(UV.y*5.0+UV2.x*40.0); vec3 w=vec3(1.0/7.0,1.0/2.1,1.0/0.62); vec3 fw=clamp(1.3-fwidth(UV.x)*w,0.0,1.0); vec3 s=vec3(st(x*w.x+UV2.x*91.0),st(x*w.y+17.0),st(x*w.z))*fw; NORMAL=normalize(NORMAL+normalize(cross(normalize(tv),VIEW))*(s.x*0.55+s.y*0.5+s.z*0.35)); ALBEDO=COLOR.rgb*COLOR.rgb*(1.0+0.68*(s.x*0.5+s.y*0.55+s.z*0.45))*(0.84+0.32*UV2.x); ROUGHNESS=0.55; SPECULAR=0.35; }"
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var rig: ActorRig; var cam: Camera3D; var pc: Camera3D; var water = Water.new(); var yaw := 0.0
func _initialize() -> void: _run()
func _stick(s: float):
	var k = Packet.new(); var dt := 1.0 / 60.0
	if s > 4.0 and s < 20.0: k.move = Vector2(0, 0.8 if s < 7.0 else 1.0)
	if s > 7.0 and s < 9.0: yaw += 1.3 * dt
	if s > 9.5 and s < 11.5: yaw -= 1.6 * dt
	if s > 12.0 and s < 14.0: k.cam_pitch = 0.5
	if s > 14.0 and s < 16.0: k.cam_pitch = -0.5
	if s > 16.5 and s < 20.0: k.thrust = 1.0
	k.cam_yaw = yaw; return k
func _run() -> void:
	root.size = Vector2i(int(_env("W", "640")), int(_env("HH", "480"))); root.msaa_3d = Viewport.MSAA_4X; Engine.physics_ticks_per_second = 60
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_intensity = 1.0; e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.20, 0.50, 0.66); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.55, 0.80, 0.95); e.environment.ambient_light_energy = 0.75; e.environment.ssao_enabled = true; root.add_child(e)
	var l := DirectionalLight3D.new(); l.light_energy = 1.7; l.light_intensity_lux = 1.0; l.light_color = Color(1, 0.96, 0.88); l.shadow_enabled = true; l.directional_shadow_max_distance = 8.0; root.add_child(l); l.look_at_from_position(Vector3(0.5, 1.6, 0.7), Vector3.ZERO)
	cam = Camera3D.new(); root.add_child(cam); cam.current = true; cam.near = 0.05
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, -6, 0), true); pc = Rig.new(); pc.probe_enabled = false; pc.body = rig.body; root.add_child(pc); cam.make_current()
	await process_frame
	rig.tick(1.0 / 60.0, _stick(0.0), water, 0.0); rig.draw(1.0); await process_frame
	var g = rig.mq.skin_body
	if g == null: print("LAB no body"); quit(); return
	print("LAB girl ", g, " hair ", g.hair)
	for k in ["suit", "skin", "suit_far", "skin_far"]:
		var m := StandardMaterial3D.new(); m.roughness = 0.8
		if not k.ends_with("far"): m.albedo_texture = g._tex("girl_%s_color" % k); m.normal_enabled = false
		for x in g.gear.values(): if x is MeshInstance3D and x.material_override == g.mats[k]: x.material_override = m
	for x in g.gear.values(): if x is MeshInstance3D and String(x.name).contains("film"): x.visible = false
	if g.hair != null:
		var sh := Shader.new(); sh.code = SH; g.hair.mat.shader = sh
	var out := _env("OUT", "/tmp/hl"); DirAccess.make_dir_recursive_absolute(out); var cams := _env("CAMS", "over,back").split(","); var fps := int(_env("FPS", "15")); var to := float(_env("TO", "24")); var from := float(_env("FROM", "0")); var shots: Array = []
	for s in _env("SHOTS", "").split(",", false): shots.append(float(s))
	var t := 0.0; var nf := 0; var us := 0; var steps := 0; var worst := 0.0
	while t < to and (shots.size() > 0 or _env("SHOTS", "") == ""):
		for q in 60 / 30:
			var inp = _stick(t); rig.tick(1.0 / 60.0, inp, water, t); t += 1.0 / 60.0; if "lie" in pc and rig.has_method("lie_share"): pc.lie = rig.lie_share(); pc.stand = rig.stand_share()
			pc.yaw = inp.cam_yaw; pc.pitch = inp.cam_pitch - 0.14; pc.tick(1.0 / 60.0, rig.body.motor.swimmer.pos, Vector2.ZERO, 0.0)
		g._clock = 1.0 / 30.0; rig.draw(1.0)
		if g.hair != null: us += g.hair.usec; steps += 2
		var take: bool = (t >= shots[0] - 0.001) if shots.size() > 0 else (t >= from and int(round(t * 30.0)) % (30 / fps) == 0)
		if not take: continue
		if shots.size() > 0: shots.pop_front()
		for c in cams:
			_aim(c); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [out, c, nf], 0.92)
		nf += 1
	print("LAB ", nf, " pictures, hair step ", snappedf(us / 1000.0 / maxf(steps, 1), 0.01), " ms a tick, ", Time.get_ticks_msec() / 1000, " s"); quit()
func _aim(c: String) -> void:
	var h: Transform3D = rig.pose.headMat; var yb := Basis(Vector3.UP, rig.body.motor.facing_yaw); var at := h * Vector3(0, 0.10, 0.02)
	match c:
		"game": cam.global_transform = pc.global_transform; cam.fov = pc.fov
		"over": var ch := rig.centre(); cam.fov = 55; cam.look_at_from_position(at + yb * Vector3(0.22, 0.62, 1.25), at + yb * Vector3(0, -0.02, -0.25))
		"back": cam.fov = 30; cam.look_at_from_position(at + yb * Vector3(0.25, 0.55, 1.05), at + Vector3(0, -0.03, 0))
		"side": cam.fov = 30; cam.look_at_from_position(at + yb * Vector3(1.2, 0.2, 0.35), at + Vector3(0, -0.03, 0))

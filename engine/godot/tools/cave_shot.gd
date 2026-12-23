## Cave shot 0.4.0: the coelacanth (fish/coelacanth.gd), or a grove of lantern sponges (adapters/godot/lantern_sponges.gd) with two comb jellies over it (fish/comb_jelly.gd), or the nautilus (fish/nautilus.gd), in the game's own water over plain sand, a picture per camera or a run of frames.
## SP=coelacanth|lantern|nautilus   CAMS=side,head,front,stand,low; for the grove grove,lamp,off,jelly,touch; for the nautilus near,face,away   OUT=dir   W HH   T=seconds it has lived   FRAMES=n (a run of the first camera, 1/15 s apart)   WATCH=1: a grey ball drifts by and it looks
## DEPTH=metres of water   HOURS=clock   ROOF=share of the day's light in the water under a roof of rock, as SkyShare sets it in a cave (0.05): with a slab of rock 3.2 m over the floor and no sun
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/cave_shot.gd
extends SceneTree

const AT := {"side": [Vector3(-2.0, 0.10, 0.10), Vector3(0, 0, 0.10), 54.0], "head": [Vector3(-0.85, 0.12, -1.05), Vector3(0, 0, -0.50), 48.0], "front": [Vector3(-0.75, 0.18, -1.75), Vector3(0, 0, -0.1), 52.0],
	"low": [Vector3(-1.2, -0.75, -0.9), Vector3(0, 0, 0), 60.0], "stand": [Vector3(-2.3, 0.0, 0.5), Vector3(0, 0, 0), 56.0],
	"grove": [Vector3(-1.1, -1.05, 1.9), Vector3(0, -1.35, 0), 54.0], "lamp": [Vector3(-0.15, -1.2, 0.95), Vector3(-0.05, -1.32, 0), 50.0], "off": [Vector3(-4.0, -0.6, 7.0), Vector3(0, -1.3, 0), 40.0],
	"jelly": [Vector3(-0.42, -0.78, 1.05), Vector3(-0.12, -0.84, 0.32), 30.0], "touch": [Vector3(-0.42, -0.78, 1.05), Vector3(-0.12, -0.84, 0.32), 30.0],
	"near": [Vector3(-0.46, 0.07, -0.30), Vector3(0, -0.005, -0.02), 34.0], "face": [Vector3(-0.22, 0.05, -0.50), Vector3(0, -0.01, -0.03), 34.0], "away": [Vector3(0.95, 0.10, 0.9), Vector3(0, 0, 0), 26.0]}

var wr: WorldRoot
var cam: Camera3D
var c: Coelacanth
var l: LanternSponges
var jellies: Array = []
var ball: MeshInstance3D
var cams := _env("CAMS", "side,head").split(",")
var frames := int(_env("FRAMES", "0"))
var ci := -1
var n := 0
var wait := 3

static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	var roofed := _env("ROOF", "") != ""
	if roofed: wr.roof_light = float(_env("ROOF", "1")); wr.light.visible = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var deep := float(_env("DEPTH", "7.0"))
	c = Coelacanth.new(); c.home = Vector3(0, 1.6 - deep, 0); c.paused = true
	if _env("SP", "coelacanth") == "coelacanth": root.add_child(c)
	elif _env("SP", "") == "nautilus":
		var nt := Nautilus.new(); nt.home = c.home; nt.paused = true; root.add_child(nt); nt.beat = 2.0; nt.t = 7.0; nt.pose()
	else:
		l = LanternSponges.new(); root.add_child(l)
		for q in [[-0.05, 0.0, 1.0, 0], [0.42, -0.25, 1.25, 1], [0.30, 0.22, 0.62, 2], [-0.52, -0.30, 0.85, 1], [-0.62, 0.12, 0.55, 0], [0.85, 0.05, 0.8, 2]]: l.add(Transform3D(Basis(Vector3.UP, q[0] * 9.0).scaled(Vector3.ONE * q[2]), Vector3(q[0], -deep, q[1])), q[3])
		for q in [[Vector3(-0.12, -0.84, 0.32), 1.0, 0.0], [Vector3(0.55, -0.55, -0.35), 1.2, 0.4]]:
			var j := CombJelly.new(); j.home = c.home + q[0]; j.size = q[1]; j.seed_ = q[2]; j.roam = 0.02; j.paused = true; root.add_child(j); jellies.append(j); j.step(3.3)
		l.grove(Vector3(0.1, 0.30 - deep, 0.0)); l.lit = float(_env("LIT", "1.0"))
	var pl := PlaneMesh.new(); pl.size = Vector2(120, 120); var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader")
	m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	var s := MeshInstance3D.new(); s.mesh = pl; s.material_override = m; s.position.y = -deep; root.add_child(s)
	if roofed:
		var rs := MeshInstance3D.new(); rs.mesh = pl; rs.material_override = m; rs.position.y = 3.2 - deep; rs.rotation.x = PI; root.add_child(rs)
	if _env("WATCH", "") == "1":
		ball = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.06; sp.height = 0.12; ball.mesh = sp; ball.material_override = m; root.add_child(ball); c.watch = ball

func _process(_d: float) -> bool:
	if ball != null: ball.global_position = c.home + Vector3(-1.5, 0.25, -1.3).rotated(Vector3.UP, 0.5 * sin(n / 15.0 * 0.8))
	if wait > 0: wait -= 1; return false
	if ci < 0 and c.is_inside_tree():
		for i in int(float(_env("T", "20.0")) * 30.0): c.step(1.0 / 30.0)      # it lives a while before the first picture
	if ci >= 0:
		var name := "%s/%s%s.png" % [_env("OUT", "user://"), cams[ci], ("_%03d" % n) if frames > 0 else ""]
		root.get_texture().get_image().save_png(name); print("CAVE ", name, " ", Time.get_ticks_msec() / 1000)
	if frames > 0 and ci == 0:
		n += 1
		if n >= frames: quit(); return true
		c.step(1.0 / 15.0); return false
	ci += 1
	if ci >= cams.size(): quit(); return true
	if cams[ci] == "touch":
		jellies[0].touched(c.home); jellies[0].away = Vector3.ZERO; jellies[0].step(0.05)
	if cams[ci] == "stand":
		c.headstand = true
		for i in 360: c.step(1.0 / 30.0)
	wait = 48
	var a: Array = AT[cams[ci]]; cam.look_at_from_position(c.home + a[0], c.home + a[1], Vector3.UP); wr.set_fov(a[2]); wr.apply(cam.global_position.y)
	if l != null: l.tick(0.0)
	return false

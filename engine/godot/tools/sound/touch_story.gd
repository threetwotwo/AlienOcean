## What she touches, on film 1.0.0 (2 Jan 2027, sound thread): about 30 s in the lagoon's garden meadow on open sand, with the real girl, two plain rocks and nothing else (3 GB, as tools/lagoon_dress/meadow_film.gd).
## She glides low over the sand with a hand in it, along a rock, into the meadow and through it, sinks down to rest on the sand beside a second rock, and is off low over the sand with her jets.
## Sound only:  AO_SOUND=1 AO_SOUND_NEW=touch AO_SOUND_TRACK=/tmp/t.track AO_GIRL_BODY=girl godot --headless --fixed-fps 60 --path . --script res://tools/sound/touch_story.gd      (SAY=1 tells where she is)
## The film: without --headless, with OUT=dir FROM= TO= EVERY= (24 or 30 pictures a second by --fixed-fps) W=960 HH=540; then tools/sound/play_track.sh for its sound.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var g: GameRoot; var t := 0.0; var t0 := -1.0; var n := 0; var frame := 0; var leg := 0; var since := 0.0; var turn_ := Vector2.ZERO; var hgt := 0.0; var said_ := -1; var ready_ := false
var out := _env("OUT", ""); var to_ := float(_env("TO", "34")); var from_ := float(_env("FROM", "0")); var every := int(_env("EVERY", "1"))
## x, z, radius, height over the sand (a rock is a flattened ball, half in the sand), turned by (deg), longer by
const ROCKS := [[-0.9, 16.2, 1.1, 1.15, 6, 2.4], [-4.5, -0.9, 0.8, 0.7, -6, 1.7]]
## what, where to (x, z), how high her middle over what lies below her (m), how fast, for how long at the most (s), how hard she presses down: "swim" goes there; "rest" lets go and sinks; "jets"
const PLAN := [["swim", -2.1, 20.5, 0.30, 0.36, 6.0, 0.5], ["swim", -2.34, 17.8, 0.42, 0.34, 4.0, 0.0], ["swim", -2.36, 14.0, 0.55, 0.34, 5.0, 0.0], ["swim", -2.6, 8.0, 0.30, 0.42, 6.0, 0.0], ["swim", -3.0, 3.6, 0.30, 0.42, 6.0, 0.0], ["swim", -3.4, 0.4, 0.34, 0.36, 7.0, 0.2], ["rest", -3.6, -9.0, 0.0, 0.0, 4.4, 0.35], ["jets", -4.2, -22.0, 0.42, 1.0, 4.5, 0.0]]
const START := Vector3(-1.7, 0.45, 24.0)
func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	if out != "": DirAccess.make_dir_recursive_absolute(out)
	_start.call_deferred()
func _start() -> void:
	g = GameRoot.new(); g.schools = []; g.spawn_swim = true; g.spawn_feet = START; g.input_source = _pad; root.add_child(g)
	for nm: String in (JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/seagrass_meadow.json")).tiles as Dictionary):
		if not nm.begins_with("LG_seagrass_m2"): continue
		var m := MeshInstance3D.new(); m.name = nm; var b := BoxMesh.new(); b.size = Vector3.ONE * 0.01; m.mesh = b; g.lagoon.add_child(m)
	for i in 4: await physics_frame
	g.adopt_grass(); g.grass.set_stir(true)
	for q in ROCKS:
		var b := StaticBody3D.new(); var sh := CollisionShape3D.new(); var sp := SphereMesh.new(); sp.radius = q[2]; sp.height = q[2] * 2.0; sp.radial_segments = 96; sp.rings = 48; sh.shape = sp.create_convex_shape(); b.add_child(sh)
		var mi := MeshInstance3D.new(); mi.mesh = sp; var mt := ShaderMaterial.new(); mt.shader = load("res://look/painted_shell.gdshader"); mt.set_shader_parameter("plain", Color("8d8573")); mi.material_override = mt; b.add_child(mi); g.add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(q[4])), Vector3(q[0], 0.0, q[1])); mi.scale = Vector3(1.0, q[3] / q[2], q[5]); sh.scale = mi.scale
	var bd = g.girl.body; bd.global_position = START; bd.velocity = Vector3.ZERO; bd.motor.swimmer.vel = Vector3.ZERO; bd.motor.mode = bd.motor.Mode.SWIM; bd.started = false; bd.motor.swimmer.yaw = 0.1; bd.motor.swimmer.target_yaw = 0.1; g.cam.core = g.cam.core.get_script().new(); g.cam.yaw = 0.1; g.cam.pitch = 0.0
	for i in 20: await physics_frame
	t0 = t; ready_ = true; print("TOUCH ready ", Time.get_ticks_msec() / 1000, " s, grass ", g.grass.stats)
func _under(p: Vector3) -> float:      # what lies below: sand, rock, or the tips of the grass
	var flo := 0.0; var top: Dictionary = g.grass.grass_top(p, 0.4)
	if not top.is_empty() and top.share > 0.12: flo = maxf(flo, top.y)
	var h := g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.2, p + Vector3.DOWN * 3.0)); return maxf(flo, h.position.y if not h.is_empty() else 0.0)
func _pad(_t: float):
	var k = Packet.new(); if not ready_ or leg >= PLAN.size(): return k
	var q: Array = PLAN[leg]; var c: Vector3 = g.girl.centre(); var to := Vector2(q[1] - c.x, q[2] - c.z); var d := Vector3(to.x, 0, to.y).limit_length(3.0); since += 1.0 / Engine.physics_ticks_per_second
	if (q[0] != "rest" and to.length() < 0.7) or since > q[5]: leg += 1; since = 0.0; return k
	var flo := maxf(_under(c), _under(c + d.normalized() * 0.5)); hgt = lerpf(hgt, flo, 0.08); d.y = clampf(hgt + float(q[3]) - c.y, -1.2, 1.2)
	var e := Vector2(wrapf(atan2(-d.x, -d.z) - g.cam.yaw, -PI, PI), (atan2(d.y, Vector2(d.x, d.z).length()) if q[0] in ["swim", "jets"] else -0.12) - g.cam.pitch)
	turn_ = turn_.lerp((e * 2.0).limit_length(1.2), 0.08); k.look = turn_ * Vector2(-1, 1)
	k.move = Vector2(0, q[4]); k.descend = q[6] > 0.0; k.descend_amount = q[6]; k.thrust = 1.0 if q[0] == "jets" else 0.0
	return k
func _physics_process(dt: float) -> bool:
	if not ready_: return false
	t += dt
	if _env("SAY", "") != "" and int(t * 2) != said_:
		said_ = int(t * 2); var m = g.girl.body.motor; print("t %.1f leg %d %s mode %s at %s %.2f m/s over %.2f" % [t, leg, PLAN[leg][0] if leg < PLAN.size() else "-", m.mode, g.girl.centre().snapped(Vector3.ONE * 0.01), m.swimmer.vel.length(), g.girl.centre().y - _under(g.girl.centre())])
	return t > to_ and out == ""
func _process(_d: float) -> bool:
	if not ready_ or out == "": return false
	frame += 1; RenderingServer.render_loop_enabled = t > from_ - 0.7
	if t >= from_ and frame % every == 0:
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92); n += 1
		if n % 48 == 1: print("TOUCH %.2f s picture %d, %d s" % [t, n, Time.get_ticks_msec() / 1000])
	return t > to_

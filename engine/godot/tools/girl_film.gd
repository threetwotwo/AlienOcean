## Girl film 1.0.0 (25 Dec 2026): the player's girl, close and large, in the game's own water and light over plain sand: the quick look at her body, skirt, hair and
## face while she moves. Loads in about a minute. The place she belongs in is filmed with tools/game_film.gd or the place's own tools.
##   SCENE=still   she hangs in her made pose (no motion): CAMS="front,side,back,q,face,top" views of her
##   SCENE=swim    the player's stick swims her: glide, turn, climb, dive, sprint, stop (22 s); the camera swims along. CAM=side|q|front|back|face|near, CAM=game the player's own camera
##   SCENE=off     she sinks to the sand and rests on her hands, at 15 s the player looks TURN degrees to the left (minus: right), at 17.5 s she swims off that way: FROM=16 TO=19.8
##                 OPEN=1 the same hanging in open water; HOLD=1 the camera stays where it stood when she sets off
##   SCENE=ways    every way she swims, one after another (WAYS): hanging, ahead, back, left, right, up, down, turning. DEPTH=9, for up and down with START=0.25 (of the depth: how high over the sand she begins)
## AO_GIRL_BODY=girl (this tool's own default)  OUT=dir  W=1280 HH=720  FROM=0 TO=22 seconds  EVERY=1 save every n-th frame  HOURS=11  GOD=0 no sun rays (quicker)
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl OUT=/tmp/g SCENE=swim xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/girl_film.gd
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Worlds := preload("res://tests/harness/test_worlds.gd")
static var ONE := _env("WAY", "")      # SCENE=ways WAY=back: 1.2 s hanging, then only that way
static var DEEP := float(_env("DEPTH", "6"))
## [until (s), what, stick (right, forward), rise, dive, turn (rad/s)]
const WAYS := [[3.0, "hanging", 0, 0, 0, 0, 0], [9.5, "ahead", 0, 0.75, 0, 0, 0], [11.0, "hanging", 0, 0, 0, 0, 0], [15.0, "back", 0, -0.75, 0, 0, 0], [16.0, "hanging", 0, 0, 0, 0, 0], [19.0, "left", -0.75, 0, 0, 0, 0], [22.0, "right", 0.75, 0, 0, 0, 0],
	[23.5, "hanging", 0, 0, 0, 0, 0], [26.5, "up", 0, 0, 0.55, 0, 0], [29.5, "down", 0, 0, 0, 0.55, 0], [31.0, "hanging", 0, 0, 0, 0, 0], [36.0, "ahead, turning", 0, 0.75, 0, 0, 0.9]]
const VIEWS := {
	"hipside": [Vector3(1.15, 0.86, 0.12), Vector3(0, 0.80, 0.12), 30.0], "hipfront": [Vector3(0.8, 0.35, -0.75), Vector3(0, 0.76, 0.05), 30.0], "swim": [Vector3(-2.7, 1.45, -1.7), Vector3(0, 0.85, 0), 38.0], "swimside": [Vector3(3.2, 1.1, 0), Vector3(0, 0.80, 0), 38.0], "under": [Vector3(1.9, -0.6, -1.9), Vector3(0, 0.80, 0), 40.0], "behind": [Vector3(0.9, 1.9, 2.8), Vector3(0, 0.80, 0), 38.0],      # from (her frame: x her right, z behind her), to, field of view
	"whole": [Vector3(-2.3, 1.0, -2.6), Vector3(0, 0.76, 0), 36.0], "wholeside": [Vector3(3.3, 0.95, -0.9), Vector3(0, 0.76, 0), 36.0], "wholefront": [Vector3(0.4, 0.95, -3.4), Vector3(0, 0.76, 0), 36.0], "feet": [Vector3(1.75, 0.45, -1.1), Vector3(0, 0.24, 0), 32.0],      # from top to toe; her feet alone, level with them
	"front": [Vector3(0.1, 0.95, -3.0), Vector3(0, 0.82, 0), 34.0], "side": [Vector3(3.0, 0.95, 0), Vector3(0, 0.82, 0), 34.0], "back": [Vector3(0.6, 1.5, 2.9), Vector3(0, 0.82, 0), 34.0],
	"q": [Vector3(-1.9, 1.15, -2.3), Vector3(0, 0.82, 0), 34.0], "near": [Vector3(-0.35, 1.38, -1.55), Vector3(0, 1.12, 0), 38.0], "nearfront": [Vector3(0.15, 1.2, -2.7), Vector3(0, 1.0, 0), 36.0], "nearq": [Vector3(-1.45, 0.55, -1.75), Vector3(0, 0.85, -0.1), 36.0], "nearside": [Vector3(-1.2, 1.3, -2.2), Vector3(0, 0.98, 0), 40.0], "face": [Vector3(-0.35, 1.45, -1.05), Vector3(0, 1.42, 0), 30.0], "top": [Vector3(-0.8, 2.7, 1.5), Vector3(0, 0.95, 0), 34.0], "above": [Vector3(0, 3.6, 1.6), Vector3(0, 0.82, 0), 38.0]}      # above: does not turn with her

var wr: WorldRoot; var cam: Camera3D; var rig: ActorRig; var water
var t := 0.0; var frame := 0; var n := 0; var ci := -1; var wait := 40
var gcam: Camera3D = null
var blinks := 0; var beside := Vector3.INF; var was := Vector3.ZERO
var views: PackedStringArray; var still := false; var yaw := 0.0; var to_ := 22.0; var from_ := 0.0; var every := 1; var model: Node3D
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; root.msaa_3d = Viewport.MSAA_4X if _env("MSAA", "") == "1" else Viewport.MSAA_DISABLED
	still = _env("SCENE", "swim") == "still"; views = _env("CAMS", "q,front,side,back,face").split(","); to_ = float(_env("TO", "22")); from_ = float(_env("FROM", "0")); every = int(_env("EVERY", "1"))
	DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/girl"))
	Engine.physics_ticks_per_second = 60; Engine.max_physics_steps_per_frame = 40
	wr = WorldRoot.new(); wr.floor_y = -DEEP; root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	if _env("GOD", "") == "0": wr.god_rays = false      # (a close look at her: quicker without the sun's rays)
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); pl.subdivide_width = 60; pl.subdivide_depth = 60; sand.mesh = pl; sand.position.y = -DEEP
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9); sand.material_override = m; root.add_child(sand)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(300, 2, 300); cs.shape = bx; sb.position.y = -DEEP - 1.0; sb.add_child(cs); root.add_child(sb)
	water = Water.new()
	if still:
		model = load("res://adapters/godot/girl_model.gd").new(); root.add_child(model); model.position = Vector3(0, -DEEP + 1.2, 0)
	else:
		rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, -DEEP + (2.0 if _env("SCENE", "") != "ways" else DEEP * float(_env("START", "0.5"))), 0), true)
		if _env("CAM", "q") == "game": gcam = load("res://adapters/godot/camera_rig.gd").new(); gcam.body = rig.body; gcam.exclude.append(rig.body.get_rid()); root.add_child(gcam)

## a frame that is not saved is not drawn, and the sea does not work out its waves for it either: without a graphics card those took 0.8 s of its 0.8 s
func _drawn(on: bool) -> void:
	RenderingServer.render_loop_enabled = on; wr.set_process(on); var sea: FftSea = wr._surface.fft if is_instance_valid(wr._surface) else null
	if sea == null: return
	sea.set_process(on)
	if not on: sea.time_s = fmod(sea.time_s + 1.0 / float(_env("FPS", "60")), SeaSpectrum.T_REPEAT)

class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

func _input_at(s: float):
	var k = Packet.new(); k.cam_yaw = yaw
	if _env("SCENE", "") == "off":
		k.cam_yaw = deg_to_rad(float(_env("TURN", "57"))) * smoothstep(15.0, 17.0, s); k.cam_pitch = lerpf(-0.3, 0.0, smoothstep(17.3, 18.3, s)); k.descend_amount = 0.2 if s < 17.5 and _env("OPEN", "") == "" else 0.0; k.move = Vector2(0, 0.6) if s > 17.5 else Vector2.ZERO
		return k
	if _env("SCENE", "") == "ways":
		for w: Array in WAYS if ONE == "" else WAYS.filter(func(x): return x[1] .replace(" ", "_") == ONE):
			if s < (w[0] if ONE == "" else 1e9) and (ONE == "" or s > 1.2): k.move = Vector2(w[2], w[3]); k.ascend = w[4] > 0; k.descend_amount = w[5]; k.descend = w[5] > 0.5; yaw += w[6] / 60.0; break
		return k
	if s < 1.0: return k
	if s < 6.0: k.move = Vector2(0, 0.8)
	elif s < 10.0: k.move = Vector2(0, 1); yaw += 0.55 / 60.0
	elif s < 12.0: k.move = Vector2(0, 1); k.cam_pitch = 0.45
	elif s < 14.5: k.move = Vector2(0, 1); k.cam_pitch = -0.5
	elif s < 18.0: k.move = Vector2(0, 1); k.thrust = 1.0
	return k

func _rest_pose() -> Dictionary:      # the pose she was built in
	var p := {}
	for b in model.BONES: p[b] = model.global_transform * (model.rest[b] as Transform3D)
	p["lid_l"] = p["lid_l"] * Transform3D(Basis(Vector3.RIGHT, model.RIG.LID_OPEN)); p["lid_r"] = p["lid_r"] * Transform3D(Basis(Vector3.RIGHT, model.RIG.LID_OPEN))
	return p

func _physics_process(dt: float) -> bool:
	if still: model.apply(_rest_pose()); return false
	if wait > 0: return false
	var k = _input_at(t); rig.tick(dt, k, water, t); t += dt
	var hd: Dictionary = rig.brig.head_dbg
	if int(hd.get("blink_n", 0)) != blinks: blinks = hd.blink_n; print("GIRL blink at ", snappedf(t, 0.01), " ", hd.blink_kind, " ", rig.brig._hd.blink.told())
	if gcam != null: gcam.lie = rig.lie_share(); gcam.lie_line = rig.lie_line(); gcam.stand = rig.stand_share(); gcam.yaw = k.cam_yaw; gcam.pitch = k.cam_pitch; gcam.tick(dt, rig.eye_point(), Vector2.ZERO, 0.0)
	return false

func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1; _drawn(still or wait > 34)
		if wait > 0:
			if rig != null: _aim("q", Vector3(0, -DEEP + 2.6, 0), 0.0)
			return false
	if still and ci >= 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [_env("OUT", "/tmp/girl"), views[ci]]); print("GIRL ", views[ci], " ", Time.get_ticks_msec() / 1000, " s")
	if still:
		ci += 1
		if ci >= views.size(): quit(); return true
		_aim(views[ci], model.position, 0.0); wait = 6
		return false
	if rig.pose.is_empty(): return false
	rig.draw(1.0)
	if frame > 0 and frame % every == 0 and t >= from_: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_env("OUT", "/tmp/girl"), n], 0.93); n += 1
	frame += 1; if frame % 100 == 1: print("GIRL t ", snappedf(t, 0.01), " after ", Time.get_ticks_msec() / 1000, " s")
	_drawn(t >= from_ - 0.15 and (t < from_ or frame % every == 0))      # what is not saved is not drawn: 20 s of swimming before the first picture took minutes
	var c := rig.centre()
	if _env("CAM", "q").begins_with("head"):      # rides with her head: headq, headside, headback, headfront, headnear (her blink: SCENE=ways WAY=hanging), headeyes (her eyes alone)
		var h: Transform3D = rig.pose.headMat; var o: Vector3 = {"headq": Vector3(-0.5, 0.1, -0.95), "headside": Vector3(1.15, 0.1, 0), "headback": Vector3(-0.5, 0.35, 1.0), "headfront": Vector3(0, 0.05, -1.1), "headnear": Vector3(-0.20, 0.03, -0.66), "headeyes": Vector3(-0.13, 0.02, -0.62)}[_env("CAM", "q")]
		var at := h * Vector3(0, 0.1, 0)
		if _env("CAM", "q") == "headeyes" and rig.mq.skin_body != null:      # by the two eyes that are drawn
			at = Vector3.ZERO; var e2: Dictionary = rig.mq.skin_body.eye_mi
			for sd in e2: at += (e2[sd] as MeshInstance3D).global_transform * (e2[sd] as MeshInstance3D).get_aabb().get_center() / e2.size()
		cam.look_at_from_position(at + h.basis.orthonormalized() * o, at, h.basis.y); wr.set_fov(34.0 if _env("CAM", "q") != "headeyes" else 17.0); wr.apply(cam.global_position.y)
		if t >= to_: print("GIRL film ", n, " frames, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
		return false
	if _env("CAM", "q").begins_with("hand") and rig.mq.skin_body != null:      # swims along with her hand (hand_l, hand_r), a little behind its strokes, so they are seen: CX (outwards) CY CZ (minus: ahead of her), FOV; BONE=foot: the same with her foot
		var g = rig.mq.skin_body; var s := _env("CAM", "q").right(1); var x: Transform3D = g.skel.global_transform * g._pose(_env("BONE", "hand") + "_" + s); var at := x * Vector3(0, 0.07, 0); var b := Basis(Vector3.UP, rig.body.motor.facing_yaw)
		beside = at if beside == Vector3.INF else beside + (rig.centre() - was) + (at - beside - (rig.centre() - was)) * float(_env("AFTER", "0.18")); was = rig.centre()
		cam.look_at_from_position(beside + b * Vector3(float(_env("CX", "0.45")) * (-1.0 if s == "l" else 1.0), float(_env("CY", "0.12")), float(_env("CZ", "-0.25"))), beside, Vector3.UP); wr.set_fov(float(_env("FOV", "36"))); wr.apply(cam.global_position.y)
		if t >= to_: quit(); return true
		return false
	if gcam != null: cam.global_transform = gcam.global_transform; wr.set_fov(gcam.fov); wr.apply(cam.global_position.y)
	elif _env("CAM", "q") == "above" or _env("HOLD", "") != "":
		if beside == Vector3.INF or t < 17.5: beside = c
		_aim(_env("CAM", "q"), beside - Vector3(0, 0.82, 0), 0.0)
	else: _aim(_env("CAM", "q"), c - Vector3(0, 0.82, 0), rig.body.motor.facing_yaw)
	if t >= to_: print("GIRL film ", n, " frames, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
	return false

func _aim(v: String, at: Vector3, turn: float) -> void:
	var c: Array = VIEWS[v]; var b := Basis(Vector3.UP, turn); cam.look_at_from_position(at + b * (c[0] as Vector3), at + b * (c[1] as Vector3), Vector3.UP); wr.set_fov(c[2]); wr.apply(cam.global_position.y)

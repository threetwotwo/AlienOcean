## Girl land film 0.1.0 (26 Dec 2026): a place of the game with a floor to walk on, seen through the player's own camera, she walks a course.
##   SCENE=res://sandboxes/aquarium/aquarium.tscn (any scene whose script keeps its GameRoot in `g` or `game`)   OUT=folder   EVERY=2   W H
##   GO="0:25,2.5:90,5:-"   from second 0 walk toward compass 25 (0 = -z, turning left), from 2.5 toward 90, at 5 stand   LOOK="0:10,3:40" the camera's yaw   PITCH=-0.12   UNTIL=8   AT="x,y,z" where her feet start
## Run: GALLIVM_PERF=no_aos_sampling SCENE=... OUT=/tmp/f xvfb-run -a godot --path . --resolution 960x540 --rendering-driver vulkan --fixed-fps 30 -s res://tools/girl_land_film.gd
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
var scene: Node
var g: GameRoot
var t := 0.0
var n := 0
var saved := 0
var look := NAN
func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

## the entry in force at s: its value, "-" = none
func _of(list: String, s: float) -> String:
	var v := "-"
	for e in list.split(",", false): if s >= float(e.get_slice(":", 0)): v = e.get_slice(":", 1)
	return v

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/land"))
	scene = load(_env("SCENE", "res://sandboxes/aquarium/aquarium.tscn")).instantiate()
	root.add_child.call_deferred(scene)

func _pad(_t: float):
	var k = Packet.new(); var go := _of(_env("GO", ""), t)
	k.cam_yaw = g.cam.yaw
	if go != "-":
		var a: float = deg_to_rad(float(go)) - g.cam.yaw      # the stick is read from the camera, as the player's is
		k.move = Vector2(-sin(a), cos(a))
	return k

func _process(d: float) -> bool:
	if g == null:
		g = scene.get("g") if scene.get("g") != null else scene.get("game")
		if g != null: g.input_source = _pad
		return false
	if not g.ready_done: return false
	n += 1
	if n == 2 and _env("AT", "") != "":
		var p := _env("AT", "").split_floats(","); var b = g.girl.body; b.global_position = Vector3(p[0], p[1], p[2]); b.velocity = Vector3.ZERO; b.started = false
	if n < 6: return false
	t += d
	var l := _of(_env("LOOK", "0:0"), t)
	if l != "-":
		if is_nan(look): look = deg_to_rad(float(l))
		look = lerp_angle(look, deg_to_rad(float(l)), 1.0 - exp(-d * 1.6)); g.cam.yaw = look; g.cam.pitch = float(_env("PITCH", "-0.12"))
	if n % int(_env("EVERY", "2")) == 0:
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_env("OUT", "/tmp/land"), saved], 0.92); saved += 1
		if saved % 10 == 1: print("LAND %.2f at %s mode %s" % [t, g.girl.body.global_position, g.girl.body.motor.mode])
	if t >= float(_env("UNTIL", "8")): quit()
	return false

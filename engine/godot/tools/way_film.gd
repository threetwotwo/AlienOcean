## Way film 0.1.0 (2 Jan 2027, huge fish schools thread): a grey level or place filmed as it is played: she swims from point to point through the game's own input, with the game's own eye behind her.
## PLACE=res://…/profile.json   WAY=x,y,z;x,y,z;… (first = where she starts; the place's own measure: x right, y away, z over the sea)   PACE=0..1 how hard she swims   SECONDS=of film   OUT=dir W HH   FROM=seconds before the first picture   EVERY=save each so-manieth picture (1)
## Film at --fixed-fps 60 and EVERY=2: the smoothing builds on the pictures before, and at 15 a second fish near the eye got ragged edges that the game does not have (2 Jan 2027). Say SECONDS through `env`: bash keeps a variable of that name.
## One jpg a drawn picture (OUT/f0001.jpg …), so --fixed-fps is the film's own. Prints where she is once a second.
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/way_film.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var g: GameRoot; var way: Array[Vector3] = []; var to := 1; var t := 0.0; var n := 0; var seen := 0; var yaw := 0.0; var pitch := 0.0; var set_ := false

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2; root.scaling_3d_scale = 0.77; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/way_film"))
	for q in _env("WAY", "").split(";", false): var f := q.split_floats(","); way.append(Vector3(f[0], f[2] + LagoonWaterField.SURFACE_Y, -f[1]))
	g = preload("res://adapters/godot/kit_play.gd").make_game(_env("PLACE", "")); g.input_source = _inp; root.add_child(g); _turn(way[0], 1.0)

func _turn(x: Vector3, k: float) -> void:
	if to >= way.size(): return
	var d := way[to] - x; yaw = lerp_angle(yaw, atan2(-d.x, -d.z), k); pitch = lerpf(pitch, atan2(d.y, Vector2(d.x, d.z).length()), k)
	if d.length() < 1.5: to += 1

func _inp(_t: float) -> Variant:
	var k = Packet.new(); k.cam_yaw = yaw; k.cam_pitch = pitch; k.move = Vector2(0, float(_env("PACE", "0.7")) if to < way.size() and t > 0.5 else 0.0); return k

func _physics_process(dt: float) -> bool:
	if not g.ready_done: return false
	var b = g.girl.body
	if not set_ : set_ = true; b.global_position = way[0]; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.swimmer.yaw = yaw; b.motor.swimmer.target_yaw = yaw; g.cam.yaw = yaw; g.cam.pitch = pitch
	t += dt; _turn(g.girl.centre(), 1.0 - exp(-dt / 0.8)); g.cam.yaw = yaw; g.cam.pitch = pitch
	return false

func _process(_d: float) -> bool:
	if not set_ or t < float(_env("FROM", "1")): return false
	seen += 1; if (seen - 1) % int(_env("EVERY", "1")) != 0: return false
	n += 1; root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_env("OUT", "/tmp/way_film"), n], 0.9)
	if n % 15 == 1: var c: Vector3 = g.girl.centre(); print("FILM ", n, " she (%.1f, %.1f, %.1f) way %d" % [c.x, -c.z, c.y - LagoonWaterField.SURFACE_Y, to])
	return t > float(_env("FROM", "1")) + float(_env("SECONDS", "10"))

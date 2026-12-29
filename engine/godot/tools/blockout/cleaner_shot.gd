## Cleaner shot 0.1.0 (blockout kit, ecosystem thread, 28 Dec 2026): the cleaner on its guest in the game's water, without the garden: seconds instead of minutes. For how the shrimp's coat reads on a fish, how it stands and walks.
## OUT=dir  W HH  AT=x,y,z;x,y,z (camera from what it does, m)  FOV  SIZE  STATE=4 (Shrimp.PICK)  EVERY=s between pictures  N=pictures  FILE=profile piece  AIM=guest (the camera stays on the fish)
## Run: see tools/shell_shot.gd
extends SceneTree
const Dwell := preload("res://blockout/blockout_dwell.gd")
class Someone:
	extends RefCounted
	var pos := Vector3.ZERO; var vel := Vector3.ZERO
class Actors:
	extends RefCounted
	var p = Someone.new()
	func player(): return p
class Services:
	extends RefCounted
	var actors = Actors.new()
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var wr: WorldRoot; var cam: Camera3D; var d: Node; var sv := Services.new(); var shots := []; var wait := 0; var n := 0; var t := 0.0; var on := 0.0; var k := -1

func _initialize() -> void: go.call_deferred()
func go() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false; cam = Camera3D.new(); cam.near = 0.02; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	d = Dwell.new(); d.setup({"mind": "clean", "species": "squirrelfish", "count": 5, "seed": 1, "shrimp": float(_env("SIZE", "0.68")), "file": _env("FILE", "res://world_dress/calm_garden_cleaner.json")}, 0.0); root.add_child(d)
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.22, 0.14, 0.24)); m.set_shader_parameter("roughness_base", 0.9)
	var s := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(4, 0.2, 4); s.mesh = b; s.material_override = m; s.position = d.mind.hold - Vector3(0, 0.6, 0); root.add_child(s)
	for q in _env("AT", "0.05,0.05,0.25;0.03,0.03,0.57").split(";"): var v := q.split_floats(","); shots.append(Vector3(v[0], v[1], v[2]))
	sv.actors.p.pos = d.mind.hold + Vector3(-0.6, 0.3, 1.6); d.mind.next = 0.0; _look()
func _look() -> void:
	var at: Vector3 = d.cleaner.pos if n % shots.size() == 0 and _env("AIM", "") != "guest" else d.mind.hold; var v: Vector3 = shots[n % shots.size()]; cam.look_at_from_position(at + v, at, Vector3.UP); wr.set_fov(float(_env("FOV", "36"))); wr.apply(cam.global_position.y)
func _process(_d: float) -> bool:
	if d == null or shots.is_empty(): return false
	var S: int = int(_env("STATE", "4")); var there: bool = on > 0.0 or d.mind.s == S; var due := int(60.0 * float(_env("EVERY", "0.5"))); var big: bool = there and wait >= due - 9; root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))) if big else Vector2i(96, 60)      # (small while it waits; not undrawn: what the fish hand over would pile up, 5 GB and minutes)
	for i in (1 if there else 40):
		t += 1 / 60.0; d.plug_tick(1 / 60.0, sv); d._process(1 / 60.0); if d.mind.s == S: break
	if there: on += 1 / 60.0; wait += 1
	_look()
	if wait >= due:
		wait = 0; root.get_texture().get_image().save_jpg("%s/c_%03d.jpg" % [_env("OUT", "/tmp"), n], 0.93); print("SHOT ", n, " ", d.mind.SHRIMP_DOING[d.mind.s], " t ", snappedf(t, 0.1)); n += 1
		if n >= int(_env("N", "4")): quit(); return true
	return false

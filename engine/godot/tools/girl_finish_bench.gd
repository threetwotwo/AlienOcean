## Her finish on the bench 0.1.0 (28 Dec 2026): she hangs still in a place's own light over plain sand (40 s to load, 1 GB), and her materials change while it stays open. The same words as
## tools/girl_finish_lab.gd (one frozen moment of the garden: the last word on any look); here also: pitch DEG | yaw DEG | face NAME=VALUE,... | sun HOURS | cam DEG HEIGHT DIST FOV head|mid|chest|legs|feet|hand_l|hand_r|eyes|mouth|ear|collar
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl LIGHT=calm_garden DO=/tmp/fin/bench.txt OUT=/tmp/fin/o xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/girl_finish_bench.gd
extends "res://tools/girl_film.gd"
var words := preload("res://tools/girl_finish_words.gd").new(); var shapes := {}
func _initialize() -> void:
	OS.set_environment("SCENE", "still"); super._initialize()
	if _env("LIGHT", "") != "": WorldRoot.set_light({"light": _env("LIGHT", "")}, Transform3D.IDENTITY, self)
	words.tree = self; words.own = _own; words.cam = _cam; words.mats = _mats; model.rotation_degrees.x = -35.0
func _mats() -> Dictionary: return model.mats
func _physics_process(_dt: float) -> bool:
	model.apply(_rest_pose())
	for n in model.shape: (model.lods[0] as MeshInstance3D).set_blend_shape_value(model.shape[n], float(shapes.get(n, 0.0)))
	model._lips(float(shapes.get("mouth_open", 0.0)))
	return false
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	return words.step()
func _at(what: String) -> Vector3:
	var e: Vector3 = ((model.rest["eye_l"] as Transform3D).origin + (model.rest["eye_r"] as Transform3D).origin) * 0.5
	return model.global_transform * ({"head": e + Vector3(0, -0.02, 0.05), "eyes": e + Vector3(0, 0.075, -0.045), "mid": Vector3(0, 1.0, 0), "chest": Vector3(0, 0.98, 0), "legs": Vector3(0, 0.42, 0), "feet": Vector3(0, 0.12, -0.02), "hand_l": Vector3(-0.42, 0.835, -0.22), "hand_r": Vector3(0.42, 0.835, -0.22), "mouth": Vector3(0, 1.338, -0.19), "ear": Vector3(0.112, 1.36, -0.045), "collar": Vector3(0, 1.2, 0)}[what] as Vector3)
func _cam(q: PackedStringArray) -> void:
	var c := _at(q[5] if q.size() > 5 else "mid"); var a := deg_to_rad(float(q[1])); var o := model.basis * Vector3(sin(a) * float(q[3]), float(q[2]), -cos(a) * float(q[3]))
	cam.near = 0.02; cam.look_at_from_position(c + o, c, Vector3.UP); wr.set_fov(float(q[4])); wr.apply(cam.global_position.y)
func _own(q: PackedStringArray) -> void:
	match q[0]:
		"pitch": model.rotation_degrees.x = float(q[1])
		"yaw": model.rotation_degrees.y = float(q[1])
		"sun": wr.hours = float(q[1])
		"face": shapes.clear(); for p in q[1].split(",", false): shapes[p.get_slice("=", 0)] = float(p.get_slice("=", 1))

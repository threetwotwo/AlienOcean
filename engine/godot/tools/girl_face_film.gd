## Her face from every side 1.0.0 (26 Dec 2026): the player's girl, head and shoulders, still, in the game's own water and light over plain sand. For judging face and hair, all angles and close up.
## SIDES="front,ql,qr,left,right,above,below,back" and close: "eyes,eye,nose,mouth,profile" | SHAPES="none,smile+mouth_open" (face shapes of girl.glb at full, joined by +) | OUT=dir W=720 HH=720 HOURS=11 | LIGHT=calm_garden (a place's own light, world_dress/light) | PITCH=-35 (she lies in the water as in a swim, face down 35 degrees) | about a minute to load, 1 s a picture
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl OUT=/tmp/g xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/girl_face_film.gd
extends "res://tools/girl_film.gd"
## where the camera stands, seen from the middle of her face (metres; -z = before her), and the picture's height in degrees
const SIDE := {"front": [Vector3(0.02, 0.02, -1.0), 27.0], "ql": [Vector3(-0.62, 0.06, -0.79), 27.0], "qr": [Vector3(0.62, 0.06, -0.79), 27.0], "left": [Vector3(-1.0, 0.03, -0.03), 27.0], "right": [Vector3(1.0, 0.03, -0.03), 27.0],
	"above": [Vector3(-0.18, 0.62, -0.78), 27.0], "below": [Vector3(0.18, -0.52, -0.84), 27.0], "back": [Vector3(0.35, 0.30, 0.92), 30.0]}
const CLOSE := {"eyes": [Vector3(0, 0.0, -0.105), Vector3(-0.10, 0.03, -0.60), 17.0], "eye": [Vector3(-0.045, 0.0, -0.105), Vector3(-0.18, 0.03, -0.50), 9.0], "nose": [Vector3(0, -0.030, -0.13), Vector3(-0.28, 0.0, -0.45), 11.0],
	"mouth": [Vector3(0, -0.075, -0.12), Vector3(-0.08, 0.0, -0.55), 12.0], "profile": [Vector3(0, -0.02, -0.10), Vector3(-0.60, 0.0, -0.04), 17.0]}
var todo: Array = []; var now := {}
func _initialize() -> void:
	OS.set_environment("SCENE", "still"); super._initialize(); model.rotation_degrees.x = float(_env("PITCH", "0"))
	if _env("LIGHT", "") != "": WorldRoot.set_light({"light": _env("LIGHT", "")}, Transform3D.IDENTITY, self)
	for s in _env("SHAPES", "none").split(","):
		for v in _env("SIDES", "front,ql,qr,left,right,above,below,back").split(","): todo.append([s, v])
func _physics_process(_dt: float) -> bool:
	model.apply(_rest_pose())
	for n in model.shape: (model.lods[0] as MeshInstance3D).set_blend_shape_value(model.shape[n], _share(n))
	return false
func _share(n: String) -> float:      # smile = the whole smile, eye_close_l=0.5 = half of it
	if now.is_empty(): return 0.0
	for p in String(now.s).split("+"):
		if p.get_slice("=", 0) == n: return float(p.get_slice("=", 1)) if p.contains("=") else 1.0
	return 0.0
func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1; root.size = Vector2i(int(_env("W", "720")), int(_env("HH", "720")))      # the project's own window size comes back in the first frames
		return false
	if not now.is_empty(): root.get_texture().get_image().save_png("%s/%s_%s.png" % [_env("OUT", "/tmp/girl"), now.s, now.v])
	if todo.is_empty(): print("FACE done ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
	var k: Array = todo.pop_front(); now = {s = k[0], v = k[1]}; wait = 5
	var c: Vector3 = model.global_transform * (((model.rest["eye_l"] as Transform3D).origin + (model.rest["eye_r"] as Transform3D).origin) * 0.5); var at := c; var o: Vector3; var f: float
	if CLOSE.has(k[1]): at = c + Vector3(0, 0.028, 0) + (CLOSE[k[1]][0] as Vector3) * Vector3(1, 1, 0.5); o = CLOSE[k[1]][1]; f = CLOSE[k[1]][2]      # 28 mm up: her eyes, not their joints
	else: at = c + Vector3(0, -0.005, 0.03); o = SIDE[k[1]][0]; f = SIDE[k[1]][1]
	o = model.basis * o; at = c + model.basis * (at - c)
	cam.near = 0.02; cam.look_at_from_position(at + o, at, Vector3.UP); wr.set_fov(f); wr.apply(cam.global_position.y)
	return false

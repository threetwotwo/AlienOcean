## Girl in the calm garden 1.0.0 (25 Dec 2026): the slow visitor's own swim (tests/test_calm_garden.gd, through the game's input), filmed by a second camera that swims beside
## her, close and large. The game's own camera with SIDE=game.
##   SIDE="26:swim,30:front,33:side"   from which second which camera (degrees round her from straight ahead, height, distance: CAMS below); it glides from one to the next
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/girl_garden_film.gd -- --who calm --film /tmp/g --every 1 --size 1280 720 --cut 26 36
extends "res://tests/test_calm_garden.gd"

const CAMS := {"front": [35.0, -0.05, 2.1], "swim": [62.0, 0.25, 2.3], "side": [92.0, 0.15, 2.4], "behind": [150.0, 0.9, 2.6], "right": [-60.0, 0.2, 2.3], "rightfront": [-32.0, 0.0, 2.0], "low": [50.0, -0.5, 2.2]}
var keys: Array = []
var at_ := Vector3.INF
var head_ := 0.0
var own: Camera3D = null
var now_: Array = []

func _initialize() -> void:
	for s in OS.get_environment("SIDE").split(",", false):
		if s != "game": keys.append([float(s.get_slice(":", 0)), s.get_slice(":", 1)])
	super._initialize()

func _process(d: float) -> bool:
	if g != null and g.ready_done and m.kit != null and not keys.is_empty():
		var v: Vector3 = g.girl.velocity(); var c: Vector3 = g.girl.centre(); var yaw := atan2(-v.x, -v.z) if Vector2(v.x, v.z).length() > 0.35 else head_
		if at_ == Vector3.INF: at_ = c; head_ = yaw
		var k := 1.0 - exp(-d * 2.2); head_ = lerp_angle(head_, yaw, k); at_ = at_.lerp(c, 1.0 - exp(-d * 9.0)) + v * d * 0.0
		var want: Array = CAMS[keys[0][1]]
		for q in keys: if g.clock.t >= q[0]: want = CAMS[q[1]]
		if now_.is_empty(): now_ = want.duplicate()
		for i_ in 3: now_[i_] = lerpf(now_[i_], want[i_], 1.0 - exp(-d * 1.6))
		var a := head_ + deg_to_rad(float(now_[0])); var o := c + Vector3(-sin(a) * now_[2], now_[1], -cos(a) * now_[2])
		var hit: Dictionary = g.services.world.ray(c, o)
		if not hit.is_empty() and hit.has("position"): o = c.lerp(hit.position, 0.92)
		g.cam.global_position = o; g.cam.look_at(c + Vector3(0, 0.04, 0), Vector3.UP); g.cam.fov = 48.0; g.world_root.set_fov(48.0)
	return super._process(d)

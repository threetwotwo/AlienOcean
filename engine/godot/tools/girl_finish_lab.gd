## Her finish 0.1.0 (28 Dec 2026): one frozen moment of her swim through the calm garden, drawn again and again while her materials change. Loading takes minutes, a new look seconds,
## and two looks differ in nothing but her: same wave, same fish, same shadow.
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl TOUR=2 SIDE=game AT_S=9.0 DO=/tmp/fin/do.txt OUT=/tmp/fin xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/girl_finish_lab.gd -- --who calm
## The words: tools/girl_finish_words.gd; here also: cam game | cam DEG HEIGHT DIST FOV head|mid|BONE (round her, 0 = from straight ahead) | run SECONDS (the game goes on so long)
extends "res://tools/girl_garden_film.gd"
var words := preload("res://tools/girl_finish_words.gd").new(); var frozen := false; var home_ := Transform3D(); var fov_ := 0.0; var until := float(OS.get_environment("AT_S")) if OS.get_environment("AT_S") != "" else 9.0; var small_ := false
func _mats() -> Dictionary: return g.girl.mq.skin_body.mats
func _process(d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return super._process(d)
	if not small_: small_ = true; root.scaling_3d_scale = 0.25; words.tree = self; words.mats = _mats; words.cam = _cam; words.own = _own; print("LAB loaded at ", Time.get_ticks_msec() / 1000, " s")
	if not frozen:
		if g.clock.t < until: return super._process(d)
		frozen = true; paused = true; Engine.time_scale = 0.0; root.scaling_3d_scale = 1.0; home_ = g.cam.global_transform; fov_ = g.cam.fov; print("LAB frozen at clock ", snappedf(g.clock.t, 0.01), ", ", Time.get_ticks_msec() / 1000, " s"); words.wait = 30
	return words.step()
func _cam(q: PackedStringArray) -> void:
	if q[1] == "game": g.cam.global_transform = home_; g.cam.fov = fov_; g.world_root.set_fov(fov_); return
	var c: Vector3 = (g.girl.pose.headMat as Transform3D).origin if q.size() > 5 and q[5] == "head" else g.girl.centre(); var a: float = g.girl.body.motor.swimmer.yaw + deg_to_rad(float(q[1]))
	if q.size() > 5 and q[5] not in ["head", "mid"]: var b: Skeleton3D = g.girl.mq.skin_body.skel; c = b.global_transform * b.get_bone_global_pose(b.find_bone(q[5])).origin      # any bone: middle_01_l = her left hand
	g.cam.global_position = c + Vector3(-sin(a) * float(q[3]), float(q[2]), -cos(a) * float(q[3])); g.cam.look_at(c, Vector3.UP); g.cam.fov = float(q[4]); g.world_root.set_fov(float(q[4]))
func _own(q: PackedStringArray) -> void:
	if q[0] == "run": until = g.clock.t + float(q[1]); frozen = false; paused = false; Engine.time_scale = 1.0; root.scaling_3d_scale = 0.25

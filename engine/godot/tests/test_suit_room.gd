## Does the girl's pose leave room for her thick suit (core/m04_body/suit_room.gd)? The player's stick swims and walks her, no picture is drawn, 20 seconds.
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_suit_room.gd [-- --fault]   (--fault = the pose without the room: must fail)
## What the drawn cloth itself does is measured with tools/girl_clip_dump.gd + tools/girl_light/clip.py.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
var bad := 0; var fault := false; var rig: ActorRig; var land := false; var t := 0.0; var yaw := 0.0; var water = Water.new(); var last := {}; var last_raw := {}
var arms := 0.0; var legs := 0.0; var deep := 0; var n := 0; var jump := 0.0; var elbow := 0.0; var foot := 0.0; var us := 0
func ok(what: String, good: bool, val) -> void:
	print("PASS " if good else "FAIL ", what, ": ", val); if not good: bad += 1
func _initialize() -> void:
	fault = OS.get_cmdline_user_args().has("--fault"); Engine.physics_ticks_per_second = 60
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, 3.9, 0); root.add_child(b); _start(false)
func _start(on_land: bool) -> void:
	land = on_land; t = 0.0; yaw = 0.0; last = {}; arms = 0.0; legs = 0.0; deep = 0; n = 0; jump = 0.0; elbow = 0.0; foot = 0.0; us = 0
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, 4.45, 8) if land else Vector3(0, -6, 0), not land)
func _physics_process(dt: float) -> bool:
	var k = Packet.new()
	if t > 1.0 and t < 9.0: k.move = Vector2(0, 1)
	if t > 3.0 and t < 4.5: yaw += 1.4 * dt
	if t > 5.0 and t < 6.5: yaw -= 1.4 * dt
	if t > 7.0 and t < 9.0: k.thrust = 1.0
	k.cam_yaw = yaw; rig.tick(dt, k, water, t); rig.draw(1.0); t += dt; var g = rig.mq.skin_body
	if g == null or not ("room" in g) or g.room == null or not g.room.ok: print("FAIL no suit room: AO_GIRL_BODY=girl, assets/girl/light/girl_room.bin?"); quit(1); return true
	var raw: Dictionary = rig.pose.skel; var now: Dictionary = raw if fault else g.room.last; var w: Dictionary = g.room.worst(now); us += g.room.usec
	if t > 0.5:
		n += 1; arms = maxf(arms, w.arms); if w.arms > 0.006: deep += 1
		if not land: legs = maxf(legs, w.legs)
		else: for f in ["foot_l", "foot_r"]: foot = maxf(foot, (now[f].origin - raw[f].origin).length())
		if not last.is_empty():
			for h in ["hand_l", "hand_r"]: jump = maxf(jump, ((now[h].origin - last[h]) - (raw[h].origin - last_raw[h])).length())
			for h in ["lowerarm_l", "lowerarm_r"]: elbow = maxf(elbow, ((now[h].origin - last[h]) - (raw[h].origin - last_raw[h])).length())
	for h in ["lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]: last[h] = now[h].origin; last_raw[h] = raw[h].origin
	if t < 11.0: return false
	var c := "walking" if land else "swimming"
	# in a hard turn she looks over her shoulder and her chin comes down on the sleeve for a moment: that may press in, not go through
	ok("S1 %s, arms and hands keep out of jacket, pack, head and thighs: under 6 mm in 199 of 200 pictures, never over 10" % c, deep <= n / 200 and arms < 0.010, "%d of %d, worst %.0f mm" % [deep, n, arms * 1000.0])
	if land: ok("S3 walking, the feet stay where the walk put them", foot < 0.0005, "%.1f mm" % (foot * 1000.0))
	else: ok("S2 swimming, one leg keeps out of the other, under 6 mm", legs < 0.006, "%.0f mm" % (legs * 1000.0))
	ok("S4 %s, the room moves her smoothly: an elbow under 45 mm a tick, a hand under 90 (her own stroke does 60)" % c, elbow < 0.045 and jump < 0.090, "%.0f and %.0f mm" % [elbow * 1000.0, jump * 1000.0])
	print("     %s: %.2f ms a tick" % [c, us / 1000.0 / maxi(n, 1)])
	rig.queue_free()
	if land: print("suit room: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true
	_start(true); return false

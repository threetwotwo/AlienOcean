## M03: the camera in narrow places. Gary, 27 Dec 2026: "This camera work is a product of thalassa. Camera is supposed to zoom in in tight spaces especially tight hallways for
## cinematic effect". She swims through hallways and among sea fans: the lens comes close behind her where it is narrow, softly, stays behind her, and never darts in
## (nocut_camera.gd TIGHT PLACES). Headless, no picture.
##   Godot --headless --fixed-fps 60 --path engine/godot --script res://tests/test_camera_reef.gd [-- --fault] [--only R7] [--log f.csv]
##   every way: the lens comes nearer at IN m/s at most, never nearer than NEAR, never in a thing, she is hidden 0.3 s at most, it stays within ASIDE of straight behind her
##   R1 straight on past fans  R2, R3 slalom  R4 woods of fans  R5 turning on the spot  R6 one fan, then open water: far behind her again
##   R7 a hallway: close and with a narrower view inside, far again after it  R8 along one wall: no zoom, that is a reef she passes
##   R9 the same on foot, with a roof
##   --fault: the camera before (no feeling for a narrow place): darts, and no zoom in the hallway
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Body := preload("res://adapters/godot/player_body.gd")
const Rig := preload("res://adapters/godot/camera_rig.gd")
const Worlds := preload("res://tests/harness/test_worlds.gd")
const Motor := preload("res://core/m02_motor/player_motor.gd")
const IN := 3.0          # m/s the lens may come nearer to her: about as fast as she swims (before: 10 to 19)
const ASIDE := 30.0      # deg the lens may stand out of the line behind her (28 for a moment at the edge of a fan it slides round; 6 in open water)
const NEAR := 0.55         # m from her eye, for a moment while the lens rises over her (before: 0.2 to 0.3, her hair filled the picture)

var fault := false; var only := ""; var log_path := ""
var cases := []; var ci := -1; var cur := {}; var world: Node3D; var body; var cam; var env; var t := 0.0; var warm := 0; var rec := {}; var ok_n := 0; var csv := ""
var on_foot := false; var way := []; var wi := 0; var line := Vector3.FORWARD

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--fault": fault = true
			"--only": only = a[i + 1]
			"--log": log_path = a[i + 1]
	Engine.physics_ticks_per_second = 60; Engine.max_physics_steps_per_frame = 8
	var past := []; for k in 9: past.append([Vector3(0.62 if k % 2 else -0.62, D, -3.0 - 2.6 * k), 0.0 if k % 3 else 0.5])
	_case("R1 straight on past fans at her sides", past, [Vector3(0, D, -26)], 1.0)
	var bend := []; var fans := []
	for k in 7:
		var s := 1.0 if k % 2 else -1.0; bend.append(Vector3(s * 1.5, D, -3.0 - 3.4 * k)); fans.append([Vector3(s * 0.62, D, -3.0 - 3.4 * k), PI / 2.0 + 0.35 * s])
	_case("R2 slalom round fans, strokes", fans, bend, 1.0)
	_case("R3 slalom round fans on her jets", fans, bend, 2.0)
	for seed_ in 5:
		var g := RandomNumberGenerator.new(); g.seed = 310 + seed_; var wood := []; var to := []
		for x in range(-4, 5): for z in range(0, 14): wood.append([Vector3(x * 1.9 + g.randf_range(-0.45, 0.45), D, -2.5 - z * 1.9 + g.randf_range(-0.45, 0.45)), g.randf_range(0, PI)])
		for k in 8: to.append(Vector3(g.randf_range(-6, 6), D + g.randf_range(-0.3, 0.5), g.randf_range(-26, -3)))
		_case("R4 a wood of fans, way %d" % seed_, wood, to, 1.0 if seed_ % 2 == 0 else 1.6)
	_case("R6 round one fan, then open water: far behind her again", [[Vector3(0.62, D, -6.0), PI / 2.0 + 0.35]], [Vector3(-1.5, D, -2.6), Vector3(1.5, D, -6.0), Vector3(-1.5, D, -9.4), Vector3(-1.5, D, -22)], 1.0)
	_case("R5 she turns on the spot beside a fan", [[Vector3(0.95, D, 0.3), 0.3], [Vector3(-1.1, D, -0.4), 1.2]], [], 0.0)
	var hall := []; for k in 8: hall.append([Vector3(-0.8, D, -7.5 - k), PI / 2.0]); hall.append([Vector3(0.8, D, -7.5 - k), PI / 2.0])
	_case("R7 a hallway 1.5 m wide", hall, [Vector3(0, D, -26)], 1.0)
	var wall := []; for k in 14: wall.append([Vector3(-0.9, D, -5.5 - k), PI / 2.0])
	_case("R8 along one wall", wall, [Vector3(0, D, -26)], 1.0)
	var room := []; for k in 8: room.append([Vector3(-0.8, 1.2, -7.5 - k), PI / 2.0]); room.append([Vector3(0.8, 1.2, -7.5 - k), PI / 2.0])
	_case("R9 on foot through a hallway with a roof", room, [Vector3(0, 0, -26)], 1.0)

const D := -2.6
func _case(name: String, fans: Array, to: Array, push: float) -> void:
	if only == "" or name.contains(only): cases.append({"name": name, "fans": fans, "to": to, "push": push})

func _next() -> bool:
	ci += 1
	if ci >= cases.size(): return false
	cur = cases[ci]; world = Node3D.new(); root.add_child(world); on_foot = cur.name.begins_with("R9"); env = Worlds.build(world, "step", {"h": 0.01, "long": 80.0}) if on_foot else Worlds.build(world, "pool", {"start": Vector3(0, D, 0)})
	for f in cur.fans:
		var s := StaticBody3D.new(); var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(1.0, 1.7 if cur.name.begins_with("R4 ") and not cur.name.ends_with("4") else 3.4, 0.10); c.shape = b; s.add_child(c); world.add_child(s)
		s.global_transform = Transform3D(Basis(Vector3.UP, f[1]), f[0])
	if on_foot: Worlds.box(world, Vector3(0, 2.4, -11), Vector3(1.8, 0.2, 8))
	body = Body.new(); world.add_child(body); body.global_position = Vector3(0, D, 0) + (Vector3(0, -D + 0.05, 0) if on_foot else Vector3.ZERO)
	if not on_foot: body.motor.mode = Motor.Mode.SWIM
	cam = Rig.new(); world.add_child(cam); cam.exclude.append(body.get_rid()); cam.body = body
	if fault: cam.foresee = false
	t = 0.0; warm = 2; way = cur.to.duplicate(); wi = 0
	rec = {"in": 0.0, "round": 0.0, "near": 9.0, "hid": 0, "hid_most": 0, "inside": 0, "acc": 0.0, "darts": 0, "dart": false, "aside": 0.0, "hall": 9.0, "fov": 90.0, "open": 0.0, "fov_open": 0.0, "close": 0.0, "ticks": 0, "us": 0}
	return true

func _physics_process(dt: float) -> bool:
	if cur.is_empty() and not _next(): return _finish()
	if warm > 0: warm -= 1; return false
	var k = Packet.new(); var look := Vector2.ZERO; var p: Vector3 = body.global_position
	if way.is_empty(): look = Vector2(1.3 * sin(t * 0.7), 0.25 * cos(t))
	else:
		var d: Vector3 = way[mini(wi, way.size() - 1)] - p
		if d.length() < 0.7 or t - float(rec.get("since", 0.0)) > (22.0 if on_foot else 9.0): wi += 1; rec["since"] = t
		look = Vector2(clampf(-angle_difference(cam.yaw, atan2(-d.x, -d.z)) * 2.6, -1.7, 1.7), clampf((asin(clampf(d.normalized().y, -1, 1)) - cam.pitch) * 2.0, -0.8, 0.8))
		k.move = Vector2(0, minf(float(cur.push), 1.0)); k.thrust = clampf(float(cur.push) - 1.0, 0.0, 1.0)
	k.cam_yaw = cam.yaw; k.cam_pitch = cam.pitch
	var eye: Vector3 = body.eye_point(); cam.lie = 0.0 if on_foot else 1.0; cam.stand = 1.0 - cam.lie
	line = line.lerp(Vector3(-sin(cam.yaw) * cos(cam.pitch), sin(cam.pitch), -cos(cam.yaw) * cos(cam.pitch)), 1.0 - exp(-dt / 0.25)).normalized(); cam.lie_line = [] if on_foot else [eye - line * 0.55, line]
	body.tick(dt, k, env, t); t += dt; eye = body.eye_point()
	var us := Time.get_ticks_usec(); cam.tick(dt, eye, look, env.water_y(eye.x, eye.z, t) if env.level > -999.0 else -INF); rec.us += Time.get_ticks_usec() - us
	if t > 1.5: _check(eye, dt)
	if t > (40.0 if way.size() > 1 else 25.0 if on_foot else 20.0) or (not way.is_empty() and wi >= way.size()): _end()
	return false

func _check(eye: Vector3, dt: float) -> void:
	var r: Vector3 = cam.global_position - eye; var d := r.length()
	if rec.has("r"):
		var v: Vector3 = (r - rec.r) / dt; var closing := (float(rec.d) - d) / dt
		rec["in"] = maxf(rec["in"], closing); rec.round = maxf(rec.round, (v - r.normalized() * v.dot(r.normalized())).length())
		if rec.has("v"): rec.acc = maxf(rec.acc, (v - (rec.v as Vector3)).length() / dt)
		rec.v = v
		if closing > IN and not rec.dart: rec.darts += 1; rec.dart = true
		if closing < IN * 0.5: rec.dart = false
		if log_path != "": csv += "%s,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f\n" % [cur.name.left(2) + str(ci), t, d, cam.last.arm_pull, closing, v.length(), cam.core.close_in.x, cam.core.narrow, cam.core._rise.x, cam.core._duck.x, cam.core._early, cam.core._held, cam.core.safe]
	rec.r = r; rec.d = d; rec.near = minf(rec.near, d); rec.ticks += 1
	var back := Vector2(sin(cam.yaw), cos(cam.yaw)); rec.aside = maxf(rec.aside, absf(rad_to_deg(back.angle_to(Vector2(r.x, r.z)))) if Vector2(r.x, r.z).length() > 0.3 else 0.0)
	rec.close = maxf(rec.close, cam.core.close_in.x)
	if eye.z < -9.0 and eye.z > -14.0: rec.hall = minf(rec.hall, d); rec.fov = minf(rec.fov, cam.fov)
	if eye.z < -4.0 and eye.z > -6.0 or eye.z < -21.0: rec.open = maxf(rec.open, d); rec.fov_open = maxf(rec.fov_open, cam.fov)
	rec.end = d
	var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(eye, cam.global_position, 1, [body.get_rid()]); rec.hid = rec.hid + 1 if not space.intersect_ray(rq).is_empty() else 0; rec.hid_most = maxi(rec.hid_most, rec.hid)
	var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = 0.1; q.shape = sp; q.transform.origin = cam.global_position; q.exclude = [body.get_rid()]
	if not space.intersect_shape(q, 1).is_empty(): rec.inside += 1

func _end() -> void:
	var good: bool = rec["in"] <= IN and rec.near >= NEAR and rec.hid_most <= 18 and rec.inside == 0 and rec.aside <= ASIDE
	if cur.name.begins_with("R6"): good = good and rec.end > 2.0
	if cur.name.begins_with("R7") or on_foot: good = good and rec.hall < rec.open * 0.70 and rec.fov < rec.fov_open - 3.0 and rec.end > rec.open * 0.85
	if cur.name.begins_with("R8"): good = good and rec.close < 0.35
	ok_n += int(good)
	print("%s  %s  (%.0f s, way %d of %d; comes in at most %.1f m/s, %d darts, round her %.1f m/s, jerk %.0f m/s2, nearest %.2f m, hidden %d ticks, in a fan %d, aside %.0f deg, zoom %.2f, in the hall %.2f m of %.2f, view %.0f of %.0f deg, at the end %.2f m, %.0f us a tick)" % ["PASS" if good else "FAIL", cur.name, t, wi, way.size(), rec["in"], rec.darts, rec.round, rec.acc, rec.near, rec.hid_most, rec.inside, rec.aside, rec.close, rec.hall, rec.open, rec.fov, rec.fov_open, rec.end, rec.us / maxf(rec.ticks, 1)])
	world.queue_free(); world = null; cur = {}

func _finish() -> bool:
	print("M03 camera among sea fans: %d/%d PASS%s" % [ok_n, cases.size(), "  (planted fault run)" if fault else ""])
	if log_path != "": var f := FileAccess.open(log_path, FileAccess.WRITE); f.store_string("case,t,d,arm,closing,v,zoom,narrow,rise,duck,early,held,safe\n" + csv); f.close()
	return true

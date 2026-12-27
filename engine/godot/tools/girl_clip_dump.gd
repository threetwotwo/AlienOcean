## Girl clip dump 1.0.0 (25 Dec 2026): how her skin, suit and hair are bent in every picture of a scripted course, for tools/girl_light/clip.py, which measures where one part goes through another.
## No picture is drawn, so a course of half a minute takes seconds.
##   COURSE=turns  the course of tests/test_suit_room.gd in the water (11 s): full stick, two quick turns, sprint, stop
##   COURSE=swim  hang, swim, turn left, turn right, climb, dive, sprint, stop, hang (24 s)   |   land  stand, walk, turn left, turn right, stop, run, stop (14 s)
##   COURSE=ways  the stick to one side, to the other, back, forward to one side, stop, back to the other (14 s): she turns to where she goes
##   COURSE=jumps  sprint, two leaps, stop, two jumps from a stand, jog and leap (13 s)
##   OUT=file.bin  EVERY=4 (every n-th step of 1/60 s)
## Run: AO_GIRL_BODY=girl COURSE=swim OUT=/tmp/c.bin godot --headless --path . --fixed-fps 60 -s res://tools/girl_clip_dump.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const BASE := 4.4
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var rig: ActorRig; var water = Water.new(); var yaw := 0.0; var t := 0.0; var step := 0; var land := false; var to_ := 24.0; var f: FileAccess; var n := 0; var names: Array = []; var us := 0; var ush := 0; var usc := 0; var worst := 0

func _initialize() -> void:
	land = _env("COURSE", "swim") in ["land", "ways", "jumps"]; to_ = float(_env("TO", "14" if land else "24")); Engine.physics_ticks_per_second = 60
	if land:
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, BASE - 0.5, 0); root.add_child(b)
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, BASE + 0.05, 8) if land else Vector3(0, -6, 0), not land)
	f = FileAccess.open(_env("OUT", "/tmp/girl_clip.bin"), FileAccess.WRITE)

func _stick(s: float):
	var k = Packet.new(); var dt := 1.0 / 60.0
	if _env("COURSE", "") == "turns":
		if s > 1.0 and s < 9.0: k.move = Vector2(0, 1)
		if s > 3.0 and s < 4.5: yaw += 1.4 * dt
		if s > 5.0 and s < 6.5: yaw -= 1.4 * dt
		if s > 7.0 and s < 9.0: k.thrust = 1.0
	elif _env("COURSE", "") == "ways":
		if s > 0.5 and s < 8.6 or s > 9.4 and s < 12.0:
			var a := deg_to_rad(-90.0 if s < 2.5 else 90.0 if s < 4.6 else 180.0 if s < 6.4 else 45.0 if s < 8.6 else -135.0); k.move = Vector2(-sin(a), cos(a))
	elif _env("COURSE", "") == "jumps":
		if s > 0.5 and s < 5.2 or s > 9.4 and s < 12.0: k.move = Vector2(0, 1); k.thrust = 1.0 if s < 6.0 else 0.4
		for at in [2.6, 4.1, 6.6, 8.0, 10.8]: if s > at and s < at + 0.03: k.jump_pressed = true
	elif land:
		if s > 1.0 and s < 8.0 or s > 9.0 and s < 12.0: k.move = Vector2(0, 1)
		if s > 3.5 and s < 5.0: yaw += 1.3 * dt
		if s > 5.5 and s < 7.0: yaw -= 1.3 * dt
		if s > 9.0 and s < 12.0: k.thrust = 1.0
	else:
		if s > 4.0 and s < 20.0: k.move = Vector2(0, 0.8 if s < 7.0 else 1.0)
		if s > 7.0 and s < 9.0: yaw += 1.3 * dt
		if s > 9.5 and s < 11.5: yaw -= 1.6 * dt
		if s > 12.0 and s < 14.0: k.cam_pitch = 0.5
		if s > 14.0 and s < 16.0: k.cam_pitch = -0.5
		if s > 16.5 and s < 20.0: k.thrust = 1.0
	k.cam_yaw = yaw; return k

## how her cloth lies (suit_cloth.gd): knots, ways down, the planes between legs and in folds
static func _cloth(g) -> PackedFloat32Array:
	var o := PackedFloat32Array(); if g.cloth == null or not g.cloth.ok: return o
	for a in [g.cloth.out, g.cloth.axis, g.cloth.mid, g.cloth.fold, g.cloth.fold2]: for q in a: o.append_array([q.x, q.y, q.z, q.w])
	return o
## where she is, and how her backpack stands (girl_pack.gd state)
static func _pack(g) -> PackedFloat32Array:
	var at: Vector3 = g.skel.global_position; var o := PackedFloat32Array(); if g.pack == null: return o
	o.append_array([at.x, at.y, at.z]); o.append_array(g.pack.state(at)); return o
func _put(x: Transform3D) -> void:
	for c in [x.basis.x, x.basis.y, x.basis.z, x.origin]: f.store_float(c.x); f.store_float(c.y); f.store_float(c.z)

func _physics_process(dt: float) -> bool:
	rig.tick(dt, _stick(t), water, t); rig.draw(1.0); t += dt; step += 1
	var g = rig.mq.skin_body
	if g == null or g.hair == null: print("CLIP no light girl: AO_GIRL_BODY=girl?"); return true
	var sk: Skeleton3D = g.skel; var hs: Skeleton3D = g.hair.skel
	if n == 0 and names.is_empty():
		for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
		var head := JSON.stringify({"bones": names, "hair": hs.get_bone_count(), "every": int(_env("EVERY", "4")), "course": _env("COURSE", "swim"), "cloth": _cloth(g).size(), "pack": _pack(g).size()}).to_utf8_buffer(); f.store_32(head.size()); f.store_buffer(head)
	ush += g.hair.usec
	if g.cloth != null: usc += g.cloth.usec
	if g.room != null: us += g.room.usec; worst = maxi(worst, g.room.usec)
	if _env("DEEP", "") != "" and g.room != null: var w: Dictionary = g.room.worst(g.room.last); if w.arms > float(_env("DEEP", "0")): print("DEEP %.2f %.0f" % [t, w.arms * 1000.0])
	if step % int(_env("EVERY", "4")) == 0:
		f.store_float(t); var inv := sk.global_transform.affine_inverse()
		for i in names.size(): _put(sk.get_bone_global_pose(i) * (g.rest[names[i]] as Transform3D).affine_inverse() if g.rest.has(names[i]) else sk.get_bone_global_pose(i))
		var hx := inv * hs.global_transform; _put(hx); var J: int = g.hair.NJ
		for i in g.hair.n:
			for k in J: _put(hx * hs.get_bone_global_pose(1 + i * J + k) * Transform3D(Basis(), -g.hair.rest[i * (J + 1) + k]))
		for q in _cloth(g): f.store_float(q)
		for q in _pack(g): f.store_float(q)
		n += 1
	if t >= to_: print("CLIP ", n, " poses, ", Time.get_ticks_msec() / 1000, " s, room for the suit ", us / maxi(step, 1), " us a tick, worst ", worst, ", hair ", ush / maxi(step, 1), ", cloth ", usc / maxi(step, 1)); f.close(); return true
	return false

## Girl clip dump 1.0.0 (25 Dec 2026): how her skin, suit and hair are bent in every picture of a scripted course, for tools/girl_light/clip.py, which measures where one part goes through another.
## No picture is drawn, so a course of half a minute takes seconds.
##   COURSE=turns  the course of tests/test_suit_room.gd in the water (11 s): full stick, two quick turns, sprint, stop
##   COURSE=swim  hang, swim, turn left, turn right, climb, dive, sprint, stop, hang (24 s)   |   land  stand, walk, turn left, turn right, stop, run, stop (14 s)
##   COURSE=ways  the stick to one side, to the other, back, forward to one side, stop, back to the other (14 s): she turns to where she goes
##   COURSE=jumps  sprint, two leaps, stop, two jumps from a stand, jog and leap (13 s)
##   COURSE=touch  her hand runs along a wall on her left, then over a meadow under her, then along a wall on her right (24 s): her neck turns furthest there
##   COURSE=cave  under a roof, where she turns a shoulder up to it, then past the rims of four openings, now on her left, now on her right (24 s)
##   COURSE=flail  no game behind it: she hangs upright and her arms go through all a pair of arms can do (28 Dec 2026, Gary: "Make her do some poses with arms flailing about , elbows bent to see what needs fixing"),
##         FLAIL below, a second in each, then both arms turn like a windmill (26 s). Her body's own rules for calm limbs and for room between arm and trunk work on it as in the game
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
	if _env("COURSE", "") == "flail": to_ = float(_env("TO", "26"))
	if land:
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, BASE - 0.5, 0); root.add_child(b)
	if _env("COURSE", "") == "touch":
		for w: Array in [[-0.95, -5.5], [0.95, -21.5]]: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1, 6, 9); cs.shape = bx; b.add_child(cs); b.position = Vector3(w[0], -6, w[1]); root.add_child(b)
	if _env("COURSE", "") == "cave":
		var put: Array = [[Vector3(8, 1, 9), Vector3(0, -5.05, -7)]]
		for i in 4: var z := -14.0 - 3.5 * i; var m := 1.0 if i % 2 == 0 else -1.0; put.append_array([[Vector3(3, 6, 0.8), Vector3(-2.05 * m, -6, z)], [Vector3(3, 6, 0.8), Vector3(3.3 * m, -6, z)]])
		for w: Array in put: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = w[0]; cs.shape = bx; b.add_child(cs); b.position = w[1]; root.add_child(b)
	rig = ActorRig.new(); root.add_child(rig)
	if _env("COURSE", "") == "touch": rig.soft_top = func(p: Vector3, _r: float) -> Dictionary: return {"y": -6.35, "share": 0.7} if p.z < -9.0 and p.z > -17.5 else {}
	rig.spawn(Vector3(0, BASE + 0.05, 8) if land else Vector3(0, -6, 0), not land)
	f = FileAccess.open(_env("OUT", "/tmp/girl_clip.bin"), FileAccess.WRITE)

func _stick(s: float):
	var k = Packet.new(); var dt := 1.0 / 60.0
	if _env("COURSE", "") == "turns":
		if s > 1.0 and s < 9.0: k.move = Vector2(0, 1)
		if s > 3.0 and s < 4.5: yaw += 1.4 * dt
		if s > 5.0 and s < 6.5: yaw -= 1.4 * dt
		if s > 7.0 and s < 9.0: k.thrust = 1.0
	elif _env("COURSE", "") in ["touch", "cave"]:
		if s > 0.5: k.move = Vector2(0, 0.36)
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

## where the upper arm points, where the forearm points: out to its side, up, forward
const FLAIL := [["down", [0.2, -1, 0.05], [0.1, -1, 0.2]], ["out", [1, 0, 0], [1, 0, 0.15]], ["up", [0.55, 0.85, 0.05], [0.2, 1, 0.15]], ["on her head", [0.9, 0.5, 0.15], [-0.75, 0.65, 0]], ["muscles", [1, 0, 0], [0, 1, 0.1]], ["scarecrow", [1, 0.05, 0], [0, -1, 0.1]],
	["ahead", [0.1, 0, 1], [0.05, 0.05, 1]], ["hug", [0.2, -0.2, 1], [-1, 0.1, 0.3]], ["elbow shut", [0.4, -0.9, 0.1], [0.1, 0.95, 0.5]], ["elbows back", [0.35, -0.55, -0.75], [0.1, -0.1, 1]], ["behind", [0.35, -0.85, -0.4], [-0.75, -0.35, -0.35]], ["on her hips", [0.75, -0.65, -0.15], [-0.65, -0.55, 0.3]], ["down", [0.2, -1, 0.05], [0.1, -1, 0.2]]]
const EACH := 1.6; const FAR_ROUND := 1.7
static func _way(a: Array, sd: float) -> Vector3: return Vector3(a[0] * sd, a[1], -a[2]).normalized()
static func _frame(u: Vector3, v: Vector3) -> Basis: var h := u.cross(v).normalized(); return Basis(u, h, u.cross(h))
static func _flail(g, s: float) -> Dictionary:
	var p := {}; for b in g.BONES: p[b] = Transform3D(Basis(), Vector3(0, -6, 0)) * (g.rest[b] as Transform3D)
	for q: String in ["l", "r"]:
		var sd := -1.0 if q == "l" else 1.0; var i := mini(int(s / EACH), FLAIL.size() - 2); var k := smoothstep(0.62, 1.0, s / EACH - i); var u := _way(FLAIL[i][1], sd).slerp(_way(FLAIL[i + 1][1], sd), k); var v := _way(FLAIL[i][2], sd).slerp(_way(FLAIL[i + 1][2], sd), k)
		var mill := s - EACH * (FLAIL.size() - 1)
		if mill > 0.0: var a := mill * TAU / 1.6 + (0.0 if q == "l" else PI * smoothstep(0.0, 1.0, mill)); var r := Vector3(0.35 * sd, -cos(a), -sin(a)); u = u.slerp(r.normalized(), smoothstep(0.0, 0.5, mill)); v = v.slerp((r + 0.75 * Vector3(0, sin(a), -cos(a))).normalized(), smoothstep(0.0, 0.5, mill))
		var o := func(b: String) -> Vector3: return (g.rest[b + "_" + String(q)] as Transform3D).origin
		var u0: Vector3 = (o.call("lowerarm") - o.call("upperarm")).normalized(); var v0: Vector3 = (o.call("hand") - o.call("lowerarm")).normalized(); if absf(u.dot(v)) > 0.9995: v = (v + 0.03 * _way([0, 0, 1], sd)).normalized()
		var arm := _frame(u, v) * _frame(u0, v0).inverse(); var swing := Quaternion(u0, u); var own := swing.inverse() * arm.get_rotation_quaternion(); var round_ := wrapf(2.0 * atan2(Vector3(own.x, own.y, own.z).dot(u0), own.w), -PI, PI)      # an upper arm turns about itself by a right angle each way, no more: the elbow keeps its bend and points where it can
		if absf(round_) > FAR_ROUND: var less := Basis(u, clampf(round_, -FAR_ROUND, FAR_ROUND) - round_); arm = less * arm; v = less * v
		var up := clampf(rad_to_deg(asin(u.y)) + 10.0, 0.0, 90.0) / 90.0; var c: String = "clavicle_" + q; var cb := Basis(Vector3(0, 0, 1), sd * 0.42 * up) * Basis(Vector3.UP, sd * 0.25 * clampf(-u.z, -0.6, 1.0))      # the shoulder blade goes along when an arm goes high or far ahead
		var turn := {c: cb, "upperarm_" + q: arm, "lowerarm_" + q: _frame(v, u.cross(v).cross(v)) * _frame(v0, u0.cross(v0).cross(v0)).inverse()}
		var at := {c: (p[c] as Transform3D).origin}; at["upperarm_" + q] = at[c] + cb * (o.call("upperarm") - o.call("clavicle")); at["lowerarm_" + q] = at["upperarm_" + q] + turn["upperarm_" + q] * (o.call("lowerarm") - o.call("upperarm")); var w: Vector3 = at["lowerarm_" + q]
		for b in p:
			if not String(b).ends_with("_" + q): continue
			if turn.has(b): p[b] = Transform3D(turn[b] * (g.rest[b] as Transform3D).basis, at[b])
			elif b.begins_with("hand") or b.begins_with("index") or b.begins_with("middle") or b.begins_with("ring") or b.begins_with("pinky") or b.begins_with("thumb") or b.begins_with("lowerarm"): p[b] = Transform3D(turn["lowerarm_" + q] * (g.rest[b] as Transform3D).basis, w + turn["lowerarm_" + q] * ((g.rest[b] as Transform3D).origin - o.call("lowerarm")))
	return p

func _physics_process(dt: float) -> bool:
	var own := _env("COURSE", "") == "flail" and step > 2
	if own: rig.mq.skin_body.apply(_flail(rig.mq.skin_body, t))
	else: rig.tick(dt, _stick(t), water, t); rig.draw(1.0)
	t += dt; step += 1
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

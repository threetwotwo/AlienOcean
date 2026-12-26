## Girl joint dump 1.0.0 (26 Dec 2026): how every joint of the DRAWN girl moves, tick by tick (60 a second), for tools/girl_light/joints.py, which finds jumps, shakes and joints bent too far.
## No picture is drawn. The courses of girl_clip_dump.gd (swim turns land ways jumps) and:
##   COURSE=stairs  stand, up six steps, landing, down a slope, stop (13 s)   |   slope  the same hill from the other side
##   COURSE=shore  swim in, come out of the sea up a slope of 14 deg, stand, turn, back into the sea (26 s)
##   COURSE=hold  stand, take a rail, let go; take two sticks, let go; walk away (16 s)
##   COURSE=drift  swim, stop, hang, tap the stick, roll through sharp corners, back off (18 s)
##   OUT=file.bin   TO=seconds   AO_SUIT_ROOM=0 = without the suit's say, to see whose jump it is
## Run: AO_GIRL_BODY=girl COURSE=swim OUT=/tmp/j.bin godot --headless --path . --fixed-fps 60 -s res://tools/girl_joint_dump.gd
extends "res://tools/girl_clip_dump.gd"

const LONG := {"stairs": 13.0, "slope": 13.0, "shore": 26.0, "hold": 16.0, "drift": 18.0, "land": 14.0, "ways": 14.0, "jumps": 13.0, "turns": 11.0, "swim": 24.0}
var course := "swim"; var rail := Node3D.new(); var did := 0

func _solid(at: Vector3, size: Vector3, tip := 0.0) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx; b.add_child(cs); b.position = at; b.rotation.x = tip; root.add_child(b)

func _initialize() -> void:
	course = _env("COURSE", "swim")
	super._initialize(); to_ = float(_env("TO", str(LONG.get(course, 14.0)))); root.add_child(rail)
	if course in ["stairs", "slope", "hold"]:
		_solid(Vector3(0, BASE - 0.5, 0), Vector3(80, 1, 80)); rig.spawn(Vector3(0, BASE + 0.05, 8))
	if course in ["stairs", "slope"]: _hill(course == "slope")
	if course == "shore":
		var a := deg_to_rad(14.0); _solid(Vector3(0, 0, 0) - Vector3(0, cos(a), sin(a)) * 0.5, Vector3(40, 1, 40), a)      # the waterline lies at z = 0, the land towards -z
		_solid(Vector3(0, -5.5, 24), Vector3(40, 1, 16)); rig.spawn(Vector3(0, -1.6, 11), true)

func _hill(back: bool) -> void:      # the hill of girl_walk_film.gd
	var z := 5.6; var n_ := 6; var h := 0.17; var deep := 0.30; var top := n_ * h; var run := top / tan(deg_to_rad(18.0)); var flat := 1.5
	var zs := z - run - flat if back else z
	for i in n_: var hh := h * (i + 1); _solid(Vector3(0, BASE + hh * 0.5, zs - deep * ((n_ - 1 - i) if back else i) - deep * 0.5), Vector3(3, hh, deep))
	_solid(Vector3(0, BASE + top * 0.5, z - run - flat * 0.5 if back else z - deep * n_ - flat * 0.5), Vector3(3, top, flat))
	var tip := deg_to_rad(18.0) * (1.0 if back else -1.0); _solid(Vector3(0, BASE + top * 0.5, z - run * 0.5 if back else z - deep * n_ - flat - run * 0.5) - Vector3(0, cos(tip), sin(tip)) * 0.2, Vector3(3, 0.4, Vector2(run, top).length()), tip)

func _stick(s: float):
	if course in ["swim", "turns", "land", "ways", "jumps"]: return super._stick(s)
	var k = Packet.new()
	if course in ["stairs", "slope"]: k.move = Vector2(0, 1.0 if s > 1.0 and s < 11.0 else 0.0)
	elif course == "shore":
		k.move = Vector2(0, 1.0 if (s > 0.5 and s < 14.0) or (s > 16.0 and s < 25.0) else 0.0)
		if s > 16.0 and s < 18.0: yaw += PI / 2.0 / 60.0
	elif course == "hold": k.move = Vector2(0, -1.0 if s > 13.0 and s < 15.0 else 0.0)
	elif course == "drift":
		if s > 1.0 and s < 3.0: k.move = Vector2(0, 1)
		if s > 5.0 and s < 5.2 or s > 6.0 and s < 6.15: k.move = Vector2(0, 1)
		if s > 8.0 and s < 9.5: k.move = Vector2(1, 0)
		if s > 9.5 and s < 11.0: k.move = Vector2(-1, 0)
		if s > 11.0 and s < 12.5: k.move = Vector2(0, -1)
		if s > 13.5 and s < 15.0: k.move = Vector2(0.7, 0.7); k.thrust = 1.0
	k.cam_yaw = yaw; return k

func _grips(girl) -> void:
	if course != "hold": return
	var kind := -1 if t < 1.0 or t >= 5.0 and t < 7.0 or t >= 11.0 else 0 if t < 5.0 else 1
	if kind == did - 1: return
	did = kind + 1; rail.position = Vector3(0, BASE + 0.95, 7.6)
	if kind < 0: girl.let_go("L"); girl.let_go("R"); return
	for s in [-1.0, 1.0]:
		var g := {"kind": "bar", "at": [0.19 * s, 0, 0], "axis": [-s, 0, 0], "palm": [0, -0.6, -0.8], "r": 0.0145, "length": 0.4} if kind == 0 else {"kind": "stick", "at": [0.20 * s, -0.02, -0.02], "axis": [-0.137 * s, 0.975, -0.172], "palm": [-s, 0, 0], "r": 0.0165, "length": 0.115, "waves": [0.016, 0.016, 0.016, 0.016], "top": 0.064}
		girl.hold("L" if s < 0 else "R", g, rail)

func _physics_process(dt: float) -> bool:
	rig.tick(dt, _stick(t), water, t); rig.draw(1.0); t += dt; step += 1
	var g = rig.mq.skin_body
	if g == null: print("JOINTS no light girl: AO_GIRL_BODY=girl?"); return true
	_grips(g); var sk: Skeleton3D = g.skel
	if names.is_empty():
		for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
		var up := []; for i in names.size(): up.append(sk.get_bone_parent(i))
		var r := {}; for q in g.rest: var b: Transform3D = g.rest[q]; r[q] = [b.basis.x.x, b.basis.x.y, b.basis.x.z, b.basis.y.x, b.basis.y.y, b.basis.y.z, b.basis.z.x, b.basis.z.y, b.basis.z.z, b.origin.x, b.origin.y, b.origin.z]
		var head := JSON.stringify({"bones": names, "course": course, "rest": r}).to_utf8_buffer(); f.store_32(head.size()); f.store_buffer(head)
	f.store_float(t); var w := sk.global_transform; var m := rig.mode_name(); f.store_float(float(m.hash() % 100000)); if n == 0 or m != _mode: print("JOINTS %.2f mode %s" % [t, m]); _mode = m
	for i in names.size(): _put(w * sk.get_bone_global_pose(i))
	n += 1
	if t >= to_: print("JOINTS ", course, " ", n, " ticks, she ends at ", rig.centre(), " ", m); f.close(); return true
	return false
var _mode := ""

## Does her baggy suit's own movement (core/m04_body/suit_cloth.gd) stay in bounds and look like cloth? The player's stick swims her, then runs her on land, no picture is drawn, 20 seconds.
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_suit_cloth.gd [-- --fault]   (--fault = no end to how far the cloth may go: must fail)
## How it looks: tools/girl_clip_dump.gd + tools/girl_pose_film.gd; what goes through what: tools/girl_light/clip.py.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const SuitCloth := preload("res://core/m04_body/suit_cloth.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
var bad := 0; var fault := false; var rig: ActorRig; var land := false; var t := 0.0; var yaw := 0.0; var water = Water.new()
var was := PackedVector3Array(); var was2 := PackedVector3Array(); var over := 0.0; var hop := 0.0; var hops := 0; var seen := 0; var live := 0.0; var n := 0; var us := 0; var slow := [0.0, 0]; var fast := [0.0, 0]; var from := Vector3.ZERO
func ok(what: String, good: bool, val) -> void:
	print("PASS " if good else "FAIL ", what, ": ", val); if not good: bad += 1
## how far a knot is beyond what it may: farther than its slack, or deeper in than the padding, m
func _beyond(c: RefCounted) -> float:
	var w := 0.0
	for i in c.act.size(): w = maxf(w, maxf(c.d[i].length() - c.most[i], -c.d[i].dot(c.now_n[i]) - c.deep[i]))
	return w
func _initialize() -> void:
	fault = OS.get_cmdline_user_args().has("--fault"); Engine.physics_ticks_per_second = 60; _alone()
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, 3.9, 0); root.add_child(b); _start(false)
## the cloth without the game: the same sway at 20 and at 120 pictures a second, a wild shake, a jump to another place
func _alone() -> void:
	var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/girl/light/girl_bind.json")); if not bind.has("cloth"): return
	var ends := []
	for fps: int in [20, 60, 120]:
		var c := _new(bind); for k in fps * 2: _place(c, Transform3D(Basis(Vector3.UP, 0.5 * sin(k * TAU * 0.8 / fps)), Vector3(0, 0, -1.2 * k / fps)), 1.0 / fps)
		ends.append(c.d)
	var most := 0.0; for e: PackedVector3Array in [ends[0], ends[2]]: for i in e.size(): most = maxf(most, (e[i] - ends[1][i]).length())
	ok("C1 the same at 20, 60 and 120 pictures a second, under 8 mm", most < 0.008, "%.1f mm" % (most * 1000.0))
	var c := _new(bind); c.wild = fault; var worst := 0.0; var rng := RandomNumberGenerator.new(); rng.seed = 7
	for k in 240: _place(c, Transform3D(Basis(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized(), rng.randf() * 0.6), Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.3), [1.0 / 60.0, 1.0 / 144.0, 0.3][k % 3]); worst = maxf(worst, _beyond(c))
	ok("C2 shaken wildly, with pictures that stall, no knot goes past its slack", worst < 1e-5 and c.d[0].is_finite(), "%.2f mm over" % (maxf(worst, 0.0) * 1000.0))
	_place(c, Transform3D(Basis.IDENTITY, Vector3(50, 0, 0)), 1.0 / 60.0); var l := 0.0; for e: Vector3 in c.d: l = maxf(l, e.length())
	ok("C3 set down somewhere else it begins anew, at rest", l < 1e-6, "%.2f mm" % (l * 1000.0))
	var lie := []      # she sits still in a cabin: once it stands, once it drives at 5 m/s and turns
	for drives in [false, true]:
		c = _new(bind); var room := Transform3D.IDENTITY
		for k in 180:
			if drives: room = Transform3D(Basis(Vector3.UP, 0.6 * sin(k / 60.0)), Vector3(0, 0, -5.0 * k / 60.0))
			if not fault: c.ride(room)
			_place(c, room, 1.0 / 60.0, 1.0)
		var e := []; for q: Vector3 in c.d: e.append(room.basis.inverse() * q)
		lie.append(e)
	var off := 0.0; for i in lie[0].size(): off = maxf(off, (lie[0][i] - lie[1][i]).length())
	ok("C8 in a cabin that drives at 5 m/s and turns, the cloth lies as at rest, under half a millimetre off", off < 0.0005, "%.1f mm" % (off * 1000.0))
var _bones := {}
func _new(bind: Dictionary) -> RefCounted:
	var r := {}
	for b in bind.bones: var f: Dictionary = bind.bones[b]; r[b] = Transform3D(Basis(_v(f.x), _v(f.y), _v(f.z)), _v(f.o))
	_bones = {}; for b in r: _bones[b] = (r[b] as Transform3D).origin
	return SuitCloth.new(bind, r)
func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func _place(c: RefCounted, x: Transform3D, dt: float, air := 0.0) -> void:
	var m := []; m.resize(c.used.size()); m.fill(Transform3D(x.basis, Vector3.ZERO)); var at := {}; for b in _bones: at[b] = x.basis * _bones[b]
	c.step(m, x.origin, at, air, dt)
func _start(on_land: bool) -> void:
	land = on_land; t = 0.0; yaw = 0.0; was = PackedVector3Array(); was2 = PackedVector3Array(); over = 0.0; hop = 0.0; hops = 0; seen = 0; live = 0.0; n = 0; us = 0
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, 4.45, 8) if land else Vector3(0, -6, 0), not land)
func _physics_process(dt: float) -> bool:
	var k = Packet.new()
	if t > 1.0 and t < 8.0: k.move = Vector2(0, 1)
	if t > 3.0 and t < 4.5: yaw += 1.4 * dt
	if t > 5.0 and t < 8.0: k.thrust = 1.0
	k.cam_yaw = yaw; rig.tick(dt, k, water, t); rig.draw(1.0); t += dt; var g = rig.mq.skin_body
	if g == null or not ("cloth" in g) or g.cloth == null or not g.cloth.ok: print("FAIL no suit cloth: AO_GIRL_BODY=girl, a girl_bind.json with \"cloth\"?"); quit(1); return true
	var c: RefCounted = g.cloth; c.wild = fault; us += c.usec; var o: Vector3 = g.skel.global_position; var speed := (o - from).length() / dt; from = o
	if t > 0.5:
		n += 1; over = maxf(over, _beyond(c)); var m := 0.0; var s := 0.0
		for i in c.act.size():
			m = maxf(m, c.d[i].length())
			if not was2.is_empty(): var j: float = (c.d[i] - 2.0 * was[i] + was2[i]).length(); hop = maxf(hop, j); hops += int(j > 0.004); seen += 1
			if c.most[i] > 0.02: s += c.d[i].length()
		live = maxf(live, m); var kind := fast if speed > 1.8 else slow
		if not land: kind[0] += _flat(c); kind[1] += 1
		was2 = was; was = c.d.duplicate()
	if t < 9.0: return false
	var w := "running" if land else "swimming"
	ok("C4 %s, no knot goes past its slack" % w, over < 1e-5, "%.2f mm over" % (maxf(over, 0.0) * 1000.0))
	ok("C5 %s, the cloth moves: its liveliest place by 8 mm or more" % w, live > 0.008, "%.0f mm" % (live * 1000.0))
	ok("C6 %s, it never hops: a knot's step changes by over 4 mm in at most 1 of 100, never by over 15" % w, hops <= seen / 100 and hop < 0.015, "%.2f of 100, worst %.0f mm" % [100.0 * hops / maxi(seen, 1), hop * 1000.0])
	if not land: ok("C7 swimming fast the stream lays the padding against her: 2 mm slimmer all round than when she is slow, or more", fast[1] > 30 and fast[0] / maxi(fast[1], 1) < slow[0] / maxi(slow[1], 1) - 0.002, "%.1f mm slow, %.1f mm fast" % [1000.0 * slow[0] / maxi(slow[1], 1), 1000.0 * fast[0] / maxi(fast[1], 1)])
	print("     %s: %.2f ms a tick" % [w, us / 1000.0 / maxi(n, 1)]); rig.queue_free()
	if land: print("suit cloth: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true
	_start(true); return false
## how far out the cloth of trunk, sleeves and legs lies from its place, m, the mean
func _flat(c: RefCounted) -> float:
	var s := 0.0; for i in c.act.size(): s += c.d[i].dot(c.now_n[i])
	return s / maxi(c.act.size(), 1)

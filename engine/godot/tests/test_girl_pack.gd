## Does her backpack (adapters/godot/girl_pack.gd) breathe with her, hang on her straps and stay whole, whatever she does? No picture is drawn, 25 seconds.
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_pack.gd [-- --fault]   (--fault = its swing has no end and it feels the cabin's own way: must fail)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const Pack := preload("res://adapters/godot/girl_pack.gd")
const BUCKLES := [Vector3(0.0735, 0.1120, -0.0305), Vector3(-0.0735, 0.1120, -0.0305), Vector3(0.1150, 0.0585, -0.0335), Vector3(-0.1150, 0.0585, -0.0335)]      # as tools/girl_pack/pack.py BUCKLES, in the pack's own axes
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
var bad := 0; var fault := false; var rig: ActorRig; var land := false; var t := 0.0; var yaw := 0.0; var water = Water.new(); var us := 0; var n := 0
var near := []; var gap := [0.0, 0.0, 0.0, 0.0]; var swung := 0.0; var swayed := [0.0, 0.0]; var tip := [Vector3.INF, Vector3.INF]; var tip_v := Vector3.INF; var hop := 0.0; var way := [Vector3.INF, -Vector3.INF]; var opened := [9.0, 0.0]; var breath := [9.0, 0.0]
func ok(what: String, good: bool, val) -> void:
	print("PASS " if good else "FAIL ", what, ": ", val); if not good: bad += 1
func _initialize() -> void:
	fault = OS.get_cmdline_user_args().has("--fault"); Engine.physics_ticks_per_second = 60
	if not Pack.available(): print("FAIL no assets/girl/pack/pack_0.glb (tools/fetch_assets.py)"); quit(1); return
	_alone(); var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, 3.9, 0); root.add_child(b); _start(false)
func _new() -> Node3D: var p := Pack.new(); root.add_child(p); p.wild = fault; return p
func _alone() -> void:
	var p := _new(); var need := ["body", "shell", "ring", "lung", "fan", "loop", "prop_l", "prop_r", "petal_0", "petal_1", "petal_2", "petal_3", "petal_4"]; var lack := []; var tris := []
	for i in 3:
		var c := 0
		for q in p.part[i].values(): if q is MeshInstance3D: c += (q as MeshInstance3D).mesh.get_faces().size() / 3      # triangles
		tris.append(c)
		if i < 2: for q in need: if not p.part[i].has(q): lack.append("%d %s" % [i, q])
	ok("P1 all moving parts are there, near and middle", lack.is_empty(), lack); ok("P2 no more triangles than it may have: 36,000 near, 9,500 from 4.5 m, 1,300 from 13 m", tris[0] > 0 and tris[0] <= 36000 and tris[1] <= 9500 and tris[2] <= 1300 and tris[2] > 0, tris)
	var ends := []
	for fps: int in [20, 60, 120]:
		p = _new(); for k in fps * 2 + 1: p.step(Transform3D(Basis(Vector3.UP, 0.5 * sin(k * TAU * 0.8 / fps)), Vector3(0, 0, -1.2 * k / fps)), 1.0 / fps)
		ends.append([p.swing, p.tail_p[5], p.tail_p[11]])
	var a := 0.0; var b := 0.0
	for e in [ends[0], ends[2]]: a = maxf(a, absf(e[0] - ends[1][0])); b = maxf(b, maxf((e[1] - ends[1][1]).length(), (e[2] - ends[1][2]).length()))
	ok("P3 the same at 20, 60 and 120 pictures a second: swing within 1 degree, belt ends within 25 mm", rad_to_deg(a) < 1.0 and b < 0.025, "%.2f degrees, %.0f mm" % [rad_to_deg(a), b * 1000.0])
	p = _new(); var rng := RandomNumberGenerator.new(); rng.seed = 7; var over := 0.0; var long := 0.0; var deep := 0.0; var fine := true
	for k in 300:
		p.step(Transform3D(Basis(Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized(), rng.randf() * 0.6), Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.3), [1.0 / 60.0, 1.0 / 144.0, 0.3][k % 3]); over = maxf(over, maxf(maxf(p.swing - Pack.HANG_MAX, -p.swing), absf(p.sway) - Pack.SWAY_MAX)); fine = fine and p.tail_p[5].is_finite()
		for s in 2:
			for j in range(1, 6): long = maxf(long, absf(p.tail_p[s * 6 + j].distance_to(p.tail_p[s * 6 + j - 1]) - float(Pack.TAIL.seg))); var q: Vector3 = (p._was as Transform3D).affine_inverse() * p.tail_p[s * 6 + j]; deep = maxf(deep, float(p._lie(q)) - q.z)
	ok("P4 shaken wildly, with pictures that stall, it stays on its straps, the belt ends keep their length and stay out of her jacket", over < 1e-5 and long < 1e-4 and deep < 0.010 and fine, "%.2f degrees over, %.2f mm longer, %.1f mm deep" % [rad_to_deg(maxf(over, 0.0)), long * 1000.0, deep * 1000.0])
	p.step(Transform3D(Basis.IDENTITY, Vector3(50, 0, 0)), 1.0 / 60.0); ok("P5 set down somewhere else it begins anew, at rest", p.swing < 0.01 and p.tail_p[5].distance_to(p.tail_p[0]) < 0.1, "%.2f degrees" % rad_to_deg(p.swing))
	var lie := []      # she sits still in a cabin: once it stands, once it drives at 5 m/s and turns
	for drives in [false, true]:
		p = _new(); var room := Transform3D.IDENTITY; p.air = 1.0
		for k in 180:
			if drives: room = Transform3D(Basis(Vector3.UP, 0.6 * sin(k / 60.0)), Vector3(0, 0, -5.0 * k / 60.0))
			p.ride(room); p.step(room, 1.0 / 60.0)
		lie.append([p.swing, room.affine_inverse() * p.tail_p[5]])
	ok("P6 in a cabin that drives at 5 m/s and turns it hangs as at rest", absf(lie[0][0] - lie[1][0]) < 0.002 and (lie[0][1] - lie[1][1]).length() < 0.004, "%.2f degrees, %.1f mm off" % [rad_to_deg(absf(lie[0][0] - lie[1][0])), 1000.0 * (lie[0][1] - lie[1][1]).length()])
	for c in root.get_children(): if c.get_script() == Pack: c.free()
func _start(on_land: bool) -> void:
	land = on_land; t = 0.0; yaw = 0.0; near = []; tip = [Vector3.INF, Vector3.INF]; gap = [0.0, 0.0, 0.0, 0.0]; swung = 0.0; swayed = [0.0, 0.0]; tip_v = Vector3.INF; hop = 0.0; way = [Vector3.INF, -Vector3.INF]; opened = [9.0, 0.0]; breath = [9.0, 0.0]; us = 0; n = 0
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, 4.45, 8) if land else Vector3(0, -6, 0), not land)
## the points of her straps and belt that lie under each buckle, from her own model
func _under(g) -> void:
	for l: MeshInstance3D in g.lods:
		if not String(l.name).contains("suit") or not String(l.name).contains("LOD0"): continue
		for f in l.mesh.get_surface_count():
			var a: Array = l.mesh.surface_get_arrays(f); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var m := B.size() / V.size()
			for q: Vector3 in BUCKLES:
				var at: Vector3 = g.pack.home * q; var best := 9.0; var who := -1
				for i in V.size(): var d := V[i].distance_squared_to(at); if d < best: best = d; who = i
				var row := []
				for k in m: if W[who * m + k] > 0.0: row.append([l.skin.get_bind_name(B[who * m + k]) if l.skin.get_bind_name(B[who * m + k]) != &"" else g.skel.get_bone_name(l.skin.get_bind_bone(B[who * m + k])), W[who * m + k]])
				near.append([V[who], row, sqrt(best)])
func _physics_process(dt: float) -> bool:
	var k = Packet.new()
	if t > 1.0 and t < 7.0: k.move = Vector2(0, 1)
	if t > 3.0 and t < 4.5: yaw += 1.4 * dt
	if t > 5.0 and t < 7.0: k.thrust = 1.0
	k.cam_yaw = yaw; rig.tick(dt, k, water, t); rig.draw(1.0); t += dt; var g = rig.mq.skin_body
	if g == null or not ("pack" in g) or g.pack == null: print("FAIL she has no backpack: AO_GIRL_BODY=girl?"); quit(1); return true
	var p: Node3D = g.pack; p.wild = fault; us += p.usec; n += 1
	if near.is_empty(): _under(g)
	if t > 1.0:      # (she is set down first)
		swung = maxf(swung, p.swing); swayed = [minf(swayed[0], p.sway), maxf(swayed[1], p.sway)]; opened = [minf(opened[0], p.open), maxf(opened[1], p.open)]; breath = [minf(breath[0], p.breath), maxf(breath[1], p.breath)]
		var x: Transform3D = p._was; var q: Vector3 = x.affine_inverse() * p.tail_p[5]; way = [(way[0] as Vector3).min(q), (way[1] as Vector3).max(q)]
		if tip_v != Vector3.INF: var j: float = ((q - tip[0]) - tip_v).length(); hop = maxf(hop, j); if j > 0.010 and OS.get_environment("SAY") != "": print("hop %.0f mm at %.2f s, end at %s, was %s" % [j * 1000.0, t, q, tip[0]])
		if tip[0] != Vector3.INF: tip_v = q - tip[0]
		tip[0] = q
		for i in near.size():
			var at := Vector3.ZERO; for w in near[i][1]: at += (g._pose(w[0]) * (g.rest[String(w[0])] as Transform3D).affine_inverse() * (near[i][0] as Vector3)) * float(w[1])
			gap[i] = maxf(gap[i], absf((g.skel.global_transform * at).distance_to(p.global_transform * p.home * BUCKLES[i]) - float(near[i][2])))
	if t < 9.5: return false
	var w := "running" if land else "swimming"; var far: float = gap.max()
	ok("P7 %s, straps and belt stay in their buckles, within 14 mm" % w, near.size() == 4 and far < 0.014, gap.map(func(v): return "%.1f mm" % (v * 1000.0)))
	ok("P8 %s, it breathes with her" % w, breath[1] - breath[0] > 0.3, "breath from %.2f to %.2f" % breath)
	if land: ok("P9 on land the jets rest and the petals stay nearly shut", opened[1] < 0.35, "open %.2f to %.2f" % opened)
	else: ok("P9 swimming hard its petals open wide, resting they close", opened[0] < 0.25 and opened[1] > 0.6, "open %.2f to %.2f" % opened)
	ok("P10 %s, it moves by itself: its foot swings out 1 degree or more and 2 from side to side, a belt end 15 mm or more" % w, rad_to_deg(swung) > 1.0 and rad_to_deg(swayed[1] - swayed[0]) > 2.0 and ((way[1] - way[0]) as Vector3).length() > 0.015, "%.1f and %.1f degrees, %.0f mm" % [rad_to_deg(swung), rad_to_deg(swayed[1] - swayed[0]), ((way[1] - way[0]) as Vector3).length() * 1000.0])
	ok("P11 %s, the belt ends never hop: from one picture to the next their way changes by 20 mm at most" % w, hop < 0.020, "%.1f mm" % (hop * 1000.0))
	print("girl pack: ", w, ", ", us / maxi(n, 1), " us a tick"); rig.queue_free()
	if not land: _start(true); return false
	print("girl pack: ", "all pass" if bad == 0 else "%d FAIL" % bad); quit(1 if bad else 0); return true

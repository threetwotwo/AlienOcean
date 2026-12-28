## Her swim at fewer than 60 pictures a second (28 Dec 2026, Gary: "during mac runs i still see snapping jittering", "the girl"). Every other test draws one step of the game to a picture; the Mac draws about 30
## pictures a second, so a picture brings one step or two. This one runs in real time and makes each picture as long as the list says (tests/mac_frame_times.json, 16 to 38 ms; its turns of short and long came from
## how that ride was timed, the game's own pictures are more even: a hard case, kept as one), then looks at her as the game's own camera drew her. The old fault shows as well at an even 30, 33 or 36 ms (MF_EVEN).
##   U1 every joint of her body, hair and pack is drawn between the game's last two steps, seen from the lens: within 1 mm, 99 pictures of 100
##   U2 so is her jacket's cloth, which only her shader knows; U3 no picture is drawn raw (the smoother gave up)
##   U4 her steps do not know how the pictures fall: the same swim at 60 pictures a second and at these times ends with the same body and hair
## --fault: her finishing layers count by the picture's time again (as before 28 Dec): U4 must fail. MF_WHY=1: every picture where lens or hips leave their line; MF_EVEN=30: every picture 30 ms instead of the list
##   godot --headless --path . --script res://tests/test_mac_frames.gd [-- --fault]      (without --fixed-fps: the clock is real)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const STEPS := 900                   # 15 s of the game
var g: GameRoot; var fails := 0; var run := 0; var steps := 0; var times := []; var k := 0; var began := 0; var now := 0.0
var rows := []; var logs := [[], []]; var even := float(OS.get_environment("MF_EVEN")) if OS.has_environment("MF_EVEN") else 0.0

func check(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); fails += int(not ok)

## a swim with all of it: hanging still, ahead, a turn, faster, up, down, letting go
func _swim(t: float):
	var p = Packet.new()
	if t > 2.0 and t < 9.0: p.move = Vector2(0, 1)
	if t > 4.0 and t < 5.0: p.move = Vector2(0.9, 0.4)
	if t > 6.5 and t < 9.0: p.thrust = 1.0
	if t > 9.5 and t < 10.5: p.ascend = true
	if t > 11.0 and t < 12.0: p.move = Vector2(-1, 0)
	return p

func _initialize() -> void:
	var e := Eye.new(); e.look = _look; root.add_child(e); times = JSON.parse_string(FileAccess.get_file_as_string("res://tests/mac_frame_times.json")); _start.call_deferred()

func _start() -> void:
	g = GameRoot.new(); g.use_sea = false; g.schools = []; g.spawn_swim = true; g.spawn_feet = Vector3(0, 0.0, 0); g.bubbles_on = false; g.input_source = _swim
	root.add_child(g); g.ticked.connect(_ticked); steps = 0; k = 0; now = 0.0; rows = []; began = Time.get_ticks_usec()

class Eye extends Node:
	var look: Callable
	func _init() -> void: process_priority = 1000
	func _process(d: float) -> void: look.call(d)

func _skels() -> Array: return g.girl.mq.find_children("*", "Skeleton3D", true, false).filter(func(s) -> bool: return s.is_visible_in_tree())

func _hip() -> Vector3:
	var s: Skeleton3D = _skels()[0]; return s.global_transform * s.get_bone_global_pose(s.find_bone("pelvis")).origin

var at := []; var off := {}; var raw := 0; var cloth_go := []; var cloth_was := PackedVector4Array(); var sheets := []
## her jacket's cloth as its shader has it now
func _cloth() -> PackedVector4Array:
	var sb = g.girl.mq.skin_body
	return PackedVector4Array(sb.mats["suit"].get_shader_parameter("cloth_d")) if sb != null and sb.cloth != null and sb.cloth.ok else PackedVector4Array()
## everything of her that is drawn, seen from the lens, as this step left it
func _seen() -> Dictionary:
	var d := {}; var inv: Transform3D = g.cam.global_transform.affine_inverse()
	for s in _skels():
		var a := PackedVector3Array(); var x: Transform3D = inv * s.global_transform
		for i in s.get_bone_count(): a.append(x * s.get_bone_global_pose(i).origin * 1000.0)
		d[s.name] = a
	return d

func _ticked(_k: int) -> void:
	if run == 0 and "--fault" in OS.get_cmdline_user_args(): g.girl.mq.skin_body.by_picture = true
	steps += 1; at.append(_seen()); at = at.slice(-2)
	var c = _cloth(); sheets.append(c); sheets = sheets.slice(-2)
	if c.size() > 0:
		var m := 0.0
		if cloth_was.size() == c.size():
			for i in c.size(): m = maxf(m, Vector3(c[i].x - cloth_was[i].x, c[i].y - cloth_was[i].y, c[i].z - cloth_was[i].z).length() * 1000.0)
			cloth_go.append(m)
		cloth_was = c
	if steps % 30 != 0: return
	var a := PackedVector3Array()
	for s in _skels():
		for i in s.get_bone_count(): a.append(s.global_transform * s.get_bone_global_pose(i).origin)
	logs[run].append(a)

func _look(d: float) -> void:
	if g == null or not g.ready_done or steps < 1: return
	now += d; k += 1
	var row := {"t": now, "d": d, "steps": steps, "cam": g.cam.global_transform, "hip": _hip()}
	var inv: Transform3D = g.cam.global_transform.affine_inverse()
	for s in _skels():
		var a := PackedVector3Array(); var x: Transform3D = inv * s.global_transform
		for i in s.get_bone_count(): a.append(x * s.get_bone_global_pose(i).origin * 1000.0)
		row[s.name] = a
	rows.append(row)
	if at.size() == 2:
		var fr := Engine.get_physics_interpolation_fraction()
		if g.view._steps < 2: raw += 1
		if sheets.size() == 2 and sheets[0].size() == sheets[1].size() and sheets[1].size() > 0:
			var c := _cloth(); var w := 0.0
			for i in c.size(): var q: Vector4 = c[i] - (sheets[0][i] as Vector4).lerp(sheets[1][i], fr); w = maxf(w, Vector3(q.x, q.y, q.z).length() * 1000.0)
			if not off.has("cloth"): off["cloth"] = []
			off["cloth"].append(w)
		for n in at[1]:
			if not row.has(n) or not at[0].has(n) or at[0][n].size() != row[n].size(): continue
			var m := 0.0
			for i in row[n].size(): m = maxf(m, (row[n][i] as Vector3).distance_to((at[0][n][i] as Vector3).lerp(at[1][n][i], fr)))
			if not off.has(n): off[n] = []
			off[n].append(m)
	if steps >= STEPS: _done.call_deferred(); return
	var want: float = even if even > 0.0 else float(times[k % times.size()]) if run == 0 else 1000.0 / 60.0
	var left := want * 1000.0 - float(Time.get_ticks_usec() - began)
	if left > 0.0: OS.delay_usec(int(left))
	began = Time.get_ticks_usec()

func _done() -> void:
	if g == null: return
	var names := {}
	for s in _skels(): names[s.name] = s
	for n in names:
		var w := []; var all := []
		for i in names[n].get_bone_count(): w.append([0.0, 0.0, names[n].get_bone_name(i)])
		for r in range(2, rows.size() - 1):
			var a = rows[r - 1].get(n); var b = rows[r].get(n); var c = rows[r + 1].get(n)
			if a == null or b == null or c == null: continue
			var u: float = (rows[r].t - rows[r - 1].t) / maxf(rows[r + 1].t - rows[r - 1].t, 1e-6); var worst := 0.0
			for i in b.size():
				var q: Vector3 = (b[i] as Vector3) - (a[i] as Vector3).lerp(c[i], u); worst = maxf(worst, q.length())
				if q.length() > w[i][0]: w[i][0] = q.length(); w[i][1] = rows[r].t
			all.append(worst)
		all.sort(); w.sort_custom(func(x, y) -> bool: return x[0] > y[0])
		print("run %d %-12s off the line, mm: half %.2f, 95 of 100 %.2f, 99 of 100 %.2f, most %.2f | %s" % [run, n, all[all.size() / 2], all[int(all.size() * 0.95)], all[int(all.size() * 0.99)], all[-1], w.slice(0, 5).map(func(x) -> String: return "%s %.1f at %.2f" % [x[2], x[0], x[1]])])
	if OS.has_environment("MF_WHY"):
		for r in range(2, rows.size() - 1):
			var u: float = (rows[r].t - rows[r - 1].t) / maxf(rows[r + 1].t - rows[r - 1].t, 1e-6); var ca: Array = [-1, 0, 1].map(func(q) -> Transform3D: return rows[r + q].cam); var pe: Array = [-1, 0, 1].map(func(q) -> Vector3: return rows[r + q].hip)
			var co: Vector3 = (ca[1].origin - ca[0].origin.lerp(ca[2].origin, u)) * 1000.0; var po: Vector3 = (pe[1] - (pe[0] as Vector3).lerp(pe[2], u)) * 1000.0; var tu: float = rad_to_deg(ca[1].basis.get_rotation_quaternion().angle_to(ca[0].basis.get_rotation_quaternion().slerp(ca[2].basis.get_rotation_quaternion(), u)))
			if co.length() > 6.0 or po.length() > 6.0 or tu > 0.25: print("  why run %d t %.3f (%d steps, %.0f ms) camera %s mm %.2f deg | hips %s mm | %s" % [run, rows[r].t, rows[r].steps, rows[r].d * 1000.0, co.snappedf(0.1), tu, po.snappedf(0.1), g.girl.mode_name()])
	var worst_j := 0.0; var worst_c := 0.0
	for n in off:
		var a: Array = off[n]; a.sort(); var w: float = a[int(a.size() * 0.99)]
		if n == "cloth": worst_c = w
		else: worst_j = maxf(worst_j, w)
		print("run %d %s off its place between two steps, mm: half %.3f, 99 of 100 %.2f, most %.2f" % [run, n, a[a.size() / 2], a[int(a.size() * 0.99)], a[-1]])
	cloth_go.sort(); print("run %d: %d pictures drawn raw; the cloth moves in a step, mm: half %.2f, 99 of 100 %.2f, most %.2f" % [run, raw, cloth_go[cloth_go.size() / 2], cloth_go[int(cloth_go.size() * 0.99)], cloth_go[-1]] if cloth_go.size() else "no cloth")
	if run == 0: check("U1", worst_j < 1.0, "her joints are drawn between the last two steps: %.2f mm off, 99 pictures of 100" % worst_j); check("U2", worst_c < 0.1 and off.has("cloth"), "her jacket's cloth too: %.2f mm" % worst_c); check("U3", raw == 0, "%d pictures drawn raw" % raw)
	off = {}; raw = 0; at = []; sheets = []; cloth_go = []
	print("run %d: %d pictures, %d steps, %.1f s" % [run, rows.size(), steps, now])
	g.free(); g = null
	if run == 0: run = 1; _start(); return
	if logs[1].size() > 0:
		var most := 0.0; var at := 0
		for i in mini(logs[0].size(), logs[1].size()):
			for j in logs[0][i].size():
				var x: float = (logs[0][i][j] as Vector3).distance_to(logs[1][i][j])
				if x > most: most = x; at = i
		check("U4", most < 0.0005, "the same swim at these picture times and at 60 a second: %.1f mm apart at most, at %.1f s" % [most * 1000.0, (at + 1) * 0.5])
	quit(0 if fails == 0 else 1)

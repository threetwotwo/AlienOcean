## Her hands on things (core/m04_body/hand_grip.gd, arm_hold.gd): do her fingers really touch what she holds, bend only as fingers can, and stay on it while it moves?
## Works on the numbers alone, no picture, three seconds. Run: godot --headless --path . --script res://tests/test_girl_hands.gd [-- --fault=open|late|level|stiff|hollow]
extends SceneTree
const ArmHold := preload("res://core/m04_body/arm_hold.gd")
const DIR := "res://assets/girl/light/"
const THINGS := {"bar 29 mm": {"kind": "bar", "r": 0.0145, "length": 0.128}, "bar 20 mm": {"kind": "bar", "r": 0.010, "length": 0.12}, "bar 50 mm": {"kind": "bar", "r": 0.025, "length": 0.15},
	"handle 14 mm": {"kind": "pull", "r": 0.007, "length": 0.09}, "stick": {"kind": "stick", "r": 0.0165, "length": 0.115, "waves": [0.016, 0.016, 0.0155, 0.0155], "top": 0.064}}
var bad := 0; var fault := ""
func ok(what: String, good: bool, val) -> void:
	print("PASS " if good else "FAIL ", what, ": ", val); if not good: bad += 1
func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func _process(_d: float) -> bool: _run(); return true      # not before the tree stands

func _run() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--fault="): fault = a.get_slice("=", 1)
	var bind = JSON.parse_string(FileAccess.get_file_as_string(DIR + "girl_bind.json")) if FileAccess.file_exists(DIR + "girl_bind.json") else {}
	if not bind.has("hand"): print("FAIL her bind file has no hand (tools/girl_light/hands.py)"); quit(1); return
	var H := ArmHold.new(bind); ok("N0 the recorded hands are there", H.ready(), H.curves.keys())
	# N1 to N3: every hold by itself
	for k in THINGS:
		var g: Dictionary = THINGS[k]; var h: Dictionary = H.grip.close(g)
		if fault == "open": for f in h.fingers: h.fingers[f] *= 0.8
		var s: Array = H.grip.seat(g.kind, g.r); var worst := 0.0; var air := 0.0; var lim := 0.0
		for f in h.fingers:
			var a: Vector4 = h.fingers[f]; var bar := [s[0], s[1], float(g.waves[H.grip.FN.find(f)]) if g.has("waves") else float(g.r), 0.06]; var near := INF
			for i in [1, 2]: near = minf(near, H.grip._gap(f, a, i, bar))
			air = maxf(air, near); worst = maxf(worst, -near)
			for i in 3: lim = maxf(lim, maxf(H.grip.LIM[i].x - a[i + 1], a[i + 1] - H.grip.LIM[i].y))
		ok("N1 %s: every finger's skin is on it, no more than 1.5 mm off" % k, air < 0.0015, "%.1f mm" % (air * 1000.0))
		ok("N2 %s: and no more than 3 mm in it" % k, worst < 0.003, "%.1f mm" % (worst * 1000.0))
		ok("N3 %s: joints bend only as far as fingers do" % k, lim <= 0.01, "%.1f deg past" % lim)
	# N4 to N8: her arms go there, stay while the thing moves, and come back; both sides, at 20, 60 and 120 pictures a second
	var rest := {}
	for b in bind.bones: var f: Dictionary = bind.bones[b]; rest[b] = Transform3D(Basis(_v(f.x), _v(f.y), _v(f.z)), _v(f.o))
	var sh: Vector3 = rest["upperarm_l"].origin; var end := {}
	for fps: int in [20, 60, 120]:
		var A := ArmHold.new(bind); var part := Node3D.new(); root.add_child(part); var recs := {}
		for s in ["L", "R"]: var x := -1.0 if s == "L" else 1.0; recs[s] = {"kind": "bar", "at": [0.19 * x, 0, 0], "axis": [-x, 0, 0], "palm": [0, -0.6, -0.8], "r": 0.0145, "length": 0.3}
		var dt := 1.0 / fps; var off := 0.0; var fast := 0.0; var was := {}; var stretch := 0.0; var bend := 0.0; var left := 0.0; var vmax := 0.0; var pv := {}
		for i in int(7.0 * fps):
			var t := i * dt; var m := smoothstep(2.6, 3.2, t)
			part.position = Vector3(0, sh.y - 0.20 + 0.05 * sin(t * 2.9) * m, sh.z - 0.38 + 0.03 * sin(t * 2.0) * m); part.rotation = Vector3(0.1 * sin(t * 2.3) * m, 0, 0.12 * sin(t * 1.9) * m)
			if i == fps / 2: for s in recs: A.hold(s, recs[s], part)
			if i == int(4.5 * fps): for s in recs: A.let_go(s)
			var b := rest.duplicate(); A.step(b, dt)
			if fault == "late": part.position.y += 0.01
			for s in recs:
				var sd: String = "_" + s.to_lower(); var hx: Transform3D = b["hand" + sd]
				if A.holds(s): off = maxf(off, hx.origin.distance_to(A.grip.place(ArmHold._turned(ArmHold.world(recs[s], part.global_transform), A.now[s].turn, A.now[s].lean), s).origin)); bend = maxf(bend, rad_to_deg(hx.basis.y.angle_to(hx.origin - (b["lowerarm" + sd] as Transform3D).origin)))
				for q in [["upperarm", "lowerarm"], ["lowerarm", "hand"], ["hand", "index_01"], ["index_01", "index_02"], ["hand", "thumb_01"]]:
					stretch = maxf(stretch, absf((b[q[0] + sd] as Transform3D).origin.distance_to((b[q[1] + sd] as Transform3D).origin) - (rest[q[0] + sd] as Transform3D).origin.distance_to((rest[q[1] + sd] as Transform3D).origin)))
				for q in ["hand", "lowerarm", "middle_03"]:
					var p: Vector3 = (b[q + sd] as Transform3D).origin
					if was.has(q + sd): var v: float = p.distance_to(was[q + sd]) / dt; fast = maxf(fast, v)
					was[q + sd] = p
				if i == int(7.0 * fps) - 1: left = maxf(left, hx.origin.distance_to((rest["hand" + sd] as Transform3D).origin))
				if i == int(2.4 * fps): end[str(fps) + s] = (b["index_03" + sd] as Transform3D).origin
		ok("N4 at %d a second: the hand stays on the moving bar, under 1 mm" % fps, off < 0.001, "%.2f mm" % (off * 1000.0))
		ok("N5 at %d: no bone gets longer or shorter" % fps, stretch < 0.0015, "%.2f mm" % (stretch * 1000.0))
		ok("N6 at %d: no jump, nothing faster than 2.5 m/s" % fps, fast < 2.5, "%.2f m/s" % fast)
		ok("N7 at %d: the wrist bends less than 45 degrees" % fps, bend < 45.0, "%.0f deg" % bend)
		ok("N8 at %d: and after letting go she is as she was" % fps, left < 1e-4, "%.2f mm" % (left * 1000.0)); part.queue_free()
	_palms(bind, rest, sh)
	# N11: she changes her mind on the way, there and back, also with a grip that stands in a window
	for deep in [0.0, 0.12]:
		var A := ArmHold.new(bind); var fast := 0.0; var was := {}; var spin := 0.0; var last_q := {}
		var rec := {"kind": "bar", "at": Vector3(-0.19, sh.y - 0.20, sh.z - 0.36), "axis": [1, 0, 0], "palm": [0, -0.6, -0.8], "r": 0.0145, "length": 0.3, "through": deep}
		for i in 420:
			if i in [10, 110, 260]: A.hold("L", rec)
			if i in [60, 160, 230, 380]: A.let_go("L")
			var b := rest.duplicate(); A.step(b, 1.0 / 60.0)
			for q in ["hand_l", "middle_03_l", "thumb_03_l"]:
				var x: Transform3D = b[q]; if was.has(q): fast = maxf(fast, x.origin.distance_to(was[q]) * 60.0); spin = maxf(spin, Quaternion(x.basis.orthonormalized()).angle_to(last_q[q]) * 60.0)
				was[q] = x.origin; last_q[q] = Quaternion(x.basis.orthonormalized())
		ok("N11 changing her mind on the way, %s: no jump, under 2.5 m/s and 20 rad/s" % ("window" if deep > 0.0 else "free"), fast < 2.5 and spin < 20.0, "%.2f m/s, %.1f rad/s" % [fast, spin])
	# N12: her thumb stays out of the thing, also the soft skin at its root, on bars of every thickness, on the whole way there and back; and off the bar's feet
	for deep in [0.0, 0.12]:
		var A := ArmHold.new(bind); var G = A.grip; var worst := 0.0; var foot := 0.0; var at := ""; var low := ""
		for r in [0.010, 0.012, 0.0145, 0.0165, 0.018, 0.020, 0.0225, 0.025, 0.0275, 0.030]:
			var g := {"kind": "bar", "r": r, "length": 0.128 if r < 0.0175 else 0.15, "through": deep}; A.known["k"] = G.close(g); var s: Array = G.seat("bar", r); var top: float = g.length * 0.5 - G.FOOT - G.slide(g)
			for way in ["there", "hold", "back"]:
				for i in 31:
					var t: float = i / 30.0; var P: Array = G.thumb_pose(A._hand({"g": g, "key": "k", "way": way, "s": t, "held": t * 6.0}).thumb) if fault != "late" else G.thumb_pose(G.thumb_way(G.THUMB_OPEN, A.known["k"].thumb, [0, 0, 0, 0, 0], t))
					var away: float = A.apart(way, t, deep > 0.0); if away > 0.97: continue      # her whole arm is still on its way
					var d: Vector2 = G.thumb_in(P, [(s[0] as Vector3) + G.before(g, Vector3(0, 1, 0), s[1], s[2], away), s[1], r, 0.2, top])
					if d.x > worst: worst = d.x; at = "%.0f mm bar, %s %.2f" % [r * 2000.0, way, t]
					if d.y > foot and away < 0.02: foot = d.y; low = "%.0f mm bar, %s %.2f" % [r * 2000.0, way, t]
		ok("N12 thumb and its root, %s: no more than 3 mm in any bar from 20 to 60 mm, all the way" % ("window" if deep > 0.0 else "free"), worst < 0.003, "%.1f mm, %s" % [worst * 1000.0, at])
		ok("N13 and no more than 3 mm in the bar's foot, %s" % ("window" if deep > 0.0 else "free"), foot < 0.003, "%.1f mm, %s" % [foot * 1000.0, low])
	# N14: round a bar as thick as her grip her thumb lies up along it, as in a photograph of Gary's own hand; round a thin rod it closes over her fingers
	var L = ArmHold.new(bind).grip; var least := 90.0; var most := -90.0; var up_at := ""
	for r in [0.0145, 0.016, 0.018, 0.020, 0.0225]:
		var g := {"kind": "bar", "r": r, "length": 0.128 if r < 0.0175 else 0.15}; var u: Vector3 = L.seat("bar", r)[1]; var th: Array = L.close(g).thumb if fault != "level" else [-10.0, -51.0, 26.0, 58.0, 76.0]
		var up := 90.0 - rad_to_deg((L.thumb_pose(th)[1][2] as Basis).y.angle_to(u)); most = maxf(most, up)
		if up < least: least = up; up_at = "%.0f mm bar" % (r * 2000.0)
	ok("N14 her thumb points up along the bar, 8 to 50 degrees", least > 8.0 and most < 50.0, "%.0f (%s) to %.0f" % [least, up_at, most])
	# N15: an upright bar low and far before her, where the slant would tip her wrist by 40 degrees: she gives up as much of the slant as her wrist needs
	for z in [-0.36, -0.31, -0.26]:
		var A := ArmHold.new(bind); var part := Node3D.new(); root.add_child(part); part.position = Vector3(-0.223, sh.y - 0.22, sh.z + z); var b := {}
		A.hold("L", {"kind": "bar", "at": [0, 0, 0], "axis": [0, 1, 0], "palm": [1, 0, 0], "r": 0.0145, "length": 0.128, "turn": 10}, part)
		for i in 120:
			b = rest.duplicate(); A.step(b, 1.0 / 60.0)
			if fault == "stiff": A.now.L.lean = 1.0
		var hx: Transform3D = b["hand_l"]; var tip := rad_to_deg(asin((hx.origin - (b["lowerarm_l"] as Transform3D).origin).normalized().dot(hx.basis.x.normalized())))
		ok("N15 an upright bar %.0f cm before her shoulder: her wrist tips to the side less than 25 degrees" % (-z * 100.0), absf(tip) < 25.0, "%.0f deg, lean %.1f" % [tip, A.now.L.lean]); part.queue_free()
	# N16, on her finished body: the ball of the thumb fills as the thumb closes round a bar, only in that hand, and is gone in the open hand
	var G = load("res://adapters/godot/girl_model.gd").new(); root.add_child(G); var bar := Node3D.new(); root.add_child(bar); bar.position = Vector3(-0.17, sh.y - 0.12, sh.z - 0.27)
	if fault == "hollow": G.ball.clear()
	var full := {"l": 0.0, "r": 0.0}; var hop := 0.0; var last := 0.0; var held := 0.0; var other := 0.0; var seen := -1.0
	for i in 420:
		if i == 60: G.hold("L", {"kind": "bar", "at": [0, 0, 0], "axis": [0.3, 1, 0], "palm": [1, -0.3, 0], "r": 0.0145, "length": 0.128, "turn": 10}, bar)
		if i == 240: G.let_go("L"); held = G.swollen.l; other = G.swollen.r; seen = G.swell[0].get_blend_shape_value(G.swell[0].find_blend_shape_by_name("ball_l")) if not G.swell.is_empty() else -1.0
		G._t_last = float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second - 1.0 / 60.0; G.apply(rest.duplicate()); hop = maxf(hop, absf(G.swollen.l - last)); last = G.swollen.l
	ok("N16 the ball of her thumb fills round a bar, in that hand alone", held > 0.8 and other < 0.05 and absf(seen - held) < 0.01 and G.swell.size() == 2, "%.2f, the other hand %.2f, on %d meshes" % [held, other, G.swell.size()])
	ok("N16 it comes and goes softly, and is gone in the open hand", hop * 2.4 < 0.9 and last < 0.05, "skin moves %.1f mm at most in one picture, %.2f at the end" % [hop * 2.4, last]); G.queue_free(); bar.queue_free()
	ok("N9 the same hold at 20 and at 120 pictures a second", (end["20L"] as Vector3).distance_to(end["120L"]) < 0.002, "%.2f mm" % ((end["20L"] as Vector3).distance_to(end["120L"]) * 1000.0))
	ok("N10 left and right are mirrors", (end["60L"] as Vector3).distance_to(end["60R"] * Vector3(-1, 1, 1)) < 0.002, "%.2f mm" % ((end["60L"] as Vector3).distance_to(end["60R"] * Vector3(-1, 1, 1)) * 1000.0))
	print("girl hands: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)

func _palms(bind: Dictionary, rest: Dictionary, sh: Vector3) -> void:
	# N20: the bones in her palm: they are there, a free hand's cup goes as the fingers take hold (every hold was tried with the palm at rest), and comes back
	var A := ArmHold.new(bind); ok("N20 four bones in each palm", A.palm.size() == 8, A.palm.keys())
	var most := 0.0; var jump := 0.0; var pw := {}; var back := 0.0; var cupped := rest.duplicate()
	for k: String in A.palm:
		var turn := (rest[k] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(bind.palm.cup[k.get_slice("_", 1)]))), Vector3.ZERO) * (rest[k] as Transform3D).affine_inverse(); cupped[k] = turn * (rest[k] as Transform3D)
		for j in 3: var q := "%s_0%d_%s" % [k.get_slice("_", 1), j + 1, k.right(1)]; cupped[q] = turn * (rest[q] as Transform3D)
	for i in 420:
		if i == 10: A.hold("L", {"kind": "bar", "at": Vector3(-0.19, sh.y - 0.20, sh.z - 0.36), "axis": [1, 0, 0], "palm": [0, -0.6, -0.8], "r": 0.0145, "length": 0.3})
		if i == 230: A.let_go("L")
		var b := cupped.duplicate(); A.step(b, 1.0 / 60.0); if fault == "stiff": b["palm_ring_l"] = cupped["palm_ring_l"]
		for k: String in A.palm:
			if not k.ends_with("_l"): continue
			var rel: Transform3D = (b["hand_l"] as Transform3D).orthonormalized().affine_inverse() * (b[k] as Transform3D)
			if A.holds("L"): most = maxf(most, rel.basis.y.angle_to((A.palm[k] as Transform3D).basis.y))
			if pw.has(k): jump = maxf(jump, rad_to_deg(rel.basis.y.angle_to(pw[k])))
			pw[k] = rel.basis.y
			if i == 419: back = maxf(back, (b[k] as Transform3D).origin.distance_to((cupped[k] as Transform3D).origin))
	ok("N20 on the thing her palm lies as it was tried", rad_to_deg(most) < 0.2, "%.2f deg" % rad_to_deg(most)); ok("N20 it goes there softly, under 2 deg in a sixtieth", jump < 2.0, "%.2f deg" % jump); ok("N20 and comes back", back < 1e-4, "%.2f mm" % (back * 1000.0))

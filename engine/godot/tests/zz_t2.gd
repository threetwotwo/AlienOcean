## Her hands touch what she swims past (28 Dec 2026, Gary: "Feeling of graceful fingers, tactile. She wants to touch. The water. The grass. The surfaces."): past a wall on her right and one on her left, slowly
## and at her usual speed, low over the sand, and over a meadow; 24 seconds each.
##   T1 she touches: a hand's fingertips are on it (within 2 cm; in the grass 2 cm to 14 cm under its tips) for at least 1.2 s of every 10, and once for 0.8 s or longer
##   T2 no fingertip, knuckle or wrist goes further than 5 mm into anything hard
##   T3 lying there it is a hand, not a claw: at least three fingertips on it for half of that time, its palm toward it
##   T4 no hand jerks (30 mm out of line in a tick) and no finger snaps (900 deg/s) on the way there and back
##   T5 one hand at a time: the other arm swims on
##   T7 she looks where she reaches: her head turns to the spot (within 25 degrees) at two of three touches she looks at, and is under way to it (5 degrees) before her hand leaves the stroke; a fish she watches she goes on watching
##      (held down to the sand it is the other hand that comes, the one that rests there: limb_reflex.gd has its own look, tests/test_body_stress.gd)
##   T8 her fingertips lie quietly: on something hard no more than 4 mm nearer or further on average while her palm lies on it, though her hips roll and her ribs breathe
##   T9 the player sees it: through the game's own camera over her back her palm stands inside the picture (no lower than 0.97 of its height, for since T10 it trails beside her hip, not hidden behind her head or trunk) for four fifths of the time it
##      lies on something, the picture tilts to it no faster than 14 degrees a second, and never so far that more of her than her jacket stands in it (its lower edge no higher than 0.96)
##   T10 (Gary, 29 Dec 2026: "hand should only reach forward when stopping or almost stopping. otherwise it looks more natural for the hand the be behind, trailing, feeling, as she cruises along a surface.")
##      cruising, her wrist is behind her shoulder and her fingertips behind her wrist in 95 of 100 moments her palm lies on something
##   T11 when the stick is let go and she comes near a stop, it lies ahead of her shoulder, its fingers ahead of its wrist, in 80 of 100, and that for half a second at least
##   T6 at jet speed she touches nothing
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_touch.gd      planted fault: AO_GIRL_TOUCH=0 (her hands know only the stroke, main of 28 Dec): T1 must fail
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const Cam := preload("res://adapters/godot/camera_rig.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
static var TICK := int(OS.get_environment("TICK")) if OS.get_environment("TICK") != "" else 60      # (started with --fixed-fps the same)
const FLOOR := -40.0; const FROM := 2.5; const TO := 27.0; const STOPS := Vector2(15.5, 22.5); const GRASS := 0.35
## [name, where she starts, her stick, how much she holds herself down, what she passes ("wall": its x and which way it looks; "sand"; "grass"), jets]
const WAYS := [["a wall on her right, slowly", Vector3(19.45, -35, 0), 0.28, 0.0, ["wall", 19.95, -1.0], false], ["a wall on her left, at her usual speed", Vector3(60.9, -35, 0), 0.55, 0.0, ["wall", 60.45, 1.0], false],
	["low over the sand", Vector3(-60, -39.4, 0), 0.33, 0.3, ["sand"], false], ["over a meadow", Vector3(-80, -39.2, 0), 0.33, 0.0, ["grass"], false], ["a wall, with her jets", Vector3(99.45, -35, 0), 1.0, 0.0, ["wall", 99.95, -1.0], true],
	["under a roof", Vector3(140, -35, 0), 0.33, 0.0, ["rock"], false], ["through openings", Vector3(160, -35, 0), 0.40, 0.0, ["rock"], false], ["in a tunnel", Vector3(180, -35, 0), 0.33, 0.0, ["rock"], false], ["along rough rock", Vector3(200, -35, 0), 0.33, 0.0, ["rock"], false],
	["past the rim of openings", Vector3(220, -35, 0), 0.36, 0.0, ["rock"], false]]
var solids: Array = []
## rough rock on her right from x = 200: how far its face stands out at (y, z), 6 cm swells a metre and more apart with 2.5 cm knobs on them; its mesh has a corner every 4 cm
func _knobs(y: float, z: float) -> float: return 0.06 * sin(z * 4.3 + 0.8 * sin(y * 2.1)) * cos(y * 3.1 + 0.4) + 0.025 * sin(z * 12.7 + y * 5.0) * sin(y * 13.9 - z * 3.0)
func _rough() -> void:
	var f := PackedVector3Array(); var c := 0.04; var at := func(i: int, j: int) -> Vector3: var y := -36.6 + c * j; var z := 1.0 - c * i; return Vector3(200.52 - _knobs(y, z), y, z)
	for i in 840: for j in 80: f.append_array([at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1), at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1)])
	var b := StaticBody3D.new(); var n := CollisionShape3D.new(); var m := ConcavePolygonShape3D.new(); m.set_faces(f); n.shape = m; b.add_child(n); root.add_child(b)
var girls: Array[Dictionary] = []; var water := Water.new(); var t := 0.0; var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1
func _box(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = size; c.shape = x; b.add_child(c); b.position = at; root.add_child(b); solids.append([at, size * 0.5])
## m from the nearest of all the boxes (below 0: in it), and the way out of it
func _solid(p: Vector3) -> float:
	if p.x > 195.0 and p.x < 205.0: var e := 0.02; var h := _knobs(p.y, p.z); return (200.52 - h - p.x) / sqrt(1.0 + pow((_knobs(p.y + e, p.z) - h) / e, 2.0) + pow((_knobs(p.y, p.z + e) - h) / e, 2.0))
	var m := INF
	for q: Array in solids:
		var d: Vector3 = (p - (q[0] as Vector3)).abs() - (q[1] as Vector3); m = minf(m, d.max(Vector3.ZERO).length() + minf(maxf(d.x, maxf(d.y, d.z)), 0.0))
	return m
func _way_out(p: Vector3) -> Vector3: var e := 0.002; return Vector3(_solid(p + Vector3(e, 0, 0)) - _solid(p - Vector3(e, 0, 0)), _solid(p + Vector3(0, e, 0)) - _solid(p - Vector3(0, e, 0)), _solid(p + Vector3(0, 0, e)) - _solid(p - Vector3(0, 0, e))).normalized()

func _initialize() -> void:
	Engine.physics_ticks_per_second = TICK
	_box(Vector3(400, 1, 400), Vector3(0, FLOOR - 0.5, 0)); _box(Vector3(1, 12, 160), Vector3(20.45, -34, -70)); _box(Vector3(1, 12, 160), Vector3(59.95, -34, -70)); _box(Vector3(1, 12, 160), Vector3(100.45, -34, -70))
	_box(Vector3(8, 1, 60), Vector3(140, -34.05, -28))
	for i in 12: var z := -4.0 - 4.0 * i; _box(Vector3(3, 6, 0.6), Vector3(160 - 2.05, -35, z)); _box(Vector3(3, 6, 0.6), Vector3(160 + 2.05, -35, z)); _box(Vector3(1.1, 2, 0.6), Vector3(160, -33.45, z)); _box(Vector3(1.1, 2, 0.6), Vector3(160, -36.65, z))
	for i in 12: var z := -4.0 - 4.0 * i; _box(Vector3(3, 6, 0.8), Vector3(220 - 2.05, -35, z)); _box(Vector3(3, 6, 0.8), Vector3(220 + 3.3, -35, z)); _box(Vector3(2.6, 2, 0.8), Vector3(220.6, -32.6, z)); _box(Vector3(2.6, 2, 0.8), Vector3(220.6, -37.3, z))
	_box(Vector3(1, 4, 60), Vector3(180 - 1.05, -35, -28)); _box(Vector3(1, 4, 60), Vector3(180 + 1.05, -35, -28)); _box(Vector3(3, 1, 60), Vector3(180, -34.05, -28))
	_rough()
	var only := OS.get_environment("ONLY")      # (e.g. 0,3: only these ways, so that several run at once)
	for i in WAYS.size():
		if only != "" and not str(i) in only.split(","): continue
		var g := ActorRig.new(); root.add_child(g)
		if WAYS[i][4][0] == "grass": g.soft_top = func(_p: Vector3, _r: float) -> Dictionary: return {"y": FLOOR + GRASS, "share": 0.7}
		g.spawn(WAYS[i][1] + (Vector3(0, 0, -float(OS.get_environment("SHIFT"))) if OS.get_environment("SHIFT") != "" else Vector3.ZERO), true); var c := Cam.new(); c.body = g.body; root.add_child(c); girls.append({"cam": c, "seen": 0, "cruise": Vector2.ZERO, "stop": Vector2.ZERO, "lay": 0, "tilts": 0.0, "edge": 9.0, "rig": g, "way": WAYS[i], "L": _hand(), "R": _hand(), "both": 0.0, "v": 0.0, "n": 0, "looks": [], "had": "", "l": {}, "tips": []})
func _hand() -> Dictionary: return {"at": [], "on": 0.0, "run": 0.0, "longest": 0.0, "three": 0.0, "palm": 0.0, "in": 0.0, "jerk": 0.0, "snap": 0.0, "mcp": []}
## m from p out to what she passes (below 0: in it), and its way out
func _off(p: Vector3, what: Array) -> float: return minf(p.y - FLOOR, (what[1] - p.x) * -what[2] if what[0] == "wall" else _solid(p) if what[0] == "rock" else INF)

## nothing of her own between the lens and p: her head (a ball), her trunk and hips (a capsule)
func _clear(from: Vector3, p: Vector3, skel: Dictionary) -> bool:
	var hd: Vector3 = (skel.head as Transform3D) * Vector3(0, 0.10, 0); var a: Vector3 = (skel.spine_03 as Transform3D).origin; var b: Vector3 = (skel.pelvis as Transform3D).origin
	var to := Geometry3D.get_closest_points_between_segments(from, p, a, b); return hd.distance_to(Geometry3D.get_closest_point_to_segment(hd, from, p)) > 0.13 and to[0].distance_to(to[1]) > 0.11

func _physics_process(dt: float) -> bool:
	for q in girls:
		var g: ActorRig = q.rig; var w: Array = q.way; var k = Packet.new(); var what: Array = w[4]
		if t > 1.0 and (w[5] or t < STOPS.x or t > STOPS.y): k.move = Vector2(0, w[2]); k.descend_amount = w[3]; k.thrust = 1.0 if w[5] else 0.0
		if w[0] == "under a roof": k.cam_pitch = float(OS.get_environment("UP")) if OS.get_environment("UP") != "" else 0.25
		if OS.get_environment("DUMP") != "" and g.brig.reflex: g.brig.reflex.dbg = t > OS.get_environment("DUMP").split_floats(":")[0] and t < OS.get_environment("DUMP").split_floats(":")[1]
		g.tick(dt, k, water, t); g.draw(1.0)
		var c: Cam = q.cam; var tl: float = c.tilt.x; c.lie = g.lie_share(); c.lie_line = g.lie_line(); c.stand = g.stand_share(); c.touch_at = g.touching(); c.hem = g.jacket_hem(); c.yaw = k.cam_yaw; c.pitch = k.cam_pitch; c.tick(dt, g.eye_point(), Vector2.ZERO, 0.0); q.tilts = maxf(q.tilts, absf(c.tilt.x - tl) / dt)
		if c.tilt.x > 0.01:
			for je: Vector3 in c.hem: if not c.is_position_behind(je): q.edge = minf(q.edge, c.unproject_position(je).y / root.size.y)
		if t < FROM: continue
		if OS.get_environment("DUMP") != "":
			var dd := OS.get_environment("DUMP").split_floats(":"); var sk2: Dictionary = g.pose.skel; var rf = g.brig.reflex
			if t >= dd[0] and t <= dd[1]:
				var ep := g.eye_point(); var sp3: Vector3 = (sk2.spine_03 as Transform3D).origin; var o2 := "D %.3f eye(%.3f %.3f %.3f) sp(%.3f %.3f %.3f)" % [t, ep.x - w[1].x, ep.y - w[1].y, ep.z, sp3.x - ep.x, sp3.y - ep.y, sp3.z - ep.z]
				for s2: String in ["L", "R"]: var ho: Vector3 = (sk2["hand_" + s2.to_lower()] as Transform3D).origin - sp3; o2 += " %s(%.3f %.3f %.3f) rf %s %.2f tk %.2f" % [s2, ho.x, ho.y, ho.z, rf.hands[s2].kind if rf else "-", rf.hands[s2].w if rf else 0.0, rf.taken.get(s2, 0.0) if rf else 0.0]
				o2 += " ps %.2f room %.2f busy %.2f asw %.2f u %.2f lift %s" % [g.brig.ps_w, g.brig._ps_room, g.brig._ps_busy, g.brig._as_w, g.brig._as_u, str(g.brig._ps.lift) if g.brig._ps else "-"]
				for kk in g.brig.dbg_tr: o2 += " %s%.3v" % [kk, g.brig.dbg_tr[kk][1]]
				print(o2)
		if int(OS.get_environment("SAY")) > 0 and Engine.get_physics_frames() % int(OS.get_environment("SAY")) == 0: _tell(q)
		var skel: Dictionary = g.pose.skel; var n := Vector3(what[2], 0, 0) if what[0] == "wall" else Vector3.UP; q.v += (g.body.motor.swimmer.vel as Vector3).length(); q.n += 1; var on := {}
		for sd: String in ["L", "R"]:
			var h: Dictionary = q[sd]; var d: Dictionary = g.brig.fingers.dbg.get(sd, {}); if d.is_empty(): continue
			var hx: Transform3D = skel["hand_" + sd.to_lower()]; var tips: Array = d.pts.slice(0, 4).map(func(f): return f[3]); var there := 0; h["in"] = minf(h["in"], _off(hx.origin, what))
			for f: Array in d.pts: for p: Vector3 in f: h["in"] = minf(h["in"], _off(p, what))
			for p: Vector3 in tips:
				var o: float = GRASS + FLOOR - p.y if what[0] == "grass" else _off(p, what); there += 1 if (o >= 0.02 and o <= 0.14 if what[0] == "grass" else o < 0.02) else 0
			on[sd] = there >= 1; h.at = (h.at + [hx.origin - (skel.spine_03 as Transform3D).origin]).slice(-3); if h.at.size() == 3: h.jerk = maxf(h.jerk, (h.at[2] - 2.0 * h.at[1] + h.at[0]).length() * 1000.0)
			if OS.get_environment("JERK") != "" and h.at.size() == 3:
				var jj: float = (h.at[2] - 2.0 * h.at[1] + h.at[0]).length() * 1000.0; var sp := 0.0
				for i in h.mcp.size(): sp = maxf(sp, absf(d.mcp[i] - h.mcp[i]) / dt)
				var inn := 0.0
				var wh := ""
				for fi in d.pts.size(): for pi in d.pts[fi].size(): var oo := _off(d.pts[fi][pi], what); if oo < inn: inn = oo; wh = "f%d.%d" % [fi, pi]
				if inn < -0.005: print("IN %s t %.3f %.0f mm kind %s at %s" % [sd, t, inn * 1000, g.brig.along.kind[sd], wh])
				if jj > 20.0 or sp > 800.0:
					var la = g.brig.get("limbs"); print("JERK %s t %.3f %d mm finger %d z %.2f limb %s" % [sd, t, roundi(jj), roundi(sp), g.eye_point().z, str(la.w) if la != null and la.get("w") != null else "?"]); _tell(q)
			for i in h.mcp.size(): h.snap = maxf(h.snap, absf(d.mcp[i] - h.mcp[i]) / dt)
			h.mcp = (d.mcp as Array).duplicate()
			if on[sd]: h.on += dt; h.run += dt; h.longest = maxf(h.longest, h.run); h.three += dt if there >= 3 else 0.0; h.palm += dt * hx.basis.z.normalized().dot(n if what[0] != "rock" else _way_out(hx * Vector3(0, 0.07, 0)))
			else: h.run = 0.0
		if on.get("L", false) and on.get("R", false): q.both += dt
		var a = g.brig.along; var hd: Transform3D = g.pose.headMat
		if not a.look.is_empty():
			var off := rad_to_deg((-hd.basis.z).normalized().angle_to((a.look.pos - hd.origin).normalized()))
			if (q.l as Dictionary).is_empty(): q.l = {"from": off, "least": off, "before": -1.0}
			q.l.least = minf(q.l.least, off)
			if a.hand != "" and q.l.before < 0.0: q.l.before = q.l.from - off
		elif not (q.l as Dictionary).is_empty():
			if q.l.before >= 0.0 or q.l.before < -1.0: q.looks.append(q.l)
			q.l = {}
		if a.hand != "" and a.palm[a.hand] > 0.6:
			var hw: Transform3D = skel["hand_" + a.hand.to_lower()]; var fwd := Vector3(0, 0, -1); var lies := (hw.origin - (skel["upperarm_" + a.hand.to_lower()] as Transform3D).origin).dot(fwd); var points := hw.basis.y.dot(fwd)
			if a.back > 0.95: q.cruise += Vector2(1.0 if lies < -0.05 and points < 0.0 else 0.0, 1.0) * dt
			elif a.back < 0.30 and what[0] != "sand": q.stop += Vector2(1.0 if lies > 0.0 and points > 0.0 else 0.0, 1.0) * dt
			var pm: Vector3 = (skel["hand_" + a.hand.to_lower()] as Transform3D) * Vector3(0, 0.07, 0); var uv: Vector2 = c.unproject_position(pm) / Vector2(root.size); q.lay += 1; if what[0] == "rock": uv.x = 0.5 + (uv.x - 0.5) * (float(root.size.x) / root.size.y) / (16.0 / 9.0)      # (run without a window the picture is square, the player's is 16 to 9)
			q.seen += 1 if uv.y < 0.97 and uv.x > 0.0 and uv.x < 1.0 and not c.is_position_behind(pm) and _clear(c.global_position, pm, skel) else 0
		if a.hand != "" and a.palm[a.hand] > 0.6 and what[0] != "grass": q.tips.append((g.brig.fingers.dbg[a.hand].pts.slice(0, 4) as Array).map(func(f): return _off(f[3], what)))
	t += dt
	if t < TO: return false
	for q in girls:
		var n: String = q.way[0]; var L: Dictionary = q.L; var R: Dictionary = q.R; var on: float = L.on + R.on; var hard: bool = q.way[4][0] != "grass"; var span := TO - FROM
		if q.way[5]: _say(on < 0.05, "T6 %s: touching for %.2f s at %.1f m/s (0)" % [n, on, q.v / q.n])
		else:
			_say(on * 10.0 / span >= 1.2 and maxf(L.longest, R.longest) >= 0.8, "T1 %s: fingertips on it %.1f s of 10 (1.2), the longest %.1f s (0.8), at %.1f m/s" % [n, on * 10.0 / span, maxf(L.longest, R.longest), q.v / q.n])
			_say(L.three + R.three >= 0.5 * on and L.palm + R.palm >= 0.5 * on, "T3 %s: three fingers or more for %d %% of that (50), palm to it %.2f (0.5)" % [n, roundi(100.0 * (L.three + R.three) / maxf(on, 1e-3)), (L.palm + R.palm) / maxf(on, 1e-3)])
			var seen: Array = (q.looks as Array).filter(func(x): return x.least <= 25.0); var led: Array = (q.looks as Array).filter(func(x): return x.before >= 5.0)
			if q.way[4][0] != "sand": _say(q.looks.size() > 0 and seen.size() * 3 >= q.looks.size() * 2 and led.size() * 3 >= q.looks.size() * 2, "T7 %s: %d touches she looks at, her head goes to %s deg from the spot (25), and has turned %s deg as her hand sets out (5)" % [n, q.looks.size(), ", ".join(q.looks.map(func(x): return str(roundi(x.least)))), ", ".join(q.looks.map(func(x): return str(roundi(x.before))))])
			if hard and q.way[4][0] != "sand":
				var m := 0.0; var wob := 0.0; for f: Array in q.tips: for x: float in f: m += x / (4.0 * q.tips.size())
				for f: Array in q.tips: for x: float in f: wob += absf(x - m) / (4.0 * q.tips.size())
				_say(q.tips.size() > 0 and wob <= 0.004, "T8 %s: fingertips %.0f mm off it, %.1f mm more or less (4)" % [n, m * 1000.0, wob * 1000.0])
			_say(q.cruise.y > 1.0 and q.cruise.x >= 0.95 * q.cruise.y, "T10 %s: cruising, her hand trails behind her in %d %% of %.1f s it lies there (95)" % [n, roundi(100.0 * q.cruise.x / maxf(q.cruise.y, 0.01)), q.cruise.y])
			if q.way[4][0] != "sand": _say(q.stop.y > 0.5 and q.stop.x >= 0.8 * q.stop.y, "T11 %s: near a stop it reaches ahead in %d %% of %.1f s (80)" % [n, roundi(100.0 * q.stop.x / maxf(q.stop.y, 0.01)), q.stop.y])
			if q.way[4][0] != "sand": _say(q.lay > 0 and q.seen >= 0.8 * q.lay and q.tilts <= deg_to_rad(14.0) and q.edge >= 0.96, "T9 %s: her palm stands in the player's picture %d %% of the time it lies there (80), the picture tilts at most %.0f deg/s (14), her jacket's lower edge at %.2f of its height (0.96)" % [n, roundi(100.0 * q.seen / maxf(q.lay, 1)), rad_to_deg(q.tilts), q.edge])
			_say(q.both <= 0.25, "T5 %s: both hands at once for %.2f s (0.25)" % [n, q.both])
		if hard: _say(minf(L["in"], R["in"]) >= -0.005, "T2 %s: a hand at most %.1f mm in it (5)" % [n, maxf(0.0, -minf(L["in"], R["in"]) * 1000.0)])
		_say(maxf(L.jerk, R.jerk) <= 30.0 * pow(60.0 / TICK, 2.0) and maxf(L.snap, R.snap) <= 900.0, "T4 %s: hands at most %d mm out of line in a tick (%d), a finger turns at most %d deg/s (900)" % [n, roundi(maxf(L.jerk, R.jerk)), roundi(30.0 * pow(60.0 / TICK, 2.0)), roundi(maxf(L.snap, R.snap))])
	print("girl touch: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true

func _tell(q: Dictionary) -> void:
	var g: ActorRig = q.rig; var sk: Dictionary = g.pose.skel; var a = g.brig.along; var o := "%5.2f z %.1f v %.2f roll %4.0f/%4.0f eye %.2f aim %s hand %s back %.1f" % [t, g.eye_point().z, (g.body.motor.swimmer.vel as Vector3).length(), rad_to_deg(g.brig.body_roll), rad_to_deg(a.rolls), _solid(g.eye_point()), a._aim, a.hand, a.back]
	for s: String in ["l", "r"]:
		var u: Vector3 = (sk["upperarm_" + s] as Transform3D).origin; var e: Vector3 = (sk["lowerarm_" + s] as Transform3D).origin; var h: Transform3D = sk["hand_" + s]
		var d := h.origin - u; var tips: Array = g.brig.fingers.dbg.get(s.to_upper(), {}).get("pts", [])
		if a.ws[s.to_upper()] > 0.0 or OS.get_environment("BOTH") != "": o += " | %s %s w%.1f p%.1f sh%.2f ahead%5.2f out%5.2f up%5.2f elb%3.0f zn%5.2f y%s fd%s phi%4.0f way%s tips %s" % [s, a.kind[s.to_upper()], a.ws[s.to_upper()], a.palm[s.to_upper()], _solid(u), -d.z, d.x * (1 if s == "r" else -1), d.y, rad_to_deg((e - u).angle_to(h.origin - e)), h.basis.z.normalized().y * -1.0, _v(h.basis.y, s), _v((h.origin - e).normalized(), s), rad_to_deg(float(a._phi.get(s.to_upper(), 0.0))), _v(a.way.get(s.to_upper(), Vector3.ZERO), s), ",".join(tips.slice(0, 4).map(func(f): return str(roundi(_solid(f[3]) * 1000.0))))]
	if not a.look.is_empty(): var hd: Transform3D = g.pose.headMat; var f := -hd.basis.z.normalized(); var to2: Vector3 = (a.look.pos - hd.origin).normalized(); o += " LOOK w%.1f head az %.0f el %.0f to az %.0f el %.0f" % [a.look.w, rad_to_deg(atan2(f.x, -f.z)), rad_to_deg(asin(f.y)), rad_to_deg(atan2(to2.x, -to2.z)), rad_to_deg(asin(to2.y))]
	if a.hand != "": var pm: Vector3 = (sk["hand_" + a.hand.to_lower()] as Transform3D) * Vector3(0, 0.07, 0); var uv: Vector2 = (q.cam as Camera3D).unproject_position(pm) / Vector2(root.size); o += " uv %.2f %.2f clear %s size %s" % [uv.x, uv.y, _clear((q.cam as Camera3D).global_position, pm, sk), root.size]
	print(o)
func _v(v: Vector3, s: String) -> String: return "(%.1f %.1f %.1f)" % [-v.z, v.x * (1.0 if s == "r" else -1.0), v.y]

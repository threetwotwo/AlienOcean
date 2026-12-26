## Atlas's mind with his flight, on a made-up visit: she swims by a coral, stops at it, waits, swims on. No engine world.
## Run: godot --headless --path . --script res://tests/test_atlas_mind.gd [-- --fault stays|greedy|deaf|mute]     exit 0 = pass
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

## where she is: 1.1 m/s for 8 s, stands for `stay` s, then on
func her_at(t: float, stay: float) -> Vector3:
	var a := minf(t, 8.0); var b := maxf(0.0, t - 8.0 - stay); return Vector3(0, -4, -1.1 * (a + b))

func run(hz: int, stay: float, fault: String) -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var dt := 1.0 / hz; var last := her_at(0, stay); var coral := Vector3(1.9, -4.3, -10.2)
	var o := {"states": [], "out": 0.0, "near": INF, "her": INF, "hand": INF, "jump": 0.0, "twist": 0.0, "looks": {}, "late": 0.0, "path": [], "eye": 0.0}
	f.place(f.seat({"pos": last, "yaw": 0.0}, 1.0)); var v0 := Vector3.ZERO; var b0 := Basis.IDENTITY; var bl := Vector2.ZERO; var left := false
	for i in int((8.0 + stay + 8.0) * hz):
		var t := i * dt; var p := her_at(t, stay); var v := (p - last) / dt; last = p; var her := {"pos": p, "vel": v, "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": p + Vector3(0, 0.7, 2.6), "busy": false}
		var finds := [{"id": "coral", "pos": coral, "study": true}, {"id": "fish", "pos": Vector3(sin(t * 0.5) * 2.0, -3.4, p.z - 2.5), "study": false}]
		m.step(dt, f, her, finds)
		if fault == "stays" and m.state == Mind.CLOSE and m.find.id == "coral": m.state = Mind.WORK; f.errand = coral + Vector3(0.6, 0.2, 0)
		if fault == "greedy" and f.errand != null: f.errand = coral
		f.step(dt, her)
		if o.states.is_empty() or o.states[-1] != m.state: o.states.append(m.state)
		o.out = maxf(o.out, m.arms); o.her = minf(o.her, f.pos.distance_to(p)); o.near = minf(o.near, f.pos.distance_to(coral)); o.looks[m.gaze] = true; o.eye = maxf(o.eye, absf(m.eye.x))
		var b: Basis = f.basis(); o.hand = minf(o.hand, (f.pos + b * Vector3(0, -0.12, -0.34 * m.arms)).distance_to(coral))
		if i > 2: o.jump = maxf(o.jump, (f.vel - v0).length() / dt); o.twist = maxf(o.twist, b.get_rotation_quaternion().angle_to(b0.get_rotation_quaternion()) / dt); o.jump_b = maxf(o.get("jump_b", 0.0), (m.blade[0] - bl).length() / dt)
		v0 = f.vel; b0 = b; bl = m.blade[0]
		if t > 8.0 + stay + 3.5: o.late = maxf(o.late, m.arms)
		if i % (hz / 10) == 0: o.path.append([f.pos, f.vel])
	return o

## She swims on at 1.1 m/s; a fish digs 9 m ahead, puffs of sand at 5 to 8 s and at 20 to 23 s that call from 12 m. When does he turn to it, how often, and what if it does not call?
func puffs(hz: int, calls: float) -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var dt := 1.0 / hz; var o := {"at": [], "aim": INF, "her": 0}; f.place(f.seat({"pos": Vector3(0, -4, 0), "yaw": 0.0}, 1.0)); var was := false; var g := ""
	for i in 50 * hz:
		var t := i * dt; var p := Vector3(0, -4, -1.1 * t); var on := (t > 5.0 and t < 8.0) or (t > 20.0 and t < 23.0); var her := {"pos": p, "vel": Vector3(0, 0, -1.1), "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": p + Vector3(0, 0.7, 2.6)}
		var fish := {"id": "digger", "pos": p + Vector3(-1.5, -1.0, -9.0), "study": false}
		if on: fish.calls = calls
		m.step(dt, f, her, [fish]); f.step(dt, her); var now: bool = m.gaze == "find"
		if now and not was: o.at.append(t)
		if m.gaze == "her" and g != "her": o.her += 1
		if now and on and t > 6.5: var l: Vector3 = f.basis() * (Basis(Vector3.UP, m.eye.x) * Basis(Vector3.RIGHT, m.eye.y)) * Vector3.FORWARD; o.aim = minf(o.aim, rad_to_deg(l.angle_to(fish.pos - f.pos)))
		was = now; g = m.gaze
	return o

## She stands (or swims at 1.1 m/s) and calls the ship at 5 s; it waits 20 m away, behind her to her right or left. Where he looks when it should wake, how often his lids shut, how high his wings come, and that he goes back to his own life.
func call_on(hz: int, v: float, side: float, fault: String) -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var dt := 1.0 / hz; var o := {"aim": 0.0, "winks": 0, "wing": 0.0, "after": 0.0}; f.place(f.seat({"pos": Vector3(0, -4, 0), "yaw": 0.0}, 1.0)); var shut := false
	for i in 9 * hz:
		var t := i * dt; var p := Vector3(0, -4, -v * t); var her := {"pos": p, "vel": Vector3(0, 0, -v), "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": p + Vector3(0, 0.7, 2.6)}; var ship := p + Vector3(14.0 * side, 1.0, 14.0)
		if i == 5 * hz and fault != "mute": m.pass_on(ship)
		m.step(dt, f, her); f.step(dt, her)
		if t < 5.0: continue
		if i == int(6.4 * hz): var l: Vector3 = f.basis() * (Basis(Vector3.UP, m.eye.x) * Basis(Vector3.RIGHT, m.eye.y)) * Vector3.FORWARD; o.aim = rad_to_deg(l.angle_to(ship - f.pos))
		var now: bool = m.lids.x > 60.0; o.winks += int(now and not shut and t < 7.2); shut = now; o.wing = maxf(o.wing, m.blade[0].x)
		if t > 7.2 and m.sees != null: o.after = maxf(o.after, (m.sees as Vector3).distance_to(p))
	return o

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	var o := run(60, 16.0, fault)
	ok("M1 he studies what she lingers at, shows her, tucks in", o.states.slice(0, 7) == [Mind.WITH, Mind.GO, Mind.OPEN, Mind.WORK, Mind.SHOW, Mind.CLOSE, Mind.WITH] and o.out == 1.0, str(o.states))
	ok("M2 he looks close and touches nothing", o.near > 0.45 and o.near < 0.80 and o.hand > 0.12, "middle %.2f m, hand %.2f m" % [o.near, o.hand])
	ok("M3 never into her", o.her > 0.6, "%.2f m" % o.her)
	ok("M4 calm: no jump, no whirl, blades swing softly", o.jump < Flight.THRUST * 1.6 and o.twist < 3.5 and o.jump_b < 420.0, "%.1f m/s2, %.1f rad/s, blades %.0f deg/s" % [o.jump, o.twist, o.jump_b])
	ok("M5 he looks at her and at what is worth seeing, his eye before his body", o.looks.has("her") and o.looks.has("find") and o.eye > 0.1, str(o.looks.keys()))
	var q := run(60, 4.5, fault)
	ok("M6 when she leaves in the middle he drops it: arms in within 3.5 s", q.out > 0.05 and q.late == 0.0, "out %.2f, then %.2f" % [q.out, q.late])
	var worst := 0.0
	for hz in [30, 120]:
		var w := run(hz, 16.0, fault)
		for i in mini(w.path.size(), o.path.size()): var v: Vector3 = o.path[i][1] / 30.0; worst = maxf(worst, w.path[i][0].distance_to(o.path[i][0]) - v.length())
	ok("M7 the same visit at 30 and 120 a second", worst < 0.06, "%.3f m" % worst)
	for hz in [30, 60, 120]:
		var c := puffs(hz, 12.0 if fault != "deaf" else 0.0); ok("M8 what calls from 9 m he turns to at once, one time each, %d a second" % hz, c.at.size() == 2 and absf(c.at[0] - 5.0) < 0.1 and absf(c.at[1] - 20.0) < 0.1 and c.aim < 5.0 and c.her > 0, "at %s s, his eye within %.1f degrees, still %d looks at her" % [c.at, c.aim, c.her])
	var far := puffs(60, 6.0); ok("M8 beyond its distance he does not notice", far.at.is_empty(), str(far.at))
	for hz in [30, 60, 120]:
		for q2 in [[0.0, 1.0], [0.0, -1.0], [1.1, 1.0], [1.1, -1.0]]:
			var c := call_on(hz, q2[0], q2[1], fault); ok("M9 he passes her call on: looks at the ship when it should wake, winks twice, then goes on, %d a second, she at %.1f m/s" % [hz, q2[0]], c.aim < 20.0 and c.winks == 2 and c.wing > 45.0 and c.after < 5.0, "%.0f degrees off, %d winks, wings %.0f" % [c.aim, c.winks, c.wing])
	print("ATLAS MIND ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))

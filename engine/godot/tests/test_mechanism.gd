## M38 mechanisms: the port against Thalassa's own numbers, and the driven joints at four tick rates.
## Run: godot --headless --path . --script res://tests/test_mechanism.gd [-- --fault rod|snap]     exit 0 = pass
extends SceneTree
const Rig := preload("res://core/m38_mechanism/mechanism_rig.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void:
	print(("PASS " if yes else "FAIL ") + what + (" " + more if more != "" else "")); bad += int(not yes)
func v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func _initialize() -> void:
	var args := OS.get_cmdline_user_args(); var fault := args[1] if args.size() > 1 and args[0] == "--fault" else ""
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/mechanism_v20_19.json"))
	if fault == "rod": g.record.pistons[0].rod_len = 0.45
	var r = Rig.new(); var e: String = r.load_record(g.record); ok("K1 the record loads", e == "", e)
	var worst := 0.0
	for row in g.rows:
		for id in row.value:
			worst = maxf(worst, absf(r.value(id, row.t) - row.value[id])); var b: AABB = r.box_at(id, row.t)
			worst = maxf(worst, maxf(b.position.distance_to(v(row.box[id].min)), b.end.distance_to(v(row.box[id].max))))
		for id in row.piston:
			var p: Dictionary = r.piston(id, row.t); var q: Dictionary = row.piston[id]
			worst = maxf(worst, maxf(p.barrel_tip.distance_to(v(q.tip)), maxf(p.pin.distance_to(v(q.pin)), p.rod_tail.distance_to(v(q.tail)))))
			if p.ok != q.ok: worst = 9.0
	ok("K2 every joint, box and piston as in Thalassa", worst < 1e-5, "worst %.7f m" % worst)
	var a: Dictionary = r.audit(g.record.still); var mine: Array = a.violations.map(func(x): return "%s %s %.2f" % [x.type, x.id, x.t]); var his: Array = g.audit.bad.map(func(x): return "%s %s %.2f" % [x[0], x[1], x[2]])
	mine.sort(); his.sort(); ok("K3 the stroke check finds the same faults", mine == his and not his.is_empty(), "%d of %d" % [mine.size(), his.size()])
	# driven: lands on its goal, never past it, no jump in speed, the same time at every rate; turned round half way
	var times := []
	for hz in [30, 60, 120, 144]:
		var m = Rig.new(); m.load_record({"joints": [{"id": "h", "kind": "hinge", "axis": [1, 0, 0], "min": 0.0, "max": 1.9, "speed": 1.2, "soft": 0.4}]})
		if fault == "snap": m.joints.h.soft = 0.001
		m.open("h"); var t := 0.0; var last := 0.0; var speed := 0.0; var jerk := 0.0; var over := false; var st0: String = m.state("h")
		while m.state("h") != "open" and t < 20.0:
			m.drive(1.0 / hz); t += 1.0 / hz; var x: float = m.value("h"); var s: float = (x - last) * hz
			if x < 1.9: jerk = maxf(jerk, absf(s - speed) * hz)
			over = over or x > 1.9 + 1e-6 or x < last - 1e-6; last = x; speed = s
		times.append(t); ok("K4 at %d a second it opens softly and lands" % hz, not over and st0 == "opening" and m.state("h") == "open" and jerk < 1.2 / 0.4 * 1.5, "%.2f s, push %.2f rad/s2" % [t, jerk])
		m.close("h"); for i in hz: m.drive(1.0 / hz)
		var before: float = m.joints.h.vel; m.open("h"); m.drive(1.0 / hz); var turn: float = absf(m.joints.h.vel - before) * 1.9 * hz
		for i in hz * 4: m.drive(1.0 / hz)
		ok("K5 at %d turned round half way without a jerk" % hz, turn < 1.2 / 0.4 * 1.05 and m.state("h") == "open", "%.2f" % turn)
	ok("K6 the same time at every rate", times.max() - times.min() < 0.06, str(times))
	ok("K7 bad records are refused", Rig.new().load_record({"joints": [{"id": "x", "axis": [0, 0, 0]}]}) != "" and Rig.new().load_record({"pistons": [{"id": "p", "joint": "none", "barrel": [0,0,0], "rod": [0,0,0], "barrel_len": 1, "rod_len": 1}]}) != "")
	print("MECHANISM ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))

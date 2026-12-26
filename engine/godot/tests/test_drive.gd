## core/m38_mechanism/drive.gd: one driven axis with weight. Run: godot --headless --path . --script res://tests/test_drive.gd [-- --fault stiff|weak]     exit 0 = pass
extends SceneTree
const Drive := preload("res://core/m38_mechanism/drive.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)
func one(with := {}) -> Drive: var q := {"speed": 1.75, "accel": 3.6, "stick": 0.03, "late": 0.12, "play": 0.012, "give": 13.0, "damp": 0.3}; q.merge(with, true); return Drive.new(q)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""; var w := {"damp": 1.6, "give": 60.0, "late": 0.0} if fault == "stiff" else {"damp": 0.004} if fault == "weak" else {}
	var ends := []
	for hz in [30, 60, 120]:
		var d := one(w); var first := -1.0; var most := 0.0; var fast := 0.0; var rest := -1.0
		for i in 6 * hz:
			d.step(1.0 / hz, 1.2); var t: float = (i + 1.0) / hz
			if first < 0.0 and d.x > 0.002: first = t
			most = maxf(most, d.x); fast = maxf(fast, absf(d.v)); if absf(d.x - 1.2) > 0.012: rest = t
		ends.append([first, most, rest]); ok("D1 late start, runs past, settles, %d a second" % hz, first > 0.12 and first < 0.40 and most > 1.212 and most < 1.30 and rest < 2.6 and absf(d.x - 1.2) < 0.012 and fast < 2.6, "moves after %.2f s, %.1f %% too far, still after %.2f s" % [first, (most / 1.2 - 1.0) * 100.0, rest])
	ok("D2 the same at every rate", absf(ends[0][1] - ends[2][1]) < 0.012 and absf(ends[0][2] - ends[2][2]) < 0.15, str(ends))
	var s := one(w); for i in 120: s.step(1.0 / 60, 0.025)
	ok("D3 it sticks: a small ask does not stir it", s.m == 0.0)
	var f := one(w); var stops := 0; var worst := 0.0; var moved := false
	for i in 600:
		f.step(1.0 / 60, i / 60.0 * 0.4)
		if moved and f.mv == 0.0: stops += 1
		elif f.mv > 0.0: moved = true
		if i > 120: worst = maxf(worst, absf(f.x - i / 60.0 * 0.4))
	ok("D4 follows what moves on, without a new late start", stops == 0 and worst < 0.10, "%d stops, %.3f behind at most" % [stops, worst])
	var b := one({"lo": 0.0, "hi": 1.0, "speed": 4.0, "accel": 20.0}); b.x = 0.5; b.m = 0.5; var hit := 0.0
	for i in 120:
		if i == 5: b.push(14.0)
		b.step(1.0 / 60, 0.6); hit = maxf(hit, b.knock)
	ok("D5 a blow: it meets its stop, comes back and ends where it should", hit > 0.5 and absf(b.x - 0.6) < 0.012, "%.1f at the stop, ends at %.3f" % [hit, b.x])
	var g := one(w); g.x = 0.3; g.m = 0.3; for i in 300: g.step(1.0 / 60, 0.3)
	ok("D6 at rest nothing trembles", g.x == 0.3 and g.v == 0.0)
	print("DRIVE ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))

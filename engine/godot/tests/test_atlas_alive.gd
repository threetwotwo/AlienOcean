## Atlas is never completely still (Gary, 28 Dec 2026), and his ears work against the water (core/m39_companion/atlas_ears.gd). No engine world.
## Run: godot --headless --path . --script res://tests/test_atlas_alive.gd [-- --fault still|mirror|deaf|nervous]     exit 0 = pass
##   still: as he was before; mirror: both ears do the same; deaf: the current is not told; nervous: all much too quick
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

## She hangs still for 60 s in a current; what the two ears do as drawn, from second 5 on. laid: he sits in a dock instead, wings tucked in.
func hang(hz: int, cur: Vector3, fault: String, docked := false) -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var dt := 1.0 / hz; var her := {"pos": Vector3(0, -4, 0), "vel": Vector3.ZERO, "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": Vector3(0, -3.3, 2.6), "busy": false}
	f.place(f.seat(her, 1.0)); var o := {"path": [], "wide": 0.0, "fast": 0.0, "least": INF, "alike": 0.0, "body": 0.0, "drift": 0.0, "breath": 0.0, "up": [], "jerk": 0.0}; var win := []; var last := []; var v0 := [0.0, 0.0]
	if docked: m.perch = "sits"; m.gripped = true
	for i in 60 * hz:
		var t := i * dt; m.now = cur if fault != "deaf" else Vector3.ZERO; m.step(dt * (4.0 if fault == "nervous" else 1.0), f, her)
		if not docked: f.step(dt, her, null, INF, cur)
		var a := []
		for k in 2: var e: Vector3 = m.ears.live[k]; a.append(Vector3(m.blade[k].x + e.x, m.blade[k].y + e.y, m.bend[k] + e.z))
		if fault == "mirror": a[1] = a[0]
		if fault == "still": a = [Vector3(1.6 * sin(t * 1.15), 0, 0), Vector3(1.6 * sin(t * 1.15 - 0.6), 0, 0)]
		if t > 5.0:
			o.fast = maxf(o.fast, maxf(a[0].distance_to(last[0]), a[1].distance_to(last[1])) / dt); o.up.append([a[0].x, a[1].x]); o.drift = maxf(o.drift, f.pos.distance_to(f.seat(her, f.side)))
			win.append([a[0], a[1], f.pos, m.ears.breath])
			if win.size() == hz / 2:      # half a second
				var s := [0.0, 0.0, 0.0, 0.0]
				for q in win: s[0] = maxf(s[0], q[0].distance_to(win[0][0])); s[1] = maxf(s[1], q[1].distance_to(win[0][1])); s[2] = maxf(s[2], q[2].distance_to(win[0][2])); s[3] = maxf(s[3], absf(q[3] - win[0][3]))
				o.least = minf(o.least, maxf(s[0], s[1])); o.wide += (s[0] + s[1]) * 0.5 / 110.0; o.body += s[2] / 110.0; o.breath = maxf(o.breath, s[3]); win = []
		last = a
		if i % (hz / 10) == 0: o.path.append([a[0], a[1], f.pos])
	var ma := 0.0; var mb := 0.0; var n: float = o.up.size()
	for q in o.up: ma += q[0] / n; mb += q[1] / n
	var ab := 0.0; var aa := 0.0; var bb := 0.0
	for q in o.up: ab += (q[0] - ma) * (q[1] - mb); aa += pow(q[0] - ma, 2.0); bb += pow(q[1] - mb, 2.0)
	o.alike = ab / sqrt(maxf(aa * bb, 1e-9)); return o

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	var o := hang(60, Vector3.ZERO, fault); var c := hang(60, Vector3(0.35, 0.0, 0.15), fault)
	ok("A1 in still water no half second without a move, wide enough to be seen from where she swims", o.least > 1.5 and o.wide > 7.0, "the quietest: %.1f degrees; on average %.1f" % [o.least, o.wide])
	ok("A2 calm all the same", o.fast < 125.0 and o.wide < 20.0, "%.0f degrees a second at most" % o.fast)
	ok("A3 each ear its own way", absf(o.alike) < 0.6 and absf(c.alike) < 0.7, "alike %.2f, in a current %.2f (1 = the same)" % [o.alike, c.alike])
	ok("A4 in a current they work harder", c.wide > o.wide * 1.35 and c.fast < 190.0, "%.1f degrees each half second, still water %.1f; %.0f a second at most" % [c.wide, o.wide, c.fast])
	ok("A5 and he holds his place, never nailed to it", c.drift < 0.25 and o.drift < 0.10 and o.body > 0.004, "%.0f cm off at most in the current, %.0f in still water; %.0f mm each half second" % [c.drift * 100, o.drift * 100, o.body * 1000])
	var d := hang(60, Vector3.ZERO, fault, true); ok("A6 tucked in at the dock he breathes", d.breath > 0.004 and d.breath < 0.06, "%.1f %% out of the fold in half a second at most" % (d.breath * 100))
	var worst := 0.0
	for hz in [30, 120]:
		var w := hang(hz, Vector3(0.35, 0.0, 0.15), fault); for i in o.path.size(): worst = maxf(worst, maxf(w.path[i][0].distance_to(c.path[i][0]), w.path[i][1].distance_to(c.path[i][1])))
	ok("A7 the same at 30 and 120 a second", worst < 9.0, "%.1f degrees" % worst)
	print("ATLAS ALIVE ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))

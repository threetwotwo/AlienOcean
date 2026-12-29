## Does the small ship wake as it should? (thread "Design and build the ships", 29 Dec 2026; Gary: "Start up sounds. Engines. Displays. Start up animation for displays too.") The clock alone, no engine: core/m09_vessel/ship_start.gd
## SW1 the order: relay, left engine, right engine, left screen, right screen, the sea, three thirds of boost, ready; each once, each within a tick of its time, nothing after 3.2 s.
## SW2 she never waits: with the lever pushed at 0.1 s both engines run in that tick, and neither is told a second time.
## SW3 back within 30 s it takes 1.2 s, later the whole time again.   SW4 she gets up: the screens first, the engines half a second later, all dark and still after 1.5 s; also if she gets up in the middle of it.
## SW5 an empty ship's screws stand still, but when it comes to her by itself both engines run, and stop when it is there.   SW6 nothing jumps: no light, picture, ring or screw changes by more than a fifth in a sixtieth of a second (a sign is a small lamp and may be quicker; where the ring should stand and how fast the screw should turn may jump, core/m09_vessel/ship_body.gd lets it glide there).
## SW7 when it is over everything stands exactly where it was before there was a start-up.
## Run: godot --headless --path . --script res://tests/test_ship_start.gd [-- --fault order|deaf|long|hums|hard]      exit 0 = all pass
extends SceneTree
const Start := preload("res://core/m09_vessel/ship_start.gd"); const DT := 1.0 / 60.0
var fails := 0; var fault := ""
func ok(v: bool, s: String) -> void: print("PASS " if v else "FAIL ", s); fails += 0 if v else 1
func fresh(): var m = Start.new(); m.fault = fault; return m
## w(t) says what is asked; gives [[s, name], ...]
func run(m, secs: float, sits: bool, push := func(_t: float) -> float: return 0.0, itself := false) -> Array:
	var log_ := []
	for i in roundi(secs / DT):
		m.step(DT, {"sits": sits, "push": push.call(i * DT), "itself": itself})
		for q in m.did: log_.append([i * DT, q])
	return log_
func at(l: Array, n: String) -> float:
	for q in l: if q[1] == n: return q[0]
	return -1.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); fault = a[a.find("--fault") + 1] if a.has("--fault") else ""
	var m = fresh(); run(m, 1.0, false); var l := run(m, 8.0, true); var names := l.map(func(q) -> String: return q[1]); var due := [0.0, 0.3, 0.6, 1.0, 1.4, 1.9, 2.0, 2.2, 2.4, 2.7]; var late := 0.0
	if fault == "order": names.reverse()
	for i in mini(l.size(), due.size()): late = maxf(late, absf(l[i][0] - due[i]))
	ok(names == ["relay", "engine_l", "engine_r", "screen_l", "screen_r", "lines", "bar", "bar", "bar", "ready"] and late <= DT + 1e-4, "SW1 %s; %.0f ms late at most" % [", ".join(names), late * 1000.0])
	ok(m.done() and m.tube == Vector2.ONE and m.open == Vector2.ONE and m.drawn == 1.0 and is_equal_approx(m.filled, 1.0) and is_equal_approx(m.seam(), 1.0) and m.counts() == 1.0 and is_equal_approx(m.idle(0), Start.IDLE) and is_equal_approx(m.lift(1), 1.0) and m.sign_(0) == 0.0 and m.tells(3) == 1.0, "SW7 all is as if there had been no start-up")
	m = fresh(); run(m, 1.0, false); l = run(m, 4.0, true, func(t: float) -> float: return 1.0 if t > 0.1 else 0.0); names = l.map(func(q) -> String: return q[1])
	ok(absf(at(l, "engine_l") - 0.117) < 0.02 and at(l, "engine_l") == at(l, "engine_r") and names.count("engine_l") == 1 and names.count("engine_r") == 1, "SW2 the lever pushed at 0.1 s: the engines run at %.2f and %.2f s, told once" % [at(l, "engine_l"), at(l, "engine_r")])
	m = fresh(); run(m, 1.0, false); run(m, 5.0, true); l = run(m, 12.0, false); ok(l.map(func(q) -> String: return q[1]) == ["off", "engines_off"] and absf(at(l, "engines_off") - Start.DOWN) < 0.03, "SW4 she gets up: %s, the engines after %.2f s" % [l.map(func(q) -> String: return q[1]), at(l, "engines_off")])
	l = run(m, 1.2, true); ok(m.all == 1.2 and at(l, "ready") < 0.9 and at(l, "ready") > 0.0 and m.tube == Vector2.ONE, "SW3 back after 12 s: ready after %.2f s of %.1f" % [at(l, "ready"), m.all])
	run(m, 31.0, false); run(m, 0.1, true); ok(m.all == 3.2, "SW3 back after 31 s: it takes %.1f s" % m.all)
	var dark := func(q) -> bool: return q.t < 0.0 and q.tube == Vector2.ZERO and q.open == Vector2.ZERO and q.drawn == 0.0 and q.seam() == 0.0 and q.idle(0) == 0.0 and q.idle(1) == 0.0 and q.filled == 1.0
	var all_ := true
	for s in [0.02, 0.4, 0.8, 1.2, 1.6, 2.1, 2.8, 6.0]: m = fresh(); run(m, 1.0, false); run(m, s, true); l = run(m, 1.5, false); all_ = all_ and dark.call(m) and l[0][1] == "off" and l.filter(func(q) -> bool: return q[1] == "engines_off").size() == (1 if s > 0.3 else 0)
	ok(all_, "SW4 whenever she gets up, after 1.5 s all is dark and still, and engines that never ran are not told to stop")
	m = fresh(); l = run(m, 3.0, false); ok(l.is_empty() and m.idle(0) == 0.0 and m.idle(1) == 0.0, "SW5 empty: its screws turn %.2f" % m.idle(0))
	l = run(m, 4.0, false, func(_t: float) -> float: return 0.6, true); var stop := run(m, 2.0, false); ok(l.map(func(q) -> String: return q[1]) == ["engine_l", "engine_r"] and m.t < 0.0 and stop.map(func(q) -> String: return q[1]) == ["engines_off"] and m.idle(0) == 0.0, "SW5 it comes by itself: %s, then %s" % [l, stop])
	var most := {}; m = fresh()
	for leg in [[1.0, false], [1.1, true], [1.0, false], [5.0, true], [2.0, false], [2.0, true], [2.0, false]]:
		for i in roundi(leg[0] / DT):
			var was := _all(m); m.step(DT, {"sits": leg[0] > 0.0 and leg[1], "push": 0.0, "itself": false}); if fault == "hard" and m.t > 1.0: m.tube = Vector2.ONE
			var now := _all(m); for k in now: most[k] = maxf(most.get(k, 0.0), absf(now[k] - was[k]))
	var worst := ""; var much := 0.0
	for k in most: if not k in ["ring", "screw"] and most[k] * (0.4 if k == "sign" else 1.0) > much: much = most[k] * (0.4 if k == "sign" else 1.0); worst = k
	ok(much < 0.22, "SW6 the quickest change in one tick: %.2f (%s)" % [much, worst]); print("SHIP START ", fails, " failed"); quit(1 if fails > 0 else 0)
func _all(m) -> Dictionary: return {"tube": m.tube.x, "tube right": m.tube.y, "open": m.open.x * m.tube.x, "sea": m.open.y * m.tube.y, "drawn": m.drawn * m.tube.y, "seam": m.seam(), "screw": m.idle(0), "ring": m.lift(0), "boost": m.filled, "sign": m.sign_(1)}

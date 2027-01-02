## The mother at her nest, numbers alone (sandboxes/grey_nest/PASS.md N1 to N10): godot --headless --path . -s tests/test_grey_nest_alone.gd
extends SceneTree
const Nester := preload("res://core/m35_lives/nester.gd")
var bad := 0
func _say(ok: bool, row: String, what: String) -> void: print("%s %s: %s" % ["PASS" if ok else "FAIL", row, what]); bad += int(not ok)
func _init() -> void:
	var u := OS.get_cmdline_user_args()
	for sd in ([int(u[u.find("--lot") + 1])] if "--lot" in u else [1, 2, 3]):
		for who in ["none", "slow", "fast", "up", "side", "sits", "waits", "earns", "greedy"]: _run(sd, who, 1.0 / (30 if sd < 3 else 60))
	print("both: %d failed" % bad); quit(bad)
## Where she wants to be: [speed, aim]
func _plan(who: String, at: Vector3, s: float, seen: bool) -> Array:
	match who:
		"slow": return [1.2, at + Vector3(1, 0, 0.1)]
		"fast": return [3.2, at + Vector3(1, 0, 0.05)]
		"up": return [1.0, at + (Vector3.UP if seen else Vector3(1, 0, 0))]
		"side": return [1.2, at + (Vector3(-0.3, 0, 1) if seen else Vector3(1, 0, 0))]
		"sits": return [1.0, Vector3(-1.5, 1.4, 0.2)]
		"earns": return [1.0, Vector3(-5.8, 1.4, 0)] if s < 60.0 else [0.5, Vector3(-3.4, 1.4, 0)]
		"greedy": return [1.0, Vector3(-5.8, 1.4, 0)] if s < 60.0 else [2.2, Vector3(-1.5, 1.4, 0)]
		"waits": return [1.0, Vector3(-5.8, 1.4, 0)]
	return [0.0, at]
func _run(sd: int, who: String, dt: float) -> void:
	var g = Nester.new(); g.setup(Vector3.ZERO, sd); g.floor_y = func(_x, _z): return 0.0
	var f = g.fish[0]; var her := Vector3(-16, 1.4, 0) if who != "none" else Vector3(0, 999, 0); var hv := Vector3.ZERO; var tend := 0; var n := 0; var spine := -1.0; var again := 0; var close := 1e9; var run := -1.0; var near := 1e9; var nearest := ""; var inside := -1.0; var freed := -1.0; var home := -1.0; var top := 0.0; var late := 0; var turn := [0.0, ""]; var fast := 0.0; var jerk := [0.0, ""]; var was: Vector3 = f.pos; var fw: Vector3 = f.face; var vw := Vector3.ZERO; var out := -1.0; var still := -1.0; var back := -1.0; var blows := 0; var us := 0; var ticks := 0; var mouth := 0.0
	for k in int((240.0 if who == "none" else 90.0) / dt):
		var s := k * dt
		if who != "none":
			var w := _plan(who, her, s, inside >= 0.0 and s > inside + 1.5); var o: Vector3 = w[1] - her; hv = hv.lerp(o.normalized() * minf(w[0], o.length() * 2.0), 1.0 - exp(-3.0 * dt)); her += hv * dt
			if inside < 0.0 and g.inside(her) > 0.3: inside = s
		var c0 := Time.get_ticks_usec(); g.step(dt, her, hv.length()); if f.far < 12.0: us += Time.get_ticks_usec() - c0; ticks += 1
		n += 1; tend += int(f.state == g.State.TEND)
		for e in g.feels:
			if e[1] == "blow" and f.state == g.State.TEND: mouth = maxf(mouth, g._mouth(f).distance_to(g.nest)); blows += int(who == "none" or back >= 0.0 and s < back + 60.0)
		if spine < 0.0 and g.spines(0): spine = s
		if f.state == g.State.RUN and run < 0.0: run = s
		if f.pos.distance_to(her) < near: near = f.pos.distance_to(her); nearest = "%.1f s %s %.1f m/s, she %.1f" % [s, g.State.find_key(f.state), f.vel.length(), hv.length()]
		if who == "up" and f.state in [g.State.ESCORT, g.State.RUN, g.State.SWING]: top = maxf(top, her.y)
		if who == "side" and inside >= 0.0:
			if out < 0.0 and g.inside(her) < -1.0: out = s
			if out >= 0.0 and f.state == g.State.RUN and f.t == 0.0: late += 1
		if inside >= 0.0 and freed < 0.0 and f.state == g.State.AFTER: freed = s
		if freed >= 0.0 and home < 0.0 and f.state == g.State.TEND: home = s
		if who == "waits":
			if still < 0.0 and hv.length() < 0.3 and her.x > -7.0: still = s
			if still >= 0.0 and back < 0.0 and f.state == g.State.TEND: back = s
		if s > 60.0 and who in ["earns", "greedy"]: again += int(g.spines(0)); close = minf(close, Vector2(her.x, her.z).length())
		var v: Vector3 = (f.pos - was) / dt; var a := fw.angle_to(f.face) / dt; var j := (v - vw).length() / dt
		if s > 0.5:
			if a > turn[0]: turn = [a, "%.1f s %s" % [s, g.State.find_key(f.state)]]
			if j > jerk[0]: jerk = [j, "%.1f s %s" % [s, g.State.find_key(f.state)]]
			fast = maxf(fast, v.length())
		was = f.pos; fw = f.face; vw = v
	var id := "%s, lot %d" % [who, sd]
	if who == "none": _say(tend > n * 0.65 and blows > 240 / 8.0 and blows < 240 / 2.0 and mouth < 0.45, "N1 " + id, "tending %.0f %%, a blow every %.1f s, mouth at most %.2f m off" % [100.0 * tend / n, 240.0 / maxi(blows, 1), mouth])
	if who in ["slow", "up", "side", "sits"]: _say(spine >= 0.0 and run - spine >= 1.5, "N2 " + id, "spine at %.1f s, first run at %.1f s, in her ground at %.1f s" % [spine, run, inside])
	if who != "none": _say(near >= 0.9, "N3 " + id, "never nearer than %.2f m, %d runs (%s)" % [near, g.runs, nearest])
	if who == "up": _say(top >= 8.0, "N4 " + id, "seen out up to %.1f m over the sand" % top)
	if who == "side": _say(freed >= 0.0 and freed - inside < 15.5 and late == 0, "N5 " + id, "let go %.1f s after she came in, %d runs once outside" % [freed - inside, late])
	if who in ["slow", "fast", "side"]: _say(home >= 0.0 and home - freed < 30.0, "N6 " + id, "let go at %.1f s, tending at %.1f s" % [freed, home])
	if who == "waits": _say(back >= 0.0 and back - still < 20.0 and blows >= 3, "N7 " + id, "still at %.1f s, tending again at %.1f s, %d blows in the minute after" % [still, back, blows])
	if who == "earns": _say(again == 0 and close < 3.8 and g.trust > 0.9, "N10 " + id, "watches from %.1f m, trust %.2f, spine up %.1f s" % [close, g.trust, again * dt])
	if who == "greedy": _say(again * dt > 2.0 and g.trust < 0.1, "N10 " + id, "haste: trust %.2f, spine up %.1f s" % [g.trust, again * dt])
	_say(turn[0] < 7.0 and fast < 5.0 and jerk[0] < 20.0, "N8 " + id, "turn %.1f rad/s (%s), %.1f m/s, %.1f m/s2 (%s)" % [turn[0], turn[1], fast, jerk[0], jerk[1]])
	if ticks > 0: _say(us / 1000.0 / ticks < 0.15, "N9 " + id, "%.3f ms a tick" % (us / 1000.0 / ticks))
	if "-v" in OS.get_cmdline_user_args(): print(g.events)

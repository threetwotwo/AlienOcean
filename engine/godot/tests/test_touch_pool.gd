## The touched water's own waves (core/m40_splash/PASS.md SP1 to SP3, SP12 to SP14). Needs the renderer: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_touch_pool.gd [-- --fault speed|kelvin|stamp]
extends SceneTree
var pool: TouchPool; var n := 0; var bad := 0
func _initialize() -> void: pool = TouchPool.new()
func _say(id: String, ok: bool, what: String) -> void: print(id, " ", what, ": ", "PASS" if ok else "FAIL"); bad += 0 if ok else 1
func _process(_d: float) -> bool:
	n += 1; if n < 4: return false
	if not pool.ready_ok: print("no compute: FAIL"); quit(1); return true
	var fault := "" ; var a := OS.get_cmdline_user_args(); if a.size() > 1: fault = a[1]
	pool.depth = 50.0; pool.step(0.0)
	# SP1: a standing wave of a known length turns over at its own time
	for q in [[0, 0.10], [0, 0.40], [1, 1.2], [2, 6.0]]:
		var l: int = q[0]; var L: float = TouchPool.SIZE[l]; var m := roundi(L / float(q[1])); var lam := L / m; var k := TAU / lam
		var img := PackedFloat32Array(); img.resize(256 * 256 * 4)
		for y in 256: for x in 256: img[(y * 256 + x) * 4] = 0.001 * cos(TAU * m * (x + 0.5) / 256.0)
		pool.rd.texture_update(pool._state, l, img.to_byte_array())
		var w := sqrt((9.81 + 7.3e-5 * k * k) * k); var dt := 0.25 * TAU / w / 10.0 * (1.1 if fault == "speed" else 1.0)
		for i in 7: pool.step(dt)
		var s := pool.read("state", l); var c := s[0] / (0.001 * cos(TAU * m * 0.5 / 256.0))      # after .7 of a quarter turn, in the square's middle (its edge soaks waves up)
		var tire := exp(-7.0 * dt * (0.05 + 1.5e-4 * k * k)); var turn := acos(clampf(c / tire, -1, 1)) / (PI * 0.5) / 0.7
		_say("SP1", absf(turn - 1.0) < 0.03, "a wave of %.2f m runs at %.3f of its true speed" % [lam, turn])
	# SP2: volume
	pool.fresh = true; pool.add(Vector3(0, 0, 0), 0.8, 0.5); pool.step(0.0); var s2 := pool.read("top", 2); var f2 := pool.read("top", 0); var m2 := pool.read("top", 1); var sum := 0.0; var dx: float = 72.0 / 256
	var far := s2[(128 * 256 + 128) * 4]
	for y in 256: for x in 256:
		var p := Vector2(wrapf((x + 0.5) * dx, -36, 36), wrapf((y + 0.5) * dx, -36, 36)); if p.length() < 12.0: sum += (s2[(y * 256 + x) * 4] - far) * dx * dx
	var here := s2[0] + f2[0] + m2[0]; var want := 0.5 / (TAU * 0.64)
	_say("SP2", absf(here - want) < 0.05 * want and absf(sum - 0.5 * (1.0 - 0.8 / sqrt(144.64))) < 0.056, "half a cubic metre 0.8 m down: %.4f m over it (%.4f), %.3f m3 within 12 m (%.3f)" % [here, want, sum, 0.5 * (1.0 - 0.8 / sqrt(144.64))])
	pool.add(Vector3(0, 0, 0), 0.8, -0.5); pool.step(0.0); var z := pool.read("top", 2); var most := 0.0
	for i in range(0, z.size(), 4): most = maxf(most, absf(z[i]))
	_say("SP2", most < 5e-4, "taken out again: %.6f m left" % most)
	# SP3: the V behind a body along the top. Kelvin: 19.5 deg to each side at any speed (waves that all ran alike would narrow it as she speeds up). Its edge is soft
	# (half as high some 2 to 6 deg further out, this near behind), so what is asked is where the waves fall to half
	for U: float in [1.6, 2.4]:
		pool.fresh = true; pool.step(0.0); var dt3 := 1.0 / 40.0; var was := Vector3(-8.0 * U, 0, 0); var V := 0.05; pool.add(was, 0.35, V)
		for i in 40 * 11: var now := was + Vector3(U * dt3, 0, 0); pool.add(now, 0.35, V); pool.add(was, 0.35, -V); was = now; pool.step(dt3 * (0.25 if fault == "kelvin" and U > 2.0 else 1.0))
		var c3 := pool.read("top", 2); var m3 := pool.read("top", 1); var dm: float = 20.0 / 256; var sx := 0.0; var sy := 0.0
		for b in 12:
			var back := (2.2 + b * 0.2) * TAU * U * U / 9.81; var bx := was.x - back; var e := PackedFloat32Array(); var top := 0.0
			for j in (30 if U < 2.0 else 48):
				var m := 0.0
				for i in 11:
					var px := bx + (i - 5) * 0.25; var py := (j + 0.5) * dx
					m = maxf(m, absf(c3[(posmod(j, 256) * 256 + posmod(floori(px / dx), 256)) * 4] + m3[(posmod(floori(py / dm), 256) * 256 + posmod(floori(px / dm), 256)) * 4]))
				e.append(m); top = maxf(top, m)
			for j in range(e.size() - 1, 0, -1): if e[j] > 0.5 * top: sx += back * back; sy += back * (j + 0.5) * dx; break
		var ang := rad_to_deg(atan(sy / sx)); _say("SP3", ang > 19.0 and ang < 26.5, "the V behind a body of %.1f m/s falls to half at %.1f deg" % [U, ang])
	# SP12: the white a dive leaves: thick at once, gone in seven seconds, never thicker than whole
	pool.fresh = true; pool.step(0.0); for i in 3: pool.whiten(Vector3(0.1 * i, 0, 0), 0.2, 0.3)
	pool.step(1.0 / 60.0); var w0 := pool.read("white", 0)[0]; for i in 30: pool.step(1.0 / 60.0)
	var w1 := pool.read("white", 0)[0]; for i in 0 if fault == "stamp" else 390: pool.step(1.0 / 60.0)
	var w4 := pool.read("white", 0)[0]; _say("SP12", w0 > 0.5 and w0 < 1.16 and w1 > 0.25 and w4 < 0.03, "a dive's white: %.2f at once, %.2f after half a second, %.3f after seven" % [w0, w1, w4])
	# SP13: a square that jumps along with a fast body brings nothing with it from its other side
	pool.fresh = true; pool.step(0.0); pool.add(Vector3(-2.0, 0, 0), 0.2, 0.01); pool.whiten(Vector3(-2.0, 0, 0), 0.2, 0.8); pool.step(1.0 / 60.0); pool.middle[0] = Vector2(1.0, 0.0); pool.step(1.0 / 60.0)
	var g := pool.read("white", 0); var x3 := floori(3.0 / 5.0 * 256.0); var ghost := g[x3 * 4]; pool.middle[0] = Vector2.ZERO; _say("SP13", ghost < 1e-3, "a square moved on by 1 m: %.4f of the white behind it shows up before it" % ghost)
	# SP14: a ship's part moves the water as far as the small square's edge, and nothing of it ends there: no ring of white round a hull that sets off
	pool.fresh = true; pool.step(0.0); var hx := 0.0
	for i in 30: pool.add(Vector3(hx, 0, 0), 0.9, -0.5); hx += 0.0012 * i; pool.add(Vector3(hx, 0, 0), 0.9, 0.5); pool.step(1.0 / 60.0)
	var g4 := pool.read("white", 0); var t4 := pool.read("top", 0); var top4 := 0.0; var st4 := 0.0; for i in 65536: top4 = maxf(top4, g4[i * 4]); st4 = maxf(st4, absf(t4[i * 4 + 1]))
	_say("SP14", top4 < 0.01 and st4 < 0.2, "a hull that sets off leaves %.3f white and slopes of %.2f at most" % [top4, st4])
	print("touch pool: ", "all PASS" if bad == 0 else "%d FAIL" % bad); quit(1 if bad else 0); return true

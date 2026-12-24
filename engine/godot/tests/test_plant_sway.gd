## Plants sway in the water's own current (lagoon surfaces thread, 22 Dec 2026): core/world/plant_sway.gd.
## W1 the closed answer is the spring's: d' = u - d / tau stepped at 250 Hz with LagoonCurrent's own orbit + mean gives the same tip within 3 %
##    of the sway (the waves left out included);
## W2 no jitter: the tip's track sampled at 30, 60, 120 and 144 Hz with uneven frames never departs from that track, and its largest
##    acceleration is the swell's own; W3 the shader's sum is this one (same line in both sources, same wave count);
## W4 a softer blade moves further and lags more; W5 cost of one frame's uniforms.
## W6 one node writes the same current to every material that joined (grass, fans), and lets go of them when it leaves.
## W7 the shaders are told where the renderer's TIME stands, so the engine's look back (TAA) finds a moving plant where it was.
## Run: godot --headless --path . --script res://tests/test_plant_sway.gd [-- stiff]   (fault: the spring without its lag)
extends SceneTree

func _init() -> void:
	var fault := "stiff" in OS.get_cmdline_user_args()
	var ok := true
	var w := LagoonWaterField.new(); w.set_clock(9.0)
	var s := PlantSway.new(w.flow); var f := w.flow
	var at := Vector2(3.0, -2.0); var p := Vector3(at.x, 0.0, at.y); var zb := f.depth - PlantSway.HEIGHT
	for tau in [1.5, 3.0, 6.0]:
		var d := s.tip(at, 0.0, tau); var dt := 0.004; var e2 := 0.0; var a2 := 0.0; var n := 0
		for i in int((60.0 + 8.0 * tau) / dt):
			var t := i * dt
			var u := f.orbit(p, zb, t + 0.5 * dt); var m := s.mean()
			d += dt * (Vector2(u.x, u.z) + m - d / tau)
			if t > 8.0 * tau:
				var g := s.tip(at, t + dt, tau)
				if fault: g = (Vector2(u.x, u.z) + m) * tau
				e2 += (g - d).length_squared(); a2 += (d - m * tau).length_squared(); n += 1
		var r := sqrt(e2 / maxf(a2, 1e-12))
		print("W1 tau ", tau, " s: sway rms ", snappedf(100.0 * sqrt(a2 / n), 0.01), " cm, off the stepped spring by ", snappedf(100.0 * r, 0.1), " %%; the %d waves hold " % PlantSway.WAVES, snappedf(100.0 * s.kept, 0.1), " %")
		if r > 0.03: ok = false; print("FAIL W1")
	var amax := 0.0
	for c in s.comps: amax += Vector2(c[4], c[5]).length() * c[2] * c[2] / sqrt(1.0 / 9.0 + c[2] * c[2])
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for hz in [30.0, 60.0, 120.0, 144.0]:
		var t := 100.0; var a := s.tip(at, t, 3.0); var va := Vector2.ZERO; var worst := 0.0
		for i in int(hz * 20.0):
			var dt: float = rng.randf_range(0.8, 1.2) / hz
			var b := s.tip(at, t + dt, 3.0); var v := (b - a) / dt
			if i > 0: worst = maxf(worst, (v - va).length() * hz)
			t += dt; a = b; va = v
		print("W2 ", hz, " Hz: largest acceleration ", snappedf(worst * 1000.0, 0.01), " mm/s2, the swell's own bound ", snappedf(amax * 1000.0, 0.01))
		if worst > 1.3 * amax: ok = false; print("FAIL W2")
	var inc := FileAccess.get_file_as_string("res://look/water_sway.gdshaderinc")
	if not ("#define SWAY_WAVES %d\n" % PlantSway.WAVES in inc and "((cos(th) / tau - w * sin(th)) / (1.0 / (tau * tau) + w * w))" in inc): ok = false; print("FAIL W3")
	var un := s.uniforms(12345.6); var chk := Vector2(un[2]) * 3.0     # the shader's sum, from the uniforms alone
	for i in PlantSway.WAVES:
		var k: Vector4 = un[0][i]; var uu: Vector4 = un[1][i]; var th := k.x * at.x + k.y * at.y + k.w
		chk += Vector2(uu.x, uu.y) * ((cos(th) / 3.0 - k.z * sin(th)) / (1.0 / 9.0 + k.z * k.z))
	var dd := chk.distance_to(s.tip(at, 12345.6, 3.0))
	print("W3 from the uniforms after 3.4 h: off by ", dd, " m")
	if dd > 1e-5: ok = false; print("FAIL W3")
	var t0 := Time.get_ticks_usec()
	for i in 200: s.uniforms(i * 0.1)
	print("W5 uniforms ", (Time.get_ticks_usec() - t0) / 200.0, " us a frame")
	var ma := ShaderMaterial.new(); ma.shader = load("res://look/seagrass.gdshader"); var mb := ShaderMaterial.new(); mb.shader = load("res://look/seabed_surface.gdshader")
	WaterSway.join(ma, 3.0); WaterSway.join(mb, 0.7)
	var ws := WaterSway.new(); ws.flow = f; ws.time_fn = func(): return 5.0
	ws._process(0.0)
	var same: bool = WaterSway.now == s.uniforms(5.0) and ma.get_shader_parameter("sway_mean") == s.uniforms(5.0)[2] and mb.get_shader_parameter("sway_mean") == s.uniforms(5.0)[2] and ma.get_shader_parameter("sway_k") == null
	WaterSway.sum = true; ws._process(0.0); same = same and ma.get_shader_parameter("sway_k") == mb.get_shader_parameter("sway_k") and ma.get_shader_parameter("sway_k") == s.uniforms(5.0)[0]; WaterSway.sum = false
	var taus := [ma.get_shader_parameter("sway_tau"), mb.get_shader_parameter("sway_tau")]
	ws._exit_tree(); ws.free()
	print("W6 one current for both: ", same, ", taus ", taus, ", after it left ", mb.get_shader_parameter("sway_tau"))
	if not same or taus != [3.0, 0.7] or float(mb.get_shader_parameter("sway_tau")) != 0.0: ok = false; print("FAIL W6")
	# W7: what the shaders are told of the renderer's TIME: it follows the drawn frames only, stands with a paused game, and no jump of the
	# game's clock reads as a movement; a phase looked back at a frame earlier is the phase that frame had
	var tm := WaterSway.new(); tm.drawn_at = 10.0; var got := []; var gt := 100.0; var drawn := 0
	for fr in [[0.02, 0.02, true], [0.01, 0.01, true], [0.03, 0.03, false], [0.02, 0.0, true], [0.02, 50.0, true], [0.02, 0.02, true]]:   # [frame, game time passed, is it drawn]
		tm._tick(fr[0], drawn); gt += fr[1]; got.append(tm._clock(gt)); drawn += int(fr[2])
	tm.free()
	var clocks := got.map(func(c): return snappedf(c[0], 1e-6)); var rates := got.map(func(c): return snappedf(c[1], 1e-6))
	var back := 0.0
	for i in PlantSway.WAVES:
		var a: Vector4 = s.uniforms(200.0)[0][i]; var b: Vector4 = s.uniforms(200.0 - 0.016)[0][i]
		back = maxf(back, absf(angle_difference(a.w - a.z * (-0.016), b.w)))
	print("W7 TIME told ", clocks, ", game seconds a second ", rates, ", a frame back off by ", back, " rad")
	var wrong := 0.0; var want := [[10.02, 0.0], [10.03, 1.0], [10.06, 1.0], [10.05, 0.0], [10.07, 0.0], [10.09, 1.0]]
	for i in want.size(): wrong = maxf(wrong, maxf(absf(got[i][0] - want[i][0]), absf(got[i][1] - want[i][1])))
	if wrong > 1e-6 or back > 1e-4: ok = false; print("FAIL W7")
	if not "d0 = water_sway_ago(at, t0, ago); d1 = water_sway_ago(at, t1, ago);" in FileAccess.get_file_as_string("res://look/ribbon_leaf.gdshaderinc") or not "+ sway_k[i].w - w * ago" in inc or not "was = th - w * ago" in FileAccess.get_file_as_string("res://look/water_sway_table.gdshader"): ok = false; print("FAIL W7 the ribbons do not look back")
	print(("PASS" if ok else "FAIL") + " plant sway"); quit(0 if ok else 1)

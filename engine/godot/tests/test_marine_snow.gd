## Marine snow drift (look thread, 28 Nov 2026): adapters/godot/motes.gd moves the ported Unreal marine snow (look/marine_snow.gdshader)
## with the water, as the Unreal OceanWorld plugin pushed Drift (mean current + the swell's orbit at the eye's depth).
## Checks: MS1 the swell's wavenumber solves w^2 = g k tanh(k h); MS2 at the surface the orbit's vertical reach is Hs / 2, at the floor 0;
## MS3 the horizontal reach is a cosh(k (h - z)) / sinh(k h) (linear theory) and wider than the vertical (shallow water); MS4 after
## 100 s the mean drift is CURRENT x 100 s along the wind; MS5 the shader takes the Unreal v21 density (20 / m3).
## MS6 a cloud made 10 s into the game shows the water at the game's time (clock.t, as the girl and the fish read it), and holds while paused.
## Run: godot --headless --path . --script res://tests/test_marine_snow.gd [-- --fault]   (exit 0 = pass; --fault flips the orbit's depth)
extends SceneTree

func _init():
	var fault := "--fault" in OS.get_cmdline_user_args()
	var ok := true
	var m := Motes.new()
	var w := TAU / Motes.SWELL_TP
	var k: float = m._k
	var res := w * w - 9.81 * k * tanh(k * Motes.DEPTH)
	print("MS1 swell k ", snappedf(k, 1e-5), " rad/m (wavelength ", snappedf(TAU / k, 0.1), " m), residual ", res)
	if absf(res) > 1e-6: ok = false; print("FAIL MS1 dispersion")
	var a := 0.5 * Motes.SWELL_HS
	var vmax := 0.0; var vfloor := 0.0; var hmax := 0.0
	for i in 400:
		var t := i * Motes.SWELL_TP / 400.0
		var zs := (Motes.DEPTH if fault else 0.0)
		vmax = maxf(vmax, absf(m.drift_at(t, zs).y))
		vfloor = maxf(vfloor, absf(m.drift_at(t, Motes.DEPTH).y))
		var hv := m.drift_at(t, 2.0) - Vector3(cos(deg_to_rad(Motes.WIND_DEG)), 0, sin(deg_to_rad(Motes.WIND_DEG))) * Motes.CURRENT * t
		hmax = maxf(hmax, Vector2(hv.x, hv.z).length())
	print("MS2 vertical reach at the surface ", snappedf(vmax, 1e-5), " m (Hs/2 ", a, "), at the floor ", snappedf(vfloor, 1e-6))
	if absf(vmax - a) > 1e-4 or vfloor > 1e-6: ok = false; print("FAIL MS2 vertical orbit")
	var hexp := a * cosh(k * (Motes.DEPTH - 2.0)) / sinh(k * Motes.DEPTH)
	print("MS3 horizontal reach 2 m down ", snappedf(hmax, 1e-5), " m (theory ", snappedf(hexp, 1e-5), ")")
	if absf(hmax - hexp) > 2e-4 or hmax <= a: ok = false; print("FAIL MS3 horizontal orbit")
	var dm := m.drift_at(100.0 * Motes.SWELL_TP / Motes.SWELL_TP * 1.0, 2.0)
	var mean := Vector3(cos(deg_to_rad(Motes.WIND_DEG)), 0, sin(deg_to_rad(Motes.WIND_DEG))) * Motes.CURRENT * 100.0
	print("MS4 drift after 100 s ", dm, " (mean ", mean, ")")
	if (dm - mean).length() > hexp + a + 1e-4: ok = false; print("FAIL MS4 mean drift")
	var dens = (m.material_override as ShaderMaterial).get_shader_parameter("density")
	print("MS5 density ", dens, " / m3")
	if absf(float(dens) - 20.0) > 1e-6: ok = false; print("FAIL MS5 density")
	var c := SimClock.new(12.0, 1.0 / 60.0)
	for i in 600: c.step()
	m.clock = null if fault else c
	m._process(0.02)
	var mat := m.material_override as ShaderMaterial
	var frac := Engine.get_physics_interpolation_fraction() * c.dt
	var off: float = ((mat.get_shader_parameter("drift") as Vector3) - m.drift_at(c.t + frac, 2.0)).length()
	c.paused = true; var held: Vector3 = mat.get_shader_parameter("drift")
	m._process(0.02)
	var moved: float = ((mat.get_shader_parameter("drift") as Vector3) - held).length()
	print("MS6 off the game clock's drift ", snappedf(off, 1e-6), " m; moved while paused ", snappedf(moved, 1e-6), " m")
	if off > 1e-4 or moved > 1e-6: ok = false; print("FAIL MS6 game clock")
	# MS7 (23 Dec): the quads' cells are all the cells that the walk along a pixel's ray can come through, wherever in its own cell the eye is, and what is
	# set on this node's material reaches them (planted fault: one ring of cells short)
	var have := {}; var cells := Motes.quad_cells()
	for c0 in cells:
		var at := Vector3i(c0.round())
		if not fault or maxi(absi(at.x), maxi(absi(at.y), absi(at.z))) < int(Motes.REACH / Motes.CELL): have[at] = true
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var missing := 0; var met := {}
	for n in 20000:
		var q := Vector3(rng.randf(), rng.randf(), rng.randf()); var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		for j in 101:
			var cell := Vector3i((q + d * (Motes.REACH / Motes.CELL) * j / 100.0).floor()); met[cell] = true
			if not have.has(cell): missing += 1
	mat.set_shader_parameter("snow_k", 0.37); m._process(0.02)
	var got: float = (m._quads.material_override as ShaderMaterial).get_shader_parameter("snow_k")
	print("MS7 quads ", m._quads.multimesh.instance_count, ", cells the walk can meet ", met.size(), ", of them without a quad ", missing, "; a setting handed on ", snappedf(got, 0.01))
	if missing > 0 or m._quads.multimesh.instance_count != cells.size() or absf(got - 0.37) > 1e-5: ok = false; print("FAIL MS7 a quad for every cell")
	m.free()
	print("PASS marine snow" if ok else "FAIL marine snow")
	quit(0 if ok else 1)

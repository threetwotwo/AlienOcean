## Lagoon current (Audit lagoon slice gaps thread, 29 Nov 2026): core/world/lagoon_current.gd, the Unreal OceanWorld plugin v7 flow
## (Velocity / MeanCurrent) + the curl-noise eddy layer, behind LagoonWaterField.current().
## C1 orbits: the bed rms of orbit() over a long record matches surge_rms (the plugin's readout) within 15 %;
## C2 orbits fall off with depth (surface rms > mid > bed), the vertical orbit is 0 at the bed;
## C3 wind drift: surface drift = 3 % of the wind (plugin), less the resolved Stokes along the wind, decays over 0.7 m;
## C4 tide from continuity: depth mean of the tide part = WATER_BEHIND x rate / h, shoreward, 0 at the bed (1/7 law);
## C5 eddies divergence-free (|div| < 1 % of |grad|) and 10-60 % of the flow that feeds them (mean and surge) at their peak;
## C6 nothing above the water; C7 cost: one current() under 150 us (GDScript, cloud CPU);
## C8 the drawn sea's spectrum: the components' Hs within 15 % of SeaSpectrum.moments() Hs; C9 no jitter at 30/60/120 Hz.
## C10 a swell keeps its period in the shallows (22 Dec: the 12 s swell had swung over 35 s).
## Run: godot --headless --path . --script res://tests/test_lagoon_current.gd [-- --fault]   (exit 0 = pass; --fault drops the depth factor)
extends SceneTree

func _init():
	var fault := "--fault" in OS.get_cmdline_user_args()
	var ok := true
	var w := LagoonWaterField.new(); w.set_clock(9.0)
	var f: LagoonCurrent = w.flow
	var h := f.depth
	var p := Vector3(3.0, 0.0, 4.0)
	# C1, C2
	var sb := 0.0; var sm := 0.0; var ss := 0.0; var vb := 0.0; var n := 2000
	for i in n:
		var t := i * 0.37
		var ob := f.orbit(p, h if not fault else 0.0, t); var om := f.orbit(p, 0.5 * h, t); var os := f.orbit(p, 0.0, t)
		sb += ob.x * ob.x + ob.z * ob.z; sm += om.x * om.x + om.z * om.z; ss += os.x * os.x + os.z * os.z; vb = maxf(vb, absf(ob.y))
	sb = sqrt(sb / n); sm = sqrt(sm / n); ss = sqrt(ss / n)
	print("C1 bed orbit rms ", snappedf(sb, 1e-5), " m/s vs surge_rms ", snappedf(f.surge_rms, 1e-5))
	if absf(sb - f.surge_rms) > 0.15 * f.surge_rms: ok = false; print("FAIL C1")
	print("C2 orbit rms surface ", snappedf(ss, 1e-5), " mid ", snappedf(sm, 1e-5), " bed ", snappedf(sb, 1e-5), "; vertical at bed ", vb)
	if not (ss > sm and sm > sb) or vb > 1e-6: ok = false; print("FAIL C2")
	# C3 (tide off for a clean read)
	f.tide_rate = 0.0; f.refresh()
	var wd := deg_to_rad(float(f.params.wind_deg)); var wdir := Vector3(cos(wd), 0, sin(wd))
	var st0 := Vector3.ZERO
	for c in f.comps:
		var s := f._depth_factors(c[2], 0.0, h)
		st0 += Vector3(c[0], 0.0, c[1]) * (c[4] * c[4] * c[3] * c[2] * s.z)
	var pu := Vector3(cos(deg_to_rad(LagoonCurrent.SHORE_DEG)), 0, sin(deg_to_rad(LagoonCurrent.SHORE_DEG))) * f.pump * 8.0 / 7.0   # pumping at the surface (1/7 law)
	var drift0 := (f.mean(0.0) - st0 - pu).dot(wdir)
	var want := 0.03 * float(f.params.U10) - f.stokes_surface.dot(wdir)
	print("C3 wind drift at the surface ", snappedf(drift0, 1e-5), " m/s (want ", snappedf(want, 1e-5), "), wind 3 % = ", 0.03 * float(f.params.U10))
	if absf(drift0 - want) > 1e-4: ok = false; print("FAIL C3")
	# C4
	var m0 := []
	for i in 21: m0.append(f.mean(h * i / 20.0))
	f.tide_rate = 1e-4; f.refresh()
	var sd := deg_to_rad(LagoonCurrent.SHORE_DEG); var sdir := Vector3(cos(sd), 0, sin(sd))
	var avg := 0.0
	for i in 21:
		var dv: float = (f.mean(h * i / 20.0) - m0[i]).dot(sdir)
		avg += dv * (0.5 if i == 0 or i == 20 else 1.0)
	avg /= 20.0
	var bed: float = (f.mean(h) - m0[20]).dot(sdir)
	var tw := LagoonCurrent.WATER_BEHIND * 1e-4 / h
	print("C4 tide depth mean ", snappedf(avg, 1e-5), " m/s (continuity ", snappedf(tw, 1e-5), "), at the bed ", snappedf(bed, 1e-6))
	if absf(avg - tw) > 0.06 * tw or bed > 0.05 * tw: ok = false; print("FAIL C4")   # bed: the 1/7 law is steep there and the 2 cm table rounds it
	w.set_clock(9.0)
	# C5
	var q := Vector3(3.1, 1.2, 4.3); var e := 0.005
	var dvg := 0.0; var gr := 0.0
	for ax in 3:
		var d := Vector3.ZERO; d[ax] = e
		var a := f.eddies(q + d, 1.2, 5.0); var b := f.eddies(q - d, 1.2, 5.0)
		dvg += (a[ax] - b[ax]) / (2.0 * e); gr += ((a - b) / (2.0 * e)).length()
	var mx := 0.0
	for i in 400: mx = maxf(mx, f.eddies(Vector3(i * 0.37, 1.2, i * 0.23), 1.2, i * 0.5).length())
	var um := sqrt(f.mean(0.5 * h).length_squared() + f.surge_rms * f.surge_rms)   # the flow over the bed that feeds the eddies (eddies()): the mean and the swell's surge
	print("C5 eddy div ", dvg, " vs |grad| ", gr, "; peak ", snappedf(mx, 1e-5), " m/s = ", snappedf(100.0 * mx / um, 0.1), " % of the flow that feeds them ", snappedf(um, 1e-5))
	if absf(dvg) > 0.01 * gr or mx < 0.1 * um or mx > 0.6 * um: ok = false; print("FAIL C5")
	# C6
	var up := w.current(Vector3(0, w.level + 0.2, 0), 1.0)
	print("C6 above the water ", up)
	if up != Vector3.ZERO: ok = false; print("FAIL C6")
	# C7
	var t0 := Time.get_ticks_usec()
	for i in 500: w.current(Vector3(i * 0.1, 1.0, 2.0), i * 0.03)
	var us := (Time.get_ticks_usec() - t0) / 500.0
	print("C7 current() ", snappedf(us, 0.1), " us")
	if us > 150.0: ok = false; print("FAIL C7")
	# C8
	var vh := 0.0
	for c in f.comps: vh += 0.5 * c[4] * c[4]
	var hs := 4.0 * sqrt(vh)
	var hs_sea: float = SeaSpectrum.moments(SeaSpectrum.derive(SeaSpectrum.LAGOON)).hs
	print("C8 components Hs ", snappedf(hs, 1e-4), " m vs the drawn sea ", snappedf(hs_sea, 1e-4), " m")
	if absf(hs - hs_sea) > 0.15 * hs_sea: ok = false; print("FAIL C8")
	# C10 the swell keeps the period it was asked for (12 s), at any depth: the orbit's energy-mean period at the bed within 15 %
	for dd in [1.5, 2.4, 6.0]:
		var par: Dictionary = SeaSpectrum.LAGOON.duplicate(); par.depth = dd
		var fc := LagoonCurrent.new(par); var su := 0.0; var sw := 0.0
		for c in fc.comps:
			var ub: float = c[4] * c[3] * fc._depth_factors(c[2], -dd, dd).x
			su += ub * ub; sw += ub * ub * c[3]
		var tp := TAU * su / sw
		print("C10 swell period at the bed, ", dd, " m deep: ", snappedf(tp, 0.1), " s (asked ", par.swell_tp, "); bed rms ", snappedf(fc.surge_rms, 1e-4), " m/s")
		if absf(tp - par.swell_tp) > 0.15 * par.swell_tp: ok = false; print("FAIL C10")
	# C9 no jitter (Gary's rule; motes integrate current() at the eye): the drift of a swimming eye over 10 s agrees at 30/60/120 Hz
	# within 2 mm, and its frame-to-frame acceleration never spikes (max |d2x| < 4 x its mean)
	var ends := []
	for hz in [30.0, 60.0, 120.0]:
		var dt: float = 1.0 / hz; var x := Vector3.ZERO; var vp := Vector3.ZERO; var acc := []
		for i in int(10.0 * hz):
			var tt := i * dt
			var eye := Vector3(1.0 + 0.6 * tt, 1.3 + 0.2 * sin(tt), 2.0)   # swimming 0.6 m/s, bobbing
			var v := w.current(eye, tt)
			if i > 0: acc.append((v - vp).length())
			vp = v; x += v * dt
		var am := 0.0; var ax := 0.0
		for a in acc: am += a; ax = maxf(ax, a)
		am /= acc.size()
		ends.append(x)
		print("C9 ", hz, " Hz drift ", x, " max step ", snappedf(ax, 1e-7), " mean ", snappedf(am, 1e-7))
		if ax > 4.0 * am + 1e-6: ok = false; print("FAIL C9 spike")
	var spread: float = maxf((ends[0] - ends[2]).length(), (ends[1] - ends[2]).length())
	print("C9 rate spread ", snappedf(spread, 1e-5), " m")
	if spread > 0.002: ok = false; print("FAIL C9 rates")
	print("PASS lagoon current" if ok else "FAIL lagoon current")
	quit(0 if ok else 1)

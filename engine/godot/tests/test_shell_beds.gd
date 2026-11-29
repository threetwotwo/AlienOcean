## Shell beds (Audit lagoon slice gaps thread, 29 Nov 2026): core/world/shell_beds.gd, the Debris Maker's shell-bed rule + meshes.
## S1 the same cell gives the same shells (rebuilt tiles never change); S2 shells per m2 = dens x visible tau / life (cockle 0.375, cone
## 0.015; visible tau 1.875 yr = destroyed 30 yr or buried 2 yr) within 8 % over 40000 cells; S3 stage shares = the exponential age law
## within 1.5 points; S4 sizes inside each bed's range; S5 all 16 sand meshes (2 kinds x 4 stages x 2 variants, tiny) decode, rest on
## y = 0, normals point out of the shell, faces wound clockwise for Godot (front = outside).
## Run: godot --headless --path . --script res://tests/test_shell_beds.gd [-- --fault]   (exit 0 = pass; --fault breaks the winding)
extends SceneTree

func _init():
	var fault := "--fault" in OS.get_cmdline_user_args()
	var ok := true
	var sb := ShellBeds.new()
	# S1
	var a := sb.cell_shells(12, -7); var b := sb.cell_shells(12, -7)
	var same := a.size() == b.size()
	for i in mini(a.size(), b.size()): same = same and a[i].x == b[i].x and a[i].stage == b[i].stage
	print("S1 cell (12,-7) ", a.size(), " shells, rebuilt same: ", same)
	if not same: ok = false; print("FAIL S1")
	# S2-S4
	var cnt := {"cockle": 0, "cone": 0}; var st := {"fresh": 0, "broken": 0, "colonised": 0, "encrusted": 0}; var n := 0; var bad_b := 0
	for iz in 200:
		for ix in 200:
			for s in sb.cell_shells(ix, iz):
				cnt[s.kind] += 1; st[s.stage] += 1; n += 1
				var B: Dictionary = ShellBeds.BEDS[s.kind]
				if s.b < B.b[0] - 1e-6 or s.b > B.b[1] + 1e-6: bad_b += 1
	for kind in cnt:
		var B: Dictionary = ShellBeds.BEDS[kind]
		var want: float = B.dens * ShellBeds.visible_tau() / B.life
		var got: float = cnt[kind] / 40000.0
		print("S2 ", kind, " ", snappedf(got, 0.001), " per m2 (rule ", want, ")")
		if absf(got - want) > 0.08 * want: ok = false; print("FAIL S2")
	var T := ShellBeds.visible_tau()
	var th := {"fresh": 1.0 - exp(-0.5 / T), "broken": exp(-0.5 / T) - exp(-2.0 / T), "colonised": exp(-2.0 / T) - exp(-8.0 / T), "encrusted": exp(-8.0 / T)}
	for k in st:
		var got: float = 100.0 * st[k] / n
		print("S3 ", k, " ", snappedf(got, 0.1), " % (law ", snappedf(100.0 * th[k], 0.1), " %)")
		if absf(got - 100.0 * th[k]) > 1.5: ok = false; print("FAIL S3")
	print("S4 sizes outside the bed range: ", bad_b)
	if bad_b > 0: ok = false; print("FAIL S4")
	# S5
	var nm := 0
	for kind in ShellBeds.BEDS:
		for stg in ShellBeds.STAGES:
			for v in 2:
				var e := ShellBeds.mesh("%s|%s|%d|tiny" % [kind, stg, v])
				if e.is_empty(): ok = false; print("FAIL S5 missing ", kind, stg, v); continue
				nm += 1
				var arr: Array = e.mesh.surface_get_arrays(0)
				var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				if fault:
					for t in I.size() / 3: var t0 := I[3 * t + 1]; I[3 * t + 1] = I[3 * t + 2]; I[3 * t + 2] = t0
				var ymin := 1e9; var c := Vector3.ZERO
				for p in V: ymin = minf(ymin, p.y); c += p
				c /= V.size()
				var cw := 0; var outn := 0
				for t in I.size() / 3:
					var p0 := V[I[3 * t]]; var p1 := V[I[3 * t + 1]]; var p2 := V[I[3 * t + 2]]
					var nn := N[I[3 * t]] + N[I[3 * t + 1]] + N[I[3 * t + 2]]
					if (p1 - p0).cross(p2 - p0).dot(nn) < 0.0: cw += 1    # Godot front face = clockwise seen from the normal side
					if nn.dot((p0 + p1 + p2) / 3.0 - c) > 0.0: outn += 1
				var nt := I.size() / 3
				if absf(ymin) > 1e-4 or cw < 0.95 * nt or outn < 0.7 * nt:
					ok = false; print("FAIL S5 ", kind, " ", stg, " ", v, " ymin ", ymin, " cw ", cw, "/", nt, " outward ", outn)
	print("S5 meshes ", nm, "/16")
	if nm != 16: ok = false
	print("PASS shell beds" if ok else "FAIL shell beds")
	quit(0 if ok else 1)

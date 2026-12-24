## Every animal its own (core/m36_individual). ID1 the same number gives the same animal, always (golden numbers: a change here changes every fish anybody knows).
## ID2 a temperament is spread evenly over 0 .. 1 and its three values, and neighbours in a school, have nothing to do with each other. ID3 a build and a coat stay
## near the species. ID4 what a record says by hand wins, the rest stays. Planted: a school whose fish all carry one number; numbers handed out by load order.
extends SceneTree
const I := preload("res://core/m36_individual/individual.gd")
func _corr(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var n := a.size(); var ma := 0.0; var mb := 0.0
	for i in n: ma += a[i] / n; mb += b[i] / n
	var sab := 0.0; var sa := 0.0; var sb := 0.0
	for i in n: sab += (a[i] - ma) * (b[i] - mb); sa += (a[i] - ma) ** 2; sb += (b[i] - mb) ** 2
	return sab / sqrt(maxf(sa * sb, 1e-12))
func _init() -> void:
	var bad := [0]; var say := func(id: String, ok: bool, t: String) -> void:
		print("%s %s %s" % ["PASS" if ok else "FAIL", id, t]); bad[0] += int(not ok)
	var w := I.of(7, 3); var t := I.temper(w)
	say.call("ID1", w == I.of(7, 3) and str(t) == str(I.temper(w)), "who %d temper %s" % [w, t])
	var N := 4000; var cols := []; var spread_ok := true; var worst := 0.0
	for nm in I.TEMPER:
		var c := PackedFloat64Array(); var bins := PackedInt32Array(); bins.resize(10)
		for i in N: var v: float = I.temper(I.of(11, i))[nm]; c.append(v); bins[mini(int(v * 10.0), 9)] += 1
		for b in bins: spread_ok = spread_ok and absf(b - N / 10.0) < 0.2 * N / 10.0
		cols.append(c)
	for a in 3: for b in 3: if a < b: worst = maxf(worst, absf(_corr(cols[a], cols[b])))
	for a in 3: worst = maxf(worst, absf(_corr(cols[a].slice(0, N - 1), cols[a].slice(1))))
	say.call("ID2", spread_ok and worst < 0.06, "largest correlation %.3f" % worst)
	var far := 0.0; var sd := 0.0
	for i in N: var b := I.build(I.of(5, i)); far = maxf(far, absf(b.depth)); sd += b.depth ** 2 / N
	say.call("ID3", far <= 0.131 and sqrt(sd) > 0.035, "depth: sd %.3f, furthest %.3f" % [sqrt(sd), far])
	var h := {"temper": {"bold": 0.95}, "coat": {"warm": -0.8}}; var th := I.temper(w, h)
	say.call("ID4", th.bold == 0.95 and th.lively == t.lively and I.coat(w, h).warm == -0.8 and I.coat(w, h).marks == I.coat(w).marks, "by hand")
	var same := PackedFloat64Array(); for i in 50: same.append(I.temper(I.of(9, 0)).bold)
	var lo := 1.0; var hi := 0.0
	for v in same: lo = minf(lo, v); hi = maxf(hi, v)
	say.call("ID planted", hi - lo < 1e-9 and I.of(9, 0) != I.of(9, 1) and I.of(9, 1) != I.of(10, 0), "one number for all = one animal; a school's do differ")
	# a fish's marks lie a little apart on its two sides, and still meet in one piece over its back: the side the shader reads the coat's bend by does not jump at the middle line (25 Dec)
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); var mid := float(code.get_slice("const float WHO_MID = ", 1).get_slice(";", 0)); var line := code.get_slice("float side_ = ", 1).get_slice(";", 0)
	var step := func(of: String) -> float:
		var e := Expression.new(); if e.parse(of, ["rest", "WHO_MID"]) != OK: return INF
		return absf(float(e.execute([Vector3(0, 0, 1e-4), mid])) - float(e.execute([Vector3(0, 0, -1e-4), mid])))
	say.call("ID5", step.call(line) < 0.01 and step.call("sign(rest.z)") > 1.0 and not "sign(rest.z)" in code, "over the back the two sides' marks part by %.4f of the whole within 0.0002 of a body (planted, a side of its own from the middle on: %.1f)" % [step.call(line), step.call("sign(rest.z)")])
	quit(int(bad[0] > 0))

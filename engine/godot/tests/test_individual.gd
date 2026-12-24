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
	# a fish's marks lie apart on its two sides, and still cross its back in one piece, nearly straight (25 Dec): the shader's own field (who_wave.x), walked over 300 backs. Planted: a side of its
	# own from the middle line on (a step), and the two parted within a twentieth of a body (waves)
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); var e := Expression.new(); e.parse("Vector3" + code.get_slice("const vec3 WHO_RUN = vec3", 1).get_slice(", WHO_RUN_W", 0)); var run: Vector3 = e.execute()
	var over := func(through: Callable) -> Array:
		var spans := []; var steps := 0.0; var apart := 0.0; var r := RandomNumberGenerator.new(); r.seed = 5
		for i in 300:
			var x := r.randf_range(-0.3, 0.3) * run.x; var y := r.randf_range(0.05, 0.2) * run.y; var g := r.randf() * 50.0; var wv := func(z: float) -> float: return sin((x + g) * 2.1 + 1.7 * sin((y + g) * 1.3 + through.call(z) + g))
			var was: float = wv.call(-0.05); var lo_ := was; var hi_ := was
			for k in 101: var v: float = wv.call(-0.05 + 0.001 * k); steps = maxf(steps, absf(v - was)); was = v; lo_ = minf(lo_, v); hi_ = maxf(hi_, v)
			spans.append(hi_ - lo_); apart += (wv.call(-0.1) - wv.call(0.1)) ** 2 / 300.0
		spans.sort(); return [snappedf(spans[150], 0.01), snappedf(steps, 0.001), snappedf(sqrt(apart), 0.01)]
	var new_: Array = over.call(func(z): return z * run.z); var old_: Array = over.call(func(z): return signf(z) * 2.0); var quick: Array = over.call(func(z): return clampf(z / 0.05, -1.0, 1.0) * 2.0)
	say.call("ID5", not "sign(rest.z)" in code and new_[0] < 0.6 and new_[1] < 0.05 and new_[2] > 0.7 and old_[1] > 0.5 and quick[0] > 1.0, "marks over the back [how far they swing, largest step, how far the flanks lie apart], x the bend: %s (planted: a side of its own %s, parted too fast %s)" % [new_, old_, quick])
	quit(int(bad[0] > 0))

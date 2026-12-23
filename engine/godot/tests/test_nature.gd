## Nature test 0.1.0: core/m08_wary/NATURE_PASS.md N1 to N8. Run: godot --headless --path . --script res://tests/test_nature.gd
extends SceneTree
const Nature := preload("res://core/m08_wary/nature.gd")
const Colony := preload("res://core/m08_wary/wary_colony.gd")
const Shift := preload("res://core/m35_lives/shift.gd")
const Lamps := preload("res://core/m35_lives/lamps.gd")
const Level := preload("res://blockout/blockout_level.gd")
var bad := 0
func say(id: String, ok: bool, s: String) -> void: bad += int(not ok); print("%s %s: %s" % ["PASS" if ok else "FAIL", id, s])

func ranks(a: Array) -> Array:
	var ix := range(a.size()); ix.sort_custom(func(x, y): return a[x] < a[y]); var r := []; r.resize(a.size())
	for k in ix.size(): r[ix[k]] = float(k)
	return r
func corr(a: Array, b: Array) -> float:
	var x := ranks(a); var y := ranks(b); var m := (a.size() - 1) / 2.0; var s := 0.0; var q := 0.0
	for i in a.size(): s += (x[i] - m) * (y[i] - m); q += (x[i] - m) * (x[i] - m)
	return s / q
## the mean of v over the quarter with the highest / lowest key
func quarters(key, v: Array) -> Array:
	var r := ranks(Array(key)); var n := v.size(); var hi := 0.0; var lo := 0.0; var a := 0; var b := 0
	for i in n:
		if r[i] >= n * 0.75: hi += v[i]; a += 1
		elif r[i] < n * 0.25: lo += v[i]; b += 1
	return [hi / a, lo / b]

## alone, each in a colony of one with the number it has in the group: how near she gets, and how soon it is back
func one(i: int, by: Dictionary, calm: float) -> Dictionary:
	var c := Colony.new(); c.setup(PackedVector3Array([Vector3.ZERO]), i, {"named": {"0": by}}); var d := 6.0; var t := 0.0
	while t < calm: c.step(1.0 / 30.0, Vector3(4.5, 0, 0), 0.1); t += 1.0 / 30.0
	while c._in[0] == 0 and d > 0.0: d -= 1.0 / 30.0; c.step(1.0 / 30.0, Vector3(d, 0, 0), 1.0)
	t = 0.0
	while c.out[0] < 0.9 and t < 30.0 or t < 0.2: c.step(1.0 / 30.0, Vector3(30, 0, 0), 0.0); t += 1.0 / 30.0
	return {"near": d, "back": t}

func _init() -> void: call_deferred("go")
func go() -> void:
	var g := Nature.group(5, 240); var near := []; var known := []; var back := []
	for i in 240:
		var who := {"who": Nature.Individual.of(5, i)}; var a := one(i, who, 0.0); near.append(a.near); back.append(a.back)
		known.append(one(i, {"who": who.who, "temper": {"bold": 0.5}}, 12.0).near)
	var q := quarters(g.bold, near); say("N1", q[0] < q[1] * 0.75, "she gets to %.2f m of the boldest quarter, %.2f m of the shyest" % q)
	q = quarters(g.curious, known); say("N2", q[0] < q[1] * 0.92, "after 12 s of calm: %.2f m of the most curious quarter, %.2f m of the least" % q)
	q = quarters(g.lively, back); say("N3", q[0] < q[1] * 0.85, "back out after %.1f s the liveliest quarter, %.1f s the quietest" % q)

	var P: Dictionary = Level.load_record("res://sandboxes/grey_dusk/profile.json"); var S = load("res://blockout/blockout_shift.gd").new(); var sh := Shift.new(); var place: Dictionary = S.place_of(P.shift, 2.4); S.free()
	sh.setup(place, 3, P.shift.get("params", {})); var left := []; left.resize(sh.n); left.fill(1e6); var sky := 400.0; var t := 0.0
	while t < 400.0 and left.has(1e6):
		sky *= exp(-1.0 / 30.0 / 25.0); sh.step(1.0 / 30.0, sky, Vector3(0, 1e6, 0), 0.0); t += 1.0 / 30.0
		for i in sh.n: if left[i] > 1e5 and sh.state[i] == Shift.GO: left[i] = t
	var c := -corr(left, Array(sh.nature.bold)); say("N4", c >= 0.4 and left.count(1e6) == 0, "the bolder leave the cave earlier: rank correlation %.2f, %d of %d left" % [c, sh.n - left.count(1e6), sh.n])

	var sum := 0.0
	for s in 12:
		var L := Lamps.new(); L.setup({"rooms": [[Vector3.ZERO, 3.0]], "way": [Vector3(-2, 0, 0), Vector3(2, 0, 0)]}, s + 1); t = 0.0; var on := []; on.resize(L.n); on.fill(1e6)
		while t < 5.0: L.step(1.0 / 30.0, Vector3(0, 1e6, 0), 0.0); t += 1.0 / 30.0
		while t < 8.0: L.step(1.0 / 30.0, Vector3.ZERO, 4.0); t += 1.0 / 30.0
		var gone: Array = range(L.n).filter(func(i): return L.state[i] == Lamps.DARK)
		while t < 80.0:
			L.step(1.0 / 30.0, Vector3(0, 1e6, 0), 0.0); t += 1.0 / 30.0
			for i in gone: if on[i] > 1e5 and L.state[i] != Lamps.DARK: on[i] = t
		sum -= corr(gone.map(func(i): return on[i]), gone.map(func(i): return L.nature.bold[i])) / 12.0
	say("N5", sum >= 0.2, "the bolder light up again earlier: rank correlation %.2f" % sum)

	var big := Nature.group(9, 2000); var m := 0.0
	for b in big.bold: m += Nature.reach_k(b) / 2000.0
	say("N6", absf(m - 1.0) < 0.02, "mean reach of 2000: %.3f of the record's" % m)
	var h := Nature.group(5, 240, {"3": {"temper": {"bold": 0.9}}}); var same: bool = is_equal_approx(h.bold[3], 0.9) and h.lively == g.lively and h.curious == g.curious
	for i in 240: same = same and (i == 3 or h.bold[i] == g.bold[i])
	say("N7", same, "the one written by hand is as written, the others are themselves")
	var homes := PackedVector3Array(); for i in 60: homes.append(Vector3(i * 0.1, 0, 0))
	var col := Colony.new(); col.setup(homes, 5); col.flinch(0.4); col.step(1.0 / 30.0, Vector3(0, 0, 90), 0.0); var hid := 0.0; var stay := 0.0; var k := 0
	for i in 60:
		if col._in[i] == 1: hid += col.nature.bold[i]; k += 1
		else: stay += col.nature.bold[i]
	say("N8", k > 0 and k < 60 and hid / k < stay / (60 - k), "%d of 60 flinch, mean bold %.2f; the rest %.2f" % [k, hid / maxi(k, 1), stay / maxi(60 - k, 1)])
	var W = preload("res://core/m08_wary/wariness.gd"); var far := 9.0; var calm_ := []
	for b in [0.0, 0.5, 1.0]:
		var one_: Dictionary = W.DEFAULTS.duplicate(); Nature.shape(one_, {"bold": b, "curious": 0.5}); far = minf(far, W.reach(W.SPRINT, 0.0, one_) / W.reach(W.SPRINT, 0.0, W.DEFAULTS)); calm_.append(W.reach(1.0, 0.0, one_))
	say("N10", far >= 0.99 and calm_[2] < calm_[0] * 0.7, "in a rush the boldest flees at %.2f of its kind's distance; calm she gets to %.1f m of it, %.1f m of the shyest" % [far, calm_[2], calm_[0]])
	print("%d failed" % bad); quit(bad)

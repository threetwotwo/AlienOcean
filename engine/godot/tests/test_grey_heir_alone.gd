## Grey heir test 0.1.0 (24 Dec 2026): the clownfish family some days after its mother is gone (core/m35_lives/family.gd), and the count of her visits (core/m37_days/heir.gd). Measured by tests/heir_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_heir_alone.gd -- [--from seed] [--day d] [--secs s] [--hz h] [--who none|calm] | --visits 1
extends SceneTree
const Family := preload("res://core/m35_lives/family.gd")
const Heir := preload("res://core/m37_days/heir.gd")
var o := {"from": 1.0, "day": 1.0, "secs": 600.0, "hz": 30.0, "who": "none", "visits": 0.0}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	print("RES ", JSON.stringify(_visits() if o.visits > 0.0 else _run())); quit()

func _visit(h, secs: float, hatching: bool) -> float:      # one visit, saved and loaded again
	h.arrive(); var g: float = h.gone()
	for i in int(secs * 10.0): h.step(0.1, hatching)
	var s: Dictionary = JSON.parse_string(JSON.stringify(h.save())); h.load_from(s); return g
func _visits() -> Dictionary:
	var h = Heir.new(); var before := []; for i in 5: before.append(_visit(h, 200.0, false))
	before.append(_visit(h, 200.0, true)); var after := []
	for i in 7: after.append(_visit(h, 200.0, false))
	var k = Heir.new(); _visit(k, 200.0, true); var short := [_visit(k, 200.0, false), _visit(k, 20.0, false), _visit(k, 200.0, false), _visit(k, 200.0, false)]
	var odd := []
	for d in [null, 3, "x", {}, {"seen": "yes", "visits": 4}, {"seen": true, "visits": "many"}, {"seen": true, "visits": -3}, {"seen": true, "visits": 1e12}, {"seen": false, "visits": 3}]: var q = Heir.new(); q.load_from(d); q.arrive(); odd.append(q.gone())
	return {"before": before, "after": after, "short": short, "odd": odd}

func _run() -> Dictionary:
	var F = Family.new(); var mid := Vector3(0, 1.0, 0); F.setup(mid, 0.28, Vector3(0.36, 0.62, 0.0), Vector3(-1, 0, 0.2), int(o.from), {"gone_days": float(o.day)} if o.day >= 0.0 else {}); F.age = F.eggs_age()
	var dt := 1.0 / float(o.hz); var n := int(float(o.secs) / dt); var every := maxi(1, int(round(1.0 / 30.0 / dt))); var her := Vector3(0, 1e6, 0); var m: int = F.fish.size()
	var sum := []; var cnt := []; var all := []; var alln := []; var was := []; var eggs := []; var k := 0; var looks := 0; var good := 0; var gap := 9.0; var far := 0.0; var jump := 0.0; var came := 0.0
	for f in F.fish: sum.append(0.0); cnt.append(0); all.append(0.0); alln.append(0); was.append(f.vel); eggs.append(0)
	for i in n:
		var t := i * dt; var hv := 0.0
		if o.who == "calm" and t > 60.0:
			var x := maxf(1.25, 5.0 - 0.5 * (t - 60.0)); hv = 0.5 if x > 1.25 else 0.0; her = Vector3(x, 1.25, 0.2)
			if came == 0.0 and her.distance_to(mid) < 2.6: came = t
		F.step(dt, her, hv); k += 1
		for a in m:
			var f = F.fish[a]; far = maxf(far, f.pos.distance_to(mid))
			if f.state == Family.State.HANG and f.t > 4.0: var q: float = f.pos.distance_to(mid); sum[a] += q; cnt[a] += 1; all[a] += q; alln[a] += 1
			if f.state == Family.State.EGGS: eggs[a] += 1
			if i % every == 0:
				if i > every and not f.state in [Family.State.HIDE, Family.State.CHASE, Family.State.MEET]: jump = maxf(jump, (f.vel - was[a]).length())
				was[a] = f.vel
			for b in a: gap = minf(gap, f.pos.distance_to(F.fish[b].pos) / (0.5 * f.len if f.len > F.fish[b].len else 0.5 * F.fish[b].len))
		if k * dt >= 30.0:
			var at := []; for a in m: if cnt[a] > 0: at.append(sum[a] / cnt[a])
			var ok := true; for a in range(1, at.size()): ok = ok and at[a] < at[a - 1]
			looks += 1; good += int(ok); sum.fill(0.0); cnt.fill(0); k = 0
	return {"day": o.day, "who": o.who, "n": m, "len": F.fish.map(func(f): return f.len), "out": range(m).map(func(a): return all[a] / maxi(1, alln[a])), "eggs": eggs.map(func(e): return float(e) / n), "order": float(good) / maxi(1, looks), "gap": gap, "far": far, "jump": jump, "came": came, "age": F.age, "events": F.events}

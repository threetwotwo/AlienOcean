## Night test 0.1.0 (23 Dec 2026): core/m35_lives/night.gd without a game, in the grey garden's corals at midnight.
## Run: godot --headless --path . --script res://tests/test_grey_night_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|calm|rush] [--smell 0|1] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
var o := {"from": 1.0, "secs": 480.0, "hz": 30.0, "who": "none", "smell": 1.0, "log": 0.0, "rush_s": 1e9}      # rush_s: then she is gone

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_night/profile.json"); rec.lives.seed = int(o.from); rec.colonies = rec.colonies.filter(func(c): return false)
	var par := Node3D.new(); root.add_child(par); var out := Level.build(par, rec, 2.4)
	print("RES ", JSON.stringify(_run(out.plugs.filter(func(n): return n.get("skins") != null)[0].lives, out))); quit()

func _run(L, out: Dictionary) -> Dictionary:
	var N = L.night; var dt := 1.0 / float(o.hz); var her := Vector3(0, 1e6, 0); var hv := 0.0; var m = L.get_animal("moray"); N.smells = float(o.smell)
	var away := 0.0; var us := 0; var worst := {"ground": 0.0, "coral": 0.0, "acc": 0.0}; var v0 := {}; var n := int(float(o.secs) / dt); var fled := {}; var beds: Array = []; var spun: Array = []; var star := 0; var star_t := 0.0; var closest := 99.0; var roam := 0.0
	if o.who != "none": her = N.sleepers[0].body.pos + Vector3(6, 2, 6)
	for i in n:
		var t := i * dt
		if t > float(o.rush_s): her = Vector3(0, 1e6, 0); hv = 0.0
		elif o.who != "none":             # she goes from sleeper to sleeper: slowly to 1.6 m, or at full speed right over them
			var s = N.sleepers[star]; var calm: bool = o.who == "calm"; var keep := 1.7 if calm else 0.3
			var goal: Vector3 = s.body.pos + Vector3.UP * 0.6 + (her - s.body.pos).normalized() * keep; var d := goal - her
			hv = minf(1.05, d.length() * 0.8) if calm else 3.4; hv = minf(hv, d.length() / dt); her += d.normalized() * hv * dt; star_t += dt
			if star_t > (20.0 if calm else 7.0): star_t = 0.0; star = (star + 1) % N.sleepers.size()
			for q in N.sleepers: closest = minf(closest, q.body.pos.distance_to(her))
		L.stage.eye = her
		var u0 := Time.get_ticks_usec(); L.step(dt, her, hv); L.threats(); us += Time.get_ticks_usec() - u0
		if m.state != "rest": away += dt
		roam = maxf(roam, m.body.pos.distance_to(m.home))
		for a in N.sleepers:
			if a.state in ["flee", "settle"] and not fled.has(a): fled[a] = t
			elif a.state == "sleep" and fled.has(a) and fled[a] >= 0.0: beds.append(snappedf(t - fled[a], 0.1)); fled[a] = -t
			elif fled.has(a) and fled[a] < 0.0 and N.cocoon(a) >= 0.97: spun.append(snappedf(t + fled[a], 0.1)); fled.erase(a)
			if a.state == "flee" and fled.has(a) and fled[a] < 0.0: fled[a] = t
		for a in [m] + N.sleepers:
			if a == m and m.state in ["rest", "back"]: v0[a] = a.body.vel; continue      # in its hole, which is in a coral
			var p: Vector3 = a.body.pos; var low: float = out.height.call(p.x, p.z) + 0.05 - p.y
			if low > worst.ground: worst.ground = low
			for s in L.solids:
				var c := Vector2(p.x - s.c.x, p.z - s.c.z).length()
				if s != m.home_solid and p.y < s.c.y + float(s.h) - 0.1 and p.y > s.c.y + float(s.lo) and float(s.r) - c > worst.coral:
					worst.coral = float(s.r) - c
					if o.log > 0.0 and worst.coral > 0.1: print("  IN %.2f t %.1f %s %s at %s, coral %s r %.2f h %.2f lo %.2f" % [worst.coral, t, a.id, a.state, p, s.c, s.r, s.h, s.lo])
			if v0.has(a):
				var ac: float = (a.body.vel - v0[a]).length() / dt
				if ac > worst.acc:
					worst.acc = ac
					if o.log > 0.0 and ac > 25.0: print("  ACC %.0f t %.2f %s %s %.2f" % [ac, t, a.id, a.state, a.t])
			v0[a] = a.body.vel
		if o.log > 0.0 and i % int(float(o.hz) * 2.0) == 0:
			for a in N.sleepers: if a.state == "flee" and a.t > 14.0: print("  SLOW %s t %.0f at %s to %s v %.2f" % [a.id, a.t, a.body.pos, a.home, a.body.speed])
		if o.log > 0.0 and i % int(float(o.hz) * 5.0) == 0: print("%5.0f %-7s %s smell %.3f (%.0f) node %s" % [t, m.state, (m.body.pos * Vector3(1, 1, -1)).snapped(Vector3.ONE * 0.1), m.smell, m.smelt_t, (N._node.p * Vector3(1, 1, -1)).snapped(Vector3.ONE * 0.1) if N._node != null else "-"])
	if o.log > 0.0:
		for e in L.events: print(e)
	var ev: Array = L.events
	return {"seed": o.from, "who": o.who, "away": away / float(o.secs), "roam": roam, "finds": N.count.finds, "passes": N.count.passes, "wakes": N.count.wakes, "her_wakes": ev.filter(func(e): return e[2] == "wakes and flees from" and e[3] == "her").size(),
		"first": ev.filter(func(e): return e[2] == "finds").map(func(e): return e[0]).slice(0, 1), "found": ev.filter(func(e): return e[2] == "finds").map(func(e): return e[4]), "beds": beds, "spun": spun, "worst": worst, "closest": closest, "ms": us / 1000.0 / n, "order": ev.map(func(e): return e[2]).slice(0, 14)}

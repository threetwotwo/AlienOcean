## Grey giants test 0.1.0 (23 Dec 2026): core/m35_lives/round.gd without a game, in the forest of sandboxes/grey_giants. Measured by tests/giants_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_giants_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|still|along|rush] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
var o := {"from": 5.0, "secs": 720.0, "hz": 30.0, "who": "none", "log": 0.0}
func _initialize() -> void: call_deferred("go")
func go() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_giants/profile.json"); rec.round.seed = int(o.from); rec.colonies = []; rec.visitors = []; rec.schools = []; rec.items = []; rec.erase("skins")
	var r := Node3D.new(); root.add_child(r); var out := Level.build(r, rec, 0.0)
	for i in 3: await physics_frame
	var pl = out.plugs.filter(func(n): return n.get("round_") != null)[0]; pl.set_process(false); pl.feel(); print("RES ", JSON.stringify(_run(pl.round_, r.get_world_3d().direct_space_state))); quit()

func _run(R, sp) -> Dictionary:
	var dt := 1.0 / float(o.hz); var n := int(float(o.secs) / dt); var every := maxi(1, int(round(1.0 / 30.0 / dt))); var gate: Vector3 = R.at(R.gate); var ahead: Vector3 = R._dir(R.gate); var side := ahead.cross(Vector3.UP); var beside := gate - ahead * 4.0 + side * 2.4 + Vector3.UP * 0.4
	var her := Vector3(0, 1e6, 0); var hv := 0.0; var us := 0; var ss := SphereShape3D.new(); ss.radius = 0.2; var q := PhysicsShapeQueryParameters3D.new(); q.shape = ss; q.collision_mask = 1
	var rock := 0; var looks := 0; var gaps := []; var least := 9.0; var jump := 0.0; var was := []; var passed := []; var side_was := []; var now := {}; var spans := []; var near := []; var near_now := 9.0; var last := 0
	var rushed := -1.0; var off := -1.0; var back := -1.0; var tight := 9.0; var again := -1.0; var with_n := 0; var with_k := 0; var stopped := -1.0; var waited := 0.0; var gates_with := 0
	for f in R.fish: side_was.append((f.pos - gate).dot(ahead)); was.append(f.vel)
	for i in n:
		var t := i * dt; hv = 0.0
		match o.who:
			"still": her = beside
			"rush":
				if rushed < 0.0 and R.rounds >= 1 and R.mid().distance_to(gate + ahead * 5.0) < 2.0: rushed = t; her = R.mid() - R._dir(R.c) * 9.0
				elif rushed >= 0.0 and t < rushed + 34.0: var d: Vector3 = R.mid() - her; hv = 4.0 if t < rushed + 6.0 else 1.6; if d.length() > 1.5: her += d.normalized() * hv * dt
			"along":
				if her.y > 1e5 or R.trust < 0.6 and with_k == 0: her = beside
				else:                                 # at their pace, in among them, and once she stops for twelve seconds
					if stopped < 0.0 and with_k > 40.0 / dt: stopped = t
					if stopped >= 0.0 and t < stopped + 12.0: waited = maxf(waited, t - stopped if R.mid().distance_to(her) < 5.0 else 0.0)
					else: var d: Vector3 = R.at(R.c + 0.3) - her; hv = clampf(d.length() * 0.7, 0.0, 1.0); her += d.normalized() * hv * dt
					if R.state == 2: with_k += 1; with_n += 1 if R.fish.filter(func(f): return f.pos.distance_to(her) < 3.0).size() >= 3 else 0
		var u0 := Time.get_ticks_usec(); R.step(dt, her, hv); us += Time.get_ticks_usec() - u0
		if R.rounds > last: last = R.rounds; near.append(snappedf(near_now, 0.01)); near_now = 9.0; gates_with += 1 if o.who == "along" and her.distance_to(gate) < 3.0 else 0
		for k in R.fish.size():
			var f = R.fish[k]; var s: float = (f.pos - gate).dot(ahead); near_now = minf(near_now, f.pos.distance_to(her))
			if side_was[k] < 0.0 and s >= 0.0 and f.pos.distance_to(gate) < 3.0:
				if now.is_empty() or t - now.values().max() > 25.0: now = {}
				now[k] = t
				if now.size() == R.fish.size(): spans.append(snappedf(now.values().max() - now.values().min(), 0.1)); passed.append(snappedf(now.values().min(), 0.01)); now = {}
			side_was[k] = s
			if i % every == 0:
				if i > every and hv < 1.5: jump = maxf(jump, (f.vel - was[k]).length())
				was[k] = f.vel
			if i % (every * 6) == 0: looks += 1; q.transform.origin = f.pos; rock += 0 if sp.intersect_shape(q, 1).is_empty() else 1
		if i % (every * 15) == 0:
			for f in R.fish:
				var m := 9.0
				for g in R.fish: if g != f: m = minf(m, g.pos.distance_to(f.pos))
				gaps.append(m); least = minf(least, m)
		if rushed >= 0.0:
			var m := 1e6; var wide := 0.0
			for f in R.fish: m = minf(m, f.pos.distance_to(her)); wide = maxf(wide, f.pos.distance_to(R.mid()))
			if off < 0.0 and m > 8.0: off = t - rushed
			if off >= 0.0 and t < rushed + 34.0: tight = minf(tight, m)
			if off >= 0.0 and back < 0.0 and R.state != 3 and wide < 2.6: back = t - rushed
		if o.log > 0.0 and i % int(o.hz * 5) == 0: print("%5.0f %-24s c %.1f to gate %.1f v %.2f trust %.2f near %.1f mid %s her %s rounds %d" % [t, R.DOING[R.state], R.c, R._gap(R.c, R.gate), R.v, R.trust, near_now, R.mid().snapped(Vector3.ONE * 0.1), her.snapped(Vector3.ONE * 0.1) if her.y < 1e5 else "-", R.rounds])
	gaps.sort(); return {"who": o.who, "from": o.from, "hz": o.hz, "length": R.length, "room": Array(R.room).min(), "rounds": R.rounds, "spans": spans, "passed": passed, "rock": float(rock) / looks, "gap": gaps[gaps.size() / 2], "least": least, "jump": jump, "near": near, "events": R.events, "off": off, "back": back, "tight": tight, "with": float(with_n) / maxi(1, with_k), "with_s": with_k * dt, "gates_with": gates_with, "waited": waited, "ms": us / 1000.0 / n}

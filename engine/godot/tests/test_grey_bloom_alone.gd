## Bloom test 0.1.0 (23 Dec 2026): core/m35_lives/bloom.gd without a game, among the trees of sandboxes/grey_bloom. Measured by tests/bloom_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_bloom_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|rest|wait|rush] [--hour h] [--nose 0] [--taste 0] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
var o := {"from": 1.0, "secs": 420.0, "hz": 30.0, "who": "none", "nose": 1.0, "taste": 1.0, "log": 0.0, "hour": 0.0}
func _initialize() -> void: call_deferred("go")
func go() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_bloom/profile.json"); rec.bloom.seed = int(o.from); var perch: Array = rec.perch.at; var gap: Array = rec.gap; rec.colonies = []; rec.visitors = []; rec.schools = []; rec.items = []; rec.erase("skins")
	var r := Node3D.new(); root.add_child(r); var out := Level.build(r, rec, 0.0)
	for i in 3: await physics_frame
	var pl = out.plugs.filter(func(n): return n.get("bloom") != null)[0]; pl.set_process(false); pl.feel_trees(float(o.hour) if o.hour > 0.0 else float(rec.hour)); var W := func(q): return Vector3(q[0], q[2], -q[1])
	print("RES ", JSON.stringify(_run(pl.bloom, r.get_world_3d().direct_space_state, W.call(perch) + Vector3.UP * 0.6, W.call(gap)))); quit()

func _run(B, sp, perch: Vector3, gap: Vector3) -> Dictionary:
	B.nose = o.nose > 0.0; B.taste = o.taste > 0.0; var dt := 1.0 / float(o.hz); var her := Vector3(0, 1e6, 0); var hv := 0.0; var n := int(float(o.secs) / dt); var us := 0
	var came := -1.0; var early := false; var near := 1e6; var jump := 0.0; var was := Vector3.ZERO; var every := maxi(1, int(round(1.0 / 30.0 / dt))); var rock := 0; var k := 0; var rushed := -1.0; var off := -1.0; var back := -1.0; var gone := -1.0; var out_most := 0; var out_early := 0; var home10 := -1; var ate := {}; var shone := PackedFloat32Array(); shone.resize(B.trees.size()); var quick := 0.0; var gmin := 1.0; var gmax := 0.0; var told := []; var swelled := []
	for j in B.trees.size(): shone[j] = B.glow(j)
	var ss := SphereShape3D.new(); ss.radius = 0.7; var q := PhysicsShapeQueryParameters3D.new(); q.shape = ss; q.collision_mask = 1; var ways := 0; var free := 0
	for a in B.trees: for x in a.tips: ways += 1; free += 1 if sp.intersect_ray(PhysicsRayQueryParameters3D.create(x + Vector3.UP * 0.3, Vector3(x.x, B.top_y, x.z), 1)).is_empty() else 0
	for i in n:
		var t := i * dt; hv = 0.0; var g: Vector3 = B.giant.pos; var fed: bool = B.events.any(func(e): return e[2] == "gives eggs")
		match o.who:
			"rest": her = perch
			"wait":                                           # in the stream over the crowns once it feeds, still
				her = perch if B.g_state != B.FEED and her.y > 1e5 or her == perch and B.g_state != B.FEED else (Vector3(gap.x, B.crown_y + 2.6, gap.z) + B.current.normalized() * 6.0)
			"rush":
				if rushed < 0.0 and B.passes >= 1: rushed = t; her = g + Vector3(9, -2, 6)
				elif rushed < 0.0: her = perch
				elif t < rushed + 6.0: var d: Vector3 = g - her; hv = 4.0; her += d.normalized() * minf(hv * dt, maxf(0.0, d.length() - 1.5))
			"rushfish":
				her = perch
				if rushed < 0.0 and B.fish.filter(func(f): return f.out).size() > 12: rushed = t
				if rushed >= 0.0 and t < rushed + 4.0: hv = 4.0; her = perch.lerp(B.fish[0].home, minf(1.0, (t - rushed) / 3.0))
				if rushed >= 0.0 and t >= rushed + 10.0 and home10 < 0: home10 = B.fish.filter(func(f): return not f.out and f.pos.distance_to(f.home) < 2.5).size()
		var u0 := Time.get_ticks_usec(); B.step(dt, her, hv); us += Time.get_ticks_usec() - u0; g = B.giant.pos
		var d_gap := Vector2(g.x - gap.x, g.z - gap.z).length()
		if d_gap < 15.0: came = t if came < 0.0 else came; early = early or not fed
		if B.g_state == B.FEED: near = minf(near, _body(B, her))
		if rushed >= 0.0 and o.who == "rush":
			var dh := _body(B, her)
			if off < 0.0 and dh > 20.0: off = t - rushed
			elif off >= 0.0 and back < 0.0 and dh < 12.0: back = t - rushed
		if B.g_state != B.ROUND and B.g_state != B.COME: gone = -1.0
		elif B.passes > 0 and gone < 0.0: gone = t
		var no := 0
		for fi in B.fish.size(): if B.fish[fi].out: no += 1; ate[fi] = true
		out_most = ate.size(); out_early = maxi(out_early, 0 if fed else no)
		if i % (every * 15) == 0: for j in B.trees.size():                          # the glow: how fast it moves, how far it goes, and whether the brightest of the closed trees is one of the next two
			var gl: float = B.glow(j); quick = maxf(quick, absf(gl - shone[j]) / (dt * every * 15)); gmin = minf(gmin, gl); gmax = maxf(gmax, gl); shone[j] = gl
			if B.trees[j].state == 1 and not j in swelled: swelled.append(j)
		if i % (every * 150) == 0 and swelled.size() < B.trees.size() - 2:
			var b_ := -1
			for j in B.trees.size(): if B.trees[j].state == 0 and (b_ < 0 or shone[j] > shone[b_]): b_ = j
			told.append([b_, swelled.size()])
		if i % every == 0:
			if i > every: jump = maxf(jump, (B.giant.vel - was).length())
			was = B.giant.vel
		if i % (every * 8) == 0: for m in [0.0, 2.0, 4.0, 6.0]: k += 1; q.transform = Transform3D(Basis(), B.giant.back(m)); rock += 0 if sp.intersect_shape(q, 1).is_empty() else 1
		if o.log > 0.0 and i % int(o.hz * 10) == 0: print("%5.0f giant %-36s %s v %.2f smell %.3f gap %.0f passes %d ate %d  out %d  clumps %d  trees %s" % [t, B.GIANT_DOING[B.g_state], g.snapped(Vector3.ONE), B.giant.speed, B.g_smell, d_gap, B.passes, B.g_eaten, no, B.clumps.size(), B.trees.map(func(a): return "%d%s%.2f" % [a.state, "m" if a.milk else "e", a.ripe])])
	return {"from": o.from, "who": o.who, "hour": o.hour, "dark_h": B.dark_h, "trees": B.trees.size(), "tips": B.trees.map(func(a): return a.tips.size()), "free": float(free) / maxi(ways, 1), "at": B.trees.map(func(a): return a.at), "events": B.events, "came": came, "early": early, "near": near, "passes": B.passes, "eaten": B.g_eaten, "last_egg": B.last_egg, "gone": gone, "jump": jump, "rock": float(rock) / k, "off": off, "back": back, "rushed": rushed, "out": out_most, "out_early": out_early, "home10": home10, "fish": B.fish.size(), "ms": us / 1000.0 / n, "swell_s": B.p.swell_s, "quick": quick, "gmin": gmin, "gmax": gmax, "told": told.filter(func(q): return swelled.size() >= q[1] + 2).map(func(q): return swelled.find(q[0]) - q[1])}
func _body(B, h: Vector3) -> float:
	var d := 1e6
	for m in [0.0, 2.0, 4.0, 6.0, 8.0]: d = minf(d, B.giant.back(m).distance_to(h))
	return d

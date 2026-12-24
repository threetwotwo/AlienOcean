## Far groups in a real place (record key "far_life", adapters/godot/far_life.gd): are they clear of its rock and trees, do they keep out of the waters left empty for rest,
## and from where on her way does she see them? 0.1.0, 24 Dec 2026.
## Run: godot --headless --path . --script res://tests/test_far_place.gd -- --record res://sandboxes/coral_trees/profile.json --way "58,13,-16.4;36,10,-18" --rest "1.5,7.5,-14,9" [--far FILE = other groups]
extends "res://tests/test_grey_far_alone.gd"

func _arg(k: String, d := "") -> String: var a := OS.get_cmdline_user_args(); return a[a.find(k) + 1] if k in a else d
func _initialize() -> void:
	rec = Level.load_record(_arg("--record")); for k in ["visitors", "colonies", "schools", "items"]: rec.erase(k)
	if _arg("--far") != "": rec["far_life"] = JSON.parse_string(FileAccess.get_file_as_string(_arg("--far"))).far_life
	world = Node3D.new(); root.add_child(world); lvl = Level.build(world, rec, Y0); cam = Camera3D.new(); cam.fov = 70.0; world.add_child(cam); cam.current = true; root.size = Vector2i(1920, 1080)
	far = lvl.plugs.filter(func(n): return n.get_script() == Far)[0]
	for k in 3: await physics_frame
	_run()

func _run() -> void:
	for i in far.groups.size() + 2: step()
	for g in far.groups:
		var lo := Vector3.INF; var hi := -Vector3.INF
		for p: Vector3 in g.pts: var q := Vector3(p.x, -p.z, p.y - Y0); lo = lo.min(q); hi = hi.max(q)
		print("  %d %s of %.2f m, round %.0f m, from %s to %s" % [g.n, g.rec.species, g.bl, g.length, lo.snappedf(0.1), hi.snappedf(0.1)])
	# P1 clear, P2 the waters of rest: her far away, so each keeps to its round, all of it
	var sp := world.get_world_3d().direct_space_state; var q := PhysicsPointQueryParameters3D.new(); q.collision_mask = 1; var hits := {}; var seen := 0; var rest: Array = Array(_arg("--rest").split(";", false)).map(func(s): return Array(s.split_floats(","))); var near := []
	for r in rest: near.append(1e6)
	sv.actors.her.pos = Vector3(0, 1e4, 0)
	for i in 160:
		for g in far.groups:
			g.s = fposmod(g.s + g.length / 160.0, g.length)
			for k in range(0, g.n, 2):
				var p: Vector3 = far.place(g, k)[0]; q.position = p; seen += 1
				if p.y < lvl.height.call(p.x, p.z) or not sp.intersect_point(q, 1).is_empty(): var w_ := "%s %s" % [g.rec.species, Vector3i(roundi(p.x), roundi(-p.z), roundi(p.y - Y0))]; hits[w_] = hits.get(w_, 0) + 1
				for j in rest.size(): near[j] = minf(near[j], p.distance_to(w(rest[j])) - rest[j][3])
	ok("P1", hits.is_empty(), "%d of %d places are in the ground, a rock or a tree %s" % [hits.values().reduce(func(a, b): return a + b, 0), seen, hits if hits else ""])
	ok("P2", near.all(func(x): return x > 0.0), "nearest fish to each water left empty, over its radius: %s m" % [near.map(func(x): return snappedf(x, 0.1))])
	# P3 what she sees along her way, 1 m/s, looking where she goes
	var way := PackedVector3Array(); for s in _arg("--way").split(";", false): way.append(w(s.split_floats(",")))
	var best: Array = far.groups.map(func(_g): return 0); var close := 1e6; var see := float(_arg("--see", "22"))      # m: farther off the water of the place has taken them (seen in the coral trees 24 Dec: none at 30 m)
	for k in way.size() - 1:
		var d := way[k].distance_to(way[k + 1]); var f := (way[k + 1] - way[k]).normalized(); var got := {}
		for m in int(d * 4.0):
			var p := way[k] + f * m * 0.25; sv.actors.her.pos = p; sv.actors.her.vel = f; cam.global_position = p; cam.look_at(p + f + Vector3(0.001, 0, 0)); for t in 8: step(1.0 / 32.0)
			if m % 8 != 0: continue
			for i in far.groups.size():
				var g = far.groups[i]; if not g.node.visible: continue
				var c := 0
				for j in range(0, g.n, 3):
					var at: Array = far.place(g, j); var to: Vector3 = at[0]; var dist := to.distance_to(p); close = minf(close, dist); var wide: float = 771.0 * g.bl * sin((to - p).angle_to(at[1])) / dist      # pixels of its side: end on it is a dot
					if dist < see and wide > 8.0 and cam.is_position_in_frustum(to) and not hidden(p, to): c += 3
				if c > got.get(i, [0])[0]: got[i] = [c, snappedf(g.mid.distance_to(p), 1.0)]
		for i in got: best[i] = maxi(best[i], got[i][0])
		print("  way %s: %s" % [_arg("--way").split(";")[k], got.keys().map(func(i): return "group %d: %d fish at %d m" % [i, got[i][0], got[i][1]])])
	var kind := {}; for i in far.groups.size(): var sp_ := "%s at %s" % [far.groups[i].rec.species, far.groups[i].rec.get("at", far.groups[i].rec.get("way", [0])[0])]; kind[sp_] = maxi(kind.get(sp_, 0), best[i])
	ok("P3", kind.values().all(func(x): return x >= 15), "most fish of each round she sees at once, nearer than %.0f m: %s; nearest %.1f m" % [see, kind, close])
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(bad)

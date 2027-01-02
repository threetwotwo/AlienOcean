## Places for the small fish that hang over a coral (blockout_hover.gd), found in the finished level: each gets its own spot in open water over a real coral of the record, clear of rock all round and in sight of that coral.
## Input: a list [{seed, n, over: [x, y, z] a coral's foot, size: how big it is, m, low, high: how far over the foot they hang, m, wide: m, mid: [x, y] the middle of the group where that is not the coral (nearer to her way: a hand-long fish is eight dots tall at ten metres)}] under "ask" of the file; written back as its "colonies" (the record's "more").
##   godot --headless --path . --script res://tools/blockout/hover_places.gd -- res://sandboxes/canyons/hover.json
extends SceneTree
const ROOM := 0.32      # m from a fish's middle to the nearest rock
const APART := 0.20     # m between two of them
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var file: String = OS.get_cmdline_user_args()[0]; var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)); var m = preload("res://adapters/godot/kit_play.gd").new(); m.g = m.make_game(j.level); root.add_child(m)
	for i in 6: await physics_frame
	var g = m.g; var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state; var up: float = LagoonWaterField.SURFACE_Y; var q := PhysicsShapeQueryParameters3D.new(); q.shape = SphereShape3D.new(); q.shape.radius = ROOM; q.collision_mask = 1
	for n in g.level.plugs:      # who already hangs somewhere: how many of them stand in rock
		if is_instance_valid(n) and n.get("kind") == "fish":
			var bad := 0
			for h in n.sim.home: q.transform.origin = h; bad += int(not sp.intersect_shape(q, 1).is_empty())
			print("as it is: %s over (%.0f, %.0f): %d of %d within %.2f m of rock" % [n.species, n.sim.middle.x, -n.sim.middle.z, bad, n.sim.n, ROOM])
	var out := []
	for a: Dictionary in j.ask:
		var r := RandomNumberGenerator.new(); r.seed = int(a.seed); var o := Vector3(a.over[0], a.over[2] + up, -a.over[1]); var mid := Vector3(a.mid[0], o.y, -a.mid[1]) if a.has("mid") else o; var at: Array[Vector3] = []; var tried := 0
		while at.size() < int(a.n) and tried < 6000:
			tried += 1; var p := mid + Vector3(r.randfn(0.0, 0.5) * float(a.wide), 0.0, r.randfn(0.0, 0.5) * float(a.wide)); p.y = o.y + lerpf(float(a.low), float(a.high), r.randf()); q.transform.origin = p
			if at.any(func(b): return b.distance_to(p) < APART) or not sp.intersect_shape(q, 1).is_empty() or not sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, o + Vector3.UP * 0.6 * float(a.size), 1)).is_empty(): continue
			at.append(p)
		print("%s: %d of %d found in %d tries" % [a.over, at.size(), a.n, tried])
		out.append({"kind": "fish", "species": "sergeant_damselfish", "label": "Sergeant damselfish", "body": "damsel", "fish": {"long": 0.16, "turn": 0.9}, "doing": "feeding", "second": "", "size": 0.5, "seed": int(a.seed), "flow_deg": 90, "over": [a.over[0], a.over[1], snappedf(a.over[2] + 0.4 * float(a.size), 0.01)],
			"at": at.map(func(p): return [snappedf(p.x, 0.01), snappedf(-p.z, 0.01), snappedf(p.y - up, 0.01)]), "params": {"fid_m": float(a.get("fid", 2.2)), "wait_lo": 0.6, "wait_hi": 2.4, "rise_hl": 0.6}})
	j.colonies = out; var f := FileAccess.open(file, FileAccess.WRITE); f.store_string(JSON.stringify(j)); f.close(); quit()

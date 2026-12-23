## Heap test 0.1.0 (23 Dec 2026): core/m35_lives/heap.gd without a game, in the crack and cave of sandboxes/grey_heap. Measured by tests/heap_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_heap_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|rest|rush|follow] [--nose 0] [--touch 0] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
var o := {"from": 1.0, "secs": 460.0, "hz": 30.0, "who": "none", "nose": 1.0, "touch": 1.0, "log": 0.0}

func _initialize() -> void: call_deferred("go")
func go() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_heap/profile.json"); rec.heap.seed = int(o.from); rec.colonies = []; rec.visitors = []; rec.schools = []; rec.items = []
	var r := Node3D.new(); root.add_child(r); var out := Level.build(r, rec, 0.0)
	for i in 3: await physics_frame
	var pl = out.plugs.filter(func(n): return n.get("heap") != null)[0]; pl.set_process(false); pl.feel_walls(); print("RES ", JSON.stringify(_run(pl.heap, r.get_world_3d().direct_space_state))); quit()

func _run(H, sp) -> Dictionary:
	H.nose = o.nose > 0.0; H.touch = o.touch > 0.0
	var dt := 1.0 / float(o.hz); var far := Vector3(0, 1e6, 0); var her := far; var hv := 0.0; var n := int(float(o.secs) / dt); var us := 0; var mid := Vector3.ZERO; var spread := 0.0; var woke := false
	var near := []; var vel := []; var jump := 0.0; var rock := {}; var k := 0; var every := maxi(1, int(round(1.0 / 30.0 / dt))); var gone := -1.0; var back := -1.0; var ss := SphereShape3D.new(); ss.radius = 0.25; var q := PhysicsShapeQueryParameters3D.new(); q.shape = ss; q.collision_mask = 1
	for s in H.sharks: mid += s.bed / 3.0; near.append(1e6); vel.append(Vector3.ZERO); rock[s.name] = []
	var seen := 0; var star = null; var t0 := 20.0; var homes := []; var was: Array = H.sharks.map(func(s): return s.state); var touched := 0; var hits := 0
	for i in n:
		var t := i * dt; hv = 0.0
		match o.who:
			"rest": her = mid + Vector3(-4.0, 0.9, 1.2)
			"rush":
				if t >= t0: 
					var d: Vector3 = mid - (her if her != far else mid + Vector3(9, 1.5, 2)); her = mid - d
					if t < t0 + 6.0: hv = 3.6; her += d.normalized() * minf(hv * dt, maxf(0.0, d.length() - 0.8))
			"follow":
				if star == null: her = mid + Vector3(-4.0, 1.2, 1.5); for s in H.sharks: if s.state == H.SEARCH: star = s
				if star != null:
					var d: Vector3 = star.body.back(star.length) + Vector3.UP * 0.5 - her; hv = clampf((d.length() - 2.4) * 0.8, 0.0, 1.05); her += d.normalized() * hv * dt
		var u0 := Time.get_ticks_usec(); H.step(dt, 0.2, her, hv); us += Time.get_ticks_usec() - u0
		for j in 3:
			var s = H.sharks[j]
			if not woke: spread = maxf(spread, s.body.pos.distance_to(mid)); woke = woke or s.state != H.SLEEP
			if s.state != H.FLEE and i > 5: near[j] = minf(near[j], s.body.pos.distance_to(her))
			if was[j] == H.SETTLE and s.state == H.SLEEP: homes.append([s.name, snappedf(t, 0.1), snappedf(Vector2(s.body.pos.x - s.bed.x, s.body.pos.z - s.bed.z).length(), 0.01), snappedf(s.out_t, 0.1)])
			was[j] = s.state
			if i % every == 0:
				if i > every and s.state != H.FLEE: jump = maxf(jump, (s.body.vel - vel[j]).length())
				vel[j] = s.body.vel
			if i % (every * 8) == 0 and not H.in_bed(s) and s.state != H.SETTLE:
				k += 1; q.transform = Transform3D(Basis(), s.body.pos); if not sp.intersect_shape(q, 1).is_empty(): hits += 1; rock[s.name].append([snappedf(t, 0.1), H.DOING[s.state], snappedf(s.body.pos.x, 0.1), snappedf(-s.body.pos.z, 0.1), snappedf(s.body.pos.y, 0.1)])
			if o.log > 0.0 and i % int(o.hz * 5) == 0: print("%6.1f %-30s %-28s s %6.1f dir %2d v %.2f hunger %.2f smell %.2f  %s" % [t, s.name, H.DOING[s.state], s.s, s.dir, s.body.speed, s.hunger, s.smell, s.body.pos.snapped(Vector3.ONE * 0.1)])
		if o.who == "rush" and t > t0 and gone < 0.0 and H.sharks.all(func(s): return s.body.pos.distance_to(s.bed) > 2.5): gone = t - t0
		if gone >= 0.0 and back < 0.0 and H.sharks.any(func(s): return s.body.pos.distance_to(mid) < 2.0) and t > t0 + gone + 5.0: back = t - t0
	return {"from": o.from, "who": o.who, "events": H.events, "spread": spread, "near": near, "names": H.sharks.map(func(s): return s.name), "homes": homes, "jump": jump, "rock": float(hits) / maxi(k, 1), "rock_at": rock.values().map(func(v): return v.slice(0, 6)), "gone": gone, "back": back, "ms": us / 1000.0 / n, "star": star.name if star != null else "", "states": H.sharks.map(func(s): return H.DOING[s.state])}

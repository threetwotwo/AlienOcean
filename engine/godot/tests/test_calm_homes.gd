## Calm homes test 0.1.0 (29 Dec 2026): fish that live alone at one spot of the calm garden (the profile's "schools" of one), watched for some minutes through the real game while she is far, then as she comes by. sandboxes/calm_garden/PASS.md, H1 to H5.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_calm_homes.gd -- [--record PROFILE] [--secs 150]
extends SceneTree
const Along := preload("res://tools/swim_along.gd")
const Y0 := LagoonWaterField.SURFACE_Y
var m: KitPlay; var g: GameRoot; var t := 0.0; var rows := {}; var bad := 0; var along = null; var secs := 150.0; var all: Array = []; var _n := 0; var way: Array = []
func w(p: Array) -> Vector3: return Vector3(p[0], p[2] + Y0, -p[1])
func _arg(k: String, d: String) -> String: var a := OS.get_cmdline_user_args(); var i := a.find(k); return a[i + 1] if i >= 0 else d
func _initialize() -> void:
	secs = float(_arg("--secs", "150")); m = KitPlay.new(); m.g = KitPlay.make_game(_arg("--record", "res://sandboxes/calm_garden/profile.json")); g = m.g; root.add_child.call_deferred(m)
	way = [[-10.07, -29.52, -10.2], [-5.0, -18.5, -8.8], [-3.07, -14.19, -8.5], [-0.6, -4.0, -7.8], [0.0, -1.2, -7.6]].map(w)
func say(id: String, ok: bool, what: String) -> void: bad += int(not ok); print("PASS " if ok else "FAIL ", id, "  ", what)
func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if all.is_empty():
		all = g.school_nodes.filter(func(s): return s.count == 1)
		if all.is_empty(): say("H1", false, "no fish that lives alone"); quit(1); return true
		for s in all: rows[s] = []
	t += dt; _n += 1
	if t < secs: var b = g.girl.body; b.global_position = way[0]; b.velocity = Vector3.ZERO
	elif along == null: along = Along.new(way, 1.2 / 3.3); g.input_source = along.packet.bind(g)
	if _n % 15 == 0:
		var sp := g.girl.get_world_3d().direct_space_state
		for s in all:
			var p: Vector3 = s._cur[0]; var q := PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = 0.2 * float(s.sim.bl); q.shape = b; q.transform.origin = p; q.collision_mask = 1
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3.UP * 5.0, 1)); rows[s].append([t, p, not sp.intersect_shape(q, 1).is_empty(), p.y - h.position.y if h else 9.0, p.distance_to(g.girl.eye_point()), p.distance_to(s.home), sp.intersect_ray(PhysicsRayQueryParameters3D.create(g.girl.eye_point(), p + Vector3.UP * 0.01, 1)).is_empty()])
	if t > secs + 45.0:
		for s in all:
			var r: Array = rows[s]; var l: String = s.species_id; var alone := r.filter(func(x): return x[0] < secs and x[0] > 10.0); var by := r.filter(func(x): return x[0] >= secs)
			var span := AABB(alone[0][1], Vector3.ZERO); for x in alone: span = span.expand(x[1])
			var far: float = alone.map(func(x): return x[5]).max(); var over: Array = alone.map(func(x): return x[3]); over.sort(); var near: float = by.map(func(x): return x[4]).min()
			say("H1", r.filter(func(x): return x[2]).size() <= r.size() / 100, "%s: in rock or coral %d looks of %d" % [l, r.filter(func(x): return x[2]).size(), r.size()])
			say("H2", far < 2.5 * float(s.params.R_home) * float(s.params.bl_m) and span.size.length() > 0.4 * float(s.params.R_home) * float(s.params.bl_m), "%s: farthest from its home %.2f m, it uses %s m" % [l, far, span.size.snappedf(0.01)])
			say("H3", over[over.size() / 2] < 0.6, "%s: over the ground %.2f m half the time, highest %.2f, within two lengths of it %d %% of the time" % [l, over[over.size() / 2], over[-1], 100 * over.filter(func(x): return x < 2.0 * float(s.sim.bl)).size() / over.size()])
			say("H4", near < (2.2 if float(s.sim.bl) < 0.05 else 2.6), "%s: nearest to her eyes as she swims by %.2f m" % [l, near])
			var see := by.filter(func(x): return x[4] < 4.0); var free := see.filter(func(x): return x[6]).size(); say("H5", free * 2 > see.size(), "%s: nothing between it and her eyes in %d of %d looks nearer than 4 m" % [l, free, see.size()])
			if "--rows" in OS.get_cmdline_user_args(): for x in r.filter(func(x): return x[2] or int(x[0] * 4) % 16 == 0): print("  ", snappedf(x[0], 0.1), " ", x[1].snappedf(0.01), " in ", x[2], " over ", snappedf(x[3], 0.01), " her ", snappedf(x[4], 0.1))
		quit(bad); return true
	return false

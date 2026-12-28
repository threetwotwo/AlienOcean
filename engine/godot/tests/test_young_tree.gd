## Young tree test 0.1.0 (23 Dec 2026): Y1 to Y6 of sandboxes/grey_bloom/PASS.md. The rules alone, then the coral trees as a level at three ages of the tree, then one visit with the camera up.
## Run: godot --headless --fixed-fps 30 --path . --script res://tests/test_young_tree.gd -- --family /tmp/young_tree_test.json
extends SceneTree
const Young := preload("res://core/m37_days/young.gd")
const Level := preload("res://blockout/blockout_level.gd")
var FILE: String = OS.get_cmdline_user_args()[1]
var bad := 0; var m: KitPlay = null; var n := 0; var up := false
func say(k: String, ok: bool, text: String) -> void: bad += 0 if ok else 1; print("%s %s %s" % ["PASS" if ok else "FAIL", k, text])
func night(y, secs: float, d: float) -> void: for i in int(secs * 10): y.step(0.1, d)
func again(y): var z = Young.new(); z.load_from(JSON.parse_string(JSON.stringify(y.save()))); z.arrive(); return z      # she leaves and comes back
func _initialize() -> void: call_deferred("go")

func go() -> void:
	var a = Young.new(); a.arrive(); night(a, 300, INF); var b = again(a); var y1: bool = b.tall() == 0.0; night(b, 8, 20.0); night(b, 200, 60.0); y1 = y1 and again(b).tall() == 0.0
	var y = Young.new(); y.arrive(); night(y, 60, 20.0); y1 = y1 and y.tall() == 0.0; say("Y1", y1, "nothing before, nothing after a night without eggs or a glimpse of 8 s, nothing the same night")
	var h := []; var kept := 0
	for i in 12: y = again(y); h.append(y.tall()); night(y, 90, INF)
	for i in 5: var z = again(y); night(z, 20, INF); kept = maxi(kept, z.save().visits)
	var g := range(1, 8).map(func(i): return h[i] / h[i - 1]); say("Y2", is_equal_approx(h[0], 0.15) and is_equal_approx(h[7], 1.2) and h.max() <= 1.2001 and g.min() >= 1.2 and g.max() <= 1.5 and kept == y.visits, "%s m, each time %.2f times taller; 20 s visits add nothing" % [", ".join(h.slice(0, 9).map(func(q): return "%.2f" % q)), g.max()])
	var rec := Level.load_record("res://sandboxes/coral_trees/profile.json"); var fish := {}; var tall := {}; var out := {}; var gap := 0.0; var free := 0; var over := false; var sunk := -1.0; var perch := 0.0
	for v in [0, 3, 6, 7]:
		_write(JSON.stringify({"seen": true, "visits": v})); var r := Node3D.new(); root.add_child(r); var q := rec.duplicate(true); q.erase("skins"); q.visitors = []; q.schools = []; q.items = []; out = Level.build(r, q, 0.0)
		var c: Array = out.plugs.filter(func(p): return p.get("species") == "humbug"); fish[v + 1] = c[0].sim.homes.size() if c.size() > 0 and c[0].sim.get("homes") != null else c[0].cover.size() if c.size() > 0 else 0; tall[v + 1] = out.forest._young.scale.y * out.forest._young.mesh.get_aabb().end.y if out.forest._young.visible else 0.0
		if v == 7:
			for i in 3: await physics_frame
			var f: Vector3 = out.forest._young.position; gap = f.y - out.height.call(f.x, f.z); perch = Vector2(f.x - rec.perch.at[0], f.z + rec.perch.at[1]).length(); var sp := r.get_world_3d().direct_space_state
			for i in 16: free += 1 if sp.intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3.UP * 0.7, f + Vector3(2.0 * cos(i * TAU / 16), 0.7, 2.0 * sin(i * TAU / 16)), 1)).is_empty() else 0
			for i in 9: var c_ := f + Vector3(0.3 * cos(i * TAU / 8), 0, 0.3 * sin(i * TAU / 8)) * (1.0 if i < 8 else 0.0); var on := sp.intersect_ray(PhysicsRayQueryParameters3D.create(c_ + Vector3.UP * 3.0, c_ + Vector3.DOWN, 1)); sunk = maxf(sunk, (on.position.y if on else c_.y - 1.0) - f.y); gap = minf(gap, f.y - on.position.y) if on and i == 8 else gap      # nothing covers its foot, a third of a metre round
			gap = absf(gap)      # from the sand, or from the rock it stands on (28 Dec: a rock bed lies under the trees)
			over = sp.intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3.UP * 0.3, f + Vector3.UP * 5.0, 1)).is_empty()
		for p in out.plugs: if p.get("keep") != null: p.keep = ""
		r.free()
	say("Y3", gap <= 0.05 and sunk <= 0.12 and perch >= 1.5 and free == 16 and over, "foot %.2f m off the ground, %.1f m from her resting place, %d of 16 ways free for 2 m, the water over it too, the ground round its foot at most %.2f m higher" % [gap, perch, free, sunk])
	rec.hour = 1.0; var dr := Node3D.new(); root.add_child(dr); var nightly := Level.build(dr, _bare(rec), 0.0); var dark: int = nightly.plugs.filter(func(p): return p.get("species") == "humbug").size()
	for p in nightly.plugs: if p.get("keep") != null: p.keep = ""
	dr.free(); say("Y5", fish[1] == 0 and fish[4] == 0 and fish[7] >= 1 and fish[8] >= 2 and fish[8] <= 3 and dark == 0, "fish in it %s by day at %s m, %d by night" % [str(fish.values()), ", ".join(tall.values().map(func(q): return "%.2f" % q)), dark])
	_write("{ broken"); var p1 = load("res://blockout/blockout_young.gd").new(); var fo := CoralForest.new(); p1.setup(rec, fo, 0.0); var ok: bool = p1.young.tall() == 0.0; p1.young.seen = true; p1.save(); var p2 = load("res://blockout/blockout_young.gd").new(); p2.setup(rec, fo, 0.0); ok = ok and is_equal_approx(p2.young.tall(), 0.15); p1.keep = ""; p2.keep = ""; p1.free(); p2.free(); fo.free()
	say("Y6", ok, "a broken file starts afresh; saved and read again it stands there, 0.15 m")
	_write(JSON.stringify({"seen": true, "visits": 0})); m = KitPlay.new(); m.g = KitPlay.make_game("res://sandboxes/coral_trees/profile.json"); m.g.kit_level.erase("skins"); root.add_child(m)
func _bare(rec: Dictionary) -> Dictionary: var q := rec.duplicate(true); q.erase("skins"); q.visitors = []; q.schools = []; q.items = []; return q
func _write(s: String) -> void: var f := FileAccess.open(FILE, FileAccess.WRITE); f.store_string(s); f.close()

func _physics_process(_d: float) -> bool:      # the visit: beside it, camera up
	if m == null or not m.g.ready_done or m.kit == null: return false
	n += 1; var g = m.g; var y = g.level.plugs.filter(func(p): return p.get("young") != null)[0]; var t: Vector3 = y.foot + Vector3.UP * 0.1
	if n == 1: g.girl.body.global_position = t + Vector3(0.75, 0.05, 0.35); g.girl.body.velocity = Vector3.ZERO; g.girl.body.motor.swimmer.vel = Vector3.ZERO; g.girl.body.motor.mode = g.girl.body.motor.Mode.SWIM; g.girl.body.started = false
	var to: Vector3 = t - g.girl.eye_point(); g.cam.yaw = atan2(-to.x, -to.z); g.cam.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	if n > 1: g.girl.body.velocity = Vector3.ZERO; g.girl.body.motor.swimmer.vel = Vector3.ZERO      # she keeps her place, as a player would against the drift
	if n == 60: Input.action_press("observe")
	if n == 63: Input.action_release("observe"); Input.action_press("thrust", 0.8)      # and zooms in on it: it is a small thing
	var clips: Array = m.kit.events.filter(func(e): return e[1] == "clip")
	if not clips.any(func(e): return "coral_tree_young" in e[2]) and n < 1200: return false
	say("Y4", clips.any(func(e): return "coral_tree_young" in e[2]), "filmed after %.0f s: %s" % [n / 30.0, str(clips.map(func(e): return e[2]))]); y.keep = ""; print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(bad); return true

## The lagoon's grazers in the real level (scenes/test_level.tscn; sandboxes/grey_graze/PASS.md G10): are their stones there, does no fish stand in rock, what do they cost. Headless: godot --headless --fixed-fps 30 --path . --script res://tests/test_lagoon_graze.gd -- --secs 90
## Another level: --record res://sandboxes/grey_graze/profile.json (the calm garden with a school of them).
## Pictures: --out dir --at "20,40" (seconds) --cam near|wide|top [--every 1 for a film of --secs from the first --at on]
##           --from "x,y,z;..." (level metres, z over the sea) = a fixed eye for each picture, looking at the most of them, fov 60: what she would see
##           --film "near:4:6:200,go:30:8:120" = cuts of a film: camera, when in their day it begins (s, or "move" = as they set off, "there" = when they have arrived; they live on till then unseen), its seconds, compass side
extends SceneTree
var cuts: Array = []; var cut_t := 0.0
var gm = null; var plug = null; var t := 0.0; var a := {}; var shots: Array = []; var in_rock := 0; var looks := 0; var lens = null; var over := false; var lp := Vector3.INF; var la := Vector3.INF; var n := 0; var hold := 0; var saved := 0; var due := 0; var where := {}; var off := 0.0; var bites_at := 0
func arg(k: String, d: String) -> String: return a.get(k, d)
func _initialize() -> void:
	var q := OS.get_cmdline_user_args(); var i := 0
	while i < q.size(): a[q[i]] = q[i + 1] if i + 1 < q.size() else ""; i += 2
	shots = Array(arg("--at", "").split(",", false)).map(func(s): return float(s))
	for c in arg("--film", "").split(",", false): cuts.append(c.split(":"))
	if a.has("--record"): var kp := KitPlay.new(); kp.g = KitPlay.make_game(a["--record"]); root.add_child(kp); _kit.call_deferred(kp)
	else: var main = load("res://scenes/test_level.tscn").instantiate(); root.add_child(main); _find.call_deferred(main)
func _kit(kp) -> void:
	while not kp.g.ready_done: await process_frame
	gm = kp.g; RenderingServer.render_loop_enabled = not a.has("--from"); plug = gm.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("graze") != null)[0]
func _find(main) -> void:
	var lvl: TestLevel = null
	while lvl == null or not lvl.ready_done: await process_frame; lvl = main.get_child(0) as TestLevel
	if main.get_child_count() > 1 and main.get_child(1).has_method("set_open"): main.get_child(1).set_open(false)
	if lvl.graze == null: print("FAIL G10 no grazers in the lagoon"); quit(1)
	gm = lvl.game; plug = lvl.graze
func _process(d: float) -> bool:
	if plug == null or plug.school == null or over: return false
	t += d; n += 1
	if a.has("--from"): RenderingServer.render_loop_enabled = saved < due or not shots.is_empty() and t > shots[0] - 0.8      # stills: nothing is drawn until the last 24 frames before one
	if n == 30: plug.tick_ms = 0.0; plug.ticks = 0      # (not the first look at the stones)
	var G = plug; var g = G.graze
	if n % 15 == 0:
		var sp: PhysicsDirectSpaceState3D = gm.get_world_3d().direct_space_state; var sh := SphereShape3D.new(); sh.radius = 0.02; var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
		for f in g.fish: looks += 1; q.transform.origin = f.pos; var bad := int(not sp.intersect_shape(q, 1).is_empty()); in_rock += bad; if bad: where[f.state] = where.get(f.state, 0) + 1
		for f in g.fish: if f.state == 2: off = maxf(off, absf(G._floor(f.spot.p.x, f.spot.p.z) - f.spot.p.y))
	if not cuts.is_empty() and t > 1.5:
		if cut_t == 0.0:
			for n_ in root.find_children("*", "Label", true, false): n_.visible = false
			while g.t < float(cuts[0][1]): g.step(1.0 / 30.0, Vector3(0, 1e6, 0), 0.0)
			for k in 12000:                      # "move": until three have set off; "there": until all are at it again
				var off_ := 0; for f in g.fish: off_ += int(f.state == 0)
				if cuts[0][1] == "move" and off_ < 3 or cuts[0][1] == "there" and off_ > 0: g.step(1.0 / 30.0, Vector3(0, 1e6, 0), 0.0)
				else: break
			lp = Vector3.INF; la = Vector3.INF; hold = 6      # (the picture before a cut leaves a trail: six frames are not kept)
		cut_t += d; a["--cam"] = cuts[0][0]; a["--az"] = cuts[0][3]; _camera(d); hold -= 1
		if hold < 0: _save()
		if cut_t > float(cuts[0][2]) + 6.0 * d: cuts.pop_front(); cut_t = 0.0
		if cuts.is_empty(): shots.clear(); a["--secs"] = "0"
		return false
	if a.has("--out") and not shots.is_empty(): _camera(d)
	if a.has("--out") and not shots.is_empty() and t >= shots[0]:
		if a.has("--every"):
			if n % int(a["--every"]) == 0: _save()
		else: shots.pop_front(); _save()
	if cuts.is_empty() and saved == due and t > float(arg("--secs", "90")) or a.has("--out") and shots.is_empty() and cuts.is_empty() and saved == due:
		over = true; if a.has("--events"): print(g.events.map(func(e): return [e[0], e[2]]))
		print("%s G10 %d fish on %d stones, %d bites, in rock %d of %d looks %s, spots off the ground the game stands on by %.2f m at most, %.2f ms a tick" % ["PASS" if in_rock < 0.01 * looks and G.bites > 60 and G.tick_ms / G.ticks < 0.4 else "FAIL", g.fish.size(), g.patches.size(), G.bites, in_rock, looks, where, off, G.tick_ms / G.ticks]); quit()
	return false
func _save() -> void:
	if DisplayServer.get_name() == "headless": return
	due += 1; await RenderingServer.frame_post_draw; DirAccess.make_dir_recursive_absolute(a["--out"]); root.get_texture().get_image().save_jpg(a["--out"].path_join("f%05d.jpg" % saved), 0.93); saved += 1
func _camera(d: float) -> void:
	if lens == null: lens = gm.cam; gm.mounts.set_mount("camera", false); root.use_taa = true
	var g = plug.graze; var c := Vector3.ZERO; var k := 0; var cnt := {}
	for f in g.fish: cnt[f.patch] = cnt.get(f.patch, 0) + 1
	var at := 0; for q in cnt: if cnt[q] > cnt.get(at, 0): at = q
	for f in g.fish: if f.patch == at: c += f.pos; k += 1
	if arg("--cam", "") == "go": c = Vector3.ZERO; k = 0; for f in g.fish: c += f.pos; k += 1
	c /= maxi(k, 1); var how := arg("--cam", "near"); var dist: float = {"near": 1.1, "wide": 2.6, "top": 1.6, "go": 2.3}[how]; var az := deg_to_rad(float(arg("--az", "200"))); var up: float = {"near": 0.12, "wide": 0.10, "top": 0.2, "go": 0.15}[how]
	if a.has("--from"): var l: PackedStringArray = a["--from"].split(";"); var e: PackedFloat64Array = l[mini(due, l.size() - 1)].split_floats(","); lens.fov = 60.0; gm.world_root.set_fov(60.0); lens.look_at_from_position(Vector3(e[0], e[2] + LagoonWaterField.SURFACE_Y, -e[1]), c, Vector3.UP); return
	var want := c + Vector3(sin(az), 0, cos(az)) * dist + Vector3.UP * up; want.y = clampf(want.y, plug.net.y(want.x, want.z) + 0.2, LagoonWaterField.SURFACE_Y - 0.28); var s := 1.0 if lp == Vector3.INF else 1.0 - exp(-0.9 * d)
	lp = want if lp == Vector3.INF else lp.lerp(want, s); la = c if la == Vector3.INF else la.lerp(c, s); lens.fov = 50.0; gm.world_root.set_fov(50.0); lens.look_at_from_position(lp, la + Vector3.DOWN * 0.05, Vector3.UP)

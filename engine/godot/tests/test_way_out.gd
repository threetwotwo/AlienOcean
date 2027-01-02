## Way out test 0.1.0 (2 Jan 2027): the manta that crosses far out (blockout_passer.gd) and the sweepers under the arch on the way from the calm garden to the Canyons, in the real place among the real rocks. sandboxes/calm_garden/PASS.md, W1 to W9.
## The manta swims in its trial place only (sandboxes/grey_passer: Gary took the sweepers alone, 2 Jan 2027); the sweepers are the garden's own.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_way_out.gd -- [--lots 6] [--first 1] [--stops 1]
## Pictures from the player's own camera: ... -- --film DIR --lot N [--cut A B] [--cut C D] [--every 3] [--size W H] [--stop X]   (X: the metre of x where she hangs still)
extends SceneTree
const Passer := preload("res://core/m35_lives/passer.gd")
const Along := preload("res://tools/swim_along.gd")
var a := {"--lots": "6", "--first": "1", "--film": "", "--only": "", "--lot": "1", "--every": "3", "--stop": "", "--from": "0", "--record": "res://sandboxes/grey_passer/profile.json"}; var cuts: Array = []; var size_ := Vector2i(1280, 720)
var m: KitPlay; var g: GameRoot; var ray; var hang; var bad := 0; var t := 0.0; var runs: Array = []; var r := {}; var k := 0; var x := 0.0; var still := 0.0; var along; var shot := 0; var n := 0; var rows := []
func say(id: String, ok: bool, what: String) -> void: bad += int(not ok); print("PASS " if ok else "FAIL ", id, "  ", what)
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for i in u.size():
		if a.has(u[i]): a[u[i]] = u[i + 1]
		if u[i] == "--cut": cuts.append([float(u[i + 1]), float(u[i + 2])])
		if u[i] == "--size": size_ = Vector2i(int(u[i + 1]), int(u[i + 2]))
	if a["--film"] != "": DirAccess.make_dir_recursive_absolute(a["--film"]); DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_      # no TAA: each program built once more with motion is 15 GB in the cloud
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)
func _put(p: Vector3, v: Vector3, f: Vector3) -> void:
	var b = g.girl.body; b.global_position = p; b.velocity = v; b.motor.swimmer.vel = v; b.motor.mode = b.motor.Mode.SWIM; b.started = false; b.motor.swimmer.yaw = atan2(-f.x, -f.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.yaw = b.motor.swimmer.yaw; g.cam.pitch = -0.1
func _mind(seed_: int) -> void: var old: Array = ray.mind._old; ray._set = true; ray.mind = Passer.new(); ray.mind._old = old; ray.mind.shown = ray._shown; ray.mind.setup(PackedVector3Array(ray.rec.way.map(ray._w)), ray._free, ray._y0, seed_, {"half": 0.5 * float(ray.prof.span) * ray.scale_k})
func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if ray == null:
		for p in g.level.plugs: if p.get("mind") != null and p.mind is Passer: ray = p
		for p in g.level.plugs: if String(p.name).begins_with("Hang_"): hang = p
		if ray == null or hang == null: say("W0", false, "the record has no manta or no sweepers"); quit(1); return true
		_mind(1)
		for i in int(a["--lots"]): runs.append({"seed": int(a["--first"]) + i, "back": i % 4 == 3, "stop": [-1.0, 52.0, 72.0, -1.0][i % 4]})
		if a["--only"] == "stops": runs = runs.filter(func(q): return q.stop > 0.0)
		if a["--film"] != "": runs = [{"seed": int(a["--lot"]), "back": false, "stop": float(a["--stop"]) if a["--stop"] != "" else -1.0}]
	return _film(dt) if a["--film"] != "" else _count(dt)
func _count(dt: float) -> bool:
	if r.is_empty():
		if k >= runs.size(): _judge(); return true
		r = runs[k]; k += 1; _mind(r.seed); ray.mind._last = 0.0; r.ready = false; var w: PackedVector3Array = ray.mind.way; t = 0.0; still = 0.0; x = w.size() - 12.0 if r.back else 2.0; r.merge({"in_rock": 0, "near": INF, "wide": 0.0, "seen": 0.0, "pops": 0, "line": [], "vis": false}); rows.append(r)
	var way: PackedVector3Array = ray.mind.way; t += dt; var v := 1.3
	if not r.ready and t > 1.5: r.ready = true; _mind(r.seed); t = 0.0      # first she and her camera settle where this passing begins
	var mi = ray.mind
	if not r.ready: v = 0.0
	if r.stop > 0.0 and way[int(x)].x > r.stop and still < 40.0: v = 0.0; still += dt
	x = clampf(x + v * dt * (-1.0 if r.back else 1.0), 0.0, way.size() - 1.01); var i := int(x); var h: Vector3 = way[i].lerp(way[i + 1], x - i); var f: Vector3 = (way[clampi(i + (-3 if r.back else 4), 0, way.size() - 1)] - h).normalized(); _put(h, f * v, f)
	if "--rows" in OS.get_cmdline_user_args() and int(t * 60) % 180 == 0: print("   %.0f she %s known at %s looks %s manta %s off %.1f" % [t, [h.snappedf(0.1), g.actors.player().pos.snappedf(0.1), g.girl.body.global_position.snappedf(0.1)], root.get_camera_3d().global_position.snappedf(0.1), (-root.get_camera_3d().global_basis.z).snappedf(0.1), mi.pos.snappedf(0.1), mi.pos.distance_to(h)])
	var on: bool = mi.state >= Passer.PASS; var cam := root.get_camera_3d(); var q: Vector3 = mi.pos
	if on or r.vis:
		var see: bool = on and cam.is_position_in_frustum(q) and ray._free(cam.global_position, q, 0.05); var d: float = q.distance_to(cam.global_position)
		if on != r.vis and t > 0.1:
			var q2: Vector3 = q if on else r.last; if cam.is_position_in_frustum(q2) and ray._free(cam.global_position, q2, 0.05) and q2.distance_to(cam.global_position) < 44.0: r.pops += 1; print("  lot ", r.seed, " pops ", "in" if on else "out", " at ", q2.distance_to(cam.global_position))
		if on:
			r.last = q; r.near = minf(r.near, q.distance_to(h))
			if see: r.seen += dt * float(d < float(mi.p.sight)); var s: Vector3 = mi.fwd.cross(Vector3.UP).normalized() * mi.p.half; var w1: float = absf(cam.unproject_position(q + s).x - cam.unproject_position(q - s).x) / root.size.x; r.wide = maxf(r.wide, w1)
			var s2: Vector3 = ray._now.basis.x * float(mi.p.half) * 0.8
			for o in [Vector3.ZERO, s2, -s2]:
				if ray._free(q + o, q + o + Vector3(0, 0.01, 0), 0.3): continue
				r.in_rock += 1
				if r.in_rock < 4: print('  in rock at ', q.snappedf(0.1), ' state ', mi.state, ' wing ', o.snappedf(0.1))
			if int(t * 60) % 60 == 0: r.line.append(q)
		r.vis = on
	if t > 95.0 or (r.line.size() > 3 and r.seen >= 3.0 and (r.stop < 0.0 or still >= 40.0) and not on and t > 5.0): r.looked = mi.events.any(func(e): return e[1] == "looks"); print("  lot %d %s near %.1f seen %.1f s wide %.2f of the picture rock %d " % [r.seed, "back" if r.back else ("stop %d" % r.stop if r.stop > 0 else "on"), r.near, r.seen, r.wide, r.in_rock], mi.events.map(func(e): return [snappedf(e[0], 0.1)] + e.slice(1))); r = {}
	return false
func _judge() -> void:
	say("W1", rows.all(func(q): return q.line.size() > 3), "it came on %d of %d passings" % [rows.filter(func(q): return q.line.size() > 3).size(), rows.size()])
	var s: Array = rows.map(func(q): return q.seen); s.sort(); say("W2", s[0] >= 3.0 and s[s.size() / 2] >= 6.0, "in her picture, nothing between: least %.1f s, half of the times over %.1f s" % [s[0], s[s.size() / 2]])
	var w: Array = rows.map(func(q): return q.wide); w.sort(); say("W3", w[0] >= 0.05, "wing to wing at its largest: %.2f to %.2f of her picture's width" % [w[0], w[-1]])
	say("W4", rows.all(func(q): return q.in_rock == 0), "looks with body or wing in rock: %d" % rows.map(func(q): return q.in_rock).reduce(func(x1, y1): return x1 + y1))
	say("W5", rows.all(func(q): return q.pops == 0), "came or went before her eyes: %d" % rows.map(func(q): return q.pops).reduce(func(x1, y1): return x1 + y1))
	var near := INF
	for i in rows.size(): for j in i:
		var d := 0.0; var c: int = mini(rows[i].line.size(), rows[j].line.size()); for q in c: d += rows[i].line[q].distance_to(rows[j].line[q]) / c
		near = minf(near, d)
	say("W6", near > 3.0, "the two most alike of its ways lie %.1f m apart" % near)
	var st: Array = rows.filter(func(q): return q.stop > 0); say("W7", st.filter(func(q): return q.looked).size() * 2 >= st.size() and rows.all(func(q): return q.near > 3.5), "she hung still %d times, it came for a look %d times; nearest to her %.1f m" % [st.size(), st.filter(func(q): return q.looked).size(), rows.map(func(q): return q.near).min()])
	var rock := 0; for p in hang.mind.home: rock += int(not ray._free(p, p + Vector3(0, 0.01, 0), 0.06))
	say("W8", rock == 0, "sweepers whose own spot is in rock: %d of %d" % [rock, hang.mind.n])
	say("W9", ray.tick_ms / ray.ticks < 0.3, "the manta costs %.3f ms a tick, the sweepers %.3f" % [ray.tick_ms / ray.ticks, hang.tick_ms / maxi(hang.ticks, 1)]); quit(bad)
func _film(dt: float) -> bool:
	t += dt
	if along == null:
		_mind(runs[0].seed); var way: Array = Array(ray.mind.way); way = way.slice(int(a["--from"])); _put(way[0], Vector3.ZERO, way[4] - way[0]); along = Along.new(way.filter(func(p): return way.find(p) % 4 == 0), 1.3 / 3.3); t = 0.0; still = 0.0; root.find_children("*", "CanvasLayer", true, false).map(func(c): c.visible = false)
	var here: Vector3 = g.girl.body.global_position; var hold: bool = runs[0].stop > 0.0 and here.x > runs[0].stop and still < 40.0; if hold: still += dt
	if hold and still > 1.5 and ray.mind.state >= Passer.PASS:      # whoever plays looks after it
		var d: Vector3 = ray.mind.pos - g.girl.eye_point(); var k2 := 1.0 - exp(-1.3 * dt); g.cam.yaw = lerp_angle(g.cam.yaw, atan2(-d.x, -d.z) - 0.22, k2); g.cam.pitch = lerpf(g.cam.pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()) * 0.8, -0.3, 0.75), k2)
	elif not hold: g.cam.pitch = lerpf(g.cam.pitch, -0.1, 1.0 - exp(-3.0 * dt))      # ... and looks where she is going, not at the sand under her
	if t > 1.0: g.input_source = Callable() if hold else along.packet.bind(g)
	return t > cuts[-1][1]
func _process(_d: float) -> bool:
	if a["--film"] == "" or along == null: return false
	n += 1; var on: bool = cuts.any(func(c): return t >= c[0] - 0.8 and t <= c[1]) and (n + 2) % int(a["--every"]) < 3; root.disable_3d = not on; if not on: return false      # between two pictures nothing is drawn
	if cuts.any(func(c): return t >= c[0] and t <= c[1]) and n % int(a["--every"]) == 0:
		var f := "%s/%05d.jpg" % [a["--film"], int(round(t * 30))]; if not "--dry" in OS.get_cmdline_user_args(): RenderingServer.frame_post_draw.connect(func(): root.get_texture().get_image().save_jpg(f, 0.92), CONNECT_ONE_SHOT)
		print("FILM %.2f her %s ray %s state %d off %.1f seen %s pace %.2f still %.1f asked %d %s %s" % [t, g.girl.body.global_position.snappedf(0.1), ray.mind.pos.snappedf(0.1), ray.mind.state, ray.mind.pos.distance_to(g.girl.body.global_position), root.get_camera_3d().is_position_in_frustum(ray.mind.pos) and ray._free(root.get_camera_3d().global_position, ray.mind.pos, 0.05), g.actors.player().pace, ray.mind._still, ray.mind._asked, ray.mind.why, ray.mind.events.map(func(e): return [snappedf(e[0], 0.1)] + e.slice(1))])
	return false

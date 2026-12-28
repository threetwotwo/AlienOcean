## Homes live 0.1.0 (ecosystem thread, 27 Dec 2026): a level with its animals kept open, so that each new look at one of them costs seconds and not the minutes of loading. A second camera; she may stand anywhere, or swim along a line.
## Run: xvfb-run -a -s "-screen 0 2600x1500x24" godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/homes_live.gd -- --record PROFILE.json --queue DIR [--size W H]
## It takes DIR/*.json in the order of their names, one after the other, and renames each to .done; DIR/stop ends it. Each: {"name": what the pictures are called, "her": [[x, y, z], ...] where she is (level metres; more points = she swims along them at "v" m/s), "run": s played undrawn first,
##   "cam": [x, y, z] or, with "at", metres from it, "at": [x, y, z] or an animal ("perch 0", "shade 0", "nest 0", "duo 1", "round 3", "family 0"), "fov": degrees up and down, "film": pictures (0 = one still), "every": ticks of 1/30 s between two, "settle": pictures before the first (24), "ease": s the camera takes to follow (0 = held on), "cam2", "at2": where the camera and its aim have got to by the last picture, "until": ["nest 0", [4], 60]: undrawn until that animal is in one of these states, 60 s at most, "hide": "round" = these animals are not drawn}
extends SceneTree
const Y0 := LagoonWaterField.SURFACE_Y
var a := {"--record": "res://sandboxes/grey_tree_homes/profile.json", "--queue": "/tmp/homes_queue"}; var g: GameRoot; var m: KitPlay; var lens: Camera3D; var q := {}; var file := ""; var t := 0.0; var n := 0; var _to := Vector3.ZERO; var way: Array = []; var gone := 0.0; var size_ := Vector2i(960, 540); var _acc := 0
func w(p: Array) -> Vector3: return Vector3(p[0], p[2] + Y0, -p[1])
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	DirAccess.make_dir_recursive_absolute(a["--queue"]); DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_; root.use_taa = true
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)
func animals(what: String) -> Array:
	for p in g.level.plugs.filter(func(x): return is_instance_valid(x)):
		if p.get("cleaner") != null and what in ["shrimp", "guest", "hold"]: var mi = p.mind; return [{"pos": p.cleaner.pos if what == "shrimp" else (mi.fish[mi.guest].pos if what == "guest" and mi.guest >= 0 else mi.hold), "state": mi.s}]
		if what == "round" and p.get("round_") != null: return p.round_.fish
		if what == "duo" and p.get("duo") != null: return p.duo.fish
		if what == "family" and p.get("family") != null: return p.family.fish
		if p.get("mind") != null and p.get("rec") is Dictionary and String(p.rec.get("mind", "")) == what: return p.mind.fish
	return []
func spot() -> Vector3:
	if q.at is String: var s: PackedStringArray = q.at.split(" "); var l := animals(s[0]); return l[int(s[1])].pos if int(s[1]) < l.size() else Vector3.ZERO
	return w(q.at)
func _put(p: Vector3, v: Vector3, to: Vector3) -> void:
	var b = g.girl.body; b.global_position = p; b.velocity = v; b.motor.swimmer.vel = v; b.motor.mode = b.motor.Mode.SWIM; b.started = false; var d := to - p; b.motor.swimmer.yaw = atan2(-d.x, -d.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.yaw = atan2(-d.x, -d.z); g.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())
func _take() -> void:
	var l := Array(DirAccess.get_files_at(a["--queue"])).filter(func(f): return f.ends_with(".json")); l.sort()
	if FileAccess.file_exists(a["--queue"] + "/stop"): quit(); return
	if l.is_empty(): OS.delay_msec(200); return
	file = a["--queue"] + "/" + l[0]; var d = JSON.parse_string(FileAccess.get_file_as_string(file)); if not d is Dictionary: DirAccess.rename_absolute(file, file + ".bad"); return
	q = d; t = 0.0; n = 0; gone = 0.0; way = Array(q.get("her", [[60, 8, -14]])).map(w)
	if lens == null: lens = Camera3D.new(); lens.near = 0.03; lens.far = g.cam.far; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true; RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0); lens.fov = float(q.get("fov", 45)) if not q.is_empty() else lens.fov)
	for x in root.find_children("*", "CanvasLayer", true, false): x.visible = false
	for p in g.level.plugs.filter(func(x): return is_instance_valid(x)):
		if q.get("hide", "") == "round" and p.get("round_") != null: p.visible = false
		if p.get("mind") != null and p.get("rec") is Dictionary and p.rec.has("mind"): p.visible = q.get("hide", "") != String(p.rec.mind)      # hide "couple": the same view without them
	lens.fov = float(q.get("fov", 45)); _to = spot()
func _draws(on: bool) -> void: root.disable_3d = not on; for v in root.find_children("*", "SubViewport", true, false): RenderingServer.viewport_set_active(v.get_viewport_rid(), on)
func _physics_process(dt: float) -> bool:
	if q.is_empty(): return false
	gone += dt; var v := float(q.get("v", 0.4)); var left := maxf(gone - float(q.get("wait", 0.0)), 0.0) * v; var i := 0      # she is moved along her line; her own strokes follow her speed
	while i < way.size() - 1 and left > way[i].distance_to(way[i + 1]): left -= way[i].distance_to(way[i + 1]); i += 1
	if i >= way.size() - 1: _put(way[-1], Vector3.ZERO, spot())
	else: var d: Vector3 = (way[i + 1] - way[i]).normalized(); _put(way[i] + d * left, d * v if gone > float(q.get("wait", 0.0)) else Vector3.ZERO, way[i + 1])
	return false
func _process(d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if q.is_empty(): _take(); return false
	t += d; var at := spot(); var gone_ := smoothstep(0.0, 1.0, clampf(float(n - int(q.get("settle", 24))) / maxf(1.0, float(q.get("film", 0)) * int(q.get("every", 2))), 0.0, 1.0))
	if q.has("at2"): at = at.lerp(w(q.at2), gone_)
	var ease := float(q.get("ease", 0.0)); _to = at if ease <= 0.0 or n == 0 else _to.lerp(at, 1.0 - exp(-d / ease)); var c: Vector3 = w(q.cam) if not q.get("from", false) else _to + Vector3(q.cam[0], q.cam[2], -q.cam[1])
	if q.has("cam2"): c = c.lerp(w(q.cam2), gone_)
	lens.global_position = c; lens.look_at(_to)
	if t < float(q.get("run", 1.0)): _draws(false); return false
	if q.has("until") and n == 0:
		var who: PackedStringArray = String(q.until[0]).split(" "); var st_: int = animals(who[0])[int(who[1])].state
		if not (float(st_) in q.until[1]) and t < float(q.until[2]): _draws(false); return false
	_draws(true); n += 1; var s := int(q.get("settle", 24)); var every := int(q.get("every", 2)); var film := int(q.get("film", 0)); var k := n - s
	if k >= 0 and (film == 0 and k == 0 or film > 0 and k % every == 0 and k / every < film):
		var f := "%s/%s%s.jpg" % [a["--queue"], q.name, "" if film == 0 else "_%04d" % (k / every)]; RenderingServer.frame_post_draw.connect(func(): root.get_texture().get_image().save_jpg(f, 0.92), CONNECT_ONE_SHOT)
	if k > (0 if film == 0 else (film - 1) * every):
		var st := ""; for x in ["perch", "shade", "nest", "duo"]: st += " %s %s" % [x, animals(x).map(func(f): return [f.state, f.pos.snappedf(0.01)])]
		print("LIVE ", q.name, " fov ", root.get_camera_3d().fov, " lens ", root.get_camera_3d() == lens, " ", Time.get_ticks_msec() / 1000, " s;", st); DirAccess.rename_absolute(file, file + ".done"); q = {}
	return false

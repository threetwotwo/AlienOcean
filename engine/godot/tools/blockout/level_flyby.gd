## A camera flight through a grey level, without her: to see a whole cave the way Gary's old cave flyby showed it (23 Dec 2026).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/blockout/level_flyby.gd -- --record <profile.json>
##        --flight flight.json --out DIR [--size W H] [--every 1] [--from s] [--to s]
## flight.json: {"speed": m/s, "pts": [[x, y, z, look x, look y, look z (optional), speed x (optional, 7th)], ...]}: record frame. Between points it glides on one smooth
## curve at an even speed and looks along the way, or at a point's own look while it is near that point. frames.json beside the pictures holds each one's time and place.
extends SceneTree

const Y0 := LagoonWaterField.SURFACE_Y
var a := {"--record": "", "--flight": "", "--out": "/tmp/flyby", "--every": "1", "--from": "0", "--to": "1e9"}; var size_ := Vector2i(960, 540)
var g: GameRoot; var m: KitPlay; var F: Dictionary
var cv := Curve3D.new(); var at_s := PackedFloat32Array()     # metres along the way of each point
var s := 0.0; var t := 0.0; var n := 0; var warm := 0; var aim := Vector3.ZERO; var shots := []; var v_ := 0.0

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	root.size = size_; DirAccess.make_dir_recursive_absolute(a["--out"]); F = JSON.parse_string(FileAccess.get_file_as_string(a["--flight"]))
	var P: Array = F.pts
	for k in P.size():
		var q: Vector3 = v(P[k]); var h: Vector3 = (v(P[mini(k + 1, P.size() - 1)]) - v(P[maxi(k - 1, 0)])) / 6.0
		var r := 1e9
		if k > 0: r = minf(r, q.distance_to(v(P[k - 1])))
		if k < P.size() - 1: r = minf(r, q.distance_to(v(P[k + 1])))
		h = h.limit_length(r * 0.45); cv.add_point(q, -h, h)
	cv.bake_interval = 0.2
	for q in P: at_s.append(cv.get_closest_offset(v(q)))
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)

func v(q: Array) -> Vector3: return Vector3(q[0], q[2] + Y0, -q[1])

func _where() -> Dictionary:                     # look and speed here: each point's own, eased in within 14 m of it
	var look := cv.sample_baked(minf(s + 9.0, cv.get_baked_length() - 0.01), true); var k_ := 1.0
	if s + 9.0 > cv.get_baked_length() - 0.1: look += (cv.sample_baked(cv.get_baked_length(), true) - cv.sample_baked(cv.get_baked_length() - 2.0, true)).normalized() * (s + 9.0 - cv.get_baked_length() + 0.1)
	for k in at_s.size():
		var q: Array = F.pts[k]; var w := 1.0 - smoothstep(4.0, 14.0, absf(s - at_s[k]))
		if q.size() >= 6 and w > 0.0: look = look.lerp(Vector3(q[3], q[5] + Y0, -q[4]), w)
		if q.size() >= 7: k_ = lerpf(k_, float(q[6]), w)
	return {"look": look, "k": k_}

func _process(_d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	var dt := root.get_process_delta_time()
	if warm == 0:
		g.mounts.set_mount("camera", false); g.mounts.set_mount("girl", false); g.girl.body.global_position = Vector3(0, Y0 - 1.0, 400); g.girl.visible = false; m.ui.visible = false; m.view.visible = false
		while t < float(a["--from"]): _go(1.0 / 30.0)
		for p in g.level.plugs:                        # nobody swims here, so all are at home, and the living lights are awake
			if is_instance_valid(p) and p.get("kind") == "glow": p.sim.trust = 1.0; p.sim.p["trust_loss"] = 0.0; p._draw_all()
	if warm < 60: warm += 1; _place(true); return false
	_go(dt); _place(false); n += 1
	if n % int(a["--every"]) == 0:
		RenderingServer.frame_post_draw.connect(_save.bind(shots.size()), CONNECT_ONE_SHOT); var c := cv.sample_baked(s, true); shots.append([snappedf(t, 0.001), snappedf(c.x, 0.1), snappedf(-c.z, 0.1), snappedf(c.y - Y0, 0.1)])
	if n % 60 == 0: print("  flyby %.1f s, %.0f of %.0f m, %d pictures, %.0f s wall" % [t, s, cv.get_baked_length(), shots.size(), Time.get_ticks_msec() / 1000.0])
	if s >= cv.get_baked_length() - 0.05 or t > float(a["--to"]):
		var f := FileAccess.open(a["--out"] + "/frames.json", FileAccess.WRITE); f.store_string(JSON.stringify(shots)); f.close(); return true
	return false

func _go(dt: float) -> void:
	t += dt; var w := _where(); var ends := minf(1.0, 0.15 + minf(t / 2.0, (cv.get_baked_length() - s) / 12.0))
	v_ = lerpf(v_, float(F.get("speed", 6.0)) * w.k * ends, 1.0 - exp(-1.6 * dt)); s = minf(s + v_ * dt, cv.get_baked_length()); aim = w.look if aim == Vector3.ZERO else aim.lerp(w.look, 1.0 - exp(-2.2 * dt))

func _place(first: bool) -> void:
	var p := cv.sample_baked(s, true)
	if first and aim == Vector3.ZERO: aim = _where().look
	var up := Vector3.UP if absf((aim - p).normalized().y) < 0.98 else Vector3.FORWARD
	g.cam.look_at_from_position(p, aim, up)

func _save(k: int) -> void: root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [a["--out"], k], 0.92)

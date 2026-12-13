## life_probe 0.2.0 (v8 life, 13 Dec 2026): where the game's fish are in the coherence cameras, without a renderer.
## Loads the game exactly as tools/coherence_shots.gd does (TestLevel, the key-frame dress, the girl's 6 s swim down the lane),
## headless, and at each sample time projects every school's fish into the key / wide / gate cameras of
## world_dress/lagoon_keyframe.json: fish in the frustum, fish seen (a ray from the lens to the fish meets no rock), per school.
## Writes a ray-cast depth picture of each view with the fish drawn on it (school 0 red, 1 yellow, 2+ magenta) so a placement can
## be judged before a 10-minute render, and a json with the counts.
## Run: godot --headless --path . --fixed-fps 15 --script res://tools/life_probe.gd -- <pieces> <worldtex> <dress_pieces> <out_dir> [t1,t2,...]
##      sample times are seconds of the girl's swim (default 6 = the coherence shot's moment; the tool pauses there).
## 0.2.0 (life round 2, 13 Dec): the school camera turns round a fish nearer than 4 m exactly as coherence_shots 0.5.0 does (the
## hero wrasse counts: a school camera next to it turns 40 deg); AO_PROBE_MANIFEST=<json> probes a trial placement; per view a
## raw ray depth (L8, 0.25 m per level) and a fish footprint (L8, 255 = school 0, 254 = school 1, ...) for coverage numbers (how
## much of the gate's opening the school covers); the plan spans x -18..46, y -2..36 (the back lagoon behind the arch);
## AO_PROBE_DEBUG=1 prints the school camera's turn tries.
## 0.3.0 (13 Dec, fish thread): per school, drawn and sim pitch (p90, max, count over 30 deg) and drawn roll (A24 critic named
## near-vertical fish in the school view; at the shot every school is <= 11 deg pitch and <= 13 deg roll, so that read is view angle).
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
var MANIFEST := "res://world_dress/lagoon_keyframe.json"
const W := 320
const H := 180
var lvl: TestLevel
var g: GameRoot
var dc: DressCell
var out := ""
var t0 := 0.0
var times: Array = [6.0]
var ti := 0
var started := false
var report := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[3]; DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("AO_PROBE_MANIFEST") != "": MANIFEST = OS.get_environment("AO_PROBE_MANIFEST")   # a trial placement
	if a.size() > 4: times = Array(a[4].split(",")).map(func(s): return float(s))
	var envs := {"AO_PIECES": _res(a[0]), "AO_WORLDTEX": _res(a[1]), "AO_DRESS_PIECES": _res(a[2]), "AO_DRESS": MANIFEST,
		"AO_HOUR": "10.5", "AO_WINDOWED": "1", "AO_PRESET": "quality"}
	for k in envs:
		if OS.get_environment(k) == "" or k in ["AO_PIECES", "AO_WORLDTEX", "AO_DRESS_PIECES"]: OS.set_environment(k, envs[k])
	dc = DressCell.new(); dc.setup(MANIFEST, a[2])
	lvl = TestLevel.new(); root.add_child.call_deferred(lvl)
	_wait_ready.call_deferred()

static func _res(p: String) -> String:
	return p if p.begins_with("res://") or p.begins_with("/") else "res://" + p

func _wait_ready() -> void:
	while not lvl.ready_done: await process_frame
	g = lvl.game
	g.input_source = _input
	var lane_b := dc.to_world([-5.2, 7.4, 1.0]); var lane_a := dc.to_world([0.5, -1.5, 1.0])
	var d := lane_b - lane_a; d.y = 0.0; d = d.normalized()
	lvl.teleports.append({"name": "coherence", "feet": lane_a + Vector3(0, -0.2, 0), "yaw": atan2(-d.x, -d.z), "swim": true})
	lvl.teleport(lvl.teleports.size() - 1); lvl.teleports.pop_back()
	t0 = g.clock.t
	var wy = g.world_root.water.water_y
	report["water_y"] = wy.call(24.0, 15.0, g.clock.t) if wy is Callable else null
	started = true

func _input(t: float):
	var k = Packet.new()
	if t - t0 < 6.0: k.move = Vector2(0, 0.5)
	return k

func _process(_d: float) -> bool:
	if not started or g == null or not g.ready_done: return false
	if g.clock.t - t0 >= float(times[ti]):
		_sample(float(times[ti]))
		ti += 1
		if ti >= times.size():
			var f := FileAccess.open(out.path_join("life_probe.json"), FileAccess.WRITE)
			f.store_string(JSON.stringify(report, " ")); f.close()
			print("LIFE PROBE ", JSON.stringify(report))
			quit(0)
	return false

func _sample(ts: float) -> void:
	var m: Dictionary = g._dress.manifest
	var space := g.get_world_3d().direct_space_state
	var rep := {}
	var cams := {}
	for cn in ["key", "wide", "gate"]:
		cams[cn] = [g._dress.on_sand(m.cams[cn].at), g._dress.on_sand(m.cams[cn].look), float(m.cams[cn].vfov)]
	# the school camera as coherence_shots 0.5.0 places it (school 0's median fish, backed off by its 90 % radius toward the key
	# camera's side; the tool's turn-round for a blocking fish is left out)
	if not g.school_nodes.is_empty():
		var sn0 = g.school_nodes[0]; var xs := []; var ys := []; var zs := []
		for q in sn0._cur: xs.append(q.x); ys.append(q.y); zs.append(q.z)
		xs.sort(); ys.sort(); zs.sort()
		var c0 := Vector3(xs[xs.size() / 2], ys[ys.size() / 2], zs[zs.size() / 2])
		var kc: Vector3 = cams.key[0]; var home: Vector3 = g.schools[0].home
		var away := kc - home; away.y = 0.0; away = away.normalized()
		var rs := []
		for q in sn0._cur: rs.append(q.distance_to(c0))
		rs.sort()
		var r: float = rs[int(rs.size() * 0.9)]
		var dd := maxf(6.0, 1.25 * r / tan(deg_to_rad(25.0)))
		# the tool's turn round the school when a fish of any school is nearer than 4 m to the lens, then its back-off
		var near := INF; var best_ang := 0.0; var best_near := -1.0
		for ang in [0.0, 40.0, -40.0, 80.0, -80.0]:
			var dir: Vector3 = away.rotated(Vector3.UP, deg_to_rad(ang))
			var eye: Vector3 = c0 + dir * dd + Vector3(0, -0.3, 0)
			var nn := INF; var nsi := -1
			for si in g.school_nodes.size():
				for q in g.school_nodes[si]._cur:
					if eye.distance_to(q) < nn: nn = eye.distance_to(q); nsi = si
			if OS.get_environment("AO_PROBE_DEBUG") != "": print("school cam try ", ang, " nearest fish ", nn, " of school ", nsi)
			if nn > best_near: best_near = nn; best_ang = ang
			if nn >= 4.0: break
		away = away.rotated(Vector3.UP, deg_to_rad(best_ang)); near = best_near
		for _i in 6:
			if near >= 4.0: break
			dd += 1.0
			var eye2: Vector3 = c0 + away * dd + Vector3(0, -0.3, 0)
			near = INF
			for sx in g.school_nodes:
				for q in sx._cur: near = minf(near, eye2.distance_to(q))
		cams["school"] = [c0 + away * dd + Vector3(0, -0.3, 0), c0, 50.0]
		rep["school_cam"] = {"dist_m": snappedf(dd, 0.1), "r90_m": snappedf(r, 0.1), "turned_deg": int(best_ang), "eye_layout": [snappedf(_to_layout(c0 + away * dd).x, 0.1), snappedf(_to_layout(c0 + away * dd).y, 0.1)],
			"centre_layout": [snappedf(_to_layout(c0).x, 0.1), snappedf(_to_layout(c0).y, 0.1)], "home_layout": [snappedf(_to_layout(home).x, 0.1), snappedf(_to_layout(home).y, 0.1)]}
	for cn in cams:
		var eye: Vector3 = cams[cn][0]; var at: Vector3 = cams[cn][1]
		var c := {"vfov": cams[cn][2]}
		var bas := Basis.looking_at(at - eye, Vector3.UP)
		var tv := tan(deg_to_rad(float(c.vfov)) * 0.5); var th := tv * 16.0 / 9.0
		var img := Image.create(W, H, false, Image.FORMAT_RGB8)
		var dimg := Image.create(W, H, false, Image.FORMAT_L8)   # ray depth, 0.25 m per level (60 m = 240): no fish
		var fimg := Image.create(W, H, false, Image.FORMAT_L8)   # fish footprint: 255 school 0, 254 school 1, ... (seen fish only)
		for py in H:
			for px in W:
				var u := (px + 0.5) / W * 2.0 - 1.0; var v := 1.0 - (py + 0.5) / H * 2.0
				var dir := (bas * Vector3(u * th, v * tv, -1.0)).normalized()
				var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 60.0)
				var hit := space.intersect_ray(q)
				var dd := 60.0 if hit.is_empty() else eye.distance_to(hit.position)
				var s := clampf(1.0 - dd / 40.0, 0.0, 1.0)
				img.set_pixel(px, py, Color(s * 0.55, s * 0.7, 0.25 + s * 0.6))
				dimg.set_pixel(px, py, Color8(int(minf(dd, 60.0) * 4.0), 0, 0))
		var per := []
		for si in g.school_nodes.size():
			var sn = g.school_nodes[si]
			var col: Color = [Color(1, 0.1, 0.1), Color(1, 0.9, 0.1), Color(1, 0.2, 1)][mini(si, 2)]
			var inside := 0; var seen := 0; var dsum := 0.0; var lo := Vector2(1e9, 1e9); var hi := -lo
			for p in sn._cur:
				var lp: Vector3 = bas.inverse() * (p - eye)
				if lp.z >= -0.2: continue
				var sx := lp.x / (-lp.z * th); var sy := lp.y / (-lp.z * tv)
				if absf(sx) > 1.0 or absf(sy) > 1.0: continue
				inside += 1
				var q2 := PhysicsRayQueryParameters3D.create(eye, p)
				if not space.intersect_ray(q2).is_empty(): continue
				seen += 1; dsum += -lp.z
				var ip := Vector2((sx + 1.0) * 0.5 * W, (1.0 - sy) * 0.5 * H)
				lo = lo.min(ip); hi = hi.max(ip)
				var rpx := maxi(0, int(sn.sim.bl * 0.5 / (-lp.z * tv) * H * 0.5 * 0.5))
				for oy in range(-rpx, rpx + 1):
					for ox in range(-rpx * 2 - 1, rpx * 2 + 2):
						var X := int(ip.x) + ox; var Y := int(ip.y) + oy
						if X >= 0 and X < W and Y >= 0 and Y < H:
							img.set_pixel(X, Y, col); fimg.set_pixel(X, Y, Color8(255 - si, 0, 0))
			var yy := []
			for p in sn._cur: yy.append(p.y)
			yy.sort()
			# drawn pitch per fish (deg, |asin(heading.y)|) and the sim's own: A24 critic saw near-vertical fish in the school view
			var pd := []; var ps := []
			for fi in sn.sim.N:
				pd.append(rad_to_deg(absf(asin(clampf(sn.drawn_heading(fi).normalized().y, -1.0, 1.0)))))
				ps.append(rad_to_deg(absf(asin(clampf((sn.sim.e[fi] as Vector3).normalized().y, -1.0, 1.0)))))
			pd.sort(); ps.sort()
			var rb := []
			for fi in sn.sim.N: rb.append(rad_to_deg(absf(sn._bank[fi])))
			rb.sort()
			per.append({"pitch_drawn_p90_max": [snappedf(pd[int(pd.size() * 0.9)], 0.1), snappedf(pd[pd.size() - 1], 0.1)], "pitch_sim_p90_max": [snappedf(ps[int(ps.size() * 0.9)], 0.1), snappedf(ps[ps.size() - 1], 0.1)],
				"pitch_drawn_over_30": pd.filter(func(v): return v > 30.0).size(), "roll_p90_max": [snappedf(rb[int(rb.size() * 0.9)], 0.1), snappedf(rb[rb.size() - 1], 0.1)], "roll_over_30": rb.filter(func(v): return v > 30.0).size(), "species": sn.species_id, "n": sn.sim.N, "y_p10_50_90": [snappedf(yy[int(yy.size() * 0.1)], 0.01), snappedf(yy[yy.size() / 2], 0.01), snappedf(yy[int(yy.size() * 0.9)], 0.01)], "in_frustum": inside, "seen": seen,
				"mean_dist_m": snappedf(dsum / maxf(seen, 1), 0.1), "box_px960": [snappedf(lo.x * 3, 1), snappedf(lo.y * 3, 1), snappedf(hi.x * 3, 1), snappedf(hi.y * 3, 1)] if seen > 0 else []})
		img.save_png(out.path_join("probe_%s_t%04.1f.png" % [cn, ts]))
		dimg.save_png(out.path_join("probe_%s_t%04.1f_depth.png" % [cn, ts])); fimg.save_png(out.path_join("probe_%s_t%04.1f_fish.png" % [cn, ts]))
		rep[cn] = per
	rep["girl_layout"] = [snappedf(_to_layout(g.girl.centre()).x, 0.1), snappedf(_to_layout(g.girl.centre()).y, 0.1), snappedf(g.girl.centre().y, 0.1)]
	rep["sim_t"] = g.school_nodes[0].sim.t if not g.school_nodes.is_empty() else -1.0
	report["t%.1f" % ts] = rep
	if ts == float(times[0]): _plan(space)
	_plan_fish("plan_t%04.1f.png" % ts)

## Plan view in the place's layout frame (x right, y forward = up the picture, 0.1 m per pixel, x -18..46, y -2..36): sand (tan),
## rock top height (grey, white over 2.2 m), rock AT fish height 1.2 m above the sand (dark red; an overhang over free water at
## that height, like the gate, is blue), the cameras, each school's path and fish. Black dots: every 5 m of the layout frame.
var _plan_img: Image
const PX := 0.1
const LX0 := -18.0
const LY0 := -2.0
const PW := 640
const PH := 380
var _sand := 0.0
func _plan(space) -> void:
	_plan_img = Image.create(PW, PH, false, Image.FORMAT_RGB8)
	var hs := []
	for py in PH:
		for px in PW:
			var w: Vector3 = g._dress.to_world([LX0 + px * PX, LY0 + (PH - 1 - py) * PX, 0.0])
			var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, 20, w.z), Vector3(w.x, -20, w.z))
			var h: Dictionary = space.intersect_ray(q)
			hs.append(-20.0 if h.is_empty() else h.position.y)
	var ys := hs.duplicate(); ys.sort(); _sand = ys[int(ys.size() * 0.3)]
	report["sand_y_p30"] = _sand
	for py in PH:
		for px in PW:
			var dh: float = hs[py * PW + px] - _sand
			var k := clampf(dh / 2.4, 0, 1)
			var c := Color(0.75, 0.7, 0.55) if dh < 0.15 else Color(0.25 + 0.3 * k, 0.25 + 0.3 * k, 0.3 + 0.3 * k)
			if dh > 2.2: c = Color(1, 1, 1)
			if dh > 1.2:
				var w: Vector3 = g._dress.to_world([LX0 + px * PX, LY0 + (PH - 1 - py) * PX, 0.0])
				var o := Vector3(w.x, _sand + 1.2, w.z)
				var q2 := PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 0.05); q2.hit_from_inside = true
				var inside: bool = not space.intersect_ray(q2).is_empty()
				var q3 := PhysicsRayQueryParameters3D.create(o, Vector3(w.x, _sand + 0.05, w.z)); q3.hit_from_inside = true
				var h3: Dictionary = space.intersect_ray(q3)
				var free_below: bool = h3.is_empty() or float(h3.position.y) < _sand + 0.3
				if inside: c = Color(0.55, 0.15, 0.15)
				elif free_below: c = Color(0.3, 0.5, 1.0)
			_plan_img.set_pixel(px, py, c)
	var m: Dictionary = g._dress.manifest
	for cn in ["key", "wide", "gate"]:
		var c: Dictionary = m.cams[cn]
		var e := Vector2(c.at[0], c.at[1]); var l := Vector2(c.look[0], c.look[1])
		var col := Color(0, 1, 0) if cn == "key" else (Color(0, 0.6, 1) if cn == "wide" else Color(0.5, 0.5, 0.5))
		var fwd := (l - e).normalized()
		var hh: float = tan(deg_to_rad(float(c.vfov)) * 0.5) * 16.0 / 9.0
		for k in 160:
			var d := k * 0.15
			_ldot(e + fwd * d, col)
			_ldot(e + (fwd + fwd.orthogonal() * hh).normalized() * d, col.darkened(0.4))
			_ldot(e + (fwd - fwd.orthogonal() * hh).normalized() * d, col.darkened(0.4))
	for gx in range(-15, 45, 5):
		for gy in range(0, 40, 5):
			_ldot(Vector2(gx, gy), Color(0, 0, 0))

func _ldot(l: Vector2, col: Color) -> void:
	var px := int((l.x - LX0) / PX); var py := PH - 1 - int((l.y - LY0) / PX)
	if px >= 0 and px < PW and py >= 0 and py < PH: _plan_img.set_pixel(px, py, col)

## world -> layout (x, y) through the dress anchor
func _to_layout(w: Vector3) -> Vector2:
	var lp: Vector3 = g._dress.anchor_xform.affine_inverse() * w
	return Vector2(lp.x, -lp.z)

func _dot(w: Vector3, col: Color, r: int) -> void:
	var l := _to_layout(w)
	for oy in range(-r, r + 1):
		for ox in range(-r, r + 1):
			_ldot(l + Vector2(ox, oy) * PX, col)

func _plan_fish(name: String) -> void:
	var keep := _plan_img.duplicate()
	for si in g.school_nodes.size():
		var sn = g.school_nodes[si]
		var col: Color = [Color(1, 0.1, 0.1), Color(1, 0.9, 0.1), Color(1, 0.2, 1)][mini(si, 2)]
		if sn.path.size() >= 3:
			for q in sn.path.size():
				var p0: Vector3 = sn.path[q]; var p1: Vector3 = sn.path[(q + 1) % sn.path.size()]
				for k in 20: _dot(p0.lerp(p1, k / 20.0), col.darkened(0.5), 0)
		for p in sn._cur: _dot(p, col, 0)
		_dot(sn.home, Color(0, 0, 0), 1)
	_dot(g.girl.centre(), Color(0, 1, 1), 2)
	_plan_img.save_png(out.path_join(name))
	_plan_img = keep

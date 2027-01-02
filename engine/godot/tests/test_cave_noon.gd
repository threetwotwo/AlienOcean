## Cave noon play test 0.1.0 (25 Dec 2026): a scripted visitor in the First Cave toward noon, through the game's own input. calm: swims in slowly, hangs still beside the sleeping sharks and looks at whoever stirs.
## rushed: tears in, and waits to see whether they come back. Measured by tests/noon_check.py. For a film: --lens [door | bed | face]: a second, steady camera.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_cave_noon.gd -- --who calm --secs 260 --out x.json
extends "res://tests/test_grey_heap.gd"

## Where she hangs still and where she rushes to, level coordinates: the cave's own record, as tests/test_cave_noon_alone.gd (the old cave's spots stood here after the bed had moved 6 m)
static var PLACE: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/cave_noon/place.json"))
static var REST: Array = PLACE.spot

func _record() -> String:
	if not "--near" in OS.get_cmdline_user_args(): return "res://sandboxes/cave_noon/profile.json"
	var near: Dictionary = Level.load_record("res://sandboxes/canyons/profile.json").forest      # the corals further than 20 m from the bed stand behind rock, and the near ones wear a simpler form: as in play they are 7 million triangles, a minute a picture on a cloud machine
	near.life = near.life.filter(func(q): return Vector2(q[1][0] - 26.0, q[1][1] + 20.5).length() < 18.0 and q[1][0] < 33.0); near.fine = 0.45; near.shade_m = 3.0
	var f := FileAccess.open("user://noon_near.json", FileAccess.WRITE); f.store_string(JSON.stringify({"base": "res://sandboxes/cave_noon/profile.json", "forest": near, "spawn": {"at": REST, "yaw": 270}}.merged({"hour": float(OS.get_environment("HOUR"))} if OS.get_environment("HOUR") != "" else {}))); f.close(); return "user://noon_near.json"

## A film goes from cut to cut without playing what lies between (a frame costs seconds on a cloud machine): once she hangs still, only the sharks' minds, the sun and the clock run on, in one step.
var skipped := 0.0
const WARM := 2.5
func _process(d: float) -> bool:
	if film != "" and "--on" in OS.get_cmdline_user_args(): _until_it_happens()
	if film != "" and g != null and g.ready_done and m.kit != null and i < plan.size() and plan[i][0] == "stay":
		var t: float = g.clock.t + skipped
		for c in cut:
			if t <= c[1]:
				if c[0] - WARM - t > 1.0: _jump(c[0] - WARM - t)
				break
	if film != "" and g != null and g.ready_done and m.kit != null and (not _thin or not root.disable_3d and frame % 6 == 0 and _warmed < 2): _warmed += int(_thin); _thin = true; _only_the_cave()
	if film != "" and frame % 10 == 0 and not root.disable_3d:
		printerr("  %.0f s wall, %.2f s played: %d triangles, %d draws" % [Time.get_ticks_msec() / 1000.0, g.clock.t + skipped, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		for v in [root] + root.find_children("*", "SubViewport", true, false):
			var q := [0, 1].map(func(k): return RenderingServer.viewport_get_render_info(v.get_viewport_rid(), k, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)); if q[0] + q[1] > 20000: printerr("      %s: %d seen, %d in shade" % [str(v.get_path()).right(60), q[0], q[1]])
	return super._process(d)
## A film of what they do, whenever they do it:  --on "the curious one looks at her" 11 --on "stirs" 16  = from that moment on, so many seconds each.
var _ons := []; var _heard := 0
func _until_it_happens() -> void:
	var u := OS.get_cmdline_user_args()
	if _ons.is_empty(): for k in u.size() - 2: if u[k] == "--on": _ons.append([u[k + 1], float(u[k + 2])]); cut.append([1e9 + k, 1e9 + k, 1])
	if g == null or not g.ready_done or m.kit == null or i >= plan.size() or plan[i][0] != "stay": return
	var t: float = g.clock.t + skipped
	for k in _ons.size():
		if cut[k][0] < 1e9:
			if t <= cut[k][1]: return
			continue
		var H = _heap().heap
		for _n in 4000:
			while _heard < H.events.size():
				var e: Array = H.events[_heard]; _heard += 1; printerr("  %.1f %s %s" % [e[0], e[1], e[2]])
				if _ons[k][0] in "%s %s" % [e[1], e[2]]: t = g.clock.t + skipped; cut[k] = [t + 0.2, t + 0.2 + _ons[k][1], 1]; return
			_jump(0.1)
## What stands further than this from the bed is behind rock or too far to see from inside: left out of a film, for the cloud machine's sake.
var _thin := false; var _warmed := 0
func _only_the_cave() -> void:
	var c := w(26.0, -20.5, -17.5); var out := 0; var tri := {}
	for v in root.find_children("*", "GeometryInstance3D", true, false):
		if _heap().is_ancestor_of(v) or g.girl == v or g.girl.is_ancestor_of(v): continue
		if v.get_viewport() != root: continue      # a helper's own pass (RockShade's, 60 m off up the beam): hidden, no rock cut the sunbeams any more, and films of 25 to 27 Dec show them burning white in front of the roof
		var b: AABB = v.global_transform * v.get_aabb(); var near := c.clamp(b.position, b.end)
		var n := 0
		if v is MeshInstance3D and v.mesh != null: for k in v.mesh.get_surface_count(): n += (v.mesh.surface_get_array_index_len(k) if v.mesh is ArrayMesh else 0) / 3
		if v is MultiMeshInstance3D and v.multimesh != null and v.multimesh.mesh != null: n = v.multimesh.mesh.get_faces().size() / 3 * v.multimesh.instance_count
		if near.distance_to(c) > 30.0 or v.name == "SprayMesh": v.visible = false; out += n
		elif v.is_visible_in_tree(): tri[str(v.get_path()).right(70)] = n
	var top := tri.keys(); top.sort_custom(func(a, b): return tri[a] > tri[b]); var all := 0
	for k in top: all += tri[k]
	for q in root.find_children("*", "", true, false):      # the place's corals are drawn without nodes
		if q is ReefCell:
			var a := 0; var b := 0
			for k in q._rids.size():
				var mm: MultiMesh = q.draw_mm[k]; var bb: AABB = q.global_transform * mm.get_aabb(); var n: int = mm.mesh.get_faces().size() / 3 * mm.instance_count
				a += n
				if c.clamp(bb.position, bb.end).distance_to(c) <= 30.0: b += n
			printerr("  corals of %s: %d in %d heaps, %d within 30 m" % [q.name, a, q._rids.size(), b])
	printerr("  hidden %d triangles; kept %d: %s" % [out, all, top.slice(0, 14).map(func(k): return "%s %d" % [k, tri[k]])])
func _jump(gap: float) -> void:
	var pl = _heap(); var h0: float = g.clock.hours; var n := int(gap * 60.0); var her: Vector3 = g.girl.centre()
	for k in n:
		if k % 30 == 0: g.clock.set_hours(h0 + k / 60.0 * g.clock.hours_per_second); g.world_root.hours = g.clock.hours; g.world_root.apply(-1.0); pl._sun_t = 0.0; pl._to_sun = WaterOptics.refract_sun(WorldRoot.to_godot(g.world_root.state.sun.dir)); pl.heap.lit = pl.lit_at
		pl.heap.step(1.0 / 60.0, float(g.world_root.state.get("total", 1e4)), her, 0.0)
	skipped += gap; lens_new = true; if gap > 0.2: printerr("  jumped %.1f s to %.1f, hour %.2f" % [gap, g.clock.t + skipped, g.clock.hours])
var lens_new := false
func _skipped() -> float: return skipped
func _warm_s() -> float: return WARM
func _awake():                          # whoever is up, else the one with the most sun on its face, else the old one
	var H = _heap().heap; var best = null; var bv := -1.0
	for s in H.sharks:
		var v: float = 3.0 if s.state == H.LOOK else 2.0 if s.state == H.ROUND else 1.5 if s.state in [H.WAKE, H.SETTLE] else s.glare
		if v > bv + 0.01: bv = v; best = s
	return best
func _star(): return _awake()
func _star_pos() -> Vector3: var s = _awake(); return s.body.back(s.length * 0.12)
func _calm() -> Array:
	if "--near" in OS.get_cmdline_user_args(): return [["stay", 400.0], ["end"]]      # a film that starts beside the bed
	return [["mark", "in"], ["go", w(34.8, -20.6, -16.0), 0.4, 1.0], ["go", w(27.0, -19.9, -16.0), 0.3, 1.0], ["go", w(REST[0], REST[1], REST[2]), 0.18, 0.45], ["mark", "still"], ["stay", 400.0], ["end"]]
func _rushed() -> Array:
	return [["mark", "in"], ["go", w(PLACE.rush[0][0], PLACE.rush[0][1], PLACE.rush[0][2]), 2.0, 1.5], ["go", w(PLACE.rush[1][0], PLACE.rush[1][1], PLACE.rush[1][2]), 2.0, 1.0], ["mark", "still"], ["stay", 400.0], ["end"]]

func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "stay":
		var inp = Packet.new(); step_t += 1.0 / 60.0; _aim(inp, _star_pos(), 0.3); var H = _heap().heap; var s = _awake()
		if film == "":
			var up: bool = s.state in [H.WAKE, H.ROUND, H.LOOK] and s.t > 0.8 and s.t < 9.0
			_button("observe", up != bool(m.kit.want_up) and fmod(step_t, 0.5) < 0.2)
		if step_t > float(plan[i][1]): _button("observe", false); _next()
		return inp
	return super._pad(t)

func _row() -> Array:
	var h = _heap()
	for k in h.skins: if k.visible and rows.size() > 20: off = maxf(off, k.global_position.distance_to(k.a.body.pos))
	return [h.heap.sharks.map(func(s): return s.state), h.heap.sharks.map(func(s): return snappedf(s.body.pos.distance_to(g.girl.centre()), 0.1)), h.heap.sharks.map(func(s): return snappedf(s.glare, 0.01))]

## Until her own light body is in the game (thread "Get the girl swimming in the game") a film shows her as the key picture's posed form: she only hangs in the water here, turns to whoever is up and breathes.
var _she: MeshInstance3D; var _yaw := INF; var _age := 0.0
func _stand_in() -> void:
	var key = load("res://tools/blockout/place_keyframe.gd").new(); _she = MeshInstance3D.new(); _she.mesh = key._raw("res://assets/world/canyons/girl_meet.raw"); _she.material_override = key._paint(); g.add_child(_she); key.free()
	var whole := _she.mesh; var st := SurfaceTool.new(); st.create_from(whole, 0)      # her 567,000 triangles were a quarter of each picture's work
	for n in [130000, 24000]:
		var arr: Array = whole.surface_get_arrays(0); arr[Mesh.ARRAY_INDEX] = st.generate_lod(1.0, n * 3); var low := ArrayMesh.new(); low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); printerr("  her stand-in: %d triangles" % (low.surface_get_array_index_len(0) / 3))
		if n > 50000: _she.mesh = low; _she.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else: var sh := MeshInstance3D.new(); sh.mesh = low; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _she.add_child(sh)
func _hang(d: float, her: Vector3, to: Vector3) -> void:
	g.girl.visible = false; _age += d; var f := to - her; var want := atan2(-f.x, -f.z); if _yaw == INF: _yaw = want
	_yaw += clampf(wrapf(want - _yaw, -PI, PI) * 0.6, -0.35, 0.35) * d
	var up := Vector3(0.1499, 0.8663, -0.4765).normalized(); var front := Vector3(0.7033, -0.4322, -0.5644).normalized(); var z := front; var x := up.cross(z).normalized(); var pose := Basis(x, z.cross(x), z)      # as she hangs in world_dress/keyframes/first_cave.json, in the level's directions
	var turn := Basis(Vector3.UP, _yaw - atan2(-front.x, -front.z)); var sway := Basis(Vector3(cos(_yaw), 0, -sin(_yaw)), 0.05 * sin(_age * 0.8)) * Basis(Vector3(sin(_yaw), 0, cos(_yaw)), 0.04 * sin(_age * 0.53))
	_she.global_transform = Transform3D(sway * turn * pose, her + Vector3.UP * 0.04 * sin(_age * 1.1))

var _view := "door"
func _shot(d: float) -> void:
	var first := lens == null; var her: Vector3 = g.girl.centre(); var s = _awake(); var p: Vector3 = s.body.back(s.length * 0.3)
	if first:
		lens = g.cam; g.mounts.set_mount("camera", false); root.use_taa = true      # the player's own camera, taken over: all light and water hang on it
		_stand_in()
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
		for v in ["door", "bed", "face", "alone", "rest", "roof", "her", "meet"]: if v in OS.get_cmdline_user_args(): _view = v
	var u := OS.get_cmdline_user_args(); var all := u[u.find("--views") + 1].split(",") if "--views" in u else PackedStringArray()      # --views door,face,...: one for each cut
	for k in mini(all.size(), cut.size()):
		if g.clock.t + skipped > cut[k][1]: continue
		if _view != all[k]: _view = all[k]; lens_new = true
		break
	var want := w(31.0, -20.8, -18.45); var at := w(22.5, -20.1, -16.7).lerp(p, 0.3); lens.fov = 59.0
	if _view == "bed": want = w(28.4, -23.1, -18.4); at = w(25.2, -20.6, -19.1).lerp(p, 0.5); lens.fov = 50.0
	if _view == "face": var n: Vector3 = s.body.pos; var f: Vector3 = s.body.fwd(); want = n + f * 1.5 + f.cross(Vector3.UP) * 0.9 + Vector3.UP * 0.35; at = s.body.back(0.35); lens.fov = 45.0
	if _view == "alone": want = w(28.2, -19.7, -18.85); at = w(25.4, -18.4, -19.35).lerp(p, 0.6); lens.fov = 45.0      # low over the sand, at the last one left in the bed
	if _view == "roof": want = w(21.0, -21.2, -11.2); at = w(18.6, -19.2, -10.4); lens.fov = 50.0      # the small fish under the roof
	if _view == "rest": want = w(25.3, -19.3, -18.1); at = w(23.9, -22.3, -19.3); lens.fov = 50.0      # the bed in the shade
	if _view == "meet": want = w(32.3, -20.6, -18.4); at = her.lerp(s.body.back(0.4), 0.45); lens.fov = 42.0      # at her height, from where it is heading: her face, and the one she looks at
	if _view == "her": var side := (p - her); side.y = 0.0; side = side.normalized(); want = her - side * 1.5 + side.cross(Vector3.UP) * 1.3 + Vector3.UP * 0.35; at = her.lerp(p, 0.55); lens.fov = 58.0      # past her shoulder at whoever is up
	g.world_root.set_fov(lens.fov); _hang(d, her, p)
	_lp = want if first or lens_new else _lp.lerp(want, 1.0 - exp(-0.9 * d)); _la = at if first or lens_new else _la.lerp(at, 1.0 - exp(-0.8 * d)); lens.look_at_from_position(_lp, _la, Vector3.UP); lens_new = false

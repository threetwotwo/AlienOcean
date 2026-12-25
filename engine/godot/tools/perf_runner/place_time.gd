## Place time 0.1.0 (60 fps thread, 25 Dec 2026): what a frame costs in a place built from a record (KitPlay: the calm garden), as the game draws it. She is held at each view, the
## game stands still, vsync off; then parts are left out in turn, each between two untouched readings. Run by mac_session.sh (step garden_level) or
##   godot --path . --script res://tools/perf_runner/place_time.gd -- --record <profile.json> --views views.json --out DIR [--secs 4] [--questions "mirror,corals"] [--windowed] [--count]
## views.json: [[name, [x, y, z], [look x, y, z]], ...] in the record's frame (x east, y north, z up from the sea). Env AO_UNCAPPED=1, AO_PRESET. Writes DIR/place_time.json and a picture a view.
extends SceneTree

var a := {"--record": "", "--views": "", "--out": "/tmp/place_time", "--secs": "4", "--questions": ""}
var m: KitPlay; var g: GameRoot; var at_ := Vector3.ZERO; var to_ := Vector3.FORWARD
var rows := []; var count := "--count" in OS.get_cmdline_user_args()      # triangles only, for a slow machine: a few frames a question and no times

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size(): if a.has(u[k]) and k + 1 < u.size(): a[u[k]] = u[k + 1]
	DirAccess.make_dir_recursive_absolute(a["--out"]); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	if not "--windowed" in u and OS.get_environment("AO_WINDOWED") != "1": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g
	_run.call_deferred()

func _v(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _aim() -> void:
	var d := to_ - at_; g.cam.yaw = atan2(-d.x, -d.z); g.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _wait(s: float, frames := 10) -> void:
	var t := Time.get_ticks_usec() + int(s * 1e6); var n := 0
	if count: t = 0; frames = mini(frames, 16 if frames >= 20 else 2)
	while Time.get_ticks_usec() < t or n < frames: _aim(); await process_frame; n += 1

## The mean of a stretch, ms; `ab`: the frames with the water's mirror and those without, apart (it is drawn every second frame)
func _clock(secs: float) -> Dictionary:
	if count: _aim(); await process_frame; return {"mean_ms": 0.0, "ab": [0.0, 0.0], "p95_ms": 0.0, "frames": 1}
	var ms := []; var prev := Time.get_ticks_usec(); var end := prev + int(secs * 1e6); var s := [0.0, 0.0]
	while Time.get_ticks_usec() < end or ms.size() < 6 or ms.size() % 2 == 1:
		_aim(); await process_frame
		var now := Time.get_ticks_usec(); ms.append((now - prev) / 1000.0); prev = now; s[ms.size() % 2] += ms[-1]
	var so := ms.duplicate(); so.sort(); var h := ms.size() / 2.0
	return {"mean_ms": (s[0] + s[1]) / ms.size(), "ab": [maxf(s[0], s[1]) / h, minf(s[0], s[1]) / h], "p95_ms": so[int(ms.size() * 0.95)], "frames": ms.size()}

func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	m.ui.visible = false
	if not "--windowed" in OS.get_cmdline_user_args() and OS.get_environment("AO_WINDOWED") != "1":
		await _wait(8.0)
		if DisplayServer.window_get_size().x < DisplayServer.screen_get_usable_rect().size.x: print("PLACE NOT_FULLSCREEN ", DisplayServer.window_get_size()); quit(4); return
	var w := g.world_root; var place: ScenePlace = null
	for q in root.find_children("*", "Node3D", true, false): if q is ScenePlace: place = q
	var fx := func(what: Object, key: String, off, on) -> Array: return [what.set.bind(key, off), what.set.bind(key, on)]
	var ask := {"mirror": [func(): SeaMirror.SHOW = false, func(): SeaMirror.SHOW = true], "god_rays": fx.call(w, "god_rays", false, true), "sun_shadows": fx.call(w.light, "shadow_enabled", false, true),
		"deep_net": [func(): CausticsMap.DEEP = false, func(): CausticsMap.DEEP = true], "sea": [g.mounts.set_mount.bind("sea", false), g.mounts.set_mount.bind("sea", true)]}
	if place: ask["corals"] = [_corals.bind(place.cell, false), _corals.bind(place.cell, true)]; ask["soft_corals"] = fx.call(place.soft, "visible", false, true)
	if place:
		var stones := place.get_children().filter(func(q): return q is MeshInstance3D and not String(q.name).begins_with("Sand") and q.get_class() == "MeshInstance3D"); var sand := place.get_children().filter(func(q): return String(q.name).begins_with("Sand"))
		for p in [["stones", stones], ["sand", sand], ["polyps", place.find_children("Polyps", "", true, false)]]: if not p[1].is_empty(): ask[p[0]] = [_show.bind(p[1], false), _show.bind(p[1], true)]
	var share := root.scaling_3d_scale; ask["a quarter of the pixels"] = fx.call(root, "scaling_3d_scale", share * 0.5, share)
	var names: Array = [] if a["--questions"] == "none" else a["--questions"].split(",") if a["--questions"] != "" else ask.keys()
	var secs := float(a["--secs"])
	for view in JSON.parse_string(FileAccess.get_file_as_string(a["--views"])):
		at_ = _v(view[1]); to_ = _v(view[2]); g.clock.paused = false
		var b = g.girl.body; b.global_position = at_; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		_aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw; g.cam.core = g.cam.core.get_script().new()
		await _wait(6.0 if secs >= 1.0 else 1.0, 20)      # the maps round her are drawn anew, the light settles, the programs are built
		var run := await _clock(secs)      # the game running
		g.clock.paused = true; await _wait(1.0); var base := await _clock(secs)
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg(a["--out"].path_join(view[0] + ".jpg"), 0.92)
		var R := RenderingServer; var tris := R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var row := {"view": view[0], "running": run, "still": base, "triangles": tris, "eye": _eye(), "size": str(root.get_visible_rect().size), "scale": share, "parts": []}; rows.append(row)
		print("PLACE %-8s running %.1f ms (95 of 100 under %.1f), standing still %.1f, %d thousand triangles (the eye's own + its sun shadows: %s), %s at %.2f" % [view[0], run.mean_ms, run.p95_ms, base.mean_ms, tris / 1000, row.eye, row.size, share])
		for n: String in names:
			ask[n][0].call(); await _wait(2.0 if secs >= 1.0 else 0.1, 4); var off := await _clock(secs * 0.5); var left := R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); var eye := _eye()
			ask[n][1].call(); await _wait(2.0 if secs >= 1.0 else 0.1, 4); var again := await _clock(secs * 0.5)
			var saves: float = (base.mean_ms + again.mean_ms) * 0.5 - off.mean_ms; row.parts.append({"part": n, "saves_ms": saves, "off": off, "again": again, "triangles_left": left, "eye_left": eye})
			print("PLACE %-8s without %-24s saves %+.1f ms (untouched %.1f and %.1f; %d thousand triangles left, the eye's %s)" % [view[0], n, saves, base.mean_ms, again.mean_ms, left / 1000, row.parts[-1].eye_left]); base = again
			_save()
		_save()
	print("PLACE done"); quit()

## A ReefCell draws through the RenderingServer, so its node's `visible` changes nothing: what it draws is put on no layer at all (no camera and no shadow map sees it), and back
func _corals(c: ReefCell, on: bool) -> void:
	for i in c._rids.size():
		if not on:      # (first, and on lines of its own: an `else` under `if on: if ...` belongs to the inner one, and this did nothing until 25 Dec)
			for q: RID in [c._rids[i], c._mi_rids[i], c._ma_rids[i]] + c._sh_rids.slice(i * ReefCell.BANDS, (i + 1) * ReefCell.BANDS):
				if q.is_valid(): RenderingServer.instance_set_layer_mask(q, 0)
		elif c._rids[i].is_valid(): c._layers(i)

func _show(what: Array, on: bool) -> void:
	for q in what: q.visible = on

## Thousands of triangles in the eye's own picture, and in its sun shadows
func _eye() -> String:
	var R := RenderingServer; var id := root.get_viewport_rid(); var n := [0, 1].map(func(k): return R.viewport_get_render_info(id, k, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000); return "%d + %d" % n

func _save() -> void:
	var f := FileAccess.open(a["--out"].path_join("place_time.json"), FileAccess.WRITE); f.store_string(JSON.stringify(rows, " ")); f.close()

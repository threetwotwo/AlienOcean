## Perf runner 0.1.0 (perf runner thread, 28 Nov 2026): plays the test level by itself on a real GPU and measures it, so nobody
## has to fly around to find what is slow. Built on the test level's own setters (TestLevel: teleport, set_hour, set_sea_state,
## set_toggle, stats), never a second copy of them.
## For each station (a teleport + camera yaw/pitch + hour + sea state, from a JSON file): settle, then time every frame with
## vsync off (true cost, not the display cap): mean / p50 / p95 / p99 / worst frame ms, GPU and CPU render ms, draws, triangles,
## GameRoot phase ms, a screenshot, and image numbers (mean brightness, share of near-white pixels = the "white void" check).
## Then at each toggle station every switch is flipped, timed and flipped back: the ms each system costs in that view.
## Each flip is compared with the switch-unflipped frames measured right before AND right after it (ABA, --ab-rounds N
## repeats the AB pair): one base taken at the start drifts over the minutes of later flips (the girl settles, other
## systems warm up), which once billed the last switch in the list (bubbles) ~5 ms it never cost (bubbles thread, 28 Nov).
## Output: <out>/results.json + station PNGs; tools/perf_runner/summarize.py turns it into summary.md and report.html.
## Run (tools/perf_runner/run_perf.sh does all of it):
##   godot --path . --script res://tools/perf_runner/perf_runner.gd -- --out DIR [--stations res://...json] [--settle 1.5]
##         [--measure 3.0] [--toggle-measure 2.0] [--only name,name] [--no-toggles] [--fault slow] [--label NAME]
##         [--toggles name,name] [--ab-rounds 1] [--shots N --shot-gap S] [--school-t S]
## --school-t S (14 Dec): fixed school clock. At each station (after its teleport) every fish school starts again from its seed
##   and is stepped S seconds (FishSchool.restart), so the fish in view are the same in every run of a tree; without it the schools
##   run on frame time from game start and a late station sees them wherever the earlier stations' frame times put them.
## --scales 0.21,0.5 (23 Dec): at every station the frame is timed again at these 3D render scales, each between two runs at the preset's
##   own (ABA). Mesh detail stays as it is, so only the pixels change: what a frame costs when hardly any pixel is drawn is the
##   processor's work and the triangles, the rest is shading. Works on Metal, which gives no GPU times. Rows go to results.scales.
## --modes fsr2:0.42,fsr2:0.42:smaa,metalfx_temporal:0.42 (23 Dec; :smaa = Godot's edge smoothing after it): the frame again with other enlargers and picture sizes (TestLevel.upscaler's names), each
##   between two runs of the preset's own, with a picture of each (<station>_<name>_<size>.png). Mesh detail and TAA go with the mode, as in the
##   game. One this machine lacks is named and left out. Rows go to results.modes.
## --part-times 20 (23 Dec): at every station the 20 heaviest drawn parts (part_groups.gd) are hidden in turn and the frame timed, each between
##   two runs with everything shown (--ab-rounds). Finds the parts in the scene itself: the switch "lagoon_reef" hides only the old reef
##   terrain, never the grown corals, and nobody saw it. "all reef colonies" and "all of the dress" are timed as wholes too.
## --details 2,4 (23 Dec): the frame at 2 and 4 times coarser mesh levels (mesh_lod_threshold), the same way. Rows go to results.parts.
## --part-coarser 12 (23 Dec): the 12 heaviest parts at 4 times coarser mesh levels, one at a time, the same way: is it the many small triangles that cost?
## --fault windowed: planted fault, the full-screen check demands twice the screen width; the runner must quit (code 4) within 10 s without measuring.
## --fault slow: planted fault, burns 40 ms of CPU per frame at the station "keyframe_view"; the summary must show it as the
## worst station (tests/run_perf_runner.sh checks it).
extends SceneTree

var out := ""
var stations_path := "res://tools/perf_runner/stations_test_level.json"
var settle_s := 1.5
var measure_s := 3.0
var toggle_measure_s := 2.0
var only: Array = []
var do_toggles := true
var only_toggles: Array = []
var ab_rounds := 1
var school_t := -1.0       # --school-t S: at each station every school restarts from its seed and is stepped S s (fixed school clock); < 0 = off
const PartGroups := preload("res://tools/perf_runner/part_groups.gd")
var census: Array = []   # --census a,b: at each station, the triangles and draws each switch's part takes (main view vs sun shadow)
var scales: Array = []
var modes: Array = []
var mode_frames := 60           # --mode-frames: frames drawn with an enlarger, after its time was taken, before its picture
var part_times := 0
var part_coarser := 0
var details: Array = []
var fault := ""
var run_label := ""
var shot_count := 1
var shot_gap := 0.5
var _burn_ms := 0.0
var lvl = null
var results := {}
var _size0 := Vector2i.ZERO

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var k: String = a[i]
		var v: String = a[i + 1] if i + 1 < a.size() else ""
		match k:
			"--out": out = v; i += 1
			"--stations": stations_path = v; i += 1
			"--settle": settle_s = float(v); i += 1
			"--measure": measure_s = float(v); i += 1
			"--toggle-measure": toggle_measure_s = float(v); i += 1
			"--only": only = Array(v.split(",")); i += 1
			"--fault": fault = v; i += 1
			"--label": run_label = v; i += 1
			"--shots": shot_count = int(v); i += 1
			"--shot-gap": shot_gap = float(v); i += 1
			"--no-toggles": do_toggles = false
			"--toggles": only_toggles = Array(v.split(",")); i += 1
			"--ab-rounds": ab_rounds = maxi(1, int(v)); i += 1
			"--census": census = Array(v.split(",")); i += 1
			"--scales": scales = Array(v.split(",", false)).map(func(x): return float(x)); i += 1
			"--modes": modes = Array(v.split(",", false)); i += 1
			"--mode-frames": mode_frames = int(v); i += 1
			"--part-times": part_times = int(v); i += 1
			"--part-coarser": part_coarser = int(v); i += 1
			"--details": details = Array(v.split(",", false)).map(func(x): return float(x)); i += 1
			"--school-t": school_t = float(v); i += 1
		i += 1
	if out == "":
		push_error("perf_runner: --out DIR is required"); quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Pin the window: a window the OS or a person enlarges mid-run (seen 28 Nov: 960x540 -> 2704x1696 halfway through a
	# benchmark) changes the pixel count and makes every later number meaningless. Each station also records its size.
	# (only for an explicit --resolution window: the test level goes full screen by default, and a locked window can't)
	if _want_window():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, true)
	Engine.max_fps = 0
	OS.set_environment("AO_UNCAPPED", "1")   # the graphics preset's frame cap stays off: we measure the true cost
	var main = load("res://scenes/test_level.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main)

## a window was asked for: Godot strips its own flags (--windowed, --resolution) from OS.get_cmdline_args(), so the old test
## never saw them and every windowed run quit at the full-screen guard. A window is asked for with the user arg --windowed
## (run_perf.sh passes it for window profiles) or AO_WINDOWED=1, as the test level reads it.
static func _want_window() -> bool:
	return "--windowed" in OS.get_cmdline_user_args() or OS.get_environment("AO_WINDOWED") == "1"

func _process(_delta: float) -> bool:
	if _burn_ms > 0.0:
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < int(_burn_ms * 1000.0): pass
	return false

func _run(main) -> void:
	var waited := 0
	while lvl == null or not lvl.ready_done:
		await process_frame
		if main.get_child_count() > 0: lvl = main.get_child(0)
		waited += 1
		# fail fast (29 Nov: a script parse error left the level without its script and this loop waited until the 2 h job
		# limit): a level whose script did not compile never gets ready_done
		if waited > 30 and (lvl == null or lvl.get_script() == null or not "ready_done" in lvl):
			push_error("PERF: the test level's scripts did not compile (see the parse errors above; a new class_name needs --import)")
			quit(3); return
	await process_frame
	for c in main.get_children():          # hide the debug panel's HUD: it is not part of what Gary's view costs
		if c != lvl and c is CanvasItem: c.visible = false
		elif c != lvl and c.has_method("set_open"): c.set_open(false); _hide_canvas(c)
	# full-screen guard (Gary 28 Nov: no small windows): unless a window was asked for, wait up to 10 s for full screen at the
	# screen's width, else quit at once so a small window never lingers on his screen and no number is taken from it
	var want_window := _want_window()
	# planted fault "windowed": the check asks for twice the screen width, which no window can meet (macOS ignores a request
	# to leave full screen, so a real small window can't be forced from inside)
	var need_w: int = DisplayServer.screen_get_usable_rect().size.x * (2 if fault == "windowed" else 1)
	if not want_window:
		var tfs := Time.get_ticks_msec() + 40000
		while Time.get_ticks_msec() < tfs and not (DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN and DisplayServer.window_get_size().x >= need_w):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			for k in 15: await process_frame
		if not (DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN and DisplayServer.window_get_size().x >= need_w):
			push_error("perf_runner: NOT FULL SCREEN (window %s, screen %s): quitting without measuring" % [DisplayServer.window_get_size(), DisplayServer.screen_get_size()])
			print("PERF NOT_FULLSCREEN")
			quit(4); return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_size0 = root.size
	var f := FileAccess.open(stations_path, FileAccess.READ)
	if f == null: push_error("perf_runner: cannot read " + stations_path); quit(2); return
	var cfg: Dictionary = JSON.parse_string(f.get_as_text())
	var base_state: Dictionary = lvl.get_state()
	results = {
		"tool": "perf_runner 0.1.0", "utc": Time.get_datetime_string_from_system(true), "stations_file": stations_path,
		"version": IssueReport._version(),
		"machine": {"os": OS.get_name(), "cpu": OS.get_processor_name(), "gpu": RenderingServer.get_video_adapter_name(),
			"driver": RenderingServer.get_video_adapter_api_version(), "godot": Engine.get_version_info().string},
		"window": [root.size.x, root.size.y], "render_size": [root.content_scale_size.x, root.content_scale_size.y] if root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT else [root.size.x, root.size.y], "render_scale": root.scaling_3d_scale, "fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN, "screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y], "vsync": "off", "settle_s": settle_s, "measure_s": measure_s, "school_t": school_t,
		"fault": fault, "label": run_label, "base_state": base_state, "missing_assets": lvl.missing_assets,
		"stations": [], "toggles": [], "scales": [], "modes": [], "parts": [],
	}
	var by_name := {}
	for st in cfg.stations:
		if not only.is_empty() and not st.name in only: continue
		lvl.apply_state(base_state)
		var r := await _station(st, true)
		if not census.is_empty(): r["census"] = await _census(st)
		results.stations.append(r); by_name[st.name] = st
		print("PERF %-24s mean %6.1f ms  p95 %6.1f  worst %6.1f  gpu %5.1f  tris %8d  draws %4d  white %.2f" % [st.name, r.mean_ms, r.p95_ms, r.worst_ms, r.gpu_ms, r.triangles, r.draw_calls, r.image.white_frac])
		var pk: Array = r.gpu_passes.keys()
		for j in mini(pk.size(), 12): print("PASS %-24s %-48s %6.2f ms" % [st.name, pk[j], r.gpu_passes[pk[j]]])
		_save()
		if not scales.is_empty(): await _scale_sweep(st, r)
		if not modes.is_empty(): await _mode_sweep(st)
		if part_times > 0 or part_coarser > 0 or not details.is_empty(): await _part_times(st)
	if do_toggles:
		var skip: Array = cfg.get("skip_toggles", [])
		for sn in cfg.get("toggle_stations", []):
			if not by_name.has(sn): continue
			lvl.apply_state(base_state)
			var base := await _station(by_name[sn], false, toggle_measure_s)
			for t in lvl.toggle_names():
				if t in skip: continue
				if not only_toggles.is_empty() and not t in only_toggles: continue
				var was: bool = lvl.get_toggle(t)
				var bases := [base]; var flips := []
				for k in ab_rounds:
					lvl.set_toggle(t, not was)
					flips.append(await _station(by_name[sn], false, toggle_measure_s, false))
					lvl.set_toggle(t, was)
					bases.append(await _station(by_name[sn], false, toggle_measure_s, false))
				base = bases[bases.size() - 1]          # the next switch's "before"
				var b := _mean_rows(bases); var r := _mean_rows(flips)
				var row := {"station": sn, "toggle": t, "default_on": was, "flipped_to": not was, "ab_rounds": ab_rounds,
					"base_mean_ms": b.mean_ms, "flipped_mean_ms": r.mean_ms, "base_gpu_ms": b.gpu_ms, "flipped_gpu_ms": r.gpu_ms,
					"base_spread_ms": b.spread_ms, "flipped_spread_ms": r.spread_ms, "base_slow_fast": [b.slow_ms, b.fast_ms], "flipped_slow_fast": [r.slow_ms, r.fast_ms],
					"cost_ms": (b.mean_ms - r.mean_ms) if was else (r.mean_ms - b.mean_ms),
					"gpu_cost_ms": (b.gpu_ms - r.gpu_ms) if was else (r.gpu_ms - b.gpu_ms),
					"base_p95_ms": b.p95_ms, "flipped_p95_ms": r.p95_ms, "flipped_worst_ms": r.worst_ms}
				# per render step: what the switch costs in each (GPU timestamps, Vulkan runs only): + = it costs that much
				var pd := {}
				var pb := _mean_passes(bases); var pf := _mean_passes(flips)
				for k in pb.keys() + pf.keys():
					var dv: float = (pb.get(k, 0.0) - pf.get(k, 0.0)) if was else (pf.get(k, 0.0) - pb.get(k, 0.0))
					if absf(dv) >= 0.05: pd[k] = snappedf(dv, 0.01)
				row["pass_cost_ms"] = pd
				results.toggles.append(row)
				print("TOGGLE %-20s %-9s %s: %6.1f -> %6.1f ms (cost %+.1f ms, gpu %+.1f; base spread %.1f) slow/fast frames %.0f/%.0f -> %.0f/%.0f" % [sn, t, "off" if was else "on", b.mean_ms, r.mean_ms, row.cost_ms, row.gpu_cost_ms, b.spread_ms, b.slow_ms, b.fast_ms, r.slow_ms, r.fast_ms])
				_save()
	lvl.apply_state(base_state)
	results["finished_utc"] = Time.get_datetime_string_from_system(true)
	_save()
	print("PERF done -> " + out)
	quit(0)

## --scales: the station again at other 3D render scales, mesh detail held, each between two runs at the preset's own scale
func _scale_sweep(st: Dictionary, first: Dictionary) -> void:
	var own: float = root.scaling_3d_scale; var before := first
	for sc: float in scales:
		root.scaling_3d_scale = sc
		var r := await _station(st, false, toggle_measure_s, false)
		root.scaling_3d_scale = own
		var after := await _station(st, false, toggle_measure_s, false)
		var b := _mean_rows([before, after])
		results.scales.append({"station": st.name, "own_scale": own, "scale": sc, "own_ms": b.mean_ms, "ms": r.mean_ms, "own_spread_ms": b.spread_ms,
			"cpu_render_ms": r.cpu_render_ms, "gpu_ms": r.gpu_ms, "main_tris": r.geometry.main_tris, "p95_ms": r.p95_ms})
		print("SCALE %-20s %.2f: %6.1f ms, at %.2f: %6.1f ms (spread %.1f)" % [st.name, own, b.mean_ms, sc, r.mean_ms, b.spread_ms])
		before = after; _save()

## --modes: the station again with other enlargers and sizes
func _mode_sweep(st: Dictionary) -> void:
	var own := [root.scaling_3d_mode, root.scaling_3d_scale, root.use_taa, root.screen_space_aa]; lvl.set_toggle("game_steps", false)      # the game stands still, so every picture is of the same moment and lies dot for dot on the next (moving pictures: tools/clean_film.sh)
	var before := await _station(st, false, toggle_measure_s, false); for k in mode_frames: _aim(lvl.game.cam, st); await process_frame
	root.get_texture().get_image().save_png(out.path_join("%s_today.png" % st.name))
	var put := func(m: int, sc: float, taa: bool, edges: int) -> void: root.scaling_3d_mode = m; root.scaling_3d_scale = sc; root.use_taa = taa; root.screen_space_aa = edges as Viewport.ScreenSpaceAA; lvl.mesh_detail()
	for md: String in modes:
		var smaa := md.get_slice(":", 2) == "smaa"; var sc := float(md.get_slice(":", 1)); var m := TestLevel.upscaler_of(md.get_slice(":", 0)); var what := md.get_slice(":", 0) + ("_smaa" if smaa else "")
		if m < 0: print("MODE %-20s %s: not on this machine" % [st.name, what]); results.modes.append({"station": st.name, "mode": what, "scale": sc, "missing": true}); continue
		put.call(m, sc, TestLevel.needs_taa(m), Viewport.SCREEN_SPACE_AA_SMAA if smaa else own[3]); var r := await _station(st, false, toggle_measure_s, false)
		for k in mode_frames: _aim(lvl.game.cam, st); await process_frame      # FSR 2 builds its edges over about 45 frames: the picture is taken when they are whole
		root.get_texture().get_image().save_png(out.path_join("%s_%s_%.2f.png" % [st.name, what, sc]))
		put.callv(own); var after := await _station(st, false, toggle_measure_s, false); var b := _mean_rows([before, after])
		results.modes.append({"station": st.name, "mode": what, "scale": sc, "own_ms": b.mean_ms, "ms": r.mean_ms, "own_spread_ms": b.spread_ms, "p95_ms": r.p95_ms, "gpu_ms": r.gpu_ms, "eye": var_to_str(root.get_camera_3d().global_position), "passes": r.get("gpu_passes", {}), "main_tris": r.geometry.main_tris})
		print("MODE %-20s %s %.2f: %6.1f ms, today's %6.1f ms (spread %.1f)" % [st.name, what, sc, r.mean_ms, b.mean_ms, b.spread_ms])
		before = after; _save()
	lvl.set_toggle("game_steps", true)

## --part-times, --part-coarser and --details: [name, set it, undo it] one after another, each timed between two runs of the untouched view
func _part_times(st: Dictionary) -> void:
	var tests := []; var own: float = root.mesh_lod_threshold
	for d: float in details: tests.append(["mesh levels %.0f times coarser" % d, func(): root.mesh_lod_threshold = own * d, func(): root.mesh_lod_threshold = own])
	if part_times > 0 or part_coarser > 0:
		var gs := PartGroups.collect(root); var heavy := gs.keys()
		heavy.sort_custom(func(a, b): return PartGroups.weight[a] > PartGroups.weight[b])
		var whole := {"all reef colonies": [], "all of the dress": []}
		for g: String in heavy:
			if g.begins_with("reef "): whole["all reef colonies"].append_array(gs[g])
			elif g.begins_with("dress ") or g.begins_with("rock heads"): whole["all of the dress"].append_array(gs[g])
		for g in heavy.slice(0, part_coarser): tests.append([g + ", levels 4 times coarser", PartGroups.coarser.bind(gs[g], 4.0), PartGroups.coarser.bind(gs[g], 1.0)])
		if part_times > 0:
			for w in whole: gs[w] = whole[w]
			for g in whole.keys() + heavy.slice(0, part_times): tests.append([g, PartGroups.show.bind(gs[g], false), PartGroups.show.bind(gs[g], true)])
	var before := await _station(st, false, toggle_measure_s, false)
	for t in tests:
		var bases := [before]; var offs := []
		for k in ab_rounds:
			t[1].call(); offs.append(await _station(st, false, toggle_measure_s, false))
			t[2].call(); bases.append(await _station(st, false, toggle_measure_s, false))
		var b := _mean_rows(bases); var o := _mean_rows(offs); before = bases[-1]
		var g0: Dictionary = before.geometry; var g1: Dictionary = offs[-1].geometry
		results.parts.append({"station": st.name, "part": t[0], "base_ms": b.mean_ms, "without_ms": o.mean_ms, "cost_ms": b.mean_ms - o.mean_ms, "base_spread_ms": b.spread_ms, "spread_ms": o.spread_ms,
			"main_tris": g0.main_tris - g1.main_tris, "shadow_tris": g0.shadow_tris - g1.shadow_tris, "main_draws": g0.main_draws - g1.main_draws})
		print("PART %-16s %-44s %6.1f -> %6.1f ms (cost %+.1f, spread %.1f), %d k triangles" % [st.name, t[0], b.mean_ms, o.mean_ms, b.mean_ms - o.mean_ms, b.spread_ms, (g0.main_tris - g1.main_tris) / 1000])
		_save()

func _hide_canvas(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasItem: c.visible = false
		_hide_canvas(c)

func _save() -> void:
	var f := FileAccess.open(out.path_join("results.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(results, "  "))
	f.close()

## The mean of several timed runs of one view, and how far apart their means are (max - min: the noise floor of a cost).
static func _mean_rows(rows: Array) -> Dictionary:
	var m := {"mean_ms": 0.0, "gpu_ms": 0.0, "p95_ms": 0.0, "worst_ms": 0.0, "slow_ms": 0.0, "fast_ms": 0.0}
	var lo := INF; var hi := -INF
	for r in rows:
		for k in m: m[k] += float(r[k]) / rows.size()
		lo = minf(lo, r.mean_ms); hi = maxf(hi, r.mean_ms)
	m["spread_ms"] = hi - lo
	return m

## What is drawn every second frame (the water's mirror, SeaMirror.EVERY 2) makes slow and fast frames take turns, which the eye sees as stutter and
## a mean hides: the medians of the odd and of the even frames, the larger as slow_ms, the other as fast_ms (equal when nothing takes turns).
static func _two_beat(ms: Array) -> Dictionary:
	var ab := [[], []]
	for i in ms.size(): ab[i % 2].append(ms[i])
	var med := func(a: Array) -> float: a.sort(); return a[a.size() / 2] if not a.is_empty() else 0.0
	var x: float = med.call(ab[0]); var y: float = med.call(ab[1])
	return {"slow_ms": maxf(x, y), "fast_ms": minf(x, y)}

## the mean per-pass GPU ms over several timed runs (empty without GPU timestamps)
static func _mean_passes(rows: Array) -> Dictionary:
	var m := {}
	for r in rows:
		for k in r.get("gpu_passes", {}): m[k] = m.get(k, 0.0) + float(r.gpu_passes[k]) / rows.size()
	return m

## Go to a station, settle, time frames for `secs`, optionally save a screenshot. retp=false keeps the girl where she is
## (toggle runs at the same station) and only re-applies the camera angles.
func _station(st: Dictionary, shot: bool, secs := -1.0, retp := true) -> Dictionary:
	if secs < 0.0: secs = measure_s
	lvl.set_sea_state(st.get("sea", "lagoon"))
	for t in st.get("toggles", {}): lvl.set_toggle(t, bool(st.toggles[t]))   # optional per-station switches, e.g. {"sea": false}
	lvl.game.world_root.sky_overcast = float(st.get("overcast", 0.0))   # cloud cover 0..1 (sky condition sets)
	lvl.set_hour(float(st.get("hour", 12.0)))
	if retp: lvl.teleport(_tp_index(st))
	if retp and school_t >= 0.0:
		# fixed school clock: every school starts again from its seed and is stepped school_t s, so a station sees the same
		# fish wherever the run's earlier stations left them (FishSchool.restart; on wall-clock frame time a late station's
		# fish triangles moved ~10 % between two runs of one tree, 14 Dec)
		for sn in lvl.game.school_nodes: sn.restart(school_t)
	_burn_ms = 40.0 if (fault == "slow" and st.name == "keyframe_view") else 0.0
	var cam = lvl.game.cam
	var settle := settle_s if retp else minf(settle_s, 1.0)
	var t_end := Time.get_ticks_usec() + int(settle * 1e6)
	var n := 0
	while Time.get_ticks_usec() < t_end or n < 10:
		_aim(cam, st); await process_frame; n += 1
	if retp: _standin_lights()   # after the settle: the girl and the camera are where the shot sees them
	var ms := PackedFloat32Array(); var gpu := 0.0; var cpu := 0.0
	var phase := {}; var tick := 0.0
	var vp := root.get_viewport_rid()
	var passes := {}; var pass_frames := 0; var last_pf := -1
	var rd := RenderingServer.get_rendering_device()
	var prev := Time.get_ticks_usec()
	t_end = prev + int(secs * 1e6)
	while Time.get_ticks_usec() < t_end or ms.size() < 20:
		_aim(cam, st)
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - prev) / 1000.0); prev = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		tick += float(lvl.game.stats.tick_ms)
		if rd != null and rd.get_captured_timestamps_count() > 1 and rd.get_captured_timestamps_frame() != last_pf:
			last_pf = rd.get_captured_timestamps_frame(); pass_frames += 1
			_add_passes(rd, passes)
		for k in lvl.game.stats.phase_ms: phase[k] = phase.get(k, 0.0) + float(lvl.game.stats.phase_ms[k])
	var N := float(ms.size())
	var s := ms.duplicate(); s.sort()
	var sum := 0.0
	for x in ms: sum += x
	var P := Performance
	var r := {
		"name": st.name, "station": st, "frames": ms.size(), "mean_ms": sum / N, "fps": 1000.0 * N / sum,
		"p50_ms": s[int(N * 0.5)], "p95_ms": s[mini(int(N * 0.95), s.size() - 1)], "p99_ms": s[mini(int(N * 0.99), s.size() - 1)],
		"worst_ms": s[s.size() - 1], "gpu_ms": gpu / N, "cpu_render_ms": cpu / N, "tick_ms": tick / N,
		"phase_ms": {}, "draw_calls": int(P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"triangles": int(P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), "objects": int(P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"geometry": _geometry(vp),
		"video_mem_mb": P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1048576.0, "where": lvl.where(), "frame_ms": Array(ms),
		"image": {"white_frac": 0.0, "mean_luma": 0.0}, "shot": "", "viewport": [root.size.x, root.size.y],
		"resized": root.size != _size0,
	}
	r.merge(_two_beat(ms))
	for k in phase: r.phase_ms[k] = phase[k] / N
	# per-pass GPU ms (Godot's own render timestamps; needs --gpu-profile, and a driver with GPU timestamps: Vulkan, which on a
	# Mac is MoltenVK; Godot's native Metal driver returns zeros, so there this stays empty and gpu_ms reads 0)
	r["gpu_passes"] = {}
	r["gpu_pass_frames"] = pass_frames
	if pass_frames > 0:
		var keys := passes.keys()
		keys.sort_custom(func(x, y): return passes[x] > passes[y])
		for k in keys: r.gpu_passes[k] = snappedf(passes[k] / pass_frames, 0.001)
	if shot:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		r.shot = st.name + ".png"
		img.save_png(out.path_join(r.shot))
		var th := img.duplicate() as Image           # small JPEG for the phone page (report.html embeds these)
		th.resize(640, int(640.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
		th.save_jpg(out.path_join(st.name + "_thumb.jpg"), 0.8)
		for k in range(1, shot_count):            # --shots N: more frames of the same view, --shot-gap s apart (flicker checks)
			var tg := Time.get_ticks_usec() + int(shot_gap * 1e6)
			while Time.get_ticks_usec() < tg:
				_aim(cam, st); await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%s_f%d.png" % [st.name, k + 1]))
		r.image = _image_numbers(img)
	return r

## Triangles and draw calls this frame, split as the 0.10.0 milestone counts them (docs/MILESTONES.md: cloud stand-ins
## <= 1.5 M main triangles, 0.75 M sun shadow triangles, 600 draws): main = the camera's passes (opaque, depth pre-pass,
## transparent), shadow = every shadow map pass. Deterministic on any driver, so the cloud can gate on them.
static func _geometry(vp: RID) -> Dictionary:
	var R := RenderingServer
	return {"main_tris": R.viewport_get_render_info(vp, R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"shadow_tris": R.viewport_get_render_info(vp, R.VIEWPORT_RENDER_INFO_TYPE_SHADOW, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"main_draws": R.viewport_get_render_info(vp, R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"shadow_draws": R.viewport_get_render_info(vp, R.VIEWPORT_RENDER_INFO_TYPE_SHADOW, R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)}

## --census: the station's geometry with all on, then with each listed switch flipped on its own (4 frames each, the camera
## held): share[part] = what that part adds, per count. The name by_part = every drawn part instead of a switch.
func _census(st: Dictionary) -> Dictionary:
	var vp := root.get_viewport_rid()
	var cam = lvl.game.cam
	for k in 4:
		_aim(cam, st); await process_frame
	var all := _geometry(vp)
	var parts := {}
	if census.has("by_part"):   # every part the level draws, found from the scene itself (part_groups.gd): no switch list to keep up
		# the reef's detail and the far shadow maps settle over many frames after a move: wait until the count holds still, then
		# compare each part with the counts just before and just after it, so a slow change is not charged to the part
		var before := all
		for k in 60:
			_aim(cam, st); await process_frame
			var now := _geometry(vp)
			var same := now == before
			before = now
			if same and k > 12: break
		all = before
		var gs := PartGroups.collect(root)
		var drift := 0
		for g in gs:
			PartGroups.show(gs[g], false)
			for k in 3:
				_aim(cam, st); await process_frame
			var hid := _geometry(vp); var d := {}
			PartGroups.show(gs[g], true)
			for k in 3:
				_aim(cam, st); await process_frame
			var after := _geometry(vp)
			for key in all: d[key] = int((before[key] + after[key]) / 2) - hid[key]
			drift = maxi(drift, absi(after.shadow_tris - before.shadow_tris))
			parts[g] = d; before = after
		print("CENSUS by_part: the sun shadow count moved by at most %d triangles between two parts" % drift)
	for t in census:
		if t == "by_part": continue
		var was: bool = lvl.get_toggle(t)
		lvl.set_toggle(t, not was)
		for k in 4:
			_aim(cam, st); await process_frame
		var g := _geometry(vp)
		lvl.set_toggle(t, was)
		var d := {}
		for key in all: d[key] = (all[key] - g[key]) if was else (g[key] - all[key])
		parts[t] = d
	for k in 4:
		_aim(cam, st); await process_frame
	print("CENSUS %-24s all %s parts %s" % [st.name, JSON.stringify(all), JSON.stringify(parts)])
	return {"all": all, "parts": parts}

## One frame's captured render timestamps as ms per step (the gap to the next timestamp, as Godot's --gpu-profile print does;
## "<" / ">" markers only bracket nested steps and are skipped). Summed into acc; "_total" = first to last timestamp.
static func _add_passes(rd: RenderingDevice, acc: Dictionary) -> void:
	var n := rd.get_captured_timestamps_count()
	for i in n - 1:
		var nm := rd.get_captured_timestamp_name(i)
		if nm.begins_with("<") or nm.begins_with(">"): continue
		var dt := float(rd.get_captured_timestamp_gpu_time(i + 1) - rd.get_captured_timestamp_gpu_time(i)) / 1e6   # Godot's GPU timestamps are in ns (its own profile print divides by 1e6)
		acc[nm] = acc.get(nm, 0.0) + dt
	acc["_total"] = acc.get("_total", 0.0) + float(rd.get_captured_timestamp_gpu_time(n - 1) - rd.get_captured_timestamp_gpu_time(0)) / 1e6

## The station's teleport: "tp" = one of the level's own teleports, or "pos" = [x, metres below the surface, z] (Godot x z),
## added to the level's teleport list once so the move goes through TestLevel.teleport like every other.
func _tp_index(st: Dictionary) -> int:
	if st.has("tp_name"):   # by name (glob, e.g. "Reef 0 *: crest"): indexes shift when the reef (only drawn with the lagoon pieces) is missing
		for i in lvl.teleports.size():
			if str(lvl.teleports[i].name).match(str(st.tp_name)): return i
		push_error("perf_runner: no teleport named '%s' (reef teleports need AO_PIECES); using Start" % st.tp_name)
		return 0
	if st.has("back"):   # "back": metres the girl starts behind the teleport, along the station's view (a view clear of a rock face)
		var nmb := "perf: " + str(st.name)
		for i in lvl.teleports.size():
			if lvl.teleports[i].name == nmb: return i
		var src: Dictionary = lvl.teleports[int(st.get("tp", 0))]
		var yb := float(st.get("yaw", src.get("yaw", 0.0)))
		var fwd := Vector3(-sin(yb), 0.0, -cos(yb))
		lvl.teleports.append({"name": nmb, "feet": (src.feet as Vector3) - fwd * float(st.back), "yaw": yb, "swim": true})
		return lvl.teleports.size() - 1
	if not st.has("pos"): return int(st.get("tp", 0))
	var nm := "perf: " + str(st.name)
	for i in lvl.teleports.size():
		if lvl.teleports[i].name == nm: return i
	var surf: float = lvl.game.world_root.water.level
	lvl.teleports.append({"name": nm, "feet": Vector3(float(st.pos[0]), surf - float(st.pos[1]), float(st.pos[2])),
		"yaw": float(st.get("yaw", 0.0)), "swim": true})
	return lvl.teleports.size() - 1

var _shot0 := ""
func _aim(cam, st: Dictionary) -> void:
	if cam == null: return
	# a teleport station without its own yaw looks where the teleport faces (the reef's crest out over the drop, the wall)
	var y0: float = float(lvl.teleports[_tp_index(st)].get("yaw", 0.0)) if not st.has("yaw") else 0.0
	cam.yaw = float(st.get("yaw", y0)); cam.pitch = float(st.get("pitch", -0.1))
	# optional camera shot, e.g. "first_person" for close-ups (texture audit) and Snell's window looking up; a station without one
	# goes back to the run's first shot (a first_person station used to leave every later station in her head)
	if "shot" in cam:
		if _shot0 == "": _shot0 = String(cam.shot)
		cam.shot = String(st.get("shot", _shot0))

## Brightness numbers of a frame on a 160x90 copy: mean luma (0-1) and the share of pixels brighter than 0.92 with almost
## no colour (the white void Gary saw looking down in open water reads as a large share here).
static func _image_numbers(img: Image) -> Dictionary:
	var im := img.duplicate() as Image
	im.convert(Image.FORMAT_RGB8)
	im.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	var white := 0; var luma := 0.0
	for y in 90:
		for x in 160:
			var c := im.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			luma += l
			if l > 0.92 and maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) < 0.08: white += 1
	return {"white_frac": white / 14400.0, "mean_luma": luma / 14400.0}

## AO_STANDIN_LIGHTS=1: stand-ins for the night's own sources (Gary 29 Nov: night is lit by biolights and ship lights), so the
## night ambient can be judged against a lit source: a cyan bioluminescent glow on the seabed beside the girl and a warm ship's
## lamp 12 m above her. Placed fresh at each station.
var _lights: Array[OmniLight3D] = []
func _standin_lights() -> void:
	if OS.get_environment("AO_STANDIN_LIGHTS") != "1" or lvl.game.girl == null: return
	for l in _lights: l.queue_free()
	_lights.clear()
	var p: Vector3 = lvl.game.girl.global_position
	var c: Camera3D = root.get_viewport().get_camera_3d()
	var fwd: Vector3 = -c.global_transform.basis.z if c else Vector3.FORWARD
	var surf: float = lvl.game.world_root.water.level
	# the biolight: a glow 1.5 m past the girl along the view, near her height (a jelly or a glowing frond in the shot)
	var bio := OmniLight3D.new(); bio.light_color = Color(0.25, 0.95, 0.85); bio.light_intensity_lumens = 30.0 * _lk(); bio.omni_range = 6.0
	bio.position = p + Vector3(fwd.x, 0.0, fwd.z).normalized() * 1.5 + Vector3(0.6, -0.3, 0.0)
	# the ship's lamp: in air 6 m over the surface above her (a hull light shining down through the water)
	var ship := OmniLight3D.new(); ship.light_color = Color(1.0, 0.8, 0.55); ship.light_intensity_lumens = 3000.0 * _lk(); ship.omni_range = 40.0
	ship.position = Vector3(p.x - 2.0, surf + 6.0, p.z - 2.0); ship.shadow_enabled = true
	for l in [bio, ship]: lvl.game.add_child(l); _lights.append(l)
func _lk() -> float: return float(OS.get_environment("AO_STANDIN_K")) if OS.get_environment("AO_STANDIN_K") != "" else 1.0

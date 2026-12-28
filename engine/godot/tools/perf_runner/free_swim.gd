## Free swim 0.1.0 (60 fps thread, 5 Dec 2026): the Mac gate run for milestones 0.10.0 and 1.0.0 (docs/MILESTONES.md: Performance
## preset 1080p, mean <= 16.7 ms, p99 < 20 ms over a 10 min swim; Quality <= 33 ms; 0 GPU hangs; memory flat within 5 %).
## The girl swims for N minutes through the real input actions (Input.action_press, the same path a player's stick takes):
## forward held, the right stick turning her slowly (one full turn per --turn-s seconds, so she circles and stays in the
## lagoon), and the camera's pitch swept gently between the floor and the horizon. Every frame's time and her position go to
## JSON; memory once a second. Frame times are measured uncapped (true cost) unless --capped.
## Checks it writes into the JSON (and prints): frozen GPU windows (median under 9 ms and under half the run's median, the
## frozen_check.py rule), stuck (forward held but she moved under 1 m in 30 s), memory growth, and the gate verdict.
## A Metal "timeout waiting for fence" only shows in Godot's log: run_free_swim.sh greps it and marks the run INVALID.
## Planted fault --fault freeze (5 s of 2 ms frames after the warm-up) must FAIL as INVALID.
## Run: godot --path . --script res://tools/perf_runner/free_swim.gd -- --out DIR [--minutes 10] [--preset performance]
##        [--tp 1] [--turn-s 60] [--speed 0.8] [--warmup-s 20] [--capped] [--windowed]
extends SceneTree

const FROZEN_MS := 9.0
const GATE := {"performance": {"mean": 16.7, "p99": 20.0}, "quality": {"mean": 14.0, "p99": 16.7}}   # Quality: 60 fps with room (Gary 6 Dec, was 33.3 / 40)

var out := ""
var minutes := 10.0
var preset := "performance"
var tp := 1
var turn_s := 60.0
var speed := 0.8
var warmup_s := 20.0
var capped := false
var fault := ""
var lvl = null

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var v: String = a[i + 1] if i + 1 < a.size() else ""
		match a[i]:
			"--out": out = v; i += 1
			"--minutes": minutes = float(v); i += 1
			"--preset": preset = v; i += 1
			"--tp": tp = int(v); i += 1
			"--turn-s": turn_s = float(v); i += 1
			"--speed": speed = float(v); i += 1
			"--warmup-s": warmup_s = float(v); i += 1
			"--capped": capped = true
			"--fault": fault = v; i += 1
		i += 1
	if out == "": push_error("free_swim: --out DIR is required"); quit(2); return
	if not preset in GATE: push_error("free_swim: --preset performance|quality"); quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	OS.set_environment("AO_PRESET", preset)
	if not capped:
		OS.set_environment("AO_UNCAPPED", "1")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://scenes/test_level.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main)

## The stick deflection that asks the look filter for `rate` rad/s (inverts input_packet.shape_stick with the look table's
## deadzone and exponent), so the turn really goes through the player's stick path.
static func stick_for_rate(rate: float) -> float:
	const T := preload("res://core/m01_input/action_table.gd")
	var r := clampf(absf(rate) / T.LOOK_SPEED, 0.0, 1.0)
	if r <= 0.0: return 0.0
	return signf(rate) * (T.MOVE_DEADZONE + pow(r, 1.0 / T.LOOK_EXPONENT) * (1.0 - T.MOVE_DEADZONE))

func _hide_canvas(n: Node) -> void:
	if n is CanvasItem: (n as CanvasItem).visible = false
	for k in n.get_children(): _hide_canvas(k)

func _run(main) -> void:
	var waited := 0
	while lvl == null or not lvl.ready_done:
		await process_frame
		if main.get_child_count() > 0: lvl = main.get_child(0)
		waited += 1
		if waited > 30 and (lvl == null or lvl.get_script() == null or not "ready_done" in lvl):
			push_error("FREE_SWIM: the test level's scripts did not compile (a new class_name needs --import)")
			quit(3); return
	await process_frame
	for c in main.get_children():          # no debug HUD: it is not part of what the player's view costs
		if c != lvl and c.has_method("set_open"): c.set_open(false)
		if c != lvl: _hide_canvas(c)
	# full-screen guard (same rule as perf_runner): no numbers from a small window unless one was asked for
	var want_window := "--windowed" in OS.get_cmdline_user_args() or OS.get_environment("AO_WINDOWED") == "1"
	if not want_window:
		var need_w: int = DisplayServer.screen_get_usable_rect().size.x
		var tfs := Time.get_ticks_msec() + 40000
		while Time.get_ticks_msec() < tfs and not (DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN and DisplayServer.window_get_size().x >= need_w):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			for k in 15: await process_frame
		if not (DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN and DisplayServer.window_get_size().x >= need_w):
			push_error("free_swim: NOT FULL SCREEN (window %s): quitting without measuring" % DisplayServer.window_get_size())
			print("FREE_SWIM NOT_FULLSCREEN"); quit(4); return
	if lvl.preset != preset: lvl.set_preset(preset, false)
	if not capped: Engine.max_fps = 0
	lvl.teleport(clampi(tp, 0, lvl.teleports.size() - 1))
	for k in 60: await process_frame
	var cam = lvl.game.cam
	var body: Node3D = lvl.game.girl.body
	var yaw_stick := stick_for_rate(TAU / maxf(turn_s, 1.0))
	var ms := PackedFloat32Array(); var pos := PackedFloat32Array(); var look := PackedFloat32Array()
	# physics ticks run inside each frame (6 Dec: frame times alternate in a 2-frame rhythm at both presets; 60 Hz ticks
	# landing 1 or 2 to a frame would do that): ticks per frame, and the CPU ms of process and physics each frame
	var ticks := PackedByteArray(); var cpu_ms := PackedFloat32Array(); var tick_n := [0]
	physics_frame.connect(func(): tick_n[0] += 1)
	# 14 Dec: the sky's radiance cubemap is rebuilt when its material changes (WorldRoot: cube_eye after 8 m / 0.3 m of eye travel,
	# sky_rev on every re-light): per frame 0 = no rebuild, 1 = the eye moved, 2 = a re-light, 3 = both, so spikes can be matched
	var sky_mat: ShaderMaterial = lvl.game.world_root.sky_mat
	var sky_key := [sky_mat.get_shader_parameter("cube_eye"), sky_mat.get_shader_parameter("sky_rev")]
	var sky := PackedByteArray()
	var mem := []
	var P := Performance
	var t0 := Time.get_ticks_usec()
	var prev := t0
	var t_end := t0 + int(minutes * 60.0 * 1e6)
	var next_mem := 0.0
	var stuck_at := -1.0
	var last_move_t := 0.0; var last_move_p := body.global_position
	Input.action_press("move_forward", speed)
	Input.action_press("look_right", yaw_stick)
	print("FREE_SWIM start preset=%s tp=%d minutes=%.1f turn %.0f s (stick %.3f) uncapped=%s window=%s" % [preset, tp, minutes, turn_s, yaw_stick, not capped, DisplayServer.window_get_size()])
	var seas := root.find_children("*", "Node3D", true, false).filter(func(q): return q is SeaFloorMap); var notes := SlowNotes.new(seas[0] if not seas.is_empty() else null)
	while Time.get_ticks_usec() < t_end:
		var t := (Time.get_ticks_usec() - t0) / 1e6
		# pitch: a slow sweep between looking down at the floor and the horizon, steered through the stick too
		var want_pitch := -0.35 + 0.28 * sin(TAU * t / 45.0)
		var e: float = want_pitch - float(cam.pitch)
		var ps := clampf(absf(e) * 2.0, 0.0, 0.6)
		var up := stick_for_rate(ps) if e > 0.02 else 0.0
		var dn := stick_for_rate(ps) if e < -0.02 else 0.0
		if up > 0.0: Input.action_press("look_up", up)
		else: Input.action_release("look_up")
		if dn > 0.0: Input.action_press("look_down", dn)
		else: Input.action_release("look_down")
		await process_frame
		var now := Time.get_ticks_usec()
		var f := (now - prev) / 1000.0
		if fault == "freeze" and t > warmup_s + 3.0 and t < warmup_s + 8.0: f = 2.0   # planted: a frozen GPU's short frames
		notes.frame(ms.size(), f); ms.append(f); prev = now
		ticks.append(mini(tick_n[0], 255)); tick_n[0] = 0
		var sk := [sky_mat.get_shader_parameter("cube_eye"), sky_mat.get_shader_parameter("sky_rev")]
		sky.append((1 if sk[0] != sky_key[0] else 0) + (2 if sk[1] != sky_key[1] else 0)); sky_key = sk
		cpu_ms.append_array([snappedf(P.get_monitor(P.TIME_PROCESS) * 1000.0, 0.01), snappedf(P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0, 0.01)])
		var p := body.global_position
		pos.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
		look.append_array([snappedf(float(cam.yaw), 0.001), snappedf(float(cam.pitch), 0.001)])
		if t - last_move_t >= 30.0:
			if p.distance_to(last_move_p) < 1.0 and stuck_at < 0.0: stuck_at = t
			last_move_t = t; last_move_p = p
		if t >= next_mem:
			mem.append({"t": snappedf(t, 0.1), "static_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
				"video_mb": snappedf(P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)})
			next_mem += 1.0
	for act in ["move_forward", "look_right", "look_up", "look_down"]: Input.action_release(act)
	var res := summarize(ms, mem, preset, warmup_s)
	res["stuck_at_s"] = stuck_at
	res["ok"] = res.ok and stuck_at < 0.0
	if stuck_at >= 0.0: res.problems.append("stuck: forward held but she moved under 1 m in 30 s (at %.0f s)" % stuck_at)
	var doc := {"tool": "free_swim 0.1.0", "utc": Time.get_datetime_string_from_system(true), "version": IssueReport._version(),
		"machine": {"os": OS.get_name(), "cpu": OS.get_processor_name(), "gpu": RenderingServer.get_video_adapter_name(),
			"driver": RenderingServer.get_video_adapter_api_version(), "godot": Engine.get_version_info().string},
		"preset": preset, "tp": tp, "tp_name": str(lvl.teleports[clampi(tp, 0, lvl.teleports.size() - 1)].name),
		"minutes": minutes, "turn_s": turn_s, "speed": speed, "uncapped": not capped, "fault": fault,
		"window": [root.size.x, root.size.y], "picture": [int(root.get_visible_rect().size.x), int(root.get_visible_rect().size.y)], "render_scale": root.scaling_3d_scale,
		"fullscreen": DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN,
		"summary": res, "memory": mem, "frame_ms": Array(ms), "pos": Array(pos), "look": Array(look),
		"ticks": Array(ticks), "cpu_ms": Array(cpu_ms), "sky_rebuild": Array(sky), "slow": notes.notes}; notes.say("FREE_SWIM")
	var fo := FileAccess.open(out.path_join("free_swim.json"), FileAccess.WRITE)
	fo.store_string(JSON.stringify(doc)); fo.close()
	print("FREE_SWIM %s preset=%s frames=%d mean %.2f p99 %.2f worst %.1f ms (gate mean <= %.1f, p99 < %.1f) mem %+.1f %% frozen %d stuck %s -> %s" % [
		"PASS" if res.ok else "FAIL", preset, res.frames, res.mean_ms, res.p99_ms, res.worst_ms, res.gate.mean, res.gate.p99,
		res.mem_growth_pct, res.frozen_windows.size(), str(stuck_at >= 0.0), out.path_join("free_swim.json")])
	var nsky := 0
	var neye := 0; var game_s := 0.0
	for b in sky: nsky += 1 if b > 0 else 0; neye += b & 1
	for k in ticks: game_s += k / float(Engine.physics_ticks_per_second)
	print("FREE_SWIM sky cubemap rebuilds %d (%d from eye travel) over %.0f game s (one every %.1f game s)" % [nsky, neye, game_s, game_s / maxf(nsky, 1)])
	for pr in res.problems: print("FREE_SWIM problem: " + pr)
	quit(0 if res.ok else 1)

## Frame statistics after the warm-up (shader compiles, SDFGI flood), frozen windows (1 s of frames whose median is under
## FROZEN_MS and under half the run's median), memory growth (last minute's mean static memory against the first minute's
## after warm-up), and the gate verdict for the preset.
static func summarize(ms: PackedFloat32Array, mem: Array, preset_name: String, warm_s: float) -> Dictionary:
	var t := 0.0; var k0 := 0
	while k0 < ms.size() and t < warm_s: t += ms[k0] / 1000.0; k0 += 1   # ms are milliseconds (6 Dec: was summed as seconds, so only 1 frame was skipped)
	var tw := 0.0
	for k in k0: tw += ms[k]
	var body := Array(ms.slice(k0))
	var gate: Dictionary = GATE[preset_name]
	var res := {"frames": body.size(), "warmup_frames": k0, "gate": gate, "problems": [], "frozen_windows": []}
	if body.size() < 60:
		res.merge({"ok": false, "mean_ms": 0.0, "p50_ms": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "worst_ms": 0.0, "over_20": 0, "over_33": 0, "mem_growth_pct": 0.0})
		res.problems.append("too few frames after the warm-up (%d)" % body.size()); return res
	var s := body.duplicate(); s.sort()
	var n := s.size()
	var sum := 0.0
	for v in body: sum += v
	var med: float = s[n / 2]
	res.mean_ms = sum / n; res.p50_ms = med
	res.p95_ms = s[mini(int(n * 0.95), n - 1)]; res.p99_ms = s[mini(int(n * 0.99), n - 1)]; res.worst_ms = s[n - 1]
	res.over_20 = body.filter(func(v): return v > 20.0).size(); res.over_33 = body.filter(func(v): return v > 33.4).size()
	# frozen windows: walk 1 s blocks of frames (the GPU stops drawing, the CPU loop alone gives ~7 ms frames)
	var acc := 0.0; var blk := []; var t_at := tw
	for v in body:
		blk.append(v); acc += v
		if acc >= 1000.0:
			var b := blk.duplicate(); b.sort()
			var bm: float = b[b.size() / 2]
			if bm < FROZEN_MS and bm < 0.5 * med: res.frozen_windows.append({"t_s": snappedf(t_at / 1000.0, 0.1), "median_ms": snappedf(bm, 0.01)})
			t_at += acc; acc = 0.0; blk.clear()
	# memory: static memory, first minute after warm-up vs last minute
	var after := mem.filter(func(m): return m.t >= warm_s)
	var g := 0.0
	if after.size() >= 4:
		var w := mini(60, after.size() / 2)
		var a0 := 0.0; var a1 := 0.0
		for i in w: a0 += after[i].static_mb; a1 += after[after.size() - 1 - i].static_mb
		g = (a1 - a0) / maxf(a0, 1.0) * 100.0
	res.mem_growth_pct = snappedf(g, 0.01)
	if res.mean_ms > gate.mean: res.problems.append("mean %.2f ms over %.1f" % [res.mean_ms, gate.mean])
	if res.p99_ms >= gate.p99: res.problems.append("p99 %.2f ms not under %.1f" % [res.p99_ms, gate.p99])
	if absf(g) > 5.0: res.problems.append("memory moved %+.1f %% (limit 5 %%)" % g)
	if not res.frozen_windows.is_empty(): res.problems.append("INVALID: %d frozen GPU windows (first at %.0f s)" % [res.frozen_windows.size(), res.frozen_windows[0].t_s])
	res.ok = res.problems.is_empty()
	return res

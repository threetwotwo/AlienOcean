## Frame rhythm 0.1.0 (60 fps thread, 6 Dec 2026): which render step changes from frame to frame. The 10 min free swims (6e84fa7)
## show frame times flipping in a 2-frame rhythm (lag-2 autocorrelation above lag-1), which is what lifts their p99. This holds the
## camera still at one teleport and records Godot's GPU timestamps per frame (needs --gpu-profile and a driver with timestamps:
## cloud lavapipe, or MoltenVK on a Mac), then ranks the steps by their every-other-frame swing: mean |x(i) - x(i-1)| minus
## mean |x(i) - x(i-2)| (a step that alternates has the first large and the second small).
## Run: xvfb-run -a godot --path . --gpu-profile --resolution 480x270 --script res://tools/perf_runner/frame_rhythm.gd -- [--preset quality] [--tp 1] [--frames 40]
extends SceneTree

var lvl
var preset := "quality"
var tp := 1
var frames := 40

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--preset": preset = a[i + 1]
			"--tp": tp = int(a[i + 1])
			"--frames": frames = int(a[i + 1])
	lvl = TestLevel.new(); root.add_child(lvl)
	_run.call_deferred()

func _run() -> void:
	while not lvl.ready_done: await process_frame
	if lvl.preset != preset: lvl.set_preset(preset, false)
	Engine.max_fps = 0
	lvl.teleport(clampi(tp, 0, lvl.teleports.size() - 1))
	for k in 40: await process_frame
	var rd := RenderingServer.get_rendering_device()
	var rows: Array = []
	var last := -1
	var t_prev := Time.get_ticks_usec()
	var wall := PackedFloat32Array()
	while rows.size() < frames:
		await process_frame
		var now := Time.get_ticks_usec(); wall.append((now - t_prev) / 1000.0); t_prev = now
		if rd == null or rd.get_captured_timestamps_count() < 2 or rd.get_captured_timestamps_frame() == last: continue
		last = rd.get_captured_timestamps_frame()
		var acc := {}
		var n := rd.get_captured_timestamps_count()
		for i in n - 1:
			var nm := rd.get_captured_timestamp_name(i)
			if nm.begins_with("<") or nm.begins_with(">"): continue
			acc[nm] = acc.get(nm, 0.0) + float(rd.get_captured_timestamp_gpu_time(i + 1) - rd.get_captured_timestamp_gpu_time(i)) / 1e6
		acc["_total"] = float(rd.get_captured_timestamp_gpu_time(n - 1) - rd.get_captured_timestamp_gpu_time(0)) / 1e6
		rows.append(acc)
	var names := {}
	for r in rows: for k in r: names[k] = true
	var out := []
	for k in names:
		var x := PackedFloat32Array()
		for r in rows: x.append(float(r.get(k, 0.0)))
		var d1 := 0.0; var d2 := 0.0; var m := 0.0
		for i in x.size(): m += x[i]
		for i in range(2, x.size()): d1 += absf(x[i] - x[i - 1]); d2 += absf(x[i] - x[i - 2])
		var c := float(x.size() - 2)
		out.append({"name": k, "mean": m / x.size(), "swing": (d1 - d2) / c, "d1": d1 / c, "seq": x.slice(x.size() - 8)})
	out.sort_custom(func(p, q): return p.swing > q.swing)
	print("RHYTHM preset=%s tp=%d frames=%d (GPU ms per step; swing = every-other-frame change)" % [preset, tp, rows.size()])
	for o in out.slice(0, 14):
		var s := ""
		for v in o.seq: s += " %.1f" % v
		print("RHYTHM %-46s mean %7.2f swing %6.2f d1 %6.2f last:%s" % [o.name, o.mean, o.swing, o.d1, s])
	quit()

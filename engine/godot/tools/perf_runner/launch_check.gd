## Launch check 0.1.0 (23 Dec 2026): opens, goes full screen, draws half a second, writes --out FILE and quits. mac_session.sh runs it first, so
## a Godot that will not open or will not fill the screen is known in seconds, not after half an hour of runs.
extends SceneTree

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args(); var small := "--windowed" in a; var t0 := Time.get_ticks_msec(); var full := false
	while not full and not small and Time.get_ticks_msec() - t0 < 30000:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		for k in 15: await process_frame
		full = DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN and DisplayServer.window_get_size().x >= DisplayServer.screen_get_usable_rect().size.x
	await create_timer(0.5).timeout
	var s := "%s, window %s, screen %s, %.1f s, %s" % ["full screen" if full else "small window" if small else "NOT FULL SCREEN", DisplayServer.window_get_size(), DisplayServer.screen_get_size(), (Time.get_ticks_msec() - t0) / 1000.0, RenderingServer.get_video_adapter_name()]
	print("LAUNCH ", s)
	if full or small: var f := FileAccess.open(a[a.find("--out") + 1], FileAccess.WRITE); f.store_string(s + "\n"); f.close()
	quit(0 if full or small else 4)

## Quit check 0.1.0 (perf thread, 28 Nov 2026): opens the game as a player would (the main scene, the window as configured:
## full screen on the Mac), waits until it is drawing, starts every GPU read back the game makes (the floor map's mean, the
## sea's heights), and quits on the same frame, so the read backs are still in flight while Godot tears down. Each Mac quit
## aborted this way ("quit unexpectedly", plans/perf/quit_crash): a lambda answered after the scene was gone.
## Exit 0 = quit clean; a crash shows as a signal exit (134 abort on the Mac). tests/run_quit.sh runs it.
## Run: godot --path . --script res://tools/quit_check.gd [-- --frames N]
extends SceneTree

var frames := 90

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--frames" and i + 1 < a.size(): frames = int(a[i + 1])
	var main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	_run.call_deferred()

func _run() -> void:
	for k in frames: await process_frame
	var n := 0
	var st: Array = [root]
	while not st.is_empty():
		var x: Node = st.pop_back()
		st.append_array(x.get_children())
		if x is SeaFloorMap: (x as SeaFloorMap)._mean_pending = false; (x as SeaFloorMap)._floor_mean(); n += 1
	print("QUIT CHECK %d frames drawn, %d floor read backs started; quitting now" % [frames, n])
	quit(0)

## Garden key frame, timed 0.1.0 (60 fps thread, 23 Dec 2026): the locked garden built in Godot (tools/keyframe_stage.gd), full screen at the
## Quality preset's render size, vsync off. It is a still scene, one node a thing, so read it as "what this picture costs today", not as a level.
## Env as keyframe_stage.gd (PACK, SWAP, SWAP_DIR, GIRL, SAND, PLANTS, OUT) + SECS=4 of timing at each render scale. Writes OUT/garden_time.json (a set of rows for each entry of BOX) and the pictures.
extends "res://tools/keyframe_stage.gd"

const SCALES := [0.42, 0.21, 0.42, 0.5, 0.42]   # Quality's own between the others: the drift shows

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	super()
	if DisplayServer.get_name() != "headless" and _env("AO_WINDOWED") != "1": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; _scale(SCALES[0])

func _scale(s: float) -> void:
	root.scaling_3d_scale = s; root.mesh_lod_threshold = 1.0 / SCALES[0]

var _all := []

func _shoot(s: Array) -> void:
	await super(s)
	var rows := []; var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for sc in SCALES:
		_scale(sc); var t := Time.get_ticks_usec() + 1500000
		while Time.get_ticks_usec() < t: await process_frame
		var ms := []; var cpu := 0.0; var prev := Time.get_ticks_usec(); var end := prev + int(float(_env("SECS", "4")) * 1e6)
		while Time.get_ticks_usec() < end or ms.size() < 5:
			await process_frame
			var now := Time.get_ticks_usec(); ms.append((now - prev) / 1000.0); prev = now
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		var sum := 0.0
		for x in ms: sum += x
		var so := ms.duplicate(); so.sort()
		rows.append({"scale": sc, "mean_ms": sum / ms.size(), "p95_ms": so[int(ms.size() * 0.95)], "cpu_render_ms": cpu / ms.size(), "frames": ms.size()})
		print("GARDEN %s scale %.2f: mean %.1f ms, p95 %.1f, processor's drawing work %.1f ms" % [s[0], sc, rows[-1].mean_ms, rows[-1].p95_ms, rows[-1].cpu_render_ms])
	var R := RenderingServer; var info := {}
	for k in [["main", R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", R.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
		info[k[0] + "_tris"] = R.viewport_get_render_info(vp, k[1], R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		info[k[0] + "_draws"] = R.viewport_get_render_info(vp, k[1], R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	_all.append({"name": s[0], "rows": rows, "geometry": info})
	var f := FileAccess.open(_env("OUT").path_join("garden_time.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"window": [root.size.x, root.size.y], "shots": _all}, " ")); f.close()

## Storm time 0.1.0 (speed thread, 30 Dec 2026): what the storm sea over deep water costs a picture (SeaSurface.take: its programs, its finer net, its flown spray), beside the calm sea at the same place under the same sky.
## Nothing else is there: no girl, no reef, so the numbers are the sea's and the sky's alone; a storm in play costs the DIFFERENCE more. Run by mac_session.sh (step storm30) or
##   AO_PRESET=quality godot --path . --script res://tools/perf_runner/storm_time.gd -- --out DIR [--secs 4] [--windowed]
extends SceneTree
const S := LagoonWaterField.SURFACE_Y
const VIEWS := [["over the crests", 9.0, -1.0, 60.0], ["from 12 m down", -12.0, 3.0, 70.0]]      # the eye over (under) the still sea, m; what it looks at, 40 m ahead; the lens
var a := {"--out": "/tmp/storm_time", "--secs": "4"}
class Own extends WorldRoot:      # its sea is the one asked for, whatever the sky
	var own := {}
	func sea_params() -> Dictionary: return own if not own.is_empty() else super.sea_params()
var wr: Own; var cam: Camera3D

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size(): if a.has(u[k]) and k + 1 < u.size(): a[u[k]] = u[k + 1]
	DirAccess.make_dir_recursive_absolute(a["--out"]); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	if not "--windowed" in u: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_run.call_deferred()

func _wait(s: float, frames := 4) -> void:
	var t := Time.get_ticks_usec() + int(s * 1e6); var n := 0
	while Time.get_ticks_usec() < t or n < frames: await process_frame; n += 1

func _clock(secs: float) -> Dictionary:
	var ms := []; var prev := Time.get_ticks_usec(); var end := prev + int(secs * 1e6)
	while Time.get_ticks_usec() < end or ms.size() < 4: await process_frame; var now := Time.get_ticks_usec(); ms.append((now - prev) / 1000.0); prev = now
	var so := ms.duplicate(); so.sort(); var sum := 0.0; for x in ms: sum += x
	return {"mean_ms": sum / ms.size(), "p95_ms": so[int(so.size() * 0.95)], "slowest_ms": so[-1], "frames": ms.size()}

func _run() -> void:
	var full := not "--windowed" in OS.get_cmdline_user_args(); var secs := float(a["--secs"]); var slow := secs >= 1.0
	if full:
		await _wait(8.0)
		if DisplayServer.window_get_size().x < DisplayServer.screen_get_usable_rect().size.x: print("PLACE NOT_FULLSCREEN ", DisplayServer.window_get_size()); quit(4); return
	wr = Own.new(); wr.floor_y = S - 4000.0; root.add_child(wr); wr.lagoon_radius = 0.0; wr.water_type = 1.0; wr.hours = 14.0; wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.1; cam.far = 4000.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); Graphics.apply(root, wr.light, Graphics.wanted()); wr.set_sky_mood("storm")
	var calm := SeaSpectrum.LAGOON.duplicate(); calm.swell_hs = wr.swell_hs; var seas := {"calm": calm, "storm": SeaSpectrum.tank_storm(11, 40.0)}; var rows := []
	for v: Array in VIEWS:
		var got := {}
		for how: String in ["calm", "storm", "calm again"]:
			wr.own = seas[how.get_slice(" ", 0)]; wr._surface.take(wr.own)
			cam.look_at_from_position(Vector3(0, S + v[1], 0), Vector3(-30.6, S + v[2], 25.7), Vector3.UP); wr.set_fov(v[3]); wr.apply(cam.global_position.y)
			await _wait(8.0 if slow else 0.5, 12); got[how] = await _clock(secs)      # (foam and spray need a past; the first storm builds its programs)
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg(a["--out"].path_join("%s_%s.jpg" % [String(v[0]).replace(" ", "_"), how.replace(" ", "_")]), 0.92); await _wait(0.2)
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		rows.append({"view": v[0], "ms": got, "triangles_calm": tris}); var c0: float = (got["calm"].mean_ms + got["calm again"].mean_ms) * 0.5
		print("PLACE storm, %s: the storm %.1f ms (95 of 100 under %.1f), the calm sea %.1f and %.1f: the storm costs %+.1f ms" % [v[0], got.storm.mean_ms, got.storm.p95_ms, got.calm.mean_ms, got["calm again"].mean_ms, got.storm.mean_ms - c0])
		var f := FileAccess.open(a["--out"].path_join("storm_time.json"), FileAccess.WRITE); f.store_string(JSON.stringify({"preset": Graphics.wanted(), "size": str(root.get_visible_rect().size), "scale": root.scaling_3d_scale, "rows": rows}, " ")); f.close()
	print("PLACE done"); quit()

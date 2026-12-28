## The sand's marks in the game itself (28 Dec 2026, sand thread): a real place with her in it, the plug joined by the game (adapters/godot/sand_plug.gd), a hand's worth of pressing before the eye. Says how much sand was
## joined, that nothing runs before a touch, that the floor's paint is found (no white sand), what a tick costs; saves two pictures.
##   AO_SAND_MARKS=1 OUT=dir xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 --windowed --resolution 960x540 --script res://tools/sand_in_game.gd [-- --record <profile.json>]
extends SceneTree
var m: KitPlay; var g: GameRoot
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var at := u.find("--record"); m = KitPlay.new(); m.g = KitPlay.make_game(u[at + 1] if at >= 0 else "res://sandboxes/calm_garden/profile.json"); g = m.g; _run.call_deferred()
func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	root.disable_3d = true; for i in 90: await process_frame      # (the software renderer needs seconds for a picture: only those that are kept are drawn)
	print("SAND GAME loaded, %d s" % (Time.get_ticks_msec() / 1000))
	var plug: SandPlug = g.get_node_or_null("SandPlug"); if plug == null: print("SAND GAME off: no plug"); await _shot("off"); quit(); return
	var mk := plug.marks; print("SAND GAME joined %d, before a touch: %d passes, %d tiles, %.3f ms a tick" % [mk.grounds.size(), mk.steps, mk.tiles.size(), plug.us / 1000.0])
	var cam := root.get_camera_3d(); var her: Vector3 = g.girl.body.global_position; var spot := []; var white := 0; var seen := 0
	for r in range(4, 40):
		for a in 24:
			var p := her + Vector3(cos(a * TAU / 24), 0, sin(a * TAU / 24)) * r * 0.25; var f := mk.floor_at(p.x, p.z, her.y + 0.5, 12.0)
			if f.is_empty(): continue
			seen += 1; if f[2] == Color.WHITE: white += 1
			if spot.is_empty() and f[1].y > 0.95: spot = [Vector3(p.x, f[0], p.z)]
	print("SAND GAME floor found at %d places round her, %d without its paint; press at %s, she is at %s" % [seen, white, spot, her])
	if spot.is_empty(): quit(1); return
	var eye := Camera3D.new(); root.add_child(eye); var s: Vector3 = spot[0]; eye.look_at_from_position(s + Vector3(0.5, 0.55, 0.7), s, Vector3.UP); eye.fov = 45; eye.make_current(); g.world_root.attach_camera(eye)
	await _shot("before"); var worst := 0.0
	for i in 50:
		for k in 4: mk.press("probe%d" % k, s + Vector3(0.05 * k - 0.08 + 0.1 * sin(i * 0.05), 0.012, 0.004 * i - 0.1), 0.03, 0.016, s.y)
		await physics_frame; worst = maxf(worst, plug.us)
	for k in 4: mk.lift("probe%d" % k)
	for i in 40: await process_frame
	print("SAND GAME after: %d passes, %d tiles, worst tick %.2f ms here" % [mk.steps, mk.tiles.size(), worst / 1000.0]); await _shot("after"); quit()
func _shot(n: String) -> void:
	root.disable_3d = false; for i in 6: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], 0.93); root.disable_3d = true

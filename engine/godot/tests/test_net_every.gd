## The nets of light drawn every second picture (CausticsMap.EVERY, AO_NET_EVERY=2; off in the game until it is timed and seen):
##   NE1 as today a new net in every picture     NE2 every second picture a new one, in between the last one stands (never an empty one)     NE3 a step of the net is small: what moves in two pictures differs little from what moves in one
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 --script res://tests/test_net_every.gd
extends SceneTree
var bad := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()
func _run(wr: WorldRoot, every: int) -> Array:
	CausticsMap.EVERY = every; wr.caustics._push(); for i in 6: await process_frame
	var steps := []; var was: Image = null; var least := 1e9
	for i in 9:
		await process_frame; await RenderingServer.frame_post_draw; var im := wr.caustics.map_vp.get_texture().get_image(); im.resize(64, 64, Image.INTERPOLATE_NEAREST); var s := 0.0; var all := 0.0
		for y in 64: for x in 64: var c := im.get_pixel(x, y); all += c.r; if was: s += absf(c.r - was.get_pixel(x, y).r)
		if was: steps.append(s / 4096.0)
		was = im; least = minf(least, all / 4096.0)
	return [steps, least]
func _go() -> void:
	root.size = Vector2i(160, 90); var wr := WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; var cam := Camera3D.new(); root.add_child(cam); cam.position.y = -1.0; wr.attach_camera(cam); cam.current = true; root.add_child(wr.make_surface())
	for i in 12: wr.apply(1.0); await process_frame
	var one: Array = await _run(wr, 1); var two: Array = await _run(wr, 2)
	_ok("NE1", one[0].all(func(d): return d > 0.0) and one[1] > 0.1, "steps %s, least light %.2f" % [one[0].map(func(d): return snappedf(d, 0.001)), one[1]])
	var moved: Array = two[0].map(func(d): return d > 0.0); var turns := true
	for i in range(1, moved.size()): turns = turns and moved[i] != moved[i - 1]
	_ok("NE2", turns and two[1] > 0.1, "steps %s, least light %.2f" % [two[0].map(func(d): return snappedf(d, 0.001)), two[1]])
	_ok("NE3", two[0].max() < 2.5 * one[0].max(), "largest step %.3f, every picture %.3f" % [two[0].max(), one[0].max()])
	print("== NET EVERY: ", "ok" if bad == 0 else "%d FAILED" % bad); quit(mini(bad, 1))

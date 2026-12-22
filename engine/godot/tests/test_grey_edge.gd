## Grey edge play test 0.1.0 (22 Dec 2026): down the slide of sand past five stones, through the Arch, over the drop, behind the falling sand and up
## the shaft, played by script through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured against
## sandboxes/grey_edge/PASS.md. Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_edge.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_edge/profile.json"

func _calm() -> Array:
	rider_sp = "humpback"
	return [
		["mark", "crest"], ["go", w(94, -9, -6.4), 0.7, 1.5], ["mark", "slide"], ["go", w(79, -8, -8.0), 0.9, 1.5], ["go", w(63, 1.5, -9.4), 0.7, 1.5], ["mark", "stone"], ["film", "chromis", 30.0], ["mark", "stone done"],
		["go", w(50, 1.5, -11.0), 0.9, 1.5], ["go", w(36, 2.0, -12.4), 0.9, 1.5], ["go", w(14, 4.0, -14.6), 0.9, 1.5], ["go", w(-6, 6.5, -16.2), 0.9, 1.5], ["mark", "gap"], ["go", w(-24, 7.5, -18.2), 0.8, 1.5], ["look", w(-31.5, 2.4, -24), 2.0],
		["go", w(-37, 9, -20.6), 0.6, 1.2], ["mark", "gate"], ["film", "soldierfish", 30.0], ["go", w(-45.4, 9, -22.6), 0.5, 1.0], ["mark", "edge"], ["look", w(-100, 9, -34), 14.0], ["mark", "blue"], ["film", "humpback", 60.0, 2], ["mark", "edge done"],
		["go", w(-42.5, 13.4, -20.0), 0.6, 1.0], ["go", w(-42.5, 17.2, -18.0), 0.6, 0.9], ["go", w(-42.5, 22.6, -15.6), 0.5, 0.9], ["mark", "window"], ["look", w(-44, 9, -23), 2.5], ["mark", "window done"], ["go", w(-42.5, 29.5, -13.0), 0.7, 1.0], ["go", w(-42.5, 30.5, -7.5), 0.8, 1.2],
		["go", w(-42.5, 20.0, -3.8), 0.8, 1.5], ["go", w(-39.5, 12.0, -3.4), 0.5, 1.2], ["mark", "top"], ["film", "fusilier", 30.0], ["mark", "top done"],
		["go", w(-52, 9, -7.0), 0.9, 1.5], ["go", w(-54.5, 9, -20), 0.9, 1.5], ["go", w(-55, 8.6, -34), 0.9, 1.5], ["mark", "drop"], ["go", w(-55, 8.5, -46), 0.9, 1.5], ["look", w(-45, 8.5, -47), 1.5], ["mark", "curtain"], ["go", w(-48.6, 8.5, -47.4), 0.6, 1.0], ["go", w(-42.0, 7.6, -47.6), 0.4, 1.0], ["mark", "hollow"],
		["go", w(-37.5, 7.4, -48.4), 0.3, 0.9], ["film", "whitetip", 45.0, 2], ["creep", 40.0], ["go", w(-35.0, 13.4, -46.6), 0.4, 1.0], ["mark", "bench"], ["film", "glassy_sweeper", 30.0], ["look", w(-52, 8.5, -47), 2.5], ["mark", "bench done"],
		["go", w(-29.0, 6.4, -45.0), 0.5, 1.0], ["go", w(-29.0, 5.4, -38.0), 0.8, 0.9], ["go", w(-29.7, 4.7, -34.0), 0.8, 0.9], ["go", w(-30.9, 3.2, -26.0), 0.8, 0.9], ["go", w(-31.6, 2.3, -19.5), 0.8, 1.0], ["mark", "out"], ["look", w(-42.5, 9, -14), 3.0], ["end"]]

func _rushed() -> Array:
	rider_sp = "humpback"
	return [
		["mark", "crest"], ["go", w(94, -9, -6.4), 1.0, 1.5], ["mark", "slide"], ["go", w(79, -8, -8.0), 1.0, 1.5], ["go", w(63, 1.5, -9.4), 1.0, 1.5], ["go", w(50, 1.5, -11.0), 1.0, 1.5], ["go", w(36, 2.0, -12.4), 1.0, 1.5], ["go", w(14, 4.0, -14.6), 1.0, 1.5], ["go", w(-6, 6.5, -16.2), 1.0, 1.5], ["mark", "gap"],
		["go", w(-24, 7.5, -18.2), 1.0, 1.5], ["go", w(-37, 9, -20.6), 1.0, 1.5], ["mark", "gate"], ["go", w(-45.4, 9, -22.6), 1.0, 1.5], ["mark", "edge"], ["chase", 5.0], ["film", "humpback", 6.0], ["go", w(-54.5, 9, -24), 1.0, 1.5], ["go", w(-55, 8.6, -34), 1.0, 1.5], ["mark", "drop"], ["go", w(-55, 8.5, -46), 1.0, 1.5],
		["go", w(-48.6, 8.5, -47.4), 1.0, 1.2], ["go", w(-42.0, 7.6, -47.6), 1.0, 1.2], ["mark", "hollow"], ["go", w(-35, 8, -47), 1.0, 1.5], ["film", "whitetip", 8.0], ["mark", "leave"], ["go", w(-29.0, 6.4, -45.0), 1.0, 1.0], ["go", w(-29.0, 5.4, -38.0), 1.0, 0.9], ["go", w(-29.7, 4.7, -34.0), 1.0, 0.9], ["go", w(-30.9, 3.2, -26.0), 1.0, 0.9], ["go", w(-31.6, 2.3, -19.5), 1.0, 1.0], ["mark", "out"], ["end"]]

func _row() -> Array:
	var wh = _turtle().brain; var sky = g.find_child("SkyShare", true, false)
	return [snappedf(_col("whitetip").sim.out_share(), 0.01), snappedf(_col("glassy_sweeper").sim.out_share(), 0.01), wh.state, snappedf(wh.trust, 0.01), snappedf(sky.seen, 0.01) if sky != null else -1.0]

func _seen(within: float) -> String:           # a whale counts from as far as this water shows it
	var s := super(within)
	if s != "" or _turtle().brain.state == 0: return s
	var cam: Camera3D = g.cam; var p: Vector3 = _turtle().brain.pos; var v := cam.get_viewport().get_visible_rect().size
	if cam.global_position.distance_to(p) > 45.0 or cam.is_position_behind(p): return ""
	var u := cam.unproject_position(p)
	return rider_sp if Rect2(Vector2.ZERO, v).has_point(u) and g.services.world.ray(cam.global_position, p + (cam.global_position - p).normalized() * 3.0).is_empty() else ""

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "rock between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

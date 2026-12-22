## Grey east caves play test 0.1.0 (22 Dec 2026): through the seven rooms of Gary's locked cave that no grey level had, from the east door round to the
## Drowned Pillars, played by script through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured against
## sandboxes/grey_east_caves/PASS.md.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_east_caves.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_east_caves/profile.json"

func _calm() -> Array:
	see_m = 22.0; rider_sp = "manta"; ride_to = w(0, 0, 200)
	return [
		["mark", "out"], ["go", w(149, 108, -13.5), 0.9, 2.0], ["go", w(137, 121.5, -18), 0.8, 2.0], ["go", w(124, 119, -20.5), 0.8, 1.5], ["go", w(114, 114, -20.5), 0.8, 1.5],
		["mark", "east"], ["go", w(101, 111, -21), 0.7, 1.5], ["look", w(90, 109, -20), 5.0], ["film", "manta", 40.0], ["go", w(93, 114, -25.5), 0.7, 1.5], ["go", w(86, 112, -17), 0.7, 1.5], ["look", w(118, 114.5, -19), 4.0],
		["mark", "bare 1"], ["go", w(80, 106, -23.5), 0.8, 1.5], ["go", w(76, 102, -24.5), 0.8, 1.5],
		["mark", "lobster"], ["go", w(68, 101, -24.5), 0.6, 1.5], ["go", w(58, 101.5, -25), 0.35, 1.2], ["film", "lobster", 45.0, 2], ["creep", 30.0], ["go", w(56, 97, -18.5), 0.6, 1.5], ["go", w(49, 93, -23), 0.7, 1.5],
		["mark", "bare 2"], ["go", w(43, 87, -23.5), 0.8, 1.5], ["go", w(37, 82.5, -21), 0.8, 1.5],
		["mark", "heads"], ["go", w(35, 73, -20), 0.6, 1.5], ["go", w(29, 65, -21), 0.6, 1.5], ["film", "peacock_grouper", 45.0, 2], ["go", w(25, 73, -18.5), 0.6, 1.5], ["film", "copper_sweeper", 20.0], ["go", w(30.5, 71, -14.5), 0.5, 1.2], ["look", w(30, 70, -4), 4.0],
		["go", w(22, 80, -20.5), 0.7, 1.5],
		["mark", "sleeping"], ["go", w(15, 90, -22), 0.6, 1.5], ["go", w(9, 97, -22.5), 0.5, 1.5], ["go", w(3, 103, -23), 0.4, 1.5], ["look", w(0, 98, -27), 5.0], ["look", w(20, 84, -20), 6.0], ["go", w(9, 97, -22.5), 0.5, 1.5], ["go", w(15, 90, -22), 0.6, 1.5],
		["mark", "curtain"], ["go", w(19.5, 79, -21), 0.6, 1.5], ["go", w(20, 71, -22), 0.6, 1.5], ["go", w(14, 62, -24), 0.6, 1.5], ["film", "cardinalfish", 30.0, 1], ["go", w(4, 60, -30), 0.6, 1.5], ["go", w(-4, 60, -25), 0.6, 1.5], ["look", w(-24, 52, -27), 5.0], ["go", w(1, 59, -27), 0.6, 1.5],
		["mark", "loop"], ["go", w(5.5, 56.5, -31.5), 0.6, 1.2], ["go", w(8, 55, -38), 0.6, 1.2], ["go", w(12.5, 50.5, -43), 0.6, 1.2], ["go", w(16.5, 43, -45), 0.5, 1.2], ["go", w(14.5, 36, -45.2), 0.5, 1.2], ["go", w(10, 31, -45.3), 0.5, 1.2], ["go", w(3.5, 28, -45.3), 0.5, 1.2], ["go", w(-5, 27.5, -45), 0.5, 1.2],
		["mark", "hall"], ["go", w(-10, 28, -42), 0.6, 1.2], ["go", w(-15, 25.5, -40.5), 0.7, 1.2], ["go", w(-22, 19, -40.5), 0.7, 1.5], ["look", w(-65, 20, -38), 5.0], ["go", w(-45, 18.5, -39), 0.9, 2.0], ["film", "glassy_sweeper", 25.0], ["go", w(-55.5, 10, -35.5), 0.9, 2.0], ["go", w(-70, -9, -35), 0.9, 2.0],
		["mark", "climb"], ["go", w(-79, -16, -34.5), 0.7, 1.5], ["go", w(-82, -26, -33), 0.7, 1.5], ["go", w(-85.5, -42, -30.5), 0.7, 1.5], ["go", w(-88, -55, -27.5), 0.7, 1.5], ["go", w(-91, -68, -22.8), 0.7, 1.5], ["go", w(-95, -82, -18), 0.7, 1.5], ["go", w(-97, -92, -12.6), 0.7, 1.5],
		["mark", "pillars"], ["go", w(-99, -99, -8.5), 0.6, 1.5], ["film", "bluestripe_snapper", 30.0], ["go", w(-104.5, -106, -6), 0.6, 1.5], ["go", w(-101, -116, -7), 0.6, 1.5], ["go", w(-91, -110, -5), 0.6, 1.5], ["mark", "up"], ["go", w(-98, -106, -1.6), 0.7, 1.2], ["mark", "done"], ["end"]]

func _rushed() -> Array:
	see_m = 22.0; rider_sp = "manta"; ride_to = w(0, 0, 200); var q := []
	for m_ in [["out", [[149, 108, -13.5], [137, 121.5, -18], [124, 119, -20.5], [114, 114, -20.5]]], ["east", [[95, 112, -21], [80, 106, -23.5]]], ["lobster", [[68, 101, -23], [49, 93, -23]]], ["heads", [[37, 82.5, -21], [29, 70, -20], [20, 71, -22]]], ["curtain", [[4, 60, -25], [-10, 57, -26], [-22, 51, -30]]],
			["hall", [[-38, 28, -37], [-55.5, 10, -35.5], [-70, -9, -35], [-79, -16, -34.5]]], ["climb", [[-82, -26, -33], [-85.5, -42, -30.5], [-88, -55, -27.5], [-91, -68, -22.8], [-95, -82, -18], [-97, -92, -12.6]]], ["pillars", [[-99, -99, -7]]]]:
		q.append(["mark", m_[0]])
		for p in m_[1]: q.append(["go", w(p[0], p[1], p[2]), 1.0, 1.6])
		if m_[0] == "lobster": q.insert(q.size() - 1, ["film", "lobster", 5.0])
		if m_[0] == "heads": q.insert(q.size() - 1, ["film", "peacock_grouper", 5.0])
	return q + [["mark", "done"], ["end"]]

func _row() -> Array:
	var sky = g.find_child("SkyShare", true, false); var ra = _turtle().brain
	return [_kinds(), ra.state, snappedf(ra.trust, 0.01), snappedf(g.world_root.roof_light, 0.001), snappedf(sky.seen, 0.001) if sky != null else -1.0]

## how many kinds of animal are on her screen now (living lights are light here, not company)
func _kinds() -> int:
	var cam: Camera3D = g.cam; var v := cam.get_viewport().get_visible_rect().size; var k := {}
	for q in _live():
		if k.has(q[1]) or q[1] in ["ostracod", "flashlight_fish"]: continue
		var p: Vector3 = q[0]
		if cam.global_position.distance_to(p) > see_m or cam.is_position_behind(p): continue
		var u := cam.unproject_position(p)
		if u.x < 0 or u.y < 0 or u.x > v.x or u.y > v.y: continue
		if g.services.world.ray(cam.global_position, p + (cam.global_position - p).normalized() * 0.6).is_empty(): k[q[1]] = true
	return k.size()

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "rock between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

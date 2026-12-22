## Grey home caves play test 0.1.0 (22 Dec 2026): through Gary's locked cave rock from the west mouth to the ledge over the great hall, played by
## script through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured against sandboxes/grey_home_caves/PASS.md.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_home_caves.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_home_caves/profile.json"

func _calm() -> Array:
	see_m = 22.0; rider_sp = "turtle"
	return [
		["mark", "mouth"], ["go", w(-163, 3, -12.5), 0.9, 2.0], ["go", w(-155, 3, -13), 0.8, 1.5], ["go", w(-154, 4, -20.5), 0.7, 1.2], ["go", w(-146.5, 7.2, -21.3), 0.8, 1.2], ["go", w(-138, 11, -21.5), 0.8, 1.5],
		["mark", "entrance"], ["go", w(-130, 15, -22), 0.7, 1.5], ["go", w(-126.5, 16.5, -24.5), 0.4, 1.0], ["film", "nurse_shark", 40.0, 2], ["creep", 30.0],
		["go", w(-126.5, 16.5, -23.5), 0.6, 1.2], ["go", w(-128, 17, -19.5), 0.7, 1.5], ["go", w(-130, 22, -18.2), 0.6, 1.2], ["film", "soldierfish", 25.0], ["go", w(-124, 22, -17.5), 0.8, 1.5], ["go", w(-116, 21.5, -19), 0.8, 1.5],
		["mark", "gallery"], ["go", w(-112.5, 28.5, -21), 0.8, 1.5], ["film", "cardinalfish", 25.0], ["go", w(-109.5, 34, -20), 0.8, 1.5], ["go", w(-105, 36.5, -18), 0.8, 1.5], ["go", w(-99, 35.5, -15.8), 0.8, 1.5], ["go", w(-98, 31.5, -18.5), 0.7, 1.2],
		["go", w(-98.5, 36.5, -23), 0.7, 1.2], ["go", w(-90, 37, -21.5), 0.8, 1.5], ["go", w(-86.5, 45, -21), 0.8, 1.5], ["go", w(-79, 43.5, -21), 0.8, 1.5],
		["mark", "skylight"], ["go", w(-68, 40.5, -21), 0.8, 1.5], ["go", w(-56, 43.5, -20.5), 0.8, 1.5], ["go", w(-50.5, 50, -20.5), 0.8, 1.5], ["mark", "turtle"], ["film", "turtle", 45.0, 2], ["mark", "turtle done"],
		["go", w(-50.5, 61, -19.5), 0.8, 1.5], ["go", w(-58, 68, -18), 0.8, 1.5], ["go", w(-68, 67.5, -17), 0.8, 1.5], ["go", w(-74.5, 62, -15), 0.8, 1.2], ["go", w(-71, 56.5, -13.5), 0.7, 1.2], ["film", "copper_sweeper", 25.0], ["look", w(-65, 54, -12), 3.0],
		["go", w(-66.5, 52.5, -13.4), 0.6, 1.0], ["mark", "top"], ["look", w(-65, 54, -3), 4.0], ["mark", "top done"], ["go", w(-58, 48, -14.5), 0.8, 1.5], ["go", w(-49, 41, -19.5), 0.8, 1.5],
		["mark", "sand"], ["go", w(-42, 31, -21), 0.7, 1.5], ["go", w(-37.5, 22, -21.5), 0.4, 1.0], ["film", "garden_eel", 45.0, 2], ["go", w(-34, 22, -17.4), 0.6, 1.2], ["go", w(-33, 16, -21), 0.6, 1.2], ["go", w(-26, 10, -22), 0.8, 1.5],
		["mark", "black"], ["go", w(-17, 0, -22.5), 0.7, 1.5], ["go", w(-9, -9, -22.5), 0.6, 1.5], ["go", w(-3, -16, -22), 0.5, 1.5],
		["mark", "glow"], ["go", w(1, -20.5, -22), 0.4, 1.0], ["mark", "still"], ["wait", func(): return _col("ostracod").sim.trust > 0.9, 45.0, func(): return w(7, -19, -15)], ["mark", "lit"], ["film", "ostracod", 20.0],
		["go", w(3, -22, -18.5), 0.3, 1.2], ["go", w(5, -19, -16.6), 0.25, 0.8], ["go", w(11, -21, -18.5), 0.35, 1.2], ["go", w(14, -19, -21), 0.5, 1.2],
		["mark", "squeeze"], ["go", w(21, -20, -22.3), 0.7, 1.2], ["go", w(29, -23.5, -22.8), 0.7, 0.9], ["go", w(37, -25.8, -22.8), 0.7, 0.9], ["go", w(44, -27.3, -22.5), 0.7, 1.0],
		["mark", "ledge"], ["go", w(51, -27.5, -22), 0.5, 1.2], ["look", w(100, -21.6, -36), 5.0], ["film", "glassy_sweeper", 12.0], ["mark", "done"], ["end"]]

func _rushed() -> Array:
	see_m = 22.0; rider_sp = "turtle"; var q := []
	for m_ in [["mouth", [[-163, 3, -12.5], [-155, 3, -13], [-154, 4, -20.5], [-146.5, 7.2, -21.3], [-138, 11, -21.5]]], ["entrance", [[-127, 17, -20], [-116, 21.5, -19]]], ["gallery", [[-109.5, 31, -19], [-105, 36.5, -18], [-98, 36, -19], [-90, 37, -20], [-84, 44, -19]]],
			["skylight", [[-72, 43, -18], [-60, 44, -18], [-49, 41, -19.5]]], ["sand", [[-42, 31, -21], [-35, 19, -21], [-26, 10, -22]]], ["black", [[-17, 0, -22.5], [-9, -9, -22.5]]], ["glow", [[0, -18, -21]]]]:
		q.append(["mark", m_[0]])
		for p in m_[1]: q.append(["go", w(p[0], p[1], p[2]), 1.0, 1.5])
		if m_[0] == "entrance": q.insert(q.size() - 1, ["film", "nurse_shark", 5.0])
		if m_[0] == "sand": q.insert(q.size() - 1, ["film", "garden_eel", 5.0])
	return q + [["film", "ostracod", 6.0], ["go", w(12, -19.5, -21), 1.0, 1.5], ["mark", "squeeze"], ["go", w(21, -20, -22.3), 1.0, 1.2], ["go", w(29, -23.5, -22.8), 1.0, 0.9], ["go", w(37, -25.8, -22.8), 1.0, 0.9], ["go", w(44, -27.3, -22.5), 1.0, 1.0], ["mark", "ledge"], ["go", w(51, -27.5, -22), 1.0, 1.5], ["mark", "done"], ["end"]]

func _row() -> Array:
	var ra = _turtle().brain; var sky = g.find_child("SkyShare", true, false)
	return [snappedf(_col("nurse_shark").sim.out_share(), 0.01), snappedf(_col("ostracod").sim.trust, 0.01), ra.state, snappedf(ra.trust, 0.01), snappedf(sky.seen, 0.001) if sky != null else -1.0]

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "rock between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

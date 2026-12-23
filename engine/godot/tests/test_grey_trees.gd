## Grey coral trees play test 0.1.0 (23 Dec 2026): in over bare sand, under the crowns to the old stump, up through the gap, over the crowns, down the Long
## Wall into the low cave and out by the long glide, through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured
## against sandboxes/grey_trees/PASS.md. Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_trees.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_trees/profile.json"

func _calm() -> Array:
	return [
		["mark", "in"], ["go", w(58, 13, -16.4), 0.7, 1.5], ["go", w(36, 10, -18.0), 0.7, 1.5], ["mark", "roof"], ["go", w(20, 7, -18.4), 0.7, 1.5], ["go", w(8, 8.5, -18.4), 0.6, 1.5], ["go", w(-6, 6.4, -18.4), 0.5, 1.2], ["go", w(-9.6, 4.9, -18.8), 0.3, 0.8],
		["mark", "stump"], ["look", w(2.4, 9.3, -21.0), 16.0], ["mark", "rested"], ["film", "soldierfish", 30.0], ["mark", "stump done"],
		["go", w(-2, 8, -16.5), 0.6, 1.5], ["go", w(1, 8, -11), 0.8, 1.2], ["go", w(1.5, 7.5, -5.0), 0.8, 1.2], ["mark", "over"], ["film", "fusilier", 30.0], ["film", "chromis", 30.0], ["mark", "over done"],
		["go", w(25, -5, -6), 0.9, 2.0], ["go", w(43, -16, -6), 0.9, 1.5], ["mark", "wall"], ["go", w(51, -20.5, -12), 0.8, 1.5], ["go", w(54.5, -21.5, -17.2), 0.7, 1.2], ["mark", "window"], ["go", w(55, -31, -17.0), 0.4, 1.2], ["mark", "cave"],
		["film", "glassy_sweeper", 30.0], ["film", "peacock_grouper", 45.0, 2], ["creep", 40.0], ["look", w(48, -14, -17), 5.0], ["mark", "cave done"],
		["go", w(44, -35, -17.0), 0.6, 1.2], ["go", w(36, -34.4, -16.9), 0.7, 1.0], ["go", w(30, -33.4, -16.4), 0.8, 1.2], ["go", w(20, -30, -16.2), 0.8, 1.5], ["mark", "glide"],
		["go", w(1, -20, -16.6), 0.8, 1.5], ["go", w(-10, -8, -17.6), 0.8, 1.5], ["go", w(-33, 1, -18.6), 0.8, 1.5], ["go", w(-52, 9, -18.6), 0.8, 1.5], ["go", w(-70, 14, -18.4), 0.8, 1.5], ["go", w(-92, 9, -18.0), 0.8, 1.5], ["mark", "out"], ["end"]]

func _rushed() -> Array:
	return [
		["mark", "in"], ["go", w(36, 10, -18.0), 1.0, 1.5], ["mark", "roof"], ["go", w(8, 8.5, -18.4), 1.0, 1.5], ["go", w(-6, 6.4, -18.4), 1.0, 1.5], ["mark", "stump"], ["film", "soldierfish", 6.0], ["mark", "stump done"],
		["go", w(-1, 8, -14), 1.0, 1.5], ["go", w(1.5, 7.5, -5.0), 1.0, 1.5], ["mark", "over"], ["go", w(25, -5, -6), 1.0, 2.0], ["go", w(43, -16, -6), 1.0, 1.5], ["mark", "wall"], ["go", w(51, -20.5, -12), 1.0, 1.5], ["go", w(54.5, -21.5, -17.2), 1.0, 1.2], ["go", w(55, -31, -17.0), 1.0, 1.2],
		["mark", "cave"], ["film", "peacock_grouper", 8.0], ["mark", "cave done"], ["go", w(44, -35, -17.0), 1.0, 1.2], ["go", w(36, -34.4, -16.9), 1.0, 1.0], ["go", w(30, -33.4, -16.4), 1.0, 1.2], ["go", w(20, -30, -16.2), 1.0, 1.5], ["mark", "glide"],
		["go", w(1, -20, -16.6), 1.0, 1.5], ["go", w(-10, -8, -17.6), 1.0, 1.5], ["go", w(-33, 1, -18.6), 1.0, 1.5], ["go", w(-52, 9, -18.6), 1.0, 1.5], ["go", w(-70, 14, -18.4), 1.0, 1.5], ["go", w(-92, 9, -18.0), 1.0, 1.5], ["mark", "out"], ["end"]]

func _row() -> Array: return [snappedf(g.world_root.roof_light, 0.001)]

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "something between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

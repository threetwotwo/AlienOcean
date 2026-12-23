## Grey hollow Cathedral play test 0.1.0 (22 Dec 2026): in by the tall gate of Gary's sculpt, down to the hall's floor, up to the high ledge, out by the
## low gate, played by script through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured against
## sandboxes/grey_hollow_cathedral/PASS.md.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_hollow_cathedral.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_east_caves.gd"

const FOOT := -39.5

func _record() -> String: return "res://sandboxes/grey_hollow_cathedral/profile.json"
func s(x: float, y: float, z: float) -> Vector3: return w(x, y, z + FOOT)

func _calm() -> Array:
	see_m = 22.0; rider_sp = "turtle"; ride_to = w(0, 0, 200)
	return [
		["mark", "out"], ["go", s(-12, -24, 5), 0.8, 2.0], ["go", s(0, -13, 4), 0.7, 1.5], ["look", s(5, 0, 10), 3.0], ["go", s(5.8, -5, 3.2), 0.6, 1.2],
		["mark", "in"], ["go", s(0.5, -1.8, 2.8), 0.5, 1.0], ["go", s(-3.2, 1, -1), 0.5, 1.2], ["go", s(-4, 2, -4.5), 0.5, 1.2], ["look", s(-6, 6.5, 14), 12.0], ["film", "turtle", 30.0],
		["go", s(-2.5, 7.5, 2), 0.5, 1.5], ["go", s(-3.5, 8.5, 9), 0.5, 1.5], ["go", s(-9, 11, 10), 0.5, 1.5], ["mark", "ledge"], ["go", s(-19.5, 11, 6), 0.4, 1.2], ["look", s(-3, 4, 4), 15.0],
		["mark", "leaving"], ["go", s(-18, 11.4, 4.6), 0.5, 1.0], ["go", s(-14.2, 10.2, 3.2), 0.4, 1.0], ["go", s(-10.8, 7.4, 2.6), 0.4, 1.0], ["mark", "out again"], ["go", s(-16.5, 1, 3), 0.7, 1.5], ["mark", "done"], ["end"]]

func _rushed() -> Array:
	see_m = 22.0; rider_sp = "turtle"; ride_to = w(0, 0, 200); var q := [["mark", "out"], ["go", s(-12, -24, 5), 1.0, 2.0], ["go", s(0, -13, 4), 1.0, 1.6], ["go", s(5.8, -5, 3.2), 0.9, 1.4], ["mark", "in"]]
	for p in [[0.5, -1.8, 2.8], [-3.2, 1, 0], [-2.5, 7.5, 5], [-3.5, 8.5, 9], [-9, 11, 10], [-18, 11.4, 5.2], [-14.2, 10.2, 3.2], [-10.8, 7.4, 2.6]]: q.append(["go", s(p[0], p[1], p[2]), 0.8, 1.2])
	return q + [["mark", "out again"], ["go", s(-16.5, 1, 3), 1.0, 1.6], ["mark", "done"], ["end"]]

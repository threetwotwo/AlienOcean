## Grey towers play test (29 Dec 2026): from the bare sand between reef towers to the Chimney (sandboxes/grey_towers), swum by script through the game's own input,
## measured against sandboxes/grey_towers/PASS.md.   low = down through the pools, under the arch, up the shaft with the water      high = over the crowns to the Chimney's top      drift = hands off at the Chimney's door
## Run: godot --headless --fixed-fps 20 --path . --script res://tests/test_grey_towers.gd -- --who low|high|drift --out x.json
extends "res://tests/test_grey_garden_rooms.gd"

func _record() -> String: return "res://sandboxes/grey_towers/profile.json"
func _at(t: float, n: float, z: float) -> Vector3:      # metres along her way, to her right, over the sea
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_record())).way; return w(q.start[0] + q.along[0] * t + q.right[0] * n, q.start[1] + q.along[1] * t + q.right[1] * n, z)
func _to(l: Array, push := 0.8, near := 1.3) -> Array: return l.map(func(q): return ["go", _at(q[0], q[1], q[2]), push, near])
func _plan() -> Array:
	var gate := _to([[-6, 0, -9.8], [6, 0, -9.6]], 0.6) + [["mark", "gate"], ["look", _at(37, -1.2, -9), 1.5]]
	var down := _to([[17, -.5, -11.5], [24, 4, -15.5], [31, 7.5, -17.5]]) + [["mark", "first pool"], ["look", _at(43, 6, -10), 1.5]] + _to([[40, 7, -16.0], [46, 4, -16.8], [54, 1, -18.0]]) + [["mark", "deep pool"], ["look", _at(86, 0, -9), 2.0]] + _to([[63, 1.5, -17.0], [71, 1.8, -15.4], [79, .4, -14.8]]) + [["mark", "door"]]
	match who:
		"high": return gate + _to([[18, -1.5, -7.5], [28, -5, -5.0], [37, -6.5, -3.6]]) + [["mark", "over the first pool"], ["look", _at(56, 0, -20), 1.5]] + _to([[46, -3, -4.0], [58, 0, -4.4], [72, 1, -4.0], [83, .5, -2.6], [88, 0, -1.9]]) + [["mark", "top"], ["look", _at(91, 0, -6), 1.5], ["end"]]
		"drift": return gate + down + _to([[84, .6, -14.6]], 0.3, 0.9) + [["mark", "lets go"], ["look", _at(93, 0, 4), 16.0], ["mark", "carried"], ["end"]]
	return gate + down + _to([[84.5, .6, -14.4], [87, .2, -11.0], [89.5, 0, -7.0], [91, .2, -3.2], [92, .2, -1.8]], 0.5, 1.0) + [["mark", "top"], ["look", _at(120, 0, -8), 1.5], ["end"]]

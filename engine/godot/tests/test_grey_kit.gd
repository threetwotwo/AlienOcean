## Any place of the terrain kit (tools/blockout/terrain_kit.py), swum by script along the ways its own list names, through the game's own input.
## Run: godot --headless --fixed-fps 20 --path . --script res://tests/test_grey_kit.gd -- --place hollow --who low|high --out x.json
extends "res://tests/test_grey_garden_rooms.gd"

func _place() -> String: var u := OS.get_cmdline_user_args(); return u[u.find("--place") + 1]
func _record() -> String: return "res://sandboxes/grey_kit/%s/profile.json" % _place()
func _plan() -> Array:
	var way: Array = JSON.parse_string(FileAccess.get_file_as_string(_record())).ways[who]; var l: Array = []
	for i in range(1, way.size()): l.append(["go", w(way[i][0], way[i][1], way[i][2]), 0.8, 1.2]); l.append(["mark", "%d of %d" % [i, way.size() - 1]])
	return l + [["mark", "through"], ["end"]]

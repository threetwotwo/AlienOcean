## Grey far play test 0.1.0 (24 Dec 2026): she swims the Coral Garden's lane at an easy pace and looks about, through the game's own input: is something always alive in the distance (sandboxes/grey_far)?
## Run: godot --headless --fixed-fps 30 --path . --script res://tests/test_grey_far.gd -- --who calm --secs 90 --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_far/profile.json"
func _calm() -> Array:
	return [["look", w(-60, 14, -9), 2.5], ["go", w(-70, -5, -11.0), 0.8, 1.5], ["look", w(-55, 16, -9), 2.5], ["go", w(-54, -9, -10.8), 0.8, 1.5], ["look", w(-40, -32, -7.0), 4.0], ["go", w(-40, -11, -10.8), 0.8, 1.5],
		["go", w(-29, -9.6, -8.6), 0.8, 1.5], ["look", w(-20, 22, -6.0), 4.0], ["go", w(-14, -3.1, -7.0), 0.8, 1.5], ["look", w(12, -26, -7.0), 4.0], ["go", w(4, 0, -6.0), 0.8, 1.5], ["look", w(18, 32, -5.0), 5.0], ["end"]]
func _rushed() -> Array: return _calm()

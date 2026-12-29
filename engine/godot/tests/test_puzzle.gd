## Puzzle rooms (terrain kit places puzzle_*), swum by script through the game's own input, each by several swimmers: one who has understood and ones who have not. A puzzle is good when the first
## gets through and the others do not, and when a miss costs seconds.
## Run: godot --headless --fixed-fps 20 --path . --script res://tests/test_puzzle.gd -- --place puzzle_crossing --who WHO --out x.json
extends "res://tests/test_grey_kit.gd"

var _q := {}
func _puz(): return g.level.plugs.filter(func(n): return n is BlockoutPuzzle)[0]
func _p(t: float, n: float, z: float) -> Vector3:          # the place's own line: t along, n to her right
	if _q.is_empty(): _q = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/grey_kit/places/%s.json" % _place()))
	var m0 := Vector2(_q.map_middle[0], _q.map_middle[1]); var a := Vector2(_q.from[0], _q.from[1]) - m0; var u := (Vector2(_q.to[0], _q.to[1]) - m0 - a).normalized(); var p := a + u * t + Vector2(u.y, -u.x) * n; return w(p.x, p.y, z)
func _sw(t: float, n: float, z: float, push := 2.0, near := 1.2) -> Array: return ["go", _p(t, n, z), push, near]
func _lull() -> Array: return ["until", func() -> bool: var r: Dictionary = _puz().rivers.filter(func(q): return not q.pulse.is_empty())[0]; return r.gain < 0.6 and BlockoutPuzzle.breath(r, _puz().t + 2.2) < 0.6, _p(41, -6, -7)]
func _plan() -> Array:
	match _place() + " " + who:
		"puzzle_crossing drift": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), _sw(19, 14, -7.5, 0.8, 5.0), ["mark", "lets go"], ["look", _p(19, 60, -7.5), 8.0], ["end"]]
		"puzzle_crossing against": return [_sw(3, 5, -7.5, 0.8), _sw(19, 10, -7.5, 0.8, 5.0), ["mark", "turns against it"], ["for", _p(19, -60, -7.5), 2.0, 8.0], ["end"]]
		"puzzle_crossing late": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["look", _p(49, -1, -7), 4.0], ["mark", "in"], ["for", _p(49, -1, -7.2), 2.0, 22.0], ["end"]]
		"puzzle_crossing straight": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["for", _p(49, -1, -7.2), 2.0, 22.0], ["end"]]
		"puzzle_crossing slow": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["for", _p(49, -1, -7.2), 1.0, 26.0], ["end"]]
		"puzzle_crossing reads":      # waits behind each rock, uses the calm to swim back up the river, and goes when the river breathes in
			return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["look", _p(13.5, -5, -7.4), 0.5], _sw(13.5, -2.0, -7.4, 2.0, 2.2), ["mark", "one"], _sw(12.5, -3.4, -7.4, 0.7, 0.8), ["look", _p(26, -6, -7.2), 1.0], _sw(26, -1.5, -7.4, 2.0, 2.4), ["mark", "two"], _sw(25, -0.6, -7.4, 0.7, 0.8), ["look", _p(41, -6, -7), 1.0], _lull(), ["mark", "goes"], _sw(41, -2, -7.4, 2.0, 2.8), ["mark", "three"], _sw(49, -1, -7.2, 1.0), _sw(56, 0, -7.4, 0.8), ["mark", "through"], ["end"]]
		"puzzle_crossing impatient": # the same, but does not wait for the lull
			return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["look", _p(13.5, -5, -7.4), 0.5], _sw(13.5, -2.0, -7.4, 2.0, 2.2), ["mark", "one"], _sw(12.5, -3.4, -7.4, 0.7, 0.8), ["look", _p(26, -6, -7.2), 1.0], _sw(26, -1.5, -7.4, 2.0, 2.4), ["mark", "two"], _sw(25, -0.6, -7.4, 0.7, 0.8), ["look", _p(41, -6, -7), 1.0], ["until", func() -> bool: return BlockoutPuzzle.breath(_puz().rivers[1], _puz().t) > 0.9 and fposmod(_puz().t, 9.0) > 4.0 and fposmod(_puz().t, 9.0) < 6.0, _p(41, -6, -7)], ["mark", "goes"], ["for", _p(49, -1, -7.2), 2.0, 12.0], ["end"]]
	return super()

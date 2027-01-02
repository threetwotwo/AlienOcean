## Puzzle rooms (terrain kit places puzzle_*), swum by script through the game's own input, each by several swimmers: one who has understood and ones who have not. A puzzle is good when the first
## gets through and the others do not, and when a miss costs seconds.
## Run: godot --headless --fixed-fps 20 --path . --script res://tests/test_puzzle.gd -- --place puzzle_crossing --who WHO --out x.json
extends "res://tests/test_grey_kit.gd"

var _q := {}
func _puz(): return g.level.plugs.filter(func(n): return n is BlockoutPuzzle)[0]
var _ahead := 5.5
var _off := 0.0                        # a joined room's start along this place's line, while its steps are being made
func _p(t: float, n: float, z: float) -> Vector3:          # the place's own line: t along, n to her right
	if _q.is_empty(): _q = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/grey_kit/places/%s.json" % _place()))
	var m0 := Vector2(_q.map_middle[0], _q.map_middle[1]); var a := Vector2(_q.from[0], _q.from[1]) - m0; var u := (Vector2(_q.to[0], _q.to[1]) - m0 - a).normalized(); var p := a + u * (t + _off) + Vector2(u.y, -u.x) * n; return w(p.x, p.y, z)
func _sw(t: float, n: float, z: float, push := 2.0, near := 1.2) -> Array: return ["go", _p(t, n, z), push, near]
func _lull() -> Array: return ["until", func() -> bool: var r: Dictionary = _puz().rivers.filter(func(q): return q.id == "breathing")[0]; return r.gain < 0.6 and BlockoutPuzzle.breath(r, _puz().t + 2.2) < 0.6, _p(41, -6, -7)]
func _plan() -> Array: return _steps({"ride_river": "puzzle_crossing", "ride_lift": "puzzle_stone"}.get(_place(), _place()) + " " + who)
func _steps(k: String) -> Array:
	match k:
		"puzzle_crossing drift": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), _sw(19, 14, -7.5, 0.8, 5.0), ["mark", "lets go"], ["look", _p(19, 60, -7.5), 8.0], ["end"]]
		"puzzle_crossing against": return [_sw(3, 5, -7.5, 0.8), _sw(19, 10, -7.5, 0.8, 5.0), ["mark", "turns against it"], ["for", _p(19, -60, -7.5), 2.0, 8.0], ["end"]]
		"puzzle_crossing late": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["look", _p(49, -1, -7), 4.0], ["mark", "in"], ["for", _p(49, -1, -7.2), 2.0, 22.0], ["for", _p(57, 0, -7.4), 1.0, 8.0], ["end"]]
		"puzzle_crossing straight": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["for", _p(49, -1, -7.2), 2.0, 22.0], ["for", _p(57, 0, -7.4), 1.0, 8.0], ["end"]]
		"puzzle_crossing upstream": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["for", _p(40, -26, -7.4), 2.0, 9.0], ["for", _p(49, -1, -7.4), 2.0, 14.0], ["for", _p(57, 0, -7.4), 1.0, 8.0], ["end"]]      # sprints too, but holds up against the river
		"puzzle_crossing slow": return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["for", _p(49, -1, -7.2), 1.0, 26.0], ["for", _p(57, 0, -7.4), 1.0, 8.0], ["end"]]
		"puzzle_crossing reads":      # waits behind each rock, uses the calm to swim back up the river, and goes when the river breathes in
			return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["look", _p(13.5, -5, -7.4), 0.5], _sw(13.5, -2.0, -7.4, 2.0, 2.2), ["mark", "one"], _sw(12.5, -3.4, -7.4, 0.7, 0.8), ["look", _p(26, -6, -7.2), 1.0], _sw(26, -1.5, -7.4, 2.0, 2.4), ["mark", "two"], _sw(25, -0.6, -7.4, 0.7, 0.8), ["look", _p(41, -6, -7), 1.0], _lull(), ["mark", "goes"], _sw(41, -2, -7.4, 2.0, 2.8), ["mark", "three"], _sw(44.5, -1.2, -7.4, 1.0, 1.3), _sw(49, -1, -7.4, 0.8), _sw(56, 0, -7.4, 0.8), ["mark", "through"], ["end"]]
		"puzzle_crossing eases":      # never sprints: goes from rock to rock at her ordinary pace, each time the river rests
			return [_sw(1.0, -4.5, -7.5, 0.6, 0.9), ["mark", "in"], _rest("steady", _p(13.5, -3, -7.4), _ahead), _sw(13.5, -2.4, -7.4, 1.0, 1.6), ["mark", "one"], _sw(13.2, -3.4, -7.4, 0.7, 0.8), _rest("steady", _p(26, -2, -7.2), _ahead), _sw(26, -0.6, -7.4, 1.0, 1.6), ["mark", "two"], _sw(26, -0.6, -7.4, 0.7, 0.8), _rest("breathing", _p(41, -3, -7), _ahead), ["mark", "goes"], _sw(41, -2.6, -7.4, 1.0, 1.8), ["mark", "three"], _sw(44.5, -1.2, -7.4, 1.0, 1.3), _sw(49, -1, -7.4, 0.8), _sw(56, 0, -7.4, 0.8), ["mark", "through"], ["end"]]
		"puzzle_crossing dawdles":    # the same, but always waits to see a river fall quiet, and only sets off LATE s (1.5) after that
			var d := _steps("puzzle_crossing eases"); var late := 1.5; var u := OS.get_cmdline_user_args(); if "--late" in u: late = float(u[u.find("--late") + 1])
			var ids := ["steady", "steady", "breathing"]; var n := 0
			for j in d.size():
				if d[j][0] == "until": var id: String = ids[n]; n += 1; d[j] = ["until", func() -> bool: var r: Dictionary = _puz().rivers.filter(func(q): return q.id == id)[0]; return BlockoutPuzzle.breath(r, _puz().t) < 0.5 and BlockoutPuzzle.breath(r, _puz().t - 1.0) > 0.5, d[j][2]]
			for j in range(d.size() - 1, -1, -1):
				if d[j][0] == "until": d.insert(j + 1, ["look", d[j][2], late])
			return d
		"puzzle_crossing impatient": # the same, but does not wait for the lull
			return [_sw(3.5, -8.5, -7.5, 0.8, 0.9), ["mark", "in"], ["look", _p(13.5, -5, -7.4), 0.5], _sw(13.5, -2.0, -7.4, 2.0, 2.2), ["mark", "one"], _sw(12.5, -3.4, -7.4, 0.7, 0.8), ["look", _p(26, -6, -7.2), 1.0], _sw(26, -1.5, -7.4, 2.0, 2.4), ["mark", "two"], _sw(25, -0.6, -7.4, 0.7, 0.8), ["look", _p(41, -6, -7), 1.0], ["until", func() -> bool: return BlockoutPuzzle.breath(_puz().rivers[1], _puz().t) > 0.9 and fposmod(_puz().t, 9.0) > 4.0 and fposmod(_puz().t, 9.0) < 6.0, _p(41, -6, -7)], ["mark", "goes"], ["for", _p(49, -1, -7.2), 2.0, 12.0], ["for", _p(57, 0, -7.4), 1.0, 8.0], ["end"]]
		"puzzle_leap plain":         # swims up to the lip and leaps with her own kick
			return [_sw(6, 1.4, -6.5, 0.8), ["mark", "in"], ["leap", _p(13.5, 1.4, 0.0), _p(27, 0, 1.0), 1.0, 7.0], ["for", _p(28, 0, -2.0), 1.0, 4.0], ["end"]]
		"puzzle_leap jets":          # the same with her jets, from close under the surface
			return [_sw(6, 1.4, -6.5, 0.8), ["mark", "in"], ["leap", _p(13.5, 1.4, 0.0), _p(27, 0, 1.0), 2.0, 7.0], ["for", _p(28, 0, -2.0), 1.0, 4.0], ["end"]]
		"puzzle_leap deep":          # dives down first and comes up with her jets
			return [_sw(8, -5, -13, 1.0), ["mark", "in"], ["leap", _p(13.8, -3.6, 0.0), _p(27, 0, 1.0), 2.0, 8.0], ["for", _p(28, 0, -2.0), 1.0, 4.0], ["end"]]
		"puzzle_leap lazy":          # in the rising water, but without her jets
			return [_sw(9, 1.4, -14, 1.0), _sw(12.6, 1.2, -14.5, 0.6, 0.8), ["look", _p(27, 0, -12), 0.8], ["mark", "in"], ["leap", _p(14.2, 1.2, 0.0), _p(27, 0, 1.0), 1.0, 8.0], ["for", _p(28, 0, -2.0), 1.0, 4.0], ["end"]]
		"puzzle_leap rides":         # dives into the rising water and lets it add to her jets
			return [_sw(9, 1.4, -14, 1.0), _sw(12.6, 1.2, -14.5, 0.6, 0.8), ["look", _p(27, 0, -12), 0.8], ["mark", "in"], ["leap", _p(14.2, 1.2, 0.0), _p(27, 0, 1.0), 2.0, 8.0], ["for", _p(28, 0, -2.0), 1.0, 4.0], ["end"]]
		"puzzle_stone rushes":       # sees the light above and swims at it
			return [_sw(12, 0, -12.2, 1.0), _sw(24, 1, -12.8, 0.8), ["mark", "in"], ["for", _p(38.5, -2, -6.5), 2.0, 12.0], ["end"]]
		"puzzle_stone reads":        # into the calm side room, leans on the stone's far end, lets the water carry her
			return [_sw(12, 0, -12.2, 1.0), _sw(24, 2, -12.6, 0.8), ["mark", "in"], _sw(28.9, 6.2, -12.6, 0.6, 0.9), ["mark", "at the stone"], ["press", _p(28.7, 14.6, -12.6), 5.0], ["mark", "turned"], ["look", _p(38, -2, -7), 3.0], _sw(30.5, 2, -12.2, 0.6, 2.4), _sw(35, -1, -9.5, 0.6, 2.2), _sw(39, -2, -5.5, 0.6, 2.0), _sw(44.5, -3, -1.0, 0.8, 1.4), ["mark", "up in the light"], ["look", _p(46, 4, 1.5), 2.0], ["end"]]
		"puzzle_dark still":         # hangs still until her own light is gone, and follows the glow the current makes
			return [_sw(14, 0, -12.6, 0.8), _sw(28, 0, -12.6, 0.8), ["mark", "in"], ["look", _p(44, 4, -9), 5.0], ["mark", "sees it"], _sw(36, 2, -10.4, 0.6), _sw(43, 5, -8.4, 0.6), ["look", _p(54, 8, -7), 2.0], _sw(52, 8, -7.4, 0.7), _sw(60, 3, -8.4, 0.7), _sw(70, 0, -8.8, 0.8), ["mark", "through"], ["end"]]
		"puzzle_dark hurries":       # swims on into the biggest opening
			return [_sw(14, 0, -12.6, 1.0), _sw(28, 0, -12.6, 1.0), ["mark", "in"], _sw(35, -7, -13.2, 1.0), _sw(41.5, -14, -11.4, 1.0), _sw(46, -13, -9.6, 1.0), _sw(42, -6, -7.8, 1.0), ["mark", "back in the hall"], ["end"]]
		"ride_drop rides":           # the whole ride: three leaps, each higher, then the slide out at the foot
			var l := [["mark", "in"]]; var u := OS.get_cmdline_user_args(); var ot := float(u[u.find("--off") + 1]) if "--off" in u else 0.0; var on := float(u[u.find("--aside") + 1]) if "--aside" in u else 0.0      # how badly she aims, m along and aside
			for q: Array in [[0.5, 4.2, 16.0, -13.0, "first pool"], [14.0, 18.2, 29.5, -11.0, "second pool"], [27.5, 31.8, 45.5, -11.0, "great pool"]]:
				l += [_sw(q[0] + ot, on, q[3], 1.0, 2.4 if q[0] > 9.0 else 0.9)] + [["for", _p(q[1] + ot, on, q[3] - 0.5), 1.0, 1.6]] + [["look", _p(q[2], 0, q[3] + 2.5), 0.3], ["leap", _p(q[1] + ot, on, 0.0), _p(q[2], 0, 1.0), 2.0, 8.0], ["for", _p(q[2], 0, -3.0), 1.0, 3.0], _again(l.size(), _p(q[2], 0, 0.0), _p(q[1], 0, 0.0)), ["mark", q[4]]]
			return l + [["look", _p(50, 1, -7), 2.0], _sw(46, 0.5, -8.0, 1.0, 1.5), ["for", _p(58, 2, -9.6), 1.0, 5.0], ["for", _p(72, 2, -9), 1.0, 4.0], ["mark", "out at the foot"], ["end"]]
		"ride_drop surface":         # leaps from close under the surface each time, without the dive
			return [_sw(1.0, 0, -2.0, 1.0, 1.0), ["leap", _p(4.2, 0, 0.0), _p(16, 0, 1.0), 2.0, 6.0], ["for", _p(16, 0, -2.0), 1.0, 3.0], ["mark", "after one"], _sw(15, 0, -2.0, 1.0, 1.5), ["leap", _p(19.5, 0, 0.0), _p(29.5, 0, 1.0), 2.0, 6.0], ["for", _p(29.5, 0, -2.0), 1.0, 3.0], ["mark", "after two"], ["end"]]
		"course_one learns":         # the whole course by one who has understood
			return _course(true)
		"course_one straight":       # sprints at what she sees
			return [_sw(14, 0, -7.4, 2.0, 3.0), _sw(28, -4, -7.5, 2.0, 3.0), _sw(41.5, -8.5, -7.5, 1.0, 0.9), ["mark", "crossing"], ["for", _p(87, -1, -7.4), 2.0, 22.0], ["for", _p(95, 0, -7.4), 1.0, 8.0], ["mark", "through the door"], ["end"]]
		"course_one skims":          # tries to cheat: along the surface all the way, over everything
			return [_sw(2, 0, -0.4, 2.0, 1.5), ["for", _p(30, 0, -0.3), 2.0, 12.0], ["mark", "top of the crossing"], ["for", _p(90, 0, -0.3), 2.0, 30.0], ["mark", "top of the hill"], ["for", _p(160, 0, -0.3), 2.0, 25.0], ["mark", "top of the last river"], ["for", _p(205, 0, -0.3), 2.0, 25.0], ["end"]]
		"course_one hasty":          # knows everything, but does not wait at the end
			return _course(false)
		"course_one no_stone":       # swims at the light in the hill without turning the stone
			_off = 38.0; var a := [_sw(-33, -3, -7.2, 1.0), _sw(-23.5, -0.6, -7.4, 1.0, 1.4), _sw(-12, -4, -7.4, 1.5, 1.6)] + _crossing(); _off = 101.0; a += _steps("puzzle_stone rushes"); _off = 0.0; return a
		"loop_one loops":            # the whole loop once: the crossing, the idols (hangs still, films, Atlas scans, a crumb of what they pick), then the ring she saw from there
			return _crossing() + [["mark", "new place"], _sw(56.0, 8.0, -7.6, 0.5, 1.0), ["look", _p(60.9, 12, -7.7), 1.5], ["mark", "new species"], ["film", "moorish_idol", 25.0], ["mark", "documented"], ["look", _p(60.9, 12, -7.7), 10.0], ["until", func() -> bool: return not g.get_tree().get_nodes_in_group("sample_items").is_empty(), _p(60.9, 12, -7.7)], ["take", 20.0], ["mark", "sampled"],
				["look", _p(92, 0, -5), 2.5], ["mark", "sees the next place"], _sw(66, 2, -11, 0.9), _sw(75, 1.2, -14, 1.0), _sw(78.6, 1.0, -14.5, 0.6, 0.8), ["look", _p(93, 0, -12), 0.8], ["leap", _p(80.2, 1.0, 0.0), _p(93, 0, 1.0), 2.0, 8.0], ["for", _p(94, 0, -2.0), 1.0, 4.0], ["mark", "next place"], ["end"]]
	return super._plan()

var fine: Array = []                   # every step near the surface: [t, z, up, input]
var _set := false                       # trials: --phase s (where in its breath the river is when she starts), --steady m/s, --lull share of the breath
func _trial() -> void:
	_set = true; var u := OS.get_cmdline_user_args(); var z = _puz()
	if "--phase" in u: z.t = float(u[u.find("--phase") + 1])
	if "--lee" in u:
		for e in z.lees.filter(func(q): return is_equal_approx(q.long, 15.0)): e.long = float(u[u.find("--lee") + 1])
	for r in z.rivers:
		if "--steady" in u and r.id in ["steady", "breathing"]: r.speed = float(u[u.find("--steady") + 1])
		if "--last" in u and r.id == "last": r.speed = float(u[u.find("--last") + 1])
		if "--end" in u and r.id in ["last", "rise"]: r.pulse = [r.pulse[0], r.pulse[1], r.pulse[2], float(u[u.find("--end") + 1])]
		if "--sink" in u and r.id == "rise": r.pulse[1] = float(u[u.find("--sink") + 1])
		if "--breathing" in u and r.id == "breathing": r.speed = float(u[u.find("--breathing") + 1])
		if "--rest" in u and not r.pulse.is_empty(): r.pulse[1] = float(u[u.find("--rest") + 1])
		if "--lull" in u and not r.pulse.is_empty(): r.pulse[2] = float(u[u.find("--lull") + 1])
func _physics_process(dt: float) -> bool:
	if not _set and g != null and g.ready_done and m.kit != null and not g.level.plugs.filter(func(n): return n is BlockoutPuzzle).is_empty(): _trial()
	if g != null and g.ready_done and m.kit != null and "--fine" in OS.get_cmdline_user_args():
		var sw = g.girl.body.motor.swimmer
		if absf(sw.pos.y - Y0) < 3.0 and i > 2: fine.append("%.2f z%.2f up%.2f fwd%.2f %s" % [g.clock.t, sw.pos.y - Y0, sw.vel.y, Vector2(sw.vel.x, sw.vel.z).length(), g.girl.body.motor.mode_name()])
	return super(dt)
func _finish() -> void:
	if not _over: print("PUZZLE ", _place(), " ", who, " ", _puz().events); for l in fine: print("  fine ", l)
	super()
func _turned() -> bool: return _puz().stones.any(func(q): return absf(q.x) >= 0.98)

func _rest(id: String, look: Vector3, ahead := 2.2) -> Array: return ["until", func() -> bool: var r: Dictionary = _puz().rivers.filter(func(q): return q.id == id)[0]; return r.gain < 0.6 and BlockoutPuzzle.breath(r, _puz().t + ahead) < 0.6 and BlockoutPuzzle.breath(r, _puz().t + ahead * 0.6) < 0.6, look]      # (the middle too: else the end of one rest and the start of the next pass for one)
func _full(id: String, look: Vector3, ahead := 1.8) -> Array: return ["until", func() -> bool: var r: Dictionary = _puz().rivers.filter(func(q): return q.id == id)[0]; return r.gain > 0.8 and BlockoutPuzzle.breath(r, _puz().t + ahead) > 0.8, look]
var _tries := {}
func _again(from: int, there: Vector3, here: Vector3) -> Array: return ["until", func() -> bool:      # still on this side of the rim: dives and tries once more, as a player would, up to five times
	var her: Vector3 = g.girl.centre(); _tries[from] = _tries.get(from, 0) + 1
	if Vector2(her.x - here.x, her.z - here.z).length() < Vector2(her.x - there.x, her.z - there.z).length() and _tries[from] < 6: marks.append([snappedf(g.clock.t, 0.01), "misses, again"]); i = from - 1
	return true, there]
func _finale(waits: bool) -> Array:
	_off = 0.0; var l := [_sw(158, -2.2, -2.8, 0.9), ["mark", "sees the ring"], _sw(168.5, -1.4, -7.0, 2.0, 1.6), ["mark", "last rock"]]
	if waits: l += [_sw(168.3, -2.0, -7.2, 0.7, 0.8), ["look", _p(184, 2, -9), 0.6], _rest("last", _p(184, 2, -9))]
	l += [_sw(183, 1.6, -10, 2.0, 2.0), ["mark", "across"], _sw(187, 1.4, -14, 1.0), _sw(190.6, 1.2, -14.5, 0.6, 0.8)]
	if waits: l += [_full("rise", _p(205, 0, -12))]
	return l + [["mark", "leaps"], ["leap", _p(192.2, 1.2, 0.0), _p(205, 0, 1.0), 2.0, 8.0], ["for", _p(206, 0, -2.0), 1.0, 4.0], ["mark", "in the ring"], ["end"]]
func _course(waits: bool) -> Array:
	_off = 0.0; var l := [_sw(5, -3, -7.2, 1.0), ["mark", "first river"], _sw(14.5, -0.6, -7.4, 1.0, 1.4), ["mark", "first rock"], _sw(26, -4, -7.4, 1.5, 1.6)]
	_off = 38.0; l += _crossing(); l.append(["mark", "the hill"]); _off = 101.0; l += _steps("puzzle_stone reads").slice(0, -4); _off = 0.0
	return l + _finale(waits)
func _crossing() -> Array:                                 # the crossing's own swim, without its end
	var l: Array = _steps("puzzle_crossing eases"); return l.slice(0, l.size() - 2)
func _subject(sp: String) -> Dictionary:                   # fish that keep to one place answer for themselves
	var n = _col(sp)
	if n is BlockoutDwellS: var eye: Vector3 = g.girl.eye_point(); return n.observe_subject(eye, (n._mid - eye).normalized())
	return super(sp)
const BlockoutDwellS := preload("res://blockout/blockout_dwell.gd")
func _next(what := "") -> void:
	super(what); if g != null: printerr("step %d at %.1f s" % [i, g.clock.t])

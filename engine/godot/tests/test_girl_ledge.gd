## Her height when the ground under her changes from one step to the next (29 Dec 2026, found by the platforming thread on course_one: pressed by a current against an overhanging rock at the waterline she stood
## 9.6 m higher in one step, over the wall). Her motor alone, on a narrow ledge: past its edge the ground is 10 m deeper, and what she walks into pushes her aside after each step.
##   E1 pushed back onto the ledge from beyond its edge, she rises and falls at most 6 cm a step      E2 the same in the middle of a jump
##   E5 hanging still in the water beside a leaning tree she stays where she is (until 2 Jan 2027 she was lifted 7 m in 15 s, found by the thread of the animals' homes)      E6 swimming at a ledge she still lifts herself over it      E7 nor is she lower over rising sand than before
##   E3 walking off the edge with nothing in her way she falls: 0.5 s later more than 0.5 m lower      E4 pushed onto ground 25 cm higher than her feet she stands up onto it, no jump
## Run: godot --headless --path . -s res://tests/test_girl_ledge.gd     (without the re-basing in update(): E1 10.3 m, E2 10.3 m and E4 10.5 m a step)
extends SceneTree
const Swimmer := preload("res://core/m02_motor/swimmer_locomotion.gd")
const DT := 1.0 / 60.0
var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

## beyond: the ground past the edge (x < 0); pushed: how far aside she is put from there (m, 0: nothing in her way); jump: s -> [her largest step up or down, how high she got, where she was 0.5 s after the edge]
func _walk(beyond: float, pushed: float, jump := -1.0, higher := 0.0) -> Array:
	var s = Swimmer.new(); var ledge := -0.3; var eye: float = s.config.eye_height
	s.set_pose(Vector3(0.12, ledge + eye, 0.0), PI * 0.5, 0.0); s.shore_grounded = true; s.shore_floor_y = ledge
	var floor_ := func(x: float, _z: float) -> float: return beyond if x < 0.0 else ledge + (higher if x > 0.2 else 0.0)
	var env := {"floor_height": floor_, "terrain_normal": func(_x: float, _z: float) -> Vector3: return Vector3.UP,
		"resolve_collisions": func(p: Vector3, v: Vector3, _r: float, _g: bool) -> Dictionary: return {"pos": p if p.x >= 0.0 or pushed <= 0.0 else Vector3(pushed, p.y, p.z), "vel": v, "impact": 0.0}}
	var most := 0.0; var high := -INF; var past := -1.0; var low := INF; var was: float = s.pos.y
	for n in 150:
		var t := n * DT; s.update(DT, {"forward": 1.0, "jump_held": jump >= 0.0 and t > jump and t < jump + 0.1}, env)
		var h: float = s.pos.y; most = maxf(most, absf(h - was)); high = maxf(high, h - ledge - eye); was = h
		if OS.get_environment("SHOW") != "": print("  %.2f x %.3f y %.3f air %s off %.2f" % [t, s.pos.x, h, s.shore_is_airborne, s.shore_jump_offset])
		if s.pos.x < 0.0 and past < 0.0: past = t
		if past >= 0.0 and t > past + 0.5 and low == INF: low = h - ledge - eye
	return [most, high, low]

## in the water, 17 m down, 1 m over the sand, a tree that leans toward her 1.2 m ahead (its bark in reach of her look at every height, a piece each 0.9 m) or a ledge of rock 1 m high 4 m ahead: s seconds, stick -> [how far she rose, her largest speed up, her height over the ledge as she crosses its edge]
func _float(s_: float, stick: float, tree: bool, slope := 0.0) -> Array:
	var s = Swimmer.new(); var sand := -18.4; s.set_pose(Vector3(0.0, sand + 1.1, 0.0), PI * 0.5, 0.0)      # (she looks along -x)
	var under := func(x: float, _z: float, from: float) -> float:
		if slope > 0.0: return sand - x * slope
		if tree: return sand if x > -1.2 else maxf(sand, minf(sand + floorf((from - sand) / 0.9) * 0.9, sand + 9.0))
		return sand if x > -4.0 else sand + 1.0
	var env := {"floor_height": func(x: float, z: float) -> float: return under.call(x, z, s.pos.y), "floor_under": under, "terrain_normal": func(_x: float, _z: float) -> Vector3: return Vector3.UP}
	var y0: float = s.pos.y; var rose := 0.0; var fast := 0.0; var over := INF
	for n in int(s_ / DT):
		s.update(DT, {"forward": stick if n > 30 else 0.0}, env); rose = maxf(rose, s.pos.y - y0); fast = maxf(fast, s.vel.y)
		if OS.get_environment("SHOW") != "" and n % 30 == 0: print("  %.1f x %.2f y %.2f v %.2f floor seen %.2f" % [n * DT, s.pos.x, s.pos.y - sand, s.vel.length(), s.floor_seen - sand])
		if s.pos.x < -4.0 and over == INF: over = s.pos.y - sand - 1.0
	return [rose, fast, over]

func _initialize() -> void:
	var e1 := _walk(-10.6, 0.06); _say(e1[0] <= 0.06 and e1[1] < 0.1, "E1 pushed back onto the ledge from over the deep: at most %.0f mm a step (60), %.2f m over where she stood (0.1)" % [e1[0] * 1000.0, e1[1]])
	var e2 := _walk(-10.6, 0.06, 0.02); _say(e2[0] <= 0.09 and e2[1] < 0.8, "E2 the same in a jump: at most %.0f mm a step (90), %.2f m high (0.8)" % [e2[0] * 1000.0, e2[1]])
	var e3 := _walk(-10.6, 0.0); _say(e3[2] < -0.5 and e3[2] > -2.0, "E3 off the edge with nothing in her way: %.2f m lower half a second later (0.5 to 2)" % -e3[2])
	var e4 := _walk(-10.6, 0.25, -1.0, 0.25); _say(e4[0] <= 0.06 and e4[1] < 0.35, "E4 pushed onto ground 25 cm higher: at most %.0f mm a step (60), %.2f m higher in the end (0.35)" % [e4[0] * 1000.0, e4[1]])
	var e5 := _float(15.0, 0.0, true); _say(e5[0] < 0.30, "E5 hanging still beside a leaning tree for 15 s she rises at most %.2f m (0.30), %.2f m/s" % [e5[0], e5[1]])
	var e6 := _float(8.0, 1.0, false); _say(e6[2] > 0.10 and e6[2] < 1.6, "E6 swimming at a ledge 1 m high she lifts herself over it: her eye %.2f m over its edge at full speed (0.10 to 1.6; 0.13 until now)" % e6[2])
	var e7 := _float(10.0, 0.0, false, 0.25); _say(e7[0] > 0.9 and e7[0] < 1.1, "E7 hanging still over sand that rises ahead by 14 degrees she keeps clear of it as before: %.2f m up (0.9 to 1.1)" % e7[0])
	print("girl ledge: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad else 0)

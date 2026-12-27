## The ship comes when she calls (core/m09_vessel/ship_comes.gd), in made-up seas, with the real drive (submersible.gd) and nothing that pushes the hull out of rock: it has to find its way by itself.
## C1 it comes and rests 3.2 to 5.5 m from her, in time   C2 on the way the hull never touches anything (a disc of 1.9 m, 1.6 m under its middle)   C3 beside her it goes at walking pace, and never nearer than 2.9 m
## C4 where no way leads to her it goes as near as it can, and says so   C5 she swims on and it follows   C6 no tick feels out more than 60 spots, a look takes under 3 s   C7 it leaves room to get in under it
## Run: godot --headless --path . --script res://tests/test_ship_comes.gd [-- --fault straight|blind|coarse]      straight: it goes straight at her, as Thalassa's did; blind: it feels nothing. coarse: thin branches slip between its feelers. All must fail.
extends SceneTree
const Comes := preload("res://core/m09_vessel/ship_comes.gd"); const Sub := preload("res://core/m09_vessel/submersible.gd")
const DT := 1.0 / 60.0
var fails := 0; var fault := ""; var bumps := []
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func _flat(_x: float, _z: float) -> float: return -12.0
func _wall(x: float, z: float) -> float: return -0.5 if absf(z + 20.0) < 2.0 and not (x > 12.0 and x < 19.0) else -12.0      # up to the surface, with one gap
func _reef(x: float, z: float) -> float:
	var h := -9.0 + 0.8 * sin(x * 0.21) * cos(z * 0.17)
	for b in bumps: if Vector2(x - b[0], z - b[1]).length() < b[2]: h = maxf(h, b[3])
	return h
func _needles(x: float, z: float) -> float:      # 0.3 m thick, every 4 m, always between the spots a ray tries
	var q := Vector2(fposmod(x, 5.0) - 3.125, fposmod(z, 5.0) - 3.125); return -7.0 if q.length() < 0.15 and Vector2(x, z).length() > 4.0 and Vector2(x - 2.0, z + 45.0).length() > 5.0 else -11.0
func _wide(x: float, z: float, top: Callable) -> float:
	var h := -INF; for a in range(-9, 10): for b in range(-9, 10): if Vector2(a, b).length() * 0.1 < Comes.FEELER: h = maxf(h, float(top.call(x + a * 0.1, z + b * 0.1)))
	return h
func _ring(x: float, z: float) -> float: var d := Vector2(x, z + 40.0).length(); return -0.3 if d > 7.0 and d < 11.0 else -10.0
func _shore(_x: float, z: float) -> float: return clampf(-14.0 - z * 0.3, -14.0, 1.0)      # the sea floor rises to a beach 47 m off

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--fault"): fault = a[a.find("--fault") + 1]
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in 90: bumps.append([rng.randf_range(-25, 25), rng.randf_range(-62, 6), rng.randf_range(0.6, 2.6), rng.randf_range(-7.5, -2.0)])
	bumps = bumps.filter(func(b): return Vector2(b[0], b[1]).length() > 6.0 and Vector2(b[0] - 3.0, b[1] + 55.0).length() > 6.5)
	var none := func(p: Vector3, _t: float) -> Vector3: return p
	_go("open water", _flat, Vector3(0, -6, 0), Vector3(5, -7, -45), none, 40.0, true)
	_go("a wall with one gap", _wall, Vector3(0, -7, 0), Vector3(-6, -8, -40), none, 60.0, true)
	_go("a reef full of towers", _reef, Vector3(0, -6, 0), Vector3(3, -6.5, -55), none, 60.0, true)
	_go("behind it", _flat, Vector3(0, -6, 0), Vector3(2, -5, 22), none, 30.0, true)
	_go("she is close already", _flat, Vector3(0, -6, 0), Vector3(5, -6, 1), none, 12.0, true)
	_go("thin tall branches", _needles, Vector3(0, -6, 0), Vector3(2, -6.5, -45), none, 60.0, true)
	_go("walls all round her", _ring, Vector3(0, -6, 0), Vector3(0, -7, -40), none, 60.0, false)
	_go("she stands in the shallows", _shore, Vector3(0, -6, 0), Vector3(0, -0.8, -44), none, 60.0, false)
	_go("she swims on", _reef, Vector3(0, -6, 0), Vector3(3, -6.5, -40), func(p: Vector3, t: float) -> Vector3: return p + Vector3(0.6, 0, -0.5) * clampf(t - 3.0, 0.0, 12.0), 75.0, true)
	print("SHIP COMES ", fails, " failed"); quit(1 if fails > 0 else 0)

func _go(n: String, top: Callable, at: Vector3, her0: Vector3, path: Callable, most: float, reach: bool) -> void:
	var s = Sub.new(); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m09_vessel/small_sub.json")).drive
	for k in rec: if k != "probes": s.config[k] = rec[k]
	s.config.surface_y = 0.0; s.set_pose(at, 0.0); var c = Comes.new(); var t := 0.0; var deep := 0.0; var near := INF; var hasty := 0.0; var asks := 0; var look := 0.0; var fast := 0.0; var where := Vector3.ZERO; var rest := -1.0
	var sees := func(p: Vector3, q: Vector3) -> bool:
		for i in 12: var m := p.lerp(q, i / 12.0); if top.call(m.x, m.z) > m.y: return false
		return true
	var feel := top if fault != "blind" else _flat
	c.calls(s.pos, her0)
	while t < most:
		var her: Vector3 = path.call(her0, t); var was: int = c.asked
		var w := {"pos": s.pos, "vel": s.vel, "yaw": s.yaw, "aim_yaw": s.aim_yaw, "aim_pitch": s.aim_pitch, "her": her, "water": 0.0, "top_at": feel, "sees": sees}; if fault != "coarse": w.feel_at = _wide.bind(feel)
		var i: Dictionary = c.step(DT, w)
		if fault == "straight" and c.state == "comes" and c.path.size() > 2: c.path = PackedVector3Array([s.pos, c.goal]); c._i = 1
		asks = maxi(asks, c.asked - was); look += DT * float(c.state == "looks"); s.update(DT, i, {}); t += DT
		var d := Vector2(s.pos.x - her.x, s.pos.z - her.z).length(); near = minf(near, d); fast = maxf(fast, s.speed()); if d < 7.0: hasty = maxf(hasty, Vector2(s.vel.x, s.vel.z).length())
		for k in 48: var r := 1.9 if k < 16 else 1.3 if k < 32 else 0.7; var h: float = float(top.call(s.pos.x + r * cos(k * PI / 8.0), s.pos.z + r * sin(k * PI / 8.0))) - (s.pos.y - 1.6); if h > deep: deep = h; where = s.pos
		if not c.on(): rest = t; break
	var her: Vector3 = path.call(her0, t); var d := Vector2(s.pos.x - her.x, s.pos.z - her.z).length(); var room: float = s.pos.y - float(top.call(s.pos.x, s.pos.z))
	print("-- %s: %s after %.1f s, looked %.2f s (%d cells, %d felt), %.1f m from her, %.1f m higher, nearest %.1f, at most %.1f m/s, near her %.1f, touched %.2f m at %s, %d corners" % [n, c.state, rest, look, c.cells, c.asked, d, s.pos.y - her.y, near, fast, hasty, deep, str(where.snapped(Vector3.ONE * 0.1)), c._i])
	if reach: ok(c.state == "here" and d > 3.2 and d < 5.5 and absf(s.pos.y - her.y) < 2.4, n + ": C1 it rests beside her")
	else: ok(c.state == "cannot" and d < at.distance_to(her) * 0.65, n + ": C4 as near as it can, and it says so")
	ok(deep <= 0.0, n + ": C2 it touches nothing"); ok(hasty < 2.0 and near > 2.9, n + ": C3 slowly beside her, and never near enough to push her"); ok(asks <= 60 and look < 3.0, n + ": C6 the look costs little")
	ok(room > 2.65, n + ": C7 room to get in under it, %.1f m" % room)

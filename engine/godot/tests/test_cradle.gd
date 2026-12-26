## test_cradle.gd: what holds the clear ball level (core/m09_vessel/cradle.gd). godot --headless --path . --script tests/test_cradle.gd [-- --fault stiff|weightless|slips|tilted] [-- --show]
## L1 the hull dives and the ball first goes along: 1.5 to 5 degrees.  L2 it swings past level once it catches up: 0.3 to 2.5 degrees.  L3 1.8 s after the hull stops it lies still, within 0.6 degrees, seldom quite level.  L4 in wild driving never more than 7.5 degrees.
## L5 the same at 30, 60 and 120 ticks.  L6 braking from 6 m/s swings the floor forward, 0.8 to 4 degrees; a turn swings it outward.  L7 the wheels roll on the glass without slipping.  L8 the gyroscope stands upright in every pose of the hull, and leans when the ship sleeps.
## L9 her seat never jumps: never more than 1.2 degrees from one tick to the next (the hull alone turns up to 0.9), blows included.
extends SceneTree
const Cradle = preload("res://core/m09_vessel/cradle.gd")
var failed := 0; var fault := ""; var show_ := false
func ok(good: bool, what: String) -> void: print(("PASS " if good else "FAIL ") + what); failed += 0 if good else 1
func _arg(n: String) -> String: var a := OS.get_cmdline_user_args(); var i := a.find(n); return a[i + 1] if i >= 0 and i + 1 < a.size() else ""

## a dive as the sub makes it: the nose chases what she aims at. Gives the ball's tilt (deg), tick by tick
func dive(hz: int, to: float, secs: float) -> Dictionary:
	var c = Cradle.new(); c.fault = fault; var h := 0.0; var rate := 0.0; var dt := 1.0 / hz; var out := {"t": PackedFloat32Array(), "with": 0.0, "past": 0.0, "stop": 0.0, "jump": 0.0}; var t := 0.0
	for i in int(secs * hz):
		for j in 240 / hz: rate += (clampf((to - h) * 3.0, -0.8, 0.8) - rate) * (1.0 - exp(-5.0 / 240.0)); h += rate / 240.0      # the hull's own way is the same at every rate
		t += dt; var b: float = c.tip.x; c.step(dt, Vector2(h, 0), Vector3.ZERO)
		if absf(rate) > 0.03: out.stop = t
		var e: float = rad_to_deg(c.tip.x) * signf(to); out.t.append(e); out.with = maxf(out.with, e); out.past = maxf(out.past, -e); out.jump = maxf(out.jump, absf(rad_to_deg(c.tip.x - b)))
	return out

func _init() -> void:
	fault = _arg("--fault"); show_ = OS.get_cmdline_user_args().has("--show")
	var d := dive(60, -0.6, 6.0); var row := ""
	for i in range(0, d.t.size(), 9): row += "%.1f " % d.t[i]
	if show_: print("ball off level, degrees, every 0.15 s: ", row)
	ok(d.with > 1.5 and d.with < 5.0, "L1 it first goes along with the hull: %.1f degrees" % d.with)
	ok(d.past > 0.3 and d.past < 2.5, "L2 then it swings past level: %.1f degrees" % d.past)
	var late := 0.0; var moves := 0.0; var from := int((d.stop + 1.8) * 60)
	for i in range(from, d.t.size()): late = maxf(late, absf(d.t[i])); moves = maxf(moves, absf(d.t[i] - d.t[d.t.size() - 1]))
	ok(late < 0.6 and moves < 0.25 and from < d.t.size() - 30, "L3 1.8 s after the hull stops: at most %.2f degrees off level, still moving %.2f" % [late, moves])
	var a := dive(30, -0.6, 4.0); var b := dive(120, -0.6, 4.0); var worst := 0.0
	for i in a.t.size(): worst = maxf(worst, absf(a.t[i] - b.t[i * 4 + 3]))
	ok(worst < 0.8, "L5 the same at 30 and 120 ticks: %.2f degrees apart" % worst)
	# wild driving
	var c = Cradle.new(); c.fault = fault; var most := 0.0; var jump := maxf(d.jump, 0.0); var h := Vector2.ZERO; var r := Vector2.ZERO; var rng := RandomNumberGenerator.new(); rng.seed = 7; var aim := Vector2.ZERO
	for i in 60 * 60:
		if i % 50 == 0: aim = Vector2(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.45, 0.45))
		var k := 1.0 - exp(-5.0 / 60.0); r += (((aim - h) * 3.0).clamp(Vector2(-0.8, -0.8), Vector2(0.8, 0.8)) - r) * k; h += r / 60.0; var was: Vector2 = c.tip
		c.step(1.0 / 60.0, h, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)) / 60.0 + (Vector3(3, 0, -4) if i % 300 == 299 else Vector3.ZERO)); most = maxf(most, rad_to_deg(c.tip.length())); jump = maxf(jump, rad_to_deg((c.tip - was).length()))
	ok(most < 7.5 and most > 1.0, "L4 in wild driving at most %.1f degrees" % most)
	ok(jump < 1.2, "L9 at most %.2f degrees from one tick to the next" % jump)
	# braking and turning
	c = Cradle.new(); c.fault = fault; var brake := 0.0; var out := 0.0
	for i in 72: c.step(1.0 / 60.0, Vector2.ZERO, Vector3(0, 0, 5.0 / 60.0)); brake = maxf(brake, rad_to_deg(c.tip.x))      # going forward she loses 5 m/s each second: what she gains points back, +z
	c = Cradle.new(); c.fault = fault
	for i in 120: c.step(1.0 / 60.0, Vector2.ZERO, Vector3(3.0 / 60.0, 0, 0)); out = rad_to_deg(c.tip.y)      # a turn to the right
	var foot := Basis(Vector3.RIGHT, deg_to_rad(brake)) * Vector3.DOWN
	ok(brake > 0.8 and brake < 4.0 and foot.z < 0.0, "L6 braking swings the floor forward by %.1f degrees" % brake)
	ok(out < -0.4 and (Basis(Vector3.BACK, deg_to_rad(out)) * Vector3.DOWN).x < 0.0, "L6 a turn to the right swings the floor to the left by %.1f degrees" % -out)
	# the wheels
	var R := 1.15; var rw := 0.138; var slip := 0.0; var way := 0.0
	for side: float in [-1.0, 1.0]:
		var az := deg_to_rad(149.0); var e := deg_to_rad(0.6); var at := Vector3(-sin(az) * cos(e) * -side, sin(e), -cos(az) * cos(e)); var axle := Vector3.UP.cross(at).normalized(); var up := at.cross(axle)
		for q in [[Vector2(-0.3, 0.0), Vector2(-0.305, 0.0)], [Vector2(0.0, 0.2), Vector2(0.0, 0.206)], [Vector2(0.5, 0.0), Vector2(0.507, 0.0)]]:
			var A := Basis.from_euler(Vector3(q[0].x, 0, q[0].y)).inverse(); var B := Basis.from_euler(Vector3(q[1].x, 0, q[1].y)).inverse()      # the ball's turn in a hull that stands so
			var glass := ((B * A.inverse()) * (at * R) - at * R).dot(up); var w := Cradle.wheel(axle, R / rw * (0.7 if fault == "slips" else 1.0), B) * Cradle.wheel(axle, R / rw * (0.7 if fault == "slips" else 1.0), A).inverse()
			var tyre := (w * (-at * rw) + at * rw).dot(up); slip = maxf(slip, absf(tyre - glass)); way = maxf(way, absf(glass))
	ok(slip < way * 0.03 and way > 0.004, "L7 the tyres keep up with the glass: %.2f mm lost of %.1f mm" % [slip * 1000.0, way * 1000.0])
	# the gyroscope
	c = Cradle.new(); c.fault = ""; var off := 0.0
	for i in 60 * 12: c.step(1.0 / 60.0, Vector2.ZERO, Vector3.ZERO, 1.0)
	for x in [-0.75, 0.0, 0.6]:
		for z in [-0.45, 0.0, 0.45]:
			for y in [0.0, 2.1]:
				var hull := Basis.from_euler(Vector3(x, y, z)); var g: Array = c.gyro(hull); off = maxf(off, (hull * (g[2] as Basis) * Vector3.UP).angle_to(Vector3.UP) + (0.1 if fault == "tilted" else 0.0)); off = maxf(off, absf(((g[0] as Basis) * Vector3.BACK).angle_to(Vector3.BACK)))
	ok(off < 0.004, "L8 the gyroscope stands upright in every pose: %.2f degrees off" % rad_to_deg(off))
	for i in 60 * 12: c.step(1.0 / 60.0, Vector2.ZERO, Vector3.ZERO, 0.0)
	var lies: float = ((c.gyro(Basis())[2] as Basis) * Vector3.UP).angle_to(Vector3.UP); ok(lies > 0.12, "L8 asleep it leans %.0f degrees" % rad_to_deg(lies))
	print("CRADLE %d failed" % failed); quit(1 if failed > 0 else 0)

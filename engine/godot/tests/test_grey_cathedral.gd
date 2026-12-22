## Grey cathedral play test 0.1.0 (22 Dec 2026): the Blue Hole and the great hall under it, played by script through the game's own input
## (tests/test_grey_garden.gd: the same visitor, another plan) and measured against sandboxes/grey_cathedral/PASS.md.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_cathedral.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_cathedral/profile.json"

func _colony_at(sp: String) -> Vector3: return _col(sp).sim.middle

func _calm() -> Array:
	see_m = 25.0; rider_sp = "manta"; ride_to = w(-29, -41, -4.6)
	return [
		["mark", "ring"], ["look", w(6, 30, -4), 1.0], ["go", w(8, 52, -4.2), 1.0, 2.0], ["go", w(6, 31, -1.6), 1.0, 1.5],
		["mark", "lip"], ["go", w(4, 18, -2.6), 0.5, 1.5], ["look", w(3, -4, -40), 2.5], ["mark", "drop"],
		["go", w(3, 9, -14), 1.0, 2.0], ["go", w(-5, -4.5, -25), 0.9, 1.5], ["mark", "hall"], ["look", w(-40, -10, -34), 2.5], ["look", w(40, -10, -30), 2.5],
		["go", w(2, 15.5, -28), 0.6, 1.5], ["mark", "ray"], ["film", "manta", 45.0, 1], ["mark", "ray done"],
		["go", w(5, 2, -37.5), 0.8, 1.5], ["mark", "sweepers"], ["film", "glassy_sweeper", 25.0], ["mark", "sweepers done"],
		["go", w(-20, -8, -38), 1.0, 2.0], ["go", w(-29, -9.5, -42), 0.7, 1.5], ["mark", "sharks"], ["go", w(-33.5, -10.5, -44.3), 0.3, 1.0],
		["film", "whitetip", 60.0, 2], ["creep", 30.0], ["mark", "sharks done"],
		["go", w(-32, 6, -34), 0.8, 2.0], ["go", w(-27, 22, -30), 0.6, 1.5], ["mark", "night"], ["wait", func(): return _col("ostracod").sim.trust > 0.95, 45.0, func(): return w(-30, 31, -21)],
		["film", "ostracod", 20.0], ["mark", "night done"],
		["go", w(-2, 14, -29), 0.8, 2.0], ["go", w(2, 10.5, -27.6), 0.3, 1.0], ["mark", "ride"], ["wait", func(): return _turtle().brain.s > 381.0 or _turtle().brain.state == 0, 120.0, _turtle_pos],
		["catch", 90.0], ["ride", 90.0], ["mark", "out"], ["look", w(0, 0, -6), 4.0], ["end"]]

func _rushed() -> Array:
	see_m = 25.0; rider_sp = "manta"; ride_to = w(-29, -41, -4.6)
	return [
		["mark", "ring"], ["go", w(8, 52, -4.2), 2.0, 2.0], ["go", w(6, 31, -1.6), 2.0, 1.5], ["mark", "drop"], ["go", w(3, 9, -14), 2.0, 2.0], ["go", w(2, 4, -23), 2.0, 2.0],
		["mark", "ray"], ["chase", 10.0], ["film", "manta", 8.0], ["mark", "sweepers"], ["go", w(5, -6, -36), 2.0, 2.0], ["film", "glassy_sweeper", 6.0],
		["mark", "sharks"], ["go", w(-20, -8, -38), 2.0, 2.0], ["go", w(-37, -11, -45), 2.0, 2.0], ["film", "whitetip", 8.0],
		["mark", "night"], ["go", w(-28, 24, -27), 2.0, 2.0], ["film", "ostracod", 8.0], ["mark", "done"], ["end"]]

func _row() -> Array:
	var ra = _turtle().brain
	return [snappedf(_col("whitetip").sim.out_share(), 0.01), snappedf(_col("ostracod").sim.trust, 0.01), ra.state, snappedf(ra.trust, 0.01), snappedf(ra.s, 1), _sun()]

## 1 when she could see the open hole from here: a clear line to somewhere in the shaft's mouth
func _sun() -> int:
	var eye: Vector3 = g.girl.eye_point()
	for q in [w(0, 0, -5), w(9, 6, -7), w(-9, -6, -7), w(6, -9, -7)]:
		if g.services.world.ray(eye, q).is_empty(): return 1
	return 0

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "rock between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

## Grey low way play test 0.1.0 (22 Dec 2026): from the canyon's floor by the crack in the reef into the First Cave and up the Chimney, played
## by script through the game's own input (tests/test_grey_garden.gd: the same visitor, another plan), measured against sandboxes/grey_low_way/PASS.md.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_low_way.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_garden.gd"

func _record() -> String: return "res://sandboxes/grey_low_way/profile.json"

func _calm() -> Array:
	rider_sp = "manta"
	return [
		["mark", "canyon"], ["go", w(116, 15, -16.2), 0.7, 1.5], ["mark", "ray"], ["film", "manta", 45.0, 1], ["mark", "ray done"],
		["go", w(104, 13.2, -13.2), 0.8, 1.5], ["mark", "crack"], ["go", w(95.5, 8.2, -10.8), 0.4, 1.0], ["film", "chromis", 25.0], ["mark", "crack in"],
		["go", w(87.2, -1.9, -10.2), 0.9, 1.5], ["go", w(82.5, -10.2, -9.9), 0.9, 1.5], ["go", w(74.8, -16.7, -8.8), 0.9, 1.5], ["go", w(63.7, -21.3, -7.8), 0.9, 1.5], ["go", w(55, -24.8, -9.8), 0.9, 1.5],
		["go", w(48.6, -25.6, -12.6), 0.9, 1.5], ["go", w(41, -24, -15.0), 0.7, 1.2], ["mark", "cave door"], ["go", w(33.5, -22.2, -15.9), 0.5, 1.0], ["mark", "in"], ["look", w(18, -18.5, -12), 2.5],
		["go", w(31.0, -20.2, -16.6), 0.3, 0.8], ["mark", "sharks"], ["film", "nurse_shark", 45.0, 2], ["mark", "sharks done"], ["creep", 40.0],
		["go", w(22, -20.5, -12.0), 0.7, 1.2], ["go", w(17.8, -23.4, -9.2), 0.5, 1.0], ["mark", "seat"], ["film", "glassy_sweeper", 30.0], ["look", w(17.5, -18, -4), 2.5], ["mark", "seat done"],
		["mark", "leave"], ["go", w(11, -18.5, -13.5), 0.6, 1.2], ["go", w(6.2, -15, -16.2), 0.7, 1.2], ["mark", "out"], ["go", w(-2, -15.1, -15.4), 0.8, 1.2], ["go", w(-11.6, -15.1, -13.2), 0.9, 1.5], ["go", w(-21.3, -12.9, -10.0), 0.9, 1.5], ["go", w(-30.6, -10.2, -7.4), 0.5, 1.2],
		["mark", "ledge"], ["film", "damselfish", 40.0, 2], ["mark", "ledge done"],
		["go", w(-42, -6.4, -6.6), 0.9, 1.5], ["go", w(-55.8, -2.6, -9.2), 0.9, 1.5], ["go", w(-70.9, 2.8, -12.6), 0.9, 1.5], ["go", w(-85.6, 9, -13.2), 0.9, 1.5], ["go", w(-97, 12.4, -13.0), 0.9, 1.5], ["go", w(-107, 12.6, -13.4), 0.9, 1.5],
		["mark", "chimney"], ["go", w(-115.2, 15.4, -13.9), 0.7, 1.0], ["go", w(-121.8, 20.8, -13.8), 0.5, 0.9], ["look", w(-123.6, 22.2, -4), 2.0], ["go", w(-123.4, 21.5, -8), 0.7, 0.9], ["go", w(-123.7, 22.2, -4), 0.8, 0.9], ["go", w(-123.6, 22.4, -1.8), 0.8, 0.8],
		["mark", "top"], ["look", w(-150, 10, -5), 4.0], ["end"]]

func _rushed() -> Array:
	rider_sp = "manta"
	return [
		["mark", "canyon"], ["go", w(116, 15, -16.2), 1.0, 1.5], ["mark", "ray"], ["chase", 6.0], ["film", "manta", 6.0], ["go", w(104, 13.2, -13.2), 1.0, 1.5], ["mark", "crack"], ["go", w(95.5, 8.2, -10.8), 1.0, 1.5],
		["go", w(87.2, -1.9, -10.2), 1.0, 1.5], ["go", w(82.5, -10.2, -9.9), 1.0, 1.5], ["go", w(74.8, -16.7, -8.8), 1.0, 1.5], ["go", w(63.7, -21.3, -7.8), 1.0, 1.5], ["go", w(55, -24.8, -9.8), 1.0, 1.5], ["go", w(48.6, -25.6, -12.6), 1.0, 1.5],
		["go", w(41, -24, -15.0), 1.0, 1.5], ["mark", "cave door"], ["go", w(33.5, -22.2, -15.9), 1.0, 1.2], ["mark", "in"], ["go", w(20, -20, -12), 1.0, 1.5], ["go", w(6.2, -15, -16.2), 1.0, 1.5], ["mark", "out"], ["go", w(-2, -15.1, -15.4), 1.0, 1.5], ["go", w(-11.6, -15.1, -13.2), 1.0, 1.5],
		["go", w(-21.3, -12.9, -10.0), 1.0, 1.5], ["go", w(-33, -9.4, -6.6), 1.0, 1.5], ["go", w(-42, -6.4, -6.6), 1.0, 1.5], ["go", w(-55.8, -2.6, -9.2), 1.0, 1.5], ["go", w(-70.9, 2.8, -12.6), 1.0, 1.5], ["go", w(-85.6, 9, -13.2), 1.0, 1.5], ["go", w(-97, 12.4, -13.0), 1.0, 1.5], ["go", w(-107, 12.6, -13.4), 1.0, 1.5],
		["mark", "chimney"], ["go", w(-115.2, 15.4, -13.9), 1.0, 1.0], ["go", w(-121.8, 20.8, -13.8), 1.0, 0.9], ["go", w(-123.4, 21.5, -8), 1.0, 0.9], ["go", w(-123.7, 22.2, -4), 1.0, 0.9], ["go", w(-123.6, 22.4, -1.8), 1.0, 0.8], ["mark", "top"],
		["go", w(-36, -8, -4.0), 2.0, 3.0], ["film", "damselfish", 8.0], ["mark", "done"], ["end"]]

func _row() -> Array:
	var ra = _turtle().brain; var sky = g.find_child("SkyShare", true, false)
	return [snappedf(_col("nurse_shark").sim.out_share(), 0.01), snappedf(_col("glassy_sweeper").sim.out_share(), 0.01), ra.state, snappedf(ra.trust, 0.01), snappedf(sky.seen, 0.01) if sky != null else -1.0]

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "rock between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

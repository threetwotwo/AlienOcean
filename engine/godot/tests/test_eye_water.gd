## The water the eye is in (deep water thread, 11 Dec 2026; WaterOptics.eye_optics, WorldRoot._water_optics).
##  E1 over the lagoon (floor 0-20 m) the water is exactly the lagoon's (optics(cdom, scat_k, 0)): the approved look.
##  E2 over the abyss (floor 1000 m) a, b, bb and Rrs are the open ocean's (WaterOptics.OCEAN).
##  E3 no seam: a, b change by under 2 % of their lagoon-to-ocean span per 1 m of floor depth, 0..200 m.
##  E4 the twilight zone: 250 m down over the abyss the sun's blue (w_Td's loss, (a + bb) / 0.9 below the knee) is
##     brighter than 2^-10 of the surface's (the lagoon's water gave 2^-19: the black screen). Planted fault (--fault):
##     the floor depth ignored (always the lagoon's water) must fail E4.
##  E5 a tank's water has none of the lagoon's silt (WorldRoot.interior_lux; 22 Dec the lagoon's redone light had turned the
##     aquarium grey). Planted fault (--fault): the room takes the lagoon's water, must fail E5.
## Run: godot --headless --path . --script res://tests/test_eye_water.gd [-- --fault]
extends SceneTree

var bad := 0
func _ok(name: String, ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + msg)
	if not ok: bad += 1

func _init():
	var fault := "--fault" in OS.get_cmdline_user_args()
	var cd: float = WaterOptics.LOOK_SET.cdom; var sk: float = WaterOptics.LOOK_SET.scat_k
	var ev := func(fd: float) -> Dictionary: return WaterOptics.eye_optics(cd, sk, 0.0, 0.0 if fault else fd)
	var lag := WaterOptics.optics(cd, sk, 0.0)
	var e1 := true
	for fd in [0.0, 2.4, 5.0, 12.0, 20.0]:
		var o: Dictionary = ev.call(fd)
		e1 = e1 and o.a == lag.a and o.b == lag.b and o.bb == lag.bb and o.rrs == lag.rrs
	_ok("E1", e1, "lagoon water exact over floors 0-20 m")
	var oc: Dictionary = WaterOptics.eye_optics(cd, sk, 0.0, 1000.0)
	_ok("E2", oc.a.is_equal_approx(WaterOptics.OCEAN.a) and oc.b.is_equal_approx(WaterOptics.OCEAN.b) and oc.rrs.is_equal_approx(WaterOptics.OCEAN.rrs), "ocean water over the abyss a %s" % [oc.a])
	var span: Vector3 = (WaterOptics.OCEAN.a - lag.a).abs() + (WaterOptics.OCEAN.b - lag.b).abs()
	var worst := 0.0
	var prev: Dictionary = WaterOptics.eye_optics(cd, sk, 0.0, 0.0)
	for i in range(1, 201):
		var o: Dictionary = WaterOptics.eye_optics(cd, sk, 0.0, float(i))
		var d: Vector3 = (o.a - prev.a).abs() + (o.b - prev.b).abs()
		for k in 3: worst = maxf(worst, d[k] / maxf(span[k], 1e-9))
		prev = o
	_ok("E3", worst < 0.02, "largest step per metre %.4f of the span" % worst)
	var od: Dictionary = ev.call(1000.0)
	var kb: float = (od.a.z + od.bb.z) / 0.9
	var stops := -kb * 247.0 / log(2.0)
	_ok("E4", stops > -10.0, "blue at 250 m over the abyss 2^%.1f of the surface's" % stops)
	var wr := WorldRoot.new(); var out := WaterOptics.silt(wr.scat_k) * wr.lagoon_share(0.0)
	if not fault: wr.interior_lux = 200.0
	var in_ := WaterOptics.silt(wr.scat_k); var share := wr.lagoon_share(0.0)
	_ok("E5", in_ == 0.0 and share == 0.0 and out > 0.0, "silt per m: lagoon %.4f, tank %.4f (its share of lagoon light %.1f)" % [out, in_, share]); wr.free()
	print("EYE WATER %s" % ("OK" if bad == 0 else "FAILED %d" % bad))
	quit(1 if bad else 0)

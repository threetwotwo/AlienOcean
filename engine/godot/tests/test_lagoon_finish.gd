## The sunny lagoon's finish (key frame lead, 22 Dec 2026): WorldRoot gives the picture its fuller colour and firmer curve (FILM_SAT, FILM_CON) in
## full sun, in the lagoon and in the air above it, and nowhere else: dusk, grey days, night and the deep were picked by eye on the old finish.
## Checks: LF1 noon, 1 m down: the lagoon's finish; LF2 noon, in the air: the same; LF3 midnight, 1 m down: the old one, at night's share of
## colour; LF4 noon, 60 m down: the old one; LF5 going down from 1 to 60 m it never jumps (no step over a tenth per metre); LF6 sunset (18:00) and a
## full grey deck at noon, under water and above: the old one, a cloudy sky's share of colour aside; LF7 from 16:00 to 18:30 it goes without a jump
## (a tenth per 5 minutes); LF8 the same above the water, its brightness too; LF9 a level's own water ("water" in its manifest)
## is taken when it comes and given back when it goes.
## LF11 facing the sun under water the eye closes, close over the ground, looking away, at night and in the air it does not
## Run: godot --headless --path . --script res://tests/test_lagoon_finish.gd [-- --fault]   (exit 0 = pass; --fault asks for the old finish in the air)
extends SceneTree

var wr: WorldRoot; var cam: Camera3D; var frame := 0; var ok := true

func _initialize() -> void:
	wr = WorldRoot.new(); root.add_child(wr); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.current = true; wr.attach_camera(cam)

func _at(hours: float, up: float) -> Vector2:
	wr.hours = hours; cam.global_position = Vector3(0, wr.water.level + up, 0); wr.apply(cam.global_position.y)
	return Vector2(wr.env.adjustment_saturation, wr.env.tonemap_agx_contrast)

func _check(id: String, got: Vector2, want: Vector2) -> void:
	var good := got.distance_to(want) < 0.01; ok = ok and good
	print("%s strength %.3f contrast %.3f (want %.3f %.3f): %s" % [id, got.x, got.y, want.x, want.y, "PASS" if good else "FAIL"])

func _process(_d: float) -> bool:
	frame += 1
	if frame < 3: return false
	var old := Vector2(WorldRoot.SOFT_GLOW.adjustment_saturation, WorldRoot.AGX_CON); var film := Vector2(WorldRoot.FILM_SAT, WorldRoot.FILM_CON)
	_check("LF1 noon in the lagoon", _at(12.0, -1.0), film)
	_check("LF2 noon in the air", _at(12.0, 1.5), old if "--fault" in OS.get_cmdline_user_args() else film)   # (22 Dec: the lagoon from above has the same finish by day)
	_check("LF3 midnight in the lagoon", _at(0.0, -1.0), Vector2(old.x * (1.0 - WorldRoot.night_desat), old.y))
	_check("LF4 noon, 60 m down", _at(12.0, -60.0), old)
	var last := _at(12.0, -1.0); var jump := 0.0
	for m in range(2, 61): var v := _at(12.0, -float(m)); jump = maxf(jump, v.distance_to(last)); last = v
	print("LF5 largest step going down 1 m: %.3f (want under 0.1): %s" % [jump, "PASS" if jump < 0.1 else "FAIL"]); ok = ok and jump < 0.1
	_check("LF6 sunset in the lagoon", _at(18.0, -1.0), old * Vector2(1.0 - WorldRoot.night_desat * wr.night_weight(wr.state.total), 1.0))
	_check("LF6 sunset in the air", _at(18.0, 1.5), old * Vector2(1.0 - WorldRoot.night_desat * wr.night_weight(wr.state.total), 1.0))
	wr.sky_overcast = 1.0; _check("LF6 a grey noon in the lagoon", _at(12.0, -1.0), old * Vector2(1.0 - WorldRoot.storm_desat, 1.0)); _check("LF6 a grey noon in the air", _at(12.0, 1.5), old * Vector2(1.0 - WorldRoot.storm_desat, 1.0)); wr.sky_overcast = 0.0
	last = _at(16.0, -1.0); jump = 0.0
	for i in range(1, 31):
		var v := _at(16.0 + i / 12.0, -1.0); jump = maxf(jump, v.distance_to(last)); last = v
	print("LF7 16:00 to 18:30, largest step in 5 minutes: %.3f (want under 0.1): %s" % [jump, "PASS" if jump < 0.1 else "FAIL"]); ok = ok and jump < 0.1
	last = _at(14.0, 1.5); jump = 0.0; var e0: float = wr.exposure; var ej := 0.0
	for i in range(1, 55):
		var v := _at(14.0 + i / 12.0, 1.5); jump = maxf(jump, v.distance_to(last)); last = v
		if i <= 36: ej = maxf(ej, absf(log(wr.exposure / e0) / log(2.0)))   # to 17:00: after that the eye opens for dusk, as before
		e0 = wr.exposure
	print("LF8 above the water, 14:00 to 18:30, largest step in 5 minutes: %.3f, light %.2f stops (want under 0.1 and 0.2): %s" % [jump, ej, "PASS" if jump < 0.1 and ej < 0.2 else "FAIL"]); ok = ok and jump < 0.1 and ej < 0.2
	var by := Node.new(); var own := [wr.floor_y, wr.cdom, wr.light_neutral_z]; var film0 := _at(12.0, -1.0)
	WorldRoot.set_level_water({"depth": 9.0, "cdom": 0.05, "contrast": 1.3}, by)
	_check("LF9 a garden under 9 m of water, 8 m down", _at(12.0, -8.0), Vector2(film.x, 1.3))
	var there := is_equal_approx(LagoonWaterField.SURFACE_Y - wr.floor_y, 9.0) and is_equal_approx(wr.cdom, 0.05) and wr.floor_eye_stops() > 0.5
	WorldRoot.drop_level_water(by); by.free(); var back := _at(12.0, -1.0).distance_to(film0) < 1e-4 and own == [wr.floor_y, wr.cdom, wr.light_neutral_z] and wr.floor_eye_stops() == 0.0
	print("LF9 its depth, colour and open eye %s, and the lagoon's own again after it: %s" % ["PASS" if there else "FAIL", "PASS" if back else "FAIL"]); ok = ok and there and back
	var her := Node.new(); WorldRoot.set_level_water({"ev": -0.5, "ev_top": -1.2, "ev_sand": 18.0, "neutral": 20.0}, her); _at(12.0, -8.0); var stops := []
	for d: float in [19.0, 18.0, 13.0, 9.0]:      # m of water over the ground under her; she is always 8 m down
		for i in 300: wr.view_adapt(0.0, 1.0 / 30.0, 8.0, d)
		stops.append(log(wr.exposure / wr._exp0) / log(2.0))
	WorldRoot.drop_level_water(her); her.free(); for i in 300: wr.view_adapt(0.0, 1.0 / 30.0, 8.0, 1.0)
	var rises: bool = absf(stops[0] - stops[1]) < 0.01 and stops[2] <= stops[1] and stops[3] < stops[1] - 0.2 and stops[3] > -2.0 and absf(wr._adapt) < 0.01
	print("LF10 over shallower sand the eye closes, stops over ground 19, 18, 13 and 9 m down: %.2f %.2f %.2f %.2f; the lagoon's eye stays: %s" % (stops + ["PASS" if rises else "FAIL"])); ok = ok and rises
	_at(12.0, -5.0); var sun: Vector3 = wr._sun_w; var side := sun.cross(Vector3.UP).normalized() if sun.y < 0.999 else Vector3.RIGHT; var level := Vector3(side.x, 0.0, side.z)
	var full := wr.sun_stops(sun, 5.0); var away := wr.sun_stops(-sun, 5.0); var down := wr.sun_stops(Vector3.DOWN, 5.0); var across := wr.sun_stops(level, 5.0); var deeper := wr.sun_stops(sun, 40.0); var past := wr.sun_stops(sun.rotated(side, deg_to_rad(39.0)), 5.0); var low := wr.sun_stops(sun, 5.0, 8.0); var high := wr.sun_stops(sun, 5.0, 13.0); var was := 0.0; var step := 0.0
	for k in 181:      # turning from the sun all the way round: never a jump
		var x := wr.sun_stops(sun.rotated(side, deg_to_rad(float(k))), 5.0)
		if k > 0: step = maxf(step, absf(x - was))
		was = x
	_at(0.0, -5.0); var night := wr.sun_stops(wr._sun_w, 5.0); _at(12.0, 2.0); var air := wr.sun_stops(wr._sun_w, -2.0)
	var faces: bool = full < -1.0 and low == 0.0 and high < low and high > full and away == 0.0 and down == 0.0 and absf(across) < 0.01 and deeper > full * 0.5 and step < 0.15 and past == 0.0 and absf(night) < 0.02 and air == 0.0
	print("LF11 facing the sun the eye closes, stops at noon 5 m down: at it %.2f, 3 and 8 m over the ground %.2f %.2f, 40 m down %.2f, away %.2f, across %.2f, at midnight %.2f, in the air %.2f; largest step in a degree %.3f %s" % [full, low, high, deeper, away, across, night, air, step, "PASS" if faces else "FAIL"]); ok = ok and faces
	print("PASS lagoon finish" if ok else "FAIL lagoon finish"); quit(0 if ok else 1)
	return true

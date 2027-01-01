## What floats in a gale goes with the water (adapters/godot/fft_sea.gd drift_at, sea_touch.gd move): followed for a second at the speed it tells, a spot stays on the same water; a body that does so throws nothing up, one held fast in the same place does.
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_adrift.gd
extends SceneTree
var bad := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	WhiteWater.declare_globals(); var f := FftSea.new(); root.add_child(f); f.set_process(false); f.foam_on = false; var touch := SeaTouch.new(); root.add_child(touch); touch.set_process(false)
	f.set_params(SeaSpectrum.tank_storm(11, 40.0)); f.set_process(false); FftSea.wait = true; for k in 4: await process_frame
	var S: float = LagoonWaterField.SURFACE_Y; var level := func(x: float, z: float) -> float: return S + f.height_at(x, z)
	var slip := 0.0; var way := 0.0; var P: Array = []; var H: Array = []; var X0: Array = []; var us := 0; var asked := 0; var fast := 0.0
	for i in 12: P.append(Vector3(6.0 * cos(i * 2.4), 0, 6.0 * sin(i * 2.4)))
	for q: Vector3 in P: H.append(q)
	f.time_s = 60.0; var t := 0.0; var clock := 60.0; var R := PackedFloat32Array([0.15]); var V := PackedFloat32Array([0.0135]); var n := 24; var loose := 0; var held := 0
	for s in n + 3:
		clock += 0.05; f.time_s = clock; t += 0.05; f.step_now(); await process_frame; await process_frame
		if s < 2: continue      # (two pictures of the sea have to be back before it knows speeds)
		for i in P.size():
			if s == 2: var r := f._storm_rest(Vector2(P[i].x, -P[i].z), 0.0); X0.append(Vector2(r.x, r.y))
			var w := touch.thrown; P[i].y = level.call(P[i].x, P[i].z); touch.move("loose%d" % i, PackedVector3Array([P[i]]), R, V, 0.05, t, level); loose += touch.thrown - w; w = touch.thrown
			H[i].y = level.call(H[i].x, H[i].z); touch.move("held%d" % i, PackedVector3Array([H[i]]), R, V, 0.05, t, level); held += touch.thrown - w
			var u0 := Time.get_ticks_usec(); var v := f.drift_at(P[i].x, P[i].z); us += Time.get_ticks_usec() - u0; asked += 1; fast = maxf(fast, v.length())
			if s < n + 2: P[i] += v * 0.05; way += Vector2(v.x, v.z).length() * 0.05
			else: var r := f._storm_rest(Vector2(P[i].x, -P[i].z), 0.0); slip += (X0[i] as Vector2).distance_to(Vector2(r.x, r.y))
	FftSea.wait = false; slip /= P.size(); way /= P.size()
	_ok("AD1", way > 0.8 and slip < 0.15 * way, "water followed for %.1f s goes %.2f m and is still the same water to %.2f m (at most %.1f m/s), %.0f us each" % [n * 0.05, way, slip, fast, float(us) / asked])
	_ok("AD2", loose == 0 and held > 20, "twelve balls adrift throw up %d rows of water, held fast in the same places %d" % [loose, held])
	f.set_params(SeaSpectrum.tank_storm(11, 40.0).merged({"breakers": false}, true)); _ok("AD3", f.drift_at(3.0, 2.0) == Vector3.ZERO, "where no wave breaks nothing is said: as before")
	print("ADRIFT ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)

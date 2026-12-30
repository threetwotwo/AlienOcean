## A maze's walls hold (adapters/godot/kelp_wall.gd). godot --headless --path . -s res://tests/test_kelp_wall.gd
extends SceneTree
func _initialize() -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/kelp_maze/kelp.json")); var W: Array = file.walls; var ok := W.size() > 0; var rng := RandomNumberGenerator.new(); rng.seed = 3
	for mode in 3:
		var crossed := 0; var deepest := 0.0; var jerk := 0.0; var back := 0; var tries := 0; var through := 0.0
		for i in 400:      # she swims at a wall from anywhere beside it, at any slant, slow to sprinting (4.5 m/s), and keeps kicking for 4 s; then she lets go for 3 s
			var w: Array = W[rng.randi() % W.size()]; var t := Vector2(w[2], w[3]); var n := Vector2(-t.y, t.x) * (1.0 if rng.randf() < .5 else -1.0); var m := Vector2(w[0], w[1])
			var p: Vector2 = m + t * rng.randf_range(-.4, .4) * w[4] + n * 2.6; var top: float = rng.randf_range(.5, 4.5); var dir := (-n).rotated(rng.randf_range(-.9, .9)); var v := Vector3.ZERO; var dt := 1.0 / 60; var t0 := -1.0; var hit := false; tries += 1
			for k in 420:
				var want := Vector3(dir.x, 0, -dir.y) * top if k < 240 else Vector3.ZERO
				v += (want - v) * minf((2.0 if k < 240 else 0.8) * dt, 1.0); var was := v; v = KelpWall.hold(Vector3(p.x, -14, -p.y), v, W, mode, dt); jerk = maxf(jerk, (v - was).length()); p += Vector2(v.x, -v.z) * dt
				var s: float = (p - m).dot(n); var al: float = absf((p - m).dot(t))
				if al < w[4]: deepest = maxf(deepest, KelpWall.THICK - s)
				if al < w[4] and s < 0.0: hit = true
				if al < w[4] and s < KelpWall.THICK and t0 < 0: t0 = k * dt
				if hit: through = maxf(through, k * dt - t0); break
			if hit: crossed += 1
			elif mode == 0:
				var free := true
				for q: Array in W: var qm := Vector2(q[0], q[1]); var qt := Vector2(q[2], q[3]); if (p - qm - qt * clampf((p - qm).dot(qt), -q[4], q[4])).length() < KelpWall.THICK - 0.25: free = false
				back += int(free)
		var good := crossed == 0 if mode != 1 else crossed > 200
		if mode == 0: good = good and back > tries * 0.95 and jerk < 0.6
		ok = ok and good; print("PASS " if good else "FAIL ", ["W1 give", "W2 squeeze", "W3 solid"][mode], ": through a wall ", crossed, " of ", tries, ", deepest ", snappedf(deepest, .01), " m, biggest change of speed in a step ", snappedf(jerk, .01), " m/s", ", eased out again %d" % back if mode == 0 else "", ", longest %.1f s" % through if mode == 1 else "")
	# the short cut (Gary, 30 Dec): one who knows the way steers against the turning (he looks up every half second), one who does not only swims on ahead; both hold forward until they are out of the leaves
	for knows in [true, false]:
		var right := 0; var tries := 0; var longest := 0.0; var off := []; var back := 0
		for i in 400:
			var w: Array = W[rng.randi() % W.size()]; var t := Vector2(w[2], w[3]); var n := Vector2(-t.y, t.x) * (1.0 if rng.randf() < .5 else -1.0); var m := Vector2(w[0], w[1]); var p: Vector2 = m + t * rng.randf_range(-.4, .4) * w[4] + n * 1.9
			var yaw0 := atan2(n.x, -n.y); var yaw := yaw0; var v := Vector3.ZERO; var dt := 1.0 / 60; var k_in := 0.0; var k := 0; var been := false; tries += 1
			while k < 60 * 40:
				k += 1; var at := Vector3(p.x, -14, -p.y); var now := KelpWall.within(at, W); k_in = lerpf(k_in, now, 1.0 - exp(-2.5 * dt)); if now > 0.5: been = true
				if been and now <= 0.0: break
				yaw += KelpWall.turn(at) * k_in * dt; if knows and k % 30 == 0: yaw = lerp_angle(yaw, yaw0, 0.7)
				v += (Vector3(-sin(yaw), 0, -cos(yaw)) * 2.0 - v) * 2.0 * dt; v = KelpWall.hold(at, v, W, KelpWall.SQUEEZE, dt); p += Vector2(v.x, -v.z) * dt
			var turned := absf(rad_to_deg(wrapf(yaw - yaw0, -PI, PI))); off.append(turned); longest = maxf(longest, k * dt); var through := (p - m).dot(n) < 0.0; right += int(through and turned < 25.0); back += int(not through)
		off.sort(); var good := right > tries * 0.95 and longest < 15.0 if knows else right < tries * 0.4
		ok = ok and good; print("PASS " if good else "FAIL ", "W4 knows the way" if knows else "W5 does not", ": through and still on course %d of %d, back out where they came in %d, turned by %.0f degrees in the middle, %.0f at most, longest %.1f s" % [right, tries, back, off[200], off[-1], longest])
	print("KELP WALL ", "ALL PASS" if ok else "FAIL"); quit(0 if ok else 1)

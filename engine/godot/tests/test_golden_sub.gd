## Port check: core/m09_vessel/submersible.gd must drive as Gary's Thalassa v20.19 submersible-physics.js does (golden: tests/golden/sub_trace.mjs).
## Run: godot --headless --path . --script res://tests/test_golden_sub.gd [-- --fault]     (--fault: no keel; it must then FAIL)
extends SceneTree
const Sub := preload("res://core/m09_vessel/submersible.gd")
const FLOOR := -14.0

static func resolve(p: Vector3, v: Vector3, r: float) -> Dictionary:
	var d := FLOOR + r - p.y
	if d <= 0.0: return {"pos": p, "vel": v, "impact": 0.0, "contact": false, "slide_speed": 0.0}
	return {"pos": p + Vector3.UP * d, "vel": Vector3(v.x, maxf(v.y, 0.0), v.z), "impact": maxf(0.0, -v.y), "contact": true, "slide_speed": Vector2(v.x, v.z).length(), "material": "sand"}

static func ask(k: String, t: float) -> Dictionary:
	match k:
		"turn": return {"forward": 1.0 if t < 9 else (-1.0 if t < 11 else 0.0), "right": 1.0 if t > 5 and t < 6 else 0.0, "boost": t > 2 and t < 7, "yaw_delta": 0.02 if t > 1 and t < 4 else (-0.04 if t > 7 and t < 8 else 0.0)}
		"floor": return {"forward": 0.8, "up": 1.0 if t > 9 else 0.0, "yaw_delta": 0.004, "pitch_delta": -0.012 if t < 1 else (0.02 if t > 8 and t < 9 else 0.0)}
	return {"forward": 0.4, "right": -0.7 if t > 6 else 0.0, "up": 1.0 if t < 8 else 0.0, "boost": t > 3 and t < 4, "pitch_delta": 0.02 if t < 0.5 else 0.0}

func _initialize() -> void:
	var gold: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/sub_v20_19.json")); var ok := true
	for k in ["turn", "floor", "surface"]:
		var s = Sub.new(); s.set_pose(Vector3(0, -9, 0), 0.3); var far := 0.0; var other := 0.0; var touched := false
		if "--fault" in OS.get_cmdline_user_args(): s.config.keel_redirect = 0.0
		for i in 900:
			s.update(1.0 / 60.0, ask(k, i / 60.0), {"resolve_collisions": resolve}); touched = touched or s.scrape > 0.1
			if i % 10 == 9:
				var g: Array = gold[k][i / 10]; far = maxf(far, s.pos.distance_to(Vector3(g[0], g[1], g[2])))
				var mine := [s.yaw, s.pitch, s.roll, s.boost, s.prop_angle, s.scrape]
				for n in 6: other = maxf(other, absf(mine[n] - float(g[n + 3])))
		var good: bool = far < 0.001 and other < 0.001 and (k != "floor" or touched); ok = ok and good
		print("%s  sub %s: %.6f m, other numbers %.6f, over 15 s" % ["PASS" if good else "FAIL", k, far, other])
	quit(0 if ok else 1)

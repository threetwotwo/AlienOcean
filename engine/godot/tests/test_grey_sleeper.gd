## Grey sleeper play test 0.1.0 (23 Dec 2026): a scripted visitor in the quiet chamber, through the game's own input.
## calm: swims in slowly, rests on the mound, films the turtle once there is light on it, and follows it up. rushed: tears in and lifts the camera.
## Measured by tests/sleeper_check.py. For a film: --lens rest (she and the bed) or --lens follow (behind her, up to the light).
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_sleeper.gd -- --who calm --secs 220 --out x.json
extends "res://tests/test_grey_east_caves.gd"

func _record() -> String: return "res://sandboxes/grey_sleeper/profile.json"
func _old(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("lights") != null and n.has_method("lie"))[0]
func _turtle(): return _old()
func _subject(sp: String) -> Dictionary: var eye: Vector3 = g.girl.eye_point(); return _old().observe_subject(eye, Vector3.FORWARD) if sp == "turtle" else super._subject(sp)
func _calm() -> Array:
	see_m = 22.0; rider_sp = "turtle"; var l := [["mark", "in"], ["go", w(9, 97, -22.5), 0.5, 1.5], ["go", w(4.5, 102, -24.8), 0.35, 1.2], ["go", w(3, 103, -25.6), 0.2, 0.7], ["mark", "still"], ["wait", func(): return _old().lit > 0.85, 40.0, _bed], ["mark", "lit"]]
	if film == "": l += [["film", "turtle", 25.0, 1]]
	return l + [["wait", func(): return _old().brain.state == 3, 120.0, _turtle_pos], ["mark", "it goes"], ["wait", func(): return _old().brain.state_t > 5.0, 9.0, _turtle_pos], ["trail", 130.0], ["mark", "up"], ["end"]]
func _bed() -> Vector3: return w(-1.2, 102.4, -26.5)
func _rushed() -> Array:
	see_m = 22.0; rider_sp = "turtle"; return [["mark", "in"], ["go", w(9, 97, -22.5), 2.0, 1.5], ["go", w(0, 102, -25.5), 2.0, 1.2], ["film", "turtle", 6.0], ["go", w(5, 98, -24), 2.0, 1.2], ["go", w(0, 102, -25.5), 2.0, 1.2], ["film", "turtle", 8.0], ["end"]]

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or plan[i][0] != "trail": return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0; var p := _turtle_pos(); var d: float = g.girl.centre().distance_to(p); var e := _aim(inp, p, 0.6)
	inp.move = Vector2(0, clampf((d - 2.8) * 0.3, 0.0, 0.34) * (1.0 if e < 0.7 else 0.3))
	if step_t > float(plan[i][1]) or p.y > Y0 - 2.0: _next()
	return inp

var dark_ok := true
var off := 0.0          # how far the drawn body has been from where the brain says it is, m
func _row() -> Array:
	var B = _old().brain; if B.state != 0 and B.state_t > 0.5: off = maxf(off, _old().global_position.distance_to(B.pos))
	if _old().lit < 0.02 and B.state == 2 and not _old().observe_subject(g.girl.eye_point(), Vector3.FORWARD).is_empty(): dark_ok = false
	return [snappedf(_old().lit, 0.01), B.state, snappedf(B.air, 0.01), snappedf(B.trust, 0.01), snappedf(B.pos.distance_to(g.girl.centre()), 0.1), snappedf(B.v, 0.01)]

func _finish() -> void:
	if _over: return
	super._finish(); var B = _old().brain; var sp := root.world_3d.direct_space_state; var s := SphereShape3D.new(); s.radius = 0.6; var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.collision_mask = 1; var bad := []
	for k in B.pts.size():
		if absf(k * 0.25 - B.station) < 5.0: s.radius = 0.32; q.transform = Transform3D(Basis(), B.pts[k] + Vector3.UP * 0.32)      # where it lies and lifts off it is flat on the sand
		else: s.radius = 0.6; q.transform = Transform3D(Basis(), B.pts[k])
		for h in sp.intersect_shape(q, 3): if h.collider is StaticBody3D: bad.append("%.1f m: %s" % [k * 0.25 - B.station, w_back(B.pts[k])]); break
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.rock = bad.slice(0, 12); d.dark_ok = dark_ok; d.off = off; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close(); print("  rock on its way: ", bad)
func w_back(p: Vector3) -> Vector3: return Vector3(p.x, -p.z, p.y - Y0).snapped(Vector3.ONE * 0.1)

## ---- the second camera, for films ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO
func _process(d: float) -> bool:
	if film != "" and "--lens" in OS.get_cmdline_user_args() and g != null and g.ready_done and m.kit != null: _shot(d)
	return super._process(d)
func _shot(d: float) -> void:
	var her: Vector3 = g.girl.centre(); var fol := "follow" in OS.get_cmdline_user_args(); var first := lens == null; var p := _turtle_pos()
	if first:
		lens = Camera3D.new(); lens.fov = 52.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var want := her + (her - p).normalized() * 2.6 + Vector3.UP * 0.7 if fol else w(-1.0, 99.4, -25.0); var at := her.lerp(p, 0.6) if fol else w(-0.4, 102.3, -25.9)
	var hit: Dictionary = g.services.world.ray(her, want); if fol and not hit.is_empty(): want = her.lerp(want, 0.75 * her.distance_to(hit.get("pos", hit.get("position", want))) / her.distance_to(want))
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-1.6 * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-2.0 * d)); lens.global_position = _lp; lens.look_at(_la)

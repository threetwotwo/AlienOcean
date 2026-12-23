## Grey night play test 0.1.0 (23 Dec 2026): a scripted visitor in the garden at midnight, through the game's own input (tests/test_grey_lives.gd).
## calm: goes slowly to a sleeper, films it from some metres off, then finds the eel and stays with it. rushed: tears from sleeper to sleeper
## and lifts the camera when there. Measured by tests/night_check.py (N11). For a film: --lens near [--star eel|sleeper], --plan eel (straight to the eel).
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_night.gd -- --who calm --secs 260 --out x.json
extends "res://tests/test_grey_lives.gd"

func _record() -> String: return "res://sandboxes/grey_night/profile.json"
func _calm() -> Array:
	star = "moray"
	if "--plan" in OS.get_cmdline_user_args(): return [["mark", "start"], ["follow", secs], ["end"]]
	return [["mark", "start"], ["sleeper", 0, 45.0], ["mark", "the eel"], ["follow", secs - 51.0], ["end"]]
func _rushed() -> Array:
	star = "moray"; var l: Array = [["mark", "start"]]
	for k in 40: l.append(["rush", k % 4, 13.0])
	return l + [["end"]]

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or not (plan[i][0] in ["sleeper", "rush"]): return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0; var s = _lives().lives.night.sleepers[int(plan[i][1])]; var her: Vector3 = g.girl.centre(); var d: float = her.distance_to(s.body.pos)
	if step_t > float(plan[i][2]): _next(); return inp
	if plan[i][0] == "rush":       # full speed with the camera down (the game slows her while it is up), then up with it for the last seconds
		var film_ := step_t > float(plan[i][2]) - 6.0; _aim(inp, s.body.pos); inp.move = Vector2(0, 0.0 if film_ else 1.0); inp.thrust = 0.0 if film_ else 1.0
		_button("observe", film_ != m.kit.want_up and fmod(step_t, 0.4) < 0.2); return inp
	var up := d < 6.0; _button("observe", up != m.kit.want_up and fmod(step_t, 0.4) < 0.2)
	var e := _aim(inp, s.body.pos, 0.6 if up else 1.0); inp.move = Vector2(0, clampf((d - 2.9) * 0.3, -0.3, 0.33) * (1.6 if up else 1.0) * (1.0 if e < 0.8 else 0.2))
	return inp

func _row() -> Array:
	var N = _lives().lives.night; var mo = _lives().lives.get_animal("moray")
	return [mo.state, snappedf(mo.body.pos.distance_to(g.girl.centre()), 0.1), snappedf(mo.trust, 0.01), N.sleepers.map(func(a): return [a.state, snappedf(N.cocoon(a), 0.01)]), mo.doing]

func _live() -> Array:
	var l := super._live()
	for a in _lives().lives.night.sleepers: l.append([a.body.pos, "parrotfish"])
	return l

## the lens stands low beside the eel (or a sleeper) and keeps the moonlit ground behind it
func _near(d: float) -> void:
	var a := OS.get_cmdline_user_args(); var s = _lives().lives; var who_ = s.get_animal("moray")
	if "sleeper" in a: who_ = s.night.sleepers[0]
	if lens == null:
		lens = Camera3D.new(); lens.fov = 40.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens)
		_lives().eye_of = g.cam; lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var mid: Vector3 = who_.body.back(0.5) if who_.sp == "moray" else who_.body.pos
	var far_ := 2.3 if who_.sp == "moray" else 1.7
	var jump: bool = g.clock.t - _lt > 1.0; _lt = g.clock.t if not root.disable_3d else _lt
	if root.disable_3d: return
	if jump or _side == Vector3.ZERO or _blocked(_lp, mid, s.solids) > 0.0 and fmod(g.clock.t, 1.0) < d:
		var best := -INF; var old := _side
		for k in 24:
			var dir := Vector3(cos(TAU * k / 24.0), 0.42, sin(TAU * k / 24.0)).normalized(); var p := mid + dir * far_
			var v := absf(dir.cross(who_.body.fwd()).length()) - 4.0 * _blocked(p, mid, s.solids) - 1.5 * _blocked(p, mid + who_.body.fwd() * 1.0, s.solids) + 0.8 * dir.dot(old)
			if v > best: best = v; _side = dir
	var want := mid + _side * far_; want.y = maxf(want.y, Level.Kit.field_height(g.level.ground, want.x, want.z) + 0.5)
	_lp = _lp.lerp(want, 1.0 if jump else 1.0 - exp(-1.4 * d)); _la = _la.lerp(mid, 1.0 if jump else 1.0 - exp(-3.0 * d))
	lens.global_position = _lp; lens.look_at(_la)

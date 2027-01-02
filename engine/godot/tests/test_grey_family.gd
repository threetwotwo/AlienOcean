## Grey family play test 0.1.0 (24 Dec 2026): a scripted visitor to the clownfish family, through the game's own input. calm: comes slowly, hangs still a metre from the anemone until the smallest has been to her, films, stays a while. rushed: straight
## at them at full speed, tries to film, again.  --stay s: how long she watches after the smallest has come. Measured by tests/family_check.py. For a film: --lens side (a second camera, on her and them).
## Run: godot --headless --fixed-fps 30 --path . --script res://tests/test_grey_family.gd -- --who calm --secs 260 --out x.json
extends "res://tests/test_grey_east_caves.gd"

var plug_ = null
func _arg(a: String, d: String) -> String: var l := OS.get_cmdline_user_args(); return l[l.find(a) + 1] if a in l else d
func _record() -> String: return _arg("--record", "res://sandboxes/grey_family/profile.json")
func _p():
	if plug_ == null: plug_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("family") != null)[0]
	return plug_
func _turtle(): return self
var brain: Dictionary:
	get: return {"state": 0, "trust": _trust(), "pos": _mid(), "fwd": Vector3.FORWARD}
func _mid() -> Vector3: return _p().family.mid
func _trust() -> float: return _p().family.trust
func _live() -> Array: return super._live() + [[_mid() + Vector3.UP * 0.3, "clownfish"]]
func _subject(sp: String) -> Dictionary: return _p().observe_subject(g.girl.eye_point(), g.girl.eye_point().direction_to(_mid())) if sp == "clownfish" else super._subject(sp)
func _said(i_: int, what: String) -> bool: return _p().family.events.any(func(e): return e[1] == i_ and e[2] == what)
func _before(m_: float) -> Vector3: return _mid() + (w(-18.0, -3.2, 0) - w(-22.8, -6.0, 0)).normalized() * m_      # on her side of it, m_ from its middle
func _look_at() -> Vector3:
	var F = _p().family
	for k in range(F.fish.size() - 1, 0, -1): if F.fish[k].state in [F.State.PEEK, F.State.GREET]: return F.fish[k].pos
	return F.fish[0].pos if F.fish[0].state == F.State.MEET else F.mid + Vector3.UP * 0.12

## She has the camera up from the moment she is there: that is how small animals are watched (through her own eyes, up to 2.6 times nearer).
func _initialize() -> void:
	super._initialize()
	if DisplayServer.get_name() == "headless": root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS; root.content_scale_size = size_      # a picture of the real size to measure a fish by, though none is drawn
func _calm() -> Array:
	return [["mark", "in"], ["go2", 2.4, 0.45, 0.3], ["go2", 1.1, 0.2, 0.3], ["mark", "there"], ["watch", func(): return _said(_p().family.last, "greet"), 100.0], ["mark", "the smallest"], ["watch", func(): return step_t > float(_arg("--stay", "100")), 105.0], ["up", 1.0], ["mark", "one careless move"], ["go2", 0.4, 2.0, 0.4], ["wait", func(): return step_t > 5.0, 6.0, _look_at], ["mark", "done"], ["end"]]
func _rushed() -> Array:
	return [["mark", "in"], ["go2", 0.9, 2.0, 0.9], ["film", "clownfish", 5.0], ["mark", "rushed"], ["go", w(-18.0, -3.2, -7.9), 1.0, 1.0], ["wait", func(): return step_t > 12.0, 14.0, _look_at], ["go2", 0.9, 2.0, 0.9], ["film", "clownfish", 5.0], ["end"]]

## The stick (ahead, or back) that brings her to a place without gliding past it.
func _hold(to: Vector3, most: float) -> float: var fw: Vector3 = NoCut.forward(g.cam.yaw, g.cam.pitch); return clampf((to - g.girl.eye_point()).dot(fw) * 0.5 - g.girl.velocity().dot(fw) * 0.6, -most, most)
const NoCut := preload("res://core/m03_camera/nocut_camera.gd")

func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "go2":          # to so many metres from them, gently at the end
		var s: Array = plan[i]; var to := _before(float(s[1])) + Vector3.UP * 0.10; var inp = Packet.new(); step_t += 1.0 / 60.0; var e := _aim(inp, to if g.girl.eye_point().distance_to(to) > 0.8 else _mid()); var far: float = g.girl.eye_point().distance_to(to)
		inp.move = Vector2(0, minf(float(s[2]), 1.0) * (1.0 if e < 0.6 else 0.25)); if float(s[2]) < 0.5: inp.move.y = _hold(to, float(s[2]))
		inp.thrust = 1.0 if float(s[2]) > 1.5 else 0.0
		if far < float(s[3]) or step_t > 40.0 or float(s[2]) > 1.0 and g.girl.eye_point().distance_to(_mid()) < float(s[1]): _next()
		return inp
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] in ["watch", "up"]:
		var s: Array = plan[i]; var inp = Packet.new(); step_t += 1.0 / 60.0; var on: bool = s[0] == "watch"; _button("observe", step_t < 0.1 and m.kit.want_up != on)
		if on: _aim(inp, _look_at(), 0.5); var fill: float = m.kit.cam_core.subject.get("fill", 0.1); _zoom = clampf(_zoom + (0.40 - fill) / 60.0 * 1.2, 0.0, 1.0); inp.thrust = _zoom
		if on: inp.move.y = _hold(_before(1.05) + Vector3.UP * 0.12, 0.25)      # she stays where she is
		if step_t > 0.2 and (s[1].call() if on else true) or step_t > float(s[-1]): _next()
		return inp
	return super._pad(t)

func _row() -> Array: var F = _p().family; return [snappedf(F.trust, 0.01), snappedf(g.girl.eye_point().distance_to(_mid()), 0.01), F.fish.map(func(f): return [f.state, snappedf(f.pos.distance_to(g.girl.eye_point()), 0.01), _p().school.head.mood.feels(f.i) if _p().school.head != null else "none"])]
func _finish() -> void:
	if _over: return
	super._finish(); var P = _p(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.asked = P.asked; d.took = P.took; d.acts = P.family.events; d.draw_ms = P.draw_ms / maxf(1.0, P.drawn); d.fish_ms = P.fish_ms / maxf(1.0, P.drawn); d.plug_ms = P.tick_ms / maxf(1.0, P.ticks); var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	print("asked %s took %s; %s; %.3f ms a tick, %.3f a frame" % [d.asked, d.took, d.acts, d.plug_ms, d.draw_ms])

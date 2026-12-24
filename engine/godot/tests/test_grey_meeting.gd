## Grey meeting play test 0.1.0 (24 Dec 2026): a scripted visitor to the snappers of sandboxes/grey_meeting, through the game's own input. calm: comes slowly, hangs still, watches the one that comes until it is home again. rushed: waits for it, then goes at it.
## Run: godot --headless --fixed-fps 30 --path . --script res://tests/test_grey_meeting.gd -- --who calm --secs 90 --out x.json
extends "res://tests/test_grey_family.gd"

func _record() -> String: return _arg("--record", "res://sandboxes/grey_meeting/profile.json")
func _p():
	if plug_ == null: plug_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("meeting") != null)[0]
	return plug_
func _m(): return _p().meeting
func _one(): return _m().fish[_m().who]
func _trust() -> float: return _m().trust
func _mid() -> Vector3: return _m().home
func _subject(sp: String) -> Dictionary: return _p().observe_subject(g.girl.eye_point(), g.girl.eye_point().direction_to(_one().pos))
func _said(_i: int, what: String) -> bool: return _m().events.any(func(e): return e[2] == what)
func _before(m_: float) -> Vector3: return _mid() + (w(-9.5, -1.6, 0) - w(-14.6, -6.6, 0)).normalized() * m_
func _look_at() -> Vector3: return _one().pos if _one().state != 0 else _mid()
func _calm() -> Array: return [["mark", "in"], ["go2", 2.6, 0.4, 0.4], ["mark", "there"], ["stay", func(): return _said(0, "greet"), 60.0], ["mark", "at her face"], ["stay", func(): return _said(0, "met"), 40.0], ["mark", "met"], ["stay", func(): return step_t > 6.0, 8.0], ["end"]]
func _rushed() -> Array: return [["mark", "in"], ["go2", 2.6, 0.4, 0.4], ["stay", func(): return _said(0, "beside"), 40.0], ["mark", "rushed"], ["go2", 0.2, 2.0, 0.5], ["stay", func(): return step_t > 12.0, 14.0], ["end"]]

func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "stay":      # she hangs where she is and turns her eyes to it
		var s: Array = plan[i]; var inp = Packet.new(); step_t += 1.0 / 60.0; _aim(inp, _look_at(), 0.4)
		if step_t > 0.2 and s[1].call() or step_t > float(s[2]): _next()
		return inp
	return super._pad(t)

func _row() -> Array:
	var f = _one(); var in_ := 0; var sp := SphereShape3D.new(); sp.radius = 0.05; var q := PhysicsShapeQueryParameters3D.new(); q.shape = sp; q.collision_mask = 1
	for o in _m().fish: q.transform.origin = o.pos; in_ += int(not g.girl.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty())
	var head = _p().school.head; return [f.state, snappedf(_m().trust, 0.01), snappedf(f.pos.distance_to(g.girl.eye_point()), 0.01), head.mood.feels(f.i) if head != null else "", in_, snappedf(g.girl.velocity().length(), 0.01)]
func _finish() -> void:
	if _over: return
	_over = true; var P = _p(); var bad := func(ok_: bool, id: String, what: String) -> void: print(("PASS " if ok_ else "FAIL ") + id + "  " + what)
	var ev: Array = P.meeting.events; var at := func(s: String) -> float: var l := ev.filter(func(e): return e[2] == s); return l[0][0] if not l.is_empty() else -1.0
	print("asked %s took %s head %s" % [P.asked, P.took, P.school.head != null]); print("events ", ev); print("%.3f ms a tick" % (P.tick_ms / maxf(1.0, P.ticks))); FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify({"events": ev, "rows": log_, "tick_ms": P.tick_ms / maxf(1.0, P.ticks)}))
	var stone: int = log_.filter(func(r): return r[4] > 0).size(); var close: float = 99.0
	for r in log_: close = minf(close, r[2])
	if _arg("--who", "calm") == "calm":
		bad.call(at.call("greet") > 0.0 and at.call("greet") - at.call("see") < 50.0 and at.call("met") > 0.0, "M9", "through the game: sees her at %.1f s, at her face from %.1f s, met at %.1f s, in stone %d looks of %d" % [at.call("see"), at.call("greet"), at.call("met"), stone, log_.size()])
	else: bad.call(at.call("hide") > 0.0 and close > 0.2, "M10", "rushed through the game: off at %.1f s, nearest %.2f m" % [at.call("hide"), close])
	quit()
var log_: Array = []
func _process(d: float) -> bool:
	if m != null and m.kit != null and g != null and g.ready_done and not done and not _over:
		log_.append(_row())
		if film != "" and "--lens" in OS.get_cmdline_user_args(): _shot(d)
	return super._process(d)

## ---- the second camera, for films (--lens side): on her and the one that comes, from the side with more free water ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO; var _ls := 0.0
func _shot(d: float) -> void:
	var eye: Vector3 = g.girl.eye_point(); var o: Vector3 = _one().pos; var first := lens == null
	if first:
		lens = Camera3D.new(); lens.fov = 50.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var far := clampf(eye.distance_to(o), 0.5, 4.0); var to := (o - eye) * Vector3(1, 0, 1); to = to.normalized(); var s := to.cross(Vector3.UP); var at := eye.lerp(o, 0.55); var back := 0.75 + far * 0.95
	if _ls == 0.0: _ls = 1.0 if g.services.world.ray(at, at + s * back).is_empty() else -1.0
	var want := at + s * _ls * back + Vector3.UP * 0.18 - to * 0.25; var hit: Dictionary = g.services.world.ray(at, want)
	if not hit.is_empty(): want = at.lerp(hit.position, 0.85)
	var k := 1.0 if first else 1.0 - exp(-1.6 * d); _lp = _lp.lerp(want, k); _la = _la.lerp(at, 1.0 if first else 1.0 - exp(-3.0 * d)); lens.look_at_from_position(_lp, _la, Vector3.UP)

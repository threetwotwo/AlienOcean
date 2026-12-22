## Grey lives play test 0.1.0 (22 Dec 2026): a scripted visitor in the grey garden whose animals live with each other (core/m35_lives), through
## the game's own input (tests/test_grey_garden.gd). calm: finds the grouper, keeps some metres off, films what it does, keeps still when it
## comes to her, looks into the coral it points at. rushed: swims after it at full speed. Measured by tests/lives_check.py against
## sandboxes/grey_lives/PASS.md. Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_lives.gd -- --who calm --out x.json
extends "res://tests/test_grey_garden.gd"

const LivesCore := preload("res://core/m35_lives/lives.gd")
var L
var star: String = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--star") + 1] if "--star" in OS.get_cmdline_user_args() else "grouper"      # whom the visitor follows
func _record() -> String: return "res://sandboxes/grey_lives/profile.json"
func _calm() -> Array: return [["mark", "start"], ["follow", secs - 5.0], ["end"]]
func _rushed() -> Array: return [["mark", "start"], ["after", secs - 5.0], ["end"]]

func _lives():
	if L == null: L = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("skins") != null)[0]
	return L

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or not (plan[i][0] in ["follow", "after"]): return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0
	var s = _lives().lives; var gr = s.get_animal(star); var her: Vector3 = g.girl.centre()
	if step_t > float(plan[i][1]): _next(); return inp
	if plan[i][0] == "after":
		_aim(inp, gr.body.pos); inp.move = Vector2(0, 1.0); inp.thrust = 1.0; return inp
	var sk = _lives().skins[gr]; var sub: Dictionary = sk.observe_subject(g.girl.eye_point(), Vector3.FORWARD)
	var look: Vector3 = sub.pos; var d: float = her.distance_to(gr.body.pos)
	var asked: bool = gr.partner != null and gr.partner == s
	if asked and gr.state == "point":                 # it has shown her a coral: she goes and looks in
		look = gr.at.c + Vector3.UP * float(gr.at.h); d = her.distance_to(look) + 2.6
	var up: bool = d < 7.5 and not (asked and gr.state == "point" and d > 5.2)
	_button("observe", up != m.kit.want_up and fmod(step_t, 0.4) < 0.2)
	var e := _aim(inp, look, 0.6 if up else 1.0)
	var keep := 4.6 if not (asked and gr.state == "point") else 4.4
	var push := clampf((d - keep) * 0.30, -0.35, 1.0 if d > 11.0 else 0.33)
	if asked and gr.state == "ask": push = 0.0
	var low: float = her.y - (Level.Kit.field_height(g.level.ground, her.x, her.z) + 1.0)
	inp.move = Vector2(0, push * (1.0 if e < 0.8 else 0.2)); if up: inp.move = (inp.move * 1.6).limit_length(1.0)
	if low < 0.3: inp.ascend = true
	return inp

func _row() -> Array:
	var s = _lives().lives; var gr = s.get_animal("grouper"); var mo = s.get_animal("moray")
	return [gr.state, mo.state, snappedf(gr.body.pos.distance_to(g.girl.centre()), 0.1), snappedf(gr.trust, 0.01), gr.doing]

func _finish() -> void:
	if not _over: marks.append_array(_lives().lives.events.filter(func(e): return e[2] != "takes fright").map(func(e): return [e[0], "%s %s %s @%s" % [e[1], e[2], e[3], e[4]]]))
	super._finish()

func _live() -> Array:                    # the base looks for colonies in every plug; these are free animals
	var all: Array = g.level.plugs; g.level.plugs = all.filter(func(n): return is_instance_valid(n) and n.get("skins") == null)
	var l := super._live(); g.level.plugs = all
	for a in _lives().lives.animals: l.append([a.body.pos, a.sp])
	return l

## --lens near: the film is taken by a second camera close to the two who act; the visit itself stays the same (the animals and the stage
## manager only know the game's own camera). For showing, never for measuring.
var lens: Camera3D = null
var _lp := Vector3.ZERO; var _la := Vector3.ZERO; var _side := Vector3.ZERO; var _lt := -9.0
func _process(d: float) -> bool:
	if g != null and g.ready_done and m.kit != null and "near" in OS.get_cmdline_user_args(): _near(d)
	return super._process(d)

func _near(d: float) -> void:
	var s = _lives().lives; var gr = s.get_animal(star); var mo = s.get_animal("moray")
	if lens == null:
		lens = Camera3D.new(); lens.fov = 34.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens)
		_lives().eye_of = g.cam; lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))      # her body is not drawn for her own eyes
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if root.disable_3d: return
	var a: Vector3 = gr.body.pos; var b := a
	if gr.partner is LivesCore.Animal: b = mo.body.pos
	elif gr.partner != null: b = g.girl.centre()
	if gr.at != null and gr.state in ["point", "strike"]: b = gr.at.c + Vector3.UP * float(gr.at.h) * 0.6
	if star == "ray": a += Vector3.UP * 0.35; b = a + gr.body.fwd() * 0.8
	if a.distance_to(b) > 7.0: b = a + (b - a).normalized() * 2.0
	var mid := a.lerp(b, 0.5); var gap := a.distance_to(b); var reach := 3.1 if star == "ray" else 2.3 + gap * 0.8
	var jump: bool = g.clock.t - _lt > 1.0; _lt = g.clock.t if not root.disable_3d else _lt
	if jump or _side == Vector3.ZERO:
		var best := -INF
		for i in 32:
			var dir := Vector3(cos(TAU * (i % 16) / 16), 0.04 if i < 16 else 0.3, sin(TAU * (i % 16) / 16)).normalized(); var p := mid + dir * reach
			var v := absf(dir.cross((b - a).normalized() if gap > 0.4 else gr.body.fwd()).length()) + 0.25 * dir.dot(Vector3(0.3, 0.5, 0.6))
			p.y = maxf(p.y, Level.Kit.field_height(g.level.ground, p.x, p.z) + 0.6)
			for u in [0.0, 0.5, 1.0]: v -= 3.0 * _blocked(p, a.lerp(b, u), s.solids)
			for u in [-0.35, 0.35]: v -= 0.6 * _blocked(mid + dir.rotated(Vector3.UP, u) * reach, mid, s.solids)
			if v > best: best = v; _side = dir
	var want := mid + _side * reach
	want.y = maxf(want.y, Level.Kit.field_height(g.level.ground, want.x, want.z) + 0.6)
	var k := 1.0 if jump else 1.0 - exp(-1.6 * d)
	_lp = _lp.lerp(want, k); _la = _la.lerp(mid, 1.0 if jump else 1.0 - exp(-3.0 * d))
	lens.global_position = _lp; lens.look_at(_la)
	if film == "" and g.clock.tick % 60 < 6: print("LENS %.1f %s blocked %.0f %.0f gap %.1f from %s" % [g.clock.t, gr.state, _blocked(_lp, a, s.solids), _blocked(_lp, b, s.solids), gap, (_lp - mid).snapped(Vector3.ONE * 0.1)])

## 1 if a coral or the ground stands between the lens and a point (strict: also the roof that the point is under).
func _blocked(p: Vector3, q: Vector3, solids: Array) -> float:
	for i in 24:
		var x := p.lerp(q, i / 25.0)
		if x.y < Level.Kit.field_height(g.level.ground, x.x, x.z) + 0.1: return 1.0
		for c in solids:
			var r := Vector2(x.x - c.c.x, x.z - c.c.z).length(); var y: float = x.y - c.c.y
			if y < c.h + 0.1 and r < c.r + 0.1 and (y > float(c.lo) - 0.1 or r < 0.7): return 1.0
	return 0.0

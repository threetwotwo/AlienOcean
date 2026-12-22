## Grey lives play test 0.1.0 (22 Dec 2026): a scripted visitor in the grey garden whose animals live with each other (core/m35_lives), through
## the game's own input (tests/test_grey_garden.gd). calm: finds the grouper, keeps some metres off, films what it does, keeps still when it
## comes to her, looks into the coral it points at. rushed: swims after it at full speed. Measured by tests/lives_check.py against
## sandboxes/grey_lives/PASS.md. Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_lives.gd -- --who calm --out x.json
extends "res://tests/test_grey_garden.gd"

var L
func _record() -> String: return "res://sandboxes/grey_lives/profile.json"
func _calm() -> Array: return [["mark", "start"], ["follow", secs - 5.0], ["end"]]
func _rushed() -> Array: return [["mark", "start"], ["after", secs - 5.0], ["end"]]

func _lives():
	if L == null: L = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("skins") != null)[0]
	return L

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or not (plan[i][0] in ["follow", "after"]): return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0
	var s = _lives().lives; var gr = s.get_animal("grouper"); var her: Vector3 = g.girl.centre()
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

## What she takes from an animal, three ways, on the two Moorish idols of loop_one (sandboxes/grey_kit/SAMPLING.md): AO_SAMPLE=gentle|quick|capture. She starts at their rock (--from start: with the crossing before it).
##   patient  gentle: comes slowly, hangs still, films, takes the crumb that falls      hasty  swims at them: nothing, waits, tries again calmly
##   cuts     quick: takes a sample at once, then tries to come near and film them      keeps  capture: holds the button to the end      frees  capture: lets go half way
## Run: tests/run_sample.sh ; film: tests/film_sample.sh
extends "res://tests/test_puzzle.gd"
const START := [56.0, 3.0, -7.6]
const ROCK := [60.9, 12.0, -7.7]
var log_rows: Array = []; var _n := 0; var him: Array = []      # Atlas while she films: [s, what he does (beat of his scan, -1 = beside her), m before her lens (under 0 = behind it), m from his middle to the line from her lens to the fish, share of him inside her picture, m from the fish]
func _initialize() -> void:
	super()
	if not "start" in OS.get_cmdline_user_args(): var a := _p(START[0], START[1], START[2]); g.kit_level.spawn = {"at": [a.x, -a.z, a.y - Y0], "yaw": rad_to_deg(atan2(_rock().x - a.x, -(_rock().z - a.z)))}
func _rock() -> Vector3: return _p(ROCK[0], ROCK[1], ROCK[2])
func _pair(): return _col("moorish_idol")
func _mind(): return _pair().mind
func _tool(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and String(n.name).begins_with("Sampler"))[0]
func _close():
	var e: Vector3 = g.girl.eye_point(); var l: Array = _mind().fish.duplicate(); l.sort_custom(func(a, b): return a.pos.distance_to(e) < b.pos.distance_to(e)); return l[0]
func _steps(k: String) -> Array:
	if not k.begins_with("loop_one"): return super(k)      # the crossing's own steps
	var come := [["look", _rock(), 1.0], ["nearer", 2.3, 14.0]]
	match who:
		"patient": return come + [["mark", "beside them"], ["shoot", 1, 45.0], ["mark", "filmed"], ["until", func() -> bool: return not g.get_tree().get_nodes_in_group("sample_items").is_empty(), _rock()], ["shown", 20.0], ["still", 3.0], ["creep", 25.0], ["mark", "has the crumb"], ["look", _rock(), 3.0], ["end"]]
		"loops":                  # the whole loop once, the footage finished: the crossing, the idols, then the leap she saw from there (test_puzzle.gd "loop_one loops" hangs too far off to film them)
			return _crossing() + [["mark", "new place"], ["go", _p(56.0, 8.0, -7.6), 0.5, 1.0], ["look", _rock(), 1.5], ["nearer", 2.3, 14.0], ["mark", "beside them"], ["shoot", 1, 45.0], ["mark", "filmed"], ["until", func() -> bool: return not g.get_tree().get_nodes_in_group("sample_items").is_empty(), _rock()], ["creep", 25.0], ["mark", "has the crumb"],
				["look", _p(92, 0, -5), 2.5], ["mark", "sees the next place"], _sw(66, 2, -11, 0.9), _sw(75, 1.2, -14, 1.0), _sw(78.6, 1.0, -14.5, 0.6, 0.8), ["look", _p(93, 0, -12), 0.8], ["leap", _p(80.2, 1.0, 0.0), _p(93, 0, 1.0), 2.0, 8.0], ["for", _p(94, 0, -2.0), 1.0, 4.0], ["mark", "next place"], ["end"]]
		"hasty": return [["look", _rock(), 1.0], ["dash", 1.2, 4.0], ["mark", "they are gone"], ["shoot", 1, 6.0], ["back", 6.0], ["look", _rock(), 24.0], ["nearer", 2.3, 14.0], ["mark", "beside them"], ["shoot", 1, 45.0], ["mark", "filmed"], ["until", func() -> bool: return not g.get_tree().get_nodes_in_group("sample_items").is_empty(), _rock()], ["creep", 25.0], ["mark", "has the crumb"], ["end"]]
		"cuts": return come + [["nearer", 1.9, 10.0], ["mark", "beside them"], ["press_on", 9.0], ["mark", "has the sample"], ["look", _rock(), 4.0], ["back", 5.0], ["look", _rock(), 26.0], ["mark", "tries again"], ["nearer", 2.3, 12.0], ["shoot", 1, 20.0], ["mark", "gives up"], ["end"]]
		"keeps": return come + [["nearer", 1.9, 10.0], ["mark", "beside them"], ["press_on", 9.0], ["mark", "it is hers"], ["look", _rock(), 3.0], ["go", _p(57.5, 6, -7.4), 0.4, 1.0], ["turn", 6.0], ["still", 9.0], ["mark", "one is left"], ["end"]]
		"frees": return come + [["nearer", 1.9, 10.0], ["mark", "beside them"], ["press_on", 3.3], ["mark", "lets go"], ["look", _rock(), 3.0], ["back", 5.0], ["look", _rock(), 26.0], ["mark", "tries again"], ["nearer", 2.3, 14.0], ["shoot", 1, 45.0], ["mark", "filmed"], ["end"]]
	return super(k)
func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or not plan[i][0] in ["nearer", "shoot", "press_on", "back", "dash", "watch", "still", "shown", "turn"]: return super(t)
	var inp = Packet.new(); var dt := 1.0 / 60.0; step_t += dt; var s: Array = plan[i]; var f = _close(); var far: float = g.girl.eye_point().distance_to(f.pos)
	match s[0]:
		"nearer":                                       # to s[1] m of the nearest, as slowly as they like it, then still
			_aim(inp, f.pos, 0.5); inp.move = Vector2(0, clampf((far - float(s[1])) * 0.35, 0.0, 0.33))
			if step_t > float(s[2]) or far < float(s[1]) + 0.15 and step_t > 1.0: _next()
		"dash": _aim(inp, f.pos); inp.move = Vector2(0, 1.0); inp.thrust = 1.0; if far < float(s[1]) or step_t > float(s[2]) or _mind().fish.all(_mind().away): _next()
		"back": _aim(inp, _rock(), 0.6); inp.move = Vector2(0, -0.35); if step_t > float(s[1]): _next()
		"turn":                                           # she looks round at the one left behind
			var q = _mind().fish.filter(func(o): return o.state != _mind().State.HELD)[0]; _aim(inp, q.pos, 0.5); if step_t > float(s[1]) or step_t > 1.0 and (-g.cam.global_basis.z).dot((q.pos - g.cam.global_position).normalized()) > 0.96: _next()
		"still": if step_t > float(s[1]): _next()      # hands off: what the view does by itself is seen
		"shown": if step_t > float(s[1]) or _atlas() == null or _atlas().atlas.meets.events.any(func(e): return e[0] == "shown"): _next()      # hands off while Atlas shows her what he found
		"watch": _aim(inp, _mind().fish.filter(func(q): return q.state != _mind().State.HELD)[0].pos, 0.4); if step_t > float(s[1]): _next()
		"press_on":                                     # holds the button on it for s[1] s, or until it is done
			_aim(inp, f.pos, 0.8); inp.move = Vector2(0, clampf((far - 1.7) * 0.35, 0.0, 0.25)); _button("interact", step_t > 0.3)
			if step_t > float(s[1]) or _tool().used: _button("interact", false); _next()
		"shoot":                                        # film: the camera up, near enough for so small a fish, the zoom so that it fills a third of the picture
			var got: int = m.kit.events.filter(func(e): return e[1] == "clip").size(); var over: bool = step_t > float(s[2]) or got >= int(s[1])
			_button("observe", step_t < 0.1 or over and m.kit.want_up); var sub: Dictionary = m.kit.cam_core.subject
			var at: Vector3 = sub.pos if not sub.is_empty() else f.pos; _aim(inp, at, 0.5); _beside(inp, f, 2.4); _zoom = clampf(_zoom + (0.34 - float(sub.get("fill", 0.1))) * dt * 1.5, 0.0, 1.0); inp.thrust = _zoom
			if over and not m.kit.want_up: _button("observe", false); _zoom = 0.0; _next()
	return inp
## keeps about so far before the rock face where that fish is, sideways too: they work their way round a corner, and she goes along
func _beside(inp, f, far: float) -> void:
	var n: Vector3 = _mind().spots[f.spot].n; n.y = 0.0; var to: Vector3 = f.pos + n.normalized() * far - g.girl.eye_point()
	if to.length() < 0.35: return
	var q := (Basis.from_euler(Vector3(g.cam.pitch, g.cam.yaw, 0)).inverse() * to) as Vector3; inp.move = Vector2(q.x, -q.z).limit_length(1.0) * 0.9
func _v3(v: Vector3) -> Array: return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
func _open_to(a: Vector3, b: Vector3) -> int: return int(g.services.world.ray(a, b).is_empty())
func _rock_m(p: Vector3) -> float: var h: Dictionary = g.services.world.nearest_surface(p, 0.6); return 0.6 if h.is_empty() else snappedf((h.get("point", h.get("pos", p)) as Vector3).distance_to(p), 0.01)
func _physics_process(dt: float) -> bool:
	if g != null and g.ready_done and m.kit != null:
		_n += 1
		if _n % 3 == 0 and m.kit.want_up: _him()
		elif _n % 3 == 0 and not m.kit.taking: _before_her()
		if _n % 12 == 0:
			var k = _mind(); var e: Vector3 = g.girl.eye_point(); var cc = m.kit.cam_core; var S: Array = k.State.keys()
			log_rows.append([snappedf(g.clock.t, 0.1), plan[mini(i, plan.size() - 1)][0], snappedf(k.fish[0].pos.distance_to(e), 0.01), snappedf(k.fish[1].pos.distance_to(e), 0.01), S[k.fish[0].state], S[k.fish[1].state], snappedf(cc.q, 0.01), snappedf(float(cc.subject.get("fill", 0)), 0.01), snappedf(float(cc.subject.get("off", 9)), 0.01), snappedf(cc._turn, 0.01), cc.hint, snappedf(g.girl.velocity().length(), 0.01), _open_to(e, k.fish[0].pos), _open_to(e, k.fish[1].pos), snappedf(k.fish[0].pos.distance_to(k.fish[1].pos), 0.01), _rock_m(k.fish[0].pos), _rock_m(k.fish[1].pos), _v3(e), _v3(k.fish[0].pos), _v3(k.fish[1].pos), _v3(g.world_root.water.flow.at(e, 0.0) if g.world_root.water.flow.has_method("at") else Vector3.ZERO), _v3(_puz().water(e)), snappedf(g.last_inp.move.x, 0.01), snappedf(g.last_inp.move.y, 0.01)])
	return super(dt)
func _atlas(): var l: Array = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("atlas") != null and n.get("begun") != null); return null if l.is_empty() else l[0]
## Over her shoulder: [s, step, m from him to the line lens-her, share of that line, m from the lens, in front of it]
var over: Array = []
func _before_her() -> void:
	var q = _atlas(); var c: Camera3D = g.cam if g.cam is Camera3D else g.get_viewport().get_camera_3d()
	if q == null or c == null or q.atlas.flight == null: return
	var p: Vector3 = q.atlas.flight.pos; var e := c.global_position; var h: Vector3 = g.girl.centre(); var n := Geometry3D.get_closest_point_to_segment(p, e, h)
	over.append([snappedf(g.clock.t, 0.01), plan[mini(i, plan.size() - 1)][0], snappedf(n.distance_to(p), 0.01), snappedf((n - e).length() / maxf((h - e).length(), 0.01), 0.01), snappedf(e.distance_to(p), 0.01), int((c.global_transform.affine_inverse() * p).z < 0.0)])
func _him() -> void:
	var q = _atlas(); var c: Camera3D = g.cam if g.cam is Camera3D else g.get_viewport().get_camera_3d()
	if q == null or c == null or m.kit.cam_core.subject.is_empty(): return
	var a = q.atlas; var l: Vector3 = c.global_transform.affine_inverse() * a.flight.pos; var f: Vector3 = m.kit.cam_core.subject.pos; var e := c.global_position; var near := Geometry3D.get_closest_point_to_segment(a.flight.pos, e, f).distance_to(a.flight.pos); var ty := tan(deg_to_rad(c.fov) * 0.5); var into := 0
	for k in 9: var d := l + Vector3(k % 3 - 1, k / 3 - 1, 0) * 0.25; into += int(-d.z > 0.05 and absf(d.y / d.z) < ty and absf(d.x / d.z) < ty * 16.0 / 9.0)
	him.append([snappedf(g.clock.t, 0.01), a.meets.find.beat if a.meets.find != null else -1, snappedf(-l.z, 0.01), snappedf(near, 0.01), snappedf(into / 9.0, 0.01), snappedf(f.distance_to(a.flight.pos), 0.01)])
func _finish() -> void:
	if not _over:
		var at = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("atlas") != null and n.get("begun") != null); var tl = g.level.plugs.filter(func(n): return is_instance_valid(n) and String(n.name).begins_with("Sampler"))
		var r := {"who": who, "marks": marks, "events": m.kit.events, "atlas": at[0].atlas.meets.events if not at.is_empty() else [], "tool": tl[0].events if not tl.is_empty() else [], "rows": log_rows, "him": him, "over": over, "fish": _mind().events, "wary": _mind().wary}
		var p := out_path.trim_suffix(".json") + "_sample.json"; var f := FileAccess.open(p, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close()
	super()

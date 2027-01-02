## Grey garden play test 0.1.0 (22 Dec 2026): two scripted visitors play the test level through the game's own input (stick, look,
## the observe and interact buttons), and the run is measured against sandboxes/grey_garden/PASS.md.
##   calm    goes slowly near animals, waits, films, takes the flake, rides the turtle, comes up through the gap
##   rushed  swims at everything at full speed and films for a few seconds
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_grey_garden.gd -- --who calm|rushed [--out x.json] [--film dir --every n --size w h]
## With --film (needs a display, tools/README): saves the frames of the run as jpg, no measuring change.
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const Level := preload("res://blockout/blockout_level.gd")
const Y0 := 2.4

var who := "calm"
var out_path := ""
var film := ""
var every := 2
var size_ := Vector2i(960, 540)
var secs := 420.0
var cut := []                          # film only between these times (s)
var m: KitPlay
var g: GameRoot
var rec: Dictionary
var plan: Array = []
var i := 0
var step_t := 0.0
var done := false
var frame := 0
var shots: Array = []
# measuring
var rows: Array = []
var marks: Array = []                  # [t, what]
var stuck := 0.0
var worst_stuck := 0.0
var rock_cam := 0.0
var tick_ms := 0.0
var lives_ms := 0.0                       # of it: the level's own animals
var tick_n := 0
var last_p := Vector3.ZERO

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		match a[k]:
			"--who": who = a[k + 1]
			"--out": out_path = a[k + 1]
			"--film": film = a[k + 1]
			"--every": every = int(a[k + 1])
			"--size": size_ = Vector2i(int(a[k + 1]), int(a[k + 2]))
			"--secs": secs = float(a[k + 1])
			"--cut": cut.append([float(a[k + 1]), float(a[k + 2]), 1])
			"--fast": cut.append([float(a[k + 1]), float(a[k + 2]), 2])      # every other picture: twice the speed
	root.size = size_
	Engine.physics_ticks_per_second = 60; Engine.max_physics_steps_per_frame = 8
	m = KitPlay.new(); m.g = KitPlay.make_game(_record()); g = m.g; rec = g.kit_level
	g.input_source = _pad
	root.add_child.call_deferred(m)
	if film != "": DirAccess.make_dir_recursive_absolute(film)
	ride_to = w(41, -63.5, -6.0)
	plan = _calm() if who == "calm" else _rushed()

func _record() -> String: return "res://sandboxes/grey_garden/profile.json"
var see_m := 20.0                      # m: how near counts as alive on screen (PASS.md of the level)
var rider_sp := "turtle"               # who she rides, and where she lets go
var ride_to := Vector3.ZERO            # w(41, -63.5, -6.0)

func w(x: float, y: float, z: float) -> Vector3: return Vector3(x, z + Y0, -y)

## ---- the two visitors: steps [kind, args...] ----
## go: point, stick, how near counts as there | film: species, seconds at most | wait: Callable, seconds at most, look at |
## take / hold / letgo | mark
func _calm() -> Array:
	return [
		["mark", "eels"], ["look", w(-63, -8, -14.4), 1.5],
		["go", w(-76, -4.5, -13.4), 1.0, 1.5], ["go", w(-72, -5.5, -13.9), 0.32, 1.0],
		["film", "garden_eel", 50.0, 2], ["mark", "eels done"],
		["go", w(-61, -5, -11.4), 0.8, 2.0], ["go", w(-48, -11, -11.8), 0.9, 1.5], ["mark", "low door"], ["go", w(-38, -11, -11.6), 0.7, 1.2], ["go", w(-31, -10.4, -9.6), 0.7, 1.5], ["mark", "clownfish"], ["go", w(-25.6, -8.2, -7.9), 0.32, 0.8], ["film", "clownfish", 40.0, 2], ["mark", "clownfish done"], ["go", w(-14.1, -3.1, -7.8), 0.6, 1.2], ["go", w(-4, -0.8, -7.7), 0.8, 1.5],   # the locked garden picture's own lane
		["mark", "turtle"], ["go", w(5, 3, -8.2), 0.32, 1.2],
		["wait", func(): return _turtle().brain.state == 2, 40.0, _turtle_pos],
		["film", "turtle", 32.0, 2], ["go", w(9.5, 2.5, -7.8), 0.25, 0.8],
		["wait", func(): return g.get_tree().get_nodes_in_group("sample_items").size() > 0, 40.0, _turtle_pos],
		["hold", 14.0], ["mark", "turtle done"],
		["ride", 60.0], ["mark", "rim"], ["go", w(48, -62.5, -5.6), 0.6, 1.5], ["film", "manta", 45.0, 2], ["mark", "rim done"],
		["go", w(31, -50, -3.0), 1.0, 2.0], ["go", w(12, -46, -3.0), 1.0, 2.0], ["mark", "damsels"], ["go", w(0.5, -46.5, -3.0), 0.32, 0.8],
		["film", "damselfish", 50.0, 2], ["mark", "damsels done"],
		["go", w(4, -34, -3.4), 1.0, 2.0], ["go", w(12, -14, -8.0), 1.0, 2.0], ["take", 20.0],
		["mark", "gap"], ["go", w(5.5, -20, -11.2), 0.9, 1.2], ["go", w(3, -26, -11.2), 0.7, 1.0], ["go", w(1, -32, -11.0), 0.7, 1.0], ["go", w(0, -36.5, -10.2), 0.7, 1.0],
		["go", w(-0.6, -40, -6.8), 0.7, 1.0], ["go", w(-1.8, -44.5, -3.4), 0.8, 1.2], ["mark", "gap done"], ["look", w(-7, -47, -3.0), 3.0], ["end"]]

func _rushed() -> Array:
	return [
		["mark", "eels"], ["go", w(-63, -8, -13.9), 2.0, 2.0], ["film", "garden_eel", 8.0], ["mark", "eels done"], ["note", "rush over eels"],
		["go", w(-48, -11, -11.8), 2.0, 2.0], ["go", w(-31, -10.4, -9.6), 2.0, 1.5], ["go", w(-23.8, -8.3, -7.9), 2.0, 2.0], ["go", w(-9.2, -1.7, -7.7), 2.0, 2.0], ["mark", "turtle"], ["go", w(12, 2, -7.6), 2.0, 2.0], ["wait", func(): return _turtle().brain.state != 0 and _turtle().brain.pos.distance_to(g.girl.centre()) < 14.0, 60.0, _turtle_pos],
		["chase", 12.0], ["film", "turtle", 8.0], ["mark", "turtle done"],
		["go", w(5.5, -20, -11.0), 2.0, 2.0], ["go", w(2, -24, -4.0), 2.0, 2.0], ["mark", "damsels"], ["go", w(-7, -47, -3.0), 2.0, 1.5], ["film", "damselfish", 8.0], ["mark", "damsels done"], ["note", "rush over damsels"],
		["go", w(8, -46, -2.5), 2.0, 1.5], ["look", w(-7, -47, -3.0), 25.0], ["end"]]

func _turtle(): return _col(rider_sp)
func _turtle_pos() -> Vector3: return _turtle().brain.pos
func _col(sp: String): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("species") == sp and not n.has_method("sample_target"))[0]
func _subject(sp: String) -> Dictionary:
	var eye: Vector3 = g.girl.eye_point()
	var n = _col(sp)
	if n.has_method("holdable"): return n.observe_subject(eye, Vector3.FORWARD)
	var c := Vector3.ZERO
	for h in n.sim.home: c += h
	c /= n.sim.n
	return n.observe_subject(eye, (c - eye).normalized())

## ---- the pad ----
var _aim_v := Vector2.ZERO
func _aim(inp, at: Vector3, slow := 1.0) -> float:           # turn the view as a thumb does: eased, never faster than 2.4 rad/s
	var d: Vector3 = at - g.girl.eye_point()
	var yaw := atan2(-d.x, -d.z); var pit := atan2(d.y, Vector2(d.x, d.z).length())
	var e := Vector2(wrapf(yaw - g.cam.yaw, -PI, PI), pit - g.cam.pitch)
	var want := (e * 3.0).limit_length(2.4 * slow)
	_aim_v = _aim_v.lerp(want, 0.12)
	var k: float = 1.0 / maxf(0.2, m.kit.cam_core.look_scale() if m.kit != null else 1.0)
	inp.look = _aim_v * k * _look_sign
	return e.length()
var _look_sign := Vector2(-1, 1)

func _next(what := "") -> void:
	if what != "": marks.append([snappedf(g.clock.t, 0.01), what])
	i += 1; step_t = 0.0

func _button(a: String, on: bool) -> void:
	if on and not Input.is_action_pressed(a): Input.action_press(a)
	elif not on and Input.is_action_pressed(a): Input.action_release(a)

func _pad(t: float):
	var inp = Packet.new()
	if m.kit == null or not g.ready_done or done or i >= plan.size(): return inp
	var dt := 1.0 / 60.0
	step_t += dt
	var s: Array = plan[i]
	var her: Vector3 = g.girl.centre()
	match s[0]:
		"mark", "note": _next(s[1])
		"look":
			_aim(inp, s[1])
			if step_t > float(s[2]): _next()
		"go":
			var e := _aim(inp, s[1])
			var push: float = float(s[2]) * (1.0 if e < 0.6 else 0.25)
			inp.move = Vector2(0, minf(push, 1.0)); inp.thrust = 1.0 if push > 1.5 else 0.0
			if her.distance_to(s[1]) < float(s[3]) or step_t > 30.0:
				if step_t > 30.0: marks.append([snappedf(t, 0.01), "late to %d %s" % [i, s[1]]])
				_next()
		"leap":                                         # up to s[1] at speed, ascend held; out of the water she turns to s[2]
			var out: bool = g.girl.eye_point().y > Y0 + 0.05
			var el := _aim(inp, s[2] if out else her + Vector3.UP * 5.0 + ((s[2] - her) * Vector3(1, 0, 1)).normalized() * (0.7 if her.y < Y0 - 4.0 else 2.6)); inp.move = Vector2(0, 1.0 if el < 0.9 or out else 0.3); inp.thrust = 1.0 if float(s[3]) > 1.5 and el < 0.9 else 0.0; inp.ascend = her.y > Y0 - 5.0 or out; inp.jump_pressed = inp.ascend
			if step_t > float(s[4]): _next()
		"press":                                        # leans on a stone until it has turned
			_aim(inp, s[1]); inp.move = Vector2(0, 0.8)
			if step_t > float(s[2]) or _turned(): _next()
		"until":                                        # hang still until it is so
			if s.size() > 2: _aim(inp, s[2])
			if s[1].call() or step_t > 30.0: _next()
		"for":                                          # swim at one point for so long, there or not
			var ef := _aim(inp, s[1]); inp.move = Vector2(0, minf(float(s[2]), 1.0) * (1.0 if ef < 0.6 else 0.25)); inp.thrust = 1.0 if float(s[2]) > 1.5 else 0.0
			if step_t > float(s[3]) or her.distance_to(s[1]) < 1.5: _next()
		"wait":
			_aim(inp, s[3].call(), 0.6)
			if s[1].call() or step_t > float(s[2]): _next()
		"film":
			var sub := _subject(s[1])
			var got: int = m.kit.events.filter(func(e): return e[1] == "clip" and String(e[2]).begins_with(String(s[1]) + "/")).size()
			var over: bool = step_t > float(s[2]) or got >= (int(s[3]) if s.size() > 3 else 1)
			if over and step_t < 0.05 and not m.kit.want_up: _next(); return inp      # someone else's film already caught this one
			_button("observe", step_t < 0.1 or (over and m.kit.want_up))
			if not sub.is_empty(): _aim(inp, sub.pos, 0.5)
			var fill: float = m.kit.cam_core.subject.get("fill", 0.1)
			_zoom = clampf(_zoom + (0.34 - fill) * dt * 1.2, 0.0, 1.0); inp.thrust = _zoom
			if over and not m.kit.want_up: _button("observe", false); _zoom = 0.0; _next()
		"take":                                         # find the flake, go to it, hold the button
			var it := g.get_tree().get_nodes_in_group("sample_items")
			if it.is_empty(): _button("interact", false); _next(); return inp
			var p: Vector3 = it[0].global_position
			_aim(inp, p)
			var far := g.girl.eye_point().distance_to(p)
			inp.move = Vector2(0, clampf((far - 1.5) * 0.6, 0.0, 1.0))
			_button("interact", far < 2.3)
			if step_t > float(s[1]): _button("interact", false); _next("no flake")
		"hold":                                         # take the turtle's shell as it turns to go
			_aim(inp, _turtle_pos(), 0.8)
			var far2 := g.girl.eye_point().distance_to(_turtle_pos())
			inp.move = Vector2(0, clampf((far2 - 1.7) * 0.35, 0.0, 0.5))
			_button("interact", far2 < 2.6 and fmod(step_t, 0.6) < 0.3)
			if m.kit.holding != null or step_t > float(s[1]): _button("interact", false); _next()
		"catch":                                        # let the one that is passing come, and take hold
			var far3 := g.girl.eye_point().distance_to(_turtle_pos()); var e3 := _aim(inp, _turtle_pos() + _turtle().brain.fwd * clampf(far3 * 0.5, 0.0, 6.0))
			inp.move = Vector2(0, 0.0 if far3 > 6.5 else clampf((far3 - 1.2) * 0.12, 0.12, 0.33) * (1.0 if e3 < 0.8 else 0.3))      # in its way, still; then slowly to it
			_button("interact", far3 < 3.5 and fmod(step_t, 0.6) < 0.3)
			if m.kit.holding != null or step_t > float(s[1]): _button("interact", false); _next("" if m.kit.holding != null else "not caught")
		"creep":                                        # as "take", slowly enough not to wake anyone
			var it2 := g.get_tree().get_nodes_in_group("sample_items")
			if it2.is_empty(): _button("interact", false); _next(); return inp
			_aim(inp, it2[0].global_position, 0.5); var far4 := g.girl.eye_point().distance_to(it2[0].global_position)
			inp.move = Vector2(0, clampf((far4 - 1.5) * 0.3, 0.0, 0.3)); _button("interact", far4 < 2.3)
			if step_t > float(s[1]): _button("interact", false); _next("not taken")
		"ride":
			var ahead: Vector3 = _turtle_pos() + _turtle().brain.fwd * 8.0
			_aim(inp, ahead, 0.5)
			var at_rim: bool = _turtle().brain.pos.distance_to(ride_to) < 5.0
			_button("interact", at_rim and fmod(step_t, 0.6) < 0.3)
			if m.kit.holding == null or step_t > float(s[1]): _button("interact", false); _next()
		"chase":
			var e2 := _aim(inp, _turtle_pos()); inp.move = Vector2(0, 1.0 if e2 < 0.7 else 0.2); inp.thrust = 1.0
			if step_t > float(s[1]): _next()
		"end": done = true
	return inp
var _zoom := 0.0
func _turned() -> bool: return false      # (tests/test_puzzle.gd)

## ---- measuring, 10 times a second ----
func _live() -> Array:                    # [pos, name] of everything alive and out
	var l := []
	for n in g.level.plugs.filter(func(q): return is_instance_valid(q)):
		if n.has_method("holdable"):
			if n.brain.state != 0: l.append([n.brain.pos, n.species])
		elif n.get("sim") != null:
			for k in range(0, n.sim.n, 3):
				if n.sim.out[k] > 0.5: l.append([n.sim.home[k] + Vector3.UP * 0.4, n.species])
	for s in g.school_nodes: l.append([s.sim.centroid() if s.sim != null and s.sim.has_method("centroid") else s.home, "school"])
	return l

func _seen(within: float) -> String:
	var cam: Camera3D = g.cam
	var v := cam.get_viewport().get_visible_rect().size
	for q in _live():
		var p: Vector3 = q[0]
		if cam.global_position.distance_to(p) > within or cam.is_position_behind(p): continue
		var u := cam.unproject_position(p)
		if u.x < 0 or u.y < 0 or u.x > v.x or u.y > v.y: continue
		if g.services.world.ray(cam.global_position, p + (cam.global_position - p).normalized() * 0.6).is_empty(): return q[1]
	return ""

func _cam_bad(c: Vector3) -> String:
	var fl: float = Level.Kit.field_height(g.level.ground, c.x, c.z)
	return "camera under the ground by %.2f m at %.1f %.1f" % [fl - c.y, c.x, -c.z] if c.y < fl + 0.02 else ""

func _row() -> Array:                     # what else this level is measured by
	var tu = _turtle().brain
	return [snappedf(_col("garden_eel").sim.out_share(), 0.01), snappedf(_col("damselfish").sim.out_share(), 0.01), tu.state, snappedf(tu.trust, 0.01)]

func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	tick_ms += float(g.stats.phase_ms.get("plugs", 0.0)); lives_ms += float(g.stats.lives_ms); tick_n += 1
	var p: Vector3 = g.girl.centre()
	if g.last_inp != null and g.last_inp.move.length() > 0.2 and m.kit.holding == null and p.distance_to(last_p) < 0.1 * dt: stuck += dt
	else: stuck = 0.0
	worst_stuck = maxf(worst_stuck, stuck); last_p = p
	if g.clock.tick % 6 == 0:
		var c: Vector3 = g.cam.global_position
		g.services.world.top = c.y + 0.3
		var bad := _cam_bad(c)
		if bad != "": rock_cam += 0.1; marks.append([snappedf(g.clock.t, 0.1), bad])
		rows.append([snappedf(g.clock.t, 0.1), snappedf(p.x, 0.1), snappedf(-p.z, 0.1), snappedf(p.y - Y0, 0.1), snappedf(g.girl.velocity().length(), 0.01), _seen(see_m)] + _row() + [i])
	if g.clock.tick % 60 == 0: rest.append(_rest_row())
	if (done or g.clock.t > secs) and film == "": _finish(); return true
	return false

func _process(_d: float) -> bool:
	if film == "" or g == null or not g.ready_done or m.kit == null: return false
	frame += 1
	var t: float = g.clock.t + _skipped()
	var want := cut.is_empty()
	var warm := want
	var nth := every
	for c in cut:
		if t >= c[0] and t <= c[1]: want = true; nth = every * int(c[2])
		warm = warm or (t >= c[0] - _warm_s() and t <= c[1])
	if warm != _drew:                                     # nor its helpers (the sun's map alone cost a second a frame on a cloud machine)
		_drew = warm; for v in root.find_children("*", "SubViewport", true, false): RenderingServer.viewport_set_active(v.get_viewport_rid(), warm)
	root.disable_3d = not warm                            # between the cuts the world is not drawn; the picture settles 1.6 s before each (the draw loop
	# itself stays on: with it off, what the game sends the graphics card each frame piled up and stalled the run)
	if g.sea != null and g.sea.get("fft") != null:        # and the waves are not worked out
		if warm and not g.sea.fft.is_processing(): g.sea.fft.time_s = fmod(t, 600.0)
		g.sea.fft.set_process(warm)
	if frame % 30 == 0: printerr("  film: %.0f s wall, %.1f s played, %s, %d frames" % [Time.get_ticks_msec() / 1000.0, t, "drawing" if warm else "skipping", shots.size()])
	if want and frame % nth == 0:
		RenderingServer.frame_post_draw.connect(_save.bind(shots.size()), CONNECT_ONE_SHOT); shots.append(snappedf(t, 0.01)); printerr("  picture %d at %.2f, %.0f s wall" % [shots.size(), t, Time.get_ticks_msec() / 1000.0])
	if done or t > secs or (not cut.is_empty() and t > float(cut[-1][1]) + 0.2):
		_finish(); return true
	return false

var _drew := true
func _skipped() -> float: return 0.0      # what a film left out by a jump, s
func _warm_s() -> float: return 1.6
func _save(n: int) -> void: root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [film, n], 0.92)

var _over := false

## ---- busy or at rest, once a second (tests/rest_rule.py): kinds of animals and separate things near her with nothing in between ----
const REST_M := 18.0
var rest: Array = []                   # [t, kinds, things]
func _rest_row() -> Array:
	var c: Vector3 = g.girl.centre(); var near := {}; var n := 0
	for q in _live():
		var d := c.distance_to(q[0])
		if d < REST_M: near.get_or_add(q[1], []).append([d, q[0]])
	var kinds := 0
	for k in near:
		near[k].sort_custom(func(a, b): return a[0] < b[0])
		for q in near[k].slice(0, 3):
			if _open(c, q[1]): kinds += 1; break
	for q in rec.get("shapes", []):
		if q[0] in ["rock", "fall", "heightfield", "land"]: continue
		var y: float = Y0 + q[2][2] if q[2].size() > 2 and q[2][2] != null else Level.Kit.field_height(g.level.ground, q[2][0], -q[2][1]) + 0.9
		var p := Vector3(q[2][0], y, -q[2][1])
		if c.distance_to(p) < REST_M and _open(c, p): n += 1
	return [snappedf(g.clock.t, 0.1), kinds, n]
func _open(a: Vector3, b: Vector3) -> bool: return g.services.world.ray(a, b + (a - b).normalized() * minf(0.9, a.distance_to(b) * 0.5)).is_empty()
## what the underwater view is told about the sea floor against the level's own ground: the largest difference, m (it once saw the lagoon's flat sand under deep water)
func _depth_off() -> float:
	var e: Dictionary = g.level.ground; var tex: ImageTexture = g.world_root.depth_map; var img: Image = tex.get_image() if tex != null else null
	if img == null or not e.get("h") is PackedFloat32Array: return -1.0
	var worst := 0.0
	for j in range(0, int(e.nz), 7):
		for i in range(0, int(e.nx), 7):
			var y: float = e.h[j * int(e.nx) + i]; var real := WorldRoot.HOLE_M if is_nan(y) else Y0 - y
			worst = maxf(worst, absf(img.get_pixel(i, j).r - real))
	return worst
func _finish() -> void:
	if _over: return
	var atlas := 0.0      # Atlas beside her has his own limit: he goes where she goes, so he is no part of a place
	for q in g.level.plugs: if is_instance_valid(q) and q.get("used_us") != null: atlas = q.used_us / 1000.0 / maxf(q.ticks, 1)
	var r := {"who": who, "atlas_ms": atlas, "secs": g.clock.t, "marks": marks, "events": m.kit.events, "clips": m.kit.log_.clips(), "samples": m.kit.log_.samples(), "stuck_s": worst_stuck, "cam_in_rock_s": rock_cam, "rows": rows, "rest": rest, "plug_ms": tick_ms / maxf(tick_n, 1), "lives_ms": lives_ms / maxf(tick_n, 1), "depth_off": _depth_off(), "shots": shots}
	print("GREY GARDEN %s: %.0f s, clips %s, samples %s, stuck %.1f s, camera in rock %.1f s" % [who, g.clock.t, m.kit.log_.clips(), m.kit.log_.samples(), worst_stuck, rock_cam])
	for k in marks: print("  ", k)
	for e in m.kit.events: print("  ev ", e)
	var f := FileAccess.open(out_path if out_path != "" else "user://grey_garden_%s.json" % who, FileAccess.WRITE)
	f.store_string(JSON.stringify(r)); f.close(); done = true; _over = true

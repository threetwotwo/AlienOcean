## The ship comes when she calls, in the real calm garden (thread "Design and build the ships", 27 Dec 2026): from its place beside the way out to her, wherever she is.
## G1 it comes to rest 3.2 to 5.5 m from her, in time   G2 no solid ball of the hull is ever more than 60 mm in rock or coral   G3 beside her at walking pace, never nearer than 2.9 m   G4 looking for the way (about 2 s) costs 0.6 ms a tick in the mean, fails from 0.9 as G10 of the garden does (the same main read .53 to .84 on cloud machines in one day), 2.5 ms at worst
## G5 she can climb in where it waits: seated within 14 s   G6 Atlas stays out of it   G7 it answers with its lamps when Atlas has passed the call on, and bows when it is with her   G8 a tap of the companion button is not a call, holding it is
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_ship_comes_garden.gd [-- --only name] [--fault blind]      blind: it does not feel the reef on its way; must fail.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd"); const Play := preload("res://adapters/godot/kit_play.gd"); const Comes := preload("res://core/m09_vessel/ship_comes.gd")
const PLACES := {"start": [-32.3, -52.1, -9.4], "half way in": [-10.1, -29.5, -10.2], "domes": [0.0, -4.0, -8.0], "ledge": [3.3, 20.7, -7.4], "over the reef": [6.0, 4.0, -4.0]}
var g: GameRoot; var v; var t := 0.0; var fails := 0; var names := []; var c := {}; var from := Transform3D(); var only := ""; var blind := false; var press := false; var i := -1
class Blind extends Comes:
	func _none(_x: float, _z: float) -> float: return -INF
	func step(dt: float, w: Dictionary) -> Dictionary:
		w.top_at = _none; return super(dt, w)
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func at(p: Array) -> Vector3: return Vector3(p[0], p[2] + LagoonWaterField.SURFACE_Y, -p[1])

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--only"): only = a[a.find("--only") + 1]
	blind = "blind" in a; names = PLACES.keys().filter(func(n): return only == "" or only in n)
	g = Play.make_game("res://sandboxes/calm_garden/profile.json"); g.input_source = _inp; g.bubbles_on = false; root.add_child(g)
	if not g.ready_done: await g.ready
	if not InputMap.has_action("companion"): InputMap.add_action("companion")
	var kit := FieldKit.new(); g.add_child(kit); kit.setup(g)
	v = g.get_tree().get_nodes_in_group("vessels")[0]; from = v.frame(); g.ticked.connect(_after)

func _inp(_t: float):
	var k = Packet.new(); if press: k.board_pressed = true; press = false
	return k

func _next() -> void:
	i += 1; if i >= names.size(): print("SHIP COMES, GARDEN %d failed" % fails); quit(1 if fails > 0 else 0); return
	var p := at(PLACES[names[i]]); var s = g.girl.body.motor.swimmer; s.set_pose(p, 0.0, 0.0); g.girl.body.global_position = p - Vector3(0, 0.42, 0)
	v.sub.set_pose(from.origin, from.basis.get_euler().y); v._last = v.sub.pos; v.comes = Blind.new() if blind else Comes.new(); v.mind = preload("res://core/m09_vessel/ship_mind.gd").new()
	c = {"n": names[i], "p": p, "t": 0.0, "deep": 0.0, "near": INF, "hasty": 0.0, "rest": -1.0, "sat": -1.0, "gap": INF, "nods": v.mind.nods, "flash": INF, "where": Vector3.ZERO, "calm": 0.0}
	# what the look costs, on its own
	var q = Comes.new(); var w: Dictionary = v._way_world(); w.her = p; q.calls(v.sub.pos, p); var us := []
	while q.state == "looks" and us.size() < 1000: var a := Time.get_ticks_usec(); q.step(1.0 / 60.0, w); us.append(Time.get_ticks_usec() - a)
	c.cost = us; c.kind = "%s, %d cells, %d spots, %d corners, whole %s" % [q.state, q.cells, q.asked, q.path.size() - 1, q.whole]

func _after(_n: int) -> void:
	var dt := 1.0 / 60.0; t += dt; if t < 1.0: return
	if c.is_empty(): _next(); return
	c.t += dt; var s = g.girl.body.motor.swimmer; var a = g.girl.body.motor.act; var f: Transform3D = v.frame()
	if i == 0 and not c.has("tapped"):      # once: a short press, then nothing for half a second
		c.t = 0.0; c.tap = float(c.get("tap", 0.0)) + dt
		if absf(c.tap - 0.10) < 0.5 * dt: Input.action_press("companion")
		if absf(c.tap - 0.25) < 0.5 * dt: Input.action_release("companion")
		if c.tap > 0.8: ok(not v.comes.on(), c.n + ": G8 a short press is not a call"); c.tapped = true
		return
	if absf(c.t - 0.5) < 0.5 * dt: Input.action_press("companion")
	if absf(c.t - 0.85) < 0.5 * dt: ok(v.comes.on(), c.n + ": G8 she holds the button and it is called"); c.t0 = c.t
	if absf(c.t - 1.6) < 0.5 * dt: Input.action_release("companion")
	for q in v.rec.hull_balls:
		var m: Vector3 = f * Vector3(q[0], q[1], q[2]); var h: Dictionary = v._wq.nearest_surface(m, q[3])
		if not h.is_empty(): var x: float = float(q[3]) - (m - h.point).dot(h.normal); if x > c.deep: c.deep = x; c.where = v.sub.pos
		if v.atlas != null and c.t > 1.0 and c.rest < 0.0: c.gap = minf(c.gap, v.atlas.flight.pos.distance_to(m) - float(q[3]))
	if c.rest < 0.0:
		var d := Vector2(f.origin.x - s.pos.x, f.origin.z - s.pos.z).length()
		if c.t > 1.0: c.near = minf(c.near, d); if d < 7.0 and v.velocity.length() > c.hasty: c.hasty = v.velocity.length(); c.how = "%.1f m off, sinking %.1f, the stream %.1f" % [d, -v.velocity.y, v.drift.length()]
		if c.flash == INF and c.t > 0.6 and v.mind._answer < 0.1: c.flash = c.t - 0.5
		if c.t > 1.0 and not v.comes.on() and v._wakes <= 0.0: c.rest = c.t - 0.5
		elif c.t > 90.0: c.rest = 99.0
		if c.rest >= 0.0:
			var us: Array = c.cost; var sum := 0.0; for u in us: sum += u
			print("-- %s: %s after %.1f s from %.0f m away (%s), %.1f m from her, %.1f m higher, nearest %.1f, near her %.1f m/s (%s), deepest %.0f mm at %s, looked %d ticks, %.2f ms mean, %.2f worst" % [c.n, v.comes.state, c.rest, from.origin.distance_to(c.p), c.kind, d, f.origin.y - s.pos.y, c.near, c.hasty, c.get("how", ""), c.deep * 1000.0, str(c.where.snapped(Vector3.ONE * 0.1)), us.size(), sum / us.size() / 1000.0, us.max() / 1000.0])
			ok(v.comes.state == "here" and d > 3.2 and d < 5.5, c.n + ": G1 it rests beside her"); ok(c.deep < 0.06, c.n + ": G2 the hull stays out of rock and coral"); ok(c.hasty < 2.2 and c.near > 2.9, c.n + ": G3 slowly beside her")
			ok(sum / us.size() < 900.0 and us.max() < 2500.0, c.n + ": G4 the look costs little, %.2f ms a tick%s" % [sum / us.size() / 1000.0, "" if sum / us.size() < 600.0 else ", OVER .60: time main's garden (G10) on this machine now"]); ok(c.gap > 0.0, c.n + ": G6 Atlas keeps out of it, %.2f m" % c.gap)
	else:
		c.calm += dt
		if absf(c.calm - 0.5) < 0.5 * dt: ok(c.flash > 1.0 and c.flash < 2.0 and v.mind.nods > c.nods, c.n + ": G7 it answers after %.1f s and bows" % c.flash)
		if absf(c.calm - 2.5) < 0.5 * dt: press = true
		if a.kind == "aboard" and a.phase == "seated" and c.sat < 0.0: c.sat = c.calm - 2.5; ok(c.sat < 14.0, c.n + ": G5 she sits after %.1f s" % c.sat); a.leave_vessel()
		if c.sat < 0.0 and c.calm > 18.0: ok(false, c.n + ": G5 she sits (%s, %s)" % [a.kind, str(a.get("refused"))]); c.sat = 99.0
		if c.sat >= 0.0 and a.kind != "aboard": _next()

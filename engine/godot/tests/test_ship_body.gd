## Do the small ship's moving parts act as one? (thread "Design and build the ships", 27 Dec 2026; Gary: "figure out how the engines should work/steer and how the flashlight would work too with the ball. one unified system working seamlessly with one another")
## SB1 the lamps are first: nine tenths of the way to where she looks within 0.2 s, long before the hull.  SB2 up: both engines stand up (80 degrees or more) and push; down: they point down; back: they stay level and turn backwards.
## SB3 a turn: the engine on the outer side pushes more; on the spot the inner one runs backwards.  SB4 the tail lies into the turn, never past what its rams allow, and is never quite still; it wags when the ship greets her.
## SB5 weight: no engine tips faster than 3 rad/s, the tail runs past a little and settles.  SB6 the same at 30 and at 120 steps a second.  SB7 the rams: at the tail's furthest the bright rod is still in its cylinder and never knocks on its end (from the model).
## Run: godot --headless --path . --script res://tests/test_ship_body.gd [-- --fault "late lamps"|"stiff engines"|"wrong rudder"]      exit 0 = all pass
extends SceneTree
const Moves := preload("res://core/m09_vessel/ship_body.gd")
var fails := 0; var fault := ""
func ok(v: bool, s: String) -> void: print("PASS " if v else "FAIL ", s); fails += 0 if v else 1
func world(over := {}) -> Dictionary:
	var w := {"throttle": Vector3.ZERO, "yaw_rate": 0.0, "gap": Vector2.ZERO, "pitch": 0.0, "pitch_rate": 0.0, "look": Vector2.ZERO, "ears": Vector2.ZERO, "awake": 1.0}; w.merge(over, true); return w
func run(over: Dictionary, secs: float, hz := 60.0, m = null):
	if m == null: m = Moves.new(); m.fault = fault
	for i in int(secs * hz): m.step(1.0 / hz, world(over))
	return m

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); fault = a[a.find("--fault") + 1] if a.has("--fault") else ""
	var m = run({"look": Vector2(0.4, 0.3)}, 0.2); ok(m.pan > 0.36 and m.lamp > Moves.LAMP_REST + 0.27, "SB1 lamps after 0.2 s: %.0f of %.0f degrees to the side" % [rad_to_deg(m.pan), rad_to_deg(0.4)])
	m = run({"throttle": Vector3(0, 1, 0)}, 2.0); ok(minf(m.engine.x, m.engine.y) > deg_to_rad(80) and minf(m.spin.x, m.spin.y) > 0.9, "SB2 up: engines at %.0f degrees, pushing" % rad_to_deg(m.engine.x))
	m = run({"throttle": Vector3(0, -1, 0)}, 2.0); ok(maxf(m.engine.x, m.engine.y) < -deg_to_rad(80) and minf(m.spin.x, m.spin.y) > 0.9, "SB2 down: engines at %.0f degrees" % rad_to_deg(m.engine.x))
	m = run({"throttle": Vector3(0, 0, -1)}, 2.0); ok(absf(m.engine.x) < 0.1 and maxf(m.spin.x, m.spin.y) < -0.9, "SB2 back: engines level, turning backwards")
	m = run({"throttle": Vector3(0, 0, 0.6), "yaw_rate": 0.8}, 2.0); ok(m.spin.y > m.spin.x + 0.3, "SB3 turning left: the right engine pushes %.2f, the left %.2f" % [m.spin.y, m.spin.x])
	m = run({"yaw_rate": 0.8}, 2.0); ok(m.spin.y > 0.2 and m.spin.x < -0.2, "SB3 on the spot: %.2f and %.2f" % [m.spin.y, m.spin.x])
	m = run({"yaw_rate": 0.8}, 2.0); var left: float = m.tail; m = run({"yaw_rate": -0.8}, 2.0); ok(left > 0.25 and m.tail < -0.25, "SB4 the tail lies into the turn: %.0f and %.0f degrees" % [rad_to_deg(left), rad_to_deg(m.tail)])
	m = Moves.new(); m.fault = fault; var lo := 9.0; var hi := -9.0; var most := 0.0
	for i in 480: m.step(1.0 / 60.0, world()); if i > 60: lo = minf(lo, m.tail); hi = maxf(hi, m.tail)
	ok(hi - lo > 0.04 and hi - lo < 0.2, "SB4 at rest the tail sways %.1f degrees in all" % rad_to_deg(hi - lo)); lo = 9.0; hi = -9.0
	m.step(1.0 / 60.0, world({"wag": true}))
	for i in 60: m.step(1.0 / 60.0, world()); lo = minf(lo, m.tail); hi = maxf(hi, m.tail)
	ok(hi - lo > 0.35, "SB4 it wags when it greets her: %.0f degrees" % rad_to_deg(hi - lo))
	m = Moves.new(); m.fault = fault
	for i in 600: m.step(1.0 / 60.0, world({"yaw_rate": 2.0 * signf(sin(i * 0.05)), "gap": Vector2(0.8 * signf(sin(i * 0.05)), 0), "throttle": Vector3(-signf(sin(i * 0.05)), 0, 1)})); most = maxf(most, absf(m.tail))
	ok(most <= Moves.TAIL_MOST + 1e-6, "SB4 thrown from side to side the tail stays within its rams' reach (%.0f of %.0f degrees)" % [rad_to_deg(most), rad_to_deg(Moves.TAIL_MOST)])
	m = Moves.new(); m.fault = fault; var quick := 0.0; var was: float = m.engine.x; var far := 0.0
	for i in 120: m.step(1.0 / 60.0, world({"throttle": Vector3(0, 1, 0), "yaw_rate": 0.7})); quick = maxf(quick, absf(m.engine.x - was) * 60.0); was = m.engine.x; far = maxf(far, m.tail)
	ok(quick <= Moves.TIPS + 0.01 and quick > 1.5, "SB5 an engine tips at most %.1f rad/s" % quick)
	var s = run({"throttle": Vector3(0, 0.7, 0.7), "yaw_rate": 0.5, "look": Vector2(-0.3, -0.4)}, 1.0, 30.0); var f = run({"throttle": Vector3(0, 0.7, 0.7), "yaw_rate": 0.5, "look": Vector2(-0.3, -0.4)}, 1.0, 120.0)
	ok(absf(s.tail - f.tail) < 0.05 and s.engine.distance_to(f.engine) < 0.05 and s.spin.distance_to(f.spin) < 0.05 and absf(s.lamp - f.lamp) < 0.03, "SB6 30 and 120 steps a second agree")
	_rams(); print("SHIP BODY ", fails, " failed"); quit(1 if fails > 0 else 0)

func _rams() -> void:
	if not FileAccess.file_exists("res://assets/vessel/small_sub_0.glb"): print("SKIP SB7: the model is not here (assets.lock.json, assets/vessel)"); return
	var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file("res://assets/vessel/small_sub_0.glb", st); var n: Node = d.generate_scene(st); var at := {}; var far := {}
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): at[String(mi.name)] = mi.position; far[String(mi.name)] = mi
	var a: Vector3 = at.ram_l; var b: Vector3 = at.rod_l; var j: Vector3 = at.tail; var way := (b - a).normalized(); var tube := 0.0; var rod := 0.0
	for i in far.ram_l.mesh.get_surface_count(): for v: Vector3 in far.ram_l.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: tube = maxf(tube, v.dot(way))
	for i in far.rod_l.mesh.get_surface_count(): for v: Vector3 in far.rod_l.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]: rod = maxf(rod, -v.dot(way))
	var short := INF; var long := 0.0
	for k in 41: var t := lerpf(-Moves.TAIL_MOST, Moves.TAIL_MOST, k / 40.0); var l := (j + Basis(Vector3.UP, -t) * (b - j)).distance_to(a); short = minf(short, l); long = maxf(long, l)
	ok(long < tube + rod - 0.01 and short > maxf(tube, rod) + 0.0, "SB7 the ram is %.0f to %.0f mm long; its cylinder %.0f, its rod %.0f" % [short * 1000.0, long * 1000.0, tube * 1000.0, rod * 1000.0]); n.free()

## Girl hold film 1.0.0 (26 Dec 2026): she reaches for a thing, holds it while it moves, and lets go; close enough to see her fingers.
##   THING=bar (a rail, both hands) | stick (two control sticks) | pull (a thin handle) | button (index finger) | a .glb whose grips stand in GRIPS=file.json (Atlas)
##   CAM=both (three quarters, waist up) | hand_l | hand_r (30 cm from the hand, goes with it) | at_l | at_r (still, 30 cm from the place she holds; CX CY CZ the camera, LX LY where it looks) | back (over her shoulder)    AT=1 s she reaches   OFF=5 s she lets go   MOVE=1 the thing sways
## Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl AO_MOVER_SHADE=0 THING=bar OUT=/tmp/g TO=7 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 -s res://tools/girl_hold_film.gd
extends "res://tools/girl_walk_film.gd"

var thing := Node3D.new(); var grips := []; var home := Vector3.ZERO; var did := 0
const SEEN := {"both": [Vector3(-1.25, 1.42, -1.35), Vector3(0, 1.02, -0.22), 34.0], "back": [Vector3(0.62, 1.75, 1.25), Vector3(0, 1.0, -0.30), 38.0], "side": [Vector3(-1.9, 1.1, -0.2), Vector3(0, 0.98, -0.15), 34.0]}

func _tube(a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var m := MeshInstance3D.new(); var y := CylinderMesh.new(); y.top_radius = r; y.bottom_radius = r; y.height = a.distance_to(b); y.radial_segments = 32; m.mesh = y
	var s := StandardMaterial3D.new(); s.albedo_color = c; s.roughness = 0.7; m.material_override = s; m.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5); thing.add_child(m)

func _initialize() -> void:
	super._initialize(); root.add_child(thing); var w := _env("THING", "bar"); var y := Color(0.85, 0.62, 0.12); var g := Color(0.35, 0.40, 0.44)
	home = Vector3(0, BASE + 0.95, 8 - 0.40)
	if w == "bar":
		_tube(Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0), 0.0145, y)
		for x in [-0.4, 0.4]: _tube(Vector3(x, 0, 0), Vector3(x, -0.95, 0), 0.02, g)
		for s in [-1.0, 1.0]: grips.append({"hand": "l" if s < 0 else "r", "kind": "bar", "at": [0.19 * s, 0, 0], "axis": [-s, 0, 0], "palm": [0, -0.6, -0.8], "r": 0.0145, "length": 0.4})
	elif w == "stick":
		for s in [-1.0, 1.0]:
			var a := Vector3(-0.137 * s, 0.975, -0.172); var o := Vector3(0.20 * s, -0.02, -0.02); _tube(o - a * 0.0575, o + a * 0.0575, 0.0160, y); _tube(o - a * 0.12, o - a * 0.0575, 0.024, g); _tube(o + a * 0.057, o + a * 0.0635, 0.010, Color(0.9, 0.9, 0.86))
			grips.append({"hand": "l" if s < 0 else "r", "kind": "stick", "at": o, "axis": a, "palm": [-s, 0, 0], "r": 0.0165, "length": 0.115, "waves": [0.016, 0.016, 0.016, 0.016], "top": 0.064})
	elif w == "pull":
		home.y += 0.1; _tube(Vector3(0.12, -0.05, -0.04), Vector3(0.12, 0.05, -0.04), 0.007, y); grips.append({"hand": "r", "kind": "pull", "at": [0.12, 0, -0.04], "axis": [0, 1, 0], "palm": [-0.5, 0, -0.85], "r": 0.007, "length": 0.09})
	elif w == "button":
		home.y += 0.15; _tube(Vector3(0.12, 0, -0.06), Vector3(0.12, 0, -0.08), 0.011, y); _tube(Vector3(0.12, 0, -0.08), Vector3(0.12, 0, -0.10), 0.06, g); grips.append({"hand": "r", "kind": "button", "at": [0.12, 0, -0.06], "axis": [-1, 0, 0], "palm": [0, 0, -1], "r": 0.011})
	else:
		var d := GLTFDocument.new(); var st := GLTFState.new(); d.append_from_file(w, st); thing.add_child(d.generate_scene(st)); home = Vector3(0, BASE + 0.93, 8 - 0.42 - 0.168)
		for q in JSON.parse_string(FileAccess.get_file_as_string(_env("GRIPS", ""))).grips: q.on = thing.find_child(q.part, true, false); grips.append(q)
	thing.position = home

func _wrist(girl, s: String) -> float: var h: Transform3D = girl._pose("hand_" + s); return rad_to_deg(h.basis.y.angle_to(h.origin - girl._pose("lowerarm_" + s).origin))

func _input_at(_s: float): return Packet.new()

func _process(d: float) -> bool:
	if wait <= 0 and rig.mq.skin_body != null:
		var girl = rig.mq.skin_body; var on := t - float(_env("AT", "1"))
		if _env("MOVE", "1") == "1": var k := smoothstep(1.5, 2.2, on); thing.position = home + Vector3(0.05 * sin(on * 2.1), 0.04 * sin(on * 2.9), 0.03 * sin(on * 1.7)) * k; thing.rotation = Vector3(0.06 * sin(on * 2.3), 0.0, 0.07 * sin(on * 1.9)) * k
		if did == 0 and on >= 0.0: did = 1; for g in grips: girl.hold(String(g.hand).to_upper(), g, g.get("on", thing))
		if did == 1 and t >= float(_env("OFF", "5")): did = 2; girl.let_go("L"); girl.let_go("R")
		if frame % 12 == 0 and girl.hands != null: print("t %.2f " % t, girl.hands.miss, " wrist %.0f %.0f deg " % [_wrist(girl, "l"), _wrist(girl, "r")], girl.hands.now.L.get("way", "-"), " ", girl.hands.now.R.get("way", "-"))
	RenderingServer.render_loop_enabled = every < 4 or (wait > 0 and wait < 4) or (wait <= 0 and t > from_ - 0.3 and posmod(-frame, every) <= 3)      # stills: only the pictures round a saved one are drawn
	return super._process(d)

func _aim(_v: String, at: Vector3, _turn: float) -> void:
	var c := _env("CAM", "both"); var o := Vector3(0, BASE, 8); sun.rotation.y = 0.5 if c == "back" else 3.6
	if c.begins_with("hand") and rig.mq.skin_body != null:
		var girl = rig.mq.skin_body; var h: Transform3D = girl.skel.global_transform * girl._pose("hand_" + c.right(1)); var p := h * Vector3(0, 0.075, -0.01); var s := -1.0 if c.ends_with("l") else 1.0
		cam.look_at_from_position(p + Vector3(float(_env("CX", "0.16")) * s, float(_env("CY", "0.10")), float(_env("CZ", "-0.30"))), p, Vector3.UP); wr.set_fov(34.0)
	elif c.begins_with("at") and not grips.is_empty():      # still, at the place she holds: the hand comes in, closes, lets go and leaves
		var g: Dictionary = grips[0]
		for x in grips: if x.hand == c.right(1): g = x
		var p: Vector3 = thing.global_transform * (g.at if g.at is Vector3 else Vector3(g.at[0], g.at[1], g.at[2])); var s := -1.0 if c.ends_with("l") else 1.0
		cam.look_at_from_position(p + Vector3(float(_env("CX", "0.16")) * s, float(_env("CY", "0.10")), float(_env("CZ", "-0.30"))), p + Vector3(float(_env("LX", "0")) * s, float(_env("LY", "0")), 0), Vector3.UP); wr.set_fov(float(_env("FOV", "34")))
	else: var q: Array = SEEN.get(c, SEEN.both); cam.look_at_from_position(o + q[0], o + q[1], Vector3.UP); wr.set_fov(q[2])
	wr.apply(cam.global_position.y)

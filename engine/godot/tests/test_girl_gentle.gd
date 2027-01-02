## At a light stick her arms swim too (29 Dec 2026; Gary, 28 Dec: "Why is the girl gliding"): under a stick of 0.35 she went on at up to 1.2 m/s with her arms laid back and only her feet moving, as if carried.
##   Q1 at 0.15, 0.25 and 0.35 of the stick she strokes: four strokes or more in 16 s, the gentler the slower, her hands' way 40 cm a second or more
##   Q2 she goes as fast as the stick asks, within 10 %
##   Q3 letting herself sink (the stick at rest, down held lightly) she does not stroke
##   Q4 (2 Jan 2027, "fingers straight as pegs") in all that swimming no finger is ever straight, and the thumb bends in its last joint (core/m04_body/hand_rig.gd ARCH); -- --fault=paddle must fail
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_gentle.gd      planted fault: AO_GIRL_GENTLE=0 (Q1 must fail)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
var bad := 0; var t := 0.0; var water := Water.new(); var girls := []
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	for s: float in [0.15, 0.25, 0.35, 0.0]: var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(girls.size() * 20.0, -6.0, 0), true); girls.append({"rig": g, "stick": s, "turns": 0.0, "from": 0.0, "v": 0.0, "n": 0, "way": 0.0, "was": {}, "most": 0.0, "pip": 180.0, "thumb": 180.0}); if "--fault=paddle" in OS.get_cmdline_user_args(): g.brig.fingers.fault = "paddle"

func _physics_process(dt: float) -> bool:
	for q: Dictionary in girls:
		var g: ActorRig = q.rig; var k = Packet.new(); k.move = Vector2(0, q.stick if t > 4.0 else 0.0); k.descend_amount = 0.2 if q.stick == 0.0 and t > 4.0 else 0.0; g.tick(dt, k, water, t); g.draw(1.0)
		for s in g.brig.fingers.dbg: if t > 2.0: q.pip = minf(q.pip, (g.brig.fingers.dbg[s].pip as Array).min()); q.thumb = minf(q.thumb, g.brig.fingers.dbg[s].thumb_a.z)
		if t < 8.0 or g.pose.is_empty(): q.from = g.brig._as_n + g.brig._as_u; continue
		q.turns = g.brig._as_n + g.brig._as_u - q.from; q.most = maxf(q.most, g.brig._as_w); q.v += g.body.motor.swimmer.get_speed(); q.n += 1; var back: Transform3D = (g.pose.chestMat as Transform3D).affine_inverse()
		for s in ["_l", "_r"]: var p: Vector3 = back * (g.pose.skel["hand" + s] as Transform3D).origin; q.way += p.distance_to(q.was.get(s, p)) * 0.5; q.was[s] = p
	t += dt
	if t < 24.0: return false
	for q: Dictionary in girls:
		var v: float = q.v / q.n; var ask: float = q.stick * float(q.rig.body.motor.swimmer.config.cruise_speed)
		if q.stick == 0.0: _say(q.most == 0.0, "Q3 letting herself sink she does not stroke: %.2f (0)" % q.most); continue
		_say(q.turns >= 4.0 and q.way / q.n * 60.0 >= 0.40, "Q1 at %.2f of the stick: %.1f strokes in 16 s (4), her hands go %d cm a second (40)" % [q.stick, q.turns, roundi(q.way / q.n * 6000.0)])
		_say(absf(v / ask - 1.0) <= 0.10, "Q2 at %.2f of the stick: %.2f m/s, asked %.2f" % [q.stick, v, ask])
	var pip := INF; var th := INF
	for q: Dictionary in girls: pip = minf(pip, q.pip); th = minf(th, q.thumb)
	_say(pip >= 16.0 and th >= 9.0, "Q4 no finger straight: the least a middle joint bends %.0f deg (16), the thumb's last joint %.0f (9)" % [pip, th])
	_say(girls[0].turns < girls[2].turns, "Q1 the gentler the slower: %.1f strokes at 0.15, %.1f at 0.35" % [girls[0].turns, girls[2].turns])
	print("GENTLE ", "ok" if bad == 0 else "%d failed" % bad); quit(1 if bad > 0 else 0); return true

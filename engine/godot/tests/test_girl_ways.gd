## Her hands swim her in every direction (28 Dec 2026, Gary on the film of her working hands: "Right direction. But also for all 6dof swimming too"): back, left, right, up and down, each held for ten seconds in open water.
##   Y1 what her hands do can be read off her speed: over the strokes it goes up and down by at least 15 % and at most 75 %, and over whole strokes it stays within 10 % of what the player asks for
##   Y2 while a hand presses, its wrist goes against her way (seen from her chest) at 0.30 m/s or more on average, and its palm looks that way too (0.45 or more of it; 1 = square)
##   Y3 no hand is limp: her fingers open and close by at least 0.30 between the press and the way back, each finger at its own time
##   Y4 no hand jerks: at most 30 mm out of line in a tick once she is on her way
##   Y5 her two hands keep no common time: they are never each other's mirror (their wrists differ by at least 1.2 cm on average, seen from her middle line)
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_ways.gd      planted fault: AO_GIRL_WAYS=0 (one stroke for every way, main of 27 Dec): Y1 and Y2 must fail
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
const WAYS := [["back", Vector2(0, -1), 0.0, 0.0, Vector3(0, 0, 1)], ["left", Vector2(-1, 0), 0.0, 0.0, Vector3(-1, 0, 0)], ["right", Vector2(1, 0), 0.0, 0.0, Vector3(1, 0, 0)], ["up", Vector2.ZERO, 1.0, 0.0, Vector3(0, 1, 0)], ["down", Vector2.ZERO, 0.0, 1.0, Vector3(0, -1, 0)]]
const FROM := 5.0; const TO := 12.0
var girls: Array[Dictionary] = []; var water := Water.new(); var t := 0.0; var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	for i in WAYS.size():
		var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(i * 60.0, -60, 0), true); girls.append({"rig": g, "way": WAYS[i], "v": [], "apart": 0.0, "n": 0, "L": _hand(), "R": _hand()})
func _hand() -> Dictionary: return {"at": [], "press": 0.0, "go": 0.0, "face": 0.0, "open": Vector2(INF, -INF), "jerk": 0.0, "own": 0.0}

func _physics_process(dt: float) -> bool:
	for q in girls:
		var g: ActorRig = q.rig; var w: Array = q.way; var k = Packet.new()
		if t > 2.0: k.move = w[1]; k.ascend = w[2] > 0.0; k.descend = w[3] > 0.0; k.descend_amount = w[3]
		g.tick(dt, k, water, t); g.draw(1.0)
		if t < FROM: continue
		var s = g.body.motor.swimmer; var skel: Dictionary = g.pose.skel; var way: Vector3 = w[4]; var chest: Transform3D = skel.spine_03; var x := {}
		q.v.append((s.vel as Vector3).length()); q.n += 1
		for sd: String in ["L", "R"]:
			var h: Dictionary = q[sd]; var hx: Transform3D = skel["hand_" + sd.to_lower()]; var from: Vector3 = hx.origin - chest.origin; var p: float = g.brig.hand_water.press.get(sd, 0.0)
			x[sd] = (chest.basis.inverse() * from) * Vector3(-1.0 if sd == "L" else 1.0, 1, 1); h.at = (h.at + [from]).slice(-3)
			if h.at.size() == 3: h.jerk = maxf(h.jerk, (h.at[2] - 2.0 * h.at[1] + h.at[0]).length() * 1000.0)
			if h.at.size() >= 2 and p > 0.5: h.press += 1.0; h.go += (h.at[-1] - h.at[-2]).dot(-way) / dt; h.face += (-hx.basis.z.normalized()).dot(-way)
			var open: float = g.brig.fingers.spread[sd]; h.open = Vector2(minf(h.open.x, open), maxf(h.open.y, open))
			var a: Array = g.brig.fingers.dbg.get(sd, {}).get("mcp", []); if a.size() >= 4: h.own = maxf(h.own, absf(a[0] - a[3]))
		q.apart += (x.L as Vector3).distance_to(x.R)
	t += dt
	if t < TO: return false
	for q in girls:
		var n: String = q.way[0]; var lo: float = q.v.min(); var hi: float = q.v.max(); var mean: float = q.v.reduce(func(a, b): return a + b, 0.0) / q.v.size(); var ask: float = q.rig.body.motor.swimmer.config.cruise_speed; var L: Dictionary = q.L; var R: Dictionary = q.R
		var go := minf(L.go / maxf(1.0, L.press), R.go / maxf(1.0, R.press)); var face := minf(L.face / maxf(1.0, L.press), R.face / maxf(1.0, R.press)); var open := minf(L.open.y - L.open.x, R.open.y - R.open.x); var jerk := maxf(L.jerk, R.jerk)
		_say((hi - lo) / mean >= 0.15 and (hi - lo) / mean <= 0.75 and absf(mean / ask - 1.0) <= 0.10, "Y1 %s: %.2f to %.2f m/s over her strokes, %.2f on the whole, asked %.2f" % [n, lo, hi, mean, ask])
		_say(minf(L.press, R.press) > 0.0 and go >= 0.30 and face >= 0.45, "Y2 %s: pressing, a wrist goes %.2f m/s against her way (0.30) and the palm looks %.2f that way (0.45)" % [n, go, face])
		_say(open >= 0.30 and minf(L.own, R.own) >= 4.0, "Y3 %s: fingers open and close by %.2f (0.30), first and last finger up to %d deg apart (4)" % [n, open, roundi(minf(L.own, R.own))])
		_say(jerk <= 30.0, "Y4 %s: hands at most %d mm out of line in a tick (30)" % [n, roundi(jerk)])
		_say(q.apart / q.n >= 0.012, "Y5 %s: her wrists differ by %.1f cm from each other's mirror (1.2)" % [n, q.apart / q.n * 100.0])
	print("girl ways: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true

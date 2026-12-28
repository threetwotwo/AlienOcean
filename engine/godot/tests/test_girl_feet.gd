## Her feet work too, and her whole body swims as one motion (28 Dec 2026, Gary: "Feet can use same treatment. See where feet can add little fast kicks/ scully", "One coeherent motion from top to toe"): ahead, back, left, up, a long curve
## and hanging still, each for eight seconds in open water.
##   F1 no foot is carried along: against her hips each foot goes 0.70 m/s or more on average as she swims, 0.28 or more as she hangs still; in no second does a foot stay within 2 cm
##   F2 one foot, then the other: while her small kicks are on, one foot goes up as the other goes down in at least 60 of 100 pictures (measured on her feet as drawn, along the way they kick)
##   F3 hands and feet take turns: the small kicks are at least twice as large while her hands come back as while they press
##   F4 one wave: in those kicks the shin follows the thigh, and the sole the shin, each by at least one picture and at most 0.15 s
##   F5 her trunk passes it on: between her chest and her hips it bends to and fro by at least 22 degrees, 10 as she hangs still
##   F6 nothing knocks and nothing crosses: a foot is at most 30 mm out of line in a tick against her hips, her ankles stay 6 cm apart or more
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_feet.gd      planted fault: AO_GIRL_FEET_WORK=0 (legs that only know the big kick, main of 28 Dec 08:01Z): F1 to F5 must fail
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
const WAYS := [["ahead", Vector2(0, 1), false, 0.0], ["back", Vector2(0, -1), false, 0.0], ["left", Vector2(-1, 0), false, 0.0], ["up", Vector2.ZERO, true, 0.0], ["curve", Vector2(0, 1), false, 0.6], ["hanging still", Vector2.ZERO, false, 0.0]]
const FROM := 5.0; const TO := 13.0
var girls: Array[Dictionary] = []; var water := Water.new(); var t := 0.0; var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	for i in WAYS.size():
		var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(i * 60.0, -60, 0), true); girls.append({"rig": g, "way": WAYS[i], "L": [], "R": [], "amp": [], "press": [], "bend": [], "gap": INF})

## a direction seen from her hips, as an angle in the plane her legs swing in, deg: + ahead
static func _swing(d: Vector3) -> float: return rad_to_deg(atan2(-d.z, -d.y))

func _physics_process(dt: float) -> bool:
	for q in girls:
		var g: ActorRig = q.rig; var w: Array = q.way; var k = Packet.new()
		if t > 2.0: k.move = w[1]; k.ascend = w[2]; k.cam_yaw = w[3] * (t - 2.0)
		g.tick(dt, k, water, t); g.draw(1.0)
		if t < FROM: continue
		var skel: Dictionary = g.pose.skel; var pel: Transform3D = skel.pelvis; var own := pel.basis.orthonormalized().inverse(); var chest := own * (skel.spine_03 as Transform3D).basis.orthonormalized()
		q.bend.append(rad_to_deg(Vector2(chest.y.z, chest.y.x).length()) if chest.y.z < 0.0 else -rad_to_deg(Vector2(chest.y.z, chest.y.x).length())); q.amp.append(g.brig.foot_water.amp); q.press.append(maxf(g.brig.hand_water.press.get("L", 0.0), g.brig.hand_water.press.get("R", 0.0)))
		for sd: String in ["L", "R"]:
			var a := sd.to_lower(); var th: Vector3 = (skel["thigh_" + a] as Transform3D).origin; var kn: Vector3 = (skel["calf_" + a] as Transform3D).origin; var an: Vector3 = (skel["foot_" + a] as Transform3D).origin; var toe: Vector3 = (skel["ball_" + a] as Transform3D).origin
			q[sd].append([own * (an - pel.origin), _swing(own * (kn - th)), _swing(own * (an - kn)), _swing(own * (toe - an))])
		q.gap = minf(q.gap, (q.R[-1][0] - q.L[-1][0]).x)
	t += dt
	if t < TO: return false
	for q in girls: _judge(q)
	print("girl feet: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true

## by how many pictures b's swinging follows a's (both ways of one leg's joints, only where the small kicks are on); -99: they do not go together
func _after(q: Dictionary, a: int, b: int) -> int:
	var best := -99; var most := 0.35
	for lag in range(-6, 13):
		var ab := 0.0; var aa := 0.0; var bb := 0.0
		for sd in ["L", "R"]:
			var p: Array = q[sd]
			for i in range(8, p.size() - 14):
				if q.amp[i] < 0.5: continue
				var x: float = p[i + 1][a] - p[i - 1][a]; var y: float = p[i + lag + 1][b] - p[i + lag - 1][b]; ab += x * y; aa += x * x; bb += y * y
		var c := ab / sqrt(maxf(1e-9, aa * bb)); if c > most: most = c; best = lag
	return best

func _judge(q: Dictionary) -> void:
	var n: String = q.way[0]; var still := n == "hanging still"; var go := INF; var least := INF; var knock := 0.0
	for sd in ["L", "R"]:
		var p: Array = q[sd]; var way := 0.0
		for i in range(2, p.size()): way += (p[i][0] as Vector3).distance_to(p[i - 1][0]); knock = maxf(knock, ((p[i][0] as Vector3) - 2.0 * (p[i - 1][0] as Vector3) + (p[i - 2][0] as Vector3)).length() * 1000.0)
		go = minf(go, way * 60.0 / p.size())
		for i in range(0, p.size() - 60, 15):
			var box := AABB(p[i][0], Vector3.ZERO); for j in range(i, i + 60): box = box.expand(p[j][0])
			least = minf(least, box.size.length())
	_say(go >= (0.28 if still else 0.70) and least >= 0.02, "F1 %s: a foot goes %.2f m/s against her hips (%.2f), in its calmest second it moves %.1f cm (2)" % [n, go, 0.28 if still else 0.70, least * 100.0])
	var on := 0; var turns := 0; var by := Vector2.ZERO; var many := Vector2.ZERO
	for i in range(1, q.amp.size()):
		if q.amp[i] > 0.4: on += 1; turns += int((q.L[i][0].z - q.L[i - 1][0].z) * (q.R[i][0].z - q.R[i - 1][0].z) < 0.0)
		if q.press[i] > 0.5: by.x += q.amp[i]; many.x += 1.0
		elif q.press[i] < 0.1: by.y += q.amp[i]; many.y += 1.0
	_say(on >= (30 if still else 90) and turns >= 0.6 * on, "F2 %s: small kicks on in %d of %d pictures, her feet go opposite ways in %d of 100 of them (60)" % [n, on, q.amp.size(), roundi(100.0 * turns / maxi(1, on))])
	if not still:
		by /= Vector2(maxf(1.0, many.x), maxf(1.0, many.y)); _say(by.y >= 2.0 * by.x and by.y > 0.2, "F3 %s: small kicks %.2f large while her hands press, %.2f while they come back (twice)" % [n, by.x, by.y])
		var shin := _after(q, 1, 2); var sole := _after(q, 2, 3); _say(shin >= 1 and sole >= 1 and shin <= 9 and sole <= 9, "F4 %s: the shin follows the thigh by %d pictures, the sole the shin by %d (1 to 9)" % [n, shin, sole])
	var bend: float = q.bend.max() - q.bend.min(); _say(bend >= (10.0 if still else 22.0), "F5 %s: her trunk bends to and fro by %.1f deg (%.0f)" % [n, bend, 10.0 if still else 22.0])
	_say(knock <= 30.0 and q.gap >= 0.06, "F6 %s: a foot at most %d mm out of line in a tick (30), her ankles %.1f cm apart or more (6)" % [n, roundi(knock), q.gap * 100.0])

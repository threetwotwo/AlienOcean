## Her torso and hips join her arms and legs (28 Dec 2026, Gary on her feet: "Looks better. Also what about the torso and especially hips that connect things together"): ahead, back, left, up, a long curve
## and hanging still, each for eight seconds in open water.
##   H1 her shoulders and her hips are no plank: seen from the front the line of her hips tips against the line of her shoulders by 12 degrees or more, to and fro
##   H2 they turn against each other about her length: 20 degrees or more, to and fro (a swimmer has 30)
##   H3 the hips lead: the hip of the leg that goes ahead goes ahead with it, never later than the leg (by at most one picture, and at most 0.25 s before it)
##   H4 no two strokes on the same side: swimming ahead her feet swing out to one side after one big kick, to the other after the next, by 4 cm or more; hanging still her hips go from side to side by 1.5 cm or more
##   H5 her head keeps its look: swimming ahead, up or hanging still it never tips aside by more than 7 degrees
##   H6 nothing stretches, nothing knocks: her legs, arms and neck keep their length to half a millimetre; her hips and her chest are at most 6 mm out of line in a tick
##   H7 her legs sit in her hips: a hip joint never slides more than 6 mm up or down in them (going backwards it slid 3.5 cm)
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_hips.gd      planted fault: AO_GIRL_HIPS=0 (hips that only bend fore and aft, main of 28 Dec 09:26Z): H1, H2, H4 and H7 must fail
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
const WAYS := [["ahead", Vector2(0, 1), false, 0.0], ["back", Vector2(0, -1), false, 0.0], ["left", Vector2(-1, 0), false, 0.0], ["up", Vector2.ZERO, true, 0.0], ["curve", Vector2(0, 1), false, 0.6], ["hanging still", Vector2.ZERO, false, 0.0]]
const FROM := 5.0; const TO := 13.0
const CHAIN := [["spine_03", "neck_lower"], ["neck_lower", "neck_upper"], ["pelvis", "thigh_l"], ["pelvis", "thigh_r"], ["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"], ["upperarm_l", "lowerarm_l"], ["upperarm_r", "lowerarm_r"]]
var girls: Array[Dictionary] = []; var water := Water.new(); var t := 0.0; var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	for i in WAYS.size():
		var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(i * 60.0, -60, 0), true); girls.append({"rig": g, "way": WAYS[i], "tip": [], "turn": [], "lift": [], "head": [], "feet": [], "half": [], "hip": [], "chest": [], "len": {}, "off": 0.0, "slip": 0.0})

func _physics_process(dt: float) -> bool:
	for q in girls:
		var g: ActorRig = q.rig; var w: Array = q.way; var k = Packet.new()
		if t > 2.0: k.move = w[1]; k.ascend = w[2]; k.cam_yaw = w[3] * (t - 2.0)
		g.tick(dt, k, water, t); g.draw(1.0)
		if t < FROM: continue
		var s: Dictionary = g.pose.skel; var P: Transform3D = s.pelvis; var C: Transform3D = s.spine_03; var c := C.basis.orthonormalized().inverse(); var x := c * ((s.thigh_r as Transform3D).origin - (s.thigh_l as Transform3D).origin).normalized()
		q.tip.append(rad_to_deg(asin(x.y))); q.turn.append(rad_to_deg(asin(-x.z)))
		var own := Basis(((s.upperarm_r as Transform3D).origin - (s.upperarm_l as Transform3D).origin + (s.thigh_r as Transform3D).origin - (s.thigh_l as Transform3D).origin).normalized(), (C.origin - P.origin).normalized(), Vector3.ZERO); own.z = own.x.cross(own.y).normalized(); own.x = own.y.cross(own.z)
		var lift := func(a: String) -> float: var d := own.transposed() * ((s["calf_" + a] as Transform3D).origin - (s["thigh_" + a] as Transform3D).origin); return rad_to_deg(atan2(-d.z, maxf(0.05, -d.y)))
		q.slip = maxf(q.slip, absf((P.basis.orthonormalized().transposed() * ((s.thigh_r as Transform3D).origin - P.origin)).y) * 100.0)
		q.lift.append(lift.call("r") - lift.call("l")); q.head.append(absf(rad_to_deg(asin(clampf((s.head as Transform3D).basis.orthonormalized().x.y, -1.0, 1.0)))))
		var mid := (C.origin + P.origin) * 0.5; var level := Vector3(own.x.x, 0.0, own.x.z).normalized(); q.feet.append((((s.foot_l as Transform3D).origin + (s.foot_r as Transform3D).origin) * 0.5 - mid).dot(level) * 100.0); q.half.append(float(g.brig._as_n % 2) + g.brig._as_u)
		q.hip.append(P.origin - g.body.motor.swimmer.pos); q.chest.append(C.origin - g.body.motor.swimmer.pos)
		for b: Array in CHAIN:
			var l: float = (s[b[0]] as Transform3D).origin.distance_to((s[b[1]] as Transform3D).origin); q.len[b] = q.len.get(b, l); q.off = maxf(q.off, absf(l - q.len[b]) * 1000.0)
	t += dt
	if t < TO: return false
	for q in girls: _judge(q)
	print("girl hips: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true

static func _reach(a: Array) -> float: return a.max() - a.min()
static func _knock(a: Array) -> float:
	var most := 0.0
	for i in range(2, a.size()): most = maxf(most, ((a[i] as Vector3) - 2.0 * (a[i - 1] as Vector3) + (a[i - 2] as Vector3)).length() * 1000.0)
	return most

func _judge(q: Dictionary) -> void:
	var n: String = q.way[0]; var still := n == "hanging still"
	_say(_reach(q.tip) >= 12.0, "H1 %s: her hips tip against her shoulders by %.1f deg, to and fro (12)" % [n, _reach(q.tip)])
	_say(_reach(q.turn) >= 20.0, "H2 %s: her hips turn against her shoulders by %.1f deg, to and fro (20)" % [n, _reach(q.turn)])
	if not still:
		var best := -99; var most := 0.3
		for lag in range(-18, 13):
			var ab := 0.0; var aa := 0.0; var bb := 0.0
			for i in range(19, q.turn.size() - 14): var x: float = q.lift[i + 1] - q.lift[i - 1]; var y: float = q.turn[i + lag + 1] - q.turn[i + lag - 1]; ab += x * y; aa += x * x; bb += y * y
			var c := ab / sqrt(maxf(1e-9, aa * bb)); if c > most: most = c; best = lag
		_say(best >= -15 and best <= 1, "H3 %s: her hip goes with its leg, %d pictures before it (0 to 15), %d of 100 together" % [n, -best, roundi(most * 100.0)])
	if n == "ahead":
		var by := [0.0, 0.0]; var many := [0, 0]
		for i in q.feet.size(): var u := fposmod(q.half[i], 1.0); if u > 0.15 and u < 0.45: var s := int(q.half[i]); by[s] += q.feet[i]; many[s] += 1
		var gap: float = absf(by[0] / maxi(1, many[0]) - by[1] / maxi(1, many[1])); _say(gap >= 4.0, "H4 %s: after one big kick her feet swing %.1f cm further to a side than after the next (4)" % [n, gap])
	if still:
		var side: Array = q.hip.map(func(v: Vector3) -> float: return v.x * 100.0); _say(_reach(side) >= 1.5, "H4 %s: her hips go from side to side by %.1f cm (1.5)" % [n, _reach(side)])
	if n in ["ahead", "up", "hanging still"]: _say(q.head.max() <= 7.0, "H5 %s: her head tips aside by %.1f deg at most (7)" % [n, q.head.max()])
	_say(q.slip <= 0.6, "H7 %s: a leg slides %.1f cm at most up or down in her hips (0.6)" % [n, q.slip])
	_say(q.off <= 0.5 and _knock(q.hip) <= 6.0 and _knock(q.chest) <= 6.0, "H6 %s: legs, arms and neck keep their length to %.2f mm (0.5), her hips are at most %.1f mm out of line in a tick, her chest %.1f (6)" % [n, q.off, _knock(q.hip), _knock(q.chest)])

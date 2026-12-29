## Her breath, her senses and her small life at rest (28 Dec 2026, Gary: "Make sure breathing sync with every motion that she does. Her breath calms when she's idle. Heavier when doing more work.",
## "we added sense organs and brain in her. Check and refine", "Add life to her"). No picture is drawn; ten girls at once, a minute of the game.
##   L1 her breath is on her strokes: ahead and up every stroke, back and aside every second one, begins at the same place of a breath (9 of 10 together)
##   L2 calm at rest, heavier with work: 10 to 16 breaths a minute hanging still, 24 to 36 swimming, deeper by half after a sprint, and back under 19 a minute twelve seconds after it
##   L3 it is never the same breath twice: at rest their lengths differ by 4 of 100 or more
##   L4 she sees: a fish that comes up beside her is looked at within three seconds, with her eyes and with her head (within 25 degrees of it), and her head follows it
##   L5 she hears: a loud thing behind her shoulder turns her head by 25 degrees or more within two seconds, and she catches her breath
##   L6 at rest she lives: in fifty seconds five small moments or more, four kinds or more, never one twice running, in the water and on land; swimming, none
##   L7 she gives it up at once: setting off in the middle of one, it is gone in half a second
##   L8 nothing stretches, nothing knocks: her arms keep their length to half a millimetre, her hands are at most 9 mm out of line in a tick, her elbows bend no more than a person's (145 degrees), her wrists 75
##   L9 her breath is seen in her outline: at rest her shoulders rise by 25 mm or more against her hips with every breath, her breastbone by 15, and her elbows open (Gary: "I am not seeing the torso/chest/belly/shoulder? Move with breath")
##   L10 her small kicks have a job (Gary: "the girl should slowly sink and then that's when the little kicks fire"): at rest she sinks by 10 to 35 cm, no handful begins before she has sunk 2 cm, each brings her
##      up again, and after half a minute she is within 20 cm of where she was. On the ground none of it
##   L11 a proper scull at rest (Gary, 28 Dec: "The fingers can be as lively as before but the hands must not remain at the same level always. Alternating between the side and slightly in front of her, a proper scully"; the
##      day's film before it was too busy: "scully less, a bit calmer. also maybe lower the arms a bit"): with about every breath a hand sweeps between her side and before her, 14 cm or more out and in and 18 to and fro, rising and
##      dipping by 6 to 18 cm, at 10 to 28 cm a second; one hand goes out while the other comes in; its palm lies on the water and never turns up; the fingers open and close. Her breath is no bigger than 50 mm at her shoulders
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_life.gd      planted faults: AO_GIRL_BREATH=0 (L1, L4, L6 must fail), AO_GIRL_MOMENTS=0 (L6), AO_GIRL_SINKS=0 (L10), AO_GIRL_CALM=0 (L11)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
## a fish that is there from second 8 on and swims slowly round her from her right to her left
class Fish extends Node3D:
	var at := Vector3.INF
	func observe_subject(_eye: Vector3, _look: Vector3) -> Dictionary: return {"pos": at, "radius": 0.12, "id": "a", "name": "a test fish", "calm": 1.0} if at.is_finite() else {}
class Reef extends Node3D:
	var at := Vector3.INF; var eye := Vector3.ZERO
	func sights_move() -> void: pass
	func sights() -> Array: return [{"id": "coral_a", "kind": "coral", "label": "coral", "pos": at, "r": 0.5, "want": 0.8}] if at.is_finite() else []
## SHARD=1..4: only that part of the girls (four at once take a third of the time)
const ALL := ["ahead", "up", "back", "aside", "sprint", "still", "land", "fish", "ear", "off", "reef"]
const END := 60.0
static var WAYS: Array = ALL.filter(func(n: String) -> bool: return OS.get_environment("SHARD") == "" or n in PARTS[int(OS.get_environment("SHARD")) - 1])
const PARTS := [["ahead", "up", "off"], ["back", "aside", "fish", "ear"], ["still", "sprint"], ["land", "reef"]]
var girls := {}; var fish := Fish.new(); var near_fish := Fish.new(); var reef := Reef.new(); var water := Water.new(); var t := 0.0; var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	Engine.physics_ticks_per_second = 60; root.add_child(fish); fish.add_to_group("observe_subjects")
	root.add_child(near_fish); near_fish.add_to_group("observe_subjects"); root.add_child(reef); reef.add_to_group("her_sights")
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(20, 1, 20); cs.shape = bx; b.add_child(cs); b.position = Vector3(360, 3.9, 0); root.add_child(b)
	for i in WAYS.size():
		var g := ActorRig.new(); root.add_child(g); var land: bool = WAYS[i] == "land"; g.spawn(Vector3(ALL.find(WAYS[i]) * 60.0, 4.45 if land else -60.0, 0), not land)
		girls[WAYS[i]] = {"rig": g, "u": -1.0, "at": [], "cyc": [], "deep": [], "moments": [], "calm": [], "was": "", "len": {}, "off": 0.0, "knock": 0.0, "hands": {}, "elbow": 0.0, "wrist": 0.0, "head": [], "miss": [], "caught": 0.0, "gone": -1.0, "set": -1.0, "busy": 0, "line": [], "high": [], "kick": [], "sag": [], "saw": -1.0}
		if WAYS[i] == "off": g.brig.moments.only = "hand"
		if WAYS[i] in ["fish", "ear", "reef"]: g.senses = load("res://adapters/godot/brain_senses.gd").new(); g.senses.tree = self

func _physics_process(dt: float) -> bool:
	for n: String in girls:
		var q: Dictionary = girls[n]; var g: ActorRig = q.rig; var k = Packet.new(); var r = g.brig; var on := t > 3.0 and t < 40.0
		if (n in ["fish", "ear", "off", "reef"] and t > 24.0): continue
		match n:
			"ahead": if on: k.move = Vector2(0, 1)
			"up": if on: k.move = Vector2(0, 1); k.cam_pitch = 0.6
			"back": if on: k.move = Vector2(0, -1)
			"aside": if on: k.move = Vector2(1, 0)
			"sprint": if on: k.move = Vector2(0, 1); k.thrust = 1.0 if t > 20.0 else 0.0; r.jets_push = false
			"fish": var a := lerpf(1.0, -1.0, clampf((t - 12.0) / 10.0, 0.0, 1.0)); fish.at = g.eye_point() + Vector3(sin(a) * 2.6, -0.2, -cos(a) * 2.6) if t > 8.0 else Vector3.INF
			"reef":      # beside the clownfish in the garden: a coral in the middle of the picture, the fish an arm away a little lower
				var e := g.eye_point() if t < 1.0 else reef.eye; reef.eye = e; reef.at = e + Vector3(-0.15, -0.30, -3.2); near_fish.at = e + Vector3(0.10 + 0.12 * sin(t * 1.7), -0.60, -1.25)
				if g.senses.camera == null: g.senses.camera = Camera3D.new(); root.add_child(g.senses.camera); g.senses.camera.position = e + Vector3(0, 0.4, 2.5)
			"ear": if absf(t - 9.0) < dt * 0.6: g.hear("ship", g.eye_point() + Vector3(-3.0, 0.0, 0.8), 0.95)
			"off": if q.set < 0.0 and t > 8.0 and r.moments.kind != "" and r.moments.x > 1.2 and not r.moments.arms.is_empty(): q.set = t
		if n == "off" and q.set > 0.0: k.move = Vector2(0, 1)
		if n in ["fish", "ear", "reef"]: r.moments.on = false
		g.tick(dt, k, water, t)
		var bo: Dictionary = r.brain_out; var s: Dictionary = g.pose.skel; q.cyc.append(float(bo.breathCycle) + float(bo.breathPhase)); q.deep.append(r.lungs.x)
		# ---- her strokes: where in a breath her hands begin to press
		var u := -1.0; var at := 0.0
		if r.ways.w > 0.5: u = r.ways.u; at = 0.02
		elif r._as_w > 0.5: u = r._as_u; at = 0.70
		if on and t > 8.0 and u >= 0.0 and q.u > -0.5 and q.u < at and u >= at and u - q.u < 0.3: q.at.append(float(bo.breathPhase))
		q.u = u if u < 0.6 or at > 0.3 else u - 1.0
		# ---- her small moments
		var m: String = r.moments.kind
		if m != q.was and m != "": q.moments.append(m)
		q.was = m; if m != "" and t > 5.0 and t < 40.0: q.busy += 1
		if q.set > 0.0 and q.gone < 0.0 and m == "": q.gone = t - q.set
		# ---- her look
		var hd := -(s.head as Transform3D).basis.orthonormalized().z; q.head.append(rad_to_deg(atan2(-hd.x, -hd.z)))
		if n == "fish" and t > 11.0 and t < 22.0: q.miss.append(Vector2(rad_to_deg(absf(wrapf(atan2(hd.x, -hd.z) - atan2(fish.at.x - g.eye_point().x, -(fish.at.z - g.eye_point().z)), -PI, PI))), 1.0 if str(bo.get("focusKind")) == "fauna" else 0.0))
		if n == "fish" and q.saw < 0.0 and t > 8.0 and str(bo.get("focusKind")) == "fauna": q.saw = t - 8.0
		if n == "reef" and t > 3.0: var w_ := str(bo.get("focusKind")); q.miss.append(w_); q.gone = q.gone + dt if w_ == "coral" else 0.0; q.set = maxf(q.set, q.gone)
		if n == "ear" and t > 9.0: q.caught = maxf(q.caught, float(bo.get("breathCatch", -1.0)))
		# ---- her outline, and her weight
		if n == "still" and t > 14.0:
			var pv: Transform3D = s.pelvis; var up := pv.basis.y.normalized(); var hip: Vector3 = ((s.thigh_l as Transform3D).origin + (s.thigh_r as Transform3D).origin) * 0.5; var sh: Vector3 = ((s.upperarm_l as Transform3D).origin + (s.upperarm_r as Transform3D).origin) * 0.5
			q.line.append([float(bo.breathPhase), (sh - hip).dot(up) * 1000.0, ((s.spine_03 as Transform3D) * Vector3(0, 0.032, -0.080) - hip).dot(up) * 1000.0, (s.lowerarm_l as Transform3D).origin.distance_to((s.lowerarm_r as Transform3D).origin) * 1000.0])
			if m == "" and r.moments.arms.is_empty():      # (a small moment has her hands)
				for sd: String in ["_l", "_r"]: var tw := Basis(Vector3.UP, g.body.motor.facing_yaw).inverse(); var fg: Array = r.hand_water.fingers.get(sd.right(1).to_upper(), [0, 0, 0]); q.calm.append([tw * ((s["hand" + sd] as Transform3D).origin - (s["upperarm" + sd] as Transform3D).origin), rad_to_deg(r.hand_water.bend[sd.right(1).to_upper()]), float(fg[2]), sd, t, (s["hand" + sd] as Transform3D).basis.z.normalized().y])
			q.high.append(g.body.motor.swimmer.pos.y); q.kick.append(r.foot_water._left > 0.0); q.sag.append(g.body.motor.swimmer.rest_sag)
		# ---- her arms
		if n in ["still", "land", "off"] and t > 3.0 and (q.set < 0.0 or t < q.set + 1.5):      # (after that her strokes have her arms)
			for sd in ["_l", "_r"]:
				var a: Vector3 = (s["upperarm" + sd] as Transform3D).origin; var e: Vector3 = (s["lowerarm" + sd] as Transform3D).origin; var w: Transform3D = s["hand" + sd]
				for p: Array in [[a, e, "a"], [e, w.origin, "b"]]: var l: float = p[0].distance_to(p[1]); q.len[p[2]] = q.len.get(p[2], l); q.off = maxf(q.off, absf(l - q.len[p[2]]) * 1000.0)
				q.elbow = maxf(q.elbow, rad_to_deg((e - a).angle_to(w.origin - e))); q.wrist = maxf(q.wrist, rad_to_deg((w.origin - e).angle_to(w.basis.y)))
				var h: Array = q.hands.get(sd, []); h.append(w.origin - g.body.motor.swimmer.pos); q.hands[sd] = h
				if h.size() > 3: h.pop_front(); q.knock = maxf(q.knock, ((h[2] as Vector3) - 2.0 * (h[1] as Vector3) + (h[0] as Vector3)).length() * 1000.0)
	t += dt
	if t < END: return false
	_judge(); print("girl life: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0); return true

func _a_minute(q: Dictionary, a: float, b: float) -> float: return (float(q.cyc[int(b * 60)]) - float(q.cyc[int(a * 60)])) * 60.0 / (b - a)
## how deep she breathes: the middle one of the depths of 6 s pieces (a sigh, once in half a minute, is not how she breathes)
func _depth(q: Dictionary, a: float, b: float) -> float:
	var d := []; for k in int((b - a) / 6.0): var p: Array = q.deep.slice(int((a + k * 6.0) * 60), int((a + k * 6.0 + 6.0) * 60)); d.append(p.max() - p.min())
	d.sort(); return d[d.size() / 2]

func _judge() -> void:
	var some := func(names: Array) -> Array: return names.filter(func(n: String) -> bool: return girls.has(n))
	for n: String in some.call(["ahead", "up", "back", "aside"]):
		var c := Vector2.ZERO; var many := 1.0 if n in ["ahead", "up"] else 2.0; var a: Array = girls[n].at
		for x: float in a: c += Vector2.from_angle(TAU * x * many)
		_say(a.size() >= 9 and c.length() / maxf(1.0, a.size()) >= 0.90, "L1 %s: %d strokes, their beginning keeps its place in a breath by %.2f (0.90; 1 = always)" % [n, a.size(), c.length() / maxf(1.0, a.size())])
	for n: String in some.call(["ahead", "sprint"]): var w := _a_minute(girls[n], 25.0, 40.0); _say(w >= 24.0 and w <= 36.0, "L2 %s: %.0f breaths a minute (24 to 36)" % [n, w])
	if girls.has("still"):
		var st: Dictionary = girls.still; var sp: Dictionary = girls.sprint; var calm := _a_minute(st, 20.0, 50.0)
		_say(calm >= 10.0 and calm <= 16.0, "L2 hanging still: %.0f breaths a minute (10 to 16)" % calm)
		_say(_depth(st, 14.0, 44.0) > 0.02 and _depth(sp, 26.0, 44.0) >= 1.5 * _depth(st, 14.0, 44.0), "L2 her breath after a sprint is %.2f times as deep as at rest (1.5)" % [_depth(sp, 26.0, 44.0) / maxf(0.01, _depth(st, 14.0, 44.0))])
		_say(_a_minute(sp, 52.0, 59.0) < 19.0, "L2 twelve seconds after the sprint: %.0f breaths a minute (under 19)" % _a_minute(sp, 52.0, 59.0))
		var turns := []; for i in range(1, st.cyc.size()): if floorf(st.cyc[i]) > floorf(st.cyc[i - 1]) and i > 600: turns.append(i / 60.0)
		var long := []; for i in range(1, turns.size()): long.append(turns[i] - turns[i - 1])
		_say(long.size() > 3 and long.max() / long.min() >= 1.04, "L3 at rest her breaths last %.1f to %.1f s: never the same (4 of 100 apart)" % [long.min() if long.size() else 0.0, long.max() if long.size() else 0.0])
	if girls.has("still"):
		var st: Dictionary = girls.still; var got := []
		for j in [1, 2, 3]:      # what goes with the breath, whatever else she does: the mean over many breaths, one twelfth of a breath at a time
			var sum := PackedFloat32Array(); sum.resize(12); var num := PackedFloat32Array(); num.resize(12); for l: Array in st.line: var b := int(float(l[0]) * 12.0) % 12; sum[b] += l[j]; num[b] += 1.0
			var lo := INF; var hi := -INF; for b in 12: lo = minf(lo, sum[b] / maxf(num[b], 1.0)); hi = maxf(hi, sum[b] / maxf(num[b], 1.0))
			got.append(hi - lo)
		_say(got[0] >= 25.0 and got[0] <= 50.0 and got[1] >= 15.0 and got[2] >= 10.0, "L9 with a breath at rest her shoulders rise %.0f mm against her hips (25 to 50), her breastbone %.0f (15), her elbows open by %.0f (10)" % got)
		var pair := {}
		for sd: String in ["_l", "_r"]:
			var c: Array = st.calm.filter(func(a: Array) -> bool: return a[3] == sd); var way := 0.0; var wr := 0.0; var fi := 0.0; var time := 0.0; var ends := 0; var last: float = (c[0][0] as Vector3).x; var dir := 1.0; var ax := [[], [], []]; var flat := INF; pair[sd] = {}
			for i in range(1, c.size()):
				var p: Vector3 = c[i][0]; pair[sd][c[i][4]] = p.x; for k in 3: ax[k].append(p[k] * 100.0)
				flat = minf(flat, c[i][5]); if float(c[i][4]) - float(c[i - 1][4]) > 0.03: last = p.x; continue
				way += p.distance_to(c[i - 1][0]) * 100.0; wr += absf(c[i][1] - c[i - 1][1]); fi += absf(c[i][2] - c[i - 1][2]); time += 1.0 / 60.0
				if (p.x - last) * dir > 0.0: last = p.x
				elif absf(p.x - last) > 0.03: dir = -dir; last = p.x; ends += 1
			var span := []; for k in 3: ax[k].sort(); span.append(ax[k][ax[k].size() * 19 / 20] - ax[k][ax[k].size() / 20])
			var a_breath := ends * 0.5 / time * 60.0 / _a_minute(st, 20.0, 50.0); var v := way / time
			_say(span[0] >= 14.0 and span[2] >= 18.0 and span[1] >= 6.0 and span[1] <= 18.0 and v >= 10.0 and v <= 28.0 and a_breath >= 0.6 and a_breath <= 1.6 and flat >= 0.5 and wr / time >= 6.0 and fi / time >= 0.15, "L11 her hand%s at rest sweeps %.0f cm out and in (14), %.0f to and fro (18), rising and dipping by %.0f (6 to 18), %.0f cm a second (10 to 28), %.1f sweeps a breath (0.6 to 1.6), its palm never less than %.2f down on the water (0.5), its wrist %.0f degrees a second (6), its fingers open and close by %.2f a second (0.15)" % [sd, span[0], span[2], span[1], v, a_breath, flat, wr / time, fi / time])
		var ml := 0.0; var mr := 0.0; var n := 0.0; var lr := 0.0; var ll := 0.0; var rr := 0.0
		for k in pair._l: if pair._r.has(k): ml += pair._l[k]; mr += pair._r[k]; n += 1.0
		for k in pair._l: if pair._r.has(k): var a: float = -(pair._l[k] - ml / n); var b: float = pair._r[k] - mr / n; lr += a * b; ll += a * a; rr += b * b
		_say(lr / sqrt(ll * rr) <= -0.3, "L11 one hand goes out while the other comes in: %.2f (-0.3; 1 = both together)" % (lr / sqrt(ll * rr)))
		var hi: float = st.high.max(); var lo: float = st.high.min(); var early := 0; var many := 0; var back := 0; var at := -1
		for i in range(1, st.kick.size()):
			if st.kick[i] and not st.kick[i - 1]: many += 1; early += 1 if float(st.sag[i]) < 0.02 else 0; at = i
			if at >= 0 and i - at < 240 and float(st.sag[i]) < 0.03 and not st.kick[i]: back += 1; at = -1
		var end: float = absf(float(st.high[-1]) - float(st.high[0]))
		_say(many >= 4 and early == 0 and back >= many - 1 and hi - lo >= 0.10 and hi - lo <= 0.35 and end < 0.20, "L10 at rest she sinks and rises by %.0f cm (10 to 35); %d handfuls of small kicks (4), %d before she had sunk (0), %d bring her up again; at the end %.0f cm from where she was (20)" % [(hi - lo) * 100.0, many, early, back, end * 100.0])
	if girls.has("fish"):
		var see: Array = girls.fish.miss; var on := 0; var near := 0
		for v: Vector2 in see: on += int(v.y); near += 1 if v.y > 0.0 and v.x < 25.0 else 0
		_say(girls.fish.saw >= 0.0 and girls.fish.saw <= 3.0 and on > see.size() / 2, "L4 the fish is seen %.1f s after it came (3) and looked at in %d of %d ticks (more than half)" % [girls.fish.saw, on, see.size()])
		_say(near >= on * 0.8 and on > 0, "L4 her head is with her eyes: within 25 degrees of it in %d of %d ticks (4 of 5)" % [near, on])
	if girls.has("reef"):
		var see: Array = girls.reef.miss; _say(girls.reef.set <= 8.0 and see.count("fauna") >= see.size() * 0.3, "L4 a coral in the middle of the picture and a fish an arm away: %.1f s on the coral at most (8), %d of %d ticks on the fish (3 of 10)" % [girls.reef.set, see.count("fauna"), see.size()])
	if girls.has("ear"):
		var ear: Array = girls.ear.head; var was: float = ear[int(8.9 * 60)]; var most := 0.0
		for i in range(int(9.0 * 60), int(11.0 * 60)): most = maxf(most, wrapf(float(ear[i]) - was, -180.0, 180.0))
		_say(most >= 25.0 and girls.ear.caught > 0.0, "L5 something loud on her left: her head turns %.0f degrees to it (25), and she %s" % [most, "catches her breath" if girls.ear.caught > 0.0 else "breathes on as before"])
	for n: String in some.call(["still", "land"]):
		var m: Array = girls[n].moments; var kinds := {}; var twice := false
		for i in m.size(): kinds[m[i]] = true; twice = twice or (i > 0 and m[i] == m[i - 1])
		_say(m.size() >= 5 and kinds.size() >= 4 and not twice, "L6 %s: %d small moments, %d kinds%s: %s" % [n, m.size(), kinds.size(), ", one twice running" if twice else "", ", ".join(m)])
	for n: String in some.call(["ahead", "up", "back", "aside", "sprint"]): _say(girls[n].busy == 0, "L6 %s: %d ticks of a small moment while she swims (0)" % [n, girls[n].busy])
	if girls.has("off"): _say(girls.off.gone > 0.0 and girls.off.gone <= 0.5, "L7 she sets off in the middle of one: it is gone after %.2f s (0.5)" % girls.off.gone)
	for n: String in some.call(["still", "land", "off"]):
		var q: Dictionary = girls[n]; _say(q.off <= 0.5 and q.knock <= 9.0 and q.elbow <= 145.0 and q.wrist <= 75.0, "L8 %s: her arms keep their length to %.2f mm (0.5), a hand is at most %.1f mm out of line in a tick (9), elbow %.0f (145), wrist %.0f degrees (75)" % [n, q.off, q.knock, q.elbow, q.wrist])

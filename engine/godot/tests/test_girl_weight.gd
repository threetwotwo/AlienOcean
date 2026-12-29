## Her swimming has weight (27 Dec 2026, Gary: "like a drone flying. Almost as if she's moving in zero gravity"): what is drawn drives her, and it can be seen in the player's picture.
##   G1 at half stick and at full stick her speed right after the pull and the kick is at least 1.25 times what it is at the ride's end      G2 and over whole strokes it stays within 8 % of what the player asks for
##   G3 swimming on straight she moves at least 14 cm to and fro in the player's picture, never more than 60      G4 the lens itself moves at least as calmly as before: at most 7 m/s2
##   G5 a climb is slower than the level and a dive faster, by 2 to 20 %      G6 stick let go: she glides on at least 1 m and slows without a jerk
##   G7 at rest on the sand she looks aside (57 deg to her left, 120 to her right) and swims off: she has to be set turning (at most 330 deg/s2), her hips stay within 25 cm of where they were across her new way
##      while she turns, and no picture shows a jerk (drawn hips at most 5 mm out of line in a tick, boots 25)
##   G8 it is her hands that turn her (Gary 27 Dec: "arms elbows hands and fingers need to move too. That's where some of the thrust is from"), there and hanging in open water (90 deg to her left, 60 to her right):
##      her outer hand sweeps at least 35 cm out and back past her, the inner one at least 10 cm in before her, both elbows bend at least 50 deg, both palms face their way within 60 deg on average while they sweep (out and back, in; on the way to the catch a hand goes edge on: until 29 Dec 2026 that way was counted too, it was short), in open water, the
##      fingers close for it, no more than a fifth of the turn is gained while her hands are still, and no hand jerks (30 mm out of line in a tick)
##   G9 her hands work (Gary 27 Dec: "Her hands and fingers also need to do something when sculling. Right now they are limp"): hanging in open water her palms lie down on the water and tilt to their way like a blade (at
##      least 0.45 of a palm's width between out and in), no wrist hangs, her fingers are long and open and close, by 0.30 and more; as she turns each wrist swings at least 30 deg, set back for the catch, firm while it presses (trailing at most 4 deg), bent through at the end
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_weight.gd      planted faults: AO_GIRL_WEIGHT=0 (she is carried, main of 26 Dec): G1 and G3 must fail; AO_GIRL_HEFT=0 (she turns
##      like a compass needle, main of 27 Dec): G7 must fail; AO_GIRL_SCULL=0 (she turns, her arms only trail): G8 must fail; AO_GIRL_HANDS_WORK=0 (her hands trail behind their wrists): G9 must fail
extends "res://tools/girl_swim_speed.gd"

var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _of(a: float, b: float) -> Array: return rows.filter(func(r): return r.t >= a and r.t < b)
static func _mean(a: Array, k: String) -> float: return a.reduce(func(s, r): return s + float(r[k]), 0.0) / maxf(1.0, a.size())
static func _ends(a: Array, k: String) -> Vector2: return a.reduce(func(s, r): return Vector2(minf(s.x, r[k]), maxf(s.y, r[k])), Vector2(INF, -INF))

func _done() -> void:
	for w: Array in [["half stick", 5.0, 11.0, 0.55], ["full stick", 18.0, 24.0, 1.0]]:
		var a := _of(w[1], w[2]); var on := a.filter(func(r): return r.u > 0.10 and r.u < 0.22); var off := a.filter(func(r): return r.u > 0.62 and r.u < 0.76); var g := _mean(on, "v") / maxf(0.01, _mean(off, "v"))
		_say(not on.is_empty() and not off.is_empty() and g >= 1.25, "G1 %s: after a push she is %.2f times as fast as at the ride's end (1.25)" % [w[0], g])
		var ask: float = w[3] * float(rig.body.motor.swimmer.config.cruise_speed); _say(absf(_mean(a, "v") / ask - 1.0) <= 0.08, "G2 %s: %.2f m/s, asked %.2f" % [w[0], _mean(a, "v"), ask])
		var e := _ends(a, "ahead"); _say(e.y - e.x >= 0.14 and e.y - e.x <= 0.60, "G3 %s: %d cm to and fro in the picture" % [w[0], roundi((e.y - e.x) * 100.0)])
	var acc := 0.0; var s := _of(5.0, 11.0) + _of(18.0, 24.0)
	for i in range(1, s.size() - 1): if s[i + 1].t - s[i - 1].t < 0.1: acc = maxf(acc, (s[i + 1].cam - 2.0 * s[i].cam + s[i - 1].cam).length() * Engine.physics_ticks_per_second ** 2)
	_say(acc <= 7.0, "G4 the lens is pushed %.1f m/s2 at most" % acc)
	var lv := _mean(_of(18.0, 24.0), "v"); var up := _mean(_of(32.5, 36.0), "v") / lv; var dn := _mean(_of(41.5, 45.0), "v") / lv
	_say(up <= 0.98 and up >= 0.80 and dn >= 1.02 and dn <= 1.20, "G5 climbing %.2f, diving %.2f of the level" % [up, dn])
	var o := _of(49.0, 53.0); var way: float = (o[-1].p as Vector3).distance_to(o[0].p); var brake := 0.0
	for i in range(1, o.size()): brake = maxf(brake, (o[i - 1].v - o[i].v) * Engine.physics_ticks_per_second)
	_say(way >= 1.0 and brake <= 6.0, "G6 let go she glides %.1f m, slowed by %.1f m/s2 at most" % [way, brake])
	rig.queue_free(); cam.queue_free()
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; b.add_child(cs); b.position = Vector3(0, -20.5, 0); root.add_child(b)
	for w: Array in [[57.0, -10.0, -18.0], [-120.0, 10.0, -18.0], [90.0, -20.0, -10.0], [-60.0, 20.0, -10.0]]:
		var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(w[1], w[2], 0), true); g.brig.moments.on = false      # (her small moments at rest take a hand now and then: here her hands' hold on the water is judged, tests/test_girl_life.gd judges those)
		turns.append({"rig": g, "deg": w[0], "open": w[2] > -15.0, "gain": Vector2.ZERO, "arms": {}, "was": {}, "work": {}, "jerk": {}, "acc": 0.0, "side": 0.0, "from": Vector3.INF, "rate": 0.0})
	ended = true; t = 0.0; wait = 6

## her turn from rest, both ways at once
const GO := 17.5      # s: by then she lies still, her hands on the sand
var turns: Array[Dictionary] = []; var ended := false
func _physics_process(dt: float) -> bool:
	if not ended: super(dt); return false
	if wait > 0: wait -= 1; return false
	for w in turns:
		var g: ActorRig = w.rig; var k = Packet.new(); var rest := t < GO; var aside := deg_to_rad(w.deg); var sand: bool = rest and not w.open
		k.cam_yaw = aside * clampf((t - 15.0) * 0.5, 0.0, 1.0); k.cam_pitch = -0.3 if sand else 0.0; k.descend_amount = 0.2 if sand else 0.0; k.move = Vector2.ZERO if rest else Vector2(0, 0.6)
		g.tick(dt, k, water, t); g.draw(1.0)
		var s = g.body.motor.swimmer; var skin = g.mq.skin_body; var hips := Vector3.ZERO
		for n in ["pelvis", "foot_l", "foot_r"]:
			var p: Vector3 = skin.skel.global_transform * (skin.skel.get_bone_global_pose(skin.idx[n]) as Transform3D).origin; var h: Array = w.was.get(n, [])
			if n == "pelvis": hips = p
			if h.size() == 2 and not rest: w.jerk[n] = maxf(w.jerk.get(n, 0.0), (p - 2.0 * h[1] + h[0]).length() * 1000.0)
			w.was[n] = [h[-1], p] if not h.is_empty() else [p]
		_arms(w, g, skin, s, rest, dt); _hands(w, g, skin, rest, dt)
		if rest: w.from = hips
		else:
			w.acc = maxf(w.acc, (absf(s.att_yaw_rate) - absf(w.rate)) / dt)
			if absf(angle_difference(s.att_yaw, aside)) > 0.15: w.side = maxf(w.side, absf((hips - (w.from as Vector3)).dot(Vector3(cos(aside), 0, -sin(aside)))))
		w.rate = s.att_yaw_rate
	t += dt
	if t < GO + 2.0: return false
	for w in turns:
		var left := absf(rad_to_deg(angle_difference(w.rig.body.motor.swimmer.att_yaw, deg_to_rad(w.deg)))); var boots := maxf(w.jerk.foot_l, w.jerk.foot_r)
		if not w.open: _say(left < 10.0 and rad_to_deg(w.acc) <= 330.0 and w.side <= 0.25 and w.jerk.pelvis <= 5.0 and boots <= 25.0, "G7 from rest, %d deg aside: set turning with %d deg/s2, hips %d cm aside, jerk of hips %d and boots %d mm a tick, %d deg left after 2 s" % [w.deg, rad_to_deg(w.acc), roundi(w.side * 100.0), roundi(w.jerk.pelvis), roundi(boots), left])
	for w in turns:
		var o: Dictionary = w.arms["R" if w.deg > 0.0 else "L"]; var i: Dictionary = w.arms["L" if w.deg > 0.0 else "R"]; var alone: float = w.gain.y / maxf(0.01, w.gain.x + w.gain.y); var bend := rad_to_deg(minf(o.bend, i.bend)); var jerk := maxf(o.jerk, i.jerk)
		var off := rad_to_deg(maxf(o.off / maxf(1.0, o.n), i.off / maxf(1.0, i.n))); var shut := maxf(o.apart.y - o.apart.x, i.apart.y - i.apart.x)
		_say(o.back >= 0.35 and i.come >= 0.10 and bend >= 50.0 and (off <= 60.0 or not w.open) and shut >= 0.10 and alone <= 0.20 and jerk <= 30.0, "G8 %s, %d deg aside: outer hand sweeps %d cm out and back, inner %d cm in, elbows bend %d deg, palms %d deg off their way, fingers close by %.2f, %d %% of the turn without her hands, jerk of hands %d mm" % ["open water" if w.open else "sand", w.deg, roundi(o.back * 100.0), roundi(i.come * 100.0), roundi(bend), roundi(off), shut, roundi(alone * 100.0), roundi(jerk)])
	for w in turns:
		if not w.open: continue
		var bl := INF; var dn := INF; var hang := -INF; var cl := 0.0; var fan := INF; var lead := INF; var firm := INF
		for sd in ["L", "R"]:
			var h: Dictionary = w.work[sd]; bl = minf(bl, h.out / maxf(1.0, h.on) - h.come / maxf(1.0, h.cn)); dn = minf(dn, h.down / maxf(1.0, h.n)); hang = maxf(hang, h.bend.y); cl = maxf(cl, h.curl / maxf(1.0, h.n)); fan = minf(fan, h.apart.y - h.apart.x); lead = minf(lead, h.turn.y - h.turn.x); firm = minf(firm, h.firm / maxf(1.0, h.fn))
		_say(bl >= 0.45 and dn >= 0.70 and hang <= 12.0 and cl <= 0.25 and fan >= 0.30 and lead >= 30.0 and firm >= -4.0, "G9 %d deg aside: holding herself in place each palm lies %.2f down on the water and tilts by %.2f between the way out and the way in, wrists hang %d deg at most, fingers bent %.2f and opening by %.2f; turning, her wrists swing %d deg from the catch to the flick and while they press trail by %d deg (4)" % [w.deg, dn, bl, roundi(hang), cl, fan, clampi(roundi(lead), 0, 180), roundi(-firm)])
	print("girl weight: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)
	return true

## her hands at work, on the drawn hand: hanging in open water from HANG on, and while the scull turns her
const HANG := 9.0
func _hands(w: Dictionary, g: ActorRig, skin, rest: bool, dt: float) -> void:
	if not w.open or t < HANG: return
	var cb := (g.pose.chestMat as Transform3D).basis.orthonormalized()
	for sd in ["L", "R"]:
		var sg := -1.0 if sd == "L" else 1.0; var at := func(n: String) -> Transform3D: return skin.skel.global_transform * (skin.skel.get_bone_global_pose(skin.idx[n + "_" + sd.to_lower()]) as Transform3D)
		var hx: Transform3D = (g.pose.skel as Dictionary)["hand_" + sd.to_lower()]; var wrist: Vector3 = (at.call("hand") as Transform3D).origin; var fd := (wrist - (at.call("lowerarm") as Transform3D).origin).normalized(); var palm := -hx.basis.z.normalized(); var out := cb.x * sg
		if not w.work.has(sd): w.work[sd] = {"x": NAN, "out": 0.0, "on": 0.0, "come": 0.0, "cn": 0.0, "down": 0.0, "n": 0.0, "bend": Vector2(INF, -INF), "turn": Vector2(INF, -INF), "curl": 0.0, "apart": Vector2(INF, -INF), "firm": 0.0, "fn": 0.0}
		var h: Dictionary = w.work[sd]; var x: float = (cb.inverse() * (wrist - (g.pose.chestPos as Vector3))).x * sg; var v: float = (x - h.x) / dt if not is_nan(h.x) else 0.0; h.x = x
		var bent := rad_to_deg(asin(clampf(-fd.dot(palm), -1.0, 1.0)))      # + toward the palm: the hand hangs from its wrist
		if rest:
			h.n += 1.0; h.down += -palm.y; h.bend = Vector2(minf(h.bend.x, bent), maxf(h.bend.y, bent)); h.curl += g.brig.fingers.curl[sd]; h.apart = Vector2(minf(h.apart.x, g.brig.fingers.spread[sd]), maxf(h.apart.y, g.brig.fingers.spread[sd]))
			if v > 0.06: h.out += palm.dot(out); h.on += 1.0
			elif v < -0.06: h.come += palm.dot(out); h.cn += 1.0
		elif g.brig.scull.on:
			h.turn = Vector2(minf(h.turn.x, bent), maxf(h.turn.y, bent))
			if g.brig.scull.u > 0.30 and g.brig.scull.u < 0.60: h.firm += bent; h.fn += 1.0

## what each hand does against her chest from the moment she sets off till she has turned half her way
func _arms(w: Dictionary, g: ActorRig, skin, s, rest: bool, dt: float) -> void:
	var cb := (g.pose.chestMat as Transform3D).basis.orthonormalized(); var busiest := 0.0; var gained: float = (absf(s.att_yaw_rate) - absf(w.rate)); var turning: bool = not rest and gained > 0.0 and s.att_yaw_rate * float(w.deg) > 0.0
	for sd in ["L", "R"]:
		var sg := -1.0 if sd == "L" else 1.0; var bone := func(n: String) -> Vector3: return skin.skel.global_transform * (skin.skel.get_bone_global_pose(skin.idx[n + "_" + sd.to_lower()]) as Transform3D).origin
		var sh: Vector3 = bone.call("upperarm"); var el: Vector3 = bone.call("lowerarm"); var hand: Vector3 = bone.call("hand"); var at := cb.inverse() * (hand - sh); at.x *= sg
		if not w.arms.has(sd): w.arms[sd] = {"at": at, "h": [hand, hand], "back": 0.0, "come": 0.0, "bend": 0.0, "off": 0.0, "n": 0.0, "apart": Vector2(INF, 0.0), "jerk": 0.0}
		var a: Dictionary = w.arms[sd]; var d: Vector3 = at - (a.at as Vector3); var v := d.length() / dt; busiest = maxf(busiest, v); a.at = at
		if not rest: a.jerk = maxf(a.jerk, (hand - 2.0 * (a.h[1] as Vector3) + (a.h[0] as Vector3)).length() * 1000.0)
		a.h = [a.h[1], hand]
		if turning:
			a.back += maxf(0.0, d.x) + maxf(0.0, -d.y) if at.x > 0.12 else 0.0; a.come += maxf(0.0, -d.x); a.bend = maxf(a.bend, (el - sh).angle_to(hand - el))
			var open: float = g.brig.fingers.spread[sd]; a.apart = Vector2(minf(a.apart.x, open), maxf(a.apart.y, open))
			var pd: Vector3 = d * Vector3(sg, 1.0, 1.0); var sweeps: bool = (d.x > 0.0 or d.y < -absf(d.x)) and at.x > 0.12 if (sg > 0.0) == (float(w.deg) > 0.0) else d.x < 0.0
			if v > 0.4 and sweeps and (not g.brig.scull.on or g.brig.scull.u < 0.66): a.n += 1.0; a.off += (-(cb.inverse() * ((g.pose.skel as Dictionary)["hand_" + sd.to_lower()] as Transform3D).basis.z)).angle_to(pd)
	if turning: w.gain += Vector2(gained, 0.0) if busiest > 0.25 else Vector2(0.0, gained)

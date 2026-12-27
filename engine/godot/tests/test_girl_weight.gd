## Her swimming has weight (27 Dec 2026, Gary: "like a drone flying. Almost as if she's moving in zero gravity"): what is drawn drives her, and it can be seen in the player's picture.
##   G1 at half stick and at full stick her speed right after the pull and the kick is at least 1.25 times what it is at the ride's end      G2 and over whole strokes it stays within 8 % of what the player asks for
##   G3 swimming on straight she moves at least 14 cm to and fro in the player's picture, never more than 60      G4 the lens itself moves at least as calmly as before: at most 7 m/s2
##   G5 a climb is slower than the level and a dive faster, by 2 to 20 %      G6 stick let go: she glides on at least 1 m and slows without a jerk
##   G7 at rest on the sand she looks aside (57 deg to her left, 120 to her right) and swims off: she has to be set turning (at most 330 deg/s2), her hips stay within 25 cm of where they were across her new way
##      while she turns, and no picture shows a jerk (drawn hips at most 5 mm out of line in a tick, boots 25)
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_weight.gd      planted faults: AO_GIRL_WEIGHT=0 (she is carried, main of 26 Dec): G1 and G3 must fail; AO_GIRL_HEFT=0 (she turns
##      like a compass needle, main of 27 Dec): G7 must fail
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
	for w: Array in [[57.0, -10.0], [-120.0, 10.0]]:
		var g := ActorRig.new(); root.add_child(g); g.spawn(Vector3(w[1], -18, 0), true); turns.append({"rig": g, "deg": w[0], "was": {}, "jerk": {}, "acc": 0.0, "side": 0.0, "from": Vector3.INF, "rate": 0.0})
	ended = true; t = 0.0; wait = 6

## her turn from rest, both ways at once
const GO := 17.5      # s: by then she lies still, her hands on the sand
var turns: Array[Dictionary] = []; var ended := false
func _physics_process(dt: float) -> bool:
	if not ended: super(dt); return false
	if wait > 0: wait -= 1; return false
	for w in turns:
		var g: ActorRig = w.rig; var k = Packet.new(); var rest := t < GO; var aside := deg_to_rad(w.deg)
		k.cam_yaw = aside * clampf((t - 15.0) * 0.5, 0.0, 1.0); k.cam_pitch = -0.3 if rest else 0.0; k.descend_amount = 0.2 if rest else 0.0; k.move = Vector2.ZERO if rest else Vector2(0, 0.6)
		g.tick(dt, k, water, t); g.draw(1.0)
		var s = g.body.motor.swimmer; var skin = g.mq.skin_body; var hips := Vector3.ZERO
		for n in ["pelvis", "foot_l", "foot_r"]:
			var p: Vector3 = skin.skel.global_transform * (skin.skel.get_bone_global_pose(skin.idx[n]) as Transform3D).origin; var h: Array = w.was.get(n, [])
			if n == "pelvis": hips = p
			if h.size() == 2 and not rest: w.jerk[n] = maxf(w.jerk.get(n, 0.0), (p - 2.0 * h[1] + h[0]).length() * 1000.0)
			w.was[n] = [h[-1], p] if not h.is_empty() else [p]
		if rest: w.from = hips
		else:
			w.acc = maxf(w.acc, (absf(s.att_yaw_rate) - absf(w.rate)) / dt)
			if absf(angle_difference(s.att_yaw, aside)) > 0.15: w.side = maxf(w.side, absf((hips - (w.from as Vector3)).dot(Vector3(cos(aside), 0, -sin(aside)))))
		w.rate = s.att_yaw_rate
	t += dt
	if t < GO + 2.0: return false
	for w in turns:
		var left := absf(rad_to_deg(angle_difference(w.rig.body.motor.swimmer.att_yaw, deg_to_rad(w.deg)))); var boots := maxf(w.jerk.foot_l, w.jerk.foot_r)
		_say(left < 10.0 and rad_to_deg(w.acc) <= 330.0 and w.side <= 0.25 and w.jerk.pelvis <= 5.0 and boots <= 25.0, "G7 from rest, %d deg aside: set turning with %d deg/s2, hips %d cm aside, jerk of hips %d and boots %d mm a tick, %d deg left after 2 s" % [w.deg, rad_to_deg(w.acc), roundi(w.side * 100.0), roundi(w.jerk.pelvis), roundi(boots), left])
	print("girl weight: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)
	return true

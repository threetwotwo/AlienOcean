## M39 companion flight against plans/companions/ATLAS.md P1 to P4, on plain made-up swims: no engine world, exact boxes as rock.
## Run: godot --headless --path . --script res://tests/test_companion_flight.gd [-- --fault through|jump|asleep|ship|forgets|straight|front|blind]     exit 0 = pass
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

## boxes and a floor: signed distance, as the WorldQuery contract gives it
class Rock:
	extends RefCounted
	var boxes: Array = []; var floor_y := -INF; var asked := 0; var wide := 0
	func nearest_surface(p: Vector3, r: float, _f = null) -> Dictionary:
		asked += 1; wide += int(r > 0.7)
		var best := {"dist": p.y - floor_y, "normal": Vector3.UP}
		for b: AABB in boxes:
			var c := b.get_center(); var h := b.size * 0.5; var q := (p - c).abs() - h; var o := q.max(Vector3.ZERO); var d := o.length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
			if d < best.dist:
				var s := (p - c).sign(); var n := o * s
				if o.length() < 1e-9: n = Vector3(s.x, 0, 0) if q.x >= q.y and q.x >= q.z else (Vector3(0, s.y, 0) if q.y >= q.z else Vector3(0, 0, s.z))
				best = {"dist": d, "normal": n.normalized()}
		best.point = p - best.normal * best.dist; return best if best.dist <= r else {}
	func ray(a: Vector3, b: Vector3) -> Dictionary:
		for x: AABB in boxes: if x.intersects_segment(a, b): return {"hit": true}
		return {}

## her swims: name -> [seconds, func(t) -> [pos, busy]]
func swims() -> Dictionary:
	return {
		"straight": [20.0, func(t): return [Vector3(0, -4, -1.2 * t), false]],
		"circles": [30.0, func(t): return [Vector3(3 * sin(t * 0.4), -4 + 0.6 * sin(t * 0.3), 3 * cos(t * 0.4)), false]],
		"sprint and stop": [20.0, func(t): var u := clampf(t - 4.0, 0, 6); return [Vector3(0, -4, -(u - sin(u * PI / 3.0) * 3.0 / PI) * 3.4), false]],
		"turns back": [24.0, func(t): return [Vector3(0.6 * sin(t * 0.52), -4, -6 * sin(t * 0.26)), false]],
		"films": [16.0, func(t): return [Vector3(0, -4, -1.2 * minf(t, 6.0)), t > 6.0]],
		"turns on the spot": [16.0, func(t): var u := 2.6 * clampf(fmod(t, 5.0) - 2.0, 0.0, 1.2); return [Vector3(0.75 * sin(u) + 0.0, -4, 0.75 * cos(u)), false, true]],      # her body turns, her middle swings at 2 m/s, her speed says nothing
		"passage": [22.0, func(t): return [Vector3(0, -4, 6 - 1.0 * t), false]]}

func run(k: String, hz: int, fault: String) -> Dictionary:
	var s: Array = swims()[k]; var f = Flight.new(); var dt := 1.0 / hz; var rock = null
	if k == "passage": rock = Rock.new(); rock.floor_y = -4.9; rock.boxes = [AABB(Vector3(-4, -6, -8), Vector3(3.3, 6, 9)), AABB(Vector3(0.7, -6, -8), Vector3(3.3, 6, 9))]      # 1.4 m wide, 9 m long
	var p0: Vector3 = s[1].call(0.0)[0]; var last := p0; var yaw := 0.0; var o := {"near": 0, "n": 0, "min": INF, "max": 0.0, "block": 0, "rock": INF, "acc": 0.0, "path": [], "front": 0}
	f.place(f.seat({"pos": p0, "yaw": 0.0}, 1.0)); var v0 := Vector3.ZERO; var cam = null
	for i in int(s[0] * hz):
		var a: Array = s[1].call(i * dt); var p: Vector3 = a[0]; var v := (p - last) / dt if i > 0 else Vector3.ZERO; last = p
		if Vector2(v.x, v.z).length() > 0.2: yaw = lerp_angle(yaw, atan2(-v.x, -v.z), 1.0 - exp(-dt * 3.0))
		var fw := Vector3(-sin(yaw), 0, -cos(yaw)); cam = p - fw * 2.6 + Vector3.UP * 0.7
		var her := {"pos": p, "vel": v, "yaw": yaw, "look": fw, "cam": cam, "busy": a[1]}
		if a.size() > 2: her.move = v if v.length() < 3.0 else Vector3.ZERO; her.vel = v * 0.1; her.yaw = 0.0; her.look = Vector3.FORWARD; her.cam = null; cam = p + Vector3(0, 0.7, 2.6)
		if fault == "asleep": her.erase("move")
		var there: Vector3 = f.pos
		if fault == "through": f.pos = p - fw * 0.9 + Vector3.UP * 0.25; f.vel = v
		else: f.step(dt, her, rock)
		if fault == "jump" and i == hz * 3: f.vel += Vector3(1.5, 0, 0)
		var d: float = f.pos.distance_to(p); var t := i * dt
		if t > 1.0:
			o.n += 1; o.near += int(d >= 0.6 and d <= 3.0); o.min = minf(o.min, d); o.max = maxf(o.max, d); o.acc = maxf(o.acc, (f.vel - v0).length() / dt)
			var ab: Vector3 = p - cam; var u := clampf((f.pos - cam).dot(ab) / ab.length_squared(), 0, 1); o.block += int(u > 0.05 and u < 0.95 and f.pos.distance_to(cam + ab * u) < 0.30)
			if a[1] and t > 8.5: o.front += int((f.pos - p).dot(fw) > 0.0)
			if rock != null: var n: Dictionary = rock.nearest_surface(f.pos, 9.0); if not n.is_empty(): o.rock = minf(o.rock, n.dist)
		v0 = f.vel
		if i % (hz / 10) == 0: o.path.append([f.pos, f.vel])
	return o

## how far p lies from where the 60 Hz one was within a tick of the slowest rate: a choice (which side) falls on a tick, up to 1/30 s apart
static func _off(p: Vector3, at: Array) -> float:
	var v: Vector3 = at[1] / 30.0; var u := clampf((p - at[0]).dot(v) / maxf(v.length_squared(), 1e-9), -1.0, 1.0); return p.distance_to(at[0] + v * u)

## She swims on for 12 s, then stops: how far aside he stands as her camera sees him (degrees), while she swims and 4 s after.
func cruise(hz: int, v: float, s: float, fault: String) -> Array:
	var f = Flight.new(); var dt := 1.0 / hz; var p := Vector3(0, -4, 0); var o := [90.0, 0.0]; f.place(f.seat({"pos": p, "yaw": 0.0}, s)); f.side = s
	for i in int(18 * hz):
		var go := i < 12 * hz; var vel := Vector3(0, 0, -v) if go else Vector3.ZERO; p += vel * dt; var cam := p + Vector3(0, 0.7, 2.6)
		if fault == "front": f.wide = 0.0
		f.step(dt, {"pos": p, "vel": vel, "yaw": 0.0, "look": Vector3.FORWARD, "cam": cam, "busy": false}); var d: Vector3 = f.pos - cam; var a := rad_to_deg(atan2(absf(d.x), -d.z))
		if i > 5 * hz and go: o[0] = minf(o[0], a)
		if i == 16 * hz: o[1] = a
	return o

## By night she swims straight on, a way runs beside her and bends off 50 degrees at 20 m; she follows it when she reaches the bend. -> [share of the time he is before her, his angle off the way ahead at the bend, m from her at most, m/s2, by day before her]
func leads(hz: int, v: float, fault: String, night := 1.0) -> Array:
	var f = Flight.new(); var dt := 1.0 / hz; var W := PackedVector3Array([Vector3(0.5, -4, 5), Vector3(0.5, -4, -20), Vector3(0.5, -4, -20) + Vector3(sin(0.87), 0, -cos(0.87)) * 25.0]); var p := Vector3(0, -4, 0); var s := 0.0; var o := [0.0, 0.0, 0.0, 0.0]; var n := 0; var yaw := 0.0; f.place(f.seat({"pos": p, "yaw": 0.0}, 1.0)); var v0 := Vector3.ZERO
	for i in int(34.0 / v * hz):
		s += v * dt; var q := Vector3(0, -4, -minf(s, 19.0)) if s < 19.0 else Vector3(0, -4, -19) + Vector3(sin(0.87), 0, -cos(0.87)) * (s - 19.0); var vel := (q - p) / dt; p = q; yaw = lerp_angle(yaw, atan2(-vel.x, -vel.z), 1.0 - exp(-dt * 3.0)); var fw := Vector3(-sin(yaw), 0, -cos(yaw))
		f.step(dt, {"pos": p, "vel": vel, "yaw": yaw, "look": fw, "cam": p - fw * 2.6 + Vector3.UP * 0.7, "busy": false, "night": 0.0 if fault == "blind" else night, "ways": [W]}); var d: Vector3 = f.pos - p
		if s > 5.0 * maxf(1.0, v): n += 1; o[0] += float(d.dot(fw) > 2.0); o[2] = maxf(o[2], d.length())
		if absf(s - 18.0) < v * dt: o[1] = f.pos.x      # she has not turned yet, he is round the bend already
		if i > 2: o[3] = maxf(o[3], (f.vel - v0).length() / dt)
		v0 = f.vel
	o[0] /= n; return o

## A ship: she swims past it as it waits, climbs in at 10 s, drives off (5.6 m/s, two bends), stops at 30 s, climbs out at 34 s and swims away. He never enters its ball, and while it drives he is before it.
func ship(hz: int, fault: String) -> Dictionary:
	var f = Flight.new(); var dt := 1.0 / hz; const R := 2.45; var c := Vector3(0, -6, -12); var y := 0.0; var spd := 0.0; var her := Vector3(1.0, -5.6, 0); var o := {"min": INF, "front": 0, "n": 0, "far": 0.0, "acc": 0.0, "her": INF}; var v0 := Vector3.ZERO
	f.place(f.seat({"pos": her, "yaw": 0.0}, 1.0))
	for i in int(44.0 * hz):
		var t := i * dt; var aboard := t >= 10.0 and t < 34.0; var c0 := c; var h0 := her
		if aboard: y += (0.7 if t > 16.0 and t < 18.0 else (-0.8 if t > 22.0 and t < 25.0 else 0.0)) * dt; spd = move_toward(spd, 5.6 if t > 13.0 and t < 30.0 else 0.0, 3.0 * dt); c += Vector3(-sin(y), 0, -cos(y)) * spd * dt; her = c + Vector3(0, -1.5, 0)
		elif t < 10.0: her = her.move_toward(c + Vector3(0, -1.5, 0), 1.2 * dt)
		else: her += Vector3(cos(y), 0.1, -sin(y)) * 1.0 * dt
		var fw := Vector3(-sin(y), 0, -cos(y)); var r := {"pos": c, "vel": (c - c0) / dt, "yaw": y, "look": fw, "busy": true, "hull": R} if aboard else {"pos": her, "vel": (her - h0) / dt, "yaw": 0.0 if t < 10.0 else y - PI / 2, "look": Vector3.FORWARD, "others": [{"pos": c, "vel": Vector3.ZERO, "r": R}]}
		if fault == "ship": r.erase("others"); if aboard: r = {"pos": her, "vel": (c - c0) / dt, "yaw": y, "look": fw}
		f.step(dt, r); var d: Vector3 = f.pos - c; o.min = minf(o.min, d.length()); o.acc = maxf(o.acc, (f.vel - v0).length() / dt); v0 = f.vel
		if not aboard: o.her = minf(o.her, f.pos.distance_to(her))
		if t > 15.0 and t < 33.0: o.n += 1; o.front += int(d.normalized().dot(fw) > 0.707); o.far = maxf(o.far, d.length())
	return o

## The ship comes to her by itself: she stands, it comes from behind on his side at 4 m/s, past her and close by, and slows to walking pace as it stops before her. `aside`: how far its line passes her
func comes(hz: int, aside: float, fault: String) -> Dictionary:
	var f = Flight.new(); var dt := 1.0 / hz; const R := 2.45; var her := Vector3(0, -4, 0); var c := Vector3(aside, -4.3, 26.0); var spd := 4.0; var o := {"min": INF, "her": INF, "acc": 0.0, "far": 0.0}; var v0 := Vector3.ZERO; f.place(f.seat({"pos": her, "yaw": 0.0}, signf(aside)))
	for i in 20 * hz:
		spd = move_toward(spd, 4.0 if c.z > 6.0 else (1.4 if c.z > -5.0 else 0.0), 2.0 * dt); c.z -= spd * dt
		var r := {"pos": her, "vel": Vector3.ZERO, "yaw": 0.0, "look": Vector3.FORWARD, "cam": her + Vector3(0, 0.5, 2.6), "others": [{"pos": c, "vel": Vector3(0, 0, -spd) if fault != "ship" else Vector3.ZERO, "r": R}]}
		if fault == "ship": r.erase("others")
		f.step(dt, r); o.min = minf(o.min, f.pos.distance_to(c)); o.her = minf(o.her, f.pos.distance_to(her)); o.acc = maxf(o.acc, (f.vel - v0).length() / dt); v0 = f.vel; o.far = f.pos.distance_to(her)
	return o

## Her real turns on the spot beside the clownfish: her middle swings at him at up to 2 m/s. He makes room in time, also when he hangs at work right where she comes round (at_work).
func turns(hz: int, fault: String, at_work := false) -> Array:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/atlas_her_turns.json")); var P: Array = D.her.map(func(q): return Vector3(q[0], q[1], q[2]))
	var f = Flight.new(); f.pos = Vector3(D.at[0], D.at[1], D.at[2])
	if at_work: f.pos = Vector3(-1.3, -4.9, 0.4); f.errand = f.pos
	var dt := 1.0 / hz; var yaw := 0.0; var mv := Vector3.ZERO; var last: Vector3 = P[1]; var least := INF; var acc := 0.0; var v0 := Vector3.ZERO; var n := hz / 10
	for i in range(1, P.size() - 2):
		for k in n:
			var p: Vector3 = P[i].cubic_interpolate(P[i + 1], P[i - 1], P[i + 2], float(k) / n); mv = mv.lerp((p - last) / dt, 1.0 - exp(-dt / 0.06)); last = p; var v := mv.limit_length(D.her[i][3])
			if Vector2(v.x, v.z).length() > 0.3: yaw = lerp_angle(yaw, atan2(-v.x, -v.z), 1.0 - exp(-dt * 3.0))
			var her := {"pos": p, "vel": v, "move": mv, "yaw": yaw, "look": Vector3(-sin(yaw), 0, -cos(yaw)), "cam": null}
			if fault == "asleep": her.move = Vector3.ZERO
			f.step(dt, her); least = minf(least, f.pos.distance_to(p)); acc = maxf(acc, (f.vel - v0).length() / dt); v0 = f.vel
	return [least, acc]

## She rests in a gap where he finds no place of his own and stands close to rock: how often he asks the world, and how wide, in the last 6 s of 10. -> [questions a tick, wide ones a tick, nearest rock]
func gap(fault: String) -> Array:
	var rock := Rock.new(); rock.floor_y = -4.5; rock.boxes = [AABB(Vector3(0.75, -5, -3), Vector3(3, 3, 6)), AABB(Vector3(-3.75, -5, -3), Vector3(3, 3, 6)), AABB(Vector3(-1, -5, -3.6), Vector3(2, 3, 2.6))]
	var her := {"pos": Vector3(0, -4, 0), "vel": Vector3.ZERO, "yaw": 0.0, "look": Vector3.FORWARD, "cam": Vector3(0, -3.5, 2.6), "busy": false}; var f = Flight.new(); f.place(Vector3(0, -3.6, 1.2)); var least := INF
	for i in 600:
		if i == 240: rock.asked = 0; rock.wide = 0
		if fault == "forgets": f.wall_at = null; f.free_of = Vector3.INF
		f.step(1.0 / 60.0, her, rock)
		if i >= 240: var a := rock.asked; var w := rock.wide; least = minf(least, rock.nearest_surface(f.pos, 9.0).dist); rock.asked = a; rock.wide = w
	return [rock.asked / 360.0, rock.wide / 360.0, least]

## She swims under a thick roof, up through a shaft in it and on over the roof, at v m/s. He was before her, past the shaft: between her and him is rock. -> [farthest from her, nearest to rock]
func shaft(hz: int, v: float, fault: String) -> Array:
	var rock := Rock.new(); rock.boxes = [AABB(Vector3(-9, -3.4, -6), Vector3(18, 1.6, 30)), AABB(Vector3(-9, -3.4, -40), Vector3(18, 1.6, 32.2)), AABB(Vector3(-9, -9, -40), Vector3(18, 3, 70))]      # the shaft: 1.8 m
	var f = Flight.new(); var way := [Vector3(0, -4.7, 6), Vector3(0, -4.7, -6.9), Vector3(0, -0.7, -6.9), Vector3(0, -0.7, -28)]; var p: Vector3 = way.pop_front(); var dt := 1.0 / hz; var yaw := 0.0; var o := [0.0, INF]
	f.place(f.seat({"pos": p, "yaw": 0.0}, 1.0) + Vector3.DOWN * 0.6)
	while not way.is_empty():
		var q := p.move_toward(way[0], v * dt); var u := (q - p) / dt; p = q
		if p.distance_to(way[0]) < 0.01: way.pop_front()
		if Vector2(u.x, u.z).length() > 0.2: yaw = lerp_angle(yaw, atan2(-u.x, -u.z), 1.0 - exp(-dt * 3.0))
		if fault == "straight": f.way_t = -9.0
		f.step(dt, {"pos": p, "vel": u, "yaw": yaw, "look": Vector3(-sin(yaw), 0, -cos(yaw)), "cam": null, "busy": false}, rock)
		o[0] = maxf(o[0], f.pos.distance_to(p)); o[1] = minf(o[1], rock.nearest_surface(f.pos, 9.0).get("dist", 9.0))
	return o

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	for hz in [30, 60, 120]:
		var w := turns(hz, fault); ok("P6 her real turns, %d a second" % hz, w[0] > 0.65 and w[1] < Flight.THRUST * 1.6, "%.2f m from her at least, %.1f m/s2" % w)
		w = turns(hz, fault, true); ok("P6 at work where she turns, %d a second" % hz, w[0] > 0.65 and w[1] < Flight.THRUST * 1.6, "%.2f m from her at least, %.1f m/s2" % w)
		var q := ship(hz, fault); ok("P5 a ship, %d a second: never in its ball, within 45 degrees of straight ahead as it drives" % hz, q.min > 2.45 + 0.30 and q.front > 0.95 * q.n and q.far < 6.5 and q.acc < Flight.SHIP_THRUST * 1.6 and q.her > 0.45, "closest %.2f m to its middle, in the driver's sight %.0f %%, farthest %.1f m, %.1f m/s2, her %.2f m" % [q.min, 100.0 * q.front / q.n, q.far, q.acc, q.her])
	for hz in [30, 60, 120]:
		for aside: float in [3.2, -3.2, 4.0]: var q := comes(hz, aside, fault); ok("P5 the ship comes by itself, %d a second, %.1f m past her: he makes room for it and stays with her" % [hz, aside], q.min > 2.45 + 0.25 and q.her > 0.45 and q.acc < Flight.THRUST * 1.6 and q.far < 3.0, "%.2f m from its middle at least, %.2f from her, %.1f m/s2" % [q.min, q.her, q.acc])
	for k in swims():
		var o := run(k, 60, fault); var share: float = float(o.near) / o.n
		ok("P1 beside her: " + k, share >= 0.9 and o.max < 4.5, "%.0f %% of the time, %.2f to %.2f m" % [share * 100, o.min, o.max])
		ok("P2 never before the camera: " + k, o.block == 0 and o.front == 0, "%d ticks, %d in front while she films" % [o.block, o.front])
		ok("P3 never touches: " + k, o.min > (0.70 if k == "turns on the spot" else 0.45) and o.rock > Flight.RADIUS - 0.01, "her %.2f m, rock %.2f m" % [o.min, o.rock])
		ok("P4 no jump in speed: " + k, o.acc < Flight.THRUST * 1.6, "%.1f m/s2" % o.acc)
		var worst := 0.0
		for hz in [30, 120]:
			var q := run(k, hz, fault)
			for i in mini(q.path.size(), o.path.size()): worst = maxf(worst, _off(q.path[i][0], o.path[i]))
		ok("P4 the same path at every rate: " + k, worst < 0.05, "%.3f m" % worst)
	for hz in [30, 60, 120]:
		for v in [0.8, 1.2, 2.0]: var q := shaft(hz, v, fault); ok("P9 rock between them: he comes round by the way she took, %d a second, %.1f m/s" % [hz, v], q[0] < 3.0 and q[1] > Flight.RADIUS - 0.01, "%.1f m from her at most, %.2f m from rock" % q)
	for hz in [30, 60, 120]:
		for v in [1.2, 3.0]: for s in [1.0, -1.0]: var q := cruise(hz, v, s, fault); ok("P10 she swims on: he keeps out at the edge of her picture, and is back by her shoulder when she stops, %d a second, %.1f m/s, side %d" % [hz, v, s], q[0] > 27.0 and q[1] < 20.0, "%.0f degrees aside, then %.0f" % q)
	for hz in [30, 60, 120]:
		for v in [1.2, 3.0]: var q := leads(hz, v, fault); ok("P11 by night he swims before her and turns where the way turns, %d a second, %.1f m/s" % [hz, v], q[0] > 0.95 and q[1] > 1.1 and q[2] < 5.0 and q[3] < Flight.THRUST * 1.8, "%.2f of the time, %.1f m round the bend before she turns, %.1f m from her at most, %.1f m/s2" % q)
	var c := gap(fault); ok("P7 close to rock he asks little, and only as wide as the nearest stone", c[0] < 4.0 and c[1] < 0.05 and c[2] > Flight.RADIUS - 0.01, "%.1f questions a tick, %.2f of them wide, rock %.2f m" % c)
	print("COMPANION FLIGHT ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))

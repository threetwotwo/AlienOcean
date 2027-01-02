## A new species in play: Atlas scans it, on made-up visits: open water, a fish between corals, one that drifts, one that flees, she swims off, no room at all. No engine world.
## Run: godot --headless --path . --script res://tests/test_atlas_meets.gd [-- --fault blind|stubborn|forgets]     exit 0 = pass
## faults: blind: he does not look for clear water; stubborn: he goes on though she has left; forgets: the scan is never written down
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
const Meets := preload("res://core/m39_companion/atlas_meets.gd")
const Find := preload("res://core/m39_companion/atlas_find.gd")
var bad := 0; var fault := ""
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

class Balls:      # rock and coral as balls
	var all := []
	func gap(p: Vector3) -> float:
		var g := INF
		for b in all: g = minf(g, p.distance_to(b[0]) - b[1])
		return g
	func nearest_surface(p: Vector3, r: float, _f = null) -> Dictionary:
		var best := {}; var g := r
		for b in all:
			var l: float = p.distance_to(b[0]) - b[1]
			if l < g: g = l; var n: Vector3 = (p - b[0]).normalized(); best = {"point": b[0] + n * b[1], "normal": n, "dist": l}
		return best
	func ray(a: Vector3, b: Vector3) -> Dictionary:
		for c in all: if Geometry3D.get_closest_point_to_segment(c[0], a, b).distance_to(c[0]) < c[1]: return {"at": a}
		return {}

const EYES := Vector3(0, -4, 0)
func visit(hz: int, balls: Array, drift: Vector3, flees: float, leaves: float, secs := 40.0, roll := 0.0, at := Vector3(0.5, -4.1, -2.6), from := Vector3.INF) -> Dictionary:
	var w := Balls.new(); w.all = balls; var none := Balls.new(); var f := Flight.new(); var m := Mind.new(); var k := Meets.new(); var dt := 1.0 / hz; var last := EYES; var o := {"events": [], "gap": INF, "fish": INF, "her": INF, "jump": 0.0, "turn": 0.0, "t": {}, "sight": INF, "busy_end": false, "show": Vector3.ZERO, "p": Vector3.ZERO}
	f.place(f.seat({"pos": EYES, "yaw": 0.0}, 1.0) if not from.is_finite() else from); var v0 := Vector3.ZERO; var b0: Basis = f.basis()
	for i in int(secs * hz):
		var t := i * dt; var p := EYES + Vector3(0, 0, 1) * 1.6 * maxf(0.0, t - leaves); var her := {"pos": p, "vel": (p - last) / dt, "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": p + Vector3(0, 0.7, 2.6), "busy": false}; last = p
		var fp := at + drift * minf(maxf(0.0, t - 3.0), 5.0) + Vector3(0, 0.02 * sin(t * 1.3), 0) + (Vector3(-2.5, 0, -1) * (t - flees) if t > flees else Vector3.ZERO)
		var fish := {"id": "a", "species": "snapper", "pos": fp, "head": Vector3(1, 0, 0.2).normalized(), "long": 0.24, "calm": 0.1 if t > flees and t < flees + 2.0 else 1.0}
		if absf(t - 3.0) < dt * 0.5: f.place(from if from.is_finite() else f.pos, f.yaw) if from.is_finite() else null; k.met("snapper", "a"); f.roll = roll; b0 = f.basis(); o.w0 = 0.0
		if fault == "stubborn" and k.busy(): her.vel = Vector3.ZERO; her.pos = EYES
		if fault == "forgets": k.known.clear()
		var on := k.step(dt, f, m, her, fish if fp.distance_to(EYES) < 9.0 else {}, none if fault == "blind" else w)
		if not on: m.step(dt, f, her, [], w); f.step(dt, her, w)
		for q in k.events.slice(o.events.size()): o.events.append(q[0]); o.t[q[0]] = t
		if on:
			o.gap = minf(o.gap, w.gap(f.pos)); if f.pos.distance_to(fp) < o.fish: o.fish = f.pos.distance_to(fp); o.when = [k.find.beat, snappedf(k.find.t, 0.1)]
			o.her = minf(o.her, f.pos.distance_to(p)); if k.find.beat == Find.SHOW: o.show = k.find.pos; o.cast = k.find.cast_at
			if k.find.beat == Find.SCAN: o.sight = minf(o.sight, Geometry3D.get_closest_point_to_segment(f.pos, p, fp).distance_to(f.pos))
			if absf(k.find.t - 2.0) < dt and k.find.beat == Find.SCAN: o.p = f.pos
		if t > 1.0: o.jump = maxf(o.jump, (f.vel - v0).length() / dt); var b: Basis = f.basis(); o.turn = maxf(o.turn, b.get_rotation_quaternion().angle_to(b0.get_rotation_quaternion()) / dt)
		if t > 1.0 and (k.busy() != o.busy_end or i == o.get("next", -1)):      # he takes over, he hands back: nothing may leap at the seam
			if k.busy() != o.busy_end: o.next = i + 1
			o.seam = maxf(o.get("seam", 0.0), absf(b0.get_rotation_quaternion().angle_to(f.basis().get_rotation_quaternion()) / dt - o.get("w0", 0.0))); o.ear = maxf(o.get("ear", 0.0), (m.blade[0] - o.get("e0", m.blade[0])).length()); o.tip = maxf(o.get("tip", 0.0), absf(m.bend[0] - o.get("p0", m.bend[0])))
		o.w0 = b0.get_rotation_quaternion().angle_to(f.basis().get_rotation_quaternion()) / dt; o.e0 = m.blade[0]; o.p0 = m.bend[0]
		v0 = f.vel; b0 = f.basis(); o.busy_end = on
	o.knows = k.known.has("snapper"); o.waits = k.waits.size(); o.arms = m.arms; o.home = f.pos.distance_to(f.seat({"pos": last, "yaw": 0.0}, f.side)); return o

func _init() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 1: fault = a[1]
	var o := visit(60, [], Vector3.ZERO, INF, INF)
	ok("M1 she films it, he scans it, knows it, shows it", o.events == ["began", "known", "shown"] and o.knows and o.waits == 0, str(o.events))
	ok("M2 he begins at once", o.t.get("began", 99.0) < 3.3, "%.1f s after her film" % (o.t.get("began", 99.0) - 3.0)); ok("M3 all of it", o.t.get("shown", 99.0) - 3.0 < 22.0, "%.1f s" % (o.t.get("shown", 99.0) - 3.0))
	ok("M4 never between her and the fish while he scans, never close to either", o.sight > 0.35 and o.fish > 0.5 and o.her > 0.8, "%.2f m off her line of sight, %.2f from the fish, %.2f from her" % [o.sight, o.fish, o.her])
	var c: Vector3 = o.get("cast", Vector3.ZERO) - EYES; var off := rad_to_deg(Vector2(c.x, c.z).angle_to(Vector2(0.5, -2.6))); ok("M5 the fish of light stands where she watches the animal, near, a little to the side", c.length() > 0.8 and c.length() < 1.8 and absf(off) < 50.0, "%.2f m, %.0f degrees to the side" % [c.length(), absf(off)])
	ok("M6 back to his place without a jolt, hands in", not o.busy_end and o.arms <= 0.0 and o.home < 0.7 and o.jump < 40.0 and o.turn < 15.0, "%.2f m from it, %.0f m/s2, %.1f rad/s at most" % [o.home, o.jump, o.turn])
	var tight := [[Vector3(1.5, -4.7, -3.1), 0.5], [Vector3(-0.4, -4.9, -2.9), 0.45], [Vector3(0.5, -4.2, -3.9), 0.55], [Vector3(1.75, -3.6, -1.2), 0.3], [Vector3(-1.3, -4.0, -1.6), 0.35]]
	o = visit(60, tight, Vector3.ZERO, INF, INF); ok("M7 between corals he finds a way and touches none", o.events == ["began", "known", "shown"] and o.gap > 0.33, "%s, %.2f m to the nearest coral" % [o.events, o.gap])
	var p60: Vector3 = o.p; o = visit(30, tight, Vector3.ZERO, INF, INF); ok("M8 the same at 30 a second", o.p.distance_to(p60) < 0.04, "%.0f mm apart in the middle of the scan" % (o.p.distance_to(p60) * 1000))
	o = visit(60, [], Vector3(0.10, 0, 0), INF, INF); ok("M9 a fish that drifts on: he goes along", o.events == ["began", "known", "shown"] and o.fish > 0.5, "%s, never nearer than %.2f m (beat, s: %s)" % [o.events, o.fish, o.when])
	o = visit(60, [], Vector3.ZERO, 6.5, INF); ok("M10 it flees in the middle: he lets it go and does not claim to know it", o.events == ["began", "broken: it fled"] and not o.knows and o.waits == 1 and o.home < 0.7, str(o.events))
	o = visit(60, [], Vector3.ZERO, INF, 6.0); ok("M11 she swims off: he leaves it and comes with her", o.events.size() == 2 and o.events[1] == "broken: she left" and o.t["broken: she left"] < 7.6 and o.home < 1.2, "%s, %.1f m from his place" % [o.events, o.home])
	o = visit(60, [], Vector3.ZERO, INF, 13.0); ok("M12 she swims off before the fish of light stands: she has not had it, it comes again", not o.knows and o.waits == 1, str(o.events))
	o = visit(60, [], Vector3.ZERO, INF, 16.5); ok("M12 she swims off once it stands: it counts", o.knows and o.waits == 0, str(o.events))
	var cage := []; for i in 14: cage.append([Vector3(0.5, -4.1, -2.6) + Vector3(sin(TAU * i / 14.0) * 0.8, 0.1, cos(TAU * i / 14.0) * 0.8), 0.25])
	o = visit(60, cage, Vector3.ZERO, INF, INF, 20.0); ok("M13 no room: he does not try, it waits", o.events == [] and o.waits == 1, str(o.events))
	for q in [[Vector3(-2.4, -5.2, 0.3), Vector3(1.1, -3.7, -0.2)], [Vector3(0.3, -4.2, 2.6), Vector3(0.2, -3.6, -1.2)], [Vector3(2.2, -4.6, -0.4), Vector3(-1.1, -3.6, 0.1)]]:
		o = visit(60, [], Vector3.ZERO, INF, INF, 40.0, 0.0, q[0], q[1]); ok("M15 she is between him and the fish: he goes round her", o.events.size() == 3 and o.her > 0.75, "%s, %.2f m from her at the nearest" % [o.events, o.her])
	var lean := visit(60, [], Vector3.ZERO, INF, INF, 40.0, 0.45); ok("M14 begun in the middle of a turn, leaning: no leap when he takes over or hands back", lean.events.size() == 3 and lean.seam < 3.0 and lean.ear < 5.0 and lean.tip < 6.0, "turn changes by %.1f rad/s in a step, ears by %.1f, tips by %.1f degrees" % [lean.seam, lean.ear, lean.tip])
	print("ATLAS MEETS ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(bad)

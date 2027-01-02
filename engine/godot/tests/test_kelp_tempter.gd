## Kelp tempter test 0.1.0 (2 Jan 2027): core/m35_lives/tempter.gd, no drawing. godot --headless --path . --script res://tests/test_kelp_tempter.gd
## T1 she follows at her usual pace: it meets her, looks, leads and ends in its garden, 1 to 5 m ahead all the way  T2 she stops: it waits in sight, then goes back  T3 she rushes at it: it gets away
## T4 gone for a minute: it waits at the parting again  T5 no jump, no spin  T6 the same each time
extends SceneTree
const Mind := preload("res://core/m35_lives/tempter.gd")
func _say(what: String, ok: bool) -> bool: print(("PASS " if ok else "FAIL ") + what); return ok
func _run(v: float, goals: Array, secs: float, m = null) -> Dictionary:
	if m == null: m = Mind.new(); m.setup(PackedVector3Array([Vector3(1.5, 0, 5.9), Vector3(3.6, 0, 6.9), Vector3(8, 0, 7.1), Vector3(13.4, -0.4, 7)]), Vector3(0, 0, 1))
	var her := Vector3(0, -0.9, 16); var k := 0; var o := {"m": m, "near": INF, "far": 0.0, "jump": 0.0, "spin": 0.0, "least": INF}
	for f in int(secs * 60):
		var go: Vector3 = goals[k] - her; if go.length() < 0.3 and k < goals.size() - 1: k += 1
		var step := go.limit_length(v / 60.0) if go.length() > 0.05 else Vector3.ZERO; her += step; var a: Vector3 = m.pos; var b: Vector3 = m.face; m.step(1.0 / 60.0, her, step.length() * 60.0)
		o.jump = maxf(o.jump, a.distance_to(m.pos) * 60.0); o.spin = maxf(o.spin, b.angle_to(m.face) * 60.0); var d: float = m.pos.distance_to(her); o.least = minf(o.least, d)
		if m.state == Mind.LEADS and m.state_t > 1.0: o.near = minf(o.near, d); o.far = maxf(o.far, d)
	return o
func _initialize() -> void:
	var way := [Vector3(0, -0.9, 8.8), Vector3(2.6, -0.9, 7.2), Vector3(12, -0.9, 7)]; var a := _run(2.0, way, 14.0); var did: Array = a.m.events.map(func(e): return e[1])
	var ok := _say("T1 %s, %.1f to %.1f m ahead" % [did, a.near, a.far], did == ["coming to meet you", "looking at you", "swimming ahead of you", "going round its garden"] and a.near > 1.0 and a.far < 5.0)
	var b := _run(2.0, [Vector3(0, -0.9, 9.5)], 6.0); var d: float = b.m.pos.distance_to(Vector3(0, -0.9, 9.5)); ok = _say("T2 she stops: it waits %.1f m off" % d, d < 7.5 and b.m.state == Mind.LEADS) and ok
	var c := _run(4.5, [Vector3(1, -0.2, 7.5)], 4.0); ok = _say("T3 a rush: never nearer than %.2f m" % c.least, c.least > 0.5) and ok
	for f in 3600: a.m.step(1.0 / 60.0, Vector3(0, 0, 40), 0.0)
	ok = _say("T4 a minute later: %s, %.2f m from the parting" % [Mind.DOING[a.m.state], a.m.pos.distance_to(Vector3(1.5, 0, 5.9))], a.m.state == Mind.WAITS and a.m.pos.distance_to(Vector3(1.5, 0, 5.9)) < 0.3) and ok
	ok = _say("T5 fastest %.2f m/s, quickest turn %.2f rad/s" % [maxf(a.jump, c.jump), maxf(a.spin, c.spin)], maxf(a.jump, c.jump) < 4.2 and maxf(a.spin, c.spin) < 4.0) and ok
	var e := _run(2.0, way, 14.0); ok = _say("T6 the same again", e.m.events == _run(2.0, way, 14.0).m.events) and ok
	print("KELP TEMPTER ", "ALL PASS" if ok else "FAIL"); quit(0 if ok else 1)

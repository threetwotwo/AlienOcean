## The shrimps' pair (core/m35_lives/duo.gd) by itself in a bowl that slants, S1 to S5 of sandboxes/grey_tree_homes/PASS.md. A few seconds. godot --headless --path . --script res://tests/test_tree_duo_alone.gd [-- --fault: nobody holds them to the wood's pace, must FAIL]
extends SceneTree
const Duo := preload("res://core/m35_lives/duo.gd")
const FAR := Vector3(0, 0, 99)
var bad := 0
func check(what: String, ok: bool, msg: String) -> void: bad += int(not ok); print("%s %s: %s" % ["PASS" if ok else "FAIL", what, msg])
static func h(x: float, z: float) -> float: return 0.30 * z + 0.9 * (x * x + z * z) + 0.003 * sin(38.0 * x) * cos(31.0 * z)
static func on(q: Vector3, _up := Vector3.UP) -> Dictionary: var e := 0.012; return {"p": Vector3(q.x, h(q.x, q.z), q.z), "n": Vector3(h(q.x - e, q.z) - h(q.x + e, q.z), 2 * e, h(q.x, q.z - e) - h(q.x, q.z + e)).normalized()}
func make(sd: int) -> RefCounted:
	var g = Duo.new(); g.ground = on; var at := func(x: float, z: float) -> Dictionary: var r := on(Vector3(x, 0, z)); return {"p": r.p, "up": r.n}
	g.setup({"table": at.call(0.0, 0.0), "door": at.call(0.02, 0.22), "deep": at.call(-0.02, -0.20)}, sd, {"pace": 0.08} if "--fault" in OS.get_cmdline_user_args() else {}); return g
func _initialize() -> void:
	for sd in [1, 2, 3, 4]: var dt: float = 1.0 / [30, 60, 120, 30][sd - 1]; alone(sd, dt); calm(sd, dt); rush(sd, dt)
	print("ALL PASS" if bad == 0 else "FAILED"); quit(int(bad > 0))
func alone(sd: int, dt: float) -> void:
	var g = make(sd); var S = Duo.State; var far := 0.0; var near := 9.0; var close := 0; var n := 0; var eats := 0; var fast := 0.0; var spin := 0.0; var off := 0.0; var tilt := 0.0; var was := [Vector3.ZERO, Vector3.ZERO]; var fw := [Vector3.ZERO, Vector3.ZERO]; var faces := []; var walk := 0
	for k in int(600 / dt):
		g.step(dt, FAR, 0.0); n += 1; var d: float = g.fish[0].pos.distance_to(g.fish[1].pos); near = minf(near, d); close += int(d < 0.25); eats += int(g.fish[0].state == S.EAT and g.fish[0].there)
		for i in 2:
			var f = g.fish[i]; far = maxf(far, f.pos.distance_to(g.table.p)); var r := on(f.pos); off = maxf(off, f.pos.distance_to(r.p)); tilt = maxf(tilt, f.up.angle_to(r.n)); walk += int(f.vel.length() > 0.005)
			if k > 0: fast = maxf(fast, f.pos.distance_to(was[i]) / dt); spin = maxf(spin, fw[i].angle_to(f.face) / dt)
			was[i] = f.pos; fw[i] = f.face
		if g.fish[1].state == S.GREET and g.fish[1].there and g.fish[1].t > 2.0 and g.fish[1].t - dt <= 2.0: var a = g.fish[1]; var b = g.fish[0]; faces.append(rad_to_deg(maxf(a.face.angle_to((b.pos - a.pos).normalized()), b.face.angle_to((a.pos - b.pos).normalized()))))
	var doors: int = g.events.filter(func(e): return e[2] == "door").size(); var greets: int = g.events.filter(func(e): return e[2] == "together").size()
	check("S1 seed %d" % sd, far < 0.35 and close > 0.8 * n and near > 0.055 and eats > 0.4 * n and doors >= 3 and greets >= doors - 1 and faces.all(func(q): return q < 35.0), "%.0f cm from the table at most; within 25 cm of each other %.2f of the time, %.1f cm at least; she eats %.2f; %d times at the door, %d times together again, they look at each other within %s degrees; walking %.2f of the time" % [far * 100, float(close) / n, near * 100, float(eats) / n, doors, greets, faces.map(func(q): return roundi(q)), walk / 2.0 / n])
	check("S2 seed %d" % sd, fast < 0.04 and spin < 2.0 and off < 0.0005 and tilt < deg_to_rad(12), "%.1f cm/s, %.2f rad/s, %.2f mm off the wood, %.0f degrees" % [fast * 100, spin, off * 1000, rad_to_deg(tilt)])
func calm(sd: int, dt: float) -> void:
	var g = make(sd); var S = Duo.State; for k in int((20 + 13 * sd) / dt): g.step(dt, FAR, 0.0)
	var goal: Vector3 = g.table.p + Vector3(0.15, 0.25, 0.53); var her := goal + Vector3(0, 0.3, 2.0); var got := -1.0; var ate := 0; var n := 0; var over := -1.0; var arrived := 0.0; var bites := 0
	for k in int(130 / dt):
		her = her.move_toward(goal, 0.5 * dt); var v := 0.5 if her != goal else 0.0; g.step(dt, her, v); if v == 0.0 and arrived == 0.0: arrived = k * dt
		var f = g.fish[1]; var a: Vector3 = f.pos - g.table.p; var b: Vector3 = her - g.table.p; var c: Vector3 = her - f.pos; c -= f.up * c.dot(f.up)
		if got < 0 and f.state == S.WARD and a.normalized().dot((b - Vector3.UP * b.y).normalized()) > 0.7 and f.face.angle_to(c.normalized()) < 0.45: got = k * dt - arrived
		n += 1; ate += int(g.fish[0].state in [S.EAT, S.REST]); if arrived > 0 and over < 0 and k * dt > arrived + 5 and got > -1 and f.state != S.WARD: over = k * dt - arrived
	check("S3 seed %d" % sd, got > -9 and got != -1.0 and got < 12 and ate == n and over > 0 and over < 60, "he stands before her %.1f s after she has come, the female goes on with her day %.2f, he goes back to his after %.0f s" % [got, float(ate) / n, over])
func rush(sd: int, dt: float) -> void:
	var g = make(sd); var S = Duo.State; for k in int((30 + 17 * sd) / dt): g.step(dt, FAR, 0.0)
	var her: Vector3 = g.table.p + Vector3(0.1, 0.4, 3.0); var shut := -1.0; var t0 := -1.0; var inn := -1.0; var face := 0.0; var out := [-1.0, -1.0]; var gone := false; var fast := 0.0; var near := 9.0
	for k in int(80 / dt):
		var v := 3.5 if not gone else 1.0; var to: Vector3 = g.table.p + Vector3(0.05, 0.25, 0.45) if not gone else FAR; her = her.move_toward(to, v * dt); if her == to and not gone: v = 0.0
		if k * dt > 5.0: gone = true
		g.step(dt, her, v); var both: bool = g.fish.all(func(f): return f.state == S.BACK)
		near = minf(near, g.fish[0].pos.distance_to(g.fish[1].pos))
		if t0 < 0 and g.fish.any(func(f): return f.state == S.BACK): t0 = k * dt
		if shut < 0 and both: shut = k * dt - t0
		if inn < 0 and t0 >= 0 and g.fish.all(func(f): return f.pos.distance_to(g.deep.p) < 0.09): inn = k * dt - t0
		for i in 2:
			var f = g.fish[i]; fast = maxf(fast, f.vel.length()); if t0 >= 0 and k * dt > t0 + 3.0 and k * dt < 5.0 and f.vel.length() > 0.01: var c: Vector3 = her - f.pos; c -= f.up * c.dot(f.up); face = maxf(face, f.face.angle_to(c.normalized()))
			if gone and out[i] < 0 and f.state != S.BACK: out[i] = k * dt - 5.0
	check("S4 seed %d" % sd, t0 >= 0 and shut >= 0 and shut < 0.2 and inn > 0 and inn < 12 and face < 0.9 and out[1] > 0 and out[0] > out[1] + 2.0 and out[0] < 45 and fast < 0.04 and near > 0.07, "claws shut %.2f s after each other, in the deep end after %.1f s, faces within %.0f degrees of her; he is out after %.0f s, she after %.0f; %.1f cm/s, %.1f cm between them at least" % [shut, inn, rad_to_deg(face), out[1], out[0], fast * 100, near * 100])

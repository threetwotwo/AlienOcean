## Two Moorish idols along a face, by themselves (sandboxes/grey_idols/PASS.md I1 to I8): godot --headless --path . --script res://tests/test_couple.gd
extends SceneTree
const Couple := preload("res://core/m35_lives/couple.gd")
const FAR := Vector3(0, 1e6, 0)
var fails := 0
func check(n: String, ok: bool, d: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", n, d]); if not ok: fails += 1
## The face: a wall along x that bulges to +z; the rock lies behind it.
static func wall(x: float) -> float: return 0.25 * sin(x * 1.1)
static func normal(x: float) -> Vector3: return Vector3(-0.275 * cos(x * 1.1), 0.12, 1).normalized()
func pair(sd: int):
	var g = Couple.new(); var s := []; var r := RandomNumberGenerator.new(); r.seed = sd + 40; var x := -1.6
	while x < 1.7: s.append({"p": Vector3(x, r.randf_range(-0.35, 0.45), wall(x)), "n": normal(x)}); x += r.randf_range(0.34, 0.62)
	g.setup(s, Vector3(2.5, 0.1, -0.5), sd)
	if sd > 4: g.sky = {"p": Vector3(0.5, 0.95, wall(0.5) + 0.65), "side": Vector3(0.94, 0, 0.34).normalized(), "from": range(s.size() - 1)}      # seeds 5 to 8: with a place against the blue, as in the garden; no free water to it from the last crack
	return g
func _init() -> void:
	if not (load("res://core/m35_lives/couple.gd") as GDScript).can_instantiate():
		print("FAIL couple.gd does not load"); quit(1); return
	for sd in range(1, 9): _day(sd, 1.0 / [30, 60, 120, 30][(sd - 1) % 4])
	print("ALL PASS" if fails == 0 else "%d FAILED" % fails); quit(1 if fails else 0)
func _day(sd: int, dt: float) -> void:
	var long := 0.0
	var g = pair(sd); var a = g.fish[0]; var b = g.fish[1]; var S = Couple.State; var n := 0; var near := 0; var least := 9.0; var pick := [0, 0]; var both := 0; var out := 0; var spin := 0.0; var jerk := 0.0; var deep := 9.0; var pf := [a.face, b.face]; var pv := [a.vel, b.vel]; var m := int(round(1.0 / 30.0 / dt)); var seen := {}; var most := 0.0; var worst := ""
	for k in int(600 / dt):
		g.step(dt, FAR, 0.0); n += 1; var d: float = a.pos.distance_to(b.pos); near += int(d < 1.4); least = minf(least, d); most = maxf(most, d); both += int(a.state == S.PICK and b.state == S.PICK); out += int(a.pos.z - wall(a.pos.x) > 0.45 and b.pos.z - wall(b.pos.x) > 0.45)
		for f in g.fish: long = maxf(long, f.t if f.state == S.GO else 0.0); pick[f.i] += int(f.state == S.PICK); deep = minf(deep, f.pos.z - wall(f.pos.x)); if f.state == S.PICK and g.t < 360.0: seen[f.spot] = true
		if k % m == 0:
			for f in g.fish:
				spin = maxf(spin, pf[f.i].angle_to(f.face) * 30.0); var j: float = f.vel.distance_to(pv[f.i]); if j > jerk: jerk = j; worst = S.find_key(f.state)
				pf[f.i] = f.face; pv[f.i] = f.vel
	var pecks: int = g.events.filter(func(e): return e[2] == "peck").size(); var holds := []; var rounds := []; var from := {}
	for e in g.events:
		if e[2] == "pick": from[e[1]] = e[0]
		if e[2] == "wait" and from.has(e[1]): holds.append(e[0] - from[e[1]]); from.erase(e[1])
		if e[2] == "turn": rounds.append(e[0])
	holds.sort(); var laps := []; for k in range(1, rounds.size()): laps.append(rounds[k] - rounds[k - 1])
	var mean: float = laps.reduce(func(q, x): return q + x, 0.0) / maxf(laps.size(), 1); var wide: float = sqrt(laps.reduce(func(q, x): return q + (x - mean) * (x - mean), 0.0) / maxf(laps.size() - 1, 1)) / mean
	check("I1 seed %d" % sd, near > 0.95 * n and least > 0.11, "within 1.4 m %.3f of the time, %.2f to %.2f m apart" % [float(near) / n, least, most])
	check("I2 seed %d" % sd, minf(pick[0], pick[1]) > 0.20 * n and pecks > 60 and both < 0.5 * minf(pick[0], pick[1]) and long < 20.0, "longest swim to a crack %.0f s; they pick %.2f and %.2f of the time, %.2f both; %d pecks at the rock" % [long, float(pick[0]) / n, float(pick[1]) / n, float(both) / n, pecks])
	check("I3 seed %d" % sd, out > (0.12 if sd < 5 else 0.25) * n and seen.size() == g.spots.size(), "both out in the blue %.2f of the time; %d of %d cracks in 6 minutes" % [float(out) / n, seen.size(), g.spots.size()])
	check("I4 seed %d" % sd, rad_to_deg(spin) < 200 and jerk < 0.35 and deep > 0.03, "%.0f degrees/s, change of speed %.2f (%s), middle %.0f mm off the rock at least" % [rad_to_deg(spin), jerk, worst, deep * 1000])
	check("I5 seed %d" % sd, holds.size() > 5 and holds[-1] > 3.0 * holds[0] and wide > 0.12, "%d stays of %.1f to %.1f s; laps spread by %.2f of their length: %s" % [holds.size(), holds[0], holds[-1], wide, str(laps.map(func(q): return roundi(q)))])
	# she comes calmly, and stays
	g.events.clear(); var her := Vector3(0.3, 0.2, 7.0); var goal := Vector3(0.0, 0.2, 2.25); var close := 9.0; var peck := 0
	for k in int(75 / dt):
		var go := her.distance_to(goal) > 0.02; her = her.move_toward(goal, 0.6 * dt); g.step(dt, her, 0.6 if go else 0.05); close = minf(close, minf(a.pos.distance_to(her), b.pos.distance_to(her)))
	peck = g.events.filter(func(e): return e[2] == "peck").size(); var fr: int = g.events.filter(func(e): return e[2] == "flee").size()
	check("I6 seed %d" % sd, fr == 0 and close > 0.7 and peck > 5, "%d frights, %.2f m at least, %d pecks before her" % [fr, close, peck])
	if not g.sky.is_empty():      # she stands before the blue: what she sees of them there
		var q = pair(sd); her = q.sky.p + Vector3(0.6, -0.1, 3.4); var line := 0; var seen_ := 0; var nearest := 9.0; var up := 0.0
		for k in int(70 / dt):
			q.step(dt, her, 0.05)
			for f in q.fish: nearest = minf(nearest, f.pos.distance_to(her)); if q.visit > 0.0: seen_ += 1; line += int(absf(Vector3(f.face.x, 0, f.face.z).normalized().dot(((her - f.pos) * Vector3(1, 0, 1)).normalized())) > 0.82)
		check("I10 seed %d" % sd, nearest < 2.3 and nearest > 1.3 and seen_ > 0 and line < 0.25 * seen_, "one comes to %.2f m; only a thin line for %.2f of the meeting" % [nearest, float(line) / maxf(seen_, 1)])
	# she rushes
	g.events.clear(); her = Vector3(-1.0, 0.3, 6.0); var t0 := -1.0; var off := [-1.0, -1.0]; var hid := -1.0; var apart := 9.0; var gone := 0.0; var home := -1.0
	for k in int(80 / dt):
		var rush: bool = k * dt < 4.0; her = her.move_toward(a.pos if a.pos.distance_to(her) > 0.6 and rush and t0 < 0.0 else her if rush else Vector3(-4, 1, 14), 2.6 * dt); g.step(dt, her, 2.6 if rush and t0 < 0.0 else 0.8)
		for f in g.fish: if f.state == S.FLEE and off[f.i] < 0.0: off[f.i] = g.t; if t0 < 0.0: t0 = g.t
		if hid < 0.0 and a.pos.x > 2.0 and b.pos.x > 2.0: hid = g.t - t0; apart = a.pos.distance_to(b.pos)
		if rush: gone = g.t
		if hid > 0.0 and home < 0.0 and a.state == S.PICK: home = g.t - gone
	check("I7 seed %d" % sd, t0 > 0.0 and absf(off[0] - off[1]) < 0.3 and minf(off[0], off[1]) > 0.0 and hid > 0.0 and hid < 4.0 and apart < 1.6 and home > 8.0 and home < 45.0, "off %.2f s after each other, behind the shoulder after %.1f s, %.2f m apart, picking again %.0f s after she left" % [absf(off[0] - off[1]), hid, apart, home])

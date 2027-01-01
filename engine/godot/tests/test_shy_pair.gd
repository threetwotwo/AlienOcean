## Two foxfaces along a face, by themselves (sandboxes/grey_foxfaces/PASS.md X1 to X6): godot --headless --path . --script res://tests/test_shy_pair.gd
extends "res://tests/test_couple.gd"
const Shy := preload("res://core/m35_lives/shy_pair.gd")
func pair(sd: int):
	var g = Shy.new(); var s := []; var r := RandomNumberGenerator.new(); r.seed = sd + 40; var x := -0.9
	while x < 0.9: s.append({"p": Vector3(x, r.randf_range(-0.3, 0.2), wall(x)), "n": normal(x)}); x += r.randf_range(0.34, 0.5)
	g.setup(s, Vector3(0.5, 0.4, 5.4), sd); g.sky = {"p": Vector3(0.7, 0.7, wall(0.7) + 1.5), "side": Vector3(0.94, 0, 0.34).normalized(), "from": range(s.size())}
	g.rounds = range(s.size() + 1).map(func(_i): return [Vector3(1.6, 0.6, 3.2)]); return g      # behind the fans, five metres before the rock
func _init() -> void:
	if not (Shy as GDScript).can_instantiate(): print("FAIL shy_pair.gd does not load"); quit(1); return
	for sd in range(1, 7): _shy_day(sd, 1.0 / [30, 60, 120][(sd - 1) % 3])
	print("ALL PASS" if fails == 0 else "%d FAILED" % fails); quit(1 if fails else 0)
func _shy_day(sd: int, dt: float) -> void:
	var g = pair(sd); var a = g.fish[0]; var b = g.fish[1]; var S = Couple.State; var n := 0; var near := 0; var least := 9.0; var pick := [0, 0]; var rough := [0.0, 0.0, ""]; var pf := [a.face, b.face]; var pv := [a.vel, b.vel]; var m := int(round(1.0 / 30.0 / dt)); var up := 0
	var smooth := func(k: int) -> void:
		if k % m: return
		for f in g.fish:
			if f.state != S.FLEE and f.state != S.HIDE: rough[0] = maxf(rough[0], pf[f.i].angle_to(f.face) * 30.0); var j: float = f.vel.distance_to(pv[f.i]); if j > rough[1]: rough[1] = j; rough[2] = S.find_key(f.state) + " %.1f" % g.t
			pf[f.i] = f.face; pv[f.i] = f.vel
	g.step(dt, FAR, 0.0); for q in 2: pf[q] = g.fish[q].face; pv[q] = g.fish[q].vel      # (it puts them before the fans)
	for k in int(600 / dt):
		g.step(dt, FAR, 0.0); n += 1; var d: float = a.pos.distance_to(b.pos); near += int(d < 1.6); least = minf(least, d); up += int(g.spines(0) or g.spines(1)); smooth.call(k)
		for f in g.fish: pick[f.i] += int(f.state == S.PICK)
	check("X1 seed %d" % sd, near > 0.95 * n and least > 0.09 and minf(pick[0], pick[1]) > 0.2 * n and up == 0, "within 1.6 m %.3f of the time, %.2f m at least; they pick %.2f and %.2f; spines up %d" % [float(near) / n, least, float(pick[0]) / n, float(pick[1]) / n, up])
	# she comes slowly and stays
	g.events.clear(); var her := Vector3(-0.4, 0.2, 7.0); var goal := Vector3(0.0, 0.1, 1.55); var film := 0.0; var best := 0.0; var tip := [0.0, 0.0]; var on := [0.0, 0.0]; var close := 9.0; var from := g.t as float
	for k in int(75 / dt):
		var go := her.distance_to(goal) > 0.02; her = her.move_toward(goal, 0.4 * dt); g.step(dt, her, 0.4 if go else 0.05); smooth.call(k); var d: float = minf(a.pos.distance_to(her), b.pos.distance_to(her)); close = minf(close, d); film = film + dt if d < 1.6 else 0.0; best = maxf(best, film)
		for f in g.fish: if g.braced[f.i] > 0.0: on[f.i] += dt; tip[f.i] = minf(tip[f.i], rad_to_deg(asin(f.face.y)))
	var br: Array = g.events.filter(func(e): return e[2] == "brace"); var fr: int = g.events.filter(func(e): return e[2] == "flee").size(); var gap: float = br[1][0] - br[0][0] if br.size() > 1 else -1.0; var fed: int = g.events.filter(func(e): return e[2] == "peck" and e[0] > from + 25.0).size()
	check("X2 seed %d" % sd, fr == 0 and br.size() in [2, 4] and gap > 0.2 and gap < 1.5 and maxf(tip[0], tip[1]) < -20.0 and on.min() > 1.5 and on.max() < 8.0 and fed > 3, "%d frights, braced %s, %.2f s apart, nose down %.0f and %.0f, for %.1f and %.1f s; %d pecks after" % [fr, br.map(func(e): return e[1]), gap, tip[0], tip[1], on[0], on[1], fed])
	check("X3 seed %d" % sd, best > 5.0 and close > 0.5, "within 1.6 m for %.0f s on end, %.2f m at least" % [best, close])
	# Atlas looks at one
	var i := sd % 2; var f = g.fish[i]; var o = g.fish[1 - i]; for k in int(30 / dt): if f.state != S.PICK or f.t < 0.5: g.step(dt, her, 0.05); for q in 2: pf[q] = g.fish[q].face; pv[q] = g.fish[q].vel
	var fast := 0.0; var off := 0.0; var turn := 0.0; var was: Vector3 = f.face; var mate := 0.0
	for k in int(6.0 / dt):
		g.study(i); g.step(dt, her, 0.05); smooth.call(k); var s: float = k * dt; mate = maxf(mate, o.pos.distance_to(f.pos)); if s > 1.8: fast = maxf(fast, f.vel.length())
		if OS.has_environment("SAY") and k % (m * 6) == 0: print("  seed ", sd, " pos ", f.pos.snappedf(0.001), " stay ", g._stay.snappedf(0.001), "  %.1f s %s %s want %s v %.2f studied %d" % [s, S.find_key(f.state), f.face.snappedf(0.01), g._broad.snappedf(0.01), f.vel.length(), g.studied])
		if s > 1.5: off = maxf(off, rad_to_deg(acos(clampf(absf(Vector3(f.face.x, 0, f.face.z).normalized().dot(g._broad)), 0, 1))))
		if k % m == 0: turn = maxf(turn, rad_to_deg(was.angle_to(f.face)) * 30.0); was = f.face
	g.events.clear(); for k in int(60 / dt): g.step(dt, her, 0.05)      # (a minute: the pair may first go out to hang for 25 s, as seed 2 does)
	check("X5 seed %d" % sd, fast < 0.08 and off < 15.0 and turn < 200.0 and mate < 1.6 and g.events.any(func(e): return e[1] == i and e[2] == "peck"), "%.3f m/s at most, %.0f degrees off, turns %.0f degrees/s, its mate %.2f m off" % [fast, off, turn, mate])
	for k in int(60 / dt): g.step(dt, FAR, 0.0)
	# she comes at her usual pace
	g.events.clear(); her = Vector3(-0.4, 0.2, 9.0); var t0 := -1.0; var at := 0.0; var hid := -1.0; var gone := 0.0; var home := -1.0
	for k in int(80 / dt):
		var go: bool = t0 < 0.0 and her.distance_to(g.mid()) > 0.8
		if t0 >= 0.0 and g.t - t0 < 4.0: gone = g.t
		elif t0 >= 0.0: her = her.move_toward(Vector3(-12, 1, 9), 0.8 * dt)
		if go: her = her.move_toward(g.mid(), 1.15 * dt)
		g.step(dt, her, 1.15 if go else 0.6)
		if t0 < 0.0 and (a.state == S.FLEE or b.state == S.FLEE): t0 = g.t; at = minf(a.pos.distance_to(her), b.pos.distance_to(her))
		if t0 > 0.0 and hid < 0.0 and a.pos.z > 4.6 and b.pos.z > 4.6: hid = g.t - t0
		if hid > 0.0 and home < 0.0 and a.state == S.PICK: home = g.t - gone
	check("X4 seed %d" % sd, t0 > 0.0 and at < 2.6 and at > 1.0 and hid > 0.0 and hid < 5.0 and home > 8.0 and home < 45.0, "off at %.2f m, behind the fans after %.1f s, at the rock again %.0f s after she left" % [at, hid, home])
	check("X6 seed %d" % sd, rad_to_deg(rough[0]) < 200.0 and rough[1] < 0.35 and rough[0] > 0.0, "%.0f degrees/s, change of speed %.2f (%s)" % [rad_to_deg(rough[0]), rough[1], rough[2]])

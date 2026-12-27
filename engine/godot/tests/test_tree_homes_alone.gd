## Homes in the skin of the leaning trees, by themselves (sandboxes/grey_tree_homes/PASS.md H1 to H6, N1 to N5, A): no game. godot --headless --path . --script res://tests/test_tree_homes_alone.gd
extends SceneTree
const Perch := preload("res://core/m35_lives/perch.gd")
const Nest := preload("res://core/m35_lives/nest.gd")
const Round := preload("res://core/m35_lives/round.gd")
const Family := preload("res://core/m35_lives/family.gd")
const FAR := Vector3(0, 1e6, 0)
const R := 0.16                         # the stub: a round branch along x, its middle at the origin's height
var fails := 0; var jerk := 0.0; var _was := {}
func check(n: String, ok: bool, d: String) -> void: print("%s %s: %s" % ["PASS" if ok else "FAIL", n, d]); if not ok: fails += 1
static func in_wood(a: Vector3, m: float) -> bool: return absf(a.x) < 0.8 and Vector2(a.y, a.z).length() < R + m
static func hits(a: Vector3, b: Vector3, m: float) -> bool:
	for k in 9: if in_wood(a.lerp(b, k / 8.0), m): return true
	return false
func perch(seed_: int) -> RefCounted:
	var s := []
	for q in [[-0.55, 0.1], [-0.1, -0.15], [0.35, 0.2], [0.7, 0.0]]: var up := Vector3(0, cos(q[1]), sin(q[1])); s.append({"p": Vector3(q[0], 0, 0) + up * R, "up": up, "out": Vector3(0.3 * q[0], 0, 1)})
	var bk := Vector3(0, 0.35, -1).normalized(); s.append({"p": Vector3(0.1, 0, 0) + bk * R, "up": Vector3(0, 0.95, -0.3).normalized(), "out": Vector3(1, 0, -0.2), "hide": true})
	var g = Perch.new(); g.clear = func(a: Vector3, b: Vector3) -> bool: return not hits(a, b, -0.01)
	g.way = func(a: Vector3, b: Vector3) -> bool: return not hits(a, b, 0.02)
	g.setup(s, 1, seed_); return g
func nest(seed_: int) -> RefCounted:
	var g = Nest.new(); g.floor_y = func(x: float, z: float) -> float: return -0.15 * z if Vector2(x, z).length() < 0.6 else -5.0
	g.setup({"p": Vector3.ZERO, "up": Vector3(0, 1, 0.15), "out": Vector3.BACK}, seed_); return g
func walk(her: Vector3, to: Vector3, v: float, dt: float) -> Vector3: return her.move_toward(to, v * dt)

func _init() -> void:
	for sd in [1, 2, 3, 4]: var dt: float = 1.0 / [30, 60, 120, 30][sd - 1]; _perch(sd, dt); _nest(sd, dt); _rub(sd, dt); _pair(sd, dt)
	check("A", jerk < 0.35, "largest change of speed in 1/30 s %.2f m/s" % jerk); print("ALL PASS" if fails == 0 else "%d FAILED" % fails); quit(1 if fails else 0)

func _perch(sd: int, dt: float) -> void:
	var g = perch(sd); var f = g.fish[0]; var S = Perch.State; var sit := 0; var n := 0; var off := 0.0; var slip := 0.0; var swing := 0.0; var used := {}; var spin := 0.0; var whirl := 0.0; var low := 1.0; var deep := 9.0; var was_p: Vector3 = f.pos; var was_f: Vector3 = f.face; var was_s := -1
	var top := 0.0; var top_x := 0.0; var hop := []; var land := 0.0
	for k in int(600 / dt):
		g.step(dt, FAR, 0.0); n += 1; var seated: bool = f.state == S.SIT; sit += int(seated or f.state == S.TURN); used[f.spot] = true
		deep = minf(deep, Vector2(f.pos.y, f.pos.z).length() - R if absf(f.pos.x) < 0.8 else 9.0)
		if seated: off = maxf(off, absf(f.pos.distance_to(g.seats[f.spot].p) - g.p.belly * f.len))
		if seated and was_s == S.SIT: slip = maxf(slip, was_p.distance_to(f.pos)); swing = maxf(swing, was_f.angle_to(f.face))
		if f.state == was_s: if f.state == S.DART: whirl = maxf(whirl, was_f.angle_to(f.face) / dt)
		if f.state == was_s and f.state != S.DART: spin = maxf(spin, was_f.angle_to(f.face) / dt)
		if f.state == S.HOP: var v: float = f.vel.length(); if v > top: top = v; top_x = f.t / f.secs
		if f.state == S.HOP and f.pos.distance_to(f.b) < 0.02: land = maxf(land, f.vel.length())
		if was_s == S.HOP and f.state != S.HOP: hop.append([top, top_x]); top = 0.0
		was_p = f.pos; was_f = f.face; was_s = f.state
	var ev: Array = g.events.filter(func(e): return e[2] in ["turn", "hop", "dart"]); var gaps := []
	for k in range(1, ev.size()): if ev[k][0] - ev[k - 1][0] > 1.0: gaps.append(ev[k][0] - ev[k - 1][0])
	gaps.sort(); var darts := ev.filter(func(e): return e[2] == "dart").size(); var mid: float = gaps[gaps.size() / 2] if gaps.size() else 0.0
	check("H1 seed %d" % sd, sit > 0.9 * n and off < 0.005 and slip < 0.001 and rad_to_deg(swing) < 0.5, "sits %.3f of the time, belly off its seat %.1f mm, slips %.2f mm, swings %.2f deg" % [float(sit) / n, off * 1000, slip * 1000, rad_to_deg(swing)])
	check("H2 seed %d" % sd, used.size() >= 3 and darts >= 4 and mid > 4 and mid < 40, "%d seats, %d darts, %d hops, %.0f s between two things it does" % [used.size(), darts, hop.size(), mid])
	check("H3 seed %d" % sd, hop.size() > 0 and hop.all(func(h): return h[0] > 0.8 and h[1] < 0.5) and land < 0.30 and deep > 0.02, "hops at %s m/s at most, at %s of their time; the last 2 cm at %.2f m/s; middle %.0f mm off the wood" % [hop.map(func(h): return snappedf(h[0], 0.1)).slice(0, 5), hop.map(func(h): return snappedf(h[1], 0.01)).slice(0, 5), land, deep * 1000])
	check("H4 seed %d" % sd, rad_to_deg(spin) < 260 and rad_to_deg(whirl) < 800, "turns at %.0f deg/s at most, in a dart %.0f" % [rad_to_deg(spin), rad_to_deg(whirl)])
	# she comes calmly
	g.events.clear(); var her := Vector3(1.0, 0.2, 7); var t4 := -1.0; var look := -1.0; var goal := Vector3(0.6, 0.2, 2.0)
	for k in int(105 / dt):
		var go := her.distance_to(goal) > 0.02; her = walk(her, goal, 0.6, dt); g.step(dt, her, 0.6 if go else 0.05)
		if t4 < 0 and f.pos.distance_to(her) < 4.0: t4 = g.t
		var o: Vector3 = her - f.pos; o.y = 0; if t4 > 0 and look < 0 and f.state == S.WATCH and rad_to_deg(f.face.angle_to(o)) < 75: look = g.t - t4
	var ds: Array = range(4).map(func(k): var d: float = her.distance_to(g.seats[k].p); return d if d > 0.8 else 99.0); var fr: int = g.events.filter(func(e): return e[2] == "flee").size()
	check("H5 seed %d" % sd, look >= 0 and look < 3 and fr == 0 and her.distance_to(g.seats[f.spot].p) < ds.min() + 0.12, "looks at her %.1f s after 4 m, frights %d, sits at %.2f m, nearest seat %.2f" % [look, fr, her.distance_to(g.seats[f.spot].p), ds.min()])
	# she rushes
	her = Vector3(0, 0.3, 6); for k in int(30 / dt): g.step(dt, FAR, 0.0)
	g.events.clear(); var hit := -1.0; var hid := -1.0; var due := -1.0
	for k in int(2.5 / dt):
		her = walk(her, Vector3(0, 0.3, 0.8), 3.0, dt); g.step(dt, her, 3.0)
		if due < 0 and f.pos.distance_to(her) < 1.5: due = g.t
		if hit < 0 and f.state == S.FLEE: hit = g.t
		if hit > 0 and hid < 0 and hits(f.pos, her, -0.01): hid = g.t - hit
	var left: float = g.t; var back := -1.0
	for k in int(60 / dt): g.step(dt, FAR, 0.0); if back < 0 and f.state == S.SIT and not g.seats[f.spot].get("hide", false): back = g.t - left
	check("H6 seed %d" % sd, hit > 0 and hit < due + 0.3 and hid >= 0 and hid < 1.2 and back > 8 and back < 40, "off %.2f s after she was 1.5 m near, unseen after %.2f s, back after %.0f s" % [hit - due, hid, back])

func _nest(sd: int, dt: float) -> void:
	var g = nest(sd); var f = g.fish[0]; var S = Nest.State; var near := 0; var at := 0; var n := 0; var ways := []; var was := -1; var v0 := 0.0
	var on := func(her: Vector3, v: float) -> void: g.step(dt, her, v)
	for k in int(360 / dt):
		on.call(FAR, 0.0); n += 1; near += int(f.pos.length() < 0.9); at += int(f.state in [S.FAN, S.PICK])
		if f.state == S.ROUND and was != S.ROUND: ways.append([])
		if f.state == S.ROUND and k % int(0.1 / dt) == 0: ways[-1].append(f.pos)
		if k > 9: jerk = maxf(jerk, absf(f.vel.length() - v0) / 30.0 / dt)
		v0 = f.vel.length(); was = f.state
	check("N1 seed %d" % sd, near > 0.9 * n and at > 0.35 * n and ways.size() >= 6, "near his eggs %.2f of the time, at them %.2f, %d rounds" % [float(near) / n, float(at) / n, ways.size()])
	var same := 9.0
	for a in ways.size():
		for b in a:
			var d := 0.0
			for q in ways[a]: d += ways[b].map(func(w): return q.distance_to(w)).min() / ways[a].size()
			same = minf(same, d)
	check("N5 seed %d" % sd, same > 0.06, "two rounds are %.0f mm apart at least (mean way)" % (same * 1000))
	# a batfish goes by
	g.events.clear(); var o := {"id": 3, "pos": Vector3(-4, 0.8, 0.5), "vel": Vector3(0.5, 0, 0)}; g.others = [o]; var inn := -1.0; var met := -1.0; var far := 0.0; var close := 9.0; var gone := -1.0; var home := -1.0
	for k in int(24 / dt):
		o.pos += o.vel * dt; on.call(FAR, 0.0); close = minf(close, f.pos.distance_to(o.pos))
		if inn < 0 and o.pos.length() < 1.2: inn = g.t
		if met < 0 and f.state == S.CHARGE: met = g.t
		if met > 0: far = maxf(far, f.pos.length())
		if o.pos.length() < 1.2: gone = g.t
		if gone > 0 and g.t > gone and home < 0 and f.state in [S.FAN, S.PICK, S.ROUND] and f.pos.length() < 0.6: home = g.t - gone
	g.others = []
	check("N2 seed %d" % sd, met > 0 and met - inn < 1.5 and far < 1.7 and close > 0.15 and home >= 0 and home < 6, "met after %.2f s, %d charges, %.2f m from his eggs at most, %.2f m from the other at least, back %.1f s after" % [met - inn, g.events.filter(func(e): return e[2] == "charge").size(), far, close, home])
	# she comes calmly
	g.events.clear(); var her := Vector3(0.4, 0.4, 5); var goal := Vector3(0.2, 0.35, 1.15); var stand := -1.0; var there := -1.0; close = 9.0
	for k in int(75 / dt):
		var go := her.distance_to(goal) > 0.02; her = walk(her, goal, 0.6, dt); on.call(her, 0.6 if go else 0.05); close = minf(close, f.pos.distance_to(her))
		if there < 0 and her.length() < 1.95: there = g.t
		if there > 0 and stand < 0 and f.state in [S.STAND, S.CHARGE] and f.pos.dot(her.normalized()) > 0.1: stand = g.t - there
	var ch: Array = g.events.filter(func(e): return e[2] == "charge"); var late := ch.filter(func(e): return e[0] > there + 45).size(); var fan: int = g.events.filter(func(e): return e[2] == "fan" and e[0] > there + 20).size()
	check("N3 seed %d" % sd, stand >= 0 and stand < 2.0 and ch.size() >= 1 and close > 0.35 and late == 0 and fan > 0, "between her and the eggs after %.1f s, %d charges, the last %.0f s after she came, nearest %.2f m, fans again %d times" % [stand, ch.size(), ch[-1][0] - there if ch.size() else -1.0, close, fan])
	# she rushes
	her = Vector3(0, 0.4, 5); for k in int(20 / dt): on.call(FAR, 0.0)
	var from := Vector3.ZERO; var gave := 0.0
	for k in int(3.2 / dt):
		her = walk(her, Vector3(0, 0.4, 0.6), 3.0, dt); on.call(her, 3.0)
		if f.state == S.FLEE and from == Vector3.ZERO: from = f.pos
		if from != Vector3.ZERO: gave = maxf(gave, f.pos.distance_to(from))
	var left: float = g.t; var back := -1.0
	for k in int(20 / dt): on.call(FAR, 0.0); if back < 0 and f.state in [S.FAN, S.PICK] and f.pos.length() < 0.5: back = g.t - left
	check("N4 seed %d" % sd, gave > 0.6 and back >= 0 and back < 8, "gives way %.2f m, back at them after %.1f s" % [gave, back])

## A round of 5 m with a gate; on its right hand, just past the gate, the wood stands 0.9 m off its middle, a round post of 0.5 m.
func _rub(sd: int, dt: float) -> void:
	var g = Round.new(); var way := PackedVector3Array(); for k in 8: way.append(Vector3(cos(TAU * k / 8), 0, sin(TAU * k / 8)) * 5.0)
	var post := Vector3(5.0 + 0.9 + 0.5, 0, 0); g.rubs = [{"p": post + Vector3(-0.5, 0.1, 0), "n": Vector3(-1, 0, 0)}]; g.setup(way, 0, func(q: Vector3) -> float: return minf(1.8, Vector2(q.x - post.x, q.z - post.z).length() - 0.5), sd)
	var who := []; var touch := {}; var least := 9.0; var worst := 0.0; var was := {}; var spin := 0.0; var fw := {}; var fins := 9.0; var flat := 0.0
	for y in [-0.9, -0.5, 0.0, 0.5, 0.9]: for az in [0.3, 2.0]:             # whichever way the wood slants, its flat side lies on it
		var n: Vector3 = (Vector3(cos(az), 0, sin(az)) * sqrt(1.0 - y * y) + Vector3.UP * y); for sg in [1.0, -1.0]: var w: Vector3 = n.cross(Vector3.UP).normalized() * sg; var b := Basis.looking_at(w, Vector3.UP) * Basis(Vector3.BACK, Round.lean_to(w, n)); flat = maxf(flat, acos(minf(absf(b.x.dot(n)), 1.0)))
	for k in int(600 / dt):
		g.step(dt, FAR, 0.0)
		for i in g.fish.size():
			var f = g.fish[i]; var off: float = Vector2(f.pos.x - post.x, f.pos.z - post.z).length() - 0.5; least = minf(least, off)
			if f.rub.has("said") and off < 0.05: var nr: int = g.events.filter(func(e): return String(e[1]).begins_with("rub")).size(); touch[nr] = touch.get(nr, 0.0) + dt
			if f.rub.has("said"): var b := Basis.looking_at(f.face, Vector3.UP) * Basis(Vector3.BACK, f.roll); for e in [-0.22, 0.22]: var q: Vector3 = f.pos + b.y * e; fins = minf(fins, Vector2(q.x - post.x, q.z - post.z).length() - 0.5)
			if was.has(i): worst = maxf(worst, (f.vel - was[i]).length() / 30.0 / dt); spin = maxf(spin, fw[i].angle_to(f.face) / dt)
			was[i] = f.vel; fw[i] = f.face
	for e in g.events: if String(e[1]).begins_with("rub"): who.append(int(String(e[1]).get_slice(" ", 1)))
	var twice := range(1, who.size()).filter(func(k): return who[k] == who[k - 1]).size(); var rub_s: float = touch.values().min() if touch.size() else 0.0
	check("R seed %d" % sd, who.size() >= g.rounds * 0.4 and who.size() <= g.rounds and twice == 0 and rub_s > 0.4 and least > 0.025 and fins > 0.0 and flat < 0.02 and worst < 0.45 and rad_to_deg(spin) < 200, "%d rubs in %d rounds by %s, side on the wood %.2f s at least, middle never nearer than %.0f mm, fin tips %.0f mm; on slanting wood %.0f degrees off flat; change of way %.2f m/s in 1/30 s, turns %.0f deg/s" % [who.size(), g.rounds, who, rub_s, least * 1000, fins * 1000, rad_to_deg(flat), worst, rad_to_deg(spin)])

func _pair(sd: int, dt: float) -> void:
	var F = Family.new(); var mid := Vector3(0, 1.0, 0); F.setup(mid, 0.25, Vector3(0.36, 0.80, 0.0), Vector3(-1, 0, 0.2), sd, {"pair": true}); var S = Family.State; var egg := 0; var n := 0; var far := 0.0; var meet := false; var her := Vector3(5, 1.2, 0.2)
	for k in int(360 / dt): F.step(dt, FAR, 0.0); n += 1; egg += int(F.fish[1].state == S.EGGS); far = maxf(far, maxf(F.fish[0].pos.distance_to(mid), F.fish[1].pos.distance_to(mid)))
	for k in int(80 / dt): var go := her.x > 1.3; her = walk(her, Vector3(1.25, 1.2, 0.2), 0.5, dt); F.step(dt, her, 0.5 if go else 0.0); meet = meet or F.fish[0].state == S.MEET
	her.x = 5.0; for k in int(20 / dt): F.step(dt, FAR, 0.0)
	var hid := false; for k in int(3 / dt): her = walk(her, Vector3(0.6, 1.2, 0.2), 3.5, dt); F.step(dt, her, 3.5); hid = hid or F.fish.all(func(f): return f.state == S.HIDE)
	var back := -1.0; for k in int(40 / dt): F.step(dt, FAR, 0.0); if back < 0 and F.fish.all(func(f): return f.state != S.HIDE): back = k * dt
	check("P seed %d" % sd, F.fish.size() == 2 and egg > 0.15 * n and far < 1.45 and meet and hid and back >= 0 and back < 25, "%d fish, father at the eggs %.2f of the time, %.2f m out at most, she stands before her %s, both hide %s, out again after %.0f s" % [F.fish.size(), float(egg) / n, far, meet, hid, back])

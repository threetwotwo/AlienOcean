## Those that keep to one place, by themselves (sandboxes/grey_dwell/PASS.md D1 to D8): no game. godot --headless --path . --script res://tests/test_grey_dwell_alone.gd
extends SceneTree
const Shade := preload("res://core/m35_lives/shade.gd")
const Digger := preload("res://core/m35_lives/digger.gd")
const FAR := Vector3(0, 1e6, 0)
var fails := 0
func check(n: String, ok: bool, d: String) -> void: print("%s %s: %s" % ["PASS" if ok else "FAIL", n, d]); if not ok: fails += 1
## A roof 3 m wide, open to the south (+z): the deeper in, the darker.
func shade(seed_: int) -> RefCounted:
	var sp := []
	for i in range(-6, 7): for j in range(-6, 7): for k in 3: var p := Vector3(i * 0.2, k * 0.2, j * 0.2); if Vector2(p.x, p.z).length() < 1.25: sp.append({"p": p, "open": clampf(0.12 + 0.08 * p.z, 0.02, 0.3), "out": Vector3.BACK, "front": p.z > -0.5})
	var g = Shade.new(); g.setup(sp, 5, seed_); return g
static func sand(x: float, z: float) -> float: return 0.06 * sin(1.7 * x) * cos(1.3 * z)
func digger(seed_: int) -> RefCounted:
	var r := RandomNumberGenerator.new(); r.seed = 5; var sp := []
	while sp.size() < 26: var a := r.randf() * TAU; var d := sqrt(r.randf()) * 2.4; var q := Vector3(cos(a) * d, 0, sin(a) * d); q.y = sand(q.x, q.z); if sp.all(func(o): return o.distance_to(q) > 0.35): sp.append(q)
	var g = Digger.new(); g.floor_y = sand; g.solids = [{"c": Vector3(-3.3, 0, 0), "r": 0.45, "h": 0.5}]; g.setup(sp, {"p": Vector3(-2.75, 0.12, 0.3), "out": Vector3(1, 0, 0), "door": Vector3(-2.35, 0.18, 0.3)}, seed_); return g
var jerk := 0.0; var _was := {}
func on(g, dt: float, her: Vector3, v: float) -> void:
	g.step(dt, her, v)
	for f in g.fish:
		var s: float = f.vel.length(); if _was.has(f) and f.state != g.State.FLEE and f.quiet > 1.5: jerk = maxf(jerk, absf(s - _was[f]) / 30.0 / dt)
		_was[f] = s
func _init() -> void:
	for sd in [1, 2, 3]: _shade(sd, 1.0 / (30 if sd < 3 else 60))
	for sd in [1, 2, 3]: _digger(sd, 1.0 / (30 if sd < 3 else 60))
	check("D8", jerk < 0.35, "largest change of speed in 1/30 s %.2f m/s" % jerk); print("ALL PASS" if fails == 0 else "%d FAILED" % fails); quit(1 if fails else 0)

func _shade(sd: int, dt: float) -> void:
	var g = shade(sd); var dark := 0; var n := 0; var v := []; var close := 0; var out := 0.0; var pairs := 0
	for k in int(360 / dt):
		on(g, dt, FAR, 0.0); if k % 10: continue
		for f in g.fish:
			var best := 1e9; var open := 1.0
			for s in g.spots: var d: float = f.pos.distance_to(s.p); if d < best: best = d; open = s.open
			n += 1; dark += int(open <= 0.2); out = maxf(out, best); v.append(f.vel.length())
			for h in g.fish: if h.i > f.i: pairs += 1; close += int(f.pos.distance_to(h.pos) < 0.3)
	v.sort(); var moves: Array = g.fish.map(func(f): return g.events.filter(func(e): return e[1] == f.i and e[2] == "shift").size())
	check("D1 seed %d" % sd, dark > 0.95 * n and v[v.size() / 2] < 0.05 and moves.min() >= 1 and moves.max() <= 8, "in the dark %.2f of the time, median speed %.3f m/s, moves %s" % [float(dark) / n, v[v.size() / 2], moves])
	check("D2 seed %d" % sd, close < 0.02 * pairs and out < 0.25, "too close %.3f, off its room %.2f m" % [float(close) / pairs, out])
	g.events.clear(); var look := {}; var near := 1e9; var her := Vector3(0, 0.2, 7); var gap := func(at: Vector3) -> float: return g.fish.map(func(f): return f.pos.distance_to(at)).min()
	for k in int(75 / dt):
		var go: bool = gap.call(her) > 2.0 and k * dt < 15.0; if go: her.z -= 0.6 * dt
		on(g, dt, her, 0.6 if go else 0.05); for f in g.fish: near = minf(near, f.pos.distance_to(her)); if f.state == Shade.State.LOOK and f.face.dot((her - f.pos).normalized()) > 0.5: look[f.i] = true
	var fr: int = g.events.filter(func(e): return e[2] == "flee").size(); var n1 := near
	var last := 0.0; near = 1e9
	for k in int(20 / dt):
		var go: bool = gap.call(her) > 0.8 and k * dt < 6.0; if go: her.z -= 0.5 * dt
		on(g, dt, her, 0.5 if go else 0.05); last = gap.call(her); near = minf(near, last)
	var back: int = g.events.filter(func(e): return e[2] == "back").size()
	check("D3 seed %d" % sd, look.size() >= 4 and fr == 0 and n1 > 0.5 and back >= 1 and near > 0.5, "%d look at her, frights %d, nearest %.2f m; nearer: %d back off, nearest %.2f, then %.2f" % [look.size(), fr, n1, back, near, last])
	her = Vector3(0, 0.2, 5); for k in int(60 / dt): on(g, dt, FAR, 0.0)
	g.events.clear(); var hit := -1.0
	for k in int(2.0 / dt):
		var go: bool = gap.call(her) > 1.0; if go: her.z -= 3.0 * dt
		on(g, dt, her, 3.0 if go else 0.0); if hit < 0 and g.events.any(func(e): return e[2] == "flee"): hit = g.t
	var fl := {}; for e in g.events: if e[2] == "flee" and not fl.has(e[1]): fl[e[1]] = e[0]
	var z := 0.0; for f in g.fish: z += f.pos.z / 5.0
	var spread: float = fl.values().max() - fl.values().min() if fl.size() else 9.0
	for k in int(40 / dt): on(g, dt, FAR, 0.0)
	check("D4 seed %d" % sd, fl.size() == 5 and spread < 0.5 and z < 0.0 and g.fish.all(func(f): return f.state in [Shade.State.HANG, Shade.State.SHIFT]), "%d fled within %.2f s, mean place %.2f; then %s" % [fl.size(), spread, z, g.fish.map(func(f): return Shade.DOING[f.state])])

func _digger(sd: int, dt: float) -> void:
	var g = digger(sd); var f = g.fish[0]; var work := 0; var n := 0; var off := {"blow": 0.0, "bite": 0.0}; var tip := 90.0; var at := {}; var soon := 1e9; var count := 0
	for k in int(360 / dt):
		on(g, dt, FAR, 0.0); n += 1; work += int(f.state in [Digger.State.BLOW, Digger.State.PEER, Digger.State.PICK])
		for q in g.feels: if off.has(q[1]): off[q[1]] = maxf(off[q[1]], (f.pos + f.face * f.len * 0.46).distance_to(q[3])); tip = minf(tip, rad_to_deg(asin(-f.face.y)))
		if g.events.size() and g.events[-1][2] == "blow" and absf(g.events[-1][0] - g.t) < dt * 0.6: count += 1; if at.has(f.spot): soon = minf(soon, g.t - at[f.spot])
		if f.state == Digger.State.BLOW: at[f.spot] = g.t
	check("D5 seed %d" % sd, work > 0.5 * n and count >= 12 and soon > 90 and off.blow < 0.16 and off.bite < 0.07 and tip > 35, "at work %.2f of the time, %d places, the same again after %s s, snout off %s, nose down %.0f" % [float(work) / n, count, snappedf(soon, 1), off, tip])
	g.events.clear(); var her := Vector3(2, 0.8, 9); var near := 1e9
	for k in int(110 / dt):
		var go := her.distance_to(Vector3(0.5, 0.8, 4.2)) > 0.1; if go: her = her.move_toward(Vector3(0.5, 0.8, 4.2), 0.6 * dt)
		on(g, dt, her, 0.6 if go else 0.05); near = minf(near, f.pos.distance_to(her))
	var c: int = g.events.filter(func(e): return e[2] == "blow").size(); var h: int = g.events.filter(func(e): return e[2] == "hole").size()
	check("D6 seed %d" % sd, c >= 4 and near > 1.0 and h == 0, "%d places dug beside her, nearest %.2f m, in its hole %d times" % [c, near, h])
	g.events.clear(); var t0: float = g.t; var goal: Vector3 = f.pos
	for k in int(3 / dt):
		var go := her.distance_to(goal) > 0.4; if go: her = her.move_toward(goal, 3.0 * dt)
		on(g, dt, her, 3.0 if go else 0.0)
	her = Vector3(0, 1, 8); for k in int(60 / dt): on(g, dt, her if k * dt < 20 else FAR, 0.0)
	var first := func(w: String) -> float: var e: Array = g.events.filter(func(e): return e[2] == w); return e[0][0] - t0 if e.size() else 1e9
	var fl: float = first.call("flee"); var ho: float = first.call("hole"); var pe: float = first.call("peep"); var dg: Array = g.events.filter(func(e): return e[2] == "blow" and e[0] - t0 > ho); check("D7 seed %d" % sd, ho - fl < 4 and pe - ho < 20 and dg.size() > 0, "fled at %.1f s, hole %.1f, looks out %.1f, digs again %.1f" % [fl, ho, pe, dg[0][0] - t0 if dg.size() else -1])

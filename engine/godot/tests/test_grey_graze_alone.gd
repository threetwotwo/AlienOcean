## The grazers by themselves (core/m35_lives/graze.gd; sandboxes/grey_graze/PASS.md G1 to G9): five uneven stones on sand, no game. godot --headless --path . --script res://tests/test_grey_graze_alone.gd
extends SceneTree
const Graze := preload("res://core/m35_lives/graze.gd")
const STONES := [Vector3(0, -1.2, 0), Vector3(5, -0.9, 1), Vector3(9, -1.5, 5), Vector3(4, -1.1, 8), Vector3(-2, -0.8, 6)]
const FAR := Vector3(0, 1e6, 0)
var fails := 0
func check(n: String, ok: bool, d: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", n, d]); if not ok: fails += 1
static func ground(x: float, z: float) -> float:
	var y := -2.6
	for c in STONES: var d := Vector2(x - c.x, z - c.z).length(); y = maxf(y, c.y + 0.10 * sin(4.0 * x) * cos(3.0 * z) - 1.1 * pow(d / 1.7, 4.0))
	return y
static func normal(x: float, z: float) -> Vector3: return Vector3(ground(x - 0.02, z) - ground(x + 0.02, z), 0.04, ground(x, z - 0.02) - ground(x, z + 0.02)).normalized()
func make(seed_: int, first := 0) -> RefCounted:
	var g = Graze.new(); var r := RandomNumberGenerator.new(); r.seed = 5; var places := []
	for c in STONES:
		var sp := []
		for k in 90: var a := r.randf() * TAU; var d := sqrt(r.randf()) * 1.1; var x: float = c.x + cos(a) * d; var z: float = c.z + sin(a) * d; sp.append([Vector3(x, ground(x, z), z), normal(x, z)])
		places.append({"c": c, "r": 1.1, "spots": sp})
	var net := Graze.Ground.new(ground); g.floor_y = net.y; g.set_meta("net", net); g.top_y = 0.0; g.setup(places, 20, seed_, {"first": first}); return g
## One visit without her: what they do in `secs`.
func watch(g, secs: float, dt: float) -> Dictionary:
	var graze := 0.0; var all := 0.0; var way := 0.0; var close := 0.0; var lap := 0.0; var pairs := 0.0; var jerk := 0.0; var worst := 0.0; var low := 1e9; var flat := 1e9; var n := 0; var c0 := Vector3.INF; var on := 0.0; var on_n := 0.0; var was := PackedVector3Array(); var bites := 0; var g0: int = g.events.size(); var u := 0; var tilt := 0.0
	for k in int(secs / dt):
		var u0 := Time.get_ticks_usec(); g.step(dt, FAR, 0.0); u += Time.get_ticks_usec() - u0
		for q in g.feels: if q[1] == "bite": bites += 1
		var c := Vector3.ZERO
		for f in g.fish:
			all += dt; c += f.pos / g.fish.size()
			if f.state in [Graze.State.NEAR, Graze.State.PECK]: graze += dt
			if f.state == Graze.State.PECK:
				if absf(f.beat - 0.5) < dt / 0.5 * 0.5:
					worst = maxf(worst, (f.pos + f.face * Graze.MOUTH * f.len).distance_to(f.spot.p)); n += 1
					var a: float = rad_to_deg(asin(clampf(-f.face.dot(f.spot.n), -1, 1))); flat = minf(flat, a); tilt += a
			low = minf(low, f.pos.y - ground(f.pos.x, f.pos.z))
			if f.state != Graze.State.GO and f.state != Graze.State.FLEE: on_n += 1; on += float(Vector2(f.pos.x - g.patches[f.patch].c.x, f.pos.z - g.patches[f.patch].c.z).length() < g.patches[f.patch].r + 1.0)
			for h in g.fish: if h.i > f.i: pairs += 1; close += float(f.pos.distance_to(h.pos) < 0.45 * 0.17); lap += float(f.pos.distance_to(h.pos) < 0.7 * 0.17) * 2.0
			if was.size() == 20 and f.state != Graze.State.PECK: jerk = maxf(jerk, absf(f.body.speed - was[f.i].x) * (1.0 / 30.0) / dt)
		if was.size() != 20: was.resize(20)
		for f in g.fish: was[f.i] = Vector3(f.body.speed, 0, 0)
		if k % int(1.0 / dt) == 0: way += c.distance_to(c0) if c0 != Vector3.INF else 0.0; c0 = c
	var moves := []; var from := -1e9; var last := -1e9; var cnt := 0; var spread := 0.0; var goes := {}
	var evs: Array = g.events.slice(g0); var kept := []      # one that set off, found nobody with it and turned back has begun no move
	for k in evs.size():
		var next := evs.slice(k + 1).filter(func(e): return e[1] == evs[k][1]); if next.is_empty() or next[0][2] != "back": kept.append(evs[k])
	for q in kept:
		if String(q[2]).begins_with("go"):
			if q[0] - last > 9.0:
				if cnt >= 10: moves.append(last - from)
				cnt = 0
			last = q[0]; cnt += 1; if cnt == 3: from = q[0]
			goes[q[2]] = goes.get(q[2], 0) + 1
	if cnt >= 10: moves.append(last - from)
	return {"share": graze / all, "m_min": way / secs * 60.0, "worst": worst, "flat": flat, "tilt": tilt / maxi(n, 1), "low": low, "on": on / maxf(on_n, 1), "close": close / pairs, "lap": lap * dt / all, "jerk": jerk, "moves": moves, "goes": goes, "bites": bites, "ms": u / 1000.0 / int(secs / dt)}
func _init() -> void:
	var s := []; var dbg := "--dbg" in OS.get_cmdline_user_args()
	for sd in [1, 2, 3]: var g_ = make(sd, sd); g_.close_up = sd < 3; var w := watch(g_, 360.0, 1.0 / 30.0); s.append(w); print(w)      # the third as when she is far: fewer turns, no nods
	var all := func(f: Callable) -> bool: return s.all(f)
	check("G1", all.call(func(w): return w.share > 0.45 and w.share < 0.75 and w.m_min > 5.0 and w.m_min < 15.0), "grazing %s of the time, %s m a minute" % [s.map(func(w): return snappedf(w.share, 0.01)), s.map(func(w): return snappedf(w.m_min, 0.1))])
	check("G2", s.slice(0, 2).all(func(w): return w.worst < 0.015 and w.flat >= 30.0 and w.low > 0.03) and s[2].low > 0.0, "mouth %s m off at worst, nose down %s at least, middle %s m over the stone" % [s.map(func(w): return snappedf(w.worst, 0.001)), s.map(func(w): return snappedf(w.flat, 1)), s.map(func(w): return snappedf(w.low, 0.001))])
	check("G3", all.call(func(w): return w.moves.size() >= 3 and w.moves.max() < 12.0 and w.on >= 0.8), "moves (first to last to go, s) %s, on the stone %s" % [s.map(func(w): return w.moves.map(func(x): return snappedf(x, 0.1))), s.map(func(w): return snappedf(w.on, 0.01))])
	check("G4", all.call(func(w): return w.close < 0.01 and w.lap < 0.018), "too near %s, two bodies as one (under 0.7 of a length) %s of a fish's time" % [s.map(func(w): return snappedf(w.close, 0.0001)), s.map(func(w): return snappedf(w.lap, 0.001))])
	# G5 she comes, hangs still by them, and goes along when they move on
	var g = make(4); var her := Vector3(0, -0.6, -8); var frights := 0; var least := 9.0; var share := 0.0; var m := 0
	for k in 30 * 120:
		var n := {}; for f in g.fish: n[f.patch] = n.get(f.patch, 0) + 1
		var at := 0; for q in n: if n[q] > n.get(at, 0): at = q
		var c: Vector3 = g.patches[at].c; var o := her - c; o.y = 0.0; var to: Vector3 = c + o.normalized() * 1.3 + Vector3.UP * 0.6 - her; var v := minf(0.9, maxf(to.length() - 0.3, 0.0) * 1.5); her += to.normalized() * v / 30.0; g.step(1.0 / 30.0, her, v)
		for q in g.feels: frights += int(q[1] == "fright")
		var here := 0
		for f in g.fish: least = minf(least, f.pos.distance_to(her)); here += int(f.pos.distance_to(her) < 3.0)
		if k >= 30 * 12: m += 1; share += here
	check("G5", share / m >= 10.0 and least > 0.35 and frights == 0, "%.1f fish by her on average, nearest %.2f m, %d frights, trust %.2f" % [share / m, least, frights, g.trust])
	# G6 she rushes in
	g = make(5); her = Vector3(0, -0.6, -7); least = 9.0; var late := 0.0; var in_at := {}; var again := -1.0; var bite := 0
	for k in 30 * 60:
		var v := 0.0
		if k > 30 * 8 and her.z < 3.0: v = 3.5; her.z += v / 30.0
		g.step(1.0 / 30.0, her, v); bite = 0
		for q in g.feels: bite += int(q[1] == "bite")
		for f in g.fish:
			least = minf(least, f.pos.distance_to(her)); var d: float = f.pos.distance_to(her)
			if v > 0 and d < 1.6 and not in_at.has(f.i): in_at[f.i] = g.t
			if in_at.has(f.i) and f.state == Graze.State.FLEE and not in_at.has(-f.i - 1): in_at[-f.i - 1] = 1; late = maxf(late, g.t - in_at[f.i])
		if k > 30 * 12 and bite > 0 and again < 0: again = g.t - 10.0
	check("G6", late < 0.5 and least > 0.15 and again > 0 and again < 30.0, "off within %.2f s, nearest %.2f m, a bite again after %.1f s" % [late, least, again])
	# G7 night and morning
	g = make(6); var dark := 0; var dawn := 0; var high := 0.0
	for k in 30 * 160:
		g.night = 1.0 if k > 30 * 20 and k < 30 * 120 else 0.0; g.step(1.0 / 30.0, FAR, 0.0); bite = g.feels.filter(func(q): return q[1] == "bite").size()
		if k > 30 * 60 and k < 30 * 120: dark += bite; for f in g.fish: high = maxf(high, f.pos.y - ground(f.pos.x, f.pos.z))
		if k > 30 * 125: dawn += bite
	check("G7", dark == 0 and dawn > 20 and high < 0.3, "bites in the dark %d, after it %d, highest over the stone %.2f m" % [dark, dawn, high])
	var near := func() -> RefCounted: var q = make(1, 1); q.close_up = true; return q
	var a := watch(near.call(), 180.0, 1.0 / 60.0); var b := watch(near.call(), 180.0, 1.0 / 120.0); var c := watch(near.call(), 180.0, 1.0 / 30.0)
	check("G8", maxf(maxf(a.share, b.share), c.share) - minf(minf(a.share, b.share), c.share) < 0.1 and maxf(s[0].jerk, s[1].jerk) < 0.35, "share %.2f %.2f %.2f, change of speed %.2f" % [c.share, a.share, b.share, maxf(s[0].jerk, s[1].jerk)])
	check("G9", s[0].ms * 0.5 < 0.25 and s[2].ms * 0.5 < 0.15, "20 fish, a tick of the game: %.3f ms near her, %.3f ms far" % [s[0].ms * 0.5, s[2].ms * 0.5]); print("ALL PASS" if fails == 0 else "FAILED"); quit(fails)

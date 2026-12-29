## Grey days test 0.1.0 (23 Dec 2026): the grouper and the moray of sandboxes/grey_days through whole days, without the game. Pass numbers: sandboxes/grey_days/PASS.md, measured by
## tests/days_check.py. Run: godot --headless --path . --script res://tests/test_grey_days_alone.gd -- [--from seed] [--day n] [--hour h] [--secs s] [--who none|come|rush] [--her 0..1] [--unsafe 1: the shark has been at its hole] [--keep 1: leave and come back] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
class Clock:
	var hours := 0.0
	var t := 0.0
class Services:
	var clock := Clock.new()
var o := {"from": 1.0, "day": 9.0, "hour": 5.0, "secs": 2500.0, "hz": 30.0, "who": "none", "her": -1.0, "log": 0.0, "keep": 0.0, "unsafe": 0.0}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_days/profile.json"); rec.days.seed = int(o.from); rec.lives.seed = int(o.from); rec.days.day = int(o.day); rec.hour = o.hour; rec.days.keep = "test_grey_days_%d.json" % OS.get_process_id() if o.keep > 0.0 else ""; rec.visitors = []; rec.schools = []
	if o.her >= 0.0: rec.days.her = o.her
	if o.unsafe > 0.0: rec.days.house = 0.15
	if o.keep > 0.0: OS.set_environment("AO_KEEP", "1"); DirAccess.remove_absolute("user://" + rec.days.keep)
	var r = _run(rec)
	if o.keep > 0.0: r = [r, _run(rec)]; DirAccess.remove_absolute("user://" + rec.days.keep)
	print("RES ", JSON.stringify(r)); quit()

func _run(rec: Dictionary) -> Dictionary:
	var par := Node3D.new(); root.add_child(par); var out := Level.build(par, rec, 2.4); var P = out.plugs.filter(func(n): return n.get("species") == "days")[0]; var L = P.L; var LN = out.plugs.filter(func(n): return n.get("comers") != null)[0]; var S := Services.new()
	var g = L.get_animal("grouper"); var m = L.get_animal("moray"); var dt: float = 1.0 / o.hz; var her := Vector3(0, 1e6, 0); var hv := 0.0; var rows: Array = []; var worst := {"ground": 0.0, "solid": 0.0, "acc": 0.0}; var v0 := Vector3.ZERO; var us := 0; var ul := 0
	var start: Vector3 = Level.world([-14, -2.6, -7], 2.4) if o.who != "none" else her; her = start; var n := int(o.secs / dt); var who0 := {"home": P.days.who.grouper.home if o.unsafe < 1.0 else "hole_before", "her": P.days.who.grouper.her, "day": P.days.day(), "hour": P.days.t}
	for i in n:
		var t: float = i * dt; S.clock.t = t; S.clock.hours = rec.hour + t * float(rec.hours_per_second); hv = 0.0
		if o.who == "come":                      # she comes in along the lane and drifts towards what comes to her, then keeps near it
			var goal: Vector3 = Level.world([-4, -1, -7.2], 2.4) if not g.there and g.state == "meet" else her if g.state in ["meet", "ask"] else g.body.pos + (her - g.body.pos).normalized() * 4.0
			if g.state == "point" and g.partner == L: goal = g.at.c + Vector3.UP * (float(g.at.h) + 0.8) + (her - g.at.c).normalized() * 1.2
			hv = minf(0.9, goal.distance_to(her) * 0.7); her += (goal - her).normalized() * hv * dt
		elif o.who == "rush": hv = 3.4; her += (g.body.pos - her).normalized() * minf(hv * dt, maxf(0.0, g.body.pos.distance_to(her) - 0.8))
		L.stage.eye = her; L.stage.look = (g.body.pos - her).normalized(); L.station_taken = LN.big_guest() != null
		for id in P.big: P.big[id].brain.step(dt, her, hv)
		var u := Time.get_ticks_usec(); L.step(dt, her, hv); ul += Time.get_ticks_usec() - u; u = Time.get_ticks_usec(); P.plug_tick(dt, S); us += Time.get_ticks_usec() - u
		var th: Array = L.threats()
		if i % 2 == 0:
			for h in L.heads: h.colony.threats = th.filter(func(q): return h.colony.middle.distance_to(q.pos) < float(q.reach) * 1.3 + h.colony.spread + 1.0); h.colony.step(dt * 2, her, hv)
		for q in [g, m]:
			var low: float = out.height.call(q.body.pos.x, q.body.pos.z) + 0.05 - q.body.pos.y
			if low > worst.ground: worst.ground = low; worst.ground_at = "%s %s %s" % [q.sp, q.state, q.body.pos.snapped(Vector3.ONE * 0.1)]
		for s in L.solids:
			var c := Vector2(g.body.pos.x - s.c.x, g.body.pos.z - s.c.z).length(); var y: float = g.body.pos.y - s.c.y
			if y < float(s.h) - 0.1 and y > float(s.lo) and float(s.r) - c > worst.solid: worst.solid = float(s.r) - c; worst.solid_at = "%s %s" % [g.state, [s.c, s.r, s.h, y]]
		if i > 3 and not g.state in ["rush", "strike", "hide"]:
			var ac: float = (g.body.vel - v0).length() / dt
			if ac > worst.acc: worst.acc = ac; worst.acc_at = "%s %.1f" % [g.state, t]
		v0 = g.body.vel
		if i % int(o.hz * 2.0) == 0:
			var d: Dictionary = P.days.who.grouper; var e: Dictionary = P.days.who.moray
			rows.append({"h": snappedf(P.days.t, 0.01), "l": P.days.light(), "act": d.act, "state": g.state, "doing": g.doing, "home": snappedf(g.body.pos.distance_to(g.home), 0.1), "hole": d.home, "p": [snappedf(g.body.pos.x, 0.1), snappedf(-g.body.pos.z, 0.1), snappedf(g.body.pos.y - 2.4, 0.1)], "mact": e.act, "mstate": m.state, "mhome": snappedf(m.body.pos.distance_to(m.home), 0.1), "her": snappedf(d.her, 0.01), "far": snappedf(g.body.pos.distance_to(her), 0.1), "plan": P.near.plans[g].told})
	if o.log > 0.0:
		var last := ""
		for r in rows:
			var s := "%s | %s | %s" % [r.act, r.state, r.doing]
			if s != last: print("%6.2f %s  %s  %s" % [fmod(r.h, 24.0), r.l, s, r.p]); last = s
		for e in L.events: if e[1] in ["grouper", "moray"]: print("  %5.0f %s %s %s %s" % e)
	var out_ := {"rows": rows, "near": L.events.filter(func(e): return e[1] in ["grouper", "moray"]), "life": P.days.events.filter(func(e): return e[0] >= who0.hour), "tale": P.away, "worst": worst, "ms": us / 1000.0 / n, "ms_lives": ul / 1000.0 / n, "start": who0, "end": {"her": P.days.who.grouper.her, "home": P.days.who.grouper.home}}
	P.save(); par.free(); return out_

## Grey days, the big ones 0.1.0 (23 Dec 2026): the old turtle and the shark of sandboxes/grey_days, without the game. Pass numbers: sandboxes/grey_days/PASS.md round 2, measured by
## tests/comers_check.py. Run: godot --headless --path . --script res://tests/test_grey_comers.gd -- [--from seed] [--day n] [--hour h] [--secs s] [--who none|still|rush] [--of turtle|shark] [--house 0..1] [--log 1]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
class Clock:
	var hours := 0.0
	var t := 0.0
class Services:
	var clock := Clock.new()
var o := {"from": 1.0, "day": 10.0, "hour": 7.0, "secs": 450.0, "hz": 30.0, "who": "none", "of": "shark", "log": 0.0, "house": -1.0, "room": 0.0}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] in ["--who", "--of"] else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_days/profile.json"); rec.days.seed = int(o.from); rec.lives.seed = int(o.from); rec.days.day = int(o.day); rec.hour = o.hour; rec.days.keep = ""; rec.visitors = []; rec.schools = []
	if o.house >= 0.0: rec.days.house = o.house
	var par := Node3D.new(); root.add_child(par); var out := Level.build(par, rec, 2.4); var P = out.plugs.filter(func(n): return n.get("species") == "days")[0]; var LN = out.plugs.filter(func(n): return n.get("comers") != null)[0]
	var L = P.L; var S := Services.new(); var g = L.get_animal("grouper"); var dt: float = 1.0 / o.hz; var her := Vector3(0, 1e6, 0); var hv := 0.0; var rows: Array = []; var us := 0; var n := int(o.secs / dt); var from: float = P.days.t
	var worst := {}; var v0 := {}; var was := {}; var pops: Array = []; var gaps: Array = []; var made := -1.0; var said := 0; var worth := float(P.days.who.grouper.holes.get(P.days.who.grouper.home, 1.0)); var home0: String = P.days.who.grouper.home
	for id in P.big: worst[id] = {"ground": 0.0, "acc": 0.0, "v": 0.0}; v0[id] = Vector3.ZERO; was[id] = 0
	for i in n:
		var t: float = i * dt; S.clock.t = t; S.clock.hours = rec.hour + t * float(rec.hours_per_second); hv = 0.0
		var star = P.big[o.of].brain
		if o.who != "none" and star.state != 0:
			if her.y > 1e5: her = (star.spot if star.spot != Vector3.INF else star.pos) + star.face * 6.0; her.y = maxf(her.y + 0.6, out.height.call(her.x, her.z) + 1.0)      # she hangs by its way
			if o.who == "rush" and t > 60.0 and t < 85.0: hv = 3.4; her += (star.pos - her).normalized() * minf(hv * dt, maxf(0.0, star.pos.distance_to(her) - 0.8))
		if o.room > 0.0:                          # the old turtle comes while the grouper is on the station
			if i == 1: P.days.who.grouper.itch = 0.95; P.days.who.grouper.until = P.days.t; P.days.who.grouper.waited = 1e9; P.days.who.grouper.hunger = 0.1
			if o.room < 2.0 and g.state == "cleaned" and g.t > 4.0:
				o.room = 2.0; P.days.who.turtle.itch = 0.9; P.days._do(P.days.who.turtle, "is cleaned", "station", 0.6); var tb = P.big.turtle.brain; tb.start(LN.lives.station + Vector3(-9, 3, 2))
		L.stage.eye = her; L.station_taken = LN.big_guest() != null; L.step(dt, her, hv)
		var u := Time.get_ticks_usec()
		for id in P.big: P.big[id].brain.step(dt, her, hv)
		P.plug_tick(dt, S); us += Time.get_ticks_usec() - u
		if i % 2 == 0: for h in L.heads: h.colony.step(dt * 2, her, hv)
		for id in P.big:
			var b = P.big[id].brain; var w: Dictionary = worst[id]
			if (b.state == 0) != (was[id] == 0) and i > 0: pops.append([id, snappedf(t, 0.1), snappedf(b.edge.distance_to(her) if b.state != 0 else (v0[id + "_p"] as Vector3).distance_to(her), 0.1)])
			if b.state != 0 and was[id] != 0:
				var low: float = out.height.call(b.pos.x, b.pos.z) + 0.1 - b.pos.y
				if low > w.ground: w.ground = low; w.ground_at = "%s %.1f %s" % [b.act, t, b.pos.snapped(Vector3.ONE * 0.1)]
				w.v = maxf(w.v, b.vel.length())
				var ac: float = (b.vel - v0[id]).length() / dt
				if ac > w.acc: w.acc = ac; w.acc_at = "%s %.1f" % [b.act, t]
			was[id] = b.state; v0[id] = b.vel if b.state != 0 else Vector3.ZERO; v0[id + "_p"] = b.pos
		while said < L.events.size():
			if L.events[said][2] == "makes room for": made = t
			said += 1
		if made >= 0.0 and t - made >= 6.0: gaps.append(snappedf(g.body.pos.distance_to(LN.lives.station), 0.1)); made = -1.0
		if i % int(o.hz) == 0:
			var r := {"t": t, "h": snappedf(P.days.t, 0.01), "l": P.days.light(), "g": g.state, "gdo": g.doing, "gat": snappedf(g.body.pos.distance_to(g.home), 0.1), "wants": L.station_taken}
			for id in P.big: var b = P.big[id].brain; r[id] = [P.days.who[id].act, P._is_here(P.days.who[id].to if P.days.who[id].to != "" else P.days.who[id].at), b.state, b.there, snappedf(b.pos.distance_to(her), 0.1), [snappedf(b.pos.x, 0.1), snappedf(-b.pos.z, 0.1), snappedf(b.pos.y - 2.4, 0.1)], P.big[id].node.on_way if not b.there else P.big[id].node.doing, snappedf(b.trust, 0.01)]
			rows.append(r)
	if o.log > 0.0:
		var last := {}
		for r in rows:
			for id in P.big:
				var s := "%s %s %s" % [r[id][0], ["AWAY", "coming", "there", "leaving"][r[id][2]], r[id][6]]
				if s != last.get(id): print("%6.2f %4.0f %s: %s %s" % [fmod(r.h, 24.0), r.t, id, s, r[id][5]]); last[id] = s
		for e in L.events: if e[1] in ["grouper", "shark"]: print("  %5.0f %s %s %s %s" % e)
		for id in P.big: print(id, " ", P.big[id].brain.events)
	var life: Array = P.days.events.filter(func(e): return e[0] >= from)
	print("RES ", JSON.stringify({"o": o, "rows": rows, "near": L.events.filter(func(e): return e[1] in ["grouper", "shark"]), "life": life, "big": {"turtle": P.big.turtle.brain.events, "shark": P.big.shark.brain.events}, "worst": worst, "pops": pops, "gaps": gaps, "ms": us / 1000.0 / n, "worth": [worth, float(P.days.who.grouper.holes.get(home0, 1.0))], "home": [home0, P.days.who.grouper.home]})); quit()

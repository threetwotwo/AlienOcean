## Lives test 0.1.0: core/m35_lives without a game: the grey garden's corals and fish, many seeds, a visitor who is absent, calm or rushing.
## Run: godot --headless --path . --script res://tests/test_grey_lives_alone.gd -- [--seeds n] [--secs s] [--hz h] [--who none|calm|rush|friend] [--log]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const LivesNode := preload("res://blockout/blockout_lives.gd")
class Reg:
	var kinds := {}
var o := {"seeds": 12, "secs": 600.0, "hz": 30, "who": "none", "from": 1, "stage": 1, "t0": 0.0, "t1": 1e9}
var dump := ""                          # --dump file: ten pictures a second of where all are, what they sense and the scent (for drawing a map of it)
var log_ := false
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--log": log_ = true
		elif a[i] == "--dump": dump = a[i + 1]
		elif a[i].begins_with("--"): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_lives/profile.json"); var res: Array = []
	for s in int(o.seeds):
		rec.lives.seed = int(o.from) + s
		var par := Node3D.new(); root.add_child(par); var sh: Array = rec.shapes; var out := Level.build(par, rec, 2.4)
		res.append(_run(out.plugs[-1] if out.plugs[-1].get("skins") != null else out.plugs.filter(func(n): return n.get("skins") != null)[0], out))
		par.free()
	print("RES ", JSON.stringify(res)); quit()

var _rows: Array = []
func _run(node, out: Dictionary) -> Dictionary:
	var L = node.lives; var dt := 1.0 / float(o.hz); var her := Vector3(0, 1e6, 0); var hv := 0.0
	var colonies: Array = out.plugs.filter(func(n): return n.get("sim") != null and n.get("skins") == null)
	var g = L.get_animal("grouper"); var m = L.get_animal("moray"); var worst := {"ground": 0.0, "solid": 0.0, "acc": 0.0, "turn": 0.0}; var states := {}; var us := 0; var samples: Array = []
	var v0: Dictionary = {}; var track: Array = []; var n := int(float(o.secs) / dt); her = Vector3(12, -3.0, 12)
	for i in n:
		var t := i * dt
		match String(o.who):
			"none": her = Vector3(0, 1e6, 0)
			"calm", "friend":       # keeps five metres off the grouper and drifts after it; a friend looks into the coral it points at
				var goal: Vector3 = g.body.pos + (her - g.body.pos).normalized() * 4.5
				if o.who == "friend" and g.state == "point" and g.partner == L: goal = g.at.c + Vector3.UP * (float(g.at.h) + 0.8) + (her - g.at.c).normalized() * 1.2
				if g.state == "ask" and g.partner == L: goal = her       # it comes to her: she keeps still
				var d := goal - her; hv = minf(1.05, d.length() * 0.8); her += d.normalized() * hv * dt
			"rush":
				var d2: Vector3 = g.body.pos - her; hv = 3.4; her += d2.normalized() * minf(hv * dt, maxf(0.0, d2.length() - 0.8))
		L.stage.on = int(o.stage) == 1; L.stage.eye = her; L.stage.look = (g.body.pos - her).normalized()
		var u0 := Time.get_ticks_usec()
		L.step(dt, her, hv)
		var th: Array = L.threats(); us += Time.get_ticks_usec() - u0
		for h in L.heads: h.colony.threats = th.filter(func(q): return h.colony.middle.distance_to(q.pos) < float(q.reach) * 1.3 + h.colony.spread + 1.0)
		for h in L.heads: h.colony.step(dt, her, hv)
		states[g.state] = float(states.get(g.state, 0.0)) + dt
		for q in L.animals:
			var fl: float = out.height.call(q.body.pos.x, q.body.pos.z); worst.ground = maxf(worst.ground, fl + 0.05 - q.body.pos.y)
			if q.sp == "grouper":
				for s in L.solids:
					var c := Vector2(q.body.pos.x - s.c.x, q.body.pos.z - s.c.z).length()
					if q.body.pos.y < s.c.y + float(s.h) - 0.1 and q.body.pos.y > s.c.y + float(s.lo) and c < float(s.r) - 0.15: 
						if log_ and float(s.r) - c > worst.solid: print("   IN %.2f t %.1f %s solid %s r %.2f h %.2f at %s" % [float(s.r) - c, t, q.state, s.c, s.r, s.h, q.body.pos])
						worst.solid = maxf(worst.solid, float(s.r) - c)
			if v0.has(q): worst.acc = maxf(worst.acc, (q.body.vel - v0[q]).length() / dt if q.sp == "grouper" and q.state in ["roam", "guide", "queue", "cleaned", "point", "ask"] else 0.0)
			if log_ and v0.has(q) and q.sp == "grouper" and (q.body.vel - v0[q]).length() / dt > 9.0 and q.state in ["roam", "guide", "queue", "cleaned", "point", "ask"]: print("   acc %.1f %s t %.1f in %.2f  %s v0 %s v %s" % [(q.body.vel - v0[q]).length() / dt, q.state, t, q.t, q.body.pos, v0[q], q.body.vel])
			v0[q] = q.body.vel
		if dump != "" and i % int(float(o.hz) / 10.0) == 0 and t >= float(o.t0) and t <= float(o.t1):
			var row := {"t": t, "a": [], "puffs": L.scent.puffs.map(func(q): return [snappedf(q.p.x, 0.01), snappedf(-q.p.z, 0.01), snappedf(q.age, 0.1)]), "bolt": [L.bolt.pos.x, -L.bolt.pos.z] if not L.bolt.is_empty() else [], "her": [her.x, -her.z] if o.who != "none" else []}
			for q in L.animals: row.a.append({"sp": q.sp, "p": [q.body.pos.x, -q.body.pos.z, q.body.pos.y - 2.4], "yaw": q.body.yaw, "state": q.state, "doing": q.doing, "smell": q.smell, "sees": q.mind.known.keys().filter(func(k): return q.mind.aware(k)).map(func(k): return k if k is String else k.sp), "body": Array(q.body.trail).slice(0, 34, 3).map(func(v): return [v.x, -v.z])})
			_rows.append(row)
		if i % int(float(o.hz)) == 0: samples.append([snappedf(t, 1), g.state, m.state, snappedf(g.body.pos.x, 0.1), snappedf(-g.body.pos.z, 0.1), snappedf(g.body.pos.y - 2.4, 0.1), snappedf(m.body.pos.x, 0.1), snappedf(-m.body.pos.z, 0.1), snappedf(m.body.pos.y - 2.4, 0.1), snappedf(m.smell, 0.001), snappedf(m.smelt_t, 0.1), L.scent.puffs.size(), snappedf(m.mind.known[g].aw, 0.01), snappedf(g.mind.known[m].aw, 0.01)])
	if dump != "":
		FileAccess.open(dump, FileAccess.WRITE).store_string(JSON.stringify({"rows": _rows, "events": L.events, "solids": L.solids.map(func(q): return [q.c.x, -q.c.z, q.r, q.h]), "heads": L.heads.map(func(h): return [h.c.x, -h.c.z, h.r, h.name]), "station": [L.station.x, -L.station.z], "current": [L.scent.current.x, -L.scent.current.z]}))
	if log_:
		for e in L.events: print("  ", e)
		for s in samples: print("   s ", s)
	return {"events": L.events, "states": states, "worst": worst, "ms": us / 1000.0 / n, "trust": g.trust, "fed": [g.fed, m.fed], "path": samples}

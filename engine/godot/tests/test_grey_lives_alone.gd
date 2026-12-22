## Lives test 0.1.0: core/m35_lives without a game: the grey garden's corals and fish, many seeds, a visitor who is absent, calm or rushing.
## Run: godot --headless --path . --script res://tests/test_grey_lives_alone.gd -- [--seeds n] [--secs s] [--hz h] [--who none|calm|rush|friend] [--log]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const LivesNode := preload("res://blockout/blockout_lives.gd")
class Reg:
	var kinds := {}
var o := {"seeds": 12, "secs": 600.0, "hz": 30, "who": "none", "from": 1, "stage": 1, "t0": 0.0, "t1": 1e9, "star": "grouper"}      # star: whom the visitor follows
var dump := ""                          # --dump file: ten pictures a second of where all are, what they sense and the scent (for drawing a map of it)
var log_ := false
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--log": log_ = true
		elif a[i] == "--dump": dump = a[i + 1]
		elif a[i].begins_with("--"): o[a[i].substr(2)] = a[i + 1] if a[i] in ["--who", "--star"] else float(a[i + 1])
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
	var g = L.get_animal("grouper"); var st = L.get_animal(String(o.star)); var T = L.table; var tab: Array = []; var m = L.get_animal("moray"); var worst := {"ground": 0.0, "solid": 0.0, "acc": 0.0, "turn": 0.0}; var states := {}; var us := 0; var samples: Array = []
	var v0: Dictionary = {}; var v1: Dictionary = {}; var track: Array = []; var n := int(float(o.secs) / dt); her = Vector3(12, -3.0, 12)
	for i in n:
		var t := i * dt
		match String(o.who):
			"none": her = Vector3(0, 1e6, 0)
			"calm", "friend":       # keeps five metres off the grouper and drifts after it; a friend looks into the coral it points at
				var goal: Vector3 = st.body.pos + (her - st.body.pos).normalized() * 4.5 + (Vector3.UP * 0.3 if st != g else Vector3.ZERO)
				if o.who == "friend" and g.state == "point" and g.partner == L: goal = g.at.c + Vector3.UP * (float(g.at.h) + 0.8) + (her - g.at.c).normalized() * 1.2
				if g.state == "ask" and g.partner == L: goal = her       # it comes to her: she keeps still
				var d := goal - her; hv = minf(1.05, d.length() * 0.8); her += d.normalized() * hv * dt
			"stir":         # she swims in rings low over the sand
				if t < 1.0: her = L.table.sand[-1].c + Vector3(2, 0.7, 0)
				var c2: Vector3 = L.table.sand[-1].c; var n2 := c2 + Vector3(cos(t * 0.4), 0, sin(t * 0.4)) * 2.0 + Vector3.UP * 0.7; hv = n2.distance_to(her) / dt; her = n2
			"rush":
				var d2: Vector3 = st.body.pos - her; hv = 3.4; her += d2.normalized() * minf(hv * dt, maxf(0.0, d2.length() - 0.8))
		L.stage.on = int(o.stage) == 1; L.stage.eye = her; L.stage.look = (st.body.pos - her).normalized()
		var u0 := Time.get_ticks_usec()
		L.step(dt, her, hv)
		var th: Array = L.threats(); us += Time.get_ticks_usec() - u0
		for h in L.heads: h.colony.threats = th.filter(func(q): return h.colony.middle.distance_to(q.pos) < float(q.reach) * 1.3 + h.colony.spread + 1.0)
		for h in L.heads: h.colony.step(dt, her, hv)
		states[g.state] = float(states.get(g.state, 0.0)) + dt
		for q in L.animals:
			var fl: float = out.height.call(q.body.pos.x, q.body.pos.z); 
			if log_ and fl + 0.05 - q.body.pos.y > worst.ground: print("   LOW %.2f t %.2f %s %s at %s" % [fl + 0.05 - q.body.pos.y, t, q.sp, q.state, q.body.pos])
			worst.ground = maxf(worst.ground, fl + 0.05 - q.body.pos.y)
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
		if T != null:
			for q in [T.ray, T.big]:
				var fl2: float = out.height.call(q.body.pos.x, q.body.pos.z); worst["low_" + q.sp] = maxf(worst.get("low_" + q.sp, -9.0), fl2 - q.body.pos.y); if v1.has(q): worst["acc_" + q.sp] = maxf(worst.get("acc_" + q.sp, 0.0), (q.body.vel - v1[q]).length() / dt if q.state != "off" else 0.0)
				v1[q] = q.body.vel
			for f in T.small: worst["low_small"] = maxf(worst.get("low_small", -9.0), out.height.call(f.pos.x, f.pos.z) - f.pos.y)
			if i % int(float(o.hz)) == 0:
				var at: Array = T.small.filter(func(f): return f.state == "table" and f.of == "ray").map(func(f): return snappedf(f.pos.distance_to(T.ray.body.pos), 0.01))
				tab.append([snappedf(t, 1), T.ray.state, T.big.state, at, T.small.filter(func(f): return f.state == "go").size(), T.small.filter(func(f): return f.state == "table" and f.of == "her").size(), snappedf(T.ray.want.hunger, 0.01), snappedf(T.big.want.hunger, 0.01), snappedf(T.ray.body.pos.distance_to(her), 0.1), T._sand_at(T.ray.body.pos, 0.5) != null])
	if dump != "":
		FileAccess.open(dump, FileAccess.WRITE).store_string(JSON.stringify({"rows": _rows, "events": L.events, "solids": L.solids.map(func(q): return [q.c.x, -q.c.z, q.r, q.h]), "heads": L.heads.map(func(h): return [h.c.x, -h.c.z, h.r, h.name]), "station": [L.station.x, -L.station.z], "current": [L.scent.current.x, -L.scent.current.z]}))
	if log_:
		for e in L.events: print("  ", e)
		for s in samples: print("   s ", s)
	return {"events": L.events, "states": states, "worst": worst, "ms": us / 1000.0 / n, "trust": g.trust, "fed": [g.fed, m.fed], "path": samples, "table": {"rows": tab, "bouts": T.bouts, "pits": T.pits.map(func(q): return [snappedf(q.p.x, 0.1), snappedf(-q.p.z, 0.1), snappedf(q.t, 0.1), snappedf(q.r, 0.01)]), "eaten": T._eaten, "trust": [T.ray.trust, T.big.trust]} if T != null else {}}

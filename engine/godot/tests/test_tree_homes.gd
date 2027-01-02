## Tree homes in the game 0.1.0 (ecosystem thread, 27 Dec 2026): a visitor to who lives at the feet of the two leaning trees (sandboxes/grey_tree_homes), through the game's own input and her own camera. T1 to T4 of PASS.md there.
##   calm     swims slowly up to each home, hangs still before it and looks       rushed   goes at each at full speed
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_tree_homes.gd -- --who calm|rushed --secs 200 [--out x.json]
extends "res://tests/test_grey_garden.gd"
var HOMES := {      # where she stops, level metres; how near she is meant to be to see it
	"roots": [[[41.0, 6.5, -18.4], [34.0, 8.2, -19.4], [31.7, 7.1, -20.2]], 1.9]}      # (27 Dec: today's trees stay, so one home at the violet roots; the hawkfish, the squirrelfish, the sergeant major and the clownfish wait for places of their own)
var WHO := {"shrimps": "roots"}
var seen_s := {}; var contact := {}; var looks := {}; var fear := {}; var near_ := {}; var nearest := {}; var biggest := {}; var log_ := []; var _ball := PhysicsShapeQueryParameters3D.new()
func _record() -> String: return "res://sandboxes/grey_tree_homes/%s.json" % ("batfish" if _bats() else "profile")
func _bats() -> bool: return "--batfish" in OS.get_cmdline_user_args()      # the round of the batfish instead: she waits beside their gate
func _initialize() -> void:
	if _bats(): HOMES = {"round": [[[40.6, 4.2, -18.8]], 2.0]}; WHO = {"batfish": "round"}
	super._initialize()
func _p3(q: Array) -> Vector3: return w(q[0], q[1], q[2])
func _plug(what: String):
	for n in g.level.plugs.filter(func(q): return is_instance_valid(q)):
		match what:
			"batfish": if n.get("round_") != null: return n
			"shrimps": if n.get("duo") != null: return n
			"clownfish": if n.get("family") != null: return n
			_: if n.get("mind") != null and String(n.rec.get("mind", "")) == {"hawkfish": "perch", "squirrelfish": "shade", "sergeant": "nest"}[what]: return n
	return null
func _fish(what: String) -> Array: var n = _plug(what); return [] if n == null else n.round_.fish if what == "batfish" else n.duo.fish if what == "shrimps" else n.family.fish if what == "clownfish" else n.mind.fish
func _calm() -> Array:
	var l := []
	for h in HOMES:
		l.append(["mark", h])
		for q in HOMES[h][0]: l.append(["go", _p3(q), 0.3 if q == HOMES[h][0][-1] else 0.35, 0.6 if q == HOMES[h][0][-1] else 1.5])
		l.append(["look_home", h, 32.0 if h != "round" else 75.0]); if h == "round": l.append(["along", 50.0])
		l.append(["mark", h + " done"])
	l.append(["end"]); return l
func _rushed() -> Array:
	var l := []
	for h in HOMES:
		l.append(["mark", h])
		for q in HOMES[h][0]: l.append(["go", _p3(q), 2.0, 0.6 if q == HOMES[h][0][-1] else 2.0])
		l.append(["look_home", h, 3.0]); l.append(["mark", h + " done"]); l.append(["go", _p3([44, 8, -15]), 1.0, 3.0])
	l.append(["end"]); return l
func _at_home(h: String) -> Vector3:
	var c := Vector3.ZERO; var n := 0;
	if h == "round": var l := _fish("batfish"); l.sort_custom(func(a, b): return a.pos.distance_to(g.girl.eye_point()) < b.pos.distance_to(g.girl.eye_point())); return l[0].pos
	for k in WHO: if WHO[k] == h: for f in _fish(k): c += f.pos; n += 1
	return c / maxi(n, 1)
func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or plan[i][0] not in ["look_home", "along"]: return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0
	if plan[i][0] == "along":            # behind them, at their pace
		var R = _plug("batfish").round_; var e := _aim(inp, R.at(R.c + 0.4) - Vector3.UP * 0.1, 0.5); var on: float = (R.at(R.c - 1.8) - g.girl.centre()).dot(R._dir(R.c)); inp.move = Vector2(0, clampf(0.17 + 0.25 * on, 0.0, 0.4) * (1.0 if e < 0.8 else 0.4))
		if not R._in.is_empty(): inp.move = Vector2.ZERO      # she lets them go first, and looks after them
		if step_t > float(plan[i][1]): _next()
		return inp
	if _bats() and who == "calm" and _plug("batfish").round_.events.any(func(q): return q[1] == "leads on"): _next("they lead on"); return inp
	_aim(inp, _at_home(plan[i][1]) if not _bats() or _plug("batfish").round_.state != 4 else _plug("batfish").round_._ring, 0.5); if step_t > float(plan[i][2]): _next()
	return inp
var ring := {"look": {}, "rest": 0.0, "from": -1.0, "five": 0.0, "pair": 9.0, "near": 9.0, "near_ring": 9.0, "near_at": "", "cam": 9.0, "gate": 0}
func _ring_row() -> void:            # R1 to R5: how they look her over
	var R = _plug("batfish").round_; var cam: Camera3D = g.cam; var v := cam.get_viewport().get_visible_rect().size; var n := 0
	if plan[mini(i, plan.size() - 1)][0] == "look_home" and ring.rest == 0.0: ring.rest = g.clock.t
	if R.state == 4 and ring.from < 0.0: ring.from = g.clock.t - float(ring.rest)
	for a in R.fish.size():
		var p: Vector3 = R.fish[a].pos
		for b in a: if R.fish[b].pos.distance_to(p) < 0.25 or g.clock.t > 15.0: ring.pair = minf(ring.pair, R.fish[b].pos.distance_to(p))
		var dn: float = p.distance_to(g.girl.centre()); if dn < ring.near: ring.near = dn; ring.near_at = "%.0f s, state %d, she at %.1f m/s" % [g.clock.t, R.state, g.services.actors.player().pace]
		if R.state == 4: ring.near_ring = minf(ring.near_ring, dn)
		ring.cam = minf(ring.cam, p.distance_to(cam.global_position)); if cam.is_position_behind(p): continue
		var u := cam.unproject_position(p); if Rect2(Vector2.ZERO, v).has_point(u) and cam.global_position.distance_to(p) < 6.0 and g.services.world.ray(cam.global_position, p + (cam.global_position - p).normalized() * 0.07).is_empty(): n += 1
	if R.state == 4 and n >= 5: ring.five += 0.1
	if R._guest != null:
		var e: Vector3 = g.girl.eye_point() - R._guest.pos
		if e.length() < 1.8 and e.normalized().dot(R._guest.face) > 0.8: ring.look[R._seen] = ring.look.get(R._seen, 0.0) + 0.1
	if plan[mini(i, plan.size() - 1)][0] == "along" and absf(R._gap(R.c, R.gate)) < 0.6: ring.gate = maxi(ring.gate, R.fish.filter(func(f): return f.pos.distance_to(g.girl.centre()) < 3.0).size())
func _row() -> Array:
	if _bats(): _ring_row()
	var cam: Camera3D = g.cam; var v := cam.get_viewport().get_visible_rect().size; var her: Vector3 = g.girl.centre()
	for k in WHO:
		var one := 0.0
		for f in _fish(k):
			looks[k] = looks.get(k, 0) + 1; nearest[k] = minf(nearest.get(k, 99.0), f.pos.distance_to(g.girl.eye_point()))
			if k in ["squirrelfish", "sergeant", "clownfish", "batfish"]:      # the middle of a fish that swims is never within a finger's breadth of the wood, unless it rubs on it
				if _ball.shape == null: var b := SphereShape3D.new(); b.radius = 0.02; _ball.shape = b; _ball.collision_mask = 1
				_ball.exclude = _plug(k).own_bodies() if k == "clownfish" else [] as Array[RID]; _ball.transform.origin = f.pos; if not g.get_world_3d().direct_space_state.intersect_shape(_ball, 1).is_empty(): contact[k] = contact.get(k, 0) + 1; if contact[k] < 4: log_.append("%s in the wood at %s, %.1f s" % [k, f.pos, g.clock.t])
			if f.quiet < 0.09 and k != "clownfish" or k == "clownfish" and f.state == 8 and f.quiet < 0.09: fear[k] = fear.get(k, 0) + 1
			var p: Vector3 = f.pos; if cam.is_position_behind(p): continue
			var u := cam.unproject_position(p); if u.x < 0 or u.y < 0 or u.x > v.x or u.y > v.y or cam.global_position.distance_to(p) > 14.0: continue
			if not g.services.world.ray(cam.global_position, p + (cam.global_position - p).normalized() * 0.07).is_empty(): continue
			var tall: float = {"hawkfish": 0.15, "squirrelfish": 0.3, "shrimps": 0.09, "sergeant": 0.17, "clownfish": f.get("len") if k == "clownfish" else 0.0, "batfish": 0.45}[k]; one = maxf(one, tall / cam.global_position.distance_to(p) / (2.0 * tan(deg_to_rad(cam.fov) / 2.0)) * 1080.0)
		if one > (30.0 if k != "shrimps" else 18.0): seen_s[k] = seen_s.get(k, 0.0) + 0.1; biggest[k] = maxf(biggest.get(k, 0.0), one)
	return []
func _finish() -> void:
	var bad := 0; var say := func(id: String, ok: bool, what: String) -> int: print("%s %s %s: %s" % ["PASS" if ok else "FAIL", id, who, what]); return int(not ok)
	for k in WHO:
		var s: float = seen_s.get(k, 0.0)
		if who == "calm": bad += say.call("T1 " + k, s >= (8.0 if k != "batfish" else 10.0), "in her picture and larger than %d of 1080 dots for %.0f s, %.0f dots at most; nearest %.1f m" % [30 if k != "shrimps" else 18, s, biggest.get(k, 0.0), nearest.get(k, 99.0)])
		bad += say.call("T2 " + k, contact.get(k, 0) <= 0.002 * looks.get(k, 1) and looks.get(k, 0) > 0, "in the wood in %d of %d looks" % [contact.get(k, 0), looks.get(k, 0)])
		if who == "calm": bad += say.call("T3 " + k, fear.get(k, 0) == 0, "%d frights" % fear.get(k, 0))
		elif k != "batfish": bad += say.call("T3 " + k, fear.get(k, 0) > 0, "%d frights" % fear.get(k, 0))
	if _bats() and who == "calm":
		bad += say.call("R1", ring.from >= 0.0 and ring.from <= 60.0, "the ring begins %.0f s after she came to rest" % ring.from); bad += say.call("R2", ring.five >= 12.0 and biggest.get("batfish", 0.0) > 120.0, "five or more of them in her picture for %.0f s of it, the largest %.0f dots" % [ring.five, biggest.get("batfish", 0.0)])
		bad += say.call("R3", ring.near_ring >= 1.0 and ring.near >= 0.7, "nearest to her %.2f m while they look her over, %.2f m on the whole visit (%s), nearest to the camera %.2f m" % [ring.near_ring, ring.near, ring.near_at, ring.cam]); bad += say.call("R4", ring.pair >= 0.25, "nearest to each other %.2f m" % ring.pair); bad += say.call("R5", ring.gate >= 3, "%d of them within 3 m of her at the gate" % ring.gate); bad += say.call("R6", ring.look.values().filter(func(q): return q >= 1.5).size() >= 2, "they look at her, one after another, for %s s" % [ring.look.values()]); print("what they did ", _plug("batfish").round_.events)
	var ms := {}; for k in WHO: var n = _plug(k); if n != null and n.get("ticks") != null and n.ticks > 0: ms[k] = snappedf(n.tick_ms / n.ticks, 0.001)
	var all := 0.0; for k in ms: all += ms[k]
	bad += say.call("T4", all < 0.6, "%.2f ms a tick" % all)
	print("ms a tick ", ms); for q in log_: print("  ", q)
	print("marks ", marks); print("ALL PASS" if bad == 0 else "FAILED %d" % bad); super._finish()

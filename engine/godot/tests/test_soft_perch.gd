## Soft perch test 0.1.0: a small animal's seat on a soft one (adapters/godot/soft_perch.gd, blockout/blockout_perch.gd): the porcelain crab on the clownfish family's anemone, a minute of the lagoon's current under it, then a rush, then the anemone folds in.
##   SP1 every foot stands on an arm, and no arm goes through its shell or its claws   SP2 in the current each foot stays on its own arm (3 mm), and the arms stay off it   SP3 it never leaves its seat (its shuffle and nothing more)
##   SP4 it draws down when she rushes at it and when the anemone folds in, and comes up again   SP5 what it costs a tick   SP6 the arms' curve here is the shader's: the same numbers
## Run: godot --headless --path . --script res://tests/test_soft_perch.gd   Planted faults: -- --fault still (it does not ride with the arms), -- --fault low (it sits on the bare skin)
extends SceneTree
class Host extends Node3D:
	var soft: SoftLife; var movers = preload("res://adapters/godot/leaf_movers.gd").new()
var bad := 0; var n := 0
func _say(ok: bool, what: String) -> void: bad += int(not ok); print("ok   " if ok else "FAIL ", what)
func _process(_d: float) -> bool:
	n += 1; if n < 2: return false
	var a := OS.get_cmdline_user_args(); var fault := a[a.find("--fault") + 1] if a.has("--fault") else ""; var dir := "next/" if a.has("--next") else ""
	var rec: Array = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/profile.json")).get("perch", []); if rec.is_empty(): _say(false, "no perch in the calm garden's record"); quit(1); return true
	var h := Host.new(); root.add_child(h); h.soft = SoftLife.new(); h.add_child(h.soft); h.soft.add("anemone_magnifica", Transform3D(Basis.IDENTITY, Vector3(-0.76, -8.23, 0.1))); h.soft.movers = h.movers
	var p: Node3D = load("res://blockout/blockout_perch.gd").new(); p.setup(rec, h, dir); root.add_child(p)
	for o: Dictionary in p.ones: _one(p, h, o, fault)
	var sh := FileAccess.get_file_as_string("res://look/soft_life.gdshader"); var all := true
	for q in ["water_turn = %.1f;" % SoftPerch.WATER_TURN, "turn_max = %.2f;" % SoftPerch.TURN_MAX, "k < %d; k++" % SoftPerch.PASSES, "float h = asked[k % 3], lever = h * (0.3 + 0.35 * h) * L * s", "asked = vec3(0.30, 0.95, 0.60)", "asked = vec3(0.55, 0.95, 0.75)", "curve(foot + 0.3 * bend, tip + bend, L, h, hook)", "mix(a, b, h) + k * (h * h * h)", "0.173927 * (dir_of(lean(a, b, h * 0.069432, k)) + dir_of(lean(a, b, h * 0.930568, k))) + 0.326073 * (dir_of(lean(a, b, h * 0.330009, k)) + dir_of(lean(a, b, h * 0.669991, k)))", "mix(0.02, 1.0, smoothstep(1.15, 2.1,", "foot = (foot + 0.3 * bend) * (1.0 - 0.75 * fold); tip = (tip + bend) * (1.0 - 0.45 * fold); L *= 1.0 - 0.38 * fold;", "q = min(rho / R, 1.15)", "r = purse.x * R * q", "purse.y - purse.z * (1.0 - q * q)", "curve(foot + 0.3 * bend, tip + bend, L, h)", "rest_a[i].w + tube + 0.0030 - length(v)", "+ 1.5 * way; go /= length(go) + 0.01", "min(most / lever, 0.9)", "0.173927 * (dir_of(mix(a, b, h * 0.069432)) + dir_of(mix(a, b, h * 0.930568))) + 0.326073 * (dir_of(mix(a, b, h * 0.330009)) + dir_of(mix(a, b, h * 0.669991)))", "v / (m + 0.01) * (e * e * (3.0 - 2.0 * e)", "(foot + 0.3 * bend) * (1.0 - (0.75 - 0.6 * rooted) * fold); tip = (tip + bend) * (1.0 - (1.15 + 0.35 * rooted) * fold)", "L *= 1.0 - 0.55 * fold; root.xz *= 1.0 - 0.30 * fold; root.y *= 1.0 - 0.12 * fold"]:
		if q not in sh: all = false; print("     not in look/soft_life.gdshader any more: ", q)
	_say(all, "SP6 the arms here are the shader's")
	print("SOFT PERCH: %d failed" % bad); quit(int(bad > 0)); return true

func _one(p: Node3D, h: Host, o: Dictionary, fault: String) -> void:
	var s: SoftPerch = o.seat; var b: ShellAnimal = o.body; var who: String = o.d.animal
	if fault == "low": s.high = 0.004; s.at = s._to.origin + s.up * 0.004; s._press(); s.held = 0
	_say(s.held == b.legs.size() and s.clear > -0.0025, "SP1 %s: %d of %d feet stand on an arm, the nearest arm stays %.1f mm off its shell and claws" % [who, s.held, b.legs.size(), s.clear * 1000.0])
	var flow := LagoonCurrent.new(); var sway := PlantSway.new(flow); var slip := 0.0; var close := 1.0; var far := 0.0; var rode := 0.0; var cost := 0.0; var quick := 0.0; var looks := 0; var most := 0.0; var worst := 0.0
	p._eye = s.at + Vector3(1.5, 0.4, 1.5); var dt := 1.0 / 60.0; var acts := {}
	for i in 3600:
		WaterSway.now = sway.uniforms(40.0 + i * dt); var u := Time.get_ticks_usec(); if fault == "still": s._rode = s._rode.map(func(q): return [q[0], q[1], q[2], q[3]]) if i > 0 else s._rode
		var kept := s.moved; p.live(o, dt, 0.0); if fault == "still": s.moved = kept
		var c := (Time.get_ticks_usec() - u) / 1000.0; cost += c; worst = maxf(worst, c); rode = maxf(rode, s.moved.length()); acts[o.mind.act if o.mind != null else "-"] = true
		far = maxf(far, (b.global_position - s.at - s.moved).length())
		if fault == "" and o.owed == 0.0 and i % 40 < 2: looks += 1; quick = maxf(quick, (s.carried(s._swayed(s._rode[0][0].root), 0.0) - s.moved).length())
		if i % 20: continue
		# each arm under a foot with its own time to come back, against where the foot is carried to
		for q in s._rode: slip = maxf(slip, (s._on(q[0], s._given(q[0], _own(s, q[0]), s._bodies()), q[1]) - (q[3] as Vector3) - s.moved).length())
		close = minf(close, _clear(s))
	_say(slip < 0.003, "SP2 %s: in a minute of current it rocks up to %.1f mm, and no foot is further than %.1f mm off its own arm" % [who, rode * 1000.0, slip * 1000.0])
	_say(quick < 0.0002 and (looks > 50 or fault != ""), "SP2 %s: the quick sum for where its feet are carried is at most %.3f mm off the long one, %d looks" % [who, quick * 1000.0, looks])
	_say(close > -0.002, "SP2 %s: the arms stay %.1f mm off its shell and claws as they sway" % [who, close * 1000.0])
	_say(far < 0.016, "SP3 %s: never more than %.1f mm from its seat (%s)" % [who, far * 1000.0, ", ".join(acts.keys())])
	_say(cost / 3600.0 < 0.40, "SP5 %s: %.2f ms a tick here, %.2f at most" % [who, cost / 3600.0, worst])
	p._eye = s.at + Vector3(0.7, 0.4, 0.7); var tall := _tall(b, p, o, 60, 0.0); var low := _tall(b, p, o, 60, 3.0); var again := _tall(b, p, o, 1500, 0.0)
	_say(low < tall - 0.005 and again > low + 0.005, "SP4 %s: its back stands %.1f mm over its seat, %.1f when she rushes at it, %.1f later on" % [who, tall * 1000.0, low * 1000.0, again * 1000.0])
	h.soft.touch_fn = func() -> Array: return [[s.at, s.at + Vector3.UP * 0.1, 0.05]]
	for i in 60: h.soft.tick(dt); p.live(o, dt, 0.0)
	var sunk := -s.moved.dot(s.up); _say(sunk > 0.01 and o.mind != null and o.mind._why == "fright", "SP4 %s: the anemone folds in: it sinks %.1f mm with the arms and draws down" % [who, sunk * 1000.0])
	for i in 600: h.soft.tick(dt); p.live(o, dt, 0.0)
	_say(s.folding() and o.mind != null and o.mind._why != "fright" and o.mind.act != "flat", "SP4 %s: it does not hide for good while a hand lies on the anemone: after ten seconds more: %s" % [who, o.mind.act])
	h.soft.touch_fn = Callable(); for i in 1200: h.soft.tick(dt); p.live(o, dt, 0.0)
	_say(s.moved.length() < 0.02, "SP4 %s: and comes up again (%.1f mm from its seat)" % [who, s.moved.length() * 1000.0])

func _tall(b: ShellAnimal, p: Node3D, o: Dictionary, k: int, v: float) -> float:
	var sum := 0.0; var c := 0      # (over the last half of that time)
	for i in k:
		p.live(o, 1.0 / 60.0, v)
		if i >= k / 2: sum += (b.where("thorax") - o.seat.at - o.seat.moved).dot(o.seat.up); c += 1
	return sum / c
func _own(s: SoftPerch, q: Dictionary) -> Vector2: var t := s._tau; s._tau = t * (0.8 + 0.4 * fposmod(float(q.ph) * 0.159155, 1.0)); var w := s._swayed(q.root); s._tau = t; return w
func _clear(s: SoftPerch) -> float:
	var bodies := s._bodies(); var c := 1.0; var near := s.parts()
	for q in s._arms:
		if (s._X * (q.root as Vector3)).distance_to(s.at) > 0.11: continue
		var bend := s._given(q, _own(s, q), bodies)
		for h in [0.5, 0.75, 1.0]: var w := s._on(q, bend, h); for g in near: c = minf(c, Geometry3D.get_closest_point_to_segment(w, g[0], g[1]).distance_to(w) - float(g[2]) - float(q.r) * s._k)
	return c

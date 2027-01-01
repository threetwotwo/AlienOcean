## Those that keep to one place, in the calm garden, as she swims by (sandboxes/grey_dwell/PASS.md D9, D10): from her own camera, by the game's own input. godot --headless --fixed-fps 10 --path . --script res://tests/test_dwell_garden.gd -- --who slow|calm|rushed
## In the garden with the digger as well, which the garden itself has not got yet (sandboxes/grey_dwell/garden_digger.json); --record res://sandboxes/calm_garden/profile.json = as the game is.
## A film: --who slow --film DIR --cut 60 70 --size 1280 720 with --fixed-fps 30 and a renderer. --stop shade|digger|couple: she stops where she sees them best and looks.
extends "res://tests/test_calm_garden.gd"
const FISH := [16.0, 3.0]      # the digger: so long plainly a fish (tests/test_graze_cross.gd)
const NEED := {"shade": [60.0, 1.5], "clean": [60.0, 1.5], "digger": [60.0, 1.5], "couple": [40.0, 10.0], "shy": [40.0, 10.0]}      # px on a screen 1920 wide, s
func _record() -> String: return _arg("--record", "res://sandboxes/grey_dwell/garden_digger.json")
const Dwell := preload("res://blockout/blockout_dwell.gd")
static func _dwells(n) -> bool: return is_instance_valid(n) and n is Dwell and n.mind != null      # (a ship has a mind too)
var look := [0.0, 0.0]; var got := {}; var last := -1.0; var log_ := []
func _initialize() -> void:
	super._initialize(); plan = [["mark", "start"]] + _way("in", {"slow": 0.3, "rushed": 2.0}.get(_arg("--who", "calm"), 0.6), 1, 7) + [["end"]]
	if _arg("--stop", "") == "shade": plan = [["mark", "start"]] + _way("in", 1.0, 1, 4) + _way("in", 0.4, 4, 5) + [["go", w(0.85, 4.7, -7.35), 0.3, 0.7], ["mark", "comes nearer"], ["come", 2.0, 0.15, 4.0], ["mark", "looks through her glass"], ["peek", 2.0, 9.0], ["mark", "over"], ["end"]]
	if _arg("--stop", "") == "digger":      # she comes to it and watches it at work; rushed: then goes straight at it, turns back and waits for its face in the hole
		plan = [["mark", "start"]] + _way("in", 1.0, 1, 2) + [["go", w(-11.8, -30.0, -10.6), 0.5, 1.0], ["mark", "comes nearer"], ["come", 2.6, 0.2, 5.0], ["watch", w(-10.4, -28.6, -11.0), 0.15, 45.0 if _arg("--who", "calm") != "rushed" else 8.0]]
		plan += [["go", w(-15.0, -31.5, -10.6), 0.5, 0.8], ["go", w(-7.6, -24.4, -11.7), 2.0, 0.9], ["mark", "has rushed"], ["go", w(-9.6, -28.6, -10.9), 1.0, 0.8], ["come", 3.2, 0.2, 45.0]] if _arg("--who", "calm") == "rushed" else []
		plan += [["mark", "over"], ["end"]]
	if _arg("--stop", "") == "couple":      # the pair on the lilac hill (sandboxes/grey_idols): she comes to them on her way out and watches, or goes straight at them and then waits farther off
		plan = [["mark", "start"]] + _way("in", 2.0, 1, 4) + [["go", w(0.1, -4.0, -8.0), 2.0, 0.9], ["go", w(1.6, 9.0, -7.2), 1.5, 1.2], ["go", w(4.2, 16.5, -6.3), 0.6, 1.0], ["mark", "sees them"]]
		plan += [["go", w(-2.0, 20.4, -5.2), 2.0, 1.2], ["mark", "has rushed"], ["go", w(5.0, 17.0, -6.0), 1.0, 1.0], ["come", 6.0, 0.2, 35.0], ["mark", "over"], ["end"]] if _arg("--who", "calm") == "rushed" else [["watch", w(0.7, 20.9, -6.0), 0.4, 50.0], ["mark", "over"], ["end"]]

## come: toward the nearest of them to so many metres, softly, and hang there; peek: the same with her glass up; watch: from one place, turning to them
func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or not plan[i][0] in ["come", "peek", "watch"]: return super._pad(t)
	var s: Array = plan[i]; var inp = Packet.new(); step_t += 1.0 / 60.0; var at := _nearest(); var eye: Vector3 = g.girl.eye_point(); var up: bool = s[0] == "peek"
	_button("observe", step_t < 0.1 and m.kit.want_up != up); _aim(inp, at if s[0] == "peek" or up else at + (at - eye).normalized().cross(Vector3.UP) * 2.4 if _arg("--stop", "") == "digger" else at if s[0] != "watch" else at + (at - eye).cross(Vector3.UP).normalized() * 0.9 - Vector3.UP * 0.3, 0.5)      # (beside them, or her own head hides them)
	if up:
		var fill: float = m.kit.cam_core.subject.get("fill", 0.1); _zoom = clampf(_zoom + (0.35 - fill) / 60.0 * 1.2, 0.0, 1.0); inp.thrust = _zoom
	inp.move.y = _hold(s[1], float(s[2])) if s[0] == "watch" else _hold(at + (eye - at).normalized() * float(s[1]), 0.12 if up else float(s[2]))
	if step_t > float(s[-1]): _button("observe", false); _next()
	return inp
var _eye_on := -1
## The one she watches: the nearest she can see, and she stays with it.
func _nearest() -> Vector3:
	for n in g.level.plugs:
		if not _dwells(n) or n.rec.mind != _arg("--stop", ""): continue
		var eye: Vector3 = g.girl.eye_point(); var best := 1e9
		if _eye_on >= 0 and g.services.world.ray(eye, n.mind.fish[_eye_on].pos).is_empty(): return n.mind.fish[_eye_on].pos
		for f in n.mind.fish:
			if f.pos.distance_to(eye) < best and g.services.world.ray(eye, f.pos).is_empty(): best = f.pos.distance_to(eye); _eye_on = f.i
		return n.mind.fish[maxi(_eye_on, 0)].pos
	return Vector3.ZERO

func _row() -> Array:
	var r := super._row(); var cam: Camera3D = g.cam; var t: float = g.clock.t; var d := t - last if last >= 0.0 else 0.0; last = t; var size := root.get_visible_rect().size
	for n in g.level.plugs:
		if not _dwells(n): continue
		var q: Dictionary = got.get_or_add(n.rec.mind, {"s": 0.0, "near": 1e9, "far": 0.0, "rock": 0, "n": 0, "fright": 0, "px": 0.0, "fish": 0.0, "see": 0.0}); var big := false; var see := 0; var most := 0.0
		for f in n.mind.fish:
			q.near = minf(q.near, f.pos.distance_to(g.girl.eye_point())); q.n += 1; var in_ := _inside(f.pos); q.rock += int(in_); if in_: print("  in rock at %s, %s, at %.1f s" % [f.pos, n.mind.State.find_key(f.state), t])
			if cam.is_position_behind(f.pos) or _behind_her(cam.global_position, f.pos):
				if n.rec.mind == "digger" and f.pos.distance_to(g.girl.eye_point()) < 9.0 and int(t * 2.0) != int((t - d) * 2.0): log_.append("%.1f s: digger hidden at %s, %.1f m" % [t, (cam.unproject_position(f.pos) / size).snappedf(0.01), f.pos.distance_to(g.girl.eye_point())])
				continue
			var at := cam.unproject_position(f.pos); var h: Vector3 = f.face * f.len * 0.5; if not Rect2(Vector2.ZERO, size).has_point(at) or not (g.services.world.ray(cam.global_position, f.pos + Vector3.UP * 0.25 * f.len).is_empty() and g.services.world.ray(cam.global_position, f.pos - Vector3.UP * 0.25 * f.len).is_empty()): continue      # back and belly
			var px := cam.unproject_position(f.pos + h).distance_to(cam.unproject_position(f.pos - h)) * 1920.0 / size.x; see += 1; most = maxf(most, px)
			if px >= NEED[n.rec.mind][0]: big = true
			if px >= 40.0: q.far = maxf(q.far, f.pos.distance_to(g.girl.eye_point()))
		if big: q.s += d
		if n.silt != null: _cloud(n, q, d, cam, size, t)
		if t > 0.0 and most >= 40.0: q.see = maxf(q.see, see)
		if most >= FISH[0]: q.fish += d
		q.px = maxf(q.px, most)
		if see > 0 and q.near < 9.0 and int(t * 2.0) != int((t - d) * 2.0): log_.append("%.1f s: %s, she at %.1f %.1f, %d in view, %.0f px, %.1f m, at %s; %s" % [t, n.rec.mind, g.girl.centre().x, -g.girl.centre().z, see, most, n.mind.fish.map(func(f): return f.pos.distance_to(g.girl.eye_point())).min(), (cam.unproject_position(n.mind.fish[0].pos) / size).snappedf(0.01), n.mind.State.find_key(n.mind.fish[0].state)])
	for n in g.level.plugs: if _dwells(n) and n.rec.mind == "digger" and n.mind.fish[0].state == n.mind.State.LOOK:      # D11: beside her, both its sides
		var f = n.mind.fish[0]; var e: Vector3 = g.girl.eye_point(); var o: Vector3 = f.pos - e; if o.length() < 1.3: look[0 if o.cross(f.face).y > 0.0 else 1] += d
	return r
## Her first sign of the digger: how long its cloud of sand stands in her picture, wide enough to notice, beside her own body
func _cloud(n, q: Dictionary, d: float, cam: Camera3D, size: Vector2, t: float) -> void:
	var lo := INF; var hi := -INF; var up := INF; var low := -INF; var hid := 0; var all := 0
	for c in n.cloud():
		if c.a < 0.06: continue
		all += 1
		if cam.is_position_behind(c.p) or _behind_her(cam.global_position, c.p): hid += 1; continue
		var at := cam.unproject_position(c.p) / size; var w := absf((cam.unproject_position(c.p + cam.global_basis.x * float(c.r) * 0.6) / size).x - at.x); lo = minf(lo, at.x - w); hi = maxf(hi, at.x + w); up = minf(up, at.y); low = maxf(low, at.y)
	if all == 0 or hid * 2 > all: return
	var wide := (minf(hi, 1.0) - maxf(lo, 0.0)) * 1920.0
	if wide >= 60.0 and low > 0.0 and up < 1.0: q.cloud = q.get("cloud", 0.0) + d; q.wide = maxf(q.get("wide", 0.0), wide)
	if not q.has("first") and wide >= 60.0: q.first = q.px
	if int(t * 2.0) != int((t - d) * 2.0): log_.append("%.1f s: cloud %.0f px wide at (%.2f, %.2f), %.1f m" % [t, wide, (lo + hi) * 0.5, up, n.cloud()[-1].p.distance_to(g.girl.eye_point())])
## Does her own body stand before it (she swims in the middle of her picture; a fish straight ahead of her on the sand is behind her head: seen in the film of 26 Dec, not by the rays)
func _behind_her(eye: Vector3, p: Vector3) -> bool:
	var top: Vector3 = g.girl.eye_point() + Vector3.UP * 0.12; var low: Vector3 = g.girl.centre() - Vector3.UP * 0.35; var d := (p - eye).normalized()
	for i in 7:
		var b := top.lerp(low, i / 6.0) - eye
		if b.length() < p.distance_to(eye) and (b - d * b.dot(d)).length() < 0.24: return true
	return false
var _shape: PhysicsShapeQueryParameters3D
func _inside(p: Vector3) -> bool:
	if _shape == null: var b := SphereShape3D.new(); b.radius = 0.04; _shape = PhysicsShapeQueryParameters3D.new(); _shape.shape = b; _shape.collision_mask = 1
	_shape.transform.origin = p; return not g.get_world_3d().direct_space_state.intersect_shape(_shape, 1).is_empty()
func _finish() -> void:
	if _over: return
	super._finish(); for q in log_: print("  ", q)
	var who := _arg("--who", "calm"); var ms := 0.0
	for n in g.level.plugs: if _dwells(n): ms += n.tick_ms / maxf(tick_n, 1)
	for k in got:
		var q: Dictionary = got[k]; var fled := 0
		for n in g.level.plugs: if _dwells(n) and n.rec.mind == k: fled = n.mind.events.filter(func(e): return e[2] == "flee").size()
		var body: bool = not g.level.plugs.filter(func(n): return _dwells(n) and n.rec.mind == k)[0].school.asset.is_empty(); if not body: print("  its real body is not here (godot --headless --import): drawn as a stand-in")
		var ok: bool = body and q.rock == 0 and q.near > 0.5 and (who != "slow" or k == "couple" and _arg("--stop", "") != k and fled == 0 or fled == 0 and q.s >= NEED[k][1] and q.fish >= FISH[1] and (not k in ["shade", "clean"] or q.far < 7.0) and (k != "digger" or q.get("cloud", 0.0) >= 3.0 and q.get("first", 99.0) < 60.0))
		print("%s D10 %s %s: %d px or more in view for %.1f s, plainly a fish for %.1f s, at most %d of them at once, largest %.0f px, plain from %.1f m at most, nearest %.1f m, frights %d, in rock %d of %d looks" % ["PASS" if ok else "FAIL", who, k, NEED[k][0], q.s, q.fish, q.see, q.px, q.far, q.near, fled, q.rock, q.n])
	for n in g.level.plugs: if _dwells(n) and n.rec.mind == "digger": print("  what the digger did: ", n.mind.events)
	if got.has("digger"): print("  its cloud: 60 px or more wide beside her for %.1f s, widest %.0f px; the fish itself %.0f px long at most until then" % [got.digger.get("cloud", 0.0), got.digger.get("wide", 0.0), got.digger.get("first", -1.0)])
	if _arg("--stop", "") == "digger": print("%s D11 %s: beside her for %.1f s, one side to her %.1f s, the other %.1f s" % ["PASS" if look[0] + look[1] >= 6.0 and minf(look[0], look[1]) >= 1.5 else "FAIL", who, look[0] + look[1], look[0], look[1]])
	print("both a tick %.3f ms; one by one %s, the longest %s" % [ms, g.level.plugs.filter(func(n): return _dwells(n)).map(func(n): return snappedf(n.tick_ms / maxf(tick_n, 1), .001)), g.level.plugs.filter(func(n): return _dwells(n)).map(func(n): return snappedf(n.worst_ms, .01))])

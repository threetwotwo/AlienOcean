## Those that keep to one place, in the calm garden, as she swims by (sandboxes/grey_dwell/PASS.md D9, D10): from her own camera, by the game's own input. godot --headless --fixed-fps 10 --path . --script res://tests/test_dwell_garden.gd -- --who slow|calm|rushed
## A film: --who slow --film DIR --cut 60 70 --size 1280 720 with --fixed-fps 30 and a renderer. --stop shade|digger: she stops where she sees them best and looks.
extends "res://tests/test_calm_garden.gd"
const NEED := {"shade": [60.0, 1.5], "digger": [28.0, 2.0]}      # px on a screen 1920 wide, s
func _record() -> String: return _arg("--record", "res://sandboxes/calm_garden/profile.json")
var got := {}; var last := -1.0; var log_ := []
func _initialize() -> void:
	super._initialize(); plan = [["mark", "start"]] + _way("in", {"slow": 0.3, "rushed": 2.0}.get(_arg("--who", "calm"), 0.6), 1, 7) + [["end"]]
	if _arg("--stop", "") == "shade": plan = [["mark", "start"]] + _way("in", 1.0, 1, 4) + _way("in", 0.4, 4, 5) + [["go", w(0.5, 3.4, -7.2), 0.3, 0.6], ["mark", "turns to them"], ["go", w(2.1, 5.1, -6.8), 0.25, 0.5], ["mark", "hangs still"], ["wait", func(): return false, 11.0, _shade_mid], ["mark", "nearer"], ["go", w(2.9, 5.8, -6.6), 0.25, 0.5], ["wait", func(): return false, 8.0, _shade_mid], ["mark", "over"], ["end"]]
	if _arg("--stop", "") == "digger": plan = [["mark", "start"]] + _way("in", 1.0, 1, 2) + [["go", w(-11.5, -30.0, -9.7), 0.5, 1.2], ["go", w(-9.6, -27.4, -9.9), 0.3, 0.6], ["mark", "hangs still"], ["wait", func(): return false, 14.0, _dig_mid], ["mark", "nearer"], ["go", w(-9.0, -25.6, -10.5), 0.3, 0.5], ["wait", func(): return false, 14.0, _dig_mid], ["mark", "over"], ["end"]]
func _dig_mid() -> Vector3:
	for n in g.level.plugs:
		if is_instance_valid(n) and n.get("mind") != null and n.rec.mind == "digger": return n.mind.fish[0].pos
	return Vector3.ZERO
func _shade_mid() -> Vector3:
	var c := Vector3.ZERO
	for n in g.level.plugs:
		if is_instance_valid(n) and n.get("mind") != null and n.rec.mind == "shade":
			for f in n.mind.fish: c += f.pos / n.mind.fish.size()
	return c
func _row() -> Array:
	var r := super._row(); var cam: Camera3D = g.cam; var t: float = g.clock.t; var d := t - last if last >= 0.0 else 0.0; last = t; var size := root.get_visible_rect().size
	for n in g.level.plugs:
		if not is_instance_valid(n) or n.get("mind") == null: continue
		var q: Dictionary = got.get_or_add(n.rec.mind, {"s": 0.0, "near": 1e9, "far": 0.0, "rock": 0, "n": 0, "fright": 0, "px": 0.0}); var big := false; var see := 0; var most := 0.0
		for f in n.mind.fish:
			q.near = minf(q.near, f.pos.distance_to(g.girl.eye_point())); q.n += 1; q.rock += int(_inside(f.pos))
			if cam.is_position_behind(f.pos): continue
			var at := cam.unproject_position(f.pos); var h: Vector3 = f.face * f.len * 0.5; if not Rect2(Vector2.ZERO, size).has_point(at) or not g.services.world.ray(cam.global_position, f.pos).is_empty(): continue
			var px := cam.unproject_position(f.pos + h).distance_to(cam.unproject_position(f.pos - h)) * 1920.0 / size.x; see += 1; most = maxf(most, px)
			if px >= NEED[n.rec.mind][0]: big = true
			if px >= 40.0: q.far = maxf(q.far, f.pos.distance_to(g.girl.eye_point()))
		if big: q.s += d
		q.px = maxf(q.px, most)
		if see > 0 and q.near < 9.0 and int(t * 2.0) != int((t - d) * 2.0): log_.append("%.1f s: %s, she at %.1f %.1f, %d in view, %.0f px, %.1f m; %s" % [t, n.rec.mind, g.girl.centre().x, -g.girl.centre().z, see, most, n.mind.fish.map(func(f): return f.pos.distance_to(g.girl.eye_point())).min(), n.mind.State.find_key(n.mind.fish[0].state)])
	return r
var _shape: PhysicsShapeQueryParameters3D
func _inside(p: Vector3) -> bool:
	if _shape == null: var b := SphereShape3D.new(); b.radius = 0.04; _shape = PhysicsShapeQueryParameters3D.new(); _shape.shape = b; _shape.collision_mask = 1
	_shape.transform.origin = p; return not g.get_world_3d().direct_space_state.intersect_shape(_shape, 1).is_empty()
func _finish() -> void:
	if _over: return
	super._finish(); for q in log_: print("  ", q)
	var who := _arg("--who", "calm"); var ms := 0.0
	for n in g.level.plugs: if is_instance_valid(n) and n.get("mind") != null: ms += n.tick_ms / maxf(n.ticks, 1)
	for k in got:
		var q: Dictionary = got[k]; var fled := 0
		for n in g.level.plugs: if is_instance_valid(n) and n.get("mind") != null and n.rec.mind == k: fled = n.mind.events.filter(func(e): return e[2] == "flee").size()
		var ok: bool = q.rock == 0 and q.near > 0.5 and (who != "slow" or fled == 0 and q.s >= NEED[k][1] and (k != "shade" or q.far < 7.0))
		print("%s D10 %s %s: %d px or more in view for %.1f s, largest %.0f px, plain from %.1f m at most, nearest %.1f m, frights %d, in rock %d of %d looks" % ["PASS" if ok else "FAIL", who, k, NEED[k][0], q.s, q.px, q.far, q.near, fled, q.rock, q.n])
	print("both a tick %.3f ms" % ms)

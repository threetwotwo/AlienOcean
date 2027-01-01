## The two foxfaces behind the stone wave as she finds them (sandboxes/grey_foxfaces/PASS.md X7, X8): godot --headless --fixed-fps 10 --path . --script res://tests/test_foxfaces_garden.gd -- --who slow|rushed [--seed 2] --out x.json
extends "res://tests/test_dwell_garden.gd"
func _record() -> String: return _arg("--record", "res://sandboxes/calm_garden/profile.json")
var sign_s := 0.0; var run_s := 0.0; var most_s := 0.0; var in_at := -1.0; var both_s := 0.0; var plain_at := -1.0; var film_s := 0.0; var braced := false; var lt := -1.0
func _initialize() -> void:
	super._initialize(); var fast: bool = _arg("--who", "slow") == "rushed"; for q in rec.dwell: if q.mind == "shy": q.seed = int(_arg("--seed", str(q.seed)))
	plan = [["mark", "start"]] + _way("in", 0.8, 1, 4) + [["mark", "the arch in sight"], ["go", w(-7.5, -9.2, -7.9), 0.7, 1.0], ["go", w(-11.0, -6.2, -7.9), 0.5, 0.8], ["go", w(-12.6, -4.9, -7.9), 0.28 if not fast else 0.8, 0.8], ["mark", "arch"]]      # 0.5 of the stick is 1.4 m/s: a slow visitor eases off before the arch, or the pair takes fright (seed 3, 29 Dec)
	plan += [["go", w(-16.4, -0.2, -8.2), 2.0, 0.7], ["mark", "has rushed"], ["go", w(-12.6, -5.4, -7.9), 0.8, 0.9], ["go", w(-7.5, -9.2, -7.9), 0.8, 0.9], ["watch", w(-7.5, -9.2, -7.9), 0.2, 45.0], ["mark", "over"], ["end"]] if fast else [["go", w(-14.6, -2.6, -7.9), 0.22, 0.5], ["go", w(-15.6, -1.0, -8.0), 0.18, 0.4], ["watch", w(-15.6, -1.0, -8.0), 0.08, 60.0], ["mark", "over"], ["end"]]
func _shy(): return g.level.plugs.filter(func(n): return _dwells(n) and n.rec.mind == "shy")[0]
func _nearest() -> Vector3:
	var eye: Vector3 = g.girl.eye_point(); var l: Array = _shy().mind.fish.duplicate(); l.sort_custom(func(a, b): return a.pos.distance_to(eye) < b.pos.distance_to(eye)); return l[0].pos
func _row() -> Array:
	var r := super._row(); var t: float = g.clock.t; var d := t - lt if lt >= 0.0 else 0.0; lt = t; var cam: Camera3D = g.cam; var size := root.get_visible_rect().size; var m = _shy().mind; var n := 0; var big := 0.0; var eye: Vector3 = g.girl.eye_point()
	if in_at < 0.0 and eye.x < w(-12.2, 0, 0).x and eye.z < w(0, -5.6, 0).z: in_at = t
	for f in m.fish:
		if cam.is_position_behind(f.pos) or _behind_her(cam.global_position, f.pos) or not Rect2(Vector2.ZERO, size).has_point(cam.unproject_position(f.pos)) or not g.services.world.ray(cam.global_position, f.pos).is_empty(): continue
		var h: Vector3 = f.face * f.len * 0.5; var px := cam.unproject_position(f.pos + h).distance_to(cam.unproject_position(f.pos - h)) * 1920.0 / size.x
		big = maxf(big, px); n += int(px >= 16.0)
	if in_at < 0.0:
		run_s = run_s + d if n > 0 else 0.0; most_s = maxf(most_s, run_s); sign_s += d if big >= 6.0 else 0.0
	else:
		if n > 1 and plain_at < 0.0: plain_at = t
		both_s += d if n > 1 else 0.0; film_s += d if m.fish.any(func(f): return f.pos.distance_to(eye) < 1.6) else 0.0
		if (m.spines(0) or m.spines(1)) and big > 16.0: braced = true
	if int(t * 2) != int((t - d) * 2) and in_at > 0.0 and t < in_at + 14.0: print("  %.1f s she at %s, pace %.2f, nearest %.1f m" % [t, eye.snappedf(0.1), g.actors.player().pace, m.fish.map(func(f): return f.pos.distance_to(eye)).min()])
	return r
func _finish_shy() -> void:
	print("X7 %s: before the arch a fish of 16 px for %.1f s together at most, a bit of yellow for %.1f s; both plainly fish %.1f s after the arch, for %.1f s; within 1.6 m for %.1f s; she sees one brace: %s; %s" % [_arg("--who", "slow"), most_s, sign_s, plain_at - in_at if plain_at > 0.0 else -1.0, both_s, film_s, braced, _shy().mind.events.filter(func(e): return e[2] in ["flee", "hide", "brace"]).slice(-8)])
func _finish() -> void:
	if not _over: _finish_shy()
	for k in got.keys(): if k != "shy": got.erase(k)      # the garden's others live elsewhere, she does not swim by them here
	super._finish()

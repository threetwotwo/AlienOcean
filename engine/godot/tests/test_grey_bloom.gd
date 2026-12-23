## Grey bloom play test 0.1.0 (23 Dec 2026): a scripted visitor among the coral trees on the night they let go of their eggs, through the game's own input.
## calm: swims to the stump, rests, films the first trees and the soldierfish, rises through the hole with the eggs and waits in the stream for the whale shark. rushed: tears through and lifts the camera.
## Measured by tests/bloom_check.py. For a film: --lens stump (she on the stump and the lit sand) --lens tree (close to the tree that is at it) --lens rise (behind her, up through the hole) --lens over (behind her over the crowns, the Grandmother beyond) --lens meet (behind and below her, the whale shark coming) or --lens giant (beside the whale shark, she in the picture when near).
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_bloom.gd -- --who calm --secs 400 --out x.json
extends "res://tests/test_grey_east_caves.gd"

const LIT := Vector3(2.4, 9.3, -20.0)            # the sand under the hole, level coordinates
var plug_ = null

func _record() -> String: return "res://sandboxes/grey_bloom/profile.json"
func _bloom():
	if plug_ == null: plug_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("bloom") != null)[0]
	return plug_
func _turtle(): return self
var brain: Dictionary:
	get: return {"state": 0, "trust": _bloom().bloom.g_trust, "pos": _giant_pos(), "fwd": _bloom().bloom.giant.fwd()}
func _giant_pos() -> Vector3: return _bloom().bloom.giant.back(2.5) if _bloom()._set else w(-48, 14, -4.8)
func _live() -> Array: return super._live() + ([[_giant_pos(), "whale_shark"]] if _bloom()._set else [])
func _busy_tree(states: Array):                  # the nearest tree that is at it, or null
	var best = null; var bd := INF; var p: Vector3 = g.girl.eye_point()
	for a in _bloom().bloom.trees:
		var d: float = _middle(a).distance_to(p)
		if a.state in states and d < bd and d < 23.0: bd = d; best = a
	return best
func _middle(a) -> Vector3:
	return _bloom().near_beads(a, g.girl.eye_point())
func _tree_pos() -> Vector3: var a = _busy_tree([1, 2]); return _middle(a) if a != null else w(LIT.x, LIT.y, LIT.z)
func _subject(sp: String) -> Dictionary:
	var eye: Vector3 = g.girl.eye_point()
	if sp == "whale_shark": return _bloom().skin.observe_subject(eye, Vector3.FORWARD) if _bloom()._set else {}
	if sp == "coral_tree": var p := _tree_pos(); return {"pos": p}
	var c := Vector3.ZERO; var n := 0
	for f in _bloom().bloom.fish: if f.out: c += f.pos; n += 1
	return {"pos": c / n} if n > 3 else {"pos": w(-6, 16, -16)}
func _fish_out() -> int: return _bloom().bloom.fish.filter(func(f): return f.out).size()
func _giant_near() -> bool: return _bloom().bloom.g_state == 2 and _giant_pos().distance_to(g.girl.centre()) < 13.0

func _calm() -> Array:
	see_m = 24.0
	var film_ := func(sp: String, t: float) -> Array: return ["film", sp, t] if film == "" else ["look", w(LIT.x, LIT.y, LIT.z), 0.1]
	return [["mark", "in"], ["go", w(8, 8.5, -18.4), 0.6, 1.5], ["go", w(-6, 6.4, -18.4), 0.5, 1.2], ["go", w(-9.6, 4.9, -18.8), 0.3, 0.8], ["mark", "stump"],
		["wait", func(): return _busy_tree([1]) != null, 90.0, func(): return w(LIT.x, LIT.y, LIT.z)], ["mark", "beads"], film_.call("coral_tree", 14.0), ["wait", func(): return _busy_tree([2]) != null, 60.0, _tree_pos], ["mark", "eggs"],
		["wait", func(): return step_t > 9.0, 12.0, _tree_pos], film_.call("coral_tree", 20.0), ["wait", func(): return _fish_out() > 6, 40.0, _tree_pos], film_.call("soldierfish", 25.0), ["mark", "fish"],
		["go", w(-2, 8, -16.5), 0.4, 1.5], ["go", w(0.5, 7.8, -11), 0.35, 1.2], ["go", w(-5.5, 7.9, -3.1), 0.35, 1.2], ["mark", "over"],
		["wait", _giant_near, 200.0, _giant_pos], ["mark", "giant"], ["film", "whale_shark", 30.0] if film == "" else ["wait", func(): return step_t > 40.0, 45.0, _giant_pos], ["end"]]
func _rushed() -> Array:
	see_m = 24.0
	return [["mark", "in"], ["go", w(8, 8.5, -18.4), 2.0, 1.5], ["go", w(-6, 6.4, -18.4), 2.0, 1.5], ["film", "coral_tree", 6.0], ["go", w(-1, 8, -14), 2.0, 1.5], ["go", w(1.5, 7.5, -5.0), 2.0, 1.5], ["film", "whale_shark", 6.0], ["go", w(-20, 4, -4.0), 2.0, 2.0], ["film", "whale_shark", 6.0], ["go", w(-45, 4, -4.0), 2.0, 2.0], ["film", "whale_shark", 6.0], ["end"]]

var off := 0.0          # how far the drawn whale shark has been from where its brain says it is, m (now or a tick ago: it is drawn after the tick)
var _gp := Vector3.ZERO
func _physics_process(dt: float) -> bool: var was: Vector3 = _bloom().bloom.giant.pos if g != null and g.ready_done and m.kit != null else Vector3.ZERO; var over_ := super._physics_process(dt); _gp = was; return over_
func _row() -> Array:
	var p = _bloom(); var b = p.bloom
	if p._set and p.skin.visible and rows.size() > 20: off = maxf(off, minf(p.skin.global_position.distance_to(b.giant.pos), p.skin.global_position.distance_to(_gp)))
	return [b.trees.map(func(a): return a.state), b.g_state, snappedf(_giant_pos().distance_to(g.girl.centre()), 0.1), snappedf(b.g_trust, 0.01), _fish_out()]

func _finish() -> void:
	if _over: return
	super._finish(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.off = off; d.acts = _bloom().bloom.events; d.saw = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("young") != null)[0].young.seen; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()

## ---- the second camera, for films ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO; var _lt = null
func _process(d: float) -> bool:
	if film != "" and "--lens" in OS.get_cmdline_user_args() and g != null and g.ready_done and m.kit != null and _bloom()._set: _shot(d)
	return super._process(d)
var _spot := []
func _best_spot(a) -> Array:                     # of all branches: the one with most eggs round it and three metres of open water on some side, best with the moonlit hole behind it
	var best := [a.tips[0], a.tips[0] + Vector3.UP]; var bw := -INF; var hole := w(0.5, 7.5, -11.0)
	for c in a.clumps:
		var q: Vector3 = c.p0; var n := 0.0; for e in a.clumps: n += exp(-e.p0.distance_squared_to(q) / 1.5)
		for k in 16:
			var o := Vector3(cos(k * TAU / 8.0), 0.15 if k < 8 else -0.45, sin(k * TAU / 8.0)).normalized(); var c_: Vector3 = q + o * 3.0; var open := 0; var side := o.cross(Vector3.UP).normalized()
			for u in [-1.6, -0.8, 0.8, 1.6]: for v_ in [0.4, 1.2, 2.0]: open += 1 if g.services.world.ray(c_, q + side * u + Vector3.UP * v_).is_empty() else 0
			if not g.services.world.ray(q + o * 0.35, c_ + o * 0.5).is_empty(): continue
			var v := n + 0.7 * open - 2.0 * (o.dot((hole - q).normalized())); if v > bw: bw = v; best = [q + Vector3.UP * 0.5, c_]
	return best
func _shot(d: float) -> void:
	var args := OS.get_cmdline_user_args(); var her: Vector3 = g.girl.centre(); var first := lens == null; var b = _bloom().bloom
	if first:
		lens = Camera3D.new(); lens.fov = 56.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var lit := w(LIT.x, LIT.y, LIT.z); var want := her + (her - lit).normalized() * 3.0 + Vector3.UP * 1.0; var at := lit + Vector3.UP * 1.2; var k := 1.0; var free := false
	if "tree" in args:
		if _lt == null: _lt = _busy_tree([1, 2]); if _lt != null: _spot = _best_spot(_lt)
		if _lt != null: at = _spot[0]; want = _spot[1]
	elif "rise" in args: want = her + Vector3(1.6, -2.6, 1.2); at = her + Vector3(-0.4, 1.6, -0.3)
	elif "over" in args: var gm := w(12.8, -9.0, -8.6); var o_ := (gm - her) * Vector3(1, 0, 1); o_ = o_.normalized(); want = her - o_ * 3.6 + o_.cross(Vector3.UP) * 1.2 + Vector3.UP * 0.9; at = her.lerp(gm, 0.3)
	elif "meet" in args: var gp := _giant_pos(); var o_ := Vector3(her.x - gp.x, 0, her.z - gp.z).normalized(); want = her + o_ * 3.4 + o_.cross(Vector3.UP) * 1.4 - Vector3.UP * 1.9; at = her.lerp(gp, 0.55); k = 0.7
	elif "giant" in args: var p: Vector3 = b.giant.pos; var f: Vector3 = b.giant.fwd(); var s := f.cross(Vector3.UP).normalized(); s *= 1.0 if (her - p).dot(s) < 0.0 else -1.0; want = p + f * 3.5 + s * 5.0 - Vector3.UP * 2.0; at = p - f * 2.6; k = 0.6; free = true
	var hit: Dictionary = g.services.world.ray(at if free else her, want)
	if not "tree" in args and not hit.is_empty(): var o_ := at if free else her; want = o_.lerp(want, 0.8 * o_.distance_to(hit.get("pos", hit.get("position", want))) / o_.distance_to(want))
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-1.6 * k * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-2.0 * k * d)); lens.global_position = _lp; lens.look_at(_la)

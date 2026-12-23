## Grey heap play test 0.1.0 (23 Dec 2026): a scripted visitor in the First Cave at night, through the game's own input.
## calm: comes in slowly by the crack, rests by the heap, films it, follows the first one out as it searches, and films what it does. rushed: tears in and lifts the camera.
## Measured by tests/heap_check.py. For a film: --lens bed (the heap from the side) --lens follow (behind her and the shark in the crack) or --lens beside (close behind the shark, from the middle of the crack).
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_heap.gd -- --who calm --secs 240 --out x.json
extends "res://tests/test_grey_east_caves.gd"

const BED := Vector3(23.6, -20.6, -18.9)        # where she looks when she looks at the heap, level coordinates
var star = null

func _record() -> String: return "res://sandboxes/grey_heap/profile.json"
func _heap(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("heap") != null)[0]
func _turtle(): return self
var brain: Dictionary:
	get: return {"state": 0, "trust": _heap().heap.sharks[1].trust, "pos": _star_pos(), "fwd": Vector3.FORWARD}
func _star():
	if star == null: for s in _heap().heap.sharks: if s.state == 2: star = s; break
	return star if star != null else _heap().heap.sharks[0]
func _star_pos() -> Vector3: var s = _star(); return s.body.back(s.length * 0.3)
func _subject(sp: String) -> Dictionary:
	if sp != "nurse_shark": return super._subject(sp)
	var eye: Vector3 = g.girl.eye_point(); var best := {}; var bd := INF
	for k in _heap().skins:
		var q: Dictionary = k.observe_subject(eye, Vector3.FORWARD)
		if not q.is_empty() and (k.a == star or star == null and eye.distance_to(q.pos) < bd): best = q; bd = eye.distance_to(q.pos)
	return best
func _bed() -> Vector3: return w(25.4, -19.4, -19.3)
func _calm() -> Array:
	return [["mark", "in"], ["go", w(33.0, -22.1, -17.6), 0.6, 1.5], ["go", w(28.5, -22.6, -18.3), 0.3, 0.8], ["mark", "still"], ["film", "nurse_shark", 14.0, 1], ["wait", func(): return star != null, 60.0, _bed], ["mark", "out"], ["trail", 150.0], ["end"]]
func _rushed() -> Array:
	return [["mark", "in"], ["go", w(33.0, -22.1, -17.8), 2.0, 1.5], ["go", w(25.5, -20.4, -18.6), 2.0, 1.2], ["film", "nurse_shark", 6.0], ["go", w(20, -22, -17.5), 2.0, 1.2], ["go", w(25.5, -20.4, -18.6), 2.0, 1.2], ["film", "nurse_shark", 8.0], ["end"]]

func _pad(t: float):
	if m.kit != null and g.ready_done: _star()
	if m.kit == null or not g.ready_done or done or i >= plan.size() or plan[i][0] != "trail": return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0; var s = _star(); var p: Vector3 = s.body.back(s.length) + Vector3.UP * 0.5; var d: float = g.girl.centre().distance_to(p); var e := _aim(inp, _star_pos() if d < 5.0 else p, 0.7)
	inp.move = Vector2(0, clampf((d - 2.2) * 0.3, 0.0, 0.42) * (1.0 if e < 0.7 else 0.3))
	if film == "":                             # she lifts the camera while it has its head in a hole, and lowers it after a few seconds
		var up: bool = s.state == 3 and s.t > 0.8 or s.state == 2 and s.t > 6.0 and s.t < 12.0
		if up != bool(m.kit.want_up) and fmod(step_t, 0.5) < 0.2: _button("observe", true)
		else: _button("observe", false)
	if step_t > float(plan[i][1]): _button("observe", false); _next()
	return inp

var off := 0.0          # how far a drawn body has been from where the brain says it is, m
func _row() -> Array:
	var h = _heap()
	for k in h.skins: if k.visible and rows.size() > 20: off = maxf(off, k.global_position.distance_to(k.a.body.pos))
	return h.heap.sharks.map(func(s): return s.state) + [snappedf(_star_pos().distance_to(g.girl.centre()), 0.1), snappedf(h.heap.sharks[1].trust, 0.01)]

func _finish() -> void:
	if _over: return
	super._finish(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.off = off; d.acts = _heap().heap.events; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()

## ---- the second camera, for films ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO
func _process(d: float) -> bool:
	if film != "" and "--lens" in OS.get_cmdline_user_args() and g != null and g.ready_done and m.kit != null: _shot(d)
	return super._process(d)
func _shot(d: float) -> void:
	var her: Vector3 = g.girl.centre(); var fol := "follow" in OS.get_cmdline_user_args(); var first := lens == null; var p := _star_pos()
	if first:
		lens = Camera3D.new(); lens.fov = 52.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var want := her + (her - p).normalized() * 2.4 + Vector3.UP * 0.7 if fol else w(24.6, -22.4, -18.5); var at := her.lerp(p, 0.6) if fol else w(25.3, -19.6, -19.5)
	if "beside" in OS.get_cmdline_user_args():                # just behind the one she follows, over the middle of the crack: its back, its nose and the hole
		var h = _heap().heap; var st = _star(); var f: Vector3 = h.heading(st.s) * st.dir; want = st.body.pos - f * 3.1 - Vector3(-f.z, 0, f.x) * 1.0 + Vector3.UP * 1.0; at = st.body.back(0.4)
	var hit: Dictionary = g.services.world.ray(her, want); if (fol or "beside" in OS.get_cmdline_user_args()) and not hit.is_empty(): want = her.lerp(want, 0.75 * her.distance_to(hit.get("pos", hit.get("position", want))) / her.distance_to(want))
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-1.6 * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-2.0 * d)); lens.global_position = _lp; lens.look_at(_la)

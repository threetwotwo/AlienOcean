## Cave noon play test 0.1.0 (25 Dec 2026): a scripted visitor in the First Cave toward noon, through the game's own input. calm: swims in slowly, hangs still beside the sleeping sharks and looks at whoever stirs.
## rushed: tears in, and waits to see whether they come back. Measured by tests/noon_check.py. For a film: --lens [door | bed | face]: a second, steady camera.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_cave_noon.gd -- --who calm --secs 260 --out x.json
extends "res://tests/test_grey_heap.gd"

const REST := [27.9, -18.9, -17.5]      # where she hangs still, level coordinates

func _record() -> String:
	if not "--near" in OS.get_cmdline_user_args(): return "res://sandboxes/cave_noon/profile.json"
	var f := FileAccess.open("user://noon_near.json", FileAccess.WRITE); f.store_string(JSON.stringify({"base": "res://sandboxes/cave_noon/profile.json", "spawn": {"at": [29.3, -20.0, -17.4], "yaw": 270}})); f.close(); return "user://noon_near.json"

## A film goes from cut to cut without playing what lies between (a frame costs seconds on a cloud machine): once she hangs still, only the sharks' minds, the sun and the clock run on, in one step.
var skipped := 0.0
const WARM := 2.5
func _process(d: float) -> bool:
	if film != "" and g != null and g.ready_done and m.kit != null and i < plan.size() and plan[i][0] == "stay":
		var t: float = g.clock.t + skipped
		for c in cut:
			if t <= c[1]:
				if c[0] - WARM - t > 1.0: _jump(c[0] - WARM - t)
				break
	return super._process(d)
func _jump(gap: float) -> void:
	var pl = _heap(); var h0: float = g.clock.hours; var n := int(gap * 60.0); var her: Vector3 = g.girl.centre()
	for k in n:
		if k % 30 == 0: g.clock.set_hours(h0 + k / 60.0 * g.clock.hours_per_second); g.world_root.hours = g.clock.hours; g.world_root.apply(-1.0); pl._sun_t = 0.0; pl._to_sun = WaterOptics.refract_sun(WorldRoot.to_godot(g.world_root.state.sun.dir)); pl.heap.lit = pl.lit_at
		pl.heap.step(1.0 / 60.0, float(g.world_root.state.get("total", 1e4)), her, 0.0)
	skipped += gap; lens_new = true; printerr("  jumped %.1f s to %.1f, hour %.2f" % [gap, g.clock.t + skipped, g.clock.hours])
var lens_new := false
func _skipped() -> float: return skipped
func _warm_s() -> float: return WARM
func _awake():                          # whoever is up, else the one with the most sun on its face, else the old one
	var H = _heap().heap; var best = null; var bv := -1.0
	for s in H.sharks:
		var v: float = 3.0 if s.state == H.LOOK else 2.0 if s.state == H.ROUND else 1.5 if s.state in [H.WAKE, H.SETTLE] else s.glare
		if v > bv + 0.01: bv = v; best = s
	return best
func _star(): return _awake()
func _star_pos() -> Vector3: var s = _awake(); return s.body.back(s.length * 0.12)
func _calm() -> Array:
	return [["mark", "in"], ["go", w(34.5, -22.3, -16.6), 0.4, 1.0], ["go", w(30.6, -21.0, -17.2), 0.3, 0.7], ["go", w(REST[0], REST[1], REST[2]), 0.18, 0.45], ["mark", "still"], ["stay", 400.0], ["end"]]
func _rushed() -> Array:
	return [["mark", "in"], ["go", w(34.5, -22.3, -16.8), 2.0, 1.5], ["go", w(26.5, -20.4, -17.8), 2.0, 1.0], ["mark", "still"], ["stay", 400.0], ["end"]]

func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "stay":
		var inp = Packet.new(); step_t += 1.0 / 60.0; _aim(inp, _star_pos(), 0.3); var H = _heap().heap; var s = _awake()
		if film == "":
			var up: bool = s.state in [H.WAKE, H.ROUND, H.LOOK] and s.t > 0.8 and s.t < 9.0
			_button("observe", up != bool(m.kit.want_up) and fmod(step_t, 0.5) < 0.2)
		if step_t > float(plan[i][1]): _button("observe", false); _next()
		return inp
	return super._pad(t)

func _row() -> Array:
	var h = _heap()
	for k in h.skins: if k.visible and rows.size() > 20: off = maxf(off, k.global_position.distance_to(k.a.body.pos))
	return [h.heap.sharks.map(func(s): return s.state), h.heap.sharks.map(func(s): return snappedf(s.body.pos.distance_to(g.girl.centre()), 0.1)), h.heap.sharks.map(func(s): return snappedf(s.glare, 0.01))]

var _view := "door"
func _shot(d: float) -> void:
	var first := lens == null; var her: Vector3 = g.girl.centre(); var s = _awake(); var p: Vector3 = s.body.back(s.length * 0.3)
	if first:
		lens = Camera3D.new(); lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
		for v in ["door", "bed", "face"]: if v in OS.get_cmdline_user_args(): _view = v
	var want := w(31.0, -20.8, -18.45); var at := w(23.5, -20.3, -17.6).lerp(p, 0.35); lens.fov = 56.0
	if _view == "bed": want = w(29.0, -22.6, -18.3); at = w(25.2, -20.6, -19.1).lerp(p, 0.5); lens.fov = 50.0
	if _view == "face": var n: Vector3 = s.body.pos; var f: Vector3 = s.body.fwd(); want = n + f * 1.5 + f.cross(Vector3.UP) * 0.9 + Vector3.UP * 0.35; at = s.body.back(0.35); lens.fov = 45.0
	g.world_root.set_fov(lens.fov)
	_lp = want if first or lens_new else _lp.lerp(want, 1.0 - exp(-0.9 * d)); _la = at if first or lens_new else _la.lerp(at, 1.0 - exp(-0.8 * d)); lens.look_at_from_position(_lp, _la, Vector3.UP); lens_new = false

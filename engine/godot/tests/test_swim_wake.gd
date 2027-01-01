## A swimmer's own wake (core/m40_splash/PASS.md SW1 to SW7; Gary, 1 Jan 2027: "Girl doesn’t make her own wake yet?"). Needs the renderer: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_swim_wake.gd [-- --fault off|flat|stays]
extends SceneTree
const Map := preload("res://tools/wake_map.gd")
var touch: SeaTouch; var n := 0; var bad := 0; var x := Vector2.ZERO; var fault := ""
func _initialize() -> void:
	WhiteWater.declare_globals(); for g in ["sea_here", "sea_here_tilt"]: RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	var c := Camera3D.new(); root.add_child(c); c.current = true; root.size = Vector2i(64, 64); touch = SeaTouch.new(); root.add_child(touch)
func _say(id: String, ok: bool, what: String) -> void: print(id, " ", what, ": ", "PASS" if ok else "FAIL"); bad += 0 if ok else 1
func _flat(_a: float, _b: float) -> float: return 0.0
## she swims at v for secs; then lies still for `rest`. raft: foam laid in her way at the start
func _swim(v: float, hz: float, secs: float, rest := 0.0, raft := false) -> void:
	touch._bodies.clear(); touch._whites.clear(); touch._patches.clear(); touch._land.clear(); touch._marks.clear(); touch.pool.fresh = true; touch.until = -INF; touch.awake = false; x = Vector2.ZERO; var dt := 1.0 / hz; var clock: float = touch.t_ + 20.0
	for k in int((secs + rest) * hz):
		var t := k * dt; var u := v * smoothstep(0.1, 0.6, t) * (1.0 - smoothstep(secs - 0.3, secs, t) if rest > 0.0 else 1.0); x += Vector2(u * dt, 0); root.get_camera_3d().position = Vector3(x.x, 2, -x.y); touch.touched(clock + t, 8.0)
		touch.move("girl", Map.lie(x, Vector2(1, 0), u, t), PackedFloat32Array(SeaTouch.HER_R), PackedFloat32Array(SeaTouch.HER_V), dt, clock + t, _flat); touch.tick(dt, clock + t)
		if raft and k < 3: for i in 15: touch.pool.whiten(Vector3(1.3 + 0.11 * (i % 5), 0, 0.14 * (i / 5 - 1)), 0.10, 0.5)
		touch.flush()
## of a square: [m2 under foam, m2 with air under them, the highest slope, foam within .35 m of her line and behind her, foam beyond .2 m of it]
func _has(l: int) -> Dictionary:
	var f := touch.pool.read("white", l); var h := touch.pool.read("top", l); var L: float = TouchPool.SIZE[l]; var a := (L / 256.0) * (L / 256.0); var m: Vector2 = touch.pool.middle[l]; var o := {"foam": 0.0, "air": 0.0, "back": 0.0, "head": 0.0, "most": 0.0, "high": 0.0, "line": 0.0, "beside": 0.0, "nan": 0}
	for j in 256:
		for i in 256:
			var q := Vector2(m.x + wrapf((i + 0.5) / 256.0 * L - m.x, -L / 2, L / 2), m.y + wrapf((j + 0.5) / 256.0 * L - m.y, -L / 2, L / 2)) - x; var k := (j * 256 + i) * 4; var c := f[k]; if not is_finite(c) or not is_finite(h[k]): o.nan += 1
			o.most = maxf(o.most, c); c = minf(c, 1.0); o.foam += c * a; o.air += minf(h[k + 3], 1.0) * a; if q.x < -1.3: o.back += c * a
			if q.length() < 0.12: o.head += c * a
			if absf(q.y) > 0.6 and absf(q.y) < 1.6: o.high = maxf(o.high, absf(h[k]))
			if q.x > -1.35 or q.x < -2.2: continue
			if absf(q.y) < 0.10: o.line += c * a
			elif absf(q.y) < 0.45: o.beside += c * a
	return o
func _process(_d: float) -> bool:
	n += 1; if n < 4: touch.set_process(false); return false
	if not touch.pool.ready_ok: print("no compute: FAIL"); quit(1); return true
	var a := OS.get_cmdline_user_args(); if a.size() > 1: fault = a[1]
	var hz := 30.0; var got := []; var half := OS.get_environment("HALF")      # HALF=1 or 2: one half of the checks alone, to run them side by side
	if half == "2": _rest(hz)
	if half == "2": return _end()
	for v: float in [0.3, 1.4, 3.4, 5.0]: _swim(3.4 if fault == "flat" and v > 1.0 else v, hz, 2.5); got.append(_has(1))
	_say("SW1", got[0].foam < 0.02 and got[0].air < 0.05, "drifting at .3 m/s she leaves %.3f m2 of foam and %.3f of air" % [got[0].foam, got[0].air])
	_say("SW2", got[2].back > 1.5 * got[1].back and got[3].back > 1.3 * got[2].back and got[3].back > 0.6, "foam behind her at 1.4, 3.4 and 5 m/s: %.2f, %.2f, %.2f m2" % [got[1].back, got[2].back, got[3].back])
	_say("SW3", got[3].high > 0.015 and got[3].high < 0.20 and got[2].high > 0.015, "the arms of her wake stand %.1f cm high at 3.4 m/s and %.1f at 5" % [100.0 * got[2].high, 100.0 * got[3].high])
	var near := _has(0); _say("SW4", near.most < 1.65 and near.nan == 0 and got[3].nan == 0, "never thicker than it can lie: %.2f at most, %d spots without a number" % [near.most, near.nan])
	_say("SW5", near.head < 0.5 * PI * 0.0144, "where her head is %.0f %% is foam" % [100.0 * near.head / (PI * 0.0144)])
	_swim(5.0, 60.0, 2.5); var twice := _has(1); _say("SW6", absf(twice.back / maxf(got[3].back, 1e-3) - 1.0) < 0.25, "at 60 pictures a second %.2f m2, at 30 %.2f" % [twice.back, got[3].back])
	if half != "1": _rest(hz)
	return _end()
func _rest(hz: float) -> void:
	_swim(5.0, hz, 1.5, 0.0 if fault == "stays" else 9.0); var late := _has(1); _say("SW7", late.foam < 0.10, "nine seconds after she has stopped %.3f m2 are left" % late.foam)
	_swim(1.0, hz, 4.2, 0.0, true); var bed := _has(0); _say("SW8", bed.beside > 0.5 * bed.line, "foam she goes through at 1 m/s runs to both sides, not into one white line: %.4f m2 on her line behind her, %.4f beside it" % [bed.line, bed.beside])
func _end() -> bool:
	print("SWIM WAKE ", "ALL PASS" if bad == 0 else "%d FAIL" % bad); quit(bad); return true

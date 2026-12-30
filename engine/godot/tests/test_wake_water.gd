## Wake water (adapters/godot/wake_water.gd, look/wake_water.glsl): what a hull leaves behind it. White from side to side under the stern, then it opens to a net with clear holes, wider and thinner the farther back; the threads lie where the water sinks;
## a ship that lies still leaves nothing, and once she has gone nothing is left of it.
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 20 -s res://tests/test_wake_water.gd
extends SceneTree
const Lab := preload("res://tools/storm_lab.gd")
var bad := 0; var sea := SeaSurface.new(); var h: HullWave; var n := 0; var S := LagoonWaterField.SURFACE_Y; var x := 0.0; var v := 7.0; var stage := 0; var from := 0; var N := WakeWater.N
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	root.size = Vector2i(320, 180); var cam := Camera3D.new(); root.add_child(cam); root.add_child(sea); cam.look_at_from_position(Vector3(40, S + 14, 40), Vector3(0, S, 0)); sea.fft.set_params(SeaSpectrum.beaufort(1)); _ship(35.0)
func _ship(past: float) -> void:
	if h: h.free()
	h = HullWave.new(sea.fft, HullWave.table((Lab.stand_in().get_child(0) as MeshInstance3D).mesh)); root.add_child(h); h.wake.past = past; from = n
func _map() -> PackedFloat32Array:
	var b := RenderingServer.get_rendering_device().texture_get_data(h.wake._a[h.wake._k], 0); var o := PackedFloat32Array(); o.resize(N * N * 4); for i in range(0, N * N * 4, 4): for e in 3: o[i + e] = b.decode_half((i + e) * 2)
	return o
## a slice of the trail `back` m behind the stern, 12 m long: how wide (m, where the water holds air), how much of that is white, how much of it is open water with air under it, how white the threads
func _slice(m: PackedFloat32Array, back: float) -> Array:
	var px := h.wake.size / N; var y0 := -x - 0.5 * Lab.L - back; var j0 := int((y0 - 12.0 - h.wake.c.y) / px + 0.5 * N); var c := 0; var white := 0; var open := 0; var rows := 0; var peak := 0.0; var in_ := 0; var inw := 0; var half := int(0.5 * Lab.B / px); var mid := int((0.0 - h.wake.c.x) / px + 0.5 * N)
	for j in range(j0, j0 + int(12.0 / px), 2):
		if j < 0 or j >= N: continue
		rows += 1
		for i in N:
			var k := (j * N + i) * 4; if absi(i - mid) < half: in_ += 1; inw += 1 if m[k] > 0.45 else 0
			if m[k + 1] < 0.10: continue
			c += 1; white += 1 if m[k] > 0.45 else 0; open += 1 if m[k] < 0.22 else 0; peak = maxf(peak, m[k])
	return [float(c) / maxi(rows, 1) * px, float(white) / maxi(c, 1), float(open) / maxi(c, 1), peak, float(inw) / maxi(in_, 1)]
func _process(_d: float) -> bool:
	n += 1; var k := n - from; if n == 3: sea.fft.set_process(false); RenderingServer.render_loop_enabled = false      # (nothing is looked at: no picture drawn; needs --fixed-fps)
	x -= v / 20.0; h.move(Transform3D(Basis.IDENTITY, Vector3(0, S, x)), Vector3(0, 0, -v), Vector3.ZERO); if n > 3: sea.fft.time_s += 0.05; sea.fft.step_now(); RenderingServer.force_sync()
	if k < 12: return false
	if stage == 0:
		var m := _map(); var q := []; for b: float in [3.0, 40.0, 90.0, 140.0]: q.append(_slice(m, b))
		var worst := 0; for f in m: worst += 0 if is_finite(f) else 1
		print("behind the stern: ", q)
		_ok("WW1", q[0][4] > 0.85, "just behind her, as wide as she is, %.0f %% of the water is white" % (100.0 * q[0][4]))
		# (a frigate's trail from above, plans/whitewater/refs/real_ships/20: 1.65 times her width right behind her, 2 to 2.1 times one to two lengths back)
		var wd := []; for e in q: wd.append(e[0] / Lab.B)
		_ok("WW2", wd[0] > 1.3 and wd[0] < 2.1 and wd[1] > 1.1 * wd[0] and wd[1] < 2.6 and wd[2] > 1.05 * wd[0] and wd[3] > wd[0], "it widens: %.1f, %.1f, %.1f, %.1f times her width at 3, 40, 90, 140 m" % wd)
		_ok("WW3", q[3][1] < 0.55 * q[0][1] and q[3][1] < q[1][1], "and opens: %.0f, %.0f, %.0f, %.0f %% white" % [100.0 * q[0][1], 100.0 * q[1][1], 100.0 * q[2][1], 100.0 * q[3][1]])
		_ok("WW4", q[2][2] > 0.15 and q[2][3] > 0.8, "a net, not a haze: at 90 m %.0f %% of it is clear holes, its whitest threads are %.2f" % [100.0 * q[2][2], q[2][3]])
		_ok("WW5", worst == 0, "no broken numbers"); stage = 1; v = 0.0; _ship(35.0); return false
	var m := _map(); var most := 0.0
	for i in range(0, m.size(), 4): most = maxf(most, m[i])
	_ok("WW6", most < 0.05, "lying still she leaves nothing (%.2f)" % most); h.free(); _ok("WW7", WakeWater.now == null and sea.fft.riders.filter(func(c: Callable) -> bool: return not c.is_valid()).is_empty(), "with her gone there is no wake")
	print("WAKE WATER ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true

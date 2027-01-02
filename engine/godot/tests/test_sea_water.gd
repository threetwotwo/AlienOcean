## The open sea's own foam (adapters/godot/sea_water.gd): near by the wake's water behind the gale's breakers, farther off the breakers' law on a wide map. One law at both scales, foam that stays behind when its crest has gone on and then dies, and nothing left when the storm is taken off.
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_sea_water.gd
extends SceneTree
const N := FftSea.FOAM_N
var bad := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _map(t: RID, at: int) -> PackedFloat32Array:      # one number of a map's first level
	var b := RenderingServer.get_rendering_device().texture_get_data(t, 0); var o := PackedFloat32Array(); o.resize(N * N); for i in N * N: o[i] = b.decode_half(i * 8 + at * 2)
	return o
var _dis: Array = []; var _der: Array = []
func _tap(m: PackedFloat32Array, u: Vector2) -> Vector4:
	var n := FftSea.NS; u = u * n - Vector2(0.5, 0.5); var i := Vector2i(floori(u.x), floori(u.y)); var k := u - Vector2(i); var o := Vector4.ZERO
	for q in 4: var at := (posmod(i.y + (q >> 1), n) * n + posmod(i.x + (q & 1), n)) * 4; o += (k.x if q & 1 else 1.0 - k.x) * (k.y if q >> 1 else 1.0 - k.y) * Vector4(m[at], m[at + 1], m[at + 2], m[at + 3])
	return o
func _drawn(x: Vector2, patch: Vector4) -> float:      # look/sea_waves.gdshaderinc sea_disp_at by the eye, on the maps themselves
	var X := x; var D := Vector3.ZERO
	for it in 8:
		D = Vector3.ZERO; var held := 0.0
		for c in 4:
			var d := _tap(_dis[c], X / patch[c]); var e := _tap(_der[c], X / patch[c]); var p := Vector3(e.z, e.w, d.w); var sq := -0.5 * (p.x + p.y) + sqrt(0.25 * (p.x - p.y) * (p.x - p.y) + p.z * p.z); var room := maxf(0.80 - held, 0.04)
			var f := room * (1.0 - exp(-sq / room)) / sq if sq > 1e-3 else 1.0; held += maxf(sq, 0.0) * f
			if c > 1: f = [0.40, 0.15][c - 2]
			D += Vector3(d.x * f, d.y * f, d.z)
		X = x - Vector2(D.x, D.y)
	return D.z
func _initialize() -> void:
	WhiteWater.declare_globals(); var f := FftSea.new(); root.add_child(f); f.set_process(false); f.set_params(SeaSpectrum.tank_storm(11, 40.0)); var w := SeaWater.new(f)
	for k in 4: await process_frame
	f.time_s = 60.0
	for i in 200:
		f.time_s += 1.0 / 25.0; f.step_now()
		if i % 4 == 3: await process_frame
	for k in 2: await process_frame
	var white := _map(f._fa, 0); var near := _map(w._a[w._k], 0); var air := _map(w._a[w._k], 1); var roll := _map(w._a[w._k], 3); var far_ := _map(w._w[w._wk], 0); var since := _map(w._w[w._wk], 2); var froll := _map(w._w[w._wk], 1); var broken := 0
	for i in N * N: broken += 0 if is_finite(near[i]) and is_finite(far_[i]) and is_finite(air[i]) else 1
	_ok("SW1", broken == 0, "no broken numbers")
	# the same sea at both scales: every wide texel in the near map's 400 m against the mean of the near ones it covers (4 x 4)
	var a := 0.0; var b := 0.0; var aa := 0.0; var bb := 0.0; var ab := 0.0; var c := 0; var q := int(SeaWater.WIDE / FftSea.FOAM_SIZE); var shift := (w._wc - f._foam_c) / (FftSea.FOAM_SIZE / N)
	for j in range(4, N / q - 4): for i in range(4, N / q - 4):
		var x := int((i - N / q / 2) * q + N / 2 + shift.x); var y := int((j - N / q / 2) * q + N / 2 + shift.y); if x < 0 or y < 0 or x > N - q or y > N - q: continue
		var s := 0.0
		for v in q: for u in q: s += white[(y + v) * N + x + u]
		s /= q * q; var t := far_[(j + N / 2 - N / q / 2) * N + i + N / 2 - N / q / 2]; a += s; b += t; aa += s * s; bb += t * t; ab += s * t; c += 1
	var r := (ab / c - a / c * b / c) / sqrt(maxf((aa / c - a / c * a / c) * (bb / c - b / c * b / c), 1e-12))
	_ok("SW2", r > 0.75 and absf(a - b) / maxf(a, b) < 0.35, "near and far are one sea: they agree by %.2f (1 = the same), foam %.3f near, %.3f far" % [r, a / c, b / c])
	# what stays behind: where the crest went on a moment ago, and where it broke long ago
	var left := 0.0; var ln := 0; var old := 0.0; var on := 0; var cover := 0.0
	for i in N * N:
		cover += 1.0 if far_[i] > 0.3 else 0.0
		if froll[i] < 0.05 and since[i] > 1.5 and since[i] < 4.0: left += far_[i]; ln += 1
		if froll[i] < 0.02 and since[i] >= 5.99: old += far_[i]; on += 1
	_ok("SW3", ln > 500 and left / maxi(ln, 1) > 0.25 and old / maxi(on, 1) < 0.5 * left / maxi(ln, 1), "1.5 to 4 s after a crest broke there is still foam there, %.2f in the mean (%d places); where none broke for 6 s %.2f" % [left / maxi(ln, 1), ln, old / maxi(on, 1)])
	_ok("SW4", cover / (N * N) > 0.03 and cover / (N * N) < 0.60, "%.0f %% of the far sea is white in a gale of force 11 (measured at sea, Monahan 1980: 44 %% at this wind)" % (100.0 * cover / (N * N)))
	var fm := 0.0; var am := 0.0; var k := 0
	for i in N * N: if roll[i] < 0.02 and near[i] + air[i] > 0.05: fm += near[i]; am += air[i]; k += 1
	_ok("SW5", k > 5000 and am / k > 0.05, "behind the crests the water holds air (%.2f) under its foam (%.2f)" % [am / maxi(k, 1), fm / maxi(k, 1)])
	# a gale draws old foam out down the wind: across it the foam changes faster than along it
	var wd: Vector2 = Vector2(f.foam.wind).normalized(); var la := 0.0; var lc := 0.0
	for y in range(8, N - 8, 2): for x in range(8, N - 8, 2):
		var i := y * N + x; if roll[i] > 0.02 or near[i] < 0.1: continue
		var gx := near[i + 2] - near[i - 2]; var gy := near[i + 2 * N] - near[i - 2 * N]; la += absf(gx * wd.x + gy * wd.y); lc += absf(gx * -wd.y + gy * wd.x)
	_ok("SW7", lc > 1.08 * la, "old foam lies in threads down the wind: across them it changes %.2f times as fast as along them" % (lc / maxf(la, 1e-6)))
	# the height a swimmer is told (fetched .15 s ago, as in the game at 30 pictures a second) against the sea that is drawn now
	FftSea.wait = true; f.time_s += 0.13; f.step_now(); await process_frame; await process_frame; f.time_s += 0.10; f.step_now(); await process_frame; await process_frame; f.time_s += 0.15
	var told := PackedFloat32Array(); var late := PackedFloat32Array(); var P: Array = []; for i in 300: P.append(Vector2(fmod(i * 37.7, 390.0), fmod(i * 91.3, 390.0)))
	var us := Time.get_ticks_usec(); for q_: Vector2 in P: told.append(f.height_at(q_.x, q_.y))
	us = Time.get_ticks_usec() - us; var t_ := f._ha_t; f._ha_t = -1.0; for q_: Vector2 in P: late.append(f.height_at(q_.x, q_.y))
	f._ha_t = t_; f.step_now(); await process_frame; await process_frame; var e0 := 0.0; var e1 := 0.0; var e2 := 0.0
	for c_ in 4: _dis.append(f.read_layer("disp", c_)); _der.append(f.read_layer("deriv", c_))
	for i in P.size(): var h := _drawn(Vector2(P[i].x, -P[i].y), f.patch); e0 += pow(late[i] - h, 2.0); e1 += pow(told[i] - h, 2.0); e2 += pow(f.height_at(P[i].x, P[i].y) - h, 2.0)
	FftSea.wait = false; e0 = sqrt(e0 / P.size()); e1 = sqrt(e1 / P.size()); e2 = sqrt(e2 / P.size())
	_ok("SW8", e1 < 0.21 and e2 < 0.04 and e1 < 0.5 * e0, "a swimmer is told where the storm's water stands to %.2f m (fetched this moment %.2f, as it was .15 s ago %.2f off), %.0f us each" % [e1, e2, e0, float(us) / P.size()])
	w.leave(); _ok("SW6", f.riders.is_empty() and SeaWater.now == null, "taken off, nothing of it stays")
	print("SEA WATER ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)

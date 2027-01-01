## Hull wave (adapters/godot/hull_wave.gd, look/hull_wave.glsl): the water a ship's hull shoves aside. Its form is read off the mesh; a ship that lies still throws nothing; the harder it strikes the higher the water goes; what is thrown stays one joined sheet,
## goes round the hull and not through it; with the ship gone nothing is left of it.
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 20 -s res://tests/test_hull_wave.gd
extends SceneTree
const Lab := preload("res://tools/storm_lab.gd")
var bad := 0; var sea := SeaSurface.new(); var h: HullWave; var n := 0; var t := 0.0; var y := 0.0; var v := Vector3.ZERO; var x := 0.0; var high := {}; var S := LagoonWaterField.SURFACE_Y; var stage := 0; var from := 0; var inside := 0; var seen := 0; var far_ := []; var strange := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	root.size = Vector2i(320, 180); var cam := Camera3D.new(); root.add_child(cam); root.add_child(sea); cam.look_at_from_position(Vector3(40, S + 14, 40), Vector3(0, S, 0)); var p := SeaSpectrum.tank_storm(8, 40.0); p.foam_on = true; sea.take(p); sea.fft.foam_eye = Vector2.ZERO
	var mesh: Mesh = (Lab.stand_in().get_child(0) as MeshInstance3D).mesh; var tab := HullWave.table(mesh); var im: Image = tab.img; var e := 0.0
	for u: float in [0.2, 0.5, 0.7]: for q: float in [0.45, 0.6, 0.9]:      # (against the law the hull was built by)
		var z := -(u - 0.5) * Lab.L; var yy := lerpf(-Lab.DRAFT, Lab.sheer(u), q); var c := im.get_pixel(roundi((z - tab.z.x) / (tab.z.y - tab.z.x) * (im.get_width() - 1)), roundi((yy - tab.y.x) / (tab.y.y - tab.y.x) * (im.get_height() - 1))); e = maxf(e, absf(c.r - 0.5 * Lab.B * Lab.half(u, q)))
	_ok("HW1", e < 0.35, "its form read off the mesh is the hull's own to %.2f m" % e)
	h = HullWave.new(sea.fft, tab); root.add_child(h)
func _bits() -> Array:      # [how many in the air, highest over the sea's still level, m3]
	var rd := RenderingServer.get_rendering_device(); if not h.ta.is_valid(): return [0, 0.0, 0.0]
	var a := rd.texture_get_data(h.ta, 0).to_float32_array(); var b := rd.texture_get_data(h.tb, 0).to_float32_array(); var c := 0; var top := -99.0; var m := 0.0; var wide := 4 * HullWave.S
	for r in HullWave.AGES: for s in 2 * HullWave.S:
		var i := (r * wide + s) * 4; if a[i + 3] < 1e-4 or b[i + 3] < 0.0: continue
		c += 1; top = maxf(top, a[i + 2]); m += a[i + 3]; var w := Vector3(a[i], S + a[i + 2], -a[i + 1]) - Vector3(0, S + y, x); if not is_finite(w.length()) or w.length() > 120.0: strange += 1
		if w.y > h.hull.y.x and w.y < 5.0 and w.z < h.hull.z.x and w.z > h.hull.z.y and b[i + 3] < 1.0: seen += 1; var im: Image = h.hull.img; var hw := im.get_pixel(clampi(roundi((w.z - h.hull.z.x) / (h.hull.z.y - h.hull.z.x) * (im.get_width() - 1)), 0, im.get_width() - 1), clampi(roundi((w.y - h.hull.y.x) / (h.hull.y.y - h.hull.y.x) * (im.get_height() - 1)), 0, im.get_height() - 1)).r; inside += 1 if absf(w.x) < hw - 0.3 else 0
		if (s + 1) % HullWave.S != 0 and a[i + 7] > 1e-4 and b[i + 7] >= 0.0: far_.append(Vector3(a[i] - a[i + 4], a[i + 1] - a[i + 5], a[i + 2] - a[i + 6]).length())
	return [c, top, m]
func _process(_d: float) -> bool:
	n += 1; var k := n - from; if n == 3: sea.fft.set_process(false); RenderingServer.render_loop_enabled = false      # (nothing is looked at here: the sea and the sheet are worked out, no picture drawn; needs --fixed-fps)
	const DT := 1.0 / 20.0
	# four turns: lying still in what waves there are; then let down at 0, 4 and 8 m/s while it makes 7 m/s, from 3 m up
	if stage > 0: v = Vector3(0, -[0.0, 0.0, 4.0, 8.0][stage] if y > -2.5 else 0.0, -7.0); y += v.y * DT; x += v.z * DT
	h.move(Transform3D(Basis.IDENTITY, Vector3(0, S + y, x)), v, Vector3.ZERO)
	if n > 3: sea.fft.time_s += DT; sea.fft.step_now(); RenderingServer.force_sync()
	if k == 8 and stage == 0: var q := _bits(); _ok("HW2", q[2] < 0.5, "lying still in a gale it throws %.2f m3" % q[2]); stage = 1; from = n; y = 3.0; x = 0.0; return false
	if stage > 0 and k % 2 == 0: var q := _bits(); high[stage] = maxf(high.get(stage, -99.0), q[1]); high[stage + 10] = maxf(high.get(stage + 10, 0.0), q[2])
	if stage > 0 and k >= 20:
		if stage == 3: return _end()
		stage += 1; from = n; y = 3.0; x = 0.0; h._first = true
	return false
func _end() -> bool:
	_ok("HW3", high[2] > high[1] + 0.3 and high[3] > high[2] + 2.0, "let down at 0, 4 and 8 m/s the water goes %.1f, %.1f, %.1f m over the sea (%.0f, %.0f, %.0f m3 in the air)" % [high[1], high[2], high[3], high[11], high[12], high[13]])
	far_.sort(); _ok("HW4", strange == 0 and far_.size() > 500 and far_[far_.size() / 2] < 1.0 and far_[int(far_.size() * 0.98)] < 4.0, "it stays one sheet: neighbours %.2f m apart (the middle one), %.2f m (the 98th of 100)" % [far_[far_.size() / 2], far_[int(far_.size() * 0.98)]])
	_ok("HW5", seen > 100 and inside < 0.02 * seen, "%d of %d bits beside the hull were inside it" % [inside, seen]); h.free(); _ok("HW6", HullWave.now == null and sea.fft.riders.filter(func(c: Callable) -> bool: return not c.is_valid()).is_empty(), "with the ship gone nothing of it is left")
	print("HULL WAVE ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true

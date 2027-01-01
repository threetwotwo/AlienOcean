## Glowing plankton (thread "Make creatures glow through the plankton", 29 Dec 2026; Gary: "Creatures moving through water would shine and leave light trails"). A body the size of a
## fish swims through the box of water at SPEED, stops, and the water is read back.
##  P1 whoever stands still lights nothing   P2 whoever swims shines, and behind it lies a trail   P3 the trail outlives the flash and is gone in the end   P4 no dome of light before it
##  P5 the water never runs faster than what stirs it, and calms down   P6 sparks are born where it swam, few at a time, and go out   P7 by day nothing is worked out or drawn, at night it is
##  P9 a trail kept slim is narrower and holds less light, and is still there
##  P8 speeds are right below 60 pictures a second too
## Planted fault "-- numb" (bodies do not touch the water) must fail P2.
## Needs the renderer (compute): xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_plankton.gd [-- numb]
extends SceneTree
const SPEED := 1.5; const R := 0.10
var ok := true; var numb := false; var p: Plankton; var rd: RenderingDevice
func _say(good: bool, n: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", n, " ", what)
func _initialize() -> void: _run.call_deferred()
var slim_ := 0.0      # how slim this body's trail is kept (Plankton.SLIM)
func _swim(x: float, v: float, dt := 1.0 / 60.0) -> void:
	var w := 0.0 if numb else 1.0; p.step(PackedVector4Array([Vector4(x, 0, 0, R), Vector4(x - 0.3, 0, 0, R * 0.7), Vector4(v, 0, 0, w), Vector4(v, 0, 0, slim_)]), dt); rd.submit(); rd.sync()
func _read(k: String) -> PackedByteArray: return rd.texture_get_data(p._tex[k], 0)
func _glow(at: Vector3) -> Vector2:      # the brightest after-glow and flash within a hand's breadth
	var n := Plankton.WATER * 2; var h := Plankton.CELL * 0.5; var b := _read("d%d" % p._side); var o := Vector2.ZERO; var c := Vector3i((at / h).floor())
	for k in range(-1, 2): for j in range(-1, 2): for i in range(-1, 2):
		var q := Vector3i(posmod(c.x + i, n.x), posmod(c.y + j, n.y), posmod(c.z + k, n.z)); var a := (q.x + n.x * (q.y + n.y * q.z)) * 8; o = Vector2(maxf(o.x, b.decode_half(a)), maxf(o.y, b.decode_half(a + 2)))
	return o
## the trail .5 to 2 m behind x: all its light, and how far from the middle line it is still seen (m): at least a quarter as bright as a plain trail's brightest ring, the same bound for both
var _bright := 0.0
func _trail(x: float) -> Vector2:
	var n := Plankton.WATER * 2; var h := Plankton.CELL * 0.5; var b := _read("d%d" % p._side); var rings := PackedFloat32Array(); rings.resize(64); var many := rings.duplicate(); var all := 0.0
	for i in range(int((x - 2.0) / h), int((x - 0.5) / h)): for j in range(-24, 24): for k in range(-24, 24):
		var a := (posmod(i, n.x) + n.x * (posmod(j, n.y) + n.y * posmod(k, n.z))) * 8; var l := b.decode_half(a) + b.decode_half(a + 2); var r := mini(int(Vector2(j + 0.5, k + 0.5).length()), 63); all += l; rings[r] += l; many[r] += 1.0
	for r in 64: rings[r] /= maxf(many[r], 1.0)
	if slim_ == 0.0: _bright = rings[0]; for r in 64: _bright = maxf(_bright, rings[r])
	for r in range(62, -1, -1): if rings[r] >= 0.25 * _bright: return Vector2(all, (r + 0.5 + (rings[r] - 0.25 * _bright) / maxf(rings[r] - rings[r + 1], 1e-9)) * h)
	return Vector2(all, 0.0)
func _fastest() -> float:
	var b := _read("w%d" % p._side); var m := 0.0
	for i in range(0, b.size(), 8): m = maxf(m, Vector3(b.decode_half(i), b.decode_half(i + 2), b.decode_half(i + 4)).length_squared())
	return sqrt(m)
func _sparks() -> Array:
	var f := _read("sparks").to_float32_array(); var o := []
	for i in Plankton.SPARKS: var a := (i / 128 * 2 * 128 + i % 128) * 4; if f[a + 3] > 0.003: o.append(Vector3(f[a], f[a + 1], f[a + 2]))
	return o
func _run() -> void:
	numb = "numb" in OS.get_cmdline_user_args(); rd = RenderingServer.create_local_rendering_device()
	if rd == null: print("FAIL P1 no renderer"); quit(1); return
	p = Plankton.new(); p.build(rd); var x := -2.0
	for i in 30: _swim(x, 0.0)
	var g := _glow(Vector3(x, R + 0.05, 0)); _say(maxf(g.x, g.y) < 0.02 and _sparks().is_empty(), "P1", "standing still: %.3f" % maxf(g.x, g.y))
	var top := 0.0
	for i in 150: x += SPEED / 60.0; _swim(x, SPEED); if i % 50 == 49: top = maxf(top, _fastest())
	var side := R + 0.04; var by := _glow(Vector3(x - 0.15, side, 0)); var back := _glow(Vector3(x - 1.5, 0, 0)); var far := _glow(Vector3(x - 0.3 - SPEED * 1.6, 0, 0)); var ahead := _glow(Vector3(x + R + 0.30, 0, 0))
	# (29 Dec, 14:57Z and 15:12Z, Gary: "shorten the half life", "make falloff higher so the rim is heightened": the tail is about half as bright as it was, gone sooner, with fewer sparks; P2, P3 and P6 ask for that much less)
	# (the skin asked 0.25 before 29 Dec, 08:47Z, Gary: "Brightest where the water shears the most": torn water behind it leads now, the skin itself has its own points, plankton_skin.gd)
	_say(by.y > 0.10 and back.x > 0.12, "P2", "at its skin %.2f, 1.5 m behind it %.2f" % [by.y, back.x])
	var bright := _sparks(); var close := bright.filter(func(q): return Vector2(q.y, q.z).length() < 0.7 and q.x < x + 0.4 and q.x > -2.6).size()
	for i in 40: _swim(x, 0.0)
	var after := _glow(Vector3(x - 1.0, 0, 0)); var mid := _fastest()
	for i in 350: _swim(x, 0.0, 1.0 / 30.0)
	var end := _glow(Vector3(x - 1.0, 0, 0)); var late := _fastest()
	_say(after.x > 0.07 and maxf(end.x, end.y) < 0.03, "P3", "1.0 m behind: %.2f two thirds of a second after it stopped, %.3f after twelve" % [after.x, maxf(end.x, end.y)])
	_say(maxf(ahead.x, ahead.y) < 0.12 * maxf(by.y, 0.01) + 0.02, "P4", "0.3 m before its nose: %.3f" % maxf(ahead.x, ahead.y))
	_say(top < 1.35 * SPEED and mid < top + 0.01 and late < 0.25 * SPEED, "P5", "fastest water %.2f m/s, then %.2f, then %.2f" % [top, mid, late])
	_say(bright.size() > 2 and bright.size() < 2500 and close == bright.size() and _sparks().is_empty(), "P6", "%d sparks, %d of them on its way, %d in the end" % [bright.size(), close, _sparks().size()])
	# her trail and Atlas's are kept slim (1 Jan 2027; Gary, 30 Dec: "comet trails of her and atlas might need to be even tighter so they do not hog the screen/view, when observing other animals")
	var wide := Vector2.ZERO
	for s: float in [0.0, Plankton.SLIM.girl]:
		p.free(); p = Plankton.new(); p.build(rd); slim_ = s; x = -2.0
		for i in 120: x += SPEED / 60.0; _swim(x, SPEED)
		var t := _trail(x)
		if s == 0.0: wide = t
		else: _say(t.y < 0.8 * wide.y and t.x < 0.6 * wide.x and t.x > 0.1 * wide.x, "P9", "a slim trail is %.2f m wide to each side, a plain one %.2f; it holds %.0f %% of its light" % [t.y, wide.y, 100.0 * t.x / maxf(wide.x, 1e-6)])
	p.free(); rd.free(); rd = null
	# in a picture of its own: day and night
	var q := Plankton.new(); var lux := [1.0e4]; q.lux = func(): return lux[0]
	q.parts_fn["one"] = func(): var u: float = Engine.get_physics_frames() / 60.0; return [[Vector3(u, 0, -3), Vector3(u - 0.3, 0, -3), R]]
	root.add_child(q); var cam := Camera3D.new(); root.add_child(cam); cam.make_current()
	for i in 6: await physics_frame; await process_frame
	var day: bool = q._quad.visible or q._frame > 0; lux[0] = 0.007
	for i in 6: await physics_frame; await process_frame
	_say(not day and q._quad.visible and q._frame > 0, "P7", "by day drawn: %s; at night drawn: %s" % [day, q._quad.visible])
	# however few pictures a second, a body is as fast as it is: 1 m/s by the ticks
	var told := []; q.set_process(false)
	for gap in [1, 2, 4]:
		await physics_frame; q.gather(q.middle)
		for i in gap: await physics_frame
		var o := q.gather(q.middle); told.append(Vector3(o[2].x, o[2].y, o[2].z).length() if o.size() > 2 else 0.0)
	_say(told.all(func(v): return absf(v - 1.0) < 0.05), "P8", "1 m/s, looked at every 1, 2 and 4 ticks: %s" % [told]); q.set_process(false); q.queue_free(); cam.queue_free(); await process_frame
	print("ALL PASS" if ok else "SOME FAILED"); quit(0 if ok else 1)

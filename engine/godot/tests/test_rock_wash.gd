## Rock wash (look/rock_wash.glsl) against what is known of waves that meet stone (2 Jan 2027). One wave train of height H, length from its period in deep water; the rock as plain heights.
##   RW1 still water over a rough rock stays still     RW2 a wall: the crest before it stands twice as high (linear waves: 2.0 a)     RW3 a slope of 45 degrees: 1.0 to 2.0 H (Keller, small waves: sqrt(pi / 2b) = 1.41 H; waves as steep as these climb higher)
##   RW4 a round rock: higher before it than beside it and behind it, drains wholly between waves     RW5 no step where the pool meets the sea     RW6 a ledge with the deep beside it: where the sheet falls off it the sea has no hole (2 Jan: up to a metre deep, in the film from the sunny side)
##   A body that moves (Gary, 2 Jan: "Climbing surfaces"), a raft of 12 x 5 m: RW7 at 5 m/s over a still sea its deck stays dry and the sea round it has neither holes nor towers     RW8 what lies on its deck behind a low wall goes along with it, and piles up forward when it brakes
##   RW9 it comes up from 2 m under: the water runs off it and no spike is left standing
##   RW10 what it beats white becomes foam in the touched water's own map (look/sea_touch_wake.glsl): there where the pool is white, none without a pool, and old foam outlives the white that made it. FOAM=1: only this
##   RW11 a hull told as balls holds no water: whatever lies on her can run down to her side
##   RW12 a stone that leans out over the sea is a roof, not a wall: under it the water stands on what lies below. A stone in the water line is solid to its top, also where two stones run into each other. SHAPE=1: only this
##   xvfb-run godot --path . --rendering-driver vulkan -s res://tests/test_rock_wash.gd
extends SceneTree
const N := RockWash.N; var bad := 0; var w: RockWash; var got := {}
func _initialize() -> void: _run.call_deferred()
func _say(n: String, ok: bool, s: String) -> void: bad += 0 if ok else 1; print(n, " ", s, ": ", "PASS" if ok else "FAIL")
func _go(bed: Callable, size: float, a: float, tp: float, secs: float, each: Callable) -> void:
	w = RockWash.new(); w.at = Vector4(0, 0, size, 1); var om := TAU / tp; w.depth = 9.81 / (om * om); w.test = Vector4(a, om * om / 9.81, om, 1); w.way = Vector2.RIGHT
	var b := PackedFloat32Array(); b.resize(N * N); for j in N * N: var x := (float(j % N) + 0.5) / N * size - 0.5 * size; var y := (floorf(float(j) / N) + 0.5) / N * size - 0.5 * size; b[j] = maxf(bed.call(x, y), -w.depth)
	w.bed_from(b, size, w.depth)
	var n := int(secs * 30.0)
	for k in n: RenderingServer.call_on_render_thread(_one.bind(k / 30.0, k % 3 == 0)); if k % 10 == 0: RenderingServer.force_sync()
	RenderingServer.force_sync(); for k: int in got.keys().filter(func(q): return q is int): each.call(k / 30.0, got[k][0], got[k][1])
	got.clear(); w.leave(); RenderingServer.force_sync()
func _ride(form: Callable, way: Callable, secs: float, each: Callable, wet := 0.0) -> void:
	w = RockWash.new(); w.at = Vector4(0, 0, 30.0, 1); w.depth = 6.0; w.test = Vector4(0, 0.1, 1, 1); w._rides = true; w._mid = Vector4(0, 0, 14.0, w.stream); var b := PackedFloat32Array(); b.resize(N * N * 4)
	for j in N * N: var x := (float(j % N) + 0.5) / N * 14.0 - 7.0; var z := -((floorf(float(j) / N) + 0.5) / N * 14.0 - 7.0); var o := Vector2(maxf(absf(x) - 2.5, 0.0), maxf(absf(z) - 6.0, 0.0)).length(); b[j * 4] = form.call(x, z) if o <= 0.0 else -99.0; b[j * 4 + 1] = o
	w._form = b
	for k in int(secs * 30.0):
		var t := k / 30.0; var x: Transform3D = way.call(t); w.move(x, (x.origin - (way.call(t - 1.0 / 30.0) as Transform3D).origin) * 30.0)
		RenderingServer.call_on_render_thread(_one.bind(t, k % 3 == 0)); RenderingServer.force_sync(); if k == 0 and wet > 0.0: RenderingServer.call_on_render_thread(_wets.bind(wet)); RenderingServer.call_on_render_thread(_one.bind(0.001, true)); RenderingServer.force_sync()
	RenderingServer.force_sync(); for k: int in got.keys().filter(func(q): return q is int): each.call(k / 30.0, got[k][0], got[k][1])
	got.clear(); w.leave(); RenderingServer.force_sync()
func _wets(h: float) -> void:      # water on its deck
	var rd := RenderingServer.get_rendering_device(); var s := rd.texture_get_data(w._im.now, 0).to_float32_array()
	for j in N * N: var z := -((floorf(float(j) / N) + 0.5) / N * 30.0 - 15.0); var x := (float(j % N) + 0.5) / N * 30.0 - 15.0; if absf(x) < 1.9 and absf(z) < 5.4: s[j * 4] = h
	rd.texture_update(w._im.now, 0, s.to_byte_array())
func _one(t: float, read: bool) -> void:
	var rd := RenderingServer.get_rendering_device(); w._step(rd, t)
	if read: got[int(round(t * 30.0))] = [rd.texture_get_data(w._im.now, 0).to_float32_array(), rd.texture_get_data(w._im.top, 0)]
func _run() -> void:
	await process_frame; if OS.get_environment("SHAPE") != "": _roofs(); print("ROCK WASH ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return
	if OS.get_environment("FOAM") != "": _foams(); _hollows(); print("ROCK WASH ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return
	if OS.get_environment("RAFT") == "": _stones(); _foams(); _hollows(); _roofs()
	_raft(); print("ROCK WASH ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)
func _hollows() -> void:
	var r := RockWash.new(); var q := PackedFloat32Array(); for x in 4: for z in 3: q.append_array([x * 0.7 - 1.05, 0.1 * sin(5.0 * x + 3.0 * z), z * 0.7 - 0.7, 0.5])
	r._heaps(q, Vector2.ZERO, 3.6); var f := r._form; var pits := 0; var on := 0
	for iy in range(1, N - 1): for ix in range(1, N - 1):
		var j := iy * N + ix; var h := f[j * 4]; if h < -90.0: continue
		on += 1; var low := INF; for d: int in [-1, 1, -N, N]: low = minf(low, f[(j + d) * 4])
		pits += 1 if low > h + 1e-5 else 0
	var gap: float = f[(int((0.35 / 3.6 + 0.5) * N) * N + N / 2) * 4]      # (midway between four of them, where none reaches)
	_say("RW11", on > 5000 and pits == 0 and gap > -90.0, "a hull of 12 balls: %d hollows in %d places; between four of them she stands at %.2f m" % [pits, on, gap])
func _roofs() -> void:
	var f := PackedVector3Array(); for q: Array in [[0, 3, 1.0], [0, -1, 1.5], [6, 0.2, 1.0], [-6, 0, 1.5], [-6, 1.2, 0.5]]: var m := SphereMesh.new(); m.radius = q[2]; m.height = 2.0 * q[2]; m.radial_segments = 48; m.rings = 24; f.append_array(Transform3D(Basis.IDENTITY, Vector3(q[0], q[1] + 7.0, 0)) * m.get_faces())
	var t := Time.get_ticks_usec(); var b := RockWash.solid(f, Vector2.ZERO, 20.0, 7.0, 5.0); t = Time.get_ticks_usec() - t; var is_ := func(x: float) -> float: return b[128 * N + int(round(x / 20.0 * N + 127.5))]
	var is_at := [is_.call(0.0), is_.call(6.0), is_.call(-6.0), is_.call(3.0)]; var hi := 0; for h: float in b: hi += int(h > 1.75)
	_say("RW12", absf(is_at[0] - 0.5) < 0.03 and absf(is_at[1] - 1.2) < 0.03 and absf(is_at[2] - 1.7) < 0.03 and absf(is_at[3] + 5.0) < 0.01 and hi == 0, "under the roof %.2f m (0.50), a stone in the water line %.2f (1.20), two in each other %.2f (1.70), beside them %.2f (-5.00); %d places too high; %.0f ms" % (is_at + [hi, t / 1000.0]))
func _foams() -> void:
	var p := TouchPool.new(); RenderingServer.force_sync(); p.scale = 4.0; p.wide = 4.8; p.law = Vector4(TouchPool.LAW.x, 0.76, 16.0, 0.16); var size := 24.0
	var none := [0.0]; for k in 30: p.step(1.0 / 30.0)
	RenderingServer.force_sync(); for v in p.read("white", 1): none[0] = maxf(none[0], absf(v))
	w = RockWash.new(); w.at = Vector4(0, 0, size, 1); var om := TAU / 4.0; w.depth = 9.81 / (om * om); w.test = Vector4(0.5, om * om / 9.81, om, 1); w.way = Vector2.RIGHT; var b := PackedFloat32Array(); b.resize(N * N)
	for j in N * N: var x := (float(j % N) + 0.5) / N * size - 0.5 * size; var y := (floorf(float(j) / N) + 0.5) / N * size - 0.5 * size; b[j] = maxf(2.5 - 1.5 * maxf(Vector2(x, y).length() - 4.0 + 2.5 / 1.5, 0.0), -w.depth)
	w.bed_from(b, size, w.depth); RockWash.now = w; var at_ := [0.0, 0.0]
	for k in 270: RenderingServer.call_on_render_thread(_one.bind(k / 30.0, k == 269)); p.step(1.0 / 30.0); if k % 10 == 0: RenderingServer.force_sync()
	RenderingServer.force_sync(); var f := p.read("white", 1); var t: PackedByteArray = got[269][1]; var L: float = TouchPool.SIZE[1] * 4.0; var all := 0.0
	for j in N * N:
		if t.decode_half(j * 8 + 4) < 0.5 or t.decode_half(j * 8 + 2) < 0.2: continue
		var x := (float(j % N) + 0.5) / N * size - 0.5 * size; var y := (floorf(float(j) / N) + 0.5) / N * size - 0.5 * size; if maxf(absf(x), absf(y)) > 0.4 * size: continue
		at_[0] += 1.0; at_[1] += 1.0 if f[(posmod(int(floorf(y / L * N)), N) * N + posmod(int(floorf(x / L * N)), N)) * 4] > 0.15 else 0.0
	for k in range(0, f.size(), 4): all += f[k] * pow(L / N, 2.0)
	got.clear(); w.leave(); RenderingServer.force_sync(); for k in 60: p.step(1.0 / 30.0)
	RenderingServer.force_sync(); var rest := 0.0; f = p.read("white", 1); for k in range(0, f.size(), 4): rest += f[k] * pow(L / N, 2.0)
	_say("RW10", none[0] < 1e-4 and at_[0] > 20.0 and at_[1] > 0.8 * at_[0] and rest > 0.3 * all and rest < all, "where the pool is white the map has foam in %.0f %% of %d places; %.0f m2 in all, %.0f two seconds after the pool is gone; without one %.4f" % [100.0 * at_[1] / maxf(at_[0], 1.0), int(at_[0]), all, rest, none[0]])
func _stones() -> void:
	var rough := func(x: float, y: float) -> float: return 2.0 - 0.9 * Vector2(x, y).length() + 0.3 * sin(3.0 * x) * sin(2.3 * y)
	var most := [0.0]; _go(rough, 16.0, 0.0, 4.0, 3.0, func(_t: float, s: PackedFloat32Array, _u: PackedByteArray) -> void: for j in range(0, N * N, 7): most[0] = maxf(most[0], absf(s[j * 4 + 1]) + absf(s[j * 4 + 2])))
	_say("RW1", most[0] < 0.01, "still water round a rough rock goes at %.4f m/s at most" % most[0])
	var H := 1.0; var high := [-9.0, 9.0]
	_go(func(x: float, _y: float) -> float: return 6.0 if x > 4.0 else -99.0, 32.0, 0.5 * H, 5.0, 14.0, func(t: float, s: PackedFloat32Array, _u: PackedByteArray) -> void: if t > 8.0: var j := (128 * N + int((3.6 / 32.0 + 0.5) * N)) * 4; high[0] = maxf(high[0], s[j] - w.depth); high[1] = minf(high[1], s[j] - w.depth))
	_say("RW2", high[0] > 0.8 * H and high[0] < 1.3 * H, "waves of %.1f m before a wall: %.2f to %.2f m (1.0 by the law)" % [H, high[1], high[0]])
	high = [-9.0, 0.0]; _go(func(x: float, _y: float) -> float: return minf(x - 4.0, 5.0), 32.0, 0.5 * H, 5.0, 14.0, func(t: float, s: PackedFloat32Array, _u: PackedByteArray) -> void:
		if t > 8.0:
			for i in N: var x := (i + 0.5) / N * 32.0 - 16.0; if s[(128 * N + i) * 4] > 0.01 and x > 4.0: high[0] = maxf(high[0], x - 4.0))
	_say("RW3", high[0] > 1.0 * H and high[0] < 2.0 * H, "on a slope of 45 degrees they climb %.2f m (1.4 by the law)" % high[0])
	var up := [-9.0, -9.0, -9.0, 9.0]; var seam := [0.0]; var fast := [0.0]; var R := 4.0
	_go(func(x: float, y: float) -> float: return 2.5 - 1.5 * maxf(Vector2(x, y).length() - R + 2.5 / 1.5, 0.0), 24.0, 0.5 * H, 4.0, 12.0, func(t: float, s: PackedFloat32Array, u: PackedByteArray) -> void:
		if t < 6.0: return
		for g in 3:
			var way: Vector2 = [Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][g]; var r := 0.5; while r < 8.0:
				var q := way * r; var j := (int((q.y / 24.0 + 0.5) * N) * N + int((q.x / 24.0 + 0.5) * N)) * 4; if s[j] > 0.01: up[g] = maxf(up[g], w._bed[j] + s[j]); up[3] = minf(up[3], w._bed[j] + s[j]) if g == 0 else up[3]; break
				r += 0.09
		for i in range(4, N, 9): seam[0] = maxf(seam[0], absf(u.decode_half((3 * N + i) * 8))); seam[0] = maxf(seam[0], absf(u.decode_half((i * N + 3) * 8)))
		for j in range(0, N * N, 11): fast[0] = maxf(fast[0], absf(s[j * 4 + 1]) if is_finite(s[j * 4 + 1]) else 1e9))
	_say("RW4", up[0] > up[1] and up[0] > up[2] and up[0] > 0.8 * H and up[0] < 2.5 * H, "a round rock in waves of %.1f m: %.2f m up before it, %.2f beside, %.2f behind; down to %.2f between them; fastest %.1f m/s" % [H, up[0], up[1], up[2], up[3], fast[0]])
	_say("RW5", seam[0] < 0.04 * H, "where the pool meets the sea it is %.3f m beside it at most" % seam[0])
	var hole := [0.0, 0]; _go(func(x: float, y: float) -> float: return -99.0 if Vector2(x, y).length() > 3.0 else (-0.2 if Vector2(x, y).length() > 1.5 else 2.5), 17.0, 0.5 * H, 4.5, 11.0, func(t: float, s: PackedFloat32Array, _u: PackedByteArray) -> void:
		if t < 6.0: return
		for g in 64:
			var way := Vector2.from_angle(TAU * g / 64.0); var at := func(r: float) -> int: return (int((way.y * r / 17.0 + 0.5) * N) * N + int((way.x * r / 17.0 + 0.5) * N)) * 4
			for r: float in [3.07, 3.13, 3.2]:
				var j: int = at.call(r); var k: int = at.call(3.6); if w._bed[j] > -2.0 or w._bed[k] > -2.0: continue
				var d := (w._bed[k] + s[k]) - (w._bed[j] + s[j]); hole[0] = maxf(hole[0], d); hole[1] += 1 if d > 0.3 * H else 0)
	_say("RW6", hole[1] == 0, "under what falls off a ledge the sea is %.2f m lower than beside it at most" % hole[0])
func _raft() -> void:
	# a raft: x -2.5 .. 2.5, z -6 .. 6, its deck .8 m over its own middle
	var flat := func(_x: float, _z: float) -> float: return 0.8
	var tub := func(x: float, z: float) -> float: return 1.5 if absf(x) > 2.0 or absf(z) > 5.5 else 0.8
	var deck := [0.0, 0.0, 0.0]; _ride(flat, func(t: float) -> Transform3D: return Transform3D(Basis(), Vector3(0, 0, -5.0 * t)), 5.0, func(t: float, s: PackedFloat32Array, u: PackedByteArray) -> void:
		if t < 1.0: return
		for j in range(0, N * N, 5):
			var z := -((floorf(float(j) / N) + 0.5) / N * 30.0 - 15.0); var x := (float(j % N) + 0.5) / N * 30.0 - 15.0; if absf(x) < 2.2 and absf(z) < 5.7: deck[0] = maxf(deck[0], s[j * 4])
			else: var d := u.decode_half(j * 8); deck[1] = maxf(deck[1], d); deck[2] = minf(deck[2], d))
	_say("RW7", deck[0] < 0.02 and deck[1] < 1.2 and deck[2] > -1.2, "a raft at 5 m/s: %.3f m of water on its deck, the sea beside it %.2f to %.2f m" % deck)
	var kept := [0.0, 0.0, 0.0, 0.0]; _ride(tub, func(t: float) -> Transform3D: return Transform3D(Basis(), Vector3(0, 0, -5.0 * minf(t, 2.5))), 3.2, func(t: float, s: PackedFloat32Array, _u: PackedByteArray) -> void:
		var all := 0.0; var fore := 0.0
		for j in N * N: var z := -((floorf(float(j) / N) + 0.5) / N * 30.0 - 15.0); var x := (float(j % N) + 0.5) / N * 30.0 - 15.0; if absf(x) < 1.9 and absf(z) < 5.4: all += s[j * 4]; fore += s[j * 4] if z < 0.0 else 0.0
		if t < 0.1: kept[0] = all
		elif t < 2.5: kept[1] = all; kept[2] = fore / maxf(all, 1e-3)
		else: kept[3] = maxf(kept[3], fore / maxf(all, 1e-3)), 0.3)
	_say("RW8", kept[1] > 0.9 * kept[0] and absf(kept[2] - 0.5) < 0.12 and kept[3] > 0.58, "of the water on its deck %.0f %% is there after 2.5 s, %.0f %% of it on the fore half; when it stops up to %.0f %%" % [100.0 * kept[1] / maxf(kept[0], 1e-3), 100.0 * kept[2], 100.0 * kept[3]])
	var rise := [0.0, 0.0, 0.0]; _ride(flat, func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0, -2.8 + 3.0 * smoothstep(0.5, 2.2, t), 0)), 7.0, func(t: float, s: PackedFloat32Array, u: PackedByteArray) -> void:
		for j in range(0, N * N, 5):
			var z := -((floorf(float(j) / N) + 0.5) / N * 30.0 - 15.0); var x := (float(j % N) + 0.5) / N * 30.0 - 15.0; rise[0] = maxf(rise[0], u.decode_half(j * 8 + 6)); rise[1] = minf(rise[1], u.decode_half(j * 8)) if absf(x) > 3.0 or absf(z) > 6.5 else rise[1]
			if t > 6.5 and absf(x) < 2.2 and absf(z) < 5.7: rise[2] = maxf(rise[2], s[j * 4]))
	_say("RW9", rise[0] < 2.2 and rise[1] > -1.2 and rise[2] < 0.05, "it comes up through the sea: the water stands %.2f m high at most, %.2f m low, and %.3f m is left on deck 4 s later" % rise)

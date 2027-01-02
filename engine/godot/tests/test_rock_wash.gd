## Rock wash (look/rock_wash.glsl) against what is known of waves that meet stone (2 Jan 2027). One wave train of height H, length from its period in deep water; the rock as plain heights.
##   RW1 still water over a rough rock stays still     RW2 a wall: the crest before it stands twice as high (linear waves: 2.0 a)     RW3 a slope of 45 degrees: 1.0 to 2.0 H (Keller, small waves: sqrt(pi / 2b) = 1.41 H; waves as steep as these climb higher)
##   RW4 a round rock: higher before it than beside it and behind it, drains wholly between waves     RW5 no step where the pool meets the sea     RW6 a ledge with the deep beside it: where the sheet falls off it the sea has no hole (2 Jan: up to a metre deep, in the film from the sunny side)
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
func _one(t: float, read: bool) -> void:
	var rd := RenderingServer.get_rendering_device(); w._step(rd, t)
	if read: got[int(round(t * 30.0))] = [rd.texture_get_data(w._im.now, 0).to_float32_array(), rd.texture_get_data(w._im.top, 0)]
func _run() -> void:
	await process_frame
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
	print("ROCK WASH ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)

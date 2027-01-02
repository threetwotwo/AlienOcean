## Foam grains (look/foam_grains.glsl, adapters/godot/foam_grains.gd), 2 Jan 2027: foam as many small rafts of bubbles that the water carries. A pool whose water and white are told, no sea drawn. The pool is 12 m wide
##   FG1 it goes with the water: in a stream of .5 m/s its middle goes .5 m/s     FG2 no rows: along the map's own axes it is no more regular than slantwise (pushed apart from the texels' middles the grains stood like woven cloth)
##   FG3 fresh it is closed, some seconds later holes have opened in it and threads stand between them     FG4 it dies away by itself and never jumps     FG5 what spray brings down is foam where it fell     FG6 the map moves on with the pool, the foam stays where it is
##   PART=1: FG1 to FG3, PART=2: the rest (each half a minute on the cloud)
##   xvfb-run godot --path . --rendering-driver vulkan -s res://tests/test_foam_grains.gd
extends SceneTree
var bad := 0; var w: RockWash; var g: FoamGrains; var rd: RenderingDevice; const L := 12.0; var t := 0.0; var got := PackedByteArray(); const M := FoamGrains.M
func _initialize() -> void: _run.call_deferred()
func _say(n: String, ok: bool, s: String) -> void: bad += 0 if ok else 1; print(n, " ", s, ": ", "PASS" if ok else "FAIL")
func _pool(white: Callable, u: Vector2) -> void:      # what the pool tells: depth 1 m, its white, how it runs
	var a := PackedFloat32Array(); var b := PackedFloat32Array(); a.resize(256 * 256 * 4); b.resize(256 * 256 * 4)
	for y in 256: for x in 256:
		var j := (y * 256 + x) * 4; var p := Vector2(x - 127.5, y - 127.5) / 256.0 * L; a[j + 1] = 1.0; a[j + 2] = white.call(p); b[j + 1] = u.x; b[j + 2] = u.y
	RenderingServer.call_on_render_thread(func() -> void:
		for q: Array in [["top", a], ["flow", b]]:
			if not w._im.has(q[0]): var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.width = 256; f.height = 256; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT; w._im[q[0]] = rd.texture_create(f, RDTextureView.new())
			rd.texture_update(w._im[q[0]], 0, (q[1] as PackedFloat32Array).to_byte_array())); RenderingServer.force_sync()
func _go(secs: float, fps := 30.0) -> void:
	for k in int(round(secs * fps)): t += 1.0 / fps; RenderingServer.call_on_render_thread(func() -> void: g.step(rd, t, w)); if k % 10 == 9: RenderingServer.force_sync()
	RenderingServer.force_sync()
func _new() -> void: if g: g.leave(); RenderingServer.force_sync()
func _start() -> void: _new(); g = FoamGrains.new(); t = 0.0
func _map(lod: int) -> PackedFloat32Array:      # layers, every 2^lod texels
	RenderingServer.call_on_render_thread(func() -> void: got = rd.texture_get_data(g._im.map, 0)); RenderingServer.force_sync(); var n := M >> lod; var at := 0; for k in lod: at += (M >> k) * (M >> k) * 4
	var o := PackedFloat32Array(); o.resize(n * n); for j in n * n: o[j] = 8.0 * got.decode_half(at + j * 4)
	return o
func _sum(m: PackedFloat32Array) -> Vector3:      # its middle (m) and how much there is (m2 of layers)
	var n := int(sqrt(m.size())); var s := 0.0; var c := Vector2.ZERO; for j in m.size(): if m[j] > 0.0: s += m[j]; c += m[j] * Vector2(posmod(j, n) + 0.5, j / n + 0.5)
	c = (c / maxf(s, 1e-6) / n - Vector2(0.5, 0.5)) * L; return Vector3(c.x + g.at.x, c.y + g.at.y, s * (L / n) * (L / n))
func _run() -> void:
	await process_frame; rd = RenderingServer.get_rendering_device(); w = RockWash.new(); if w.grains: w.grains.leave(); w.grains = null
	w.at = Vector4(0, 0, L, 1)
	var none := func(_p: Vector2) -> float: return 0.0
	var disc := func(p: Vector2) -> float: return 1.0 if p.length() < 1.6 else 0.0
	if OS.get_environment("PART") != "2": _first(none, disc)
	if OS.get_environment("PART") != "1": _then(none, disc)
	_new(); for r: RID in w._im.values(): RenderingServer.call_on_render_thread(rd.free_rid.bind(r))
	w._im = {}; RenderingServer.force_sync(); print("FOAM GRAINS ", "FAIL" if bad else "PASS"); quit(1 if bad else 0)
func _first(none: Callable, disc: Callable) -> void:
	_start(); _pool(disc, Vector2(0.5, 0.0)); _go(0.5); _pool(none, Vector2(0.5, 0.0)); _go(0.3); var a := _sum(_map(3)); _go(2.0); var b := _sum(_map(3))
	_say("FG1", absf((b.x - a.x) / 2.0 - 0.5) < 0.03 and absf(b.y - a.y) < 0.05, "in a stream of 0.50 m/s foam goes %.3f m/s, and %.3f m aside in 2 s" % [(b.x - a.x) / 2.0, b.y - a.y])
	_start(); _pool(disc, Vector2.ZERO); _go(0.8); _pool(none, Vector2.ZERO); var f0 := _map(2); _go(1.2); var f1 := _map(0); _go(3.5); var f2 := _map(2)
	var row := 0.0; var c := M / 2; var mean := 0.0; var nn := 0; for y in range(c - 90, c + 90, 2): for x in range(c - 90, c + 90): mean += f1[y * M + x]; nn += 1
	mean /= nn
	var at := func(d: Vector2i) -> float:
		var s := 0.0
		for y in range(c - 90, c + 90, 2): for x in range(c - 90, c + 90): s += (f1[y * M + x] - mean) * (f1[(y + d.y) * M + x + d.x] - mean)
		return s / nn
	var v0: float = at.call(Vector2i.ZERO); for k: int in [4, 5, 6, 7, 8]: row = maxf(row, maxf(at.call(Vector2i(k, 0)), at.call(Vector2i(0, k))) / v0 - maxf(at.call(Vector2i(k, k) * 5 / 7), at.call(Vector2i(k, -k) * 5 / 7)) / v0)
	_say("FG2", row < 0.18, "along the axes %.2f more alike than slantwise (under 0.18)" % row)
	var in_ := func(m: PackedFloat32Array) -> Array:      # of the disc: how much lies under foam; how many holes of a hand and more (looked at every 2.3 cm)
		var n := int(sqrt(m.size())); var on := 0; var all := 0; var seen := PackedByteArray(); seen.resize(m.size()); var holes := 0; var r := 1.25 / L * n
		for y in range(int(n / 2.0 - r), int(n / 2.0 + r)): for x in range(int(n / 2.0 - r), int(n / 2.0 + r)):
			if Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() > r: continue
			all += 1; var j := y * n + x; on += int(m[j] > 0.35); if m[j] > 0.35 or seen[j]: continue
			var todo := [j]; seen[j] = 1; var size := 0; while not todo.is_empty(): var q: int = todo.pop_back(); size += 1; for d: int in [1, -1, n, -n]: var e := q + d; if not seen[e] and m[e] <= 0.35 and Vector2(posmod(e, n) + 0.5 - n / 2.0, e / n + 0.5 - n / 2.0).length() < r: seen[e] = 1; todo.append(e)
			holes += int(size >= 9)
		return [float(on) / all, holes]
	var fresh: Array = in_.call(f0); var old: Array = in_.call(f2)
	_say("FG3", fresh[0] > 0.93 and old[0] > 0.30 and old[0] < 0.85 and old[1] >= 8, "fresh %.0f %% lies under foam (over 93), 5 s later %.0f %% (30 to 85) with %d holes in it (8 and more)" % [100 * fresh[0], 100 * old[0], old[1]])
func _then(none: Callable, disc: Callable) -> void:
	_start(); _pool(disc, Vector2.ZERO); _go(0.8); _pool(none, Vector2.ZERO); _go(2.0); var a := Vector3.ZERO; var b := Vector3.ZERO
	var last := _sum(_map(3)).z; var jump := 0.0; var full := last; for k in 10: _go(1.0 / 30.0); var s := _sum(_map(3)).z; jump = maxf(jump, absf(s - last) / full); last = s
	_go(24.0, 8.0); var end := _sum(_map(3)).z / full; _say("FG4", jump < 0.03 and end < 0.02, "from one picture to the next it changes by %.1f %% at most (under 3); 25 s later %.1f %% is left (under 2)" % [100 * jump, 100 * end])
	_start(); _pool(none, Vector2.ZERO); _go(0.1); var rain := PackedInt32Array(); rain.resize(256 * 256); for y in range(60, 66): for x in range(190, 196): rain[y * 256 + x] = 40
	RenderingServer.call_on_render_thread(func() -> void: rd.buffer_update(g._bare, 0, 256 * 256 * 4, rain.to_byte_array())); _go(0.15); RenderingServer.call_on_render_thread(func() -> void: rd.buffer_clear(g._bare, 0, 256 * 256 * 4)); _go(0.3); var s5 := _sum(_map(3)); var want := (Vector2(193, 63) / 256.0 - Vector2(0.5, 0.5)) * L
	_say("FG5", s5.z > 0.03 and Vector2(s5.x, s5.y).distance_to(want) < 0.15, "spray that came down at %.2f, %.2f lies there as %.2f m2 of foam, %.2f m off" % [want.x, want.y, s5.z, Vector2(s5.x, s5.y).distance_to(want)])
	_start(); _pool(disc, Vector2.ZERO); _go(0.5); _pool(none, Vector2.ZERO); _go(0.3); a = _sum(_map(3)); for k in 20: w.at.x += 0.05; w.at.y -= 0.03; _go(1.0 / 30.0)
	b = _sum(_map(3)); _say("FG6", Vector2(b.x - a.x, b.y - a.y).length() < 0.03, "the pool has gone 1.17 m, the foam %.3f m" % Vector2(b.x - a.x, b.y - a.y).length())

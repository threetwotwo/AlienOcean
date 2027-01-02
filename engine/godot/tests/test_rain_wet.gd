## Rain and wet things 0.1.0 (rain thread, 2 Jan 2027). Pass numbers written before the look was judged:
##   RW1 no rain: nothing is drawn and every wet sum reads 0. Rain comes softly and its mist follows the same number
##   RW2 under water, or with the eye under water, a thing wears its own dry program: no cost at all; over the sea the wet one; and it takes it off again
##   RW3 a thing dipped in the sea comes out wet, its running water is gone within 40 s, and after 4 minutes of dry wind it is dry
##   RW4 rain wets what looks up within 2 s; what stands under a roof stays at a fifth of that or less
##   RW5 every wet program compiles, and still does with one varying more (the Mac's own limit)
##   RW8 water told of as climbing it (WetBody.climbs) wets what it covers, not what stands beside or over it, and drains when it is gone
##   RW7 the sheet a wave leaves thins from its top, is a third or less after 10 s; and between two steps of the sum the drawn water glides (0 to 1, never back)
##   RW6 the girl: wet when she comes out, dry after minutes, no box of cells
## Needs a renderer. Run: GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_rain_wet.gd
extends SceneTree
class Ear extends Logger:
	var bad := ""
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _e: bool, kind: int, _b: Array[ScriptBacktrace]) -> void: if bad == "" and (kind == Logger.ERROR_TYPE_SHADER or "varyings" in code + why or "wet_body" in code + why): bad = (code + " " + why).left(160)
var ear := Ear.new(); var fails := 0; var got := PackedByteArray()
func check(n: String, ok: bool, d: String) -> void: print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", n, d]); fails += 0 if ok else 1
func _init() -> void: OS.add_logger(ear); _run.call_deferred()
func _cells(w: WetBody) -> Array:      # held and running of each skin cell
	RenderingServer.call_on_render_thread(func() -> void: got = RenderingServer.get_rendering_device().texture_get_data(w._rd.t[w._rd.i], 0)); RenderingServer.force_sync(); await process_frame; await process_frame
	var o := []; var f := got
	for i in w.n.x * w.n.y * w.n.z: if w._hit[i]: o.append([i, f.decode_half(i * 8), f.decode_half(i * 8 + 2), f.decode_half(i * 8 + 4)])
	return o
func _mean(c: Array, k: int, pick := func(_i: int) -> bool: return true) -> float:
	var s := 0.0; var m := 0
	for q in c: if pick.call(q[0]): s += q[k]; m += 1
	return s / maxi(m, 1)
func _run() -> void:
	var wr := WorldRoot.new(); root.add_child(wr); var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 3, 4); cam.current = true; await process_frame
	var r := Rain.new(); root.add_child(r); r.tick(0.1, cam, false, false); var off := not r.visible and r.hard() == 0.0
	r.mm_h = 50.0; r.tick(0.1, cam, false, false); var soft := r.hard() < 0.3; for i in 400: r.tick(0.1, cam, false, false)
	check("RW1 no rain costs nothing, rain comes softly", off and soft and r.visible and is_equal_approx(r.hard(), 1.0) and SkyMap.mist({}) == 0.0 and SkyMap.mist({"rain": 50}) > 0.0, "hard %.2f" % r.hard()); r.set_now(0.0)
	var box := Node3D.new(); root.add_child(box); var mat := ShaderMaterial.new(); mat.shader = load("res://look/painted_shell.gdshader"); var own := mat.shader
	for q in [[Vector3(0, 0, 0), Vector3(1.2, 0.3, 1.2)], [Vector3(0, 1.0, 0), Vector3(0.6, 0.1, 0.6)]]: var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = q[1]; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays()); mi.mesh = am; mi.position = q[0]; mi.material_override = mat; box.add_child(mi)
	var w := WetBody.of(box, [mat], 0.1).drops(40, 8); WetBody.all.erase(w); var sea := [-5.0]; var y := func(_x: float, _z: float) -> float: return sea[0]
	box.position.y = -4.0; w._awash = -1e9; sea[0] = 0.0; w.tick(0.1, y, true); var a := mat.shader == own; box.position.y = 2.0; w.tick(0.1, y, false); var b2 := mat.shader == own; w.tick(0.1, y, true); var c := mat.shader != own; w.tick(0.1, y, false)
	check("RW2 its own program under water, the wet one over it", a and b2 and c and mat.shader == own, "%s %s %s" % [a, b2, c])
	sea[0] = 9.0; for i in 6: w.tick(0.1, y, true); await process_frame
	sea[0] = -5.0; for i in 3: w.tick(0.1, y, true); await process_frame
	var s: Array = await _cells(w); var h0 := _mean(s, 1); var g0 := _mean(s, 2); for i in 400: w.tick(0.1, y, true); if i % 20 == 0: await process_frame
	s = await _cells(w); var g1 := _mean(s, 2); for i in 2000: w._wet_until = 1e9; w.tick(0.1, y, true); if i % 50 == 0: await process_frame
	s = await _cells(w); var h1 := _mean(s, 1); check("RW3 dipped, it comes out wet, runs off, dries", h0 > 0.8 and g0 > 0.3 and g1 < 0.05 and h1 < 0.05, "held %.2f to %.2f, running %.2f to %.2f" % [h0, h1, g0, g1])
	r.set_now(50.0); Rain.now = r; r.wind = Vector2.ZERO; r.tick(0.1, cam, false, false); for i in 12: w.tick(0.1, y, true); await process_frame
	s = await _cells(w); var at := func(i: int) -> Vector3: return w.org + (Vector3(i % w.n.x, i / w.n.x % w.n.y, i / (w.n.x * w.n.y)) + Vector3.ONE * 0.5) * w.cell
	var top := _mean(s, 1, func(i: int) -> bool: var p: Vector3 = at.call(i); return p.y > 0.08 and p.y < 0.3 and maxf(absf(p.x), absf(p.z)) > 0.42 and maxf(absf(p.x), absf(p.z)) < 0.55); var lee := _mean(s, 1, func(i: int) -> bool: var p: Vector3 = at.call(i); return p.y > 0.08 and p.y < 0.3 and maxf(absf(p.x), absf(p.z)) < 0.18)
	check("RW4 rain wets what looks up, a roof keeps it dry", top > 0.7 and lee < 0.2 * top, "open %.2f, under the roof %.2f" % [top, lee])
	r.set_now(0.0); r.tick(0.1, cam, false, false)
	var at7 := func(i: int) -> Vector3: return w.org + (Vector3(i % w.n.x, i / w.n.x % w.n.y, i / (w.n.x * w.n.y)) + Vector3.ONE * 0.5) * w.cell
	var wall := func(i: int, lo: float, hi: float) -> bool: var p: Vector3 = at7.call(i); return p.y > lo and p.y < hi and maxf(absf(p.x), absf(p.z)) > 0.55
	sea[0] = 9.0; for i in 6: w.tick(0.1, y, true); await process_frame
	sea[0] = -5.0; for i in 6: w.tick(0.1, y, true); await process_frame
	s = await _cells(w); var hi7 := _mean(s, 3, wall.bind(0.05, 0.3)); var lo7 := _mean(s, 3, wall.bind(-0.3, -0.05)); for i in 100: w.tick(0.1, y, true); if i % 20 == 0: await process_frame
	s = await _cells(w); var end7 := _mean(s, 3, wall.bind(-0.3, 0.3)); var was := 2.0; var jumps := 0; var seen := 0.0
	for i in 40: w.tick(1.0 / 60.0, y, true); jumps += int(w._told < was and w._told > 0.0); was = w._told; seen = maxf(seen, was)
	check("RW7 a wave's sheet thins from the top, and glides", hi7 > 0.1 and hi7 < lo7 and end7 < 0.34 and jumps <= 1 and seen > 0.7, "top %.2f foot %.2f, after 10 s %.2f; back %d, most %.2f" % [hi7, lo7, end7, jumps, seen])
	# a wave that has climbed: in the half of the world where x < 0 water stands on the lower plate, 15 cm deep; the thing is turned a quarter, so that a muddle of its axes with the world's would show
	box.rotation.y = PI / 2.0; var held8 := []; RenderingServer.call_on_render_thread(func() -> void:
		var f := RDTextureFormat.new(); f.width = 16; f.height = 16; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT; var d := PackedFloat32Array(); var e := PackedFloat32Array()
		for k in 256: d.append_array([0.0, 0.15 if k % 16 < 8 else 0.0, 0.0, -9.0]); e.append_array([7.30 if k % 16 < 8 else -9.0, 0.0, 0.0, 0.0])      # (its top 15 cm over the plate's, both over the still sea)
		held8.append(RenderingServer.get_rendering_device().texture_create(f, RDTextureView.new(), [e.to_byte_array()]))
		held8.append(RenderingServer.get_rendering_device().texture_create(f, RDTextureView.new(), [d.to_byte_array()])))
	for k in 30: w.tick(0.1, y, true)
	await process_frame; await process_frame; WetBody.climbs["test"] = {"top": held8[1], "flow": held8[0], "at": Vector4(box.position.x, -box.position.z, 4.0, 1.0), "still": -5.0}
	var side := func(i: int, sgn: float, lo: float, hi: float) -> bool: var p: Vector3 = box.global_basis * (at7.call(i) as Vector3); return p.y > lo and p.y < hi and p.x * sgn > 0.05 and maxf(absf(p.x), absf(p.z)) > 0.42
	var lee8 := func(i: int) -> bool: var p: Vector3 = box.global_basis * (at7.call(i) as Vector3); return p.y > 0.08 and p.y < 0.3 and p.x < -0.05 and maxf(absf(p.x), absf(p.z)) < 0.2
	var over8 := func(i: int) -> bool: var p: Vector3 = box.global_basis * (at7.call(i) as Vector3); return p.y > 0.9 and p.x < -0.05
	for k in 6: w.tick(0.1, y, true); await process_frame
	s = await _cells(w); var l8 := _mean(s, 3, side.bind(-1.0, 0.08, 0.3)); var r8 := _mean(s, 3, side.bind(1.0, 0.08, 0.3)); var roof8 := _mean(s, 3, lee8); var top8 := _mean(s, 3, over8); WetBody.climbs.clear()
	for k in 100: w.tick(0.1, y, true); if k % 20 == 0: await process_frame
	s = await _cells(w); var e8 := _mean(s, 3, side.bind(-1.0, -0.3, 0.3)); box.rotation.y = 0.0
	check("RW8 water that has climbed it wets what it covers and no more, and runs off when it is gone", l8 > 0.8 and r8 < 0.4 and roof8 > 0.5 * l8 and top8 < r8 + 0.08 and e8 < 0.6 * l8, "under it %.2f, beside it %.2f, under the roof %.2f, on the roof %.2f, 10 s later %.2f" % [l8, r8, roof8, top8, e8])
	RenderingServer.call_on_render_thread(func() -> void: RenderingServer.get_rendering_device().free_rid(held8[0]); RenderingServer.get_rendering_device().free_rid(held8[1]))
	ear.bad = ""; var mi2 := MeshInstance3D.new(); mi2.mesh = BoxMesh.new(); mi2.position = Vector3(0, 3, 0); root.add_child(mi2); var said := []
	for f in ["rock_surface", "painted_shell", "ship_ball", "ship_ball_within", "girl_light", "girl_hair"]:
		for more in [false, true]:
			var q := ShaderMaterial.new(); q.shader = WetBody.coat(load("res://look/%s.gdshader" % f))
			if more: var t := Shader.new(); t.code = q.shader.code.replace("void fragment() {", "varying vec4 one_more_;\nvoid fragment() { if (one_more_.x > 9e9) discard;"); q.shader = t
			ear.bad = ""; mi2.material_override = q; for i in 3: await process_frame
			if ear.bad != "": said.append("%s%s: %s" % [f, " +1" if more else "", ear.bad])
	for f in ["rain_fall", "rain_splash", "wet_hits"]: ear.bad = ""; var q := ShaderMaterial.new(); q.shader = load("res://look/%s.gdshader" % f); mi2.material_override = q; for i in 3: await process_frame
	check("RW5 every wet program compiles with a slot to spare", said.is_empty(), "; ".join(said)); mi2.queue_free()
	var her := Node3D.new(); root.add_child(her); var hm := ShaderMaterial.new(); hm.shader = load("res://look/girl_light.gdshader"); var g := WetBody.soft(her, [hm], 0.9); WetBody.all.erase(g); r.set_now(0.0); sea[0] = 1.0; for i in 40: g.tick(0.1, y, true)
	sea[0] = -2.0; g.tick(0.1, y, true); var wet0 := g.wet; for i in 3000: g.tick(0.1, y, true)
	check("RW6 she comes out wet and dries", wet0.x > 0.9 and g.wet.x < 0.05 and g.live, "%.2f to %.2f" % [wet0.x, g.wet.x])
	print("RAIN WET ", "PASS" if fails == 0 else "%d FAILED" % fails); quit(fails)

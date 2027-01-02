## A bench for the foam grains alone (look/foam_grains.glsl): one wave train over the game's stone, no sea drawn. Writes the map of foam as raw half floats, and the bed, for tools/white_water/grains_view.py
##   OUT=dir SECS=12 EVERY=10 FROM=6 xvfb-run godot --path . --rendering-driver vulkan -s res://tools/grain_bench.gd        LIFE= LAYERS= HOLE= PUSH=a,b,c,d change what the grains do
extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _env(k: String, d: String) -> String: var v := OS.get_environment(k); return d if v == "" else v
var w: RockWash; var g: FoamGrains; var out := ""
func _one(t: float, k: int, save: bool) -> void:
	var rd := RenderingServer.get_rendering_device(); w._step(rd, t)
	if save: var f := FileAccess.open("%s/m_%04d.raw" % [out, k], FileAccess.WRITE); f.store_buffer(rd.texture_get_data(g._im.map, 0).slice(0, FoamGrains.M * FoamGrains.M * 4)); f.store_buffer(rd.texture_get_data(w.top_rd, 0)); f.close()
func _run() -> void:
	out = _env("OUT", "/tmp"); await process_frame; var n := RockWash.N; var size := 25.0
	w = RockWash.new(); w.depth = 6.0; var om := sqrt(9.81 / 6.0); w.test = Vector4(float(_env("A", "0.55")), om * om / 9.81, om, 1); w.way = Vector2(0.8, 0.6); w.at = Vector4(0, 0, size, 1)
	var b := PackedFloat32Array(); b.resize(n * n); var fl := [[0.0, 0.0, 3.2, 2.0], [2.6, 1.0, 1.9, 1.3], [-2.9, -1.4, 1.7, 0.7], [-1.0, 2.8, 1.5, 0.3], [3.6, -1.9, 1.3, 0.5]]
	for j in n * n: 
		var x := (float(j % n) + 0.5) / n * size - 0.5 * size; var y := (floorf(float(j) / n) + 0.5) / n * size - 0.5 * size; var h := -6.0
		for q: Array in fl: var d := Vector2(x - q[0], y - q[1]).length() / float(q[2]); h = maxf(h, minf(float(q[3]) + 1.2 - 1.5 * pow(d, 1.6), float(q[3]) * 0.4) + 0.15 * sin(3.1 * x + y) * sin(2.3 * y))
		b[j] = maxf(h, -6.0)
	w.bed_from(b, size, 6.0); g = w.grains; g.life = float(_env("LIFE", str(g.life))); g.layers = float(_env("LAYERS", str(g.layers))); g.hole = float(_env("HOLE", str(g.hole)))
	if _env("PUSH", "") != "": var p := _env("PUSH", "").split(","); g.push = Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
	var fb := FileAccess.open(out + "/bed.raw", FileAccess.WRITE); fb.store_buffer(b.to_byte_array()); fb.close()
	var k1 := int(float(_env("SECS", "12")) * 30.0); var from := int(float(_env("FROM", "6")) * 30.0); var ev := int(_env("EVERY", "10")); var t0 := Time.get_ticks_msec()
	for k in k1:
		RenderingServer.call_on_render_thread(_one.bind(k / 30.0, k, k >= from and k % ev == 0)); if k % 10 == 0: RenderingServer.force_sync()
	RenderingServer.force_sync(); print("BENCH done ", (Time.get_ticks_msec() - t0) / 1000.0, " s, steps ", g.steps); quit()

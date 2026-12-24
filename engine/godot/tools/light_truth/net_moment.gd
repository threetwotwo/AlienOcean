## The deep light net (adapters/godot/caustics_map.gd) at many moments of the sea's clock, into one file for net_moment.py (24 Dec 2026)
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tools/light_truth/net_moment.gd -- OUT.bin LIGHT FLOOR_M HOUR TURN FROM TO STEP
## LIGHT: a name in world_dress/light (its wind, fetch and slick make the sea). First line of the file: the sun in the water (x east, y north, z up) and the net's tile, as JSON;
## then a moment after the other, 512 x 512 x 2 bytes: the net 5 m and 8 m down, 40 = plain sun
extends SceneTree
func _initialize() -> void: _go()

func _go() -> void:
	var a := OS.get_cmdline_user_args(); var from := float(a[5]); var step := float(a[7]); var n := int((float(a[6]) - from) / step) + 1
	WorldRoot.declare_globals(); var sea := FftSea.new(); root.add_child(sea)
	var says: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/%s.json" % a[1])).water
	var p: Dictionary = SeaSpectrum.LAGOON.duplicate(); p.U10 = float(says.wind); p.fetch_km = float(says.fetch); p.calm_k = float(says.slick); sea.set_params(p); sea.hold = true
	var net := CausticsMap.new(); root.add_child(net)
	for i in 4: await process_frame
	net.deep_step(float(a[2]), sea)
	for i in 6: await process_frame
	if net.deep_vp == null: print("this level draws no deep net (floor under %.1f m)" % CausticsMap.DEEP_FROM); quit(1); return
	var s := WaterOptics.refract_sun(WorldRoot.to_godot(SkyClock.sky_state(float(a[3]), float(a[4])).sun.dir))
	var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_line(JSON.stringify({"sun": [s.x, -s.z, s.y], "tile": sea.patch.y, "from": from, "step": step}))
	for m in n:
		sea.time_s = from + m * step
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var img := net.deep_vp.get_texture().get_image(); img.convert(Image.FORMAT_RGBF); img.resize(512, 512, Image.INTERPOLATE_BILINEAR)
		var v := img.get_data().to_float32_array(); var o := PackedByteArray(); o.resize(512 * 512 * 2)
		for i in 512 * 512: o[2 * i] = clampi(int(v[3 * i] * 40.0), 0, 255); o[2 * i + 1] = clampi(int(v[3 * i + 1] * 40.0), 0, 255)
		f.store_buffer(o)
	f.close(); quit()

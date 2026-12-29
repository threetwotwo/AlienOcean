## A jump of the hour from broad day to the blue hour, under water (the story moves the clock on, or she sleeps): no picture on the way may be burnt out. Until 28 Dec 2026 five to seven were plain white:
## the water's haze is lit from below by the sea floor's mean light, and that number stayed noon's until the floor map had been drawn again and read back (SeaFloorMap._tell_mean).
## Run: AO_SKY_W=512 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_hour_jump.gd   (-- --fault: the number is held at noon's; HJ1 and HJ2 must fail)
##   HJ1 every picture after the jump lies within .12 of the settled one's mean light
##   HJ2 the same when no picture was drawn for a while after the jump (a tool that draws only what it saves): the floor map waits for real pictures
##   HJ3 a second camera (a tool's beside the game's) takes the layer of water over: with one each, the one nobody kept up to date was drawn last now and then, and the First Cave stood white (29 Dec 2026)
extends "res://tools/sky_lab.gd"
const DAY := 24; const AFTER := 14
var k_ := 0; var bad := 0; var row := []
func _process(d: float) -> bool:
	k_ += 1
	if k_ < 5: return false
	if k_ == 5: root.size = Vector2i(320, 180); shots = [["below", "today:15.1"]]; at = -1; wait = 0; super(d); return false
	var i := (k_ - 6) / (DAY + AFTER); var c := (k_ - 6) % (DAY + AFTER)
	if i > 1:
		var two := Camera3D.new(); root.add_child(two); wr.attach_camera(two); var layers := root.find_children("UnderwaterView*", "MeshInstance3D", true, false); var one: bool = layers.size() == 1 and layers[0].get_parent() == two and wr.under_quad == layers[0]
		print("%s HJ3 a second camera: %d layer of water, %s" % ["PASS" if one else "FAIL", layers.size(), "its own" if one else "not its own alone"]); quit(1 if bad > 0 or not one else 0); return true
	if c == 0: wr.set_sky_mood(""); wr.hours = 24.0 * SkyClock.START_DAY + 15.1; wr.apply(cam.global_position.y); row = []
	if c == DAY:
		wr.set_sky_mood("blue_hour"); wr.apply(cam.global_position.y)
		if i == 1: RenderingServer.render_loop_enabled = false; for n in 12: wr._surface.floor_map.follow(cam.global_position)
		RenderingServer.render_loop_enabled = true
	if c >= DAY and "--fault" in OS.get_cmdline_user_args(): var m: Vector3 = wr._surface.floor_map.mean_nits; RenderingServer.global_shader_parameter_set("water_floor_mean", Vector4(m.x, m.y, m.z, 1.0))
	if c > DAY:
		var im := root.get_texture().get_image(); im.resize(32, 18, Image.INTERPOLATE_BILINEAR); var s := 0.0
		for y in 18: for x in 32: s += im.get_pixel(x, y).get_luminance() / 576.0
		row.append(snappedf(s, .001))
	if c == DAY + AFTER - 1:
		var most := 0.0; for v: float in row: most = maxf(most, absf(v - row[-1]))
		var ok: bool = most < 0.12 and row[-1] > 0.05 and row[-1] < 0.7; bad += 0 if ok else 1
		print("%s HJ%d mean light after the jump %s, most off %.3f (limit .12)" % ["PASS" if ok else "FAIL", i + 1, row, most])
	return false

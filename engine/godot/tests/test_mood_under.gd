## A sky mood seen from below (world_dress/sky/moods.json "under", look/sea_under.gdshader w_window_top, world_root.gd sun_in). 28 Dec 2026: at golden hour the water stood in
## midday blue and a tenth of the picture was white; by moonlight the sand was lost in black.
##   U1 the sun's light in the water is white with the sun 40 degrees up or more, and gains red and loses blue all the way down
##   U2 from below, looking up at the brightest sky, no more than WHITE of the picture is white in any mood that names a "top"
##   U3 a "top" of 0 draws the surface exactly as without a mood's numbers would: with "under" taken away golden hour burns again (the fault U2 looks for is really there)
##   U4 a level's "ev_dim" opens the eye by moonlight and in a storm, and does nothing by day
##   U5 a mood's "dull" is the share of the night eye's lost colour it keeps lost (0 = all colour stays, blue hour), and "glow" how many times the water's own light
##   GALLIVM_PERF=no_aos_sampling AO_SKY_W=1024 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_mood_under.gd
extends SceneTree
const WHITE := 0.02
const BARE := "golden_hour"
var wr: WorldRoot; var cam: Camera3D; var n := 0; var at := -1; var shots: Array[String] = []; var bad := false

func _initialize() -> void:
	SkyMap.DRAFTS = true; root.size = Vector2i(480, 270)
	wr = WorldRoot.new(); root.add_child(wr); wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/sky/moods.json"))
	for k: String in all: if all[k] is Dictionary and all[k].get("under", {}).has("top"): shots.append(k)
	shots.append(BARE)

func _say(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what); bad = bad or not ok

func _process(_d: float) -> bool:
	n += 1
	if n == 2: _sun(); _deep(); _dusk()
	if n < 2 or (at >= 0 and n % 16 != 2): return false
	if at >= 0:
		var im := root.get_texture().get_image(); var c := 0
		for y in im.get_height(): for x in im.get_width(): var p := im.get_pixel(x, y); c += int(minf(p.r, minf(p.g, p.b)) > 0.94)
		var share := float(c) / (im.get_width() * im.get_height()); var bare := at == shots.size() - 1
		if bare: _say(share > WHITE, "U3 %s without its numbers burns: %.1f %% of the picture is white" % [shots[at], 100.0 * share])
		else: _say(share <= WHITE, "U2 %s from below: %.1f %% of the picture is white (limit %.0f %%)" % [shots[at], 100.0 * share, 100.0 * WHITE])
	at += 1
	if at >= shots.size(): quit(1 if bad else 0); return true
	wr.set_sky_mood(shots[at])
	if at == shots.size() - 1: wr.sky_mood = wr.sky_mood.duplicate(); wr.sky_mood.under = {}
	wr.apply(LagoonWaterField.SURFACE_Y - 2.0)
	var s: Dictionary = wr.state.sun if wr.state.sun.elev > -14.0 else (wr.state.B if wr.state.B.elev > wr.state.A.elev else wr.state.A); var d := WorldRoot.to_godot(s.dir)
	cam.look_at_from_position(Vector3(0, LagoonWaterField.SURFACE_Y - 2.0, 0), Vector3(0, LagoonWaterField.SURFACE_Y - 2.0, 0) + Vector3(d.x, 0, d.z).normalized() + Vector3(0, 0.75, 0)); wr.set_fov(70.0)
	return false

func _sun() -> void:
	var was := -1.0; var ok := true; var said := ""
	for e: float in [70.0, 40.0, 25.0, 12.0, 5.0, 2.0]:
		var c := wr._light_col(SkyClock.kelvin_rgb(SkyClock.STAR.kelvin) * WorldRoot.air_tint(e)).srgb_to_linear(); var h := wr.sun_in(Vector3(c.r, c.g, c.b) / maxf(c.get_luminance(), 1e-6)); var warm := h.x / h.z
		if e >= 40.0: ok = ok and absf(warm - 1.0) < 0.01
		else: ok = ok and warm > was + 0.01
		was = warm; said += " %.0f: %.2f" % [e, warm]
	_say(ok, "U1 red over blue of the sun's light in the water, by its height:" + said)

func _deep() -> void:
	var e: Array[float] = []; var was: Dictionary = WorldRoot.level_water
	for m: String in ["moon_night", "trade_day", "storm"]:
		wr.set_sky_mood(m)
		for k: float in [0.0, 1.5]: WorldRoot.level_water = was.merged({"ev_dim": k}, true); wr.apply(LagoonWaterField.SURFACE_Y - 2.0); e.append(wr._bias0)
	WorldRoot.level_water = was; _say(absf(e[1] - e[0] - 1.5) < 0.05 and absf(e[3] - e[2]) < 0.001 and e[5] - e[4] > 1.0, "U4 a level's ev_dim 1.5 opens the eye %.2f stops by moonlight, %.2f by day, %.2f in a storm" % [e[1] - e[0], e[3] - e[2], e[5] - e[4]])

func _dusk() -> void:
	var sat: Array[float] = []; var glow: Array[float] = []
	for u: Dictionary in [{}, {"dull": 0.0, "glow": 5.0}]:
		wr.set_sky_mood("moon_night"); wr.sky_mood = wr.sky_mood.duplicate(); wr.sky_mood.under = u; wr.apply(LagoonWaterField.SURFACE_Y - 2.0)
		sat.append(wr.env.adjustment_saturation); glow.append(WorldRoot.live_glow)
	_say(sat[0] < 0.7 * sat[1] and absf(glow[1] / glow[0] - 5.0) < 0.01, "U5 colour kept at dusk %.2f, by plain night %.2f; the water's own light %.1f times" % [sat[1], sat[0], glow[1] / glow[0]])

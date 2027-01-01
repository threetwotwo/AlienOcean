## Pale edge 0.1.0 (thread "Fix night glitches and comet trails", 1 Jan 2027; Gary: "Check in other lighting conditions if such film exists"): her and Atlas in every sky, each drawn twice,
## as the game draws them and with her pale edge and the bright window mirrored in glossy paint taken out. What lies between the two is the film, in numbers: FILM <mood> mean | worst tenth, as a share of the body's own light.
## MOODS=moon_night,storm OUT=dir W HH SETTLE=14 (pictures before each) CAM=right/behind/up/fov RIMS=1.5,3 (more pictures with other edges) RIM= MIRROR= (a trial in place of the mood's own)
## RECORD=a level's profile.json AT=x/y/z,... (map: east, north, up from the water) YAW=degrees,...: in those places, by the place's own light. WAS=dir,dir with other copies of look/*.gdshader: one more picture of the same moment for each, painted by those
## UNDER=[{..},{..}] other numbers for how each mood of the list is seen from below, one set a mood (the same mood may stand there several times; pictures then carry their place in the list) FLOOR=-6 the sand, m; LIGHT=calm_garden that level's water and light (world_dress/light)
## FISH=id/right/up/ahead/length m,... fish beside her
## Run: AO_GIRL_BODY=girl AO_ATLAS=1 xvfb-run -a godot --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 30 -s res://tools/pale_edge.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
static func _at(k: int) -> Vector3: var q := _env("AT", "110/-110/-1.6").split(",")[k].split_floats("/"); return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])
static func _env(q: String, d: String) -> String: return OS.get_environment(q) if OS.has_environment(q) else d
var g: GameRoot; var cam: Camera3D; var moods := Array(_env("MOODS", "trade_day,golden_hour,blue_hour,moon_night,star_night,rain_coming,storm_break,storm,after_storm").split(",")); var out := _env("OUT", "/tmp/pe")
var i := 0; var n := 0; var off := false; var full: Image; var set_ := false; var at_ := Vector3.INF; var busy := false; var trial := -9.0; var settle := int(_env("SETTLE", "14"))
var place := _env("RECORD", "") != ""
func _initialize() -> void:
	if place:
		moods = []
		for k in _env("AT", "").split(",").size(): moods.append("place%d" % k)
	SkyMap.DRAFTS = true; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(int(_env("W", "800")), int(_env("HH", "500"))); DirAccess.make_dir_recursive_absolute(out)
	g = KitPlay.make_game(_env("RECORD", "")) if _env("RECORD", "") != "" else GameRoot.new(); g.input_source = func(_t: float): return Packet.new()
	g.spawn_feet = _at(0); g.spawn_swim = true; g.tide_on = false
	if _env("RECORD", "") == "": g.start_hour = 11.0; g.schools = []; root.add_child(g)
	else: var m := KitPlay.new(); m.g = g; root.add_child.call_deferred(m)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		if off: RenderingServer.global_shader_parameter_set("moon_rim", -1.0); RenderingServer.global_shader_parameter_set("sky_mirror", 0.0)
		elif trial > -9.0: RenderingServer.global_shader_parameter_set("moon_rim", trial)
		elif OS.has_environment("RIM"): RenderingServer.global_shader_parameter_set("moon_rim", float(_env("RIM", "0")))
		if not off and OS.has_environment("MIRROR"): RenderingServer.global_shader_parameter_set("sky_mirror", float(_env("MIRROR", "1"))))
func _process(_d: float) -> bool:
	if g == null or not g.ready_done: return false
	if not set_:
		set_ = true
		if _env("RECORD", "") == "": g.lagoon.find_child("StandInFloor", true, false).position.y = float(_env("FLOOR", "-6")); g.world_root.floor_y = float(_env("FLOOR", "-6"))
		if get_nodes_in_group("companions").is_empty(): var p = load("res://adapters/godot/atlas_plug.gd").new(); g.add_child(p); g.register_plug(p)
		if OS.has_environment("LIGHT"): WorldRoot.set_light({"light": _env("LIGHT", ""), "sun": {"clouds": 0.0, "places": []}, "water": {"depth": -float(_env("FLOOR", "-6"))}, "rooms": []}, Transform3D.IDENTITY, self)
		cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.make_current(); g.film_cam = cam; _wear(); print("PE ready ", Time.get_ticks_msec() / 1000)
	var q := _env("CAM", "1.5/2.3/0.5/50").split_floats("/"); var she: Vector3 = g.girl.body.motor.swimmer.pos; var c := she
	for m in get_nodes_in_group("companions"): if m.atlas != null: c = (she + m.atlas.global_position) * 0.5 if she.distance_to(m.atlas.global_position) < 4.0 else she
	if n == 0 and i == 0 and OS.has_environment("FISH"):      # fish beside her: id/right/up/ahead/length m,...
		for f in _env("FISH", "").split(","): var v := f.split("/"); g.add_school({"species": v[0], "home": she + Basis(Vector3.UP, g.girl.body.motor.swimmer.yaw) * Vector3(float(v[1]), float(v[2]), -float(v[3])), "count": 1, "seed": 3, "tethered": true, "home_r": 0.3, "body_m": float(v[4])})
	if n == 0 and place:
		var her: Object = g.girl.body; var w: Object = her.motor.swimmer; her.global_position = _at(i); her.velocity = Vector3.ZERO; w.vel = Vector3.ZERO; her.motor.mode = her.motor.Mode.SWIM; her.started = false
		w.yaw = deg_to_rad(float(_env("YAW", "90").split(",")[i])); w.target_yaw = w.yaw; g.cam.core = g.cam.core.get_script().new(); print("PE at ", _at(i))
	if at_ == Vector3.INF or n < settle - 4: at_ = c
	var b := Basis(Vector3.UP, g.girl.body.motor.swimmer.yaw); cam.global_position = at_ + b * Vector3(q[0], q[2], q[1]); cam.look_at(at_); g.world_root.set_fov(q[3])
	n += 1
	if n >= settle and not busy: busy = true; _take()
	return i >= moods.size()
func _wear() -> void:
	if place: return
	g.world_root.set_sky_mood(moods[i])
	if OS.has_environment("UNDER"): g.world_root.sky_mood = g.world_root.sky_mood.duplicate(true); g.world_root.sky_mood.get_or_add("under", {}).merge(JSON.parse_string(OS.get_environment("UNDER"))[i], true)
	g.clock.set_hours(g.world_root.hours); g.world_root.lit_anew.emit()
func _take() -> void:
	paused = true; await RenderingServer.frame_post_draw; full = root.get_texture().get_image(); full.save_png("%s/%s%s.png" % [out, moods[i], str(i) if OS.has_environment("UNDER") else ""])
	for r in _env("RIMS", "").split(",", false):      # the same moment with other strengths of her moonlit edge
		trial = float(r); for k in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_rim%s.png" % [out, moods[i], r])
	trial = -9.0
	off = true; for k in 5: await RenderingServer.frame_post_draw
	var bare := root.get_texture().get_image(); bare.save_png("%s/%s_bare.png" % [out, moods[i]]); off = false
	for w in _env("WAS", "").split(",", false): await _was(w)
	paused = false
	var d: Array[float] = []
	for y in range(0, full.get_height(), 2): for x in range(0, full.get_width(), 2):
		var a := full.get_pixel(x, y).srgb_to_linear().get_luminance(); var e := bare.get_pixel(x, y).srgb_to_linear().get_luminance(); if absf(a - e) > 0.002 + 0.02 * e: d.append((a - e) / maxf(e, 0.002))
	d.sort(); var mean := 0.0; for v in d: mean += v / d.size()
	print("FILM %-12s mean %+.2f worst tenth %+.2f pixels %d clock %d" % [moods[i], mean, d[int(d.size() * 0.9)] if d.size() > 9 else 0.0, d.size(), Time.get_ticks_msec() / 1000])
	i += 1; n = 0; busy = false
	if i < moods.size(): _wear()
func _was(dir: String) -> void:
	var kept := {}
	for f in DirAccess.get_files_at(dir):
		var sh: Shader = load("res://look/" + f); kept[sh] = sh.code; sh.code = FileAccess.get_file_as_string(dir + "/" + f)
	for k in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, moods[i], dir.get_file()])
	for sh: Shader in kept: sh.code = kept[sh]

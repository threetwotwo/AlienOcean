## Sky lab 0.1.0 (sky thread, 28 Dec 2026): every sky mood over the game's own water and light, above and below the surface, beside the sky as it was, in one run.
## MOODS="golden_hour,storm"   names of world_dress/sky/moods.json; "today:17.45" = the plain dome at that hour, "today:golden_hour" = at that mood's hour (and its cloud cover as the flat deck)
## CAMS=frame,below   the key frame's own direction (the mood's "view"), over and under the water; or by the sun: CAMS=shaft (under water, up toward the sun, the view of a real dive),sun,side,away,wide,window,reef,high   sun / side / away = over the sea at the sun (or the moon), 75 degrees beside it, against it; wide = 100 degrees of view; window = from under water up; reef = along the sand; high = straight up
## OUT=dir   W=960 HH=540   DEEP=9   AO_SKY_W=1024 = a smaller sky map (faster)   FILM=60 = so many pictures in a row, the clouds FAST=6 times as fast as they are (15 pictures = 1 s)
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/sky_lab.gd
extends SceneTree
const CAMS := {"frame": [0.0, 1.8, 12.0, 70.0], "below": [0.0, -3.2, 14.0, 80.0], "shaft": [1.0, -5.5, 30.0, 62.0], "sun": [12.0, 1.8, 7.0, 62.0], "side": [75.0, 1.8, 9.0, 62.0], "away": [180.0, 1.8, 9.0, 62.0], "wide": [60.0, 2.5, 14.0, 100.0], "high": [40.0, 1.8, 60.0, 80.0], "window": [30.0, -5.0, 48.0, 80.0], "reef": [70.0, -6.5, 4.0, 66.0]}      # degrees from the sun, height over the sea, looking up, field of view
const HEADS := [[-3, 0.6, -5, 3.0, 1.9, 2.4], [-4.1, 1.75, -5.4, 3.4, 0.5, 2.6], [4, 0.9, -9, 4.6, 2.6, 3.4], [3.2, 2.5, -9.4, 5.2, 0.6, 3.8], [-9, 1.0, -14, 6, 3.4, 4], [1, 0.3, -4, 1.4, 1.0, 1.4], [10, 1.6, -20, 7, 5.0, 6]]
var wr: WorldRoot; var cam: Camera3D; var deep := float(_env("DEEP", "9")); var stand := Node3D.new()
var shots := []; var at := -1; var wait := 4; var plays := 0
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _initialize() -> void:
	SkyMap.DRAFTS = true
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = true
	wr = WorldRoot.new(); wr.floor_y = 2.4 - deep; root.add_child(wr); wr.tide_on = false; cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); root.add_child(stand)
	var pl := PlaneMesh.new(); pl.size = Vector2(400, 400); pl.subdivide_width = 200; pl.subdivide_depth = 200; var st := SurfaceTool.new(); st.create_from(pl, 0); var am := st.commit(); var md := MeshDataTool.new(); md.create_from_surface(am, 0)
	for i in md.get_vertex_count(): var v := md.get_vertex(i); v.y = 0.09 * sin(v.x * 0.9 + 1.3 * sin(v.z * 0.4)) + 0.06 * sin(v.z * 1.1 + v.x * 0.3); md.set_vertex(i, v)
	am.clear_surfaces(); md.commit_to_surface(am); st.create_from(am, 0); st.generate_normals(); _add(root, st.commit(), Vector3(0, wr.floor_y, 0), Color(0.50, 0.44, 0.33))
	var ball := SphereMesh.new()
	for h in HEADS.size(): var b: Array = HEADS[h]; _add(stand, ball, Vector3(b[0], b[1] + wr.floor_y, b[2]), [Color(0.33, 0.30, 0.28), Color(0.62, 0.24, 0.12), Color(0.40, 0.33, 0.45)][h % 3], Vector3(b[3], b[4], b[5]))
	for c in _env("CAMS", "side,sun,window,reef").split(","): for m in _env("MOODS", "today:golden_hour,golden_hour").split(","): shots.append([c, m])
func _add(to: Node, mesh: Mesh, p: Vector3, c: Color, size := Vector3.ONE) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b)); m.set_shader_parameter("roughness_base", 0.9)
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.position = p; i.scale = size; to.add_child(i)
var _drawn := 0
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	_drawn += 1; if at >= 0 and plays > 0 and _drawn % int(_env("EVERY", "1")) != 0: return false      # (EVERY=2 with --fixed-fps 60: the picture smooths over several frames as in the game, the film keeps every second one)
	if at >= 0:
		var im := root.get_texture().get_image(); im.save_png("%s/%s__%s%s.png" % [_env("OUT", "user://"), shots[at][0], str(shots[at][1]).replace(":", "_"), "_%03d" % plays if _env("FILM", "") != "" else ""])
		print("SKY ", shots[at], " ", Time.get_ticks_msec() / 1000, " s, sun ", snappedf(wr.state.sun.elev, .1), " deg, sky ", snappedf(wr.state.skylux, .0001), " lux, exposure ", wr.exposure, ", sun in the water ", RenderingServer.global_shader_parameter_get("water_sun_in"), ", sky in the water ", RenderingServer.global_shader_parameter_get("water_sky_hue"), ", the mood's own sky ", wr.sky_map.hue if wr.sky_map else Vector3.ONE)
		plays += 1
		if plays == 1 and _env("FILM", "") != "" and wr.star_field: wr.star_field.falls_at(wr._sky_time + 2.0, -cam.global_basis.z.rotated(Vector3.UP, 0.25))      # (a film of the night has its falling star)
		if _env("FILM", "") != "" and plays < int(_env("FILM", "60")):
			for i in int(_env("FAST", "6")) - 1: if wr.sky_map: wr.sky_map.step(_d)
			return false
		plays = 0
	at += 1
	if at >= shots.size(): quit(); return true
	_mood(shots[at][1]); wr.apply(1.8)
	var sun: Vector3 = wr._sun_w if wr.sky_map == null else wr.sky_map._src[0][0]
	if wr.state.sun.elev < -14.0: sun = WorldRoot.to_godot(wr.state.B.dir if wr.state.B.elev > wr.state.A.elev else wr.state.A.dir)
	else: sun = WorldRoot.to_godot(wr.state.sun.dir)
	var c: Array = CAMS[shots[at][0]].duplicate(); var turn: float = c[0] if c[0] != 0.0 else float(SkyMap.named(str(shots[at][1]).trim_prefix("today:")).get("view", 60.0)); var a := atan2(sun.z, sun.x) + deg_to_rad(turn); if shots[at][0] == "frame": c[2] = float(wr.sky_mood.get("look_up", c[2])); c[3] = float(wr.sky_mood.get("lens", c[3]))      # (a sky whose picture stands higher)
	var e := deg_to_rad(c[2]); var from := Vector3(0, wr.water.level + c[1], 0)
	stand.rotation.y = -a - PI / 2; stand.visible = c[1] < 0.0      # (from above, one of these stones was a dark patch in the moonlit sea)
	cam.look_at_from_position(from, from + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)), Vector3.UP); wr.set_fov(c[3]); wr.apply(cam.global_position.y); var see := -cam.global_basis.z; wr.view_adapt(see.y, 9.0, wr.water.level - cam.global_position.y, -1.0, see); wait = 30      # (her eye as it is after a while of looking there)
	return false
var _now := "-"
func _mood(m: String) -> void:
	if m == _now: return
	_now = m; var day := 24.0 * SkyClock.START_DAY; wr.hours = day
	var n := m.trim_prefix("today:"); var mood := SkyMap.named(n)
	if m.begins_with("today:"): wr.set_sky_mood(""); wr.hours = day + (float(mood.hour) if not mood.is_empty() else float(n)); wr.sky_overcast = float(mood.get("cover", 0.0))
	else: wr.set_sky_mood(m)
	wr._surface.fft.set_params(wr.sea_params().merged(mood.get("sea", {}), true))      # (the plain dome is shown over the same sea)

## Sky lab 0.1.0 (sky thread, 28 Dec 2026): every sky mood over the game's own water and light, above and below the surface, beside the sky as it was, in one run.
## MOODS="golden_hour,storm"   names of world_dress/sky/moods.json; "today:17.45" = the plain dome at that hour, "today:golden_hour" = at that mood's hour (and its cloud cover as the flat deck)
## CAMS=frame,below   the key frame's own direction (the mood's "view"), over and under the water; or by the sun: CAMS=shaft (under water, up toward the sun, the view of a real dive),sun,side,away,wide,window,reef,high   sun / side / away = over the sea at the sun (or the moon), 75 degrees beside it, against it; wide = 100 degrees of view; window = from under water up; reef = along the sand; high = straight up
## OUT=dir   W=960 HH=540   DEEP=9   AO_SKY_W=1024 = a smaller sky map (faster)   FILM=60 = so many pictures in a row, the clouds FAST=6 times as fast as they are (15 pictures = 1 s)
## FIGURE=her|ship   something small in the picture, so the sky gets its size: she looks up at it, head and shoulders out of the water, or a big ship far off, its bridge lit (the storm lab's grey stand-in)   FIG="14:9:20" = degrees right of the middle, metres away, which way it faces   EYE=0.9 = the camera's height over the sea
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/sky_lab.gd
extends SceneTree
const CAMS := {"frame": [0.0, 1.8, 12.0, 70.0], "below": [0.0, -3.2, 14.0, 80.0], "shaft": [1.0, -5.5, 30.0, 62.0], "sun": [12.0, 1.8, 7.0, 62.0], "side": [75.0, 1.8, 9.0, 62.0], "away": [180.0, 1.8, 9.0, 62.0], "wide": [60.0, 2.5, 14.0, 100.0], "high": [40.0, 1.8, 60.0, 80.0], "window": [30.0, -5.0, 48.0, 80.0], "up": [0.0, -3.0, 66.0, 100.0], "up_deep": [0.0, -7.0, 66.0, 100.0], "reef": [70.0, -6.5, 4.0, 66.0]}      # degrees from the sun, height over the sea, looking up, field of view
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
	_figure()
	for c in _env("CAMS", "side,sun,window,reef").split(","): for m in _env("MOODS", "today:golden_hour,golden_hour").split(","): shots.append([c, m])
var figure: Node3D; var fig := _env("FIG", "").split(":", false)
const SHE_RISES := 0.36      # m higher than the game holds her: there only her eyes and crown come out, and from behind that reads as an animal. A pose for the picture.
var her_: ActorRig = null; var calm_ := Calm.new(); var her_t := 0.0; var her_yaw := 0.0; const Packet := preload("res://core/m01_input/input_packet.gd")
class Calm:      # the sea as she feels it: level, no current
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return level
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
func _she_floats(n: int) -> void:      # her own body in the game's own way of keeping her head out of the water
	for i in n: var k = Packet.new(); k.cam_yaw = her_yaw; k.cam_pitch = 0.3; k.ascend = her_.eye_point().y < calm_.level - 0.3; her_.tick(1.0 / 60.0, k, calm_, her_t); her_.body.motor.swimmer.config.surface_y = wr.water.level; her_.draw(1.0); her_t += 1.0 / 60.0
func _figure() -> void:
	var who := _env("FIGURE", ""); if who == "": return
	if who == "her": OS.set_environment("AO_GIRL_BODY", "girl"); her_ = ActorRig.new(); her_.head_visible = true; figure = her_; root.add_child(her_); her_.spawn(Vector3(0, wr.water.level - 1.2, 0), true); return
	else:      # the storm lab's grey ship of 62 m, far off, its bridge lit
		var lab = load("res://tools/storm_lab.gd"); figure = lab.stand_in(); root.add_child(figure)
		var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled; uniform vec3 c; void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); } void fragment() { vec2 q = UV * 2.0 - 1.0; float r = dot(q, q); ALBEDO = c * (exp(-r * 24.0) + 0.12 * exp(-r * 5.0)) * smoothstep(1.0, 0.6, r); }"      # what an eye makes of a small far lamp
		for q in [[Vector3(0, 12.2, 1.2), 9.0, Vector3(1.0, 0.60, 0.28)], [Vector3(0, 12.0, 8.0), 6.0, Vector3(1.0, 0.56, 0.24)], [Vector3(0, 21.7, 7.0), 5.0, Vector3(1.0, 0.92, 0.80)], [Vector3(0, 6.5, -14.0), 4.0, Vector3(1.0, 0.56, 0.24)]]:
			var gm := ShaderMaterial.new(); gm.shader = sh; gm.render_priority = 4; gm.set_shader_parameter("c", q[2] * float(_env("LAMPS", "2"))); var g := MeshInstance3D.new(); var qu := QuadMesh.new(); qu.size = Vector2.ONE * q[1] * 2.0; g.mesh = qu; g.material_override = gm; g.position = q[0]; g.extra_cull_margin = 40.0; figure.add_child(g)
	SeaFloorMap.mark_mover(figure)
func _put(a: float, from: Vector3) -> void:      # to the right of the middle, at the sea's own height there
	if figure == null: return
	var her := _env("FIGURE", "") == "her"; var right := deg_to_rad(float(fig[0]) if fig.size() > 0 else 14.0); var far := float(fig[1]) if fig.size() > 1 else (7.0 if her else 520.0); var way := deg_to_rad(float(fig[2]) if fig.size() > 2 else (0.0 if her else 65.0))
	var at_ := from + Vector3(cos(a + right), 0, sin(a + right)) * far; at_.y = wr.water.level + (wr._surface.fft.height_at(at_.x, at_.z) if her else 0.0) - (far * far / 4.0e5 if not her else 0.0); figure.rotation.y = -(a + right) - PI / 2 + way; figure.position = at_
	if her: her_yaw = figure.rotation.y; figure.rotation.y = 0.0; figure.position = Vector3.ZERO; calm_.level = wr.water.level + SHE_RISES; her_.spawn(at_ - Vector3(0, 1.45 - SHE_RISES, 0), true); _she_floats(300)
	print("FIGURE ", at_, " ", her_.eye_point() if her else figure.position)
func _add(to: Node, mesh: Mesh, p: Vector3, c: Color, size := Vector3.ONE) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b)); m.set_shader_parameter("roughness_base", 0.9)
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.position = p; i.scale = size; to.add_child(i)
var _drawn := 0
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if her_ != null and at >= 0: _she_floats(maxi(roundi(60.0 * _d), 1))
	_drawn += 1; if at >= 0 and plays > 0 and _drawn % int(_env("EVERY", "1")) != 0: return false      # (EVERY=2 with --fixed-fps 60: the picture smooths over several frames as in the game, the film keeps every second one)
	if at >= 0:
		var im := root.get_texture().get_image(); im.save_png("%s/%s__%s%s.png" % [_env("OUT", "user://"), shots[at][0], str(shots[at][1]).replace(":", "_"), "_%03d" % plays if _env("FILM", "") != "" else ""])
		print("SKY ", shots[at], " ", Time.get_ticks_msec() / 1000, " s, sun ", snappedf(wr.state.sun.elev, .1), " deg, sky ", snappedf(wr.state.skylux, .0001), " lux, exposure ", wr.exposure, ", sun in the water ", RenderingServer.global_shader_parameter_get("water_sun_in"), ", sky in the water ", RenderingServer.global_shader_parameter_get("water_sky_hue"), ", the mood's own sky ", wr.sky_map.hue if wr.sky_map else Vector3.ONE)
		plays += 1
		if plays == 1 and _env("FILM", "") != "" and wr.star_field: wr.star_field.falls_at(wr._sky_time + 5.0, (-cam.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, -0.42) + Vector3(0, 0.72, 0))      # (a film of the night has its falling star)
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
	if _env("EYE", "") != "": from.y = wr.water.level + float(_env("EYE", ""))
	_put(a, from); stand.rotation.y = -a - PI / 2; stand.visible = c[1] < 0.0      # (from above, one of these stones was a dark patch in the moonlit sea)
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

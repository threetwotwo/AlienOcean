## Eye course 0.1.0 (light thread, 1 Jan 2027, Gary 30 Dec: "Use stand ins for stress test"): grey stand-ins for every hard change of light she can swim through, each swum in several ways of adjusting her eye.
## CASE=cave|arch|door|sun|surface|deep|lamp|cabin   WAYS=off,out,both,meter   OUT=dir  W=640 HH=360  FPS=24 (give --fixed-fps the same)
## A light record tried on the stand-ins: LIGHT=canyons, WATER={"silt": .8}, SUN={"turn": 90} (numbers over the record's), ROOM=[{...}] (rooms as in world_dress/light), DEEP=14; CASE=room swims into a room, CASE=colour stands before coloured blocks.
## Prints EYE way frame time stops seen  for each picture; tools/eye_course_sheet.py makes the films and the brightness lines.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 -s res://tools/eye_course.gd
extends SceneTree
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
## a case: how deep the sand lies (m), the hour or the mood, seconds, the way [second, x, height over the sand, z, turn (degrees, 0 = ahead), up (degrees)], boxes [x, y over the sand, z, w, h, d], rooms [x, y, z, r, edge, stops], lamps
const CAVE := [[-7, 4, -28, 2, 10, 28], [7, 4, -28, 2, 10, 28], [0, 8, -28, 16, 3, 28], [0, 4, -43, 16, 10, 2], [-3.4, 1, -22, 2.6, 2.4, 2.2], [3.6, 1.2, -31, 2.2, 3, 2.6], [-2.5, .8, -36, 3, 2, 2]]
const SHUT := {"shade_open": 0.0, "shade_water": 0.35}      # under a real roof no sun comes round (the garden's own fifth of it is for branches and stones), and little of the water's own light
const CASES := {
	"cave": {"deep": 10.0, "dark": SHUT, "secs": 14.0, "way": [[0, 0, 2.4, 2, 0, 0], [6, 0, 2.4, -26, 0, 0], [7.2, 0, 2.4, -28, 80, 0], [8.4, 0, 2.4, -27, 180, 0], [14, 0, 2.4, 4, 180, 0]], "box": CAVE, "rooms": [[0, 3, -30, 10, 7, 1.4]]},
	"door": {"deep": 10.0, "dark": SHUT, "secs": 9.0, "way": [[0, 0, 2.4, 0, 0, 0], [3, 0, 2.4, -14.5, 0, 0], [5.5, .4, 2.4, -14.8, 0, 0], [6, .4, 2.4, -14.5, 0, 0], [7, 0, 2.4, -12.5, 0, 0], [9, 0, 2.4, -18, 0, 0]], "box": CAVE, "rooms": [[0, 3, -30, 10, 7, 1.4]]},
	"arch": {"deep": 10.0, "dark": SHUT, "secs": 7.0, "way": [[0, 0, 2.2, 2, 0, 0], [7, 0, 2.2, -30, 0, 0]], "box": [[-5, 3, -14, 4, 7, 6], [5, 3, -14, 4, 7, 6], [0, 6.5, -14, 14, 3, 6], [-9, 1, -26, 4, 3, 4], [8, 1.4, -30, 4, 4, 4]], "rooms": []},
	"sun": {"deep": 16.0, "secs": 8.0, "way": [[0, 0, 8, 0, "away", 0], [1.5, 0, 8, 0, "away", 0], [4, 0, 8, 0, "sun", 38], [5.5, 0, 8, 0, "sun", 38], [8, 0, 8, 0, "away", -10]], "box": [[-6, 1, -9, 5, 3, 4], [7, 1.4, 10, 5, 4, 5]], "rooms": []},
	"surface": {"deep": 10.0, "secs": 8.0, "way": [[0, 0, 4, 0, 0, 12], [3, 0, 9.2, -5, 0, 8], [3.6, 0, 10.7, -6, 0, 2], [5.4, 0, 10.9, -7, 0, 0], [6, 0, 9.3, -8, 0, -6], [8, 0, 6, -12, 0, -8]], "box": [[-6, 1, -16, 5, 3, 4], [7, 1.4, -20, 5, 4, 5]], "rooms": []},
	"deep": {"deep": 90.0, "secs": 9.0, "way": [[0, 0, 84, 0, 0, -12], [7, 0, 34, -16, 0, -22], [9, 0, 30, -20, 0, 30]], "box": [[-9, 50, -24, 8, 50, 8], [10, 26, -34, 9, 52, 9]], "rooms": []},
	"lamp": {"deep": 10.0, "secs": 9.0, "mood": "moon_night", "way": [[0, 0, 2.4, 4, 0, 0], [4, 0, 2.2, -11, 0, 0], [5.5, .5, 2.2, -12, 0, 0], [7, .8, 2.4, -12, 120, 0], [9, 2, 2.6, -4, 180, 0]], "box": [[-5, 1, -17, 5, 3, 4], [6, 1.4, -16, 4, 4, 4]], "lamps": [[0, 2.6, -16.5, 40.0, 9.0]], "rooms": []},
	"open": {"deep": 24.0, "secs": 2.0, "way": [[0, 0, 15, 2, 0, 2], [2, 0, 15, 1.9, 0, 2]], "rooms": [], "box": [[-4, 15, -7, 1.3, 1.8, 1.3, .80, .22, .03], [-2, 15, -7, 1.3, 1.8, 1.3, .80, .55, .05], [2, 15, -7, 1.3, 1.8, 1.3, .35, .35, .35], [4, 15, -7, 1.3, 1.8, 1.3, .75, .75, .75], [9, 15, -17, 4, 5, 4, .6, .6, .6]]},
	"room": {"deep": 14.0, "secs": 5.0, "way": [[0, 0, 2.0, 14, 0, 2], [5, 0, 2.0, 0, 0, 2]], "rooms": [], "box": [[-4, .9, -7, 1.3, 1.8, 1.3, .80, .22, .03], [-2, .9, -7, 1.3, 1.8, 1.3, .78, .26, .36], [2, .9, -7, 1.3, 1.8, 1.3, .35, .35, .35], [4, .9, -7, 1.3, 1.8, 1.3, .75, .73, .70], [-8, 2, -16, 5, 4, 4], [8, 2.4, -18, 5, 5, 5]]},
	"colour": {"deep": 9.0, "secs": 2.0, "way": [[0, 0, 2.0, 2, 0, 2], [2, 0, 2.0, 1.9, 0, 2]], "rooms": [], "box": [[-4.2, .9, -7, 1.3, 1.8, 1.3, .80, .22, .03], [-2.5, .9, -7, 1.3, 1.8, 1.3, .78, .26, .36], [-.8, .9, -7.5, 1.3, 1.8, 1.3, .80, .55, .05],
		[.9, .9, -7.5, 1.3, 1.8, 1.3, .33, .14, .48], [2.6, .9, -7, 1.3, 1.8, 1.3, .12, .42, .30], [4.3, .9, -7, 1.3, 1.8, 1.3, .35, .35, .35], [6, .9, -7, 1.3, 1.8, 1.3, .75, .73, .70], [-8, 2, -16, 5, 4, 4], [8, 2.4, -18, 5, 5, 5]]},
	"cabin": {"deep": 10.0, "dark": SHUT, "secs": 9.0, "way": [[0, 0, 2.2, 1.6, 0, 0], [2.5, 0, 2.2, 1.2, 0, 0], [4, 0, 2.2, -1, 0, 0], [6, 0, 2.3, -9, 0, 0], [7.2, 0, 2.3, -10, 170, 0], [9, 0, 2.3, -6, 180, 0]], "lamps": [[0, 3.1, 2.4, 60.0, 4.0]], "rooms": [],
		"box": [[-2.2, 2, 1, .4, 4, 6], [2.2, 2, 1, .4, 4, 6], [0, 4, 1, 4.8, .4, 6], [0, .1, 1, 4.8, .3, 6], [0, 2, 4, 4.8, 4, .4], [-1.6, 2, -2, 1.2, 4, .3], [1.6, 2, -2, 1.2, 4, .3], [-7, 1, -16, 5, 3, 4], [6, 1.4, -18, 5, 4, 5]]}}
class Stage extends Node:      # what SkyShare asks of a game: the world, the eye, and rays against what is solid
	var world_root: WorldRoot; var cam: Camera3D; var world: Stage; var boxes: Array[AABB] = []; var sand := 0.0
	func water_y(_x: float, _z: float) -> float: return world_root.water.level
	func ray(a: Vector3, b: Vector3) -> Dictionary:
		var best := 2.0; var hit := Vector3.ZERO
		for q in boxes: var h: Variant = q.intersects_segment(a, b); if h is Vector3 and a.distance_to(h) / maxf(a.distance_to(b), 1e-6) < best: best = a.distance_to(h) / maxf(a.distance_to(b), 1e-6); hit = h
		if b.y < sand and a.y > sand and (a.y - sand) / (a.y - b.y) < best: best = (a.y - sand) / (a.y - b.y); hit = a.lerp(b, best)
		return {} if best > 1.0 else {"position": hit}
var st := Stage.new(); var wr: WorldRoot; var cam := Camera3D.new(); var share := SkyShare.new(); var she: Node3D; var C: Dictionary; var ways: PackedStringArray; var w := -1; var n := 0; var fps := 24.0
const SETTLE := 48; var FROM := float(_env("FROM", "0")); var GARDEN_EV: float = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/light/calm_garden.json")).water.ev
func _initialize() -> void:
	C = CASES[_env("CASE", "cave")].duplicate(); C.deep = float(_env("DEEP", str(C.deep))); ways = _env("WAYS", "off,out,both,meter" if not (C.rooms as Array).is_empty() else "off,meter").split(",")      # (a place without rooms of its own looks the same in the first three)
	fps = float(_env("FPS", "24")); DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/course"))
	root.size = Vector2i(int(_env("W", "640")), int(_env("HH", "360")))
	wr = WorldRoot.new(); wr.floor_y = LagoonWaterField.SURFACE_Y - float(C.deep); wr.tide_on = false; root.add_child(wr); root.add_child(cam); wr.attach_camera(cam); sea = wr.make_surface(); root.add_child(sea)
	st.world_root = wr; st.cam = cam; st.world = st; st.sand = wr.floor_y; root.add_child(st); st.add_child(share)
	var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); pl.subdivide_width = 200; pl.subdivide_depth = 200; var s := SurfaceTool.new(); s.create_from(pl, 0); var a := s.commit_to_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y = 0.07 * sin(v[i].x * 0.9 + 1.3 * sin(v[i].z * 0.4)) + 0.05 * sin(v[i].z * 1.1 + v[i].x * 0.3)
	a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); s = SurfaceTool.new(); s.create_from(am, 0); s.generate_normals(); _add(root, s.commit(), Vector3(0, wr.floor_y, 0), Color(0.50, 0.44, 0.33))
	for b: Array in C.box:
		var m := BoxMesh.new(); m.size = Vector3(b[3], b[4], b[5]); var p := Vector3(b[0], b[1] + wr.floor_y, b[2]); _add(root, m, p, Color(b[6], b[7], b[8]) if b.size() > 6 else Color(0.33, 0.31, 0.30)); st.boxes.append(AABB(p - m.size * 0.5, m.size))
	for q: Array in C.get("lamps", []):
		var l := OmniLight3D.new(); l.position = Vector3(q[0], q[1] + wr.floor_y, q[2]); l.light_color = Color(1.0, 0.75, 0.5); l.light_intensity_lumens = q[3]; l.omni_range = q[4]; l.light_size = 0.05; root.add_child(l)
		var b := SphereMesh.new(); b.radius = 0.12; b.height = 0.24; var g := MeshInstance3D.new(); g.mesh = b; g.position = l.position; var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.albedo_color = Color(1.0, 0.8, 0.55); g.material_override = gm; root.add_child(g)
	she = Node3D.new(); root.add_child(she); var body := CapsuleMesh.new(); body.radius = 0.2; body.height = 1.1; _add(she, body, Vector3.ZERO, Color(0.62, 0.30, 0.12)).rotation.x = PI * 0.5
	var head := SphereMesh.new(); head.radius = 0.17; head.height = 0.34; _add(she, head, Vector3(0, 0.12, -0.72), Color(0.62, 0.42, 0.32)); SeaFloorMap.mark_mover(she)
func _add(to: Node, mesh: Mesh, p: Vector3, c: Color) -> MeshInstance3D:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.position = p; to.add_child(i); return i
func _next() -> bool:
	w += 1; n = 0; if w >= ways.size(): return false
	var k := ways[w]; WorldRoot.ROOM_EYE = 0.0 if k in ["off", "meter"] else 2.0; WorldRoot.ROOM_DARK = float(_env("DARK", "0.5")) if k == "both" else 0.0; WorldRoot.METER = k == "meter"; wr._meter_ev = 0.0
	var rooms := []
	if k != "meter": for r: Array in C.rooms: rooms.append({"what": "stand-in", "at": [r[0], -r[2], r[1] - float(C.deep)], "r": r[3], "edge": r[4], "water": {"ev": r[5] + GARDEN_EV}})
	if OS.has_environment("ROOM"): rooms = JSON.parse_string(_env("ROOM", "[]"))      # a room of a level, tried on the stand-ins
	WorldRoot.set_light({"light": _env("LIGHT", "calm_garden"), "sun": {"clouds": 0.0, "places": []}.merged(JSON.parse_string(_env("SUN", "{}")), true), "water": {"depth": float(C.deep)}.merged(C.get("dark", {})).merged(JSON.parse_string(_env("WATER", "{}")), true), "rooms": rooms}, Transform3D.IDENTITY, self)
	var mood: String = _env("MOOD", C.get("mood", ""))
	if mood == "": wr.hours = float(_env("HOUR", str(C.get("hour", 14.0))))
	else:
		SkyMap.DRAFTS = true; wr.set_sky_mood(mood)      # it brings its hour
		if OS.has_environment("UNDER"): wr.sky_mood = wr.sky_mood.duplicate(true); wr.sky_mood.under.merge(JSON.parse_string(OS.get_environment("UNDER")), true)      # other numbers for how the mood is seen from below
	share.seen = 1.0; share._left = -1.0; for o in share._open: o.fill(1)
	return true
func _turn(q: Variant) -> float: return rad_to_deg(atan2(-wr._sun_w.x, -wr._sun_w.z)) + (180.0 if q == "away" else 0.0) if q is String else float(q)
var sea: Node3D; var _roof := 1.0; var _under := true; var _deep := -99
func _process(d: float) -> bool:
	if w < 0 and not _next(): return true
	n += 1; var t := maxf(float(n - SETTLE) / fps, 0.0) + FROM; var P: Array = C.way; var i := 0
	if OS.has_environment("AT"): t = float(OS.get_environment("AT")) + 0.001 * n
	while i < P.size() - 2 and t > float(P[i + 1][0]): i += 1
	var a: Array = P[i]; var b: Array = P[i + 1]; var k := clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0); var soft := smoothstep(0.0, 1.0, k)
	var at := Vector3(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k) + wr.floor_y, lerpf(a[3], b[3], k))
	cam.rotation = Vector3(deg_to_rad(lerpf(a[5], b[5], soft)), lerp_angle(deg_to_rad(_turn(a[4])), deg_to_rad(_turn(b[4])), soft), 0.0); cam.global_position = at; cam.fov = 62.0; wr.set_fov(62.0)
	she.global_transform = Transform3D(Basis.from_euler(Vector3(0.25 * cam.rotation.x, cam.rotation.y, 0)), at + cam.global_basis * Vector3(0.0, -0.75, -2.6)); she.visible = _env("CASE", "") != "cabin" or t > 99.0
	var k60 := maxi(roundi(60.0 * d), 1); for i60 in k60: share.plug_tick(d / k60, st)      # (the game asks sixty times a second)
	if wr.reef_light and not wr._rl_s.is_empty(): for i60 in k60 - 1: wr.reef_light.step(wr._surface.floor_map, at, wr._rl_s)      # (the bounced light works a little each picture, at sixty a second: at twelve it came five times too late, and the walls stayed lit)
	var wave: float = (sea as SeaSurface).fft.height_at(at.x, at.z) if sea is SeaSurface else 0.0; wr.set_eye_wave(wave); var eye_y := at.y - wave      # the eye is under water when it is under the wave over it
	var under := eye_y < wr.water.level; var deep := floori(maxf(wr.water.level - eye_y - WorldRoot.light_neutral_z, 0.0))      # as GameRoot does it
	if n == 1 or under != _under or deep != _deep or absf(wr.roof_light - _roof) > 0.015 or WorldRoot.room_step(at): wr.apply(eye_y); _under = under; _deep = deep; _roof = wr.roof_light
	wr.view_adapt(-cam.global_basis.z.y, d, wr.water.level - eye_y, float(C.deep) if under else -1.0, -cam.global_basis.z)
	if OS.has_environment("DUMP") and absf(t - float(OS.get_environment("DUMP"))) < 0.5 / fps:      # every light number as it stands, to compare two ways or two moments
		for g in RenderingServer.global_shader_parameter_get_list(): var gv: Variant = RenderingServer.global_shader_parameter_get(g); if not gv is Object: print("NUM %d.%s %s %s" % [w, ways[w], g, gv])
		print("NUM %d.%s energy %s ambient %s bg %s" % [w, ways[w], wr.light.light_energy, wr.env.ambient_light_energy if "env" in wr and wr.env else 0, wr.exposure])
	if n > SETTLE + 1:      # the picture drawn for the step before
		var im := root.get_texture().get_image(); im.save_jpg("%s/%s_%04d.jpg" % [_env("OUT", "/tmp/course"), ways[w], n - SETTLE - 2], 0.92)
		if n == SETTLE + 2: print("SUN stands at ", wr._sun_w)
		print("EYE %s %d %.3f %.3f %.4f %.3f" % [ways[w], n - SETTLE - 2, t, wr._adapt, wr.meter_sees, wr.roof_light])
	if (t >= float(_env("TO", str(C.secs))) or (OS.has_environment("AT") and n > SETTLE + 3)) and not _next(): print("done"); return true
	return false

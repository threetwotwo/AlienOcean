## Stills of a grey level from fixed places, with the look's numbers changed between them (23 Dec 2026): to judge a level's light without playing it.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/blockout/level_stills.gd -- --record <a level record, profile.json>
##        --shots shots.json --out DIR [--size W H]
## shots.json: {"clock": {name: seconds of the sea's time at which that place starts to settle}, "eye": true = through her own eyes, for close looks, "with_her": [names of places, first in the list, drawn from behind her all the same], "settle": frames before the first look is saved (50; 24 is enough where no light builds up slowly), "places": [[name, [x, y, z], [look x, y, z]], ...], a place with an end as well, [name, from, look, to, look], and "film": pictures = a swim between them (at --fixed-fps a second), "looks": [[name, {"cave": {...}, "world": {...}, "water": {...}, "tree": {...}, "hide": [names of nodes]}, [names of the places it is for; none = all; not for the first]], ...]}; record frame (x east, y north, z up from the water)
extends SceneTree

var a := {"--record": "", "--shots": "", "--out": "/tmp/stills"}; var size_ := Vector2i(960, 540)
var g: GameRoot; var m: KitPlay; var S: Dictionary; var i := 0; var j := 0; var n := 0
var _hidden: Array[Node] = []; var _lit := false
var _was: Array[Callable] = []      # how each knob stood before a look turned it: every look starts from the level as it is played
const Y0 := LagoonWaterField.SURFACE_Y

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_; DirAccess.make_dir_recursive_absolute(a["--out"])
	S = JSON.parse_string(FileAccess.get_file_as_string(a["--shots"]))
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)

## "live": S = stay open that many seconds for DIR/next.json, another list of the same kind ("size": [W, H] too): loading is minutes, one more look seconds.
## A next.json that comes before the list is through takes its place after the picture in hand
func _more() -> bool:
	var f: String = a["--out"] + "/next.json"; var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(f):
		if Time.get_ticks_msec() - t0 >= 1000 * int(S.get("live", 0)): return false
		OS.delay_msec(500)
	var got = JSON.parse_string(FileAccess.get_file_as_string(f)); DirAccess.remove_absolute(f)
	if not got is Dictionary: return false
	S = got; i = 0; j = 0; n = 0
	if S.has("size"): size_ = Vector2i(int(S.size[0]), int(S.size[1])); DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_
	return true

func v(q: Array) -> Vector3: return Vector3(q[0], q[2] + Y0, -q[1])

func _process(_d: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if i >= S.places.size() or (n == 0 and S.has("live") and FileAccess.file_exists(a["--out"] + "/next.json")): return not _more()
	if j > 0 and S.looks[j].size() > 2 and not S.places[i][0] in S.looks[j][2]:      # a look that names its places is drawn at those alone
		n = 0; j += 1
		if j >= S.looks.size(): j = 0; i += 1
		return false
	var P: Array = S.places[i]; var on := clampf(float(n - _settle()) / maxf(float(S.get("film", 0)), 1.0), 0.0, 1.0) if P.size() > 4 else 0.0; var at := v(P[1]).lerp(v(P[3]), on) if P.size() > 4 else v(P[1]); var to := (v(P[2]).lerp(v(P[4]), on) if P.size() > 4 else v(P[2]) if P[2] is Array else at) - at; root.use_taa = true      # edges smoothed as in play
	if P[2] is float and float(P[2]) != 0.0:      # a number in place of the point looked at: toward the sun as it stands in the water, turned up by so many degrees
		var sw: Vector3 = g.world_root._sun_w; to = Vector3(sw.x, 0.0, sw.z).normalized() * cos(deg_to_rad(P[2])) + Vector3.UP * sin(deg_to_rad(P[2]))
	if n == 0 and j == 0:
		var b = g.girl.body; b.global_position = at; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		b.motor.swimmer.yaw = atan2(-to.x, -to.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.core = g.cam.core.get_script().new()
	if S.get("eye", false) and not P[0] in S.get("with_her", []):      # seen by her own eye from that very place, for close looks: she stands still and isn't drawn
		var b = g.girl.body; g.cam.request("first_person"); b.global_position = at; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; g.girl.mq.visible = false
	elif n == 0 and not g.girl.mq.visible: g.cam.request("swim"); g.girl.mq.visible = true      # after such a look she is seen from behind again
	g.cam.yaw = atan2(-to.x, -to.z); g.cam.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	if n == 0 and g.sky_share != null: g.sky_share.set_look(S.looks[j][1].get("cave", {}))
	if n == 0: root.scaling_3d_scale = 0.25 if _rest() > 0 else 1.0
	if n == _rest() and n > 0: root.scaling_3d_scale = 1.0
	if n == 0 and S.get("clock", {}).has(P[0]): g.world_root._surface.fft.time_s = float(S.clock[P[0]]) - _rest() / 30.0      # the sea's own time, so a picture can be taken with a gap of sun on its place ("sun_on")
	if n == 0:
		for q in _was: q.call()
		_was.clear()
	if n == 0:                                             # any other knob of the world: "world": {"god_rays": false}
		for k in S.looks[j][1].get("world", {}): _was.append(g.world_root.set.bind(k, g.world_root.get(k))); g.world_root.set(k, S.looks[j][1].world[k])
	if S.looks[j][1].has("sun_adapt"): WorldRoot.SUN_ADAPT = float(S.looks[j][1].sun_adapt)      # stops the eye closes toward the sun
	if n == 0 and S.looks[j][1].has("mood"): SkyMap.DRAFTS = true; g.world_root.set_sky_mood(S.looks[j][1].mood); if S.looks[j][1].has("under"): g.world_root.sky_mood = g.world_root.sky_mood.duplicate(); g.world_root.sky_mood.under = S.looks[j][1].under      # a sky by name: "mood": "golden_hour" (world_dress/sky/moods.json), with "hour" beside it; "under": {} = without its numbers for the water
	if n == 0 and S.looks[j][1].has("motes"): g.world_root.sky_mood = g.world_root.sky_mood.duplicate(); g.world_root.sky_mood.motes = S.looks[j][1].motes; g.world_root._set_motes()      # what drifts in the water, tried: the mood's "motes" numbers
	if n == 0 and S.looks[j][1].has("haze"): g.world_root.sky_mood = g.world_root.sky_mood.duplicate(); g.world_root.sky_mood.haze = S.looks[j][1].haze; g.world_root._set_haze(); g._applied_hours = -99.0      # how far one sees, tried: the mood's "haze" numbers
	if n == 0 and (S.looks[j][1].has("motes_old") or S.get("fresh", false)): preload("res://tools/motes_fresh.gd").old(g.world_root, S.looks[j][1].get("motes_old", {}))      # "fresh": the motes' shaders as they stand on the disk now; "motes_old": an older tree's
	if n == 0 and S.looks[j][1].has("hour"): g.clock.set_hours(float(S.looks[j][1].hour) + (g.clock.hours - fposmod(g.clock.hours, 24.0))); g._applied_hours = -99.0      # another time of day: "hour": 12 (it stays until a look names another)
	if n == 0 and (_lit or S.looks[j][1].has("light")):    # the level's light with some of its numbers changed: "light": {"sun": {"places": [...]}, "water": {...}}; a look without any gets the level's own back
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a["--record"])); var by: Dictionary = S.looks[j][1].get("light", {}); for k: String in by: rec[k] = (rec.get(k, {}) as Dictionary).merged(by[k], true)
		WorldRoot.set_light(rec, BlockoutLevel.light_frame(Y0), self); g._applied_hours = -99.0; _lit = not by.is_empty()
	if n == 0 and S.looks[j][1].has("water"): WorldRoot.set_level_water(S.looks[j][1].water, self); g._applied_hours = -99.0; _lit = true      # (the world takes it at once: it looks only when the hour or her depth has changed)  # the level's water settings, whole (adapters/godot/world_root.gd LEVEL_WATER)
	if n == 0 and g.level.get("forest") != null:      # the coral trees' skin: "tree": {"fluor_k": 0}
		for k in S.looks[j][1].get("tree", {}): var t: ShaderMaterial = g.level.forest.mat; _was.append(t.set_shader_parameter.bind(k, t.get_shader_parameter(k))); t.set_shader_parameter(k, S.looks[j][1].tree[k])
	if n == 0:                                             # the garden stones' skin: "rock": {"paint_k": 0.4, "dust_c": "e5cf99"} (look/rock_surface.gdshader)
		var seen := {}      # (stones of one kind share a skin: once each)
		for q: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false) if S.looks[j][1].has("rock") else []:
			var r := q.material_override as ShaderMaterial
			if r == null or seen.has(r) or not r.shader.resource_path.ends_with("rock_surface.gdshader"): continue
			seen[r] = true
			for k in S.looks[j][1].rock: _was.append(r.set_shader_parameter.bind(k, r.get_shader_parameter(k))); var v: Variant = S.looks[j][1].rock[k]; r.set_shader_parameter(k, Color(v) if v is String else v)
		if not seen.is_empty(): print("ROCK SKINS ", seen.size())
	if n == 0:                                             # the corals' skin: "coral": {"life_relief": 0.6} (look/coral_life.gdshaderinc)
		for k in S.looks[j][1].get("coral", {}):
			var w: Variant = S.looks[j][1].coral[k]
			for q in ReefCell._mats: _was.append(ProgramFit.set_value.bind(q, k, q.get_shader_parameter(k))); ProgramFit.set_value(q, k, Vector2(w[0], w[1]) if w is Array else w)
	if n == 0:                                             # a STAND-IN for a thing that shines by itself: "lamps": {place: [[x, y (0..1 of the picture), metres off, "ffb060", lumens, reach]]}, to see how a look treats it before it is made
		for q: Node in root.find_children("StandInLamp*", "", true, false): q.queue_free()
	if n == 2:
		for q: Array in S.looks[j][1].get("lamps", {}).get(P[0], []):
			var o := OmniLight3D.new(); o.name = "StandInLamp"; o.light_color = Color(str(q[3])); o.light_intensity_lumens = float(q[4]); o.omni_range = float(q[5]); root.add_child(o)
			o.global_position = root.get_camera_3d().project_position(Vector2(q[0], q[1]) * Vector2(root.size), float(q[2]))
	if n == 0 and S.looks[j][1].has("sand_tiles"): SandTiles.on = bool(S.looks[j][1].sand_tiles)      # false = each sheet of sand in one piece: is a line on it the cutting's?
	if n == 0:                                             # "godot_light": ["*"] = the sand and rock of these places (globs over ScenePlace names) keep Godot's light, the others are lit by our own lines (own_light_place.gd): a step where two places meet is the two lights'
		for q in root.find_children("OwnLight", "", true, false): var by_godot: bool = (S.looks[j][1].get("godot_light", []) as Array).any(func(k): return String(q.get_parent().name).match(k)); q.set_process(not by_godot); if by_godot: q.wear(false)
	if n == 0:                                             # nodes left out of this look, by name (globs): "hide": ["Reef", "Sand*"]; what the count of triangles then loses is theirs
		for q: Node in _hidden: q.visible = true
		_hidden.clear()
		for k in S.looks[j][1].get("hide", []):
			for q in root.find_children(k, "", true, false):
				if q.get("visible") == true: q.visible = false; _hidden.append(q)
	n += 1
	if S.has("wide"):      # {place: angle across, degrees}: a zoom into one place, the way a person enlarges a picture (left out = the game's own view)
		var w := float(S.wide.get(P[0], 0)); if w > 0: RenderingServer.frame_pre_draw.connect(func() -> void: root.get_camera_3d().fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(w) * 0.5) * size_.y / size_.x)), CONNECT_ONE_SHOT)
	if S.has("film") and P.size() > 4:      # a short swim: every picture of it, for flicker and things that pop
		if n >= _settle() and n < _settle() + int(S.film): RenderingServer.frame_post_draw.connect(_frame.bind("%s/%s_%s_%04d.jpg" % [a["--out"], P[0], S.looks[j][0], n - _settle()]), CONNECT_ONE_SHOT)
		elif n >= _settle() + int(S.film): n = 0; j += 1; i += int(j >= S.looks.size()); j %= S.looks.size()
		return false
	if n == _settle():
		RenderingServer.frame_post_draw.connect(_save.bind("%s/%s_%s.%s" % [a["--out"], P[0], S.looks[j][0], S.get("as", "jpg")]), CONNECT_ONE_SHOT)
	if n > _settle():
		n = 0; j += 1
		if j >= S.looks.size(): j = 0; i += 1
	return false

## "rest": frames, drawn small, before a look settles: the soft light spreads from nothing at every new place (reef_light.gd: about 60 frames), and
## a picture taken before that is darker than play
func _rest() -> int: return int(S.get("rest", 0)) / (1 if j == 0 else 2)
func _settle() -> int: return _rest() + int(S.get("settle", 50) if j == 0 else 24)
func _frame(f: String) -> void: root.get_texture().get_image().save_jpg(f, 0.92)

func _save(f: String) -> void:
	if f.ends_with(".png"): root.get_texture().get_image().save_png(f)      # "as": "png": every step of light as it was drawn, for measuring
	else: root.get_texture().get_image().save_jpg(f, 0.92)
	const TK := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME; var parts := ""
	for q: Viewport in [root] + root.find_children("*", "SubViewport", true, false):      # thousands of triangles, each picture's own and its shadow maps'
		var see := RenderingServer.viewport_get_render_info(q.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, TK); var shade := RenderingServer.viewport_get_render_info(q.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, TK)
		if see + shade > 1000: parts += " %s %d+%d" % [q.name, see / 1000, shade / 1000]
	var h := g.girl.body.global_position; print("still ", f, "  she at (%.1f, %.1f, %.1f), camera at (%.1f, %.1f, %.1f)" % [h.x, -h.z, h.y - Y0, root.get_camera_3d().global_position.x, -root.get_camera_3d().global_position.z, root.get_camera_3d().global_position.y - Y0], "  sky seen %.2f, light left %.3f, %d draw calls, %d thousand triangles (" % [g.sky_share.seen if g.sky_share else 1.0, g.world_root.roof_light, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000], parts.strip_edges(), ")")

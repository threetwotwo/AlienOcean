## Kelp film 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): stills and films of a level with kelp, the real girl in it. Orders as tools/lagoon_dress/meadow_film.gd:
## xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/kelp/kelp_film.gd -- orders.json [profile.json]     (AO_GIRL_BODY=girl)
## orders: [{"out": folder, "way": [[x, y, z], ...] (record coordinates: north, up), "pace": .5, "eye": "hers" | [side, front, up, look up] (beside her) | {"at": [x, y, z], "to": [x, y, z]}, "fov": 60, "take": [[from s, to s]], "every": 1, "size": [960, 540], "still": wait this many frames, then one picture}]
## A file WATCH (env) is read again for more orders when these are done, until it holds "quit".
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const Play := preload("res://adapters/godot/kit_play.gd")
var g: GameRoot; var orders := []; var o := {}; var n := -1; var k := 0; var eye: Camera3D; var saved := 0; var way := PackedVector3Array(); var turn_ := Vector2.ZERO; var hd := 0.0; var at_ := Vector3.ZERO; var wait := 0; var seen := ""; var up := false; var tris_ := []
func _initialize() -> void:
	Engine.physics_ticks_per_second = 60; var a := OS.get_cmdline_user_args(); orders = JSON.parse_string(FileAccess.get_file_as_string(a[0])); root.size = Vector2i(960, 540); root.use_taa = true; RenderingServer.render_loop_enabled = false; _start.call_deferred(a[1] if a.size() > 1 else "res://sandboxes/kelp_forest/profile.json")
func _start(p: String) -> void:
	g = Play.make_game(p); g.input_source = _pad; root.add_child(g); eye = Camera3D.new(); eye.near = 0.05; eye.far = 400.0; root.add_child(eye)
	for i in 4: await physics_frame
	g.adopt_grass(); eye.attributes = g.cam.attributes; eye.environment = g.cam.environment; eye.cull_mask = g.cam.cull_mask; print("F sun ", g.world_root.light.global_basis.z); print("F ready ", Time.get_ticks_msec() / 1000, " ", g.level.kelp.stats if g.level.has("kelp") else ""); wait = 20; up = true
var FPS := float(OS.get_environment("AO_FILM_FPS")) if OS.get_environment("AO_FILM_FPS") != "" else 30.0      # must be what --fixed-fps says; 15 = half the drawing for a film of 15 pictures a second
func _ease(k: float) -> float: return 1.0 - pow(1.0 - k, 30.0 / FPS)
func w3(p: Array) -> Vector3: return Vector3(p[0], p[2] + LagoonWaterField.SURFACE_Y, -p[1])
func _pad(_t: float):
	var inp = Packet.new(); if n < 6 or k >= way.size() or n / FPS > float(o.get("lets_go", 1e9)): return inp
	var c: Vector3 = g.girl.centre()
	while k < way.size() - 1 and c.distance_to(way[k]) < 1.2: k += 1
	var d := (way[k] - c).limit_length(3.0); if k == way.size() - 1 and d.length() < 0.8: return inp
	var e := Vector2(wrapf(atan2(-d.x, -d.z) - g.cam.yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - g.cam.pitch)
	turn_ = turn_.lerp((e * 2.0).limit_length(1.2), _ease(0.08)); inp.look = turn_ * Vector2(-1, 1); inp.move = Vector2(0, float(o.get("pace", 0.5))); return inp
func _save() -> void: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [o.out, saved], 0.93); saved += 1
func _in(s: float, early := 0.0) -> bool:
	for w: Array in o.get("take", []): if s >= w[0] - early and s < w[1]: return true
	return false
func _process(_d: float) -> bool:
	if OS.get_environment("TICKS") != "": print("F t ", Time.get_ticks_msec(), " n ", n, " phys ms ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, 1), " proc ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, 1), " pf ", Engine.get_physics_frames(), " draw ", RenderingServer.render_loop_enabled)
	if wait > 0: wait -= 1; RenderingServer.render_loop_enabled = false; return false      # (drawing only for a shot: each picture nobody asked for costs seconds here)
	if not up: return false
	if n < 0:
		if orders.is_empty():
			var f := OS.get_environment("WATCH"); if f == "": return true
			var t := FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else ""
			if "quit" in t: return true
			if t == seen or t == "": RenderingServer.render_loop_enabled = false; OS.delay_msec(200); return false
			var js = JSON.parse_string(t); if js == null: return false
			seen = t; orders = js; if orders.is_empty(): return false
		o = orders.pop_front(); RenderingServer.render_loop_enabled = o.has("still"); n = 0; k = 1; saved = 0; turn_ = Vector2.ZERO; DirAccess.make_dir_recursive_absolute(o.out); way = PackedVector3Array(); for w: Array in o.get("way", []): way.append(w3(w))
		print("F water neutral ", WorldRoot.light_neutral_z, " asked ", WorldRoot.level_water.get("neutral"), " cdom ", g.world_root.cdom, " floor ", g.world_root.floor_y, " rooms ", WorldRoot._rooms.size())      # (what the water really is, not only what the file asks for)
		eye.fov = float(o.get("fov", 60)); var z: Array = o.get("size", [960, 540]); root.size = Vector2i(z[0], z[1])
		if o.has("mat"): for q in o.mat: var v = o.mat[q]; g.level.kelp.look(q, Vector3(v[0], v[1], v[2]) if v is Array else v)
		if o.has("giant_s"): for q in get_nodes_in_group("observe_subjects"): if q.name.begins_with("Giant_"): q.t = float(o.giant_s)      # (where the large animal is on its round as the shot begins)
		if o.has("reload"): g.level.kelp.reload()
		if o.has("fish"):      # how the fish at the parting looks, while it runs; what it wears now is printed
			for c in g.find_child("Tempter", true, false).school.get_children(): if c is MultiMeshInstance3D and c.multimesh.mesh: for j in c.multimesh.mesh.get_surface_count(): var q: Material = c.multimesh.mesh.surface_get_material(j); if q is ShaderMaterial: print("F fish ", c.name, " ", j, " ", o.fish.keys().map(func(k_): return [k_, q.get_shader_parameter(k_)])); o.fish.keys().map(func(k_): q.set_shader_parameter(k_, o.fish[k_]))
		if o.has("water"): for q in o.water: WorldRoot.level_water[q] = float(o.water[q]); WorldRoot.level_water.id = hash(WorldRoot.level_water); g.world_root.apply(eye.global_position.y)      # (light and stone may be tuned while it runs)
		if o.has("stone"): for m in g.find_children("*", "GeometryInstance3D", true, false): if m.material_override is ShaderMaterial and m.material_override.get_shader_parameter("paint_k") != null: for q in o.stone: m.material_override.set_shader_parameter(q, Color(o.stone[q]) if o.stone[q] is String else o.stone[q])
		if g.level.has("kelp"): g.level.kelp.visible = o.get("kelp", 1) > 0      # (0: what the place costs without it)
		if g.level.has("kelp"): for c in g.level.kelp.get_children(): if c is MultiMeshInstance3D: c.layers = 0 if ("shade" if c.cast_shadow == 3 else "%d" % (c.multimesh.mesh.surface_get_array_index_len(0) / 3)) in o.get("hide", []) else 32      # (what each part of it costs)
		if not way.is_empty():
			var b = g.girl.body; var to := (way[1] if way.size() > 1 else way[0] + Vector3(0, 0, -1)) - way[0]; b.global_position = way[0]; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false; b.motor.swimmer.yaw = atan2(-to.x, -to.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.core = g.cam.core.get_script().new(); g.cam.yaw = b.motor.swimmer.yaw; g.cam.pitch = 0.0
	n += 1; var s := n / FPS; var c0: Vector3 = g.girl.centre(); var y0: float = g.girl.body.motor.swimmer.yaw; at_ = c0 if n < 3 else at_.lerp(c0, _ease(0.12)); hd = y0 if n < 3 else lerp_angle(hd, y0, _ease(0.03)); var fw := Vector3(-sin(hd), 0, -cos(hd)); var rt := Vector3(cos(hd), 0, -sin(hd)); var v: Variant = o.get("eye", "hers"); var mid := c0 * 0.6 + at_ * 0.4
	if v is Array: eye.global_position = mid + rt * v[0] + fw * v[1] + Vector3.UP * v[2]; eye.look_at(mid + fw * 0.25 + Vector3.UP * v[3]); eye.current = true
	elif v is Dictionary: eye.global_position = w3(v.at); eye.look_at(w3(v.to)); eye.current = true
	else: g.cam.current = true
	if o.has("still"):
		RenderingServer.render_loop_enabled = n > int(o.still) - 9
		if n == int(o.still) - 8: tris_ = []
		if n > int(o.still) - 8: tris_.append(snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, 0.01))      # (one picture is no measure: maps drawn every few pictures come and go)
		if n == int(o.still): RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
		if n > int(o.still): print("F still ", o.out, " ", Time.get_ticks_msec() / 1000, " tris ", tris_, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); n = -1
		return false
	RenderingServer.render_loop_enabled = _in(s, float(o.get("early", 0.3))); if _in(s) and n % int(o.get("every", 1)) == 0: RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
	var end := 0.0; for w: Array in o.take: end = maxf(end, w[1])
	if n % 30 == 0: print("F %.0f s at %s, %.2f m/s, engine %d MB, graphics %d MB" % [s, c0.snapped(Vector3.ONE * 0.1), g.girl.body.motor.swimmer.vel.length(), OS.get_static_memory_usage() / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	if s > end: print("F done ", o.out, " pictures ", saved, " at ", Time.get_ticks_msec() / 1000); n = -1
	return false

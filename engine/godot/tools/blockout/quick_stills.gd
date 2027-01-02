extends "res://tools/perf_runner/place_time.gd"
## Stills of a place after a few frames each, for a slow machine without a graphics card: no clock, no questions, nothing that waits for a worker (29 Dec 2026).
##   godot --path . --script res://tools/blockout/quick_stills.gd -- --record <profile.json> --views views.json --out DIR --windowed
## Where she stood for each picture is written to DIR/stands.json; Env AO_STANDS = such a file: the next version is drawn from exactly there, without searching (before and after from one place)
## A view with a fifth part tries a paint on one stone, several in one run, for loading takes longest: ["rin@lighter", at, look, "eyes", {"stone": [x, y], "paint": {"paint_k": 1.4}}] (shader values of look/rock_surface.gdshader; what stands before the @ names the place she stands at)
## {"hour": 14.6, "tick": 1200} in that fifth part sets the world's clock (day kept) and the sea's own time, so that two hours are compared under the same waves: hours of one place in one run (2 Jan)
## {"mood": "golden_hour", "hour": 17.66} there sets a sky of world_dress/sky/moods.json with its hour
## {"sun": 1} there holds the level's drifting gaps of sun so that she stands in one (0 = in the shade between them): two pictures of one place then differ only in what is tried
## {"rooms": [...]} sets a level's rooms of light as world_dress/light/*.json holds them, from that view on
## {"water": {"sand_far": 0.07}} there tries numbers of the level's own water ("water" in world_dress/light/*.json), several in one run
## {"parts": {"way_corals": "/tmp/try2.json"}} builds a part of the level ("beside" in its profile) anew from another file, "" = without it: several layouts, and before and after, in one run (2 Jan)
## Env AO_STAY=1: when the views are done it waits, without work, for a next file DIR/next.json with more views (an empty list ends it): a change is seen after one or two minutes instead of after the eight of loading
## views.json as in place_time.gd: [[name, [x, y, z], [look x, y, z], "eyes" or "her"], ...]; Env AO_FRAMES = frames a picture (14)
func _run() -> void:
	if OS.get_environment("AO_STANDS") != "" and not JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("AO_STANDS"))) is Dictionary: push_error("AO_STANDS is no file of stands"); quit(1); return      # (said before the eight minutes of loading)
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	m.ui.visible = false; var n := int(OS.get_environment("AO_FRAMES")) if OS.get_environment("AO_FRAMES") != "" else 14
	var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("AO_STANDS"))) if OS.get_environment("AO_STANDS") != "" else {}; var stood := {}
	var todo: Array = JSON.parse_string(FileAccess.get_file_as_string(a["--views"])); var next: String = a["--out"].path_join("next.json")
	while not todo.is_empty():
		for view in todo: await _view(view, n, known, stood)
		todo = []
		if OS.get_environment("AO_STAY") == "1": print("WAITS for %s, %d s" % [next, Time.get_ticks_msec() / 1000])
		while OS.get_environment("AO_STAY") == "1" and not FileAccess.file_exists(next): OS.delay_msec(500)
		if FileAccess.file_exists(next): OS.delay_msec(200); todo = JSON.parse_string(FileAccess.get_file_as_string(next)); DirAccess.remove_absolute(next)
	print("STILLS done, %d s" % (Time.get_ticks_msec() / 1000)); quit()

func _view(view: Array, n: int, known: Dictionary, stood: Dictionary) -> void:
	var place: String = view[0].get_slice("@", 0)
	if view.size() > 4 and view[4].has("mood"): g.world_root.set_sky_mood(view[4].mood); print("MOOD %s" % view[4].mood)
	if view.size() > 4 and view[4].has("hour"): g.clock.set_hours(floorf(g.clock.hours / 24.0) * 24.0 + float(view[4].hour)); g.world_root.hours = g.clock.hours; g.world_root.lit_anew.emit(); print("HOUR %.2f" % fmod(g.clock.hours, 24.0))
	if view.size() > 4 and view[4].has("water"):
		for k in view[4].water: WorldRoot.level_water[k] = float(view[4].water[k])
		WorldRoot.level_water.id = hash(WorldRoot.level_water); g.world_root.lit_anew.emit(); print("WATER %s" % [view[4].water])
	if view.size() > 4 and view[4].has("rooms"):      # (from here to the run's end; the views without them come first)
		WorldRoot._rooms.clear(); WorldRoot.set_rooms(view[4].rooms, Transform3D.IDENTITY); g.world_root.lit_anew.emit(); print("ROOMS %d" % view[4].rooms.size())
	if view.size() > 4 and view[4].has("parts"): for k in view[4].parts: _part(k, view[4].parts[k])
	if view.size() > 4 and view[4].has("paint"): print("PAINTED %s on %d meshes" % [view[4].paint, _paint(view[4].stone, view[4].paint)])
	at_ = _v(view[1]); to_ = _v(view[2]); g.clock.paused = false; var b = g.girl.body; b.global_position = at_; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
	_aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw; g.cam.core = g.cam.core.get_script().new(); var eyes: bool = view.size() > 3 and view[3] == "eyes"; g.cam.shot = "first_person" if eyes else "explore"
	var share := root.scaling_3d_scale; root.scaling_3d_scale = share * 0.25      # on the way only the place counts, not the picture: a slow machine draws these frames in a fraction
	stand_ = _v(known[place]) if known.has(place) else at_; hold = true
	if eyes and not known.has(place):      # her head stands before her middle and the lens follows a few frames late: she is moved a quarter of what is missing each frame until the lens has stood in its place for four frames
		var good := 0; var i := 0; var was := INF; var best := INF; var best_at := stand_      # best: where the lens came nearest. Lower than the ground lets her lens go she must not be put: drawn again from such a stand she was under the sand (1 Jan)
		while good < 4 and i < 40:      # (near the ground she cannot go as low as asked: where nothing gets better any more, that is the place)
			i += 1; await _wait(0.0, 1); var miss := at_ - g.cam.global_position; good = good + 1 if miss.length() < 0.05 or (i > 14 and absf(miss.length() - was) < 0.01) else 0; was = miss.length()
			if i > 6 and was < best - 0.02: best = was; best_at = stand_
			if i > 6: stand_ += miss * 0.25
		stand_ = best_at
	if view.size() > 4 and view[4].has("sun"): _hold_sun(stand_, clampf(float(view[4].sun), 0.0, 1.0))
	if view.size() > 4 and view[4].has("tick"): await _wait(0.0, 30); g.clock.tick = int(view[4].tick)      # (the light has spread before the sea is set to its moment)
	await _wait(0.0, maxi(n, 24) if eyes and known.has(place) else n); root.scaling_3d_scale = share; await _wait(0.0, 4)
	stood[view[0]] = [stand_.x, -stand_.z, stand_.y - LagoonWaterField.SURFACE_Y]; var keep := FileAccess.open(a["--out"].path_join("stands.json"), FileAccess.WRITE); keep.store_string(JSON.stringify(stood)); keep.close(); known[place] = stood[view[0]]
	await _shot(view[0] + ".jpg"); print("STILL %s, %d s, the lens is %.2f m off" % [view[0], Time.get_ticks_msec() / 1000, g.cam.global_position.distance_to(at_) if eyes else 0.0])

## A part of the level built anew from another file ("" = gone)
func _part(named: String, file: String) -> void:
	var was: Node = null
	for q in root.find_children("*", "Node3D", true, false): if q.get_meta("part_of", String(q.name)) == "Beside_" + named: was = q
	if was == null: push_error("no part %s in this level" % named); return
	var b: Node3D = was.get_script().new(); b.part = true; b.at_side_of = was.at_side_of; b.field = was.field; var up: float = was.lift; var by := was.get_parent(); var swing: float = ReefCell.swing; var life: String = ReefCell.life; var coat: String = ReefCell.MATS[0]
	was.free()      # first: a part that goes sets the corals' shared coat back (scene_place.gd _reef), and the one that comes puts it on again; one without corals does not, so it is put on here
	if file == "": file = "user://no_part.json"; var none := FileAccess.open(file, FileAccess.WRITE); none.store_string('{"stones": [], "reef": []}'); none.close()
	by.add_child(b); b.setup(file, [], up); ReefCell.wear(coat); ReefCell.life = life; ReefCell.swing = swing; b.set_meta("part_of", "Beside_" + named); print("PART %s from %s" % [named, file])


## The second of the sea's clock at which the gaps of sun (adapters/godot/sun_map.gd) give "at" the wanted share, held there; as in tools/fish_close.gd
func _hold_sun(at: Vector3, want: float) -> void:
	var map: SunMap = g.world_root.sun_map
	if not is_instance_valid(map) or float(SunMap.level.get("clouds", 0.0)) <= 0.0: return
	var C: Array[Vector3] = []; var code := FileAccess.get_file_as_string("res://look/sun_map.gdshader").get_slice("const vec3 C[5]", 1).get_slice(";", 0)
	for q in RegEx.create_from_string("vec3\\((-?[\\d.]+), (-?[\\d.]+), (-?[\\d.]+)\\)").search_all(code): C.append(Vector3(float(q.get_string(1)), float(q.get_string(2)), float(q.get_string(3))))
	var up: float = g.world_root.water.level; var sun: Vector3 = g.world_root._sun_w; var edge: Vector2 = SunMap.level.get("cloud_edge", SunMap.GAP_EDGE)
	var e := (SunMap.entry(at, up, sun) - SunMap.entry(SunMap.level.get("cloud_at", Vector3.ZERO) + Vector3(0, up, 0), up, sun)) / float(SunMap.level.get("cloud_m", 16.0)); var best := -INF; var second := 0.0; var got := 0.0
	for t in 1000:
		var x := 0.0
		for c in C: x += cos(TAU * (c.x * e.x + c.y * e.y - c.z * (t - float(SunMap.level.get("cloud_t", 0.0))) / 1000.0)) / 5.0
		var open := smoothstep(edge.x, edge.y, x); var fit := -absf(open - want) + 0.001 * (x if want > 0.5 else -x)
		if fit > best: best = fit; second = t; got = open
	map.held_time = second; print("SUN %.2f on her, held at %d s" % [got, second])

func _paint(at: Array, paint: Dictionary) -> int:
	var done := 0
	for q in root.find_children("*", "MeshInstance3D", true, false):
		var skin = q.material_override
		if skin is ShaderMaterial and skin.shader.resource_path.ends_with("rock_surface.gdshader") and Vector2(q.global_position.x, -q.global_position.z).distance_to(Vector2(at[0], at[1])) < 0.1:
			done += 1
			for k in paint: skin.set_shader_parameter(k, paint[k])
	return done

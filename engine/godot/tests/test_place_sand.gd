## A place's sand with the bake and in its small programs (ScenePlace._cheap_sand, 28 Dec 2026) looks as it did without them: the calm garden's own sand, its lag and its paint, without the rest of the garden. Needs a graphics card (a software one will do), about two minutes.
##   PG1 every piece is taken and none is drawn whole     PG2 at each view the two pictures are the same but for the bake's own rounding
##   godot --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tests/test_place_sand.gd [-- --fault] [--canyons]      --canyons: the Canyons' sand instead of the garden's. --fault bakes it half a metre aside: PG2 must fail. AO_OUT=dir keeps the pictures
extends SceneTree

const VIEWS := {"way_in": [[-9.0, -13.0, -7.4], [0.0, 3.0, -7.6]], "near": [[-9.0, -13.0, -8.4], [-7.6, -11.0, -9.4]], "start": [[-32.3, -52.1, -8.4], [-28.0, -38.0, -8.8]], "arrival": [[0.3, -3.6, -7.9], [0.0, 4.0, -8.4]], "bank": [[-14.0, -20.0, -7.6], [-6.0, -8.0, -9.4]]}
const MEAN := 0.12      # of 255: the bake itself makes .02 to .04, half a metre aside .23 to .83
const FAR_OFF := 0.02      # of the dots may differ by more than 8 of 255
var bad := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)

func _initialize() -> void: _go.call_deferred()

func _shot() -> Image:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw; return root.get_texture().get_image()

func _go() -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/profile.json")); var stamp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/scene.json")).sand
	var wr := WorldRoot.new(); root.add_child(wr); wr.hours = 15.1; wr.tide_on = false; var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); cam.current = true
	for i in 3: await process_frame
	wr.apply(1.0); root.use_debanding = false
	var lift := LagoonWaterField.SURFACE_Y; var p: Node3D; var sands := []; var views := VIEWS.duplicate(); var canyons := "--canyons" in OS.get_cmdline_user_args()
	var sheets := 0
	if canyons:      # its ground and its fine sheet, as the level lays them (blockout_level.gd), without walls and corals
		rec = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/canyons/profile.json")); p = Node3D.new(); root.add_child(p)
		BlockoutLevel.build(p, {"id": "canyons", "_dir": "res://sandboxes/canyons", "ground": rec.ground, "skins": rec.skins, "spawn": {"at": [0, 0, 0], "yaw": 0}}, lift); sands = p.find_children("*", "MeshInstance3D", true, false)
		var fine: Array = sands.filter(func(q): return q.name.begins_with("Sand_")); sheets = fine.size(); var w0: Array = rec.ways.cave[4] if fine.is_empty() else [0, 0, 0]; var ab: AABB = fine[0].global_transform * fine[0].get_aabb() if not fine.is_empty() else AABB(Vector3(w0[0], w0[2] + lift, -w0[1]) - Vector3(8, 1, 8), Vector3(16, 2, 16)); var c := ab.get_center();      # (no sheet since the new First Cave: its floor is the level's own ground, looked at where her way goes)
		views = {}; var hit := p.get_world_3d().direct_space_state; await physics_frame
		for w in [["mid", c, 1.2], ["rim", Vector3(ab.position.x + 3.0, c.y, c.z), 1.8], ["ground", Vector3(ab.end.x + 12.0, c.y, c.z), 2.5]]:
			var r := hit.intersect_ray(PhysicsRayQueryParameters3D.create(w[1] + Vector3.UP * 60.0, w[1] + Vector3.DOWN * 60.0)); if r.is_empty(): continue
			var f: Vector3 = r.position; views[w[0]] = [[f.x, -f.z, f.y - lift + w[2]], [f.x + 4.0, -f.z, f.y - lift - 0.4]]
		print("the canyons' sheet: ", ab, ", looked at from ", views.keys())
	else: p = ScenePlace.new(); root.add_child(p); p.lift = lift; p._ground(rec.ground.drawn, stamp); p._cheap_sand(); sands = p.sands
	var gs: GroundSplit = p.get_node("SandSplit"); gs.process_mode = Node.PROCESS_MODE_DISABLED; var st := gs.stats(); var had := {}
	for q in gs.pieces: had[q[3]] = 1
	var hidden := 0; for mi in sands: hidden += int(mi.material_override != null)
	_ok("PG1", hidden == 0 and gs.pieces.size() >= (sheets + 1 if canyons else 61) and st.whole == 0, "%d pieces: %s, %d meshes left whole" % [gs.pieces.size(), st, hidden])
	if "--fault" in OS.get_cmdline_user_args(): for m in had: var b: Vector4 = m.get_shader_parameter("sand_box"); m.set_shader_parameter("sand_box", b + Vector4(0.5, 0.0, 0.0, 0.0))
	for i in 10: await process_frame
	Engine.time_scale = 0.0; wr.cortao_fx.enabled = false; wr.caustics.frozen_time = 5.0      # the water's light stands still, so two pictures can be laid on each other
	for n: String in views:
		var at := Vector3(views[n][0][0], views[n][0][2] + lift, -views[n][0][1]); var to := Vector3(views[n][1][0], views[n][1][2] + lift, -views[n][1][1]); cam.look_at_from_position(at, to)
		for t: SandTiles in p.find_children("Tiles", "SandTiles", true, false): t._process(0.0)
		for i in 40: await process_frame      # (the bounced light and the sun's maps come round to the new place first)
		var im := []
		for old in [true, false]:
			GroundSplit.ON = not old
			for m: ShaderMaterial in had: m.set_shader_parameter("sand_on", 0.0 if old else 1.0)
			gs.same(); gs.pick(); im.append(await _shot())
		if OS.get_environment("AO_OUT") != "": im[1].save_png(OS.get_environment("AO_OUT").path_join("%s_new.png" % n)); im[0].save_png(OS.get_environment("AO_OUT").path_join("%s_old.png" % n))
		var sum := 0.0; var off := 0; var k := 0; var a: Image = im[0]; var b: Image = im[1]
		for y in range(0, a.get_height(), 2): for x in range(0, a.get_width(), 2):
			var c := a.get_pixel(x, y); var d := b.get_pixel(x, y); var e := maxf(absf(c.r - d.r), maxf(absf(c.g - d.g), absf(c.b - d.b))) * 255.0; sum += e; off += int(e > 8.0); k += 1
		_ok("PG2", sum / k < MEAN and off < FAR_OFF * k, "%s: %.2f of 255 apart on average, %.2f %% of the dots by more than 8" % [n, sum / k, 100.0 * off / k])
	print("PLACE_SAND %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))

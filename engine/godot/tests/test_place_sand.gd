## A place's sand with the bake and in its small programs (ScenePlace._cheap_sand, 28 Dec 2026) looks as it did without them: the calm garden's own sand, its lag and its paint, without the rest of the garden. Needs a graphics card (a software one will do), about two minutes.
##   PG1 every piece is taken and none is drawn whole     PG2 at each view the two pictures are the same but for the bake's own rounding
##   godot --path . --rendering-driver vulkan --windowed --resolution 640x360 --script res://tests/test_place_sand.gd [-- --fault]      --fault bakes it half a metre aside: PG2 must fail. AO_OUT=dir keeps the pictures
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
	var p := ScenePlace.new(); root.add_child(p); p.lift = LagoonWaterField.SURFACE_Y; p._ground(rec.ground.drawn, stamp); p._cheap_sand()
	var gs := p.sand_split; gs.process_mode = Node.PROCESS_MODE_DISABLED; var st := gs.stats(); var had := {}
	for q in gs.pieces: had[q[3]] = 1
	var hidden := 0; for mi in p.sands: hidden += int(mi.material_override != null)
	_ok("PG1", hidden == 0 and gs.pieces.size() > 60 and st.whole == 0, "%d pieces: %s, %d meshes left whole" % [gs.pieces.size(), st, hidden])
	if "--fault" in OS.get_cmdline_user_args(): for m in had: var b: Vector4 = m.get_shader_parameter("sand_box"); m.set_shader_parameter("sand_box", b + Vector4(0.5, 0.0, 0.0, 0.0))
	for i in 10: await process_frame
	Engine.time_scale = 0.0; wr.cortao_fx.enabled = false; wr.caustics.frozen_time = 5.0      # the water's light stands still, so two pictures can be laid on each other
	for n: String in VIEWS:
		var at := Vector3(VIEWS[n][0][0], VIEWS[n][0][2] + p.lift, -VIEWS[n][0][1]); var to := Vector3(VIEWS[n][1][0], VIEWS[n][1][2] + p.lift, -VIEWS[n][1][1]); cam.look_at_from_position(at, to)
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

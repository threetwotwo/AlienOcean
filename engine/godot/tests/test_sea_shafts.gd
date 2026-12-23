## The light shafts before the sea's underside (look/sea_under.gdshader) come from the half size picture the water already has (look/god_rays_post.glsl), not from
## twenty steps of their own for every pixel. Seen toward the sun from 1.3 m down, the clock standing still, no reef:
##   S1 they are the same shafts: on the surface from 2 to 20 degrees over the horizon the picture differs from the per pixel one by no more than a third of
##      what the shafts themselves do there (that picture against one without any), over patches of 32 pixels
##   S2 no fine level lines toward the horizon (the half size march's own pattern, when a pixel takes only the row whose path is nearest to its own:
##      .11 of 255 here, .7 behind an arch in tools/look_box.gd; now .06)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sea_shafts.gd [-- --fault]
##   --fault draws the surface without shafts: S1 must fail
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var n := 0; var bad := 0; var whole: Image; var none: Image

func _initialize() -> void:
	root.size = Vector2i(960, 540); root.use_taa = true
	wr = WorldRoot.new(); wr.floor_y = 0.0; root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	SunMap.set_level({"base": 1.0, "waves": 0.4, "wave_m": 2.7}, Transform3D.IDENTITY, self)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); pm.subdivide_width = 200; pm.subdivide_depth = 200; sand.mesh = pm
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	sand.material_override = m; root.add_child(sand)

func _luma(im: Image, y: int, x: int) -> float: var c := im.get_pixel(x, y); return 255.0 * (c.r + c.g + c.b) / 3.0

func _process(_d: float) -> bool:
	n += 1
	if n == 2: cam.position.y = wr.water.level - 1.3; wr.apply(cam.position.y)
	if n == 4:
		var s: Vector3 = wr._sun_w
		cam.look_at_from_position(Vector3(0, wr.water.level - 1.3, 0), Vector3(0, wr.water.level - 1.3 + 0.8, 0) + Vector3(s.x, 0, s.z).normalized() * 10.0, Vector3.UP); wr.apply(cam.global_position.y)
	if n == 30: Engine.time_scale = 0.0
	if n == 31: RenderingServer.global_shader_parameter_set("sea_prof", 16384)
	if n == 72: whole = root.get_texture().get_image(); RenderingServer.global_shader_parameter_set("sea_prof", 2048)
	if n == 112: none = root.get_texture().get_image(); RenderingServer.global_shader_parameter_set("sea_prof", 2048 if "--fault" in OS.get_cmdline_user_args() else 0)
	if n < 152: return false
	var im := root.get_texture().get_image(); var out := OS.get_environment("OUT")
	if out != "": im.save_png(out.path_join("shafts_half.png")); whole.save_png(out.path_join("shafts_full.png")); none.save_png(out.path_join("shafts_none.png"))
	var top := int(cam.unproject_position(cam.position + _up(20.0)).y); var low := int(cam.unproject_position(cam.position + _up(2.0)).y)
	var got := _apart(im, whole, top, low); var size := _apart(whole, none, top, low)
	_say("S1", "the same shafts as per pixel: %.2f apart, at most a third of their own %.2f (of 255, at least .5)" % [got, size], size >= 0.5 and got <= size / 3.0)
	var a := _lines(im, none, low); _say("S2", "no level lines toward the horizon: %.3f of 0.085 (per pixel %.3f)" % [a, _lines(whole, none, low)], a <= 0.085)
	print("== SEA SHAFTS: ", "ALL GREEN" if bad == 0 else "%d FAILURES" % bad); quit(bad); return true

## how far two pictures are apart: the root mean square over patches of 32 pixels between two rows
func _apart(p: Image, q: Image, top: int, low: int) -> float:
	var s := 0.0; var k := 0
	for by in range(top, low - 31, 32):
		for bx in range(0, 960, 32):
			var d := 0.0
			for y in range(by, by + 32, 2):
				for x in range(bx, bx + 32, 2): d += _luma(p, y, x) - _luma(q, y, x)
			s += (d / 256.0) ** 2; k += 1
	return sqrt(s / maxi(k, 1))
func _up(deg: float) -> Vector3: var f := -cam.global_basis.z; f.y = 0.0; f = f.normalized() * cos(deg_to_rad(deg)); f.y = sin(deg_to_rad(deg)); return f * 10.0
## the shafts' own light in the 40 rows over the horizon (a row's mean, less the picture without shafts), against its own running mean of five
func _lines(im: Image, none: Image, low: int) -> float:
	var r := PackedFloat32Array()
	for y in range(low - 30, low + 14):
		var s := 0.0
		for x in range(0, 960, 3): s += _luma(im, y, x) - _luma(none, y, x)
		r.append(s / 320.0)
	var q := 0.0; var c := 0
	for i in range(2, r.size() - 2): var d := r[i] - (r[i - 2] + r[i - 1] + r[i] + r[i + 1] + r[i + 2]) / 5.0; q += d * d; c += 1
	return sqrt(q / c)
func _say(id: String, what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

## The haze has five programs (adapters/godot/haze_program.gd): the whole one, one for an eye well under the waves, one for that over the deep's own water, that in a place without a light grid, and that with the ship's ball.
##   HP1 the shortest that will do is drawn: near the surface and in the air the whole one, in the garden's depth the shortest, further down a longer one, and in a place with its own light grid the one that reads it
##   HP2 each draws what the whole one draws, and so do the sea's two from below that wear the same (SeaSurface._wear), looked up at from every other eye: the same still picture with both, at noon, golden hour and in the moon's night, no channel off by more than 1 of 255
##   HP3 all were built while the place loaded: none is asked of the driver when the program changes, however often, and none for an eye that draws with motion (the game's own)
##   HP4 the ship's ball before the eye, or before Atlas's while his picture is drawn, brings the one that bends what lies behind it, the same picture as by the whole one; behind her, or with her in it, it does not
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_haze_programs.gd [-- --fault short | cold | ball]
##   --fault short: the shortest at every depth: HP2 must fail. cold: none built ahead: HP3 must fail. ball: the ball never told: HP4 must fail
extends SceneTree
const AT := [[-4.0, 0], [0.4, 0], [5.0, 3], [26.0, 1], [5.0, 3], [5.0, 2], [2.5, 3]]      # m under the still level, the program wanted; the last one with a grid
var HOURS: Array = Array(OS.get_environment("HOURS").split_floats(",")) if OS.get_environment("HOURS") != "" else [12.0, 17.6, 0.5]      # HOURS=17.6 = that one alone
var wr: WorldRoot; var cam: Camera3D; var n := 0; var shots := []; var i := 0; var h := 0; var step := 0; var built := 0; var before := 0; var fault := ""
var bad := []; var off := []; var worst := 0; var whole: Image

func _initialize() -> void:
	root.size = Vector2i(320, 180); SeaMirror.ON = true; var a := OS.get_cmdline_user_args(); fault = a[1] if a.size() > 1 else ""
	if fault == "cold": HazeProgram.WARM = false
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); cam.fov = 70.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	for k in 14:      # things from near to far, bright and dark, over a floor that ends
		var m := MeshInstance3D.new(); m.mesh = BoxMesh.new() if k % 2 else SphereMesh.new(); m.position = Vector3(sin(k * 2.1) * (1.5 + k), -12.0 + 1.5 * (k % 3) - (16.0 if k > 9 else 0.0), -2.0 - 2.5 * k); m.scale = Vector3.ONE * (1.0 + 0.2 * k); root.add_child(m)
		var s := StandardMaterial3D.new(); s.albedo_color = Color.from_hsv(k * 0.13, 0.6, 0.3 + 0.05 * k); m.material_override = s

func _hold(which: int) -> void:      # that program and no other
	HazeProgram.held = which
func _free() -> void: HazeProgram.held = -1
func _grid(on: bool) -> void:      # a place's own light, dim to one side
	if on == PlaceLight.on: return
	if not on: wr.place_light = null; return
	var n: Array[int] = [24, 6, 24]; var g := Resource.new(); var side := PackedByteArray(); var glow := PackedByteArray(); side.resize(n[0] * n[1] * n[2] * 6 * 8); glow.resize(n[0] * n[1] * n[2] * 8)
	for k in n[0] * n[1] * n[2] * 6:
		var v: float = 0.15 + 0.8 * float(k % n[0]) / n[0]
		for c in 4: side.encode_half(k * 8 + c * 2, v if c < 3 else 1.0); if k < n[0] * n[1] * n[2]: glow.encode_half(k * 8 + c * 2, v * (1.0 - 0.1 * c) if c < 3 else 1.0)
	g.set_meta("n", n); g.set_meta("org", [-24.0, wr.water.level - 16.0, -40.0]); g.set_meta("sand_nits", [100.0, 100.0, 100.0]); g.set_meta("across", 2.0); g.set_meta("up", 3.0); g.set_meta("facings", side); g.set_meta("glow", glow)
	var p := PlaceLight.new(); p.grid = g; p.deep = 0.3; wr.place_light = p
func _count(fine := true) -> int:      # fine: with those Godot builds behind the picture's back
	var c := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW] + ([RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION] if fine else []): c += RenderingServer.get_rendering_info(k)
	return c

func _process(_d: float) -> bool:
	n += 1; if n == 1: root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(320, 180)
	FirstPicture.want = 1      # the game's own eye draws with motion (HP3); this window only at the end
	if n == 1: for k in 14: FirstPicture.rest(self)      # as a place does while it loads: pictures nobody sees, drawn before the eye's own first one
	if n < 12:
		cam.position = Vector3(0, wr.water.level - 5.0, 0)
		if n == 2: WorldRoot.light_neutral_z = 17.0; wr.apply(cam.position.y)      # the garden's own
		if n == 11: Engine.time_scale = 0.0
		return false
	if h < HOURS.size(): return _swim()
	return _ball() if i < BALLS.size() else _moving()

func _swim() -> bool:
	var y: float = wr.water.level - AT[i][0]; step += 1
	if step == 1: _grid(AT[i][1] == HazeProgram.SHALLOW); _hold(HazeProgram.WHOLE); wr.hours = HOURS[h]; cam.position = Vector3(0, y, 0); cam.rotation_degrees = Vector3(-6.0 if i % 2 else 22.0, 0, 0); wr.apply(y)
	if step == 5:
		whole = root.get_texture().get_image(); before = _count()
		if fault == "short": _hold(HazeProgram.OPEN)
		else: _free()
	if step == 8:
		built += _count() - before
		if wr.haze.now != AT[i][1] and h == 0: bad.append("%s m: %d" % [AT[i][0], wr.haze.now])
		var one := root.get_texture().get_image().get_data(); var two := whole.get_data(); var most := 0; var many := 0
		for b in one.size(): var e := absi(one[b] - two[b]); most = maxi(most, e); many += int(e > 1)
		worst = maxi(worst, most); if many > 0: off.append("%s h %s m: %d by up to %d" % [HOURS[h], AT[i][0], many, most])
		if OS.get_environment("SHOT") != "": whole.save_png("%s/haze_%d_%d.png" % [OS.get_environment("SHOT"), h, i])
		step = 0; i += 1
		if i == AT.size():
			i = 0; h += 1
			if h == HOURS.size(): _free(); _grid(false); cam.position = Vector3(0, wr.water.level - 5.0, 0)
	return false

const BALLS := [[Vector3(0, -2.5, -5.4), 4], [Vector3(0, 0, 12), 3], [Vector3.ZERO, 3], [Vector3(0.4, -1.5, -3), 4], [Vector3(0, 0, 12), 4]]      # from the eye; the last one stands before Atlas's
var wrong := []; var seen := []; var said := []
func _ball() -> bool:
	step += 1; var p: Vector3 = BALLS[i][0]; cam.rotation_degrees = Vector3(-25, 0, 0)      # (down to where the things stand)
	if step == 1 and fault != "ball": var c := cam.position + p; HazeProgram.ball = Vector4(c.x, c.y, c.z, 1.6); RenderingServer.global_shader_parameter_set("ship_lens", HazeProgram.ball); RenderingServer.global_shader_parameter_set("ship_lens_way", Vector4(0.8, 0.6, 0.12, 0.004))
	if step == 1 and i == BALLS.size() - 1: var his := Camera3D.new(); root.add_child(his); his.position = cam.position; his.rotation.y = PI; AtlasLens.looks = his
	if step < 4: return false
	if step == 4 and wr.haze.now != BALLS[i][1]: wrong.append("%s: %d" % [p, wr.haze.now])
	if wr.haze.now == HazeProgram.BALL or step > 4:      # by the short program, by the whole one, and with no ball at all: it must have bent something
		if step == 4: seen = [root.get_texture().get_image().get_data()]; HazeProgram.held = HazeProgram.WHOLE; return false
		if step == 8: seen.append(root.get_texture().get_image().get_data()); RenderingServer.global_shader_parameter_set("ship_lens", Vector4.ZERO)
		if step < 12: return false
		seen.append(root.get_texture().get_image().get_data()); _free(); var most := 0; var bent := 0
		for b in seen[0].size(): most = maxi(most, absi(seen[0][b] - seen[1][b])); bent += int(absi(seen[1][b] - seen[2][b]) > 2)      # (time stands still: without a ball not one value differs. At 8 the count hung on how strong the light is: softer rays took it from over 500 to 288)
		if most > 1 or p.z < 0.0 and bent < 500: wrong.append("%s: the two differ by up to %d, %d values bent" % [p, most, bent])
		said.append("%d" % bent)
	step = 0; i += 1
	if i < BALLS.size(): return false
	AtlasLens.looks = null; HazeProgram.ball = Vector4.ZERO; RenderingServer.global_shader_parameter_set("ship_lens", Vector4.ZERO); return false

func _moving() -> bool:      # each once more, now with motion
	step += 1
	if step == 1: root.use_taa = true; HazeProgram.held = HazeProgram.OPEN
	if step == 4: before = _count(false)
	if step >= 4 and step < 14 and step % 2 == 0: HazeProgram.held = (step - 4) / 2
	if step < 15: return false
	built += _count(false) - before; _free()
	print("PASS" if bad.is_empty() else "FAIL", " HP1 the shortest program that will do, at %d of %d depths %s" % [AT.size() - bad.size(), AT.size(), ", ".join(bad)])
	print("PASS" if off.is_empty() else "FAIL", " HP2 the same picture at %d eyes (most %d of 255) %s" % [AT.size() * HOURS.size(), worst, "; ".join(off)])
	print("PASS" if built == 0 else "FAIL", " HP3 %d programs built in the middle of the swim" % built)
	print("PASS" if wrong.is_empty() else "FAIL", " HP4 the ship's ball before an eye, values bent by it: %s %s" % [", ".join(said), "; ".join(wrong)])
	quit(0 if bad.is_empty() and off.is_empty() and built == 0 and wrong.is_empty() else 1); return true

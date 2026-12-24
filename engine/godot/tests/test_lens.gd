## The film camera's lens (look/film_lens_post.glsl, adapters/godot/film_lens_effect.gd, WorldRoot.LENS_MM).
##   L1 its soft disc never reaches past the picture's edge: a bright wall along the right edge leaves the left edge as it is without the wall
##   L2 a blurred board before the sea overhead has a soft outline on both sides: it spills onto the sea and the sea into it (cut with a knife until 24 Dec)
##   L4 what stands in focus stays sharp: a board of fine grain whose disc is a third of a pixel keeps nine tenths of its contrast (.48 until 24 Dec: the pixel itself
##      was counted once beside 64 looks at its neighbours)
##   L3 with the lens closed, as in play, the pass does not run
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_lens.gd [-- --fault]
##   --fault: looks past the edge come round from the other side, as until 23 Dec (L1 must fail), nearer things never spill (L2 must fail), and the pixel itself counts once and a look by its own distance (L4 must fail)
extends SceneTree
const LIMIT := 2.0            # of 255
const EDGE := 4               # columns
var wr: WorldRoot; var cam: Camera3D; var wall: MeshInstance3D; var back: MeshInstance3D; var n := 0; var without: Image; var ok := true; var grain_open := 0.0

func _say(good: bool, text: String) -> void:
	ok = ok and good; print("PASS " if good else "FAIL ", text)

func _fault(fx: FilmLensEffect) -> void:
	var code := FileAccess.get_file_as_string("res://look/film_lens_post.glsl")
	for f in [["ivec2 q = ivec2(floor(vec2(p) + 0.5 + vec2(cos(a), sin(a)) * d));", "ivec2 q = (ivec2(floor(vec2(p) + 0.5 + vec2(cos(a), sin(a)) * d)) + sz) % sz;"],
			["if (zq > z) rq = min(rq, r);", "if (zq > z) rq = min(rq, r); if (zq < z - 1.0) continue;"],
			["float mine = max(float(LOOKS) / (3.14159 * reach * reach), 1.0);", "float mine = 1.0;"],
			["w = smoothstep(dq - 0.5, dq + 0.5, rq);", "w = smoothstep(d - 0.5, d + 0.5, rq);"]]:
		if not code.contains(f[0]): _say(false, "the fault could not be planted")
		code = code.replace(f[0], f[1])
	RenderingServer.call_on_render_thread(func(): fx.shader = fx._compile(code); fx.pipeline = fx.rd.compute_pipeline_create(fx.shader))

func _initialize() -> void:
	root.size = Vector2i(960, 540); WorldRoot.LENS_MM = 12.0; WorldRoot.LENS_FOCUS_M = 0.4
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 45.0; wr.attach_camera(cam); root.add_child(wr.make_surface()); cam.position = Vector3(0, wr.water.level - 2.0, 0)
	back = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(20, 12); back.mesh = q; back.position = Vector3(0, 0, -3); cam.add_child(back)
	var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.3, 0.3, 0.3); back.material_override = grey
	wall = MeshInstance3D.new(); var b := QuadMesh.new(); b.size = Vector2(1, 6); wall.mesh = b; cam.add_child(wall)
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.9, 0.1, 0); red.emission_enabled = true; red.emission = Color(1, 0.1, 0); red.emission_energy_multiplier = 20000.0; wall.material_override = red
	wall.visible = false

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(cam.position.y)
		if "--fault" in OS.get_cmdline_user_args(): _fault(wr.lens_fx)
	if n == 60:
		without = root.get_texture().get_image(); wall.visible = true
		wall.position = cam.to_local(cam.project_position(Vector2(root.size.x - 24.0, root.size.y / 2.0), 2.5)) + Vector3(0.5, 0, 0)   # its left side 24 pixels inside the right edge
	if n == 100:
		_edges()
		# up at the sea overhead, a black board in its left half
		back.visible = false; cam.rotation = Vector3(0.5, 0, 0); wall.position = Vector3(-0.5, 0, -1.2)
		var black := StandardMaterial3D.new(); black.albedo_color = Color.BLACK; black.metallic_specular = 0.0; wall.material_override = black
	if n == 150:
		_outline()
		# a board of fine grain, one speck a pixel, nearly in focus: its disc is a third of a pixel. Then the same with the lens closed
		var im := Image.create(256, 256, false, Image.FORMAT_L8); var dice := RandomNumberGenerator.new(); dice.seed = 7
		for y in 256: for x in 256: im.set_pixel(x, y, Color.from_hsv(0, 0, 0.35 + 0.3 * dice.randf()))
		var open_px := 0.012 * root.size.y / (2.0 * tan(deg_to_rad(22.5))); var z := 1.0 / (1.0 / 0.4 - 0.6 / open_px)
		var grain := StandardMaterial3D.new(); grain.albedo_texture = ImageTexture.create_from_image(im); grain.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; grain.metallic_specular = 0.0
		var side := z * 2.0 * tan(deg_to_rad(22.5)) * 256.0 / root.size.y; var board := QuadMesh.new(); board.size = Vector2(side, side)
		wall.mesh = board; wall.material_override = grain; wall.position = Vector3(0, 0, -z)
	if n == 170: grain_open = _grain("lens_grain"); WorldRoot.LENS_MM = 0.0; wr.apply(cam.position.y)
	if n < 190: return false
	var left := grain_open / maxf(_grain("lens_grain_closed"), 1e-4)
	_say(left > 0.9 and left < 1.1, "L4 fine grain in focus keeps %.2f of its contrast (over .9)" % left)
	WorldRoot.LENS_MM = 0.0; wr.apply(cam.position.y)
	_say(not wr.lens_fx.enabled, "L3 with the lens closed its pass does not run"); quit(0 if ok else 1); return true

func _grain(called: String) -> float:
	var im := _picture(called); var m := 0.0; var q := 0.0; var k := 0; var c := im.get_size() / 2
	for y in range(c.y - 60, c.y + 60): for x in range(c.x - 60, c.x + 60): var v := im.get_pixel(x, y).srgb_to_linear().get_luminance(); m += v; q += v * v; k += 1
	return sqrt(maxf(q / k - m * m / k / k, 0.0)) / maxf(m / k, 1e-4)

func _picture(called: String) -> Image:
	var im := root.get_texture().get_image()
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/" + called + ".png")
	return im

func _edges() -> void:
	var im := _picture("lens"); var w := im.get_width(); var worst := 0.0; var right := 0.0
	for x in EDGE:
		var s := 0.0; var t := 0.0
		for y in im.get_height():
			var a := im.get_pixel(x, y); var c := without.get_pixel(x, y); s += absf(a.r - c.r) + absf(a.g - c.g) + absf(a.b - c.b)
			var e := im.get_pixel(w - 1 - x, y); var f := without.get_pixel(w - 1 - x, y); t += absf(e.r - f.r) + absf(e.g - f.g) + absf(e.b - f.b)
		worst = maxf(worst, s / im.get_height() * 255.0); right = maxf(right, t / im.get_height() * 255.0)
	_say(worst <= LIMIT and right > 30.0, "L1 a wall at the right edge changes the left edge by %.2f of 255 (limit %.0f), the right edge by %.0f (it must be seen: over 30)" % [worst, LIMIT, right])

func _outline() -> void:
	## the board's outline stands at the middle column; how dark a column is, 0 = the sea, 1 = the board
	var im := _picture("lens_sea"); var mid := im.get_width() / 2
	var disc := 0.012 * absf(1.0 / 0.4 - 1.0 / 1.2) / (2.0 * tan(deg_to_rad(22.5))) * im.get_height()
	var light := func(x: int) -> float:
		var s := 0.0
		for y in range(im.get_height() / 3, im.get_height() * 2 / 3): s += im.get_pixel(x, y).srgb_to_linear().get_luminance()
		return s
	var sea: float = light.call(mid + int(disc) + 12); var board: float = light.call(mid - int(disc) - 12)
	var dark := func(x: int) -> float: return (sea - light.call(x)) / maxf(sea - board, 1e-3)
	var outside: float = dark.call(mid + int(disc * 0.2)); var inside: float = dark.call(mid - int(disc * 0.2) - 1)
	_say(outside > 0.08 and outside < 0.5 and inside < 0.95 and inside > 0.5, "L2 a fifth of the board's disc (%.0f pixels) outside its outline the sea is darkened by %.0f %%, as far inside the board is still %.0f %% dark (8 to 50, 50 to 95; a knife: 0 and 100)" % [disc, outside * 100.0, inside * 100.0])

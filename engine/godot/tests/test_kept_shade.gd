## The kept sun shade 0.1.0 (speed thread, 28 Dec 2026; adapters/godot/kept_shade.gd): what stands still throws its shadow from pictures drawn once. Boxes, a bridge and balls on a slab under water.
##   KS1 the same shade as Godot's own shadow map gives, from two eyes (shadow edges may fall a texel apart): mean difference under 2 of 255, under 1.5 % of the picture over 40
##   KS2 while she stands still nothing is drawn, and Godot's shadow map is off
##   KS3 she swims 5 m/s at 30 pictures a second: no picture draws more than WORKERS tiles, the finest ring never ends nearer than 1 m from her, the next one never nearer than 6 m
##   KS4 a stone that is moved takes its shadow along within 2 seconds, and only the tiles it touches are drawn again
##   KS7 a stone that comes later throws its shade as well, one that goes takes it away
##   KS10 the sea's mirror over her head: its own sun throws no shadow of its own while the shade is kept, and the picture of the surface stays the same
##   KS9 a round stone's lit side does not speckle itself with shade
##   KS8 a fish close to the eye (MoverShade.OWN_CAST) throws its shade where it is now, not where it was
##   KS5 the sun turns: until the new shade is ready Godot's own serves, afterwards the kept one again, and it is the new one
##   KS6 the switch: off = Godot's shadow map, and what the materials are told is "nothing kept"
## --fault still: moved stones are not noticed (KS4 must fail); --fault turn: the sun's turn is not noticed (KS5 must fail); --fault deep: depths off by 30 cm (KS1 must fail)
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_kept_shade.gd [-- --fault still] [--out <folder>]
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var ks: KeptShade; var bad := 0; var fault := ""; var out := ""; var y := 0.0
func _ok(id: String, yes: bool, what: String) -> void: print("PASS " if yes else "FAIL ", id, " ", what); bad += int(not yes)
func _init() -> void: _go.call_deferred()

func _frames(n: int) -> void:
	for i in n: await process_frame
func _ready_now(most := 300) -> int:
	var k := 0
	while k < most and (not ks.on or not ks._next().is_empty()): await process_frame; k += 1
	return k
func _shot(name_ := "") -> Image:
	await _frames(3); await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	if out != "" and name_ != "": im.save_png(out.path_join(name_ + ".png"))
	return im
func _apart(a: Image, b: Image) -> Vector2:      # mean difference, share of the picture over 40
	var p := a.get_data(); var q := b.get_data(); var s := 0; var over := 0
	for i in range(0, p.size(), 3): var d := maxi(absi(p[i] - q[i]), maxi(absi(p[i + 1] - q[i + 1]), absi(p[i + 2] - q[i + 2]))); s += d; over += int(d > 40)
	return Vector2(3.0 * s / p.size(), 300.0 * over / p.size())
func _rough(a: Image, b: Image) -> float:      # how much more the brightness jumps from one pixel to the next, on the ball in front of the first eye
	var s := [0.0, 0.0]
	for y_ in range(130, 146): for x in range(108, 140): for k in 2: var im: Image = [a, b][k]; s[k] += absf(im.get_pixel(x, y_).g - im.get_pixel(x + 1, y_).g)
	return (s[0] - s[1]) * 255.0 / 512.0
func _stone(size: Vector3, at: Vector3, place: Node3D, mat: Material, round_ := false) -> MeshInstance3D:
	var m := MeshInstance3D.new(); if round_: var s := SphereMesh.new(); s.radius = size.x * 0.5; s.height = size.x; m.mesh = s
	else: var b := BoxMesh.new(); b.size = size; m.mesh = b
	m.material_override = mat; m.position = at; place.add_child(m); return m
func _godot() -> void: KeptShade.ON = false; await _frames(4)

func _go() -> void:
	var a := OS.get_cmdline_user_args(); if "--fault" in a: fault = a[a.find("--fault") + 1]
	if "--out" in a: out = a[a.find("--out") + 1]; DirAccess.make_dir_recursive_absolute(out)
	KeptShade.ON = false; root.size = Vector2i(320, 200); root.use_debanding = false
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 14.0; wr.tide_on = false; wr.god_rays = false; wr.env.sdfgi_enabled = false; wr.env.ssil_enabled = false; wr.set_ao("off"); ks = wr.kept_shade
	cam = Camera3D.new(); cam.fov = 70.0; root.add_child(cam); wr.attach_camera(cam); y = wr.water.level - 7.0; Engine.time_scale = 0.0
	var place := Node3D.new(); root.add_child(place); var mat := ShaderMaterial.new(); mat.shader = load("res://look/rock_surface.gdshader")
	_stone(Vector3(80, 0.4, 80), Vector3(0, y - 0.2, 0), place, mat)
	for i in 9: _stone(Vector3(0.7, 0.5 + 0.2 * i, 0.7), Vector3(-8.0 + 2.1 * i, y + 0.25 + 0.1 * i, -4.0 - 1.1 * (i % 4)), place, mat)
	for i in 6: _stone(Vector3.ONE * (0.3 + 0.1 * i), Vector3(-3.0 + 1.3 * i, y + 0.2, -2.4), place, mat, true)
	_stone(Vector3(5, 0.3, 1.0), Vector3(1.0, y + 2.6, -5.5), place, mat); var stone := _stone(Vector3(0.8, 1.6, 0.8), Vector3(-1.0, y + 0.8, -3.4), place, mat)
	KeptShade.take(place); wr.apply(y + 1.5)
	# KS1, KS2
	var speck := 0.0
	var eyes := [[Vector3(0, y + 1.6, 0.5), Vector3(0, y + 0.3, -4)], [Vector3(5.5, y + 3.0, -1.0), Vector3(-1, y, -5)]]; var worst := Vector2.ZERO
	for k in eyes.size():
		cam.look_at_from_position(eyes[k][0], eyes[k][1]); await _godot(); await _frames(8); var was := await _shot("ks1_%d_godot" % k)
		KeptShade.ON = true; await _frames(2); await _ready_now()
		if fault == "deep": ks.set_process(false); ks.now[0].w -= 0.3; RenderingServer.global_shader_parameter_set("kept_u", ks.now[0])
		var now := await _shot("ks1_%d_kept" % k); if k == 0: speck = _rough(now, was)
		worst = worst.max(_apart(was, now)); ks.set_process(true)
	_ok("KS1", worst.x < 2.0 and worst.y < 1.5, "beside Godot's shadow map: mean %.2f of 255, %.2f %% of the picture over 40" % [worst.x, worst.y])
	_ok("KS9", speck < 1.5, "the lit side of a ball does not shade itself: %.2f of 255 rougher than with Godot's map" % speck)
	var d0 := ks.drawn; await _frames(10); _ok("KS2", ks.drawn == d0 and ks.on and not wr.light.shadow_enabled, "%d tiles in 10 pictures at rest, Godot's map %s" % [ks.drawn - d0, wr.light.shadow_enabled])
	# KS3
	var most := 0; var near := [1e9, 1e9]; var p: Vector3 = eyes[0][0]; var gone := 0; cam.look_at_from_position(p, p + Vector3(0.8, -0.2, -0.6)); await _frames(2); await _ready_now()
	for i in 60:
		p += Vector3(0.8, 0.0, -0.6) * 5.0 / 30.0; cam.look_at_from_position(p, p + Vector3(0.8, -0.2, -0.6)); var was := ks.drawn; await process_frame; most = maxi(most, ks.drawn - was); gone += ks.drawn - was
		for r in 2: var b := ks.box(r); var e := Vector2(p.dot(ks.u), p.dot(ks.v)); near[r] = minf(near[r], minf(minf(e.x - b.x, b.z - e.x), minf(e.y - b.y, b.w - e.y)))
	_ok("KS3", most <= KeptShade.WORKERS and near[0] > 1.0 and near[1] > 6.0 and ks.on, "10 m in 60 pictures: %d tiles, at most %d in one, the finest ring reached %.2f m at the least, the next %.2f" % [gone, most, near[0], near[1]])
	# KS4
	cam.look_at_from_position(eyes[0][0], eyes[0][1]); await _frames(2); await _ready_now(); if fault == "still": ks._things.clear()
	d0 = ks.drawn; stone.position += Vector3(2.2, 0.0, 0.9); await _frames(60); var tiles := ks.drawn - d0; var now := await _shot("ks4_kept"); await _godot(); var was := await _shot("ks4_godot"); var dif := _apart(was, now)
	_ok("KS4", dif.x < 2.0 and dif.y < 1.5 and tiles > 0 and tiles < 120, "a stone moved 2.4 m: %d tiles drawn again, mean %.2f, %.2f %% over 40" % [tiles, dif.x, dif.y])
	# KS7
	KeptShade.ON = true; await _frames(2); await _ready_now(); stone.free(); _stone(Vector3(1.2, 0.8, 0.6), Vector3(-1.6, y + 0.7, -2.6), place, mat); await _frames(40); now = await _shot("ks7_kept"); await _godot(); was = await _shot("ks7_godot"); dif = _apart(was, now)
	_ok("KS7", dif.x < 2.0 and dif.y < 1.5, "one stone gone, one come: mean %.2f, %.2f %% over 40" % [dif.x, dif.y])
	# KS8
	var fish := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var ball := SphereMesh.new(); ball.radius = 0.2; ball.height = 0.4; mm.mesh = ball; mm.instance_count = 2; fish.multimesh = mm; fish.material_override = mat
	for i in 2: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.4 * i, y + 0.5, -1.6)))
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; fish.custom_aabb = AABB(Vector3.ONE * -1e3, Vector3.ONE * 2e3); fish.set_meta(MoverShade.OWN_CAST, true); fish.add_to_group(MoverShade.OWN_CAST); place.add_child(fish)
	var none := await _shot(); KeptShade.ON = true; await _frames(12); await _ready_now(); for i in 2: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-0.6 + 0.5 * i, y + 0.4, -1.9)))
	now = await _shot("ks8_kept"); await _godot(); was = await _shot("ks8_godot"); dif = _apart(was, now); var seen := _apart(none, was)
	_ok("KS8", dif.x < 2.0 and dif.y < 0.45 and seen.y > 0.4, "two fish: mean %.2f, %.2f %% over 40 (their shade itself: %.2f %%)" % [dif.x, dif.y, seen.y]); fish.queue_free()
	# KS5
	KeptShade.ON = true; await _frames(2); await _ready_now(); if fault == "turn": ks.set_process(false)
	wr.hours = 16.0; wr.apply(cam.position.y); await _frames(2); var between := wr.light.shadow_enabled; var k := await _ready_now(); now = await _shot("ks5_kept"); ks.set_process(true); await _godot(); was = await _shot("ks5_godot"); dif = _apart(was, now)
	_ok("KS5", between and k > 0 and dif.x < 2.0 and dif.y < 1.5, "another hour: Godot's map in between %s, ready after %d pictures, mean %.2f, %.2f %% over 40" % [between, k, dif.x, dif.y])
	_ok("KS6", wr.light.shadow_enabled and not ks.on, "switched off: Godot's map %s, kept %s" % [wr.light.shadow_enabled, ks.on])
	# KS10
	root.add_child(wr.make_surface()); cam.look_at_from_position(Vector3(0, y + 5.6, 1.5), Vector3(0, y + 7.6, -4)); await _godot(); await _frames(12); var before := await _shot()
	for i in 40:      # (the water's own light takes a while to settle under a new surface)
		await _frames(10); var next := await _shot(); var d := _apart(before, next).x; before = next; if d < 0.05: break
	var up := await _shot("ks10_godot"); var own: DirectionalLight3D = root.find_children("MirrorSun", "DirectionalLight3D", true, false)[0]; var had := own.shadow_enabled
	KeptShade.ON = true; await _frames(2); await _ready_now(); await _frames(4); var mk := await _shot("ks10_kept"); var md := _apart(up, mk)
	_ok("KS10", had and not own.shadow_enabled and (own.get_parent() as SeaMirror).shown and md.x < 2.0 and md.y < 1.5, "the mirror's own shadow %s, then %s; mean %.2f, %.2f %% over 40" % [had, own.shadow_enabled, md.x, md.y])
	print("KEPT_SHADE ", "ok" if bad == 0 else "FAILED"); quit(bad)

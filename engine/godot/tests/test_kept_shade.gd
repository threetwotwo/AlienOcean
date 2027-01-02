## The kept sun shade 0.1.0 (speed thread, 28 Dec 2026; adapters/godot/kept_shade.gd): what stands still throws its shadow from pictures drawn once. Boxes, a bridge and balls on a slab under water.
##   KS1 the same shade as Godot's own shadow map gives, from two eyes (shadow edges may fall a texel apart): mean difference under 2 of 255, under 1.5 % of the picture over 40
##   KS2 while she stands still nothing is drawn, and Godot's shadow map is off
##   KS3 she swims 5 m/s at 30 pictures a second: no picture draws more than WORKERS tiles, the finest ring never ends nearer than 1 m from her, the next one never nearer than 6 m
##   KS4 a stone that is moved takes its shadow along within 2 seconds, and only the tiles it touches are drawn again
##   KS7 a stone that comes later throws its shade as well, one that goes takes it away
##   KS10 the sea's mirror over her head: its own sun throws no shadow of its own while the shade is kept, and the picture of the surface stays the same
##   KS9 a round stone's lit side does not speckle itself with shade
##   KS8 a fish close to the eye (MoverShade.OWN_CAST) throws its shade where it is now, not where it was
##   KS11 a small fish close to the eye (balls of 8 and 3 cm, 12 cm over the sand) throws a shade of the size the sun gives it, with an edge that is round, not a staircase
##   KS12 the school hands its small fish to that picture as far off as they matter (thirty lengths), whatever the screen's size (29 Dec: clownfish at .9 m had none)
##   KS5 the sun turns: until the new shade is ready Godot's own serves, afterwards the kept one again, and it is the new one
##   KS6 the switch: off = Godot's shadow map, and what the materials are told is "nothing kept"
##   KS13 the game goes on while nothing is drawn (its window behind another one) and she swims on: no tile is taken for ready that was never drawn
##   KS14 what throws and was never named to it (29 Dec: the lagoon's reef) keeps Godot's map serving; once named, its shade is kept too
##   KS15 when it is gone again, the kept shade serves again
##   KS16 a bed of small corals (CoralForest: its node stands far from its corals, and its program has a swaying part it does not use) throws as Godot's map has it, and counts as standing still
##   KS17 what is drawn while a place loads (KeptShade.at_once) is there: every tile that counts as ready was written, round the point she will look from. (Until 29 Dec 2026 none was: 0 in the picture = something stands right at the sun = full shade)
##   KS18 a bed of small corals that is taken away takes its shade with it (29 Dec 2026: it stayed, and KS8 and KS5 failed after it)
## --fault load: the tiles of at_once are asked for and never drawn, as until 29 Dec 2026 (KS17 must fail); --fault bed: the bed is not known for one, its batches are asked as any node (KS16 must fail); --fault still: moved stones are not noticed (KS4 must fail); --fault turn: the sun's turn is not noticed (KS5 must fail); --fault deep: depths off by 30 cm (KS1 must fail); --fault coarse: without the fine picture for close fish (KS11 must fail); --fault hidden: tiles are asked for while nothing is drawn (KS13 must fail); --fault stranger: it does not ask for them (KS14 must fail)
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
# KS11: looked at from right above, so a pixel is the same length everywhere on the sand
func _small(place: Node3D, mat: Material) -> void:
	KeptShade.CLOSE_ON = fault != "coarse"; var fish := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; mm.mesh = ball; mm.instance_count = 1
	fish.multimesh = mm; fish.material_override = mat; fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; fish.custom_aabb = AABB(Vector3.ONE * -1e3, Vector3.ONE * 2e3); fish.add_to_group(MoverShade.OWN_CAST); place.add_child(fish)
	var said := []; var good := true; cam.near = 0.02; var bright := wr.env.tonemap_exposure; wr.env.tonemap_exposure = bright * 0.12      # (white sand clips: a shade's half-lit edge then counts as lit)
	var high := 0.2; var mm_px := 2000.0 * high * tan(deg_to_rad(cam.fov * 0.5)) / root.size.y
	KeptShade.ON = true; cam.look_at_from_position(Vector3(3.0, y + 1.0, 4.0), Vector3(3.0, y, 2.0)); await _frames(12); await _ready_now()      # (so ks.t is the beam)
	for wide: float in [0.08, 0.03]:
		var at := Vector3(3.0, y + 0.12, 2.0); var foot := at + ks.t * (0.12 / -ks.t.y); cam.look_at_from_position(Vector3(foot.x, y + high, foot.z), Vector3(foot.x, y, foot.z), Vector3.FORWARD)
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * wide), at + Vector3.UP * 50.0)); KeptShade.ON = true; await _frames(12); await _ready_now(); var bare := await _shot()
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * wide), at)); await _frames(12); var im := await _shot("ks11_%d" % int(wide * 1000.0))
		var d := PackedFloat32Array(); d.resize(root.size.x * root.size.y); var most := 0.0      # how much light each pixel lost (light, not brightness on the screen: half the light looks a third darker, and the shade came out 3 mm too small all round)
		for j in root.size.y: for i in root.size.x: var k := bare.get_pixel(i, j).srgb_to_linear().g - im.get_pixel(i, j).srgb_to_linear().g; d[j * root.size.x + i] = k; most = maxf(most, k)
		var w := root.size.x; var raw := d.duplicate(); most = 0.0      # (each pixel looks another way round: nine together tell the shade)
		for j in range(1, root.size.y - 1): for i in range(1, w - 1): var k := 0.0; for q in 9: k += raw[(j + q / 3 - 1) * w + i + q % 3 - 1]; d[j * w + i] = k / 9.0; most = maxf(most, k / 9.0)
		var area := 0; var mid := Vector2.ZERO
		for j in root.size.y: for i in root.size.x: if d[j * root.size.x + i] > 0.5 * most: area += 1; mid += Vector2(i, j)
		mid /= maxf(area, 1.0); var want := PI * pow(wide * 500.0, 2.0) / -ks.t.y; var is_ := area * mm_px * mm_px      # mm2: the ball's round section, laid along the beam on the sand
		var off := 0.0; var n := 0; var way := Vector2(ks.t.x, ks.t.z).normalized(); var long := wide * 500.0 / -ks.t.y / mm_px; var short := wide * 500.0 / mm_px; var fit := sqrt(is_ / want)      # its edge against the true ellipse, brought to the same size
		for k in 90:
			var e := Vector2.from_angle(TAU * k / 90.0); var a_ := e.dot(way) / long; var b_ := e.dot(way.orthogonal()) / short; var true_ := fit / sqrt(a_ * a_ + b_ * b_); var r := 0.0
			while r < 90.0:
				var p := Vector2i((mid + e * r).round()); if not Rect2i(Vector2i.ZERO, root.size).has_point(p) or d[p.y * root.size.x + p.x] < 0.5 * most: break
				r += 0.25
			off += pow((r - true_) * mm_px, 2.0); n += 1
		var rough := sqrt(off / n); said.append("%d cm: %.0f of %.0f mm2, the edge %.2f mm off, %.0f %% of the light gone, the sand %.2f" % [int(wide * 100.0), is_, want, rough, 100.0 * most / maxf(bare.get_pixel(root.size.x / 2, 20).srgb_to_linear().g, 0.01), bare.get_pixel(root.size.x / 2, 20).g]); good = good and absf(is_ / want - 1.0) < 0.25 and rough < EDGE and most > 0.02
	_ok("KS11", good, "small fish close by: " + "; ".join(said)); fish.remove_from_group(MoverShade.OWN_CAST); fish.queue_free(); wr.env.tonemap_exposure = bright; await _frames(12)
	# KS12: the school's own choice (no picture is drawn: the fish's programs would take a minute)
	RenderingServer.render_loop_enabled = false; var got := []; var sees := cam.cull_mask; cam.cull_mask = sees & ~FishSchool.MAPS_LAYERS      # (as the sea's mirror leaves the eye in the game)
	for far: float in [0.9, 3.0]:
		var s := FishSchool.new(); s.species_id = "clownfish"; s.count = 3; s.seed_ = 7; s.home = Vector3(3.0, y + 0.13, 2.0); s.home_radius_m = 0.1; s.curious = 0.0; s.threaded = false; s.process_mode = Node.PROCESS_MODE_DISABLED; s.water_y = wr.water.water_y; s.current = wr.water.current; place.add_child(s); await physics_frame; await physics_frame
		for i in 8: cam.look_at_from_position(s._cur[0] + Vector3(0.1, 0.8, 0.6).normalized() * far, s._cur[0]); s.advance(1.0 / 24.0)
		got.append(s._shadow.multimesh.visible_instance_count if s._shadow.is_in_group(MoverShade.OWN_CAST) else -1); s.queue_free(); await physics_frame
	_ok("KS12", got == [3, 0], "of three clownfish %s throw into the fine picture at .9 m and %s at 3 m (3 and 0)" % got); RenderingServer.render_loop_enabled = true; KeptShade.CLOSE_ON = true; cam.cull_mask = sees
const EDGE := 0.7      # mm; 29 Dec: .3 with the fine picture, 1.0 and 1.3 without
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
	if "--small" in a: await _small(place, mat); print("KEPT_SHADE ", "ok" if bad == 0 else "FAILED"); quit(bad); return      # (KS11 and KS12 alone, a minute)
	# KS17 (first: here nothing has been drawn yet)
	if fault == "load":      # as it was: its cameras are children of the window's picture, which is switched off while a place loads, and a tile is ready when asked for
		KeptShade.PROOF = false; ks.scenario = RenderingServer.scenario_create(); ks._make(); while ks.cams.size() < KeptShade.AT_ONCE: ks.cams.append(ks._camera(KeptShade.PX))
		for c in ks.cams: RenderingServer.viewport_set_parent_viewport(c[0], root.get_viewport_rid())
	KeptShade.ON = true; var start := Vector3(60, y + 1.6, 0.5); KeptShade.at_once(self, start); var empty := 0; var asked := 0; var round_her := ks.on
	for r in ks._have.size():
		var pic := ks.rd.texture_get_data(ks.tex, r); round_her = round_her and ks._have[r].size() == KeptShade.TILES * KeptShade.TILES and Rect2(Vector2(ks._at[r]), Vector2.ONE * KeptShade.TILES).has_point(Vector2(start.dot(ks.u), start.dot(ks.v)) / (KeptShade.SIZE[r] / KeptShade.TILES))
		for i in range(0, pic.size() / 2, 61): asked += 1; empty += int(pic.decode_u16(2 * i) == 0)
	_ok("KS17", round_her and asked > 0 and empty == 0, "drawn while loading: %d tiles, round her %s, %.1f %% of them never written" % [ks.drawn, round_her, 100.0 * empty / maxi(asked, 1)]); KeptShade.ON = false; await _frames(2)
	if "--load" in a: print("KEPT_SHADE ", "ok" if bad == 0 else "FAILED"); quit(bad); return      # (KS17 alone, half a minute)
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
	# KS13
	KeptShade.ON = true; cam.look_at_from_position(eyes[0][0] + Vector3(60, 0, 0), eyes[0][1] + Vector3(60, 0, 0)); await _frames(2); await _ready_now(); await RenderingServer.frame_post_draw; RenderingServer.render_loop_enabled = false; await process_frame
	cam.look_at_from_position(eyes[0][0], eyes[0][1]); d0 = ks.drawn
	KeptShade.PROOF = fault != "hidden"
	for i in 60: await process_frame; if fault == "hidden": ks._step(cam.global_position)
	tiles = ks.drawn - d0; RenderingServer.render_loop_enabled = true; await _frames(2); await _ready_now(); now = await _shot("ks13_kept"); await _godot(); was = await _shot("ks13_godot"); dif = _apart(was, now)
	_ok("KS13", dif.x < 2.0 and dif.y < 1.5, "60 m on while nothing was drawn: %d tiles asked for in the meantime, mean %.2f, %.2f %% over 40" % [tiles, dif.x, dif.y])
	# KS14
	KeptShade.ON = true; var beside := Node3D.new(); root.add_child(beside); _stone(Vector3(0.9, 1.4, 0.9), Vector3(0.6, y + 0.7, -2.4), beside, mat); KeptShade.ASKS = fault != "stranger"
	await _frames(30); var off := not ks.on and wr.light.shadow_enabled and ks.strangers.size() == 1; now = await _shot("ks14_stranger"); await _godot(); was = await _shot("ks14_godot"); dif = _apart(was, now)
	KeptShade.SHARE_MS = 0.01; KeptShade.ASKS = true; KeptShade.take(beside); KeptShade.ON = true; await _frames(2); await _ready_now(); now = await _shot("ks14_kept"); var named := _apart(was, now)
	_ok("KS14", off and dif.x < 2.0 and dif.y < 1.5 and ks.on and named.x < 2.0 and named.y < 1.5, "a stone beside the place that nobody named: Godot's map serves %s, mean %.2f, %.2f %% over 40; once named, kept %s, mean %.2f, %.2f %%" % [off, dif.x, dif.y, ks.on, named.x, named.y]); beside.free(); await _frames(20); KeptShade.SHARE_MS = 4.0      # (gathered one thing a picture, as on a slow machine: until 29 Dec 2026 it never came to an end then)
	KeptShade.ON = true; var pass_by := Node3D.new(); root.add_child(pass_by); _stone(Vector3.ONE, Vector3(0.6, y + 0.7, -2.4), pass_by, mat); await _frames(20); var out_ := not ks.on; pass_by.free(); await _frames(40); await _ready_now(); _ok("KS15", out_ and ks.on, "it comes and goes: Godot's map while it is there %s, then the kept one again %s" % [out_, ks.on])
	# KS16
	var forest := CoralForest.new(); forest.set_process(false); forest.position = Vector3(-40, 0, 0); var bed := CoralForest.Bed.new(); var bm := MultiMesh.new(); bm.transform_format = MultiMesh.TRANSFORM_3D; bm.use_custom_data = true; var orb := SphereMesh.new(); orb.radius = 0.5; orb.height = 1.0; bm.mesh = CornerOrder.mesh(orb)
	for q in [Vector3(40.6, y + 0.5, -2.4), Vector3(39.2, y + 0.6, -1.6)]: bed.at.append(q); bed.r.append(0.5); bed.end.append(45.0); bed.rows.append_array([1, 0, 0, q.x, 0, 1, 0, q.y, 0, 0, 1, q.z, 0.5, 0, 0, 1])
	bed.box = AABB(Vector3(35, y - 2, -8), Vector3(10, 6, 12)); bed.from = [0.0]; bed.to = [1.0e4]; var bd := MultiMeshInstance3D.new(); bd.multimesh = bm; bd.custom_aabb = bed.box; var bmat := ShaderMaterial.new(); bmat.shader = load("res://look/seabed_surface.gdshader")
	for q: Array in [["reef_tier", 0], ["reef_end_m", 45.0], ["morph_band", Vector2.ZERO], ["morph_eye", cam.global_position]]: bmat.set_shader_parameter(q[0], q[1])
	bd.material_override = bmat; bd.set_instance_shader_parameter("reef_win", Vector3(0.0, 1.0e4, 1.0)); forest.add_child(bd); bed.draw.append(bd); bed.fill(cam.global_position + Vector3(40, 0, 0)); if fault != "bed": forest._beds.append(bed)
	var bare := await _shot(); place.add_child(forest); await _frames(30); await _ready_now(); var sway := ks.sways; var kept_b := await _shot("bed_kept"); await _godot(); var godot_b := await _shot("bed_godot"); KeptShade.ON = true; await _frames(4); await _ready_now()
	dif = _apart(kept_b, godot_b); var it := _apart(bare, godot_b); _ok("KS16", dif.x < 1.0 and dif.y < 0.5 and sway == 0 and it.y > 1.0, "a bed of small corals: mean %.2f, %.2f %% over 40 (itself and its shade: %.2f %%), %d taken for swaying" % [dif.x, dif.y, it.y, sway]); forest.free(); await _frames(20); await _ready_now()
	now = await _shot("ks18_kept"); dif = _apart(bare, now); _ok("KS18", dif.x < 2.0 and dif.y < 1.5, "the bed is taken away and its shade with it: mean %.2f, %.2f %% over 40 beside the picture before it came" % [dif.x, dif.y])
	if "--short" in a: print("KEPT_SHADE ", "ok" if bad == 0 else "FAILED"); quit(bad); return      # (KS1 to KS4, KS7, KS9, KS13 to KS15)
	# KS8
	var fish := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var ball := SphereMesh.new(); ball.radius = 0.2; ball.height = 0.4; mm.mesh = ball; mm.instance_count = 2; fish.multimesh = mm; fish.material_override = mat
	for i in 2: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.4 * i, y + 0.5, -1.6)))
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; fish.custom_aabb = AABB(Vector3.ONE * -1e3, Vector3.ONE * 2e3); fish.set_meta(MoverShade.OWN_CAST, true); fish.add_to_group(MoverShade.OWN_CAST); place.add_child(fish)
	var none := await _shot(); KeptShade.ON = true; await _frames(12); await _ready_now(); for i in 2: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-0.6 + 0.5 * i, y + 0.4, -1.9)))
	now = await _shot("ks8_kept"); await _godot(); was = await _shot("ks8_godot"); dif = _apart(was, now); var seen := _apart(none, was)
	_ok("KS8", dif.x < 2.0 and dif.y < 0.45 and seen.y > 0.4, "two fish: mean %.2f, %.2f %% over 40 (their shade itself: %.2f %%)" % [dif.x, dif.y, seen.y]); fish.queue_free()
	await _small(place, mat)
	# KS5
	cam.look_at_from_position(eyes[0][0], eyes[0][1]); KeptShade.ON = true; await _frames(2); await _ready_now(); if fault == "turn": ks.set_process(false)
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

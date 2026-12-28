## The sand in smaller programs (adapters/godot/ground_split.gd) draws the very picture of the one big program. Needs a GPU (a software one will do).
##   GS1 of a flat, a rippled, a steep and a rock-bearing piece only the plain ones are taken
##   GS2 near pieces lose the rock, far ones the bits and grains too, and the pick follows the eye
##   GS3 from three places the picture with the split is the picture without it, dot for dot (1 of 255 where the rounding differs)
##   GS4 what is set on the material later reaches its smaller programs
##   GS5 the ground's pictures lie block compressed on the graphics card, but for the two that would lose too much (WorldTextures.KEEP)
##   GS6 a piece of plain sand with one steep mound is parted: at every level of detail the two parts hold its very triangles, and only those at the mound are drawn whole
##   GS7 the smaller programs are built when the sand is given over (all_kinds), one for all pieces: the first picture with them asks the driver for none
##   GS8 the bake of a place of one great ground lies round her start and is 100 m a side at most (the Coral Trees' took 1.5 GB of the graphics card), and what is kept of bakes on disk stays small
##   godot --path . --rendering-driver vulkan --fixed-fps 15 --script res://tests/test_ground_split.gd [-- --fault]     --fault cold: not built ahead: GS7 must fail; --fault takes every piece for a far one: GS3 must fail; --fault mound draws the mound's part as plain sand too: GS3 must fail
extends SceneTree

var n := 0; var bad := 0; var wr: WorldRoot; var cam: Camera3D; var gs: GroundSplit; var mat: ShaderMaterial; var eyes := []; var at := 0; var whole: Image; var y := 0.0; var worst := 0.0; var off := 0.0; var lit := 0.0; var dark := 1.0

func _ok(id: String, ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", id, " ", what); if not ok: bad += 1

func _piece(lagoon: Node3D, at_: Vector3, m: ShaderMaterial, bump := 0.0, steep := false, mound := 0.0) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var k := 48; var w := 4.0
	var h := func(i: int, j: int) -> float: return bump * sin(i * 0.9) * cos(j * 0.4) + (i * w / k * 1.2 if steep else 0.0) + mound * exp(-(pow(i - 30.0, 2.0) + pow(j - 34.0, 2.0)) / 6.0)
	for j in k + 1: for i in k + 1: st.set_uv(Vector2(1, 1)); st.set_color(Color(0.5, 0.45, 0.4, 0.8)); st.add_vertex(Vector3(i * w / k - w / 2, h.call(i, j), j * w / k - w / 2))
	for j in k: for i in k: for q in [0, 1, k + 1, 1, k + 2, k + 1]: st.add_index(j * (k + 1) + i + q)
	st.generate_normals(); var mi := MeshInstance3D.new(); var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays()); im.generate_lods(25.0, 60.0, []); mi.mesh = im.get_mesh(); mi.set_surface_override_material(0, m); lagoon.add_child(mi); mi.global_position = at_; return mi

func _tris(d: PackedByteArray) -> Array:
	var o := []
	for i in range(0, d.size(), 6): o.append("%d %d %d" % [d.decode_u16(i), d.decode_u16(i + 2), d.decode_u16(i + 4)])
	return o

func _initialize() -> void:
	root.size = Vector2i(960, 540); wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); cam.current = true; y = wr.water.level - 2.4
	_go.call_deferred()

var more := [0, 0, 0, 0]      # by a mesh coming in, a surface coming in, a thing drawn before its program was there, and beside the drawing
static func _built() -> Array: return SlowNotes.KINDS.map(func(k): return RenderingServer.get_rendering_info(k))

func _shot() -> Image:
	for i in 6: await process_frame
	if wr.under_quad: wr.under_quad.visible = false; wr.under_quad.layers = 0
	await process_frame; await process_frame
	var im := root.get_texture().get_image(); lit = maxf(lit, im.get_pixel(im.get_width() / 2, im.get_height() - 20).g); dark = minf(dark, im.get_pixel(im.get_width() / 2, im.get_height() - 20).g); return im

func _go() -> void:
	for i in 3: await process_frame
	wr.apply(1.0); wr.env.glow_enabled = false; wr.env.ssil_enabled = false; wr.env.sdfgi_enabled = false; root.use_taa = false; root.use_debanding = false
	var ground := WorldTextures.make_material("res://assets/world/worldtex"); mat = LayeredFloor.with_lag(ground); var rock := ground.duplicate() as ShaderMaterial; rock.set_shader_parameter("share", 0.5)
	var plain := WorldTextures.SLOTS.keys().filter(func(k): var t = ground.get_shader_parameter(k); return t != null and t.get_format() in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8])
	_ok("GS5", plain == WorldTextures.KEEP or OS.get_environment("AO_TEX_RAW") == "1", "the ground's pictures lie packed on the card, but for %s" % [plain])
	var lagoon := Node3D.new(); root.add_child(lagoon)
	var hill: MeshInstance3D
	for j in 6: for i in 3:
		var pc := _piece(lagoon, Vector3(4.0 * i - 4.0, y, 2.0 - 4.0 * j), mat, 0.0 if (i + j) % 2 else 0.012, false, 0.3 if i == 1 and j == 1 else 0.0)
		if i == 1 and j == 1: hill = pc
	var was: Dictionary = hill.mesh.get("_surfaces")[0]
	_piece(lagoon, Vector3(-8, y, -6), mat, 0.0, true); _piece(lagoon, Vector3(8, y, -6), rock)
	var b := SandBake.new(); await b.bake(root, Rect2(-16, -12, 32, 40))
	for m in SandBake.grounds(lagoon, ground.shader): b.apply(m)
	gs = GroundSplit.new(); gs.process_mode = Node.PROCESS_MODE_DISABLED; root.add_child(gs); gs.take(lagoon, ground.shader, b.box)
	if not "cold" in OS.get_cmdline_user_args(): gs.all_kinds(FirstPicture.rest.bind(self))
	_ok("GS1", gs.pieces.size() == 18, "%d of 20 pieces are plain sand (18 are; one is steep, one half rock)" % gs.pieces.size())
	var now: Array = hill.mesh.get("_surfaces"); var same := now.size() == 2 and gs.parted == 1; var said := []
	if same:
		for l in [-1] + range(1, was.lods.size(), 2):
			var pick := func(d: Dictionary) -> PackedByteArray: return d.index_data if l < 0 else d.lods[l]
			var ta := _tris(pick.call(was)); var tb := _tris(pick.call(now[0])) + _tris(pick.call(now[1])); ta.sort(); tb.sort(); tb = tb.filter(func(t): return t != "0 0 0"); same = same and ta == tb; said.append([ta.size(), _tris(pick.call(now[1])).size()])
	_ok("GS6", same and said.size() > 2 and said[0][1] < 0.1 * said[0][0], "the mound's piece at each level: [its triangles, of them drawn whole] %s" % [said])
	var kinds := []
	for i in 6: await process_frame
	Engine.time_scale = 0.0; wr.cortao_fx.enabled = false      # the water's light stands still, so two pictures can be laid on each other
	for e in [[Vector3(0, 0.35, 2.0), Vector3(0.2, -0.75, -1)], [Vector3(-1, 1.3, 1.0), Vector3(0.1, -0.3, -1)], [Vector3(1, 0.6, -5), Vector3(-0.2, -0.5, -1)]]:
		cam.look_at_from_position(Vector3(0, y, 0) + e[0], Vector3(0, y, 0) + e[0] + e[1])
		hill.set_surface_override_material(1, mat); GroundSplit.ON = false; gs.pick(); whole = await _shot(); GroundSplit.ON = true; var built := _built(); gs.pick()
		if "mound" in OS.get_cmdline_user_args(): hill.set_surface_override_material(1, gs.kind_of(mat, "near"))
		if "--fault" in OS.get_cmdline_user_args() and not "mound" in OS.get_cmdline_user_args() and not "cold" in OS.get_cmdline_user_args(): for p in gs.pieces: p[0].set_surface_override_material(p[1], gs.kind_of(p[3], "far"))
		kinds.append(gs.stats()); var im := await _shot(); var o := 0; var after := _built(); for k in 4: more[k] += after[k] - built[k]
		for yy in range(0, im.get_height(), 2): for x in range(0, im.get_width(), 2):
			var p := im.get_pixel(x, yy); var q := whole.get_pixel(x, yy); var d := maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) * 255.0; worst = maxf(worst, d); o += int(d > 1.5)
		off = maxf(off, o * 4.0 / (im.get_width() * im.get_height()))
		if OS.get_environment("AO_OUT") != "": im.save_png(OS.get_environment("AO_OUT").path_join("split_%d.png" % at)); whole.save_png(OS.get_environment("AO_OUT").path_join("whole_%d.png" % at))
		at += 1
	_ok("GS2", kinds.all(func(k): return k.whole == 0 and k.near > 0 and k.far > 0) and kinds[0].far != kinds[2].far, "drawn as %s" % [kinds])
	_ok("GS3", worst <= 1.5 and dark > 0.05 and lit < 0.98, "from three places the furthest dot is %.1f of 255 away, %.4f of the dots over 1 (a dot of the sand: %.2f to %.2f)" % [worst, off, dark, lit])
	_ok("GS7", more[0] + more[1] + more[2] == 0, "programs built when the pieces first change to their smaller ones: %s (the last number: beside the drawing, nothing waits for them)" % [more])
	mat.set_shader_parameter("slope_k", 2.0); gs.same(); _ok("GS4", gs.kind_of(mat, "near").get_shader_parameter("slope_k") == 2.0 and gs.kind_of(mat, "far").get_shader_parameter("slope_k") == 2.0, "a later setting reaches both")
	var great := Rect2(-414, -362, 822, 730); var one := GroundSplit.bake_rect(great, Vector2(77, 15)); var at_edge := GroundSplit.bake_rect(great, Vector2(400, 15)); var small := Rect2(0, 0, 72, 84)
	var dir := "user://sand_bake_test"; DirAccess.make_dir_recursive_absolute(dir)
	for i in 5: var f := FileAccess.open(dir.path_join("%d.res" % i), FileAccess.WRITE); f.store_buffer(PackedByteArray([1, 2, 3, 4])); f.resize(1048576); f.close()
	SandBake.tidy(dir, 3.5); var left := DirAccess.get_files_at(dir).size()
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	_ok("GS8", one.size == Vector2(100, 100) and one.has_point(Vector2(77, 15)) and great.encloses(at_edge) and at_edge.has_area() and not GroundSplit.bake_rect(great, Vector2.INF).has_area() and GroundSplit.bake_rect(small, Vector2.INF) == small and left == 3, "a great ground is baked over %s, at its edge %s; of 5 MB kept with room for 3.5, %d are left" % [one.size, at_edge.size, left])
	print("GROUND_SPLIT ", "ALL GREEN" if bad == 0 else "FAILURES"); quit(1 if bad else 0)

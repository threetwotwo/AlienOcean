## Sand tiles 0.1.0 (speed thread, 26 Dec 2026): the garden's near sand cut into pieces for the eye (adapters/godot/sand_tiles.gd) is the same sand.
##   ST1 its shape, its normals and its picture's coordinates as colours, from eight places in its box and up to 2.5 m over it: the same pixels as the whole mesh (at most one level of 255 on a pixel: the whole one is packed, the pieces are not).
##   ST2 every triangle is there once.   ST3 the eye is given fewer of them.   ST4 an eye outside the box, the mirror and the maps get the whole mesh.
##   --fault = one piece left out: ST1 must fail.
## Needs a renderer (lavapipe will do), half a minute. Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_sand_tiles.gd [-- --fault]
extends SceneTree
var fails := 0
func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1
func _init() -> void: _run.call_deferred()
func _run() -> void:
	const FILE := "res://assets/world/calm_garden/ground_near.glb"
	if not FileAccess.file_exists(FILE): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var vp := SubViewport.new(); vp.size = Vector2i(960, 540); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp); root.disable_3d = true
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; vp.add_child(env)
	var cam := Camera3D.new(); cam.far = 300.0; cam.cull_mask = 1 | SandTiles.EYE; vp.add_child(cam); cam.make_current()
	var q: Array = ScenePlace._read(FILE).drawn[0]; var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = q[1]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled;\nvarying vec3 n; varying vec3 p;\nvoid vertex() { n = NORMAL; p = VERTEX; }\nvoid fragment() { ALBEDO = vec3(normalize(n).xz * 0.5 + 0.5, 0.5 + 0.5 * sin(p.y * 40.0)) * (0.7 + 0.3 * fract(UV.x * 3.0)); }"
	mi.material_override = m; vp.add_child(mi); var t0 := Time.get_ticks_msec(); SandTiles.give(mi); var ms := Time.get_ticks_msec() - t0; var tiles: SandTiles = mi.get_node("Tiles")
	var box := mi.global_transform * mi.mesh.get_aabb(); var all := 0
	for c: MeshInstance3D in tiles.get_children(): all += c.mesh.surface_get_array_index_len(0) / 3
	check("ST2 every triangle once", all == mi.mesh.surface_get_array_index_len(0) / 3, "%d in %d pieces, cut in %d ms" % [all, tiles.get_child_count(), ms])
	if "--fault" in OS.get_cmdline_user_args(): (tiles.get_child(27) as MeshInstance3D).layers = 0
	var worst := 0; var off := 0; var few := {74.0: 0, 32.3: 0}; var R := RenderingServer
	for i in 8: for fov: float in [74.0, 32.3]:
		var at := box.get_center() + Vector3(cos(i * 0.785), 0.0, sin(i * 0.785)) * 14.0; at.y = box.end.y + [-0.3, 0.5, 1.5, 2.5][i % 4]; cam.fov = fov; cam.look_at_from_position(at, box.get_center() + Vector3(sin(i * 2.0), -0.3, cos(i * 2.0)) * 6.0); var im := []
		for on in [false, true]:
			SandTiles.on = on
			for k in 3: await process_frame
			await R.frame_post_draw; var p := vp.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); im.append(p.get_data())
			if on: few[fov] += R.viewport_get_render_info(vp.get_viewport_rid(), R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 8
		var n := 0
		for k in im[0].size(): var d := absi(im[0][k] - im[1][k]); off = maxi(off, d); n += int(d > 1)
		worst = maxi(worst, n)
	check("ST1 the same picture", worst <= 40, "16 pictures, at most %d of 1,555,200 numbers more than one level of 255 off, the farthest by %d" % [worst, off])
	check("ST3 fewer triangles", few[74.0] < all * 0.9 and few[32.3] < all * 0.6, "in the mean %d thousand of %d, through the glass %d (most of them lie in the middle, where these eyes look)" % [few[74.0] / 1000, all / 1000, few[32.3] / 1000])
	var inside := tiles.visible and mi.layers == SandTiles.REST; cam.global_position = box.end + Vector3.ONE * 5.0
	for k in 2: await process_frame
	check("ST4 the whole mesh for all others", inside and not tiles.visible and mi.layers == 1, "in the box and out of it")
	print("SAND TILES ", "GREEN" if fails == 0 else "RED"); quit(1 if fails else 0)

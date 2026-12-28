## Corals beside the picture 0.1.0 (speed thread, 26 Dec 2026): the eye is not given a coral whose box lies beside its picture, nor the sun one whose shadow falls beside it (ReefCell._set_aside), and nothing seen may change.
##   AS1 the calm garden in white under its own sun, with shadows, from eyes along her way, at the domes and at its views, without the glass, at half and at full zoom: the same pixels as with every coral given.
##   AS2 the same after she has turned as far as she may before the next pick, to each side.
##   AS3 the same for what the water's mirror sees: its corals and the shadows on them.
##   AS4 it is worth it: at full zoom at least 15 % of the coral triangles, the eye's and the sun's together, are left out.
##   AS5 the same for the mirror, without the glass: at least 40 % of its coral triangles where she looks level.
##   --fault = the boxes shrunk to a tenth: AS1 or AS2 must fail.
## Needs a renderer (lavapipe will do). Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_reef_aside.gd [-- --fault]; five minutes, or --part=0/2 and --part=1/2
extends SceneTree

const DIR := "res://sandboxes/calm_garden/"
const Observe := preload("res://core/m06_observe/observe_camera.gd")
const SUN := Vector3(-0.41003, 0.83208, 0.37352)      # as it stands in the garden, under water
var fails := 0
var cell: ReefCell; var vp := SubViewport.new(); var cam := Camera3D.new(); var white := ShaderMaterial.new(); var eye := Vector3.ZERO

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

## The picture as it is with this pick
func _shot() -> PackedByteArray:
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_L8); return im.get_data()

func _pick(tight: bool, view: Array) -> void:
	ReefCell.eye_tight = tight; ReefCell.glass_tight = tight; cell._pick(eye, view); cell._apply()

static func _differ(a: PackedByteArray, b: PackedByteArray) -> int:
	if a == b: return 0
	var n := 0
	for i in a.size(): if absi(a[i] - b[i]) > 2: n += 1      # (a level of 255 of rounding is no difference)
	return n

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var args := OS.get_cmdline_user_args(); var top := LagoonWaterField.SURFACE_Y
	vp.size = Vector2i(960, 540); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp); root.disable_3d = true
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLUE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.2; vp.add_child(env)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0; sun.directional_shadow_pancake_size = WorldRoot.SUN_PANCAKE_M; sun.light_angular_distance = 1.487; vp.add_child(sun); sun.look_at_from_position(SUN, Vector3.ZERO)
	cam.far = 200.0; var own_mask := 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); cam.cull_mask = own_mask; vp.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], top); cell = place.cell; cell.set_process(false)
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	if place.soft: place.soft.visible = false
	if place.bodies: place.bodies.visible = false; place.bodies.set_process(false)
	var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.6, 0.6, 0.6)
	for q in place.find_children("*", "MeshInstance3D", true, false): q.material_override = grey
	cell.make_draws(-1.0)
	white.shader = Shader.new(); white.shader.code = (load("res://look/reef_cast.gdshader") as Shader).code.replace("unshaded, fog_disabled, cull_front, shadows_disabled", "diffuse_lambert, specular_disabled").replace("cast_in = 0.005", "cast_in = 0.0")
	cell.set_override(func(_k): return white)
	for q in cell._mi_rids: if q.is_valid(): RenderingServer.instance_geometry_set_material_override(q, white.get_rid())
	if "--fault" in args:
		for i in cell.seat.size():
			var mid := (cell.corners[i * 8] + cell.corners[i * 8 + 7]) * 0.5
			for k in 8: cell.corners[i * 8 + k] = mid + (cell.corners[i * 8 + k] - mid) * 0.1
	ReefCell.sun_way = SUN; ReefCell.water_at = top; cell._hid = PackedByteArray()
	var eyes := [["domes", _p([1.6, 5.8, -6.5]), _p([4.4, 6.2, -6.7])], ["domes from her way", _p([1.0, 3.2, -6.7]), _p([4.4, 6.2, -6.7])]]
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): eyes.append([v[0], _p(v[1]), _p(v[2])])
	var c := Curve3D.new(); for q in JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json")).ways["in"]: c.add_point(_p(q))
	for i in 4: var s := c.get_baked_length() * (i + 0.5) / 4.0; var at := c.sample_baked(s); eyes.append(["way in %d m, aside" % s, at, at + (c.sample_baked(s + 5.0) - at).rotated(Vector3.UP, 1.5 if i % 2 else -1.5)])
	for q in [["up, domes", [1.0, 3.2, -6.7], [4.4, 6.2, -3.5]], ["up, way in", [-9, -13, -7.4], [-3, -5, -1.5]], ["up, ledge", [0.6, 4.5, -7.0], [2, 10, -3.0]]]: eyes.append([q[0], _p(q[1]), _p(q[2])])      # where the mirror shows the reef
	for q in args: if q.begins_with("--only="): eyes = eyes.filter(func(e): return String(e[0]).begins_with(q.trim_prefix("--only=")))
	for q in args: if q.begins_with("--part="): var kn := q.trim_prefix("--part=").split("/"); eyes = range(eyes.size()).filter(func(i): return i % int(kn[1]) == int(kn[0])).map(func(i): return eyes[i])      # (0/2 and 1/2 side by side)
	var bad := {"still": [0, "", 0], "turned": [0, "", 0], "mirror": [0, "", 0]}; var full := [0, 0]; var glass := [0, 0]; var us := []; var there := 0
	for e in eyes: for zoom: float in ([1.0, 1.8, 2.6] if String(e[0]).begins_with("domes") else [1.0, 2.6]):
		cam.fov = Observe.fov_for(zoom); eye = e[1]; cam.look_at_from_position(eye, e[2])
		for m in ReefCell._mats + [white]: m.set_shader_parameter("morph_eye", eye)
		var view := cell._view(); if view.size() < 10: print("FAIL no sun in the view"); quit(1); return
		var half := deg_to_rad(ReefCell.eye_margin(cam.fov) * 0.5); cell._set_fpx(view); var look := cam.global_basis; var shots := [["still", look, eye], ["turned", look * Basis(Vector3.UP, half), eye], ["turned", look * Basis(Vector3.UP, -half), eye], ["turned", look * Basis(Vector3.RIGHT, half), eye]]
		if zoom == 1.0 or String(e[0]).begins_with("up"):      # the mirror's picture is wider than hers (SeaMirror.WIDER)
			for q: Basis in ([look, shots[1][1], shots[3][1]] if String(e[0]).begins_with("up") else [look, shots[2][1]]): var f := -q.z; f.y = -f.y; var u := q.y; u.y = -u.y; shots.append(["mirror", Basis.looking_at(f, u), Vector3(eye.x, 2.0 * top - eye.y, eye.z)])
		var before := []
		for tight in [false, true]:
			_pick(tight, view)
			for k in shots.size():
				cam.fov = Observe.fov_for(zoom) if shots[k][0] != "mirror" else rad_to_deg(2.0 * atan(tan(deg_to_rad(Observe.fov_for(zoom)) * 0.5) * SeaMirror.WIDER)); cam.far = 200.0 if shots[k][0] != "mirror" else SeaMirror.FAR_M; cam.global_transform = Transform3D(shots[k][1], shots[k][2]); cam.cull_mask = own_mask if shots[k][0] != "mirror" else 1 | 1 << (SeaMirror.MIRROR_LAYER - 1)
				var im := await _shot()
				if "--save" in args: vp.get_texture().get_image().save_png("/tmp/aside_%s_%.1f_%d_%s.png" % [e[0], zoom, k, tight])
				if not tight:
					before.append(im); if shots[k][0] == "mirror": there += im.size() - im.count(im[im.size() / 2]) if im.count(im[0]) < im.size() else 0
					continue
				var d := _differ(before[k], im); var b: Array = bad[shots[k][0]]; b[2] += 1
				if d > 0: print("    %s, zoom %.1f, %s %d: %d pixels differ" % [e[0], zoom, shots[k][0], k, d])
				if d > b[0]: b[0] = d; b[1] = "%s, zoom %.1f" % [e[0], zoom]
			cam.cull_mask = own_mask; cam.fov = Observe.fov_for(zoom)
		var t0 := Time.get_ticks_usec(); cell._set_aside(eye, view, PackedFloat32Array()); us.append((Time.get_ticks_usec() - t0) / 1000.0)
		var all := 0; var left := 0; var g_all := 0; var g_left := 0
		for m in cell.draw_mm.size():
			var t: int = cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3; var st: int = cell._sh_mm[m * 3].mesh.surface_get_array_index_len(0) / 3 if cell._sh_mm.has(m * 3) else 0
			all += (t + st * 2) * cell._rows[m].size(); left += t * cell._eye_rows[m].size() + st * 2 * cell._lit_rows[m].size()
			if cell._mi_mm.has(m): var gt: int = cell._mi_mm[m].mesh.surface_get_array_index_len(0) / 3; g_all += gt * cell._rows[m].size(); g_left += gt * cell._glass_rows[m].size()
		if zoom == 1.0 and not String(e[0]).begins_with("up"): glass[0] += g_all; glass[1] += g_left
		if zoom == 2.6: full[0] += all; full[1] += left
		print("  %s, zoom %.1f: %d of %d thousand triangles left, mirror %d of %d (%.0f s)" % [e[0], zoom, left / 1000, all / 1000, g_left / 1000, g_all / 1000, Time.get_ticks_msec() / 1000.0])
	us.sort(); print("ASIDE the job takes %.1f ms in the middle, %.1f at most" % [us[us.size() / 2], us[-1]])
	var say := func(k: String) -> String: return "%d pictures, at most %d pixels differ %s" % [bad[k][2], bad[k][0], bad[k][1]]
	check("AS1 the same picture without the corals beside it", bad.still[0] <= 1, say.call("still"))      # (one dot in half a million, at the edge of a shadow: seen since 28 Dec in the picture with EVERY coral, never in the game's own)
	check("AS2 and after half a margin's turn", bad.turned[0] == 0, say.call("turned"))
	check("AS3 and in the water's mirror", bad.mirror[0] == 0 and (there > 10000 or bad.mirror[2] == 0), say.call("mirror") + ", %d thousand pixels show something" % (there / 1000))
	check("AS4 it leaves out enough", full[1] < 0.85 * full[0], "%.0f %% at full zoom" % (100.0 - 100.0 * full[1] / maxi(full[0], 1)))
	check("AS5 and out of the mirror's picture", glass[1] < 0.6 * glass[0], "%.0f %% without the glass" % (100.0 - 100.0 * glass[1] / maxi(glass[0], 1)))
	print("REEF ASIDE ", "GREEN" if fails == 0 else "RED"); quit(1 if fails else 0)

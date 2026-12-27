## Corals' sun shadows 0.1.0 (60 fps thread, 26 Dec 2026; Gary, on a pink thicket full of dark slits: "Seeing a lot of artifacts? Shadow"): a coral's shadow comes from a coarser copy of it
## (ReefCell._light_copy), and that copy must not shade the lit coral it stands in for.
##   RC1 every branching, plate and finger coral of the calm garden, each at its full shape and at the largest size it stands there, in white under a low and a high sun, shaded by its light copy (look/reef_cast.gdshader) and by itself: the share of its
##       lit pixels, well inside the lit skin, that only the copy darkens. At most DARK_ONE % on any coral, DARK_ALL % over all of them. The same at middle distance, where the second level is drawn.
##   RC2 the shadow is still there: at most LIGHT_ALL % of the pixels are lighter than with its own shadow.
##   RC5 the shade of a dome, a brain or a cushion touches its foot on the rock: at most FOOT_ALL % of it is a pale line between shade and coral (27 Dec 2026). AO_REEF_SOLID_CAST=0 = red.
##   RC6 a plate, table or shelf throws the level that is drawn (close by the second): no teeth on the sand (27 Dec 2026).
##   RC3 the reef's copies wear that material in the game, and every one of them follows the eye.
##   --only=name, --levels=2,3, --pull=share, --front, --save=dir: to look closer and to choose cast_in
##   --fault = the copy throws from the side the sun sees, as until 26 Dec: RC1 must fail.
## Needs a renderer (lavapipe will do), two minutes. Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_reef_cast.gd [-- --fault]
extends SceneTree

const DARK_ONE := [0.4, 2.5]      # near (the full shape, shaded by its second level), middle distance (second level, third)
const DARK_ALL := [0.05, 0.2]
const LIGHT_ALL := 5.0
const WIDE_LIGHT := 6.5      # (level 2: 11.7; the tiers are the hardest, a plate reads .5)
const FOOT_ALL := [0.45, 0.45]      # % of the shade (thrown by the far side alone: .81)
static func _dome(f: String) -> bool: return ["kf_dome_", "kf_brain_", "kf_cushion_"].any(func(k): return f.begins_with(k))
const DIR := "res://assets/world/lagoon_keyframe/style_nemo/"
var fails := 0
var vp := SubViewport.new(); var cam := Camera3D.new(); var sun := DirectionalLight3D.new()

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void: _run.call_deferred()

func _mesh(f: String) -> Mesh:
	var sc := GlbLoader.load_scene(f); var m: Mesh = null
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): if m == null and not "_COL" in String(mi.name) and not String(mi.name).ends_with("_TRI"): m = mi.mesh
	sc.free(); return m

## lit skin all round, REACH pixels off: a slit in the open, not the edge of a true shadow that fell a little differently
const REACH := 6
func _amid(x: PackedByteArray, q: int) -> bool:
	for k in [-3, 3, -1440, 1440, -1443, -1437, 1437, 1443]:
		for i in range(1, REACH + 1):
			var j: int = q + k * i
			if j < 0 or j >= x.size() or x[j] < 40 or x[j + 2] > x[j] + 40: return false
	return true

## lit ground with shade or the coral on both sides of it, at most GAP pixels off: a pale line along the foot, not a shadow whose outline fell a little slimmer
const GAP := 8
func _between(x: PackedByteArray, q: int) -> bool:
	for k in [3, 1440, 1443, 1437]:
		var sides := 0
		for way in [-1, 1]:
			for i in range(1, GAP + 1):
				var j: int = q + way * k * i
				if j < 0 or j + 2 >= x.size(): break
				if not (x[j] > 60 and x[j + 2] < x[j] - 40): sides += int(x[j + 2] < 100 or x[j] > 60); break
		if sides == 2: return true
	return false

func _run() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args(); var pull := -1.0; var save := ""; var levels := [[0, 2], [2, 3]]
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--pull="): pull = float(q.trim_prefix("--pull="))      # (to choose cast_in)
		if q.begins_with("--save="): save = q.trim_prefix("--save=")
		if q.begins_with("--levels="): levels = [Array(q.trim_prefix("--levels=").split(",")).map(func(x): return int(x))]
	var files := {}
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/scene.json")).reef:
		var f := String(r.file).get_file(); var kind := RegEx.create_from_string("^kf_(dome|brain|cushion|thicket|staghorn|kit_fingers|plate|elkhorn|pillar|table|shelf|tiers|kit_tiers)[_a-z0-9]*?_").search(f)
		if kind and (r.at as Array).size() > 0 and FileAccess.file_exists(DIR + f):
			var big := 0.0; var where := Transform3D()      # the largest one that stands there, in its own place: the copy's faces stand out by a share of its size
			for m in r.at: var t := ScenePlace._xf(m, 0.0); if t.basis.x.length() > big: big = t.basis.x.length(); where = t
			files[f.trim_suffix(".glb")] = where
	if files.is_empty(): print("SKIP no corals (tools/fetch_assets.py)"); quit(0); return
	vp.size = Vector2i(480, 480); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp); root.disable_3d = true
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLUE; env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; vp.add_child(env)
	cam.fov = 50.0; vp.add_child(cam); cam.make_current()
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0; sun.directional_shadow_pancake_size = WorldRoot.SUN_PANCAKE_M; sun.light_energy = 1.0; sun.light_angular_distance = 0.27; vp.add_child(sun)      # the game's own (WorldRoot)
	var own_k: float = load(ScenePlace.MAT).get_shader_parameter("own_k")      # each coral is bent on its own, and a long coarse face stays straight where the drawn arm bends
	var white := ShaderMaterial.new(); white.shader = Shader.new(); white.shader.code = "shader_type spatial;\nrender_mode diffuse_lambert, specular_disabled;\n#include \"res://look/coral_own.gdshaderinc\"\nvoid vertex() { if (own_k > 0.0) coral_own(VERTEX, NORMAL, MODEL_MATRIX, INSTANCE_CUSTOM.x); }\nvoid fragment() { ALBEDO = vec3(0.8); }"
	var cast := ShaderMaterial.new(); cast.shader = load("res://look/reef_cast.gdshader"); cast.set_shader_parameter("reef_tier", 0); cast.set_shader_parameter("reef_end_m", 1e4)
	var round_ := cast.duplicate() as ShaderMaterial; round_.shader = load("res://look/reef_cast_solid.gdshader"); round_.set_shader_parameter("cast_in", 0.0)      # (the solid ones)
	for m in [white, cast, round_]: m.set_shader_parameter("own_k", own_k)
	if pull >= 0.0: cast.set_shader_parameter("cast_in", pull)
	if fault or "--front" in OS.get_cmdline_user_args():
		var sh := Shader.new(); sh.code = cast.shader.code.replace("cull_front", "cull_back"); cast.shader = sh; if fault: cast.set_shader_parameter("cast_in", 0.0)
	var own := MultiMeshInstance3D.new(); own.material_override = white; vp.add_child(own); var copy := MultiMeshInstance3D.new(); copy.material_override = cast; copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; vp.add_child(copy)
	var ground := MeshInstance3D.new(); ground.mesh = PlaneMesh.new(); ground.mesh.size = Vector2(12, 12); var gm := StandardMaterial3D.new(); gm.albedo_color = Color(1, 1, 0); gm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; ground.material_override = gm; ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; vp.add_child(ground)
	var at_all := files.keys()
	for q in OS.get_cmdline_user_args(): if q.begins_with("--only="): at_all = at_all.filter(func(f): return f.begins_with(q.trim_prefix("--only=")))
	for lv in levels:
		var near := 0 if lv[0] == 0 else 1; var dark := 0.0; var light := 0.0; var n := 0; var worst := 0.0; var who := ""; var foot := 0.0; var feet := 0; var foot_worst := 0.0; var foot_who := ""; var torn := 0.0; var torn_who := "none"
		for f: String in at_all:
			var at: Transform3D = files[f]; var big := at.basis.x.length()
			var l0: String = DIR + f + ("" if lv[0] == 0 else "_l%d" % lv[0]) + ".glb"; var l1 := DIR + f + "_l%d.glb" % (1 if lv == [0, 2] and ReefCell.wide(f) else lv[1]); if not FileAccess.file_exists(l1): continue
			var full := _mesh(l0); var box := full.get_aabb(); var r := 0.0
			for k in 8: r = maxf(r, box.get_endpoint(k).length() * big)
			for q in [[own, full], [copy, _mesh(l1)]]:
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q[1]; mm.instance_count = 1; mm.set_instance_transform(0, at); mm.set_instance_custom_data(0, Color(r, 0, 0, 0)); q[0].multimesh = mm
			cast.set_shader_parameter("cast_in", 0.0 if fault else pull if pull >= 0.0 else ReefCell.WIDE_IN if lv[0] == 0 and ReefCell.wide(f) else 0.005)
			ground.visible = false
			copy.material_override = round_ if ReefCell.solid(f + ".glb") and not fault else cast
			for look in [[50.0, 0.0], [35.0, 75.0]]:
				sun.rotation_degrees = Vector3(-look[0], look[1], 0); var m := at * box.get_center(); cam.look_at_from_position(m + Vector3(0.1, 0.45, 1.0).normalized() * box.size.length() * big * 0.9, m); var im := []
				for by_copy in [false, true]:
					own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if by_copy else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; copy.visible = by_copy
					for k in 2: await process_frame
					await RenderingServer.frame_post_draw
					var p := vp.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); im.append(p.get_data())
					if save != "": p.save_png("%s/%s_%d_%s.png" % [save, f, look[1], "copy" if by_copy else "own"])
				var all := 0; var d := 0; var l := 0; var x: PackedByteArray = im[0]; var y: PackedByteArray = im[1]
				for q in range(0, x.size(), 3):
					if x[q + 2] > x[q] + 40: continue
					all += 1
					if y[q] > x[q] + 30: l += 1
					elif y[q] < x[q] - 30 and x[q] > 60 and _amid(x, q): d += 1
				var ds := 100.0 * d / maxi(all, 1); dark += ds; light += 100.0 * l / maxi(all, 1); n += 1
				if ReefCell.wide_kind(f + ".glb") and 100.0 * l / maxi(all, 1) > torn: torn = 100.0 * l / maxi(all, 1); torn_who = f
				if _dome(f):
					ground.visible = true; ground.transform = at.orthonormalized(); var g := []      # the rock it is seated on: its own zero height
					for by_copy in [false, true]:
						own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if by_copy else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; copy.visible = by_copy
						for k in 2: await process_frame
						await RenderingServer.frame_post_draw
						var p := vp.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); g.append(p.get_data())
						if save != "": p.save_png("%s/%s_%d_foot_%s.png" % [save, f, look[1], "copy" if by_copy else "own"])
					var bare := 0; var shade := 0; var u: PackedByteArray = g[0]; var v: PackedByteArray = g[1]
					for q in range(0, u.size(), 3):
						if u[q] < 40 and u[q + 2] < 40: shade += 1
						if v[q] > 60 and v[q + 2] < v[q] - 40 and u[q] < v[q] - 60 and _between(v, q): bare += 1
					var fs := 100.0 * bare / maxi(shade, 1); foot += bare; feet += shade; ground.visible = false
					if fs > foot_worst: foot_worst = fs; foot_who = f
				if ds > worst: worst = ds; who = "%s, sun %d degrees aside" % [f, look[1]]
		check("RC1 no coral is shaded by its own light copy, %s" % ["close by", "at middle distance"][near], worst <= DARK_ONE[near] and dark / n <= DARK_ALL[near], "%.2f %% of the pixels over %d corals, the worst %.2f %%: %s" % [dark / n, at_all.size(), worst, who])
		if feet > 0: check("RC5 a dome's shade touches its foot, %s" % ["close by", "at middle distance"][near], 100.0 * foot / feet <= FOOT_ALL[near], "%.2f %% of the shade is missing, the worst %.2f %%: %s" % [100.0 * foot / feet, foot_worst, foot_who])
		if near == 0: check("RC4 a wide thin coral close by keeps its outline and its gaps", torn <= WIDE_LIGHT, "at most %.2f %% lighter: %s" % [torn, torn_who])
		check("RC2 the shadow is still there, %s" % ["close by", "at middle distance"][near], light / n <= LIGHT_ALL, "%.2f %% lighter" % (light / n))
	if levels.size() > 1:
		vp.remove_child(own); vp.remove_child(copy); var place := ScenePlace.new(); vp.add_child(place); place.setup("res://sandboxes/calm_garden/scene.json", [], 0.0); var c := place.cell; c.set_process(false); var with := 0; var wrong := 0
		for i in c._rids.size(): for b in ReefCell.BANDS: if c._sh_rids[i * ReefCell.BANDS + b].is_valid(): with += 1; wrong += int(c.sh_mat(i) == null or c.sh_mat(i).shader.resource_path != ("res://look/reef_cast_solid.gdshader" if ReefCell.solid(c._file(i)) else "res://look/reef_cast.gdshader") or not c.sh_mat(i) in ReefCell._mats or c.sh_mat(i).get_shader_parameter("reef_tier") != ReefCell._mats[0].get_shader_parameter("reef_tier"))
		var broad := 0; var rough := 0      # a wide thin coral lays its outline on open sand: thrown by a coarser shape than the one drawn it is a row of teeth
		for i in c._rids.size():
			var q = c._sh_mm.get(i * ReefCell.BANDS)
			if ReefCell.wide(c._file(i)) and c._casts(i): broad += 1; rough += int(q == null or q.mesh != c.ladder[i].get(maxi(c.draw_tier[i], 1)))
		if c._task >= 0: WorkerThreadPool.wait_for_task_completion(c._task); c._task = -1
		place.free()
		check("RC6 a wide thin coral's shadow is as finely cut as the coral drawn (its second shape at the least)", broad > 10 and rough == 0, "%d batches, %d coarser" % [broad, rough])
		check("RC3 the garden's light copies throw from their far side and are told where the eye is", with > 100 and wrong == 0, "%d copies, %d wrong" % [with, wrong])
	print("REEF CAST %s in %d s" % ["GREEN" if fails == 0 else "RED", Time.get_ticks_msec() / 1000]); quit(1 if fails else 0)

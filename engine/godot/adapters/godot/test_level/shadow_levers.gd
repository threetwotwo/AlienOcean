## Shadow and GI levers 0.1.0 (perf thread, 29 Nov 2026; Gary: "use the data to start cleaning up frame rate"): measurement
## switches for the perf runner, to find which shadow casters and which sun/GI settings carry the 5.6 ms of shadows and the
## 2 ms of SDFGI before any default changes. Off (the default) = today's game, untouched.
##   reef_shadow_copy  (default on) the reef seabed's sun shadow from its half-resolution copy; off = full chunks cast
##   rock_shadow_copy  (default on) every rock head's sun shadow from its light copy (world_dress/shadow_copy.gd); off = the drawn rock casts
##   shadow_copy_light (default on) those copies get coarser with distance, and the big corals cast from one too; off = as on 22 Dec
##   game_steps        (default on) the game's own 60 steps a second (her body, the fish, the camera); off = the clock is paused, all still drawn (23 Dec)
##   mirror            (default on) the second camera whose picture the water's surface mirrors (adapters/godot/sea_mirror.gd); off = the floor map's mirror
##   mirror_light      (default on) that picture in coarser levels than the eye's and only as far as the water shows it (fish: in the soft shadows' map too); off = as on 22 Dec
##   mirror_sand       (default on) the ground in that picture in its far look, without ripples, bits and grains; off = in full
##   fish_once         (default on) each fish is drawn once; off = as from 14 to 23 Dec, its coarsest level drawn over it as well (MoverShade._no_cast)
##   motes_quads       (default on) each drifting speck near the eye is a small quad of its own (adapters/godot/motes.gd); off = every pixel of the screen searches for them
##   sea_...           (default off; the water thread's questions for the bench) one part of the sea seen from below left out: sea_flat all of its shading, sea_no_slope the
##                     waves' slopes, sea_no_above the look for things over the water, sea_no_foam, sea_no_shafts the light shafts before it, sea_own_shafts
##                     its own twenty steps along each ray for them, as before 23 Dec, not the half size picture's, sea_no_image the reef's
##                     image in the mirror, sea_one_facet the open mirror at one facet, not four (AO_SEA_PROF's bits, look/sea_under.gdshader)
##   motes, snow_far   (default on; questions for the bench) the drifting specks round the eye, and the finer ones further off: what each costs
##   world_seen        (default on; a question for the bench) everything that stands or swims in the picture, sand and sea too; off = the eye sees none of it, so what
##                     is left is the fixed price of a frame: sky, the mirror, the movers' shade map, the water's veil and what is done to the finished picture
##   eye_veil, eye_effects, shade_map, sea_steps  (default on; the same question, one share at a time) the full-screen quads and specks before the eye; what the compositor does
##                     to the picture (AO, god rays, waterline, curve); the movers' shade map; the waves' own computing (off = the sea stands still)
##   fish_far          fish shorter than 45 and 24 pixels on screen drawn as simple ones of about 250 and 109 triangles (off = never fewer than 694)
##   far_life          (default on) the groups of small fish that are always somewhere in the distance (adapters/godot/far_life.gd); off = they are neither moved nor drawn
##   sun_once          the light net, the bright places and the movers' shade worked out once a pixel before anything is lit (off = in every material, for every triangle)
##   ao_own_normal     the ambient occlusion's normals from the depth alone, so Godot's depth pre-pass draws depth and nothing else (off = every material's fragment() runs there too)
##   water_small       (default off; a question for the bench) the water's veil and the sea from below in smaller programs: without what play never uses (the film lens,
##                     the full size shafts, the sea's profiling switches). The same picture; does a program with less in it run faster on the Mac?
##   tex_packed        (default off; a question for the bench) every plain picture of 1024 dots a side and more that the ground, reef, grass and fish read (four bytes a dot) in
##                     block compression, with smaller copies: does reading less memory make the frame faster? Compresses fast, not finely: not a look to keep
##   aniso_off         (default off; the same question) every picture read once where the ground is seen slantwise, not up to four times (blurs it far off: not a look to keep)
##   overdraw          (default off; a question for the bench) the picture as Godot's overdraw view: every thing's triangles, none of its shading
##   light_only        (default off; the same question) Godot's lighting view: every thing in one plain white material under the same sun and shadows
##   eye_reef_coarse   (default off; a question for the bench) the eye too sees every coral two levels coarser: are the many small triangles what costs?
##   eye_fish_coarse   (default off; the same question) the eye too sees the simple fish of about 100 triangles
##   sea_cull          (default on) the sea is not drawn when the picture cannot hold it (SeaSurface.out_of_view); off = always drawn
##   lod_by_render     (default on) a mesh's level of detail is picked for the pixels drawn, not the window's (TestLevel.mesh_detail); off = the window's
##   reef_fine_pick    (default on) the GPU is given only the reef corals its detail windows draw (ReefCell.fine_pick); off = half a metre more of each level
##   sand_levels       (default on) the built floor's sand pieces are drawn at Godot's levels of detail; off = every piece in full
##   sand_bake         (default on) the sand's noise fields from the textures baked at the start; off = hashed for every fragment (as from PR 501 to 23 Dec by mistake)
##   ground_split      (default on) plain sand in programs without the rock, turf, bits and grains (GroundSplit); off = the one big program
##   sand_coarse       (default off; a question for the bench) those pieces at Godot's levels 2.5 times coarser
##   grass_tiers       (default on) the seagrass's distance sets; off = every blade to thin_end, then one in 8
##   nocast_reef / nocast_floor / nocast_dress  that lagoon part casts no sun shadow (it still receives them)
##   proxy_cast     every lagoon caster draws its shadow from a coarser LOD of its own mesh (a shadows-only twin, lod_bias 0.25)
##   sun_2split     the sun's shadow in 2 cascades instead of 4 (Performance already uses 2 since 4 Dec)
##   sun_40m        the sun's shadow reaches 40 m instead of 60 m
##   sdfgi_3casc    SDFGI with 3 cascades instead of 4
##   terrain_floor  trial: the sand floor tiles drawn by Terrain3D's clipmap instead (adapters/godot/terrain_floor.gd; Terrain3D's
##                  own default material, so compare against plain_ground for the geometry cost)
extends RefCounted

const NAMES := ["water_small", "tex_packed", "aniso_off", "sand_bake", "ground_split", "sand_coarse", "reef_shadow_copy", "rock_shadow_copy", "shadow_copy_light", "game_steps", "mirror", "mirror_light", "mirror_sand", "fish_once", "eye_reef_coarse", "eye_fish_coarse", "motes", "motes_quads", "snow_far", "world_seen", "eye_veil", "eye_effects", "shade_map", "sea_steps", "fish_far", "far_life", "sun_once", "ao_own_normal", "overdraw", "light_only", "sea_cull", "lod_by_render", "reef_fine_pick", "sand_levels", "grass_tiers", "nocast_reef", "nocast_floor", "nocast_dress", "proxy_cast", "sun_2split", "sun_40m", "sdfgi_3casc", "terrain_floor"]
const SEA := {"sea_flat": 1, "sea_no_slope": 4, "sea_no_above": 8, "sea_no_foam": 16, "sea_no_shafts": 2048, "sea_own_shafts": 16384, "sea_no_image": 4096, "sea_one_facet": 8192}
static var _on := {}
static var _terrain: Node3D = null
const FarLifeS := preload("res://adapters/godot/far_life.gd")
const TerrainFloorS := preload("res://adapters/godot/terrain_floor.gd")

## The switches this build can flip: terrain_floor only when the Terrain3D addon is installed (it is not in the repo), so a
## switch that cannot change anything is never listed (tests/test_test_level.gd L4).
static func names() -> Array:
	return NAMES.filter(func(n): return n != "terrain_floor" or ClassDB.class_exists("Terrain3D")) + SEA.keys()

static func is_on(n: String) -> bool:
	if n == "mirror": return SeaMirror.ON and SeaMirror.SHOW
	if n == "mirror_light": return SeaMirror.LIGHT
	if n == "mirror_sand": return SeaMirror.SAND_FP > 0.0
	if n == "motes_quads": return Motes.QUADS
	if n == "fish_far": return FishSchool.FAR_PX.x > 0.0
	if n == "far_life": return FarLifeS.ON
	if n == "ground_split": return _on.get(n, GroundSplit.ON)
	if n == "sun_once": return SunScreenEffect.ON
	if n == "ao_own_normal": return _on.get(n, CortaoEffect.OWN_NORMAL)
	return _on.get(n, n in ["reef_shadow_copy", "sand_bake", "sand_levels", "grass_tiers", "game_steps", "fish_once", "motes", "snow_far", "world_seen", "eye_veil", "eye_effects", "shade_map", "sea_steps"] or (n in ["rock_shadow_copy", "shadow_copy_light"] and ShadowCopy.on) or (n == "sea_cull" and SeaSurface.cull_out) or (n == "lod_by_render" and TestLevel.lod_by_render) or (n == "reef_fine_pick" and ReefCell.fine_pick))   # today's defaults

static var _whole := {}      # water_small: material -> the program it came with
static func _small_water(wr, on: bool) -> void:
	if not on:
		for m in _whole: m.shader = _whole[m]
		_whole = {}; return
	for m: ShaderMaterial in [wr.under_mat, wr._surface.under_mat if wr._surface else null]:
		if m != null and m.shader.resource_path.get_file() in ["underwater_view.gdshader", "sea_under.gdshader"] and not _whole.has(m): _whole[m] = m.shader; m.shader = small_water(m.shader)

static func small_water(s: Shader) -> Shader:
	var code := s.code
	for q in [["sea_waves", "global uniform int sea_prof;", "const int sea_prof = 0;"], ["god_rays", "	return god_rays(cam, dir, L, frag, frame8);", "	return vec3(0.0);"]]:
		var inc := '#include "res://look/%s.gdshaderinc"' % q[0]; var t := FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % q[0])
		assert(code.contains(inc) and t.contains(q[1]), "water_small: %s has changed" % q[0]); code = code.replace(inc, t.replace(q[1], q[2]))
	var o := Shader.new(); o.code = code.replace("if (lens_open > 0.0 &&", "if (false &&").replace("god_k > 1.5", "false").replace("god_k < 1.5", "true"); return o

static var _plain := []      # tex_packed: [material, its uniform, the texture it came with]

static func _pack_textures(root: Node, on: bool) -> void:
	if not on:
		for r in _plain: r[0].set_shader_parameter(r[1], r[2])
		_plain = []; return
	var small := {}; var seen := {}; var mb := 0.0
	for g: GeometryInstance3D in _geoms(root):
		var ms := [g.material_override, g.material_overlay]; var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = g.mesh; for i in g.get_surface_override_material_count(): ms.append(g.get_surface_override_material(i))
		elif g is MultiMeshInstance3D and g.multimesh: mesh = g.multimesh.mesh
		if mesh: for i in mesh.get_surface_count(): ms.append(mesh.surface_get_material(i))
		for m in ms:
			if not m is ShaderMaterial or m.shader == null or seen.has(m): continue
			seen[m] = true
			for u in m.shader.get_shader_uniform_list():
				var t = m.get_shader_parameter(u.name) if u.type == TYPE_OBJECT else null
				if not (t is ImageTexture or t is CompressedTexture2D) or t.get_width() * t.get_height() < 1 << 20 or small.get(t, true) == null: continue
				if not small.has(t):
					var img: Image = t.get_image()
					if img == null or not img.get_format() in [Image.FORMAT_L8, Image.FORMAT_RGB8, Image.FORMAT_RGBA8]: small[t] = null; continue
					mb += t.get_width() * t.get_height() * 5.33 / 1e6; img.clear_mipmaps(); img.generate_mipmaps(); img.compress(Image.COMPRESS_S3TC); small[t] = ImageTexture.create_from_image(img)
				_plain.append([m, u.name, t]); m.set_shader_parameter(u.name, small[t])
	print("tex_packed: %d pictures in %d places, %.0f MB before" % [small.values().filter(func(v): return v != null).size(), _plain.size(), mb])

static func _part_nodes(lvl, part: String) -> Array:
	var out := []
	for c in lvl._lagoon_parts(part): out.append_array(_geoms(c))
	return out

static func _geoms(root: Node) -> Array:
	var out := []
	if root is GeometryInstance3D: out.append(root)
	for g in root.find_children("*", "GeometryInstance3D", true, false): out.append(g)
	return out

static func set_lever(lvl, n: String, on: bool) -> void:
	if on == is_on(n): return
	_on[n] = on
	var wr = lvl.game.world_root
	if SEA.has(n):
		var bits := int(OS.get_environment("AO_SEA_PROF"))
		for k: String in SEA: if _on.get(k, false): bits |= SEA[k]
		RenderingServer.global_shader_parameter_set("sea_prof", bits); return
	match n:
		"motes_quads":
			Motes.QUADS = on
			for m: Motes in lvl.find_children("*", "Motes", true, false): m.set_quads(on)
		"reef_shadow_copy":
			var reef = lvl.game.lagoon.get_node_or_null("Reef")
			if reef: reef.set_shadow_copy(on)
		"rock_shadow_copy":
			for c in lvl._lagoon_parts("lagoon_dress"): ShadowCopy.set_all(c, on)
		"shadow_copy_light":
			for c in lvl._lagoon_parts("lagoon_dress"): ShadowCopy.set_light(c, on)
		"game_steps": lvl.game.clock.paused = not on
		"world_seen":      # (the sun stands on SUN_LAYER, and so do the reef's corals that the mirror shall not see: neither is left)
			var eye: Camera3D = lvl.get_viewport().get_camera_3d()
			if not on: eye.set_meta("lever_mask", eye.cull_mask); eye.cull_mask = 1 << (SeaFloorMap.EYE_LAYER - 1)
			elif eye.has_meta("lever_mask"): eye.cull_mask = eye.get_meta("lever_mask"); eye.remove_meta("lever_mask")
		"eye_veil":
			var eye: Camera3D = lvl.get_viewport().get_camera_3d(); var bit := 1 << (SeaFloorMap.EYE_LAYER - 1)
			eye.cull_mask = eye.cull_mask | bit if on else eye.cull_mask & ~bit
			if eye.has_meta("lever_mask"): eye.set_meta("lever_mask", eye.get_meta("lever_mask") | bit if on else eye.get_meta("lever_mask") & ~bit)
		"eye_effects":
			for e: CompositorEffect in lvl.find_children("*", "WorldEnvironment", true, false)[0].compositor.compositor_effects:
				if not on: e.set_meta("lever_was", e.enabled); e.enabled = false
				elif e.has_meta("lever_was"): e.enabled = e.get_meta("lever_was"); e.remove_meta("lever_was")
		"shade_map":
			for m: MoverShade in lvl.find_children("*", "MoverShade", true, false):
				for v: SubViewport in m._vps: v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		"sea_steps":
			for f: FftSea in lvl.find_children("*", "FftSea", true, false): f.set_process(on)
		"fish_far": FishSchool.FAR_PX = Vector2(45.0, 24.0) if on else Vector2.ZERO
		"far_life": FarLifeS.ON = on
		"sun_once": SunScreenEffect.ON = on
		"ao_own_normal": wr.cortao_fx.own_normal = on
		"overdraw": lvl.get_viewport().debug_draw = Viewport.DEBUG_DRAW_OVERDRAW if on else Viewport.DEBUG_DRAW_DISABLED
		"light_only": lvl.get_viewport().debug_draw = Viewport.DEBUG_DRAW_LIGHTING if on else Viewport.DEBUG_DRAW_DISABLED
		"mirror": SeaMirror.SHOW = on
		"mirror_sand": SeaMirror.SAND_FP = 0.09 if on else 0.0
		"mirror_light": 
			SeaMirror.LIGHT = on; ReefCell.set_mirror(lvl, on)
			for g in lvl.find_children("*", "GrassField", true, false): g.set_mirror(on)
		"eye_reef_coarse": ReefCell.set_mirror(lvl, ReefCell.mirror_copy, on)
		"eye_fish_coarse": FishSchool.eye_plain = on
		"fish_once":
			for f in lvl.find_children("*", "FishSchool", true, false):
				if f._shadow != null and f._shadow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: f._shadow.visible = not on
		"sea_cull": SeaSurface.cull_out = on
		"lod_by_render": TestLevel.lod_by_render = on; lvl.mesh_detail()
		"reef_fine_pick":
			ReefCell.fine_pick = on
			for c: ReefCell in lvl.reef_cells: c.pick_now(c._last_eye, c._view())
		"sand_levels":
			for g: GeometryInstance3D in _part_nodes(lvl, "lagoon_floor"): g.lod_bias = 1.0 if on else 1000.0
		"water_small": _small_water(lvl.game.world_root, on)
		"aniso_off": lvl.get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED if on else ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level")
		"tex_packed":
			_pack_textures(lvl.game, on)
			if lvl.game.sand_split: lvl.game.sand_split.same()
		"sand_bake":
			_on["ground_split"] = is_on("ground_split")      # what was asked of the split, before it is put aside with the bake: else it never came back
			lvl.game.set_sand_bake(on)
			if lvl.game.sand_split: GroundSplit.ON = on and is_on("ground_split"); lvl.game.sand_split.same(); lvl.game.sand_split.pick()      # (the split sand lives on the bake)
		"ground_split":
			GroundSplit.ON = on
			if lvl.game.sand_split: lvl.game.sand_split.pick()
		"sand_coarse":
			for g: GeometryInstance3D in _part_nodes(lvl, "lagoon_floor"): g.lod_bias = 0.4 if on else 1.0
		"grass_tiers":
			if lvl.grass: lvl.grass.set_tiers(on)
		"nocast_reef", "nocast_floor", "nocast_dress":
			var part: String = {"nocast_reef": "lagoon_reef", "nocast_floor": "lagoon_floor", "nocast_dress": "lagoon_dress"}[n]
			for g: GeometryInstance3D in _part_nodes(lvl, part):
				if on:
					g.set_meta("lever_cast", g.cast_shadow); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif g.has_meta("lever_cast"):
					g.cast_shadow = g.get_meta("lever_cast"); g.remove_meta("lever_cast")
		"proxy_cast":
			var all := []
			for p in ["lagoon_reef", "lagoon_floor", "lagoon_dress"]: all.append_array(_part_nodes(lvl, p))
			for g in all:
				if not g is MeshInstance3D: continue
				var mi := g as MeshInstance3D
				if on:
					if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON: continue
					var tw := MeshInstance3D.new(); tw.name = "ShadowTwin"; tw.mesh = mi.mesh; tw.skeleton = NodePath()
					tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; tw.lod_bias = 0.25
					mi.add_child(tw); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("lever_twin", tw)
				elif mi.has_meta("lever_twin"):
					(mi.get_meta("lever_twin") as Node).queue_free(); mi.remove_meta("lever_twin")
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		"sun_2split":
			var two: bool = on or lvl.preset == "performance"   # off = back to the preset's own count (Performance 2, Quality 4)
			wr.light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if two else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		"sun_40m":
			wr.light.directional_shadow_max_distance = 40.0 if on else 60.0
		"terrain_floor":
			_terrain_set.call_deferred(lvl, on)   # on the main thread (the runner flips switches from a frame callback)
		"sdfgi_3casc":
			wr.env.sdfgi_cascades = 3 if on else 4

static func _terrain_set(lvl, on: bool) -> void:
	var tiles := _part_nodes(lvl, "lagoon_floor").filter(func(g): return g is MeshInstance3D)
	if on and _terrain == null:
		_terrain = TerrainFloorS.make(lvl.game, lvl.get_viewport().get_camera_3d())
		if _terrain == null: push_error("terrain_floor: Terrain3D not installed"); _on["terrain_floor"] = false; return
		await lvl.get_tree().process_frame
		print("TERRAIN FLOOR ", TerrainFloorS.fill(_terrain, tiles))
	if _terrain: _terrain.visible = on
	for g in tiles: g.visible = not on

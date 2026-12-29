## Key frame stage 0.1.0 (key frame lead, 22 Dec 2026): a Blender key frame built in the game's own water, light and shaders, from the same camera,
## so the two pictures can be laid side by side (Gary 22 Dec: the locked garden in Godot, same camera, girl, fish and corals).
## Built on tools/stage.gd (its levers, its LIVE orders). The scene comes from a pack: <PACK>/scene.json (camera, sun, places) + mesh/*.glb.
##   PACK=dir            plans/look/dream_dec22/garden_pack
##   SWAP=file.json      a game asset in the place of a Blender piece: {"piece name": "/abs/….glb"}, or with its own far levels as the hero corals list
##                       them: {"piece name": {"piece": "kf_…", "fit": 1.0, "start_m_at_scale_1": [0, 3, …], "triangles": [16000, …]}} with the files <piece>.glb,
##                       <piece>_l1.glb … in SWAP_DIR (res://assets/world/lagoon_keyframe)
##   GIRL=file.bin       the girl in her own skin, hair and suit shader instead of the pack's plain paint: her pieces as girl_design_server.gd reads them
##                       (y up, one pose), with girl_design.gdshader and film.gd (her visor) beside the file; she stands where the pack has her
##                       with a girl_eye.gdshader beside it too (23 Dec on) film.gd dresses her itself, as on her maker's own server; lamp.txt is read for every picture
##                       A grown rock ("piece": "v8_head_…") comes from the game's own rocks with its maps and the rock shader, whatever SWAP_DIR is.
##                       Several lists: SWAP=a.json,b.json. An entry with a "kind" is soft life (adapters/godot/soft_life.gd), drawn at rest.
##   SAND=game           the picture's ground wears the game's own sand (0 = its own vertex colours; lag = the same, with the coarse shell sand its mesh carries, garden_sand.py --lag); a mesh/sand.json beside the ground wins over both
##   PLANTS=game         the picture's ribbon plants as the game's own grass (world_dress/garden_plants.bin, GrassField.open_beds)
##   CAMS=key            the picture's camera; key+walk = two steps to the side as well (a frame that only works from one spot is not finished);
##                       name/x/y/z/to x/to y/to z/view angle = a swimmer's place, in the picture's frame (y away, z up)
##   FAR_LIFE=file.json  far groups of fish (adapters/godot/far_life.gd), as world_dress/calm_garden_far_life.json; read again for every order; CAMS=key+nofar = without them
##   PASSES=1            beside each picture its passes from the game itself: depth, normal (_passes)
## The surface of the picture is laid on the game's still water, so depth, light loss and the surface overhead are the game's own.
## The garden's light in levers (tools/water_levers.gd): BOX=garden:cdom=.05,warm=3,con=1.45,sat=1.42,feye=.95,sglow=.8,sbase=1.25
## Run: STAGE=pack PACK=… OUT=/tmp/kf W=1440 HH=810 LEVELS=0 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/keyframe_stage.gd
extends "res://tools/stage.gd"

var pack := ""
var scene := {}
var lift := 0.0            # picture z -> world y: the picture's surface on the game's
var view := []             # [from, to, vertical field of view]
var swaps := {}
var levels := {}           # piece -> triangles of the piece and of its far levels
var seen_from := Vector3.ZERO   # from where the far levels are chosen: the picture's own place while the scene is built, then each camera's
var standing := []         # what has far levels: [its level from the eye, stands it at a level and gives its nodes, that level, those nodes]

func g(v: Array) -> Vector3: return Vector3(v[0], v[2] + lift, -v[1])   # picture frame (x right, y away, z up) -> world

func _place(what: String) -> void:
	if what != "pack": await super(what); return
	pack = _env("PACK"); scene = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("scene.json")))
	for f in _env("SWAP").split(",", false): swaps.merge(JSON.parse_string(FileAccess.get_file_as_string(f)))
	lift = wr.water.level - float(scene.water.depth_m)
	wr.floor_y = lift   # or the surface overhead takes this floor for the open sea's and fades to one flat blue
	# LIGHT=garden_keyframe: the light a level's manifest gives (world_dress/<name>.json: "light", "sun", "water"), as the game sets it; else the levers' own
	var says := {}
	if _env("LIGHT") != "": says = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/%s.json" % _env("LIGHT"))); WorldRoot.set_light(says, Transform3D(Basis.IDENTITY, Vector3(0.0, lift, 0.0)), self)
	else: SunMap.set_level({"base": 1.0, "waves": 0.0}, Transform3D.IDENTITY, self)   # no gathered patches: under a clear sky they read as clouds (Gary 22 Dec 22:08Z)
	var c: Dictionary = scene.camera; var ax: Array = c.axes_columns_right_up_back; var from := g(c.position)
	view = [from, from - Vector3(ax[0][2], ax[2][2], -ax[1][2]), rad_to_deg(2.0 * atan(float(c.tan_half_height)))]; seen_from = from
	var t: Array = scene.sun.to_sun_in_water; _sun(Vector3(t[0], t[2], -t[1]).normalized())
	# the level's own word on it wins over the picture's: "sun": {"turn"} = how the place lies, "moment": {"hour", "clock"} = when the picture is taken (clock: the sea's, s; found with tools/light_truth/coral_light.py moment)
	wr.hours = float(says.get("moment", {}).get("hour", wr.hours)); moment = float(says.get("moment", {}).get("clock", -1.0))
	var h := Node3D.new(); root.add_child(h); _build(h); _tick("built")
	if _env("PLANTS") == "game": await _plants(h)
	sets = [h]; names = ["garden"]; focus = view[1]; size = 1.0
	await physics_frame

func _sun(w: Vector3) -> void:
	## the hour and the way the site faces that put the sun, seen from under the water, where the picture has it (w points to it, in the water)
	var ah := Vector2(w.x, w.z) * 1.333; var a := Vector3(ah.x, sqrt(maxf(1.0 - ah.length_squared(), 0.0)), ah.y); var best := 9.0; var hour := 12.0; var yaw := 0.0
	for i in 61:
		var e := absf(SkyClock.sky_state(12.0 + i * 0.1, 0.0).sun.dir.z - a.y)
		if e < best: best = e; hour = 12.0 + i * 0.1
	best = 9.0
	for y in 180:
		var e := WorldRoot.to_godot(SkyClock.sky_state(hour, y * 2.0).sun.dir).angle_to(a)
		if e < best: best = e; yaw = y * 2.0
	wr.hours = hour; wr.noon_yaw = yaw; print("STAGE sun: hour %.1f, site turned %.0f, off by %.1f degrees" % [hour, yaw, rad_to_deg(best)])

const SWAP_AXES := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))   # z up -> y up: (x, y, z) -> (x, z, -y)

func _at_place(m: Array) -> Transform3D:
	## a place of the pack (3 x 4, row major, z up) for a file that is already y up
	var b := Basis(Vector3(m[0], m[4], m[8]), Vector3(m[1], m[5], m[9]), Vector3(m[2], m[6], m[10]))
	return Transform3D(SWAP_AXES * b * SWAP_AXES.inverse(), g([m[3], m[7], m[11]]))

func _paint(rough := 0.75, both_sides := false, macro := false) -> ShaderMaterial:
	## the seabed shader with its per-thing settings made plain ones: five thousand single things overflow the engine's table for them
	var code := FileAccess.get_file_as_string("res://look/seabed_surface.gdshader")
	for f in ["reef_window", "sediment_skirt"]:
		var inc := '#include "res://look/%s.gdshaderinc"' % f; code = code.replace(inc, FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % f) + "\n//")
	var sh := Shader.new(); sh.code = code.replace("instance uniform", "uniform")
	if not macro: sh.code = sh.code.replace("UV.x > 0.0", "false")   # the pack's coral has no macro skin; a UV there is a fish's
	if both_sides:   # half of the girl's pieces are inside out (jacket, brows, lashes, patch): Blender draws both faces, the game only the outer one
		var at := sh.code.find("void fragment() {"); var end := sh.code.find("void light() {")
		sh.code = sh.code.left(at).replace("cull_back", "cull_disabled") + "void fragment() {\n\tvec3 wn_seen = FRONT_FACING ? wnorm : -wnorm;" + sh.code.substr(at + 17, end - at - 17).replace("wnorm", "wn_seen") + sh.code.substr(end)
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("roughness_base", rough); return m

## The fish wear the maker's textures (the pack carries only vertex colour, white on them) in the game's own fish shader.
const CREATURES := "res://assets/creatures/"
const COATS := {"hero": "snapper_near_with_textures.glb", "snaps": "snapper_near_with_textures.glb", "clown": "clownfish_near_with_textures.glb", "serg": CREATURES + "abudefduf_vaigiensis/fish.glb",
	"school": CREATURES + "caranx_melampygus_nemo/fish_LOD1.glb"}
const NEWER := {"serg": "sergeant_with_textures.glb"}      # stands in the pack once its small school wears the maker's newer fish (tools/keyframe_fish.py ... sergeant)
const COAT_OF := {"body": ["body_near", "body"], "fish": ["body_far"], "eye_iris": ["eye"], "eye_cornea": ["cornea"], "fin": ["fins"], "teeth": ["interior"]}
const FLESHED := ["hero", "snaps", "clown"]      # near fish of the maker: their fins say where they are flesh (vertex colour R, tools/keyframe_fish.py keeps it)
var coats := {}            # file -> {material name: the game's material}

## The snappers' and clownfish's eyes carry the game's eye frame (tools/keyframe_fish.py), so they get its clear dome and the light mirrored in it, as in a swimming school.
func _eye_dome(src: Material, sm: ShaderMaterial, group: String) -> void:
	var d: Dictionary = load("res://fish/creature_school_mesh.gd")._dome(src) if src.resource_name == "eye" and group in ["hero", "snaps", "clown"] else {}
	if not d.is_empty(): load("res://fish/creature_school_mesh.gd").dome_uniforms(sm, d)

func _coat(group: String, piece: String) -> Material:
	if not COATS.has(group): return null
	var file: String = COATS[group]; var newer := NEWER.has(group) and FileAccess.file_exists(pack.path_join(NEWER[group]))
	if newer: file = NEWER[group]
	if not coats.has(file):
		coats[file] = {}; var sc: Node = (load(file) as PackedScene).instantiate() if file.begins_with("res://") else GlbLoader.load_scene(pack.path_join(file), true)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(s)
				if m and not coats[file].has(m.resource_name):
					var sm: ShaderMaterial = load("res://fish/creature_school_mesh.gd").creature_material(m); coats[file][m.resource_name] = sm; _eye_dome(m, sm, group)
					if m.resource_name == "fins" and FLESHED.has(group): load("res://fish/creature_school_mesh.gd").flesh_uniforms(sm, m, true)
		if FLESHED.has(group) and coats[file].has("body_near"): load("res://fish/creature_school_mesh.gd").flesh_like(coats[file].fins, coats[file].body_near)      # a fin's foot is lit as the skin beside it, as in a school
		if newer: load("res://fish/creature_school_mesh.gd").flesh_uniforms(coats[file].fins, null, false); load("res://fish/creature_school_mesh.gd").flesh_like(coats[file].fins, coats[file].body)      # and at a school's middle level
		if FLESHED.has(group) and coats[file].has("body_near"):      # the flank shows through the clear web of a side fin (_flanks says where)
			var own: ShaderMaterial = coats[file].fins; own.set_shader_parameter("under_seen", 1.0); own.set_shader_parameter("fin_shows", load("res://fish/creature_school_mesh.gd").FIN_SHOWS)
			own.set_shader_parameter("under_tex", coats[file].body_near.get_shader_parameter("albedo_tex"))
		sc.free()
	for k in COAT_OF: if piece.begins_with(k): for n in COAT_OF[k]: if coats[file].has(n): return coats[file][n]
	push_error("STAGE: no coat for %s in %s (%s)" % [piece, file, coats[file].keys()]); return null

## A near fish's clear fins lie over the finished picture, as in a school. A posed fish has no other level to go over into, so they are clear at any size.
func _clear_fins(group: String, long: float) -> void:
	var fins: ShaderMaterial = coats[COATS[group]].get("fins"); if fins == null or fins.next_pass != null or fins.get_shader_parameter("fin_see") == null or float(fins.get_shader_parameter("fin_see")) <= 0.0: return
	fins.set_shader_parameter("fin_through_px", 1.0); load("res://fish/creature_school_mesh.gd").through_material(fins, long)

func _parts(file: String, tangents := false) -> Array:
	## [mesh, its place in the file] for everything drawn in a file
	var out := []; var sc := GlbLoader.load_scene(file, tangents)
	if sc == null: push_error("STAGE: no file " + file); return out
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		if "_COL" in String(mi.name) or String(mi.name).ends_with("_TRI"): continue   # a game piece carries its collision shapes
		var x: Transform3D = mi.transform; var q: Node = mi.get_parent()
		while q != null and q is Node3D and q != sc: x = q.transform * x; q = q.get_parent()
		out.append([mi.mesh, x])
	sc.free(); return out

func _start(starts: Array, far: float) -> int:   # the last level whose distance has begun (m at scale 1)
	for l in range(starts.size() - 1, 0, -1): if far >= float(starts[l]): return l
	return 0

## The sun's shadow of a thing comes from a lighter form of it: CAST levels coarser (1), one more where it stands under 160 pixels wide. CAST=0 = each thing throws its own.
## (found by "Research how engines render huge forests"; the garden 11.9 -> 8.9 M triangles in all passes, and 1.5 ms less on Gary's M1 Pro, almost the same picture: plans/look/keyframe_in_game/lighter_dec23)
const CAST_SMALL := 160.0
const CAST_BIAS := 0.3      # and the engine's own levels are taken sooner there
func _casts() -> int: return int(_env("CAST", "1"))
func _cast_light(h: Node3D, mi: MeshInstance3D, l: int, forms: Dictionary, steps: Array, file: String, t: Transform3D, rock: bool) -> MeshInstance3D:
	if rock: ShadowCopy.give(mi, ShadowCopy.make(mi.mesh, t.basis.x.length())); return null   # the game's own way for its rocks (world_dress/shadow_copy.gd)
	var to := l if steps.size() < 2 else mini(l + _casts() + (1 if _wide(t, mi.mesh) < CAST_SMALL else 0), steps.size() - 1)
	if not forms.has(to): forms[to] = _parts(file.trim_suffix(".glb") + "_l%d.glb" % to)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _caster_of(h, mi.mesh if to == l else forms[to][0][0], mi.transform if to == l else t * forms[to][0][1], mi.material_override)

func _caster_of(h: Node3D, mesh: Mesh, at: Transform3D, m: Material) -> MeshInstance3D:
	var c := MeshInstance3D.new(); c.mesh = mesh; c.transform = at; c.material_override = m; c.lod_bias = CAST_BIAS; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; h.add_child(c); return c

func _wide(t: Transform3D, m: Mesh) -> float:   # pixels, in a picture 810 high
	var r := 0.5 * (t.basis * m.get_aabb().size).length()
	return 2.0 * r / maxf(t.origin.distance_to(seen_from) - r, 0.3) * 810.0 / (2.0 * tan(deg_to_rad(view[2]) * 0.5))

func _level(steps: Array, tall: float, far: float) -> int:
	## the coarsest level that still has a triangle for every 11 pixels or so of the square the thing covers (FINE=2: twice as many)
	var px := tall / maxf(far - 0.5 * tall, 0.3) * float(_env("HH", "540")) / (2.0 * tan(deg_to_rad(view[2]) * 0.5)); var want := 0.0875 * px * px * float(_env("FINE", "1"))
	for l in range(steps.size() - 1, 0, -1): if float(steps[l]) >= want: return l
	return 0

## roughness, sheen, skin, cornea of each kind of her pieces (the girl thread's table, plans/girl_body/redesign_dec22/src/girl_design_server.gd)
const GIRL_KIND := {"skin": [0.60, 0.10, 1.0, 0.0], "eye": [0.12, 0.8, 0.0, 1.0], "matte": [0.9, 0.0, 0.0, 0.0], "hair": [0.55, 0.35, 0.0, 0.0],
	"suit": [0.80, 0.18, 0.0, 0.0], "shell": [0.60, 0.30, 0.0, 0.0], "light": [0.40, 0.4, 0.0, 0.0]}
var lamps := []            # the lamp in her visor, and
var kinds := {}            # her materials by kind, when the stage dresses her itself
var her: Node3D = null   # the girl built by her maker's own hook (film.gd)
var _shaders := {}
func _shader(code: String) -> Shader:   # one compiled shader per text, as in girl_design_server.gd
	if not _shaders.has(code): var sh := Shader.new(); sh.code = code; _shaders[code] = sh
	return _shaders[code]
func _b() -> Transform3D: return her.global_transform

## Her version of 23 Dec and later (a girl_eye.gdshader lies beside the file): built as girl_design_server.gd builds her, and dressed by her maker's own hook,
## film.gd (glass, eyes, single hairs, light through skin, the lamp in her visor), so a new version drops in with its own numbers and none are kept here.
func _girl_by_hook(h: Node3D, file: String, at: Transform3D) -> void:
	var dir := file.get_base_dir() + "/"; her = Node3D.new(); her.name = "Her"; h.add_child(her); her.transform = at
	var hook := GDScript.new(); hook.source_code = FileAccess.get_file_as_string(dir + "film.gd").replace("/home/user/gd/srv/", dir); hook.reload(); hook.run(self)
	var dress: Callable = get_meta("filmc"); node_added.disconnect(dress)   # handed each of her pieces below, and nothing else of the garden
	var code := FileAccess.get_file_as_string(dir + "girl_design.gdshader"); var cast := ShaderMaterial.new(); cast.shader = _shader(code.replace("cull_back", "cull_front").replace("NORMAL * 0.009", "NORMAL * 0.001"))
	var f := FileAccess.open(file, FileAccess.READ); var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	for p in head:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(int(p.n) * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(int(p.n) * 12).to_vector3_array()
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(int(p.n) * 16).to_float32_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.t) * 12).to_int32_array()
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var far := mesh; var coarse := f.get_buffer(int(p.get("s", 0)) * 12).to_int32_array()   # a coarser form for her shadow
		if not coarse.is_empty(): a[Mesh.ARRAY_INDEX] = coarse; far = ArrayMesh.new(); far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.name = p.name; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new(); m.shader = _shader(code); mi.material_override = m; var k: Array = GIRL_KIND[p.kind]
		for i in 4: m.set_shader_parameter(["rough_v", "sheen_k", "skin_v", "cornea"][i], k[i])
		m.set_shader_parameter("wrap_k", 0.25); m.set_shader_parameter("caustic_strength", 1.0); her.add_child(mi); dress.call(mi)
		var c := MeshInstance3D.new(); c.mesh = far; c.name = str(p.name) + "_shadow"; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; c.material_override = cast; her.add_child(c); dress.call(c)

func _her_lamp() -> void:   # lamp.txt is read again for every picture, so her visor's lamp can be tried in a stage that is up: energy ... the far end's share (9th)
	if her == null and kinds.is_empty(): return
	var t := FileAccess.get_file_as_string(_env("GIRL").get_base_dir().path_join("lamp.txt")).split_floats(" ", false); var n := 0
	for l in lamps if her == null else her.get_children(): if l is OmniLight3D: l.light_energy = t[0] * (1.0 if n == 0 else t[8]); n += 1
	# look.txt beside it: "hair skin_shine 1.3" a line = one setting of one kind of her materials (GIRL_KIND; "all" = every kind), for a try in the stage that is up
	var look := _env("GIRL").get_base_dir().path_join("look.txt"); if not FileAccess.file_exists(look): return
	for line in FileAccess.get_file_as_string(look).split("\n", false):
		var w := line.split(" ", false); if w.size() < 3: continue
		for k in kinds: if w[0] in [k, "all"]: kinds[k].set_shader_parameter(w[1], float(w[2]) if w.size() < 5 else Vector3(float(w[2]), float(w[3]), float(w[4])))

## FISH_LOOK=file.txt: "hero body_near cl_flesh 1" a line = one value of the fish shader on one kind of fish (a key of COATS) and one of its materials ("all" = body and fins);
## read again for every picture, so the fish's light can be tried in a stage that is up.
func _fish_look() -> void:
	if _env("FISH_LOOK") == "": return
	for line in FileAccess.get_file_as_string(_env("FISH_LOOK")).split("\n", false):
		var w := line.split(" ", false)
		if w.size() < 4 or not coats.has(COATS.get(w[0], "")): continue
		for n in coats[COATS[w[0]]]:
			if n != w[1] and not (w[1] == "all" and (String(n).begins_with("body") or String(n).begins_with("fins"))): continue
			for q in load("res://fish/creature_school_mesh.gd").materials_of(coats[COATS[w[0]]][n]): ProgramFit.set_value(q, w[2], float(w[3]))
			print("STAGE fish ", n, " ", w[2], " ", w[3])

func _girl(h: Node3D, file: String, at: Transform3D) -> void:
	if FileAccess.file_exists(file.get_base_dir().path_join("girl_eye.gdshader")): _girl_by_hook(h, file, at); return
	var code := FileAccess.get_file_as_string(file.get_base_dir().path_join("girl_design.gdshader"))
	var skin := Shader.new(); skin.code = code; var cast := Shader.new(); cast.code = code.replace("cull_back", "cull_front").replace("NORMAL * 0.009", "NORMAL * 0.001")
	var glass := GDScript.new(); glass.source_code = FileAccess.get_file_as_string(file.get_base_dir().path_join("film.gd")); glass.reload()
	var air := Shader.new(); air.code = glass.get_script_constant_map().CODE; var films := {}   # the dome fades out before it meets the bands; the bubbles are clear with a bright rim
	for k in ["film", "film_b", "film_rim", "bubbles", "cornea"]:
		var m := ShaderMaterial.new(); m.shader = air; m.render_priority = 3; films[k] = m   # over the underwater view
	films.film.set_shader_parameter("faded", 1.0); films.bubbles.set_shader_parameter("base", 0.10); films.bubbles.set_shader_parameter("edge", 0.95); films.bubbles.set_shader_parameter("power", 1.8)
	films.film_b.set_shader_parameter("base", 0.05); films.film_b.set_shader_parameter("edge", 0.7); films.film_b.set_shader_parameter("power", 1.8)   # her breath, a few pixels wide: with the big glass's thin rim it broke into dashes (blind judges, 24 Dec)
	films.film_rim.set_shader_parameter("base", 0.16); films.film_rim.set_shader_parameter("edge", 0.85); films.film_rim.set_shader_parameter("power", 1.6)   # the rounded edge of the glass
	for v in [["faded", 1.0], ["spot", 0.0], ["base", 0.0], ["edge", 0.16], ["power", 4.0]]: films.cornea.set_shader_parameter(v[0], v[1])   # the clear dome over her iris
	var caster := ShaderMaterial.new(); caster.shader = cast
	for k in GIRL_KIND:
		var m := ShaderMaterial.new(); m.shader = skin; kinds[k] = m; var v: Array = GIRL_KIND[k]
		for i in 4: m.set_shader_parameter(["rough_v", "sheen_k", "skin_v", "cornea"][i], v[i])
	var f := FileAccess.open(file, FileAccess.READ); var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	for p in head:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(int(p.n) * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(int(p.n) * 12).to_vector3_array()
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(int(p.n) * 16).to_float32_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.t) * 12).to_int32_array()
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var caster_idx := f.get_buffer(int(p.get("s", 0)) * 12).to_int32_array()   # a coarser form for her shadow
		if p.name == "lampspot":   # a small shadowless lamp inside her visor; the marker triangle knows which way her face looks (lamp.txt: energy, m in front, m up, reach)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var t := FileAccess.get_file_as_string(file.get_base_dir().path_join("lamp.txt")).split_floats(" ", false)
			var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.97, 0.93); lamp.light_specular = 0.0; lamp.omni_attenuation = 0.7; lamp.light_energy = t[0]; lamp.omni_range = t[3]
			lamp.position = at * (v[0] + (v[1] - v[0]).cross(v[2] - v[0]).normalized() * t[1] + (v[2] - v[0]).normalized() * t[2]); h.add_child(lamp); lamps.append(lamp); continue
		if String(p.name).begins_with("strands"):   # single hairs: a shader of their own, and they throw their own fine shadow
			var hs := Shader.new(); hs.code = FileAccess.get_file_as_string(file.get_base_dir().path_join("girl_hair.gdshader")); var hm := ShaderMaterial.new(); hm.shader = hs
			hm.set_shader_parameter("rough_v", 0.55); hm.set_shader_parameter("sheen_k", 0.0)
			var hi := MeshInstance3D.new(); hi.mesh = mesh; hi.transform = at; hi.material_override = hm; h.add_child(hi); continue
		var see_through: bool = String(p.name).begins_with("film") or p.name == "bubbles"
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.transform = at; mi.material_override = films["cornea" if "cornea" in p.name else String(p.name).rstrip("01") if "rim" in p.name else p.name if films.has(p.name) else "film_b"] if see_through else kinds[p.kind]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; h.add_child(mi)
		if see_through or p.name == "catch": continue   # glass and the glint in her eye throw no shadow
		# the far side of each closed piece casts her shadow, or the soft sun filter finds the lit skin itself and draws dots on it
		var low := mesh
		if not caster_idx.is_empty():
			var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]; b[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]; b[Mesh.ARRAY_INDEX] = caster_idx
			low = ArrayMesh.new(); low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		var c := MeshInstance3D.new(); c.mesh = low; c.transform = at; c.material_override = caster; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; h.add_child(c)
		if p.name == "hair":   # hair casts from its near side too, 4 mm inside, or the sun creeps in under its edge and draws bright marks on her brow
			var near := Shader.new(); near.code = code.replace("NORMAL * 0.009", "NORMAL * 0.004"); var nm := ShaderMaterial.new(); nm.shader = near
			var c2: MeshInstance3D = c.duplicate(); c2.material_override = nm; h.add_child(c2)

func _soft(h: Node3D, places: Array, swap: Dictionary) -> int:
	## anemones, leathers and pulsing coral in their own shader; the level by metres over size, as the list says
	SoftLife._load(swap.kind)
	for m in SoftLife._mats[swap.kind]: for k in ["lod_a", "lod_b", "pulse_s"]: m.set_shader_parameter(k, 0.0)
	for i in places.size():
		var t := _at_place(places[i])
		_stand(func() -> int:
			var d := t.origin.distance_to(seen_from) / t.basis.x.length()
			if SoftLife._meshes[swap.kind].size() > SoftLife.FILES.size() and d < SoftLife.KINDS[swap.kind].close: return SoftLife.FILES.size()   # its roundest arms
			return _start(swap.start_m_at_scale_1, d),
			_put_soft.bind(h, swap, t, i))
	return places.size()

func _put_soft(l: int, h: Node3D, swap: Dictionary, t: Transform3D, i: int) -> Array:
	var mats: Array = SoftLife._mats[swap.kind]; var out := []
	var mi := MeshInstance3D.new(); mi.mesh = SoftLife._meshes[swap.kind][l]; mi.material_override = mats[l]; mi.transform = t; mi.extra_cull_margin = 0.2; out.append(mi)
	mi.set_instance_shader_parameter("tone", fposmod(i * 0.618, 1.0) - 0.5); mi.set_instance_shader_parameter("shut", 0.0); mi.set_instance_shader_parameter("dye", SoftLife.dye_of(swap.kind, Color(swap.get("dye", "#00000000")))); h.add_child(mi)
	if _casts() > 0 and l != 3 and _wide(t, mi.mesh) < 400.0:   # as in the game its far level throws no shadow; a near one throws that of the next
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if l < 2: var c := _caster_of(h, SoftLife._meshes[swap.kind][1], t, mats[1]); c.extra_cull_margin = 0.2; c.set_instance_shader_parameter("tone", 0.0); c.set_instance_shader_parameter("shut", 0.0); out.append(c)
	return out

## Far levels go by the eye that looks, as in the game: a thing stands at its level for the picture's camera first, and again at another when a camera stands elsewhere
## (without this a swimmer's picture 14 m from the picture's own place showed the corals before it in the forms meant for 14 m)
func _stand(which: Callable, put: Callable) -> int:
	var l: int = which.call(); standing.append([which, put, l, put.call(l)]); return l

func _put(l: int, h: Node3D, what: Dictionary, t: Transform3D) -> Array:
	## one place of a piece at one of its levels: what is drawn, and what throws its shadow
	var forms: Dictionary = what.forms; var out := []
	if not forms.has(l): forms[l] = _parts(String(what.file).trim_suffix(".glb") + "_l%d.glb" % l)
	for q in forms[l]:
		var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = t * q[1]; mi.material_override = what.coat; out.append(mi)
		if what.swapped: mi.set_instance_shader_parameter("skin_kind", CoralSkin.of(String(what.file).get_file()))
		if what.no_shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(mi)
		if _casts() > 0 and what.swapped and not what.no_shadow:
			var c := _cast_light(h, mi, l, forms, what.steps, what.file, t, what.rock)
			if c: out.append(c)
		if what.moves: SeaFloorMap.mark_mover(mi)   # as in the game: what swims is no roof over the reef's light, no stale print on the floor
		if what.ground: mi.set_meta("substrate", "soft"); mi.create_trimesh_collision()   # the picture grows some of its plants in the stone's sand pockets
	return out

func _look_from(from: Vector3) -> void:
	if from.distance_to(seen_from) < 0.05: return
	seen_from = from; var n := 0
	for s in standing:
		var l: int = s[0].call()
		if l == s[2]: continue
		for k in s[3]: k.free()
		s[2] = l; s[3] = s[1].call(l); n += 1
	_flanks(from)
	print("STAGE %d of %d things at another level, seen from here" % [n, standing.size()])

## Where a posed fish looks: "gaze": [to the snout, up], -1 to 1, beside its eyes in the scene's list. The game's own turned eye (creature_school.gdshader eye_gaze), told through a small table of its
## own: 16 rows a way of looking, the first 16 look straight out
var gazes := [Vector2.ZERO]
func _gaze(eye: ShaderMaterial, to: Vector2, drawn: Array) -> void:
	if not gazes.has(to): gazes.append(to)
	var im := Image.create(1, 16 * gazes.size(), false, Image.FORMAT_RGBAF)
	for k in gazes.size(): im.set_pixel(0, 16 * k + 5, Color(gazes[k].x, gazes[k].y, gazes[k].x, gazes[k].y))
	eye.set_shader_parameter("head_tex", ImageTexture.create_from_image(im)); eye.set_shader_parameter("head_on", 1.0); eye.set_shader_parameter("eye_gaze", load("res://fish/creature_school_mesh.gd").EYE_GAZE)
	for mi in drawn: mi.set_instance_shader_parameter("head_row", 16 * gazes.find(to))

## What lies behind each point of a near fish's side fins, seen from here (creature_school_mesh.gd flank_seen; a school finds it by itself, a posed fish is told). A fish's body comes before
## its fins in the scene's list, at the same place. Its other fins are told that nothing lies behind them
const SIDE_FINS := ["fin_pectoral", "fin_pelvic"]
const FLANK_REACH := 0.3      # body lengths
var flanks := []           # [a fin as it stands, its mesh as read, its body]
var skins := []            # the bodies: [mesh, place]
func _flank(piece: String, t: Transform3D, drawn: Array) -> void:
	if piece.begins_with("body"): skins.append([drawn[0].mesh, drawn[0].transform])
	elif piece.begins_with("fin"):
		var skin: Array = []; for s in skins: if s[1].origin.is_equal_approx(t.origin): skin = s
		for mi in drawn: flanks.append([mi, mi.mesh, skin if SIDE_FINS.any(func(k: String) -> bool: return piece.begins_with(k)) else []])

func _flanks(eye: Vector3) -> void:
	var CM := load("res://fish/creature_school_mesh.gd")
	for f in flanks:
		var a: Array = f[1].surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv := PackedVector2Array(); uv.resize(v.size()); uv.fill(Vector2(-1, -1))
		if not f[2].is_empty():
			var b: Array = f[2][0].surface_get_arrays(0); var home: Transform3D = f[2][1].affine_inverse()
			uv = CM.flank_seen(b[Mesh.ARRAY_VERTEX], b[Mesh.ARRAY_TEX_UV], b[Mesh.ARRAY_INDEX], (home * f[0].transform) * v, home * eye, FLANK_REACH * f[2][0].get_aabb().get_longest_axis_size())
		a[Mesh.ARRAY_TEX_UV2] = uv; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); f[0].mesh = m

func _plants(h: Node3D) -> void:
	var gf := GrassField.new(); gf.style = GrassField.STYLES["ribbon"]; h.add_child(gf); gf.lie_with(LagoonCurrent.new()); var none := Node3D.new(); h.add_child(none); gf.adopt(none)
	if not gf.open_beds(Transform3D(Basis.IDENTITY, Vector3(0, lift, 0)), scene.name, "res://world_dress/garden_plants.bin"): push_error("STAGE: the garden's plants did not open"); return
	var n := 0
	while not gf.beds.done() and n < 600: await physics_frame; n += 1
	print("STAGE plants: ", gf.beds.stats)

## The picture's guests alone (the girl and the posed fish), for a picture taken in the level itself (tools/blockout/place_keyframe.gd --cast PACK): h stands
## where the picture's zero lies in the level and looks its way, eye is the camera in the picture's own frame, who = the groups of the scene to stand there
## ("girl" and any of COATS; what lives in the level itself is left out). GIRL=, FISH_LOOK= and LEVELS= as here
func guests(h: Node3D, from: String, eye: Vector3, who: Array) -> void:
	pack = from; scene = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("scene.json")))
	scene.pieces = scene.pieces.filter(func(p: Dictionary) -> bool: return who.has(p.group) if COATS.has(p.group) else String(p.group).begins_with("girl") and who.has("girl"))
	view = [eye, eye, 60.0]; seen_from = eye; _build(h)
	_her_lamp(); _fish_look()

func _build(h: Node3D) -> void:
	var paint := _paint(); var girl := _paint(0.7, true); var grown := _paint(0.85, false, true); var film := StandardMaterial3D.new(); film.albedo_color = Color(0.8, 0.95, 1.0, 0.06); film.roughness = 0.05; film.render_priority = 3   # over the underwater view
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("levels.json"))) if FileAccess.file_exists(pack.path_join("levels.json")) else null
	if table != null and _env("LEVELS") != "0": levels = table; GlbLoader.lods = false   # the pack brings its own far levels (tools/keyframe_levels.py)
	var skip := _env("SKIP").split(",", false); var tris := 0; var n := 0; var whole := 1.0; var reach := float(_env("REACH", "40")); var low := INF; var wide := 0.0
	var rocks := DressCell.new(); rocks.setup(LAYOUT, _env("AO_DRESS_PIECES", PIECES))   # asked only for a rock's material
	var own_girl := _env("GIRL"); var own_sand := _env("SAND") in ["game", "lag"]; var sand_mat: Material = LayeredFloor.with_lag(ground) if _env("SAND") == "lag" else ground; var stamp := pack.path_join("mesh/sand.json")
	if own_sand and FileAccess.file_exists(stamp): sand_mat = LayeredFloor.ground_of(JSON.parse_string(FileAccess.get_file_as_string(stamp)), ground)   # a ground that brings its own settings, as the lagoon's floor does (garden_sand.py --ledge)
	var own_plants := _env("PLANTS") == "game"
	for p in scene.pieces:
		if own_plants and p.group == "grass": continue
		if own_girl != "" and String(p.group).begins_with("girl"):
			if p.piece == "girl_suit": var stand := Node3D.new(); h.add_child(stand); _girl(stand, own_girl, _at_place(p.places[0]))
			# (she stays in Godot's own shadow map: she has casters of her own, and the movers' map, 3 cm a texel, draws dark specks on her carved hair)
			continue
		if skip.has(p.group) or skip.has(p.piece): continue
		var file: String = pack.path_join(p.file); var steps: Array = levels.get(p.piece, []); var starts := []; var fit := 1.0; var swap: Variant = swaps.get(p.piece)
		if swap is String: file = swap; steps = []
		elif swap is Dictionary: file = _env("SWAP_DIR", "res://assets/world/lagoon_keyframe").path_join(swap.piece + ".glb"); steps = swap.triangles; starts = swap.start_m_at_scale_1; fit = swap.fit
		var rock: Material = rocks._baked_material(swap.piece) if swap is Dictionary and rocks._kind(swap.piece) == "rock" else null
		if rock: file = rocks._bake_dir(swap.piece).path_join(swap.piece + ".glb")
		if swap is Dictionary and swap.has("kind"): n += _soft(h, p.places, swap); continue
		var forms := {}      # level -> its parts, read when the first place asks for it
		var coat := _coat(p.group, p.piece)
		var see_through := String(p.group).begins_with("girl_film"); var hers := String(p.group).begins_with("girl")
		var what := {"file": file, "forms": forms, "steps": steps, "swapped": swap != null, "rock": rock != null, "moves": COATS.has(p.group) or hers,
			"coat": film if see_through else rock if rock else coat if coat else girl if hers else grown if swap != null else sand_mat if own_sand and p.group == "sand" else paint,
			"no_shadow": see_through or p.group in ["sand", "school"], "ground": own_plants and (p.group == "sand" or String(p.group).begins_with("stone"))}
		for m in p.places:
			var t := _at_place(m)
			if t.origin.distance_to(view[0]) > reach and p.group == "life": continue
			if not forms.has(0): forms[0] = _parts(file, coat != null or rock != null); whole = forms[0][0][0].get_aabb().get_longest_axis_size() if not forms[0].is_empty() else 1.0
			if FLESHED.has(p.group) and String(p.piece).begins_with("body"): (coat as ShaderMaterial).set_shader_parameter("cl_sheen_end", forms[0][0][0].get_aabb().position.x)      # the wet shine runs out before the tail fin's foot, as in a school
			if fit != 1.0: t.basis = t.basis.scaled_local(Vector3.ONE * fit)
			var tall := whole * t.basis.x.length()
			if FLESHED.has(p.group) and String(p.piece).begins_with("body"): _clear_fins(p.group, tall)
			var l := _stand(func() -> int: return _start(starts, t.origin.distance_to(seen_from) / t.basis.x.length()) if not starts.is_empty() else _level(steps, tall, t.origin.distance_to(seen_from)),
				_put.bind(h, what, t))
			if FLESHED.has(p.group): _flank(String(p.piece), t, standing.back()[3])
			if p.has("gaze"): _gaze(coat, Vector2(p.gaze[0], p.gaze[1]), standing.back()[3])
			n += forms[l].size()
			if p.group == "sand": for q in forms[l]: var box: AABB = t * q[1] * q[0].get_aabb(); low = minf(low, box.position.y); wide = maxf(wide, minf(box.size.x, box.size.z))
			tris += int(steps[l]) if not steps.is_empty() else int(p.triangles_file)
	_flanks(seen_from)
	if wide < 200.0 and wr != null: _sand(minf(lift - 0.6, low - 0.1))   # past the picture's own ground, and under all of it: a ground that falls into the blue must not end on this sheet. A ground 200 m wide or more needs none
	print("STAGE %d things, %.1f M triangles standing, %d swapped" % [n, tris / 1e6, swaps.size()])

func _say() -> void:
	## what the light and the water are at this depth, for the log
	print("STAGE sky light %s, sun %s, sun's tint %s, bounce %s, balance %s" % [wr.sky_hue(0.0), wr.light.light_color, wr.lit_tint(), wr.bounce_tint(), WorldRoot.UNDER_WHITE.get(wr.place, Vector3.ONE)])
	var o := wr._water_optics(); print("STAGE eye %.1f m down: sunny %.2f, lagoon %.2f, exposure %.4f (%.2f stops of art), a %s b %s" % [wr.water.level - cam.global_position.y, wr._sunny, wr.lagoon_share(wr.water.level), wr.exposure, wr.under_exposure_art, o.a, o.b])
	print("STAGE frame: %.1f M triangles in all passes, %d draws" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func _shoot(s: Array) -> void:
	_look_from(s[3]); _her_lamp(); _fish_look(); await super(s); _say()
	if _env("PASSES") == "1": await _passes(s[0])

## The passes of a painter or compositor, drawn by the game itself through a second eye at the same place, without water film, tone curve or grade
## (EXR, linear): depth = metres from the eye in r, g the same as a share of 12 m; normal = the surface's direction in the world, 0 to 1
const PASS_CODE := """shader_type spatial; render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D depth_t : hint_depth_texture, filter_nearest; uniform sampler2D normal_t : hint_normal_roughness_texture, filter_nearest; uniform int what = 0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_t, SCREEN_UV, 0.0).r, 1.0); float m = length(v.xyz / v.w);
	vec3 n = (INV_VIEW_MATRIX * vec4(textureLod(normal_t, SCREEN_UV, 0.0).xyz * 2.0 - 1.0, 0.0)).xyz;
	ALBEDO = what == 0 ? vec3(min(m, 500.0), m / 12.0, 0.0) : n * 0.5 + 0.5;
}"""
func _passes(shot: String) -> void:
	var vp := SubViewport.new(); vp.size = root.size; vp.world_3d = root.world_3d; vp.use_hdr_2d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var eye := Camera3D.new(); vp.add_child(eye); eye.global_transform = cam.global_transform; eye.fov = cam.fov; eye.near = cam.near; eye.far = cam.far; eye.cull_mask = cam.cull_mask & ~(1 << 3) | 1 << 19; eye.current = true   # all but what hangs before the eye: water film, motes
	var air := Environment.new(); air.background_mode = Environment.BG_COLOR; air.background_color = Color.BLACK; eye.environment = air   # nothing between the thing and the eye
	var quad := MeshInstance3D.new(); var q := QuadMesh.new(); quad.mesh = q; quad.extra_cull_margin = 16384.0; quad.layers = 1 << 19; var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = PASS_CODE
	m.render_priority = 127; quad.material_override = m; quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; eye.add_child(quad); quad.position.z = -1.0
	for p in [["depth", 0], ["normal", 1]]:
		m.set_shader_parameter("what", p[1])
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw; vp.get_texture().get_image().save_exr("%s/%s_%s.exr" % [_env("OUT", "user://"), shot, p[0]]); print("STAGE pass ", p[0], " at %.0f s" % (Time.get_ticks_msec() / 1000.0))
	vp.queue_free()

var far: Node3D = null
func _far_life(on: bool) -> void:
	if far: far.free(); far = null
	if not on or _env("FAR_LIFE") == "": return
	var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string(_env("FAR_LIFE")))
	if not rec is Dictionary or not rec.has("far_life"): push_error("STAGE: no far groups in " + _env("FAR_LIFE")); return
	far = preload("res://adapters/godot/far_life.gd").new(); far.setup(rec.far_life, wr.water.level, Callable()); root.add_child(far)
	for k in rec.far_life.size() + 1: far.plug_tick(0.0, null)   # one round a tick; then they stay where they start, so every picture has them in the same place
	for g in far.groups: print("STAGE far group: %d %s, round %.0f m, now at %s" % [g.n, g.rec.species, g.length, g.mid])

func _plan() -> void:
	_far_life(not "nofar" in _env("CAMS", "key"))
	if view.is_empty(): super(); return
	var from := []; var cams := _env("CAMS", "key")
	for c in cams.split(","):   # name/x/y/z/to x/to y/to z/view angle in the picture's frame (y away, z up): a swimmer's place in it
		if c.begins_with("key"): from.append(["key", view[0], view[1], view[2]])
		elif c.count("/") == 7:
			var q := []
			for k in range(1, 8): q.append(float(c.get_slice("/", k)))
			from.append([c.get_slice("/", 0), g(q.slice(0, 3)), g(q.slice(3, 6)), q[6]])
	if "walk" in cams:
		var side: Vector3 = (view[1] - view[0]).cross(Vector3.UP).normalized()
		from.append(["left", view[0] - side * 0.6, view[1], view[2]]); from.append(["right", view[0] + side * 0.6 + Vector3.UP * 0.3, view[1], view[2]])
	for f in from: for v in variants.size(): shots.append([f[0] if variants.size() == 1 else "%s__%s" % [f[0], variants[v][0]], 0, v, f[1], f[2], f[3]])

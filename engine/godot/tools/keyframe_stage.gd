## Key frame stage 0.1.0 (key frame lead, 22 Dec 2026): a Blender key frame built in the game's own water, light and shaders, from the same camera,
## so the two pictures can be laid side by side (Gary 22 Dec: the locked garden in Godot, same camera, girl, fish and corals).
## Built on tools/stage.gd (its levers, its LIVE orders). The scene comes from a pack: <PACK>/scene.json (camera, sun, places) + mesh/*.glb.
##   PACK=dir            plans/look/dream_dec22/garden_pack
##   SWAP=file.json      a game asset in the place of a Blender piece: {"piece name": "/abs/….glb"}, or with its own far levels as the hero corals list
##                       them: {"piece name": {"piece": "kf_…", "fit": 1.0, "start_m_at_scale_1": [0, 3, …], "triangles": [16000, …]}} with the files <piece>.glb,
##                       <piece>_l1.glb … in SWAP_DIR (res://assets/world/lagoon_keyframe)
##   CAMS=key            the picture's camera; key+walk = two steps to the side as well (a frame that only works from one spot is not finished)
## The surface of the picture is laid on the game's still water, so depth, light loss and the surface overhead are the game's own.
## Run: STAGE=pack PACK=… OUT=/tmp/kf W=1440 HH=810 AO_NEUTRAL_Z=12 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/keyframe_stage.gd
extends "res://tools/stage.gd"

var pack := ""
var scene := {}
var lift := 0.0            # picture z -> world y: the picture's surface on the game's
var view := []             # [from, to, vertical field of view]
var swaps := {}
var levels := {}           # piece -> triangles of the piece and of its far levels

func g(v: Array) -> Vector3: return Vector3(v[0], v[2] + lift, -v[1])   # picture frame (x right, y away, z up) -> world

func _place(what: String) -> void:
	if what != "pack": await super(what); return
	pack = _env("PACK"); scene = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("scene.json")))
	if _env("SWAP") != "": swaps = JSON.parse_string(FileAccess.get_file_as_string(_env("SWAP")))
	lift = wr.water.level - float(scene.water.depth_m)
	wr.floor_y = lift   # or the surface overhead takes this floor for the open sea's and fades to one flat blue
	SunMap.set_level({"base": 1.0, "waves": 0.4, "wave_m": 2.7}, Transform3D.IDENTITY, self)   # the picture's broad soft patches of sun
	var c: Dictionary = scene.camera; var ax: Array = c.axes_columns_right_up_back; var from := g(c.position)
	view = [from, from - Vector3(ax[0][2], ax[2][2], -ax[1][2]), rad_to_deg(2.0 * atan(float(c.tan_half_height)))]
	var t: Array = scene.sun.to_sun_in_water; _sun(Vector3(t[0], t[2], -t[1]).normalized())
	var h := Node3D.new(); root.add_child(h); _build(h); _tick("built")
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
const COATS := {"hero": "snapper_near_with_textures.glb", "snaps": "snapper_near_with_textures.glb", "serg": CREATURES + "abudefduf_vaigiensis/fish.glb",
	"clown": CREATURES + "abudefduf_vaigiensis/fish.glb", "school": CREATURES + "caranx_melampygus_nemo/fish_LOD1.glb"}
const COAT_OF := {"body": ["body_near", "body"], "fish": ["body_far"], "eye_iris": ["eye"], "eye_cornea": ["cornea"], "fin": ["fins"], "teeth": ["interior"]}
var coats := {}            # file -> {material name: the game's material}

func _coat(group: String, piece: String) -> Material:
	if not COATS.has(group) or (group == "clown" and not piece.begins_with("eye")): return null   # the clownfish is a repainted sergeant: its paint is its vertex colour
	var file: String = COATS[group]
	if not coats.has(file):
		coats[file] = {}; var sc: Node = (load(file) as PackedScene).instantiate() if file.begins_with("res://") else GlbLoader.load_scene(pack.path_join(file), true)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(s)
				if m and not coats[file].has(m.resource_name): coats[file][m.resource_name] = load("res://fish/creature_school_mesh.gd").creature_material(m)
		sc.free()
	for k in COAT_OF: if piece.begins_with(k): for n in COAT_OF[k]: if coats[file].has(n): return coats[file][n]
	push_error("STAGE: no coat for %s in %s (%s)" % [piece, file, coats[file].keys()]); return null

func _parts(file: String, tangents := false) -> Array:
	## [mesh, its place in the file] for everything drawn in a file
	var out := []; var sc := GlbLoader.load_scene(file, tangents)
	if sc == null: push_error("STAGE: no file " + file); return out
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var x: Transform3D = mi.transform; var q: Node = mi.get_parent()
		while q != null and q is Node3D and q != sc: x = q.transform * x; q = q.get_parent()
		out.append([mi.mesh, x])
	sc.free(); return out

func _start(starts: Array, far: float) -> int:   # the last level whose distance has begun (m at scale 1)
	for l in range(starts.size() - 1, 0, -1): if far >= float(starts[l]): return l
	return 0

func _level(steps: Array, tall: float, far: float) -> int:
	## the coarsest level that still has a triangle for every 11 pixels or so of the square the thing covers (FINE=2: twice as many)
	var px := tall / maxf(far - 0.5 * tall, 0.3) * float(_env("HH", "540")) / (2.0 * tan(deg_to_rad(view[2]) * 0.5)); var want := 0.0875 * px * px * float(_env("FINE", "1"))
	for l in range(steps.size() - 1, 0, -1): if float(steps[l]) >= want: return l
	return 0

func _build(h: Node3D) -> void:
	var paint := _paint(); var girl := _paint(0.7, true); var grown := _paint(0.85, false, true); var film := StandardMaterial3D.new(); film.albedo_color = Color(0.8, 0.95, 1.0, 0.06); film.roughness = 0.05; film.render_priority = 3   # over the underwater view
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("levels.json"))) if FileAccess.file_exists(pack.path_join("levels.json")) else null
	if table != null and _env("LEVELS") != "0": levels = table; GlbLoader.lods = false   # the pack brings its own far levels (tools/keyframe_levels.py)
	var skip := _env("SKIP").split(",", false); var tris := 0; var n := 0; var whole := 1.0; var reach := float(_env("REACH", "40"))
	for p in scene.pieces:
		if skip.has(p.group) or skip.has(p.piece): continue
		var file: String = pack.path_join(p.file); var steps: Array = levels.get(p.piece, []); var starts := []; var fit := 1.0; var swap: Variant = swaps.get(p.piece)
		if swap is String: file = swap; steps = []
		elif swap is Dictionary: file = _env("SWAP_DIR", "res://assets/world/lagoon_keyframe").path_join(swap.piece + ".glb"); steps = swap.triangles; starts = swap.start_m_at_scale_1; fit = swap.fit
		var forms := {}      # level -> its parts, read when the first place asks for it
		var coat := _coat(p.group, p.piece)
		var see_through := String(p.group).begins_with("girl_film")
		for m in p.places:
			var t := _at_place(m)
			if t.origin.distance_to(view[0]) > reach and p.group == "life": continue
			if not forms.has(0): forms[0] = _parts(file, coat != null); whole = forms[0][0][0].get_aabb().get_longest_axis_size() if not forms[0].is_empty() else 1.0
			if fit != 1.0: t.basis = t.basis.scaled_local(Vector3.ONE * fit)
			var l := _start(starts, t.origin.distance_to(view[0]) / t.basis.x.length()) if not starts.is_empty() else _level(steps, whole * t.basis.x.length(), t.origin.distance_to(view[0]))
			if not forms.has(l): forms[l] = _parts(file.trim_suffix(".glb") + "_l%d.glb" % l)
			for q in forms[l]:
				var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = t * q[1]; mi.material_override = film if see_through else coat if coat else girl if String(p.group).begins_with("girl") else grown if swap != null else paint
				if see_through or p.group in ["sand", "school"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				h.add_child(mi); n += 1
			tris += int(steps[l]) if not steps.is_empty() else int(p.triangles_file)
	_sand(lift - 0.6)   # past the picture's own ground
	print("STAGE %d things, %.1f M triangles standing, %d swapped" % [n, tris / 1e6, swaps.size()])

func _say() -> void:
	## what the light and the water are at this depth, for the log
	var o := wr._water_optics(); print("STAGE eye %.1f m down: sunny %.2f, lagoon %.2f, exposure %.4f (%.2f stops of art), a %s b %s" % [wr.water.level - cam.global_position.y, wr._sunny, wr.lagoon_share(wr.water.level), wr.exposure, wr.under_exposure_art, o.a, o.b])
	print("STAGE frame: %.1f M triangles in all passes, %d draws" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])

func _shoot(s: Array) -> void: await super(s); _say()

func _plan() -> void:
	if view.is_empty(): super(); return
	var from := [["key", view[0], view[1]]]
	if "walk" in _env("CAMS", "key"):
		var side: Vector3 = (view[1] - view[0]).cross(Vector3.UP).normalized()
		from.append(["left", view[0] - side * 0.6, view[1]]); from.append(["right", view[0] + side * 0.6 + Vector3.UP * 0.3, view[1]])
	for f in from: for v in variants.size(): shots.append([f[0] if variants.size() == 1 else "%s__%s" % [f[0], variants[v][0]], 0, v, f[1], f[2], view[2]])

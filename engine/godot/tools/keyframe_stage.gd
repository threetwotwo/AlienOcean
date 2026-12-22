## Key frame stage 0.1.0 (key frame lead, 22 Dec 2026): a Blender key frame built in the game's own water, light and shaders, from the same camera,
## so the two pictures can be laid side by side (Gary 22 Dec: the locked garden in Godot, same camera, girl, fish and corals).
## Built on tools/stage.gd (its levers, its LIVE orders). The scene comes from a pack: <PACK>/scene.json (camera, sun, places) + mesh/*.glb.
##   PACK=dir            plans/look/dream_dec22/garden_pack
##   SWAP=file.json      {"piece name": "res://… or /abs/….glb"}: a game asset in the place of a Blender piece, at its size (the swaps are listed in the log)
##   CAMS=key            the picture's camera; key+walk = two steps to the side as well (a frame that only works from one spot is not finished)
## The surface of the picture is laid on the game's still water, so depth, light loss and the surface overhead are the game's own.
## Run: STAGE=pack PACK=… OUT=/tmp/kf W=1440 HH=810 AO_NEUTRAL_Z=12 xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/keyframe_stage.gd
extends "res://tools/stage.gd"

var pack := ""
var scene := {}
var lift := 0.0            # picture z -> world y: the picture's surface on the game's
var view := []             # [from, to, vertical field of view]
var swaps := {}

func g(v: Array) -> Vector3: return Vector3(v[0], v[2] + lift, -v[1])   # picture frame (x right, y away, z up) -> world

func _place(what: String) -> void:
	if what != "pack": await super(what); return
	pack = _env("PACK"); scene = JSON.parse_string(FileAccess.get_file_as_string(pack.path_join("scene.json")))
	if _env("SWAP") != "": swaps = JSON.parse_string(FileAccess.get_file_as_string(_env("SWAP")))
	lift = wr.water.level - float(scene.water.depth_m)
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

func _paint(rough := 0.75) -> ShaderMaterial:
	## the seabed shader with its per-thing settings made plain ones: five thousand single things overflow the engine's table for them
	var code := FileAccess.get_file_as_string("res://look/seabed_surface.gdshader")
	for f in ["reef_window", "sediment_skirt"]:
		var inc := '#include "res://look/%s.gdshaderinc"' % f; code = code.replace(inc, FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % f) + "\n//")
	var sh := Shader.new(); sh.code = code.replace("instance uniform", "uniform")
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("roughness_base", rough); return m

func _build(h: Node3D) -> void:
	var paint := _paint(); var film := StandardMaterial3D.new(); film.albedo_color = Color(0.8, 0.95, 1.0, 0.06); film.roughness = 0.05
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; film.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var skip := _env("SKIP").split(",", false); var tris := 0; var n := 0; var reach := float(_env("REACH", "40"))
	for p in scene.pieces:
		if skip.has(p.group) or skip.has(p.piece): continue
		var file: String = swaps.get(p.piece, pack.path_join(p.file)); var sc := GlbLoader.load_scene(file)
		if sc == null: push_error("STAGE: no file " + file); continue
		var parts := []      # [mesh, its place in the file]
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			var x: Transform3D = mi.transform; var q: Node = mi.get_parent()
			while q != null and q is Node3D and q != sc: x = q.transform * x; q = q.get_parent()
			parts.append([mi.mesh, x])
		sc.free()
		var see_through := String(p.group).begins_with("girl_film")
		for m in p.places:
			var t := _at_place(m)
			if t.origin.distance_to(view[0]) > reach and p.group == "life": continue
			for q in parts:
				var mi := MeshInstance3D.new(); mi.mesh = q[0]; mi.transform = t * q[1]; mi.material_override = film if see_through else paint
				if see_through or p.group in ["sand", "school"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				h.add_child(mi); n += 1
		tris += int(p.triangles_file) * int(p.count)
	_sand(lift - 0.6)   # past the picture's own ground
	print("STAGE %d things, %.0f M triangles in the files, %d swapped" % [n, tris / 1e6, swaps.size()])

func _plan() -> void:
	if view.is_empty(): super(); return
	var from := [["key", view[0], view[1]]]
	if "walk" in _env("CAMS", "key"):
		var side: Vector3 = (view[1] - view[0]).cross(Vector3.UP).normalized()
		from.append(["left", view[0] - side * 0.6, view[1]]); from.append(["right", view[0] + side * 0.6 + Vector3.UP * 0.3, view[1]])
	for f in from: for v in variants.size(): shots.append([f[0] if variants.size() == 1 else "%s__%s" % [f[0], variants[v][0]], 0, v, f[1], f[2], view[2]])

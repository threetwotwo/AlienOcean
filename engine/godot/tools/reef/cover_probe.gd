extends SceneTree
## Reef screen cover probe: renders the game's reef cells (as the worker picks them) and the judged GLB, unshaded white on black,
## from a manifest camera, and prints the white share of each. Same rows, same seats: a gap = game draw (tiers, picking), not layout.
## xvfb-run godot --path . --rendering-driver vulkan -s tools/reef/cover_probe.gd -- --cells <dir> --glb <abs glb> --cam key --out /tmp/x
var args := {"cells": "res://assets/world/reef/cells_lagoon_v8", "glb": "", "cam": "key", "out": "/tmp/cover", "manifest": "res://world_dress/lagoon_v8.json", "tier": "-1", "mask": "0"}
const YAW := 0.92806851863861

static func to_world(v) -> Vector3:
	var c := cos(-YAW); var s := sin(-YAW); var u := float(v[0]); var w := -float(v[1])
	return Vector3(24.0 + c * u - s * w, float(v[2]), 20.0 + s * u + c * w)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	_run.call_deferred()

func _white() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color.WHITE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _cover(img: Image) -> float:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).r > 0.5: n += 1
	return float(n) / (img.get_width() * img.get_height())

func _shot(vp: SubViewport, name: String) -> float:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png("%s_%s.png" % [args.out, name])
	return _cover(img)

func _run() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(960, 540); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	root.add_child(vp)
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args.manifest))
	var cams: Dictionary = man.get("cams", {}).duplicate()
	for k in man.get("cams_v8", {}): cams[k] = man.cams_v8[k]
	var cd: Dictionary = cams[args.cam]
	var cam := Camera3D.new(); cam.far = 200.0; vp.add_child(cam)
	var p := to_world(cd.at); cam.fov = float(cd.get("vfov", 50.0)); cam.look_at_from_position(p, to_world(cd.look), Vector3.UP)
	cam.current = true
	var white := _white()
	# game cells, picked by the worker's own rule
	ReefCell.MATS = ["res://assets/world/reef/lib_garden5/reef.tres"]
	var cells := Node3D.new(); vp.add_child(cells)
	for f in DirAccess.get_files_at(args.cells):
		if not f.ends_with(".scn"): continue
		var c := (load(String(args.cells).path_join(f)) as PackedScene).instantiate() as ReefCell
		cells.add_child(c)
	await process_frame
	var by_t := [0, 0, 0, 0, 0]
	for c in cells.get_children():
		c.pick_now(p, ReefCell.view_of(cam, 0.0))
		for mi in c.draws():
			var mm: MultiMesh = mi.mm
			by_t[int(mi.tier)] += mm.visible_instance_count
	for i in 60: await process_frame
	var nr := 0
	if args.mask == "1":   # the coherence_shots mask path (ReefCell.set_override + look/reef_mask.gdshader, detail window kept)
		var mk := ShaderMaterial.new(); mk.shader = load("res://look/reef_mask.gdshader"); mk.set_shader_parameter("c", Vector3(1, 1, 1))
		for c in cells.get_children(): (c as ReefCell).set_override(func(_k): return mk); nr += 1
	else:
		for c in cells.get_children():
			for rid in c.get("_rids"):
				if rid.is_valid(): nr += 1; RenderingServer.instance_geometry_set_material_override(rid, white.get_rid())
	var cg := await _shot(vp, "cells")
	print("COVER cells %s %.4f  instances by tier %s rids %d" % [args.cam, cg, str(by_t), nr])
	cells.visible = false
	for c in cells.get_children():
		for rid in c.get("_rids"):
			if rid.is_valid(): RenderingServer.instance_set_visible(rid, false)
	if String(args.glb) != "":
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(args.glb, st) != OK: print("GLB load failed"); quit(1); return
		var g := doc.generate_scene(st) as Node3D
		g.transform = Transform3D(Basis(Vector3.UP, YAW), Vector3(24, 0, 20))
		vp.add_child(g)
		for mi in g.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = white
		var aabb := AABB()
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			aabb = b if aabb.size == Vector3.ZERO else aabb.merge(b)
		print("GLB world aabb ", aabb)
		var gg := await _shot(vp, "glb")
		print("COVER glb %s %.4f" % [args.cam, gg])
	quit(0)

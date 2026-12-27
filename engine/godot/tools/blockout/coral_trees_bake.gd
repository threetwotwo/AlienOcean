## Bakes the giant coral trees for the game (23 Dec 2026): raw meshes from tools/blockout/coral_trees_level.py -> Godot meshes with levels of detail (meshoptimizer, as
## GlbLoader does at load), packed, and their solid shapes. Run: godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <out folder> [level whose corals to pack] [life_only]
extends SceneTree

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var from := u[0]; var to := u[1]; DirAccess.make_dir_recursive_absolute(to)
	var parts := {}      # <name>.partNN.raw = the blocks of one large tree
	for f in DirAccess.get_files_at(from) if not "life_only" in u else PackedStringArray():
		if not f.ends_with(".raw") or f.begins_with("coral_") or f.begins_with("flora_"): continue
		var b := FileAccess.open(from.path_join(f), FileAccess.READ); var nv := b.get_32(); var ni := b.get_32(); var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_COLOR] = b.get_buffer(nv * 16).to_color_array(); arr[Mesh.ARRAY_INDEX] = b.get_buffer(ni * 4).to_int32_array()
		if b.get_length() - b.get_position() >= nv * 8: arr[Mesh.ARRAY_TEX_UV] = b.get_buffer(nv * 8).to_vector2_array()      # (the giants': polyps, depth)
		var own := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES      # and each point in the measure of its own strand
		if b.get_length() - b.get_position() >= nv * 16: arr[Mesh.ARRAY_CUSTOM0] = b.get_buffer(nv * 16).to_float32_array(); own |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if b.get_length() - b.get_position() >= nv * 8: arr[Mesh.ARRAY_TEX_UV2] = b.get_buffer(nv * 8).to_vector2_array()      # and what else lives on it: crust, wood without skin
		var name_ := f.get_basename()
		if name_.ends_with("_col"):
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var fs := PackedVector3Array(); fs.resize(ni)
			for k in ni: fs[k] = v[arr[Mesh.ARRAY_INDEX][k]]
			var c := ConcavePolygonShape3D.new(); c.backface_collision = true; c.set_faces(fs); ResourceSaver.save(c, to.path_join(name_ + ".res"), ResourceSaver.FLAG_COMPRESS)
		else:
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "tree", own); im.generate_lods(25.0, 60.0, [])
			var m := im.get_mesh(); var l := []
			for q in im.get_surface_lod_count(0): l.append(im.get_surface_lod_indices(0, q).size() / 3)
			print("BAKED ", name_, " ", ni / 3, " levels ", l)
			if ".part" in name_: parts.get_or_add(name_.get_slice(".part", 0), []).append(m)
			else: ResourceSaver.save(m, to.path_join(name_ + ".res"), ResourceSaver.FLAG_COMPRESS)
	for f in DirAccess.get_files_at(from): if f.ends_with("_polyps.bin"): _polyps(from.path_join(f), to.path_join(f.get_basename() + ".res"))
	for f in DirAccess.get_files_at(from): if f.ends_with("_flora.json"): _flora(from, f, to.path_join(f.get_basename() + ".res"))
	for k: String in parts: var r := Resource.new(); r.set_meta("parts", parts[k]); print("BAKED ", k, " in ", parts[k].size(), " blocks ", error_string(ResourceSaver.save(r, to.path_join(k + "_parts.res"), ResourceSaver.FLAG_COMPRESS)))
	if "no_life" in u: quit(); return
	_life(to.path_join("life.res"), u[2] if u.size() > 2 else "coral_trees")
	quit()

## A giant's open polyps (tools/reef/kit/giants/finish.py), ready to be handed to the drawing in cells of a metre (adapters/godot/giant_polyps.gd): 16 numbers each, its place and turn, then paint and a number of its own
func _polyps(from: String, to: String) -> void:
	var b := FileAccess.open(from, FileAccess.READ); var n := b.get_32(); var a := b.get_buffer(n * 44).to_float32_array(); var cells := {}
	for i in n:
		var k := i * 11; var p := Vector3(a[k], a[k + 1], a[k + 2]); var up := Vector3(a[k + 3], a[k + 4], a[k + 5]).normalized(); var x := up.cross(Vector3(0.3, 0.2, 0.9)).normalized().rotated(up, a[k + 10] * TAU) * a[k + 6]; var z := x.cross(up); var y := up * a[k + 6]
		var c := Vector3i((p / 1.0).floor()); if not cells.has(c): cells[c] = []
		cells[c].append_array([x.x, y.x, z.x, p.x, x.y, y.y, z.y, p.y, x.z, y.z, z.z, p.z, a[k + 7], a[k + 8], a[k + 9], a[k + 10]])
	for c: Vector3i in cells: cells[c] = PackedFloat32Array(cells[c])
	var r := Resource.new(); r.set_meta("cells", cells); print("BAKED polyps ", n, " in ", cells.size(), " cells ", error_string(ResourceSaver.save(r, to, ResourceSaver.FLAG_COMPRESS)))

## The plants that live on a giant (tools/reef/kit/giants/flora.py): their two levels as meshes, their places in blocks (adapters/godot/giant_flora.gd): 16 numbers each, place and turn, then a number of its own
func _flora(dir: String, file: String, to: String) -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file))); var kinds := {}
	for k: String in rec:
		if k == "soft": continue
		var ms := []; var cells := {}
		for level in 2:
			var b := FileAccess.open(dir.path_join("flora_%s_%d.raw" % [k, level]), FileAccess.READ); var nv := b.get_32(); var ni := b.get_32(); var arr := []; arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); arr[Mesh.ARRAY_COLOR] = b.get_buffer(nv * 16).to_color_array(); arr[Mesh.ARRAY_INDEX] = b.get_buffer(ni * 4).to_int32_array(); arr[Mesh.ARRAY_TEX_UV] = b.get_buffer(nv * 8).to_vector2_array()
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); ms.append(m)
		for q: Array in rec[k]:
			var t: Array = q[0] if q[0] is Array else q.slice(0, 12); var c := Vector3i((Vector3(t[3], t[7], t[11]) / GiantFlora.CELL).floor()); if not cells.has(c): cells[c] = []
			cells[c].append_array(t + [q[-1], 0.0, 0.0, 0.0])
		for c: Vector3i in cells: cells[c] = PackedFloat32Array(cells[c])
		kinds[k] = {"mesh": ms, "cells": cells}; print("BAKED ", k, " ", rec[k].size(), " in ", cells.size(), " blocks, triangles ", ms.map(func(m): return m.surface_get_array_index_len(0) / 3))
	var r := Resource.new(); r.set_meta("kinds", kinds); r.set_meta("soft", rec.soft.map(func(s): return [s.kind, s.at])); print("BAKED plants ", error_string(ResourceSaver.save(r, to, ResourceSaver.FLAG_COMPRESS)))

## The small corals the level stands on its trees' feet, taken out of the reef library (assets/world/reef/lib_kit, grown by tools/reef/kit) into one file: name -> {D, tilt, from: [m], mesh: [near to far]}
func _life(to: String, level: String) -> void:
	var LIB := "res://assets/world/reef/%s/" % ("lib_kit" if level == "coral_trees" else "lib_garden8")
	if not FileAccess.file_exists(LIB + "library.json"):
		if not FileAccess.file_exists(OS.get_cmdline_user_args()[0].path_join("picture_kit.json")) or not ResourceLoader.exists(to): print("no reef library here: life.res stays as it is"); return
		var old: Resource = load(to); var had: Dictionary = old.get_meta("kit").duplicate(); for k: String in had.keys(): if k.begins_with("pic_"): had.erase(k)
		_pictured(had); var o := Resource.new(); o.set_meta("kit", had); o.set_meta("material", (old.get_meta("material") as Material).duplicate())
		print("BAKED life ", had.size(), " corals, the library's as they were ", error_string(ResourceSaver.save(o, to, ResourceSaver.FLAG_COMPRESS))); return
	var lib: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIB + "library.json")).meshes; var kit := {}
	for q: Array in JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/%s/profile.json" % level)).forest.life:
		if kit.has(q[0]) or not lib.has(q[0]): continue      # (a picture's own come below)
		var e: Dictionary = lib[q[0]]; var one := {"D": float(e.D), "tilt": float(e.tilt), "from": [], "mesh": []}
		for c in e.chain.size():
			var f := "%smeshes/%s_l%d.res" % [LIB, q[0], c]
			if ResourceLoader.exists(f): one["from"].append(float(e.chain[c].from_m)); one["mesh"].append((load(f) as Mesh).duplicate())
		kit[q[0]] = one
	_pictured(kit)
	var r := Resource.new(); r.set_meta("kit", kit); r.set_meta("material", (load(LIB + "reef.tres") as Material).duplicate()); print("BAKED life ", kit.size(), " corals ", error_string(ResourceSaver.save(r, to, ResourceSaver.FLAG_COMPRESS)))

## Corals that come from a picture's own scene (tools/blockout/canyons_level.py <pack>): picture_kit.json in the raw folder = name -> {D, end, from: [m], files: [near to far]}, a .glb of the game or a .raw
func _pictured(kit: Dictionary) -> void:
	var from := OS.get_cmdline_user_args()[0]; var f := from.path_join("picture_kit.json")
	if not FileAccess.file_exists(f): return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
	for k: String in all:
		var e: Dictionary = all[k]; var one := {"D": float(e.D), "tilt": 0.0, "end": float(e.end), "from": e.from, "mesh": []}
		for g: String in e.files:
			if g.ends_with(".raw"): var o_ := _open(from.path_join(g)); one.mesh.append(o_ if not e.has("tint") else _tinted(o_, e.tint)); continue
			var sc: Node = (load("res://" + g) as PackedScene).instantiate(); var best: Mesh = null
			for q in sc.find_children("*", "MeshInstance3D", true, false):
				if q.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR and (best == null or q.mesh.surface_get_array_len(0) > best.surface_get_array_len(0)): best = q.mesh
			if best == null: push_error("no painted mesh in " + g)
			best = best.duplicate(); best.surface_set_material(0, null); one.mesh.append(best if not e.has("tint") else _tinted(best, e.tint)); sc.free()
		kit[k] = one
	load("res://tools/blockout/coral_depth.gd").deepen(kit)      # the shade between their own balls, ribs and arms

func _tinted(m: Mesh, t: Array) -> ArrayMesh:      # (a fourth value 1: the pale parts too, for a coral that is cream all over and read as dead)
	# the same coral in a paint that suits this water: rose turns to neon violet where only blue light is left, unless its own blue is taken down
	var a := m.surface_get_arrays(0); var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size():
		var k := smoothstep(0.12, 0.45, 1.0 - minf(c[i].r, minf(c[i].g, c[i].b)) / maxf(maxf(c[i].r, maxf(c[i].g, c[i].b)), 0.001)) if t.size() < 4 else float(t[3])      # only the coloured parts: a tint over the white stems of the soft corals made them lime (25 Dec)
		c[i] = Color(c[i].r * lerpf(1.0, t[0], k), c[i].g * lerpf(1.0, t[1], k), c[i].b * lerpf(1.0, t[2], k), c[i].a)
	a[Mesh.ARRAY_COLOR] = c; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return o

func _open(f: String) -> ArrayMesh:
	var b := FileAccess.open(f, FileAccess.READ); var nv := b.get_32(); var ni := b.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b.get_buffer(nv * 12).to_vector3_array(); a[Mesh.ARRAY_COLOR] = b.get_buffer(nv * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = b.get_buffer(ni * 4).to_int32_array()
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); return m

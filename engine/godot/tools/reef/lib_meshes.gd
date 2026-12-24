extends SceneTree
## A coral library's meshes/*.res written from its .glb files, before build_cells.py runs its processes (each of them only reads the library).
## godot --headless --path . --script res://tools/reef/lib_meshes.gd -- <res://.../lib> <part> <of parts>
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var lib := a[0]; var n := 0
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(lib.path_join("library.json"))); var names: Array = d.meshes.keys(); names.sort()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(lib.path_join("meshes")))
	for i in range(int(a[1]), names.size(), int(a[2])):
		var chain: Array = d.meshes[names[i]].chain
		for l in chain.size():
			var doc := GLTFDocument.new(); var st := GLTFState.new(); var glb := ProjectSettings.globalize_path(lib.path_join(chain[l].file))
			if doc.append_from_file(glb, st) != OK: push_error("glb " + glb); quit(1); return
			var sc := doc.generate_scene(st); var src: Mesh = (sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; var am := ArrayMesh.new()
			for s in src.get_surface_count(): am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
			am.resource_name = "%s_l%d" % [names[i], l]; sc.free(); n += 1
			if ResourceSaver.save(am, lib.path_join("meshes/%s.res" % am.resource_name)) != OK: push_error("save " + am.resource_name); quit(1); return
	print("meshes %d" % n); quit()

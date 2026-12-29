## A close fish wears the maps made for it (fish/creature_school_mesh.gd load_species). The levels of a fish share their materials by name, so a part of the near level that brings a finer map of its
## own under the shared name is drawn with the school's: its fins were from 23 to 25 Dec (smeared rays), the inside of its mouth on 28 Dec (black: the finer map is laid out another way).
## Pass check (written first): on every fish that has a near level, each of that level's parts whose colours in its own file differ from the first level's is drawn with its own file's colours.
## Run: godot --headless --path . --script res://tests/test_near_maps.gd [-- species,...]
extends SceneTree

const Mesher := preload("res://fish/creature_school_mesh.gd")

func _maps(path: String) -> Dictionary:      # material name -> its colour map in this file
	var out := {}; var sc: Node = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var t := m.mesh.surface_get_material(i) as StandardMaterial3D
			if t and t.albedo_texture: out[t.resource_name] = t.albedo_texture
	sc.free(); return out

func _init() -> void:
	var a := OS.get_cmdline_user_args(); var bad := 0; var fish := 0; var parts := 0
	for s in (a[0].split(",") if a.size() else DirAccess.get_directories_at("res://assets/creatures")):
		var dir := Mesher.dir_of(s)
		if (not a.size() and s.ends_with("_trial")) or not ResourceLoader.exists(dir + Mesher.NEAR_FILE) or not Mesher.available(s): continue
		var own := _maps(dir + Mesher.NEAR_FILE); var first := _maps(dir + Mesher.LOD_FILES[0]); var got: Dictionary = Mesher.load_species(s); fish += 1
		if got.meshes.size() < 4: continue
		var worn := []
		for i in got.meshes[3].get_surface_count():
			var t = got.meshes[3].surface_get_material(i).get_shader_parameter("albedo_tex")
			if t is Texture2D: worn.append(t.get_image().get_data())
		for n: String in own:
			var d: PackedByteArray = own[n].get_image().get_data()
			if first.has(n) and first[n].get_image().get_data() == d: continue
			parts += 1
			if not worn.has(d): bad += 1; print("FAIL  %s: the near level's %s is not drawn with its own map" % [s, n])
	print("%s  near level's own maps worn  (%d fish, %d parts, %d wrong)" % ["PASS" if bad == 0 and fish > 0 else "FAIL", fish, parts, bad]); quit(1 if bad or fish == 0 else 0)
